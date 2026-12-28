import { OPPONENT_ATTACKS, PLAYER_ATTACKS } from '../constants';
import { clamp, normalizeXZ, randRange } from '../math';
import type { AIState, AttackName, BotStyleMode, Vec3 } from '../types';
import { chooseTacticalStrike, type StyleWeights } from './aiStyles';

export interface FighterAiControllerState {
  state: AIState;
  timer: number;
  circleDir: number;
  queuedCombo: AttackName | null;
  blitzTimer: number;
  blitzCooldown: number;
  guardTimer: number;
  guardReactionTimer: number;
  guardTracking: boolean;
  guardAttempted: boolean;
  guardCooldown: number;
  groundTimer: number;
}

export function createFighterAiState(circleDir = 1): FighterAiControllerState {
  return {
    state: 'FOOTSIES',
    timer: 0.45,
    circleDir,
    queuedCombo: null,
    blitzTimer: 0,
    blitzCooldown: randRange(18, 34),
    guardTimer: 0,
    guardReactionTimer: 0,
    guardTracking: false,
    guardAttempted: false,
    guardCooldown: 0,
    groundTimer: randRange(0.45, 0.72),
  };
}

export interface StandingAiParams {
  ai: FighterAiControllerState;
  botMode: BotStyleMode;
  weights: StyleWeights;
  dt: number;
  isWhiteCorner: boolean;
  selfPos: Vec3;
  selfStamina: number;
  selfHitstun: number;
  selfRockedTimer: number;
  selfGuardBreakTimer: number;
  selfGuardBroken: boolean;
  selfGuarding: boolean;
  selfWindup: number;
  selfStrikeTimer: number;
  selfCooldown: number;
  selfTakedownCooldown: number;
  otherPos: Vec3;
  otherGuarding: boolean;
  otherGuardHoldDuration: number;
  otherGuardBroken: boolean;
  otherRockedTimer: number;
  otherWindup: number;
  otherStrikeTimer: number;
  otherTakedownTimer: number;
  takedownResolvePending: boolean;
  useOpponentAttackTable: boolean;
  setGuarding: (v: boolean) => void;
  setCooldown: (v: number) => void;
  onAttemptTakedown: () => void;
  onAttemptAttack: (attack: AttackName) => boolean;
  onBlitzStart?: () => void;
}

/**
 * Unified, symmetrical tactical AI controller used by both Red/Player AI Showcase
 * and Blue/Opponent corner so movement, blitz timing, guard reaction, and combo logic
 * stay identical across corners.
 */
export function stepStandingFighterAi(params: StandingAiParams): { x: number; z: number } {
  const {
    ai,
    botMode,
    weights,
    dt,
    isWhiteCorner,
    selfPos,
    selfStamina,
    selfHitstun,
    selfRockedTimer,
    selfGuardBreakTimer,
    selfGuardBroken,
    selfWindup,
    selfStrikeTimer,
    selfCooldown,
    selfTakedownCooldown,
    otherPos,
    otherGuarding,
    otherGuardHoldDuration,
    otherGuardBroken,
    otherRockedTimer,
    otherWindup,
    otherStrikeTimer,
    otherTakedownTimer,
    takedownResolvePending,
    useOpponentAttackTable,
  } = params;

  let guarding = params.selfGuarding;
  const dx = otherPos.x - selfPos.x;
  const dz = otherPos.z - selfPos.z;
  const dist = Math.hypot(dx, dz);
  const toward = normalizeXZ(dx, dz);
  const tangent = { x: -toward.z * ai.circleDir, z: toward.x * ai.circleDir };

  // Passive Turtle Exploit Audit mode (holds guard without throwing strikes)
  if (isWhiteCorner && botMode === 'TURTLE_CHEESE') {
    params.setGuarding(
      selfStamina > 0 && !selfGuardBroken && selfGuardBreakTimer <= 0 && selfRockedTimer <= 0
    );
    if (dist > 1.55) return { x: toward.x * 0.55, z: toward.z * 0.55 };
    return { x: tangent.x * 0.35, z: tangent.z * 0.35 };
  }

  // Symmetrical 110ms Reaction Guard
  ai.guardCooldown = Math.max(0, ai.guardCooldown - dt);
  const threatActive = otherWindup > 0 || otherStrikeTimer > 0;
  const attackWindow = otherWindup + otherStrikeTimer;
  if (guarding) {
    if (threatActive) {
      ai.guardTimer = Math.max(ai.guardTimer, attackWindow + 0.08);
    }
    ai.guardTimer = Math.max(0, ai.guardTimer - dt);
    if (
      ai.guardTimer <= 0 ||
      selfHitstun > 0 ||
      selfRockedTimer > 0 ||
      selfGuardBreakTimer > 0 ||
      selfStamina <= 0
    ) {
      guarding = false;
      params.setGuarding(false);
    }
    if (!threatActive) {
      ai.guardTracking = false;
      ai.guardAttempted = false;
      ai.guardReactionTimer = 0;
    }
  } else {
    const canReact =
      threatActive &&
      dist <= 1.85 &&
      selfStamina >= 10 &&
      !selfGuardBroken &&
      ai.guardCooldown <= 0 &&
      selfHitstun <= 0 &&
      selfRockedTimer <= 0 &&
      selfGuardBreakTimer <= 0 &&
      selfWindup <= 0 &&
      selfStrikeTimer <= 0 &&
      ai.blitzTimer <= 0;

    if (!canReact) {
      ai.guardTracking = false;
      ai.guardAttempted = false;
      ai.guardReactionTimer = 0;
    } else {
      if (!ai.guardTracking) {
        ai.guardTracking = true;
        ai.guardAttempted = false;
        ai.guardReactionTimer = 0.11;
      }
      ai.guardReactionTimer = Math.max(0, ai.guardReactionTimer - dt);
      if (ai.guardReactionTimer <= 0 && !ai.guardAttempted) {
        ai.guardAttempted = true;
        if (Math.random() < weights.guardChance) {
          guarding = true;
          params.setGuarding(true);
          ai.guardTimer = Math.max(0.2, attackWindow + 0.08);
        }
      }
    }
  }

  // Blitz Window
  if (ai.blitzTimer > 0) {
    ai.blitzTimer = Math.max(0, ai.blitzTimer - dt);
    if (selfStamina < 24 || selfRockedTimer > 0 || selfHitstun > 0) {
      ai.blitzTimer = 0;
    }
    if (ai.blitzTimer <= 0) ai.blitzCooldown = randRange(20, 34);
  } else {
    ai.blitzCooldown = Math.max(0, ai.blitzCooldown - dt);
    if (
      ai.blitzCooldown <= 0 &&
      selfHitstun <= 0 &&
      selfRockedTimer <= 0 &&
      selfStamina >= 68
    ) {
      ai.blitzTimer = 3.5;
      ai.state = 'POCKET';
      params.onBlitzStart?.();
    }
  }

  // Tactical State Machine
  ai.timer -= dt;
  if (selfRockedTimer > 0 || selfStamina < 24) {
    ai.state = 'SHELL';
  } else if (ai.blitzTimer > 0) {
    ai.state = 'POCKET';
    ai.timer = 0.2;
  } else if (ai.timer <= 0) {
    if (Math.random() < 0.35) ai.circleDir *= -1;
    if (dist > weights.idealRange + 0.45) {
      ai.state = 'FOOTSIES';
      ai.timer = randRange(0.4, 0.72);
    } else if (dist < 0.92) {
      ai.state = Math.random() < 0.58 ? 'RESET' : 'POCKET';
      ai.timer = randRange(0.32, 0.58);
    } else if (ai.state === 'RESET') {
      ai.state = 'ANGLE';
      ai.timer = randRange(0.38, 0.75);
    } else {
      ai.state = Math.random() < 0.6 ? 'POCKET' : 'ANGLE';
      ai.timer = randRange(0.36, 0.75);
    }
  }

  // Offense Decision (Takedown or Strike/Combo)
  const attackTable = useOpponentAttackTable ? OPPONENT_ATTACKS : PLAYER_ATTACKS;
  if (
    selfHitstun <= 0 &&
    selfRockedTimer <= 0 &&
    selfGuardBreakTimer <= 0 &&
    selfWindup <= 0 &&
    selfStrikeTimer <= 0 &&
    selfCooldown <= 0 &&
    !guarding &&
    ai.state !== 'RESET' &&
    ai.state !== 'SHELL'
  ) {
    const wantsLevelChange =
      ai.blitzTimer <= 0 &&
      dist <= 1.62 &&
      selfTakedownCooldown <= 0 &&
      selfStamina >= 32 &&
      ((otherGuarding &&
        otherGuardHoldDuration > 0.65 &&
        Math.random() < weights.grappleBias * 1.8) ||
        (ai.state === 'POCKET' && Math.random() < weights.grappleBias * 0.42));

    if (wantsLevelChange && otherTakedownTimer <= 0 && !takedownResolvePending) {
      params.onAttemptTakedown();
      return { x: 0, z: 0 };
    }

    if (ai.queuedCombo) {
      const comboSpec = attackTable[ai.queuedCombo];
      if (dist <= comboSpec.maxReach && selfStamina >= comboSpec.staminaCost) {
        params.onAttemptAttack(ai.queuedCombo);
      }
      ai.queuedCombo = null;
    } else if (dist <= 1.72) {
      let atkChance = weights.aggression;
      if (ai.blitzTimer > 0) atkChance = 1.0;
      if (otherGuardBroken || otherRockedTimer > 0) atkChance = 0.92;
      if (botMode === 'COUNTER_STRIKER' && otherStrikeTimer > 0) {
        atkChance = Math.max(atkChance, 0.82);
      }

      if (Math.random() < atkChance) {
        const atk = chooseTacticalStrike(dist, ai.blitzTimer > 0, weights, otherGuarding);
        if (dist <= attackTable[atk].maxReach) {
          if (params.onAttemptAttack(atk)) {
            if (atk === 'JAB' && Math.random() < weights.comboChance) {
              ai.queuedCombo =
                botMode === 'JAB_HEAVY'
                  ? Math.random() < 0.6
                    ? 'CROSS'
                    : 'LEFT HOOK'
                  : Math.random() < 0.58
                    ? 'CROSS'
                    : 'REAR KICK';
            } else if (atk === 'CROSS' && Math.random() < weights.comboChance * 0.8) {
              ai.queuedCombo = 'LEFT HOOK';
            }
          }
        }
      } else {
        params.setCooldown(randRange(0.24, 0.48));
      }
    }
  }

  // Footwork Vector
  const isBusy =
    selfHitstun > 0 ||
    selfGuardBreakTimer > 0 ||
    (ai.blitzTimer <= 0 && (selfWindup > 0 || selfStrikeTimer > 0));
  if (isBusy) return { x: 0, z: 0 };

  let vx = 0;
  let vz = 0;
  if (ai.blitzTimer > 0) {
    vx = toward.x * 2.8;
    vz = toward.z * 2.8;
  } else if (ai.state === 'FOOTSIES') {
    const appr =
      dist > weights.idealRange + 0.15 ? 1.65 : dist < weights.idealRange - 0.15 ? -0.85 : 0.2;
    vx = toward.x * appr + tangent.x * 1.1;
    vz = toward.z * appr + tangent.z * 1.1;
  } else if (ai.state === 'ANGLE') {
    const adj = dist > weights.idealRange + 0.1 ? 0.9 : dist < 1.05 ? -0.9 : 0;
    vx = toward.x * adj + tangent.x * 1.85;
    vz = toward.z * adj + tangent.z * 1.85;
  } else if (ai.state === 'POCKET') {
    const ideal = ai.blitzTimer > 0 ? 1.15 : weights.idealRange;
    const push = clamp((dist - ideal) * 2.4, -1.2, 1.65);
    vx = toward.x * push + tangent.x * 0.75;
    vz = toward.z * push + tangent.z * 0.75;
  } else if (ai.state === 'RESET') {
    vx = -toward.x * 1.55 + tangent.x * 1.25;
    vz = -toward.z * 1.55 + tangent.z * 1.25;
  } else {
    vx = -toward.x * 1.2 + tangent.x * 1.35;
    vz = -toward.z * 1.2 + tangent.z * 1.35;
  }

  if (otherWindup > 0 && dist < 1.75 && ai.state !== 'SHELL') {
    vx += tangent.x * 0.85 - toward.x * 0.65;
    vz += tangent.z * 0.85 - toward.z * 0.65;
  }

  const rad = Math.hypot(selfPos.x, selfPos.z);
  if (rad > 3.1) {
    const centerPull = (rad - 3.1) * 1.35;
    vx -= (selfPos.x / rad) * centerPull;
    vz -= (selfPos.z / rad) * centerPull;
  }

  return normalizeXZ(vx, vz);
}
