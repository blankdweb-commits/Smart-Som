# LIVE READ-ONLY CHECKS

Date: 2026-11-23
Branch: fix/arena-investor-round
Scope: SELECT-only / read-only checks against live Supabase project ref `urhcvdcpxhxmmnavkcvd` (from `.env` `VITE_SUPABASE_URL`). No INSERT/UPDATE/DELETE/ALTER/DROP/GRANT/REVOKE/CREATE executed.

## 3a. v117 course-to-subject_id coverage (public.questions, live)

**v117 mapping source:** `scripts/migration-v117-arena-course-filter.sql:20-37` (`_arena_course_subjects`).

**Filter:** `exam_framework='NMCN' AND is_active=true AND question_text IS NOT NULL AND correct_answer IS NOT NULL AND options IS NOT NULL AND jsonb_typeof(options)='array' AND jsonb_array_length(options)>=2`

| Course (client key) | Mapped subject_id(s) | Active shape-valid NMCN count | Total | <40? |
|---|---|---:|---:|---|
| Pharmacology | `Pharmacology`=100<br>`Pharmacology in Midwifery`=399 | 100 + 399 | **499** | No |
| FON | `Foundation of Nursing`=0<br>`Fundamentals of Nursing`=0 | 0 + 0 | **0** | **YES - FLAG** |
| Medsurg | `Medical-Surgical Nursing IV`=484<br>`Medical Surgical`=50<br>`Medical-Surgical Nursing`=0 | 484 + 50 + 0 | **534** | No |
| Anatomy | `Applied Anatomy and Physiology`=345<br>`Anatomy & Physiology`=0 | 345 + 0 | **345** | No |
| Reproductive Health | `Reproductive Health III`=496<br>`Reproductive Health Conditions`=170<br>`Reproductive Health and Maternity Nursing`=0 | 496 + 170 + 0 | **666** | No |

**Flags / STOP conditions:**
- **CRITICAL/HIGH for v117 readiness:** `FON` has **0** mapped active shape-valid NMCN questions. v117 would return `NO_QUESTIONS` for FON on live data as-is, breaking that course. Mapping is clear in code but live data does not cover it; do not apply v117 live until FON coverage exists or mapping is revised with evidence.
- Subject names behind each `subject_id` are the `subject_id` values themselves as stored in `public.questions.subject_id` (text). No ambiguous mapping found; counts were taken directly by `subject_id`.

## 3b. Anonymous sign-ins (live auth config, read-only)

- `GET /auth/v1/settings` (service-role key, read-only): `external.anonymous_users = false`, `disable_signup=false`, `mailer_autoconfirm=true`, `email=true`, `phone=false`.
- `auth.users` counts (SELECT only): `total=60, anon=0, non_anon=60`.

**Finding:** Anonymous sign-ins are **disabled** on live; no anonymous users exist currently.

## 3c. Arena RPC execute grants (anon vs authenticated)

Live `information_schema.routine_privileges` (SELECT only):

| Routine | anon | authenticated | postgres | service_role |
|---|---:|---:|---:|---:|
| arena_answer | - | EXECUTE | EXECUTE | EXECUTE |
| arena_create_match | - | EXECUTE | EXECUTE | EXECUTE |
| arena_enqueue | - | EXECUTE | EXECUTE | EXECUTE |
| arena_invite | - | EXECUTE | EXECUTE | EXECUTE |
| arena_invite_respond | - | EXECUTE | EXECUTE | EXECUTE |
| arena_leave_queue | - | EXECUTE | EXECUTE | EXECUTE |
| arena_ready | - | EXECUTE | EXECUTE | EXECUTE |
| arena_settle | - | EXECUTE | EXECUTE | EXECUTE |
| arena_start | - | EXECUTE | EXECUTE | EXECUTE |
| arena_state | - | EXECUTE | EXECUTE | EXECUTE |

**Finding:** `anon` has **no EXECUTE** on these arena RPCs; only `authenticated`, `postgres`, `service_role`. All inspected arena functions are `SECURITY DEFINER` owned by `postgres`. Current live signatures: `_arena_board(p_count integer)`, `_arena_create_match_core(p_mode text, p_stake integer, p_opponent_id uuid, p_bot text, p_practice boolean)`, `arena_create_match(... same 5 args)`, `arena_enqueue(p_mode text, p_stake integer, p_format text)`, `arena_answer(p_match_id uuid, p_question_index integer, p_selected text, p_double boolean, p_skipped boolean)` - **no `p_course` on live**.

## 3d. E2E suites target project + data mutation risk

**Project target:** Both `scripts/e2e-arena.mjs` and `scripts/e2e-blitz-duel.mjs` load `.env` via `scripts/e2e-utils.mjs:loadEnv()` and use `VITE_SUPABASE_URL`, `VITE_SUPABASE_ANON_KEY`, `SUPABASE_SERVICE_ROLE_KEY`; arena also uses `SUPABASE_ACCESS_TOKEN` for Management API SQL clock fast-forward. `.env` points to live ref `urhcvdcpxhxmmnavkcvd`.

| Suite | Target | Creates/writes | Cleanup behavior | Risk |
|---|---|---|---|---|
| `npm run e2e:arena` (`scripts/e2e-arena.mjs`) | **LIVE project** (same .env) | Creates auth users via `admin.auth.admin.createUser` (`@test.local`, `arena-*` tag, confirmed), sets profiles `is_activated`, seeds SC via `_sc_apply`, calls arena RPCs creating `competitive_matches`, `competitive_match_answers`, `arena_queue`, ledger/escrow rows, fast-forwards match clock via Management API SQL | `finally` attempts `admin.auth.admin.deleteUser(u.id)` for created users; also deletes queue rows in-flow; comment says "never leave a scratch match, queue row or user behind" but cleanup is best-effort and does not explicitly delete all match/answer/ledger rows by ID (user delete may cascade depending on FKs). | **HIGH - mutates live DB** (coins, matches, answers, queue, users). Run only with explicit approval. |
| `npm run e2e:blitz-duel` (`scripts/e2e-blitz-duel.mjs`) | **LIVE project** (same .env) | Creates auth users (`@test.local`, `blitz-*`), seeds SC via `_sc_apply`, calls blitz handlers that create `blitz_duels`/rate-limit/settlement rows | `finally` deletes `blitz_duel_rate_limits`, `blitz_duels` by user, then `admin.auth.admin.deleteUser`; best-effort catches. | **HIGH - mutates live DB** (coins, duels, users). Run only with explicit approval. |

**Evidence (file:line):** `scripts/e2e-arena.mjs:39-49,96-114,1456-1475`; `scripts/e2e-blitz-duel.mjs:50-57,85-140,384-395`; `scripts/e2e-utils.mjs:5-19`.
