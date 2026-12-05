-- rollback-v121-arena-results-and-pool.sql
-- Drops functions newly introduced in v121.
-- To revert touched v120/v64/v104 functions, re-apply migration-v120-arena-1v1-bank-functions.sql
-- and the respective prior migration definitions for _arena_review / _arena_resolve / arena_state.

BEGIN;

DROP FUNCTION IF EXISTS public.arena_courses();
DROP FUNCTION IF EXISTS public.arena_history(integer);
DROP FUNCTION IF EXISTS public._arena_serve_questions(jsonb, text);
DROP FUNCTION IF EXISTS public._arena_match_courses(jsonb, text, uuid, uuid);
DROP FUNCTION IF EXISTS public._arena_settlement_summary(public.competitive_matches, uuid);

COMMIT;
