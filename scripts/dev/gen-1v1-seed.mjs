#!/usr/bin/env node
import fs from 'node:fs';
import path from 'node:path';
import { fileURLToPath } from 'node:url';
import {
  LIVE_OPTION_KEYS, LIVE_SUBJECTS, normText, normKey, md5, sha256File,
  readJsonFile, detectTopArray, adaptAnatRh, adaptFon, adaptMedsurg,
  detectPharmAdapter, adaptByKind, isUnverified, validateAdapted, contentHash
} from './lib/1v1-adapters.mjs';
import { checkBankBuffer } from './validate-1v1-bank.mjs';

const __filename = fileURLToPath(import.meta.url);
const __dirname = path.dirname(__filename);
const ROOT = path.resolve(__dirname, '..', '..');
const QDIR = path.join(ROOT, 'src', 'data', 'flashcards', '1v1-questions');
const OUT_SQL = path.join(ROOT, 'scripts', 'migration-v119-1v1-seed-blitz-bank.sql');
const OUT_ROLLBACK = path.join(ROOT, 'scripts', 'rollback-v119-1v1-seed-blitz-bank.sql');
const OUT_SKIPPED = path.join(ROOT, 'docs', '1v1', 'SEED-SKIPPED.md');
const OUT_REPORT = path.join(ROOT, 'docs', '1v1', '_a5-validity.json');

const MANIFEST_PATH = path.join(__dirname, '1v1-bank-manifest.json');
const CHECK_MODE = process.argv.includes('--check');
const FIXTURE_MODE = process.argv.includes('--test-fixture');
const FIXTURE_OUT = path.join(ROOT, 'docs/1v1/_test-fixture-seed.sql');
const FIXTURE_SUBJECTS = new Set(['Anatomy & Physiology', 'Foundation of Nursing', 'Medical-Surgical Nursing']);
const KIND_BY_FILE = {
  'anat_bank_FINAL_1000_all_hard.json': 'anatRh',
  'Foundation_Tournament_Pool_500.json': 'fon',
  'medsurg_tournament_500.json': 'medsurg',
  'reproductive_health_500.json': 'anatRh',
  'pharmacology_tournament_500.json': 'pharmAuto',
};

// Manifest subjects are checked against the client-side authority, read as
// text: src/lib/arenaCourses.js does not exist in this repo, so picker
// labels come from COURSES in src/data/courses.js and the stored subject
// per label is the inverse of SUBJECT_TO_PICKER in
// src/components/arena/ArenaResultHost.jsx.
function loadManifest() {
  const manifest = JSON.parse(fs.readFileSync(MANIFEST_PATH, 'utf8'));
  const coursesText = fs.readFileSync(path.join(ROOT, 'src/data/courses.js'), 'utf8');
  const coursesMatch = coursesText.match(/COURSES\s*=\s*\[([^\]]+)\]/);
  const pickerLabels = coursesMatch ? [...coursesMatch[1].matchAll(/"([^"]+)"/g)].map((m) => m[1]) : [];
  const hostText = fs.readFileSync(path.join(ROOT, 'src/components/arena/ArenaResultHost.jsx'), 'utf8');
  const block = hostText.match(/SUBJECT_TO_PICKER\s*=\s*\{([\s\S]*?)\};/);
  const subjectByLabel = {};
  if (block) for (const m of block[1].matchAll(/"([^"]+)"\s*:\s*"([^"]+)"/g)) subjectByLabel[m[2]] = m[1];
  const fail = (msg) => { console.error('MANIFEST FAIL: ' + msg); process.exit(1); };
  if (!Array.isArray(manifest.courses) || !manifest.courses.length) fail('no courses in manifest');
  for (const c of manifest.courses) {
    if (!pickerLabels.includes(c.label)) fail('label not in COURSES: ' + c.label);
    if (subjectByLabel[c.label] !== c.subject) fail('subject mismatch for ' + c.label + ': manifest=' + c.subject + ' client=' + subjectByLabel[c.label]);
    if (!['ready', 'pending'].includes(c.status)) fail('bad status for ' + c.label + ': ' + c.status);
  }
  for (const label of pickerLabels) {
    if (!manifest.courses.some((c) => c.label === label)) fail('missing course ' + label);
  }
  return manifest.courses;
}

const FILES = loadManifest().map((c) => ({
  file: c.file,
  // Entries keep the pre-manifest picker strings the reports were built on:
  // live-parity files use their subject as picker (unchanged behaviour).
  kind: KIND_BY_FILE[c.file] || 'pharmAuto',
  picker: LIVE_SUBJECTS.has(c.subject) ? c.subject : c.label,
  expectedSubject: LIVE_SUBJECTS.has(c.subject) ? c.subject : null,
  manifestStatus: c.status,
  manifestSubject: c.subject,
  label: c.label,
}));

function sqlStr(s){ return "'" + String(s).replace(/'/g,"''") + "'"; }
function sqlDollar(s){
  let tag='q';
  if(!String(s).includes('$q$')) return `$${tag}$${s}$${tag}$`;
  let i=2;
  while(String(s).includes(`$q${i}$`)) i++;
  tag=`q${i}`;
  return `$${tag}$${s}$${tag}$`;
}
function sqlJson(obj){ return sqlStr(JSON.stringify(obj)) + '::jsonb'; }

function loadFile(entry){
  const p=path.join(QDIR, entry.file);
  const r=readJsonFile(p);
  if(!r.ok) return {entry, ok:false, reason:r.reason, err:r.err, rows:[]};
  if(entry.kind==='pharmAuto'){
    const det=detectPharmAdapter(r.json);
    if(!det.ok) return {entry, ok:false, reason:det.reason, keys:det.keys, rows:[]};
    const rows=det.rows.map(rec=>adaptByKind(det.kind, rec, entry.file));
    return {entry, ok:true, kind:det.kind, rows, topCount:det.rows.length};
  }
  const det=detectTopArray(r.json);
  if(!det.ok) return {entry, ok:false, reason:det.reason, rows:[]};
  let rows;
  if(entry.kind==='anatRh') rows=det.rows.map(rec=>adaptAnatRh(rec, entry.file));
  else if(entry.kind==='fon') rows=det.rows.map(rec=>adaptFon(rec, entry.file));
  else if(entry.kind==='medsurg') rows=det.rows.map(rec=>adaptMedsurg(rec, entry.file));
  else throw new Error('bad kind');
  return {entry, ok:true, kind:entry.kind, rows, topCount:det.rows.length};
}

function decideSubject(entry, rows){
  if(entry.expectedSubject) return {subject:entry.expectedSubject, status: LIVE_SUBJECTS.has(entry.expectedSubject)?'live':'new', reason:null};
  const counts=new Map();
  for(const r of rows){ const s=normText(r.subject); if(!s) continue; counts.set(s,(counts.get(s)||0)+1); }
  const arr=[...counts.entries()].sort((a,b)=>b[1]-a[1]||a[0].localeCompare(b[0]));
  if(arr.length===0) return {subject:entry.picker, status:'blocked', reason:'NO_COURSE_FIELD'};
  return {subject:arr[0][0], status: LIVE_SUBJECTS.has(arr[0][0])?'live':'new', reason:null, courseCounts:Object.fromEntries(arr)};
}

const LIVE_COUNTS = { 'Anatomy & Physiology': 1000, 'Foundation of Nursing': 500, 'Medical-Surgical Nursing': 500 };

function makeId(sourceId, sourceFile, idx){
  const base = sourceId!=null && String(sourceId).trim() ? String(sourceId).trim() : md5(sourceFile+':'+idx);
  return 'v119:' + base;
}

function explanationSql(exp){
  if(exp==null) return 'NULL::jsonb';
  try { return sqlJson(JSON.parse(exp)); } catch { return sqlJson(exp); }
}

function build(){
  function loadEntry(entry){
    if (entry.manifestStatus === 'pending') {
      if (!CHECK_MODE) console.log('SKIPPED (pending): ' + entry.label);
      return { entry, ok: false, reason: 'ALL_ZERO_BYTES', rows: [] };
    }
    const buf = fs.readFileSync(path.join(QDIR, entry.file));
    const chk = checkBankBuffer(buf);
    const fail = (why) => { console.error('CHECK FAIL: ' + entry.file + ' (' + entry.label + '): ' + why); process.exit(1); };
    if (chk.nulBytes > 0) fail('NUL_BYTES:' + chk.nulBytes);
    if (!chk.strictUtf8) fail('NOT_STRICT_UTF8');
    if (!chk.parses) fail('JSON_PARSE_FAIL');
    if (chk.mojibake.total > 0) fail('MOJIBAKE:' + chk.mojibake.total);
    const loaded = loadFile(entry);
    if (loaded.ok && loaded.rows.length < 40) fail('QUESTION_COUNT<40:' + loaded.rows.length);
    return loaded;
  }
  const loaded=FILES.map(loadEntry);
  const skipped=[];
  const seedRows=[];
  const fixtureRows=[];
  const perFile=[];
  const mapping=[];
  const seenHash=new Set();
  const seededFiles=new Set();

  for(const L of loaded){
    if(!L.ok){
      skipped.push({file:L.entry.file, reason:L.reason, detail:L.err||L.keys||null});
      perFile.push({file:L.entry.file, status:'BLOCKED', reason:L.reason, total:0, valid:0, invalid:0, unverified:0, dedup:0, reasons:{}});
      mapping.push({picker:L.entry.picker, subject:L.entry.picker, status:'UNCONFIRMED until the file is restored; the generator re-derives it from the file\'s course field', rows_live:0, rows_to_insert:0, note:L.reason});
      continue;
    }
    const subjInfo=decideSubject(L.entry, L.rows);
    const subject=subjInfo.subject;
    const live=LIVE_SUBJECTS.has(subject);
    let valid=0, invalid=0, unverified=0, dedup=0; const reasons={};
    const fileSeed=[];
    for(let i=0;i<L.rows.length;i++){
      const a=L.rows[i];
      a.subject=subject;
      if(isUnverified(a.verify_flag)){ unverified++; reasons.UNVERIFIED=(reasons.UNVERIFIED||0)+1; continue; }
      const v=validateAdapted(a);
      if(!v.ok){ invalid++; for(const r of v.reasons) reasons[r]=(reasons[r]||0)+1; continue; }
      const ch=contentHash(a);
      if(seenHash.has(ch)){ dedup++; reasons.IN_RUN_DEDUP=(reasons.IN_RUN_DEDUP||0)+1; continue; }
      seenHash.add(ch);
      valid++;
      if(!live){
        fileSeed.push({ ...a, id: makeId(a.source_id, L.entry.file, i), content_hash: ch });
      } else if (FIXTURE_SUBJECTS.has(subject)) {
        // Fixture ids are file-namespaced (AE5): v119:<number> collides across
        // FON/Medsurg files (both number rows 1..500), which ON CONFLICT would
        // silently drop the second file's rows. Default-mode ids untouched.
        const fidBase = a.source_id != null && String(a.source_id).trim() ? String(a.source_id).trim() : md5(L.entry.file + ':' + i);
        fixtureRows.push({ ...a, id: 'v119f:' + L.entry.file.replace(/\.json$/, '') + ':' + fidBase, content_hash: ch });
      }
    }
    perFile.push({file:L.entry.file, status: live?'LIVE_PARITY_ONLY':(subjInfo.status==='new'?'SEED':'BLOCKED'), subject, total:L.rows.length, valid, invalid, unverified, dedup, reasons, courseCounts:subjInfo.courseCounts||null});
    mapping.push({picker:L.entry.picker, subject, status: live?'live':(subjInfo.status==='new'?'new':'blocked'), rows_live: live?(LIVE_COUNTS[subject] ?? 0):0, rows_to_insert: live?0:fileSeed.length, note:subjInfo.reason||null});
    if(!live && fileSeed.length>0){ seedRows.push(...fileSeed); seededFiles.add(L.entry.file); }
    if(!live && fileSeed.length>0 && fileSeed.length < 40){ console.error('S2 STOP', subject, fileSeed.length); process.exit(2); }
  }

  const bySubject={}; for(const r of seedRows){ bySubject[r.subject]=(bySubject[r.subject]||0)+1; }

  if (FIXTURE_MODE) {
    // TEST-only fixture (S1): Anatomy/FON/Medsurg rows for a TEST project with
    // no copied data. Same columns, ids and dedupe SQL as v119. RH comes from
    // v119 itself; Pharmacology stays pending with 0 rows.
    const destResolved = path.resolve(FIXTURE_OUT);
    if (destResolved.split(path.sep).includes('migrations')) {
      console.error('FIXTURE FAIL: refusing to write fixture seed under a migrations folder: ' + destResolved);
      process.exit(1);
    }
    if (CHECK_MODE) {
      for (const p of perFile) {
        const entry = FILES.find((f) => f.file === p.file);
        const dropped = (p.invalid || 0) + (p.unverified || 0) + (p.dedup || 0);
        if (entry && entry.manifestStatus === 'pending') {
          console.log('SKIPPED (pending): ' + entry.label + ' | ' + p.file + ' | questions=0 | would-seed=0 | dropped=0');
        } else {
          const seeded = fixtureRows.filter((r) => r.source_file === p.file).length;
          console.log((entry ? entry.label : p.file) + ' | ' + p.file + ' | questions=' + p.total + ' | would-seed=' + seeded + ' | dropped=' + dropped);
        }
      }
      console.log('check-ok: fixture mode, manifest valid, ready files pass buffer checks, nothing written');
      return;
    }
    const flines = [
      '-- TEST ONLY. Never apply to LIVE.',
      '-- Fixture seed for Anatomy / FON / Medsurg on TEST, generated by scripts/dev/gen-1v1-seed.mjs --test-fixture.',
      '-- Same columns as v119. Dedupe: NOT EXISTS (source, content_hash); ON CONFLICT (id) DO NOTHING. (content_hash, not v119 md5(text): FON has 3 duplicate texts with different options that v119 text-dedupe would drop.)',
      '-- Reproductive Health comes from v119; Pharmacology is pending (0 rows).',
      'BEGIN;',
      '',
    ];
    const fchunks = []; let fcur = []; let fbytes = 0; const FMAX = 900000;
    const rowStatements = [];
    for (const r of fixtureRows) {
      const row = `(${sqlStr(r.id)}, ${sqlDollar(r.question_text)}, ${sqlJson(r.options)}, ${sqlStr(r.correct_answer)}, ${explanationSql(r.explanation)}, ${sqlStr(r.subject)}, ${r.topic?sqlStr(r.topic):'NULL'}, ${r.difficulty?sqlStr(r.difficulty):'NULL'}, ${r.cognitive_level?sqlStr(r.cognitive_level):'NULL'}, ${r.category?sqlStr(r.category):'NULL'}, ${sqlStr(r.source_file)}, ${sqlStr(r.content_hash)})`;
      rowStatements.push(`INSERT INTO public.blitz_duel_questions (id, question_text, options, correct_answer, explanation, subject, topic, difficulty, cognitive_level, category, source, content_hash) SELECT v.id, v.question_text, v.options, v.correct_answer, v.explanation, v.subject, v.topic, v.difficulty, v.cognitive_level, v.category, v.source, v.content_hash FROM (VALUES ${row}) AS v(id, question_text, options, correct_answer, explanation, subject, topic, difficulty, cognitive_level, category, source, content_hash) WHERE NOT EXISTS (SELECT 1 FROM public.blitz_duel_questions q WHERE q.source = v.source AND q.content_hash = v.content_hash) ON CONFLICT (id) DO NOTHING;`);
      const bytes = Buffer.byteLength(row, 'utf8');
      if (fbytes + bytes > FMAX && fcur.length) { fchunks.push(fcur); fcur = []; fbytes = 0; }
      fcur.push(row); fbytes += bytes;
    }
    if (fcur.length) fchunks.push(fcur);
    fchunks.forEach((chunk, i) => {
      flines.push(`-- part ${i + 1}/${fchunks.length}`);
      flines.push('INSERT INTO public.blitz_duel_questions');
      flines.push('  (id, question_text, options, correct_answer, explanation, subject, topic, difficulty, cognitive_level, category, source, content_hash)');
      flines.push('SELECT v.id, v.question_text, v.options, v.correct_answer, v.explanation, v.subject, v.topic, v.difficulty, v.cognitive_level, v.category, v.source, v.content_hash');
      flines.push('FROM (VALUES');
      flines.push(chunk.join(',\n'));
      flines.push(') AS v(id, question_text, options, correct_answer, explanation, subject, topic, difficulty, cognitive_level, category, source, content_hash)');
      flines.push('WHERE NOT EXISTS (');
      flines.push('  SELECT 1 FROM public.blitz_duel_questions q');
      flines.push('  WHERE q.source = v.source AND q.content_hash = v.content_hash');
      flines.push(')');
      flines.push('ON CONFLICT (id) DO NOTHING;');
      flines.push('');
    });
    flines.push('COMMIT;');
    const sqlText = flines.join('\n') + '\n';
    // Refuse to emit anything referencing the LIVE project ref (value never printed).
    try {
      const envText = fs.readFileSync(path.join(ROOT, '.env'), 'utf8');
      const urlLine = envText.split('\n').find((l) => l.startsWith('VITE_SUPABASE_URL='));
      const ref = urlLine ? (urlLine.split('=')[1].trim().match(/https?:\/\/([^.]+)\./) || [])[1] : null;
      if (ref && sqlText.includes(ref)) { console.error('FIXTURE FAIL: generated SQL references the configured project ref; refusing to write'); process.exit(1); }
    } catch { /* no .env readable: nothing to compare against */ }
    fs.writeFileSync(FIXTURE_OUT, sqlText, 'utf8');
    const FIXTURE_STMTS_OUT = path.join(ROOT, 'docs/1v1/_test-fixture-stmts.json');
    fs.writeFileSync(FIXTURE_STMTS_OUT, JSON.stringify(rowStatements), 'utf8');
    console.log(JSON.stringify({ fixtureRows: fixtureRows.length, out: 'docs/1v1/_test-fixture-seed.sql', stmtsOut: 'docs/1v1/_test-fixture-stmts.json', stmts: rowStatements.length, hash: sha256File(FIXTURE_OUT) }));
    return;
  }
  const header=[
    '-- migration-v119-1v1-seed-blitz-bank.sql',
    '-- Stage A / Q2: seed 1v1 question bank into public.blitz_duel_questions',
    '-- Source: src/data/flashcards/1v1-questions (adapters in scripts/dev/lib/1v1-adapters.mjs)',
    '-- SELECT-only preflight required before apply. DO NOT RUN without explicit approval.',
    '--',
    '-- Expected inserts by course:',
    ...Object.entries(bySubject).sort().map(([s,n])=>`--   ${s} = ${n}`),
    `--   Pharmacology = 0 until pharmacology_tournament_500.json is restored/valid`,
    '--',
    '-- Existing live subjects receive 0 inserts: Anatomy & Physiology, Foundation of Nursing, Medical-Surgical Nursing.',
    '-- Blitz Duel random pool impact accepted (new subjects mix in; no blitz_duel_* code change).',
    '-- Idempotent: NOT EXISTS on (source, md5(normalized question_text)); ON CONFLICT (id) DO NOTHING.',
    '-- Rollback: scripts/rollback-v119-1v1-seed-blitz-bank.sql (deletes only id LIKE \'v119:%\' and source in seeded files).',
    'BEGIN;'
  ];

  const chunks=[]; let cur=[]; let curBytes=0; const MAX=900000;
  for(const r of seedRows){
    const row = `(${sqlStr(r.id)}, ${sqlDollar(r.question_text)}, ${sqlJson(r.options)}, ${sqlStr(r.correct_answer)}, ${explanationSql(r.explanation)}, ${sqlStr(r.subject)}, ${r.topic?sqlStr(r.topic):'NULL'}, ${r.difficulty?sqlStr(r.difficulty):'NULL'}, ${r.cognitive_level?sqlStr(r.cognitive_level):'NULL'}, ${r.category?sqlStr(r.category):'NULL'}, ${sqlStr(r.source_file)}, ${sqlStr(r.content_hash)})`;
    const bytes=Buffer.byteLength(row,'utf8');
    if(curBytes+bytes>MAX && cur.length){ chunks.push(cur); cur=[]; curBytes=0; }
    cur.push(row); curBytes+=bytes;
  }
  if(cur.length) chunks.push(cur);

  const lines=[...header,''];
  chunks.forEach((chunk,i)=>{
    lines.push(`-- part ${i+1}/${chunks.length}`);
    lines.push('INSERT INTO public.blitz_duel_questions');
    lines.push('  (id, question_text, options, correct_answer, explanation, subject, topic, difficulty, cognitive_level, category, source, content_hash)');
    lines.push('SELECT v.id, v.question_text, v.options, v.correct_answer, v.explanation, v.subject, v.topic, v.difficulty, v.cognitive_level, v.category, v.source, v.content_hash');
    lines.push('FROM (VALUES');
    lines.push(chunk.join(',\n'));
    lines.push(') AS v(id, question_text, options, correct_answer, explanation, subject, topic, difficulty, cognitive_level, category, source, content_hash)');
    lines.push('WHERE NOT EXISTS (');
    lines.push('  SELECT 1 FROM public.blitz_duel_questions q');
    lines.push('  WHERE q.source = v.source');
    lines.push("    AND md5(regexp_replace(lower(trim(q.question_text)), E'\\\\s+', ' ', 'g')) = md5(regexp_replace(lower(trim(v.question_text)), E'\\\\s+', ' ', 'g'))");
    lines.push(')');
    lines.push('ON CONFLICT (id) DO NOTHING;');
    lines.push('');
  });
  if(seedRows.length===0){ lines.push('-- No seedable new-subject rows (blocked/missing). No inserts emitted.',''); }
  // A8: read-only parity SELECT for already-live subjects (no inserts).
  lines.push('-- A8 read-only parity SELECTs for already-live subjects (no inserts).');
  for(const s of [...LIVE_SUBJECTS].sort()){
    lines.push(`SELECT ${sqlStr(s)}::text AS subject, source, count(*)::int AS rows_live FROM public.blitz_duel_questions WHERE subject = ${sqlStr(s)} GROUP BY source ORDER BY source;`);
  }
  lines.push('');
  // A9 preflight proof (read-only): no existing id uses the v119: prefix.
  lines.push("SELECT count(*)::int AS v119_prefix_count FROM public.blitz_duel_questions WHERE id LIKE 'v119:%';");
  lines.push('');
  lines.push('COMMIT;');
  if (CHECK_MODE) {
    for (const p of perFile) {
      const entry = FILES.find((f) => f.file === p.file);
      const dropped = (p.invalid || 0) + (p.unverified || 0) + (p.dedup || 0);
      if (entry && entry.manifestStatus === 'pending') {
        console.log('SKIPPED (pending): ' + entry.label + ' | ' + p.file + ' | questions=0 | dropped=0 | would-seed=0');
      } else {
        const seeded = seedRows.filter((r) => r.source_file === p.file).length;
        console.log((entry ? entry.label : p.file) + ' | ' + p.file + ' | questions=' + p.total + ' | dropped=' + dropped + ' | would-seed=' + seeded);
      }
    }
    console.log('check-ok: manifest valid, ready files pass buffer checks, nothing written');
    return;
  }
  fs.writeFileSync(OUT_SQL, lines.join('\n')+'\n');

  const rb=[
    '-- rollback-v119-1v1-seed-blitz-bank.sql',
    '-- Deletes only rows inserted by migration-v119 (id prefix v119: and seeded source files).',
    '-- SELECT-only preflight required before apply. DO NOT RUN without explicit approval.',
    'BEGIN;',
    `DELETE FROM public.blitz_duel_questions WHERE id LIKE 'v119:%' AND source IN (${[...seededFiles].sort().map(sqlStr).join(', ') || "''"});`,
    'COMMIT;',
    ''
  ].join('\n');
  fs.writeFileSync(OUT_ROLLBACK, rb);

  const skippedMd=['# SEED-SKIPPED','','## Blocked / skipped files',''];
  for(const s of skipped) skippedMd.push(`- ${s.file}: ${s.reason}${s.detail?` (${JSON.stringify(s.detail).slice(0,120)})`:''}`);
  skippedMd.push('','## Per-file validity','');
  skippedMd.push('| file | status | subject | total | valid | invalid | unverified | in-run-dedup | reasons |');
  skippedMd.push('|---|---|---:|---:|---:|---:|---:|---:|---|');
  for(const p of perFile) skippedMd.push(`| ${p.file} | ${p.status} | ${p.subject||''} | ${p.total} | ${p.valid} | ${p.invalid} | ${p.unverified||0} | ${p.dedup||0} | ${Object.entries(p.reasons||{}).map(([k,v])=>k+':'+v).join(', ')} |`);
  skippedMd.push('','## Mapping','');
  skippedMd.push('| picker | subject string | status | rows live | rows to insert | note |');
  skippedMd.push('|---|---|---|---:|---:|---|');
  for(const m of mapping) skippedMd.push(`| ${m.picker} | ${m.subject} | ${m.status} | ${m.rows_live} | ${m.rows_to_insert} | ${m.note||''} |`);
  skippedMd.push('','## Notes','- verify_flag: any non-empty/non-false/non-zero value treated as unverified unless explicitly whitelisted; excluded rows counted above.','- Pharmacology excluded until file is restored/readable and schema auto-detected.','');
  fs.writeFileSync(OUT_SKIPPED, skippedMd.join('\n'));

  fs.writeFileSync(OUT_REPORT, JSON.stringify({perFile,mapping,bySubject,seedRows:seedRows.length,seededFiles:[...seededFiles]},null,2));
  console.log(JSON.stringify({seedRows:seedRows.length,bySubject,seededFiles:[...seededFiles],hash:sha256File(OUT_SQL)}));
}

build();
