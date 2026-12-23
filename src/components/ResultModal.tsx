import React from 'react';
import { BoutResultData } from '../game/types';

interface PauseModalProps {
  onResume: () => void;
  onOpenSettings: () => void;
  onQuitToMenu: () => void;
  isCareerBout?: boolean;
}

export const PauseModal: React.FC<PauseModalProps> = ({
  onResume,
  onOpenSettings,
  onQuitToMenu,
  isCareerBout,
}) => {
  return (
    <div className="fixed inset-0 z-30 flex items-center justify-center bg-black/75 backdrop-blur-sm px-4">
      <div className="w-full max-w-[380px] bg-[#14151a] border border-white/15 p-7">
        <h2 className="font-display text-3xl font-extrabold tracking-wide text-[#f5f4f5]">
          BOUT PAUSED
        </h2>
        <p className="mt-1 text-xs text-[#9e9ba3]">
          Press Esc to return directly to the octagon.
        </p>

        <div className="mt-6 flex flex-col gap-2.5">
          <button
            type="button"
            onClick={onResume}
            className="w-full py-2.5 text-sm font-semibold bg-[#e52d3a] hover:bg-[#f42e3e] text-white transition-colors cursor-pointer"
          >
            Resume Bout
          </button>
          <button
            type="button"
            onClick={onOpenSettings}
            className="w-full py-2.5 text-sm font-medium bg-[#1f2027] hover:bg-[#2a2b34] border border-white/10 text-[#f5f4f5] transition-colors cursor-pointer"
          >
            Settings
          </button>
          <button
            type="button"
            onClick={onQuitToMenu}
            className="w-full py-2.5 text-sm font-medium bg-[#101116] hover:bg-[#1a1b22] border border-white/10 text-[#aaa7ac] hover:text-white transition-colors cursor-pointer"
          >
            {isCareerBout ? 'Forfeit Bout (counts as a loss)' : 'End Bout to Menu'}
          </button>
        </div>
      </div>
    </div>
  );
};

interface ResultModalProps {
  result: BoutResultData;
  onContinue: () => void;
  onRematch: () => void;
}

export const ResultModal: React.FC<ResultModalProps> = ({
  result,
  onContinue,
  onRematch,
}) => {
  const pAcc =
    result.playerStats.sigAttempted > 0
      ? Math.round((result.playerStats.sigLanded / result.playerStats.sigAttempted) * 100)
      : 0;
  const oAcc =
    result.opponentStats.sigAttempted > 0
      ? Math.round((result.opponentStats.sigLanded / result.opponentStats.sigAttempted) * 100)
      : 0;

  return (
    <div className="min-h-full w-full bg-[#08090c] text-[#f5f4f5] flex items-center justify-center px-6 py-8">
      <div className="w-full max-w-[780px] bg-[#14151a] border border-white/12 p-8">
        <div className="border-b border-white/10 pb-5">
          <div className="text-xs font-medium text-[#aaa7ac]">
            Official Fight Result · {result.method}
          </div>
          <h1
            className={`mt-1.5 font-display text-4xl sm:text-5xl font-extrabold tracking-wide ${
              result.isWin
                ? 'text-[#f5f4f5]'
                : result.isDraw
                  ? 'text-[#e8c34a]'
                  : 'text-[#e52d3a]'
            }`}
          >
            {result.title}
          </h1>
          <p className="mt-2 text-sm text-[#b7b4bc]">{result.subtitle}</p>
        </div>

        {/* Three Judges Scorecards (if decision) */}
        {result.wasDecision && result.judgeScorecards.length > 0 && (
          <div className="mt-6">
            <div className="text-xs font-semibold text-[#aaa7ac] mb-3">
              ABC 10-Point-Must Judge Scorecards
            </div>
            <div className="grid grid-cols-1 sm:grid-cols-3 gap-3">
              {result.judgeScorecards.map((card) => (
                <div
                  key={card.name}
                  className="bg-[#101116] border border-white/10 p-4"
                >
                  <div className="flex items-baseline justify-between">
                    <span className="font-display text-lg font-bold text-[#f5f4f5]">
                      {card.name}
                    </span>
                    <span className="font-mono text-sm font-bold tabular-nums text-[#e8c34a]">
                      {card.playerTotal} - {card.opponentTotal}
                    </span>
                  </div>
                  <div className="mt-2.5 space-y-1 font-mono text-xs tabular-nums text-[#9e9ba3]">
                    {card.rounds.map((r, i) => (
                      <div key={i} className="flex justify-between">
                        <span>R{i + 1}</span>
                        <span>
                          {r.player} - {r.opponent}
                        </span>
                      </div>
                    ))}
                  </div>
                </div>
              ))}
            </div>
          </div>
        )}

        {/* Fight Telemetry Comparison */}
        <div className="mt-6 bg-[#101116] border border-white/10 p-5">
          <div className="grid grid-cols-3 text-xs font-semibold text-[#aaa7ac] pb-2 border-b border-white/10">
            <span>{result.aiVsAiMode ? 'WHITE CORNER' : 'YOU'}</span>
            <span className="text-center">BOUT METRIC</span>
            <span className="text-right">{result.opponentName.toUpperCase()}</span>
          </div>
          <div className="divide-y divide-white/5 font-mono text-sm tabular-nums">
            <div className="py-2.5 grid grid-cols-3 items-center">
              <span className="font-semibold">
                {result.playerStats.sigLanded} / {result.playerStats.sigAttempted} ({pAcc}%)
              </span>
              <span className="text-center text-xs font-sans text-[#9e9ba3]">
                Significant Strikes
              </span>
              <span className="text-right font-semibold">
                {result.opponentStats.sigLanded} / {result.opponentStats.sigAttempted} ({oAcc}%)
              </span>
            </div>
            <div className="py-2.5 grid grid-cols-3 items-center">
              <span>{result.playerStats.blocks}</span>
              <span className="text-center text-xs font-sans text-[#9e9ba3]">
                Blocked Strikes
              </span>
              <span className="text-right">{result.opponentStats.blocks}</span>
            </div>
            <div className="py-2.5 grid grid-cols-3 items-center">
              <span>{result.playerStats.counterHits}</span>
              <span className="text-center text-xs font-sans text-[#9e9ba3]">
                Clean Counters
              </span>
              <span className="text-right">{result.opponentStats.counterHits}</span>
            </div>
            <div className="py-2.5 grid grid-cols-3 items-center">
              <span>{result.playerStats.rocks}</span>
              <span className="text-center text-xs font-sans text-[#9e9ba3]">
                Rocked Moments
              </span>
              <span className="text-right">{result.opponentStats.rocks}</span>
            </div>
            <div className="py-2.5 grid grid-cols-3 items-center">
              <span>{result.playerStats.guardBreaks}</span>
              <span className="text-center text-xs font-sans text-[#9e9ba3]">
                Guard Breaks
              </span>
              <span className="text-right">{result.opponentStats.guardBreaks}</span>
            </div>
            <div className="py-2.5 grid grid-cols-3 items-center">
              <span>
                {result.playerStats.takedownsLanded} / {result.playerStats.takedownsAttempted}
              </span>
              <span className="text-center text-xs font-sans text-[#9e9ba3]">
                Takedowns
              </span>
              <span className="text-right">
                {result.opponentStats.takedownsLanded} / {result.opponentStats.takedownsAttempted}
              </span>
            </div>
            <div className="py-2.5 grid grid-cols-3 items-center">
              <span>{result.playerStats.submissions}</span>
              <span className="text-center text-xs font-sans text-[#9e9ba3]">
                Submission Finishes
              </span>
              <span className="text-right">{result.opponentStats.submissions}</span>
            </div>
          </div>
        </div>

        {/* Actions */}
        <div className="mt-7 flex flex-wrap items-center justify-end gap-3">
          {!result.isCareerBout && (
            <button
              type="button"
              onClick={onRematch}
              className="px-5 py-2.5 text-sm font-medium bg-[#1f2027] hover:bg-[#2a2b34] border border-white/10 text-[#f5f4f5] transition-colors cursor-pointer"
            >
              Rematch
            </button>
          )}
          <button
            type="button"
            onClick={onContinue}
            className="px-6 py-2.5 text-sm font-semibold bg-[#e52d3a] hover:bg-[#f42e3e] text-white transition-colors cursor-pointer"
          >
            {result.isCareerBout ? 'Return to Career Camp' : 'Main Menu'}
          </button>
        </div>
      </div>
    </div>
  );
};
