// ============================================================
// api/_lecture.js — LIVE CLASSES support module (not a Vercel
// function; underscore files are intentionally not deployed).
//
// Dispatched from api/community.js for every /lecture/* route so the
// 12-function Vercel Hobby cap stays intact. Mirror of the blitz/PIN
// support modules: every handler receives the request AFTER
// authorizeRequest has resolved auth.user, and every privileged action is
// enforced again inside the SECURITY DEFINER SQL (the API only ever passes
// the caller uuid it verified from the bearer token — never a client value).
//
// Money: seat bundles are granted ONLY in api/verify-payment.js and
// api/payments-webhook.js through lecture_classroom_grant_bundle.
//
// LE-0 ethic — every refusal is { error: CODE, message: humanText } and is
// logged with the code, the status and the caller id ONLY.
// ============================================================

import { getSupabaseAdmin } from './_utils.js';

// Config keys the client may see. Everything else in server_config stays
// server-private (wallet, arena, offers…).
const LECTURE_CONFIG_WHITELIST = {
  seat_price_kobo: 'seatPriceKobo',
  max_seats_per_bundle: 'maxSeatsPerBundle',
  replay_window_days: 'replayWindowDays',
  max_replay_window_days: 'maxReplayWindowDays',
  invite_max_uses: 'inviteMaxUses',
};

function codeStatus(code) {
  switch (code) {
    case 'INVALID_REQUEST':
    case 'INVALID_TITLE':
    case 'INVALID_SUBJECT':
    case 'INVALID_DESCRIPTION':
    case 'INVALID_PRICE':
    case 'INVALID_WINDOW':
    case 'INVALID_STATUS':
    case 'INVALID_MAX_USES':
    case 'INVALID_EXPIRY':
    case 'INVALID_SEAT_COUNT':
    case 'INVALID_CODE':
    case 'INVITE_EXPIRED':
      return 400;
    case 'INVITE_REVOKED':
    case 'NO_SEATS_LEFT':
    case 'NOT_A_MEMBER':
    case 'NOT_ROOM_OWNER':
    case 'OWNER_TARGET':
    case 'LECTURER_PERMISSION_REQUIRED':
    case 'CLASSROOM_UNAVAILABLE':
    case 'CLASSROOM_ARCHIVED':
    case 'UNAUTHENTICATED':
    case 'NOT_LIVE':
    case 'AUDIO_REQUIRED':
    case 'NO_REENTRY':
    case 'PROFILE_REQUIRED':
    case 'PHOTO_REQUIRED':
    case 'POLL_CLOSED':
    case 'QUIZ_CLOSED':
    case 'NOTE_ALREADY_RELEASED':
    case 'WINDOW_EXPIRED':
      return 403;
    case 'ALREADY_LIVE':
    case 'STAGE_FULL':
    case 'POLL_ALREADY_OPEN':
    case 'RATE_LIMITED':
      return 409;
    case 'NOT_FOUND':
    case 'SESSION_NOT_FOUND':
    case 'POLL_NOT_FOUND':
    case 'QUIZ_NOT_FOUND':
    case 'QUESTION_NOT_FOUND':
    case 'NOTE_NOT_FOUND':
      return 404;
    default:
      return 500;
  }
}

const CODE_MESSAGES = {
  INVALID_REQUEST: 'That request is invalid.',
  INVALID_TITLE: 'Classroom title must be 3–120 characters.',
  INVALID_SUBJECT: 'Subject is too long (120 characters max).',
  INVALID_DESCRIPTION: 'Description is too long (800 characters max).',
  INVALID_PRICE: 'Seat price is out of range.',
  INVALID_WINDOW: 'Replay window must be between 1 and 90 days.',
  INVALID_STATUS: 'Status must be active or archived.',
  INVALID_MAX_USES: 'Max uses is out of range.',
  INVALID_EXPIRY: 'Expiry must be between 1 and 365 days.',
  INVALID_SEAT_COUNT: 'Seat count must be between 1 and 50.',
  INVALID_CODE: 'That invite code does not exist.',
  INVITE_EXPIRED: 'That invite code has expired.',
  INVITE_REVOKED: 'That invite code was revoked.',
  NO_SEATS_LEFT: 'Every seat on that invite has been claimed.',
  NOT_A_MEMBER: 'You are not in this classroom.',
  NOT_ROOM_OWNER: 'Only the lecturer who owns this classroom can do that.',
  OWNER_TARGET: 'A classroom owner cannot be removed.',
  LECTURER_PERMISSION_REQUIRED: 'Live Classes: you have not been granted a lecturer seat.',
  CLASSROOM_UNAVAILABLE: 'That classroom is no longer active.',
  CLASSROOM_ARCHIVED: 'That classroom is archived.',
  UNAUTHENTICATED: 'Sign in required.',
  ALREADY_LIVE: 'A live session already exists for this classroom.',
  NOT_LIVE: 'No live session is running.',
  STAGE_FULL: 'The stage is full. Remove someone to free a slot.',
  RATE_LIMITED: 'Too many messages. Slow down a moment.',
  INVALID_TEXT: 'That text is not valid.',
  INVALID_KIND: 'That kind is not allowed.',
  INVALID_POLL: 'That poll is not valid.',
  POLL_ALREADY_OPEN: 'A poll is already open.',
  POLL_CLOSED: 'That poll is closed.',
  POLL_NOT_FOUND: 'That poll does not exist.',
  INVALID_PICK: 'That answer is not valid.',
  INVALID_QUIZ: 'That quiz is not valid.',
  QUIZ_CLOSED: 'That quiz is closed.',
  QUIZ_NOT_FOUND: 'That quiz does not exist.',
  QUESTION_NOT_FOUND: 'That question does not exist.',
  SESSION_NOT_FOUND: 'That session does not exist.',
  NOTE_NOT_FOUND: 'That note does not exist.',
  NOTE_ALREADY_RELEASED: 'That note is already released.',
  INVALID_AUDIO: 'That audio reference is not valid.',
  AUDIO_REQUIRED: 'Attach the recording before releasing this note.',
  WINDOW_EXPIRED: 'The replay window for this note has ended.',
  INVALID_OFFSET: 'That timestamp is not valid.',
  INVALID_QUESTION: 'That question is not valid.',
  INVALID_ATTEMPT: 'That attempt is not valid.',
  NO_REENTRY: 'You were removed from this classroom and cannot re-enter.',
  PROFILE_REQUIRED: 'Set up your lecture profile first.',
  PHOTO_REQUIRED: 'Add a profile photo before joining live.',
  NOT_FOUND: 'Not found.',
};

export function lectureReply(res, code, extra = {}) {
  const status = codeStatus(code);
  console.error(`[lecture ${code}] ${status}`);
  return res.status(status).json({
    error: code,
    message: CODE_MESSAGES[code] || 'Something went wrong handling this lecture request.',
    ...extra,
  });
}

// Wraps an RPC call so an un-applied migration reads as an honest 503 instead
// of a wall of misleading 500s (the v110 lesson, and the entrance contract the
// e2e asserts first).
function rpcError(res, error, scope) {
  const msg = error?.message || String(error || '');
  if (/PGRST202|schema cache|Could not find/.test(msg)) {
    return res.status(503).json({
      error: 'LECTURE_MIGRATION_REQUIRED',
      message: 'Live Classes backend is not applied yet.',
    });
  }
  console.error(`[lecture ${scope}]`, msg);
  return res.status(502).json({
    error: 'LECTURE_BACKEND_UNAVAILABLE',
    message: 'Live Classes backend is unavailable. Please retry.',
  });
}

const numOr = (v, fallback) => {
  const n = Number(v);
  return Number.isFinite(n) ? n : fallback;
};

// ---------------------------------------------------------------------------
// Config + caller bootstrap. The hub needs: am I a lecturer, defaults for the
// creation form. Reads server_config through the service role and projects
// ONLY the whitelisted keys.
// ---------------------------------------------------------------------------
export async function handleLectureBootstrap(req, res, user) {
  const supabase = getSupabaseAdmin();
  if (!supabase) return res.status(500).json({ error: 'Internal Server Error' });

  let perm = false;
  try {
    const { data, error } = await supabase
      .from('lecturer_permissions')
      .select('user_id')
      .eq('user_id', user.id)
      .is('revoked_at', null)
      .maybeSingle();
    if (error) return rpcError(res, error, 'bootstrap');
    perm = !!data;
  } catch (e) {
    return rpcError(res, e, 'bootstrap');
  }

  const { data: cfgRow, error: cfgErr } = await supabase
    .from('server_config')
    .select('value')
    .eq('key', 'live_classes')
    .maybeSingle();
  if (cfgErr) return rpcError(res, cfgErr, 'bootstrap');

  const raw = cfgRow?.value || {};
  const config = {};
  for (const [k, out] of Object.entries(LECTURE_CONFIG_WHITELIST)) {
    if (raw[k] != null) config[out] = raw[k];
  }

  let profile = null;
  try {
    const { data } = await supabase
      .from('community_profiles')
      .select('display_name, avatar_url, year')
      .eq('id', user.id)
      .maybeSingle();
    profile = data || null;
  } catch {
    profile = null; // display data is cosmetic; the read must not fail the call
  }

  return res.status(200).json({
    ok: true,
    lecturer: perm,
    config,
    profile,
  });
}

// ---------------------------------------------------------------------------
// Creating a classroom. The caller is the lecturer; the server resolves the
// price/window from config when the client omits them (server-authoritative
// defaults, never client-supplied authority).
// ---------------------------------------------------------------------------
export async function handleClassroomCreate(req, res, user) {
  const supabase = getSupabaseAdmin();
  if (!supabase) return res.status(500).json({ error: 'Internal Server Error' });

  const b = req.body || {};
  const title = typeof b.title === 'string' ? b.title : '';
  if (!title.trim()) {
    return lectureReply(res, 'INVALID_TITLE');
  }

  const { data, error } = await supabase.rpc('lecture_classroom_create', {
    p_owner: user.id,
    p_title: title.trim(),
    p_subject: typeof b.subject === 'string' ? b.subject.trim() || null : null,
    p_description: typeof b.description === 'string' ? b.description.trim() || null : null,
    p_ticket_price_kobo: b.ticket_price_kobo == null ? null : numOr(b.ticket_price_kobo, null),
    p_replay_window_days: b.replay_window_days == null ? null : numOr(b.replay_window_days, null),
  });

  if (error) return rpcError(res, error, 'classroom-create');
  if (!data?.ok) return lectureReply(res, data?.error || 'INVALID_REQUEST');
  return res.status(200).json({ ok: true, classroomId: data.classroomId });
}

// ---------------------------------------------------------------------------
// My classrooms list. Membership is read with the service role and projected
// without ever trusting the client about who belongs where.
// ---------------------------------------------------------------------------
export async function handleClassroomsList(req, res, user) {
  const supabase = getSupabaseAdmin();
  if (!supabase) return res.status(500).json({ error: 'Internal Server Error' });

  const { data: memberships, error: mErr } = await supabase
    .from('lecture_classroom_members')
    .select('classroom_id, role, status, seat_reference')
    .eq('user_id', user.id)
    .eq('status', 'active');
  if (mErr) return rpcError(res, mErr, 'classrooms-list');

  const ids = [...new Set((memberships || []).map((m) => m.classroom_id))];
  if (!ids.length) {
    return res.status(200).json({ ok: true, classrooms: [] });
  }

  const { data: rooms, error: rErr } = await supabase
    .from('lecture_classrooms')
    .select('id, owner_id, title, subject, description, status, ticket_price_kobo, replay_window_days, created_at')
    .in('id', ids)
    .eq('status', 'active')
    .order('created_at', { ascending: false });
  if (rErr) return rpcError(res, rErr, 'classrooms-list');

  const memberById = new Map((memberships || []).map((m) => [m.classroom_id, m]));
  const roomsOut = (rooms || []).map((r) => ({
    ...r,
    myRole: memberById.get(r.id)?.role || 'member',
    seatReference: memberById.get(r.id)?.seat_reference || null,
  }));

  return res.status(200).json({ ok: true, classrooms: roomsOut });
}

// ---------------------------------------------------------------------------
// One classroom (membership-gated). Owner additionally receives its invites.
// ---------------------------------------------------------------------------
export async function handleClassroomGet(req, res, user) {
  const supabase = getSupabaseAdmin();
  if (!supabase) return res.status(500).json({ error: 'Internal Server Error' });

  const b = req.body || {};
  const classroomId = String(b.classroom_id || '');
  if (!/^[0-9a-f-]{36}$/i.test(classroomId)) {
    return lectureReply(res, 'INVALID_REQUEST');
  }

  let room = null;
  try {
    const { data, error } = await supabase
      .from('lecture_classrooms')
      .select('id, owner_id, title, subject, description, cover_url, status, ticket_price_kobo, replay_window_days, created_at, updated_at')
      .eq('id', classroomId)
      .maybeSingle();
    if (error) return rpcError(res, error, 'classroom-get');
    room = data;
  } catch (e) {
    return rpcError(res, e, 'classroom-get');
  }

  if (!room) {
    return res.status(404).json({ error: 'NOT_FOUND', message: 'Classroom not found.' });
  }

  if (room.status === 'archived') {
    // Archived rooms stay readable to their roster (history must not vanish),
    // so the gate below decides visibility, not this status alone.
  }

  const { data: membership, error: meErr } = await supabase
    .from('lecture_classroom_members')
    .select('role, status, seat_reference')
    .eq('classroom_id', classroomId)
    .eq('user_id', user.id)
    .maybeSingle();
  if (meErr) return rpcError(res, meErr, 'classroom-get');

  if (!membership || membership.status !== 'active') {
    return lectureReply(res, 'NOT_A_MEMBER');
  }

  const isOwner = membership.role === 'owner';

  let invites = null;
  if (isOwner) {
    const { data: invRows, error: invErr } = await supabase
      .from('lecture_classroom_invites')
      .select('id, kind, code, max_uses, used_count, revoked, expires_at, bundle_id, created_at')
      .eq('classroom_id', classroomId)
      .order('created_at', { ascending: false });
    if (invErr) return rpcError(res, invErr, 'classroom-get');
    invites = invRows || [];
  }

  // Owner display identity for the room header (masked via the public view).
  let ownerProfile = null;
  try {
    const { data } = await supabase
      .from('community_profiles')
      .select('display_name, avatar_url, year')
      .eq('id', room.owner_id)
      .maybeSingle();
    ownerProfile = data || null;
  } catch {
    ownerProfile = null;
  }

  const { data: memberCount, error: mcErr } = await supabase
    .from('lecture_classroom_members')
    .select('id', { count: 'exact', head: true })
    .eq('classroom_id', classroomId)
    .eq('status', 'active');
  const count = !mcErr && typeof memberCount === 'number' ? memberCount : null;

  return res.status(200).json({
    ok: true,
    classroom: room,
    myRole: membership.role,
    seatReference: membership.seat_reference,
    isOwner,
    invites,
    ownerProfile,
    memberCount: count,
  });
}

// ---------------------------------------------------------------------------
// Members roster (every ACTIVE member may read). Names come from the masked
// public view.
// ---------------------------------------------------------------------------
export async function handleClassroomMembers(req, res, user) {
  const supabase = getSupabaseAdmin();
  if (!supabase) return res.status(500).json({ error: 'Internal Server Error' });

  const classroomId = String((req.body || {}).classroom_id || '');
  if (!/^[0-9a-f-]{36}$/i.test(classroomId)) {
    return lectureReply(res, 'INVALID_REQUEST');
  }

  const { data: mine, error: meErr } = await supabase
    .from('lecture_classroom_members')
    .select('role, status')
    .eq('classroom_id', classroomId)
    .eq('user_id', user.id)
    .maybeSingle();
  if (meErr) return rpcError(res, meErr, 'members');
  if (!mine || mine.status !== 'active') return lectureReply(res, 'NOT_A_MEMBER');

  const { data: rows, error: rErr } = await supabase
    .from('lecture_classroom_members')
    .select('user_id, role, status, seat_reference, created_at')
    .eq('classroom_id', classroomId)
    .eq('status', 'active')
    .order('created_at', { ascending: true });
  if (rErr) return rpcError(res, rErr, 'members');

  const ids = [...new Set((rows || []).map((r) => r.user_id))];
  const profiles = new Map();
  if (ids.length) {
    const { data: profs, error: pErr } = await supabase
      .from('community_profiles')
      .select('id, display_name, avatar_url, year')
      .in('id', ids);
    if (pErr) return rpcError(res, pErr, 'members');
    for (const p of profs || []) profiles.set(p.id, p);
  }

  const members = (rows || []).map((r) => ({
    userId: r.user_id,
    role: r.role,
    seatReference: r.seat_reference,
    joinedAt: r.created_at,
    displayName: profiles.get(r.user_id)?.display_name || 'Scholar',
    avatarUrl: profiles.get(r.user_id)?.avatar_url || null,
    year: profiles.get(r.user_id)?.year ?? null,
  }));

  return res.status(200).json({ ok: true, members });
}

const UUID_RE = /^[0-9a-f-]{36}$/i;

export async function handleClassroomClaim(req, res, user) {
  const supabase = getSupabaseAdmin();
  if (!supabase) return res.status(500).json({ error: 'Internal Server Error' });

  const code = String((req.body || {}).code || '').trim();
  if (!code || code.length > 16) return lectureReply(res, 'INVALID_CODE');

  const { data, error } = await supabase.rpc('claim_lecture_invite', {
    p_user: user.id,
    p_code: code,
  });
  if (error) return rpcError(res, error, 'claim');
  if (!data?.ok) return lectureReply(res, data?.error || 'INVALID_CODE');

  return res.status(200).json({
    ok: true,
    alreadyMember: !!data.alreadyMember,
    classroomId: data.classroomId,
    title: data.title,
  });
}

const callOwnerRpc = (rpcName, buildParamList, outKeys) => async (req, res, user) => {
  const supabase = getSupabaseAdmin();
  if (!supabase) return res.status(500).json({ error: 'Internal Server Error' });

  const built = buildParamList(req.body || {}, user);
  if (!built.ok) return lectureReply(res, built.error);

  const { data, error } = await supabase.rpc(rpcName, built.params);
  if (error) return rpcError(res, error, rpcName);
  if (!data?.ok) return lectureReply(res, data?.error || 'INVALID_REQUEST', data);

  const out = { ok: true };
  for (const k of outKeys || []) {
    if (data[k] !== undefined) out[k] = data[k];
  }
  return res.status(200).json(out);
};

export const handleClassroomLeave = callOwnerRpc(
  'lecture_classroom_leave',
  (b, user) => {
    const classroomId = String(b.classroom_id || '');
    if (!UUID_RE.test(classroomId)) return { ok: false, error: 'INVALID_REQUEST' };
    return { ok: true, params: { p_user: user.id, p_classroom: classroomId } };
  },
  []
);

export const handleClassroomSetMember = callOwnerRpc(
  'lecture_classroom_set_member',
  (b, user) => {
    const classroomId = String(b.classroom_id || '');
    const memberId = String(b.member_id || '');
    if (!UUID_RE.test(classroomId) || !UUID_RE.test(memberId)) {
      return { ok: false, error: 'INVALID_REQUEST' };
    }
    const action = b.action || (b.removed === false ? 'restore' : 'remove');
    if (!['remove', 'restore', 'block'].includes(action)) {
      return { ok: false, error: 'INVALID_REQUEST' };
    }
    return {
      ok: true,
      params: {
        p_owner: user.id,
        p_classroom: classroomId,
        p_member: memberId,
        p_action: action,
      },
    };
  },
  ['status']
);

export const handleClassroomSetWindow = callOwnerRpc(
  'lecture_classroom_set_window',
  (b, user) => {
    const classroomId = String(b.classroom_id || '');
    if (!UUID_RE.test(classroomId)) return { ok: false, error: 'INVALID_REQUEST' };
    // Pass the raw value through: the RPC owns the bounds AND the refusal code
    // (INVALID_WINDOW carries the configured max), so a bad number must not be
    // rewritten here into a generic INVALID_REQUEST.
    return {
      ok: true,
      params: {
        p_owner: user.id,
        p_classroom: classroomId,
        p_days: b.replay_window_days == null ? null : numOr(b.replay_window_days, null),
      },
    };
  },
  ['replayWindowDays']
);

export const handleClassroomSetStatus = callOwnerRpc(
  'lecture_classroom_set_status',
  (b, user) => {
    const classroomId = String(b.classroom_id || '');
    if (!UUID_RE.test(classroomId) || !['active', 'archived'].includes(b.status)) {
      return { ok: false, error: 'INVALID_REQUEST' };
    }
    return {
      ok: true,
      params: { p_owner: user.id, p_classroom: classroomId, p_status: b.status },
    };
  },
  ['status']
);

export const handleClassroomInviteCreate = callOwnerRpc(
  'lecture_classroom_invite_open',
  (b, user) => {
    const classroomId = String(b.classroom_id || '');
    if (!UUID_RE.test(classroomId)) return { ok: false, error: 'INVALID_REQUEST' };
    return {
      ok: true,
      params: {
        p_owner: user.id,
        p_classroom: classroomId,
        p_max_uses: b.max_uses == null || b.max_uses === '' ? null : numOr(b.max_uses, null),
        p_expire_days: b.expire_days == null || b.expire_days === '' ? null : numOr(b.expire_days, null),
      },
    };
  },
  ['code', 'maxUses', 'expiresAt']
);

export const handleClassroomInviteRevoke = callOwnerRpc(
  'lecture_classroom_invite_revoke',
  (b, user) => {
    const classroomId = String(b.classroom_id || '');
    const code = String(b.code || '').trim();
    if (!UUID_RE.test(classroomId) || !code) return { ok: false, error: 'INVALID_REQUEST' };
    return {
      ok: true,
      params: { p_owner: user.id, p_classroom: classroomId, p_code: code },
    };
  },
  ['usedCount', 'code']
);

// ---------------------------------------------------------------------------
// Generic RPC caller for the live runtime (v113/v114). Every handler passes
// the verified user.id as the actor — never a client-supplied identity.
// ---------------------------------------------------------------------------
const callRpc = (rpcName, buildParams, outKeys) => async (req, res, user) => {
  const supabase = getSupabaseAdmin();
  if (!supabase) return res.status(500).json({ error: 'Internal Server Error' });
  const built = buildParams(req.body || {}, user);
  if (!built.ok) return lectureReply(res, built.error);
  const { data, error } = await supabase.rpc(rpcName, built.params);
  if (error) return rpcError(res, error, rpcName);
  if (!data?.ok) return lectureReply(res, data?.error || 'INVALID_REQUEST', data);
  const out = { ok: true };
  for (const k of outKeys || []) {
    if (data[k] !== undefined) out[k] = data[k];
  }
  return res.status(200).json(out);
};

const cid = (b) => String(b.classroom_id || '');
const needCid = (b) => (UUID_RE.test(cid(b)) ? { ok: true, params: {} } : { ok: false, error: 'INVALID_REQUEST' });

// --- Profile (join gate) ---------------------------------------------------
export const handleProfileGet = callRpc(
  'lecture_profile_get',
  (b, user) => ({ ok: true, params: { p_user: user.id } }),
  ['profile']
);

export const handleProfileSet = callRpc(
  'lecture_profile_set',
  (b, user) => {
    const name = String(b.display_name || '').trim();
    if (name.length < 2 || name.length > 40) return { ok: false, error: 'INVALID_REQUEST' };
    return { ok: true, params: { p_user: user.id, p_display_name: name, p_photo_url: b.photo_url || null } };
  },
  []
);

// --- Session lifecycle -----------------------------------------------------
export const handleSessionStart = callRpc(
  'lecture_session_start',
  (b, user) => (needCid(b).ok ? { ok: true, params: { p_owner: user.id, p_classroom: cid(b) } } : needCid(b)),
  ['sessionId']
);

export const handleSessionEnd = callRpc(
  'lecture_session_end',
  (b, user) => (needCid(b).ok ? { ok: true, params: { p_owner: user.id, p_classroom: cid(b) } } : needCid(b)),
  ['durationSeconds']
);

export const handleJoinLive = callRpc(
  'lecture_join_live',
  (b, user) => (needCid(b).ok ? { ok: true, params: { p_user: user.id, p_classroom: cid(b) } } : needCid(b)),
  ['sessionId', 'role']
);

export const handlePresence = callRpc(
  'lecture_presence_set',
  (b, user) => (needCid(b).ok ? { ok: true, params: { p_user: user.id, p_classroom: cid(b), p_online: b.online === true } } : needCid(b)),
  []
);

// --- Chat ------------------------------------------------------------------
export const handleChatPage = callRpc(
  'lecture_chat_page',
  (b, user) => {
    if (!needCid(b).ok) return needCid(b);
    return {
      ok: true,
      params: {
        p_user: user.id,
        p_classroom: cid(b),
        p_session: b.session_id || null,
        p_before: b.before == null ? null : numOr(b.before, null),
        p_limit: b.limit == null ? 40 : numOr(b.limit, 40),
      },
    };
  },
  ['sessionId', 'messages', 'hasMore']
);

export const handleChatSend = callRpc(
  'lecture_message_create',
  (b, user) => {
    if (!needCid(b).ok) return needCid(b);
    const text = String(b.text || '').trim();
    if (!text) return { ok: false, error: 'INVALID_TEXT' };
    return {
      ok: true,
      params: {
        p_author: user.id,
        p_classroom: cid(b),
        p_kind: 'text',
        p_text: text,
        p_session: b.session_id || null,
        p_offset_seconds: b.offset_seconds == null ? null : numOr(b.offset_seconds, null),
      },
    };
  },
  ['messageId']
);

// --- Stage / hands / cant-hear ---------------------------------------------
export const handleStageSet = callRpc(
  'lecture_stage_set',
  (b, user) => {
    if (!needCid(b).ok || !UUID_RE.test(String(b.member_id || ''))) return { ok: false, error: 'INVALID_REQUEST' };
    return {
      ok: true,
      params: {
        p_owner: user.id,
        p_classroom: cid(b),
        p_member: String(b.member_id),
        p_on_stage: b.on_stage == null ? null : b.on_stage === true,
        p_muted: b.muted == null ? null : b.muted === true,
      },
    };
  },
  ['stageMax']
);

export const handleStageClear = callRpc(
  'lecture_stage_clear',
  (b, user) => (needCid(b).ok ? { ok: true, params: { p_owner: user.id, p_classroom: cid(b) } } : needCid(b)),
  []
);

export const handleHandSet = callRpc(
  'lecture_hand_set',
  (b, user) => (needCid(b).ok ? { ok: true, params: { p_user: user.id, p_classroom: cid(b), p_raised: b.raised === true } } : needCid(b)),
  []
);

export const handleStageCall = callRpc(
  'lecture_stage_call',
  (b, user) => {
    if (!needCid(b).ok || !UUID_RE.test(String(b.member_id || ''))) return { ok: false, error: 'INVALID_REQUEST' };
    return { ok: true, params: { p_owner: user.id, p_classroom: cid(b), p_member: String(b.member_id) } };
  },
  []
);

export const handleCantHear = callRpc(
  'lecture_cant_hear_set',
  (b, user) => {
    if (!UUID_RE.test(String(b.session_id || ''))) return { ok: false, error: 'INVALID_REQUEST' };
    return { ok: true, params: { p_user: user.id, p_session: String(b.session_id) } };
  },
  []
);

// --- Polls -----------------------------------------------------------------
export const handlePollOpen = callRpc(
  'lecture_poll_open',
  (b, user) => {
    if (!needCid(b).ok) return needCid(b);
    const options = Array.isArray(b.options) ? b.options.map((o) => String(o).trim()).filter(Boolean) : [];
    if (!String(b.question || '').trim() || options.length < 2 || options.length > 3) {
      return { ok: false, error: 'INVALID_POLL' };
    }
    return {
      ok: true,
      params: {
        p_owner: user.id,
        p_classroom: cid(b),
        p_question: String(b.question).trim(),
        p_options: options,
        p_correct_index: b.correct_index == null ? null : numOr(b.correct_index, null),
      },
    };
  },
  ['pollId']
);

export const handlePollVote = callRpc(
  'lecture_poll_vote',
  (b, user) => {
    if (!UUID_RE.test(String(b.poll_id || ''))) return { ok: false, error: 'INVALID_REQUEST' };
    return { ok: true, params: { p_user: user.id, p_poll: String(b.poll_id), p_picked: numOr(b.picked, 0) } };
  },
  []
);

export const handlePollClose = callRpc(
  'lecture_poll_close',
  (b, user) => {
    if (!UUID_RE.test(String(b.poll_id || ''))) return { ok: false, error: 'INVALID_REQUEST' };
    return { ok: true, params: { p_owner: user.id, p_poll: String(b.poll_id) } };
  },
  ['tally', 'correctIndex']
);

// --- Live quizzes ----------------------------------------------------------
export const handleQuizOpen = callRpc(
  'lecture_quiz_open',
  (b, user) => {
    if (!needCid(b).ok) return needCid(b);
    if (!Array.isArray(b.questions) || !b.questions.length) return { ok: false, error: 'INVALID_QUIZ' };
    return {
      ok: true,
      params: { p_owner: user.id, p_classroom: cid(b), p_questions: b.questions, p_timer_seconds: b.timer_seconds == null ? null : numOr(b.timer_seconds, null) },
    };
  },
  ['quizId', 'questionCount']
);

export const handleQuizAnswer = callRpc(
  'lecture_quiz_answer',
  (b, user) => {
    if (!UUID_RE.test(String(b.quiz_id || '')) || !UUID_RE.test(String(b.question_id || ''))) {
      return { ok: false, error: 'INVALID_REQUEST' };
    }
    return {
      ok: true,
      params: { p_user: user.id, p_quiz: String(b.quiz_id), p_question: String(b.question_id), p_picked: numOr(b.picked, 0), p_latency_ms: b.latency_ms == null ? null : numOr(b.latency_ms, null) },
    };
  },
  ['correct', 'correctIndex']
);

export const handleQuizClose = callRpc(
  'lecture_quiz_close',
  (b, user) => {
    if (!UUID_RE.test(String(b.quiz_id || ''))) return { ok: false, error: 'INVALID_REQUEST' };
    return { ok: true, params: { p_owner: user.id, p_quiz: String(b.quiz_id) } };
  },
  []
);

// --- Notes -----------------------------------------------------------------
export const handleNoteDraft = async (req, res, user) => {
  const supabase = getSupabaseAdmin();
  if (!supabase) return res.status(500).json({ error: 'Internal Server Error' });
  const b = req.body || {};
  if (!needCid(b).ok) return lectureReply(res, 'INVALID_REQUEST');
  const { data, error } = await supabase.rpc('lecture_note_draft', {
    p_owner: user.id,
    p_classroom: cid(b),
    p_title: typeof b.title === 'string' ? b.title : '',
  });
  if (error) return rpcError(res, error, 'note-draft');
  if (!data?.ok) return lectureReply(res, data?.error || 'INVALID_REQUEST');
  // Copy live marks (offset from session start) into key points so the
  // lecturer's in-lecture marks become the draft's key points.
  try {
    const { data: note } = await supabase.from('lecture_notes').select('session_id').eq('id', data.noteId).maybeSingle();
    if (note?.session_id) {
      const { data: marks } = await supabase
        .from('lecture_marks')
        .select('offset_seconds, text')
        .eq('session_id', note.session_id)
        .order('offset_seconds', { ascending: true });
      for (const m of marks || []) {
        await supabase.rpc('lecture_keypoint_set', {
          p_owner: user.id, p_note: data.noteId, p_offset_seconds: m.offset_seconds, p_text: m.text,
        });
      }
    }
  } catch { /* marks are best-effort; the draft itself is already created */ }
  return res.status(200).json({ ok: true, noteId: data.noteId });
};

export const handleNoteAttend = callRpc(
  'lecture_note_attend',
  (b, user) => {
    if (!UUID_RE.test(String(b.note_id || ''))) return { ok: false, error: 'INVALID_REQUEST' };
    return { ok: true, params: { p_owner: user.id, p_note: String(b.note_id), p_audio_url: String(b.audio_url || ''), p_duration_seconds: numOr(b.duration_seconds, 0) } };
  },
  []
);

export const handleNoteRelease = callRpc(
  'lecture_note_release',
  (b, user) => {
    if (!UUID_RE.test(String(b.note_id || ''))) return { ok: false, error: 'INVALID_REQUEST' };
    return { ok: true, params: { p_owner: user.id, p_note: String(b.note_id), p_window_days: numOr(b.window_days, 0) } };
  },
  ['expiresAt']
);

export const handleKeypointSet = callRpc(
  'lecture_keypoint_set',
  (b, user) => {
    if (!UUID_RE.test(String(b.note_id || ''))) return { ok: false, error: 'INVALID_REQUEST' };
    return { ok: true, params: { p_owner: user.id, p_note: String(b.note_id), p_offset_seconds: numOr(b.offset_seconds, -1), p_text: String(b.text || '') } };
  },
  []
);

export const handleTranscriptCorrect = callRpc(
  'lecture_transcript_correct',
  (b, user) => {
    if (!UUID_RE.test(String(b.note_id || ''))) return { ok: false, error: 'INVALID_REQUEST' };
    return { ok: true, params: { p_owner: user.id, p_note: String(b.note_id), p_line_no: numOr(b.line_no, 0), p_text: String(b.text || '') } };
  },
  []
);

export const handleNoteQuestion = callRpc(
  'lecture_note_question',
  (b, user) => {
    if (!UUID_RE.test(String(b.note_id || ''))) return { ok: false, error: 'INVALID_REQUEST' };
    return {
      ok: true,
      params: { p_user: user.id, p_note: String(b.note_id), p_offset_seconds: numOr(b.offset_seconds, -1), p_kind: b.kind || 'ask', p_question: String(b.question || '') },
    };
  },
  ['questionId']
);

export const handleListenTick = callRpc(
  'lecture_listen_tick',
  (b, user) => {
    if (!UUID_RE.test(String(b.note_id || ''))) return { ok: false, error: 'INVALID_REQUEST' };
    return { ok: true, params: { p_user: user.id, p_note: String(b.note_id), p_seconds: numOr(b.seconds, 0) } };
  },
  []
);

export const handleNoteAttempt = callRpc(
  'lecture_note_attempt',
  (b, user) => {
    if (!UUID_RE.test(String(b.note_id || ''))) return { ok: false, error: 'INVALID_REQUEST' };
    return {
      ok: true,
      params: { p_user: user.id, p_note: String(b.note_id), p_score: numOr(b.score, 0), p_total: numOr(b.total, 0), p_client_request_id: String(b.client_request_id || 'x1') },
    };
  },
  ['attemptId']
);

// --- Mark key point (owner, live) ------------------------------------------
export const handleMark = async (req, res, user) => {
  const supabase = getSupabaseAdmin();
  if (!supabase) return res.status(500).json({ error: 'Internal Server Error' });
  const b = req.body || {};
  if (!needCid(b).ok) return lectureReply(res, 'INVALID_REQUEST');
  const text = String(b.text || 'Key point').trim().slice(0, 120) || 'Key point';
  if (!UUID_RE.test(String(b.session_id || ''))) return lectureReply(res, 'INVALID_REQUEST');
  const { data: sess, error: sErr } = await supabase
    .from('lecture_sessions')
    .select('id, classroom_id, started_at, status')
    .eq('id', String(b.session_id))
    .eq('classroom_id', cid(b))
    .maybeSingle();
  if (sErr) return rpcError(res, sErr, 'mark');
  if (!sess || sess.status !== 'live') return lectureReply(res, 'NOT_LIVE');
  const { data: room } = await supabase.from('lecture_classrooms').select('owner_id').eq('id', cid(b)).maybeSingle();
  if (!room || room.owner_id !== user.id) return lectureReply(res, 'NOT_ROOM_OWNER');
  const offset = Math.max(0, Math.floor((Date.now() - new Date(sess.started_at).getTime()) / 1000));
  const { data, error } = await supabase
    .from('lecture_marks')
    .insert({ session_id: sess.id, author_id: user.id, offset_seconds: offset, text })
    .select('id, offset_seconds, text')
    .single();
  if (error) return rpcError(res, error, 'mark');
  return res.status(200).json({ ok: true, mark: data });
};

// --- Classroom live state (one read for the room screen) --------------------
export const handleClassroomState = async (req, res, user) => {
  const supabase = getSupabaseAdmin();
  if (!supabase) return res.status(500).json({ error: 'Internal Server Error' });
  const classroomId = String((req.body || {}).classroom_id || '');
  if (!UUID_RE.test(classroomId)) return lectureReply(res, 'INVALID_REQUEST');

  const { data: mine, error: meErr } = await supabase
    .from('lecture_classroom_members')
    .select('role, status')
    .eq('classroom_id', classroomId)
    .eq('user_id', user.id)
    .maybeSingle();
  if (meErr) return rpcError(res, meErr, 'state');
  if (!mine || mine.status !== 'active') return lectureReply(res, 'NOT_A_MEMBER');
  const isOwner = mine.role === 'owner';

  const { data: session } = await supabase
    .from('lecture_sessions')
    .select('id, status, started_at, ended_at, duration_seconds, cant_hear_count')
    .eq('classroom_id', classroomId)
    .order('started_at', { ascending: false })
    .limit(1)
    .maybeSingle();
  const live = session && session.status === 'live' ? session : null;

  let stage = [];
  let openPoll = null;
  let openQuiz = null;
  let marks = [];
  if (live) {
    const { data: slots } = await supabase
      .from('lecture_stage_slots')
      .select('user_id, on_stage, muted, hand_raised, hand_raised_at, called_on')
      .eq('session_id', live.id);
    const ids = [...new Set((slots || []).map((s) => s.user_id))];
    const names = new Map();
    if (ids.length) {
      const { data: profs } = await supabase.from('community_profiles').select('id, display_name').in('id', ids);
      for (const p of profs || []) names.set(p.id, p.display_name || 'Scholar');
    }
    stage = (slots || []).map((s) => ({
      userId: s.user_id,
      displayName: names.get(s.user_id) || 'Scholar',
      onStage: !!s.on_stage,
      muted: !!s.muted,
      handRaised: !!s.hand_raised,
      handRaisedAt: s.hand_raised_at,
      calledOn: !!s.called_on,
    }));

    const { data: poll } = await supabase
      .from('lecture_polls')
      .select('id, question, options, status, opened_at')
      .eq('session_id', live.id)
      .eq('status', 'open')
      .maybeSingle();
    if (poll) {
      const { data: votes } = await supabase.from('lecture_poll_votes').select('picked_index, user_id').eq('poll_id', poll.id);
      const tally = {};
      let myVote = null;
      let total = 0;
      for (const v of votes || []) {
        tally[v.picked_index] = (tally[v.picked_index] || 0) + 1;
        total += 1;
        if (v.user_id === user.id) myVote = v.picked_index;
      }
      openPoll = { ...poll, tally, total, myVote };
    }

    const { data: quiz } = await supabase
      .from('lecture_quizzes')
      .select('id, status, opened_at')
      .eq('session_id', live.id)
      .eq('status', 'open')
      .maybeSingle();
    if (quiz) {
      const { data: questions } = await supabase
        .from('lecture_quiz_questions')
        .select('id, sort, question, options, timer_seconds')
        .eq('quiz_id', quiz.id)
        .order('sort', { ascending: true });
      let answered = new Set();
      if (!isOwner) {
        const { data: ans } = await supabase.from('lecture_quiz_answers').select('question_id').eq('quiz_id', quiz.id).eq('user_id', user.id);
        answered = new Set((ans || []).map((a) => a.question_id));
      }
      openQuiz = { ...quiz, questions: questions || [], answeredIds: [...answered] };
    }

    const { data: mk } = await supabase
      .from('lecture_marks')
      .select('id, offset_seconds, text, created_at')
      .eq('session_id', live.id)
      .order('offset_seconds', { ascending: true });
    marks = mk || [];
  }

  return res.status(200).json({
    ok: true,
    isOwner,
    session: live || null,
    lastSession: session || null,
    stage,
    openPoll,
    openQuiz,
    marks: isOwner ? marks : [],
  });
};

// --- Notes list + get -------------------------------------------------------
export const handleNotesList = async (req, res, user) => {
  const supabase = getSupabaseAdmin();
  if (!supabase) return res.status(500).json({ error: 'Internal Server Error' });
  const classroomId = String((req.body || {}).classroom_id || '');
  if (!UUID_RE.test(classroomId)) return lectureReply(res, 'INVALID_REQUEST');
  const { data: mine, error: meErr } = await supabase
    .from('lecture_classroom_members')
    .select('role, status')
    .eq('classroom_id', classroomId)
    .eq('user_id', user.id)
    .maybeSingle();
  if (meErr) return rpcError(res, meErr, 'notes-list');
  if (!mine || mine.status !== 'active') return lectureReply(res, 'NOT_A_MEMBER');
  const isOwner = mine.role === 'owner';

  let q = supabase
    .from('lecture_notes')
    .select('id, session_id, title, status, audio_url, duration_seconds, transcript_status, released_at, expires_at, created_at, listen_seconds_total, listener_count_total')
    .eq('classroom_id', classroomId)
    .order('created_at', { ascending: false });
  if (!isOwner) {
    q = q.eq('status', 'released').gt('expires_at', new Date().toISOString());
  }
  const { data, error } = await q;
  if (error) return rpcError(res, error, 'notes-list');
  return res.status(200).json({ ok: true, isOwner, notes: data || [] });
};

export const handleNoteGet = async (req, res, user) => {
  const supabase = getSupabaseAdmin();
  if (!supabase) return res.status(500).json({ error: 'Internal Server Error' });
  const noteId = String((req.body || {}).note_id || '');
  if (!UUID_RE.test(noteId)) return lectureReply(res, 'INVALID_REQUEST');
  const { data: note, error: nErr } = await supabase
    .from('lecture_notes')
    .select('id, classroom_id, session_id, title, status, audio_url, duration_seconds, transcript_status, released_at, expires_at, created_at')
    .eq('id', noteId)
    .maybeSingle();
  if (nErr) return rpcError(res, nErr, 'note-get');
  if (!note) return lectureReply(res, 'NOTE_NOT_FOUND');

  const { data: mine } = await supabase
    .from('lecture_classroom_members')
    .select('role, status')
    .eq('classroom_id', note.classroom_id)
    .eq('user_id', user.id)
    .maybeSingle();
  if (!mine || mine.status !== 'active') return lectureReply(res, 'NOT_A_MEMBER');
  const isOwner = mine.role === 'owner';
  if (!isOwner) {
    if (note.status !== 'released') return lectureReply(res, 'NOTE_NOT_FOUND');
    if (note.expires_at && new Date(note.expires_at).getTime() <= Date.now()) return lectureReply(res, 'WINDOW_EXPIRED');
  }

  const [kps, tr, qs, checks, listens] = await Promise.all([
    supabase.from('note_key_points').select('offset_seconds, text').eq('note_id', noteId).order('offset_seconds', { ascending: true }),
    supabase.from('note_transcript_lines').select('line_no, text, corrected').eq('note_id', noteId).order('line_no', { ascending: true }),
    supabase.from('note_questions').select('id, offset_seconds, kind, question, status, created_at').eq('note_id', noteId).order('created_at', { ascending: true }),
    supabase.from('note_check_questions').select('id, sort, question, options, correct_index').eq('note_id', noteId).order('sort', { ascending: true }),
    supabase.from('note_listens').select('seconds').eq('note_id', noteId).eq('user_id', user.id).maybeSingle(),
  ]);

  let checkAnswers = [];
  if (checks.data?.length) {
    const { data: ans } = await supabase
      .from('note_check_answers')
      .select('question_id, picked, correct')
      .eq('user_id', user.id)
      .in('question_id', checks.data.map((c) => c.id));
    checkAnswers = ans || [];
  }

  const safeChecks = (checks.data || []).map((c) => ({
    id: c.id,
    sort: c.sort,
    question: c.question,
    options: c.options,
    correctIndex: isOwner ? c.correct_index : null,
  }));

  return res.status(200).json({
    ok: true,
    isOwner,
    note,
    keyPoints: kps.data || [],
    transcript: tr.data || [],
    questions: isOwner ? (qs.data || []) : [],
    checks: safeChecks,
    checkAnswers,
    myListenSeconds: listens.data?.seconds ?? 0,
  });
};

// --- Note check questions (v115) --------------------------------------------
export const handleCheckSet = callRpc(
  'note_check_set',
  (b, user) => {
    if (!UUID_RE.test(String(b.note_id || ''))) return { ok: false, error: 'INVALID_REQUEST' };
    if (!Array.isArray(b.questions)) return { ok: false, error: 'INVALID_QUIZ' };
    return { ok: true, params: { p_owner: user.id, p_note: String(b.note_id), p_questions: b.questions } };
  },
  []
);

export const handleCheckAnswer = callRpc(
  'note_check_answer',
  (b, user) => {
    if (!UUID_RE.test(String(b.question_id || ''))) return { ok: false, error: 'INVALID_REQUEST' };
    return { ok: true, params: { p_user: user.id, p_question: String(b.question_id), p_picked: numOr(b.picked, 0) } };
  },
  ['correct', 'correctIndex']
);

// --- Admin refund (cancelled / never-live classrooms only) --------------------
// ONE admin action: begin flags every paid bundle pending and returns the
// charge list; this handler then calls the Paystack refund API per charge and
// settles each bundle. The DB never holds the provider secret — this server
// module reads PAYSTACK_SECRET_KEY from the environment, like the payment
// files, and the RPCs re-check the admin role from p_actor.
export const handleClassroomRefund = async (req, res, user) => {
  const supabase = getSupabaseAdmin();
  if (!supabase) return res.status(500).json({ error: 'Internal Server Error' });
  const classroomId = String((req.body || {}).classroom_id || '');
  if (!UUID_RE.test(classroomId)) return lectureReply(res, 'INVALID_REQUEST');

  const { data, error } = await supabase.rpc('admin_lecture_refund_begin', {
    p_actor: user.id,
    p_classroom: classroomId,
  });
  if (error) return rpcError(res, error, 'refund-begin');
  if (!data?.ok) return lectureReply(res, data?.error || 'INVALID_REQUEST');

  const charges = Array.isArray(data.charges) ? data.charges : [];
  const secret = process.env.PAYSTACK_SECRET_KEY;
  const results = [];
  for (const c of charges) {
    let ok = false;
    let errMsg = null;
    if (!secret) {
      errMsg = 'PAYSTACK_SECRET_KEY not configured';
    } else {
      try {
        const refundRes = await fetch('https://api.paystack.co/refund', {
          method: 'POST',
          headers: {
            Authorization: 'Bearer ' + secret,
            'Content-Type': 'application/json',
          },
          body: JSON.stringify({ transaction: c.reference, amount: c.amountKobo, reason: 'lecture_did_not_happen' }),
        });
        const refundBody = await refundRes.json().catch(() => null);
        ok = refundRes.ok && refundBody?.status === true;
        if (!ok) errMsg = refundBody?.message || 'Paystack refund failed';
      } catch (e) {
        errMsg = e?.message || 'Paystack refund request failed';
      }
    }
    const { data: settled, error: settleErr } = await supabase.rpc('admin_lecture_refund_settle', {
      p_actor: user.id,
      p_reference: c.reference,
      p_ok: ok,
      p_error: errMsg,
    });
    if (settleErr) return rpcError(res, settleErr, 'refund-settle');
    results.push({ reference: c.reference, buyerId: c.buyerId, seatsTotal: c.seatsTotal, refundState: settled?.refundState || (ok ? 'refunded' : 'failed') });
  }
  return res.status(200).json({ ok: true, classroomId, results });
};

// --- Owner cancel (refund-ready) --------------------------------------------
export const handleClassroomCancel = callRpc(
  'lecture_classroom_cancel',
  (b, user) => {
    if (!needCid(b).ok) return needCid(b);
    return { ok: true, params: { p_owner: user.id, p_classroom: cid(b), p_reason: b.reason || null } };
  },
  []
);
