import { BoutStats } from '../types';

export function emptyStats(): BoutStats {
  return {
    sigLanded: 0,
    sigAttempted: 0,
    blocks: 0,
    guardBreaks: 0,
    takedownsLanded: 0,
    takedownsAttempted: 0,
    submissions: 0,
    damage: 0,
    powerHits: 0,
    counterHits: 0,
    rocks: 0,
    jabLanded: 0,
  };
}
