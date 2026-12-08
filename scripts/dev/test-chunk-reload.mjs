// Offline tests for src/lib/chunkReload.js with a fake window/document.
// Run: node scripts/dev/test-chunk-reload.mjs   (no browser, no network)
/* global process, console */
import { handlePreloadError } from '../../src/lib/chunkReload.js';

let failures = 0;
function check(name, ok, detail) {
  console.log((ok ? 'PASS ' : 'FAIL ') + name + (ok ? '' : ' :: ' + detail));
  if (!ok) failures++;
}

function fakeElement() {
  return {
    id: '',
    style: {},
    children: [],
    listeners: {},
    setAttribute() {},
    appendChild(child) { this.children.push(child); },
    addEventListener(name, fn) { this.listeners[name] = fn; },
  };
}

function fakeWin({ storageThrows = false } = {}) {
  const store = new Map();
  const body = {
    children: [],
    appendChild(child) { this.children.push(child); },
  };
  const document = {
    body,
    getElementById(id) { return body.children.find((c) => c.id === id) || null; },
    createElement() { return fakeElement(); },
  };
  const win = {
    reloads: 0,
    sessionStorage: {
      getItem(k) { if (storageThrows) throw new Error('storage denied'); return store.has(k) ? store.get(k) : null; },
      setItem(k, v) { if (storageThrows) throw new Error('storage denied'); store.set(k, v); },
    },
    location: { reload() { win.reloads++; } },
    document,
  };
  return win;
}

const evt = () => ({ prevented: false, preventDefault() { this.prevented = true; } });

// First error reloads once and preventDefaults.
{
  const win = fakeWin();
  const e = evt();
  handlePreloadError(win, 100000, e);
  check('first preloadError preventDefaults', e.prevented === true, '');
  check('first preloadError reloads once', win.reloads === 1, 'reloads=' + win.reloads);
}

// Second error within 60s: no reload, banner shown.
{
  const win = fakeWin();
  handlePreloadError(win, 100000, evt());
  handlePreloadError(win, 130000, evt());
  check('second error within 60s does not reload', win.reloads === 1, 'reloads=' + win.reloads);
  check('second error within 60s shows banner', win.document.body.children.length === 1 && win.document.body.children[0].id === 'polynurse-chunk-banner', 'children=' + win.document.body.children.length);
  const banner = win.document.body.children[0];
  const btnTexts = banner ? banner.children.map((c) => c.textContent || '') : [];
  check('banner offers Refresh button', btnTexts.some((t) => t.includes('Refresh')), btnTexts.join('|'));
  check('banner text explains new version', banner.children.some((c) => String(c.textContent || '').includes('A new version is available')), btnTexts.join('|'));
  // Third error still within window: no duplicate banner, no reload.
  handlePreloadError(win, 140000, evt());
  check('third error within 60s still no reload and one banner', win.reloads === 1 && win.document.body.children.length === 1, 'reloads=' + win.reloads + ' banners=' + win.document.body.children.length);
}

// After 60s from the first reload, a reload is allowed again.
{
  const win = fakeWin();
  handlePreloadError(win, 100000, evt());
  handlePreloadError(win, 161001, evt());
  check('error after 60s reloads again', win.reloads === 2, 'reloads=' + win.reloads);
}

// Storage that throws: does not crash, falls back to banner, no reload loop.
{
  const win = fakeWin({ storageThrows: true });
  let threw = false;
  try { handlePreloadError(win, 100000, evt()); } catch { threw = true; }
  check('throwing storage does not crash', !threw, 'threw');
  check('throwing storage shows banner instead of reloading', win.reloads === 0 && win.document.body.children.length === 1, 'reloads=' + win.reloads);
}

console.log(failures === 0 ? 'test-chunk-reload: ALL PASS' : 'test-chunk-reload: ' + failures + ' FAILURE(S)');
process.exit(failures === 0 ? 0 : 1);
