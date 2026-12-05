import React, { useEffect, useId, useMemo, useRef, useState } from 'react';
// eslint-disable-next-line no-unused-vars
import { motion, useReducedMotion } from 'framer-motion';
import {
  AlertCircle,
  Award,
  BookOpen,
  Brain,
  Check,
  ChevronDown,
  Clock,
  Coins,
  Copy,
  History,
  RefreshCw,
  Share2,
  Shield,
  Sparkles,
  Swords,
  Target,
  TrendingUp,
  Trophy,
  User,
  X,
} from './Icons';
import { PlayerTile } from './PlayerSheet';
import {
  getMotivationalMessage,
  getWeakestVerifiedCourse,
} from '../utils/arenaResultMetrics';

const PARTICLE_COUNT = 28;

const CelebrationParticles = ({ enabled }) => {
  const [visible, setVisible] = useState(enabled);

  useEffect(() => {
    if (!enabled) {
      setVisible(false);
      return undefined;
    }
    setVisible(true);
    const t = setTimeout(() => setVisible(false), 1800);
    return () => clearTimeout(t);
  }, [enabled]);

  if (!enabled || !visible) return null;

  const particles = Array.from({ length: PARTICLE_COUNT }, (_, i) => {
    const angle = (Math.PI * 2 * i) / PARTICLE_COUNT + (i % 5) * 0.14;
    const dist = 70 + ((i * 29) % 130);
    return {
      id: i,
      x: Math.cos(angle) * dist,
      y: Math.sin(angle) * dist * 0.72 + 20,
      rotate: ((i * 97) % 360) - 180,
      size: 5 + (i % 5),
      color: i % 3 === 0 ? '#fbbf24' : i % 3 === 1 ? '#a84ea8' : '#fde68a',
      delay: (i % 7) * 0.025,
      round: i % 2 === 0,
    };
  });

  return (
    <div className="pointer-events-none absolute inset-0 overflow-hidden" aria-hidden="true">
      {particles.map((p) => (
        <motion.span
          key={p.id}
          initial={{ opacity: 0.95, x: 0, y: 0, scale: 1, rotate: 0 }}
          animate={{ opacity: 0, x: p.x, y: p.y, scale: 0.4, rotate: p.rotate }}
          transition={{ duration: 1.2, delay: p.delay, ease: [0.16, 0.85, 0.3, 1] }}
          style={{
            position: 'absolute',
            left: '50%',
            top: '30%',
            width: p.size,
            height: p.round ? p.size : p.size * 1.6,
            borderRadius: p.round ? '9999px' : '2px',
            backgroundColor: p.color,
          }}
        />
      ))}
    </div>
  );
};

const AnimatedScore = ({ value, reduced }) => {
  const target = Number(value) || 0;
  const [display, setDisplay] = useState(reduced ? target : 0);

  useEffect(() => {
    if (reduced || target === 0) {
      setDisplay(target);
      return undefined;
    }
    let raf = 0;
    const start = performance.now();
    const duration = 650;
    const step = (now) => {
      const progress = Math.min(1, (now - start) / duration);
      const eased = 1 - Math.pow(1 - progress, 3);
      setDisplay(Math.round(target * eased));
      if (progress < 1) raf = requestAnimationFrame(step);
    };
    raf = requestAnimationFrame(step);
    return () => cancelAnimationFrame(raf);
  }, [target, reduced]);

  return <span className="tabular-nums">{display}</span>;
};

const ScoreProgressionChart = ({ myProgression, oppProgression, myLabel, oppLabel }) => {
  if (!Array.isArray(myProgression) || myProgression.length < 2) return null;

  const width = 320;
  const height = 112;
  const padX = 16;
  const padY = 14;
  const maxT = Math.max(
    90,
    ...myProgression.map((p) => p.tSec),
    ...(oppProgression || []).map((p) => p.tSec),
  );
  const maxPts = Math.max(
    4,
    ...myProgression.map((p) => p.points),
    ...(oppProgression || []).map((p) => p.points),
  );

  const toX = (t) => padX + (t / maxT) * (width - padX * 2);
  const toY = (pts) => height - padY - (pts / maxPts) * (height - padY * 2);

  const buildPath = (pts) => {
    if (!pts || pts.length === 0) return '';
    return [`M ${toX(0)} ${toY(0)}`, ...pts.map((p) => `L ${toX(p.tSec)} ${toY(p.points)}`)].join(' ');
  };

  const myPath = buildPath(myProgression);
  const oppPath = oppProgression?.length >= 2 ? buildPath(oppProgression) : '';

  return (
    <div className="rounded-2xl border border-white/10 bg-slate-950/60 p-3.5">
      <div className="mb-2 flex items-center justify-between gap-2 text-[10px] font-black uppercase tracking-widest text-white/50">
        <span className="flex items-center gap-1.5">
          <TrendingUp size={12} className="text-polynurse-300" /> Score progression
        </span>
        <div className="flex items-center gap-3">
          <span className="flex items-center gap-1 text-amber-300">
            <span className="inline-block h-2 w-2 rounded-full bg-amber-400" /> {myLabel}
          </span>
          {oppPath && (
            <span className="flex items-center gap-1 text-purple-300">
              <span className="inline-block h-2 w-2 rounded-full bg-purple-400" /> {oppLabel}
            </span>
          )}
        </div>
      </div>
      <svg
        viewBox={`0 0 ${width} ${height}`}
        className="w-full h-28 overflow-visible"
        role="img"
        aria-label="Timestamped score progression chart"
      >
        <line x1={padX} y1={height - padY} x2={width - padX} y2={height - padY} stroke="rgba(255,255,255,0.12)" strokeWidth="1" />
        <line x1={padX} y1={padY} x2={padX} y2={height - padY} stroke="rgba(255,255,255,0.12)" strokeWidth="1" />
        {oppPath && (
          <path d={oppPath} fill="none" stroke="#c084fc" strokeWidth="2" strokeDasharray="4 3" strokeLinecap="round" strokeLinejoin="round" />
        )}
        <path d={myPath} fill="none" stroke="#fbbf24" strokeWidth="2.5" strokeLinecap="round" strokeLinejoin="round" />
        {myProgression.map((p, idx) => (
          <circle key={idx} cx={toX(p.tSec)} cy={toY(p.points)} r="2.5" fill={p.isCorrect ? '#fbbf24' : '#94a3b8'} />
        ))}
      </svg>
      <div className="mt-1 flex justify-between text-[10px] font-bold text-white/35 tabular-nums">
        <span>0s</span>
        <span>{Math.round(maxT / 2)}s</span>
        <span>{Math.round(maxT)}s</span>
      </div>
    </div>
  );
};

const AvatarBadge = ({ userId, name, isBot, highlight = 'neutral' }) => {
  const ringClass = highlight === 'gold'
    ? 'ring-2 ring-gold-400 shadow-[0_0_24px_rgba(251,191,36,0.45)]'
    : highlight === 'purple'
      ? 'ring-2 ring-polynurse-400/70'
      : 'ring-1 ring-white/15';

  if (isBot || !userId) {
    return (
      <div className={`w-12 h-12 rounded-xl bg-polynurse-800/60 text-polynurse-200 flex items-center justify-center shrink-0 ${ringClass}`}>
        <Shield size={22} />
      </div>
    );
  }

  return (
    <div className={`rounded-xl shrink-0 ${ringClass}`}>
      <PlayerTile userId={userId} name={name} size="md" />
    </div>
  );
};

export default function ArenaMatchResult({
  view,
  achievements = [],
  rematchState,
  onRematchBot,
  onRematchHuman,
  onChallengeAnother,
  onViewLeaderboard,
  onBackToLobby,
  onOpenHistory,
  onViewOpponent,
  onRefreshResult,
  onNavigatePractice,
}) {
  const reduced = useReducedMotion();
  const [breakdownOpen, setBreakdownOpen] = useState(false);
  const [reviewOpen, setReviewOpen] = useState(false);
  const [reviewFilter, setReviewFilter] = useState('all'); // 'all' | 'incorrect' | 'correct'
  const [rematchConfirmOpen, setRematchConfirmOpen] = useState(false);
  const [copiedId, setCopiedId] = useState(false);
  const [shareState, setShareState] = useState(null); // 'copied' | 'shared' | null
  const [refreshingSettlement, setRefreshingSettlement] = useState(false);

  const breakdownRef = useRef(null);
  const reviewRef = useRef(null);
  const scoreboardHeadingId = useId();

  const weakestCourse = useMemo(
    () => (view?.outcomeKey === 'loss' ? getWeakestVerifiedCourse(view.courseBreakdown) : null),
    [view],
  );

  if (!view) return null;

  const isWin = view.outcomeKey === 'win';
  const isLoss = view.outcomeKey === 'loss';
  const isDraw = view.outcomeKey === 'draw';
  const isAbandoned = view.outcomeKey === 'abandoned';

  const scoreBarTotal = Math.max(1, view.you.points + view.opp.points);
  const myPct = Math.round((view.you.points / scoreBarTotal) * 100);
  const margin = Math.abs(view.scoreDiff);
  const marginLabel = view.scoreDiff === 0
    ? (isWin ? 'Accuracy tie-break' : isLoss ? 'Accuracy tie-break' : 'Level on points')
    : `${view.scoreDiff > 0 ? '+' : '-'}${margin} pt${margin === 1 ? '' : 's'}`;

  const outcomeLabel = isWin ? 'Victory' : isDraw ? 'Draw' : isLoss ? 'Defeat' : 'Ended Early';

  const filteredReview = (view.review || []).filter((item) => {
    if (reviewFilter === 'incorrect') return !item.skipped && item.isCorrect === false;
    if (reviewFilter === 'correct') return item.isCorrect === true;
    return true;
  });

  const wrongReviewCount = (view.review || []).filter((item) => !item.skipped && item.isCorrect === false).length;

  const handleCopyMatchId = async () => {
    try {
      await navigator.clipboard.writeText(String(view.matchId));
      setCopiedId(true);
      setTimeout(() => setCopiedId(false), 1800);
    } catch { /* ignore */ }
  };

  const handleShare = async () => {
    const courseText = view.coursesPlayed.length > 0 ? view.coursesPlayed.join(', ') : 'PolyNurse 1v1';
    const outcomeWord = isWin ? 'Victory' : isDraw ? 'Draw' : isLoss ? '1v1 Match' : '1v1 Arena';
    const summary = `PolyNurse 1v1 ${outcomeWord} · ${view.myDisplayName} ${view.you.points} - ${view.opp.points} ${view.oppDisplayName} (${courseText}) · Ref ${view.matchRef}`;
    const url = typeof window !== 'undefined' ? window.location.href : '';

    try {
      if (typeof navigator !== 'undefined' && typeof navigator.share === 'function') {
        await navigator.share({ title: 'PolyNurse 1v1 Result', text: summary, url });
        setShareState('shared');
        setTimeout(() => setShareState(null), 2200);
        return;
      }
      await navigator.clipboard.writeText(`${summary}${url ? `\n${url}` : ''}`);
      setShareState('copied');
      setTimeout(() => setShareState(null), 2200);
    } catch { /* user cancelled share or clipboard blocked */ }
  };

  const scrollToBreakdown = () => {
    setBreakdownOpen(true);
    setTimeout(() => {
      breakdownRef.current?.scrollIntoView({ behavior: reduced ? 'auto' : 'smooth', block: 'start' });
    }, 60);
  };

  const openIncorrectReview = () => {
    setReviewFilter('incorrect');
    setReviewOpen(true);
    setTimeout(() => {
      reviewRef.current?.scrollIntoView({ behavior: reduced ? 'auto' : 'smooth', block: 'start' });
    }, 60);
  };

  const handleRefreshSettlement = async () => {
    if (!onRefreshResult || refreshingSettlement) return;
    setRefreshingSettlement(true);
    try { await onRefreshResult(); } finally { setRefreshingSettlement(false); }
  };

  const ABANDON_COPY = {
    forfeit: ['Duel Forfeited', 'A player forfeited the match. The forfeiting side lost their stake and the opponent was refunded.'],
    grace_expired: ['Match Ended — Disconnect', 'A scholar dropped out past the reconnect grace window. Their stake was forfeited and the opponent was refunded.'],
    cancel: ['Match Cancelled', 'Cancelled before the clock opened. Both stakes were refunded in full.'],
    no_show: ['Opponent Did Not Ready', 'The match did not start in time, so both stakes were refunded in full.'],
    both_away: ['Match Voided', 'Both scholars disconnected, so both stakes were refunded in full.'],
    v63_pre_migration_void: ['Match Voided', 'This match was voided by a system upgrade.'],
  };

  const heroTone = isWin
    ? 'bg-gradient-to-br from-polynurse-900/90 via-slate-900 to-slate-950 border-gold-400/50 shadow-[0_0_70px_-22px_rgba(251,191,36,0.48)] ring-1 ring-gold-400/35'
    : isLoss
      ? 'bg-gradient-to-br from-polynurse-950/90 via-slate-900 to-slate-950 border-amber-500/35 shadow-[0_0_50px_-25px_rgba(128,0,128,0.55)]'
      : 'bg-gradient-to-br from-slate-900 via-polynurse-950/50 to-slate-950 border-purple-400/35';

  return (
    <motion.div
      key={`result-${view.matchId}`}
      initial={{ opacity: 0, y: reduced ? 0 : 10 }}
      animate={{ opacity: 1, y: 0 }}
      transition={{ duration: reduced ? 0.12 : 0.3 }}
      className="space-y-5 overflow-x-hidden"
    >
      {/* 1. OUTCOME HERO */}
      <section className={`relative overflow-hidden rounded-[2rem] border p-5 sm:p-7 ${heroTone}`} aria-label="Match outcome">
        {isWin && <CelebrationParticles enabled={!reduced} />}

        <div className="relative z-10 text-center space-y-4">
          {isAbandoned ? (
            <>
              <div className="mx-auto flex h-14 w-14 items-center justify-center rounded-2xl bg-amber-500/15 border border-amber-400/30 text-amber-300">
                <AlertCircle size={30} />
              </div>
              <div>
                <span className="inline-flex items-center gap-1.5 rounded-full border border-amber-400/40 bg-amber-500/10 px-3 py-1 text-[10px] font-black uppercase tracking-[0.2em] text-amber-300">
                  Match Ended Early
                </span>
                <h1 className="mt-2 text-2xl sm:text-3xl font-black uppercase tracking-tight text-white">
                  {(ABANDON_COPY[view.reason] || ABANDON_COPY.v63_pre_migration_void)[0]}
                </h1>
                <p className="mt-1.5 text-sm font-medium text-white/70 max-w-md mx-auto">
                  {(ABANDON_COPY[view.reason] || ABANDON_COPY.v63_pre_migration_void)[1]}
                </p>
              </div>
            </>
          ) : isWin ? (
            <>
              <div className="mx-auto flex h-16 w-16 items-center justify-center rounded-2xl bg-gradient-to-br from-gold-400 to-amber-500 text-slate-950 shadow-xl shadow-gold-500/30">
                <Trophy size={32} />
              </div>
              <div>
                <span className="inline-flex items-center gap-1.5 rounded-full border border-gold-400/60 bg-gold-400/15 px-3.5 py-1 text-[10px] font-black uppercase tracking-[0.22em] text-gold-300">
                  <Sparkles size={12} /> Victory Badge · Server Confirmed
                </span>
                <h1 className="mt-2.5 text-3xl sm:text-4xl font-black uppercase tracking-tight text-gold-300">
                  VICTORY!
                </h1>
                <p className="mt-1 text-sm sm:text-base font-bold text-white/90">
                  You owned this round.
                </p>
              </div>
            </>
          ) : isDraw ? (
            <>
              <div className="mx-auto flex h-14 w-14 items-center justify-center rounded-2xl bg-polynurse-600/30 border border-purple-400/40 text-purple-200">
                <Award size={28} />
              </div>
              <div>
                <span className="inline-flex items-center gap-1.5 rounded-full border border-purple-400/40 bg-purple-500/15 px-3 py-1 text-[10px] font-black uppercase tracking-[0.2em] text-purple-200">
                  Draw · Server Confirmed
                </span>
                <h1 className="mt-2 text-2xl sm:text-3xl font-black uppercase tracking-tight text-white">
                  Level at the Buzzer
                </h1>
                <p className="mt-1.5 text-sm font-medium text-white/75 max-w-md mx-auto">
                  Both scholars scored {view.you.points} pt{view.you.points === 1 ? '' : 's'} with {view.you.correct} correct answer{view.you.correct === 1 ? '' : 's'}. The server confirmed a draw{view.stake > 0 ? ' and returned both stakes' : ''}.
                </p>
              </div>
            </>
          ) : (
            <>
              <div className="mx-auto flex h-14 w-14 items-center justify-center rounded-2xl bg-polynurse-700/40 border border-amber-400/35 text-amber-300">
                <Swords size={26} />
              </div>
              <div>
                <span className="inline-flex items-center gap-1.5 rounded-full border border-amber-400/40 bg-amber-500/10 px-3 py-1 text-[10px] font-black uppercase tracking-[0.2em] text-amber-300">
                  Round Complete · Server Confirmed
                </span>
                <h1 className="mt-2.5 text-xl sm:text-2xl font-black uppercase tracking-tight text-white">
                  ROUND OVER. YOUR COMEBACK STARTS NOW.
                </h1>
                <p className="mt-1.5 text-sm font-medium text-amber-200/90 max-w-md mx-auto">
                  {getMotivationalMessage({ scoreDiff: view.scoreDiff, myAccuracy: view.myAccuracy })}
                </p>
              </div>
            </>
          )}

          {/* Players + Animated Score */}
          <div className="mt-4 grid grid-cols-[1fr_auto_1fr] items-center gap-2 sm:gap-4 rounded-2xl border border-white/10 bg-black/30 p-3.5">
            <div className="flex flex-col items-center gap-1.5 min-w-0">
              <AvatarBadge
                userId={view.myUserId}
                name={view.myDisplayName}
                isBot={false}
                highlight={isWin ? 'gold' : 'purple'}
              />
              <span className="max-w-full truncate text-xs font-black text-white">{view.myDisplayName}</span>
              <span className="text-[10px] font-bold uppercase tracking-widest text-white/45">You</span>
            </div>

            <div className="text-center px-1">
              <div className="flex items-baseline justify-center gap-2 text-3xl sm:text-4xl font-black tracking-tight text-white">
                <span className={isWin ? 'text-gold-300' : isLoss ? 'text-amber-200' : 'text-white'}>
                  <AnimatedScore value={view.you.points} reduced={!!reduced} />
                </span>
                <span className="text-lg text-white/30">:</span>
                <span className="text-white/80 tabular-nums">{view.opp.points}</span>
              </div>
              <span className={`mt-1 inline-block rounded-full px-2.5 py-0.5 text-[10px] font-black uppercase tracking-widest ${
                isWin
                  ? 'bg-gold-400/15 text-gold-300 border border-gold-400/35'
                  : isLoss
                    ? 'bg-amber-500/15 text-amber-300 border border-amber-500/30'
                    : 'bg-white/10 text-white/75'
              }`}>
                {isWin ? `Margin ${marginLabel}` : isLoss ? `Diff ${marginLabel}` : marginLabel}
              </span>
            </div>

            <div className="flex flex-col items-center gap-1.5 min-w-0">
              <AvatarBadge
                userId={view.opponentUserId}
                name={view.oppDisplayName}
                isBot={view.oppIsBot}
                highlight={!isWin && !isDraw && !isAbandoned ? 'gold' : 'neutral'}
              />
              {view.opponentUserId && !view.oppIsBot && onViewOpponent ? (
                <button
                  type="button"
                  onClick={() => onViewOpponent(view.opponentUserId, view.oppDisplayName)}
                  className="max-w-full truncate text-xs font-black text-purple-200 hover:text-white underline decoration-purple-400/50 underline-offset-2"
                >
                  {view.oppDisplayName}
                </button>
              ) : (
                <span className="max-w-full truncate text-xs font-black text-white/90">{view.oppDisplayName}</span>
              )}
              <span className="text-[10px] font-bold uppercase tracking-widest text-white/45">
                {view.oppIsBot ? 'Tutor' : 'Opponent'}
              </span>
            </div>
          </div>

          {/* Quick Metadata Pills in Hero */}
          <div className="flex flex-wrap items-center justify-center gap-2 text-[11px] font-bold text-white/70">
            {view.coursesPlayed.length > 0 && (
              <span className="rounded-full border border-polynurse-400/35 bg-polynurse-600/20 px-3 py-1 text-purple-200">
                {view.coursesPlayed.join(' · ')}
              </span>
            )}
            {view.durationLabel && (
              <span className="inline-flex items-center gap-1 rounded-full border border-white/10 bg-white/5 px-3 py-1">
                <Clock size={12} className="text-amber-300" /> {view.durationLabel}
              </span>
            )}
            <span className="rounded-full border border-white/10 bg-white/5 px-3 py-1 font-mono text-[10px] text-white/60">
              #{view.matchRef}
            </span>
          </div>
        </div>
      </section>

      {/* Server-unlocked Achievements */}
      {achievements.length > 0 && (
        <section className="rounded-2xl border border-gold-400/35 bg-gold-400/5 p-4" aria-label="Achievements unlocked">
          <p className="text-[10px] font-black uppercase tracking-[0.2em] text-gold-300">Achievement Unlocked</p>
          <div className="mt-2.5 space-y-2">
            {achievements.map((a) => (
              <div
                key={a.key || a.name}
                className="flex items-center justify-between gap-2 rounded-xl border bg-white/5 px-3 py-2"
                style={{ borderColor: `${a.accent || '#fbbf24'}59` }}
              >
                <div className="flex items-center gap-2 min-w-0">
                  <span className="text-lg" aria-hidden="true">{a.icon}</span>
                  <span className="text-sm font-black text-white truncate">{a.name}</span>
                </div>
                <span
                  className="rounded-full border px-2 py-0.5 text-[9px] font-black uppercase tracking-widest shrink-0"
                  style={{ color: a.accent || '#fbbf24', borderColor: `${a.accent || '#fbbf24'}66` }}
                >
                  {a.tierLabel}
                </span>
              </div>
            ))}
          </div>
        </section>
      )}

      {/* 2. FINAL SCORE COMPARISON & SCOREBOARD */}
      <section className="rounded-[2rem] border border-white/10 bg-white/[0.04] p-5 space-y-4" aria-labelledby={scoreboardHeadingId}>
        <div className="flex items-center justify-between gap-2">
          <h2 id={scoreboardHeadingId} className="text-xs font-black uppercase tracking-[0.2em] text-purple-200">
            Final Match Scoreboard
          </h2>
          <span className="rounded-full border border-white/10 bg-white/5 px-2.5 py-0.5 text-[10px] font-black uppercase tracking-wider text-white/70">
            {outcomeLabel}
          </span>
        </div>

        {/* Visual Score Bar */}
        <div className="space-y-1.5">
          <div className="flex justify-between text-xs font-bold">
            <span className="text-gold-300">{view.myDisplayName}: {view.you.points} pts</span>
            <span className="text-purple-200">{view.oppDisplayName}: {view.opp.points} pts</span>
          </div>
          <div className="h-3 w-full overflow-hidden rounded-full bg-white/10 flex" aria-hidden="true">
            <div
              className="h-full bg-gradient-to-r from-polynurse-500 to-gold-400 transition-all duration-500"
              style={{ width: `${view.you.points === 0 && view.opp.points === 0 ? 50 : myPct}%` }}
            />
            <div
              className="h-full bg-slate-600/80 flex-1"
            />
          </div>
        </div>

        {/* Compact Performance Indicators */}
        <div className="grid grid-cols-2 sm:grid-cols-4 gap-2">
          <div className="rounded-xl border border-emerald-500/25 bg-emerald-500/10 p-3 text-center">
            <p className="text-[10px] font-black uppercase tracking-widest text-emerald-300/80">Correct</p>
            <p className="mt-0.5 text-xl font-black text-emerald-300 tabular-nums">{view.you.correct}</p>
          </div>
          <div className="rounded-xl border border-amber-500/25 bg-amber-500/10 p-3 text-center">
            <p className="text-[10px] font-black uppercase tracking-widest text-amber-300/80">Incorrect</p>
            <p className="mt-0.5 text-xl font-black text-amber-300 tabular-nums">{view.you.wrong}</p>
          </div>
          <div className="rounded-xl border border-polynurse-400/30 bg-polynurse-600/15 p-3 text-center">
            <p className="text-[10px] font-black uppercase tracking-widest text-purple-200/80">Accuracy</p>
            <p className="mt-0.5 text-xl font-black text-white tabular-nums">
              {view.myAccuracy != null ? `${view.myAccuracy}%` : '—'}
            </p>
          </div>
          <div className="rounded-xl border border-white/10 bg-white/5 p-3 text-center">
            <p className="text-[10px] font-black uppercase tracking-widest text-white/55">Score Diff</p>
            <p className={`mt-0.5 text-xl font-black tabular-nums ${
              view.scoreDiff > 0 ? 'text-gold-300' : view.scoreDiff < 0 ? 'text-amber-300' : 'text-white'
            }`}>
              {view.scoreDiff > 0 ? `+${view.scoreDiff}` : view.scoreDiff}
            </p>
          </div>
        </div>

        {/* Authoritative Scoreboard Table */}
        <div
          tabIndex={0}
          role="region"
          aria-labelledby={scoreboardHeadingId}
          className="overflow-x-auto rounded-2xl border border-white/10 bg-slate-950/60"
        >
          <table className="w-full text-left text-xs border-collapse">
            <caption className="sr-only">Authoritative final match scoreboard</caption>
            <thead>
              <tr className="border-b border-white/10 text-[10px] font-black uppercase tracking-widest text-white/50">
                <th scope="col" className="px-3.5 py-2.5">Metric</th>
                <th scope="col" className="px-3.5 py-2.5 text-right">{view.myDisplayName}</th>
                <th scope="col" className="px-3.5 py-2.5 text-right">{view.oppDisplayName}</th>
              </tr>
            </thead>
            <tbody className="divide-y divide-white/5 font-semibold">
              <tr>
                <th scope="row" className="px-3.5 py-2.5 text-white/75 font-bold">Final score</th>
                <td className="px-3.5 py-2.5 text-right text-white font-black tabular-nums">{view.you.points}</td>
                <td className="px-3.5 py-2.5 text-right text-white/80 font-black tabular-nums">{view.opp.points}</td>
              </tr>
              <tr>
                <th scope="row" className="px-3.5 py-2.5 text-white/75 font-bold">Correct answers</th>
                <td className="px-3.5 py-2.5 text-right text-emerald-300 tabular-nums">{view.you.correct}</td>
                <td className="px-3.5 py-2.5 text-right text-emerald-300/80 tabular-nums">{view.opp.correct}</td>
              </tr>
              <tr>
                <th scope="row" className="px-3.5 py-2.5 text-white/75 font-bold">Incorrect answers</th>
                <td className="px-3.5 py-2.5 text-right text-amber-300 tabular-nums">{view.you.wrong}</td>
                <td className="px-3.5 py-2.5 text-right text-amber-300/80 tabular-nums">{view.opp.wrong}</td>
              </tr>
              <tr>
                <th scope="row" className="px-3.5 py-2.5 text-white/75 font-bold">Accuracy</th>
                <td className="px-3.5 py-2.5 text-right text-white tabular-nums">
                  {view.myAccuracy != null ? `${view.myAccuracy}%` : '—'}
                </td>
                <td className="px-3.5 py-2.5 text-right text-white/80 tabular-nums">
                  {view.oppAccuracy != null ? `${view.oppAccuracy}%` : '—'}
                </td>
              </tr>
              <tr>
                <th scope="row" className="px-3.5 py-2.5 text-white/75 font-bold">Questions answered</th>
                <td className="px-3.5 py-2.5 text-right text-white tabular-nums">{view.you.answers} / {view.questionCount}</td>
                <td className="px-3.5 py-2.5 text-right text-white/80 tabular-nums">{view.opp.answers} / {view.questionCount}</td>
              </tr>
              <tr>
                <th scope="row" className="px-3.5 py-2.5 text-white/75 font-bold">Match duration</th>
                <td colSpan={2} className="px-3.5 py-2.5 text-right text-white/85 tabular-nums">
                  {view.durationLabel || 'Not recorded'}
                </td>
              </tr>
              <tr>
                <th scope="row" className="px-3.5 py-2.5 text-white/75 font-bold">Outcome</th>
                <td colSpan={2} className="px-3.5 py-2.5 text-right font-black text-gold-300">
                  {outcomeLabel}
                </td>
              </tr>
            </tbody>
          </table>
        </div>
      </section>

      {/* 3 & 4. MATCH INFORMATION & COURSE PLAYED */}
      <section className="rounded-[2rem] border border-white/10 bg-white/[0.04] p-5 space-y-4" aria-label="Match information and courses">
        <div className="grid grid-cols-1 sm:grid-cols-2 gap-3">
          <div className="rounded-2xl border border-white/10 bg-slate-950/60 p-4 space-y-2">
            <p className="text-[10px] font-black uppercase tracking-[0.2em] text-white/45">Match Info</p>
            <div className="flex items-center justify-between gap-2 text-xs">
              <span className="text-white/55">Reference</span>
              <button
                type="button"
                onClick={handleCopyMatchId}
                className="inline-flex items-center gap-1.5 font-mono text-[11px] font-bold text-purple-200 hover:text-white"
                title="Copy full match ID"
              >
                {view.matchRef}
                {copiedId ? <Check size={12} className="text-emerald-400" /> : <Copy size={12} />}
              </button>
            </div>
            <div className="flex items-center justify-between gap-2 text-xs">
              <span className="text-white/55">Date & time</span>
              <span className="font-bold text-white/90 text-right">{view.dateLabel || '—'}</span>
            </div>
            <div className="flex items-center justify-between gap-2 text-xs">
              <span className="text-white/55">Format</span>
              <span className="font-bold text-white/90">
                {view.practice ? 'Practice vs Tutor' : `1v1 Duel · ${view.stake} SC`}
              </span>
            </div>
          </div>

          <div className="rounded-2xl border border-polynurse-400/25 bg-polynurse-900/15 p-4 space-y-2.5">
            <p className="text-[10px] font-black uppercase tracking-[0.2em] text-purple-300">MATCH COURSE</p>
            {view.coursesPlayed.length > 0 ? (
              <ul className="space-y-1.5">
                {view.coursesPlayed.map((c) => (
                  <li key={c} className="flex items-center gap-2 text-sm font-black text-white">
                    <BookOpen size={14} className="text-gold-300 shrink-0" />
                    <span>{c}</span>
                  </li>
                ))}
              </ul>
            ) : (
              <p className="text-xs font-medium text-white/55">Course metadata unavailable for this legacy match.</p>
            )}
            {view.courseBreakdown.length > 0 && (
              <div className="pt-1 border-t border-white/10 space-y-1.5">
                {view.courseBreakdown.map((cb) => (
                  <div key={cb.course} className="flex items-center justify-between gap-2 text-xs">
                    <span className="text-white/70 truncate">{cb.course}</span>
                    <span className="font-bold text-white/90 tabular-nums shrink-0">
                      {cb.correct}/{cb.answered} ({cb.accuracy != null ? `${cb.accuracy}%` : '—'})
                    </span>
                  </div>
                ))}
              </div>
            )}
          </div>
        </div>
      </section>

      {/* 5. EXPANDABLE: YOUR MATCH BREAKDOWN */}
      <section ref={breakdownRef} className="rounded-[2rem] border border-white/10 bg-white/[0.04] overflow-hidden">
        <details
          open={breakdownOpen}
          onToggle={(e) => setBreakdownOpen(e.currentTarget.open)}
          className="group"
        >
          <summary className="flex cursor-pointer list-none items-center justify-between gap-3 p-5 select-none hover:bg-white/[0.03] transition-colors">
            <span className="flex items-center gap-2.5 text-xs font-black uppercase tracking-[0.2em] text-white">
              <Target size={16} className="text-purple-300" />
              YOUR MATCH BREAKDOWN
            </span>
            <ChevronDown
              size={18}
              className={`text-white/60 transition-transform duration-200 ${breakdownOpen ? 'rotate-180' : ''}`}
            />
          </summary>

          <div className="border-t border-white/10 p-5 space-y-4">
            <div className="grid grid-cols-2 sm:grid-cols-3 gap-2.5 text-xs">
              <div className="rounded-xl bg-white/5 p-3">
                <p className="text-[10px] font-black uppercase tracking-widest text-white/45">Total questions</p>
                <p className="mt-1 text-lg font-black text-white tabular-nums">{view.questionCount}</p>
              </div>
              <div className="rounded-xl bg-white/5 p-3">
                <p className="text-[10px] font-black uppercase tracking-widest text-white/45">Correct / Wrong</p>
                <p className="mt-1 text-lg font-black text-white tabular-nums">
                  <span className="text-emerald-300">{view.you.correct}</span>
                  <span className="text-white/30 mx-1">/</span>
                  <span className="text-amber-300">{view.you.wrong}</span>
                </p>
              </div>
              <div className="rounded-xl bg-white/5 p-3">
                <p className="text-[10px] font-black uppercase tracking-widest text-white/45">Accuracy</p>
                <p className="mt-1 text-lg font-black text-white tabular-nums">
                  {view.myAccuracy != null ? `${view.myAccuracy}%` : '—'}
                </p>
              </div>
              {view.you.skipped > 0 && (
                <div className="rounded-xl bg-white/5 p-3">
                  <p className="text-[10px] font-black uppercase tracking-widest text-white/45">Skipped</p>
                  <p className="mt-1 text-lg font-black text-white/80 tabular-nums">{view.you.skipped}</p>
                </div>
              )}
              {view.timing.hasTiming && view.timing.avgResponseSec != null && (
                <div className="rounded-xl bg-white/5 p-3">
                  <p className="text-[10px] font-black uppercase tracking-widest text-white/45">Avg response</p>
                  <p className="mt-1 text-lg font-black text-white tabular-nums">{view.timing.avgResponseSec}s</p>
                </div>
              )}
              {view.timing.hasTiming && view.timing.fastestCorrectSec != null && (
                <div className="rounded-xl bg-white/5 p-3">
                  <p className="text-[10px] font-black uppercase tracking-widest text-white/45">Fastest correct</p>
                  <p className="mt-1 text-lg font-black text-emerald-300 tabular-nums">{view.timing.fastestCorrectSec}s</p>
                </div>
              )}
              {view.timing.hasTiming && view.timing.longestResponseSec != null && (
                <div className="rounded-xl bg-white/5 p-3">
                  <p className="text-[10px] font-black uppercase tracking-widest text-white/45">Longest response</p>
                  <p className="mt-1 text-lg font-black text-amber-300 tabular-nums">{view.timing.longestResponseSec}s</p>
                </div>
              )}
            </div>

            {view.timing.myProgression.length >= 2 && (
              <ScoreProgressionChart
                myProgression={view.timing.myProgression}
                oppProgression={view.timing.oppProgression}
                myLabel={view.myDisplayName}
                oppLabel={view.oppDisplayName}
              />
            )}

            {view.courseBreakdown.length > 0 && (
              <div className="space-y-2">
                <p className="text-[10px] font-black uppercase tracking-widest text-white/50">Course performance</p>
                {view.courseBreakdown.map((cb) => (
                  <div key={cb.course} className="rounded-xl border border-white/10 bg-slate-950/60 px-3.5 py-2.5 flex items-center justify-between gap-3 text-xs">
                    <div className="min-w-0">
                      <p className="font-bold text-white truncate">{cb.course}</p>
                      <p className="text-[11px] text-white/55">
                        {cb.answered} answered · {cb.correct} correct · {cb.incorrect} incorrect
                      </p>
                    </div>
                    <span className="font-black text-purple-200 tabular-nums shrink-0">
                      {cb.accuracy != null ? `${cb.accuracy}%` : '—'}
                    </span>
                  </div>
                ))}
              </div>
            )}
          </div>
        </details>
      </section>

      {/* 6. SC COIN SETTLEMENT (Hidden when match has no SC stake) */}
      {view.settlement?.hasStake && view.stake > 0 && (
        <section className="rounded-[2rem] border border-gold-400/30 bg-gradient-to-br from-amber-500/10 to-slate-950 p-5 space-y-3" aria-label="Smart Coin settlement">
          <div className="flex items-center justify-between gap-2 flex-wrap">
            <span className="flex items-center gap-2 text-xs font-black uppercase tracking-[0.2em] text-gold-300">
              <Coins size={16} /> SC Coin Settlement
            </span>
            <span className={`rounded-full px-2.5 py-0.5 text-[10px] font-black uppercase tracking-wider ${
              view.settlement.status === 'completed'
                ? 'bg-emerald-500/15 border border-emerald-400/40 text-emerald-300'
                : 'bg-amber-500/15 border border-amber-400/40 text-amber-300'
            }`}>
              {view.settlement.status === 'completed' ? 'Completed · Ledger Verified' : 'Settlement Pending'}
            </span>
          </div>

          <div className="grid grid-cols-3 gap-2 text-center">
            <div className="rounded-xl border border-white/10 bg-black/30 p-3">
              <p className="text-[10px] font-black uppercase tracking-widest text-white/45">Stake</p>
              <p className="mt-1 text-base font-black text-white tabular-nums">{view.settlement.stakeCommitted} SC</p>
            </div>
            <div className="rounded-xl border border-white/10 bg-black/30 p-3">
              <p className="text-[10px] font-black uppercase tracking-widest text-white/45">
                {isLoss ? 'Returned' : 'Received'}
              </p>
              <p className="mt-1 text-base font-black text-white tabular-nums">
                {view.settlement.status === 'completed'
                  ? `${view.settlement.amountReceived ?? 0} SC`
                  : 'Pending'}
              </p>
            </div>
            <div className="rounded-xl border border-white/10 bg-black/30 p-3">
              <p className="text-[10px] font-black uppercase tracking-widest text-white/45">Net change</p>
              <p className={`mt-1 text-base font-black tabular-nums ${
                view.settlement.status !== 'completed'
                  ? 'text-amber-300'
                  : (view.settlement.netChange ?? 0) > 0
                    ? 'text-emerald-300'
                    : (view.settlement.netChange ?? 0) < 0
                      ? 'text-amber-300'
                      : 'text-white/80'
              }`}>
                {view.settlement.status !== 'completed'
                  ? 'Pending'
                  : (view.settlement.netChange ?? 0) > 0
                    ? `+${view.settlement.netChange} SC`
                    : `${view.settlement.netChange ?? 0} SC`}
              </p>
            </div>
          </div>

          {view.settlement.status !== 'completed' && (
            <div className="flex items-center justify-between gap-3 rounded-xl border border-amber-400/30 bg-amber-500/10 px-3.5 py-2.5 text-xs">
              <span className="font-medium text-amber-100">
                Ledger verification is still syncing. Coins are only credited once the server ledger confirms settlement.
              </span>
              {onRefreshResult && (
                <button
                  type="button"
                  onClick={handleRefreshSettlement}
                  disabled={refreshingSettlement}
                  className="shrink-0 rounded-lg bg-amber-400 px-3 py-1.5 text-[10px] font-black uppercase tracking-wider text-slate-950 disabled:opacity-50"
                >
                  {refreshingSettlement ? 'Checking…' : 'Check'}
                </button>
              )}
            </div>
          )}
        </section>
      )}

      {/* 7. QUESTION REVIEW: REVIEW YOUR ROUND */}
      {view.review.length > 0 && (
        <section ref={reviewRef} className="rounded-[2rem] border border-white/10 bg-white/[0.04] overflow-hidden">
          <details
            open={reviewOpen}
            onToggle={(e) => setReviewOpen(e.currentTarget.open)}
            className="group"
          >
            <summary className="flex cursor-pointer list-none items-center justify-between gap-3 p-5 select-none hover:bg-white/[0.03] transition-colors">
              <span className="flex items-center gap-2.5 text-xs font-black uppercase tracking-[0.2em] text-purple-200">
                <Brain size={16} className="text-purple-300" />
                REVIEW YOUR ROUND ({view.review.length})
              </span>
              <ChevronDown
                size={18}
                className={`text-white/60 transition-transform duration-200 ${reviewOpen ? 'rotate-180' : ''}`}
              />
            </summary>

            <div className="border-t border-white/10 p-5 space-y-4">
              <div className="flex flex-wrap gap-2" role="tablist" aria-label="Filter round questions">
                {[
                  { id: 'all', label: `All (${view.review.length})` },
                  { id: 'incorrect', label: `Incorrect (${wrongReviewCount})` },
                  { id: 'correct', label: `Correct (${view.review.filter((r) => r.isCorrect).length})` },
                ].map((tab) => (
                  <button
                    key={tab.id}
                    type="button"
                    role="tab"
                    aria-selected={reviewFilter === tab.id}
                    onClick={() => setReviewFilter(tab.id)}
                    className={`rounded-full px-3 py-1.5 text-[10px] font-black uppercase tracking-wider transition-colors ${
                      reviewFilter === tab.id
                        ? 'bg-polynurse-600 text-white'
                        : 'border border-white/15 bg-white/5 text-white/65 hover:text-white'
                    }`}
                  >
                    {tab.label}
                  </button>
                ))}
              </div>

              {filteredReview.length === 0 ? (
                <p className="text-xs font-medium text-white/55 text-center py-4">
                  No questions match this filter.
                </p>
              ) : (
                <div className="space-y-3 max-h-[32rem] overflow-y-auto pr-1">
                  {filteredReview.map((rv) => (
                    <article
                      key={rv.index}
                      className={`rounded-2xl border p-4 text-xs space-y-2 ${
                        rv.skipped
                          ? 'border-white/10 bg-white/[0.03]'
                          : rv.isCorrect
                            ? 'border-emerald-500/25 bg-emerald-500/[0.06]'
                            : 'border-amber-500/25 bg-amber-500/[0.06]'
                      }`}
                    >
                      <div className="flex items-start justify-between gap-2 flex-wrap">
                        <span className="text-[10px] font-black uppercase tracking-widest text-white/45">
                          Q{rv.index + 1}
                          {rv.course || rv.subject ? ` · ${rv.course || rv.subject}` : ''}
                          {rv.difficulty ? ` · ${rv.difficulty}` : ''}
                        </span>
                        <span className={`rounded-full px-2 py-0.5 text-[10px] font-black uppercase tracking-wider ${
                          rv.skipped
                            ? 'bg-white/10 text-white/60'
                            : rv.isCorrect
                              ? 'bg-emerald-500/20 text-emerald-300'
                              : 'bg-amber-500/20 text-amber-300'
                        }`}>
                          {rv.skipped ? 'Skipped · 0 pts' : rv.isCorrect ? `Correct · +${rv.points} pt${rv.points === 1 ? '' : 's'}` : 'Incorrect · 0 pts'}
                        </span>
                      </div>

                      <p className="text-sm font-bold text-white leading-snug">{rv.question}</p>

                      <div className="space-y-1 pt-1">
                        {!rv.skipped && (
                          <p className={rv.isCorrect ? 'text-emerald-300 font-bold' : 'text-amber-200 font-bold'}>
                            Your answer: {rv.selected}
                          </p>
                        )}
                        {rv.correctAnswer && (!rv.isCorrect || rv.skipped) && (
                          <p className="text-emerald-300 font-bold">
                            Correct answer: {rv.correctAnswer}
                          </p>
                        )}
                        {rv.explanation && (
                          <p className="text-slate-300 font-medium leading-relaxed pt-1 border-t border-white/10">
                            {rv.explanation}
                          </p>
                        )}
                        {!rv.explanation && rv.hint && (
                          <p className="text-slate-400 italic font-medium pt-1">Hint: {rv.hint}</p>
                        )}
                      </div>
                    </article>
                  ))}
                </div>
              )}
            </div>
          </details>
        </section>
      )}

      {/* 8. REMATCH & NEXT ACTIONS */}
      <section className="rounded-[2rem] border border-white/10 bg-white/[0.04] p-5 space-y-3" aria-label="Next actions">
        {/* Confirmed Rematch Flow */}
        {rematchConfirmOpen && (
          <div className="rounded-2xl border border-polynurse-400/40 bg-polynurse-900/25 p-4 space-y-3">
            <div className="flex items-start justify-between gap-2">
              <div>
                <p className="text-xs font-black uppercase tracking-widest text-purple-200">Confirm Rematch</p>
                <p className="mt-1 text-xs text-white/75">
                  {view.oppIsBot
                    ? `Start a free practice rematch against ${view.oppDisplayName}${view.courseSubject ? ` in ${view.courseSubject}` : ''}?`
                    : `Send a ${view.stake || 2} SC duel challenge to ${view.oppDisplayName}${view.courseSubject ? ` in ${view.courseSubject}` : ''}? Nothing is held until they accept.`}
                </p>
              </div>
              <button
                type="button"
                onClick={() => setRematchConfirmOpen(false)}
                aria-label="Cancel rematch"
                className="p-1 text-white/50 hover:text-white"
              >
                <X size={16} />
              </button>
            </div>
            <div className="flex gap-2">
              <button
                type="button"
                onClick={() => setRematchConfirmOpen(false)}
                className="flex-1 min-h-[44px] rounded-xl border border-white/15 bg-white/5 text-xs font-black uppercase tracking-wider text-white/75"
              >
                Cancel
              </button>
              <button
                type="button"
                disabled={rematchState?.busy}
                onClick={() => {
                  if (view.oppIsBot) {
                    onRematchBot?.(view.opponentBot, view.oppDisplayName, view.course || view.courseSubject);
                  } else {
                    onRematchHuman?.({
                      userId: view.opponentUserId,
                      name: view.oppDisplayName,
                      stake: view.stake || 2,
                      course: view.course || view.courseSubject,
                    });
                  }
                  setRematchConfirmOpen(false);
                }}
                className="flex-1 min-h-[44px] rounded-xl bg-gradient-to-r from-polynurse-600 to-indigo-600 text-xs font-black uppercase tracking-wider text-white disabled:opacity-50"
              >
                {rematchState?.busy ? 'Sending…' : view.oppIsBot ? 'Start Practice' : 'Send Challenge'}
              </button>
            </div>
          </div>
        )}

        {rematchState?.message && (
          <div className={`rounded-xl border px-4 py-2.5 text-xs font-bold ${
            rematchState.ok
              ? 'border-emerald-400/35 bg-emerald-500/10 text-emerald-200'
              : 'border-amber-400/35 bg-amber-500/10 text-amber-200'
          }`}>
            {rematchState.message}
          </div>
        )}

        <div className="grid grid-cols-1 sm:grid-cols-2 gap-3">
          {(view.oppIsBot ? !!view.opponentBot : !!view.opponentUserId) && (
            <button
              type="button"
              onClick={() => setRematchConfirmOpen(true)}
              className="min-h-[48px] w-full rounded-2xl bg-gradient-to-r from-polynurse-600 to-indigo-600 px-4 py-3 text-xs font-black uppercase tracking-widest text-white shadow-lg shadow-polynurse-600/25 active:scale-[0.98] transition-all flex items-center justify-center gap-2"
            >
              <RefreshCw size={15} /> Rematch {view.oppDisplayName}
            </button>
          )}

          {isLoss && weakestCourse && onNavigatePractice && (
            <button
              type="button"
              onClick={() => onNavigatePractice(weakestCourse.practiceSubject)}
              className="min-h-[48px] w-full rounded-2xl border border-amber-400/40 bg-amber-500/15 px-4 py-3 text-xs font-black uppercase tracking-widest text-amber-200 hover:bg-amber-500/20 active:scale-[0.98] transition-all flex items-center justify-center gap-2"
            >
              <BookOpen size={15} /> Practise {weakestCourse.course}
            </button>
          )}

          {isLoss && wrongReviewCount > 0 && (
            <button
              type="button"
              onClick={openIncorrectReview}
              className="min-h-[48px] w-full rounded-2xl border border-white/15 bg-white/5 px-4 py-3 text-xs font-black uppercase tracking-widest text-white hover:bg-white/10 active:scale-[0.98] transition-all flex items-center justify-center gap-2"
            >
              <Brain size={15} /> Review Incorrect ({wrongReviewCount})
            </button>
          )}

          {isWin && onChallengeAnother && (
            <button
              type="button"
              onClick={onChallengeAnother}
              className="min-h-[48px] w-full rounded-2xl border border-gold-400/40 bg-gold-400/15 px-4 py-3 text-xs font-black uppercase tracking-widest text-gold-200 hover:bg-gold-400/20 active:scale-[0.98] transition-all flex items-center justify-center gap-2"
            >
              <Swords size={15} /> Challenge Another Player
            </button>
          )}

          {isWin && onViewLeaderboard && (
            <button
              type="button"
              onClick={onViewLeaderboard}
              className="min-h-[48px] w-full rounded-2xl border border-white/15 bg-white/5 px-4 py-3 text-xs font-black uppercase tracking-widest text-white hover:bg-white/10 active:scale-[0.98] transition-all flex items-center justify-center gap-2"
            >
              <Trophy size={15} /> View Leaderboard
            </button>
          )}

          {isWin && (
            <button
              type="button"
              onClick={scrollToBreakdown}
              className="min-h-[48px] w-full rounded-2xl border border-white/15 bg-white/5 px-4 py-3 text-xs font-black uppercase tracking-widest text-white hover:bg-white/10 active:scale-[0.98] transition-all flex items-center justify-center gap-2"
            >
              <Target size={15} /> Review Performance
            </button>
          )}

          <button
            type="button"
            onClick={handleShare}
            className="min-h-[48px] w-full rounded-2xl border border-white/15 bg-white/5 px-4 py-3 text-xs font-black uppercase tracking-widest text-white hover:bg-white/10 active:scale-[0.98] transition-all flex items-center justify-center gap-2"
          >
            <Share2 size={15} /> {shareState === 'copied' ? 'Summary Copied' : shareState === 'shared' ? 'Shared!' : 'Share Summary'}
          </button>

          {view.opponentUserId && !view.oppIsBot && onViewOpponent && (
            <button
              type="button"
              onClick={() => onViewOpponent(view.opponentUserId, view.oppDisplayName)}
              className="min-h-[48px] w-full rounded-2xl border border-white/15 bg-white/5 px-4 py-3 text-xs font-black uppercase tracking-widest text-white hover:bg-white/10 active:scale-[0.98] transition-all flex items-center justify-center gap-2"
            >
              <User size={15} /> Opponent Profile
            </button>
          )}

          {onOpenHistory && (
            <button
              type="button"
              onClick={onOpenHistory}
              className="min-h-[48px] w-full rounded-2xl border border-white/15 bg-white/5 px-4 py-3 text-xs font-black uppercase tracking-widest text-white hover:bg-white/10 active:scale-[0.98] transition-all flex items-center justify-center gap-2"
            >
              <History size={15} /> Match History
            </button>
          )}

          <button
            type="button"
            onClick={onBackToLobby}
            className="min-h-[48px] w-full rounded-2xl border border-white/15 bg-white/10 px-4 py-3 text-xs font-black uppercase tracking-widest text-white hover:bg-white/15 active:scale-[0.98] transition-all sm:col-span-2"
          >
            Return to 1v1 Lobby
          </button>
        </div>
      </section>
    </motion.div>
  );
}
