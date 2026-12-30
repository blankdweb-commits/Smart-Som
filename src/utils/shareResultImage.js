// shareResultImage — render a result card to a PNG and share it.
//
// The PNG is painted directly with Canvas 2D (1080x1350, 4:5 portrait)
// from the same card data the on-screen preview (<ResultShareCard>) shows.
// Deliberately NOT html2canvas: it clips glyphs when line-heights are tight
// and cannot parse Tailwind v4 oklch() colours — a hand-painted card has
// neither failure mode and is pixel-deterministic across browsers.
//
// Reality check per platform (verified behaviour, not wishful):
//   * WhatsApp / Facebook web share URLs carry TEXT/LINK only — a page cannot
//     attach an image blob through a URL. The accurate web path is therefore:
//     save the PNG, then open the app/site with the result text prefilled.
//   * Snapchat and Instagram expose NO web share URL at all.
//   * The only way to hand the actual image to those apps from a browser is
//     the Web Share API with files (`navigator.share({ files })`, mobile
//     Chrome/Safari), whose sheet lists WhatsApp/Snapchat/Facebook/Instagram.
//
// So every platform button tries the native file share first. When the
// browser cannot share files back, it falls back to: download the PNG +
// open the platform with the caption. `window.open` is called SYNCHRONOUSLY
// inside the click (before the async paint) so popup blockers that require
// a user gesture do not swallow the tab; its location is set afterwards.

export const SHARE_CARD_WIDTH = 1080;
export const SHARE_CARD_HEIGHT = 1350;

const FONT_STACK = "'Segoe UI', system-ui, -apple-system, Arial, sans-serif";

function roundRectPath(ctx, x, y, w, h, r) {
  const rad = Math.min(r, w / 2, h / 2);
  ctx.beginPath();
  ctx.moveTo(x + rad, y);
  ctx.lineTo(x + w - rad, y);
  ctx.arcTo(x + w, y, x + w, y + rad, rad);
  ctx.lineTo(x + w, y + h - rad);
  ctx.arcTo(x + w, y + h, x + w - rad, y + h, rad);
  ctx.lineTo(x + rad, y + h);
  ctx.arcTo(x, y + h, x, y + h - rad, rad);
  ctx.lineTo(x, y + rad);
  ctx.arcTo(x, y, x + rad, y, rad);
  ctx.closePath();
}

// Shrink-then-ellipsis so text always fits maxWidth at the base font size.
function fitFont(ctx, text, baseSize, weight, maxWidth) {
  let size = baseSize;
  ctx.font = `${weight} ${size}px ${FONT_STACK}`;
  while (ctx.measureText(text).width > maxWidth && size > 12) {
    size -= 2;
    ctx.font = `${weight} ${size}px ${FONT_STACK}`;
  }
  let out = text;
  if (ctx.measureText(out).width > maxWidth) {
    while (out.length > 1 && ctx.measureText(out + '…').width > maxWidth) out = out.slice(0, -1);
    out += '…';
  }
  return size;
}

function setLetterSpacing(ctx, value) {
  try {
    if ('letterSpacing' in ctx) ctx.letterSpacing = value;
  } catch { /* older engines: draw unspaced */ }
}

function wrapLines(ctx, text, maxWidth, maxLines = 2) {
  const words = String(text).split(/\s+/).filter(Boolean);
  const lines = [];
  let line = '';
  for (const word of words) {
    const trial = line ? `${line} ${word}` : word;
    if (ctx.measureText(trial).width <= maxWidth || !line) {
      line = trial;
    } else {
      lines.push(line);
      line = word;
      if (lines.length >= maxLines) break;
    }
  }
  if (line && lines.length < maxLines) lines.push(line);
  if (lines.length === maxLines && words.join(' ').length > lines.join(' ').length) {
    let last = lines[maxLines - 1];
    while (last.length > 1 && ctx.measureText(last + '…').width > maxWidth) last = last.slice(0, -1);
    lines[maxLines - 1] = last + '…';
  }
  return lines;
}

// Paint the share card. `card` is the ResultShareCard data object:
// { badge, title, subtitle, bigScore, bigScoreLabel, players[], stats[] }.
export function paintResultCard(canvas, card) {
  const W = SHARE_CARD_WIDTH;
  const H = SHARE_CARD_HEIGHT;
  canvas.width = W;
  canvas.height = H;
  const ctx = canvas.getContext('2d');
  const cx = W / 2;

  // Background: diagonal brand gradient, rounded corners.
  const grad = ctx.createLinearGradient(0, 0, W * 0.82, H);
  grad.addColorStop(0, '#2b0035');
  grad.addColorStop(0.52, '#800080');
  grad.addColorStop(1, '#160a2e');
  roundRectPath(ctx, 0, 0, W, H, 48);
  ctx.fillStyle = grad;
  ctx.fill();

  ctx.save();
  roundRectPath(ctx, 0, 0, W, H, 48);
  ctx.clip();
  ctx.textAlign = 'center';
  ctx.textBaseline = 'middle';

  let y = 66;

  // Brand row: P mark + POLYNURSE
  const brandText = 'POLYNURSE';
  setLetterSpacing(ctx, '10px');
  ctx.font = `800 34px ${FONT_STACK}`;
  const brandW = ctx.measureText(brandText).width;
  const markSize = 62;
  const rowW = markSize + 18 + brandW;
  roundRectPath(ctx, cx - rowW / 2, y, markSize, markSize, 20);
  ctx.fillStyle = '#ffffff';
  ctx.fill();
  ctx.fillStyle = '#800080';
  ctx.font = `900 38px ${FONT_STACK}`;
  ctx.fillText('P', cx - rowW / 2 + markSize / 2, y + markSize / 2 + 3);
  ctx.fillStyle = '#f0c9f0';
  ctx.font = `800 34px ${FONT_STACK}`;
  ctx.textAlign = 'left';
  ctx.fillText(brandText, cx - rowW / 2 + markSize + 18, y + markSize / 2 + 2);
  ctx.textAlign = 'center';
  setLetterSpacing(ctx, '0px');
  y += markSize;

  // Badge pill
  if (card.badge) {
    setLetterSpacing(ctx, '4px');
    fitFont(ctx, String(card.badge).toUpperCase(), 30, 800, W - 260);
    const bw = ctx.measureText(String(card.badge).toUpperCase()).width + 64;
    y += 34;
    roundRectPath(ctx, cx - bw / 2, y, bw, 56, 28);
    ctx.strokeStyle = 'rgba(255,255,255,0.55)';
    ctx.lineWidth = 3;
    ctx.stroke();
    ctx.fillStyle = '#ffffff';
    ctx.fillText(String(card.badge).toUpperCase(), cx, y + 30);
    setLetterSpacing(ctx, '0px');
    y += 56;
  }

  // Title
  if (card.title) {
    y += 40;
    fitFont(ctx, String(card.title).toUpperCase(), 96, 900, W - 140);
    ctx.fillStyle = '#ffffff';
    ctx.fillText(String(card.title).toUpperCase(), cx, y + 52);
    y += 104;
  }

  // Subtitle (wrapped, max 2 lines)
  if (card.subtitle) {
    y += 22;
    ctx.font = `600 44px ${FONT_STACK}`;
    const lines = wrapLines(ctx, String(card.subtitle), W - 160, 2);
    ctx.fillStyle = '#f3d9f3';
    lines.forEach((line, i) => ctx.fillText(line, cx, y + 28 + i * 56));
    y += lines.length * 56;
  }

  const players = Array.isArray(card.players) ? card.players.filter(Boolean) : [];
  const hasPlayers = players.length === 2;

  // Quiz big score
  if (card.bigScore) {
    y += hasPlayers ? 30 : 84;
    fitFont(ctx, String(card.bigScore), 188, 900, W - 140);
    ctx.fillStyle = '#ffffff';
    ctx.fillText(String(card.bigScore), cx, y + 96);
    y += 192;
    if (card.bigScoreLabel) {
      setLetterSpacing(ctx, '6px');
      fitFont(ctx, String(card.bigScoreLabel).toUpperCase(), 32, 800, W - 200);
      ctx.fillStyle = '#f0c9f0';
      ctx.fillText(String(card.bigScoreLabel).toUpperCase(), cx, y + 24);
      setLetterSpacing(ctx, '0px');
      y += 52;
    }
  }

  // Head-to-head player boxes
  if (hasPlayers) {
    y += 44;
    const boxH = 262;
    const gap = 28;
    const boxW = (W - 120 - gap) / 2;
    players.forEach((p, i) => {
      const x = 60 + i * (boxW + gap);
      const win = !!p.highlight;
      roundRectPath(ctx, x, y, boxW, boxH, 36);
      if (win) {
        ctx.fillStyle = 'rgba(255,255,255,0.96)';
        ctx.fill();
      } else {
        ctx.fillStyle = 'rgba(255,255,255,0.10)';
        ctx.fill();
        ctx.strokeStyle = 'rgba(255,255,255,0.28)';
        ctx.lineWidth = 3;
        ctx.stroke();
      }
      const nameColor = win ? '#2b0035' : '#ffffff';
      const subColor = win ? 'rgba(43,0,53,0.72)' : 'rgba(255,255,255,0.85)';
      fitFont(ctx, String(p.name || (i === 0 ? 'You' : 'Opponent')), 42, 800, boxW - 40);
      ctx.fillStyle = nameColor;
      ctx.fillText(String(p.name || (i === 0 ? 'You' : 'Opponent')), x + boxW / 2, y + 54);
      fitFont(ctx, p.score == null ? '—' : String(p.score), 110, 900, boxW - 40);
      ctx.fillText(p.score == null ? '—' : String(p.score), x + boxW / 2, y + 152);
      setLetterSpacing(ctx, '5px');
      fitFont(ctx, win ? 'WINNER' : 'POINTS', 29, 800, boxW - 40);
      ctx.fillStyle = subColor;
      ctx.fillText(win ? 'WINNER' : 'POINTS', x + boxW / 2, y + 222);
      setLetterSpacing(ctx, '0px');
    });
    y += boxH;
  }

  // Stat tiles
  const stats = (Array.isArray(card.stats) ? card.stats : []).filter(
    (s) => s && s.label && s.value != null && String(s.value) !== '',
  );
  if (stats.length) {
    y += 36;
    const gap = 24;
    const boxH = 132;
    const boxW = (W - 120 - gap * (stats.length - 1)) / stats.length;
    stats.forEach((s, i) => {
      const x = 60 + i * (boxW + gap);
      roundRectPath(ctx, x, y, boxW, boxH, 32);
      ctx.fillStyle = 'rgba(0,0,0,0.22)';
      ctx.fill();
      ctx.strokeStyle = 'rgba(255,255,255,0.20)';
      ctx.lineWidth = 2.5;
      ctx.stroke();
      fitFont(ctx, String(s.value), 52, 900, boxW - 32);
      ctx.fillStyle = '#ffffff';
      ctx.fillText(String(s.value), x + boxW / 2, y + 50);
      setLetterSpacing(ctx, '3px');
      fitFont(ctx, String(s.label).toUpperCase(), 25, 800, boxW - 24);
      ctx.fillStyle = '#e8bce8';
      ctx.fillText(String(s.label).toUpperCase(), x + boxW / 2, y + 98);
      setLetterSpacing(ctx, '0px');
    });
    y += boxH;
  }

  // Footer anchored to the bottom (the spacer in the DOM preview).
  ctx.fillStyle = '#ffffff';
  fitFont(ctx, 'polynurse.com.ng', 38, 800, W - 160);
  ctx.fillText('polynurse.com.ng', cx, H - 118);
  setLetterSpacing(ctx, '6px');
  fitFont(ctx, 'APEX SCHOLARS', 27, 600, W - 160);
  ctx.fillStyle = '#e8bce8';
  ctx.fillText('APEX SCHOLARS', cx, H - 68);
  setLetterSpacing(ctx, '0px');

  ctx.restore();
  return { width: W, height: H };
}

// Render the card data to a PNG blob at exactly 1080x1350.
export async function renderResultCardToPngBlob(card) {
  const canvas = document.createElement('canvas');
  const { width, height } = paintResultCard(canvas, card);
  const blob = await new Promise((resolve, reject) => {
    canvas.toBlob(
      (b) => (b ? resolve(b) : reject(new Error('Image rendering failed'))),
      'image/png',
    );
  });
  return { blob, width, height };
}

export function downloadImageBlob(blob, filename) {
  const url = URL.createObjectURL(blob);
  const a = document.createElement('a');
  a.href = url;
  a.download = filename;
  document.body.appendChild(a);
  a.click();
  a.remove();
  // Revoke on a tick so slow browsers still read the blob first.
  setTimeout(() => URL.revokeObjectURL(url), 4000);
}

// True when the browser can share a real file (mobile share sheet that
// includes WhatsApp/Snapchat/Facebook/Instagram). Desktop Chrome returns
// false for files, which is exactly the fallback signal we need.
export function canShareImageFile() {
  try {
    if (typeof navigator === 'undefined') return false;
    if (typeof navigator.share !== 'function' || typeof navigator.canShare !== 'function') return false;
    const probe = new File([], 'result.png', { type: 'image/png' });
    return navigator.canShare({ files: [probe] });
  } catch {
    return false;
  }
}

// Returns 'shared' | 'cancelled' | 'unsupported'.
export async function shareImageFileNatively(blob, filename, { title, text } = {}) {
  if (!canShareImageFile()) return 'unsupported';
  const file = new File([blob], filename, { type: blob.type || 'image/png' });
  try {
    await navigator.share({ files: [file], title, text });
    return 'shared';
  } catch (err) {
    // The user dismissed the sheet — that is a deliberate cancel, not a
    // reason to ambush them with a download + new tab.
    if (err && err.name === 'AbortError') return 'cancelled';
    return 'unsupported';
  }
}

export async function copyImageBlob(blob) {
  if (typeof navigator === 'undefined' || !navigator.clipboard || typeof ClipboardItem === 'undefined') {
    return false;
  }
  try {
    await navigator.clipboard.write([new ClipboardItem({ 'image/png': blob })]);
    return true;
  } catch {
    return false;
  }
}

// Open a blank tab during the click gesture; returns a setter for its URL.
export function openTabDuringGesture() {
  try {
    const win = window.open('', '_blank');
    return (url) => {
      try {
        if (win && !win.closed) {
          win.location.href = url;
          return true;
        }
      } catch { /* cross-origin write after navigation — already opening */ }
      return false;
    };
  } catch {
    return () => false;
  }
}

export const PLATFORM_URLS = {
  whatsapp: (text) => `https://wa.me/?text=${encodeURIComponent(text)}`,
  facebook: (text) =>
    `https://www.facebook.com/sharer/sharer.php?u=${encodeURIComponent(window.location.origin)}&quote=${encodeURIComponent(text)}`,
  snapchat: () => 'https://www.snapchat.com/',
  instagram: () => 'https://www.instagram.com/',
};

// What to tell the user after a platform fallback (the image was saved
// because the web cannot attach it for them).
export const PLATFORM_SAVED_NOTE = {
  whatsapp: 'Image saved — attach it in WhatsApp (the caption is ready in the new tab).',
  facebook: 'Image saved — attach it to your Facebook post.',
  snapchat: 'Image saved — open Snapchat and add it from your camera roll/photos.',
  instagram: 'Image saved — open Instagram and post it from your gallery.',
};
