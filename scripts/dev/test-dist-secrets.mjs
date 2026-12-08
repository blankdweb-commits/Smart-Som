// Bundle secret scanner test (AD2). No network. Never prints matched text.
//   node scripts/dev/test-dist-secrets.mjs
// Positive control: fake secret-shaped strings in a temp folder MUST be
// detected. Negative control: publishable-style key + anon JWT must NOT.
// Then scans C:/polynurse-build/dist and exits non-zero on any hit.
/* global process, console */
import fs from 'node:fs';
import os from 'node:os';
import path from 'node:path';
import { scan } from './secret-patterns.mjs';

let failures = 0;
function check(name, ok, detail) {
  console.log((ok ? 'PASS ' : 'FAIL ') + name + (ok ? '' : ' :: ' + detail));
  if (!ok) failures++;
}

const b64url = (obj) => Buffer.from(JSON.stringify(obj)).toString('base64url');
const fakeServiceJwt = b64url({ alg: 'HS256', typ: 'JWT' }) + '.' + b64url({ role: 'service_role', iss: 'fake' }) + '.fakesig00000000000000000000000000';
const fakeAnonJwt = b64url({ alg: 'HS256', typ: 'JWT' }) + '.' + b64url({ role: 'anon', iss: 'fake' }) + '.fakesig00000000000000000000000000';

const tmp = fs.mkdtempSync(path.join(os.tmpdir(), 'secret-scan-test-'));
try {
  const files = {
    'sbp.txt': 'leaked sbp_' + 'f4k3'.repeat(10) + ' end',
    'sbsecret.txt': 'key sb_secret_' + 'f4k3'.repeat(6) + ' end',
    'jwt.txt': 'token ' + fakeServiceJwt + ' end',
    'clean.txt': 'publishable sb_publishable_' + 'AbC123'.repeat(6) + ' anon ' + fakeAnonJwt,
  };
  for (const [name, content] of Object.entries(files)) fs.writeFileSync(path.join(tmp, name), content, 'utf8');

  const rSbp = scan(fs.readFileSync(path.join(tmp, 'sbp.txt'), 'utf8'));
  check('positive control: fake sbp_ token detected', rSbp.sbp_token === 1, JSON.stringify(rSbp));
  const rSecret = scan(fs.readFileSync(path.join(tmp, 'sbsecret.txt'), 'utf8'));
  check('positive control: fake sb_secret_ detected', rSecret.sb_secret === 1, JSON.stringify(rSecret));
  const rJwt = scan(fs.readFileSync(path.join(tmp, 'jwt.txt'), 'utf8'));
  check('positive control: fake service_role JWT detected', rJwt.jwt_service_role === 1, JSON.stringify(rJwt));
  const rClean = scan(fs.readFileSync(path.join(tmp, 'clean.txt'), 'utf8'));
  check('negative control: publishable key + anon JWT clean', rClean.sbp_token === 0 && rClean.sb_secret === 0 && rClean.jwt_service_role === 0, JSON.stringify(rClean));
} finally {
  fs.rmSync(tmp, { recursive: true, force: true });
}

// Real dist scan: any hit fails (counts per pattern only, never matched text).
const DIST = 'C:/polynurse-build/dist';
function walk(dir, out) {
  for (const e of fs.readdirSync(dir, { withFileTypes: true })) {
    const p = path.join(dir, e.name);
    if (e.isDirectory()) walk(p, out);
    else if (e.isFile()) out.push(p);
  }
}
if (fs.existsSync(DIST)) {
  const files = [];
  walk(DIST, files);
  const totals = { sbp_token: 0, sb_secret: 0, jwt_service_role: 0 };
  const hitFiles = [];
  for (const f of files) {
    const r = scan(fs.readFileSync(f, 'utf8'));
    let any = false;
    for (const k of Object.keys(totals)) { totals[k] += r[k]; if (r[k] > 0) any = true; }
    if (any) hitFiles.push(path.basename(f));
  }
  check('dist bundle has no secret-shaped strings', totals.sbp_token === 0 && totals.sb_secret === 0 && totals.jwt_service_role === 0,
    'sbp_token=' + totals.sbp_token + ' sb_secret=' + totals.sb_secret + ' jwt_service_role=' + totals.jwt_service_role + ' files=' + hitFiles.join(','));
} else {
  check('dist exists for scanning', false, DIST + ' missing (run the build first)');
}

console.log(failures === 0 ? 'test-dist-secrets: ALL PASS' : 'test-dist-secrets: ' + failures + ' FAILURE(S)');
process.exit(failures === 0 ? 0 : 1);
