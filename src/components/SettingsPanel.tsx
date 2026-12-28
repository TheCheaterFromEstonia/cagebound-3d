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
      desc: 'Spot shadow mapping across fighters, bag rig, and mat.',
      value: settings.shadowsEnabled,
    },
    {
      key: 'antialiasEnabled',
      title: 'Multisample Antialiasing',
      desc: 'Smooth diagonal cage wires and silhouettes on WebGL2.',
      value: settings.antialiasEnabled,
    },
    {
      key: 'showPerformanceMetrics',
      title: 'Performance Telemetry HUD',
      desc: 'FPS, 1% low, frame sparkline, draw calls, triangles, GPU.',
      value: settings.showPerformanceMetrics,
    },
    {
      key: 'showFps',
      title: 'Compact FPS Readout',
      desc: 'Lightweight FPS counter beneath the range readout.',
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
      desc: 'Web Audio strikes, heavy bag thuds, bells, and cheers.',
      value: settings.soundEnabled,
    },
    {
      key: 'screenShakeEnabled',
      title: 'Impact Screen Shake',
      desc: 'Camera jolt on heavy hits, counters, and knockouts.',
      value: settings.screenShakeEnabled,
    },
    {
      key: 'keyboardOnly',
      title: 'Keyboard-Only Strike Mode',
      desc: 'Use J (Jab) and K (Cross) without mouse clicks.',
      value: settings.keyboardOnly,
    },
    {
      key: 'showHitboxes',
      title: 'Show 3D Hitboxes Overlay',
      desc: 'Visualize hurtboxes, bag capsule, and strike spheres.',
      value: settings.showHitboxes,
    },
  ];

  return (
    <div className="h-full w-full overflow-y-auto bg-[#08090c] text-[#f5f4f5] px-4 py-3 md:px-8 flex items-start md:items-center justify-center">
      <div className="mx-auto w-full max-w-[960px] bg-[#14151a] border border-white/10 p-5 md:p-6">
        <div className="flex flex-wrap items-baseline justify-between gap-2 border-b border-white/10 pb-3">
          <div>
            <h1 className="font-display text-2xl md:text-3xl font-extrabold tracking-wide leading-none">
              SETTINGS & DISPLAY
            </h1>
            <p className="mt-1 text-xs text-[#9e9ba3]">
              Adjust 3D render scale, graphics fidelity, telemetry, and combat controls.
            </p>
          </div>
          <span className="text-[11px] font-mono text-[#9e9ba3]">Saved automatically</span>
        </div>

        {/* Resolution Scale & Crowd Row */}
        <div className="mt-3.5 grid grid-cols-1 md:grid-cols-12 gap-3 pb-3.5 border-b border-white/10">
          <div className="md:col-span-8">
            <div className="flex flex-wrap items-baseline justify-between gap-2">
              <div className="text-xs font-mono uppercase tracking-wider text-[#e8c34a]">
                Internal 3D Resolution Scale
              </div>
              <span className="font-mono text-[11px] tabular-nums text-[#e8c34a]">
                {estWidth} × {estHeight} px ({effectiveDpr.toFixed(2)} DPR)
              </span>
            </div>
            <div className="mt-2 grid grid-cols-5 gap-1.5">
              {RESOLUTION_SCALES.map((opt) => {
                const active = Math.abs(settings.resolutionScale - opt.value) < 0.01;
                return (
                  <button
                    key={opt.value}
                    type="button"
                    onClick={() => onUpdate({ ...settings, resolutionScale: opt.value })}
                    className={`py-1.5 px-1.5 font-mono text-xs font-bold transition-colors cursor-pointer whitespace-nowrap ${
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

          <div className="md:col-span-4 md:border-l md:border-white/10 md:pl-3">
            <div className="text-xs font-mono uppercase tracking-wider text-[#e8c34a]">
              Arena Crowd Density
            </div>
            <div className="mt-2 grid grid-cols-2 gap-1.5">
              {(['HIGH', 'LOW'] as const).map((tier) => (
                <button
                  key={tier}
                  type="button"
                  onClick={() => onUpdate({ ...settings, crowdDetail: tier })}
                  className={`py-1.5 px-2 font-mono text-xs font-bold transition-colors cursor-pointer ${
                    settings.crowdDetail === tier
                      ? 'bg-[#e52d3a] text-white'
                      : 'bg-[#1f2027] text-[#9e9ba3] border border-white/10 hover:text-white'
                  }`}
                >
                  {tier === 'HIGH' ? 'HIGH (220)' : 'LOW (84)'}
                </button>
              ))}
            </div>
          </div>
        </div>

        {/* Two-column Toggles */}
        <div className="mt-3.5 grid grid-cols-1 md:grid-cols-2 gap-x-6 gap-y-4">
          <div>
            <div className="text-[11px] font-mono uppercase tracking-wider text-[#e8c34a] mb-1.5">
              Graphics & Telemetry
            </div>
            <div className="divide-y divide-white/10 border-t border-white/10">
              {graphicsRows.map((row) => (
                <div
                  key={row.key}
                  className="py-2.5 flex items-center justify-between gap-3"
                >
                  <div className="min-w-0">
                    <div className="text-sm font-semibold text-[#f5f4f5] leading-tight">
                      {row.title}
                    </div>
                    <div className="mt-0.5 text-[11px] text-[#9e9ba3] leading-snug">
                      {row.desc}
                    </div>
                  </div>
                  <button
                    type="button"
                    onClick={() => toggleSetting(row.key)}
                    className={`px-3.5 py-1 font-mono text-xs font-bold whitespace-nowrap shrink-0 transition-colors cursor-pointer ${
                      row.value
                        ? 'bg-[#e52d3a] text-white'
                        : 'bg-[#1f2027] text-[#9e9ba3] border border-white/10 hover:text-white'
                    }`}
                  >
                    {row.value ? 'ON' : 'OFF'}
                  </button>
                </div>
              ))}
            </div>
          </div>

          <div>
            <div className="text-[11px] font-mono uppercase tracking-wider text-[#9e9ba3] mb-1.5">
              Combat, Audio & Display
            </div>
            <div className="divide-y divide-white/10 border-t border-white/10">
              {gameplayRows.map((row) => (
                <div
                  key={row.key}
                  className="py-2.5 flex items-center justify-between gap-3"
                >
                  <div className="min-w-0">
                    <div className="text-sm font-semibold text-[#f5f4f5] leading-tight">
                      {row.title}
                    </div>
                    <div className="mt-0.5 text-[11px] text-[#9e9ba3] leading-snug">
                      {row.desc}
                    </div>
                  </div>
                  <button
                    type="button"
                    onClick={() => toggleSetting(row.key)}
                    className={`px-3.5 py-1 font-mono text-xs font-bold whitespace-nowrap shrink-0 transition-colors cursor-pointer ${
                      row.value
                        ? 'bg-[#e52d3a] text-white'
                        : 'bg-[#1f2027] text-[#9e9ba3] border border-white/10 hover:text-white'
                    }`}
                  >
                    {row.value ? 'ON' : 'OFF'}
                  </button>
                </div>
              ))}
            </div>
          </div>
        </div>

        {/* Fullscreen + Footer actions */}
        <div className="mt-3.5 pt-3 border-t border-white/10 flex flex-wrap items-center justify-between gap-3">
          <div className="flex flex-wrap items-center gap-2">
            <button
              type="button"
              onClick={toggleFullscreen}
              className={`px-3.5 py-2 text-xs font-mono font-bold transition-colors cursor-pointer ${
                isFullscreen
                  ? 'bg-[#e52d3a] text-white'
                  : 'bg-[#1f2027] text-[#d4d2d8] border border-white/10 hover:text-white'
              }`}
            >
              Fullscreen: {isFullscreen ? 'ON' : 'OFF'}
            </button>
            {onOpenBenchmark && (
              <button
                type="button"
                onClick={onOpenBenchmark}
                className="px-3.5 py-2 text-xs font-semibold bg-[#1f2027] hover:bg-[#2a2b34] border border-white/15 text-[#e8c34a] transition-colors cursor-pointer"
              >
                Run 3D GPU Benchmark
              </button>
            )}
          </div>
          <button
            type="button"
            onClick={onClose}
            className="px-6 py-2 text-sm font-semibold bg-[#f5f4f5] hover:bg-white text-[#08090c] transition-colors cursor-pointer"
          >
            Back
          </button>
        </div>
      </div>
    </div>
  );
};
