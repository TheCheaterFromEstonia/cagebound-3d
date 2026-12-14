import { PLAYER_ATTACKS } from './constants';
import { clamp, lerp } from './math';
import { AttackName, HeavyBagState, Vec3 } from './types';

export const BAG_CONSTANTS = {
  anchorX: 0,
  anchorY: 2.68,
  anchorZ: 0,
  chainLength: 0.78,
  bagTopOffset: 0.78,
  bagLength: 1.15,
  bagRadius: 0.21,
  bagCenterOffset: 1.355,
  minPlayerSpacing: 0.72,
  maxSwingRad: 0.92,
};

export function createDefaultHeavyBagState(): HeavyBagState {
  return {
    anchorX: BAG_CONSTANTS.anchorX,
    anchorZ: BAG_CONSTANTS.anchorZ,
    angleX: 0,
    angleZ: 0,
    velX: 0,
    velZ: 0,
    spinAngle: 0,
    spinVel: 0,
    dentAmount: 0,
    dentHeight: 0.5,
    dentDirX: 0,
    dentDirZ: 1,
    lastImpactForce: 0,
    peakImpactForce: 0,
    comboHits: 0,
    comboTimer: 0,
    totalHits: 0,
    bagHitFlash: 0,
  };
}

/**
 * Matches Three.js pivot rotation.set(-bag.angleZ, 0, bag.angleX, 'XYZ')
 * applied to downward unit vector (0, -1, 0).
 */
export function getHeavyBagDownAxis(bag: HeavyBagState): Vec3 {
  const sinX = Math.sin(bag.angleX);
  const cosX = Math.cos(bag.angleX);
  const sinZ = Math.sin(bag.angleZ);
  const cosZ = Math.cos(bag.angleZ);
  return {
    x: sinX,
    y: -cosX * cosZ,
    z: cosX * sinZ,
  };
}

export function getHeavyBagCapsuleWorld(bag: HeavyBagState): {
  top: Vec3;
  bottom: Vec3;
  center: Vec3;
} {
  const axis = getHeavyBagDownAxis(bag);
  const topDist = BAG_CONSTANTS.bagTopOffset;
  const botDist = BAG_CONSTANTS.bagTopOffset + BAG_CONSTANTS.bagLength;
  const cenDist = BAG_CONSTANTS.bagCenterOffset;

  return {
    top: {
      x: bag.anchorX + axis.x * topDist,
      y: BAG_CONSTANTS.anchorY + axis.y * topDist,
      z: bag.anchorZ + axis.z * topDist,
    },
    bottom: {
      x: bag.anchorX + axis.x * botDist,
      y: BAG_CONSTANTS.anchorY + axis.y * botDist,
      z: bag.anchorZ + axis.z * botDist,
    },
    center: {
      x: bag.anchorX + axis.x * cenDist,
      y: BAG_CONSTANTS.anchorY + axis.y * cenDist,
      z: bag.anchorZ + axis.z * cenDist,
    },
  };
}

export function stepHeavyBagPhysics(bag: HeavyBagState, dt: number): void {
  // Second-order damped spherical pendulum
  const stiffness = 7.8;
  const damping = 1.92;

  const accX = -stiffness * bag.angleX - damping * bag.velX;
  const accZ = -stiffness * bag.angleZ - damping * bag.velZ;

  bag.velX += accX * dt;
  bag.velZ += accZ * dt;
  bag.angleX += bag.velX * dt;
  bag.angleZ += bag.velZ * dt;

  // Clamp maximum chain swing angle and damp outward velocity if hit
  const totalTilt = Math.hypot(bag.angleX, bag.angleZ);
  if (totalTilt > BAG_CONSTANTS.maxSwingRad && totalTilt > 1e-6) {
    const s = BAG_CONSTANTS.maxSwingRad / totalTilt;
    bag.angleX *= s;
    bag.angleZ *= s;
    bag.velX *= 0.65;
    bag.velZ *= 0.65;
  }

  // Rotational spin around swivel chain
  bag.spinVel *= Math.exp(-3.4 * dt);
  bag.spinAngle += bag.spinVel * dt;

  // Surface leather dent / squash recovery & hit flash
  bag.dentAmount *= Math.exp(-6.2 * dt);
  bag.bagHitFlash = Math.max(0, bag.bagHitFlash - dt);

  if (bag.comboTimer > 0) {
    bag.comboTimer = Math.max(0, bag.comboTimer - dt);
    if (bag.comboTimer <= 0) {
      bag.comboHits = 0;
    }
  }
}

function closestPointOnSegment3D(p: Vec3, a: Vec3, b: Vec3): { point: Vec3; t: number } {
  const abx = b.x - a.x;
  const aby = b.y - a.y;
  const abz = b.z - a.z;
  const lenSq = abx * abx + aby * aby + abz * abz;
  if (lenSq < 1e-6) return { point: { ...a }, t: 0.5 };
  const apx = p.x - a.x;
  const apy = p.y - a.y;
  const apz = p.z - a.z;
  const t = clamp((apx * abx + apy * aby + apz * abz) / lenSq, 0, 1);
  return {
    t,
    point: {
      x: a.x + abx * t,
      y: a.y + aby * t,
      z: a.z + abz * t,
    },
  };
}

export function applyStrikeToHeavyBag(
  bag: HeavyBagState,
  contactPoint: Vec3,
  attackerPos: Vec3,
  attackerYaw: number,
  attackName: AttackName,
  isHeavy: boolean,
  isKick: boolean
): { hit: boolean; forceNewtons: number; closestPoint: Vec3 } {
  const spec = PLAYER_ATTACKS[attackName] ?? PLAYER_ATTACKS.JAB;
  const capsule = getHeavyBagCapsuleWorld(bag);
  const { point: closest, t: heightRatio } = closestPointOnSegment3D(
    contactPoint,
    capsule.top,
    capsule.bottom
  );

  // Also enforce facing alignment toward bag center so backwards strikes miss
  const toBagX = capsule.center.x - attackerPos.x;
  const toBagZ = capsule.center.z - attackerPos.z;
  const distToBag = Math.hypot(toBagX, toBagZ);
  if (distToBag > 0.05) {
    const fwdX = Math.sin(attackerYaw);
    const fwdZ = Math.cos(attackerYaw);
    const dot = (toBagX / distToBag) * fwdX + (toBagZ / distToBag) * fwdZ;
    if (dot < 0.35) {
      return { hit: false, forceNewtons: 0, closestPoint: closest };
    }
  }

  const distToBagSurface = Math.hypot(
    contactPoint.x - closest.x,
    contactPoint.y - closest.y,
    contactPoint.z - closest.z
  );

  if (distToBagSurface > BAG_CONSTANTS.bagRadius + spec.hitRadius + 0.06) {
    return { hit: false, forceNewtons: 0, closestPoint: closest };
  }

  // Push vector in XZ from striker to impact center
  let dirX = capsule.center.x - attackerPos.x;
  let dirZ = capsule.center.z - attackerPos.z;
  const dirLen = Math.hypot(dirX, dirZ);
  if (dirLen > 1e-4) {
    dirX /= dirLen;
    dirZ /= dirLen;
  } else {
    dirX = Math.sin(attackerYaw);
    dirZ = Math.cos(attackerYaw);
  }

  // Torque lever scales higher when hitting the lower half of the bag (kicks/body)
  const leverFactor = lerp(0.76, 1.32, heightRatio);
  const strikeEnergy =
    spec.baseDamage * (isKick ? 0.34 : isHeavy ? 0.3 : 0.24) * leverFactor;

  bag.velX += dirX * strikeEnergy * 1.15;
  bag.velZ += dirZ * strikeEnergy * 1.15;

  // Rotational spin torque for hooks & roundhouse kicks
  if (attackName === 'LEFT HOOK') {
    bag.spinVel += 4.6;
  } else if (attackName === 'RIGHT HOOK') {
    bag.spinVel -= 4.6;
  } else if (attackName === 'REAR KICK') {
    bag.spinVel -= 5.8;
  } else {
    bag.spinVel += (Math.random() - 0.5) * 1.4;
  }

  // Calibrated strike force in Newtons (400 N jab -> 1350+ N heavy rear kick)
  const rawForce =
    spec.baseDamage * 145 +
    (isHeavy ? 190 : 0) +
    (isKick ? 240 : 0) +
    Math.min(180, bag.comboHits * 22);
  const forceNewtons = Math.round(rawForce);

  bag.dentAmount = clamp((isHeavy ? 0.88 : 0.55) + (isKick ? 0.2 : 0), 0, 1.15);
  bag.dentHeight = clamp(1 - heightRatio, 0.08, 0.92);
  bag.dentDirX = -dirX;
  bag.dentDirZ = -dirZ;
  bag.lastImpactForce = forceNewtons;
  bag.peakImpactForce = Math.max(bag.peakImpactForce, forceNewtons);
  bag.comboHits += 1;
  bag.comboTimer = 1.65;
  bag.totalHits += 1;
  bag.bagHitFlash = 0.14;

  return { hit: true, forceNewtons, closestPoint: closest };
}
