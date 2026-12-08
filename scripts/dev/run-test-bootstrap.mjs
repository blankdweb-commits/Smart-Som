// TEST bootstrap runner (AC3 T2 / AC4 reuse). Applies a statement ARRAY
// (JSON) to the TEST project only, in chunks of at most 100 statements,
// one transaction per request. On chunk failure it isolates statements
// one by one and defers failures; up to 3 passes over the deferred queue.
// Writes docs/1v1/_test-bootstrap-progress.json after every chunk and
// docs/1v1/_test-bootstrap-failures.json at the end. Re-checks the target
// ref before every request; ~300ms between requests; backs off on 429.
// Usage: node scripts/dev/run-test-bootstrap.mjs \
//          [--stmts docs/1v1/_test-bootstrap-stmts.json] [--dry-run] [--fresh]
/* global process, console */
import fs from 'node:fs';
import path from 'node:path';
import crypto from 'node:crypto';
import { fileURLToPath } from 'node:url';

const root = path.resolve(path.dirname(fileURLToPath(import.meta.url)), '../..');
const LIVE_REF = 'urhcvdcpxhxmmnavkcvd';
const PROGRESS = path.join(root, 'docs/1v1/_test-bootstrap-progress.json');
const FAILURES = path.join(root, 'docs/1v1/_test-bootstrap-failures.json');
const CHUNK = 100;
const MAX_PASSES = 3;

const sleep = (ms) => new Promise((r) => setTimeout(r, ms));
const sha = (s) => crypto.createHash('sha256').update(s).digest('hex');
const mask = (r) => (r ? r.slice(0, 4) + '...' + r.slice(-2) : '(none)');

export function splitStatements(sql) {
  const out = [];
  let cur = '';
  let i = 0;
  const n = sql.length;
  while (i < n) {
    const ch = sql[i];
    if (ch === '-' && sql[i + 1] === '-') {
      const j = sql.indexOf('\n', i);
      const end = j < 0 ? n : j;
      cur += sql.slice(i, end);
      i = end;
      continue;
    }
    if (ch === '/' && sql[i + 1] === '*') {
      let depth = 1;
      let j = i + 2;
      while (j < n && depth > 0) {
        if (sql[j] === '/' && sql[j + 1] === '*') { depth++; j += 2; }
        else if (sql[j] === '*' && sql[j + 1] === '/') { depth--; j += 2; }
        else j++;
      }
      cur += sql.slice(i, j);
      i = j;
      continue;
    }
    if (ch === '$') {
      const m = sql.slice(i).match(/^\$[A-Za-z_][A-Za-z0-9_]*\$|^\$\$/);
      if (m) {
        const tag = m[0];
        const end = sql.indexOf(tag, i + tag.length);
        const stop = end < 0 ? n : end + tag.length;
        cur += sql.slice(i, stop);
        i = stop;
        continue;
      }
    }
    if (ch === "'") {
      let j = i + 1;
      while (j < n) {
        if (sql[j] === "'" && sql[j + 1] === "'") { j += 2; continue; }
        if (sql[j] === "'") { j++; break; }
        j++;
      }
      cur += sql.slice(i, j);
      i = j;
      continue;
    }
    if (ch === '"') {
      let j = i + 1;
      while (j < n) {
        if (sql[j] === '"' && sql[j + 1] === '"') { j += 2; continue; }
        if (sql[j] === '"') { j++; break; }
        j++;
      }
      cur += sql.slice(i, j);
      i = j;
      continue;
    }
    if (ch === ';') {
      cur += ch;
      const stmt = cur.trim();
      if (stmt && stmt !== ';') out.push(stmt);
      cur = '';
      i++;
      continue;
    }
    cur += ch;
    i++;
  }
  const tail = cur.trim();
  if (tail) out.push(tail);
  return out;
}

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

const args = process.argv.slice(2);
const dryRun = args.includes('--dry-run');
// Bootstrap-only (AE1): SET LOCAL check_function_bodies=off per request.
// Migration rehearsals must never pass this flag.
const bodiesOff = args.includes('--bodies-off');
const fresh = args.includes('--fresh');
const stmtsArg = (() => {
  const i = args.indexOf('--stmts');
  return i >= 0 && args[i + 1] ? args[i + 1] : 'docs/1v1/_test-bootstrap-stmts.json';
})();

const env = loadEnv();
const TEST_URL = env.SUPABASE_TEST_URL || '';
const ref = ((TEST_URL.match(/https?:\/\/([^.]+)\./) || [])[1]) || '';
const viteRef = ((env.VITE_SUPABASE_URL || '').match(/https?:\/\/([^.]+)\./) || [])[1] || '';
const token = env.SUPABASE_TEST_ACCESS_TOKEN || '';

function guardRef() {
  if (!ref || ref === LIVE_REF || (viteRef && ref === viteRef)) {
    console.error('REFUSED: target ref ' + mask(ref) + ' is LIVE or equals the VITE ref (no request made for this chunk)');
    process.exit(2);
  }
}
guardRef();
if (!token) { console.error('Missing TEST management token (SUPABASE_TEST_ACCESS_TOKEN)'); process.exit(1); }

const stmtsPath = path.resolve(root, stmtsArg);
let statements;
if (stmtsPath.endsWith('.json')) {
  const parsed = JSON.parse(fs.readFileSync(stmtsPath, 'utf8'));
  if (!Array.isArray(parsed) || parsed.some((s) => typeof s !== 'string')) {
    console.error('REFUSED: stmts file is not a JSON array of strings');
    process.exit(2);
  }
  statements = parsed;
} else {
  statements = splitStatements(fs.readFileSync(stmtsPath, 'utf8'));
}
const stmtsSha = sha(JSON.stringify(statements));
const total = statements.length;
const chunksTotal = Math.ceil(total / CHUNK);
console.log('target ref=' + mask(ref) + ' statements=' + total + ' chunks<=' + CHUNK + '=' + chunksTotal + (dryRun ? ' (dry-run)' : ''));

if (dryRun) {
  console.log('dry-run: no requests made');
  process.exit(0);
}

let applied = new Set();
if (!fresh && fs.existsSync(PROGRESS)) {
  try {
    const prev = JSON.parse(fs.readFileSync(PROGRESS, 'utf8'));
    if (Array.isArray(prev.appliedHashes)) {
      const hashes = new Set(prev.appliedHashes);
      statements.forEach((s, i) => { if (hashes.has(sha(s))) applied.add(i); });
      console.log('resuming by statement hash: applied=' + applied.size + '/' + total);
    } else if (prev.stmtsSha === stmtsSha && Array.isArray(prev.appliedIndices)) {
      applied = new Set(prev.appliedIndices);
      console.log('resuming from progress: applied=' + applied.size + '/' + total);
    } else {
      console.error('REFUSED: existing progress file does not match this statements file (use --fresh to restart)');
      process.exit(2);
    }
  } catch { /* fresh start */ }
}

const failures = new Map(); // index -> {index, excerpt, error}
function writeProgress(pass, chunkIdx) {
  const progress = {
    targetRefMasked: mask(ref),
    stmtsSha,
    stmtsPath: stmtsArg,
    total,
    applied: applied.size,
    appliedIndices: [...applied].sort((a, b) => a - b),
    appliedHashes: [...applied].sort((a, b) => a - b).map((i) => sha(statements[i])),
    deferred: failures.size,
    pass,
    chunk: chunkIdx,
    updatedAt: new Date().toISOString(),
  };
  fs.writeFileSync(PROGRESS, JSON.stringify(progress, null, 2) + '\n', 'utf8');
}

async function request(sqlText) {
  guardRef();
  for (let attempt = 1; attempt <= 3; attempt++) {
    const res = await fetch('https://api.supabase.com/v1/projects/' + ref + '/database/query', {
      method: 'POST',
      headers: { Authorization: 'Bearer ' + token, 'Content-Type': 'application/json' },
      body: JSON.stringify({ query: sqlText }),
      signal: AbortSignal.timeout(120000),
    });
    if (res.status === 429 && attempt < 3) {
      await sleep(600 * attempt);
      continue;
    }
    const text = await res.text();
    let body = text;
    try { body = JSON.parse(text); } catch { /* keep text */ }
    if (!res.ok) {
      const msg = (body && (body.message || body.error)) || ('HTTP ' + res.status);
      const err = new Error(String(msg).slice(0, 300));
      err.status = res.status;
      throw err;
    }
    return body;
  }
  const err = new Error('HTTP 429 after 3 tries');
  err.status = 429;
  throw err;
}

async function applyChunk(idxs, pass, chunkNo) {
  const sqlText = 'BEGIN;\n' + (bodiesOff ? 'SET LOCAL check_function_bodies = off;\n' : '') + idxs.map((i) => statements[i]).join('\n') + '\nCOMMIT;';
  guardRef();
  try {
    await request(sqlText);
    for (const i of idxs) { applied.add(i); failures.delete(i); }
    console.log('chunk ' + chunkNo + '/' + chunksTotal + ' pass' + pass + ' applied=' + idxs.length + ' (total applied ' + applied.size + '/' + total + ')');
    return;
  } catch { /* fall through to isolation */ }
  await sleep(300);
  let okCount = 0;
  for (const i of idxs) {
    guardRef();
    try {
      await request('BEGIN;\n' + (bodiesOff ? 'SET LOCAL check_function_bodies = off;\n' : '') + statements[i] + '\nCOMMIT;');
      applied.add(i);
      failures.delete(i);
      okCount++;
    } catch (e) {
      failures.set(i, { index: i, excerpt: statements[i].replace(/\s+/g, ' ').slice(0, 120), error: String(e.message || e).slice(0, 300) });
    }
    await sleep(300);
  }
  console.log('chunk ' + chunkNo + '/' + chunksTotal + ' pass' + pass + ' isolated: ok=' + okCount + ' deferred=' + (idxs.length - okCount) + ' (total applied ' + applied.size + '/' + total + ')');
}

for (let pass = 1; pass <= MAX_PASSES; pass++) {
  const pending = statements.map((_, i) => i).filter((i) => !applied.has(i));
  if (!pending.length) break;
  // Fresh chunk numbering per pass over the pending queue.
  const chunks = [];
  for (let s = 0; s < pending.length; s += CHUNK) chunks.push(pending.slice(s, s + CHUNK));
  for (let c = 0; c < chunks.length; c++) {
    await applyChunk(chunks[c], pass, c + 1);
    writeProgress(pass, c + 1);
    await sleep(300);
  }
  const stillFailing = [...failures.keys()].filter((i) => !applied.has(i));
  console.log('pass ' + pass + ' done: applied=' + applied.size + '/' + total + ' stillFailing=' + stillFailing.length);
  if (!stillFailing.length) break;
}

const stillFailing = [...failures.values()].filter((f) => !applied.has(f.index)).sort((a, b) => a.index - b.index);
fs.writeFileSync(FAILURES, JSON.stringify(stillFailing, null, 2) + '\n', 'utf8');
writeProgress(MAX_PASSES, chunksTotal);
console.log('done: applied=' + applied.size + '/' + total + ' stillFailing=' + stillFailing.length + ' failuresFile=docs/1v1/_test-bootstrap-failures.json');
process.exit(stillFailing.length ? 1 : 0);
