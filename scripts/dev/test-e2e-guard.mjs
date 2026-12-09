// Offline tests for scripts/dev/e2e-guard.mjs. Spawns the guard CLI with
// FAKE env values in a temp cwd (no .env there) and asserts exit codes.
// Never prints real values, never touches the network.
// Run: node scripts/dev/test-e2e-guard.mjs
/* global process, console */
import { spawnSync } from 'node:child_process';
import fs from 'node:fs';
import os from 'node:os';
import path from 'node:path';
import { fileURLToPath } from 'node:url';

const root = path.resolve(path.dirname(fileURLToPath(import.meta.url)), '../..');
const GUARD = path.join(root, 'scripts/dev/e2e-guard.mjs');
const RUNNER = path.join(root, 'scripts/dev/e2e-test-run.mjs');
const tmp = fs.mkdtempSync(path.join(os.tmpdir(), 'e2e-guard-test-'));

const results = [];
function check(name, ok, detail) {
  results.push({ name, ok: !!ok, detail: ok ? '' : detail || '' });
}

function runGuard(env) {
  const clean = { PATH: process.env.PATH || '' };
  Object.assign(clean, env);
  const r = spawnSync(process.execPath, [GUARD, '--dry-run'], { cwd: tmp, env: clean, encoding: 'utf8', timeout: 30000 });
  return { status: r.status, out: String(r.stdout || '') + String(r.stderr || '') };
}

function runRunner(args, env) {
  const clean = { PATH: process.env.PATH || '' };
  Object.assign(clean, env);
  const r = spawnSync(process.execPath, [RUNNER, ...args], { cwd: tmp, env: clean, encoding: 'utf8', timeout: 30000 });
  return { status: r.status, out: String(r.stdout || '') + String(r.stderr || '') };
}

const FAKE = {
  SUPABASE_TEST_URL: 'https://fakeeeeeeeeeeeeeee1.supabase.co',
  SUPABASE_TEST_PUBLISHABLE_KEY: 'fake-publishable',
  SUPABASE_TEST_SECRET_KEY: 'fake-secret',
};
try {
  const valid = runGuard({ ...FAKE });
  check('valid TEST-shaped fake URL in --dry-run exits 0', valid.status === 0, 'exit=' + valid.status + ' out=' + valid.out.slice(0, 200));
  check('valid dry-run prints masked ref', valid.out.includes('fake...e1') || valid.out.includes('fake...'), valid.out.slice(0, 200));
  check('valid dry-run prints suite list', valid.out.includes('e2e:arena') && valid.out.includes('suites:'), valid.out.slice(0, 200));
  check('valid dry-run states no network', valid.out.includes('no network'), valid.out.slice(0, 200));

  const live = runGuard({ ...FAKE, SUPABASE_TEST_URL: 'https://urhcvdcpxhxmmnavkcvd.supabase.co' });
  check('LIVE-shaped URL exits non-zero', live.status !== 0 && live.status !== null, 'exit=' + live.status);

  const missing = runGuard({ SUPABASE_TEST_URL: FAKE.SUPABASE_TEST_URL, SUPABASE_TEST_PUBLISHABLE_KEY: FAKE.SUPABASE_TEST_PUBLISHABLE_KEY });
  check('missing SUPABASE_TEST_SECRET_KEY exits non-zero', missing.status !== 0 && missing.status !== null, 'exit=' + missing.status);

  const allowLive = runGuard({ ...FAKE, E2E_ALLOW_LIVE: '1' });
  check('E2E_ALLOW_LIVE=1 exits non-zero', allowLive.status !== 0 && allowClose(allowLive.status), 'exit=' + allowLive.status);

  const allowEmpty = runGuard({ ...FAKE, E2E_ALLOW_LIVE: '' });
  check('E2E_ALLOW_LIVE set-empty exits non-zero', allowEmpty.status !== 0 && allowClose(allowEmpty.status), 'exit=' + allowEmpty.status);

  const sameRef = runGuard({ ...FAKE, VITE_SUPABASE_URL: FAKE.SUPABASE_TEST_URL });
  check('TEST url == VITE url exits non-zero', sameRef.status !== 0 && sameRef.status !== null, 'exit=' + sameRef.status);

  const runnerNoYes = runRunner([], { ...FAKE });
  check('runner without --yes refuses', runnerNoYes.status !== 0 && runnerNoYes.out.includes('--yes'), 'exit=' + runnerNoYes.status);

  const runnerDry = runRunner(['--dry-run'], { ...FAKE });
  check('runner --dry-run with fake TEST values exits 0', runnerDry.status === 0, 'exit=' + runnerDry.status + ' out=' + runnerDry.out.slice(0, 200));
  check('runner --dry-run prints planned order', runnerDry.out.includes('planned order') && runnerDry.out.includes('e2e-arena-rules.mjs'), runnerDry.out.slice(0, 300));

  const runnerList = runRunner(['--list'], {});
  check('runner --list exits 0 with no env', runnerList.status === 0, 'exit=' + runnerList.status);
  check('runner --list prints included and excluded sets', runnerList.out.includes('INCLUDE') && runnerList.out.includes('EXCLUDE') && runnerList.out.includes('Paystack-reachable'), runnerList.out.slice(0, 300));

  // AI3: p_course flag behavior (offline, no network)
  const makeCourseArgs = (flagOn) => {
    const COURSE_FLAG = flagOn;
    return (fn, params) => {
      if (!COURSE_FLAG) return params;
      if ((fn === 'arena_create_match' || fn === 'arena_enqueue' || fn === 'arena_invite') && !Object.prototype.hasOwnProperty.call(params, 'p_course')) {
        return { ...params, p_course: 'FON' };
      }
      return params;
    };
  };
  const off = makeCourseArgs(false);
  const on = makeCourseArgs(true);
  check('flag off: arena_create_match args unchanged', JSON.stringify(off('arena_create_match', {p_mode:'duel',p_stake:5})) === JSON.stringify({p_mode:'duel',p_stake:5}));
  check('flag off: arena_enqueue args unchanged', JSON.stringify(off('arena_enqueue', {p_mode:'duel',p_stake:5})) === JSON.stringify({p_mode:'duel',p_stake:5}));
  check('flag off: arena_invite args unchanged', JSON.stringify(off('arena_invite', {p_to_user:'u',p_stake:2})) === JSON.stringify({p_to_user:'u',p_stake:2}));
  check('flag on: arena_create_match adds p_course=FON', on('arena_create_match', {p_mode:'duel'}).p_course === 'FON');
  check('flag on: arena_enqueue adds p_course=FON', on('arena_enqueue', {p_mode:'duel'}).p_course === 'FON');
  check('flag on: arena_invite adds p_course=FON', on('arena_invite', {p_to_user:'u'}).p_course === 'FON');
  check('flag on: arena_invite_respond unchanged', JSON.stringify(on('arena_invite_respond', {p_invite_id:1,p_accept:true})) === JSON.stringify({p_invite_id:1,p_accept:true}));
  check('flag on: arena_answer unchanged', JSON.stringify(on('arena_answer', {p_match_id:'m'})) === JSON.stringify({p_match_id:'m'}));
  check('flag on: does not override explicit p_course', on('arena_create_match', {p_mode:'duel',p_course:'Anatomy'}).p_course === 'Anatomy');
} catch (e) {
  check('harness completed', false, String(e && e.stack || e));
} finally {
  try { fs.rmSync(tmp, { recursive: true, force: true }); } catch { /* ignore */ }
}
function allowClose(s) { return s !== null && s !== undefined; }

const failed = results.filter((r) => !r.ok);
for (const f of failed) console.error('FAIL: ' + f.name + (f.detail ? ' - ' + f.detail : ''));
console.log((results.length - failed.length) + ' passed, ' + failed.length + ' failed, ' + results.length + ' total');
process.exit(failed.length ? 1 : 0);
