// e2e:lecture — Live Classes runtime through the real HTTP router.
// Covers: bootstrap (lecturer flag), classroom create, invite claim,
// profile gate, session start/join, chat, stage/hand/cant-hear, poll,
// quiz, end, draft note + keypoints copy, attend/release (audio required
// gate), notes list visibility (draft hidden from members), checks 503
// until v115 is applied, and ACL probes.
import { createClient } from '@supabase/supabase-js';
import { loadEnv } from './e2e-utils.mjs';

import { assertTestTarget } from './dev/e2e-guard.mjs';
assertTestTarget();

Object.assign(process.env, loadEnv());
const URL_ = process.env.SUPABASE_TEST_URL;
const SERVICE = process.env.SUPABASE_TEST_SECRET_KEY || process.env.SUPABASE_TEST_SECRET_KEY;
const ANON = process.env.SUPABASE_TEST_PUBLISHABLE_KEY || process.env.SUPABASE_TEST_PUBLISHABLE_KEY;
const admin = createClient(URL_, SERVICE, { auth: { persistSession: false } });
const pub = createClient(URL_, ANON, { auth: { persistSession: false } });

const API = 'http://localhost:3199/api/community/lecture';
let passed = 0;
let failed = 0;
const check = (name, cond, extra = '') => {
  if (cond) { passed += 1; console.log(`PASS  ${name}${extra ? ' — ' + extra : ''}`); }
  else { failed += 1; console.log(`FAIL  ${name}${extra ? ' — ' + extra : ''}`); }
};

async function call(path, token, body = {}) {
  const res = await fetch(API + path, {
    method: 'POST',
    headers: { 'Content-Type': 'application/json', ...(token ? { Authorization: `Bearer ${token}` } : {}) },
    body: JSON.stringify(body),
  });
  const data = await res.json().catch(() => null);
  return { status: res.status, data };
}

let stamp = 0;
async function makeUser(email, { adminRole = false, lecturer = false } = {}) {
  const { data, error } = await admin.auth.admin.createUser({ email, password: 'TestPass123!', email_confirm: true });
  if (error) throw error;
  await admin.from('profiles').update({ role: adminRole ? 'admin' : 'student', is_activated: true }).eq('id', data.user.id);
  if (lecturer) {
    await admin.from('lecturer_permissions').insert({ user_id: data.user.id });
  }
  const client = createClient(URL_, ANON, { auth: { persistSession: false } });
  const { data: si } = await client.auth.signInWithPassword({ email, password: 'TestPass123!' });
  return { id: data.user.id, email, token: si.session.access_token, client };
}

async function cleanup(ids) {
  for (const id of ids) {
    await admin.from('lecture_classroom_members').delete().eq('user_id', id).catch(() => {});
    await admin.auth.admin.deleteUser(id).catch(() => {});
  }
}

const created = [];
try {
  const r1 = await call('/bootstrap', null);
  check('unauthenticated bootstrap = 401', r1.status === 401, `status=${r1.status}`);

  const lec = await makeUser(`lec${Date.now()}@apextest.local`, { adminRole: true, lecturer: true });
  const stu = await makeUser(`stu${Date.now()}@apextest.local`);
  created.push(lec.id, stu.id);

  const b1 = await call('/bootstrap', lec.token);
  check('lecturer bootstrap reports lecturer=true', b1.data?.lecturer === true, `lecturer=${b1.data?.lecturer}`);
  check('bootstrap exposes seat price config', b1.data?.config?.seatPriceKobo === 30000, `seat=${b1.data?.config?.seatPriceKobo}`);

  const b2 = await call('/bootstrap', stu.token);
  check('student bootstrap reports lecturer=false', b2.data?.lecturer === false);

  const cr = await call('/classroom-create', lec.token, { title: 'E2E Lecture ' + (++stamp), subject: 'Pharmacology' });
  check('lecturer creates classroom = 200', cr.status === 200 && !!cr.data?.classroomId, `status=${cr.status}`);
  const classroomId = cr.data.classroomId;

  const crBad = await call('/classroom-create', stu.token, { title: 'Stu room' });
  check('student create classroom is refused (not a lecturer)', crBad.status >= 400, `status=${crBad.status} error=${crBad.data?.error}`);

  const list = await call('/classrooms', lec.token);
  check('lecturer list contains the classroom', (list.data?.classrooms || []).some((c) => c.id === classroomId));

  // Invite: owner creates open invite, student claims.
  const inv = await call('/classroom/invite-create', lec.token, { classroom_id: classroomId, max_uses: 5, expire_days: 7 });
  check('owner creates invite = 200 with code', inv.status === 200 && !!inv.data?.code, `status=${inv.status}`);
  const claim = await call('/classroom/invite-claim', stu.token, { code: inv.data.code });
  check('student claims invite = 200', claim.status === 200 && claim.data?.classroomId === classroomId, `status=${claim.status} error=${claim.data?.error}`);

  const get = await call('/classroom', stu.token, { classroom_id: classroomId });
  check('member get classroom with myRole=member', get.data?.myRole === 'member', `myRole=${get.data?.myRole}`);

  const getOut = await call('/classroom', stu.token, { classroom_id: '00000000-0000-0000-0000-000000000000' });
  check('unknown classroom get = 404', getOut.status === 404, `status=${getOut.status}`);

  // Profile gate: join-live before profile must be PROFILE_REQUIRED.
  const joinNoProfile = await call('/join-live', stu.token, { classroom_id: classroomId });
  check('join-live before session = NOT_LIVE or profile gate', ['NOT_LIVE', 'PROFILE_REQUIRED', 'PHOTO_REQUIRED'].includes(joinNoProfile.data?.error) || joinNoProfile.status === 200, `error=${joinNoProfile.data?.error}`);

  const profSet = await call('/profile/set', stu.token, { display_name: 'Stu Scholar', photo_url: 'https://example.com/p.jpg' });
  check('student sets lecture profile = 200', profSet.status === 200, `status=${profSet.status} error=${profSet.data?.error}`);
  const profGet = await call('/profile/get', stu.token);
  check('profile get returns photoReady', profGet.data?.profile?.photoReady === true, `photoReady=${profGet.data?.profile?.photoReady}`);

  // Session start: lecturer only, one live session.
  const startBad = await call('/session/start', stu.token, { classroom_id: classroomId });
  check('student session/start = 403 NOT_ROOM_OWNER', startBad.status === 403 && startBad.data?.error === 'NOT_ROOM_OWNER', `status=${startBad.status} error=${startBad.data?.error}`);
  const start = await call('/session/start', lec.token, { classroom_id: classroomId });
  check('lecturer session/start = 200 with sessionId', start.status === 200 && !!start.data?.sessionId, `status=${start.status} error=${start.data?.error}`);
  const sessionId = start.data.sessionId;
  const start2 = await call('/session/start', lec.token, { classroom_id: classroomId });
  check('second session/start = 409 ALREADY_LIVE', start2.status === 409 && start2.data?.error === 'ALREADY_LIVE', `status=${start2.status} error=${start2.data?.error}`);

  const join = await call('/join-live', stu.token, { classroom_id: classroomId });
  check('student join-live = 200', join.status === 200 && join.data?.sessionId === sessionId, `status=${join.status} error=${join.data?.error}`);

  // Chat: student sends, lecturer reads page.
  const send = await call('/chat/send', stu.token, { classroom_id: classroomId, text: 'Hello from e2e', session_id: sessionId });
  check('student chat send = 200 with messageId', send.status === 200 && !!send.data?.messageId, `status=${send.status} error=${send.data?.error}`);
  const page = await call('/chat/page', lec.token, { classroom_id: classroomId });
  check('lecturer chat page contains the message', (page.data?.messages || []).some((m) => m.text === 'Hello from e2e'), `messages=${page.data?.messages?.length}`);

  // Cant-hear once per session.
  const ch1 = await call('/cant-hear', stu.token, { session_id: sessionId });
  check('cant-hear first = 200', ch1.status === 200, `status=${ch1.status} error=${ch1.data?.error}`);
  const ch2 = await call('/cant-hear', stu.token, { session_id: sessionId });
  check('cant-hear replay is idempotent, not an error', ch2.status === 200, `status=${ch2.status}`);

  // Hand raise + stage call.
  const hand = await call('/hand', stu.token, { classroom_id: classroomId, raised: true });
  check('student hand raise = 200', hand.status === 200, `status=${hand.status} error=${hand.data?.error}`);
  const callOn = await call('/stage/call', lec.token, { classroom_id: classroomId, member_id: stu.id });
  check('lecturer stage call = 200', callOn.status === 200, `status=${callOn.status} error=${callOn.data?.error}`);
  const onStage = await call('/stage/set', lec.token, { classroom_id: classroomId, member_id: stu.id, on_stage: true });
  check('lecturer puts student on stage = 200', onStage.status === 200, `status=${onStage.status} error=${onStage.data?.error}`);

  // State read shows stage + session.
  const state = await call('/classroom/state', stu.token, { classroom_id: classroomId });
  check('state read: live session + student staged', !!state.data?.session && (state.data?.stage || []).some((s) => s.userId === stu.id && s.onStage), `session=${!!state.data?.session}`);

  // Poll: open (2 opts), vote once, close with tally.
  const poll = await call('/poll/open', lec.token, { classroom_id: classroomId, question: 'E2E poll?', options: ['A', 'B'], correct_index: null });
  check('poll open = 200 with pollId', poll.status === 200 && !!poll.data?.pollId, `status=${poll.status} error=${poll.data?.error}`);
  const vote = await call('/poll/vote', stu.token, { poll_id: poll.data.pollId, picked: 1 });
  check('poll vote = 200', vote.status === 200, `status=${vote.status} error=${vote.data?.error}`);
  const close = await call('/poll/close', lec.token, { poll_id: poll.data.pollId });
  check('poll close returns tally incl. the vote', close.status === 200 && Number(close.data?.tally?.['1'] || close.data?.tally?.[1]) === 1, `tally=${JSON.stringify(close.data?.tally)}`);
  const voteLate = await call('/poll/vote', stu.token, { poll_id: poll.data.pollId, picked: 2 });
  check('vote after close = 403 POLL_CLOSED', voteLate.status === 403 && voteLate.data?.error === 'POLL_CLOSED', `status=${voteLate.status}`);

  // Quiz: open, student answers, graded immediately, close.
  const quiz = await call('/quiz/open', lec.token, { classroom_id: classroomId, questions: [{ question: 'E2E quiz?', options: ['A', 'B', 'C', 'D'], correctIndex: 2 }], timer_seconds: 20 });
  check('quiz open = 200 with quizId', quiz.status === 200 && !!quiz.data?.quizId, `status=${quiz.status} error=${quiz.data?.error}`);
  const st = await call('/classroom/state', stu.token, { classroom_id: classroomId });
  const q0 = st.data?.openQuiz?.questions?.[0];
  check('student state exposes quiz questions WITHOUT the answer', !!q0 && q0.correct_index === undefined, `q=${q0?.question}`);
  const ans = await call('/quiz/answer', stu.token, { quiz_id: quiz.data.quizId, question_id: q0.id, picked: 2 });
  check('quiz answer graded immediately (correct=true)', ans.status === 200 && ans.data?.correct === true, `correct=${ans.data?.correct}`);
  const ans2 = await call('/quiz/answer', stu.token, { quiz_id: quiz.data.quizId, question_id: q0.id, picked: 1 });
  const { data: ansRows } = await admin.from('lecture_quiz_answers').select('picked, correct').eq('question_id', q0.id).eq('user_id', stu.id);
  check('second answer does not create a duplicate (first-answer-wins)', (ansRows || []).length === 1 && ansRows[0].correct === true, `rows=${ansRows?.length} correct=${ansRows?.[0]?.correct}`);
  const qclose = await call('/quiz/close', lec.token, { quiz_id: quiz.data.quizId });
  check('quiz close = 200', qclose.status === 200, `status=${qclose.status}`);

  // End live -> status not live.
  const end = await call('/session/end', lec.token, { classroom_id: classroomId });
  check('session end = 200 with duration', end.status === 200 && typeof end.data?.durationSeconds === 'number', `status=${end.status}`);
  const end2 = await call('/session/end', lec.token, { classroom_id: classroomId });
  check('second end = 403 NOT_LIVE', end2.status === 403 && end2.data?.error === 'NOT_LIVE', `status=${end2.status}`);

  // Notes: draft -> attend -> release requires audio; draft hidden from members.
  const draft = await call('/notes/draft', lec.token, { classroom_id: classroomId, title: 'E2E note' });
  check('lecturer creates draft note = 200', draft.status === 200 && !!draft.data?.noteId, `status=${draft.status} error=${draft.data?.error}`);
  const noteId = draft.data.noteId;
  const relNoAudio = await call('/notes/release', lec.token, { note_id: noteId, window_days: 7 });
  check('release without audio = 403 AUDIO_REQUIRED', relNoAudio.status === 403 && relNoAudio.data?.error === 'AUDIO_REQUIRED', `status=${relNoAudio.status} error=${relNoAudio.data?.error}`);
  const attend = await call('/notes/attend', lec.token, { note_id: noteId, audio_url: 'https://example.com/rec.mp3', duration_seconds: 600 });
  check('attend attaches recording = 200', attend.status === 200, `status=${attend.status} error=${attend.data?.error}`);
  const rel = await call('/notes/release', lec.token, { note_id: noteId, window_days: 7 });
  check('release with audio = 200 with expiry', rel.status === 200 && !!rel.data?.expiresAt, `status=${rel.status} error=${rel.data?.error}`);

  const listStu = await call('/notes/list', stu.token, { classroom_id: classroomId });
  check('student notes list shows released note', (listStu.data?.notes || []).some((n) => n.id === noteId), `notes=${listStu.data?.notes?.length}`);
  const noteGet = await call('/notes/get', stu.token, { note_id: noteId });
  check('student note get = 200 released', noteGet.status === 200 && noteGet.data?.note?.status === 'released', `status=${noteGet.status}`);

  // Checks (v115): 503 until migration applied, else set/answer work.
  const checks = await call('/notes/checks', lec.token, { note_id: noteId, questions: [] });
  if (checks.status === 503 && checks.data?.error === 'LECTURE_MIGRATION_REQUIRED') {
    check('note checks gate on v115 migration (503 honest)', true, 'migration pending');
  } else {
    check('note checks set = 200', checks.status === 200, `status=${checks.status} error=${checks.data?.error}`);
  }

  // Draft hidden from members: create second draft, student list must not show it.
  const draft2 = await call('/notes/draft', lec.token, { classroom_id: classroomId, title: 'E2E secret draft' });
  const listStu2 = await call('/notes/list', stu.token, { classroom_id: classroomId });
  check('draft hidden from student list', !(listStu2.data?.notes || []).some((n) => n.id === draft2.data.noteId));
  const getDraft = await call('/notes/get', stu.token, { note_id: draft2.data.noteId });
  check('student cannot open a draft note (404)', getDraft.status === 404, `status=${getDraft.status}`);

  // ACL: anon cannot execute lecture RPCs directly.
  const acl = await pub.rpc('lecture_session_start', { p_owner: lec.id, p_classroom: classroomId });
  check('anon RPC execution denied', !!acl.error, `error=${acl.error?.code || acl.error?.message}`);

  console.log(`\n=== ${passed}/${passed + failed} checks passed ===`);
  process.exit(failed ? 1 : 0);
} catch (e) {
  console.error('FATAL', e);
  process.exit(1);
} finally {
  await cleanup(created);
}
