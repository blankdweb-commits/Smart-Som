import React, { useCallback, useEffect, useRef, useState } from 'react';
import { useAppContext } from '../../context/AppContext';
import {
  notesList, noteGet, noteDraft, noteAttend, noteRelease, keypointSet,
  transcriptCorrect, noteQuestion, listenTick, checkSet, checkAnswer, lectureError,
} from '../../utils/lectureApi';
import { Play, Clock, Download, RefreshCw, Loader2, BookOpen, Send, Check, X, Copy } from '../../components/Icons';
import { resolveStorageUrl, uploadFile, removeFiles, isStoragePath } from '../../utils/supabase';

const fmt = (s) => {
  const total = Math.max(0, Math.floor(Number(s) || 0));
  const h = Math.floor(total / 3600);
  const m = Math.floor((total % 3600) / 60);
  const sec = total % 60;
  const pad = (n) => String(n).padStart(2, '0');
  return h > 0 ? `${h}:${pad(m)}:${pad(sec)}` : `${pad(m)}:${pad(sec)}`;
};

// ---------------------------------------------------------------------------
// Student note player: play/pause/seek/speed, tappable transcript + key
// points, check questions, ask/report, listen tracking, secure download.
// ---------------------------------------------------------------------------
function NotePlayer({ noteId, isOwner, onBack }) {
  const { session } = useAppContext();
  const audioRef = useRef(null);
  const [data, setData] = useState(null);
  const [loading, setLoading] = useState(true);
  const [error, setError] = useState(null);
  const [pos, setPos] = useState(0);
  const [playing, setPlaying] = useState(false);
  const [speed, setSpeed] = useState(1);
  const [askText, setAskText] = useState('');
  const [reportText, setReportText] = useState('');
  const [showAsk, setShowAsk] = useState(false);
  const [showReport, setShowReport] = useState(false);
  const [answers, setAnswers] = useState({});
  const listenRef = useRef(0);

  const load = useCallback(async () => {
    try {
      setLoading(true);
      const res = await noteGet(session, noteId);
      if (res?.ok) {
        setData(res);
        const saved = {};
        for (const a of res.checkAnswers || []) saved[a.question_id] = { picked: a.picked, correct: a.correct };
        setAnswers(saved);
        setError(null);
      }
    } catch (err) {
      setError(lectureError(err));
    } finally {
      setLoading(false);
    }
  }, [session, noteId]);

  useEffect(() => { load(); }, [load]);

  useEffect(() => {
    const a = audioRef.current;
    if (!a) return undefined;
    const onTime = () => {
      setPos(a.currentTime || 0);
      listenRef.current += 1;
      if (listenRef.current % 3 === 0) {
        listenTick(session, noteId, 5).catch(() => {});
      }
    };
    const onEnd = () => setPlaying(false);
    a.addEventListener('timeupdate', onTime);
    a.addEventListener('ended', onEnd);
    return () => {
      a.removeEventListener('timeupdate', onTime);
      a.removeEventListener('ended', onEnd);
    };
  }, [session, noteId]);

  if (loading) return <div className="py-10 text-center"><Loader2 className="animate-spin mx-auto" size={24} /></div>;
  if (error || !data) {
    return (
      <div className="py-8 text-center">
        <p className="text-sm text-red-500 font-bold">{error?.message || 'Could not load this note.'}</p>
        <button onClick={load} className="mt-3 text-xs font-black uppercase tracking-widest text-polynurse-600">Retry</button>
      </div>
    );
  }

  const note = data.note;
  const dur = Number(note.duration_seconds) || 0;
  const cur = dur ? Math.min(pos, dur) : pos;
  const audioUrl = note.audio_url || '';

  const seekTo = (t) => {
    const a = audioRef.current;
    if (!a) return;
    a.currentTime = Number(t) || 0;
    setPos(Number(t) || 0);
  };

  const answerCheck = async (q, picked) => {
    if (answers[q.id]) return;
    try {
      const res = await checkAnswer(session, q.id, picked);
      setAnswers((prev) => ({ ...prev, [q.id]: { picked, correct: res.correct === true } }));
    } catch (err) {
      setError(lectureError(err));
    }
  };

  const sendAsk = async (kind) => {
    const text = kind === 'ask' ? askText.trim() : reportText.trim();
    if (!text) return;
    try {
      await noteQuestion(session, noteId, Math.floor(cur), kind, text);
      setAskText('');
      setReportText('');
      setShowAsk(false);
      setShowReport(false);
    } catch (err) {
      setError(lectureError(err));
    }
  };

  const download = () => {
    if (!audioUrl) return;
    window.open(audioUrl, '_blank', 'noopener');
  };

  return (
    <div className="space-y-4">
      <button onClick={onBack} className="text-xs font-black uppercase tracking-widest text-slate-400">← Back to notes</button>
      <div>
        <h3 className="text-lg font-black text-slate-900 dark:text-white">{note.title || 'Lecture note'}</h3>
        <p className="text-[11px] font-bold text-slate-400">
          {note.status === 'released' ? `Released · expires ${note.expires_at ? new Date(note.expires_at).toLocaleDateString() : ''}` : 'Draft — lecturer only'}
          {dur ? ` · ${fmt(dur)}` : ''}
        </p>
      </div>

      {audioUrl ? (
        <div className="rounded-3xl border border-slate-200 dark:border-slate-700 p-4 space-y-3">
          <audio ref={audioRef} src={resolveStorageUrl(audioUrl)} className="hidden" preload="metadata" />
          <div className="flex items-center gap-3">
            <button
              onClick={() => { const a = audioRef.current; if (!a) return; if (a.paused) { a.playbackRate = speed; a.play().catch(() => {}); setPlaying(true); } else { a.pause(); setPlaying(false); } }}
              className="w-12 h-12 rounded-full bg-polynurse-600 text-white flex items-center justify-center shrink-0"
              aria-label={playing ? 'Pause' : 'Play'}
            >
              <Play size={20} />
            </button>
            <div className="flex-1">
              <input
                type="range"
                min="0"
                max={dur || 0}
                value={Math.min(cur, dur || 0)}
                onChange={(e) => seekTo(Number(e.target.value))}
                className="w-full"
                aria-label="Seek"
              />
              <div className="flex justify-between text-[10px] font-bold text-slate-400">
                <span className="tabular-nums">{fmt(cur)}</span>
                <span className="tabular-nums">{fmt(dur)}</span>
              </div>
            </div>
          </div>
          <div className="flex flex-wrap items-center gap-2">
            <button onClick={() => seekTo(cur - 15)} className="px-3 py-1.5 rounded-xl border border-slate-200 dark:border-slate-700 text-[10px] font-black">−15s</button>
            <button onClick={() => seekTo(cur + 15)} className="px-3 py-1.5 rounded-xl border border-slate-200 dark:border-slate-700 text-[10px] font-black">+15s</button>
            {[1, 1.5, 2].map((s) => (
              <button key={s} onClick={() => { setSpeed(s); if (audioRef.current) audioRef.current.playbackRate = s; }} className={`px-3 py-1.5 rounded-xl text-[10px] font-black ${speed === s ? 'bg-slate-900 text-white dark:bg-white dark:text-slate-900' : 'border border-slate-200 dark:border-slate-700'}`}>{s}×</button>
            ))}
            <button onClick={download} className="ml-auto inline-flex items-center gap-1.5 px-3 py-1.5 rounded-xl border border-slate-200 dark:border-slate-700 text-[10px] font-black"><Download size={12} /> Download</button>
          </div>
          <div className="flex flex-wrap gap-2">
            <button onClick={() => { setShowAsk(!showAsk); setShowReport(false); }} className="px-3 py-1.5 rounded-xl bg-polynurse-50 dark:bg-polynurse-900/30 text-polynurse-700 dark:text-polynurse-300 text-[10px] font-black">Ask about this moment · {fmt(cur)}</button>
            <button onClick={() => { setShowReport(!showReport); setShowAsk(false); }} className="px-3 py-1.5 rounded-xl border border-slate-200 dark:border-slate-700 text-[10px] font-black">Report a mistake</button>
          </div>
          {showAsk && (
            <div className="flex gap-2">
              <input value={askText} onChange={(e) => setAskText(e.target.value)} placeholder={`Question about ${fmt(cur)}…`} className="flex-1 min-w-0 rounded-xl border border-slate-200 dark:border-slate-700 bg-transparent px-3 py-2 text-sm" />
              <button onClick={() => sendAsk('ask')} className="px-4 py-2 rounded-xl bg-polynurse-600 text-white text-xs font-black">Send</button>
            </div>
          )}
          {showReport && (
            <div className="flex gap-2">
              <input value={reportText} onChange={(e) => setReportText(e.target.value)} placeholder="Describe the mistake…" className="flex-1 min-w-0 rounded-xl border border-slate-200 dark:border-slate-700 bg-transparent px-3 py-2 text-sm" />
              <button onClick={() => sendAsk('mistake')} className="px-4 py-2 rounded-xl bg-slate-900 text-white dark:bg-white dark:text-slate-900 text-xs font-black">Report</button>
            </div>
          )}
        </div>
      ) : (
        <div className="rounded-3xl border border-amber-200 dark:border-amber-900/50 bg-amber-50 dark:bg-amber-900/10 p-4 text-sm font-bold text-amber-800 dark:text-amber-200">
          No recording attached yet. The lecturer must attach the recording before this note can be released.
        </div>
      )}

      {data.keyPoints?.length > 0 && (
        <div className="rounded-3xl border border-slate-200 dark:border-slate-700 p-4">
          <h4 className="text-xs font-black uppercase tracking-widest text-slate-400 mb-2">Key points</h4>
          <div className="flex flex-wrap gap-2">
            {data.keyPoints.map((k) => (
              <button key={k.offset_seconds} onClick={() => seekTo(k.offset_seconds)} className="px-3 py-1.5 rounded-full bg-polynurse-50 dark:bg-polynurse-900/30 text-polynurse-700 dark:text-polynurse-300 text-xs font-bold">
                {fmt(k.offset_seconds)} · {k.text}
              </button>
            ))}
          </div>
        </div>
      )}

      {data.transcript?.length > 0 && (
        <div className="rounded-3xl border border-slate-200 dark:border-slate-700 p-4">
          <h4 className="text-xs font-black uppercase tracking-widest text-slate-400 mb-2">Transcript</h4>
          <div className="space-y-1 max-h-64 overflow-y-auto">
            {data.transcript.map((l) => (
              <button key={l.line_no} onClick={() => seekTo(l.line_no)} className="block w-full text-left text-sm py-1 px-2 rounded-lg hover:bg-slate-50 dark:hover:bg-slate-800/50">
                <span className="text-[10px] font-black text-polynurse-600 dark:text-polynurse-400 tabular-nums mr-2">{fmt(l.line_no)}</span>
                {l.text}
                {l.corrected ? <span className="text-[9px] font-black text-amber-500 ml-2">CORRECTED</span> : null}
              </button>
            ))}
          </div>
        </div>
      )}

      {data.checks?.length > 0 && (
        <div className="rounded-3xl border border-slate-200 dark:border-slate-700 p-4 space-y-3">
          <h4 className="text-xs font-black uppercase tracking-widest text-slate-400">Check yourself</h4>
          {data.checks.map((q) => {
            const a = answers[q.id];
            return (
              <div key={q.id} className="border-t border-slate-100 dark:border-slate-800 pt-3 first:border-0 first:pt-0">
                <p className="text-sm font-bold text-slate-900 dark:text-white">{q.sort}. {q.question}</p>
                <div className="grid grid-cols-1 sm:grid-cols-2 gap-2 mt-2">
                  {(q.options || []).map((opt, i) => {
                    const n = i + 1;
                    const isPicked = a?.picked === n;
                    const isCorrect = isOwner ? q.correctIndex === n : Boolean(a?.correct && isPicked);
                    return (
                      <button
                        key={n}
                        disabled={!!a}
                        onClick={() => answerCheck(q, n)}
                        className={`text-left px-3 py-2 rounded-xl border text-sm font-medium ${a ? (isCorrect ? 'border-emerald-400 bg-emerald-50 dark:bg-emerald-900/20' : isPicked ? 'border-rose-400 bg-rose-50 dark:bg-rose-900/20' : 'border-slate-200 dark:border-slate-700 opacity-60') : 'border-slate-200 dark:border-slate-700 hover:border-polynurse-400'}`}
                      >
                        {opt}
                      </button>
                    );
                  })}
                </div>
                {a && (
                  <p className={`text-xs font-black mt-2 ${a.correct ? 'text-emerald-600' : 'text-rose-500'}`}>
                    {a.correct ? 'Correct.' : `Not quite — the answer is option ${isOwner ? '' : ''}revisit that moment in the recording.`}
                  </p>
                )}
              </div>
            );
          })}
        </div>
      )}

      {error && <p className="text-xs font-bold text-red-500">{error.message}</p>}
    </div>
  );
}

// ---------------------------------------------------------------------------
// Lecturer draft review: rename, attach audio, transcript corrections,
// key points, check questions, release (shorten-only window).
// ---------------------------------------------------------------------------
function DraftReview({ noteId, classroomId, onBack, onChanged }) {
  const { session } = useAppContext();
  const [data, setData] = useState(null);
  const [loading, setLoading] = useState(true);
  const [error, setError] = useState(null);
  const [title, setTitle] = useState('');
  const [audioUrl, setAudioUrl] = useState('');
  const [duration, setDuration] = useState('');
  const [windowDays, setWindowDays] = useState(7);
  const [editingLine, setEditingLine] = useState(null);
  const [lineText, setLineText] = useState('');
  const [newKpText, setNewKpText] = useState('');
  const [newKpOffset, setNewKpOffset] = useState('');
  const [checks, setChecks] = useState([]);
  const [newCheck, setNewCheck] = useState({ question: '', options: ['', '', '', ''], correctIndex: 1 });
  const [uploading, setUploading] = useState(false);
  const [saved, setSaved] = useState(false);

  const load = useCallback(async () => {
    try {
      setLoading(true);
      const res = await noteGet(session, noteId);
      if (res?.ok) {
        setData(res);
        setTitle(res.note.title || '');
        setAudioUrl(res.note.audio_url || '');
        setDuration(res.note.duration_seconds ? String(res.note.duration_seconds) : '');
        setWindowDays(res.note.window_days || 7);
        setChecks((res.checks || []).map((c) => ({ question: c.question, options: c.options || ['', '', '', ''], correctIndex: c.correctIndex || 1 })));
        setError(null);
      }
    } catch (err) {
      setError(lectureError(err));
    } finally {
      setLoading(false);
    }
  }, [session, noteId]);

  useEffect(() => { load(); }, [load]);

  if (loading) return <div className="py-10 text-center"><Loader2 className="animate-spin mx-auto" size={24} /></div>;
  if (error || !data) {
    return (
      <div className="py-8 text-center">
        <p className="text-sm text-red-500 font-bold">{error?.message || 'Could not load this note.'}</p>
        <button onClick={load} className="mt-3 text-xs font-black uppercase tracking-widest text-polynurse-600">Retry</button>
      </div>
    );
  }

  const note = data.note;
  const released = note.status === 'released';

  const flash = () => { setSaved(true); onChanged?.(); setTimeout(() => setSaved(false), 2500); };
  const act = async (fn) => {
    try {
      await fn();
      await load();
      flash();
      setError(null);
    } catch (err) {
      setError(lectureError(err));
    }
  };

  const uploadAudio = async (file) => {
    if (!file) return;
    const validationError = !file.type?.startsWith('audio/') ? 'Select an audio file.' : (file.size > 100 * 1024 * 1024 ? 'Audio is too large. Use a file under 100 MB.' : null);
    if (validationError) {
      setError({ message: validationError });
      return;
    }
    if (!session?.user?.id) {
      setError({ message: 'You must be signed in to upload audio.' });
      return;
    }
    setUploading(true);
    setError(null);
    const previous = audioUrl;
    try {
      const ext = (file.name.split('.').pop() || 'webm').toLowerCase().replace(/[^a-z0-9]/g, '') || 'webm';
      const id = typeof crypto !== 'undefined' && crypto.randomUUID ? crypto.randomUUID() : `${Date.now()}-${Math.random().toString(36).slice(2, 10)}`;
      const path = `${session.user.id}/lecture-notes/${noteId}/${id}.${ext}`;
      await uploadFile('uploads', path, file, { contentType: file.type || undefined, upsert: false, cacheControl: '3600' });
      setAudioUrl(path);
      const prev = previous && isStoragePath(previous, 'uploads') ? previous.replace(/^\/+/, '') : '';
      if (prev && prev !== path && prev.startsWith(`${session.user.id}/`)) {
        try { await removeFiles('uploads', [prev]); } catch { /* non-fatal */ }
      }
    } catch (err) {
      setAudioUrl(previous);
      setError({ message: 'Upload failed: ' + (err.message || 'unknown') });
    } finally {
      setUploading(false);
    }
  };

  return (
    <div className="space-y-4">
      <div className="flex items-center gap-2">
        <button onClick={onBack} className="text-xs font-black uppercase tracking-widest text-slate-400">← Notes</button>
        <span className={`px-2 py-0.5 rounded-md text-[9px] font-black uppercase ${released ? 'bg-emerald-100 text-emerald-700 dark:bg-emerald-900/30 dark:text-emerald-300' : 'bg-amber-100 text-amber-700 dark:bg-amber-900/30 dark:text-amber-300'}`}>
          {released ? 'Released' : 'Draft'}
        </span>
        {saved && <span className="text-[10px] font-black text-emerald-500">Saved</span>}
      </div>

      <div className="flex gap-2">
        <input value={title} onChange={(e) => setTitle(e.target.value)} placeholder="Note title" className="flex-1 min-w-0 rounded-xl border border-slate-200 dark:border-slate-700 bg-transparent px-3 py-2 text-sm font-bold" />
        <button disabled={released} onClick={() => act(() => noteDraft(session, classroomId, title.trim() || note.title))} className="px-4 py-2 rounded-xl bg-slate-900 text-white dark:bg-white dark:text-slate-900 text-xs font-black disabled:opacity-40">Rename</button>
      </div>

      <div className="rounded-3xl border border-slate-200 dark:border-slate-700 p-4 space-y-3">
        <h4 className="text-xs font-black uppercase tracking-widest text-slate-400">Recording</h4>
        <p className="text-xs text-slate-500">{note.transcript_status === 'done' ? 'Transcript ready.' : note.transcript_status === 'failed' ? 'Transcription failed.' : 'Transcription pending — transcript lines appear once the engine runs. Corrections below never change the audio.'}</p>
        <input type="file" accept="audio/*" disabled={uploading || released} onChange={(e) => uploadAudio(e.target.files?.[0])} className="text-xs" />
        <div className="flex gap-2">
          <input value={audioUrl} onChange={(e) => setAudioUrl(e.target.value)} placeholder="Recording URL" className="flex-1 min-w-0 rounded-xl border border-slate-200 dark:border-slate-700 bg-transparent px-3 py-2 text-sm" />
          <input value={duration} onChange={(e) => setDuration(e.target.value)} placeholder="Duration (s)" type="number" min="1" className="w-32 rounded-xl border border-slate-200 dark:border-slate-700 bg-transparent px-3 py-2 text-sm" />
          <button disabled={released || uploading} onClick={() => act(() => noteAttend(session, noteId, audioUrl.trim(), Number(duration) || 0))} className="px-4 py-2 rounded-xl bg-polynurse-600 text-white text-xs font-black disabled:opacity-40">Attach</button>
        </div>
      </div>

      <div className="rounded-3xl border border-slate-200 dark:border-slate-700 p-4 space-y-2">
        <h4 className="text-xs font-black uppercase tracking-widest text-slate-400">Transcript (correct lines — audio is never changed)</h4>
        {(data.transcript || []).length === 0 ? (
          <p className="text-xs text-slate-400">No transcript lines yet.</p>
        ) : data.transcript.map((l) => (
          <div key={l.line_no} className="flex items-start gap-2 text-sm">
            <button onClick={() => { setEditingLine(l.line_no); setLineText(l.text); }} className="shrink-0 text-[10px] font-black text-polynurse-600 tabular-nums mt-0.5">{fmt(l.line_no)}</button>
            {editingLine === l.line_no ? (
              <>
                <input value={lineText} onChange={(e) => setLineText(e.target.value)} className="flex-1 min-w-0 rounded-lg border border-slate-200 dark:border-slate-700 bg-transparent px-2 py-1 text-sm" />
                <button onClick={() => act(async () => { await transcriptCorrect(session, noteId, l.line_no, lineText.trim()); setEditingLine(null); })} className="px-3 py-1 rounded-lg bg-polynurse-600 text-white text-xs font-black">Save</button>
              </>
            ) : (
              <span className="flex-1">{l.text}{l.corrected ? <span className="text-[9px] font-black text-amber-500 ml-2">CORRECTED</span> : null}</span>
            )}
          </div>
        ))}
      </div>

      <div className="rounded-3xl border border-slate-200 dark:border-slate-700 p-4 space-y-2">
        <h4 className="text-xs font-black uppercase tracking-widest text-slate-400">Key points</h4>
        {(data.keyPoints || []).map((k) => (
          <div key={k.offset_seconds} className="text-sm"><span className="text-[10px] font-black text-polynurse-600 tabular-nums mr-2">{fmt(k.offset_seconds)}</span>{k.text}</div>
        ))}
        <div className="flex gap-2">
          <input value={newKpOffset} onChange={(e) => setNewKpOffset(e.target.value)} placeholder="Offset (s)" type="number" min="0" className="w-28 rounded-xl border border-slate-200 dark:border-slate-700 bg-transparent px-3 py-2 text-sm" />
          <input value={newKpText} onChange={(e) => setNewKpText(e.target.value)} placeholder="Key point text" className="flex-1 min-w-0 rounded-xl border border-slate-200 dark:border-slate-700 bg-transparent px-3 py-2 text-sm" />
          <button disabled={released} onClick={() => { const off = Number(newKpOffset); if (!Number.isFinite(off) || off < 0 || !newKpText.trim()) return; act(async () => { await keypointSet(session, noteId, off, newKpText.trim()); setNewKpText(''); setNewKpOffset(''); }); }} className="px-4 py-2 rounded-xl bg-polynurse-600 text-white text-xs font-black disabled:opacity-40">Add</button>
        </div>
      </div>

      <div className="rounded-3xl border border-slate-200 dark:border-slate-700 p-4 space-y-3">
        <h4 className="text-xs font-black uppercase tracking-widest text-slate-400">Check questions (4 options each)</h4>
        {checks.map((c, i) => (
          <div key={i} className="border border-slate-200 dark:border-slate-700 rounded-2xl p-3 space-y-2">
            <div className="flex items-center gap-2">
              <span className="text-xs font-black text-slate-400">Q{i + 1}</span>
              <input value={c.question} onChange={(e) => setChecks(checks.map((x, j) => (j === i ? { ...x, question: e.target.value } : x)))} placeholder="Question" className="flex-1 min-w-0 rounded-lg border border-slate-200 dark:border-slate-700 bg-transparent px-2 py-1 text-sm" />
              <button onClick={() => setChecks(checks.filter((_, j) => j !== i))} className="text-rose-500" aria-label="Remove question"><X size={14} /></button>
            </div>
            {c.options.map((o, k) => (
              <div key={k} className="flex items-center gap-2">
                <input type="radio" name={`correct-${i}`} checked={c.correctIndex === k + 1} onChange={() => setChecks(checks.map((x, j) => (j === i ? { ...x, correctIndex: k + 1 } : x)))} />
                <input value={o} onChange={(e) => setChecks(checks.map((x, j) => (j === i ? { ...x, options: x.options.map((y, m) => (m === k ? e.target.value : y)) } : x)))} placeholder={`Option ${k + 1}`} className="flex-1 min-w-0 rounded-lg border border-slate-200 dark:border-slate-700 bg-transparent px-2 py-1 text-sm" />
              </div>
            ))}
          </div>
        ))}
        <div className="border border-dashed border-slate-300 dark:border-slate-600 rounded-2xl p-3 space-y-2">
          <input value={newCheck.question} onChange={(e) => setNewCheck({ ...newCheck, question: e.target.value })} placeholder="New question" className="w-full rounded-lg border border-slate-200 dark:border-slate-700 bg-transparent px-2 py-1 text-sm" />
          {newCheck.options.map((o, k) => (
            <div key={k} className="flex items-center gap-2">
              <input type="radio" name="correct-new" checked={newCheck.correctIndex === k + 1} onChange={() => setNewCheck({ ...newCheck, correctIndex: k + 1 })} />
              <input value={o} onChange={(e) => setNewCheck({ ...newCheck, options: newCheck.options.map((y, m) => (m === k ? e.target.value : y)) })} placeholder={`Option ${k + 1}`} className="flex-1 min-w-0 rounded-lg border border-slate-200 dark:border-slate-700 bg-transparent px-2 py-1 text-sm" />
            </div>
          ))}
          <button
            disabled={released}
            onClick={() => {
              if (!newCheck.question.trim() || newCheck.options.some((o) => !o.trim())) return;
              setChecks([...checks, newCheck]);
              setNewCheck({ question: '', options: ['', '', '', ''], correctIndex: 1 });
            }}
            className="px-4 py-2 rounded-xl border border-slate-200 dark:border-slate-700 text-xs font-black disabled:opacity-40"
          >
            Add question
          </button>
        </div>
        <button disabled={released} onClick={() => act(() => checkSet(session, noteId, checks))} className="px-4 py-2 rounded-xl bg-polynurse-600 text-white text-xs font-black disabled:opacity-40">Save check questions</button>
      </div>

      {data.questions?.length > 0 && (
        <div className="rounded-3xl border border-slate-200 dark:border-slate-700 p-4 space-y-1">
          <h4 className="text-xs font-black uppercase tracking-widest text-slate-400">Student questions & mistakes</h4>
          {data.questions.map((q) => (
            <p key={q.id} className="text-sm"><span className={`text-[9px] font-black uppercase mr-2 ${q.kind === 'ask' ? 'text-polynurse-600' : 'text-amber-500'}`}>{q.kind}</span><span className="text-slate-400 tabular-nums mr-2">{fmt(q.offset_seconds)}</span>{q.question}</p>
          ))}
        </div>
      )}

      <div className="rounded-3xl border border-slate-200 dark:border-slate-700 p-4 space-y-3">
        <h4 className="text-xs font-black uppercase tracking-widest text-slate-400">Release</h4>
        <div className="flex items-center gap-2 flex-wrap">
          <span className="text-xs font-bold text-slate-400">Replay window:</span>
          {[3, 7, 14, 30].map((d) => (
            <button key={d} onClick={() => setWindowDays(d)} className={`px-3 py-1.5 rounded-xl text-xs font-black ${windowDays === d ? 'bg-slate-900 text-white dark:bg-white dark:text-slate-900' : 'border border-slate-200 dark:border-slate-700'}`}>{d}d</button>
          ))}
          <input value={windowDays} onChange={(e) => setWindowDays(Number(e.target.value) || 7)} type="number" min="1" max="90" className="w-20 rounded-xl border border-slate-200 dark:border-slate-700 bg-transparent px-2 py-1.5 text-sm" aria-label="Custom window days" />
        </div>
        <button disabled={released} onClick={() => act(() => noteRelease(session, noteId, windowDays))} className="px-5 py-2.5 rounded-xl bg-emerald-600 text-white text-xs font-black uppercase tracking-widest disabled:opacity-40">
          {released ? 'Already released (window can only shorten)' : 'Release now'}
        </button>
        <p className="text-[11px] text-slate-400">Students can only replay within the window. Shortening later is allowed; extending never is.</p>
      </div>

      {error && <p className="text-xs font-bold text-red-500">{error.message}</p>}
    </div>
  );
}

// ---------------------------------------------------------------------------
// Notes tab: list (lecturer: drafts + released; student: released only),
// open player or review.
// ---------------------------------------------------------------------------
export default function LectureNotes({ classroomId, isOwner, onChanged }) {
  const { session } = useAppContext();
  const [notes, setNotes] = useState([]);
  const [loading, setLoading] = useState(true);
  const [error, setError] = useState(null);
  const [openId, setOpenId] = useState(null);
  const [newTitle, setNewTitle] = useState('');
  const [creating, setCreating] = useState(false);

  const load = useCallback(async () => {
    try {
      setLoading(true);
      const res = await notesList(session, classroomId);
      if (res?.ok) {
        setNotes(res.notes || []);
        setError(null);
      }
    } catch (err) {
      setError(lectureError(err));
    } finally {
      setLoading(false);
    }
  }, [session, classroomId]);

  useEffect(() => { load(); }, [load]);

  if (openId) {
    const note = notes.find((n) => n.id === openId);
    if (isOwner && note?.status === 'draft') {
      return <DraftReview noteId={openId} classroomId={classroomId} onBack={() => { setOpenId(null); load(); }} onChanged={onChanged} />;
    }
    return <NotePlayer noteId={openId} isOwner={isOwner} onBack={() => { setOpenId(null); load(); }} />;
  }

  return (
    <div className="space-y-4">
      <div className="flex items-center justify-between">
        <h3 className="text-sm font-black uppercase tracking-widest text-slate-400 flex items-center gap-2"><BookOpen size={14} /> {isOwner ? 'Lecture notes' : 'Released notes'}</h3>
        <button onClick={load} className="flex items-center gap-1 text-[10px] font-black uppercase tracking-widest text-polynurse-600"><RefreshCw size={12} className={loading ? 'animate-spin' : ''} /> Refresh</button>
      </div>

      {error && (
        <div className="rounded-2xl border border-rose-200 dark:border-rose-900/30 bg-rose-50 dark:bg-rose-900/10 p-3">
          <p className="text-xs font-bold text-rose-700 dark:text-rose-400">{error.message}</p>
          <button onClick={load} className="mt-1 text-[10px] font-black uppercase tracking-widest text-rose-600">Retry</button>
        </div>
      )}

      {isOwner && (
        <div className="flex gap-2">
          <input value={newTitle} onChange={(e) => setNewTitle(e.target.value)} placeholder="New draft title (optional)" className="flex-1 min-w-0 rounded-xl border border-slate-200 dark:border-slate-700 bg-transparent px-3 py-2 text-sm" />
          <button
            disabled={creating}
            onClick={async () => {
              setCreating(true);
              try {
                const res = await noteDraft(session, classroomId, newTitle.trim());
                setNewTitle('');
                await load();
                if (res?.noteId) setOpenId(res.noteId);
              } catch (err) {
                setError(lectureError(err));
              } finally {
                setCreating(false);
              }
            }}
            className="px-4 py-2 rounded-xl bg-polynurse-600 text-white text-xs font-black disabled:opacity-50"
          >
            {creating ? 'Creating…' : 'New draft'}
          </button>
        </div>
      )}

      {loading && notes.length === 0 ? (
        <p className="text-xs font-bold text-slate-400 py-8 text-center">Loading notes…</p>
      ) : notes.length === 0 ? (
        <p className="text-xs font-bold text-slate-400 py-8 text-center">No notes yet.{isOwner ? ' Create a draft after a live session ends.' : ''}</p>
      ) : (
        <ul className="space-y-2">
          {notes.map((n) => (
            <li key={n.id}>
              <button onClick={() => setOpenId(n.id)} className="w-full flex items-center gap-3 p-4 rounded-2xl border border-slate-200 dark:border-slate-700 hover:border-polynurse-300 transition text-left">
                <Play size={16} className="shrink-0 text-polynurse-600" />
                <span className="flex-1 min-w-0">
                  <span className="block text-sm font-black text-slate-900 dark:text-white truncate">{n.title || 'Untitled note'}</span>
                  <span className="block text-[10px] font-bold text-slate-400 mt-0.5">
                    {n.status === 'draft' ? 'Draft · ' : 'Released · '}
                    {n.duration_seconds ? `${fmt(n.duration_seconds)} · ` : ''}
                    {n.transcript_status === 'done' ? 'transcript ready' : n.transcript_status === 'failed' ? 'transcript failed' : 'transcript pending'}
                    {isOwner && typeof n.listener_count_total === 'number' ? ` · ${n.listener_count_total} listeners` : ''}
                  </span>
                </span>
                <span className={`px-2 py-0.5 rounded-md text-[9px] font-black uppercase shrink-0 ${n.status === 'released' ? 'bg-emerald-100 text-emerald-700 dark:bg-emerald-900/30 dark:text-emerald-300' : 'bg-amber-100 text-amber-700 dark:bg-amber-900/30 dark:text-amber-300'}`}>
                  {n.status}
                </span>
              </button>
            </li>
          ))}
        </ul>
      )}
    </div>
  );
}
