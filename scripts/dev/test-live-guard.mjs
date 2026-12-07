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
import { assertLiveOptIn } from './live-guard.mjs';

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
    ACCESS_TOKEN: 'fake-token',
    SUPABASE_ACCESS_TOKEN: 'fake-token',
    VITE_SUPABASE_URL: 'https://urhcvdcpxhxmmnavkcvd.supabase.co',
  };
  const r = spawnSync(process.execPath, [path.join(root, rel)], { cwd: tmp, env, encoding: 'utf8', timeout: 30000 });
  return { status: r.status, out: String(r.stdout || '') + String(r.stderr || '') };
}

try {
  for (const rel of ['scripts/run-migration.mjs', 'scripts/_q.mjs', 'scripts/dev/gen-test-bootstrap.mjs']) {
    const r = spawnScript(rel);
    check(rel + ' refuses LIVE ref without opt-in (exit 2, no network)', r.status === 2 && r.out.includes('REFUSING LIVE'), 'exit=' + r.status + ' out=' + r.out.slice(0, 200));
    check(rel + ' refusal prints masked ref only', r.out.includes('urhc...vd'), r.out.slice(0, 200));
  }
  let threw = false;
  try { assertLiveOptIn('nskufake000000000000', ['node', 'x'], {}); } catch { threw = true; }
  check('non-LIVE ref passes silently', !threw, 'threw');
  let threw2 = false;
  try { assertLiveOptIn('urhcvdcpxhxmmnavkcvd', ['node', 'x', '--force-live'], {}); } catch { threw2 = true; }
  check('--force-live argv passes for LIVE ref', !threw2, 'threw');
  let threw3 = false;
  try { assertLiveOptIn('urhcvdcpxhxmmnavkcvd', ['node', 'x'], { CONFIRM_LIVE: '1' }); } catch { threw3 = true; }
  check('CONFIRM_LIVE=1 passes for LIVE ref', !threw3, 'threw');
} catch (e) {
  check('harness completed', false, String(e && e.stack || e));
} finally {
  try { fs.rmSync(tmp, { recursive: true, force: true }); } catch { /* ignore */ }
}

console.log(failures === 0 ? 'test-live-guard: ALL PASS' : 'test-live-guard: ' + failures + ' FAILURE(S)');
process.exit(failures === 0 ? 0 : 1);
