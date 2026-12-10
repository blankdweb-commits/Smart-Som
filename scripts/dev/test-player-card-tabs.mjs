// Offline tests for src/lib/playerCardTabs.js. No network.
// Run: node scripts/dev/test-player-card-tabs.mjs
/* global process, console */
import { tabsFor, resolveSocialTab, SOCIAL_TABS, CARD_TABS, TAB_ALIASES } from '../../src/lib/playerCardTabs.js';

let failures = 0;
function check(name, ok, detail) {
  console.log((ok ? 'PASS ' : 'FAIL ') + name + (ok ? '' : ' :: ' + detail));
  if (!ok) failures++;
}

// AO follow-up REPLACES the AO3 expectation ("three tabs on both cards"):
// your OWN card has no bar; ANOTHER player's card shows the three panels.
const own = tabsFor({ isOwn: true });
const other = tabsFor({ isOwn: false });
check('own card gets no tabs', own.length === 0, 'len=' + own.length);
check(
  'another card gets the three',
  JSON.stringify(other.map((t) => t.key)) === JSON.stringify(['requests', 'wallet', 'cosmetics']),
  other.map((t) => t.key).join(',')
);
check(
  'card order is Beg for SC, Coins, Cosmetics (requests, wallet, cosmetics)',
  JSON.stringify(other.map((t) => t.key)) === JSON.stringify(['requests', 'wallet', 'cosmetics']),
  other.map((t) => t.key).join(',')
);
check(
  'card labels are Beg for SC / Coins / Cosmetics',
  JSON.stringify(other.map((t) => t.label)) === JSON.stringify(['Beg for SC', 'Coins', 'Cosmetics']),
  other.map((t) => t.label).join(',')
);
check('no-arg call returns the other-player three', tabsFor().length === 3, '');
check('explicit isOwn undefined returns the other-player three', tabsFor({}).length === 3, '');
check('tabsFor returns copies, not the shared array', tabsFor()[0] !== tabsFor()[0], '');
check('CARD_TABS is the card label source', CARD_TABS.length === 3 && other.map((t) => t.label).join('|') === CARD_TABS.map((t) => t.label).join('|'), '');
check('SOCIAL_TABS (page bar) stays Friends, Rivals', JSON.stringify(SOCIAL_TABS.map((t) => t.key)) === JSON.stringify(['friends', 'rivals']), SOCIAL_TABS.map((t) => t.key).join(','));

check('alias beg -> requests', resolveSocialTab('beg') === 'requests', String(resolveSocialTab('beg')));
check('alias coins -> wallet', resolveSocialTab('coins') === 'wallet', String(resolveSocialTab('coins')));
check('page id friends resolves', resolveSocialTab('friends') === 'friends', '');
check('page id rivals resolves', resolveSocialTab('rivals') === 'rivals', '');
check('card id requests resolves', resolveSocialTab('requests') === 'requests', '');
check('card id wallet resolves', resolveSocialTab('wallet') === 'wallet', '');
check('card id cosmetics resolves', resolveSocialTab('cosmetics') === 'cosmetics', '');
for (const gone of ['activity', 'ranking', 'bogus', '']) {
  check('"' + gone + '" is not a social tab', resolveSocialTab(gone) === null, String(resolveSocialTab(gone)));
}
check('null resolves to null', resolveSocialTab(null) === null, '');
check('alias table has exactly beg and coins', JSON.stringify(Object.keys(TAB_ALIASES).sort()) === JSON.stringify(['beg', 'coins']), Object.keys(TAB_ALIASES).join(','));

console.log(failures === 0 ? 'test-player-card-tabs: ALL PASS' : 'test-player-card-tabs: ' + failures + ' FAILURE(S)');
process.exit(failures === 0 ? 0 : 1);
