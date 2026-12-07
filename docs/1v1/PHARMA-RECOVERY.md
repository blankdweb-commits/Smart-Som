PHARMA RECOVERY (P) - local search only, no network, nothing applied

P1 BROKEN FILE
  Path: src/data/flashcards/1v1-questions/pharmacology_tournament_500.json
  Named by: scripts/migration-v119-1v1-seed-blitz-bank.sql line 8
  ("Pharmacology = 0 until pharmacology_tournament_500.json is restored/valid"),
  docs/1v1/MASTER-PROGRESS.md and docs/1v1/CLEANUP-PLAN.md section F.
  Size: 421394 bytes. NUL bytes: 421394. Non-NUL bytes: 0.
  Modified: 2026-10-29T14:13:32.552Z. SHA256(first12): dfbfb7699a40.
  The file was NOT modified by this task (re-verified after the restore).

P2 SEARCH SCOPE
  - C:/polynurse-backup: every folder (12 top-level folders, 400 files
    excluding node_modules). Name match, exact-size match, and similar-size
    JSON files were collected.
  - Repo (809 files excluding node_modules/.git/dist): pharmacology names,
    typo names (Phamarcology), Richard files, .bak/.orig style names,
    OneDrive "(1)"/machine-name copies, exact-size files.
  - Git history via Node child_process (Buffer results):
    git log --all --follow -- <path> shows ONE commit only:
    72bb0e1 (2026-11-21) "1v1 upgrade", status A (added), no rename
    predecessor. Its blob b001608 is the same 421394 all-NUL bytes.
    Every historic pharm-named path was also walked commit by commit.
  - OneDrive ONLINE version history cannot be read from this machine
    (local sync folder only).
  Prior search on record: docs/1v1/FILE-INTEGRITY.md section 1.2 also found
  no intact copy (git blob all-NUL; profile search for *pharmacology*500*).

P3 CANDIDATES (intact = 0 NUL bytes AND parses)
  First120 = first 120 printable chars of the file content.

  source | size | NUL | format | parses | count | first120
  -------|------|-----|--------|--------|-------|---------
  repo original (tournament_500)
    421394 | 421394 | JSON expected | no | 0 | (empty: all NUL)
  backup 20261129-0050-m1r same path (identical SHA dfbfb7699a40)
    421394 | 421394 | JSON expected | no | 0 | (empty: all NUL)
  git blob b001608 @72bb0e1 same path (identical SHA)
    421394 | 421394 | JSON expected | no | 0 | (empty: all NUL)
  drive-download/pharmacology_iii_final_qbank.json (working tree)
    333291 | 0 | JSON array | yes | 618
    "[  {    "question_id": 1,    "question": "A patient with asthma receives an inhaled corticosteroid and salbutamol. Which"
  git blob 3c33e79 @b79f22b qbank (identical SHA 7a8690a3b631)
    333291 | 0 | JSON array | yes | 618 | (same first row as above)
  src/data/flashcards/nmcn/Phamarcology-Richard.json (typo name;
  identical copy also in backup 20261129-0050-m1r)
    62952 | 0 | JSON array | yes | 100
    "[  {    "id": 1,    "subject": "Pharmacology",    "question": "Which medication is used to treat iron toxicity?""
  src/data/flashcards/nmcn/nmcn-pharmacology.json
    1532 | 0 | JSON array (flashcards) | yes | 5
    "[  {    "id": "nmcn-ph-1",    "subject": "NMCN-Pharmacology",    "topic": "Antibiotics""
  git blob fade961 src/data/pharmacologyBank.js (deleted in 9956470)
    1711 | 0 | JS module, not JSON | n/a | -
    "import rawPharmacologyData from './flashcards/nmcn/Phamarcology-Richard.json';"
  Sibling tournament pools (intact, WRONG SUBJECT, excluded):
    Foundation_Tournament_Pool_500.json 516738 | 0 | JSON object | yes | 500
    medsurg_tournament_500.json 504567 | 0 | JSON array | yes | 500
    anat_bank_FINAL_1000_all_hard.json 1256897 | 0 | JSON array | yes | 1000
    reproductive_health_500.json 617813 | 0 | JSON array | yes | 500
  Other similar-size JSONs in backups (advisor JSON, curriculum normalized)
  were inspected and excluded: not pharmacology question banks.

  Expected count: the filename and both intact sibling tournament pools
  (Foundation, Medsurg) imply 500. v119 comments give no Pharmacology
  count (0 until restored). No intact candidate has 500 rows:
  qbank 618, Richard 100, nmcn 5.

P4 RESTORE
  CHOSEN: drive-download/pharmacology_iii_final_qbank.json
  Why: newest intact pharmacology candidate (file mtime 2026-08-30,
  git-added 2026-09-13) with the highest question count (618), per P4.
  Written (Node fs.writeFileSync, Buffer) to:
    docs/1v1/_recovered/pharmacology_iii_final_qbank.json
  Re-verified: 333291 bytes, 0 NUL, JSON parses, 618 questions,
  SHA256(first12) 7a8690a3b631 - identical to source and to git blob
  3c33e79. check-encoding on it: OK. NUL file untouched (still 421394).
  IMPORTANT: this is NOT a copy of pharmacology_tournament_500.json.
  No intact copy of that file exists in any place checked (repo, every
  backup folder, full git history). The tournament file itself is NOT
  recovered; the qbank is a different bank (see schema notes below).
  Runner-up: Phamarcology-Richard.json (100 rows, subject exactly
  "Pharmacology", rationale explanations present) - better schema and
  subject fit for a future seed, fewer rows. It remains in place at
  src/data/flashcards/nmcn/Phamarcology-Richard.json.

P5 SEED PLAN (note only - no SQL written, v119 draft untouched)
  Columns (docs/1v1/_live-inventory.json, public.blitz_duel_questions):
  id, question_text, options (jsonb), correct_answer, explanation (jsonb),
  subject, topic, difficulty, cognitive_level, category, source,
  content_hash, created_at, updated_at.
  LIVE rows today: the inventory file is schema-only; the local snapshot
  docs/1v1/_q-blitz-subjects.json shows Anatomy & Physiology 1000,
  Foundation of Nursing 500, Medical-Surgical Nursing 500, and NO
  Pharmacology rows. So any Pharmacology seed is all-new rows.
  Mapping for the qbank schema (question_id, question, options[4],
  correct_answer=text, subject="Pharmacology III", difficulty mixed,
  question_type; NO explanation field):
  - id: new v119b ids, e.g. v119b:PHA-001.. (mirrors v119 v119:MAT-###).
  - question_text <- question (normText).
  - options jsonb {A,B,C,D} <- options array positions 0..3.
  - correct_answer letter <- normKey match of correct_answer text in
    options (findLetterForText in scripts/dev/lib/1v1-adapters.mjs);
    rows with no unique match are skipped at preflight, never guessed.
  - subject: DECISION NEEDED. Picker/v120 maps Pharmacology ->
    "Pharmacology". Qbank rows say "Pharmacology III". Seeding verbatim
    "Pharmacology III" would not serve the picker board (subject filter
    "Pharmacology" -> 0 rows -> NO_QUESTIONS). Either rename at seed
    generation time or seed the Richard file (subject already exact).
  - topic <- null (no topic field); category <- question_type or null.
  - difficulty <- as-is (Easy 154 / Moderate 154 / Hard 155 / Expert 155);
    cognitive_level <- null.
  - explanation: qbank has NO rationale/explanation field. Column is
    nullable, but validateAdapted flags MISSING_EXPLANATION for every
    row. DECISION NEEDED before seeding: seed null explanations, or
    source explanations elsewhere. Do not borrow Richard rationales
    (different questions).
  - source <- pharmacology_iii_final_qbank.json (the recovered filename).
  - content_hash <- sha256(normText(question_text) lower + "|" +
    A|B|C|D trimmed-lower), the live formula in 1v1-adapters.mjs.
  Dedupe / idempotency (mirror v119): NOT EXISTS on (source,
  md5(normText(question_text))) plus ON CONFLICT (id) DO NOTHING,
  inside one transaction, re-runnable.
  Expected row count: 618 raw; final count = rows passing correct-letter
  match and dedupe (preflight offline with the adapters; >=40 needed
  for a board). Richard-file alternative: 100 raw, letter already given.
  Generator: detectPharmAdapter returns UNKNOWN_PHARM_SCHEMA for both
  the qbank and Richard schemas today, so scripts/dev/gen-1v1-seed.mjs
  must learn the chosen schema before any seed can be generated.
  Placement: a NEW draft, scripts/migration-v119b-pharmacology-seed.sql
  (after v119, SELECT-only preflight, not applied). Do not edit v119.
  Apply order if ever approved: v119, then v119b, then v120/v121 work.
