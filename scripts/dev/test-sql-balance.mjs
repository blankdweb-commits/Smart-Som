// Balance-check controls for scripts/dev/sql-balance.mjs (no network).
//   node scripts/dev/test-sql-balance.mjs                                  (repo root)
/* global process, console */
import fs from 'node:fs';
import path from 'node:path';
import { execFileSync } from 'node:child_process';
import { fileURLToPath } from 'node:url';
import { checkSqlBalance } from './sql-balance.mjs';

const root = path.resolve(path.dirname(fileURLToPath(import.meta.url)), '../..');
let failures = 0;
function check(ok, label, detail) {
  console.log((ok ? 'PASS ' : 'FAIL ') + label + (ok ? '' : ' :: ' + detail));
  if (!ok) failures += 1;
}
const read = (rel) => fs.readFileSync(path.join(root, rel), 'utf8');

// Positive control 1: pre-fix v120 from git HEAD (read via git show, no checkout) MUST fail.
let preFix = '';
try {
  preFix = execFileSync('git', ['show', 'HEAD:scripts/migration-v120-arena-1v1-bank-functions.sql'], { cwd: root, encoding: 'utf8', maxBuffer: 16 * 1024 * 1024 });
} catch (e) {
  check(false, 'git show HEAD v120 readable', String(e).slice(0, 160));
}
if (preFix) {
  const r = checkSqlBalance(preFix);
  check(!r.ok, 'pre-fix v120 from git FAILS balance', 'expected failure, got ok');
  if (!r.ok) console.log('  first imbalance at line ' + r.line + ': ' + r.message);
}

// Positive control 2: snippet with one dropped parenthesis MUST fail.
const dropped = "select greatest(0, (extract(epoch from (v_m.ends_at - now())) * 1000)::bigint;\n";
const rd = checkSqlBalance(dropped);
check(!rd.ok, 'dropped-paren snippet FAILS balance', 'expected failure, got ok');
if (!rd.ok) console.log('  first imbalance at line ' + rd.line + ': ' + rd.message);

// Sanity negatives on hand snippets.
check(checkSqlBalance("select (1 + 2), 'it''s (fine)', E'a\\'b (x)', \"weird(col\"; -- comment (\n/* block ( */ select $$body (x)$$;\n").ok, 'hand snippet with strings/comments/dollar body passes', '');
check(!checkSqlBalance("select 'unterminated;\n").ok, 'unterminated string fails', '');
check(!checkSqlBalance('select $$unterminated;\n').ok, 'unterminated dollar body fails', '');
check(!checkSqlBalance('select (1];\n').ok, 'mismatched bracket fails', '');

// Negative controls: fixed v120, v121 and every rollback MUST pass.
for (const rel of [
  'scripts/migration-v120-arena-1v1-bank-functions.sql',
  'scripts/migration-v121-arena-results-and-pool.sql',
  'scripts/rollback-v118-v-competitive-base-security-invoker.sql',
  'scripts/rollback-v119-1v1-seed-blitz-bank.sql',
  'scripts/rollback-v120-arena-1v1-bank-functions.sql',
  'scripts/rollback-v121-arena-results-and-pool.sql',
]) {
  const r = checkSqlBalance(read(rel));
  check(r.ok, rel + ' passes balance', r.ok ? '' : 'line ' + r.line + ': ' + r.message);
}

console.log(failures === 0 ? 'test-sql-balance: ALL PASS' : 'test-sql-balance: ' + failures + ' FAILURE(S)');
process.exit(failures === 0 ? 0 : 1);
