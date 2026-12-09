/* global process, console */
// TEST-only server_config seed, REPO-DERIVED from the migration files (no LIVE
// access: AK decision 1). Replays the server_config writes in version order:
//   arena_rules   v63 base -> v64 merges -> v78 invite expiry -> v90 no-activity
//   arena_bot_rules v86 insert (full replace)
//   arena_treasury v63 insert (full replace)
//   blitz_duel    v101 insert (on conflict do nothing)
//   economy       v80 insert (|| merge)
//   transfers     v81 insert (|| merge)
//   world_bank    v81 insert (|| merge)  <- the key behind BANK_UNAVAILABLE
//   loan          v50 insert -> v80 jsonb_set shark_require_balance_sc=250
//   social_loans  v109 insert (on conflict: description only)
// Values are UNVERIFIED against LIVE (no LIVE access in this prompt).
import fs from 'node:fs';
import path from 'node:path';
import { fileURLToPath } from 'node:url';

const root = path.resolve(path.dirname(fileURLToPath(import.meta.url)), '../..');
const LIVE_REF = 'urhcvdcpxhxmmnavkcvd';
const OUT_SQL = path.join(root, 'docs/1v1/_test-config-seed.sql');
const OUT_STMTS = path.join(root, 'docs/1v1/_test-config-seed-stmts.json');
const HEADER = '-- TEST ONLY. REPO-DERIVED, UNVERIFIED against LIVE. Never apply to LIVE.';

const ENTRIES = [
  {
    key: 'arena_rules',
    value: {
      format: 'blitz', question_count: 40, duration_seconds: 90,
      stakes: [1, 2, 5, 10, 20],
      grace_seconds: 15, heartbeat_gap_seconds: 10, no_show_seconds: 120,
      ready_timeout_seconds: 120, double_max: 2,
      score: { correct: 1, correct_double: 2, incorrect: 0, incorrect_double: 0, skip: 0 },
      presence_window_seconds: 90, stake_fixed: 2, practice_stake: 0,
      invite_ttl_seconds: 60, invite_expiry_seconds: 600, no_activity_seconds: 30,
    },
    provenance: [
      'scripts/migration-v63-arena-escrow-lifecycle.sql:183 (base insert)',
      'scripts/migration-v64-arena-wallet-practice-presence.sql:45 (|| grace/presence/stake_fixed/practice_stake)',
      'scripts/migration-v64-arena-wallet-practice-presence.sql:1064 (|| invite_ttl_seconds)',
      'scripts/migration-v78-arena-invites.sql:29 (jsonb_set invite_expiry_seconds=600)',
      'scripts/migration-v90-arena-no-activity.sql:59 (jsonb_set no_activity_seconds=30)',
    ],
  },
  {
    key: 'arena_bot_rules',
    value: {
      win_rates: { house: 0.40, zainab: 0.60, apollo: 0.90 },
      accuracy: { win: 0.93, lose: 0.42 },
    },
    provenance: ['scripts/migration-v86-arena-bot-winrates.sql:49 (insert/on conflict do update)'],
  },
  {
    key: 'arena_treasury',
    value: { user_id: null },
    provenance: ['scripts/migration-v63-arena-escrow-lifecycle.sql:183 (insert/on conflict do update)'],
  },
  {
    key: 'blitz_duel',
    value: {
      stake_sc: 2, win_payout_sc: 4, draw_refund_sc: 2, match_seconds: 90,
      default_pace: 6, min_pace: 3, max_pace: 12, question_count: 32,
      bot_accuracy: 0.70, bot_min_interval_ms: 3500, bot_max_interval_ms: 7500,
      bot_flow_min_ms: 8000, bot_flow_max_ms: 16000,
      rate_create_per_min: 5, rate_answer_per_min: 30,
      rate_skip_per_min: 30, rate_flow_per_min: 10,
    },
    provenance: ['scripts/migration-v101-blitz-duel.sql:47 (insert/on conflict do nothing)'],
  },
  {
    key: 'economy',
    value: { passive_faucets_enabled: false, premium_bonus_sc: 30, duel_wins_enabled: true, transfers_enabled: true },
    provenance: ['scripts/migration-v80-economy-sc-earn-faucets-loan.sql:35 (insert/merge ||)'],
  },
  {
    key: 'transfers',
    value: { min_sc: 1, max_sc: 200, daily_cap_sc: 500, hourly_count: 10, fee_sc: 0, enabled: true },
    provenance: ['scripts/migration-v81-transfers-world-bank.sql:21 (insert/merge ||)'],
  },
  {
    key: 'world_bank',
    value: {
      min_sc: 10, max_sc: 200, interest_pct: 10, term_days: 7,
      max_outstanding_sc: 400, max_active_loans: 1, capital_sc: 10000, enabled: true,
    },
    provenance: ['scripts/migration-v81-transfers-world-bank.sql:21 (insert/merge ||)'],
  },
  {
    key: 'loan',
    value: {
      normal_max_active_loans: 3, shark_max_active_loans: 10, interest_pct: 10,
      repayment_window_hours: 48, shark_license_fee_sc: 500, shark_require_balance_sc: 250,
      min_principal_sc: 1, max_principal_sc: 100000,
    },
    provenance: [
      'scripts/migration-v50-loan-shark.sql:38 (base insert/full replace)',
      'scripts/migration-v80-economy-sc-earn-faucets-loan.sql:132 (jsonb_set shark_require_balance_sc=250)',
    ],
  },
  {
    key: 'social_loans',
    value: {
      enabled: true, min_principal_sc: 5, max_principal_sc: 50,
      min_interest_pct: 0, max_interest_pct: 25, min_term_days: 1, max_term_days: 14,
      borrower_max_active: 1, lender_max_active: 3, lender_max_outstanding_sc: 100,
      pending_expiry_hours: 72, grace_hours: 24,
    },
    provenance: ['scripts/migration-v109-rival-loans.sql:26 (insert; on conflict updates description only)'],
  },
];

function loadEnv() {
  const env = { ...process.env };
  try {
    for (const line of fs.readFileSync(path.join(root, '.env'), 'utf8').split(/\r?\n/)) {
      const m = line.match(/^\s*([A-Za-z_][A-Za-z0-9_]*)\s*=\s*(.*)\s*$/);
      if (m && env[m[1]] === undefined) env[m[1]] = m[2];
    }
  } catch { /* process env only */ }
  return env;
}
const maskRef = (r) => (r ? r.slice(0, 4) + '...' + r.slice(-2) : '(none)');
const sqlQuote = (s) => "'" + String(s).replace(/'/g, "''") + "'";

function stmtFor(e) {
  return `INSERT INTO public.server_config (key, value) VALUES (${sqlQuote(e.key)}, ${sqlQuote(JSON.stringify(e.value))}::jsonb) ON CONFLICT (key) DO UPDATE SET value = excluded.value, updated_at = now();`;
}

function selfChecks() {
  const errs = [];
  const byKey = Object.fromEntries(ENTRIES.map((e) => [e.key, e.value]));
  if (!Array.isArray(byKey.arena_rules?.stakes) || !byKey.arena_rules.stakes.includes(5)) errs.push('arena_rules.stakes must include 5');
  if (byKey.arena_rules?.no_activity_seconds !== 30) errs.push('arena_rules.no_activity_seconds must be 30');
  if (byKey.loan?.shark_require_balance_sc !== 250) errs.push('loan.shark_require_balance_sc must be 250');
  if (byKey.blitz_duel?.stake_sc !== 2) errs.push('blitz_duel.stake_sc must be 2');
  if (byKey.world_bank?.enabled !== true) errs.push('world_bank.enabled must be true');
  for (const e of ENTRIES) if (!e.provenance.length) errs.push(e.key + ' missing provenance');
  return errs;
}

function staticChecks(sql, stmts) {
  const errs = [];
  if (!sql.startsWith(HEADER)) errs.push('sql missing TEST ONLY header');
  if (/\bDROP\b|\bTRUNCATE\b|\bDELETE\b/i.test(sql)) errs.push('sql contains DROP/TRUNCATE/DELETE');
  const banned = ['sbp_', 'sb_secret', 'eyJ', LIVE_REF];
  for (const b of banned) if (sql.includes(b)) errs.push('sql contains banned token/ref: ' + b.slice(0, 4));
  if (!stmts.length) errs.push('no statements');
  for (const s of stmts) {
    if (!/^INSERT INTO public\.server_config \(key, value\) VALUES \(/.test(s)) errs.push('unexpected statement shape');
    if (!s.includes('ON CONFLICT (key) DO UPDATE')) errs.push('statement not idempotent');
  }
  return errs;
}

function main() {
  const write = process.argv.includes('--write');
  const env = loadEnv();
  const ref = ((env.SUPABASE_TEST_URL || '').match(/https?:\/\/([^.]+)\./) || [])[1] || '';
  const viteRef = ((env.VITE_SUPABASE_URL || '').match(/https?:\/\/([^.]+)\./) || [])[1] || '';
  if (!ref) { console.error('REFUSED: SUPABASE_TEST_URL missing (cannot confirm TEST target)'); process.exit(2); }
  if (ref === LIVE_REF || (viteRef && ref === viteRef)) { console.error('REFUSED: target resolves to LIVE ref ' + maskRef(ref)); process.exit(2); }
  console.log('target ref (masked)=' + maskRef(ref) + ' (TEST-only generator, repo-derived)');

  const valueErrs = selfChecks();
  if (valueErrs.length) { console.error('VALUE CHECK FAILED:\n- ' + valueErrs.join('\n- ')); process.exit(1); }

  const stmts = ENTRIES.map(stmtFor);
  const sql = [HEADER]
    .concat(ENTRIES.map((e, i) => ['-- provenance ' + e.key + ':', ...e.provenance.map((p) => '--   ' + p), stmts[i]].join('\n')))
    .join('\n\n') + '\n';

  const errs = staticChecks(sql, stmts);
  if (errs.length) { console.error('STATIC CHECK FAILED:\n- ' + errs.join('\n- ')); process.exit(1); }
  console.log('static checks: PASS');
  console.log('keys=' + ENTRIES.length + ' (' + ENTRIES.map((e) => e.key).join(', ') + ')');
  console.log('arena_rules stakes=' + JSON.stringify(ENTRIES.find((e) => e.key === 'arena_rules').value.stakes));

  if (!write) { console.log('dry-run (pass --write to emit files)'); return; }
  fs.writeFileSync(OUT_STMTS, JSON.stringify(stmts, null, 2) + '\n', 'utf8');
  fs.writeFileSync(OUT_SQL, sql, 'utf8');
  console.log('wrote ' + path.relative(root, OUT_STMTS));
  console.log('wrote ' + path.relative(root, OUT_SQL));
}
main();
