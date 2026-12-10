# AM0 RECON - SOCIAL PANEL (Beg for SC / Coins / Cosmetics) + MOBILE AUDIT

Read-only recon. No code changed in AM0. Owner decisions from the AM prompt, plus one
clarification: the Ranking tab LEAVES the Leaderboard pill bar (3 tabs only); ranking stays
the default view when no ?tab= is set and ?tab=ranking stays valid.

## 1. "Beg for SC" search

Searched (case-insensitive): beg, request coins, ask for SC, coin request, and the RPC
names behind the current Requests tab.

- `src/components/RequestsPanel.jsx:206` heading "Ask for Smart Coins".
- `src/components/RequestsPanel.jsx:101` calls `social_sc_request` (also
  `social_sc_request_respond:123`, `social_sc_request_cancel:147`,
  `social_sc_requests_list:58`).
- Server-side SQL: `social_sc_request`, `social_sc_request_respond`,
  `social_sc_request_cancel`, `social_sc_requests_list`, `_social_sweep_sc_requests`
  (docs/db-snapshot-post-v114.sql; also in docs/1v1/_test-bootstrap.sql).
- The Requests tab is therefore NOT friend requests: it is the SC begging feature
  (ask a friend/rival for 1-10 SC; nothing moves until they accept). Friend requests
  live in SocialPanel (`friend_list`).

DECISION (rule 2): the feature EXISTS. Tab "Beg for SC" reuses RequestsPanel unchanged
in behaviour, with `social_sc_request` and its siblings as its RPCs. No new feature is
built. RequestsPanel keeps its id `requests` and gains the alias `beg`.

## 2. Tabs today (before AM1)

| tab id | label today | panel component | file:line | data source (hook, context, RPC) | owner-only? |
|---|---|---|---|---|---|
| ranking | Ranking | RankingBoard | src/pages/Leaderboard.jsx:34, src/components/RankingBoard.jsx | get_player_leaderboard, arena_challenge_targets (Leaderboard.jsx:106) | no (viewer-scoped reads) |
| friends | Friends | SocialPanel relType=friend | src/components/SocialPanel.jsx:43 | friend_list (SocialPanel.jsx:69) | yes (viewer's own lists) |
| rivals | Rivals | SocialPanel relType=rival | src/components/SocialPanel.jsx:43 | friend_list | yes |
| requests | Requests | RequestsPanel | src/components/RequestsPanel.jsx:39 | social_sc_requests_list:58, social_sc_request:101, _respond:123, _cancel:147, friend_list:59 | yes (viewer's own requests) |
| activity | Activity | ActivityPanel | src/components/ActivityPanel.jsx:19 | social_activity_feed (ActivityPanel.jsx:30) | yes (viewer's feed) |
| wallet | Wallet | WalletPanel (nests RivalLoans) | src/components/WalletPanel.jsx:7 | AppContext smartCoins/scEarnedTotal; RivalLoans RPCs | yes |
| cosmetics | Cosmetics | CosmeticsPanel | src/components/CosmeticsPanel.jsx:31 | cosmetic_catalog, my_cosmetics, cosmetic_purchase, cosmetic_equip | yes |

AFTER AM1 (decisions 1, 3, 5): the bar is exactly Beg for SC (`requests`, alias `beg`),
Coins (`wallet`, alias `coins`), Cosmetics (`cosmetics`). Ranking, Friends, Rivals and
Activity leave the bar. Their panel components and data hooks stay in the tree
(unreachable) and are listed in CLEANUP-PLAN.md. `?tab=` resolution:
requests|beg -> RequestsPanel, wallet|coins -> WalletPanel, cosmetics -> CosmeticsPanel,
ranking -> board, everything else (friends, rivals, activity, invalid) -> ranking default.

## 3. What the player card's profile read returns

`player_public_profile` -> `_player_profile_obj` (scripts/migration-v97-profile-visibility.sql:59).
Field NAMES only:

- Every viewer: userId, isSelf, visibility, name, nameIsReal, smartCoins,
  duels {oneVsOneWins, oneVsOneMatches, threeVsThreeWins, threeVsThreeMatches}.
- self/connected only: year, joinedAt, rank, totalPlayers, hasCrown, streak, quizStreak,
  maxQuizStreak, competitiveScore, scoreBreakdown {coin, duels, perf, wins, matches},
  answers {correct, total}, achievements [{key, name, emoji, description, unlockedAt}],
  achievementCount, headToHead {played, wins, losses, draws}.

Could anything per-player feed the three tabs? Only `hasCrown` (an equipped Crown, not a
full cosmetic list) and `smartCoins` (already displayed). Everything the three tabs show
is viewer-scoped. OPEN DECISION (not used): showing the viewed player's equipped
cosmetics would need a new read; none exists today.

## 4. Mobile audit (requirements a-e; before AM1)

Legend: V = violation, OK = passes. Widths considered: 320/360/390/412 portrait.

| component | req | status | file:line - offending class / note |
|---|---|---|---|
| SocialTabBar | a | OK | overflow stays inside the bar (`overflow-x-auto`); no page h-scroll |
| SocialTabBar | b | V | :19 `overflow-x-auto` + :34 `shrink-0` pills - horizontal scrolling instead of 3 equal columns; :34 `text-[10px]` label < 12px; :34 `py-2` pill ~30px high < 44px |
| SocialTabBar | b | V | :34 selected state is COLOUR ONLY (`bg-polynurse-700 text-white`) - no non-colour indicator (aria-selected is present) |
| SocialTabBar | e | OK | dark: classes present; no hover-only behaviour; global focus-visible ring kept |
| PlayerSheet | a | OK | header text block :187 `min-w-0`; :191/:192 truncate |
| PlayerSheet | c | V | :175 `max-h-[88vh]` - not 90dvh with a 90vh fallback; no `overscroll-contain` on the scroller (`overflow-y-auto` present) |
| PlayerSheet | c | V | :175 `pb-8` - no `env(safe-area-inset-bottom)` |
| PlayerSheet | c | V | :180 close button `w-9 h-9` = 36px < 44x44 |
| PlayerSheet | c | V | :219 Challenge button `min-h-[44px]` < 48px |
| PlayerSheet | e | OK | dark: classes present; no hover-only; focus handled by the global ring + Escape trap |
| Leaderboard | a | OK | :171 `max-w-3xl mx-auto px-4`; no fixed width > 320 |
| Leaderboard | b | V | :191 renders the 7-tab TABS array; hero :186 `text-[10px]` label |
| Leaderboard | d | V | :197 notice Dismiss button is a small text button (< 44px) |
| Leaderboard | e | OK | dark: classes present |
| RequestsPanel | a | OK | :163/:347 `min-w-0`; :167/:348 break-words/truncate |
| RequestsPanel | d | V | :217 select, :234 amount input, :244 note input all `text-sm` (14px) - iOS zooms on focus; amount input already has `inputMode="numeric"` (:231) |
| RequestsPanel | d | V | :23 chip buttons (Decline :289, Send/Cancel :296/:317) `py-2 text-[10px]` < 44px high |
| RequestsPanel | d | V | :266 Refresh, :197 dismiss X, :164 name button - small tap targets (< 44px) |
| RequestsPanel | d | OK | :211 `grid gap-2 sm:grid-cols-2` - single column below 640px; no fixed width > 320 |
| RequestsPanel | e | OK | dark: classes present; no hover-only; focus ring kept |
| WalletPanel | a | OK | :19 `min-w-0`; no fixed width > 320 |
| WalletPanel | d | V | :46/:59 view pills `text-[10px] py-2` < 44px high |
| WalletPanel | d | V | :23 balance `text-4xl` with no wrap/truncate for a long number |
| WalletPanel | d | OK | :34 "Open full wallet" `min-h-[44px]` = 44 |
| WalletPanel | e | OK | dark: classes present |
| CosmeticsPanel | a | OK | :167 `min-w-0 flex-1`; no fixed width > 320 |
| CosmeticsPanel | d | V | :187/:197 Buy/Equip `py-2 text-[10px]` < 44px; :125 Refresh and :140 Dismiss are small |
| CosmeticsPanel | e | OK | dark: classes present |
| RivalLoans (inside Coins > Scholar loans) | d | V | :293/:312/:326/:340/:350 select/inputs `text-sm` < 16px (inputMode numeric present); :46 chip < 44px |
| SocialPanel | - | UNREACHABLE | leaves the bar per decision 1; not fixed (kept per decision 1) |
| ActivityPanel | - | UNREACHABLE | leaves the bar per decision 1; not fixed (kept per decision 1) |

Counts by requirement: a: 0 violations; b: 3 (all SocialTabBar/Leaderboard bar);
c: 4 (all PlayerSheet); d: 6 components with at least one small target / <16px input;
e: 0 violations. Root causes are the shared bar (small, scrollable, colour-only pills),
the sheet container (88vh, no safe area, 36px close, 44px Challenge) and panel-level
micro controls.

## 5. Gate and commit

- No code changed in AM0.
- Gate for this doc: node scripts/dev/check-encoding.mjs on this file + MASTER-PROGRESS.md;
  npm run lint baseline.
- Backup before edit: C:\polynurse-backup\20261209-am\ (MASTER-PROGRESS.md copied).
