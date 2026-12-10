// Which social-hub tabs appear in the player card (PlayerSheet) and on the
// Leaderboard page. Pure data + pure helpers - no React, no data fetching.
//
// AM decision 1: ONE three-tab set, in this order - Beg for SC, Coins,
// Cosmetics - for the viewer's own card and for another player's card alike.
// Another player's card opens the VIEWER's own panels (they navigate to
// /leaderboard?tab=...), so it shows no data about the viewed player and
// needs no new read or RPC.
//
// The AH2 rule (own card six pills, another card Friends/Rivals/Activity
// shortcuts) is REPLACED by this. Friends, Rivals and Activity leave the bar;
// their panel components and data hooks are kept and listed as unreachable in
// docs/1v1/CLEANUP-PLAN.md.
//
// `key` stays the historical ?tab= id (requests/wallet/cosmetics) so every
// existing link keeps working. ALIASES maps the friendlier names onto them.
export const SOCIAL_TABS = [
  { key: 'requests', label: 'Beg for SC' },
  { key: 'wallet', label: 'Coins' },
  { key: 'cosmetics', label: 'Cosmetics' },
];

export const TAB_ALIASES = { beg: 'requests', coins: 'wallet' };

// Canonical social-tab id for a raw ?tab= value, or null when the value is
// not one of the three (friends/rivals/activity and junk all return null and
// the caller falls back to its page default).
export function resolveSocialTab(raw) {
  if (!raw) return null;
  const key = TAB_ALIASES[raw] || raw;
  return SOCIAL_TABS.some((t) => t.key === key) ? key : null;
}

// Kept as a function of ownership for call-site compatibility: since AM the
// set no longer depends on isOwn, but callers still pass { isOwn }.
export function tabsFor() {
  return SOCIAL_TABS.map((t) => ({ ...t }));
}

export default tabsFor;
