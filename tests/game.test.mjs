import { test } from 'node:test';
import assert from 'node:assert/strict';
import { runnerImport } from 'vite';

const load = async (path) => (await runnerImport(path)).module;
const { createRng } = await load('/src/game/engine/random.ts');
const { applyCareerExtras } = await load('/src/game/career.ts');
const { DEFAULT_CAREER, BALANCE_PRESETS } = await load('/src/game/constants.ts');
const { runBalanceSimulation } = await load('/src/game/balance.ts');

test('same seed gives the same numbers', () => {
  const a = createRng(7);
  const b = createRng(7);
  for (let i = 0; i < 100; i++) assert.equal(a(), b());
});

test('seeded balance runs repeat exactly', () => {
  const run = () => {
    const { elapsedMs, ...report } = runBalanceSimulation(BALANCE_PRESETS[0], 5, 42);
    return report;
  };
  assert.deepEqual(run(), run());
});

const fight = { opponent: 'X', promotionId: 0, purse: 100, method: 'KO / TKO', outcome: 'W' };

test('three wins earn a belt once, without mutating the input', () => {
  let career = DEFAULT_CAREER;
  for (let i = 0; i < 4; i++) career = applyCareerExtras(career, fight).career;
  assert.deepEqual(career.titles, [0]);
  assert.equal(career.streak, 4);
  assert.equal(DEFAULT_CAREER.history.length, 0);
});

test('a forfeit resets the streak and pays no bonus', () => {
  const start = { ...DEFAULT_CAREER, streak: 3, fans: 500 };
  const res = applyCareerExtras(start, { ...fight, outcome: 'L', method: 'FORFEIT', forfeit: true, purse: 0 });
  assert.equal(res.career.streak, 0);
  assert.equal(res.bonus, 0);
  assert.equal(res.career.fans, 420);
});
