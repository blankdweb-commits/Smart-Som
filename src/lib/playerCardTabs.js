// Which social-hub tabs may appear inside the player card (PlayerSheet).
// Pure function of ownership only - no data fetching here.
//
// Owner (isOwn): all six, in hub order - Friends, Rivals, Requests,
// Activity, Wallet, Cosmetics. Their panels already read the viewer's
// own data on the Leaderboard page; the card bar navigates there.
//
// Another player's card (AH2 decision 3): Friends/Rivals/Activity pills
// only, as shortcuts to the VIEWER's own hub panels (they navigate to
// /leaderboard?tab=... and render the viewer's own lists/feed there).
// They show no data about the viewed player and need no new read/RPC.
// Requests/Wallet/Cosmetics stay owner-only by rule.
const ALL_TABS = [
  { key: 'friends', label: 'Friends' },
  { key: 'rivals', label: 'Rivals' },
  { key: 'requests', label: 'Requests' },
  { key: 'activity', label: 'Activity' },
  { key: 'wallet', label: 'Wallet' },
  { key: 'cosmetics', label: 'Cosmetics' },
];

const OTHER_TABS = ALL_TABS.filter((t) => ['friends', 'rivals', 'activity'].includes(t.key));

export function tabsFor({ isOwn } = {}) {
  return (isOwn ? ALL_TABS : OTHER_TABS).map((t) => ({ ...t }));
}

export default tabsFor;
