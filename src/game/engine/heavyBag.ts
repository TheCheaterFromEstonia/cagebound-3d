import {
  applyStrikeToHeavyBag,
  BAG_CONSTANTS,
  getHeavyBagCapsuleWorld,
  stepHeavyBagPhysics,
} from '../bagPhysics3d';
import { MAX_HEALTH, MAX_PLAYER_MOVE_SPEED, PALETTE, PLAYER_ATTACKS } from '../constants';
import {
  clampToOctagon,
  getStrikeWorldContact3D,
  moveToward,
  normalizeXZ,
  randRange,
} from '../math';
import type { AttackName, HeavyBagState, StrikeTrail3D, Vec3 } from '../types';

export interface HeavyBagSessionHost {
  boutElapsedTotal: number;
  boutTime: number;
  playerHp: number;
  playerPos: Vec3;
  playerVel: Vec3;
  playerYaw: number;
  playerStamina: number;
  playerStaminaDelay: number;
  playerGuarding: boolean;
  playerGuardBroken: boolean;
  playerGuardBreakTimer: number;
  playerCooldown: number;
  playerRecovery: number;
  playerWindup: number;
  playerStrikeTimer: number;
  playerPendingAttack: AttackName;
  playerPendingHeavy: boolean;
  playerPendingIsKick: boolean;
  playerAttackHitChecked: boolean;
  playerHitstun: number;
  playerRockedTimer: number;
  playerHitFlash: number;
  playerMotionPhase: number;
  cameraAzimuth: number;
  bagState: HeavyBagState;
  keysDown: Set<string>;
  headless: boolean;
  strikeTrails: StrikeTrail3D[];
  fightMessage: string;
  bufferedTimer: number;
  bufferedAction: { type: 'STRIKE'; attack: AttackName } | { type: 'TAKEDOWN' } | null;
  tryExecutePlayerAttack(attackName: AttackName): boolean;
  isPlayerHoldingBlock(): boolean;
  updateFighterStaminaAndPosture(isPlayer: boolean, dt: number): void;
  updateParticles(dt: number): void;
  getPlayerStrikeExtension(): number;
  triggerHitstop(duration: number): void;
  triggerScreenShake(strength: number): void;
  playSfx(type: 'impact' | 'heavyImpact', pitch: number): void;
  spawnParticles(origin: Vec3, dir: { x: number; z: number }, color: string, amount: number, speedScale: number): void;
  showCallout(text: string, color: string): void;
}

export function stepHeavyBagSession(host: HeavyBagSessionHost, dt: number): void {
  host.boutElapsedTotal += dt;
  host.boutTime = host.boutElapsedTotal;
  host.playerHp = MAX_HEALTH;

  if (host.bufferedTimer > 0) {
    host.bufferedTimer = Math.max(0, host.bufferedTimer - dt);
    if (host.bufferedAction && host.bufferedAction.type === 'STRIKE') {
      if (host.tryExecutePlayerAttack(host.bufferedAction.attack)) {
        host.bufferedAction = null;
      }
    }
    if (host.bufferedTimer <= 0) host.bufferedAction = null;
  }

  const playerWasWindingUp = host.playerWindup > 0;
  host.playerCooldown = Math.max(0, host.playerCooldown - dt);
  host.playerRecovery = Math.max(0, host.playerRecovery - dt);
  host.playerWindup = Math.max(0, host.playerWindup - dt);
  host.playerStrikeTimer = Math.max(0, host.playerStrikeTimer - dt);
  host.playerHitstun = Math.max(0, host.playerHitstun - dt);
  host.playerRockedTimer = Math.max(0, host.playerRockedTimer - dt);
  host.playerHitFlash = Math.max(0, host.playerHitFlash - dt);
  host.playerStaminaDelay = Math.max(0, host.playerStaminaDelay - dt);
  host.playerGuardBreakTimer = Math.max(0, host.playerGuardBreakTimer - dt);

  host.updateParticles(dt);
  stepHeavyBagPhysics(host.bagState, dt);

  const wantsGuard = host.isPlayerHoldingBlock();
  // Allow holding Shift during kick recovery to transition straight into guard
  if (
    wantsGuard &&
    host.playerPendingIsKick &&
    host.playerStrikeTimer <= 0 &&
    host.playerRecovery > 0 &&
    !host.playerGuardBroken &&
    host.playerGuardBreakTimer <= 0
  ) {
    host.playerRecovery = 0;
  }

  host.playerGuarding =
    wantsGuard &&
    host.playerStamina > 0 &&
    !host.playerGuardBroken &&
    host.playerRecovery <= 0 &&
    host.playerGuardBreakTimer <= 0;

  let inputFwd = 0;
  let inputRight = 0;
  if (host.keysDown.has('KeyW')) inputFwd += 1;
  if (host.keysDown.has('KeyS')) inputFwd -= 1;
  if (host.keysDown.has('KeyD')) inputRight += 1;
  if (host.keysDown.has('KeyA')) inputRight -= 1;

  let pMoveX = 0;
  let pMoveZ = 0;
  if (inputFwd !== 0 || inputRight !== 0) {
    const camForwardX = -Math.sin(host.cameraAzimuth);
    const camForwardZ = -Math.cos(host.cameraAzimuth);
    const camRightX = Math.cos(host.cameraAzimuth);
    const camRightZ = -Math.sin(host.cameraAzimuth);
    const rawX = camForwardX * inputFwd + camRightX * inputRight;
    const rawZ = camForwardZ * inputFwd + camRightZ * inputRight;
    const n = normalizeXZ(rawX, rawZ);
    pMoveX = n.x;
    pMoveZ = n.z;
  }

  host.updateFighterStaminaAndPosture(true, dt);
  const pMoveScale = host.playerRecovery > 0 ? 0.55 : host.playerGuarding ? 0.65 : 1.0;
  const pTargetVx = pMoveX * MAX_PLAYER_MOVE_SPEED * pMoveScale;
  const pTargetVz = pMoveZ * MAX_PLAYER_MOVE_SPEED * pMoveScale;
  const pAccel = Math.hypot(pTargetVx, pTargetVz) > 0.01 ? 11.5 : 10.5;
  host.playerVel.x = moveToward(host.playerVel.x, pTargetVx, pAccel * dt);
  host.playerVel.z = moveToward(host.playerVel.z, pTargetVz, pAccel * dt);
  host.playerPos.x += host.playerVel.x * dt;
  host.playerPos.z += host.playerVel.z * dt;
  clampToOctagon(host.playerPos);

  const bagCap = getHeavyBagCapsuleWorld(host.bagState);
  const dxBag = host.playerPos.x - bagCap.center.x;
  const dzBag = host.playerPos.z - bagCap.center.z;
  const distBag = Math.hypot(dxBag, dzBag);
  if (distBag < BAG_CONSTANTS.minPlayerSpacing) {
    const nx = distBag > 0.001 ? dxBag / distBag : -1;
    const nz = distBag > 0.001 ? dzBag / distBag : 0;
    host.playerPos.x = bagCap.center.x + nx * BAG_CONSTANTS.minPlayerSpacing;
    host.playerPos.z = bagCap.center.z + nz * BAG_CONSTANTS.minPlayerSpacing;
    clampToOctagon(host.playerPos);
  }

  host.playerMotionPhase += dt * (2.5 + Math.hypot(host.playerVel.x, host.playerVel.z) * 1.4);

  const toAnchorX = host.bagState.anchorX - host.playerPos.x;
  const toAnchorZ = host.bagState.anchorZ - host.playerPos.z;
  if (Math.hypot(toAnchorX, toAnchorZ) > 0.02) {
    host.playerYaw = Math.atan2(toAnchorX, toAnchorZ);
    const targetAz = Math.atan2(-toAnchorZ, toAnchorX);
    let diff = targetAz - host.cameraAzimuth;
    while (diff > Math.PI) diff -= Math.PI * 2;
    while (diff < -Math.PI) diff += Math.PI * 2;
    host.cameraAzimuth += diff * (1 - Math.exp(-4.2 * dt));
  }

  if (playerWasWindingUp && host.playerWindup <= 0) {
    const spec = PLAYER_ATTACKS[host.playerPendingAttack];
    host.playerStrikeTimer = spec.strikeDuration;
    host.playerStaminaDelay = 0.65;
    host.playerAttackHitChecked = false;
  }

  const pExt = host.getPlayerStrikeExtension();
  const pLean = pExt > 0 ? 0.14 * pExt : 0;
  if (host.playerStrikeTimer > 0 && pExt > 0.22 && !host.headless) {
    const contact = getStrikeWorldContact3D(
      host.playerPos,
      host.playerYaw,
      host.playerPendingAttack,
      pExt,
      0,
      pLean
    );
    host.strikeTrails.push({
      x: contact.x,
      y: contact.y,
      z: contact.z,
      alpha: 0.42,
      color: host.playerPendingHeavy ? '#f5f4f5' : '#cbd5e1',
      radius: host.playerPendingHeavy ? 0.08 : 0.055,
    });
  }

  if (host.playerStrikeTimer > 0 && !host.playerAttackHitChecked && pExt >= 0.34) {
    const contact = getStrikeWorldContact3D(
      host.playerPos,
      host.playerYaw,
      host.playerPendingAttack,
      pExt,
      0,
      pLean
    );
    const res = applyStrikeToHeavyBag(
      host.bagState,
      contact,
      host.playerPos,
      host.playerYaw,
      host.playerPendingAttack,
      host.playerPendingHeavy,
      host.playerPendingIsKick
    );
    if (res.hit) {
      host.playerAttackHitChecked = true;
      host.triggerHitstop(host.playerPendingHeavy ? 0.045 : 0.024);
      host.triggerScreenShake(host.playerPendingHeavy ? 0.095 : 0.045);
      host.playSfx(
        host.playerPendingHeavy || host.playerPendingIsKick ? 'heavyImpact' : 'impact',
        randRange(0.9, 1.06)
      );
      const pushDir = normalizeXZ(
        bagCap.center.x - host.playerPos.x,
        bagCap.center.z - host.playerPos.z
      );
      host.spawnParticles(
        res.closestPoint,
        pushDir,
        host.playerPendingHeavy ? '#ffd166' : '#f5f4f5',
        host.playerPendingHeavy ? 10 : 6,
        host.playerPendingHeavy ? 1.15 : 0.85
      );
      host.fightMessage = `${host.playerPendingAttack} · ${res.forceNewtons} N  /  COMBO x${host.bagState.comboHits}`;
      host.showCallout(
        `${res.forceNewtons} N`,
        host.playerPendingHeavy ? PALETTE.gold : '#f5f4f5'
      );
    }
  }
}
