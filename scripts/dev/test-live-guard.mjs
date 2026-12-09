// Offline tests for scripts/dev/live-guard.mjs + guarded operator scripts.
// Spawns representative scripts with FAKE env in a temp cwd (fake .env with a
// LIVE-shaped URL) and asserts exit 2 before any network call. No real values.
// Run: node scripts/dev/test-live-guard.mjs
/* global process, console */
import { spawnSync } from 'node:child_process';
import fs from 'node:fs';
import os from 'node:os';
import path from 'node:path';
import { fileURLToPath } from 'node:url';
import { assertLiveOptIn, liveOptInOk } from './live-guard.mjs';

const root = path.resolve(path.dirname(fileURLToPath(import.meta.url)), '../..');
const tmp = fs.mkdtempSync(path.join(os.tmpdir(), 'live-guard-test-'));
fs.writeFileSync(path.join(tmp, '.env'), 'VITE_SUPABASE_URL=https://urhcvdcpxhxmmnavkcvd.supabase.co\n', 'utf8');

let failures = 0;
function check(name, ok, detail) {
  console.log((ok ? 'PASS ' : 'FAIL ') + name + (ok ? '' : ' :: ' + detail));
  if (!ok) failures++;
}

function spawnScript(rel) {
  const env = {
    PATH: process.env.PATH || '',
    VITE_SUPABASE_URL: 'https://urhcvdcpxhxmmnavkcvd.supabase.co',
  };
  const r = spawnSync(process.execPath, [path.join(root, rel)], { cwd: tmp, env, encoding: 'utf8', timeout: 30000 });
  return { status: r.status, out: String(r.stdout || '') + String(r.stderr || '') };
}

try {
  for (const rel of ['scripts/run-migration.mjs', 'scripts/_q.mjs']) {
    const r = spawnScript(rel);
    check(rel + ' refuses LIVE ref without opt-in (exit 2, no network)', r.status === 2 && r.out.includes('REFUSING LIVE'), 'exit=' + r.status + ' out=' + r.out.slice(0, 200));
    check(rel + ' refusal prints masked ref only', r.out.includes('urhc...vd'), r.out.slice(0, 200));
  }
  // X2 rerouted read-only scripts: routed through the readonly helper, no
  // writer opt-in left in them, no direct Management-API fetch of their own.
  for (const rel of ['scripts/dev/gen-test-bootstrap.mjs', 'scripts/_policies-live.mjs']) {
    const text = fs.readFileSync(path.join(root, rel), 'utf8');
    check(rel + ' routes through sql-live-readonly helper', text.includes('runReadonlyQuery') && text.includes('sql-live-readonly.mjs'), 'helper import missing');
    check(rel + ' has no writer opt-in or direct fetch left', !text.includes('assertLiveOptIn') && !text.includes('api.supabase.com'), 'writer guard or direct fetch still present');
  }
  let threw = false;
  try { assertLiveOptIn('zzzzfake000000000000', ['node', 'x'], {}); } catch { threw = true; }
  check('non-LIVE ref passes silently', !threw, 'threw');
  const LIVE = 'urhcvdcpxhxmmnavkcvd';
  check('only --force-live is not enough (writer needs both)', liveOptInOk(LIVE, ['node', 'x', '--force-live'], {}) === false, '');
  check('only CONFIRM_LIVE=1 is not enough', liveOptInOk(LIVE, ['node', 'x'], { CONFIRM_LIVE: '1' }) === false, '');
  check('both --force-live and CONFIRM_LIVE=1 pass', liveOptInOk(LIVE, ['node', 'x', '--force-live'], { CONFIRM_LIVE: '1' }) === true, '');
  check('non-LIVE ref passes with neither flag', liveOptInOk('zzzzfake000000000000', ['node', 'x'], {}) === true, '');
  // Y0: sql-test guard has no prefix requirement - LIVE-refusal (exit 2,
  // lines with KNOWN_LIVE_REF) stays, any other TEST ref passes the stage.
  const sqlTestText = fs.readFileSync(path.join(root, 'scripts/dev/sql-test.mjs'), 'utf8');
  check('sql-test has no nsku prefix check', !sqlTestText.includes("startsWith('nsku')"), 'prefix check still present');
  check('sql-test keeps LIVE-ref refusal', sqlTestText.includes('KNOWN_LIVE_REF') && sqlTestText.includes('process.exit(2)'), 'LIVE refusal missing');

  // Spawn-level: one flag only still refuses before any network.
  const oneFlag = spawnSync(process.execPath, [path.join(root, 'scripts/run-migration.mjs'), '--force-live'], {
    cwd: tmp,
    env: { PATH: process.env.PATH || '', VITE_SUPABASE_URL: 'https://urhcvdcpxhxmmnavkcvd.supabase.co' },
    encoding: 'utf8',
    timeout: 30000,
  });
  const oneFlagOut = String(oneFlag.stdout || '') + String(oneFlag.stderr || '');
  check('run-migration with only --force-live refuses (exit 2)', oneFlag.status === 2 && oneFlagOut.includes('REFUSING LIVE'), 'exit=' + oneFlag.status + ' out=' + oneFlagOut.slice(0, 160));

  // Both flags + no token anywhere: guard passes, script stops at its
  // missing-token check (exit 1) BEFORE any fetch - proves guard stage passed.
  const both = spawnSync(process.execPath, [path.join(root, 'scripts/run-migration.mjs'), '--force-live'], {
    cwd: tmp,
    env: { PATH: process.env.PATH || '', CONFIRM_LIVE: '1' },
    encoding: 'utf8',
    timeout: 30000,
  });
  const bothOut = String(both.stdout || '') + String(both.stderr || '');
  check('run-migration with both flags passes guard (stops at missing-token, no fetch)', both.status === 1 && bothOut.includes('ACCESS_TOKEN') && !bothOut.includes('REFUSING'), 'exit=' + both.status + ' out=' + bothOut.slice(0, 200));

  // AE1: loaders read SUPABASE_TEST_ACCESS_TOKEN only - the old
  // SUPABASE_TEST_ACCESS_KEY name alone must refuse (no fallback).
  for (const rel of ['scripts/dev/run-test-bootstrap.mjs', 'scripts/dev/parity-check.mjs']) {
    const r = spawnSync(process.execPath, [path.join(root, rel), '--dry-run'], {
      cwd: tmp,
      env: {
        PATH: process.env.PATH || '',
        SUPABASE_TEST_URL: 'https://zzzzfake000000000000.supabase.co',
        SUPABASE_TEST_ACCESS_KEY: 'sbp_' + 'f4k3'.repeat(10),
        SUPABASE_TEST_ACCESS_TOKEN: '',
      },
      encoding: 'utf8',
      timeout: 30000,
    });
    const out = String(r.stdout || '') + String(r.stderr || '');
    check(path.basename(rel) + ' refuses when only old KEY name set (missing TOKEN)', r.status === 1 && out.includes('SUPABASE_TEST_ACCESS_TOKEN'), 'exit=' + r.status + ' out=' + out.slice(0, 160));
  }

  // AJ1/AK1: the TEST-facing loader reads SUPABASE_TEST_ACCESS_TOKEN only -
  // the LIVE-style SUPABASE_ACCESS_TOKEN name alone must refuse (no fallback).
  {
    const r = spawnSync(process.execPath, [path.join(root, 'scripts/dev/sql-test.mjs'), 'select 1'], {
      cwd: tmp,
      env: {
        PATH: process.env.PATH || '',
        SUPABASE_TEST_URL: 'https://zzzzfake000000000000.supabase.co',
        VITE_SUPABASE_URL: 'https://zzzzfake000000000000.supabase.co',
        SUPABASE_ACCESS_TOKEN: 'fake-token',
      },
      encoding: 'utf8',
      timeout: 30000,
    });
    const out = String(r.stdout || '') + String(r.stderr || '');
    check('sql-test.mjs refuses when only SUPABASE_ACCESS_TOKEN set (missing TOKEN)', r.status === 1 && out.includes('SUPABASE_TEST_ACCESS_TOKEN'), 'exit=' + r.status + ' out=' + out.slice(0, 160));
  }

  // AK1: the LIVE helper reads SUPABASE_LIVE_ACCESS_TOKEN only.
  const helper = path.join(root, 'scripts/dev/sql-live-readonly.mjs');
  const runHelper = (env, sql = 'select 1') => {
    const r = spawnSync(process.execPath, [helper, sql], { cwd: tmp, env: { PATH: process.env.PATH || '', VITE_SUPABASE_URL: 'https://zzzzfake000000000000.supabase.co', ...env }, encoding: 'utf8', timeout: 30000 });
    return { status: r.status, out: String(r.stdout || '') + String(r.stderr || '') };
  };
  {
    const r = runHelper({});
    check('live helper refuses with no LIVE token (clear message, no request)', r.status === 1 && r.out.includes('LIVE reads are disabled: SUPABASE_LIVE_ACCESS_TOKEN is not set.'), 'exit=' + r.status + ' out=' + r.out.slice(0, 160));
  }
  {
    const r = runHelper({ SUPABASE_TEST_ACCESS_TOKEN: 'fake-test-token' });
    check('live helper refuses when only TEST token set', r.status === 1 && r.out.includes('SUPABASE_LIVE_ACCESS_TOKEN is not set'), 'exit=' + r.status + ' out=' + r.out.slice(0, 160));
  }
  {
    const r = runHelper({ SUPABASE_ACCESS_TOKEN: 'fake-token' });
    check('live helper refuses when only old SUPABASE_ACCESS_TOKEN set', r.status === 1 && r.out.includes('SUPABASE_LIVE_ACCESS_TOKEN is not set'), 'exit=' + r.status + ' out=' + r.out.slice(0, 160));
  }
  {
    const r = runHelper({ SUPABASE_LIVE_ACCESS_TOKEN: 'same-fake-token', SUPABASE_TEST_ACCESS_TOKEN: 'same-fake-token' });
    check('live helper refuses when LIVE token equals TEST token', r.status === 2 && r.out.includes('REFUSED') && r.out.includes('equals the TEST token'), 'exit=' + r.status + ' out=' + r.out.slice(0, 160));
  }

  // Read-only helper (scripts/dev/sql-live-readonly.mjs): every write shape
  // must be refused before fetch. Fake LIVE token + fake VITE URL via process
  // env (no TEST token, so the equality guard is skipped).
  const writeStmts = [
    'INSERT INTO public.t VALUES (1)',
    'UPDATE public.t SET x = 1',
    'DELETE FROM public.t',
    'DROP TABLE public.t',
    'CREATE TABLE public.t (id int)',
    'ALTER TABLE public.t ADD COLUMN y int',
    'TRUNCATE TABLE public.t',
    'GRANT SELECT ON public.t TO anon',
    'select 1; DROP TABLE public.t',
    '-- comment\nDELETE FROM public.t',
    '/* comment */ UPDATE public.t SET x = 1',
    'WITH t AS (DELETE FROM public.t RETURNING id) SELECT * FROM t',
  ];
  for (const stmt of writeStmts) {
    const r = spawnSync(process.execPath, [helper, stmt], {
      cwd: tmp,
      env: { PATH: process.env.PATH || '', SUPABASE_LIVE_ACCESS_TOKEN: 'fake-token', VITE_SUPABASE_URL: 'https://zzzzfake000000000000.supabase.co' },
      encoding: 'utf8',
      timeout: 30000,
    });
    const out = String(r.stdout || '') + String(r.stderr || '');
    check('readonly helper refuses: ' + stmt.slice(0, 44).replace(/\n/g, ' '), r.status === 2 && out.includes('REFUSED'), 'exit=' + r.status + ' out=' + out.slice(0, 160));
  }
} catch (e) {
  check('harness completed', false, String(e && e.stack || e));
} finally {
  try { fs.rmSync(tmp, { recursive: true, force: true }); } catch { /* ignore */ }
}

console.log(failures === 0 ? 'test-live-guard: ALL PASS' : 'test-live-guard: ' + failures + ' FAILURE(S)');
process.exit(failures === 0 ? 0 : 1);
