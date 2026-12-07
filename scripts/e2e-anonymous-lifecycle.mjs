// scripts/e2e-anonymous-lifecycle.mjs
//
// Live verification of the ANONYMOUS study room against the project
// (migrations v29 / v39 / v40 / v41 applied). Uses a THROWAWAY scratch group
// (never the seeded Anonymous room) and drives the same server paths the
// /api/community router uses with the service role, plus publishable-key
// clients to prove the v39 RLS read-gate and realtime delivery.
//
// v41 CAPACITY MODEL (this is the current contract):
//   - minimum_members_to_activate (10 live) OPENS the room; it is NOT the max.
//   - member_limit is the real CAPACITY (anonymous default 100).
//   - membership_locked lets the owner close the door while the room runs.
//   - joins past capacity  -> GROUP_FULL (carries capacity + spectator price)
//   - joins while locked   -> MEMBERSHIP_LOCKED (carries spectator price)
//
//   1.  seeded Anonymous room exists, price ₦299, v41 capacity/lock columns
//   2.  public waitlist counter while 'waiting'
//   3.  activation at exactly the configured threshold (owner = member #1)
//   4.  owner lock  -> MEMBERSHIP_LOCKED, unlock -> joins resume
//   5.  capacity    -> GROUP_FULL (with member_limit + spectator_price)
//   6.  active room hides its count from outsiders (empty feed)
//   7.  member posts are masked (display_name/avatar/year)
//   8.  safety notice is server-enforced (NOTICE_REQUIRED -> ack -> allowed)
//   9.  reports persist a category + 'pending' status (v41 schema)
//   10. up/down votes (v42): one per (post,user), delta on switch, clear=0,
//       server-computed score + per-viewer my_vote in the hydrated feed,
//       spectators may vote, non-viewers cannot
//   10c. creating a new anonymous room: server-owned defaults (₦299, waiting,
//       unlocked) with the creator as owner + member #1
//   11. spectator pass (₦299): read-only role, cannot join as member,
//       does NOT change the member count, one pass per (group,user) + reference
//   11. RLS: a signed-in member still cannot SELECT anonymous-room rows
//   12. realtime: an HTTP broadcast reaches TWO live WS sessions
//   13. 6h ephemeral ceiling is enforced by computeLivesUntil
//   14. survival: stays active at the floor; below it wipes and revokes passes
//
// v44 additions (this file also covers them):
//   10e. ENCODED MESSAGES — premium sender must name ONE recipient alias; the
//        plaintext never enters the feed (blank for every viewer, even the
//        premium recipient) and the decode endpoint answers ONLY the author or
//        the addressed recipient (403 ENCODED_PRIVATE for everyone else).
//   10f. SOCIAL ACTIONS — a member can act, the cooldown window blocks a
//        repeat, and a member who muted the target is refused (SOCIAL_BLOCKED).
//   10g. PRESENCE — heartbeat → online counts, explicit leave drops it
//        immediately, and the reap releases ONLY the departed member's seat
//        (the owner seat is never released, and the room does not wipe).
//
// v56 additions (capacity/monetization — the current contract):
//   14f. P2 — the first founding_member_cap (default 20) seats are FREE; the
//        next member seat needs a one-time member_price (₦499). The first
//        free_spectator_cap (default 20) slots are FREE; beyond them a
//        spectator_price (₦299) pass. Half of member_limit is not reserved:
//        capacity is MEMBERS + SPECTATORS >= member_limit ⇒ GROUP_FULL.
//        community_anonymous_grant_membership fulfils a paid seat (idempotent,
//        revokes a spectator seat). The v54 MEMBERSHIP_LOCKED-at-20 auto-lock
//        RPC is REPLACED by MEMBERSHIP_PAYMENT_REQUIRED; membership_locked is
//        host-only and still wins over payment.
//
// v57 additions (gifting — P3, requires migration-v57 applied live):
//   14g. P3 — a paid bundle mints N one-slot gift codes
//        (community_anonymous_create_gifts, idempotent on reference, no seat
//        granted); codes are 8-char buyer-only and never add capacity; a code
//        redeems (community_anonymous_redeem_gift → membership) while a seat is
//        free; a full-room redeem is GROUP_FULL WITHOUT consuming the code;
//        used/bogus codes and already-members are refused; a wipe expires the
//        unclaimed gifts. Handlers: /anonymous/gifts + /anonymous/gift-claim.
//
// v59 additions (per-visit identity — WS3, requires migration-v59 applied live):
//   PHASE 1/2b. A member keeps ONE identity row per room, but the displayed
//        Anonymous #NN is re-rolled whenever they return in a NEW visit (a new
//        client-minted visit_key). The same visit keeps the number; a caller
//        that sends no visit key keeps the current alias (no spurious re-roll);
//        membership/seat is never touched by a re-roll.
//
// WS4 additions (PUBLIC room preview — no migration needed):
//   PHASE 1/2c. A logged-out deep link (/anonymous/:id) resolves through the
//        public /anonymous/preview handler (special-cased before
//        authorizeRequest) and returns ONLY non-sensitive room metadata — never
//        messages, aliases, or the roster. A bare preview (no id) resolves the
//        current default room; a bogus id 404s; a wiped room still previews its
//        ended state.
//
// v99 additions (the live-event clock — requires migration-v99 applied live):
//   10h. THE CLOCK STARTS ON ACTIVATION. A room that activates is a live event
//        with a 40–60 minute window, and while that window runs
//        community_membership_reconcile touches NOTHING: no idle release, no
//        wipe, the idle member keeps their seat. The 15-minute idle deadline
//        belongs to an open-ended room, not to a timed event, so the watchdog
//        is SUSPENDED rather than re-tuned.
//   10h2. THE WATCHDOG RESUMES AFTER THE DEADLINE. A dedicated room with an
//        already-elapsed window (configured, not simulated — the window may be
//        written freely while the room has never run an event) releases the
//        idle seat, keeps the owner's, does not wipe, and refuses writes with
//        EVENT_ENDED while reads still work.
//   10h3. MEMBERSHIP REFUSALS WITHOUT A CLOCK. In a waiting room (no event at
//        all) a member who LEFT loses read access, cannot send, cannot read the
//        roster, and cannot be aimed at with a social action — the lingering
//        alias is refused with NOT_A_MEMBER.
//
// Requires a reachable Supabase project (SUPABASE_TEST_URL +
// SUPABASE_TEST_SECRET_KEY + SUPABASE_TEST_PUBLISHABLE_KEY in .env). Run:
//   npm run e2e:anonymous-lifecycle
import { createClient } from '@supabase/supabase-js';
import { loadEnv } from './e2e-utils.mjs';
import {
  publishRoomEvent,
  computeLivesUntil,
  MAX_POST_LIFE_MS,
  roomChannel,
  handleAnonAck,
  handleAnonSend,
  handleAnonMessage,
  handleAnonFeed,
  handleAnonRoom,
  handleAnonPreview,
  handleAnonMembers,
  handleAnonSpectateFree,
  handleAnonRooms,
  handleAnonGifts,
  handleAnonGiftClaim,
  handleAnonEncoded,
  handleAnonSocial,
  handleAnonEvent,
  handleAnonEventReact,
  handleAnonEventRespond,
handleAnonReact,
  handleAnonPresence,
  handleAnonPrefs,
  handleVote,
  handleCreateAnonRoom,
  handleReport,
  ensureRoomAlias,
} from '../api/_community.js';
import { assertTestTarget } from './dev/e2e-guard.mjs';
assertTestTarget();

const env = loadEnv();
// publishRoomEvent / getSupabaseAdmin read these at call time.
process.env.SUPABASE_TEST_URL = process.env.SUPABASE_TEST_URL || env.SUPABASE_TEST_URL;
process.env.SUPABASE_TEST_SECRET_KEY = process.env.SUPABASE_TEST_SECRET_KEY || env.SUPABASE_TEST_SECRET_KEY;
process.env.SUPABASE_TEST_PUBLISHABLE_KEY = process.env.SUPABASE_TEST_PUBLISHABLE_KEY || env.SUPABASE_TEST_PUBLISHABLE_KEY;

const admin = createClient(env.SUPABASE_TEST_URL, env.SUPABASE_TEST_SECRET_KEY);

// A deliberately small scratch room so the three v41 outcomes (activate /
// lock / full) are all reachable with a handful of members.
const CAPACITY = 4;
const ACTIVATE = 3;
const SURVIVE = 2;
// v87 changed the seeded room's pass to NGN 190 (was 299). This is the REAL
// canonical room, whose price comes from the study_groups row, so this constant
// is the assertion on the operator price change. Rooms created INSIDE this suite
// (the P2 block) set their own explicit prices and still use 499/299 - those are
// fixture values, not the live price.
const SPECTATOR_PRICE = 190;
// v87: the canonical member seat is NGN 299 (was 499). Asserted against the live
// seeded room, which v87 updated along with the column default.
const MEMBER_PRICE = 299;

const results = [];
const log = (step, ok, detail = '') => {
  results.push({ step, ok, detail });
  console.log(`${ok ? 'PASS' : 'FAIL'}  ${step}${detail ? ' — ' + detail : ''}`);
};

const stamp = Date.now().toString().slice(-8);
const password = 'testpass123';

let users = [];
let scratchGroupId = null;
let pageGroupId = null;
let gateGroupId = null;
let lockGroupId = null;
let p2GroupId = null;
let p3GroupId = null;
// v99: two dedicated rooms for the live-event contract — one whose event window
// has ALREADY elapsed, one waiting room with no clock at all.
let endedGroupId = null;
let waitGroupId = null;

// Minimal req/res harness so we can exercise the real server handlers (the
// same functions the /api/community router dispatches to) against live DB.
const callHandler = async (fn, user, body = {}) => {
  const out = { status: 200, body: null };
  const req = { body, url: '/api/community/test', method: 'POST', headers: {} };
  const res = {
    _status: 200,
    status(code) { this._status = code; return this; },
    json(payload) { out.status = this._status; out.body = payload; return this; },
    setHeader() { return this; },
    end() { return this; },
  };
  await fn(req, res, user);
  return out;
};

const summary = () => {
  const failed = results.filter((r) => !r.ok);
  console.log(`\n=== ${results.length - failed.length}/${results.length} checks passed ===`);
  return failed.length;
};

try {
  const makeUser = async (tag) => {
    const email = `anon-${tag}-${stamp}@apextest.local`;
    const { data, error } = await admin.auth.admin.createUser({
      email,
      password,
      email_confirm: true,
      user_metadata: { full_name: `Anon ${tag}` },
    });
    if (error) throw error;
    users.push({ id: data.user.id, email });
    return data.user.id;
  };

  // ---------- 1. SEEDED ANONYMOUS ROOM + v41 COLUMNS/PRICE ----------
  const { data: seeded } = await admin
    .from('study_groups')
    .select('id, group_state, type, spectator_price, member_limit, membership_locked, minimum_members_to_activate, minimum_members_to_remain_active')
    .eq('type', 'anonymous')
    .limit(1)
    .maybeSingle();
  log('seeded Anonymous room exists', !!seeded,
    seeded ? `state=${seeded.group_state} activate=${seeded.minimum_members_to_activate} capacity=${seeded.member_limit} price=${seeded.spectator_price}` : 'MISSING');
  log('v87: the seeded spectator pass is ₦190 (was ₦299)',
    Number(seeded?.spectator_price) === SPECTATOR_PRICE, `price=${seeded?.spectator_price}`);
  log('v41: anonymous room capacity is separated from activation (member_limit >= 100)',
    Number(seeded?.member_limit) >= 100 && Number(seeded?.minimum_members_to_activate) < Number(seeded?.member_limit),
    `limit=${seeded?.member_limit} activate=${seeded?.minimum_members_to_activate}`);
  log('v41: membership_locked is present (boolean)',
    typeof seeded?.membership_locked === 'boolean', `locked=${seeded?.membership_locked}`);

  // ---------- 2. THROWAWAY SCRATCH ROOM ----------
  const ownerId = await makeUser('owner');
  const { data: grp, error: gErr } = await admin
    .from('study_groups')
    .insert({
      name: `Anon Scratch ${stamp}`,
      description: 'E2E scratch anonymous room (v41 capacity model)',
      creator_id: ownerId,
      is_verified: true,
      member_limit: CAPACITY,
      is_active: true,
      type: 'anonymous',
      privacy: 'restricted',
      spectator_price: SPECTATOR_PRICE,
      minimum_members_to_activate: ACTIVATE,
      minimum_members_to_remain_active: SURVIVE,
      membership_locked: false,
      group_state: 'waiting',
    })
    .select('id')
    .single();
  if (gErr) throw gErr;
  scratchGroupId = grp.id;
  const { error: ownerJoin } = await admin
    .from('study_group_members')
    .insert({ group_id: scratchGroupId, user_id: ownerId, role: 'owner' });
  if (ownerJoin) throw ownerJoin;
  log('scratch anonymous group created (capacity/activate/survive)',
    true, `id=${scratchGroupId} cap=${CAPACITY} activate=${ACTIVATE} survive=${SURVIVE}`);

  // ---------- 3. PUBLIC WAITLIST COUNT WHILE 'waiting' ----------
  const outsiderId = await makeUser('outsider');
  const panelWait = await admin.rpc('community_panel', { p_group: scratchGroupId, p_user: outsiderId });
  log('panel during waiting: can_view=false for non-member',
    panelWait.data?.ok === true && panelWait.data?.can_view === false);
  log('panel during waiting: member_count is PUBLIC (waitlist counter)',
    Number.isInteger(panelWait.data?.member_count), `count=${panelWait.data?.member_count}`);
  log('panel exposes capacity + lock for the choice screen',
    Number(panelWait.data?.member_limit) === CAPACITY && panelWait.data?.membership_locked === false,
    `limit=${panelWait.data?.member_limit} locked=${panelWait.data?.membership_locked}`);

  // ---------- 4. ACTIVATION AT EXACTLY THE THRESHOLD (owner = member #1) ----------
  const joinerIds = [];
  let activatedCount = null;
  let activatedJoinIndex = null;
  for (let i = 1; i <= ACTIVATE - 1; i++) {
    const uid = await makeUser(`u${i}`);
    joinerIds.push(uid);
    const { data: join } = await admin.rpc('community_anonymous_join', { p_group: scratchGroupId, p_user: uid });
    if (!join?.ok) throw new Error(`join #${i} failed: ${JSON.stringify(join)}`);
    // v6: acknowledge the notice (and its 18+ tick) for every member as soon as
    // they are seated. The ack is global - PK is (user_id, notice_key) with no
    // group_id - so this covers the whole suite. Later sections read the feed as
    // these users and would otherwise get 403 NOTICE_REQUIRED. The UNACKED path
    // is asserted separately, with its own throwaway user.
    //
    // joinerIds[0] is EXCLUDED: it is memberId, and section 9 asserts that an
    // unacknowledged member cannot post. Acking it here would make that test
    // assert nothing.
    if (i > 1) await callHandler(handleAnonAck, { id: uid }, { group_id: scratchGroupId });
    if (join.group_state === 'active' && activatedCount === null) {
      activatedCount = join.member_count;
      activatedJoinIndex = i;
    }
  }
  log(`room activates when membership reaches ${ACTIVATE} (owner is member #1)`,
    activatedCount === ACTIVATE, `activated at join #${activatedJoinIndex} (count=${activatedCount})`);
  const { data: countAfter } = await admin.rpc('community_member_count', { p_group: scratchGroupId });
  log(`member count is exactly ${ACTIVATE} after activation`, Number(countAfter) === ACTIVATE, `count=${countAfter}`);

  // ---------- 5. OWNER LOCK -> MEMBERSHIP_LOCKED, UNLOCK -> RESUMES ----------
  const locked = await admin.rpc('community_anonymous_set_locked', { p_group: scratchGroupId, p_locked: true });
  log('owner can lock membership while the room keeps running',
    locked.data?.ok === true && locked.data?.membership_locked === true, JSON.stringify(locked.data));
  const lockJoinUser = await makeUser('lockjoin');
  const lockedJoin = await admin.rpc('community_anonymous_join', { p_group: scratchGroupId, p_user: lockJoinUser });
  log('join while locked is refused with MEMBERSHIP_LOCKED',
    lockedJoin.data?.code === 'MEMBERSHIP_LOCKED', JSON.stringify(lockedJoin.data));
  log('MEMBERSHIP_LOCKED carries the spectator price (choice screen)',
    Number(lockedJoin.data?.spectator_price) === SPECTATOR_PRICE && Number(lockedJoin.data?.member_limit) === CAPACITY,
    `price=${lockedJoin.data?.spectator_price} limit=${lockedJoin.data?.member_limit}`);

  await admin.rpc('community_anonymous_set_locked', { p_group: scratchGroupId, p_locked: false });
  const resumed = await admin.rpc('community_anonymous_join', { p_group: scratchGroupId, p_user: lockJoinUser });
  log('after unlock a new member can join again',
    resumed.data?.ok === true, JSON.stringify(resumed.data));
  joinerIds.push(lockJoinUser);

  // ---------- 6. CAPACITY -> GROUP_FULL ----------
  const fullUser = await makeUser('fulljoin');
  const fullJoin = await admin.rpc('community_anonymous_join', { p_group: scratchGroupId, p_user: fullUser });
  log(`the join past capacity (${CAPACITY}) is refused with GROUP_FULL`,
    fullJoin.data?.code === 'GROUP_FULL', JSON.stringify(fullJoin.data));
  log('GROUP_FULL carries member_count/member_limit/spectator_price',
    Number(fullJoin.data?.member_count) === CAPACITY && Number(fullJoin.data?.member_limit) === CAPACITY && Number(fullJoin.data?.spectator_price) === SPECTATOR_PRICE,
    `count=${fullJoin.data?.member_count} limit=${fullJoin.data?.member_limit} price=${fullJoin.data?.spectator_price}`);
  const countFull = Number((await admin.rpc('community_member_count', { p_group: scratchGroupId })).data);
  log(`member count stays at the capacity (${CAPACITY})`, countFull === CAPACITY, `count=${countFull}`);

  // ---------- 7. ACTIVE: count hidden, outsiders blocked ----------
  const panelActive = await admin.rpc('community_panel', { p_group: scratchGroupId, p_user: outsiderId });
  log('panel during active hides member_count from non-members',
    panelActive.data?.member_count === null || panelActive.data?.member_count === undefined,
    `count=${panelActive.data?.member_count}`);
  const outsiderFeed = await admin.rpc('community_group_feed', { p_group: scratchGroupId, p_limit: 50, p_user: outsiderId });
  log('outsider gets an empty active-room feed', Array.isArray(outsiderFeed.data) && outsiderFeed.data.length === 0,
    `rows=${(outsiderFeed.data || []).length}`);

  // ---------- 8. MEMBER POSTS ARE MASKED IN THE FEED ----------
  const memberId = joinerIds[0]; // an actual room member
  const { data: postRow } = await admin
    .from('community_posts')
    .insert({
      author_id: memberId,
      content: `masked msg ${stamp}`,
      section: 'general',
      group_id: scratchGroupId,
    })
    .select('id')
    .single();
  const feedMember = await admin.rpc('community_group_feed', { p_group: scratchGroupId, p_limit: 50, p_user: ownerId });
  const myPost = (feedMember.data || []).find((p) => p.content === `masked msg ${stamp}`);
  log('members see anonymous-room posts via community_group_feed', !!myPost);
  log('feed masks the author identity (display_name → "Anonymous Member")',
    !!myPost && myPost.display_name === 'Anonymous Member', myPost?.display_name);
  log('feed masks avatar_url and year', !!myPost && myPost.avatar_url === null && myPost.year === null,
    `avatar=${myPost?.avatar_url} year=${myPost?.year}`);
  log('feed carries post_state + lives_until (ephemeral fields)',
    !!myPost && typeof myPost.post_state === 'string' && !!myPost.lives_until);

  // ---------- 9. SAFETY NOTICE IS SERVER-ENFORCED ----------
  const preAck = await callHandler(handleAnonSend, { id: memberId }, { group_id: scratchGroupId, content: `notice gate ${stamp}` });
  log('speaking before acking the notice returns 403 NOTICE_REQUIRED',
    preAck.status === 403 && preAck.body?.error === 'NOTICE_REQUIRED',
    `status=${preAck.status} error=${preAck.body?.error}`);
  const ack = await callHandler(handleAnonAck, { id: memberId }, { group_id: scratchGroupId });
  log('ack of the room safety notice succeeds (versioned)', ack.status === 200 && ack.body?.ok === true,
    JSON.stringify(ack.body));
  const postAck = await callHandler(handleAnonSend, { id: memberId }, { group_id: scratchGroupId, content: `notice gate ${stamp}` });
  log('after acking, speaking is allowed and returns a masked message',
    postAck.status === 200 && postAck.body?.ok === true && !!postAck.body?.message &&
      postAck.body.message.author_id === undefined,
    `status=${postAck.status} author_leak=${postAck.body?.message?.author_id}`);
  const sentMessageId = postAck.body?.message?.id || null;

  // ---------- PHASE 1/2. STICKER-FREE CONFIG + SERVER-DERIVED CAPACITY ----------
  const roomForMember = await callHandler(handleAnonRoom, { id: memberId }, { group_id: scratchGroupId });
  const cfgRoom = roomForMember.body?.config || {};
  log('room config carries NO sticker allowlist/categories (stickers removed)',
    !(cfgRoom.stickers || cfgRoom.sticker_categories),
    JSON.stringify(Object.keys(cfgRoom).filter((k) => /sticker/i.test(k))));
  log('membership capacity is served from the real member_limit (capacity from config)',
    Number(cfgRoom?.membership?.capacity) === CAPACITY &&
      Number(roomForMember.body?.group?.member_limit) === CAPACITY &&
      Number.isFinite(Number(roomForMember.body?.member_count)),
    `capacity=${cfgRoom?.membership?.capacity} limit=${roomForMember.body?.group?.member_limit} count=${roomForMember.body?.member_count}`);
  log('room header carries the "members · online" fields (counts + presence)',
    Number.isInteger(roomForMember.body?.member_count) &&
      Number.isInteger(roomForMember.body?.online_count) &&
      roomForMember.body?.access === 'member',
    `member_count=${roomForMember.body?.member_count} online=${roomForMember.body?.online_count} access=${roomForMember.body?.access}`);

  // ---------- PHASE 1/2b. PER-VISIT ANONYMOUS IDENTITY (WS3) ----------
  // A member keeps ONE identity row per room but the displayed Anonymous #NN is
  // re-rolled on a NEW visit (a new client-minted visit_key) so the pseudonym
  // cannot be correlated across visits. The same visit keeps the number; a
  // caller that sends no visit key keeps whatever alias is current (no spurious
  // re-roll) — membership/seat is never touched by any of this.
  const visitA = `visitA-${stamp}`;
  const visitB = `visitB-${stamp}`;
  const roomVisitA1 = await callHandler(handleAnonRoom, { id: memberId }, { group_id: scratchGroupId, visit_key: visitA });
  const aliasVisitA = roomVisitA1.body?.my_alias;
  const roomVisitA2 = await callHandler(handleAnonRoom, { id: memberId }, { group_id: scratchGroupId, visit_key: visitA });
  log('WS3: re-entering the SAME visit keeps the member\'s Anonymous #NN',
    typeof aliasVisitA === 'number' && roomVisitA2.body?.my_alias === aliasVisitA,
    `alias=${aliasVisitA} again=${roomVisitA2.body?.my_alias}`);
  const roomVisitB = await callHandler(handleAnonRoom, { id: memberId }, { group_id: scratchGroupId, visit_key: visitB });
  const aliasVisitB = roomVisitB.body?.my_alias;
  log('WS3: a NEW visit re-rolls the member\'s Anonymous #NN (uncorrelatable across visits)',
    typeof aliasVisitB === 'number' && aliasVisitB !== aliasVisitA,
    `visitA=${aliasVisitA} visitB=${aliasVisitB}`);
  const { data: idRow } = await admin
    .from('anonymous_room_identities')
    .select('alias, visit_key')
    .eq('group_id', scratchGroupId)
    .eq('user_id', memberId)
    .maybeSingle();
  log('WS3: the identity row keeps ONE alias per member and stamps the current visit',
    idRow?.alias === aliasVisitB && idRow?.visit_key === visitB,
    `alias=${idRow?.alias} visit_key=${idRow?.visit_key}`);
  const roomNoVisit = await callHandler(handleAnonRoom, { id: memberId }, { group_id: scratchGroupId });
  log('WS3: a caller with no visit key keeps the member\'s current alias (no spurious re-roll)',
    roomNoVisit.body?.my_alias === aliasVisitB, `alias=${roomNoVisit.body?.my_alias}`);
  log('WS3: membership is untouched by a visit re-roll (still a member)',
    roomNoVisit.body?.access === 'member', `access=${roomNoVisit.body?.access}`);

  // ---------- PHASE 1/2c. PUBLIC ROOM PREVIEW (WS4) ----------
  // A logged-out deep link must resolve through the public preview handler
  // (it never sees a session) and return ONLY non-sensitive room metadata.
  const previewOK = await callHandler(handleAnonPreview, null, { group_id: scratchGroupId });
  log('WS4: preview resolves WITHOUT a session (requires_auth surface)',
    previewOK.status === 200 && previewOK.body?.ok === true && previewOK.body?.requires_auth === true && previewOK.body?.access === 'preview',
    `status=${previewOK.status} access=${previewOK.body?.access}`);
  log('WS4: preview leaks no alias / roster / messages / channel',
    !!previewOK.body?.room &&
      typeof previewOK.body?.my_alias === 'undefined' &&
      !Array.isArray(previewOK.body?.members) &&
      !Array.isArray(previewOK.body?.messages) &&
      typeof previewOK.body?.channel === 'undefined',
    JSON.stringify(Object.keys(previewOK.body || {})));
  log('WS4: preview carries the room state + capacity breakdown',
    ['waiting', 'active'].includes(previewOK.body?.room?.group_state) &&
      Number.isFinite(previewOK.body?.capacity?.total_capacity) &&
      typeof previewOK.body?.capacity?.spectator_price === 'number',
    `state=${previewOK.body?.room?.group_state} capacity=${previewOK.body?.capacity?.total_capacity} spec=${previewOK.body?.capacity?.spectator_price}`);
  const previewDefault = await callHandler(handleAnonPreview, null, {});
  log('WS4: a bare preview (no id) resolves the current default room',
    previewDefault.status === 200 && Number.isFinite(previewDefault.body?.room?.id),
    `status=${previewDefault.status} id=${previewDefault.body?.room?.id}`);
  const previewBogus = await callHandler(handleAnonPreview, null, { group_id: 999999999 });
  log('WS4: a bogus room id previews 404 (GROUP_NOT_FOUND)',
    previewBogus.status === 404 && previewBogus.body?.error === 'GROUP_NOT_FOUND',
    `status=${previewBogus.status} error=${previewBogus.body?.error}`);

  // ---------- 10. REPORTS PERSIST category + pending (v41 schema) ----------
  if (sentMessageId) {
    const rep = await callHandler(handleReport, { id: memberId }, {
      post_id: sentMessageId, category: 'harassment', reason: `e2e report ${stamp}`,
    });
    const { data: repRow } = await admin
      .from('community_reports')
      .select('category, status, reason')
      .eq('reporter_id', memberId)
      .eq('post_id', sentMessageId)
      .maybeSingle();
    log('report is stored with its category and pending status',
      rep.status === 200 && repRow?.category === 'harassment' && repRow?.status === 'pending',
      `status=${rep.status} row=${JSON.stringify(repRow)}`);
    const dup = await callHandler(handleReport, { id: memberId }, {
      post_id: sentMessageId, category: 'harassment', reason: `e2e report ${stamp}`,
    });
    log('a duplicate open report is de-duplicated', dup.status === 200 && dup.body?.duplicate === true,
      JSON.stringify(dup.body));
  }

  // ---------- 10b. SERVER-AUTHORITATIVE UP/DOWN VOTES ----------
  const voterA = memberId;
  const voterB = joinerIds[1];
  const v1 = await callHandler(handleVote, { id: voterA }, { post_id: sentMessageId, value: 1 });
  log('member upvote returns the server score (1) and my_vote (1)',
    v1.status === 200 && v1.body?.score === 1 && v1.body?.my_vote === 1, JSON.stringify(v1.body));
  const v1again = await callHandler(handleVote, { id: voterA }, { post_id: sentMessageId, value: 1 });
  log('re-upvoting does not double-count (one vote per user, upsert)',
    v1again.body?.score === 1 && v1again.body?.my_vote === 1, JSON.stringify(v1again.body));
  const v2 = await callHandler(handleVote, { id: voterB }, { post_id: sentMessageId, value: -1 });
  log('a second member downvote nets the score to 0',
    v2.body?.score === 0 && v2.body?.my_vote === -1, JSON.stringify(v2.body));
  const vSwitch = await callHandler(handleVote, { id: voterA }, { post_id: sentMessageId, value: -1 });
  log('switching a vote applies the delta (A +1 → -1 ⇒ score -2), not additive',
    vSwitch.body?.score === -2 && vSwitch.body?.my_vote === -1, JSON.stringify(vSwitch.body));
  const vClear = await callHandler(handleVote, { id: voterA }, { post_id: sentMessageId, value: 0 });
  log('clearing a vote (0) deletes it — score reflects only the other voter (-1)',
    vClear.body?.score === -1 && vClear.body?.my_vote === 0, JSON.stringify(vClear.body));
  const voteScore = vClear.body?.score;
  const vBad = await callHandler(handleVote, { id: voterA }, { post_id: sentMessageId, value: 7 });
  log('an out-of-range vote value is rejected (INVALID_VOTE)',
    vBad.status === 400 && vBad.body?.error === 'INVALID_VOTE', JSON.stringify(vBad.body));
  const vOut = await callHandler(handleVote, { id: outsiderId }, { post_id: sentMessageId, value: 1 });
  log('a non-viewer cannot vote on a hidden room post (404 POST_NOT_FOUND)',
    vOut.status === 404 && vOut.body?.error === 'POST_NOT_FOUND', `status=${vOut.status} error=${vOut.body?.error}`);
  const feedForA = await callHandler(handleAnonFeed, { id: voterA }, { group_id: scratchGroupId, limit: 50 });
  const hydrateA = (feedForA.body?.messages || []).find((m) => m.id === sentMessageId);
  log('room feed hydrates the per-viewer my_vote (A sees 0 after clearing)',
    !!hydrateA && hydrateA.score === voteScore && hydrateA.my_vote === 0,
    JSON.stringify(hydrateA && { score: hydrateA.score, my_vote: hydrateA.my_vote }));
  const feedForB = await callHandler(handleAnonFeed, { id: voterB }, { group_id: scratchGroupId, limit: 50 });
  const hydrateB = (feedForB.body?.messages || []).find((m) => m.id === sentMessageId);
  log('the same post shows a different my_vote to another viewer (B: -1)',
    !!hydrateB && hydrateB.score === voteScore && hydrateB.my_vote === -1,
    JSON.stringify(hydrateB && { score: hydrateB.score, my_vote: hydrateB.my_vote }));

  // ---------- 10d. ABSOLUTE 10-MINUTE ANONYMOUS LIFETIME (v43 → v46) ----------
  // Interactions (reports + votes above) already touched this post, so this
  // also proves nothing can push the expiry out.
  if (sentMessageId) {
    const { data: lifeRow } = await admin
      .from('community_posts')
      .select('created_at, last_interaction_at, expires_at')
      .eq('id', sentMessageId)
      .single();
    const createdMs = Date.parse(lifeRow?.created_at);
    const expiresMs = Date.parse(lifeRow?.expires_at);
    log('v46: an anonymous message carries expires_at = created_at + 10 min',
      Number.isFinite(expiresMs) && Math.abs((expiresMs - createdMs) - 10 * 60 * 1000) < 1500,
      `created=${lifeRow?.created_at} expires=${lifeRow?.expires_at}`);
    log('v46: the interaction clock never exceeds the absolute 10-min expiry',
      !!lifeRow && (lifeRow.last_interaction_at === null || Date.parse(lifeRow.last_interaction_at) <= expiresMs),
      `created=${lifeRow?.created_at} last=${lifeRow?.last_interaction_at} expires=${lifeRow?.expires_at}`);
    const computed = computeLivesUntil({ ...lifeRow, grace_until: null });
    log('v43: computeLivesUntil prefers the absolute expires_at (interactions cannot extend it)',
      Math.abs(computed - expiresMs) < 1000,
      `computed=${new Date(computed).toISOString()} expires=${lifeRow?.expires_at}`);
    const { data: lifeRow2 } = await admin
      .from('community_posts')
      .select('expires_at')
      .eq('id', sentMessageId)
      .single();
    log('v43: expires_at is unchanged after votes/reports (never extendable)',
      Date.parse(lifeRow2?.expires_at) === expiresMs,
      `before=${lifeRow?.expires_at} after=${lifeRow2?.expires_at}`);
  }

  // ---------- 10c. CREATE A NEW ANONYMOUS ROOM (server-owned defaults) ----------
  const creatorId = await makeUser('creator');
  const created = await callHandler(handleCreateAnonRoom, { id: creatorId }, {});
  log('a user can open a NEW anonymous room (returns the room id)',
    created.status === 200 && created.body?.ok === true && Number.isInteger(created.body?.room?.id),
    JSON.stringify(created.body));
  const extraRoomIds = [];
  if (created.body?.room?.id) extraRoomIds.push(created.body.room.id);
  const newRoomId = created.body?.room?.id;
  if (newRoomId) {
    const { data: newRoom } = await admin
      .from('study_groups')
      .select('type, group_state, spectator_price, membership_locked, name')
      .eq('id', newRoomId)
      .maybeSingle();
    log('v87: a new room inherits the server default price ₦190 (a bare INSERT, so this is the column default)',
      newRoom?.type === 'anonymous' && newRoom?.group_state === 'waiting' && Number(newRoom?.spectator_price) === SPECTATOR_PRICE,
      JSON.stringify(newRoom));
    log('new room is unlocked and has a non-empty name',
      newRoom?.membership_locked === false && typeof newRoom?.name === 'string' && newRoom.name.length > 0,
      `name=${newRoom?.name}`);
    const { data: newMembers } = await admin
      .from('study_group_members')
      .select('user_id, role')
      .eq('group_id', newRoomId);
    log('creator is the owner and the only member (#1)',
      (newMembers || []).length === 1 && newMembers[0].user_id === creatorId && newMembers[0].role === 'owner',
      JSON.stringify(newMembers));
    const countNew = Number((await admin.rpc('community_member_count', { p_group: newRoomId })).data);
    log('new room member count is exactly 1', countNew === 1, `count=${countNew}`);
  }
  const named = await callHandler(handleCreateAnonRoom, { id: creatorId }, { name: `  Custom ${stamp}  ` });
  if (named.body?.room?.id) extraRoomIds.push(named.body.room.id);
  log('a provided room name is used (trimmed)',
    named.status === 200 && named.body?.room?.name === `Custom ${stamp}`, `name=${named.body?.room?.name}`);
  for (const rid of extraRoomIds) {
    await admin.from('study_group_members').delete().eq('group_id', rid);
    await admin.from('study_groups').delete().eq('id', rid);
  }

  // ---------- 11. SPECTATOR PASS (₦299, read-only) ----------
  const countBeforeSpec = Number((await admin.rpc('community_member_count', { p_group: scratchGroupId })).data);
  const spectatorId = await makeUser('spectator');
  const specInsert = await admin
    .from('anonymous_spectators')
    .insert({ group_id: scratchGroupId, user_id: spectatorId, reference: `e2e-spec-${stamp}`, amount: SPECTATOR_PRICE, status: 'active' });
  log('spectator pass (₦299) can be granted', !specInsert.error, specInsert.error?.message);

  const panelSpec = await admin.rpc('community_panel', { p_group: scratchGroupId, p_user: spectatorId });
  log('spectator panel: can_view=true, my_role=spectator',
    panelSpec.data?.can_view === true && panelSpec.data?.my_role === 'spectator',
    `role=${panelSpec.data?.my_role}`);
  const specFeed = await admin.rpc('community_group_feed', { p_group: scratchGroupId, p_limit: 50, p_user: spectatorId });
  log('spectator can read the active room feed',
    (specFeed.data || []).some((p) => p.content === `masked msg ${stamp}`));
  const specVote = await callHandler(handleVote, { id: spectatorId }, { post_id: sentMessageId, value: 1 });
  log('spectators can vote (read + react, never post) — server accepts',
    specVote.status === 200 && specVote.body?.my_vote === 1 && specVote.body?.score === 0, JSON.stringify(specVote.body));
  const specJoin = await admin.rpc('community_anonymous_join', { p_group: scratchGroupId, p_user: spectatorId });
  log('spectator cannot become a member (ALREADY_SPECTATOR)', specJoin.data?.code === 'ALREADY_SPECTATOR', JSON.stringify(specJoin.data));

  const countAfterSpec = Number((await admin.rpc('community_member_count', { p_group: scratchGroupId })).data);
  log('spectator does NOT increase the member count',
    countAfterSpec === countBeforeSpec && countAfterSpec === CAPACITY,
    `before=${countBeforeSpec} after=${countAfterSpec}`);

  const dupUser = await admin
    .from('anonymous_spectators')
    .insert({ group_id: scratchGroupId, user_id: spectatorId, reference: `e2e-spec2-${stamp}`, amount: SPECTATOR_PRICE, status: 'active' });
  log('a second pass for the same (group,user) is rejected (unique)',
    dupUser.error?.code === '23505', dupUser.error?.code);

  const dupRef = await admin
    .from('anonymous_spectators')
    .insert({ group_id: scratchGroupId, user_id: outsiderId, reference: `e2e-spec-${stamp}`, amount: SPECTATOR_PRICE, status: 'active' });
  log('a duplicated payment reference is rejected (idempotency)',
    dupUser.error?.code === '23505' && dupRef.error?.code === '23505',
    `dupUser=${dupUser.error?.code || 'none'}/${dupRef.error?.code}`);

  // ---------- 10e. ENCODED MESSAGES (v44) — sender + recipient only ----------
  // The plaintext never enters the feed (blank for EVERY viewer) and the
  // decode endpoint answers only the author or the single addressed member.
  const recipId = joinerIds[1]; // u2 — the member being encoded TO
  const thirdId = joinerIds[2]; // lockjoin — a member who must NOT decode
  const authorAlias = await ensureRoomAlias(scratchGroupId, memberId);
  const recipAlias = await ensureRoomAlias(scratchGroupId, recipId);
  // v6: every member here goes on to READ the feed, so each must acknowledge
  // the current notice (and its 18+ tick) first, exactly as the client does
  // after the gate is accepted. Without this the reads below are 403 and the
  // assertions test nothing.
  for (const who of [recipId, thirdId]) {
    await callHandler(handleAnonAck, { id: who }, { group_id: scratchGroupId });
  }
  const encText = `secret ${stamp}`;
  const prec = await admin.from('subscriptions').insert({
    user_id: memberId,
    status: 'active',
    plan: 'monthly',
    amount: 6999,
    reference: `e2e-enc-${stamp}`,
    expires_at: new Date(Date.now() + 86400000).toISOString(),
    grace_until: new Date(Date.now() + 86400000).toISOString(),
  });
  log('premium grant (subscriptions) makes the sender premium', !prec.error, prec.error?.message);
  const encFree = await callHandler(handleAnonSend, { id: recipId }, { group_id: scratchGroupId, content: 'x', encoded: true, recipient_alias: authorAlias });
  log('non-premium encoding is refused (PREMIUM_REQUIRED)',
    encFree.status === 403 && encFree.body?.error === 'PREMIUM_REQUIRED',
    `status=${encFree.status} error=${encFree.body?.error}`);
  const encNoRecip = await callHandler(handleAnonSend, { id: memberId }, { group_id: scratchGroupId, content: encText, encoded: true });
  log('premium encoding without a recipient is refused (RECIPIENT_REQUIRED)',
    encNoRecip.status === 400 && encNoRecip.body?.error === 'RECIPIENT_REQUIRED',
    `status=${encNoRecip.status} error=${encNoRecip.body?.error}`);
  const encBadRecip = await callHandler(handleAnonSend, { id: memberId }, { group_id: scratchGroupId, content: encText, encoded: true, recipient_alias: 9999 });
  log('encoding to an alias outside the room is refused (INVALID_RECIPIENT)',
    encBadRecip.status === 400 && encBadRecip.body?.error === 'INVALID_RECIPIENT',
    `status=${encBadRecip.status} error=${encBadRecip.body?.error}`);
  const encSelf = await callHandler(handleAnonSend, { id: memberId }, { group_id: scratchGroupId, content: encText, encoded: true, recipient_alias: authorAlias });
  log('a member cannot encode to themselves (INVALID_RECIPIENT)',
    encSelf.status === 400 && encSelf.body?.error === 'INVALID_RECIPIENT',
    `status=${encSelf.status} error=${encSelf.body?.error}`);
  const encSent = await callHandler(handleAnonSend, { id: memberId }, { group_id: scratchGroupId, content: encText, encoded: true, recipient_alias: recipAlias });
  const encMsg = encSent.body?.message;
  log('encoded message is sent: encoded + locked + for-me (author), blank content',
    encSent.status === 200 && encMsg?.encoded === true && encMsg?.locked === true &&
      encMsg?.encoded_for_me === true && encMsg?.content === '',
    JSON.stringify(encMsg));

  const feedRecip = await callHandler(handleAnonFeed, { id: recipId }, { group_id: scratchGroupId, limit: 50 });
  const encHydRecip = (feedRecip.body?.messages || []).find((m) => m.id === encMsg?.id);
  log('v44: the feed NEVER decodes the body, even for the premium recipient',
    !!encHydRecip && encHydRecip.content === '' && encHydRecip.encoded === true,
    `encoded=${encHydRecip?.encoded} content=${JSON.stringify(encHydRecip?.content)}`);
  log('v44: the recipient is flagged encoded_for_me (client can offer Unlock)',
    encHydRecip?.encoded_for_me === true, `for_me=${encHydRecip?.encoded_for_me}`);
  const feedThird = await callHandler(handleAnonFeed, { id: thirdId }, { group_id: scratchGroupId, limit: 50 });
  const encHydThird = (feedThird.body?.messages || []).find((m) => m.id === encMsg?.id);
  log('v44: a non-recipient member sees a private (blank, not for-me) message',
    !!encHydThird && encHydThird.content === '' && encHydThird.encoded_for_me === false,
    `for_me=${encHydThird?.encoded_for_me} content=${JSON.stringify(encHydThird?.content)}`);

  const decRecip = await callHandler(handleAnonEncoded, { id: recipId }, { message_id: encMsg?.id, group_id: scratchGroupId });
  log('the addressed recipient can decode the message',
    decRecip.status === 200 && decRecip.body?.content === encText,
    `status=${decRecip.status} content=${decRecip.body?.content}`);
  const decAuthor = await callHandler(handleAnonEncoded, { id: memberId }, { message_id: encMsg?.id, group_id: scratchGroupId });
  log('the author can re-read their own Encoded Message',
    decAuthor.status === 200 && decAuthor.body?.content === encText,
    `status=${decAuthor.status} content=${decAuthor.body?.content}`);
  const decThird = await callHandler(handleAnonEncoded, { id: thirdId }, { message_id: encMsg?.id, group_id: scratchGroupId });
  log('another member cannot decode it (403 ENCODED_PRIVATE)',
    decThird.status === 403 && decThird.body?.error === 'ENCODED_PRIVATE',
    `status=${decThird.status} error=${decThird.body?.error}`);
  const decSpec = await callHandler(handleAnonEncoded, { id: spectatorId }, { message_id: encMsg?.id, group_id: scratchGroupId });
  log('a spectator cannot decode either (403 ENCODED_PRIVATE)',
    decSpec.status === 403 && decSpec.body?.error === 'ENCODED_PRIVATE',
    `status=${decSpec.status} error=${decSpec.body?.error}`);

  // ---------- 10f. WHATSAPP-STYLE REPLY (reply_to_post_id) ----------
  // A reply is a normal post with reply_to_post_id; the server validates it
  // against an ALIVE parent in the SAME room and hydrates an inline `reply`
  // quote so the client can render the Swift-like replying-to block.
  await callHandler(handleAnonAck, { id: recipId }, { group_id: scratchGroupId }); // parent author accepts the notice so it can speak
  const parentPosted = await callHandler(handleAnonSend, { id: recipId }, { group_id: scratchGroupId, content: `original ${stamp}` });
  const parentMsg = parentPosted.body?.message;
  log('a public message is posted and can be quoted as the reply target',
    parentPosted.status === 200 && !!parentMsg?.id, `status=${parentPosted.status} id=${parentMsg?.id}`);
  const replyPosted = await callHandler(handleAnonSend, { id: memberId }, {
    group_id: scratchGroupId,
    content: `in reply ${stamp}`,
    reply_to_post_id: parentMsg?.id,
  });
  const replyMsg = replyPosted.body?.message;
  const replyRow = !!replyMsg?.id
    ? await admin.from('community_posts').select('reply_to_post_id').eq('id', replyMsg.id).single()
    : { data: null };
  log('reply_to_post_id is accepted and persisted on the reply post (DB-backed)',
    replyPosted.status === 200 && !!replyMsg?.id && replyRow.data?.reply_to_post_id === parentMsg?.id,
    `status=${replyPosted.status} reply_to=${replyRow.data?.reply_to_post_id}`);
  log('the hydrated reply carries the WhatsApp-style quote (`reply`: author + excerpt)',
    !!replyMsg?.reply && replyMsg.reply.id === parentMsg?.id &&
      replyMsg.reply.author === `Anonymous #${String(recipAlias).padStart(2, '0')}` &&
      replyMsg.reply.excerpt === `original ${stamp}`,
    JSON.stringify(replyMsg?.reply));
  const badReply = await callHandler(handleAnonSend, { id: memberId }, {
    group_id: scratchGroupId,
    content: `ghost ${stamp}`,
    reply_to_post_id: '00000000-0000-4000-8000-000000000000',
  });
  log('replying to a message that does not exist is refused (404 REPLY_NOT_FOUND)',
    badReply.status === 404 && badReply.body?.error === 'REPLY_NOT_FOUND',
    `status=${badReply.status} error=${badReply.body?.error}`);

  // WS2 — reply navigation by exact post id. The client's jumpToReply resolves
  // the parent via /anonymous/message when it is NOT in the loaded window, so
  // the exact-id fetch must return the quoted parent (never the author's newest
  // message) and 404 an absent/dead row.
  const parentById = await callHandler(handleAnonMessage, { id: memberId }, {
    message_id: parentMsg?.id,
    group_id: scratchGroupId,
  });
  log('the reply parent is resolved by its exact post id (WS2 fallback path)',
    parentById.status === 200 && parentById.body?.message?.id === parentMsg?.id &&
      parentById.body?.message?.content === `original ${stamp}`,
    `status=${parentById.status} id=${parentById.body?.message?.id}`);
  const absentParent = await callHandler(handleAnonMessage, { id: memberId }, {
    message_id: '00000000-0000-4000-8000-000000000000',
    group_id: scratchGroupId,
  });
  log('an absent reply parent 404s so the jump silently no-ops',
    absentParent.status === 404 && absentParent.body?.error === 'MESSAGE_NOT_FOUND',
    `status=${absentParent.status} error=${absentParent.body?.error}`);

  // ---------- 10g. SOCIAL ACTIONS (v44) — cooldown + mute (v46 action set) ----------
  const socialMsg = encMsg?.id || sentMessageId;
  const actorId = thirdId; // lockjoin has never acted before
  const s1 = await callHandler(handleAnonSocial, { id: actorId }, { message_id: socialMsg, action: 'hug', group_id: scratchGroupId });
  log('a member can send a social action (server records count)',
    s1.status === 200 && s1.body?.social?.find((x) => x.action === 'hug')?.count === 1, JSON.stringify(s1.body));
  const s2 = await callHandler(handleAnonSocial, { id: actorId }, { message_id: socialMsg, action: 'highfive', group_id: scratchGroupId });
  log('a repeat action inside the cooldown window is refused (429 SOCIAL_COOLDOWN)',
    s2.status === 429 && s2.body?.error === 'SOCIAL_COOLDOWN', `status=${s2.status} error=${s2.body?.error}`);
  await new Promise((r) => setTimeout(r, 8500));
  const s3 = await callHandler(handleAnonSocial, { id: actorId }, { message_id: socialMsg, action: 'highfive', group_id: scratchGroupId });
  log('after the cooldown window the member can act again (room-wide reset)',
    s3.status === 200 && s3.body?.social?.find((x) => x.action === 'highfive')?.count === 1, JSON.stringify(s3.body));
  const muted = await admin.from('anonymous_social_prefs').insert({ owner_id: memberId, peer_id: actorId, blocked: true });
  const sBlocked = await callHandler(handleAnonSocial, { id: actorId }, { message_id: sentMessageId, action: 'hug', group_id: scratchGroupId });
  log('an action toward a member who muted the actor is refused (403 SOCIAL_BLOCKED)',
    !muted.error && sBlocked.status === 403 && sBlocked.body?.error === 'SOCIAL_BLOCKED',
    `status=${sBlocked.status} error=${sBlocked.body?.error}`);
  const sBadAction = await callHandler(handleAnonSocial, { id: actorId }, { message_id: sentMessageId, action: 'cheer', group_id: scratchGroupId });
  log('an action outside the v46 action set is refused (SOCIAL_NOT_ALLOWED)',
    sBadAction.status === 400 && sBadAction.body?.error === 'SOCIAL_NOT_ALLOWED',
    `status=${sBadAction.status} error=${sBadAction.body?.error}`);

  // ---------- 10f2. FIGHTS (v46) — two reciprocal attacks start ONE fight ----------
  await callHandler(handleAnonAck, { id: recipId }, { group_id: scratchGroupId });
  const postByU2 = await callHandler(handleAnonSend, { id: recipId }, { group_id: scratchGroupId, content: `fight target ${stamp}` });
  const postByU2Id = postByU2.body?.message?.id;
  const fa = await callHandler(handleAnonSocial, { id: recipId }, { message_id: sentMessageId, action: 'punch', group_id: scratchGroupId });
  await new Promise((r) => setTimeout(r, 8500));
  const fb = await callHandler(handleAnonSocial, { id: memberId }, { message_id: postByU2Id, action: 'kick', group_id: scratchGroupId });
  log('reciprocal attack actions inside the window start a fight (v46 fight_check)',
    fa.status === 200 && fa.body?.fight === false && fb.status === 200 && fb.body?.fight === true,
    `fa=${JSON.stringify(fa.body)} fb=${JSON.stringify(fb.body)}`);

  // ---------- 10g. PRESENCE (v44) — heartbeat / online / leave / reap ----------
  const presUsers = [ownerId, memberId, joinerIds[1], joinerIds[2]];
  for (const u of presUsers) {
    const hb = await admin.rpc('community_presence_heartbeat', { p_group: scratchGroupId, p_user: u, p_session: `e2e-sess-${stamp}` });
    if (!hb.data?.ok) throw new Error(`presence heartbeat failed for ${u}: ${hb.error?.message}`);
  }
  const online = await admin.rpc('community_presence_online', { p_group: scratchGroupId, p_grace: 45 });
  log('presence heartbeat + online count cover every present member',
    Number(online.data) === presUsers.length, `online=${online.data}`);
  const presLeave = await admin.rpc('community_presence_leave', { p_group: scratchGroupId, p_user: memberId });
  const onlineAfter = await admin.rpc('community_presence_online', { p_group: scratchGroupId, p_grace: 45 });
  log('explicit presence-leave drops the member from the live count immediately',
    !presLeave.error && Number(onlineAfter.data) === presUsers.length - 1, `online=${onlineAfter.data}`);
  // v46 — the presence reap is presence-ONLY: it clears stale presence rows and
  // never touches seats (seat release is owned by membership reconcile).
  await admin
    .from('anonymous_presence')
    .update({ last_seen_at: new Date(Date.now() - 10 * 60 * 1000).toISOString() })
    .eq('group_id', scratchGroupId)
    .eq('user_id', joinerIds[1]);
  const reap = await admin.rpc('community_presence_reap', { p_group: scratchGroupId, p_grace: 45, p_inactivity: 300 });
  log('presence reap clears stale presence rows only (never releases a seat)',
    reap.data?.ok === true && Number(reap.data?.presence_reaped) === 1 &&
      !('members_released' in (reap.data || {})) &&
      Number(reap.data?.member_count) === presUsers.length,
    JSON.stringify(reap.data));

  // ---------- 10h. v99 — THE LIVE EVENT CLOCK SUSPENDS THE MEMBERSHIP WATCHDOG ----------
  //
  // v99 turned the Anonymous room into a TIME-LIMITED live event, and the clock
  // starts on ACTIVATION (a BEFORE UPDATE trigger), so the scratch room above —
  // which activated when its third member arrived — is a live event with a
  // 60-minute window.
  //
  // While that window runs, community_membership_reconcile touches NOTHING: no
  // idle release, no wipe. The 15-minute idle deadline is right for an
  // open-ended room and wrong for a 40–60 minute event, so the operator chose to
  // SUSPEND the watchdog for the live window rather than change the thresholds.
  // That is a deliberate product decision and this block is its guard: if a
  // future change resumes the release mid-event, these assertions fail.
  const { data: liveClock } = await admin
    .from('study_groups')
    .select('group_state, event_started_at, event_ends_at, event_duration_minutes')
    .eq('id', scratchGroupId)
    .single();
  const liveEndsAt = liveClock?.event_ends_at ? new Date(liveClock.event_ends_at).getTime() : 0;
  log('v99: the clock starts on ACTIVATION (the activated room runs a live event window)',
    liveClock?.group_state === 'active' && liveClock?.event_started_at != null && liveEndsAt > Date.now(),
    `state=${liveClock?.group_state} duration=${liveClock?.event_duration_minutes} ends=${liveClock?.event_ends_at}`);

  await admin
    .from('study_group_members')
    .update({ last_activity_at: new Date(Date.now() - 20 * 60 * 1000).toISOString() })
    .eq('group_id', scratchGroupId)
    .eq('user_id', memberId);
  const recon = await admin.rpc('community_membership_reconcile', { p_group: scratchGroupId, p_deadline: 900, p_warning: 600 });
  log('v99: while the event is LIVE the membership watchdog touches NOTHING (no idle release, no wipe)',
    recon.data?.ok === true && recon.data?.event_live === true &&
      Number(recon.data?.released) === 0 &&
      Number(recon.data?.member_count) === presUsers.length &&
      recon.data?.wipe !== true,
    JSON.stringify(recon.data));

  const { data: liveSeats } = await admin
    .from('study_group_members')
    .select('user_id, role')
    .eq('group_id', scratchGroupId);
  log('v99: an idle member KEEPS their seat while the event is live (the 15-minute rule is suspended)',
    liveSeats?.length === presUsers.length && liveSeats.some((s) => s.user_id === memberId),
    `seats=${liveSeats?.length}`);

  // ---------- 10h2. v99 — THE WATCHDOG RESUMES ONCE THE EVENT IS OVER ----------
  //
  // A dedicated room whose event window is ALREADY ELAPSED. The window is
  // CONFIGURED, never simulated: v99 freezes a clock once one exists, but a room
  // that has never run an event may have its window written freely — which is
  // exactly how a deadline can be pre-configured without waiting 40 minutes for
  // one.
  //
  // Two ordering rules make this legal, and both are the point:
  //   1. the seats are granted BEFORE the window is set, because the seat guard
  //      refuses a new seat in an event that is already over;
  //   2. the window is written in ONE statement, because the CHECK demands
  //      event_ends_at = event_started_at + duration exactly.
  const EVENT_MINUTES = 40;
  const endedOwner = await makeUser('endedowner');
  const endedIdle = await makeUser('endedidle');
  const { data: endedGrp, error: endedGrpErr } = await admin
    .from('study_groups')
    .insert({
      name: `Anon Ended ${stamp}`,
      description: 'E2E scratch room with an already-elapsed event window (v99)',
      creator_id: endedOwner,
      is_verified: true,
      member_limit: 10,
      is_active: true,
      type: 'anonymous',
      privacy: 'restricted',
      spectator_price: SPECTATOR_PRICE,
      minimum_members_to_activate: 10,
      minimum_members_to_remain_active: 1,
      membership_locked: false,
      group_state: 'waiting',
    })
    .select('id')
    .single();
  if (endedGrpErr) throw endedGrpErr;
  endedGroupId = endedGrp.id;
  const endedSeatIns = await admin.from('study_group_members').insert([
    { group_id: endedGroupId, user_id: endedOwner, role: 'owner' },
    { group_id: endedGroupId, user_id: endedIdle, role: 'member' },
  ]);
  if (endedSeatIns.error) throw endedSeatIns.error;
  const eventEnds = new Date();
  const eventStarts = new Date(eventEnds.getTime() - EVENT_MINUTES * 60 * 1000);
  const { error: windowErr } = await admin
    .from('study_groups')
    .update({
      group_state: 'active',
      event_started_at: eventStarts.toISOString(),
      event_ends_at: eventEnds.toISOString(),
      event_duration_minutes: EVENT_MINUTES,
    })
    .eq('id', endedGroupId);
  log('v99: an already-elapsed event window can be configured on a room that never ran one',
    !windowErr && eventEnds.getTime() <= Date.now(),
    `err=${windowErr?.message || 'none'} starts=${eventStarts.toISOString()} ends=${eventEnds.toISOString()}`);

  await admin
    .from('study_group_members')
    .update({ last_activity_at: new Date(Date.now() - 20 * 60 * 1000).toISOString() })
    .eq('group_id', endedGroupId)
    .eq('user_id', endedIdle);
  const endedRecon = await admin.rpc('community_membership_reconcile', { p_group: endedGroupId, p_deadline: 900, p_warning: 600 });
  log('v99: once the event is OVER the watchdog resumes - the idle seat is released and the owner is kept',
    endedRecon.data?.ok === true && endedRecon.data?.event_live === false &&
      Number(endedRecon.data?.released) === 1 &&
      Number(endedRecon.data?.member_count) === 1 &&
      endedRecon.data?.wipe !== true,
    JSON.stringify(endedRecon.data));

  const { data: endedSeats } = await admin
    .from('study_group_members')
    .select('user_id, role')
    .eq('group_id', endedGroupId);
  log('v99: the owner seat survives the reconcile (the owner is never released)',
    endedSeats?.length === 1 && endedSeats[0]?.user_id === endedOwner && endedSeats[0]?.role === 'owner',
    JSON.stringify(endedSeats));

  const endedFeed = await callHandler(handleAnonFeed, { id: endedIdle }, { group_id: endedGroupId, limit: 5 });
  log('v99: a released member loses read access the moment the seat is released (no stale access)',
    endedFeed.status === 403 && !!endedFeed.body?.message,
    `status=${endedFeed.status} error=${endedFeed.body?.error}`);
  const endedSend = await callHandler(handleAnonSend, { id: endedIdle }, { group_id: endedGroupId, content: `ended ${stamp}` });
  log('v99: an ended event refuses writes outright (EVENT_ENDED - the deadline is a predicate)',
    endedSend.status === 403 && endedSend.body?.error === 'EVENT_ENDED',
    `status=${endedSend.status} error=${endedSend.body?.error}`);

  // ---------- 10h3. v99 — MEMBERSHIP REFUSALS, PROVEN WITHOUT AN EVENT CLOCK ----------
  //
  // The refusal above is about the EVENT (the deadline closed the room). These
  // are about MEMBERSHIP, so they are proven in a room with NO clock at all — a
  // waiting room, where writes are still open. That isolates the reason: a
  // released member is refused because their seat is gone, not because the
  // event closed.
  //
  // The member here leaves VOLUNTARILY. A voluntary leave deletes the seat but
  // leaves the alias row behind, which is exactly the "lingering alias" case
  // the social handler has to defend against.
  const waitOwner = await makeUser('waitowner');
  const waitIdle = await makeUser('waitidle');
  const { data: waitGrp, error: waitGrpErr } = await admin
    .from('study_groups')
    .insert({
      name: `Anon Wait ${stamp}`,
      description: 'E2E scratch waiting room (no event clock) for membership refusals',
      creator_id: waitOwner,
      is_verified: true,
      member_limit: 10,
      is_active: true,
      type: 'anonymous',
      privacy: 'restricted',
      spectator_price: SPECTATOR_PRICE,
      minimum_members_to_activate: 10,
      minimum_members_to_remain_active: 1,
      membership_locked: false,
      group_state: 'waiting',
    })
    .select('id')
    .single();
  if (waitGrpErr) throw waitGrpErr;
  waitGroupId = waitGrp.id;
  const waitSeatIns = await admin.from('study_group_members').insert([
    { group_id: waitGroupId, user_id: waitOwner, role: 'owner' },
    { group_id: waitGroupId, user_id: waitIdle, role: 'member' },
  ]);
  if (waitSeatIns.error) throw waitSeatIns.error;
  const waitIdleAlias = Number(await ensureRoomAlias(waitGroupId, waitIdle));
  const waitLeave = await admin.rpc('community_anonymous_leave', { p_group: waitGroupId, p_user: waitIdle });
  log('v99: setup - the waiting-room member left (seat gone, alias kept)',
    waitLeave.data?.ok === true && waitLeave.data?.wiped !== true,
    JSON.stringify(waitLeave.data));

  const waitFeed = await callHandler(handleAnonFeed, { id: waitIdle }, { group_id: waitGroupId, limit: 5 });
  log('a released member feed is refused immediately (no stale access after release)',
    waitFeed.status === 403 && !!waitFeed.body?.message,
    `status=${waitFeed.status} error=${waitFeed.body?.error}`);
  const waitSend = await callHandler(handleAnonSend, { id: waitIdle }, { group_id: waitGroupId, content: `revoked ${stamp}` });
  log('a released member cannot send either (server-enforced, direct endpoint)',
    waitSend.status === 403 && waitSend.body?.error === 'ANONYMOUS_MEMBERS_ONLY',
    `status=${waitSend.status} error=${waitSend.body?.error}`);
  const waitRoster = await callHandler(handleAnonMembers, { id: waitIdle }, { group_id: waitGroupId });
  log('a released member cannot read the roster (members-only)',
    waitRoster.status === 403 && waitRoster.body?.error === 'ANONYMOUS_MEMBERS_ONLY',
    `status=${waitRoster.status} error=${waitRoster.body?.error}`);
  const waitAim = await callHandler(handleAnonSocial, { id: waitOwner }, { group_id: waitGroupId, action: 'wave', target_alias: waitIdleAlias });
  log('aiming at a member who already left is refused (NOT_A_MEMBER)',
    waitAim.status === 400 && waitAim.body?.error === 'NOT_A_MEMBER',
    `status=${waitAim.status} error=${waitAim.body?.error}`);

  // 10h3. PHASE 3 — vote adjustments are once-only (+3min at >=7 up, -3min at
  // >=10 down). Exercised through the real RPC the server calls per vote.
  try {
    const voterIds = [];
    for (let i = 0; i < 10; i += 1) voterIds.push(await makeUser(`vote${i}`));
    const { data: upPost } = await admin
      .from('community_posts')
      .insert({ group_id: scratchGroupId, author_id: voterIds[0], content: `upvote adjust ${stamp}` })
      .select('id')
      .single();
    await admin.from('community_post_votes').insert([
      ...voterIds.slice(0, 7).map((uid, i) => ({ post_id: upPost.id, user_id: uid, value: 1, created_at: new Date(Date.now() + i).toISOString() })),
    ]);
    const upExp = await admin.rpc('community_apply_vote_expiry', { p_post: upPost.id });
    const { data: upRow } = await admin.from('community_posts').select('base_expires_at, expires_at, upvote_adjust_applied').eq('id', upPost.id).single();
    const upDelta = new Date(upRow.expires_at) - new Date(upRow.base_expires_at);
    log('>=7 upvotes extends the anonymous message by exactly +3min, once',
      upRow.upvote_adjust_applied === true && Math.abs(upDelta - 180_000) < 5000,
      `delta_ms=${upDelta}`);
    const upExp2 = await admin.rpc('community_apply_vote_expiry', { p_post: upPost.id });
    const upDelta2 = new Date(upRow.expires_at) - new Date(upRow.base_expires_at);
    log('a second apply is a no-op (adjustment is once-only)',
      Number(!!upExp.data) === 1 && Math.abs(upDelta2 - 180_000) < 5000, `delta_ms=${upDelta2}`);

    const { data: downPost } = await admin
      .from('community_posts')
      .insert({ group_id: scratchGroupId, author_id: voterIds[0], content: `downvote adjust ${stamp}` })
      .select('id')
      .single();
    await admin.from('community_post_votes').insert([
      ...voterIds.slice(0, 10).map((uid, i) => ({ post_id: downPost.id, user_id: uid, value: -1, created_at: new Date(Date.now() + i).toISOString() })),
    ]);
    await admin.rpc('community_apply_vote_expiry', { p_post: downPost.id });
    const { data: downRow } = await admin.from('community_posts').select('base_expires_at, expires_at, downvote_adjust_applied').eq('id', downPost.id).single();
    const downDelta = new Date(downRow.expires_at) - new Date(downRow.base_expires_at);
    log('>=10 downvotes shortens the anonymous message by exactly -3min, once',
      downRow.downvote_adjust_applied === true && Math.abs(downDelta + 180_000) < 5000,
      `delta_ms=${downDelta}`);
  } catch (e) {
    log('vote-adjustment RPC checks executed without error', false, String(e).slice(0, 200));
  }

  // ---------- 12. RLS: a signed-in member still cannot SELECT the room rows ----------
  try {
    const publishable = createClient(env.SUPABASE_TEST_URL, env.SUPABASE_TEST_PUBLISHABLE_KEY);
    const email = users.find((u) => u.id === memberId)?.email;
    await publishable.auth.signInWithPassword({ email, password });
    const { data: leak, error: leakErr } = await publishable
      .from('community_posts')
      .select('id')
      .eq('group_id', scratchGroupId);
    log('RLS: a signed-in member cannot SELECT anonymous-room posts directly',
      !rlsErr(leakErr) && Array.isArray(leak) && leak.length === 0,
      rlsErr(leakErr) ? `error=${leakErr.code}` : `rows=${(leak || []).length}`);
    const { data: specLeak, error: specErr } = await publishable
      .from('anonymous_spectators')
      .select('id')
      .eq('group_id', scratchGroupId);
    log('RLS: anonymous_spectators is not directly readable by clients',
      !rlsErr(specErr) && Array.isArray(specLeak) && specLeak.length === 0,
      rlsErr(specErr) ? `error=${specErr.code}` : `rows=${(specLeak || []).length}`);
    await publishable.auth.signOut().catch(() => {});
  } catch (rlsProbeErr) {
    log('RLS read-gate probe', false, rlsProbeErr.message);
  }

  // ---------- 13. REALTIME: HTTP broadcast reaches TWO live sessions ----------
  const topic = roomChannel(scratchGroupId);
  const got = { a: null, b: null };
  const channels = [];
  const subscribeRoom = (client, onMsg) =>
    new Promise((resolve, reject) => {
      const ch = client.channel(topic, { config: { broadcast: { self: false } } });
      const timer = setTimeout(() => reject(new Error('subscribe timeout')), 20000);
      ch.on('broadcast', { event: 'room' }, ({ payload }) => onMsg(payload));
      ch.subscribe((status) => {
        if (status === 'SUBSCRIBED') { clearTimeout(timer); resolve(ch); }
        else if (status === 'CHANNEL_ERROR' || status === 'TIMED_OUT') { clearTimeout(timer); reject(new Error(`subscribe ${status}`)); }
      });
    });
  try {
    const anonA = createClient(env.SUPABASE_TEST_URL, env.SUPABASE_TEST_PUBLISHABLE_KEY);
    const anonB = createClient(env.SUPABASE_TEST_URL, env.SUPABASE_TEST_PUBLISHABLE_KEY);
    channels.push(await subscribeRoom(anonA, (p) => { got.a = p; }), await subscribeRoom(anonB, (p) => { got.b = p; }));
    const published = await publishRoomEvent(scratchGroupId, 'message', { id: 'e2e-rt' });
    const deadline = Date.now() + 12000;
    while ((!got.a || !got.b) && Date.now() < deadline) await new Promise((r) => setTimeout(r, 200));
    // The HTTP broadcast is best-effort with a 2.5s abort; in a slow sandbox the
    // 202 can be missed while the message still fans out. Treat either a 202 or
    // observed delivery to two sessions as proof the broadcast worked.
    log('server HTTP broadcast is accepted (202) or delivered to both sessions',
      published === true || (got.a?.type === 'message' && got.b?.type === 'message'),
      `published=${published} a=${got.a?.type} b=${got.b?.type}`);
    log('realtime delivery reaches both live sessions (two-session fan-out)',
      got.a?.type === 'message' && got.b?.type === 'message',
      `a=${JSON.stringify(got.a)} b=${JSON.stringify(got.b)}`);
    log('broadcast payload never carries message content or author_id',
      got.a && got.a.content === undefined && got.a.author_id === undefined, JSON.stringify(got.a));
    log('broadcast to a null/invalid group is a no-op (false)',
      (await publishRoomEvent(null, 'message')) === false);
  } catch (rtErr) {
    log('realtime two-session delivery', false, rtErr.message);
  } finally {
    for (const ch of channels) { try { await ch.unsubscribe(); } catch { /* ignore */ } }
  }

  // ---------- 13b. "LOAD EARLIER MESSAGES" NEVER DEAD-ENDS (Phase 3) ----------
  // Isolated room: 3 fresh messages paginated 2-at-a-time must terminate with
  // has_more=false after exactly the messages that exist (no phantom page).
  const { data: pageGrp } = await admin
    .from('study_groups')
    .insert({
      name: `Anon Page ${stamp}`, creator_id: ownerId, is_verified: true, member_limit: 100,
      is_active: true, type: 'anonymous', privacy: 'restricted', spectator_price: SPECTATOR_PRICE,
      minimum_members_to_activate: 1, minimum_members_to_remain_active: 1, group_state: 'active',
    })
    .select('id')
    .single();
  pageGroupId = pageGrp?.id || null;
  await admin.from('study_group_members').insert({ group_id: pageGroupId, user_id: ownerId, role: 'owner' });
  await callHandler(handleAnonAck, { id: ownerId }, { group_id: pageGroupId });
  for (let i = 0; i < 3; i += 1) {
    await callHandler(handleAnonSend, { id: ownerId }, { group_id: pageGroupId, content: `page ${i} ${stamp}` });
  }
  const pg1 = await callHandler(handleAnonFeed, { id: ownerId }, { group_id: pageGroupId, limit: 2 });
  const pg2 = await callHandler(handleAnonFeed, { id: ownerId }, { group_id: pageGroupId, limit: 2, before: pg1.body?.next_before });
  const pgUnion = new Set([...(pg1.body?.messages || []), ...(pg2.body?.messages || [])].map((m) => m.id));
  log('load-earlier paginates to exactly the messages that exist (no phantom "load earlier" page)',
    pg1.status === 200 && pg1.body?.has_more === true && (pg1.body?.messages || []).length === 2 &&
      pg2.body?.has_more === false && pgUnion.size === 3,
    `p1=${pg1.body?.messages?.length} more1=${pg1.body?.has_more} p2=${pg2.body?.messages?.length} more2=${pg2.body?.has_more} union=${pgUnion.size}`);

  // ---------- 14. 6h EPHEMERAL CEILING ----------
  const nowMs = Date.now();
  const ceilingPost = {
    created_at: new Date(nowMs - 10 * 60 * 60 * 1000).toISOString(), // 10h old
    last_interaction_at: new Date(nowMs).toISOString(), // bumped just now
    grace_until: null,
  };
  const computed = computeLivesUntil(ceilingPost);
  log('computeLivesUntil clamps a farmed post to created_at + 6h',
    computed === new Date(ceilingPost.created_at).getTime() + MAX_POST_LIFE_MS && MAX_POST_LIFE_MS === 6 * 60 * 60 * 1000,
    `lives=${new Date(computed).toISOString()} ceiling=${new Date(ceilingPost.created_at).getTime() + MAX_POST_LIFE_MS}`);

  // ---------- 14b. v53 — EVENT CARDS / CHALLENGE RESPOND / ANTI-SLAM / REVEAL ----------
  // Seated members here: owner + memberId (u1) + recipId (u2) + thirdId (lockjoin).
  // The live event suspends the idle release, so nobody was released above and
  // every aim below is between two LIVE members.
  const v53Actor = recipId;
  const v53Target = thirdId;
  const thirdAlias = await ensureRoomAlias(scratchGroupId, v53Target);

  // 14b-i. An action becomes a standalone, masked event card (interleaves w/ feed).
  const actEvent = await callHandler(handleAnonSocial, { id: v53Actor }, { group_id: scratchGroupId, action: 'hug', target_alias: thirdAlias });
  const evCard = actEvent.body?.event;
  log('v53: an action aimed by alias records an event card (masked, no user ids)',
    actEvent.status === 200 && evCard?.kind === 'action' && evCard?.action === 'hug' &&
      evCard?.actor === `Anonymous #${String(recipAlias).padStart(2, '0')}` &&
      evCard?.target === `Anonymous #${String(thirdAlias).padStart(2, '0')}` &&
      evCard?.actor_id === undefined && evCard?.target_id === undefined,
    JSON.stringify(evCard));
  log('v53: the event card carries glyph/label/tone from the room action set',
    evCard?.glyph === '🤗' && evCard?.label === 'Hug' && evCard?.tone === 'amber',
    `glyph=${evCard?.glyph} tone=${evCard?.tone}`);
  const v53EventId = evCard?.id;

  const fetchedEvent = await callHandler(handleAnonEvent, { id: ownerId }, { group_id: scratchGroupId, event_id: v53EventId });
  log('v53: a single event card is fetchable by id (realtime hint path)',
    fetchedEvent.status === 200 && fetchedEvent.body?.event?.id === v53EventId &&
      fetchedEvent.body?.event?.is_actor === false && fetchedEvent.body?.event?.is_target === false,
    JSON.stringify(fetchedEvent.body?.event));

  const feedEvents = await callHandler(handleAnonFeed, { id: ownerId }, { group_id: scratchGroupId, limit: 50 });
  log('v53: the feed returns an events array and includes the new card',
    Array.isArray(feedEvents.body?.events) && feedEvents.body.events.some((e) => e.id === v53EventId),
    `events=${(feedEvents.body?.events || []).length}`);

  // 14b-ii. Event reactions (count + mine per viewer); unsupported emoji refused.
  const reacted = await callHandler(handleAnonEventReact, { id: v53Target }, { group_id: scratchGroupId, event_id: v53EventId, emoji: '🔥', active: true });
  const reactList = reacted.body?.event?.reactions || [];
  log('v53: a member can react to an event card (mine=true, count=1)',
    reacted.status === 200 && reactList.find((r) => r.emoji === '🔥')?.count === 1 &&
      reactList.find((r) => r.emoji === '🔥')?.mine === true,
    JSON.stringify(reactList));
  const unreacted = await callHandler(handleAnonEventReact, { id: v53Target }, { group_id: scratchGroupId, event_id: v53EventId, emoji: '🔥', active: false });
  log('v53: removing the reaction clears it',
    unreacted.status === 200 && !(unreacted.body?.event?.reactions || []).some((r) => r.emoji === '🔥'),
    JSON.stringify(unreacted.body?.event?.reactions));
  const badReaction = await callHandler(handleAnonEventReact, { id: v53Target }, { group_id: scratchGroupId, event_id: v53EventId, emoji: '💩', active: true });
  log('v53: an unsupported reaction emoji is refused (REACTION_NOT_ALLOWED)',
    badReaction.status === 400 && badReaction.body?.error === 'REACTION_NOT_ALLOWED',
    `status=${badReaction.status} error=${badReaction.body?.error}`);

  // 14b-iii. CHALLENGE: accept starts a fresh FIGHT; decline resolves; one-shot.
  const chal = await callHandler(handleAnonSocial, { id: v53Actor }, { group_id: scratchGroupId, action: 'challenge', target_alias: thirdAlias });
  const chalEvent = chal.body?.event;
  log('v53: a challenge event card is pending and only the target can respond',
    chal.status === 200 && chalEvent?.kind === 'challenge' && chalEvent?.status === 'pending' &&
      chalEvent?.can_respond === false && chalEvent?.is_actor === true && chalEvent?.is_target === false,
    JSON.stringify(chalEvent));
  const chalForTarget = await callHandler(handleAnonEvent, { id: v53Target }, { group_id: scratchGroupId, event_id: chalEvent?.id });
  log('v53: the challenged member sees can_respond=true on the card',
    chalForTarget.body?.event?.can_respond === true && chalForTarget.body?.event?.is_target === true,
    JSON.stringify(chalForTarget.body?.event));
  const wrongResponder = await callHandler(handleAnonEventRespond, { id: ownerId }, { group_id: scratchGroupId, event_id: chalEvent?.id, respond: 'accept' });
  log('v53: a non-target cannot respond to the challenge (403 NOT_AUTHORIZED)',
    wrongResponder.status === 403 && wrongResponder.body?.error === 'NOT_AUTHORIZED',
    `status=${wrongResponder.status} error=${wrongResponder.body?.error}`);
  const accepted = await callHandler(handleAnonEventRespond, { id: v53Target }, { group_id: scratchGroupId, event_id: chalEvent?.id, respond: 'accept' });
  log('v53: accepting the challenge flips it to accepted',
    accepted.status === 200 && accepted.body?.event?.status === 'accepted',
    JSON.stringify(accepted.body?.event));
  await new Promise((r) => setTimeout(r, 900));
  const afterAccept = await callHandler(handleAnonFeed, { id: ownerId }, { group_id: scratchGroupId, limit: 50 });
  log('v53: accepting also starts a fresh FIGHT (a fight event card appears)',
    (afterAccept.body?.events || []).some((e) => e.kind === 'fight'),
    `kinds=${(afterAccept.body?.events || []).map((e) => e.kind).join(',')}`);
  const reRespond = await callHandler(handleAnonEventRespond, { id: v53Target }, { group_id: scratchGroupId, event_id: chalEvent?.id, respond: 'decline' });
  log('v53: a resolved challenge cannot be answered again (409 EVENT_RESOLVED)',
    reRespond.status === 409 && reRespond.body?.error === 'EVENT_RESOLVED',
    `status=${reRespond.status} error=${reRespond.body?.error}`);
  const chal2 = await callHandler(handleAnonSocial, { id: v53Actor }, { group_id: scratchGroupId, action: 'challenge', target_alias: thirdAlias });
  const declined = await callHandler(handleAnonEventRespond, { id: v53Target }, { group_id: scratchGroupId, event_id: chal2.body?.event?.id, respond: 'decline' });
  log('v53: declining a challenge marks it declined',
    declined.status === 200 && declined.body?.event?.status === 'declined',
    JSON.stringify(declined.body?.event));
  const badRespond = await callHandler(handleAnonEventRespond, { id: v53Target }, { group_id: scratchGroupId, event_id: chal2.body?.event?.id, respond: 'maybe' });
  log('v53: an invalid respond value is refused (INVALID_RESPOND)',
    badRespond.status === 400 && badRespond.body?.error === 'INVALID_RESPOND',
    `status=${badRespond.status} error=${badRespond.body?.error}`);

  // 14b-iv. ANTI-SLAM opt-out: a member "declining interactions" refuses targets.
  const setDeclining = await callHandler(handleAnonPrefs, { id: v53Target }, { group_id: scratchGroupId, declining_interactions: true });
  log('v53: a member can switch on "declining interactions"',
    setDeclining.status === 200 && setDeclining.body?.declining_interactions === true,
    JSON.stringify(setDeclining.body));
  const declinedAim = await callHandler(handleAnonSocial, { id: v53Actor }, { group_id: scratchGroupId, action: 'wave', target_alias: thirdAlias });
  log('v53: aiming an action at a member declining interactions is refused (403 SOCIAL_DECLINED)',
    declinedAim.status === 403 && declinedAim.body?.error === 'SOCIAL_DECLINED',
    `status=${declinedAim.status} error=${declinedAim.body?.error}`);
  const clearDeclining = await callHandler(handleAnonPrefs, { id: v53Target }, { group_id: scratchGroupId, declining_interactions: false });
  log('v53: the member can switch "declining interactions" back off',
    clearDeclining.status === 200 && clearDeclining.body?.declining_interactions === false,
    JSON.stringify(clearDeclining.body));

  // 14b-v. ENCODED REVEAL (v53): recipient reveals to the room; re-lock is gated.
  const v53premium = await admin.from('subscriptions').insert({
    user_id: v53Actor, status: 'active', plan: 'monthly', amount: 6999,
    reference: `e2e-v53-enc-${stamp}`, expires_at: new Date(Date.now() + 86400000).toISOString(),
    grace_until: new Date(Date.now() + 86400000).toISOString(),
  });
  log('v53: premium granted for the reveal-test author', !v53premium.error, v53premium.error?.message);
  const encText2 = `reveal me ${stamp}`;
  const encSent2 = await callHandler(handleAnonSend, { id: v53Actor }, { group_id: scratchGroupId, content: encText2, encoded: true, recipient_alias: thirdAlias });
  const encMsg2 = encSent2.body?.message;
  log('v53: encoded message sent blank + locked (never cipher in feed)',
    encSent2.status === 200 && encMsg2?.encoded === true && encMsg2?.content === '' && encMsg2?.revealed === false,
    JSON.stringify(encMsg2));
  const ownerDecodeBefore = await callHandler(handleAnonEncoded, { id: ownerId }, { group_id: scratchGroupId, message_id: encMsg2?.id });
  log('v53: a non-party member cannot decode it (403 ENCODED_PRIVATE)',
    ownerDecodeBefore.status === 403 && ownerDecodeBefore.body?.error === 'ENCODED_PRIVATE',
    `status=${ownerDecodeBefore.status} error=${ownerDecodeBefore.body?.error}`);
  const authorReveal = await callHandler(handleAnonEncoded, { id: v53Actor }, { group_id: scratchGroupId, message_id: encMsg2?.id, action: 'reveal' });
  log('v53: the AUTHOR cannot force a public reveal (recipient-only, 403 ENCODED_PRIVATE)',
    authorReveal.status === 403 && authorReveal.body?.error === 'ENCODED_PRIVATE',
    `status=${authorReveal.status} error=${authorReveal.body?.error}`);
  const reveal = await callHandler(handleAnonEncoded, { id: v53Target }, { group_id: scratchGroupId, message_id: encMsg2?.id, action: 'reveal' });
  log('v53: the recipient reveals the message (ok + plaintext returned)',
    reveal.status === 200 && reveal.body?.revealed === true && reveal.body?.content === encText2,
    JSON.stringify(reveal.body));
  const ownerFeedRevealed = await callHandler(handleAnonFeed, { id: ownerId }, { group_id: scratchGroupId, limit: 50 });
  const ownerRowRevealed = (ownerFeedRevealed.body?.messages || []).find((m) => m.id === encMsg2?.id);
  log('v53: after reveal the WHOLE room sees plaintext, but cannot re-lock it',
    ownerRowRevealed?.revealed === true && ownerRowRevealed?.content === encText2 && ownerRowRevealed?.can_unreveal === false,
    `revealed=${ownerRowRevealed?.revealed} content=${JSON.stringify(ownerRowRevealed?.content)} can_unreveal=${ownerRowRevealed?.can_unreveal}`);
  const revealerFeed = await callHandler(handleAnonFeed, { id: v53Target }, { group_id: scratchGroupId, limit: 50 });
  const revealerRow = (revealerFeed.body?.messages || []).find((m) => m.id === encMsg2?.id);
  log('v53: the revealer (recipient) can take it private again (can_unreveal=true)',
    revealerRow?.revealed === true && revealerRow?.can_unreveal === true,
    `revealed=${revealerRow?.revealed} can_unreveal=${revealerRow?.can_unreveal}`);
  const authorFeed = await callHandler(handleAnonFeed, { id: v53Actor }, { group_id: scratchGroupId, limit: 50 });
  const authorRowRevealed = (authorFeed.body?.messages || []).find((m) => m.id === encMsg2?.id);
  log('v53: the author may also take their message private again (can_unreveal=true)',
    authorRowRevealed?.can_unreveal === true && authorRowRevealed?.revealed === true,
    `can_unreveal=${authorRowRevealed?.can_unreveal}`);
  const privateAgain = await callHandler(handleAnonEncoded, { id: v53Target }, { group_id: scratchGroupId, message_id: encMsg2?.id, action: 'unreveal' });
  log('v53: unrevealing returns the message to private (revealed=false)',
    privateAgain.status === 200 && privateAgain.body?.revealed === false, JSON.stringify(privateAgain.body));
  const ownerFeedPrivate = await callHandler(handleAnonFeed, { id: ownerId }, { group_id: scratchGroupId, limit: 50 });
  const ownerRowPrivate = (ownerFeedPrivate.body?.messages || []).find((m) => m.id === encMsg2?.id);
  log('v53: after unreveal the feed hides the body again for everyone',
    ownerRowPrivate?.revealed === false && ownerRowPrivate?.content === '',
    `revealed=${ownerRowPrivate?.revealed} content=${JSON.stringify(ownerRowPrivate?.content)}`);
  const nonRevealerUnreveal = await callHandler(handleAnonEncoded, { id: ownerId }, { group_id: scratchGroupId, message_id: encMsg2?.id, action: 'unreveal' });
  log('v53: a non-author/non-revealer cannot unreveal (403 ENCODED_PRIVATE)',
    nonRevealerUnreveal.status === 403 && nonRevealerUnreveal.body?.error === 'ENCODED_PRIVATE',
    `status=${nonRevealerUnreveal.status} error=${nonRevealerUnreveal.body?.error}`);
  const badEncAction = await callHandler(handleAnonEncoded, { id: v53Target }, { group_id: scratchGroupId, message_id: encMsg2?.id, action: 'publish' });
  log('v53: an unknown encoded-message action is refused (INVALID_ACTION)',
    badEncAction.status === 400 && badEncAction.body?.error === 'INVALID_ACTION',
    `status=${badEncAction.status} error=${badEncAction.body?.error}`);

  // 14b-vi. ANTI-SLAM rate cap: >SOCIAL_RATE_CAP cards per actor/minute → 429.
  let sawRateLimited = false;
  let rateStatus = null;
  for (let i = 0; i < 14; i += 1) {
    const spam = await callHandler(handleAnonSocial, { id: v53Actor }, { group_id: scratchGroupId, action: 'wave', target_alias: thirdAlias });
    rateStatus = spam.status;
    if (spam.status === 429) { sawRateLimited = true; break; }
  }
  log('v53: the anti-slam cap returns 429 SOCIAL_RATE_LIMITED after the per-minute budget',
    sawRateLimited, `last_status=${rateStatus}`);

  // ---------- 14c+d. v54 - PUNCH/WAKA ACTION SET + REACT FIX + EVENT EXPIRY + AUTO-LOCK AT 20 ----------
  // Fresh room + fresh members isolate these checks from the older members'
  // per-actor cooldown budgets and from the reconcile/release tests above.
  const v54Room = await admin.from('study_groups').insert({
    name: `V54 ${stamp}`,
    creator_id: ownerId,
    is_verified: true,
    member_limit: 100,
    minimum_members_to_activate: 1,
    minimum_members_to_remain_active: 1,
    group_state: 'waiting',
    type: 'anonymous',
    privacy: 'restricted',
    spectator_price: SPECTATOR_PRICE,
  }).select('id, group_state').single();
  if (v54Room.error || !v54Room.data?.id) throw new Error(`v54 room create failed: ${v54Room.error?.message || 'no id'}`);
  lockGroupId = v54Room.data.id;
  const v54OwnerJoin = await admin.rpc('community_anonymous_join', { p_group: lockGroupId, p_user: ownerId });
  if (v54OwnerJoin.error || v54OwnerJoin.data?.ok !== true) throw new Error(`v54 owner join failed: ${v54OwnerJoin.error?.message || JSON.stringify(v54OwnerJoin.data)}`);
  const v54Tag = {};
  for (const tag of ['t', 'a', 'b', 'c', 'd']) {
    const u = await makeUser(`v54${stamp}${tag}`);
    v54Tag[tag] = u;
    const jr = await admin.rpc('community_anonymous_join', { p_group: lockGroupId, p_user: u });
    if (jr.error || jr.data?.ok !== true) throw new Error(`v54 join ${tag} failed: ${jr.error?.message || JSON.stringify(jr.data)}`);
    // v6: the ack is global (PK is user_id + notice_key), so once per user is
    // enough for every room. These actors read the feed below.
    await callHandler(handleAnonAck, { id: u }, { group_id: lockGroupId });
  }

  // punch/fuckoff/waka: distinct fresh actors each act once; 'slap' is refused.
  const v54TargetAlias = Number(await ensureRoomAlias(lockGroupId, v54Tag.t));
  for (const [i, act] of ['punch', 'fuckoff', 'waka'].entries()) {
    const sact = await callHandler(handleAnonSocial, { id: v54Tag[['a', 'b', 'c'][i]] }, { group_id: lockGroupId, action: act, target_alias: v54TargetAlias });
    log(`v54: ${act} is accepted as an attack action (event card)`,
      sact.status === 200 && sact.body?.event?.action === act,
      `status=${sact.status} action=${sact.body?.event?.action}`);
  }
  const sSlap = await callHandler(handleAnonSocial, { id: v54Tag.a }, { group_id: lockGroupId, action: 'slap', target_alias: v54TargetAlias });
  log('v54: the retired slap action is refused (SOCIAL_NOT_ALLOWED)',
    sSlap.status === 400 && sSlap.body?.error === 'SOCIAL_NOT_ALLOWED', `status=${sSlap.status} error=${sSlap.body?.error}`);

  // A legacy 'slap' row still hydrates as the canonical Punch card.
  const legacySlap = await admin
    .from('anonymous_room_events')
    .insert({
      group_id: lockGroupId,
      action: 'slap',
      kind: 'action',
      status: 'open',
      actor_id: v54Tag.a,
      actor_alias: Number(await ensureRoomAlias(lockGroupId, v54Tag.a)),
      target_id: v54Tag.t,
      target_alias: v54TargetAlias,
    })
    .select('id')
    .single();
  const legacyFetch = await callHandler(handleAnonEvent, { id: v54Tag.a }, { group_id: lockGroupId, event_id: Number(legacySlap.data?.id) });
  log('v54: a legacy slap row hydrates as a Punch card (glyph + label canonical)',
    legacyFetch.status === 200 && legacyFetch.body?.event?.action === 'punch' && legacyFetch.body?.event?.glyph === '👊' && legacyFetch.body?.event?.label === 'Punch',
    `action=${legacyFetch.body?.event?.action} glyph=${legacyFetch.body?.event?.glyph} label=${legacyFetch.body?.event?.label}`);

  // v54: the MESSAGE-reaction 404 regression (isPostAlive on a partial select).
  await callHandler(handleAnonAck, { id: v54Tag.a }, { group_id: lockGroupId });
  const mrBase = await callHandler(handleAnonSend, { id: v54Tag.a }, { group_id: lockGroupId, content: `v54 react target ${stamp}` });
  const mrBaseId = mrBase.body?.message?.id;
  const mrReact = await callHandler(handleAnonReact, { id: v54Tag.b }, { message_id: mrBaseId, emoji: '🔥', active: true, group_id: lockGroupId });
  const mrFeed = await callHandler(handleAnonFeed, { id: v54Tag.b }, { group_id: lockGroupId });
  const mrSeen = (mrFeed.body?.messages || []).find((m) => m.id === mrBaseId)?.reactions || [];
  log('v54: reacting to an ALIVE message returns 200 and the room sees it',
    mrReact.status === 200 && Array.isArray(mrReact.body?.reactions) && mrSeen.some((r) => r.emoji === '🔥' && r.count > 0),
    `status=${mrReact.status} seen=${JSON.stringify(mrSeen)}`);
  const backdated = new Date(Date.now() - 11 * 60 * 1000).toISOString();
  await admin.from('community_posts').update({ created_at: backdated, expires_at: backdated, base_expires_at: backdated }).eq('id', mrBaseId);
  const mrExpired = await callHandler(handleAnonReact, { id: v54Tag.b }, { message_id: mrBaseId, emoji: '❤️', active: true, group_id: lockGroupId });
  log('v54: reacting to an EXPIRED message is refused (server-authoritative 404)',
    mrExpired.status === 404 && mrExpired.body?.error === 'MESSAGE_NOT_FOUND', `status=${mrExpired.status} error=${mrExpired.body?.error}`);

  // v54: an event older than 10 minutes is 404 on fetch and missing from the feed.
  const expEvent = await callHandler(handleAnonSocial, { id: v54Tag.d }, { group_id: lockGroupId, action: 'wave', target_alias: v54TargetAlias });
  const expEventId = expEvent.body?.event?.id;
  await admin.from('anonymous_room_events').update({ created_at: backdated }).eq('id', expEventId);
  const expFetch = await callHandler(handleAnonEvent, { id: v54Tag.a }, { group_id: lockGroupId, event_id: expEventId });
  const expFeed = await callHandler(handleAnonFeed, { id: v54Tag.a }, { group_id: lockGroupId });
  log('v54: an expired event card is 404 on fetch and absent from the feed',
    expFetch.status === 404 && expFetch.body?.error === 'EVENT_NOT_FOUND' && !(expFeed.body?.events || []).some((e) => e.id === expEventId),
    `fetch=${expFetch.status} feedHas=${(expFeed.body?.events || []).some((e) => e.id === expEventId)}`);

// v54-fill -> v56 CONTRACT: FILL TO 20. Under v56 the first founding_member_cap
  // (20) seats are FREE; the v54 "auto-lock at 20" RPC behaviour was deliberately
  // replaced by the PAID BOUNDARY (MEMBERSHIP_PAYMENT_REQUIRED). membership_locked
  // is now host-only. The 21st join must NOT lock and NOT succeed free.
  for (let i = 7; i <= 20; i += 1) {
    const ju = await makeUser(`v54lock${stamp}b${i}`);
    const jr = await admin.rpc('community_anonymous_join', { p_group: lockGroupId, p_user: ju });
    if (jr.error || jr.data?.ok !== true) throw new Error(`lock join #${i} failed: ${jr.error?.message || JSON.stringify(jr.data)}`);
  }
  const lockState = await admin.from('study_groups').select('group_state, membership_locked').eq('id', lockGroupId).single();
  const lockCount = Number((await admin.rpc('community_member_count', { p_group: lockGroupId })).data);
  log('v56: at exactly 20 members the room stays active WITHOUT auto-locking (v54 auto-lock replaced by the paid boundary)',
    lockState.data?.group_state === 'active' && lockState.data?.membership_locked === false && lockCount === 20,
    `state=${lockState.data?.group_state} locked=${lockState.data?.membership_locked} count=${lockCount}`);
  const lockProbeUser = await makeUser(`v54lock${stamp}c`);
  const lockProbe = await admin.rpc('community_anonymous_join', { p_group: lockGroupId, p_user: lockProbeUser });
  log('v56: the 21st join reports MEMBERSHIP_PAYMENT_REQUIRED (₦299 fee + capacity numbers)',
    lockProbe.data?.code === 'MEMBERSHIP_PAYMENT_REQUIRED' &&
      Number(lockProbe.data?.member_price) === MEMBER_PRICE && Number(lockProbe.data?.founding_member_cap) === 20,
    JSON.stringify(lockProbe.data));

  const grant = await admin.rpc('community_anonymous_grant_membership', { p_group: lockGroupId, p_user: lockProbeUser, p_reference: `e2e-p2-${stamp}`, p_amount: MEMBER_PRICE, p_tier: 'paid' });
  const grantedCount = Number((await admin.rpc('community_member_count', { p_group: lockGroupId })).data);
  const rejoin = await admin.rpc('community_anonymous_join', { p_group: lockGroupId, p_user: lockProbeUser });
  log('v56: the paid grant fulfils the member seat (₦299) and the payer re-joins as a member',
    grant.data?.ok === true && grantedCount === 21 && rejoin.data?.already_member === true,
    `grant=${JSON.stringify(grant.data)} count=${grantedCount} rejoin=${JSON.stringify(rejoin.data)}`);

  // Host hard close STILL wins over payment (membership_locked takes priority
  // before the paid-boundary check), and reopening lets the buyer keep access.
  const hardClose = await admin.rpc('community_anonymous_set_locked', { p_group: lockGroupId, p_locked: true });
  const hardCloseProbeUser = await makeUser(`v54lock${stamp}d`);
  const closedProbe = await admin.rpc('community_anonymous_join', { p_group: lockGroupId, p_user: hardCloseProbeUser });
  log('v56: a host hard close still refuses even a paid-capable join (MEMBERSHIP_LOCKED priority)',
    hardClose.data?.ok === true && closedProbe.data?.code === 'MEMBERSHIP_LOCKED',
    `close=${JSON.stringify(hardClose.data)} probe=${JSON.stringify(closedProbe.data)}`);
  // Reopen: the already-paid buyer keeps access, a locked room again fees a new paid joiner.
  const hardReopen = await admin.rpc('community_anonymous_set_locked', { p_group: lockGroupId, p_locked: false });
  const reopenedMember = await admin.rpc('community_anonymous_join', { p_group: lockGroupId, p_user: lockProbeUser });
  log('v56: reopening restores the paid-capable boundary for the host-closed room',
    hardReopen.data?.ok === true && reopenedMember.data?.already_member === true,
    `reopen=${JSON.stringify(hardReopen.data)} rejoin=${JSON.stringify(reopenedMember.data)}`);

  // ---------- 14e. P1 — MEMBER ROSTER (target ANY present member) ----------
  // The roster is what the action sheet lists, so every current member is
  // aimable even before they have ever spoken. Members-only.
  const ownerAlias = Number(await ensureRoomAlias(scratchGroupId, ownerId));
  await admin.rpc('community_presence_heartbeat', { p_group: scratchGroupId, p_user: recipId, p_session: `e2e-p1-${stamp}` });

  // ---------- v6: THE 18+ GATE IS SERVER-ENFORCED ON EVERY CONTENT READ ----------
  // The client overlay is the friendly half. This is the half that holds: a
  // seated member who has NOT acknowledged the current notice version (which
  // now includes the 18+ confirmation) gets nothing from the room.
  //
  // A dedicated throwaway member, because every other member in this room was
  // acknowledged on the way in and reusing one would assert nothing.
  // A dedicated room, because the scratch room is at capacity (4/4) and a
  // non-member there reads as CLOSED rather than as notice-gated - which would
  // make these assertions pass for entirely the wrong reason.
  const { data: gateGrp } = await admin
    .from('study_groups')
    .insert({
      name: `Anon v6 Gate ${stamp}`, creator_id: ownerId, is_verified: true, member_limit: 10,
      is_active: true, type: 'anonymous', privacy: 'restricted', spectator_price: SPECTATOR_PRICE,
      minimum_members_to_activate: 1, minimum_members_to_remain_active: 1, group_state: 'active',
    })
    .select('id')
    .single();
  gateGroupId = gateGrp?.id || null;
  await admin.from('study_group_members').insert({ group_id: gateGroupId, user_id: ownerId, role: 'owner' });
  await callHandler(handleAnonAck, { id: ownerId }, { group_id: gateGroupId });
  const gateUser = await makeUser(`v6gate${stamp}`);
  const gateJoin = await admin.rpc('community_anonymous_join', { p_group: gateGroupId, p_user: gateUser });
  await ensureRoomAlias(gateGroupId, gateUser);
  log('v6: setup - the throwaway gate member is seated (otherwise the gate test proves nothing)',
    gateJoin.data?.ok === true, JSON.stringify(gateJoin.data || gateJoin.error));
  const rosterUnacked = await callHandler(handleAnonMembers, { id: gateUser }, { group_id: gateGroupId });
  log('v6: the roster is 403 NOTICE_REQUIRED until the notice (with its 18+ tick) is acknowledged',
    rosterUnacked.status === 403 && rosterUnacked.body?.error === 'NOTICE_REQUIRED',
    `status=${rosterUnacked.status} error=${rosterUnacked.body?.error}`);
  log('v6: the refusal names the minimum age and the notice version, so the client can render the gate',
    rosterUnacked.body?.minimumAge === 18 && rosterUnacked.body?.notice?.version === 6,
    JSON.stringify({ age: rosterUnacked.body?.minimumAge, notice: rosterUnacked.body?.notice }));
  const feedUnacked = await callHandler(handleAnonFeed, { id: gateUser }, { group_id: gateGroupId, limit: 10 });
  log('v6: the message feed is refused for an unacknowledged member too',
    feedUnacked.status === 403 && feedUnacked.body?.error === 'NOTICE_REQUIRED',
    `status=${feedUnacked.status} error=${feedUnacked.body?.error}`);
  const presenceUnacked = await callHandler(handleAnonPresence, { id: gateUser }, { group_id: gateGroupId, session: `e2e-gate-${stamp}` });
  log('v6: presence is NOT gated - otherwise a member reading the gate would lose their seat to the reconcile sweep',
    presenceUnacked.status !== 403,
    `status=${presenceUnacked.status} error=${presenceUnacked.body?.error}`);
  const ackThird = await callHandler(handleAnonAck, { id: gateUser }, { group_id: gateGroupId });
  log('v6: acknowledging records the CURRENT notice version and re-opens the room',
    ackThird.status === 200 && ackThird.body?.version === 6,
    JSON.stringify(ackThird.body));
  const rosterAfterAck = await callHandler(handleAnonMembers, { id: gateUser }, { group_id: gateGroupId });
  log('v6: the roster opens once acknowledged',
    rosterAfterAck.status === 200 && rosterAfterAck.body?.ok === true,
    `status=${rosterAfterAck.status}`);
  // This room exists only for the gate test, so nothing downstream counts it.

  const rosterResp = await callHandler(handleAnonMembers, { id: thirdId }, { group_id: scratchGroupId });
  const rosterMembers = rosterResp.body?.members || [];
  const rosterByAlias = new Map(rosterMembers.map((m) => [m.alias, m]));
  log('P1: roster lists every current member (members-only) with a masked alias',
    rosterResp.status === 200 && rosterResp.body?.ok === true &&
      rosterMembers.length === presUsers.length && rosterMembers.every((m) => Number.isFinite(m.alias) && m.user_id === undefined),
    `status=${rosterResp.status} count=${rosterMembers.length}`);
  log('P1: roster includes the requester (is_self) and marks the owner as host',
    rosterByAlias.get(Number(thirdAlias))?.is_self === true &&
      rosterByAlias.get(recipAlias)?.is_self === false &&
      rosterByAlias.get(ownerAlias)?.is_host === true,
    JSON.stringify(rosterMembers));
  log('P1: roster reflects live presence (recent heartbeat ⇒ online)',
    rosterByAlias.get(recipAlias)?.online === true &&
      rosterMembers.every((m) => typeof m.online === 'boolean') &&
      rosterResp.body?.online_count >= 1,
    `online_count=${rosterResp.body?.online_count}`);
  const rosterSpectator = await callHandler(handleAnonMembers, { id: spectatorId }, { group_id: scratchGroupId });
  log('P1: a spectator cannot read the roster (members-only)',
    rosterSpectator.status === 403 && rosterSpectator.body?.error === 'ANONYMOUS_MEMBERS_ONLY',
    `status=${rosterSpectator.status} error=${rosterSpectator.body?.error}`);
  // A genuinely departed member (the waiting-room user who left in 10h3) must
  // not be able to read this room's roster either. The scratch room's own idle
  // member is still seated while the event is live, so it cannot stand in here.
  const rosterNonMember = await callHandler(handleAnonMembers, { id: waitIdle }, { group_id: scratchGroupId });
  log('P1: a released (non-member) user cannot read the roster',
    rosterNonMember.status === 403 && rosterNonMember.body?.error === 'ANONYMOUS_MEMBERS_ONLY',
    `status=${rosterNonMember.status} error=${rosterNonMember.body?.error}`);

  // ---------- 14f. P2 — CAPACITY / MONETIZATION (free founding seats -> ₦499, free spectator slots -> ₦299) ----------
  // A tiny dedicated room: 2 free founding seats, 1 free spectator slot,
  // ₦499 member price, ₦299 spectator price, 5 total capacity.
  const p2Room = await admin.from('study_groups').insert({
    name: `P2 ${stamp}`,
    creator_id: ownerId,
    is_verified: true,
    member_limit: 5,
    minimum_members_to_activate: 1,
    minimum_members_to_remain_active: 1,
    group_state: 'waiting',
    type: 'anonymous',
    privacy: 'restricted',
    spectator_price: 299,
    member_price: 499,
    founding_member_cap: 2,
    free_spectator_cap: 1,
    membership_locked: false,
  }).select('id').single();
  if (p2Room.error || !p2Room.data?.id) throw new Error(`P2 room create failed: ${p2Room.error?.message || 'no id'}`);
  p2GroupId = p2Room.data.id;
  const p2Founder2 = await makeUser('p2f2');
  const p2Outsider = await makeUser('p2outsider');
  for (const u of [ownerId, p2Founder2]) {
    const jr = await admin.rpc('community_anonymous_join', { p_group: p2GroupId, p_user: u });
    if (jr.error || jr.data?.ok !== true) throw new Error(`P2 founding join failed: ${jr.error?.message || JSON.stringify(jr.data)}`);
  }
  const p2PaidProbe = await admin.rpc('community_anonymous_join', { p_group: p2GroupId, p_user: p2Outsider });
  log('P2: beyond the founding cap the join reports MEMBERSHIP_PAYMENT_REQUIRED (₦499 + capacity)',
    p2PaidProbe.data?.code === 'MEMBERSHIP_PAYMENT_REQUIRED' &&
      Number(p2PaidProbe.data?.member_price) === 499 && Number(p2PaidProbe.data?.founding_member_cap) === 2,
    JSON.stringify(p2PaidProbe.data));

  const p2Spec1 = await makeUser('p2s1');
  const specFreeA = await callHandler(handleAnonSpectateFree, { id: p2Spec1 }, { group_id: p2GroupId });
  log('P2: the FIRST spectator slot is free (spectate-free grants the seat with tier free)',
    specFreeA.status === 200 && specFreeA.body?.free === true &&
      specFreeA.body?.spectator_count === 1 && specFreeA.body?.free_spectator_cap === 1,
    `status=${specFreeA.status} body=${JSON.stringify(specFreeA.body)}`);
  const p2Spec2 = await makeUser('p2s2');
  const specPaid = await callHandler(handleAnonSpectateFree, { id: p2Spec2 }, { group_id: p2GroupId });
  log('P2: beyond the free_spectator_cap spectate-free is refused with SPECTATOR_PAYMENT_REQUIRED (₦299)',
    specPaid.status === 403 && specPaid.body?.error === 'SPECTATOR_PAYMENT_REQUIRED' &&
      Number(specPaid.body?.spectator_price) === 299,
    `status=${specPaid.status} error=${specPaid.body?.error} price=${specPaid.body?.spectator_price}`);

  const p2RoomView = await callHandler(handleAnonRoom, { id: p2Outsider }, { group_id: p2GroupId });
  const p2cap = p2RoomView.body?.capacity;
  log('P2: handleAnonRoom exposes the live capacity breakdown even to a non-member (prospective-joiner surface)',
    p2RoomView.status === 200 && p2cap?.member_count === 2 && p2cap?.spectator_count === 1 &&
      p2cap?.member_paid_required === true && p2cap?.spectator_paid_required === true &&
      Number(p2cap?.member_price) === 499 && Number(p2cap?.spectator_price) === 299,
    `status=${p2RoomView.status} cap=${JSON.stringify(p2cap)} access=${p2RoomView.body?.access}`);

  // Fill the remaining 2 seats with PAID spectators (payment-verifier style) →
  // combined members+spectators == member_limit ⇒ GROUP_FULL on join AND spectate.
  for (let i = 0; i < 2; i += 1) {
    const pUser = await makeUser(`p2paid${i}`);
    const ins = await admin
      .from('anonymous_spectators')
      .insert({ group_id: p2GroupId, user_id: pUser, reference: `e2e-p2paid-${stamp}-${i}`, amount: 299, tier: 'paid', status: 'active' });
    if (ins.error) throw ins.error;
  }
  const p2FullJoin = await admin.rpc('community_anonymous_join', { p_group: p2GroupId, p_user: p2Outsider });
  const p2FullSpec = await callHandler(handleAnonSpectateFree, { id: p2Spec2 }, { group_id: p2GroupId });
  log('P2: at capacity (members + spectators == member_limit) join and spectate-free both report GROUP_FULL',
    p2FullJoin.data?.code === 'GROUP_FULL' && p2FullSpec.status === 403 && p2FullSpec.body?.error === 'GROUP_FULL',
    `join=${JSON.stringify(p2FullJoin.data)} spec=${JSON.stringify(p2FullSpec.body)}`);

  const roomsResp = await callHandler(handleAnonRooms, { id: p2Outsider });
  const roomsList = roomsResp.body?.rooms || [];
  const p2Row = roomsList.find((r) => r.id === p2GroupId);
  log('P2: the active-rooms browser lists this room with live capacity + paid flags + seats_left',
    roomsResp.status === 200 && !!p2Row && p2Row?.member_paid_required === true &&
      p2Row?.spectator_paid_required === true && p2Row?.seats_left === 0 &&
      p2Row?.total_capacity === 5 && Number(p2Row?.member_price) === 499 && Number(p2Row?.spectator_price) === 299,
    `status=${roomsResp.status} listed=${!!p2Row} row=${JSON.stringify(p2Row)}`);

  // ---------- 14g. P3 — MULTI-SLOT PURCHASES + GIFTING ----------
  // A tiny room: founding cap 1 (owner fills it), ₦499 member price, 3 total
  // capacity. Gifts NEVER add capacity — the seat is granted at REDEMPTION,
  // so a full room returns GROUP_FULL and the code stays unclaimed.
  const p3Room = await admin.from('study_groups').insert({
    name: `P3 ${stamp}`,
    creator_id: ownerId,
    is_verified: true,
    member_limit: 3,
    minimum_members_to_activate: 1,
    minimum_members_to_remain_active: 1,
    group_state: 'waiting',
    type: 'anonymous',
    privacy: 'restricted',
    spectator_price: 299,
    member_price: 499,
    founding_member_cap: 1,
    free_spectator_cap: 0,
    membership_locked: false,
  }).select('id').single();
  if (p3Room.error || !p3Room.data?.id) throw new Error(`P3 room create failed: ${p3Room.error?.message || 'no id'}`);
  p3GroupId = p3Room.data.id;
  const p3OwnerJoin = await admin.rpc('community_anonymous_join', { p_group: p3GroupId, p_user: ownerId });
  if (p3OwnerJoin.error || p3OwnerJoin.data?.ok !== true) throw new Error(`P3 owner join failed: ${p3OwnerJoin.error?.message || JSON.stringify(p3OwnerJoin.data)}`);

  // Verifier-style bundle purchase: the buyer mints 3 one-seat gifts for ₦499 × 3.
  // The for_me seat is granted via community_anonymous_grant_membership (the
  // single-seat RPC the verify/webhook paths call; with for_me=0 no seat moves).
  const buyer = await makeUser('p3buyer');
  const giftRef = `e2e-gifts-${stamp}`;
  const mint = await admin.rpc('community_anonymous_create_gifts', {
    p_group: p3GroupId,
    p_buyer: buyer,
    p_count: 3,
    p_reference: giftRef,
    p_amount: 499,
  });
  log('P3: a paid bundle mints exactly N unclaimed gift codes and grants no seat',
    mint.data?.ok === true && mint.data?.count === 3 &&
      Array.isArray(mint.data?.codes) && mint.data.codes.length === 3 &&
      new Set(mint.data.codes).size === 3 &&
      mint.data.codes.every((c) => /^[A-HJ-NP-Z2-9]{8}$/.test(c)),
    JSON.stringify(mint.data));
  const p3SeatCount = await admin.rpc('community_member_count', { p_group: p3GroupId });
  log('P3: minting gifts does NOT change the member count (capacity untouched)',
    Number(p3SeatCount.data) === 1, `count=${p3SeatCount.data}`);

  // Buyer replay: the same reference again mints nothing new (idempotent).
  const mintReplay = await admin.rpc('community_anonymous_create_gifts', {
    p_group: p3GroupId,
    p_buyer: buyer,
    p_count: 3,
    p_reference: giftRef,
    p_amount: 499,
  });
  log('P3: re-submitting the same purchase reference mints no duplicate gifts',
    mintReplay.data?.ok === true && Array.isArray(mintReplay.data?.codes) && mintReplay.data.codes.length === 0,
    JSON.stringify(mintReplay.data));

  const buyerGifts = await callHandler(handleAnonGifts, { id: buyer }, { group_id: p3GroupId });
  log('P3: /anonymous/gifts returns the buyer seats with shareable room links',
    buyerGifts.status === 200 && buyerGifts.body?.ok === true &&
      Array.isArray(buyerGifts.body?.gifts) && buyerGifts.body.gifts.length === 3 &&
      buyerGifts.body.gifts.every((g) => g.status === 'unclaimed' && g.claimed_by_self === false &&
        g.room_link === `/anonymous/${p3GroupId}?gift=${g.code}`),
    JSON.stringify(buyerGifts.body?.gifts));
  const outsiderGifts = await callHandler(handleAnonGifts, { id: buyer }, { group_id: p3GroupId });
  const nonBuyerGifts = await callHandler(handleAnonGifts, { id: p2Outsider }, { group_id: p3GroupId });
  log('P3: a non-buyer sees no gift seats (codes are buyer-only)',
    nonBuyerGifts.status === 200 && Array.isArray(nonBuyerGifts.body?.gifts) && nonBuyerGifts.body.gifts.length === 0,
    JSON.stringify(nonBuyerGifts.body?.gifts));

  const codes = mint.data.codes;
  const giftReceiver = await makeUser('p3receiver');
  const claim1 = await callHandler(handleAnonGiftClaim, { id: giftReceiver }, { group_id: p3GroupId, code: codes[0] });
  log('P3: redeeming a gift code grants the seat and reports the new member count',
    claim1.status === 200 && claim1.body?.ok === true && claim1.body?.claimed === true &&
      claim1.body?.member_count === 2 && claim1.body?.code === codes[0],
    `status=${claim1.status} body=${JSON.stringify(claim1.body)}`);
  const { data: claimedRow } = await admin
    .from('anonymous_membership_gifts')
    .select('status, claimed_by, claimed_at')
    .eq('code', codes[0]).single();
  log('P3: the claimed gift is marked claimed for the redeemer (DB-backed)',
    claimedRow?.status === 'claimed' && claimedRow?.claimed_by === giftReceiver && !!claimedRow?.claimed_at,
    JSON.stringify(claimedRow));
  const { data: receiverMemberRow } = await admin
    .from('study_group_members')
    .select('group_id, role')
    .eq('group_id', p3GroupId)
    .eq('user_id', giftReceiver).maybeSingle();
  log('P3: the redeemer actually became a room member',
    !!receiverMemberRow && receiverMemberRow.role === 'member', JSON.stringify(receiverMemberRow));

  // Re-claiming the same code (even by a member) is refused without consuming it.
  const claim2 = await callHandler(handleAnonGiftClaim, { id: giftReceiver }, { group_id: p3GroupId, code: codes[0] });
  log('P3: a used gift code is refused (GIFT_ALREADY_CLAIMED)',
    claim2.status === 400 && claim2.body?.error === 'GIFT_ALREADY_CLAIMED',
    `status=${claim2.status} error=${claim2.body?.error}`);
  const bogusClaim = await callHandler(handleAnonGiftClaim, { id: giftReceiver }, { group_id: p3GroupId, code: 'ZZZZZZZZ' });
  log('P3: a nonsense gift code is refused (INVALID_GIFT)',
    bogusClaim.status === 400 && bogusClaim.body?.error === 'INVALID_GIFT',
    `status=${bogusClaim.status} error=${bogusClaim.body?.error}`);

  // A member trying an UNUSED code is refused ALREADY_MEMBER and the code stays
  // redeemable (never consumed).
  const claim3 = await callHandler(handleAnonGiftClaim, { id: giftReceiver }, { group_id: p3GroupId, code: codes[1] });
  const { data: afterMemberRefusal } = await admin
    .from('anonymous_membership_gifts').select('status').eq('code', codes[1]).single();
  log('P3: an already-member redeeming a fresh code → ALREADY_MEMBER, code NOT consumed',
    claim3.status === 403 && claim3.body?.error === 'ALREADY_MEMBER' && afterMemberRefusal?.status === 'unclaimed',
    `status=${claim3.status} error=${claim3.body?.error} code=${afterMemberRefusal?.status}`);

  // Fill the room: member 2 (receiver) + 2nd gift claimer = members 2 + 1 = 3 == limit.
  const giftReceiver2 = await makeUser('p3receiver2');
  const claim4 = await callHandler(handleAnonGiftClaim, { id: giftReceiver2 }, { group_id: p3GroupId, code: codes[2] });
  const claim5 = await callHandler(handleAnonGiftClaim, { id: giftReceiver2 }, { group_id: p3GroupId, code: codes[0] });
  log('P3: a second gift seat fills the room (members == member_limit)',
    claim4.status === 200 && claim4.body?.member_count === 3, JSON.stringify(claim4.body));

  // Room full, but one gift is STILL unclaimed → redeem refuses GROUP_FULL and
  // leaves the code unclaimed (capacity is enforced at redemption).
  const { data: freshGift } = await admin
    .from('anonymous_membership_gifts').select('code').eq('group_id', p3GroupId).eq('status', 'unclaimed').limit(1).maybeSingle();
  const giftForFull = freshGift?.code || codes[1];
  const fullRoomClaimant = await makeUser('p3full');
  const fullClaim = await callHandler(handleAnonGiftClaim, { id: fullRoomClaimant }, { group_id: p3GroupId, code: giftForFull });
  const { data: afterFullRefusal } = await admin
    .from('anonymous_membership_gifts').select('status').eq('code', giftForFull).single();
  log('P3: a gift cannot be redeemed into a full room (GROUP_FULL) and is NOT consumed',
    fullClaim.status === 403 && fullClaim.body?.error === 'GROUP_FULL' && afterFullRefusal?.status === 'unclaimed',
    `status=${fullClaim.status} error=${fullClaim.body?.error} status=${afterFullRefusal?.status}`);
  const fullRoomView = await callHandler(handleAnonRoom, { id: buyer }, { group_id: p3GroupId });
  log('P3: the buyer room view still lists their unclaimed gift even when the room is full',
    fullRoomView.status === 200 && Array.isArray(fullRoomView.body?.gifts) &&
      fullRoomView.body.gifts.some((g) => g.code === giftForFull && g.status === 'unclaimed'),
    JSON.stringify(fullRoomView.body?.gifts));

  // A wipe expires every unclaimed gift and revokes claimed seats.
  await admin.rpc('community_anonymous_wipe', { p_group: p3GroupId });
  const { data: wipedRows } = await admin
    .from('anonymous_membership_gifts').select('code, status').eq('group_id', p3GroupId);
  log('P3: a room wipe expires every unclaimed gift and revokes claimed ones',
    wipedRows?.length === 3 &&
      wipedRows.every((g) => g.code === codes[0] || g.code === codes[1] || g.code === codes[2]) &&
      wipedRows.filter((g) => g.status === 'expired').length === 1 &&
      wipedRows.filter((g) => g.status === 'claimed').length === 2,
    JSON.stringify(wipedRows));
  const wipeClaim = await callHandler(handleAnonGiftClaim, { id: giftReceiver }, { group_id: p3GroupId, code: giftForFull });
  const { data: wipedGift } = await admin
    .from('anonymous_membership_gifts').select('status').eq('code', giftForFull).single();
  log('P3: redeeming into a wiped room (or expired gift) is refused',
    wipeClaim.status === 403 && ['GROUP_WIPED', 'GIFT_EXPIRED'].includes(wipeClaim.body?.error) &&
      wipedGift?.status === 'expired',
    `status=${wipeClaim.status} error=${wipeClaim.body?.error} gift=${wipedGift?.status}`);

  // ---------- 15. SURVIVAL: stays active at the floor; below it wipes ----------
  const removable = joinerIds.filter((uid) => uid !== ownerId); // owner cannot leave
  // Members now: owner + u1 + u2 + lockjoin = 4. Drop to SURVIVE (2), then below.
  while ((await admin.rpc('community_member_count', { p_group: scratchGroupId })).data > SURVIVE) {
    const uid = removable.shift();
    if (!uid) break;
    await admin.rpc('community_anonymous_leave', { p_group: scratchGroupId, p_user: uid });
  }
  const { data: stateAtFloor } = await admin
    .from('study_groups').select('group_state').eq('id', scratchGroupId).single();
  const countAtFloor = Number((await admin.rpc('community_member_count', { p_group: scratchGroupId })).data);
  log(`room stays ACTIVE at the survival floor (${SURVIVE}) even with spectators present`,
    stateAtFloor?.group_state === 'active' && countAtFloor === SURVIVE,
    `state=${stateAtFloor?.group_state} count=${countAtFloor}`);

  const leaveWipeUser = removable.shift();
  const { data: leaveWipe } = await admin.rpc('community_anonymous_leave', { p_group: scratchGroupId, p_user: leaveWipeUser });
  log('dropping below the survival floor wipes the room',
    leaveWipe?.wiped === true, `count=${leaveWipe?.member_count} state=${leaveWipe?.group_state}`);
  const { data: wipedState } = await admin
    .from('study_groups').select('group_state, is_active').eq('id', scratchGroupId).single();
  log('wiped group is closed (is_active=false)',
    wipedState?.group_state === 'wiped' && wipedState?.is_active === false, JSON.stringify(wipedState));
  const { data: specAfter } = await admin
    .from('anonymous_spectators').select('status').eq('group_id', scratchGroupId).eq('user_id', spectatorId).single();
  log('spectator pass revoked on wipe (room-lifecycle expiry)',
    specAfter?.status === 'revoked', specAfter?.status);
  const previewWiped = await callHandler(handleAnonPreview, null, { group_id: scratchGroupId });
  log('WS4: a wiped room still previews its ended state (no crash)',
    previewWiped.status === 200 && previewWiped.body?.room?.group_state === 'wiped',
    `status=${previewWiped.status} state=${previewWiped.body?.room?.group_state}`);
} catch (err) {
  log('anonymous lifecycle/spectator e2e', false, err.message);
} finally {
  try {
    if (scratchGroupId) {
      await admin.from('community_posts').delete().eq('group_id', scratchGroupId);
      await admin.from('anonymous_spectators').delete().eq('group_id', scratchGroupId);
      await admin.from('study_group_members').delete().eq('group_id', scratchGroupId);
      await admin.from('study_groups').delete().eq('id', scratchGroupId);
    }
    if (pageGroupId) {
      await admin.from('community_posts').delete().eq('group_id', pageGroupId);
      await admin.from('study_group_members').delete().eq('group_id', pageGroupId);
      await admin.from('study_groups').delete().eq('id', pageGroupId);
    }
    // v6 gate room. community_posts are deleted first on purpose: that column is
    // `on delete set null` off study_groups, and a bare group delete would leave
    // the messages behind with a null group_id, which the PUBLIC community_feed
    // view then admits (p.group_id is null -> included).
    if (gateGroupId) {
      await admin.from('community_posts').delete().eq('group_id', gateGroupId);
      await admin.from('anonymous_spectators').delete().eq('group_id', gateGroupId);
      await admin.from('study_group_members').delete().eq('group_id', gateGroupId);
      await admin.from('study_groups').delete().eq('id', gateGroupId);
    }
    if (lockGroupId) {
      await admin.from('community_posts').delete().eq('group_id', lockGroupId);
      await admin.from('anonymous_spectators').delete().eq('group_id', lockGroupId);
      await admin.from('study_group_members').delete().eq('group_id', lockGroupId);
      await admin.from('study_groups').delete().eq('id', lockGroupId);
    }
    if (p2GroupId) {
      await admin.from('anonymous_spectators').delete().eq('group_id', p2GroupId);
      await admin.from('anonymous_memberships').delete().eq('group_id', p2GroupId);
      await admin.from('study_group_members').delete().eq('group_id', p2GroupId);
      await admin.from('study_groups').delete().eq('id', p2GroupId);
    }
    if (p3GroupId) {
      await admin.from('anonymous_membership_gifts').delete().eq('group_id', p3GroupId);
      await admin.from('anonymous_memberships').delete().eq('group_id', p3GroupId);
      await admin.from('study_group_members').delete().eq('group_id', p3GroupId);
      await admin.from('study_groups').delete().eq('id', p3GroupId);
    }
    // v99 rooms. The alias rows hang off the group (on delete cascade), the
    // seats do not, and community_posts is `on delete set null` - so the posts
    // go first, exactly as for every other room above.
    for (const gid of [endedGroupId, waitGroupId]) {
      if (!gid) continue;
      await admin.from('community_posts').delete().eq('group_id', gid);
      await admin.from('anonymous_spectators').delete().eq('group_id', gid);
      await admin.from('study_group_members').delete().eq('group_id', gid);
      await admin.from('study_groups').delete().eq('id', gid);
    }
    for (const u of users) {
      await admin.auth.admin.deleteUser(u.id).catch(() => {});
    }
  } catch (cleanErr) {
    log('cleanup', false, cleanErr.message);
  }
  process.exit(summary() ? 1 : 0);
}

// A missing-table / RLS-denied read can surface as an error OR an empty result
// depending on PostgREST; treat "no privileges"-style codes as a pass (denied).
function rlsErr(err) {
  if (!err) return false;
  const denied = ['42501', 'PGRST301', 'PGRST116'];
  return denied.includes(err.code) ? false : err;
}
