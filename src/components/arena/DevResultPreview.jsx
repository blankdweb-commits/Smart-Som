import * as React from "react";
import ArenaResultScreen from "./ArenaResultScreen.jsx";
import { RESULT_FIXTURES, DEV_PREVIEW_KEYS } from "./arenaResultFixtures.js";
export default function DevResultPreview({ variant }) {
  const view = RESULT_FIXTURES[variant] || RESULT_FIXTURES.win;
  const noop = () => {};
  const handlers = { onRematch: noop, onNewOpponent: noop, onChangeCourse: noop, onBack: noop, onReview: noop, onShare: noop, onShareWhatsApp: noop, onRetryConfirm: noop, onPractiseAgain: noop, onPlayRanked: noop };
  return (
    <div>
      <nav style={{ display: "flex", gap: 8, flexWrap: "wrap", padding: 8, background: "#000" }}>
        {DEV_PREVIEW_KEYS.map((k) => (
          <a key={k} href={"?devResult=" + k} style={{ color: k === variant ? "#3ee6a8" : "#a3b4d8", fontSize: 12 }}>{k}</a>
        ))}
      </nav>
      <ArenaResultScreen view={view} handlers={handlers} />
    </div>
  );
}
