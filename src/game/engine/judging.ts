import type { JudgeScorecard } from '../types';

export interface DecisionVotes {
  player: number;
  opponent: number;
  draw: number;
}

/** Count the judges' current bout-level votes without mutating their scorecards. */
export function countDecisionVotes(scorecards: readonly JudgeScorecard[]): DecisionVotes {
  let player = 0;
  let opponent = 0;
  let draw = 0;

  for (const card of scorecards) {
    if (card.playerTotal > card.opponentTotal) player++;
    else if (card.opponentTotal > card.playerTotal) opponent++;
    else draw++;
  }

  return { player, opponent, draw };
}
