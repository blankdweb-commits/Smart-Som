# Vercel Preview Errors & Challenger Subject Persistence Fix

## 1. What Was Fixed in Code

### A. Vercel Preview Manifest CORS Error (`index.html`)
- **Symptom:**
  `Access to manifest at 'https://vercel.com/sso-api?url=...manifest.webmanifest...' from origin 'https://...vercel.app' has been blocked by CORS policy`
- **Root Cause:**
  Vercel Preview deployments protected by **Vercel Deployment Protection (Vercel Authentication)** require an SSO session cookie on every asset request. By HTML spec, `<link rel="manifest" href="/manifest.webmanifest" />` sends requests **without credentials** unless `crossorigin="use-credentials"` is set. Without the cookie, Vercel returns a `302` redirect to `https://vercel.com/sso-api`, which has no `Access-Control-Allow-Origin` header and fails CORS.
- **Code Fix:**
  Updated `index.html` line 14 to:
  ```html
  <link rel="manifest" href="/manifest.webmanifest" crossorigin="use-credentials" />
  ```
  Same-origin requests with `crossorigin="use-credentials"` attach the Vercel SSO cookie on protected previews and still succeed with `200 OK` on unprotected production domains.

### B. Missing `VITE_SUPABASE_URL` / `VITE_SUPABASE_PUBLISHABLE_KEY` on Vercel Preview
- **Symptom:**
  `Supabase URL or Anon/Publishable Key is missing. Live features will be disabled.` (from `src/utils/supabase.js`).
- **Root Cause:**
  Vite injects `VITE_*` variables into the client JS bundle at **build time** (not runtime). The Vercel Preview deployment was built without `VITE_SUPABASE_URL` and `VITE_SUPABASE_PUBLISHABLE_KEY` / `VITE_SUPABASE_ANON_KEY` enabled for the **Preview** environment in Vercel.
- **Why not in code:**
  Credentials and project keys must never be committed to git (`src/utils/supabase.js` reads `import.meta.env.VITE_*`). This is resolved in Vercel Project Settings (see Section 2 below).

### C. Challenger's Picked Subject (`course`) Not Staying on Direct Challenges / Reconnects
- **Symptom:**
  When a challenger picked a subject/course and challenged an opponent, direct invites omitted `course`, incoming/outgoing invite UIs did not show the chosen subject, and reconciled/resumed/reconnected match state dropped `course` on `blitzMatch`.
- **Code Fixes:**
  1. `src/pages/Rumble.jsx` (`inviteScholar`): now passes `course: selectedCourse` to `arenaInvite({ userId: scholar.userId, stake: ARENA_STAKE, course: selectedCourse })`.
  2. `src/context/AppContext.jsx` (`arenaInvite`): passes `p_course` when provided and falls back cleanly to `(p_to_user, p_stake)` if a database returns `PGRST202` (not yet migrated to v120).
  3. `src/components/ChallengePopup.jsx` and `src/pages/Rumble.jsx`: displays the challenger's chosen subject (`invite.course` / `iv.course`) on incoming and outgoing invite cards and the challenge popup.
  4. `src/pages/Rumble.jsx` (`adoptArena` reconciled, `resumeArena`, and `reconnect`): preserves `course: st.course || ...` on `blitzMatch` so the active match header keeps displaying the server's subject after reconnect/resume.

---

## 2. Tasks You Must Carry Out On Your Own

### Step 1: Fix Vercel Preview Environment Variables (Fixes "Supabase URL or Key is missing")
1. Open **Vercel Dashboard -> Your Project -> Settings -> Environment Variables**.
2. Verify all required variables exist and have **Preview** checked (in addition to **Production**):
   - `VITE_SUPABASE_URL` (your Supabase Project URL)
   - `VITE_SUPABASE_PUBLISHABLE_KEY` (your Supabase `sb_publishable_...` key, or same as anon key)
   - `VITE_SUPABASE_ANON_KEY` (your Supabase anon public key)
   - `SUPABASE_SERVICE_ROLE_KEY` (server-side only; never prefix with `VITE_`)
   - `VITE_PAYSTACK_PUBLIC_KEY` and `PAYSTACK_SECRET_KEY`
   - `APP_URL`
3. Note: If using `vercel deploy --prebuilt` from your machine, make sure `.env` (with those `VITE_*` values) is present locally before running `vercel build` so Vite bakes them into `dist/`.
4. Trigger a **Redeploy** on Vercel (with build cache cleared if needed) after saving environment variables, because Vite embeds `VITE_*` at build time.

### Step 2: Check Vercel Deployment Protection (Complements Manifest CORS Fix)
1. In **Vercel Dashboard -> Your Project -> Settings -> Deployment Protection**:
   - Either keep **Vercel Authentication** on (now supported by `crossorigin="use-credentials"` in `index.html` once signed into Vercel in the same browser), **OR** disable Preview Protection if external testers/anonymous users will open `*.vercel.app` preview links without a Vercel account.

### Step 3: Verify/Apply Supabase 1v1 Course Migrations (Required for Server-Side Challenger Subject Persistence)
For the challenger's picked subject to be stored in `arena_invites.course` and enforced on match creation when the opponent accepts, the live database must have the v120/v121 functions applied (`arena_invite(p_to_user, p_stake, p_course)`, `arena_invite_respond`, `arena_invites_list`):
1. In **Supabase Dashboard -> SQL Editor**, check whether `arena_invites.course` and the 3-argument `arena_invite` exist (read-only check):
   ```sql
   SELECT column_name
   FROM information_schema.columns
   WHERE table_schema = 'public' AND table_name = 'arena_invites' AND column_name = 'course';

   SELECT pg_get_function_identity_arguments(oid) AS args
   FROM pg_proc
   WHERE pronamespace = 'public'::regnamespace AND proname = 'arena_invite';
   ```
2. If `course` column or `p_course text` is missing, test on staging first and then apply in order:
   - `scripts/migration-v119-*.sql` (if not already applied)
   - `scripts/migration-v120-arena-1v1-bank-functions.sql`
   - `scripts/migration-v121-arena-results-and-pool.sql`
   (Each has a matching `scripts/rollback-v*.sql` script.)

### Step 4: Browser Smoke Test After Redeploy
1. Open the redeployed Vercel preview URL and check DevTools Console:
   - Confirm **"Supabase URL or Anon/Publishable Key is missing"** is gone.
   - Confirm **`vercel.com/sso-api` manifest CORS error** is gone.
2. Test a 1v1 challenge between two accounts:
   - Challenger picks e.g. **Anatomy**, opens Online Scholars, and clicks **Challenge**.
   - Confirm the outgoing invite card, recipient's `ChallengePopup`, incoming invite card, match header, and final `ArenaResultScreen` chip all display **Anatomy** and use the Anatomy pool.
