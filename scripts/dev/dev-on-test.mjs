#!/usr/bin/env node
// Start the Vite dev server against TEST only.
//
//   node scripts/dev/dev-on-test.mjs            localhost only
//   node scripts/dev/dev-on-test.mjs --lan      also reachable from your phone
//                                               on the same Wi-Fi (0.0.0.0)
//   node scripts/dev/dev-on-test.mjs --verify   start, prove the served env,
//                                               stop, confirm the port is free
//
// READS (never writes) SUPABASE_TEST_URL and SUPABASE_TEST_PUBLISHABLE_KEY from
// .env. Refuses when either is missing, when the TEST ref equals the LIVE ref
// (the ref of VITE_SUPABASE_URL/SUPABASE_URL), or when no LIVE ref is known to
// compare against - it never assumes "not LIVE" when it cannot prove it.
//
// The Vite child gets the TEST values through its OWN environment only
// (process env beats .env files in Vite: variables already present when Vite
// runs are not overwritten by .env). No secret key is passed to it, and this
// script writes no file at all.
//
// /api stays RELATIVE (src/utils/apexFetch.js prepends "/api" to a same-origin
// path), so in this harness it hits Vite's local proxy, never production.
import fs from 'node:fs';
import net from 'node:net';
import os from 'node:os';
import path from 'node:path';
import { spawn } from 'node:child_process';
import { fileURLToPath } from 'node:url';

const root = path.resolve(path.dirname(fileURLToPath(import.meta.url)), '../..');
const args = new Set(process.argv.slice(2));
const LAN = args.has('--lan');
const VERIFY = args.has('--verify');

function loadEnvFile(file) {
  const out = {};
  if (!fs.existsSync(file)) return out;
  for (const line of fs.readFileSync(file, 'utf8').split(/\r?\n/)) {
    const m = line.match(/^\s*([A-Za-z_][A-Za-z0-9_]*)\s*=\s*(.*)\s*$/);
    if (m) out[m[1]] = m[2].replace(/^["']|["']$/g, '');
  }
  return out;
}
const refOf = (url) => (String(url || '').match(/https?:\/\/([^.]+)\./) || [])[1] || '';
const maskRef = (ref) => (ref ? ref.slice(0, 4) + '...' + ref.slice(-2) : '(none)');
const countIn = (haystack, needle) => (needle ? haystack.split(needle).length - 1 : 0);
const fail = (message) => { console.error(message); process.exit(1); };

const env = loadEnvFile(path.join(root, '.env'));
const testUrl = env.SUPABASE_TEST_URL;
const testKey = env.SUPABASE_TEST_PUBLISHABLE_KEY;
if (!testUrl || !testKey) {
  fail('Refusing: SUPABASE_TEST_URL and SUPABASE_TEST_PUBLISHABLE_KEY must both be set in .env (names only - values are never printed).');
}
const testRef = refOf(testUrl);
const liveRef = refOf(env.VITE_SUPABASE_URL || env.SUPABASE_URL);
if (!testRef) fail('Refusing: SUPABASE_TEST_URL does not look like a Supabase project URL.');
if (!liveRef) fail('Refusing: no LIVE ref to compare against (VITE_SUPABASE_URL/SUPABASE_URL unset) - cannot prove this is not LIVE.');
if (testRef === liveRef) fail('Refusing: SUPABASE_TEST_URL points at the LIVE project.');

// Any other VITE_ variable whose value carries the LIVE ref would leak it back
// into the child. Listed by NAME only; the four below are overridden on purpose.
const OVERRIDDEN = new Set(['VITE_SUPABASE_URL', 'VITE_SUPABASE_PUBLISHABLE_KEY', 'VITE_SUPABASE_ANON_KEY', 'VITE_ARENA_COURSE_RPC']);
const liveCarryingViteVars = Object.entries(env)
  .filter(([k, v]) => k.startsWith('VITE_') && !OVERRIDDEN.has(k) && String(v).includes(liveRef))
  .map(([k]) => k);
if (liveCarryingViteVars.length) {
  fail('Refusing: these VITE_ variables still carry the LIVE ref: ' + liveCarryingViteVars.join(', ') + '. Override them or remove them first.');
}

function freePort() {
  return new Promise((resolve, reject) => {
    const srv = net.createServer();
    srv.once('error', reject);
    srv.listen(0, '127.0.0.1', () => {
      const { port } = srv.address();
      srv.close(() => resolve(port));
    });
  });
}
function portOpen(port, host = '127.0.0.1') {
  return new Promise((resolve) => {
    const sock = net.connect({ port, host });
    sock.once('connect', () => { sock.destroy(); resolve(true); });
    sock.once('error', () => resolve(false));
  });
}
const sleep = (ms) => new Promise((r) => setTimeout(r, ms));
async function waitHttp(url, timeoutMs = 30000) {
  const start = Date.now();
  while (Date.now() - start < timeoutMs) {
    try { const res = await fetch(url); if (res.ok) return res; } catch { /* not up yet */ }
    await sleep(250);
  }
  return null;
}

const port = await freePort();
if (port === 5173) fail('Refusing: picked port 5173, which the harness must avoid.');

const childEnv = {
  ...process.env,
  VITE_SUPABASE_URL: testUrl,
  VITE_SUPABASE_PUBLISHABLE_KEY: testKey,
  VITE_SUPABASE_ANON_KEY: testKey,
  VITE_ARENA_COURSE_RPC: '1',
};
const viteBin = path.join(root, 'node_modules', 'vite', 'bin', 'vite.js');
if (!fs.existsSync(viteBin)) fail('Refusing: vite is not installed (node_modules/vite/bin/vite.js missing).');

console.log('==============================================================');
console.log(' RUNNING AGAINST TEST (ref ' + maskRef(testRef) + ')');
console.log(' nothing here contacts LIVE');
console.log('==============================================================');

const child = spawn(process.execPath, [viteBin, '--port', String(port), '--strictPort', '--host', LAN ? '0.0.0.0' : 'localhost'], {
  cwd: root,
  env: childEnv,
  stdio: VERIFY ? 'pipe' : 'inherit',
});
let childLog = '';
if (VERIFY) {
  child.stdout.on('data', (b) => { childLog += b.toString(); });
  child.stderr.on('data', (b) => { childLog += b.toString(); });
}
const exited = new Promise((resolve) => child.once('exit', resolve));

const stop = async () => {
  if (child.exitCode === null) child.kill();
  await Promise.race([exited, sleep(10000)]);
};

const probeHost = LAN ? '127.0.0.1' : 'localhost';
const base = 'http://' + probeHost + ':' + port;
const up = await waitHttp(base + '/');
if (!up) {
  await stop();
  console.error((childLog || '').slice(-2000));
  fail('FAIL: the Vite dev server did not answer on ' + base);
}
console.log('Local:  ' + base + '/');
if (LAN) {
  // Link-local (169.254.x.x) addresses are not reachable from a phone, so they
  // are skipped; every remaining private IPv4 is printed (usually one).
  const ipv4s = Object.values(os.networkInterfaces()).flat()
    .filter((i) => i && i.family === 'IPv4' && !i.internal && !i.address.startsWith('169.254.'))
    .map((i) => i.address);
  if (ipv4s.length === 0) console.log('LAN:    (no private IPv4 found - is Wi-Fi connected?)');
  for (const ip of ipv4s) console.log('LAN:    http://' + ip + ':' + port + '/');
  console.log('');
  console.log('Anyone on your Wi-Fi can open this page. It contains only the TEST publishable key. Allow the Windows Firewall prompt for PRIVATE networks only. Stop with Ctrl+C.');
  console.log('');
}

let failures = 0;
if (VERIFY) {
  const check = (name, ok, detail) => {
    console.log((ok ? 'PASS ' : 'FAIL ') + name + (ok ? '' : ' :: ' + String(detail || '')));
    if (!ok) failures++;
  };
  // The module that reads VITE_SUPABASE_* at all (src/utils/supabase.js).
  const res = await fetch(base + '/src/utils/supabase.js');
  const served = await res.text();
  // Its own hardcoded FALLBACK constant carries the LIVE URL in every build.
  // It is stripped before counting so the count is about ENV, not the constant.
  const srcText = fs.readFileSync(path.join(root, 'src', 'utils', 'supabase.js'), 'utf8');
  const fallback = (srcText.match(/FALLBACK_SUPABASE_URL\s*=\s*'([^']+)'/) || [])[1] || '';
  const fromEnv = fallback ? served.split(fallback).join('') : served;
  check('module served by the TEST harness', res.ok && served.length > 0, 'status ' + res.status);
  check('TEST ref present in the served module (>=1)', countIn(served, testRef) >= 1, 'test ref ' + maskRef(testRef));
  check('LIVE ref absent from the served env (0)', countIn(fromEnv, liveRef) === 0, 'live ref ' + maskRef(liveRef) + ' x' + countIn(fromEnv, liveRef));
  check('every raw LIVE ref in the module is the fallback constant', countIn(served, liveRef) === countIn(served, fallback), 'raw ' + countIn(served, liveRef) + ', fallback literal ' + countIn(served, fallback));
  await stop();
  const stillOpen = await portOpen(port, probeHost);
  check('server stopped and port free', !stillOpen, 'port ' + port + ' still open');
  console.log('NOTE: process env beats .env in Vite - .env holds the LIVE VITE_SUPABASE_URL while the child env set the TEST one, and the served module inlined the TEST ref.');
  console.log('NOTE: /api is relative (apexFetch prepends "/api"), so no production API base is configured.');
  // No process.exit here: exiting while the child handle closes trips a libuv
  // assertion on Windows. Set the code and let the event loop drain.
  process.exitCode = failures === 0 ? 0 : 1;
} else {
  const onSignal = async () => { await stop(); process.exitCode = 0; };
  process.on('SIGINT', onSignal);
  process.on('SIGTERM', onSignal);
  await exited;
}
