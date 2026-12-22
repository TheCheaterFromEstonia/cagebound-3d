import { BotStyleMode } from '../types';

export interface StyleWeights {
  idealRange: number;
  kickBias: number;
  jabBias: number;
  grappleBias: number;
  aggression: number;
  guardChance: number;
  comboChance: number;
}

export function getStyleWeights(mode: BotStyleMode): StyleWeights {
  switch (mode) {
    case 'PRESSURE_BOXER':
      return {
        idealRange: 1.13,
        kickBias: 0.15,
        jabBias: 0.34,
        grappleBias: 0.14,
        aggression: 0.69,
        guardChance: 0.49,
        comboChance: 0.6,
      };
    case 'COUNTER_STRIKER':
      return {
        idealRange: 1.3,
        kickBias: 0.27,
        jabBias: 0.28,
        grappleBias: 0.16,
        aggression: 0.6,
        guardChance: 0.52,
        comboChance: 0.44,
      };
    case 'KICK_SPECIALIST':
      return {
        idealRange: 1.4,
        kickBias: 0.5,
        jabBias: 0.22,
        grappleBias: 0.12,
        aggression: 0.61,
        guardChance: 0.42,
        comboChance: 0.38,
      };
    case 'GRAPPLER':
      return {
        idealRange: 1.24,
        kickBias: 0.16,
        jabBias: 0.28,
        grappleBias: 0.48,
        aggression: 0.62,
        guardChance: 0.48,
        comboChance: 0.4,
      };
    case 'JAB_HEAVY':
      return {
        idealRange: 1.12,
        kickBias: 0.1,
        jabBias: 0.54,
        grappleBias: 0.12,
        aggression: 0.72,
        guardChance: 0.5,
        comboChance: 0.68,
      };
    case 'TURTLE_CHEESE':
      return {
        idealRange: 1.35,
        kickBias: 0,
        jabBias: 0,
        grappleBias: 0,
        aggression: 0,
        guardChance: 1.0,
        comboChance: 0,
      };
    default:
      return {
        idealRange: 1.26,
        kickBias: 0.24,
        jabBias: 0.3,
        grappleBias: 0.16,
        aggression: 0.62,
        guardChance: 0.47,
        comboChance: 0.46,
      };
  }
}

export function mapStyleNameToMode(styleName: string): BotStyleMode {
  const s = styleName.toLowerCase();
  if (s.includes('pressure') || s.includes('brawler')) return 'PRESSURE_BOXER';
  if (s.includes('counter')) return 'COUNTER_STRIKER';
  if (s.includes('kick')) return 'KICK_SPECIALIST';
  if (s.includes('grappler') || s.includes('submission')) return 'GRAPPLER';
  return 'BALANCED';
}


export function chooseTacticalStrike(
  distance: number,
  blitzing: boolean,
  weights: StyleWeights,
  targetGuarding: boolean,
  rng: () => number = Math.random
): import('../types').AttackName {
  const roll = rng();

  // Blitz selection takes priority over the usual guard-punish logic.
  // Otherwise a guarding target at pocket range forces hooks every time,
  // making the blitz look like a repetitive hook-only flurry.
  if (blitzing) {
    if (distance > 1.35) return 'CROSS';
    if (roll < 0.28) return 'JAB';
    if (roll < 0.58) return 'CROSS';
    if (roll < 0.8) return 'LEFT HOOK';
    return 'RIGHT HOOK';
  }

  if (targetGuarding && distance <= 1.66) {
    if (distance > 1.35) return roll < 0.5 ? 'FRONT KICK' : 'REAR KICK';
    if (roll < 0.36) return 'LEFT HOOK';
    if (roll < 0.72) return 'RIGHT HOOK';
    return 'REAR KICK';
  }

  // Outer kicking range (1.42m - 1.68m)
  if (distance > 1.42) {
    return roll < 0.45 + weights.kickBias * 0.25 ? 'REAR KICK' : 'FRONT KICK';
  }

  // Mid range (1.24m - 1.42m): jabs, crosses, front/rear kicks
  if (distance > 1.24) {
    if (roll < weights.kickBias * 0.55) return rng() < 0.5 ? 'FRONT KICK' : 'REAR KICK';
    return roll < weights.kickBias * 0.55 + weights.jabBias ? 'JAB' : 'CROSS';
  }

  // Pocket (< 1.24m): hooks, crosses, jabs
  if (roll < weights.jabBias) return 'JAB';
  if (roll < weights.jabBias + 0.28) return 'CROSS';
  if (roll < weights.jabBias + 0.58) return 'LEFT HOOK';
  return 'RIGHT HOOK';
}
