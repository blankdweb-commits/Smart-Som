// One-time reload when Vite reports a failed chunk preload
// (vite:preloadError): a stale cached index.html pointing at a chunk a
// newer deploy replaced. Reloads at most once per 60 seconds (guarded by
// a sessionStorage timestamp); after that it shows a visible banner with
// a manual Refresh button instead of looping. Never throws, never blanks.
const STORAGE_KEY = 'polynurse:chunk-reload-at';
const GUARD_MS = 60000;
const BANNER_ID = 'polynurse-chunk-banner';

function showBanner(win) {
  try {
    const doc = win && win.document;
    if (!doc || !doc.body || doc.getElementById(BANNER_ID)) return;
    const bar = doc.createElement('div');
    bar.id = BANNER_ID;
    bar.setAttribute('role', 'alert');
    bar.style.cssText = 'position:fixed;left:12px;right:12px;bottom:12px;z-index:99999;background:#1F0A1F;color:#fff;border:1px solid #a84ea8;border-radius:14px;padding:12px 16px;display:flex;align-items:center;gap:10px;font:600 14px system-ui,sans-serif';
    const text = doc.createElement('span');
    text.textContent = 'A new version is available. Tap to refresh.';
    text.style.flex = '1';
    const btn = doc.createElement('button');
    btn.type = 'button';
    btn.textContent = 'Refresh';
    btn.style.cssText = 'background:#800080;color:#fff;border:0;border-radius:999px;padding:8px 16px;font:700 13px system-ui,sans-serif;cursor:pointer';
    btn.addEventListener('click', () => { try { win.location.reload(); } catch { /* ignore */ } });
    bar.appendChild(text);
    bar.appendChild(btn);
    doc.body.appendChild(bar);
  } catch {
    /* banner is best-effort; never crash the app shell */
  }
}

export function handlePreloadError(win, nowMs, event) {
  try { if (event && typeof event.preventDefault === 'function') event.preventDefault(); } catch { /* ignore */ }
  const now = typeof nowMs === 'number' && Number.isFinite(nowMs) ? nowMs : Date.now();
  let last = null;
  try {
    last = win.sessionStorage.getItem(STORAGE_KEY);
  } catch {
    // Storage unavailable (private mode, quota, fakes): never loop blindly -
    // fall back to the banner instead of an unguarded reload.
    showBanner(win);
    return;
  }
  const lastMs = last == null ? NaN : Number(last);
  if (Number.isFinite(lastMs) && now - lastMs < GUARD_MS) {
    showBanner(win);
    return;
  }
  try { win.sessionStorage.setItem(STORAGE_KEY, String(now)); } catch { /* reload below still guarded in-session by page reload */ }
  try { win.location.reload(); } catch { showBanner(win); }
}

export function installChunkReload(win) {
  const target = win || (typeof window !== 'undefined' ? window : null);
  if (!target || typeof target.addEventListener !== 'function') return;
  target.addEventListener('vite:preloadError', (event) => handlePreloadError(target, Date.now(), event));
}

// Auto-install in the browser; importing this module from the main entry
// is the one-line wiring. Node/tests import the pure handlers above.
if (typeof window !== 'undefined') installChunkReload(window);
