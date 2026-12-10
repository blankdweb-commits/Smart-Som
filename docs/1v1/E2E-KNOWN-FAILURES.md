E2E KNOWN FAILURES - desk diagnosis (S4, report only, no code changed)
Both items diagnosed from code only. Nothing was run in S4. TEST rehearsal
(logs listed per item) is required to decide between hypotheses.

================================================================
1. arena H2 - "a bot match escrows the human stake once" (b1=80)
================================================================
Assertion: scripts/e2e-arena.mjs:686-698. B1 seeded 80 SC, calls
arena_create_match {p_mode:'duel', p_stake:5, p_bot:'apollo'} (no
p_practice flag), then asserts balanceOf(B1) === 75 (one 5-SC escrow).
Observed (known failure): balance stays 80 - no escrow at all.
Expected value in test: 75. Design value today: 80 (no coins move).

Path under test, old LIVE definition (saved live bodies):
  - Shell arena_create_match (rollback-v120 snapshot lines 288-325):
    "if v_bot is not null then v_practice := true; v_stake := 0"
    (lines 305-308) - THE COIN-BURN FIX comment (lines 300-304).
  - Core _arena_create_match_core practice branch (rollback lines
    120-146): practice forces v_stake := 0 (line 129), solvency floor
    skipped for practice (lines 141-146), escrow only if v_stake > 0
    (lines 242-255).
Path in revised v120 draft: identical semantics - shell
  migration-v120:478 (bot forces practice+stake 0), core practice
  v120:382-385, escrow gate v120:446-450.
Corroborating in-suite evidence: L8 (e2e-arena.mjs:910-913) asserts a
practice match "moves ZERO coins and escrows nothing" and passes by
design - H2 and L8 cannot both be right about bot matches.

Ranked hypotheses:
  H-a (most likely, confirmed from code): the H2 expectation is stale.
    It encodes the pre-v64 contract (bot match escrows the human).
    Since v64, tutor practice is free BY DESIGN (shell forces
    practice whenever p_bot is present, regardless of p_stake or
    p_practice sent by the client). The call at e2e-arena.mjs:688-689
    sends no p_practice, but the shell overrides anyway. Balance 80
    is the designed outcome; H2 as written can never pass.
  H-b (unlikely): seeding drift - makeUser('b1', 80) seeds via
    _sc_apply and throws on error (e2e-arena.mjs:109-116), and the
    reported b1=80 start value matches, so the fixture is not the gap.
  H-c (unlikely): a bypass path calls _arena_create_match_core
    directly (service_role only) - the suite goes through the shell
    RPC like a client, so no.
What to log on TEST to decide: create response fields
{practice, stake, escrowed, status}, balance before/after,
competitive_matches row {stake, escrow_amount, wager_creator_held,
opponent_bot} for the returned matchId, and smart_coin_ledger rows
for the user (expect zero duel_stake rows under H-a).
Does revised v120 change this path? No - practice/bot escrow lines
are preserved verbatim from live; only board/serve/course routing
changed around them. H2 will fail identically on v120 for the same
reason: the assertion, not the draft, is stale. (Fix is a test
expectation change - out of S4 scope, listed as a decision below.)

================================================================
2. blitz-duel forceWhistle (e2e-blitz-duel.mjs)
================================================================
Assertion path: forceWhistle (e2e-blitz-duel.mjs:135-139) sets
blitz_duels.ends_at = JS Date.now()-1500ms via the service-role
client, then handleBlitzSettle must return 200 with a settlement
(e2e-blitz-duel.mjs:307-327). Failure signature: settle still
answers MATCH_NOT_ENDED (409) and/or the settlement assertions after
it fail.
Expected value: settle 200, outcome win/draw/loss, delta in {4,2,0}
for stake 2.

Path under test:
  - api/_blitz-duel.js handleBlitzSettle -> RPC blitz_duel_settle ->
    _blitz_ended -> _blitz_settle_core (saved live bodies in
    docs/1v1/_test-bootstrap.sql: _blitz_settle_core :3457,
    _blitz_ended :3315, blitz_duel_settle :7194).
  - The gate is settle_core line 3487: IF now() < m.ends_at THEN
    return MATCH_NOT_ENDED with remaining_ms. Everything else in
    settle (bot score, _sc_apply payout/refund) runs only past it.
  - forceWhistle is a plain UPDATE ... SET ends_at on the row via
    PostgREST with the service role (e2e-blitz-duel.mjs:137); it
    throws only on PostgREST error, not on 0 affected rows.

Ranked hypotheses:
  F-a (most likely): clock skew. ends_at is set from the LOCAL JS
    clock minus only 1500ms. _blitz_settle_core compares against the
    DATABASE server now() (bootstrap :3487). If the DB clock trails
    the test machine clock by more than 1.5s, ends_at is still in
    the DB future and settle returns MATCH_NOT_ENDED with a positive
    remaining_ms. Test-machine vs cloud clock drift of seconds is
    unremarkable.
  F-b (possible): the UPDATE matched 0 rows silently. PostgREST
    update with service_role returns no error for a stale/wrong id;
    forceWhistle would succeed without moving ends_at. Mitigated in
    the suite by matchRow reads, but the update result count is
    never asserted.
  F-c (unlikely): ends_at written in a different representation
    (JS ISO string vs timestamptz column) parses to a future value.
    PostgREST casts ISO8601 to timestamptz correctly; would show in
    the readback log below if so.
What to log on TEST to decide: (1) JS new Date().toISOString() at
forceWhistle time; (2) blitz_duels.ends_at read back AFTER the update
(matchRow select already exists at e2e-blitz-duel.mjs:126-133 - print
it); (3) settle response body including remaining_ms when refused
(settle_core returns it, bootstrap :3490-3492 - a positive value
proves F-a/F-b, its size measures the skew); (4) DB now() via the
suite's existing admin path if available, or a REST rpc returning
now(), to measure machine-vs-DB offset directly. F-a predicts
remaining_ms roughly equals (skew - 1500ms); F-b predicts ends_at
unchanged from creation.
Does revised v120 change this path? No. v120 never recreates any
blitz_duel_* function and its hardening block raises if any
blitz_duel_* definition or ACL changed (migration-v120 snapshot +
diff check at the end of the draft). _blitz_ended/_blitz_settle_core
behaviour is identical before and after v120.

Summary: H2 is a stale test expectation against the deliberate
free-practice design (fix the assertion, not the draft). forceWhistle
is most likely a 1.5-second-margin clock-skew flake in the harness
(widen the margin or set ends_at from DB now() - harness decision,
not a draft change). Neither path is altered by revised v120.


================================================================
AI2 BASELINE (2026-12-08, OLD schema, TEST nsku...cs) - observed run
Command: node scripts/dev/e2e-test-run.mjs --yes (default 5 suites).
Runner wrote docs/1v1/_e2e-baseline.json (counts/names/exit codes only).
Host check (decision 1): arena/duel-lobby/economy/arena-rules = Supabase
only (no localhost/vercel/paystack/fetch-to-non-supabase). blitz-duel
imports api/_blitz-duel.js handlers and calls them in-process via a fake
req/res (no network/localhost listen; only Supabase admin calls). All 5
in scope; none excluded.

Results (runner parse; see note):
- e2e-arena.mjs: exit=1 duration=23650ms runner-counts 21 passed / 0 failed.
  Actual output: "4/21 passed" then FAILED list + "SUITE ERROR - Cannot read
  properties of null (reading 'question_ids')". Real result ~4 passed, 17
  failed + 1 suite error (runner count parser missed "N/M passed" form).
  Failures: A1/A2/B1/B2/C1 gave INVALID_STAKE (not INSUFFICIENT_SC /
  OPPONENT_INSUFFICIENT_SC) because create used p_stake=5 but TEST
  _arena_rules stakes do not include 5 (only 2 observed in old rules path);
  A3-A7/B3-B4/C2-C4 cascade from no match created; suite error when code
  reads question_ids of null match. A1b PASS (INSUFFICIENT_SC). P1 stale id
  PASS. Classification: test/fixture assumption mismatch on OLD schema config
  (stakes/rules) + cascade; NOT a v120/v121 draft defect. No H2 reached
  (suite aborted before H2) so decision 2 not applicable this run.
- e2e-duel-lobby.mjs: exit=1 19 passed / 3 failed (real). Failures:
  D1 "1v1 goes through the arena (escrowed)..." escrowed=0 (expected 5),
  D2 escrow flags not set (status ready, escrow 0, held false),
  D4 arena/legacy rows distinguishable by escrow_amount. D3 PASS.
  Classification: D1/D2 stale expectation vs current free-practice bot
  design (shell forces practice+stake 0 for bot) - same class as arena H2
  (S4 item 1). D4 fails because arena side escrow is 0 (same root cause).
  Decision 4 (report only): old behaviour = bot create returned escrowed
  (pre-v64); new/current behaviour = bot match is free practice (escrow 0,
  stake 0, wager_* false) by design. Options (text only): (a) change D1/D2/D4
  to assert practice/no-escrow (matches design, like L8/H2 fix), or
  (b) keep as-is and mark known-stale until product decides bot matches
  should escrow again. No code change made (decision 4).
- e2e-blitz-duel.mjs: exit=0 70 passed / 0 failed. forceWhistle path passed;
  decision 3 not triggered.
- e2e-economy.mjs: exit=1 12 passed / 4 failed (real). Failures:
  "the daily faucet is OFF and says why" got DAILY_DISABLED (expected
  FAUCETS_DISABLED) - stale error-code expectation; "lender licence gate is
  affordable" gate/fee undefined (bank_rules key missing on TEST
  server_config?) - environment/config drift; "borrowing 200 credits the
  principal..." BANK_UNAVAILABLE - bank not configured/available on TEST
  (server_config bank_rules absent -> bank unavailable path) so cascade to
  SUITE ERROR reading smart_coins of null. Classification: stale expectation
  (DAILY_DISABLED name) + TEST config/environment drift (missing bank_rules
  row) causing bank-unavailable cascade. Not a v120/v121 defect.
- e2e-arena-rules.mjs: exit=1 runner-counts 0 passed / 14 failed. Manual
  one-off re-run (DNS/timeout class check) hit ENOTFOUND for TEST host
  on first createUser then assertions failed - confirms environment/network
  sensitivity; baseline runner saw 14 failures in 79s (no DNS error text in
  captured output). Classification: EXPECTED on OLD schema (suite asserts
  v120 p_course/INVALID_COURSE behaviour; TEST is OLD/no p_course) = stale
  for this schema state, not a product bug. Will pass only after v120.

Decision 2 (arena H2): NOT applied - H2 not reached (arena suite aborted
early on stake/config mismatch). Decision 3 (forceWhistle): NOT applied -
blitz-duel all passed. Decision 4: reported above (no code change).
Leftovers (read-only): test_users=9 (@test.local), leftover_matches=1,
leftover_queue=0. Nothing deleted.

================================================================
AK3 BASELINE (2026-12-09, OLD schema, TEST nsku...cs) - after AK2 config seed
Runner parser fixed (AJ1); server_config seeded repo-derived (AK2, 9 keys).
First runner pass (fixed parser): arena 32p/1f, duel-lobby 19p/3f,
blitz-duel 70p/0f, economy 14p/2f, arena-rules 0p/14f.
- arena: the 1 failure was SUITE ERROR MANAGEMENT_TOKEN_INVALID (suite read
  SUPABASE_ACCESS_TOKEN at e2e-arena.mjs:50). Classification: TEST BUG (stale
  token name). Fixed to SUPABASE_TEST_ACCESS_TOKEN. H2 was not reached in
  that pass; per decision 6 H2 now asserts NO coins move (practice is free:
  balance stays 80, no escrow ledger row). Verified: 142/142.
- duel-lobby: D1 (bot match escrowed=0, expected 5), D2 (escrow flags),
  D4 (arena/legacy distinguishable by escrow_amount). Classification: STALE
  TEST vs free bot practice (same class as H2). Per decision 5 D1 now asserts
  no coins move (balance unchanged, no escrow ledger row); D2 asserts no
  escrow; D4 asserts both rows hold no escrow with the arena row still
  identified by format='blitz'. Verified: 22/22.
- blitz-duel: 70/70, forceWhistle passed (decision 3 not triggered).
- economy: "borrowing 200 credits the principal..." returns BANK_UNAVAILABLE
  because worldbank_borrow requires a profiles.role='super_admin' bank wallet,
  which TEST does not have (DATA, not config). SUITE ERROR reading
  smart_coins of null cascades from the same missing row. Classification:
  BLOCKED (TEST data), no test change, reported as text.
- arena-rules: 0/14 - expected on the OLD schema (suite asserts v120
  p_course behaviour); excluded from pass criteria.
Stale error names (decision 7): no change needed - with the economy config
seeded, the daily-faucet test passes (FAUCETS_DISABLED path) and the lender
licence gate test passes (loan config present).
Leftovers (read-only): 32 test users, 1 match, 0 queue rows. Nothing deleted.

================================================================
AL1 FINAL OLD-SCHEMA BASELINE (2026-12-09, TEST nsku...cs, after AK config seed)
Runner (fixed parser): arena 142/142, duel-lobby 22/22, blitz-duel 70/70,
economy 14 passed + 2 counted failures (the known BLOCKED "borrowing 200..."
bank-wallet item plus its cascading SUITE ERROR), arena-rules 0/14 (expected
on OLD, excluded from pass criteria).
Saved verbatim as docs/1v1/_e2e-baseline-old-schema.json (counts + suite
names + exit codes + timing only; the original _e2e-baseline.json is not
staged).

================================================================
AN1 LEGACY SUITES ON THE NEW SCHEMA (2026-12-10, TEST nsku...cs)
Command: node scripts/dev/e2e-test-run.mjs --new-schema --yes (E2E_COURSE_RPC=1).
Coin totals before and after are IDENTICAL (profiles 2900, ledger 2900,
active escrow 0), so the delta is 0: every suite user it created was deleted
in cleanup and its starting grant left with it. No remainder, no finding.
32 pre-existing @test.local users remain (earlier sessions, untouched);
queue 0, pending invites 0, open matches 0.

Results (real numbers):
- e2e-arena.mjs: first pass 20 passed / 2 failed then SUITE ERROR. Both were
  TEST BUGS on the NEW schema: blitz_duel_questions.options is an object
  {A..D} (not an array) and correct_answer is a letter, while v120
  arena_answer grades the OPTION TEXT (migration-v120:675). Fixed in
  e2e-arena.mjs only (optionValues/correctPickFor helpers, wrongOptionFor
  resolves the correct text, key lookups that need options now select them).
  Verified after the fix: 142/142 (matches the OLD baseline; first pass
  63.6s, post-fix duration not re-measured).
- e2e-duel-lobby.mjs: 22/22 (33.7s).
- e2e-blitz-duel.mjs: 70/70 (73.0s); forceWhistle passed.
- e2e-economy.mjs: 14 passed + 2 BLOCKED (23.8s): "borrowing 200 credits..."
  returns BANK_UNAVAILABLE (no bank wallet profile on TEST) plus the
  cascading SUITE ERROR reading smart_coins of null. Owner decision 1:
  BLOCKED, excluded from pass criteria, no profile created, no test change.
- e2e-arena-rules.mjs: 14/14 (160.4s) - the rules suite passes on the NEW schema.
Regressions vs the OLD baseline: NONE (arena 142/142, duel-lobby 22/22,
blitz-duel 70/70, economy 14 + the BLOCKED item; arena-rules 14/14 on NEW).
TEST left in the NEW state.
