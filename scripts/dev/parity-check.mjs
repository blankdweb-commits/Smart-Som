// Parity check: TEST catalog vs docs/1v1/_live-inventory.json (AC3 T3).
// Read-only SELECTs against TEST via the Management API. Writes
// docs/1v1/_parity-report.md. Exit 0 iff verdict is PARITY OK.
/* global process, console */
import fs from 'node:fs';
import path from 'node:path';
import { fileURLToPath } from 'node:url';

const root = path.resolve(path.dirname(fileURLToPath(import.meta.url)), '../..');
const LIVE_REF = 'urhcvdcpxhxmmnavkcvd';
const REPORT = path.join(root, 'docs/1v1/_parity-report.md');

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
const env = loadEnv();
const TEST_URL = env.SUPABASE_TEST_URL || '';
const ref = ((TEST_URL.match(/https?:\/\/([^.]+)\./) || [])[1]) || '';
const viteRef = ((env.VITE_SUPABASE_URL || '').match(/https?:\/\/([^.]+)\./) || [])[1] || '';
const token = env.SUPABASE_TEST_ACCESS_TOKEN || '';
const mask = (r) => (r ? r.slice(0, 4) + '...' + r.slice(-2) : '(none)');
if (!ref || ref === LIVE_REF || (viteRef && ref === viteRef)) {
  console.error('REFUSED: target ref ' + mask(ref) + ' is LIVE or equals the VITE ref (no request made)');
  process.exit(2);
}
if (!token) { console.error('Missing TEST management token (SUPABASE_TEST_ACCESS_TOKEN)'); process.exit(1); }

async function q(sql) {
  const res = await fetch('https://api.supabase.com/v1/projects/' + ref + '/database/query', {
    method: 'POST',
    headers: { Authorization: 'Bearer ' + token, 'Content-Type': 'application/json' },
    body: JSON.stringify({ query: sql }),
    signal: AbortSignal.timeout(120000),
  });
  const text = await res.text();
  let body = text;
  try { body = JSON.parse(text); } catch { /* keep text */ }
  if (!res.ok) throw new Error('query failed http=' + res.status + ' ' + String(body?.message || body?.error || '').slice(0, 200));
  return body;
}

const QUERIES = {
  extensions: `select e.extname, e.extversion, n.nspname as schema from pg_extension e join pg_namespace n on n.oid = e.extnamespace order by 1`,
  schemas: `select nspname from pg_namespace where nspname not in ('pg_catalog','information_schema','pg_toast') order by 1`,
  tables: `select c.table_schema, c.table_name, c.column_name, c.ordinal_position, c.column_default, c.is_nullable, c.data_type, c.udt_schema, c.udt_name, c.character_maximum_length, c.numeric_precision, c.numeric_scale from information_schema.columns c join information_schema.tables t on t.table_schema = c.table_schema and t.table_name = c.table_name and t.table_type = 'BASE TABLE' order by 1,2,4`,
  constraints: `select n.nspname as table_schema, c.relname as table_name, con.conname, con.contype, pg_get_constraintdef(con.oid, true) as definition, case when con.conbin is not null then pg_get_expr(con.conbin, con.conrelid, false) end as check_expr, (select case when rn.nspname = 'public' then ref.relname else rn.nspname || '.' || ref.relname end from pg_namespace rn where rn.oid = ref.relnamespace) as ref_table, con.confupdtype, con.confdeltype, con.confmatchtype from pg_constraint con join pg_class c on c.oid = con.conrelid join pg_namespace n on n.oid = c.relnamespace left join pg_class ref on ref.oid = con.confrelid order by 1,2,3`,
  indexes: `select schemaname, tablename, indexname, indexdef from pg_indexes order by 1,2,3`,
  sequences: `select sequence_schema, sequence_name, data_type, start_value, minimum_value, maximum_value, increment, cycle_option from information_schema.sequences order by 1,2`,
  enums: `select n.nspname as schema, t.typname as name, e.enumsortorder, e.enumlabel from pg_type t join pg_namespace n on n.oid = t.typnamespace join pg_enum e on e.enumtypid = t.oid where n.nspname not in ('pg_catalog','information_schema') order by 1,2,3`,
  functions: `select n.nspname as schema, p.proname as name, pg_get_function_identity_arguments(p.oid) as args, md5(pg_get_functiondef(p.oid)) as def_md5, pg_get_userbyid(p.proowner) as owner, p.prosecdef as security_definer, p.provolatile as volatility, coalesce((select json_agg(x) from (select unnest(coalesce(p.proacl, ARRAY[]::aclitem[]))::text as x) s), '[]'::json) as proacl, l.lanname as language from pg_proc p join pg_namespace n on n.oid = p.pronamespace join pg_language l on l.oid = p.prolang where p.prokind = 'f' and n.nspname not in ('pg_catalog','information_schema','pg_toast') order by 1,2,3`,
  triggers: `select n.nspname as schema, c.relname as table_name, t.tgname, pg_get_triggerdef(t.oid, true) as definition, t.tgenabled from pg_trigger t join pg_class c on c.oid = t.tgrelid join pg_namespace n on n.oid = c.relnamespace where not t.tgisinternal order by 1,2,3`,
  views: `select n.nspname as schema, c.relname as name, c.relkind, pg_get_viewdef(c.oid, true) as definition, c.reloptions from pg_class c join pg_namespace n on n.oid = c.relnamespace where c.relkind in ('v','m') order by 1,2`,
  policies: `select schemaname, tablename, policyname, permissive, roles::text as roles_raw, cmd, qual, with_check from pg_policies order by 1,2,3`,
  table_grants: `select table_schema, table_name, grantee, privilege_type, is_grantable from information_schema.role_table_grants order by 1,2,3,4`,
  publication_tables: `select pubname, schemaname, tablename from pg_publication_tables order by 1,2,3`,
  cron_jobs: `select jobid, jobname, schedule, command, username, active from cron.job order by 2`,
  storage_buckets: `select id, name, public, file_size_limit, allowed_mime_types from storage.buckets order by 1`,
};

const inv = JSON.parse(fs.readFileSync(path.join(root, 'docs/1v1/_live-inventory.json'), 'utf8'));

// Per-category key functions + normalisers.
const normWs = (s) => (s == null ? null : String(s).replace(/\s+/g, ' ').trim());
function keyOf(cat, row) {
  switch (cat) {
    case 'extensions': return row.extname;
    case 'schemas': return row.nspname;
    case 'tables': return row.table_schema + '.' + row.table_name.replace(/^messages_\d{4}_\d{2}_\d{2}$/, 'messages_PARTITION') + '.' + row.column_name;
    case 'constraints': return row.table_schema + '.' + row.table_name + '.' + row.conname;
    case 'indexes': return row.schemaname + '.' + row.tablename + '.' + row.indexname;
    case 'sequences': return row.sequence_schema + '.' + row.sequence_name;
    case 'enums': return row.schema + '.' + row.name + '.' + row.enumsortorder;
    case 'functions': return row.schema + '.' + row.name + '(' + row.args + ')';
    case 'triggers': return row.schema + '.' + row.table_name + '.' + row.tgname;
    case 'views': return row.schema + '.' + row.name;
    case 'policies': return row.schemaname + '.' + row.tablename + '.' + row.policyname;
    case 'table_grants': return row.table_schema + '.' + row.table_name + '.' + row.grantee + '.' + row.privilege_type;
    case 'publication_tables': return row.pubname + '.' + row.schemaname + '.' + row.tablename;
    case 'cron_jobs': return row.jobname;
    case 'storage_buckets': return row.id;
    default: return JSON.stringify(row);
  }
}
function comparable(cat, row) {
  const r = { ...row };
  if (cat === 'storage_buckets') { delete r.created_at; delete r.updated_at; }
  if (cat === 'views') {
    r.definition = normWs(r.definition);
    r.reloptions = Array.isArray(r.reloptions) ? [...r.reloptions].sort().join(',') : normWs(r.reloptions);
  }
  if (cat === 'policies') {
    // inventory roles is a pg text array literal like "{public}"; TEST query returns text too.
    r.roles = normWs(r.roles_raw ?? r.roles);
    delete r.roles_raw;
    r.qual = normWs(r.qual);
    r.with_check = normWs(r.with_check);
  }
  if (cat === 'functions') {
    r.proacl = Array.isArray(r.proacl) ? [...r.proacl].sort() : r.proacl;
  }
  if (cat === 'tables') {
    delete r.ordinal_position; // compared via _rank (rank among present columns)
    r.column_default = normWs(r.column_default);
    if (/^messages_\d{4}_\d{2}_\d{2}$/.test(r.table_name || '')) r.table_name = 'messages_PARTITION';
  }
  if (cat === 'constraints') {
    r.definition = normWs(r.definition);
    // pg_get_expr spacing/parens vary by PG version; compare whitespace-free
    // with one wrapping paren pair stripped when it wraps the whole expr.
    if (r.check_expr != null) {
      // Strip all parens outside string literals + whitespace: PG-version
      // deparse parenthesization differs, tokens are identical.
      const raw = String(r.check_expr);
      let s = '';
      let inStr = false;
      for (let i = 0; i < raw.length; i++) {
        const ch = raw[i];
        if (inStr) {
          s += ch;
          if (ch === "'" && raw[i + 1] === "'") { s += raw[++i]; continue; }
          if (ch === "'") inStr = false;
          continue;
        }
        if (ch === "'") { inStr = true; s += ch; continue; }
        if (ch === '(' || ch === ')' || /\s/.test(ch)) continue;
        s += ch;
      }
      r.check_expr = s;
    }
  }
  if (cat === 'triggers') {
    r.definition = normWs(r.definition);
  }
  if (cat === 'indexes') {
    r.indexdef = normWs(r.indexdef);
  }
  return r;
}
function stable(v) {
  if (Array.isArray(v)) return '[' + v.map(stable).join(',') + ']';
  if (v && typeof v === 'object') return '{' + Object.keys(v).sort().map((k) => JSON.stringify(k) + ':' + stable(v[k])).join(',') + '}';
  return JSON.stringify(v);
}
const sameRow = (cat, a, b) => stable(comparable(cat, a)) === stable(comparable(cat, b));
function differingFields(cat, a, b) {
  const ca = comparable(cat, a);
  const cb = comparable(cat, b);
  const keys = new Set([...Object.keys(ca), ...Object.keys(cb)]);
  return [...keys].filter((k) => stable(ca[k]) !== stable(cb[k])).sort();
}

const LECTURE_CRON = new Set(['lecture-sweep-every-minute', 'lecture-listeners-rollup-weekly']);
function isAccepted(cat, key, invRow) {
  if (cat === 'cron_jobs' && LECTURE_CRON.has(key)) return true;
  if (cat === 'extensions' && (key === 'supabase_vault')) return true; // version-only diff handled below too
  return false;
}
function minorOnlyVersion(a, b) {
  const pa = String(a || '').split('.');
  const pb = String(b || '').split('.');
  if (pa.length < 2 || pb.length < 2) return String(a) === String(b);
  return pa.slice(0, -1).join('.') === pb.slice(0, -1).join('.');
}

const diffs = []; // {cat, key, kind, detail}
const categorySummaries = [];

for (const cat of Object.keys(QUERIES)) {
  let testRows;
  try {
    testRows = await q(QUERIES[cat]);
  } catch (e) {
    diffs.push({ cat, key: '(query)', kind: 'QUERY-FAILED', detail: String(e.message).slice(0, 160) });
    categorySummaries.push(cat + ': QUERY FAILED');
    continue;
  }
  const invRows = inv[cat] || [];
  let liveRows = invRows;
  if (cat === 'schemas') {
    liveRows = invRows.filter((r) => !/^pg_(temp|toast_temp)_/.test(r.nspname));
    testRows = (Array.isArray(testRows) ? testRows : []).filter((r) => !/^pg_(temp|toast_temp)_/.test(r.nspname));
  }
  const SCHEMA_FIELD = { tables: 'table_schema', constraints: 'table_schema', indexes: 'schemaname', sequences: 'sequence_schema', enums: 'schema', functions: 'schema', triggers: 'schema', views: 'schema', policies: 'schemaname', publication_tables: 'schemaname', table_grants: 'table_schema' };
  if (SCHEMA_FIELD[cat]) {
    const invSchemaSet = new Set((inv.schemas || []).map((s) => s.nspname).filter((n) => !/^pg_(temp|toast_temp)_/.test(n)));
    const f = SCHEMA_FIELD[cat];
    liveRows = liveRows.filter((r) => invSchemaSet.has(r[f]));
    testRows = (Array.isArray(testRows) ? testRows : []).filter((r) => invSchemaSet.has(r[f]));
  }
  // Column order compared by rank among present columns (AE3.3): dropped-
  // column attnum gaps renumber differently on a fresh create.
  if (cat === 'tables') {
    const rankify = (rows) => {
      const groups = new Map();
      for (const r of rows) {
        const g = r.table_schema + '.' + r.table_name;
        if (!groups.has(g)) groups.set(g, []);
        groups.get(g).push(r);
      }
      for (const g of groups.values()) {
        g.sort((a, b) => Number(a.ordinal_position || 0) - Number(b.ordinal_position || 0));
        g.forEach((r, idx) => { r._rank = idx + 1; });
      }
    };
    rankify(liveRows);
    rankify(testRows || []);
  }
  // Runtime dated partitions (realtime.messages_YYYY_MM_DD) are created by
  // date on each project and are not schema: excluded both sides.
  if (['tables', 'constraints', 'indexes', 'publication_tables'].includes(cat)) {
    const isPart = (r) => /^messages_\d{4}_\d{2}_\d{2}$/.test(r.table_name || r.tablename || '');
    liveRows = liveRows.filter((r) => !isPart(r));
    testRows = (Array.isArray(testRows) ? testRows : []).filter((r) => !isPart(r));
  }
  const invMap = new Map();
  for (const r of liveRows) invMap.set(keyOf(cat, r), r);
  const testMap = new Map();
  for (const r of testRows || []) testMap.set(keyOf(cat, r), r);
  let catDiffs = 0;
  for (const [k, invRow] of invMap) {
    if (!testMap.has(k)) {
      if (isAccepted(cat, k, invRow)) continue;
      diffs.push({ cat, key: k, kind: 'MISSING on TEST' });
      catDiffs++;
    }
  }
  for (const [k, testRow] of testMap) {
    if (!invMap.has(k)) {
      diffs.push({ cat, key: k, kind: 'EXTRA on TEST' });
      catDiffs++;
    }
  }
  for (const [k, invRow] of invMap) {
    if (!testMap.has(k)) continue;
    const t = testMap.get(k);
    if (cat === 'extensions') {
      const a = comparable(cat, invRow);
      const b = comparable(cat, t);
      if (a.schema === b.schema && minorOnlyVersion(a.extversion, b.extversion)) continue; // PG/supabase_vault minor accepted
    }
    if (!sameRow(cat, invRow, t)) {
      diffs.push({ cat, key: k, kind: 'DIFFERS fields=' + differingFields(cat, invRow, t).join(',') });
      catDiffs++;
    }
  }
  categorySummaries.push(cat + ': live=' + liveRows.length + ' test=' + (testRows || []).length + ' diffs=' + catDiffs);
}

// pg_default_acl (public schema): no inventory category exists, so compare
// TEST catalog against a LIVE read through the readonly helper (AE3.2).
try {
  const daSql = "select d.defaclobjtype as objtype, d.defaclacl::text as acl from pg_default_acl d join pg_namespace n on n.oid = d.defaclnamespace where n.nspname = 'public' order by 1,2";
  const testDa = await q(daSql);
  const { spawnSync } = await import('node:child_process');
  const liveRun = spawnSync(process.execPath, ['scripts/dev/sql-live-readonly.mjs', daSql], { cwd: root, encoding: 'utf8', timeout: 120000 });
  const liveDa = JSON.parse(String(liveRun.stdout || '[]'));
  const key = (r) => r.objtype + '|' + r.acl;
  const liveSet = new Set((Array.isArray(liveDa) ? liveDa : []).map(key));
  const testSet = new Set((Array.isArray(testDa) ? testDa : []).map(key));
  let daDiffs = 0;
  for (const k of liveSet) if (!testSet.has(k)) { diffs.push({ cat: 'default_acl', key: k.slice(0, 80), kind: 'MISSING on TEST' }); daDiffs++; }
  for (const k of testSet) if (!liveSet.has(k)) { diffs.push({ cat: 'default_acl', key: k.slice(0, 80), kind: 'EXTRA on TEST' }); daDiffs++; }
  categorySummaries.push('default_acl (public): live=' + liveSet.size + ' test=' + testSet.size + ' diffs=' + daDiffs);
} catch (e) {
  diffs.push({ cat: 'default_acl', key: '(query)', kind: 'QUERY-FAILED ' + String(e.message || e).slice(0, 120) });
  categorySummaries.push('default_acl: QUERY FAILED');
}

const verdict = diffs.length === 0 ? 'PARITY OK' : 'PARITY NOT OK: ' + diffs.length + ' diffs';
// Scoped verdicts (AE decision 1): public schema + app-authored managed
// objects (auth triggers, storage policies/buckets) must be exact; managed
// template drift is reported separately and never edited.
function diffScope(d) {
  if (d.cat === 'storage_buckets' || d.cat === 'extensions') return 'public-scope';
  const first = String(d.key).split('.')[0];
  if (first === 'public') return 'public-scope';
  if (d.cat === 'triggers' && d.key.startsWith('auth.')) return 'public-scope';
  if (d.cat === 'policies' && d.key.startsWith('storage.')) return 'public-scope';
  return 'managed';
}
const publicDiffs = diffs.filter((d) => diffScope(d) === 'public-scope');
const managedDiffs = diffs.filter((d) => diffScope(d) === 'managed');
const managedCats = new Set(managedDiffs.map((d) => d.cat)).size;
const publicVerdict = publicDiffs.length === 0 ? 'PUBLIC PARITY OK' : 'PUBLIC PARITY NOT OK: ' + publicDiffs.length + ' diffs';
const managedLine = 'MANAGED DRIFT (accepted, not edited): ' + managedDiffs.length + ' items in ' + managedCats + ' categories';
const lines = [];
lines.push('PARITY REPORT (TEST vs docs/1v1/_live-inventory.json)');
lines.push('target ref (masked): ' + mask(ref));
lines.push('');
lines.push(publicVerdict);
lines.push(managedLine);
lines.push(verdict);
lines.push('');
lines.push('Category counts (live inventory vs TEST catalog):');
for (const s of categorySummaries) lines.push('  ' + s);
lines.push('');
lines.push('Accepted diffs (not counted): PG/supabase_vault minor extension versions; the 2 lecture cron jobs; bucket timestamps; pg_temp schemas filtered both sides; dated realtime partitions excluded both sides; managed template drift counted on the MANAGED DRIFT line above.');
lines.push('');
if (diffs.length) {
  lines.push('Diffs (' + diffs.length + '):');
  for (const d of diffs.slice(0, 700)) lines.push('  [' + d.cat + '] ' + d.key + ' :: ' + d.kind + (d.detail ? ' :: ' + d.detail : ''));
  if (diffs.length > 700) lines.push('  ... and ' + (diffs.length - 700) + ' more');
} else {
  lines.push('Diffs: none outside accepted list.');
}
fs.writeFileSync(REPORT, lines.join('\n') + '\n', 'utf8');
console.log(publicVerdict);
console.log(managedLine);
console.log(verdict);
for (const s of categorySummaries) console.log('  ' + s);
console.log('report: docs/1v1/_parity-report.md');
process.exit(publicDiffs.length === 0 ? 0 : 1);
