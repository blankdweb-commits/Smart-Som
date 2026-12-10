// Offline tests for src/lib/playerCardTabs.js. No network.
// Run: node scripts/dev/test-player-card-tabs.mjs
/* global process, console */
import { tabsFor, resolveSocialTab, SOCIAL_TABS, TAB_ALIASES } from '../../src/lib/playerCardTabs.js';

let failures = 0;
function check(name, ok, detail) {
  console.log((ok ? 'PASS ' : 'FAIL ') + name + (ok ? '' : ' :: ' + detail));
  if (!ok) failures++;
}

// AM decision 1 REPLACES the AH2 expectation (own card six pills, another
// card Friends/Rivals/Activity shortcuts): both cards now get the same three.
const own = tabsFor({ isOwn: true });
const other = tabsFor({ isOwn: false });
check('own card gets three tabs', own.length === 3, 'len=' + own.length);
check(
  'another card gets the same three keys',
  JSON.stringify(other.map((t) => t.key)) === JSON.stringify(own.map((t) => t.key)),
  other.map((t) => t.key).join(',')
);
check(
  'order is Beg for SC, Coins, Cosmetics (keys requests, wallet, cosmetics)',
  JSON.stringify(own.map((t) => t.key)) === JSON.stringify(['requests', 'wallet', 'cosmetics']),
  own.map((t) => t.key).join(',')
);
check(
  'labels are Beg for SC / Coins / Cosmetics',
  JSON.stringify(own.map((t) => t.label)) === JSON.stringify(['Beg for SC', 'Coins', 'Cosmetics']),
  own.map((t) => t.label).join(',')
);
check('no-arg call returns the same three', tabsFor().length === 3, '');
check('explicit isOwn undefined returns the same three', tabsFor({}).length === 3, '');
check('tabsFor returns copies, not the shared array', tabsFor()[0] !== tabsFor()[0], '');
check('SOCIAL_TABS is the one label source', SOCIAL_TABS.length === 3 && own.map((t) => t.label).join('|') === SOCIAL_TABS.map((t) => t.label).join('|'), '');

check('alias beg -> requests', resolveSocialTab('beg') === 'requests', String(resolveSocialTab('beg')));
check('alias coins -> wallet', resolveSocialTab('coins') === 'wallet', String(resolveSocialTab('coins')));
check('canonical requests stays valid', resolveSocialTab('requests') === 'requests', '');
check('canonical wallet stays valid', resolveSocialTab('wallet') === 'wallet', '');
check('canonical cosmetics stays valid', resolveSocialTab('cosmetics') === 'cosmetics', '');
for (const gone of ['friends', 'rivals', 'activity', 'ranking', 'bogus', '']) {
  check('"' + gone + '" is not a social tab', resolveSocialTab(gone) === null, String(resolveSocialTab(gone)));
}
check('null resolves to null', resolveSocialTab(null) === null, '');
check('alias table has exactly beg and coins', JSON.stringify(Object.keys(TAB_ALIASES).sort()) === JSON.stringify(['beg', 'coins']), Object.keys(TAB_ALIASES).join(','));

console.log(failures === 0 ? 'test-player-card-tabs: ALL PASS' : 'test-player-card-tabs: ' + failures + ' FAILURE(S)');
process.exit(failures === 0 ? 0 : 1);
