import React, { useCallback, useEffect, useMemo, useState } from 'react';
import { Link, useNavigate, useSearchParams } from 'react-router-dom';
import { useAppContext } from '../context/AppContext';
import { usePlayerSheet } from '../hooks/usePlayerSheet';
import { ArrowLeft, Swords, Trophy, Coins, Crown, Wallet, Users } from '../components/Icons';
import BrandLogo from '../components/BrandLogo';
import RankingBoard, { PAGE_SIZE as RANKING_PAGE_SIZE } from '../components/RankingBoard';
import SocialTabBar from '../components/SocialTabBar';
import SocialPanel from '../components/SocialPanel';
import ActivityPanel from '../components/ActivityPanel';
import CosmeticsPanel from '../components/CosmeticsPanel';
import RequestsPanel from '../components/RequestsPanel';
import WalletPanel from '../components/WalletPanel';
import { SOCIAL_TABS, resolveSocialTab } from '../lib/playerCardTabs';
import { BLOCKED_COPY } from '../data/challengeCopy';

/**
 * Leaderboard — the social hub.
 *
 * This used to be a bare ranking table. It is now the single surface for
 * "who else is on here": the ranking you had, plus the people you chose to
 * know, plus what they have done, plus what you have bought.
 *
 * THE TAB IS IN THE URL (`?tab=`), not in local state, for one concrete
 * reason: /rivals has to keep working. It is a long-standing route in the
 * sidebar and in players' muscle memory, and pages/Rivals.jsx now redirects
 * here. A redirect can only land on a tab if the tab is addressable.
 *
 * `sendChallenge` lives HERE, not in a panel, because three panels can raise a
 * challenge (the board, a friend card, a rival card) and they must all obey
 * the same rule: one in flight at a time, and the same refusal copy. Two
 * independent implementations is how you get two different bugs.
 */
const TAB_ICONS = { friends: Users, rivals: Swords };
// AO decision 1: the pill bar carries exactly Friends and Rivals, one row of
// two equal columns. Beg for SC (requests), Coins (wallet) and Cosmetics stay
// reachable by URL only (AO decision 2). Ranking is NOT in the bar - it is the
// page default when no ?tab= is set (and ?tab=ranking stays valid). Labels
// live in src/lib/playerCardTabs.js so this page and the player card cannot drift.
const TAB_ITEMS = SOCIAL_TABS.map((t) => ({ ...t, icon: TAB_ICONS[t.key] }));
const DEFAULT_TAB = 'ranking';

const HERO = {
  ranking: {
    title: 'Global Leaderboard',
    sub: 'Position by coins, duels and performance · tap anyone to see their profile',
  },
  friends: {
    title: 'Friends',
    sub: 'People you have chosen to know · challenge anyone straight from here',
  },
  rivals: {
    title: 'Rivals',
    sub: 'The ones you mean to beat · a challenge moves no coins until it is accepted',
  },
  requests: {
    title: 'Smart Coin Requests',
    sub: 'Ask someone you know for 1-10 SC · nothing moves until they accept',
  },
  activity: {
    title: 'Activity',
    sub: 'Quizzes, duels, streaks and rank climbs from your scholars',
  },
  wallet: {
    title: 'Wallet & Loans',
    sub: 'Your Smart Coins · server-owned transfers, World Bank and scholar loans',
  },
  cosmetics: {
    title: 'Cosmetics',
    sub: 'Earned with Smart Coins · profile decoration only, never a gameplay edge',
  },
};

const Leaderboard = () => {
  const navigate = useNavigate();
  const { session, arenaChallengeTargets } = useAppContext();
  const [params, setParams] = useSearchParams();

  const myId = session?.user?.id || null;
  // Decision 5: requests/wallet/cosmetics keep working, beg/coins are aliases,
  // everything else (friends, rivals, activity, junk) falls back to ranking.
  const rawTab = params.get('tab');
  const socialTab = resolveSocialTab(rawTab);
  const tab = rawTab === DEFAULT_TAB ? DEFAULT_TAB : socialTab || DEFAULT_TAB;

  const [challengeBusy] = useState(null);
  const [notice, setNotice] = useState(null);

  // ---- challenge eligibility + the stake the arena is actually running ----
  //
  // These live in the SHELL, not in RankingBoard, for one reason: the stake.
  //
  // `arena_challenge_targets` is the single source of truth for "who can be
  // challenged" AND "what it costs". It used to be fetched inside
  // RankingBoard, which threw away the top-level `stake` and kept only the
  // per-player map - so the shell had to hardcode 2 while the server was
  // advertising min(stakes) = 1 (fixed by migration-v93, which reads
  // stake_fixed). Two numbers, one of them wrong, and the affordability check
  // on the server used the wrong one.
  //
  // One fetch, one stake, and the number the row promises is the number that
  // gets escrowed.
  const [targets, setTargets] = useState({});
  const [callerBlocked, setCallerBlocked] = useState(null);
  const [stake, setStake] = useState(2);

  useEffect(() => {
    let live = true;
    (async () => {
      const res = await arenaChallengeTargets({ limit: RANKING_PAGE_SIZE, offset: 0 });
      if (!live || !res) return;
      const map = {};
      for (const p of res.players) map[p.userId] = p;
      setTargets(map);
      setCallerBlocked(res.callerBlocked || res.callerReason || null);
      setStake(Number(res.stake) || 2);
    })();
    return () => { live = false; };
  }, [arenaChallengeTargets]);

  const profile = usePlayerSheet({
    onChallenge: (t) => t?.userId && sendChallenge(t),
    challengeBusy,
  });

  const setTab = useCallback((key) => {
    if (key === 'ranking') setParams({}, { replace: true });
    else setParams({ tab: key }, { replace: true });
  }, [setParams]);

  // Leaderboard sends the player to the Arena course picker first. The challenger
  // must pick the course, then Rumble sends the invite with p_course so both
  // players are locked to the same server-owned course.
  const sendChallenge = useCallback((target) => {
    const userId = target?.userId ?? target?.user_id ?? null;
    if (!userId) return;
    const name = target.displayName || target.name || 'that scholar';
    setNotice(`Pick a course to challenge ${name}.`);
    navigate(`/rumble?challenge=${encodeURIComponent(userId)}&name=${encodeURIComponent(name)}`);
  }, [navigate]);

  const hero = HERO[tab];
  const walletView = params.get('view') === 'loans' ? 'loans' : 'wallet';

  const panel = useMemo(() => {
    // AO decision 2: the activity case below is UNREACHABLE from the bar and
    // the URL now (activity falls back to ranking). It is kept on purpose,
    // with its panel and data hook, and listed in docs/1v1/CLEANUP-PLAN.md.
    // The requests/wallet/cosmetics cases stay reachable by URL only.
    switch (tab) {
      case 'friends':
        return <SocialPanel relType="friend" stake={stake} onOpenProfile={profile.open} onChallenge={sendChallenge} challengeBusy={challengeBusy} />;
      case 'rivals':
        return <SocialPanel relType="rival" stake={stake} onOpenProfile={profile.open} onChallenge={sendChallenge} challengeBusy={challengeBusy} />;
      case 'requests':
        return <RequestsPanel onOpenProfile={profile.open} />;
      case 'activity':
        return <ActivityPanel onOpenProfile={profile.open} />;
      case 'wallet':
        return <WalletPanel key={walletView} initialView={walletView} />;
      case 'cosmetics':
        return <CosmeticsPanel />;
      default:
        return (
          <RankingBoard
            myId={myId}
            targets={targets}
            callerBlocked={callerBlocked}
            stake={stake}
            onOpenProfile={profile.open}
            onChallenge={sendChallenge}
            challengeBusy={challengeBusy}
          />
        );
    }
  }, [tab, profile, sendChallenge, challengeBusy, myId, targets, callerBlocked, stake, walletView]);

  return (
    <div className="max-w-3xl mx-auto px-4 py-6">
      <div className="flex items-center justify-between mb-6">
        <button
          onClick={() => navigate('/dashboard')}
          className="flex min-h-[44px] items-center gap-2 text-slate-500 dark:text-slate-400 hover:text-polynurse-700 dark:hover:text-polynurse-300 font-bold text-sm transition"
        >
          <ArrowLeft size={18} /> Back
        </button>
      </div>

      <div className="bg-polynurse-700 rounded-[2.5rem] p-8 text-white shadow-xl relative overflow-hidden mb-4">
        <div className="absolute top-0 right-0 p-8 opacity-10">
          <Trophy size={120} />
        </div>
        <h1 className="text-2xl font-black uppercase tracking-tight relative z-10">{hero.title}</h1>
        <p className="text-xs uppercase font-black text-white/70 tracking-widest relative z-10 mt-1">
          {hero.sub}
        </p>
      </div>

      <SocialTabBar
        tabs={TAB_ITEMS}
        activeKey={socialTab}
        // AN decision 5: tapping the ACTIVE tab again goes back to ranking.
        onSelect={(key) => setTab(key === socialTab ? DEFAULT_TAB : key)}
        ariaLabel="Social hub sections"
      />

      {notice && (
        <div role="status" className="mb-4 flex items-center gap-2 bg-polynurse-50 dark:bg-slate-800/60 text-polynurse-800 dark:text-polynurse-200 text-sm font-bold rounded-2xl px-4 py-3">
          <Swords size={15} className="shrink-0" />
          <span className="min-w-0 flex-1 break-words">{notice}</span>
          <button onClick={() => setNotice(null)} className="inline-flex min-h-[44px] shrink-0 items-center underline">Dismiss</button>
        </div>
      )}

      {/* AN decision 5: with a social tab open there was no visible way back
          to the ranking board (the top Back leaves the page entirely). This is
          the panel-header control; the same happens by tapping the active tab. */}
      {tab !== DEFAULT_TAB && (
        <div className="mb-3">
          <Link
            to="/leaderboard"
            className="inline-flex min-h-[44px] items-center gap-2 rounded-full border border-slate-200 dark:border-slate-700 bg-white dark:bg-slate-800 px-4 text-xs font-black uppercase tracking-widest text-slate-500 dark:text-slate-400 transition hover:border-polynurse-300"
          >
            <ArrowLeft size={14} /> Back to ranking
          </Link>
        </div>
      )}

      <div role="tabpanel">{panel}</div>

      <div className="mt-8 flex justify-center">
        <BrandLogo variant="mark" size="md" />
      </div>

      {/* The profile sheet, mounted once for every tab. */}
      {profile.sheet}
    </div>
  );
};

export default Leaderboard;
