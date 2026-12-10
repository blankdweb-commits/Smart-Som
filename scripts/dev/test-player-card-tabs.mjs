// Offline tests for src/lib/playerCardTabs.js. No network.
// Run: node scripts/dev/test-player-card-tabs.mjs
/* global process, console */
import { tabsFor, resolveSocialTab, SOCIAL_TABS, HIDDEN_TABS, TAB_ALIASES } from '../../src/lib/playerCardTabs.js';

let failures = 0;
function check(name, ok, detail) {
  console.log((ok ? 'PASS ' : 'FAIL ') + name + (ok ? '' : ' :: ' + detail));
  if (!ok) failures++;
}

// AO decision 1 REPLACES the AM1 expectation (Beg for SC / Coins / Cosmetics):
// both cards now get exactly Friends and Rivals.
const own = tabsFor({ isOwn: true });
const other = tabsFor({ isOwn: false });
check('own card gets two tabs', own.length === 2, 'len=' + own.length);
check(
  'another card gets the same two keys',
  JSON.stringify(other.map((t) => t.key)) === JSON.stringify(own.map((t) => t.key)),
  other.map((t) => t.key).join(',')
);
check(
  'order is Friends, Rivals',
  JSON.stringify(own.map((t) => t.key)) === JSON.stringify(['friends', 'rivals']),
  own.map((t) => t.key).join(',')
);
check(
  'labels are Friends / Rivals',
  JSON.stringify(own.map((t) => t.label)) === JSON.stringify(['Friends', 'Rivals']),
  own.map((t) => t.label).join(',')
);
check('no-arg call returns the same two', tabsFor().length === 2, '');
check('explicit isOwn undefined returns the same two', tabsFor({}).length === 2, '');
check('tabsFor returns copies, not the shared array', tabsFor()[0] !== tabsFor()[0], '');
check('SOCIAL_TABS is the one label source', SOCIAL_TABS.length === 2 && own.map((t) => t.label).join('|') === SOCIAL_TABS.map((t) => t.label).join('|'), '');
check('HIDDEN_TABS keeps the three URL-only panels', JSON.stringify(HIDDEN_TABS.map((t) => t.key)) === JSON.stringify(['requests', 'wallet', 'cosmetics']), HIDDEN_TABS.map((t) => t.key).join(','));

check('alias beg -> requests', resolveSocialTab('beg') === 'requests', String(resolveSocialTab('beg')));
check('alias coins -> wallet', resolveSocialTab('coins') === 'wallet', String(resolveSocialTab('coins')));
check('bar id friends resolves', resolveSocialTab('friends') === 'friends', '');
check('bar id rivals resolves', resolveSocialTab('rivals') === 'rivals', '');
check('hidden id requests resolves', resolveSocialTab('requests') === 'requests', '');
check('hidden id wallet resolves', resolveSocialTab('wallet') === 'wallet', '');
check('hidden id cosmetics resolves', resolveSocialTab('cosmetics') === 'cosmetics', '');
for (const gone of ['activity', 'ranking', 'bogus', '']) {
  check('"' + gone + '" is not a social tab', resolveSocialTab(gone) === null, String(resolveSocialTab(gone)));
}
check('null resolves to null', resolveSocialTab(null) === null, '');
check('alias table has exactly beg and coins', JSON.stringify(Object.keys(TAB_ALIASES).sort()) === JSON.stringify(['beg', 'coins']), Object.keys(TAB_ALIASES).join(','));

console.log(failures === 0 ? 'test-player-card-tabs: ALL PASS' : 'test-player-card-tabs: ' + failures + ' FAILURE(S)');
process.exit(failures === 0 ? 0 : 1);
