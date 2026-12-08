LEADERBOARD FINDINGS (AA1) - production chunk error recon, read-only
Symptom (production polynurse.com.ng): "Failed to load module script
... MIME type text/html" and "Failed to fetch dynamically imported
module .../assets/Leaderboard-B1DStS9c.js", repeated. Local works.

1. BUILD HASH
Fresh local build (AA1, 2026-12-08): assets/Leaderboard-B3DdKykI.js
(75634 bytes), index entry /assets/index-DEraFHmd.js.
Production error references Leaderboard-B1DStS9c.js - a DIFFERENT hash.
Implication: production is NOT running this exact build (older source
state, or a build from another branch/env). A browser holding an
older index.html (or a cached module graph) requests B1DStS9c; the
current deployment no longer contains that file. Vite chunk hashes
are content-derived, so same source = same hash (verified: rebuild
reproduced B3DdKykI byte-size).

2. VERCEL.JSON (full file read, 167 lines)
- buildCommand "npm run build", installCommand "npm install",
  outputDirectory "dist", version 2. No git/deployment settings.
- Rewrites: 24 legacy /api/* mappings to flat functions, then
  /api/:path* -> /api/not-found, THEN the catch-all LAST:
    { "source": "/:path*", "destination": "/index.html" }  (line 100)
  The catch-all does NOT exclude /assets/ and does NOT exclude paths
  with file extensions: a missing /assets/*.js matches /:path* and is
  answered with index.html (200 text/html) - exactly the reported
  MIME error. There is no /404 handling for assets.
- Headers already present:
  /assets/(.*): Cache-Control public, max-age=31536000, immutable
  /audio/(.*): immutable + Accept-Ranges + audio/mpeg
  /index.html: Cache-Control public, max-age=0, must-revalidate
  /api/(.*): private, no-store
  /(.*): nosniff, DENY frame, XSS protection
  So /assets/* caching is already correct; index.html revalidates
  but is not no-cache (a stale cached copy can survive a deploy
  until revalidation, and max-age=0 still allows heuristic reuse
  in some paths - AA2 tightens this to no-cache).

3. SERVICE WORKER / PWA
Exists but caches NOTHING: public/sw.js (1724 bytes, 56 lines)
registers install skipWaiting + activate clients.claim, handles push
and notificationclick only. NO fetch handler, NO Cache Storage, no
precache. Registered via src/utils/push.js:19 from AppContext
dynamic import. index.html also links manifest.webmanifest.
Conclusion: the SW is NOT the stop-condition case (not cache-first);
it cannot serve a stale index.html or stale chunks. Not the cause.

4. LEADERBOARD LOADING + BOUNDARIES
- Route: React.lazy(() => import('./pages/Leaderboard')) at
  src/App.jsx:32; route at App.jsx:135 inside RequireAuth.
- Badge: AppRouter wraps Routes in Suspense fallback=<PageLoader/>
  (App.jsx:88). A root ErrorBoundary wraps AppRouter (App.jsx:198)
  and Layout has its own (Layout.jsx:75). So a lazy-load failure
  surfaces as boundary/PageLoader behaviour, NOT a blank page -
  but there is NO vite:preloadError listener and NO retry anywhere
  in src (grep preloadError: zero hits).
- Production repeat loop is explained by the browser retrying the
  dynamic import on remount/navigation; each attempt fetches the
  missing hashed file and gets index.html again.

5. HOW DEPLOYS HAPPEN
- vercel.json buildCommand/installCommand/outputDirectory only.
  Vercel builds the project itself (git/dashboard deploy); there is
  no vercel CLI step, no deploy script in package.json, and nothing
  uploads C:\polynurse-build\dist by hand (that folder is only the
  local build-verification output used by gates/tests; grep for
  polynurse-build in package.json/scripts finds only audit comments).
- Consequence: every deploy rolls ALL chunk hashes that changed;
  any client holding the previous index.html breaks until it
  revalidates. With index.html at max-age=0 must-revalidate this
  should self-heal on navigation - the reported loop suggests the
  affected clients held a cached index (or the production build is
  simply behind, see 1) and kept requesting the dead hash.

6. COMPONENTS
(a) Player card: src/components/PlayerSheet.jsx (346 lines), props
{userId, seed, onClose, onChallenge, challengeBusy, canChallenge,
challengeLabel}; opened via src/hooks/usePlayerSheet.jsx (77 lines)
which records profile_view_record and renders the sheet. Data:
seed paint from caller row, then ONE supabase RPC
player_public_profile(p_user) (PlayerSheet.jsx:94) returning
name/isSelf/nameIsReal/year/joinedAt/hasCrown/rank/totalPlayers/
competitiveScore/scoreBreakdown/duels{1v1,3v3}/answers/smartCoins/
headToHead/streak/achievements/visibility (self|connected|public).
Sections: header+handle note, Challenge button, Smart Coins,
Duel record 1v1+3v3, (detailed tier) Standing/score breakdown/
Answers graded/Streaks, Head-to-head, Achievements, privacy notes
(public-tier note PlayerSheet.jsx:318-326; bottom note :334-340).
(b) Tab bar: NOT a separate component - inline in
src/pages/Leaderboard.jsx:193-221 (role=tablist, TABS const :32-40
incl. Ranking; panels switch on ?tab= URL param :79,140-167).
Data per tab: ranking=arenaChallengeTargets RPC + leaderboard rows;
friends/rivals=SocialPanel (friend_list RPCs via context);
requests=RequestsPanel (own SC requests APIs); activity=
ActivityPanel (own activity feed); wallet=WalletPanel (own wallet/
loans APIs); cosmetics=CosmeticsPanel (own cosmetics).
Owner-only tabs: Requests, Wallet, Cosmetics (all read the
VIEWER's own data; panels take no target-user prop).
Friends/Rivals/Activity panels likewise read the viewer's own
lists/feed - there is no per-other-player read for them in the
card's existing safe path (player_public_profile returns only the
profile fields above).

7. ROOT CAUSE (chunk error)
CONFIRMED from code: the vercel.json catch-all /:path* -> /index.html
(line 100) has no /assets or extension exclusion, so a missing chunk
is answered 200 text/html - the exact MIME error reported. Combined
with production running a different build than local (B1DStS9c vs
B3DdKykI), any client whose cached index/module graph references
the old hash loops on that dead URL: no preloadError handler, no
retry, no no-cache on index.html.
INFERRED (not confirmable from this laptop): how the stale index
was held (HTTP cache heuristics vs an old PWA install vs a
not-yet-promoted deployment). The service worker is exonerated by
its source (no fetch handling at all).
Fix shape (AA2): exclude /assets + dotted paths from the catch-all
(missing file -> real 404), index.html no-cache, one-time
vite:preloadError reload with a 60s guard + visible banner fallback.
