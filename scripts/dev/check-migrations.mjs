// Static text checks for migration drafts v118-v121 and their rollbacks.
// Run: node scripts/dev/check-migrations.mjs   (exit 1 on any failure)
// TEXT CHECKS ONLY - these prove shape, not behaviour. The TEST rehearsal
// is the real test; nothing here is applied anywhere.
/* global process, console */
import fs from 'node:fs';
import path from 'node:path';
import { fileURLToPath } from 'node:url';
import { checkSqlBalance } from './sql-balance.mjs';

const root = path.resolve(path.dirname(fileURLToPath(import.meta.url)), '../..');
const INVENTORY = path.join(root, 'docs/1v1/_live-inventory.json');

const FILES = [
  'scripts/migration-v118-v-competitive-base-security-invoker.sql',
  'scripts/migration-v119-1v1-seed-blitz-bank.sql',
  'scripts/migration-v120-arena-1v1-bank-functions.sql',
  'scripts/migration-v121-arena-results-and-pool.sql',
  'scripts/rollback-v118-v-competitive-base-security-invoker.sql',
  'scripts/rollback-v119-1v1-seed-blitz-bank.sql',
  'scripts/rollback-v120-arena-1v1-bank-functions.sql',
  'scripts/rollback-v121-arena-results-and-pool.sql',
];

const inventory = JSON.parse(fs.readFileSync(INVENTORY, 'utf8'));
const invByName = new Map();
for (const f of inventory.functions || []) if (!invByName.has(f.name)) invByName.set(f.name, f);

function invRoles(name) {
  const e = invByName.get(name);
  if (!e) return null;
  return String(e.proacl || '')
    .split(',')
    .map((s) => s.trim())
    .filter((s) => s.includes('=X/'))
    .map((s) => s.split('=')[0].trim())
    .filter((r) => r && r !== e.owner)
    .sort();
}

function extractBlocks(text) {
  const out = [];
  const re = /CREATE OR REPLACE FUNCTION public\.(\w+)\(/g;
  let m;
  while ((m = re.exec(text)) !== null) {
    const start = m.index;
    let end = -1;
    let endLen = 0;
    for (const term of ['$$;', '$function$;', '\n$$', '\n$function$']) {
      const i = text.indexOf(term, start);
      if (i >= 0 && (end < 0 || i < end)) { end = i; endLen = term.length; }
    }
    if (end < 0) { out.push({ name: m[1], block: text.slice(start), after: '' }); continue; }
    out.push({ name: m[1], block: text.slice(start, end + endLen), after: text.slice(end + endLen) });
  }
  return out;
}

function grantLinesAfter(after) {
  const lines = [];
  for (const raw of after.split('\n').slice(0, 10)) {
    const line = raw.trim();
    if (line === '' || line === ';') { if (lines.length) break; continue; }
    if (/^(ALTER FUNCTION|REVOKE ALL ON FUNCTION|GRANT EXECUTE ON FUNCTION)/.test(line)) lines.push(line);
    else break;
  }
  return lines;
}

function rolesAfterWord(line, word) {
  const i = line.indexOf(word);
  if (i < 0) return [];
  const noComment = line.slice(i + word.length).split(' --')[0];
  return noComment.replace(/;\s*$/, '')
    .split(',').map((s) => s.trim().replace(/;$/, '')).filter(Boolean);
}

let failures = 0;
function check(ok, label, detail) {
  console.log((ok ? 'PASS ' : 'FAIL ') + label + (ok ? '' : ' :: ' + detail));
  if (!ok) failures += 1;
}

for (const rel of FILES) {
  const p = path.join(root, rel);
  const label = path.basename(rel);
  if (!fs.existsSync(p)) { check(false, label + ' exists', 'file missing'); continue; }
  const buf = fs.readFileSync(p);
  const text = buf.toString('utf8');

  check(!buf.includes(0), label + ' no-nul-bytes', 'NUL bytes present');

  const bom16 = (buf[0] === 0xff && buf[1] === 0xfe) || (buf[0] === 0xfe && buf[1] === 0xff);
  const garbled = ['\uFFFD', '\u00e2\u20ac', '\u00c3\u00a9', '\u00c3'].some((m) => text.includes(m));
  check(!bom16 && !garbled, label + ' clean-encoding', 'utf16 BOM or garbled marker present');

  const tagCounts = {};
  for (const t of text.match(/\$\$|\$[A-Za-z_][A-Za-z0-9_]*\$/g) || []) tagCounts[t] = (tagCounts[t] || 0) + 1;
  const badTags = Object.entries(tagCounts).filter(([, n]) => n % 2 !== 0);
  check(badTags.length === 0, label + ' dollar-tags-balanced', JSON.stringify(badTags));

  const bal = checkSqlBalance(text);
  check(bal.ok, label + ' balance', bal.ok ? '' : 'line ' + bal.line + ': ' + bal.message);

  const begins = (text.match(/^BEGIN;/gm) || []).length;
  const commits = (text.match(/^COMMIT;/gm) || []).length;
  check(begins >= 1 && begins === commits, label + ' begin-commit-balanced', 'BEGIN=' + begins + ' COMMIT=' + commits);

  const blocks = extractBlocks(text);
  const definerNoPath = blocks.filter((b) => b.block.includes('SECURITY DEFINER') && !b.block.includes('SET search_path')).map((b) => b.name);
  check(definerNoPath.length === 0, label + ' definer-search-path', definerNoPath.join(','));

  let grantFail = '';
  for (const b of blocks) {
    const glines = grantLinesAfter(b.after).filter((l) => l.includes('public.' + b.name + '('));
    const revoke = glines.find((l) => l.startsWith('REVOKE') && l.includes('FROM PUBLIC') && l.includes('anon'));
    if (!revoke) { grantFail = (grantFail ? grantFail + '; ' : '') + b.name + ' no REVOKE PUBLIC/anon'; continue; }
    const grantRoles = [...new Set(glines.filter((l) => l.startsWith('GRANT')).flatMap((l) => rolesAfterWord(l, ' TO ')))].sort();
    const expected = invRoles(b.name);
    if (expected !== null) {
      if (JSON.stringify(grantRoles) !== JSON.stringify(expected)) {
        grantFail = (grantFail ? grantFail + '; ' : '') + b.name + ' grants [' + grantRoles.join(',') + '] != inventory [' + expected.join(',') + ']';
      }
    } else if (grantRoles.some((r) => r === 'PUBLIC' || r === 'anon')) {
      grantFail = (grantFail ? grantFail + '; ' : '') + b.name + ' grants to PUBLIC/anon';
    }
  }
  check(!grantFail, label + ' grants-revoke-from-public-anon', grantFail || 'no functions');

  check(!/\bDROP\s+(TABLE|SCHEMA)\b/i.test(text) && !/(^|\n)\s*TRUNCATE\b/i.test(text), label + ' no-drop-table-schema-truncate', 'forbidden DDL found (GRANT ... TRUNCATE privilege is allowed)');
  const deleteStmts = text.split(';').filter((s) => /DELETE\s+FROM/i.test(s));
  const badDeletes = deleteStmts.filter((s) => !/\bWHERE\b/i.test(s));
  check(badDeletes.length === 0, label + ' delete-requires-where', badDeletes.length + ' DELETE without WHERE');

  if (label.startsWith('migration-v120')) {
    check(text.includes('match(es) in progress') && text.includes('arena_courses'), label + ' precondition-and-rerun-guards', 'guard text missing');
    const board = blocks.find((b) => b.name === '_arena_board');
    check(!!board && !board.block.includes('public.questions'), label + ' board-never-references-public-questions', 'board missing or references public.questions');
    const serve = blocks.find((b) => b.name === '_cm_serve_questions');
    let serveOk = false;
    let serveDetail = 'serve block missing';
    if (serve) {
      const ifIdx = serve.block.indexOf('p_course IS NOT NULL');
      const elseIdx = ifIdx >= 0 ? serve.block.indexOf('ELSE', ifIdx) : -1;
      serveOk = ifIdx >= 0 && elseIdx > ifIdx && !serve.block.slice(0, elseIdx).includes('public.questions') && serve.block.slice(0, elseIdx).includes('public.blitz_duel_questions');
      serveDetail = 'public.questions must appear only in the NULL-course legacy branch';
    }
    check(serveOk, label + ' serve-partitioned-no-questions-on-course-path', serveDetail);
    check(!/v_course\s*:=\s*p_course;/.test(text) && (text.match(/_arena_course_label\(p_course\)/g) || []).length >= 3, label + ' canonical-course-storage', 'v120 must canonicalise via _arena_course_label(p_course) at core/enqueue/invite, never store raw p_course');
  }
}

// S1 fixture file bespoke checks (docs/1v1/_test-fixture-seed.sql).
{
  const fixturePath = path.join(root, 'docs/1v1/_test-fixture-seed.sql');
  const flabel = '_test-fixture-seed.sql';
  if (!fs.existsSync(fixturePath)) {
    check(false, flabel + ' exists', 'fixture file missing (run gen-1v1-seed --test-fixture)');
  } else {
    const ftext = fs.readFileSync(fixturePath, 'utf8');
    const firstLine = ftext.split('\n')[0].trim();
    check(firstLine === '-- TEST ONLY. Never apply to LIVE.', flabel + ' test-only-header', 'first line: ' + firstLine.slice(0, 60));
    check(!/(^|\n)\s*(DROP|TRUNCATE|DELETE)\b/i.test(ftext), flabel + ' no-drop-truncate-delete-statements', 'statement-level DROP/TRUNCATE/DELETE found');
    let ref = null;
    try {
      const envText = fs.readFileSync(path.join(root, '.env'), 'utf8');
      const urlLine = envText.split('\n').find((l) => l.startsWith('VITE_SUPABASE_URL='));
      ref = urlLine ? (urlLine.split('=')[1].trim().match(/https?:\/\/([^.]+)\./) || [])[1] : null;
    } catch { ref = null; }
    check(!ref || !ftext.includes(ref), flabel + ' no-live-ref', ref ? 'fixture text contains configured project ref' : 'no VITE ref configured to compare');
  }
}

console.log(failures === 0 ? 'check-migrations: ALL PASS' : 'check-migrations: ' + failures + ' FAILURE(S)');
process.exit(failures === 0 ? 0 : 1);
