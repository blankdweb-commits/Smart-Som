-- rollback-v119-1v1-seed-blitz-bank.sql
-- Deletes only rows inserted by migration-v119 (id prefix v119: and seeded source files).
-- SELECT-only preflight required before apply. DO NOT RUN without explicit approval.
BEGIN;
DELETE FROM public.blitz_duel_questions WHERE id LIKE 'v119:%' AND source IN ('reproductive_health_500.json');
COMMIT;
