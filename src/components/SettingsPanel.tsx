import React, { useEffect, useState } from 'react';
import { GameSettings } from '../game/types';

interface SettingsPanelProps {
  settings: GameSettings;
  onUpdate: (next: GameSettings) => void;
  onOpenBenchmark?: () => void;
  onClose: () => void;
}

const RESOLUTION_SCALES = [
  { value: 0.5, label: '0.50×' },
  { value: 0.75, label: '0.75×' },
  { value: 1.0, label: '1.00× Native' },
  { value: 1.25, label: '1.25×' },
  { value: 1.5, label: '1.50×' },
];

export const SettingsPanel: React.FC<SettingsPanelProps> = ({
  settings,
  onUpdate,
  onOpenBenchmark,
  onClose,
}) => {
  const [isFullscreen, setIsFullscreen] = useState(
    typeof document !== 'undefined' && Boolean(document.fullscreenElement)
  );

  useEffect(() => {
    const onFsChange = () => setIsFullscreen(Boolean(document.fullscreenElement));
    document.addEventListener('fullscreenchange', onFsChange);
    return () => document.removeEventListener('fullscreenchange', onFsChange);
  }, []);

  const toggleSetting = (key: keyof GameSettings) => {
    onUpdate({ ...settings, [key]: !settings[key] });
  };

  const toggleFullscreen = async () => {
    try {
      if (!document.fullscreenElement) {
        await document.documentElement.requestFullscreen();
      } else {
        await document.exitFullscreen();
      }
    } catch {
      // Ignore fullscreen denial inside embedded iframes
    }
  };

  const baseDpr =
    typeof window !== 'undefined' ? Math.min(window.devicePixelRatio || 1, 2) : 1;
  const effectiveDpr = Math.min(2.75, Math.max(0.5, baseDpr * settings.resolutionScale));
  const estWidth =
    typeof window !== 'undefined' ? Math.round(window.innerWidth * effectiveDpr) : 1280;
  const estHeight =
    typeof window !== 'undefined' ? Math.round(window.innerHeight * effectiveDpr) : 720;

  const graphicsRows: Array<{
    key: 'shadowsEnabled' | 'antialiasEnabled' | 'showPerformanceMetrics' | 'showFps';
    title: string;
    desc: string;
    value: boolean;
  }> = [
    {
      key: 'shadowsEnabled',
      title: 'Dynamic Arena Shadows',
      desc: 'Overhead spot shadow mapping across fighters, heavy bag rig, and octagon mat.',
      value: settings.shadowsEnabled,
    },
    {
      key: 'antialiasEnabled',
      title: 'Multisample Antialiasing (MSAA)',
      desc: 'Smooth diagonal cage wires and silhouette edges on WebGL2 hardware renderers.',
      value: settings.antialiasEnabled,
    },
    {
      key: 'showPerformanceMetrics',
      title: 'Detailed Performance Telemetry HUD',
      desc: 'Live FPS, 1% Low, frame-time sparkline, simulation ms, draw calls, triangles, and GPU info.',
      value: settings.showPerformanceMetrics,
    },
    {
      key: 'showFps',
      title: 'Compact FPS Readout',
      desc: 'Show lightweight FPS counter beneath the center range indicator.',
      value: settings.showFps,
    },
  ];

  const gameplayRows: Array<{
    key: 'soundEnabled' | 'screenShakeEnabled' | 'keyboardOnly' | 'showHitboxes';
    title: string;
    desc: string;
    value: boolean;
  }> = [
    {
      key: 'soundEnabled',
      title: 'Synthesized Audio & Crowd',
      desc: 'Procedural Web Audio strikes, heavy bag thuds, blocks, bells, and crowd cheers.',
      value: settings.soundEnabled,
    },
    {
      key: 'screenShakeEnabled',
      title: 'Impact Screen Shake',
      desc: 'Camera jolt on heavy hits, counters, rocked moments, and knockouts.',
      value: settings.screenShakeEnabled,
    },
    {
      key: 'keyboardOnly',
      title: 'Keyboard-Only Strike Mode',
      desc: 'Use J (Jab) and K (Cross) exclusively without mouse clicks (helpful on trackpads).',
      value: settings.keyboardOnly,
    },
    {
      key: 'showHitboxes',
      title: 'Show 3D Hitboxes Overlay',
      desc: 'Visualize 3D hurtboxes, heavy bag collision capsule, and active strike contact spheres.',
      value: settings.showHitboxes,
    },
  ];

  return (
    <div className="h-full w-full overflow-y-auto bg-[#08090c] text-[#f5f4f5] px-6 py-8">
      <div className="mx-auto w-full max-w-[780px] bg-[#14151a] border border-white/10 p-8">
        <div className="flex items-baseline justify-between border-b border-white/10 pb-4">
          <div>
            <h1 className="font-display text-3xl font-extrabold tracking-wide">
              SETTINGS & DISPLAY
            </h1>
            <p className="mt-1 text-xs text-[#9e9ba3]">
              Adjust 3D render scale, graphics fidelity, telemetry, and combat controls.
            </p>
          </div>
          <span className="text-xs font-mono text-[#9e9ba3]">Saved automatically</span>
        </div>

        {/* Graphics & Resolution Section */}
        <div className="mt-6">
          <div className="text-xs font-mono uppercase tracking-wider text-[#e8c34a]">
            Graphics & Resolution
          </div>

          <div className="mt-3 py-4 border-y border-white/10">
            <div className="flex flex-wrap items-baseline justify-between gap-2">
              <div>
                <div className="text-sm font-semibold text-[#f5f4f5]">
                  Internal 3D Resolution Scale
                </div>
                <div className="mt-0.5 text-xs text-[#9e9ba3]">
                  Scales WebGL framebuffer pixel density. Lower for higher FPS; raise for crisp supersampling.
                </div>
              </div>
              <span className="font-mono text-xs tabular-nums text-[#e8c34a]">
                {estWidth} × {estHeight} px ({effectiveDpr.toFixed(2)} DPR)
              </span>
            </div>

            <div className="mt-3 grid grid-cols-5 gap-2">
              {RESOLUTION_SCALES.map((opt) => {
                const active = Math.abs(settings.resolutionScale - opt.value) < 0.01;
                return (
                  <button
                    key={opt.value}
                    type="button"
                    onClick={() => onUpdate({ ...settings, resolutionScale: opt.value })}
                    className={`py-2 px-2 font-mono text-xs font-bold transition-colors cursor-pointer ${
                      active
                        ? 'bg-[#e52d3a] text-white'
                        : 'bg-[#1f2027] text-[#aaa7ac] border border-white/10 hover:text-white'
                    }`}
                  >
                    {opt.label}
                  </button>
                );
              })}
            </div>
          </div>

          <div className="divide-y divide-white/10">
            {graphicsRows.map((row) => (
              <div
                key={row.key}
                className="py-3.5 flex items-center justify-between gap-4"
              >
                <div>
                  <div className="text-sm font-semibold text-[#f5f4f5]">
                    {row.title}
                  </div>
                  <div className="mt-0.5 text-xs text-[#9e9ba3]">{row.desc}</div>
                </div>
                <button
                  type="button"
                  onClick={() => toggleSetting(row.key)}
                  className={`px-4 py-1.5 font-mono text-xs font-bold whitespace-nowrap shrink-0 transition-colors cursor-pointer ${
                    row.value
                      ? 'bg-[#e52d3a] text-white'
                      : 'bg-[#1f2027] text-[#9e9ba3] border border-white/10 hover:text-white'
                  }`}
                >
                  {row.value ? 'ON' : 'OFF'}
                </button>
              </div>
            ))}

            {/* Crowd Density Selector */}
            <div className="py-3.5 flex items-center justify-between gap-4">
              <div>
                <div className="text-sm font-semibold text-[#f5f4f5]">
                  Arena Crowd Density
                </div>
                <div className="mt-0.5 text-xs text-[#9e9ba3]">
                  High renders all 220 spectators across two tiers; Low renders 84 ringside fans.
                </div>
              </div>
              <div className="flex items-center gap-1.5 shrink-0">
                {(['HIGH', 'LOW'] as const).map((tier) => (
                  <button
                    key={tier}
                    type="button"
                    onClick={() => onUpdate({ ...settings, crowdDetail: tier })}
                    className={`px-3.5 py-1.5 font-mono text-xs font-bold transition-colors cursor-pointer ${
                      settings.crowdDetail === tier
                        ? 'bg-[#e52d3a] text-white'
                        : 'bg-[#1f2027] text-[#9e9ba3] border border-white/10 hover:text-white'
                    }`}
                  >
                    {tier}
                  </button>
                ))}
              </div>
            </div>
          </div>
        </div>

        {/* Combat & Audio Section */}
        <div className="mt-6">
          <div className="text-xs font-mono uppercase tracking-wider text-[#9e9ba3]">
            Combat, Audio & Display
          </div>
          <div className="mt-2 divide-y divide-white/10 border-t border-white/10">
            {gameplayRows.map((row) => (
              <div
                key={row.key}
                className="py-3.5 flex items-center justify-between gap-4"
              >
                <div>
                  <div className="text-sm font-semibold text-[#f5f4f5]">
                    {row.title}
                  </div>
                  <div className="mt-0.5 text-xs text-[#9e9ba3]">{row.desc}</div>
                </div>
                <button
                  type="button"
                  onClick={() => toggleSetting(row.key)}
                  className={`px-4 py-1.5 font-mono text-xs font-bold whitespace-nowrap shrink-0 transition-colors cursor-pointer ${
                    row.value
                      ? 'bg-[#e52d3a] text-white'
                      : 'bg-[#1f2027] text-[#9e9ba3] border border-white/10 hover:text-white'
                  }`}
                >
                  {row.value ? 'ON' : 'OFF'}
                </button>
              </div>
            ))}

            <div className="py-3.5 flex items-center justify-between gap-4">
              <div>
                <div className="text-sm font-semibold text-[#f5f4f5]">
                  Fullscreen Display
                </div>
                <div className="mt-0.5 text-xs text-[#9e9ba3]">
                  Expand the fight broadcast to fill your monitor.
                </div>
              </div>
              <button
                type="button"
                onClick={toggleFullscreen}
                className={`px-4 py-1.5 font-mono text-xs font-bold whitespace-nowrap shrink-0 transition-colors cursor-pointer ${
                  isFullscreen
                    ? 'bg-[#e52d3a] text-white'
                    : 'bg-[#1f2027] text-[#9e9ba3] border border-white/10 hover:text-white'
                }`}
              >
                {isFullscreen ? 'ON' : 'OFF'}
              </button>
            </div>
          </div>
        </div>

        <div className="mt-6 pt-5 border-t border-white/10 flex flex-wrap items-center justify-between gap-3">
          {onOpenBenchmark ? (
            <button
              type="button"
              onClick={onOpenBenchmark}
              className="px-4 py-2.5 text-sm font-semibold bg-[#1f2027] hover:bg-[#2a2b34] border border-white/15 text-[#e8c34a] transition-colors cursor-pointer"
            >
              Run 3D GPU Benchmark
            </button>
          ) : (
            <span />
          )}
          <button
            type="button"
            onClick={onClose}
            className="px-6 py-2.5 text-sm font-semibold bg-[#f5f4f5] hover:bg-white text-[#08090c] transition-colors cursor-pointer"
          >
            Back
          </button>
        </div>
      </div>
    </div>
  );
};
