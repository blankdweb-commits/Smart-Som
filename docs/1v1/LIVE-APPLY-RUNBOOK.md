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
