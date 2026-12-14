import {
  JUDGE_COUNTER_WEIGHTS,
  JUDGE_DAMAGE_WEIGHTS,
  JUDGE_IMPACT_WEIGHTS,
  JUDGE_VOLUME_WEIGHTS,
} from '../constants';
import { BoutStats } from '../types';

export function effectiveRoundScore(roundStats: BoutStats, judgeIndex: number): number {
  return (
    roundStats.damage * JUDGE_DAMAGE_WEIGHTS[judgeIndex] +
    roundStats.sigLanded * JUDGE_VOLUME_WEIGHTS[judgeIndex] +
    roundStats.powerHits * JUDGE_IMPACT_WEIGHTS[judgeIndex] +
    roundStats.counterHits * JUDGE_COUNTER_WEIGHTS[judgeIndex] +
    roundStats.rocks * 2.5 +
    roundStats.guardBreaks * 1.1 +
    roundStats.takedownsLanded * 1.4
  );
}
