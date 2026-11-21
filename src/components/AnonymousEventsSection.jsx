import React, { useEffect, useState } from 'react';
import { Link } from 'react-router-dom';
import { useAppContext } from '../context/AppContext';
import { listLiveEvents, liveEventError } from '../utils/liveEventsApi';
import { Calendar, Clock, RefreshCw, Users } from './Icons';

const STATUS_LABEL = {
  live: 'Live now',
  scheduled: 'Upcoming',
  draft: 'Draft',
  closed: 'Closed',
  cancelled: 'Cancelled',
};

const STATUS_DOT = {
  live: 'bg-emerald-400',
  scheduled: 'bg-amber-400',
  draft: 'bg-slate-400',
  closed: 'bg-slate-500',
  cancelled: 'bg-rose-400',
};

export default function AnonymousEventsSection({ from = '/community', compact = false }) {
  const { session } = useAppContext();
  const [events, setEvents] = useState([]);
  const [loading, setLoading] = useState(true);
  const [error, setError] = useState(null);
  const [reloadToken, setReloadToken] = useState(0);

  useEffect(() => {
    if (!session) {
      setLoading(false);
      return undefined;
    }
    let cancelled = false;
    const load = async () => {
      try {
        setLoading(true);
        const res = await listLiveEvents(session);
        if (!cancelled) {
          setEvents(res.events || []);
          setError(null);
        }
      } catch (err) {
        if (!cancelled) setError(liveEventError(err));
      } finally {
        if (!cancelled) setLoading(false);
      }
    };
    load();
    const t = setInterval(load, 30000);
    return () => { cancelled = true; clearInterval(t); };
  }, [session, reloadToken]);

  if (!session) return null;

  const visible = events.filter((e) => e.status !== 'closed' && e.status !== 'cancelled');
  const closedCount = events.length - visible.length;

  if (compact && !loading && visible.length === 0) return null;

  const retry = () => { setError(null); setReloadToken((t) => t + 1); };

  if (!compact) {
    return (
      <section aria-label="Anonymous live events" className="bg-white dark:bg-slate-800 rounded-[2rem] border border-slate-100 dark:border-slate-700 p-5 shadow-clinical">
        <div className="flex items-center justify-between mb-3">
          <h2 className="text-sm font-black uppercase tracking-widest text-slate-700 dark:text-slate-300 flex items-center gap-2">
            <Calendar size={15} /> Anonymous Live Events
          </h2>
          <button type="button" onClick={retry} className="flex items-center gap-1.5 text-[10px] font-black uppercase tracking-widest text-polynurse-600 dark:text-polynurse-400">
            <RefreshCw size={12} className={loading ? 'animate-spin' : ''} /> Refresh
          </button>
        </div>
        {error ? (
          <div className="rounded-2xl border border-rose-200 dark:border-rose-900/30 bg-rose-50 dark:bg-rose-900/10 p-3">
            <p className="text-xs font-bold text-rose-700 dark:text-rose-400">{error.message}</p>
            <button type="button" onClick={retry} className="mt-2 text-[10px] font-black uppercase tracking-widest text-rose-600 dark:text-rose-300">Retry</button>
          </div>
        ) : loading && events.length === 0 ? (
          <p className="text-xs font-bold text-slate-400 py-4 text-center">Loading events…</p>
        ) : visible.length === 0 ? (
          <div className="py-2">
            <p className="text-xs font-bold text-slate-400">No live events right now.</p>
            <Link to="/anonymous" state={{ from }} className="inline-block mt-2 text-[10px] font-black uppercase tracking-widest text-polynurse-600 dark:text-polynurse-400">Open Anonymous Room</Link>
          </div>
        ) : (
          <ul className="space-y-2">
            {visible.map((e) => (
              <li key={e.id}>
                <Link to={`/live-events/${e.id}`} state={{ from }} className="flex items-center gap-3 p-3 rounded-2xl border border-slate-200 dark:border-slate-700 hover:border-polynurse-300 transition">
                  <span className={`w-2 h-2 rounded-full shrink-0 ${STATUS_DOT[e.status] || STATUS_DOT.scheduled}`} />
                  <span className="flex-1 min-w-0">
                    <span className="block text-sm font-black text-slate-900 dark:text-white truncate">{e.title}</span>
                    <span className="block text-[10px] font-bold text-slate-400 mt-0.5">
                      {STATUS_LABEL[e.status] || 'Event'}
                      {e.end_at ? ` · ends ${new Date(e.end_at).toLocaleString([], { month: '2-digit', day: '2-digit', hour: '2-digit', minute: '2-digit' })}` : ''}
                      {typeof e.participant_count === 'number' ? ` · ${e.participant_count} here` : ''}
                    </span>
                  </span>
                  <span className="text-[10px] font-black uppercase tracking-widest text-polynurse-600 dark:text-polynurse-400 shrink-0">{e.status === 'live' ? 'Join' : e.status === 'scheduled' ? 'RSVP' : 'View'}</span>
                </Link>
              </li>
            ))}
          </ul>
        )}
        {closedCount > 0 ? (
          <Link to="/live-events" state={{ from }} className="inline-block mt-3 text-[10px] font-black uppercase tracking-widest text-slate-400">View {closedCount} closed</Link>
        ) : null}
      </section>
    );
  }

  return (
    <div className="flex flex-wrap items-center gap-1.5 mt-1">
      {error ? (
        <button type="button" onClick={retry} className="inline-flex items-center gap-1 text-[9px] font-black uppercase tracking-widest text-rose-400">
          <RefreshCw size={9} /> Events unavailable — Retry
        </button>
      ) : (
        visible.map((e) => (
          <Link key={e.id} to={`/live-events/${e.id}`} state={{ from }} className="inline-flex items-center gap-1.5 px-2 py-1 rounded-full border border-slate-700 bg-slate-900/80 text-[9px] font-black uppercase tracking-widest text-slate-200 hover:border-emerald-500/50">
            <span className={`w-1.5 h-1.5 rounded-full ${STATUS_DOT[e.status] || STATUS_DOT.scheduled}`} />
            {e.title}
            <span className="text-slate-400">{STATUS_LABEL[e.status] || ''}</span>
          </Link>
        ))
      )}
    </div>
  );
}
