import * as React from "react";

/*
 * ArenaResultScreen - the 1v1 result page.
 * Variants: win, loss, draw, forfeit (opponent left), practice, loading, unconfirmed.
 * Ported from the Polynurse design "1v1 Results Screens" (Main / Loss / Other boards).
 *
 * PRESENTATION ONLY. Every value comes from the view prop. Nothing is invented here:
 * a section whose data is missing is simply not rendered.
 * This file is ASCII-only on purpose. Special characters are built with String.fromCharCode
 * so that no tool can garble them.
 *
 * view = {
 *   status: "loading" | "unconfirmed" | "final",
 *   outcome: "win" | "loss" | "draw" | "forfeit" | "practice",   // needed when status is "final"
 *   iLeft: boolean,                  // loss only: I left the match
 *   me:  { name, score, answered, correct, wrong },
 *   opp: { name, score, answered, correct, wrong },
 *   course: { label, poolSubject, poolSize } | null,   // from the SERVER match row only
 *   pool: boolean,                   // true only when the server confirmed the 1v1 pool
 *   botName: string,                 // practice
 *   settlement: { scDelta, refunded } | null,
 *   rewards: { xp, rankPts } | null,                    // hidden unless the server sends them
 *   rank: { from, to, points, goal } | null,
 *   streak: { current, goal } | null,
 *   stats: { avgSeconds, fastestSeconds, fastestQuestion, bestRun } | null,
 *   h2h: { wins, losses } | null,
 *   slipped: [{ topic, correct, total }] | null,
 *   missed: { index, total, question, picked, correct, explanation } | null,
 *   missedCount: number,
 *   rematchNote: string,
 *   rematchDisabled: boolean,
 * }
 * handlers = { onRematch, onNewOpponent, onChangeCourse, onBack, onReview, onShare,
 *              onShareWhatsApp, onShareImage, onRetryConfirm, onPractiseAgain, onPlayRanked }
 * A button is rendered only when its handler exists.
 */

const U = (code) => String.fromCharCode(code);
const DOT = " " + U(183) + " ";
const MINUS = U(8722);
const ENDASH = U(8211);
const CHECK = U(10003);
const CROSS = U(10007);

const C = {
  page: "#0a1128",
  panel: "#111c3a",
  border: "#24376b",
  raised: "#16244a",
  text: "#eef3ff",
  muted: "#a3b4d8",
  win: "#3ee6a8",
  gold: "#ffd166",
  cyan: "#5cd6ff",
  loss: "#b9a7ff",
  ink: "#07101f",
  line2: "#3a5290",
  pink: "#ff8fb1",
};
const HEAD = "'Space Grotesk', Inter, system-ui, sans-serif";
const BODY = "Inter, system-ui, sans-serif";

const CSS = [
  "@keyframes pnr-fall{0%{transform:translateY(0) rotate(0deg);opacity:1}100%{transform:translateY(560px) rotate(540deg);opacity:0}}",
  "@keyframes pnr-pop{0%{transform:scale(.55);opacity:0}65%{transform:scale(1.1);opacity:1}100%{transform:scale(1);opacity:1}}",
  "@keyframes pnr-grow{from{transform:scaleX(0)}to{transform:scaleX(1)}}",
  "@keyframes pnr-rise{from{transform:translateY(10px);opacity:0}to{transform:translateY(0);opacity:1}}",
  "@keyframes pnr-pulse{0%,100%{opacity:.45}50%{opacity:1}}",
  "@media (prefers-reduced-motion: reduce){.pnr-anim{animation:none!important}}",
  ".pnr-root button{font-family:" + BODY + ";cursor:pointer}",
  ".pnr-root button:disabled{opacity:.5;cursor:default}",
  ".pnr-root button:focus-visible{outline:2px solid " + C.cyan + ";outline-offset:2px}",
].join("\n");

const has = (v) =>
  v !== undefined && v !== null && v !== "" && !(typeof v === "number" && !Number.isFinite(v));
const isNum = (v) => typeof v === "number" && Number.isFinite(v);
const signed = (n) => (n > 0 ? "+" : n < 0 ? MINUS : "") + Math.abs(n);
const plural = (n, one, many) => (n === 1 ? one : many);

const S = {
  root: {
    position: "relative",
    boxSizing: "border-box",
    width: "100%",
    maxWidth: 480,
    margin: "0 auto",
    minHeight: "100%",
    padding: "18px 16px 24px",
    background: C.page,
    color: C.text,
    fontFamily: BODY,
  },
  col: { position: "relative", zIndex: 1, display: "flex", flexDirection: "column", gap: 14 },
  label: { fontSize: 11, fontWeight: 600, letterSpacing: ".1em", color: C.muted },
  panel: {
    boxSizing: "border-box",
    background: C.panel,
    border: "1px solid " + C.border,
    borderRadius: 14,
    padding: "12px 14px",
  },
  hero: {
    display: "flex",
    flexDirection: "column",
    alignItems: "center",
    gap: 8,
    paddingTop: 6,
    textAlign: "center",
  },
  h1: {
    margin: 0,
    fontFamily: HEAD,
    fontSize: 46,
    lineHeight: 1,
    letterSpacing: ".04em",
    fontWeight: 700,
  },
  h2: { margin: 0, fontFamily: HEAD, fontSize: 30, letterSpacing: ".04em" },
  p15: { margin: 0, fontSize: 15, lineHeight: 1.4 },
  p14: { margin: 0, fontSize: 14, lineHeight: 1.4 },
  small: { fontSize: 12, lineHeight: 1.4, color: C.muted },
  card: {
    boxSizing: "border-box",
    background: C.panel,
    borderRadius: 16,
    padding: 16,
    display: "flex",
    flexDirection: "column",
    gap: 8,
    alignItems: "center",
    textAlign: "center",
  },
};

/* ---------- small building blocks ---------- */

function Header({ course, pool }) {
  const label = course && has(course.label) ? String(course.label).toUpperCase() : null;
  const chip = label ? label + (pool ? DOT + "1V1 POOL" : "") : null;
  return (
    <div style={{ display: "flex", alignItems: "center", justifyContent: "space-between", gap: 8 }}>
      <span style={S.label}>{"1V1 ARENA" + DOT + "RESULT"}</span>
      {chip ? (
        <span
          style={{
            display: "inline-flex",
            alignItems: "center",
            height: 26,
            padding: "0 10px",
            border: "1px solid " + C.cyan,
            borderRadius: 13,
            fontSize: 11,
            fontWeight: 700,
            letterSpacing: ".06em",
            color: C.cyan,
            whiteSpace: "nowrap",
          }}
        >
          {chip}
        </span>
      ) : null}
    </div>
  );
}

function Confetti() {
  const colors = [C.win, C.gold, C.cyan, C.pink];
  const pieces = [];
  for (let i = 0; i < 16; i += 1) {
    pieces.push(
      <span
        key={i}
        className="pnr-anim"
        style={{
          position: "absolute",
          top: -14,
          left: ((i * 61) % 96) + 2 + "%",
          width: 6 + (i % 3) * 3,
          height: 10 + (i % 4) * 3,
          borderRadius: 2,
          background: colors[i % 4],
          opacity: 0,
          animation:
            "pnr-fall " + (2.3 + (i % 5) * 0.4) + "s " + (i % 6) * 0.1 + "s ease-in both",
        }}
      />
    );
  }
  return (
    <div
      aria-hidden="true"
      style={{
        position: "absolute",
        top: 0,
        left: 0,
        width: "100%",
        height: 600,
        overflow: "hidden",
        pointerEvents: "none",
        zIndex: 0,
      }}
    >
      {pieces}
    </div>
  );
}

function Medal() {
  return (
    <svg
      className="pnr-anim"
      width="104"
      height="104"
      viewBox="0 0 104 104"
      role="img"
      aria-label="Victory medal"
      style={{ animation: "pnr-pop .7s ease-out both" }}
    >
      <circle cx="52" cy="52" r="46" fill={C.raised} stroke={C.gold} strokeWidth="4" />
      <circle
        cx="52"
        cy="52"
        r="36"
        fill="none"
        stroke={C.win}
        strokeWidth="2"
        strokeDasharray="4 6"
      />
      <path
        d="M52 24l8.6 17.4 19.2 2.8-13.9 13.5 3.3 19.1L52 68l-17.2 9 3.3-19.1L24.2 44.2l19.2-2.8z"
        fill={C.gold}
      />
    </svg>
  );
}

function Ring({ diff, frac }) {
  const dash = Math.round(Math.max(0, Math.min(1, frac)) * 277);
  return (
    <svg
      className="pnr-anim"
      width="104"
      height="104"
      viewBox="0 0 104 104"
      role="img"
      aria-label={diff + " " + plural(diff, "point", "points") + " short"}
      style={{ animation: "pnr-pop .7s ease-out both" }}
    >
      <circle cx="52" cy="52" r="44" fill={C.raised} stroke={C.border} strokeWidth="8" />
      <circle
        cx="52"
        cy="52"
        r="44"
        fill="none"
        stroke={C.loss}
        strokeWidth="8"
        strokeLinecap="round"
        strokeDasharray={dash + " 277"}
        transform="rotate(-90 52 52)"
      />
      <text
        x="52"
        y="60"
        textAnchor="middle"
        fontFamily={HEAD}
        fontSize="26"
        fontWeight="700"
        fill={C.text}
      >
        {MINUS + diff}
      </text>
    </svg>
  );
}

function PlayerCard({ p, winner, accent }) {
  const name = has(p.name) ? String(p.name) : "Player";
  const counts =
    isNum(p.answered) && isNum(p.correct) && isNum(p.wrong)
      ? p.answered + " answered" + DOT + p.correct + " correct" + DOT + p.wrong + " wrong"
      : null;
  const badgeBase = {
    fontSize: 11,
    fontWeight: 700,
    letterSpacing: ".08em",
    padding: "2px 8px",
    borderRadius: 6,
  };
  return (
    <div
      style={{
        flex: 1,
        minWidth: 0,
        boxSizing: "border-box",
        background: C.panel,
        border: winner ? "2px solid " + accent : "1px solid " + C.border,
        borderRadius: 14,
        padding: 12,
        textAlign: "center",
        display: "flex",
        flexDirection: "column",
        alignItems: "center",
        gap: 2,
      }}
    >
      <span
        style={{
          fontSize: 13,
          fontWeight: 600,
          maxWidth: "100%",
          overflow: "hidden",
          textOverflow: "ellipsis",
          whiteSpace: "nowrap",
        }}
      >
        {name}
      </span>
      {winner ? (
        <span style={{ ...badgeBase, background: accent, color: C.ink }}>WINNER</span>
      ) : (
        <span aria-hidden="true" style={{ ...badgeBase, color: C.panel }}>
          {U(183)}
        </span>
      )}
      <span style={{ fontFamily: HEAD, fontSize: 40, fontWeight: 700, lineHeight: 1.1 }}>
        {isNum(p.score) ? p.score : ENDASH}
      </span>
      <span style={S.label}>POINTS</span>
      {counts ? <span style={S.small}>{counts}</span> : null}
    </div>
  );
}

function ScoreRow({ me, opp, winner, accent }) {
  return (
    <section aria-label="Score" style={{ display: "flex", gap: 10 }}>
      <PlayerCard p={me} winner={winner === "me"} accent={accent} />
      <PlayerCard p={opp} winner={winner === "opp"} accent={accent} />
    </section>
  );
}

function Tile({ value, label, color, delay }) {
  return (
    <div
      className="pnr-anim"
      style={{
        flex: 1,
        boxSizing: "border-box",
        background: C.panel,
        border: "1px solid " + C.border,
        borderRadius: 12,
        padding: "12px 8px",
        textAlign: "center",
        animation: "pnr-rise .5s " + delay + "s ease-out both",
      }}
    >
      <div style={{ fontFamily: HEAD, fontSize: 26, fontWeight: 700, color: color || C.text }}>
        {value}
      </div>
      <div style={{ fontSize: 11, fontWeight: 600, letterSpacing: ".08em", color: C.muted }}>
        {label}
      </div>
    </div>
  );
}

function Tiles({ ariaLabel, items }) {
  if (!items.length) return null;
  return (
    <section aria-label={ariaLabel} style={{ display: "flex", gap: 10 }}>
      {items.map((t, i) => (
        <Tile key={t.label} value={t.value} label={t.label} color={t.color} delay={0.1 + i * 0.15} />
      ))}
    </section>
  );
}

function RankPanel({ rank }) {
  if (!rank || !isNum(rank.points) || !isNum(rank.goal) || rank.goal <= 0) return null;
  const pct = Math.max(0, Math.min(100, Math.round((rank.points / rank.goal) * 100)));
  return (
    <section
      aria-label="Rank progress"
      style={{ ...S.panel, display: "flex", flexDirection: "column", gap: 8 }}
    >
      <div style={{ display: "flex", justifyContent: "space-between", fontSize: 13, fontWeight: 600 }}>
        <span>{has(rank.from) ? rank.from : ""}</span>
        <span style={{ color: C.gold }}>{has(rank.to) ? rank.to : ""}</span>
      </div>
      <div style={{ height: 10, borderRadius: 5, background: C.border, overflow: "hidden" }}>
        <div
          className="pnr-anim"
          style={{
            width: pct + "%",
            height: "100%",
            background: C.win,
            transformOrigin: "left",
            animation: "pnr-grow 1s .3s ease-out both",
          }}
        />
      </div>
      <span style={{ fontSize: 12, color: C.muted }}>
        {rank.points + " / " + rank.goal + " rank pts" +
          (has(rank.to) ? DOT + Math.max(0, rank.goal - rank.points) + " to " + rank.to : "")}
      </span>
    </section>
  );
}

function StreakPanel({ streak }) {
  if (!streak || !isNum(streak.current) || !isNum(streak.goal) || streak.goal <= 0) return null;
  const pips = [];
  for (let n = 1; n <= streak.goal; n += 1) {
    const on = n <= streak.current;
    pips.push(
      <span
        key={n}
        style={{
          display: "inline-flex",
          alignItems: "center",
          justifyContent: "center",
          width: 36,
          height: 36,
          borderRadius: 18,
          border: "2px solid " + (on ? C.gold : C.line2),
          background: on ? C.gold : "transparent",
          color: on ? C.ink : C.muted,
          fontSize: 13,
          fontWeight: 700,
        }}
      >
        {n}
      </span>
    );
  }
  const left = streak.goal - streak.current;
  return (
    <section
      aria-label="Win streak"
      style={{ ...S.panel, display: "flex", flexDirection: "column", gap: 10 }}
    >
      <span style={S.label}>WIN STREAK</span>
      <div style={{ display: "flex", alignItems: "center", gap: 8, flexWrap: "wrap" }}>{pips}</div>
      <span style={{ fontSize: 13 }}>
        <b>{streak.current + " in a row"}</b>
        {left > 0 ? DOT + "win " + left + " more to reach " + streak.goal : DOT + "streak goal reached"}
      </span>
    </section>
  );
}

function StatsPanel({ me, stats }) {
  const items = [];
  if (isNum(me.answered) && me.answered > 0 && isNum(me.correct)) {
    items.push({
      label: "ACCURACY",
      value: Math.round((me.correct / me.answered) * 100) + "%",
      note: me.correct + " of " + me.answered + " correct",
    });
  }
  if (stats && isNum(stats.avgSeconds)) {
    items.push({ label: "AVG ANSWER TIME", value: stats.avgSeconds.toFixed(1) + "s", note: "per question" });
  }
  if (stats && isNum(stats.fastestSeconds)) {
    items.push({
      label: "FASTEST CORRECT",
      value: stats.fastestSeconds.toFixed(1) + "s",
      note: isNum(stats.fastestQuestion) ? "question " + stats.fastestQuestion : "fastest correct answer",
    });
  }
  if (stats && isNum(stats.bestRun)) {
    items.push({ label: "BEST RUN", value: String(stats.bestRun), note: "correct in a row" });
  }
  if (!items.length) return null;
  return (
    <section
      aria-label="Match stats"
      style={{ display: "grid", gridTemplateColumns: "repeat(2,minmax(0,1fr))", gap: 10 }}
    >
      {items.map((s) => (
        <div
          key={s.label}
          style={{
            boxSizing: "border-box",
            background: C.panel,
            border: "1px solid " + C.border,
            borderRadius: 12,
            padding: 12,
            display: "flex",
            flexDirection: "column",
            gap: 2,
          }}
        >
          <span style={{ fontSize: 11, fontWeight: 600, letterSpacing: ".08em", color: C.muted }}>
            {s.label}
          </span>
          <span style={{ fontFamily: HEAD, fontSize: 22, fontWeight: 700 }}>{s.value}</span>
          <span style={{ fontSize: 12, color: C.muted }}>{s.note}</span>
        </div>
      ))}
    </section>
  );
}

function SlippedPanel({ me, slipped }) {
  if (!Array.isArray(slipped) || !slipped.length) return null;
  return (
    <section
      aria-label="Where it slipped"
      style={{ ...S.panel, display: "flex", flexDirection: "column", gap: 12 }}
    >
      <div style={{ display: "flex", justifyContent: "space-between", alignItems: "baseline" }}>
        <span style={S.label}>WHERE IT SLIPPED</span>
        {isNum(me.answered) && isNum(me.correct) ? (
          <span style={{ fontSize: 12, color: C.muted }}>{me.correct + " of " + me.answered + " correct"}</span>
        ) : null}
      </div>
      {slipped.map((t, i) => {
        const total = isNum(t.total) ? t.total : 0;
        const right = isNum(t.correct) ? t.correct : 0;
        const pct = total > 0 ? Math.round((right / total) * 100) : 0;
        const weak = total > 0 && pct < 50;
        return (
          <div key={String(t.topic) + i} style={{ display: "flex", flexDirection: "column", gap: 5 }}>
            <div style={{ display: "flex", justifyContent: "space-between", fontSize: 13 }}>
              <span style={{ fontWeight: 500 }}>
                {String(t.topic)}
                {weak ? <b style={{ color: C.loss }}>{" Revisit"}</b> : null}
              </span>
              <span style={{ fontWeight: 700 }}>{right + "/" + total}</span>
            </div>
            <div style={{ height: 6, borderRadius: 3, background: C.border, overflow: "hidden" }}>
              <div
                className="pnr-anim"
                style={{
                  width: pct + "%",
                  height: "100%",
                  background: weak ? C.loss : C.cyan,
                  transformOrigin: "left",
                  animation: "pnr-grow .9s .3s ease-out both",
                }}
              />
            </div>
          </div>
        );
      })}
    </section>
  );
}

function MissedPanel({ missed }) {
  if (!missed || !has(missed.question) || !has(missed.correct)) return null;
  const head =
    "MISSED QUESTION" +
    (isNum(missed.index) && isNum(missed.total) ? DOT + missed.index + " OF " + missed.total : "");
  return (
    <section
      aria-label="Missed question"
      style={{ ...S.panel, display: "flex", flexDirection: "column", gap: 10 }}
    >
      <span style={S.label}>{head}</span>
      <p style={{ margin: 0, fontSize: 14, fontWeight: 600, lineHeight: 1.45 }}>{String(missed.question)}</p>
      <div style={{ display: "flex", gap: 8 }}>
        <div
          style={{
            flex: 1,
            minWidth: 0,
            boxSizing: "border-box",
            border: "1px solid " + C.line2,
            borderRadius: 10,
            padding: 10,
            display: "flex",
            flexDirection: "column",
            gap: 3,
          }}
        >
          <span style={{ fontSize: 11, fontWeight: 600, letterSpacing: ".08em", color: C.muted }}>
            {"YOU PICKED " + CROSS}
          </span>
          <span style={{ fontSize: 13, lineHeight: 1.35 }}>
            {has(missed.picked) ? String(missed.picked) : "No answer"}
          </span>
        </div>
        <div
          style={{
            flex: 1,
            minWidth: 0,
            boxSizing: "border-box",
            border: "1px solid " + C.cyan,
            borderRadius: 10,
            padding: 10,
            display: "flex",
            flexDirection: "column",
            gap: 3,
          }}
        >
          <span style={{ fontSize: 11, fontWeight: 600, letterSpacing: ".08em", color: C.cyan }}>
            {"CORRECT " + CHECK}
          </span>
          <span style={{ fontSize: 13, lineHeight: 1.35 }}>{String(missed.correct)}</span>
        </div>
      </div>
      {has(missed.explanation) ? (
        <p style={{ margin: 0, fontSize: 12, lineHeight: 1.45, color: C.muted }}>{String(missed.explanation)}</p>
      ) : null}
    </section>
  );
}

function PoolPanel({ course, pool }) {
  if (!pool || !course || !has(course.label)) return null;
  const sub =
    (has(course.poolSubject)
      ? (isNum(course.poolSize) ? "All " + course.poolSize + " from " : "All from ") +
        course.poolSubject +
        DOT
      : "") + "locked when the match started";
  return (
    <section
      aria-label="Question pool"
      style={{
        display: "flex",
        gap: 12,
        alignItems: "center",
        background: C.panel,
        border: "1px solid " + C.cyan,
        borderRadius: 14,
        padding: "12px 14px",
      }}
    >
      <svg width="28" height="28" viewBox="0 0 28 28" aria-hidden="true" style={{ flex: "none" }}>
        <circle cx="14" cy="14" r="13" fill="none" stroke={C.cyan} strokeWidth="2" />
        <path
          d="M8 14.5l4 4 8-9"
          fill="none"
          stroke={C.cyan}
          strokeWidth="2.5"
          strokeLinecap="round"
          strokeLinejoin="round"
        />
      </svg>
      <div style={{ display: "flex", flexDirection: "column", gap: 2 }}>
        <span style={{ fontSize: 13, fontWeight: 600 }}>
          {"Questions came from the " + course.label + " 1v1 pool"}
        </span>
        <span style={S.small}>{sub}</span>
      </div>
    </section>
  );
}

/* ---------- buttons ---------- */

function Btn({ kind, color, onClick, disabled, children }) {
  const base = { fontWeight: 700, cursor: "pointer" };
  let style;
  if (kind === "primary") {
    style = { ...base, width: "100%", height: 54, border: 0, borderRadius: 14, background: color, color: C.ink, fontSize: 16 };
  } else if (kind === "card") {
    style = { ...base, width: "100%", height: 48, marginTop: 4, border: 0, borderRadius: 12, background: color, color: C.ink, fontSize: 15 };
  } else if (kind === "half") {
    style = { ...base, flex: 1, height: 48, border: 0, borderRadius: 12, background: color, color: C.ink, fontSize: 14 };
  } else if (kind === "halfGhost") {
    style = { ...base, flex: 1, height: 48, border: "1px solid " + C.line2, borderRadius: 12, background: C.raised, color: C.text, fontSize: 14, fontWeight: 600 };
  } else if (kind === "secondary") {
    style = { ...base, flex: 1, height: 46, border: "1px solid " + C.line2, borderRadius: 12, background: C.raised, color: C.text, fontSize: 13, fontWeight: 600 };
  } else if (kind === "ghost") {
    style = { ...base, flex: 1, height: 46, border: "1px solid " + C.border, borderRadius: 12, background: "transparent", color: C.text, fontSize: 13, fontWeight: 600 };
  } else {
    style = { ...base, height: 44, border: 0, background: "transparent", color: C.muted, fontSize: 13, fontWeight: 400, textDecoration: "underline" };
  }
  return (
    <button type="button" style={style} onClick={onClick} disabled={disabled}>
      {children}
    </button>
  );
}

function Row({ children }) {
  const kids = React.Children.toArray(children).filter(Boolean);
  if (!kids.length) return null;
  return <div style={{ display: "flex", gap: 10 }}>{kids}</div>;
}

function StickyPrimary({ children }) {
  return (
    <div
      style={{
        position: "sticky",
        bottom: 0,
        zIndex: 2,
        display: "flex",
        flexDirection: "column",
        gap: 6,
        padding: "10px 0 calc(10px + env(safe-area-inset-bottom, 0px))",
        background: "linear-gradient(to top, " + C.page + " 72%, rgba(10,17,40,0))",
      }}
    >
      {children}
    </div>
  );
}

function Note({ text }) {
  if (!has(text)) return null;
  return <span style={{ textAlign: "center", fontSize: 12, color: C.muted }}>{text}</span>;
}

/* ---------- variants ---------- */

function WinBody({ v, h }) {
  const me = v.me || {};
  const opp = v.opp || {};
  const oppName = has(opp.name) ? String(opp.name) : "your opponent";
  const diff = isNum(me.score) && isNum(opp.score) ? me.score - opp.score : null;
  const tiles = [];
  const sc = v.settlement && v.settlement.scDelta;
  if (isNum(sc)) tiles.push({ value: signed(sc), label: "SC WON", color: C.gold });
  if (v.rewards && isNum(v.rewards.xp)) tiles.push({ value: signed(v.rewards.xp), label: "XP", color: C.cyan });
  if (v.rewards && isNum(v.rewards.rankPts)) tiles.push({ value: signed(v.rewards.rankPts), label: "RANK PTS", color: C.cyan });
  return (
    <>
      <Confetti />
      <div style={S.col}>
        <Header course={v.course} pool={v.pool} />
        <section aria-label="Result" style={S.hero}>
          <Medal />
          <h1 style={{ ...S.h1, color: C.win }}>VICTORY</h1>
          <p style={S.p15}>
            {"You beat "}
            <b>{oppName}</b>
            {diff !== null && diff > 0 ? " by " + diff + " " + plural(diff, "point", "points") : ""}
          </p>
        </section>
        <ScoreRow me={me} opp={opp} winner="me" accent={C.win} />
        <Tiles ariaLabel="Rewards" items={tiles} />
        <RankPanel rank={v.rank} />
        <StreakPanel streak={v.streak} />
        <StatsPanel me={me} stats={v.stats} />
        <PoolPanel course={v.course} pool={v.pool} />
        <section aria-label="Next" style={{ display: "flex", flexDirection: "column", gap: 10, paddingTop: 4 }}>
          {h.onRematch ? (
            <StickyPrimary>
              <Btn kind="primary" color={C.win} onClick={h.onRematch} disabled={!!v.rematchDisabled}>
                {"Rematch " + (has(opp.name) ? opp.name : "")}
              </Btn>
              <Note text={v.rematchNote} />
            </StickyPrimary>
          ) : null}
          <Row>
            {h.onNewOpponent ? <Btn kind="secondary" onClick={h.onNewOpponent}>New opponent</Btn> : null}
            {h.onChangeCourse ? <Btn kind="secondary" onClick={h.onChangeCourse}>Change course</Btn> : null}
          </Row>
          <Row>
            {h.onShare ? <Btn kind="ghost" onClick={h.onShare}>Share result</Btn> : null}
            {h.onShareWhatsApp ? <Btn kind="ghost" onClick={h.onShareWhatsApp}>Share to WhatsApp</Btn> : null}
            {h.onReview && v.missedCount > 0 ? <Btn kind="ghost" onClick={h.onReview}>Review answers</Btn> : null}
          </Row>
          {h.onShareImage ? (
            <Row>
              <Btn kind="ghost" onClick={h.onShareImage}>Share result image</Btn>
            </Row>
          ) : null}
          {h.onBack ? <Btn kind="link" onClick={h.onBack}>Back to Arena</Btn> : null}
        </section>
      </div>
    </>
  );
}

function LossBody({ v, h }) {
  const me = v.me || {};
  const opp = v.opp || {};
  const oppName = has(opp.name) ? String(opp.name) : "Your opponent";
  const diff = isNum(me.score) && isNum(opp.score) ? opp.score - me.score : null;
  const frac = isNum(me.score) && isNum(opp.score) && opp.score > 0 ? me.score / opp.score : 0;
  const tiles = [];
  const sc = v.settlement && v.settlement.scDelta;
  if (isNum(sc)) tiles.push({ value: signed(sc), label: "SC STAKE", color: C.text });
  if (v.rewards && isNum(v.rewards.xp)) tiles.push({ value: signed(v.rewards.xp), label: "XP FOR PLAYING", color: C.cyan });
  if (v.rewards && isNum(v.rewards.rankPts)) tiles.push({ value: signed(v.rewards.rankPts), label: "RANK PTS", color: C.text });
  const left = !!v.iLeft;
  return (
    <div style={S.col}>
      <Header course={v.course} pool={v.pool} />
      <section aria-label="Result" style={S.hero}>
        {diff !== null && diff > 0 && !left ? <Ring diff={diff} frac={frac} /> : null}
        <h1 style={{ ...S.h1, color: C.loss }}>{left ? "YOU LEFT" : "SO CLOSE"}</h1>
        <p style={S.p15}>
          {left ? (
            <>
              {"You left the match. The win goes to "}
              <b>{oppName}</b>
            </>
          ) : (
            <>
              <b>{oppName}</b>
              {diff !== null && diff > 0
                ? " took it by " + diff + " " + plural(diff, "point", "points")
                : " won this match"}
            </>
          )}
        </p>
        {v.h2h && isNum(v.h2h.wins) && isNum(v.h2h.losses) ? (
          <span style={{ fontSize: 12, color: C.muted }}>
            {"Head-to-head vs " + oppName + DOT + v.h2h.wins + ENDASH + v.h2h.losses}
          </span>
        ) : null}
      </section>
      <ScoreRow me={me} opp={opp} winner="opp" accent={C.loss} />
      <Tiles ariaLabel="Outcome" items={tiles} />
      <SlippedPanel me={me} slipped={v.slipped} />
      <MissedPanel missed={v.missed} />
      <PoolPanel course={v.course} pool={v.pool} />
      <section aria-label="Next" style={{ display: "flex", flexDirection: "column", gap: 10, paddingTop: 4 }}>
        {h.onRematch ? (
          <StickyPrimary>
            <Btn kind="primary" color={C.loss} onClick={h.onRematch} disabled={!!v.rematchDisabled}>
              {"Revenge match vs " + (has(opp.name) ? opp.name : "")}
            </Btn>
            <Note text={v.rematchNote} />
          </StickyPrimary>
        ) : null}
        <Row>
          {h.onReview && v.missedCount > 0 ? (
            <Btn kind="secondary" onClick={h.onReview}>{"Review all " + v.missedCount + " missed"}</Btn>
          ) : null}
          {h.onNewOpponent ? <Btn kind="secondary" onClick={h.onNewOpponent}>New opponent</Btn> : null}
        </Row>
        <Row>
          {h.onShare ? <Btn kind="ghost" onClick={h.onShare}>Share result</Btn> : null}
          {h.onShareWhatsApp ? <Btn kind="ghost" onClick={h.onShareWhatsApp}>Share to WhatsApp</Btn> : null}
        </Row>
        {h.onShareImage ? (
          <Row>
            <Btn kind="ghost" onClick={h.onShareImage}>Share result image</Btn>
          </Row>
        ) : null}
        <Row>
          {h.onChangeCourse ? <Btn kind="ghost" onClick={h.onChangeCourse}>Change course</Btn> : null}
          {h.onBack ? <Btn kind="ghost" onClick={h.onBack}>Back to Arena</Btn> : null}
        </Row>
      </section>
    </div>
  );
}

function DrawBody({ v, h }) {
  const me = v.me || {};
  const opp = v.opp || {};
  const oppName = has(opp.name) ? String(opp.name) : "your opponent";
  const parts = [];
  if (isNum(me.score) && isNum(opp.score)) parts.push(me.score + ENDASH + opp.score + " with ");
  const line =
    (parts.length ? parts[0] : "Level with ") +
    oppName +
    (v.course && has(v.course.label) ? DOT + v.course.label : "") +
    (v.settlement && v.settlement.refunded ? DOT + "stakes returned" : "");
  return (
    <div style={S.col}>
      <Header course={v.course} pool={v.pool} />
      <section aria-label="Draw" style={{ ...S.card, border: "1px solid " + C.border }}>
        <h2 style={{ ...S.h2, color: C.gold }}>DEAD HEAT</h2>
        <p style={S.p14}>{line}</p>
        {h.onRematch ? (
          <Btn kind="card" color={C.gold} onClick={h.onRematch} disabled={!!v.rematchDisabled}>
            {"Rematch " + (has(opp.name) ? opp.name : "")}
          </Btn>
        ) : null}
      </section>
      <ScoreRow me={me} opp={opp} winner={null} accent={C.gold} />
      <PoolPanel course={v.course} pool={v.pool} />
      <Row>
        {h.onNewOpponent ? <Btn kind="secondary" onClick={h.onNewOpponent}>New opponent</Btn> : null}
        {h.onChangeCourse ? <Btn kind="secondary" onClick={h.onChangeCourse}>Change course</Btn> : null}
      </Row>
      <Row>
        {h.onShare ? <Btn kind="ghost" onClick={h.onShare}>Share result</Btn> : null}
        {h.onShareWhatsApp ? <Btn kind="ghost" onClick={h.onShareWhatsApp}>Share to WhatsApp</Btn> : null}
      </Row>
      {h.onShareImage ? (
        <Row>
          <Btn kind="ghost" onClick={h.onShareImage}>Share result image</Btn>
        </Row>
      ) : null}
      {h.onBack ? <Btn kind="link" onClick={h.onBack}>Back to Arena</Btn> : null}
    </div>
  );
}

function ForfeitBody({ v, h }) {
  const opp = v.opp || {};
  const oppName = has(opp.name) ? String(opp.name) : "Your opponent";
  const sc = v.settlement && v.settlement.scDelta;
  return (
    <div style={S.col}>
      <Header course={v.course} pool={v.pool} />
      <section aria-label="Opponent left" style={{ ...S.card, border: "2px solid " + C.win }}>
        <h2 style={{ ...S.h2, color: C.win }}>YOU WIN</h2>
        <p style={S.p14}>
          <b>{oppName}</b>
          {" left the match. You win by forfeit."}
        </p>
        {isNum(sc) || (v.rewards && isNum(v.rewards.xp)) ? (
          <div style={{ display: "flex", gap: 16, fontSize: 13 }}>
            {isNum(sc) ? (
              <span>
                <b style={{ color: C.gold }}>{signed(sc)}</b>
                {" SC"}
              </span>
            ) : null}
            {v.rewards && isNum(v.rewards.xp) ? (
              <span>
                <b style={{ color: C.cyan }}>{signed(v.rewards.xp)}</b>
                {" XP"}
              </span>
            ) : null}
          </div>
        ) : null}
        {h.onNewOpponent ? (
          <Btn kind="card" color={C.win} onClick={h.onNewOpponent}>
            New opponent
          </Btn>
        ) : null}
      </section>
      {h.onShareImage ? (
        <Row>
          <Btn kind="ghost" onClick={h.onShareImage}>Share result image</Btn>
        </Row>
      ) : null}
      {h.onBack ? <Btn kind="link" onClick={h.onBack}>Back to Arena</Btn> : null}
    </div>
  );
}

function PracticeBody({ v, h }) {
  const me = v.me || {};
  const bits = [];
  if (isNum(me.correct)) bits.push(me.correct + " correct");
  if (v.course && has(v.course.label)) bits.push(String(v.course.label));
  if (has(v.botName)) bits.push(String(v.botName));
  return (
    <div style={S.col}>
      <Header course={v.course} pool={v.pool} />
      <section aria-label="Practice" style={{ ...S.card, border: "1px solid " + C.cyan }}>
        <h2 style={{ ...S.h2, color: C.cyan }}>PRACTICE DONE</h2>
        {bits.length ? <p style={S.p14}>{bits.join(DOT)}</p> : null}
        <span style={{ fontSize: 12, color: C.muted }}>
          {"Not ranked" + DOT + "no stakes" + DOT + "no SC, XP or rank change"}
        </span>
        <div style={{ display: "flex", gap: 10, width: "100%", marginTop: 4 }}>
          {h.onPractiseAgain ? <Btn kind="halfGhost" onClick={h.onPractiseAgain}>Practise again</Btn> : null}
          {h.onPlayRanked ? <Btn kind="half" color={C.cyan} onClick={h.onPlayRanked}>Play ranked</Btn> : null}
        </div>
      </section>
      <PoolPanel course={v.course} pool={v.pool} />
      {h.onShareImage ? (
        <Row>
          <Btn kind="ghost" onClick={h.onShareImage}>Share result image</Btn>
        </Row>
      ) : null}
      {h.onBack ? <Btn kind="link" onClick={h.onBack}>Back to Arena</Btn> : null}
    </div>
  );
}

function LoadingBody() {
  return (
    <div style={S.col}>
      <Header course={null} pool={false} />
      <section
        aria-label="Loading"
        role="status"
        aria-live="polite"
        style={{ ...S.card, border: "1px solid " + C.border, gap: 10 }}
      >
        <span style={S.label}>WAITING FOR THE SERVER</span>
        <h2 style={{ ...S.h2, fontSize: 24, letterSpacing: ".03em" }}>Confirming your score</h2>
        <div
          className="pnr-anim"
          style={{ display: "flex", gap: 10, width: "100%", animation: "pnr-pulse 1.4s ease-in-out infinite" }}
        >
          <div style={{ flex: 1, height: 64, borderRadius: 12, background: C.raised }} />
          <div style={{ flex: 1, height: 64, borderRadius: 12, background: C.raised }} />
        </div>
        <span style={{ ...S.small, lineHeight: 1.45 }}>
          {"Winner and rewards only show once the server confirms. If it takes longer than 5 seconds, your tally appears marked unconfirmed."}
        </span>
      </section>
    </div>
  );
}

function UnconfirmedBody({ v, h }) {
  const me = v.me || {};
  const tally =
    isNum(me.answered) && isNum(me.correct) && isNum(me.wrong)
      ? me.answered + " answered" + DOT + me.correct + " correct" + DOT + me.wrong + " wrong"
      : null;
  return (
    <div style={S.col}>
      <Header course={v.course} pool={false} />
      <section aria-label="Unconfirmed" style={{ ...S.card, border: "1px solid " + C.gold }}>
        <span style={{ ...S.label, color: C.gold }}>UNCONFIRMED</span>
        <h2 style={{ ...S.h2, fontSize: 24, letterSpacing: ".03em" }}>Score not confirmed yet</h2>
        {tally ? <p style={S.p14}>{"Your tally so far (unconfirmed): " + tally}</p> : null}
        <span style={{ ...S.small, lineHeight: 1.45 }}>
          {"The winner and your rewards appear only once the server confirms the match."}
        </span>
        {h.onRetryConfirm ? (
          <Btn kind="card" color={C.cyan} onClick={h.onRetryConfirm}>
            Retry confirm
          </Btn>
        ) : null}
      </section>
      {h.onBack ? <Btn kind="link" onClick={h.onBack}>Back to Arena</Btn> : null}
    </div>
  );
}

export default function ArenaResultScreen({ view, handlers }) {
  const v = view || {};
  const h = handlers || {};
  let body;
  if (v.status === "loading") {
    body = <LoadingBody />;
  } else if (v.status === "final") {
    switch (v.outcome) {
      case "win":
        body = <WinBody v={v} h={h} />;
        break;
      case "loss":
        body = <LossBody v={v} h={h} />;
        break;
      case "draw":
        body = <DrawBody v={v} h={h} />;
        break;
      case "forfeit":
        body = <ForfeitBody v={v} h={h} />;
        break;
      case "practice":
        body = <PracticeBody v={v} h={h} />;
        break;
      default:
        body = <UnconfirmedBody v={v} h={h} />;
    }
  } else {
    body = <UnconfirmedBody v={v} h={h} />;
  }
  return (
    <div className="pnr-root" style={S.root}>
      <style>{CSS}</style>
      {body}
    </div>
  );
}
