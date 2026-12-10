# 1v1 CLEANUP PLAN (read-only)

Status: PLANNING ONLY. This document deletes, moves, or edits nothing. It records
what could be cleaned up, the evidence for each item, the risk, a recommended
action, and the gate that must pass before the action is taken.

- Branch: `fix/arena-investor-round`
- Baseline at time of writing: HEAD after M1 F6 (`198f704` + docs `b3a4114`).
- Lint baseline: `npm run lint` = 0 errors, 41 warnings.
- Nothing in this file is applied automatically. Each action needs its own go-ahead
  and its own verification.

Columns: item | path | evidence | risk | recommended action | gate before acting.

## A. Dead code that is safe to remove behind flags

| item | path | evidence | risk | recommended action | gate before acting |
|---|---|---|---|---|---|
| Old result block (pre-new-result) | `src/pages/Rumble.jsx:2078` (else branch of `USE_NEW_RESULT ? ... : ...`) | `USE_NEW_RESULT = true` at `Rumble.jsx:18`, so the false branch never renders | LOW: branch is unreachable while flag is true | Remove the ternary + the old `ArenaMatchResult` block once the new result screen is final; drop the now-unused import | `npx vite build` green; `test-arena-result` 103/103; dist grep stays 0 for the 8 forbidden terms |
| Dev result preview | `src/components/arena/DevResultPreview.jsx` (18 lines) + `?devResult=` wiring at `Rumble.jsx:20,2329-2334` | Gated by `import.meta.env.DEV`, so it is `null` in production builds | LOW: dev-only; stripped from prod by the `DEV` gate | Keep for local QA, or remove with the old result block | Confirm `dist` grep for `devResult` is 0 after build (S4 recorded 0) |
| F4-dead guest card | `src/pages/Rumble.jsx` hub render, `{isGuest && ...}` block | F4 early-returns `<ArenaLanding>` when `USE_ARENA_LANDING && isGuest && !challengeTargetId`; therefore the hub guest card is unreachable while `USE_ARENA_LANDING = true` | LOW: kept intentionally as the flag-off rollback path | Leave until `USE_ARENA_LANDING` is made permanent, then delete with the flag | Set `USE_ARENA_LANDING = false` once to prove the old card still works, then remove both together |

## B. Large files (>1,500 lines) and Rumble split

Measured line counts (src, .js/.jsx/.mjs):

| lines | file |
|---|---|
| 5243 | `src/pages/AnonymousRoom.jsx` |
| 3032 | `src/data/curriculumMaster.js` |
| 2758 | `src/context/AppContext.jsx` |
| 2341 | `src/pages/Rumble.jsx` |
| 1356 | `src/pages/Quiz.jsx` |
| 1271 | `src/pages/Community.jsx` |
| 1125 | `src/components/ArenaMatchResult.jsx` |
| 1090 | `src/components/SignupWizard.jsx` |
| 1059 | `src/pages/Voting.jsx` |
| 1026 | `src/components/arena/ArenaResultScreen.jsx` |

Recommended Rumble split (do NOT rewrite the whole file; extract by phase with the
exact-string Edit tool so the edit history stays reviewable):

1. Move the invite handlers (`inviteScholar`/`answerInvite`/`cancelInvite`) and the
   busy state into `src/hooks/useArenaInvites.js`.
2. Extract each phase render into `src/components/arena/` : `ArenaHub`, `ArenaPicker`,
   `ArenaBots`, `ArenaScholars`, `ArenaWaiting`, `ArenaPlay`.
3. Keep `ArenaResultHost` where it is; it already encapsulates the result surface.

Risk: MEDIUM (behavioural regressions in the state machine). Gate: the existing
`test-arena-result` suite stays 103/103, `no-undef` clean per file, encoding OK, and a
manual two-account walkthrough of hub -> picker -> scholars -> match -> result.

## C. Lint warnings (0 errors, 41 warnings)

Grouped by rule (from `npx eslint . --format json`):

| count | rule | notes | safe to touch now? |
|---|---|---|---|
| 23 | `react-hooks/exhaustive-deps` | Mostly stable module imports or values that are intentionally omitted. Add real deps or an `eslint-disable-next-line` with a one-line reason. | YES for unused-directive cleanup; adding deps needs a per-file review |
| 11 | `react-hooks/set-state-in-effect` | React Compiler advisory; the code is runtime-correct. | NO (advisory; refactors carry risk) |
| 5 | `react-hooks/purity` | Advisory only. | NO |
| 2 | unused `eslint-disable` directive | `scripts/verify-deploy-config.mjs:145`, `src/pages/AnonymousRoom.jsx:1801` | YES: delete the dead directive line |

By file (warnings): `AppContext.jsx` 12, `Lecture.jsx` 4, `Rumble.jsx` 4,
`AnonymousRoom.jsx` 3, `ArenaMatchResult.jsx` 2, `FlashcardStudySession.jsx` 2,
`Tutorials.jsx` 2, and one each in `verify-deploy-config.mjs`, `ChallengePopup.jsx`,
`CourseList.jsx`, `QuizSetupFlow.jsx`, `WalletPinDialog.jsx`,
`useAnonymousRoomRealtime.js`, `useCookieConsent.js`, `useLectureRoomRealtime.js`,
`useMatchRealtime.js`, `Community.jsx`, `Quiz.jsx`, `WeaknessDrill.jsx`.

## D. Scratch artifacts in docs/1v1 (read-only evidence)

There are roughly ninety `_`-prefixed JSON/SQL artifacts plus several `.patch` files in
`docs/1v1/` (for example `_live-inventory.json`, `_q-*.json`, `_fn-*.sql`,
`challenge-course-swap-client.patch`, `console-fixes-401.patch`). These are
investigation evidence, not runtime code.

- Risk: LOW (docs only), but a few are still referenced by tooling or by
  `MASTER-PROGRESS.md`.
- KEEP: `_live-inventory.json` (the V flag test reads old arg names from it) and any
  file referenced by `MASTER-PROGRESS.md`.
- Recommended action: move the rest into `docs/1v1/_archive/` (history preserved) rather
  than delete.
- Gate: `git grep` each filename before moving; `check-encoding` on any moved doc.

## E. scripts/dev strays

| item | path | evidence | risk | recommended action | gate before acting |
|---|---|---|---|---|---|
| Python generator duplicate | `scripts/dev/_write_gen.py` | Mirrors `gen-1v1-seed.mjs` logic; not referenced by npm scripts | LOW | Review and remove if the `.mjs` is the source of truth | `git grep _write_gen` returns no callers |
| One-off generators | `scripts/dev/gen-1v1-seed.mjs`, `gen-test-bootstrap.mjs`, `gen-rollback-v120.mjs` | Produce seed/bootstrap/rollback SQL | LOW to MEDIUM | Keep if reproducible seeds are wanted; otherwise archive | Confirm no migration relies on regenerating them |
| Active seeders | `scripts/seed-blitz-duel-questions.mjs`, `scripts/_build-1v1-sample.mjs` | Used to seed `public.blitz_duel_questions` | KEEP | Do not remove | n/a |

## F. All-NUL Pharmacology file

| item | path | evidence | risk | recommended action | gate before acting |
|---|---|---|---|---|---|
| Corrupt 1v1 bank | `src/data/flashcards/1v1-questions/pharmacology_tournament_500.json` | 421,394 bytes, all NUL; JSON parse fails. Recorded in `docs/1v1/FILE-INTEGRITY.md`, `SEED-SKIPPED.md`, `QUESTION-DIRECTORY.md`. Seeder throws on it. | Do NOT delete: it is the only source for the Pharmacology 1v1 pool | Restore from OneDrive version history of the file | After restore: JSON parses, seeder dry-run reports 500 Pharmacology rows, then seed `blitz_duel_questions` |

Note: the flashcard data layer is disabled (`src/data/loadFlashcards.js` has
`const modules = {}`), so this corrupt JSON is never imported by the app at runtime.
It only affects 1v1 seeding. Low runtime risk, real data gap.

## G. Unused exports and duplicate helpers

| item | path | evidence | risk | recommended action | gate before acting |
|---|---|---|---|---|---|
| Internal course maps | `src/components/arena/ArenaResultHost.jsx` (`resolveServerCourseLabel`, `SUBJECT_TO_PICKER`) | Internal helpers; exporting them risks `react-refresh/only-export-components` | LOW | Do NOT export; keep internal (F5 avoided exporting them) | n/a |
| Two course maps | `src/data/courses.js` (`PRACTICE_SUBJECT_FOR_COURSE`) vs `ArenaResultHost` (`SUBJECT_TO_PICKER`) | Different purposes (practice deep-link vs picker label) but easy to drift | LOW | Document the distinction; consolidate only if a shared need appears | Cross-check call sites before merging |
| Disabled flashcard layer | `src/data/loadFlashcards.js` (`modules = {}`, `allBuiltInFlashcards = []`) | Kept for source compatibility only | LOW | Remove together with any remaining importers when the gated Flashcards surface is finalized | `git grep loadAllBuiltInFlashcards` / `allBuiltInFlashcards` shows no live callers |

## H. Stray backup files in the repo

Scan of `src/`, `scripts/`, `docs/` for `.bak`, `.orig`, `.bak-*`, `*copy*`,
`*.pre-f*` found no real backup files. The only match was `src/data/challengeCopy.js`,
which is live code (the word "Copy" in its name), not a stray.

External backups live outside the repo under `C:\polynurse-backup\` and are not part of
this plan. Runtime backups from the FINISH-3 work are in
`C:\polynurse-backup\20261206-m1-f4f6\`.

## I. Unreachable after the AM social-panel change (kept on purpose)

AM decision 1 replaced the social-hub bar with three tabs - Beg for SC (`requests`),
Coins (`wallet`), Cosmetics (`cosmetics`) - on the Leaderboard page and on both player
cards. Nothing was deleted; these are now unreachable from the bar and from the URL:

| item | path | evidence | risk | recommended action | gate before acting |
|---|---|---|---|---|---|
| Friends/Rivals panels | `src/components/SocialPanel.jsx` | the bar no longer lists `friends`/`rivals`; `?tab=friends|rivals` falls back to ranking | LOW: component kept intact with its `friend_list` hook | Keep until the owner retires the relationship hub, then remove with its Leaderboard cases and hero entries | Confirm no route or notification links to `?tab=friends`/`?tab=rivals` (`/rivals` redirects to `?tab=friends` today, so update `src/pages/Rivals.jsx` first) |
| Activity panel | `src/components/ActivityPanel.jsx` | the bar no longer lists `activity`; `?tab=activity` falls back to ranking | LOW: kept with its `social_activity_feed` hook | Keep, or fold the feed elsewhere later | `git grep social_activity_feed` shows no other live caller |
| Leaderboard wiring for the three above | `src/pages/Leaderboard.jsx` (imports, HERO entries, switch cases) | cases can never be reached because the tab id is normalised to `ranking` first | LOW | Remove together with the panels above | Same gate as the first row |

The remaining bar ids and aliases are: `requests`/`beg`, `wallet`/`coins`, `cosmetics`
and `ranking` (default; not in the bar).

## Order of work (suggested)

1. C: delete the two dead `eslint-disable` directives (tiny, safe).
2. A: remove the old result block + `DevResultPreview` once the new result screen is
   accepted.
3. D/E: archive scratch artifacts and the Python generator duplicate.
4. F: restore the Pharmacology JSON, then re-seed.
5. B: split `Rumble.jsx` by phase.
6. A: remove the F4-dead guest card when `USE_ARENA_LANDING` is finalized.

Every step: verify (lint no-undef, `check-encoding`, `test-arena-result` 103/103) and
commit by explicit filename. Never delete without the gate above passing first.
