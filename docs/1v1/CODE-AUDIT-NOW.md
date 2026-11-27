# CODE AUDIT NOW

Date: 2026-11-23
Branch: fix/arena-investor-round
Scope: read-only code audit. No DB changes, no app behavior changes.

## 4a. Match-start paths (1v1/Arena) - p_course confirmation

| Path | UI entry | File:line | Calls | Sends `p_course`? | Notes |
|---|---|---|---|---|---|
| Enter Arena (real scholars / queue) | "Enter arena ? {course}" button -> `enterArena()` -> scholars screen -> queue/join flow; actual queue join uses `arenaEnqueue` | `src/pages/Rumble.jsx:542` (enterArena, selects course/persists), `src/pages/Rumble.jsx:701` (`arenaEnqueue({ stake: ARENA_STAKE, course: selectedCourse })`) | `arena_enqueue` via AppContext `arenaEnqueue` `src/context/AppContext.jsx:1053-1057` | **YES** | `p_course: course` passed. |
| Practise vs bot (picker/bots) | "Practise vs a Bot" / bot button | `src/pages/Rumble.jsx:558-568` `startVsBot` calls `arenaCreateMatch({ stake: 0, bot: botKey, practice: true, course: selectedCourse })` | `arena_create_match` via `src/context/AppContext.jsx:960-971` | **YES** | `p_course: course` passed. |
| House bot / direct bot create from adopt flow | `adoptArena` handles created match; bot creation is via `startVsBot` | `src/pages/Rumble.jsx:564,370` | `arena_create_match` | **YES** | No separate House-bot path without `startVsBot` found. |
| Rematch | Result screen "Fight Again"/"Rematch" buttons | `src/pages/Rumble.jsx:1951,2051-2052` call `resetToPicker('abandoned-rematch'|'rematch')` | **No RPC rematch call** | **N/A - no match-start RPC** | Rumble rematch resets to picker; user starts new match manually. `AppContext` has no `arenaRematch`. Blitz Duel has separate `blitz_duel_rematch` RPC (`scripts/e2e-blitz-duel.mjs`), not Rumble arena. |
| Invite accept | Incoming invite Accept -> `answerInvite(iv,true)` | `src/pages/Rumble.jsx:619-638` calls `arenaInviteRespond({ inviteId, accept })`; on ok adopts `res.matchId` | `arena_invite_respond` via `src/context/AppContext.jsx:1130-1136` | **NO p_course arg in client call** (server-side) | Client cannot send course; invite respond creates/adopts match server-side. v117 draft adds course to `arena_invites`/`arena_invite`/`arena_invite_respond` - **required for course lock**. Live `arena_invite_respond` has no course param (`docs/1v1/_live-fndefs-v117-related.sql`). |

**Flagged:** Invite accept path does not send `p_course` from client (expected) but live server invite flow has no course awareness; v117 draft must be reviewed to ensure invite-created matches carry the inviter/selected course. Rumble rematch is not a direct RPC rematch - acceptable if picker forces course selection; verify course persists.

## 4b. _has_crown call sites

| Location | File:line | Context | Other users' profiles or own? |
|---|---|---|---|
| SQL function def | `scripts/migration-v92-cosmetics-crown.sql:276` defines `public._has_crown(p_user uuid)` | SECURITY DEFINER helper; returns boolean crown ownership | N/A (definition) |
| View: community_profiles | `scripts/migration-v92-cosmetics-crown.sql:544` `public._has_crown(p.id) as has_crown` | Profile row for any profile `p.id` in view | **Other users' profiles** (public/community profile surface) |
| View: community_profiles (v116 copy) | `scripts/migration-v116-community-view-security-invoker.sql:60` | Same | **Other users' profiles** |
| RPC: has-crown check in v92/v97 blocks | `scripts/migration-v92-cosmetics-crown.sql:753`, `scripts/migration-v97-profile-visibility.sql:182` | `'hasCrown', public._has_crown(p_user)` in JSON payload | Depends on `p_user` passed; audit caller - likely own or viewed user |
| E2E comment | `scripts/e2e-relationships.mjs:410,414` | Notes view permission dependency | N/A |
| Deploy verify | `scripts/verify-deploy-config.mjs:4164-4173` | Ensures execute grant remains for anon/authenticated because views call it | N/A |
| Draft proposal | `scripts/drafts/proposal-2-userid-functions.sql:9` | Candidate for restriction review | N/A |

**No `_has_crown` / `has_crown` RPC call found in `src/` or `api/` JS/TS/JSX files.** Crown appears on other users' profiles through SQL views (`community_profiles`).

## 4c. Proposal #2 function callers / auth.uid() impact (Round 3 full search)

Search scope: whole repo (src/, api/, supabase/, scripts/, docs - including rpc('name'), template strings, SQL files), excluding node_modules/dist/.git and live-def dumps. Live DB: searched pg_proc.prosrc of all non-internal public/auth/extensions functions for calls to these names; checked pg_trigger, public views/matviews, pg_policies, cron.job. **No runtime client callers found in src/api; no DB internal callers/triggers/views/policies/cron hits found.** This does not prove impossibility of dynamic/external callers; classify conservatively.

| Function | Live def / grants | Repo callers | DB callers (prosrc/triggers/views/policies/cron) | User id passed | Runs with user JWT / service-role / cron? | Break if auth.uid() check added? | Class |
|---|---|---|---|---|---|---|---|
| register_session(p_user_id,p_session_id,p_device_identifier) | SECDEF, anon/auth EXECUTE true, no auth.uid() | No src/api/runtime caller found by grep | none found | caller-supplied p_user_id | expected user JWT client RPC; unknown | **unknown/high** - would break legitimate client if any caller mismatches; safe if caller always passes own id and has JWT | NEEDS REVIEW |
| register_session(p_user_id,p_session_id,p_device_identifier,p_grace_seconds) | same | no | none found | own intended | user JWT | unknown/high | NEEDS REVIEW |
| register_session_soft(...) | SECDEF, anon/auth true | no | none found | own intended | user JWT | unknown/high | NEEDS REVIEW |
| revoke_session(...) | SECDEF, anon/auth true | no | none found | own intended | user JWT | unknown/high | NEEDS REVIEW |
| session_is_active(p_user_id,p_session_id) | SECDEF STABLE, anon/auth true | no | none found | own intended | user JWT | unknown/high (read) | NEEDS REVIEW |
| touch_session(p_user_id,p_session_id) | SECDEF, anon/auth true | no | none found | own intended | user JWT | unknown/high | NEEDS REVIEW |
| list_active_sessions(p_user_id) | SECDEF STABLE, anon/auth true | no | none found | own intended | user JWT | unknown/high | NEEDS REVIEW |
| bump_group_quiz_streak(p_group_id,p_user_id) | SECDEF, anon/auth true, no auth.uid(); checks membership exists | no JS caller found | none found | caller-supplied p_user_id | user JWT expected | **medium** - can be hardened to auth.uid()=p_user_id but confirm group quiz flow | NEEDS REVIEW |
| get_course_difficulty_status(p_user_id) | SECDEF, anon/auth true | no | none found | own intended | user JWT | unknown | NEEDS REVIEW |
| get_one_course_difficulty_status(p_user_id,p_course_key) | SECDEF, anon/auth true | no | none found | own intended | user JWT | unknown | NEEDS REVIEW |
| record_course_difficulty_correct(p_user_id,p_course_key,p_difficulty) | SECDEF, anon/auth true | no | none found | own intended | user JWT | unknown | NEEDS REVIEW |
| record_question_seen(p_user_id,p_question_id,p_correct) | SECDEF, anon/auth true | no | none found | own intended | user JWT | unknown | NEEDS REVIEW |
| lecture_note_attempt(p_user,p_note,p_score,p_total,p_client_request_id) | SECDEF, anon/auth true | no | none found | own intended | user JWT | unknown | NEEDS REVIEW |
| admin_set_activation(p_user_id,p_activated) | SECDEF, anon/auth true but has is_admin() guard | no JS caller found | none found | target user, admin-only | admin JWT | **low if also require auth.uid() not null**; but no JS caller found - confirm admin UI path | NEEDS REVIEW |
| admin_set_role(p_user_id,p_new_role) | SECDEF, anon/auth true but has is_admin()+role guard | no JS caller found | none found | target user, admin-only | admin JWT | low if auth.uid() not null | NEEDS REVIEW |
| sc_transfer(p_to_user,p_amount,p_request) | SECDEF, auth EXECUTE only (anon false), **already uses auth.uid() as sender** | no direct rpc name found by grep; wallet flows likely call it | none found | sender=auth.uid() (internal), recipient param | user JWT | **no** for sender binding (already bound); adding redundant check ok | SAFE TO HARDEN (already hardened) |

**Notes:** "No JS caller found" came from repo grep including `rpc('...')` and plain names; dynamic string construction still possible. DB search covered pg_proc.prosrc/triggers/views/policies/cron - none found. Because caller graph is incomplete, session/difficulty/admin functions are **NEEDS REVIEW**, not auto-hardened. `_has_crown` removed from Proposal #2 hardening scope (community views depend on it; see section 5/proposal doc).

## 4d. Practice for visitor with no session

- **Route:** `/rumble` is outside `RequireAuth` in `src/App.jsx:150` (public). Rumble page itself is accessible.
- **UI:** Task 3 adds sign-in card for unauth hub (`src/pages/Rumble.jsx:170,1328-1339`) but does not hard-block practice buttons except normal flow; `startVsBot` exists.
- **Client call:** `startVsBot` -> `arenaCreateMatch({ stake:0, bot, practice:true, course:selectedCourse })` (`src/pages/Rumble.jsx:558-568`) -> `arenaRpc('arena_create_match',...) ` (`src/context/AppContext.jsx:902-971`).
- **Role:** Supabase JS client calls RPC with current session token; with no session, request uses anon key role (`anon`). 
- **DB grant:** live `arena_create_match` has EXECUTE for authenticated/postgres/service_role only; **anon has no EXECUTE** (3c). `_arena_create_match_core`/arena_create_match also have internal `auth.uid()` checks and return UNAUTHENTICATED when null (live def).
- **Result:** A visitor with no session cannot start Practice via arena RPC today; call should fail with permission denied/UNAUTHENTICATED depending on PostgREST grant behavior. No guest practice currently works.
- **Proposal #4 implication:** "Guests can play Practice only" requires a product decision/mechanism: enable anonymous sign-ins + carve out anon session handling, or provide a dedicated guest-practice RPC with strict limits and no SC/stake/ranking writes. **Do not invent mechanism.** With anonymous sign-ins currently disabled (3b) and anon lacking RPC grants (3c), guest Practice is **blocked by current auth/DB posture**.
