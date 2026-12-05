-- DRAFT ONLY - DO NOT RUN
-- cleanup-e2e-leftovers.sql
-- Purpose: remove @test.local E2E leftovers on LIVE (if any) using the explicit-allowlist,
-- backup-first, audited pattern from docs/phase5-approved-test-user-cleanup-report.md.
--
-- READ-ONLY CHECK 2026-11-23 (live): auth.users @test.local = 0, last48h = 0,
-- competitive_matches=0, arena_queue=0, duels=0, blitz_duels=0, smart_coin_ledger=0,
-- transactions=0, question_attempts=0, SC sum=0. No cleanup currently needed.
--
-- IRREVERSIBLE: Deletes auth users and dependent rows. Cannot be undone on free plan
-- without a backup. DO NOT RUN without: (1) fresh backup/export, (2) explicit allowlist
-- reviewed by human, (3) service-role/admin approval, (4) post-run audit.

BEGIN;

-- 1) Build allowlist from exact emails/ids reviewed offline. NEVER delete by broad pattern alone in production.
CREATE TEMP TABLE e2e_allowlist(user_id uuid primary key, email text not null);
-- INSERT INTO e2e_allowlist(user_id,email) VALUES ('...','...@test.local');

-- 2) Safety checks
DO $$
DECLARE v_cnt int;
BEGIN
  SELECT count(*) INTO v_cnt FROM e2e_allowlist;
  IF v_cnt = 0 THEN RAISE EXCEPTION 'Refusing: e2e_allowlist is empty'; END IF;
  IF EXISTS (
    SELECT 1 FROM auth.users u JOIN e2e_allowlist a ON a.user_id=u.id
    WHERE lower(u.email) NOT LIKE '%@test.local'
  ) THEN RAISE EXCEPTION 'Refusing: allowlist contains non-test.local user'; END IF;
END $$;

-- 3) Backup rows before delete (export these result sets)
-- SELECT * FROM public.profiles WHERE id IN (SELECT user_id FROM e2e_allowlist);
-- SELECT * FROM public.smart_coin_ledger WHERE user_id IN (SELECT user_id FROM e2e_allowlist);
-- ... add all dependent tables per FK graph ...

-- 4) Delete dependent rows in FK-safe order, then auth users via admin API / auth.users delete procedure as approved.
-- Example order (verify live FKs first):
-- DELETE FROM public.arena_queue WHERE user_id IN (SELECT user_id FROM e2e_allowlist);
-- DELETE FROM public.blitz_duels WHERE user_id IN (SELECT user_id FROM e2e_allowlist);
-- DELETE FROM public.question_attempts WHERE user_id IN (SELECT user_id FROM e2e_allowlist);
-- DELETE FROM public.smart_coin_ledger WHERE user_id IN (SELECT user_id FROM e2e_allowlist);
-- DELETE FROM public.transactions WHERE user_id IN (SELECT user_id FROM e2e_allowlist);
-- DELETE FROM public.duels WHERE user_id IN (SELECT user_id FROM e2e_allowlist) OR opponent_id IN (SELECT user_id FROM e2e_allowlist);
-- DELETE FROM public.competitive_matches WHERE creator_id IN (SELECT user_id FROM e2e_allowlist) OR opponent_id IN (SELECT user_id FROM e2e_allowlist);
-- DELETE FROM public.profiles WHERE id IN (SELECT user_id FROM e2e_allowlist);
-- Finally delete auth.users via Supabase Admin API (not direct SQL unless approved).

ROLLBACK; -- DRAFT SAFETY: default rollback. Change to COMMIT only with explicit approval.
