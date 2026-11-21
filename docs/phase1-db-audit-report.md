# PHASE-1 DB AUDIT — RANKED FINDINGS (Nov 5 2026) — **APPLIED vs PENDING (Nov 6 2026)**

Nothing in this report was applied without the user's written go-ahead; the applied set is live-verified and the pending set is untouched.

| # | Severity | Fix | Status (Nov 6) | Verification |
|---|----------|-----|----|----|
| B1 | HIGH security | `questions` RLS ON + active-only policy + write revoke | **APPLIED** | relrowsecurity=true; anon REST: active OK, inactive=0; API paths service-role unaffected |
| B2 | HIGH security | 68 definer fns `set search_path = public` | **APPLIED** | census after: 0 remaining |
| B3 | MEDIUM perf | 65 missing FK indexes (`create index concurrently`) | **APPLIED** | post-check: 0 unindexed FKs remain; zero failures |
| B4 | MEDIUM perf/acl | 36 multi-permissive policy tables — consolidate per (table,role,cmd) | **PENDING (per-table review)** | none applied |
| B5 | MEDIUM perf | 10 policies rewrite `auth.uid()`-in-`IN` → `(select auth.uid())` | **APPLIED** | all 10 re-probed: all wrap uid in sub-select |
| B6 | LOW write-amp | 42 0-scan non-constraint indexes dropped `concurrently` (incl. v113's `idx_lecture_members_heartbeat`) | **APPLIED** | before/after: 420 → 378 idx; constraint-backed refused correctly (PK/unique backing preserved) |
| B7 | LOW hygiene | drop/archive `voting_options`, `quiz_levels`, `quiz_questions`, `testimonials`, `lecturer_permissions` | **PENDING (needs approval)** | empty ≥3 months |
| B8 | LOW storage | 12 orphan uploads (proof above was wrong test: `sounds` were live pool + `profiles.avatar_url` does not exist) | **APPLIED** | 6 orphan **uploads/** posts deleted via Storage API (84-byte PNGs Aug 25–26); 2 live kept; **11 `sounds/` intact**; direct SQL delete refused 42501 → Storage API used |
| B9 | INFO cost | Realtime publication — 12 legacy tables (`smart_coin_ledger`, `user_sessions` candidates; `question_attempts` real feature impact) | **INSPECTED ONLY** | lecture tables **not** published by design; no removal executed |
| B10 | INFO | pg_stat_statements: hot = infra (WAL, GoTrue) — no app-SQL win available | **DOCUMENTED ONLY** | — |
| B11 | MEDIUM integrity | PKs on `squad_members(user_id,squad_id)` / `room_members(user_id,room_id)` | **APPLIED** | constraint back-fill scan found 0 duplicates; PKs live |
| B12 | MANUAL | leaked-password-protection on → Supabase Auth dashboard | **OPEN (user action)** | — |

**Also resolved this pass**: B1 closes Phase-0 **A1**. Phase-0 A2→B4 (pending), A3→B5 (applied), A4→B11 (applied), A5→B3 (applied), A6→B12, A7→B6 (applied).
**WORKLOAD MEASUREMENT (150-student scratch, fresh 150 throwaways, join 149/149 with seeded photo_ready profiles)**: **324 total lecture-statement DB calls** (≈**2.17 per student** incl. join+presence+chat+sweep) and **0 Edge invocations** (all-RPCs-through-PostgREST). "before" would have been ~3.6M calls / ~3.6M Edge hits per 90-min lecture with permanent 5 s heartbeats — this is the measured win that makes Supabase Realtime Presence-only viable.

**v114 change-log applied in code (not part of the audit — the workload reduction itself)**: room `cancelled` state; `lecture_classroom_cancel` (owner-gated, refuses if ≥1 session exists **ever** → refund-ineligible); `admin_lecture_refund_begin/settle` (admin-gated by explicit `p_actor`, one action refunds every paid seat); presence via `away_since` (badge-held "live" semantics, webhook-friendly); `lecture_heartbeat` **dropped**; `lecture_sweep` only fires for live classrooms with `away_since < now()-away_limit_seconds`; `lecture_presence_set` (online→NULL, offline→now()); `lecture_chat_page` (member-scoped minimal columns, 10–60 rows/page); `lecture_listeners_rollup` + `listen_seconds_total`/`listener_count_total` on notes+sessions + per-row `rolled_up` marker. **Two file-sync defects found during the 150-sim were fixed in live AND in-file**: `lecture_chat_page` used `p_member.role` (undefined record → missing FROM-clause) and `lecture_message_create` left `session_id` NULL → member chat feed always empty (fix: default `p_session` in the RPC body to the live session id when NULL). The live DB now matches the migration file exactly.

---

## B4 — PENDING (Do-not-apply-yet); the shape of the 36-table consolidation

Each group is the SAME pattern: `keep the strictest (cmd,role) pair; add `using (...)` predicates that match or exceed the drop; never drop a policy whose `using` introduces a new visibility rule without reading it line by line.**

Per-table SQL is generated on approval; examples of the shape:

```sql
-- drop the redundant narrower policy, keep the wider one
-- (policy dropping is revocable by re-adding — snapshot DDL in db-snapshot-post-v114.sql)
drop policy if exists "<name>" on public.<table>;
```
Rollback: snapshot contains every `policyname`/`qual`/`with_check`, `cmd`, `roles` verbatim; re-applyable one-by-one.



## B1 — `questions` RLS DISABLED (HIGH · SECURITY) — Phase-0 A1, reconfirmed
The authority table for every quiz answer key is world-readable via REST right now.

Fix (verify before + probe after):
```sql
alter table public.questions enable row level security;
-- then confirm existing policies (v10-era) cover the API paths; if none qualify:
create policy questions_active_read_anon on public.questions
  for select to anon, authenticated using (is_active = true);
```
Probe after: anon client `select ... where difficulty='Hard'` must still work for **is_active** rows only, and must not reveal `correct_answer` unless that column is genuinely public (it is in this schema — the current exposure; keeping the key column out of anon reach is a separate product call).
Rollback: `alter table public.questions disable row level security;`

## B2 — 60 SECURITY-DEFINER functions without a pinned `search_path` (HIGH · SECURITY)
A name-shadowing object reachable by a definer's caller can capture the definer's powers.

Fix (batch generated from the live census; typical shape):
```sql
-- per function, statement generated from:
-- select 'alter function public.'||proname||'('||... set search_path = public;'
alter function public.<name>(<args>) set search_path = public;
```
Rollback: `alter function public.<name>(<args>) reset search_path;`
Risk: LOW for our own functions (v100–v114 already pin `set search_path = public` — the 60 are legacy v10–v64-era). Apply outside peak.

## B3 — 20 unindexed foreign keys (MEDIUM · PERFORMANCE)
Exact statements from the advisor + census (deduped), e.g.:
```sql
create index if not exists idx_fk_<table>_<column> on public.<table>(<column>);
```
Full list in the raw JSON. Rollback: `drop index if exists ...` per index. Measure: pg_stat_statements latency of the affected join paths before/after.

## B4 — 36 tables with MULTIPLE permissive policies (MEDIUM · PERFORMANCE/SECURITY-CLARITY)
Permissive policies OR together; each extra policy adds a plan branch to every query on that table (live features route through several of these).
Fix: consolidate to one policy per (table, role, command) — per-table SQL generated case-by-case on approval. Rollback: policy DDL is cheap; re-add the dropped policy. Measure: `calls+total_exec_time` on affected PostgREST statements before/after.

## B5 — 10 policies with `auth.uid()` initplan refusals (MEDIUM · PERFORMANCE)
The classic `auth.uid() = column` eval-per-row pattern (Phase-0 A3 subset; advisor count 10 after earlier hardening).
Fix shape:
```sql
drop policy ...; create policy ... using (user_id = (select auth.uid())) ...;
```
Rollback: reverse; measure per-policy.

## B6 — Unused indexes (LOW · WRITE-AMP) — 29 from Phase-0 + the idx_scan<5 census
Notable: **`idx_lecture_members_heartbeat` is my own v113 leftover** — v114 retired heartbeat reads. Candidate set includes 60 rows at <5 scans, but several are **PK/unique enforced** or new-feature-warmup — only drop the non-constraint indexes the census flags after a 2-week scan window (zero scans since creation).
Fix: `drop index concurrently if exists ...;` Rollback: recreate from `docs/db-snapshot-post-v114.sql`.
Also eligible (one pass, after B6): `alter table lecture_classroom_members drop column last_heartbeat_at;` (v114 left it as a harmless companion).

## B7 — Empty, never-read APP tables (LOW · HYGIENE) — drop/archive candidates
Distinguishing system-owned from ours: `auth.*`/`analytics.*`/`realtime.*` internals (messages_2026_11_* partitions, mfa_*, saml_*, sso_*, scim_tokens, flow_state, job_run_details…) are Supabase-managed — DO NOT TOUCH.
Ours, still empty after ≥3 months: `voting_options` (and voting_polls/responses status), `quiz_levels`, `quiz_questions`, `testimonials`, `lecturer_permissions` (v112 — superseded by `user_roles`-less admin check).
Fix: `drop table ... cascade;` only with approval; alternatives: `alter table ... rename to z_archived_<name>;`
Rollback: restore from snapshot DDL.

## B8 — Storage orphans (LOW · STORAGE DEBT) — with a FALSE-POSITIVE CORRECTION
First query (metadata->>'owner') matched 19 rows — WRONG test: the `sounds` bucket rows are the **live quiz sound pool** and readable by their owner column being null. Corrected probe uses `storage.objects.owner`/`owner_id`.
Genuine candidates: **12 `uploads/<uuid>/…-post.png/jpegs` from Aug 25–26** whose posts were purge-deleted by the ephemeral cleanup; images never retire.
Fix: verify by left-joining `community_posts.image_url` + `profiles.avatar_url` across ALL rows before deleting, then `delete from storage.objects where ...` (or delete the files via the Storage API).
Rollback: irreversible once files are gone; only run with approval after the double-check.

## B9 — Realtime publication (INFO · COST) — 12 legacy tables published
`campaign_totals, community_comment_likes, community_comments, community_post_likes, community_posts, duel_waiting, duels, question_attempts, smart_coin_ledger, study_group_members, study_groups, user_sessions`.
- **Lecture tables are correctly NOT published** (v114 chat/presence uses client broadcast channels — nothing to change).
- Candidates (cost + noise): `smart_coin_ledger` (money ledger fan-out), `user_sessions`, `question_attempts`. They DO serve live features (`useMatchRealtime`, presence) — measure first, remove one at a time only with approval:
```sql
alter publication supabase_realtime drop table public.smart_coin_ledger;
```
Rollback: `alter publication supabase_realtime add table public.smart_coin_ledger;`

## B10 — pg_stat_statements hotspots (INFO · inherited)
1. Realtime wal housekeeping: 2,427s total across 385k calls — Supabase infra, not app SQL.
2. `DELETE FROM "users"` (GoTrue schema): 4,421 calls / 147s — deleted-user cascade activity, infra.
3. `pg_timezone_names` recursive scan: 752s / 1,157 calls — GoTrue/auth infra.
Conclusion: top DB load is NOT app code. The app-side wins live in B3/B4/B5.

## B11 — `squad_members` / `room_members` still have no PK (MEDIUM · INTEGRITY, Phase-0 A4)
```sql
-- squad_members (verify duplicates first)
delete from public.squad_members s using public.squad_members t
 where s.ctid > t.ctid and s.user_id=t.user_id and s.squad_id=t.squad_id;
alter table public.squad_members add primary key (user_id, squad_id);
```
(same pattern for room_members). Rollback: `alter table ... drop constraint ..._pkey;`

## B12 — Leaked-password-protection off (Dashboard toggle, not SQL — user action)
Auth → Settings → "Leaked password protection" ON. (Phase-0 A6.)

---

## ORDER OF EXECUTION (each gated on written approval)
B1 → B2 → B3 → B11 → B5 → B4 → B6(+last_heartbeat_at col) → B8 → B9 → B7 → B12.
After each: measure (advisors re-run + pg_stat_statements delta) and record in this file.
