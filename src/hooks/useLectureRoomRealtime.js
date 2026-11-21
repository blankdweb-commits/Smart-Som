import { useCallback, useEffect, useRef, useState } from 'react';
import { supabase } from '../utils/supabase';

// Resilient realtime hook for the Live Lecture room. Mirrors
// useAnonymousRoomRealtime: notice-only broadcast (`lecture` event on
// `lecture:<classroomId>`), Presence for connected count, bounded
// exponential backoff, prior channel removed before re-create, reconcile
// after every re-subscribe, and polling fallback while the socket is down.
// Payloads never carry message content — callers re-read through the
// authorized /lecture/* endpoints.
const BASE_BACKOFF_MS = 1500;
const MAX_BACKOFF_MS = 30000;
const POLL_WHEN_DOWN_MS = 4000;
const HEARTBEAT_MS = 60000;

export function useLectureRoomRealtime({ topic, enabled, sessionId, presenceKey, onEvent, onReconcile }) {
  const [conn, setConn] = useState('connecting');
  const [online, setOnline] = useState(null);
  const [nonce, setNonce] = useState(0);

  const channelRef = useRef(null);
  const onEventRef = useRef(onEvent);
  const onReconcileRef = useRef(onReconcile);
  const connRef = useRef('connecting');
  const retryRef = useRef(0);
  const timerRef = useRef(null);
  const subscribedOnceRef = useRef(false);

  useEffect(() => {
    onEventRef.current = onEvent;
    onReconcileRef.current = onReconcile;
    connRef.current = conn;
  });

  const retry = useCallback(() => {
    retryRef.current = 0;
    setNonce((n) => n + 1);
  }, []);

  useEffect(() => {
    if (!enabled || !topic || !supabase) {
      setConn(supabase ? 'connecting' : 'offline');
      return undefined;
    }
    let cancelled = false;
    subscribedOnceRef.current = false;

    const previous = channelRef.current;
    channelRef.current = null;
    if (previous) supabase.removeChannel(previous);

    const scheduleReconnect = () => {
      if (cancelled) return;
      retryRef.current += 1;
      const delay = Math.min(MAX_BACKOFF_MS, BASE_BACKOFF_MS * 2 ** (retryRef.current - 1));
      setConn(retryRef.current >= 3 ? 'reconnecting' : 'connecting');
      timerRef.current = setTimeout(() => {
        if (!cancelled) setNonce((n) => n + 1);
      }, delay);
    };

    const channel = supabase.channel(topic, {
      config: { presence: { key: presenceKey || `guest:${Math.random().toString(36).slice(2, 10)}` } },
    });
    channelRef.current = channel;

    channel
      .on('broadcast', { event: 'lecture' }, ({ payload }) => {
        onEventRef.current?.(payload?.type || 'unknown', payload);
      })
      .on('presence', { event: 'sync' }, () => {
        if (cancelled) return;
        const state = channel.presenceState();
        const members = Object.keys(state || {}).filter((key) => key.startsWith('m:'));
        setOnline(members.length);
      })
      .subscribe((status) => {
        if (cancelled) return;
        if (status === 'SUBSCRIBED') {
          retryRef.current = 0;
          connRef.current = 'live';
          setConn('live');
          channel.track({ at: Date.now() }).catch(() => {});
          if (subscribedOnceRef.current) onReconcileRef.current?.('resubscribed');
          subscribedOnceRef.current = true;
        } else if (status === 'CHANNEL_ERROR' || status === 'TIMED_OUT' || status === 'CLOSED') {
          scheduleReconnect();
        }
      });

    return () => {
      cancelled = true;
      if (timerRef.current) clearTimeout(timerRef.current);
      if (channelRef.current === channel) channelRef.current = null;
      supabase.removeChannel(channel);
    };
  }, [enabled, topic, sessionId, presenceKey, nonce]);

  useEffect(() => {
    if (!enabled) return undefined;
    const fast = setInterval(() => {
      if (connRef.current !== 'live') onReconcileRef.current?.('poll');
    }, POLL_WHEN_DOWN_MS);
    const slow = setInterval(() => {
      if (connRef.current === 'live') onReconcileRef.current?.('heartbeat');
    }, HEARTBEAT_MS);
    return () => {
      clearInterval(fast);
      clearInterval(slow);
    };
  }, [enabled]);

  return { conn, online, retry };
}

export default useLectureRoomRealtime;
