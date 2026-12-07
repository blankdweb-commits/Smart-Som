BUG D FINDINGS (diagnosis only - D1 to D3)
Repo: Smart-Som, base commit 72bbf1c. No network calls were made for this
diagnosis. No e2e was run. The user's exact error text, screen and URL had
not arrived when this was written; D2/D3 findings below are from code only
and should be re-checked against that text when it arrives.

================================================================
D1 ENVIRONMENT
================================================================

D1.1 Which Supabase project does the app build use?
src reads these VITE_ names for the Supabase URL and key
(src/utils/supabase.js:12,16-18):
  VITE_SUPABASE_URL
  VITE_SUPABASE_PUBLISHABLE_KEY
  VITE_SUPABASE_ANON_KEY
Fallbacks hardcoded in the same file (src/utils/supabase.js:9-10) point at
the same project when the env vars are absent.

Local .env (names only; values not printed):
  VITE_SUPABASE_URL ref = urhc...vd, live = true
  VITE_SUPABASE_PUBLISHABLE_KEY: not present under that name in .env
  VITE_SUPABASE_ANON_KEY: present
So the local build uses LIVE (urhc...vd). It does NOT use TEST
(.env also carries SUPABASE_TEST_URL ref nsku...cs, which src does not read
for the browser client).

D1.2 Is VITE_ARENA_COURSE_RPC set?
  .env: unset (name absent)
  .env.example: unset (name absent)
  shell environment: unset
Per src/lib/arenaRpcArgs.js:10 the flag is ON only for the exact value "1",
so every build from this checkout sends NO p_course argument.

D1.3 LIVE inventory (docs/1v1/_live-inventory.json, file only; no network)
Present on LIVE with the pre-v120 signatures (no p_course anywhere):
  arena_create_match(p_mode text, p_stake integer, p_opponent_id uuid,
                     p_bot text, p_practice boolean)
  arena_enqueue(p_mode text, p_stake integer, p_format text)
  arena_invite(p_to_user uuid, p_stake integer)
  arena_invite_respond(p_invite_id bigint, p_accept boolean)
  arena_state(p_match_id uuid)
  arena_settle(p_match_id uuid)
  arena_outcome(p_match_id uuid)   (also present)
Table public.blitz_duel_questions IS present, columns:
  id, question_text, options, correct_answer, explanation, subject, topic,
  difficulty, cognitive_level, category, source, content_hash, created_at,
  updated_at

Absent on LIVE (these are added by v120 / v121 drafts):
  arena_courses()            - v121; AppContext wraps it
                               (AppContext.jsx:1079) but NO src caller reads
                               it (definition + export only), so its absence
                               cannot break the picker.
  arena_history(...)         - v121
  _arena_course_subject(...) - v120/v121
  _arena_match_courses(...)  - v121
  _arena_settlement_summary(...)- v121
  competitive_matches.course - v120 column; absent (inventory column list)
  arena_queue.course         - v120 column; absent
  arena_invites.course       - v120 column; absent

What useArenaSettle.js / ArenaResultHost.jsx call or read, by source:
  Calls (through Rumble.jsx:979-982 wiring):
    arena_settle   via arenaSettle   - PRESENT on LIVE (old signature)
    arena_state    via fallbackState - PRESENT on LIVE (old signature)
  Reads that only v120/v121 supply (absent on LIVE):
    course, courseSubject, questionCount   - Host.jsx:125-127;
      v121 arena_state/arena_settle emit all three (migration-v121:728,806)
    coursesPlayed, courseBreakdown         - Host.jsx:142-145,204-213;
      v121 emits them (migration-v121:892-893,1150-1151,1286-1287)
    settlement object with ledgerEntries / netChange - Host.jsx:187-195;
      v121 _arena_settlement_summary (migration-v121:8). The metrics
      builder synthesises a fallback settlement from stake/myDelta
      (arenaResultMetrics.js:222-238), so this degrades, not breaks.
    answeredAt per answer, durationSeconds, timestamps - v121
      _arena_review / arena_state; only used for timing metrics, which
      return hasTiming=false without them (arenaResultMetrics.js:51-62).
  Reads the Host makes that even v121 does not populate through the
  metrics builder (always undefined, sections hidden by the screen):
    rewards, rank, streak, stats, h2h - Host.jsx:256-260 passes
    matchView.* but buildAuthoritativeMatchView returns none of these
    keys (arenaResultMetrics.js:262-301). Screen hides them
    (ArenaResultScreen.jsx RankPanel/StreakPanel/StatsPanel guards).

================================================================
D2 COURSE PICKER AND THE DEFAULT ERROR
================================================================

D2.1 Generic fallback message sites (arena flows)
The exact user error text had not arrived; the candidate default strings
in the arena flows are:

message                          | file:line                     | trigger
"Something went wrong.          | Rumble.jsx:68                 | ARENA_ERROR_COPY.NETWORK_OR_RPC,
 Try again."                    | (ARENA_ERROR_COPY map)        | the fallback for every unmapped code
                                 | Rumble.jsx:1637,1690,1906,    | picker/bots/scholars/blitz-waiting
                                 | 1926 (render sites)           | phaseError banners:
                                 |                               |   ARENA_ERROR_COPY[phaseError] ||
                                 |                               |   ARENA_ERROR_COPY.NETWORK_OR_RPC
                                 | ArenaResultHost.jsx:293       | rematch actionError fallback
"Something went wrong here"      | ErrorBoundary.jsx:31          | root ErrorBoundary (App.jsx:198)
                                 |                               | catches any render throw in the
                                 |                               | arena tree and replaces the page
"Authentication is unavailable.  | src/utils/supabase.js:7-8     | comment only: would fire if the
 Please try again later."       | (comment)                     | client were null; with the LIVE
                                 |                               | fallback key it is not null
"Pick a course and try again,   | Rumble.jsx:65 (INVALID_COURSE)| mapped code INVALID_COURSE on
 or refresh the page."          | ArenaResultHost.jsx:268       | picker/result actions; NOT generic
"1v1 is being updated. Refresh  | Rumble.jsx:67 (PGRST202)      | mapped missing-function code
 and try again."                |                               |

Mechanism confirmed from code: arenaFailure (Rumble.jsx:596-601) sets
phaseError to res.error (or NETWORK_OR_RPC when res is null, or the raw
string 'UNKNOWN' when res exists without .error). Every banner then does
ARENA_ERROR_COPY[phaseError] || ARENA_ERROR_COPY.NETWORK_OR_RPC. So ANY
server/PostgREST code not in the 11-key map at Rumble.jsx:57-69 renders
as the default "Something went wrong. Try again." with the code hidden.
That is the confirmed default-error path. Which specific code the user
hit cannot be known until their exact text/URL arrives (inferred).

D2.2 Picker data source
The picker renders from the STATIC list with no network read:
  COURSES.map(...) at Rumble.jsx:1643-1654, imported from
  src/data/courses.js:1 (the file named src/lib/arenaCourses.js in the
  brief does not exist; src/data/courses.js is the static list).
  selectedCourse initialises from localStorage COURSE_KEY validated
  against COURSES, else COURSES[0] (Rumble.jsx:199-206, the F6 fix).
No course count is fetched, no DB read feeds the picker or the
"Enter arena" button (Rumble.jsx:1661-1666, goPhase only), and
arenaCourses() (AppContext.jsx:1079) has no caller in src.
One non-network gate can replace the picker entirely: canAffordStake =
smartCoins >= 5 (Rumble.jsx:1400); below that the picker block is
replaced by the "Not enough Smart Coins" card (Rumble.jsx:1622-1632),
which is intended copy, not the default error.

D2.3 Press of Play / Practise to the first RPC (flag unset)
"Enter arena" (Play) itself does no RPC: requireAuth(enterArena) ->
goPhase('scholars') (Rumble.jsx:1661,589). The first RPCs after that:
  Practice (bots screen tap -> startVsBot, Rumble.jsx:605,621):
    arenaCreateMatch -> arena_create_match with, flag off
    (buildCreateMatchArgs, src/lib/arenaRpcArgs.js:12-22):
      p_mode, p_stake, p_opponent_id, p_bot, p_practice   (NO p_course)
  Enqueue (Enter arena -> scholars -> blitz-waiting pump, Rumble.jsx:766):
    arenaEnqueue -> arena_enqueue with, flag off
    (buildEnqueueArgs, arenaRpcArgs.js:24-32):
      p_mode, p_stake, p_format                            (NO p_course)
  Challenge (inviteScholar, Rumble.jsx:671):
    arenaInvite -> arena_invite with, flag off
    (buildInviteArgs, arenaRpcArgs.js:34-41):
      p_to_user, p_stake                                   (NO p_course)
These argument sets match the LIVE signatures in D1.3 exactly (also
proven offline by scripts/dev/test-arena-flag.mjs against the inventory
file). Error-code mapping from F6, ARENA_ERROR_COPY (Rumble.jsx:57-69):
  PGRST202 -> "1v1 is being updated. Refresh and try again."
    (arenaRpc maps PostgREST missing-function errors to PGRST202,
     AppContext.jsx:909-911)
  INVALID_COURSE -> "Pick a course and try again, or refresh the page."
  ALREADY_IN_MATCH -> "You are already in a duel. Finish or cancel it
    first." (and both practice/challenge/enqueue callers resume the
    existing match instead when res.matchId is present)
  NO_QUESTIONS, INSUFFICIENT_SC, OPPONENT_INSUFFICIENT_SC,
  OPPONENT_REQUIRED, INVALID_STAKE, PRACTICE_NEEDS_BOT,
  NO_OPPONENT_FOUND -> each has its own line.
  Anything else (e.g. UNKNOWN, RPC_ERROR, PGRST204, 42501, or a new
  server code) -> NETWORK_OR_RPC default text, code not shown.
Which path turns an old-live-function response into the default error:
  any arenaFailure caller (practice Rumble.jsx:624 -> bots banner;
  invite Rumble.jsx:674 -> scholars banner; enqueue Rumble.jsx:772 ->
  scholars banner) whose res.error is unmapped - confirmed mechanism,
  specific code inferred pending the user's exact text.
Note: arenaCreateMatch and arenaEnqueue have NO PGRST202 retry without
p_course, unlike arenaInvite (AppContext.jsx:1084-1086). With the flag
unset this cannot fire (no p_course is sent); with flag "1" against the
old LIVE functions it would surface the mapped PGRST202 line, still not
the default text.

D2.4 Picker labels vs stored subjects
Static picker labels are src/data/courses.js:1. Stored subjects are the
v120 mapping (migration-v120 header lines 10-16 and
_arena_course_subject lines 48-55; identical in v121 lines 31-36).

label (picker)        | stored subject (blitz_duel_questions.subject)
Pharmacology          | Pharmacology
FON                   | Foundation of Nursing
Medsurg               | Medical-Surgical Nursing
Anatomy               | Anatomy & Physiology
Reproductive Health   | Reproductive Health and Maternity Nursing

Confirmed from code: the inverse map in ArenaResultHost.jsx:8-14
(SUBJECT_TO_PICKER) matches these strings exactly, as does
PRACTICE_SUBJECT_FOR_COURSE in src/data/courses.js:8-18 for the
practice deep-link subjects (a separate quiz namespace).
v119 seed draft (migration-v119-1v1-seed-blitz-bank.sql): the only
subject it INSERTs is "Reproductive Health and Maternity Nursing"
(header lines 6-10: 441 rows; Pharmacology = 0 until its file is
restored; Anatomy & Physiology / Foundation of Nursing /
Medical-Surgical Nursing are pre-existing LIVE subjects receiving 0
inserts). Every stored-subject string above appears verbatim in the
v119 draft (Pharmacology only in its header comment, with no rows).
Result: NO spelling/case/spacing mismatch found between picker label,
stored subject, v120/v121 mapping and Host inverse map. CONFIRMED.
Caveat (inferred, data not code): Pharmacology has no seeded rows, so
under v120/v121 it would return NO_QUESTIONS; under the current LIVE
functions the picker course is not sent at all (flag unset), so this
cannot be the present picker error.

================================================================
D3 RESULT PAGE
================================================================

D3.1 Trace: match end to render
  Clock zero / heartbeat terminal -> settleArena(mid)
  (Rumble.jsx:927 tick, :937 heartbeat, :1045 reconnect).
  settleArena (:985-991): if USE_NEW_RESULT, goPhase('blitz-result',
  'settling') immediately, then startSettle -> useArenaSettle.run sets
  settleState='confirming' (useArenaSettle.js:49).
  Host while confirming: view {status:'loading'} (Host.jsx:154-159) ->
  ArenaResultScreen LoadingBody ("Confirming your score").
  arenaSettle RPC (arena_settle, old LIVE signature OK) ->
  useArenaSettle.js:54: res.ok/settled/status settled/alreadySettled ->
  settleState='confirmed', onConfirmed(res) -> finishArena(res)
  (Rumble.jsx:982,954-977):
    setBlitzResult(res); remove ACTIVE_ARENA_KEY;
    await arenaState(mid) -> setArenaFinalState + setArenaReview
    (only if st.ok; arenaRpc never throws, it returns {ok:false});
    refreshSmartCoins(); maybe syncAchievements();
    goPhase('blitz-result','settled').
  Render (Rumble.jsx:2078-2106): phase==='blitz-result' &&
  USE_NEW_RESULT -> <ArenaResultHost settleState matchState=
  arenaFinalState settleResult=blitzResult meId myCard review ...>.
  Host memo (Host.jsx:153-183):
    confirming            -> status 'loading'
    unconfirmed|!matchView-> status 'unconfirmed' (+retry/back handlers)
    otherwise             -> status 'final' + resolveOutcomeAndLeft
  matchView = buildAuthoritativeMatchView(state, settleResult)
  (arenaResultMetrics.js:189-302): returns null unless a source has
  ok:true AND status is 'completed'|'abandoned' (:190-194).
  Screen dispatch (ArenaResultScreen.jsx:990-1018): loading ->
  LoadingBody; final+win/loss/draw/forfeit/practice -> that body;
  final+unknown outcome -> UnconfirmedBody; anything else ->
  UnconfirmedBody.
  Other (non-useArenaSettle) paths into finishArena: adoptArena
  reconciled (:468), resumeArena (:520), waiting-loop poll (:760),
  forfeit (:1000), reconnect (:1051). Those bypass useArenaSettle, so
  settleState stays 'idle' (resetSettle in adoptArena :441); the Host
  treats idle like the final branch - by design, not a stall.
  What sets blitzResult: finishArena only (:956) plus cancelArena
  (:718). What sets matchView: the Host memo only. settleState:
  useArenaSettle only.

D3.2 Fields passed into ArenaResultScreen vs a REAL old-function match
"Populated?" is judged against the old LIVE shapes the pre-existing
client code was written for (resultForMe Rumble.jsx:1355-1385,
cardFrom :135-141, applyArenaState :392-405), because no live function
bodies are saved in the repo. Fixtures (arenaResultFixtures.js) carry
every field; real old matches do not.

field (view)      | populated by old LIVE fns? | evidence
me/opp name       | yes (fallbacks guarantee)  | metrics:209,211 fallbacks
me/opp score,     | yes, from breakdown rows   | metrics:206-207 cardFrom;
 answered/correct/| or myScore/opponentScore   | Rumble:135-141 same fields
 wrong            |                            |
outcome (win/    | yes when youWon/draw/      | Host:30-89; old settle must
 loss/draw/      | winnerId/breakdown result  | carry youWon for old screen
 practice/forfeit)| present - old resultForMe  | (Rumble:1372-1373,1363)
iLeft             | partial (abandoned only,   | Host:66-86; metrics:280-282
                  | needs breakdown result)    |
course            | NO - no course column/     | inventory: competitive_matches
                  | field on LIVE              | has no course col; Host:125-137
pool              | NO (false)                 | Host:139-146 needs v121 fields
botName (practice)| yes for bot matches        | Host:254; metrics:210,278
settlement.scDelta| yes if settle carries      | Host:187; old code reads
                  | myDelta (old screen did)   | myDelta (Rumble:1378)
settlement.refund | usually no; derivable only | Host:188-195
 ed                | from v121 ledger entries   |
rewards/rank/     | NO - never, even on v121   | metrics return has none of
 streak/stats/h2h | (builder omits the keys)   | these keys (:262-301)
slipped           | NO - needs courseBreakdown | Host:204-213; v121 only
missed            | yes if arena_state review  | Host:215-226; metrics:260;
                  | rows carry question+        | old reviewList Rumble:1351
                  | correctAnswer              |
missedCount       | yes (from review rows)     | Host:263
rematchNote       | partial (no course part)   | Host:229-232
rematch/new-opp/  | BROKEN with old data:      | Host:268,279-281,303-305,
 practise-again/  | validServerCourse is null  | 327-329,342-345 all gate on
 play-ranked       | whenever the server sends  | validServerCourse; course is
                  | no course, so every click  | absent on LIVE matches
                  | sets INVALID_COURSE error  |
onReview          | yes if review rows exist   | Host:313
onShare           | yes if both scores numeric | Host:269-273
onBack            | yes                        | Rumble:2091
onRetryConfirm    | yes in unconfirmed branch; | Host:179 (unconfirmed) vs
                  | MISSING in final branch    | final handlers :275-350
                  |                            | have no onRetryConfirm key

D3.3 v120/v121-only needs and the missing-field behaviour
  course/courseSubject/questionCount (v121): course section hidden,
    header chip hidden, pool wording hidden - renders fine; BUT all
    four post-match actions dead-end on INVALID_COURSE (above).
  coursesPlayed/courseBreakdown (v121): slipped panel hidden - fine.
  settlement ledger (v121): refunded flag usually false; scDelta still
    shown from myDelta - fine.
  answeredAt/duration/timestamps (v121): timing stats hidden - fine.
  arena_courses/arena_history (v121): NOT called by the result flow
    (arenaCourses has no caller anywhere in src) - no effect.
  Nothing the Host needs exists ONLY after v120 for the core result:
  arena_settle/arena_state old signatures suffice for branch scores,
  outcome, settlement delta and review. The v121-only fields are all
  optional decorations in the screen, EXCEPT course, which the Host
  (not the screen) turns into a hard gate for rematch-family buttons.
  CONFIRMED from code.

D3.4 Route /rumble/result/:matchId
  App.jsx:124 mounts the same <Rumble/> behind RequireAuth.
  Rumble never reads the :matchId param (no useParams anywhere in
  Rumble.jsx). On a cold load the component starts at phase 'hub'
  (Rumble.jsx:198) and shows the hub/landing, NOT the result.
  The only loader is the sessionStorage resume effect
  (Rumble.jsx:1004-1060) keyed on ACTIVE_ARENA_KEY, which finishArena
  removes (:957) - so after a finished match, a reload or a fresh
  deep link cannot reconstruct the result. Missing/invalid id: the
  param is ignored entirely - same hub screen, no error, no 404.
  RequireAuth (RequireAuth.jsx:10-23): loadingAuth -> spinner;
  no session -> <Navigate to="/login" replace state={{from}}> (so the
  deep link survives login as `from`, then still lands on the hub for
  the reason above); with session -> children.
  CONFIRMED from code. This route, as wired, cannot display a result
  on a cold load under either USE_NEW_RESULT value.

D3.5 Hang-forever / blank paths
  1. Loading forever - CONFIRMED mechanism: useArenaSettle.run awaits
     settle() with no timeout/abort (useArenaSettle.js:51). The only
     timers are the BLITZ_NOT_ENDED retry (:64, bounded to ~5s by
     :63) and a >5000ms check in `finally` (:83-85) that runs only
     AFTER the await settles. If arena_settle (or the fallback
     arena_state, :71) never returns (hung network/RPC), settleState
     stays 'confirming' and the Host stays on LoadingBody forever.
     Supabase rpc in arenaRpc (AppContext.jsx:906) has no AbortSignal
     timeout either. LoadingBody itself has no buttons; the shell
     header Back (BACK_STEPS blitz-result -> hub, Rumble.jsx:113)
     is the only exit.
  2. Never reaching the result phase - finishArena returns early when
     !res.ok (:955) with no phase change; the direct (non-settle-hook)
     callers (:468,:520,:760,:1051) then stay on waiting/play screens.
     arenaState inside finishArena is awaited before goPhase (:960,
     :974) - a hung arena_state hangs the transition (but the
     settleArena path already moved to blitz-result, so that path
     shows loading instead).
  3. Final-but-unconfirmed dead end - CONFIRMED: matchView non-null
     but resolveOutcomeAndLeft returns outcome=undefined (completed,
     not draw, youWon not true, no explicit loss signal - Host.jsx:
     53-63). Screen falls through to UnconfirmedBody
     (ArenaResultScreen.jsx:1013-1014), but the Host final handlers
     omit onRetryConfirm, so UnconfirmedBody renders WITHOUT its
     Retry button (ArenaResultScreen.jsx:979-983); only Back shows.
     Visible, not blank, but stuck.
  4. matchView null is handled: Host.jsx:165-183 renders the
     unconfirmed view WITH retry+back (when Rumble passes them, which
     it does, Rumble.jsx:2091-2092). Not blank.
  5. Screen-level blank: none found in ArenaResultScreen - view={} or
     handlers={} still renders UnconfirmedBody (:990-1018) and every
     panel guards has()/isNum(). The old block, by contrast, renders
     null when blitzResult/resultForMe is falsy (Rumble.jsx:2107-2109).
  6. Unhandled throw: a render throw anywhere under the router is
     caught by the root ErrorBoundary (App.jsx:198-203), which shows
     its generic screen (ErrorBoundary.jsx:31) - not a blank page.
     No specific throw site was found in Host/Screen/metrics for
     old-shaped data: all numeric reads go through toNum/cardFrom/
     Number||0 and all optional accesses are chained (see D3.2).
     (CONFIRMED by reading; inferred that no throw occurs in practice.)

D3.6 USE_NEW_RESULT = false fallback
CONFIRMED: line 18 is the only switch. Rumble.jsx:2078 renders
USE_NEW_RESULT ? <ArenaResultHost/> : (blitzResult && (() => {...old
block...})()). Flipping it to false, with no other change, shows the
old block (now starting at Rumble.jsx:2107) for the in-app flow:
finishArena sets blitzResult in every path, and old resultForMe needs
only breakdown/youWon/draw/myDelta (all in the old settle payload).
Two caveats: settleArena skips the early goPhase('settling') when
false (:988), so the phase stays on blitz-play until finishArena
completes - the old behaviour; and the old block renders null (blank)
if blitzResult is somehow falsy (:2109). The /rumble/result/:matchId
route stays broken either way (D3.4). Per instructions this flag was
NOT flipped.

ROOT CAUSES (per symptom, with confidence)
Symptom 1 - picker shows a default error instead of rendering courses:
  The picker list itself is static and cannot fail (D2.2). The default
  text can only be the arenaFailure -> phaseError ->
  ARENA_ERROR_COPY fallback for an unmapped error code (D2.1/D2.3).
  The mechanism is CONFIRMED from code; the exact code the user hit is
  INFERRED pending their exact error text/URL. Most likely surfaces:
  bots screen after a failed practice create, scholars screen after a
  failed invite/enqueue. The "courses do not render" half may also be
  the canAffordStake <5 SC card replacing the picker (intended), or
  the phaseError banner sitting where the user expects the list -
  INFERRED, needs the user's screen/URL to separate.
Symptom 2 - final result page does not display:
  Ranked candidates, all CONFIRMED as code paths (which one fired is
  INFERRED until the user's screen/URL arrives):
  (a) Cold load / reload / deep link: /rumble/result/:matchId is
      ignored and ACTIVE_ARENA_KEY is deleted at settle, so the
      result cannot be reconstructed - shows hub, no error. This is
      the only path that makes the result page itself unreachable.
  (b) Hung settle: no hard timeout in useArenaSettle, so a slow/hung
      arena_settle or fallback arena_state leaves LoadingBody
      forever (user sees "Confirming your score", never a result).
  (c) Unconfirmed-looking result: matchView null (non-terminal or
      non-ok state) or outcome undefined -> UnconfirmedBody instead
      of a final result; the outcome-undefined variant also loses
      its Retry button.
  (d) Post-result actions dead-end: validServerCourse is null for
      every LIVE match (no course field), so Rematch / New opponent /
      Practise again / Play ranked all answer INVALID_COURSE. The
      result itself renders in this path - included because it is
      the one certain old-data breakage in the new Host.
Outputs: this file only. No code was changed for D1-D3.
