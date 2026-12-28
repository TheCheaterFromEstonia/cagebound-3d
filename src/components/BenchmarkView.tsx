import React, { useEffect, useRef, useState } from 'react';
import { DEFAULT_CAREER } from '../game/constants';
import { CageboundEngine } from '../game/engine';
import { CageboundScene3D } from '../game/scene3d';
import { GameSettings, GroundPosition, RenderPerformanceStats } from '../game/types';

interface BenchmarkViewProps {
  settings: GameSettings;
  onOpenSettings: () => void;
  onBack: () => void;
}

interface BenchmarkSummary {
  durationSec: number;
  totalFrames: number;
  avgFps: number;
  onePercentLowFps: number;
  minFps: number;
  maxFps: number;
  avgFrameMs: number;
  p99FrameMs: number;
  avgSimMs: number;
  renderWidth: number;
  renderHeight: number;
  pixelRatio: number;
  drawCalls: number;
  triangles: number;
  geometries: number;
  textures: number;
  gpuRenderer: string;
  jsHeapMb: number | null;
  frameSamples: number[];
}

const BENCHMARK_DURATION_SEC = 10.0;

export const BenchmarkView: React.FC<BenchmarkViewProps> = ({
  settings,
  onOpenSettings,
  onBack,
}) => {
  const mountRef = useRef<HTMLDivElement | null>(null);
  const settingsRef = useRef(settings);
  settingsRef.current = settings;
  const scene3dRef = useRef<CageboundScene3D | null>(null);
  const [runId, setRunId] = useState(0);
  const [progressPct, setProgressPct] = useState(0);
  const [phaseLabel, setPhaseLabel] = useState('INITIALIZING 3D OCTAGON');
  const [liveStats, setLiveStats] = useState<RenderPerformanceStats | null>(null);
  const [summary, setSummary] = useState<BenchmarkSummary | null>(null);

  useEffect(() => {
    scene3dRef.current?.applyGraphicsSettings(settings);
  }, [settings]);

  useEffect(() => {
    const container = mountRef.current;
    if (!container) return;

    const activeSettings = settingsRef.current;
    setProgressPct(0);
    setSummary(null);

    const engine = new CageboundEngine(
      { ...DEFAULT_CAREER, stats: { ...DEFAULT_CAREER.stats } },
      { ...activeSettings, soundEnabled: false },
      false
    );
    // Disable actual audio playback in benchmark while exercising all 3D visual FX
    engine.startBout({
      mode: 'AI_VS_AI',
      exhibitionIndex: 2,
      redBotMode: 'PRESSURE_BOXER',
    });

    const scene3d = new CageboundScene3D(
      container,
      undefined,
      undefined,
      activeSettings
    );
    scene3dRef.current = scene3d;
    scene3d.applyGraphicsSettings(activeSettings);

    const resizeObserver = new ResizeObserver(() => scene3d.resize());
    resizeObserver.observe(container);

    let rafId = 0;
    let lastTime = performance.now();
    let elapsed = 0;
    let accumulator = 0;
    const fixedDt = 1 / 60;
    const allFrameMs: number[] = [];
    const allSimMs: number[] = [];
    let uiTimer = 0;

    // Scripted ground transition phase triggers inside the 10s stress run
    let stage = 0;

    const triggerGroundStage = (
      pos: GroundPosition,
      fromPos: GroundPosition,
      trName: CageboundEngine['groundTransitionName']
    ) => {
      engine.groundPosition = pos;
      engine.groundTopIsPlayer = true;
      engine.groundTransitionFrom = fromPos;
      engine.groundTransitionTo = pos;
      engine.groundTransitionName = trName;
      engine.groundTransitionDuration = 0.78;
      engine.groundTransitionTimer = 0.78;
      engine.playerPos = { x: 0, y: 0, z: 0 };
      engine.opponentPos = { x: 0, y: 0, z: 0 };
      engine.playerHp = 100;
      engine.opponentHp = 100;
    };

    const finishBenchmark = () => {
      const sorted = [...allFrameMs].sort((a, b) => a - b);
      const count = Math.max(1, sorted.length);
      const sumFrame = allFrameMs.reduce((acc, v) => acc + v, 0);
      const avgFrameMs = sumFrame / count;
      const maxFrameMs = sorted[count - 1] ?? 16.67;
      const minFrameMs = sorted[0] ?? 16.67;
      const p99Idx = Math.min(count - 1, Math.floor(count * 0.99));
      const p99FrameMs = sorted[p99Idx] ?? avgFrameMs;

      // 1% low = average of slowest 1% frames (or at least slowest 2 frames)
      const tailCount = Math.max(1, Math.ceil(count * 0.01));
      let worstSum = 0;
      for (let i = count - tailCount; i < count; i++) {
        worstSum += sorted[i];
      }
      const onePctMs = worstSum / tailCount;

      const avgSimMs =
        allSimMs.length > 0
          ? allSimMs.reduce((acc, v) => acc + v, 0) / allSimMs.length
          : 0.4;

      const snap = scene3d.getPerformanceStats(avgSimMs);
      setSummary({
        durationSec: BENCHMARK_DURATION_SEC,
        totalFrames: allFrameMs.length,
        avgFps: Math.round(1000 / Math.max(0.5, avgFrameMs)),
        onePercentLowFps: Math.round(1000 / Math.max(0.5, onePctMs)),
        minFps: Math.round(1000 / Math.max(0.5, maxFrameMs)),
        maxFps: Math.round(1000 / Math.max(0.5, minFrameMs)),
        avgFrameMs: Number(avgFrameMs.toFixed(2)),
        p99FrameMs: Number(p99FrameMs.toFixed(2)),
        avgSimMs: Number(avgSimMs.toFixed(2)),
        renderWidth: snap.renderWidth,
        renderHeight: snap.renderHeight,
        pixelRatio: snap.pixelRatio,
        drawCalls: snap.drawCalls,
        triangles: snap.triangles,
        geometries: snap.geometries,
        textures: snap.textures,
        gpuRenderer: snap.gpuRenderer,
        jsHeapMb: snap.jsHeapMb,
        frameSamples: allFrameMs.slice(-72),
      });
      setProgressPct(100);
    };

    const tick = (now: number) => {
      const rawDt = Math.min(0.05, Math.max(0.001, (now - lastTime) / 1000));
      lastTime = now;

      if (elapsed >= BENCHMARK_DURATION_SEC) {
        finishBenchmark();
        return;
      }

      elapsed += rawDt;

      // Prevent premature KO during benchmark so full 10s scene completes consistently
      if (engine.playerHp < 28) engine.playerHp = 82;
      if (engine.opponentHp < 28) engine.opponentHp = 82;
      if (engine.koPhase !== 'NONE' || engine.screen !== 'FIGHT') {
        engine.startBout({
          mode: 'AI_VS_AI',
          exhibitionIndex: 2,
          redBotMode: 'PRESSURE_BOXER',
        });
      }

      if (elapsed < 4.0) {
        if (stage === 0) {
          stage = 1;
          setPhaseLabel('PHASE 1 / 3 · STAND-UP STRIKING & CROWD LIGHTING');
        }
      } else if (elapsed < 5.3) {
        if (stage === 1) {
          stage = 2;
          setPhaseLabel('PHASE 2 / 3 · GUARD WEDGE -> HALF GUARD');
          triggerGroundStage('HALF_GUARD', 'CLOSED_GUARD', 'GUARD_WEDGE_PASS');
        }
      } else if (elapsed < 6.6) {
        if (stage === 2) {
          stage = 3;
          setPhaseLabel('PHASE 2 / 3 · KNEE-CUT PASS -> SIDE CONTROL');
          triggerGroundStage('SIDE_CONTROL', 'HALF_GUARD', 'KNEE_CUT_PASS');
        }
      } else if (elapsed < 7.8) {
        if (stage === 3) {
          stage = 4;
          setPhaseLabel('PHASE 2 / 3 · STEP-OVER -> FULL MOUNT');
          triggerGroundStage('MOUNT', 'SIDE_CONTROL', 'STEP_OVER_MOUNT');
        }
      } else if (stage === 4) {
        stage = 5;
        setPhaseLabel('PHASE 3 / 3 · TECHNICAL STANDUP & HIGH-TEMPO BLITZ');
        engine.playerPos = { x: -0.75, y: 0, z: 0 };
        engine.opponentPos = { x: 0.75, y: 0, z: 0 };
        engine.groundPosition = 'STANDING';
        engine.groundTransitionFrom = 'MOUNT';
        engine.groundTransitionTo = 'STANDING';
        engine.groundTransitionName = 'TECHNICAL_STANDUP';
        engine.groundTransitionDuration = 0.7;
        engine.groundTransitionTimer = 0.7;
      }

      const simStart = performance.now();
      accumulator += rawDt;
      while (accumulator >= fixedDt) {
        engine.step(fixedDt);
        accumulator -= fixedDt;
      }
      const simMs = performance.now() - simStart;

      // Sweeping showcase orbit during benchmark
      engine.cameraAzimuth += rawDt * 0.28;

      scene3d.render(engine.getRenderState3D(), now / 1000, rawDt);

      allFrameMs.push(rawDt * 1000);
      allSimMs.push(simMs);

      uiTimer += rawDt;
      if (uiTimer >= 0.1) {
        uiTimer = 0;
        setProgressPct(Math.min(99, Math.round((elapsed / BENCHMARK_DURATION_SEC) * 100)));
        setLiveStats(scene3d.getPerformanceStats(simMs));
      }

      rafId = requestAnimationFrame(tick);
    };

    rafId = requestAnimationFrame(tick);
    return () => {
      cancelAnimationFrame(rafId);
      resizeObserver.disconnect();
      scene3dRef.current = null;
      scene3d.dispose();
    };
  }, [runId]);

  const sparkPoints = (samples: number[]): string => {
    if (samples.length < 2) return '';
    return samples
      .map((ms, idx) => {
        const x = (idx / Math.max(1, samples.length - 1)) * 220;
        const clampedMs = Math.min(34, Math.max(2, ms));
        const y = 38 - (clampedMs / 34) * 34;
        return `${x.toFixed(1)},${y.toFixed(1)}`;
      })
      .join(' ');
  };

  return (
    <div className="relative h-full w-full bg-[#08090c] text-[#f5f4f5] overflow-hidden select-none">
      {/* Live 3D WebGL2 Canvas */}
      <div ref={mountRef} className="h-full w-full" />

      {/* Top Benchmark Banner */}
      <div className="pointer-events-none absolute inset-x-0 top-0 flex items-start justify-between gap-4 px-6 pt-5">
        <div className="bg-[#121318]/92 border border-white/12 px-5 py-3 max-w-[540px]">
          <div className="text-[11px] font-mono uppercase tracking-wider text-[#e8c34a]">
            CAGEBOUND 3D ENGINE BENCHMARK · 10S PASS
          </div>
          <div className="mt-1 font-display text-2xl font-extrabold tracking-wide text-[#f5f4f5]">
            {summary ? 'BENCHMARK COMPLETE' : phaseLabel}
          </div>
          <div className="mt-2 h-1.5 w-full bg-white/10 overflow-hidden">
            <div
              className="h-full bg-[#e52d3a] transition-[width] duration-100"
              style={{ width: `${progressPct}%` }}
            />
          </div>
        </div>

        {/* Live Telemetry Readout */}
        {liveStats && !summary && (
          <div className="bg-[#121318]/92 border border-white/12 px-4 py-3 font-mono text-xs tabular-nums min-w-[270px]">
            <div className="flex items-baseline justify-between gap-4">
              <span className="text-[#9e9ba3]">FPS / 1% LOW</span>
              <span className="text-[#f5f4f5] font-bold">
                {liveStats.fps} / {liveStats.onePercentLowFps}
              </span>
            </div>
            <div className="mt-1 flex items-baseline justify-between gap-4">
              <span className="text-[#9e9ba3]">FRAME / SIM</span>
              <span className="text-[#e8c34a]">
                {liveStats.frameTimeMs.toFixed(1)}ms / {liveStats.simStepMs.toFixed(2)}ms
              </span>
            </div>
            <div className="mt-1 flex items-baseline justify-between gap-4">
              <span className="text-[#9e9ba3]">INTERNAL RES</span>
              <span>
                {liveStats.renderWidth}×{liveStats.renderHeight}
              </span>
            </div>
            <div className="mt-1 flex items-baseline justify-between gap-4">
              <span className="text-[#9e9ba3]">CALLS / TRIS</span>
              <span>
                {liveStats.drawCalls} / {liveStats.triangles.toLocaleString()}
              </span>
            </div>
            <svg viewBox="0 0 220 40" className="mt-2 h-9 w-full bg-[#0a0b0f] border border-white/10">
              <line x1="0" y1="21" x2="220" y2="21" stroke="rgba(255,255,255,0.14)" strokeDasharray="3 3" />
              <polyline
                fill="none"
                stroke="#e8c34a"
                strokeWidth="1.6"
                points={sparkPoints(liveStats.frameHistoryMs)}
              />
            </svg>
          </div>
        )}
      </div>

      {/* Exit Button while running */}
      {!summary && (
        <div className="absolute bottom-5 right-6">
          <button
            type="button"
            onClick={onBack}
            className="px-4 py-2 text-xs font-semibold bg-[#121318]/92 border border-white/15 text-[#d4d2d8] hover:text-white cursor-pointer"
          >
            Cancel Benchmark
          </button>
        </div>
      )}

      {/* Results Overlay Modal */}
      {summary && (
        <div className="absolute inset-0 z-20 flex items-center justify-center bg-[#08090c]/80 px-6">
          <div className="w-full max-w-[740px] bg-[#14151a] border border-white/15 p-8">
            <div className="flex items-baseline justify-between border-b border-white/10 pb-4">
              <div>
                <div className="text-xs font-mono uppercase tracking-wider text-[#e8c34a]">
                  10.0s Octagon GPU + Grappling Stress Summary
                </div>
                <h2 className="mt-1 font-display text-3xl font-extrabold tracking-wide text-[#f5f4f5]">
                  BENCHMARK RESULTS
                </h2>
              </div>
              <span className="font-mono text-xs tabular-nums text-[#9e9ba3]">
                {summary.totalFrames} frames rendered
              </span>
            </div>

            <div className="mt-5 grid grid-cols-2 sm:grid-cols-4 gap-3 font-mono tabular-nums">
              <div className="bg-[#0e0f13] border border-white/10 p-3.5">
                <div className="text-[10px] text-[#9e9ba3]">AVERAGE FPS</div>
                <div className="mt-1 text-2xl font-bold text-[#f5f4f5]">{summary.avgFps}</div>
              </div>
              <div className="bg-[#0e0f13] border border-white/10 p-3.5">
                <div className="text-[10px] text-[#9e9ba3]">1% LOW FPS</div>
                <div className="mt-1 text-2xl font-bold text-[#e8c34a]">
                  {summary.onePercentLowFps}
                </div>
              </div>
              <div className="bg-[#0e0f13] border border-white/10 p-3.5">
                <div className="text-[10px] text-[#9e9ba3]">MIN / MAX FPS</div>
                <div className="mt-1 text-xl font-bold text-[#d4d2d8]">
                  {summary.minFps} / {summary.maxFps}
                </div>
              </div>
              <div className="bg-[#0e0f13] border border-white/10 p-3.5">
                <div className="text-[10px] text-[#9e9ba3]">FRAME / P99</div>
                <div className="mt-1 text-xl font-bold text-[#d4d2d8]">
                  {summary.avgFrameMs} / {summary.p99FrameMs}ms
                </div>
              </div>
            </div>

            <div className="mt-4 bg-[#0e0f13] border border-white/10 p-4 grid grid-cols-2 sm:grid-cols-3 gap-y-2.5 gap-x-4 font-mono text-xs tabular-nums">
              <div>
                <span className="text-[#8f8c96]">INTERNAL RES: </span>
                <span className="text-[#f5f4f5]">
                  {summary.renderWidth}×{summary.renderHeight} ({summary.pixelRatio} DPR)
                </span>
              </div>
              <div>
                <span className="text-[#8f8c96]">SIM STEP AVG: </span>
                <span className="text-[#f5f4f5]">{summary.avgSimMs} ms</span>
              </div>
              <div>
                <span className="text-[#8f8c96]">DRAW CALLS: </span>
                <span className="text-[#f5f4f5]">{summary.drawCalls}</span>
              </div>
              <div>
                <span className="text-[#8f8c96]">TRIANGLES: </span>
                <span className="text-[#f5f4f5]">{summary.triangles.toLocaleString()}</span>
              </div>
              <div>
                <span className="text-[#8f8c96]">GEO / TEX: </span>
                <span className="text-[#f5f4f5]">
                  {summary.geometries} / {summary.textures}
                </span>
              </div>
              <div>
                <span className="text-[#8f8c96]">JS HEAP: </span>
                <span className="text-[#f5f4f5]">
                  {summary.jsHeapMb !== null ? `${summary.jsHeapMb} MB` : 'N/A'}
                </span>
              </div>
              <div className="col-span-2 sm:col-span-3 text-[11px] text-[#aaa7ac] truncate">
                <span className="text-[#8f8c96]">GPU ADAPTER: </span>
                {summary.gpuRenderer}
              </div>
            </div>

            <div className="mt-4">
              <div className="text-[10px] font-mono text-[#8f8c96] mb-1">
                FINAL 72 FRAMES TIMING HISTORY (DASHED LINE = 16.6ms / 60Hz BUDGET)
              </div>
              <svg viewBox="0 0 220 40" className="h-14 w-full bg-[#0a0b0f] border border-white/10">
                <line
                  x1="0"
                  y1="21"
                  x2="220"
                  y2="21"
                  stroke="rgba(255,255,255,0.18)"
                  strokeDasharray="3 3"
                />
                <polyline
                  fill="none"
                  stroke="#e52d3a"
                  strokeWidth="1.5"
                  points={sparkPoints(summary.frameSamples)}
                />
              </svg>
            </div>

            <div className="mt-6 pt-5 border-t border-white/10 flex flex-wrap items-center justify-between gap-3">
              <div className="flex items-center gap-3">
                <button
                  type="button"
                  onClick={() => setRunId((v) => v + 1)}
                  className="px-5 py-2.5 text-sm font-semibold bg-[#e52d3a] hover:bg-[#f42e3e] text-white transition-colors cursor-pointer"
                >
                  Re-Run Benchmark
                </button>
                <button
                  type="button"
                  onClick={onOpenSettings}
                  className="px-4 py-2.5 text-sm font-medium bg-[#1f2027] hover:bg-[#2a2b34] border border-white/10 text-[#f5f4f5] transition-colors cursor-pointer"
                >
                  Graphics Settings
                </button>
              </div>
              <button
                type="button"
                onClick={onBack}
                className="px-5 py-2.5 text-sm font-semibold bg-[#f5f4f5] hover:bg-white text-[#08090c] transition-colors cursor-pointer"
              >
                Back to Menu
              </button>
            </div>
          </div>
        </div>
      )}
    </div>
  );
};
