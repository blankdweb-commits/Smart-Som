import { createClient } from '@supabase/supabase-js';

// Public project defaults. The publishable key is designed to be shipped in the
// browser (it already is, in every production bundle), so it is safe to keep as
// a fallback here. Vite only inlines VITE_* variables at build time; without
// these fallbacks a deployment whose environment omitted them (e.g. a Vercel
// Preview) would export `supabase = null` and every auth screen would render
// "Authentication is unavailable. Please try again later." instead of working.
const FALLBACK_SUPABASE_URL = 'https://urhcvdcpxhxmmnavkcvd.supabase.co';
const FALLBACK_SUPABASE_KEY = 'sb_publishable_HMDf4UIQJYB1bonZ0HFHqQ_DHAEx3Bj';

const supabaseUrl = import.meta.env.VITE_SUPABASE_URL || FALLBACK_SUPABASE_URL;
// New-format Supabase projects expose a publishable key (sb_publishable_...)
// that replaces the legacy anon JWT for browser clients. Prefer it, fall back
// to the legacy name so old env files keep working.
const supabaseKey = import.meta.env.VITE_SUPABASE_PUBLISHABLE_KEY
  || import.meta.env.VITE_SUPABASE_ANON_KEY
  || FALLBACK_SUPABASE_KEY;

if (!supabaseUrl || !supabaseKey) {
  console.warn('Supabase URL or Anon/Publishable Key is missing. Live features will be disabled.');
}

export const supabase = (supabaseUrl && supabaseKey)
  ? createClient(supabaseUrl, supabaseKey)
  : null;

// ---------------------------------------------------------------------------
// getAuthUserId — the current user's uuid, deduped.
//
// WHY THIS EXISTS: `supabase.auth.getUser()` does NOT read from localStorage.
// It takes GoTrue's navigator lock `lock:supabase-auth-token` and holds it
// across a NETWORK round-trip to /auth/v1/user so the JWT is validated. Several
// components calling it in the same commit therefore queue on that lock, and
// once the queue passes 5s gotrue-js logs
//   "Lock ... was not released within 5000ms ... Forcefully acquiring"
// which stalls every other auth-touching call in the app (it also causes the
// empty text/plain 500s from /api/session/touch, because that path can no
// longer resolve an access token).
//
// React StrictMode double-invokes mount effects, so a page with two effects
// that each called getUser() issued FOUR concurrent calls and tripped this
// reliably. This helper collapses any number of concurrent callers into ONE
// lock acquisition, so the herd never forms.
//
// PREFER THE CONTEXT: most components already have `session?.user?.id` from
// AppContext, which is synchronous and takes no lock at all. Use this only
// where a component genuinely has no session to hand.
// ---------------------------------------------------------------------------
let userIdFlight = null;

export const getAuthUserId = async () => {
  if (!supabase) return null;
  if (!userIdFlight) {
    userIdFlight = supabase.auth.getUser()
      .then(({ data }) => data?.user?.id || null)
      .catch(() => null)
      .finally(() => {
        userIdFlight = null;
      });
  }
  return userIdFlight;
};

// Same dedupe, returning the whole user object for callers that need more
// than the id (e.g. checking `is_anonymous` before a write). Shares ONE
// in-flight request with getAuthUserId via the authUserFlight.
let authUserFlight = null;

export const getAuthUser = async () => {
  if (!supabase) return null;
  if (!authUserFlight) {
    authUserFlight = supabase.auth.getUser()
      .then(({ data }) => data?.user || null)
      .catch(() => null)
      .finally(() => {
        authUserFlight = null;
        userIdFlight = null;
      });
  }
  return authUserFlight;
};

// Storage Helpers
export const uploadFile = async (bucket, path, file, options = {}) => {
  if (!supabase) throw new Error('Storage is not configured');
  const { data, error } = await supabase.storage.from(bucket).upload(path, file, {
    upsert: false,
    cacheControl: options.cacheControl ?? '3600',
    contentType: options.contentType || file?.type || undefined,
    ...options,
  });
  if (error) throw error;
  return data;
};

export const getPublicUrl = (bucket, path) => {
  if (!supabase) return '';
  const { data } = supabase.storage.from(bucket).getPublicUrl(path);
  return data.publicUrl;
};

export const removeFiles = async (bucket, paths) => {
  if (!supabase || !paths?.length) return;
  const { error } = await supabase.storage.from(bucket).remove(paths);
  if (error) throw error;
};

const STORAGE_PUBLIC_PREFIX = '/storage/v1/object/public/';
const STORAGE_OBJECT_PREFIX = '/storage/v1/object/';
export const resolveStorageUrl = (value, { bucket = 'uploads' } = {}) => {
  if (!value || typeof value !== 'string') return '';
  const raw = value.trim();
  if (!raw) return '';
  if (/^https?:\/\//i.test(raw)) return raw;
  if (raw.startsWith(STORAGE_PUBLIC_PREFIX)) {
    return supabaseUrl ? `${supabaseUrl}${raw}` : raw;
  }
  if (raw.startsWith(STORAGE_OBJECT_PREFIX)) {
    // Handle malformed /storage/v1/object/<bucket>/... (missing /public/)
    const rest = raw.slice(STORAGE_OBJECT_PREFIX.length).replace(/^public\//, '');
    const normalized = `${STORAGE_PUBLIC_PREFIX}${rest}`;
    return supabaseUrl ? `${supabaseUrl}${normalized}` : normalized;
  }
  const clean = raw.replace(/^\/+/, '');
  if (clean.startsWith(`${bucket}/`)) return getPublicUrl(bucket, clean.slice(bucket.length + 1));
  return getPublicUrl(bucket, clean);
};

export const isStoragePath = (value) => {
  if (!value || typeof value !== 'string') return false;
  const raw = value.trim();
  if (!raw || /^https?:\/\//i.test(raw)) return false;
  if (raw.startsWith(STORAGE_PUBLIC_PREFIX) || raw.startsWith(STORAGE_OBJECT_PREFIX)) return false;
  return true;
};

// Helper to check if Supabase is properly configured
export const isSupabaseConfigured = () => !!supabase;
