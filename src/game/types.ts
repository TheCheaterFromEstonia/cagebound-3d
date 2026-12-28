export type ScreenState =
  | 'MAIN_MENU'
  | 'CAREER'
  | 'SETTINGS'
  | 'BALANCE_LAB'
  | 'BENCHMARK'
  | 'FIGHT'
  | 'PAUSED'
  | 'RESULT';

export type AttackName =
  | 'JAB'
  | 'CROSS'
  | 'LEFT HOOK'
  | 'RIGHT HOOK'
  | 'FRONT KICK'
  | 'REAR KICK'
  | 'GROUND_LIGHT'
  | 'GROUND_HEAVY';

export type GroundPosition =
  | 'STANDING'
  | 'CLOSED_GUARD'
  | 'HALF_GUARD'
  | 'SIDE_CONTROL'
  | 'MOUNT'
  | 'SUBMISSION';

export type SubmissionType =
  | 'ARMBAR_MOUNT'
  | 'KIMURA_SIDE'
  | 'TRIANGLE_GUARD'
  | 'ARMBAR_BOTTOM';

export type GroundTransitionName =
  | 'NONE'
  | 'DOUBLE_LEG_SLAM'
  | 'GUARD_WEDGE_PASS'
  | 'KNEE_CUT_PASS'
  | 'STEP_OVER_MOUNT'
  | 'UPA_BRIDGE_ESCAPE'
  | 'SHRIMP_GUARD_RECOVERY'
  | 'KNEE_SHIELD_SHRIMP'
  | 'TECHNICAL_STANDUP'
  | 'SUBMISSION_ENTRY';

export type AIState =
  | 'FOOTSIES'
  | 'ANGLE'
  | 'POCKET'
  | 'RESET'
  | 'SHELL'
  | 'GROUND';

export type KOPresentationPhase = 'NONE' | 'IMPACT' | 'FALL' | 'SETTLE';

export enum KORagdollJoint {
  HEAD = 0,
  NECK = 1,
  LEAD_SHOULDER = 2,
  LEAD_ELBOW = 3,
  LEAD_WRIST = 4,
  REAR_SHOULDER = 5,
  REAR_ELBOW = 6,
  REAR_WRIST = 7,
  PELVIS = 8,
  LEAD_KNEE = 9,
  LEAD_ANKLE = 10,
  LEAD_TOE = 11,
  REAR_KNEE = 12,
  REAR_ANKLE = 13,
  REAR_TOE = 14,
}

export interface Vec2 {
  x: number;
  y: number;
}

export interface Vec3 {
  x: number;
  y: number;
  z: number;
}

export interface CareerStats {
  technique: number;
  power: number;
  conditioning: number;
}

export interface CareerProfile {
  cash: number;
  wins: number;
  losses: number;
  draws: number;
  stats: CareerStats;
  selectedPromotion: number;
  careerNews: string;
}

export interface GameSettings {
  screenShakeEnabled: boolean;
  showFps: boolean;
  showPerformanceMetrics: boolean;
  soundEnabled: boolean;
  showHitboxes: boolean;
  keyboardOnly: boolean;
  resolutionScale: number;
  shadowsEnabled: boolean;
  antialiasEnabled: boolean;
  crowdDetail: 'HIGH' | 'LOW';
}

export interface HeavyBagState {
  anchorX: number;
  anchorZ: number;
  angleX: number;
  angleZ: number;
  velX: number;
  velZ: number;
  spinAngle: number;
  spinVel: number;
  dentAmount: number;
  dentHeight: number;
  dentDirX: number;
  dentDirZ: number;
  lastImpactForce: number;
  peakImpactForce: number;
  comboHits: number;
  comboTimer: number;
  totalHits: number;
  bagHitFlash: number;
}

export interface RenderPerformanceStats {
  fps: number;
  onePercentLowFps: number;
  frameTimeMs: number;
  simStepMs: number;
  renderWidth: number;
  renderHeight: number;
  pixelRatio: number;
  drawCalls: number;
  triangles: number;
  geometries: number;
  textures: number;
  gpuRenderer: string;
  jsHeapMb: number | null;
  frameHistoryMs: number[];
}

export interface PromotionConfig {
  id: number;
  name: string;
  unlockWins: number;
  opponentName: string;
  opponentStyle: string;
  damageBonus: number;
  kickChance: number;
  attackChance: number;
  grappleChance: number;
  winPurse: number;
  lossPurse: number;
  drawPurse: number;
  story: string;
  news: string;
}

export interface ExhibitionOpponent {
  index: number;
  name: string;
  style: string;
  damageBonus: number;
  kickChance: number;
  attackChance: number;
  grappleChance: number;
}

export interface AttackSpec {
  name: AttackName;
  baseDamage: number;
  cooldown: number;
  staminaCost: number;
  postureDamage: number;
  startup: number;
  strikeDuration: number;
  recovery: number;
  maxReach: number;
  hitRadius: number;
  isHeavy: boolean;
  isKick: boolean;
  canRock: boolean;
}

export interface FighterAppearance {
  shortsColor: string;
  skinColor: string;
  hairColor: string;
  hairStyle: number;
  gloveColor: string;
}

export interface BoutStats {
  sigLanded: number;
  sigAttempted: number;
  blocks: number;
  guardBreaks: number;
  takedownsLanded: number;
  takedownsAttempted: number;
  submissions: number;
  damage: number;
  powerHits: number;
  counterHits: number;
  rocks: number;
  jabLanded: number;
}

export interface RoundScore {
  player: number;
  opponent: number;
}

export interface JudgeScorecard {
  name: string;
  playerTotal: number;
  opponentTotal: number;
  rounds: RoundScore[];
}

export interface HitParticle3D {
  x: number;
  y: number;
  z: number;
  vx: number;
  vy: number;
  vz: number;
  life: number;
  maxLife: number;
  size: number;
  color: string;
  isBlood: boolean;
}

export interface BloodStain3D {
  x: number;
  z: number;
  radius: number;
  alpha: number;
}

export interface StrikeTrail3D {
  x: number;
  y: number;
  z: number;
  alpha: number;
  color: string;
  radius: number;
}

export interface RagdollLink {
  start: KORagdollJoint;
  end: KORagdollJoint;
  length: number;
  radius: number;
}

export interface RagdollState3D {
  /** Original facing direction, retained for the detailed head mesh during ragdoll. */
  facingYaw: number;
  points: Vec3[];
  previous: Vec3[];
  radii: number[];
  links: RagdollLink[];
}

export interface BoutResultData {
  title: string;
  subtitle: string;
  isWin: boolean;
  isDraw: boolean;
  wasDecision: boolean;
  method: string;
  koByJab: boolean;
  durationSeconds: number;
  isCareerBout: boolean;
  aiVsAiMode: boolean;
  opponentName: string;
  purseEarned: number;
  judgeScorecards: JudgeScorecard[];
  playerStats: BoutStats;
  opponentStats: BoutStats;
  summaryText: string;
}

export interface HudSnapshot {
  screen: ScreenState;
  round: number;
  totalRounds: number;
  boutTime: number;
  roundBreakTimer: number;
  playerHp: number;
  opponentHp: number;
  playerStamina: number;
  playerMaxStamina: number;
  opponentStamina: number;
  opponentMaxStamina: number;
  playerGuardPosture: number;
  opponentGuardPosture: number;
  playerGuarding: boolean;
  opponentGuarding: boolean;
  playerGuardBroken: boolean;
  opponentGuardBroken: boolean;
  playerRocked: boolean;
  opponentRocked: boolean;
  opponentBlitzing: boolean;
  groundPosition: GroundPosition;
  groundTopIsPlayer: boolean;
  groundTopPostured: boolean;
  groundProgress: number;
  groundTransitionName: GroundTransitionName;
  groundTransitionProgress: number;
  groundSkillCursor: number;
  groundSkillZoneStart: number;
  groundSkillZoneWidth: number;
  groundSkillPerfectStart: number;
  groundSkillPerfectWidth: number;
  groundStallProgress: number;
  groundSubCooldown: number;
  submissionProgress: number;
  submissionAttackerIsPlayer: boolean;
  takedownDefenseActive: boolean;
  takedownDefenseMissed: boolean;
  playerName: string;
  playerSubtitle: string;
  opponentName: string;
  opponentStyle: string;
  fightMessage: string;
  calloutText: string;
  calloutColor: string;
  calloutTimer: number;
  koPhase: KOPresentationPhase;
  fps: number;
  crowdEnergy: number;
  aiVsAiMode: boolean;
  heavyBagMode: boolean;
  bagState: HeavyBagState;
  isCareerBout: boolean;
  distanceMeters: number;
}

export type BotStyleMode =
  | 'BALANCED'
  | 'PRESSURE_BOXER'
  | 'COUNTER_STRIKER'
  | 'KICK_SPECIALIST'
  | 'GRAPPLER'
  | 'JAB_HEAVY'
  | 'TURTLE_CHEESE';

export interface BalanceSimPreset {
  id: string;
  category: 'MATCHUP' | 'AUDIT';
  label: string;
  description: string;
  redMode: BotStyleMode;
  blueOpponentIndex: number;
}

export interface BalanceSimReport {
  presetId: string;
  category: 'MATCHUP' | 'AUDIT';
  presetLabel: string;
  boutCount: number;
  redWinRate: number;
  blueWinRate: number;
  drawRate: number;
  koRate: number;
  subRate: number;
  decisionRate: number;
  avgDurationSeconds: number;
  avgRedSigAccuracy: number;
  avgBlueSigAccuracy: number;
  avgGuardBreaksPerBout: number;
  avgTakedownsPerBout: number;
  jabKoCount: number;
  elapsedMs: number;
}
