import React, { useEffect, useRef, useState } from 'react';
import { BALANCE_PRESETS } from '../game/constants';
import { BalanceSimReport } from '../game/types';

interface BalanceLabProps {
  onBack: () => void;
}

export const BalanceLab: React.FC<BalanceLabProps> = ({ onBack }) => {
  const [reports, setReports] = useState<Record<string, BalanceSimReport>>({});
  const [boutCount, setBoutCount] = useState(40);

  const [running, setRunning] = useState(false);
  const workerRef = useRef<Worker | null>(null);
  useEffect(() => () => workerRef.current?.terminate(), []);

  const runInWorker = (presets: typeof BALANCE_PRESETS) => {
    workerRef.current?.terminate();
    const worker = new Worker(new URL('../game/balance.worker.ts', import.meta.url), {
      type: 'module',
    });
    workerRef.current = worker;
    setRunning(true);
    worker.onmessage = (e: MessageEvent<BalanceSimReport | null>) => {
      const report = e.data;
      if (report) setReports((prev) => ({ ...prev, [report.presetId]: report }));
      else {
        setRunning(false);
        worker.terminate();
      }
    };
    worker.onerror = () => setRunning(false);
    worker.postMessage({ presets, boutCount });
  };

  const runPreset = (presetId: string) =>
    runInWorker(BALANCE_PRESETS.filter((p) => p.id === presetId));
  const runAllPresets = () => runInWorker(BALANCE_PRESETS);

  const matchupPresets = BALANCE_PRESETS.filter((p) => p.category === 'MATCHUP');
  const auditPresets = BALANCE_PRESETS.filter((p) => p.category === 'AUDIT');

  const renderPresetCard = (preset: (typeof BALANCE_PRESETS)[number]) => {
    const report = reports[preset.id];
    const isMatchup = preset.category === 'MATCHUP';
    const isBalancedWin =
      report &&
      (isMatchup
        ? report.redWinRate >= 35 && report.redWinRate <= 65
        : report.redWinRate === 0);

    return (
      <section key={preset.id} className="bg-[#14151a] border border-white/10 p-6">
        <div className="flex flex-wrap items-start justify-between gap-4">
          <div>
            <h3 className="font-display text-2xl font-bold tracking-wide text-[#f5f4f5]">
              {preset.label}
            </h3>
            <p className="mt-1 text-xs text-[#aaa7ac]">{preset.description}</p>
          </div>
          <button
            type="button"
            disabled={running}
            onClick={() => runPreset(preset.id)}
            className="px-4 py-2 text-xs font-semibold bg-[#f5f4f5] hover:bg-white text-[#08090c] transition-colors whitespace-nowrap shrink-0 cursor-pointer"
          >
            {running ? 'Simulating…' : `Simulate ${boutCount} Bouts`}
          </button>
        </div>

        {report ? (
          <div className="mt-5 grid grid-cols-2 sm:grid-cols-4 lg:grid-cols-7 gap-3 pt-4 border-t border-white/10">
            <div className="bg-[#101116] border border-white/10 p-3">
              <div className="text-[11px] text-[#9e9ba3]">White / Red Win</div>
              <div
                className={`mt-1 font-mono text-base font-bold tabular-nums ${
                  isBalancedWin ? 'text-[#4ade80]' : 'text-[#e8c34a]'
                }`}
              >
                {report.redWinRate}% / {report.blueWinRate}%
              </div>
            </div>
            <div className="bg-[#101116] border border-white/10 p-3">
              <div className="text-[11px] text-[#9e9ba3]">KO / Sub / Dec</div>
              <div className="mt-1 font-mono text-sm font-bold tabular-nums">
                {report.koRate}% / {report.subRate}% / {report.decisionRate}%
              </div>
            </div>
            <div className="bg-[#101116] border border-white/10 p-3">
              <div className="text-[11px] text-[#9e9ba3]">Avg Bout Time</div>
              <div className="mt-1 font-mono text-base font-bold tabular-nums">
                {report.avgDurationSeconds}s
              </div>
            </div>
            <div className="bg-[#101116] border border-white/10 p-3">
              <div className="text-[11px] text-[#9e9ba3]">Sig Accuracy</div>
              <div className="mt-1 font-mono text-base font-bold tabular-nums">
                {report.avgRedSigAccuracy}% / {report.avgBlueSigAccuracy}%
              </div>
            </div>
            <div className="bg-[#101116] border border-white/10 p-3">
              <div className="text-[11px] text-[#9e9ba3]">Guard Breaks / Bout</div>
              <div className="mt-1 font-mono text-base font-bold tabular-nums text-[#e8c34a]">
                {report.avgGuardBreaksPerBout}
              </div>
            </div>
            <div className="bg-[#101116] border border-white/10 p-3">
              <div className="text-[11px] text-[#9e9ba3]">Takedowns / Bout</div>
              <div className="mt-1 font-mono text-base font-bold tabular-nums">
                {report.avgTakedownsPerBout}
              </div>
            </div>
            <div className="bg-[#101116] border border-white/10 p-3">
              <div className="text-[11px] text-[#9e9ba3]">
                1-Jab KOs ({report.elapsedMs}ms)
              </div>
              <div
                className={`mt-1 font-mono text-base font-bold tabular-nums ${
                  report.jabKoCount === 0 ? 'text-[#4ade80]' : 'text-[#f42e3e]'
                }`}
              >
                {report.jabKoCount}
              </div>
            </div>
          </div>
        ) : (
          <div className="mt-4 pt-3 border-t border-white/10 text-xs text-[#7c7982]">
            Click "{running ? 'Simulating…' : `Simulate ${boutCount} Bouts`}" to run this benchmark.
          </div>
        )}
      </section>
    );
  };

  return (
    <div className="min-h-full w-full bg-[#08090c] text-[#f5f4f5] px-6 py-8 md:px-12 lg:px-16">
      <div className="mx-auto w-full max-w-[1160px]">
        <header className="flex flex-wrap items-center justify-between gap-4 border-b border-white/10 pb-5">
          <div>
            <h1 className="font-display text-4xl font-extrabold tracking-wide">
              COMBAT BALANCE LAB
            </h1>
            <p className="mt-1 text-sm text-[#9e9ba3]">
              Headless 60Hz AI-vs-AI bout telemetry — verify ~50/50 stylistic parity, submission finishes, guard-break punishment, and 0 one-jab KOs.
            </p>
          </div>
          <div className="flex items-center gap-3">
            <select
              value={boutCount}
              onChange={(e) => setBoutCount(Number(e.target.value))}
              className="bg-[#14151a] border border-white/15 px-3 py-2 font-mono text-xs text-[#f5f4f5]"
            >
              <option value={20}>20 Bouts / Preset</option>
              <option value={40}>40 Bouts / Preset</option>
              <option value={60}>60 Bouts / Preset</option>
            </select>
            <button
              type="button"
              onClick={runAllPresets}
              className="px-4 py-2 text-sm font-semibold bg-[#e52d3a] hover:bg-[#f42e3e] text-white transition-colors cursor-pointer"
            >
              Run All Benchmarks
            </button>
            <button
              type="button"
              onClick={onBack}
              className="px-4 py-2 text-sm font-medium bg-[#1f2027] hover:bg-[#2a2b34] border border-white/10 text-[#f5f4f5] transition-colors cursor-pointer"
            >
              Main Menu
            </button>
          </div>
        </header>

        <div className="mt-7 space-y-8">
          <div>
            <div className="mb-3 flex items-baseline justify-between">
              <h2 className="font-display text-xl font-bold tracking-wider text-[#e8c34a]">
                STYLE MATCHUPS (TARGET ~50/50 PARITY)
              </h2>
              <span className="text-xs text-[#8f8c96]">
                Equal physical attributes · Pure tactical style divergence
              </span>
            </div>
            <div className="grid grid-cols-1 gap-4">{matchupPresets.map(renderPresetCard)}</div>
          </div>

          <div>
            <div className="mb-3 flex items-baseline justify-between">
              <h2 className="font-display text-xl font-bold tracking-wider text-[#f42e3e]">
                MECHANICS EXPLOIT AUDITS
              </h2>
              <span className="text-xs text-[#8f8c96]">
                Expected: 0% passive turtle win rate · 0 1-jab KOs
              </span>
            </div>
            <div className="grid grid-cols-1 gap-4">{auditPresets.map(renderPresetCard)}</div>
          </div>
        </div>
      </div>
    </div>
  );
};
