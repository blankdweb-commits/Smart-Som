import React, { useCallback, useEffect, useRef, useState } from 'react';
import { useNavigate, useLocation } from 'react-router-dom';
import { useAppContext } from '../context/AppContext';
import {
  lectureBootstrap, classroomCreate, classroomsList, classroomGet, classroomMembers,
  classroomState, inviteClaim, inviteCreate, profileGet, profileSet,
  sessionStart, sessionEnd, joinLive, presenceSet, chatPage, chatSend,
  stageSet, stageClear, stageCall, handSet, cantHear, markKeyPoint,
  pollOpen, pollVote, pollClose, quizOpen, quizAnswer, quizClose,
  classroomSetMember, classroomCancel, classroomRefund, noteDraft, lectureError,
} from '../utils/lectureApi';
import { useLectureRoomRealtime } from '../hooks/useLectureRoomRealtime';
import { preflightAudio, audioStatus } from '../utils/lectureAudio';
import LectureNotes from './lecture/LectureNotes';
import { resolveStorageUrl } from '../utils/supabase';
import { replaceUserImage, validateImageFile } from '../utils/imageUpload';
import {
  ArrowRight, Radio, Mic, Volume2, ChevronLeft, Users, Clock, Send,
  RefreshCw, Loader2, Copy, Check, X, Shield, User, Plus, Trash2,
} from '../components/Icons';

const REFUND_COPY = 'No refunds, unless the lecture does not happen.';

const fmtClock = (ms) => {
  const total = Math.max(0, Math.floor(ms / 1000));
  const h = Math.floor(total / 3600);
  const m = Math.floor((total % 3600) / 60);
  const s = total % 60;
  const pad = (n) => String(n).padStart(2, '0');
  return h > 0 ? `${h}:${pad(m)}:${pad(s)}` : `${pad(m)}:${pad(s)}`;
};

function ProfileGate({ onDone }) {
  const { session } = useAppContext();
  const [name, setName] = useState('');
  const [photoUrl, setPhotoUrl] = useState('');
  const [busy, setBusy] = useState(false);
  const [error, setError] = useState(null);
  const [checking, setChecking] = useState(true);

  useEffect(() => {
    let cancelled = false;
    (async () => {
      try {
        const res = await profileGet(session);
        if (!cancelled && res?.profile) {
          const ready = res.profile.photoReady || res.profile.photo_ready;
          const url = res.profile.photoUrl || res.profile.photo_url || '';
          if (ready && resolveStorageUrl(url)) onDone();
          else { setName(res.profile.display_name || ''); setPhotoUrl(url); setChecking(false); }
        } else if (!cancelled) setChecking(false);
      } catch {
        if (!cancelled) setChecking(false);
      }
    })();
    return () => { cancelled = true; };
  }, [session, onDone]);

  if (checking) return <div className="py-10 text-center"><Loader2 className="animate-spin mx-auto" size={24} /></div>;

  const uploadPhoto = async (file) => {
    if (!file) return;
    const validationError = validateImageFile(file);
    if (validationError) {
      setError({ message: validationError });
      return;
    }
    setBusy(true);
    setError(null);
    const previousPhoto = photoUrl;
    try {
      const uploaded = await replaceUserImage({
        userId: session?.user?.id,
        file,
        folder: 'lecture-profile',
        bucket: 'uploads',
        previousPath: previousPhoto,
      });
      setPhotoUrl(uploaded.path);
    } catch (err) {
      setPhotoUrl(previousPhoto);
      setError({ message: 'Photo upload failed: ' + (err.message || 'unknown') });
    } finally {
      setBusy(false);
    }
  };

  const save = async () => {
    setBusy(true);
    setError(null);
    try {
      await profileSet(session, name.trim(), photoUrl || null);
      onDone();
    } catch (err) {
      setError(lectureError(err));
    } finally {
      setBusy(false);
    }
  };

  return (
    <div className="max-w-md mx-auto rounded-[2rem] border border-slate-200 dark:border-slate-700 bg-white dark:bg-slate-800 p-6 space-y-4">
      <h2 className="text-lg font-black text-slate-900 dark:text-white">Set up your lecture profile</h2>
      <p className="text-sm text-slate-500">Your display name and photo are shown in the classroom. The photo is required before you can join a live lecture.</p>
      <input value={name} onChange={(e) => setName(e.target.value)} placeholder="Display name (2–40 chars)" maxLength={40} className="w-full rounded-xl border border-slate-200 dark:border-slate-700 bg-transparent px-3 py-2 text-sm" />
      <div>
        <label className="text-xs font-black uppercase tracking-widest text-slate-400">Photo (required)</label>
        <input type="file" accept="image/*" onChange={(e) => uploadPhoto(e.target.files?.[0])} className="block w-full text-xs mt-1" />
        {photoUrl && <img src={resolveStorageUrl(photoUrl)} alt="Profile" className="w-16 h-16 rounded-full object-cover mt-2" onError={(e) => { e.currentTarget.onerror = null; e.currentTarget.style.display = 'none'; }} />}
      </div>
      {error && <p className="text-xs font-bold text-red-500">{error.message}</p>}
      <button disabled={busy || name.trim().length < 2 || !photoUrl} onClick={save} className="w-full px-5 py-3 rounded-2xl bg-polynurse-600 text-white font-black text-xs uppercase tracking-widest disabled:opacity-40">
        {busy ? 'Saving…' : 'Save and continue'}
      </button>
    </div>
  );
}

// ---------------------------------------------------------------------------
// Room: header + Chat / Notes / Students tabs. State is polled + reconciled
// from the server (notice-only realtime); the UI never decides liveness.
// ---------------------------------------------------------------------------
function LectureRoom({ classroomId, initial, onLeave }) {
  const { session } = useAppContext();
  const [room] = useState(initial);
  const [state, setState] = useState(null);
  const [messages, setMessages] = useState([]);
  const [tab, setTab] = useState('chat');
  const [loading, setLoading] = useState(true);
  const [error, setError] = useState(null);
  const [day, setDay] = useState(Date.now());
  const [composer, setComposer] = useState('');
  const [offsetChip, setOffsetChip] = useState(null);
  const [sending, setSending] = useState(false);
  const [handUp, setHandUp] = useState(false);
  const [cantSent, setCantSent] = useState(false);
  const [breakMode, setBreakMode] = useState(false);
  const [pollQ, setPollQ] = useState({ question: '', options: ['', ''], correctIndex: 1 });
  const [quizQ, setQuizQ] = useState({ question: '', options: ['', '', '', ''], correctIndex: 1 });
  const [showPollForm, setShowPollForm] = useState(false);
  const [showQuizForm, setShowQuizForm] = useState(false);
  const [endConfirm, setEndConfirm] = useState(false);
  const [notesTick, setNotesTick] = useState(0);
  const [inviteLink, setInviteLink] = useState('');
  const [copied, setCopied] = useState(false);
  const [cancelReason, setCancelReason] = useState('');
  const [showCancel, setShowCancel] = useState(false);
  const [refundResults, setRefundResults] = useState(null);
  const refreshRef = useRef(null);

  const isOwner = state?.isOwner === true;
  const live = state?.session || null;
  const startedAt = live?.started_at ? new Date(live.started_at).getTime() : null;

  const loadState = useCallback(async (opts) => {
    try {
      if (!opts?.quiet) setLoading(true);
      const s = await classroomState(session, classroomId);
      if (s?.ok) {
        setState(s);
        setError(null);
        if (s.session) {
          const page = await chatPage(session, classroomId, { sessionId: s.session.id }).catch(() => null);
          if (page?.ok) setMessages(page.messages || []);
        }
      }
    } catch (err) {
      if (!opts?.quiet) setError(lectureError(err));
    } finally {
      if (!opts?.quiet) setLoading(false);
    }
  }, [session, classroomId]);

  refreshRef.current = loadState;

  useEffect(() => { loadState(); }, [loadState]);
  useEffect(() => {
    const t = setInterval(() => setDay(Date.now()), 1000);
    return () => clearInterval(t);
  }, []);
  useEffect(() => {
    if (!live) return undefined;
    const t = setInterval(() => loadState({ quiet: true }), 4000);
    return () => clearInterval(t);
  }, [live?.id, loadState]);

  const { conn, online, retry } = useLectureRoomRealtime({
    topic: `lecture:${classroomId}`,
    enabled: !!live,
    sessionId: session?.user?.id,
    presenceKey: `m:${session?.user?.id}`,
    onEvent: () => loadState({ quiet: true }),
    onReconcile: () => loadState({ quiet: true }),
  });

  useEffect(() => {
    if (!live || !session) return undefined;
    presenceSet(session, classroomId, true).catch(() => {});
    const t = setInterval(() => presenceSet(session, classroomId, true).catch(() => {}), 60000);
    return () => {
      clearInterval(t);
      presenceSet(session, classroomId, false).catch(() => {});
    };
  }, [live?.id, session, classroomId]);

  useEffect(() => {
    if (!live) return undefined;
    // Join gate: a student entering a live classroom must satisfy the
    // server-enforced gates (profile/photo). Owner skips it.
    if (isOwner) return undefined;
    joinLive(session, classroomId).catch(() => {});
  }, [live?.id, isOwner, session, classroomId]);

  if (loading && !state) return <div className="py-16 text-center"><Loader2 className="animate-spin mx-auto" size={28} /></div>;
  if (error && !state) {
    return (
      <div className="max-w-md mx-auto py-16 text-center space-y-3">
        <p className="text-sm font-bold text-red-500">{error.message}</p>
        <button onClick={() => loadState()} className="px-4 py-2 rounded-xl bg-polynurse-600 text-white text-xs font-black">Retry</button>
        <button onClick={onLeave} className="block mx-auto text-xs font-black uppercase tracking-widest text-slate-400">Back to classrooms</button>
      </div>
    );
  }

  const send = async () => {
    const text = composer.trim();
    if (!text || sending) return;
    setSending(true);
    try {
      const res = await chatSend(session, classroomId, text, { sessionId: live?.id || null, offsetSeconds: offsetChip });
      setComposer('');
      setOffsetChip(null);
      if (res?.messageId) {
        setMessages((prev) => [...prev, { id: res.messageId, kind: 'text', text, authorId: session.user.id, authorName: 'You', offsetSeconds: offsetChip, createdAt: new Date().toISOString() }]);
      }
      loadState({ quiet: true });
    } catch (err) {
      setError(lectureError(err));
    } finally {
      setSending(false);
    }
  };

  const goLive = async () => {
    setError(null);
    const mic = await preflightAudio();
    if (!mic.ok) {
      setError({ code: 'AUDIO_NOT_CONFIGURED', message: mic.reason });
      return;
    }
    try {
      await sessionStart(session, classroomId);
      loadState();
    } catch (err) {
      setError(lectureError(err));
    }
  };

  const endLive = async () => {
    setEndConfirm(false);
    try {
      // Create the draft while the session is still live so it links to it
      // (and copies marks), then end the session.
      await noteDraftApi();
      await sessionEnd(session, classroomId);
      setBreakMode(false);
      loadState();
      setNotesTick((t) => t + 1);
    } catch (err) {
      setError(lectureError(err));
    }
  };

  const noteDraftApi = async () => noteDraft(session, classroomId, room?.title || '');

  const toggleBreak = async (toBreak) => {
    setBreakMode(toBreak);
    try {
      if (!toBreak) {
        await stageClear(session, classroomId).catch(() => {});
        if (state?.openPoll) await pollClose(session, state.openPoll.id).catch(() => {});
        if (state?.openQuiz) await quizClose(session, state.openQuiz.id).catch(() => {});
      }
      loadState({ quiet: true });
    } catch (err) {
      setError(lectureError(err));
    }
  };

  const staged = (state?.stage || []).filter((s) => s.onStage);
  const hands = (state?.stage || []).filter((s) => s.handRaised && !s.onStage);
  const me = (state?.stage || []).find((s) => s.userId === session?.user?.id);
  const myCalled = me?.calledOn && !me?.onStage;
  const elapsed = startedAt ? fmtClock(day - startedAt) : '00:00';

  return (
    <div className="max-w-3xl mx-auto px-4 sm:px-6 py-6 space-y-4" key={notesTick}>
      <button onClick={onLeave} className="inline-flex items-center gap-2 text-xs font-black uppercase tracking-widest text-slate-400"><ChevronLeft size={16} /> Classrooms</button>

      <header className="rounded-[2rem] border border-slate-200 dark:border-slate-700 bg-white dark:bg-slate-800 p-5 space-y-2">
        <div className="flex items-start justify-between gap-3">
          <div className="min-w-0">
            <h1 className="text-xl font-black text-slate-900 dark:text-white truncate">{room?.title || state?.classroom?.title || 'Lecture'}</h1>
            <p className="text-xs font-bold text-slate-400">
              {room?.ownerProfile?.display_name ? `with ${room.ownerProfile.display_name}` : isOwner ? 'You are the lecturer' : 'Live Lecture'}
              {room?.subject ? ` · ${room.subject}` : ''}
            </p>
          </div>
          <div className="text-right shrink-0">
            {live ? (
              <>
                <span className="inline-flex items-center gap-1.5 text-[10px] font-black uppercase tracking-widest text-red-500"><span className="w-2 h-2 rounded-full bg-red-500 animate-pulse" /> Live</span>
                <p className="text-sm font-black tabular-nums mt-0.5">{elapsed}</p>
                <p className="text-[10px] font-bold text-slate-400 inline-flex items-center gap-1"><Users size={11} /> {online ?? '—'} listening{live.cant_hear_count ? ` · ${live.cant_hear_count} can't hear` : ''}</p>
              </>
            ) : breakMode ? (
              <span className="text-[10px] font-black uppercase tracking-widest text-amber-500">Discussion break</span>
            ) : (
              <span className="text-[10px] font-black uppercase tracking-widest text-slate-400">Not live</span>
            )}
          </div>
        </div>
        {live && (
          <p className="text-[11px] font-bold text-slate-400 inline-flex items-center gap-2">
            <span className={conn === 'live' ? 'text-emerald-500' : 'text-amber-500'}>{conn === 'live' ? 'Connected' : conn === 'offline' ? 'Offline — polling' : 'Reconnecting…'}</span>
            {conn !== 'live' && <button onClick={retry} className="font-black uppercase tracking-widest text-polynurse-600">Retry</button>}
          </p>
        )}
        {error && <p className="text-xs font-bold text-red-500">{error.message}</p>}

        <div className="flex flex-wrap gap-2 pt-1">
          {isOwner && !live && (
            <button onClick={goLive} className="inline-flex items-center gap-2 px-5 py-2.5 rounded-xl bg-red-600 text-white font-black text-xs uppercase tracking-widest">
              <Mic size={14} /> Go Live
            </button>
          )}
          {isOwner && live && !breakMode && (
            <>
              <button onClick={() => toggleBreak(true)} className="px-4 py-2.5 rounded-xl bg-amber-500 text-white font-black text-xs uppercase tracking-widest">Discussion break</button>
              <button onClick={() => setEndConfirm(true)} className="px-4 py-2.5 rounded-xl bg-slate-900 text-white dark:bg-white dark:text-slate-900 font-black text-xs uppercase tracking-widest">End Live</button>
            </>
          )}
          {isOwner && live && breakMode && (
            <>
              <button onClick={() => toggleBreak(false)} className="px-4 py-2.5 rounded-xl bg-emerald-600 text-white font-black text-xs uppercase tracking-widest">Resume lecture</button>
              <button onClick={() => setEndConfirm(true)} className="px-4 py-2.5 rounded-xl bg-slate-900 text-white dark:bg-white dark:text-slate-900 font-black text-xs uppercase tracking-widest">End Live</button>
            </>
          )}
          {!isOwner && live && (
            <>
              <button
                disabled={cantSent}
                onClick={async () => { try { await cantHear(session, live.id); setCantSent(true); } catch (err) { setError(lectureError(err)); } }}
                className="px-4 py-2.5 rounded-xl border border-amber-300 text-amber-700 dark:text-amber-300 font-black text-xs uppercase tracking-widest disabled:opacity-40"
              >
                {cantSent ? 'Reported' : "Can't hear you"}
              </button>
              {breakMode && (
                <button
                  onClick={async () => { try { await handSet(session, classroomId, !handUp); setHandUp(!handUp); } catch (err) { setError(lectureError(err)); } }}
                  className={`px-4 py-2.5 rounded-xl font-black text-xs uppercase tracking-widest ${handUp ? 'bg-amber-500 text-white' : 'border border-slate-300 dark:border-slate-600'}`}
                >
                  {handUp ? 'Lower hand' : 'Raise hand'}
                </button>
              )}
            </>
          )}
          {isOwner && live && (
            <button onClick={async () => { try { await markKeyPoint(session, classroomId, live.id, 'Key point'); loadState({ quiet: true }); } catch (err) { setError(lectureError(err)); } }} className="px-4 py-2.5 rounded-xl border border-slate-300 dark:border-slate-600 font-black text-xs uppercase tracking-widest">Mark key point</button>
          )}
        </div>
        <p className="text-[11px] text-slate-400">{audioStatus().reason}</p>

        {myCalled && (
          <div className="rounded-2xl bg-polynurse-50 dark:bg-polynurse-900/30 border border-polynurse-200 dark:border-polynurse-800 p-4">
            <p className="text-sm font-black text-slate-900 dark:text-white">You are up — the lecturer called on you. Your voice may be included in the replay.</p>
            <div className="flex gap-2 mt-2">
              <button onClick={async () => { try { await stageSet(session, classroomId, session.user.id, { onStage: true }); loadState({ quiet: true }); } catch (err) { setError(lectureError(err)); } }} className="px-4 py-2 rounded-xl bg-polynurse-600 text-white text-xs font-black">Speak</button>
              <button onClick={async () => { try { await stageSet(session, classroomId, session.user.id, { onStage: false }); loadState({ quiet: true }); } catch (err) { setError(lectureError(err)); } }} className="px-4 py-2 rounded-xl border border-slate-300 dark:border-slate-600 text-xs font-black">Can't speak now</button>
            </div>
          </div>
        )}
      </header>

      {endConfirm && (
        <div className="rounded-[2rem] border border-rose-200 dark:border-rose-900/50 bg-rose-50 dark:bg-rose-900/10 p-5 space-y-3">
          <h3 className="font-black text-slate-900 dark:text-white">End this live session?</h3>
          <p className="text-sm text-slate-600 dark:text-slate-300">Ending creates a <strong>draft</strong> lecture note for your review. Students cannot access it until you release it. Polls and quizzes close.</p>
          <div className="flex gap-2">
            <button onClick={endLive} className="px-4 py-2.5 rounded-xl bg-red-600 text-white text-xs font-black">End Live</button>
            <button onClick={() => setEndConfirm(false)} className="px-4 py-2.5 rounded-xl border border-slate-300 dark:border-slate-600 text-xs font-black">Keep going</button>
          </div>
        </div>
      )}

      <nav className="flex gap-1.5" aria-label="Classroom tabs">
        {['chat', 'notes', 'students'].map((t) => (
          <button key={t} onClick={() => setTab(t)} className={`flex-1 py-2.5 rounded-xl text-xs font-black uppercase tracking-widest ${tab === t ? 'bg-slate-900 text-white dark:bg-white dark:text-slate-900' : 'border border-slate-200 dark:border-slate-700 text-slate-500'}`}>
            {t}
          </button>
        ))}
      </nav>

      {tab === 'chat' && (
        <div className="space-y-4">
          {live && breakMode && isOwner && (
            <div className="rounded-[2rem] border border-slate-200 dark:border-slate-700 bg-white dark:bg-slate-800 p-4 space-y-3">
              <h3 className="text-xs font-black uppercase tracking-widest text-slate-400">Discussion break tools</h3>
              <div className="flex flex-wrap gap-2">
                <button onClick={() => { setShowPollForm(!showPollForm); setShowQuizForm(false); }} className="px-4 py-2 rounded-xl bg-polynurse-600 text-white text-xs font-black">Live poll</button>
                <button onClick={() => { setShowQuizForm(!showQuizForm); setShowPollForm(false); }} className="px-4 py-2 rounded-xl bg-polynurse-600 text-white text-xs font-black">Live quiz</button>
              </div>
              {showPollForm && (
                <div className="space-y-2">
                  <input value={pollQ.question} onChange={(e) => setPollQ({ ...pollQ, question: e.target.value })} placeholder="Poll question" className="w-full rounded-xl border border-slate-200 dark:border-slate-700 bg-transparent px-3 py-2 text-sm" />
                  {pollQ.options.map((o, i) => (
                    <div key={i} className="flex items-center gap-2">
                      <input type="radio" name="poll-correct" checked={pollQ.correctIndex === i + 1} onChange={() => setPollQ({ ...pollQ, correctIndex: i + 1 })} />
                      <input value={o} onChange={(e) => setPollQ({ ...pollQ, options: pollQ.options.map((x, j) => (j === i ? e.target.value : x)) })} placeholder={`Option ${i + 1}`} className="flex-1 min-w-0 rounded-lg border border-slate-200 dark:border-slate-700 bg-transparent px-2 py-1 text-sm" />
                    </div>
                  ))}
                  {pollQ.options.length < 3 && <button onClick={() => setPollQ({ ...pollQ, options: [...pollQ.options, ''] })} className="text-[10px] font-black uppercase tracking-widest text-polynurse-600">Add option (max 3)</button>}
                  <button
                    onClick={async () => {
                      const opts = pollQ.options.map((o) => o.trim()).filter(Boolean);
                      if (!pollQ.question.trim() || opts.length < 2) return;
                      try { await pollOpen(session, classroomId, pollQ.question.trim(), opts, pollQ.correctIndex); setShowPollForm(false); setPollQ({ question: '', options: ['', ''], correctIndex: 1 }); loadState({ quiet: true }); }
                      catch (err) { setError(lectureError(err)); }
                    }}
                    className="px-4 py-2 rounded-xl bg-emerald-600 text-white text-xs font-black"
                  >Start poll</button>
                </div>
              )}
              {showQuizForm && (
                <div className="space-y-2">
                  <input value={quizQ.question} onChange={(e) => setQuizQ({ ...quizQ, question: e.target.value })} placeholder="Quiz question" className="w-full rounded-xl border border-slate-200 dark:border-slate-700 bg-transparent px-3 py-2 text-sm" />
                  {quizQ.options.map((o, i) => (
                    <div key={i} className="flex items-center gap-2">
                      <input type="radio" name="quiz-correct" checked={quizQ.correctIndex === i + 1} onChange={() => setQuizQ({ ...quizQ, correctIndex: i + 1 })} />
                      <input value={o} onChange={(e) => setQuizQ({ ...quizQ, options: quizQ.options.map((x, j) => (j === i ? e.target.value : x)) })} placeholder={`Option ${i + 1}`} className="flex-1 min-w-0 rounded-lg border border-slate-200 dark:border-slate-700 bg-transparent px-2 py-1 text-sm" />
                    </div>
                  ))}
                  <button
                    onClick={async () => {
                      const opts = quizQ.options.map((o) => o.trim());
                      if (!quizQ.question.trim() || opts.some((o) => !o)) return;
                      try {
                        await quizOpen(session, classroomId, [{ question: quizQ.question.trim(), options: opts, correctIndex: quizQ.correctIndex }], 20);
                        setShowQuizForm(false); setQuizQ({ question: '', options: ['', '', '', ''], correctIndex: 1 }); loadState({ quiet: true });
                      } catch (err) { setError(lectureError(err)); }
                    }}
                    className="px-4 py-2 rounded-xl bg-emerald-600 text-white text-xs font-black"
                  >Start quiz</button>
                </div>
              )}
            </div>
          )}

          {state?.openPoll && (
            <div className="rounded-[2rem] border border-polynurse-200 dark:border-polynurse-800 bg-white dark:bg-slate-800 p-4 space-y-2">
              <h3 className="text-xs font-black uppercase tracking-widest text-polynurse-600">Live poll</h3>
              <p className="font-bold text-slate-900 dark:text-white">{state.openPoll.question}</p>
              <div className="space-y-1.5">
                {(state.openPoll.options || []).map((o, i) => {
                  const n = i + 1;
                  const count = state.openPoll.tally?.[n] || 0;
                  const total = state.openPoll.total || 0;
                  const mine = state.openPoll.myVote === n;
                  const pctN = total ? Math.round((count / total) * 100) : 0;
                  return (
                    <button
                      key={n}
                      disabled={!!state.openPoll.myVote && !isOwner}
                      onClick={async () => { try { await pollVote(session, state.openPoll.id, n); loadState({ quiet: true }); } catch (err) { setError(lectureError(err)); } }}
                      className={`w-full text-left px-3 py-2 rounded-xl border text-sm font-medium ${mine ? 'border-emerald-400 bg-emerald-50 dark:bg-emerald-900/20' : 'border-slate-200 dark:border-slate-700'}`}
                    >
                      {o} {state.openPoll.myVote ? <span className="float-right text-xs font-black">{pctN}% ({count})</span> : null}
                    </button>
                  );
                })}
              </div>
              {isOwner && <button onClick={async () => { try { await pollClose(session, state.openPoll.id); loadState({ quiet: true }); } catch (err) { setError(lectureError(err)); } }} className="px-4 py-2 rounded-xl border border-slate-300 dark:border-slate-600 text-xs font-black">Close poll</button>}
            </div>
          )}

          {state?.openQuiz && (
            <div className="rounded-[2rem] border border-polynurse-200 dark:border-polynurse-800 bg-white dark:bg-slate-800 p-4 space-y-2">
              <h3 className="text-xs font-black uppercase tracking-widest text-polynurse-600">Live quiz</h3>
              {(state.openQuiz.questions || []).map((q) => {
                const answered = (state.openQuiz.answeredIds || []).includes(q.id);
                return (
                  <div key={q.id} className="space-y-1.5">
                    <p className="font-bold text-slate-900 dark:text-white">{q.question}</p>
                    {(q.options || []).map((o, i) => (
                      <button
                        key={i}
                        disabled={answered && !isOwner}
                        onClick={async () => { try { const r = await quizAnswer(session, state.openQuiz.id, q.id, i + 1); alert(r.correct ? 'Correct!' : `Not quite — correct answer is option ${r.correctIndex}.`); loadState({ quiet: true }); } catch (err) { setError(lectureError(err)); } }}
                        className="block w-full text-left px-3 py-2 rounded-xl border border-slate-200 dark:border-slate-700 text-sm"
                      >
                        {o}
                      </button>
                    ))}
                    {answered && !isOwner && <p className="text-[11px] font-bold text-slate-400">Answer recorded — one answer per question.</p>}
                  </div>
                );
              })}
              {isOwner && <button onClick={async () => { try { await quizClose(session, state.openQuiz.id); loadState({ quiet: true }); } catch (err) { setError(lectureError(err)); } }} className="px-4 py-2 rounded-xl border border-slate-300 dark:border-slate-600 text-xs font-black">Close quiz</button>}
            </div>
          )}

          <div className="rounded-[2rem] border border-slate-200 dark:border-slate-700 bg-white dark:bg-slate-800 p-4">
            <h3 className="text-xs font-black uppercase tracking-widest text-slate-400 mb-3">Chat</h3>
            {messages.length === 0 ? (
              <p className="text-xs font-bold text-slate-400 py-4 text-center">No messages yet.</p>
            ) : (
              <ul className="space-y-2 max-h-80 overflow-y-auto">
                {messages.map((m) => (
                  <li key={m.id} className="flex gap-2.5">
                    <span className="w-7 h-7 rounded-full bg-polynurse-100 dark:bg-polynurse-900/40 text-polynurse-700 dark:text-polynurse-300 flex items-center justify-center text-[10px] font-black shrink-0 overflow-hidden">
                      {m.authorName ? m.authorName.slice(0, 1).toUpperCase() : '?'}
                    </span>
                    <span className="min-w-0">
                      <span className="block text-[10px] font-black text-slate-400">{m.authorName || 'Scholar'}{m.offsetSeconds != null ? ` · ${fmtClock(m.offsetSeconds * 1000)}` : ''}</span>
                      <span className={`block text-sm break-words ${m.kind !== 'text' ? 'font-bold text-slate-400 italic' : 'text-slate-800 dark:text-slate-100'}`}>{m.text}</span>
                    </span>
                  </li>
                ))}
              </ul>
            )}
            <div className="flex gap-2 mt-3">
              <input
                value={composer}
                onChange={(e) => setComposer(e.target.value)}
                onKeyDown={(e) => { if (e.key === 'Enter') send(); }}
                maxLength={240}
                placeholder={live ? 'Message the classroom…' : 'Chat opens when the lecture is live'}
                disabled={!live || sending}
                className="flex-1 min-w-0 rounded-xl border border-slate-200 dark:border-slate-700 bg-transparent px-3 py-2 text-sm disabled:opacity-40"
              />
              <button onClick={send} disabled={!live || sending || !composer.trim()} className="px-4 py-2 rounded-xl bg-polynurse-600 text-white font-black text-xs disabled:opacity-40 inline-flex items-center gap-1"><Send size={13} /> Send</button>
            </div>
            {!isOwner && live && (
              <button onClick={() => { setOffsetChip(startedAt ? Math.max(0, Math.floor((Date.now() - startedAt) / 1000)) : null); }} className="mt-2 text-[10px] font-black uppercase tracking-widest text-polynurse-600">
                {offsetChip != null ? `Question about ${fmtClock(offsetChip * 1000)} — tap Send` : 'Add timestamp to my question'}
              </button>
            )}
          </div>

          {live && (
            <div className="rounded-[2rem] border border-slate-200 dark:border-slate-700 bg-white dark:bg-slate-800 p-4 space-y-2">
              <h3 className="text-xs font-black uppercase tracking-widest text-slate-400">Stage ({staged.length}/5) · Hands ({hands.length})</h3>
              {staged.length === 0 && hands.length === 0 ? (
                <p className="text-xs font-bold text-slate-400">No one on stage. Hands raised during a break appear here.</p>
              ) : (
                <ul className="space-y-1.5">
                  {staged.map((s) => (
                    <li key={s.userId} className="flex items-center gap-2 text-sm">
                      <span className="flex-1 min-w-0 truncate font-bold">{s.displayName}{s.muted ? ' (muted)' : ''}</span>
                      {isOwner && (
                        <>
                          <button onClick={async () => { try { await stageSet(session, classroomId, s.userId, { muted: !s.muted }); loadState({ quiet: true }); } catch (err) { setError(lectureError(err)); } }} className="px-2.5 py-1 rounded-lg border border-slate-300 dark:border-slate-600 text-[10px] font-black">{s.muted ? 'Unmute' : 'Mute'}</button>
                          <button onClick={async () => { try { await stageSet(session, classroomId, s.userId, { onStage: false }); loadState({ quiet: true }); } catch (err) { setError(lectureError(err)); } }} className="px-2.5 py-1 rounded-lg border border-rose-300 text-rose-500 text-[10px] font-black">Remove</button>
                        </>
                      )}
                    </li>
                  ))}
                  {hands.map((s) => (
                    <li key={s.userId} className="flex items-center gap-2 text-sm">
                      <span className="flex-1 min-w-0 truncate">✋ {s.displayName}</span>
                      {isOwner && <button onClick={async () => { try { await stageCall(session, classroomId, s.userId); loadState({ quiet: true }); } catch (err) { setError(lectureError(err)); } }} className="px-2.5 py-1 rounded-lg bg-polynurse-600 text-white text-[10px] font-black">Call on</button>}
                    </li>
                  ))}
                </ul>
              )}
              {isOwner && staged.length > 0 && <button onClick={async () => { try { await stageSet(session, classroomId, staged[0].userId, { muted: true }); loadState({ quiet: true }); } catch (err) { setError(lectureError(err)); } }} className="text-[10px] font-black uppercase tracking-widest text-slate-400">Mute all speakers</button>}
            </div>
          )}
        </div>
      )}

      {tab === 'notes' && (
        <div className="rounded-[2rem] border border-slate-200 dark:border-slate-700 bg-white dark:bg-slate-800 p-4">
          <LectureNotes classroomId={classroomId} isOwner={isOwner} onChanged={() => setNotesTick((t) => t + 1)} />
        </div>
      )}

      {tab === 'students' && (
        <StudentsTab classroomId={classroomId} isOwner={isOwner} session={session} onError={(e) => setError(e)} />
      )}

      {isOwner && (
        <div className="rounded-[2rem] border border-slate-200 dark:border-slate-700 bg-white dark:bg-slate-800 p-4 space-y-3">
          <h3 className="text-xs font-black uppercase tracking-widest text-slate-400">Invites & admin</h3>
          <div className="flex flex-wrap gap-2">
            <button
              onClick={async () => {
                try {
                  const res = await inviteCreate(session, classroomId, 200, 30);
                  if (res?.code) {
                    setInviteLink(`${window.location.origin}/lecture?invite=${res.code}`);
                    setCopied(false);
                  }
                } catch (err) { setError(lectureError(err)); }
              }}
              className="px-4 py-2 rounded-xl bg-polynurse-600 text-white text-xs font-black"
            >Create invite link</button>
            {inviteLink && (
              <button onClick={async () => { try { await navigator.clipboard.writeText(inviteLink); setCopied(true); } catch { setCopied(false); } }} className="px-4 py-2 rounded-xl border border-slate-300 dark:border-slate-600 text-xs font-black inline-flex items-center gap-1">
                {copied ? <Check size={12} /> : <Copy size={12} />} {copied ? 'Copied!' : inviteLink}
              </button>
            )}
            <button onClick={() => setShowCancel(!showCancel)} className="px-4 py-2 rounded-xl border border-rose-300 text-rose-500 text-xs font-black">Cancel classroom…</button>
          </div>
          {showCancel && (
            <div className="space-y-2">
              <p className="text-xs text-slate-500">{REFUND_COPY} Cancelling is only possible before the first live session.</p>
              <input value={cancelReason} onChange={(e) => setCancelReason(e.target.value)} placeholder="Reason (optional)" className="w-full rounded-xl border border-slate-200 dark:border-slate-700 bg-transparent px-3 py-2 text-sm" />
              <div className="flex gap-2">
                <button onClick={async () => { try { await classroomCancel(session, classroomId, cancelReason.trim() || null); onLeave(); } catch (err) { setError(lectureError(err)); } }} className="px-4 py-2 rounded-xl bg-red-600 text-white text-xs font-black">Cancel classroom</button>
                <button onClick={async () => { try { const r = await classroomRefund(session, classroomId); setRefundResults(r.results || []); } catch (err) { setError(lectureError(err)); } }} className="px-4 py-2 rounded-xl bg-slate-900 text-white dark:bg-white dark:text-slate-900 text-xs font-black">Refund all paid seats</button>
              </div>
              {refundResults && <p className="text-xs font-bold text-slate-500">{refundResults.length} charge(s) processed: {refundResults.map((r) => `${r.reference} → ${r.refundState}`).join(', ')}</p>}
            </div>
          )}
        </div>
      )}
    </div>
  );
}

function StudentsTab({ classroomId, isOwner, session, onError }) {
  const [members, setMembers] = useState([]);
  const [loading, setLoading] = useState(true);

  const load = useCallback(async () => {
    try {
      setLoading(true);
      const res = await classroomMembers(session, classroomId);
      if (res?.ok) setMembers(res.members || []);
    } catch (err) {
      onError(lectureError(err));
    } finally {
      setLoading(false);
    }
  }, [session, classroomId]);

  useEffect(() => { load(); }, [load]);

  if (loading) return <div className="py-8 text-center"><Loader2 className="animate-spin mx-auto" size={22} /></div>;

  const act = async (memberId, action) => {
    try {
      await classroomSetMember(session, classroomId, memberId, action);
      load();
    } catch (err) {
      onError(lectureError(err));
    }
  };

  return (
    <div className="rounded-[2rem] border border-slate-200 dark:border-slate-700 bg-white dark:bg-slate-800 p-4 space-y-3">
      <div className="flex items-center justify-between">
        <h3 className="text-xs font-black uppercase tracking-widest text-slate-400 inline-flex items-center gap-2"><Users size={13} /> Students ({members.length})</h3>
        <button onClick={load} className="flex items-center gap-1 text-[10px] font-black uppercase tracking-widest text-polynurse-600"><RefreshCw size={12} /> Refresh</button>
      </div>
      {isOwner && members.length > 0 && (
        <button
          onClick={async () => {
            const text = members.map((m) => `- ${m.displayName} (${m.role})`).join('\n');
            try { await navigator.clipboard.writeText(`Attendance — ${members.length} enrolled\n${text}`); } catch { /* clipboard unavailable */ }
          }}
          className="px-3 py-1.5 rounded-xl border border-slate-300 dark:border-slate-600 text-[10px] font-black uppercase tracking-widest"
        >Copy attendance</button>
      )}
      <ul className="space-y-1.5">
        {members.map((m) => (
          <li key={m.userId} className="flex items-center gap-2.5 text-sm">
            {m.avatarUrl ? (
              <img src={resolveStorageUrl(m.avatarUrl)} alt="" className="w-7 h-7 rounded-full object-cover shrink-0" onError={(e) => { e.currentTarget.style.display = 'none'; e.currentTarget.nextElementSibling?.classList.remove('hidden'); }} />
            ) : null}
            <span className={`${m.avatarUrl ? 'hidden' : ''} w-7 h-7 rounded-full bg-polynurse-100 dark:bg-polynurse-900/40 text-polynurse-700 dark:text-polynurse-300 flex items-center justify-center text-[10px] font-black shrink-0`}>{m.displayName.slice(0, 1).toUpperCase()}</span>
            <span className="flex-1 min-w-0 truncate font-bold">{m.displayName}{m.role === 'owner' ? ' (lecturer)' : ''}</span>
            {isOwner && m.role !== 'owner' && (
              <>
                <button onClick={() => act(m.userId, 'remove')} className="px-2.5 py-1 rounded-lg border border-rose-300 text-rose-500 text-[10px] font-black">Remove</button>
              </>
            )}
          </li>
        ))}
        {members.length === 0 && <li className="text-xs font-bold text-slate-400">No students yet.</li>}
      </ul>
      <p className="text-[11px] text-slate-400">Removing a student only affects this classroom — it never removes their paid access or bans their account. Blocked seats cannot re-enter this classroom.</p>
    </div>
  );
}

// ---------------------------------------------------------------------------
// Hub: classrooms list + create + invite claim + profile gate.
// ---------------------------------------------------------------------------
const Lecture = () => {
  const { session } = useAppContext();
  const navigate = useNavigate();
  const location = useLocation();
  const canGoBack = (location.state && location.state.idx > 0) || (typeof window !== 'undefined' && window.history.length > 1);
  const goBack = () => { if (canGoBack) navigate(-1); else navigate('/dashboard', { replace: true }); };

  const [boot, setBoot] = useState(null);
  const [bootError, setBootError] = useState(null);
  const [classrooms, setClassrooms] = useState([]);
  const [activeId, setActiveId] = useState(null);
  const [activeRoom, setActiveRoom] = useState(null);
  const [profileReady, setProfileReady] = useState(false);
  const [inviteCode, setInviteCode] = useState(() => {
    try { return new URLSearchParams(window.location.search).get('invite') || ''; } catch { return ''; }
  });
  const [createForm, setCreateForm] = useState({ title: '', subject: '', description: '' });
  const [showCreate, setShowCreate] = useState(false);
  const [busy, setBusy] = useState(false);
  const [msg, setMsg] = useState(null);

  const load = useCallback(async () => {
    try {
      const b = await lectureBootstrap(session);
      setBoot(b);
      const list = await classroomsList(session);
      setClassrooms(list.classrooms || []);
      setBootError(null);
    } catch (err) {
      setBootError(lectureError(err));
    }
  }, [session]);

  useEffect(() => { load(); }, [load]);

  useEffect(() => {
    let cancelled = false;
    (async () => {
      try {
        const res = await profileGet(session);
        if (!cancelled && res?.profile && (res.profile.photoReady || res.profile.photo_ready)) setProfileReady(true);
        else if (!cancelled) setProfileReady(false);
      } catch { /* profile gate handles it on enter */ }
    })();
    return () => { cancelled = true; };
  }, [session]);

  const openRoom = async (id) => {
    try {
      const res = await classroomGet(session, id);
      if (res?.ok) {
        setActiveId(id);
        setActiveRoom(res);
      }
    } catch (err) {
      setMsg(lectureError(err));
    }
  };

  const claim = async () => {
    const code = inviteCode.trim();
    if (!code) return;
    setBusy(true);
    try {
      const res = await inviteClaim(session, code);
      setMsg({ message: res.alreadyMember ? 'You are already in this classroom.' : `Joined ${res.title || 'the classroom'}!` });
      setInviteCode('');
      await load();
      if (res.classroomId) openRoom(res.classroomId);
    } catch (err) {
      setMsg(lectureError(err));
    } finally {
      setBusy(false);
    }
  };

  const create = async () => {
    if (!createForm.title.trim()) return;
    setBusy(true);
    try {
      const res = await classroomCreate(session, createForm);
      setCreateForm({ title: '', subject: '', description: '' });
      setShowCreate(false);
      await load();
      if (res.classroomId) openRoom(res.classroomId);
    } catch (err) {
      setMsg(lectureError(err));
    } finally {
      setBusy(false);
    }
  };

  const buySeats = (room) => {
    const count = 1;
    setBusy(true);
    fetch('/api/initiate-payment', {
      method: 'POST',
      headers: { 'Content-Type': 'application/json', Authorization: `Bearer ${session.access_token}` },
      body: JSON.stringify({ product: 'lecture_classroom', classroom_id: room.id, count, for_me: true }),
    })
      .then(async (r) => {
        const data = await r.json().catch(() => null);
        if (!r.ok) throw new Error(data?.message || data?.error || 'Could not start checkout');
        window.location.assign(data.authorization_url);
      })
      .catch((err) => { setMsg({ message: err.message }); setBusy(false); });
  };

  if (activeId && activeRoom) {
    return (
      <LectureRoom classroomId={activeId} initial={activeRoom} onLeave={() => { setActiveId(null); setActiveRoom(null); load(); }} />
    );
  }

  const seatPrice = boot?.config?.seatPriceKobo ? `₦${(boot.config.seatPriceKobo / 100).toLocaleString()}` : '₦300';

  return (
    <div className="max-w-3xl mx-auto px-4 sm:px-6 py-8 space-y-6 animate-in fade-in duration-500">
      <button onClick={goBack} className="inline-flex items-center gap-2 text-xs font-black uppercase tracking-widest text-slate-400 hover:text-polynurse-600 transition-colors">
        <ChevronLeft size={16} /> Back
      </button>

      <header className="space-y-2">
        <h1 className="text-4xl font-black tracking-tight text-slate-900 dark:text-white">
          Live <span className="text-polynurse-600 dark:text-polynurse-400">Lecture</span>
        </h1>
        <p className="text-base text-slate-500 dark:text-slate-400 font-medium">
          {boot?.lecturer ? 'Create a classroom and go live — one seat per scholar.' : 'Join your lecturer\'s live classroom — one seat per scholar.'}
        </p>
        <p className="text-[11px] text-slate-400">{audioStatus().reason}</p>
      </header>

      {bootError && (
        <div className="rounded-2xl border border-rose-200 dark:border-rose-900/30 bg-rose-50 dark:bg-rose-900/10 p-4">
          <p className="text-sm font-bold text-rose-700 dark:text-rose-400">{bootError.message}</p>
          <button onClick={load} className="mt-1 text-[10px] font-black uppercase tracking-widest text-rose-600">Retry</button>
        </div>
      )}
      {msg && <p className="text-sm font-bold text-slate-600 dark:text-slate-300">{msg.message}</p>}

      {!profileReady && (
        <ProfileGate onDone={() => setProfileReady(true)} />
      )}

      {profileReady && (
        <>
          <section className="rounded-[2rem] border border-slate-200 dark:border-slate-700 bg-white dark:bg-slate-800 p-5 space-y-3">
            <h2 className="text-xs font-black uppercase tracking-widest text-slate-400">Claim a seat</h2>
            <div className="flex gap-2">
              <input value={inviteCode} onChange={(e) => setInviteCode(e.target.value)} placeholder="Invite code" className="flex-1 min-w-0 rounded-xl border border-slate-200 dark:border-slate-700 bg-transparent px-3 py-2 text-sm font-mono uppercase" />
              <button disabled={busy || !inviteCode.trim()} onClick={claim} className="px-4 py-2 rounded-xl bg-polynurse-600 text-white text-xs font-black disabled:opacity-40">Claim</button>
            </div>
            <p className="text-[11px] text-slate-400">Seats are {seatPrice} each. {REFUND_COPY}</p>
          </section>

          <section className="rounded-[2rem] border border-slate-200 dark:border-slate-700 bg-white dark:bg-slate-800 p-5 space-y-3">
            <div className="flex items-center justify-between">
              <h2 className="text-xs font-black uppercase tracking-widest text-slate-400">My classrooms</h2>
              <button onClick={load} className="flex items-center gap-1 text-[10px] font-black uppercase tracking-widest text-polynurse-600"><RefreshCw size={12} /> Refresh</button>
            </div>
            {boot?.lecturer && (
              <div className="space-y-2">
                {showCreate ? (
                  <div className="space-y-2">
                    <input value={createForm.title} onChange={(e) => setCreateForm({ ...createForm, title: e.target.value })} placeholder="Classroom title" className="w-full rounded-xl border border-slate-200 dark:border-slate-700 bg-transparent px-3 py-2 text-sm" />
                    <input value={createForm.subject} onChange={(e) => setCreateForm({ ...createForm, subject: e.target.value })} placeholder="Subject (optional)" className="w-full rounded-xl border border-slate-200 dark:border-slate-700 bg-transparent px-3 py-2 text-sm" />
                    <textarea value={createForm.description} onChange={(e) => setCreateForm({ ...createForm, description: e.target.value })} placeholder="Description (optional)" rows={2} className="w-full rounded-xl border border-slate-200 dark:border-slate-700 bg-transparent px-3 py-2 text-sm" />
                    <div className="flex gap-2">
                      <button disabled={busy || !createForm.title.trim()} onClick={create} className="px-4 py-2 rounded-xl bg-polynurse-600 text-white text-xs font-black disabled:opacity-40">Create classroom</button>
                      <button onClick={() => setShowCreate(false)} className="px-4 py-2 rounded-xl border border-slate-300 dark:border-slate-600 text-xs font-black">Cancel</button>
                    </div>
                  </div>
                ) : (
                  <button onClick={() => setShowCreate(true)} className="inline-flex items-center gap-2 px-4 py-2.5 rounded-xl border border-dashed border-polynurse-300 dark:border-polynurse-700 text-polynurse-700 dark:text-polynurse-300 text-xs font-black uppercase tracking-widest">
                    <Plus size={13} /> New classroom
                  </button>
                )}
              </div>
            )}
            {classrooms.length === 0 ? (
              <p className="text-sm font-bold text-slate-400 py-4 text-center">No classrooms yet.</p>
            ) : (
              <ul className="space-y-2">
                {classrooms.map((c) => (
                  <li key={c.id}>
                    <div className="flex items-center gap-3 p-4 rounded-2xl border border-slate-200 dark:border-slate-700">
                      <button onClick={() => openRoom(c.id)} className="flex-1 min-w-0 text-left">
                        <span className="block text-sm font-black text-slate-900 dark:text-white truncate">{c.title}</span>
                        <span className="block text-[10px] font-bold text-slate-400 mt-0.5">
                          {c.myRole === 'owner' ? 'Lecturer' : 'Student'}{c.subject ? ` · ${c.subject}` : ''} · {c.ticket_price_kobo ? `₦${(c.ticket_price_kobo / 100).toLocaleString()}/seat` : 'Free'}
                        </span>
                      </button>
                      {c.myRole !== 'owner' && c.ticket_price_kobo > 0 && (
                        <button disabled={busy} onClick={() => buySeats(c)} className="px-3 py-2 rounded-xl bg-polynurse-600 text-white text-[10px] font-black uppercase tracking-widest shrink-0">Buy seat</button>
                      )}
                    </div>
                  </li>
                ))}
              </ul>
            )}
          </section>
        </>
      )}

      <p className="text-[10px] text-slate-400 uppercase tracking-[0.3em] text-center">{REFUND_COPY}</p>
    </div>
  );
};

export default Lecture;
