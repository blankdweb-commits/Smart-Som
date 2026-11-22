# SECURITY-NOW (Investor Round Phase 1, read-only)

**Date:** 2026-11-22  
**Branch:** `fix/arena-investor-round` (created from current branch; no pre-existing files staged/stashed/reset/committed)  
**Scope:** Read-only code/DB-metadata audit. No live DB writes, no migrations applied, no fixes applied.  
**Evidence:** Repo code inspection, Supabase Management API read-only SQL (`select`, catalog, `pg_get_functiondef`, `pg_get_viewdef`), `docs/1v1/_q-*.json`, `docs/1v1/_d-*.json`, `docs/1v1/_arena-fn-*.json`, `docs/1v1/_npm-audit.json`. Secrets/tokens were not written to this report.

## CRITICAL

| ID | Severity | Finding | Evidence | Impact | Recommended next action (Phase 2, after "go") |
|---|---|---|---|---|---|
| D-SEC-01 | CRITICAL | Exposed SECURITY DEFINER session functions trust caller-supplied `p_user_id/p_session_id` with no `auth.uid()` ownership check. | Live defs in `docs/1v1/_q-exposed-defs.json`: `register_session` revokes active sessions for `p_user_id` and inserts row; `register_session_soft` upserts by `session_id` and sets active; `revoke_session` revokes by user/session/device args; `touch_session` updates `last_seen` by args; `session_is_active` returns active flag by args. All `SECURITY DEFINER`, `search_path=public`, exposed to anon/authenticated in grant snapshot. | Any caller with execute privilege can manipulate session state for arbitrary users (session invalidation/hijack primitives depending on app enforcement). | Revoke anon/auth execute where not needed; require `auth.uid() = p_user_id` or derive user from JWT; add tests. Migration+rollback only. |
| D-SEC-02 | CRITICAL | npm dependency audit reports 21 vulnerabilities (1 critical, 14 high, 4 moderate, 2 low). | `docs/1v1/_npm-audit.json` (`npm audit --json`, 2026-11-22). | Known vulnerable packages may create runtime/supply-chain risk depending on reachability. | Triage advisories for runtime reachability; patch/upgrade in dedicated change; rerun audit/build/tests. |

## HIGH

| ID | Severity | Finding | Evidence | Impact | Recommended next action |
|---|---|---|---|---|---|
| A1/D-SEC-03 | HIGH | Arena wrong-course behavior: client sends selected course, but live DB arena create/enqueue/board functions have no course filter/parameter. | Client: `src/pages/Rumble.jsx` passes `selectedCourse` to `arenaCreateMatch` and `arenaEnqueue`; `src/context/AppContext.jsx` sends `p_course` to `arena_create_match` and `arena_enqueue`. Live DB: `arena_create_match(p_mode,p_stake,p_opponent_id,p_bot,p_practice)`, `_arena_create_match_core(...)` same args, `arena_enqueue(p_mode,p_stake,p_format)`, `_arena_board(p_count)` - no course arg. `_arena_board` selects from `public.questions` where `exam_framework='NMCN'` only; no subject/course filter. `arena_answer` also reads `public.questions`. Evidence: `docs/1v1/_arena-fn-sigs.json`, `docs/1v1/_q-arena-overloads.json`, `docs/1v1/_arena-fn-defs.json`. | Selected course (e.g. Pharmacology) is ignored; players can receive unrelated NMCN questions, matching "picked Pharmacology, got Reproductive Health/other" symptom. | Decide canonical source/mapping: filter `public.questions` by course/subject or migrate arena to `blitz_duel_questions` with safe mapping. Migration+rollback, signature compatibility, e2e. |
| D-SEC-04 | HIGH | Broad table grants to `anon/authenticated` coexist with RLS; security depends entirely on complete RLS/policies. | `docs/1v1/_q-sensitive-grants.json`: anon/auth have broad privileges including DELETE/INSERT/UPDATE/TRUNCATE/REFERENCES/TRIGGER on many sensitive tables (profiles, smart_coin_ledger, transactions, duels, competitive_matches, user_sessions, anonymous_spectators, study/community tables). RLS enabled on sampled tables, but grant surface is wide. | Missing/weak RLS policy or SECURITY DEFINER path can become data exposure/mutation; weak defense-in-depth. | Reduce grants to least privilege; audit RLS before tightening. Migration+rollback only. |
| D-SEC-05 | HIGH | Exposed SECURITY DEFINER functions with caller-supplied user IDs and no `auth.uid()` check (non-session). | `docs/1v1/_d-exposed-summary.json`, `_q-exposed-defs.json`: `_has_crown(p_user)`; `bump_group_quiz_streak(p_group_id,p_user_id)`; `get_course_difficulty_status/get_one_course_difficulty_status`; `lecture_note_attempt(p_user,...)`; `record_course_difficulty_correct`; `record_question_seen`. All SECURITY DEFINER, exposed to anon/auth in prior audit. | Potential unauthorized reads/writes/state mutation for other users, depending on function bodies. | Review each def for authorization; bind to `auth.uid()` or restrict execute to service_role. |
| D-SEC-06 | HIGH | `public.v_competitive_base` view has `reloptions null` (not `security_invoker=true`). | Live catalog: `v_competitive_base` def `SELECT id AS user_id, smart_coins AS sc_balance, _competitive_partials(id) AS parts FROM profiles p;`, `reloptions null`. Other views `community_feed`, `community_profiles` have `security_invoker=true`. `docs/1v1/_q-vcomp.json`. | View runs with owner privileges unless security_invoker; may bypass intended RLS depending on owner/grants and expose profile balances/partials. | Confirm intended access; set `security_invoker=true` if safe or restrict grants/columns. |

## MEDIUM

| ID | Severity | Finding | Evidence | Impact | Recommended next action |
|---|---|---|---|---|---|
| A1-M01 | MEDIUM | A1 checks b/c/d: no duplicate arena overloads; `blitz_duel_questions` has only 3 subjects and is not used by live arena board/answer; `public.questions` contains NMCN rows across many subjects/courses. | `_q-arena-overloads.json` shows single signatures. `_q-blitz-subjects.json`: Anatomy & Physiology 1000, Foundation of Nursing 500, Medical-Surgical Nursing 500; no Pharmacology/Reproductive Health. `_q-questions-dist.json` shows many NMCN subject/course rows. Live arena uses `public.questions`. | Wrong-course symptom likely from unfiltered NMCN pool, not blitz mistagging; blitz bank incompleteness is separate product gap. | Decide canonical arena question source and course-to-subject mapping; audit mistagged `public.questions` rows for affected courses. |
| B1-M01 | MEDIUM | Arena is not the landing page by route/layout design. | `src/App.jsx`: `/` -> `RootRedirect` (loading -> PageLoader; session -> `/dashboard`; no session -> `Landing`). `/rumble` is top-level route outside `Layout` and not wrapped by `RequireAuth`; `/xp-hall` redirects to `/rumble`. `src/components/Sidebar.jsx` has `SC War Hall -> /rumble`. | Users land on dashboard/landing, not Arena; discoverability depends on nav. | Product decision: add explicit CTA/onboarding/route entry if desired; do not silently change default authenticated landing. |
| C1-M01 | MEDIUM | Login/guest access is split: most routes behind `RequireAuth`; `/rumble` and `/anonymous` are public. Anonymous guest preview exists; no `is_anonymous` client gating found. | `src/components/RequireAuth.jsx` checks only `session/loadingAuth`, redirects unauthenticated to `/login`. `src/App.jsx` wraps app routes in `RequireAuth`; `/rumble` unwrapped; `/anonymous` and `/anonymous/:id` unwrapped for guest preview. `src/pages/AnonymousRoom.jsx` contains guest preview token/stream/gate constants. Repo grep found no `is_anonymous`/`isAnonymous` checks. | Anonymous Supabase users (if enabled) would pass `RequireAuth` unless separately blocked. Public routes need explicit server-side authorization/RLS. | Confirm Supabase anonymous-auth setting in dashboard; add explicit `session.user.is_anonymous` policy where needed; ensure public routes expose only intended preview data. |
| D-SEC-07 | MEDIUM | `admin_set_activation`/`admin_set_role` are SECURITY DEFINER without `auth.uid()` but call `is_admin()/my_role()` and have guards. | Defs show admin checks and super_admin protections; no `auth.uid()` reference; exposed to anon/authenticated by grant snapshot. | Lower immediate risk than session funcs, but still privileged RPCs with broad execute surface. | Restrict execute to authenticated/admin role as appropriate; audit `is_admin()/my_role()` implementation. |
| D-SEC-08 | MEDIUM | Payments/webhook handlers show signature/idempotency/amount checks, but deployed config/replay tests not verified live. | `api/payments-webhook.js`: HMAC SHA512, constant-time compare, invalid-signature rejection; idempotency by reference/payment/tx; amount mismatch checks; service-role Supabase. `api/verify-payment.js`: bearer/user checks, Paystack verify, amount validation, idempotent writes. No live webhook replay test performed. | Logic appears defensive in code; misconfiguration/secret handling/edge cases could still affect payment integrity. | Confirm Paystack secret rotation, raw-body verification in deployed runtime, idempotency uniqueness constraints, and audit logs. |
| D-SEC-09 | MEDIUM | Storage buckets mix public/private; no new storage changes made. | Buckets: `avatars,branding,sounds,uploads` public; `receipts,disputes-proof` private (`docs/1v1` storage query evidence). Prior v116 work remediated view security; storage policies not changed in this round. | Public bucket objects readable by design; sensitive files must never be stored there. | Verify storage policies in dashboard/SQL; ensure receipts/disputes remain private; audit object paths for PII. |

## LOW

| ID | Severity | Finding | Evidence | Impact | Recommended next action |
|---|---|---|---|---|---|
| D-SEC-10 | LOW | `profiles` has RLS policies but anon/auth retain broad table privileges. | `profiles` grants include broad privileges for anon/auth in sampled grant output; policies allow own select/update and admin read (`_q-sensitive-policies-compact.json`, `_q-sensitive-grants.json`). | Residual over-privilege; future policy mistakes could expose PII. | Tighten grants to minimum needed; keep PII columns out of public views/RPCs. |
| D-SEC-11 | LOW | Read-only audit artifacts in `docs/1v1` include DB metadata snapshots; review before commit for sensitivity. | Generated `_q-*`, `_d-*`, `_arena-fn-*`, `_exposed-*` files contain schema/defs/policy metadata. | Low risk if schema-only; avoid adding secrets/user PII. | Keep artifacts minimal; do not commit secrets or user rows. |

## A1 - Wrong-course diagnosis (read-only)

**Reported symptom:** User picked Pharmacology, got Reproductive Health.

- **(a) Caller not sending course:** Not primary cause. `Rumble.jsx` passes `selectedCourse` to `startVsBot`/`arenaCreateMatch`/`arenaEnqueue`. `AppContext.jsx` sends `p_course` to both RPCs.
- **(b) DB default/no filter when course null:** Confirmed effective behavior. Live `arena_enqueue` accepts only `(p_mode,p_stake,p_format)`; live `arena_create_match/_arena_create_match_core` accept no course; `_arena_board` selects 40 random NMCN questions from `public.questions` with `exam_framework='NMCN'` only. `arena_answer` grades against `public.questions`.
- **(c) Old/duplicate overload missing course filter:** No duplicate overloads found for `arena_create_match` or `arena_enqueue`. Single live signatures are missing course support.
- **(d) Mistagged rows in `blitz_duel_questions`:** Not indicated as live arena source. `blitz_duel_questions` has 3 subjects only and is not referenced by live arena board/answer defs.

**Conclusion:** Most plausible cause is contract drift: client sends `p_course`, but live arena RPCs/board ignore course and draw from unfiltered NMCN `public.questions`, so any NMCN subject (including Reproductive Health) can appear.

## A2 - Production data change confirmation

- Investigation used read-only code inspection, `git` inspection, `npm audit --json`, and Supabase Management API read-only SQL/catalog selects/`pg_get_functiondef`/`pg_get_viewdef`.
- No `INSERT/UPDATE/DELETE/ALTER/DROP/TRUNCATE/GRANT/REVOKE` statements were executed for this audit.
- Existing uncommitted files were left untouched. `fix/arena-investor-round` was created; no pre-existing files staged.

## B1 - Arena not currently landing page

- `/` resolves through `RootRedirect`: authenticated -> `/dashboard`, unauthenticated -> `Landing`, loading -> `PageLoader`.
- `/rumble` is mounted as a top-level route outside `Layout` and outside `RequireAuth`; `/xp-hall` redirects to `/rumble`.
- Sidebar contains `SC War Hall -> /rumble`, but no default route points to Arena.
- Result: Arena is reachable but not primary/default entry.

## C1 - Login and guest/anonymous access (as-is)

- **RequireAuth:** `src/components/RequireAuth.jsx` blocks render until auth loaded; if no `session`, redirects to `/login` with `from`. No `is_anonymous` check.
- **Protected routes:** Dashboard/wallet/community/study groups/live events/admin/settings/payments/lecture/etc. wrapped in `RequireAuth` inside `Layout`.
- **Public routes:** `/`, `/login`, `/signup`, `/rumble`, `/anonymous`, `/anonymous/:id`, legal pages. Anonymous room is intentionally public for guest preview/deep link.
- **Anonymous/guest behavior:** `AnonymousRoom.jsx` includes guest preview token/stream/storage/gate logic (`guest-preview-*`, 5-minute preview, signup gate). No client-side `session.user.is_anonymous` checks found by grep.
- **Profiles/friends/wallet:** profile data loaded via `AppContext`/Supabase; wallet routes behind `RequireAuth`. `profiles` RLS allows own select/update and admin read; broad grants remain (D-SEC-04/D-SEC-10).

## D1-D10 security pass summary

- **D1 Inventory/sensitive surfaces:** profiles, sessions, smart_coin_ledger/transactions, duels/competitive matches/arena queue, question_attempts, anonymous spectators/passes, study/community, storage buckets, payments/webhooks.
- **D2 RLS/grants:** RLS enabled on sampled sensitive tables; grants overly broad for anon/authenticated on many tables.
- **D3 Exposed SECURITY DEFINER auth gaps:** session functions and several user-id-arg functions lack `auth.uid()` binding; admin role setters have admin checks but broad execute grants.
- **D4 View security:** `v_competitive_base` lacks `security_invoker=true`.
- **D5 Storage:** public/private bucket split as expected; no storage policy change in this audit.
- **D6 Payments:** webhook signature constant-time compare + idempotency + amount checks present in code; deployed config/replay not live-verified.
- **D7 Client auth assumptions:** RequireAuth session-only; no `is_anonymous` guard.
- **D8 Dependencies:** npm audit 21 vulns including 1 critical.
- **D9 Evidence/logging:** read-only artifacts saved under `docs/1v1/_q-*`, `_d-*`, `_arena-fn-*`, `_exposed-*`.
- **D10 Production safety:** no live DB changes made; fixes require migration+rollback and explicit "go".

## Audit commands/evidence (read-only)

- `git status --short` / `git checkout -b fix/arena-investor-round`
- Code inspection: `src/App.jsx`, `src/components/RequireAuth.jsx`, `src/pages/Rumble.jsx`, `src/context/AppContext.jsx`, `src/pages/AnonymousRoom.jsx`, `api/payments-webhook.js`, `api/verify-payment.js`
- Supabase Management API read-only SQL: `pg_proc/pg_class/pg_policies/information_schema/storage.buckets`; `pg_get_functiondef` for arena/exposed functions; `pg_get_viewdef` for `v_competitive_base`; blitz/questions subject counts.
- `npm audit --json` -> `docs/1v1/_npm-audit.json`
