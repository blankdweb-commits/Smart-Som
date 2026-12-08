SECRET LEAK FINDINGS (AD1) - how a VITE_ management token reached the bundle
No secret values in this document. Counts and masked shapes only.

CAUSE
Vite inlines EVERY VITE_* env var when client code references the
whole import.meta.env object. Three src sites did that, so any
VITE_-prefixed secret present at build time was baked into the
entry chunk as an object literal (BASE_URL/MODE/DEV/PROD/SSR keys
sit next to the VITE_* keys in the emitted code):
  - src/config/ads.js:11 adEnv() returns the whole env object
    (used for 4 VITE_ADSENSE_* reads at :15,:73-75).
  - src/context/AppContext.jsx passes import.meta.env whole into
    arenaCourseFlagOn() at 3 call sites (create/enqueue/invite
    wrappers, ~:971/:1061/:1082 pre-fix lines).
  - src/utils/audio.js:118 bare `import.meta.env &&` check.
Named reads (import.meta.env.VITE_X) elsewhere are safe: Vite
substitutes only that key.

EVIDENCE
- AD0: old local dist index chunk held 2 token-shaped sbp_ strings
  under the key VITE_SUPABASE_ACCESS_TOKEN (44 chars, same token
  twice via the deduped env object). Hash comparison showed it did
  NOT match the then-current .env value (a prior rotated value).
- AD1 fake-token build (child-process env only, never a file):
  VITE_SUPABASE_ACCESS_TOKEN=sbp_ + "f4k3"x10 built to
  C:\polynurse-build\dist-fake; fake string found exactly once in
  assets/index-*.js inside the whole-env object literal. Leak path
  reproduced from current source - not an old-environment artefact.
- Production scan (AD0): 60 files fetched from polynurse.com.ng,
  0 hits; production token set is empty, so production is not
  affected by this leak in its current bundle. The token in the old
  LOCAL dist remains exposed on this machine until rotated (owner
  has revoked all tokens and reissued under non-VITE names).
- Grep sweeps found no define:, loadEnv, Object.*(import.meta.env)
  spreads elsewhere in src; vite.config has no define block.
  api/ process.env reads are server-side only (never bundled).

FIX (AD2)
1. ads.js: adEnv() deleted; the 4 AdSense reads are direct named
   import.meta.env.VITE_ADSENSE_* reads.
2. AppContext: the 3 arenaCourseFlagOn(import.meta.env) calls become
   import.meta.env.VITE_ARENA_COURSE_RPC === '1'; the helper import
   is dropped from AppContext (helper itself stays for tests).
3. audio.js: bare check becomes import.meta.env.DEV.
4. Bundle guard: scripts/dev/secret-patterns.mjs (sbp_40,
   sb_secret_, service_role JWT detector; counts only, never the
   matched text) + a generateBundle plugin in vite.config.js that
   throws naming file + pattern type on any hit.
Verification: fake-token rebuild must succeed with the fake string
absent, and the guard hook must throw on a synthetic bundle entry
containing the fake string (throwaway in-memory test, AD2 step 4).
