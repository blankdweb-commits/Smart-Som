// AF2 course-picker pure tests (no network). Run from repo root:
//   node scripts/dev/test-course-picker.mjs
/* global process, console */
import fs from "node:fs";
import path from "node:path";
import { pathToFileURL } from "node:url";

const root = process.cwd();
const read = (rel) => fs.readFileSync(path.join(root, rel), "utf8");

let pass = 0;
const failures = [];
const check = (name, cond) => { if (cond) { pass += 1; } else { failures.push(name); } };

const optsMod = await import(pathToFileURL(path.join(root, "src/lib/courseOptions.js")).href);
const { COMING_SOON_LABELS, courseOptions, defaultCourse, isSelectableCourse, preselectCourse, guardPickedCourse } = optsMod;
const argsMod = await import(pathToFileURL(path.join(root, "src/lib/arenaRpcArgs.js")).href);
const { buildCreateMatchArgs, buildEnqueueArgs, buildInviteArgs } = argsMod;

const EXPECTED_ORDER = ["Pharmacology", "FON", "Medsurg", "Anatomy", "Reproductive Health"];
const EXPECTED_SUBJECTS = {
  Pharmacology: "Pharmacology",
  FON: "Foundation of Nursing",
  Medsurg: "Medical-Surgical Nursing",
  Anatomy: "Anatomy & Physiology",
  "Reproductive Health": "Reproductive Health and Maternity Nursing",
};

const options = courseOptions();
check("exact picker order", JSON.stringify(options.map((o) => o.label)) === JSON.stringify(EXPECTED_ORDER));
check("subjects match bank subjects", options.every((o) => EXPECTED_SUBJECTS[o.label] === o.subject));
check("COMING_SOON_LABELS is exactly [Pharmacology]", JSON.stringify(COMING_SOON_LABELS) === JSON.stringify(["Pharmacology"]));
const pharm = options.find((o) => o.label === "Pharmacology");
check("Pharmacology unselectable while coming soon", pharm && pharm.selectable === false && pharm.note === "Coming soon");
check("all other four selectable with no note", options.filter((o) => o.label !== "Pharmacology").every((o) => o.selectable === true && o.note === null));
check("courseOptions({comingSoon: []}) makes Pharmacology selectable", courseOptions({ comingSoon: [] }).find((o) => o.label === "Pharmacology").selectable === true);

check("defaultCourse(stored Pharmacology) -> FON", defaultCourse(options, "Pharmacology") === "FON");
check("defaultCourse(stored subject string) -> its label", defaultCourse(options, "Foundation of Nursing") === "FON");
check("defaultCourse(stored subject, case/space variant) -> label", defaultCourse(options, "  medical-surgical nursing ") === "Medsurg");
check("defaultCourse(stored selectable label) -> itself", defaultCourse(options, "Anatomy") === "Anatomy");
check("defaultCourse(junk) -> FON", defaultCourse(options, "Astrology") === "FON");
check("defaultCourse(null) -> FON", defaultCourse(options, null) === "FON");
const allSoon = courseOptions({ comingSoon: EXPECTED_ORDER });
check("defaultCourse(all coming soon) -> null", defaultCourse(allSoon, "FON") === null && defaultCourse(allSoon, null) === null);
check("defaultCourse(empty options) -> null", defaultCourse([], "FON") === null);

check("isSelectableCourse Pharmacology false", isSelectableCourse(options, "Pharmacology") === false);
check("isSelectableCourse FON true (label and subject)", isSelectableCourse(options, "FON") === true && isSelectableCourse(options, "Foundation of Nursing") === true);
check("isSelectableCourse junk/null false", isSelectableCourse(options, "Astrology") === false && isSelectableCourse(options, null) === false);

const preOk = preselectCourse(options, "Anatomy");
check("preselect selectable -> itself, no note", preOk.label === "Anatomy" && preOk.note === null);
const preSoon = preselectCourse(options, "Pharmacology");
check("preselect coming soon -> default + exact line", preSoon.label === "FON" && preSoon.note === "That course is not available yet.");

// Handler guard: returns the message and makes NO call.
check("guard Pharmacology -> message", guardPickedCourse(options, "Pharmacology") === "Pick a course to play.");
check("guard missing -> message", guardPickedCourse(options, null) === "Pick a course to play.");
check("guard FON -> null", guardPickedCourse(options, "FON") === null);
let calls = 0;
const fakeRpc = () => { calls += 1; return { ok: true }; };
const guardedHandler = (course) => {
  const message = guardPickedCourse(options, course);
  if (message) return { message, called: false };
  return { message: null, called: true, res: fakeRpc() };
};
const blocked = guardedHandler("Pharmacology");
check("handler guard blocks Pharmacology with zero RPC calls", blocked.message === "Pick a course to play." && blocked.called === false && calls === 0);
const allowed = guardedHandler("FON");
check("handler guard allows FON (one call)", allowed.called === true && calls === 1);

// p_course value sent with flag "1" must be a key the v120 lookup accepts.
// Accepted keys are parsed from the v120 draft _arena_course_subject VALUES.
const v120Text = read("scripts/migration-v120-arena-1v1-bank-functions.sql");
const fnStart = v120Text.indexOf("CREATE OR REPLACE FUNCTION public._arena_course_subject(");
const fnEnd = fnStart >= 0 ? v120Text.indexOf("$$;", fnStart) : -1;
const fnText = fnStart >= 0 && fnEnd > fnStart ? v120Text.slice(fnStart, fnEnd + 3) : "";
const acceptedKeys = new Set([...fnText.matchAll(/\('([^']+)',\s*'([^']+)'\)/g)].map((m) => m[1].toLowerCase()));
check("v120 draft lookup parsed (5 accepted keys)", acceptedKeys.size === 5);
for (const opt of options) {
  check("label accepted by v120 lookup: " + opt.label, acceptedKeys.has(opt.label.trim().toLowerCase()));
}
const pickedDefault = defaultCourse(options, "Pharmacology");
const createArgs = buildCreateMatchArgs({ stake: 2 }, pickedDefault, true);
check("p_course with flag 1 is the picked label", createArgs.p_course === pickedDefault);
check("p_course value accepted by v120 lookup", acceptedKeys.has(String(createArgs.p_course).trim().toLowerCase()));
const enqueueArgs = buildEnqueueArgs({ stake: 2 }, pickedDefault, true);
const inviteArgs = buildInviteArgs({ userId: "00000000-0000-0000-0000-000000000001", stake: 2 }, pickedDefault, true);
check("enqueue/invite p_course accepted too", acceptedKeys.has(String(enqueueArgs.p_course).toLowerCase()) && acceptedKeys.has(String(inviteArgs.p_course).toLowerCase()));

// AG2: rematch/requeue send the label derived from the server course subject
// through SUBJECT_TO_PICKER (ArenaResultHost). For every ready course that
// derived value must be a label the v120 lookup accepts, never the raw
// subject string (subjects do not round-trip through the label lookup).
const hostText = read("src/components/arena/ArenaResultHost.jsx");
const hostBlock = hostText.match(/SUBJECT_TO_PICKER\s*=\s*\{([\s\S]*?)\};/);
const subjectToLabel = {};
if (hostBlock) for (const m of hostBlock[1].matchAll(/"([^"]+)"\s*:\s*"([^"]+)"/g)) subjectToLabel[m[1]] = m[2];
check(Object.keys(subjectToLabel).length === 5, "SUBJECT_TO_PICKER parsed (5 entries)", Object.keys(subjectToLabel).join(","));
const manifest = JSON.parse(read("scripts/dev/1v1-bank-manifest.json"));
for (const c of manifest.courses || []) {
  if (c.status !== "ready") continue;
  const derived = subjectToLabel[c.subject];
  check("rematch label derived for ready subject: " + c.subject, typeof derived === "string" && derived.length > 0);
  check("derived value is a label, not the raw subject: " + c.subject, derived !== c.subject);
  check("derived label accepted by v120 lookup: " + c.subject + " -> " + derived, acceptedKeys.has(String(derived).trim().toLowerCase()));
  check("derived label equals manifest label: " + c.subject, derived === c.label);
}

const total = pass + failures.length;
if (failures.length) {
  console.error(pass + " passed, " + failures.length + " failed, " + total + " total");
  for (const f of failures) console.error("  FAIL: " + f);
  process.exit(1);
}
console.log(pass + " passed, 0 failed, " + total + " total");
