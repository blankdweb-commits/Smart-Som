import React, { useMemo, useState } from "react";
import ArenaResultScreen from "./ArenaResultScreen.jsx";
import ResultShareModal from "../ResultShareModal.jsx";
import { buildAuthoritativeMatchView } from "../../utils/arenaResultMetrics";
import { COURSES } from "../../data/courses";

const DOT = " " + String.fromCharCode(183) + " ";

const SUBJECT_TO_PICKER = {
  "Pharmacology": "Pharmacology",
  "Foundation of Nursing": "FON",
  "Medical-Surgical Nursing": "Medsurg",
  "Anatomy & Physiology": "Anatomy",
  "Reproductive Health and Maternity Nursing": "Reproductive Health",
};

const toNum = (v) => (typeof v === "number" && Number.isFinite(v) ? v : typeof v === "string" && v.trim() !== "" && Number.isFinite(Number(v)) ? Number(v) : undefined);

function resolveServerCourseLabel(rawCourse, rawSubject) {
  const c = typeof rawCourse === "string" ? rawCourse.trim() : "";
  if (c) {
    if (COURSES.includes(c)) return c;
    if (SUBJECT_TO_PICKER[c]) return SUBJECT_TO_PICKER[c];
    return c;
  }
  const s = typeof rawSubject === "string" ? rawSubject.trim() : "";
  if (s && SUBJECT_TO_PICKER[s]) return SUBJECT_TO_PICKER[s];
  return null;
}

function resolveOutcomeAndLeft(matchView, matchState, settleResult, meId) {
  // matchView is null until the server reaches a terminal state
  // (buildAuthoritativeMatchView returns null for loading/unconfirmed), and
  // this helper is also called unconditionally below for the share-image
  // card — never dereference a null view (that crashed the result page
  // into the ErrorBoundary before the unconfirmed screen could render).
  if (!matchView) return { outcome: undefined, iLeft: false, isPractice: false };
  const src = matchState?.ok ? matchState : settleResult?.ok ? settleResult : {};
  const outcomeObj = src.outcome || settleResult?.outcome || {};
  const breakdown = Array.isArray(outcomeObj?.breakdown)
    ? outcomeObj.breakdown
    : Array.isArray(settleResult?.breakdown)
      ? settleResult.breakdown
      : [];
  const meRow = breakdown.find((p) => p?.playerId && meId && p.playerId === meId) || null;
  const oppRow = breakdown.find((p) => !p?.playerId || (meId && p.playerId !== meId)) || null;
  const winnerId = src.winnerId ?? outcomeObj.winnerId ?? settleResult?.winnerId ?? null;

  const isPractice = Boolean(
    matchState?.practice === true ||
      settleResult?.practice === true ||
      matchView.oppIsBot ||
      matchView.opponentBot ||
      (matchView.status === "completed" && matchView.practice)
  );
  if (isPractice) {
    return { outcome: "practice", iLeft: false, isPractice: true };
  }

  if (matchView.status === "completed") {
    if (matchView.draw) return { outcome: "draw", iLeft: false, isPractice: false };
    if (matchView.youWon === true) return { outcome: "win", iLeft: false, isPractice: false };
    const explicitLoss =
      (winnerId && meId && winnerId !== meId) ||
      meRow?.result === "loss" ||
      oppRow?.result === "win" ||
      src.youWon === false ||
      settleResult?.youWon === false;
    if (explicitLoss) return { outcome: "loss", iLeft: false, isPractice: false };
    return { outcome: undefined, iLeft: false, isPractice: false };
  }

  if (matchView.status === "abandoned") {
    if (matchView.reason === "forfeit" || matchView.reason === "grace_expired") {
      const iLeft = Boolean(
        (matchView.forfeiterName && matchView.forfeiterName === matchView.myDisplayName) ||
          meRow?.result === "loss" ||
          settleResult?.myOutcome === "loss" ||
          (winnerId && meId && winnerId !== meId)
      );
      if (iLeft) return { outcome: "loss", iLeft: true, isPractice: false };
      const oppLeft = Boolean(
        (matchView.forfeiterName && matchView.forfeiterName === matchView.oppDisplayName) ||
          oppRow?.result === "loss" ||
          matchView.youWon === true ||
          (winnerId && meId && winnerId === meId)
      );
      if (oppLeft) return { outcome: "forfeit", iLeft: false, isPractice: false };
      return { outcome: undefined, iLeft: false, isPractice: false };
    }
    if (matchView.draw) return { outcome: "draw", iLeft: false, isPractice: false };
    return { outcome: undefined, iLeft: false, isPractice: false };
  }

  return { outcome: undefined, iLeft: false, isPractice: false };
}

export default function ArenaResultHost({
  settleState,
  matchState,
  settleResult,
  meId,
  myDisplayName,
  opponentName,
  myCard,
  review,
  onRematch,
  onNewOpponent,
  onChangeCourse,
  onBack,
  onRetryConfirm,
  onPractiseAgain,
  onPlayRanked,
  errorCopy = {},
}) {
  const [actionError, setActionError] = useState(null);
  const [rematchBusy, setRematchBusy] = useState(false);
  const [reviewOpen, setReviewOpen] = useState(false);
  const [shareOpen, setShareOpen] = useState(false);

  const matchView = useMemo(
    () =>
      buildAuthoritativeMatchView({
        state: matchState,
        settleResult,
        meId,
        fallbackName: myDisplayName || "You",
        fallbackOppName: opponentName || "Opponent",
      }),
    [matchState, settleResult, meId, myDisplayName, opponentName]
  );

  const rawServerCourse = matchState?.course ?? settleResult?.course ?? matchView?.course ?? null;
  const rawServerSubject = matchState?.courseSubject ?? settleResult?.courseSubject ?? matchView?.courseSubject ?? null;
  const rawQuestionCount = toNum(matchState?.questionCount ?? settleResult?.questionCount);
  const pickerCourseLabel = resolveServerCourseLabel(rawServerCourse, rawServerSubject);
  const validServerCourse = pickerCourseLabel && COURSES.includes(pickerCourseLabel) ? pickerCourseLabel : null;

  const courseView = useMemo(() => {
    if (!pickerCourseLabel) return null;
    const out = { label: pickerCourseLabel };
    if (rawServerSubject) out.poolSubject = String(rawServerSubject);
    if (rawQuestionCount !== undefined && rawQuestionCount > 0) out.poolSize = rawQuestionCount;
    return out;
  }, [pickerCourseLabel, rawServerSubject, rawQuestionCount]);

  const hasV121Pool = Boolean(
    pickerCourseLabel &&
      (rawServerSubject ||
        (Array.isArray(matchState?.coursesPlayed) && matchState.coursesPlayed.length > 0) ||
        (Array.isArray(settleResult?.coursesPlayed) && settleResult.coursesPlayed.length > 0) ||
        (Array.isArray(matchState?.courseBreakdown) && matchState.courseBreakdown.length > 0) ||
        (Array.isArray(settleResult?.courseBreakdown) && settleResult.courseBreakdown.length > 0))
  );

  const reviewSource = useMemo(() => {
    if (Array.isArray(matchView?.review) && matchView.review.length > 0) return matchView.review;
    return Array.isArray(review) ? review : [];
  }, [matchView?.review, review]);

  const { view, handlers } = useMemo(() => {
    if (settleState === "confirming") {
      return {
        view: { status: "loading" },
        handlers: {},
      };
    }

    // A "confirmed" run with no authoritative view means the server has not
    // actually reached a terminal state yet (e.g. an expired match that has not
    // been swept). Show the retryable unconfirmed screen rather than an endless
    // loading spinner.
    if (settleState === "unconfirmed" || !matchView) {
      return {
        view: {
          status: "unconfirmed",
          me: {
            name: myDisplayName || "You",
            answered: toNum(myCard?.answers),
            correct: toNum(myCard?.correct),
            wrong: toNum(myCard?.wrong),
          },
          course: courseView,
          pool: false,
        },
        handlers: {
          onRetryConfirm: typeof onRetryConfirm === "function" ? onRetryConfirm : undefined,
          onBack: typeof onBack === "function" ? onBack : undefined,
        },
      };
    }

    const { outcome, iLeft, isPractice } = resolveOutcomeAndLeft(matchView, matchState, settleResult, meId);

    // No resolvable outcome (old-function data can lack the signals
    // resolveOutcomeAndLeft needs): show the retryable unconfirmed
    // screen, never a final body without a verdict or a missing Retry.
    if (!outcome) {
      return {
        view: {
          status: "unconfirmed",
          me: {
            name: myDisplayName || "You",
            answered: toNum(myCard?.answers),
            correct: toNum(myCard?.correct),
            wrong: toNum(myCard?.wrong),
          },
          course: courseView,
          pool: false,
        },
        handlers: {
          onRetryConfirm: typeof onRetryConfirm === "function" ? onRetryConfirm : undefined,
          onBack: typeof onBack === "function" ? onBack : undefined,
        },
      };
    }

    const scDelta = toNum(settleResult?.myDelta) ?? toNum(matchView.settlement?.netChange);
    const refunded = Boolean(
      matchState?.refunded ||
        settleResult?.refunded ||
        (Array.isArray(matchView.settlement?.ledgerEntries) &&
          matchView.settlement.ledgerEntries.some(
            (e) => e?.transactionType === "refund" || String(e?.reason || "").includes("refund")
          ))
    );
    const settlement =
      scDelta !== undefined || refunded
        ? {
            ...(scDelta !== undefined ? { scDelta } : {}),
            ...(refunded ? { refunded: true } : {}),
          }
        : null;

    const slipped =
      Array.isArray(matchView.courseBreakdown) && matchView.courseBreakdown.length > 0
        ? matchView.courseBreakdown
            .filter((row) => row && row.course && Number(row.answered ?? row.totalQuestions) > 0)
            .map((row) => ({
              topic: String(row.course),
              correct: Number(row.correct) || 0,
              total: Number(row.answered ?? row.totalQuestions) || 0,
            }))
        : undefined;

    const missedItems = reviewSource.filter((r) => r && r.isCorrect === false);
    const firstDetailedMissed = missedItems.find((r) => r.question && r.correctAnswer) || null;
    const missed = firstDetailedMissed
      ? {
          index: 1,
          total: missedItems.length,
          question: firstDetailedMissed.question,
          picked: firstDetailedMissed.selected || undefined,
          correct: firstDetailedMissed.correctAnswer,
          explanation: firstDetailedMissed.explanation || undefined,
        }
      : undefined;

    const rematchIsInvite = Boolean(!isPractice && matchView.opponentUserId && !matchView.oppIsBot);
    const noteParts = [];
    if (pickerCourseLabel) noteParts.push(pickerCourseLabel);
    if (Number.isFinite(Number(matchView.stake)) && matchView.stake > 0) noteParts.push("same stake");
    if (rematchIsInvite) noteParts.push("they get a challenge to accept");

    const v = {
      status: "final",
      outcome,
      iLeft,
      me: {
        name: matchView.myDisplayName,
        score: toNum(matchView.you?.points),
        answered: toNum(matchView.you?.answers),
        correct: toNum(matchView.you?.correct),
        wrong: toNum(matchView.you?.wrong),
      },
      opp: {
        name: matchView.oppDisplayName,
        score: toNum(matchView.opp?.points),
        answered: toNum(matchView.opp?.answers),
        correct: toNum(matchView.opp?.correct),
        wrong: toNum(matchView.opp?.wrong),
      },
      course: courseView,
      pool: hasV121Pool,
      botName: isPractice ? matchView.oppDisplayName || opponentName || undefined : undefined,
      settlement,
      rewards: matchView.rewards || undefined,
      rank: matchView.rank || undefined,
      streak: matchView.streak || undefined,
      stats: matchView.stats || undefined,
      h2h: matchView.h2h || undefined,
      slipped,
      missed,
      missedCount: missedItems.length,
      rematchNote: noteParts.length ? noteParts.join(DOT) : undefined,
      rematchDisabled: rematchBusy,
    };

    const invalidCourseMsg = errorCopy.INVALID_COURSE || "Pick a course and try again, or refresh the page.";
    const hasShareScore =
      toNum(matchView.you?.points) !== undefined &&
      toNum(matchView.opp?.points) !== undefined;
    const canShare =
      typeof navigator !== "undefined" &&
      typeof navigator.share === "function" &&
      hasShareScore;
    const shareLine = hasShareScore
      ? `${matchView.myDisplayName} ${matchView.you.points} - ${matchView.opp.points} ${matchView.oppDisplayName} on polynurse.com.ng`
      : "";

    const h = {
      onRematch:
        !isPractice && validServerCourse && typeof onRematch === "function"
          ? async () => {
              if (!validServerCourse) {
                setActionError(invalidCourseMsg);
                return;
              }
              setActionError(null);
              setRematchBusy(true);
              try {
                const res = await onRematch({
                  opponentUserId: matchView.opponentUserId,
                  oppLabel: matchView.oppDisplayName,
                  course: validServerCourse,
                  stake: matchView.stake,
                });
                if (res && res.ok === false) {
                  setActionError((errorCopy[res.error] || errorCopy.NETWORK_OR_RPC || "Something went wrong. Try again.") + " (" + (res.error || "UNKNOWN") + ")");
                }
              } finally {
                setRematchBusy(false);
              }
            }
          : undefined,
      onNewOpponent:
        validServerCourse && typeof onNewOpponent === "function"
          ? () => {
              if (!validServerCourse) {
                setActionError(invalidCourseMsg);
                return;
              }
              setActionError(null);
              onNewOpponent(validServerCourse);
            }
          : undefined,
      onChangeCourse: typeof onChangeCourse === "function" ? onChangeCourse : undefined,
      onBack: typeof onBack === "function" ? onBack : undefined,
      onReview: reviewSource.length > 0 ? () => setReviewOpen(true) : undefined,
      onShare: canShare
        ? async () => {
            try {
              await navigator.share({ title: "1v1 Arena Result", text: shareLine });
            } catch {
              /* user cancelled share */
            }
          }
        : undefined,
      onShareWhatsApp: hasShareScore
        ? () => {
            const url = "https://wa.me/?text=" + encodeURIComponent(shareLine);
            window.open(url, "_blank", "noopener,noreferrer");
          }
        : undefined,
      // Image share needs only MY confirmed score (practice/forfeit may not
      // carry an opponent score). Opens ResultShareModal, rendered below
      // from matchView — never invented numbers.
      onShareImage:
        toNum(matchView.you?.points) !== undefined
          ? () => setShareOpen(true)
          : undefined,
      onPractiseAgain:
        isPractice && validServerCourse && typeof onPractiseAgain === "function"
          ? () => {
              if (!validServerCourse) {
                setActionError(invalidCourseMsg);
                return;
              }
              setActionError(null);
              onPractiseAgain({
                botKey: matchView.opponentBot,
                botName: matchView.oppDisplayName || opponentName,
                course: validServerCourse,
              });
            }
          : undefined,
      onPlayRanked:
        isPractice && validServerCourse && typeof onPlayRanked === "function"
          ? () => {
              if (!validServerCourse) {
                setActionError(invalidCourseMsg);
                return;
              }
              setActionError(null);
              onPlayRanked(validServerCourse);
            }
          : undefined,
    };

    return { view: v, handlers: h };
  }, [
    settleState,
    matchView,
    matchState,
    settleResult,
    meId,
    myDisplayName,
    opponentName,
    myCard,
    courseView,
    hasV121Pool,
    pickerCourseLabel,
    validServerCourse,
    reviewSource,
    rematchBusy,
    errorCopy,
    onRematch,
    onNewOpponent,
    onChangeCourse,
    onBack,
    onRetryConfirm,
    onPractiseAgain,
    onPlayRanked,
  ]);

  // ---- Share-image card data (derived from the server match view only) ----
  const shareOutcome = resolveOutcomeAndLeft(matchView, matchState, settleResult, meId);
  const shareMeScore = toNum(matchView?.you?.points);
  const shareOppScore = toNum(matchView?.opp?.points);
  const shareTitleByOutcome = {
    win: "VICTORY",
    loss: shareOutcome.iLeft ? "YOU LEFT" : "SO CLOSE",
    draw: "DEAD HEAT",
    forfeit: "YOU WIN",
    practice: "PRACTICE DONE",
  };
  const shareDiff =
    shareMeScore !== undefined && shareOppScore !== undefined
      ? Math.abs(shareMeScore - shareOppScore)
      : undefined;
  const shareSubtitle =
    shareOutcome.outcome === "win"
      ? `You beat ${matchView?.oppDisplayName || "your opponent"}${shareDiff ? ` by ${shareDiff} points` : ""}`
      : shareOutcome.outcome === "loss"
        ? shareOutcome.iLeft
          ? `${matchView?.oppDisplayName || "Your opponent"} wins by forfeit`
          : `${matchView?.oppDisplayName || "Your opponent"} took it${shareDiff ? ` by ${shareDiff} points` : ""}`
        : shareOutcome.outcome === "draw"
          ? `Level with ${matchView?.oppDisplayName || "your opponent"}${pickerCourseLabel ? ` · ${pickerCourseLabel}` : ""}`
          : shareOutcome.outcome === "forfeit"
            ? `${matchView?.oppDisplayName || "Your opponent"} left the match`
            : `vs ${matchView?.oppDisplayName || "the tutor"}${pickerCourseLabel ? ` · ${pickerCourseLabel}` : ""}`;
  const shareStats = [];
  if (toNum(matchView?.you?.correct) !== undefined && toNum(matchView?.you?.answered) !== undefined) {
    shareStats.push({ label: "Correct", value: `${matchView.you.correct}/${matchView.you.answered}` });
  }
  const shareScDelta = toNum(settleResult?.myDelta) ?? toNum(matchView?.settlement?.netChange);
  if (shareScDelta !== undefined) {
    shareStats.push({
      label: shareOutcome.outcome === "win" || shareOutcome.outcome === "forfeit" ? "SC won" : "SC change",
      value: shareScDelta > 0 ? `+${shareScDelta}` : `${shareScDelta}`,
    });
  }
  if (pickerCourseLabel) shareStats.push({ label: "Course", value: pickerCourseLabel });
  const shareCard =
    shareOutcome.outcome && shareMeScore !== undefined
      ? {
          badge: "1v1 Arena Result",
          title: shareTitleByOutcome[shareOutcome.outcome] || "1v1 RESULT",
          subtitle: shareSubtitle,
          players: [
            {
              name: matchView?.myDisplayName || "You",
              score: shareMeScore,
              highlight: shareOutcome.outcome === "win" || shareOutcome.outcome === "forfeit",
            },
            {
              name: matchView?.oppDisplayName || "Opponent",
              score: shareOppScore,
              highlight: shareOutcome.outcome === "loss",
            },
          ],
          stats: shareStats,
        }
      : null;
  const shareTextLine =
    shareMeScore !== undefined
      ? `1v1 Arena — ${shareCard?.title || "Result"}: ${matchView?.myDisplayName || "You"} ${shareMeScore} · ${shareOppScore ?? "—"} ${matchView?.oppDisplayName || "Opponent"}${pickerCourseLabel ? ` (${pickerCourseLabel})` : ""} on PolyNurse polynurse.com.ng`
      : "";

  return (
    <div>
      {actionError ? (
        <div
          role="alert"
          style={{
            maxWidth: 480,
            margin: "0 auto 10px",
            padding: "10px 14px",
            borderRadius: 12,
            border: "1px solid #ffd166",
            background: "#16244a",
            color: "#ffd166",
            fontSize: 13,
            fontWeight: 600,
          }}
        >
          {actionError}
        </div>
      ) : null}

      <ArenaResultScreen view={view} handlers={handlers} />

      {shareCard ? (
        <ResultShareModal
          isOpen={shareOpen}
          onClose={() => setShareOpen(false)}
          card={shareCard}
          shareText={shareTextLine}
          fileName="polynurse-1v1-result.png"
        />
      ) : null}

      {reviewOpen && reviewSource.length > 0 ? (
        <div
          role="dialog"
          aria-modal="true"
          aria-label="Question review"
          style={{
            position: "fixed",
            inset: 0,
            zIndex: 60,
            background: "rgba(7, 16, 31, 0.92)",
            padding: "16px",
            overflowY: "auto",
          }}
        >
          <div style={{ maxWidth: 480, margin: "0 auto", display: "flex", flexDirection: "column", gap: 12 }}>
            <div style={{ display: "flex", alignItems: "center", justifyContent: "space-between" }}>
              <span style={{ fontSize: 13, fontWeight: 700, letterSpacing: ".08em", color: "#a3b4d8" }}>
                QUESTION REVIEW
              </span>
              <button
                type="button"
                onClick={() => setReviewOpen(false)}
                style={{
                  minHeight: 44,
                  padding: "0 14px",
                  borderRadius: 12,
                  border: "1px solid #3a5290",
                  background: "#16244a",
                  color: "#eef3ff",
                  fontSize: 13,
                  fontWeight: 600,
                  cursor: "pointer",
                }}
              >
                Close
              </button>
            </div>
            {reviewSource.map((rv, idx) => (
              <div
                key={rv.index ?? idx}
                style={{
                  background: "#111c3a",
                  border: "1px solid #24376b",
                  borderRadius: 14,
                  padding: 14,
                  display: "flex",
                  flexDirection: "column",
                  gap: 6,
                }}
              >
                <span style={{ fontSize: 14, fontWeight: 600, color: "#eef3ff" }}>
                  {`Q${(Number.isFinite(Number(rv.index)) ? Number(rv.index) : idx) + 1}. ${rv.question || ""}`}
                </span>
                <span
                  style={{
                    fontSize: 12,
                    fontWeight: 700,
                    color: rv.skipped ? "#a3b4d8" : rv.isCorrect ? "#3ee6a8" : "#b9a7ff",
                  }}
                >
                  {rv.skipped ? "Skipped" : rv.isCorrect ? `Correct (${rv.points ?? 0} pts)` : "Incorrect"}
                </span>
                {rv.selected && !rv.isCorrect ? (
                  <span style={{ fontSize: 13, color: "#a3b4d8" }}>{`Your answer: ${rv.selected}`}</span>
                ) : null}
                {rv.correctAnswer && !rv.isCorrect ? (
                  <span style={{ fontSize: 13, color: "#5cd6ff" }}>{`Correct answer: ${rv.correctAnswer}`}</span>
                ) : null}
                {rv.explanation ? (
                  <span style={{ fontSize: 12, color: "#a3b4d8", lineHeight: 1.45 }}>{rv.explanation}</span>
                ) : null}
              </div>
            ))}
          </div>
        </div>
      ) : null}
    </div>
  );
}
