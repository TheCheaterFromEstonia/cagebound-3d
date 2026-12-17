import * as THREE from 'three';
import { clamp, lerp } from './math';
import { AttackName, GroundPosition, GroundTransitionName, Vec3 } from './types';

export interface EulerPose {
  x: number;
  y: number;
  z: number;
}

export type TakedownAnimRole = 'NONE' | 'SHOOT' | 'VICTIM' | 'SPRAWL';

export interface FighterPose3D {
  bodyPos: Vec3;
  bodyRot: EulerPose;
  pelvisY: number;
  pelvisRot: EulerPose;
  torsoRot: EulerPose;
  headRot: EulerPose;
  leadUpperArm: EulerPose;
  leadLowerArm: EulerPose;
  rearUpperArm: EulerPose;
  rearLowerArm: EulerPose;
  leadUpperLeg: EulerPose;
  leadLowerLeg: EulerPose;
  rearUpperLeg: EulerPose;
  rearLowerLeg: EulerPose;
}

export interface PoseEvalInput {
  velocityX: number;
  velocityZ: number;
  motionPhase: number;
  isGuarding: boolean;
  guardBroken: boolean;
  rockedTimer: number;
  windupProgress: number;
  attackExtension: number;
  groundStrikeProgress?: number;
  incomingGroundStrikeProgress?: number;
  incomingGroundStrikeName?: AttackName;
  isKicking: boolean;
  kickExtension: number;
  attackName: AttackName;
  leanPitch: number;
  takedownLunge: number;
  takedownRole?: TakedownAnimRole;
  takedownProgress?: number;
  groundPosition: GroundPosition;
  isGroundTop: boolean;
  submissionProgress: number;
  groundTransitionFrom?: GroundPosition;
  groundTransitionTo?: GroundPosition;
  groundTransitionProgress?: number;
  groundTransitionName?: GroundTransitionName;
  timeSec: number;
}

// Anatomical Skeleton Constants (Meters, +Z forward, +Y up, +X Left/Lead, -X Right/Rear)
export const RIG_DIMS = {
  pelvisY: 0.95,
  torsoOffsetY: 0.1,
  headOffsetY: 0.62,
  headOffsetZ: 0.02,
  shoulderX: 0.23,
  shoulderY: 0.43,
  upperArmLen: 0.27,
  forearmContactY: -0.3,
  forearmContactZ: 0.015,
  hipX: 0.125,
  hipY: -0.05,
  thighLen: 0.42,
  shinLen: 0.43,
  shinContactY: -0.34,
  shinContactZ: 0.04,
  footContactY: -0.44,
  footContactZ: 0.1,
};

// Pre-allocated scratch math helpers (zero per-frame GC allocations)
const _mRoot = new THREE.Matrix4();
const _mBody = new THREE.Matrix4();
const _mPelvis = new THREE.Matrix4();
const _mTorso = new THREE.Matrix4();
const _mBase = new THREE.Matrix4();
const _mLimbUpper = new THREE.Matrix4();
const _mLimbLower = new THREE.Matrix4();
const _mLocal = new THREE.Matrix4();
const _mCheck = new THREE.Matrix4();
const _euler = new THREE.Euler(0, 0, 0, 'XYZ');
const _eulerYXZ = new THREE.Euler(0, 0, 0, 'YXZ');
const _pos = new THREE.Vector3();
const _quat = new THREE.Quaternion();
const _scale = new THREE.Vector3(1, 1, 1);

function smootherStep(t: number): number {
  const x = clamp(t, 0, 1);
  return x * x * x * (x * (x * 6 - 15) + 10);
}

function setMat(
  out: THREE.Matrix4,
  px: number,
  py: number,
  pz: number,
  rot: EulerPose,
  order: THREE.EulerOrder = 'XYZ'
): void {
  _pos.set(px, py, pz);
  if (order === 'YXZ') {
    _eulerYXZ.set(rot.x, rot.y, rot.z, 'YXZ');
    _quat.setFromEuler(_eulerYXZ);
  } else {
    _euler.set(rot.x, rot.y, rot.z, 'XYZ');
    _quat.setFromEuler(_euler);
  }
  out.compose(_pos, _quat, _scale);
}

function lerpEuler(a: EulerPose, b: EulerPose, t: number): EulerPose {
  return {
    x: lerp(a.x, b.x, t),
    y: lerp(a.y, b.y, t),
    z: lerp(a.z, b.z, t),
  };
}

function createStandingBaseline(leanPitch: number): FighterPose3D {
  return {
    bodyPos: { x: 0, y: 0, z: 0 },
    bodyRot: { x: 0, y: 0, z: 0 },
    pelvisY: RIG_DIMS.pelvisY,
    pelvisRot: { x: 0, y: -0.34, z: 0 }, // Bladed orthodox stance (Left +X forward)
    torsoRot: { x: 0.1 + leanPitch, y: 0.16, z: 0 },
    headRot: { x: 0.12, y: 0.14, z: 0 },
    // High MMA guard baselines (Left +X lead slightly extended, Right -X rear tight at jaw)
    leadUpperArm: { x: -1.18, y: 0.18, z: -0.18 },
    leadLowerArm: { x: -1.58, y: 0, z: 0 },
    rearUpperArm: { x: -1.08, y: -0.14, z: 0.18 },
    rearLowerArm: { x: -1.85, y: 0, z: 0 },
    // Athletic bent-knee MMA stance (Left lead forward, Right rear planted back)
    leadUpperLeg: { x: -0.44, y: 0.12, z: 0.09 },
    leadLowerLeg: { x: 0.56, y: 0, z: 0 },
    rearUpperLeg: { x: 0.24, y: -0.22, z: -0.09 },
    rearLowerLeg: { x: 0.34, y: 0, z: 0 },
  };
}

function lerpPose(a: FighterPose3D, b: FighterPose3D, t: number): FighterPose3D {
  return {
    bodyPos: {
      x: lerp(a.bodyPos.x, b.bodyPos.x, t),
      y: lerp(a.bodyPos.y, b.bodyPos.y, t),
      z: lerp(a.bodyPos.z, b.bodyPos.z, t),
    },
    bodyRot: lerpEuler(a.bodyRot, b.bodyRot, t),
    pelvisY: lerp(a.pelvisY, b.pelvisY, t),
    pelvisRot: lerpEuler(a.pelvisRot, b.pelvisRot, t),
    torsoRot: lerpEuler(a.torsoRot, b.torsoRot, t),
    headRot: lerpEuler(a.headRot, b.headRot, t),
    leadUpperArm: lerpEuler(a.leadUpperArm, b.leadUpperArm, t),
    leadLowerArm: lerpEuler(a.leadLowerArm, b.leadLowerArm, t),
    rearUpperArm: lerpEuler(a.rearUpperArm, b.rearUpperArm, t),
    rearLowerArm: lerpEuler(a.rearLowerArm, b.rearLowerArm, t),
    leadUpperLeg: lerpEuler(a.leadUpperLeg, b.leadUpperLeg, t),
    leadLowerLeg: lerpEuler(a.leadLowerLeg, b.leadLowerLeg, t),
    rearUpperLeg: lerpEuler(a.rearUpperLeg, b.rearUpperLeg, t),
    rearLowerLeg: lerpEuler(a.rearLowerLeg, b.rearLowerLeg, t),
  };
}

/**
 * Evaluates the lowest skeleton point (including padded surface radius margins) in local
 * fighter coordinates (where octagon mat sits at y = 0). Uses pre-allocated scratch matrices.
 */
export function computeMinimumJointY3D(pose: FighterPose3D): number {
  setMat(_mBody, pose.bodyPos.x, pose.bodyPos.y, pose.bodyPos.z, pose.bodyRot);
  setMat(_mPelvis, 0, pose.pelvisY, 0, pose.pelvisRot);
  _mBase.multiplyMatrices(_mBody, _mPelvis);

  let minY = Infinity;
  const checkPoint = (m: THREE.Matrix4, radiusMargin: number) => {
    _pos.setFromMatrixPosition(m);
    const bottomY = _pos.y - radiusMargin;
    if (bottomY < minY) minY = bottomY;
  };

  // Pelvis lower shorts rim
  checkPoint(_mBase, 0.115);

  // Torso, Neck & Head
  setMat(_mTorso, 0, RIG_DIMS.torsoOffsetY, 0, pose.torsoRot);
  _mTorso.premultiply(_mBase);
  setMat(_mLocal, 0, RIG_DIMS.headOffsetY, RIG_DIMS.headOffsetZ, pose.headRot);
  _mCheck.multiplyMatrices(_mTorso, _mLocal);
  checkPoint(_mCheck, 0.125);

  // Lead Arm (Shoulder -> Elbow -> Gloved Wrist)
  setMat(_mLimbUpper, RIG_DIMS.shoulderX, RIG_DIMS.shoulderY, 0, pose.leadUpperArm, 'YXZ');
  _mLimbUpper.premultiply(_mTorso);
  setMat(_mLimbLower, 0, -RIG_DIMS.upperArmLen, 0, pose.leadLowerArm);
  _mLimbLower.premultiply(_mLimbUpper);
  checkPoint(_mLimbLower, 0.055);
  setMat(_mLocal, 0, RIG_DIMS.forearmContactY, RIG_DIMS.forearmContactZ, { x: 0, y: 0, z: 0 });
  _mCheck.multiplyMatrices(_mLimbLower, _mLocal);
  checkPoint(_mCheck, 0.062);

  // Rear Arm
  setMat(_mLimbUpper, -RIG_DIMS.shoulderX, RIG_DIMS.shoulderY, 0, pose.rearUpperArm, 'YXZ');
  _mLimbUpper.premultiply(_mTorso);
  setMat(_mLimbLower, 0, -RIG_DIMS.upperArmLen, 0, pose.rearLowerArm);
  _mLimbLower.premultiply(_mLimbUpper);
  checkPoint(_mLimbLower, 0.055);
  setMat(_mLocal, 0, RIG_DIMS.forearmContactY, RIG_DIMS.forearmContactZ, { x: 0, y: 0, z: 0 });
  _mCheck.multiplyMatrices(_mLimbLower, _mLocal);
  checkPoint(_mCheck, 0.062);

  // Lead Leg (Hip -> Knee -> Ankle -> Foot)
  setMat(_mLimbUpper, RIG_DIMS.hipX, RIG_DIMS.hipY, 0, pose.leadUpperLeg, 'YXZ');
  _mLimbUpper.premultiply(_mBase);
  setMat(_mLimbLower, 0, -RIG_DIMS.thighLen, 0, pose.leadLowerLeg);
  _mLimbLower.premultiply(_mLimbUpper);
  checkPoint(_mLimbLower, 0.065);
  setMat(_mLocal, 0, -RIG_DIMS.shinLen, 0, { x: 0, y: 0, z: 0 });
  _mCheck.multiplyMatrices(_mLimbLower, _mLocal);
  checkPoint(_mCheck, 0.052);
  setMat(_mLocal, 0, -RIG_DIMS.shinLen - 0.02, 0.09, { x: 0, y: 0, z: 0 });
  _mCheck.multiplyMatrices(_mLimbLower, _mLocal);
  checkPoint(_mCheck, 0.036);

  // Rear Leg
  setMat(_mLimbUpper, -RIG_DIMS.hipX, RIG_DIMS.hipY, 0, pose.rearUpperLeg, 'YXZ');
  _mLimbUpper.premultiply(_mBase);
  setMat(_mLimbLower, 0, -RIG_DIMS.thighLen, 0, pose.rearLowerLeg);
  _mLimbLower.premultiply(_mLimbUpper);
  checkPoint(_mLimbLower, 0.065);
  setMat(_mLocal, 0, -RIG_DIMS.shinLen, 0, { x: 0, y: 0, z: 0 });
  _mCheck.multiplyMatrices(_mLimbLower, _mLocal);
  checkPoint(_mCheck, 0.052);
  setMat(_mLocal, 0, -RIG_DIMS.shinLen - 0.02, 0.09, { x: 0, y: 0, z: 0 });
  _mCheck.multiplyMatrices(_mLimbLower, _mLocal);
  checkPoint(_mCheck, 0.036);

  return minY;
}

function enforceFloorClearance(pose: FighterPose3D, minFloorGap = 0.008): void {
  const minY = computeMinimumJointY3D(pose);
  if (minY < minFloorGap) {
    pose.bodyPos.y += minFloorGap - minY;
  }
}

/**
 * Evaluates biomechanical UFC Double-Leg Takedown Shot, Victim Reaction, and Sprawl Defense.
 */
function evaluateDoubleLegPose(
  role: TakedownAnimRole,
  progress: number,
  leanPitch: number
): FighterPose3D {
  const pose = createStandingBaseline(leanPitch);
  const p = clamp(progress, 0, 1);

  if (role === 'SHOOT') {
    // Phase 1 (0..0.32): Level Change (drop hips straight down via knee bend, chest upright, chin/eyes up)
    // Phase 2 (0.32..0.72): Deep Penetration Step + Shoulder Drive into ribs/hips + Clamp Hands Behind Knees
    // Phase 3 (0.72..1.00): Turn the Corner / Lift & Drive diagonally
    const lvl = smootherStep(p / 0.32);
    const drive = smootherStep((p - 0.25) / 0.45);
    const corner = smootherStep((p - 0.68) / 0.32);

    pose.pelvisY = lerp(RIG_DIMS.pelvisY, 0.56, lvl) + 0.05 * corner;
    pose.pelvisRot = {
      x: 0.14 * drive,
      y: lerp(-0.34, -0.06, drive) - 0.28 * corner,
      z: 0,
    };
    pose.bodyPos.z = 0.58 * drive + 0.1 * corner;
    pose.bodyPos.x = -0.14 * corner;

    // Upright level change -> strong forward shoulder drive pinned outside hip
    pose.torsoRot = {
      x: lerp(0.1, 0.26, lvl) + lerp(0, 0.46, drive),
      y: lerp(0.16, -0.18, drive) - 0.3 * corner,
      z: -0.14 * drive,
    };
    pose.headRot = {
      x: -0.22 * drive, // Eyes up / neck rigid driving ear into hip
      y: 0.34 * drive,
      z: -0.18 * drive,
    };

    // Deep penetration step with lead leg & trailing drive knee hovering cleanly above mat
    pose.leadUpperLeg = {
      x: lerp(-0.44, -1.38, lvl) - 0.14 * drive,
      y: lerp(0.12, 0.04, drive),
      z: 0.14,
    };
    pose.leadLowerLeg = {
      x: lerp(0.56, 1.44, lvl) + 0.08 * drive,
      y: 0,
      z: 0,
    };
    pose.rearUpperLeg = {
      x: lerp(0.24, 0.52, lvl) + 0.28 * drive,
      y: -0.1,
      z: -0.1,
    };
    pose.rearLowerLeg = {
      x: lerp(0.34, 1.05, lvl) - 0.32 * drive,
      y: 0,
      z: 0,
    };

    // Both arms shoot forward (+Z) and clamp inward behind defender's knees/thighs!
    pose.leadUpperArm = {
      x: lerp(-1.18, -0.85, lvl) - 0.65 * drive,
      y: lerp(0.18, -0.32, drive),
      z: lerp(-0.18, 0.08, drive),
    };
    pose.leadLowerArm = {
      x: lerp(-1.58, -1.7, lvl) + 0.85 * drive,
      y: 0,
      z: 0,
    };
    pose.rearUpperArm = {
      x: lerp(-1.08, -0.85, lvl) - 0.65 * drive,
      y: lerp(-0.14, 0.32, drive),
      z: lerp(0.18, -0.08, drive),
    };
    pose.rearLowerArm = {
      x: lerp(-1.85, -1.7, lvl) + 0.88 * drive,
      y: 0,
      z: 0,
    };

    enforceFloorClearance(pose, 0.015);
    return pose;
  }

  if (role === 'SPRAWL') {
    const sp = Math.sin(p * Math.PI);
    pose.pelvisY = lerp(RIG_DIMS.pelvisY, 0.64, sp);
    pose.bodyPos.z = -0.34 * sp;
    pose.torsoRot = { x: lerp(0.1, 0.82, sp), y: 0, z: 0 };
    pose.headRot = { x: -0.35 * sp, y: 0, z: 0 };
    pose.leadUpperLeg = { x: lerp(-0.44, 0.68, sp), y: 0.14, z: 0.22 };
    pose.leadLowerLeg = { x: lerp(0.56, 0.38, sp), y: 0, z: 0 };
    pose.rearUpperLeg = { x: lerp(0.24, 0.78, sp), y: -0.14, z: -0.22 };
    pose.rearLowerLeg = { x: lerp(0.34, 0.32, sp), y: 0, z: 0 };
    pose.leadUpperArm = { x: -1.15 - 0.25 * sp, y: 0.25, z: -0.24 };
    pose.leadLowerArm = { x: -1.1, y: 0, z: 0 };
    pose.rearUpperArm = { x: -1.15 - 0.25 * sp, y: -0.25, z: 0.24 };
    pose.rearLowerArm = { x: -1.1, y: 0, z: 0 };
    enforceFloorClearance(pose, 0.015);
    return pose;
  }

  // VICTIM reacting to incoming double-leg shot (hips pull back, hands dig down to crossface/underhook)
  const r = Math.sin(p * Math.PI);
  pose.pelvisY = lerp(RIG_DIMS.pelvisY, 0.82, r);
  pose.bodyPos.z = -0.12 * r;
  pose.bodyRot.x = -0.14 * r;
  pose.torsoRot = { x: 0.24 * r, y: 0, z: 0 };
  pose.leadUpperArm = { x: -0.78, y: 0.2, z: -0.22 };
  pose.leadLowerArm = { x: -1.05, y: 0, z: 0 };
  pose.rearUpperArm = { x: -0.78, y: -0.2, z: 0.22 };
  pose.rearLowerArm = { x: -1.05, y: 0, z: 0 };
  enforceFloorClearance(pose, 0.012);
  return pose;
}

/**
 * Computes UFC-authentic anatomical joint rotations for standing, striking,
 * double-leg takedowns, grappling stances, and smooth orbital ground transitions
 * with real-time Forward-Kinematics floor clearance (zero canvas clipping).
 */
export function evaluateFighterPose3D(input: PoseEvalInput): FighterPose3D {
  const trName = input.groundTransitionName ?? 'NONE';
  const trFrom = input.groundTransitionFrom ?? 'STANDING';
  const trTo = input.groundTransitionTo ?? input.groundPosition;
  const trRaw = input.groundTransitionProgress ?? 1;

  if (trName !== 'NONE' && trRaw < 0.999) {
    const t = smootherStep(clamp(trRaw, 0, 1));
    const arc = Math.sin(t * Math.PI);

    const fromPose =
      trFrom === 'STANDING'
        ? trName === 'DOUBLE_LEG_SLAM' && input.isGroundTop
          ? evaluateDoubleLegPose('SHOOT', 0.82, 0)
          : createStandingBaseline(input.leanPitch)
        : evaluateGroundStancePose(trFrom, input);
    const toPose =
      trTo === 'STANDING'
        ? createStandingBaseline(input.leanPitch)
        : evaluateGroundStancePose(trTo, input);

    const blended = lerpPose(fromPose, toPose, t);
    applyGroundTransitionChoreography(blended, trName, input.isGroundTop, arc, t);
    enforceFloorClearance(blended, 0.012);
    return blended;
  }

  if (input.groundPosition !== 'STANDING') {
    const gPose = evaluateGroundStancePose(input.groundPosition, input);
    enforceFloorClearance(gPose, 0.012);
    return gPose;
  }

  if (input.takedownRole && input.takedownRole !== 'NONE') {
    return evaluateDoubleLegPose(
      input.takedownRole,
      input.takedownProgress ?? input.takedownLunge,
      input.leanPitch
    );
  }

  const pose = createStandingBaseline(input.leanPitch);

  // Footwork & bounce
  const speed = Math.hypot(input.velocityX, input.velocityZ);
  const stepCycle = Math.sin(input.motionPhase);
  pose.bodyPos.y =
    Math.abs(Math.sin(input.motionPhase * 2.0)) * (0.014 + Math.min(0.022, speed * 0.008)) -
    0.025;
  pose.bodyPos.z = input.takedownLunge * 0.34;
  pose.bodyRot.x = input.takedownLunge * 0.52;

  // Fade locomotion in continuously instead of snapping into a full stride at
  // a fixed speed threshold. This keeps slow pivots and stance adjustments alive.
  const locomotionBlend = smootherStep(clamp((speed - 0.035) / 0.42, 0, 1));
  const stride = stepCycle * Math.min(0.24, speed * 0.085) * locomotionBlend;
  pose.leadUpperLeg.x += stride;
  pose.rearUpperLeg.x -= stride;
  pose.leadLowerLeg.x = lerp(pose.leadLowerLeg.x, clamp(0.56 - stride * 0.5, 0.2, 0.95), locomotionBlend);
  pose.rearLowerLeg.x = lerp(pose.rearLowerLeg.x, clamp(0.34 + stride * 0.5, 0.15, 0.85), locomotionBlend);
  // Subtle shoulder counter-swing gives footwork a connected full-body rhythm.
  pose.leadUpperArm.y += Math.sin(input.motionPhase + Math.PI) * 0.035 * locomotionBlend;
  pose.rearUpperArm.y += Math.sin(input.motionPhase) * 0.035 * locomotionBlend;

  if (input.rockedTimer > 0) {
    const wobble = Math.sin(input.timeSec * 9.5);
    pose.bodyRot.z = wobble * 0.18;
    pose.torsoRot.x = -0.08;
    pose.leadUpperArm = { x: -0.68, y: 0.1, z: 0.28 };
    pose.leadLowerArm = { x: -1.1, y: 0, z: 0 };
    pose.rearUpperArm = { x: -0.68, y: -0.1, z: -0.28 };
    pose.rearLowerArm = { x: -1.1, y: 0, z: 0 };
  }

  if (input.guardBroken) {
    pose.torsoRot.x = -0.28;
    pose.headRot.x = -0.26;
    pose.leadUpperArm = { x: -0.35, y: 0, z: 0.72 };
    pose.leadLowerArm = { x: -0.55, y: 0, z: 0 };
    pose.rearUpperArm = { x: -0.35, y: 0, z: -0.72 };
    pose.rearLowerArm = { x: -0.55, y: 0, z: 0 };
    return pose;
  }

  if (input.isGuarding) {
    pose.torsoRot.x = 0.24;
    pose.headRot.x = 0.28;
    pose.leadUpperArm = { x: -1.62, y: -0.28, z: -0.22 };
    pose.leadLowerArm = { x: -1.92, y: 0, z: 0 };
    pose.rearUpperArm = { x: -1.62, y: 0.28, z: 0.22 };
    pose.rearLowerArm = { x: -1.92, y: 0, z: 0 };
  }

  // Smooth attack envelopes at both ends. The same pose evaluator drives
  // rendered limbs and strike-contact FK, so this eases visuals without desyncing hits.
  const wind = smootherStep(clamp(input.windupProgress, 0, 1));
  const ext = smootherStep(clamp(input.attackExtension, 0, 1));
  const kickExt = smootherStep(clamp(input.kickExtension, 0, 1));

  if (input.isKicking && kickExt > 0.005) {
    if (input.attackName === 'FRONT KICK') {
      // UFC Switch Roundhouse Body Kick: upper body counter-leans right (-X), left (+X) leg chambers & whips 90° horizontally across ribs
      const chamber = clamp(kickExt / 0.32, 0, 1);
      const whip = clamp((kickExt - 0.1) / 0.78, 0, 1);
      pose.pelvisRot = {
        x: -0.14 * kickExt,
        y: lerp(-0.34, -0.72, kickExt),
        z: 0.34 * kickExt,
      };
      pose.bodyRot.z = lerp(0, 0.24, kickExt);
      pose.torsoRot = { x: -0.14 * kickExt, y: -0.1 * kickExt, z: -0.12 * kickExt };
      pose.bodyPos.z += 0.56 * whip;
      pose.leadUpperLeg = {
        x: lerp(-0.44, -0.06, chamber),
        y: lerp(0.12, -0.84, whip),
        z: lerp(0.09, 1.52, chamber),
      };
      pose.leadLowerLeg = {
        x: lerp(0.56, 1.44, chamber * (1 - whip)) + lerp(0, 0.06, whip),
        y: 0,
        z: 0,
      };
      pose.rearUpperLeg = { x: 0.12, y: -0.42 * kickExt, z: -0.06 };
      pose.rearLowerLeg = { x: 0.18, y: 0, z: 0 };
      pose.leadUpperArm = { x: lerp(-1.18, 0.25, whip), y: 0.2, z: 0.36 * whip };
      pose.leadLowerArm = { x: lerp(-1.58, -0.5, whip), y: 0, z: 0 };
      pose.rearUpperArm = { x: -1.56, y: 0.22, z: 0.16 };
    } else {
      // UFC Power Rear Roundhouse Body Kick: upper body counter-leans left (+X), right (-X) leg chambers & whips 90° horizontally across liver/ribs
      const chamber = clamp(kickExt / 0.3, 0, 1);
      const whip = clamp((kickExt - 0.1) / 0.78, 0, 1);
      pose.pelvisRot = {
        x: -0.12 * kickExt,
        y: lerp(-0.34, 0.56, kickExt),
        z: -0.36 * kickExt,
      };
      pose.bodyRot.z = lerp(0, -0.24, kickExt);
      pose.torsoRot = { x: -0.14 * kickExt, y: 0.1 * kickExt, z: 0.12 * kickExt };
      pose.bodyPos.z += 0.62 * whip;

      pose.leadUpperLeg = { x: -0.16, y: 0.72 * kickExt, z: 0.06 };
      pose.leadLowerLeg = { x: 0.2, y: 0, z: 0 };

      pose.rearUpperLeg = {
        x: lerp(0.24, -0.06, chamber),
        y: lerp(-0.22, 0.96, whip),
        z: lerp(-0.09, -1.54, chamber),
      };
      pose.rearLowerLeg = {
        x: lerp(0.34, 1.48, chamber * (1 - whip)) + lerp(0, 0.06, whip),
        y: 0,
        z: 0,
      };

      pose.rearUpperArm = { x: lerp(-1.08, 0.32, whip), y: -0.22, z: -0.38 * whip };
      pose.rearLowerArm = { x: lerp(-1.85, -0.5, whip), y: 0, z: 0 };
      pose.leadUpperArm = { x: -1.58, y: -0.24, z: -0.16 };
    }
    return pose;
  }

  if (wind > 0.005 || ext > 0.005) {
    switch (input.attackName) {
      case 'JAB': {
        // Stiff lead step + shoulder snaps straight while rear hand glues to chin
        pose.bodyPos.z += 0.24 * ext;
        pose.pelvisRot.y = lerp(-0.34, -0.36, ext) + 0.08 * wind;
        pose.torsoRot.y = lerp(0.16, -0.1, ext) + 0.14 * wind;
        pose.torsoRot.x = 0.07 + 0.06 * ext;
        pose.headRot.y = lerp(0.14, 0.2, ext);
        pose.leadUpperArm = {
          x: lerp(-1.18, -1.82, ext) + 0.16 * wind,
          y: lerp(0.18, 0.3, ext),
          z: lerp(-0.18, -0.04, ext),
        };
        pose.leadLowerArm = { x: lerp(-1.58, -0.04, ext), y: 0, z: 0 };
        pose.rearUpperArm = { x: -1.54, y: 0.26, z: 0.18 };
        pose.rearLowerArm = { x: -1.98, y: 0, z: 0 };
        break;
      }
      case 'CROSS': {
        // Kinetic chain: rear heel pivot -> hip rotation -> shoulder whip -> chin tucked behind shoulder
        pose.bodyPos.z += 0.32 * ext;
        pose.pelvisRot.y = lerp(-0.34, 0.24, ext) - 0.18 * wind;
        pose.torsoRot.y = lerp(0.16, 0.28, ext) - 0.24 * wind;
        pose.torsoRot.x = 0.08 + 0.12 * ext;
        pose.headRot.z = -0.16 * ext;
        pose.rearUpperArm = {
          x: lerp(-1.08, -1.84, ext) + 0.26 * wind,
          y: lerp(-0.14, -0.24, ext),
          z: lerp(0.18, 0.04, ext),
        };
        pose.rearLowerArm = { x: lerp(-1.85, -0.03, ext), y: 0, z: 0 };
        pose.rearUpperLeg = { x: 0.3, y: lerp(-0.22, 0.32, ext), z: -0.09 };
        pose.leadUpperArm = { x: -1.5, y: -0.24, z: -0.16 };
        pose.leadLowerArm = { x: -1.94, y: 0, z: 0 };
        break;
      }
      case 'LEFT HOOK': {
        const swing = Math.sin(ext * Math.PI * 0.72);
        // Compact lead hook: rotate from the floor through the hips and trunk,
        // keep the elbow bent near 90 degrees, and avoid a wide looping arm.
        pose.bodyPos.z += 0.12 * ext;
        pose.pelvisRot.y = lerp(-0.34, -0.56, swing) + 0.12 * wind;
        pose.torsoRot.y = lerp(0.16, -0.42, swing) + 0.2 * wind;
        pose.torsoRot.x = 0.06 + 0.035 * swing;
        pose.bodyRot.z = -0.035 * swing;
        pose.leadUpperArm = {
          x: -0.3,
          y: lerp(0.22 * wind, -0.52, swing),
          z: lerp(0.78, 1.28, clamp(wind + ext * 1.5, 0, 1)),
        };
        pose.leadLowerArm = { x: -1.48, y: 0, z: 0 };
        // Rear glove stays glued to the jaw as the lead shoulder rolls.
        pose.rearUpperArm = { x: -1.58, y: 0.24, z: 0.14 };
        pose.rearLowerArm = { x: -2.02, y: 0, z: 0 };
        break;
      }
      case 'RIGHT HOOK': {
        const swing = Math.sin(ext * Math.PI * 0.72);
        // Rear hook mirrors the lead mechanics: rear-foot/hip turn first,
        // compact shoulder arc, bent elbow and the lead hand protecting the jaw.
        pose.bodyPos.z += 0.14 * ext;
        pose.pelvisRot.y = lerp(-0.34, 0.52, swing) - 0.14 * wind;
        pose.torsoRot.y = lerp(0.16, 0.48, swing) - 0.22 * wind;
        pose.torsoRot.x = 0.06 + 0.035 * swing;
        pose.bodyRot.z = 0.035 * swing;
        pose.rearUpperArm = {
          x: -0.3,
          y: lerp(-0.22 * wind, 0.56, swing),
          z: lerp(-0.78, -1.28, clamp(wind + ext * 1.5, 0, 1)),
        };
        pose.rearLowerArm = { x: -1.48, y: 0, z: 0 };
        pose.leadUpperArm = { x: -1.58, y: -0.24, z: -0.14 };
        pose.leadLowerArm = { x: -2.02, y: 0, z: 0 };
        break;
      }
      default:
        break;
    }
  }

  return pose;
}

function evaluateGroundStancePose(
  position: GroundPosition,
  input: PoseEvalInput
): FighterPose3D {
  const pose = createStandingBaseline(0);
  const breathe = Math.sin(input.timeSec * 3.4) * 0.028;
  const groundProgress = clamp(input.groundStrikeProgress ?? 0, 0, 1);
  const gnp = Math.sin(groundProgress * Math.PI);
  const subPull =
    Math.sin(input.timeSec * 12) * 0.045 * clamp(input.submissionProgress / 100, 0, 1);

  if (position === 'SUBMISSION') {
    if (input.isGroundTop) {
      // Attacker perpendicular across chest, bridging hips back to hyperextend trapped arm
      pose.bodyPos = { x: 0.28, y: 0.22, z: 0.05 };
      pose.bodyRot = { x: -0.94 - subPull, y: 1.38, z: 0.12 };
      pose.pelvisY = 0.12;
      pose.pelvisRot = { x: 0, y: 0, z: 0 };
      pose.torsoRot = { x: -0.35 - subPull, y: 0, z: 0 };
      pose.leadUpperArm = { x: -1.35, y: -0.2, z: -0.25 };
      pose.leadLowerArm = { x: -1.2, y: 0, z: 0 };
      pose.rearUpperArm = { x: -1.35, y: 0.2, z: 0.25 };
      pose.rearLowerArm = { x: -1.2, y: 0, z: 0 };
      pose.leadUpperLeg = { x: -1.26, y: 0.16, z: 0.12 };
      pose.leadLowerLeg = { x: 1.48, y: 0, z: 0 };
      pose.rearUpperLeg = { x: -1.16, y: -0.16, z: -0.12 };
      pose.rearLowerLeg = { x: 1.42, y: 0, z: 0 };
    } else {
      // Defender supine fighting hands cleanly on mat
      pose.bodyPos = { x: -0.06, y: 0.16, z: -0.16 };
      pose.bodyRot = { x: -Math.PI * 0.48, y: 0, z: 0.24 + subPull };
      pose.pelvisY = 0;
      pose.pelvisRot = { x: 0, y: 0, z: 0 };
      pose.torsoRot = { x: 0.28, y: 0.2, z: 0 };
      pose.leadUpperArm = { x: -1.78, y: -0.22, z: 0 };
      pose.leadLowerArm = { x: -0.42, y: 0, z: 0 };
      pose.rearUpperArm = { x: -1.55, y: 0.35, z: 0 };
      pose.rearLowerArm = { x: -1.35, y: 0, z: 0 };
      pose.leadUpperLeg = { x: -0.45, y: 0, z: 0.24 };
      pose.leadLowerLeg = { x: 0.72, y: 0, z: 0 };
      pose.rearUpperLeg = { x: -0.45, y: 0, z: -0.24 };
      pose.rearLowerLeg = { x: 0.72, y: 0, z: 0 };
    }
    return pose;
  }

  if (!input.isGroundTop) {
    // Bottom Fighter (supine shoulder blades & hips cleanly above y = 0 mat)
    pose.pelvisY = 0;
    pose.pelvisRot = { x: 0, y: 0, z: 0 };

    if (position === 'CLOSED_GUARD') {
      pose.bodyPos = { x: 0, y: 0.16, z: -0.26 };
      pose.bodyRot = { x: -Math.PI * 0.42, y: 0, z: 0 };
      pose.torsoRot = { x: 0.28 + breathe, y: 0, z: 0 };
      pose.headRot = { x: 0.32, y: 0, z: 0 };
      pose.leadUpperLeg = { x: -1.32, y: -0.32, z: 0.54 };
      pose.leadLowerLeg = { x: 1.72, y: 0, z: 0 };
      pose.rearUpperLeg = { x: -1.32, y: 0.32, z: -0.54 };
      pose.rearLowerLeg = { x: 1.72, y: 0, z: 0 };
    } else if (position === 'HALF_GUARD') {
      pose.bodyPos = { x: -0.16, y: 0.18, z: -0.18 };
      pose.bodyRot = { x: -Math.PI * 0.44, y: 0.24, z: 0.56 };
      pose.torsoRot = { x: 0.22 + breathe, y: -0.18, z: 0 };
      pose.headRot = { x: 0.26, y: 0, z: 0 };
      pose.leadUpperLeg = { x: -1.16, y: -0.16, z: 0.22 };
      pose.leadLowerLeg = { x: 1.48, y: 0, z: 0 };
      pose.rearUpperLeg = { x: -0.42, y: 0, z: -0.16 };
      pose.rearLowerLeg = { x: 0.62, y: 0, z: 0 };
    } else if (position === 'SIDE_CONTROL') {
      pose.bodyPos = { x: -0.08, y: 0.16, z: -0.16 };
      pose.bodyRot = { x: -Math.PI * 0.48, y: 0, z: 0.36 };
      pose.torsoRot = { x: 0.14 + breathe, y: -0.28, z: 0 };
      pose.headRot = { x: 0.16, y: -0.35, z: 0 };
      pose.leadUpperLeg = { x: -0.62, y: -0.12, z: 0.22 };
      pose.leadLowerLeg = { x: 1.08, y: 0, z: 0 };
      pose.rearUpperLeg = { x: -0.44, y: 0.08, z: -0.2 };
      pose.rearLowerLeg = { x: 0.92, y: 0, z: 0 };
    } else {
      // FULL MOUNT bottom: knees slightly bent up toward hips so feet sit ON the mat instead of clipping
      pose.bodyPos = { x: 0, y: 0.15, z: -0.1 };
      pose.bodyRot = { x: -Math.PI * 0.48, y: 0, z: 0 };
      pose.torsoRot = { x: 0.1 + breathe, y: 0, z: 0 };
      pose.headRot = { x: 0.16, y: 0, z: 0 };
      pose.leadUpperLeg = { x: -0.42, y: 0, z: 0.26 };
      pose.leadLowerLeg = { x: 0.72, y: 0, z: 0 };
      pose.rearUpperLeg = { x: -0.42, y: 0, z: -0.26 };
      pose.rearLowerLeg = { x: 0.72, y: 0, z: 0 };
    }

    if (position === 'SIDE_CONTROL' && !input.isGuarding) {
      pose.leadUpperArm = { x: -1.24, y: -0.52, z: -0.28 };
      pose.leadLowerArm = { x: -1.62, y: 0, z: 0 };
      pose.rearUpperArm = { x: -0.94, y: 0.25, z: 0.32 };
      pose.rearLowerArm = { x: -1.48, y: 0, z: 0 };
    } else {
      const gBoost = input.isGuarding ? 0.34 : 0;
      pose.leadUpperArm = { x: -1.48 - gBoost, y: -0.2, z: -0.14 };
      pose.leadLowerArm = { x: -1.72, y: 0, z: 0 };
      pose.rearUpperArm = { x: -1.48 - gBoost, y: 0.2, z: 0.14 };
      pose.rearLowerArm = { x: -1.72, y: 0, z: 0 };
    }

    // Defensive response to the top fighter's ground strike: the bottom
    // fighter shells, tucks the chin and turns a shoulder into the incoming
    // blow, then returns to their positional frame.
    const incoming = clamp(input.incomingGroundStrikeProgress ?? 0, 0, 1);
    if (incoming > 0 && incoming < 1) {
      const coverIn = smootherStep(clamp(incoming / 0.3, 0, 1));
      const coverOut = smootherStep(clamp((incoming - 0.62) / 0.38, 0, 1));
      const cover = coverIn * (1 - coverOut);
      const hookSide = input.incomingGroundStrikeName === 'GROUND_HEAVY' ? 1 : -1;
      pose.leadUpperArm.x -= 0.22 * cover;
      pose.leadUpperArm.z -= 0.12 * cover;
      pose.leadLowerArm.x -= 0.2 * cover;
      pose.rearUpperArm.x -= 0.22 * cover;
      pose.rearUpperArm.z += 0.12 * cover;
      pose.rearLowerArm.x -= 0.2 * cover;
      pose.headRot.x += 0.18 * cover;
      pose.torsoRot.x += 0.08 * cover;
      pose.bodyRot.z += hookSide * 0.075 * cover;
      pose.bodyPos.y += 0.018 * cover;
    }
    return pose;
  }

  // Top Fighter
  pose.pelvisY = 0.44;
  pose.pelvisRot = { x: 0, y: 0, z: 0 };

  if (position === 'CLOSED_GUARD') {
    // Closed guard: kneeling between the bottom fighter's thighs, hips low,
    // chest inclined forward rather than sitting back outside their guard.
    pose.bodyPos = { x: 0, y: 0.02, z: 0.18 };
    pose.bodyRot = { x: 0, y: 0, z: 0 };
    pose.pelvisY = 0.12;
    pose.torsoRot = { x: 0.52 + breathe - gnp * 0.12, y: gnp * 0.18, z: 0 };
    pose.headRot = { x: -0.18, y: 0, z: 0 };
    pose.leadUpperLeg = { x: -0.96, y: -0.2, z: 0.52 };
    pose.leadLowerLeg = { x: 1.68, y: 0, z: 0 };
    pose.rearUpperLeg = { x: -0.96, y: 0.2, z: -0.52 };
    pose.rearLowerLeg = { x: 1.68, y: 0, z: 0 };
  } else if (position === 'HALF_GUARD') {
    // Half guard: lower the hips into the trapped-leg position. The previous
    // standing-height pelvis made the top fighter hover above the defender.
    pose.pelvisY = 0.22;
    pose.bodyPos = { x: 0.2, y: 0.08, z: 0.22 };
    pose.bodyRot = { x: 0.08, y: -0.28, z: -0.08 };
    pose.torsoRot = { x: 0.3 + breathe - gnp * 0.12, y: 0.12 + gnp * 0.18, z: 0 };
    pose.headRot = { x: -0.16, y: 0, z: 0 };
    pose.leadUpperLeg = { x: -0.82, y: -0.12, z: 0.28 };
    pose.leadLowerLeg = { x: 1.5, y: 0, z: 0 };
    pose.rearUpperLeg = { x: -0.28, y: 0.42, z: -0.5 };
    pose.rearLowerLeg = { x: 0.92, y: 0, z: 0 };
  } else if (position === 'SIDE_CONTROL') {
    // Side control: rotate the torso perpendicular across the chest and
    // keep the hips low with knees spread for a stable, pressure-based base.
    pose.bodyPos = { x: 0.34, y: 0.1, z: -0.02 };
    pose.bodyRot = { x: 0.06, y: -1.48, z: -0.04 };
    pose.pelvisY = 0.22;
    pose.torsoRot = { x: 0.24 + breathe - gnp * 0.12, y: gnp * 0.18, z: 0 };
    pose.headRot = { x: -0.18, y: 0.12, z: 0 };
    pose.leadUpperLeg = { x: -0.72, y: -0.32, z: 0.38 };
    pose.leadLowerLeg = { x: 1.28, y: 0, z: 0 };
    pose.rearUpperLeg = { x: -0.26, y: 0.3, z: -0.42 };
    pose.rearLowerLeg = { x: 0.78, y: 0, z: 0 };
  } else {
    // Full mount: pelvis centered above the opponent's abdomen, chest
    // inclined forward, knees flared and shins folded beside the ribs.
    pose.bodyPos = { x: 0, y: 0.1, z: 0.02 };
    pose.bodyRot = { x: 0, y: 0, z: 0 };
    pose.pelvisY = 0.3;
    pose.torsoRot = { x: 0.16 + breathe + gnp * 0.16, y: gnp * 0.22, z: 0 };
    pose.headRot = { x: -0.08, y: 0, z: 0 };
    pose.leadUpperLeg = { x: -1.18, y: -0.28, z: 0.48 };
    pose.leadLowerLeg = { x: 1.72, y: 0, z: 0 };
    pose.rearUpperLeg = { x: -1.18, y: 0.28, z: -0.48 };
    pose.rearLowerLeg = { x: 1.72, y: 0, z: 0 };
  }

  if (position === 'SIDE_CONTROL' && gnp < 0.05) {
    pose.leadUpperArm = { x: -1.35, y: 0.55, z: 0.32 };
    pose.leadLowerArm = { x: -1.65, y: 0, z: 0 };
    pose.rearUpperArm = { x: -1.18, y: -0.45, z: -0.28 };
    pose.rearLowerArm = { x: -1.45, y: 0, z: 0 };
  } else {
    pose.leadUpperArm = { x: -1.1 - gnp * 0.48, y: 0, z: 0.16 };
    pose.leadLowerArm = { x: lerp(-1.25, -0.22, gnp * 0.75), y: 0, z: 0 };
    pose.rearUpperArm = { x: -1.15 - gnp * 0.8, y: 0, z: -0.16 };
    pose.rearLowerArm = { x: lerp(-1.3, -0.08, gnp), y: 0, z: 0 };
  }

  // Ground-and-pound uses a monotonic 0..1 strike clock rather than the
  // standing-strike extension envelope. This gives us distinct load, impact,
  // and recovery phases instead of a single arm twitch at peak extension.
  if (input.isGroundTop && groundProgress > 0 && groundProgress < 1) {
    const prepEnd = 0.28;
    const impactEnd = 0.58;
    const blend = (from: EulerPose, to: EulerPose, t: number) =>
      lerpEuler(from, to, smootherStep(clamp(t, 0, 1)));
    const sampleArm = (base: EulerPose, loaded: EulerPose, impact: EulerPose): EulerPose => {
      if (groundProgress < prepEnd) return blend(base, loaded, groundProgress / prepEnd);
      if (groundProgress < impactEnd)
        return blend(loaded, impact, (groundProgress - prepEnd) / (impactEnd - prepEnd));
      return blend(impact, base, (groundProgress - impactEnd) / (1 - impactEnd));
    };

    const drive = Math.sin(groundProgress * Math.PI);
    if (input.attackName === 'GROUND_LIGHT') {
      // Lead hammerfist: short shoulder load, elbow remains flexed, then a
      // downward arc. Rear palm stays posted to preserve the mount/ride base.
      const baseLead = { x: -1.1 - gnp * 0.48, y: 0, z: 0.16 };
      pose.leadUpperArm = sampleArm(
        baseLead,
        { x: -0.78, y: 0.38, z: 0.72 },
        { x: -1.58, y: 0.08, z: 0.34 }
      );
      pose.leadLowerArm = sampleArm(
        { x: -1.25, y: 0, z: 0 },
        { x: -1.05, y: 0, z: 0 },
        { x: -0.72, y: 0, z: 0 }
      );
      pose.rearUpperArm = { x: -1.38, y: -0.22, z: -0.22 };
      pose.rearLowerArm = { x: -1.68, y: 0, z: 0 };
      pose.torsoRot.x -= 0.09 * drive;
      pose.torsoRot.y += 0.06 * drive;
      pose.bodyPos.y += 0.012 * drive;
    } else if (input.attackName === 'GROUND_HEAVY') {
      // Rear short hook: elbow stays bent; shoulder and trunk rotate across
      // the target. Lead hand remains posted as a frame, not a second punch.
      const baseRear = { x: -1.15 - gnp * 0.8, y: 0, z: -0.16 };
      pose.rearUpperArm = sampleArm(
        baseRear,
        { x: -0.88, y: -0.62, z: -0.82 },
        { x: -1.24, y: -0.16, z: -1.08 }
      );
      pose.rearLowerArm = sampleArm(
        { x: -1.3, y: 0, z: 0 },
        { x: -1.12, y: 0, z: 0 },
        { x: -1.04, y: 0, z: 0 }
      );
      pose.leadUpperArm = { x: -1.36, y: 0.2, z: 0.18 };
      pose.leadLowerArm = { x: -1.68, y: 0, z: 0 };
      pose.pelvisRot.y -= 0.09 * drive;
      pose.torsoRot.x -= 0.055 * drive;
      pose.torsoRot.y -= 0.22 * drive;
      pose.torsoRot.z -= 0.035 * drive;
      pose.bodyPos.z += 0.035 * drive;
    }
  }

  return pose;
}

/**
 * Adds biomechanically accurate orbital movement paths around the opponent's body,
 * knee slices, step-overs, double-leg mat slams, and shrimp escapes during 0..1 frames.
 */
function applyGroundTransitionChoreography(
  pose: FighterPose3D,
  name: GroundTransitionName,
  isTop: boolean,
  arc: number,
  t: number
): void {
  switch (name) {
    case 'DOUBLE_LEG_SLAM': {
      // Top attacker drives across & dumps bottom fighter onto mat into Closed Guard
      if (isTop) {
        pose.bodyPos.y += 0.14 * arc;
        pose.bodyPos.x += 0.18 * arc;
        pose.torsoRot.x += 0.18 * arc;
      } else {
        pose.bodyPos.y += 0.24 * arc;
        pose.bodyPos.z -= 0.12 * arc;
        pose.leadUpperLeg.x -= 0.38 * arc;
        pose.rearUpperLeg.x -= 0.38 * arc;
      }
      break;
    }
    case 'GUARD_WEDGE_PASS': {
      // Closed Guard -> Half Guard: Top postures tall, frames hip, wedges knee up midline & steps laterally
      if (isTop) {
        pose.torsoRot.x -= 0.38 * arc;
        pose.pelvisY += 0.16 * arc;
        pose.bodyPos.x += 0.18 * arc;
        pose.leadUpperLeg.x -= 0.48 * arc;
        pose.leadLowerLeg.x -= 0.3 * arc;
      } else {
        pose.bodyRot.z += 0.25 * arc;
        pose.leadUpperLeg.z -= 0.32 * arc;
      }
      break;
    }
    case 'KNEE_CUT_PASS': {
      // Half Guard -> Side Control: Orbital slice laterally AROUND bottom thigh/hip before settling perpendicular
      if (isTop) {
        pose.pelvisY += 0.22 * arc;
        pose.bodyPos.y += 0.14 * arc;
        pose.bodyPos.x += 0.24 * arc;
        pose.bodyPos.z += 0.16 * arc * (1 - t);
        pose.torsoRot.x -= 0.22 * arc;
        pose.leadUpperLeg.x -= 0.56 * arc;
        pose.leadUpperLeg.z += 0.44 * arc;
        pose.rearUpperLeg.x += 0.36 * arc;
        pose.leadUpperArm.x -= 0.35 * arc;
      } else {
        pose.bodyPos.y += 0.06 * arc;
        pose.leadUpperArm.x -= 0.25 * arc;
      }
      break;
    }
    case 'STEP_OVER_MOUNT': {
      // Side Control -> Full Mount: Wide lateral step & high knee sweep OVER defender's torso!
      if (isTop) {
        pose.pelvisY += 0.28 * arc;
        pose.bodyPos.y += 0.22 * arc;
        pose.bodyPos.x += 0.22 * arc;
        pose.rearUpperLeg.x -= 0.85 * arc;
        pose.rearUpperLeg.z -= 0.65 * arc;
        pose.rearLowerLeg.x -= 0.48 * arc;
      } else {
        pose.bodyRot.z -= 0.2 * arc;
        pose.leadUpperArm.x -= 0.22 * arc;
      }
      break;
    }
    case 'UPA_BRIDGE_ESCAPE': {
      // Mount -> Half Guard: Bottom plants heels, thrusts hip bridge up & rolls attacker off shoulder
      if (!isTop) {
        pose.bodyPos.y += 0.28 * arc;
        pose.bodyRot.x += 0.24 * arc;
        pose.bodyRot.z += 0.38 * arc;
        pose.torsoRot.x -= 0.35 * arc;
        pose.leadUpperArm.x -= 0.35 * arc;
      } else {
        pose.bodyPos.y += 0.26 * arc;
        pose.bodyPos.x += 0.24 * arc;
        pose.bodyPos.z += 0.22 * arc;
        pose.torsoRot.x += 0.34 * arc;
      }
      break;
    }
    case 'SHRIMP_GUARD_RECOVERY': {
      // Side Control -> Closed Guard: Rigid forearm frames + hip escape outward + high leg loop over waist
      if (!isTop) {
        pose.bodyPos.y += 0.2 * arc;
        pose.bodyPos.x -= 0.34 * arc;
        pose.bodyRot.z += 0.45 * arc;
        pose.leadUpperLeg.x -= 0.78 * arc;
        pose.leadLowerLeg.x += 0.32 * arc;
      } else {
        pose.bodyPos.y += 0.16 * arc;
        pose.bodyPos.x += 0.16 * arc;
        pose.torsoRot.x -= 0.25 * arc;
      }
      break;
    }
    case 'KNEE_SHIELD_SHRIMP': {
      if (!isTop) {
        pose.bodyPos.y += 0.1 * arc;
        pose.bodyPos.z -= 0.26 * arc;
        pose.rearUpperLeg.x -= 0.58 * arc;
        pose.rearUpperLeg.z -= 0.4 * arc;
      } else {
        pose.bodyPos.z += 0.16 * arc;
      }
      break;
    }
    case 'TECHNICAL_STANDUP': {
      if (!isTop) {
        pose.bodyPos.y += 0.3 * arc;
        pose.bodyPos.z -= 0.28 * arc;
        pose.rearUpperArm.x += 0.7 * arc;
        pose.leadUpperLeg.x -= 0.4 * arc;
      } else {
        pose.bodyPos.y += 0.2 * arc;
        pose.bodyPos.z += 0.25 * arc;
      }
      break;
    }
    case 'SUBMISSION_ENTRY': {
      if (isTop) {
        pose.pelvisY += 0.22 * arc;
        pose.bodyPos.y += 0.16 * arc;
        pose.bodyPos.x += 0.18 * arc;
        pose.leadUpperLeg.x -= 0.7 * arc;
        pose.leadUpperLeg.z += 0.3 * arc;
      } else {
        pose.bodyPos.y += 0.1 * arc;
      }
      break;
    }
    default:
      break;
  }
}

/**
 * Evaluates exact 3D world-space contact point of the active striking limb
 * (glove or kicking shin/foot) using the identical Three.js bone chain matrix.
 */
export function computeStrikeContactWorld3D(
  attackerPos: Vec3,
  attackerYaw: number,
  input: PoseEvalInput
): Vec3 {
  const pose = evaluateFighterPose3D(input);

  setMat(_mRoot, attackerPos.x, attackerPos.y, attackerPos.z, { x: 0, y: attackerYaw, z: 0 });
  setMat(_mBody, pose.bodyPos.x, pose.bodyPos.y, pose.bodyPos.z, pose.bodyRot);
  setMat(_mPelvis, 0, pose.pelvisY, 0, pose.pelvisRot);
  _mRoot.multiply(_mBody).multiply(_mPelvis);

  if (input.attackName === 'FRONT KICK') {
    setMat(_mLimbUpper, RIG_DIMS.hipX, RIG_DIMS.hipY, 0, pose.leadUpperLeg, 'YXZ');
    setMat(_mLimbLower, 0, -RIG_DIMS.thighLen, 0, pose.leadLowerLeg);
    setMat(_mLocal, 0, RIG_DIMS.footContactY, RIG_DIMS.footContactZ, { x: 0, y: 0, z: 0 });
    _mRoot.multiply(_mLimbUpper).multiply(_mLimbLower).multiply(_mLocal);
  } else if (input.attackName === 'REAR KICK') {
    setMat(_mLimbUpper, -RIG_DIMS.hipX, RIG_DIMS.hipY, 0, pose.rearUpperLeg, 'YXZ');
    setMat(_mLimbLower, 0, -RIG_DIMS.thighLen, 0, pose.rearLowerLeg);
    setMat(_mLocal, 0, RIG_DIMS.shinContactY, RIG_DIMS.shinContactZ, { x: 0, y: 0, z: 0 });
    _mRoot.multiply(_mLimbUpper).multiply(_mLimbLower).multiply(_mLocal);
  } else if (input.attackName === 'JAB' || input.attackName === 'LEFT HOOK') {
    setMat(_mTorso, 0, RIG_DIMS.torsoOffsetY, 0, pose.torsoRot);
    setMat(_mLimbUpper, RIG_DIMS.shoulderX, RIG_DIMS.shoulderY, 0, pose.leadUpperArm, 'YXZ');
    setMat(_mLimbLower, 0, -RIG_DIMS.upperArmLen, 0, pose.leadLowerArm);
    setMat(_mLocal, 0, RIG_DIMS.forearmContactY, RIG_DIMS.forearmContactZ, { x: 0, y: 0, z: 0 });
    _mRoot.multiply(_mTorso).multiply(_mLimbUpper).multiply(_mLimbLower).multiply(_mLocal);
  } else {
    // CROSS or RIGHT HOOK
    setMat(_mTorso, 0, RIG_DIMS.torsoOffsetY, 0, pose.torsoRot);
    setMat(_mLimbUpper, -RIG_DIMS.shoulderX, RIG_DIMS.shoulderY, 0, pose.rearUpperArm, 'YXZ');
    setMat(_mLimbLower, 0, -RIG_DIMS.upperArmLen, 0, pose.rearLowerArm);
    setMat(_mLocal, 0, RIG_DIMS.forearmContactY, RIG_DIMS.forearmContactZ, { x: 0, y: 0, z: 0 });
    _mRoot.multiply(_mTorso).multiply(_mLimbUpper).multiply(_mLimbLower).multiply(_mLocal);
  }

  _pos.setFromMatrixPosition(_mRoot);
  return { x: _pos.x, y: _pos.y, z: _pos.z };
}

export interface AnimatedHurtboxes3D {
  headCenter: Vec3;
  torsoBottom: Vec3;
  torsoTop: Vec3;
}

/**
 * Computes exact 3D world-space animated head & torso hurtbox coordinates
 * from the active skeleton pose so hurtboxes lean/dip 1-to-1 with kicks, slips, and level changes.
 */
export function computeFighterHurtboxes3D(
  fighterPos: Vec3,
  fighterYaw: number,
  input: PoseEvalInput
): AnimatedHurtboxes3D {
  const pose = evaluateFighterPose3D(input);

  setMat(_mRoot, fighterPos.x, fighterPos.y, fighterPos.z, { x: 0, y: fighterYaw, z: 0 });
  setMat(_mBody, pose.bodyPos.x, pose.bodyPos.y, pose.bodyPos.z, pose.bodyRot);
  setMat(_mPelvis, 0, pose.pelvisY, 0, pose.pelvisRot);
  _mBase.multiplyMatrices(_mRoot, _mBody).multiply(_mPelvis);

  setMat(_mTorso, 0, RIG_DIMS.torsoOffsetY, 0, pose.torsoRot);
  _mTorso.premultiply(_mBase);

  setMat(_mLocal, 0, -0.12, 0, { x: 0, y: 0, z: 0 });
  _mCheck.multiplyMatrices(_mTorso, _mLocal);
  _pos.setFromMatrixPosition(_mCheck);
  const torsoBottom: Vec3 = { x: _pos.x, y: _pos.y, z: _pos.z };

  setMat(_mLocal, 0, 0.41, 0, { x: 0, y: 0, z: 0 });
  _mCheck.multiplyMatrices(_mTorso, _mLocal);
  _pos.setFromMatrixPosition(_mCheck);
  const torsoTop: Vec3 = { x: _pos.x, y: _pos.y, z: _pos.z };

  setMat(_mLocal, 0, RIG_DIMS.headOffsetY, RIG_DIMS.headOffsetZ, pose.headRot);
  _mCheck.multiplyMatrices(_mTorso, _mLocal);
  _pos.setFromMatrixPosition(_mCheck);
  const headCenter: Vec3 = { x: _pos.x, y: _pos.y, z: _pos.z };

  return { headCenter, torsoBottom, torsoTop };
}
