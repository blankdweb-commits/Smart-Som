// Gated e2e runner for TEST (API-only baseline set). Nothing runs without
// --yes; --list and --dry-run make no network call. Real runs go through
// the S2 guard (scripts/dev/e2e-guard.mjs) before any suite process starts.
// Run: node scripts/dev/e2e-test-run.mjs [--list|--dry-run|--yes]
/* global process, console */
import { spawnSync } from 'node:child_process';
import fs from 'node:fs';
import path from 'node:path';
import { fileURLToPath } from 'node:url';
import { assertTestTarget, targetStatus, maskRef } from './e2e-guard.mjs';

const root = path.resolve(path.dirname(fileURLToPath(import.meta.url)), '../..');
const BASELINE_OUT = path.join(root, 'docs/1v1/_e2e-baseline.json');
const SUITE_TIMEOUT_MS = 300000;

// Classification from S2/T2 recon (first-call evidence in the T2 report).
// include=true only for supabase-only arena/blitz/wallet/coins suites + rules.
const SUITES = [
  // [file, hostClass, createsUsers, cleansUp, include, reason]
  ['e2e-admin-card.mjs', 'browser/localhost', false, false, false, 'browser/localhost app'],
  ['e2e-admin.mjs', 'browser/localhost', false, false, false, 'browser/localhost app'],
  ['e2e-anon-v62.mjs', 'supabase-only', true, true, false, 'supabase-only but outside arena/blitz/wallet/coins scope'],
  ['e2e-anonymous-lifecycle.mjs', 'supabase-only', true, true, false, 'supabase-only but outside arena/blitz/wallet/coins scope'],
  ['e2e-arena.mjs', 'supabase-only', true, true, true, 'arena (default set)'],
  ['e2e-arena-rules.mjs', 'supabase-only', true, true, true, 'rules suite (default set)'],
  ['e2e-auth-flow.mjs', 'browser/localhost', false, false, false, 'browser/localhost app'],
  ['e2e-blitz-duel.mjs', 'supabase-only', true, true, true, 'blitz (default set)'],
  ['e2e-cache-security.mjs', 'other/offline', false, false, false, 'offline unit suite, no TEST target'],
  ['e2e-community-ephemeral.mjs', 'browser/localhost', false, false, false, 'browser/localhost app'],
  ['e2e-community.mjs', 'browser/localhost', false, false, false, 'browser/localhost app'],
  ['e2e-course-quota-ui.mjs', 'browser/localhost', false, false, false, 'browser/localhost app'],
  ['e2e-course-quota.mjs', 'supabase-only', true, true, false, 'supabase-only but outside arena/blitz/wallet/coins scope'],
  ['e2e-duel-lobby.mjs', 'supabase-only', true, true, true, 'duel lobby, arena-adjacent (default set)'],
  ['e2e-economy.mjs', 'supabase-only', true, true, true, 'coins/economy (default set)'],
  ['e2e-flashcard-access.mjs', 'supabase-only', true, true, false, 'supabase-only but outside arena/blitz/wallet/coins scope'],
  ['e2e-flashcard-study.mjs', 'browser/localhost', false, false, false, 'browser/localhost app'],
  ['e2e-free-quota-courses.mjs', 'browser/localhost', false, false, false, 'browser/localhost app'],
  ['e2e-full.mjs', 'browser/localhost', false, false, false, 'browser/localhost app'],
  ['e2e-group-quiz-sc.mjs', 'browser/localhost', false, false, false, 'browser/localhost app'],
  ['e2e-guest-preview.mjs', 'localhost', false, false, false, 'localhost app/API'],
  ['e2e-image-post.mjs', 'browser/localhost', false, false, false, 'browser/localhost app'],
  ['e2e-lecture.mjs', 'localhost', true, true, false, 'localhost app/API'],
  ['e2e-license-renewal.mjs', 'supabase-only', true, true, false, 'supabase-only but outside arena/blitz/wallet/coins scope'],
  ['e2e-live-events-ui.mjs', 'browser/localhost', true, true, false, 'browser/localhost app'],
  ['e2e-live-events.mjs', 'supabase-only', true, true, false, 'supabase-only but outside arena/blitz/wallet/coins scope'],
  ['e2e-loan-shark.mjs', 'supabase-only', true, true, false, 'supabase-only but outside arena/blitz/wallet/coins scope'],
  ['e2e-marketplace.mjs', 'paystack', true, true, false, 'Paystack-reachable (HTTP stubbed in-suite, real key would leave the sandbox)'],
  ['e2e-mobile.mjs', 'browser/localhost', false, false, false, 'browser/localhost app'],
  ['e2e-payment.mjs', 'browser/localhost', false, false, false, 'browser/localhost app'],
  ['e2e-paystack-safe.mjs', 'paystack', false, false, false, 'Paystack-reachable'],
  ['e2e-premium.mjs', 'paystack', true, true, false, 'Paystack-reachable (HTTP stubbed in-suite, real key would leave the sandbox)'],
  ['e2e-quiz-flow.mjs', 'browser/localhost', false, false, false, 'browser/localhost app'],
  ['e2e-quiz-pharm.mjs', 'browser/localhost', false, false, false, 'browser/localhost app'],
  ['e2e-quota-api.mjs', 'supabase-only', true, true, false, 'supabase-only but outside arena/blitz/wallet/coins scope'],
  ['e2e-relationships.mjs', 'supabase-only', true, true, false, 'supabase-only but outside arena/blitz/wallet/coins scope'],
  ['e2e-render-check.mjs', 'browser/localhost', false, false, false, 'browser/localhost app'],
  ['e2e-reply-and-speed.mjs', 'browser/localhost', false, false, false, 'browser/localhost app'],
  ['e2e-social-hub.mjs', 'browser/localhost', true, true, false, 'browser/localhost app'],
  ['e2e-social-money.mjs', 'browser/localhost', true, true, false, 'browser/localhost app'],
  ['e2e-speed-toggles.mjs', 'browser/localhost', false, false, false, 'browser/localhost app'],
  ['e2e-study-groups.mjs', 'browser/localhost', false, false, false, 'browser/localhost app'],
  ['e2e-v99-onboarding-event.mjs', 'browser/localhost', true, true, false, 'browser/localhost app'],
  ['e2e-wallet-http.mjs', 'localhost', true, true, false, 'dropped from default set to strict supabase-only (owner decision U2); localhost serve-api child'],
  ['e2e-weakness.mjs', 'browser/localhost', false, false, false, 'browser/localhost app'],
];

const ORDER = [
  'e2e-arena.mjs',
  'e2e-duel-lobby.mjs',
  'e2e-blitz-duel.mjs',
  'e2e-economy.mjs',
  'e2e-arena-rules.mjs',
];

const included = SUITES.filter((s) => s[4]);
const orderedIncluded = ORDER.map((f) => SUITES.find((s) => s[0] === f)).filter(Boolean);

function printList() {
  console.log('default set (' + included.length + '):');
  for (const s of orderedIncluded) console.log('  INCLUDE ' + s[0] + ' | ' + s[1] + ' | creates=' + s[2] + ' cleans=' + s[3] + ' | ' + s[5]);
  console.log('excluded (' + (SUITES.length - included.length) + '):');
  for (const s of SUITES.filter((x) => !x[4])) console.log('  EXCLUDE ' + s[0] + ' | ' + s[1] + ' | creates=' + s[2] + ' cleans=' + s[3] + ' | ' + s[5]);
}

function parseCounts(out) {
  const passedMatch = [...out.matchAll(/(\d+)\s+passed/g)];
  const failedMatch = [...out.matchAll(/(\d+)\s+failed/g)];
  if (passedMatch.length || failedMatch.length) {
    return {
      passed: passedMatch.length ? Number(passedMatch[passedMatch.length - 1][1]) : 0,
      failed: failedMatch.length ? Number(failedMatch[failedMatch.length - 1][1]) : 0,
    };
  }
  const lines = out.split('\n');
  return {
    passed: lines.filter((l) => /^PASS\b/.test(l.trim())).length,
    failed: lines.filter((l) => /^FAIL\b/.test(l.trim())).length,
  };
}

async function leftoverReport(env) {
  // Read-only counts on TEST after a real run. Never deletes anything.
  try {
    const { createClient } = await import('@supabase/supabase-js');
    const admin = createClient(env.SUPABASE_TEST_URL, env.SUPABASE_TEST_SECRET_KEY, { auth: { persistSession: false } });
    let leftoverUsers = 0;
    const ids = [];
    for (let page = 1; page <= 20; page++) {
      const { data, error } = await admin.auth.admin.listUsers({ page, perPage: 200 });
      if (error || !data?.users?.length) break;
      const testUsers = data.users.filter((u) => /@test\.local$/.test(u.email || ''));
      leftoverUsers += testUsers.length;
      for (const u of testUsers) ids.push(u.id);
      if (data.users.length < 200) break;
    }
    let leftoverMatches = 0;
    let leftoverQueue = 0;
    if (ids.length) {
      const { count: mc } = await admin.from('competitive_matches').select('id', { count: 'exact', head: true }).in('creator_id', ids);
      const { count: qc } = await admin.from('arena_queue').select('user_id', { count: 'exact', head: true }).in('user_id', ids);
      leftoverMatches = mc || 0;
      leftoverQueue = qc || 0;
    }
    console.log('leftover report (read-only): testUsers=' + leftoverUsers + ' matches=' + leftoverMatches + ' queueRows=' + leftoverQueue + ' (nothing deleted)');
    return { leftoverUsers, leftoverMatches, leftoverQueue };
  } catch (e) {
    console.log('leftover report unavailable: ' + String(e && e.message || e).slice(0, 160));
    return null;
  }
}

const args = process.argv.slice(2);
if (args.includes('--list')) {
  printList();
  process.exit(0);
}

const status = targetStatus();
if (args.includes('--dry-run') && !args.includes('--yes')) {
  console.log('target ref=' + maskRef(status.ref) + ' vite-ref=' + maskRef(status.viteRef) + ' ok=' + status.ok);
  if (!status.ok) { console.error('E2E REFUSED (no network made): ' + status.reasons.join('; ')); process.exit(2); }
  console.log('planned order: ' + orderedIncluded.map((s) => s[0]).join(', '));
  console.log('dry-run: no network call made, no suite started');
  process.exit(0);
}

if (!args.includes('--yes')) {
  console.error('REFUSED: real e2e run requires --yes (use --list or --dry-run for a no-network preview)');
  process.exit(2);
}

assertTestTarget();
const env = { ...process.env };
const newSchema = args.includes('--new-schema');
if (newSchema) env.E2E_COURSE_RPC = '1';
console.log('target ref=' + maskRef(status.ref) + ' (guard passed; real run, one process per suite, no retries)' + (newSchema ? ' [new-schema: E2E_COURSE_RPC=1]' : ''));

const startedAt = new Date().toISOString();
const results = [];
let anyFail = false;
for (const s of orderedIncluded) {
  const file = path.join(root, 'scripts', s[0]);
  console.log('--- running ' + s[0] + ' ---');
  const t0 = Date.now();
  const r = spawnSync(process.execPath, [file], { cwd: root, env, encoding: 'utf8', timeout: SUITE_TIMEOUT_MS, maxBuffer: 64 * 1024 * 1024 });
  const durationMs = Date.now() - t0;
  const out = String(r.stdout || '') + String(r.stderr || '');
  const counts = parseCounts(out);
  const timedOut = Boolean(r.error && String(r.error.message || '').includes('ETIMEDOUT'));
  const exitCode = timedOut ? -1 : (typeof r.status === 'number' ? r.status : -1);
  if (exitCode !== 0) anyFail = true;
  results.push({ suite: s[0], exitCode, durationMs, passed: counts.passed, failed: counts.failed, timedOut });
  console.log(s[0] + ' exit=' + exitCode + ' durationMs=' + durationMs + ' passed=' + counts.passed + ' failed=' + counts.failed + (timedOut ? ' TIMEOUT' : ''));
}

const baseline = {
  startedAt,
  finishedAt: new Date().toISOString(),
  refMasked: maskRef(status.ref),
  suites: results,
  totals: {
    suites: results.length,
    passed: results.reduce((n, r) => n + r.passed, 0),
    failed: results.reduce((n, r) => n + r.failed, 0),
    failedSuites: results.filter((r) => r.exitCode !== 0).length,
  },
};
fs.writeFileSync(BASELINE_OUT, JSON.stringify(baseline, null, 2) + '\n', 'utf8');
console.log('baseline written: docs/1v1/_e2e-baseline.json');

const leftovers = await leftoverReport(env);
if (leftovers) baseline.leftovers = leftovers;
fs.writeFileSync(BASELINE_OUT, JSON.stringify(baseline, null, 2) + '\n', 'utf8');

process.exit(anyFail ? 1 : 0);
