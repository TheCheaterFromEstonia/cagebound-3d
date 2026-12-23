import type { CareerProfile, FightRecord } from './types';

export const TITLE_WINS = 3;
export const TITLE_BONUS = 500;
export const HISTORY_LIMIT = 20;

export const SPONSORS = [
  { name: 'No sponsor', fans: 0, pay: 0 },
  { name: 'Dockside Gym', fans: 100, pay: 40 },
  { name: 'Iron Tape Co.', fans: 350, pay: 100 },
  { name: 'Volt Energy', fans: 900, pay: 220 },
];

export function sponsorFor(fans: number) {
  return [...SPONSORS].reverse().find((s) => fans >= s.fans) ?? SPONSORS[0];
}

export interface CareerFight {
  outcome: 'W' | 'L' | 'D';
  method: string;
  opponent: string;
  promotionId: number;
  purse: number;
  forfeit?: boolean;
}

/** Applies streaks, fans, bonuses and belts. Returns a new profile; never mutates. */
export function applyCareerExtras(career: CareerProfile, fight: CareerFight) {
  const won = fight.outcome === 'W';
  const finish = won && fight.method !== 'DECISION' && !fight.method.includes('DECISION');
  const streak = won ? career.streak + 1 : 0;
  const promoWins = [...career.promoWins];
  const titles = [...career.titles];
  const notes: string[] = [];
  let bonus = 0;

  if (finish) {
    const amount = Math.round(fight.purse * 0.5);
    bonus += amount;
    notes.push(`Finish bonus $${amount}.`);
  }
  if (streak >= 2) {
    const amount = Math.min(200, (streak - 1) * 40);
    bonus += amount;
    notes.push(`${streak}-fight win streak: $${amount}.`);
  }
  if (won) {
    promoWins[fight.promotionId] = (promoWins[fight.promotionId] ?? 0) + 1;
    if (promoWins[fight.promotionId] >= TITLE_WINS && !titles.includes(fight.promotionId)) {
      titles.push(fight.promotionId);
      bonus += TITLE_BONUS;
      notes.push(`NEW CHAMPION! Belt bonus $${TITLE_BONUS}.`);
    }
  }

  let fansChange = won ? 60 + (finish ? 40 : 0) + streak * 10 : fight.outcome === 'D' ? 15 : -20;
  if (fight.forfeit) fansChange = -80;
  const fans = Math.max(0, career.fans + fansChange);

  const sponsor = sponsorFor(fans);
  if (!fight.forfeit && sponsor.pay > 0) {
    bonus += sponsor.pay;
    notes.push(`${sponsor.name} paid $${sponsor.pay}.`);
  }

  const record: FightRecord = {
    opponent: fight.opponent,
    outcome: fight.outcome,
    method: fight.method,
    promotionId: fight.promotionId,
    earned: fight.purse + bonus,
  };

  return {
    bonus,
    notes,
    career: {
      ...career,
      cash: career.cash + bonus,
      streak,
      fans,
      promoWins,
      titles,
      history: [record, ...career.history].slice(0, HISTORY_LIMIT),
    },
  };
}
