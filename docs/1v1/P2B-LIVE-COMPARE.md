# QUESTION-DIRECTORY addendum / P2B live comparison

## Live blitz_duel_questions
- Rows: 2000, relation size: 2539520 bytes (~2.42 MB)
- Columns: id(text), question_text(text), options(jsonb), correct_answer(text), explanation(jsonb), subject(text), topic(text), difficulty(text), cognitive_level(text), category(text), source(text), content_hash(text), created_at(timestamp with time zone), updated_at(timestamp with time zone)
- Indexes: CREATE UNIQUE INDEX blitz_duel_questions_pkey ON public.blitz_duel_questions USING btree (id) | CREATE INDEX idx_blitz_duel_questions_subject ON public.blitz_duel_questions USING btree (subject, difficulty)
- RLS: [{"relrowsecurity":true,"relforcerowsecurity":false}]
- Policies: NONE
- Grants: postgres:DELETE, postgres:INSERT, postgres:REFERENCES, postgres:SELECT, postgres:TRIGGER, postgres:TRUNCATE, postgres:UPDATE, service_role:DELETE, service_role:INSERT, service_role:REFERENCES, service_role:SELECT, service_role:TRIGGER, service_role:TRUNCATE, service_role:UPDATE

## Live subjects/counts (exact spellings)
| Subject | Count | Min created | Max created | Source |
|---|---:|---|---|---|
| Anatomy & Physiology | 1000 | 2026-10-19 17:33:33.851054+00 | 2026-10-19 17:33:35.747213+00 | anat_bank_FINAL_1000_all_hard.json |
| Foundation of Nursing | 500 | 2026-10-19 17:33:27.960853+00 | 2026-10-19 17:33:31.40553+00 | Foundation_Tournament_Pool_500.json |
| Medical-Surgical Nursing | 500 | 2026-10-19 17:33:32.476858+00 | 2026-10-19 17:33:33.14435+00 | medsurg_tournament_500.json |

## Seeded-file match (by source column / filename evidence)
- `anat_bank_FINAL_1000_all_hard.json` -> live `Anatomy & Physiology` n=1000, source=`anat_bank_FINAL_1000_all_hard.json` **ALREADY SEEDED**.
- `Foundation_Tournament_Pool_500.json` -> live `Foundation of Nursing` n=500, source=`Foundation_Tournament_Pool_500.json` **ALREADY SEEDED**.
- `medsurg_tournament_500.json` -> live `Medical-Surgical Nursing` n=500, source=`medsurg_tournament_500.json` **ALREADY SEEDED**.
- `pharmacology_tournament_500.json` -> **NOT SEEDED / UNREADABLE (all-zero bytes)**. Live has no Pharmacology subject.
- `reproductive_health_500.json` -> **NOT SEEDED**. Live has no Reproductive Health subject.

## FON file vs live
- File: 500 rows. Live: 500 rows, same source filename. No evidence of FON rows in files missing from live beyond same-file match; pharmacology file unreadable so cannot compare. (Text-match by normalized stem not run against DB full table to avoid heavy read; source column gives strong identity.)

## 5-course table (files / live / after seeding / flag)
| Course | File rows (readable) | Live subject (exact) | Live rows | After seeding (expected) | <40 valid flag | Notes |
|---|---:|---|---:|---:|---|---|
| Pharmacology | 0 readable (file 421394B all-zero) | (none) | 0 | **BLOCKED** | **YES - BLOCKED S2/S6** | File corrupt/unreadable; cannot generate INSERTs. |
| FON | 500 | Foundation of Nursing | 500 | 500 (already seeded) | No | Already seeded. |
| Medsurg | 500 | Medical-Surgical Nursing | 500 | 500 (already seeded) | No | Already seeded. |
| Anatomy | 1000 | Anatomy & Physiology | 1000 | 1000 (already seeded) | No | Already seeded. |
| Reproductive Health | 500 | (none) | 0 | 500 if seeded | No (file has 500) | New subject spelling needs confirmation. |

## Storage estimate
- Current: ~2.42 MB for 2000 rows (~1.24 KB/row gross). Adding 500 RH rows ~0.62 MB; Pharmacology unknown until valid file supplied. Well under 500 MB free limit, but seed blocked by S6 for Pharmacology.