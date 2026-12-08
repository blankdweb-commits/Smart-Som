// Which social-hub tabs may appear inside the player card (PlayerSheet).
// Pure function of ownership only - no data fetching here.
//
// Owner (isOwn): all six, in hub order - Friends, Rivals, Requests,
// Activity, Wallet, Cosmetics. Their panels already read the viewer's
// own data on the Leaderboard page; the card bar navigates there.
//
// Another player's card: NO tabs. Friends/Rivals/Activity panels are
// viewer-scoped page panels (the viewer's own lists/feed), and the
// card's existing safe read (player_public_profile) returns no
// friend/rival/activity-per-player data to render them from - showing
// the pills would need a new RPC/read, so they stay hidden (open
// decision, AA3). Requests/Wallet/Cosmetics are owner-only by rule.
const ALL_TABS = [
  { key: 'friends', label: 'Friends' },
  { key: 'rivals', label: 'Rivals' },
  { key: 'requests', label: 'Requests' },
  { key: 'activity', label: 'Activity' },
  { key: 'wallet', label: 'Wallet' },
  { key: 'cosmetics', label: 'Cosmetics' },
];

export function tabsFor({ isOwn } = {}) {
  return isOwn ? ALL_TABS.map((t) => ({ ...t })) : [];
}

export default tabsFor;
