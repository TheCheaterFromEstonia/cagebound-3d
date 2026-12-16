import type { FighterRenderState3D, SimulationRenderState3D } from './renderTypes';

const lerp = (from: number, to: number, alpha: number): number =>
  from + (to - from) * alpha;

const lerpAngle = (from: number, to: number, alpha: number): number => {
  const fullTurn = Math.PI * 2;
  const delta = ((to - from + Math.PI) % fullTurn + fullTurn) % fullTurn - Math.PI;
  return from + delta * alpha;
};

const lerpVec3 = (
  from: FighterRenderState3D['position'],
  to: FighterRenderState3D['position'],
  alpha: number
): FighterRenderState3D['position'] => ({
  x: lerp(from.x, to.x, alpha),
  y: lerp(from.y, to.y, alpha),
  z: lerp(from.z, to.z, alpha),
});

const interpolateFighter = (
  previous: FighterRenderState3D,
  current: FighterRenderState3D,
  alpha: number
): FighterRenderState3D => ({
  ...current,
  position: lerpVec3(previous.position, current.position, alpha),
  velocity: lerpVec3(previous.velocity, current.velocity, alpha),
  yaw: lerpAngle(previous.yaw, current.yaw, alpha),
  windupProgress: lerp(previous.windupProgress, current.windupProgress, alpha),
  attackExtension: lerp(previous.attackExtension, current.attackExtension, alpha),
  groundStrikeProgress: lerp(previous.groundStrikeProgress, current.groundStrikeProgress, alpha),
  incomingGroundStrikeProgress: lerp(previous.incomingGroundStrikeProgress, current.incomingGroundStrikeProgress, alpha),
  kickExtension: lerp(previous.kickExtension, current.kickExtension, alpha),
  motionPhase: lerpAngle(previous.motionPhase, current.motionPhase, alpha),
  faceSwelling: lerp(previous.faceSwelling, current.faceSwelling, alpha),
  rockedTimer: lerp(previous.rockedTimer, current.rockedTimer, alpha),
  leanPitch: lerp(previous.leanPitch, current.leanPitch, alpha),
  leanRoll: lerp(previous.leanRoll, current.leanRoll, alpha),
  takedownLunge: lerp(previous.takedownLunge, current.takedownLunge, alpha),
  takedownProgress: lerp(previous.takedownProgress, current.takedownProgress, alpha),
});

export function interpolateRenderState3D(
  previous: SimulationRenderState3D,
  current: SimulationRenderState3D,
  alpha: number
): SimulationRenderState3D {
  const t = Math.max(0, Math.min(1, alpha));

  // Never blend across major presentation transitions or into/out of ragdoll.
  // Discrete state, appearance, FX arrays and hit events always come from current.
  if (
    previous.screen !== current.screen ||
    previous.koPhase !== current.koPhase ||
    previous.groundPosition !== current.groundPosition ||
    previous.groundTransitionName !== current.groundTransitionName ||
    previous.ragdoll !== null ||
    current.ragdoll !== null
  ) {
    return current;
  }

  const bagState = { ...current.bagState };
  if (previous.heavyBagMode && current.heavyBagMode) {
    bagState.angleX = lerp(previous.bagState.angleX, current.bagState.angleX, t);
    bagState.angleZ = lerp(previous.bagState.angleZ, current.bagState.angleZ, t);
    bagState.velX = lerp(previous.bagState.velX, current.bagState.velX, t);
    bagState.velZ = lerp(previous.bagState.velZ, current.bagState.velZ, t);
    bagState.spinAngle = lerpAngle(previous.bagState.spinAngle, current.bagState.spinAngle, t);
    bagState.spinVel = lerp(previous.bagState.spinVel, current.bagState.spinVel, t);
    bagState.dentAmount = lerp(previous.bagState.dentAmount, current.bagState.dentAmount, t);
    bagState.bagHitFlash = lerp(previous.bagState.bagHitFlash, current.bagState.bagHitFlash, t);
  }

  return {
    ...current,
    bagState,
    player: interpolateFighter(previous.player, current.player, t),
    opponent: interpolateFighter(previous.opponent, current.opponent, t),
    cameraAzimuth: lerpAngle(previous.cameraAzimuth, current.cameraAzimuth, t),
  };
}
