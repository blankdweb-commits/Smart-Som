// Opt-in guard for operator scripts that call the Supabase Management API
// against the LIVE project by design. Import and call with the resolved
// project ref BEFORE any fetch: assertLiveOptIn(ref) exits 2 (no network)
// when ref is the LIVE ref and neither --force-live argv nor CONFIRM_LIVE=1
// was given. Non-LIVE refs pass silently. Prints masked ref only.
/* global process, console */
export const LIVE_REF = 'urhcvdcpxhxmmnavkcvd';

export function maskRef(ref) {
  if (!ref) return '(none)';
  return String(ref).slice(0, 4) + '...' + String(ref).slice(-2);
}

export function assertLiveOptIn(ref, argv = process.argv, env = process.env) {
  if (ref !== LIVE_REF) return;
  const optedIn = argv.includes('--force-live') || env.CONFIRM_LIVE === '1';
  if (!optedIn) {
    console.error('REFUSING LIVE project ref=' + maskRef(ref) + ': pass --force-live or set CONFIRM_LIVE=1 to run intentionally (no network made).');
    process.exit(2);
  }
}
