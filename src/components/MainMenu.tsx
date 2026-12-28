import React, { useState } from 'react';
import { EXHIBITION_OPPONENTS, PROMOTIONS } from '../game/constants';
import { CareerProfile, GameSettings } from '../game/types';

interface MainMenuProps {
  career: CareerProfile;
  settings: GameSettings;
  onOpenCareer: () => void;
  onStartExhibition: (opponentIndex: number) => void;
  onStartAiShowcase: () => void;
  onStartHeavyBag: () => void;
  onOpenBenchmark: () => void;
  onOpenBalanceLab: () => void;
  onOpenSettings: () => void;
}

export const MainMenu: React.FC<MainMenuProps> = ({
  career,
  settings,
  onOpenCareer,
  onStartExhibition,
  onStartAiShowcase,
  onStartHeavyBag,
  onOpenBenchmark,
  onOpenBalanceLab,
  onOpenSettings,
}) => {
  const [selectedOpp, setSelectedOpp] = useState(0);
  const [mobileMenuOpen, setMobileMenuOpen] = useState(false);
  const currentPromo = PROMOTIONS[career.selectedPromotion] ?? PROMOTIONS[0];

  const handleMobileNav = (action: () => void) => {
    setMobileMenuOpen(false);
    action();
  };

  return (
    <div className="min-h-full w-full bg-[#08090c] text-[#f5f4f5] flex flex-col justify-between px-4 sm:px-6 py-4 md:px-12 lg:px-16">
      {/* Top Broadcast Bar (3 zones + compact mobile menu) */}
      <header className="relative mx-auto w-full max-w-[1160px] flex items-center justify-between gap-4 sm:gap-8 border-b border-white/10 pb-3.5">
        <span className="font-display text-2xl font-extrabold tracking-wider text-[#f5f4f5] whitespace-nowrap shrink-0">
          CAGEBOUND
        </span>
        <nav className="hidden sm:flex items-center gap-6 text-sm font-medium text-[#aaa7ac]">
          <button
            type="button"
            onClick={onOpenCareer}
            className="hover:text-white transition-colors whitespace-nowrap shrink-0 cursor-pointer"
          >
            Career Desk
          </button>
          <button
            type="button"
            onClick={() => onStartExhibition(selectedOpp)}
            className="hover:text-white transition-colors whitespace-nowrap shrink-0 cursor-pointer"
          >
            Quick Fight
          </button>
          <button
            type="button"
            onClick={onStartHeavyBag}
            className="hover:text-white transition-colors whitespace-nowrap shrink-0 cursor-pointer"
          >
            Heavy Bag
          </button>
          <button
            type="button"
            onClick={onStartAiShowcase}
            className="hover:text-white transition-colors whitespace-nowrap shrink-0 cursor-pointer"
          >
            AI Showcase
          </button>
          <button
            type="button"
            onClick={onOpenSettings}
            className="hover:text-white transition-colors whitespace-nowrap shrink-0 cursor-pointer"
          >
            Settings
          </button>
        </nav>
        <div className="flex items-center gap-2 shrink-0">
          <button
            type="button"
            aria-expanded={mobileMenuOpen}
            aria-label="Toggle navigation menu"
            onClick={() => setMobileMenuOpen((v) => !v)}
            className="sm:hidden px-3 py-1.5 text-xs font-mono font-bold bg-[#1f2027] border border-white/15 text-[#f5f4f5] hover:bg-[#2a2b34] transition-colors whitespace-nowrap cursor-pointer"
          >
            {mobileMenuOpen ? 'CLOSE' : 'MENU'}
          </button>
          <button
            type="button"
            onClick={onOpenCareer}
            className="px-3.5 sm:px-4 py-1.5 text-sm font-semibold bg-[#e52d3a] text-white hover:bg-[#f42e3e] transition-colors whitespace-nowrap shrink-0 cursor-pointer"
          >
            Enter Career
          </button>
        </div>

        {mobileMenuOpen && (
          <div className="sm:hidden absolute left-0 right-0 top-full mt-2 z-30 bg-[#14151a] border border-white/15 p-2 grid grid-cols-2 gap-1.5 shadow-xl">
            <button
              type="button"
              onClick={() => handleMobileNav(onOpenCareer)}
              className="px-3 py-2 text-left text-xs font-semibold bg-[#1f2027] text-[#f5f4f5] hover:bg-[#2a2b34] cursor-pointer"
            >
              Career Desk
            </button>
            <button
              type="button"
              onClick={() => handleMobileNav(() => onStartExhibition(selectedOpp))}
              className="px-3 py-2 text-left text-xs font-semibold bg-[#1f2027] text-[#f5f4f5] hover:bg-[#2a2b34] cursor-pointer"
            >
              Quick Fight
            </button>
            <button
              type="button"
              onClick={() => handleMobileNav(onStartHeavyBag)}
              className="px-3 py-2 text-left text-xs font-semibold bg-[#1f2027] text-[#e8c34a] hover:bg-[#2a2b34] cursor-pointer"
            >
              Heavy Bag
            </button>
            <button
              type="button"
              onClick={() => handleMobileNav(onStartAiShowcase)}
              className="px-3 py-2 text-left text-xs font-semibold bg-[#1f2027] text-[#f5f4f5] hover:bg-[#2a2b34] cursor-pointer"
            >
              AI Showcase
            </button>
            <button
              type="button"
              onClick={() => handleMobileNav(onOpenBalanceLab)}
              className="px-3 py-2 text-left text-xs font-semibold bg-[#1f2027] text-[#d4d2d8] hover:bg-[#2a2b34] cursor-pointer"
            >
              Balance Lab
            </button>
            <button
              type="button"
              onClick={() => handleMobileNav(onOpenBenchmark)}
              className="px-3 py-2 text-left text-xs font-semibold bg-[#1f2027] text-[#d4d2d8] hover:bg-[#2a2b34] cursor-pointer"
            >
              Benchmark
            </button>
            <button
              type="button"
              onClick={() => handleMobileNav(onOpenSettings)}
              className="col-span-2 px-3 py-2 text-center text-xs font-semibold bg-[#101116] border border-white/10 text-[#f5f4f5] hover:bg-[#1f2027] cursor-pointer"
            >
              Settings & Display
            </button>
          </div>
        )}
      </header>

      {/* Main Fight-Night Hero Grid */}
      <main className="mx-auto w-full max-w-[1160px] my-4 grid grid-cols-1 lg:grid-cols-12 gap-6 items-stretch">
        {/* Left Column: Title, Modes, Career Snapshot */}
        <section className="lg:col-span-7 flex flex-col justify-between bg-[#14151a] border border-white/10 p-6">
          <div>
            <div className="text-xs font-medium tracking-wide text-[#aaa7ac]">
              3D Octagon MMA · Animated Transitions · Heavy Bag Physics & GPU Benchmark
            </div>
            <h1 className="mt-2 font-display text-4xl sm:text-5xl font-extrabold tracking-tight text-[#f5f4f5] leading-[0.95] text-balance">
              Every exchange leaves a mark.
            </h1>
            <p className="mt-2.5 max-w-xl text-sm leading-relaxed text-[#b7b4bc]">
              Circle inside the 3D octagon, slice into Side Control or Mount with animated
              transitions, work combinations on the physics heavy bag, or benchmark your GPU.
            </p>

            {/* Primary Player Modes */}
            <div className="mt-5 grid grid-cols-1 sm:grid-cols-2 gap-3">
              <button
                type="button"
                onClick={onOpenCareer}
                className="flex flex-col items-start justify-between p-4 bg-[#e52d3a] hover:bg-[#f42e3e] text-white transition-colors text-left cursor-pointer sm:col-span-2"
              >
                <span className="font-display text-2xl font-bold tracking-wide">
                  CAREER MODE
                </span>
                <span className="mt-0.5 text-xs text-white/85">
                  {currentPromo.name} · {career.wins}-{career.losses}-{career.draws} · ${career.cash}
                </span>
              </button>

              <button
                type="button"
                onClick={onStartHeavyBag}
                className="flex flex-col items-start justify-between p-3.5 bg-[#1f2027] hover:bg-[#282933] border border-[#e8c34a]/35 text-[#f5f4f5] transition-colors text-left cursor-pointer"
              >
                <span className="font-display text-xl font-bold tracking-wide text-[#e8c34a]">
                  HEAVY BAG GYM
                </span>
                <span className="mt-0.5 text-xs text-[#aaa7ac]">
                  Punch & kick swinging 3D bag with force metrics
                </span>
              </button>

              <button
                type="button"
                onClick={onStartAiShowcase}
                className="flex flex-col items-start justify-between p-3.5 bg-[#1f2027] hover:bg-[#282933] border border-white/10 text-[#f5f4f5] transition-colors text-left cursor-pointer"
              >
                <span className="font-display text-xl font-bold tracking-wide">
                  AI SHOWCASE
                </span>
                <span className="mt-0.5 text-xs text-[#aaa7ac]">
                  Watch two tactical 3D fighters spar
                </span>
              </button>
            </div>
          </div>

          {/* Camp Wire & Controls */}
          <div className="mt-5 pt-4 border-t border-white/10 grid grid-cols-1 sm:grid-cols-2 gap-4 text-xs text-[#aaa7ac]">
            <div>
              <div className="font-semibold text-[#f5f4f5] mb-1">Fight-Week Wire</div>
              <p className="leading-relaxed text-[#b7b4bc]">{career.careerNews}</p>
            </div>
            <div>
              <div className="font-semibold text-[#f5f4f5] mb-1">
                3D Controls ({settings.keyboardOnly ? 'Keyboard-Only' : 'Mouse + Keyboard'})
              </div>
              <div className="space-y-0.5 font-mono tabular-nums text-[11px]">
                <div>W / A / S / D : Circle · Hold Shift : Block</div>
                <div>
                  {settings.keyboardOnly
                    ? 'J : Jab · K : Cross · T : TD / Pass · G : Submit'
                    : 'LMB / J : Jab · RMB / K : Cross · T : TD / Pass'}
                </div>
                <div>Q / E : Left & Right Hook · R / F : Kicks · G : Submit</div>
              </div>
            </div>
          </div>

          {/* Compact Tools Row */}
          <div className="mt-4 pt-3 border-t border-white/10 flex flex-wrap items-center justify-between gap-2 text-xs">
            <span className="font-mono text-[10px] font-semibold uppercase tracking-widest text-[#7c7982]">
              Tools
            </span>
            <div className="flex items-center gap-2">
              <button
                type="button"
                onClick={onOpenBenchmark}
                className="px-3 py-1 font-medium bg-[#101116] hover:bg-[#1f2027] border border-white/10 text-[#d4d2d8] hover:text-white transition-colors whitespace-nowrap shrink-0 cursor-pointer"
              >
                Benchmark · 10s GPU Stress
              </button>
              <button
                type="button"
                onClick={onOpenBalanceLab}
                className="px-3 py-1 font-medium bg-[#101116] hover:bg-[#1f2027] border border-white/10 text-[#d4d2d8] hover:text-white transition-colors whitespace-nowrap shrink-0 cursor-pointer"
              >
                Balance Lab · 40-Bout Parity
              </button>
            </div>
          </div>
        </section>

        {/* Right Column: Exhibition Bout Selector */}
        <section className="lg:col-span-5 flex flex-col justify-between bg-[#14151a] border border-white/10 p-6">
          <div>
            <div className="flex items-baseline justify-between gap-2">
              <h2 className="font-display text-2xl font-bold tracking-wide text-[#f5f4f5]">
                EXHIBITION CARD
              </h2>
              <span className="text-xs text-[#aaa7ac]">Unranked 3D bout</span>
            </div>
            <p className="mt-1.5 text-xs text-[#9e9ba3]">
              Select a stylistic matchup to test 3D circling, guard posture breaks, and grappling.
            </p>

            <div className="mt-4 space-y-2">
              {EXHIBITION_OPPONENTS.map((opp) => {
                const active = selectedOpp === opp.index;
                return (
                  <button
                    key={opp.index}
                    type="button"
                    onClick={() => setSelectedOpp(opp.index)}
                    className={`w-full text-left px-3.5 py-2.5 border transition-colors cursor-pointer ${
                      active
                        ? 'bg-[#202129] border-[#e52d3a]'
                        : 'bg-[#101116] border-white/10 hover:border-white/25'
                    }`}
                  >
                    <div className="flex items-baseline justify-between gap-3">
                      <span className="font-display text-lg font-bold text-[#f5f4f5]">
                        {opp.name}
                      </span>
                      <span className="font-mono text-[11px] tabular-nums text-[#e8c34a]">
                        {Math.round(opp.kickChance * 100)}% Kicks · {Math.round(opp.grappleChance * 100)}% TD
                      </span>
                    </div>
                    <div className="mt-0.5 text-xs text-[#aaa7ac]">
                      {opp.style} · Aggression {Math.round(opp.attackChance * 100)}%
                    </div>
                  </button>
                );
              })}
            </div>
          </div>

          <div className="mt-4 pt-4 border-t border-white/10 flex items-center justify-between gap-3">
            <button
              type="button"
              onClick={onOpenSettings}
              className="px-4 py-2 text-sm font-medium bg-[#1f2027] hover:bg-[#2a2b34] border border-white/10 text-[#f5f4f5] transition-colors whitespace-nowrap shrink-0 cursor-pointer"
            >
              Settings
            </button>
            <button
              type="button"
              onClick={() => onStartExhibition(selectedOpp)}
              className="flex-1 px-5 py-2 text-sm font-semibold bg-[#f5f4f5] hover:bg-white text-[#08090c] transition-colors whitespace-nowrap shrink-0 cursor-pointer"
            >
              Fight {EXHIBITION_OPPONENTS[selectedOpp].name}
            </button>
          </div>
        </section>
      </main>

      {/* Quiet Footer */}
      <footer className="mx-auto w-full max-w-[1160px] flex items-center justify-between text-xs text-[#7c7982] border-t border-white/10 pt-3">
        <span>Cagebound 3D Edition · v0.0.7 · Three.js WebGL2 60Hz</span>
        <span>ABC 10-Point-Must MMA Judging</span>
      </footer>
    </div>
  );
};
