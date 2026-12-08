ALREADY_IN_MATCH FINDINGS (AB) - read-only trace, one aggregate LIVE read
Report only. No code or SQL changed. The 2.5s invite poll was not touched.

================================================================
AB1 CLIENT TRACE
================================================================
Wrapper: arenaRpc in src/context/AppContext.jsx:903-922 is the ONLY
logger for both messages. Line 910 is the transport/PostgREST-error
branch (console.warn, returns {ok:false,error:code-or-RPC_ERROR});
line 914 is the server-refusal branch (ok:false JSON body, returns
that body). Both are console.warn ONLY - the wrapper changes no
state; callers decide what happens next from the returned value.

arena_enqueue callers in src: exactly ONE call site -
src/pages/Rumble.jsx:768, inside the blitz-waiting pump effect
(Rumble.jsx:750-783). arenaEnqueue itself is defined at
AppContext.jsx:1057 and re-exported at :2732; no other component
calls it. Triggers: the pump runs once immediately on entering
blitz-waiting, then every ARENA_POLL_MS (1500ms) while waiting with
no matchIdRef (Rumble.jsx:780-781). There is NO in-flight guard in
pump(): matchIdRef stays null until a response is adopted, so a slow
or failed first enqueue overlaps the next interval tick, which fires
a second enqueue blindly.

Why twice (ranked):
  1. Pre-existing active match (most likely or co-most-likely): the
     user already had a waiting/ready/active blitz match server-side
     (earlier session, dropped tab, or a first enqueue that succeeded
     server-side while its response was lost to the HTTP/2 failure).
     Every pump tick then honestly returns ALREADY_IN_MATCH.
     Confidence: medium-high that an active match existed (the server
     only returns this error with a matchId from
     _arena_in_active_match - see AB2).
  2. Pump overlap during the fetch failure: first enqueue is slow/
     lost (ERR_HTTP2_PING_FAILED), interval fires again before it
     settles, second enqueue lands after the first created the queue/
     match server-side -> ALREADY_IN_MATCH. Confidence: medium -
     requires the first call to have landed server-side despite the
     client-side failure.
  3. React StrictMode double-mount in dev (main.jsx wraps StrictMode):
     first mount's pump still executes its server call before the
     cleanup flag is observed (stopped is checked only after the
     await at Rumble.jsx:769), second mount enqueues again.
     Confidence: medium for a localhost dev app; cannot distinguish
     2 vs 3 from the log snippet alone.

On ALREADY_IN_MATCH the user does NOT get a generic error banner:
pump checks res.error === 'ALREADY_IN_MATCH' && res.matchId FIRST
(Rumble.jsx:771) and calls resumeArena(matchId), which re-syncs from
arena_state and routes by status (active -> blitz-play, ready ->
countdown, completed/abandoned -> settle -> result, else waiting).
Only if that arena_state fetch also fails does resumeArena return
silently (its caller then sits on the "Finding your opponent..."
waiting screen while the interval keeps retrying enqueue - the log
spam pattern). The mapped copy also exists (Rumble.jsx:64
ALREADY_IN_MATCH: 'You are already in a duel...') if the error ever
reaches arenaFailure without a matchId (invite path). So this trace
cannot produce the earlier generic "Something went wrong" (Bug D):
ALREADY_IN_MATCH is specifically mapped AND intercepted.

Invites TypeError: arena_invites_list goes through the same wrapper
(line 910 branch: TypeError: Failed to fetch is the supabase-js
transport error, logged then returned as {ok:false}). The
arenaInvites wrapper maps any non-ok result to empty
incoming/outgoing arrays - NO visible error, NO state change beyond
empty lists, log spam only (one warn per poll while the transport
is down). After ERR_HTTP2_PING_FAILED the next poll simply retries
on the existing 2.5s ChallengeContext cadence (untouched here).

================================================================
AB2 STUCK-MATCH CHECK (old live functions, saved bodies)
================================================================
Decision point: _arena_in_active_match (docs/1v1/_test-bootstrap.sql
:2501-2514) - SELECT id FROM competitive_matches WHERE format='blitz'
AND status IN ('waiting','ready','active') AND (creator or opponent
= user), newest first. NO age cutoff in the check itself: a match in
those statuses blocks forever until its STATUS changes.
What changes status (traffic-driven sweeps, _arena_sweep :3057 ->
_arena_no_activity_sweep + _arena_sweep_core :3093+):
  - active: heartbeat gap 10s marks disconnected; +15s grace ->
    forfeit (grace_expired) or both_away refund (9.1/9.2).
  - waiting/ready with ready_at set, never started: no_show refund
    after 120s (9.3).
  - waiting, opponent never readied (ready_at IS NULL): no_show
    refund after invite_ttl 60s (9.4, human opponents only).
  - ready bot matches (ready_at set at create): covered by 9.3's
    120s no_show if never started.
  - pending invites: expired after invite_expiry_seconds (600s
    default) in _arena_sweep invite pass.
Caveats: sweeps run only when an arena RPC calls _arena_sweep
(traffic-driven; enqueue/create/state do). With zero arena traffic,
stale rows persist indefinitely. 9.1 needs last_seen_* set (they are
stamped at creation for both sides, so this is not a practical gap).
Aggregate LIVE read (one SELECT via sql-live-readonly.mjs, counts
only, at audit time):
  waiting: under1h 0 | 1-24h 0 | over1day 0
  ready:   under1h 0 | 1-24h 0 | over1day 0
  active:  under1h 0 | 1-24h 0 | over1day 0
  arena_queue rows: 0
  pending invites: 0
The reporting user's match therefore no longer exists server-side
(swept/resolved since their log), consistent with hypothesis 1/2.

================================================================
AB3 IMPACT ON V120
================================================================
v120's precondition aborts if ANY waiting/ready/active match exists
at apply time. On today's counts (0/0/0) it would NOT abort - but
that is a point-in-time snapshot; recheck in the apply window quiet
period (runbook section 2.1 already requires the 0-check).
Safe clearing options, described only (nothing done):
  1. Do nothing + wait for traffic-driven sweep: any arena RPC
     (enqueue/state/create by anyone) runs _arena_sweep first and
     resolves stale rows per the rules above (forfeits refund the
     present player; no-shows refund both). Slowest but zero-touch.
  2. App's own paths: the affected user reopens the app - enqueue
     returns ALREADY_IN_MATCH+matchId, resumeArena re-syncs to the
     live match, or arena_cancel/arena_forfeit from the client ends
     it with the normal settlement semantics.
  3. Operator cleanup inside the apply window (owner runs it after
     "go", per runbook section 2/6): one writer invocation of
     select public._arena_sweep(); against LIVE via the management
     shell, then recount. This applies the SAME rules/resolutions
     as traffic sweeps (no blanket deletes, stakes settle per
     _arena_resolve), then the 0-check passes honestly. Never a
     direct UPDATE/DELETE of match rows by hand.
Not recommended: deleting rows or forcing statuses by SQL outside
_arena_resolve - that strands escrowed stakes (ledger/escrow_amount
divergence) and audit events.

================================================================
SUMMARY
The twice-logged ALREADY_IN_MATCH is the waiting-loop pump reaching
the server while a match already exists for the user (pre-existing
match and/or overlapping pump ticks during the HTTP/2 failure);
the client intercepts it into resumeArena when the state fetch
works, and only the concurrent transport failure (invites TypeError,
same root cause) can strand the user on the waiting screen with log
spam. No stuck matches exist on LIVE right now, so v120's guard
would pass today - recheck at apply time per the runbook.
