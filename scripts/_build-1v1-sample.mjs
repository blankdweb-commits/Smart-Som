// Phase 1B builder: normalizes the 5 banks in src/data/flashcards/1v1-questions/
// into one compact array and injects it into polynurse-1v1-sample.html between
// /*DATA*/ markers. Regenerable — run again after restoring/refilling a bank.
import fs from "node:fs";
import path from "node:path";
import { fileURLToPath } from "node:url";

const here = path.dirname(fileURLToPath(import.meta.url));
const root = path.resolve(here, "..");
const BANKS_DIR = path.join(root, "src", "data", "flashcards", "1v1-questions");
const TARGET = path.join(root, "polynurse-1v1-sample.html");

const SCHOOLS = [
  { key: "anat", file: "anat_bank_FINAL_1000_all_hard.json", name: "Anatomy & Physiology", expect: 1000 },
  { key: "foundation", file: "Foundation_Tournament_Pool_500.json", name: "Foundation of Nursing", expect: 500 },
  { key: "medsurg", file: "medsurg_tournament_500.json", name: "Medical-Surgical", expect: 500 },
  { key: "pharmacology", file: "pharmacology_tournament_500.json", name: "Pharmacology", expect: 500 },
  { key: "reproductive", file: "reproductive_health_500.json", name: "Reproductive Health", expect: 500 },
];

function isRealFile(file) {
  if (!fs.existsSync(file)) return { ok: false, why: "missing" };
  const buf = fs.readFileSync(file);
  if (buf.length === 0) return { ok: false, why: "empty" };
  let nonzero = 0;
  for (const b of buf) { if (b !== 0) { nonzero++; if (nonzero > 100) break; } }
  if (nonzero === 0) return { ok: false, why: "zeroed" };
  return { ok: true };
}

function letterOf(correct, opts) {
  if (typeof correct !== "string") return -1;
  const m = correct.match(/^\s*([A-D])/i); // "C" or "C) full text..."
  if (!m) return -1;
  const idx = m[1].toUpperCase().charCodeAt(0) - 65;
  return idx >= 0 && idx < opts.length ? idx : -1;
}

function normalizeOne(course, raw, excludedNumbers) {
  const stem = raw.question ?? raw.stem;
  const opts = Object.values(raw.options ?? {});
  if (typeof stem !== "string" || opts.length !== 4 || opts.some((o) => typeof o !== "string" || !o.trim())) return null;
  let idx = -1;
  if (typeof raw.correct_answer === "string") idx = opts.findIndex((o) => o === raw.correct_answer);
  if (idx === -1 && typeof raw.correct_text === "string") idx = opts.findIndex((o) => o === raw.correct_text);
  if (idx === -1) idx = letterOf(raw.correct ?? raw.correct_answer, opts);
  if (idx === -1) return null;
  if (typeof raw.number === "number" && excludedNumbers?.has(raw.number)) return null;
  return { q: stem, o: opts, a: idx, c: course };
}

const courseData = [];
const report = [];

for (const school of SCHOOLS) {
  const file = path.join(BANKS_DIR, school.file);
  const check = isRealFile(file);
  if (!check.ok) {
    report.push(`${school.key}: UNAVAILABLE (${check.why})`);
    courseData.push({ key: school.key, name: school.name, qs: [] });
    continue;
  }
  const json = JSON.parse(fs.readFileSync(file, "utf8"));
  const list = Array.isArray(json) ? json : json.questions;
  const excluded = new Set(
    (Array.isArray(json) ? [] : json.verify_before_use ?? []).map((v) => v.question_number),
  );
  const qs = [];
  const seen = new Set();
  for (const raw of Array.isArray(list) ? list : []) {
    const norm = normalizeOne(school.name, raw, excluded);
    if (!norm) continue;
    const key = norm.q.slice(0, 120);
    if (seen.has(key)) continue;
    seen.add(key);
    qs.push(norm);
  }
  const floor = Math.round(school.expect * 0.75);
  if (qs.length < floor && qs.length > 0) {
    report.push(`${school.key}: SUSPECT (got ${qs.length}, expected ~${school.expect})`);
  } else {
    report.push(`${school.key}: ${qs.length} playable`);
  }
  courseData.push({ key: school.key, name: school.name, qs });
}

const payload = { v: 1, courses: courseData };
const START = "/*DATA-START*/";
const END = "/*DATA-END*/";
const block =
  START + "\n" +
  "// Built by scripts/_build-1v1-sample.mjs — do not edit by hand; re-run the builder.\n" +
  "window.PN1V1_DATA=" + JSON.stringify(payload) + ";\n" +
  END;

if (!fs.existsSync(TARGET)) {
  console.error("polynurse-1v1-sample.html not found — write the shell first.");
  process.exit(2);
}
const html = fs.readFileSync(TARGET, "utf8");
const i0 = html.indexOf(START);
const i1 = html.indexOf(END);
if (i0 === -1 || i1 === -1 || i1 < i0) {
  console.error(START + " / " + END + " markers missing or out of order in polynurse-1v1-sample.html");
  process.exit(2);
}
fs.writeFileSync(TARGET, html.slice(0, i0) + block + html.slice(i1 + END.length));
console.log(report.join("\n"));
console.log("injected bytes:", block.length, "->", path.basename(TARGET));
