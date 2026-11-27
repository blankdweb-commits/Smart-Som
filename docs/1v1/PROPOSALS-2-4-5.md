# PROPOSALS 2,4,5 (Draft only - no live DB changes)

**Date:** 2026-11-22  
**Branch:** `fix/arena-investor-round`  
**Status:** Draft/proposal only. No migrations applied. No client behavior changed except documented diffs.

## #2 SECURITY DEFINER functions missing auth.uid() (draft, Round 3 revised)

### Scope change
- **Removed `_has_crown` from hardening scope.** Leave function and grants unchanged. Reason: `community_profiles`/community views run as caller since v116 and `_has_crown` is used for other users' profile crowns; owner-only auth.uid() check would break. Live: anon/auth EXECUTE true (intentional for views).
- Remaining proposal #2 functions split by Round 3 full caller search (`docs/1v1/CODE-AUDIT-NOW.md` 4c).

### Classes

| Class | Functions | Action |
|---|---|---|
| SAFE TO HARDEN | `sc_transfer(p_to_user,p_amount,p_request)` | Already binds sender to `auth.uid()`; keep/affirm. Draft SQL only affirms existing check. |
| NEEDS REVIEW (caller graph incomplete) | `register_session` (2 overloads), `register_session_soft`, `revoke_session`, `session_is_active`, `touch_session`, `list_active_sessions`, `bump_group_quiz_streak`, `get_course_difficulty_status`, `get_one_course_difficulty_status`, `record_course_difficulty_correct`, `record_question_seen`, `lecture_note_attempt`, `admin_set_activation`, `admin_set_role` | Do **not** apply auth.uid() hardening until JS/SQL/runtime callers confirmed. Drafts are review-only comments. |
| DO NOT TOUCH | `_has_crown` | No change. |

### Draft SQL (SAFE TO HARDEN only)
- `scripts/drafts/proposal-2-safe-harden.sql` - affirms `sc_transfer` sender binding; no signature change.
- `scripts/drafts/rollback-proposal-2-safe-harden.sql` - restores live `sc_transfer` def from captured live def.

### Review-only drafts (NOT apply-ready)
- `scripts/drafts/proposal-2-session-auth-uid.sql` - marked NEEDS REVIEW; no `_has_crown`. 
- `scripts/drafts/proposal-2-userid-functions.sql` - marked NEEDS REVIEW; `_has_crown` removed.

## #4 is_anonymous / guest enforcement (draft, REVISED 2026-11-23)

### Product decision (approved)
- **Guests (no session OR `is_anonymous=true`)**: Practice only. No stakes, no ranking, no SC changes, no leaderboard/profile writes.
- **Real account required**: ranked Arena, stakes, wallet/SC, payments, friends, marketplace, lectures, profile updates.

### Live reality (read-only, 2026-11-23, ref `urhc...vd`)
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
