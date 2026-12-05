# TEST-PROJECT

## Target (masked)
- Live: `urhc...vd` (`VITE_SUPABASE_URL`) - **SELECT-only** via `scripts/dev/sql-live-readonly.mjs`.
- Test: `nsku...cs` (`SUPABASE_TEST_URL`) - e2e/migrations/DB fixes allowed only here.

## Credentials source
- `.env` contains `SUPABASE_TEST_URL`, `SUPABASE_TEST_SECRET_KEY`, `SUPABASE_TEST_PUBLISHABLE_KEY`, `SUPABASE_ACCESS_TOKEN` (Management API). Values not recorded here.

## Readiness
- Status: **UNKNOWN / NOT PROVEN FOR T5** (initial scaffold).
- Required before T5/T6: schema parity for arena/competitive base, v118-v120 presence/absence confirmed, question-bank counts, RLS/policies, and storage/app assumptions verified on TEST.
- If not at PARITY OK: follow Round 6 steps 0-4 on TEST only; stop on uncertainty.

## Checks
- Management API `select 1`: live OK, test OK (2026-11-28, read-only).
- Further parity checks: pending.
