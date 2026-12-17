import * as THREE from 'three';
import { RoomEnvironment } from 'three/examples/jsm/environments/RoomEnvironment.js';
import { BAG_CONSTANTS } from './bagPhysics3d';
import { DEFAULT_SETTINGS, OCTAGON_FLOOR_Y, OCTAGON_RADIUS } from './constants';
import { SimulationRenderState3D } from './engine';
import {
  buildFighterRig3D,
  FighterRig3D,
  syncRigToRagdoll3D,
  updateFighterPose3D,
} from './fighterRig3d';
import { clamp, lerp } from './math';
import { RIG_DIMS } from './kinematics3d';
import { GameSettings, RenderPerformanceStats } from './types';

const MAX_BLOOD_POOL = 36;
const MAX_PARTICLES = 90;
const MAX_TRAILS = 48;
const CROWD_COUNT = 220;
const FRAME_HISTORY_MAX = 64;

// Shared render-thread scratch for ground IK; these solvers run every frame.
const _groundDown = new THREE.Vector3(0, -1, 0);
const _groundWorldTarget = new THREE.Vector3();
const _groundKnee = new THREE.Vector3();
const _groundAnkle = new THREE.Vector3();
const _groundHip = new THREE.Vector3();
const _groundSolvedJoint = new THREE.Vector3();
const _groundUpperDirection = new THREE.Vector3();
const _groundLowerDirection = new THREE.Vector3();
const _groundPole = new THREE.Vector3();
const _groundInverse = new THREE.Quaternion();
const _groundOldPosition = new THREE.Vector3();
const _groundOldEnd = new THREE.Vector3();
const _groundOldUpper = new THREE.Quaternion();
const _groundOldLower = new THREE.Quaternion();
const _groundWrist = new THREE.Vector3();
const _groundShoulder = new THREE.Vector3();
const _groundArmPole = new THREE.Vector3();
const _groundElbow = new THREE.Vector3();
const _groundArmUpperDirection = new THREE.Vector3();
const _groundArmLowerDirection = new THREE.Vector3();
const _groundArmInverse = new THREE.Quaternion();
const _groundLegTargets = {
  CLOSED_GUARD: {
    leadKnee: [0.37, 0.055, -0.31], leadAnkle: [0.43, 0.045, -0.55],
    rearKnee: [-0.37, 0.055, -0.31], rearAnkle: [-0.43, 0.045, -0.55],
  },
  HALF_GUARD: {
    leadKnee: [0.22, 0.07, 0.34], leadAnkle: [0.28, 0.045, 0.08],
    rearKnee: [-0.49, 0.055, -0.18], rearAnkle: [-0.56, 0.045, -0.43],
  },
  SIDE_CONTROL: {
    leadKnee: [0.36, 0.055, 0.23], leadAnkle: [0.42, 0.045, -0.04],
    rearKnee: [-0.36, 0.055, 0.23], rearAnkle: [-0.42, 0.045, -0.04],
  },
  MOUNT: {
    leadKnee: [0.31, 0.055, -0.2], leadAnkle: [0.4, 0.045, -0.48],
    rearKnee: [-0.31, 0.055, -0.2], rearAnkle: [-0.4, 0.045, -0.48],
  },
  SUBMISSION: {
    leadKnee: [0.34, 0.055, -0.08], leadAnkle: [0.42, 0.045, -0.34],
    rearKnee: [-0.34, 0.055, -0.08], rearAnkle: [-0.42, 0.045, -0.34],
  },
};
const _groundArmTargets = {
  CLOSED_GUARD: { lead: [0.27, 0.48, 0.16], rear: [-0.27, 0.48, 0.16] },
  HALF_GUARD: { lead: [0.42, 0.5, 0.18], rear: [-0.24, 0.5, 0.2] },
  SIDE_CONTROL: { lead: [0.18, 0.54, 0.28], rear: [-0.28, 0.56, -0.04] },
  MOUNT: { lead: [0.34, 0.62, 0.14], rear: [-0.34, 0.62, 0.14] },
  SUBMISSION: { lead: [0.3, 0.42, 0.12], rear: [-0.3, 0.42, 0.12] },
};

interface CrowdData {
  baseX: number;
  baseY: number;
  baseZ: number;
  yaw: number;
  phase: number;
  scale: number;
}

export class CageboundScene3D {
  private container: HTMLElement;
  private renderer: THREE.WebGLRenderer;
  private scene: THREE.Scene;
  private camera: THREE.PerspectiveCamera;
  private pmremGenerator: THREE.PMREMGenerator;
  private envRenderTarget: THREE.WebGLRenderTarget;
  private isSoftwareGl = false;
  private gpuRendererStr = 'WebGL2 Hardware';
  private disposables: Array<{ dispose: () => void }> = [];
  private currentSettings: GameSettings;
  private keySpotLight!: THREE.SpotLight;

  private playerRig: FighterRig3D | null = null;
  private opponentRig: FighterRig3D | null = null;
  private lastPlayerSig = '';
  private lastOppSig = '';

  // Composite Multi-Part Heavy Bag Rig
  private heavyBagGroup!: THREE.Group;
  private bagPivot!: THREE.Group;
  private bagBodyGroup!: THREE.Group;
  private bagMesh!: THREE.Mesh;
  private bagLeatherMat!: THREE.MeshStandardMaterial;
  private bagHitboxWire!: THREE.Mesh;

  private cagePanelMats: THREE.MeshStandardMaterial[] = [];
  private cagePanelAngles: number[] = [];

  private bloodPool: THREE.Mesh[] = [];
  private particlePool: THREE.Mesh[] = [];
  private trailPool: THREE.Mesh[] = [];

  private crowdMesh!: THREE.InstancedMesh;
  private crowdData: CrowdData[] = [];
  private activeCrowdCount = CROWD_COUNT;
  private dummy = new THREE.Object3D();

  private camPos = new THREE.Vector3(0, 2.55, 5.4);
  private camLook = new THREE.Vector3(0, 1.15, 0);
  private koOrbitAngle = 0;

  // Frame-timing ring buffer for live telemetry & benchmarks
  private frameHistoryMs: number[] = [];
  private sortedFramesScratch: number[] = [];

  private onContextLostCb: (() => void) | null = null;
  private onContextRestoredCb: (() => void) | null = null;

  constructor(
    container: HTMLElement,
    onContextLost?: () => void,
    onContextRestored?: () => void,
    initialSettings: GameSettings = DEFAULT_SETTINGS
  ) {
    this.container = container;
    this.onContextLostCb = onContextLost ?? null;
    this.onContextRestoredCb = onContextRestored ?? null;
    this.currentSettings = { ...initialSettings };

    // Detect software WebGL (SwiftShader/llvmpipe) to keep rendering safe
    const probeCanvas = document.createElement('canvas');
    const probeGl =
      probeCanvas.getContext('webgl2') || probeCanvas.getContext('webgl');
    if (probeGl) {
      const dbg = probeGl.getExtension('WEBGL_debug_renderer_info');
      if (dbg) {
        const rendererStr = String(probeGl.getParameter(dbg.UNMASKED_RENDERER_WEBGL));
        this.gpuRendererStr = rendererStr;
        this.isSoftwareGl = /SwiftShader|llvmpipe|softpipe|Software|Basic Render/i.test(
          rendererStr
        );
      } else {
        this.gpuRendererStr = String(probeGl.getParameter(probeGl.RENDERER) ?? 'WebGL2');
      }
    }

    this.renderer = new THREE.WebGLRenderer({
      antialias: this.currentSettings.antialiasEnabled && !this.isSoftwareGl,
      powerPreference: 'high-performance',
      alpha: false,
    });
    this.renderer.outputColorSpace = THREE.SRGBColorSpace;
    this.renderer.toneMapping = THREE.ACESFilmicToneMapping;
    this.renderer.toneMappingExposure = 1.08;
    this.renderer.shadowMap.enabled =
      this.currentSettings.shadowsEnabled && !this.isSoftwareGl;
    this.renderer.shadowMap.type = THREE.PCFSoftShadowMap;
    this.applyPixelRatio(this.currentSettings.resolutionScale);

    const w = Math.max(320, container.clientWidth);
    const h = Math.max(200, container.clientHeight);
    this.renderer.setSize(w, h);
    this.renderer.domElement.style.display = 'block';
    this.renderer.domElement.style.width = '100%';
    this.renderer.domElement.style.height = '100%';
    container.appendChild(this.renderer.domElement);

    this.renderer.domElement.addEventListener('webglcontextlost', this.handleContextLost);
    this.renderer.domElement.addEventListener(
      'webglcontextrestored',
      this.handleContextRestored
    );

    this.scene = new THREE.Scene();
    this.scene.background = new THREE.Color('#08090d');
    this.scene.fog = new THREE.FogExp2('#08090d', 0.032);

    this.camera = new THREE.PerspectiveCamera(44, w / h, 0.15, 65);
    this.camera.position.copy(this.camPos);

    this.pmremGenerator = new THREE.PMREMGenerator(this.renderer);
    this.pmremGenerator.compileEquirectangularShader();
    const roomEnv = new RoomEnvironment();
    this.envRenderTarget = this.pmremGenerator.fromScene(roomEnv, 0.04);
    this.scene.environment = this.envRenderTarget.texture;
    this.scene.environmentIntensity = 0.62;
    roomEnv.dispose();

    this.buildLights();
    this.buildArenaAndOctagon();
    this.buildHeavyBagRig();
    this.buildCrowd();
    this.buildFxPools();
    this.applyGraphicsSettings(this.currentSettings);

    // Warm shaders once on initialization
    this.renderer.compile(this.scene, this.camera);
  }

  private applyPixelRatio(scale: number): void {
    const baseDpr = this.isSoftwareGl ? 1 : Math.min(window.devicePixelRatio || 1, 2);
    const clampedScale = clamp(scale || 1, 0.5, 1.5);
    const targetPr = clamp(baseDpr * clampedScale, 0.5, 2.75);
    this.renderer.setPixelRatio(targetPr);
  }

  public applyGraphicsSettings(settings: GameSettings): void {
    this.currentSettings = { ...settings };
    this.applyPixelRatio(settings.resolutionScale);
    this.resize();

    const wantShadows = settings.shadowsEnabled && !this.isSoftwareGl;
    this.renderer.shadowMap.enabled = wantShadows;
    if (this.keySpotLight) {
      this.keySpotLight.castShadow = wantShadows;
    }
    this.renderer.shadowMap.needsUpdate = true;

    this.activeCrowdCount = settings.crowdDetail === 'LOW' ? 84 : CROWD_COUNT;
    if (this.crowdMesh) {
      this.crowdMesh.count = this.activeCrowdCount;
    }
  }

  public getPerformanceStats(simStepMs: number): RenderPerformanceStats {
    const hist = this.frameHistoryMs;
    const len = hist.length;
    let avgMs = 16.67;
    let lastMs = 16.67;
    let onePctLowFps = 60;

    if (len > 0) {
      lastMs = hist[len - 1];
      let sum = 0;
      this.sortedFramesScratch.length = len;
      for (let i = 0; i < len; i++) {
        sum += hist[i];
        this.sortedFramesScratch[i] = hist[i];
      }
      avgMs = sum / len;
      this.sortedFramesScratch.sort((a, b) => b - a);
      const tailCount = Math.max(1, Math.ceil(len * 0.05));
      let tailSum = 0;
      for (let i = 0; i < tailCount; i++) {
        tailSum += this.sortedFramesScratch[i];
      }
      const worstMs = tailSum / tailCount;
      onePctLowFps = Math.round(1000 / Math.max(0.5, worstMs));
    }

    const perfMem = (
      performance as unknown as { memory?: { usedJSHeapSize: number } }
    ).memory;

    return {
      fps: Math.round(1000 / Math.max(0.5, avgMs)),
      onePercentLowFps: onePctLowFps,
      frameTimeMs: Number(lastMs.toFixed(2)),
      simStepMs: Number(simStepMs.toFixed(2)),
      renderWidth: this.renderer.domElement.width,
      renderHeight: this.renderer.domElement.height,
      pixelRatio: Number(this.renderer.getPixelRatio().toFixed(2)),
      drawCalls: this.renderer.info.render.calls,
      triangles: this.renderer.info.render.triangles,
      geometries: this.renderer.info.memory.geometries,
      textures: this.renderer.info.memory.textures,
      gpuRenderer: this.gpuRendererStr,
      jsHeapMb: perfMem ? Number((perfMem.usedJSHeapSize / 1048576).toFixed(1)) : null,
      frameHistoryMs: hist.slice(),
    };
  }

  private handleContextLost = (e: Event) => {
    e.preventDefault();
    this.onContextLostCb?.();
  };

  private handleContextRestored = () => {
    this.onContextRestoredCb?.();
  };

  public getDomElement(): HTMLCanvasElement {
    return this.renderer.domElement;
  }

  public isSoftwareRenderer(): boolean {
    return this.isSoftwareGl;
  }

  public resize(): void {
    const w = Math.max(320, this.container.clientWidth);
    const h = Math.max(200, this.container.clientHeight);
    this.camera.aspect = w / h;
    this.camera.updateProjectionMatrix();
    this.renderer.setSize(w, h);
  }

  private buildLights(): void {
    // 1. Cool arena hemisphere fill
    const hemi = new THREE.HemisphereLight('#7a9ad1', '#1a1417', 0.72);
    this.scene.add(hemi);

    // 2. Main Overhead Fight-Night Warm Key Spot (Shadow Caster #1)
    const keySpot = new THREE.SpotLight('#fff0dc', 78, 22, Math.PI * 0.34, 0.42, 1.4);
    keySpot.position.set(0.6, 6.4, 2.2);
    keySpot.target.position.set(0, 0.6, 0);
    if (!this.isSoftwareGl) {
      keySpot.castShadow = this.currentSettings.shadowsEnabled;
      keySpot.shadow.mapSize.set(1024, 1024);
      keySpot.shadow.bias = -0.0006;
      keySpot.shadow.normalBias = 0.025;
      keySpot.shadow.camera.near = 1.5;
      keySpot.shadow.camera.far = 14;
    }
    this.keySpotLight = keySpot;
    this.scene.add(keySpot, keySpot.target);

    // 3. Crimson Broadcast Rim Spot (Shadow Caster #2 max)
    const redRim = new THREE.SpotLight('#e52d3a', 42, 18, Math.PI * 0.36, 0.5, 1.3);
    redRim.position.set(2.8, 5.1, -3.6);
    redRim.target.position.set(0, 0.9, 0);
    this.scene.add(redRim, redRim.target);

    // 4. Cool White Back Rim Directional (non-shadow rim edge highlight)
    const backRim = new THREE.DirectionalLight('#d8e4ff', 1.15);
    backRim.position.set(-3.2, 4.2, -3.5);
    this.scene.add(backRim);
  }

  private createMatTexture(): THREE.CanvasTexture {
    const canvas = document.createElement('canvas');
    canvas.width = 1024;
    canvas.height = 1024;
    const ctx = canvas.getContext('2d')!;

    // Cool charcoal-grey mat with the faint blue cast seen on UFC canvases.
    ctx.fillStyle = '#c1c7d0';
    ctx.fillRect(0, 0, 1024, 1024);

    // Fine, irregular fabric fibres. A seeded sequence keeps the texture stable
    // between runs while avoiding the obvious repeating square-grid pattern.
    let textureSeed = 0x4c3a21;
    const random = () => {
      textureSeed = (textureSeed * 1664525 + 1013904223) >>> 0;
      return textureSeed / 4294967296;
    };

    for (let i = 0; i < 9200; i++) {
      const x = random() * 1024;
      const y = random() * 1024;
      const length = 1.5 + random() * 4.5;
      const angle = random() < 0.72
        ? (random() - 0.5) * 0.42
        : Math.PI / 2 + (random() - 0.5) * 0.42;
      const light = random() > 0.48;
      ctx.strokeStyle = light
        ? `rgba(239, 244, 250, ${0.035 + random() * 0.045})`
        : `rgba(42, 52, 66, ${0.025 + random() * 0.04})`;
      ctx.lineWidth = 0.7 + random() * 0.65;
      ctx.beginPath();
      ctx.moveTo(x, y);
      ctx.lineTo(x + Math.cos(angle) * length, y + Math.sin(angle) * length);
      ctx.stroke();
    }

    // Center octagonal markings & RINGFUEL medallion
    ctx.save();
    ctx.translate(512, 512);
    ctx.strokeStyle = 'rgba(196, 39, 51, 0.72)';
    ctx.lineWidth = 6;
    ctx.beginPath();
    ctx.arc(0, 0, 178, 0, Math.PI * 2);
    ctx.stroke();

    ctx.strokeStyle = 'rgba(35, 39, 47, 0.2)';
    ctx.lineWidth = 3;
    ctx.beginPath();
    ctx.arc(0, 0, 340, 0, Math.PI * 2);
    ctx.stroke();

    ctx.fillStyle = 'rgba(30, 34, 42, 0.48)';
    ctx.font = '700 42px "Barlow Condensed", sans-serif';
    ctx.textAlign = 'center';
    ctx.textBaseline = 'middle';
    ctx.fillText('CAGEBOUND', 0, -22);
    ctx.fillStyle = 'rgba(173, 31, 44, 0.88)';
    ctx.font = '700 22px "JetBrains Mono", monospace';
    ctx.fillText('RINGFUEL // MMA', 0, 22);
    ctx.restore();

    const tex = new THREE.CanvasTexture(canvas);
    tex.colorSpace = THREE.SRGBColorSpace;
    tex.anisotropy = this.renderer.capabilities.getMaxAnisotropy();
    this.disposables.push(tex);
    return tex;
  }

  private createChainLinkTexture(): THREE.CanvasTexture {
    const canvas = document.createElement('canvas');
    canvas.width = 128;
    canvas.height = 128;
    const ctx = canvas.getContext('2d')!;
    ctx.clearRect(0, 0, 128, 128);
    ctx.strokeStyle = '#9ca3af';
    ctx.lineWidth = 3.2;

    for (let x = -128; x <= 256; x += 16) {
      ctx.beginPath();
      ctx.moveTo(x, 0);
      ctx.lineTo(x + 128, 128);
      ctx.stroke();
      ctx.beginPath();
      ctx.moveTo(x + 128, 0);
      ctx.lineTo(x, 128);
      ctx.stroke();
    }

    const tex = new THREE.CanvasTexture(canvas);
    tex.colorSpace = THREE.SRGBColorSpace;
    tex.wrapS = THREE.RepeatWrapping;
    tex.wrapT = THREE.RepeatWrapping;
    tex.repeat.set(9, 4.5);
    this.disposables.push(tex);
    return tex;
  }

  private createApronTexture(): THREE.CanvasTexture {
    const canvas = document.createElement('canvas');
    canvas.width = 1024;
    canvas.height = 128;
    const ctx = canvas.getContext('2d')!;
    ctx.fillStyle = '#0e0f14';
    ctx.fillRect(0, 0, 1024, 128);
    ctx.fillStyle = '#e52d3a';
    ctx.fillRect(0, 0, 1024, 12);
    ctx.fillStyle = '#f5f4f5';
    ctx.font = '700 40px "Barlow Condensed", sans-serif';
    ctx.textAlign = 'center';
    ctx.textBaseline = 'middle';
    ctx.fillText('CAGEWISE SPORTSBOOK  ·  APEX OCTAGON  ·  RINGFUEL', 512, 72);

    const tex = new THREE.CanvasTexture(canvas);
    tex.colorSpace = THREE.SRGBColorSpace;
    tex.wrapS = THREE.RepeatWrapping;
    tex.repeat.set(4, 1);
    this.disposables.push(tex);
    return tex;
  }

  private buildArenaAndOctagon(): void {
    // Wide dark arena stadium floor
    const arenaFloorGeo = new THREE.CircleGeometry(28, 48);
    const arenaFloorMat = new THREE.MeshStandardMaterial({
      color: '#0b0c10',
      roughness: 0.92,
      metalness: 0.05,
    });
    this.disposables.push(arenaFloorGeo, arenaFloorMat);
    const arenaFloor = new THREE.Mesh(arenaFloorGeo, arenaFloorMat);
    arenaFloor.rotation.x = -Math.PI / 2;
    arenaFloor.position.y = -0.72;
    arenaFloor.receiveShadow = true;
    this.scene.add(arenaFloor);

    // Raised Octagon Platform (top exactly at y = 0.0)
    const matTex = this.createMatTexture();
    const apronTex = this.createApronTexture();

    const deckMat = new THREE.MeshStandardMaterial({
      map: matTex,
      roughness: 0.84,
      metalness: 0.04,
    });
    const apronMat = new THREE.MeshStandardMaterial({
      map: apronTex,
      roughness: 0.72,
      metalness: 0.08,
    });
    const deckGeo = new THREE.CylinderGeometry(OCTAGON_RADIUS + 0.16, OCTAGON_RADIUS + 0.36, 0.72, 8);
    const matCapGeo = new THREE.CircleGeometry(OCTAGON_RADIUS + 0.12, 8);
    this.disposables.push(deckMat, apronMat, deckGeo, matCapGeo);

    const deck = new THREE.Mesh(deckGeo, apronMat);
    deck.position.y = -0.362;
    deck.rotation.y = Math.PI / 8;
    deck.receiveShadow = true;
    this.scene.add(deck);

    const matCap = new THREE.Mesh(matCapGeo, deckMat);
    matCap.rotation.x = -Math.PI / 2;
    matCap.rotation.z = Math.PI / 8;
    matCap.position.y = OCTAGON_FLOOR_Y;
    matCap.receiveShadow = true;
    this.scene.add(matCap);

    // 8 Steel Posts, Corner Pads & Chain-Link Cage Panels
    const cageHeight = 1.62;
    const vertices: THREE.Vector3[] = [];
    for (let i = 0; i < 8; i++) {
      const a = (i / 8) * Math.PI * 2 + Math.PI / 8;
      vertices.push(
        new THREE.Vector3(Math.cos(a) * OCTAGON_RADIUS, 0, Math.sin(a) * OCTAGON_RADIUS)
      );
    }

    const postGeo = new THREE.CylinderGeometry(0.055, 0.055, cageHeight + 0.12, 10);
    const padGeo = new THREE.CylinderGeometry(0.11, 0.11, cageHeight - 0.18, 12);
    const steelMat = new THREE.MeshStandardMaterial({
      color: '#20232b',
      roughness: 0.42,
      metalness: 0.72,
    });
    const railMat = new THREE.MeshStandardMaterial({
      color: '#171920',
      roughness: 0.56,
      metalness: 0.25,
    });
    const whitePadMat = new THREE.MeshStandardMaterial({
      color: '#e6e4e8',
      roughness: 0.55,
      metalness: 0.05,
    });
    const redPadMat = new THREE.MeshStandardMaterial({
      color: '#e52d3a',
      roughness: 0.52,
      metalness: 0.05,
    });
    const blackPadMat = new THREE.MeshStandardMaterial({
      color: '#17181d',
      roughness: 0.58,
      metalness: 0.05,
    });
    this.disposables.push(postGeo, padGeo, steelMat, railMat, whitePadMat, redPadMat, blackPadMat);

    const chainTex = this.createChainLinkTexture();

    for (let i = 0; i < 8; i++) {
      const vA = vertices[i];
      const vB = vertices[(i + 1) % 8];

      // Post
      const post = new THREE.Mesh(postGeo, steelMat);
      post.position.set(vA.x, (cageHeight + 0.12) * 0.5, vA.z);
      this.scene.add(post);

      // Corner Pad (White on -X side, Red on +X side)
      const padMat = vA.x < -2.8 ? whitePadMat : vA.x > 2.8 ? redPadMat : blackPadMat;
      const pad = new THREE.Mesh(padGeo, padMat);
      pad.position.set(vA.x * 0.985, cageHeight * 0.5, vA.z * 0.985);
      this.scene.add(pad);

      // Segment vector & length
      const segVec = new THREE.Vector3().subVectors(vB, vA);
      const segLen = segVec.length();
      const mid = new THREE.Vector3().addVectors(vA, vB).multiplyScalar(0.5);
      const segYaw = Math.atan2(segVec.x, segVec.z);

      // Top & Bottom Padded Rails
      const railGeo = new THREE.CylinderGeometry(0.052, 0.052, segLen, 10);
      this.disposables.push(railGeo);

      const topRail = new THREE.Mesh(railGeo, railMat);
      topRail.position.set(mid.x, cageHeight, mid.z);
      topRail.rotation.z = Math.PI / 2;
      topRail.rotation.y = segYaw - Math.PI / 2;
      this.scene.add(topRail);

      const botRail = new THREE.Mesh(railGeo, steelMat);
      botRail.position.set(mid.x, 0.06, mid.z);
      botRail.rotation.z = Math.PI / 2;
      botRail.rotation.y = segYaw - Math.PI / 2;
      this.scene.add(botRail);

      // Chain-link Fence Panel
      const panelGeo = new THREE.PlaneGeometry(segLen, cageHeight - 0.1);
      const panelMat = new THREE.MeshStandardMaterial({
        map: chainTex,
        alphaTest: 0.32,
        transparent: true,
        opacity: 0.88,
        side: THREE.DoubleSide,
        roughness: 0.42,
        metalness: 0.65,
      });
      this.disposables.push(panelGeo, panelMat);

      const panel = new THREE.Mesh(panelGeo, panelMat);
      panel.position.set(mid.x, cageHeight * 0.5, mid.z);
      panel.rotation.y = segYaw + Math.PI / 2;
      this.scene.add(panel);

      this.cagePanelMats.push(panelMat);
      this.cagePanelAngles.push(Math.atan2(mid.x, mid.z));
    }

    // Overhead Broadcast Lighting Truss & Volumetric Cones
    const trussMat = new THREE.MeshStandardMaterial({
      color: '#23262e',
      roughness: 0.45,
      metalness: 0.78,
    });
    const lampMat = new THREE.MeshBasicMaterial({ color: '#fff3de' });
    const coneMat = new THREE.MeshBasicMaterial({
      color: '#fff4df',
      transparent: true,
      opacity: 0.045,
      depthWrite: false,
      side: THREE.DoubleSide,
    });
    const trussBarGeo = new THREE.BoxGeometry(7.2, 0.16, 0.16);
    const lampGeo = new THREE.CylinderGeometry(0.18, 0.24, 0.28, 12);
    const coneGeo = new THREE.ConeGeometry(2.5, 5.2, 18, 1, true);
    this.disposables.push(trussMat, lampMat, coneMat, trussBarGeo, lampGeo, coneGeo);

    const trussY = 5.65;
    const beamOffsets: Array<[number, number, number]> = [
      [0, trussY, -3.5],
      [0, trussY, 3.5],
    ];
    for (const [bx, by, bz] of beamOffsets) {
      const b = new THREE.Mesh(trussBarGeo, trussMat);
      b.position.set(bx, by, bz);
      this.scene.add(b);
    }
    for (const sx of [-2.4, 2.4]) {
      const side = new THREE.Mesh(trussBarGeo, trussMat);
      side.rotation.y = Math.PI / 2;
      side.position.set(sx, trussY, 0);
      this.scene.add(side);

      for (const sz of [-2.2, 2.2]) {
        const lamp = new THREE.Mesh(lampGeo, lampMat);
        lamp.position.set(sx, trussY - 0.18, sz);
        this.scene.add(lamp);

        const cone = new THREE.Mesh(coneGeo, coneMat);
        cone.position.set(sx * 0.65, trussY - 2.7, sz * 0.65);
        cone.lookAt(0, 0, 0);
        cone.rotateX(-Math.PI / 2);
        this.scene.add(cone);
      }
    }
  }

  private createHeavyBagTexture(): THREE.CanvasTexture {
    const canvas = document.createElement('canvas');
    canvas.width = 512;
    canvas.height = 512;
    const ctx = canvas.getContext('2d')!;

    // Deep distressed matte black cowhide leather
    ctx.fillStyle = '#17181d';
    ctx.fillRect(0, 0, 512, 512);

    // Grain noise
    for (let i = 0; i < 2400; i++) {
      const gx = (i * 73) % 512;
      const gy = ((i * 199) % 512);
      ctx.fillStyle = i % 2 === 0 ? 'rgba(255,255,255,0.03)' : 'rgba(0,0,0,0.22)';
      ctx.fillRect(gx, gy, 3, 2);
    }

    // Crimson gym collar & target stripe
    ctx.fillStyle = '#b91c28';
    ctx.fillRect(0, 54, 512, 22);
    ctx.fillRect(0, 424, 512, 24);

    // Center target band
    ctx.fillStyle = '#22252e';
    ctx.fillRect(0, 178, 512, 118);
    ctx.fillStyle = '#e52d3a';
    ctx.fillRect(0, 174, 512, 6);
    ctx.fillRect(0, 294, 512, 6);

    // Brand stencil repeated on front & back
    ctx.fillStyle = '#f5f4f5';
    ctx.font = '700 44px "Barlow Condensed", sans-serif';
    ctx.textAlign = 'center';
    ctx.textBaseline = 'middle';
    ctx.fillText('RINGFUEL', 128, 224);
    ctx.fillText('RINGFUEL', 384, 224);
    ctx.fillStyle = '#e8c34a';
    ctx.font = '700 20px "JetBrains Mono", monospace';
    ctx.fillText('PRO HEAVY // 100 LB', 128, 266);
    ctx.fillText('PRO HEAVY // 100 LB', 384, 266);

    const tex = new THREE.CanvasTexture(canvas);
    tex.colorSpace = THREE.SRGBColorSpace;
    tex.anisotropy = this.renderer.capabilities.getMaxAnisotropy();
    this.disposables.push(tex);
    return tex;
  }

  private buildHeavyBagRig(): void {
    this.heavyBagGroup = new THREE.Group();
    this.heavyBagGroup.visible = false;
    this.scene.add(this.heavyBagGroup);

    const steelMat = new THREE.MeshStandardMaterial({
      color: '#252833',
      roughness: 0.36,
      metalness: 0.84,
    });
    const chromeMat = new THREE.MeshStandardMaterial({
      color: '#b8beca',
      roughness: 0.22,
      metalness: 0.92,
    });
    const strapMat = new THREE.MeshStandardMaterial({
      color: '#111217',
      roughness: 0.78,
      metalness: 0.08,
    });
    const bagTex = this.createHeavyBagTexture();
    this.bagLeatherMat = new THREE.MeshStandardMaterial({
      map: bagTex,
      roughness: 0.48,
      metalness: 0.08,
    });
    const capMat = new THREE.MeshStandardMaterial({
      color: '#15161b',
      roughness: 0.56,
      metalness: 0.06,
    });

    // Overhead steel gantry span anchored well outside octagon fighting zone
    const gantryTopY = 3.22;
    const beamGeo = new THREE.BoxGeometry(8.2, 0.14, 0.14);
    const pillarGeo = new THREE.CylinderGeometry(0.075, 0.095, gantryTopY + 0.04, 12);
    const dropGeo = new THREE.CylinderGeometry(0.045, 0.045, gantryTopY - BAG_CONSTANTS.anchorY, 10);
    const swivelGeo = new THREE.CylinderGeometry(0.075, 0.06, 0.09, 12);
    this.disposables.push(
      steelMat,
      chromeMat,
      strapMat,
      this.bagLeatherMat,
      capMat,
      beamGeo,
      pillarGeo,
      dropGeo,
      swivelGeo
    );

    const topBeam = new THREE.Mesh(beamGeo, steelMat);
    topBeam.position.set(0, gantryTopY, 0);
    topBeam.castShadow = true;
    this.heavyBagGroup.add(topBeam);

    for (const sx of [-4.05, 4.05]) {
      const pillar = new THREE.Mesh(pillarGeo, steelMat);
      pillar.position.set(sx, gantryTopY * 0.5, 0);
      this.heavyBagGroup.add(pillar);
    }

    const dropStem = new THREE.Mesh(dropGeo, steelMat);
    dropStem.position.set(0, (gantryTopY + BAG_CONSTANTS.anchorY) * 0.5, 0);
    this.heavyBagGroup.add(dropStem);

    const swivelMount = new THREE.Mesh(swivelGeo, chromeMat);
    swivelMount.position.set(0, BAG_CONSTANTS.anchorY, 0);
    this.heavyBagGroup.add(swivelMount);

    // Articulated Swinging Pendulum Pivot at BAG_CONSTANTS.anchorY
    this.bagPivot = new THREE.Group();
    this.bagPivot.position.set(0, BAG_CONSTANTS.anchorY, 0);
    this.heavyBagGroup.add(this.bagPivot);

    // 4-Link Steel Suspension Chain
    const linkGeo = new THREE.TorusGeometry(0.042, 0.011, 8, 16);
    const ringGeo = new THREE.TorusGeometry(0.062, 0.014, 8, 18);
    const strapGeo = new THREE.BoxGeometry(0.036, 0.24, 0.016);
    this.disposables.push(linkGeo, ringGeo, strapGeo);

    for (let i = 0; i < 4; i++) {
      const link = new THREE.Mesh(linkGeo, chromeMat);
      link.position.y = -0.09 - i * 0.135;
      if (i % 2 === 1) link.rotation.y = Math.PI / 2;
      link.castShadow = true;
      this.bagPivot.add(link);
    }

    const shackleRing = new THREE.Mesh(ringGeo, chromeMat);
    shackleRing.position.y = -0.6;
    this.bagPivot.add(shackleRing);

    // 4 Nylon Harness Straps descending onto the heavy bag collar
    for (let i = 0; i < 4; i++) {
      const ang = (i / 4) * Math.PI * 2 + Math.PI / 4;
      const strap = new THREE.Mesh(strapGeo, strapMat);
      strap.position.set(Math.cos(ang) * 0.095, -0.71, Math.sin(ang) * 0.095);
      strap.rotation.y = -ang;
      strap.rotation.z = -0.34;
      this.bagPivot.add(strap);
    }

    // Heavy Bag Body Group
    this.bagBodyGroup = new THREE.Group();
    this.bagBodyGroup.position.set(0, -BAG_CONSTANTS.bagCenterOffset, 0);
    this.bagPivot.add(this.bagBodyGroup);

    const cylLen = BAG_CONSTANTS.bagLength - 0.12;
    const cylGeo = new THREE.CylinderGeometry(
      BAG_CONSTANTS.bagRadius,
      BAG_CONSTANTS.bagRadius * 1.03,
      cylLen,
      24,
      6
    );
    const capGeo = new THREE.SphereGeometry(BAG_CONSTANTS.bagRadius, 20, 12);
    const wireGeo = new THREE.CylinderGeometry(
      BAG_CONSTANTS.bagRadius + 0.015,
      BAG_CONSTANTS.bagRadius + 0.015,
      BAG_CONSTANTS.bagLength,
      14,
      1,
      true
    );
    const wireMat = new THREE.MeshBasicMaterial({
      color: '#e8c34a',
      wireframe: true,
      transparent: true,
      opacity: 0.65,
    });
    this.disposables.push(cylGeo, capGeo, wireGeo, wireMat);

    this.bagMesh = new THREE.Mesh(cylGeo, this.bagLeatherMat);
    this.bagMesh.castShadow = true;
    this.bagMesh.receiveShadow = true;
    this.bagBodyGroup.add(this.bagMesh);

    const topCap = new THREE.Mesh(capGeo, capMat);
    topCap.scale.set(1, 0.36, 1);
    topCap.position.y = cylLen * 0.5;
    topCap.castShadow = true;
    this.bagBodyGroup.add(topCap);

    const botCap = new THREE.Mesh(capGeo, capMat);
    botCap.scale.set(1.03, 0.42, 1.03);
    botCap.position.y = -cylLen * 0.5;
    botCap.castShadow = true;
    this.bagBodyGroup.add(botCap);

    this.bagHitboxWire = new THREE.Mesh(wireGeo, wireMat);
    this.bagHitboxWire.visible = false;
    this.bagBodyGroup.add(this.bagHitboxWire);
  }

  private buildCrowd(): void {
    const specGeo = new THREE.CapsuleGeometry(0.2, 0.42, 4, 8);
    const specMat = new THREE.MeshStandardMaterial({
      color: '#ffffff',
      roughness: 0.82,
      metalness: 0.05,
    });
    this.disposables.push(specGeo, specMat);

    this.crowdMesh = new THREE.InstancedMesh(specGeo, specMat, CROWD_COUNT);
    const color = new THREE.Color();

    for (let i = 0; i < CROWD_COUNT; i++) {
      const tier = i < 100 ? 0 : 1;
      const ringCount = tier === 0 ? 100 : 120;
      const idx = tier === 0 ? i : i - 100;
      const angle = (idx / ringCount) * Math.PI * 2 + (tier * 0.04) + (Math.random() - 0.5) * 0.03;
      const radius = (tier === 0 ? 7.4 : 9.8) + (Math.random() - 0.5) * 0.85;
      const baseY = tier === 0 ? 0.15 : 1.05;

      const x = Math.cos(angle) * radius;
      const z = Math.sin(angle) * radius;

      this.crowdData.push({
        baseX: x,
        baseY,
        baseZ: z,
        yaw: Math.atan2(-x, -z),
        phase: Math.random() * Math.PI * 2,
        scale: 0.88 + Math.random() * 0.25,
      });

      // Subtle fight-night apparel palette
      const roll = Math.random();
      if (roll < 0.12) color.set('#8f1d28');
      else if (roll < 0.22) color.set('#374151');
      else color.setHex(0x161820).offsetHSL(0, 0, Math.random() * 0.06);
      this.crowdMesh.setColorAt(i, color);
    }

    if (this.crowdMesh.instanceColor) this.crowdMesh.instanceColor.needsUpdate = true;
    this.scene.add(this.crowdMesh);
  }

  private buildFxPools(): void {
    // Blood Puddles (polygonOffset avoids Z-fighting with mat)
    const bloodGeo = new THREE.CircleGeometry(1, 14);
    this.disposables.push(bloodGeo);
    for (let i = 0; i < MAX_BLOOD_POOL; i++) {
      const mat = new THREE.MeshBasicMaterial({
        color: '#6b0f18',
        transparent: true,
        opacity: 0.5,
        depthWrite: false,
        polygonOffset: true,
        polygonOffsetFactor: -2,
        polygonOffsetUnits: -2,
      });
      this.disposables.push(mat);
      const mesh = new THREE.Mesh(bloodGeo, mat);
      mesh.rotation.x = -Math.PI / 2;
      mesh.position.y = OCTAGON_FLOOR_Y + 0.004;
      mesh.visible = false;
      this.scene.add(mesh);
      this.bloodPool.push(mesh);
    }

    // Impact Sparks & Blood Droplets
    const partGeo = new THREE.SphereGeometry(1, 6, 6);
    this.disposables.push(partGeo);
    for (let i = 0; i < MAX_PARTICLES; i++) {
      const mat = new THREE.MeshBasicMaterial({ color: '#ffffff', transparent: true, opacity: 1 });
      this.disposables.push(mat);
      const mesh = new THREE.Mesh(partGeo, mat);
      mesh.visible = false;
      this.scene.add(mesh);
      this.particlePool.push(mesh);
    }

    // Strike Trails
    const trailGeo = new THREE.SphereGeometry(1, 8, 6);
    this.disposables.push(trailGeo);
    for (let i = 0; i < MAX_TRAILS; i++) {
      const mat = new THREE.MeshBasicMaterial({
        color: '#ffffff',
        transparent: true,
        opacity: 0.4,
        depthWrite: false,
      });
      this.disposables.push(mat);
      const mesh = new THREE.Mesh(trailGeo, mat);
      mesh.visible = false;
      this.scene.add(mesh);
      this.trailPool.push(mesh);
    }
  }

  private ensureFighterRigs(state: SimulationRenderState3D): void {
    const pSig = `${state.player.appearance.shortsColor}|${state.player.appearance.skinColor}|${state.player.appearance.hairStyle}`;
    if (!this.playerRig || this.lastPlayerSig !== pSig) {
      if (this.playerRig) {
        this.scene.remove(this.playerRig.root, this.playerRig.ragdollGroup, this.playerRig.hitboxStrike);
        this.playerRig.disposables.forEach((d) => d.dispose());
      }
      this.playerRig = buildFighterRig3D(state.player.appearance, true);
      this.scene.add(
        this.playerRig.root,
        this.playerRig.ragdollGroup,
        this.playerRig.hitboxStrike
      );
      this.lastPlayerSig = pSig;
    }

    const oSig = `${state.opponent.appearance.shortsColor}|${state.opponent.appearance.skinColor}|${state.opponent.appearance.hairStyle}`;
    if (!this.opponentRig || this.lastOppSig !== oSig) {
      if (this.opponentRig) {
        this.scene.remove(
          this.opponentRig.root,
          this.opponentRig.ragdollGroup,
          this.opponentRig.hitboxStrike
        );
        this.opponentRig.disposables.forEach((d) => d.dispose());
      }
      this.opponentRig = buildFighterRig3D(state.opponent.appearance, false);
      this.scene.add(
        this.opponentRig.root,
        this.opponentRig.ragdollGroup,
        this.opponentRig.hitboxStrike
      );
      this.lastOppSig = oSig;
    }
  }

  public render(state: SimulationRenderState3D, timeSec: number, dt: number): void {
    const safeDtMs = clamp(dt * 1000, 1, 200);
    this.frameHistoryMs.push(safeDtMs);
    if (this.frameHistoryMs.length > FRAME_HISTORY_MAX) {
      this.frameHistoryMs.shift();
    }

    this.ensureFighterRigs(state);
    if (!this.playerRig || !this.opponentRig) return;

    // Heavy Bag vs Opponent visibility & rig sync
    this.heavyBagGroup.visible = state.heavyBagMode;
    if (state.heavyBagMode) {
      this.opponentRig.root.visible = false;
      this.opponentRig.ragdollGroup.visible = false;
      this.opponentRig.hitboxStrike.visible = false;

      const bag = state.bagState;
      this.bagPivot.rotation.set(-bag.angleZ, 0, bag.angleX, 'XYZ');
      this.bagBodyGroup.rotation.y = bag.spinAngle;
      const squash = bag.dentAmount * 0.11;
      this.bagBodyGroup.scale.set(1 - squash, 1 + squash * 0.45, 1 - squash);
      if (bag.bagHitFlash > 0) {
        this.bagLeatherMat.emissive.set('#e8c34a');
        this.bagLeatherMat.emissiveIntensity = Math.min(0.42, bag.bagHitFlash * 3.0);
      } else {
        this.bagLeatherMat.emissive.setHex(0x000000);
        this.bagLeatherMat.emissiveIntensity = 0;
      }
      this.bagHitboxWire.visible = state.showHitboxes;

      updateFighterPose3D(
        this.playerRig,
        state.player,
        true,
        'STANDING',
        true,
        true,
        0,
        state.showHitboxes,
        timeSec
      );
    } else if (
      (state.koPhase === 'FALL' || state.koPhase === 'SETTLE') &&
      state.ragdoll
    ) {
      if (state.koVictimIsPlayer) {
        syncRigToRagdoll3D(this.playerRig, state.ragdoll, state.showHitboxes);
        updateFighterPose3D(
          this.opponentRig,
          state.opponent,
          false,
          'STANDING',
          false,
          false,
          0,
          state.showHitboxes,
          timeSec
        );
      } else {
        updateFighterPose3D(
          this.playerRig,
          state.player,
          true,
          'STANDING',
          true,
          true,
          0,
          state.showHitboxes,
          timeSec
        );
        syncRigToRagdoll3D(this.opponentRig, state.ragdoll, state.showHitboxes);
      }
    } else {
      updateFighterPose3D(
        this.playerRig,
        state.player,
        true,
        state.groundPosition,
        state.groundTopIsPlayer,
        state.submissionAttackerIsPlayer,
        state.submissionProgress,
        state.showHitboxes,
        timeSec,
        state.groundTransitionFrom,
        state.groundTransitionTo,
        state.groundTransitionProgress,
        state.groundTransitionName
      );
      updateFighterPose3D(
        this.opponentRig,
        state.opponent,
        false,
        state.groundPosition,
        state.groundTopIsPlayer,
        state.submissionAttackerIsPlayer,
        state.submissionProgress,
        state.showHitboxes,
        timeSec,
        state.groundTransitionFrom,
        state.groundTransitionTo,
        state.groundTransitionProgress,
        state.groundTransitionName
      );
      this.alignGroundPair(state);
    }

    // Update FX Pools (Blood stains, Particles, Strike trails)
    for (let i = 0; i < MAX_BLOOD_POOL; i++) {
      const m = this.bloodPool[i];
      if (i < state.bloodStains.length) {
        const s = state.bloodStains[i];
        m.visible = true;
        m.position.set(s.x, OCTAGON_FLOOR_Y + 0.004, s.z);
        m.scale.setScalar(s.radius);
        (m.material as THREE.MeshBasicMaterial).opacity = s.alpha;
      } else {
        m.visible = false;
      }
    }

    for (let i = 0; i < MAX_PARTICLES; i++) {
      const m = this.particlePool[i];
      if (i < state.particles.length) {
        const p = state.particles[i];
        m.visible = true;
        m.position.set(p.x, p.y, p.z);
        m.scale.setScalar(p.size);
        const mat = m.material as THREE.MeshBasicMaterial;
        mat.color.set(p.color);
        mat.opacity = clamp(p.life / Math.max(0.01, p.maxLife), 0, 1);
      } else {
        m.visible = false;
      }
    }

    for (let i = 0; i < MAX_TRAILS; i++) {
      const m = this.trailPool[i];
      if (i < state.strikeTrails.length) {
        const t = state.strikeTrails[i];
        m.visible = true;
        m.position.set(t.x, t.y, t.z);
        m.scale.setScalar(t.radius);
        const mat = m.material as THREE.MeshBasicMaterial;
        mat.color.set(t.color);
        mat.opacity = clamp(t.alpha, 0, 1);
      } else {
        m.visible = false;
      }
    }

    // Crowd reactive bounce
    const bounceAmp = 0.02 + state.crowdEnergy * 0.14;
    const bounceFreq = 3.2 + state.crowdEnergy * 6.5;
    for (let i = 0; i < this.activeCrowdCount; i++) {
      const d = this.crowdData[i];
      const yOff = Math.abs(Math.sin(timeSec * bounceFreq + d.phase)) * bounceAmp;
      this.dummy.position.set(d.baseX, d.baseY + yOff, d.baseZ);
      this.dummy.rotation.set(0, d.yaw, 0);
      this.dummy.scale.setScalar(d.scale);
      this.dummy.updateMatrix();
      this.crowdMesh.setMatrixAt(i, this.dummy.matrix);
    }
    this.crowdMesh.instanceMatrix.needsUpdate = true;

    // Dynamic Broadcast Camera Tracking
    this.updateBroadcastCamera(state, timeSec, dt);

    // Ghost foreground cage panels facing camera so sightlines remain crystal clear
    const camAngle = Math.atan2(this.camera.position.x, this.camera.position.z);
    for (let i = 0; i < this.cagePanelMats.length; i++) {
      let diff = Math.abs(this.cagePanelAngles[i] - camAngle);
      if (diff > Math.PI) diff = Math.PI * 2 - diff;
      const targetOpacity = diff < 0.72 ? 0.16 : diff < 1.2 ? 0.45 : 0.88;
      this.cagePanelMats[i].opacity = lerp(this.cagePanelMats[i].opacity, targetOpacity, 0.2);
    }

    this.renderer.render(this.scene, this.camera);

    // Software WebGL GPU pacing fence
    if (this.isSoftwareGl) {
      const gl = this.renderer.getContext() as WebGL2RenderingContext;
      if (gl && typeof gl.fenceSync === 'function') {
        const sync = gl.fenceSync(gl.SYNC_GPU_COMMANDS_COMPLETE, 0);
        if (sync) {
          gl.flush();
          gl.deleteSync(sync);
        }
      }
    }
  }

  /**
   * Ground combat is a paired interaction, not two independent root poses.
   * Rebuild both roots from one shared anchor after their local articulation
   * has been evaluated. Each position gets its own footprint so side control
   * can be offset across the defender's torso while mount stays centered.
   */
  private alignGroundPair(state: SimulationRenderState3D): void {
    if (
      state.groundPosition === 'STANDING' ||
      !this.playerRig ||
      !this.opponentRig
    ) {
      return;
    }

    const topIsPlayer =
      state.groundPosition === 'SUBMISSION'
        ? state.submissionAttackerIsPlayer
        : state.groundTopIsPlayer;
    const topState = topIsPlayer ? state.player : state.opponent;
    const topRig = topIsPlayer ? this.playerRig : this.opponentRig;
    const bottomRig = topIsPlayer ? this.opponentRig : this.playerRig;

    const centerX = (state.player.position.x + state.opponent.position.x) * 0.5;
    const centerZ = (state.player.position.z + state.opponent.position.z) * 0.5;
    const lateralX = Math.cos(topState.yaw);
    const lateralZ = -Math.sin(topState.yaw);

    // Keep the hips over one another in closed guard and mount. Side
    // control needs a wider top-fighter footprint because the torso is
    // rotated perpendicular; half guard keeps only a modest lateral bias.
    let topOffset = 0.08;
    let bottomOffset = -0.08;
    if (state.groundPosition === 'MOUNT') {
      topOffset = 0.025;
      bottomOffset = -0.025;
    } else if (state.groundPosition === 'SIDE_CONTROL') {
      topOffset = 0.24;
      bottomOffset = -0.035;
    } else if (state.groundPosition === 'HALF_GUARD') {
      topOffset = 0.14;
      bottomOffset = -0.07;
    } else if (state.groundPosition === 'SUBMISSION') {
      topOffset = 0.14;
      bottomOffset = -0.06;
    }

    let transition = 1;
    if (state.groundTransitionFrom === 'STANDING') {
      const t = clamp(state.groundTransitionProgress, 0, 1);
      transition = t * t * (3 - 2 * t);
    } else if (state.groundTransitionTo === 'STANDING') {
      const t = clamp(state.groundTransitionProgress, 0, 1);
      transition = 1 - t * t * (3 - 2 * t);
    }

    topRig.root.position.set(
      centerX + lateralX * topOffset * transition,
      OCTAGON_FLOOR_Y,
      centerZ + lateralZ * topOffset * transition
    );
    bottomRig.root.position.set(
      centerX + lateralX * bottomOffset * transition,
      OCTAGON_FLOOR_Y,
      centerZ + lateralZ * bottomOffset * transition
    );

    if (transition > 0.82) {
      this.solveGroundTopLegContacts(topRig, state.groundPosition, transition);
      if ((topState.groundStrikeProgress ?? 0) < 0.04) {
        this.solveGroundTopArmContacts(topRig, state.groundPosition, transition);
      }
    }
  }

  /**
   * Place the top fighter's knees and feet in a stable grappling base.
   * The existing animation still supplies torso/arm motion; these two-bone
   * solutions keep the lower body planted instead of letting Euler rotations
   * swing a knee through the bottom fighter's head or chest.
   */
  private solveGroundTopLegContacts(
    rig: FighterRig3D,
    position: SimulationRenderState3D['groundPosition'],
    blend: number
  ): void {
    if (position === 'STANDING') return;

    const root = rig.root;
    const pelvis = rig.pelvis;
    root.updateWorldMatrix(true, false);
    pelvis.updateWorldMatrix(true, false);
    const targets = _groundLegTargets[position];

    const solveLeg = (
      leg: FighterRig3D['leadLeg'],
      side: 1 | -1,
      kneeTarget: number[],
      ankleTarget: number[]
    ): void => {
      _groundHip.set(side * RIG_DIMS.hipX, RIG_DIMS.hipY, 0);
      _groundWorldTarget.set(kneeTarget[0], kneeTarget[1], kneeTarget[2]);
      root.localToWorld(_groundWorldTarget);
      pelvis.worldToLocal(_groundKnee.copy(_groundWorldTarget));

      _groundWorldTarget.set(ankleTarget[0], ankleTarget[1], ankleTarget[2]);
      root.localToWorld(_groundWorldTarget);
      pelvis.worldToLocal(_groundAnkle.copy(_groundWorldTarget));

      // Law-of-cosines two-bone IK: ankle is the endpoint and the knee
      // target is the pole selecting the bend plane.
      _groundUpperDirection.subVectors(_groundAnkle, _groundHip);
      let reach = _groundUpperDirection.length();
      if (reach < 1e-4) return;
      const upperLen = RIG_DIMS.thighLen;
      const lowerLen = RIG_DIMS.shinLen;
      reach = clamp(reach, Math.abs(upperLen - lowerLen) + 1e-4, upperLen + lowerLen - 1e-4);
      _groundUpperDirection.normalize();
      _groundAnkle.copy(_groundHip).addScaledVector(_groundUpperDirection, reach);
      _groundPole.subVectors(_groundKnee, _groundHip);
      _groundPole.addScaledVector(_groundUpperDirection, -_groundPole.dot(_groundUpperDirection));
      if (_groundPole.lengthSq() < 1e-5) {
        _groundPole.set(0, 0, 1);
        _groundPole.addScaledVector(_groundUpperDirection, -_groundPole.dot(_groundUpperDirection));
      }
      if (_groundPole.lengthSq() < 1e-5) _groundPole.set(1, 0, 0);
      _groundPole.normalize();

      const along = (upperLen * upperLen - lowerLen * lowerLen + reach * reach) / (2 * reach);
      const height = Math.sqrt(Math.max(0, upperLen * upperLen - along * along));
      _groundSolvedJoint.copy(_groundHip)
        .addScaledVector(_groundUpperDirection, along)
        .addScaledVector(_groundPole, height);
      _groundUpperDirection.subVectors(_groundSolvedJoint, _groundHip).normalize();
      _groundLowerDirection.subVectors(_groundAnkle, _groundSolvedJoint).normalize();

      leg.upper.position.copy(_groundHip);
      leg.upper.quaternion.setFromUnitVectors(_groundDown, _groundUpperDirection);
      _groundInverse.copy(leg.upper.quaternion).invert();
      _groundLowerDirection.applyQuaternion(_groundInverse);
      leg.lower.position.set(0, -RIG_DIMS.thighLen, 0);
      leg.lower.quaternion.setFromUnitVectors(_groundDown, _groundLowerDirection);
      leg.end.position.set(0, -RIG_DIMS.shinLen, 0);
    };

    const apply = (
      leg: FighterRig3D['leadLeg'],
      side: 1 | -1,
      knee: number[],
      ankle: number[]
    ): void => {
      _groundOldPosition.copy(leg.upper.position);
      _groundOldUpper.copy(leg.upper.quaternion);
      _groundOldLower.copy(leg.lower.quaternion);
      _groundOldEnd.copy(leg.end.position);
      solveLeg(leg, side, knee, ankle);
      leg.upper.position.lerp(_groundOldPosition, 1 - blend);
      leg.upper.quaternion.slerp(_groundOldUpper, 1 - blend);
      leg.lower.quaternion.slerp(_groundOldLower, 1 - blend);
      leg.end.position.lerp(_groundOldEnd, 1 - blend);
    };

    apply(rig.leadLeg, 1, targets.leadKnee, targets.leadAnkle);
    apply(rig.rearLeg, -1, targets.rearKnee, targets.rearAnkle);
  }

  /**
   * Post the top fighter's gloves against the opponent/mat with a deterministic
   * two-segment arm solve. Ground-and-pound owns the arms during its strike
   * phase, so contact posing never suppresses a live hammerfist or hook.
   */
  private solveGroundTopArmContacts(
    rig: FighterRig3D,
    position: SimulationRenderState3D['groundPosition'],
    blend: number
  ): void {
    if (position === 'STANDING') return;

    rig.root.updateWorldMatrix(true, false);
    rig.torsoGroup.updateWorldMatrix(true, false);
    const targets = _groundArmTargets[position];

    const solveArm = (
      arm: FighterRig3D['leadArm'],
      side: 1 | -1,
      target: number[]
    ): void => {
      _groundShoulder.set(side * RIG_DIMS.shoulderX, RIG_DIMS.shoulderY, 0);
      _groundWorldTarget.set(target[0], target[1], target[2]);
      rig.root.localToWorld(_groundWorldTarget);
      rig.torsoGroup.worldToLocal(_groundWrist.copy(_groundWorldTarget));

      _groundArmUpperDirection.subVectors(_groundWrist, _groundShoulder);
      let reach = _groundArmUpperDirection.length();
      if (reach < 1e-4) return;
      const upperLen = RIG_DIMS.upperArmLen;
      const lowerLen = 0.255;
      reach = clamp(reach, Math.abs(upperLen - lowerLen) + 1e-4, upperLen + lowerLen - 1e-4);
      _groundArmUpperDirection.normalize();
      _groundWrist.copy(_groundShoulder).addScaledVector(_groundArmUpperDirection, reach);

      _groundArmPole.set(side, 0, 0);
      _groundArmPole.addScaledVector(
        _groundArmUpperDirection,
        -_groundArmPole.dot(_groundArmUpperDirection)
      );
      if (_groundArmPole.lengthSq() < 1e-4) {
        _groundArmPole.set(0, 0, 1);
        _groundArmPole.addScaledVector(
          _groundArmUpperDirection,
          -_groundArmPole.dot(_groundArmUpperDirection)
        );
      }
      if (_groundArmPole.lengthSq() < 1e-4) _groundArmPole.set(1, 0, 0);
      _groundArmPole.normalize();

      const along = (upperLen * upperLen - lowerLen * lowerLen + reach * reach) / (2 * reach);
      const height = Math.sqrt(Math.max(0, upperLen * upperLen - along * along));
      _groundElbow.copy(_groundShoulder)
        .addScaledVector(_groundArmUpperDirection, along)
        .addScaledVector(_groundArmPole, height);
      _groundArmUpperDirection.subVectors(_groundElbow, _groundShoulder).normalize();
      _groundArmLowerDirection.subVectors(_groundWrist, _groundElbow).normalize();

      arm.upper.position.copy(_groundShoulder);
      arm.upper.quaternion.setFromUnitVectors(_groundDown, _groundArmUpperDirection);
      _groundArmInverse.copy(arm.upper.quaternion).invert();
      _groundArmLowerDirection.applyQuaternion(_groundArmInverse);
      arm.lower.position.set(0, -RIG_DIMS.upperArmLen, 0);
      arm.lower.quaternion.setFromUnitVectors(_groundDown, _groundArmLowerDirection);
      arm.end.position.set(0, -0.25, 0);
    };

    const apply = (
      arm: FighterRig3D['leadArm'],
      side: 1 | -1,
      target: number[]
    ): void => {
      _groundOldPosition.copy(arm.upper.position);
      _groundOldUpper.copy(arm.upper.quaternion);
      _groundOldLower.copy(arm.lower.quaternion);
      _groundOldEnd.copy(arm.end.position);
      solveArm(arm, side, target);
      arm.upper.position.lerp(_groundOldPosition, 1 - blend);
      arm.upper.quaternion.slerp(_groundOldUpper, 1 - blend);
      arm.lower.quaternion.slerp(_groundOldLower, 1 - blend);
      arm.end.position.lerp(_groundOldEnd, 1 - blend);
    };

    apply(rig.leadArm, 1, targets.lead);
    apply(rig.rearArm, -1, targets.rear);
  }

  private updateBroadcastCamera(
    state: SimulationRenderState3D,
    timeSec: number,
    dt: number
  ): void {
    const pPos = state.player.position;
    const oPos = state.heavyBagMode
      ? { x: state.bagState.anchorX, y: 0, z: state.bagState.anchorZ }
      : state.opponent.position;
    const midX = (pPos.x + oPos.x) * 0.5;
    const midZ = (pPos.z + oPos.z) * 0.5;
    const fighterDist = Math.hypot(oPos.x - pPos.x, oPos.z - pPos.z);

    let desiredPosX: number;
    let desiredPosY: number;
    let desiredPosZ: number;
    let desiredLookX = midX;
    let desiredLookY = state.groundPosition !== 'STANDING' ? 0.46 : state.heavyBagMode ? 1.22 : 1.12;
    let desiredLookZ = midZ;

    if (
      (state.koPhase === 'FALL' || state.koPhase === 'SETTLE') &&
      state.ragdoll &&
      state.ragdoll.points.length > 8
    ) {
      const pelvis = state.ragdoll.points[8];
      this.koOrbitAngle += dt * 0.48;
      const az = state.cameraAzimuth + this.koOrbitAngle;
      desiredLookX = pelvis.x;
      desiredLookY = Math.max(0.28, pelvis.y + 0.18);
      desiredLookZ = pelvis.z;
      desiredPosX = pelvis.x + Math.sin(az) * 3.15;
      desiredPosY = 1.28;
      desiredPosZ = pelvis.z + Math.cos(az) * 3.15;
    } else {
      this.koOrbitAngle = 0;
      const isGround = state.groundPosition !== 'STANDING';
      const isSub = state.groundPosition === 'SUBMISSION';
      const camDist = state.heavyBagMode
        ? clamp(3.75 + (fighterDist - 1.2) * 0.65, 3.45, 4.85)
        : isSub
          ? 2.85
          : isGround
            ? 3.1
            : clamp(4.15 + (fighterDist - 1.5) * 0.72, 3.85, 5.45);
      const camHeight = isSub ? 1.45 : isGround ? 1.68 : state.heavyBagMode ? 2.12 : 2.35;
      desiredPosX = midX + Math.sin(state.cameraAzimuth) * camDist;
      desiredPosY = camHeight;
      desiredPosZ = midZ + Math.cos(state.cameraAzimuth) * camDist;
    }

    const smooth = 1 - Math.exp(-5.5 * Math.min(dt, 0.05));
    this.camPos.x = lerp(this.camPos.x, desiredPosX, smooth);
    this.camPos.y = lerp(this.camPos.y, desiredPosY, smooth);
    this.camPos.z = lerp(this.camPos.z, desiredPosZ, smooth);

    this.camLook.x = lerp(this.camLook.x, desiredLookX, smooth);
    this.camLook.y = lerp(this.camLook.y, desiredLookY, smooth);
    this.camLook.z = lerp(this.camLook.z, desiredLookZ, smooth);

    let shakeX = 0;
    let shakeY = 0;
    if (state.shakeTimer > 0 && state.shakeStrength > 0) {
      const amp = state.shakeStrength * (state.shakeTimer / 0.14);
      shakeX = Math.sin(timeSec * 64) * amp;
      shakeY = Math.cos(timeSec * 77) * amp * 0.8;
    }

    this.camera.position.set(this.camPos.x + shakeX, this.camPos.y + shakeY, this.camPos.z);
    this.camera.lookAt(this.camLook.x, this.camLook.y, this.camLook.z);
  }

  public dispose(): void {
    this.renderer.domElement.removeEventListener('webglcontextlost', this.handleContextLost);
    this.renderer.domElement.removeEventListener(
      'webglcontextrestored',
      this.handleContextRestored
    );

    if (this.playerRig) {
      this.playerRig.disposables.forEach((d) => d.dispose());
    }
    if (this.opponentRig) {
      this.opponentRig.disposables.forEach((d) => d.dispose());
    }
    this.disposables.forEach((d) => d.dispose());
    this.envRenderTarget.dispose();
    this.pmremGenerator.dispose();
    this.renderer.dispose();
    if (this.renderer.domElement.parentElement === this.container) {
      this.container.removeChild(this.renderer.domElement);
    }
  }
}
