import {
  KO_RAGDOLL_GRAVITY,
  KO_RAGDOLL_SOLVER_ITERATIONS,
  OCTAGON_FLOOR_Y,
  OCTAGON_RADIUS,
} from './constants';
import { lerp, localToWorld3D, randRange } from './math';
import {
  KORagdollJoint,
  KOPresentationPhase,
  RagdollLink,
  RagdollState3D,
  Vec3,
} from './types';

function addLink(
  ragdoll: RagdollState3D,
  start: KORagdollJoint,
  end: KORagdollJoint,
  radius: number
): void {
  const a = ragdoll.points[start];
  const b = ragdoll.points[end];
  ragdoll.links.push({
    start,
    end,
    length: Math.hypot(b.x - a.x, b.y - a.y, b.z - a.z),
    radius,
  });
}

function jointsConnected(links: RagdollLink[], a: number, b: number): boolean {
  for (let i = 0; i < links.length; i++) {
    const l = links[i];
    if ((l.start === a && l.end === b) || (l.start === b && l.end === a)) return true;
  }
  return false;
}

export function initializeKoRagdoll3D(
  victimPos: Vec3,
  victimYaw: number,
  impactDir: Vec3,
  faceHit: boolean,
  dt: number
): RagdollState3D {
  const localJoints: Vec3[] = [
    { x: 0, y: 1.66, z: 0.04 },     // HEAD
    { x: 0, y: 1.45, z: 0 },        // NECK
    { x: -0.22, y: 1.38, z: 0.04 }, // LEAD_SHOULDER
    { x: -0.28, y: 1.16, z: 0.2 },  // LEAD_ELBOW
    { x: -0.18, y: 1.34, z: 0.38 }, // LEAD_WRIST
    { x: 0.22, y: 1.38, z: -0.04 }, // REAR_SHOULDER
    { x: 0.28, y: 1.14, z: 0.14 },  // REAR_ELBOW
    { x: 0.16, y: 1.32, z: 0.34 },  // REAR_WRIST
    { x: 0, y: 0.96, z: 0 },        // PELVIS
    { x: -0.16, y: 0.54, z: 0.14 }, // LEAD_KNEE
    { x: -0.18, y: 0.12, z: 0.22 }, // LEAD_ANKLE
    { x: -0.18, y: 0.04, z: 0.35 }, // LEAD_TOE
    { x: 0.16, y: 0.54, z: -0.14 }, // REAR_KNEE
    { x: 0.18, y: 0.12, z: -0.22 }, // REAR_ANKLE
    { x: 0.18, y: 0.04, z: -0.09 }, // REAR_TOE
  ];

  // A fencing response is common after a head-impact KO, but not universal.
  // Vary the arm posture rather than forcing every knockout into the same pose.
  const fencingResponse = faceHit && Math.random() < 0.66;
  if (fencingResponse) {
    const leadFences = Math.random() < 0.5;
    const extendedElbow = leadFences ? KORagdollJoint.LEAD_ELBOW : KORagdollJoint.REAR_ELBOW;
    const extendedWrist = leadFences ? KORagdollJoint.LEAD_WRIST : KORagdollJoint.REAR_WRIST;
    const flexedElbow = leadFences ? KORagdollJoint.REAR_ELBOW : KORagdollJoint.LEAD_ELBOW;
    const flexedWrist = leadFences ? KORagdollJoint.REAR_WRIST : KORagdollJoint.LEAD_WRIST;
    localJoints[extendedElbow] = { x: leadFences ? -0.28 : 0.28, y: 1.53, z: 0.08 };
    localJoints[extendedWrist] = { x: leadFences ? -0.34 : 0.34, y: 1.72, z: 0.18 };
    localJoints[flexedElbow] = { x: leadFences ? 0.30 : -0.30, y: 1.18, z: 0.12 };
    localJoints[flexedWrist] = { x: leadFences ? 0.26 : -0.26, y: 1.03, z: 0.30 };
  }

  const radii = [
    0.16, 0.08, 0.09, 0.06, 0.07, 0.09, 0.06, 0.07, 0.14, 0.08, 0.06, 0.05,
    0.08, 0.06, 0.05,
  ];

  const ragdoll: RagdollState3D = {
    points: [],
    previous: [],
    radii,
    links: [],
    facingYaw: victimYaw,
  };

  const stepDt = Math.max(dt, 1 / 60);
  const impulseMag = faceHit ? 3.0 : 2.4;

  for (let i = 0; i < localJoints.length; i++) {
    const pt = localToWorld3D(victimPos, victimYaw, localJoints[i]);
    ragdoll.points.push(pt);

    // Shared translation is deliberately modest; joint-specific velocities create
    // angular collapse instead of making the whole fighter fall as one rigid bundle.
    const jointScale = i === KORagdollJoint.HEAD ? 1.25
      : i === KORagdollJoint.NECK || i === KORagdollJoint.PELVIS ? 0.72
      : i === KORagdollJoint.LEAD_WRIST || i === KORagdollJoint.REAR_WRIST ? 0.45
      : 0.6;
    const vx = impactDir.x * impulseMag * jointScale + randRange(-0.42, 0.42);
    let vy = -0.18 + randRange(-0.42, 0.22);
    const vz = impactDir.z * impulseMag * jointScale + randRange(-0.42, 0.42);

    if (i === KORagdollJoint.HEAD) {
      vy -= faceHit ? 0.38 : 0.12;
      ragdoll.previous.push({
        x: pt.x - (vx + impactDir.x * (faceHit ? 0.72 : 0.38)) * stepDt,
        y: pt.y - vy * stepDt,
        z: pt.z - (vz + impactDir.z * (faceHit ? 0.72 : 0.38)) * stepDt,
      });
    } else if (i === KORagdollJoint.LEAD_ANKLE || i === KORagdollJoint.REAR_ANKLE) {
      ragdoll.previous.push({
        x: pt.x - vx * 0.45 * stepDt,
        y: pt.y - vy * 0.25 * stepDt,
        z: pt.z - vz * 0.45 * stepDt,
      });
    } else {
      ragdoll.previous.push({
        x: pt.x - vx * stepDt,
        y: pt.y - vy * stepDt,
        z: pt.z - vz * stepDt,
      });
    }
  }

  const linkSpecs: Array<[KORagdollJoint, KORagdollJoint, number]> = [
    [KORagdollJoint.HEAD, KORagdollJoint.NECK, 0.07],
    [KORagdollJoint.NECK, KORagdollJoint.PELVIS, 0.14],
    [KORagdollJoint.NECK, KORagdollJoint.LEAD_SHOULDER, 0.08],
    [KORagdollJoint.LEAD_SHOULDER, KORagdollJoint.LEAD_ELBOW, 0.07],
    [KORagdollJoint.LEAD_ELBOW, KORagdollJoint.LEAD_WRIST, 0.06],
    [KORagdollJoint.NECK, KORagdollJoint.REAR_SHOULDER, 0.08],
    [KORagdollJoint.REAR_SHOULDER, KORagdollJoint.REAR_ELBOW, 0.07],
    [KORagdollJoint.REAR_ELBOW, KORagdollJoint.REAR_WRIST, 0.06],
    [KORagdollJoint.PELVIS, KORagdollJoint.LEAD_KNEE, 0.1],
    [KORagdollJoint.LEAD_KNEE, KORagdollJoint.LEAD_ANKLE, 0.07],
    [KORagdollJoint.LEAD_ANKLE, KORagdollJoint.LEAD_TOE, 0.05],
    [KORagdollJoint.PELVIS, KORagdollJoint.REAR_KNEE, 0.1],
    [KORagdollJoint.REAR_KNEE, KORagdollJoint.REAR_ANKLE, 0.07],
    [KORagdollJoint.REAR_ANKLE, KORagdollJoint.REAR_TOE, 0.05],
    // Structural spine/hip braces for natural stiffness
    [KORagdollJoint.LEAD_SHOULDER, KORagdollJoint.REAR_SHOULDER, 0.09],
    [KORagdollJoint.LEAD_SHOULDER, KORagdollJoint.PELVIS, 0.11],
    [KORagdollJoint.REAR_SHOULDER, KORagdollJoint.PELVIS, 0.11],
  ];

  for (const [s, e, r] of linkSpecs) {
    addLink(ragdoll, s, e, r);
  }

  return ragdoll;
}

export function updateKoRagdoll3D(
  ragdoll: RagdollState3D,
  phase: KOPresentationPhase,
  dt: number
): void {
  if (ragdoll.points.length === 0) return;
  const frameDt = Math.min(dt, 0.04);
  const dampingPerFrame = phase === 'FALL' ? 0.985 : 0.85;
  const damping = Math.pow(dampingPerFrame, frameDt * 60);

  for (let i = 0; i < ragdoll.points.length; i++) {
    const pt = ragdoll.points[i];
    const prev = ragdoll.previous[i];
    const dx = (pt.x - prev.x) * damping;
    const dy = (pt.y - prev.y) * damping;
    const dz = (pt.z - prev.z) * damping;
    ragdoll.previous[i] = { x: pt.x, y: pt.y, z: pt.z };
    ragdoll.points[i] = {
      x: pt.x + dx,
      y: pt.y + dy - KO_RAGDOLL_GRAVITY * frameDt * frameDt,
      z: pt.z + dz,
    };
  }

  const maxOctR = OCTAGON_RADIUS - 0.18;

  for (let iter = 0; iter < KO_RAGDOLL_SOLVER_ITERATIONS; iter++) {
    // 1. Bone distances
    for (let i = 0; i < ragdoll.links.length; i++) {
      const link = ragdoll.links[i];
      const a = ragdoll.points[link.start];
      const b = ragdoll.points[link.end];
      const dx = b.x - a.x;
      const dy = b.y - a.y;
      const dz = b.z - a.z;
      const len = Math.hypot(dx, dy, dz);
      if (len <= 0.0001) continue;
      const factor = (len - link.length) / (len * 2);
      a.x += dx * factor;
      a.y += dy * factor;
      a.z += dz * factor;
      b.x -= dx * factor;
      b.y -= dy * factor;
      b.z -= dz * factor;
    }

    // 2. Non-connected joint collision
    for (let i = 0; i < ragdoll.points.length; i++) {
      for (let j = i + 1; j < ragdoll.points.length; j++) {
        if (jointsConnected(ragdoll.links, i, j)) continue;
        const a = ragdoll.points[i];
        const b = ragdoll.points[j];
        const dx = a.x - b.x;
        const dy = a.y - b.y;
        const dz = a.z - b.z;
        const dist = Math.hypot(dx, dy, dz);
        const minDist = ragdoll.radii[i] + ragdoll.radii[j];
        if (dist >= minDist) continue;
        const nx = dist > 0.0001 ? dx / dist : 1;
        const ny = dist > 0.0001 ? dy / dist : 0;
        const nz = dist > 0.0001 ? dz / dist : 0;
        const corr = (minDist - dist) * 0.45;
        a.x += nx * corr;
        a.y += ny * corr;
        a.z += nz * corr;
        b.x -= nx * corr;
        b.y -= ny * corr;
        b.z -= nz * corr;
      }
    }

    // 3. Mat floor & octagon cage containment
    for (let i = 0; i < ragdoll.points.length; i++) {
      const pt = ragdoll.points[i];
      const r = ragdoll.radii[i];
      const floorY = OCTAGON_FLOOR_Y + r * 0.72;
      if (pt.y < floorY) {
        pt.y = floorY;
        const prev = ragdoll.previous[i];
        prev.y = pt.y;
        prev.x = lerp(prev.x, pt.x, 0.14);
        prev.z = lerp(prev.z, pt.z, 0.14);
      }

      const radial = Math.hypot(pt.x, pt.z);
      if (radial > maxOctR - r) {
        const s = (maxOctR - r) / radial;
        pt.x *= s;
        pt.z *= s;
      }
    }

    // 4. Bone mid-sample floor check so limbs don't dip into mat
    const maxSampleLinks = Math.min(14, ragdoll.links.length);
    for (let i = 0; i < maxSampleLinks; i++) {
      const link = ragdoll.links[i];
      const pA = ragdoll.points[link.start];
      const pB = ragdoll.points[link.end];
      const floorY = OCTAGON_FLOOR_Y + link.radius * 0.75;
      for (let s = 1; s <= 2; s++) {
        const t = s * 0.33;
        const sampleY = pA.y + (pB.y - pA.y) * t;
        if (sampleY < floorY) {
          const corr = floorY - sampleY;
          pA.y += corr * (1 - t);
          pB.y += corr * t;
        }
      }
    }
  }
}
