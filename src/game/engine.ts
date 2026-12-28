import { audioEngine } from './audio';
import { createFighterAiState, stepStandingFighterAi, type FighterAiControllerState } from './engine/ai';
import { getStyleWeights, mapStyleNameToMode } from './engine/aiStyles';
import { stepHeavyBagSession } from './engine/heavyBag';
import { resolveOpponentStrikeHit, resolvePlayerStrikeHit } from './engine/strikes';
import { emptyStats } from './engine/stats';
import { effectiveRoundScore } from './engine/scoring';
import { countDecisionVotes } from './engine/judging';
import {
  chooseGroundAiAction,
  getGroundPositionDamageMultiplier,
  GROUND_ADVANCE_TRANSITIONS,
  GROUND_ESCAPE_TRANSITIONS,
} from './engine/ground';
import {
  spawnBloodBurst3D as spawnBloodBurstFx,
  spawnBloodStain3D as spawnBloodStainFx,
  spawnParticles3D as spawnParticlesFx,
  stepParticlesAndTrails,
} from './engine/effects';
import type { BoutStartOptions, SimulationRenderState3D } from './engine/renderTypes';
export type { BoutStartOptions, FighterRenderState3D, SimulationRenderState3D } from './engine/renderTypes';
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
} from './constants';
import {
  attackMotion,
  checkSweptStrikeHitsTarget3D,
  clamp,
  clampToOctagon,
  crossMotion,
  distXZ,
  getStrikeWorldContact3D,
  kickMotion,
  moveToward,
  normalizeXZ,
  randInt,
  randRange,
  windupEase,
} from './math';
import { createDefaultHeavyBagState } from './bagPhysics3d';
import { initializeKoRagdoll3D, updateKoRagdoll3D } from './ragdoll';
import { PoseEvalInput } from './kinematics3d';
import type { TakedownAnimRole } from './kinematics3d';
import { getHighestUnlockedPromotion, saveCareer } from './storage';
import {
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
  SubmissionType,
  Vec3,
} from './types';



export class CageboundEngine {
  public screen: ScreenState = 'MAIN_MENU';
  public career: CareerProfile;
  public settings: GameSettings;
  public headless = false;

  // Bout config
  public isCareerBout = false;
  public aiVsAiMode = false;
  public heavyBagMode = false;
  public bagState: HeavyBagState = createDefaultHeavyBagState();
  public redBotMode: BotStyleMode = 'BALANCED';
  public blueBotMode: BotStyleMode = 'BALANCED';
  public currentOpponentName = 'Rico Santos';
  public currentOpponentStyle = 'Pressure boxer';
  private opponentDamageBonus = 0;
  private opponentKickChance = 0.24;
  private opponentAttackChance = 0.62;
  private opponentGrappleChance = 0.16;

  // Player (White Corner) 3D State
  public playerPos: Vec3 = { x: -FIGHTER_START_OFFSET, y: OCTAGON_FLOOR_Y, z: 0 };
  public playerVel: Vec3 = { x: 0, y: 0, z: 0 };
  public playerYaw = Math.PI * 0.5;
  public playerHp = MAX_HEALTH;
  public playerStamina = 100;
  public playerStaminaDelay = 0;
  public playerGuardPosture = MAX_GUARD_POSTURE;
  public playerGuardHoldDuration = 0;
  public playerGuarding = false;
  public playerGuardBroken = false;
  public playerGuardBreakTimer = 0;
  public playerCooldown = 0;
  public playerRecovery = 0;
  public playerWindup = 0;
  public playerStrikeTimer = 0;
  public playerPendingAttack: AttackName = 'JAB';
  public playerPendingStartup = 0.14;
  public playerPendingDamage = 1.5;
  public playerPendingHeavy = false;
  public playerPendingIsKick = false;
  public playerPendingCanRock = false;
  public playerPendingPostureDmg = 8;
  public playerAttackHitChecked = false;
  public playerHitstun = 0;
  public playerRockedTimer = 0;
  public playerHitFlash = 0;
  public playerFlashColor = '#ffffff';
  public playerMotionPhase = 0;
  public playerFaceSwelling = 0;
  public playerCutCount = 0;
  public playerTakedownTimer = 0;
  public playerTakedownDuration = 0.5;
  public playerTakedownCooldown = 0;
  public playerSprawlTimer = 0;
  public playerSlipTimer = 0;
  public playerSlipCooldown = 0;
  private playerSlipDirX = 0;
  private playerSlipDirZ = 0;
  private prevPlayerStrikeExt = 0;
  private prevOpponentStrikeExt = 0;
  public playerAppearance: FighterAppearance = {
    shortsColor: '#24262d',
    skinColor: '#d99a76',
    hairColor: '#282126',
    hairStyle: 0,
    gloveColor: '#f6f1e7',
  };

  // Opponent (Red Corner) 3D State
  public opponentPos: Vec3 = { x: FIGHTER_START_OFFSET, y: OCTAGON_FLOOR_Y, z: 0 };
  public opponentVel: Vec3 = { x: 0, y: 0, z: 0 };
  public opponentYaw = -Math.PI * 0.5;
  public opponentHp = MAX_HEALTH;
  public opponentStamina = OPPONENT_MAX_STAMINA;
  public opponentStaminaDelay = 0;
  public opponentGuardPosture = MAX_GUARD_POSTURE;
  public opponentGuardHoldDuration = 0;
  public opponentGuarding = false;
  public opponentGuardBroken = false;
  public opponentGuardBreakTimer = 0;
  public opponentGuardTimer = 0;
  public opponentGuardCooldown = 0;
  public opponentGuardReactionTimer = 0;
  public opponentGuardTracking = false;
  public opponentGuardAttempted = false;
  public opponentCooldown = 0;
  public opponentRecovery = 0;
  public opponentWindup = 0;
  public opponentStrikeTimer = 0;
  public opponentAttackName: AttackName = 'CROSS';
  public opponentAttackStartup = 0.25;
  public opponentAttackIsKick = false;
  public opponentAttackHitChecked = false;
  public opponentHitstun = 0;
  public opponentRockedTimer = 0;
  public opponentHitFlash = 0;
  public opponentFlashColor = '#ffffff';
  public opponentMotionPhase = 0;
  public opponentFaceSwelling = 0;
  public opponentCutCount = 0;
  public opponentTakedownTimer = 0;
  public opponentTakedownDuration = 0.5;
  public opponentTakedownCooldown = 0;
  public opponentSprawlTimer = 0;
  private takedownResolvePending = false;
  private takedownAttackerIsPlayer = true;
  private takedownDefenseSkillActive = false;
  private takedownDefenseAttempted = false;
  private takedownDefenseMissed = false;
  public opponentAppearance: FighterAppearance = {
    shortsColor: '#23406b',
    skinColor: '#be8066',
    hairColor: '#282126',
    hairStyle: 1,
    gloveColor: '#e52d3a',
  };

  // Ground Game, Animated Transitions, Skill-Check & Submission State
  public groundPosition: GroundPosition = 'STANDING';
  public groundTopIsPlayer = true;
  public groundTopPostured = false;
  public groundProgress = 50;
  public groundStallTimer = 0;
  public groundActionCooldown = 0;
  private oppGroundCooldown = 0;
  private playerGroundCooldown = 0;
  private groundTurnFlip = false;
  public groundTransitionFrom: GroundPosition = 'STANDING';
  public groundTransitionTo: GroundPosition = 'STANDING';
  public groundTransitionName: GroundTransitionName = 'NONE';
  public groundTransitionTimer = 0;
  public groundTransitionDuration = 0.78;
  public groundSkillCursor = 50;
  private groundSkillDir = 1;
  public groundSkillZoneStart = 38;
  public groundSkillZoneWidth = 26;
  public submissionProgress = 0;
  public submissionAttackerIsPlayer = true;
  public submissionType: SubmissionType = 'ARMBAR_MOUNT';

  // Symmetrical AI State Machines
  private oppAi: FighterAiControllerState = createFighterAiState(1);
  private playerAi: FighterAiControllerState = createFighterAiState(-1);

  // Camera & Bout Clocks
  public cameraAzimuth = 0;
  public boutRound = 1;
  public boutTime = ROUND_LENGTH;
  public roundBreakTimer = 0;
  public boutElapsedTotal = 0;
  public fightMessage = '3 ROUNDS  /  CLEAN WORK';
  public koPhase: KOPresentationPhase = 'NONE';
  private koPhaseTimer = 0;
  private koVictimIsPlayer = false;
  private koImpactDir: Vec3 = { x: 1, y: 0, z: 0 };
  private koFaceHit = false;
  private koByJab = false;
  private ragdoll: RagdollState3D | null = null;

  // FX & Callouts
  private hitstopTimer = 0;
  private shakeTimer = 0;
  private shakeStrength = 0;
  private impactFlashAlpha = 0;
  private crowdEnergy = 0.16;
  private calloutTimer = 0;
  private calloutText = '';
  private calloutColor = '#ffffff';
  public particles: HitParticle3D[] = [];
  public bloodStains: BloodStain3D[] = [];
  public strikeTrails: StrikeTrail3D[] = [];

  // Input & 120ms Buffer
  public keysDown = new Set<string>();
  private bufferedAction: { type: 'STRIKE'; attack: AttackName } | { type: 'TAKEDOWN' } | null = null;
  private bufferedTimer = 0;

  // Judging & Stats
  public playerFightStats: BoutStats = emptyStats();
  public opponentFightStats: BoutStats = emptyStats();
  public playerRoundStats: BoutStats = emptyStats();
  public opponentRoundStats: BoutStats = emptyStats();
  public judgeScorecards: JudgeScorecard[] = [];

  // Callbacks
  public onResultReady: ((result: BoutResultData) => void) | null = null;
  public onCareerUpdate: ((career: CareerProfile) => void) | null = null;
  public fps = 60;

  constructor(career: CareerProfile, settings: GameSettings, headless = false) {
    this.career = career;
    this.settings = settings;
    this.headless = headless;
  }

  public updateSettings(settings: GameSettings): void {
    this.settings = settings;
    if (!this.headless) audioEngine.setEnabled(settings.soundEnabled);
  }

  public updateCareer(career: CareerProfile): void {
    this.career = career;
  }

  private playSfx(type: Parameters<typeof audioEngine.playSfx>[0], pitch = 1): void {
    if (this.headless) return;
    audioEngine.playSfx(type, pitch);
  }

  private playCrowd(intensity: number): void {
    if (this.headless) return;
    audioEngine.playCrowdCheer(intensity);
  }

  private getPlayerMaxStamina(): number {
    if (this.aiVsAiMode) return OPPONENT_MAX_STAMINA;
    return 100 + (this.career.stats.conditioning - 2) * 8;
  }

  private getPlayerStaminaRegen(): number {
    if (this.aiVsAiMode) return 12.5;
    return 14.0 + (this.career.stats.conditioning - 2) * 1.1;
  }

  public resetHeavyBag(): void {
    this.bagState = createDefaultHeavyBagState();
    this.playerStamina = this.getPlayerMaxStamina();
    this.fightMessage = 'BAG RESET  /  WORK COMBINATIONS & FOOTWORK';
    this.showCallout('BAG RESET', '#e8c34a');
  }

  public startBout(opts: BoutStartOptions): void {
    if (!this.headless) audioEngine.unlock();
    this.screen = 'FIGHT';
    this.isCareerBout = opts.mode === 'CAREER';
    this.aiVsAiMode = opts.mode === 'AI_VS_AI';
    this.heavyBagMode = opts.mode === 'HEAVY_BAG';
    this.bagState = createDefaultHeavyBagState();
    this.redBotMode = opts.redBotMode ?? 'BALANCED';

    if (opts.mode === 'HEAVY_BAG') {
      this.currentOpponentName = 'Ringfuel Heavy Bag';
      this.currentOpponentStyle = 'Physics Training';
      this.opponentDamageBonus = 0;
      this.opponentKickChance = 0;
      this.opponentAttackChance = 0;
      this.opponentGrappleChance = 0;
      this.blueBotMode = 'BALANCED';
    } else if (opts.mode === 'CAREER') {
      const promo = PROMOTIONS[this.career.selectedPromotion] ?? PROMOTIONS[0];
      this.currentOpponentName = promo.opponentName;
      this.currentOpponentStyle = promo.opponentStyle;
      this.opponentDamageBonus = promo.damageBonus;
      this.opponentKickChance = promo.kickChance;
      this.opponentAttackChance = promo.attackChance;
      this.opponentGrappleChance = promo.grappleChance;
      this.blueBotMode = mapStyleNameToMode(promo.opponentStyle);
    } else {
      const idx = opts.exhibitionIndex ?? randInt(0, EXHIBITION_OPPONENTS.length - 1);
      const opp = EXHIBITION_OPPONENTS[idx] ?? EXHIBITION_OPPONENTS[0];
      this.currentOpponentName = opp.name;
      this.currentOpponentStyle = opp.style;
      this.opponentDamageBonus = opp.damageBonus;
      this.opponentKickChance = opp.kickChance;
      this.opponentAttackChance = opp.attackChance;
      this.opponentGrappleChance = opp.grappleChance;
      this.blueBotMode = mapStyleNameToMode(opp.style);
    }

    this.koPhase = 'NONE';
    this.koPhaseTimer = 0;
    this.koByJab = false;
    this.ragdoll = null;
    this.playerHp = MAX_HEALTH;
    this.opponentHp = MAX_HEALTH;
    this.playerStamina = this.getPlayerMaxStamina();
    this.opponentStamina = OPPONENT_MAX_STAMINA;

    const pShortsIdx = randInt(0, SHORTS_PALETTE.length - 1);
    let oShortsIdx = randInt(0, SHORTS_PALETTE.length - 2);
    if (oShortsIdx >= pShortsIdx) oShortsIdx++;
    const pSkinIdx = randInt(0, SKIN_TONES.length - 1);
    let oSkinIdx = randInt(0, SKIN_TONES.length - 2);
    if (oSkinIdx >= pSkinIdx) oSkinIdx++;
    const pHairIdx = randInt(0, HAIR_TONES.length - 1);
    const oHairIdx = randInt(0, HAIR_TONES.length - 1);
    const pHairStyle = randInt(0, 4);
    let oHairStyle = randInt(0, 3);
    if (oHairStyle >= pHairStyle) oHairStyle++;

    this.playerAppearance = {
      shortsColor: SHORTS_PALETTE[pShortsIdx],
      skinColor: SKIN_TONES[pSkinIdx],
      hairColor: HAIR_TONES[pHairIdx],
      hairStyle: pHairStyle,
      gloveColor: '#f6f1e7',
    };
    this.opponentAppearance = {
      shortsColor: SHORTS_PALETTE[oShortsIdx],
      skinColor: SKIN_TONES[oSkinIdx],
      hairColor: HAIR_TONES[oHairIdx],
      hairStyle: oHairStyle,
      gloveColor: '#e52d3a',
    };

    this.boutRound = 1;
    this.boutTime = ROUND_LENGTH;
    this.roundBreakTimer = 0;
    this.boutElapsedTotal = 0;
    this.resetRoundState();

    this.playerFaceSwelling = 0;
    this.opponentFaceSwelling = 0;
    this.playerCutCount = 0;
    this.opponentCutCount = 0;
    this.bloodStains = [];
    this.particles = [];
    this.strikeTrails = [];
    this.playerFightStats = emptyStats();
    this.opponentFightStats = emptyStats();
    this.playerRoundStats = emptyStats();
    this.opponentRoundStats = emptyStats();
    this.judgeScorecards = JUDGE_NAMES.map((name) => ({
      name,
      playerTotal: 0,
      opponentTotal: 0,
      rounds: [],
    }));

    this.crowdEnergy = this.heavyBagMode ? 0.12 : 0.22;
    this.fightMessage = this.heavyBagMode
      ? 'HEAVY BAG GYM  /  CIRCLE & LAND COMBINATIONS'
      : this.aiVsAiMode
        ? 'AI VS AI  /  OCTAGON SHOWCASE'
        : '3 ROUNDS  /  CIRCLE & COUNTER';
    this.playSfx('bell', 1.0);
  }

  private resetRoundState(): void {
    this.playerPos = {
      x: this.heavyBagMode ? -1.18 : -FIGHTER_START_OFFSET,
      y: OCTAGON_FLOOR_Y,
      z: 0,
    };
    this.opponentPos = {
      x: this.heavyBagMode ? 0 : FIGHTER_START_OFFSET,
      y: OCTAGON_FLOOR_Y,
      z: 0,
    };
    this.playerVel = { x: 0, y: 0, z: 0 };
    this.opponentVel = { x: 0, y: 0, z: 0 };
    this.playerYaw = Math.PI * 0.5;
    this.opponentYaw = -Math.PI * 0.5;
    this.cameraAzimuth = 0;

    this.groundPosition = 'STANDING';
    this.groundTopIsPlayer = true;
    this.groundTopPostured = false;
    this.groundProgress = 50;
    this.groundStallTimer = 0;
    this.groundActionCooldown = 0;
    this.oppGroundCooldown = 0;
    this.playerGroundCooldown = 0;
    this.groundTransitionFrom = 'STANDING';
    this.groundTransitionTo = 'STANDING';
    this.groundTransitionName = 'NONE';
    this.groundTransitionTimer = 0;
    this.submissionProgress = 0;
    this.submissionType = 'ARMBAR_MOUNT';
    this.randomizeSkillZone(true);

    this.playerStaminaDelay = 0;
    this.opponentStaminaDelay = 0;
    this.playerGuardPosture = MAX_GUARD_POSTURE;
    this.opponentGuardPosture = MAX_GUARD_POSTURE;
    this.playerGuardHoldDuration = 0;
    this.opponentGuardHoldDuration = 0;
    this.playerGuarding = false;
    this.playerGuardBroken = false;
    this.playerGuardBreakTimer = 0;
    this.opponentGuarding = false;
    this.opponentGuardBroken = false;
    this.opponentGuardBreakTimer = 0;
    this.opponentGuardTimer = 0;
    this.opponentGuardCooldown = 0;
    this.opponentGuardReactionTimer = 0;
    this.opponentGuardTracking = false;
    this.opponentGuardAttempted = false;

    this.playerCooldown = 0;
    this.playerRecovery = 0;
    this.playerWindup = 0;
    this.playerStrikeTimer = 0;
    this.playerAttackHitChecked = false;
    this.playerHitstun = 0;
    this.playerRockedTimer = 0;
    this.playerHitFlash = 0;
    this.playerTakedownTimer = 0;
    this.playerTakedownCooldown = 0;
    this.playerSprawlTimer = 0;
    this.playerSlipTimer = 0;
    this.playerSlipCooldown = 0;
    this.prevPlayerStrikeExt = 0;
    this.prevOpponentStrikeExt = 0;

    this.opponentCooldown = 0.55;
    this.opponentRecovery = 0;
    this.opponentWindup = 0;
    this.opponentStrikeTimer = 0;
    this.opponentAttackName = 'CROSS';
    this.opponentAttackIsKick = false;
    this.opponentAttackHitChecked = false;
    this.opponentHitstun = 0;
    this.opponentRockedTimer = 0;
    this.opponentHitFlash = 0;
    this.opponentTakedownTimer = 0;
    this.opponentTakedownCooldown = 0;
    this.opponentSprawlTimer = 0;
    this.takedownResolvePending = false;
    this.takedownDefenseSkillActive = false;
    this.takedownDefenseAttempted = false;
    this.takedownDefenseMissed = false;

    const firstCircle = Math.random() < 0.5 ? 1 : -1;
    this.oppAi = createFighterAiState(firstCircle);
    this.playerAi = createFighterAiState(-firstCircle);

    this.hitstopTimer = 0;
    this.shakeTimer = 0;
    this.shakeStrength = 0;
    this.impactFlashAlpha = 0;
    this.calloutTimer = 0;
    this.bufferedAction = null;
    this.bufferedTimer = 0;
  }

  private randomizeSkillZone(forPlayer: boolean): void {
    const stam = forPlayer ? this.playerStamina : this.opponentStamina;
    const width = clamp(16 + (stam / 100) * 18, 16, 34);
    this.groundSkillZoneWidth = width;
    this.groundSkillZoneStart = randRange(12, 88 - width);
  }

  private isCursorInSweetSpot(): boolean {
    return (
      this.groundSkillCursor >= this.groundSkillZoneStart &&
      this.groundSkillCursor <= this.groundSkillZoneStart + this.groundSkillZoneWidth
    );
  }

  private beginNextRound(): void {
    this.koPhase = 'NONE';
    this.koPhaseTimer = 0;
    this.boutRound += 1;
    this.boutTime = ROUND_LENGTH;
    this.roundBreakTimer = ROUND_BREAK_LENGTH;

    const pMax = this.getPlayerMaxStamina();
    this.playerStamina = Math.min(pMax, this.playerStamina + pMax * 0.34);
    this.opponentStamina = Math.min(
      OPPONENT_MAX_STAMINA,
      this.opponentStamina + OPPONENT_MAX_STAMINA * 0.34
    );
    this.resetRoundState();
    this.particles = [];
    this.strikeTrails = [];
    this.playerRoundStats = emptyStats();
    this.opponentRoundStats = emptyStats();
    this.fightMessage = `ROUND ${this.boutRound}  /  CORNER BREAK`;
    this.playSfx('bell', 1.0);
  }

  public requestPlayerAttack(attackName: AttackName): void {
    if (this.screen !== 'FIGHT' || this.aiVsAiMode || this.koPhase !== 'NONE') return;
    if (!this.headless) audioEngine.unlock();

    if (this.groundPosition !== 'STANDING') {
      this.handlePlayerGroundStrikeOrPass(attackName);
      return;
    }

    if (!this.tryExecutePlayerAttack(attackName)) {
      this.bufferedAction = { type: 'STRIKE', attack: attackName };
      this.bufferedTimer = 0.12;
    }
  }

  public requestPlayerTakedown(): void {
    if (this.screen !== 'FIGHT' || this.aiVsAiMode || this.koPhase !== 'NONE') return;
    if (this.heavyBagMode) {
      this.fightMessage = 'Heavy Bag mode: practice footwork, punches, and kicks!';
      return;
    }
    if (!this.headless) audioEngine.unlock();

    if (this.groundPosition !== 'STANDING') {
      this.triggerPlayerGroundSkillCheck();
      return;
    }

    if (
      this.takedownDefenseSkillActive &&
      this.takedownResolvePending &&
      !this.takedownAttackerIsPlayer
    ) {
      this.triggerPlayerTakedownDefenseSkillCheck();
      return;
    }

    if (!this.tryExecutePlayerTakedown()) {
      this.bufferedAction = { type: 'TAKEDOWN' };
      this.bufferedTimer = 0.12;
    }
  }

  public requestPlayerSubmission(): void {
    if (this.screen !== 'FIGHT' || this.aiVsAiMode || this.koPhase !== 'NONE' || this.heavyBagMode) return;
    if (this.groundPosition === 'STANDING') return;
    if (!this.headless) audioEngine.unlock();

    if (this.groundPosition === 'SUBMISSION') {
      this.triggerPlayerGroundSkillCheck();
      return;
    }

    if (this.groundActionCooldown > 0 || this.groundTransitionTimer > 0) return;
    const canSubmit =
      (this.groundTopIsPlayer &&
        (this.groundPosition === 'MOUNT' ||
          this.groundPosition === 'SIDE_CONTROL' ||
          this.groundPosition === 'HALF_GUARD')) ||
      (!this.groundTopIsPlayer && this.groundPosition === 'CLOSED_GUARD');

    if (!canSubmit) {
      this.fightMessage = 'Advance to Half Guard, Side Control, or Mount — or lock Closed Guard!';
      return;
    }

    this.initiateSubmission(true);
  }

  public skipKoPresentation(): boolean {
    if (this.screen === 'FIGHT' && (this.koPhase === 'FALL' || this.koPhase === 'SETTLE')) {
      this.finishBout('KO / TKO', false);
      return true;
    }
    return false;
  }

  public requestPlayerSlip(): boolean {
    if (
      this.screen !== 'FIGHT' ||
      this.aiVsAiMode ||
      this.koPhase !== 'NONE' ||
      this.groundPosition !== 'STANDING' ||
      this.roundBreakTimer > 0
    ) {
      return false;
    }
    if (
      this.playerSlipCooldown > 0 ||
      this.playerHitstun > 0 ||
      this.playerGuardBreakTimer > 0 ||
      this.playerWindup > 0 ||
      this.playerStrikeTimer > 0 ||
      this.playerTakedownTimer > 0 ||
      this.playerStamina < 11
    ) {
      return false;
    }

    let inputFwd = 0;
    let inputRight = 0;
    if (this.keysDown.has('KeyW')) inputFwd += 1;
    if (this.keysDown.has('KeyS')) inputFwd -= 1;
    if (this.keysDown.has('KeyD')) inputRight += 1;
    if (this.keysDown.has('KeyA')) inputRight -= 1;

    const camForwardX = -Math.sin(this.cameraAzimuth);
    const camForwardZ = -Math.cos(this.cameraAzimuth);
    const camRightX = Math.cos(this.cameraAzimuth);
    const camRightZ = -Math.sin(this.cameraAzimuth);
    let rawX = camForwardX * inputFwd + camRightX * inputRight;
    let rawZ = camForwardZ * inputFwd + camRightZ * inputRight;
    if (inputFwd === 0 && inputRight === 0) {
      // Neutral Space performs a quick lateral slip off-line
      rawX = camRightX;
      rawZ = camRightZ;
    }
    const dir = normalizeXZ(rawX, rawZ);
    this.playerSlipDirX = dir.x;
    this.playerSlipDirZ = dir.z;
    this.playerSlipTimer = 0.22;
    this.playerSlipCooldown = 0.62;
    this.playerStamina -= 11;
    this.playerStaminaDelay = 0.5;
    this.playerGuarding = false;
    if (this.playerPendingIsKick && this.playerStrikeTimer <= 0) {
      this.playerRecovery = 0;
    }
    this.playSfx('jab', 1.38);
    this.fightMessage = 'SLIP!';
    return true;
  }

  public pause(): void {
    if (this.screen === 'FIGHT') {
      this.screen = 'PAUSED';
    }
  }

  public resume(): void {
    if (this.screen === 'PAUSED') {
      this.screen = 'FIGHT';
    }
  }

  public abortBout(): void {
    this.screen = 'MAIN_MENU';
    this.particles = [];
    this.keysDown.clear();
  }

  private isPlayerHoldingBlock(): boolean {
    return (
      !this.aiVsAiMode &&
      (this.keysDown.has('ShiftLeft') || this.keysDown.has('ShiftRight'))
    );
  }

  private tryExecutePlayerAttack(attackName: AttackName): boolean {
    if (this.roundBreakTimer > 0 || this.groundPosition !== 'STANDING') return false;
    if (!this.aiVsAiMode && this.isPlayerHoldingBlock()) {
      this.fightMessage = 'Release guard (Shift) before striking.';
      return false;
    }
    if (this.playerHitstun > 0 || this.playerGuardBreakTimer > 0) {
      if (!this.aiVsAiMode) {
        this.fightMessage =
          this.playerGuardBreakTimer > 0 ? 'Guard broken! Recover posture.' : 'Stunned! Recover first.';
      }
      return false;
    }
    if (this.playerCooldown > 0 || this.playerWindup > 0 || this.playerTakedownTimer > 0) {
      return false;
    }

    const spec = PLAYER_ATTACKS[attackName];
    if (this.playerStamina < spec.staminaCost) {
      if (!this.aiVsAiMode) this.fightMessage = "You're gassed. Circle and recover.";
      return false;
    }

    this.playerStamina -= spec.staminaCost;
    this.playerStaminaDelay = 0.65;
    this.playerCooldown = spec.cooldown;
    this.playerRecovery = spec.startup + spec.recovery;
    this.playerWindup = spec.startup;
    this.playerPendingAttack = spec.name;
    this.playerPendingDamage = spec.baseDamage;
    this.playerPendingHeavy = spec.isHeavy;
    this.playerPendingIsKick = spec.isKick;
    this.playerPendingCanRock = spec.canRock;
    this.playerPendingPostureDmg = spec.postureDamage;
    this.playerPendingStartup = spec.startup;
    this.playerAttackHitChecked = false;
    this.bufferedAction = null;
    this.bufferedTimer = 0;
    if (!this.aiVsAiMode) this.fightMessage = `${spec.name}`;

    const pitch = randRange(0.94, 1.06);
    if (spec.isKick) this.playSfx('kick', pitch);
    else if (spec.isHeavy) this.playSfx('cross', pitch);
    else this.playSfx('jab', pitch);
    return true;
  }

  private tryExecutePlayerTakedown(): boolean {
    if (this.roundBreakTimer > 0 || this.groundPosition !== 'STANDING') return false;
    if (this.playerHitstun > 0 || this.playerGuardBreakTimer > 0) return false;
    if (
      this.playerCooldown > 0 ||
      this.playerWindup > 0 ||
      this.playerTakedownTimer > 0 ||
      this.playerTakedownCooldown > 0 ||
      this.takedownResolvePending
    ) {
      return false;
    }
    if (this.playerStamina < 24) {
      if (!this.aiVsAiMode) this.fightMessage = 'Not enough stamina to shoot a takedown.';
      return false;
    }
    const dist = distXZ(this.playerPos, this.opponentPos);
    if (dist > 1.72) {
      if (!this.aiVsAiMode) this.fightMessage = 'Close distance to shoot a takedown.';
      return false;
    }

    const shootDur = this.aiVsAiMode ? 0.54 : 0.72;
    this.playerStamina -= 24;
    this.playerStaminaDelay = 0.7;
    this.playerTakedownDuration = shootDur;
    this.playerTakedownTimer = shootDur;
    this.playerTakedownCooldown = 2.8;
    this.playerCooldown = shootDur + 0.18;
    this.takedownResolvePending = true;
    this.takedownAttackerIsPlayer = true;
    this.takedownDefenseSkillActive = false;
    this.takedownDefenseAttempted = false;
    this.takedownDefenseMissed = false;
    this.playerFightStats.takedownsAttempted += 1;
    if (!this.aiVsAiMode) this.fightMessage = 'DOUBLE-LEG LEVEL CHANGE!';
    this.playSfx('takedown', randRange(0.94, 1.06));
    return true;
  }

  private tryExecuteOpponentTakedown(): void {
    const humanDefending = !this.aiVsAiMode;
    const shootDur = humanDefending ? 1.08 : 0.54;
    this.opponentStamina -= 24;
    this.opponentStaminaDelay = 0.7;
    this.opponentTakedownDuration = shootDur;
    this.opponentTakedownTimer = shootDur;
    this.opponentTakedownCooldown = 3.2;
    this.opponentCooldown = shootDur + 0.2;
    this.takedownResolvePending = true;
    this.takedownAttackerIsPlayer = false;
    this.opponentFightStats.takedownsAttempted += 1;

    if (humanDefending) {
      this.takedownDefenseSkillActive = true;
      this.takedownDefenseAttempted = false;
      this.takedownDefenseMissed = false;
      const stamRatio = clamp(this.playerStamina / Math.max(1, this.getPlayerMaxStamina()), 0, 1);
      const width = clamp(
        17 + stamRatio * 14 - (this.playerRockedTimer > 0 ? 7 : 0) + (this.playerGuarding ? 4 : 0),
        14,
        34
      );
      this.groundSkillZoneWidth = width;
      this.groundSkillZoneStart = randRange(42, 62);
      this.groundSkillCursor = 6;
      this.groundSkillDir = 1;
      this.fightMessage = 'DOUBLE-LEG INCOMING!  /  PRESS [T] IN GREEN ZONE TO STUFF!';
      this.showCallout('TAKEDOWN SHOOT!', PALETTE.gold);
    } else {
      this.takedownDefenseSkillActive = false;
    }

    this.playSfx('takedown', randRange(0.92, 1.05));
  }

  private triggerPlayerTakedownDefenseSkillCheck(): void {
    if (
      !this.takedownDefenseSkillActive ||
      this.takedownDefenseAttempted ||
      !this.takedownResolvePending ||
      this.takedownAttackerIsPlayer
    ) {
      return;
    }
    this.takedownDefenseAttempted = true;
    const stuffed =
      this.groundSkillCursor >= this.groundSkillZoneStart - 2 &&
      this.groundSkillCursor <= this.groundSkillZoneStart + this.groundSkillZoneWidth + 2;

    if (stuffed) {
      this.takedownDefenseSkillActive = false;
      this.takedownDefenseMissed = false;
      this.takedownResolvePending = false;
      this.opponentTakedownTimer = 0;
      this.playerSprawlTimer = 0.44;
      this.opponentStamina = Math.max(0, this.opponentStamina - 16);
      this.opponentStaminaDelay = 0.9;
      this.opponentCooldown = 0.68;
      this.opponentRecovery = 0.45;
      this.playSfx('block', 0.9);
      this.playSfx('matSlam', 1.28);
      this.playCrowd(0.52);
      this.triggerScreenShake(0.08);
      this.fightMessage = 'TAKEDOWN STUFFED!  /  SPRAWLED — COUNTER WINDOW OPEN!';
      this.showCallout('TAKEDOWN STUFFED!', '#4ade80');
    } else {
      this.takedownDefenseMissed = true;
      this.playerStamina = Math.max(0, this.playerStamina - 8);
      this.fightMessage = 'BAD SPRAWL TIMING!  /  BRACE FOR TAKEDOWN!';
      this.showCallout('BAD SPRAWL TIMING!', PALETTE.red);
    }
  }

  private resolveTakedownAttempt(attackerIsPlayer: boolean): void {
    const missedDefenseCheck = !attackerIsPlayer && this.takedownDefenseSkillActive;
    const badSprawl = missedDefenseCheck && this.takedownDefenseMissed;
    this.takedownResolvePending = false;
    this.takedownDefenseSkillActive = false;
    this.takedownDefenseAttempted = false;
    this.takedownDefenseMissed = false;

    const dist = distXZ(this.playerPos, this.opponentPos);
    if (dist > 1.88) {
      this.showCallout('TAKEDOWN STUFFED', PALETTE.muted);
      return;
    }
    const defGuarding = attackerIsPlayer ? this.opponentGuarding : this.playerGuarding;
    const defRocked = attackerIsPlayer ? this.opponentRockedTimer > 0 : this.playerRockedTimer > 0;
    const defBroken = attackerIsPlayer ? this.opponentGuardBroken : this.playerGuardBroken;
    const atkStam = attackerIsPlayer ? this.playerStamina : this.opponentStamina;
    const defStam = attackerIsPlayer ? this.opponentStamina : this.playerStamina;

    let chance = 0.54;
    if (defRocked || defBroken) chance += 0.34;
    if (defGuarding) chance += 0.14;
    if (atkStam > defStam + 15) chance += 0.12;
    if (badSprawl) chance += 0.28;
    else if (missedDefenseCheck) chance += 0.12;
    if (
      (attackerIsPlayer && this.opponentStrikeTimer > 0 && !this.opponentAttackIsKick) ||
      (!attackerIsPlayer && this.playerStrikeTimer > 0 && !this.playerPendingIsKick)
    ) {
      chance -= 0.18;
    }

    if (Math.random() < clamp(chance, 0.24, 0.94)) {
      if (attackerIsPlayer) {
        this.playerFightStats.takedownsLanded += 1;
        this.playerRoundStats.takedownsLanded += 1;
      } else {
        this.opponentFightStats.takedownsLanded += 1;
        this.opponentRoundStats.takedownsLanded += 1;
      }

      this.groundTopIsPlayer = attackerIsPlayer;
      this.groundProgress = 50;
      this.groundStallTimer = 0;
      this.submissionProgress = 0;
      this.randomizeSkillZone(true);
      this.playerWindup = 0;
      this.opponentWindup = 0;
      this.playerStrikeTimer = 0;
      this.opponentStrikeTimer = 0;
      this.playerGuarding = false;
      this.opponentGuarding = false;
      this.playerTakedownTimer = 0;
      this.opponentTakedownTimer = 0;

      const midX = clamp((this.playerPos.x + this.opponentPos.x) * 0.5, -3.1, 3.1);
      const midZ = clamp((this.playerPos.z + this.opponentPos.z) * 0.5, -3.1, 3.1);
      this.playerPos.x = midX;
      this.playerPos.z = midZ;
      this.opponentPos.x = midX;
      this.opponentPos.z = midZ;
      this.playerVel = { x: 0, y: 0, z: 0 };
      this.opponentVel = { x: 0, y: 0, z: 0 };

      this.groundTopPostured = false;
      this.startGroundTransition('STANDING', 'CLOSED_GUARD', 'DOUBLE_LEG_SLAM', 0.44);
      this.playSfx('matSlam', randRange(0.94, 1.06));
      this.playCrowd(0.68);
      this.triggerScreenShake(0.15);
      this.fightMessage = attackerIsPlayer
        ? 'DOUBLE-LEG SLAM!  /  TIMED T PASS · J/K GnP · G SUBMIT'
        : 'TAKEN DOWN!  /  TIME T IN GREEN ZONE TO ESCAPE!';
      this.showCallout('TAKEDOWN!', PALETTE.gold);
    } else {
      const sprawlDur = 0.34;
      if (attackerIsPlayer) {
        this.opponentSprawlTimer = sprawlDur;
        this.playerTakedownTimer = 0;
      } else {
        this.playerSprawlTimer = sprawlDur;
        this.opponentTakedownTimer = 0;
      }
      this.playSfx('block', 0.9);
      this.playSfx('matSlam', 1.28);
      this.fightMessage = 'TAKEDOWN SPRAWLED!';
      this.showCallout('SPRAWLED!', '#d1d5db');
    }
  }

  private handlePlayerGroundStrikeOrPass(attackName: AttackName): void {
    if (this.groundActionCooldown > 0) return;

    if (this.groundPosition === 'SUBMISSION') {
      this.triggerPlayerGroundSkillCheck();
      return;
    }

    if (this.groundTopIsPlayer) {
      if (attackName === 'LEFT HOOK' || attackName === 'RIGHT HOOK') {
        this.triggerPlayerGroundSkillCheck();
      } else {
        const heavy = attackName === 'CROSS' || attackName === 'REAR KICK';
        this.executeGroundStrike(true, heavy);
      }
    } else {
      // Bottom player pressing Q/E or strikes prompts timing check
      this.triggerPlayerGroundSkillCheck();
    }
  }

  private triggerPlayerGroundSkillCheck(): void {
    if (this.groundActionCooldown > 0) return;

    const hitSweetSpot = this.isCursorInSweetSpot();
    this.randomizeSkillZone(true);

    if (this.groundPosition === 'SUBMISSION') {
      this.groundActionCooldown = 0.35;
      if (hitSweetSpot) {
        if (this.submissionAttackerIsPlayer) {
          this.submissionProgress = Math.min(100, this.submissionProgress + 24);
          this.playSfx('heavyImpact', 1.15);
          this.showCallout('LOCK TIGHTENED!', PALETTE.gold);
          if (this.submissionProgress >= 100) {
            this.finishBySubmission(true);
          }
        } else {
          this.submissionProgress = Math.max(0, this.submissionProgress - 26);
          this.playSfx('block', 1.05);
          this.showCallout('DEFENDED!', '#4ade80');
          if (this.submissionProgress <= 0) {
            this.breakSubmission(true);
          }
        }
      } else {
        this.playerStamina = Math.max(0, this.playerStamina - 7);
        this.groundActionCooldown = 0.55;
        this.showCallout('BAD TIMING', PALETTE.red);
      }
      return;
    }

    if (hitSweetSpot) {
      if (this.groundTopIsPlayer) {
        this.attemptGroundAdvance(true, true);
      } else {
        this.attemptGroundEscape(true, true);
      }
    } else {
      // Missed skill check: small stamina penalty & brief stall lockout (prevents blind mashing!)
      this.playerStamina = Math.max(0, this.playerStamina - 6);
      this.groundActionCooldown = 0.55;
      this.fightMessage = 'MISSED TIMING!  /  WAIT FOR THE GREEN WINDOW';
      this.showCallout('BAD TIMING', PALETTE.red);
    }
  }

  private startGroundTransition(
    fromPos: GroundPosition,
    toPos: GroundPosition,
    name: GroundTransitionName,
    duration = 0.78
  ): void {
    this.groundTransitionFrom = fromPos;
    this.groundTransitionTo = toPos;
    this.groundTransitionName = name;
    this.groundTransitionDuration = duration;
    this.groundTransitionTimer = duration;
    this.groundPosition = toPos;
    this.groundActionCooldown = Math.max(this.groundActionCooldown, duration + 0.06);
  }

  private initiateSubmission(attackerIsPlayer: boolean): void {
    const atkStam = attackerIsPlayer ? this.playerStamina : this.opponentStamina;
    if (atkStam < 16) return;

    if (attackerIsPlayer) {
      this.playerStamina -= 16;
      this.playerStaminaDelay = 0.6;
    } else {
      this.opponentStamina -= 16;
      this.opponentStaminaDelay = 0.6;
    }

    const prevPos = this.groundPosition;
    const isTopAtk = this.groundTopIsPlayer === attackerIsPlayer;
    this.submissionType = isTopAtk
      ? prevPos === 'SIDE_CONTROL'
        ? 'KIMURA_SIDE'
        : 'ARMBAR_MOUNT'
      : Math.random() < 0.68
        ? 'TRIANGLE_GUARD'
        : 'ARMBAR_BOTTOM';
    this.submissionAttackerIsPlayer = attackerIsPlayer;
    this.submissionProgress = 42;
    this.groundStallTimer = 0;
    this.startGroundTransition(prevPos, 'SUBMISSION', 'SUBMISSION_ENTRY', 0.68);
    this.randomizeSkillZone(!attackerIsPlayer);

    this.playSfx('cross', 0.8);
    this.playCrowd(0.8);
    this.fightMessage = attackerIsPlayer
      ? 'SUBMISSION LOCKED!  /  HIT T IN ZONE TO TAP HIM!'
      : 'CAUGHT IN SUBMISSION!  /  TIME T IN ZONE TO ESCAPE!';
    const callout =
      this.submissionType === 'TRIANGLE_GUARD'
        ? 'TRIANGLE CHOKE!'
        : this.submissionType === 'KIMURA_SIDE'
          ? 'KIMURA LOCK!'
          : 'ARMBAR LOCK!';
    this.showCallout(callout, PALETTE.gold);
  }

  private breakSubmission(escaperIsPlayer: boolean): void {
    // Only flip top control when the defender escaping was on bottom (not when top escapes a bottom triangle).
    if (this.groundTopIsPlayer !== escaperIsPlayer) {
      this.groundTopIsPlayer = escaperIsPlayer;
    }
    this.groundProgress = 42;
    this.submissionProgress = 0;
    this.startGroundTransition('SUBMISSION', 'HALF_GUARD', 'SHRIMP_GUARD_RECOVERY', 0.72);
    this.fightMessage = 'SUBMISSION ESCAPED!';
    this.showCallout('ESCAPED HOLD!', '#f5f4f5');
    this.playCrowd(0.65);
  }

  private finishBySubmission(winnerIsPlayer: boolean): void {
    if (winnerIsPlayer) {
      this.playerFightStats.submissions += 1;
    } else {
      this.opponentFightStats.submissions += 1;
    }
    this.playSfx('bell', 1.0);
    this.playCrowd(1.0);
    this.showCallout('TAP OUT!', PALETTE.gold);
    this.finishBout('SUBMISSION', false, winnerIsPlayer);
  }

  private executeGroundStrike(attackerIsPlayer: boolean, heavy: boolean): void {
    const spec = heavy ? PLAYER_ATTACKS.GROUND_HEAVY : PLAYER_ATTACKS.GROUND_LIGHT;
    const atkStam = attackerIsPlayer ? this.playerStamina : this.opponentStamina;
    if (atkStam < spec.staminaCost) return;

    if (attackerIsPlayer) {
      this.playerStamina -= spec.staminaCost;
      this.playerStaminaDelay = 0.6;
      this.playerStrikeTimer = spec.strikeDuration;
      this.playerPendingAttack = spec.name;
    } else {
      this.opponentStamina -= spec.staminaCost;
      this.opponentStaminaDelay = 0.6;
      this.opponentStrikeTimer = spec.strikeDuration;
      this.opponentAttackName = spec.name;
    }

    this.groundActionCooldown = spec.cooldown;
    this.groundStallTimer = Math.max(0, this.groundStallTimer - 1.2);
    this.recordStrikeAttempt(attackerIsPlayer);

    const defGuarding = attackerIsPlayer ? this.opponentGuarding : this.playerGuarding;
    const posMult = getGroundPositionDamageMultiplier(this.groundPosition);
    let dmg = spec.baseDamage * posMult;

    if (defGuarding) {
      dmg *= 0.34;
      if (attackerIsPlayer) {
        this.opponentGuardPosture = Math.max(0, this.opponentGuardPosture - spec.postureDamage);
      } else {
        this.playerGuardPosture = Math.max(0, this.playerGuardPosture - spec.postureDamage);
      }
      this.recordBlock(!attackerIsPlayer);
      this.playSfx('block', randRange(0.95, 1.05));
    } else {
      this.recordCleanStrike(attackerIsPlayer, dmg, heavy, false, false);
      this.playSfx(heavy ? 'heavyImpact' : 'impact', randRange(0.92, 1.08));
      this.triggerScreenShake(heavy ? 0.1 : 0.05);
      this.applyFaceDamage(!attackerIsPlayer, dmg, heavy ? 0.28 : 0.12);
    }

    if (attackerIsPlayer) {
      this.opponentHp = Math.max(0, this.opponentHp - dmg);
      this.opponentHitFlash = 0.12;
      this.opponentFlashColor = defGuarding ? '#cbd5e1' : PALETTE.red;
      if (this.opponentHp <= 0) {
        this.standUpFromGround(false);
        this.startKoPresentation(false, { x: 0, y: 0, z: 1 }, true, false);
        return;
      }
    } else {
      this.playerHp = Math.max(0, this.playerHp - dmg);
      this.playerHitFlash = 0.12;
      this.playerFlashColor = defGuarding ? '#cbd5e1' : PALETTE.red;
      if (this.playerHp <= 0) {
        this.standUpFromGround(false);
        this.startKoPresentation(true, { x: 0, y: 0, z: 1 }, true, false);
        return;
      }
    }
  }

  private attemptGroundAdvance(attackerIsPlayer: boolean, instantSkillHit = false): void {
    if (this.groundActionCooldown > 0 || this.groundTransitionTimer > 0) return;
    this.groundActionCooldown = 0.56;
    this.groundStallTimer = 0;

    if (attackerIsPlayer) {
      if (this.playerStamina < 10) return;
      this.playerStamina -= 10;
      this.playerStaminaDelay = 0.55;
    } else {
      if (this.opponentStamina < 10) return;
      this.opponentStamina -= 10;
      this.opponentStaminaDelay = 0.55;
    }

    this.groundProgress = Math.min(100, this.groundProgress + (instantSkillHit ? 48 : 30));
    if (this.groundProgress >= 80) {
      const spec = GROUND_ADVANCE_TRANSITIONS[this.groundPosition];
      if (spec) {
        this.groundProgress = spec.resetProgress;
        this.groundTopPostured = spec.to !== 'CLOSED_GUARD';
        this.startGroundTransition(spec.from, spec.to, spec.name, spec.duration);
        this.fightMessage = spec.message;
        this.showCallout(spec.callout, spec.calloutColor);
        if (spec.crowdLevel !== undefined) {
          this.playCrowd(spec.crowdLevel);
        }
      } else if (this.groundPosition === 'MOUNT') {
        this.initiateSubmission(attackerIsPlayer);
      }
    }
  }

  private attemptGroundEscape(escaperIsPlayer: boolean, instantSkillHit = false): void {
    if (this.groundActionCooldown > 0 || this.groundTransitionTimer > 0) return;
    this.groundActionCooldown = 0.54;

    if (escaperIsPlayer) {
      if (this.playerStamina < 9) return;
      this.playerStamina -= 9;
      this.playerStaminaDelay = 0.5;
    } else {
      if (this.opponentStamina < 9) return;
      this.opponentStamina -= 9;
      this.opponentStaminaDelay = 0.5;
    }

    this.groundProgress = Math.max(0, this.groundProgress - (instantSkillHit ? 48 : 30));
    if (this.groundProgress <= 22) {
      const spec = GROUND_ESCAPE_TRANSITIONS[this.groundPosition];
      if (spec) {
        this.groundProgress = spec.resetProgress;
        this.groundTopPostured = spec.to !== 'CLOSED_GUARD';
        this.startGroundTransition(spec.from, spec.to, spec.name, spec.duration);
        this.fightMessage = spec.message;
        this.showCallout(spec.callout, spec.calloutColor);
      } else {
        this.standUpFromGround(true);
      }
    }
  }

  private standUpFromGround(announce: boolean): void {
    const prevPos = this.groundPosition;
    const dirX = Math.sin(this.playerYaw) || 1;
    const dirZ = Math.cos(this.playerYaw) || 0;
    const midX = (this.playerPos.x + this.opponentPos.x) * 0.5;
    const midZ = (this.playerPos.z + this.opponentPos.z) * 0.5;
    this.playerPos = { x: midX - dirX * 0.68, y: OCTAGON_FLOOR_Y, z: midZ - dirZ * 0.68 };
    this.opponentPos = { x: midX + dirX * 0.68, y: OCTAGON_FLOOR_Y, z: midZ + dirZ * 0.68 };
    clampToOctagon(this.playerPos);
    clampToOctagon(this.opponentPos);
    this.groundProgress = 50;
    this.submissionProgress = 0;
    this.groundStallTimer = 0;
    if (announce && prevPos !== 'STANDING') {
      this.startGroundTransition(prevPos, 'STANDING', 'TECHNICAL_STANDUP', 0.62);
      this.fightMessage = 'TECHNICAL STANDUP  /  BACK TO FEET!';
      this.showCallout('STAND UP!', '#f5f4f5');
    } else {
      this.groundPosition = 'STANDING';
      this.groundTransitionName = 'NONE';
      this.groundTransitionTimer = 0;
    }
  }

  public step(dt: number): void {
    if (this.screen !== 'FIGHT') return;

    if (this.shakeTimer > 0) {
      this.shakeTimer = Math.max(0, this.shakeTimer - dt);
      if (this.shakeTimer <= 0) this.shakeStrength = 0;
    }
    this.impactFlashAlpha = Math.max(0, this.impactFlashAlpha - dt * 3.5);
    this.crowdEnergy = Math.max(0.14, this.crowdEnergy - dt * 0.22);

    if (this.calloutTimer > 0) {
      this.calloutTimer = Math.max(0, this.calloutTimer - dt);
    }

    if (this.koPhase !== 'NONE') {
      this.updateKoPresentation(dt);
      this.updateParticles(dt);
      return;
    }

    if (this.hitstopTimer > 0) {
      this.hitstopTimer = Math.max(0, this.hitstopTimer - dt);
      return;
    }

    if (this.roundBreakTimer > 0) {
      this.roundBreakTimer = Math.max(0, this.roundBreakTimer - dt);
      if (this.roundBreakTimer <= 0) {
        this.fightMessage = `ROUND ${this.boutRound}  /  FIGHT!`;
        this.playSfx('bell', 1.06);
      }
      return;
    }

    if (this.heavyBagMode) {
      this.stepHeavyBag(dt);
      return;
    }

    if (this.groundTransitionTimer > 0 && this.groundPosition === 'STANDING') {
      this.groundTransitionTimer = Math.max(0, this.groundTransitionTimer - dt);
      if (this.groundTransitionTimer <= 0) {
        this.groundTransitionName = 'NONE';
      }
    }

    this.boutElapsedTotal += dt;
    this.boutTime = Math.max(0, this.boutTime - dt);
    this.playerHp = Math.min(MAX_HEALTH, this.playerHp + HEALTH_REGEN_PER_SECOND * dt);
    this.opponentHp = Math.min(MAX_HEALTH, this.opponentHp + HEALTH_REGEN_PER_SECOND * dt);

    // Ground Grappling / Submission Loop
    if (this.groundPosition !== 'STANDING') {
      this.stepGroundExchange(dt);
      if (this.screen !== 'FIGHT') return;
      this.updateParticles(dt);
      if (this.boutTime <= 0) {
        this.scoreCurrentRound();
        if (this.boutRound < ROUND_COUNT) this.beginNextRound();
        else this.finishBout('DECISION', true);
      }
      return;
    }

    // Consume 120ms input buffer
    if (this.bufferedTimer > 0) {
      this.bufferedTimer = Math.max(0, this.bufferedTimer - dt);
      if (this.bufferedAction) {
        const executed =
          this.bufferedAction.type === 'STRIKE'
            ? this.tryExecutePlayerAttack(this.bufferedAction.attack)
            : this.tryExecutePlayerTakedown();
        if (executed) this.bufferedAction = null;
      }
      if (this.bufferedTimer <= 0) this.bufferedAction = null;
    }

    const playerWasWindingUp = this.playerWindup > 0;
    const playerWasStriking = this.playerStrikeTimer > 0;
    const oppWasWindingUp = this.opponentWindup > 0;
    const oppWasStriking = this.opponentStrikeTimer > 0;

    this.playerCooldown = Math.max(0, this.playerCooldown - dt);
    this.playerRecovery = Math.max(0, this.playerRecovery - dt);
    this.playerWindup = Math.max(0, this.playerWindup - dt);
    this.playerStrikeTimer = Math.max(0, this.playerStrikeTimer - dt);
    this.playerHitstun = Math.max(0, this.playerHitstun - dt);
    this.playerRockedTimer = Math.max(0, this.playerRockedTimer - dt);
    this.playerHitFlash = Math.max(0, this.playerHitFlash - dt);
    this.playerStaminaDelay = Math.max(0, this.playerStaminaDelay - dt);
    this.playerGuardBreakTimer = Math.max(0, this.playerGuardBreakTimer - dt);
    this.playerTakedownTimer = Math.max(0, this.playerTakedownTimer - dt);
    this.playerTakedownCooldown = Math.max(0, this.playerTakedownCooldown - dt);
    this.playerSprawlTimer = Math.max(0, this.playerSprawlTimer - dt);
    this.playerSlipTimer = Math.max(0, this.playerSlipTimer - dt);
    this.playerSlipCooldown = Math.max(0, this.playerSlipCooldown - dt);

    this.opponentCooldown = Math.max(0, this.opponentCooldown - dt);
    this.opponentRecovery = Math.max(0, this.opponentRecovery - dt);
    this.opponentWindup = Math.max(0, this.opponentWindup - dt);
    this.opponentStrikeTimer = Math.max(0, this.opponentStrikeTimer - dt);
    this.opponentHitstun = Math.max(0, this.opponentHitstun - dt);
    this.opponentRockedTimer = Math.max(0, this.opponentRockedTimer - dt);
    this.opponentHitFlash = Math.max(0, this.opponentHitFlash - dt);
    this.opponentStaminaDelay = Math.max(0, this.opponentStaminaDelay - dt);
    this.opponentGuardCooldown = Math.max(0, this.opponentGuardCooldown - dt);
    this.opponentGuardBreakTimer = Math.max(0, this.opponentGuardBreakTimer - dt);
    this.opponentTakedownTimer = Math.max(0, this.opponentTakedownTimer - dt);
    this.opponentTakedownCooldown = Math.max(0, this.opponentTakedownCooldown - dt);
    this.opponentSprawlTimer = Math.max(0, this.opponentSprawlTimer - dt);

    // Sweep Takedown Sprawl Skill Check cursor while defending a live AI double-leg shoot
    if (this.takedownDefenseSkillActive) {
      this.groundSkillCursor += this.groundSkillDir * 96 * dt;
      if (this.groundSkillCursor >= 100) {
        this.groundSkillCursor = 100;
        this.groundSkillDir = -1;
      } else if (this.groundSkillCursor <= 0) {
        this.groundSkillCursor = 0;
        this.groundSkillDir = 1;
      }
    }

    // Resolve Double-Leg Takedown Shoot at shoulder-to-hip contact
    if (this.takedownResolvePending) {
      const shooterTimer = this.takedownAttackerIsPlayer
        ? this.playerTakedownTimer
        : this.opponentTakedownTimer;
      const shooterDur = Math.max(
        0.05,
        this.takedownAttackerIsPlayer ? this.playerTakedownDuration : this.opponentTakedownDuration
      );
      const progress = 1 - shooterTimer / shooterDur;
      const resolveThresh = this.takedownDefenseSkillActive ? 0.88 : 0.62;
      const lungeSpeed = this.takedownDefenseSkillActive ? 0.95 : 1.45;
      if (progress >= 0.25 && progress < resolveThresh + 0.08) {
        const dir = this.takedownAttackerIsPlayer
          ? normalizeXZ(this.opponentPos.x - this.playerPos.x, this.opponentPos.z - this.playerPos.z)
          : normalizeXZ(this.playerPos.x - this.opponentPos.x, this.playerPos.z - this.opponentPos.z);
        const shooterPos = this.takedownAttackerIsPlayer ? this.playerPos : this.opponentPos;
        shooterPos.x += dir.x * lungeSpeed * dt;
        shooterPos.z += dir.z * lungeSpeed * dt;
        clampToOctagon(shooterPos);
      }
      if (progress >= resolveThresh) {
        this.resolveTakedownAttempt(this.takedownAttackerIsPlayer);
        if (this.groundPosition !== 'STANDING') return;
      }
    }

    this.updateParticles(dt);

    // Player / Red-Bot Guard & XZ Movement
    let pMoveX = 0;
    let pMoveZ = 0;
    const whiteMaxSpeed = this.aiVsAiMode ? 2.45 : MAX_PLAYER_MOVE_SPEED;
    if (this.aiVsAiMode) {
      const aiMove = this.runWhiteCornerAi(dt);
      pMoveX = aiMove.x;
      pMoveZ = aiMove.z;
    } else {
      const wantsGuard = this.isPlayerHoldingBlock();
      // Allow holding Shift during kick recovery to transition straight into BLOCK
      if (
        wantsGuard &&
        this.playerPendingIsKick &&
        this.playerStrikeTimer <= 0 &&
        this.playerRecovery > 0 &&
        !this.playerGuardBroken &&
        this.playerGuardBreakTimer <= 0
      ) {
        this.playerRecovery = 0;
      }

      this.playerGuarding =
        wantsGuard &&
        this.playerStamina > 0 &&
        !this.playerGuardBroken &&
        this.playerRecovery <= 0 &&
        this.playerHitstun <= 0 &&
        this.playerRockedTimer <= 0 &&
        this.playerGuardBreakTimer <= 0 &&
        this.playerSlipTimer <= 0;

      let inputFwd = 0;
      let inputRight = 0;
      if (this.keysDown.has('KeyW')) inputFwd += 1;
      if (this.keysDown.has('KeyS')) inputFwd -= 1;
      if (this.keysDown.has('KeyD')) inputRight += 1;
      if (this.keysDown.has('KeyA')) inputRight -= 1;

      if (inputFwd !== 0 || inputRight !== 0) {
        const camForwardX = -Math.sin(this.cameraAzimuth);
        const camForwardZ = -Math.cos(this.cameraAzimuth);
        const camRightX = Math.cos(this.cameraAzimuth);
        const camRightZ = -Math.sin(this.cameraAzimuth);
        const rawX = camForwardX * inputFwd + camRightX * inputRight;
        const rawZ = camForwardZ * inputFwd + camRightZ * inputRight;
        const n = normalizeXZ(rawX, rawZ);
        pMoveX = n.x;
        pMoveZ = n.z;
      }
    }

    this.updateFighterStaminaAndPosture(true, dt);
    this.updateFighterStaminaAndPosture(false, dt);

    const pMoveScale =
      this.playerHitstun > 0 || this.playerGuardBreakTimer > 0
        ? 0.25
        : this.playerRockedTimer > 0
          ? 0.58
          : this.playerRecovery > 0
            ? 0.52
            : this.playerGuarding
              ? 0.65
              : 1.0;

    if (this.playerSlipTimer > 0) {
      const burst = 5.4 * (this.playerSlipTimer / 0.22);
      this.playerVel.x = this.playerSlipDirX * burst;
      this.playerVel.z = this.playerSlipDirZ * burst;
    } else {
      const pTargetVx = pMoveX * whiteMaxSpeed * pMoveScale;
      const pTargetVz = pMoveZ * whiteMaxSpeed * pMoveScale;
      const pAccel = Math.hypot(pTargetVx, pTargetVz) > 0.01 ? 11.5 : 10.5;
      this.playerVel.x = moveToward(this.playerVel.x, pTargetVx, pAccel * dt);
      this.playerVel.z = moveToward(this.playerVel.z, pTargetVz, pAccel * dt);
    }
    this.playerPos.x += this.playerVel.x * dt;
    this.playerPos.z += this.playerVel.z * dt;
    clampToOctagon(this.playerPos);
    this.playerMotionPhase += dt * (2.5 + Math.hypot(this.playerVel.x, this.playerVel.z) * 1.4);

    // Symmetrical Tactical Opponent AI
    this.runBlueCornerAi(dt, oppWasWindingUp);

    this.resolveFighterSpacing3D();
    this.updateFighterFacingAndCamera(dt);

    // Transition Player Windup -> Active Strike
    if (playerWasWindingUp && this.playerWindup <= 0 && this.playerHitstun <= 0) {
      const spec = PLAYER_ATTACKS[this.playerPendingAttack];
      this.playerStrikeTimer = spec.strikeDuration;
      this.playerStaminaDelay = 0.65;
      this.recordStrikeAttempt(true);
      this.playerAttackHitChecked = false;
      this.prevPlayerStrikeExt = 0.32;
      if (this.aiVsAiMode) {
        this.playerCooldown =
          this.playerAi.blitzTimer > 0
            ? 0.28
            : this.playerAi.queuedCombo
              ? 0.22
              : spec.isKick
                ? 0.85
                : 0.62;
      }
    }

    // Resolve Active Strike Hitboxes using swept multi-sample shared kinematics!
    const pExt = this.getPlayerStrikeExtension();
    const pLean = pExt > 0 ? 0.14 * pExt : 0;
    if (this.playerStrikeTimer > 0 && pExt > 0.22 && !this.headless) {
      const contact = getStrikeWorldContact3D(
        this.playerPos,
        this.playerYaw,
        this.playerPendingAttack,
        pExt,
        0,
        pLean
      );
      this.strikeTrails.push({
        x: contact.x,
        y: contact.y,
        z: contact.z,
        alpha: 0.42,
        color: this.playerPendingHeavy ? '#f5f4f5' : '#cbd5e1',
        radius: this.playerPendingHeavy ? 0.08 : 0.055,
      });
    }

    if (this.playerStrikeTimer > 0 && !this.playerAttackHitChecked && pExt >= 0.36) {
      const check = checkSweptStrikeHitsTarget3D(
        this.playerPos,
        this.playerYaw,
        this.playerPendingAttack,
        this.prevPlayerStrikeExt,
        pExt,
        this.opponentPos,
        this.opponentYaw,
        this.getFighterPoseSlice(false)
      );
      if (check.hit) {
        resolvePlayerStrikeHit(this.strikeHost(), check.headHit, check.contactPoint);
        if (this.screen !== 'FIGHT' || this.koPhase !== 'NONE') return;
      }
    }
    this.prevPlayerStrikeExt = this.playerStrikeTimer > 0 ? pExt : 0;

    if (playerWasStriking && this.playerStrikeTimer <= 0 && !this.playerAttackHitChecked) {
      this.playerAttackHitChecked = true;
      if (this.aiVsAiMode) {
        this.playerAi.state = 'RESET';
        this.playerAi.timer = 0.36;
      } else {
        this.fightMessage = `${this.playerPendingAttack} WHIFF`;
        this.showCallout('WHIFF', PALETTE.muted);
      }
    }

    const oExt = this.getOpponentStrikeExtension();
    const oLean = oExt > 0 ? 0.14 * oExt : 0;
    if (this.opponentStrikeTimer > 0 && oExt > 0.22 && !this.headless) {
      const contact = getStrikeWorldContact3D(
        this.opponentPos,
        this.opponentYaw,
        this.opponentAttackName,
        oExt,
        0,
        oLean
      );
      this.strikeTrails.push({
        x: contact.x,
        y: contact.y,
        z: contact.z,
        alpha: 0.42,
        color: PALETTE.accent,
        radius: 0.075,
      });
    }

    if (this.opponentStrikeTimer > 0 && !this.opponentAttackHitChecked && oExt >= 0.36) {
      const check = checkSweptStrikeHitsTarget3D(
        this.opponentPos,
        this.opponentYaw,
        this.opponentAttackName,
        this.prevOpponentStrikeExt,
        oExt,
        this.playerPos,
        this.playerYaw,
        this.getFighterPoseSlice(true)
      );
      if (check.hit) {
        if (this.playerSlipTimer > 0.04) {
          this.opponentAttackHitChecked = true;
          this.fightMessage = `SLIPPED ${this.opponentAttackName}!`;
          this.showCallout('SLIPPED!', '#4ade80');
          this.playSfx('jab', 1.48);
        } else {
          resolveOpponentStrikeHit(this.strikeHost(), check.headHit, check.contactPoint);
          if (this.screen !== 'FIGHT' || this.koPhase !== 'NONE') return;
        }
      }
    }
    this.prevOpponentStrikeExt = this.opponentStrikeTimer > 0 ? oExt : 0;

    if (oppWasStriking && this.opponentStrikeTimer <= 0 && !this.opponentAttackHitChecked) {
      this.opponentAttackHitChecked = true;
      this.oppAi.state = 'RESET';
      this.oppAi.timer = 0.36;
      if (!this.aiVsAiMode) this.fightMessage = `${this.opponentAttackName} WHIFF`;
    }

    if (this.boutTime <= 0) {
      this.scoreCurrentRound();
      if (this.boutRound < ROUND_COUNT) this.beginNextRound();
      else this.finishBout('DECISION', true);
    }
  }

  private stepHeavyBag(dt: number): void {
    const engine = this;
    stepHeavyBagSession(
      {
        get boutElapsedTotal() { return engine.boutElapsedTotal; },
        set boutElapsedTotal(v) { engine.boutElapsedTotal = v; },
        get boutTime() { return engine.boutTime; },
        set boutTime(v) { engine.boutTime = v; },
        get playerHp() { return engine.playerHp; },
        set playerHp(v) { engine.playerHp = v; },
        get playerPos() { return engine.playerPos; },
        get playerVel() { return engine.playerVel; },
        get playerYaw() { return engine.playerYaw; },
        set playerYaw(v) { engine.playerYaw = v; },
        get playerStamina() { return engine.playerStamina; },
        set playerStamina(v) { engine.playerStamina = v; },
        get playerStaminaDelay() { return engine.playerStaminaDelay; },
        set playerStaminaDelay(v) { engine.playerStaminaDelay = v; },
        get playerGuarding() { return engine.playerGuarding; },
        set playerGuarding(v) { engine.playerGuarding = v; },
        get playerGuardBroken() { return engine.playerGuardBroken; },
        get playerGuardBreakTimer() { return engine.playerGuardBreakTimer; },
        set playerGuardBreakTimer(v) { engine.playerGuardBreakTimer = v; },
        get playerCooldown() { return engine.playerCooldown; },
        set playerCooldown(v) { engine.playerCooldown = v; },
        get playerRecovery() { return engine.playerRecovery; },
        set playerRecovery(v) { engine.playerRecovery = v; },
        get playerWindup() { return engine.playerWindup; },
        set playerWindup(v) { engine.playerWindup = v; },
        get playerStrikeTimer() { return engine.playerStrikeTimer; },
        set playerStrikeTimer(v) { engine.playerStrikeTimer = v; },
        get playerPendingAttack() { return engine.playerPendingAttack; },
        get playerPendingHeavy() { return engine.playerPendingHeavy; },
        get playerPendingIsKick() { return engine.playerPendingIsKick; },
        get playerAttackHitChecked() { return engine.playerAttackHitChecked; },
        set playerAttackHitChecked(v) { engine.playerAttackHitChecked = v; },
        get playerHitstun() { return engine.playerHitstun; },
        set playerHitstun(v) { engine.playerHitstun = v; },
        get playerRockedTimer() { return engine.playerRockedTimer; },
        set playerRockedTimer(v) { engine.playerRockedTimer = v; },
        get playerHitFlash() { return engine.playerHitFlash; },
        set playerHitFlash(v) { engine.playerHitFlash = v; },
        get playerMotionPhase() { return engine.playerMotionPhase; },
        set playerMotionPhase(v) { engine.playerMotionPhase = v; },
        get cameraAzimuth() { return engine.cameraAzimuth; },
        set cameraAzimuth(v) { engine.cameraAzimuth = v; },
        get bagState() { return engine.bagState; },
        get keysDown() { return engine.keysDown; },
        get headless() { return engine.headless; },
        get strikeTrails() { return engine.strikeTrails; },
        get fightMessage() { return engine.fightMessage; },
        set fightMessage(v) { engine.fightMessage = v; },
        get bufferedTimer() { return engine.bufferedTimer; },
        set bufferedTimer(v) { engine.bufferedTimer = v; },
        get bufferedAction() { return engine.bufferedAction; },
        set bufferedAction(v) { engine.bufferedAction = v; },
        tryExecutePlayerAttack: (a) => engine.tryExecutePlayerAttack(a),
        isPlayerHoldingBlock: () => engine.isPlayerHoldingBlock(),
        updateFighterStaminaAndPosture: (isP, d) => engine.updateFighterStaminaAndPosture(isP, d),
        updateParticles: (d) => engine.updateParticles(d),
        getPlayerStrikeExtension: () => engine.getPlayerStrikeExtension(),
        triggerHitstop: (t) => { engine.hitstopTimer = t; },
        triggerScreenShake: (s) => engine.triggerScreenShake(s),
        playSfx: (type, pitch) => engine.playSfx(type, pitch),
        spawnParticles: (origin, dir, color, amount, speedScale) =>
          engine.spawnParticles3D(origin, dir, color, amount, speedScale),
        showCallout: (text, color) => engine.showCallout(text, color),
      },
      dt
    );
  }

  private stepGroundExchange(dt: number): void {
    this.groundActionCooldown = Math.max(0, this.groundActionCooldown - dt);
    this.oppGroundCooldown = Math.max(0, this.oppGroundCooldown - dt);
    this.playerGroundCooldown = Math.max(0, this.playerGroundCooldown - dt);
    this.groundStallTimer += dt;
    this.playerStrikeTimer = Math.max(0, this.playerStrikeTimer - dt);
    this.opponentStrikeTimer = Math.max(0, this.opponentStrikeTimer - dt);
    this.playerHitFlash = Math.max(0, this.playerHitFlash - dt);
    this.opponentHitFlash = Math.max(0, this.opponentHitFlash - dt);
    this.playerStaminaDelay = Math.max(0, this.playerStaminaDelay - dt);
    this.opponentStaminaDelay = Math.max(0, this.opponentStaminaDelay - dt);

    if (this.groundTransitionTimer > 0) {
      this.groundTransitionTimer = Math.max(0, this.groundTransitionTimer - dt);
      if (this.groundTransitionTimer <= 0) {
        this.groundTransitionName = 'NONE';
      }
    }

    // Sweep interactive ground timing needle
    const sweepSpeed = this.groundPosition === 'SUBMISSION' ? 148 : 112;
    this.groundSkillCursor += this.groundSkillDir * sweepSpeed * dt;
    if (this.groundSkillCursor >= 100) {
      this.groundSkillCursor = 100;
      this.groundSkillDir = -1;
    } else if (this.groundSkillCursor <= 0) {
      this.groundSkillCursor = 0;
      this.groundSkillDir = 1;
    }

    if (!this.aiVsAiMode) {
      if (this.groundTopIsPlayer) {
        this.playerGuarding = false;
        this.opponentGuarding =
          this.opponentStamina > 12 &&
          !this.opponentGuardBroken &&
          this.opponentGuardBreakTimer <= 0 &&
          Math.random() < 0.7;
      } else {
        this.playerGuarding =
          this.isPlayerHoldingBlock() &&
          this.playerStamina > 0 &&
          !this.playerGuardBroken &&
          this.playerGuardBreakTimer <= 0;
        this.opponentGuarding = false;
      }
    }

    this.updateFighterStaminaAndPosture(true, dt);
    this.updateFighterStaminaAndPosture(false, dt);

    // Submission passive struggle
    if (this.groundPosition === 'SUBMISSION') {
      const atkStam = this.submissionAttackerIsPlayer ? this.playerStamina : this.opponentStamina;
      const defStam = this.submissionAttackerIsPlayer ? this.opponentStamina : this.playerStamina;
      const netDrain = atkStam > defStam ? 2.5 : -4.5;
      this.submissionProgress = clamp(this.submissionProgress + netDrain * dt, 0, 100);

      if (this.submissionProgress >= 100) {
        this.finishBySubmission(this.submissionAttackerIsPlayer);
        return;
      }
      if (this.submissionProgress <= 0) {
        this.breakSubmission(!this.submissionAttackerIsPlayer);
        return;
      }
    }

    // Independent per-fighter ground AI timers with fair alternating turn order
    if (this.groundTransitionTimer <= 0) {
      this.oppAi.groundTimer -= dt;
      this.playerAi.groundTimer -= dt;

      const executeOppGroundAi = () => {
        if (this.groundPosition === 'SUBMISSION') {
          const blueWeight = getStyleWeights(this.blueBotMode);
          if (!this.submissionAttackerIsPlayer) {
            if (Math.random() < 0.46 + blueWeight.grappleBias * 0.45) {
              this.submissionProgress = Math.min(100, this.submissionProgress + 16);
            }
          } else if (Math.random() < 0.46 + blueWeight.guardChance * 0.32) {
            this.submissionProgress = Math.max(0, this.submissionProgress - 18);
          }
          if (this.submissionProgress >= 100) {
            this.finishBySubmission(this.submissionAttackerIsPlayer);
          } else if (this.submissionProgress <= 0) {
            this.breakSubmission(!this.submissionAttackerIsPlayer);
          }
          return;
        }
        const oppAction = chooseGroundAiAction({
          position: this.groundPosition,
          isTop: !this.groundTopIsPlayer,
          stamina: this.opponentStamina,
          selfHpRatio: this.opponentHp / MAX_HEALTH,
          opponentHpRatio: this.playerHp / MAX_HEALTH,
          opponentRocked: this.playerRockedTimer > 0,
          grappleChance: this.opponentGrappleChance,
        });
        if (oppAction === 'SUBMISSION') this.initiateSubmission(false);
        else if (oppAction === 'ADVANCE') this.attemptGroundAdvance(false);
        else if (oppAction === 'STRIKE_HEAVY') this.executeGroundStrike(false, true);
        else if (oppAction === 'STRIKE_LIGHT') this.executeGroundStrike(false, false);
        else if (oppAction === 'ESCAPE') this.attemptGroundEscape(false);
      };

      const executeRedGroundAi = () => {
        if (!this.aiVsAiMode || this.redBotMode === 'TURTLE_CHEESE') return;
        if (this.groundPosition === 'SUBMISSION') {
          const redWeight = getStyleWeights(this.redBotMode);
          if (!this.submissionAttackerIsPlayer) {
            if (Math.random() < 0.46 + redWeight.guardChance * 0.3) {
              this.submissionProgress = Math.max(0, this.submissionProgress - 18);
            }
          } else if (Math.random() < 0.46 + redWeight.grappleBias * 0.45) {
            this.submissionProgress = Math.min(100, this.submissionProgress + 16);
          }
          if (this.submissionProgress >= 100) {
            this.finishBySubmission(this.submissionAttackerIsPlayer);
          } else if (this.submissionProgress <= 0) {
            this.breakSubmission(!this.submissionAttackerIsPlayer);
          }
          return;
        }
        const rWeights = getStyleWeights(this.redBotMode);
        const redAction = chooseGroundAiAction({
          position: this.groundPosition,
          isTop: this.groundTopIsPlayer,
          stamina: this.playerStamina,
          selfHpRatio: this.playerHp / MAX_HEALTH,
          opponentHpRatio: this.opponentHp / MAX_HEALTH,
          opponentRocked: this.opponentRockedTimer > 0,
          grappleChance: rWeights.grappleBias,
        });
        if (redAction === 'SUBMISSION') this.initiateSubmission(true);
        else if (redAction === 'ADVANCE') this.attemptGroundAdvance(true);
        else if (redAction === 'STRIKE_HEAVY') this.executeGroundStrike(true, true);
        else if (redAction === 'STRIKE_LIGHT') this.executeGroundStrike(true, false);
        else if (redAction === 'ESCAPE') this.attemptGroundEscape(true);
      };

      const oppReady = this.oppAi.groundTimer <= 0 && this.oppGroundCooldown <= 0;
      const redReady =
        this.aiVsAiMode && this.playerAi.groundTimer <= 0 && this.playerGroundCooldown <= 0;

      const order: Array<'OPP' | 'RED'> = this.groundTurnFlip ? ['RED', 'OPP'] : ['OPP', 'RED'];
      this.groundTurnFlip = !this.groundTurnFlip;
      for (const actor of order) {
        if (this.screen !== 'FIGHT' || this.groundTransitionTimer > 0) break;
        if (actor === 'OPP' && oppReady) {
          this.oppAi.groundTimer = randRange(0.45, 0.85);
          this.oppGroundCooldown = 0.42;
          executeOppGroundAi();
        } else if (actor === 'RED' && redReady) {
          this.playerAi.groundTimer = randRange(0.45, 0.85);
          this.playerGroundCooldown = 0.42;
          executeRedGroundAi();
        }
      }
    }

    if (this.groundPosition !== 'SUBMISSION' && this.groundStallTimer >= 9.0) {
      this.standUpFromGround(true);
    }
  }

  private updateFighterStaminaAndPosture(isPlayer: boolean, dt: number): void {
    if (isPlayer) {
      const maxS = this.getPlayerMaxStamina();
      if (this.playerGuarding) {
        this.playerStamina = Math.max(0, this.playerStamina - 9.0 * dt);
        this.playerGuardHoldDuration += dt;
        if (this.playerGuardHoldDuration > 1.3) {
          this.playerGuardPosture = Math.max(0, this.playerGuardPosture - 11.0 * dt);
        }
        if (this.playerStamina <= 0 || this.playerGuardPosture <= 0) {
          this.triggerGuardBreak(true);
        }
      } else {
        this.playerGuardHoldDuration = 0;
        if (this.playerStaminaDelay <= 0) {
          this.playerStamina = Math.min(maxS, this.playerStamina + this.getPlayerStaminaRegen() * dt);
        }
        if (this.playerGuardBreakTimer <= 0) {
          this.playerGuardPosture = Math.min(
            MAX_GUARD_POSTURE,
            this.playerGuardPosture + 22.0 * dt
          );
          if (this.playerGuardBroken && this.playerGuardPosture >= GUARD_RECOVERY_THRESHOLD) {
            this.playerGuardBroken = false;
          }
        }
      }
    } else {
      if (this.opponentGuarding) {
        this.opponentStamina = Math.max(0, this.opponentStamina - 9.0 * dt);
        this.opponentGuardHoldDuration += dt;
        if (this.opponentGuardHoldDuration > 1.3) {
          this.opponentGuardPosture = Math.max(0, this.opponentGuardPosture - 11.0 * dt);
        }
        if (this.opponentStamina <= 0 || this.opponentGuardPosture <= 0) {
          this.triggerGuardBreak(false);
        }
      } else {
        this.opponentGuardHoldDuration = 0;
        if (this.opponentStaminaDelay <= 0) {
          this.opponentStamina = Math.min(OPPONENT_MAX_STAMINA, this.opponentStamina + 12.5 * dt);
        }
        if (this.opponentGuardBreakTimer <= 0) {
          this.opponentGuardPosture = Math.min(
            MAX_GUARD_POSTURE,
            this.opponentGuardPosture + 22.0 * dt
          );
          if (this.opponentGuardBroken && this.opponentGuardPosture >= GUARD_RECOVERY_THRESHOLD) {
            this.opponentGuardBroken = false;
          }
        }
      }
    }
  }

  private triggerGuardBreak(playerVictim: boolean): void {
    if (playerVictim) {
      this.playerGuarding = false;
      this.playerGuardBroken = true;
      this.playerGuardBreakTimer = GUARD_BREAK_STUN_DURATION;
      this.playerGuardPosture = 0;
      this.opponentFightStats.guardBreaks += 1;
      this.opponentRoundStats.guardBreaks += 1;
      this.fightMessage = 'YOUR GUARD BROKE!  /  MOVE OR RECOVER';
      this.showCallout('GUARD BROKEN!', PALETTE.red);
    } else {
      this.opponentGuarding = false;
      this.opponentGuardBroken = true;
      this.opponentGuardBreakTimer = GUARD_BREAK_STUN_DURATION;
      this.opponentGuardPosture = 0;
      this.playerFightStats.guardBreaks += 1;
      this.playerRoundStats.guardBreaks += 1;
      this.fightMessage = 'OPPONENT GUARD BROKEN!  /  PRESSURE!';
      this.showCallout('GUARD BROKEN!', PALETTE.gold);
    }
    this.playSfx('heavyImpact', 1.15);
    this.triggerScreenShake(0.11);
  }

  private runBlueCornerAi(dt: number, oppWasWindingUp: boolean): void {
    const weights = this.aiVsAiMode
      ? getStyleWeights(this.blueBotMode)
      : {
          idealRange: 1.3,
          kickBias: this.opponentKickChance,
          jabBias: 0.28,
          grappleBias: this.opponentGrappleChance,
          aggression: this.opponentAttackChance,
          guardChance: 0.48,
          comboChance: 0.45,
        };

    if (
      this.opponentHitstun <= 0 &&
      this.opponentRockedTimer <= 0 &&
      this.opponentGuardBreakTimer <= 0 &&
      oppWasWindingUp &&
      this.opponentWindup <= 0
    ) {
      const spec = OPPONENT_ATTACKS[this.opponentAttackName];
      this.opponentStrikeTimer = spec.strikeDuration;
      this.opponentStaminaDelay = 0.65;
      this.recordStrikeAttempt(false);
      this.opponentAttackHitChecked = false;
      this.prevOpponentStrikeExt = 0.32;
      this.opponentCooldown =
        this.oppAi.blitzTimer > 0
          ? 0.28
          : this.oppAi.queuedCombo
            ? 0.22
            : spec.isKick
              ? 0.85
              : 0.62;
    }

    const move = stepStandingFighterAi({
      ai: this.oppAi,
      botMode: this.blueBotMode,
      weights,
      dt,
      isWhiteCorner: false,
      selfPos: this.opponentPos,
      selfStamina: this.opponentStamina,
      selfHitstun: this.opponentHitstun,
      selfRockedTimer: this.opponentRockedTimer,
      selfGuardBreakTimer: this.opponentGuardBreakTimer,
      selfGuardBroken: this.opponentGuardBroken,
      selfGuarding: this.opponentGuarding,
      selfWindup: this.opponentWindup,
      selfStrikeTimer: this.opponentStrikeTimer,
      selfCooldown: this.opponentCooldown,
      selfTakedownCooldown: this.opponentTakedownCooldown,
      otherPos: this.playerPos,
      otherGuarding: this.playerGuarding,
      otherGuardHoldDuration: this.playerGuardHoldDuration,
      otherGuardBroken: this.playerGuardBroken,
      otherRockedTimer: this.playerRockedTimer,
      otherWindup: this.playerWindup,
      otherStrikeTimer: this.playerStrikeTimer,
      otherTakedownTimer: this.playerTakedownTimer,
      takedownResolvePending: this.takedownResolvePending,
      useOpponentAttackTable: true,
      setGuarding: (v) => {
        this.opponentGuarding = v;
      },
      setCooldown: (v) => {
        this.opponentCooldown = v;
      },
      onAttemptTakedown: () => this.tryExecuteOpponentTakedown(),
      onAttemptAttack: (chosen) => {
        const spec = OPPONENT_ATTACKS[chosen];
        if (this.opponentStamina < spec.staminaCost) return false;
        this.opponentAttackName = chosen;
        this.opponentAttackIsKick = spec.isKick;
        this.opponentStamina -= spec.staminaCost;
        this.opponentAttackStartup = spec.startup;
        this.opponentWindup = spec.startup;
        const sfx = spec.isKick ? 'kick' : chosen === 'JAB' ? 'jab' : 'cross';
        this.playSfx(sfx, randRange(0.9, 1.08));
        return true;
      },
      onBlitzStart: () => {
        if (!this.aiVsAiMode) {
          this.fightMessage = 'OPPONENT BLITZ!  /  CIRCLE OR COUNTER';
          this.showCallout('BLITZ!', PALETTE.red);
        }
      },
    });

    const maxSpd =
      this.oppAi.blitzTimer > 0 ? 2.55 : this.opponentRockedTimer > 0 ? 1.15 : 2.45;
    const oppMoveScale =
      this.opponentHitstun > 0 || this.opponentGuardBreakTimer > 0
        ? 0.25
        : this.opponentRecovery > 0
          ? 0.52
          : this.opponentGuarding
            ? 0.65
            : 1.0;
    const targetVx = move.x * maxSpd * oppMoveScale;
    const targetVz = move.z * maxSpd * oppMoveScale;
    this.opponentVel.x = moveToward(this.opponentVel.x, targetVx, 10.5 * dt);
    this.opponentVel.z = moveToward(this.opponentVel.z, targetVz, 10.5 * dt);
    this.opponentPos.x += this.opponentVel.x * dt;
    this.opponentPos.z += this.opponentVel.z * dt;
    clampToOctagon(this.opponentPos);
    this.opponentMotionPhase +=
      dt * (2.5 + Math.hypot(this.opponentVel.x, this.opponentVel.z) * 1.4);
  }

  private runWhiteCornerAi(dt: number): { x: number; z: number } {
    return stepStandingFighterAi({
      ai: this.playerAi,
      botMode: this.redBotMode,
      weights: getStyleWeights(this.redBotMode),
      dt,
      isWhiteCorner: true,
      selfPos: this.playerPos,
      selfStamina: this.playerStamina,
      selfHitstun: this.playerHitstun,
      selfRockedTimer: this.playerRockedTimer,
      selfGuardBreakTimer: this.playerGuardBreakTimer,
      selfGuardBroken: this.playerGuardBroken,
      selfGuarding: this.playerGuarding,
      selfWindup: this.playerWindup,
      selfStrikeTimer: this.playerStrikeTimer,
      selfCooldown: this.playerCooldown,
      selfTakedownCooldown: this.playerTakedownCooldown,
      otherPos: this.opponentPos,
      otherGuarding: this.opponentGuarding,
      otherGuardHoldDuration: this.opponentGuardHoldDuration,
      otherGuardBroken: this.opponentGuardBroken,
      otherRockedTimer: this.opponentRockedTimer,
      otherWindup: this.opponentWindup,
      otherStrikeTimer: this.opponentStrikeTimer,
      otherTakedownTimer: this.opponentTakedownTimer,
      takedownResolvePending: this.takedownResolvePending,
      useOpponentAttackTable: false,
      setGuarding: (v) => {
        this.playerGuarding = v;
      },
      setCooldown: (v) => {
        this.playerCooldown = v;
      },
      onAttemptTakedown: () => {
        this.tryExecutePlayerTakedown();
      },
      onAttemptAttack: (atk) => this.tryExecutePlayerAttack(atk),
    });
  }

  private resolveFighterSpacing3D(): void {
    const dx = this.opponentPos.x - this.playerPos.x;
    const dz = this.opponentPos.z - this.playerPos.z;
    const dist = Math.hypot(dx, dz);
    if (dist >= MIN_FIGHTER_SPACING) return;
    const nx = dist > 0.001 ? dx / dist : 1;
    const nz = dist > 0.001 ? dz / dist : 0;
    const overlap = (MIN_FIGHTER_SPACING - dist) * 0.5;
    this.playerPos.x -= nx * overlap;
    this.playerPos.z -= nz * overlap;
    this.opponentPos.x += nx * overlap;
    this.opponentPos.z += nz * overlap;
    clampToOctagon(this.playerPos);
    clampToOctagon(this.opponentPos);
  }

  private updateFighterFacingAndCamera(dt: number): void {
    const dx = this.opponentPos.x - this.playerPos.x;
    const dz = this.opponentPos.z - this.playerPos.z;
    if (Math.hypot(dx, dz) > 0.02) {
      this.playerYaw = Math.atan2(dx, dz);
      this.opponentYaw = Math.atan2(-dx, -dz);

      const targetAz = Math.atan2(-dz, dx);
      let diff = targetAz - this.cameraAzimuth;
      while (diff > Math.PI) diff -= Math.PI * 2;
      while (diff < -Math.PI) diff += Math.PI * 2;
      this.cameraAzimuth += diff * (1 - Math.exp(-4.2 * dt));
    }
  }

  private getPlayerStrikeExtension(): number {
    const dur = PLAYER_ATTACKS[this.playerPendingAttack].strikeDuration;
    if (this.playerPendingIsKick) {
      return kickMotion(0, this.playerPendingStartup, this.playerStrikeTimer, dur);
    }
    if (this.playerPendingAttack === 'CROSS') {
      return crossMotion(this.playerStrikeTimer, dur);
    }
    return attackMotion(this.playerStrikeTimer, dur);
  }

  private getOpponentStrikeExtension(): number {
    const dur = OPPONENT_ATTACKS[this.opponentAttackName].strikeDuration;
    if (this.opponentAttackIsKick) {
      return kickMotion(0, this.opponentAttackStartup, this.opponentStrikeTimer, dur);
    }
    if (this.opponentAttackName === 'CROSS') {
      return crossMotion(this.opponentStrikeTimer, dur);
    }
    return attackMotion(this.opponentStrikeTimer, dur);
  }

  private getFighterPoseSlice(isPlayer: boolean): Partial<PoseEvalInput> {
    if (isPlayer) {
      const windup = windupEase(this.playerWindup, this.playerPendingStartup);
      const isKicking =
        this.playerPendingIsKick && (this.playerWindup > 0 || this.playerStrikeTimer > 0);
      const attackExt = !this.playerPendingIsKick ? this.getPlayerStrikeExtension() : 0;
      const kickExt = isKicking
        ? kickMotion(
            this.playerWindup,
            this.playerPendingStartup,
            this.playerStrikeTimer,
            PLAYER_ATTACKS[this.playerPendingAttack].strikeDuration
          )
        : 0;
      const leanPitch = this.playerHitFlash > 0 ? -0.2 : attackExt > 0 ? 0.14 * attackExt : 0;
      const takedownRole: TakedownAnimRole =
        this.playerTakedownTimer > 0
          ? 'SHOOT'
          : this.playerSprawlTimer > 0
            ? 'SPRAWL'
            : this.opponentTakedownTimer > 0
              ? 'VICTIM'
              : 'NONE';
      const takedownProg =
        this.playerTakedownTimer > 0
          ? clamp(1 - this.playerTakedownTimer / Math.max(0.05, this.playerTakedownDuration), 0, 1)
          : this.playerSprawlTimer > 0
            ? clamp(1 - this.playerSprawlTimer / 0.44, 0, 1)
            : this.opponentTakedownTimer > 0
              ? clamp(
                  1 - this.opponentTakedownTimer / Math.max(0.05, this.opponentTakedownDuration),
                  0,
                  1
                )
              : 0;
      return {
        velocityX: this.playerVel.x,
        velocityZ: this.playerVel.z,
        motionPhase: this.playerMotionPhase,
        isGuarding: this.playerGuarding,
        guardBroken: this.playerGuardBroken,
        rockedTimer: this.playerRockedTimer,
        windupProgress: windup,
        attackExtension: attackExt,
        isKicking,
        kickExtension: kickExt,
        attackName: this.playerPendingAttack,
        leanPitch,
        takedownLunge: this.playerTakedownTimer > 0 ? takedownProg : 0,
        takedownRole,
        takedownProgress: takedownProg,
        timeSec: this.boutElapsedTotal,
      };
    }

    const windup = windupEase(this.opponentWindup, this.opponentAttackStartup);
    const isKicking =
      this.opponentAttackIsKick && (this.opponentWindup > 0 || this.opponentStrikeTimer > 0);
    const attackExt = !this.opponentAttackIsKick ? this.getOpponentStrikeExtension() : 0;
    const kickExt = isKicking
      ? kickMotion(
          this.opponentWindup,
          this.opponentAttackStartup,
          this.opponentStrikeTimer,
          OPPONENT_ATTACKS[this.opponentAttackName].strikeDuration
        )
      : 0;
    const leanPitch = this.opponentHitFlash > 0 ? -0.2 : attackExt > 0 ? 0.14 * attackExt : 0;
    const takedownRole: TakedownAnimRole =
      this.opponentTakedownTimer > 0
        ? 'SHOOT'
        : this.opponentSprawlTimer > 0
          ? 'SPRAWL'
          : this.playerTakedownTimer > 0
            ? 'VICTIM'
            : 'NONE';
    const takedownProg =
      this.opponentTakedownTimer > 0
        ? clamp(
            1 - this.opponentTakedownTimer / Math.max(0.05, this.opponentTakedownDuration),
            0,
            1
          )
        : this.opponentSprawlTimer > 0
          ? clamp(1 - this.opponentSprawlTimer / 0.34, 0, 1)
          : this.playerTakedownTimer > 0
            ? clamp(1 - this.playerTakedownTimer / Math.max(0.05, this.playerTakedownDuration), 0, 1)
            : 0;
    return {
      velocityX: this.opponentVel.x,
      velocityZ: this.opponentVel.z,
      motionPhase: this.opponentMotionPhase,
      isGuarding: this.opponentGuarding,
      guardBroken: this.opponentGuardBroken,
      rockedTimer: this.opponentRockedTimer,
      windupProgress: windup,
      attackExtension: attackExt,
      isKicking,
      kickExtension: kickExt,
      attackName: this.opponentAttackName,
      leanPitch,
      takedownLunge: this.opponentTakedownTimer > 0 ? takedownProg : 0,
      takedownRole,
      takedownProgress: takedownProg,
      timeSec: this.boutElapsedTotal,
    };
  }

  private strikeHost(): Parameters<typeof resolvePlayerStrikeHit>[0] {
    const engine = this;
    return {
      aiVsAiMode: engine.aiVsAiMode,
      career: engine.career,
      opponentDamageBonus: engine.opponentDamageBonus,
      get playerPos() { return engine.playerPos; },
      get playerVel() { return engine.playerVel; },
      get playerHp() { return engine.playerHp; },
      set playerHp(v) { engine.playerHp = v; },
      get playerStamina() { return engine.playerStamina; },
      set playerStamina(v) { engine.playerStamina = v; },
      get playerStaminaDelay() { return engine.playerStaminaDelay; },
      set playerStaminaDelay(v) { engine.playerStaminaDelay = v; },
      get playerGuardPosture() { return engine.playerGuardPosture; },
      set playerGuardPosture(v) { engine.playerGuardPosture = v; },
      get playerGuarding() { return engine.playerGuarding; },
      set playerGuarding(v) { engine.playerGuarding = v; },
      get playerGuardBroken() { return engine.playerGuardBroken; },
      get playerWindup() { return engine.playerWindup; },
      set playerWindup(v) { engine.playerWindup = v; },
      get playerStrikeTimer() { return engine.playerStrikeTimer; },
      set playerStrikeTimer(v) { engine.playerStrikeTimer = v; },
      get playerPendingAttack() { return engine.playerPendingAttack; },
      get playerPendingDamage() { return engine.playerPendingDamage; },
      get playerPendingHeavy() { return engine.playerPendingHeavy; },
      get playerPendingIsKick() { return engine.playerPendingIsKick; },
      get playerPendingCanRock() { return engine.playerPendingCanRock; },
      get playerPendingPostureDmg() { return engine.playerPendingPostureDmg; },
      get playerAttackHitChecked() { return engine.playerAttackHitChecked; },
      set playerAttackHitChecked(v) { engine.playerAttackHitChecked = v; },
      get playerCooldown() { return engine.playerCooldown; },
      set playerCooldown(v) { engine.playerCooldown = v; },
      get playerHitstun() { return engine.playerHitstun; },
      set playerHitstun(v) { engine.playerHitstun = v; },
      get playerRockedTimer() { return engine.playerRockedTimer; },
      set playerRockedTimer(v) { engine.playerRockedTimer = v; },
      get playerHitFlash() { return engine.playerHitFlash; },
      set playerHitFlash(v) { engine.playerHitFlash = v; },
      get playerFlashColor() { return engine.playerFlashColor; },
      set playerFlashColor(v) { engine.playerFlashColor = v; },
      get playerCutCount() { return engine.playerCutCount; },

      get opponentPos() { return engine.opponentPos; },
      get opponentVel() { return engine.opponentVel; },
      get opponentHp() { return engine.opponentHp; },
      set opponentHp(v) { engine.opponentHp = v; },
      get opponentStamina() { return engine.opponentStamina; },
      set opponentStamina(v) { engine.opponentStamina = v; },
      get opponentStaminaDelay() { return engine.opponentStaminaDelay; },
      set opponentStaminaDelay(v) { engine.opponentStaminaDelay = v; },
      get opponentGuardPosture() { return engine.opponentGuardPosture; },
      set opponentGuardPosture(v) { engine.opponentGuardPosture = v; },
      get opponentGuarding() { return engine.opponentGuarding; },
      set opponentGuarding(v) { engine.opponentGuarding = v; },
      get opponentGuardBroken() { return engine.opponentGuardBroken; },
      get opponentGuardCooldown() { return engine.opponentGuardCooldown; },
      set opponentGuardCooldown(v) { engine.opponentGuardCooldown = v; },
      get opponentWindup() { return engine.opponentWindup; },
      set opponentWindup(v) { engine.opponentWindup = v; },
      get opponentStrikeTimer() { return engine.opponentStrikeTimer; },
      set opponentStrikeTimer(v) { engine.opponentStrikeTimer = v; },
      get opponentAttackName() { return engine.opponentAttackName; },
      get opponentAttackHitChecked() { return engine.opponentAttackHitChecked; },
      set opponentAttackHitChecked(v) { engine.opponentAttackHitChecked = v; },
      get opponentCooldown() { return engine.opponentCooldown; },
      set opponentCooldown(v) { engine.opponentCooldown = v; },
      get opponentHitstun() { return engine.opponentHitstun; },
      set opponentHitstun(v) { engine.opponentHitstun = v; },
      get opponentRockedTimer() { return engine.opponentRockedTimer; },
      set opponentRockedTimer(v) { engine.opponentRockedTimer = v; },
      get opponentHitFlash() { return engine.opponentHitFlash; },
      set opponentHitFlash(v) { engine.opponentHitFlash = v; },
      get opponentFlashColor() { return engine.opponentFlashColor; },
      set opponentFlashColor(v) { engine.opponentFlashColor = v; },
      get opponentCutCount() { return engine.opponentCutCount; },

      get fightMessage() { return engine.fightMessage; },
      set fightMessage(v) { engine.fightMessage = v; },
      get crowdEnergy() { return engine.crowdEnergy; },
      set crowdEnergy(v) { engine.crowdEnergy = v; },

      recordBlock: (isP) => engine.recordBlock(isP),
      recordCleanStrike: (isP, dmg, heavy, counter, rocked, isJab) =>
        engine.recordCleanStrike(isP, dmg, heavy, counter, rocked, isJab),
      triggerGuardBreak: (v) => engine.triggerGuardBreak(v),
      applyFaceDamage: (v, d, c) => engine.applyFaceDamage(v, d, c),
      triggerHitstop: (t) => { engine.hitstopTimer = t; },
      triggerScreenShake: (s) => engine.triggerScreenShake(s),
      triggerImpactFlash: (a) => { engine.impactFlashAlpha = a; },
      playSfx: (type, pitch) => engine.playSfx(type, pitch),
      playCrowd: (intensity) => engine.playCrowd(intensity),
      spawnParticles: (origin, dir, color, amount, speedScale) =>
        engine.spawnParticles3D(origin, dir, color, amount, speedScale),
      spawnBloodBurst: (origin, dir, targetPos) =>
        engine.spawnBloodBurst3D(origin, dir, targetPos),
      showCallout: (text, color) => engine.showCallout(text, color),
      startKoPresentation: (v, dir, faceHit, byJab) =>
        engine.startKoPresentation(v, dir, faceHit, byJab),
    };
  }

  private startKoPresentation(
    victimIsPlayer: boolean,
    impactDir: Vec3,
    faceHit: boolean,
    byJab: boolean
  ): void {
    if (this.screen !== 'FIGHT' || this.koPhase !== 'NONE') return;
    this.koVictimIsPlayer = victimIsPlayer;
    this.koImpactDir = impactDir;
    this.koFaceHit = faceHit;
    this.koByJab = byJab;

    if (this.headless) {
      this.finishBout('KO / TKO', false);
      return;
    }

    this.koPhase = 'IMPACT';
    this.koPhaseTimer = 0;
    this.playerVel = { x: 0, y: 0, z: 0 };
    this.opponentVel = { x: 0, y: 0, z: 0 };
    this.playerWindup = 0;
    this.opponentWindup = 0;
    this.playerStrikeTimer = 0;
    this.opponentStrikeTimer = 0;
    this.playerAttackHitChecked = true;
    this.opponentAttackHitChecked = true;
    this.oppAi.blitzTimer = 0;
    this.playerAi.blitzTimer = 0;
    this.playerGuarding = false;
    this.opponentGuarding = false;
    this.hitstopTimer = 0;
    this.ragdoll = null;

    if (victimIsPlayer) {
      this.playerHitFlash = KO_IMPACT_DURATION;
      this.playerFlashColor = '#fff6f5';
    } else {
      this.opponentHitFlash = KO_IMPACT_DURATION;
      this.opponentFlashColor = '#fff6f5';
    }
    this.impactFlashAlpha = 0.42;
    this.triggerScreenShake(0.24);
    this.crowdEnergy = 1.0;
    this.playSfx('heavyImpact', 0.85);
    this.playCrowd(1.0);
    this.fightMessage = 'KNOCKOUT!  /  FIGHT STOPPED';
    this.showCallout('KNOCKOUT!', PALETTE.gold);
  }

  private updateKoPresentation(dt: number): void {
    this.koPhaseTimer += dt;
    if (this.koPhase === 'IMPACT') {
      if (this.koPhaseTimer >= KO_IMPACT_DURATION) {
        const victimPos = this.koVictimIsPlayer ? this.playerPos : this.opponentPos;
        const victimYaw = this.koVictimIsPlayer ? this.playerYaw : this.opponentYaw;
        this.ragdoll = initializeKoRagdoll3D(
          victimPos,
          victimYaw,
          this.koImpactDir,
          this.koFaceHit,
          dt
        );
        this.koPhase = 'FALL';
        this.koPhaseTimer = 0;
      }
    } else if (this.koPhase === 'FALL') {
      if (this.ragdoll) updateKoRagdoll3D(this.ragdoll, 'FALL', dt);
      if (this.koPhaseTimer >= KO_FALL_DURATION) {
        this.koPhase = 'SETTLE';
        this.koPhaseTimer = 0;
      }
    } else if (this.koPhase === 'SETTLE') {
      if (this.ragdoll) updateKoRagdoll3D(this.ragdoll, 'SETTLE', dt);
      if (this.koPhaseTimer >= KO_SETTLE_DURATION) {
        this.finishBout('KO / TKO', false);
      }
    }
  }

  private applyFaceDamage(playerVictim: boolean, damage: number, cutChance: number): void {
    if (playerVictim) {
      this.playerFaceSwelling = Math.min(1, this.playerFaceSwelling + 0.1 + damage * 0.01);
      if (this.playerCutCount < 3 && Math.random() < cutChance) {
        this.playerCutCount++;
        this.spawnBloodStain3D(this.playerPos);
      }
    } else {
      this.opponentFaceSwelling = Math.min(1, this.opponentFaceSwelling + 0.1 + damage * 0.01);
      if (this.opponentCutCount < 3 && Math.random() < cutChance) {
        this.opponentCutCount++;
        this.spawnBloodStain3D(this.opponentPos);
      }
    }
  }

  private spawnBloodStain3D(pos: Vec3): void {
    spawnBloodStainFx(this.bloodStains, pos, this.headless);
  }

  private spawnBloodBurst3D(origin: Vec3, dir: { x: number; z: number }, matPos: Vec3): void {
    spawnBloodBurstFx(this.particles, this.bloodStains, origin, dir, matPos, this.headless);
  }

  private spawnParticles3D(
    origin: Vec3,
    dir: { x: number; z: number },
    color: string,
    amount: number,
    speedScale: number
  ): void {
    spawnParticlesFx(this.particles, origin, dir, color, amount, speedScale, this.headless);
  }

  private updateParticles(dt: number): void {
    stepParticlesAndTrails(this.particles, this.strikeTrails, dt, this.headless);
  }

  private triggerScreenShake(strength: number): void {
    if (this.headless || !this.settings.screenShakeEnabled) return;
    this.shakeTimer = 0.14;
    this.shakeStrength = Math.max(this.shakeStrength, strength);
  }

  private showCallout(text: string, color: string): void {
    if (this.headless) return;
    this.calloutText = text;
    this.calloutColor = color;
    this.calloutTimer = 0.65;
  }

  private recordStrikeAttempt(playerAttacking: boolean): void {
    if (playerAttacking) {
      this.playerFightStats.sigAttempted++;
      this.playerRoundStats.sigAttempted++;
    } else {
      this.opponentFightStats.sigAttempted++;
      this.opponentRoundStats.sigAttempted++;
    }
  }

  private recordCleanStrike(
    playerAttacking: boolean,
    damage: number,
    isHeavy: boolean,
    wasCounter: boolean,
    causedRock: boolean,
    isJab = false
  ): void {
    const f = playerAttacking ? this.playerFightStats : this.opponentFightStats;
    const r = playerAttacking ? this.playerRoundStats : this.opponentRoundStats;
    f.sigLanded++;
    r.sigLanded++;
    f.damage += damage;
    r.damage += damage;
    if (isJab) {
      f.jabLanded++;
      r.jabLanded++;
    }
    if (isHeavy) {
      f.powerHits++;
      r.powerHits++;
    }
    if (wasCounter) {
      f.counterHits++;
      r.counterHits++;
    }
    if (causedRock) {
      f.rocks++;
      r.rocks++;
    }
  }

  private recordBlock(playerDefending: boolean): void {
    if (playerDefending) {
      this.playerFightStats.blocks++;
      this.playerRoundStats.blocks++;
    } else {
      this.opponentFightStats.blocks++;
      this.opponentRoundStats.blocks++;
    }
  }

  private scoreCurrentRound(): void {
    for (let j = 0; j < this.judgeScorecards.length; j++) {
      const pScore = effectiveRoundScore(this.playerRoundStats, j);
      const oScore = effectiveRoundScore(this.opponentRoundStats, j);
      const diff = pScore - oScore;
      const dmgDiff = this.playerRoundStats.damage - this.opponentRoundStats.damage;
      const weightedDmgDiff = dmgDiff * JUDGE_DAMAGE_WEIGHTS[j];
      let pPts = 10;
      let oPts = 10;
      if (Math.abs(diff) < 0.08) {
        pPts = 10;
        oPts = 10;
      } else if (diff > 0) {
        pPts = 10;
        oPts =
          (this.playerRoundStats.rocks > this.opponentRoundStats.rocks && diff >= 1.8) ||
          (weightedDmgDiff >= 8 && this.playerRoundStats.damage >= 14)
            ? 8
            : 9;
      } else {
        oPts = 10;
        pPts =
          (this.opponentRoundStats.rocks > this.playerRoundStats.rocks && diff <= -1.8) ||
          (weightedDmgDiff <= -8 && this.opponentRoundStats.damage >= 14)
            ? 8
            : 9;
      }
      const card = this.judgeScorecards[j];
      card.playerTotal += pPts;
      card.opponentTotal += oPts;
      card.rounds.push({ player: pPts, opponent: oPts });
    }
  }

  private getDecisionVotes(): { player: number; opponent: number; draw: number } {
    return countDecisionVotes(this.judgeScorecards);
  }

  private getDecisionLabel(playerWon: boolean): string {
    const votes = this.getDecisionVotes();
    const winVotes = playerWon ? votes.player : votes.opponent;
    const loseVotes = playerWon ? votes.opponent : votes.player;
    if (winVotes === 3) return 'UNANIMOUS DECISION';
    if (winVotes === 2 && loseVotes === 1) return 'SPLIT DECISION';
    if (winVotes === 2) return 'MAJORITY DECISION';
    return 'DRAW';
  }

  private finishBout(
    explicitMethod: 'KO / TKO' | 'SUBMISSION' | 'DECISION',
    wasDecision: boolean,
    explicitWinnerIsPlayer?: boolean
  ): void {
    if (this.screen !== 'FIGHT') return;
    this.koPhase = 'NONE';
    this.koPhaseTimer = 0;
    this.ragdoll = null;

    const votes = wasDecision ? this.getDecisionVotes() : { player: 0, opponent: 0, draw: 0 };
    const isDraw = wasDecision
      ? votes.draw >= 2 || (votes.player < 2 && votes.opponent < 2)
      : explicitWinnerIsPlayer !== undefined
        ? false
        : Math.abs(this.playerHp - this.opponentHp) < 0.01;
    const isWin =
      explicitWinnerIsPlayer !== undefined
        ? explicitWinnerIsPlayer
        : wasDecision
          ? votes.player >= 2
          : this.playerHp > this.opponentHp;
    const method =
      wasDecision && isDraw
        ? 'DRAW'
        : wasDecision
          ? this.getDecisionLabel(isWin)
          : explicitMethod;

    let title = '';
    let subtitle = '';
    let purseEarned = 0;

    if (this.isCareerBout && !this.headless) {
      const prevHighest = getHighestUnlockedPromotion(this.career.wins);
      const promo = PROMOTIONS[this.career.selectedPromotion] ?? PROMOTIONS[0];
      if (isDraw) {
        this.career.draws += 1;
        purseEarned = promo.drawPurse;
        this.career.cash += purseEarned;
        title = 'DRAW  /  BACK TO CAMP';
        subtitle = `You and ${this.currentOpponentName} fought to a draw. Purse earned: $${purseEarned}.`;
        this.career.careerNews = `DRAW: You and ${this.currentOpponentName} couldn't settle it.`;
      } else if (isWin) {
        this.career.wins += 1;
        purseEarned = promo.winPurse;
        this.career.cash += purseEarned;
        title = `VICTORY  /  ${method}`;
        subtitle = `You defeated ${this.currentOpponentName} by ${method.toLowerCase()} and earned $${purseEarned}.`;
        this.career.careerNews = `UPSET: You beat ${this.currentOpponentName} at ${promo.name}.`;
      } else {
        this.career.losses += 1;
        purseEarned = promo.lossPurse;
        this.career.cash += purseEarned;
        title = `DEFEAT  /  ${method}`;
        subtitle = `${this.currentOpponentName} won by ${method.toLowerCase()}. Show purse: $${purseEarned}.`;
        this.career.careerNews = `COMEBACK: ${this.currentOpponentName} won by ${method.toLowerCase()}.`;
      }

      const newHighest = getHighestUnlockedPromotion(this.career.wins);
      if (newHighest > prevHighest) {
        this.career.selectedPromotion = newHighest;
        this.career.careerNews = `BREAKING: ${PROMOTIONS[newHighest].name} offered you a contract!`;
      }
      saveCareer(this.career);
      this.onCareerUpdate?.({ ...this.career, stats: { ...this.career.stats } });
    } else if (this.aiVsAiMode) {
      if (isDraw) {
        title = 'AI SHOWCASE DRAW';
        subtitle = `${this.currentOpponentName} and White Corner fought to a draw.`;
      } else if (isWin) {
        title = 'AI SHOWCASE  /  WHITE CORNER WINS';
        subtitle = `White Corner defeated ${this.currentOpponentName} by ${method.toLowerCase()}.`;
      } else {
        title = 'AI SHOWCASE  /  RED CORNER WINS';
        subtitle = `${this.currentOpponentName} won by ${method.toLowerCase()}.`;
      }
    } else {
      if (isDraw) {
        title = 'EXHIBITION DRAW';
        subtitle = `You and ${this.currentOpponentName} fought to a draw.`;
      } else if (isWin) {
        title = `EXHIBITION WIN  /  ${method}`;
        subtitle = `You defeated ${this.currentOpponentName} by ${method.toLowerCase()}.`;
      } else {
        title = `EXHIBITION LOSS  /  ${method}`;
        subtitle = `${this.currentOpponentName} won by ${method.toLowerCase()}.`;
      }
    }

    this.screen = 'RESULT';
    this.onResultReady?.({
      title,
      subtitle,
      isWin,
      isDraw,
      wasDecision,
      method,
      koByJab: !wasDecision && explicitMethod !== 'SUBMISSION' && this.koByJab,
      durationSeconds: this.boutElapsedTotal,
      isCareerBout: this.isCareerBout,
      aiVsAiMode: this.aiVsAiMode,
      opponentName: this.currentOpponentName,
      purseEarned,
      judgeScorecards: this.judgeScorecards.map((c) => ({
        ...c,
        rounds: [...c.rounds],
      })),
      playerStats: { ...this.playerFightStats },
      opponentStats: { ...this.opponentFightStats },
      summaryText: subtitle,
    });
  }

  public getRenderState3D(): SimulationRenderState3D {
    const pWindup = windupEase(this.playerWindup, this.playerPendingStartup);
    const pAttackExt =
      this.playerPendingAttack === 'CROSS' && !this.playerPendingIsKick
        ? crossMotion(this.playerStrikeTimer, 0.3)
        : !this.playerPendingIsKick
          ? attackMotion(this.playerStrikeTimer, PLAYER_ATTACKS[this.playerPendingAttack].strikeDuration)
          : 0;
    const pIsKicking =
      this.playerPendingIsKick && (this.playerWindup > 0 || this.playerStrikeTimer > 0);
    const pKickExt = pIsKicking
      ? kickMotion(
          this.playerWindup,
          this.playerPendingStartup,
          this.playerStrikeTimer,
          PLAYER_ATTACKS[this.playerPendingAttack].strikeDuration
        )
      : 0;

    const oWindup = windupEase(this.opponentWindup, this.opponentAttackStartup);
    const oAttackExt = !this.opponentAttackIsKick ? this.getOpponentStrikeExtension() : 0;
    const oIsKicking =
      this.opponentAttackIsKick && (this.opponentWindup > 0 || this.opponentStrikeTimer > 0);
    const oKickExt = oIsKicking
      ? kickMotion(
          this.opponentWindup,
          this.opponentAttackStartup,
          this.opponentStrikeTimer,
          OPPONENT_ATTACKS[this.opponentAttackName].strikeDuration
        )
      : 0;

    const pLeanPitch =
      this.playerHitFlash > 0 ? -0.2 : pAttackExt > 0 ? 0.14 * pAttackExt : 0;
    const oLeanPitch =
      this.opponentHitFlash > 0 ? -0.2 : oAttackExt > 0 ? 0.14 * oAttackExt : 0;

    const transitionProgress =
      this.groundTransitionName !== 'NONE' && this.groundTransitionDuration > 0
        ? clamp(1 - this.groundTransitionTimer / this.groundTransitionDuration, 0, 1)
        : 1;

    const pTakedownRole: TakedownAnimRole =
      this.playerTakedownTimer > 0
        ? 'SHOOT'
        : this.playerSprawlTimer > 0
          ? 'SPRAWL'
          : this.opponentTakedownTimer > 0
            ? 'VICTIM'
            : 'NONE';
    const pTakedownProg =
      this.playerTakedownTimer > 0
        ? clamp(1 - this.playerTakedownTimer / Math.max(0.05, this.playerTakedownDuration), 0, 1)
        : this.playerSprawlTimer > 0
          ? clamp(1 - this.playerSprawlTimer / 0.34, 0, 1)
          : this.opponentTakedownTimer > 0
            ? clamp(
                1 - this.opponentTakedownTimer / Math.max(0.05, this.opponentTakedownDuration),
                0,
                1
              )
            : 0;

    const oTakedownRole: TakedownAnimRole =
      this.opponentTakedownTimer > 0
        ? 'SHOOT'
        : this.opponentSprawlTimer > 0
          ? 'SPRAWL'
          : this.playerTakedownTimer > 0
            ? 'VICTIM'
            : 'NONE';
    const oTakedownProg =
      this.opponentTakedownTimer > 0
        ? clamp(
            1 - this.opponentTakedownTimer / Math.max(0.05, this.opponentTakedownDuration),
            0,
            1
          )
        : this.opponentSprawlTimer > 0
          ? clamp(1 - this.opponentSprawlTimer / 0.34, 0, 1)
          : this.playerTakedownTimer > 0
            ? clamp(1 - this.playerTakedownTimer / Math.max(0.05, this.playerTakedownDuration), 0, 1)
            : 0;

    return {
      screen: this.screen,
      koPhase: this.koPhase,
      koVictimIsPlayer: this.koVictimIsPlayer,
      ragdoll: this.ragdoll,
      groundPosition: this.groundPosition,
      groundTopIsPlayer: this.groundTopIsPlayer,
      groundTopPostured: this.groundTopPostured,
      groundTransitionFrom: this.groundTransitionFrom,
      groundTransitionTo: this.groundTransitionTo,
      groundTransitionProgress: transitionProgress,
      groundTransitionName: this.groundTransitionName,
      submissionAttackerIsPlayer: this.submissionAttackerIsPlayer,
      submissionProgress: this.submissionProgress,
      submissionType: this.submissionType,
      heavyBagMode: this.heavyBagMode,
      bagState: { ...this.bagState },
      player: {
        position: { ...this.playerPos },
        velocity: { ...this.playerVel },
        yaw: this.playerYaw,
        appearance: this.playerAppearance,
        isGuarding: this.playerGuarding,
        guardBroken: this.playerGuardBroken,
        windupProgress: pWindup,
        attackExtension: pAttackExt,
        isKicking: pIsKicking,
        kickExtension: pKickExt,
        attackName: this.playerPendingAttack,
        hitFlash: this.playerHitFlash,
        flashColor: this.playerFlashColor,
        motionPhase: this.playerMotionPhase,
        faceSwelling: this.playerFaceSwelling,
        cutCount: this.playerCutCount,
        rockedTimer: this.playerRockedTimer,
        leanPitch: pLeanPitch,
        leanRoll: 0,
        takedownLunge: this.playerTakedownTimer > 0 ? pTakedownProg : 0,
        takedownRole: pTakedownRole,
        takedownProgress: pTakedownProg,
      },
      opponent: {
        position: { ...this.opponentPos },
        velocity: { ...this.opponentVel },
        yaw: this.opponentYaw,
        appearance: this.opponentAppearance,
        isGuarding: this.opponentGuarding,
        guardBroken: this.opponentGuardBroken,
        windupProgress: oWindup,
        attackExtension: oAttackExt,
        isKicking: oIsKicking,
        kickExtension: oKickExt,
        attackName: this.opponentAttackName,
        hitFlash: this.opponentHitFlash,
        flashColor: this.opponentFlashColor,
        motionPhase: this.opponentMotionPhase,
        faceSwelling: this.opponentFaceSwelling,
        cutCount: this.opponentCutCount,
        rockedTimer: this.opponentRockedTimer,
        leanPitch: oLeanPitch,
        leanRoll: 0,
        takedownLunge: this.opponentTakedownTimer > 0 ? oTakedownProg : 0,
        takedownRole: oTakedownRole,
        takedownProgress: oTakedownProg,
      },
      bloodStains: this.bloodStains,
      particles: this.particles,
      strikeTrails: this.strikeTrails,
      shakeStrength: this.shakeStrength,
      shakeTimer: this.shakeTimer,
      crowdEnergy: this.crowdEnergy,
      showHitboxes: this.settings.showHitboxes,
      impactFlashAlpha: this.impactFlashAlpha,
      cameraAzimuth: this.cameraAzimuth,
    };
  }

  public getHudSnapshot(): HudSnapshot {
    const promo = PROMOTIONS[this.career.selectedPromotion] ?? PROMOTIONS[0];
    const transitionProgress =
      this.groundTransitionName !== 'NONE' && this.groundTransitionDuration > 0
        ? clamp(1 - this.groundTransitionTimer / this.groundTransitionDuration, 0, 1)
        : 1;

    return {
      screen: this.screen,
      round: this.boutRound,
      totalRounds: ROUND_COUNT,
      boutTime: this.boutTime,
      roundBreakTimer: this.roundBreakTimer,
      playerHp: this.playerHp,
      opponentHp: this.opponentHp,
      playerStamina: this.playerStamina,
      playerMaxStamina: this.getPlayerMaxStamina(),
      opponentStamina: this.opponentStamina,
      opponentMaxStamina: OPPONENT_MAX_STAMINA,
      playerGuardPosture: this.playerGuardPosture,
      opponentGuardPosture: this.opponentGuardPosture,
      playerGuarding: this.playerGuarding,
      opponentGuarding: this.opponentGuarding,
      playerGuardBroken: this.playerGuardBroken,
      opponentGuardBroken: this.opponentGuardBroken,
      playerRocked: this.playerRockedTimer > 0,
      opponentRocked: this.opponentRockedTimer > 0,
      opponentBlitzing: this.oppAi.blitzTimer > 0,
      groundPosition: this.groundPosition,
      groundTopIsPlayer: this.groundTopIsPlayer,
      groundTopPostured: this.groundTopPostured,
      groundProgress: this.groundProgress,
      groundTransitionName: this.groundTransitionName,
      groundTransitionProgress: transitionProgress,
      groundSkillCursor: this.groundSkillCursor,
      groundSkillZoneStart: this.groundSkillZoneStart,
      groundSkillZoneWidth: this.groundSkillZoneWidth,
      groundSkillPerfectStart: this.groundSkillZoneStart + this.groundSkillZoneWidth * 0.35,
      groundSkillPerfectWidth: this.groundSkillZoneWidth * 0.3,
      groundStallProgress: clamp(this.groundStallTimer / 8.0, 0, 1),
      groundSubCooldown: 0,
      submissionProgress: this.submissionProgress,
      submissionAttackerIsPlayer: this.submissionAttackerIsPlayer,
      takedownDefenseActive: this.takedownDefenseSkillActive,
      takedownDefenseMissed: this.takedownDefenseMissed,
      playerName: this.aiVsAiMode ? 'CONTENDER' : 'YOU',
      playerSubtitle: this.heavyBagMode
        ? 'Heavy Bag Gym'
        : this.aiVsAiMode
          ? this.redBotMode.replace('_', ' ')
          : this.isCareerBout
            ? promo.name
            : 'Exhibition',
      opponentName: this.currentOpponentName,
      opponentStyle: this.currentOpponentStyle,
      fightMessage: this.fightMessage,
      calloutText: this.calloutText,
      calloutColor: this.calloutColor,
      calloutTimer: this.calloutTimer,
      koPhase: this.koPhase,
      fps: this.fps,
      crowdEnergy: this.crowdEnergy,
      aiVsAiMode: this.aiVsAiMode,
      heavyBagMode: this.heavyBagMode,
      bagState: { ...this.bagState },
      isCareerBout: this.isCareerBout,
      distanceMeters: this.heavyBagMode
        ? Math.hypot(
            this.bagState.anchorX - this.playerPos.x,
            this.bagState.anchorZ - this.playerPos.z
          )
        : distXZ(this.playerPos, this.opponentPos),
    };
  }
}
