// Read-only live SQL helper. Uses Management API /database/query.
// Usage: node scripts/dev/sql-live-readonly.mjs "select ..."
import fs from 'fs';
import path from 'path';
function loadEnv(){const env={...process.env}; const p=path.join(process.cwd(),'.env'); if(fs.existsSync(p)){for(const line of fs.readFileSync(p,'utf8').split(/\r?\n/)){const m=line.match(/^\s*([A-Za-z_][A-Za-z0-9_]*)\s*=\s*(.*)\s*$/); if(m&&env[m[1]]===undefined) env[m[1]]=m[2];}} return env;}
const env=loadEnv();
const url=env.VITE_SUPABASE_URL||''; const ref=(url.match(/https?:\/\/([^.]+)\./)||[])[1]||'';
const token=env.SUPABASE_ACCESS_TOKEN||env.ACCESS_TOKEN;
if(!token){console.error('Missing SUPABASE_ACCESS_TOKEN'); process.exit(1);}
if(!ref){console.error('Missing VITE_SUPABASE_URL'); process.exit(1);}
const args=process.argv.slice(2);
let sql='';
if(args[0]==='--file') sql=fs.readFileSync(path.join(process.cwd(),args[1]),'utf8');
else if(args[0]==='--sql') sql=args.slice(1).join(' ');
else sql=args.join(' ');
if(!sql.trim()){console.error('Usage: node scripts/dev/sql-live-readonly.mjs "select ..."'); process.exit(1);}
const first=sql.trim().replace(/^\/\*[\s\S]*?\*\/\s*/,'').replace(/^--.*$/m,'').trim().split(/\s+/)[0]?.toLowerCase();
if(!['select','with','values','table','show','explain'].includes(first)){console.error('REFUSED: live helper is read-only; first keyword='+first); process.exit(2);}
if(/\b(insert|update|delete|drop|alter|create|grant|revoke|truncate|comment|vacuum|refresh|reindex|cluster|call|do|set|begin|commit|rollback)\b/i.test(sql)){console.error('REFUSED: suspicious write/DDL keyword in live SQL'); process.exit(2);}
const res=await fetch(`https://api.supabase.com/v1/projects/${ref}/database/query`,{method:'POST',headers:{Authorization:`Bearer ${token}`,'Content-Type':'application/json'},body:JSON.stringify({query:sql})});
const text=await res.text(); let body; try{body=JSON.parse(text);}catch{body=text;}
if(!res.ok){console.error(JSON.stringify({status:res.status,error:body?.message||body?.error||String(body).slice(0,300)})); process.exit(1);}
console.log(JSON.stringify(body));
