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
check('another player gets no tabs', other.length === 0, 'len=' + other.length);
for (const ownerOnly of ['requests', 'wallet', 'cosmetics']) {
  check('another player never sees ' + ownerOnly, !other.some((t) => t.key === ownerOnly), JSON.stringify(other));
}
check('no-arg call is safe and empty', tabsFor().length === 0, '');
check('explicit isOwn undefined is empty', tabsFor({}).length === 0, '');

console.log(failures === 0 ? 'test-player-card-tabs: ALL PASS' : 'test-player-card-tabs: ' + failures + ' FAILURE(S)');
process.exit(failures === 0 ? 0 : 1);
