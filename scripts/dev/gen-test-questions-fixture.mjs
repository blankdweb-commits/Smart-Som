/* global process, console */
import fs from 'node:fs';
import path from 'node:path';
import { fileURLToPath } from 'node:url';

const root = path.resolve(path.dirname(fileURLToPath(import.meta.url)), '../..');
const LIVE_REF = 'urhcvdcpxhxmmnavkcvd';
const OUT_SQL = path.join(root, 'docs/1v1/_test-questions-fixture.sql');
const OUT_STMTS = path.join(root, 'docs/1v1/_test-questions-fixture-stmts.json');
const OUT_REMOVE = path.join(root, 'docs/1v1/_test-questions-fixture-remove.json');
const HEADER = '-- TEST ONLY. Never apply to LIVE.';
const TAG = 'ai1_test_questions_fixture';
const ID_PREFIX = 'tfixq-ai1-';
const DIFFS = ['easy', 'moderate', 'hard', 'expert'];
const PER_DIFF = 60;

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
function maskRef(r) { return r ? r.slice(0, 4) + '...' + r.slice(-2) : '(none)'; }
function sqlQuote(s) { return "'" + String(s).replace(/'/g, "''") + "'"; }

function buildRows() {
  const rows = [];
  for (const diff of DIFFS) {
    for (let i = 1; i <= PER_DIFF; i++) {
      const n = String(i).padStart(3, '0');
      const id = `${ID_PREFIX}${diff}-${n}`;
      const q = `AI1 FIXTURE ${diff.toUpperCase()} ${n}: synthetic test question for old-board baseline only.`;
      const options = [
        `Option A (${diff} ${n})`,
        `Option B (${diff} ${n})`,
        `Option C (${diff} ${n})`,
        `Option D (${diff} ${n})`,
      ];
      const correct = options[(i - 1) % 4];
      rows.push({ id, diff, q, options, correct });
    }
  }
  return rows;
}

function rowToInsert(r) {
  const optionsJson = JSON.stringify(r.options);
  return `INSERT INTO public.questions (id, course_id, subject_id, topic_id, subtopic_id, concept_id, difficulty, question_type, exam_framework, question_text, options, correct_answer, explanation, hint, source, metadata, is_active, created_at) VALUES (${sqlQuote(r.id)}, ${sqlQuote('tfixq-course')}, NULL, NULL, NULL, NULL, ${sqlQuote(r.diff)}, ${sqlQuote('mcq')}, ${sqlQuote('NMCN')}, ${sqlQuote(r.q)}, ${sqlQuote(optionsJson)}::jsonb, ${sqlQuote(r.correct)}, ${sqlQuote('AI1 synthetic explanation')}, ${sqlQuote('AI1 synthetic hint')}, ${sqlQuote(TAG)}, '{"fixture":"ai1","synthetic":true}'::jsonb, true, '2026-01-01T00:00:00Z'::timestamptz) ON CONFLICT (id) DO NOTHING;`;
}

function staticChecks(sql, stmts, removeStmts) {
  const errs = [];
  if (!sql.startsWith(HEADER)) errs.push('sql missing TEST ONLY header');
  if (/\bDROP\b|\bTRUNCATE\b/i.test(sql)) errs.push('sql contains DROP/TRUNCATE');
  const removeText = removeStmts.join('\n');
  if (/\bDROP\b|\bTRUNCATE\b/i.test(removeText)) errs.push('remove contains DROP/TRUNCATE');
  const banned = ['sbp_', 'sb_secret', 'eyJ', LIVE_REF];
  for (const b of banned) {
    if (sql.includes(b)) errs.push('sql contains banned token/ref: ' + b.slice(0, 4));
    if (removeText.includes(b)) errs.push('remove contains banned token/ref: ' + b.slice(0, 4));
  }
  for (const s of stmts) {
    if (!s.includes(TAG) && !s.includes(ID_PREFIX)) errs.push('statement missing fixture tag/prefix');
    if (!/^INSERT INTO public\.questions /.test(s)) errs.push('unexpected statement shape');
  }
  for (const s of removeStmts) {
    if (!s.includes("source = '" + TAG + "'")) errs.push('remove missing source tag predicate');
    if (s !== "DELETE FROM public.questions WHERE source = '" + TAG + "';") errs.push('remove has unexpected shape');
  }
  return errs;
}

function main() {
  const args = process.argv.slice(2);
  const write = args.includes('--write');
  const env = loadEnv();
  const testUrl = env.SUPABASE_TEST_URL || '';
  const ref = ((testUrl.match(/https?:\/\/([^.]+)\./) || [])[1] || '');
  const viteRef = ((env.VITE_SUPABASE_URL || '').match(/https?:\/\/([^.]+)\./) || [])[1] || '';
  if (!ref) { console.error('REFUSED: SUPABASE_TEST_URL missing (cannot confirm TEST target)'); process.exit(2); }
  if (ref === LIVE_REF || (viteRef && ref === viteRef)) { console.error('REFUSED: target resolves to LIVE ref ' + maskRef(ref)); process.exit(2); }
  console.log('target ref (masked)=' + maskRef(ref) + ' (TEST-only generator)');

  const rows = buildRows();
  const stmts = rows.map(rowToInsert);
  const removeStmts = ["DELETE FROM public.questions WHERE source = '" + TAG + "';"];
  const counts = {};
  for (const d of DIFFS) counts[d] = rows.filter(r => r.diff === d).length;
  const sql = [HEADER, `-- Generated: ${new Date().toISOString()}`, `-- source tag: ${TAG} (rows ${rows.length}, ${PER_DIFF}/difficulty)`, '-- Board needs >= 4 rows total at 8/12/12/8 mix (easy/moderate/hard/expert); this provides 60/60/60/60.', '-- Id prefix: ' + ID_PREFIX, '', ...stmts, ''].join('\n');

  const errs = staticChecks(sql, stmts, removeStmts);
  if (errs.length) { console.error('STATIC CHECK FAILED:\n- ' + errs.join('\n- ')); process.exit(1); }
  console.log('static checks: PASS');
  console.log('rows=' + rows.length + ' counts=' + JSON.stringify(counts));
  console.log('id prefix=' + ID_PREFIX + ' source tag=' + TAG);

  if (!write) { console.log('dry-run (pass --write to emit files)'); return; }
  fs.writeFileSync(OUT_STMTS, JSON.stringify(stmts, null, 2) + '\n', 'utf8');
  fs.writeFileSync(OUT_SQL, sql, 'utf8');
  fs.writeFileSync(OUT_REMOVE, JSON.stringify(removeStmts, null, 2) + '\n', 'utf8');
  console.log('wrote ' + path.relative(root, OUT_STMTS));
  console.log('wrote ' + path.relative(root, OUT_SQL));
  console.log('wrote ' + path.relative(root, OUT_REMOVE));
}
main();
