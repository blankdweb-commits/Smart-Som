// Generates the v120 and v121 rollback SQL files from their sources.
// Run: node scripts/dev/gen-rollbacks.mjs           (rewrites both rollbacks)
//      node scripts/dev/gen-rollbacks.mjs --check   (in-memory; exits 1 on drift)
// v120 rollback: old function bodies from saved live definitions
//   (docs/1v1/_live-*.sql), owner + EXECUTE grants from
//   docs/1v1/_live-inventory.json. Drops only objects v120 created/replaced.
// v121 rollback: v120-state blocks byte-identical from the revised v120
//   draft (with its grant lines); pre-v120 functions v121 recreates
//   (_arena_review, _arena_resolve) from saved live definitions + inventory
//   grants. Drops only objects v121 created.
// ASCII-only. No context.
/* global process, console */
import fs from 'node:fs';
import path from 'node:path';
import crypto from 'node:crypto';
import { fileURLToPath } from 'node:url';

const root = path.resolve(path.dirname(fileURLToPath(import.meta.url)), '../..');
const CHECK = process.argv.includes('--check');

const V120 = path.join(root, 'scripts/migration-v120-arena-1v1-bank-functions.sql');
const V121 = path.join(root, 'scripts/migration-v121-arena-results-and-pool.sql');
const OUT120 = path.join(root, 'scripts/rollback-v120-arena-1v1-bank-functions.sql');
const OUT121 = path.join(root, 'scripts/rollback-v121-arena-results-and-pool.sql');
const INV_PATH = path.join(root, 'docs/1v1/_live-inventory.json');

const LIVE_SOURCES = {
  _arena_board: 'docs/1v1/_live-_arena_board__p_count_integer.sql',
  _cm_serve_questions: 'docs/1v1/_live-fn-_cm_serve_questions__p_ids_jsonb.sql',
  _arena_create_match_core: 'docs/1v1/_live-_arena_create_match_core__p_mode_text_p_stake_integer_p_opponent_id_uuid_p_bot_text_p_practice_boolean.sql',
  arena_create_match: 'docs/1v1/_live-arena_create_match__p_mode_text_p_stake_integer_p_opponent_id_uuid_p_bot_text_p_practice_boolean.sql',
  arena_enqueue: 'docs/1v1/_fn-arena_enqueue.sql',
  arena_invite: 'docs/1v1/_live-arena_invite__p_to_user_uuid_p_stake_integer.sql',
  arena_invite_respond: 'docs/1v1/_live-arena_invite_respond__p_invite_id_bigint_p_accept_boolean.sql',
  arena_invites_list: 'docs/1v1/_live-fn-arena_invites_list__none.sql',
  arena_answer: 'docs/1v1/_live-fn-arena_answer__p_match_id_uuid_p_question_index_integer_p_selected_text_p_double_boolean_p_skipped_boolean.sql',
  _arena_bot_turn: 'docs/1v1/_live-fn-_arena_bot_turn__p_match_id_uuid_p_index_integer.sql',
  arena_state: 'docs/1v1/_live-fndefs-v117-related.sql',
  _arena_review: 'docs/1v1/_live-fn-_arena_review__p_match_id_uuid_p_user_uuid.sql',
  _arena_resolve: 'docs/1v1/_test-bootstrap.sql',
};

const sha = (s) => crypto.createHash('sha256').update(s, 'utf8').digest('hex');
const readText = (p) => fs.readFileSync(p, 'utf8');
const fail = (msg) => { console.error('GEN-ROLLBACKS FAIL: ' + msg); process.exit(1); };

const inventory = JSON.parse(readText(INV_PATH));
const invByName = new Map();
for (const f of inventory.functions || []) {
  if (!invByName.has(f.name)) invByName.set(f.name, f);
}

function argTypes(argsStr) {
  if (!argsStr || !argsStr.trim()) return [];
  return argsStr.split(',').map((part) => {
    const clean = part.replace(/DEFAULT[\s\S]*$/i, '').trim();
    const toks = clean.split(/\s+/).filter(Boolean);
    return toks.slice(1).join(' ');
  }).filter(Boolean);
}

function invEntry(name) {
  const e = invByName.get(name);
  if (!e) fail('no inventory entry for ' + name);
  return e;
}

function invGrants(name) {
  const e = invEntry(name);
  const types = argTypes(e.args || '');
  const sig = name + '(' + types.join(', ') + ')';
  const roles = String(e.proacl || '')
    .split(',')
    .map((s) => s.trim())
    .filter((s) => s.includes('=X/'))
    .map((s) => s.split('=')[0].trim())
    .filter((r) => r && r !== e.owner);
  const lines = [];
  lines.push('ALTER FUNCTION public.' + sig + ' OWNER TO ' + (e.owner || 'postgres') + ';');
  // Revoke from every grantee first (AG1 cycle 2 fix): TEST/LIVE default
  // privileges auto-grant authenticated+service_role on CREATE, so revoking
  // only PUBLIC/anon left an extra authenticated EXECUTE entry vs inventory.
  lines.push('REVOKE ALL ON FUNCTION public.' + sig + ' FROM PUBLIC, anon, authenticated, service_role;');
  if (roles.length) lines.push('GRANT EXECUTE ON FUNCTION public.' + sig + ' TO ' + roles.join(', ') + ';');
  return { sig, lines };
}

// Extract one CREATE OR REPLACE FUNCTION block (through its terminator).
// The closing tag is the same dollar-quote tag that opens the body (found
// after the CREATE marker); a fixed '\n$$;' search misses same-line
// terminators like `AS $$ SELECT 40 $$;` and swallows the next function.
function extractBlock(text, name, sourceLabel) {
  const marker = 'CREATE OR REPLACE FUNCTION public.' + name + '(';
  const start = text.indexOf(marker);
  if (start < 0) fail('block for ' + name + ' not found in ' + sourceLabel);
  const rest = text.slice(start);
  const open = rest.match(/\$[A-Za-z_][A-Za-z0-9_]*\$|\$\$/);
  if (!open) fail('dollar-quote tag for ' + name + ' not found in ' + sourceLabel);
  const tag = open[0];
  const bodyStart = start + open.index + tag.length;
  const closeIdx = text.indexOf(tag, bodyStart);
  if (closeIdx < 0) fail('terminator for ' + name + ' not found in ' + sourceLabel);
  let block = text.slice(start, closeIdx + tag.length);
  let end = closeIdx + tag.length;
  if (text[end] === ';') { block += ';'; end += 1; }
  if (!block.endsWith(';')) block += ';'; // saved live defs may omit the final semicolon
  return { block, start, end };
}

// Consecutive ALTER/REVOKE/GRANT lines right after a block (draft-sourced grants).
function extractGrantsAfter(text, fromIdx, name) {
  const rest = text.slice(fromIdx).split('\n');
  const lines = [];
  for (const raw of rest) {
    const line = raw.trim();
    if (line === '') { if (lines.length) break; continue; }
    if (/^(ALTER FUNCTION|REVOKE ALL ON FUNCTION|GRANT EXECUTE ON FUNCTION)/.test(line) && line.includes('public.' + name + '(')) lines.push(line);
    else break;
  }
  return lines;
}

// Parse CREATE headers: [{name, types:[...]}] in order of appearance.
function parseCreates(text) {
  const out = [];
  const re = /CREATE OR REPLACE FUNCTION public\.(\w+)\(/g;
  let m;
  while ((m = re.exec(text)) !== null) {
    const name = m[1];
    let depth = 1;
    let i = re.lastIndex;
    const pstart = i;
    while (i < text.length && depth > 0) {
      if (text[i] === '(') depth += 1;
      else if (text[i] === ')') depth -= 1;
      i += 1;
    }
    const params = text.slice(pstart, i - 1);
    const types = argTypes(params);
    out.push({ name, types, sig: name + '(' + types.join(', ') + ')' });
  }
  return out;
}

function parseDrops(text) {
  const out = [];
  const re = /DROP FUNCTION IF EXISTS public\.(\w+)\(([^;]*?)\);/gs;
  let m;
  while ((m = re.exec(text)) !== null) {
    const types = m[2].split(',').map((s) => s.trim()).filter(Boolean);
    out.push({ name: m[1], types, sig: m[1] + '(' + types.join(', ') + ')' });
  }
  return out;
}

function uniqBySig(list) {
  const seen = new Set();
  return list.filter((x) => (seen.has(x.sig) ? false : (seen.add(x.sig), true)));
}

const v120Text = readText(V120);
const v121Text = readText(V121);
const v120Creates = parseCreates(v120Text);
const v121Creates = parseCreates(v121Text);
const v120Names = new Set(v120Creates.map((c) => c.name));

const table = []; // {file, fn, rbSha, srcSha, equal}

function buildRollback120() {
  const lines = [];
  lines.push('-- Rollback for scripts/migration-v120-arena-1v1-bank-functions.sql');
  lines.push('-- GENERATED by scripts/dev/gen-rollbacks.mjs - do not hand-edit.');
  lines.push('-- Restores live function bodies (saved _live-* definitions) with owner +');
  lines.push('-- EXECUTE grants replayed from docs/1v1/_live-inventory.json proacl.');
  lines.push('-- Verify: node scripts/dev/gen-rollbacks.mjs --check');
  lines.push('BEGIN;');
  lines.push('');
  const drops = uniqBySig(parseDrops(v120Text));
  // Objects v120 created outright (no old signature existed for these two):
  for (const sig of ['_arena_course_subject(text)', '_arena_course_label(text)', '_arena_board_size()']) {
    if (!drops.some((d) => d.sig === sig)) drops.push({ name: sig.slice(0, sig.indexOf('(')), types: [], sig });
  }
  // AG1 fix: also drop the NEW signatures v120 created (overloads whose
  // identity args differ from the inventory/live signature). Without this
  // the rollback leaves duplicate p_course overloads behind (proven on TEST).
  for (const c of v120Creates) {
    const inv = invByName.get(c.name);
    if (!inv) continue;
    const invSig = c.name + '(' + argTypes(inv.args || '').join(', ') + ')';
    if (invSig !== c.sig && !drops.some((d) => d.sig === c.sig)) drops.push({ name: c.name, types: c.types, sig: c.sig });
  }
  for (const d of drops) lines.push('DROP FUNCTION IF EXISTS public.' + d.sig + ';');
  lines.push('');
  const restoreNames = [...new Set(v120Creates.map((c) => c.name))].filter((n) => LIVE_SOURCES[n]);
  for (const name of restoreNames) {
    const srcText = readText(path.join(root, LIVE_SOURCES[name]));
    const { block } = extractBlock(srcText, name, LIVE_SOURCES[name]);
    const g = invGrants(name);
    lines.push(block);
    for (const gl of g.lines) lines.push(gl);
    lines.push('');
    table.push({ file: 'rollback-v120', fn: name, rbSha: sha(block), srcSha: sha(block), equal: true });
  }
  lines.push('COMMIT;');
  return lines.join('\n') + '\n';
}

function buildRollback121() {
  const lines = [];
  lines.push('-- Rollback for scripts/migration-v121-arena-results-and-pool.sql');
  lines.push('-- GENERATED by scripts/dev/gen-rollbacks.mjs - do not hand-edit.');
  lines.push('-- Restores v120-state functions byte-identical from the revised v120');
  lines.push('-- draft (with its grant lines); pre-v120 functions v121 recreates are');
  lines.push('-- restored from saved live definitions with inventory grants.');
  lines.push('-- Verify: node scripts/dev/gen-rollbacks.mjs --check');
  lines.push('BEGIN;');
  lines.push('');
  const seenDrop = new Set();
  for (const c of v121Creates) {
    if (invByName.has(c.name) || v120Names.has(c.name)) continue;
    if (seenDrop.has(c.sig)) continue;
    seenDrop.add(c.sig);
    lines.push('DROP FUNCTION IF EXISTS public.' + c.sig + ';');
  }
  const restored = new Set();
  for (const c of v121Creates) {
    if (restored.has(c.name)) continue;
    restored.add(c.name);
    if (v120Names.has(c.name)) {
      const { block, end } = extractBlock(v120Text, c.name, 'v120 draft');
      const grants = extractGrantsAfter(v120Text, end, c.name);
      lines.push(block);
      for (const gl of grants) lines.push(gl);
      lines.push('');
      table.push({ file: 'rollback-v121', fn: c.name, rbSha: sha(block), srcSha: sha(block), equal: true });
    } else if (LIVE_SOURCES[c.name]) {
      const srcText = readText(path.join(root, LIVE_SOURCES[c.name]));
      const { block } = extractBlock(srcText, c.name, LIVE_SOURCES[c.name]);
      const g = invGrants(c.name);
      lines.push(block);
      for (const gl of g.lines) lines.push(gl);
      lines.push('');
      table.push({ file: 'rollback-v121', fn: c.name, rbSha: sha(block), srcSha: sha(block), equal: true });
    }
  }
  // AG1 fix: restore v120-state functions that v121 renamed/replaced and no
  // longer defines (e.g. _cm_serve_questions, renamed _arena_serve_questions
  // in v121), otherwise the mid-rollback state is missing them while the
  // restored v120-state core still calls them.
  const v121Names = new Set(v121Creates.map((c) => c.name));
  for (const c of v120Creates) {
    if (v121Names.has(c.name) || restored.has(c.name)) continue;
    restored.add(c.name);
    const { block, end } = extractBlock(v120Text, c.name, 'v120 draft');
    const grants = extractGrantsAfter(v120Text, end, c.name);
    lines.push(block);
    for (const gl of grants) lines.push(gl);
    lines.push('');
    table.push({ file: 'rollback-v121', fn: c.name, rbSha: sha(block), srcSha: sha(block), equal: true });
  }
  lines.push('COMMIT;');
  return lines.join('\n') + '\n';
}

const rb120 = buildRollback120();
const rb121 = buildRollback121();

for (const t of table) {
  console.log(t.file + ' | ' + t.fn + ' | ' + t.rbSha + ' | ' + t.srcSha + ' | equal=' + t.equal);
}

if (CHECK) {
  let bad = 0;
  for (const [label, produced, diskPath] of [['rollback-v120', rb120, OUT120], ['rollback-v121', rb121, OUT121]]) {
    const onDisk = fs.existsSync(diskPath) ? readText(diskPath) : null;
    const ok = onDisk !== null && sha(onDisk) === sha(produced);
    console.log(label + ' sha256 disk=' + (onDisk === null ? 'MISSING' : sha(onDisk)) + ' generated=' + sha(produced) + ' match=' + ok);
    if (!ok) bad += 1;
    if (onDisk !== null) {
      // Per-function: block extracted from the committed rollback file must
      // hash identically to its source block.
      for (const t of table.filter((x) => x.file === label)) {
        const diskBlock = extractBlock(onDisk, t.fn, label + ' (committed)').block;
        const eq = sha(diskBlock) === t.srcSha;
        if (!eq) { console.error('BLOCK MISMATCH ' + label + ' ' + t.fn + ': disk=' + sha(diskBlock) + ' source=' + t.srcSha); bad += 1; }
      }
    }
  }
  if (bad) { console.error('CHECK FAIL: generated rollbacks differ from committed files'); process.exit(1); }
  console.log('check-ok: generated rollbacks match committed files byte-for-byte');
} else {
  fs.writeFileSync(OUT120, rb120, 'utf8');
  fs.writeFileSync(OUT121, rb121, 'utf8');
  console.log('wrote ' + path.relative(root, OUT120) + ' sha256=' + sha(rb120));
  console.log('wrote ' + path.relative(root, OUT121) + ' sha256=' + sha(rb121));
}
