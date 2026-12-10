# READINESS SCORECARD - v118 to v121 (course-filtered 1v1 arena)

Date: 2026-12-10. Evidence only from the repo, git, docs/1v1, the local test scripts and
read-only TEST catalog SELECTs. LIVE was not contacted. This is a DOCUMENT: no apply
script, no migration run, no deploy. You decide GO after reading it.

Status vocabulary: PROVEN ON TEST | PROVEN LOCALLY (logic or static only) | UNVERIFIED |
NOT DONE | BLOCKER.

## Commands run for this scorecard (real output, no network)

- node scripts/dev/test-arena-result.mjs -> 103 passed, 0 failed, 103 total
- node scripts/dev/test-arena-result-real.mjs -> 75 passed, 0 failed, 75 total
- node scripts/dev/test-arena-flag.mjs -> 27 passed, 0 failed, 27 total
- node scripts/dev/test-course-picker.mjs -> 50 passed, 0 failed, 50 total
- node scripts/dev/test-course-subjects.mjs -> ALL PASS
- node scripts/dev/test-sql-balance.mjs -> ALL PASS
- node scripts/dev/check-migrations.mjs -> ALL PASS
- node scripts/dev/gen-rollbacks.mjs --check -> check-ok (byte-for-byte)
- node scripts/dev/test-dist-secrets.mjs -> ALL PASS (fresh dist from the AO1 build)
- TEST catalog, read-only through scripts/dev/sql-test.mjs: arena_courses() present (1);
  the six v120 functions (_arena_board, _cm_serve_questions, _arena_create_match_core,
  arena_create_match, arena_enqueue, arena_invite) all carry p_course (6/6).

## Rows

| # | item | evidence | status | what would close it |
|---|---|---|---|---|
| 1 | Wrong-course fix on the server (v118-v121) | Apply order v118/v119/v120/v121 on TEST: 2.1s/5.4s/2.9s/2.7s (AH1, runbook). Rules suite 14/14 (AN1). Boards 20x40 per ready course, distinct texts, uniform subject (AH1/AG1 MASTER lines). Pharmacology NO_QUESTIONS (rules test 6). Rollbacks 3.0s/2.5s/2.0s with POST snapshots 0 diffs; rerun guard fired; settle-once test 14 (AH1). AN1 catalog diff vs PRE = exactly the v118-v121 set. | PROVEN ON TEST | nothing - owner GO |
| 2 | Legacy suites on the NEW schema | AN1: arena 142/142, duel-lobby 22/22, blitz-duel 70/70, economy 14 + 2 BLOCKED, arena-rules 14/14. Regressions 0. The BLOCKED item is the economy bank-wallet "borrowing 200" test (missing bank profile on TEST), unrelated to courses (decision 1). | PROVEN ON TEST | a bank wallet profile on TEST would close the BLOCKED item (not requested) |
| 3 | Client course flow | Picker order/Coming soon: test-course-picker 50/50, test-course-subjects ALL PASS. v120 accepts the picker label: _arena_course_label lookup, rules suite. Flag default off: test-arena-flag 27/27. Bots start with the flag unset (blank-bots fix, AF2): the flag is read at call time in Rumble.jsx, covered by test-arena-flag. Rematch label and Switch-course-declines-first: AG2 MASTER line + ChallengePopup.jsx:105,202. Enqueue pump in-flight guard: AF2 MASTER line. | PROVEN LOCALLY (server lookup PROVEN ON TEST in row 1) | owner browser QA for the flow itself |
| 4 | Result screens | Fixtures 103/103 and old-function data 75/75 (this run). NEW-schema data on a real match viewed on screen: not checked here. | PROVEN LOCALLY for fixtures; UNVERIFIED on a real NEW match | run the QA checklist on TEST and look at a real result screen |
| 5 | Practise vs bot | Same board, same clock, no coins: rules suite 14/14 incl. test 11; AK3 H2 asserts practice moves NO coins (balance stays, no escrow ledger row). Bot 40/60/90 win-rate goal: configured pre-decided win_rate 0.40/0.60/0.90 and shared accuracy 0.93/0.42 (BOT-ANALYSIS.md section 1) - these are DESIGNED targets, not measured outcomes. No v122 exists (no migration-v122 file). | PRACTICE PROVEN ON TEST; WIN-RATE GOAL NOT DONE | measure real win rates over many bot matches, then a v122 tuning decision (not started on purpose) |
| 6 | Arena front door | ArenaLanding for signed-out users (F4, src/components/arena/ArenaLanding.jsx) exists and builds. Challenge handoff (F5) is covered by the arena invite assertions (arena 142/142 includes O7/O13). Guest demo exists only as a design note (ArenaLanding "Play demo again" is the local demo). | PROVEN LOCALLY | owner browser QA |
| 7 | Pharmacology | Manifest marks it pending; the file src/data/flashcards/1v1-questions/pharmacology_tournament_500.json is still 421394 bytes of all-NUL (FILE-INTEGRITY.md). Gating decision (b): the picker shows "Coming soon", is not selectable, and a tap says "Pharmacology questions are being prepared." (Rumble.jsx:1602,1689,1698); the server refuses NO_QUESTIONS naming Pharmacology. | GATING PROVEN ON TEST; BANK RESTORE NOT DONE | restore the file from a real source, re-seed blitz_duel_questions |
| 8 | Security | The env-inlining leak is fixed in f0a6f63 (SEC AD2). The build guard (vite.config secretGuard + scripts/dev/secret-patterns.mjs) is active - test-dist-secrets ALL PASS this run. Production scan 0 hits is recorded in docs/1v1/SECRET-LEAK-FINDINGS.md. LIVE tokens are isolated: sql-live-readonly reads SUPABASE_LIVE_ACCESS_TOKEN only and test-live-guard passes. Stale-chunk error: the AA2 chunkReload fix is committed, but the hotfix 7a9f6b8 is NOT in this repo's history and production was not checked. | PROVEN LOCALLY; stale-chunk deploy UNVERIFIED | deploy the chunkReload fix (owner deploy decision) |
| 9 | Moderation | No display-name filter exists (no profanity/blocklist code in src). A report path exists for posts: Community.jsx:453 and AnonymousRoom.jsx:2537 via /posts/report, plus the Reviews feedback page. | NOT DONE (no name filter) | a display-name policy/filter would be a new build (not requested) |
| 10 | Mobile layout 320-412 px | Static class audits: test-social-mobile ALL PASS (bar 2 equal columns, 44px pills, 12px labels, underline selection; sheet 90vh/90dvh, safe area, 44px close, 48px Challenge; panels 16px inputs, 44px targets, single column <=400). Real browser at 320/360/390/412: not run (no playwright/puppeteer). | PROVEN LOCALLY; real-browser UNVERIFIED | run the QA checklist on a phone |
| 11 | TEST vs LIVE gaps | server_config on TEST is repo-derived (AK2) and never compared with LIVE. Parity's LIVE-side default_acl comparison was not run in the NEW state (decision 2). Economy bank item BLOCKED (row 2). Leftover TEST users: 34 (32 @test.local + 2 QA), reported only. | UNVERIFIED / BLOCKED | apply-day server_config comparison and parity run with the LIVE token (runbook U8/U9) |
| 12 | Code state | 61 commits on this branch say "Not for deploy". The branch is a working branch: buildable (AO1 build exit 0) but with WIP docs/scripts and uncommitted leftovers, so it should NOT be deployed as is. The client course code is already committed; a release cut needs an owner-reviewed cherry-pick. Must stay off production: DevResultPreview and the ?devResult= wiring (DEV-gated; dist grep devResult = 0), and USE_NEW_RESULT=true is intended. | UNVERIFIED (release cut not prepared) | owner-reviewed release cut + staged deployment with VITE_ARENA_COURSE_RPC=1 |
| 13 | Cleanup | docs/1v1/CLEANUP-PLAN.md exists (updated for the AO bar); nothing deleted; lint 0 errors / 40 warnings. | PROVEN LOCALLY | none |
| 14 | Apply-day prerequisites (checklist, not a script) | [ ] matches in progress 0 on LIVE (runbook section 2 pre-flight) [ ] short-lived LIVE token created, used, revoked after [ ] staged deployment with VITE_ARENA_COURSE_RPC=1 ready to promote right after the DB apply [ ] server_config comparison TEST vs LIVE with the LIVE token (U8) [ ] parity re-run with the LIVE token (U9) [ ] measured window length (target <=15 min between v120 and the client promote) [ ] non-reversible items accepted: v119 seed rows and expired NULL-course invites (runbook section 6) | UNVERIFIED (they are on the day) | executing the runbook on apply day |

## PENDING OWNER

- Run docs/1v1/LOCAL-QA-CHECKLIST.md on a phone and on the PC (closes rows 4, 6, 10).
- Your GO decision.
- The apply-day LIVE checks (row 14) and the release cut (row 12).

VERDICT: READY FOR OWNER GO
NEXT: Run the QA checklist on TEST (phone + PC), then give GO.
