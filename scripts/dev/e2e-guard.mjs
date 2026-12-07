// Shared e2e target guard: suites may ONLY target the TEST Supabase project.
// Import { assertTestTarget } from './dev/e2e-guard.mjs' and call it before
// any request. CLI: node scripts/dev/e2e-guard.mjs [--dry-run]
// Prints env var NAMES and masked refs only - never values. No network.
/* global process, console */
import fs from 'node:fs';
import path from 'node:path';
import { fileURLToPath } from 'node:url';

export const LIVE_REF = 'urhcvdcpxhxmmnavkcvd';
const REQUIRED = ['SUPABASE_TEST_URL', 'SUPABASE_TEST_PUBLISHABLE_KEY', 'SUPABASE_TEST_SECRET_KEY'];

function readEnvFile(dir) {
  const out = {};
  try {
    const text = fs.readFileSync(path.join(dir, '.env'), 'utf8');
    for (const line of text.split(/\r?\n/)) {
      const m = line.match(/^\s*([A-Za-z_][A-Za-z0-9_]*)\s*=\s*(.*)\s*$/);
      if (m && m[2]) out[m[1]] = m[2];
    }
  } catch { /* no .env file: process env only */ }
  return out;
}

export function effectiveEnv() {
  // Process env wins; ./.env in the cwd fills gaps (same pattern as loadEnv).
  return { ...readEnvFile(process.cwd()), ...process.env };
}

export function refOf(url) {
  if (!url || typeof url !== 'string') return null;
  const m = url.match(/https?:\/\/([^./]+)\./);
  return m ? m[1] : null;
}

export function maskRef(ref) {
  if (!ref) return '(none)';
  return ref.slice(0, 4) + '...' + ref.slice(-2);
}

export function targetStatus(env = effectiveEnv()) {
  const reasons = [];
  if ('E2E_ALLOW_LIVE' in env) reasons.push('E2E_ALLOW_LIVE is set (any value refuses)');
  const missing = REQUIRED.filter((k) => !env[k]);
  if (missing.length) reasons.push('missing env: ' + missing.join(', '));
  const urlRef = refOf(env.SUPABASE_TEST_URL);
  const viteRef = refOf(env.VITE_SUPABASE_URL);
  if (env.SUPABASE_TEST_URL && !urlRef) reasons.push('SUPABASE_TEST_URL is unparseable');
  if (urlRef === LIVE_REF) reasons.push('SUPABASE_TEST_URL ref is the LIVE ref');
  if (urlRef && viteRef && urlRef === viteRef) reasons.push('SUPABASE_TEST_URL ref equals VITE_SUPABASE_URL ref');
  return { ok: reasons.length === 0, reasons, ref: urlRef, viteRef };
}

export function assertTestTarget() {
  const s = targetStatus();
  if (!s.ok) {
    console.error('E2E REFUSED (no network made): ' + s.reasons.join('; '));
    process.exit(2);
  }
  return s;
}

function suiteList() {
  try {
    const here = path.dirname(fileURLToPath(import.meta.url));
    const pkg = JSON.parse(fs.readFileSync(path.join(here, '../../package.json'), 'utf8'));
    return Object.keys(pkg.scripts || {}).filter((k) => k.startsWith('e2e')).sort();
  } catch {
    return [];
  }
}

const invokedDirectly = process.argv[1] && import.meta.url === new URL('file:///' + process.argv[1].replaceAll('\\', '/')).href;
if (invokedDirectly) {
  const s = targetStatus();
  console.log('target ref=' + maskRef(s.ref) + ' vite-ref=' + maskRef(s.viteRef) + ' ok=' + s.ok);
  if (process.argv.includes('--dry-run')) {
    console.log('suites: ' + suiteList().join(', '));
    console.log('dry-run: no network call made');
  }
  if (!s.ok) {
    console.error('E2E REFUSED (no network made): ' + s.reasons.join('; '));
    process.exit(2);
  }
}
