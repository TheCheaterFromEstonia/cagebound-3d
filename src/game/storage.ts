import { DEFAULT_CAREER, DEFAULT_SETTINGS, MAX_STAT_LEVEL, PROMOTIONS } from './constants';
import { CareerProfile, GameSettings } from './types';

const CAREER_STORAGE_KEY = 'cagebound_career_v1';
const SETTINGS_STORAGE_KEY = 'cagebound_settings_v1';

function clampStat(val: unknown, fallback: number): number {
  const n = typeof val === 'number' && Number.isFinite(val) ? Math.floor(val) : fallback;
  return Math.max(1, Math.min(MAX_STAT_LEVEL, n));
}

export function loadCareer(): CareerProfile {
  try {
    const raw = localStorage.getItem(CAREER_STORAGE_KEY);
    if (!raw) return { ...DEFAULT_CAREER, stats: { ...DEFAULT_CAREER.stats } };
    const parsed = JSON.parse(raw) as Partial<CareerProfile>;
    const wins = Math.max(0, Number(parsed.wins ?? 0) || 0);
    const highestUnlocked = getHighestUnlockedPromotion(wins);
    const rawSelected = Math.max(0, Math.min(PROMOTIONS.length - 1, Number(parsed.selectedPromotion ?? 0) || 0));
    return {
      cash: Math.max(0, Number(parsed.cash ?? DEFAULT_CAREER.cash) || 0),
      wins,
      losses: Math.max(0, Number(parsed.losses ?? 0) || 0),
      draws: Math.max(0, Number(parsed.draws ?? 0) || 0),
      stats: {
        technique: clampStat(parsed.stats?.technique, DEFAULT_CAREER.stats.technique),
        power: clampStat(parsed.stats?.power, DEFAULT_CAREER.stats.power),
        conditioning: clampStat(parsed.stats?.conditioning, DEFAULT_CAREER.stats.conditioning),
      },
      selectedPromotion: Math.min(rawSelected, highestUnlocked),
      streak: Math.max(0, Number(parsed.streak) || 0),
      fans: Math.max(0, Number(parsed.fans) || 0),
      promoWins: PROMOTIONS.map((_, i) => Math.max(0, Number(parsed.promoWins?.[i]) || 0)),
      titles: Array.isArray(parsed.titles)
        ? parsed.titles.filter((t) => Number.isInteger(t) && t >= 0 && t < PROMOTIONS.length)
        : [],
      history: Array.isArray(parsed.history)
        ? parsed.history
            .filter((h) => h && typeof h.opponent === 'string' && typeof h.method === 'string')
            .slice(0, 20)
        : [],
      careerNews:
        typeof parsed.careerNews === 'string' && parsed.careerNews.trim().length > 0
          ? parsed.careerNews
          : DEFAULT_CAREER.careerNews,
    };
  } catch {
    return { ...DEFAULT_CAREER, stats: { ...DEFAULT_CAREER.stats } };
  }
}

export function saveCareer(career: CareerProfile): void {
  try {
    localStorage.setItem(CAREER_STORAGE_KEY, JSON.stringify(career));
  } catch {
    // Ignore storage quota errors
  }
}

export function resetCareer(): CareerProfile {
  const fresh: CareerProfile = { ...DEFAULT_CAREER, stats: { ...DEFAULT_CAREER.stats } };
  saveCareer(fresh);
  return fresh;
}

export function getHighestUnlockedPromotion(wins: number): number {
  let highest = 0;
  for (let i = 0; i < PROMOTIONS.length; i++) {
    if (wins >= PROMOTIONS[i].unlockWins) {
      highest = i;
    }
  }
  return highest;
}

export function loadSettings(): GameSettings {
  try {
    const raw = localStorage.getItem(SETTINGS_STORAGE_KEY);
    if (!raw) return { ...DEFAULT_SETTINGS };
    const parsed = JSON.parse(raw) as Partial<GameSettings>;
    const rawScale = Number(parsed.resolutionScale ?? DEFAULT_SETTINGS.resolutionScale);
    const validScales = [0.5, 0.75, 1.0, 1.25, 1.5];
    const resolutionScale = validScales.includes(rawScale)
      ? rawScale
      : DEFAULT_SETTINGS.resolutionScale;

    return {
      screenShakeEnabled:
        typeof parsed.screenShakeEnabled === 'boolean'
          ? parsed.screenShakeEnabled
          : DEFAULT_SETTINGS.screenShakeEnabled,
      showFps: typeof parsed.showFps === 'boolean' ? parsed.showFps : DEFAULT_SETTINGS.showFps,
      showPerformanceMetrics:
        typeof parsed.showPerformanceMetrics === 'boolean'
          ? parsed.showPerformanceMetrics
          : DEFAULT_SETTINGS.showPerformanceMetrics,
      soundEnabled:
        typeof parsed.soundEnabled === 'boolean' ? parsed.soundEnabled : DEFAULT_SETTINGS.soundEnabled,
      showHitboxes:
        typeof parsed.showHitboxes === 'boolean' ? parsed.showHitboxes : DEFAULT_SETTINGS.showHitboxes,
      keyboardOnly:
        typeof parsed.keyboardOnly === 'boolean' ? parsed.keyboardOnly : DEFAULT_SETTINGS.keyboardOnly,
      resolutionScale,
      shadowsEnabled:
        typeof parsed.shadowsEnabled === 'boolean'
          ? parsed.shadowsEnabled
          : DEFAULT_SETTINGS.shadowsEnabled,
      antialiasEnabled:
        typeof parsed.antialiasEnabled === 'boolean'
          ? parsed.antialiasEnabled
          : DEFAULT_SETTINGS.antialiasEnabled,
      crowdDetail:
        parsed.crowdDetail === 'LOW' || parsed.crowdDetail === 'HIGH'
          ? parsed.crowdDetail
          : DEFAULT_SETTINGS.crowdDetail,
    };
  } catch {
    return { ...DEFAULT_SETTINGS };
  }
}

export function saveSettings(settings: GameSettings): void {
  try {
    localStorage.setItem(SETTINGS_STORAGE_KEY, JSON.stringify(settings));
  } catch {
    // Ignore storage quota errors
  }
}
