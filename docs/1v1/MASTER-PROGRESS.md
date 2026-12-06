# 1v1 MASTER-PROGRESS

## Status
- M0: DONE - backup 20261129-0024 exists (162/12626893), required files exist; Rumble corrupted top present, missing ArenaMatchResult/confirmingScore/DEMO_QUESTIONS/invite course arg; ChallengePopup had uncommitted UTF-16 copy issue, restored to backup clean UTF-8; AppContext +20/-6.
- M1: IN PROGRESS
- M2-M9: TODO

## M0
- Backup: C:\polynurse-backup\20261129-0024\ (160 files, 12591361 bytes; verify 162/12626893 incl tracked.patch/stat.txt)
- M1 backup: C:\polynurse-backup\20261129-0038-m1\ (9 files)
- Markers: ArenaMatchResult false, confirmingScore false, DEMO_QUESTIONS false, COURSE_KEY true, challenge= true, invite course arg false, corruptTop true
- Diffs: ChallengePopup Bin 7971->16312, AppContext 20+/6-, Leaderboard 11+/24-

## M1
- S0: DONE - removed 6 dangling `settleDoneRef` usages in `src/pages/Rumble.jsx`; `eslint --rule "no-undef: error"` 0 errors (5 warnings), `check-encoding` OK, `vite build` to `C:\polynurse-build\dist` green. Backup: `C:\polynurse-backup\20261205-1318-wire\`.
- S1: DONE - installed `ArenaResultScreen.jsx`, `arenaResultFixtures.js`, `scripts/dev/test-arena-result.mjs`; `test-arena-result.mjs` -> `103 passed, 0 failed, 103 total`; `check-encoding` OK.
- S2: DONE - created `src/components/arena/ArenaResultHost.jsx` adapting `buildAuthoritativeMatchView` + `useArenaSettle` state to `ArenaResultScreen` contract.
- S3: DONE - created `src/components/arena/DevResultPreview.jsx`, wired `ArenaResultHost` behind `USE_NEW_RESULT = true` and `DevResultPreview` behind `import.meta.env.DEV` + `?devResult=` in `src/pages/Rumble.jsx` (`RumbleMain` + `Rumble` wrapper); fixed `retrySettle` timer/attempt reset and `no-empty` in `src/hooks/useArenaSettle.js` and unused `useMemo` in `src/components/arena/ArenaLanding.jsx`.
- S4: DONE (re-verified 2026-12-06, M1 FINISH-2) - `npm run lint` 0 errors, 41 warnings; `npx vite build --outDir C:\polynurse-build\dist --emptyOutDir --logLevel warn` green; dist grep all 0 (`Player One`, `Player Two`, `ada_rn`, `tobi_rn`, `kemi_n`, `Silver II`, `winMinimal`, `devResult`); `npx eslint <result/Rumble/settle files> --rule "no-undef: error"` 0 errors (4 pre-existing hook-deps warnings); `node scripts/dev/check-encoding.mjs` OK on all touched files + this doc; `node scripts/dev/test-arena-result.mjs` -> `103 passed, 0 failed, 103 total`.
- S5: DONE - result-screen checkpoint commits: `efef34e` (result screen files), `6acf5ad` (wired behind `USE_NEW_RESULT = true`), `d9bf45c` (settle stall fix). This FINISH-2 checkpoint commit records the S4 re-verification + MASTER-PROGRESS update. Awaiting M1 RESUME for F4/F5/F6/cleanup/final verification.
- Preview/Invite fixes: DONE - added `crossorigin="use-credentials"` to manifest link in `index.html`; updated `arenaInvite` in `AppContext.jsx` (passes `p_course` with `PGRST202` fallback); passed `course: selectedCourse` in `Rumble.jsx` `inviteScholar`, preserved `st.course` in `adoptArena`/`resumeArena`/`reconnect`, displayed `course` in `ChallengePopup.jsx` and `Rumble.jsx` invite cards; documented Vercel/Supabase manual steps in `docs/1v1/VERCEL-AND-CHALLENGE-COURSE-FIX.md`. Backup: `C:\polynurse-backup\20261205-1505-fixes\`.
- FINISH-3 F4: DONE - signed-out visitors render `ArenaLanding` (free demo + Sign in/Create account -> `/login`/`/signup` with `state.from='/rumble'`); `?challenge=` guests still redirect to login; `USE_ARENA_LANDING = true` added beside `USE_NEW_RESULT`. eslint no-undef 0 errors, check-encoding OK, test-arena-result 103/103.
- F4 commit: `71cfcaa` (WIP F4: ArenaLanding for signed-out users. Not for deploy.).
- FINISH-3 F5: DONE - incoming challenge prompt trims/caps the opponent name (40 chars, plain text, sentence-safe fallback) and shows the course; accepting a challenge mirrors the server course into the picker (`resumeArena` syncs `selectedCourse`); invite send/accept/cancel reset `inviteBusy` in `finally`; `ALREADY_IN_MATCH` on send resumes the live match; the picker now surfaces `phaseError`. eslint no-undef 0 errors, check-encoding OK, test-arena-result 103/103.
- F5 commit: `b719b62` (WIP F5: challenge handoff and incoming prompt. Not for deploy.).
- FINISH-3 F6: DONE - course order confirmed from `src/data/courses.js` (Pharmacology, FON, Medsurg, Anatomy, Reproductive Health); the picker now validates the persisted `COURSE_KEY` against `COURSES` so a stale/unknown value falls back to `COURSES[0]` instead of sending an invalid course; the flow-audit fixes (busy reset in `finally`, `ALREADY_IN_MATCH` resume, picker `phaseError` banner) landed in the F5 commit `b719b62`. eslint no-undef 0 errors, check-encoding OK, test-arena-result 103/103.
- F6 commit: `198f704` (WIP F6: picker order and flow audit fixes. Not for deploy.).
- C: DONE - created `docs/1v1/CLEANUP-PLAN.md` (read-only plan; nothing deleted or moved); `check-encoding` OK. Covers dead code behind flags, files over 1,500 lines, the 41 lint warnings, ~90 `_`-prefixed scratch artifacts, `scripts/dev` strays, the all-NUL Pharmacology file, unused exports, and a suggested order of work.
- C commit: `6b8e0cb` (docs: CLEANUP-PLAN.md (no deletions)).
- FINISH-3 V: DONE - implemented the `VITE_ARENA_COURSE_RPC` gate (default off; `docs/1v1/ENV-FLAGS.md`) via pure builders in `src/lib/arenaRpcArgs.js`; `arenaCreateMatch`/`arenaEnqueue`/`arenaInvite` send `p_course` only when the flag is `"1"` (flag off = the exact pre-v120 args, no `p_course` key), and respond/accept never carries `p_course`; new `scripts/dev/test-arena-flag.mjs` -> `27 passed, 0 failed, 27 total` checked against `docs/1v1/_live-inventory.json`. eslint no-undef 0 errors (12 pre-existing hook-deps warnings on the touched files), `npm run lint` 0 errors/41 warnings, `check-encoding` OK, `vite build` green, dist grep 8/8 = 0 (`p_course` occurrences: 3, code only; flag off), `test-arena-result.mjs` 103/103.
- V commit: `48595cc` (WIP V: M1 verification. Not for deploy.).
