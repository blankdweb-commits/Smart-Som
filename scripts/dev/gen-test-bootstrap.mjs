import { assertLiveOptIn } from './live-guard.mjs';
import fs from 'fs';
import path from 'path';

function loadEnv(){const env={...process.env}; const p=path.join(process.cwd(),'.env'); if(fs.existsSync(p)){for(const line of fs.readFileSync(p,'utf8').split(/\r?\n/)){const m=line.match(/^\s*([A-Za-z_][A-Za-z0-9_]*)\s*=\s*(.*)\s*$/); if(m&&env[m[1]]===undefined) env[m[1]]=m[2].replace(/^['"]|['"]$/g,'');}} return env;}
const env=loadEnv();
const url=env.VITE_SUPABASE_URL||''; const ref=(url.match(/https?:\/\/([^.]+)\./)||[])[1]; const token=env.SUPABASE_ACCESS_TOKEN||env.ACCESS_TOKEN;
assertLiveOptIn(ref);
if(!ref||!token){console.error('Missing env'); process.exit(1);}
async function q(sql){const r=await fetch(`https://api.supabase.com/v1/projects/${ref}/database/query`,{method:'POST',headers:{Authorization:`Bearer ${token}`,'Content-Type':'application/json'},body:JSON.stringify({query:sql})}); const t=await r.text(); let b; try{b=JSON.parse(t)}catch{b=t} if(!r.ok) throw new Error(JSON.stringify({status:r.status,error:b?.message||b,sql:sql.slice(0,200)})); return b;}
const SKIP=new Set(['auth','storage','realtime','vault','extensions','graphql','graphql_public','pgsodium','cron','supabase_migrations','supabase_functions','pgbouncer','pgsodium_masks']);
const isManaged=s=>s.startsWith('supabase_')||SKIP.has(s);
const qid=s=>'"'+String(s).replace(/"/g,'""')+'"';
const out=[]; const add=(s)=>{if(s&&s.trim()) out.push(s.trimEnd());};
add('-- generated from live catalog; definitions only; no user data');
add('SET check_function_bodies = off;');

const schemas=(await q("select nspname from pg_namespace where nspname not in ('pg_catalog','information_schema','pg_toast') and nspname not like 'pg_temp_%' and nspname not like 'pg_toast_temp_%' order by 1")).map(r=>r.nspname).filter(s=>!isManaged(s));
add('-- schemas: '+schemas.join(', '));
for(const s of schemas){ add(`CREATE SCHEMA ${qid(s)};`); }

// extensions (existence check via catalog info only; emit create if not exists)
const exts=await q(`select e.extname,n.nspname as schema,e.extversion from pg_extension e join pg_namespace n on n.oid=e.extnamespace order by 1`);
for(const e of exts){ if(['plpgsql'].includes(e.extname)) continue; add(`CREATE EXTENSION IF NOT EXISTS ${qid(e.extname)} WITH SCHEMA ${qid(e.schema)};`); }

// enums
const enums=await q(`select n.nspname as schema,t.typname as name,e.enumlabel from pg_type t join pg_namespace n on n.oid=t.typnamespace join pg_enum e on e.enumtypid=t.oid where n.nspname not in ('pg_catalog','information_schema') order by 1,2,e.enumsortorder`);
const emap=new Map();
for(const r of enums){const k=r.schema+'.'+r.name; if(!emap.has(k)) emap.set(k,{schema:r.schema,name:r.name,labels:[]}); emap.get(k).labels.push(r.enumlabel);} 
for(const e of emap.values()){ if(isManaged(e.schema)) continue; add(`CREATE TYPE ${qid(e.schema)}.${qid(e.name)} AS ENUM (${e.labels.map(l=>"'"+String(l).replace(/'/g,"''")+"'").join(', ')});`); }

// domains
const domains=await q(`select n.nspname as schema,t.typname as name,pg_catalog.format_type(t.typbasetype,t.typtypmod) as base, t.typnotnull as notnull, t.typdefault as def, pg_get_constraintdef(c.oid,true) as condef
 from pg_type t join pg_namespace n on n.oid=t.typnamespace left join pg_constraint c on c.contypid=t.oid
 where t.typtype='d' and n.nspname not in ('pg_catalog','information_schema') order by 1,2`);
for(const d of domains){ if(isManaged(d.schema)) continue; let stmt=`CREATE DOMAIN ${qid(d.schema)}.${qid(d.name)} AS ${d.base}`; if(d.def) stmt+=` DEFAULT ${d.def}`; if(d.notnull) stmt+=' NOT NULL'; if(d.condef) stmt+=' '+d.condef; add(stmt+';'); }

// sequences
const seqs=await q(`select sequence_schema,sequence_name,data_type,start_value,minimum_value,maximum_value,increment,cycle_option from information_schema.sequences where sequence_schema not in ('pg_catalog','information_schema') order by 1,2`);
for(const s of seqs){ if(isManaged(s.sequence_schema)) continue; add(`CREATE SEQUENCE ${qid(s.sequence_schema)}.${qid(s.sequence_name)} AS ${s.data_type} INCREMENT ${s.increment} MINVALUE ${s.minimum_value} MAXVALUE ${s.maximum_value} START ${s.start_value} ${s.cycle_option==='YES'?'CYCLE':'NO CYCLE'};`); }

// tables (no defaults calling public functions)
const cols=await q(`select c.table_schema,c.table_name,c.column_name,c.ordinal_position,c.column_default,c.is_nullable,c.data_type,c.udt_schema,c.udt_name,c.character_maximum_length,c.numeric_precision,c.numeric_scale,c.is_identity,c.identity_generation,c.is_generated,c.generation_expression
from information_schema.columns c join information_schema.tables t on t.table_schema=c.table_schema and t.table_name=c.table_name
where t.table_type='BASE TABLE' and c.table_schema not in ('pg_catalog','information_schema') order by c.table_schema,c.table_name,c.ordinal_position`);
const tmap=new Map();
for(const c of cols){ if(isManaged(c.table_schema)) continue; const k=c.table_schema+'.'+c.table_name; if(!tmap.has(k)) tmap.set(k,{schema:c.table_schema,name:c.table_name,cols:[]}); tmap.get(k).cols.push(c);} 
function colType(c){ if(c.data_type==='ARRAY'){return (c.udt_name.startsWith('_')?c.udt_name.slice(1):c.udt_name)+'[]'} if(c.data_type==='USER-DEFINED') return qid(c.udt_schema)+'.'+qid(c.udt_name); if(c.character_maximum_length) return c.udt_name+'('+c.character_maximum_length+')'; if(c.numeric_precision && c.udt_name==='numeric') return 'numeric('+c.numeric_precision+','+(c.numeric_scale||0)+')'; return c.udt_name; }
const deferredDefaults=[];
for(const t of tmap.values()){
  const defs=t.cols.map(c=>{ let d=qid(c.column_name)+' '+colType(c); if(c.is_identity==='YES') d+=' GENERATED '+c.identity_generation+' AS IDENTITY'; else if(c.is_generated==='ALWAYS') d+=' GENERATED ALWAYS AS ('+c.generation_expression+') STORED'; else if(c.column_default!=null){ if(/public\./i.test(c.column_default)) deferredDefaults.push({schema:t.schema,table:t.name,col:c.column_name,def:c.column_default}); else d+=' DEFAULT '+c.column_default; } if(c.is_nullable==='NO') d+=' NOT NULL'; return d; });
  add(`CREATE TABLE ${qid(t.schema)}.${qid(t.name)} (\n  ${defs.join(',\n  ')}\n);`);
}

// functions
const funcs=await q(`select n.nspname as schema,p.proname as name,pg_get_function_identity_arguments(p.oid) as args,pg_get_functiondef(p.oid) as def,pg_get_userbyid(p.proowner) as owner
from pg_proc p join pg_namespace n on n.oid=p.pronamespace join pg_language l on l.oid=p.prolang
where n.nspname not in ('pg_catalog','information_schema','pg_toast') order by 1,2,3`);
for(const f of funcs){ if(isManaged(f.schema)) continue; add(f.def+';'); }

// deferred defaults
for(const d of deferredDefaults){ add(`ALTER TABLE ${qid(d.schema)}.${qid(d.table)} ALTER COLUMN ${qid(d.col)} SET DEFAULT ${d.def};`); }

// constraints pk/unique/check then fk
const cons=await q(`select n.nspname as table_schema,c.relname as table_name,con.conname,con.contype,pg_get_constraintdef(con.oid,true) as definition
from pg_constraint con join pg_class c on c.oid=con.conrelid join pg_namespace n on n.oid=c.relnamespace
where n.nspname not in ('pg_catalog','information_schema') order by con.contype='f',1,2,3`);
for(const c of cons){ if(isManaged(c.table_schema)) continue; if(c.contype==='t') continue; add(`ALTER TABLE ${qid(c.table_schema)}.${qid(c.table_name)} ADD CONSTRAINT ${qid(c.conname)} ${c.definition};`); }

// indexes (exclude indexes backing p/u constraints)
const idxs=await q(`select i.schemaname,i.tablename,i.indexname,i.indexdef
from pg_indexes i
where i.schemaname not in ('pg_catalog','information_schema','pg_toast')
  and not exists (select 1 from pg_constraint c join pg_namespace n on n.oid=c.connamespace where n.nspname=i.schemaname and c.conname=i.indexname and c.contype in ('p','u'))
  and not exists (select 1 from pg_constraint c join pg_class cl on cl.oid=c.conindid join pg_namespace n on n.oid=cl.relnamespace where n.nspname=i.schemaname and cl.relname=i.indexname and c.contype in ('p','u'))
order by 1,2,3`);
for(const i of idxs){ if(isManaged(i.schemaname)) continue; add(i.indexdef); }

// views - topological order by dependencies
const views=await q(`select n.nspname as schema,c.relname as name,pg_get_viewdef(c.oid,true) as def,c.reloptions as reloptions, c.oid
from pg_class c join pg_namespace n on n.oid=c.relnamespace where c.relkind='v' and n.nspname not in ('pg_catalog','information_schema','pg_toast') order by n.nspname,c.relname`);
const viewDeps=await q(`select distinct n1.nspname as schema,c1.relname as name,n2.nspname as dep_schema,c2.relname as dep_name
from pg_depend d join pg_rewrite r on r.oid=d.objid
join pg_class c1 on c1.oid=r.ev_class join pg_namespace n1 on n1.oid=c1.relnamespace
join pg_class c2 on c2.oid=d.refobjid join pg_namespace n2 on n2.oid=c2.relnamespace
where c1.relkind='v' and c2.relkind='v' and d.refobjid<>c1.oid`);
const vMap=new Map(views.map(v=>[v.schema+'.'+v.name,v]));
const deps=new Map(views.map(v=>[v.schema+'.'+v.name,new Set()]));
for(const d of viewDeps){ const k=d.schema+'.'+d.name, dk=d.dep_schema+'.'+d.dep_name; if(deps.has(k)&&vMap.has(dk)) deps.get(k).add(dk); }
const ordered=[]; const seen=new Set();
function visit(k,stack=new Set()){ if(seen.has(k)||stack.has(k)) return; stack.add(k); for(const dk of deps.get(k)||[]) visit(dk,stack); stack.delete(k); seen.add(k); if(vMap.has(k)) ordered.push(vMap.get(k)); }
for(const v of views) visit(v.schema+'.'+v.name);
for(const v of ordered){ if(isManaged(v.schema)) continue; add(`CREATE VIEW ${qid(v.schema)}.${qid(v.name)} AS\n${v.def}`); if(v.reloptions){ add(`ALTER VIEW ${qid(v.schema)}.${qid(v.name)} SET (${v.reloptions.join(', ')})`); } }

// triggers
const trigs=await q(`select ns.nspname as schema, c.relname as table_name,t.tgname,pg_get_triggerdef(t.oid,true) as definition
from pg_trigger t join pg_class c on c.oid=t.tgrelid join pg_namespace ns on ns.oid=c.relnamespace
where not t.tgisinternal and ns.nspname not in ('pg_catalog','information_schema') order by 1,2,3`);
for(const t of trigs){ if(isManaged(t.schema)) continue; add(`${t.definition};`); }

// RLS
const rls=await q(`select n.nspname as schema,c.relname as name,c.relrowsecurity,c.relforcerowsecurity from pg_class c join pg_namespace n on n.oid=c.relnamespace where c.relkind='r' and n.nspname not in ('pg_catalog','information_schema')`);
for(const r of rls){ if(isManaged(r.schema)) continue; if(r.relrowsecurity) add(`ALTER TABLE ${qid(r.schema)}.${qid(r.name)} ENABLE ROW LEVEL SECURITY;`); if(r.relforcerowsecurity) add(`ALTER TABLE ${qid(r.schema)}.${qid(r.name)} FORCE ROW LEVEL SECURITY;`); }

// policies
const pols=await q(`select schemaname,tablename,policyname,permissive,roles,cmd,qual,with_check from pg_policies where schemaname not in ('pg_catalog','information_schema') order by 1,2,3`);
for(const p of pols){ if(isManaged(p.schemaname)) continue; const rolesArr=Array.isArray(p.roles)?p.roles:String(p.roles||'').replace(/[{}]/g,'').split(',').filter(Boolean); const roles=rolesArr.includes('public')?'PUBLIC':rolesArr.map(r=>qid(r.trim())).join(','); const cmd=p.cmd==='ALL'?'ALL':p.cmd; let st=`CREATE POLICY ${qid(p.policyname)} ON ${qid(p.schemaname)}.${qid(p.tablename)} AS ${p.permissive} FOR ${cmd} TO ${roles}`; if(p.qual) st+=` USING (${p.qual})`; if(p.with_check) st+=` WITH CHECK (${p.with_check})`; add(st+';'); }

// ownership
const owners=await q(`select n.nspname as schema,c.relname as name,c.relkind,pg_get_userbyid(c.relowner) as owner from pg_class c join pg_namespace n on n.oid=c.relnamespace where n.nspname not in ('pg_catalog','information_schema') and c.relkind in ('r','v','m','S') order by 1,2`);
for(const o of owners){ if(isManaged(o.schema)) continue; const kind=o.relkind==='S'?'SEQUENCE':o.relkind==='r'?'TABLE':'VIEW'; add(`ALTER ${kind} ${qid(o.schema)}.${qid(o.name)} OWNER TO ${qid(o.owner)};`); }
for(const f of funcs){ if(isManaged(f.schema)) continue; add(`ALTER FUNCTION ${qid(f.schema)}.${qid(f.name)}(${f.args}) OWNER TO ${qid(f.owner)};`); }

// grants
const grantRoles=['anon','authenticated','service_role'];
const tgrants=await q(`select table_schema,table_name,grantee,privilege_type,is_grantable from information_schema.role_table_grants where table_schema not in ('pg_catalog','information_schema') and grantee in ('anon','authenticated','service_role') order by 1,2,3,4`);
const tkey=g=>g.table_schema+'.'+g.table_name;
const gmap=new Map();
for(const g of tgrants){ if(isManaged(g.table_schema)) continue; const k=tkey(g); if(!gmap.has(k)) gmap.set(k,[]); gmap.get(k).push(g); }
for(const [k,gs] of gmap){ const [schema,table]=k.split('.'); add(`REVOKE ALL ON TABLE ${qid(schema)}.${qid(table)} FROM PUBLIC, anon, authenticated, service_role;`); for(const g of gs){ add(`GRANT ${g.privilege_type} ON TABLE ${qid(schema)}.${qid(table)} TO ${qid(g.grantee)}${g.is_grantable==='YES'?' WITH GRANT OPTION':''};`); } }
// sequence grants
const sgrants=await q(`select object_schema as table_schema, object_name as table_name, grantee, privilege_type, is_grantable from information_schema.role_usage_grants where object_schema not in ('pg_catalog','information_schema') and object_type='SEQUENCE' and grantee in ('anon','authenticated','service_role') order by 1,2,3,4`);
const smap=new Map();
for(const g of sgrants){ if(isManaged(g.table_schema)) continue; const k=tkey(g); if(!smap.has(k)) smap.set(k,[]); smap.get(k).push(g); }
for(const [k,gs] of smap){ const [schema,table]=k.split('.'); add(`REVOKE ALL ON SEQUENCE ${qid(schema)}.${qid(table)} FROM PUBLIC, anon, authenticated, service_role;`); for(const g of gs){ add(`GRANT ${g.privilege_type} ON SEQUENCE ${qid(schema)}.${qid(table)} TO ${qid(g.grantee)}${g.is_grantable==='YES'?' WITH GRANT OPTION':''};`); } }
// function grants
const facls=await q(`select n.nspname as schema,p.proname as name,pg_get_function_identity_arguments(p.oid) as args,unnest(coalesce(p.proacl,ARRAY[]::aclitem[]))::text as acl
from pg_proc p join pg_namespace n on n.oid=p.pronamespace where n.nspname not in ('pg_catalog','information_schema','pg_toast')`);
const faclMap=new Map();
for(const r of facls){ const k=r.schema+'.'+r.name+'('+r.args+')'; if(!faclMap.has(k)) faclMap.set(k,[]); faclMap.get(k).push(r.acl); }
for(const f of funcs){ if(isManaged(f.schema)) continue; add(`REVOKE ALL ON FUNCTION ${qid(f.schema)}.${qid(f.name)}(${f.args}) FROM PUBLIC, anon, authenticated, service_role;`); const acls=faclMap.get(f.schema+'.'+f.name+'('+f.args+')')||[]; for(const acl of acls){ const m=String(acl).match(/^([^=]*)=([^\/]*)\/(.*)$/); if(!m) continue; const grantee=m[1]||'public'; if(!grantRoles.includes(grantee)) continue; const privs=m[2]; const map={X:'EXECUTE'}; for(const ch of privs.replace(/\*/g,'')){ if(map[ch]) add(`GRANT ${map[ch]} ON FUNCTION ${qid(f.schema)}.${qid(f.name)}(${f.args}) TO ${qid(grantee)};`); } } }

// publication
const pubs=await q(`select pubname,schemaname,tablename from pg_publication_tables where pubname='supabase_realtime' order by 2,3`);
for(const p of pubs){ if(isManaged(p.schemaname)) continue; add(`ALTER PUBLICATION ${qid(p.pubname)} ADD TABLE ${qid(p.schemaname)}.${qid(p.tablename)};`); }

// buckets config
const buckets=await q(`select id,name,public,file_size_limit,allowed_mime_types from storage.buckets order by name`);
for(const b of buckets){ add(`INSERT INTO storage.buckets (id,name,public,file_size_limit,allowed_mime_types) VALUES ('${b.id.replace(/'/g,"''")}','${b.name.replace(/'/g,"''")}',${b.public?'true':'false'},${b.file_size_limit==null?'NULL':b.file_size_limit},${b.allowed_mime_types==null?'NULL':`ARRAY[${b.allowed_mime_types.map(x=>"'"+x.replace(/'/g,"''")+"'").join(',')}]::text[]`}) ON CONFLICT (id) DO UPDATE SET name=EXCLUDED.name, public=EXCLUDED.public, file_size_limit=EXCLUDED.file_size_limit, allowed_mime_types=EXCLUDED.allowed_mime_types;`); }

fs.mkdirSync('docs/1v1',{recursive:true});
fs.writeFileSync('docs/1v1/_test-bootstrap.sql', out.join('\n\n')+'\n');
const doBlocks=out.filter(s=>/^\s*DO \$\$/i.test(s)).length;
let doubled=0; for(const s of out){ const parts=s.split('$$'); for(let i=1;i<parts.length;i+=2){ if(parts[i].includes("''")) doubled++; } }
console.log(JSON.stringify({ok:true,schemas,lines:out.length,bytes:Buffer.byteLength(out.join('\n\n')),doBlocks,doubledQuoteInsideDollar:doubled,deferredDefaults:deferredDefaults.length}));
