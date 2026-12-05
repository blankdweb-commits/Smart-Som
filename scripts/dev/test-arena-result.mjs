// Tests for src/components/arena/ArenaResultScreen.jsx (no test framework, no new dependencies).
// Run from the repo root:   node scripts/dev/test-arena-result.mjs
// Loader: vite ssrLoadModule (the repo already has vite). Set ARENA_RESULT_LOADER=direct to
// import the .jsx directly (for runtimes that can already load JSX, such as tsx).
// ASCII-only on purpose.

import { readFileSync } from "node:fs";
import path from "node:path";
import { pathToFileURL } from "node:url";
import { createRequire } from "node:module";

const root = process.cwd();
const COMPONENT = "src/components/arena/ArenaResultScreen.jsx";
const FIXTURES = "src/components/arena/arenaResultFixtures.js";
const require = createRequire(path.join(root, "package.json"));
const React = require("react");
const { renderToStaticMarkup } = require("react-dom/server");

let closeLoader = async () => {};

async function load() {
  if (process.env.ARENA_RESULT_LOADER === "direct") {
    const comp = await import(pathToFileURL(path.join(root, COMPONENT)).href);
    const fx = await import(pathToFileURL(path.join(root, FIXTURES)).href);
    return { Screen: comp.default, fixtures: fx.RESULT_FIXTURES };
  }
  const { createServer } = await import("vite");
  const server = await createServer({
    root,
    appType: "custom",
    logLevel: "error",
    server: { middlewareMode: true },
  });
  closeLoader = () => server.close();
  const comp = await server.ssrLoadModule("/" + COMPONENT);
  const fx = await server.ssrLoadModule("/" + FIXTURES);
  return { Screen: comp.default, fixtures: fx.RESULT_FIXTURES };
}

const results = [];
function check(name, ok, detail) {
  results.push({ name, ok: !!ok, detail: ok ? "" : detail || "" });
}

function render(Screen, view, handlers) {
  return renderToStaticMarkup(React.createElement(Screen, { view, handlers }));
}

const ALL_HANDLERS = {
  onRematch() {},
  onNewOpponent() {},
  onChangeCourse() {},
  onBack() {},
  onReview() {},
  onShare() {},
  onRetryConfirm() {},
  onPractiseAgain() {},
  onPlayRanked() {},
};

try {
  const { Screen, fixtures } = await load();
  const FX = fixtures;

  // 1. Outcome text per variant
  const must = {
    win: ["VICTORY", "You beat", "Player Two"],
    loss: ["SO CLOSE", "took it by 3 points"],
    draw: ["DEAD HEAT", "24" + String.fromCharCode(8211) + "24"],
    forfeit: ["YOU WIN", "You win by forfeit"],
    practice: ["PRACTICE DONE", "no SC, XP or rank change"],
    loading: ["Confirming your score"],
    unconfirmed: ["UNCONFIRMED", "Score not confirmed yet"],
  };
  const markup = {};
  for (const key of Object.keys(must)) {
    markup[key] = render(Screen, FX[key], ALL_HANDLERS);
    for (const text of must[key]) {
      check("variant " + key + " shows: " + text, markup[key].includes(text), "missing text");
    }
  }

  // 2. Unconfirmed and loading never show a winner or a result headline
  for (const key of ["unconfirmed", "loading"]) {
    for (const bad of ["VICTORY", "SO CLOSE", "YOU WIN", "WINNER", "DEAD HEAT"]) {
      check(key + " does not show " + bad, !markup[key].includes(bad), "found " + bad);
    }
  }
  const noOutcome = render(Screen, { status: "final", me: { name: "Player One" } }, ALL_HANDLERS);
  for (const bad of ["VICTORY", "SO CLOSE", "YOU WIN", "WINNER"]) {
    check("final without outcome does not show " + bad, !noOutcome.includes(bad), "found " + bad);
  }

  // 3. Scores and names appear
  check("win shows both scores", markup.win.includes(">27<") && markup.win.includes(">22<"), "scores missing");
  check("loss shows both scores", markup.loss.includes(">24<") && markup.loss.includes(">27<"), "scores missing");
  check("win shows both names", markup.win.includes("Player One") && markup.win.includes("Player Two"), "names missing");

  // 4. Optional sections stay hidden when the server sends nothing
  for (const key of ["winMinimal", "lossMinimal"]) {
    const m = render(Screen, FX[key], ALL_HANDLERS);
    for (const hidden of ["XP", "RANK", "STREAK", "HEAD-TO-HEAD", "Head-to-head", "1V1 POOL", "1v1 pool", "ACCURACY", "SLIPPED", "MISSED QUESTION", "ANATOMY", "FON"]) {
      check(key + " hides: " + hidden, !m.includes(hidden), "found " + hidden);
    }
    check(key + " still shows both scores", m.includes("Player One") && m.includes("Player Two"), "names missing");
  }
  check("win without course has no chip text", !render(Screen, FX.winMinimal, {}).includes("1V1 POOL"), "chip present");

  // 5. Rewards only when supplied
  check("win with rewards shows XP and RANK PTS", markup.win.includes(">XP<") && markup.win.includes("RANK PTS"), "missing");
  check("win shows SC WON +80", markup.win.includes("+80") && markup.win.includes("SC WON"), "missing");
  check("loss shows the stake loss honestly", markup.loss.includes(String.fromCharCode(8722) + "50") && markup.loss.includes("SC STAKE"), "missing");

  // 6. Course chip and pool wording
  check("chip shows course with pool when the server confirmed the pool", markup.win.includes("ANATOMY " + String.fromCharCode(183) + " 1V1 POOL"), "chip wrong");
  check("draw chip has no pool wording when the pool is not confirmed", markup.draw.includes("FON") && !markup.draw.includes("1V1 POOL"), "chip wrong");
  check("pool line appears only with a confirmed pool", markup.win.includes("Questions came from the Anatomy 1v1 pool") && !markup.draw.includes("Questions came from"), "pool line wrong");

  // 7. Buttons follow the handlers
  const bare = render(Screen, FX.win, {});
  check("no handlers means no buttons", !bare.includes("<button"), "buttons rendered");
  const noShare = render(Screen, FX.win, { onRematch() {}, onBack() {} });
  check("no onShare means no Share button", !noShare.includes("Share result"), "share rendered");
  check("onShare shows the Share button", markup.win.includes("Share result"), "share missing");
  const noReview = render(Screen, { ...FX.win, missedCount: 0 }, ALL_HANDLERS);
  check("no missed questions means no Review button", !noReview.includes("Review answers"), "review rendered");
  check("rematch is disabled when asked", render(Screen, { ...FX.win, rematchDisabled: true }, ALL_HANDLERS).includes("disabled"), "not disabled");

  // 8. Sample strings from the design must not exist
  for (const key of Object.keys(markup)) {
    for (const bad of ["ada_rn", "tobi_rn", "kemi_n", "Silver II"]) {
      if (key === "win" && bad === "Silver II") continue; // fixture rank label is allowed in the win fixture only
      check(key + " has no design sample string " + bad, !markup[key].includes(bad), "found " + bad);
    }
  }

  // 9. Accessibility and motion
  check("reduced-motion rule present", markup.win.includes("prefers-reduced-motion"), "missing");
  const tags = markup.win.match(/<button[^>]*>/g) || [];
  check("every button has type=button", tags.length > 0 && tags.every((t) => t.includes('type="button"')), "type missing");
  const heights = tags.map((t) => {
    const m = t.match(/height:(\d+)px/);
    return m ? Number(m[1]) : 0;
  });
  check("every button is at least 44px high", heights.length > 0 && heights.every((n) => n >= 44), "heights " + heights.join(","));
  check("loading is announced politely", markup.loading.includes('aria-live="polite"'), "aria-live missing");

  // 10. Source files are ASCII-only
  for (const file of [COMPONENT, FIXTURES, "scripts/dev/test-arena-result.mjs"]) {
    const bytes = readFileSync(path.join(root, file));
    let bad = 0;
    for (const b of bytes) if (b > 127) bad += 1;
    check(file + " is ASCII-only", bad === 0, bad + " non-ASCII bytes");
  }
} catch (err) {
  check("test run completed", false, String((err && err.stack) || err));
} finally {
  await closeLoader();
}

let failed = 0;
for (const r of results) {
  if (!r.ok) failed += 1;
  console.log((r.ok ? "PASS " : "FAIL ") + r.name + (r.ok ? "" : "  -> " + r.detail));
}
console.log("\n" + (results.length - failed) + " passed, " + failed + " failed, " + results.length + " total");
process.exit(failed ? 1 : 0);
