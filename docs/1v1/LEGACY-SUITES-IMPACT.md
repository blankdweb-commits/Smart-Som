LEGACY SUITES IMPACT - arena / duel-lobby / blitz-duel / economy after v120+v121
AH3 (2026-12-08). Read-only analysis; NO suite was run and NO suite code
was changed for this doc. Call sites are file:line in the current tree.

SUMMARY
- e2e-arena: BREAKS after v120 (by design). Every match-creating call
  lacks p_course, so core returns INVALID_COURSE and most sections
  cascade-fail. Non-creating arena_* calls are unaffected.
- e2e-duel-lobby: BREAKS at exactly one call (line 223 arena_create_match
  probe, no p_course -> INVALID_COURSE; D1-D4 cascade). Everything else
  is legacy sudden_death and is unaffected by v120/v121.
- e2e-blitz-duel: UNAFFECTED. It drives blitz_duel_* (via the /blitz-duel
  API helpers + table reads); v120/v121 do not redefine any blitz_duel_*
  function (v121 also snapshots blitz defs and asserts identical).
- e2e-economy: UNAFFECTED. It calls only _sc_apply/sc_*/worldbank_*/
  claim_challenge_reward - none redefined by v120/v121.

PER-CALL DETAIL

e2e-arena.mjs (1487 lines):
- arena_create_match (255, 265, 273, 288, 322, 328, 334, 553, 587):
  BREAKS after v120. No p_course -> core INVALID_COURSE before any
  escrow/board work. Sections A1/A1b/A2 expect INSUFFICIENT_SC /
  OPPONENT_INSUFFICIENT_SC atomicity; A3+ expect a created 40-question
  match. All fail (wrong error code or no matchId) until p_course added.
  Error-ordering note: course canonicalisation+lookup runs near the top
  of core, so refusal-expectation sections (poor/broke/self-pair) must
  pass a VALID course to reach the money/code assertions they make.
- arena_enqueue (757, 762, 767): BREAKS after v120 (INVALID_COURSE).
  Queue sections (pairing, roster, leave) cascade.
- arena_invite (1141, 1146, 1151, 1156, 1236, 1264, 1270, 1275, 1284,
  1291, 1296, 1321, 1328): BREAKS after v120 without p_course
  (INVALID_COURSE). Refusal sections (self-invite 1141, bad stake 1146,
  anon 1328) still refuse but may return INVALID_COURSE instead of the
  asserted code depending on check order - recheck each expectation
  when updating. Valid invite/accept flows need p_course at send.
- arena_invite_respond: UNAFFECTED signature (no course param by
  design); works once invites carry a course. Accepting a NULL-course
  invite cannot occur post-v120 (invite send rejects).
- arena_ready (353, 358, 363, 369, 557, 558), arena_start (348, 374,
  375, 559), arena_answer (405-466, 568, 569), arena_state (476, 539),
  arena_settle (493, 500, 501, 571), arena_forfeit (598, 608),
  arena_cancel (666, 667, 677), arena_heartbeat (630, 636, 645),
  arena_flow (1365, 1367): UNAFFECTED signatures and NULL-course legacy
  behaviour preserved by v120/v121. They only fail today because the
  matches they act on can no longer be created without p_course.
- arena_roster (775, 995, 1009, 1021, 1036, 1065, 1244, 1303, 1314),
  arena_challenge_targets (1245), arena_challenge_status (1246):
  UNAFFECTED (no course parameter; lobby eligibility unchanged).
- arena_outcome / arena_presence: no suite calls found by grep.
- Data needs: on the OLD schema the suite needs public.questions rows
  (old _arena_board/_cm_serve_questions read only public.questions;
  suite reads correct answers from questions at 389/563/708). On TEST
  today public.questions is EMPTY (schema-only bootstrap), so even the
  OLD-schema baseline cannot pass on TEST without a questions fixture.
  On the NEW schema with p_course added it needs blitz_duel_questions
  rows for the chosen subject (>=40 distinct texts); TEST fixture
  already seeds FON 500 / Medsurg 500 / Anatomy 1000.

e2e-duel-lobby.mjs (272 lines):
- create_competitive_match (104, 169, 176, 194, 203, 208, 213),
  submit_competitive_answer (131, 138), complete_competitive_match
  (145, 154), get_competitive_match (198): UNAFFECTED. Legacy
  sudden_death path is untouched by v120/v121; the arena seal trigger
  (escrow_amount > 0 / format='blitz') is also unchanged.
- arena_create_match (223): BREAKS after v120 (no p_course ->
  INVALID_COURSE; D1 expects ok+escrowed=5, D2-D4 read the match row).
  Note D1's escrow expectation is already stale pre-v120 for a bot
  practice call (shell forces practice/stake 0) - pre-existing, not a
  v120 regression; fix expectation separately when updating.
- arena_cancel (237): UNAFFECTED signature.
- Data needs: public.questions rows (legacy sudden_death board/serve
  and answer-key reads at 130). Same TEST fixture need as e2e-arena.

e2e-blitz-duel.mjs:
- blitz_duel_create/state/answer/skip/flow/settle/rematch (via
  src/utils/blitzDuelApi.js -> api/_blitz-duel.js helpers; direct
  negative probe pub.rpc('blitz_duel_create') at 372): UNAFFECTED.
  v120/v121 never redefine blitz_duel_* (v121 snapshots them before/
  after and asserts md5+proacl identical).
- Direct table reads (blitz_duels 128/137/360/366/388,
  blitz_duel_questions 154/216/369, blitz_duel_rate_limits 395):
  UNAFFECTED (RLS/grants unchanged by v120/v121).
- Data needs: blitz_duel_questions >= bank minimum (32/board). TEST
  fixture (2000) and LIVE (2000) both satisfy this today.

e2e-economy.mjs:
- _sc_apply (39, service seeding), sc_earned_total (62, 69),
  sc_transfer (68, 75, 111, 118, 123, 128, 133, 139, 217),
  sc_claim_daily (80), sc_record_fail_penalty (91),
  claim_challenge_reward (86), worldbank_borrow (153, 167, 172, 205,
  219), worldbank_repay (178, 192, 199, 210): UNAFFECTED. No arena_*
  or blitz_* calls; v120/v121 redefine none of these.
- Data needs: none (no questions tables).

PROPOSED MINIMAL UPDATES (text only, not applied here)
1. e2e-arena: add p_course to the three creating calls
   (arena_create_match, arena_enqueue, arena_invite) in the suite's
   rpc() call sites - one consistent label per section (e.g. 'FON' for
   the main M1/TM/FM/GM/CM flows, matching any subject-count asserts).
   Keep one deliberate no-course create asserting INVALID_COURSE
   (mirrors rules test 1, proves the guard). Recheck refusal-code
   assertions (A1/A1b/A2, invite self/bad-stake/anon) against the
   v120 check order (course lookup precedes stake/self checks in core).
2. e2e-duel-lobby: add p_course:'FON' to line 223 only; fix D1's
   escrow expectation to the practice reality (escrowed 0) as a
   separate pre-existing correction.
3. e2e-blitz-duel, e2e-economy: no changes.
4. TEST-only public.questions fixture (for OLD-schema baseline and
   duel-lobby legacy path): shape-valid rows only -
   exam_framework='NMCN', is_active=true, options jsonb array >= 2,
   correct_answer non-null and equal to one option text,
   question_text non-empty, difficulty in easy/moderate/hard/expert,
   course_id set (NOT NULL), created_at set. LIVE shape-valid counts
   (AE7, counts only): easy 2096 / moderate 2146 / hard 2387 /
   expert 1933. Minimum viable TEST fixture: 40 rows at 8/12/12/8
   (old board fill), distinct texts; recommended >= 50 per difficulty
   (200 rows) so random boards never starve a bucket. Seed via the
   runner/sql-test as fixture data (never on LIVE), ids prefixed
   e.g. 'tfixq-' so rollback/cleanup is a DELETE by prefix on TEST.

ORDER (proposed)
1. Seed the TEST public.questions fixture (above).
2. Legacy baseline on the OLD schema: run all four suites on TEST
   (runner default set: arena, duel-lobby, blitz-duel, economy +
   rules) and record the baseline (known pre-existing failures such
   as arena H2 and duel-lobby D1 expectation noted, not fixed).
3. Apply the minimal suite updates (p_course + D1 expectation).
4. Apply v118-v121 on TEST (full-file, bodies ON).
5. Re-run the four suites + arena-rules (14) on the NEW schema.
6. Roll back (v121, v120, v118; v119 rows + fixture handling per
   rehearsal report) and restore TEST parity.
