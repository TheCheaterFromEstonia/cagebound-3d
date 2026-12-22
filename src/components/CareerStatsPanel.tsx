import React from 'react';
import { sponsorFor, SPONSORS, TITLE_WINS } from '../game/career';
import { PROMOTIONS } from '../game/constants';
import type { CareerProfile } from '../game/types';

export const CareerStatsPanel: React.FC<{ career: CareerProfile }> = ({ career }) => {
  const sponsor = sponsorFor(career.fans);
  const next = SPONSORS.find((s) => s.fans > career.fans);

  return (
    <section className="mt-6 bg-[#14151a] border border-white/10 p-6">
      <h2 className="font-display text-2xl font-bold tracking-wide">LEGACY</h2>
      <div className="mt-2 text-xs text-[#d4d2d8]">
        Fans {career.fans} · Win streak {career.streak} · Sponsor: {sponsor.name} (${sponsor.pay}
        /fight){next ? ` · ${next.name} at ${next.fans} fans` : ''}
      </div>
      <ul className="mt-4 grid gap-2 sm:grid-cols-3 text-xs">
        {PROMOTIONS.map((p) => (
          <li key={p.id} className="border border-white/10 p-3">
            {p.name}:{' '}
            {career.titles.includes(p.id)
              ? '🏆 Champion'
              : `${Math.min(career.promoWins[p.id] ?? 0, TITLE_WINS)}/${TITLE_WINS} wins to belt`}
          </li>
        ))}
      </ul>
      <h3 className="mt-5 text-sm font-semibold">Fight history</h3>
      {career.history.length === 0 ? (
        <p className="mt-1 text-xs text-[#9e9ba3]">No fights yet.</p>
      ) : (
        <ul className="mt-2 space-y-1 font-mono text-xs text-[#d4d2d8]">
          {career.history.map((h, i) => (
            <li key={i}>
              {h.outcome} · {h.opponent} · {h.method} · ${h.earned}
            </li>
          ))}
        </ul>
      )}
    </section>
  );
};
