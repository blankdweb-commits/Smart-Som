# LIVE APPLY RUNBOOK (WRITE ONLY - DO NOT RUN)

Date: 2026-11-23
Branch: fix/arena-investor-round
Scope: v117 and v118 only. **Nothing in this runbook has been executed.** No test project available.

## STOP / preconditions
- **Do not apply live now** until FON coverage blocker is resolved (LIVE-READONLY-CHECKS 3a: FON has 0 mapped active shape-valid NMCN questions; v117 would return NO_QUESTIONS for FON).
- Confirm v117/v118 text-diff against live defs (`docs/1v1/_live-fndefs-v117-related.sql`, `docs/1v1/_live-v_competitive_base.sql`) and signature audit.
- Have rollback SQL ready and reviewed. No automatic Supabase free-plan backups.
- Schedule low-traffic window; arena RPC signature changes can cause PGRST203 or client errors during apply.

## 1) Preflight SELECTs (run first, read-only)

```sql
-- A. Course coverage (must be >=40 for every 1v1 course before v117)
select subject_id, count(*)::int as n
from public.questions
where exam_framework='NMCN' and is_active=true
  and question_text is not null and correct_answer is not null and options is not null
  and jsonb_typeof(options)='array' and jsonb_array_length(options)>=2
group by subject_id order by subject_id;

-- B. Current live signatures
select p.proname, pg_get_function_identity_arguments(p.oid) as args
from pg_proc p join pg_namespace n on n.oid=p.pronamespace
where n.nspname='public'
  and p.proname in ('_arena_board','_arena_create_match_core','arena_create_match','arena_enqueue','arena_invite','arena_invite_respond','arena_answer','arena_state')
order by 1,2;

-- C. v_competitive_base state
select c.relname, c.reloptions, pg_get_viewdef(c.oid,true)
from pg_class c join pg_namespace n on n.oid=c.relnamespace
where n.nspname='public' and c.relname='v_competitive_base';

-- D. Grants snapshot
select table_name, grantee, privilege_type
from information_schema.role_table_grants
where table_schema='public' and table_name='v_competitive_base'
order by 1,2,3;
```

## 2) Backup (free plan: no automatic backups)

**Exact method available with tools on this laptop (best effort):**
- Use Supabase Management API / SQL editor exports manually: save results of preflight SELECTs, and export `pg_get_functiondef` for all functions touched by v117/v118 into a timestamped local file.
- Save schema/function defs locally (already partially done): `docs/1v1/_live-fndefs-v117-related.sql`, `docs/1v1/_live-v_competitive_base.sql`.
- Optional: `pg_dump` **not available** (psql/pg tools not installed; no test DB URL; do not install). Supabase CLI not verified.

**Plainly:** There is **no reliable full automatic backup/point-in-time restore path confirmed** on the free plan with current laptop tooling. You can capture definitions and data samples, but you cannot guarantee full DB rollback to a point in time. Treat live apply as high-risk.

## 3) Exact apply commands (DO NOT RUN)

Run in Supabase SQL editor or an approved privileged SQL runner for the **live** project only after explicit approval. Do not use Management API if not approved for DDL.

1. **v117**: paste/run contents of `scripts/migration-v117-arena-course-filter.sql`.
2. **v118**: paste/run contents of `scripts/migration-v118-v-competitive-base-security-invoker.sql`.

If using psql (only if installed and authorized):
```powershell
# DO NOT RUN without explicit approval
psql "$LIVE_DB_URL" -v ON_ERROR_STOP=1 -f scripts/migration-v117-arena-course-filter.sql
psql "$LIVE_DB_URL" -v ON_ERROR_STOP=1 -f scripts/migration-v118-v-competitive-base-security-invoker.sql
```

## 4) Post-apply SELECT checks

```sql
-- v117 signatures include p_course
select p.proname, pg_get_function_identity_arguments(p.oid) as args
from pg_proc p join pg_namespace n on n.oid=p.pronamespace
where n.nspname='public'
  and p.proname in ('_arena_board','_arena_create_match_core','arena_create_match','arena_enqueue')
order by 1,2;

-- No old overloads remain (expect 0)
select p.proname, pg_get_function_identity_arguments(p.oid) as args
from pg_proc p join pg_namespace n on n.oid=p.pronamespace
where n.nspname='public'
  and (
    (p.proname='_arena_board' and pg_get_function_identity_arguments(p.oid)='p_count integer')
    or (p.proname='arena_enqueue' and pg_get_function_identity_arguments(p.oid)='p_mode text, p_stake integer, p_format text')
    or (p.proname='arena_create_match' and pg_get_function_identity_arguments(p.oid)='p_mode text, p_stake integer, p_opponent_id uuid, p_bot text, p_practice boolean')
  );

-- Course filter smoke (read-only RPCs not possible here; validate via controlled app test after apply):
-- Expect Pharmacology board only returns subject_id in mapped Pharmacology/Pharmacology in Midwifery.
-- Expect null/unsupported course returns INVALID_COURSE/NO_QUESTIONS per function contract.

-- v118 view
select c.relname, c.reloptions, pg_get_viewdef(c.oid,true)
from pg_class c join pg_namespace n on n.oid=c.relnamespace
where n.nspname='public' and c.relname='v_competitive_base';
-- Expect reloptions contains security_invoker=true

-- v118 view columns unchanged
select column_name, data_type
from information_schema.columns
where table_schema='public' and table_name='v_competitive_base'
order by ordinal_position;
```

## 5) Rollback commands (DO NOT RUN)

```sql
-- v118 rollback
-- run scripts/rollback-v118-v-competitive-base-security-invoker.sql

-- v117 rollback
-- run scripts/rollback-v117-arena-course-filter.sql
```

**Rollback does not undo:**
- Any matches/queue rows created while v117 was live with `course` populated; rollback drops `arena_queue.course` column and loses that metadata.
- Any user-facing wrong behavior experienced during window.
- v118 rollback may not restore exact prior grants if migration changed them (verify grant snapshot first).
- No point-in-time DB restore on free plan.

## 6) Risks (no test project)
- **CRITICAL**: FON coverage is 0 on live for v117 mapping - FON practice/arena will fail with NO_QUESTIONS.
- **HIGH**: PGRST203 overload risk during/after signature migration.
- **HIGH**: Invite/rematch/course propagation bugs; v117 touches invite functions and queue schema.
- **HIGH**: No disposable DB validation; static review only.
- **MEDIUM**: v118 grant tightening may affect consumers of `v_competitive_base`.
- **MEDIUM**: Rollback fidelity not text-proven identical to live.


## 7) Round 3 hardening applied to drafts (still DO NOT RUN)

- v117: wrapped in `BEGIN; ... COMMIT;`, explicit REVOKE/GRANT after CREATE, post-check DO block aborts if overload count != 1 or anon can execute target functions.
- v117 rollback: wrapped in BEGIN/COMMIT with explicit grants. **Still needs byte-for-byte live-def restore proof** (see 6e below).
- v118 rollback: restores explicit v_competitive_base grants from live snapshot (`docs/1v1/_live-v_competitive_base-grants.json`).

## 8) Optional dry-run in transaction ending ROLLBACK (NEEDS USER APPROVAL)

**DO NOT RUN without explicit user approval.** This is a rehearsal only.

- **Script requirement:** The SQL file must contain **no COMMIT**. For dry run, use a copy of the migration with final `COMMIT;` replaced by `ROLLBACK;`, or wrap execution in an outer transaction that rolls back.
- **Locks:** CREATE OR REPLACE FUNCTION takes locks on function objects; DROP FUNCTION/ALTER TABLE/CREATE INDEX can take heavier locks (including relation locks on `arena_queue`/affected tables). Can block concurrent arena RPCs/queries briefly.
- **Exact command (example, DO NOT RUN):**
  ```powershell
  # NEEDS USER APPROVAL - DO NOT RUN
  # Copy migration, replace final COMMIT with ROLLBACK for rehearsal
  Copy-Item scripts/migration-v117-arena-course-filter.sql scripts/_dryrun-v117.sql
  (Get-Content scripts/_dryrun-v117.sql -Raw) -replace '\bCOMMIT;\s*$','ROLLBACK;' | Set-Content scripts/_dryrun-v117.sql -NoNewline
  psql "$LIVE_DB_URL" -v ON_ERROR_STOP=1 -f scripts/_dryrun-v117.sql
  Remove-Item scripts/_dryrun-v117.sql
  ```
- **After dry run:** verify signatures unchanged and no partial state. Do not trust dry run as full production proof.


## 9) Round 4 addendum

### v117 rollback rebuilt (step 1)
- Rebuilt from live `pg_get_functiondef`/proacl/owner snapshot `docs/1v1/_live-v117-fns-now.json` by script (not hand-edited).
- Covers 6 core functions touched by v117: `_arena_board(p_count integer)`, `_arena_create_match_core(...5 args)`, `arena_create_match(...5 args)`, `arena_enqueue(p_mode text, p_stake integer, p_format text)`, `arena_invite(p_to_user uuid, p_stake integer)`, `arena_invite_respond(p_invite_id bigint, p_accept boolean)`.
- Static proof: `docs/1v1/_v117-rollback-def-check.json` - all 6 identical=true.
- Rollback has `BEGIN;...COMMIT;`, drops v117 new signatures if present, recreates old defs verbatim, restores owner/SECDEF/search_path/grants. **No data-delete statements; leaves v117-added columns in place.**

### Rollback does not undo (updated)
- Any rows/matches created while v117 live; any `arena_queue.course` / `competitive_matches.course` / `arena_invites.course` columns and their data remain in place.
- No free-plan PITR restore.

### FON hold (addendum A)
- Evidence only in `docs/1v1/FON-EVIDENCE.md`. **No v117 mapping change applied.** Candidate drafted in `scripts/drafts/v117-fon-block.sql` marked PENDING USER OK. Await "FON OK" or "FON HIDE".

### Superseded 20261107 migration
- `supabase/migrations/20261107000000_1v1_courses.sql` header marked DO NOT APPLY (superseded by v117).
- Preflight SELECT before any 1v1 migration work:
```sql
select
  exists(select 1 from information_schema.columns where table_schema='public' and table_name='competitive_matches' and column_name='course') as cm_course,
  exists(select 1 from pg_proc p join pg_namespace n on n.oid=p.pronamespace where n.nspname='public' and p.proname='_arena_board' and pg_get_function_identity_arguments(p.oid)='p_count integer, p_course text') as board_course_sig;
-- Expect false/false on live until v117 applied; if true, stop and inspect.
```

### Dry run script
- Updated `scripts/drafts/dryrun-v117-v118.sql` (write-only, not run). No finalize-tx statement anywhere. Includes fingerprint capture/compare, B5 invite course checks placeholders, FON pending note. NEEDS USER APPROVAL before run.
