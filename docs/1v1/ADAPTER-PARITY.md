# ADAPTER-PARITY (A4 / S9 gate)

Generated fresh against live `public.blitz_duel_questions` (SELECT-only; match on `source` + normalised question text `normText(lower)` whitespace-collapsed). 20 deterministic rows per file at indices `0, floor(N/20), floor(2N/20), ..., floor(19N/20)`. Fields compared per task: `question_text`, `options` (A-D order + text), `correct_answer`, `explanation`, `subject`, `topic`, `difficulty`.

Live source spelling is preserved. Adapter for medsurg derives `topic` from the `·`-separated `tag` (2nd segment), matching live.

**S9 result: PASS — 0 mismatches.**

| file | source | rows matched /20 | question_text | options | correct_answer | explanation | subject | topic | difficulty |
|---|---|---:|---:|---:|---:|---:|---:|---:|---:|
| anat_bank_FINAL_1000_all_hard.json | anat_bank_FINAL_1000_all_hard.json | 20 | 20 | 20 | 20 | 20 | 20 | 20 | 20 |
| Foundation_Tournament_Pool_500.json | Foundation_Tournament_Pool_500.json | 20 | 20 | 20 | 20 | 20 | 20 | 20 | 20 |
| medsurg_tournament_500.json | medsurg_tournament_500.json | 20 | 20 | 20 | 20 | 20 | 20 | 20 | 20 |

Live statements issued for this proof: **3** (one read-only `SELECT` per existing source; no writes). Count by first keyword: `SELECT`=3.

Notes:
- `options` compared after `normKey` on each of A/B/C/D; order preserved (A,B,C,D).
- `explanation` compared after `normKey(JSON)`; live stores jsonb arrays; adapter preserves arrays / strings.
- `correct_answer` compared as live letter `A|B|C|D`.
- Reproductive Health and Pharmacology are **not** in the A4 gate (A4 = Anatomy, FON, Medsurg only); RH is a new subject.
