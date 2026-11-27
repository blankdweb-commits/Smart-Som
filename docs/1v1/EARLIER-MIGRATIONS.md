# EARLIER-MIGRATIONS (P2C review)

## 20261107000000_1v1_courses.sql (static review vs live)

### What it does
- Adds `competitive_matches.course text` + index `idx_cm_course(course, created_at desc)`.
- Replaces `_arena_board(p_count integer, p_course text default null)` to read `public.blitz_duel_questions` filtered by mapped subject (CASE mapping inside SQL), returns 40 random valid rows with **no correct answers**.
- Replaces `arena_answer` and `submit_competitive_answer` to grade against `blitz_duel_questions` using `cm.course` mapping; falls back to legacy NMCN/public.questions path when course is null.
- Replaces `_cm_serve_questions` to serve from `blitz_duel_questions` when all ids found there, else legacy `public.questions`.
- Replaces `arena_enqueue` to add `p_course text default null`, `INVALID_COURSE`, `NO_QUESTIONS`, adds `arena_queue.course` column/index, and pairs same-course only.
- Replaces `_arena_create_match_core`/wrapper to accept `p_course`, store `competitive_matches.course`, pass course to board.
- Replaces `arena_invite` with `(p_to_user uuid, p_stake integer default 2, p_course text default null)`, stores `arena_invites.course` column, 2-arg wrapper.
- Replaces `arena_invite_respond` to read invite course and pass to `arena_create_match`; NO_QUESTIONS leaves invite pending.
- Replaces `arena_invites_list` to include `course`.
- Grants: revokes old signatures; grants execute on board/enqueue/create/invite/respond/invites_list to authenticated/service_role.

### Gaps / risks vs current Round 5 decision
- **Source decision mismatch:** Round 5 says 1v1 gets questions ONLY from `src/data/flashcards/1v1-questions` seeded into `blitz_duel_questions`. 20261107 already targets `blitz_duel_questions` (good) but also keeps legacy null-course fallback to `public.questions` in grading/serve paths; Round 5 wants arena 1v1 not from public.questions - null-course fallback must be removed/explicitly INVALID_COURSE for arena 1v1 paths.
- **`_arena_bot_turn` not updated.** Live def still reads `public.questions` for correctness/bot answer. 20261107 does not touch it - **grading/bot gap**.
- **`submit_competitive_answer` has legacy fallback** to `public.questions` when course null/old ids; arena 1v1 should be blitz-only.
- **`_cm_serve_questions` fallback** to `public.questions` if ids not all in blitz - may be needed for other modes; needs careful scoping.
- **Mapping includes old seeded values** (`Pharmacology`, `Medsurg`, `Medical-Surgical Nursing`) and `Reproductive Health and Maternity Nursing`; Round 5 requires one explicit mapping, exact live spellings for existing subjects, new spellings confirmed by me. RH spelling in 20261107 (`Reproductive Health and Maternity Nursing`) is **not a live subject today** - must be confirmed.
- **Pharmacology file is all-zero/unreadable (P2A)** - cannot seed; course <40 valid rows => NO_QUESTIONS until valid file provided. Mapping exists but data missing.
- **Id alignment:** live `competitive_matches.question_ids` is `jsonb` array of text ids (sample ids like `m200s2-...`). `blitz_duel_questions.id` is `text`. **Compatible by type**. Seed must preserve/generate text ids compatible with match storage and answer functions.
- **Signature changes / PGRST203 risk:** adds `p_course` defaults to enqueue/create/core/invite; keeps wrappers for old signatures in some cases but drops/recreates others. Same-tx drop of old invite signature required to avoid overload ambiguity. Must assert exactly 1 overload post-migration.
- **Grants/search_path/SECDEF:** 20261107 sets `SECURITY DEFINER` and `SET search_path = public` on touched functions and grants to authenticated/service_role; it also has broad grants in places. Must match live owner/volatility and revoke PUBLIC/anon.
- **Invite course column:** 20261107 adds `arena_invites.course` additively if missing - OK.
- **Queue/match course columns:** 20261107 adds `competitive_matches.course` and `arena_queue.course` if missing; live currently has no course columns (P2C schema check) - additive OK.

## Live definition drift (vs docs/1v1/_live-v117-fns-now.json)
- Not re-diffed fully here; rollback rebuild must use **fresh live pg_get_functiondef** at draft-generation time. Any drift from `_live-v117-fns-now.json` must be reported.

## Function/line gaps where Arena still reads `public.questions` (live)
From live defs (`docs/1v1/_p2-live-fndefs.json`): `_arena_board`, `arena_answer`, `_arena_bot_turn`, `submit_competitive_answer`, `_cm_serve_questions` touch `public.questions`; others do not. All these need blitz-only path for Arena 1v1 (or explicit scoped behavior) per Round 5.
