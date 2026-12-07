// Test SQL helper. Uses Management API /database/query against SUPABASE_TEST_URL.
// Usage: node scripts/dev/sql-test.mjs "select ..."  (writes allowed only on test target; caller responsible)
import fs from 'fs';
import path from 'path';
function loadEnv(){const env={...process.env}; const p=path.join(process.cwd(),'.env'); if(fs.existsSync(p)){for(const line of fs.readFileSync(p,'utf8').split(/\r?\n/)){const m=line.match(/^\s*([A-Za-z_][A-Za-z0-9_]*)\s*=\s*(.*)\s*$/); if(m&&env[m[1]]===undefined) env[m[1]]=m[2];}} return env;}
const env=loadEnv();
const url=env.SUPABASE_TEST_URL||''; const ref=(url.match(/https?:\/\/([^.]+)\./)||[])[1]||'';
const token=env.SUPABASE_ACCESS_TOKEN||env.ACCESS_TOKEN;
if(!token){console.error('Missing SUPABASE_ACCESS_TOKEN'); process.exit(1);}
if(!ref){console.error('Missing SUPABASE_TEST_URL'); process.exit(1);}
const KNOWN_LIVE_REF='urhcvdcpxhxmmnavkcvd';
const liveRef=((env.VITE_SUPABASE_URL||'').match(/https?:\/\/([^.]+)\./)||[])[1]||'';
if(ref===KNOWN_LIVE_REF||(liveRef&&ref===liveRef)){console.error('Refusing: SUPABASE_TEST_URL targets the LIVE project. Use scripts/dev/sql-live-readonly.mjs for reads.'); process.exit(2);}
if(!ref.startsWith('nsku')){console.error('Refusing: SUPABASE_TEST_URL ref must start with nsku (TEST project from env, never hardcoded).'); process.exit(2);}
const sql=process.argv[2]==='--file'?fs.readFileSync(path.join(process.cwd(),process.argv[3]),'utf8'):process.argv.slice(2).join(' ');
if(!sql.trim()){console.error('Usage: node scripts/dev/sql-test.mjs "select ..."'); process.exit(1);}
const res=await fetch(`https://api.supabase.com/v1/projects/${ref}/database/query`,{method:'POST',headers:{Authorization:`Bearer ${token}`,'Content-Type':'application/json'},body:JSON.stringify({query:sql})});
const text=await res.text(); let body; try{body=JSON.parse(text);}catch{body=text;}
if(!res.ok){console.error(JSON.stringify({status:res.status,error:body?.message||body?.error||String(body).slice(0,300)})); process.exit(1);}
console.log(JSON.stringify(body));
