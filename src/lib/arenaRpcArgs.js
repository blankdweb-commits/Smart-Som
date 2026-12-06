// Pure argument builders for the arena RPCs.
//
// Rollout rule (docs/1v1/ENV-FLAGS.md): send `p_course` ONLY when
// VITE_ARENA_COURSE_RPC === "1". With the flag off the builders must produce
// exactly the pre-v120 argument objects (no `p_course` key at all), so the
// client stays compatible with the live DB. `p_course` is never sent on
// respond/accept. Kept pure so scripts/dev/test-arena-flag.mjs can prove both
// paths without a network.

export const arenaCourseFlagOn = (env) => env?.VITE_ARENA_COURSE_RPC === '1';

export const buildCreateMatchArgs = (base = {}, course = null, flagOn = false) => {
  const args = {
    p_mode: 'duel',
    p_stake: Number(base.stake) || 0,
    p_opponent_id: base.opponentId ?? null,
    p_bot: base.bot ?? null,
    p_practice: !!base.practice,
  };
  if (flagOn) args.p_course = course;
  return args;
};

export const buildEnqueueArgs = (base = {}, course = null, flagOn = false) => {
  const args = {
    p_mode: 'duel',
    p_stake: Number(base.stake) || 0,
    p_format: 'blitz',
  };
  if (flagOn) args.p_course = course;
  return args;
};

export const buildInviteArgs = ({ userId, stake = 2 } = {}, course = null, flagOn = false) => {
  const args = {
    p_to_user: userId,
    p_stake: Number(stake) || 0,
  };
  if (flagOn) args.p_course = course;
  return args;
};

// Respond/accept deliberately has no course parameter in any version.
export const buildInviteRespondArgs = ({ inviteId, accept } = {}) => ({
  p_invite_id: inviteId,
  p_accept: !!accept,
});
