import fs from 'fs';
const sql=fs.readFileSync('docs/1v1/_test-bootstrap.sql','utf8');
const stmts=[];let buf=[];let dollarTag=null;
for(const line of sql.split(/\r?\n/)){buf.push(line);const re=/\$[A-Za-z_][A-Za-z0-9_]*\$|\$\$/g;let m;while((m=re.exec(line))){const tag=m[0];if(dollarTag===null)dollarTag=tag;else if(tag===dollarTag)dollarTag=null;}if(dollarTag===null&&line.trim().endsWith(';')){stmts.push(buf.join('\n').trim());buf=[];}}
if(buf.join('').trim())stmts.push(buf.join('\n').trim());
const filtered=stmts.filter(s=>{const t=s.trim(); if(t.startsWith('--')) return false; if(/^CREATE SCHEMA "public";?$/i.test(t)) return false; return true;});
fs.writeFileSync('docs/1v1/_test-bootstrap-stmts.json',JSON.stringify(filtered));
const chunks=[];for(let i=0;i<filtered.length;){let chunk=[];let bytes=0;while(i<filtered.length&&chunk.length<100){const s=filtered[i];const b=Buffer.byteLength(s,'utf8');if(chunk.length>0&&bytes+b>280000)break;chunk.push(s);bytes+=b;i++;}chunks.push(chunk);}
console.log(JSON.stringify({stmts:filtered.length,chunks:chunks.length,hasAchIdx:filtered.some(s=>/achievements_key_key/.test(s)&&s.startsWith('CREATE UNIQUE INDEX'))}));
