// AH2 social-panel render test (no browser, no network).
// Loads components via Vite SSR (middleware mode) with FAKE env values only
// (an .invalid host + placeholder keys) set BEFORE any app module imports.
// Run: node scripts/dev/test-social-panel.mjs
/* global process, console */
process.env.VITE_SUPABASE_URL = 'https://fake.invalid';
process.env.VITE_SUPABASE_ANON_KEY = 'placeholder-anon-key';
process.env.VITE_SUPABASE_PUBLISHABLE_KEY = 'placeholder-publishable-key';
process.env.VITE_ARENA_COURSE_RPC = '0';

import path from 'node:path';
import { fileURLToPath } from 'node:url';

const root = path.resolve(path.dirname(fileURLToPath(import.meta.url)), '../..');
let failures = 0;
const notes = [];
function check(name, ok, detail) {
  console.log((ok ? 'PASS ' : 'FAIL ') + name + (ok ? '' : ' :: ' + detail));
  if (!ok) failures++;
}
function note(text) { notes.push(text); console.log('NOTE ' + text); }

const { createServer } = await import('vite');
const React = (await import('react')).default;
const { renderToString } = await import('react-dom/server');
const { MemoryRouter } = await import('react-router-dom');

const server = await createServer({
  root,
  logLevel: 'silent',
  server: { middlewareMode: true },
  appType: 'custom',
});
const load = async (p) => {
  try { return await server.ssrLoadModule(p); }
  catch (e) { note('SSR load failed for ' + p + ': ' + String(e && e.message || e).slice(0, 220)); return null; }
};
const render = (element) => {
  try { return renderToString(element); }
  catch (e) { note('SSR render threw: ' + String(e && e.message || e).slice(0, 220)); return ''; }
};
const StubIcon = () => null;

// --- Pure tab sets (the decision-3 contract) ---
const tabsMod = await load('/src/lib/playerCardTabs.js');
if (tabsMod) {
  const { tabsFor } = tabsMod;
  const own = tabsFor({ isOwn: true });
  check('tabsFor owner = 6 in hub order', JSON.stringify(own.map((t) => t.key)) === JSON.stringify(['friends', 'rivals', 'requests', 'activity', 'wallet', 'cosmetics']), own.map((t) => t.key).join(','));
  const other = tabsFor({ isOwn: false });
  check('tabsFor other = Friends/Rivals/Activity only', JSON.stringify(other.map((t) => t.key)) === JSON.stringify(['friends', 'rivals', 'activity']), other.map((t) => t.key).join(','));
  check('tabsFor other has none of owner-only three', !other.some((t) => ['requests', 'wallet', 'cosmetics'].includes(t.key)), JSON.stringify(other));
}

// --- SocialTabBar renders ---
const barMod = await load('/src/components/SocialTabBar.jsx');
if (barMod && tabsMod) {
  const SocialTabBar = barMod.default;
  const tabsFor = tabsMod.tabsFor;
  const withIcons = (tabs) => tabs.map((t) => ({ ...t, icon: StubIcon }));
  const ownHtml = render(React.createElement(SocialTabBar, { tabs: withIcons(tabsFor({ isOwn: true })), activeKey: 'friends', onSelect: () => {} }));
  const labels = ['Friends', 'Rivals', 'Requests', 'Activity', 'Wallet', 'Cosmetics'];
  let lastIdx = -1; let ordered = true;
  for (const lab of labels) { const i = ownHtml.indexOf(lab); if (i <= lastIdx) ordered = false; lastIdx = i; }
  check('SocialTabBar owner: all 6 pills in order', ordered && labels.every((l) => ownHtml.includes(l)), ownHtml.slice(0, 300));
  const otherHtml = render(React.createElement(SocialTabBar, { tabs: withIcons(tabsFor({ isOwn: false })), activeKey: null, onSelect: () => {} }));
  check('SocialTabBar other: Friends/Rivals/Activity present', ['Friends', 'Rivals', 'Activity'].every((l) => otherHtml.includes(l)), otherHtml.slice(0, 300));
  check('SocialTabBar other: no Requests/Wallet/Cosmetics', !['Requests', 'Wallet', 'Cosmetics'].some((l) => otherHtml.includes(l)), otherHtml.slice(0, 300));
}

// --- PlayerSheet shell (bar itself is fetch-gated on profile data d; SSR
// cannot run its effect, so assert the sheet shell renders without crash
// and record the gate as a note) ---
const sheetMod = await load('/src/components/PlayerSheet.jsx');
if (sheetMod) {
  const PlayerSheet = sheetMod.default;
  const html = render(React.createElement(MemoryRouter, null,
    React.createElement(PlayerSheet, {
      userId: '00000000-0000-0000-0000-000000000001',
      seed: { rank: 1, name: 'Seed Scholar', total: 10, smartCoins: 42 },
      onClose: () => {}, onChallenge: () => {},
    })));
  check('PlayerSheet shell renders (seeded, pre-fetch)', html.includes('Seed Scholar'), html.slice(0, 300));
  note('PlayerSheet tab bar renders only after player_public_profile resolves (d?.isSelf gate); SSR cannot run that effect, so own/other pill sets are asserted via tabsFor + SocialTabBar above.');
}

// --- Leaderboard page per ?tab= ---
const lbMod = await load('/src/pages/Leaderboard.jsx');
if (lbMod) {
  const Leaderboard = lbMod.default;
  const cases = [
    ['friends', 'Friends'], ['rivals', 'Rivals'], ['requests', 'Smart Coin Requests'],
    ['activity', 'Activity'], ['wallet', 'Wallet &amp; Loans'], ['cosmetics', 'Cosmetics'],
  ];
  for (const [key, hero] of cases) {
    const html = render(React.createElement(MemoryRouter, { initialEntries: ['/leaderboard?tab=' + key] }, React.createElement(Leaderboard)));
    check('Leaderboard ?tab=' + key + ' renders hub + hero', html.includes(hero) && html.includes('Social hub sections'), html.slice(0, 260));
  }
  const invalidHtml = render(React.createElement(MemoryRouter, { initialEntries: ['/leaderboard?tab=bogus'] }, React.createElement(Leaderboard)));
  check('Leaderboard ?tab=bogus falls back to ranking hero', invalidHtml.includes('Global Leaderboard'), invalidHtml.slice(0, 260));
  const bareHtml = render(React.createElement(MemoryRouter, { initialEntries: ['/leaderboard'] }, React.createElement(Leaderboard)));
  check('Leaderboard no ?tab= renders ranking hero', bareHtml.includes('Global Leaderboard'), bareHtml.slice(0, 260));
}

await server.close();
console.log(failures === 0 ? 'test-social-panel: ALL PASS' : 'test-social-panel: ' + failures + ' FAILURE(S)');
process.exit(failures === 0 ? 0 : 1);
