# PROPOSALS 2,4,5 (Draft only - no live DB changes)

**Date:** 2026-11-22  
**Branch:** `fix/arena-investor-round`  
**Status:** Draft/proposal only. No migrations applied. No client behavior changed except documented diffs.

## #2 SECURITY DEFINER functions missing auth.uid() (draft)

### Plain English
These functions run with elevated DB privileges. Several accept a caller-supplied user id/session id and do not prove the caller owns that user/session. If anon/authenticated can execute them, a bad actor could manipulate another user's session state or write/read user-scoped records.

### Risk if left as-is
- Session invalidation/hijack primitives: attacker can revoke/register/touch sessions for other users.
- User-state manipulation: quiz/difficulty/question/lecture attempt functions may write under arbitrary user IDs.
- Elevated blast radius because functions are SECURITY DEFINER.

### Function-by-function draft

| Function | Current risk | Proposed fix | Draft SQL |
|---|---|---|---|
| `register_session(p_user_id,p_session_id,p_device_identifier)` | Caller can revoke all active sessions for any user and insert active session. No auth.uid check. | Require authenticated caller and `p_user_id = auth.uid()`; reject service misuse from anon. Keep service_role for admin flows only if needed. | `scripts/drafts/proposal-2-session-auth-uid.sql` |
| `register_session_soft(...)` | Caller can upsert active session by session_id/user_id args. | Same ownership check; if session exists for different user, reject. | same draft |
| `revoke_session(...)` | Caller can revoke another user's sessions. | Require `p_user_id = auth.uid()` or admin role. | same draft |
| `session_is_active(p_user_id,p_session_id)` | Can probe session state for any user. | Require owner or service_role; optionally return false for unauthorized. | same draft |
| `touch_session(p_user_id,p_session_id)` | Can update last_seen for any user's session. | Require owner. | same draft |
| `list_active_sessions(p_user_id)` | Potential session enumeration for arbitrary user. | Require owner/admin. | same draft |
| `_has_crown(p_user uuid)` | Read-only cosmetic check, but takes arbitrary user. | If used only internally, revoke public execute; if public, allow but confirm no sensitive data. Prefer revoke anon/auth execute. | `scripts/drafts/proposal-2-userid-functions.sql` |
| `admin_set_activation/admin_set_role` | Already check `is_admin()/my_role()`; no auth.uid but guarded. | Keep guards; restrict EXECUTE to authenticated/service_role as intended; add explicit `auth.uid() is not null`. | same draft |
| `bump_group_quiz_streak(p_group_id,p_user_id)` | Caller-supplied user id; no auth.uid. | Require `p_user_id = auth.uid()` and membership/authorization checks. | same draft |
| `get_course_difficulty_status/get_one_course_difficulty_status(p_user_id,...)` | Read other users' difficulty state. | Require owner/admin. | same draft |
| `record_course_difficulty_correct(p_user_id,...)` | Write progress for arbitrary user. | Require owner. | same draft |
| `record_question_seen(p_user_id,...)` | Write seen/correct state for arbitrary user. | Require owner. | same draft |
| `lecture_note_attempt(p_user,...)` | Write attempts for arbitrary user. | Require owner. | same draft |

### Draft migration/rollback files
- `scripts/drafts/proposal-2-session-auth-uid.sql`
- `scripts/drafts/rollback-proposal-2-session-auth-uid.sql`
- `scripts/drafts/proposal-2-userid-functions.sql`
- `scripts/drafts/rollback-proposal-2-userid-functions.sql`

## #4 is_anonymous / guest enforcement (draft, REVISED 2026-11-23)

### Product decision (approved)
- **Guests (no session OR `is_anonymous=true`)**: Practice only. No stakes, no ranking, no SC changes, no leaderboard/profile writes.
- **Real account required**: ranked Arena, stakes, wallet/SC, payments, friends, marketplace, lectures, profile updates.

### Live reality (read-only, 2026-11-23, ref `urhcvdcpxhxmmnavkcvd`)
- Auth config: `external.anonymous_users=false`; `auth.users total=60, anon=0, non_anon=60` (`docs/1v1/LIVE-READONLY-CHECKS.md` 3b).
- Arena RPC EXECUTE grants: authenticated/postgres/service_role only; **anon none** (`docs/1v1/LIVE-READONLY-CHECKS.md` 3c).
- Practice path today: `src/pages/Rumble.jsx:558-568` `startVsBot` -> `arenaCreateMatch({stake:0,bot,practice:true,course})` -> `src/context/AppContext.jsx:960-971` `arena_create_match` RPC. `/rumble` is public (`src/App.jsx:150`), but with no session RPC uses anon role and fails; function also expects auth. **Guest Practice does not work today.**

### Mechanism (DO NOT INVENT - needs product+security decision)
- **Option A - Anonymous Supabase session for Practice**: enable `external.anonymous_users`, create anonymous session on explicit "Try Practice" action, allow only practice RPC path. Requires server-side enforcement: anonymous/authenticated caller may only create/join practice bot match with `stake==0, practice==true, bot!=null`; no escrow, no SC ledger/ranking/profile/leaderboard writes; strict rate limits; RLS denies anonymous writes to sensitive tables.
- **Option B - No DB guest play**: keep sign-in required for real RPC practice; offer local/demo UI only with no DB writes/scoring persistence. **This conflicts with "play Practice" if real match RPC is required.**

**STOP/ASK:** Choose Option A or B before implementation. Draft artifacts assume Option A as placeholder only.

### Guest Practice grading rule
- Guest Practice must use same DB grading functions/rules as normal practice; **no client-side grading bypass**.

### Draft artifacts
- DB draft: `scripts/drafts/proposal-4-anonymous-rls.sql` (placeholder, Option A)
- DB rollback: `scripts/drafts/rollback-proposal-4-anonymous-rls.sql` (placeholder)
- Client diff: `docs/1v1/proposal-4-client-diff.patch` (not applied)

## #5 Broad grants vs RLS (draft)

### Plain English
Many sensitive tables grant broad privileges to `anon` and `authenticated`. RLS is enabled, but broad grants mean any policy mistake or SECURITY DEFINER bug has high impact. Least privilege should be enforced at both grant and RLS layers.

### Risk if left as-is
- Accidental data exposure/mutation if a policy is permissive/missing.
- Harder security reasoning and audits.
- Truncate/reference/trigger privileges are unnecessary for normal client roles.

### Table-by-table draft (sampled sensitive tables)

| Table | Current grants (sampled) | RLS | Proposed grants |
|---|---|---:|---|
| profiles | anon/auth broad incl TRUNCATE/REFERENCES/TRIGGER; no UPDATE in sampled output | enabled | authenticated: SELECT, UPDATE (own row via RLS), INSERT only if needed; anon: none or SELECT via tightly scoped view only |
| smart_coin_ledger | anon/auth broad | enabled | authenticated: SELECT own rows; no direct INSERT/UPDATE/DELETE; writes via SECURITY DEFINER RPC only |
| transactions | anon/auth broad | enabled | authenticated: SELECT own; no direct writes |
| question_attempts | anon/auth broad | enabled | authenticated: SELECT/INSERT own via RLS or RPC only; no UPDATE/DELETE/TRUNCATE |
| duels | anon/auth broad | enabled | authenticated: SELECT own; mutations via RPC only |
| duel_waiting | anon/auth broad | enabled | authenticated: SELECT/INSERT/DELETE own via RPC/RLS as needed |
| competitive_matches | anon/auth broad | enabled | authenticated: SELECT participant rows; mutations via RPC only |
| arena_queue | anon/auth broad | enabled | authenticated: RPC only or minimal SELECT/INSERT/DELETE own |
| user_sessions | anon/auth broad | enabled | authenticated: SELECT/INSERT/UPDATE/DELETE own; no anon |
| anonymous_spectators | anon/auth broad | enabled | authenticated/anon as product requires, but minimum; prefer RPC |
| spectator_passes | needs review | enabled/unknown | least privilege per product |
| study_group_members/groups | anon/auth broad | enabled | scoped to membership/visibility; no TRUNCATE/REFERENCES/TRIGGER |
| subscriptions/receipts | anon/auth broad/sensitive | enabled | authenticated: SELECT own; no client writes |

### Draft artifacts
- DB draft: `scripts/drafts/proposal-5-grant-tightening.sql`
- DB rollback: `scripts/drafts/rollback-proposal-5-grant-tightening.sql`

## Verification status
- Draft only. No SQL applied. No live DB changes.
- Client diff for #4 is a proposal artifact only, not applied to app code.
