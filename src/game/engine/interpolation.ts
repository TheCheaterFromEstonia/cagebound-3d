import type { FighterRenderState3D, SimulationRenderState3D } from './renderTypes';

const lerp = (from: number, to: number, alpha: number): number =>
  from + (to - from) * alpha;

const lerpAngle = (from: number, to: number, alpha: number): number => {
  const fullTurn = Math.PI * 2;
  const delta = ((to - from + Math.PI) % fullTurn + fullTurn) % fullTurn - Math.PI;
  return from + delta * alpha;
};

const writeLerpVec3 = (
  out: FighterRenderState3D['position'],
  from: FighterRenderState3D['position'],
  to: FighterRenderState3D['position'],
  alpha: number
): FighterRenderState3D['position'] => {
  out.x = lerp(from.x, to.x, alpha);
  out.y = lerp(from.y, to.y, alpha);
  out.z = lerp(from.z, to.z, alpha);
  return out;
};

let scratchPlayerPos: FighterRenderState3D['position'] = { x: 0, y: 0, z: 0 };
let scratchPlayerVel: FighterRenderState3D['velocity'] = { x: 0, y: 0, z: 0 };
let scratchOpponentPos: FighterRenderState3D['position'] = { x: 0, y: 0, z: 0 };
let scratchOpponentVel: FighterRenderState3D['velocity'] = { x: 0, y: 0, z: 0 };
let scratchPlayer: FighterRenderState3D | null = null;
let scratchOpponent: FighterRenderState3D | null = null;
let scratchBagState: SimulationRenderState3D['bagState'] | null = null;
let scratchRenderState: SimulationRenderState3D | null = null;

const interpolateFighterInto = (
  existing: FighterRenderState3D | null,
  posOut: FighterRenderState3D['position'],
  velOut: FighterRenderState3D['velocity'],
  previous: FighterRenderState3D,
  current: FighterRenderState3D,
  alpha: number
): FighterRenderState3D => {
  const target: FighterRenderState3D = existing ? Object.assign(existing, current) : { ...current };
  target.position = writeLerpVec3(posOut, previous.position, current.position, alpha);
  target.velocity = writeLerpVec3(velOut, previous.velocity, current.velocity, alpha);
  target.yaw = lerpAngle(previous.yaw, current.yaw, alpha);
  target.windupProgress = lerp(previous.windupProgress, current.windupProgress, alpha);
  target.attackExtension = lerp(previous.attackExtension, current.attackExtension, alpha);
  target.kickExtension = lerp(previous.kickExtension, current.kickExtension, alpha);
  target.motionPhase = lerpAngle(previous.motionPhase, current.motionPhase, alpha);
  target.faceSwelling = lerp(previous.faceSwelling, current.faceSwelling, alpha);
  target.rockedTimer = lerp(previous.rockedTimer, current.rockedTimer, alpha);
  target.leanPitch = lerp(previous.leanPitch, current.leanPitch, alpha);
  target.leanRoll = lerp(previous.leanRoll, current.leanRoll, alpha);
  target.takedownLunge = lerp(previous.takedownLunge, current.takedownLunge, alpha);
  target.takedownProgress = lerp(previous.takedownProgress, current.takedownProgress, alpha);
  return target;
};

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

  const bagState = scratchBagState
    ? Object.assign(scratchBagState, current.bagState)
    : (scratchBagState = { ...current.bagState });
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

  scratchPlayer = interpolateFighterInto(
    scratchPlayer,
    scratchPlayerPos,
    scratchPlayerVel,
    previous.player,
    current.player,
    t
  );
  scratchOpponent = interpolateFighterInto(
    scratchOpponent,
    scratchOpponentPos,
    scratchOpponentVel,
    previous.opponent,
    current.opponent,
    t
  );

  const result = scratchRenderState
    ? Object.assign(scratchRenderState, current)
    : (scratchRenderState = { ...current });
  result.bagState = bagState;
  result.player = scratchPlayer;
  result.opponent = scratchOpponent;
  result.cameraAzimuth = lerpAngle(previous.cameraAzimuth, current.cameraAzimuth, t);
  return result;
}
