// Which social-hub tabs appear in the player card (PlayerSheet) and on the
// Leaderboard page. Pure data + pure helpers - no React, no data fetching.
//
// TWO BARS, ONE LABEL SOURCE (owner decision, AO follow-up):
//   - Leaderboard page bar: Friends, Rivals (SOCIAL_TABS).
//   - Player card bar: Beg for SC, Coins, Cosmetics (CARD_TABS) - on the
//     viewer's own card AND on another player's card. Another player's card
//     opens the VIEWER's own panels (it navigates to /leaderboard?tab=...), so
//     it shows no data about the viewed player and needs no new read or RPC.
//
// Every id keeps working in the URL: requests/wallet/cosmetics (plus the
// beg/coins aliases) open their Leaderboard panels even though they are not in
// the page bar, friends/rivals open theirs, and activity or junk falls back to
// the ranking default.
//
// `key` stays the historical ?tab= id so every existing link keeps working.
export const SOCIAL_TABS = [
  { key: 'friends', label: 'Friends' },
  { key: 'rivals', label: 'Rivals' },
];

export const CARD_TABS = [
  { key: 'requests', label: 'Beg for SC' },
  { key: 'wallet', label: 'Coins' },
  { key: 'cosmetics', label: 'Cosmetics' },
];

export const TAB_ALIASES = { beg: 'requests', coins: 'wallet' };

const RESOLVABLE = [...SOCIAL_TABS, ...CARD_TABS];

// Canonical tab id for a raw ?tab= value, or null when the value is not one
// (activity and junk return null and the caller falls back to its default).
export function resolveSocialTab(raw) {
  if (!raw) return null;
  const key = TAB_ALIASES[raw] || raw;
  return RESOLVABLE.some((t) => t.key === key) ? key : null;
}

// The player card's bar. Kept as a function of ownership for call-site
// compatibility: the set does not depend on isOwn, but callers pass { isOwn }.
export function tabsFor() {
  return CARD_TABS.map((t) => ({ ...t }));
}

export default tabsFor;
