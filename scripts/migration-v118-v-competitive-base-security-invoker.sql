-- migration-v118-v-competitive-base-security-invoker.sql
-- Task 2: align v_competitive_base with v116 view hardening.
-- Read-only audit evidence: docs/1v1/SECURITY-NOW.md (D-SEC-06).
-- TEST ONLY on second free Supabase project before any live apply.

BEGIN;

do $$
begin
  if exists (
    select 1 from pg_class c
    join pg_namespace n on n.oid=c.relnamespace
    where n.nspname='public' and c.relname='v_competitive_base' and c.relkind='v'
  ) then
    execute 'alter view public.v_competitive_base set (security_invoker = true)';
  end if;
end $$;

-- Keep access explicit/minimal; RLS on underlying tables applies under invoker.
revoke all on public.v_competitive_base from anon;
grant select on public.v_competitive_base to authenticated;
grant select on public.v_competitive_base to service_role;

COMMIT;
