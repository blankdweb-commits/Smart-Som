# 1v1 MAP — verified from code (Nov 2026)

Root app: `Smart-Som/` (working dir `C:\Users\yvngt\OneDrive\Desktop\Apex-Scholars\Smart-Som`). Route `/rumble` in `src/App.jsx:125` → `src/pages/Rumble.jsx` (~2,080 lines). `BlitzDuel.jsx` (`/blitz-duel`) is a **separate** feature and stays untouched. Sample reference exists at `Smart-Som/polynurse-1v1-sample.html`; `reference/` does not exist.

## 1. Arena entry page (Enter Arena / Practise)
- `src/pages/Rumble.jsx` — `phase='hub'` (~1272, SC War Hall) → `phase='picker'` (~1372): “Enter Arena” (1402, `enterArena`) and “Practise vs a Bot” (1409 → `phase='bots'`, bot cards 1432 → `startVsBot`).
- `startVsBot(botKey,botName)` (564) calls `arenaCreateMatch({stake:0,bot,practice:true})`. `enterArena` polls the queue (`arenaEnqueue`) — see §2.

## 2. Matchmaking
- Client: `Rumble.jsx:688–721` — 1.5 s `pump()` in `phase='blitz-waiting'` calling `arenaEnqueue({stake:2})`; `arenaCreateMatch` on a match, `resumeArena` on `ALREADY_IN_MATCH`. Wrappers in `src/context/AppContext.jsx:960–1060` (`arenaRpc` → `supabase.rpc`).
- Server: `arena_enqueue(text,int,text)` in `scripts/migration-v63-arena-escrow-lifecycle.sql:1934` — advisory lock `arena_queue:duel:2`, pairs only exact `(mode,stake,format)`, else inserts `arena_queue` row and returns `{queued:true}`. 45 s client watchdog refunds via `arena_leave_queue`.
- Fallback opponent: **no automatic bot fallback in the queue.** “The House” is bot key `house` in `BOT_OPPONENTS` (`Rumble.jsx:67`), only via the Practise picker (`arena_create_match` with `p_bot='house'`). Bot answers are generated server-side question-by-question (`_arena_bot_turn`).

## 3. Versus screen
- **No separate Versus screen/page.** `phase='blitz-waiting'` (~1666) shows `vs {opponent}` + “Finding your opponent…”, and `phase='blitz-countdown'` (~1695) shows `vs {opponent}` above the 3-2-1. Name from `blitzMatch`/`opponent` state set by `adoptArena`/`resumeArena` (`opponentName` from `arena_state`, or bot name).

## 4. Match screen (today)
- `phase='blitz-play'` in `Rumble.jsx` (~1705–1870): header (BLITZ DUEL + `Q n/40` + stake + `fmtBlitzTime` clock), Flow State toggle row (switch + “{pace}s pace” + progress bar, ~1730), `ScoreCard` grid (“You”/opponent, answered/✓/✗ pills), question card (“Question n of 40”), **Double** button (`doubleArmed`/`doubleUsed`, ~1800), 4 option buttons, Skip (`blitzPick(null)`), `txState==='pending'` → “Grading…” (1832), red Forfeit bar → confirm modal (`forfeitOpen`, `forfeitArena` → `arenaForfeit`).

## 5. Next question fetch
- **No per-question endpoint.** `arena_create_match`/`arena_state` return **all 40 questions at once** via `_cm_serve_questions(jsonb)` (`scripts/migration-v38-competitive-matches-nmcn.sql:112`), payload `{index,id,difficulty,questionType,question,options}`.
- **Response does NOT contain the correct answer** — `_cm_serve_questions` selects only `id/difficulty/question_type/question_text/options`; `correct_answer`/`explanation` are structurally absent. Client advances `blitzIndex+1` locally (`Rumble.jsx` `blitzPick` timeout) reading `blitzQuestions[index]`.

## 6. Grading
- `arena_answer` RPC — client `AppContext.jsx:979` (`p_match_id,p_question_index,p_selected,p_double,p_skipped`), server `migration-v63:1540`. Response: `{ok,isCorrect,skipped,multiplier,points,double,replay,myScore,botTurn,remainingMs}`. Scoring in SQL: correct 1 (2 with Double), wrong 0, skip 0.
- **“Grading…” blocks the next question:** `Rumble.jsx blitzPick` sets `txState='pending'` (1832), `await arenaAnswer`, then `setTimeout(…, res.replay?150:450)` advances the index. Nothing advances until the RPC returns — this is what Phase 2 removes (Path B: question response has no answer).

## 7. Match clock
- **Server** `starts_at`/`ends_at` (90 s, set by `arena_start`, opened only when both sides ready). Client `blitzTimeLeft = Date.parse(endsAt)-Date.now()` in `startTheArena` (812) and a 250 ms tick in `blitz-play` (816–845) + heartbeat (`arenaHeartbeat`, 5 s) re-sync.
- Pause/reset/delay: Flow never pauses it (comment 38–40). It is **reset/re-seeded** on adopt/resume/reconnect and on `BLITZ_NOT_ENDED` from `endsAt`/`remainingMs`; `clearMatch` resets to 90 s. Expired clock → `settleArena()`.

## 8. Question bank
- Today: Supabase `public.questions`, chosen by `_arena_board(int)` (`migration-v63:385`) — `WHERE exam_framework='NMCN' AND is_active …`, difficulty split 8/12/12/8, ids stored in `competitive_matches.question_ids jsonb` + `question_count int` (v38:65). **No course/subject filter in the arena path.**
- Table fields (v18): `questions.course_id text` (e.g. `nursing200`), `questions.subject_id text` (e.g. `Pharmacology`) — present in the table but unused by `_arena_board`.
- **1v1 bank (per user):** `src/data/flashcards/1v1-questions/` (5 files, 3,000 q): Foundation 500, Medsurg 500, Anatomy 1,000, Pharmacology 500, Reproductive Health 500. Seeded by `scripts/seed-blitz-duel-questions.mjs` into **`public.blitz_duel_questions`** (`subject text, topic, difficulty, correct_answer A–D`, v101:77-103) — **currently only Foundation/Medsurg/Anatomy are seeded; Pharmacology + Reproductive are missing**, and the Arena does not read this table today. `pharmacology_tournament_500.json` on disk is 421,394 bytes of `\0` (unparseable) — Pharmacology has 0 usable questions until restored (see RISKS).
- Grading-table conflict (approved to fix): Blitz grading (`blitz_duel_answer`, v101:957) already reads `blitz_duel_questions`; Arena grading (`arena_answer`, v63:1571) reads `public.questions`. Option A requires re-pointing both `_arena_board` **and** `arena_answer` at `blitz_duel_questions`.

## 9. Sound
- `src/utils/audio.js` — arena one-shot cues (`arena_correct` etc.) were **removed** (47–51): “Gameplay sound is gone from the 1v1 arena.” No tick function, no mute button in `Rumble.jsx`.
- Global: `soundEnabled` in `AppContext.jsx:240` (`localStorage 'soundEnabled'`, `toggleSound`, Settings toggle) — exists app-wide, unused in-match (sample’s tick/ring/ambient do not exist yet).

## 10. Logged-in username
- `userProfile.identityName` from `AppContext.jsx` (from `profiles.identity_name`, line 534) — **available but `Rumble.jsx` does not destructure it**; it only has `session.user.id` (`meId`, line 324) and hardcodes ScoreCard title “You”. Phase 1/3 adds the destructure.

## 11. Existing Flow State code
- Constants `FLOW_PACES=[3,6,9,12]`, `FLOW_DEFAULT_PACE=6` (`Rumble.jsx:41`). State: `flowActive`, `flowPace` (server, via `arena_flow` RPC, v104), `preferredPace` + `tempPace` + `showPaceSheet` + bottom-sheet `Modal` (`variant="bottom"`, 1994) on the picker. **No localStorage pace key today** (only `sessionStorage 'apex_active_arena'` for match id). Ring = progress-bar width from `paceRemainingMs`; auto-skip = `blitzPick(null)` when `flowPace*1000-(now-paceShownAt)<=0` (100 ms tick). Pace is picker-only by design (no in-match control).

## 12. Build / lint / type-check
- `package.json` scripts: `build` = `vite build`, `lint` = `eslint .`, **no `typecheck`/`tsc` script exists**. Also `npm run e2e:arena`, `npm run e2e:blitz-duel`, `node scripts/verify-deploy-config.mjs`.

## RISKS
1. **Arena vs Blitz grading tables differ** — `_arena_board` + `arena_answer` must both move to `blitz_duel_questions` or the match cannot grade; loosening either one bricks the 1v1 (approved, but larger migration + full e2e both suites).
2. **Pharmacology bank is corrupt on disk** (NUL bytes) and 2 files are unseeded — course choice would offer an empty course; needs the file restored + INSERT-only reseed without touching existing rows/subject values (old values `Foundation of Nursing` / `Medical-Surgical Nursing` / `Anatomy & Physiology` don’t exactly equal the 5 course names — filter must include both, never UPDATE).
3. **“All 40 up-front” board** vs Phase 2’s per-question states (LOADING/READY/LOCKED/ERROR/preload) — must be adapted to a locally-indexed board with retry around the 2 loads, not a new endpoint (free-plan: no new polling/egress).
4. **Free-plan guardrails:** `supabase/migrations/` doesn’t exist yet; `pg_cron` exists via v114 but needs verifying; `Rumble.jsx` is 2,080 lines with strict eslint hooks — small, surgical edits only; `BlitzDuel.jsx` shares the bank and its e2e must stay green.
