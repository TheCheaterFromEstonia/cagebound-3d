import {
  AttackName,
  AttackSpec,
  BalanceSimPreset,
  CareerProfile,
  ExhibitionOpponent,
  GameSettings,
  PromotionConfig,
} from './types';

export const TRAINING_COST = 50;
export const MAX_STAT_LEVEL = 10;

// 3D Octagon Dimensions (Meters, Y-up)
export const OCTAGON_RADIUS = 4.55;
export const OCTAGON_FLOOR_Y = 0.0;
export const FIGHTER_START_OFFSET = 1.65;
export const MIN_FIGHTER_SPACING = 0.72;
export const MAX_PLAYER_MOVE_SPEED = 2.65;

export const ROUND_LENGTH = 60.0;
export const ROUND_COUNT = 3;
export const ROUND_BREAK_LENGTH = 3.0;

export const KO_IMPACT_DURATION = 0.16;
export const KO_FALL_DURATION = 0.78;
export const KO_TOTAL_PRESENTATION_DURATION = 5.0;
export const KO_SETTLE_DURATION =
  KO_TOTAL_PRESENTATION_DURATION - KO_IMPACT_DURATION - KO_FALL_DURATION;
export const KO_RAGDOLL_GRAVITY = 14.5;
export const KO_RAGDOLL_SOLVER_ITERATIONS = 10;

export const MAX_HEALTH = 100.0;
export const HEALTH_REGEN_PER_SECOND = 0.11;
export const OPPONENT_MAX_STAMINA = 100.0;
export const MAX_GUARD_POSTURE = 100.0;
export const GUARD_RECOVERY_THRESHOLD = 28.0;
export const GUARD_BREAK_STUN_DURATION = 1.15;

// 3D Hurtbox Constants (Meters)
export const HEAD_LOCAL_HEIGHT = 1.65;
export const HEAD_RADIUS = 0.16;
export const TORSO_BOTTOM_Y = 0.92;
export const TORSO_TOP_Y = 1.45;
export const TORSO_RADIUS = 0.24;

export const JUDGE_NAMES = ['JUDGE 1', 'JUDGE 2', 'JUDGE 3'];
export const JUDGE_DAMAGE_WEIGHTS = [1.0, 1.08, 0.96];
export const JUDGE_VOLUME_WEIGHTS = [0.48, 0.36, 0.56];
export const JUDGE_IMPACT_WEIGHTS = [0.65, 0.82, 0.52];
export const JUDGE_COUNTER_WEIGHTS = [0.45, 0.58, 0.4];

export const SKIN_TONES = [
  '#f0c2a4',
  '#d99a76',
  '#be8066',
  '#9c5e46',
  '#6a4033',
];

export const HAIR_TONES = [
  '#1b171b',
  '#282126',
  '#4f362b',
  '#7c5439',
  '#b8925a',
];

export const SHORTS_PALETTE = [
  '#24262d',
  '#23406b',
  '#7d2530',
  '#245348',
  '#8b642a',
  '#49315e',
];

export const PROMOTIONS: PromotionConfig[] = [
  {
    id: 0,
    name: 'Harbor Fight League',
    unlockWins: 0,
    opponentName: 'Leo Varga',
    opponentStyle: 'Balanced brawler',
    damageBonus: 0.0,
    kickChance: 0.24,
    attackChance: 0.56,
    grappleChance: 0.14,
    winPurse: 180,
    lossPurse: 80,
    drawPurse: 100,
    story:
      'Small hall. Hard lesson. The local circuit is where your name starts.',
    news: 'HARBOR: A new name joins the card. The local crowd wants a show.',
  },
  {
    id: 1,
    name: 'Northstar Combat',
    unlockWins: 2,
    opponentName: 'Marek Volkov',
    opponentStyle: 'Sharp counter boxer',
    damageBonus: 0.75,
    kickChance: 0.32,
    attackChance: 0.64,
    grappleChance: 0.18,
    winPurse: 280,
    lossPurse: 120,
    drawPurse: 150,
    story:
      "Two wins got Northstar's attention. Now make the scouts remember you.",
    news: 'NORTHSTAR: Scouts want a composed prospect, not a reckless brawler.',
  },
  {
    id: 2,
    name: 'Apex Championship',
    unlockWins: 5,
    opponentName: 'Tomas Rook',
    opponentStyle: 'Championship MMA striker',
    damageBonus: 1.4,
    kickChance: 0.4,
    attackChance: 0.7,
    grappleChance: 0.24,
    winPurse: 450,
    lossPurse: 180,
    drawPurse: 225,
    story:
      'Five wins opened the Apex door. One more statement earns a title shot.',
    news: 'APEX: A contender slot is open. Make a statement.',
  },
];

export const EXHIBITION_OPPONENTS: ExhibitionOpponent[] = [
  {
    index: 0,
    name: 'Rico Santos',
    style: 'Pressure boxer',
    damageBonus: 0.0,
    kickChance: 0.16,
    attackChance: 0.66,
    grappleChance: 0.14,
  },
  {
    index: 1,
    name: 'Artem Petrov',
    style: 'Counter striker',
    damageBonus: 0.0,
    kickChance: 0.28,
    attackChance: 0.62,
    grappleChance: 0.18,
  },
  {
    index: 2,
    name: 'Caleb Stone',
    style: 'Kick-heavy martial artist',
    damageBonus: 0.0,
    kickChance: 0.54,
    attackChance: 0.64,
    grappleChance: 0.14,
  },
  {
    index: 3,
    name: 'Dante Vega',
    style: 'Submission grappler',
    damageBonus: 0.0,
    kickChance: 0.2,
    attackChance: 0.58,
    grappleChance: 0.48,
  },
];

// Canonical Strike Frame & 3D Anatomy Reach Table (exact match with kinematics3d.ts!)
export const PLAYER_ATTACKS: Record<AttackName, AttackSpec> = {
  JAB: {
    name: 'JAB',
    baseDamage: 1.9,
    cooldown: 0.42,
    staminaCost: 7.5,
    postureDamage: 9.5,
    startup: 0.13,
    strikeDuration: 0.24,
    recovery: 0.18,
    maxReach: 1.42,
    hitRadius: 0.17,
    isHeavy: false,
    isKick: false,
    canRock: false,
  },
  CROSS: {
    name: 'CROSS',
    baseDamage: 3.8,
    cooldown: 0.82,
    staminaCost: 17.5,
    postureDamage: 21.0,
    startup: 0.24,
    strikeDuration: 0.3,
    recovery: 0.3,
    maxReach: 1.5,
    hitRadius: 0.18,
    isHeavy: true,
    isKick: false,
    canRock: true,
  },
  'LEFT HOOK': {
    name: 'LEFT HOOK',
    baseDamage: 3.5,
    cooldown: 0.76,
    staminaCost: 16.0,
    postureDamage: 26.0,
    startup: 0.21,
    strikeDuration: 0.28,
    recovery: 0.26,
    maxReach: 1.28,
    hitRadius: 0.19,
    isHeavy: false,
    isKick: false,
    canRock: true,
  },
  'RIGHT HOOK': {
    name: 'RIGHT HOOK',
    baseDamage: 4.3,
    cooldown: 0.92,
    staminaCost: 20.5,
    postureDamage: 30.0,
    startup: 0.28,
    strikeDuration: 0.3,
    recovery: 0.32,
    maxReach: 1.3,
    hitRadius: 0.19,
    isHeavy: true,
    isKick: false,
    canRock: true,
  },
  'FRONT KICK': {
    name: 'FRONT KICK',
    baseDamage: 3.3,
    cooldown: 0.86,
    staminaCost: 18.5,
    postureDamage: 27.0,
    startup: 0.25,
    strikeDuration: 0.3,
    recovery: 0.32,
    maxReach: 1.62,
    hitRadius: 0.17,
    isHeavy: false,
    isKick: true,
    canRock: false,
  },
  'REAR KICK': {
    name: 'REAR KICK',
    baseDamage: 4.6,
    cooldown: 1.12,
    staminaCost: 25.0,
    postureDamage: 35.0,
    startup: 0.34,
    strikeDuration: 0.32,
    recovery: 0.4,
    maxReach: 1.68,
    hitRadius: 0.19,
    isHeavy: true,
    isKick: true,
    canRock: true,
  },
  GROUND_LIGHT: {
    name: 'GROUND_LIGHT',
    baseDamage: 2.3,
    cooldown: 0.44,
    staminaCost: 8.0,
    postureDamage: 13.0,
    startup: 0.14,
    strikeDuration: 0.2,
    recovery: 0.18,
    maxReach: 1.5,
    hitRadius: 0.16,
    isHeavy: false,
    isKick: false,
    canRock: false,
  },
  GROUND_HEAVY: {
    name: 'GROUND_HEAVY',
    baseDamage: 4.2,
    cooldown: 0.88,
    staminaCost: 17.5,
    postureDamage: 26.0,
    startup: 0.26,
    strikeDuration: 0.26,
    recovery: 0.32,
    maxReach: 1.5,
    hitRadius: 0.18,
    isHeavy: true,
    isKick: false,
    canRock: true,
  },
};

export const OPPONENT_ATTACKS: Record<AttackName, AttackSpec> = {
  JAB: { ...PLAYER_ATTACKS.JAB },
  CROSS: { ...PLAYER_ATTACKS.CROSS },
  'LEFT HOOK': { ...PLAYER_ATTACKS['LEFT HOOK'] },
  'RIGHT HOOK': { ...PLAYER_ATTACKS['RIGHT HOOK'] },
  'FRONT KICK': { ...PLAYER_ATTACKS['FRONT KICK'] },
  'REAR KICK': { ...PLAYER_ATTACKS['REAR KICK'] },
  GROUND_LIGHT: { ...PLAYER_ATTACKS.GROUND_LIGHT },
  GROUND_HEAVY: { ...PLAYER_ATTACKS.GROUND_HEAVY },
};

export const BALANCE_PRESETS: BalanceSimPreset[] = [
  {
    id: 'balanced_vs_brawler',
    category: 'MATCHUP',
    label: 'Balanced MMA vs Pressure Boxer (Rico)',
    description: 'Style parity target: ~50/50 split with clean KO, submission, and decision mix.',
    redMode: 'BALANCED',
    blueOpponentIndex: 0,
  },
  {
    id: 'boxer_vs_counter',
    category: 'MATCHUP',
    label: 'Pressure Boxer vs Counter Striker (Artem)',
    description: 'Inside pocket volume vs disciplined counter timing — target near 50/50.',
    redMode: 'PRESSURE_BOXER',
    blueOpponentIndex: 1,
  },
  {
    id: 'jab_boxer_vs_kicker',
    category: 'MATCHUP',
    label: 'Jab-Heavy Boxer vs Kick-Heavy Martial Artist (Caleb)',
    description: 'Fast jab pressure & angles vs long kicks — jab-heavy boxing stays competitive with 0 1-jab KOs.',
    redMode: 'JAB_HEAVY',
    blueOpponentIndex: 2,
  },
  {
    id: 'grappler_vs_counter',
    category: 'MATCHUP',
    label: 'Submission Grappler vs Counter Striker (Artem)',
    description: 'Tests takedowns, ground passing, escapes, and submissions vs stand-up specialist.',
    redMode: 'GRAPPLER',
    blueOpponentIndex: 1,
  },
  {
    id: 'turtle_audit',
    category: 'AUDIT',
    label: 'Exploit Audit: Passive Hold-Block Turtle vs Counter Striker',
    description: 'Verifies holding Shift infinitely without offense gets Guard Broken and loses (0% win rate).',
    redMode: 'TURTLE_CHEESE',
    blueOpponentIndex: 1,
  },
];

export const DEFAULT_CAREER: CareerProfile = {
  cash: 250,
  wins: 0,
  losses: 0,
  draws: 0,
  stats: {
    technique: 2,
    power: 2,
    conditioning: 2,
  },
  selectedPromotion: 0,
  careerNews: 'CAMP REPORT: Coaches booked your Harbor debut.',
  streak: 0,
  fans: 0,
  promoWins: [],
  titles: [],
  history: [],
};

export const DEFAULT_SETTINGS: GameSettings = {
  screenShakeEnabled: true,
  showFps: true,
  showPerformanceMetrics: false,
  soundEnabled: true,
  showHitboxes: false,
  keyboardOnly: false,
  resolutionScale: 1.0,
  shadowsEnabled: true,
  antialiasEnabled: true,
  crowdDetail: 'HIGH',
};

export const PALETTE = {
  bg: '#08090c',
  panel: '#151519',
  panelLight: '#25252a',
  accent: '#e52d3a',
  red: '#f42e3e',
  gold: '#e8c34a',
  muted: '#aaa7ac',
  text: '#f5f4f5',
  health: '#f2f2f4',
};
