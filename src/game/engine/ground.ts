import { PALETTE } from '../constants';
import type { GroundPosition, GroundTransitionName } from '../types';

export const GROUND_POSITION_DAMAGE_MULT: Record<GroundPosition, number> = {
  STANDING: 1.0,
  CLOSED_GUARD: 0.92,
  HALF_GUARD: 1.15,
  SIDE_CONTROL: 1.24,
  MOUNT: 1.34,
  SUBMISSION: 1.0,
};

export function getGroundPositionDamageMultiplier(pos: GroundPosition): number {
  return GROUND_POSITION_DAMAGE_MULT[pos];
}

export interface GroundTransitionSpec {
  from: GroundPosition;
  to: GroundPosition;
  name: GroundTransitionName;
  duration: number;
  resetProgress: number;
  message: string;
  callout: string;
  calloutColor: string;
  crowdLevel?: number;
}

export const GROUND_ADVANCE_TRANSITIONS: Partial<Record<GroundPosition, GroundTransitionSpec>> = {
  CLOSED_GUARD: {
    from: 'CLOSED_GUARD',
    to: 'HALF_GUARD',
    name: 'GUARD_WEDGE_PASS',
    duration: 0.72,
    resetProgress: 50,
    message: 'GUARD WEDGE PASS -> HALF GUARD',
    callout: 'HALF GUARD',
    calloutColor: PALETTE.gold,
  },
  HALF_GUARD: {
    from: 'HALF_GUARD',
    to: 'SIDE_CONTROL',
    name: 'KNEE_CUT_PASS',
    duration: 0.8,
    resetProgress: 50,
    message: 'KNEE-CUT PASS -> SIDE CONTROL!',
    callout: 'SIDE CONTROL!',
    calloutColor: PALETTE.gold,
    crowdLevel: 0.55,
  },
  SIDE_CONTROL: {
    from: 'SIDE_CONTROL',
    to: 'MOUNT',
    name: 'STEP_OVER_MOUNT',
    duration: 0.82,
    resetProgress: 55,
    message: 'STEP-OVER -> FULL MOUNT!',
    callout: 'FULL MOUNT!',
    calloutColor: PALETTE.red,
    crowdLevel: 0.75,
  },
};

export const GROUND_ESCAPE_TRANSITIONS: Partial<Record<GroundPosition, GroundTransitionSpec>> = {
  MOUNT: {
    from: 'MOUNT',
    to: 'HALF_GUARD',
    name: 'UPA_BRIDGE_ESCAPE',
    duration: 0.78,
    resetProgress: 42,
    message: 'UPA BRIDGE ESCAPE -> HALF GUARD',
    callout: 'UPA ESCAPE!',
    calloutColor: '#f5f4f5',
  },
  SIDE_CONTROL: {
    from: 'SIDE_CONTROL',
    to: 'CLOSED_GUARD',
    name: 'SHRIMP_GUARD_RECOVERY',
    duration: 0.78,
    resetProgress: 40,
    message: 'SHRIMP RECOVERY -> CLOSED GUARD',
    callout: 'GUARD RECOVERED',
    calloutColor: '#f5f4f5',
  },
  HALF_GUARD: {
    from: 'HALF_GUARD',
    to: 'CLOSED_GUARD',
    name: 'KNEE_SHIELD_SHRIMP',
    duration: 0.74,
    resetProgress: 38,
    message: 'KNEE SHIELD SHRIMP -> CLOSED GUARD',
    callout: 'GUARD RECOVERED',
    calloutColor: '#f5f4f5',
  },
};

export type GroundAiAction =
  | 'SUBMISSION'
  | 'ADVANCE'
  | 'STRIKE_HEAVY'
  | 'STRIKE_LIGHT'
  | 'ESCAPE'
  | 'IDLE';

export interface GroundAiContext {
  position: GroundPosition;
  isTop: boolean;
  stamina: number;
  selfHpRatio: number;
  opponentHpRatio: number;
  opponentRocked: boolean;
  grappleChance: number;
}

/**
 * Context-aware ground AI action selector considering position, stamina,
 * HP ratio, and rocked state.
 */
export function chooseGroundAiAction(
  ctx: GroundAiContext,
  roll: number = Math.random()
): GroundAiAction {
  const { position, isTop, stamina, selfHpRatio, opponentHpRatio, opponentRocked, grappleChance } = ctx;

  if (position === 'STANDING' || position === 'SUBMISSION') {
    return 'IDLE';
  }

  // Conserve stamina when nearly gassed.
  if (stamina < 10) {
    return isTop ? 'STRIKE_LIGHT' : 'IDLE';
  }

  if (isTop) {
    // Finish a rocked or hurt opponent with heavy GnP when in a dominant spot.
    if (opponentRocked && (position === 'MOUNT' || position === 'SIDE_CONTROL')) {
      return roll < 0.72 ? 'STRIKE_HEAVY' : 'STRIKE_LIGHT';
    }

    const canSubmit = (position === 'MOUNT' || position === 'SIDE_CONTROL') && stamina >= 16;
    const subChance = canSubmit
      ? 0.24 + grappleChance * 0.36 + (opponentHpRatio < 0.45 ? 0.12 : 0)
      : 0;

    if (roll < subChance) {
      return 'SUBMISSION';
    }

    const advanceChance =
      position !== 'MOUNT' ? 0.42 + (selfHpRatio > 0.5 ? 0.05 : -0.08) : 0;
    if (roll < subChance + advanceChance) {
      return 'ADVANCE';
    }

    return roll < subChance + advanceChance + 0.24 ? 'STRIKE_HEAVY' : 'STRIKE_LIGHT';
  }

  // Bottom fighter logic: prioritize escaping when low HP or mounted.
  const canTriangle = position === 'CLOSED_GUARD' && stamina >= 16;
  const subChance = canTriangle
    ? 0.14 + grappleChance * 0.34 + (opponentHpRatio < 0.35 ? 0.08 : 0)
    : 0;

  if (roll < subChance) {
    return 'SUBMISSION';
  }

  const escapeUrgency =
    (position === 'MOUNT' ? 0.22 : position === 'SIDE_CONTROL' ? 0.12 : 0) +
    (selfHpRatio < 0.4 ? 0.15 : 0);
  const escapeChance = Math.min(0.88, 0.5 + escapeUrgency);

  return roll < subChance + escapeChance ? 'ESCAPE' : 'IDLE';
}
