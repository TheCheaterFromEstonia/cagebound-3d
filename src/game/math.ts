import {
  HEAD_RADIUS,
  OCTAGON_RADIUS,
  PLAYER_ATTACKS,
  TORSO_RADIUS,
} from './constants';
import {
  computeFighterHurtboxes3D,
  computeStrikeContactWorld3D,
  PoseEvalInput,
} from './kinematics3d';
import { AttackName, Vec3 } from './types';

export function clamp(val: number, min: number, max: number): number {
  return Math.max(min, Math.min(max, val));
}

export function lerp(a: number, b: number, t: number): number {
  return a + (b - a) * t;
}

export function lerpVec3(a: Vec3, b: Vec3, t: number): Vec3 {
  return { x: lerp(a.x, b.x, t), y: lerp(a.y, b.y, t), z: lerp(a.z, b.z, t) };
}

export function moveToward(current: number, target: number, maxDelta: number): number {
  if (Math.abs(target - current) <= maxDelta) return target;
  return current + Math.sign(target - current) * maxDelta;
}

export function randRange(min: number, max: number): number {
  return min + Math.random() * (max - min);
}

export function randInt(min: number, maxInclusive: number): number {
  return Math.floor(min + Math.random() * (maxInclusive - min + 1));
}

export function distXZ(a: Vec3, b: Vec3): number {
  return Math.hypot(b.x - a.x, b.z - a.z);
}

export function normalizeXZ(x: number, z: number): { x: number; z: number } {
  const len = Math.hypot(x, z);
  if (len < 1e-6) return { x: 0, z: 0 };
  return { x: x / len, z: z / len };
}

export function clampToOctagon(pos: Vec3, margin = 0.42): void {
  const maxR = OCTAGON_RADIUS - margin;
  const r = Math.hypot(pos.x, pos.z);
  if (r > maxR && r > 1e-6) {
    const scale = maxR / r;
    pos.x *= scale;
    pos.z *= scale;
  }
}

export function hexToRgb(hex: string): [number, number, number] {
  const clean = hex.replace('#', '');
  const num = parseInt(clean, 16);
  return [(num >> 16) & 255, (num >> 8) & 255, num & 255];
}

export function lerpColor(hexA: string, hexB: string, t: number): string {
  const clamped = clamp(t, 0, 1);
  if (clamped <= 0) return hexA;
  if (clamped >= 1) return hexB;
  const [r1, g1, b1] = hexToRgb(hexA);
  const [r2, g2, b2] = hexToRgb(hexB);
  const r = Math.round(lerp(r1, r2, clamped));
  const g = Math.round(lerp(g1, g2, clamped));
  const b = Math.round(lerp(b1, b2, clamped));
  return `rgb(${r}, ${g}, ${b})`;
}

export function easeInOut(val: number): number {
  const t = clamp(val, 0, 1);
  return t * t * (3 - 2 * t);
}

export function windupEase(remaining: number, duration: number): number {
  if (remaining <= 0 || duration <= 0) return 0;
  return easeInOut(1 - remaining / duration);
}

export function attackMotion(remaining: number, duration: number): number {
  if (remaining <= 0 || duration <= 0) return 0;
  const progress = clamp(1 - remaining / duration, 0, 1);
  return 0.5 - Math.cos(progress * Math.PI * 2) * 0.5;
}

export function crossMotion(remaining: number, duration: number): number {
  if (remaining <= 0 || duration <= 0) return 0;
  const progress = clamp(1 - remaining / duration, 0, 1);
  if (progress < 0.42) return easeInOut(progress / 0.42);
  return 1 - easeInOut((progress - 0.42) / 0.58);
}

export function kickMotion(
  windupRemaining: number,
  windupDuration: number,
  strikeRemaining: number,
  strikeDuration: number
): number {
  if (windupRemaining > 0 && windupDuration > 0) {
    return 0.36 * windupEase(windupRemaining, windupDuration);
  }
  if (strikeRemaining <= 0 || strikeDuration <= 0) return 0;
  const progress = clamp(1 - strikeRemaining / strikeDuration, 0, 1);
  if (progress < 0.28) return lerp(0.36, 1.0, easeInOut(progress / 0.28));
  return lerp(1.0, 0.0, easeInOut((progress - 0.28) / 0.72));
}

export function localToWorld3D(origin: Vec3, yaw: number, local: Vec3): Vec3 {
  const s = Math.sin(yaw);
  const c = Math.cos(yaw);
  // Forward in fighter local space is +Z
  return {
    x: origin.x + local.x * c + local.z * s,
    y: origin.y + local.y,
    z: origin.z - local.x * s + local.z * c,
  };
}

function distPointToSegment3D(p: Vec3, a: Vec3, b: Vec3): number {
  const abx = b.x - a.x;
  const aby = b.y - a.y;
  const abz = b.z - a.z;
  const lenSq = abx * abx + aby * aby + abz * abz;
  if (lenSq <= 1e-8) return Math.hypot(p.x - a.x, p.y - a.y, p.z - a.z);
  const t = clamp(
    ((p.x - a.x) * abx + (p.y - a.y) * aby + (p.z - a.z) * abz) / lenSq,
    0,
    1
  );
  const cx = a.x + abx * t;
  const cy = a.y + aby * t;
  const cz = a.z + abz * t;
  return Math.hypot(p.x - cx, p.y - cy, p.z - cz);
}

export function getStrikeWorldContact3D(
  attackerPos: Vec3,
  attackerYaw: number,
  attackName: AttackName,
  extension: number,
  windupProgress = 0,
  leanPitch = 0
): Vec3 {
  const isKick = attackName === 'FRONT KICK' || attackName === 'REAR KICK';
  return computeStrikeContactWorld3D(attackerPos, attackerYaw, {
    velocityX: 0,
    velocityZ: 0,
    motionPhase: 0,
    isGuarding: false,
    guardBroken: false,
    rockedTimer: 0,
    windupProgress,
    attackExtension: isKick ? 0 : extension,
    isKicking: isKick,
    kickExtension: isKick ? extension : 0,
    attackName,
    leanPitch,
    takedownLunge: 0,
    takedownRole: 'NONE',
    takedownProgress: 0,
    groundPosition: 'STANDING',
    isGroundTop: false,
    submissionProgress: 0,
    timeSec: 0,
  });
}

export function checkStrikeHitsTarget3D(
  attackerPos: Vec3,
  attackerYaw: number,
  attackName: AttackName,
  extension: number,
  targetPos: Vec3,
  windupProgress = 0,
  leanPitch = 0,
  targetYaw = 0,
  targetPose?: Partial<PoseEvalInput>
): { hit: boolean; headHit: boolean; contactPoint: Vec3 } {
  const spec = PLAYER_ATTACKS[attackName] ?? PLAYER_ATTACKS.JAB;
  const contact = getStrikeWorldContact3D(
    attackerPos,
    attackerYaw,
    attackName,
    extension,
    windupProgress,
    leanPitch
  );

  // Facing alignment gate (circling off-line dodges straight strikes)
  const dx = targetPos.x - attackerPos.x;
  const dz = targetPos.z - attackerPos.z;
  const dist = Math.hypot(dx, dz);
  if (dist > spec.maxReach + 0.28) {
    return { hit: false, headHit: false, contactPoint: contact };
  }
  if (dist > 0.05) {
    const fwdX = Math.sin(attackerYaw);
    const fwdZ = Math.cos(attackerYaw);
    const dot = (dx / dist) * fwdX + (dz / dist) * fwdZ;
    if (dot < 0.45) {
      return { hit: false, headHit: false, contactPoint: contact };
    }
  }

  const targetInput: PoseEvalInput = {
    velocityX: 0,
    velocityZ: 0,
    motionPhase: 0,
    isGuarding: false,
    guardBroken: false,
    rockedTimer: 0,
    windupProgress: 0,
    attackExtension: 0,
    isKicking: false,
    kickExtension: 0,
    attackName: 'JAB',
    leanPitch: 0,
    takedownLunge: 0,
    takedownRole: 'NONE',
    takedownProgress: 0,
    groundPosition: 'STANDING',
    isGroundTop: false,
    submissionProgress: 0,
    timeSec: 0,
    ...targetPose,
  };

  const hb = computeFighterHurtboxes3D(targetPos, targetYaw, targetInput);
  const headDist = Math.hypot(
    contact.x - hb.headCenter.x,
    contact.y - hb.headCenter.y,
    contact.z - hb.headCenter.z
  );
  if (headDist <= HEAD_RADIUS + spec.hitRadius) {
    return { hit: true, headHit: true, contactPoint: contact };
  }

  // Animated 3D tilted torso capsule following leans, kicks, and takedown level changes
  const torsoDist = distPointToSegment3D(contact, hb.torsoBottom, hb.torsoTop);
  if (torsoDist <= TORSO_RADIUS + spec.hitRadius) {
    return { hit: true, headHit: false, contactPoint: contact };
  }

  return { hit: false, headHit: false, contactPoint: contact };
}

/**
 * Sweeps strike contact detection across active frames between prevExtension and
 * currExtension so fast jabs, crosses, and roundhouse kicks cannot tunnel past
 * a hurtbox between simulation steps.
 */
export function checkSweptStrikeHitsTarget3D(
  attackerPos: Vec3,
  attackerYaw: number,
  attackName: AttackName,
  prevExtension: number,
  currExtension: number,
  targetPos: Vec3,
  targetYaw = 0,
  targetPose?: Partial<PoseEvalInput>,
  samples = 4
): { hit: boolean; headHit: boolean; contactPoint: Vec3 } {
  const startExt = Math.max(0.32, Math.min(prevExtension, currExtension));
  const endExt = Math.max(prevExtension, currExtension);
  const count = Math.max(1, samples);
  let lastResult = { hit: false, headHit: false, contactPoint: { x: 0, y: 0, z: 0 } };

  for (let i = 0; i < count; i++) {
    const t = count === 1 ? 1 : i / (count - 1);
    const ext = lerp(startExt, endExt, t);
    const lean = ext > 0 ? 0.14 * ext : 0;
    const res = checkStrikeHitsTarget3D(
      attackerPos,
      attackerYaw,
      attackName,
      ext,
      targetPos,
      0,
      lean,
      targetYaw,
      targetPose
    );
    lastResult = res;
    if (res.hit) return res;
  }

  return lastResult;
}

