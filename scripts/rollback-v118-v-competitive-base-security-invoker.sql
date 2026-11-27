-- rollback-v118-v-competitive-base-security-invoker.sql
-- TEST ONLY on second free Supabase project. No live apply.
BEGIN;
do $$
begin
  if exists (
    select 1 from pg_class c
    join pg_namespace n on n.oid=c.relnamespace
    where n.nspname='public' and c.relname='v_competitive_base' and c.relkind='v'
  ) then
    execute 'alter view public.v_competitive_base reset (security_invoker)';
  end if;
end $$;

-- Round 3: restore exact live grants on v_competitive_base
REVOKE ALL ON public.v_competitive_base FROM PUBLIC;
REVOKE ALL ON public.v_competitive_base FROM anon;
REVOKE ALL ON public.v_competitive_base FROM authenticated;
REVOKE ALL ON public.v_competitive_base FROM service_role;
GRANT DELETE, INSERT, REFERENCES, TRIGGER, TRUNCATE, UPDATE ON public.v_competitive_base TO anon;
GRANT DELETE, INSERT, REFERENCES, TRIGGER, TRUNCATE, UPDATE ON public.v_competitive_base TO authenticated;
GRANT DELETE, INSERT, REFERENCES, SELECT, TRIGGER, TRUNCATE, UPDATE ON public.v_competitive_base TO postgres;
GRANT DELETE, INSERT, REFERENCES, SELECT, TRIGGER, TRUNCATE, UPDATE ON public.v_competitive_base TO service_role;

COMMIT;
