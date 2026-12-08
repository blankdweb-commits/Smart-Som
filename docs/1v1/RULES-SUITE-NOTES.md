RULES SUITE NOTES (S3) - discrepancies between stated goals and the revised v120 draft
Suite draft: scripts/e2e-arena-rules.mjs (12 tests, NOT RUN in S3; --list only).
Rule applied: where the draft disagrees with a stated goal, nothing was
changed in the draft or the suite expectation - it is listed here instead.

D1 - Test 12 (ALREADY_IN_MATCH)
  Draft behaviour: an identical second create (same pair, same stake,
  same course, same bot, within 10 minutes) returns the REPLAY path:
  {ok:true, replay:true, matchId:<same match>} - see v120 replay lookup
  and return (scripts/migration-v120-arena-1v1-bank-functions.sql:410-421).
  Only a second create that does NOT match the replay lookup reaches
  the ALREADY_IN_MATCH check (v120:426).
  Stated goal: "a second create while a match is active returns
  ALREADY_IN_MATCH and the active match is unchanged".
  Suite handling: test 12 uses a DIFFERENT opponent and course for the
  second create, so it asserts the draft's real ALREADY_IN_MATCH path
  and that the active row is byte-identical afterwards. The identical-
  create replay case is arguably better UX (idempotent retry), but it
  does not match the stated wording - decision left to the owner.

D2 - Test 3 (label variants stored verbatim) - RESOLVED in T1
  Resolution (T1): v120 now stores the canonical picker label via
  _arena_course_label(p_course) at core/enqueue/invite (and v121 core
  likewise), so ' fon ' stores course='FON'. Test 3 now asserts the
  stored row course === 'FON'. Original finding kept below for traceability.
  Draft behaviour: " fon " resolves to Foundation of Nursing through
  the trim+case-insensitive lookup (v120 _arena_course_subject,
  lines 70-82), so the board builds correctly - BUT core stores the
  raw client string: v_course := p_course (v120:372) is inserted into
  competitive_matches.course unchanged (v120 insert ~:440). A match
  created with ' fon ' stores course=' fon ', not 'FON'. Serve/state
  re-run the same trimming lookup, so play is unaffected.
  Stated goal: variants "map to Foundation of Nursing" - true for
  board selection, not true for the stored label string.
  Suite handling: test 3 asserts ok + a 40-question board for both
  variants, and deliberately does not assert the stored string.

D3 - Test 11 (clock equality asserted weakly)
  Draft behaviour: practice and human matches read duration from the
  same rules key in core (v120:375-377 area), so durations are equal
  by construction. Test 11 asserts durationSeconds > 0 plus scoring
  consistency (points == 1 iff correct), not a cross-match equality
  assert, to keep the draft suite self-contained per test.
  Stated goal: "the same scoring and clock as a human match" - scoring
  is asserted exactly; clock equality is by shared code path, noted
  here rather than over-asserted. No draft change proposed.

No other disagreements found: tests 1,2,4,5,6,7,8,9,10 match the
revised draft text as cited in each test comment (invalid course,
NO_QUESTIONS naming the course, subject-filtered blitz-only serve,
invite-course authority at respond, same-course enqueue pairing with
row-move on re-enqueue at v120:521, partitioned serve output keys).

AH0 (2026-12-08) - suite now 14 tests, run on TEST:
- Test 14 "settle is idempotent" added: staked human-vs-human match
  settled by forfeit, then arena_settle (both sessions), forfeit again,
  answer after completion, arena_state (sweep path) and direct
  _arena_resolve via the service client must all change nothing
  (balances, duels rows, ledger sums frozen). A second match races
  forfeit vs settle concurrently. Asserts exactly one duels pair per
  match, non-negative balances, ledger sums netting to balances.
- AG1 test-bug fixes landed here: test 8 now leaves the queue (its
  leftover Medsurg row paired with test 9); test 11 now calls
  arena_start before answering (practice inserts status ready and
  arena_answer requires active); test 10 allowlist extended with the
  v121 serve fields subject/topic (probe-verified keyset, no leak).
