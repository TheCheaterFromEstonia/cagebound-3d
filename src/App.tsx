import { useCallback, useEffect, useRef, useState } from 'react';
import { BalanceLab } from './components/BalanceLab';
import { BenchmarkView } from './components/BenchmarkView';
import { CareerDesk } from './components/CareerDesk';
import { FightArena } from './components/FightArena';
import { MainMenu } from './components/MainMenu';
import { PauseModal, ResultModal } from './components/ResultModal';
import { SettingsPanel } from './components/SettingsPanel';
import { audioEngine } from './game/audio';
import { MAX_STAT_LEVEL, TRAINING_COST } from './game/constants';
import { BoutStartOptions, CageboundEngine } from './game/engine';
import {
  loadCareer,
  loadSettings,
  resetCareer,
  saveCareer,
  saveSettings,
} from './game/storage';
import {
  BoutResultData,
  CareerProfile,
  CareerStats,
  GameSettings,
  ScreenState,
} from './game/types';

export default function App() {
  const [career, setCareer] = useState<CareerProfile>(() => loadCareer());
  const [settings, setSettings] = useState<GameSettings>(() => loadSettings());
  const [screen, setScreen] = useState<ScreenState>('MAIN_MENU');
  const [settingsReturnTo, setSettingsReturnTo] = useState<ScreenState>('MAIN_MENU');
  const [lastResult, setLastResult] = useState<BoutResultData | null>(null);
  const lastBoutOptsRef = useRef<BoutStartOptions>({ mode: 'EXHIBITION', exhibitionIndex: 0 });

  const engineRef = useRef<CageboundEngine | null>(null);
  if (!engineRef.current) {
    engineRef.current = new CageboundEngine(career, settings);
  }
  const engine = engineRef.current;

  useEffect(() => {
    audioEngine.setEnabled(settings.soundEnabled);
    engine.updateSettings(settings);
  }, [engine, settings]);

  useEffect(() => {
    engine.updateCareer(career);
  }, [engine, career]);

  useEffect(() => {
    engine.onCareerUpdate = (updated) => {
      setCareer(updated);
    };
    engine.onResultReady = (res) => {
      setLastResult(res);
      setScreen('RESULT');
    };
    return () => {
      engine.onCareerUpdate = null;
      engine.onResultReady = null;
    };
  }, [engine]);

  const handleUpdateSettings = useCallback((next: GameSettings) => {
    setSettings(next);
    saveSettings(next);
  }, []);

  const handleStartBout = useCallback(
    (opts: BoutStartOptions) => {
      lastBoutOptsRef.current = opts;
      engine.startBout(opts);
      setLastResult(null);
      setScreen('FIGHT');
    },
    [engine]
  );

  const handleTrain = useCallback(
    (attribute: keyof CareerStats) => {
      if (career.cash < TRAINING_COST) {
        return {
          ok: false,
          message: 'Not enough cash. Career bouts earn a purse; exhibitions do not.',
        };
      }
      if (career.stats[attribute] >= MAX_STAT_LEVEL) {
        return {
          ok: false,
          message: 'That attribute is already at its career cap.',
        };
      }
      const next: CareerProfile = {
        ...career,
        cash: career.cash - TRAINING_COST,
        stats: {
          ...career.stats,
          [attribute]: career.stats[attribute] + 1,
        },
        careerNews: `CAMP: You worked on ${attribute}. The next bout will test it.`,
      };
      setCareer(next);
      saveCareer(next);
      return {
        ok: true,
        message: `${attribute.charAt(0).toUpperCase() + attribute.slice(1)} improved to level ${next.stats[attribute]}.`,
      };
    },
    [career]
  );

  const handleSelectPromotion = useCallback(
    (index: number) => {
      const next: CareerProfile = { ...career, selectedPromotion: index };
      setCareer(next);
      saveCareer(next);
    },
    [career]
  );

  const handleResetCareer = useCallback(() => {
    const fresh = resetCareer();
    setCareer(fresh);
  }, []);

  const handlePauseToggle = useCallback(() => {
    if (screen === 'FIGHT') {
      engine.screen = 'PAUSED';
      setScreen('PAUSED');
    } else if (screen === 'PAUSED') {
      engine.screen = 'FIGHT';
      setScreen('FIGHT');
    }
  }, [engine, screen]);

  const handleEndBoutToMenu = useCallback(() => {
    engine.screen = 'MAIN_MENU';
    engine.particles = [];
    setScreen('MAIN_MENU');
  }, [engine]);

  if (screen === 'MAIN_MENU') {
    return (
      <MainMenu
        career={career}
        settings={settings}
        onOpenCareer={() => setScreen('CAREER')}
        onStartExhibition={(idx) =>
          handleStartBout({ mode: 'EXHIBITION', exhibitionIndex: idx })
        }
        onStartAiShowcase={() => handleStartBout({ mode: 'AI_VS_AI' })}
        onStartHeavyBag={() => handleStartBout({ mode: 'HEAVY_BAG' })}
        onOpenBenchmark={() => setScreen('BENCHMARK')}
        onOpenBalanceLab={() => setScreen('BALANCE_LAB')}
        onOpenSettings={() => {
          setSettingsReturnTo('MAIN_MENU');
          setScreen('SETTINGS');
        }}
      />
    );
  }

  if (screen === 'CAREER') {
    return (
      <CareerDesk
        career={career}
        onTrain={handleTrain}
        onSelectPromotion={handleSelectPromotion}
        onStartCareerBout={() => handleStartBout({ mode: 'CAREER' })}
        onResetCareer={handleResetCareer}
        onBack={() => setScreen('MAIN_MENU')}
      />
    );
  }

  if (screen === 'BALANCE_LAB') {
    return <BalanceLab onBack={() => setScreen('MAIN_MENU')} />;
  }

  if (screen === 'BENCHMARK') {
    return (
      <BenchmarkView
        settings={settings}
        onOpenSettings={() => {
          setSettingsReturnTo('BENCHMARK');
          setScreen('SETTINGS');
        }}
        onBack={() => setScreen('MAIN_MENU')}
      />
    );
  }

  if (screen === 'SETTINGS' && settingsReturnTo !== 'PAUSED') {
    return (
      <SettingsPanel
        settings={settings}
        onUpdate={handleUpdateSettings}
        onOpenBenchmark={() => setScreen('BENCHMARK')}
        onClose={() => setScreen(settingsReturnTo)}
      />
    );
  }

  if (screen === 'RESULT' && lastResult) {
    return (
      <ResultModal
        result={lastResult}
        onRematch={() => handleStartBout(lastBoutOptsRef.current)}
        onContinue={() =>
          setScreen(lastResult.isCareerBout ? 'CAREER' : 'MAIN_MENU')
        }
      />
    );
  }

  const showSettingsOverlay = screen === 'SETTINGS' && settingsReturnTo === 'PAUSED';

  return (
    <div className="relative h-full w-full">
      <FightArena
        engine={engine}
        settings={settings}
        onPause={handlePauseToggle}
        onExitToMenu={handleEndBoutToMenu}
        isPaused={screen === 'PAUSED' || showSettingsOverlay}
      />
      {screen === 'PAUSED' && (
        <PauseModal
          onResume={() => {
            engine.resume();
            setScreen('FIGHT');
          }}
          onOpenSettings={() => {
            setSettingsReturnTo('PAUSED');
            setScreen('SETTINGS');
          }}
          onQuitToMenu={handleEndBoutToMenu}
        />
      )}
      {showSettingsOverlay && (
        <div className="absolute inset-0 z-50">
          <SettingsPanel
            settings={settings}
            onUpdate={handleUpdateSettings}
            onOpenBenchmark={undefined}
            onClose={() => setScreen('PAUSED')}
          />
        </div>
      )}
    </div>
  );
}
