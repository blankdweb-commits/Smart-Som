# DRAFT STATIC REVIEW

Date: 2026-11-23
Branch: fix/arena-investor-round
Scope: static comparison of draft SQL against live pg_get_functiondef/grants/snapshots. No SQL applied, no DB changes.

## Method / evidence
- Live defs pulled read-only via Supabase Management API `database/query` (SELECT/pg_get_functiondef only): `docs/1v1/_live-fndefs-v117-related.sql`, `docs/1v1/_live-fndefs-proposal2.sql`, `docs/1v1/_live-v_competitive_base.sql`.
- Drafts reviewed: `scripts/migration-v117-arena-course-filter.sql`, `scripts/rollback-v117-arena-course-filter.sql`, `scripts/migration-v118-v-competitive-base-security-invoker.sql`, `scripts/rollback-v118-v-competitive-base-security-invoker.sql`, `scripts/drafts/proposal-2-*.sql`, `scripts/drafts/proposal-4-*.sql`, `scripts/drafts/proposal-5-*.sql`.
- Not executable against a disposable Postgres here (no SUPABASE_TEST_DB_URL/pg installed; test project cancelled). Syntax/ordering findings are static.

## v117 - arena course filter

### Signatures vs live
| Object | Live | v117 draft | v117 rollback | Status |
|---|---|---|---|---|
| `_arena_board` | `(p_count integer)` | `(p_count int default 40, p_course text default null)` | `(p_count int default 40)` | **MISMATCH by design**. v117 drops old signature and creates new one. Rollback restores old. |
| `_arena_create_match_core` | `(p_mode text,p_stake integer,p_opponent_id uuid,p_bot text,p_practice boolean)` | adds `p_course text default null` (6th arg) | restores 5 args | Same. |
| `arena_create_match` | 5 args | adds `p_course text default null` | restores 5 args | Same. |
| `arena_enqueue` | `(p_mode text,p_stake integer,p_format text)` | adds `p_course text default null` | restores 3 args | Same. |
| `arena_invite` | `(p_to_user uuid,p_stake integer)` live | draft modifies invite flow/course handling | rollback must restore live invite defs | **REVIEW NEEDED** - full text compare required before apply. |
| `arena_invite_respond` | `(p_invite_id bigint,p_accept boolean)` live | draft modifies; includes course-aware match creation | rollback must restore exact live | **REVIEW NEEDED**. |

### PGRST203 overload risk
- **HIGH**. v117 intentionally `DROP FUNCTION IF EXISTS` old signatures (e.g. `arena_enqueue(text, integer, text);`, `arena_create_match(text, integer, uuid, text, boolean);`) before/with replacement. If drops are missed or re-run partially, old+new overloads could coexist and PostgREST may error PGRST203. Apply must be transactional/ordered and followed by post-apply signature audit.

### Rollback fidelity
- **MEDIUM/HIGH**. Rollback restores old signatures for core functions but **drops `arena_queue.course` column** (`scripts/rollback-v117-arena-course-filter.sql:225`) and reconstructs bodies. It is not proven text-identical to live defs; text-diff against `docs/1v1/_live-fndefs-v117-related.sql` required before live use.
- Rollback is destructive to course metadata stored after v117 apply.

### Syntax/ordering
- Static read: plpgsql bodies look structurally complete; no obvious parse error spotted. **Not a guarantee** - run in disposable DB before live.
- v117 adds `arena_queue.course` column/index (`scripts/migration-v117-arena-course-filter.sql:462-465`); ordering plausible.

### Live-readiness blocker
- **CRITICAL**: FON has 0 mapped active shape-valid NMCN questions on live (LIVE-READONLY-CHECKS 3a). v117 would return `NO_QUESTIONS` for FON.

## v118 - v_competitive_base security_invoker

| Check | Result |
|---|---|
| Live view | `v_competitive_base`, reloptions `null`, def `SELECT id AS user_id, smart_coins AS sc_balance, _competitive_partials(id) AS parts FROM profiles p;` |
| v118 migration | Sets `security_invoker=true`; also tightens grants. Full grant diff needed before apply. |
| v118 rollback | `alter view public.v_competitive_base reset (security_invoker)` - restores invoker behavior off; **does not explicitly restore prior grants** if migration revoked them. |
| Signature/overload risk | **LOW** - view alter, no function overload. |
| Rollback fidelity | **MEDIUM** - may not restore prior broad grants exactly. Live grants currently include anon/auth broad privileges. |

## Proposal #2 drafts (session/auth.uid hardening)

| Check | Result |
|---|---|
| Live state | Session functions are SECURITY DEFINER with `anon=true auth=true` execute: `register_session` (2 overloads), `register_session_soft`, `revoke_session`, `session_is_active`, `touch_session`; `list_active_sessions` exists. `_has_crown` is `anon=true auth=true` and used by `community_profiles` view. `sc_transfer` auth-only. |
| Draft quality | Drafts exist but are **not full-fidelity replacements**; proposal doc describes intent. Need text-diff against live bodies before any apply. |
| Signature risk | **MEDIUM** - replacing same signatures safe if CREATE OR REPLACE used; adding auth checks inside body is compatible. Watch `register_session` overloads (3-arg and 4-arg live). |
| Rollback | Draft rollbacks exist; must be exact live-def restores. **Not verified text-equal**. |
| Caller break risk | **CRITICAL for _has_crown** if auth.uid() owner check added; breaks other-user profile crown display in views. **HIGH** for session functions - JS callers not found but dynamic/runtime SQL callers possible. |

## Proposal #4 draft (is_anonymous enforcement)

| Check | Result |
|---|---|
| Live state | `external.anonymous_users=false`, 0 anon users, anon has no execute on arena RPCs. `/rumble` public; RequireAuth session-only. |
| Draft SQL | `scripts/drafts/proposal-4-anonymous-rls.sql` placeholder/example only, **not apply-ready**. |
| Client patch | `docs/1v1/proposal-4-client-diff.patch` draft comment only. |
| Policy/decision | User decision: guests can play Practice only. Current DB/auth cannot support guest practice without mechanism change. |

## Proposal #5 draft (grant tightening)

| Check | Result |
|---|---|
| Live state | Sensitive tables have broad anon/auth grants (sampled in Phase 1). |
| Draft SQL | Placeholder/sample; **not apply-ready**. No full table-by-table live grant diff embedded. |
| Rollback | Placeholder; must restore exact prior grants. |
| Risk | **HIGH** if applied blindly - can break client reads/writes relying on broad grants even where RLS would allow. |

## Ranked findings

- **CRITICAL**: v117 cannot be safely live-applied now - FON has 0 mapped active shape-valid NMCN questions on live; would break FON.
- **CRITICAL**: Proposal #2 would break `_has_crown`/community profile crown display if owner-only auth.uid() check added; `_has_crown` is used by views for other users.
- **HIGH**: v117 introduces PGRST203 overload risk on create/enqueue/core/board/invite signatures if drop/recreate not atomic/complete; rollback reconstructs defs, not proven text-identical to live.
- **HIGH**: Session-function auth.uid() hardening has unknown caller graph; no JS callers found, but dynamic/runtime SQL callers possible. Applying without caller trace risks breaking auth/session heartbeat.
- **HIGH**: Proposal #4 as-written is not implementable without a chosen guest-practice mechanism; anon sign-ins disabled and anon lacks arena RPC execute.
- **HIGH**: Proposal #5 draft is not apply-ready; broad grant tightening can break legitimate client access paths.
- **MEDIUM**: v118 rollback resets security_invoker but may not restore prior grants exactly.
- **MEDIUM**: Draft SQL syntax/ordering only statically reviewed; no disposable DB execution.
- **LOW**: `_live-fndefs-v117-related.txt` temp artifact created during audit - can be removed if unwanted.
