// scripts/e2e-arena-rules.mjs - DRAFT, written in S3, NOT RUN in S3.
// Arena course/board rules against the REVISED v120 draft (migration-v120
// line citations in comments). Prerequisites on TEST: Anatomy/FON/Medsurg
// from the S1 fixture seed, Reproductive Health from v119, Pharmacology 0 rows.
// --list prints the test names with no network and no env requirement.
// Normal run: node scripts/e2e-arena-rules.mjs  (guarded to TEST by e2e-guard)
import crypto from 'crypto';
import fs from 'fs';
import path from 'path';
import { createClient } from '@supabase/supabase-js';
import { loadEnv } from './e2e-utils.mjs';
import { assertTestTarget } from './dev/e2e-guard.mjs';
import { COURSES } from '../src/data/courses.js';

const TESTS = [
  'old-style call without p_course gives INVALID_COURSE not PGRST203',
  'unknown and NULL course give INVALID_COURSE',
  'label variants map to Foundation of Nursing',
  'FON match is 40 distinct blitz questions',
  'two FON matches draw different boards (v124)',
  'invite match shares one stored board in fixed order',
  'Pharmacology gives NO_QUESTIONS and moves no coins',
  'respond uses invite course, client cannot override',
  'enqueue pairs same course only',
  're-enqueue with another course moves the queue row',
  'arena_state leaks no answer key while active',
  'practice vs bot moves no coins, same clock and scoring',
  'second create while active gives ALREADY_IN_MATCH',
  'every picker course builds its own subject board or NO_QUESTIONS itself',
  'settle is idempotent',
];

if (process.argv.includes('--list')) {
  TESTS.forEach((t, i) => console.log((i + 1) + '. ' + t));
  console.log('arena-rules draft: ' + TESTS.length + ' tests (not run by --list)');
  process.exit(0);
}

assertTestTarget();
const env = loadEnv();
const URL = env.SUPABASE_TEST_URL;
const ANON = env.SUPABASE_TEST_PUBLISHABLE_KEY;
const SERVICE = env.SUPABASE_TEST_SECRET_KEY;
const admin = createClient(URL, SERVICE, { auth: { persistSession: false } });

const password = 'testpass123';
const uuid = () => crypto.randomUUID();
const results = [];
const log = (step, ok, detail = '') => {
  results.push({ step, ok });
  console.log((ok ? 'PASS' : 'FAIL') + '  ' + step + (detail ? ' - ' + detail : ''));
};
const users = [];
const matchIds = new Set();

async function makeUser(tag, seedSc = 100) {
  const email = 'arena-rules-' + tag + '-' + Date.now().toString().slice(-7) + '-' + Math.floor(Math.random() * 1e4) + '@test.local';
  const { data, error } = await admin.auth.admin.createUser({ email, password, email_confirm: true });
  if (error) throw new Error('createUser ' + tag + ': ' + error.message);
  const id = data.user.id;
  const pub = createClient(URL, ANON, { auth: { persistSession: false } });
  const { data: s, error: se } = await pub.auth.signInWithPassword({ email, password });
  if (se) throw new Error('signin ' + tag + ': ' + se.message);
  if (seedSc > 0) {
    const { error: scErr } = await admin.rpc('_sc_apply', {
      p_user_id: id, p_amount: seedSc, p_reason: 'e2e_arena_rules_seed', p_source: 'e2e',
      p_transaction_type: 'earn', p_ref_type: 'e2e', p_ref_id: uuid(),
      p_metadata: { e2e: true }, p_client_request_id: uuid(),
    });
    if (scErr) throw new Error('seed SC ' + tag + ': ' + scErr.message);
  }
  const { error: actErr } = await admin.from('profiles').update({ is_activated: true }).eq('id', id);
  if (actErr) throw new Error('activate ' + tag + ': ' + actErr.message);
  const user = { id, email, pub, token: s.session.access_token };
  users.push(user);
  return user;
}

// Raw REST RPC with the caller's token (same helper shape as e2e-arena.mjs).
const rpc = async (u, fn, params = {}) => {
  const res = await fetch(URL + '/rest/v1/rpc/' + fn, {
    method: 'POST',
    headers: { apikey: ANON, Authorization: 'Bearer ' + u.token, 'Content-Type': 'application/json', Accept: 'application/json' },
    body: JSON.stringify(params),
  });
  const text = await res.text();
  let data = null;
  let error = null;
  try { data = text.length ? JSON.parse(text) : null; } catch { error = { code: String(res.status), message: text.slice(0, 300) }; }
  if (!error && res.ok === false) error = { code: String(res.status), message: text.slice(0, 300) };
  return { data, error, http: res.status };
};

async function balance(userId) {
  const { data } = await admin.from('profiles').select('smart_coins').eq('id', userId).maybeSingle();
  return Number(data?.smart_coins || 0);
}
async function trackMatch(mid) { if (mid) matchIds.add(mid); return mid; }

async function cleanup() {
  for (const mid of matchIds) {
    try { await admin.from('competitive_matches').delete().eq('id', mid); } catch { /* ignore */ }
  }
  for (const u of users) {
    try { await admin.from('arena_queue').delete().eq('user_id', u.id); } catch { /* ignore */ }
    try { await admin.from('arena_invites').delete().or('from_user.eq.' + u.id + ',to_user.eq.' + u.id); } catch { /* ignore */ }
    try { await admin.auth.admin.deleteUser(u.id); } catch { /* ignore */ }
  }
}

const tests = [
  // 1. Old 5-arg call shape: revised signature has p_course DEFAULT NULL last
  // (migration-v120 arena_create_match :471-473), so this must reach core
  // validation (core :373 INVALID_COURSE), never an ambiguity error.
  async () => {
    const a = await makeUser('t1a');
    const b = await makeUser('t1b');
    const r = await rpc(a, 'arena_create_match', { p_mode: 'duel', p_stake: 2, p_opponent_id: b.id, p_bot: null, p_practice: false });
    return r.data?.error === 'INVALID_COURSE' && !r.error;
  },
  // 2. Unknown label and explicit NULL both INVALID_COURSE (core :373, lookup :72ish).
  async () => {
    const a = await makeUser('t2a');
    const b = await makeUser('t2b');
    const r1 = await rpc(a, 'arena_create_match', { p_mode: 'duel', p_stake: 2, p_opponent_id: b.id, p_bot: null, p_practice: false, p_course: 'Astrology' });
    const r2 = await rpc(a, 'arena_create_match', { p_mode: 'duel', p_stake: 2, p_opponent_id: b.id, p_bot: null, p_practice: false, p_course: null });
    return r1.data?.error === 'INVALID_COURSE' && r2.data?.error === 'INVALID_COURSE';
  },
  // 3. Trim+case-insensitive lookup (v120 _arena_course_subject VALUES lookup):
  // " fon " and "FON" both resolve to Foundation of Nursing and build a board.
  async () => {
    const a = await makeUser('t3a');
    const r1 = await rpc(a, 'arena_create_match', { p_mode: 'duel', p_stake: 0, p_opponent_id: null, p_bot: 'house', p_practice: true, p_course: ' fon ' });
    await trackMatch(r1.data?.matchId);
    const { data: row1 } = await admin.from('competitive_matches').select('course').eq('id', r1.data?.matchId).maybeSingle();
    const b = await makeUser('t3b');
    const r2 = await rpc(b, 'arena_create_match', { p_mode: 'duel', p_stake: 0, p_opponent_id: null, p_bot: 'house', p_practice: true, p_course: 'FON' });
    await trackMatch(r2.data?.matchId);
    return r1.data?.ok === true && (r1.data?.questions || []).length === 40 && row1?.course === 'FON' && r2.data?.ok === true && (r2.data?.questions || []).length === 40;
  },
  // 4. FON board: 40 distinct blitz ids, all subject FON, none in public.questions.
  // Board source+subject filter v120:124-141 (board), serve subject filter v120:160+.
  async () => {
    const a = await makeUser('t4a');
    const r = await rpc(a, 'arena_create_match', { p_mode: 'duel', p_stake: 0, p_opponent_id: null, p_bot: 'house', p_practice: true, p_course: 'FON' });
    const mid = await trackMatch(r.data?.matchId);
    const ids = (r.data?.questions || []).map((q) => q.id);
    const { data: blitz } = await admin.from('blitz_duel_questions').select('id,subject').in('id', ids);
    const { data: legacy } = await admin.from('questions').select('id').in('id', ids);
    return ids.length === 40 && new Set(ids).size === 40 && blitz.length === 40
      && blitz.every((x) => x.subject === 'Foundation of Nursing') && (legacy || []).length === 0 && !!mid;
  },
  // 4b. v124: two separate FON matches draw DIFFERENT boards. Before v124,
  // _arena_board ranked each tier by id and the quota pool equalled the board
  // size (8+12+12+8 = 40 = LIMIT), so every match repeated the same 40 questions.
  async () => {
    const a = await makeUser('t4ba');
    const b = await makeUser('t4bb');
    const r1 = await rpc(a, 'arena_create_match', { p_mode: 'duel', p_stake: 0, p_opponent_id: null, p_bot: 'house', p_practice: true, p_course: 'FON' });
    await trackMatch(r1.data?.matchId);
    const r2 = await rpc(b, 'arena_create_match', { p_mode: 'duel', p_stake: 0, p_opponent_id: null, p_bot: 'house', p_practice: true, p_course: 'FON' });
    await trackMatch(r2.data?.matchId);
    const ids1 = (r1.data?.questions || []).map((q) => q.id);
    const ids2 = (r2.data?.questions || []).map((q) => q.id);
    if (!(ids1.length === 40 && ids2.length === 40)) return false;
    const set2 = new Set(ids2);
    const overlap = ids1.filter((id) => set2.has(id)).length;
    return overlap < 40;
  },
  // 5. Invite match: one stored board, same ids/order for both players.
  // Replay/store core v120:410-432 (question_ids stored :439+).
  async () => {
    const a = await makeUser('t5a');
    const b = await makeUser('t5b');
    const inv = await rpc(a, 'arena_invite', { p_to_user: b.id, p_stake: 2, p_course: 'Medsurg' });
    const acc = await rpc(b, 'arena_invite_respond', { p_invite_id: inv.data?.inviteId, p_accept: true });
    const mid = await trackMatch(acc.data?.matchId);
    const sa = await rpc(a, 'arena_state', { p_match_id: mid });
    const sb = await rpc(b, 'arena_state', { p_match_id: mid });
    const { data: row } = await admin.from('competitive_matches').select('question_ids,course').eq('id', mid).maybeSingle();
    const idsA = (sa.data?.questions || []).map((q) => q.id);
    const idsB = (sb.data?.questions || []).map((q) => q.id);
    return JSON.stringify(idsA) === JSON.stringify(idsB) && idsA.length === 40
      && JSON.stringify(row?.question_ids) === JSON.stringify(idsA) && row?.course === 'Medsurg';
  },
  // 6. Pharmacology 0 rows: NO_QUESTIONS naming the course, no match, no coins.
  // Core board-null return v120:431; board guard v120:141.
  async () => {
    const a = await makeUser('t6a');
    const b = await makeUser('t6b');
    const before = await balance(a.id);
    const { count: beforeCount } = await admin.from('competitive_matches').select('id', { count: 'exact', head: true }).eq('creator_id', a.id);
    const r = await rpc(a, 'arena_create_match', { p_mode: 'duel', p_stake: 2, p_opponent_id: b.id, p_bot: null, p_practice: false, p_course: 'Pharmacology' });
    const after = await balance(a.id);
    const { count: afterCount } = await admin.from('competitive_matches').select('id', { count: 'exact', head: true }).eq('creator_id', a.id);
    return r.data?.error === 'NO_QUESTIONS' && r.data?.course === 'Pharmacology' && after === before && afterCount === beforeCount;
  },
  // 7. Respond takes course from invite only (v120:589 p_course=>v_inv.course);
  // the respond RPC has no course parameter to override with.
  async () => {
    const a = await makeUser('t7a');
    const b = await makeUser('t7b');
    const inv = await rpc(a, 'arena_invite', { p_to_user: b.id, p_stake: 2, p_course: 'Anatomy' });
    const acc = await rpc(b, 'arena_invite_respond', { p_invite_id: inv.data?.inviteId, p_accept: true });
    const mid = await trackMatch(acc.data?.matchId);
    const { data: row } = await admin.from('competitive_matches').select('course').eq('id', mid).maybeSingle();
    return row?.course === 'Anatomy';
  },
  // 8. Enqueue same-course only (partner predicate v120:515, lock key v120:~512).
  async () => {
    const a = await makeUser('t8a');
    const b = await makeUser('t8b');
    const c = await makeUser('t8c');
    const ra = await rpc(a, 'arena_enqueue', { p_mode: 'duel', p_stake: 2, p_format: 'blitz', p_course: 'FON' });
    const rb = await rpc(b, 'arena_enqueue', { p_mode: 'duel', p_stake: 2, p_format: 'blitz', p_course: 'Medsurg' });
    const { data: qA } = await admin.from('arena_queue').select('course').eq('user_id', a.id).maybeSingle();
    const rc = await rpc(c, 'arena_enqueue', { p_mode: 'duel', p_stake: 2, p_format: 'blitz', p_course: 'FON' });
    await trackMatch(rc.data?.matchId);
    const ok8 = ra.data?.queued === true && rb.data?.queued === true && qA?.course === 'FON' && !!rc.data?.matchId;
    // AG1 test-bug fix: b stays queued (Medsurg) after this test and would
    // pair with test 9's Medsurg re-enqueue. Leave the queue before returning.
    await rpc(b, 'arena_leave_queue', {});
    return ok8;
  },
  // 9. Re-enqueue different course: draft MOVES the queue row (upsert v120:521).
  async () => {
    const a = await makeUser('t9a');
    await rpc(a, 'arena_enqueue', { p_mode: 'duel', p_stake: 2, p_format: 'blitz', p_course: 'FON' });
    const r2 = await rpc(a, 'arena_enqueue', { p_mode: 'duel', p_stake: 2, p_format: 'blitz', p_course: 'Medsurg' });
    const { data: row } = await admin.from('arena_queue').select('course').eq('user_id', a.id).maybeSingle();
    await rpc(a, 'arena_leave_queue', {});
    return r2.data?.queued === true && row?.course === 'Medsurg';
  },
  // 10. Secrecy while active: serve output keys only (v120 _cm_serve_questions
  // build_object keys; no correct_answer/explanation on either branch).
  async () => {
    const a = await makeUser('t10a');
    const b = await makeUser('t10b');
    const inv = await rpc(a, 'arena_invite', { p_to_user: b.id, p_stake: 2, p_course: 'Medsurg' });
    const acc = await rpc(b, 'arena_invite_respond', { p_invite_id: inv.data?.inviteId, p_accept: true });
    const mid = await trackMatch(acc.data?.matchId);
    await rpc(a, 'arena_ready', { p_match_id: mid });
    await rpc(b, 'arena_ready', { p_match_id: mid });
    const st = await rpc(a, 'arena_state', { p_match_id: mid });
    const qs = st.data?.questions || [];
    // AG1 test-bug fix: v121 _arena_serve_questions also emits subject/topic
    // (both non-secret). Probe-verified keyset on a live match:
    // difficulty,id,index,options,question,questionType,subject,topic.
    const allowed = new Set(['index', 'id', 'difficulty', 'questionType', 'question', 'options', 'subject', 'topic']);
    return qs.length > 0 && qs.every((q) => Object.keys(q).every((k) => allowed.has(k)));
  },
  // 11. Practice: no coins move (shell forces stake 0 v120:478; core practice
  // v120:382-385; escrow only when stake>0), same duration as a human match
  // (durationSeconds from rules on both paths), scoring points = 1 iff correct.
  async () => {
    const a = await makeUser('t11a', 100);
    const before = await balance(a.id);
    const r = await rpc(a, 'arena_create_match', { p_mode: 'duel', p_stake: 2, p_opponent_id: null, p_bot: 'house', p_practice: true, p_course: 'Anatomy' });
    const mid = await trackMatch(r.data?.matchId);
    const after = await balance(a.id);
    await rpc(a, 'arena_ready', { p_match_id: mid });
    // AG1 test-bug fix: practice inserts status 'ready' (both ready flags
    // true) but the clock only opens via arena_start; arena_answer refuses
    // non-active matches (MATCH_NOT_ACTIVE). Start before answering.
    await rpc(a, 'arena_start', { p_match_id: mid });
    const st = await rpc(a, 'arena_state', { p_match_id: mid });
    const q0 = (st.data?.questions || r.data?.questions || [])[0];
    const ans = q0 ? await rpc(a, 'arena_answer', { p_match_id: mid, p_question_index: 0, p_selected: q0.options?.[0] ?? null, p_double: false, p_skipped: false }) : null;
    const scoringOk = ans?.data?.ok === true && ans.data.points === (ans.data.isCorrect ? 1 : 0);
    return r.data?.ok === true && r.data?.escrowed === 0 && after === before && Number(r.data?.durationSeconds) > 0 && scoringOk;
  },
  // 12. Second create while active (DIFFERENT opponent/course, so the replay
  // path at v120:417-421 does not return the same match): ALREADY_IN_MATCH
  // at v120:426 and the active match row is unchanged.
  async () => {
    const a = await makeUser('t12a');
    const b = await makeUser('t12b');
    const c = await makeUser('t12c');
    const inv = await rpc(a, 'arena_invite', { p_to_user: b.id, p_stake: 2, p_course: 'FON' });
    const acc = await rpc(b, 'arena_invite_respond', { p_invite_id: inv.data?.inviteId, p_accept: true });
    const mid = await trackMatch(acc.data?.matchId);
    const { data: before } = await admin.from('competitive_matches').select('id,status,question_ids').eq('id', mid).maybeSingle();
    const r = await rpc(a, 'arena_create_match', { p_mode: 'duel', p_stake: 2, p_opponent_id: c.id, p_bot: null, p_practice: false, p_course: 'Medsurg' });
    const { data: afterRow } = await admin.from('competitive_matches').select('id,status,question_ids').eq('id', mid).maybeSingle();
    return r.data?.error === 'ALREADY_IN_MATCH'
      && JSON.stringify(before) === JSON.stringify(afterRow);
  },
  // 13. Every picker course is playable as itself or refuses by name:
  // practice-create per COURSES label (src/data/courses.js:1) must either
  // build a 40-board drawn only from the manifest-mapped subject
  // (scripts/dev/1v1-bank-manifest.json) or return NO_QUESTIONS with
  // course === label (v120 core board-null path). No silent mismatch.
  async () => {
    const manifest = JSON.parse(fs.readFileSync(path.join(process.cwd(), 'scripts/dev/1v1-bank-manifest.json'), 'utf8'));
    const subjByLabel = Object.fromEntries((manifest.courses || []).map((c) => [c.label, c.subject]));
    for (const label of COURSES) {
      const u = await makeUser('t13' + label.replace(/[^a-z]/gi, '').toLowerCase());
      const r = await rpc(u, 'arena_create_match', { p_mode: 'duel', p_stake: 0, p_opponent_id: null, p_bot: 'house', p_practice: true, p_course: label });
      if (r.data?.ok) {
        const ids = (r.data?.questions || []).map((q) => q.id);
        await trackMatch(r.data?.matchId);
        const { data: rows } = await admin.from('blitz_duel_questions').select('id,subject').in('id', ids);
        if (!(ids.length === 40 && new Set(ids).size === 40 && rows.length === 40 && rows.every((x) => x.subject === subjByLabel[label]))) return false;
      } else if (!(r.data?.error === 'NO_QUESTIONS' && r.data?.course === label)) {
        return false;
      }
    }
    return true;
  },
  // 14. Settle-once (AH0): a staked human-vs-human match settles exactly
  // once. Match 1 settles by forfeit; every second-settle path the app can
  // reach (arena_settle both sessions, forfeit again, answer after
  // completion, arena_state/sweep, direct _arena_resolve via service role)
  // must change nothing: balances, duels rows and ledger sums frozen.
  // Match 2 races forfeit vs settle concurrently; exactly one duels pair
  // and one delta set may land. Ledger per user must net to balance.
  async () => {
    const a = await makeUser('t14a');
    const b = await makeUser('t14b');
    const ledgerSum = async (uid) => {
      const { data } = await admin.from('smart_coin_ledger').select('amount').eq('user_id', uid);
      return (data || []).reduce((s, r) => s + Number(r.amount || 0), 0);
    };
    const duelsFor = async (exclude) => {
      const { data } = await admin.from('duels').select('user_id,outcome,delta,client_request_id').in('user_id', [a.id, b.id]);
      return (data || []).filter((r) => !exclude || !exclude.has(r.client_request_id));
    };
    const snap = async () => ({
      balA: await balance(a.id), balB: await balance(b.id),
      ledA: await ledgerSum(a.id), ledB: await ledgerSum(b.id),
      duels: await duelsFor(null),
    });
    const sameSnap = (x, y) => x.balA === y.balA && x.balB === y.balB && x.ledA === y.ledA && x.ledB === y.ledB
      && x.duels.length === y.duels.length
      && x.duels.every((r) => y.duels.some((q) => q.client_request_id === r.client_request_id));

    // Match 1: settle by forfeit, then hammer every second-settle path.
    const inv = await rpc(a, 'arena_invite', { p_to_user: b.id, p_stake: 2, p_course: 'FON' });
    const acc = await rpc(b, 'arena_invite_respond', { p_invite_id: inv.data?.inviteId, p_accept: true });
    const mid = await trackMatch(acc.data?.matchId);
    await rpc(a, 'arena_ready', { p_match_id: mid });
    await rpc(b, 'arena_ready', { p_match_id: mid });
    await rpc(a, 'arena_start', { p_match_id: mid });
    const ff = await rpc(b, 'arena_forfeit', { p_match_id: mid });
    if (!(ff.data?.ok === true)) return false;
    const after1 = await snap();
    if (!(after1.duels.length === 2 && after1.balA >= 0 && after1.balB >= 0)) return false;
    await rpc(a, 'arena_settle', { p_match_id: mid });
    await rpc(b, 'arena_settle', { p_match_id: mid });
    await rpc(a, 'arena_forfeit', { p_match_id: mid });
    await rpc(b, 'arena_answer', { p_match_id: mid, p_question_index: 0, p_selected: 'x', p_double: false, p_skipped: false });
    await rpc(a, 'arena_state', { p_match_id: mid });
    await admin.rpc('_arena_resolve', { p_match_id: mid, p_reason: 'time', p_leaver: null, p_actor: a.id, p_force: false });
    const after1b = await snap();
    if (!sameSnap(after1, after1b)) return false;
    const match1Keys = new Set(after1.duels.map((r) => r.client_request_id));

    // Match 2: concurrent settle attempts (forfeit vs settle same moment).
    const inv2 = await rpc(a, 'arena_invite', { p_to_user: b.id, p_stake: 2, p_course: 'Medsurg' });
    const acc2 = await rpc(b, 'arena_invite_respond', { p_invite_id: inv2.data?.inviteId, p_accept: true });
    const mid2 = await trackMatch(acc2.data?.matchId);
    await rpc(a, 'arena_ready', { p_match_id: mid2 });
    await rpc(b, 'arena_ready', { p_match_id: mid2 });
    await rpc(a, 'arena_start', { p_match_id: mid2 });
    await Promise.all([
      rpc(b, 'arena_forfeit', { p_match_id: mid2 }),
      rpc(a, 'arena_settle', { p_match_id: mid2 }),
    ]);
    const after2 = await snap();
    const newRows = after2.duels.filter((r) => !match1Keys.has(r.client_request_id));
    if (!(newRows.length === 2 && after2.balA >= 0 && after2.balB >= 0)) return false;
    // Second attempts after completion (incl. forfeit-after-complete) frozen.
    await rpc(a, 'arena_settle', { p_match_id: mid2 });
    await rpc(b, 'arena_forfeit', { p_match_id: mid2 });
    const after2b = await snap();
    if (!sameSnap(after2, after2b)) return false;
    // Ledger nets to balances (seed 100 + holds/releases, nothing created/lost silently).
    return after2b.ledA === after2b.balA && after2b.ledB === after2b.balB && after2b.duels.length === 4;
  },
];

let failed = 0;
try {
  for (let i = 0; i < tests.length; i++) {
    try {
      const ok = await tests[i]();
      log(TESTS[i], ok === true, ok === true ? '' : 'assertion false');
      if (ok !== true) failed += 1;
    } catch (e) {
      log(TESTS[i], false, String(e && e.message || e).slice(0, 160));
      failed += 1;
    }
  }
} finally {
  await cleanup();
}
console.log((tests.length - failed) + ' passed, ' + failed + ' failed, ' + tests.length + ' total');
process.exit(failed ? 1 : 0);
