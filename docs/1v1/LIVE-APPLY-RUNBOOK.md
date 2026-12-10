LIVE APPLY RUNBOOK (W2) - DRAFT, NOTHING APPLIED TO LIVE
Scope: v118 -> v119 -> v120 -> v121 on LIVE + staged client promotion.
TEST rehearsal VERIFIED 2026-12-08 (AG1, incl. rollbacks and rerun guard;
see REHEARSAL-REPORT.md). Every LIVE step below remains UNVERIFIED until
performed on LIVE; rehearsal marks say so explicitly. SQL below is
SELECT-only text for the operator/management shell. No runnable apply
script exists by design.

================================================================
1. PRECONDITIONS (all must hold before anything else)
================================================================
[ ] Owner has said "go" for the LIVE window explicitly.        UNVERIFIED (owner decision, not technical)
[ ] Every suite in the runner default set is green on TEST:
    arena, duel-lobby, blitz-duel, economy, arena-rules
    (scripts/dev/e2e-test-run.mjs --yes on TEST).              UNVERIFIED (only arena-rules run on TEST, 13/13, 2026-12-08; other four suites not run in AF/AG scope)
[ ] Rehearsal on TEST clean: v118, v119, fixture seed if needed,
    v120, v121 applied in order, then BOTH generated rollbacks
    (rollback-v121 then rollback-v120), each followed by the
    section-4 SELECT verifications passing.                   VERIFIED ON TEST (2026-12-08, AH1 final: applies 2.1s/5.4s/2.9s/2.7s, rollbacks 3.0s/2.5s/2.0s, rerun guard fired, POST snapshots 0 diffs)
[ ] TEST parity printed PARITY OK by the rehearsal comparison
    (function signatures/grants/subject counts match the
    pre-apply snapshot shape used in section 2).               VERIFIED ON TEST (2026-12-08: snapshot compares 0 diffs; parity PUBLIC PARITY OK after grant-replay fix + TEST-only course-column drop, see REHEARSAL-REPORT.md)
[ ] Pharmacology decision recorded: either (a) tournament file
    restored from OneDrive, validated, seeded (v119 regen or a
    v119b), or (b) agreed client gating for Pharmacology while it
    has 0 rows (today: picker shows it, create returns the specific
    NO_QUESTIONS naming Pharmacology - honest, not a default board).
    Until one is chosen, Pharmacology stays a known dead pick. VERIFIED ON TEST (2026-12-08: option (b) implemented AF2 ba5fe6c - picker Coming soon + not selectable; server NO_QUESTIONS naming Pharmacology proven by rules test 6)
[ ] Previous production deployment ID recorded (rollback target in
    section 6) and a staged preview deployment exists (section 3).
    UNVERIFIED until staged for real.
[ ] Quiet window chosen: no matches expected in progress at apply
    time (v120 aborts otherwise - see section 4).

================================================================
2. PRE-FLIGHT ON LIVE (SELECT only, via sql-live-readonly.mjs)
================================================================
Who: agent (reads) + owner (reads the STOP/GO lines). All queries are
SELECTs through scripts/dev/sql-live-readonly.mjs (keyword-guarded).
Script classification (X2 sync): readonly-via-helper = 2 scripts
(gen-test-bootstrap, _policies-live) - no flags needed, helper refuses
all writes. Writers = 4 scripts (run-migration, reset-course-quota2,
_q, _apply-v43) - LIVE ref requires BOTH --force-live AND
CONFIRM_LIVE=1. sql-test.mjs refuses LIVE outright (exit 2).
[ ] 2.1 In-progress matches must be 0:
      select status, count(*) from public.competitive_matches
        where status in ('waiting','ready','active') group by status;
      Expected: no rows. Any row = STOP (v120 would abort anyway).
[ ] 2.2 Pending invites count (expect some; NULL/any course):
      select count(*) from public.arena_invites where status='pending';
      Note: v120 expires NULL-course pending invites at apply time.
[ ] 2.3 Drift check on the six arena functions + board/serve/core:
      for arena_create_match, arena_enqueue, arena_invite,
      arena_invite_respond, arena_state, arena_settle (and _arena_board,
      _cm_serve_questions, _arena_create_match_core, arena_answer,
      _arena_bot_turn, arena_invites_list) compare
      pg_get_functiondef(oid) md5 + proacl + owner against
      docs/1v1/_live-inventory.json (def_md5/proacl fields).
      ANY difference = STOP. Do not apply over drift.
[ ] 2.4 Subject counts (expected today): Anatomy & Physiology 1000,
      Foundation of Nursing 500, Medical-Surgical Nursing 500,
      Reproductive Health 0, Pharmacology 0:
      select subject, count(*) from public.blitz_duel_questions
        group by subject order by subject;
[ ] 2.5 Record baselines: count(*) competitive_matches,
      count(*) arena_queue, count(*) arena_invites (row counts
      unchanged check in section 4 uses these numbers).
[ ] 2.6 Save rollback reference: dump pg_get_functiondef + proacl +
      owner for every function in 2.3 to a LOCAL file outside git
      (e.g. C:\polynurse-backup\preapply-<date>\live-defs.sql).
      Check it against the generated rollback: extract each function
      block from scripts/rollback-v120-...sql and from the saved file,
      sha256 per block must be equal (same method as
      scripts/dev/gen-rollbacks.mjs --check, which already proves
      block equality against the SAVED live snapshots in docs/1v1).
      Mismatch = STOP (snapshots stale; regenerate snapshots first).
[ ] 2.7 Reminder out loud: there are NO Supabase backups on this
      plan tier beyond what section 2.6 saves locally. The saved
      definitions file + generated rollbacks ARE the backup.

================================================================
3. STAGED CLIENT (before the window opens)
================================================================
Who: agent builds, owner confirms staged URL (no promotion yet).
[ ] Build with VITE_ARENA_COURSE_RPC=1 and stage in Vercel WITHOUT
    promoting (preview deployment). Verify the staged build loads.
[ ] Record: current production deployment id (rollback target) and
    staged deployment id/url.
Why staging matters: the CURRENT client fails every match start
after v120 applies (old argument sets hit the new core validation ->
INVALID_COURSE), and the NEW flag-on client fails against the OLD
functions (p_course arg unknown -> PostgREST PGRST202, mapped for
invite with a no-course retry, unmapped-retry for create/enqueue ->
specific banner + (PGRST202) code). There is no compatible
intermediate state, so the DB->promote window must be opened only
when promotion is one click away.
Target window: DB applied (start of v120) -> new client promoted
<= 15 minutes. Done BEFORE the window opens: sections 1-2, staged
build verified, previous deployment id recorded, smoke accounts
ready (section 5), rollback files at hand (section 6).

================================================================
4. APPLY ORDER (one transaction each; verify after each)
================================================================
Who: owner runs the apply commands (agent reads verifications).
Stop rule: ANY failed check below = STOP, do not proceed to the next
migration; go to section 6 rollback decision with the owner.
[ ] v118 (view security_invoker only).                       VERIFIED ON TEST (2026-12-08, apply 2.1s)
    Verify: select relname, reloptions from pg_class where
    relname='v_competitive_base'; expect security_invoker=true.
[ ] v119 (seeds Reproductive Health 441; no-op elsewhere).    VERIFIED ON TEST (2026-12-08, apply 5.4s; RH=441, matches unchanged)
    Verify: subject counts - RH 441, others unchanged from 2.4;
    total competitive_matches count unchanged from 2.5.
[ ] v120 (course columns, partitioned serve, canonical labels).VERIFIED ON TEST (2026-12-08, apply 2.9s after AG0 fixes; AF1 failure at arena_state v_remaining superseded - see REHEARSAL-REPORT.md)
    Guards inside fire first: aborts if matches in progress exist,
    if arena_courses() exists, expires NULL-course pending invites.
    Verify (SELECT only): exactly 1 overload per touched function
    (pg_proc count by proname); grants per inventory
    (has_function_privilege anon=false for touched fns);
    select public._arena_course_subject(' fon ') =
    'Foundation of Nursing'; row counts unchanged (2.5 numbers);
    queue/invite course columns exist and are NULL/default as seeded.
[ ] v121 (results fields, arena_courses/history, partitioned serve).
    VERIFIED ON TEST (2026-12-08, apply 2.7s)
    Verify: arena_state on a completed match returns course /
    courseSubject / questionCount / coursesPlayed; subject counts
    unchanged; _arena_board courses still resolve via
    _arena_course_subject('FON').
[ ] Full verify pass: signatures+grants for all touched functions vs
    inventory/v120-state expectations; no p_course ambiguity
    (pg_proc count = 1 per name, as in v120 hardening block). VERIFIED ON TEST (2026-12-08: overload counts 1 per name after each apply; snapshot compares 0 diffs after rollbacks)
Any failure: STOP. Section 6 decides rollback vs fix-forward.

================================================================
5. PROMOTE + SMOKE (writes to LIVE - owner accounts only)
================================================================
Who: owner promotes; owner runs smoke with their own accounts.
THIS SECTION WRITES TO LIVE: matches, answers and (for the invite
smoke) 2 SC stakes move between the owner's two accounts.
[ ] Promote staged deployment (section 3). Window closes here.
[ ] Practice vs each bot (House/Zainab/Apollo) in each READY course
    (Anatomy, FON, Medsurg, + RH once v119 landed): free (0 coins
    moved), questions visibly from the picked course, same 90s
    clock/scoring, result screen renders with settlement.
[ ] Pharmacology: observe the agreed behaviour (section 1 decision):
    either a seeded board, or the specific NO_QUESTIONS message
    naming Pharmacology with no match created.
[ ] Challenge invite second account -> accept: popup shows
    "Play {course}", Decline, Switch course; accepted match course
    equals invite course; both players see the same 40 questions.
[ ] Any smoke failure = section 6 trigger, immediately.

================================================================
6. ROLLBACK
================================================================
Triggers: any smoke test fails, or error banners spike (section 7).
Who: owner promotes previous deployment; agent/owner run rollbacks.
Order (keeps broken window shortest):
  1. Promote the PREVIOUS deployment first (flag-unset client works
     against either DB state for browsing; match starts failing
     INVALID_COURSE is the symptom - promoting old client narrows
     wrong-client damage immediately).
     UNVERIFIED (promotion mechanics rehearsed on TEST only)
  2. Run scripts/rollback-v121-...sql (one transaction; restores
     v120-state functions byte-identical, drops v121-only objects).
  3. Run scripts/rollback-v120-...sql (restores live bodies with
     replayed owner/grants from inventory; drops v120 objects).
  4. Verify with section-4 SELECTs (signatures/grants/counts).
     (Rehearsed on TEST 2026-12-08: rollback-v121 3.0s with mid-state
     _cm_serve_questions restored and _arena_serve_questions/arena_courses
     dropped; rollback-v120 2.5s; rollback-v118 2.0s; POST snapshots
     0 function/view diffs vs pre-apply (only the by-design retained
     course columns differ). rollback-v119 removes the 441 RH rows
     (2.0s on TEST, RH 441 -> 0 measured) - the v119-rows-stay and
     course-columns-stay notes below are correct as written.)
Not reversible / costs:
  - NULL-course pending invites expired by v120 stay expired
    (users re-invite; no coins were held on invites).
  - v119 seed rows stay in blitz_duel_questions (harmless; remove
    only via the separate rollback-v119 file if ever needed).
  - course columns stay (nullable, ignored by old code).
  - Matches created during the window keep course values; old
    functions ignore them and serve via NULL-course legacy paths
    only where their ids resolve - expect in-flight matches at
    rollback to finish or expire, not to migrate back.
Prerequisite stated plainly: rollback needs the previous deployment
staged/ready (section 3) - without it step 1 cannot happen.

================================================================
7. AFTER THE APPLY (first hours)
================================================================
Watch (SELECT-only, phone-runnable via sql-live-readonly):
  - Matches started per course per hour:
    select course, count(*) from public.competitive_matches
      where created_at > now() - interval '1 hour' group by course;
    Expect: only ready courses producing matches; Pharmacology 0
    (or seeded counts after its decision).
  - Bot win rates vs 40/60/90 targets:
    select opponent_bot, avg((bot_will_win)::int),
           count(*) from public.competitive_matches
      where opponent_bot is not null and created_at > now() - interval '1 day'
      group by opponent_bot;
    (pre-decided rate; actual outcomes via winner_id vs creator_id
    once enough finished matches exist - recalibrate per BOT-ANALYSIS.)
  - Error pressure (client-side banners are not in the DB): watch
    support reports for NO_QUESTIONS / INVALID_COURSE / (PGRST202)
    strings; a spike right after promote = rollback trigger.
  - Queue health: select count(*) from public.arena_queue;
    stranded NULL-course rows should trend to 0.

================================================================
8. TIMELINE + APPLY-DAY CHECKLIST
================================================================
Estimates (minutes, quiet window, everything pre-staged):
  Preconditions + pre-flight reads (sec 1-2) .......... 25
  Save defs + compare vs generated rollback (2.6) ..... 10
  Build + stage client, verify staged loads (sec 3) ... 20  (before window)
  v118 apply + verify .................................  5  (TEST measured 2.1s apply)
  v119 apply + verify ................................. 10  (TEST measured 5.4s apply)
  v120 apply + quick verify ........................... 11  <- window opens (TEST measured 2.9s apply)
  v121 apply + quick verify ........................... 11  (TEST measured 2.7s apply)
  Promote staged client ...............................  2   <- window closes (<=15)
  Smoke tests (sec 5) ................................. 15
  Full verification pass (sec 4 tail) ................. 10
Total apply-day wall clock approx 2 hours including checks.

One-page checklist (tick in order):
  [ ] Owner "go" + Pharmacology decision recorded (sec 1)
  [ ] Default-set e2e green on TEST; TEST rehearsal clean incl. rollbacks
  [ ] Apply day: compare server_config TEST vs LIVE with the LIVE token (U8)
  [ ] Apply day: re-run parity-check with the LIVE token (U9)
  [ ] Pre-flight: 0 in progress; invites counted; drift check clean
  [ ] Baselines saved (counts + live defs/grants file, hashes compared)
  [ ] Staged client built (flag=1), loads, NOT promoted; prev deployment id noted
  [ ] v118 apply + verify
  [ ] v119 apply + verify (RH=441, others unchanged, match rows unchanged)
  [ ] v120 apply (guards pass) + quick verify (1 overload each, grants, lookup)
  [ ] v121 apply + quick verify (state fields present, counts unchanged)
  [ ] PROMOTE staged client (window closes; start the clock at v120)
  [ ] Smoke: practice x bots x ready courses; Pharmacology agreed behaviour;
      invite accept course check (writes to LIVE - owner accounts)
  [ ] Full verify pass; watch section 7 for first hours
  [ ] Any failure above: rollback section 6 (promote prev, rollback-v121, rollback-v120)

================================================================
UNVERIFIED STEPS - everything that needs the TEST rehearsal first
================================================================
U1. Section 1: default-set e2e green on TEST (TEST access pending).
    VERIFIED ON TEST (2026-12-10, AN1 on the NEW schema: arena 142/142,
    duel-lobby 22/22, blitz-duel 70/70, economy 14 + the BLOCKED bank-wallet
    item, arena-rules 14/14; no regressions).
U2. Section 1/4: v118->v119->v120->v121 apply cleanly in order on an
    empty-ish TEST database, including v120's in-progress abort and
    v121 marker rerun guard firing correctly.
    VERIFIED ON TEST (2026-12-08, AG1: abort carried from AF1.1 by guard
    hash ed51e690... unchanged; rerun guard fired on third v120 apply).
U3. Section 4: every per-migration verification SELECT returns the
    expected shape on TEST (signatures, grants, lookup, counts).
    VERIFIED ON TEST (2026-12-08, AG1 cycle 2).
U4. Section 6: both generated rollbacks restore the prior state on
    TEST (functions byte-identical per gen-rollbacks --check already
    proves text equality; behaviour parity needs the rehearsal).
    VERIFIED ON TEST (2026-12-08, AG1: POST/POST2 snapshot compares 0 diffs;
    rollback-v119 RH 441 -> 0 measured).
U5. Section 3/5: staged flag-on client against old functions and
    current client against new DB fail exactly as described
    (NO_QUESTIONS/INVALID_COURSE/PGRST202 mapping on screen).
U6. Section 5 smoke behaviours: practice coins/clock/scoring, invite
    popup strings ("Play {course}"), result screen on course boards.
U7. Pharmacology path (sec 1 decision): restored-file validation +
    seeding, or client gating behaviour - whichever is chosen.
    VERIFIED ON TEST (2026-12-08: option (b) client gating AF2 + server
    NO_QUESTIONS proven by rules test 6; option (a) not chosen).
U8. Apply day (sec 8): compare server_config on TEST vs LIVE with the
    apply-day LIVE token. The TEST config is repo-derived (AK2) and has
    never been compared with LIVE, so key/value drift is UNVERIFIED.
U9. Apply day (sec 8): re-run parity-check with the LIVE token. Parity
    was not run against LIVE while TEST is in the NEW state (owner
    decision AN 2), so the managed-schema drift list is UNVERIFIED.
What verifies them: one TEST rehearsal pass in section-4 order plus
section-6 rollbacks, with the section-2 snapshot/compare method,
followed by the gated runner default set (scripts/dev/e2e-test-run.mjs).
Static checks (check-migrations, gen-rollbacks --check) already pass
locally and are necessary but NOT sufficient evidence for any step above.

================================================================
APPENDIX - provenance and laptop tooling facts
================================================================
This file supersedes the 2026-11-23 runbook for the older v117/v118
approach (previous text preserved in git history at HEAD~1 and in the
W-phase backup). Facts carried forward from that runbook, still true:
pg_dump/psql are NOT installed on this laptop and the Supabase CLI is
not verified here, so section 2's saved-definitions file is the only
rollback reference available; there is no automatic point-in-time
restore on this plan. The v117-era FON coverage blocker in that
runbook referred to public.questions subject mapping and is superseded
by the blitz_duel_questions counts in section 2.4.
