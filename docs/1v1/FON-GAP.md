# FON GAP (read-only)

Date: 2026-11-23
Branch: fix/arena-investor-round
Scope: live SELECT-only investigation. No inserts/updates. No v117 mapping changes.

## 1a. public.questions - NMCN, active, shape-valid, FON-like names/tags

Search (ILIKE on subject_id): `%fundament%`, `%foundation%`, `%basic nursing%`, `%nursing process%`, `%health assessment%`.

| subject_id | subject name (same as subject_id) | NMCN active shape-valid count |
|---|---|---:|
| Fundamentals of Nursing | Fundamentals of Nursing | **0** |

**Reason:** 715 active rows exist but `exam_framework IS NULL` (not NMCN).

## 1b. Same FON-like subjects - inactive or non-NMCN counts

| subject_id | exam_framework | is_active | count |
|---|---|---:|---:|
| Fundamentals of Nursing | NULL | true | 715 |
| Fundamentals of Nursing | NULL | false | 97 |

No rows found for "Foundation of Nursing", "Basic Nursing", "Nursing Process", "Health Assessment" subject_ids in `public.questions`.

## 1c. blitz_duel_questions - subject names and counts only

| subject | count |
|---|---:|
| Anatomy & Physiology | 1000 |
| Foundation of Nursing | 500 |
| Medical-Surgical Nursing | 500 |

## 1d. Two unseeded question files (earlier work, "garbled tags")

Found in repo (untracked folder): `drive-download-20260913T080309Z-1-001/`

| File | Rows | Subject(s) in file | Course/topic | Notes |
|---|---:|---|---|---|
| `medical_surgical_nursing_questions_fixed.json` | 360 | Medical-Surgical Nursing | Medsurg | User described as unseeded/garbled tags earlier; I did not inspect/correct content; **insert nothing**. |
| `pharmacology_iii_final_qbank.json` | 618 | Pharmacology III | Pharmacology | Same; **insert nothing**. |

Other files in same folder (not requested as unseeded targets): community_health_nursing_i_questions_fixed.json, foundation_of_nursing_iv_questions_fixed.json, nutrition_and_dietetics_questions.json, politics_and_governance_in_nursing_questions.json, reproductive_health_questions_final.json, research_methodology_questions_fixed.json.

## 1e. Where each 1v1 course lives today

| Course (1v1 picker) | public.questions subject_ids (NMCN, active, shape-valid) | Count | blitz_duel_questions subject | Blitz count | Status |
|---|---|---:|---|---:|---|
| Pharmacology | Pharmacology=100; Pharmacology in Midwifery=399 | 499 | - | 0 | In major bank |
| FON | Foundation of Nursing=0; Fundamentals of Nursing=0 (NMCN-shape-valid filter) | 0 | Foundation of Nursing | 500 | **Gap in major bank; exists in blitz bank** |
| Medsurg | Medical-Surgical Nursing IV=484; Medical Surgical=50; Medical-Surgical Nursing=0 | 534 | Medical-Surgical Nursing | 500 | In major bank |
| Anatomy | Applied Anatomy and Physiology=345; Anatomy & Physiology=0 | 345 | Anatomy & Physiology | 1000 | In major bank |
| Reproductive Health | Reproductive Health III=496; Reproductive Health Conditions=170; Reproductive Health and Maternity Nursing=0 | 666 | - | 0 | In major bank |

## 1f. Options (DO NOT change v117 mapping now)

| Option | Description | Pros | Cons/Risks | Recommendation |
|---|---|---|---|---|
| (a) Map FON to other `public.questions.subject_id`s found | Add `Fundamentals of Nursing` to v117 FON mapping **only if** rows are made NMCN+shape-valid or filter adjusted deliberately | Uses major bank; keeps one feed | Current 715 rows are `exam_framework NULL` (not NMCN) and v117 requires NMCN+shape-valid; mapping alone insufficient without data normalization. Risk of mixing non-NMCN content. | Not now without data review/normalization plan. |
| (b) FON comes from blitz bank | Serve FON from `blitz_duel_questions` subject "Foundation of Nursing" (500 rows) | Immediate 500-question coverage | Different table/schema/grading/feed; conflicts with "major bank only" direction and v117 design; requires dual-source architecture and careful grading/review parity. | Not recommended unless product accepts dual-source. |
| (c) Hide FON in picker until 40+ NMCN questions exist | Temporarily remove/disable FON in `src/data/courses.js` / Rumble picker until major-bank NMCN coverage >=40 | Honest, no wrong-course/mixed-source risk | Reduces course offering; needs UX/copy. | **Recommended short-term**. Then normalize/import FON into `public.questions` as NMCN shape-valid and restore picker. |

**Recommendation:** **(c) short-term hide/disable FON** until major-bank NMCN coverage exists; plan a separate data-normalization/import task to bring Fundamentals/Foundation of Nursing into `public.questions` with `exam_framework='NMCN'`, active, shape-valid fields. Do not silently remap to null-framework data.
