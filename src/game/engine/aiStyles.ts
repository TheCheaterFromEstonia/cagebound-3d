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
