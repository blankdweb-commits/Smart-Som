import React, { createContext, useContext, useState, useEffect, useCallback, useMemo, useRef } from 'react';
import { initialFlashcards } from '../data/initialData';
import { CURRICULUM_MASTER } from '../data/curriculumMaster';
import { supabase } from '../utils/supabase';
import { authHeaders } from '../utils/apiHeaders';
import { ensureFreshSessionToken } from '../utils/apexFetch';
import { safeGet, safeSet, safeRemove } from '../utils/safeStorage';
import { dedupe, getCacheFirst, cacheClearAll, cacheTtl } from '../utils/cache';
import { buildCreateMatchArgs, buildEnqueueArgs, buildInviteArgs } from '../lib/arenaRpcArgs';
import { audioManager } from '../utils/audio';
import {
  computeCurrentIdentity,
  computeProgressToNext,
  shouldCelebrate,
  acknowledgeUnlock
} from '../utils/identityEngine';
import { IDENTITIES } from '../data/identities';
import {
  buildCelebrations,
  readPresentedKeys,
  markPresentedKeys,
  pendingCelebrations
} from '../utils/achievementEngine';


// A default value, not `undefined`. With `createContext()` any component that
// renders OUTSIDE <AppProvider> — a stray portal host, a second createRoot, a
// test harness, or a stale HMR module graph that links a second copy of this
// module — makes `useContext` return undefined, and the very first
// `const { isPremium } = useAppContext()` then throws
// "Cannot destructure property 'isPremium' of 'useAppContext(...)'" and takes
// the whole tree down (this is what killed <AdSenseManager>). With a default,
// an out-of-provider render degrades to undefined FIELDS instead of throwing at
// destructure time, which fails safe rather than fatal.
const AppContext = createContext({});

// Persisted mirror of the last-known server course-quota map (per-user).
// DISPLAY-ONLY: it lets used courses render as LOCKED with their countdown
// immediately and across reloads while the status API is slow/unreachable. It
// can NEVER unlock a course — a successful server fetch overwrites it, and the
// server batch-create gate stays the only real unlock authority.
const COURSE_QUOTA_CACHE_KEY = 'apex:courseQuotaCache';
const cacheCourseQuota = (uid, map) => {
  safeSet(COURSE_QUOTA_CACHE_KEY, JSON.stringify({ uid, savedAt: Date.now(), map }));
};
const hydrateCourseQuotaCache = (uid) => {
  const raw = safeGet(COURSE_QUOTA_CACHE_KEY, { parsed: true });
  if (!raw || !raw.map || !raw.uid || raw.uid !== uid) return null;
  return raw.map;
};

// The signed-out / not-yet-loaded shape. `identityName` and `matricNumber`
// used to be ABSENT here, so they read back as `undefined` while signed out,
// and Settings.jsx silently used `matricNumber === undefined` as its
// "profile has not loaded yet" sentinel. That was a coupling to an omission:
// adding either key would have broken the Settings form without any obvious
// link. Both keys are now declared explicitly and the sentinel is a real
// flag, `profileLoaded`, below.
const ANONYMOUS_PROFILE = {
  fullName: '',
  identityName: '',
  matricNumber: '',
  email: '',
  phone: '',
  department: '',
  level: '',
  isActivated: false,
  isAdmin: false,
  role: 'student',
  subscriptionStatus: 'none',
  subscriptionExpiry: null,
  graceUntil: null
};

// ---- Stale-token recovery ----
// supabase-js rotates the access token, but a burst of parallel API calls can
// all observe a just-expired token at once, and the app can reload with a token
// that expired while it was closed. A 401 that our server returns while we DID
// send a bearer token usually means exactly that. We refresh once (deduped so a
// simultaneous burst never fires N concurrent refreshSession() calls against the
// same single-use refresh token — the single-flight lives in apexFetch and is
// SHARED with the community client) and replay the request with the fresh token.
// Coalesce concurrent auth-initialization passes (React StrictMode double-mount
// in dev, or a dual Provider mount) into ONE getSession/refresh sequence so the
// initial auth burst never fans out into parallel token reads.
let authInitInFlight = null;
// Coalesce concurrent achievement evaluations (spec: "must not loop"): several
// learning signals can change at once (quiz done + streak + daily goal), each
// firing the debounced effect. If two evaluations overlap, the second awaits the
// SAME in-flight RPC instead of starting another one — the server unlocks are
// computed once and the toast fires once, never in a retry storm.
let achievementEvalInFlight = null;

const isTokenExpiringSoon = (sess, withinSec = 90) => {
  if (!sess?.access_token || !sess.refresh_token) return false;
  const exp = sess.expires_at;
  if (!exp) return false;
  return Date.now() / 1000 > Number(exp) - withinSec;
};

// Defer non-critical work until the browser is idle (or a fixed budget passes)
// so optional fetches never block the primary shell render.
const scheduleIdle = (fn) => {
  if (typeof window !== 'undefined' && 'requestIdleCallback' in window) {
    return window.requestIdleCallback(fn, { timeout: 3000 });
  }
  return setTimeout(fn, 600);
};
const cancelIdle = (handle) => {
  if (handle == null) return;
  if (typeof window !== 'undefined' && 'cancelIdleCallback' in window) window.cancelIdleCallback(handle);
  else clearTimeout(handle);
};

// Fetch an Apex /api endpoint and guarantee a JSON result. If the server ever
// returns HTML (e.g. a broken deploy routing /api/* to the SPA), we surface a
// clear diagnostic instead of letting `response.json()` throw a confusing
// "Unexpected token '<'" deep inside a caller. Never dumps auth tokens.
const callApexApi = async (url, { method = 'GET', headers = {}, body } = {}) => {
  const doFetch = async (requestHeaders) => {
    const opts = { method, headers: requestHeaders };
    if (body !== undefined) {
      opts.headers = { ...requestHeaders, 'Content-Type': 'application/json' };
      opts.body = JSON.stringify(body);
    }
    let res;
    try {
      res = await fetch(url, opts);
    } catch (err) {
      return { ok: false, networkError: true, status: 0, error: err.message };
    }
    const contentType = (res.headers.get('content-type') || '').toLowerCase();
    const isJson = contentType.includes('application/json') || contentType.includes('+json');
    if (!isJson) {
      let snippet = '';
      try {
        const text = await res.text();
        snippet = text.slice(0, 160).replace(/\s+/g, ' ').trim();
      } catch {
        // body unreadable; keep snippet empty
      }
      console.error(
        `API returned non-JSON (expected JSON):\n` +
        `  ${method} ${url}\n  Status: ${res.status}\n  Content-Type: ${contentType}\n  Body: ${snippet || '(empty)'}`
      );
      return {
        ok: false,
        status: res.status,
        contentType,
        // An empty text/plain 500 is Vite's dev proxy reporting that the local
        // API server was unreachable (ECONNREFUSED on :3001) — every handler
        // always emits application/json. Flagging it `networkError` lets the
        // existing retry paths treat it as transient instead of treating a dead
        // dev server as a real server answer, which is what silently fail-closed
        // /api/quota/course-status into "every course is locked".
        networkError: true,
        error: 'Non-JSON response',
        body: snippet,
      };
    }
    let data;
    try {
      data = await res.json();
    } catch (err) {
      console.error(`API returned invalid JSON body: ${method} ${url} Status: ${res.status}`, err.message);
      return { ok: false, status: res.status, contentType, error: 'Invalid JSON body' };
    }
    return { ok: res.ok, status: res.status, data };
  };

  let result = await doFetch(headers);

  const hadBearer = /^Bearer\s+\S+/.test(headers.Authorization || '');
  if (result.status === 401 && hadBearer && !result.networkError) {
    const { session: freshSession, recoverable } = await ensureFreshSessionToken();
    if (freshSession?.access_token) {
      result = await doFetch({ ...headers, Authorization: `Bearer ${freshSession.access_token}` });
    } else if (recoverable) {
      // The refresh hit a transient network problem (DNS/timeout/offline). Keep
      // the user signed in and degrade this one call instead of tearing the
      // session down — a slow network must never log the user out.
      return {
        ok: false,
        status: 0,
        networkError: true,
        authExpired: false,
        error: 'Session refresh failed',
        data: result.data
      };
    } else {
      // Refresh failed definitively — the session is beyond repair. Sign out so
      // the app lands on the login screen instead of showing 401s everywhere.
      try { await supabase?.auth.signOut(); } catch { /* best effort */ }
      return {
        ok: false,
        status: 401,
        authExpired: true,
        data: result.data,
        error: result.data?.error || 'Session expired',
      };
    }
  }

  return result;
};

// ---------- Curriculum Subject Index ----------
// Every official course across all years/semesters merged with every subject
// present in the bundled card banks. Powers autocomplete everywhere.
const normalizeSubjectName = (s) =>
  String(s || '').replace(/\s+and\s+/gi, ' & ').replace(/-/g, ' ').replace(/\s+/g, ' ').trim();

const buildCurriculumIndex = () => {
  const subjects = [];
  const topics = {};
  Object.values(CURRICULUM_MASTER).forEach(semesters => {
    Object.values(semesters).forEach(courses => {
      courses.forEach(course => {
        const name = normalizeSubjectName(course.course);
        if (!subjects.includes(name)) subjects.push(name);
        if (!topics[name]) topics[name] = [];
        (course.units || []).forEach(unit => {
          (unit.topics || []).forEach(t => {
            if (!topics[name].includes(t)) topics[name].push(t);
          });
        });
      });
    });
  });
  return { subjects, topics };
};

const CURRICULUM_INDEX = buildCurriculumIndex();

export function AppProvider({ children }) {
  const [session, setSession] = useState(null);
  const [loadingAuth, setLoadingAuth] = useState(true);

  const [flashcards, setFlashcards] = useState([...initialFlashcards]);
  const [exams, setExams] = useState([]);
  const [soundEnabled, setSoundEnabled] = useState(() => {
    const saved = safeGet('soundEnabled', { parsed: true });
    return typeof saved === 'boolean' ? saved : true;
  });
  const [darkMode, setDarkMode] = useState(() => {
    const saved = safeGet('darkMode', { parsed: true });
    return typeof saved === 'boolean' ? saved : false;
  });

  // Keep the audio singleton in step with the preference AT ALL TIMES.
  //
  // This used to live only in useQuizAudio, which is mounted inside Quiz.jsx
  // and nowhere else - so turning sound off in Settings did nothing until you
  // happened to open a quiz, and the AudioManager started every page load
  // believing sound was on. AppContext is always mounted, so the preference is
  // now authoritative app-wide.
  //
  // audioManager.setEnabled(false) also calls stopAll(), so a sound that is
  // already playing is cut off the moment the user turns sound off.
  useEffect(() => {
    audioManager.setEnabled(soundEnabled);
  }, [soundEnabled]);
  const [studyStats, setStudyStats] = useState({
    streak: 0,
    lastStudyDate: null,
    cardsStudied: 0,
    quizStreak: 0,
    maxQuizStreak: 0,
    milestone: 'Auxibaby 👶'
  });
  const [userProfile, setUserProfile] = useState(ANONYMOUS_PROFILE);
  // True only once a profiles row for the CURRENT session has been read.
  //
  // Why this is not derivable from userProfile: `fetchUserData` performs two
  // sequential awaits (the profiles select, then subscriptions) before it sets
  // anything, and RequireAuth gates on `session` alone. For that window the
  // Dashboard rendered "Good morning, Scholar" with an empty level, because
  // the identity name is legitimately empty until the row arrives. A consumer
  // can now tell "not loaded yet" from "loaded and genuinely has no identity
  // name" and hold the greeting instead of guessing.
  const [profileLoaded, setProfileLoaded] = useState(false);
  // Monotonic counter for profile fetches. `fetchUserData` captures the value
  // it started with and refuses to write if a newer fetch has begun, so a slow
  // response cannot overwrite a fresher one - the case where you save a new
  // display name while the initial load is still in flight and the Dashboard
  // silently reverts to the old name.
  const profileFetchSeq = useRef(0);
  // ---- Smart Coin (SC) currency ----
  // Wallet is persisted on profiles.smart_coins; daily payout and the
  // once-per-day fail penalty are tracked so each is awarded/deducted once/day.
  const [smartCoins, setSmartCoins] = useState(0);
// Lifetime Smart Coins ever EARNED (credits only), server-computed from the
// ledger by sc_earned_total(). Distinct from the balance above, which goes down
// when you spend. Migration v80.
const [scEarnedTotal, setScEarnedTotal] = useState(0);
  // DB-authoritative identity tier from get_my_identity() (migration v105).
  // null until the RPC answers (or if it is unavailable), in which case the
  // client engine is the fallback so the UI never shows a blank identity.
  const [serverIdentity, setServerIdentity] = useState(null);
  const [scLastPayout, setScLastPayout] = useState(null);   // ISO timestamptz
  const [scLastFailDate, setScLastFailDate] = useState(null); // YYYY-MM-DD
  const [scLedger, setScLedger] = useState([]);
  const [streakFreezeActive, setStreakFreezeActive] = useState(false);
  // SC economy constants live SERVER-SIDE (migration v31: _sc_apply + catalog):
  // daily faucet = 9, streak-break penalty = 5, quiz-fail penalty = 3,
  // power-ups = 8/5/12 (sc_product_catalog). The client mirrors only for display.
  const [paymentPurposes] = useState([]);
  const [subscriptionPlans, setSubscriptionPlans] = useState([]);
  const [transactions, setTransactions] = useState([]);
  const [auditLogs] = useState([]);
  // Passed-level completions per difficulty: { Easy: n, Moderate: n, Hard: n, ... }
  const [levelCompletions, setLevelCompletions] = useState({});

  const [learningAnalytics, setLearningAnalytics] = useState({
    weakTopics: [],
    weakConcepts: [],
    totalAttempts: 0,
    recommendedRevision: [],
    dailyChallenge: { id: null, question: '', answer: '', completed: false, lastDate: null }
  });
  const [quizHistory, setQuizHistory] = useState([]);

  // ---- Command Center Upgrade state (migration-v10) ----
  // Quota & difficulty & achievements
  // Per-course round quota (v13): { [courseKey]: { questions_used, rounds_completed,
  //   last_round_completed_at, window_expires_at, cooldown_remaining_seconds, is_ready } }
  const [courseQuota, setCourseQuota] = useState({});
  // FAIL-CLOSED availability tri-state for the course selector:
  //   'idle'    — no session/no fetch yet (rows not ready)
  //   'loading' — initial fetch in flight (rows transiently NOT selectable)
  //   'ok'      — an authoritative status map is loaded (selectability is decided
  //               ONLY from the server map, never from local state/clock)
  //   'error'   — the status fetch failed (rows stay NOT selectable + retry)
  // `courseQuotaAvailable` (derived, kept for consumers) is true ONLY in 'ok'.
  const [quotaFetchStatus, setQuotaFetchStatus] = useState('idle');
  const [difficultyProgress, setDifficultyProgress] = useState(null); // { [courseKey]: [...], __aggregate: [...] }
  const [userAchievements, setUserAchievements] = useState([]);
  // Today's daily goal state — driven by the Daily Challenge widget. Powers the
  // 'daily-goal' achievement and is reset with the rest on sign-out.
  const [dailyChallengeDone, setDailyChallengeDone] = useState(false);
  const markDailyChallengeDone = useCallback(() => setDailyChallengeDone(true), []);
  // Celebration toast for freshly-earned achievements: { emoji, title, subtitle, tone } | null.
  const [achievementToast, setAchievementToast] = useState(null);
  const dismissAchievementToast = useCallback(() => setAchievementToast(null), []);
  // ---- Achievement celebrations (full-screen, queued) ----
  // Public achievement DEFINITIONS (id/key/name/description/emoji/category/
  // narrator): read-only, cache-first, never user-scoped.
  const [achievementCatalog, setAchievementCatalog] = useState([]);
  // `activeCelebration` is the payload currently on screen; further items wait
  // in celebrationQueueRef (presented ONE AT A TIME, never simultaneously).
  // Presentation state only — the server (evaluate_achievements) is the sole
  // authority on what was actually earned. Cleared on sign-out/user switch.
  const [activeCelebration, setActiveCelebration] = useState(null);
  const celebrationQueueRef = useRef([]);
  const celebrationActiveRef = useRef(false);
  // Keys already shown on THIS device for the current user (localStorage-
  // backed, see achievementEngine). Belt-and-braces on top of the server's
  // insert-once dedup: a repeated fresh payload is never celebrated twice.
  const presentedCelebrationRef = useRef(new Set());
  // Flashcards are ADMIN-GRANTED (not premium). Server-authoritative flag.
  const [flashcardAccess, setFlashcardAccess] = useState(false);
  // Session / device mapping (v14): 'soft' (default) or 'strict'. Always tracks
  // the current device and records active devices for remote per-device revoke.
  const [sessionMode, setSessionMode] = useState('soft');
  const [activeDevices, setActiveDevices] = useState([]);
  // Smart Coins are UNLOCKED and fully server-authoritative (migration v31):
  // every mutation goes through SECURITY DEFINER RPCs that enforce the rules
  // (daily cap, fixed penalties, catalog-priced power-ups), never a raw
  // profiles.update/ledger insert from the client. `SC_FEATURE_LOCKED` is kept
  // in the provider for legacy UI branches and is always false here.
  const SC_FEATURE_LOCKED = false;

  // ---- Achievement celebrations (declared early: the sign-out effect below
  // and syncAchievements further down both depend on these) ----
  // Load the public achievement DEFINITIONS (id/key/name/description/emoji/
  // category/narrator) cache-first. Never user-scoped: same rows for everyone,
  // used only to enrich server-issued unlocks with description + rarity.
  const fetchAchievementCatalog = useCallback(async () => {
    if (!supabase) return [];
    try {
      const rows = await getCacheFirst('static:achievements', async () => {
        const { data, error } = await supabase
          .from('achievements')
          .select('id, key, name, description, emoji, category, narrator')
          .order('id');
        if (error) throw error;
        return data || [];
      }, { ttlMs: cacheTtl.STATIC });
      const list = rows || [];
      setAchievementCatalog(list);
      return list;
    } catch (err) {
      console.warn('Achievement definitions fetch skipped:', err.message);
      return [];
    }
    // `supabase` is a module import (stable) — not a hook dependency.
  }, []);

  // ---- Celebration queue (ONE full-screen celebration at a time) ----
  // `enqueueCelebrations` appends payloads and activates the first one if idle;
  // `dismissCelebration` advances to the next queued item. Pure presentation —
  // nothing here can award anything (the server already decided).
  const enqueueCelebrations = useCallback((payloads = []) => {
    const list = (payloads || []).filter(Boolean);
    if (!list.length) return;
    celebrationQueueRef.current = [...celebrationQueueRef.current, ...list];
    if (!celebrationActiveRef.current) {
      const [next, ...rest] = celebrationQueueRef.current;
      celebrationQueueRef.current = rest;
      celebrationActiveRef.current = true;
      setActiveCelebration(next);
    }
  }, []);

  const dismissCelebration = useCallback(() => {
    const [next, ...rest] = celebrationQueueRef.current;
    celebrationQueueRef.current = rest;
    if (next) {
      setActiveCelebration(next); // stays active — swap in place
    } else {
      celebrationActiveRef.current = false;
      setActiveCelebration(null);
    }
  }, []);

  // Drop any in-flight celebration state (sign-out / user switch) so a
  // different account can never inherit another user's celebration.
  const resetCelebrations = useCallback(() => {
    celebrationQueueRef.current = [];
    celebrationActiveRef.current = false;
    setActiveCelebration(null);
    presentedCelebrationRef.current = new Set();
  }, []);

  // Presented-keys store is per-user: reload whenever the identity changes.
  const activeUserId = session?.user?.id || null;
  useEffect(() => {
    presentedCelebrationRef.current = activeUserId
      ? readPresentedKeys(activeUserId)
      : new Set();
    if (!activeUserId) resetCelebrations();
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, [activeUserId]);

  // Dark mode must be applied to <html> for Tailwind's class strategy to work.
  useEffect(() => {
    document.documentElement.classList.toggle('dark', darkMode);
  }, [darkMode]);

  // Register the push service worker ONCE at app mount (idempotent). Doing it
  // here — not only inside the room — lets notifications arrive even when the
  // user never opens the Anonymous room. Fails soft on unsupported browsers.
  useEffect(() => {
    let cancelled = false;
    (async () => {
      try {
        const { registerServiceWorker } = await import('../utils/push');
        if (!cancelled) await registerServiceWorker();
      } catch {
        // push is optional — never surface an error
      }
    })();
    return () => { cancelled = true; };
  }, []);

  // After a VAPID rotation an existing browser subscription is bound to the old
  // key and every send is rejected. Repair it silently once the user is signed
  // in; never prompts and never touches users who have not opted in.
  useEffect(() => {
    if (!session) return undefined;
    let cancelled = false;
    (async () => {
      try {
        const { syncPushSubscription } = await import('../utils/push');
        if (!cancelled) await syncPushSubscription(session);
      } catch {
        // push is optional — never surface an error
      }
    })();
    return () => { cancelled = true; };
  }, [session]);

  const fetchUserData = useCallback(async () => {
    if (!supabase || !session) return;
    // Claim a ticket. If a newer fetch starts while this one is awaiting, this
    // one is stale and must not write - see profileFetchSeq above.
    const ticket = ++profileFetchSeq.current;
    try {
      const userId = session.user.id;
      let { data: profile, error: profileError } = await supabase.from('profiles').select('*').eq('id', userId).single();
      if (profileError) console.error('Profile load failed:', profileError.message);

      // Safety net: if the DB trigger missed (fresh user, upsert race, manual
      // signup), create the profile here with the same fields the trigger uses.
      // 23505 = the trigger won the race, so just re-fetch the existing row.
      if (!profile) {
        const meta = session.user.user_metadata || {};
        const { error: createError } = await supabase
          .from('profiles')
          .insert({
            id: userId,
            full_name: meta.full_name || '',
            email: session.user.email || '',
            phone: meta.phone || '',
            level: meta.nursing_year || '',
            milestone: 'Auxibaby 👶',
            is_activated: false,
            role: 'student'
          });
        if (!createError || createError?.code === '23505') {
          const { data: fresh } = await supabase.from('profiles').select('*').eq('id', userId).single();
          profile = fresh || null;
        } else {
          console.warn('Profile creation failed — user should retry later:', createError?.message);
        }
      }

      const { data: subscription } = await supabase.from('subscriptions').select('*').eq('user_id', userId).order('created_at', { ascending: false }).limit(1).maybeSingle();

      let subStatus = 'none';
      if (subscription) {
        const now = new Date();
        if (new Date(subscription.expires_at) > now) subStatus = 'active';
        else if (new Date(subscription.grace_until) > now) subStatus = 'grace';
        else subStatus = 'expired';
      }

      if (profile) {
        // A newer fetch (or a sign-out) landed while this one was awaiting.
        // Writing now would resurrect a stale profile over the current one.
        if (ticket !== profileFetchSeq.current) return;
        const role = profile.role || 'student';
        setUserProfile({
          fullName: profile.full_name || '',
          identityName: profile.identity_name || '',
          email: profile.email || '',
          phone: profile.phone || '',
          department: profile.department || '',
          level: profile.level || '',
          matricNumber: profile.matric_number || '',
          isActivated: !!profile.is_activated || role === 'super_admin' || role === 'admin',
          isAdmin: role === 'super_admin' || role === 'admin',
          role: role,
          subscriptionStatus: subStatus,
          subscriptionExpiry: subscription?.expires_at || null,
          graceUntil: subscription?.grace_until || null
        });
        setProfileLoaded(true);

        setStudyStats(prev => ({
          ...prev,
          streak: profile.streak || 0,
          cardsStudied: profile.cards_studied || 0,
          quizStreak: profile.quiz_streak || 0,
          maxQuizStreak: profile.max_quiz_streak || 0,
          milestone: profile.milestone || 'Auxibaby 👶',
          lastStudyDate: profile.last_active_date || null
        }));

        setSmartCoins(Number(profile.smart_coins) || 0);
        setScLastPayout(profile.sc_last_payout || null);
        setScLastFailDate(profile.sc_last_fail_date || null);
      }

      // Smart coin ledger history (recent, for wallet/history UI).
      const { data: ledger } = await supabase.from('smart_coin_ledger')
        .select('id, amount, balance_after, reason, created_at')
        .eq('user_id', userId)
        .order('created_at', { ascending: false })
        .limit(30);
      if (ledger) setScLedger(ledger);

      // Claim the daily SC grant for activated accounts (idempotent per day).
      await claimDailySC();

      // Learning analytics (weak topics)
      const { data: analytics } = await supabase.from('learning_analytics').select('*').eq('user_id', userId).maybeSingle();
      if (analytics) {
         setLearningAnalytics(prev => ({ ...prev, weakTopics: analytics.weak_topics || [], weakConcepts: analytics.weak_concepts || [], totalAttempts: analytics.total_attempts || 0 }));
      }

      // Weakness Challenge milestone — all-time question-attempt count
      const { count } = await supabase
        .from('question_attempts')
        .select('*', { count: 'exact', head: true })
        .eq('user_id', userId);
      if (typeof count === 'number') {
        setLearningAnalytics(prev => ({ ...prev, totalAttempts: count }));
      }
      computeWeakConcepts(userId);

      // SRS progress for bundled cards — deferred to idle. The Flashcards
      // feature is admin-gated (HIGHLY CLASSIFIED) and its dataset is never
      // needed at shell load, so this query must not block first render.
      scheduleIdle(async () => {
        const { data: userCards } = await supabase.from('user_flashcards').select('*').eq('user_id', userId);
        if (userCards && userCards.length > 0) {
          setFlashcards(prev => {
            const userCardMap = new Map(userCards.map(c => [c.flashcard_id, c]));
            return prev.map(c => {
              if (userCardMap.has(c.id)) {
                const uc = userCardMap.get(c.id);
                return { ...c, srs: { reps: uc.reps, interval: uc.interval, efactor: uc.efactor, nextReview: uc.next_review }};
              }
              return c;
            });
          });
        }
      });

      // Exams
      const { data: userExams } = await supabase.from('exams').select('*').eq('user_id', userId);
      if (userExams) {
         setExams(userExams.map(mapExamFromDb));
      }

      // Level completions (for difficulty unlocking)
      refreshLevelCompletions(userId);
      fetchQuizHistory(userId);
    } catch (e) {
      console.error("Fetch data error:", e);
    }
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, [session]);

  const fetchQuizHistory = async (userId) => {
    if (!supabase) return;
    const uid = userId || session?.user?.id;
    if (!uid) return;
    const since = new Date(Date.now() - 90 * 24 * 60 * 60 * 1000).toISOString();
    const { data } = await supabase
      .from('quiz_results')
      .select('subject, score, total, passed, difficulty, duration_seconds, created_at')
      .eq('user_id', uid)
      .gte('created_at', since)
      .order('created_at', { ascending: false });
    setQuizHistory(data || []);
  };

  const refreshLevelCompletions = async (userId) => {
    if (!supabase) return;
    const uid = userId || session?.user?.id;
    if (!uid) return;
    const { data } = await supabase
      .from('user_quiz_progress')
      .select('level_key, difficulty')
      .eq('user_id', uid)
      .eq('passed', true);
    const counts = {};
    (data || []).forEach(row => {
      counts[row.difficulty] = (counts[row.difficulty] || 0) + 1;
    });
    setLevelCompletions(counts);
  };

  // Load custom flashcards: global (admin) cards visible to everyone,
  // personal cards only for their owner. DEFERRED to idle — the Flashcards
  // feature is admin-gated (HIGHLY CLASSIFIED) so this dataset is never needed
  // for the primary shell render and must not compete with first paint.
  useEffect(() => {
    if (!supabase) return;
    let cancelled = false;
    const handle = scheduleIdle(async () => {
      let query = supabase.from('custom_flashcards').select('*');
      if (session?.user?.id) {
        query = query.or(`user_id.is.null,user_id.eq.${session.user.id}`);
      } else {
        query = query.is('user_id', null);
      }
      const { data, error } = await query.order('created_at', { ascending: false }).limit(500);
      if (error || cancelled || !data) return;
      const mapped = data.map(mapCustomCardFromDb);
      setFlashcards(prev => {
        const withoutCustom = prev.filter(c => !String(c.id).startsWith('db_'));
        return [...withoutCustom, ...mapped];
      });
    });
    return () => { cancelled = true; cancelIdle(handle); };
  }, [session]);

  // ---------- Exam CRUD (write-through) ----------
  const mapExamToDb = (data) => ({
    title: data.title,
    date: data.date,
    time: data.time || '',
    venue: data.venue || '',
    lecturer: data.lecturer || '',
    type: data.type || 'Written',
    priority: data.priority || 'Medium',
    notes: data.notes || '',
    study_materials: data.studyMaterials || '',
    reminders: data.reminders || ['1 day before'],
    topics: data.topics || [],
    readiness: data.readiness ?? 0,
    subject: data.subject || ''
  });

  const mapExamFromDb = (row) => ({
    id: row.id,
    title: row.title,
    date: row.date,
    time: row.time || '',
    venue: row.venue || '',
    lecturer: row.lecturer || '',
    type: row.type || 'Written',
    priority: row.priority || 'Medium',
    notes: row.notes || '',
    studyMaterials: row.study_materials || '',
    reminders: row.reminders || ['1 day before'],
    topics: row.topics || [],
    readiness: row.readiness || 0,
    subject: row.subject || ''
  });

  const addExam = async (data) => {
    if (supabase && session) {
      const { data: row, error } = await supabase
        .from('exams')
        .insert({ ...mapExamToDb(data), user_id: session.user.id })
        .select()
        .single();
      if (error) {
        console.error('Exam save failed:', error.message);
        setExams(prev => [...prev, { ...data, id: `local_${Date.now()}` }]);
        return;
      }
      setExams(prev => [...prev, mapExamFromDb(row)]);
    } else {
      setExams(prev => [...prev, { ...data, id: `local_${Date.now()}` }]);
    }
  };

  const updateExam = async (id, data) => {
    setExams(prev => prev.map(e => (e.id === id ? { ...data, id } : e)));
    if (supabase && session && !String(id).startsWith('local_')) {
      const { error } = await supabase
        .from('exams')
        .update(mapExamToDb(data))
        .eq('id', id)
        .eq('user_id', session.user.id);
      if (error) console.error('Exam update failed:', error.message);
    }
  };

  const deleteExam = async (id) => {
    setExams(prev => prev.filter(e => e.id !== id));
    if (supabase && session && !String(id).startsWith('local_')) {
      const { error } = await supabase
        .from('exams')
        .delete()
        .eq('id', id)
        .eq('user_id', session.user.id);
      if (error) console.error('Exam delete failed:', error.message);
    }
  };

  // ============ SMART COIN (SC) ============
  const scTodayStr = useCallback(() => {
    const d = new Date();
    return `${d.getFullYear()}-${String(d.getMonth() + 1).padStart(2, '0')}-${String(d.getDate()).padStart(2, '0')}`;
  }, []);

  const scIsToday = useCallback((isoOrDate) => {
    if (!isoOrDate) return false;
    const d = new Date(isoOrDate);
    if (isNaN(d.getTime())) return String(isoOrDate) === scTodayStr();
    return scTodayStr() === `${d.getFullYear()}-${String(d.getMonth() + 1).padStart(2, '0')}-${String(d.getDate()).padStart(2, '0')}`;
  }, [scTodayStr]);

  // All Smart Coin mutations are SERVER-AUTHORITATIVE (migration v31): the
  // client only *asks* the server (via SECURITY DEFINER RPCs) and the server
  // decides the amount, cadence and validity. The client NEVER writes
  // profiles.smart_coins or smart_coin_ledger directly any more.
  // Every RPC below fails SOFT when the migration hasn't been applied yet —
  // it returns the current balance and nothing else changes.

  // Daily 9 SC faucet — activated accounts only, once per calendar day.
  const claimDailySC = useCallback(async () => {
    if (!session) return smartCoins;
    if (!userProfile.isActivated) return smartCoins;
    if (scIsToday(scLastPayout)) return smartCoins; // already granted today
    try {
      const { data, error } = await supabase.rpc('sc_claim_daily');
      if (error || !data?.ok) return smartCoins;
      const bal = Number(data.balanceAfter ?? data.balance ?? smartCoins);
      setSmartCoins(bal);
      setScLastPayout(new Date().toISOString());
      return bal;
    } catch (err) {
      console.warn('Daily SC claim failed:', err?.message);
      return smartCoins;
    }
  }, [session, userProfile.isActivated, scIsToday, scLastPayout, smartCoins]);

  // Buy a server-priced power-up by its catalog key. The server computes the
  // amount from sc_product_catalog — the client can never pay less (or spend a
  // negative amount). Amounts (8/5/12) are mirrored in QuizPlayer for display.
  const spendSC = useCallback(async (productKey, refId = null) => {
    if (!session) return smartCoins;
    try {
      const { data, error } = await supabase.rpc('sc_spend', {
        p_product_key: productKey,
        p_ref_type: refId ? 'quiz' : null,
        p_ref_id: refId ? String(refId) : null
      });
      if (error || !data?.ok) {
        console.warn('SC spend failed:', error?.message || data?.error);
        return smartCoins;
      }
      const bal = Number(data.balanceAfter ?? data.balance ?? smartCoins);
      if (!Number.isNaN(bal)) setSmartCoins(bal);
      return bal;
    } catch (err) {
      console.warn('SC spend failed:', err?.message);
      return smartCoins;
    }
  }, [session, smartCoins]);

  // -5 SC when the daily activity streak is broken (gap of >= 1 day).
  // An active streak-freeze consumes itself instead, waiving the penalty — and
  // that decision is reported to the server (p_freeze_used) so the server can
  // keep its own tally once a durable freeze ledger lands.
  const recordStreakBreak = useCallback(async () => {
    if (!session) return;
    if (streakFreezeActive) {
      setStreakFreezeActive(false);
      return; // freeze absorbed the break — no SC lost
    }
    try {
      const { data, error } = await supabase.rpc('sc_record_streak_break', {
        p_freeze_used: false
      });
      if (error) console.warn('SC streak penalty failed:', error.message);
      else if (data?.ok && data.balanceAfter != null) setSmartCoins(Number(data.balanceAfter));
    } catch (err) {
      console.warn('SC streak penalty failed:', err?.message);
    }
  }, [session, streakFreezeActive]);

  // -3 SC on a failed quiz, but only once per day (fair + keeps SC rare).
  const recordQuizFailPenalty = useCallback(async (refId = null) => {
    if (!session) return;
    if (scIsToday(scLastFailDate)) return; // already penalized today
    try {
      const { data, error } = await supabase.rpc('sc_record_fail_penalty', {
        p_ref_type: refId ? 'quiz' : null,
        p_ref_id: refId ? String(refId) : null
      });
      if (error) {
        console.warn('SC fail penalty failed:', error.message);
        return;
      }
      setScLastFailDate(scTodayStr());
      if (data?.ok && data.balanceAfter != null) setSmartCoins(Number(data.balanceAfter));
    } catch (err) {
      console.warn('SC fail penalty failed:', err?.message);
    }
  }, [session, scIsToday, scLastFailDate, scTodayStr]);

  // Advance the member's per-group quiz streak via the group member RPC.
  // Only meaningful when a quiz is launched from a study group.
  // Server-finalized duel settlement (migration v33): the client reports the
  // duel outcome and the SERVER validates stake/mode, moves SC atomically via
  // _sc_apply, maintains competitive_stats, and writes the duels history row —
  // clients can no longer mint SC by self-reporting wins or editing `duels`.
  // Idempotent on p_client_request_id. Returns the server result (delta,
  // balanceAfter, replayed) or null on failure (client shows outcome, no coins).
  const finalizeDuel = useCallback(async ({ mode, opponentId, stake, won, clientRequestId }) => {
    if (!session) return null;
    try {
      const { data, error } = await supabase.rpc('finalize_duel', {
        p_mode: mode,
        p_opponent_id: opponentId || null,
        p_stake: Number(stake) || 0,
        p_won: !!won,
        p_client_request_id: clientRequestId || null,
      });
      if (error || !data?.ok) {
        console.warn('Duel finalize failed:', error?.message || data?.error);
        return null;
      }
      const bal = Number(data.balanceAfter ?? data.balance ?? smartCoins);
      if (!Number.isNaN(bal)) setSmartCoins(bal);
      return data;
    } catch (err) {
      console.warn('Duel finalize failed:', err?.message);
      return null;
    }
  }, [session, smartCoins]);

  // ==========================================================================
  // 1v1 ARENA (migrations v63 + v64) — ONE blitz format for humans AND bots,
  // with a two-sided escrow economy and a full match lifecycle.
  //
  // These replaced the v38/v58/v60 wrappers. Sudden death is gone from 1v1: the
  // legacy `create_competitive_match` / `submit_competitive_answer` /
  // `complete_competitive_match` trio has NO client wrapper any more, so the
  // old Triple-Threat screen could only ever have thrown and settled nothing.
  // Every call goes to a SECURITY DEFINER RPC: the server owns the board, the
  // grading, the wager and the verdict. The client never sends a score, a
  // winner, or a payout.
  // ==========================================================================
  const arenaRpc = useCallback(async (fn, params = {}) => {
    if (!session) return null;
    try {
      const { data, error } = await supabase.rpc(fn, params);
      if (error) {
        const code = error?.code || 'RPC_ERROR';
        const isMissingFn = code === 'PGRST202' || /function .* does not exist|could not find the function/i.test(error?.message || '');
        console.warn(`Arena ${fn} failed:`, error?.message || code);
        return { ok: false, error: isMissingFn ? 'PGRST202' : code, message: error?.message || '' };
      }
      if (!data?.ok) {
        console.warn(`Arena ${fn} failed:`, data?.error);
        return data || null;
      }
      return data;
    } catch (err) {
      console.warn(`Arena ${fn} failed:`, err?.message);
      return { ok: false, error: 'NETWORK_OR_RPC', message: err?.message || '' };
    }
  }, [session]);

  // Authoritative balance straight from the wallet column. This is the fallback
  // the arena needs: a LOSS releases 0 coins, so a settlement that only reports
  // the release leaves the header showing the pre-match number ("my history says
  // -2 SC but my wallet never moved").
  const refreshSmartCoins = useCallback(async () => {
    if (!session?.user?.id) return null;
    try {
      const { data, error } = await supabase
        .from('profiles').select('smart_coins').eq('id', session.user.id).maybeSingle();
      if (error || data?.smart_coins == null) return null;
      const bal = Number(data.smart_coins) || 0;
      setSmartCoins(bal);
      // Lifetime earned moves independently of the balance, so it needs its own
      // read. Fail-soft: the identity tiers just fall back to 0 rather than
      // breaking the card.
      try {
        const earned = await supabase.rpc('sc_earned_total', { p_user: session.user.id });
        if (!earned.error && earned.data != null) setScEarnedTotal(Number(earned.data) || 0);
      } catch { /* leave the previous value */ }
      return bal;
    } catch (err) {
      console.warn('Smart Coins refresh failed:', err?.message);
      return null;
    }
  }, [session]);

  // Every arena call now carries the post-transaction balance (v64), so the SC
  // pill tracks the escrow debit at match start AND the release at the end. The
  // breakdown row is the older shape and the profile read is the last resort.
  const syncArenaBalance = useCallback((result) => {
    if (!result) return;
    const me = session?.user?.id;
    const rows = Array.isArray(result?.breakdown) ? result.breakdown : [];
    const row = rows.find((r) => r?.playerId && r.playerId === me);
    const candidate = result.balance ?? row?.balance ?? null;
    if (candidate != null && Number.isFinite(Number(candidate))) {
      setSmartCoins(Number(candidate));
      return;
    }
    refreshSmartCoins();
  }, [session, refreshSmartCoins]);

  // `practice` is the free tutor duel: no escrow, no history row, no stats.
  const arenaCreateMatch = useCallback(async ({ stake, opponentId = null, bot = null, practice = false, course = null }) => {
    const res = await arenaRpc('arena_create_match', buildCreateMatchArgs(
      { stake, opponentId, bot, practice },
      course,
      import.meta.env.VITE_ARENA_COURSE_RPC === '1'
    ));
    syncArenaBalance(res);
    return res;
  }, [arenaRpc, syncArenaBalance]);

  // Guards against reconciliation loops: once we are reconciling a given match
  // after a MATCH_NOT_WAITING, never re-enter arena_ready for it.
  const arenaReconciling = useRef(new Set());

  const arenaStart = useCallback((matchId) =>
    arenaRpc('arena_start', { p_match_id: matchId }), [arenaRpc]);

  const arenaAnswer = useCallback(({ matchId, questionIndex, selected, skipped = false }) =>
    arenaRpc('arena_answer', {
      p_match_id: matchId,
      p_question_index: Number(questionIndex) || 0,
      p_selected: skipped ? null : (selected ?? null),
      p_skipped: !!skipped,
    }), [arenaRpc]);

  const arenaHeartbeat = useCallback(async (matchId) => {
    const res = await arenaRpc('arena_heartbeat', { p_match_id: matchId });
    // The heartbeat carries the balance, so the pill cannot drift mid-match.
    if (res?.balance != null) setSmartCoins(Number(res.balance));
    return res;
  }, [arenaRpc]);

  const arenaForfeit = useCallback(async (matchId) => {
    const res = await arenaRpc('arena_forfeit', { p_match_id: matchId });
    syncArenaBalance(res);
    return res;
  }, [arenaRpc, syncArenaBalance]);

  const arenaCancel = useCallback(async (matchId) => {
    const res = await arenaRpc('arena_cancel', { p_match_id: matchId });
    syncArenaBalance(res);
    return res;
  }, [arenaRpc, syncArenaBalance]);

  const arenaSettle = useCallback(async (matchId) => {
    const res = await arenaRpc('arena_settle', { p_match_id: matchId });
    syncArenaBalance(res);
    return res;
  }, [arenaRpc, syncArenaBalance]);

  const arenaState = useCallback((matchId) =>
    arenaRpc('arena_state', { p_match_id: matchId }), [arenaRpc]);

  const arenaOutcome = useCallback((matchId) =>
    arenaRpc('arena_outcome', { p_match_id: matchId }), [arenaRpc]);

  // Personal Flow rhythm (migration v104). Per-player and server-authoritative:
  // the state, the pace and the elapsed Flow time all come back from the RPC.
  // `clientRequestId` makes a double tap a replay instead of a second event.
  const arenaFlow = useCallback((matchId, active, pace = null, clientRequestId = null) =>
    arenaRpc('arena_flow', {
      p_match_id: matchId,
      p_active: !!active,
      p_pace: pace,
      p_client_request_id: clientRequestId,
    }), [arenaRpc]);

  // Declare readiness for a match. The server is authoritative: MATCH_NOT_WAITING
  // means the match has already advanced out of waiting/ready (started,
  // completed, abandoned, or a duplicate/stale readiness request). Never force
  // the transition — reconcile against the authoritative arena_state snapshot
  // instead, without sending another readiness mutation.
  const arenaReady = useCallback(async (matchId) => {
    const ready = await arenaRpc('arena_ready', { p_match_id: matchId });
    if (ready?.error === 'MATCH_NOT_WAITING' && !arenaReconciling.current.has(matchId)) {
      arenaReconciling.current.add(matchId);
      try {
        const st = await arenaState(matchId);
        if (st?.ok) {
          syncArenaBalance(st);
          return { ok: true, reconciled: true, status: st.status, canStart: false, state: st };
        }
      } catch { /* fall through to stale */ }
      arenaReconciling.current.delete(matchId);
      return { ok: false, error: 'MATCH_STALE', reconciled: false };
    }
    arenaReconciling.current.delete(matchId);
    return ready;
  }, [arenaRpc, arenaState, syncArenaBalance]);

  const arenaEnqueue = useCallback(async ({ stake, course = null }) => {
    const res = await arenaRpc('arena_enqueue', buildEnqueueArgs(
      { stake },
      course,
      import.meta.env.VITE_ARENA_COURSE_RPC === '1'
    ));
    syncArenaBalance(res);
    return res;
  }, [arenaRpc, syncArenaBalance]);

  const arenaLeaveQueue = useCallback(() =>
    arenaRpc('arena_leave_queue', {}), [arenaRpc]);

// ---- invites (migration v78) -------------------------------------------
// Consent comes BEFORE escrow: sending an invite moves nothing, and the stakes
// are only held when the recipient accepts (server-side, inside
// arena_invite_respond, which then builds the match through the same canonical
// arena_create_match a direct challenge uses).
//
// The stake default is 2, matching ARENA_STAKE on the client and the server's
// own default. It used to be 0 here, which silently disagreed with the SQL
// default and with every caller.
const arenaCourses = useCallback(() => arenaRpc('arena_courses', {}), [arenaRpc]);
const arenaHistory = useCallback((limit = 10) => arenaRpc('arena_history', { p_limit: Number(limit) || 10 }), [arenaRpc]);
const arenaInvite = useCallback(async ({ userId, stake = 2, course = null }) => {
  const flagOn = import.meta.env.VITE_ARENA_COURSE_RPC === '1';
  const res = await arenaRpc('arena_invite', buildInviteArgs({ userId, stake }, course, flagOn));
  if (flagOn && course && res?.error === 'PGRST202') {
    return arenaRpc('arena_invite', buildInviteArgs({ userId, stake }, null, false));
  }
  return res;
}, [arenaRpc]);

const arenaInvites = useCallback(async () => {
  const res = await arenaRpc('arena_invites_list', {});
  return {
    incoming: Array.isArray(res?.incoming) ? res.incoming : [],
    outgoing: Array.isArray(res?.outgoing) ? res.outgoing : [],
    // migration-v84: invitations I SENT that were accepted and whose match I
    // have not yet joined. This is the handoff that was missing entirely —
    // before v84 the inviter could never learn their challenge was accepted.
    ready: Array.isArray(res?.ready) ? res.ready : [],
    windowSeconds: Number(res?.windowSeconds) || 600,
  };
}, [arenaRpc]);

// The inviter acknowledging an accepted challenge. Marks it joined so `ready`
// stops offering it, and hands back the matchId to verify through arena_state.
const arenaInviteReady = useCallback(async ({ inviteId }) =>
  arenaRpc('arena_invite_ready', { p_invite_id: inviteId }),
[arenaRpc]);

// Global Ranking eligibility. Returns canChallenge plus the REFUSAL REASON per
// row, so a dead button can say why ("Busy", "Low coins") instead of lying.
const arenaChallengeTargets = useCallback(async ({ limit = 100, offset = 0 } = {}) => {
  const res = await arenaRpc('arena_challenge_targets', {
    p_limit: Number(limit) || 100,
    p_offset: Number(offset) || 0,
  });
  return {
    players: Array.isArray(res?.players) ? res.players : [],
    stake: Number(res?.stake) || 2,
    totalPlayers: Number(res?.totalPlayers) || 0,
    callerBlocked: res?.callerBlocked || null,
    callerReason: res?.callerReason || res?.callerBlocked || null,
  };
}, [arenaRpc]);

// Eligibility for ids that are NOT in the first targets page: search results
// and leaderboard pages beyond PAGE_SIZE. Same gate and same reason codes as
// arena_challenge_targets, resolved for just the rows about to render.
const arenaChallengeStatus = useCallback(async (userIds = []) => {
  const ids = [...new Set((Array.isArray(userIds) ? userIds : []).filter(Boolean))].slice(0, 200);
  if (!ids.length) {
    return { players: [], stake: 2, callerBlocked: null, callerReason: null };
  }
  const res = await arenaRpc('arena_challenge_status', { p_user_ids: ids });
  return {
    players: Array.isArray(res?.players) ? res.players : [],
    stake: Number(res?.stake) || 2,
    callerBlocked: res?.callerBlocked || null,
    callerReason: res?.callerReason || res?.callerBlocked || null,
  };
}, [arenaRpc]);

  // Accept returns the create result (matchId, questions, balance), so the
  // caller can adopt the match without a second round trip. Decline returns
  // just the acknowledgement.
  const arenaInviteRespond = useCallback(async ({ inviteId, accept }) => {
    const res = await arenaRpc('arena_invite_respond',
      { p_invite_id: inviteId, p_accept: !!accept });
    if (accept) syncArenaBalance(res);
    return res;
  }, [arenaRpc, syncArenaBalance]);

  const arenaInviteCancel = useCallback(async ({ inviteId }) =>
    arenaRpc('arena_invite_cancel', { p_invite_id: inviteId }), [arenaRpc]);

  // The scholars list. v64 returns EVERY activated scholar with a derived
  // status (available / in_match / offline) plus `canChallenge`, rather than
  // only the people already sitting in the queue. Since migration-v106 the
  // status is display-only: an offline scholar is still challengeable (the
  // invite waits 10 minutes and nothing is escrowed until they accept), so
  // `reason` - not the presence dot - is what a disabled button should say.
  // `query` is the scholars search box (migration v75). It matches on
  // identity_name / full_name / the Scholar-xxxxxx handle, NEVER email.
  const arenaRoster = useCallback(async ({ stake = 0, query = '' } = {}) => {
    const trimmed = String(query || '').trim();
    const res = await arenaRpc('arena_roster', {
      p_stake: Number(stake) || 0,
      p_format: 'blitz',
      p_query: trimmed || null,
    });
    return {
      players: Array.isArray(res?.players) ? res.players : [],
      online: Number(res?.online) || 0,
      stake: Number(res?.stake) || 2,
      windowSeconds: Number(res?.windowSeconds) || 90,
      searching: res?.searching === true,
      query: res?.query || null,
      callerBlocked: res?.callerBlocked || null,
      callerReason: res?.callerReason || res?.callerBlocked || null,
    };
  }, [arenaRpc]);

  // Viral growth (migration v35): challenges / referrals / squads / party rooms
  // are ALL server-authoritative. The client only invokes SECURITY DEFINER RPCs
  // (no direct table writes for any of these). Every reward funnels through the
  // server's _sc_apply; helpers below sync smartCoins from the returned balance.
  const claimChallengeReward = useCallback(async (challengeKey) => {
    if (!session) return null;
    try {
      const { data, error } = await supabase.rpc('claim_challenge_reward', {
        p_challenge_key: challengeKey,
        p_client_request_id: (typeof crypto !== 'undefined' && crypto.randomUUID) ? crypto.randomUUID() : null,
      });
      if (error) {
        console.warn('Challenge claim failed:', error.message);
        return null;
      }
      if (data?.balance != null) setSmartCoins(Number(data.balance));
      return data; // { ok, status, reward?, balance? }
    } catch (err) {
      console.warn('Challenge claim failed:', err?.message);
      return null;
    }
  }, [session]);

  const getMyReferral = useCallback(async () => {
    if (!session) return null;
    try {
      const { data, error } = await supabase.rpc('get_my_referral');
      if (error) return null;
      return data; // { ok, code, referrerId?, referredCount? }
    } catch (err) {
      console.warn('Referral fetch failed:', err?.message);
      return null;
    }
  }, [session]);

  const applyReferral = useCallback(async (code) => {
    if (!session || !code) return null;
    try {
      const { data, error } = await supabase.rpc('apply_referral', { p_code: code });
      if (error) {
        console.warn('Referral apply failed:', error.message);
        return null;
      }
      if (data?.ok && data.balance != null) setSmartCoins(Number(data.balance));
      return data; // { ok, code, credited? }
    } catch (err) {
      console.warn('Referral apply failed:', err?.message);
      return null;
    }
  }, [session]);

  const createSquad = useCallback(async (name, code) => {
    if (!session) return null;
    try {
      const { data, error } = await supabase.rpc('create_squad', { p_name: name, p_code: code });
      if (error) {
        console.warn('Squad create failed:', error.message);
        return null;
      }
      return data; // { ok, squadId, squadCode?, status }
    } catch (err) {
      console.warn('Squad create failed:', err?.message);
      return null;
    }
  }, [session]);

  const joinSquad = useCallback(async (code) => {
    if (!session) return null;
    try {
      const { data, error } = await supabase.rpc('join_squad', { p_code: code });
      if (error) {
        console.warn('Squad join failed:', error.message);
        return null;
      }
      return data; // { ok, squadId, status }
    } catch (err) {
      console.warn('Squad join failed:', err?.message);
      return null;
    }
  }, [session]);

  const leaveSquad = useCallback(async () => {
    if (!session) return null;
    try {
      const { data, error } = await supabase.rpc('leave_squad');
      if (error) {
        console.warn('Squad leave failed:', error.message);
        return null;
      }
      return data; // { ok, status }
    } catch (err) {
      console.warn('Squad leave failed:', err?.message);
      return null;
    }
  }, [session]);

  const getMySquad = useCallback(async () => {
    if (!session) return null;
    try {
      const { data, error } = await supabase.rpc('get_my_squad');
      if (error) return null;
      return data; // { ok, squad?, status }
    } catch (err) {
      console.warn('Squad fetch failed:', err?.message);
      return null;
    }
  }, [session]);

  const claimSquadReward = useCallback(async () => {
    if (!session) return null;
    try {
      const { data, error } = await supabase.rpc('claim_squad_reward');
      if (error) {
        console.warn('Squad reward claim failed:', error.message);
        return null;
      }
      if (data?.ok && data.balance != null) setSmartCoins(Number(data.balance));
      return data; // { ok, reward?, balance? }
    } catch (err) {
      console.warn('Squad reward claim failed:', err?.message);
      return null;
    }
  }, [session]);

  const createRoom = useCallback(async (title) => {
    if (!session) return null;
    try {
      const { data, error } = await supabase.rpc('create_room', { p_title: title || null });
      if (error) return null;
      return data; // { ok, roomId, roomCode, status }
    } catch (err) {
      console.warn('Room create failed:', err?.message);
      return null;
    }
  }, [session]);

  const joinRoom = useCallback(async (code) => {
    if (!session) return null;
    try {
      const { data, error } = await supabase.rpc('join_room', { p_code: code });
      if (error) return null;
      return data; // { ok, roomId, status }
    } catch (err) {
      console.warn('Room join failed:', err?.message);
      return null;
    }
  }, [session]);

  const leaveRoom = useCallback(async () => {
    if (!session) return null;
    try {
      const { data, error } = await supabase.rpc('leave_room');
      if (error) return null;
      return data; // { ok, status }
    } catch (err) {
      console.warn('Room leave failed:', err?.message);
      return null;
    }
  }, [session]);

  const getActiveRooms = useCallback(async () => {
    if (!session) return [];
    try {
      const { data, error } = await supabase.rpc('get_active_rooms');
      if (error || !data?.ok) return [];
      return data.rooms || [];
    } catch (err) {
      console.warn('Rooms fetch failed:', err?.message);
      return [];
    }
  }, [session]);

  const getMyRoom = useCallback(async () => {
    if (!session) return null;
    try {
      const { data, error } = await supabase.rpc('get_my_room');
      if (error || !data?.ok) return null;
      return data.room || null;
    } catch (err) {
      console.warn('My room fetch failed:', err?.message);
      return null;
    }
  }, [session]);

  const bumpGroupQuizStreak = useCallback(async (groupId) => {
    if (!session || groupId == null || !supabase) return null;
    try {
      const { data, error } = await supabase
        .rpc('bump_group_quiz_streak', { p_group_id: Number(groupId), p_user_id: session.user.id });
      if (error) console.warn('Group streak bump failed:', error.message);
      return error ? null : data;
    } catch (err) {
      console.warn('Group streak bump failed:', err.message);
      return null;
    }
  }, [session]);

  // Global COMPETITIVE rank — SERVER-AUTHORITATIVE. Reads the deterministic
    // `competitive_rank_score` + row_number rank from get_my_player_rank
    // (migration v32), NOT any client-side leaderboard slice. Pre-v32
    // (player_score-only) responses are normalized onto the same shape so the
    // UI stays correct before/after the migration. Returns null on failure.
    const fetchGlobalRank = useCallback(async (sess) => {
      const s = sess || session;
      if (!s || !supabase) return null;
      try {
        const { data, error } = await supabase.rpc('get_my_player_rank', {
          p_user_id: s.user.id,
        });
        if (error) {
          console.warn('[rank] get_my_player_rank:', error.message);
          return null;
        }
        if (!data || data.ok === false) return null;
        const b = data.scoreBreakdown || {};
        return {
          // Competitive (v32) fields; legacy (v30) responses fall back so the
          // rank/points cells never break mid-upgrade.
          globalRank: data.competitiveRank ?? data.globalRank ?? null,
          playerScore: Number(data.competitiveScore ?? data.playerScore ?? 0) || 0,
          correctAnswers: Number(data.correctAnswers) || 0,
          totalAnswers: Number(data.totalAnswers) || 0,
          totalPlayers: Number(data.totalPlayers || data.totalDuelists) || 0,
          isCompetitive: data.competitiveRank != null,
          breakdown: {
            coin: Number(b.coin) || 0,
            duels: Number(b.duels ?? (Number(b.duels1) || 0) + (Number(b.duels3) || 0)) || 0,
            perf: Number(b.perf) || 0,
            wins: Number(b.wins) || 0,
            matches: Number(b.matches) || 0,
            achievements: Number(b.achievements) || 0,
          },
        };
      } catch (err) {
        console.warn('[rank] fetchGlobalRank:', err.message);
        return null;
      }
    }, [session]);

  // ---------- Streaks & study activity ----------
  const touchActivity = useCallback(async () => {
    const now = new Date();
    const todayStr = now.toDateString();
    const last = studyStats.lastStudyDate ? new Date(studyStats.lastStudyDate) : null;

    let nextStreak = studyStats.streak || 0;
    let brokeStreak = false;
    if (!last) {
      nextStreak = Math.max(1, nextStreak);
    } else if (last.toDateString() !== todayStr) {
      const yesterday = new Date(now);
      yesterday.setDate(now.getDate() - 1);
      const wasYesterday = last.toDateString() === yesterday.toDateString();
      nextStreak = wasYesterday ? nextStreak + 1 : 1;
      // Streak was broken if the last activity was more than one day ago.
      brokeStreak = !wasYesterday;
    } else {
      return; // already counted today
    }

    setStudyStats(prev => ({ ...prev, streak: nextStreak, lastStudyDate: now.toISOString() }));
    if (supabase && session) {
      await supabase
        .from('profiles')
        .update({ streak: nextStreak, last_active_date: now.toISOString() })
        .eq('id', session.user.id);
    }
    // Penalize a broken streak with -5 SC (study loss mechanic).
    if (brokeStreak && nextStreak === 1) {
      await recordStreakBreak();
    }
  }, [studyStats.streak, studyStats.lastStudyDate, session, recordStreakBreak]);

  const persistStats = useCallback(async (fields) => {
    if (!supabase || !session || !fields || Object.keys(fields).length === 0) return;
    const { error } = await supabase.from('profiles').update(fields).eq('id', session.user.id);
    if (error) console.warn('Stats save failed:', error.message);
  }, [session]);

  const updateQuizStats = (data) => {
    setStudyStats(prev => {
      const next = {
        ...prev,
        ...data,
        quizStreak: data.quizStreak !== undefined ? data.quizStreak : prev.quizStreak,
        maxQuizStreak: (data.quizStreak !== undefined ? data.quizStreak : prev.quizStreak) > prev.maxQuizStreak
          ? (data.quizStreak !== undefined ? data.quizStreak : prev.quizStreak)
          : prev.maxQuizStreak
      };
      // Persist quiz streak fields server-side.
      persistStats({
        quiz_streak: next.quizStreak,
        max_quiz_streak: next.maxQuizStreak,
        milestone: next.milestone
      });
      return next;
    });
  };

  const incrementCardsStudied = () => {
    setStudyStats(prev => {
      const next = { ...prev, cardsStudied: prev.cardsStudied + 1 };
      persistStats({ cards_studied: next.cardsStudied });
      return next;
    });
    touchActivity();
  };

  // ---------- Quiz results & progression ----------
  // score/total/passed are SERVER-AUTHORITATIVE when `serverResult` is present
  // (the batch-complete RPC already recorded quiz_results + player_score). The
  // client then only drives progress/streak/fail-penalty side effects from the
  // server's verdict; it never inserts its own quiz_results row in that path.
  const recordQuizResult = async ({ mode = 'standard', difficulty = 'Easy', subject = '', score = 0, total = 0, durationSeconds = 0, groupId = null, serverResult = null }) => {
    const authoritative = !!(serverResult && serverResult.resultId != null);
    const finalScore = authoritative ? (Number(serverResult.score) || 0) : (Number(score) || 0);
    const finalTotal = authoritative ? (Number(serverResult.total) || 0) : (Number(total) || 0);
    const computedPct = finalTotal > 0 ? Math.round((finalScore / finalTotal) * 100) : 0;
    const thresholds = { Easy: 50, Moderate: 60, Hard: 70, Expert: 75, Master: 80, Extreme: 85 };
    const finalPassed = authoritative ? !!serverResult.passed : (computedPct >= (thresholds[difficulty] ?? 60));

    // Local stats/milestone feedback
    updateQuizStats({});
    // SC performance reward is credited SERVER-SIDE inside the authoritative
    // award RPC (migration v31, apply_quiz_batch_score) — the client never
    // writes the wallet. The daily 9 SC faucet and the -3 SC fail penalty
    // remain separate server-enforced RPCs.

    if (!supabase || !session) return finalPassed;

    const levelKey = `${subject || 'Mixed Bank'}|${difficulty}`;

    let resultId = null;
    if (!authoritative) {
      // Pre-migration fallback: the server has not created the result row yet,
      // so the client writes history with the (client-computed) figures. Once
      // apply_quiz_batch_score exists, the server owns this row exclusively.
      const { data: resData, error: resError } = await supabase.from('quiz_results').insert({
        user_id: session.user.id,
        mode,
        difficulty,
        subject,
        score: finalScore,
        total: finalTotal,
        passed: finalPassed,
        duration_seconds: durationSeconds,
        group_id: groupId ?? null
      }).select('id').single();
      if (resError) console.error('Quiz result save failed:', resError.message);
      else resultId = resData?.id;
    } else {
      resultId = serverResult.resultId;
    }

    // -3 SC on failed quiz, capped at once per day.
    if (!finalPassed) {
      await recordQuizFailPenalty(resultId);
    }

    // SC performance reward is credited SERVER-SIDE inside the authoritative
    // award (apply_quiz_batch_score, migration v31) — never by the client.
    // The server returns the post-award wallet balance; sync it here so the
    // UI reflects the credit without a second query.
    if (authoritative && serverResult.scBalance != null) {
      setSmartCoins(Number(serverResult.scBalance));
    }

    // Per-group "unique streak": advancing a member's streak inside a study
    // group when they pass a quiz launched from that group (reset on a gap).
    if (finalPassed && groupId != null) {
      await bumpGroupQuizStreak(groupId);
    }

    // Upsert progression row for this level key
    const { error: progError } = await supabase.from('user_quiz_progress').upsert({
      user_id: session.user.id,
      level_key: levelKey,
      difficulty,
      score: finalScore,
      total: finalTotal,
      passed: finalPassed,
      best_score: computedPct,
      attempts: 1,
      completed_at: finalPassed ? new Date().toISOString() : null
    }, { onConflict: 'user_id,level_key' });
    // attempts/best_score need manual merge on conflict — do a follow-up read/update
    if (progError) {
      console.error('Progress save failed:', progError.message);
    } else {
      // merge attempts + best_score properly
      const { data: existing } = await supabase
        .from('user_quiz_progress')
        .select('attempts, best_score, passed')
        .match({ user_id: session.user.id, level_key: levelKey })
        .single();
      if (existing) {
        const shouldStayPassed = existing.passed || finalPassed;
        await supabase
          .from('user_quiz_progress')
          .update({
            attempts: (existing.attempts || 1),
            best_score: Math.max(existing.best_score || 0, computedPct),
            passed: shouldStayPassed
          })
          .match({ user_id: session.user.id, level_key: levelKey });
      }
      refreshLevelCompletions(session.user.id);
    }

    fetchQuizHistory(session.user.id);
    touchActivity();
    return finalPassed;
  };

  // Merge wrong answers into learning_analytics.weak_topics (top 10 by count)
  const recordWrongAnswers = async (wrongs) => {
    if (!wrongs || wrongs.length === 0) return;
    // Local merge for immediate dashboard feedback
    setLearningAnalytics(prev => {
      const merged = mergeWeakTopics(prev.weakTopics, wrongs);
      return { ...prev, weakTopics: merged };
    });

    if (!supabase || !session) return;
    const userId = session.user.id;
    const { data: existing } = await supabase
      .from('learning_analytics')
      .select('weak_topics')
      .eq('user_id', userId)
      .maybeSingle();

    const merged = mergeWeakTopics(existing?.weak_topics || [], wrongs);
    const { error } = await supabase
      .from('learning_analytics')
      .upsert({ user_id: userId, weak_topics: merged, updated_at: new Date().toISOString() }, { onConflict: 'user_id' });
    if (error) console.warn('Weak topics save failed:', error.message);
  };

  const mergeWeakTopics = (current, wrongs) => {
    const map = new Map();
    (current || []).forEach(t => {
      const key = `${t.name}|${t.subject}`;
      map.set(key, { name: t.name, subject: t.subject, count: Number(t.count) || 1 });
    });
    wrongs.forEach(w => {
      const name = w.name || w.topic || w.question?.slice(0, 40) || 'Unknown Topic';
      const subject = w.subject || 'General';
      const key = `${name}|${subject}`;
      map.set(key, { ...(map.get(key) || { name, subject, count: 0 }), count: ((map.get(key)?.count) || 0) + 1 });
    });
    return Array.from(map.values()).sort((a, b) => b.count - a.count).slice(0, 10);
  };

  // ---------- Weakness Challenge ----------
  // Weak concept = topic with accuracy < 60% across >= 2 attempts
  // (rolling 90-day window). Top 14 by accuracy drive "Fix My Weak
  // Areas". Persisted to learning_analytics.weak_concepts.
  const computeWeakConcepts = async (userId) => {
    if (!supabase || !userId) return;
    const since = new Date(Date.now() - 90 * 24 * 60 * 60 * 1000).toISOString();
    const { data, error } = await supabase
      .from('question_attempts')
      .select('topic, subject, correct')
      .eq('user_id', userId)
      .gte('created_at', since);
    if (error || !data) {
      if (error) console.warn('Weak concepts fetch failed:', error.message);
      return;
    }

    const groups = new Map();
    data.forEach(a => {
      const name = String(a.topic || 'General').trim() || 'General';
      const key = `${name}::${a.subject || 'General'}`;
      if (!groups.has(key)) {
        groups.set(key, { name, subject: a.subject || 'General', attempts: 0, correct: 0 });
      }
      const g = groups.get(key);
      g.attempts += 1;
      if (a.correct) g.correct += 1;
    });

    const weakConcepts = Array.from(groups.values())
      .filter(g => g.attempts >= 2)
      .map(g => ({ name: g.name, subject: g.subject, attempts: g.attempts, accuracy: +(g.correct / g.attempts).toFixed(3) }))
      .filter(g => g.accuracy < 0.6)
      .sort((a, b) => a.accuracy - b.accuracy || b.attempts - a.attempts)
      .slice(0, 14);

    const totalAttempts = data.length;
    setLearningAnalytics(prev => ({ ...prev, weakConcepts, totalAttempts }));

    const { error: upError } = await supabase
      .from('learning_analytics')
      .upsert({ user_id: userId, weak_concepts: weakConcepts, total_attempts: totalAttempts, updated_at: new Date().toISOString() }, { onConflict: 'user_id' });
    if (upError) console.warn('Weak concepts save failed:', upError.message);
  };

  // Log one row per answered quiz question (correct/wrong/timed-out) so the
  // weakness engine has per-topic accuracy data. Call after a quiz completes.
  const recordAttempts = async (answers) => {
    if (!answers || answers.length === 0) return;
    if (!supabase || !session?.user) return;
    const userId = session.user.id;

    setLearningAnalytics(prev => ({ ...prev, totalAttempts: (prev.totalAttempts || 0) + answers.length }));

    const rows = answers.map(a => ({
      user_id: userId,
      question_id: String(a.questionId ?? a.id ?? ''),
      question: String(a.question || '').slice(0, 2000),
      topic: (String(a.topic || '').trim() || 'General'),
      subject: a.subject || 'General',
      correct: !!a.correct,
      timed_out: !!a.timedOut,
      mode: a.mode || 'standard',
      difficulty: a.difficulty || ''
    }));

    const { error } = await supabase
      .from('question_attempts')
      .insert(rows);
    if (error) {
      console.warn('Attempt log failed:', error.message);
      // Roll back the optimistic count so the milestone stays accurate.
      setLearningAnalytics(prev => ({ ...prev, totalAttempts: Math.max(0, (prev.totalAttempts || 0) - answers.length) }));
      return;
    }
    await computeWeakConcepts(userId);
  };

  // One feedback vote per (user, question): 👍 = true / 👎 = false, with an
  // optional report reason. Upserts so a learner can change their rating.
  // Feeds admin quality monitoring of the question bank.
  const submitQuestionFeedback = useCallback(async ({ questionId: qid, rating, reason = '' }) => {
    if (!session || !supabase) return;
    const qId = String(qid == null ? '' : qid).trim();
    if (!qId) return;
    try {
      await supabase.from('question_feedback').upsert(
        {
          user_id: session.user.id,
          question_id: qId,
          rating: !!rating,
          reason: String(reason || '').slice(0, 500),
          created_at: new Date().toISOString()
        },
        { onConflict: 'user_id,question_id' }
      );
    } catch (err) {
      // The table may not exist yet on environments where migration-v7 hasn't
      // been applied; never let a feedback write break the quiz flow.
      console.warn('Question feedback save failed:', err.message);
    }
  }, [session]);

  // Fetch the set of question ids the user has already answered (from
  // question_attempts). Drives the no-repetition + same-niche selection engine.
  const fetchAttemptedQuestionIds = useCallback(async () => {
    if (!session || !supabase) return new Set();
    try {
      const { data, error } = await supabase
        .from('question_attempts')
        .select('question_id')
        .eq('user_id', session.user.id);
      if (error) return new Set();
      return new Set((data || []).map(r => String(r.question_id)).filter(Boolean));
    } catch {
      return new Set();
    }
  }, [session]);

  // Full per-question history for the scored selection engine. Returns
  // { attemptedIds: Set, questionHistory: Map<qid, row>, nicheCounts: Map<key, count> }.
  // Exposed so Quiz.jsx can build its `userState` for selectQuestions().
  const fetchQuestionHistory = useCallback(async () => {
    if (!session || !supabase) {
      return { attemptedIds: new Set(), questionHistory: new Map(), nicheCounts: new Map() };
    }
    try {
      const { data, error } = await supabase
        .from('question_attempts')
        .select('question_id, question, topic, subject, created_at, correct')
        .eq('user_id', session.user.id);
      if (error) {
        console.warn('Question history fetch failed:', error.message);
        return { attemptedIds: new Set(), questionHistory: new Map(), nicheCounts: new Map() };
      }
      const attemptedIds = new Set();
      const questionHistory = new Map();
      const nicheCounts = new Map();
      (data || []).forEach(r => {
        const qid = String(r.question_id || '').trim();
        if (!qid) return;
        attemptedIds.add(qid);
        const existing = questionHistory.get(qid);
        if (!existing || new Date(r.created_at).getTime() > new Date(existing.last_seen).getTime()) {
          questionHistory.set(qid, {
            last_seen: r.created_at,
            last_result: !!r.correct,
            correct_count: existing?.correct_count ?? 0,
            attempt_count: existing?.attempt_count ?? 1
          });
        }
        // Same-niche-different-angle counting uses topic then subject.
        const key = String(r.topic || r.subject || 'General').trim() || 'General';
        nicheCounts.set(key, (nicheCounts.get(key) || 0) + 1);
      });
      return { attemptedIds, questionHistory, nicheCounts };
    } catch {
      return { attemptedIds: new Set(), questionHistory: new Map(), nicheCounts: new Map() };
    }
  }, [session]);

  // Real failed questions from the learner's answer log (most recent first).
  // Powers the Weakness Drill page — these are the actual wrong answers, not
  // abstract "topics".
  const fetchFailedQuestions = useCallback(async () => {
    if (!session || !supabase) return [];
    try {
      const since = new Date(Date.now() - 90 * 24 * 60 * 60 * 1000).toISOString();
      const { data, error } = await supabase
        .from('question_attempts')
        .select('question_id, question, topic, subject, difficulty, created_at')
        .eq('user_id', session.user.id)
        .eq('correct', false)
        .gte('created_at', since)
        .order('created_at', { ascending: false })
        .limit(40);
      if (error) {
        console.warn('Failed questions fetch failed:', error.message);
        return [];
      }
      return data || [];
    } catch {
      return [];
    }
  }, [session]);

  // ---------- Plans & transactions ----------
  // ---------- Premium offer (migration-v100) ----------
// `premium_offer_public()` is a narrow SECURITY DEFINER RPC: it returns only the
// six offer fields and `server_now`, so an anonymous visitor can read the promo
// without being handed the rest of server_config (arena rules, loan/economy
// settings). It is deliberately NOT read through the `server_config` table.
//
// The offer ships DISABLED with no dates, so the normal shape is
// `{ enabled: false, state: 'inactive', ends_at: null }`. Nothing here may
// invent a deadline when that is what comes back — an offer with no end date has
// no countdown, and rendering "2d 14h left" over an open-ended promo would be a
// fabricated deadline.
const [premiumOffer, setPremiumOffer] = useState({
  enabled: false,
  state: 'inactive',
  starts_at: null,
  ends_at: null,
  headline: null,
  subline: null,
  server_now: null,
});

const fetchPremiumOffer = useCallback(async () => {
  if (!supabase) return null;
  try {
    const { data, error } = await supabase.rpc('premium_offer_public');
    if (error || !data) return null;
    const offer = data && typeof data === 'object' && !Array.isArray(data) ? data : data.premium_offer_public;
    if (offer) setPremiumOffer(offer);
    return offer || null;
  } catch {
    return null;
  }
}, []);

useEffect(() => { fetchPremiumOffer(); }, [fetchPremiumOffer]);

// Best-effort funnel analytics. The server allowlists both the action and the
// metadata KEYS (see api/feedback.js), returns 204 for anything it does not
// recognise, and never throws back at the caller — so this is fire-and-forget
// by design. It must never be awaited on a user-visible path or allowed to
// reject: a failed analytics write must not break the flow that produced it.
const trackConversion = useCallback((action, meta = {}) => {
  if (!session?.access_token || !action) return;
  try {
    callApexApi('/api/feedback/conversion', {
      method: 'POST',
      body: { action, ...meta },
    })?.catch?.(() => {});
  } catch {
    /* analytics is never allowed to surface */
  }
}, []);

useEffect(() => {
    // Fallback plans are always available so the payment page never renders
    // empty. IDs match the seeded subscription_plans table (Monthly=1,
    // Weekly=2, Yearly=3, Student Bonus 30d=4, Student Bonus 7d=5) so
    // server-side plan resolution stays consistent even if the live query
    // fails or returns no rows.
    const FALLBACK_PLANS = [
      { id: 1, name: 'Monthly', price: 6999, duration_days: 30, is_active: true, sort_order: 100, offer_eligible: false, reference_price: null },
      { id: 2, name: 'Weekly', price: 1999.9, duration_days: 7, is_active: true, sort_order: 2, offer_eligible: false, reference_price: null },
      { id: 3, name: 'Yearly', price: 49999, duration_days: 365, is_active: true, sort_order: 1, offer_eligible: false, reference_price: null },
      { id: 4, name: 'Student Bonus (30 Days)', price: 990, duration_days: 30, is_active: true, is_promo: true, sort_order: 3, offer_eligible: true, reference_price: 6999 },
      { id: 5, name: 'Student Bonus (7 Days)', price: 550, duration_days: 7, is_active: true, is_promo: true, sort_order: 4, offer_eligible: true, reference_price: 1999.9 }
    ];
    if (!supabase) {
      setSubscriptionPlans(FALLBACK_PLANS);
      return;
    }
    // Whole-of-app public metadata: cache-first with a long TTL so unauthenticated
    // visitors and every reload reuse the same safe read. Never user-scoped, so
    // logout can't leak anything (we still clearAll on SIGNED_OUT).
    getCacheFirst('static:subscription-plans', async () => {
      const { data, error } = await supabase
        .from('subscription_plans')
        .select('*')
        .eq('is_active', true)
        // migration-v100. Ordering by PRICE put the cheapest plan first, which
        // front-loaded the ₦550 weekly (and made the annual look like an
        // afterthought). `sort_order` is the admin's merchandising order and
        // puts the annual first (1), weekly second (2). The secondary sort on
        // price keeps the order total even if two plans share a sort_order, and
        // keeps it stable across the cache.
        .order('sort_order', { ascending: true })
        .order('price', { ascending: true });
      if (error) throw error;
      return data || [];
    }, { ttlMs: cacheTtl.STATIC })
      .then((plans) => {
        if (Array.isArray(plans) && plans.length > 0) setSubscriptionPlans(plans);
        else setSubscriptionPlans(FALLBACK_PLANS);
      })
      .catch(() => setSubscriptionPlans(FALLBACK_PLANS));
  }, []);

  useEffect(() => {
    const uid = session?.user?.id;
    if (!supabase || !uid) return;
    supabase
      .from('transactions')
      .select('*')
      .eq('user_id', uid)
      .order('created_at', { ascending: false })
      .limit(20)
      .then(({ data, error }) => {
        if (!error && data) {
          setTransactions(data.map(t => ({
            ...t,
            type: t.metadata?.type || 'Subscription',
            date: t.paid_at || t.created_at,
            receiptNo: `RC-${String(t.id).padStart(5, '0')}`,
            releaseStatus: 'Released'
          })));
        }
      });
  }, [session?.user?.id]);

  useEffect(() => {
    if (!supabase) {
      setLoadingAuth(false);
      return;
    }

    const initAuth = async () => {
      try {
        const { data: { session: currentSession } } = await supabase.auth.getSession();
        if (currentSession) {
          setSession(currentSession);
          // Only rotate a token that is actually near expiry. Refreshing a
          // still-valid token here was causing an unconditional refresh on
          // EVERY reload/remount — combined with onAuthStateChange and the
          // 401-recovery path that is the auth lock-contention storm.
          if (isTokenExpiringSoon(currentSession)) {
            const refreshed = await supabase.auth.refreshSession();
            if (refreshed?.error) console.warn('Session refresh skipped:', refreshed.error.message);
            else if (refreshed?.data?.session) setSession(refreshed.data.session);
          }
        }
      } catch (err) {
        console.error('Auth init error:', err);
      } finally {
        setLoadingAuth(false);
      }
    };

    if (!authInitInFlight) {
      authInitInFlight = initAuth().finally(() => { authInitInFlight = null; });
    }

    const { data: { subscription } } = supabase.auth.onAuthStateChange((event, currentSession) => {
      if (event === 'SIGNED_IN') {
        setSession(currentSession);
        // A new identity (or a shared-tab retry after sign-out) must never
        // inherit cached display data from a previous account.
        cacheClearAll();
        // ...and it must never inherit the PREVIOUS ACCOUNT's profile, either.
        // SIGNED_OUT cleared this, but SIGNED_IN did not, and supabase-js
        // broadcasts auth events across tabs: signing in as user B in one tab
        // while another tab still held user A rendered A's identity name in the
        // Dashboard until B's profiles row arrived. Reset here so the greeting
        // goes blank-and-loading rather than showing another user's name, and
        // invalidate any in-flight fetch for the outgoing account.
        profileFetchSeq.current += 1;
        setUserProfile(ANONYMOUS_PROFILE);
        setProfileLoaded(false);
      } else if (event === 'SIGNED_OUT') {
        cacheClearAll();
        setSession(null);
        profileFetchSeq.current += 1;
        setUserProfile(ANONYMOUS_PROFILE);
        setProfileLoaded(false);
        setExams([]);
        setTransactions([]);
        setLevelCompletions({});
        setQuizHistory([]);
        setCourseQuota({});
        safeRemove(COURSE_QUOTA_CACHE_KEY);
        setQuotaFetchStatus('idle');
        setDifficultyProgress(null);
        setUserAchievements([]);
        setDailyChallengeDone(false);
        setAchievementToast(null);
        setAchievementCatalog([]);
        // Celebration queue itself is cleared by the activeUserId effect below
        // (session gone → presented-store reset + queue drop), so no callback
        // dependency is needed in this auth effect.
      } else if (event === 'TOKEN_REFRESHED') {
        // Access token rotated (background refresh or our 401 recovery path).
        // Keep context in sync so subsequent calls use the fresh token.
        if (currentSession) setSession(currentSession);
      }
      setLoadingAuth(false);
    });

    return () => { if (subscription) subscription.unsubscribe(); };
  }, []);

  // ---- Built-in flashcard hydration (DISABLED) ----
  // The flashcards study feature is permanently locked, so no bundled flashcard
  // bank is ever loaded. Kept as a resolving stub so existing callers
  // (FlashcardLibrary) can still call it with zero cost — no dynamic import,
  // no ~15.6 MB lazy chunk.
  const builtInHydratedRef = useRef(null);
  const hydrateBuiltInFlashcards = useCallback(async () => {
    builtInHydratedRef.current = 'done';
  }, []);

  // ---------------- Command Center helpers ----------------

  // Builds the shared auth headers for Apex API routes.
  const apexHeaders = useCallback((sess) => authHeaders(sess), []);

  // ---- Session / device mapping (v14) ----
  // Registers the current device with the server (soft: records only; strict:
  // enforces single-active-device with a grace window). Non-blocking: failures
  // never interrupt the app, they only log a warning.
  const registerDeviceSession = useCallback(async (sess = session) => {
    if (!sess?.access_token) return null;
    try {
      const res = await callApexApi('/api/session/register', {
        method: 'POST',
        headers: apexHeaders(sess),
        body: { device_identifier: `web-${typeof navigator !== 'undefined' && navigator.platform ? navigator.platform : 'device'}` }
      });
      const body = res?.data;
      if (res?.ok && body) {
        if (body.sessionMode) setSessionMode(body.sessionMode);
        return body;
      }
      return null;
    } catch (err) {
      console.warn('Session register skipped:', err.message);
      return null;
    }
  }, [session?.access_token, apexHeaders, callApexApi]);

  // Refresh the active-device list (used by the revoke UI).
  const fetchActiveDevices = useCallback(async (sess = session) => {
    if (!sess?.access_token) return [];
    try {
      const res = await callApexApi('/api/session/devices', { method: 'GET', headers: apexHeaders(sess) });
      const body = res?.data;
      if (res?.ok && body?.devices) {
        if (body.sessionMode) setSessionMode(body.sessionMode);
        setActiveDevices(body.devices);
        return body.devices;
      }
      return [];
    } catch (err) {
      console.warn('Session devices fetch skipped:', err.message);
      return [];
    }
  }, [session?.access_token, apexHeaders, callApexApi]);

  // Revoke a specific device (by session_id or device id). Never revokes the
  // current device.
  const revokeDevice = useCallback(async (sessionId, sess = session) => {
    if (!sess?.access_token || !sessionId) return null;
    try {
      const res = await callApexApi('/api/session/revoke', {
        method: 'POST',
        headers: apexHeaders(sess),
        body: { session_id: sessionId }
      });
      if (res?.ok) fetchActiveDevices(sess);
      return res?.data ?? null;
    } catch (err) {
      console.warn('Session revoke skipped:', err.message);
      return null;
    }
  }, [session?.access_token, apexHeaders, fetchActiveDevices, callApexApi]);

  // Heartbeat: keep this device's last_seen fresh while the user is active.
  const touchDeviceSession = useCallback(async (sess = session) => {
    if (!sess?.access_token) return;
    try {
      await callApexApi('/api/session/touch', {
        method: 'POST',
        headers: apexHeaders(sess),
        body: {}
      });
    } catch {
      // Silent — heartbeat is best-effort and never blocks the app.
    }
  }, [session?.access_token, apexHeaders, callApexApi]);

  // On sign-in / reload: register the device, record heartbeat, and keep the
  // device listed. Strict mode is surfaced via the server status, never by a
  // local lockout.
  useEffect(() => {
    if (!session?.access_token) {
      setActiveDevices([]);
      return;
    }
    registerDeviceSession(session);
    fetchActiveDevices(session);
    const touch = setInterval(() => touchDeviceSession(session), 60_000);
    return () => clearInterval(touch);
  }, [session?.access_token, registerDeviceSession, fetchActiveDevices, touchDeviceSession]);


  // Server-verified premium: derived from the fetched subscription status
  // (single source of truth from subscriptions table, not a client flag).
  const isPremium = useMemo(
    () => userProfile.subscriptionStatus === 'active' || userProfile.subscriptionStatus === 'grace',
    [userProfile.subscriptionStatus]
  );

  // ---- Per-course round quota (v13): free = 10 Q / 30-min cooldown per course ----
  // Server-authoritative: we only mirror what the server RPCs return. No local
  // arithmetic, no optimistic updates, nothing a manipulated client could fake.
  // FAIL-CLOSED: `quotaFetchStatus` is 'ok' ONLY after a successful fetch, so
  // course rows can never claim availability on a stale/empty quota map. A failed
  // fetch is 'error' (rows locked + retry available), never treated as selectable.
  const fetchCourseQuotaStatus = useCallback(async (sess = session) => {
    if (!sess?.access_token) {
      setQuotaFetchStatus('idle');
      return null;
    }
    const uid = sess?.user?.id || 'anon';
    // Pre-seed from the last-known server map so used courses render LOCKED
    // with their countdown immediately (and across reloads). Display-only — a
    // successful fetch below overwrites it and nothing here can unlock a row.
    setCourseQuota((prev) => {
      if (prev && Object.keys(prev).length > 0) return prev;
      const cached = hydrateCourseQuotaCache(uid);
      return cached && Object.keys(cached).length > 0 ? cached : prev;
    });
    setQuotaFetchStatus('loading');
    let result = await dedupe(`api:quota:course-status:${uid}`, () =>
      callApexApi('/api/quota/course-status', {
        method: 'GET',
        headers: apexHeaders(sess)
      })
    );
    // Vercel Hobby cold-starts / flaky routes can stall the first attempt: one
    // silent retry on a pure network failure before failing closed to 'error'.
    if (!result?.ok && result?.networkError) {
      result = await callApexApi('/api/quota/course-status', {
        method: 'GET',
        headers: apexHeaders(sess)
      });
    }
    if (result?.ok && result?.data) {
      const map = result.data.subjects || {};
      setCourseQuota(map);
      cacheCourseQuota(uid, map);
      setQuotaFetchStatus('ok');
      return map;
    }
    setQuotaFetchStatus('error');
    return null;
  }, [session?.access_token, apexHeaders]);

  // Reserve a round for a course. FREE users are charged exactly 10 questions +
  // a 1h cooldown server-side; PREMIUM users reserve 10-30 with no cooldown.
  // Returns the authoritative server state, or null if the call failed.
  const consumeCourseQuota = useCallback(async (courseKey, count = 10, sess = session) => {
    if (!sess?.access_token || !courseKey) return null;
    const uid = sess?.user?.id || 'anon';
    const { ok, data: body } = await callApexApi('/api/quota/course-consume', {
      method: 'POST',
      headers: apexHeaders(sess),
      body: { course_key: courseKey, count }
    });
    if (ok && body) {
      setCourseQuota(prev => {
        const next = {
          ...prev,
          [courseKey]: {
            questions_used: body.questions_used,
            rounds_completed: body.rounds_completed,
            last_round_completed_at: body.last_round_completed_at,
            window_expires_at: body.window_expires_at,
            cooldown_remaining_seconds: body.cooldown_remaining_seconds ?? 0,
            is_ready: !!body.is_ready
          }
        };
        cacheCourseQuota(uid, next);
        return next;
      });
      return body;
    }
    return null;
  }, [session?.access_token, apexHeaders]);

  // ---- Difficulty unlocks (server-side, per-course) ----
  // courseKey omitted -> aggregate progress across all courses (dashboard).
  // courseKey provided -> that course's progress (course-level locking).
  const fetchDifficultyStatus = useCallback(async (sess = session, courseKey = null) => {
    if (!sess?.access_token) return;
    const qs = courseKey ? `?course_key=${encodeURIComponent(courseKey)}` : '';
    const uid = sess?.user?.id || 'anon';
    const { ok, data } = await dedupe(`api:difficulty:${uid}:${qs}`, () =>
      callApexApi(`/api/progress/difficulty${qs}`, {
        method: 'GET',
        headers: apexHeaders(sess)
      })
    );
    if (ok && data?.progress) {
      if (courseKey) {
        setDifficultyProgress(prev => ({ ...(prev || {}), [courseKey]: data.progress }));
      } else {
        setDifficultyProgress(prev => ({ ...(prev || {}), __aggregate: data.progress }));
      }
    }
  }, [session?.access_token, apexHeaders]);

  // Record a batch of answered questions for difficulty + history on server.
  const recordAnsweredBatch = useCallback(async ({ difficulty, answers, courseKey }, sess = session) => {
    if (!sess?.access_token) return;
    await callApexApi('/api/progress/difficulty', {
      method: 'POST',
      headers: apexHeaders(sess),
      body: { difficulty, answers, course_key: courseKey || 'global' }
    });
    fetchDifficultyStatus(sess, courseKey || null);
  }, [session, fetchDifficultyStatus, apexHeaders]);

  // ---- Identity engine: derive current tier from real learning stats ----
  // Declared BEFORE the achievements helpers below (syncAchievements depends on
  // `identity`); keeping it here avoids a TDZ crash on app mount.
  const identityStats = useMemo(() => {
    const totalQ = quizHistory.reduce((sum, r) => sum + (r.total || 0), 0);
    const correctQ = quizHistory.reduce((sum, r) => sum + (r.score || 0), 0);
    const attempts = learningAnalytics.totalAttempts || 0;
    // Prefer live attempt log; fall back to quiz-history total when empty.
    const totalAttempts = attempts > 0 ? attempts : totalQ;
    return {
      totalAttempts,
      quizStreak: studyStats.quizStreak || 0,
      cardsStudied: studyStats.cardsStudied || 0,
      accuracy: totalQ > 0 ? Math.round((correctQ / totalQ) * 100) : 0,
      // LIFETIME earnings from the ledger (migration v80). This used to be
      // `smartCoins`, i.e. the CURRENT BALANCE, so it dropped every time the
      // user spent and the 200/500/1000 identity tiers were unreachable.
      scEarned: scEarnedTotal || 0
    };
  }, [quizHistory, learningAnalytics.totalAttempts, studyStats.quizStreak, studyStats.cardsStudied, scEarnedTotal]);

  // The server tier is authoritative when present; the client engine is the
  // fallback (pre-migration / RPC failure) so the identity is never blank. The
  // tier list itself lives in src/data/identities.js, shared by both paths.
  const identity = useMemo(() => {
    if (serverIdentity && serverIdentity.tier != null) {
      const match = IDENTITIES.find((t) => t.tier === serverIdentity.tier);
      if (match) return match;
    }
    return computeCurrentIdentity(identityStats);
  }, [serverIdentity, identityStats]);

  // ---- DB-authoritative identity (migration v105) ----
  const fetchIdentity = useCallback(async (sess = session) => {
    if (!sess?.user?.id || !supabase) return null;
    try {
      const { data, error } = await supabase.rpc('get_my_identity');
      if (error || !data?.ok || !data.identity) return null;
      setServerIdentity(data.identity);
      return data.identity;
    } catch {
      return null;
    }
  }, [session]);

  // ---- Achievements ----
  const fetchAchievements = useCallback(async (sess = session) => {
    if (!sess?.access_token || !supabase) return;
    try {
      const { data } = await supabase
        .from('user_achievements')
        .select('achievement_id, unlocked_at');
      setUserAchievements(data || []);
    } catch (err) {
      console.warn('Achievements fetch skipped:', err.message);
    }
  }, [session, supabase]);

// Persist newly-earned achievements VENDOR-SIDE (migration v35): the server
  // decides unlocks from real facts (player_stats, quiz_results,
  // competitive_stats, daily_challenge, profiles.streak) via evaluate_achievements.
  // The client no longer WRITES user_achievements (self-awarding is disabled by
  // the select-own RLS). Returns the celebration payloads for fresh unlocks so
  // callers (e.g. XpHall) can surface a "WIN + ACHIEVEMENT" moment; existing
  // callers that ignore the return keep working unchanged.
  const syncAchievements = useCallback(async (sess = session) => {
    if (!sess?.user?.id || !supabase) return [];
    if (achievementEvalInFlight) return achievementEvalInFlight;
    const userId = sess.user.id;
    achievementEvalInFlight = (async () => {
      try {
        const { data, error } = await supabase.rpc('evaluate_achievements');
        if (error || !data?.ok) {
          console.warn('Achievements evaluate skipped:', error?.message || data?.error);
          return [];
        }
        const freshly = data.unlocked || [];
        if (freshly.length === 0) return [];

        // Definitions catalogue: description + rarity for the celebration.
        // FAIL-SOFT — an offline catalogue still celebrates (server name/emoji).
        const catalog = await fetchAchievementCatalog();

        // Real earned timestamps (user_achievements.unlocked_at, own rows only).
        const freshKeys = new Set(freshly.map(a => a.key));
        const freshIds = catalog.filter(c => freshKeys.has(c.key)).map(c => c.id);
        const earnedAtByKey = {};
        const freshRows = [];
        if (freshIds.length) {
          try {
            const { data: rows } = await supabase
              .from('user_achievements')
              .select('achievement_id, unlocked_at')
              .in('achievement_id', freshIds);
            for (const row of rows || []) {
              const def = catalog.find(c => c.id === row.achievement_id);
              if (!def) continue;
              earnedAtByKey[def.key] = row.unlocked_at;
              freshRows.push({
                achievement_id: row.achievement_id, // REAL numeric id (not the key)
                unlocked_at: row.unlocked_at,
                key: def.key,
                name: def.name,
                emoji: def.emoji
              });
            }
          } catch (err) {
            console.warn('Achievement timestamps skipped:', err.message);
          }
        }
        // Fall back to key-only rows if the timestamp query failed entirely.
        const knownNow = new Set(freshRows.map(r => r.key));
        for (const a of freshly) {
          if (!knownNow.has(a.key)) {
            freshRows.push({
              key: a.key, achievement_id: a.key, name: a.name, emoji: a.emoji,
              unlocked_at: new Date().toISOString()
            });
          }
        }

        setUserAchievements(prev => {
          const known = new Set(prev.map(u => u.key || u.achievement_id).filter(Boolean));
          const merged = [...prev];
          for (const row of freshRows) {
            if (!known.has(row.key)) merged.push(row);
          }
          return merged;
        });

        // Build the full-screen celebration payloads (description, rarity,
        // accent, earned date) and present only what THIS device hasn't shown.
        const payloads = buildCelebrations({
          unlocks: freshly,
          catalog,
          earnedAtByKey
        });
        const presented = presentedCelebrationRef.current;
        const pending = pendingCelebrations(payloads, presented);
        if (pending.length) {
          for (const p of pending) presented.add(String(p.key));
          markPresentedKeys(userId, pending.map(p => p.key));
          enqueueCelebrations(pending);
        }
        return payloads;
      } catch (err) {
        console.warn('Achievements evaluate failed:', err?.message);
        return [];
      }
    })();
    try {
      return await achievementEvalInFlight;
    } finally {
      achievementEvalInFlight = null;
    }
  }, [session, fetchAchievementCatalog, enqueueCelebrations]);

  // Re-evaluate achievements whenever learning signals change (after a quiz,
  // a streak bump, a difficulty unlock, or completing the daily goal).
  const achievementTick = useMemo(
    () => `${quizHistory.length}|${studyStats?.streak || 0}|${studyStats?.quizStreak || 0}|${learningAnalytics?.totalAttempts || 0}|${Object.keys(levelCompletions || {}).length}|${dailyChallengeDone ? '1' : '0'}`,
    [quizHistory.length, studyStats?.streak, studyStats?.quizStreak, learningAnalytics?.totalAttempts, levelCompletions, dailyChallengeDone]
  );
  useEffect(() => {
    if (!session?.user) return;
    const t = setTimeout(() => syncAchievements(), 1200);
    return () => clearTimeout(t);
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, [achievementTick, session?.user]);

  // ---- Flashcards: admin-granted access (server-authoritative RPC) ----
  // Not premium-gated. Re-runs on session/mount so revoked users revalidate
  // on refresh. SECURITY DEFINER `can_access_flashcards` bypasses profiles RLS.
  const fetchFlashcardAccess = useCallback(async (sess = session) => {
    if (!sess?.access_token || !supabase) return;
    try {
      const { data } = await supabase.rpc('can_access_flashcards');
      setFlashcardAccess(!!data);
    } catch (err) {
      console.warn('Flashcard access fetch skipped:', err.message);
    }
  }, [session, supabase]);

  // ---- Reset quota when logging out ----
  useEffect(() => {
    if (!supabase) setLoadingAuth(false);
  }, [supabase]);

  // Load the user's core data ONCE PER IDENTITY (not per token rotation). The
  // old effect depended on the whole `session` object, so every SIGNED_IN /
  // TOKEN_REFRESHED / refreshSession setSession() re-ran the entire ~10-query
  // profile burst — the duplicate-request / retry-storm root cause.
  const sessionUserId = session?.user?.id;
  useEffect(() => {
    if (!sessionUserId) return;
    fetchUserData();
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, [sessionUserId]);

  // Load Command Center state once a session identity is established (quota,
  // difficulty, achievements, flashcard access). These are OPTIONAL enrichments
  // — deferred to idle time so they never block the primary shell render.
  useEffect(() => {
    if (!sessionUserId) return;
    const handle = scheduleIdle(() => {
      fetchCourseQuotaStatus();
      fetchDifficultyStatus();
      fetchAchievements();
    });
    return () => cancelIdle(handle);
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, [sessionUserId]);

  // DB-authoritative identity tier. Refetched whenever the underlying
  // aggregates change (attempts, streak, cards, lifetime SC) so the tier the
  // server corroborates catches up after a quiz without a page reload.
  useEffect(() => {
    if (!sessionUserId) { setServerIdentity(null); return; }
    let active = true;
    fetchIdentity().then((id) => { if (!active) void id; });
    return () => { active = false; };
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, [sessionUserId, learningAnalytics.totalAttempts, studyStats.quizStreak, studyStats.cardsStudied, scEarnedTotal]);

  // Apply a pending referral code captured at signup (`?referral=CODE` deep
  // link on /signup). Server-authoritative: the code is redeemed once per
  // account via apply_referral (migration v35); we clear it immediately so a
  // retry can never double-credit, and failures happen silently.
  const pendingReferralClickedRef = useRef(null);
  useEffect(() => {
    if (!sessionUserId) return;
    let code = null;
    try {
      code = safeGet('apex_pending_referral') || null;
      localStorage.removeItem('apex_pending_referral');
    } catch (err) {
      console.warn('Pending referral read failed:', err?.message);
      return;
    }
    if (!code || pendingReferralClickedRef.current === sessionUserId) return;
    pendingReferralClickedRef.current = sessionUserId;
    const handleId = setTimeout(() => applyReferral(code), 2500);
    return () => clearTimeout(handleId);
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, [sessionUserId]);

  const updateProfile = (data) => setUserProfile(prev => ({ ...prev, ...data }));
  const toggleSound = () => {
    setSoundEnabled(s => {
      safeSet('soundEnabled', JSON.stringify(!s));
      return !s;
    });
  };
  const toggleDarkMode = () => {
    setDarkMode(d => {
      safeSet('darkMode', JSON.stringify(!d));
      return !d;
    });
  };

  // ---------- SRS card progress (persisted) ----------
  const updateCardProgress = (id, quality) => {
     setFlashcards(prev => prev.map(c => {
        if (c.id === id) {
           const prevReps = c.srs?.reps || 0;
           const prevInterval = c.srs?.interval || 0;
           const prevEF = c.srs?.efactor || 2.5;
           let reps = quality >= 3 ? prevReps + 1 : 0;
           let interval = quality >= 3 ? (reps === 1 ? 1 : (reps === 2 ? 6 : Math.round(prevInterval * prevEF))) : 1;
           let efactor = Math.max(1.3, prevEF + (0.1 - (5 - quality) * (0.08 + (5 - quality) * 0.02)));
           return { ...c, srs: { reps, interval, efactor, nextReview: new Date(Date.now() + interval * 24 * 3600 * 1000).toISOString() } };
        }
        return c;
     }));

     if (supabase && session) {
       const card = flashcards.find(c => c.id === id);
       if (card?.srs) {
         const mastered = card.srs.reps >= 3 && card.srs.interval >= 21;
         const status = mastered ? 'mastered' : card.srs.reps > 0 ? 'review' : 'learning';
         supabase
           .from('user_flashcards')
           .upsert({
             user_id: session.user.id,
             flashcard_id: String(id),
             reps: card.srs.reps,
             interval: card.srs.interval,
             efactor: card.srs.efactor,
             next_review: card.srs.nextReview,
             status,
             review_count: (card.reviewCount || 0) + 1,
             times_seen: (card.timesSeen || 0) + 1,
             times_correct: (card.timesCorrect || 0) + (quality >= 3 ? 1 : 0),
             mastered,
             last_reviewed_at: new Date().toISOString()
           }, { onConflict: 'user_id,flashcard_id' })
           .then(({ error }) => { if (error) console.warn('SRS save failed:', error.message); });
       }
     }
     touchActivity();
  };

  // ---------- Custom flashcards (write-through) ----------
  const mapCustomCardFromDb = (row) => ({
    id: `db_${row.id}`,
    dbId: row.id,
    question: row.question,
    answer: row.correct_answer || row.answer,
    correctAnswer: row.correct_answer || row.answer,
    options: Array.isArray(row.options) && row.options.length > 0 ? row.options : null,
    subject: row.subject,
    topic: row.topic || '',
    unit: row.unit || '',
    difficulty: row.difficulty || 'Easy',
    level: row.level || 'Year 1',
    semester: row.semester || 'Semester 1',
    category: row.category || 'Custom',
    source: row.source || (row.user_id ? 'Personal Bank' : 'Apex Faculty Bank'),
    hint: row.hint || '',
    rationale: row.rationale || '',
    important: !!row.important,
    isPending: !!row.is_pending,
    isGlobal: row.user_id === null,
    srs: { interval: 0, reps: 0, efactor: 2.5, nextReview: new Date().toISOString() }
  });

  const mapCardToDb = (card) => ({
    question: card.question,
    answer: card.answer || card.correctAnswer,
    options: card.options && card.options.length > 0 ? card.options : null,
    correct_answer: card.correctAnswer || card.answer,
    subject: card.subject || 'General',
    topic: card.topic || '',
    unit: card.unit || '',
    difficulty: card.difficulty || 'Easy',
    level: card.level || 'Year 1',
    semester: card.semester || 'Semester 1',
    category: card.category || 'Custom',
    source: card.source || '',
    hint: card.hint || '',
    rationale: card.rationale || '',
    important: !!card.important,
    is_pending: !!card.isPending
  });

  const addFlashcard = async (card) => {
    // Admin-created cards are GLOBAL (visible to every student);
    // student-created cards stay personal.
    const isGlobal = userProfile.isAdmin && !card.personal;
    if (supabase) {
      const payload = { ...mapCardToDb(card), user_id: isGlobal ? null : session?.user?.id ?? null };
      const { data: row, error } = await supabase.from('custom_flashcards').insert(payload).select().single();
      if (!error && row) {
        setFlashcards(prev => [...prev, mapCustomCardFromDb(row)]);
        return;
      }
      if (error) console.error('Card save failed:', error.message);
    }
    setFlashcards(prev => [...prev, { ...card, id: `user_${Date.now()}`, createdAt: new Date().toISOString(), srs: { interval: 0, reps: 0, efactor: 2.5, nextReview: new Date().toISOString() } }]);
  };

  const updateFlashcard = async (id, updates) => {
    setFlashcards(prev => prev.map(c => (c.id === id ? { ...c, ...updates } : c)));
    if (supabase && String(id).startsWith('db_')) {
      const dbId = String(id).slice(3);
      const { error } = await supabase
        .from('custom_flashcards')
        .update(mapCardToDb({ ...updates }))
        .eq('id', dbId);
      if (error) console.error('Card update failed:', error.message);
    }
  };

  const deleteFlashcard = async (id) => {
    setFlashcards(prev => prev.filter(c => c.id !== id));
    if (supabase && String(id).startsWith('db_')) {
      const dbId = String(id).slice(3);
      const { error } = await supabase.from('custom_flashcards').delete().eq('id', dbId);
      if (error) console.error('Card delete failed:', error.message);
    }
  };

  const importFlashcards = async (cards, opts = {}) => {
    const withIds = cards.map((c, i) => ({ ...c, id: `import_${Date.now()}_${i}`, srs: { interval: 0, reps: 0, efactor: 2.5, nextReview: new Date().toISOString() } }));
    if (supabase && cards.length > 0) {
      const isGlobal = userProfile.isAdmin && !opts.personal;
      const rows = cards.map(c => ({ ...mapCardToDb(c), user_id: isGlobal ? null : session?.user?.id ?? null }));
      const { data: inserted, error } = await supabase
        .from('custom_flashcards')
        .insert(rows)
        .select();
      if (!error && inserted) {
        setFlashcards(prev => [...prev, ...inserted.map(mapCustomCardFromDb)]);
        return inserted.length;
      }
      if (error) console.error('Import failed:', error.message);
    }
    setFlashcards(prev => [...prev, ...withIds]);
    return withIds.length;
  };

  const signOut = async () => {
    if (supabase) {
      await supabase.auth.signOut();
    }
    cacheClearAll();
    setSession(null);
    profileFetchSeq.current += 1;
    setUserProfile(ANONYMOUS_PROFILE);
    setProfileLoaded(false);
    setExams([]);
    setTransactions([]);
    setLevelCompletions({});
    setQuizHistory([]);
    setLearningAnalytics({ weakTopics: [], weakConcepts: [], totalAttempts: 0, recommendedRevision: [], dailyChallenge: { id: null, question: '', answer: '', completed: false, lastDate: null } });
    setCourseQuota({});
    safeRemove(COURSE_QUOTA_CACHE_KEY);
    setQuotaFetchStatus('idle');
    setDifficultyProgress(null);
    setUserAchievements([]);
    setDailyChallengeDone(false);
    setAchievementToast(null);
    setAchievementCatalog([]);
    resetCelebrations();
  };

  const amountPaid = transactions.filter(t => t.status === 'success').reduce((sum, t) => sum + (Number(t.amount) || 0), 0);
  const totalFee = 150000;
  let feeStatus = 'Overdue';
  if (amountPaid > 0) feeStatus = amountPaid >= totalFee ? 'Paid' : 'Partial';
  const feeDetails = {
    totalFee,
    amountPaid,
    status: feeStatus,
    pendingItems: transactions.filter(t => t.status === 'pending').length,
    currency: '₦'
  };

  const curriculumSubjects = useMemo(() => {
    const bankSubjects = [...new Set(flashcards.map(c => c.subject).filter(Boolean))];
    return [...new Set([...CURRICULUM_INDEX.subjects, ...bankSubjects])];
  }, [flashcards]);

  const curriculumTopics = useMemo(() => CURRICULUM_INDEX.topics, []);

  const identityProgress = useMemo(() => computeProgressToNext(identityStats, identity), [identityStats, identity]);

  // Populated when the user crosses into a new tier after an activity, so the
  // dashboard can show the IdentityUnlockModal. Cleared via dismissIdentityUnlock.
  const [identityUnlock, setIdentityUnlock] = useState(null);
  const dismissIdentityUnlock = useCallback(() => setIdentityUnlock(null), []);

  const refreshIdentityUnlock = useCallback(() => {
    const current = identity;
    if (current.tier > 0 && shouldCelebrate(current.tier)) {
      acknowledgeUnlock(current.tier);
      setIdentityUnlock(current);
    }
  }, [identity]);

  // Re-evaluate for a fresh tier unlock after any quiz activity (history or
  // attempt count changes), so the celebration fires right after a milestone.
  useEffect(() => {
    refreshIdentityUnlock();
    // Only re-run when the underlying stats change.
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, [identityStats.totalAttempts, quizHistory.length]);

  return (
    <AppContext.Provider value={{
      supabase, session, loadingAuth, flashcards, setFlashcards, exams, setExams,
      addExam, updateExam, deleteExam,
      curriculumSubjects, curriculumTopics, levelCompletions, refreshLevelCompletions,
      quizHistory, fetchQuizHistory,
      studyStats, setStudyStats, userProfile, updateProfile,
      profileLoaded,
      darkMode, toggleDarkMode, toggleSound, soundEnabled, setSoundEnabled,
      transactions, auditLogs, subscriptionPlans, paymentPurposes, learningAnalytics,
      premiumOffer, fetchPremiumOffer, trackConversion,
      updateSubscriptionPlan: () => {}, addSubscriptionPlan: () => {}, deleteSubscriptionPlan: () => {},
      updatePaymentPurpose: () => {}, addPaymentPurpose: () => {}, deletePaymentPurpose: () => {},
      addAuditLog: () => {}, updateCardProgress, incrementCardsStudied,
      updateQuizStats, fetchUserData, feeDetails,
      recordQuizResult, recordWrongAnswers, recordAttempts, computeWeakConcepts, touchActivity,
      submitQuestionFeedback, fetchAttemptedQuestionIds, fetchQuestionHistory, fetchFailedQuestions,
      addFlashcard, updateFlashcard, deleteFlashcard, importFlashcards,
      smartCoins, scLedger, claimDailySC, spendSC, recordStreakBreak, recordQuizFailPenalty,
      finalizeDuel,
      arenaCreateMatch, arenaReady, arenaStart, arenaAnswer, arenaHeartbeat,
      arenaForfeit, arenaCancel, arenaSettle, arenaState, arenaOutcome, arenaFlow,
      arenaEnqueue, arenaLeaveQueue, arenaRoster, arenaCourses, arenaHistory, refreshSmartCoins, scEarnedTotal,
    arenaInvite, arenaInvites, arenaInviteRespond, arenaInviteCancel,
      arenaInviteReady, arenaChallengeTargets, arenaChallengeStatus,
      claimChallengeReward, getMyReferral, applyReferral,
      createSquad, joinSquad, leaveSquad, getMySquad, claimSquadReward,
      createRoom, joinRoom, leaveRoom, getActiveRooms, getMyRoom,
      bumpGroupQuizStreak, fetchGlobalRank,
      streakFreezeActive, setStreakFreezeActive,
      identity, identityProgress, identityUnlock, dismissIdentityUnlock, refreshIdentityUnlock, identityStats, serverIdentity, fetchIdentity,
      // ---- Command Center exports ----
      callApexApi, SC_FEATURE_LOCKED, isPremium,
      courseQuota, quotaFetchStatus, courseQuotaAvailable: quotaFetchStatus === 'ok', fetchCourseQuotaStatus, consumeCourseQuota,
      difficultyProgress, fetchDifficultyStatus, recordAnsweredBatch,
      userAchievements, fetchAchievements, syncAchievements,
      achievementCatalog, fetchAchievementCatalog,
      activeCelebration, dismissCelebration,
      dailyChallengeDone, markDailyChallengeDone,
      achievementToast, dismissAchievementToast,
      flashcardAccess, fetchFlashcardAccess, hydrateBuiltInFlashcards,
      sessionMode, activeDevices, registerDeviceSession, fetchActiveDevices, revokeDevice,
      signOut
    }}>
      {children}
    </AppContext.Provider>
  );
}

// eslint-disable-next-line react-refresh/only-export-components
export const useAppContext = () => useContext(AppContext);
