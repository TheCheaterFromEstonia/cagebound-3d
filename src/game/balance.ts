import { DEFAULT_CAREER, DEFAULT_SETTINGS } from './constants';
import { CageboundEngine } from './engine';
import { createRng } from './engine/random';
import { BalanceSimPreset, BalanceSimReport, BoutResultData } from './types';

export function runBalanceSimulation(
  preset: BalanceSimPreset,
  boutCount = 40,
  seed = 1
): BalanceSimReport {
  const t0 = performance.now();
  const simCareer = { ...DEFAULT_CAREER, stats: { ...DEFAULT_CAREER.stats } };
  const simSettings = { ...DEFAULT_SETTINGS, soundEnabled: false };

  let redWins = 0;
  let blueWins = 0;
  let draws = 0;
  let koCount = 0;
  let subCount = 0;
  let decCount = 0;
  let jabKos = 0;
  let totalDuration = 0;
  let sumRedAcc = 0;
  let sumBlueAcc = 0;
  let totalGuardBreaks = 0;
  let totalTakedowns = 0;

  for (let b = 0; b < boutCount; b++) {
    const engine = new CageboundEngine(simCareer, simSettings, true);
    // Same seed, same fights: compare balance changes on equal terms
    engine.rng = createRng(seed * 100003 + b);
    let result: BoutResultData | null = null;
    engine.onResultReady = (r) => {
      result = r;
    };

    engine.startBout({
      mode: 'AI_VS_AI',
      exhibitionIndex: preset.blueOpponentIndex,
      redBotMode: preset.redMode,
    });

    const dt = 1 / 60;
    let guardSteps = 0;
    while (engine.screen === 'FIGHT' && guardSteps < 60 * 210) {
      engine.step(dt);
      guardSteps++;
    }

    if (result) {
      const r = result as BoutResultData;
      if (r.isDraw) draws++;
      else if (r.isWin) redWins++;
      else blueWins++;

      if (r.wasDecision) decCount++;
      else if (r.method === 'SUBMISSION') subCount++;
      else koCount++;

      if (r.koByJab) jabKos++;
      totalDuration += r.durationSeconds;

      const rAcc =
        r.playerStats.sigAttempted > 0
          ? r.playerStats.sigLanded / r.playerStats.sigAttempted
          : 0;
      const bAcc =
        r.opponentStats.sigAttempted > 0
          ? r.opponentStats.sigLanded / r.opponentStats.sigAttempted
          : 0;
      sumRedAcc += rAcc;
      sumBlueAcc += bAcc;
      totalGuardBreaks += r.playerStats.guardBreaks + r.opponentStats.guardBreaks;
      totalTakedowns += r.playerStats.takedownsLanded + r.opponentStats.takedownsLanded;
    }
  }

  const elapsedMs = Math.round(performance.now() - t0);
  return {
    presetId: preset.id,
    category: preset.category,
    presetLabel: preset.label,
    boutCount,
    redWinRate: Math.round((redWins / boutCount) * 100),
    blueWinRate: Math.round((blueWins / boutCount) * 100),
    drawRate: Math.round((draws / boutCount) * 100),
    koRate: Math.round((koCount / boutCount) * 100),
    subRate: Math.round((subCount / boutCount) * 100),
    decisionRate: Math.round((decCount / boutCount) * 100),
    avgDurationSeconds: Math.round(totalDuration / boutCount),
    avgRedSigAccuracy: Math.round((sumRedAcc / boutCount) * 100),
    avgBlueSigAccuracy: Math.round((sumBlueAcc / boutCount) * 100),
    avgGuardBreaksPerBout: Number((totalGuardBreaks / boutCount).toFixed(1)),
    avgTakedownsPerBout: Number((totalTakedowns / boutCount).toFixed(1)),
    jabKoCount: jabKos,
    elapsedMs,
  };
}
