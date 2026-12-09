// Read-only live SQL helper. Uses Management API /database/query.
// Usage: node scripts/dev/sql-live-readonly.mjs "select ..."
// Also exports runReadonlyQuery(sql) for other read-only scripts (X2):
// same SELECT-only enforcement, same refusal behaviour, no weakening.
import fs from 'fs';
import path from 'path';
import { createHash } from 'crypto';
function loadEnv(){const env={...process.env}; const p=path.join(process.cwd(),'.env'); if(fs.existsSync(p)){for(const line of fs.readFileSync(p,'utf8').split(/\r?\n/)){const m=line.match(/^\s*([A-Za-z_][A-Za-z0-9_]*)\s*=\s*(.*)\s*$/); if(m&&env[m[1]]===undefined) env[m[1]]=m[2];}} return env;}
export async function runReadonlyQuery(sql, env = loadEnv()) {
  const url = env.VITE_SUPABASE_URL || '';
  const ref = (url.match(/https?:\/\/([^.]+)\./) || [])[1] || '';
  const token = env.SUPABASE_LIVE_ACCESS_TOKEN;
  if (!token) { const e = new Error('LIVE reads are disabled: SUPABASE_LIVE_ACCESS_TOKEN is not set.'); e.code = 'MISSING_TOKEN'; throw e; }
  const testToken = env.SUPABASE_TEST_ACCESS_TOKEN;
  if (testToken) {
    const sha = (v) => createHash('sha256').update(String(v)).digest('hex');
    if (sha(token) === sha(testToken)) { const e = new Error('REFUSED: LIVE token equals the TEST token (same sha256)'); e.code = 'REFUSED'; throw e; }
  }
  if (!ref) { const e = new Error('Missing VITE_SUPABASE_URL'); e.code = 'MISSING_REF'; throw e; }
  const first = sql.trim().replace(/^\/\*[\s\S]*?\*\/\s*/, '').replace(/^--.*$/m, '').trim().split(/\s+/)[0]?.toLowerCase();
  if (!['select', 'with', 'values', 'table', 'show', 'explain'].includes(first)) {
    const e = new Error('REFUSED: live helper is read-only; first keyword=' + first); e.code = 'REFUSED'; throw e;
  }
  if (/\b(insert|update|delete|drop|alter|create|grant|revoke|truncate|comment|vacuum|refresh|reindex|cluster|call|do|set|begin|commit|rollback)\b/i.test(sql)) {
    const e = new Error('REFUSED: suspicious write/DDL keyword in live SQL'); e.code = 'REFUSED'; throw e;
  }
  const res = await fetch(`https://api.supabase.com/v1/projects/${ref}/database/query`, { method: 'POST', headers: { Authorization: `Bearer ${token}`, 'Content-Type': 'application/json' }, body: JSON.stringify({ query: sql }) });
  const text = await res.text();
  let body;
  try { body = JSON.parse(text); } catch { body = text; }
  if (!res.ok) {
    const e = new Error(JSON.stringify({ status: res.status, error: body?.message || body?.error || String(body).slice(0, 300) }));
    e.code = 'HTTP_ERROR';
    throw e;
  }
  return body;
}
const invokedDirectly = process.argv[1] && import.meta.url === new URL('file:///' + process.argv[1].replaceAll('\\', '/')).href;
if (invokedDirectly) {
  const args = process.argv.slice(2);
  let sql = '';
  if (args[0] === '--file') sql = fs.readFileSync(path.join(process.cwd(), args[1]), 'utf8');
  else if (args[0] === '--sql') sql = args.slice(1).join(' ');
  else sql = args.join(' ');
  if (!sql.trim()) { console.error('Usage: node scripts/dev/sql-live-readonly.mjs "select ..."'); process.exit(1); }
  try {
    const body = await runReadonlyQuery(sql);
    console.log(JSON.stringify(body));
  } catch (e) {
    console.error(e.message);
    process.exit(e.code === 'REFUSED' ? 2 : 1);
  }
}
