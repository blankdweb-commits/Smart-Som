import { resolvePracticeSubject } from '../data/courses';

export const formatDuration = (seconds) => {
  if (seconds == null || !Number.isFinite(Number(seconds)) || Number(seconds) < 0) {
    return null;
  }
  const total = Math.round(Number(seconds));
  const m = Math.floor(total / 60);
  const s = total % 60;
  if (m <= 0) return `${s}s`;
  return `${m}m ${String(s).padStart(2, '0')}s`;
};

export const formatMatchTimestamp = (iso) => {
  if (!iso) return null;
  const ms = Date.parse(iso);
  if (!Number.isFinite(ms)) return null;
  try {
    return new Intl.DateTimeFormat(undefined, {
      month: 'short',
      day: 'numeric',
      year: 'numeric',
      hour: 'numeric',
      minute: '2-digit',
    }).format(new Date(ms));
  } catch {
    return new Date(ms).toLocaleString();
  }
};

export const cardFrom = (c) => ({
  answers: Number(c?.answers) || 0,
  correct: Number(c?.correct) || 0,
  wrong: Number(c?.incorrect ?? c?.wrong) || 0,
  skipped: Number(c?.skipped) || 0,
  points: Number(c?.points) || 0,
});

export const computeAccuracy = (card) => {
  const answered = Number(card?.answers) || 0;
  if (answered <= 0) return null;
  const correct = Number(card?.correct) || 0;
  return Math.round((correct / answered) * 100);
};

/**
 * Computes genuine response-time metrics and timestamped score progression
 * ONLY when persisted server timestamps (startsAt + answeredAt) exist.
 * Never fabricates timings or progression points.
 */
export const computeTimingMetrics = (startsAt, myAnswers = [], opponentAnswers = []) => {
  const startMs = startsAt ? Date.parse(startsAt) : NaN;
  if (!Number.isFinite(startMs) || !Array.isArray(myAnswers) || myAnswers.length === 0) {
    return {
      hasTiming: false,
      avgResponseSec: null,
      fastestCorrectSec: null,
      longestResponseSec: null,
      myProgression: [],
      oppProgression: [],
    };
  }

  const validMine = myAnswers
    .map((a) => ({ ...a, _ts: a?.answeredAt ? Date.parse(a.answeredAt) : NaN }))
    .filter((a) => Number.isFinite(a._ts) && a._ts >= startMs)
    .sort((a, b) => (a._ts - b._ts) || ((a.index ?? 0) - (b.index ?? 0)));

  if (validMine.length === 0) {
    return {
      hasTiming: false,
      avgResponseSec: null,
      fastestCorrectSec: null,
      longestResponseSec: null,
      myProgression: [],
      oppProgression: [],
    };
  }

  const intervals = [];
  const correctIntervals = [];
  const myProgression = [];
  let prevTs = startMs;
  let cumPts = 0;

  for (const a of validMine) {
    const deltaMs = Math.max(0, a._ts - prevTs);
    prevTs = a._ts;
    intervals.push(deltaMs);
    if (a.isCorrect && !a.skipped) {
      correctIntervals.push(deltaMs);
    }
    cumPts += Number(a.points) || 0;
    myProgression.push({
      tSec: Math.round(((a._ts - startMs) / 1000) * 10) / 10,
      points: cumPts,
      index: a.index,
      isCorrect: !!a.isCorrect,
      skipped: !!a.skipped,
    });
  }

  // Ensure timestamps actually reflect elapsed intervals (not all identical)
  const hasRealVariation = intervals.some((d) => d > 0);
  const avgResponseSec = hasRealVariation
    ? Math.round((intervals.reduce((s, d) => s + d, 0) / intervals.length / 1000) * 10) / 10
    : null;
  const fastestCorrectSec = hasRealVariation && correctIntervals.length > 0
    ? Math.round((Math.min(...correctIntervals) / 1000) * 10) / 10
    : null;
  const longestResponseSec = hasRealVariation
    ? Math.round((Math.max(...intervals) / 1000) * 10) / 10
    : null;

  const validOpp = Array.isArray(opponentAnswers)
    ? opponentAnswers
        .map((a) => ({ ...a, _ts: a?.answeredAt ? Date.parse(a.answeredAt) : NaN }))
        .filter((a) => Number.isFinite(a._ts) && a._ts >= startMs)
        .sort((a, b) => (a._ts - b._ts) || ((a.index ?? 0) - (b.index ?? 0)))
    : [];

  const oppProgression = [];
  let oppCum = 0;
  for (const a of validOpp) {
    oppCum += Number(a.points) || 0;
    oppProgression.push({
      tSec: Math.round(((a._ts - startMs) / 1000) * 10) / 10,
      points: oppCum,
      index: a.index,
    });
  }

  return {
    hasTiming: hasRealVariation,
    avgResponseSec,
    fastestCorrectSec,
    longestResponseSec,
    myProgression: myProgression.length >= 2 && hasRealVariation ? myProgression : [],
    oppProgression: oppProgression.length >= 2 && hasRealVariation ? oppProgression : [],
  };
};

/**
 * Selects motivational loser message strictly from actual persisted match facts.
 */
export const getMotivationalMessage = ({ scoreDiff, myAccuracy }) => {
  if (scoreDiff != null && Math.abs(scoreDiff) <= 3) {
    return 'You were closer than you think. One better round could change everything.';
  }
  if (myAccuracy != null && myAccuracy >= 60) {
    return 'Keep sharpening your clinical knowledge. The rematch is waiting.';
  }
  return 'Your next victory starts with what you learn from this one.';
};

/**
 * Finds the weakest verified course area from actual answered questions.
 * Returns null if no course has verified incorrect answers.
 */
export const getWeakestVerifiedCourse = (courseBreakdown = []) => {
  if (!Array.isArray(courseBreakdown) || courseBreakdown.length === 0) return null;
  const candidates = courseBreakdown.filter((c) => {
    const answered = Number(c?.answered) || 0;
    const wrong = Number(c?.incorrect) || 0;
    const nonSkippedAnswered = answered - (Number(c?.skipped) || 0);
    return nonSkippedAnswered > 0 && wrong > 0 && resolvePracticeSubject(c.course);
  });
  if (candidates.length === 0) return null;

  candidates.sort((a, b) => {
    const accA = a.accuracy ?? 100;
    const accB = b.accuracy ?? 100;
    if (accA !== accB) return accA - accB;
    return (Number(b.incorrect) || 0) - (Number(a.incorrect) || 0);
  });

  const weakest = candidates[0];
  return {
    course: weakest.course,
    accuracy: weakest.accuracy,
    incorrect: weakest.incorrect,
    practiceSubject: resolvePracticeSubject(weakest.course),
  };
};

/**
 * Normalizes the authoritative server state/settlement into one canonical view model.
 */
export const buildAuthoritativeMatchView = ({ state, settleResult, meId, fallbackName = 'You', fallbackOppName = 'Opponent' }) => {
  const src = state?.ok ? state : settleResult?.ok ? settleResult : null;
  if (!src) return null;

  const status = src.status;
  if (status !== 'completed' && status !== 'abandoned') return null;

  const outcomeObj = src.outcome || settleResult?.outcome || {};
  const breakdown = Array.isArray(outcomeObj?.breakdown)
    ? outcomeObj.breakdown
    : Array.isArray(settleResult?.breakdown)
      ? settleResult.breakdown
      : [];

  const meRow = breakdown.find((p) => p?.playerId && meId && p.playerId === meId) || null;
  const oppRow = breakdown.find((p) => !p?.playerId || (meId && p.playerId !== meId)) || null;

  const you = meRow ? cardFrom(meRow) : cardFrom(src.myScore);
  const opp = oppRow ? cardFrom(oppRow) : cardFrom(src.opponentScore);

  // Names are resolved by ROLE, never from the per-row `name` field first.
  // The live _arena_resolve labels every breakdown row with the OTHER
  // player's name (it reuses v_name, which exists for the duels history row),
  // so trusting meRow.name/oppRow.name swaps the winner and loser on the
  // result page. Role-based myDisplayName/opponentName from arena_state are
  // correct, then the caller's fallbacks; row names only as a last resort.
  const myDisplayName = src.myDisplayName || fallbackName || meRow?.name;
  const oppIsBot = !!(oppRow?.isBot ?? src.opponentIsBot);
  const oppDisplayName = src.opponentName || fallbackOppName || oppRow?.name;

  const draw = !!(src.draw ?? outcomeObj.draw ?? settleResult?.draw);
  const winnerId = src.winnerId ?? outcomeObj.winnerId ?? settleResult?.winnerId ?? null;
  const youWon = status === 'completed'
    ? (!draw && (winnerId ? winnerId === meId : (src.youWon ?? settleResult?.youWon ?? meRow?.result === 'win')))
    : false;

  const reason = src.reason || src.abandonReason || outcomeObj.reason || settleResult?.reason || null;
  const stake = Number(src.stake ?? outcomeObj.stake ?? settleResult?.stake ?? 0);

  const settlement = src.settlement || settleResult?.settlement || (stake > 0 ? {
    hasStake: true,
    stakeCommitted: stake,
    amountHeld: stake,
    amountReceived: null,
    netChange: Number.isFinite(Number(settleResult?.myDelta ?? meRow?.delta)) ? Number(settleResult?.myDelta ?? meRow?.delta) : null,
    status: meRow?.settled === false ? 'pending' : (src.outcome ? 'completed' : 'pending'),
    ledgerEntries: [],
  } : {
    hasStake: false,
    stakeCommitted: 0,
    amountHeld: 0,
    amountReceived: 0,
    netChange: 0,
    status: 'none',
    ledgerEntries: [],
  });

  const coursesPlayed = Array.isArray(src.coursesPlayed) && src.coursesPlayed.length > 0
    ? src.coursesPlayed
    : (src.courseSubject ? [src.courseSubject] : (src.course ? [src.course] : []));

  const courseBreakdown = Array.isArray(src.courseBreakdown) ? src.courseBreakdown : [];
  const durationSeconds = src.durationSeconds ?? outcomeObj.durationSeconds ?? settleResult?.durationSeconds ?? null;
  const completedAt = src.completedAt || outcomeObj.completedAt || settleResult?.completedAt || null;
  const createdAt = src.createdAt || settleResult?.createdAt || null;
  const startsAt = src.startsAt || settleResult?.startsAt || null;

  const myAccuracy = computeAccuracy(you);
  const oppAccuracy = computeAccuracy(opp);
  const scoreDiff = you.points - opp.points;

  const timing = computeTimingMetrics(
    startsAt,
    Array.isArray(src.myAnswers) ? src.myAnswers : [],
    Array.isArray(src.opponentAnswers) ? src.opponentAnswers : []
  );

  const review = Array.isArray(src.review) ? src.review : [];

  return {
    matchId: src.matchId,
    matchRef: String(src.matchId || '').slice(0, 8).toUpperCase(),
    status,
    reason,
    draw,
    youWon,
    outcomeKey: status === 'abandoned' ? 'abandoned' : draw ? 'draw' : youWon ? 'win' : 'loss',
    stake,
    practice: stake === 0,
    questionCount: Number(src.questionCount) || 40,
    myUserId: src.myUserId || meId || null,
    myDisplayName,
    opponentUserId: src.opponentUserId || (oppIsBot ? null : oppRow?.playerId) || null,
    oppDisplayName,
    oppIsBot,
    opponentBot: src.opponentBot || null,
    winnerName: draw ? 'Draw' : youWon ? myDisplayName : oppDisplayName,
    forfeiterName: status === 'abandoned' && ['forfeit', 'grace_expired'].includes(reason)
      ? (meRow?.result === 'loss' ? myDisplayName : oppRow?.result === 'loss' ? oppDisplayName : null)
      : null,
    you,
    opp,
    myAccuracy,
    oppAccuracy,
    scoreDiff,
    course: src.course || outcomeObj.course || null,
    courseSubject: src.courseSubject || outcomeObj.courseSubject || null,
    coursesPlayed,
    courseBreakdown,
    durationSeconds,
    durationLabel: formatDuration(durationSeconds),
    createdAt,
    startsAt,
    completedAt,
    dateLabel: formatMatchTimestamp(completedAt || createdAt),
    settlement,
    timing,
    review,
  };
};
