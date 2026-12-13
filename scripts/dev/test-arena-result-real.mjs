// Real-shaped (OLD live function) data test for ArenaResultHost + screen.
// Run from the repo root:  node scripts/dev/test-arena-result-real.mjs
/* global process, console */
// No network, no DB: shapes are built from the pre-v120 client code paths
// (resultForMe breakdown/youWon/myDelta, arena_state myScore/opponentScore/
// review, arena_settle ok/status) - i.e. what LIVE returns today, with the
// v120/v121 fields (course, courseSubject, questionCount, coursesPlayed,
// courseBreakdown, settlement ledger) ABSENT.

import path from "node:path";
import { createRequire } from "node:module";

const root = process.cwd();
const require = createRequire(path.join(root, "package.json"));
const React = require("react");
const { renderToStaticMarkup } = require("react-dom/server");

const ME = "11111111-1111-4111-8111-111111111111";
const OPP = "22222222-2222-4222-8222-222222222222";
const MID = "33333333-3333-4333-8333-333333333333";

const results = [];
const check = (name, ok, detail) => results.push({ name, ok: !!ok, detail: ok ? "" : detail || "" });
const finite = (v) => typeof v === "number" && Number.isFinite(v);

let closeLoader = async () => {};
async function load() {
  const { createServer } = await import("vite");
  const server = await createServer({
    root,
    appType: "custom",
    logLevel: "error",
    server: { middlewareMode: true },
  });
  closeLoader = () => server.close();
  const host = await server.ssrLoadModule("/src/components/arena/ArenaResultHost.jsx");
  const metrics = await server.ssrLoadModule("/src/utils/arenaResultMetrics.js");
  return { Host: host.default, buildAuthoritativeMatchView: metrics.buildAuthoritativeMatchView };
}

const HANDLERS = {
  onRematch() {},
  onNewOpponent() {},
  onChangeCourse() {},
  onBack() {},
  onRetryConfirm() {},
  onPractiseAgain() {},
  onPlayRanked() {},
};
const ERROR_COPY = {
  INVALID_COURSE: "Pick a course and try again, or refresh the page.",
  NETWORK_OR_RPC: "Something went wrong. Try again.",
};

function row(playerId, name, extra = {}) {
  return { playerId, name, answers: 0, correct: 0, incorrect: 0, skipped: 0, points: 0, ...extra };
}

// Old arena_state shape (no course fields), old arena_settle shape.
function oldState(over = {}) {
  return {
    ok: true,
    status: "completed",
    matchId: MID,
    stake: 2,
    practice: false,
    startsAt: "2026-12-01T10:00:00.000Z",
    endsAt: "2026-12-01T10:01:30.000Z",
    myScore: { answers: 12, correct: 9, incorrect: 2, skipped: 1, points: 11 },
    opponentScore: { answers: 12, correct: 7, incorrect: 4, skipped: 1, points: 8 },
    opponentName: "Scholar B",
    opponentIsBot: false,
    myAnswers: [],
    review: [],
    ...over,
  };
}
function oldSettle(over = {}) {
  return { ok: true, status: "completed", matchId: MID, stake: 2, ...over };
}
const REVIEW = [
  { index: 0, question: "First aid for choking?", skipped: false, isCorrect: true, points: 1, selected: "Abdominal thrusts", correctAnswer: "Abdominal thrusts", explanation: "Correct." },
  { index: 1, question: "Normal adult respiratory rate?", skipped: false, isCorrect: false, points: 0, selected: "24/min", correctAnswer: "12-20/min", explanation: "Adults breathe 12 to 20 times a minute at rest." },
];

function renderHost(Host, props) {
  return renderToStaticMarkup(
    React.createElement(Host, {
      settleState: "confirmed",
      matchState: oldState(),
      settleResult: oldSettle(),
      meId: ME,
      myDisplayName: "Scholar A",
      opponentName: "Scholar B",
      myCard: { answers: 12, correct: 9, wrong: 2, skipped: 1, points: 11 },
      review: REVIEW,
      errorCopy: ERROR_COPY,
      ...HANDLERS,
      ...props,
    })
  );
}

function assertClean(label, html) {
  check(label + ": renders non-trivial markup", html.length > 200, "len=" + html.length);
  check(label + ": no undefined text", !html.includes("undefined"), "found undefined");
  check(label + ": no NaN text", !html.includes("NaN"), "found NaN");
}

// Which player's name sits closest BEFORE the WINNER badge? The badge lives
// inside a player card, after that card's name, so this identifies the card
// the badge is attached to (the hero sentence may mention a name earlier).
function winnerBadgeOwner(html, names) {
  const badgeAt = html.indexOf("WINNER");
  if (badgeAt < 0) return null;
  let best = null;
  for (const n of names) {
    const at = html.lastIndexOf(n, badgeAt);
    if (at >= 0 && (best === null || at > best.at)) best = { name: n, at };
  }
  return best ? best.name : null;
}

try {
  const { Host, buildAuthoritativeMatchView } = await load();

  // --- metrics mapping on old shapes (win) ---
  const winState = oldState();
  const winSettle = oldSettle({
    youWon: true,
    draw: false,
    winnerId: ME,
    myDelta: 2,
    breakdown: [
      row(ME, "Scholar A", { answers: 12, correct: 9, incorrect: 2, skipped: 1, points: 11, result: "win" }),
      row(OPP, "Scholar B", { answers: 12, correct: 7, incorrect: 4, skipped: 1, points: 8, result: "loss" }),
    ],
  });
  const view = buildAuthoritativeMatchView({ state: winState, settleResult: winSettle, meId: ME, fallbackName: "Scholar A", fallbackOppName: "Scholar B" });
  check("metrics win: view built", !!view, "null view");
  if (view) {
    check("metrics win: status completed", view.status === "completed", view.status);
    check("metrics win: course absent -> null", view.course === null && view.courseSubject === null, JSON.stringify([view.course, view.courseSubject]));
    check("metrics win: coursesPlayed empty", Array.isArray(view.coursesPlayed) && view.coursesPlayed.length === 0, JSON.stringify(view.coursesPlayed));
    check("metrics win: courseBreakdown empty", Array.isArray(view.courseBreakdown) && view.courseBreakdown.length === 0, "");
    for (const side of ["you", "opp"]) {
      for (const f of ["answers", "correct", "wrong", "skipped", "points"]) {
        check("metrics win: " + side + "." + f + " finite", finite(view[side][f]), String(view[side][f]));
      }
      check("metrics win: " + side + " name is string", typeof (side === "you" ? view.myDisplayName : view.oppDisplayName) === "string", "");
    }
    check("metrics win: stake finite", finite(view.stake) && view.stake === 2, String(view.stake));
    check("metrics win: scoreDiff finite", finite(view.scoreDiff), String(view.scoreDiff));
    check("metrics win: settlement netChange from myDelta", view.settlement && view.settlement.netChange === 2, JSON.stringify(view.settlement));
    check("metrics win: questionCount defaults 40 finite", finite(view.questionCount), String(view.questionCount));
  }

  // --- Host renders: win ---
  const winHtml = renderHost(Host, { settleResult: winSettle });
  assertClean("win", winHtml);
  check("win: VICTORY shown", winHtml.includes("VICTORY"), "");
  check("win: both names shown", winHtml.includes("Scholar A") && winHtml.includes("Scholar B"), "");
  check("win: scores shown", winHtml.includes(">11<") && winHtml.includes(">8<"), "");
  check("win: SC won +2 tile", winHtml.includes("SC WON") && (winHtml.includes("+2") || winHtml.includes("+2")), "");
  check("win: course-gated rematch hidden (no server course)", !winHtml.includes("Rematch Scholar B") && !winHtml.includes("New opponent"), "dead-end button visible");
  check("win: Change course + Back visible", winHtml.includes("Change course") && winHtml.includes("Back to Arena"), "");

  // --- Host renders: loss ---
  const lossSettle = oldSettle({
    youWon: false,
    draw: false,
    winnerId: OPP,
    myDelta: -2,
    breakdown: [
      row(ME, "Scholar A", { answers: 12, correct: 5, incorrect: 6, skipped: 1, points: 6, result: "loss" }),
      row(OPP, "Scholar B", { answers: 12, correct: 9, incorrect: 2, skipped: 1, points: 11, result: "win" }),
    ],
  });
  const lossHtml = renderHost(Host, { settleResult: lossSettle, matchState: oldState({ myScore: { answers: 12, correct: 5, incorrect: 6, skipped: 1, points: 6 }, opponentScore: { answers: 12, correct: 9, incorrect: 2, skipped: 1, points: 11 } }) });
  assertClean("loss", lossHtml);
  check("loss: SO CLOSE shown", lossHtml.includes("SO CLOSE"), lossHtml.slice(0, 400));
  check("loss: missed panel from review", lossHtml.includes("MISSED QUESTION"), "");
  check("loss: Back visible", lossHtml.includes("Back to Arena"), "");

  // --- Names follow the ROLE, not the breakdown row ---
  // The live _arena_resolve stores the OTHER player's name on each breakdown
  // row (v_name exists for the duels history row), so row names are swapped.
  // The result page must still attribute the win to the winner and the loss
  // to the loser.
  const swappedState = oldState({ myDisplayName: "Scholar A", opponentName: "Scholar B" });

  const swappedWinSettle = oldSettle({
    youWon: true,
    draw: false,
    winnerId: ME,
    myDelta: 2,
    breakdown: [
      row(ME, "Scholar B", { answers: 12, correct: 9, incorrect: 2, skipped: 1, points: 11, result: "win" }),
      row(OPP, "Scholar A", { answers: 12, correct: 7, incorrect: 4, skipped: 1, points: 8, result: "loss" }),
    ],
  });
  const swappedWinHtml = renderHost(Host, { matchState: swappedState, settleResult: swappedWinSettle });
  assertClean("swapped-win", swappedWinHtml);
  check("swapped-win: sentence names the opponent", swappedWinHtml.includes("You beat <b>Scholar B</b>"), swappedWinHtml.slice(0, 400));
  check("swapped-win: WINNER badge sits on my card", winnerBadgeOwner(swappedWinHtml, ["Scholar A", "Scholar B"]) === "Scholar A", String(winnerBadgeOwner(swappedWinHtml, ["Scholar A", "Scholar B"])));

  const swappedLossSettle = oldSettle({
    youWon: false,
    draw: false,
    winnerId: OPP,
    myDelta: -2,
    breakdown: [
      row(ME, "Scholar B", { answers: 12, correct: 5, incorrect: 6, skipped: 1, points: 6, result: "loss" }),
      row(OPP, "Scholar A", { answers: 12, correct: 9, incorrect: 2, skipped: 1, points: 11, result: "win" }),
    ],
  });
  const swappedLossHtml = renderHost(Host, {
    matchState: swappedState,
    settleResult: swappedLossSettle,
    myCard: { answers: 12, correct: 5, wrong: 6, skipped: 1, points: 6 },
  });
  assertClean("swapped-loss", swappedLossHtml);
  check("swapped-loss: sentence names who beat me", swappedLossHtml.includes("<b>Scholar B</b> took it by"), swappedLossHtml.slice(0, 400));
  check("swapped-loss: WINNER badge sits on the opponent card", winnerBadgeOwner(swappedLossHtml, ["Scholar A", "Scholar B"]) === "Scholar B", String(winnerBadgeOwner(swappedLossHtml, ["Scholar A", "Scholar B"])));

  const swappedAbandonState = oldState({ status: "abandoned", reason: "forfeit", myDisplayName: "Scholar A", opponentName: "Scholar B" });
  const swappedAbandonSettle = oldSettle({
    status: "abandoned",
    reason: "forfeit",
    youWon: true,
    draw: false,
    winnerId: ME,
    myDelta: 0,
    breakdown: [
      row(ME, "Scholar B", { answers: 3, correct: 2, incorrect: 1, points: 2, result: "win" }),
      row(OPP, "Scholar A", { answers: 2, correct: 1, incorrect: 1, points: 1, result: "loss" }),
    ],
  });
  const swappedAbandonHtml = renderHost(Host, { matchState: swappedAbandonState, settleResult: swappedAbandonSettle });
  assertClean("swapped-forfeit", swappedAbandonHtml);
  check("swapped-forfeit: the opponent is named as the leaver", swappedAbandonHtml.includes("<b>Scholar B</b> left the match"), swappedAbandonHtml.slice(0, 600));

  // --- Host renders: draw ---
  const drawSettle = oldSettle({
    youWon: false,
    draw: true,
    winnerId: null,
    myDelta: 0,
    breakdown: [
      row(ME, "Scholar A", { answers: 10, correct: 8, incorrect: 2, points: 9, result: "draw" }),
      row(OPP, "Scholar B", { answers: 10, correct: 8, incorrect: 2, points: 9, result: "draw" }),
    ],
  });
  const drawHtml = renderHost(Host, { settleResult: drawSettle });
  assertClean("draw", drawHtml);
  check("draw: DEAD HEAT shown", drawHtml.includes("DEAD HEAT"), "");

  // --- Host renders: practice vs bot (old) ---
  const pracState = oldState({ practice: true, stake: 0, opponentIsBot: true, opponentBot: "house", opponentName: "The House" });
  const pracSettle = oldSettle({
    stake: 0,
    practice: true,
    youWon: true,
    draw: false,
    winnerId: ME,
    myDelta: 0,
    breakdown: [
      row(ME, "Scholar A", { answers: 10, correct: 8, incorrect: 2, points: 9, result: "win" }),
      row(null, "The House", { isBot: true, answers: 10, correct: 5, incorrect: 4, skipped: 1, points: 6, result: "loss" }),
    ],
  });
  const pracHtml = renderHost(Host, { matchState: pracState, settleResult: pracSettle });
  assertClean("practice", pracHtml);
  check("practice: PRACTICE DONE shown", pracHtml.includes("PRACTICE DONE"), pracHtml.slice(0, 400));
  check("practice: Back visible", pracHtml.includes("Back to Arena"), "");

  // --- Host renders: abandoned, opponent left ---
  const abState = oldState({ status: "abandoned", reason: "forfeit" });
  const abSettle = oldSettle({
    status: "abandoned",
    reason: "forfeit",
    youWon: true,
    draw: false,
    winnerId: ME,
    myDelta: 0,
    breakdown: [
      row(ME, "Scholar A", { answers: 3, correct: 2, incorrect: 1, points: 2, result: "win" }),
      row(OPP, "Scholar B", { answers: 2, correct: 1, incorrect: 1, points: 1, result: "loss" }),
    ],
  });
  const abHtml = renderHost(Host, { matchState: abState, settleResult: abSettle });
  assertClean("opp-left", abHtml);
  check("opp-left: forfeit win shown", abHtml.includes("YOU WIN") && abHtml.includes("left the match"), abHtml.slice(0, 400));

  // --- Host renders: abandoned, I left ---
  const meLeftSettle = oldSettle({
    status: "abandoned",
    reason: "forfeit",
    youWon: false,
    draw: false,
    winnerId: OPP,
    breakdown: [
      row(ME, "Scholar A", { answers: 3, correct: 2, incorrect: 1, points: 2, result: "loss" }),
      row(OPP, "Scholar B", { answers: 2, correct: 1, incorrect: 1, points: 1, result: "win" }),
    ],
  });
  const meLeftHtml = renderHost(Host, { matchState: abState, settleResult: meLeftSettle });
  assertClean("i-left", meLeftHtml);
  check("i-left: YOU LEFT loss shown", meLeftHtml.includes("YOU LEFT"), meLeftHtml.slice(0, 400));

  // --- confirming -> loading (visible) ---
  const loadingHtml = renderHost(Host, { settleState: "confirming", matchState: null, settleResult: null });
  assertClean("loading", loadingHtml);
  check("loading: Confirming your score shown", loadingHtml.includes("Confirming your score"), "");

  // --- unconfirmed -> retry + back ---
  const uncHtml = renderHost(Host, { settleState: "unconfirmed", matchState: null, settleResult: null });
  assertClean("unconfirmed", uncHtml);
  check("unconfirmed: UNCONFIRMED shown", uncHtml.includes("UNCONFIRMED"), "");
  check("unconfirmed: Retry confirm button", uncHtml.includes("Retry confirm"), "");
  check("unconfirmed: Back button", uncHtml.includes("Back to Arena"), "");

  // --- confirmed but NO outcome signals -> unconfirmed with retry (D4 fix) ---
  const noOutcomeHtml = renderHost(Host, {
    settleResult: oldSettle({ breakdown: [] }),
  });
  assertClean("no-outcome", noOutcomeHtml);
  check("no-outcome: falls back to UNCONFIRMED", noOutcomeHtml.includes("UNCONFIRMED"), noOutcomeHtml.slice(0, 400));
  check("no-outcome: Retry confirm present", noOutcomeHtml.includes("Retry confirm"), "");
  check("no-outcome: Back present", noOutcomeHtml.includes("Back to Arena"), "");
  check("no-outcome: no fake VICTORY headline", !noOutcomeHtml.includes("VICTORY"), "");

  // --- confirmed but matchView null (no ok source) -> unconfirmed ---
  const nullViewHtml = renderHost(Host, { matchState: null, settleResult: null });
  assertClean("null-view", nullViewHtml);
  check("null-view: UNCONFIRMED shown", nullViewHtml.includes("UNCONFIRMED"), "");
  check("null-view: Retry + Back present", nullViewHtml.includes("Retry confirm") && nullViewHtml.includes("Back to Arena"), "");
} catch (e) {
  check("harness completed without throwing", false, String(e && e.stack || e));
} finally {
  await closeLoader();
}

const failed = results.filter((r) => !r.ok);
for (const f of failed) console.error("FAIL: " + f.name + (f.detail ? " - " + f.detail : ""));
console.log(results.length - failed.length + " passed, " + failed.length + " failed, " + results.length + " total");
process.exit(failed.length ? 1 : 0);
