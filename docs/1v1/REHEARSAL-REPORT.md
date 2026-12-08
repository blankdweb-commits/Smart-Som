AF1 REHEARSAL REPORT - v118 to v121 on TEST (2026-12-08)
TEST ref masked: nsku...cs. LIVE untouched (reads only where noted; none needed in AF1).
Verdict: FAIL - SQL defect in the v120 draft stopped the rehearsal at AF1.2.
Per AF rules the draft was NOT edited; TEST was rolled back to the OLD state.

================================================================
AF1.0 PREFLIGHT
Action: GET /v1/projects/<TEST ref>; counts; static gates; file list; PRE snapshot.
Expected: ACTIVE_HEALTHY; waiting/ready/active 0; gates pass; snapshot saved.
Actual:
- status ACTIVE_HEALTHY, region eu-central-1, http 200.
- counts: waiting 0, ready 0, active 0, queue_rows 0, pending_invites 0,
  leftover_test_users 0.
- check-migrations ALL PASS; gen-rollbacks --check clean;
  test-course-subjects ALL PASS.
- Files (path, size, sha256 prefix16):
  scripts/migration-v118-v-competitive-base-security-invoker.sql 818 d5df1ebabd18e10b
  scripts/migration-v119-1v1-seed-blitz-bank.sql 434100 fe33a7b1478290b1
  scripts/migration-v120-arena-1v1-bank-functions.sql 52332 70842bc7124b6d79
  scripts/migration-v121-arena-results-and-pool.sql 56926 4a2d1acd2338851f
  scripts/rollback-v118-v-competitive-base-security-invoker.sql 1136 dfcfc62ee368573a
  scripts/rollback-v119-1v1-seed-blitz-bank.sql 344 faf3118a30b15f62
  scripts/rollback-v120-arena-1v1-bank-functions.sql 44412 e77f9a7de58da791
  scripts/rollback-v121-arena-results-and-pool.sql 32144 b1197b8df365ba5d
- PRE snapshot: C:\polynurse-backup\20261208-af\rehearsal-pre.json
  (public functions 318, views 3, table columns 1304 rows),
  sha256 b64bb91629ca1f8fb9728b9106fc07589b036bb935049a2f712f4082631dcbc6.
VERDICT: VERIFIED

================================================================
AF1.1 ABORT REHEARSAL
Action: create one practice match on OLD functions (test user, house bot),
start it, apply v120 whole file, expect in-progress abort and no trace;
clear via arena_forfeit (app path).
Expected: v120 aborts "v120 aborted: 1 match(es) in progress..."; six
functions md5 unchanged vs PRE; no v120 helper functions; 0 in progress after.
Actual:
- Old-function practice create with p_course: PGRST202 (expected on old schema).
- Without p_course: ok, status ready; arena_start ok; catalog: active=1.
  Needed 4 minimal public.questions rows seeded on TEST only (TEST has no
  questions data; old board guard <4 -> null). Seeded ids af11-q1..q4 via
  sql-test --file, deleted again after the rehearsal (exit 0). Corrective
  statements listed here per AF1.2 accounting: those 4 INSERTs + 1 DELETE.
- v120 whole-file apply: FAILED as designed (3.9s):
  ERROR P0001: v120 aborted: 1 match(es) in progress (waiting/ready/active);
  apply in a quiet window [inline_code_block line 11 at RAISE].
- Six functions (arena_invite, arena_invite_respond, arena_invites_list,
  arena_enqueue, arena_create_match, arena_answer): md5 AND args identical
  to PRE for all six. v120 helpers (_arena_course_subject/_arena_course_label/
  _arena_board_size) absent (0).
- arena_forfeit as the user: ok true. In-progress after clear: 0.
- Note: sql-test process exit code 3221226505 (libuv UV_HANDLE_CLOSING assert)
  on this error path; the database error text above is the abort evidence.
VERDICT: VERIFIED

================================================================
AF1.2 APPLY v118, v119, v120, v121 (stopped at v120)
Action: one whole file per request via sql-test --file, check_function_bodies
ON, stop at first failure, no retry. Matches total before: 1 (the AF1.1
forfeited match row; data only).
- v118: exit 0, 2.2s. Verify: pg_class reloptions for v_competitive_base =
  {security_invoker=true}. VERIFIED.
- v119: exit 0, 4.7s, output {"v119_prefix_count":1941}. Verify counts:
  Anatomy & Physiology 1000, Foundation of Nursing 500,
  Medical-Surgical Nursing 500, Reproductive Health and Maternity Nursing
  441 (new). competitive_matches total unchanged (1). VERIFIED.
- v120: FAILED (2.9s), nothing partially applied (single transaction):
  ERROR 42601: mismatched parentheses at or near ")"
  LINE 319: else greatest(0, (extract(epoch from (now() - v_m.starts_at))) * 1000)::bigint) end;
  VERDICT: FAILED (SQL draft defect, see DEFECT below).
- v121: NOT RUN (stop rule). Lookup/board/ACL/arena_courses verifies that
  depend on v120/v121: NOT RUN.

DEFECT (SQL draft, scripts/migration-v120-arena-1v1-bank-functions.sql:318-319,
inside the arena_state replacement):
Current draft text:
  v_remaining := case when v_m.starts_at is null then null
    else greatest(0, (extract(epoch from (now() - v_m.starts_at))) * 1000)::bigint) end;
Two faults vs the live function it replaces:
1. Syntax: one extra ")" after ::bigint (mismatched parentheses, 42601).
2. Semantics: the else-branch expression was altered in transcription.
   Live (docs/1v1/_test-bootstrap.sql, arena_state):
     else greatest(0, (extract(epoch from (v_m.ends_at - now())) * 1000)::bigint) end;
   The draft computes elapsed-since-starts_at instead of remaining-to-ends_at.
Proposed fix (text only, draft NOT edited here): restore the live line verbatim:
  v_remaining := case when v_m.starts_at is null then null
    else greatest(0, (extract(epoch from (v_m.ends_at - now())) * 1000)::bigint) end;
Then re-run this rehearsal from AF1.0 before any LIVE window.
Classification: SQL draft defect (R1 transcription), not a TEST environment issue.

================================================================
AF1.3 RULES SUITE + BOARD CHECKS
SKIPPED per AF defect rule (rest of AF1 skipped; AF2 still runs).
Rules suite result: NOT RUN. Board checks: UNVERIFIED (not run).
Pharmacology NO_QUESTIONS / bot-no-coins checks: NOT RUN.

================================================================
AF1.4 ROLLBACK (defect path: roll back what applied, end in OLD state)
Action: v120 aborted in its transaction (nothing to roll back for v120);
rollback-v119 whole file, then rollback-v118 whole file (both exist).
Actual:
- rollback-v119 exit 0, 2.4s. rollback-v118 exit 0, 2.4s.
- Subjects back to PRE: Anatomy 1000 / FON 500 / Medsurg 500 / RH 0.
- v_competitive_base reloptions: null (PRE state).
- In-progress matches 0. v120/v121 helpers present: 0.
- Six functions md5+args identical to PRE (all six true).
- parity-check after rollback: PUBLIC PARITY OK (strict 73 managed diffs,
  same as AE baseline).
PRE vs POST: no schema differences remain (v118 view reverted by its
rollback; v119 RH rows removed by rollback-v119 - note this differs from the
successful-path AF1.4 expectation where v119 rows stay; here the defect rule
said roll back, so TEST is exactly PRE).
Rerun guard (v120+v121 re-apply, third v120 abort): NOT RUN (defect path).
VERDICT: VERIFIED (rollback), rerun-guard UNVERIFIED.

================================================================
AF1.5 DOCS
- LIVE-APPLY-RUNBOOK.md section 4: v118 VERIFIED ON TEST (2026-12-08, 2.2s);
  v119 VERIFIED ON TEST (2026-12-08, 4.7s); v120 FAILED ON TEST (defect
  above); v121 remains UNVERIFIED.
- Final TEST state: OLD functions, fixture seeded (Anatomy 1000, FON 500,
  Medsurg 500), RH 0 reverted, PUBLIC PARITY OK, 0 matches in progress.
  Leftover data (not schema): AF1.1/AF1.2 test users and their ledger rows on
  TEST (2 users created by rehearsal scripts; users were not deleted).
- Checkpoint: AF1 commit staged by explicit filename (this report, runbook,
  MASTER-PROGRESS.md, refreshed _parity-report.md). Snapshots never staged.

DEVIATIONS (AF1):
- D1: AF1.1 needed 4 seeded public.questions rows on TEST (old board cannot
  build with zero rows). Listed as corrective statements above; rows deleted
  after. Without them the abort rehearsal could not create a match at all.
- D2: Defect-path rollback also applied rollback-v119 and rollback-v118
  (successful-path AF1.4 would leave v119 rows and use rollback-v118 only if
  present). Chosen to end exactly at PRE; parity PUBLIC OK confirms.
- D3: sql-test exits 3221226505 (libuv assert) after some Management API
  error responses; verdicts above rely on the returned error JSON, not the
  process exit code alone.
OPEN DECISIONS:
- Owner: apply the proposed one-line v120 fix (separate job; drafts were
  frozen here), then re-run AF1 from AF1.0. v121 has never been applied
  anywhere; rules suite (13 tests) still unproven.
