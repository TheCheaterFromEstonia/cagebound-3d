import React, { useEffect, useRef, useState } from 'react';
import { CageboundEngine } from '../game/engine';
import { CageboundScene3D } from '../game/scene3d';
import { interpolateRenderState3D } from '../game/engine/interpolation';
import { FightHud } from './FightHud';
import { GameSettings, HudSnapshot, RenderPerformanceStats } from '../game/types';

interface FightArenaProps {
  engine: CageboundEngine;
  settings: GameSettings;
  onPause: () => void;
  onExitToMenu?: () => void;
  isPaused: boolean;
}

export const FightArena: React.FC<FightArenaProps> = ({
  engine,
  settings,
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
  const hudUpdateRef = useRef<(snapshot: HudSnapshot) => void>(() => undefined);
  const perfUpdateRef = useRef<(stats: RenderPerformanceStats) => void>(() => undefined);

  // Set when the canvas needs one frame even though the fight is paused
  const needsRedrawRef = useRef(true);

  const [contextLost, setContextLost] = useState(false);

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
        if (engine.requestPlayerSlip()) {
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
    needsRedrawRef.current = true;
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
    needsRedrawRef.current = true;

    const resizeObserver = new ResizeObserver(() => {
      scene3d.resize();
      needsRedrawRef.current = true;
    });
    resizeObserver.observe(container);

    let rafId = 0;
    let lastTime = performance.now();
    let accumulator = 0;
    const fixedDt = 1 / 60;
    let previousRenderState = engine.getRenderState3D();
    let currentRenderState = previousRenderState;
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
          previousRenderState = currentRenderState;
          engine.step(fixedDt);
          currentRenderState = engine.getRenderState3D();
          accumulator -= fixedDt;
        }
        lastSimMs = performance.now() - simStart;
      } else if (engine.screen !== 'FIGHT') {
        // Keep menu/transition state current when the fixed fight simulation is idle.
        previousRenderState = engine.getRenderState3D();
        currentRenderState = previousRenderState;
      }

      if (!isPausedRef.current || needsRedrawRef.current) {
        needsRedrawRef.current = false;
        const renderState = interpolateRenderState3D(
          previousRenderState,
          currentRenderState,
          accumulator / fixedDt
        );
        scene3d.render(renderState, now / 1000, rawDt);
      }

      if (!isPausedRef.current) {
        hudSyncTimer += rawDt;
        if (hudSyncTimer >= 0.05) {
          hudSyncTimer = 0;
          hudUpdateRef.current(engine.getHudSnapshot());
        }
      }

      perfSyncTimer += rawDt;
      if (settingsRef.current.showPerformanceMetrics && perfSyncTimer >= 0.16) {
        perfSyncTimer = 0;
        perfUpdateRef.current(scene3d.getPerformanceStats(lastSimMs));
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
  }, [engine, settings.antialiasEnabled]);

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

  return (
    <div
      onContextMenu={(e) => e.preventDefault()}
      className="relative h-full w-full bg-[#08090c] select-none overflow-hidden cursor-crosshair"
    >
      <div ref={mountRef} onMouseDown={handleMouseDown} className="h-full w-full" />
      <FightHud
        engine={engine}
        settings={settings}
        onPause={onPause}
        onExitToMenu={onExitToMenu}
        contextLost={contextLost}
        hudUpdateRef={hudUpdateRef}
        perfUpdateRef={perfUpdateRef}
      />
    </div>
  );
};
