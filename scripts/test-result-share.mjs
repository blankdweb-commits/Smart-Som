// test-result-share.mjs — browser test for result-image sharing.
//
// Exercises the REAL flow in Chromium against the dev server:
//   1v1: /rumble?devResult=win  -> "Share result image" -> modal
//   Quiz: /quiz-result-preview?devQuizResult=1 -> "Share result image" -> modal
// For each surface: Save image (real PNG download: signature, size, IHDR
// dimensions), WhatsApp/Facebook/Snapchat/Instagram (PNG download + popup to
// the platform with correct URL/text), Copy image (status, no error tone).
//
// Desktop Chromium cannot share files natively, so this tests the web
// fallback path (save + open app). The native file-share path is guarded by
// canShareImageFile() and only exists on mobile browsers.
//
// Run: node scripts/test-result-share.mjs    (dev server must be on :5173)
import { chromium } from 'playwright';
import { readFileSync, existsSync } from 'node:fs';
import { tmpdir } from 'node:os';
import { join } from 'node:path';

const BASE = process.env.DEV_WEB_BASE || 'http://localhost:5173';
let passed = 0;
let failed = 0;
const log = (name, ok, detail = '') => {
  if (ok) { passed += 1; console.log(`PASS  ${name}${detail ? ' — ' + detail : ''}`); }
  else { failed += 1; console.log(`FAIL  ${name}${detail ? ' — ' + detail : ''}`); }
};

function pngInfo(buf) {
  const isPng = buf.length > 24 && buf[0] === 0x89 && buf[1] === 0x50 && buf[2] === 0x4e && buf[3] === 0x47;
  const width = isPng ? buf.readUInt32BE(16) : 0;
  const height = isPng ? buf.readUInt32BE(20) : 0;
  return { isPng, width, height, bytes: buf.length };
}

const browser = await chromium.launch();
const context = await browser.newContext({
  acceptDownloads: true,
  permissions: ['clipboard-read', 'clipboard-write'],
});
const page = await context.newPage();
page.on('pageerror', (e) => console.log('  [pageerror]', e.message));

async function clickShareImageButton(timeout = 30000) {
  // Both surfaces render a button whose accessible text is "Share result image".
  const btn = page.getByText('Share result image', { exact: true }).first();
  await btn.waitFor({ state: 'visible', timeout });
  await btn.scrollIntoViewIfNeeded();
  await btn.click();
  await page.getByTestId('result-share-modal').waitFor({ state: 'visible', timeout: 15000 });
}

async function expectDownload() {
  const dl = await page.waitForEvent('download', { timeout: 30000 });
  const path = join(tmpdir(), `result-share-test-${Date.now()}-${Math.random().toString(36).slice(2, 8)}.png`);
  await dl.saveAs(path);
  return { path, suggested: dl.suggestedFilename() };
}

async function statusTone() {
  const el = page.getByTestId('share-status');
  await el.waitFor({ state: 'visible', timeout: 20000 });
  return { tone: await el.getAttribute('data-tone'), text: (await el.innerText()).trim() };
}

async function closeModal() {
  await page.getByLabel('Close share dialog').click().catch(() => {});
  await page.getByTestId('result-share-modal').waitFor({ state: 'hidden', timeout: 10000 }).catch(() => {});
}

// ---------- 1v1 surface ----------
console.log('\n---- 1v1 result (dev preview: win) ----');
await page.goto(`${BASE}/rumble?devResult=win`, { waitUntil: 'domcontentloaded' });
await clickShareImageButton();

const arenaCardText = await page.getByTestId('result-share-card').innerText();
log('1v1 card shows VICTORY + 27', /VICTORY/i.test(arenaCardText) && arenaCardText.includes('27'), arenaCardText.replace(/\s+/g, ' ').slice(0, 120));

// Save image
let [saveDl] = await Promise.all([
  page.waitForEvent('download', { timeout: 30000 }),
  page.getByTestId('share-save-image').click(),
]);
const savePath = join(tmpdir(), `arena-save-${Date.now()}.png`);
await saveDl.saveAs(savePath);
const saved = pngInfo(readFileSync(savePath));
log('1v1 Save image downloads a real PNG', saved.isPng && saved.bytes > 10000, `${saved.bytes} bytes, suggested=${saveDl.suggestedFilename()}`);
log('1v1 PNG is 1080 wide (4:5 portrait)', saved.width === 1080 && saved.height === 1350, `${saved.width}x${saved.height}`);
let st = await statusTone();
log('1v1 Save status ok', st.tone === 'ok' && /saved/i.test(st.text), st.text.slice(0, 100));

// WhatsApp fallback: PNG download + wa.me popup carrying the score text
let popupPromise = page.waitForEvent('popup', { timeout: 30000 }).catch(() => null);
let [waDl] = await Promise.all([
  page.waitForEvent('download', { timeout: 30000 }),
  page.getByTestId('share-whatsapp').click(),
]);
const waPopup = await popupPromise;
if (waPopup) await waPopup.waitForURL(/wa\.me/i, { timeout: 20000 }).catch(() => {});
const waUrl = waPopup ? waPopup.url() : '';
log('WhatsApp opens wa.me (api.whatsapp.com after redirect) with score text', /(wa\.me|api\.whatsapp\.com)/i.test(waUrl) && decodeURIComponent(waUrl).includes('27'), waUrl.slice(0, 160));
if (waPopup) await waPopup.close().catch(() => {});
st = await statusTone();
log('WhatsApp status explains saved image', st.tone === 'ok' && /attach/i.test(st.text), st.text.slice(0, 120));

// Facebook fallback
popupPromise = page.waitForEvent('popup', { timeout: 30000 }).catch(() => null);
await Promise.all([
  page.waitForEvent('download', { timeout: 30000 }),
  page.getByTestId('share-facebook').click(),
]);
const fbPopup = await popupPromise;
if (fbPopup) await fbPopup.waitForURL(/facebook\.com/i, { timeout: 20000 }).catch(() => {});
const fbUrl = fbPopup ? fbPopup.url() : '';
log('Facebook opens sharer with quote text', /facebook\.com\/sharer/i.test(fbUrl) && decodeURIComponent(fbUrl).includes('27'), fbUrl.slice(0, 160));
if (fbPopup) await fbPopup.close().catch(() => {});

// Snapchat fallback
popupPromise = page.waitForEvent('popup', { timeout: 30000 }).catch(() => null);
await Promise.all([
  page.waitForEvent('download', { timeout: 30000 }),
  page.getByTestId('share-snapchat').click(),
]);
const scPopup = await popupPromise;
if (scPopup) await scPopup.waitForURL(/snapchat\.com/i, { timeout: 20000 }).catch(() => {});
log('Snapchat opens snapchat.com', /snapchat\.com/i.test(scPopup ? scPopup.url() : ''), scPopup ? scPopup.url().slice(0, 100) : '(no popup)');
if (scPopup) await scPopup.close().catch(() => {});

// Instagram fallback
popupPromise = page.waitForEvent('popup', { timeout: 30000 }).catch(() => null);
await Promise.all([
  page.waitForEvent('download', { timeout: 30000 }),
  page.getByTestId('share-instagram').click(),
]);
const igPopup = await popupPromise;
if (igPopup) await igPopup.waitForURL(/instagram\.com/i, { timeout: 20000 }).catch(() => {});
log('Instagram opens instagram.com', /instagram\.com/i.test(igPopup ? igPopup.url() : ''), igPopup ? igPopup.url().slice(0, 100) : '(no popup)');
if (igPopup) await igPopup.close().catch(() => {});

// Copy image: must end in ok/info status, never err, never hang
await page.getByTestId('share-copy-image').click();
st = await statusTone();
log('Copy image handled gracefully', st.tone !== 'err', `tone=${st.tone}: ${st.text.slice(0, 100)}`);

// Captured size exposed for verification
const sizeEl = page.getByTestId('share-image-size');
const sizeOk = (await sizeEl.count()) > 0 && (await sizeEl.getAttribute('data-width')) === '1080';
log('Captured image size is 1080px wide', sizeOk, sizeOk ? await sizeEl.getAttribute('data-height') + ' high' : 'no capture marker');
await closeModal();

// ---------- Quiz surface ----------
console.log('\n---- Quiz result (dev preview) ----');
await page.goto(`${BASE}/quiz-result-preview?devQuizResult=1`, { waitUntil: 'domcontentloaded' });
await page.getByTestId('quiz-share-result-image').waitFor({ state: 'visible', timeout: 30000 });
await page.getByTestId('quiz-share-result-image').click();
await page.getByTestId('result-share-modal').waitFor({ state: 'visible', timeout: 15000 });

const quizCardText = await page.getByTestId('result-share-card').innerText();
log('Quiz card shows 18/20 + 90%', quizCardText.includes('18/20') && quizCardText.includes('90%'), quizCardText.replace(/\s+/g, ' ').slice(0, 120));

[saveDl] = await Promise.all([
  page.waitForEvent('download', { timeout: 30000 }),
  page.getByTestId('share-save-image').click(),
]);
const quizPath = join(tmpdir(), `quiz-save-${Date.now()}.png`);
await saveDl.saveAs(quizPath);
const quizPng = pngInfo(readFileSync(quizPath));
log('Quiz Save image downloads a real PNG', quizPng.isPng && quizPng.bytes > 10000 && quizPng.width === 1080 && quizPng.height === 1350, `${quizPng.width}x${quizPng.height}, ${quizPng.bytes} bytes, suggested=${saveDl.suggestedFilename()}`);

popupPromise = page.waitForEvent('popup', { timeout: 30000 }).catch(() => null);
await Promise.all([
  page.waitForEvent('download', { timeout: 30000 }),
  page.getByTestId('share-whatsapp').click(),
]);
const qWaPopup = await popupPromise;
if (qWaPopup) await qWaPopup.waitForURL(/wa\.me/i, { timeout: 20000 }).catch(() => {});
const qWaUrl = qWaPopup ? qWaPopup.url() : '';
log('Quiz WhatsApp opens wa.me (api.whatsapp.com after redirect) with 18/20 text', /(wa\.me|api\.whatsapp\.com)/i.test(qWaUrl) && decodeURIComponent(qWaUrl).includes('18/20'), qWaUrl.slice(0, 160));
if (qWaPopup) await qWaPopup.close().catch(() => {});
await closeModal();

await browser.close();
console.log(`\nRESULT: ${passed} passed, ${failed} failed`);
process.exit(failed ? 1 : 0);
