// Asserts the four label-to-subject sources agree, in picker order.
// Sources (TEXT only, no imports of app code):
//   1. src/data/courses.js            (COURSES picker labels)
//   2. SUBJECT_TO_PICKER in src/components/arena/ArenaResultHost.jsx
//   3. scripts/dev/1v1-bank-manifest.json (fallback: docs/1v1/1v1-bank-manifest.json)
//   4. _arena_course_subject mapping in scripts/migration-v120-*.sql
// Run: node scripts/dev/test-course-subjects.mjs
/* global process, console */
import fs from 'node:fs';
import path from 'node:path';
import { fileURLToPath } from 'node:url';

const root = path.resolve(path.dirname(fileURLToPath(import.meta.url)), '../..');
const PICKER_ORDER = ['Pharmacology', 'FON', 'Medsurg', 'Anatomy', 'Reproductive Health'];

let failures = 0;
function check(ok, label, detail) {
  console.log((ok ? 'PASS ' : 'FAIL ') + label + (ok ? '' : ' :: ' + detail));
  if (!ok) failures += 1;
}
const read = (rel) => fs.readFileSync(path.join(root, rel), 'utf8');
const sameMap = (a, b) => {
  const ka = Object.keys(a).sort();
  const kb = Object.keys(b).sort();
  return JSON.stringify(ka) === JSON.stringify(kb) && ka.every((k) => a[k] === b[k]);
};

// 1. courses.js picker labels
const coursesText = read('src/data/courses.js');
const coursesMatch = coursesText.match(/COURSES\s*=\s*\[([^\]]+)\]/);
const pickerLabels = coursesMatch ? [...coursesMatch[1].matchAll(/"([^"]+)"/g)].map((m) => m[1]) : [];
check(JSON.stringify(pickerLabels) === JSON.stringify(PICKER_ORDER), 'courses.js picker order', pickerLabels.join(','));

// 2. SUBJECT_TO_PICKER (subject -> label), inverted
const hostText = read('src/components/arena/ArenaResultHost.jsx');
const block = hostText.match(/SUBJECT_TO_PICKER\s*=\s*\{([\s\S]*?)\};/);
const hostMap = {};
if (block) for (const m of block[1].matchAll(/"([^"]+)"\s*:\s*"([^"]+)"/g)) hostMap[m[2]] = m[1];
check(Object.keys(hostMap).length === 5, 'ArenaResultHost SUBJECT_TO_PICKER parsed', Object.keys(hostMap).join(','));

// 3. Manifest (scripts/dev first; docs/1v1 path named in the brief does not exist)
let manifestRel = 'scripts/dev/1v1-bank-manifest.json';
if (!fs.existsSync(path.join(root, manifestRel))) manifestRel = 'docs/1v1/1v1-bank-manifest.json';
let manifestMap = {};
let manifestOrder = [];
try {
  const manifest = JSON.parse(read(manifestRel));
  manifestOrder = (manifest.courses || []).map((c) => c.label);
  for (const c of manifest.courses || []) manifestMap[c.label] = c.subject;
} catch (e) {
  check(false, 'manifest readable (' + manifestRel + ')', String(e).slice(0, 120));
}
console.log('manifest source: ' + manifestRel);

// 4. v120 mapping (lowercase label -> subject VALUES pairs)
const v120Text = read('scripts/migration-v120-arena-1v1-bank-functions.sql');
const fnStart = v120Text.indexOf('CREATE OR REPLACE FUNCTION public._arena_course_subject(');
const fnEnd = fnStart >= 0 ? v120Text.indexOf('$$;', fnStart) : -1;
const fnText = fnStart >= 0 && fnEnd > fnStart ? v120Text.slice(fnStart, fnEnd + 3) : '';
const v120Map = {};
for (const m of fnText.matchAll(/\('([^']+)',\s*'([^']+)'\)/g)) {
  const label = PICKER_ORDER.find((l) => l.toLowerCase() === m[1].toLowerCase());
  if (label) v120Map[label] = m[2];
}
check(Object.keys(v120Map).length === 5, 'v120 mapping parsed (5 pairs)', Object.keys(v120Map).join(','));

check(sameMap(hostMap, manifestMap), 'host == manifest', JSON.stringify([hostMap, manifestMap]));
check(sameMap(hostMap, v120Map), 'host == v120', JSON.stringify([hostMap, v120Map]));
check(sameMap(manifestMap, v120Map), 'manifest == v120', JSON.stringify([manifestMap, v120Map]));
const ordered = (map) => PICKER_ORDER.every((l) => typeof map[l] === 'string' && map[l].length > 0);
check(ordered(hostMap) && ordered(manifestMap) && ordered(v120Map), 'all five picker labels present in every source', '');

// 5. AF2 manifest lock: COMING_SOON_LABELS (src/lib/courseOptions.js) must
// equal the manifest "pending" labels, and COURSE_SUBJECTS (courses.js) must
// equal the manifest label->subject map. Flipping a manifest status without
// flipping the client constant fails here.
const courseOptionsText = read('src/lib/courseOptions.js');
const soonMatch = courseOptionsText.match(/COMING_SOON_LABELS\s*=\s*\[([^\]]+)\]/);
const soonLabels = soonMatch ? [...soonMatch[1].matchAll(/"([^"]+)"/g)].map((m) => m[1]) : [];
const manifestPending = [];
try {
  const manifest = JSON.parse(read(manifestRel));
  for (const c of manifest.courses || []) if (c.status === 'pending') manifestPending.push(c.label);
} catch { /* already reported above */ }
check(JSON.stringify([...soonLabels].sort()) === JSON.stringify([...manifestPending].sort()) && soonLabels.length > 0,
  'COMING_SOON_LABELS == manifest pending labels', soonLabels.join(',') + ' vs ' + manifestPending.join(','));

const subjectsBlock = coursesText.match(/COURSE_SUBJECTS\s*=\s*\{([\s\S]*?)\};/);
const coursesSubjectsMap = {};
if (subjectsBlock) for (const m of subjectsBlock[1].matchAll(/"([^"]+)"\s*:\s*"([^"]+)"/g)) coursesSubjectsMap[m[1]] = m[2];
check(sameMap(coursesSubjectsMap, manifestMap), 'courses.js COURSE_SUBJECTS == manifest', JSON.stringify([coursesSubjectsMap, manifestMap]));

console.log(failures === 0 ? 'test-course-subjects: ALL PASS' : 'test-course-subjects: ' + failures + ' FAILURE(S)');
process.exit(failures === 0 ? 0 : 1);
