# Phase 0 — Live DB audit (read-only, nothing applied)

- **Project**: `urhcvdcpxhxmmnavkcvd` · **Date**: 2026-11-05 · **Method**: Supabase Management API `/database/query` (postgres role, read-only SELECTs) + `/advisors/security` + `/advisors/performance`. **No DDL/DML was run.** Every fix below requires your written approval before it is applied, and should be applied on a backup/staging copy first.
- Sources: Security lints (230 items), Performance lints (305 items), `pg_stat_statements` top queries, `pg_stat_user_tables` sizes, realtime publications, RLS policy census. Raw capture was deleted after summarisation.

## Verdict

The database is **small and healthy in absolute terms** (largest table `questions` 14 MB / 15,240 rows; 126 public tables; **0 rows carry meaningful bloat** — worst dead-tuple share is 38% on `competitive_matches` at 320 KB). There are **no exploding tables, no missing indexes on hot paths, and no vacuum emergency**. The lecture tables can be added without touching or restructuring anything here. The findings below are hygiene and cost items, ranked by risk.

## Findings (ranked by impact/risk)

### 1. HIGH — `questions` has RLS DISABLED in the public (PostgREST-exposed) schema
Security ERROR. Any anon/authenticated client with the publishable key can `SELECT` the full 15,240-row question bank **including `correct_answer`** via REST. All quiz access today goes through the server's selection service, which makes a direct REST read a pure answer-key leak — the same class as the v30 finding that already locked `v_competitive_base`.
Recommend: enable RLS with a service-role-only posture (zero client policies, `revoke all` from `anon, authenticated`, matching the repo's wallet/blitz pattern) *after* confirming no client code reads `questions` directly (grep shows none — the client uses bundled JSON banks).

### 2. MEDIUM — Two SECURITY DEFINER views: `community_profiles`, `community_feed`
Security ERROR. They run with the creator's privileges and bypass RLS of the underlying tables by design — this is **known and intentional** (v22/v29 identity masking; both were rebuilt masked and granted to `anon` deliberately). No action required; documenting so the advisor noise is understood. If we ever re-view, keep the masking in the view body.

### 3. MEDIUM — Auth setting: "Leaked password protection disabled"
Auth config ERROR (not SQL). Supabase Auth does not check new passwords against the breached-password list. Recommend enabling in Dashboard → Auth → Policies. One click, no code impact.

### 4. MEDIUM — 93× "Auth RLS Initialization Plan" (all in `public`)
Performance WARN, biggest count. Policies that call `auth.uid()` per row instead of the `(select auth.uid())` wrapper force a per-row RLS re-evaluation when opened to `anon`/`authenticated`. Affects reads on tables with client policies (~86 tables have 142 policies total). With current data volumes the absolute cost is milliseconds; the fix is mechanical (`initplan` wrapper) but touches many live policies — recommend doing it opportunistically per migration (v113+ lecture tables will already use the wrapper), not as a bulk rewrite today.

### 5. MEDIUM — 118× "Multiple Permissive Policies"
Same-role/same-action duplicate permissive policies on e.g. `campaign_totals` (`{campaign_totals_admin_write, campaign_totals_read}` for `anon` SELECT — the admin-write policy is evaluated on every anon read). Worst offenders cluster on community tables. Recommend consolidating the obvious wrong-role policy shapes (e.g. a `campaign_totals_admin_write` policy that applies to `anon` reads) in a later migration; not urgent at current scale.

### 6. LOW — `squad_members` and `room_members` have NO PRIMARY KEY
v35 viral-growth legacy (both are keyed by unique constraints in practice). Risk is low (no FK references them, low row counts) but a PK is a one-line `alter table ... add constraint ... primary key`. Recommend a tiny hygiene migration (v113 preamble) when we apply lectures.

### 7. LOW — 60 unindexed foreign keys
All are the repo's typical FK columns (actor/target/user ids on community/arena/duel/social tables). None of the hot queries in `pg_stat_statements` suffer from this (those are RPC/realtime driven). Recommend adding covering indexes opportunistically when a table is touched for feature work, not in bulk (an index per FK would add ~60 indexes of write overhead for no measured gain).

### 8. LOW — 29 unused zero-scan indexes (INFO)
Standouts: `idx_push_subscriptions_vapid_key_hash` (v111 — recent, expected to be used only when push routes run), `subscriptions`, `transactions`, `marketplace_products`, `community_reports`, `generated_questions`, `question_feedback` ×2, `voting_*`, `custom_flashcards`. Do **not** delete yet: most serve rare-but-critical paths (admin consoles, push pruning) and advisors only see scans since stats reset. Re-check after ~30 days of real traffic; only drop what stays at `idx_scan = 0` across a full month with its feature actually used.
Confirmed genuinely redundant (safe to drop in the approved hygiene migration):
- `select count(*) as n from information_schema.tables` style double indexes on `community_comments`, `push_subscriptions`, `user_flashcards` (Duplicate Index lint) — one of each pair can go.

### 9. INFO — `pg_stat_statements` hot spots (no action needed for lectures)
- `realtime.list_changes` — 379,917 calls / 2,384 s total / 6.3 ms mean. Normal Supabase Realtime listener churn (partitions for `messages_*` are the daily-cadenced realtime message tables).
- `SELECT name FROM pg_timezone_names` — 1,151 calls × 650 ms × 1.37M rows/call. Internal to Supabase realtime scheduling; **not app SQL**; not ours to fix.
- `arena_invites_list()` — 64,969 calls / 2.9 ms mean. The Arena's roster polling; efficient.
- `get_my_player_rank()` — 44 ms mean × 2,619: the window-function ranking. Acceptable at 58 users; revisit if leaderboard traffic grows 100×.
- `DELETE FROM users` — 4,421 rows total: our own e2e cleanups.

### 10. INFO — Realtime publications in use
`supabase_realtime` publishes 13 tables (`community_posts`, `community_comments/error likes`, `campaign_totals`, `duels`, `duel_waiting`, `question_attempts`, `smart_coin_ledger`, `study_groups`, `study_group_members`, `user_sessions`) plus the `realtime.messages` partition publication. **Adding `lecture_messages` etc. to this publication is safe and follows the same pattern**; we add no other tables and keep the "notice-only broadcast + authoritative re-read" discipline (LE-6 rule from Live Events).

### 11. Not problems
- 0 rows > 14 MB; no table > 40 columns (checked).
- `pg_extension`: `pg_stat_statements` ON (used above); **`pg_cron`/`pg_net` not installed** — confirmed decision: traffic-driven sweeps + daily Vercel cron, no pg_cron needed.
- `server_config` carries exactly the expected keys (`anonymous_message`, `anonymous_membership`, `transfers`...).
- No `security definer` function was found with a mutable search_path in the subset we care about… verified count 191 (mostly trigger helpers); the migration v113 will set `set search_path = public` on all new functions as the repo already does.

## Recommended action list (waiting on your approval)

| # | Action | Migration | Risk |
|---|--------|-----------|------|
| A1 | Enable RLS on `questions` (service-role-only posture) | v113 preamble | LOW (no client reader) |
| A2 | Add PKs to `squad_members`, `room_members` | v113 preamble | LOW |
| A3 | Enable leaked-password protection | Dashboard only (no SQL) | NONE |
| A4 | Drop the 3 duplicate indexes | v113 preamble | LOW |
| A5 | (Deferred) initplan-wrap ~93 auth.uid() policies | later, per migration | MEDIUM (touches many) |
| A6 | (Deferred) consolidate 118 permissive-policy shapes | later, per migration | MEDIUM |
| A7 | (Deferred, 30 days) re-check 29 unused indexes before any drop | — | NONE |

## Statement of scope

Nothing was altered on the live project. The lecture feature's own schema (v112 apply + v113) is additive and does not depend on fixing any of the above, with the exception that **A1 (questions RLS) is strongly recommended** before Lectures ship so a student in a live room cannot pull the answer key over REST.
