// Read-only validator for the 1v1 question bank folder.
// Run from the repo root:  node scripts/dev/validate-1v1-bank.mjs
// Reads every file in src/data/flashcards/1v1-questions as a raw Buffer and
// writes docs/1v1/_bank-report.json (counts and indices only, no question
// text). Survives an all-NUL file without crashing. ASCII-only output.
/* global process, console */
import fs from 'node:fs';
import path from 'node:path';
import crypto from 'node:crypto';
import { fileURLToPath } from 'node:url';

const root = path.resolve(path.dirname(fileURLToPath(import.meta.url)), '../..');
const folder = path.join(root, 'src/data/flashcards/1v1-questions');
const outPath = path.join(root, 'docs/1v1/_bank-report.json');

const normText = (s) => String(s ?? '').replace(/\r\n/g, '\n').replace(/[ \t]+/g, ' ').trim();
const normKey = (s) => normText(s).toLowerCase().replace(/[^a-z0-9]+/g, ' ').trim();
const sha12 = (s) => crypto.createHash('sha256').update(s).digest('hex').slice(0, 12);

const TEXT_FIELDS = ['question', 'stem', 'question_text', 'text'];
const CORRECT_FIELDS = ['correct_answer', 'correct', 'answer'];
const EXPLANATION_FIELDS = ['explanation', 'rationale'];
const OPTION_KEYS = ['A', 'B', 'C', 'D', 'E'];

function firstField(row, fields) {
  for (const f of fields) {
    if (row && typeof row === 'object' && row[f] !== undefined && row[f] !== null) return row[f];
  }
  return undefined;
}

function optionsList(row) {
  const o = row ? row.options : undefined;
  if (Array.isArray(o)) return o.map((v) => (v == null ? '' : String(v)));
  if (o && typeof o === 'object') {
    const keys = Object.keys(o).sort();
    // ABCD-shaped objects keep letter order; other objects use sorted keys.
    const letters = OPTION_KEYS.filter((k) => k in o);
    const use = letters.length === keys.length && letters.length ? letters : keys;
    return use.map((k) => (o[k] == null ? '' : String(o[k])));
  }
  return null;
}

function correctResolves(row, opts) {
  const raw = firstField(row, CORRECT_FIELDS);
  if (raw === undefined || (typeof raw === 'string' && !normText(raw))) return { present: false, resolves: false };
  if (!opts || !opts.length) return { present: true, resolves: false };
  const s = normText(String(raw));
  // Single letter A-E (or A-D in these banks) selecting an option.
  if (/^[A-E]$/.test(s)) {
    const idx = OPTION_KEYS.indexOf(s);
    return { present: true, resolves: idx >= 0 && idx < opts.length && normText(opts[idx]) !== '' };
  }
  // Numeric 1-based index.
  if (/^[1-9]\d*$/.test(s)) {
    const idx = Number(s) - 1;
    return { present: true, resolves: idx >= 0 && idx < opts.length && normText(opts[idx]) !== '' };
  }
  // Text match against a unique option. Try the full text first (an
  // option may itself start with a letter pattern, e.g. "A-delta ..."),
  // then a "C) text" style letter prefix.
  const hitsFor = (t) => opts.filter((o) => normKey(o) === t && t !== '');
  const full = hitsFor(normKey(s));
  if (full.length === 1) return { present: true, resolves: true };
  const hits = hitsFor(normKey(s.replace(/^[A-E]\s*[).:-]\s*/, '')));
  return { present: true, resolves: hits.length === 1 };
}

const MOJIBAKE_MARKERS = ['\uFFFD', '\u00e2\u20ac\u2122', '\u00e2\u20ac\u0153', '\u00e2\u20ac', '\u00e2\u20ac\u201c', '\u00e2\u20ac\u201d', '\u00c3\u00a9', '\u00c3\u00a8', '\u00c3', '\u00c2\u00b7'];

function countMojibake(text) {
  const counts = {};
  let total = 0;
  for (const m of MOJIBAKE_MARKERS) {
    let n = 0;
    let i = 0;
    while (true) {
      const j = text.indexOf(m, i);
      if (j < 0) break;
      n += 1;
      i = j + m.length;
    }
    if (n > 0) { counts[m] = n; total += n; }
  }
  // Generic cp1252-style sequences: U+00E2 followed by U+0080..U+00BF.
  let generic = 0;
  for (let i = 0; i + 1 < text.length; i += 1) {
    const a = text.charCodeAt(i);
    const b = text.charCodeAt(i + 1);
    if (a === 0xe2 && b >= 0x80 && b <= 0xbf) generic += 1;
  }
  return { total, byMarker: counts, genericAHash: generic };
}

// Shared buffer-level checks, exported so scripts/dev/gen-1v1-seed.mjs
// runs exactly the same checks (single source of truth, no copy).
export function checkBankBuffer(buf) {
  const strictDecoder = new TextDecoder('utf-8', { fatal: true });
  let nulBytes = 0;
  for (const b of buf) if (b === 0) nulBytes += 1;
  let bom = 'none';
  if (buf.length >= 3 && buf[0] === 0xef && buf[1] === 0xbb && buf[2] === 0xbf) bom = 'utf8';
  else if (buf.length >= 2 && buf[0] === 0xff && buf[1] === 0xfe) bom = 'utf16-le';
  else if (buf.length >= 2 && buf[0] === 0xfe && buf[1] === 0xff) bom = 'utf16-be';
  let strictUtf8 = true;
  let text = null;
  try { text = strictDecoder.decode(buf); } catch { strictUtf8 = false; }
  let parses = false;
  let json = null;
  if (text !== null) {
    try { json = JSON.parse(text.replace(/^\uFEFF/, '')); parses = true; } catch { parses = false; }
  }
  const mojibake = text !== null ? countMojibake(text) : { total: 0, byMarker: {}, genericAHash: 0 };
  return { size: buf.length, nulBytes, bom, strictUtf8, text, parses, json, mojibake };
}

function main() {
const files = fs.readdirSync(folder).filter((n) => fs.statSync(path.join(folder, n)).isFile()).sort();

const reportFiles = [];
const crossFile = new Map(); // normKey -> [{file, index}]

for (const name of files) {
  const filePath = path.join(folder, name);
  const buf = fs.readFileSync(filePath);
  const checked = checkBankBuffer(buf);
  const nulCount = checked.nulBytes;
  const bom = checked.bom;
  const strictUtf8 = checked.strictUtf8;
  const text = checked.text;
  const parses = checked.parses;
  const json = checked.json;

  let shape = 'unparseable';
  let rows = [];
  if (parses) {
    if (Array.isArray(json)) { shape = 'array'; rows = json; }
    else if (json && Array.isArray(json.questions)) { shape = 'object.questions'; rows = json.questions; }
    else if (json && Array.isArray(json.data)) { shape = 'object.data'; rows = json.data; }
    else shape = 'object.other';
  }

  const fieldSet = new Set();
  const subjects = {};
  const optionCountDist = {};
  let textPresent = 0;
  let correctPresent = 0;
  let correctResolvesCount = 0;
  let explanationPresent = 0;
  const missingTextIdx = [];
  const correctUnresolvedIdx = [];
  const missingExplanationIdx = [];
  const emptyOptionIdx = [];
  const duplicateOptionIdx = [];
  const normSeen = new Map(); // normKey -> [indices]

  rows.forEach((row, idx) => {
    if (!row || typeof row !== 'object') return;
    for (const k of Object.keys(row)) fieldSet.add(k);
    const subjVal = row.subject !== undefined ? row.subject : row.course;
    if (subjVal !== undefined && subjVal !== null && String(subjVal) !== '') {
      const key = String(subjVal);
      subjects[key] = (subjects[key] || 0) + 1;
    }
    const qRaw = firstField(row, TEXT_FIELDS);
    const qText = typeof qRaw === 'string' ? normText(qRaw) : '';
    if (qText) {
      textPresent += 1;
      const nk = normKey(qText);
      if (!normSeen.has(nk)) normSeen.set(nk, []);
      normSeen.get(nk).push(idx);
      if (!crossFile.has(nk)) crossFile.set(nk, []);
      crossFile.get(nk).push({ file: name, index: idx });
    } else {
      missingTextIdx.push(idx);
    }

    const opts = optionsList(row);
    const optCount = opts ? opts.length : 0;
    optionCountDist[String(optCount)] = (optionCountDist[String(optCount)] || 0) + 1;
    if (!opts || opts.some((o) => normText(o) === '')) emptyOptionIdx.push(idx);
    if (opts) {
      const seen = new Set();
      let dup = false;
      for (const o of opts) {
        const k = normKey(o);
        if (!k) continue;
        if (seen.has(k)) dup = true;
        seen.add(k);
      }
      if (dup) duplicateOptionIdx.push(idx);
    }

    const corr = correctResolves(row, opts);
    if (corr.present) correctPresent += 1;
    if (corr.resolves) correctResolvesCount += 1;
    else correctUnresolvedIdx.push(idx);

    const expl = firstField(row, EXPLANATION_FIELDS);
    const hasExpl = Array.isArray(expl) ? expl.some((x) => normText(String(x))) : expl !== undefined && normText(String(expl)) !== '';
    if (hasExpl) explanationPresent += 1;
    else missingExplanationIdx.push(idx);
  });

  const dupGroups = [...normSeen.entries()].filter(([, v]) => v.length > 1);
  const dupExtra = dupGroups.reduce((n, [, v]) => n + (v.length - 1), 0);
  const mojibake = text !== null ? countMojibake(text) : { total: 0, byMarker: {}, genericAHash: 0 };

  const problems = [];
  if (nulCount > 0) problems.push('NUL_BYTES:' + nulCount);
  if (bom !== 'none') problems.push('BOM:' + bom);
  if (!strictUtf8) problems.push('NOT_STRICT_UTF8');
  if (!parses) problems.push('JSON_PARSE_FAIL');
  if (missingTextIdx.length) problems.push('MISSING_TEXT:' + missingTextIdx.length);
  if (correctUnresolvedIdx.length) problems.push('CORRECT_UNRESOLVED:' + correctUnresolvedIdx.length);
  if (missingExplanationIdx.length) problems.push('MISSING_EXPLANATION:' + missingExplanationIdx.length);
  if (emptyOptionIdx.length) problems.push('EMPTY_OPTIONS:' + emptyOptionIdx.length);
  if (duplicateOptionIdx.length) problems.push('DUPLICATE_OPTIONS:' + duplicateOptionIdx.length);
  if (dupGroups.length) problems.push('DUPLICATE_TEXT_WITHIN:' + dupExtra);
  if (mojibake.total > 0) problems.push('MOJIBAKE:' + mojibake.total);

  reportFiles.push({
    file: name,
    size: buf.length,
    nulBytes: nulCount,
    bom,
    strictUtf8,
    parses,
    shape,
    questionCount: rows.length,
    fieldNames: [...fieldSet].sort(),
    subjects,
    optionCountDistribution: optionCountDist,
    textPresent,
    correctPresent,
    correctResolves: correctResolvesCount,
    explanationPresent,
    missingTextIndices: missingTextIdx,
    correctUnresolvedIndices: correctUnresolvedIdx,
    missingExplanationIndices: missingExplanationIdx,
    emptyOptionIndices: emptyOptionIdx,
    duplicateOptionIndices: duplicateOptionIdx,
    duplicateTextWithin: {
      groups: dupGroups.length,
      extraCopies: dupExtra,
      groupHashes: dupGroups.map(([k, v]) => ({ hash: sha12(k), indices: v })).slice(0, 50),
    },
    mojibake,
    problems,
  });
}

const crossDups = [...crossFile.entries()]
  .filter(([, occ]) => new Set(occ.map((o) => o.file)).size > 1)
  .map(([k, occ]) => ({ hash: sha12(k), occurrences: occ }))
  .sort((a, b) => a.hash.localeCompare(b.hash));

const report = {
  folder: 'src/data/flashcards/1v1-questions',
  generatedBy: 'scripts/dev/validate-1v1-bank.mjs (counts and indices only; no question text)',
  fileCount: reportFiles.length,
  totalQuestions: reportFiles.reduce((n, f) => n + f.questionCount, 0),
  crossFileDuplicateGroups: crossDups.length,
  crossFileDuplicates: crossDups,
  files: reportFiles,
};

function toAscii(s) {
  return s.replace(/[^\x00-\x7F]/g, (ch) => '\\u' + ch.charCodeAt(0).toString(16).padStart(4, '0'));
}

fs.writeFileSync(outPath, toAscii(JSON.stringify(report, null, 2)) + '\n', 'utf8');

for (const f of reportFiles) {
  console.log(
    f.file + ' | size=' + f.size + ' nul=' + f.nulBytes + ' bom=' + f.bom + ' utf8=' + f.strictUtf8 +
    ' parses=' + f.parses + ' shape=' + f.shape + ' questions=' + f.questionCount +
    ' problems=[' + f.problems.join('; ') + ']'
  );
}
console.log('totalQuestions=' + report.totalQuestions + ' crossFileDuplicateGroups=' + crossDups.length);
console.log('wrote ' + path.relative(root, outPath));
}

const invokedDirectly = process.argv[1] && import.meta.url === new URL('file:///' + process.argv[1].replaceAll('\\', '/')).href;
if (invokedDirectly) main();
