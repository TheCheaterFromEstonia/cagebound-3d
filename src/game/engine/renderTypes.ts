import type { TakedownAnimRole } from '../kinematics3d';
import type {
  AttackName,
  BloodStain3D,
  BotStyleMode,
  FighterAppearance,
  GroundPosition,
  GroundTransitionName,
  HeavyBagState,
  HitParticle3D,
  KOPresentationPhase,
  RagdollState3D,
  ScreenState,
  StrikeTrail3D,
  Vec3,
} from '../types';

export interface FighterRenderState3D {
  position: Vec3;
  velocity: Vec3;
  yaw: number;
  appearance: FighterAppearance;
  isGuarding: boolean;
  guardBroken: boolean;
  windupProgress: number;
  attackExtension: number;
  groundStrikeProgress: number;
  incomingGroundStrikeProgress: number;
  incomingGroundStrikeName: AttackName;
  isKicking: boolean;
  kickExtension: number;
  attackName: AttackName;
  hitFlash: number;
  flashColor: string;
  motionPhase: number;
  faceSwelling: number;
  cutCount: number;
  rockedTimer: number;
  leanPitch: number;
  leanRoll: number;
  takedownLunge: number;
  takedownRole: TakedownAnimRole;
  takedownProgress: number;
}

export interface SimulationRenderState3D {
  screen: ScreenState;
  koPhase: KOPresentationPhase;
  koVictimIsPlayer: boolean;
  ragdoll: RagdollState3D | null;
  groundPosition: GroundPosition;
  groundTopIsPlayer: boolean;
  groundTransitionFrom: GroundPosition;
  groundTransitionTo: GroundPosition;
  groundTransitionProgress: number;
  groundTransitionName: GroundTransitionName;
  submissionAttackerIsPlayer: boolean;
  submissionProgress: number;
  heavyBagMode: boolean;
  bagState: HeavyBagState;
  player: FighterRenderState3D;
  opponent: FighterRenderState3D;
  bloodStains: BloodStain3D[];
  particles: HitParticle3D[];
  strikeTrails: StrikeTrail3D[];
  shakeStrength: number;
  shakeTimer: number;
  crowdEnergy: number;
  showHitboxes: boolean;
  impactFlashAlpha: number;
  cameraAzimuth: number;
}

export interface BoutStartOptions {
  mode: 'CAREER' | 'EXHIBITION' | 'AI_VS_AI' | 'HEAVY_BAG';
  exhibitionIndex?: number;
  redBotMode?: BotStyleMode;
}
