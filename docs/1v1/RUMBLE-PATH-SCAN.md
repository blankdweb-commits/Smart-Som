# RUMBLE-PATH-SCAN

Scope: read-only/allowed-doc scan for Stage T2. No DB writes. No src edits.

## Evidence snapshot
- Branch/HEAD: `fix/arena-investor-round` @ `9d596d2`
- Dirty worktree includes modified do-not-touch/unrelated files and modified allowed files: `src/pages/Rumble.jsx`, `src/context/AppContext.jsx` (uncommitted; not edited by this scan). Untracked `docs/1v1/` artifacts exist.
- Missing required Stage T files: `docs/1v1/TEST-PROJECT.md`, `scripts/dev/sql-test.mjs`, `scripts/dev/sql-live-readonly.mjs`.

## End-to-end RPC path

| Path | UI/caller | AppContext wrapper | RPC / params | Notes / severity |
|---|---|---|---|---|
| Create challenge | `Rumble.jsx` invite flow calls `arenaInvite` | `arenaInvite({userId, stake=2, course=null})` (`AppContext.jsx:1073`) | `arena_invite` `{p_to_user,p_stake[,p_course]}` | **OK (course-aware in uncommitted AppContext)**. Client sends course only when provided. Server must still own course authority on accept/respond. |
| Accept/respond invite | `ChallengeContext.jsx:219` `arenaInviteRespond({inviteId,accept})`; Rumble also responds | `arenaInviteRespond` (`AppContext.jsx:1132`) | `arena_invite_respond` `{p_invite_id,p_accept}` | **OK shape**: no client course passed; matches rule "never accepts client course". |
| Matchmaking enqueue | `Rumble.jsx:754` waiting loop | `arenaEnqueue({stake,course})` (`AppContext.jsx:1053`) | `arena_enqueue` `{p_mode:'duel',p_stake,p_format:'blitz',p_course}` | **OK** passes `selectedCourse`. |
| Practice create | `Rumble.jsx:617` bot/practice | `arenaCreateMatch({stake,opponentId,bot,practice,course})` (`AppContext.jsx:960`) | `arena_create_match` `{p_mode,p_stake,p_opponent_id,p_bot,p_practice,p_course}` | **OK** practice carries course. |
| Ready/start | `arenaReady`/`arenaStart` | wrappers `:1035/:977` | `arena_ready`, `arena_start` by `p_match_id` | Contract by match id; no course param. |
| Answer/skip | play flow | `arenaAnswer({matchId,questionIndex,selected,skipped})` (`:980`) | `arena_answer` `{p_match_id,p_question_index,p_selected,p_skipped}` | Verify selected is option text/contract expected by v120. |
| State/poll | waiting/play/settle | `arenaState` (`:1013`) | `arena_state` `{p_match_id}` | Authoritative poll; client applies returned state. |
| Heartbeat | play interval | `arenaHeartbeat` (`:987`) | `arena_heartbeat` `{p_match_id}` | Balance sync present. |
| Settle/outcome | end/cancel paths | `arenaSettle`/`arenaOutcome` | `arena_settle`/`arena_outcome` | Normal completion path. |
| Cancel/forfeit/leave | cancel/forfeit/watchdog | `arenaCancel`/`arenaForfeit`/`arenaLeaveQueue` | `arena_cancel`,`arena_forfeit`,`arena_leave_queue` | Cancel leaves queue first (`Rumble.jsx:703`). |
| Roster/courses/history | scholars/history UI | `arenaRoster`/`arenaCourses`/`arenaHistory` (`:1071-1072`) | `arena_roster`,`arena_courses`,`arena_history` | **Minor**: wrappers exist; UI usage/eligibility filtering needs runtime confirmation. |

## Picker / course source / dead code

- `COURSES` exported by `src/data/courses.js`; Rumble imports `COURSES, COURSE_KEY` (`Rumble.jsx:14`). Course picker renders `COURSES` (`Rumble.jsx:1518` area). **OK**.
- `PRACTICE_SUBJECT_FOR_COURSE` and `resolvePracticeSubject` defined in `src/data/courses.js`; `git grep` shows **no src importers**. **Low/cleanup**: dead for 1v1 path; confirm not needed by lecture/practice outside 1v1 before removal.
- Picker order is `COURSES` array order: Pharmacology, FON, Medsurg, Anatomy, Reproductive Health. **Confirm product expectation**; Pharmacology is UNCONFIRMED/NO_QUESTIONS until seeded.

## Practice, bot, matchmaking, invite, question source

- **Practice/bot**: `startVsBot` uses `arenaCreateMatch(... practice:true, course:selectedCourse, stake:0, bot)`; same-course course passed. **OK**.
- **Matchmaking**: waiting loop re-enqueues with `course:selectedCourse`; roster polled with stake+query. **OK**.
- **Invites**: challenge handoff uses ChallengeContext `arenaInvites/arenaInviteReady/arenaInviteRespond/arenaInviteCancel`; invite creation passes course in AppContext wrapper. **Needs runtime proof** accept uses inviter/course DB value, not client.
- **Question source**: client consumes `arena_state.questions`; server-side source of truth is v120 RPC family. **No client-side legacy question routing found in Rumble path scan**; confirm server behavior for pre-migration matches.

## Contracts / state / timer / 401

- **State transitions**: Rumble handles `MATCH_NOT_WAITING` by reconciling via `arenaState` (`AppContext.jsx:1035-1051`) - good stale-state defense.
- **Timer authority**: play clock uses `endsAt` from `arenaStart/arenaState` (`endTimeRef.current = Date.parse(res.endsAt)`); heartbeat re-syncs. **OK pattern**; verify no client-only authority.
- **Polling**: matchmaking 2s pump, roster 4s/12s search, play heartbeat/tick; ChallengeContext owns invite poll. Watch for duplicate polls/load.
- **401/auth**: Rumble uses AppContext session-aware RPC wrappers; `arenaRpc` returns null/data on error and logs warn. Console-fixes patch exists but is unapplied (`docs/1v1/console-fixes-401.patch`); **F7e browser proof still needed**.

## High/medium findings

1. **High - TEST e2e blocked**: missing `docs/1v1/TEST-PROJECT.md`, `scripts/dev/sql-test.mjs`, `scripts/dev/sql-live-readonly.mjs`; `e2e:arena`/`e2e:blitz-duel` guard refuses live. Cannot baseline/fix/test on TEST until resolved.
2. **High - Live SQL gateway unavailable**: `SUPABASE_ACCESS_TOKEN` invalid for Management API in prior checks; fresh live `pg_get_functiondef`/rollback refresh not satisfiable.
3. **Medium - Uncommitted Rumble/AppContext drift**: worktree has large uncommitted Rumble changes (guest/demo/result-screen-related imports/code paths, `ArenaMatchResult` imported but grep shows only import line; `phase==='blitz-result'` still renders inline result). Risk of accidental commit/scope creep; must keep results-screen code uncommitted and not production-reachable.
4. **Medium - v120 route-by-course strictness**: `_cm_serve_questions` is id-set based with blitz/legacy fallback; not explicit `match.course` param. Acceptable if pre-migration/null-course rows keep legacy and new matches are course-bound; needs T3/T5 DB proof.
5. **Low - Dead exports**: `resolvePracticeSubject`/`PRACTICE_SUBJECT_FOR_COURSE` unused in src.

## T1b-d quick answers

- **Where is `resolvePracticeSubject` used?** Defined `src/data/courses.js`; no src imports/usages found by `git grep`.
- **Why picker/drift showed missing export?** Prior working-tree/export drift; fixed by restoring named `COURSES` export in `9d596d2` (scope deviation noted). Current worktree still has unrelated dirty files.
- **Practice/bot still referencing removed subject system?** Rumble 1v1 path passes `course` to arena RPCs; no `resolvePracticeSubject`/legacy subject resolution in scanned Rumble/AppContext arena wrappers. Confirm lecture/practice non-1v1 separately if touched.
- **Client imports old `public.questions`?** No direct client Supabase query to `public.questions` found in Rumble/AppContext arena path; question delivery is via arena RPC state. Legacy fallback is server-side concern.
