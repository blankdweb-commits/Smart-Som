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

## 4c. Proposal #2 function callers / auth.uid() impact

Inspected live defs: `register_session` (2 overloads), `register_session_soft`, `revoke_session`, `session_is_active`, `touch_session`, `list_active_sessions`, `sc_transfer`, `_has_crown`. All SECURITY DEFINER, anon/auth execute currently true for session functions; `sc_transfer` anon false/auth true.

| Function | Live args | Client/api/edge callers found | Other SQL callers | Auth.uid() risk if added |
|---|---|---|---|---|
| `register_session(p_user_id,p_session_id,p_device_identifier[,p_grace_seconds])` | 3 & 4 arg | **No direct JS/TS caller found in src/api** (rg). | Unknown without full SQL body scan; session management likely called by client RPC. | **HIGH - likely breaks client session registration** if client passes user_id not matching auth.uid() in any edge case, or if called before JWT available. Needs caller audit in app runtime. |
| `register_session_soft(...)` | 3 arg | No JS/TS caller found. | Unknown. | Same. |
| `revoke_session(...)` | 3 arg | No JS/TS caller found. | Unknown. | **HIGH** - could break logout/session cleanup if called with mismatched context. |
| `session_is_active(p_user_id,p_session_id)` | 2 arg | No JS/TS caller found. | Used by other SQL? not confirmed. | **MEDIUM/HIGH** - probing/read path. |
| `touch_session(...)` | 2 arg | No JS/TS caller found. | Unknown. | **HIGH** - heartbeat/update path. |
| `list_active_sessions(p_user_id)` | 1 arg | No JS/TS caller found. | Unknown. | **MEDIUM** - read path. |
| `_has_crown(p_user uuid)` | 1 arg | No src/api callers; SQL view callers: `community_profiles` | views call it with profile row user id | **CRITICAL if auth.uid() required** - would break other-user crown display in community views. Do NOT add auth.uid()=p_user; if hardening, keep as internal definer readable by view owner or check access pattern carefully. |
| `sc_transfer(p_to_user,p_amount,p_request)` | 3 arg | No direct caller found in src/api by name grep; likely used by wallet flows. | Unknown. | **HIGH** - money movement; must bind to auth.uid() as sender but caller audit needed. |

**Gaps:** No JS/TS RPC names found does not prove no callers; could be dynamic or in unsearched files. Full SQL cross-function caller scan not completed. Before applying Proposal #2, do live `pg_proc` body search for each function name and trace all client RPC usage.

## 4d. Practice for visitor with no session

- **Route:** `/rumble` is outside `RequireAuth` in `src/App.jsx:150` (public). Rumble page itself is accessible.
- **UI:** Task 3 adds sign-in card for unauth hub (`src/pages/Rumble.jsx:170,1328-1339`) but does not hard-block practice buttons except normal flow; `startVsBot` exists.
- **Client call:** `startVsBot` -> `arenaCreateMatch({ stake:0, bot, practice:true, course:selectedCourse })` (`src/pages/Rumble.jsx:558-568`) -> `arenaRpc('arena_create_match',...) ` (`src/context/AppContext.jsx:902-971`).
- **Role:** Supabase JS client calls RPC with current session token; with no session, request uses anon key role (`anon`). 
- **DB grant:** live `arena_create_match` has EXECUTE for authenticated/postgres/service_role only; **anon has no EXECUTE** (3c). `_arena_create_match_core`/arena_create_match also have internal `auth.uid()` checks and return UNAUTHENTICATED when null (live def).
- **Result:** A visitor with no session cannot start Practice via arena RPC today; call should fail with permission denied/UNAUTHENTICATED depending on PostgREST grant behavior. No guest practice currently works.
- **Proposal #4 implication:** "Guests can play Practice only" requires a product decision/mechanism: enable anonymous sign-ins + carve out anon session handling, or provide a dedicated guest-practice RPC with strict limits and no SC/stake/ranking writes. **Do not invent mechanism.** With anonymous sign-ins currently disabled (3b) and anon lacking RPC grants (3c), guest Practice is **blocked by current auth/DB posture**.
