import * as React from "react";
import ArenaResultScreen from "./ArenaResultScreen.jsx";
import ResultShareModal from "../ResultShareModal.jsx";
import { RESULT_FIXTURES, DEV_PREVIEW_KEYS } from "./arenaResultFixtures.js";

const TITLE_BY_OUTCOME = {
  win: "VICTORY",
  loss: "SO CLOSE",
  draw: "DEAD HEAT",
  forfeit: "YOU WIN",
  practice: "PRACTICE DONE",
};

function fixtureShareCard(view) {
  const me = view.me || {};
  const opp = view.opp || {};
  if (typeof me.score !== "number") return null;
  const stats = [];
  if (typeof me.correct === "number" && typeof me.answered === "number") {
    stats.push({ label: "Correct", value: me.correct + "/" + me.answered });
  }
  const sc = view.settlement && view.settlement.scDelta;
  if (typeof sc === "number") {
    stats.push({ label: "SC change", value: sc > 0 ? "+" + sc : String(sc) });
  }
  if (view.course && view.course.label) stats.push({ label: "Course", value: view.course.label });
  return {
    badge: "1v1 Arena Result",
    title: TITLE_BY_OUTCOME[view.outcome] || "1V1 RESULT",
    subtitle: view.course && view.course.label ? view.course.label + " · 1v1 Arena" : "1v1 Arena",
    players: [
      { name: me.name || "You", score: me.score, highlight: view.outcome === "win" || view.outcome === "forfeit" },
      { name: opp.name || "Opponent", score: typeof opp.score === "number" ? opp.score : undefined, highlight: view.outcome === "loss" },
    ],
    stats,
  };
}

export default function DevResultPreview({ variant }) {
  const view = RESULT_FIXTURES[variant] || RESULT_FIXTURES.win;
  const [shareOpen, setShareOpen] = React.useState(false);
  const noop = () => {};
  const card = fixtureShareCard(view);
  const handlers = {
    onRematch: noop,
    onNewOpponent: noop,
    onChangeCourse: noop,
    onBack: noop,
    onReview: noop,
    onShare: noop,
    onShareWhatsApp: noop,
    // Real handler (not noop) so the share-image flow can be tested end to
    // end at /rumble?devResult=<variant> without a live match.
    onShareImage: card ? () => setShareOpen(true) : undefined,
    onRetryConfirm: noop,
    onPractiseAgain: noop,
    onPlayRanked: noop,
  };
  return (
    <div>
      <nav style={{ display: "flex", gap: 8, flexWrap: "wrap", padding: 8, background: "#000" }}>
        {DEV_PREVIEW_KEYS.map((k) => (
          <a key={k} href={"?devResult=" + k} style={{ color: k === variant ? "#3ee6a8" : "#a3b4d8", fontSize: 12 }}>{k}</a>
        ))}
      </nav>
      <ArenaResultScreen view={view} handlers={handlers} />
      {card ? (
        <ResultShareModal
          isOpen={shareOpen}
          onClose={() => setShareOpen(false)}
          card={card}
          shareText={
            "1v1 Arena — " + (card.title || "Result") + ": " + (view.me?.name || "You") + " " + view.me?.score +
            " · " + (typeof view.opp?.score === "number" ? view.opp.score : "—") + " " + (view.opp?.name || "Opponent") +
            " on PolyNurse polynurse.com.ng"
          }
          fileName="polynurse-1v1-result.png"
        />
      ) : null}
    </div>
  );
}
