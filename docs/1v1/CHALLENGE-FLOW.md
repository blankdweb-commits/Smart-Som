# CHALLENGE-FLOW (P2D)

Read-only audit of live schema/functions and client code. No live writes.

## Live invite functions (pg_get_functiondef)

| Function | Args | Notes |
|---|---|---|
| `arena_invite` | `p_to_user uuid, p_stake integer` | Validates auth, stake, balance, target active match, blocked/open pair; inserts `arena_invites(from_user,to_user,stake,status='pending',created_at)`. No course. |
| `arena_invite_respond` | `p_invite_id bigint, p_accept boolean default true` | Locks invite, checks recipient/expiry; decline sets declined; accept calls `arena_create_match(p_mode=>'duel',p_stake=>v_inv.stake,p_opponent_id=>v_inv.from_user)` - **no course**. Sets accepted+match_id. |
| `arena_invites_list` | none | Returns incoming/outgoing/ready; sweeps expired pending invites; no course field. |
| `arena_invite_ready` | `p_invite_id bigint` | Marks inviter ready handoff (migration v84 behavior per comments/code). |
| `arena_invite_cancel` | `p_invite_id bigint` | Cancels pending invite. |
| `_arena_expire_invites` | none | Expires pending invites past window. |

## `arena_invites` columns (live)
`id, from_user, to_user, stake, status, match_id, created_at, responded_at, pushed_at, joined_at` - **no `course` column**.

## Where course is set today
- Client-only: `selectedCourse` state/localStorage key `polynurse.1v1.course` (`src/data/courses.js`, `src/pages/Rumble.jsx:14,191,542`).
- Passed to `arenaCreateMatch({..., course:selectedCourse})` (`Rumble.jsx:564`) and `arenaEnqueue({stake, course:selectedCourse})` (`Rumble.jsx:701`).
- **Not sent to `arenaInvite`** (`AppContext.jsx:1071-1073` sends only `p_to_user,p_stake`; `Rumble.jsx:613` calls `arenaInvite({userId, stake})`).
- **Not stored on `arena_invites`**; server has no invitee course.

## Invitee notification
- **Polling**: `ChallengeContext.jsx` polls `arenaInvites()` every `POLL_MS=2500` (`ChallengeContext.jsx:39,158`), paused when tab hidden (`visibilitychange`). It also subscribes to broadcast channel `arena:challenge` (`ChallengeContext.jsx:68-72`) as best-effort nudge on accept; poll is fallback.
- `Rumble.jsx` refreshes invites on mount (`Rumble.jsx:535`) and after invite actions; comments explicitly say it does not poll invites because ChallengeContext already does app-wide (`Rumble.jsx:764-768`).
- **No new realtime channels needed** to carry course once `arena_invites_list` includes `course`.

## Client files/lines
- `src/pages/Rumble.jsx:177,220-221,576-580,606-617,619-638,640-645,1681-1733` - invite state, refresh, send, respond, cancel, invite UI.
- `src/pages/Rumble.jsx:564,701` - practice/create/enqueue pass course.
- `src/context/AppContext.jsx:1071-1076,1090-1138,2718-2719` - arenaInvite/arenaInvites/arenaInviteReady/arenaInviteRespond/arenaInviteCancel wrappers.
- `src/context/ChallengeContext.jsx:14,39,64-259` - poll/popup/handoff/respond/cancel.
- Friends page Challenge button: `src/pages/Friends.jsx` not present in grep; challenge flow lives in Rumble/ChallengeContext. `Challenges.jsx` has no `arenaInvite` call.

## Is invitee's picked course known to server?
**No.** It is stored only in browser localStorage (`polynurse.1v1.course`) and passed only to create/enqueue RPCs. Invite create/respond/list carry no course.
