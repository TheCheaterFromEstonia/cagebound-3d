import { OPPONENT_ATTACKS, PALETTE, PLAYER_ATTACKS } from '../constants';
import { normalizeXZ, randRange } from '../math';
import type { AttackName, CareerProfile, Vec3 } from '../types';
import { calculateStrikeDamage } from './combat';

export interface StrikeResolutionHost {
  aiVsAiMode: boolean;
  career: CareerProfile;
  opponentDamageBonus: number;

  playerPos: Vec3;
  playerVel: Vec3;
  playerHp: number;
  playerStamina: number;
  playerStaminaDelay: number;
  playerGuardPosture: number;
  playerGuarding: boolean;
  playerGuardBroken: boolean;
  playerWindup: number;
  playerStrikeTimer: number;
  playerPendingAttack: AttackName;
  playerPendingDamage: number;
  playerPendingHeavy: boolean;
  playerPendingIsKick: boolean;
  playerPendingCanRock: boolean;
  playerPendingPostureDmg: number;
  playerAttackHitChecked: boolean;
  playerCooldown: number;
  playerHitstun: number;
  playerRockedTimer: number;
  playerHitFlash: number;
  playerFlashColor: string;
  playerCutCount: number;

  opponentPos: Vec3;
  opponentVel: Vec3;
  opponentHp: number;
  opponentStamina: number;
  opponentStaminaDelay: number;
  opponentGuardPosture: number;
  opponentGuarding: boolean;
  opponentGuardBroken: boolean;
  opponentGuardCooldown: number;
  opponentWindup: number;
  opponentStrikeTimer: number;
  opponentAttackName: AttackName;
  opponentAttackHitChecked: boolean;
  opponentCooldown: number;
  opponentHitstun: number;
  opponentRockedTimer: number;
  opponentHitFlash: number;
  opponentFlashColor: string;
  opponentCutCount: number;

  fightMessage: string;
  crowdEnergy: number;

  recordBlock(isPlayer: boolean): void;
  recordCleanStrike(
    isPlayer: boolean,
    damage: number,
    heavy: boolean,
    counter: boolean,
    rocked: boolean,
    isJab: boolean
  ): void;
  triggerGuardBreak(playerVictim: boolean): void;
  applyFaceDamage(playerVictim: boolean, damage: number, cutChance: number): void;
  triggerHitstop(duration: number): void;
  triggerScreenShake(strength: number): void;
  triggerImpactFlash(alpha: number): void;
  playSfx(type: 'block' | 'impact' | 'heavyImpact', pitch: number): void;
  playCrowd(intensity: number): void;
  spawnParticles(origin: Vec3, dir: { x: number; z: number }, color: string, amount: number, speedScale: number): void;
  spawnBloodBurst(origin: Vec3, dir: { x: number; z: number }, targetPos: Vec3): void;
  showCallout(text: string, color: string): void;
  startKoPresentation(victimIsPlayer: boolean, impactDir: Vec3, faceHit: boolean, byJab: boolean): void;
}

export function resolvePlayerStrikeHit(
  host: StrikeResolutionHost,
  headHit: boolean,
  contactPoint: Vec3
): void {
  host.playerAttackHitChecked = true;
  const spec = PLAYER_ATTACKS[host.playerPendingAttack];
  const alreadyCut = host.opponentCutCount > 0;

  const techBonus = host.aiVsAiMode ? 0 : host.career.stats.technique * 0.16;
  const powerBonus = host.aiVsAiMode ? 0 : host.career.stats.power * 0.14;
  const baseDamage = host.playerPendingDamage + techBonus + powerBonus;

  const wasBlocked =
    host.opponentGuarding &&
    host.opponentStamina > 0 &&
    host.opponentGuardPosture > 0 &&
    !host.opponentGuardBroken;

  const wasCounter =
    !wasBlocked &&
    (host.opponentWindup > 0 ||
      (host.opponentStrikeTimer > 0 && !host.opponentAttackHitChecked));

  const chipRatio =
    host.playerPendingIsKick || host.playerPendingAttack.includes('HOOK') ? 0.32 : 0.22;
  let damage = calculateStrikeDamage(baseDamage, wasCounter, wasBlocked, chipRatio);

  // Technique additionally scales clean-hit / counter precision
  if (!wasBlocked && !host.aiVsAiMode) {
    const cleanScale = 1 + host.career.stats.technique * (wasCounter ? 0.025 : 0.012);
    damage *= cleanScale;
  }

  const causedRock =
    !wasBlocked &&
    !host.playerPendingIsKick &&
    host.playerPendingCanRock &&
    (wasCounter || (host.playerPendingHeavy && host.opponentHp < 58 && Math.random() < 0.34));

  if (wasCounter) {
    host.opponentWindup = 0;
    host.opponentStrikeTimer = 0;
    host.opponentAttackHitChecked = true;
    host.opponentCooldown = 0.62;
  }

  if (wasBlocked) {
    host.opponentStamina = Math.max(0, host.opponentStamina - 5);
    host.opponentStaminaDelay = 0.65;
    host.opponentGuardPosture = Math.max(
      0,
      host.opponentGuardPosture - host.playerPendingPostureDmg
    );
    host.opponentGuardCooldown = 0.9;
    host.recordBlock(false);
    if (host.opponentGuardPosture <= 0 || host.opponentStamina <= 0) {
      host.triggerGuardBreak(false);
    }
  } else {
    host.recordCleanStrike(
      true,
      damage,
      host.playerPendingHeavy,
      wasCounter,
      causedRock,
      host.playerPendingAttack === 'JAB'
    );
  }

  // Jabs are setup strikes and cannot KO an un-rocked opponent (0 jab-KO cheese!)
  const isJab = spec.name === 'JAB';
  if (isJab && host.opponentRockedTimer <= 0) {
    host.opponentHp = Math.max(1.0, host.opponentHp - damage);
  } else {
    host.opponentHp = Math.max(0, host.opponentHp - damage);
  }

  host.opponentHitstun = wasBlocked ? 0.08 : host.playerPendingHeavy ? 0.25 : 0.16;
  if (causedRock) {
    host.opponentRockedTimer = randRange(2.2, 3.2);
  }
  host.opponentHitFlash = 0.14;
  host.opponentFlashColor = wasBlocked ? '#c9c6cf' : wasCounter ? '#ffd166' : '#ffffff';

  const pushDir = normalizeXZ(
    host.opponentPos.x - host.playerPos.x,
    host.opponentPos.z - host.playerPos.z
  );
  const knock = wasBlocked
    ? 1.1
    : host.playerPendingAttack === 'FRONT KICK'
      ? 3.2
      : host.playerPendingHeavy
        ? 2.2
        : 1.4;
  host.opponentVel.x += pushDir.x * knock;
  host.opponentVel.z += pushDir.z * knock;

  if (wasBlocked) {
    host.triggerHitstop(0.024);
    host.triggerScreenShake(0.045);
    host.playSfx('block', randRange(0.95, 1.06));
    host.spawnParticles(contactPoint, pushDir, '#b8bac4', 5, 0.7);
    host.fightMessage = `${spec.name} BLOCKED`;
    host.showCallout('BLOCKED', '#d1d5db');
  } else {
    host.triggerHitstop(causedRock ? 0.095 : wasCounter ? 0.075 : spec.isHeavy ? 0.055 : 0.032);
    host.triggerScreenShake(causedRock ? 0.16 : spec.isHeavy ? 0.1 : 0.05);
    host.triggerImpactFlash(causedRock ? 0.22 : 0.09);
    host.playSfx(spec.isHeavy || causedRock ? 'heavyImpact' : 'impact', randRange(0.92, 1.08));
    const crowdBoost = causedRock ? 0.92 : spec.isHeavy ? 0.65 : 0.32;
    host.crowdEnergy = Math.min(1, host.crowdEnergy + crowdBoost * 0.45);
    if (spec.isHeavy || wasCounter) host.playCrowd(crowdBoost);

    if (headHit) {
      const cutChance = (spec.isHeavy ? 0.34 : 0.14) + (wasCounter ? 0.16 : 0);
      host.applyFaceDamage(false, damage, cutChance);
      if (alreadyCut && !spec.isKick) {
        host.spawnBloodBurst(contactPoint, pushDir, host.opponentPos);
      }
    }

    host.spawnParticles(
      contactPoint,
      pushDir,
      wasCounter ? '#ffd166' : PALETTE.red,
      spec.isHeavy ? 12 : 7,
      spec.isHeavy ? 1.25 : 0.9
    );

    if (causedRock) {
      host.fightMessage = `ROCKED!  /  ${spec.name} COUNTER`;
      host.showCallout('ROCKED!', PALETTE.gold);
    } else if (wasCounter) {
      host.fightMessage = `COUNTER!  /  ${spec.name}`;
      host.showCallout('COUNTER!', PALETTE.gold);
    } else {
      host.fightMessage = `CLEAN ${spec.name}`;
      host.showCallout('CLEAN', '#f5f4f5');
    }
  }

  if (host.opponentHp <= 0) {
    host.startKoPresentation(
      false,
      { x: pushDir.x, y: 0.1, z: pushDir.z },
      headHit && !spec.isKick,
      isJab
    );
  }
}

export function resolveOpponentStrikeHit(
  host: StrikeResolutionHost,
  headHit: boolean,
  contactPoint: Vec3
): void {
  host.opponentAttackHitChecked = true;
  const spec = OPPONENT_ATTACKS[host.opponentAttackName];
  const alreadyCut = host.playerCutCount > 0;

  const baseDamage = spec.baseDamage + host.opponentDamageBonus;

  const wasBlocked =
    host.playerGuarding &&
    host.playerStamina > 0 &&
    host.playerGuardPosture > 0 &&
    !host.playerGuardBroken;

  const wasCounter =
    !wasBlocked &&
    (host.playerWindup > 0 || (host.playerStrikeTimer > 0 && !host.playerAttackHitChecked));

  const chipRatio = spec.isKick || spec.name.includes('HOOK') ? 0.32 : 0.22;
  const damage = calculateStrikeDamage(baseDamage, wasCounter, wasBlocked, chipRatio);

  const causedRock =
    !wasBlocked &&
    !spec.isKick &&
    spec.canRock &&
    (wasCounter || (spec.isHeavy && host.playerHp < 58 && Math.random() < 0.34));

  if (wasCounter) {
    host.playerWindup = 0;
    host.playerStrikeTimer = 0;
    host.playerAttackHitChecked = true;
    host.playerCooldown = 0.62;
  }

  if (wasBlocked) {
    host.playerStamina = Math.max(0, host.playerStamina - 5.5);
    host.playerStaminaDelay = 0.65;
    host.playerGuardPosture = Math.max(0, host.playerGuardPosture - spec.postureDamage);
    host.recordBlock(true);
    if (host.playerGuardPosture <= 0 || host.playerStamina <= 0) {
      host.triggerGuardBreak(true);
    }
  } else {
    host.recordCleanStrike(false, damage, spec.isHeavy, wasCounter, causedRock, spec.name === 'JAB');
  }

  const isJab = spec.name === 'JAB';
  if (isJab && host.playerRockedTimer <= 0) {
    host.playerHp = Math.max(1.0, host.playerHp - damage);
  } else {
    host.playerHp = Math.max(0, host.playerHp - damage);
  }

  host.playerHitstun = wasBlocked ? 0.08 : spec.isHeavy ? 0.25 : 0.15;
  if (causedRock) {
    host.playerRockedTimer = randRange(2.2, 3.2);
    host.playerGuarding = false;
  }
  host.playerHitFlash = 0.14;
  host.playerFlashColor = wasBlocked ? '#c9c6cf' : wasCounter ? '#ffd166' : PALETTE.red;

  const pushDir = normalizeXZ(
    host.playerPos.x - host.opponentPos.x,
    host.playerPos.z - host.opponentPos.z
  );
  const knock = wasBlocked
    ? 1.1
    : spec.name === 'FRONT KICK'
      ? 3.2
      : spec.isHeavy
        ? 2.2
        : 1.4;
  host.playerVel.x += pushDir.x * knock;
  host.playerVel.z += pushDir.z * knock;

  if (wasBlocked) {
    host.triggerHitstop(0.024);
    host.triggerScreenShake(0.04);
    host.playSfx('block', randRange(0.95, 1.06));
    host.spawnParticles(contactPoint, pushDir, '#b8bac4', 5, 0.7);
    host.fightMessage = `BLOCKED ${spec.name}`;
    host.showCallout('BLOCKED', '#d1d5db');
  } else {
    host.triggerHitstop(causedRock ? 0.095 : wasCounter ? 0.075 : spec.isHeavy ? 0.055 : 0.032);
    host.triggerScreenShake(causedRock ? 0.16 : spec.isHeavy ? 0.1 : 0.05);
    host.triggerImpactFlash(causedRock ? 0.24 : 0.1);
    host.playSfx(spec.isHeavy || causedRock ? 'heavyImpact' : 'impact', randRange(0.92, 1.08));
    const crowdBoost = causedRock ? 0.92 : spec.isHeavy ? 0.65 : 0.32;
    host.crowdEnergy = Math.min(1, host.crowdEnergy + crowdBoost * 0.45);
    if (spec.isHeavy || wasCounter) host.playCrowd(crowdBoost);

    if (headHit) {
      const cutChance = (spec.isHeavy ? 0.32 : 0.14) + (wasCounter ? 0.14 : 0);
      host.applyFaceDamage(true, damage, cutChance);
      if (alreadyCut && !spec.isKick) {
        host.spawnBloodBurst(contactPoint, pushDir, host.playerPos);
      }
    }

    host.spawnParticles(
      contactPoint,
      pushDir,
      PALETTE.red,
      spec.isHeavy ? 12 : 7,
      spec.isHeavy ? 1.2 : 0.9
    );

    if (causedRock) {
      host.fightMessage = `ROCKED!  /  ${spec.name} COUNTER`;
      host.showCallout('ROCKED!', PALETTE.red);
    } else {
      host.fightMessage = `TAGGED BY ${spec.name}`;
      host.showCallout(wasCounter ? 'COUNTER!' : 'HIT', PALETTE.red);
    }
  }

  if (host.playerHp <= 0) {
    host.startKoPresentation(
      true,
      { x: pushDir.x, y: 0.1, z: pushDir.z },
      headHit && !spec.isKick,
      isJab
    );
  }
}
