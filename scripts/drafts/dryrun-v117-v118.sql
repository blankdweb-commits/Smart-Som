-- DRAFT ONLY - DO NOT RUN. NEEDS USER APPROVAL.
-- Dry run for v117+v118 in a transaction that ends with RAISE EXCEPTION (no FINALIZE_TX).
-- Requires: disposable test project / approved environment. no transaction finalize-tx anywhere.

SET LOCAL statement_timeout = '120s';
SET LOCAL lock_timeout = '15s';
SET LOCAL idle_in_transaction_session_timeout = '120s';

BEGIN;

-- 1) Fingerprints before
CREATE TEMP TABLE dryrun_fp AS
SELECT 'fn'::text kind, p.proname name, pg_get_function_identity_arguments(p.oid) sig,
       md5(pg_get_functiondef(p.oid)) def_md5, p.proacl::text acl, pg_get_userbyid(p.proowner) owner
FROM pg_proc p JOIN pg_namespace n ON n.oid=p.pronamespace
WHERE n.nspname='public' AND p.proname IN ('_arena_board','_arena_create_match_core','arena_create_match','arena_enqueue','arena_invite','arena_invite_respond','arena_invites_list','arena_invite_ready','arena_invite_cancel');

INSERT INTO dryrun_fp
SELECT 'view', c.relname, '', md5(pg_get_viewdef(c.oid,true)), c.reloptions::text, pg_get_userbyid(c.relowner)
FROM pg_class c JOIN pg_namespace n ON n.oid=c.relnamespace
WHERE n.nspname='public' AND c.relname='v_competitive_base';

-- 2) Apply v117 and v118 (files must be inlined or ir'd by operator; no FINALIZE_TX inside)
-- ir ../migration-v117-arena-course-filter.sql  -- operator: ensure no FINALIZE_TX
-- ir ../migration-v118-v-competitive-base-security-invoker.sql

-- 3) Checks (after apply)
DO $$
DECLARE v_n int; v_ok boolean; v_course text; v_q jsonb; v_match uuid;
BEGIN
  -- overload count = 1
  FOR v_course IN SELECT unnest(array['_arena_board','_arena_create_match_core','arena_create_match','arena_enqueue']) LOOP
    SELECT count(*) INTO v_n FROM pg_proc p JOIN pg_namespace n ON n.oid=p.pronamespace WHERE n.nspname='public' AND p.proname=v_course;
    IF v_n <> 1 THEN RAISE EXCEPTION 'DRYRUN_FAIL overload %=%', v_course, v_n; END IF;
  END LOOP;
  -- anon cannot execute
  IF EXISTS (SELECT 1 FROM pg_proc p JOIN pg_namespace n ON n.oid=p.pronamespace WHERE n.nspname='public' AND p.proname IN ('arena_create_match','arena_enqueue','arena_invite','arena_invite_respond') AND has_function_privilege('anon',p.oid,'EXECUTE')) THEN
    RAISE EXCEPTION 'DRYRUN_FAIL anon execute';
  END IF;
  -- FON: PENDING USER OK ("FON OK"/"FON HIDE"). Do not assert until decision.
  -- All other 4 courses must return 40 questions from mapped subject_ids only.
  -- NULL/unsupported course => INVALID_COURSE/NO_QUESTIONS.
  -- Same-course queue pairing only; different courses never paired.
  -- Invites/rematch keep course.
  -- B5: A invites B with course X -> respond creates match in X.
  -- B5: invalid invite course rejected.
  -- B5: respond cannot change course (no client arg).
  -- v_q := public._arena_board(40,'Pharmacology'); IF jsonb_array_length(v_q) < 40 THEN RAISE EXCEPTION 'DRYRUN_FAIL pharm'; END IF;
  -- invalid course
  IF public._arena_course_subjects('NotACourse') IS NOT NULL THEN RAISE EXCEPTION 'DRYRUN_FAIL invalid course'; END IF;
  -- challenge B5: invite carries challenger course X, respond creates match in X, respond cannot change course
  -- must use test users in disposable env only.
END $$;

-- 4) Apply rollbacks (no FINALIZE_TX)
-- ir ../rollback-v118-v-competitive-base-security-invoker.sql
-- ir ../rollback-v117-arena-course-filter.sql

-- 5) Fingerprint comparison
DO $$
DECLARE r record; v_md5 text; v_acl text; v_owner text; v_bad text := '';
BEGIN
  FOR r IN SELECT * FROM dryrun_fp WHERE kind='fn' LOOP
    SELECT md5(pg_get_functiondef(p.oid)), p.proacl::text, pg_get_userbyid(p.proowner)
      INTO v_md5, v_acl, v_owner
    FROM pg_proc p JOIN pg_namespace n ON n.oid=p.pronamespace
    WHERE n.nspname='public' AND p.proname=r.name AND pg_get_function_identity_arguments(p.oid)=r.sig;
    IF v_md5 IS DISTINCT FROM r.def_md5 OR v_acl IS DISTINCT FROM r.acl OR v_owner IS DISTINCT FROM r.owner THEN
      v_bad := v_bad || r.name || '('||r.sig||'); ';
    END IF;
  END LOOP;
  FOR r IN SELECT * FROM dryrun_fp WHERE kind='view' LOOP
    SELECT md5(pg_get_viewdef(c.oid,true)), c.reloptions::text, pg_get_userbyid(c.relowner)
      INTO v_md5, v_acl, v_owner
    FROM pg_class c JOIN pg_namespace n ON n.oid=c.relnamespace
    WHERE n.nspname='public' AND c.relname=r.name;
    IF v_md5 IS DISTINCT FROM r.def_md5 OR v_acl IS DISTINCT FROM r.acl OR v_owner IS DISTINCT FROM r.owner THEN
      v_bad := v_bad || 'view:'||r.name||'; ';
    END IF;
  END LOOP;
  IF v_bad <> '' THEN RAISE EXCEPTION 'DRYRUN_REPORT: FAIL %', v_bad; END IF;
  RAISE EXCEPTION 'DRYRUN_REPORT: PASS fingerprints restored';
END $$;

-- NO TX FINALIZE_TX STATEMENT
