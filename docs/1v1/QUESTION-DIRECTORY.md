# QUESTION-DIRECTORY (Stage A corrected validity)

Generated from `src/data/flashcards/1v1-questions` (read-only; question files never modified). Counts only; stems not reproduced. Validity = same option count as live (4), `correct_answer` maps to exactly one option, non-empty question AND non-empty explanation; `verify_flag` unverified exclusions applied (A6); valid counts per adapter (A5).

## Inventory

| File | Size (bytes) | Top level | Rows | First-record keys | options type | correct field type | Valid | Invalid | Unverified | Parse/Read |
|---|---:|---|---:|---|---|---|---:|---:|---:|---|
| Foundation_Tournament_Pool_500.json | 516738 | object (`title,total_questions,questions,verify_before_use`; rows in `questions`) | 500 | number, question, options, correct, correct_text, explanation, subject, topic, difficulty, cognitive_level, category | object keyed A-D | letter (`correct`=A-D; `correct_text`=full option; consistency enforced) | 500 | 0 | 0 | ok |
| anat_bank_FINAL_1000_all_hard.json | 1256897 | array | 1000 | id, course, topic, question, options, correct_answer, rationale, difficulty, cognitive_level, tested_concept, verify_flag | object keyed A-D | full option text | 1000 | 0 | 0 | ok |
| medsurg_tournament_500.json | 504567 | array | 500 | number, stem, options, correct, rationale, tag | object keyed A-D | full option text | 500 | 0 | 0 | ok |
| pharmacology_tournament_500.json | 421394 | unreadable | 0 | — | — | — | 0 | 0 | 0 | ALL_ZERO_BYTES (421394 bytes, all NUL; JSON parse fails) |
| reproductive_health_500.json | 617813 | array | 500 | id, course, topic, question, options, correct_answer, rationale, difficulty, cognitive_level, tested_concept, verify_flag | object keyed A-D | full option text | 441 | 1 | 58 | ok |

## Adapter notes (A1 -> A3)
- `anatomy`/`reproductive health`: id, course, topic, question, options, correct_answer, rationale, difficulty, cognitive_level, tested_concept, verify_flag.
- `FON`: number, question, options, correct, correct_text, explanation, subject, topic, difficulty, cognitive_level, category.
- `medsurg`: number, stem, options, correct (full option text), rationale, tag. `correct` -> single letter; topic = 2nd `·`-separated `tag` segment; `difficulty`=Hard.
- `pharmacology`: auto-detect known schemas; all-NUL/unreadable -> `BLOCKED`, continue without failing; re-derives subject from file `course` field when restored.
- Adapter output -> exactly live `blitz_duel_questions` layout: id, question_text, options(jsonb A-D), correct_answer, explanation(jsonb), subject, topic, difficulty, cognitive_level, category, source, content_hash (+ server `created_at`/`updated_at` on insert). `id`=`v119:<file-id>`; `source`=file name; `content_hash`=md5 normalized content.

## Reproductive Health
- Exact subject string from file `course` field: **`Reproductive Health and Maternity Nursing`** (not `Reproductive Health`; picker label `Reproductive Health`). All 500 rows share it.
- 500 total; 58 `verify_flag` unverified excluded; 1 `BAD_CORRECT_ANSWER` excluded; **441 valid** (>= 40; S2 not triggered).
- Seeded subject = `Reproductive Health and Maternity Nursing`; 441 inserts.

## Pharmacology
- File `pharmacology_tournament_500.json` is **421394 bytes, all NUL**; unreadable; `BLOCKED`; **0 inserts**. Generator auto-includes it once restored + valid; subject re-derived from file `course`. S2/S6 not triggered (blocked file, not <40 valid insertable).
- A7 status: `UNCONFIRMED until the file is restored; the generator re-derives it from the file's course field`.

## Duplicates
- Within-file normalized-text duplicates: Foundation 3 historical; current adapter validity counts 500 (duplicates not auto-deduped across file unless in-run content-hash; RH has 0 in-run dedup; Anatomy 0; Medsurg 0). In-run content-hash dedup is applied for seeded courses.
- Across-file normalized-text duplicate stems among readable files: 0 (prior scan 2497 unique).

## A4 parity
- S9 PASS. See `docs/1v1/ADAPTER-PARITY.md` (Anatomy/FON/Medsurg 20/20 on all compared fields; 0 mismatches).

## Seed scope (A8)
- INSERTs only for new subjects: **Reproductive Health and Maternity Nursing = 441**; Pharmacology = 0 (auto when valid).
- No inserts for Anatomy & Physiology (1000), Foundation of Nursing (500), Medical-Surgical Nursing (500); read-only parity SELECT only.

## Blockers / flags
- S2/S6 pharmacology file all-zero bytes. Not triggered for RH (441 >= 40).
- No `verify_flag` legend found in file/folder; any truthy/non-empty `verify_flag` treated unverified (A6).
