// AI decision making, extracted from engine.ts
import type { CageboundEngine } from '../engine';
import { chooseTacticalStrike, getStyleWeights } from './aiStyles';
import type { Rng } from './random';
import { calculateStrikeDamage } from './combat';
import { emptyStats } from './stats';
import { effectiveRoundScore } from './scoring';
import { countDecisionVotes } from './judging';
import type { BoutStartOptions, SimulationRenderState3D } from './renderTypes';
import {
  EXHIBITION_OPPONENTS,
  FIGHTER_START_OFFSET,
  GUARD_BREAK_STUN_DURATION,
  GUARD_RECOVERY_THRESHOLD,
  HAIR_TONES,
  HEALTH_REGEN_PER_SECOND,
  JUDGE_DAMAGE_WEIGHTS,
  JUDGE_NAMES,
  KO_FALL_DURATION,
  KO_IMPACT_DURATION,
  KO_SETTLE_DURATION,
  MAX_GUARD_POSTURE,
  MAX_HEALTH,
  MAX_PLAYER_MOVE_SPEED,
  MIN_FIGHTER_SPACING,
  OCTAGON_FLOOR_Y,
  OPPONENT_ATTACKS,
  OPPONENT_MAX_STAMINA,
  PALETTE,
  PLAYER_ATTACKS,
  PROMOTIONS,
  ROUND_BREAK_LENGTH,
  ROUND_COUNT,
  ROUND_LENGTH,
  SHORTS_PALETTE,
  SKIN_TONES,
} from '../constants';
import {
  attackMotion,
  checkStrikeHitsTarget3D,
  clamp,
  clampToOctagon,
  crossMotion,
  distXZ,
  getStrikeWorldContact3D,
  kickMotion,
  moveToward,
  normalizeXZ,
  windupEase,
} from '../math';
import {
  applyStrikeToHeavyBag,
  BAG_CONSTANTS,
  createDefaultHeavyBagState,
  getHeavyBagCapsuleWorld,
  stepHeavyBagPhysics,
} from '../bagPhysics3d';
import { initializeKoRagdoll3D, updateKoRagdoll3D } from '../ragdoll';
import { PoseEvalInput } from '../kinematics3d';
import type { TakedownAnimRole } from '../kinematics3d';
import { getHighestUnlockedPromotion, saveCareer } from '../storage';
import {
  AIState,
  AttackName,
  BloodStain3D,
  BotStyleMode,
  BoutResultData,
  BoutStats,
  CareerProfile,
  FighterAppearance,
  GameSettings,
  GroundPosition,
  GroundTransitionName,
  HeavyBagState,
  HitParticle3D,
  HudSnapshot,
  JudgeScorecard,
  KOPresentationPhase,
  RagdollState3D,
  ScreenState,
  StrikeTrail3D,
  Vec3,
} from '../types';

export function updateTacticalOpponentAi(engine: CageboundEngine, dt: number, oppWasWindingUp: boolean): void {
  const weights = engine.aiVsAiMode
    ? getStyleWeights(engine.blueBotMode)
    : {
        idealRange: 1.3,
        kickBias: engine.opponentKickChance,
        jabBias: 0.28,
        grappleBias: engine.opponentGrappleChance,
        aggression: engine.opponentAttackChance,
        guardChance: 0.48,
        comboChance: 0.45,
      };

  const dx = engine.playerPos.x - engine.opponentPos.x;
  const dz = engine.playerPos.z - engine.opponentPos.z;
  const dist = Math.hypot(dx, dz);
  const toward = normalizeXZ(dx, dz);
  const tangent = { x: -toward.z * engine.oppCircleDir, z: toward.x * engine.oppCircleDir };

  if (engine.oppBlitzTimer > 0) {
    engine.oppBlitzTimer = Math.max(0, engine.oppBlitzTimer - dt);
    if (engine.opponentStamina < 24 || engine.opponentRockedTimer > 0 || engine.opponentHitstun > 0) {
      engine.oppBlitzTimer = 0;
    }
    if (engine.oppBlitzTimer <= 0) engine.oppBlitzCooldown = engine.randRange(20, 34);
  } else {
    engine.oppBlitzCooldown = Math.max(0, engine.oppBlitzCooldown - dt);
    if (
      engine.oppBlitzCooldown <= 0 &&
      engine.opponentHitstun <= 0 &&
      engine.opponentRockedTimer <= 0 &&
      engine.opponentStamina >= 68
    ) {
      engine.oppBlitzTimer = 3.5;
      engine.oppAiState = 'POCKET';
      if (!engine.aiVsAiMode) {
        engine.fightMessage = 'OPPONENT BLITZ!  /  CIRCLE OR COUNTER';
        engine.showCallout('BLITZ!', PALETTE.red);
      }
    }
  }

  if (engine.opponentHitstun <= 0 && engine.opponentRockedTimer <= 0 && engine.opponentGuardBreakTimer <= 0) {
    if (oppWasWindingUp && engine.opponentWindup <= 0) {
      const spec = OPPONENT_ATTACKS[engine.opponentAttackName];
      engine.opponentStrikeTimer = spec.strikeDuration;
      engine.opponentStaminaDelay = 0.65;
      engine.recordStrikeAttempt(false);
      engine.opponentAttackHitChecked = false;
      engine.opponentCooldown =
        engine.oppBlitzTimer > 0
          ? 0.28
          : engine.oppQueuedCombo
            ? 0.22
            : spec.isKick
              ? 0.85
              : 0.62;
    }
  }

  engine.oppAiTimer -= dt;
  if (engine.opponentRockedTimer > 0 || engine.opponentStamina < 24) {
    engine.oppAiState = 'SHELL';
  } else if (engine.oppBlitzTimer > 0) {
    engine.oppAiState = 'POCKET';
    engine.oppAiTimer = 0.2;
  } else if (engine.oppAiTimer <= 0) {
    if (engine.rng() < 0.35) engine.oppCircleDir *= -1;
    if (dist > weights.idealRange + 0.45) {
      engine.oppAiState = 'FOOTSIES';
      engine.oppAiTimer = engine.randRange(0.4, 0.72);
    } else if (dist < 0.92) {
      engine.oppAiState = engine.rng() < 0.58 ? 'RESET' : 'POCKET';
      engine.oppAiTimer = engine.randRange(0.32, 0.58);
    } else if (engine.oppAiState === 'RESET') {
      engine.oppAiState = 'ANGLE';
      engine.oppAiTimer = engine.randRange(0.38, 0.75);
    } else {
      engine.oppAiState = engine.rng() < 0.6 ? 'POCKET' : 'ANGLE';
      engine.oppAiTimer = engine.randRange(0.36, 0.75);
    }
  }

  let targetVx = 0;
  let targetVz = 0;
  const isBusy =
    engine.opponentHitstun > 0 ||
    engine.opponentWindup > 0 ||
    engine.opponentStrikeTimer > 0 ||
    engine.opponentGuardBreakTimer > 0;

  if (
    !isBusy ||
    (engine.oppBlitzTimer > 0 &&
      engine.opponentHitstun <= 0 &&
      engine.opponentGuardBreakTimer <= 0)
  ) {
    if (engine.oppBlitzTimer > 0) {
      targetVx = toward.x * 2.8;
      targetVz = toward.z * 2.8;
    } else if (engine.oppAiState === 'FOOTSIES') {
      const approach = dist > weights.idealRange + 0.15 ? 1.65 : dist < weights.idealRange - 0.15 ? -0.85 : 0.2;
      targetVx = toward.x * approach + tangent.x * 1.1;
      targetVz = toward.z * approach + tangent.z * 1.1;
    } else if (engine.oppAiState === 'ANGLE') {
      const rangeAdjust = dist > weights.idealRange + 0.1 ? 0.9 : dist < 1.05 ? -0.9 : 0;
      targetVx = toward.x * rangeAdjust + tangent.x * 1.85;
      targetVz = toward.z * rangeAdjust + tangent.z * 1.85;
    } else if (engine.oppAiState === 'POCKET') {
      const ideal = engine.oppBlitzTimer > 0 ? 1.15 : weights.idealRange;
      const push = clamp((dist - ideal) * 2.4, -1.2, 1.65);
      targetVx = toward.x * push + tangent.x * 0.75;
      targetVz = toward.z * push + tangent.z * 0.75;
    } else if (engine.oppAiState === 'RESET') {
      targetVx = -toward.x * 1.55 + tangent.x * 1.25;
      targetVz = -toward.z * 1.55 + tangent.z * 1.25;
    } else if (engine.oppAiState === 'SHELL') {
      targetVx = -toward.x * 1.2 + tangent.x * 1.35;
      targetVz = -toward.z * 1.2 + tangent.z * 1.35;
    }

    if (engine.playerWindup > 0 && dist < 1.75 && engine.oppAiState !== 'SHELL') {
      targetVx += tangent.x * 0.85 - toward.x * 0.65;
      targetVz += tangent.z * 0.85 - toward.z * 0.65;
    }

    const rad = Math.hypot(engine.opponentPos.x, engine.opponentPos.z);
    if (rad > 3.1) {
      const centerPull = (rad - 3.1) * 1.35;
      targetVx -= (engine.opponentPos.x / rad) * centerPull;
      targetVz -= (engine.opponentPos.z / rad) * centerPull;
    }
  }

  const maxSpd =
    engine.oppBlitzTimer > 0 ? 2.55 : engine.opponentRockedTimer > 0 ? 1.15 : 2.45;
  const mag = Math.hypot(targetVx, targetVz);
  if (mag > maxSpd && mag > 0.001) {
    targetVx = (targetVx / mag) * maxSpd;
    targetVz = (targetVz / mag) * maxSpd;
  }

  engine.opponentVel.x = moveToward(engine.opponentVel.x, targetVx, 10.5 * dt);
  engine.opponentVel.z = moveToward(engine.opponentVel.z, targetVz, 10.5 * dt);
  engine.opponentPos.x += engine.opponentVel.x * dt;
  engine.opponentPos.z += engine.opponentVel.z * dt;
  clampToOctagon(engine.opponentPos);
  engine.opponentMotionPhase +=
    dt * (2.5 + Math.hypot(engine.opponentVel.x, engine.opponentVel.z) * 1.4);

  if (
    engine.opponentHitstun <= 0 &&
    engine.opponentRockedTimer <= 0 &&
    engine.opponentGuardBreakTimer <= 0 &&
    engine.opponentWindup <= 0 &&
    engine.opponentStrikeTimer <= 0 &&
    engine.opponentCooldown <= 0 &&
    !engine.opponentGuarding &&
    engine.oppAiState !== 'RESET' &&
    engine.oppAiState !== 'SHELL'
  ) {
    const wantsLevelChange =
      engine.oppBlitzTimer <= 0 &&
      dist <= 1.62 &&
      engine.opponentTakedownCooldown <= 0 &&
      engine.opponentStamina >= 32 &&
      ((engine.playerGuarding &&
        engine.playerGuardHoldDuration > 0.65 &&
        engine.rng() < weights.grappleBias * 1.8) ||
        (engine.oppAiState === 'POCKET' && engine.rng() < weights.grappleBias * 0.42));

    if (wantsLevelChange && engine.playerTakedownTimer <= 0 && !engine.takedownResolvePending) {
      engine.tryExecuteOpponentTakedown();
      return;
    }

    let chosen: AttackName | null = null;
    if (engine.oppQueuedCombo) {
      const comboSpec = OPPONENT_ATTACKS[engine.oppQueuedCombo];
      if (dist <= comboSpec.maxReach && engine.opponentStamina >= comboSpec.staminaCost) {
        chosen = engine.oppQueuedCombo;
      }
      engine.oppQueuedCombo = null;
    } else if (dist <= 1.72) {
      let atkChance = weights.aggression;
      if (engine.oppBlitzTimer > 0) atkChance = 1.0;
      if (engine.playerGuardBroken || engine.playerRockedTimer > 0) atkChance = 0.92;
      if (engine.blueBotMode === 'COUNTER_STRIKER' && engine.playerStrikeTimer > 0) {
        atkChance = Math.max(atkChance, 0.82);
      }

      if (engine.rng() < atkChance) {
        chosen = chooseTacticalStrike(
          dist,
          engine.oppBlitzTimer > 0,
          weights,
          engine.playerGuarding, engine.rng);
        if (chosen === 'JAB' && engine.rng() < weights.comboChance) {
          engine.oppQueuedCombo = engine.rng() < 0.58 ? 'CROSS' : 'REAR KICK';
        } else if (chosen === 'CROSS' && engine.rng() < weights.comboChance * 0.8) {
          engine.oppQueuedCombo = 'LEFT HOOK';
        }
      } else {
        engine.opponentCooldown = engine.randRange(0.24, 0.48);
      }
    }

    if (chosen) {
      const spec = OPPONENT_ATTACKS[chosen];
      if (dist <= spec.maxReach && engine.opponentStamina >= spec.staminaCost) {
        engine.opponentAttackName = chosen;
        engine.opponentAttackIsKick = spec.isKick;
        engine.opponentStamina -= spec.staminaCost;
        engine.opponentAttackStartup = spec.startup;
        engine.opponentWindup = spec.startup;
        const sfx = spec.isKick ? 'kick' : chosen === 'JAB' ? 'jab' : 'cross';
        engine.playSfx(sfx, engine.randRange(0.9, 1.08));
      } else {
        engine.opponentCooldown = 0.22;
      }
    }
  }
}

export function updateSymmetricalWhiteAi(engine: CageboundEngine, dt: number): { x: number; z: number } {
  const weights = getStyleWeights(engine.redBotMode);
  const dx = engine.opponentPos.x - engine.playerPos.x;
  const dz = engine.opponentPos.z - engine.playerPos.z;
  const dist = Math.hypot(dx, dz);
  const toward = normalizeXZ(dx, dz);
  const tangent = { x: -toward.z * engine.playerAiCircleDir, z: toward.x * engine.playerAiCircleDir };

  // Passive Turtle Exploit Audit (holds block infinitely without throwing strikes)
  if (engine.redBotMode === 'TURTLE_CHEESE') {
    engine.playerGuarding =
      engine.playerStamina > 0 &&
      !engine.playerGuardBroken &&
      engine.playerGuardBreakTimer <= 0 &&
      engine.playerRockedTimer <= 0;
    if (dist > 1.55) return { x: toward.x * 0.55, z: toward.z * 0.55 };
    return { x: tangent.x * 0.35, z: tangent.z * 0.35 };
  }

  // Symmetrical Reaction Guard (110ms delay just like opponent!)
  engine.playerAiGuardCooldown = Math.max(0, engine.playerAiGuardCooldown - dt);
  const threatActive = engine.opponentWindup > 0 || engine.opponentStrikeTimer > 0;
  const attackWindow = engine.opponentWindup + engine.opponentStrikeTimer;
  if (engine.playerGuarding) {
    if (threatActive) {
      engine.playerAiGuardTimer = Math.max(engine.playerAiGuardTimer, attackWindow + 0.08);
    }
    engine.playerAiGuardTimer = Math.max(0, engine.playerAiGuardTimer - dt);
    if (
      engine.playerAiGuardTimer <= 0 ||
      engine.playerHitstun > 0 ||
      engine.playerRockedTimer > 0 ||
      engine.playerGuardBreakTimer > 0 ||
      engine.playerStamina <= 0
    ) {
      engine.playerGuarding = false;
    }
    if (!threatActive) {
      engine.playerAiGuardTracking = false;
      engine.playerAiGuardAttempted = false;
      engine.playerAiGuardReactionTimer = 0;
    }
  } else {
    const canReact =
      threatActive &&
      dist <= 1.85 &&
      engine.playerStamina >= 10 &&
      !engine.playerGuardBroken &&
      engine.playerAiGuardCooldown <= 0 &&
      engine.playerHitstun <= 0 &&
      engine.playerRockedTimer <= 0 &&
      engine.playerGuardBreakTimer <= 0 &&
      engine.playerWindup <= 0 &&
      engine.playerStrikeTimer <= 0 &&
      engine.playerAiBlitzTimer <= 0;

    if (!canReact) {
      engine.playerAiGuardTracking = false;
      engine.playerAiGuardAttempted = false;
      engine.playerAiGuardReactionTimer = 0;
    } else {
      if (!engine.playerAiGuardTracking) {
        engine.playerAiGuardTracking = true;
        engine.playerAiGuardAttempted = false;
        engine.playerAiGuardReactionTimer = 0.11;
      }
      engine.playerAiGuardReactionTimer = Math.max(0, engine.playerAiGuardReactionTimer - dt);
      if (engine.playerAiGuardReactionTimer <= 0 && !engine.playerAiGuardAttempted) {
        engine.playerAiGuardAttempted = true;
        if (engine.rng() < weights.guardChance) {
          engine.playerGuarding = true;
          engine.playerAiGuardTimer = Math.max(0.2, attackWindow + 0.08);
        }
      }
    }
  }

  if (engine.playerAiBlitzTimer > 0) {
    engine.playerAiBlitzTimer = Math.max(0, engine.playerAiBlitzTimer - dt);
    if (engine.playerStamina < 24 || engine.playerRockedTimer > 0 || engine.playerHitstun > 0) {
      engine.playerAiBlitzTimer = 0;
    }
    if (engine.playerAiBlitzTimer <= 0) engine.playerAiBlitzCooldown = engine.randRange(20, 34);
  } else {
    engine.playerAiBlitzCooldown = Math.max(0, engine.playerAiBlitzCooldown - dt);
    if (
      engine.playerAiBlitzCooldown <= 0 &&
      engine.playerHitstun <= 0 &&
      engine.playerRockedTimer <= 0 &&
      engine.playerStamina >= 68
    ) {
      engine.playerAiBlitzTimer = 3.5;
      engine.playerAiState = 'POCKET';
    }
  }

  engine.playerAiTimer -= dt;
  if (engine.playerRockedTimer > 0 || engine.playerStamina < 24) {
    engine.playerAiState = 'SHELL';
  } else if (engine.playerAiBlitzTimer > 0) {
    engine.playerAiState = 'POCKET';
    engine.playerAiTimer = 0.2;
  } else if (engine.playerAiTimer <= 0) {
    if (engine.rng() < 0.35) engine.playerAiCircleDir *= -1;
    if (dist > weights.idealRange + 0.45) {
      engine.playerAiState = 'FOOTSIES';
      engine.playerAiTimer = engine.randRange(0.4, 0.72);
    } else if (dist < 0.92) {
      engine.playerAiState = engine.rng() < 0.58 ? 'RESET' : 'POCKET';
      engine.playerAiTimer = engine.randRange(0.32, 0.58);
    } else if (engine.playerAiState === 'RESET') {
      engine.playerAiState = 'ANGLE';
      engine.playerAiTimer = engine.randRange(0.38, 0.75);
    } else {
      engine.playerAiState = engine.rng() < 0.6 ? 'POCKET' : 'ANGLE';
      engine.playerAiTimer = engine.randRange(0.36, 0.75);
    }
  }

  if (
    engine.playerCooldown <= 0 &&
    engine.playerHitstun <= 0 &&
    engine.playerRockedTimer <= 0 &&
    engine.playerGuardBreakTimer <= 0 &&
    engine.playerWindup <= 0 &&
    engine.playerStrikeTimer <= 0 &&
    !engine.playerGuarding &&
    engine.playerAiState !== 'RESET' &&
    engine.playerAiState !== 'SHELL'
  ) {
    const wantsTd =
      engine.playerAiBlitzTimer <= 0 &&
      dist <= 1.62 &&
      engine.playerTakedownCooldown <= 0 &&
      engine.playerStamina >= 32 &&
      ((engine.opponentGuarding &&
        engine.opponentGuardHoldDuration > 0.65 &&
        engine.rng() < weights.grappleBias * 1.8) ||
        (engine.playerAiState === 'POCKET' && engine.rng() < weights.grappleBias * 0.42));

    if (wantsTd) {
      engine.tryExecutePlayerTakedown();
    } else if (engine.playerAiQueuedCombo) {
      const spec = PLAYER_ATTACKS[engine.playerAiQueuedCombo];
      if (dist <= spec.maxReach) engine.tryExecutePlayerAttack(engine.playerAiQueuedCombo);
      engine.playerAiQueuedCombo = null;
    } else if (dist <= 1.72) {
      let atkChance = weights.aggression;
      if (engine.playerAiBlitzTimer > 0) atkChance = 1.0;
      if (engine.opponentGuardBroken || engine.opponentRockedTimer > 0) atkChance = 0.92;
      if (engine.redBotMode === 'COUNTER_STRIKER' && engine.opponentStrikeTimer > 0) {
        atkChance = Math.max(atkChance, 0.82);
      }

      if (engine.rng() < atkChance) {
        const atk = chooseTacticalStrike(
          dist,
          engine.playerAiBlitzTimer > 0,
          weights,
          engine.opponentGuarding, engine.rng);
        if (dist <= PLAYER_ATTACKS[atk].maxReach) {
          if (engine.tryExecutePlayerAttack(atk)) {
            if (atk === 'JAB' && engine.rng() < weights.comboChance) {
              engine.playerAiQueuedCombo =
                engine.redBotMode === 'JAB_HEAVY'
                  ? engine.rng() < 0.6
                    ? 'CROSS'
                    : 'LEFT HOOK'
                  : engine.rng() < 0.58
                    ? 'CROSS'
                    : 'REAR KICK';
            } else if (atk === 'CROSS' && engine.rng() < weights.comboChance * 0.8) {
              engine.playerAiQueuedCombo = 'LEFT HOOK';
            }
          }
        }
      } else {
        engine.playerCooldown = engine.randRange(0.24, 0.48);
      }
    }
  }

  if (
    engine.playerHitstun > 0 ||
    engine.playerGuardBreakTimer > 0 ||
    (engine.playerAiBlitzTimer <= 0 &&
      (engine.playerWindup > 0 || engine.playerStrikeTimer > 0))
  ) {
    return { x: 0, z: 0 };
  }

  let vx = 0;
  let vz = 0;
  if (engine.playerAiBlitzTimer > 0) {
    vx = toward.x * 2.8;
    vz = toward.z * 2.8;
  } else if (engine.playerAiState === 'FOOTSIES') {
    const appr = dist > weights.idealRange + 0.15 ? 1.65 : dist < weights.idealRange - 0.15 ? -0.85 : 0.2;
    vx = toward.x * appr + tangent.x * 1.1;
    vz = toward.z * appr + tangent.z * 1.1;
  } else if (engine.playerAiState === 'ANGLE') {
    const adj = dist > weights.idealRange + 0.1 ? 0.9 : dist < 1.05 ? -0.9 : 0;
    vx = toward.x * adj + tangent.x * 1.85;
    vz = toward.z * adj + tangent.z * 1.85;
  } else if (engine.playerAiState === 'POCKET') {
    const ideal = engine.playerAiBlitzTimer > 0 ? 1.15 : weights.idealRange;
    const push = clamp((dist - ideal) * 2.4, -1.2, 1.65);
    vx = toward.x * push + tangent.x * 0.75;
    vz = toward.z * push + tangent.z * 0.75;
  } else if (engine.playerAiState === 'RESET') {
    vx = -toward.x * 1.55 + tangent.x * 1.25;
    vz = -toward.z * 1.55 + tangent.z * 1.25;
  } else {
    vx = -toward.x * 1.2 + tangent.x * 1.35;
    vz = -toward.z * 1.2 + tangent.z * 1.35;
  }

  if (engine.opponentWindup > 0 && dist < 1.75 && engine.playerAiState !== 'SHELL') {
    vx += tangent.x * 0.85 - toward.x * 0.65;
    vz += tangent.z * 0.85 - toward.z * 0.65;
  }

  const rad = Math.hypot(engine.playerPos.x, engine.playerPos.z);
  if (rad > 3.1) {
    const centerPull = (rad - 3.1) * 1.35;
    vx -= (engine.playerPos.x / rad) * centerPull;
    vz -= (engine.playerPos.z / rad) * centerPull;
  }

  return normalizeXZ(vx, vz);
}

export function updateOpponentGuard(engine: CageboundEngine, dt: number): void {
  const guardChance = engine.aiVsAiMode ? getStyleWeights(engine.blueBotMode).guardChance : 0.48;
  const threatActive = engine.playerWindup > 0 || engine.playerStrikeTimer > 0;
  const attackWindow = engine.playerWindup + engine.playerStrikeTimer;

  if (engine.opponentGuarding) {
    if (threatActive) {
      engine.opponentGuardTimer = Math.max(engine.opponentGuardTimer, attackWindow + 0.08);
    }
    engine.opponentGuardTimer = Math.max(0, engine.opponentGuardTimer - dt);
    if (
      engine.opponentGuardTimer <= 0 ||
      engine.opponentHitstun > 0 ||
      engine.opponentRockedTimer > 0 ||
      engine.opponentGuardBreakTimer > 0 ||
      engine.opponentStamina <= 0
    ) {
      engine.opponentGuarding = false;
    }
    if (!threatActive) {
      engine.opponentGuardTracking = false;
      engine.opponentGuardAttempted = false;
      engine.opponentGuardReactionTimer = 0;
    }
    return;
  }

  const dist = distXZ(engine.playerPos, engine.opponentPos);
  const canReact =
    threatActive &&
    dist <= 1.85 &&
    engine.opponentStamina >= 10 &&
    !engine.opponentGuardBroken &&
    engine.opponentGuardCooldown <= 0 &&
    engine.opponentHitstun <= 0 &&
    engine.opponentRockedTimer <= 0 &&
    engine.opponentGuardBreakTimer <= 0 &&
    engine.opponentWindup <= 0 &&
    engine.opponentStrikeTimer <= 0 &&
    engine.oppBlitzTimer <= 0;

  if (!canReact) {
    engine.opponentGuardTracking = false;
    engine.opponentGuardAttempted = false;
    engine.opponentGuardReactionTimer = 0;
    return;
  }

  if (!engine.opponentGuardTracking) {
    engine.opponentGuardTracking = true;
    engine.opponentGuardAttempted = false;
    engine.opponentGuardReactionTimer = 0.11;
  }
  engine.opponentGuardReactionTimer = Math.max(0, engine.opponentGuardReactionTimer - dt);
  if (engine.opponentGuardReactionTimer > 0 || engine.opponentGuardAttempted) return;

  engine.opponentGuardAttempted = true;
  if (engine.rng() < guardChance) {
    engine.opponentGuarding = true;
    engine.opponentGuardTimer = Math.max(0.2, attackWindow + 0.08);
  }
}
