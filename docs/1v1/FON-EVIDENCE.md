# FON MAPPING EVIDENCE (Round 4 addendum A) - PENDING USER DECISION

Date: 2026-11-23
Scope: SELECT-only live investigation. **No v117 draft change applied yet.** Prepared separate file `scripts/drafts/v117-fon-block.sql` marked PENDING USER OK.

## 2a. Fundamentals rows

| Field | Value |
|---|---|
| subject_id | Fundamentals of Nursing |
| subject name | Fundamentals of Nursing (subject_id) |
| active count | 715 |
| inactive count | 97 |
| active shape-valid count (v117 shape check) | 715 |
| exam_framework | NULL for all Fundamentals rows (715 active, 97 inactive) |

### exam_framework distribution (all public.questions)
- NMCN: 8562
- NULL: 6483
- NCLEX: 195

### FON-like subjects found
- Fundamentals of Nursing | exam_framework=NULL | is_active=false | n=97
- Fundamentals of Nursing | exam_framework=NULL | is_active=true | n=715

### Provenance / columns
- questions columns present: id, course_id, subject_id, topic_id, subtopic_id, concept_id, difficulty, question_type, exam_framework, question_text, options, correct_answer, explanation, hint, source, metadata, is_active, created_at
- no reviewed/approved flag column observed; `source` present. Source distribution: Nursing 200-Level (v2) - fon=715, Nursing 200-Level=97
- created_at range: 2026-09-03T15:44:39.536927+00:00 to 2026-09-13T20:23:31.899772+00:00

### Sample stems (first 80 chars, 10)
1. What is the primary purpose of range-of-motion exercises in a patient with impai
2. Which type of traction involves applying force directly to a bone through a pin 
3. A patient with prolonged immobilization develops reduced movement around a joint
4. Which principle best explains why active range-of-motion exercises are generally
5. A nurse moves a patient's stiff shoulder gently until resistance is encountered.
6. Why is correct alignment particularly important when a patient is receiving trac
7. A traction rope is found rubbing against part of the bed and the prescribed weig
8. Which finding most strongly suggests neurovascular compromise in an extremity un
9. Why does skeletal traction generally provide a more direct application of force 
10. Which situation best illustrates the purpose of traction in fracture management?

### Duplicate-by-text vs blitz FON
- blitz_duel_questions subject "Foundation of Nursing" count: 500
- Normalized question_text duplicates Fundamentals(public.questions) vs Foundation of Nursing(blitz_duel_questions): **0**

## 2b. Arena functions reading public.questions + exam_framework filter

| Function | Filters exam_framework='NMCN'? | Risk for FON NULL rows |
|---|---|---|
| `_arena_board(p_count integer)` | Yes (`docs/1v1/_live-fn-_arena_board__p_count_integer.sql:16`) | would exclude FON |
| `_cm_serve_questions(p_ids jsonb)` | Yes (:22) | would not serve/explain FON |
| `arena_answer(...)` | Yes (:47) | would reject grading (NO_ANSWER_KEY path) |
| `_arena_bot_turn(p_match_id,p_index)` | Yes (:41) | bot could not answer FON |
| `submit_competitive_answer(...)` | Yes (:56) | would reject grading |
| `_arena_review` | uses served/answer path - verify with above | potential inconsistency |

**Conclusion:** FON NULL-framework rows cannot be safely mapped unless all these read/grading/serve paths accept the FON exception consistently. No row UPDATE.

## 2e. Final mapping table (current live, no change applied)

| Course | subject_id | subject name | filter rule (live/v117 draft) | active shape-valid count |
|---|---|---|---|---|
| Pharmacology | Pharmacology; Pharmacology in Midwifery | same | NMCN + shape-valid | 499 |
| FON | Foundation of Nursing; Fundamentals of Nursing | same | v117 draft currently NMCN + shape-valid | 0 (live major bank) |
| Medsurg | Medical-Surgical Nursing IV; Medical Surgical; Medical-Surgical Nursing | same | NMCN + shape-valid | 534 |
| Anatomy | Applied Anatomy and Physiology; Anatomy & Physiology | same | NMCN + shape-valid | 345 |
| Reproductive Health | Reproductive Health III; Reproductive Health Conditions; Reproductive Health and Maternity Nursing | same | NMCN + shape-valid | 666 |

**Pending decision:** "FON OK" = prepare draft allowing Fundamentals rows with `exam_framework IS NULL` (and only that subject exception) across all arena read/grade functions. "FON HIDE" = hide/disable FON in picker until normalized. No change made to v117 mapping yet.
