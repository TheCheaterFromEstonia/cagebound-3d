import React, { useEffect, useState } from 'react';
import { CageboundEngine } from '../game/engine';
import { GameSettings, HudSnapshot, RenderPerformanceStats } from '../game/types';

const TRANSITION_LABELS: Record<string, string> = {
  GUARD_WEDGE_PASS: 'GUARD WEDGE PASS',
  KNEE_CUT_PASS: 'KNEE-CUT PASS',
  STEP_OVER_MOUNT: 'STEP-OVER MOUNT',
  UPA_BRIDGE_ESCAPE: 'UPA BRIDGE ESCAPE',
  SHRIMP_GUARD_RECOVERY: 'SHRIMP RECOVERY',
  KNEE_SHIELD_SHRIMP: 'KNEE-SHIELD SHRIMP',
  TECHNICAL_STANDUP: 'TECHNICAL STANDUP',
  SUBMISSION_ENTRY: 'SUBMISSION ENTRY',
};

interface FightHudProps {
  engine: CageboundEngine;
  settings: GameSettings;
  onPause: () => void;
  onExitToMenu?: () => void;
  contextLost: boolean;
  hudUpdateRef: React.MutableRefObject<(snapshot: HudSnapshot) => void>;
  perfUpdateRef: React.MutableRefObject<(stats: RenderPerformanceStats) => void>;
}

export const FightHud: React.FC<FightHudProps> = ({
  engine,
  settings,
  onPause,
  onExitToMenu,
  contextLost,
  hudUpdateRef,
  perfUpdateRef,
}) => {
  const [hud, setHud] = useState<HudSnapshot>(() => engine.getHudSnapshot());
  const [perfStats, setPerfStats] = useState<RenderPerformanceStats | null>(null);

  useEffect(() => {
    hudUpdateRef.current = setHud;
    perfUpdateRef.current = setPerfStats;
    return () => {
      hudUpdateRef.current = () => undefined;
      perfUpdateRef.current = () => undefined;
    };
  }, [hudUpdateRef, perfUpdateRef]);

  const pHpPct = Math.max(0, Math.min(100, hud.playerHp));
  const oHpPct = Math.max(0, Math.min(100, hud.opponentHp));
  const pStamPct = Math.max(
    0,
    Math.min(100, (hud.playerStamina / Math.max(1, hud.playerMaxStamina)) * 100)
  );
  const oStamPct = Math.max(
    0,
    Math.min(100, (hud.opponentStamina / Math.max(1, hud.opponentMaxStamina)) * 100)
  );
  const pPosturePct = Math.max(0, Math.min(100, hud.playerGuardPosture));
  const oPosturePct = Math.max(0, Math.min(100, hud.opponentGuardPosture));

  const playerStateText = hud.playerGuardBroken
    ? 'GUARD BROKEN'
    : hud.playerRocked
      ? 'ROCKED'
      : hud.groundPosition !== 'STANDING'
        ? hud.groundTopIsPlayer
          ? 'TOP CONTROL'
          : 'BOTTOM'
        : hud.playerGuarding
          ? 'GUARDING'
          : 'READY';

  const opponentStateText = hud.opponentGuardBroken
    ? 'GUARD BROKEN'
    : hud.opponentRocked
      ? 'ROCKED'
      : hud.opponentBlitzing
        ? 'BLITZ'
        : hud.groundPosition !== 'STANDING'
          ? !hud.groundTopIsPlayer
            ? 'TOP CONTROL'
            : 'BOTTOM'
          : hud.opponentGuarding
            ? 'GUARDING'
            : 'ACTIVE';

  const groundPosLabel =
    hud.groundPosition === 'CLOSED_GUARD'
      ? 'CLOSED GUARD'
      : hud.groundPosition === 'HALF_GUARD'
        ? 'HALF GUARD'
        : hud.groundPosition === 'SIDE_CONTROL'
          ? 'SIDE CONTROL'
          : hud.groundPosition === 'MOUNT'
            ? 'FULL MOUNT'
            : 'SUBMISSION HOLD';

  const activeTransitionLabel =
    hud.groundTransitionName !== 'NONE' && hud.groundTransitionProgress < 1
      ? TRANSITION_LABELS[hud.groundTransitionName] ?? ''
      : '';

  const canAttemptSub =
    hud.groundSubCooldown <= 0 &&
    ((hud.groundTopIsPlayer &&
      (hud.groundPosition === 'MOUNT' || hud.groundPosition === 'SIDE_CONTROL')) ||
      (!hud.groundTopIsPlayer &&
        hud.groundPosition === 'CLOSED_GUARD' &&
        !hud.groundTopPostured));

  const showPostureBadge =
    hud.groundPosition === 'CLOSED_GUARD' || hud.groundPosition === 'MOUNT';

  const postureLabel =
    hud.groundPosition === 'MOUNT'
      ? hud.groundTopPostured
        ? 'HIGH MOUNT'
        : 'LOW MOUNT'
      : hud.groundTopPostured
        ? 'POSTURED UP'
        : 'POSTURE BROKEN';

  const canSweepHere =
    !hud.groundTopIsPlayer &&
    (hud.groundPosition === 'CLOSED_GUARD' || hud.groundPosition === 'HALF_GUARD');

  const cursorInZone =
    hud.groundSkillCursor >= hud.groundSkillZoneStart &&
    hud.groundSkillCursor <= hud.groundSkillZoneStart + hud.groundSkillZoneWidth;

  const cursorInPerfect =
    hud.groundSkillCursor >= hud.groundSkillPerfectStart &&
    hud.groundSkillCursor <= hud.groundSkillPerfectStart + hud.groundSkillPerfectWidth;

  const bagSwingDeg = Math.round(
    (Math.hypot(hud.bagState.angleX, hud.bagState.angleZ) * 180) / Math.PI
  );

  const sparkPoints = (samples: number[]): string => {
    if (samples.length < 2) return '';
    return samples
      .map((ms, idx) => {
        const x = (idx / Math.max(1, samples.length - 1)) * 180;
        const clampedMs = Math.min(34, Math.max(2, ms));
        const y = 30 - (clampedMs / 34) * 26;
        return `${x.toFixed(1)},${y.toFixed(1)}`;
      })
      .join(' ');
  };

  return (
    <>

      {contextLost && (
        <div className="pointer-events-none absolute inset-0 z-20 flex items-center justify-center bg-[#08090c]/90">
          <div className="border border-white/15 bg-[#14151a] px-6 py-4 text-center">
            <div className="font-display text-2xl font-bold text-[#f5f4f5]">
              RESTORING 3D CONTEXT
            </div>
            <div className="mt-1 text-xs text-[#aaa7ac]">
              WebGL2 context interrupted; resuming arena broadcast...
            </div>
          </div>
        </div>
      )}

      {/* Broadcast HUD Top Bar (solid/alpha panels, no backdrop-filter over WebGL) */}
      <div className="pointer-events-none absolute inset-x-0 top-0 grid grid-cols-[minmax(0,1fr)_auto_minmax(0,1fr)] items-start gap-3 px-5 pt-4">
        {/* White Corner Fighter Card */}
        <div className="w-full min-w-0 max-w-[480px] bg-[#10141b]/95 border border-white/15 border-t-2 border-t-[#3b82f6] px-4 py-3 shadow-[0_8px_28px_rgba(0,0,0,0.28)]">
          <div className="flex items-baseline justify-between gap-3">
            <div className="flex items-baseline gap-2 min-w-0">
              <span className="font-display text-xl font-bold tracking-wide text-[#f5f4f5] truncate">
                BLUE CORNER
              </span>
              <span className="text-xs text-[#9e9ba3] truncate">
                {hud.playerSubtitle}
              </span>
            </div>
            <div className="flex items-center gap-2 font-mono text-xs tabular-nums shrink-0">
              <span
                className={
                  hud.playerGuardBroken
                    ? 'text-[#f42e3e] font-bold'
                    : hud.playerRocked
                      ? 'text-[#e8c34a] font-bold'
                      : hud.playerGuarding
                        ? 'text-[#f5f4f5]'
                        : 'text-[#aaa7ac]'
                }
              >
                {playerStateText}
              </span>
              {!hud.heavyBagMode && (
                <>
                  <span className="text-[#6d6b73]" aria-hidden="true">·</span>
                  <span className="text-[#f5f4f5] font-semibold">
                    {Math.ceil(hud.playerHp)} HP
                  </span>
                </>
              )}
            </div>
          </div>

          {!hud.heavyBagMode && (
            <>
              <div className="mt-2 flex items-center gap-1.5">
                <span className="w-9 shrink-0 font-mono text-[9px] font-semibold tracking-wider text-[#aeb4bf]">BLOCK</span>
                <div className="h-1.5 flex-1 bg-white/10 overflow-hidden">
                  <div
                    className="h-full bg-white transition-[width] duration-75"
                    style={{ width: `${pPosturePct}%` }}
                  />
                </div>
                <span className="w-6 text-right font-mono text-[10px] tabular-nums text-[#9e9ba3]">
                  {Math.round(hud.playerGuardPosture)}
                </span>
              </div>
              <div className="mt-1 h-2.5 w-full bg-white/10 overflow-hidden">
                <div
                  className="h-full bg-[#3b82f6] transition-[width] duration-75"
                  style={{ width: `${pHpPct}%` }}
                />
              </div>
            </>
          )}

          <div className="mt-1.5 flex items-center gap-1.5">
            <span className="w-9 shrink-0 font-mono text-[9px] font-semibold tracking-wider text-[#8f8c96]">STM</span>
            <div className="h-1.5 flex-1 bg-white/10 overflow-hidden">
              <div
                className="h-full bg-[#60a5fa] transition-[width] duration-75"
                style={{ width: `${pStamPct}%` }}
              />
            </div>
            <span className="w-6 text-right font-mono text-[10px] tabular-nums text-[#9e9ba3]">
              {Math.round(hud.playerStamina)}
            </span>
          </div>
        </div>

        {/* Center Pause, Range & FPS */}
        <div className="pointer-events-auto flex min-w-[132px] flex-col items-center gap-1 pt-0.5">
          <button
            type="button"
            onClick={onPause}
            className="px-3 py-1 text-[10px] font-semibold tracking-widest text-[#d4d2d8] bg-[#121318]/92 border border-white/15 hover:border-white/35 hover:text-white transition-colors whitespace-nowrap cursor-pointer"
          >
            PAUSE · ESC
          </button>
          <div className="flex items-center gap-2 border border-white/15 bg-[#121318]/92 px-2.5 py-0.5 font-mono text-[10px] font-medium tabular-nums text-[#f5f4f5]">
            <span>{hud.distanceMeters.toFixed(2)}m</span>
            {(settings.showFps || settings.showPerformanceMetrics) && (
              <>
                <span className="text-[#8f8c96]" aria-hidden="true">·</span>
                <span>{hud.fps} FPS</span>
              </>
            )}
          </div>
        </div>

        {/* Right Side: Heavy Bag Gym Telemetry OR Red Corner Fighter Card */}
        {hud.heavyBagMode ? (
          <div className="pointer-events-auto w-full max-w-[480px] justify-self-end bg-[#121318]/92 border border-white/12 px-4 py-2.5">
            <div className="flex items-baseline justify-between gap-3">
              <div className="flex items-baseline gap-2">
                <span className="font-display text-xl font-bold tracking-wide text-[#e8c34a]">
                  HEAVY BAG RIG
                </span>
                <span className="text-xs font-mono text-[#9e9ba3]">100 LB PHYSICS</span>
              </div>
              <div className="flex items-center gap-2">
                <button
                  type="button"
                  onClick={() => engine.resetHeavyBag()}
                  className="px-2.5 py-0.5 font-mono text-[11px] font-semibold bg-[#1f2027] hover:bg-[#2a2b34] border border-white/15 text-[#f5f4f5] cursor-pointer"
                >
                  Reset (X)
                </button>
                {onExitToMenu && (
                  <button
                    type="button"
                    onClick={onExitToMenu}
                    className="px-2.5 py-0.5 font-mono text-[11px] font-semibold bg-[#e52d3a] hover:bg-[#f42e3e] text-white cursor-pointer"
                  >
                    Exit
                  </button>
                )}
              </div>
            </div>

            <div className="mt-2.5 grid grid-cols-4 gap-2 font-mono text-xs tabular-nums">
              <div className="bg-[#0b0c10] border border-white/10 px-2.5 py-1.5">
                <div className="text-[9px] text-[#8f8c96]">FORCE</div>
                <div className="text-sm font-bold text-[#f5f4f5]">
                  {hud.bagState.lastImpactForce} N
                </div>
              </div>
              <div className="bg-[#0b0c10] border border-white/10 px-2.5 py-1.5">
                <div className="text-[9px] text-[#8f8c96]">PEAK</div>
                <div className="text-sm font-bold text-[#e8c34a]">
                  {hud.bagState.peakImpactForce} N
                </div>
              </div>
              <div className="bg-[#0b0c10] border border-white/10 px-2.5 py-1.5">
                <div className="text-[9px] text-[#8f8c96]">SWING</div>
                <div className="text-sm font-bold text-[#d4d2d8]">{bagSwingDeg}°</div>
              </div>
              <div className="bg-[#0b0c10] border border-white/10 px-2.5 py-1.5">
                <div className="text-[9px] text-[#8f8c96]">COMBO / HITS</div>
                <div className="text-sm font-bold text-[#f42e3e]">
                  x{hud.bagState.comboHits} / {hud.bagState.totalHits}
                </div>
              </div>
            </div>
          </div>
        ) : (
          <div className="w-full min-w-0 max-w-[480px] justify-self-end bg-[#10141b]/95 border border-white/15 border-t-2 border-t-[#e52d3a] px-4 py-3 shadow-[0_8px_28px_rgba(0,0,0,0.28)]">
            <div className="flex items-baseline justify-between gap-3">
              <div className="flex items-center gap-2 font-mono text-xs tabular-nums shrink-0">
                <span className="text-[#f5f4f5] font-semibold">
                  {Math.ceil(hud.opponentHp)} HP
                </span>
                <span className="text-[#6d6b73]" aria-hidden="true">·</span>
                <span
                  className={
                    hud.opponentGuardBroken
                      ? 'text-[#e8c34a] font-bold'
                      : hud.opponentRocked
                        ? 'text-[#e8c34a] font-bold'
                        : hud.opponentBlitzing
                          ? 'text-[#f42e3e] font-bold'
                          : 'text-[#aaa7ac]'
                  }
                >
                  {opponentStateText}
                </span>
              </div>
              <div className="flex items-baseline gap-2 min-w-0 justify-end">
                <span className="text-xs text-[#9e9ba3] truncate">
                  {hud.opponentStyle}
                </span>
                <span className="font-display text-xl font-bold tracking-wide text-[#f42e3e] truncate">
                  RED CORNER
                </span>
              </div>
            </div>

            <div className="mt-2 flex items-center gap-1.5">
              <span className="w-6 text-left font-mono text-[10px] tabular-nums text-[#9e9ba3]">
                {Math.round(hud.opponentGuardPosture)}
              </span>
              <div className="h-1.5 flex-1 bg-white/10 overflow-hidden flex justify-end">
                <div
                  className="h-full bg-white transition-[width] duration-75"
                  style={{ width: `${oPosturePct}%` }}
                />
              </div>
              <span className="w-9 shrink-0 text-right font-mono text-[9px] font-semibold tracking-wider text-[#aeb4bf]">BLOCK</span>
            </div>
            <div className="mt-1 h-2.5 w-full bg-white/10 overflow-hidden flex justify-end">
              <div
                className="h-full bg-[#e52d3a] transition-[width] duration-75"
                style={{ width: `${oHpPct}%` }}
              />
            </div>
            <div className="mt-1.5 flex items-center gap-1.5">
              <span className="w-6 text-left font-mono text-[10px] tabular-nums text-[#9e9ba3]">
                {Math.round(hud.opponentStamina)}
              </span>
              <div className="h-1.5 flex-1 bg-white/10 overflow-hidden flex justify-end">
                <div
                  className="h-full bg-[#f87171] transition-[width] duration-75"
                  style={{ width: `${oStamPct}%` }}
                />
              </div>
              <span className="w-9 shrink-0 text-right font-mono text-[9px] font-semibold tracking-wider text-[#8f8c96]">STM</span>
            </div>
          </div>
        )}
      </div>

      {/* UFC-style broadcast scorebug: compact floating fight clock and corner names. */}
      {hud.heavyBagMode ? (
        <div className="pointer-events-none fixed bottom-5 left-1/2 z-10 flex -translate-x-1/2 items-center gap-3 border border-white/15 border-l-2 border-l-[#e8c34a] bg-[#10141b]/95 px-4 py-2 shadow-[0_8px_28px_rgba(0,0,0,0.38)]">
          <span className="font-mono text-[9px] font-bold tracking-[0.18em] text-[#e8c34a]">TRAINING</span>
          <span className="font-mono text-xl font-bold tabular-nums text-white">
            {Math.floor(hud.boutTime).toString().padStart(2, '0')}s
          </span>
          <span className="font-display text-sm font-bold tracking-wide text-[#d4d7de]">HEAVY BAG</span>
        </div>
      ) : (
        <div className="pointer-events-none fixed bottom-5 left-1/2 z-10 grid w-[calc(100%-2rem)] max-w-[430px] -translate-x-1/2 grid-cols-[minmax(0,1fr)_auto_minmax(0,1fr)] items-stretch overflow-hidden border border-white/20 bg-[#10141b]/96 shadow-[0_10px_32px_rgba(0,0,0,0.42)]">
          <div className="flex min-w-0 flex-col justify-center border-l-[3px] border-l-[#3b82f6] bg-[#172338] px-3 py-2">
            <span className="font-mono text-[8px] font-bold uppercase tracking-[0.2em] text-[#8fbaff]">BLUE CORNER</span>
            <span className="truncate font-display text-[21px] font-extrabold uppercase italic leading-[0.95] tracking-tight text-white">{hud.playerName}</span>
          </div>
          <div className="flex min-w-[98px] flex-col items-center justify-center border-x border-white/15 bg-[#090d14] px-3 py-1.5">
            <span className="whitespace-nowrap font-mono text-[8px] font-bold tracking-[0.18em] text-[#aeb4bf]">
              ROUND {hud.round} / {hud.totalRounds}
            </span>
            <span className="whitespace-nowrap font-display text-[30px] font-extrabold leading-[0.9] tracking-tight tabular-nums text-white">
              {hud.roundBreakTimer > 0
                ? 'BREAK ' + Math.ceil(hud.roundBreakTimer)
                : Math.floor(Math.ceil(hud.boutTime) / 60).toString().padStart(2, '0') + ':' + (Math.ceil(hud.boutTime) % 60).toString().padStart(2, '0')}
            </span>
          </div>
          <div className="flex min-w-0 flex-col justify-center border-r-[3px] border-r-[#e52d3a] bg-[#321a20] px-3 py-2 text-right">
            <span className="font-mono text-[8px] font-bold uppercase tracking-[0.2em] text-[#ff9aa3]">RED CORNER</span>
            <span className="truncate font-display text-[21px] font-extrabold uppercase italic leading-[0.95] tracking-tight text-white">{hud.opponentName}</span>
          </div>
        </div>
      )}

      {/* Detailed Live Performance Telemetry Overlay (Top-Left below Fighter Card) */}
      {settings.showPerformanceMetrics && perfStats && (
        <div className="pointer-events-none absolute left-5 top-[112px] w-[240px] bg-[#121318]/92 border border-white/12 px-3.5 py-2.5 font-mono text-[10px] tabular-nums">
          <div className="flex items-baseline justify-between text-[11px] border-b border-white/10 pb-1">
            <span className="text-[#e8c34a] font-bold">PERF TELEMETRY</span>
            <span className="text-[#f5f4f5] font-bold">
              {perfStats.fps} FPS ({perfStats.onePercentLowFps} 1%)
            </span>
          </div>
          <div className="mt-1.5 space-y-0.5 text-[#b7b4bc]">
            <div className="flex justify-between">
              <span className="text-[#8f8c96]">FRAME / SIM</span>
              <span>
                {perfStats.frameTimeMs.toFixed(1)}ms / {perfStats.simStepMs.toFixed(2)}ms
              </span>
            </div>
            <div className="flex justify-between">
              <span className="text-[#8f8c96]">RES / DPR</span>
              <span>
                {perfStats.renderWidth}×{perfStats.renderHeight} @ {perfStats.pixelRatio}×
              </span>
            </div>
            <div className="flex justify-between">
              <span className="text-[#8f8c96]">CALLS / TRIS</span>
              <span>
                {perfStats.drawCalls} / {perfStats.triangles.toLocaleString()}
              </span>
            </div>
            <div className="flex justify-between">
              <span className="text-[#8f8c96]">GEO / TEX</span>
              <span>
                {perfStats.geometries} / {perfStats.textures}
                {perfStats.jsHeapMb !== null ? ` · ${perfStats.jsHeapMb}MB` : ''}
              </span>
            </div>
            <div className="truncate text-[9px] text-[#8f8c96] pt-0.5">
              {perfStats.gpuRenderer}
            </div>
          </div>
          <svg viewBox="0 0 180 32" className="mt-1.5 h-7 w-full bg-[#090a0d] border border-white/10">
            <line
              x1="0"
              y1="17"
              x2="180"
              y2="17"
              stroke="rgba(255,255,255,0.16)"
              strokeDasharray="2 2"
            />
            <polyline
              fill="none"
              stroke="#e8c34a"
              strokeWidth="1.4"
              points={sparkPoints(perfStats.frameHistoryMs)}
            />
          </svg>
        </div>
      )}

      {/* Live Dramatic Callout Banner */}
      {hud.calloutTimer > 0 && hud.calloutText && (
        <div className="pointer-events-none absolute inset-x-0 top-[118px] flex justify-center">
          <div
            className="bg-[#121318]/92 border border-white/15 px-5 py-1.5 font-display text-2xl font-extrabold tracking-widest uppercase"
            style={{ color: hud.calloutColor }}
          >
            {hud.calloutText}
          </div>
        </div>
      )}

      {/* Takedown Defense Sprawl Skill-Check Panel */}
      {hud.takedownDefenseActive && hud.groundPosition === 'STANDING' && hud.koPhase === 'NONE' && (
        <div className="pointer-events-none absolute inset-x-0 bottom-[102px] flex justify-center px-4">
          <div
            className={`w-full max-w-[460px] bg-[#121318]/94 border px-4 py-3 ${
              hud.takedownDefenseMissed ? 'border-[#e52d3a]' : 'border-[#e8c34a]'
            }`}
          >
            <div className="flex items-baseline justify-between gap-3 text-xs">
              <span
                className={`font-display text-base font-bold tracking-wider ${
                  hud.takedownDefenseMissed ? 'text-[#f42e3e]' : 'text-[#e8c34a]'
                }`}
              >
                TAKEDOWN INCOMING · SPRAWL CHECK
              </span>
              <span className="font-mono text-[11px] text-[#f5f4f5]">
                {hud.takedownDefenseMissed ? 'SPRAWL MISSED!' : 'PRESS [T] IN GREEN ZONE'}
              </span>
            </div>

            <div className="mt-2 relative h-4 w-full bg-white/10 border border-white/20 overflow-hidden">
              <div
                className="absolute inset-y-0 bg-[#22c55e]/75 border-x border-[#4ade80]"
                style={{
                  left: `${hud.groundSkillZoneStart}%`,
                  width: `${hud.groundSkillZoneWidth}%`,
                }}
              />
              <div
                className={`absolute inset-y-0 w-2 -ml-[4px] ${
                  cursorInZone ? 'bg-[#ffffff] shadow-[0_0_10px_#4ade80]' : 'bg-[#f5f4f5]'
                }`}
                style={{ left: `${Math.max(1, Math.min(99, hud.groundSkillCursor))}%` }}
              />
            </div>

            <div className="mt-1.5 flex items-center justify-between text-[10px] font-mono text-[#b7b4bc]">
              <span>READ THE LEVEL CHANGE · TIME [T] TO STUFF DOUBLE-LEG</span>
              <span>SPRAWL</span>
            </div>
          </div>
        </div>
      )}

      {/* Ground Grappling & Interactive Skill-Check Panel */}
      {hud.groundPosition !== 'STANDING' && hud.koPhase === 'NONE' && (
        <div className="pointer-events-none absolute inset-x-0 bottom-[96px] flex justify-center px-4">
          <div
            className={`w-full max-w-[520px] bg-[#121318]/94 border px-4 py-3 ${
              hud.groundPosition === 'SUBMISSION'
                ? 'border-[#e52d3a]/70'
                : 'border-[#e8c34a]/50'
            }`}
          >
            <div className="flex flex-wrap items-baseline justify-between gap-2 text-xs">
              <div className="flex items-center gap-2">
                <span
                  className={`font-display text-base font-bold tracking-wider ${
                    hud.groundPosition === 'SUBMISSION' ? 'text-[#f42e3e]' : 'text-[#e8c34a]'
                  }`}
                >
                  {groundPosLabel} ·{' '}
                  {hud.groundPosition === 'SUBMISSION'
                    ? hud.submissionAttackerIsPlayer
                      ? 'LOCKING HOLD'
                      : 'DEFENDING HOLD'
                    : hud.groundTopIsPlayer
                      ? 'TOP CONTROL'
                      : 'BOTTOM'}
                </span>
                {showPostureBadge && (
                  <span
                    className={`border px-1.5 py-0.5 font-mono text-[9px] font-bold tracking-wider ${
                      hud.groundTopPostured
                        ? 'border-[#e8c34a]/50 bg-[#e8c34a]/15 text-[#e8c34a]'
                        : 'border-[#4ade80]/45 bg-[#22c55e]/15 text-[#4ade80]'
                    }`}
                  >
                    {postureLabel}
                  </span>
                )}
              </div>
              <span className="font-mono text-[11px] tabular-nums text-[#d4d2d8]">
                {activeTransitionLabel
                  ? `TRANSITIONING: ${activeTransitionLabel}`
                  : hud.groundPosition === 'SUBMISSION'
                    ? hud.submissionAttackerIsPlayer
                      ? 'Time [T] Green · Gold Deep Lock'
                      : 'Time [T] Green · Gold Reversal'
                    : hud.groundTopIsPlayer
                      ? hud.groundPosition === 'CLOSED_GUARD' && !hud.groundTopPostured
                        ? 'Time [T] Posture Up · J/K Light GnP'
                        : `J/K GnP · Time [T] Pass${canAttemptSub ? ' · [G] Submit' : ''}`
                      : `Hold Shift Defend · Time [T] ${
                          canSweepHere ? 'Escape / Gold Sweep' : 'Escape'
                        }${canAttemptSub ? ' · [G] Submit' : ''}`}
              </span>
            </div>

            {/* Interactive Skill-Check Bar: press T inside green window (gold center = perfect) */}
            <div className="mt-2 relative h-3.5 w-full bg-white/10 border border-white/15 overflow-hidden">
              <div
                className="absolute inset-y-0 bg-[#22c55e]/60 border-x border-[#4ade80]"
                style={{
                  left: `${hud.groundSkillZoneStart}%`,
                  width: `${hud.groundSkillZoneWidth}%`,
                }}
              />
              <div
                className="absolute inset-y-0 bg-[#e8c34a]/90 border-x border-[#fef08a]"
                style={{
                  left: `${hud.groundSkillPerfectStart}%`,
                  width: `${hud.groundSkillPerfectWidth}%`,
                }}
              />
              <div
                className={`absolute inset-y-0 w-1.5 -ml-[3px] ${
                  cursorInPerfect
                    ? 'bg-[#fef9c3] shadow-[0_0_10px_#e8c34a]'
                    : cursorInZone
                      ? 'bg-[#ffffff] shadow-[0_0_8px_#4ade80]'
                      : 'bg-[#f5f4f5]'
                }`}
                style={{ left: `${Math.max(1, Math.min(99, hud.groundSkillCursor))}%` }}
              />
            </div>

            {hud.groundPosition === 'SUBMISSION' ? (
              <div className="mt-2 flex items-center gap-2">
                <span className="font-mono text-[10px] text-[#f42e3e] shrink-0">
                  LOCK {Math.round(hud.submissionProgress)}%
                </span>
                <div className="h-1.5 flex-1 bg-white/10 overflow-hidden">
                  <div
                    className="h-full bg-[#e52d3a] transition-[width] duration-75"
                    style={{ width: `${Math.max(0, Math.min(100, hud.submissionProgress))}%` }}
                  />
                </div>
              </div>
            ) : (
              <div className="mt-1.5 flex items-center justify-between text-[10px] font-mono tabular-nums text-[#9e9ba3]">
                <span>
                  {hud.groundSubCooldown > 0
                    ? `SUB LOCKED ${hud.groundSubCooldown.toFixed(1)}s · `
                    : ''}
                  {canSweepHere
                    ? 'GOLD CENTER = SWEEP TO TOP'
                    : 'MISS DOES NOT RE-ROLL · TIME [T]'}
                </span>
                <span>ADV {Math.round(hud.groundProgress)}%</span>
              </div>
            )}

            {hud.groundStallProgress > 0.25 && (
              <div className="mt-1.5 flex items-center gap-2">
                <span className="font-mono text-[9px] tracking-wider text-[#aeb4bf] shrink-0">
                  {hud.groundStallProgress > 0.7 ? 'REF STAND-UP!' : 'STALL'}
                </span>
                <div className="h-1 flex-1 bg-white/10 overflow-hidden">
                  <div
                    className={`h-full transition-[width] duration-75 ${
                      hud.groundStallProgress > 0.7 ? 'bg-[#e8c34a]' : 'bg-white/45'
                    }`}
                    style={{ width: `${Math.max(0, Math.min(100, hud.groundStallProgress * 100))}%` }}
                  />
                </div>
              </div>
            )}
          </div>
        </div>
      )}

      {/* Lower-Left Live Play Callout & Controls Hint */}
      <div className="pointer-events-none absolute bottom-5 left-5 z-10 flex max-w-[380px] flex-col items-start gap-1.5">
        {hud.fightMessage && (
          <div className="border border-white/15 bg-[#10141b]/92 px-3.5 py-1 text-[10px] font-semibold leading-snug tracking-[0.16em] text-[#d4d7de]">
            {hud.fightMessage}
          </div>
        )}

        {hud.koPhase === 'FALL' || hud.koPhase === 'SETTLE' ? (
          <div className="text-xs font-medium text-[#e8c34a] tracking-wide">
            Press Space or click to continue to official result
          </div>
        ) : (
          !hud.aiVsAiMode && (
            <div className="flex flex-wrap items-center justify-start gap-x-2.5 gap-y-0.5 border border-white/10 bg-[#08090c]/88 px-2.5 py-1 text-[10px] leading-snug text-[#b4b1ba]">
              <span>W / A / S / D Circle</span>
              <span aria-hidden="true">·</span>
              <span>Hold Shift Block</span>
              <span aria-hidden="true">·</span>
              <span>{settings.keyboardOnly ? 'J Jab / K Cross' : 'LMB or J Jab / RMB or K Cross'}</span>
              <span aria-hidden="true">·</span>
              <span>Q / E Hooks</span>
              <span aria-hidden="true">·</span>
              <span>R / F Kicks</span>
              <span aria-hidden="true">·</span>
              {hud.heavyBagMode ? (
                <span>X Reset Bag</span>
              ) : (
                <>
                  <span>T Takedown / Pass</span>
                  <span aria-hidden="true">·</span>
                  <span>G Submit</span>
                </>
              )}
            </div>
          )
        )}
      </div>
    </>
  );
};
