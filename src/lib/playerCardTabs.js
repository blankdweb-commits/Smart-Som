// Which social-hub tabs appear in the player card (PlayerSheet) and on the
// Leaderboard page. Pure data + pure helpers - no React, no data fetching.
//
// AO decision 1: the BAR is exactly two tabs, in this order - Friends, Rivals.
// The same two appear on the viewer's own card and on another player's card
// (AO decision 3). Another player's card opens the VIEWER's own panels (it
// navigates to /leaderboard?tab=...), so it shows no data about the viewed
// player and needs no new read or RPC.
//
// AO decision 2: the Beg for SC (Requests), Coins (Wallet) and Cosmetics
// panels stay in the code and stay reachable by URL only. They are not in the
// bar, but ?tab=requests, wallet, cosmetics, beg and coins still open them.
// `activity` and any unknown value fall back to the ranking default.
//
// `key` stays the historical ?tab= id so every existing link keeps working.
// ALIASES maps the friendlier names onto them.
export const SOCIAL_TABS = [
  { key: 'friends', label: 'Friends' },
  { key: 'rivals', label: 'Rivals' },
];

// URL-only tabs (kept, not in the bar).
export const HIDDEN_TABS = [
  { key: 'requests', label: 'Beg for SC' },
  { key: 'wallet', label: 'Coins' },
  { key: 'cosmetics', label: 'Cosmetics' },
];

export const TAB_ALIASES = { beg: 'requests', coins: 'wallet' };

const RESOLVABLE = [...SOCIAL_TABS, ...HIDDEN_TABS];

// Canonical tab id for a raw ?tab= value, or null when the value is not one
// (activity and junk return null and the caller falls back to its default).
export function resolveSocialTab(raw) {
  if (!raw) return null;
  const key = TAB_ALIASES[raw] || raw;
  return RESOLVABLE.some((t) => t.key === key) ? key : null;
}

// Kept as a function of ownership for call-site compatibility: since AO the
// set no longer depends on isOwn, but callers still pass { isOwn }.
export function tabsFor() {
  return SOCIAL_TABS.map((t) => ({ ...t }));
}

export default tabsFor;
