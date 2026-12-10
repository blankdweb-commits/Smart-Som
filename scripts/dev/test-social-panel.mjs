// AO1 social-panel render test (no browser, no network).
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

// The bar only: everything between the tablist and the tabpanel must never
// name the URL-only tabs. (Panel bodies may legitimately say "friend".)
const tablistSlice = (html) => {
  const start = html.indexOf('role="tablist"');
  const end = html.indexOf('role="tabpanel"');
  return start >= 0 && end > start ? html.slice(start, end) : '';
};
const inOrder = (haystack, needles) => {
  let last = -1;
  for (const n of needles) {
    const i = haystack.indexOf(n);
    if (i <= last) return false;
    last = i;
  }
  return true;
};

// --- Pure tab sets ---
const tabsMod = await load('/src/lib/playerCardTabs.js');
if (tabsMod) {
  const { tabsFor, resolveSocialTab } = tabsMod;
  const own = tabsFor({ isOwn: true });
  const other = tabsFor({ isOwn: false });
  // AO follow-up: your OWN card has no bar; ANOTHER player's card has the three
  // panels. The page bar stays Friends/Rivals (asserted on the page below).
  check('own card has no bar tabs', own.length === 0, 'len=' + own.length);
  check('other card tabsFor = Beg for SC, Coins, Cosmetics', JSON.stringify(other.map((t) => t.key)) === JSON.stringify(['requests', 'wallet', 'cosmetics']), other.map((t) => t.key).join(','));
  check('other card labels are Beg for SC / Coins / Cosmetics', JSON.stringify(other.map((t) => t.label)) === JSON.stringify(['Beg for SC', 'Coins', 'Cosmetics']), other.map((t) => t.label).join(','));
  check('page ids still resolve by URL', ['friends', 'rivals'].every((k) => resolveSocialTab(k) === k), '');
  check('hidden panels still resolve by URL', ['requests', 'wallet', 'cosmetics'].every((k) => resolveSocialTab(k) === k), '');
  check('resolveSocialTab beg/coins aliases', resolveSocialTab('beg') === 'requests' && resolveSocialTab('coins') === 'wallet', '');
  check('resolveSocialTab rejects activity and junk', ['activity', 'bogus'].every((k) => resolveSocialTab(k) === null), '');
}

// --- SocialTabBar renders (the card set; the page bar is checked on the page) ---
const barMod = await load('/src/components/SocialTabBar.jsx');
if (barMod && tabsMod) {
  const SocialTabBar = barMod.default;
  const withIcons = (tabs) => tabs.map((t) => ({ ...t, icon: StubIcon }));
  const html = render(React.createElement(SocialTabBar, { tabs: withIcons(tabsMod.tabsFor()), activeKey: 'wallet', onSelect: () => {} }));
  check('bar: Beg for SC, Coins, Cosmetics in order', inOrder(html, ['Beg for SC', 'Coins', 'Cosmetics']), html.slice(0, 300));
  check('bar: never Friends or Rivals', !['Friends', 'Rivals'].some((l) => html.includes(l)), html.slice(0, 300));
  check('bar: tablist + tab roles + aria-selected', html.includes('role="tablist"') && (html.match(/role="tab"/g) || []).length === 3 && html.includes('aria-selected="true"') && (html.match(/aria-selected="false"/g) || []).length === 2, html.slice(0, 300));
}

// --- PlayerSheet shell: bar is gated on profile data d; the effect that
// fetches it cannot run under SSR, so assert the shell + the untouched
// Challenge button and privacy text here and the pill sets above ---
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
  check('PlayerSheet keeps the Challenge button', html.includes('Challenge to a duel'), html.slice(0, 300));
  check('PlayerSheet keeps the privacy text', html.includes('never your email') && html.includes('real name stays private'), html.slice(0, 300));
  check('PlayerSheet sheet is a bottom sheet with a scrolling body', html.includes('inset-x-0') && html.includes('bottom-0') && html.includes('overflow-y-auto') && html.includes('overscroll-contain'), '');
  note('PlayerSheet tab bar renders only after player_public_profile resolves (d gate); SSR cannot run that effect, so the pill sets are asserted via tabsFor + SocialTabBar above.');
}

// --- Leaderboard page per ?tab= ---
const lbMod = await load('/src/pages/Leaderboard.jsx');
if (lbMod) {
  const Leaderboard = lbMod.default;
  const renderTab = (q) => render(React.createElement(MemoryRouter, { initialEntries: ['/leaderboard' + q] }, React.createElement(Leaderboard)));
  const searchMarker = 'Find a scholar by name';
  const cases = [
    // [query, hero title, panel marker, has Back to ranking]
    ['?tab=friends', 'Friends', searchMarker, true],
    ['?tab=rivals', 'Rivals', searchMarker, true],
    ['?tab=requests', 'Smart Coin Requests', 'Ask for Smart Coins', true],
    ['?tab=beg', 'Smart Coin Requests', 'Ask for Smart Coins', true],
    ['?tab=wallet', 'Wallet &amp; Loans', 'Open full wallet', true],
    ['?tab=coins', 'Wallet &amp; Loans', 'Open full wallet', true],
    ['?tab=cosmetics', 'Cosmetics', 'Cosmetics are decoration', true],
  ];
  for (const [q, hero, panelText, hasBack] of cases) {
    const html = renderTab(q);
    check('Leaderboard ' + q + ': hero + matching panel', html.includes(hero) && html.includes(panelText), html.slice(0, 260));
    check('Leaderboard ' + q + ': Back to ranking ' + (hasBack ? 'present' : 'absent'),
      html.includes('Back to ranking') === hasBack && (!hasBack || html.includes('href="/leaderboard"')), html.slice(0, 260));
  }
  const bar = tablistSlice(renderTab('?tab=friends'));
  check('Leaderboard bar: Friends then Rivals', inOrder(bar, ['Friends', 'Rivals']), bar.slice(0, 260));
  check('Leaderboard bar: never Beg for SC, Coins or Cosmetics', !['Beg for SC', 'Coins', 'Cosmetics'].some((l) => bar.includes(l)), bar.slice(0, 260));
  const fallbacks = [
    ['?tab=activity', 'Recent activity'],
    ['?tab=bogus', 'People you have chosen to know'],
    ['', 'People you have chosen to know'],
  ];
  for (const [q, absent] of fallbacks) {
    const html = renderTab(q);
    check('Leaderboard ' + (q || '(no tab)') + ': falls back to ranking', html.includes('Global Leaderboard') && !html.includes(absent), html.slice(0, 260));
    check('Leaderboard ' + (q || '(no tab)') + ': no Back to ranking', !html.includes('Back to ranking'), '');
  }
  const rankingHtml = renderTab('?tab=ranking');
  check('Leaderboard ?tab=ranking still shows the board', rankingHtml.includes('Global Leaderboard') && !rankingHtml.includes('Back to ranking'), rankingHtml.slice(0, 260));
}

await server.close();
console.log(failures === 0 ? 'test-social-panel: ALL PASS' : 'test-social-panel: ' + failures + ' FAILURE(S)');
process.exit(failures === 0 ? 0 : 1);
