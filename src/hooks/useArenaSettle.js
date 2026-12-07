import { useCallback, useEffect, useRef, useState } from 'react';

const clamp = (n,min,max)=>Math.max(min,Math.min(max,n));

// A settlement is only "done" once the server reports a terminal state. A bare
// `arena_state` fallback can answer `{ ok: true, status: 'active' }` when the
// clock has run out but the sweep has not swept the row yet; treating that as
// confirmed leaves the result screen with no authoritative view and it spins on
// "loading" forever. Such a fallback must stay unconfirmed so the player can
// retry (which lets the server settle it).
const isTerminalSettlement = (r) =>
  !!r && (
    r.settled === true ||
    r.alreadySettled === true ||
    r.status === 'settled' ||
    r.status === 'completed' ||
    r.status === 'abandoned'
  );

export default function useArenaSettle({ settle, fallbackState, onConfirmed, onUnconfirmed }) {
  const [settleState, setSettleState] = useState('idle'); // idle|confirming|confirmed|unconfirmed
  const inFlightRef = useRef(false);
  const doneRef = useRef(false);
  const timeoutRef = useRef(null);
  const hardTimeoutRef = useRef(null);
  const attemptsRef = useRef(0);
  const startedAtRef = useRef(0);
  const matchIdRef = useRef(null);

  const clearTimer = () => { if (timeoutRef.current) { clearTimeout(timeoutRef.current); timeoutRef.current = null; } if (hardTimeoutRef.current) { clearTimeout(hardTimeoutRef.current); hardTimeoutRef.current = null; } };

  const reset = useCallback((matchId) => {
    clearTimer();
    inFlightRef.current = false;
    doneRef.current = false;
    attemptsRef.current = 0;
    startedAtRef.current = 0;
    matchIdRef.current = matchId || null;
    setSettleState('idle');
  }, []);

  useEffect(() => () => clearTimer(), []);

  const run = useCallback(async ({ matchId, endsAt } = {}) => {
    if (!matchId) return;
    if (matchIdRef.current !== matchId) reset(matchId);
    if (doneRef.current || inFlightRef.current) return;
    if (!startedAtRef.current) startedAtRef.current = Date.now();
    inFlightRef.current = true;
    setSettleState('confirming');
    // Hard limit: a hung settle/fallback RPC must not hold the result
    // screen on "confirming" forever. After 12s show unconfirmed (with
    // Retry) instead; a late terminal answer can still confirm via run().
    if (hardTimeoutRef.current) { clearTimeout(hardTimeoutRef.current); hardTimeoutRef.current = null; }
    hardTimeoutRef.current = setTimeout(() => {
      hardTimeoutRef.current = null;
      if (doneRef.current || matchIdRef.current !== matchId) return;
      inFlightRef.current = false;
      setSettleState('unconfirmed');
      onUnconfirmed?.({ ok: false, error: 'CONFIRM_TIMEOUT_12S' });
    }, 12000);
    try {
      const res = await settle?.(matchId);
      inFlightRef.current = false;
      const code = String(res?.error || '').toUpperCase();
      if (res?.ok || res?.settled || res?.status === 'settled' || res?.alreadySettled) {
        doneRef.current = true; clearTimer(); setSettleState('confirmed'); onConfirmed?.(res); return;
      }
      if (code === 'BLITZ_NOT_ENDED') {
        attemptsRef.current += 1;
        const now = Date.now();
        const remaining = Math.max(0, (Date.parse(endsAt || '') || now) - now);
        const delay = clamp(remaining || 500, 400, 1500);
        const elapsed = now - startedAtRef.current;
        if (attemptsRef.current < 5 && elapsed + delay <= 5000) {
          timeoutRef.current = setTimeout(() => { timeoutRef.current = null; run({ matchId, endsAt }); }, delay);
          return;
        }
      }
      // other failure: fallback once
      if (attemptsRef.current < 999 && fallbackState) {
        attemptsRef.current = 999;
        const fb = await fallbackState(matchId);
        if (isTerminalSettlement(fb)) { doneRef.current = true; clearTimer(); setSettleState('confirmed'); onConfirmed?.(fb); return; }
      }
      clearTimer(); setSettleState('unconfirmed'); onUnconfirmed?.(res);
    } catch (e) {
      inFlightRef.current = false;
      if (fallbackState && attemptsRef.current < 999) {
        attemptsRef.current = 999;
        try { const fb = await fallbackState(matchId); if (isTerminalSettlement(fb)) { doneRef.current = true; clearTimer(); setSettleState('confirmed'); onConfirmed?.(fb); return; } } catch { /* ignore */ }
      }
      clearTimer(); setSettleState('unconfirmed'); onUnconfirmed?.(e);
    } finally {
      if (!doneRef.current && startedAtRef.current && Date.now() - startedAtRef.current > 5000) {
        clearTimer(); inFlightRef.current = false; setSettleState('unconfirmed'); onUnconfirmed?.({ ok:false, error:'UNCONFIRMED_TIMEOUT' });
      }
    }
  }, [settle, fallbackState, onConfirmed, onUnconfirmed, reset]);

  const retrySettle = useCallback(async (opts = {}) => {
    if (inFlightRef.current || doneRef.current) return;
    clearTimer();
    attemptsRef.current = 0;
    startedAtRef.current = 0;
    return run(opts);
  }, [run]);

  return { settleState, startSettle: run, resetSettle: reset, retrySettle, settleInFlightRef: inFlightRef };
}
