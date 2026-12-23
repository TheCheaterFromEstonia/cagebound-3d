import { runBalanceSimulation } from './balance';
import type { BalanceSimPreset } from './types';

self.onmessage = (e: MessageEvent<{ presets: BalanceSimPreset[]; boutCount: number }>) => {
  for (const preset of e.data.presets) {
    self.postMessage(runBalanceSimulation(preset, e.data.boutCount));
  }
  self.postMessage(null);
};
