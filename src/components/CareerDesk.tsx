import React, { useState } from 'react';
import { MAX_STAT_LEVEL, PROMOTIONS, TRAINING_COST } from '../game/constants';
import { getHighestUnlockedPromotion } from '../game/storage';
import { CareerStatsPanel } from './CareerStatsPanel';
import { CareerProfile, CareerStats } from '../game/types';

interface CareerDeskProps {
  career: CareerProfile;
  onTrain: (attribute: keyof CareerStats) => { ok: boolean; message: string };
  onSelectPromotion: (index: number) => void;
  onStartCareerBout: () => void;
  onResetCareer: () => void;
  onBack: () => void;
}

export const CareerDesk: React.FC<CareerDeskProps> = ({
  career,
  onTrain,
  onSelectPromotion,
  onStartCareerBout,
  onResetCareer,
  onBack,
}) => {
  const [feedback, setFeedback] = useState<{ text: string; isError: boolean }>({
    text: 'Select a drill ($50) or enter the octagon.',
    isError: false,
  });
  const [confirmReset, setConfirmReset] = useState(false);

  const highestUnlocked = getHighestUnlockedPromotion(career.wins);
  const activePromo = PROMOTIONS[career.selectedPromotion] ?? PROMOTIONS[0];

  const handleTrain = (attr: keyof CareerStats) => {
    const res = onTrain(attr);
    setFeedback({ text: res.message, isError: !res.ok });
  };

  const drills: Array<{
    key: keyof CareerStats;
    label: string;
    detail: string;
  }> = [
    {
      key: 'technique',
      label: 'Technique',
      detail: 'Improves strike accuracy and clean-hit scaling.',
    },
    {
      key: 'power',
      label: 'Power',
      detail: 'Increases damage on crosses, hooks, and kicks.',
    },
    {
      key: 'conditioning',
      label: 'Conditioning',
      detail: 'Raises max stamina (+8) and stamina recovery rate.',
    },
  ];

  return (
    <div className="min-h-full w-full bg-[#08090c] text-[#f5f4f5] px-6 py-8 md:px-12 lg:px-16">
      <div className="mx-auto w-full max-w-[1160px]">
        {/* Header */}
        <header className="flex flex-wrap items-center justify-between gap-6 border-b border-white/10 pb-5">
          <div className="flex items-baseline gap-4">
            <h1 className="font-display text-4xl font-extrabold tracking-wide">
              CAREER CAMP
            </h1>
            <span className="font-mono text-sm tabular-nums text-[#aaa7ac]">
              Record {career.wins}-{career.losses}-{career.draws} · Purse Balance ${career.cash}
            </span>
          </div>
          <div className="flex items-center gap-3">
            {confirmReset ? (
              <div className="flex items-center gap-2">
                <button
                  type="button"
                  onClick={() => {
                    onResetCareer();
                    setConfirmReset(false);
                    setFeedback({ text: 'Career reset to amateur debut.', isError: false });
                  }}
                  className="px-3 py-2 text-xs font-semibold bg-[#e52d3a] text-white hover:bg-[#f42e3e] transition-colors cursor-pointer"
                >
                  Confirm Reset
                </button>
                <button
                  type="button"
                  onClick={() => setConfirmReset(false)}
                  className="px-3 py-2 text-xs font-medium bg-[#1f2027] text-[#d4d2d8] hover:text-white transition-colors cursor-pointer"
                >
                  Cancel
                </button>
              </div>
            ) : (
              <button
                type="button"
                onClick={() => setConfirmReset(true)}
                className="px-3 py-2 text-xs font-medium text-[#9e9ba3] hover:text-white transition-colors cursor-pointer"
              >
                Reset Career
              </button>
            )}
            <button
              type="button"
              onClick={onBack}
              className="px-4 py-2 text-sm font-medium bg-[#1f2027] hover:bg-[#2a2b34] border border-white/10 text-[#f5f4f5] transition-colors whitespace-nowrap shrink-0 cursor-pointer"
            >
              Main Menu
            </button>
          </div>
        </header>

        {/* Camp Layout */}
        <div className="mt-7 grid grid-cols-1 lg:grid-cols-12 gap-8 items-stretch">
          {/* Training Gym */}
          <section className="lg:col-span-5 bg-[#14151a] border border-white/10 p-6 flex flex-col justify-between">
            <div>
              <div className="flex items-baseline justify-between">
                <h2 className="font-display text-2xl font-bold tracking-wide">
                  TRAINING DRILLS
                </h2>
                <span className="font-mono text-xs tabular-nums text-[#e8c34a]">
                  ${TRAINING_COST} / Session
                </span>
              </div>

              <div className="mt-5 space-y-4">
                {drills.map((d) => {
                  const val = career.stats[d.key];
                  const maxed = val >= MAX_STAT_LEVEL;
                  const canAfford = career.cash >= TRAINING_COST && !maxed;
                  return (
                    <div
                      key={d.key}
                      className="p-4 bg-[#101116] border border-white/10"
                    >
                      <div className="flex items-center justify-between gap-3">
                        <div>
                          <div className="flex items-baseline gap-2.5">
                            <span className="font-display text-xl font-bold text-[#f5f4f5]">
                              {d.label}
                            </span>
                            <span className="font-mono text-xs tabular-nums text-[#e8c34a]">
                              LVL {val} / {MAX_STAT_LEVEL}
                            </span>
                          </div>
                          <p className="mt-1 text-xs text-[#9e9ba3]">{d.detail}</p>
                        </div>
                        <button
                          type="button"
                          onClick={() => handleTrain(d.key)}
                          disabled={!canAfford}
                          className={`px-3.5 py-2 text-xs font-semibold whitespace-nowrap shrink-0 transition-colors ${
                            canAfford
                              ? 'bg-[#f5f4f5] hover:bg-white text-[#08090c] cursor-pointer'
                              : 'bg-white/10 text-[#6e6b75] cursor-not-allowed'
                          }`}
                        >
                          {maxed ? 'Maxed' : `Train $${TRAINING_COST}`}
                        </button>
                      </div>
                      <div className="mt-3 h-1.5 w-full bg-white/10">
                        <div
                          className="h-full bg-[#e52d3a] transition-[width] duration-150"
                          style={{ width: `${(val / MAX_STAT_LEVEL) * 100}%` }}
                        />
                      </div>
                    </div>
                  );
                })}
              </div>
            </div>

            <div className="mt-6 pt-4 border-t border-white/10">
              <div
                className={`text-xs font-medium ${
                  feedback.isError ? 'text-[#f42e3e]' : 'text-[#d4d2d8]'
                }`}
              >
                {feedback.text}
              </div>
              <div className="mt-2 text-xs text-[#9e9ba3] leading-relaxed">
                {career.careerNews}
              </div>
            </div>
          </section>

          {/* Promotions & Fight Card */}
          <section className="lg:col-span-7 bg-[#14151a] border border-white/10 p-6 flex flex-col justify-between">
            <div>
              <div className="flex items-baseline justify-between gap-3">
                <h2 className="font-display text-2xl font-bold tracking-wide">
                  PROMOTIONS & CONTRACTS
                </h2>
                <span className="text-xs text-[#aaa7ac]">
                  Unlock higher tiers with wins
                </span>
              </div>

              <div className="mt-5 space-y-3">
                {PROMOTIONS.map((promo) => {
                  const unlocked = promo.id <= highestUnlocked;
                  const selected = career.selectedPromotion === promo.id;
                  return (
                    <button
                      key={promo.id}
                      type="button"
                      disabled={!unlocked}
                      onClick={() => onSelectPromotion(promo.id)}
                      className={`w-full text-left p-4 border transition-colors ${
                        !unlocked
                          ? 'bg-[#0c0d11] border-white/5 opacity-55 cursor-not-allowed'
                          : selected
                            ? 'bg-[#202129] border-[#e52d3a] cursor-pointer'
                            : 'bg-[#101116] border-white/10 hover:border-white/25 cursor-pointer'
                      }`}
                    >
                      <div className="flex flex-wrap items-baseline justify-between gap-2">
                        <span className="font-display text-2xl font-bold text-[#f5f4f5]">
                          {promo.name}
                        </span>
                        <span className="font-mono text-xs tabular-nums text-[#e8c34a]">
                          {unlocked
                            ? `Win $${promo.winPurse} · Show $${promo.lossPurse}`
                            : `Requires ${promo.unlockWins} Wins`}
                        </span>
                      </div>
                      <div className="mt-1 text-xs text-[#d4d2d8]">
                        Main Event Opponent: <span className="font-semibold">{promo.opponentName}</span> · {promo.opponentStyle}
                      </div>
                      <p className="mt-1.5 text-xs text-[#9e9ba3] leading-relaxed">
                        {promo.story}
                      </p>
                    </button>
                  );
                })}
              </div>
            </div>

            {/* Active Contract Callout */}
            <div className="mt-6 pt-5 border-t border-white/10 flex flex-col sm:flex-row sm:items-center justify-between gap-4">
              <div>
                <div className="text-xs text-[#aaa7ac]">
                  Scheduled Bout · {activePromo.name}
                </div>
                <div className="mt-0.5 font-display text-2xl font-bold text-[#f5f4f5]">
                  YOU vs {activePromo.opponentName.toUpperCase()}
                </div>
                <div className="text-xs text-[#9e9ba3]">{activePromo.news}</div>
              </div>
              <button
                type="button"
                onClick={onStartCareerBout}
                className="px-6 py-3 text-sm font-bold bg-[#e52d3a] hover:bg-[#f42e3e] text-white transition-colors whitespace-nowrap shrink-0 cursor-pointer"
              >
                Step Into Octagon
              </button>
            </div>
          </section>
        </div>
        <CareerStatsPanel career={career} />
      </div>
    </div>
  );
};
