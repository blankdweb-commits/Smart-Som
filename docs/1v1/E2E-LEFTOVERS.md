# E2E LEFTOVERS ON LIVE (SELECT-only, counts only)

Date: 2026-11-23
Branch: fix/arena-investor-round
Live ref: urhcvd... (masked). No writes performed. E2E suites NOT run.

## 3a. auth.users @test.local

| Metric | Count |
|---|---:|
| users with email ending `@test.local` | 0 |
| created in last 48h | 0 |

## 3b. Rows tied to @test.local users (existing tables only)

| Table | Count column used | Rows tied to test users |
|---|---|---:|
| competitive_matches | creator_id/opponent_id | 0 |
| arena_queue | user_id | 0 |
| duels | user_id/opponent_id | 0 |
| blitz_duels | user_id | 0 |
| smart_coin_ledger | user_id | 0 |
| transactions | user_id | 0 |
| question_attempts | user_id | 0 |

## 3c. SC held by @test.local users

| Metric | Value |
|---|---:|
| Sum of `profiles.smart_coins` for @test.local users | 0 |

## 3d. Cleanup draft

- Read `docs/phase5-approved-test-user-cleanup-report.md` for prior cleanup method/pattern (backups, manifest, explicit allowlist, audit log).
- Draft created: `scripts/drafts/cleanup-e2e-leftovers.sql` (**DO NOT RUN**). 
- **What it would delete:** only rows/users explicitly identified as `@test.local` E2E leftovers, after backup/export and allowlist review. It includes placeholders/guards; it must be reviewed against live schema/FKs before any use.
- **Irreversible warning:** Any deletion of auth users/ledger/match rows is destructive and cannot be undone on free plan without a backup. Do not run without backup and explicit approval.

## 3e. E2E live-ref guard

Added guard to `scripts/e2e-arena.mjs` and `scripts/e2e-blitz-duel.mjs`: refuse to run when project ref from `VITE_SUPABASE_URL` equals live ref `urhc...vd` unless `E2E_ALLOW_LIVE=1`. Working tree changed only; not committed.
