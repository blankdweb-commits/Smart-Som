# QUESTION-DIRECTORY (P2A)

Generated from `src/data/flashcards/1v1-questions` (read-only inventory). Counts only; stems not reproduced.

## Inventory

| File | Size (bytes) | Format | Rows | Course (filename) | Mapped subject (candidate) | Fields present | Shape-valid* | Invalid* | Dup within (norm text) | Parse/Read |
|---|---:|---|---:|---|---|---|---:|---:|---:|---|
| Foundation_Tournament_Pool_500.json | 516738 | json | 500 | FON | Foundation of Nursing (live exact) | number, question, options, correct, correct_text, explanation, subject, topic, difficulty, cognitive_level, category | 0 | 500 | 3 | ok |
| anat_bank_FINAL_1000_all_hard.json | 1256896 | json | 1000 | Anatomy | Anatomy & Physiology (live exact) | id, course, topic, question, options, correct_answer, rationale, difficulty, cognitive_level, tested_concept, verify_flag | 0 | 1000 | 0 | ok |
| medsurg_tournament_500.json | 504567 | json | 500 | Medsurg | Medical-Surgical Nursing (live exact) | number, stem, options, correct, rationale, tag | 0 | 500 | 0 | ok |
| pharmacology_tournament_500.json | 421394 | json | 0 | Pharmacology | NEW subject spelling TBD (file unreadable) |  | 0 | 0 | n/a | ALL_ZERO_BYTES |
| reproductive_health_500.json | 617813 | json | 500 | Reproductive Health | NEW subject spelling TBD (not live) | id, course, topic, question, options, correct_answer, rationale, difficulty, cognitive_level, tested_concept, verify_flag | 0 | 500 | 0 | ok |

*Shape-valid used a strict heuristic expecting `question_text/question`+4 options+answer; files use different key names. Manual key check:
- `anat_bank_FINAL_1000_all_hard.json`: `question, options(object A-D), correct_answer(text), rationale` - **board-compatible with mapping**.
- `Foundation_Tournament_Pool_500.json`: `question, options(object A-D), correct(letter), correct_text, explanation` - **board-compatible with mapping** (correct can be derived from letter/text).
- `medsurg_tournament_500.json`: `stem, options(object A-D), correct(full option text), rationale, tag` - **needs mapping**: `correct` is full option text; `stem` not `question`.
- `pharmacology_tournament_500.json`: **ALL ZERO BYTES (421394 bytes, 0 non-zero)**. Unreadable/corrupt. **S2/S6 blocker for seeding this file** - cannot generate INSERTs; no row text recoverable by this read.
- `reproductive_health_500.json`: `question, options(object A-D), correct_answer(text), rationale` - **board-compatible with mapping**.

## Duplicates
- Within-file normalised-text duplicates (counts): Foundation 3, others 0 among readable files; pharmacology unreadable.
- Across-file normalised-text duplicate stems: 0 across 2497 unique normalised stems (readable files only).
- Anatomy 1000: single file `anat_bank_FINAL_1000_all_hard.json` (1000 rows). Live has 1000 `Anatomy & Physiology` rows with `source='anat_bank_FINAL_1000_all_hard.json'` and same created_at window - **already seeded**. Not two merged files in directory; it is the same seeded file/count.

## Blockers / flags
- **S2/S6**: Pharmacology file is all-zero bytes - file-to-course assignment is clear by filename, but content cannot be safely seeded. Needs a valid source file.
- **S2**: New subject spellings for Pharmacology and Reproductive Health must be confirmed before seed migration (live has no such subjects).
