import * as THREE from 'three';
import {
  HEAD_LOCAL_HEIGHT,
  HEAD_RADIUS,
  OCTAGON_FLOOR_Y,
  PLAYER_ATTACKS,
  TORSO_BOTTOM_Y,
  TORSO_RADIUS,
  TORSO_TOP_Y,
} from './constants';
import { FighterRenderState3D } from './engine';
import { computeFighterHurtboxes3D, evaluateFighterPose3D, RIG_DIMS } from './kinematics3d';
import { getStrikeWorldContact3D } from './math';
import {
  FighterAppearance,
  GroundPosition,
  GroundTransitionName,
  KORagdollJoint,
  RagdollState3D,
} from './types';

// Pre-allocated scratch objects to eliminate per-frame GC churn
const _up = new THREE.Vector3(0, 1, 0);
const _vA = new THREE.Vector3();
const _vB = new THREE.Vector3();
const _dir = new THREE.Vector3();
const _mid = new THREE.Vector3();
const _quat = new THREE.Quaternion();
const _headUp = new THREE.Vector3();
const _headRight = new THREE.Vector3();
const _headForward = new THREE.Vector3();
const _headBasis = new THREE.Matrix4();

interface LimbSegments {
  upper: THREE.Group;
  upperMesh: THREE.Mesh;
  lower: THREE.Group;
  lowerMesh: THREE.Mesh;
  end: THREE.Group;
}

export interface FighterRig3D {
  root: THREE.Group;
  bodyGroup: THREE.Group;
  pelvis: THREE.Group;
  torsoGroup: THREE.Group;
  headGroup: THREE.Group;
  swellLeft: THREE.Mesh;
  swellRight: THREE.Mesh;
  cuts: THREE.Mesh[];
  leadArm: LimbSegments;
  rearArm: LimbSegments;
  leadLeg: LimbSegments;
  rearLeg: LimbSegments;
  ragdollGroup: THREE.Group;
  ragdollJoints: THREE.Mesh[];
  ragdollBones: THREE.Mesh[];
  hitboxGroup: THREE.Group;
  headWire: THREE.Mesh;
  torsoWire: THREE.Mesh;
  hitboxStrike: THREE.Mesh;
  skinMat: THREE.MeshStandardMaterial;
  shortsMat: THREE.MeshStandardMaterial;
  gloveMat: THREE.MeshStandardMaterial;
  hairMat: THREE.MeshStandardMaterial;
  disposables: Array<{ dispose: () => void }>;
}

function smoothstep01(edge0: number, edge1: number, x: number): number {
  const t = Math.max(0, Math.min(1, (x - edge0) / Math.max(1e-5, edge1 - edge0)));
  return t * t * (3 - 2 * t);
}

/**
 * Procedural athletic ripstop fabric micro-weave roughness/bump texture for MMA fight shorts.
 */
function createRipstopFabricTexture(): THREE.CanvasTexture | null {
  if (typeof document === 'undefined') return null;
  const canvas = document.createElement('canvas');
  canvas.width = 128;
  canvas.height = 128;
  const ctx = canvas.getContext('2d');
  if (!ctx) return null;

  ctx.fillStyle = '#d4d4d4';
  ctx.fillRect(0, 0, 128, 128);
  for (let y = 0; y < 128; y += 4) {
    for (let x = 0; x < 128; x += 4) {
      const alt = ((x + y) >> 2) & 1;
      ctx.fillStyle = alt ? '#e4e4e4' : '#c0c0c0';
      ctx.fillRect(x, y, 2, 2);
      ctx.fillRect(x + 2, y + 2, 2, 2);
    }
  }
  const tex = new THREE.CanvasTexture(canvas);
  tex.wrapS = THREE.RepeatWrapping;
  tex.wrapT = THREE.RepeatWrapping;
  tex.repeat.set(6, 6);
  tex.colorSpace = THREE.NoColorSpace;
  return tex;
}

/**
 * Builds a smooth high-polygon anatomical torso spanning from deep inside the pelvis
 * waistband (y = -0.105) up through the obliques, sculpted 6-pack abdomen, ribcage,
 * pectorals, latissimus V-taper, and trapezius collar (y = 0.50).
 */
function createSculptedTorsoGeometry(): THREE.BufferGeometry {
  const radialSegs = 52;
  const heightSegs = 32;
  const yMin = -0.105;
  const yMax = 0.505;

  const vertCount = (heightSegs + 1) * (radialSegs + 1);
  const positions = new Float32Array(vertCount * 3);
  const uvs = new Float32Array(vertCount * 2);
  const indices: number[] = [];

  for (let iy = 0; iy <= heightSegs; iy++) {
    const v = iy / heightSegs;
    const y = yMin + (yMax - yMin) * v;

    // Lateral width (rx) and front-back depth (rz) along athletic V-taper spine
    let rx: number;
    let rz: number;
    let zShift = 0;

    if (v < 0.22) {
      // Lower iliac / hip socket tucked smoothly into shorts waistband
      const k = smoothstep01(0, 0.22, v);
      rx = 0.152 - 0.006 * Math.sin(k * Math.PI) + 0.008 * k;
      rz = 0.102 + 0.004 * k;
      zShift = 0.004 * (1 - k);
    } else if (v < 0.54) {
      // Waist through external obliques and lower ribcage
      const k = smoothstep01(0.22, 0.54, v);
      rx = 0.156 + 0.036 * k;
      rz = 0.106 + 0.016 * k;
      zShift = 0.006 * k;
    } else if (v < 0.85) {
      // Broad pectorals & wide latissimus V-flare
      const k = smoothstep01(0.54, 0.85, v);
      rx = 0.192 + 0.042 * Math.sin(k * Math.PI * 0.65);
      rz = 0.122 + 0.011 * Math.sin(k * Math.PI * 0.72);
      zShift = 0.008;
    } else {
      // Trapezius & collarbone slope narrowing cleanly into the neck
      const k = smoothstep01(0.85, 1.0, v);
      rx = 0.228 * (1 - k) + 0.088 * k;
      rz = 0.126 * (1 - k) + 0.082 * k;
      zShift = 0.008 * (1 - k) + 0.01 * k;
    }

    for (let ix = 0; ix <= radialSegs; ix++) {
      const u = ix / radialSegs;
      const theta = u * Math.PI * 2;
      const cosT = Math.cos(theta);
      const sinT = Math.sin(theta); // +sinT = +Z chest/abs, -sinT = -Z spine/lats

      let x = cosT * rx;
      let z = sinT * rz + zShift;

      // Sculpted anatomical muscle relief
      // 1. Pectoral chest plates & sternum cleft (upper front)
      if (sinT > 0.12 && v > 0.54 && v < 0.88) {
        const pecHeight = Math.sin(smoothstep01(0.54, 0.88, v) * Math.PI);
        const sideLobe = Math.pow(Math.sin(Math.min(1, Math.abs(cosT) * 1.45) * Math.PI * 0.68), 0.9);
        const sternumGroove = Math.exp(-Math.pow(cosT / 0.16, 2)) * 0.012;
        z += (0.024 * sideLobe - sternumGroove) * pecHeight * sinT;
      }

      // 2. Sculpted 6-pack rectus abdominis & central linea alba (mid-lower front)
      if (sinT > 0.2 && v > 0.14 && v < 0.58) {
        const abBand = Math.sin(smoothstep01(0.14, 0.58, v) * Math.PI);
        const twinRidge = Math.exp(-Math.pow((Math.abs(cosT) - 0.28) / 0.22, 2));
        const midline = Math.exp(-Math.pow(cosT / 0.11, 2));
        const segments = 0.72 + 0.28 * Math.cos((v - 0.34) * 42);
        z += (0.011 * twinRidge * segments - 0.006 * midline) * abBand * sinT;
      }

      // 3. External oblique athletic V-line flanking waist
      if (v > 0.12 && v < 0.5) {
        const obBand = Math.sin(smoothstep01(0.12, 0.5, v) * Math.PI);
        const sideFactor = Math.pow(Math.abs(cosT), 2.2) * (sinT > -0.35 ? 1 : 0.45);
        x += Math.sign(cosT) * 0.009 * sideFactor * obBand;
      }

      // 4. Latissimus dorsi back flare & spinal erector furrow
      if (sinT < -0.05 && v > 0.4 && v < 0.84) {
        const latBand = Math.sin(smoothstep01(0.4, 0.84, v) * Math.PI);
        const backBulge = Math.exp(-Math.pow((Math.abs(cosT) - 0.58) / 0.32, 2));
        const spineDip = Math.exp(-Math.pow(cosT / 0.15, 2));
        z -= (0.012 * backBulge - 0.008 * spineDip) * latBand * Math.abs(sinT);
      }

      const idx = iy * (radialSegs + 1) + ix;
      positions[idx * 3] = x;
      positions[idx * 3 + 1] = y;
      positions[idx * 3 + 2] = z;
      uvs[idx * 2] = u;
      uvs[idx * 2 + 1] = v;
    }
  }

  for (let iy = 0; iy < heightSegs; iy++) {
    for (let ix = 0; ix < radialSegs; ix++) {
      const a = iy * (radialSegs + 1) + ix;
      const b = a + 1;
      const c = a + (radialSegs + 1);
      const d = c + 1;
      indices.push(a, d, b);
      indices.push(a, c, d);
    }
  }

  const geo = new THREE.BufferGeometry();
  geo.setAttribute('position', new THREE.BufferAttribute(positions, 3));
  geo.setAttribute('uv', new THREE.BufferAttribute(uvs, 2));
  geo.setIndex(indices);
  geo.computeVertexNormals();
  return geo;
}

/**
 * Builds contoured high-poly athletic MMA shorts pelvic trunk that hugs the
 * iliac lower torso at the waistband (zero step/gap) and drapes naturally over glutes & hips.
 */
function createContouredShortsTrunkGeometry(): THREE.BufferGeometry {
  const radialSegs = 48;
  const heightSegs = 18;
  const yMin = -0.105;
  const yMax = 0.114;

  const vertCount = (heightSegs + 1) * (radialSegs + 1);
  const positions = new Float32Array(vertCount * 3);
  const uvs = new Float32Array(vertCount * 2);
  const indices: number[] = [];

  for (let iy = 0; iy <= heightSegs; iy++) {
    const v = iy / heightSegs;
    const y = yMin + (yMax - yMin) * v;

    // Seamless silhouette: wider fitted hip seat -> gently tapered snug waistband top
    let rx: number;
    let rz: number;
    let zShift = 0;
    if (v > 0.72) {
      // Top waistband tucking tightly into lower obliques/waist
      const k = smoothstep01(0.72, 1.0, v);
      rx = 0.174 * (1 - k) + 0.155 * k;
      rz = 0.122 * (1 - k) + 0.106 * k;
      zShift = 0.004 * k;
    } else {
      // Smooth hip & glute drape
      const k = smoothstep01(0.0, 0.72, v);
      rx = 0.184 - 0.01 * k;
      rz = 0.126 - 0.004 * k;
      zShift = -0.006 * (1 - k);
    }

    for (let ix = 0; ix <= radialSegs; ix++) {
      const u = ix / radialSegs;
      const theta = u * Math.PI * 2;
      const cosT = Math.cos(theta);
      const sinT = Math.sin(theta);

      // Subtle natural fabric tension & glute contour (-Z) + slight thigh saddle curve at bottom
      const gluteRelief = sinT < -0.15 && v < 0.75
        ? Math.exp(-Math.pow((Math.abs(cosT) - 0.42) / 0.34, 2)) * 0.014 * Math.abs(sinT)
        : 0;
      const fabricRipple = Math.sin(theta * 6 + v * 4) * 0.0022 * (1 - v);

      const x = cosT * (rx + fabricRipple);
      const z = sinT * (rz + fabricRipple) - gluteRelief + zShift;

      const idx = iy * (radialSegs + 1) + ix;
      positions[idx * 3] = x;
      positions[idx * 3 + 1] = y;
      positions[idx * 3 + 2] = z;
      uvs[idx * 2] = u;
      uvs[idx * 2 + 1] = v;
    }
  }

  for (let iy = 0; iy < heightSegs; iy++) {
    for (let ix = 0; ix < radialSegs; ix++) {
      const a = iy * (radialSegs + 1) + ix;
      const b = a + 1;
      const c = a + (radialSegs + 1);
      const d = c + 1;
      indices.push(a, d, b);
      indices.push(a, c, d);
    }
  }

  const geo = new THREE.BufferGeometry();
  geo.setAttribute('position', new THREE.BufferAttribute(positions, 3));
  geo.setAttribute('uv', new THREE.BufferAttribute(uvs, 2));
  geo.setIndex(indices);
  geo.computeVertexNormals();
  return geo;
}

/**
 * Builds high-poly contoured waistband belt (tapered flush onto the lower torso).
 */
function createContouredWaistbandGeometry(): THREE.BufferGeometry {
  const radialSegs = 48;
  const heightSegs = 8;
  const yMin = 0.062;
  const yMax = 0.118;

  const vertCount = (heightSegs + 1) * (radialSegs + 1);
  const positions = new Float32Array(vertCount * 3);
  const uvs = new Float32Array(vertCount * 2);
  const indices: number[] = [];

  for (let iy = 0; iy <= heightSegs; iy++) {
    const v = iy / heightSegs;
    const y = yMin + (yMax - yMin) * v;
    const bulge = Math.sin(v * Math.PI) * 0.004;
    const rx = 0.168 - 0.011 * v + bulge;
    const rz = 0.118 - 0.009 * v + bulge;

    for (let ix = 0; ix <= radialSegs; ix++) {
      const u = ix / radialSegs;
      const theta = u * Math.PI * 2;
      const idx = iy * (radialSegs + 1) + ix;
      positions[idx * 3] = Math.cos(theta) * rx;
      positions[idx * 3 + 1] = y;
      positions[idx * 3 + 2] = Math.sin(theta) * rz + 0.003;
      uvs[idx * 2] = u;
      uvs[idx * 2 + 1] = v;
    }
  }

  for (let iy = 0; iy < heightSegs; iy++) {
    for (let ix = 0; ix < radialSegs; ix++) {
      const a = iy * (radialSegs + 1) + ix;
      const b = a + 1;
      const c = a + (radialSegs + 1);
      const d = c + 1;
      indices.push(a, d, b);
      indices.push(a, c, d);
    }
  }

  const geo = new THREE.BufferGeometry();
  geo.setAttribute('position', new THREE.BufferAttribute(positions, 3));
  geo.setAttribute('uv', new THREE.BufferAttribute(uvs, 2));
  geo.setIndex(indices);
  geo.computeVertexNormals();
  return geo;
}

/**
 * Builds high-polygon contoured MMA fight-short leg sleeves with upward lateral
 * kick-slits on the outside thigh, eliminating stiff "dangling cylinder" edges.
 */
function createContouredShortSleeveGeometry(outerSideSign: number): THREE.BufferGeometry {
  const radialSegs = 40;
  const heightSegs = 16;
  const yTop = 0.045; // Extends inside pelvis drape so hip rotation never shows gap
  const yBottom = -0.245;

  const vertCount = (heightSegs + 1) * (radialSegs + 1);
  const positions = new Float32Array(vertCount * 3);
  const uvs = new Float32Array(vertCount * 2);
  const indices: number[] = [];

  for (let iy = 0; iy <= heightSegs; iy++) {
    const v = iy / heightSegs; // 0 = top inside hip, 1 = bottom cuff
    const rx = 0.102 + 0.006 * Math.sin(v * Math.PI * 0.7) - 0.004 * v;
    const rz = 0.108 + 0.005 * Math.sin(v * Math.PI * 0.6) - 0.004 * v;

    for (let ix = 0; ix <= radialSegs; ix++) {
      const u = ix / radialSegs;
      const theta = u * Math.PI * 2;
      const cosT = Math.cos(theta);
      const sinT = Math.sin(theta);

      // Authentic athletic MMA lateral V-slit cutaway on outer thigh face (cosT * outerSideSign > 0.6)
      const outerAlign = Math.max(0, cosT * outerSideSign - 0.58) / 0.42;
      const slitLift = outerAlign * outerAlign * 0.055 * v;
      const fold = Math.sin(theta * 5) * 0.0022 * v;

      const y = yTop + (yBottom - yTop) * v + slitLift;
      const x = cosT * (rx + fold);
      const z = sinT * (rz + fold);

      const idx = iy * (radialSegs + 1) + ix;
      positions[idx * 3] = x;
      positions[idx * 3 + 1] = y;
      positions[idx * 3 + 2] = z;
      uvs[idx * 2] = u;
      uvs[idx * 2 + 1] = v;
    }
  }

  for (let iy = 0; iy < heightSegs; iy++) {
    for (let ix = 0; ix < radialSegs; ix++) {
      const a = iy * (radialSegs + 1) + ix;
      const b = a + 1;
      const c = a + (radialSegs + 1);
      const d = c + 1;
      indices.push(a, b, d);
      indices.push(a, d, c);
    }
  }

  const geo = new THREE.BufferGeometry();
  geo.setAttribute('position', new THREE.BufferAttribute(positions, 3));
  geo.setAttribute('uv', new THREE.BufferAttribute(uvs, 2));
  geo.setIndex(indices);
  geo.computeVertexNormals();
  return geo;
}

/**
 * Builds sculpted high-poly limb muscle segments (deltoid/bicep, forearm flexors,
 * quad/hamstring thigh, and gastrocnemius calf) instead of plain tubes.
 */
function createSculptedLimbGeometry(
  length: number,
  topR: number,
  midR: number,
  botR: number,
  radialSegs: number,
  heightSegs: number,
  frontBulge: number,
  backBulge: number
): THREE.BufferGeometry {
  const vertCount = (heightSegs + 1) * (radialSegs + 1);
  const positions = new Float32Array(vertCount * 3);
  const uvs = new Float32Array(vertCount * 2);
  const indices: number[] = [];

  for (let iy = 0; iy <= heightSegs; iy++) {
    const v = iy / heightSegs; // 0 = top joint, 1 = bottom joint
    const y = -v * length;
    const curve = Math.sin(v * Math.PI);
    const baseR =
      v < 0.45
        ? THREE.MathUtils.lerp(topR, midR, smoothstep01(0, 0.45, v))
        : THREE.MathUtils.lerp(midR, botR, smoothstep01(0.45, 1.0, v));

    for (let ix = 0; ix <= radialSegs; ix++) {
      const u = ix / radialSegs;
      const theta = u * Math.PI * 2;
      const cosT = Math.cos(theta);
      const sinT = Math.sin(theta);

      const zOffset =
        (sinT > 0 ? frontBulge * sinT : backBulge * Math.abs(sinT)) * curve;
      const frontFace = Math.max(0, sinT);
      const sideMuscle = Math.exp(-Math.pow((Math.abs(cosT) - 0.52) / 0.2, 2));
      const muscleCenter = length > 0.35 ? 0.36 : 0.38;
      const muscleSpan = Math.exp(-Math.pow((v - muscleCenter) / 0.22, 2));
      const muscleRidge = (length > 0.35 ? 0.007 : 0.005) * muscleSpan * (0.35 + 0.65 * sideMuscle) * frontFace;
      const r = baseR + zOffset + muscleRidge;

      const idx = iy * (radialSegs + 1) + ix;
      positions[idx * 3] = cosT * r;
      positions[idx * 3 + 1] = y;
      positions[idx * 3 + 2] = sinT * (r + 0.005 * curve);
      uvs[idx * 2] = u;
      uvs[idx * 2 + 1] = v;
    }
  }

  for (let iy = 0; iy < heightSegs; iy++) {
    for (let ix = 0; ix < radialSegs; ix++) {
      const a = iy * (radialSegs + 1) + ix;
      const b = a + 1;
      const c = a + (radialSegs + 1);
      const d = c + 1;
      indices.push(a, b, d);
      indices.push(a, d, c);
    }
  }

  const geo = new THREE.BufferGeometry();
  geo.setAttribute('position', new THREE.BufferAttribute(positions, 3));
  geo.setAttribute('uv', new THREE.BufferAttribute(uvs, 2));
  geo.setIndex(indices);
  geo.computeVertexNormals();
  return geo;
}

export function buildFighterRig3D(
  appearance: FighterAppearance,
  isPlayerCorner: boolean
): FighterRig3D {
  const disposables: Array<{ dispose: () => void }> = [];

  const fabricTex = createRipstopFabricTexture();
  if (fabricTex) disposables.push(fabricTex);

  const skinMat = new THREE.MeshStandardMaterial({
    color: new THREE.Color(appearance.skinColor),
    roughness: 0.49,
    metalness: 0.04,
    // Ground poses rotate the torso onto its side/back. Render both sides so
    // inverted camera angles never expose a hollow-looking torso.
    side: THREE.DoubleSide,
  });
  const shortsMat = new THREE.MeshStandardMaterial({
    color: new THREE.Color(appearance.shortsColor),
    roughness: 0.66,
    metalness: 0.08,
    bumpMap: fabricTex,
    bumpScale: fabricTex ? 0.004 : 0,
    roughnessMap: fabricTex,
    side: THREE.DoubleSide,
  });
  const trimMat = new THREE.MeshStandardMaterial({
    color: new THREE.Color(isPlayerCorner ? '#f5f4f5' : '#e52d3a'),
    roughness: 0.36,
    metalness: 0.16,
  });
  const accentDarkMat = new THREE.MeshStandardMaterial({
    color: new THREE.Color('#131419'),
    roughness: 0.55,
    metalness: 0.12,
  });
  const gloveMat = new THREE.MeshStandardMaterial({
    color: new THREE.Color(appearance.gloveColor),
    roughness: 0.34,
    metalness: 0.08,
  });
  const tapeMat = new THREE.MeshStandardMaterial({
    color: new THREE.Color('#eae8ec'),
    roughness: 0.62,
    metalness: 0.02,
  });
  const hairMat = new THREE.MeshStandardMaterial({
    color: new THREE.Color(appearance.hairColor),
    roughness: 0.78,
    metalness: 0.04,
  });
  const eyeWhiteMat = new THREE.MeshStandardMaterial({
    color: new THREE.Color('#e8e4dc'),
    roughness: 0.34,
    metalness: 0,
  });
  const eyeMat = new THREE.MeshStandardMaterial({
    color: new THREE.Color('#131418'),
    roughness: 0.24,
    metalness: 0.02,
  });
  const swellMat = new THREE.MeshStandardMaterial({
    color: new THREE.Color('#9e404e'),
    roughness: 0.48,
    metalness: 0.04,
  });
  const cutMat = new THREE.MeshStandardMaterial({
    color: new THREE.Color('#a31824'),
    roughness: 0.35,
    metalness: 0.05,
  });

  disposables.push(
    skinMat,
    shortsMat,
    trimMat,
    accentDarkMat,
    gloveMat,
    tapeMat,
    hairMat,
    eyeWhiteMat,
    eyeMat,
    swellMat,
    cutMat
  );

  const root = new THREE.Group();
  const bodyGroup = new THREE.Group();
  root.add(bodyGroup);

  // Pelvis & Detailed Contoured MMA Fight Shorts (y ~ 0.95)
  const pelvis = new THREE.Group();
  pelvis.position.set(0, RIG_DIMS.pelvisY, 0);
  bodyGroup.add(pelvis);

  const pelvisGeo = createContouredShortsTrunkGeometry();
  const bandGeo = createContouredWaistbandGeometry();
  const closureGeo = new THREE.BoxGeometry(0.11, 0.052, 0.022);
  const cordGeo = new THREE.CapsuleGeometry(0.0055, 0.045, 4, 8);
  const stripeSideGeo = new THREE.BoxGeometry(0.018, 0.145, 0.042);
  disposables.push(pelvisGeo, bandGeo, closureGeo, cordGeo, stripeSideGeo);

  const pelvisMesh = new THREE.Mesh(pelvisGeo, shortsMat);
  pelvisMesh.castShadow = true;
  pelvisMesh.receiveShadow = true;
  pelvis.add(pelvisMesh);

  const bandMesh = new THREE.Mesh(bandGeo, trimMat);
  bandMesh.castShadow = true;
  bandMesh.receiveShadow = true;
  pelvis.add(bandMesh);

  // Front Velcro closure flap & dual drawstring ties
  const closureMesh = new THREE.Mesh(closureGeo, accentDarkMat);
  closureMesh.position.set(0, 0.088, 0.114);
  closureMesh.castShadow = true;
  pelvis.add(closureMesh);

  const cordL = new THREE.Mesh(cordGeo, trimMat);
  cordL.position.set(-0.014, 0.055, 0.128);
  cordL.rotation.z = 0.22;
  cordL.rotation.x = -0.15;
  const cordR = new THREE.Mesh(cordGeo, trimMat);
  cordR.position.set(0.014, 0.055, 0.128);
  cordR.rotation.z = -0.22;
  cordR.rotation.x = -0.15;
  pelvis.add(cordL, cordR);

  // Corner side-panel trim accents on pelvis
  const sideStripeL = new THREE.Mesh(stripeSideGeo, trimMat);
  sideStripeL.position.set(0.175, -0.005, 0.0);
  sideStripeL.rotation.z = -0.06;
  const sideStripeR = new THREE.Mesh(stripeSideGeo, trimMat);
  sideStripeR.position.set(-0.175, -0.005, 0.0);
  sideStripeR.rotation.z = 0.06;
  pelvis.add(sideStripeL, sideStripeR);

  // Torso Group (pivots inside waist; lower iliac tapers smoothly inside shorts waistband!)
  const torsoGroup = new THREE.Group();
  torsoGroup.position.set(0, RIG_DIMS.torsoOffsetY, 0);
  pelvis.add(torsoGroup);

  const torsoGeo = createSculptedTorsoGeometry();
  const neckGeo = new THREE.CylinderGeometry(0.066, 0.082, 0.145, 20, 3);
  disposables.push(torsoGeo, neckGeo);

  const torsoMesh = new THREE.Mesh(torsoGeo, skinMat);
  torsoMesh.castShadow = true;
  torsoMesh.receiveShadow = true;
  torsoGroup.add(torsoMesh);

  const neckMesh = new THREE.Mesh(neckGeo, skinMat);
  neckMesh.position.set(0, 0.515, 0.01);
  neckMesh.castShadow = true;
  neckMesh.receiveShadow = true;
  torsoGroup.add(neckMesh);

  // Head Group (higher-poly cranium, contoured jaw, cheekbone bridge, ears)
  const headGroup = new THREE.Group();
  headGroup.position.set(0, RIG_DIMS.headOffsetY, RIG_DIMS.headOffsetZ);
  torsoGroup.add(headGroup);

  const headGeo = new THREE.SphereGeometry(0.132, 40, 28);
  const jawGeo = new THREE.CylinderGeometry(0.088, 0.068, 0.115, 28, 4);
  const noseGeo = new THREE.CapsuleGeometry(0.014, 0.03, 8, 16);
  const browGeo = new THREE.CapsuleGeometry(0.015, 0.105, 8, 16);
  const earGeo = new THREE.SphereGeometry(0.024, 18, 14);
  const eyeGeo = new THREE.SphereGeometry(0.015, 18, 16);
  const pupilGeo = new THREE.SphereGeometry(0.0065, 14, 12);
  const swellGeo = new THREE.SphereGeometry(0.038, 20, 16);
  const cutGeo = new THREE.BoxGeometry(0.048, 0.009, 0.022);
  disposables.push(headGeo, jawGeo, noseGeo, browGeo, earGeo, eyeGeo, pupilGeo, swellGeo, cutGeo);

  const headMesh = new THREE.Mesh(headGeo, skinMat);
  headMesh.scale.set(0.92, 1.07, 0.96);
  headMesh.castShadow = true;
  headMesh.receiveShadow = true;
  headGroup.add(headMesh);

  const jawMesh = new THREE.Mesh(jawGeo, skinMat);
  jawMesh.position.set(0, -0.064, 0.028);
  jawMesh.scale.set(0.94, 1.0, 1.04);
  jawMesh.castShadow = true;
  headGroup.add(jawMesh);

  const noseMesh = new THREE.Mesh(noseGeo, skinMat);
  noseMesh.position.set(0, -0.008, 0.126);
  noseMesh.rotation.x = -0.18;
  headGroup.add(noseMesh);

  const browMesh = new THREE.Mesh(browGeo, skinMat);
  browMesh.position.set(0, 0.032, 0.112);
  browMesh.rotation.z = Math.PI * 0.5;
  headGroup.add(browMesh);

  const earL = new THREE.Mesh(earGeo, skinMat);
  earL.position.set(0.118, -0.004, -0.008);
  earL.scale.set(0.45, 1.15, 0.72);
  const earR = new THREE.Mesh(earGeo, skinMat);
  earR.position.set(-0.118, -0.004, -0.008);
  earR.scale.set(0.45, 1.15, 0.72);
  headGroup.add(earL, earR);

  const eyeL = new THREE.Mesh(eyeGeo, eyeWhiteMat);
  eyeL.position.set(-0.042, 0.012, 0.116);
  const eyeR = new THREE.Mesh(eyeGeo, eyeWhiteMat);
  eyeR.position.set(0.042, 0.012, 0.116);
  const pupilL = new THREE.Mesh(pupilGeo, eyeMat);
  pupilL.position.set(-0.042, 0.012, 0.129);
  const pupilR = new THREE.Mesh(pupilGeo, eyeMat);
  pupilR.position.set(0.042, 0.012, 0.129);
  headGroup.add(eyeL, eyeR, pupilL, pupilR);

  // Hair styles (0: buzz, 1: textured crop, 2: mohawk ridge, 3: swept flow, 4: shaved + beard)
  if (appearance.hairStyle === 0) {
    const capGeo = new THREE.SphereGeometry(0.135, 18, 12, 0, Math.PI * 2, 0, Math.PI * 0.56);
    disposables.push(capGeo);
    const cap = new THREE.Mesh(capGeo, hairMat);
    cap.position.set(0, 0.012, -0.008);
    cap.scale.set(0.92, 1.05, 0.96);
    headGroup.add(cap);
  } else if (appearance.hairStyle === 1) {
    const cropGeo = new THREE.SphereGeometry(0.136, 18, 12, 0, Math.PI * 2, 0, Math.PI * 0.45);
    disposables.push(cropGeo);
    const crop = new THREE.Mesh(cropGeo, hairMat);
    crop.position.set(0, 0.025, 0.005);
    crop.scale.set(0.96, 1.15, 1.02);
    crop.castShadow = true;
    headGroup.add(crop);
  } else if (appearance.hairStyle === 2) {
    const hawkGeo = new THREE.CapsuleGeometry(0.036, 0.16, 6, 10);
    disposables.push(hawkGeo);
    const hawk = new THREE.Mesh(hawkGeo, hairMat);
    hawk.position.set(0, 0.125, -0.01);
    hawk.rotation.x = Math.PI * 0.48;
    hawk.castShadow = true;
    headGroup.add(hawk);
  } else if (appearance.hairStyle === 3) {
    const flowGeo = new THREE.SphereGeometry(0.142, 18, 14);
    disposables.push(flowGeo);
    const flow = new THREE.Mesh(flowGeo, hairMat);
    flow.position.set(0, 0.035, -0.03);
    flow.scale.set(0.98, 1.0, 1.08);
    headGroup.add(flow);
  } else {
    const beardGeo = new THREE.CylinderGeometry(0.092, 0.072, 0.085, 16);
    disposables.push(beardGeo);
    const beard = new THREE.Mesh(beardGeo, hairMat);
    beard.position.set(0, -0.082, 0.034);
    headGroup.add(beard);
  }

  // Swelling & cuts
  const swellLeft = new THREE.Mesh(swellGeo, swellMat);
  swellLeft.position.set(-0.068, -0.02, 0.095);
  swellLeft.visible = false;
  const swellRight = new THREE.Mesh(swellGeo, swellMat);
  swellRight.position.set(0.068, -0.02, 0.095);
  swellRight.visible = false;
  headGroup.add(swellLeft, swellRight);

  const cuts: THREE.Mesh[] = [];
  const cutCoords: Array<[number, number, number, number]> = [
    [-0.055, 0.04, 0.118, 0.25],
    [0.062, -0.015, 0.116, -0.2],
    [0.04, 0.045, 0.118, -0.15],
  ];
  for (const [cx, cy, cz, rz] of cutCoords) {
    const c = new THREE.Mesh(cutGeo, cutMat);
    c.position.set(cx, cy, cz);
    c.rotation.z = rz;
    c.visible = false;
    headGroup.add(c);
    cuts.push(c);
  }

  // Arms Builder (High-poly deltoids, sculpted biceps/forearms, layered 4oz MMA gloves)
  const deltoidGeo = new THREE.SphereGeometry(0.072, 24, 18);
  const upperArmGeo = createSculptedLimbGeometry(0.28, 0.064, 0.061, 0.048, 32, 18, 0.008, 0.006);
  const elbowCapGeo = new THREE.SphereGeometry(0.05, 20, 16);
  const forearmGeo = createSculptedLimbGeometry(0.255, 0.054, 0.052, 0.038, 28, 16, 0.006, 0.003);
  const tapeGeo = new THREE.CylinderGeometry(0.045, 0.042, 0.068, 24);
  const glovePadGeo = new THREE.SphereGeometry(0.062, 24, 18);
  const gloveCuffGeo = new THREE.CylinderGeometry(0.05, 0.047, 0.05, 24);
  const gloveThumbGeo = new THREE.CapsuleGeometry(0.022, 0.035, 6, 8);
  disposables.push(
    deltoidGeo,
    upperArmGeo,
    elbowCapGeo,
    forearmGeo,
    tapeGeo,
    glovePadGeo,
    gloveCuffGeo,
    gloveThumbGeo
  );

  const buildArm = (xSide: number): LimbSegments => {
    const shoulder = new THREE.Group();
    shoulder.position.set(xSide * RIG_DIMS.shoulderX, RIG_DIMS.shoulderY, 0.0);
    shoulder.rotation.order = 'YXZ';
    torsoGroup.add(shoulder);

    const deltoid = new THREE.Mesh(deltoidGeo, skinMat);
    deltoid.position.set(-xSide * 0.012, -0.015, 0);
    deltoid.scale.set(1.06, 1.08, 0.98);
    deltoid.castShadow = true;
    shoulder.add(deltoid);

    const upperMesh = new THREE.Mesh(upperArmGeo, skinMat);
    upperMesh.castShadow = true;
    upperMesh.receiveShadow = true;
    shoulder.add(upperMesh);

    const elbow = new THREE.Group();
    elbow.position.set(0, -RIG_DIMS.upperArmLen, 0);
    shoulder.add(elbow);

    const elbowCap = new THREE.Mesh(elbowCapGeo, skinMat);
    elbowCap.castShadow = true;
    elbow.add(elbowCap);

    const lowerMesh = new THREE.Mesh(forearmGeo, skinMat);
    lowerMesh.castShadow = true;
    lowerMesh.receiveShadow = true;
    elbow.add(lowerMesh);

    const wrist = new THREE.Group();
    wrist.position.set(0, -0.25, 0);
    elbow.add(wrist);

    const tape = new THREE.Mesh(tapeGeo, tapeMat);
    tape.position.y = 0.022;
    wrist.add(tape);

    const gloveCuff = new THREE.Mesh(gloveCuffGeo, accentDarkMat);
    gloveCuff.position.set(0, -0.012, 0.004);
    wrist.add(gloveCuff);

    const glovePad = new THREE.Mesh(glovePadGeo, gloveMat);
    glovePad.position.set(0, -0.052, 0.018);
    glovePad.scale.set(0.95, 1.05, 1.12);
    glovePad.castShadow = true;
    wrist.add(glovePad);

    const thumb = new THREE.Mesh(gloveThumbGeo, gloveMat);
    thumb.position.set(-xSide * 0.042, -0.048, 0.036);
    thumb.rotation.z = xSide * 0.45;
    thumb.rotation.x = 0.45;
    wrist.add(thumb);

    return { upper: shoulder, upperMesh, lower: elbow, lowerMesh, end: wrist };
  };

  const leadArm = buildArm(1);
  const rearArm = buildArm(-1);

  // Legs Builder (Contoured V-slit MMA shorts sleeves + quad/calf muscle sculpt + feet)
  const thighGeo = createSculptedLimbGeometry(0.43, 0.094, 0.086, 0.064, 36, 20, 0.012, 0.006);
  const kneeCapGeo = new THREE.SphereGeometry(0.064, 22, 16);
  const calfGeo = createSculptedLimbGeometry(0.43, 0.063, 0.066, 0.038, 34, 20, 0.004, 0.014);
  const ankleGeo = new THREE.SphereGeometry(0.042, 20, 16);
  const footBridgeGeo = new THREE.CapsuleGeometry(0.038, 0.115, 8, 20);
  const stripeSleeveGeo = new THREE.BoxGeometry(0.014, 0.21, 0.032);
  const hemPipeGeo = new THREE.TorusGeometry(0.098, 0.007, 8, 24);
  disposables.push(
    thighGeo,
    kneeCapGeo,
    calfGeo,
    ankleGeo,
    footBridgeGeo,
    stripeSleeveGeo,
    hemPipeGeo
  );

  const buildLeg = (xSide: number): LimbSegments => {
    const hip = new THREE.Group();
    hip.position.set(xSide * RIG_DIMS.hipX, RIG_DIMS.hipY, 0);
    hip.rotation.order = 'YXZ';
    pelvis.add(hip);

    // Sculpted thigh fight-shorts sleeve with lateral kick-slit & trim piping
    const shortLegGeo = createContouredShortSleeveGeometry(xSide);
    disposables.push(shortLegGeo);
    const shortLeg = new THREE.Mesh(shortLegGeo, shortsMat);
    shortLeg.castShadow = true;
    shortLeg.receiveShadow = true;
    hip.add(shortLeg);

    // Outer fight-short contrast stripe bordering the lateral V-slit
    const legStripe = new THREE.Mesh(stripeSleeveGeo, trimMat);
    legStripe.position.set(xSide * 0.096, -0.09, 0.0);
    legStripe.castShadow = true;
    hip.add(legStripe);

    const hemRing = new THREE.Mesh(hemPipeGeo, trimMat);
    hemRing.position.set(0, -0.236, 0);
    hemRing.rotation.x = Math.PI * 0.5;
    hemRing.scale.set(1.0, 1.06, 1.0);
    hip.add(hemRing);

    const upperMesh = new THREE.Mesh(thighGeo, skinMat);
    upperMesh.castShadow = true;
    upperMesh.receiveShadow = true;
    hip.add(upperMesh);

    const knee = new THREE.Group();
    knee.position.set(0, -RIG_DIMS.thighLen, 0);
    hip.add(knee);

    const kneeCap = new THREE.Mesh(kneeCapGeo, skinMat);
    kneeCap.castShadow = true;
    knee.add(kneeCap);

    const lowerMesh = new THREE.Mesh(calfGeo, skinMat);
    lowerMesh.castShadow = true;
    lowerMesh.receiveShadow = true;
    knee.add(lowerMesh);

    const ankle = new THREE.Group();
    ankle.position.set(0, -0.43, 0);
    knee.add(ankle);

    const ankleCap = new THREE.Mesh(ankleGeo, skinMat);
    ankle.add(ankleCap);

    const foot = new THREE.Mesh(footBridgeGeo, skinMat);
    foot.position.set(0, -0.022, 0.056);
    foot.rotation.x = Math.PI * 0.5;
    foot.scale.set(1.16, 1.0, 0.72);
    foot.castShadow = true;
    ankle.add(foot);

    return { upper: hip, upperMesh, lower: knee, lowerMesh, end: ankle };
  };

  const leadLeg = buildLeg(1);
  const rearLeg = buildLeg(-1);

  // Dedicated 3D Ragdoll Render Group (world-space bone capsules driven directly by Verlet points)
  const ragdollGroup = new THREE.Group();
  ragdollGroup.visible = false;

  const jointGeo = new THREE.SphereGeometry(1, 14, 10);
  const boneGeo = new THREE.CylinderGeometry(1, 1, 1, 14);
  disposables.push(jointGeo, boneGeo);

  const ragdollJoints: THREE.Mesh[] = [];
  for (let i = 0; i < 15; i++) {
    const isGlove = i === KORagdollJoint.LEAD_WRIST || i === KORagdollJoint.REAR_WRIST;
    const isPelvis = i === KORagdollJoint.PELVIS;
    const mat = isGlove ? gloveMat : isPelvis ? shortsMat : skinMat;
    const mesh = new THREE.Mesh(jointGeo, mat);
    mesh.castShadow = true;
    mesh.receiveShadow = true;
    ragdollGroup.add(mesh);
    ragdollJoints.push(mesh);
  }

  const ragdollBones: THREE.Mesh[] = [];
  for (let i = 0; i < 14; i++) {
    const isShort = i === 8 || i === 11;
    const mat = isShort ? shortsMat : skinMat;
    const mesh = new THREE.Mesh(boneGeo, mat);
    mesh.castShadow = true;
    mesh.receiveShadow = true;
    ragdollGroup.add(mesh);
    ragdollBones.push(mesh);
  }

  // Optional 3D Wireframe Hurtbox & Contact Overlay
  const hitboxGroup = new THREE.Group();
  hitboxGroup.visible = false;
  const wireHeadGeo = new THREE.SphereGeometry(HEAD_RADIUS, 12, 10);
  const wireTorsoGeo = new THREE.CylinderGeometry(
    TORSO_RADIUS,
    TORSO_RADIUS,
    TORSO_TOP_Y - TORSO_BOTTOM_Y,
    12,
    1,
    true
  );
  const wireStrikeGeo = new THREE.SphereGeometry(1, 10, 8);
  const wireMatHurt = new THREE.MeshBasicMaterial({
    color: isPlayerCorner ? '#ffffff' : '#f42e3e',
    wireframe: true,
    transparent: true,
    opacity: 0.55,
  });
  const wireMatStrike = new THREE.MeshBasicMaterial({
    color: '#e8c34a',
    wireframe: true,
    transparent: true,
    opacity: 0.8,
  });
  disposables.push(wireHeadGeo, wireTorsoGeo, wireStrikeGeo, wireMatHurt, wireMatStrike);

  const headWire = new THREE.Mesh(wireHeadGeo, wireMatHurt);
  headWire.position.y = HEAD_LOCAL_HEIGHT;
  const torsoWire = new THREE.Mesh(wireTorsoGeo, wireMatHurt);
  torsoWire.position.y = (TORSO_BOTTOM_Y + TORSO_TOP_Y) * 0.5;
  hitboxGroup.add(headWire, torsoWire);
  root.add(hitboxGroup);

  const hitboxStrike = new THREE.Mesh(wireStrikeGeo, wireMatStrike);
  hitboxStrike.visible = false;

  return {
    root,
    bodyGroup,
    pelvis,
    torsoGroup,
    headGroup,
    swellLeft,
    swellRight,
    cuts,
    leadArm,
    rearArm,
    leadLeg,
    rearLeg,
    ragdollGroup,
    ragdollJoints,
    ragdollBones,
    hitboxGroup,
    headWire,
    torsoWire,
    hitboxStrike,
    skinMat,
    shortsMat,
    gloveMat,
    hairMat,
    disposables,
  };
}

export function updateFighterPose3D(
  rig: FighterRig3D,
  state: FighterRenderState3D,
  isPlayer: boolean,
  groundPosition: GroundPosition,
  groundTopIsPlayer: boolean,
  submissionAttackerIsPlayer: boolean,
  submissionProgress: number,
  showHitboxes: boolean,
  timeSec: number,
  groundTransitionFrom: GroundPosition = 'STANDING',
  groundTransitionTo: GroundPosition = groundPosition,
  groundTransitionProgress = 1,
  groundTransitionName: GroundTransitionName = 'NONE'
): void {
  rig.root.visible = true;
  if (rig.headGroup.parent !== rig.torsoGroup) {
    rig.torsoGroup.add(rig.headGroup);
    rig.headGroup.position.set(0, RIG_DIMS.headOffsetY, RIG_DIMS.headOffsetZ);
    rig.headGroup.rotation.set(0, 0, 0);
  }
  rig.bodyGroup.visible = true;
  rig.ragdollGroup.visible = false;
  rig.hitboxGroup.visible = showHitboxes && groundPosition === 'STANDING';

  // Keep hit feedback in the pose/reaction system; emissive tinting can wash
  // the entire fighter white, especially during counters and KO transitions.
  rig.skinMat.emissive.setHex(0x000000);
  rig.skinMat.emissiveIntensity = 0;

  // Progressive facial swelling & cuts
  const sw = state.faceSwelling;
  rig.swellLeft.visible = sw > 0.12;
  rig.swellRight.visible = sw > 0.35;
  rig.swellLeft.scale.setScalar(0.55 + sw * 0.7);
  rig.swellRight.scale.setScalar(0.45 + sw * 0.65);
  for (let i = 0; i < rig.cuts.length; i++) {
    rig.cuts[i].visible = state.cutCount > i;
  }

  const isGroundTop =
    groundPosition === 'SUBMISSION'
      ? isPlayer === submissionAttackerIsPlayer
      : isPlayer === groundTopIsPlayer;

  const pose = evaluateFighterPose3D({
    velocityX: state.velocity.x,
    velocityZ: state.velocity.z,
    motionPhase: state.motionPhase,
    isGuarding: state.isGuarding,
    guardBroken: state.guardBroken,
    rockedTimer: state.rockedTimer,
    windupProgress: state.windupProgress,
    attackExtension: state.attackExtension,
    groundStrikeProgress: state.groundStrikeProgress,
    incomingGroundStrikeProgress: state.incomingGroundStrikeProgress,
    incomingGroundStrikeName: state.incomingGroundStrikeName,
    isKicking: state.isKicking,
    kickExtension: state.kickExtension,
    attackName: state.attackName,
    leanPitch: state.leanPitch,
    takedownLunge: state.takedownLunge,
    takedownRole: state.takedownRole,
    takedownProgress: state.takedownProgress,
    groundPosition,
    isGroundTop,
    submissionProgress,
    groundTransitionFrom,
    groundTransitionTo,
    groundTransitionProgress,
    groundTransitionName,
    timeSec,
  });

  rig.root.position.set(
    state.position.x,
    groundPosition === 'STANDING' ? state.position.y : OCTAGON_FLOOR_Y,
    state.position.z
  );
  rig.root.rotation.set(0, state.yaw, 0);

  rig.bodyGroup.position.set(pose.bodyPos.x, pose.bodyPos.y, pose.bodyPos.z);
  rig.bodyGroup.rotation.set(pose.bodyRot.x, pose.bodyRot.y, pose.bodyRot.z);

  rig.pelvis.position.set(0, pose.pelvisY, 0);
  rig.pelvis.rotation.set(pose.pelvisRot.x, pose.pelvisRot.y, pose.pelvisRot.z);

  rig.torsoGroup.rotation.set(pose.torsoRot.x, pose.torsoRot.y, pose.torsoRot.z);
  rig.headGroup.rotation.set(pose.headRot.x, pose.headRot.y, pose.headRot.z);

  rig.leadArm.upper.rotation.set(pose.leadUpperArm.x, pose.leadUpperArm.y, pose.leadUpperArm.z);
  rig.leadArm.lower.rotation.set(pose.leadLowerArm.x, pose.leadLowerArm.y, pose.leadLowerArm.z);
  rig.rearArm.upper.rotation.set(pose.rearUpperArm.x, pose.rearUpperArm.y, pose.rearUpperArm.z);
  rig.rearArm.lower.rotation.set(pose.rearLowerArm.x, pose.rearLowerArm.y, pose.rearLowerArm.z);

  rig.leadLeg.upper.rotation.set(pose.leadUpperLeg.x, pose.leadUpperLeg.y, pose.leadUpperLeg.z);
  rig.leadLeg.lower.rotation.set(pose.leadLowerLeg.x, pose.leadLowerLeg.y, pose.leadLowerLeg.z);
  rig.rearLeg.upper.rotation.set(pose.rearUpperLeg.x, pose.rearUpperLeg.y, pose.rearUpperLeg.z);
  rig.rearLeg.lower.rotation.set(pose.rearLowerLeg.x, pose.rearLowerLeg.y, pose.rearLowerLeg.z);

  // Sync debug hurtbox wireframes 1-to-1 with animated head & torso hurtboxes
  if (rig.hitboxGroup.visible) {
    const hb = computeFighterHurtboxes3D(
      { x: 0, y: 0, z: 0 },
      0,
      {
        velocityX: state.velocity.x,
        velocityZ: state.velocity.z,
        motionPhase: state.motionPhase,
        isGuarding: state.isGuarding,
        guardBroken: state.guardBroken,
        rockedTimer: state.rockedTimer,
        windupProgress: state.windupProgress,
        attackExtension: state.attackExtension,
        isKicking: state.isKicking,
        kickExtension: state.kickExtension,
        attackName: state.attackName,
        leanPitch: state.leanPitch,
        takedownLunge: state.takedownLunge,
        takedownRole: state.takedownRole,
        takedownProgress: state.takedownProgress,
        groundPosition,
        isGroundTop,
        submissionProgress,
        groundTransitionFrom,
        groundTransitionTo,
        groundTransitionProgress,
        groundTransitionName,
        timeSec,
      }
    );
    rig.headWire.position.set(hb.headCenter.x, hb.headCenter.y, hb.headCenter.z);
    _vA.set(hb.torsoBottom.x, hb.torsoBottom.y, hb.torsoBottom.z);
    _vB.set(hb.torsoTop.x, hb.torsoTop.y, hb.torsoTop.z);
    _mid.addVectors(_vA, _vB).multiplyScalar(0.5);
    _dir.subVectors(_vB, _vA);
    const len = _dir.length();
    if (len > 1e-4) {
      _dir.divideScalar(len);
      _quat.setFromUnitVectors(_up, _dir);
      rig.torsoWire.quaternion.copy(_quat);
    }
    rig.torsoWire.position.copy(_mid);
  }

  // Strike Contact Sphere Debug Wireframe (exact 1-to-1 kinematics contact)
  if (
    showHitboxes &&
    groundPosition === 'STANDING' &&
    (state.attackExtension > 0.1 || state.kickExtension > 0.1)
  ) {
    const activeExt = state.isKicking ? state.kickExtension : state.attackExtension;
    const spec = PLAYER_ATTACKS[state.attackName] ?? PLAYER_ATTACKS.JAB;
    const contact = getStrikeWorldContact3D(
      state.position,
      state.yaw,
      state.attackName,
      activeExt,
      state.windupProgress,
      state.leanPitch
    );
    rig.hitboxStrike.visible = true;
    rig.hitboxStrike.position.set(contact.x, contact.y, contact.z);
    rig.hitboxStrike.scale.setScalar(spec.hitRadius);
  } else {
    rig.hitboxStrike.visible = false;
  }
}

export function syncRigToRagdoll3D(
  rig: FighterRig3D,
  ragdoll: RagdollState3D,
  showHitboxes: boolean
): void {
  // Ragdoll joints reuse the fighter materials; clear an active hit flash before
  // switching groups so the KO body cannot inherit a bright emissive tint.
  rig.skinMat.emissive.setHex(0x000000);
  rig.skinMat.emissiveIntensity = 0;

  rig.bodyGroup.visible = false;
  // Keep the actual detailed head (eyes, nose, hair, swelling and cuts) visible
  // instead of replacing it with the featureless spherical ragdoll joint.
  rig.ragdollGroup.add(rig.headGroup);
  const head = ragdoll.points[KORagdollJoint.HEAD];
  const neck = ragdoll.points[KORagdollJoint.NECK];
  rig.headGroup.position.set(head.x, head.y, head.z);
  // Build a stable world-space orientation instead of composing Euler angles.
  // Euler pitch/roll becomes ambiguous as the head passes upside down, causing
  // visible 180-degree flips. Keep the original facing as a reference axis,
  // align local +Y with the live neck-to-head vector, then rebuild an orthogonal
  // right-handed basis around that axis.
  _headUp.set(head.x - neck.x, head.y - neck.y, head.z - neck.z);
  if (_headUp.lengthSq() < 1e-8) _headUp.set(0, 1, 0);
  else _headUp.normalize();

  // Project the fighter's original local-right axis onto the plane perpendicular
  // to the head-up axis. This preserves facing without introducing roll flips.
  _headRight.set(Math.cos(ragdoll.facingYaw), 0, -Math.sin(ragdoll.facingYaw));
  _headRight.addScaledVector(_headUp, -_headRight.dot(_headUp));
  if (_headRight.lengthSq() < 1e-8) {
    // Choose a world axis that cannot be parallel to the current head-up axis.
    _headRight.set(Math.abs(_headUp.x) < 0.9 ? 1 : 0, 0, Math.abs(_headUp.x) < 0.9 ? 0 : 1);
    _headRight.addScaledVector(_headUp, -_headRight.dot(_headUp));
  }
  _headRight.normalize();
  _headForward.crossVectors(_headRight, _headUp).normalize();
  _headBasis.makeBasis(_headRight, _headUp, _headForward);
  _quat.setFromRotationMatrix(_headBasis);
  rig.headGroup.quaternion.copy(_quat);
  rig.hitboxGroup.visible = false;
  rig.hitboxStrike.visible = false;
  rig.ragdollGroup.visible = true;
  rig.root.position.set(0, 0, 0);
  rig.root.rotation.set(0, 0, 0);

  for (let i = 0; i < ragdoll.points.length; i++) {
    const pt = ragdoll.points[i];
    const r = ragdoll.radii[i];
    const m = rig.ragdollJoints[i];
    m.position.set(pt.x, pt.y, pt.z);
    if (i === KORagdollJoint.HEAD) {
      // The detailed head mesh occupies this joint; hide its plain proxy sphere.
      m.visible = false;
      m.scale.set(r * 0.92, r * 1.05, r * 0.95);
    } else if (i === KORagdollJoint.LEAD_WRIST || i === KORagdollJoint.REAR_WRIST) {
      m.scale.set(r * 1.15, r * 1.15, r * 1.15);
    } else {
      m.scale.setScalar(r);
    }
  }

  for (let i = 0; i < 14; i++) {
    const link = ragdoll.links[i];
    const a = ragdoll.points[link.start];
    const b = ragdoll.points[link.end];
    _vA.set(a.x, a.y, a.z);
    _vB.set(b.x, b.y, b.z);
    _mid.addVectors(_vA, _vB).multiplyScalar(0.5);
    _dir.subVectors(_vB, _vA);
    const len = Math.max(0.01, _dir.length());
    _dir.divideScalar(len);
    _quat.setFromUnitVectors(_up, _dir);

    const bone = rig.ragdollBones[i];
    bone.position.copy(_mid);
    bone.quaternion.copy(_quat);
    bone.scale.set(link.radius, len, link.radius);
  }

  void showHitboxes;
}
