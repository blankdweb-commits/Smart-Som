1V1 QUESTION BANK AUDIT (Q) - read-only, local
Validator: scripts/dev/validate-1v1-bank.mjs (node --check clean, run green)
Raw report: docs/1v1/_bank-report.json (ASCII, counts and indices only)
Folder: src/data/flashcards/1v1-questions (5 files, 2500 questions total)
No source files, migration drafts or folder files were changed.
Note on paths in the brief: src/lib/arenaCourses.js does not exist; the
picker list is src/data/courses.js. The v119 generator is gen-1v1-seed.mjs.

================================================================
Q1 FOLDER INVENTORY
================================================================
file | size | NUL bytes | parses | questions | problems
Foundation_Tournament_Pool_500.json | 516738 | 0 | yes (object.questions) | 500 | DUPLICATE_OPTIONS:1 (idx191, sign-blind normKey: +1,150 vs -1,150 mL - distinct strings); DUPLICATE_TEXT_WITHIN:3 extra copies (groups idx 56/114/340, 294/318)
anat_bank_FINAL_1000_all_hard.json | 1256897 | 0 | yes (array) | 1000 | none
medsurg_tournament_500.json | 504567 | 0 | yes (array) | 500 | none
pharmacology_tournament_500.json | 421394 | 421394 | no | 0 | NUL_BYTES:421394; JSON_PARSE_FAIL (survived, no crash)
reproductive_health_500.json | 617813 | 0 | yes (array) | 500 | CORRECT_UNRESOLVED:1 (idx212); DUPLICATE_OPTIONS:1 (idx212, options A/B differ only by +2/-2 sign, which normKey drops, so the correct text is ambiguous)

Detail (all files): no BOM anywhere (bom=none). Strict UTF-8 decode:
true for every file, including the all-NUL file (NUL is a valid code
point; it fails at JSON parse, not decode). Option count distribution:
every question in every parseable file has exactly 4 options.
Text present: 500/500, 1000/1000, 500/500, 500/500. Explanation present:
500/500, 1000/1000, 500/500 (as rationale), 500/500. Correct resolves:
FON 500/500, Anat 1000/1000, Medsurg 500/500, RH 499/500.
Mojibake markers (U+FFFD and cp1252 sequences): 0 in every file.
Duplicates across files (normalised text): 0 groups.
Subject/course values inside files: Foundation of Nursing x500 (subject
field), Anatomy & Physiology x1000 (course field), Reproductive Health
and Maternity Nursing x500 (course field), medsurg has NO subject/course
field (fields: number, stem, options, correct, rationale, tag), pharm
unreadable.
Field names: FON = category, cognitive_level, correct, correct_text,
difficulty, explanation, number, options, question, subject, topic.
Anat/RH = cognitive_level, correct_answer, course, difficulty, id,
options, question, rationale, tested_concept, topic, verify_flag.
Medsurg = correct, number, options, rationale, stem, tag.

================================================================
Q2 PICKER MAPPING
================================================================
LIVE counts: docs/1v1/_live-inventory.json holds schema only (no row
counts), so one aggregate-only read was made through
scripts/dev/sql-live-readonly.mjs (token passed via process env, never
printed; no question text returned): Anatomy & Physiology 1000,
Foundation of Nursing 500, Medical-Surgical Nursing 500. Nothing else.

picker label | stored subject | folder file | intact | folder Qs | in v119 seed | on LIVE
Pharmacology | Pharmacology (v120 map) | pharmacology_tournament_500.json | NO (all NUL) | 0 | 0 | 0
FON | Foundation of Nursing | Foundation_Tournament_Pool_500.json | yes | 500 | 0 (already LIVE) | 500
Medsurg | Medical-Surgical Nursing | medsurg_tournament_500.json | yes | 500 | 0 (already LIVE) | 500
Anatomy | Anatomy & Physiology | anat_bank_FINAL_1000_all_hard.json | yes | 1000 | 0 (already LIVE) | 1000
Reproductive Health | Reproductive Health and Maternity Nursing | reproductive_health_500.json | yes | 500 raw / 441 seedable | 441 (draft only) | 0

Fewer than 40 questions (a board needs 40): Pharmacology everywhere
(0 folder, 0 seed, 0 LIVE), and Reproductive Health on LIVE today
(0 LIVE; 441 once v119 is applied). FON/Medsurg/Anatomy boards are
satisfiable from LIVE blitz_duel_questions as soon as a course-filtered
board exists.

================================================================
Q3 WHY DEFAULT QUESTIONS ARE SERVED
================================================================
1. Live functions, file only. _live-inventory.json stores function
metadata only (name, args, def_md5, ACLs - no bodies). The saved live
bodies in docs/1v1/_live-_arena_board__p_count_integer.sql and
_live-fn-_cm_serve_questions__p_ids_jsonb.sql (identical copies in
_fn-*.sql) show:
   - _arena_board(p_count): selects ids ONLY from public.questions
     WHERE exam_framework='NMCN' AND is_active AND question_text /
     correct_answer / options (array, >=2) present. No subject, course
     or picker value exists in the signature or the query. Difficulty
     balance is hard-coded 8 Easy / 12 Moderate / 12 Hard / 8 Expert
     (fill ranks 0..3), random sub-keys, LIMIT p_count (40). If fewer
     than 4 ids come back it returns NULL.
   - _arena_create_match_core: v_qids := _arena_board(v_count);
     NULL -> {ok:false, error:'NO_QUESTIONS'}; then
     _cm_serve_questions(v_qids), which again reads ONLY
     public.questions with the same filters and returns NULL if any
     id does not serve. No blitz_duel_questions read anywhere, no
     course/subject filter, and NO fallback source: empty/short
     public.questions yields NO_QUESTIONS, not a default set from the
     folder. The "defaults" the player sees are the public.questions
     NMCN pool itself (including its pharmacology/nursing topics by
     chance), served identically for every picker choice.
   - arena_enqueue (saved body) pairs by mode/stake/format only and
     calls arena_create_match('duel', stake, partner, null, false) -
     no course argument exists to pass.
2. Client/api search. No file in src/ imports anything from
src/data/flashcards/1v1-questions (grep "1v1-questions": no hits; the
only blitz_duel_questions mention in src is a comment in courses.js).
No file in api/ references blitz_duel_questions or 1v1-questions.
The folder is used OFFLINE only, by scripts/dev/gen-1v1-seed.mjs.
Hardcoded question sets near "question": src/data/demoQuestions.js
(5 guest demo rows) used solely by ArenaLanding signed-out demo -
confirmed not a match board (signed-in boards come from RPC payloads:
created.questions / arena_state questions). Other fallback/default
hits are unrelated (Suspense fallback, numOr, supabase URL fallback,
settle fallbackState). Verdict: the client never reads the folder,
never sends a course to the old functions (flag unset), and has no
arena question bank of its own.
3. What a player gets today on LIVE, per picker course (all five):
   Identical mechanics - a 40-question difficulty-balanced random
   board from public.questions (NMCN, active), whatever was picked.
   "confirmed from code" for Pharmacology, FON, Medsurg, Anatomy and
   Reproductive Health alike: no course reaches the server (old
   signatures in the inventory have no p_course; builders omit it
   while the flag is unset), and _arena_board has no subject filter.
   Inferred only in degree: how many of the 40 happen to be on the
   picked topic depends on the composition of public.questions,
   which this audit did not count (aggregate was limited to
   blitz_duel_questions by design).
4. What v120 changes (scripts/migration-v120-..., draft, not applied):
   _arena_board(p_count, p_course) reads ONLY public.blitz_duel_questions
   WHERE subject = mapped subject, needs >=40 rows else NULL ->
   NO_QUESTIONS; _arena_create_match_core/enqueue/invite require a
   valid course for NEW matches (INVALID_COURSE otherwise), store it
   on competitive_matches.course, and _cm_serve_questions serves the
   blitz bank for those matches; arena_answer/_arena_bot_turn route by
   match.course. Matches created before v120 (course IS NULL) keep the
   legacy public.questions path untouched.
   Does it fully fix the symptom once the seed is complete? Yes for
   seeded courses, with three conditions, all confirmed from the draft:
   (a) the seed must actually be on LIVE: Anatomy/FON/Medsurg already
   are (1000/500/500 >= 40), Reproductive Health needs v119 applied
   (441), Pharmacology needs a restored source + seed (else the honest
   answer becomes NO_QUESTIONS, not defaults);
   (b) the deployed client must send p_course (VITE_ARENA_COURSE_RPC=1;
   unset in this repo's .env files - deployment env not auditable here);
   (c) the DB-first rollout window in the v120 header itself: old tabs
   get INVALID_COURSE until refreshed. In-flight legacy matches keep
   old-path questions by design.

================================================================
Q4 HOW V119 SEEDS
================================================================
Generated, not hand-written. Generator:
scripts/dev/gen-1v1-seed.mjs + adapters scripts/dev/lib/1v1-adapters.mjs
(readJsonFile ALL_ZERO_BYTES guard, detectTopArray, adaptAnatRh /
adaptFon / adaptMedsurg / detectPharmAdapter auto-detect).
Output: scripts/migration-v119-1v1-seed-blitz-bank.sql (inlined VALUES,
441 rows, one INSERT chunk + parity SELECTs + preflight SELECT),
rollback-v119-*.sql, docs/1v1/SEED-SKIPPED.md, docs/1v1/_a5-validity.json.
Manifest (gen-1v1-seed.mjs:20-26): the five folder files with kinds
anatRh / fon / medsurg / anatRh / pharmAuto.
Which files seed: only NEW subjects. LIVE_SUBJECTS is hard-coded in the
generator (Anatomy & Physiology, Foundation of Nursing, Medical-Surgical
Nursing - matching LIVE counts 1000/500/500 checked in Q2), so those
three files are LIVE_PARITY_ONLY: validated, 0 inserts. Seeded: only
reproductive_health_500.json. Blocked: pharmacology (ALL_ZERO_BYTES).
Folder questions absent from v119, by file: Anatomy 1000 (live parity),
FON 500 (live parity), Medsurg 500 (live parity), RH 59 (see below),
Pharmacology 0 readable.
Dedupe keys (two layers):
  - In-generator: content_hash = sha256(normText(question_text) lower
    + "|" + A|B|C|D trimmed-lower); a repeat hash in the same run is
    skipped as IN_RUN_DEDUP (0 happened for RH).
  - In SQL (idempotency): WHERE NOT EXISTS same source AND
    md5(regexp_replace(lower(trim(question_text)), whitespace, ' '))
    equal; plus ON CONFLICT (id) DO NOTHING. Ids are 'v119:' + source id.
RH gap 500 -> 441, explained exactly by docs/1v1/SEED-SKIPPED.md line 14
and reproduced by Q1: 58 rows excluded as UNVERIFIED (non-empty
verify_flag values other than whitelisted) + 1 row invalid
BAD_CORRECT_ANSWER (idx212: correct text matches two options after
sign-blind normalisation, +2 vs -2 station options) = 441 inserts.
500 - 58 - 1 = 441. No unexplained remainder.

================================================================
Q5 PHARMACOLOGY OPTIONS (compares only - nothing chosen)
================================================================
Full candidate table from P (docs/1v1/PHARMA-RECOVERY.md), re-listed
with P3 columns. First120 shortened to 80 chars here.

source | size | NUL | format | parses | count | first120 (<=80)
repo original pharmacology_tournament_500.json | 421394 | 421394 | JSON expected | no | 0 | (empty)
backup 20261129-0050-m1r same path (identical SHA) | 421394 | 421394 | JSON expected | no | 0 | (empty)
git blob b001608 @72bb0e1 same path (identical SHA) | 421394 | 421394 | JSON expected | no | 0 | (empty)
drive qbank pharmacology_iii_final_qbank.json | 333291 | 0 | JSON array | yes | 618 | "[ { \"question_id\": 1, \"question\": \"A patient with asthma receives an inhaled corticosteroid
git blob 3c33e79 qbank (identical SHA) | 333291 | 0 | JSON array | yes | 618 | (same first row)
Phamarcology-Richard.json (repo + backup identical) | 62952 | 0 | JSON array | yes | 100 | "[ { \"id\": 1, \"subject\": \"Pharmacology\", \"question\": \"Which medication is used to"
nmcn-pharmacology.json | 1532 | 0 | JSON array flashcards | yes | 5 | "[ { \"id\": \"nmcn-ph-1\", \"subject\": \"NMCN-Pharmacology\", \"topic\": \"Antibiotics\""
git blob fade961 pharmacologyBank.js (deleted) | 1711 | 0 | JS module | n/a | - | "import rawPharmacologyData from './flashcards/nmcn/Phamarcology-Richard.json';"
Sibling pools Foundation 516738 / Medsurg 504567 / Anat 1256897 / RH 617813 | 0 NUL all | JSON | yes | 500/500/1000/500 | intact but wrong subjects, excluded in P.

Option A - wait for OneDrive restore of pharmacology_tournament_500.json:
  count: unknown until restored; expected 500 from the filename and the
  two intact 500-row sibling pools.
  schema match: unknown until restored; the generator auto-detects the
  three known shapes (anatRh/fon/medsurg) via detectPharmAdapter, so a
  restored tournament file in a sibling shape seeds with no new code.
  Q1 checks today: FAILS (421394 NUL bytes, JSON parse fail) - the file
  currently in the folder is the broken one, not a candidate copy.
  blocker: no intact copy exists locally (P searched repo, every backup
  folder and full git history; git holds only the all-NUL blob). OneDrive
  ONLINE version history cannot be read from this machine - a human
  restore from OneDrive is the only path. Timeline not controllable here.

Option B - restored pharmacology_iii_final_qbank.json (docs/1v1/_recovered):
  count: 618, subject "Pharmacology III" on every row.
  schema match: NO. Keys question_id, question, options (ARRAY of 4),
  correct_answer (full TEXT), subject, difficulty, question_type.
  detectPharmAdapter -> UNKNOWN_PHARM_SCHEMA today (its three shapes
  all use options OBJECT {A..D}). Sibling tournament files use object
  options and letter-or-text correct with explanations/rationale.
  Q1-style checks (same rules as Q1 validator, run offline): 0 NUL,
  strict UTF-8, parses, 618/618 text present, 618/618 four options,
  618/618 correct text resolves to a unique option, 0 duplicate-option
  rows, 0 mojibake signals in P - but explanation present 0/618 (no
  explanation/rationale field at all), so the generator's
  validateAdapted would reject every row as MISSING_EXPLANATION.
  blockers: (1) needs a new adapter (array options, text correct);
  (2) subject mismatch: "Pharmacology III" != picker-mapped
  "Pharmacology" - seeding verbatim serves 0 rows to the picker board;
  (3) missing-explanation policy decision (seed NULLs or source texts);
  (4) mixed difficulty (Easy/Moderate/Hard/Expert ~154 each) vs sibling
  pools' hard-targeted design - board balance differs by design choice.

Option C - other candidates from P:
  C1 Phamarcology-Richard.json: 100 rows, subject exactly "Pharmacology".
  Schema: id, subject, question, options ARRAY, correct_answer LETTER,
  correct_answer_text, rationale (+ clinical_application, simplification,
  hints). detectPharmAdapter -> UNKNOWN_PHARM_SCHEMA (array options),
  but closest fit: Q1-style checks 100/100 text, 100/100 correct resolves
  (letter), 100/100 explanation (rationale) present, 1 duplicate-option
  row under sign-blind normKey. Blockers: still needs an adapter
  (array->ABCD), no topic/difficulty fields (seed NULLs), only 100 rows.
  C2 nmcn-pharmacology.json: 5 flashcard rows, no options array at all
  (single answer field) - fails MCQ checks (0/5 correct resolves as
  options, 0/5 explanations). Not a tournament source. Blocker: format.
  C3 pharmacologyBank.js (git blob, deleted): a 1711-byte JS wrapper
  importing the Richard file - not a question bank. Blocker: not data.

================================================================
ROOT CAUSE (default-questions symptom)
================================================================
CONFIRMED from code: on LIVE today the picker value never reaches the
question source. The deployed flag is unset in this repo, so the client
sends the pre-v120 argument sets (no p_course - proven offline by
test-arena-flag.mjs in phase V), and the live _arena_board has no course
parameter at all: it draws 40 difficulty-balanced random ACTIVE NMCN
questions from public.questions for every course. The folder banks and
blitz_duel_questions (1000/500/500 rows for three subjects) are never
read by the live arena functions. "Default questions" are therefore not
a fallback bank - they are the only bank the live functions consult.
Confidence: high / confirmed for the mechanism. The one inferred part
is only quantitative (topic mix inside public.questions, not counted).
Contributing (confirmed): Reproductive Health and Pharmacology have
0 rows in blitz_duel_questions today, so even a course-filtered board
could not serve them until v119 (RH) and a Pharmacology seed land.

================================================================
Q6 DESIGN NOTE - future generator scripts/dev/gen-v119-seed.mjs (no SQL here)
================================================================
Goal: regenerate an idempotent blitz_duel_questions seed for NEW subjects
from the folder, refusing bad files instead of silently skipping them.
Manifest: one entry per course {label (picker), subject (stored),
file, adapterKind} - the single place picker->subject->file is declared,
so courses.js, v120 mapping (again in SQL) and the generator cannot drift
without the manifest test noticing (a small check can assert manifest
subjects equal the v120 _arena_course_subject CASE list).
Validation: reuse the Q1 validator logic as a library (import from
validate-1v1-bank.mjs or a shared lib): refuse the whole run (non-zero
exit, no SQL written) if any manifest file has NUL bytes > 0, JSON parse
failure, BOM, non-strict-UTF8, or mojibake markers > 0. Per-row refusals
(missing text, unresolved correct, missing explanation, duplicate
options/text) are counted and reported, rows excluded, run continues.
Adapters: the three known shapes plus, only if approved in Q5 terms,
array-options/text-correct shapes; unknown shape = refuse that file.
Emission: ids v119b:<sourceId> (new prefix, never reuse v119:), rows as
VALUES in chunks; idempotency exactly as v119: NOT EXISTS (source,
md5(normalised question_text)) + ON CONFLICT (id) DO NOTHING, plus
in-run content_hash dedupe (sha256 normalised question + options).
Outputs: seed SQL draft + rollback draft (delete by id prefix + source),
a skipped/reasons report, and printed per-course counts: folder rows,
valid, excluded-by-reason, seeded, and LIVE-existing (from a read-only
parity SELECT the operator runs - generator itself stays offline).
Safety: write to temp files then rename; never overwrite a previous
draft silently (fail if output exists unless --force); SELECT-only
preflight header; nothing applied by the generator itself.
Preflight checklist printed by the generator: every manifest subject
>=40 seedable rows or an explicit BLOCKED line (Pharmacology stays
blocked until Option A/B/C is chosen); duplicate-text groups listed by
index; unverified-flag rows counted separately from invalid rows.

Drop-in for Pharmacology (manifest-driven generator, G1)
1. Put the restored file at src/data/flashcards/1v1-questions/pharmacology_tournament_500.json (never overwrite blindly - keep the NUL copy aside first).
2. Run node scripts/dev/validate-1v1-bank.mjs and confirm 0 NUL bytes, JSON parses, questions >= 40, no mojibake.
3. Set Pharmacology status to "ready" in scripts/dev/1v1-bank-manifest.json (remove the pending note).
4. Run node scripts/dev/gen-1v1-seed.mjs --check, then the generator; its output sha must change only by the new Pharmacology rows.
5. Open choice, undecided here: regenerate into v119 (same draft, new sha) or emit a new v119b draft for Pharmacology only.
