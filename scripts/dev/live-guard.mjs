// Opt-in guard for operator scripts that call the Supabase Management API
// against the LIVE project by design. Import and call with the resolved
// project ref BEFORE any fetch: assertLiveOptIn(ref) exits 2 (no network)
// when ref is the LIVE ref unless BOTH --force-live argv AND CONFIRM_LIVE=1
// are present (writer split, W1). Non-LIVE refs pass silently. Masked ref only.
/* global process, console */
export const LIVE_REF = 'urhcvdcpxhxmmnavkcvd';

export function maskRef(ref) {
  if (!ref) return '(none)';
  return String(ref).slice(0, 4) + '...' + String(ref).slice(-2);
}

export function liveOptInOk(ref, argv = process.argv, env = process.env) {
  if (ref !== LIVE_REF) return true;
  return argv.includes('--force-live') && env.CONFIRM_LIVE === '1';
}

export function assertLiveOptIn(ref, argv = process.argv, env = process.env) {
  if (liveOptInOk(ref, argv, env)) return;
  console.error('REFUSING LIVE project ref=' + maskRef(ref) + ': writer scripts require BOTH --force-live AND CONFIRM_LIVE=1 (no network made).');
  process.exit(2);
}
