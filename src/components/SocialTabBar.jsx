import React from 'react';

/**
 * SocialTabBar - the horizontally scrollable pill tab bar shared by the
 * Leaderboard hub (src/pages/Leaderboard.jsx) and the player card
 * (src/components/PlayerSheet.jsx). Extracted from the Leaderboard page
 * inline markup for AA3 so the card reuses the exact same bar instead of
 * duplicating it. Scrolls horizontally on a 360px screen rather than
 * wrapping into two rows (which would push panel content down on every
 * tab change); overflow stays inside this container (no page-level
 * horizontal scroll).
 *
 * tabs: [{ key, label, icon }] - icon is a lucide component.
 */
const SocialTabBar = ({ tabs, activeKey, onSelect, ariaLabel = 'Social hub sections' }) => (
  <div
    role="tablist"
    aria-label={ariaLabel}
    className="flex gap-1.5 overflow-x-auto pb-2 mb-4 -mx-1 px-1 snap-x"
  >
    {/* ESLint 9.39's no-unused-vars does not count `<Icon />` as a use of
        the destructured name, so it reports `Icon` unused at the
        destructuring site. Same suppression the Leaderboard page used. */}
    {/* eslint-disable-next-line no-unused-vars */}
    {tabs.map(({ key, label, icon: Icon }) => {
      const active = key === activeKey;
      return (
        <button
          key={key}
          role="tab"
          type="button"
          aria-selected={active}
          onClick={() => onSelect?.(key)}
          className={`shrink-0 snap-start inline-flex items-center gap-1.5 rounded-full px-3.5 py-2 text-[10px] font-black uppercase tracking-widest transition ${
            active
              ? 'bg-polynurse-700 text-white'
              : 'bg-white dark:bg-slate-800 text-slate-500 dark:text-slate-400 border border-slate-200 dark:border-slate-700'
          }`}
        >
          <Icon size={13} /> {label}
        </button>
      );
    })}
  </div>
);

export default SocialTabBar;
