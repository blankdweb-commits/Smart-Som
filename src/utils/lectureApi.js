// Client helper for the Live Classes router (/api/community/lecture/*).
// Every call is authenticated; apiFetch refreshes the session once on a 401
// and replays, so an expiring access token self-heals. All handlers are
// server-authoritative: the server derives the caller from the bearer token
// and re-checks ownership/membership inside the SECURITY DEFINER RPCs.
import { authHeaders } from './apiHeaders';
import { apiFetch } from './apexFetch';

export async function lectureApi(session, path, body = {}) {
  return apiFetch(`/community/lecture${path}`, {
    method: 'POST',
    headers: authHeaders(session, { json: true }),
    token: session?.access_token,
    body,
  });
}

export const lectureBootstrap = (session) => lectureApi(session, '/bootstrap', {});
export const classroomCreate = (session, payload) => lectureApi(session, '/classroom-create', payload);
export const classroomsList = (session) => lectureApi(session, '/classrooms', {});
export const classroomGet = (session, classroomId) => lectureApi(session, '/classroom', { classroom_id: classroomId });
export const classroomMembers = (session, classroomId) => lectureApi(session, '/classroom/members', { classroom_id: classroomId });
export const classroomState = (session, classroomId) => lectureApi(session, '/classroom/state', { classroom_id: classroomId });
export const classroomLeave = (session, classroomId) => lectureApi(session, '/classroom/leave', { classroom_id: classroomId });
export const classroomSetMember = (session, classroomId, memberId, action) =>
  lectureApi(session, '/classroom/member-set', { classroom_id: classroomId, member_id: memberId, action });
export const classroomSetWindow = (session, classroomId, days) =>
  lectureApi(session, '/classroom/window', { classroom_id: classroomId, replay_window_days: days });
export const classroomSetStatus = (session, classroomId, status) =>
  lectureApi(session, '/classroom/status', { classroom_id: classroomId, status });
export const inviteCreate = (session, classroomId, maxUses, expireDays) =>
  lectureApi(session, '/classroom/invite-create', { classroom_id: classroomId, max_uses: maxUses ?? null, expire_days: expireDays ?? null });
export const inviteRevoke = (session, classroomId, code) =>
  lectureApi(session, '/classroom/invite-revoke', { classroom_id: classroomId, code });
export const inviteClaim = (session, code) => lectureApi(session, '/classroom/invite-claim', { code });
export const classroomCancel = (session, classroomId, reason) =>
  lectureApi(session, '/classroom/cancel', { classroom_id: classroomId, reason: reason || null });
export const classroomRefund = (session, classroomId) =>
  lectureApi(session, '/classroom/refund', { classroom_id: classroomId });

export const profileGet = (session) => lectureApi(session, '/profile/get', {});
export const profileSet = (session, displayName, photoUrl) =>
  lectureApi(session, '/profile/set', { display_name: displayName, photo_url: photoUrl || null });

export const sessionStart = (session, classroomId) => lectureApi(session, '/session/start', { classroom_id: classroomId });
export const sessionEnd = (session, classroomId) => lectureApi(session, '/session/end', { classroom_id: classroomId });
export const joinLive = (session, classroomId) => lectureApi(session, '/join-live', { classroom_id: classroomId });
export const presenceSet = (session, classroomId, online) =>
  lectureApi(session, '/presence', { classroom_id: classroomId, online: online === true });

export const chatPage = (session, classroomId, { sessionId, before, limit } = {}) =>
  lectureApi(session, '/chat/page', {
    classroom_id: classroomId,
    session_id: sessionId || null,
    before: before ?? null,
    limit: limit ?? 40,
  });
export const chatSend = (session, classroomId, text, { sessionId, offsetSeconds } = {}) =>
  lectureApi(session, '/chat/send', {
    classroom_id: classroomId,
    text,
    session_id: sessionId || null,
    offset_seconds: offsetSeconds ?? null,
  });

export const stageSet = (session, classroomId, memberId, { onStage, muted } = {}) =>
  lectureApi(session, '/stage/set', { classroom_id: classroomId, member_id: memberId, on_stage: onStage ?? null, muted: muted ?? null });
export const stageClear = (session, classroomId) => lectureApi(session, '/stage/clear', { classroom_id: classroomId });
export const stageCall = (session, classroomId, memberId) => lectureApi(session, '/stage/call', { classroom_id: classroomId, member_id: memberId });
export const handSet = (session, classroomId, raised) => lectureApi(session, '/hand', { classroom_id: classroomId, raised: raised === true });
export const cantHear = (session, sessionId) => lectureApi(session, '/cant-hear', { session_id: sessionId });
export const markKeyPoint = (session, classroomId, sessionId, text) =>
  lectureApi(session, '/mark', { classroom_id: classroomId, session_id: sessionId, text });

export const pollOpen = (session, classroomId, question, options, correctIndex) =>
  lectureApi(session, '/poll/open', { classroom_id: classroomId, question, options, correct_index: correctIndex ?? null });
export const pollVote = (session, pollId, picked) => lectureApi(session, '/poll/vote', { poll_id: pollId, picked });
export const pollClose = (session, pollId) => lectureApi(session, '/poll/close', { poll_id: pollId });

export const quizOpen = (session, classroomId, questions, timerSeconds) =>
  lectureApi(session, '/quiz/open', { classroom_id: classroomId, questions, timer_seconds: timerSeconds ?? null });
export const quizAnswer = (session, quizId, questionId, picked, latencyMs) =>
  lectureApi(session, '/quiz/answer', { quiz_id: quizId, question_id: questionId, picked, latency_ms: latencyMs ?? null });
export const quizClose = (session, quizId) => lectureApi(session, '/quiz/close', { quiz_id: quizId });

export const notesList = (session, classroomId) => lectureApi(session, '/notes/list', { classroom_id: classroomId });
export const noteGet = (session, noteId) => lectureApi(session, '/notes/get', { note_id: noteId });
export const noteDraft = (session, classroomId, title) => lectureApi(session, '/notes/draft', { classroom_id: classroomId, title: title || '' });
export const noteAttend = (session, noteId, audioUrl, durationSeconds) =>
  lectureApi(session, '/notes/attend', { note_id: noteId, audio_url: audioUrl, duration_seconds: durationSeconds });
export const noteRelease = (session, noteId, windowDays) => lectureApi(session, '/notes/release', { note_id: noteId, window_days: windowDays });
export const keypointSet = (session, noteId, offsetSeconds, text) =>
  lectureApi(session, '/notes/keypoint', { note_id: noteId, offset_seconds: offsetSeconds, text });
export const transcriptCorrect = (session, noteId, lineNo, text) =>
  lectureApi(session, '/notes/transcript', { note_id: noteId, line_no: lineNo, text });
export const noteQuestion = (session, noteId, offsetSeconds, kind, question) =>
  lectureApi(session, '/notes/question', { note_id: noteId, offset_seconds: offsetSeconds, kind, question });
export const listenTick = (session, noteId, seconds) => lectureApi(session, '/notes/listen', { note_id: noteId, seconds });
export const noteAttempt = (session, noteId, score, total, clientRequestId) =>
  lectureApi(session, '/notes/attempt', { note_id: noteId, score, total, client_request_id: clientRequestId });
export const checkSet = (session, noteId, questions) => lectureApi(session, '/notes/checks', { note_id: noteId, questions });
export const checkAnswer = (session, questionId, picked) => lectureApi(session, '/notes/check-answer', { question_id: questionId, picked });

export const LECTURE_ERROR_COPY = {
  LECTURE_MIGRATION_REQUIRED: 'Live Classes backend is not applied yet.',
  LECTURE_BACKEND_UNAVAILABLE: 'Live Classes backend is unavailable. Please retry.',
  ALREADY_LIVE: 'A live session already exists for this classroom.',
  NOT_LIVE: 'No live session is running.',
  STAGE_FULL: 'The stage is full. Remove someone to free a slot.',
  RATE_LIMITED: 'Too many messages. Slow down a moment.',
  POLL_ALREADY_OPEN: 'A poll is already open.',
  POLL_CLOSED: 'That poll is closed.',
  QUIZ_CLOSED: 'That quiz is closed.',
  NOTE_ALREADY_RELEASED: 'That note is already released.',
  AUDIO_REQUIRED: 'Attach the recording before releasing this note.',
  WINDOW_EXPIRED: 'The replay window for this note has ended.',
  NO_REENTRY: 'You were removed from this classroom and cannot re-enter.',
  PROFILE_REQUIRED: 'Set up your lecture profile first.',
  PHOTO_REQUIRED: 'Add a profile photo before joining live.',
  NETWORK: 'Could not reach the server. Check your connection and retry.',
  AUTH_EXPIRED: 'Your session has expired. Sign in again and retry.',
  AUTH_NOT_READY: 'You need to be signed in.',
};

export const lectureError = (err) => {
  const code = err?.code || err?.data?.error || 'REQUEST_FAILED';
  const message = err?.data?.message || LECTURE_ERROR_COPY[code] || err?.message || 'Something went wrong. Please retry.';
  return { code, message };
};
