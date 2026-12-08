// Production-like build checks (AA4). Run AFTER a fresh vite build:
//   npx vite build --outDir C:\polynurse-build\dist --emptyOutDir --logLevel warn
//   node scripts/dev/test-build-chunks.mjs
// Localhost static server only; no Supabase, no external network.
/* global process, console */
import fs from 'node:fs';
import path from 'node:path';
import http from 'node:http';
import { fileURLToPath } from 'node:url';

const root = path.resolve(path.dirname(fileURLToPath(import.meta.url)), '../..');
const dist = 'C:/polynurse-build/dist';

let failures = 0;
function check(name, ok, detail) {
  console.log((ok ? 'PASS ' : 'FAIL ') + name + (ok ? '' : ' :: ' + detail));
  if (!ok) failures++;
}

const indexHtmlPath = path.join(dist, 'index.html');
check('dist/index.html exists', fs.existsSync(indexHtmlPath), 'run the build first');
const indexHtml = fs.readFileSync(indexHtmlPath, 'utf8');
const assetsDir = path.join(dist, 'assets');
const assetFiles = fs.existsSync(assetsDir) ? fs.readdirSync(assetsDir) : [];

// a. Every script/link asset referenced by index.html exists in dist.
const refs = [...indexHtml.matchAll(/(?:src|href)="(\/assets\/[^"]+)"/g)].map((m) => m[1]);
check('index.html references at least one asset', refs.length > 0, 'none found');
for (const ref of refs) {
  check('referenced asset exists: ' + ref, fs.existsSync(path.join(dist, ref)), 'missing in dist');
}

// b. Dynamic import targets in every dist JS file exist; Leaderboard chunk present.
const leaderboardChunks = assetFiles.filter((n) => /^Leaderboard-[A-Za-z0-9_-]+\.js$/.test(n));
check('Leaderboard chunk exists in dist (' + leaderboardChunks.join(',') + ')', leaderboardChunks.length >= 1, assetFiles.join(',').slice(0, 200));
const importTargetRe = /(?:import\(|from\s+|new URL\()\s*["'](?:\.\/|\/assets\/)([\w.-]+\.js)["']/g;
const missingTargets = [];
for (const name of assetFiles.filter((n) => n.endsWith('.js'))) {
  const text = fs.readFileSync(path.join(assetsDir, name), 'utf8');
  for (const m of text.matchAll(importTargetRe)) {
    if (!assetFiles.includes(m[1])) missingTargets.push(name + ' -> ' + m[1]);
  }
  // Vite dep-map strings: "/assets/Name-hash.js"
  for (const m of text.matchAll(/"\/assets\/([\w.-]+\.js)"/g)) {
    if (!assetFiles.includes(m[1])) missingTargets.push(name + ' (depmap) -> ' + m[1]);
  }
}
check('all dynamic-import targets exist (' + missingTargets.length + ' missing)', missingTargets.length === 0, missingTargets.slice(0, 5).join('; '));

// c. vercel.json static checks.
// LIMITS: the catch-all source is tested as a plain JS RegExp anchored
// ^...$. Vercel compiles rewrite sources with path-to-regexp, whose
// semantics differ in edge cases (named params, repetition). This proves
// the INTENT of the pattern (assets/dotted paths excluded, app routes
// included) under JS regex semantics, not Vercel's compiler output.
const vercel = JSON.parse(fs.readFileSync(path.join(root, 'vercel.json'), 'utf8'));
const rewrites = vercel.rewrites || [];
const catchAll = rewrites[rewrites.length - 1];
check('catch-all rewrite is the SPA fallback', !!catchAll && catchAll.destination === '/index.html', JSON.stringify(catchAll));
const catchAllRe = new RegExp('^' + catchAll.source + '$');
check('catch-all does NOT match /assets/missing.js', !catchAllRe.test('/assets/missing.js'), catchAll.source);
check('catch-all does NOT match /foo.js (dotted path)', !catchAllRe.test('/foo.js'), catchAll.source);
check('catch-all still matches /leaderboard', catchAllRe.test('/leaderboard'), catchAll.source);
check('catch-all still matches /dashboard', catchAllRe.test('/dashboard'), catchAll.source);
check('catch-all still matches /a.b/c (dot in earlier segment)', catchAllRe.test('/a.b/c'), catchAll.source);
const apiRewrites = rewrites.filter((r) => r.source.startsWith('/api/'));
check('existing /api rewrites unchanged in count (23 incl. not-found)', apiRewrites.length === 23, 'count=' + apiRewrites.length);
check('/api/:path* -> /api/not-found still present before catch-all',
  rewrites.some((r, i) => r.source === '/api/:path*' && r.destination === '/api/not-found' && i < rewrites.length - 1), '');
const headerValue = (source) => {
  const h = (vercel.headers || []).find((x) => x.source === source);
  const cc = h && (h.headers || []).find((x) => x.key === 'Cache-Control');
  return cc ? cc.value : null;
};
check('index.html Cache-Control is no-cache', headerValue('/index.html') === 'no-cache', String(headerValue('/index.html')));
check('/assets/* Cache-Control immutable (pre-existing, kept)', headerValue('/assets/(.*)') === 'public, max-age=31536000, immutable', String(headerValue('/assets/(.*)')));

// d. Localhost static server over dist/: Leaderboard chunk serves as JS.
const MIME = { '.js': 'text/javascript', '.css': 'text/css', '.html': 'text/html', '.svg': 'image/svg+xml', '.json': 'application/json', '.webmanifest': 'application/manifest+json' };
const distRoot = path.resolve(dist);
const server = http.createServer((req, res) => {
  const urlPath = decodeURIComponent((req.url || '/').split('?')[0]);
  const rel = urlPath === '/' ? 'index.html' : urlPath.replace(/^\/+/, '');
  const filePath = path.resolve(distRoot, rel);
  if (!filePath.startsWith(distRoot) || !fs.existsSync(filePath) || !fs.statSync(filePath).isFile()) {
    res.writeHead(404, { 'Content-Type': 'text/plain' });
    res.end('not found');
    return;
  }
  res.writeHead(200, { 'Content-Type': MIME[path.extname(filePath)] || 'application/octet-stream' });
  res.end(fs.readFileSync(filePath));
});
await new Promise((resolve) => server.listen(0, '127.0.0.1', resolve));
const port = server.address().port;
try {
  const chunkName = leaderboardChunks[0];
  const res = await fetch('http://127.0.0.1:' + port + '/assets/' + chunkName, { headers: { Connection: 'close' } });
  const body = await res.text();
  check('preview: Leaderboard chunk content-type is JavaScript', /javascript/.test(res.headers.get('content-type') || ''), String(res.headers.get('content-type')));
  check('preview: Leaderboard chunk body does not start with "<"', !body.startsWith('<'), body.slice(0, 40));
  check('preview: Leaderboard chunk body is non-trivial', body.length > 1000, 'len=' + body.length);
  const miss = await fetch('http://127.0.0.1:' + port + '/assets/missing-xyz.js', { headers: { Connection: 'close' } });
  check('preview: missing asset is 404 (not HTML)', miss.status === 404, 'status=' + miss.status);
} finally {
  if (typeof server.closeAllConnections === 'function') server.closeAllConnections();
  await new Promise((resolve) => server.close(resolve));
}
check('preview server stopped (port free)', !server.listening, 'still listening');

console.log(failures === 0 ? 'test-build-chunks: ALL PASS' : 'test-build-chunks: ' + failures + ' FAILURE(S)');
process.exitCode = failures === 0 ? 0 : 1;
