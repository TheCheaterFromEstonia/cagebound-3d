import React, { useEffect, useRef, useState } from 'react';
import { CageboundEngine } from '../game/engine';
import { CageboundScene3D } from '../game/scene3d';
import { GameSettings, HudSnapshot, RenderPerformanceStats } from '../game/types';

interface FightArenaProps {
  engine: CageboundEngine;
  hud: HudSnapshot;
  settings: GameSettings;
  onHudUpdate: (snapshot: HudSnapshot) => void;
  onPause: () => void;
  onExitToMenu?: () => void;
  isPaused: boolean;
}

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

export const FightArena: React.FC<FightArenaProps> = ({
  engine,
  hud,
  settings,
  onHudUpdate,
  onPause,
  onExitToMenu,
  isPaused,
}) => {
  const mountRef = useRef<HTMLDivElement | null>(null);
  const sceneRef = useRef<CageboundScene3D | null>(null);
  const settingsRef = useRef<GameSettings>(settings);
  settingsRef.current = settings;
  const isPausedRef = useRef(isPaused);
  isPausedRef.current = isPaused;

  const [contextLost, setContextLost] = useState(false);
  const [perfStats, setPerfStats] = useState<RenderPerformanceStats | null>(null);

  // Sync keyboard inputs (W/A/S/D XZ movement, Shift Block, T Takedown, X Reset Bag, Strikes)
  useEffect(() => {
    const handleKeyDown = (e: KeyboardEvent) => {
      if (e.code === 'Escape') {
        if (!e.repeat) {
          e.preventDefault();
          onPause();
        }
        return;
      }

      if (engine.screen !== 'FIGHT') return;

      if (e.code === 'Space' && !e.repeat) {
        if (engine.skipKoPresentation()) {
          e.preventDefault();
          return;
        }
      }

      engine.keysDown.add(e.code);
      if (e.repeat || engine.aiVsAiMode) return;

      switch (e.code) {
        case 'KeyQ':
          engine.requestPlayerAttack('LEFT HOOK');
          break;
        case 'KeyE':
          engine.requestPlayerAttack('RIGHT HOOK');
          break;
        case 'KeyR':
          engine.requestPlayerAttack('FRONT KICK');
          break;
        case 'KeyF':
          engine.requestPlayerAttack('REAR KICK');
          break;
        case 'KeyJ':
          engine.requestPlayerAttack('JAB');
          break;
        case 'KeyK':
          engine.requestPlayerAttack('CROSS');
          break;
        case 'KeyT':
          engine.requestPlayerTakedown();
          break;
        case 'KeyG':
          engine.requestPlayerSubmission();
          break;
        case 'KeyX':
          if (engine.heavyBagMode) {
            engine.resetHeavyBag();
          }
          break;
      }
    };

    const handleKeyUp = (e: KeyboardEvent) => {
      engine.keysDown.delete(e.code);
    };

    const handleBlur = () => {
      engine.keysDown.clear();
    };

    window.addEventListener('keydown', handleKeyDown);
    window.addEventListener('keyup', handleKeyUp);
    window.addEventListener('blur', handleBlur);
    return () => {
      window.removeEventListener('keydown', handleKeyDown);
      window.removeEventListener('keyup', handleKeyUp);
      window.removeEventListener('blur', handleBlur);
      engine.keysDown.clear();
    };
  }, [engine, onPause]);

  // Apply live graphics updates (resolutionScale, shadowsEnabled, crowdDetail) without tearing down WebGL context
  useEffect(() => {
    sceneRef.current?.applyGraphicsSettings(settings);
  }, [settings]);

  // Mount Three.js 3D WebGL2 Renderer + Fixed 60Hz Simulation Loop (rebuilds only when MSAA toggles)
  useEffect(() => {
    const container = mountRef.current;
    if (!container) return;

    const scene3d = new CageboundScene3D(
      container,
      () => setContextLost(true),
      () => setContextLost(false),
      settingsRef.current
    );
    scene3d.applyGraphicsSettings(settingsRef.current);
    sceneRef.current = scene3d;

    const resizeObserver = new ResizeObserver(() => {
      scene3d.resize();
    });
    resizeObserver.observe(container);

    let rafId = 0;
    let lastTime = performance.now();
    let accumulator = 0;
    const fixedDt = 1 / 60;
    let fpsFrames = 0;
    let fpsTimer = 0;
    let hudSyncTimer = 0;
    let perfSyncTimer = 0;
    let lastSimMs = 0;

    const tick = (now: number) => {
      const rawDt = Math.min(0.05, Math.max(0.001, (now - lastTime) / 1000));
      lastTime = now;

      fpsFrames += 1;
      fpsTimer += rawDt;
      if (fpsTimer >= 0.4) {
        engine.fps = Math.round(fpsFrames / fpsTimer);
        fpsFrames = 0;
        fpsTimer = 0;
      }

      if (!isPausedRef.current && engine.screen === 'FIGHT') {
        const simStart = performance.now();
        accumulator += rawDt;
        while (accumulator >= fixedDt) {
          engine.step(fixedDt);
          accumulator -= fixedDt;
        }
        lastSimMs = performance.now() - simStart;
      }

      if (!isPausedRef.current) {
        scene3d.render(engine.getRenderState3D(), now / 1000, rawDt);
      }

      hudSyncTimer += rawDt;
      if (hudSyncTimer >= 0.05) {
        hudSyncTimer = 0;
        onHudUpdate(engine.getHudSnapshot());
      }

      perfSyncTimer += rawDt;
      if (settingsRef.current.showPerformanceMetrics && perfSyncTimer >= 0.16) {
        perfSyncTimer = 0;
        setPerfStats(scene3d.getPerformanceStats(lastSimMs));
      }

      rafId = requestAnimationFrame(tick);
    };

    rafId = requestAnimationFrame(tick);
    return () => {
      cancelAnimationFrame(rafId);
      resizeObserver.disconnect();
      scene3d.dispose();
      sceneRef.current = null;
    };
  }, [engine, onHudUpdate, settings.antialiasEnabled]);

  const handleMouseDown = (e: React.MouseEvent<HTMLDivElement>) => {
    if (isPaused || engine.screen !== 'FIGHT') return;
    if (engine.skipKoPresentation()) return;
    if (engine.aiVsAiMode || settings.keyboardOnly) return;

    if (e.button === 0) {
      engine.requestPlayerAttack('JAB');
    } else if (e.button === 2) {
      e.preventDefault();
      engine.requestPlayerAttack('CROSS');
    }
  };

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
    (hud.groundTopIsPlayer &&
      (hud.groundPosition === 'MOUNT' ||
        hud.groundPosition === 'SIDE_CONTROL' ||
        hud.groundPosition === 'HALF_GUARD')) ||
    (!hud.groundTopIsPlayer && hud.groundPosition === 'CLOSED_GUARD');

  const cursorInZone =
    hud.groundSkillCursor >= hud.groundSkillZoneStart &&
    hud.groundSkillCursor <= hud.groundSkillZoneStart + hud.groundSkillZoneWidth;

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
    <div
      onMouseDown={handleMouseDown}
      onContextMenu={(e) => e.preventDefault()}
      className="relative h-full w-full bg-[#08090c] select-none overflow-hidden cursor-crosshair"
    >
      {/* Isolated WebGL2 Mount Container (Zero children / Zero backdrop-blur) */}
      <div ref={mountRef} className="h-full w-full" />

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
      <div className="pointer-events-none absolute inset-x-0 top-0 flex items-start justify-between gap-4 px-5 pt-4">
        {/* White Corner Fighter Card */}
        <div className="w-[38%] max-w-[430px] bg-[#121318]/92 border border-white/12 px-4 py-2.5">
          <div className="flex items-baseline justify-between gap-3">
            <div className="flex items-baseline gap-2 min-w-0">
              <span className="font-display text-xl font-bold tracking-wide text-[#f5f4f5] truncate">
                {hud.playerName}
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
            <div className="mt-2 h-2.5 w-full bg-white/10 overflow-hidden">
              <div
                className="h-full bg-[#f2f2f4] transition-[width] duration-75"
                style={{ width: `${pHpPct}%` }}
              />
            </div>
          )}

          <div className="mt-1.5 grid grid-cols-2 gap-2 items-center">
            <div className="flex items-center gap-1.5">
              <span className="font-mono text-[9px] text-[#8f8c96]">STM</span>
              <div className="h-1.5 flex-1 bg-white/10 overflow-hidden">
                <div
                  className="h-full bg-[#94a3b8] transition-[width] duration-75"
                  style={{ width: `${pStamPct}%` }}
                />
              </div>
              <span className="font-mono text-[10px] tabular-nums text-[#9e9ba3] w-6 text-right">
                {Math.round(hud.playerStamina)}
              </span>
            </div>

            <div className="flex items-center gap-1.5">
              <span className="font-mono text-[9px] text-[#8f8c96]">GRD</span>
              <div className="h-1.5 flex-1 bg-white/10 overflow-hidden">
                <div
                  className={`h-full transition-[width] duration-75 ${
                    hud.playerGuardBroken || pPosturePct < 30 ? 'bg-[#f42e3e]' : 'bg-[#e8c34a]'
                  }`}
                  style={{ width: `${pPosturePct}%` }}
                />
              </div>
              <span className="font-mono text-[10px] tabular-nums text-[#9e9ba3] w-6 text-right">
                {Math.round(hud.playerGuardPosture)}
              </span>
            </div>
          </div>
        </div>

        {/* Center Pause, Range & FPS */}
        <div className="pointer-events-auto flex flex-col items-center gap-1 pt-0.5">
          <button
            type="button"
            onClick={onPause}
            className="px-3.5 py-1 text-xs font-medium text-[#d4d2d8] bg-[#121318]/92 border border-white/15 hover:border-white/35 hover:text-white transition-colors whitespace-nowrap shrink-0 cursor-pointer"
          >
            Pause (Esc)
          </button>
          <div className="flex items-center gap-2 font-mono text-[11px] tabular-nums text-[#8f8c96]">
            <span>{hud.distanceMeters.toFixed(2)}m</span>
            {(settings.showFps || settings.showPerformanceMetrics) && (
              <>
                <span aria-hidden="true">·</span>
                <span>{hud.fps} FPS</span>
              </>
            )}
          </div>
        </div>

        {/* Right Side: Heavy Bag Gym Telemetry OR Red Corner Fighter Card */}
        {hud.heavyBagMode ? (
          <div className="pointer-events-auto w-[38%] max-w-[430px] bg-[#121318]/92 border border-white/12 px-4 py-2.5">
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
          <div className="w-[38%] max-w-[430px] bg-[#121318]/92 border border-white/12 px-4 py-2.5">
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
                  {hud.opponentName}
                </span>
              </div>
            </div>

            <div className="mt-2 h-2.5 w-full bg-white/10 overflow-hidden flex justify-end">
              <div
                className="h-full bg-[#e52d3a] transition-[width] duration-75"
                style={{ width: `${oHpPct}%` }}
              />
            </div>

            <div className="mt-1.5 grid grid-cols-2 gap-2 items-center">
              <div className="flex items-center gap-1.5">
                <span className="font-mono text-[10px] tabular-nums text-[#9e9ba3] w-6 text-left">
                  {Math.round(hud.opponentGuardPosture)}
                </span>
                <div className="h-1.5 flex-1 bg-white/10 overflow-hidden flex justify-end">
                  <div
                    className={`h-full transition-[width] duration-75 ${
                      hud.opponentGuardBroken || oPosturePct < 30 ? 'bg-[#f42e3e]' : 'bg-[#e8c34a]'
                    }`}
                    style={{ width: `${oPosturePct}%` }}
                  />
                </div>
                <span className="font-mono text-[9px] text-[#8f8c96]">GRD</span>
              </div>

              <div className="flex items-center gap-1.5">
                <span className="font-mono text-[10px] tabular-nums text-[#9e9ba3] w-6 text-left">
                  {Math.round(hud.opponentStamina)}
                </span>
                <div className="h-1.5 flex-1 bg-white/10 overflow-hidden flex justify-end">
                  <div
                    className="h-full bg-[#a1a1aa] transition-[width] duration-75"
                    style={{ width: `${oStamPct}%` }}
                  />
                </div>
                <span className="font-mono text-[9px] text-[#8f8c96]">STM</span>
              </div>
            </div>
          </div>
        )}
      </div>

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
            <div className="flex items-baseline justify-between gap-3 text-xs">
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
              <span className="font-mono text-[11px] tabular-nums text-[#d4d2d8]">
                {activeTransitionLabel
                  ? `TRANSITIONING: ${activeTransitionLabel}`
                  : hud.groundPosition === 'SUBMISSION'
                    ? hud.submissionAttackerIsPlayer
                      ? 'Time [T] in Green Zone to Tap Him'
                      : 'Time [T] in Green Zone to Escape'
                    : hud.groundTopIsPlayer
                      ? `J/K GnP · Time [T] Pass${canAttemptSub ? ' · [G] Submit' : ''}`
                      : `Hold Shift Defend · Time [T] Escape${canAttemptSub ? ' · [G] Submit' : ''}`}
              </span>
            </div>

            {/* Interactive Skill-Check Bar: press T inside green window */}
            <div className="mt-2 relative h-3.5 w-full bg-white/10 border border-white/15 overflow-hidden">
              <div
                className="absolute inset-y-0 bg-[#22c55e]/65 border-x border-[#4ade80]"
                style={{
                  left: `${hud.groundSkillZoneStart}%`,
                  width: `${hud.groundSkillZoneWidth}%`,
                }}
              />
              <div
                className={`absolute inset-y-0 w-1.5 -ml-[3px] ${
                  cursorInZone ? 'bg-[#ffffff] shadow-[0_0_8px_#4ade80]' : 'bg-[#f5f4f5]'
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
                <span>PRESS [T] WHEN CURSOR ENTERS GREEN ZONE (SPAM COSTS STAMINA)</span>
                <span>ADV {Math.round(hud.groundProgress)}%</span>
              </div>
            )}
          </div>
        </div>
      )}

      {/* Lower-Center Round Clock & Live Play Callout */}
      <div className="pointer-events-none absolute inset-x-0 bottom-4 flex flex-col items-center gap-1.5 px-4">
        <div className="flex items-center gap-4 bg-[#121318]/94 border border-white/15 px-5 py-1.5">
          <span className="font-display text-sm font-bold tracking-wider text-[#e52d3a]">
            {hud.heavyBagMode ? 'HEAVY BAG GYM' : `ROUND ${hud.round} / ${hud.totalRounds}`}
          </span>
          <span className="text-white/20" aria-hidden="true">|</span>
          <span className="font-mono text-lg font-bold tabular-nums text-[#f5f4f5]">
            {hud.heavyBagMode
              ? `${Math.floor(hud.boutTime).toString().padStart(2, '0')}s`
              : hud.roundBreakTimer > 0
                ? `BREAK ${Math.ceil(hud.roundBreakTimer)}s`
                : `${Math.ceil(hud.boutTime).toString().padStart(2, '0')}s`}
          </span>
          <span className="text-white/20" aria-hidden="true">|</span>
          <span className="text-xs font-medium tracking-wide text-[#d4d2d8]">
            {hud.fightMessage}
          </span>
        </div>

        {hud.koPhase === 'FALL' || hud.koPhase === 'SETTLE' ? (
          <div className="text-xs font-medium text-[#e8c34a] tracking-wide">
            Press Space or click to continue to official result
          </div>
        ) : (
          !hud.aiVsAiMode && (
            <div className="flex flex-wrap items-center justify-center gap-x-3 gap-y-1 text-[11px] text-[#b4b1ba] bg-[#08090c]/80 px-3 py-0.5">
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
    </div>
  );
};
