V120 DESK REVIEW (G2) - read-only review of drafts, nothing applied
Sources: scripts/migration-v120-arena-1v1-bank-functions.sql (573 lines),
scripts/migration-v121-arena-results-and-pool.sql (1439 lines),
docs/1v1/_live-inventory.json (function metadata: args, owner,
security_definer, volatility, proacl - no bodies), saved live bodies in
docs/1v1/_live-*.sql / _fn-*.sql, docs/1v1/BANK-AUDIT.md + _bank-report.json,
scripts/rollback-v120-arena-1v1-bank-functions.sql (966 lines),
scripts/dev/1v1-bank-manifest.json. No LIVE queries were run in G2.

================================================================
1. QUESTION SOURCE
================================================================
answer: Board side OK, serve side PROBLEM.
evidence: _arena_board (v120:78-103) selects ONLY from
  public.blitz_duel_questions WHERE subject = mapped subject
  (v120:90-91), DISTINCT ON normalised question_text (v120:85), no
  reference to public.questions anywhere in the board.
  BUT _cm_serve_questions (v120:116-174) tries public.questions FIRST
  (v120:137-141) and only if exactly 0 rows served falls through to
  blitz_duel_questions (v120:148-166). For a new v120 match the ids are
  blitz ids, which in practice never match public.questions ids, so
  the blitz branch serves - correct outcome, wrong guarantee. The
  "only blitz" invariant rests on id-space disjointness, not on code:
  a textual id collision would silently serve the public row, and a
  partially-matching id set returns NULL (v120:168) -> MATCH_TAMPERED
  instead of serving the blitz remainder.
  Subject strings (v120:48-55) equal the manifest subjects and the
  client map exactly: Pharmacology, Foundation of Nursing,
  Medical-Surgical Nursing, Anatomy & Physiology, Reproductive Health
  and Maternity Nursing (manifest G1; courses.js labels in Q2).
verdict: PROBLEM (major). Fix in words: route serve by match.course
  the way arena_answer already does (v120:471-481) - course IS NULL ->
  public.questions branch, else blitz branch - instead of
  trial-and-error by served count. Note v121 supersedes this with
  _arena_serve_questions(p_ids, p_course) partitioned serving
  (v121:204), so the defect window is v120-only deployments.

================================================================
2. COURSE INPUT
================================================================
answer: Exact-match only; clear specific errors; no silent short board.
evidence: _arena_course_subject is a bare CASE (v120:48-55) - case-
  sensitive, no trim. INVALID_COURSE cases (all return
  {ok:false,'INVALID_COURSE'} from core v120:200, enqueue v120:330,
  invite v120:376): NULL course; empty string; unknown label;
  lowercase/mixed-case variants ('fon', 'FON ' with trailing space,
  ' Pharmacology'); a stored-subject string passed instead of a label
  ('Foundation of Nursing' -> NULL in v120; v121's helper would accept
  it via btrim + subject passthrough, v121:31-41 - v120/v121 disagree
  here, v121 is more permissive).
  Valid course, <40 usable rows: _arena_board returns NULL when the
  distinct-text count is <40 (v120:105) -> core/enqueue/invite return
  NO_QUESTIONS with the course echoed (v120:258,337,388). Enqueue and
  invite check BEFORE queueing/inserting, so no invite is created and
  no queue slot is taken for an unplayable course. Pharmacology today
  (0 rows on LIVE): NO_QUESTIONS - a clear, specific error, never a
  fallback board and never a short board. Two minors: the <40 guard is
  hard-coded 40, not p_count (v120:105 vs LIMIT p_count v120:102);
  enqueue/invite pay a full board selection just to discard it
  (v120:337,388).
verdict: OK (minors listed in the final table).

================================================================
3. OLD SIGNATURES, OVERLOADS, GRANTS
================================================================
answer: Every touched function DROPs the old signature and creates
exactly one new one; p_course (where added) is LAST with DEFAULT NULL.
No overload can remain. Old-argument calls bind to the new function
(defaults fill p_course NULL) - unambiguous in Postgres and in
PostgREST (single candidate), so no PGRST203 / "function is not
unique" from overloads. The one semantic break: an old-argument call
now reaches core and gets INVALID_COURSE (course validation at
v120:200 runs before the replay lookup at v120:237), which is the
documented rollout behaviour (v120:20). Calls WITH p_course work as
designed. Hardening DO block asserts exactly 1 overload and no anon
EXECUTE for every touched name, inside the transaction (v120:548-557)
- a stray competing overload (e.g. from
supabase/migrations/20261107000000_1v1_courses.sql, which v120:7-8
forbids applying alongside) aborts the whole migration clearly.
evidence (per function; live = _live-inventory.json args/proacl,
definer=true and vol=v for all; v120 ALTER OWNER + SET search_path
TO 'public' on each, matching saved live bodies):
  _arena_board(integer) -> DROP (v120:61), CREATE (integer, text
    DEFAULT NULL) v120:62. Live ACL postgres+service_role; v120
    REVOKE PUBLIC,anon + GRANT service_role (v120:110-111). Match.
  _cm_serve_questions(jsonb) -> DROP+CREATE same signature (v120:116
    -117). ACL service_role only both sides (v120:173-174). Match.
  _arena_create_match_core(5 args) -> DROP v120:177, CREATE +p_course
    DEFAULT NULL v120:178-180. ACL service_role only (v120:293-294).
    Match.
  arena_create_match(5) -> DROP v120:297, CREATE +p_course v120:298
    -300. Live authenticated+service_role; v120 same (v120:315-316).
  arena_enqueue(3) -> DROP v120:319, CREATE +p_course v120:320.
    Live authenticated+service_role; v120 same (v120:363-364).
  arena_invite(2) -> DROP v120:367, CREATE +p_course DEFAULT NULL
    v120:368. ACL authenticated+service_role (v120:399-400). Match.
  arena_invite_respond(bigint,boolean) -> DROP v120:403, CREATE same
    signature (p_accept gains DEFAULT true, v120:404). ACL match
    (v120:429-430). Old calls identical.
  arena_invites_list() -> DROP v120:433, CREATE same () v120:434.
    ACL match (v120:449-450).
  arena_answer(5) -> DROP v120:453, CREATE same 5 args (v120:454).
    ACL match (v120:500-501).
  _arena_bot_turn(2) -> DROP v120:504, CREATE same 2 (v120:505).
    ACL service_role only (v120:544-545). Match.
  _arena_course_subject(text) is NEW: IMMUTABLE, SECURITY DEFINER,
  search_path pinned (v120:41-46), REVOKE ALL from PUBLIC, anon,
  authenticated, service_role (v120:58) - owner-only, callable only
  from inside definer functions. Acceptable; flagged UNKNOWN-minor
  only in the sense that no external caller can use it (by design).
  Old-argument call results: create/enqueue/invite with old named or
  positional args -> INVALID_COURSE (NULL course); _arena_board(n)
  -> NULL (subject NULL); respond/answer/bot_turn/serve/invites_list
  old calls -> unchanged behaviour. With p_course: normal course
  paths above.
verdict: OK.

================================================================
4. BOARD SHAPE (difficulty mix) - report only
================================================================
answer: blitz_duel_questions HAS a difficulty column (inventory:
  difficulty text). v120 keeps the old 8/12/12/8 fill VALUES
  (v120:100 (0,8),(1,12),(2,12),(3,8)) and diff_rank CASE identical
  to live (unknown/NULL difficulty -> rank 0).
  But no ready course can supply that mix from its data. Folder
  difficulty counts (Q1 data): Anatomy 1000 all 'hard'; FON 500 all
  'Hard'; Medsurg file has NO difficulty field (500 rows,
  difficulty -> rank 0 from the raw file; the generator's medsurg
  adapter hard-codes 'Hard' for seeded rows - 1v1-adapters.mjs:145 -
  so LIVE blitz Medsurg rows sit in the Hard bucket); RH 500 all
  'hard'. Every course is therefore a single-bucket pool on LIVE.
  Board mechanics still fill 40: rows with rn_by_diff <= want are
  ordered first, the rest follow by random sub_key (v120:100-102) -
  for a single-bucket course that is the first 12 (Hard) by id plus
  28 random, or first 8 by id plus 32 random for Medsurg-from-file.
  Distinct-text counts (board DISTINCT ON): Anatomy 1000, FON 497,
  Medsurg 500, RH 441 seeded - all >= 40, so no NO_QUESTIONS from
  uniqueness alone.
verdict: PROBLEM (minor, report-only per brief): the 8/12/12/8 mix
  is silently defeated by single-difficulty pools; boards are
  effectively all-Hard (all-Easy-bucket if ever seeded straight from
  the medsurg file without the adapter). No failure, just not the
  designed mix.

================================================================
5. FAIRNESS
================================================================
answer: One board per match, stored once, shared by both humans and
  the bot; no repeated question text inside a board; fixed order.
evidence: v_qids computed once in core, stored on
  competitive_matches.question_ids (v120:264-270), replay returns the
  stored ids' questions (v120:245). Selection dedupes by normalised
  text via DISTINCT ON (v120:85) in addition to the generator's
  content_hash dedupe. Order: jsonb_agg ORDER BY ordinality of the
  selected array (v120:106), serve re-orders by array_position
  (v120:136,154), answers address by stored index (v120:470,514).
  Bot answers the same index's qid (v120:514-522).
verdict: OK.

================================================================
6. ANSWER SECRECY
================================================================
answer: Serve sends no correct answer and no explanation, in either
  branch, same output keys as live.
evidence: v120 serve builds exactly index, id, difficulty,
  questionType, question, options (v120:143-144 legacy,
  v120:162-163 blitz; header contract v120:114-115). Compare old
  _cm_serve_questions (rollback file lines 595-641): identical keys.
  Board returns ids only internally (service_role-only ACL).
  arena_answer reads the key server-side (v120:478) and returns only
  isCorrect/points (v120:496), same as live.
verdict: OK.

================================================================
7. COURSE AUTHORITY
================================================================
answer: Client never supplies the course at respond time; enqueue is
  same-course only; a re-enqueue with a different course MOVES the
  player's queue row.
evidence: arena_invite stores challenger's course (v120:390);
  arena_invite_respond has no course parameter and calls
  arena_create_match with p_course => v_inv.course (v120:416) - the
  accepter's own preference is ignored by design ("no reject on
  differing course", v120:402). Enqueue partner search requires
  q.course IS NOT DISTINCT FROM v_course (v120:342) and the advisory
  lock key includes the course (v120:339). Queue-then-change-course:
  the upsert updates course to the new value and resets created_at
  (v120:347-348) - the player leaves the old course queue and joins
  the back of the new one; they can never be paired across courses.
  Residual queue rows with NULL course (pre-v120) can only pair with
  NULL-course enqueues, which post-v120 enqueue forbids - they strand
  until swept/expired by paths outside v120 (see item 8).
verdict: OK.

================================================================
8. EXISTING ROWS (NULL course)
================================================================
answer: In-progress matches are safe; pre-v120 pending invites become
  un-acceptable until they expire; v120 contains NO in-progress guard.
evidence: answer/bot_turn route on v_m.course IS NULL -> legacy
  public.questions grading (v120:471-475, 516-517), serve legacy
  branch handles stored public ids (v120:137-146), so matches created
  before v120 finish normally. arena_invites_list returns i.course
  (NULL for old invites) in incoming/outgoing/ready without filtering
  them out (v120:443-445) - listing works. But accepting a pre-v120
  pending invite calls create with p_course NULL -> INVALID_COURSE,
  and respond returns the error with the invite left PENDING
  (v120:422 - only four error codes decline it) until the invite
  window expires (default 600s, v120:413). Nothing in v120 checks or
  aborts on active matches: there is no guard SELECT on
  competitive_matches/arena_queue/arena_invites anywhere in the
  migration (only the blitz-function snapshot v120:30-33 and the
  post-checks v120:548-569). Columns are additive nullable
  (v120:36-38), functions swap atomically in one transaction, so
  applying mid-match does not corrupt play; the only user-visible
  casualty is that ≤10-minute invite tail.
verdict: PROBLEM (minor).

================================================================
9. PRACTICE VS BOT - report only
================================================================
answer: Practice moves no coins; same clock and scoring; v120 does
  not change the practice escrow path (H2 untouched).
evidence: shell forces practice+stake 0 whenever p_bot is present
  (v120:305); core forces stake 0 for practice and requires a bot
  (v120:209-212), skips the 5-SC solvency floor for practice
  (v120:219), escrows only when stake > 0 (v120:271) with the
  opponent hold only for a human opponent (v120:274); bot matches
  have opponent_id NULL and wager_opponent_held false
  (v120:265-270). Duration/question count come from the same rules
  path (v120:202-204) and scoring from the same answer/bot_turn code
  (v120:482-496, 528-540), with the bot reading its key from blitz
  rows for course matches (v120:519-522). Saved live bodies
  (rollback file lines 120-146 shell/core practice blocks) are
  textually the same practice logic - v120 copies it, it does not
  alter it. The known failing e2e H2 ("a bot match escrows the human
  stake once") is therefore neither introduced nor fixed by v120;
  whether H2's expectation or the code is stale remains undiagnosed
  here (UNKNOWN sub-point, pre-existing since the v64 free-practice
  decision recorded in AGENTS.md).
verdict: OK (H2 relation UNKNOWN, unchanged by v120).

================================================================
10. V121 DEPENDENCIES (result fields)
================================================================
answer: Course columns and create-time course come from v120; every
  result-facing field Host reads from arena_state/arena_settle comes
  from v121. Apply order v119 -> v120 -> v121 holds; v118 is
  independent.
evidence (Host reads: ArenaResultHost.jsx:125-127 course /
  courseSubject / questionCount; :142-145,204-213 coursesPlayed /
  courseBreakdown; pool derived client-side from those):
  course: v120 stores competitive_matches.course and returns it from
    create/replay/invite/enqueue (v120:249,289,349,395), but
    arena_state/arena_settle/arena_outcome are NOT touched by v120 -
    'course' reaches the result screen only via v121 state/settle
    (v121:728,806,890,1112).
  courseSubject: v121 only (v121:728,806,891,1112,1149,1285...).
  questionCount: v120 create/replay responses (v120:249,289) and v121
    state/settle (v121:728,806). Host reads it from state/settle, so
    effectively v121.
  coursesPlayed / courseBreakdown: v121 _arena_match_courses
    (v121:309-401) surfaced in state/settle (v121:892-893,
    1150-1151,1286-1287). v120 supplies neither.
  pool (hasV121Pool): no migration supplies it directly - Host
  derives it from courseSubject/coursesPlayed/courseBreakdown
  presence (ArenaResultHost.jsx:139-146), i.e. v121 fields.
  Order: v121 header states prerequisite v120 (+v119 if RH desired)
  (v121:12); v120 header states v119 THEN v120 (v120:19) - consistent
  chain. v118 (scripts/migration-v118-...) only sets
  security_invoker on v_competitive_base (its lines 1-5) and touches
  no arena object, so its position in the order does not affect this
  chain. Between v120 and v121 the result screen degrades exactly as
  in Bug D (course-sections hidden, course-gated actions hidden)
  while play itself is course-correct.
verdict: OK.

================================================================
11. TRANSACTIONS AND RERUNS
================================================================
answer: One transaction each; rerunnable; fail-clear; one ordering
  hazard on rerun-after-v121.
evidence: v120 BEGIN v120:27 .. COMMIT v120:573; v121 BEGIN v121:15
  .. COMMIT v121:1438. v120 rerun: ADD COLUMN IF NOT EXISTS
  (v120:36-38), DROP FUNCTION IF EXISTS + CREATE (throughout),
  hardening DO blocks raise and roll everything back on mismatch
  (v120:548-569). v121 is CREATE OR REPLACE throughout (no DROP
  FUNCTION statements found). Hazard: rerunning v120 AFTER v121
  would DROP v121's _arena_board(integer,text) (v121:135) and
  recreate the v120 board - a silent downgrade of board behaviour
  (still course-aware, loses v121's exact-count eligibility). The
  migration itself cannot detect "v121 already applied".
verdict: OK (minor hazard noted).

================================================================
12. ROLLBACK - report only (M5 covers the fix)
================================================================
answer: A rollback file exists and restores old bodies/signatures,
  but it does NOT restore grants exactly and does not drop the new
  columns. PROBLEM (major).
evidence: scripts/rollback-v120-...sql BEGIN line 4 .. COMMIT line
  966 (877 lines by wc). It DROPs all 11 new signatures (lines 6-17)
  and recreates the live bodies from saved _live-* snapshots
  (_arena_board line 19, core line 76, create shell line 288,
  enqueue line 327, invite line 423, respond line 517, serve line
  595, invites_list line 643, answer line 746, bot_turn line 860).
  Gaps: (a) no GRANT/REVOKE/OWNER statements anywhere in the file
  (searched: zero hits) - dropped functions take their ACLs with
  them, and recreated functions inherit this project's default
  privileges, which auto-grant EXECUTE to anon/authenticated
  (documented gotcha in AGENTS.md from the v30 lockdown) - so a
  rollback can silently re-widen arena_create_match/arena_answer/
  arena_enqueue/arena_invite from authenticated-only to anon-
  executable (their auth.uid() guards still refuse unauthenticated
  calls, but _arena_board/_cm_serve_questions anon EXECUTE would
  expose question serving by id). (b) course columns on
  competitive_matches/arena_queue/arena_invites are NOT dropped
  (harmless nullable residue; old code ignores them, but "exactly"
  fails, and re-applying v120 later reuses them fine).
  (c) v121 objects are not referenced: rolling back v120 after v121
  leaves v121 functions (arena_courses, _arena_serve_questions,
  state fields) in place against restored v120-era signatures - a
  mixed state the rollback does not detect. Proposed fix shape
  (words + sketch <=15 lines, for M5): after the recreates, replay
  the exact live ACLs per function and assert anon has no EXECUTE,
  e.g.:
    REVOKE ALL ON FUNCTION public.arena_create_match(text,integer,uuid,text,boolean) FROM PUBLIC, anon;
    GRANT EXECUTE ON FUNCTION public.arena_create_match(text,integer,uuid,text,boolean) TO authenticated, service_role;
    -- repeat per function with its live proacl (inventory), then:
    DO $$ BEGIN IF has_function_privilege('anon','public.arena_create_match(text,integer,uuid,text,boolean)','EXECUTE') THEN RAISE EXCEPTION 'rollback: anon EXECUTE remains'; END IF; END $$;
verdict: PROBLEM (major) - report only per brief.

================================================================
FINAL TABLE - problems only
================================================================
# | severity | problem | proposed fix
1 | major | Serve tries public.questions before blitz (v120:137-166); "only blitz" rests on id disjointness | Route by match.course like arena_answer (or rely on v121 partitioned serve and apply v121 immediately after)
2 | minor | Serve returns NULL on partial match instead of serving the blitz remainder (v120:168) | Same routing fix as #1; never trial-and-error by served count
3 | minor | Course match is bare CASE: case/space/subject-string variants all INVALID_COURSE (v120:48-55) | btrim + upper-fold labels in _arena_course_subject (or accept v121's permissive helper semantics) - client sends exact labels today, so low urgency
4 | minor | Board <40 guard hard-coded 40, ignores p_count (v120:105) | Compare against p_count (coalesce null to 40)
5 | minor | 8/12/12/8 mix unsatisfiable: every course pool is single-difficulty (Q1 counts) | Accept all-Hard boards by design, or re-balance seed difficulty data; report-only item
6 | minor | Pre-v120 pending invites un-acceptable after v120 (NULL course -> INVALID_COURSE, invite lingers to expiry) (v120:416,422) | Apply in a quiet window, or map NULL invite course to a default course in respond for the rollout window only
7 | minor | No in-progress guard/abort in v120; NULL-course queue rows strand (never pair post-v120) | Documented apply window + optional one-line queue purge of NULL-course rows in the runbook (not in migration)
8 | minor | Rerunning v120 after v121 silently downgrades _arena_board (v121:135) | Stamp/check a migration marker (e.g. abort if arena_courses() exists) before the drops
9 | major | Rollback recreates functions with no GRANT/REVOKE replay - ACLs fall back to project default privileges (anon EXECUTE risk) | M5: replay exact live ACLs per function + anon-EXECUTE assertion (sketch in item 12)
10 | minor | Rollback leaves course columns and any v121 objects behind (mixed state if v121 applied) | M5: drop columns only behind an explicit data-loss check; refuse rollback when v121 markers exist
No blockers found: with v119 applied first and the client flag on,
v120 makes new-match boards course-correct (subject to #1's serve
routing caveat, which v121 closes).
