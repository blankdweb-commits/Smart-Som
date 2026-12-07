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
