#!/usr/bin/env node
// Create (or remove) the two throwaway TEST QA users.
//
//   node scripts/dev/qa-users.mjs            create/keep qa1 + qa2, 50 SC each
//   node scripts/dev/qa-users.mjs --remove   delete exactly those two emails
//
// READS (never writes) .env; refuses when the TEST URL/secret is missing or the
// TEST ref equals the LIVE ref. Idempotent: an existing user is kept, and its
// saved password is reused.
//
// Random passwords are written ONLY to
//   C:\polynurse-backup\20261209-am\qa-users.txt
// and are never printed, logged or put in the repo.
import fs from 'node:fs';
import path from 'node:path';
import crypto from 'node:crypto';
import { fileURLToPath } from 'node:url';
import { createClient } from '@supabase/supabase-js';

const root = path.resolve(path.dirname(fileURLToPath(import.meta.url)), '../..');
const REMOVE = process.argv.includes('--remove');
const CRED_FILE = path.join('C:', 'polynurse-backup', '20261209-am', 'qa-users.txt');
const EMAILS = ['qa1@polynurse-test.invalid', 'qa2@polynurse-test.invalid'];
const SEED_SC = 50;
// scripts/cleanup-test-users.mjs classifies throwaway accounts by these three
// domains. If a QA email ever used one of them a suite cleanup could delete it
// mid-session, so the script refuses and asks for another domain instead.
const CLEANUP_DOMAINS = ['test.local', 'apextest.local', 'apexscholars.test'];

function loadEnvFile(file) {
  const out = {};
  if (!fs.existsSync(file)) return out;
  for (const line of fs.readFileSync(file, 'utf8').split(/\r?\n/)) {
    const m = line.match(/^\s*([A-Za-z_][A-Za-z0-9_]*)\s*=\s*(.*)\s*$/);
    if (m) out[m[1]] = m[2].replace(/^["']|["']$/g, '');
  }
  return out;
}
const refOf = (url) => (String(url || '').match(/https?:\/\/([^.]+)\./) || [])[1] || '';
const fail = (message) => { console.error(message); process.exit(1); };

const env = loadEnvFile(path.join(root, '.env'));
const url = env.SUPABASE_TEST_URL;
const secret = env.SUPABASE_TEST_SECRET_KEY;
const publishable = env.SUPABASE_TEST_PUBLISHABLE_KEY;
if (!url || !secret) fail('Refusing: SUPABASE_TEST_URL and SUPABASE_TEST_SECRET_KEY must be set in .env (names only - values are never printed).');
const testRef = refOf(url);
const liveRef = refOf(env.VITE_SUPABASE_URL || env.SUPABASE_URL);
if (!testRef) fail('Refusing: SUPABASE_TEST_URL does not look like a Supabase project URL.');
if (!liveRef) fail('Refusing: no LIVE ref to compare against - cannot prove this is not LIVE.');
if (testRef === liveRef) fail('Refusing: SUPABASE_TEST_URL points at the LIVE project.');
for (const email of EMAILS) {
  const domain = email.split('@').pop();
  if (CLEANUP_DOMAINS.includes(domain)) fail('Refusing: ' + domain + ' is matched by suite cleanup - choose another domain.');
}

// Pure admin client: never signed in, so its PostgREST writes keep the
// service-role identity (see the e2e suites' note on this).
const admin = createClient(url, secret, { auth: { persistSession: false, autoRefreshToken: false } });

function readCreds() {
  if (!fs.existsSync(CRED_FILE)) return [];
  return fs.readFileSync(CRED_FILE, 'utf8').split(/\r?\n/).filter(Boolean).map((line) => {
    const [email, password, userId] = line.split(/\s+/);
    return { email, password, userId };
  });
}
function writeCreds(rows) {
  fs.mkdirSync(path.dirname(CRED_FILE), { recursive: true });
  const text = rows.map((r) => `${r.email}\t${r.password}\t${r.userId}`).join('\n') + '\n';
  fs.writeFileSync(CRED_FILE, text, 'utf8');
}
function newPassword() {
  return crypto.randomBytes(18).toString('base64url');
}
async function findUserByEmail(email) {
  for (let page = 1; page <= 20; page++) {
    const { data, error } = await admin.auth.admin.listUsers({ page, perPage: 200 });
    if (error) fail('listUsers failed: ' + error.message);
    const hit = (data?.users || []).find((u) => (u.email || '').toLowerCase() === email.toLowerCase());
    if (hit) return hit;
    if ((data?.users || []).length < 200) return null;
  }
  return null;
}

const creds = readCreds();

if (REMOVE) {
  for (const email of EMAILS) {
    const user = await findUserByEmail(email);
    if (!user) { console.log('absent: ' + email); continue; }
    const { error } = await admin.auth.admin.deleteUser(user.id);
    if (error) fail('delete failed for ' + email + ': ' + error.message);
    console.log('removed: ' + email);
  }
  writeCreds(creds.filter((r) => !EMAILS.includes(r.email)));
  console.log('kept the file with the remaining entries: ' + CRED_FILE);
  process.exit(0);
}

let failures = 0;
for (const email of EMAILS) {
  let saved = creds.find((r) => r.email === email);
  let user = await findUserByEmail(email);
  let password = saved?.password;

  if (!user) {
    password = password || newPassword();
    const { data, error } = await admin.auth.admin.createUser({ email, password, email_confirm: true, user_metadata: { qa: true } });
    if (error) fail('createUser failed for ' + email + ': ' + error.message);
    user = data.user;
    console.log('created:  ' + email);
  } else if (!password) {
    password = newPassword();
    const { error } = await admin.auth.admin.updateUserById(user.id, { password });
    if (error) fail('password reset failed for ' + email + ': ' + error.message);
    console.log('existing (new password saved): ' + email);
  } else {
    console.log('existing (password reused): ' + email);
  }
  if (!saved) { saved = { email, password, userId: user.id }; creds.push(saved); }
  saved.userId = user.id;
  writeCreds(creds);

  const { error: actErr } = await admin.from('profiles').update({ is_activated: true }).eq('id', user.id);
  if (actErr) fail('activate failed for ' + email + ': ' + actErr.message);

  const { data: prof, error: readErr } = await admin.from('profiles').select('smart_coins').eq('id', user.id).maybeSingle();
  if (readErr) fail('balance read failed for ' + email + ': ' + readErr.message);
  const balance = Number(prof?.smart_coins || 0);
  if (balance < SEED_SC) {
    const topUp = SEED_SC - balance;
    const requestId = crypto.createHash('md5').update('qa-users:' + user.id + ':' + SEED_SC).digest('hex');
    const uuid = [requestId.slice(0, 8), requestId.slice(8, 12), requestId.slice(12, 16), requestId.slice(16, 20), requestId.slice(20, 32)].join('-');
    const { error: scErr } = await admin.rpc('_sc_apply', {
      p_user_id: user.id, p_amount: topUp, p_reason: 'qa_users_seed', p_source: 'qa',
      p_transaction_type: 'earn', p_ref_type: 'qa', p_ref_id: 'qa-users',
      p_metadata: { qa: true }, p_client_request_id: uuid,
    });
    if (scErr) fail('SC seed failed for ' + email + ': ' + scErr.message);
    console.log('funded:   ' + email + ' +' + topUp + ' SC (now ' + SEED_SC + ')');
  } else {
    console.log('balance OK: ' + email + ' has ' + balance + ' SC');
  }

  // Prove the app's email+password login accepts these credentials, without
  // printing the password. A separate public client keeps the admin one pure.
  if (publishable) {
    const pub = createClient(url, publishable, { auth: { persistSession: false } });
    const { error: signInErr } = await pub.auth.signInWithPassword({ email, password });
    if (signInErr) { failures++; console.error('LOGIN FAILED for ' + email + ': ' + signInErr.message + ' - the app cannot take these credentials.'); }
    else console.log('login OK: ' + email);
  } else {
    console.log('login not checked: SUPABASE_TEST_PUBLISHABLE_KEY is not set');
  }
}

console.log('credentials file: ' + CRED_FILE + ' (passwords are only in that file)');
process.exit(failures === 0 ? 0 : 1);
