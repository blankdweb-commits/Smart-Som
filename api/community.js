// ============================================================
// /api/community  (Vercel Serverless Function)
//
// Single entry point for every server-authoritative COMMUNITY write
// (community reset + ephemeral posts + anonymous group system). The client
// is locked OUT of direct community_posts/comments/likes writes by migration
// v29 RLS, so ALL of those writes go through this router with the service
// role. Reads of the public feed still happen via Supabase directly
// (community_feed view); anonymous-group reads use the community RPCs.
//
// vercel.json rewrites /api/community/* (and /api/community) onto this file
// while preserving the original req.url; serve-api.mjs mounts /api/community
// natively by walking api/*.js.
//
// Endpoints (all POST, JSON):
//   /api/community/posts             create post      { content?, image_url?, group_id? }
//   /api/community/posts/reply       reply            { post_id, content }
//   /api/community/posts/like        like toggle      { post_id, liked }
//   /api/community/posts/delete      delete           { post_id }
//   /api/community/posts/edit        edit             { post_id, content?, image_url? }
//   /api/community/posts/edit-comment      edit reply  { comment_id, content }
//   /api/community/posts/delete-comment    delete reply { comment_id }
//   /api/community/posts/report      report           { post_id, reason }
//   /api/community/posts/vote        up/down vote     { post_id, value }
//   /api/community/groups/join       join             { group_id }
//   /api/community/groups/leave      leave            { group_id }
//   /api/community/groups/panel      panel info       { group_id }
//   /api/community/groups/feed       authorized feed  { group_id, limit? }
//   /api/community/anonymous/room-create  open a new room { name? }
//   /api/community/anonymous/rooms   browse open rooms  {}
//   /api/community/anonymous/room    room bootstrap   { group_id? }
//   /api/community/anonymous/preview public room preview { group_id } (no auth)
//   /api/community/anonymous/spectate-free  free spectator seat { group_id }
//   /api/community/anonymous/feed    masked messages  { group_id?, before?, limit? }
//   /api/community/anonymous/members room roster      { group_id? }
//   /api/community/anonymous/message one message      { message_id, group_id? }
//   /api/community/anonymous/send    speak            { content, group_id?, reply_to_post_id? }
//   /api/community/anonymous/react   react            { message_id, emoji, active, group_id? }
//   /api/community/anonymous/ack     accept notice    { group_id?, key? }
//   /api/community/anonymous/lock    close/open room  { group_id?, locked }
//   /api/community/anonymous/social        action card  { action, message_id? | target_alias?, group_id? }
//   /api/community/anonymous/event         one card     { event_id, group_id? }
//   /api/community/anonymous/event-react   react to card { event_id, emoji, active, group_id? }
//   /api/community/anonymous/event-respond accept/decline { event_id, respond, group_id? }
//   /api/community/anonymous/duel      RPS bout state { event_id, group_id? }
//   /api/community/anonymous/duel-pick RPS throw      { duel_id, move, group_id? }
//   /api/community/anonymous/prefs         anti-slam opt-out { declining_interactions?, group_id? }
//   /api/community/anonymous/presence       heartbeat { session_id, group_id? }
//   /api/community/anonymous/presence-leave exit      { group_id? }
//   /api/community/anonymous/encoded premium decode/reveal { message_id, action?, group_id? }
//   /api/community/notifications/subscribe    { endpoint, keys:{p256dh,auth}, user_agent? }
//   /api/community/notifications/unsubscribe  { endpoint }
//   /api/community/notifications/preferences  { room_messages?, member_joins?, social? }
//   /api/community/notifications/vapid        public key
//   /api/community/moderation/reports  admin queue    { status?, limit? }
//   /api/community/moderation/resolve  admin action   { report_id, action, note? }
//   /api/community/cleanup           scheduler        header X-Cleanup-Token
//
//   Live Classes (v112) — Live Lecture classroom foundation. All POST, JSON.
//   /api/community/lecture/bootstrap       { } → { lecturer, config, profile }
//   /api/community/lecture/classroom-create { title, subject?, description?,
//                                             ticket_price_kobo?, replay_window_days? }
//   /api/community/lecture/classrooms      { } → my membership list
//   /api/community/lecture/classroom       { classroom_id } → room + (owner: invites)
//   /api/community/lecture/classroom/members          { classroom_id }
//   /api/community/lecture/classroom/member-set       { classroom_id, member_id, removed }
//   /api/community/lecture/classroom/window           { classroom_id, replay_window_days }
//   /api/community/lecture/classroom/status           { classroom_id, status }
//   /api/community/lecture/classroom/invite-create    { classroom_id, max_uses?, expire_days? }
//   /api/community/lecture/classroom/invite-revoke    { classroom_id, code }
//   /api/community/lecture/classroom/invite-claim     { code }
//   /api/community/lecture/classroom/leave            { classroom_id }
// ============================================================

import { applyCors, authorizeRequest } from './_utils.js';
import {
  handleCreatePost,
  handleReply,
  handleLike,
  handleDelete,
  handleEdit,
  handleEditComment,
  handleDeleteComment,
  handleReport,
  handleVote,
  handleCreateAnonRoom,
  handleJoinGroup,
  handleAnonSpectateFree,
  handleAnonGifts,
  handleAnonGiftClaim,
  handleLeaveGroup,
  handlePanel,
  handleGroupFeed,
  handleAnonRoom,
  handleAnonPreview,
  handleGuestPreviewStart,
  handleGuestPreviewStream,
  handleAnonRooms,
  handleAnonFeed,
  handleAnonMembers,
  handleAnonMessage,
  handleAnonSend,
  handleAnonReact,
  handleAnonAck,
  handleAnonSetLocked,
  handleAnonSocial,
  handleAnonEvent,
  handleAnonEventReact,
  handleAnonEventRespond,
  handleAnonDuel,
  handleAnonPrefs,
  handleAnonPresence,
  handleAnonPresenceLeave,
  handleAnonEncoded,
  handleNotificationsSubscribe,
  handleNotificationsUnsubscribe,
  handleNotificationsPreferences,
  handleNotificationsVapid,
  handleModerationReports,
  handleModerationResolve,
  handleCleanup,
  handleListLiveEvents,
  handleGetLiveEvent,
  handleCreateLiveEvent,
  handleUpdateLiveEvent,
  handlePublishLiveEvent,
  handleStartLiveEvent,
  handleCancelLiveEvent,
  handleCloseLiveEvent,
  handleSendLiveEventMessage,
  handleReactLiveEventMessage,
  withLiveEventErrors,
} from './_community.js';

import {
  // Live Classes (v112) — dispatched here so the 12-function Hobby cap holds.
  handleLectureBootstrap,
  handleClassroomCreate,
  handleClassroomsList,
  handleClassroomGet,
  handleClassroomMembers,
  handleClassroomClaim,
  handleClassroomLeave,
  handleClassroomSetMember,
  handleClassroomSetWindow,
  handleClassroomSetStatus,
  handleClassroomInviteCreate,
  handleClassroomInviteRevoke,
  handleProfileGet,
  handleProfileSet,
  handleSessionStart,
  handleSessionEnd,
  handleJoinLive,
  handlePresence,
  handleChatPage,
  handleChatSend,
  handleStageSet,
  handleStageClear,
  handleHandSet,
  handleStageCall,
  handleCantHear,
  handlePollOpen,
  handlePollVote,
  handlePollClose,
  handleQuizOpen,
  handleQuizAnswer,
  handleQuizClose,
  handleNoteDraft,
  handleNoteAttend,
  handleNoteRelease,
  handleKeypointSet,
  handleTranscriptCorrect,
  handleNoteQuestion,
  handleListenTick,
  handleNoteAttempt,
  handleMark,
  handleClassroomState,
  handleNotesList,
  handleNoteGet,
  handleCheckSet,
  handleCheckAnswer,
  handleClassroomCancel,
  handleClassroomRefund,
} from './_lecture.js';

const HANDLERS = [
  { re: /\/posts\/reply$/, fn: handleReply },
  { re: /\/posts\/like$/, fn: handleLike },
  { re: /\/posts\/delete$/, fn: handleDelete },
  { re: /\/posts\/edit$/, fn: handleEdit },
  { re: /\/posts\/edit-comment$/, fn: handleEditComment },
  { re: /\/posts\/delete-comment$/, fn: handleDeleteComment },
  { re: /\/posts\/report$/, fn: handleReport },
  { re: /\/posts\/vote$/, fn: handleVote },
  { re: /\/posts$/, fn: handleCreatePost },
  { re: /\/groups\/join$/, fn: handleJoinGroup },
  { re: /\/groups\/leave$/, fn: handleLeaveGroup },
  { re: /\/groups\/panel$/, fn: handlePanel },
  { re: /\/groups\/feed$/, fn: handleGroupFeed },
  { re: /\/anonymous\/room-create$/, fn: handleCreateAnonRoom },
  { re: /\/anonymous\/rooms$/, fn: handleAnonRooms },
  { re: /\/anonymous\/gifts$/, fn: handleAnonGifts },
  { re: /\/anonymous\/gift-claim$/, fn: handleAnonGiftClaim },
  { re: /\/anonymous\/room$/, fn: handleAnonRoom },
  { re: /\/anonymous\/preview$/, fn: handleAnonPreview },
  { re: /\/anonymous\/guest-preview-stream$/, fn: handleGuestPreviewStream },
  { re: /\/anonymous\/guest-preview-start$/, fn: handleGuestPreviewStart },
  { re: /\/anonymous\/spectate-free$/, fn: handleAnonSpectateFree },
  { re: /\/anonymous\/feed$/, fn: handleAnonFeed },
  { re: /\/anonymous\/members$/, fn: handleAnonMembers },
  { re: /\/anonymous\/message$/, fn: handleAnonMessage },
  { re: /\/anonymous\/send$/, fn: handleAnonSend },
  { re: /\/anonymous\/react$/, fn: handleAnonReact },
  { re: /\/anonymous\/ack$/, fn: handleAnonAck },
  { re: /\/anonymous\/lock$/, fn: handleAnonSetLocked },
  { re: /\/anonymous\/social$/, fn: handleAnonSocial },
  { re: /\/anonymous\/event-react$/, fn: handleAnonEventReact },
  { re: /\/anonymous\/event-respond$/, fn: handleAnonEventRespond },
  { re: /\/anonymous\/event$/, fn: handleAnonEvent },
  // v62 - opt-in rock-paper-scissors on an accepted challenge.
  { re: /\/anonymous\/duel-pick$/, fn: handleAnonDuel },
  { re: /\/anonymous\/duel$/, fn: handleAnonDuel },
  { re: /\/anonymous\/prefs$/, fn: handleAnonPrefs },
  { re: /\/anonymous\/presence-leave$/, fn: handleAnonPresenceLeave },
  { re: /\/anonymous\/presence$/, fn: handleAnonPresence },
  { re: /\/anonymous\/encoded$/, fn: handleAnonEncoded },
  // Admin-only Anonymous Live Events (dedicated from the Anonymous Room).
  { re: /\/live-events\/list$/, fn: handleListLiveEvents },
  { re: /\/live-events\/get$/, fn: handleGetLiveEvent },
  { re: /\/live-events\/create$/, fn: handleCreateLiveEvent },
  { re: /\/live-events\/update$/, fn: handleUpdateLiveEvent },
  { re: /\/live-events\/publish$/, fn: handlePublishLiveEvent },
  { re: /\/live-events\/start$/, fn: handleStartLiveEvent },
  { re: /\/live-events\/cancel$/, fn: handleCancelLiveEvent },
  { re: /\/live-events\/close$/, fn: handleCloseLiveEvent },
  { re: /\/live-events\/send$/, fn: handleSendLiveEventMessage },
  { re: /\/live-events\/react$/, fn: handleReactLiveEventMessage },
  // Live Classes (v112+). Order matters: more specific routes first.
  { re: /\/lecture\/session\/start$/, fn: handleSessionStart },
  { re: /\/lecture\/session\/end$/, fn: handleSessionEnd },
  { re: /\/lecture\/join-live$/, fn: handleJoinLive },
  { re: /\/lecture\/presence$/, fn: handlePresence },
  { re: /\/lecture\/chat\/page$/, fn: handleChatPage },
  { re: /\/lecture\/chat\/send$/, fn: handleChatSend },
  { re: /\/lecture\/stage\/set$/, fn: handleStageSet },
  { re: /\/lecture\/stage\/clear$/, fn: handleStageClear },
  { re: /\/lecture\/stage\/call$/, fn: handleStageCall },
  { re: /\/lecture\/hand$/, fn: handleHandSet },
  { re: /\/lecture\/cant-hear$/, fn: handleCantHear },
  { re: /\/lecture\/poll\/open$/, fn: handlePollOpen },
  { re: /\/lecture\/poll\/vote$/, fn: handlePollVote },
  { re: /\/lecture\/poll\/close$/, fn: handlePollClose },
  { re: /\/lecture\/quiz\/open$/, fn: handleQuizOpen },
  { re: /\/lecture\/quiz\/answer$/, fn: handleQuizAnswer },
  { re: /\/lecture\/quiz\/close$/, fn: handleQuizClose },
  { re: /\/lecture\/mark$/, fn: handleMark },
  { re: /\/lecture\/profile\/get$/, fn: handleProfileGet },
  { re: /\/lecture\/profile\/set$/, fn: handleProfileSet },
  { re: /\/lecture\/classroom\/state$/, fn: handleClassroomState },
  { re: /\/lecture\/notes\/list$/, fn: handleNotesList },
  { re: /\/lecture\/notes\/get$/, fn: handleNoteGet },
  { re: /\/lecture\/notes\/draft$/, fn: handleNoteDraft },
  { re: /\/lecture\/notes\/attend$/, fn: handleNoteAttend },
  { re: /\/lecture\/notes\/release$/, fn: handleNoteRelease },
  { re: /\/lecture\/notes\/keypoint$/, fn: handleKeypointSet },
  { re: /\/lecture\/notes\/transcript$/, fn: handleTranscriptCorrect },
  { re: /\/lecture\/notes\/question$/, fn: handleNoteQuestion },
  { re: /\/lecture\/notes\/listen$/, fn: handleListenTick },
  { re: /\/lecture\/notes\/attempt$/, fn: handleNoteAttempt },
  { re: /\/lecture\/notes\/checks$/, fn: handleCheckSet },
  { re: /\/lecture\/notes\/check-answer$/, fn: handleCheckAnswer },
  { re: /\/lecture\/classroom\/cancel$/, fn: handleClassroomCancel },
  { re: /\/lecture\/classroom\/refund$/, fn: handleClassroomRefund },
  { re: /\/lecture\/classroom\/members$/, fn: handleClassroomMembers },
  { re: /\/lecture\/classroom\/member-set$/, fn: handleClassroomSetMember },
  { re: /\/lecture\/classroom\/window$/, fn: handleClassroomSetWindow },
  { re: /\/lecture\/classroom\/status$/, fn: handleClassroomSetStatus },
  { re: /\/lecture\/classroom\/invite-create$/, fn: handleClassroomInviteCreate },
  { re: /\/lecture\/classroom\/invite-revoke$/, fn: handleClassroomInviteRevoke },
  { re: /\/lecture\/classroom\/invite-claim$/, fn: handleClassroomClaim },
  { re: /\/lecture\/classroom\/leave$/, fn: handleClassroomLeave },
  { re: /\/lecture\/classroom$/, fn: handleClassroomGet },
  { re: /\/lecture\/classroom-create$/, fn: handleClassroomCreate },
  { re: /\/lecture\/classrooms$/, fn: handleClassroomsList },
  { re: /\/lecture\/bootstrap$/, fn: handleLectureBootstrap },
  { re: /\/notifications\/subscribe$/, fn: handleNotificationsSubscribe },
  { re: /\/notifications\/unsubscribe$/, fn: handleNotificationsUnsubscribe },
  { re: /\/notifications\/preferences$/, fn: handleNotificationsPreferences },
  { re: /\/notifications\/vapid$/, fn: handleNotificationsVapid },
  { re: /\/moderation\/reports$/, fn: handleModerationReports },
  { re: /\/moderation\/resolve$/, fn: handleModerationResolve },
  { re: /\/cleanup$/, fn: handleCleanup },
];

export default async function handler(req, res) {
  if (!applyCors(req, res)) {
    return res.status(403).json({ error: 'FORBIDDEN_ORIGIN', message: 'This API is locked to the app domain.' });
  }
  if (req.method === 'OPTIONS') {
    return res.status(200).end();
  }

  const path = (req.url || '').split('?')[0];

  // LE-0 — every Live Events refusal carries a stable code AND a human
  // message, and is logged with its code. Applied before the handler runs so
  // the contract also covers the method check and the generic catch below.
  if (/\/live-events\/[^/]+$/.test(path)) withLiveEventErrors(req, res);

  const entry = HANDLERS.find(({ re }) => re.test(path));

  if (!entry) {
    return res.status(404).json({
      error: 'NOT_FOUND',
      message: 'Unknown community endpoint.',
      path,
    });
  }

  if (entry.fn === handleCleanup) {
    // Scheduler endpoint: authenticated by header token only.
    return handleCleanup(req, res);
  }

  if (entry.fn === handleAnonPreview) {
    // WS4 — public room preview for logged-out deep links. No session needed
    // (like handleCleanup, this is special-cased before authorizeRequest); the
    // handler returns only non-sensitive room metadata.
    if (req.method !== 'POST') {
      return res.status(405).json({ error: 'Method not allowed' });
    }
    try {
      return await handleAnonPreview(req, res);
    } catch (error) {
      console.error(`[community ${path}]`, error?.stack || error?.message || error);
      return res.status(500).json({ error: 'Internal Server Error' });
    }
  }

  // Phase 1 — the ONE-TIME guest preview (start + read-only stream). Also
  // pre-authorization: there is no session to check, by design. Every write
  // route in the room stays behind authorizeRequest, so a guest token buys
  // exactly two read-only endpoints and nothing else.
  if (entry.fn === handleGuestPreviewStart || entry.fn === handleGuestPreviewStream) {
    if (req.method !== 'POST') {
      return res.status(405).json({ error: 'Method not allowed' });
    }
    try {
      return await entry.fn(req, res);
    } catch (error) {
      console.error(`[community ${path}]`, error?.stack || error?.message || error);
      return res.status(500).json({ error: 'Internal Server Error' });
    }
  }

  if (req.method !== 'POST') {
    return res.status(405).json({ error: 'Method not allowed' });
  }

  const auth = await authorizeRequest(req);
  if (auth.status !== 200) {
    return res.status(auth.status).json(auth.body);
  }

  try {
    return await entry.fn(req, res, auth.user);
  } catch (error) {
    console.error(`[community ${path}]`, error?.stack || error?.message || error);
    return res.status(500).json({
      error: 'Internal Server Error',
      message: 'Something went wrong handling this request. Please retry.',
    });
  }
}
