// Pure-Node bot outcome simulator (seeded RNG, no network, no DB).
// Run: node scripts/dev/sim-bots.mjs
// Models the CURRENT server bot (see docs/1v1/BOT-ANALYSIS.md):
//   - outcome pre-decided at create: bot_will_win ~ Bernoulli(win_rate[tier])
//   - per-question accuracy 0.93 (will-win) / 0.42 (will-lose), skip prob 0.03
//   - bot Double (x2) at index question_count/2 = 20; one shared 90s clock,
//     40 questions; bot answers an index only when the human answers it.
// Human model: accuracy a per answered question (independent), never skips,
// Double at index 20 (symmetric assumption), think times lognormal
// (median m seconds, sigma 0.6). Unreached questions score 0 for both.
function mulberry32(seed) {
  let a = seed >>> 0;
  return function () {
    a |= 0; a = (a + 0x6D2B79F5) | 0;
    let t = Math.imul(a ^ (a >>> 15), 1 | a);
    t = (t + Math.imul(t ^ (t >>> 7), 61 | t)) ^ t;
    return ((t ^ (t >>> 14)) >>> 0) / 4294967296;
  };
}

const rand = mulberry32(20261207);
function gauss() {
  let u = 0;
  let v = 0;
  while (u === 0) u = rand();
  while (v === 0) v = rand();
  return Math.sqrt(-2 * Math.log(u)) * Math.cos(2 * Math.PI * v);
}
const lognormal = (median, sigma) => median * Math.exp(sigma * gauss());

const TIERS = [
  { key: 'house', name: 'The House', winRate: 0.40, target: 0.40 },
  { key: 'zainab', name: 'Nurse Zainab', winRate: 0.60, target: 0.60 },
  { key: 'apollo', name: 'Prof. Apollo', winRate: 0.90, target: 0.90 },
];
const ACC_WIN = 0.93;
const ACC_LOSE = 0.42;
const SKIP_P = 0.03;
const QUESTIONS = 40;
const CLOCK_S = 90;
const DOUBLE_IDX = QUESTIONS / 2;
const SIGMA = 0.6;
const N = 20000;

function playMatch2(humanAcc, medianThink, tier) {
  const botWillWin = rand() < tier.winRate;
  const botSkill = botWillWin ? ACC_WIN : ACC_LOSE;
  let humanPts = 0, botPts = 0, humanCorrect = 0, botCorrect = 0;
  let clock = 0;
  for (let i = 0; i < QUESTIONS; i++) {
    clock += lognormal(medianThink, SIGMA);
    if (clock > CLOCK_S) break;
    const mult = i === DOUBLE_IDX ? 2 : 1;
    if (rand() < humanAcc) { humanPts += mult; humanCorrect++; }
    if (rand() < SKIP_P) {
      // bot skip: 0 points, no correct
    } else if (rand() < botSkill) {
      botPts += mult; botCorrect++;
    }
  }
  if (botPts !== humanPts) return botPts > humanPts ? 1 : 0;
  if (botCorrect !== humanCorrect) return botCorrect > humanCorrect ? 1 : 0;
  return 0.5;
}

function rate(humanAcc, medianThink, tier) {
  let wins = 0;
  for (let n = 0; n < N; n++) wins += playMatch2(humanAcc, medianThink, tier);
  const p = wins / N;
  const half = 1.96 * Math.sqrt((p * (1 - p)) / N);
  return { p, lo: Math.max(0, p - half), hi: Math.min(1, p + half) };
}

const ACCS = [];
for (let a = 0.30; a <= 0.9001; a += 0.05) ACCS.push(Math.round(a * 100) / 100);
const THINKS = [2.15, 4.5, 9];

const grid = new Map();
for (const tier of TIERS) {
  for (const m of THINKS) {
    const row = [];
    for (const a of ACCS) {
      const r = rate(a, m, tier);
      grid.set(tier.key + '|' + m + '|' + a, r);
      row.push(a.toFixed(2) + ':' + r.p.toFixed(3));
    }
    console.log(tier.name + ' medianThink=' + m + 's botWinRate by humanAcc ' + row.join(' '));
  }
}

console.log('--- typical human (acc 0.60, median 2.15s from LIVE reference) ---');
for (const tier of TIERS) {
  const r = grid.get(tier.key + '|2.15|0.6');
  console.log(tier.name + ' winRate param=' + tier.winRate + ' simulated=' + r.p.toFixed(3) + ' 95%CI [' + r.lo.toFixed(3) + ', ' + r.hi.toFixed(3) + '] target=' + tier.target + ' gap=' + (r.p - tier.target >= 0 ? '+' : '') + (r.p - tier.target).toFixed(3));
}

console.log('--- closest grid cells to tier targets ---');
for (const tier of TIERS) {
  let best = null;
  for (const m of THINKS) {
    for (const a of ACCS) {
      const r = grid.get(tier.key + '|' + m + '|' + a);
      const d = Math.abs(r.p - tier.target);
      if (!best || d < best.d) best = { d, a, m, p: r.p };
    }
  }
  console.log(tier.name + ' target ' + tier.target + ' closest: humanAcc=' + best.a + ' medianThink=' + best.m + 's simulated=' + best.p.toFixed(3));
}
console.log('matches per cell: ' + N + ' (draws count 0.5)');
