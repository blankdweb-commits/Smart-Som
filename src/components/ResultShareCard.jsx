// ResultShareCard — the "screenshot" that gets shared.
//
// A dedicated, fixed-aspect (4:5 portrait, 1080x1350 at capture scale)
// card instead of a raw html2canvas grab of the live result page: the live
// DOM varies (long review lists, animations, Tailwind v4 oklch colours that
// html2canvas 1.4 cannot parse), while this card is deterministic, branded
// and exactly the size Instagram/WhatsApp stories and posts expect.
//
// INLINE HEX STYLES ONLY — no Tailwind classes on the captured node.
//
// card = {
//   badge:    string,                 // e.g. "1V1 ARENA RESULT"
//   title:    string,                 // e.g. "VICTORY", "SESSION COMPLETE"
//   subtitle: string,                 // one-line summary under the title
//   bigScore: string | null,          // quiz: "18/20"
//   players:  [{ name, score, highlight }] | null,   // arena head-to-head
//   stats:    [{ label, value }],     // accuracy, correct, SC, streak...
// }
import React from 'react';

const FONT = "'Segoe UI', system-ui, -apple-system, Arial, sans-serif";

const styles = {
  // Type/spacing budget: at the ~300px preview width the card is ~375px
  // tall (4:5); paddings + brand + badge + title + subtitle + players +
  // stats + footer must fit inside that or the stats row clips (overflow
  // hidden). Keep sizes tight — capture scale (x3.6) restores legibility.
  card: {
    boxSizing: 'border-box',
    width: '100%',
    aspectRatio: '4 / 5',
    padding: '24px 24px 18px',
    display: 'flex',
    flexDirection: 'column',
    alignItems: 'center',
    textAlign: 'center',
    color: '#ffffff',
    fontFamily: FONT,
    background: 'linear-gradient(165deg, #2b0035 0%, #800080 52%, #160a2e 100%)',
    borderRadius: 18,
    overflow: 'hidden',
  },
  brandRow: {
    display: 'flex',
    alignItems: 'center',
    gap: 7,
    fontSize: 11,
    fontWeight: 800,
    letterSpacing: '0.22em',
    color: '#f0c9f0',
    textTransform: 'uppercase',
  },
  mark: {
    width: 22,
    height: 22,
    borderRadius: 7,
    background: '#ffffff',
    color: '#800080',
    display: 'flex',
    alignItems: 'center',
    justifyContent: 'center',
    fontSize: 12,
    fontWeight: 900,
    lineHeight: 1,
  },
  badge: {
    marginTop: 12,
    padding: '4px 12px',
    borderRadius: 999,
    border: '1.5px solid rgba(255,255,255,0.55)',
    fontSize: 11,
    fontWeight: 800,
    letterSpacing: '0.18em',
    textTransform: 'uppercase',
    color: '#ffffff',
  },
  title: {
    margin: '12px 0 0',
    fontSize: 34,
    lineHeight: 1.05,
    fontWeight: 900,
    letterSpacing: '0.03em',
    textTransform: 'uppercase',
  },
  subtitle: {
    margin: '8px 8px 0',
    fontSize: 15,
    lineHeight: 1.35,
    fontWeight: 600,
    color: '#f3d9f3',
  },
  bigScore: {
    marginTop: 20,
    fontSize: 64,
    lineHeight: 1,
    fontWeight: 900,
  },
  bigScoreLabel: {
    marginTop: 6,
    fontSize: 12,
    fontWeight: 800,
    letterSpacing: '0.24em',
    textTransform: 'uppercase',
    color: '#f0c9f0',
  },
  versus: {
    marginTop: 18,
    width: '100%',
    display: 'flex',
    gap: 10,
  },
  player: {
    flex: 1,
    boxSizing: 'border-box',
    padding: '12px 8px 10px',
    borderRadius: 16,
    background: 'rgba(255,255,255,0.10)',
    border: '1.5px solid rgba(255,255,255,0.28)',
  },
  playerWin: {
    background: 'rgba(255,255,255,0.96)',
    color: '#2b0035',
    border: '1.5px solid #ffffff',
  },
  playerName: {
    fontSize: 13,
    fontWeight: 800,
    lineHeight: 1.35,
    whiteSpace: 'nowrap',
    overflow: 'hidden',
    textOverflow: 'ellipsis',
  },
  playerScore: {
    marginTop: 2,
    fontSize: 34,
    lineHeight: 1.1,
    fontWeight: 900,
  },
  playerTag: {
    fontSize: 10,
    fontWeight: 800,
    letterSpacing: '0.18em',
    textTransform: 'uppercase',
    opacity: 0.85,
  },
  stats: {
    marginTop: 14,
    width: '100%',
    display: 'flex',
    flexWrap: 'wrap',
    gap: 8,
    justifyContent: 'center',
  },
  stat: {
    minWidth: 0,
    flex: '1 1 0',
    boxSizing: 'border-box',
    padding: '8px 4px',
    borderRadius: 12,
    background: 'rgba(0,0,0,0.22)',
    border: '1px solid rgba(255,255,255,0.20)',
  },
  statValue: {
    fontSize: 17,
    fontWeight: 900,
    lineHeight: 1.25,
    whiteSpace: 'nowrap',
    overflow: 'hidden',
    textOverflow: 'ellipsis',
  },
  statLabel: {
    fontSize: 9,
    fontWeight: 800,
    lineHeight: 1.3,
    letterSpacing: '0.16em',
    textTransform: 'uppercase',
    color: '#e8bce8',
  },
  spacer: { flex: 1 },
  footer: {
    fontSize: 13,
    fontWeight: 800,
    lineHeight: 1.3,
    letterSpacing: '0.08em',
    color: '#ffffff',
  },
  footerSub: {
    marginTop: 2,
    fontSize: 10,
    fontWeight: 600,
    lineHeight: 1.3,
    letterSpacing: '0.14em',
    textTransform: 'uppercase',
    color: '#e8bce8',
  },
};

export default function ResultShareCard({ card }) {
  if (!card) return null;
  const players = Array.isArray(card.players) ? card.players.filter(Boolean) : [];
  const stats = Array.isArray(card.stats) ? card.stats.filter((s) => s && s.label && s.value != null && s.value !== '') : [];

  return (
    <div style={styles.card} data-testid="result-share-card">
      <div style={styles.brandRow}>
        <span style={styles.mark}>P</span>
        <span>PolyNurse</span>
      </div>

      {card.badge ? <div style={styles.badge}>{card.badge}</div> : null}
      {card.title ? <h3 style={styles.title}>{card.title}</h3> : null}
      {card.subtitle ? <p style={styles.subtitle}>{card.subtitle}</p> : null}

      {card.bigScore ? (
        <>
          <div style={styles.bigScore}>{card.bigScore}</div>
          <div style={styles.bigScoreLabel}>{card.bigScoreLabel || 'Final score'}</div>
        </>
      ) : null}

      {players.length === 2 ? (
        <div style={styles.versus}>
          {players.map((p, i) => (
            <div
              key={i}
              style={{ ...styles.player, ...(p.highlight ? styles.playerWin : null) }}
            >
              <div style={styles.playerName}>{p.name || (i === 0 ? 'You' : 'Opponent')}</div>
              <div style={styles.playerScore}>{p.score ?? '—'}</div>
              <div style={styles.playerTag}>{p.highlight ? 'Winner' : 'Points'}</div>
            </div>
          ))}
        </div>
      ) : null}

      {stats.length ? (
        <div style={styles.stats}>
          {stats.map((s, i) => (
            <div key={s.label + i} style={styles.stat}>
              <div style={styles.statValue}>{s.value}</div>
              <div style={styles.statLabel}>{s.label}</div>
            </div>
          ))}
        </div>
      ) : null}

      <div style={styles.spacer} />
      <div style={styles.footer}>polynurse.com.ng</div>
      <div style={styles.footerSub}>Apex Scholars</div>
    </div>
  );
}
