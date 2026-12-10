// AM1 static mobile audit of the changed social-panel files (no browser).
// Run: node scripts/dev/test-social-mobile.mjs
//
// WHAT THIS IS: a class-token audit. It reads the source as text and checks
// the rules that can be checked statically (equal-column bar, >=44px tap
// targets, >=16px inputs, no fixed width over 320px, no horizontal scroller,
// bottom-sheet + safe-area classes, dark-mode classes present, no hover-only
// reveal).
//
// WHAT THIS IS NOT: it does not render anything and it does not measure
// layout. It cannot prove that nothing overflows at 320px - only a real
// browser can. That check is marked UNVERIFIED (no playwright/puppeteer in
// this repo).
//
// A POSITIVE CONTROL runs first: a deliberately bad snippet must fail all
// four named rules, so a rule that silently stops matching cannot pass the
// real files by accident.
/* global process, console */
import fs from 'node:fs';
import path from 'node:path';
import { fileURLToPath } from 'node:url';

const root = path.resolve(path.dirname(fileURLToPath(import.meta.url)), '../..');
let failures = 0;
function check(name, ok, detail) {
  console.log((ok ? 'PASS ' : 'FAIL ') + name + (ok ? '' : ' :: ' + String(detail || '').slice(0, 400)));
  if (!ok) failures++;
}

// --- tiny JSX scanner: opening-tag windows, brace/quote aware so `=>` and
// `{cond ? a : b}` do not end a tag early ---
function tagWindows(text, tags) {
  const out = [];
  for (let i = 0; i < text.length; i++) {
    if (text[i] !== '<') continue;
    const m = /^<([a-zA-Z]+)/.exec(text.slice(i, i + 32));
    if (!m || !tags.includes(m[1])) continue;
    let depth = 0;
    let quote = null;
    let j = i + m[0].length;
    for (; j < text.length; j++) {
      const ch = text[j];
      if (quote) { if (ch === quote) quote = null; continue; }
      if (ch === '"' || ch === "'" || ch === '`') { quote = ch; continue; }
      if (ch === '{') depth++;
      else if (ch === '}') depth--;
      else if (ch === '>' && depth === 0) break;
    }
    out.push({ tag: m[1], text: text.slice(i, j + 1), line: text.slice(0, i).split('\n').length });
    i = j;
  }
  return out;
}

// Module-scope single-quoted constants, so a shared `chip` class string is
// audited at every button that uses `${chip}`.
function moduleConstants(text) {
  const map = {};
  for (const m of text.matchAll(/const\s+([A-Za-z_$][\w$]*)\s*=\s*'([^'\n]*)'/g)) map[m[1]] = m[2];
  return map;
}
const expand = (windowText, consts) => windowText.replace(/\$\{([A-Za-z_$][\w$]*)\}/g, (all, name) => consts[name] ?? all);

// --- rules ---
const fixedWidth = (text) => [...text.matchAll(/w-\[(\d+)px\]/g)]
  .filter((m) => Number(m[1]) > 320).map((m) => `${m[0]} is over 320px`);
const nowrap = (text) => text.split('\n').flatMap((line, i) => (
  line.includes('whitespace-nowrap') && !line.includes('truncate') ? [`line ${i + 1}: whitespace-nowrap without truncate`] : []));
const hScroll = (text) => (text.includes('overflow-x-auto') ? ['overflow-x-auto'] : []);
const tinyLabel = (text) => [...text.matchAll(/text-\[(?:9|10|11)px\]/g)].map((m) => `${m[0]} label under 12px`);
const hoverOnly = (text) => (/opacity-0[^"'`]*group-hover|group-hover[^"'`]*opacity-0/.test(text) ? ['opacity-0 is revealed by hover only'] : []);
const focusRing = (text) => (/focus(?:-visible)?:outline-none/.test(text) && !/focus-visible:ring/.test(text) ? ['focus outline removed without a ring'] : []);
const darkPresence = (text) => (text.includes('dark:') ? [] : ['no dark: classes']);
// `Link` is react-router's anchor (it renders <a href>), so it is a tap target too.
const TAP_TAGS = ['button', 'a', 'Link'];
const tap = (text) => {
  const consts = moduleConstants(text);
  return tagWindows(text, TAP_TAGS).flatMap((w) => {
    const t = expand(w.text, consts);
    const out = [];
    if (/(?:^|[\s"'`])h-(?:8|9|10)(?:[\s"'`]|$)/.test(t)) out.push(`line ${w.line} <${w.tag}> h-8/9/10`);
    if (!/min-h-\[(?:4[4-9]|[5-9]\d|\d{3,})px\]|\b(?:min-)?h-(?:11|12|14|16|20)\b|\bp-[4-9]\b|\bpy-[4-9]\b/.test(t)) {
      out.push(`line ${w.line} <${w.tag}> no >=44px height indicator`);
    }
    return out;
  });
};
const FORM_TAGS = ['input', 'select', 'textarea'];
const inputFont = (text) => {
  const consts = moduleConstants(text);
  return tagWindows(text, FORM_TAGS).flatMap((w) => {
    const t = expand(w.text, consts);
    const out = [];
    if (/text-(?:xs|sm)\b/.test(t)) out.push(`line ${w.line} <${w.tag}> text under 16px`);
    if (!/text-(?:base|lg|xl)\b|text-\[(?:1[6-9]|[2-9]\d)px\]/.test(t)) out.push(`line ${w.line} <${w.tag}> no explicit >=16px text`);
    if (/type="number"/.test(t) && !/inputMode=/.test(t)) out.push(`line ${w.line} numeric input without inputMode`);
    return out;
  });
};
const singleColumn = (text) => [...text.matchAll(/(?<![\w:[-])grid-cols-([2-9]|1[0-2])\b/g)].map((m) => `${m[0]} has no breakpoint prefix`);

const RULES = {
  'fixed-width': fixedWidth,
  nowrap,
  'h-scroll': hScroll,
  'tiny-label': tinyLabel,
  'hover-only': hoverOnly,
  'focus-ring': focusRing,
  'dark-mode': darkPresence,
  'tap-target': tap,
  'input-font': inputFont,
  'single-column': singleColumn,
};
const audit = (text, ruleIds) => ruleIds.flatMap((id) => RULES[id](text).map((detail) => ({ rule: id, detail })));

// --- structural checks ---
const barStructure = (text) => {
  const out = [];
  if (!text.includes('grid-cols-2') || !text.includes('grid-cols-3')) out.push('bar does not cover the 2-column (page) and 3-column (card) layouts');
  if (/overflow-x-auto|snap-x/.test(text)) out.push('bar scrolls horizontally');
  if (!/role="tablist"/.test(text) || !/role="tab"/.test(text) || !/aria-selected/.test(text)) out.push('missing tablist/tab/aria-selected');
  if (!/min-h-\[44px\]/.test(text)) out.push('pill under 44px');
  if (!/text-xs/.test(text)) out.push('label under 12px');
  if (!/break-words/.test(text)) out.push('label cannot wrap');
  if (!/h-0\.5/.test(text) || !/bg-transparent/.test(text)) out.push('selected state is colour only');
  return out;
};
const sheetStructure = (text) => {
  const out = [];
  if (!/inset-x-0/.test(text) || !/bottom-0/.test(text) || !/rounded-t-\[2rem\]/.test(text)) out.push('not a bottom sheet');
  if (!/max-h-\[90vh\]/.test(text)) out.push('no 90vh fallback');
  if (!/90dvh/.test(text)) out.push('no 90dvh max height');
  if (!/overflow-y-auto/.test(text)) out.push('body does not scroll');
  if (!/overscroll-contain/.test(text)) out.push('no overscroll-contain');
  if (!/env\(safe-area-inset-bottom\)/.test(text)) out.push('no safe-area bottom padding');
  if (!/min-h-\[48px\]/.test(text)) out.push('Challenge button under 48px');
  if (!/role="dialog"/.test(text) || !/aria-modal="true"/.test(text)) out.push('missing dialog ARIA');
  return out;
};

// --- positive control: this bad snippet MUST fail each named rule ---
const CONTROL = [
  '<div className="w-[500px] p-2">',
  '  <span className="text-[10px]">Label</span>',
  '  <button className="h-8 rounded">Go</button>',
  '  <input className="text-sm" />',
  '</div>',
].join('\n');
const controlHits = audit(CONTROL, ['fixed-width', 'tiny-label', 'tap-target', 'input-font']);
for (const id of ['fixed-width', 'tiny-label', 'tap-target', 'input-font']) {
  check('control: ' + id + ' detects the bad snippet', controlHits.some((h) => h.rule === id), JSON.stringify(controlHits));
}

// --- real files ---
const COMMON = ['fixed-width', 'nowrap', 'h-scroll', 'hover-only', 'focus-ring', 'dark-mode', 'tap-target', 'input-font'];
const AUDIT = [
  { file: 'src/components/SocialTabBar.jsx', rules: [...COMMON, 'tiny-label'], structure: barStructure, minW0: true },
  { file: 'src/components/PlayerSheet.jsx', rules: COMMON, structure: sheetStructure, minW0: true },
  { file: 'src/pages/Leaderboard.jsx', rules: COMMON, minW0: true },
  { file: 'src/components/RequestsPanel.jsx', rules: [...COMMON, 'single-column'], minW0: true },
  { file: 'src/components/WalletPanel.jsx', rules: [...COMMON, 'single-column'], minW0: true },
  { file: 'src/components/CosmeticsPanel.jsx', rules: [...COMMON, 'single-column'], minW0: true },
  { file: 'src/components/RivalLoans.jsx', rules: [...COMMON, 'single-column'], minW0: true },
];
for (const cfg of AUDIT) {
  const text = fs.readFileSync(path.join(root, cfg.file), 'utf8');
  const hits = audit(text, cfg.rules);
  check(cfg.file + ': class rules pass', hits.length === 0, hits.map((h) => h.rule + ' ' + h.detail).join('; '));
  if (cfg.structure) {
    const s = cfg.structure(text);
    check(cfg.file + ': structure rules pass', s.length === 0, s.join('; '));
  }
  if (cfg.minW0) check(cfg.file + ': has a min-w-0 text container', text.includes('min-w-0'), '');
}

console.log('LIMITS: class-token checks only; no layout is measured. Real-browser overflow at 320/360/390/412 is UNVERIFIED.');
console.log(failures === 0 ? 'test-social-mobile: ALL PASS' : 'test-social-mobile: ' + failures + ' FAILURE(S)');
process.exit(failures === 0 ? 0 : 1);
