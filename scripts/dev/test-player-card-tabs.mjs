// Offline tests for src/lib/playerCardTabs.js (tabsFor). No network.
// Run: node scripts/dev/test-player-card-tabs.mjs
/* global process, console */
import { tabsFor } from '../../src/lib/playerCardTabs.js';

let failures = 0;
function check(name, ok, detail) {
  console.log((ok ? 'PASS ' : 'FAIL ') + name + (ok ? '' : ' :: ' + detail));
  if (!ok) failures++;
}

const own = tabsFor({ isOwn: true });
check('owner gets all six tabs', own.length === 6, 'len=' + own.length);
check(
  'owner order is Friends/Rivals/Requests/Activity/Wallet/Cosmetics',
  JSON.stringify(own.map((t) => t.key)) === JSON.stringify(['friends', 'rivals', 'requests', 'activity', 'wallet', 'cosmetics']),
  own.map((t) => t.key).join(',')
);
check(
  'owner labels are capitalised display names',
  JSON.stringify(own.map((t) => t.label)) === JSON.stringify(['Friends', 'Rivals', 'Requests', 'Activity', 'Wallet', 'Cosmetics']),
  own.map((t) => t.label).join(',')
);

const other = tabsFor({ isOwn: false });
// AH2 decision 3 replaces the AA3 "another player's card shows no tabs"
// expectation: other cards show Friends/Rivals/Activity shortcuts only.
check(
  'another player gets Friends/Rivals/Activity only (AH2)',
  JSON.stringify(other.map((t) => t.key)) === JSON.stringify(['friends', 'rivals', 'activity']),
  other.map((t) => t.key).join(',')
);
for (const ownerOnly of ['requests', 'wallet', 'cosmetics']) {
  check('another player never sees ' + ownerOnly, !other.some((t) => t.key === ownerOnly), JSON.stringify(other));
}
check('no-arg call falls back to the other-player set', tabsFor().length === 3, '');
check('explicit isOwn undefined falls back to the other-player set', tabsFor({}).length === 3, '');

console.log(failures === 0 ? 'test-player-card-tabs: ALL PASS' : 'test-player-card-tabs: ' + failures + ' FAILURE(S)');
process.exit(failures === 0 ? 0 : 1);
