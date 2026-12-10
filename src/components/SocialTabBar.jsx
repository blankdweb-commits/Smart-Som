import React from 'react';

/**
 * SocialTabBar - the social bar shared by the Leaderboard hub
 * (src/pages/Leaderboard.jsx) and the player card (src/components/PlayerSheet.jsx).
 *
 * ONE row of equal columns - TWO on the Leaderboard page (Friends, Rivals),
 * THREE in the player card (Beg for SC, Coins, Cosmetics). It is never a
 * horizontal scroller, so a long label wraps to a second line instead of
 * pushing another pill off-screen. Every pill is at least 44 px high and is the
 * full width of its column, so the whole cell is tappable. The selected state
 * is not colour alone: the active pill also carries an underline marker (and
 * aria-selected for assistive tech).
 *
 * tabs: [{ key, label, icon }] - icon is a lucide component.
 */
const SocialTabBar = ({ tabs, activeKey, onSelect, ariaLabel = 'Social hub sections' }) => {
  // Explicit class names (Tailwind cannot see a template-built class).
  const columns = tabs.length === 2 ? 'grid-cols-2' : 'grid-cols-3';
  return (
    <div role="tablist" aria-label={ariaLabel} className={`mb-4 grid ${columns} gap-1.5`}>
      {tabs.map(({ key, label, icon: Icon }) => {
        const active = key === activeKey;
        return (
          <button
            key={key}
            role="tab"
            type="button"
            aria-selected={active}
            onClick={() => onSelect?.(key)}
            className={`inline-flex min-h-[44px] w-full min-w-0 flex-col items-center justify-center gap-0.5 rounded-2xl px-1.5 py-2 text-center text-xs font-black uppercase leading-tight tracking-wide transition ${
              active
                ? 'bg-polynurse-700 text-white'
                : 'border border-slate-200 bg-white text-slate-500 dark:border-slate-700 dark:bg-slate-800 dark:text-slate-400'
            }`}
          >
            {Icon && <Icon size={13} className="shrink-0" aria-hidden="true" />}
            <span className="min-w-0 max-w-full break-words">{label}</span>
            <span
              aria-hidden="true"
              className={`h-0.5 w-5 rounded-full ${active ? 'bg-white' : 'bg-transparent'}`}
            />
          </button>
        );
      })}
    </div>
  );
};

export default SocialTabBar;
