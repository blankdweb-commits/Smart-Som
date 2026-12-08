AG1 REHEARSAL REPORT - v118 to v121 on TEST (2026-12-08, AG re-run)
TEST ref masked: nsku...cs. LIVE untouched (no LIVE access in AG1).
Verdict: PASS (cycle 2). Cycle 1 found and fixed one v121 SQL defect and
two rollback-generator defects; cycle 2 applied clean, rules 13/13,
rollbacks restore PRE exactly (0 snapshot diffs), rerun guard fires.
AF history: AF1 (b44d2f1) FAILED at v120 line 319 (42601); AF1.1 abort
VERIFIED there and carried over here (see guard hash below). AG0 fixes:
6d740af (v120 parens), 3bbac3c (balance control), 91d9fed (AG0.3),
59cca1f (AG0.4).

================================================================
AF1.1 CARRY-OVER (decision 4)
Guard block in v120 (DO block raising the in-progress abort):
sha256 before fix = ed51e690a937ab3029c353e3af33162719ebc3e60ad15328912f8415697a4cc7
sha256 after fix  = ed51e690a937ab3029c353e3af33162719ebc3e60ad15328912f8415697a4cc7
Identical: AF1.1 carried as VERIFIED (b44d2f1), not rerun.

================================================================
CYCLE 1 (first AG1 pass)
AF1.0: ACTIVE_HEALTHY eu-central-1. Counts waiting/ready/active 0/0/0,
queue 0, pending invites 0, leftover test users 5 (AF scratch users).
Gates pass (check-migrations incl. new balance, gen-rollbacks --check,
test-course-subjects, test-sql-balance).
PRE snapshot C:\polynurse-backup\20261208-ag\rehearsal-pre.json (cycle-1
copy saved as rehearsal-pre-cycle1.json), sha256 prefix bcdee9a8,
318 functions / 3 views / 1304 table columns.
AF1.2 applies (whole file each, bodies ON):
- v118 PASS 2.1s (security_invoker=true verified).
- v119 PASS 5.3s (RH 441; Anatomy 1000/FON 500/Medsurg 500 unchanged;
  competitive_matches total unchanged).
- v120 PASS 3.3s (p_course sigs on create/enqueue/invite/core/board/
  serve; respond/list unchanged; overloads 1 per name; lookup variants
  correct incl. unknown/NULL -> null; anon EXECUTE false).
- v121 PASS 3.0s (sigs stable; arena_courses() 200 with FON 497 distinct
  texts / Medsurg 500 / Anatomy 1000 / RH 441; Pharmacology absent).
AF1.3 rules suite run 1: 8 passed, 5 failed (tests 3,9,10,11,12).
Run 2 (re-run 1): 0/13 - DNS ENOTFOUND for the TEST REST host and
connect timeouts (TEST environment issue, proved by error text).
Run 3 (re-run 2, after test-bug fixes below): 12/13 (test 10 only).
Classifications:
- Test 3 label variants FAIL(fetch): TEST environment (transient fetch;
  same calls pass in tests 4/13 and run 3).
- Test 9 re-enqueue FAIL(assertion): TEST BUG - test 8 leaves user b
  queued on Medsurg; test 9's Medsurg re-enqueue pairs with b instead
  of moving its own row. Fixed: test 8 now leaves the queue. Passes run 3.
- Test 10 secrecy FAIL(fetch timeout run 1): TEST environment in run 1;
  FAIL(assertion) run 3: TEST BUG - stale key allowlist predates v121
  serve fields. Probe of a live match showed question keys exactly
  difficulty,id,index,options,question,questionType,subject,topic
  (no correct/answer/explanation/hint keys). Allowlist fixed to that
  exact set; proven PASS in cycle 2 run. No answer leak.
- Test 11 practice FAIL(assertion): TEST BUG - missing arena_start;
  practice inserts status ready and arena_answer requires active
  (MATCH_NOT_ACTIVE). Fixed by starting the match. Passes run 3.
- Test 12 ALREADY_IN_MATCH FAIL(assertion): TEST environment (transient
  fetch failures in the same window broke invite/accept; guard exists
  at core line 450 and passes run 3/cycle 2 when network is up).
Cycle-1 defects found (SQL/tooling, fixed in AG0.3/AG0.4, see below):
- v121 _arena_resolve duels INSERT ON CONFLICT (client_request_id)
  invalid vs partial composite index -> runtime 42P10 on staked settle
  (found by forfeit probe: http 400 code 42P10). FIXED to live insert.
- rollback-v120 left 5 new p_course overloads (never dropped new sigs).
- rollback-v121 did not restore renamed _cm_serve_questions.
- extractBlock same-line $$; terminator bug (swallowed _arena_board).
- invGrants revoke list left default-ACL authenticated EXECUTE.
After cycle-1 rollback: subjects back to fixture-only (RH 0 via
rollback-v119), overloads still present (counted 323 vs PRE 318) -
that finding drove the AG0.3 generator fixes.
Corrective TEST writes in cycle 1 (all listed): suite/probe throwaway
users + matches (suite cleans its own; probes forfeited/deleted),
4-row public.questions seed was AF1.1 only (carried, not rerun in AG).

================================================================
CYCLE 2 (after AG0.3 91d9fed + AG0.4 59cca1f)
Cleanup: fixed rollback-v120 applied (2.8s) -> 318 public functions,
overload duplicates gone.
AF1.0: ACTIVE_HEALTHY. Counts 0/0/0 in-progress, queue 0, invites 0,
leftover test users 7 (AF/probe scratch). PRE snapshot sha256 prefix
ecb72d78 (318 functions / 3 views / 1307 columns; +3 columns are the
v120 course columns cycle 1 left behind - rollbacks keep them by
design, runbook states this and it is correct).
Files (final hashes):
  v118 d5df1ebabd18e10b (818 B)        v119 fe33a7b1478290b1 (434100 B)
  v120 ec69637a23dab1cb (52328 B)      v121 eb0d5916027a1d26 (56877 B)
  rollback-v118 dfcfc62ee368573a       rollback-v119 faf3118a30b15f62
  rollback-v120 1417b1a84ba90cee       rollback-v121 5b4491f26404fe02
AF1.2 applies: v118 PASS 2.5s; v119 PASS 3.9s (RH 441, matches unchanged);
v120 PASS 3.8s (same verifies as cycle 1, all pass); v121 PASS 3.0s
(arena_courses full capture via claims injection: FON eligible 497,
Medsurg 500, Anatomy 1000, RH 441, Pharmacology absent from list).
AF1.3 board checks (sql-test, _arena_board(40,label) x20 per course):
FON 20 boards 40 ids each, 40 distinct normalised texts (min=max=40,
so a board can NOT contain two identical texts; distinct-on works),
subject uniform (0 nonuniform), 0 ids from public.questions.
Anatomy / Medsurg / Reproductive Health: identical numbers.
Pharmacology confirmations: rules test 6 PASS (NO_QUESTIONS naming
Pharmacology, no match row, no coins moved). Practice bot coins:
rules test 11 PASS (escrowed 0, balance unchanged). Forfeit probe on
an active staked match: ok=true, status abandoned, 2 duels rows,
leaver balance 100->98 (stake lost) - ON CONFLICT fix proven live.
AF1.3 rules suite (cycle 2, run 1): 13 passed, 0 failed.
  1 old-style INVALID_COURSE not PGRST203 PASS
  2 unknown/NULL INVALID_COURSE PASS
  3 label variants map to FON PASS
  4 FON 40 distinct blitz questions PASS
  5 invite one stored board fixed order PASS
  6 Pharmacology NO_QUESTIONS no coins PASS
  7 respond uses invite course PASS
  8 enqueue same course only PASS
  9 re-enqueue moves queue row PASS
  10 arena_state leaks no answer key PASS
  11 practice vs bot no coins PASS
  12 second create ALREADY_IN_MATCH PASS
  13 every picker course own board or NO_QUESTIONS PASS
AF1.4 rollbacks + rerun guard (all whole-file, bodies ON):
- rollback-v121 PASS 3.2s. Mid-state: _arena_serve_questions 0,
  _cm_serve_questions 1 (restored), arena_courses 0.
- rollback-v120 PASS 3.5s. rollback-v118 PASS 2.4s.
- POST snapshot vs PRE: 0 diffs (318 functions identical incl. md5,
  views identical, 1307 columns identical). Subjects then: RH 441
  still present (v119 rows stay through v121/v120 rollbacks, as the
  runbook states - CORRECT).
- Rerun guard: reapply v120 PASS 3.3s, v121 PASS 3.5s, third v120
  ABORTED (P0001: v120 aborted: v121-only object public.arena_courses
  already exists; do not rerun v120 after v121), changed nothing.
- rollback-v121 again 2.6s + rollback-v120 again 2.8s: POST2 0 diffs.
- rollback-v119 PASS 3.6s: RH count 441 -> 0. ANSWER: yes, the v119
  rollback DOES remove the 441 rows (measured twice: AF1 and AG1).
  Runbook section 6 wording ("v119 seed rows stay ... remove only via
  the separate rollback-v119") is correct as a procedure statement
  and was kept; section 4/6 now carry the measured removals.
- Parity: first parity after cycle-2 rollbacks read PUBLIC PARITY
  NOT OK: 7 (3 course columns EXTRA + 4 function proacl diffs from
  the old grant replay). AG0.4 fixed the replay (revoke all four
  grantees); rollback-v120 reapplied (3.8s) and the 3 course columns
  dropped on TEST ONLY (corrective ALTERs, exit 0; LIVE rollback
  keeps the columns per runbook). Parity then: PUBLIC PARITY OK,
  MANAGED DRIFT 73 items in 3 categories, strict 73.
Final TEST state: OLD functions (318, md5 = PRE), fixture seeded
(Anatomy 1000 / FON 500 / Medsurg 500, RH 0 after rollback-v119),
0 matches in progress, PUBLIC PARITY OK. Leftover data (not schema):
scratch @test.local users from AF/AG probes that predate cleanup
(counted 7 at cycle-2 preflight; suite/probe users of cycle 2 were
deleted by their own cleanup paths except deliberate probe users,
which were deleted after forfeit checks).

================================================================
DEVIATIONS (AG1)
- D1: Rules re-run cap read per rehearsal cycle. Total suite runs = 4
  (cycle1 x3 incl. 2 capped re-runs, cycle2 x1 after the SQL-defect
  restart the AG prompt itself prescribes). Cycle 2 run was 13/13.
- D2: Test 10 allowlist fix was made in cycle 1 but only re-proven by
  the cycle-2 run (cap exhausted in cycle 1). Probe evidence (exact
  keyset, no suspicious keys) supported the classification meanwhile.
- D3: Course columns dropped on TEST only (3 ALTERs) to restore
  PUBLIC PARITY OK per the AG1 end-state; a LIVE rollback keeps them
  (runbook section 6 already states this; verified correct).
- D4: PG_SUPA... REST DNS (supabase.co host) failed hard in cycle-1
  run 2 (0/13 ENOTFOUND) and flakily in run 1; Management API path
  (sql-test) stayed up throughout. Classified per-test with evidence.
OPEN DECISIONS:
- Owner: LIVE window go/no-go. Unproven still: default-set suites
  other than arena-rules (arena/duel-lobby/blitz/economy on TEST),
  client promotion + smoke on LIVE (runbook sections 3/5), U1/U5/U6.
- v121 desk-diff UNEXPLAINED items (review participant guard, resolve
  settled-branch restructure) behaved correctly in every exercised
  path (rules 13/13, forfeit settle) but were not separately spec'd;
  owner may want them confirmed as intended v121 design.

================================================================
AH1 RE-RUN (2026-12-08, after AH0.1 hunks restoration) - PASS
Preflight: ACTIVE_HEALTHY; 0 in progress; leftover test users 8.
PRE snapshot sha256 prefix 129d9a8e (318 fns / 3 views / 1304 cols;
course columns absent again after AG TEST drops).
Coin sums before suite (after applies): profilesSum=600 (9 profiles),
ledgerSum=600 (6 rows), active escrow 0.
Applies: v118 PASS 2.1s (security_invoker); v119 PASS 5.4s (RH 441,
matches unchanged); v120 PASS 2.9s (overloads 1, lookup correct,
anon false); v121 PASS 2.7s (arena_courses FON 497 distinct texts /
Medsurg 500 / Anatomy 1000 / RH 441).
Boards: 20 boards x 40 ids per ready course, 40/40 distinct texts,
subject uniform, 0 public.questions ids (all four courses).
Rules suite (14 tests): 14 passed, 0 failed, first run.
  1 old-style INVALID_COURSE PASS       8 enqueue same course PASS
  2 unknown/NULL PASS                   9 re-enqueue moves row PASS
  3 label variants PASS                10 no answer leak PASS
  4 FON 40 distinct PASS               11 practice no coins PASS
  5 invite shared board PASS           12 ALREADY_IN_MATCH PASS
  6 Pharmacology NO_QUESTIONS PASS     13 every course board PASS
  7 respond invite course PASS         14 settle is idempotent PASS
Settle-once (test 14): forfeit-settled match then arena_settle x2,
forfeit again, answer after completion, arena_state (sweep) and
direct _arena_resolve changed nothing (balances/duels/ledger frozen,
exactly 2 duels rows, ledger nets to balances); concurrent
forfeit-vs-settle race landed exactly one duels pair. No negative
balances. Forfeit-after-complete asserted in the same flow.
Coin sums after suite: profilesSum=600, ledgerSum=600, escrow 0 -
identical to before (suite users and their ledger rows cleaned up;
no coins created or destroyed beyond the intended stake burns
inside deleted scratch accounts).
Rollbacks: v121 3.0s (mid-state _cm_serve_questions restored,
_arena_serve_questions/arena_courses dropped), v120 2.5s, v118 2.0s.
POST vs PRE: functions/views 0 diffs; table columns +3 (the by-design
course columns arena_invites/arena_queue/competitive_matches.course
that rollbacks keep - runbook already states this correctly).
Subjects after main rollbacks: RH 441 still present (expected).
Rerun guard: reapply v120 3.8s + v121 2.7s, third v120 ABORTED
(P0001 arena_courses already exists), rollback again 2.9s/2.6s,
POST2 same +3 columns only. rollback-v119 2.0s: RH 441 -> 0
(measured again; runbook statement consistent everywhere).
Parity: PUBLIC PARITY OK (73 managed) after TEST-only course-column
drops (3 ALTERs exit 0; LIVE rollback keeps the columns per runbook).
Final TEST: OLD functions (318), fixture seeded (1000/500/500, RH 0),
0 in progress, PUBLIC PARITY OK.
AH deviations:
- D1: rules re-run cap read per cycle (cycle-2 AH run is overall run
  4; AG cycles used it as 1 run in the new cycle).
- D2: POST diffs include the 3 retained course columns by design;
  TEST-only drops restore parity (same deviation as AG, accepted).
- D3: one transient Mgmt-API fetch failure before v118 in the apply
  script (nothing applied; retry passed).
- The two AG UNEXPLAINED hunks are now RESTORED to live text
  (AH0.1 96f6877); desk-diff: review 7/7 additive explained,
  resolve 11 additive explained, 0 unexplained in both.
