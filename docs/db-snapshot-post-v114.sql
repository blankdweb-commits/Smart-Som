-- ============================================================
-- STRUCTURAL SNAPSHOT — pre-audit backup (branching = Pro-only, 402)
-- Captured 2026-11-06T08:01:06.548Z · project urhcvdcpxhxmmnavkcvd
-- This is the backup the Phase-1 audit runs against in spirit: every table
-- definition, constraint, index, function body and policy as it stood
-- before ANY audit fix. Lecture tables are 0 rows; user data lives only
-- in the counts table at the end.
-- ============================================================

-- ===== TABLES =====

-- TABLE achievements
create table if not exists public.achievements (
  id bigint not null,
  key text not null,
  name text not null,
  description text not null,
  emoji text default '🏆'::text,
  criteria jsonb not null default '{}'::jsonb,
  created_at timestamp with time zone not null default now(),
  narrator text,
  category text default 'normal'::text
);

-- TABLE admin_audit_log
create table if not exists public.admin_audit_log (
  id bigint not null,
  user_id uuid not null,
  admin_id uuid,
  action text not null,
  metadata jsonb default '{}'::jsonb,
  created_at timestamp with time zone not null default now()
);

-- TABLE anonymous_combat_events
create table if not exists public.anonymous_combat_events (
  id bigint not null,
  group_id bigint not null,
  actor_id uuid not null,
  target_id uuid not null,
  action text not null,
  created_at timestamp with time zone not null default now()
);

-- TABLE anonymous_duels
create table if not exists public.anonymous_duels (
  id bigint not null,
  group_id bigint not null,
  event_id bigint not null,
  a_id uuid not null,
  b_id uuid not null,
  a_move text,
  b_move text,
  status text not null default 'open'::text,
  winner_id uuid,
  a_alias integer,
  b_alias integer,
  created_at timestamp with time zone not null default now(),
  decided_at timestamp with time zone
);

-- TABLE anonymous_encoded_messages
create table if not exists public.anonymous_encoded_messages (
  post_id uuid not null,
  cipher_text text not null,
  created_at timestamp with time zone not null default now(),
  recipient_user_id uuid,
  revealed_at timestamp with time zone,
  revealed_by uuid
);

-- TABLE anonymous_event_reactions
create table if not exists public.anonymous_event_reactions (
  event_id bigint not null,
  user_id uuid not null,
  emoji text not null,
  created_at timestamp with time zone not null default now()
);

-- TABLE anonymous_fights
create table if not exists public.anonymous_fights (
  id bigint not null,
  group_id bigint not null,
  a_id uuid not null,
  b_id uuid not null,
  started_at timestamp with time zone not null default now()
);

-- TABLE anonymous_membership_gifts
create table if not exists public.anonymous_membership_gifts (
  id bigint not null,
  group_id bigint not null,
  buyer_id uuid not null,
  code text not null,
  reference text not null,
  amount integer not null,
  status text not null default 'unclaimed'::text,
  created_at timestamp with time zone not null default now(),
  claimed_at timestamp with time zone,
  claimed_by uuid
);

-- TABLE anonymous_memberships
create table if not exists public.anonymous_memberships (
  id bigint not null,
  group_id bigint not null,
  user_id uuid not null,
  reference text not null,
  amount integer not null,
  tier text not null default 'paid'::text,
  status text not null default 'active'::text,
  created_at timestamp with time zone not null default now(),
  revoked_at timestamp with time zone
);

-- TABLE anonymous_message_meta
create table if not exists public.anonymous_message_meta (
  post_id uuid not null,
  tag text,
  is_encoded boolean not null default false,
  created_at timestamp with time zone not null default now()
);

-- TABLE anonymous_presence
create table if not exists public.anonymous_presence (
  group_id bigint not null,
  user_id uuid not null,
  session_id text not null,
  last_seen_at timestamp with time zone not null default now()
);

-- TABLE anonymous_room_events
create table if not exists public.anonymous_room_events (
  id bigint not null,
  group_id bigint not null,
  post_id uuid,
  action text not null,
  kind text not null default 'action'::text,
  status text not null default 'open'::text,
  actor_id uuid not null,
  actor_alias integer,
  target_id uuid,
  target_alias integer,
  created_at timestamp with time zone not null default now(),
  visible_at timestamp with time zone default now()
);

-- TABLE anonymous_room_identities
create table if not exists public.anonymous_room_identities (
  group_id bigint not null,
  user_id uuid not null,
  alias integer not null,
  created_at timestamp with time zone not null default now(),
  visit_key text
);

-- TABLE anonymous_room_member_prefs
create table if not exists public.anonymous_room_member_prefs (
  owner_id uuid not null,
  declining_interactions boolean not null default false,
  updated_at timestamp with time zone not null default now()
);

-- TABLE anonymous_social_actions
create table if not exists public.anonymous_social_actions (
  id bigint not null,
  post_id uuid not null,
  actor_id uuid not null,
  actor_alias integer,
  action text not null,
  target_alias integer,
  created_at timestamp with time zone not null default now()
);

-- TABLE anonymous_social_prefs
create table if not exists public.anonymous_social_prefs (
  owner_id uuid not null,
  peer_id uuid not null,
  blocked boolean not null default true,
  updated_at timestamp with time zone not null default now()
);

-- TABLE anonymous_spectators
create table if not exists public.anonymous_spectators (
  id bigint not null,
  group_id bigint not null,
  user_id uuid not null,
  reference text not null,
  amount integer not null,
  status text not null default 'active'::text,
  created_at timestamp with time zone not null default now(),
  revoked_at timestamp with time zone,
  tier text not null default 'paid'::text
);

-- TABLE app_settings
create table if not exists public.app_settings (
  key text not null,
  value text not null,
  updated_at timestamp with time zone not null default now()
);

-- TABLE arena_invites
create table if not exists public.arena_invites (
  id bigint not null,
  from_user uuid not null,
  to_user uuid not null,
  stake integer not null,
  status text not null default 'pending'::text,
  match_id uuid,
  created_at timestamp with time zone not null default now(),
  responded_at timestamp with time zone,
  pushed_at timestamp with time zone,
  joined_at timestamp with time zone
);

-- TABLE arena_match_events
create table if not exists public.arena_match_events (
  id bigint not null,
  match_id uuid not null,
  actor_id uuid,
  kind text not null,
  meta jsonb not null default '{}'::jsonb,
  created_at timestamp with time zone not null default now()
);

-- TABLE arena_presence
create table if not exists public.arena_presence (
  user_id uuid not null,
  last_seen_at timestamp with time zone not null default now()
);

-- TABLE arena_queue
create table if not exists public.arena_queue (
  user_id uuid not null,
  mode text not null default 'duel'::text,
  stake integer not null,
  format text not null default 'blitz'::text,
  created_at timestamp with time zone not null default now()
);

-- TABLE blitz_duel_questions
create table if not exists public.blitz_duel_questions (
  id text not null,
  question_text text not null,
  options jsonb not null,
  correct_answer text not null,
  explanation jsonb,
  subject text,
  topic text,
  difficulty text,
  cognitive_level text,
  category text,
  source text not null,
  content_hash text not null,
  created_at timestamp with time zone not null default now(),
  updated_at timestamp with time zone not null default now()
);

-- TABLE blitz_duel_rate_limits
create table if not exists public.blitz_duel_rate_limits (
  user_id uuid not null,
  action text not null,
  window_start timestamp with time zone not null,
  count integer not null default 0,
  updated_at timestamp with time zone not null default now()
);

-- TABLE blitz_duels
create table if not exists public.blitz_duels (
  id uuid not null default gen_random_uuid(),
  user_id uuid not null,
  status text not null default 'active'::text,
  pace_seconds integer not null default 6,
  stake_sc integer not null default 2,
  payout_sc integer not null default 4,
  question_ids text[] not null,
  question_count integer not null default 32,
  current_index integer not null default 0,
  answers jsonb not null default '[]'::jsonb,
  score integer not null default 0,
  correct_count integer not null default 0,
  wrong_count integer not null default 0,
  skip_count integer not null default 0,
  flow_events jsonb not null default '[]'::jsonb,
  flow_active boolean not null default false,
  bot_plan jsonb not null default '{}'::jsonb,
  bot_score integer,
  bot_answered integer,
  settlement jsonb,
  starts_at timestamp with time zone not null default now(),
  ends_at timestamp with time zone not null,
  completed_at timestamp with time zone,
  created_at timestamp with time zone not null default now(),
  updated_at timestamp with time zone not null default now()
);

-- TABLE campaign_totals
create table if not exists public.campaign_totals (
  candidate_id bigint not null,
  campaign_id bigint not null,
  votes integer not null default 0,
  updated_at timestamp with time zone not null default now()
);

-- TABLE campaign_vote_audit
create table if not exists public.campaign_vote_audit (
  id bigint not null,
  campaign_id bigint not null,
  vote_id bigint,
  candidate_id bigint,
  action text not null,
  reason text not null default ''::text,
  admin_id uuid,
  created_at timestamp with time zone not null default now()
);

-- TABLE campaign_votes
create table if not exists public.campaign_votes (
  id bigint not null,
  campaign_id bigint not null,
  candidate_id bigint not null,
  user_id uuid not null,
  client_request_id uuid not null,
  voted_at timestamp with time zone not null default now()
);

-- TABLE challenge_completions
create table if not exists public.challenge_completions (
  id bigint not null,
  user_id uuid not null,
  challenge_key text not null,
  reward_sc integer not null default 5,
  client_request_id uuid,
  claimed_at timestamp with time zone not null default now()
);

-- TABLE challenges
create table if not exists public.challenges (
  id bigint not null,
  key text not null,
  title text not null,
  description text not null default ''::text,
  emoji text not null default '🎯'::text,
  metric text not null,
  target integer not null default 10,
  reward_sc integer not null default 5,
  repeatable boolean not null default false,
  ends_at timestamp with time zone,
  is_active boolean not null default true,
  created_at timestamp with time zone not null default now()
);

-- TABLE community_comment_likes
create table if not exists public.community_comment_likes (
  comment_id uuid not null,
  user_id uuid not null,
  created_at timestamp with time zone not null default now()
);

-- TABLE community_comments
create table if not exists public.community_comments (
  id uuid not null default gen_random_uuid(),
  post_id uuid not null,
  author_id uuid not null,
  parent_comment_id uuid,
  content text not null,
  is_hidden boolean not null default false,
  is_deleted boolean not null default false,
  created_at timestamp with time zone not null default now(),
  updated_at timestamp with time zone not null default now()
);

-- TABLE community_notice_acks
create table if not exists public.community_notice_acks (
  user_id uuid not null,
  notice_key text not null,
  version integer not null,
  accepted_at timestamp with time zone not null default now()
);

-- TABLE community_post_likes
create table if not exists public.community_post_likes (
  post_id uuid not null,
  user_id uuid not null,
  created_at timestamp with time zone not null default now()
);

-- TABLE community_post_reactions
create table if not exists public.community_post_reactions (
  post_id uuid not null,
  user_id uuid not null,
  emoji text not null,
  created_at timestamp with time zone not null default now()
);

-- TABLE community_post_shares
create table if not exists public.community_post_shares (
  id uuid not null default gen_random_uuid(),
  post_id uuid not null,
  user_id uuid,
  created_at timestamp with time zone not null default now()
);

-- TABLE community_post_votes
create table if not exists public.community_post_votes (
  post_id uuid not null,
  user_id uuid not null,
  value smallint not null default 1,
  created_at timestamp with time zone not null default now()
);

-- TABLE community_posts
create table if not exists public.community_posts (
  id uuid not null default gen_random_uuid(),
  author_id uuid not null,
  content text not null,
  image_url text,
  is_hidden boolean not null default false,
  is_deleted boolean not null default false,
  created_at timestamp with time zone not null default now(),
  updated_at timestamp with time zone not null default now(),
  section text not null default 'general'::text,
  group_id bigint,
  last_interaction_at timestamp with time zone,
  last_interaction_by uuid,
  grace_until timestamp with time zone,
  reply_to_post_id uuid,
  expires_at timestamp with time zone,
  base_expires_at timestamp with time zone,
  upvote_adjust_applied boolean not null default false,
  downvote_adjust_applied boolean not null default false
);

-- TABLE community_reports
create table if not exists public.community_reports (
  id uuid not null default gen_random_uuid(),
  reporter_id uuid not null,
  post_id uuid,
  comment_id uuid,
  reason text not null,
  status text not null default 'pending'::text,
  admin_note text,
  created_at timestamp with time zone not null default now(),
  updated_at timestamp with time zone not null default now(),
  category text not null default 'other'::text,
  details text
);

-- TABLE competitive_match_answers
create table if not exists public.competitive_match_answers (
  match_id uuid not null,
  player_id uuid not null,
  question_index integer not null,
  selected_answer text,
  is_correct boolean not null,
  answered_at timestamp with time zone not null default now(),
  multiplier integer not null default 1,
  points integer not null default 0,
  skipped boolean not null default false,
  is_bot boolean not null default false
);

-- TABLE competitive_matches
create table if not exists public.competitive_matches (
  id uuid not null default gen_random_uuid(),
  match_type text not null,
  stake integer not null,
  status text not null default 'waiting'::text,
  framework text not null default 'NMCN'::text,
  creator_id uuid not null,
  opponent_id uuid,
  question_ids jsonb not null,
  question_count integer not null default 1,
  winner_id uuid,
  outcome jsonb,
  created_at timestamp with time zone not null default now(),
  started_at timestamp with time zone not null default now(),
  completed_at timestamp with time zone,
  format text not null default 'sudden_death'::text,
  starts_at timestamp with time zone,
  ends_at timestamp with time zone,
  opponent_bot text,
  creator_ready boolean not null default false,
  opponent_ready boolean not null default false,
  ready_at timestamp with time zone,
  duration_seconds integer not null default 90,
  wager_creator_held boolean not null default false,
  wager_opponent_held boolean not null default false,
  escrow_amount integer not null default 0,
  wager_released boolean not null default false,
  last_seen_creator_at timestamp with time zone,
  last_seen_opponent_at timestamp with time zone,
  disconnected_creator_at timestamp with time zone,
  disconnected_opponent_at timestamp with time zone,
  abandoned_by uuid,
  abandon_reason text,
  grace_seconds integer not null default 45,
  bot_will_win boolean,
  flow_events jsonb not null default '[]'::jsonb
);

-- TABLE competitive_stats
create table if not exists public.competitive_stats (
  user_id uuid not null,
  one_v_one_wins integer not null default 0,
  one_v_one_matches integer not null default 0,
  three_v_three_wins integer not null default 0,
  three_v_three_matches integer not null default 0,
  competitive_wins integer not null default 0,
  competitive_matches integer not null default 0,
  risk_score integer not null default 0,
  risk_tier text not null default 'safe'::text,
  last_match_at timestamp with time zone,
  updated_at timestamp with time zone not null default now()
);

-- TABLE conversion_events
create table if not exists public.conversion_events (
  id bigint not null,
  user_id uuid,
  action text not null,
  metadata jsonb not null default '{}'::jsonb,
  created_at timestamp with time zone not null default now()
);

-- TABLE custom_flashcards
create table if not exists public.custom_flashcards (
  id bigint not null,
  user_id uuid,
  question text not null,
  answer text not null,
  options jsonb,
  correct_answer text,
  subject text not null default 'General'::text,
  topic text default ''::text,
  unit text default ''::text,
  difficulty text not null default 'Easy'::text,
  level text default 'Year 1'::text,
  semester text default 'Semester 1'::text,
  category text default 'Custom'::text,
  source text default ''::text,
  hint text default ''::text,
  rationale text default ''::text,
  important boolean not null default false,
  is_pending boolean not null default false,
  created_at timestamp with time zone not null default now()
);

-- TABLE daily_challenge
create table if not exists public.daily_challenge (
  id bigint not null,
  user_id uuid not null,
  challenge_date date not null default CURRENT_DATE,
  question_ids jsonb not null default '[]'::jsonb,
  score integer not null default 0,
  total integer not null default 0,
  completed boolean not null default false,
  created_at timestamp with time zone not null default now(),
  updated_at timestamp with time zone not null default now()
);

-- TABLE difficulty_progress
create table if not exists public.difficulty_progress (
  id bigint not null,
  user_id uuid not null,
  difficulty text not null,
  correct_count integer not null default 0,
  unlocked_at timestamp with time zone,
  updated_at timestamp with time zone not null default now(),
  course_key text not null default 'global'::text
);

-- TABLE duel_challenges
create table if not exists public.duel_challenges (
  id bigint not null,
  challenger_id uuid not null,
  target_id uuid not null,
  mode text not null default 'duel'::text,
  stake integer not null default 0,
  status text not null default 'pending'::text,
  created_at timestamp with time zone not null default now(),
  responded_at timestamp with time zone
);

-- TABLE duel_reactions
create table if not exists public.duel_reactions (
  id bigint not null,
  round_id bigint not null,
  from_user_id uuid,
  emoji text not null,
  created_at timestamp with time zone not null default now()
);

-- TABLE duel_responses
create table if not exists public.duel_responses (
  id bigint not null,
  round_id bigint not null,
  user_id uuid not null,
  round_index integer not null default 0,
  correct boolean not null default false,
  answered boolean not null default false,
  created_at timestamp with time zone not null default now()
);

-- TABLE duel_rounds
create table if not exists public.duel_rounds (
  id bigint not null,
  mode text not null default 'duel'::text,
  stake integer not null default 0,
  status text not null default 'open'::text,
  opponent_a uuid,
  opponent_b uuid,
  question_ids jsonb not null default '[]'::jsonb,
  round_seconds integer not null default 10,
  started_at timestamp with time zone not null default now(),
  completed_at timestamp with time zone,
  winner uuid,
  a_score integer not null default 0,
  b_score integer not null default 0
);

-- TABLE duel_waiting
create table if not exists public.duel_waiting (
  id bigint not null,
  user_id uuid not null,
  mode text not null default 'duel'::text,
  stake integer not null default 100,
  created_at timestamp with time zone not null default now(),
  format text not null default 'sudden_death'::text
);

-- TABLE duels
create table if not exists public.duels (
  id bigint not null,
  user_id uuid not null,
  opponent text not null default 'The House'::text,
  opponent_id uuid,
  mode text not null default 'duel'::text,
  stake integer not null default 100,
  outcome text not null default 'win'::text,
  delta integer not null default 0,
  created_at timestamp with time zone not null default now(),
  transaction_type text not null default 'duel'::text,
  client_request_id uuid,
  updated_at timestamp with time zone not null default now()
);

-- TABLE exams
create table if not exists public.exams (
  id uuid not null default uuid_generate_v4(),
  user_id uuid,
  title text not null,
  date timestamp with time zone not null,
  subject text,
  time text default ''::text,
  topics jsonb default '[]'::jsonb,
  readiness integer default 0,
  created_at timestamp with time zone not null default now(),
  venue text default ''::text,
  lecturer text default ''::text,
  type text not null default 'Written'::text,
  priority text not null default 'Medium'::text,
  notes text default ''::text,
  study_materials text default ''::text,
  reminders jsonb not null default '["1 day before"]'::jsonb
);

-- TABLE feedback_submissions
create table if not exists public.feedback_submissions (
  id bigint not null,
  user_id uuid not null,
  type text not null default 'suggestion'::text,
  message text not null,
  status text not null default 'open'::text,
  admin_note text default ''::text,
  created_at timestamp with time zone not null default now()
);

-- TABLE generated_questions
create table if not exists public.generated_questions (
  id bigint not null,
  user_id uuid not null,
  subject text default 'General'::text,
  niche text,
  difficulty text default ''::text,
  question_text text not null,
  options jsonb not null default '[]'::jsonb,
  correct_answer text not null,
  explanation text default ''::text,
  created_at timestamp with time zone not null default now()
);

-- TABLE learning_analytics
create table if not exists public.learning_analytics (
  user_id uuid not null,
  weak_topics jsonb default '[]'::jsonb,
  recommended_revision jsonb default '[]'::jsonb,
  updated_at timestamp with time zone not null default now(),
  weak_concepts jsonb default '[]'::jsonb,
  total_attempts integer not null default 0
);

-- TABLE lecture_audit_log
create table if not exists public.lecture_audit_log (
  id bigint not null default nextval('lecture_audit_log_id_seq'::regclass),
  classroom_id uuid,
  actor_id uuid,
  action text not null,
  target_id uuid,
  meta jsonb,
  created_at timestamp with time zone not null default now()
);

-- TABLE lecture_cant_hear
create table if not exists public.lecture_cant_hear (
  session_id uuid not null,
  user_id uuid not null,
  created_at timestamp with time zone not null default now()
);

-- TABLE lecture_classroom_invites
create table if not exists public.lecture_classroom_invites (
  id uuid not null default gen_random_uuid(),
  classroom_id uuid not null,
  kind text not null,
  code text not null,
  max_uses integer,
  used_count integer not null default 0,
  revoked boolean not null default false,
  expires_at timestamp with time zone,
  created_by uuid not null,
  bundle_id uuid,
  created_at timestamp with time zone not null default now()
);

-- TABLE lecture_classroom_members
create table if not exists public.lecture_classroom_members (
  id uuid not null default gen_random_uuid(),
  classroom_id uuid not null,
  user_id uuid not null,
  role text not null default 'member'::text,
  status text not null default 'active'::text,
  seat_reference text,
  created_at timestamp with time zone not null default now(),
  updated_at timestamp with time zone not null default now(),
  last_heartbeat_at timestamp with time zone,
  blocked_reason text,
  away_since timestamp with time zone default now()
);

-- TABLE lecture_classrooms
create table if not exists public.lecture_classrooms (
  id uuid not null default gen_random_uuid(),
  owner_id uuid not null,
  title text not null,
  subject text,
  description text,
  cover_url text,
  status text not null default 'active'::text,
  ticket_price_kobo integer not null default 30000,
  replay_window_days smallint not null default 7,
  created_at timestamp with time zone not null default now(),
  updated_at timestamp with time zone not null default now(),
  cancelled_at timestamp with time zone,
  cancelled_reason text
);

-- TABLE lecture_gifts
create table if not exists public.lecture_gifts (
  id bigint not null default nextval('lecture_gifts_id_seq'::regclass),
  classroom_id uuid not null,
  session_id uuid,
  giver_id uuid not null,
  receiver_id uuid not null,
  kind text not null,
  request_key text not null,
  created_at timestamp with time zone not null default now()
);

-- TABLE lecture_marks
create table if not exists public.lecture_marks (
  id bigint not null default nextval('lecture_marks_id_seq'::regclass),
  session_id uuid not null,
  author_id uuid,
  offset_seconds integer not null,
  text text not null,
  created_at timestamp with time zone not null default now()
);

-- TABLE lecture_messages
create table if not exists public.lecture_messages (
  id bigint not null default nextval('lecture_messages_id_seq'::regclass),
  classroom_id uuid not null,
  session_id uuid,
  kind text not null default 'text'::text,
  author_id uuid,
  text text not null,
  offset_seconds integer,
  created_at timestamp with time zone not null default now()
);

-- TABLE lecture_notes
create table if not exists public.lecture_notes (
  id uuid not null default gen_random_uuid(),
  classroom_id uuid not null,
  session_id uuid,
  title text not null default ''::text,
  status text not null default 'draft'::text,
  recorded_by uuid,
  audio_url text,
  duration_seconds integer not null default 0,
  transcript_status text not null default 'pending'::text,
  released_at timestamp with time zone,
  window_days smallint,
  expires_at timestamp with time zone,
  created_at timestamp with time zone not null default now(),
  updated_at timestamp with time zone not null default now(),
  listen_seconds_total integer not null default 0,
  listener_count_total integer not null default 0
);

-- TABLE lecture_poll_votes
create table if not exists public.lecture_poll_votes (
  poll_id uuid not null,
  user_id uuid not null,
  picked_index smallint not null,
  created_at timestamp with time zone not null default now()
);

-- TABLE lecture_polls
create table if not exists public.lecture_polls (
  id uuid not null default gen_random_uuid(),
  classroom_id uuid not null,
  session_id uuid not null,
  question text not null,
  options text[] not null,
  correct_index smallint,
  status text not null default 'open'::text,
  opened_at timestamp with time zone not null default now(),
  closed_at timestamp with time zone
);

-- TABLE lecture_profiles
create table if not exists public.lecture_profiles (
  user_id uuid not null,
  display_name text not null default ''::text,
  photo_url text,
  photo_ready boolean not null default false,
  created_at timestamp with time zone not null default now(),
  updated_at timestamp with time zone not null default now()
);

-- TABLE lecture_quiz_answers
create table if not exists public.lecture_quiz_answers (
  quiz_id uuid not null,
  question_id uuid not null,
  user_id uuid not null,
  picked smallint not null,
  correct boolean not null,
  latency_ms integer,
  answered_at timestamp with time zone not null default now()
);

-- TABLE lecture_quiz_questions
create table if not exists public.lecture_quiz_questions (
  id uuid not null default gen_random_uuid(),
  quiz_id uuid not null,
  sort integer not null,
  question text not null,
  options text[] not null,
  correct_index smallint not null,
  timer_seconds integer not null default 20
);

-- TABLE lecture_quizzes
create table if not exists public.lecture_quizzes (
  id uuid not null default gen_random_uuid(),
  classroom_id uuid not null,
  session_id uuid not null,
  status text not null default 'open'::text,
  opened_at timestamp with time zone not null default now(),
  closed_at timestamp with time zone
);

-- TABLE lecture_seat_bundles
create table if not exists public.lecture_seat_bundles (
  id uuid not null default gen_random_uuid(),
  classroom_id uuid not null,
  buyer_id uuid not null,
  seats_total integer not null,
  reference text not null,
  created_at timestamp with time zone not null default now(),
  refund_state text not null default 'none'::text,
  refunded_at timestamp with time zone,
  refund_error text
);

-- TABLE lecture_seat_orders
create table if not exists public.lecture_seat_orders (
  id uuid not null default gen_random_uuid(),
  classroom_id uuid not null,
  buyer_id uuid not null,
  product text not null default 'lecture_classroom'::text,
  seats_total integer not null,
  for_me boolean not null default true,
  reference text not null,
  status text not null default 'held'::text,
  hold_expires_at timestamp with time zone not null default (now() + '00:05:00'::interval),
  paid_at timestamp with time zone,
  created_at timestamp with time zone not null default now()
);

-- TABLE lecture_sessions
create table if not exists public.lecture_sessions (
  id uuid not null default gen_random_uuid(),
  classroom_id uuid not null,
  status text not null default 'live'::text,
  started_at timestamp with time zone not null default now(),
  ended_at timestamp with time zone,
  duration_seconds integer not null default 0,
  recorded_url text,
  cant_hear_count integer not null default 0,
  created_at timestamp with time zone not null default now(),
  listen_seconds_total integer not null default 0,
  listener_count_total integer not null default 0
);

-- TABLE lecture_stage_slots
create table if not exists public.lecture_stage_slots (
  id uuid not null default gen_random_uuid(),
  session_id uuid not null,
  user_id uuid not null,
  on_stage boolean not null default false,
  muted boolean not null default false,
  hand_raised boolean not null default false,
  hand_raised_at timestamp with time zone,
  called_on boolean not null default false,
  joined_live_at timestamp with time zone not null default now(),
  updated_at timestamp with time zone not null default now()
);

-- TABLE lecturer_permissions
create table if not exists public.lecturer_permissions (
  user_id uuid not null,
  granted_by uuid,
  created_at timestamp with time zone not null default now(),
  revoked_at timestamp with time zone
);

-- TABLE license_renewal_attempts
create table if not exists public.license_renewal_attempts (
  id bigint not null,
  user_id uuid not null,
  started_at timestamp with time zone not null default now(),
  submitted_at timestamp with time zone,
  score integer,
  total integer,
  passed boolean,
  fee_sc integer not null default 0,
  batch_id uuid,
  client_request_id uuid not null,
  created_at timestamp with time zone not null default now()
);

-- TABLE live_event_messages
create table if not exists public.live_event_messages (
  id uuid not null default gen_random_uuid(),
  event_id uuid not null,
  author_id uuid not null,
  author_alias text not null default 'Anonymous Member'::text,
  content text not null,
  created_at timestamp with time zone not null default now()
);

-- TABLE live_event_reactions
create table if not exists public.live_event_reactions (
  id uuid not null default gen_random_uuid(),
  message_id uuid not null,
  event_id uuid not null,
  user_id uuid not null,
  emoji text not null,
  created_at timestamp with time zone not null default now()
);

-- TABLE live_events
create table if not exists public.live_events (
  id uuid not null default gen_random_uuid(),
  title text not null,
  description text not null,
  cover_url text,
  status text not null default 'draft'::text,
  start_at timestamp with time zone,
  end_at timestamp with time zone,
  created_by uuid not null,
  created_at timestamp with time zone not null default now(),
  updated_at timestamp with time zone not null default now()
);

-- TABLE loan_profiles
create table if not exists public.loan_profiles (
  user_id uuid not null,
  shark_license boolean not null default false,
  shark_license_at timestamp with time zone,
  defaults_count integer not null default 0,
  loans_taken integer not null default 0,
  loans_repaid integer not null default 0,
  updated_at timestamp with time zone not null default now()
);

-- TABLE loans
create table if not exists public.loans (
  id uuid not null default gen_random_uuid(),
  borrower_id uuid not null,
  lender_id uuid,
  principal_sc integer not null,
  interest_pct integer not null default 10,
  interest_sc integer not null default 0,
  total_due_sc integer not null default 0,
  status text not null default 'requested'::text,
  note text,
  client_request_id uuid not null,
  created_at timestamp with time zone not null default now(),
  offered_at timestamp with time zone,
  accepted_at timestamp with time zone,
  due_at timestamp with time zone,
  repaid_at timestamp with time zone,
  defaulted_at timestamp with time zone,
  recovered_sc integer not null default 0,
  forfeited_sc integer not null default 0,
  updated_at timestamp with time zone not null default now()
);

-- TABLE marketplace_categories
create table if not exists public.marketplace_categories (
  id bigint not null,
  name text not null,
  slug text not null,
  description text default ''::text,
  icon text default ''::text,
  sort_order integer not null default 0,
  is_active boolean not null default true
);

-- TABLE marketplace_products
create table if not exists public.marketplace_products (
  id bigint not null,
  seller_id bigint,
  category_id bigint,
  title text not null,
  slug text,
  description text default ''::text,
  price numeric(12,2) not null default 0,
  currency text not null default 'NGN'::text,
  access_type text not null default 'one-time'::text,
  content_url text default ''::text,
  is_published boolean not null default true,
  is_featured boolean not null default false,
  is_archived boolean not null default false,
  created_at timestamp with time zone not null default now(),
  updated_at timestamp with time zone not null default now(),
  kind text default 'standard'::text,
  slot text,
  sku text,
  cosmetic_config jsonb,
  sc_price integer
);

-- TABLE marketplace_purchases
create table if not exists public.marketplace_purchases (
  id bigint not null,
  user_id uuid not null,
  product_id bigint not null,
  amount numeric(12,2) not null default 0,
  reference text,
  status text not null default 'pending'::text,
  created_at timestamp with time zone not null default now()
);

-- TABLE marketplace_sellers
create table if not exists public.marketplace_sellers (
  id bigint not null,
  user_id uuid,
  business_name text not null,
  description text default ''::text,
  contact_email text default ''::text,
  is_verified boolean not null default false,
  verification_status text not null default 'none'::text,
  verified_at timestamp with time zone,
  created_at timestamp with time zone not null default now()
);

-- TABLE note_attempts
create table if not exists public.note_attempts (
  id bigint not null default nextval('note_attempts_id_seq'::regclass),
  note_id uuid not null,
  user_id uuid not null,
  score integer not null,
  total integer not null,
  client_request_id text not null,
  created_at timestamp with time zone not null default now()
);

-- TABLE note_key_points
create table if not exists public.note_key_points (
  note_id uuid not null,
  offset_seconds integer not null,
  text text not null,
  created_at timestamp with time zone not null default now()
);

-- TABLE note_listens
create table if not exists public.note_listens (
  note_id uuid not null,
  user_id uuid not null,
  seconds integer not null default 0,
  updated_at timestamp with time zone not null default now(),
  rolled_up boolean not null default false
);

-- TABLE note_questions
create table if not exists public.note_questions (
  id bigint not null default nextval('note_questions_id_seq'::regclass),
  note_id uuid not null,
  user_id uuid not null,
  offset_seconds integer not null,
  kind text not null default 'ask'::text,
  question text not null,
  status text not null default 'pending'::text,
  created_at timestamp with time zone not null default now()
);

-- TABLE note_transcript_lines
create table if not exists public.note_transcript_lines (
  note_id uuid not null,
  line_no integer not null,
  text text not null,
  corrected boolean not null default false,
  created_at timestamp with time zone not null default now()
);

-- TABLE notification_preferences
create table if not exists public.notification_preferences (
  user_id uuid not null,
  room_messages boolean not null default true,
  member_joins boolean not null default true,
  social boolean not null default true,
  updated_at timestamp with time zone not null default now(),
  duels boolean not null default true
);

-- TABLE notifications
create table if not exists public.notifications (
  id bigint not null,
  user_id uuid not null,
  kind text not null default 'info'::text,
  actor_id uuid,
  payload jsonb not null default '{}'::jsonb,
  read boolean not null default false,
  created_at timestamp with time zone not null default now()
);

-- TABLE nursing_licenses
create table if not exists public.nursing_licenses (
  user_id uuid not null,
  issued_at timestamp with time zone not null default now(),
  expires_at timestamp with time zone not null,
  status text not null default 'valid'::text,
  renewed_count integer not null default 0,
  updated_at timestamp with time zone not null default now()
);

-- TABLE payments
create table if not exists public.payments (
  id bigint not null,
  user_id uuid,
  email text,
  amount numeric(12,2) not null,
  reference text not null,
  status text not null default 'success'::text,
  created_at timestamp with time zone not null default now()
);

-- TABLE player_score_awards
create table if not exists public.player_score_awards (
  batch_id uuid not null,
  user_id uuid not null,
  player_score_delta bigint not null default 0,
  correct_delta bigint not null default 0,
  total_delta integer not null default 0,
  awarded_at timestamp with time zone not null default now(),
  sc_credited integer not null default 0
);

-- TABLE player_stats
create table if not exists public.player_stats (
  user_id uuid not null,
  player_score bigint not null default 0,
  correct_answers bigint not null default 0,
  total_answers bigint not null default 0,
  score_achieved_at timestamp with time zone,
  updated_at timestamp with time zone not null default now()
);

-- TABLE profile_privacy
create table if not exists public.profile_privacy (
  user_id uuid not null,
  show_profile_views boolean not null default false,
  share_visitor_identity boolean not null default false,
  updated_at timestamp with time zone not null default now()
);

-- TABLE profile_views
create table if not exists public.profile_views (
  viewer_id uuid not null,
  profile_id uuid not null,
  view_count integer not null default 1,
  viewed_at timestamp with time zone not null default now()
);

-- TABLE profiles
create table if not exists public.profiles (
  id uuid not null,
  full_name text,
  email text,
  phone text,
  department text,
  level text,
  streak integer default 0,
  cards_studied integer default 0,
  quiz_streak integer default 0,
  max_quiz_streak integer default 0,
  milestone text default 'Clinical Beginner'::text,
  created_at timestamp with time zone default timezone('utc'::text, now()),
  matric_number text default ''::text,
  is_activated boolean not null default false,
  role text not null default 'student'::text,
  updated_at timestamp with time zone not null default now(),
  last_active_date timestamp with time zone,
  smart_coins integer not null default 0,
  sc_last_payout timestamp with time zone,
  sc_last_fail_date date,
  flashcard_access boolean not null default false,
  flashcard_granted_by uuid,
  flashcard_granted_at timestamp with time zone,
  flashcard_revoked_at timestamp with time zone,
  is_online boolean not null default false,
  last_seen_at timestamp with time zone,
  identity_name text,
  community_banned_at timestamp with time zone,
  referral_code text,
  referrer_id uuid
);

-- TABLE push_log
create table if not exists public.push_log (
  id bigint not null,
  user_id uuid not null,
  kind text not null,
  sent_date date not null default CURRENT_DATE,
  sent_at timestamp with time zone not null default now(),
  status text not null default 'sent'::text,
  endpoints integer not null default 0
);

-- TABLE push_subscriptions
create table if not exists public.push_subscriptions (
  id uuid not null default gen_random_uuid(),
  user_id uuid not null,
  endpoint text not null,
  p256dh text not null,
  auth text not null,
  user_agent text,
  created_at timestamp with time zone not null default now(),
  updated_at timestamp with time zone not null default now(),
  vapid_key_hash text
);

-- TABLE question_attempts
create table if not exists public.question_attempts (
  id bigint not null,
  user_id uuid not null,
  question_id text default ''::text,
  question text default ''::text,
  topic text default 'General'::text,
  subject text default 'General'::text,
  correct boolean not null default false,
  timed_out boolean not null default false,
  mode text default 'standard'::text,
  difficulty text default ''::text,
  created_at timestamp with time zone not null default now(),
  batch_id uuid
);

-- TABLE question_feedback
create table if not exists public.question_feedback (
  id bigint not null,
  user_id uuid not null,
  question_id text not null,
  rating boolean not null default true,
  reason text default ''::text,
  created_at timestamp with time zone not null default now()
);

-- TABLE questions
create table if not exists public.questions (
  id text not null,
  course_id text not null,
  subject_id text,
  topic_id text,
  subtopic_id text,
  concept_id text,
  difficulty text not null default 'Medium'::text,
  question_type text default 'mcq'::text,
  exam_framework text,
  question_text text not null,
  options jsonb not null default '[]'::jsonb,
  correct_answer text not null,
  explanation text,
  hint text,
  source text,
  metadata jsonb default '{}'::jsonb,
  is_active boolean default true,
  created_at timestamp with time zone not null default now()
);

-- TABLE quiz_batch_questions
create table if not exists public.quiz_batch_questions (
  batch_id uuid not null,
  question_id text not null,
  sequence integer not null,
  time_limit_seconds integer,
  answered boolean default false,
  selected_answer text,
  correct boolean,
  answered_at timestamp with time zone,
  elapsed_ms integer
);

-- TABLE quiz_batches
create table if not exists public.quiz_batches (
  id uuid not null default gen_random_uuid(),
  user_id uuid not null,
  mode text not null,
  exam_framework text,
  course_key text not null,
  difficulty_distribution jsonb not null,
  question_ids text[] not null,
  total_questions integer not null,
  status text not null default 'reserved'::text,
  expires_at timestamp with time zone not null,
  created_at timestamp with time zone not null default now(),
  started_at timestamp with time zone,
  completed_at timestamp with time zone,
  metadata jsonb default '{}'::jsonb
);

-- TABLE quiz_levels
create table if not exists public.quiz_levels (
  id uuid not null default gen_random_uuid(),
  course_id text,
  unit_id text,
  topic_id text,
  difficulty text not null default 'Easy'::text,
  level_number integer not null default 1,
  title text not null,
  passing_score integer not null default 70,
  question_count integer not null default 10,
  is_active boolean not null default true,
  created_at timestamp with time zone not null default now()
);

-- TABLE quiz_questions
create table if not exists public.quiz_questions (
  id uuid not null default gen_random_uuid(),
  level_id uuid not null,
  question text not null,
  options jsonb not null default '[]'::jsonb,
  correct_answer text not null,
  rationale text default ''::text,
  explanation text default ''::text
);

-- TABLE quiz_results
create table if not exists public.quiz_results (
  id bigint not null,
  user_id uuid not null,
  mode text not null default 'standard'::text,
  difficulty text not null default 'Easy'::text,
  subject text default ''::text,
  score integer not null default 0,
  total integer not null default 0,
  passed boolean not null default false,
  duration_seconds integer default 0,
  created_at timestamp with time zone not null default now(),
  group_id bigint,
  batch_id uuid
);

-- TABLE quiz_rooms
create table if not exists public.quiz_rooms (
  id bigint not null,
  code text not null,
  host_id uuid not null,
  name text not null default 'Study Room'::text,
  is_active boolean not null default true,
  created_at timestamp with time zone not null default now(),
  expires_at timestamp with time zone not null default (now() + '02:00:00'::interval)
);

-- TABLE referrals
create table if not exists public.referrals (
  id bigint not null,
  referrer_id uuid not null,
  referred_id uuid not null,
  reward_sc integer not null default 15,
  status text not null default 'pending'::text,
  created_at timestamp with time zone not null default now(),
  credited_at timestamp with time zone
);

-- TABLE room_members
create table if not exists public.room_members (
  room_id bigint not null,
  user_id uuid not null,
  joined_at timestamp with time zone not null default now()
);

-- TABLE sc_product_catalog
create table if not exists public.sc_product_catalog (
  product_key text not null,
  price integer not null,
  is_active boolean not null default true,
  created_at timestamp with time zone not null default now()
);

-- TABLE server_config
create table if not exists public.server_config (
  key text not null,
  value jsonb not null,
  description text,
  updated_at timestamp with time zone not null default now()
);

-- TABLE service_rating_stats
create table if not exists public.service_rating_stats (
  category text not null,
  rating_count integer not null default 0,
  rating_sum integer not null default 0,
  r1 integer not null default 0,
  r2 integer not null default 0,
  r3 integer not null default 0,
  r4 integer not null default 0,
  r5 integer not null default 0,
  avg_rating numeric(4,2) not null default 0,
  updated_at timestamp with time zone not null default now()
);

-- TABLE service_ratings
create table if not exists public.service_ratings (
  id bigint not null,
  user_id uuid not null,
  category text not null,
  rating smallint not null,
  options text[] not null default '{}'::text[],
  comment text not null default ''::text,
  created_at timestamp with time zone not null default now(),
  updated_at timestamp with time zone not null default now()
);

-- TABLE session_listens
create table if not exists public.session_listens (
  session_id uuid not null,
  user_id uuid not null,
  seconds integer not null default 0,
  updated_at timestamp with time zone not null default now(),
  rolled_up boolean not null default false
);

-- TABLE smart_coin_ledger
create table if not exists public.smart_coin_ledger (
  id bigint not null,
  user_id uuid not null,
  amount integer not null,
  balance_after integer not null default 0,
  reason text not null default 'misc'::text,
  ref_id text,
  created_at timestamp with time zone not null default now(),
  from_user_id uuid,
  to_user_id uuid,
  transaction_type text not null default 'earn'::text,
  source text not null default 'misc'::text,
  status text not null default 'verified'::text,
  metadata jsonb not null default '{}'::jsonb,
  ref_type text,
  client_request_id uuid
);

-- TABLE social_activity_events
create table if not exists public.social_activity_events (
  id uuid not null default gen_random_uuid(),
  user_id uuid not null,
  kind text not null,
  title text not null,
  detail text,
  emoji text,
  event_key text not null,
  metadata jsonb not null default '{}'::jsonb,
  occurred_at timestamp with time zone not null default now(),
  created_at timestamp with time zone not null default now()
);

-- TABLE social_loans
create table if not exists public.social_loans (
  id uuid not null default gen_random_uuid(),
  borrower_id uuid not null,
  lender_id uuid not null,
  principal_sc integer not null,
  interest_pct integer not null default 0,
  interest_sc integer not null default 0,
  total_due_sc integer not null default 0,
  term_days integer not null default 7,
  note text,
  status text not null default 'pending'::text,
  client_request_id uuid not null default gen_random_uuid(),
  created_at timestamp with time zone not null default now(),
  expires_at timestamp with time zone not null default (now() + '72:00:00'::interval),
  accepted_at timestamp with time zone,
  due_at timestamp with time zone,
  grace_ends_at timestamp with time zone,
  repaid_at timestamp with time zone,
  defaulted_at timestamp with time zone,
  recovered_sc integer not null default 0,
  forfeited_sc integer not null default 0,
  disbursement_debit_ledger_id bigint,
  disbursement_credit_ledger_id bigint,
  repayment_debit_ledger_id bigint,
  repayment_credit_ledger_id bigint,
  updated_at timestamp with time zone not null default now()
);

-- TABLE social_reports
create table if not exists public.social_reports (
  id uuid not null default gen_random_uuid(),
  reporter_id uuid not null,
  reported_id uuid not null,
  context_type text not null default 'profile'::text,
  context_id text,
  reason text not null,
  details text,
  status text not null default 'open'::text,
  resolution_note text,
  reviewed_by uuid,
  reviewed_at timestamp with time zone,
  created_at timestamp with time zone not null default now()
);

-- TABLE social_sc_requests
create table if not exists public.social_sc_requests (
  id uuid not null default gen_random_uuid(),
  requester_id uuid not null,
  recipient_id uuid not null,
  amount integer not null,
  note text,
  status text not null default 'pending'::text,
  client_request_id uuid not null default gen_random_uuid(),
  created_at timestamp with time zone not null default now(),
  responded_at timestamp with time zone,
  expires_at timestamp with time zone not null default (now() + '72:00:00'::interval),
  charge_ledger_id bigint,
  credit_ledger_id bigint
);

-- TABLE squad_members
create table if not exists public.squad_members (
  squad_id bigint not null,
  user_id uuid not null,
  role text not null default 'member'::text,
  joined_at timestamp with time zone not null default now()
);

-- TABLE squad_rewards
create table if not exists public.squad_rewards (
  id bigint not null,
  squad_id bigint not null,
  user_id uuid not null,
  week_start date not null,
  reward_sc integer not null default 5,
  credited_at timestamp with time zone not null default now()
);

-- TABLE squads
create table if not exists public.squads (
  id bigint not null,
  name text not null,
  code text not null,
  owner_id uuid not null,
  weekly_target_correct integer not null default 200,
  week_start date not null default CURRENT_DATE,
  week_correct integer not null default 0,
  created_at timestamp with time zone not null default now()
);

-- TABLE study_group_members
create table if not exists public.study_group_members (
  id bigint not null,
  group_id bigint not null,
  user_id uuid not null,
  role text not null default 'member'::text,
  joined_at timestamp with time zone not null default now(),
  group_quiz_streak integer not null default 0,
  group_quiz_last_date date,
  group_quiz_last_activity timestamp with time zone,
  last_activity_at timestamp with time zone not null default now(),
  warning_sent_at timestamp with time zone
);

-- TABLE study_groups
create table if not exists public.study_groups (
  id bigint not null,
  name text not null,
  description text not null default ''::text,
  school text not null default ''::text,
  level text not null default ''::text,
  focus text not null default ''::text,
  creator_id uuid not null,
  is_verified boolean not null default false,
  member_limit integer not null default 100,
  is_active boolean not null default true,
  created_at timestamp with time zone not null default now(),
  updated_at timestamp with time zone not null default now(),
  type text not null default 'normal'::text,
  privacy text not null default 'public'::text,
  spectator_price numeric(12,2) not null default 190,
  minimum_members_to_activate integer not null default 10,
  minimum_members_to_remain_active integer not null default 5,
  group_state text not null default 'normal'::text,
  membership_locked boolean not null default false,
  founding_member_cap integer not null default 20,
  free_spectator_cap integer not null default 20,
  member_price numeric(12,2) not null default 299,
  event_started_at timestamp with time zone,
  event_duration_minutes integer not null default 60,
  event_ends_at timestamp with time zone,
  event_ended_at timestamp with time zone,
  event_ended_reason text
);

-- TABLE subscription_plans
create table if not exists public.subscription_plans (
  id bigint not null,
  name text not null,
  price numeric(12,2) not null,
  duration_days integer not null,
  is_active boolean not null default true,
  created_at timestamp with time zone not null default now(),
  is_promo boolean not null default false,
  slug text,
  reference_price numeric(12,2),
  sort_order integer not null default 100,
  offer_eligible boolean not null default false
);

-- TABLE subscriptions
create table if not exists public.subscriptions (
  id uuid not null default uuid_generate_v4(),
  user_id uuid,
  plan_id integer,
  status text default 'active'::text,
  expires_at timestamp with time zone,
  grace_until timestamp with time zone,
  created_at timestamp with time zone default timezone('utc'::text, now()),
  plan text default 'monthly'::text,
  amount numeric(12,2),
  reference text
);

-- TABLE testimonials
create table if not exists public.testimonials (
  id bigint not null,
  name text not null,
  quote text not null,
  level text default ''::text,
  image_url text default ''::text,
  category text default ''::text,
  created_at timestamp with time zone not null default now()
);

-- TABLE transactions
create table if not exists public.transactions (
  id bigint not null,
  user_id uuid,
  reference text not null,
  amount numeric(12,2) not null,
  status text not null default 'success'::text,
  paid_at timestamp with time zone,
  metadata jsonb,
  created_at timestamp with time zone not null default now()
);

-- TABLE user_achievements
create table if not exists public.user_achievements (
  id bigint not null,
  user_id uuid not null,
  achievement_id bigint not null,
  unlocked_at timestamp with time zone not null default now()
);

-- TABLE user_blocks
create table if not exists public.user_blocks (
  blocker_id uuid not null,
  blocked_id uuid not null,
  created_at timestamp with time zone not null default now()
);

-- TABLE user_cosmetics
create table if not exists public.user_cosmetics (
  id bigint not null,
  user_id uuid not null,
  sku text not null,
  slot text not null,
  equipped boolean not null default true,
  acquired_at timestamp with time zone not null default now(),
  sc_price integer
);

-- TABLE user_course_difficulty
create table if not exists public.user_course_difficulty (
  id bigint not null,
  user_id uuid not null,
  course_key text not null,
  difficulty text not null,
  correct_count integer not null default 0,
  unlocked_at timestamp with time zone,
  updated_at timestamp with time zone not null default now()
);

-- TABLE user_course_quota
create table if not exists public.user_course_quota (
  id bigint not null,
  user_id uuid not null,
  course_key text not null,
  questions_used integer not null default 0,
  rounds_completed integer not null default 0,
  last_round_completed_at timestamp with time zone,
  window_expires_at timestamp with time zone,
  created_at timestamp with time zone not null default now(),
  updated_at timestamp with time zone not null default now(),
  cooldown_started_at timestamp with time zone,
  last_round_id uuid
);

-- TABLE user_flashcards
create table if not exists public.user_flashcards (
  id uuid not null default uuid_generate_v4(),
  user_id uuid,
  flashcard_id text not null,
  reps integer default 0,
  interval integer default 0,
  efactor real default 2.5,
  next_review timestamp with time zone,
  updated_at timestamp with time zone not null default now(),
  status text not null default 'new'::text,
  review_count integer not null default 0,
  mastered boolean not null default false,
  last_reviewed_at timestamp with time zone,
  times_seen integer not null default 0,
  times_correct integer not null default 0
);

-- TABLE user_question_history
create table if not exists public.user_question_history (
  id bigint not null,
  user_id uuid not null,
  question_id text not null,
  batch_id uuid,
  times_seen integer not null default 1,
  last_seen_at timestamp with time zone not null default now(),
  last_batch_id uuid,
  last_answered_at timestamp with time zone,
  correct_count integer not null default 0,
  incorrect_count integer not null default 0,
  last_selected_answer text,
  last_mode text,
  last_difficulty text,
  last_exam_framework text,
  created_at timestamp with time zone not null default now()
);

-- TABLE user_quiz_progress
create table if not exists public.user_quiz_progress (
  id bigint not null,
  user_id uuid not null,
  level_key text not null,
  difficulty text not null default 'Easy'::text,
  score integer not null default 0,
  total integer not null default 0,
  passed boolean not null default false,
  attempts integer not null default 1,
  best_score integer not null default 0,
  completed_at timestamp with time zone,
  updated_at timestamp with time zone not null default now()
);

-- TABLE user_relationships
create table if not exists public.user_relationships (
  id bigint not null,
  user_id uuid not null,
  target_id uuid not null,
  rel_type text not null,
  status text not null default 'pending'::text,
  created_at timestamp with time zone not null default now(),
  responded_at timestamp with time zone
);

-- TABLE user_sessions
create table if not exists public.user_sessions (
  id bigint not null,
  user_id uuid not null,
  session_id text not null,
  device_identifier text default ''::text,
  is_active boolean not null default true,
  last_seen timestamp with time zone not null default now(),
  created_at timestamp with time zone not null default now(),
  revoked_at timestamp with time zone
);

-- TABLE voting_campaigns
create table if not exists public.voting_campaigns (
  id bigint not null,
  title text not null,
  description text not null default ''::text,
  eligibility_note text not null default ''::text,
  rules_note text not null default ''::text,
  starts_at timestamp with time zone not null,
  ends_at timestamp with time zone not null,
  status text not null default 'upcoming'::text,
  results_public boolean not null default false,
  votes_per_user integer not null default 1,
  created_by uuid,
  created_at timestamp with time zone not null default now(),
  updated_at timestamp with time zone not null default now(),
  slug text
);

-- TABLE voting_candidates
create table if not exists public.voting_candidates (
  id bigint not null,
  campaign_id bigint not null,
  name text not null,
  image_url text not null default ''::text,
  statement text not null default ''::text,
  sort_order integer not null default 0,
  created_at timestamp with time zone not null default now()
);

-- TABLE voting_options
create table if not exists public.voting_options (
  id bigint not null,
  poll_id bigint not null,
  text text not null,
  sort_order integer not null default 0
);

-- TABLE voting_polls
create table if not exists public.voting_polls (
  id bigint not null,
  creator_id uuid not null,
  question text not null,
  status text not null default 'pending'::text,
  closing_date timestamp with time zone,
  is_featured boolean not null default false,
  approved_by uuid,
  approved_at timestamp with time zone,
  created_at timestamp with time zone not null default now()
);

-- TABLE voting_responses
create table if not exists public.voting_responses (
  id bigint not null,
  poll_id bigint not null,
  option_id bigint not null,
  user_id uuid not null,
  voted_at timestamp with time zone not null default now()
);

-- TABLE wallet_pins
create table if not exists public.wallet_pins (
  user_id uuid not null,
  pin_hash text not null,
  failed_attempts integer not null default 0,
  locked_until timestamp with time zone,
  last_failed_at timestamp with time zone,
  created_at timestamp with time zone not null default now(),
  updated_at timestamp with time zone not null default now()
);

-- TABLE worldbank_loans
create table if not exists public.worldbank_loans (
  id bigint not null,
  user_id uuid not null,
  principal integer not null,
  interest_pct integer not null default 10,
  interest_sc integer not null default 0,
  due_at timestamp with time zone not null,
  status text not null default 'active'::text,
  client_request_id uuid not null,
  created_at timestamp with time zone not null default now(),
  repaid_at timestamp with time zone
);

-- ===== CONSTRAINTS =====

-- achievements · achievements_key_key
-- UNIQUE (key)
-- achievements · achievements_pkey
-- PRIMARY KEY (id)
-- admin_audit_log · admin_audit_log_admin_id_fkey
-- FOREIGN KEY (admin_id) REFERENCES auth.users(id) ON DELETE SET NULL
-- admin_audit_log · admin_audit_log_pkey
-- PRIMARY KEY (id)
-- admin_audit_log · admin_audit_log_user_id_fkey
-- FOREIGN KEY (user_id) REFERENCES auth.users(id) ON DELETE CASCADE
-- anonymous_combat_events · anonymous_combat_events_actor_id_fkey
-- FOREIGN KEY (actor_id) REFERENCES auth.users(id) ON DELETE CASCADE
-- anonymous_combat_events · anonymous_combat_events_group_id_fkey
-- FOREIGN KEY (group_id) REFERENCES study_groups(id) ON DELETE CASCADE
-- anonymous_combat_events · anonymous_combat_events_pkey
-- PRIMARY KEY (id)
-- anonymous_combat_events · anonymous_combat_events_target_id_fkey
-- FOREIGN KEY (target_id) REFERENCES auth.users(id) ON DELETE CASCADE
-- anonymous_duels · anonymous_duels_a_id_fkey
-- FOREIGN KEY (a_id) REFERENCES auth.users(id) ON DELETE CASCADE
-- anonymous_duels · anonymous_duels_a_move_check
-- CHECK ((a_move = ANY (ARRAY[''rock''::text, ''paper''::text, ''scissors''::text])))
-- anonymous_duels · anonymous_duels_b_id_fkey
-- FOREIGN KEY (b_id) REFERENCES auth.users(id) ON DELETE CASCADE
-- anonymous_duels · anonymous_duels_b_move_check
-- CHECK ((b_move = ANY (ARRAY[''rock''::text, ''paper''::text, ''scissors''::text])))
-- anonymous_duels · anonymous_duels_distinct
-- CHECK ((a_id <> b_id))
-- anonymous_duels · anonymous_duels_event_id_fkey
-- FOREIGN KEY (event_id) REFERENCES anonymous_room_events(id) ON DELETE CASCADE
-- anonymous_duels · anonymous_duels_event_id_key
-- UNIQUE (event_id)
-- anonymous_duels · anonymous_duels_group_id_fkey
-- FOREIGN KEY (group_id) REFERENCES study_groups(id) ON DELETE CASCADE
-- anonymous_duels · anonymous_duels_pkey
-- PRIMARY KEY (id)
-- anonymous_duels · anonymous_duels_status_check
-- CHECK ((status = ANY (ARRAY[''open''::text, ''done''::text, ''expired''::text])))
-- anonymous_duels · anonymous_duels_winner_id_fkey
-- FOREIGN KEY (winner_id) REFERENCES auth.users(id) ON DELETE SET NULL
-- anonymous_encoded_messages · anonymous_encoded_messages_pkey
-- PRIMARY KEY (post_id)
-- anonymous_encoded_messages · anonymous_encoded_messages_post_id_fkey
-- FOREIGN KEY (post_id) REFERENCES community_posts(id) ON DELETE CASCADE
-- anonymous_encoded_messages · anonymous_encoded_messages_recipient_user_id_fkey
-- FOREIGN KEY (recipient_user_id) REFERENCES auth.users(id) ON DELETE CASCADE
-- anonymous_encoded_messages · anonymous_encoded_messages_revealed_by_fkey
-- FOREIGN KEY (revealed_by) REFERENCES auth.users(id) ON DELETE CASCADE
-- anonymous_event_reactions · anonymous_event_reactions_event_id_fkey
-- FOREIGN KEY (event_id) REFERENCES anonymous_room_events(id) ON DELETE CASCADE
-- anonymous_event_reactions · anonymous_event_reactions_pkey
-- PRIMARY KEY (event_id, user_id, emoji)
-- anonymous_event_reactions · anonymous_event_reactions_user_id_fkey
-- FOREIGN KEY (user_id) REFERENCES auth.users(id) ON DELETE CASCADE
-- anonymous_fights · anonymous_fights_a_id_fkey
-- FOREIGN KEY (a_id) REFERENCES auth.users(id) ON DELETE CASCADE
-- anonymous_fights · anonymous_fights_b_id_fkey
-- FOREIGN KEY (b_id) REFERENCES auth.users(id) ON DELETE CASCADE
-- anonymous_fights · anonymous_fights_group_id_fkey
-- FOREIGN KEY (group_id) REFERENCES study_groups(id) ON DELETE CASCADE
-- anonymous_fights · anonymous_fights_pkey
-- PRIMARY KEY (id)
-- anonymous_membership_gifts · anonymous_membership_gifts_amount_check
-- CHECK ((amount >= 0))
-- anonymous_membership_gifts · anonymous_membership_gifts_buyer_id_fkey
-- FOREIGN KEY (buyer_id) REFERENCES auth.users(id) ON DELETE CASCADE
-- anonymous_membership_gifts · anonymous_membership_gifts_code_key
-- UNIQUE (code)
-- anonymous_membership_gifts · anonymous_membership_gifts_group_id_fkey
-- FOREIGN KEY (group_id) REFERENCES study_groups(id) ON DELETE CASCADE
-- anonymous_membership_gifts · anonymous_membership_gifts_pkey
-- PRIMARY KEY (id)
-- anonymous_membership_gifts · anonymous_membership_gifts_status_check
-- CHECK ((status = ANY (ARRAY[''unclaimed''::text, ''claimed''::text, ''expired''::text])))
-- anonymous_memberships · anonymous_memberships_amount_check
-- CHECK ((amount >= 0))
-- anonymous_memberships · anonymous_memberships_group_id_fkey
-- FOREIGN KEY (group_id) REFERENCES study_groups(id) ON DELETE CASCADE
-- anonymous_memberships · anonymous_memberships_group_id_user_id_key
-- UNIQUE (group_id, user_id)
-- anonymous_memberships · anonymous_memberships_pkey
-- PRIMARY KEY (id)
-- anonymous_memberships · anonymous_memberships_reference_key
-- UNIQUE (reference)
-- anonymous_memberships · anonymous_memberships_status_check
-- CHECK ((status = ANY (ARRAY[''active''::text, ''revoked''::text])))
-- anonymous_memberships · anonymous_memberships_tier_check
-- CHECK ((tier = ANY (ARRAY[''free''::text, ''paid''::text, ''gift''::text])))
-- anonymous_memberships · anonymous_memberships_user_id_fkey
-- FOREIGN KEY (user_id) REFERENCES auth.users(id) ON DELETE CASCADE
-- anonymous_message_meta · anonymous_message_meta_pkey
-- PRIMARY KEY (post_id)
-- anonymous_message_meta · anonymous_message_meta_post_id_fkey
-- FOREIGN KEY (post_id) REFERENCES community_posts(id) ON DELETE CASCADE
-- anonymous_presence · anonymous_presence_group_id_fkey
-- FOREIGN KEY (group_id) REFERENCES study_groups(id) ON DELETE CASCADE
-- anonymous_presence · anonymous_presence_pkey
-- PRIMARY KEY (group_id, user_id, session_id)
-- anonymous_presence · anonymous_presence_user_id_fkey
-- FOREIGN KEY (user_id) REFERENCES auth.users(id) ON DELETE CASCADE
-- anonymous_room_events · anonymous_room_events_actor_id_fkey
-- FOREIGN KEY (actor_id) REFERENCES auth.users(id) ON DELETE CASCADE
-- anonymous_room_events · anonymous_room_events_group_id_fkey
-- FOREIGN KEY (group_id) REFERENCES study_groups(id) ON DELETE CASCADE
-- anonymous_room_events · anonymous_room_events_kind_check
-- CHECK ((kind = ANY (ARRAY[''action''::text, ''challenge''::text, ''fight''::text, ''duel''::text, ''announce''::text])))
-- anonymous_room_events · anonymous_room_events_pkey
-- PRIMARY KEY (id)
-- anonymous_room_events · anonymous_room_events_post_id_fkey
-- FOREIGN KEY (post_id) REFERENCES community_posts(id) ON DELETE CASCADE
-- anonymous_room_events · anonymous_room_events_status_check
-- CHECK ((status = ANY (ARRAY[''open''::text, ''pending''::text, ''accepted''::text, ''declined''::text])))
-- anonymous_room_events · anonymous_room_events_target_id_fkey
-- FOREIGN KEY (target_id) REFERENCES auth.users(id) ON DELETE CASCADE
-- anonymous_room_identities · anonymous_room_identities_alias_check
-- CHECK (((alias >= 1) AND (alias <= 9999)))
-- anonymous_room_identities · anonymous_room_identities_group_id_alias_key
-- UNIQUE (group_id, alias)
-- anonymous_room_identities · anonymous_room_identities_group_id_fkey
-- FOREIGN KEY (group_id) REFERENCES study_groups(id) ON DELETE CASCADE
-- anonymous_room_identities · anonymous_room_identities_pkey
-- PRIMARY KEY (group_id, user_id)
-- anonymous_room_identities · anonymous_room_identities_user_id_fkey
-- FOREIGN KEY (user_id) REFERENCES auth.users(id) ON DELETE CASCADE
-- anonymous_room_member_prefs · anonymous_room_member_prefs_owner_id_fkey
-- FOREIGN KEY (owner_id) REFERENCES auth.users(id) ON DELETE CASCADE
-- anonymous_room_member_prefs · anonymous_room_member_prefs_pkey
-- PRIMARY KEY (owner_id)
-- anonymous_social_actions · anonymous_social_actions_actor_id_fkey
-- FOREIGN KEY (actor_id) REFERENCES auth.users(id) ON DELETE CASCADE
-- anonymous_social_actions · anonymous_social_actions_pkey
-- PRIMARY KEY (id)
-- anonymous_social_actions · anonymous_social_actions_post_id_actor_id_action_key
-- UNIQUE (post_id, actor_id, action)
-- anonymous_social_actions · anonymous_social_actions_post_id_fkey
-- FOREIGN KEY (post_id) REFERENCES community_posts(id) ON DELETE CASCADE
-- anonymous_social_prefs · anonymous_social_prefs_owner_id_fkey
-- FOREIGN KEY (owner_id) REFERENCES auth.users(id) ON DELETE CASCADE
-- anonymous_social_prefs · anonymous_social_prefs_peer_id_fkey
-- FOREIGN KEY (peer_id) REFERENCES auth.users(id) ON DELETE CASCADE
-- anonymous_social_prefs · anonymous_social_prefs_pkey
-- PRIMARY KEY (owner_id, peer_id)
-- anonymous_spectators · anonymous_spectators_amount_check
-- CHECK ((amount >= 0))
-- anonymous_spectators · anonymous_spectators_group_id_fkey
-- FOREIGN KEY (group_id) REFERENCES study_groups(id) ON DELETE CASCADE
-- anonymous_spectators · anonymous_spectators_group_id_user_id_key
-- UNIQUE (group_id, user_id)
-- anonymous_spectators · anonymous_spectators_pkey
-- PRIMARY KEY (id)
-- anonymous_spectators · anonymous_spectators_reference_key
-- UNIQUE (reference)
-- anonymous_spectators · anonymous_spectators_status_check
-- CHECK ((status = ANY (ARRAY[''active''::text, ''revoked''::text])))
-- anonymous_spectators · anonymous_spectators_tier_check
-- CHECK ((tier = ANY (ARRAY[''free''::text, ''paid''::text])))
-- anonymous_spectators · anonymous_spectators_user_id_fkey
-- FOREIGN KEY (user_id) REFERENCES auth.users(id) ON DELETE CASCADE
-- app_settings · app_settings_pkey
-- PRIMARY KEY (key)
-- arena_invites · arena_invites_from_user_fkey
-- FOREIGN KEY (from_user) REFERENCES auth.users(id) ON DELETE CASCADE
-- arena_invites · arena_invites_match_id_fkey
-- FOREIGN KEY (match_id) REFERENCES competitive_matches(id) ON DELETE SET NULL
-- arena_invites · arena_invites_no_self
-- CHECK ((from_user <> to_user))
-- arena_invites · arena_invites_pkey
-- PRIMARY KEY (id)
-- arena_invites · arena_invites_status_check
-- CHECK ((status = ANY (ARRAY[''pending''::text, ''accepted''::text, ''declined''::text, ''cancelled''::text, ''expired''::text])))
-- arena_invites · arena_invites_to_user_fkey
-- FOREIGN KEY (to_user) REFERENCES auth.users(id) ON DELETE CASCADE
-- arena_match_events · arena_match_events_match_id_fkey
-- FOREIGN KEY (match_id) REFERENCES competitive_matches(id) ON DELETE CASCADE
-- arena_match_events · arena_match_events_pkey
-- PRIMARY KEY (id)
-- arena_presence · arena_presence_pkey
-- PRIMARY KEY (user_id)
-- arena_presence · arena_presence_user_id_fkey
-- FOREIGN KEY (user_id) REFERENCES auth.users(id) ON DELETE CASCADE
-- arena_queue · arena_queue_format_check
-- CHECK ((format = ''blitz''::text))
-- arena_queue · arena_queue_mode_check
-- CHECK ((mode = ''duel''::text))
-- arena_queue · arena_queue_pkey
-- PRIMARY KEY (user_id)
-- arena_queue · arena_queue_stake_check
-- CHECK ((stake = ANY (ARRAY[1, 2, 5, 10, 20])))
-- arena_queue · arena_queue_user_id_fkey
-- FOREIGN KEY (user_id) REFERENCES auth.users(id) ON DELETE CASCADE
-- blitz_duel_questions · blitz_duel_questions_correct_answer_check
-- CHECK ((correct_answer = ANY (ARRAY[''A''::text, ''B''::text, ''C''::text, ''D''::text])))
-- blitz_duel_questions · blitz_duel_questions_options_complete
-- CHECK (((options ? ''A''::text) AND (options ? ''B''::text) AND (options ? ''C''::text) AND (options ? ''D''::text) AND (length(COALESCE((options ->> ''A''::text), ''''::text)) > 0) AND (length(COALESCE((options ->> ''B''::text), ''''::text)) > 0) AND (length(COALESCE((options ->> ''C''::text), ''''::text)) > 0) AND (length(COALESCE((options ->> ''D''::text), ''''::text)) > 0)))
-- blitz_duel_questions · blitz_duel_questions_options_object
-- CHECK ((jsonb_typeof(options) = ''object''::text))
-- blitz_duel_questions · blitz_duel_questions_pkey
-- PRIMARY KEY (id)
-- blitz_duel_questions · blitz_duel_questions_text_present
-- CHECK ((length(TRIM(BOTH FROM question_text)) >= 8))
-- blitz_duel_rate_limits · blitz_duel_rate_limits_pkey
-- PRIMARY KEY (user_id, action, window_start)
-- blitz_duels · blitz_duels_correct_count_check
-- CHECK ((correct_count >= 0))
-- blitz_duels · blitz_duels_current_index_check
-- CHECK ((current_index >= 0))
-- blitz_duels · blitz_duels_index_bounds
-- CHECK ((current_index <= question_count))
-- blitz_duels · blitz_duels_pace_seconds_check
-- CHECK (((pace_seconds >= 3) AND (pace_seconds <= 12)))
-- blitz_duels · blitz_duels_payout_sc_check
-- CHECK ((payout_sc > 0))
-- blitz_duels · blitz_duels_pkey
-- PRIMARY KEY (id)
-- blitz_duels · blitz_duels_question_count_check
-- CHECK ((question_count > 0))
-- blitz_duels · blitz_duels_score_check
-- CHECK ((score >= 0))
-- blitz_duels · blitz_duels_skip_count_check
-- CHECK ((skip_count >= 0))
-- blitz_duels · blitz_duels_stake_sc_check
-- CHECK ((stake_sc > 0))
-- blitz_duels · blitz_duels_status_check
-- CHECK ((status = ANY (ARRAY[''active''::text, ''completed''::text])))
-- blitz_duels · blitz_duels_user_id_fkey
-- FOREIGN KEY (user_id) REFERENCES auth.users(id) ON DELETE CASCADE
-- blitz_duels · blitz_duels_window
-- CHECK ((ends_at > starts_at))
-- blitz_duels · blitz_duels_wrong_count_check
-- CHECK ((wrong_count >= 0))
-- campaign_totals · campaign_totals_campaign_id_fkey
-- FOREIGN KEY (campaign_id) REFERENCES voting_campaigns(id) ON DELETE CASCADE
-- campaign_totals · campaign_totals_candidate_id_fkey
-- FOREIGN KEY (candidate_id) REFERENCES voting_candidates(id) ON DELETE CASCADE
-- campaign_totals · campaign_totals_pkey
-- PRIMARY KEY (candidate_id)
-- campaign_vote_audit · campaign_vote_audit_action_check
-- CHECK ((action = ANY (ARRAY[''void''::text, ''restore''::text])))
-- campaign_vote_audit · campaign_vote_audit_admin_id_fkey
-- FOREIGN KEY (admin_id) REFERENCES auth.users(id) ON DELETE SET NULL
-- campaign_vote_audit · campaign_vote_audit_campaign_id_fkey
-- FOREIGN KEY (campaign_id) REFERENCES voting_campaigns(id) ON DELETE CASCADE
-- campaign_vote_audit · campaign_vote_audit_candidate_id_fkey
-- FOREIGN KEY (candidate_id) REFERENCES voting_candidates(id) ON DELETE SET NULL
-- campaign_vote_audit · campaign_vote_audit_pkey
-- PRIMARY KEY (id)
-- campaign_vote_audit · campaign_vote_audit_vote_id_fkey
-- FOREIGN KEY (vote_id) REFERENCES campaign_votes(id) ON DELETE SET NULL
-- campaign_votes · campaign_votes_campaign_id_fkey
-- FOREIGN KEY (campaign_id) REFERENCES voting_campaigns(id) ON DELETE CASCADE
-- campaign_votes · campaign_votes_candidate_id_fkey
-- FOREIGN KEY (candidate_id) REFERENCES voting_candidates(id) ON DELETE CASCADE
-- campaign_votes · campaign_votes_one_per_user_per_campaign
-- UNIQUE (campaign_id, user_id)
-- campaign_votes · campaign_votes_pkey
-- PRIMARY KEY (id)
-- campaign_votes · campaign_votes_request_id_key
-- UNIQUE (client_request_id)
-- campaign_votes · campaign_votes_user_id_fkey
-- FOREIGN KEY (user_id) REFERENCES auth.users(id) ON DELETE CASCADE
-- challenge_completions · challenge_completions_challenge_key_fkey
-- FOREIGN KEY (challenge_key) REFERENCES challenges(key) ON DELETE CASCADE
-- challenge_completions · challenge_completions_pkey
-- PRIMARY KEY (id)
-- challenge_completions · challenge_completions_user_id_fkey
-- FOREIGN KEY (user_id) REFERENCES auth.users(id) ON DELETE CASCADE
-- challenges · challenges_key_key
-- UNIQUE (key)
-- challenges · challenges_metric_check
-- CHECK ((metric = ANY (ARRAY[''correct_answers''::text, ''duel_wins''::text, ''quiz_rounds''::text, ''streak_days''::text])))
-- challenges · challenges_pkey
-- PRIMARY KEY (id)
-- community_comment_likes · community_comment_likes_comment_id_fkey
-- FOREIGN KEY (comment_id) REFERENCES community_comments(id) ON DELETE CASCADE
-- community_comment_likes · community_comment_likes_pkey
-- PRIMARY KEY (comment_id, user_id)
-- community_comment_likes · community_comment_likes_user_id_fkey
-- FOREIGN KEY (user_id) REFERENCES auth.users(id) ON DELETE CASCADE
-- community_comments · community_comments_author_id_fkey
-- FOREIGN KEY (author_id) REFERENCES auth.users(id) ON DELETE CASCADE
-- community_comments · community_comments_content_check
-- CHECK ((char_length(TRIM(BOTH FROM content)) > 0))
-- community_comments · community_comments_parent_comment_id_fkey
-- FOREIGN KEY (parent_comment_id) REFERENCES community_comments(id) ON DELETE CASCADE
-- community_comments · community_comments_pkey
-- PRIMARY KEY (id)
-- community_comments · community_comments_post_id_fkey
-- FOREIGN KEY (post_id) REFERENCES community_posts(id) ON DELETE CASCADE
-- community_notice_acks · community_notice_acks_pkey
-- PRIMARY KEY (user_id, notice_key)
-- community_notice_acks · community_notice_acks_user_id_fkey
-- FOREIGN KEY (user_id) REFERENCES auth.users(id) ON DELETE CASCADE
-- community_post_likes · community_post_likes_pkey
-- PRIMARY KEY (post_id, user_id)
-- community_post_likes · community_post_likes_post_id_fkey
-- FOREIGN KEY (post_id) REFERENCES community_posts(id) ON DELETE CASCADE
-- community_post_likes · community_post_likes_user_id_fkey
-- FOREIGN KEY (user_id) REFERENCES auth.users(id) ON DELETE CASCADE
-- community_post_reactions · community_post_reactions_pkey
-- PRIMARY KEY (post_id, user_id, emoji)
-- community_post_reactions · community_post_reactions_post_id_fkey
-- FOREIGN KEY (post_id) REFERENCES community_posts(id) ON DELETE CASCADE
-- community_post_reactions · community_post_reactions_user_id_fkey
-- FOREIGN KEY (user_id) REFERENCES auth.users(id) ON DELETE CASCADE
-- community_post_shares · community_post_shares_pkey
-- PRIMARY KEY (id)
-- community_post_shares · community_post_shares_post_id_fkey
-- FOREIGN KEY (post_id) REFERENCES community_posts(id) ON DELETE CASCADE
-- community_post_shares · community_post_shares_user_id_fkey
-- FOREIGN KEY (user_id) REFERENCES auth.users(id) ON DELETE SET NULL
-- community_post_votes · community_post_votes_pkey
-- PRIMARY KEY (post_id, user_id)
-- community_post_votes · community_post_votes_post_id_fkey
-- FOREIGN KEY (post_id) REFERENCES community_posts(id) ON DELETE CASCADE
-- community_post_votes · community_post_votes_user_id_fkey
-- FOREIGN KEY (user_id) REFERENCES auth.users(id) ON DELETE CASCADE
-- community_post_votes · community_post_votes_value_check
-- CHECK ((value = ANY (ARRAY[''-1''::integer, 1])))
-- community_posts · community_posts_author_id_fkey
-- FOREIGN KEY (author_id) REFERENCES auth.users(id) ON DELETE CASCADE
-- community_posts · community_posts_group_id_fkey
-- FOREIGN KEY (group_id) REFERENCES study_groups(id) ON DELETE SET NULL
-- community_posts · community_posts_last_interaction_by_fkey
-- FOREIGN KEY (last_interaction_by) REFERENCES auth.users(id) ON DELETE SET NULL
-- community_posts · community_posts_pkey
-- PRIMARY KEY (id)
-- community_posts · community_posts_reply_to_post_id_fkey
-- FOREIGN KEY (reply_to_post_id) REFERENCES community_posts(id) ON DELETE SET NULL
-- community_posts · community_posts_section_check
-- CHECK ((section = ANY (ARRAY[''general''::text, ''clinical''::text, ''study-groups''::text, ''exams''::text, ''clinical-experience''::text, ''pharmacology''::text, ''adult-health''::text, ''maternal-child''::text, ''mental-health''::text, ''school''::text])))
-- community_reports · community_reports_check
-- CHECK (((post_id IS NOT NULL) OR (comment_id IS NOT NULL)))
-- community_reports · community_reports_comment_id_fkey
-- FOREIGN KEY (comment_id) REFERENCES community_comments(id) ON DELETE CASCADE
-- community_reports · community_reports_pkey
-- PRIMARY KEY (id)
-- community_reports · community_reports_post_id_fkey
-- FOREIGN KEY (post_id) REFERENCES community_posts(id) ON DELETE CASCADE
-- community_reports · community_reports_reporter_id_fkey
-- FOREIGN KEY (reporter_id) REFERENCES auth.users(id) ON DELETE CASCADE
-- community_reports · community_reports_status_check
-- CHECK ((status = ANY (ARRAY[''pending''::text, ''reviewed''::text, ''resolved''::text, ''dismissed''::text])))
-- competitive_match_answers · competitive_match_answers_match_id_fkey
-- FOREIGN KEY (match_id) REFERENCES competitive_matches(id) ON DELETE CASCADE
-- competitive_match_answers · competitive_match_answers_pkey
-- PRIMARY KEY (match_id, player_id, question_index)
-- competitive_match_answers · competitive_match_answers_question_index_check
-- CHECK ((question_index >= 0))
-- competitive_matches · competitive_matches_creator_id_fkey
-- FOREIGN KEY (creator_id) REFERENCES auth.users(id) ON DELETE CASCADE
-- competitive_matches · competitive_matches_format_check
-- CHECK ((format = ANY (ARRAY[''sudden_death''::text, ''blitz''::text])))
-- competitive_matches · competitive_matches_framework_check
-- CHECK ((framework = ''NMCN''::text))
-- competitive_matches · competitive_matches_match_type_check
-- CHECK ((match_type = ANY (ARRAY[''duel''::text, ''triple''::text])))
-- competitive_matches · competitive_matches_opponent_bot_check
-- CHECK (((opponent_bot IS NULL) OR (opponent_bot = ANY (ARRAY[''house''::text, ''apollo''::text, ''zainab''::text]))))
-- competitive_matches · competitive_matches_opponent_id_fkey
-- FOREIGN KEY (opponent_id) REFERENCES auth.users(id) ON DELETE CASCADE
-- competitive_matches · competitive_matches_pkey
-- PRIMARY KEY (id)
-- competitive_matches · competitive_matches_stake_check
-- CHECK (((stake > 0) OR ((stake = 0) AND (format = ''blitz''::text))))
-- competitive_matches · competitive_matches_status_check
-- CHECK ((status = ANY (ARRAY[''waiting''::text, ''ready''::text, ''active''::text, ''completed''::text, ''abandoned''::text])))
-- competitive_stats · competitive_stats_pkey
-- PRIMARY KEY (user_id)
-- competitive_stats · competitive_stats_risk_tier_check
-- CHECK ((risk_tier = ANY (ARRAY[''safe''::text, ''caution''::text, ''limited''::text, ''frozen''::text])))
-- competitive_stats · competitive_stats_user_id_fkey
-- FOREIGN KEY (user_id) REFERENCES auth.users(id) ON DELETE CASCADE
-- conversion_events · conversion_events_pkey
-- PRIMARY KEY (id)
-- conversion_events · conversion_events_user_id_fkey
-- FOREIGN KEY (user_id) REFERENCES auth.users(id) ON DELETE CASCADE
-- custom_flashcards · custom_flashcards_difficulty_check
-- CHECK ((difficulty = ANY (ARRAY[''Easy''::text, ''Medium''::text, ''Moderate''::text, ''Hard''::text, ''Expert''::text, ''Master''::text, ''Extreme''::text])))
-- custom_flashcards · custom_flashcards_pkey
-- PRIMARY KEY (id)
-- custom_flashcards · custom_flashcards_user_id_fkey
-- FOREIGN KEY (user_id) REFERENCES auth.users(id) ON DELETE CASCADE
-- daily_challenge · daily_challenge_pkey
-- PRIMARY KEY (id)
-- daily_challenge · daily_challenge_unique
-- UNIQUE (user_id, challenge_date)
-- daily_challenge · daily_challenge_user_id_fkey
-- FOREIGN KEY (user_id) REFERENCES auth.users(id) ON DELETE CASCADE
-- difficulty_progress · difficulty_progress_pkey
-- PRIMARY KEY (id)
-- difficulty_progress · difficulty_progress_unique
-- UNIQUE (user_id, course_key, difficulty)
-- difficulty_progress · difficulty_progress_user_id_fkey
-- FOREIGN KEY (user_id) REFERENCES auth.users(id) ON DELETE CASCADE
-- duel_challenges · duel_challenges_challenger_id_fkey
-- FOREIGN KEY (challenger_id) REFERENCES auth.users(id) ON DELETE CASCADE
-- duel_challenges · duel_challenges_pkey
-- PRIMARY KEY (id)
-- duel_challenges · duel_challenges_status_check
-- CHECK ((status = ANY (ARRAY[''pending''::text, ''accepted''::text, ''declined''::text, ''expired''::text])))
-- duel_challenges · duel_challenges_target_id_fkey
-- FOREIGN KEY (target_id) REFERENCES auth.users(id) ON DELETE CASCADE
-- duel_reactions · duel_reactions_emoji_check
-- CHECK ((emoji = ANY (ARRAY[''👍''::text, ''👎''::text, ''😤''::text, ''🔥''::text, ''🙌''::text, ''🤝''::text])))
-- duel_reactions · duel_reactions_from_user_id_fkey
-- FOREIGN KEY (from_user_id) REFERENCES auth.users(id) ON DELETE CASCADE
-- duel_reactions · duel_reactions_pkey
-- PRIMARY KEY (id)
-- duel_reactions · duel_reactions_round_id_fkey
-- FOREIGN KEY (round_id) REFERENCES duel_rounds(id) ON DELETE CASCADE
-- duel_responses · duel_responses_pkey
-- PRIMARY KEY (id)
-- duel_responses · duel_responses_round_id_fkey
-- FOREIGN KEY (round_id) REFERENCES duel_rounds(id) ON DELETE CASCADE
-- duel_responses · duel_responses_round_id_user_id_round_index_key
-- UNIQUE (round_id, user_id, round_index)
-- duel_responses · duel_responses_user_id_fkey
-- FOREIGN KEY (user_id) REFERENCES auth.users(id) ON DELETE CASCADE
-- duel_rounds · duel_rounds_opponent_a_fkey
-- FOREIGN KEY (opponent_a) REFERENCES auth.users(id) ON DELETE CASCADE
-- duel_rounds · duel_rounds_opponent_b_fkey
-- FOREIGN KEY (opponent_b) REFERENCES auth.users(id) ON DELETE CASCADE
-- duel_rounds · duel_rounds_pkey
-- PRIMARY KEY (id)
-- duel_rounds · duel_rounds_status_check
-- CHECK ((status = ANY (ARRAY[''open''::text, ''completed''::text])))
-- duel_rounds · duel_rounds_winner_fkey
-- FOREIGN KEY (winner) REFERENCES auth.users(id) ON DELETE SET NULL
-- duel_waiting · duel_waiting_format_check
-- CHECK ((format = ANY (ARRAY[''sudden_death''::text, ''blitz''::text])))
-- duel_waiting · duel_waiting_pkey
-- PRIMARY KEY (id)
-- duel_waiting · duel_waiting_user_id_fkey
-- FOREIGN KEY (user_id) REFERENCES auth.users(id) ON DELETE CASCADE
-- duel_waiting · duel_waiting_user_key
-- UNIQUE (user_id)
-- duels · duels_opponent_id_fkey
-- FOREIGN KEY (opponent_id) REFERENCES auth.users(id) ON DELETE SET NULL
-- duels · duels_pkey
-- PRIMARY KEY (id)
-- duels · duels_user_id_fkey
-- FOREIGN KEY (user_id) REFERENCES auth.users(id) ON DELETE CASCADE
-- exams · exams_pkey
-- PRIMARY KEY (id)
-- exams · exams_user_id_fkey
-- FOREIGN KEY (user_id) REFERENCES profiles(id) ON DELETE CASCADE
-- feedback_submissions · feedback_submissions_pkey
-- PRIMARY KEY (id)
-- feedback_submissions · feedback_submissions_status_check
-- CHECK ((status = ANY (ARRAY[''open''::text, ''reviewing''::text, ''resolved''::text, ''ignored''::text])))
-- feedback_submissions · feedback_submissions_type_check
-- CHECK ((type = ANY (ARRAY[''app_review''::text, ''feature_suggestion''::text, ''quiz_feedback''::text, ''marketplace_feedback''::text, ''community_feedback''::text, ''other''::text])))
-- feedback_submissions · feedback_submissions_user_id_fkey
-- FOREIGN KEY (user_id) REFERENCES auth.users(id) ON DELETE SET NULL
-- generated_questions · generated_questions_pkey
-- PRIMARY KEY (id)
-- generated_questions · generated_questions_user_id_fkey
-- FOREIGN KEY (user_id) REFERENCES auth.users(id) ON DELETE CASCADE
-- learning_analytics · learning_analytics_pkey
-- PRIMARY KEY (user_id)
-- learning_analytics · learning_analytics_user_id_fkey
-- FOREIGN KEY (user_id) REFERENCES profiles(id) ON DELETE CASCADE
-- lecture_audit_log · lecture_audit_action_check
-- CHECK (((char_length(action) >= 3) AND (char_length(action) <= 60)))
-- lecture_audit_log · lecture_audit_log_actor_id_fkey
-- FOREIGN KEY (actor_id) REFERENCES auth.users(id) ON DELETE SET NULL
-- lecture_audit_log · lecture_audit_log_classroom_id_fkey
-- FOREIGN KEY (classroom_id) REFERENCES lecture_classrooms(id) ON DELETE CASCADE
-- lecture_audit_log · lecture_audit_log_pkey
-- PRIMARY KEY (id)
-- lecture_audit_log · lecture_audit_log_target_id_fkey
-- FOREIGN KEY (target_id) REFERENCES auth.users(id) ON DELETE SET NULL
-- lecture_cant_hear · lecture_cant_hear_pkey
-- PRIMARY KEY (session_id, user_id)
-- lecture_cant_hear · lecture_cant_hear_session_id_fkey
-- FOREIGN KEY (session_id) REFERENCES lecture_sessions(id) ON DELETE CASCADE
-- lecture_cant_hear · lecture_cant_hear_user_id_fkey
-- FOREIGN KEY (user_id) REFERENCES auth.users(id) ON DELETE CASCADE
-- lecture_classroom_invites · lecture_classroom_invites_bundle_id_fkey
-- FOREIGN KEY (bundle_id) REFERENCES lecture_seat_bundles(id) ON DELETE SET NULL
-- lecture_classroom_invites · lecture_classroom_invites_classroom_id_fkey
-- FOREIGN KEY (classroom_id) REFERENCES lecture_classrooms(id) ON DELETE CASCADE
-- lecture_classroom_invites · lecture_classroom_invites_code_key
-- UNIQUE (code)
-- lecture_classroom_invites · lecture_classroom_invites_created_by_fkey
-- FOREIGN KEY (created_by) REFERENCES auth.users(id) ON DELETE CASCADE
-- lecture_classroom_invites · lecture_classroom_invites_kind_check
-- CHECK ((kind = ANY (ARRAY[''bundle_link''::text, ''open''::text])))
-- lecture_classroom_invites · lecture_classroom_invites_max_uses_check
-- CHECK (((max_uses IS NULL) OR ((max_uses >= 1) AND (max_uses <= 50))))
-- lecture_classroom_invites · lecture_classroom_invites_pkey
-- PRIMARY KEY (id)
-- lecture_classroom_invites · lecture_classroom_invites_used_count_check
-- CHECK ((used_count >= 0))
-- lecture_classroom_invites · lecture_invites_used_within_max
-- CHECK (((max_uses IS NULL) OR (used_count <= max_uses)))
-- lecture_classroom_members · lecture_classroom_members_blocked_reason_check
-- CHECK ((blocked_reason = ANY (ARRAY[''blocked''::text, ''away_expired''::text])))
-- lecture_classroom_members · lecture_classroom_members_classroom_id_fkey
-- FOREIGN KEY (classroom_id) REFERENCES lecture_classrooms(id) ON DELETE CASCADE
-- lecture_classroom_members · lecture_classroom_members_pkey
-- PRIMARY KEY (id)
-- lecture_classroom_members · lecture_classroom_members_role_check
-- CHECK ((role = ANY (ARRAY[''owner''::text, ''member''::text])))
-- lecture_classroom_members · lecture_classroom_members_status_check
-- CHECK ((status = ANY (ARRAY[''active''::text, ''removed''::text, ''blocked''::text])))
-- lecture_classroom_members · lecture_classroom_members_unique
-- UNIQUE (classroom_id, user_id)
-- lecture_classroom_members · lecture_classroom_members_user_id_fkey
-- FOREIGN KEY (user_id) REFERENCES auth.users(id) ON DELETE CASCADE
-- lecture_classrooms · lecture_classrooms_description_check
-- CHECK (((description IS NULL) OR (char_length(TRIM(BOTH FROM description)) <= 800)))
-- lecture_classrooms · lecture_classrooms_owner_id_fkey
-- FOREIGN KEY (owner_id) REFERENCES auth.users(id) ON DELETE CASCADE
-- lecture_classrooms · lecture_classrooms_pkey
-- PRIMARY KEY (id)
-- lecture_classrooms · lecture_classrooms_replay_window_days_check
-- CHECK (((replay_window_days >= 1) AND (replay_window_days <= 90)))
-- lecture_classrooms · lecture_classrooms_status_check
-- CHECK ((status = ANY (ARRAY[''active''::text, ''cancelled''::text, ''archived''::text])))
-- lecture_classrooms · lecture_classrooms_subject_check
-- CHECK (((subject IS NULL) OR (char_length(TRIM(BOTH FROM subject)) <= 120)))
-- lecture_classrooms · lecture_classrooms_ticket_price_kobo_check
-- CHECK (((ticket_price_kobo >= 0) AND (ticket_price_kobo <= 5000000)))
-- lecture_classrooms · lecture_classrooms_title_check
-- CHECK (((char_length(TRIM(BOTH FROM title)) >= 3) AND (char_length(TRIM(BOTH FROM title)) <= 120)))
-- lecture_gifts · lecture_gifts_classroom_id_fkey
-- FOREIGN KEY (classroom_id) REFERENCES lecture_classrooms(id) ON DELETE CASCADE
-- lecture_gifts · lecture_gifts_giver_id_fkey
-- FOREIGN KEY (giver_id) REFERENCES auth.users(id) ON DELETE CASCADE
-- lecture_gifts · lecture_gifts_kind_check
-- CHECK ((kind = ANY (ARRAY[''rose''::text, ''tulip''::text, ''bouquet''::text])))
-- lecture_gifts · lecture_gifts_pkey
-- PRIMARY KEY (id)
-- lecture_gifts · lecture_gifts_receiver_id_fkey
-- FOREIGN KEY (receiver_id) REFERENCES auth.users(id) ON DELETE CASCADE
-- lecture_gifts · lecture_gifts_request_key_key
-- UNIQUE (request_key)
-- lecture_gifts · lecture_gifts_session_id_fkey
-- FOREIGN KEY (session_id) REFERENCES lecture_sessions(id) ON DELETE SET NULL
-- lecture_marks · lecture_marks_author_id_fkey
-- FOREIGN KEY (author_id) REFERENCES auth.users(id) ON DELETE SET NULL
-- lecture_marks · lecture_marks_offset_seconds_check
-- CHECK ((offset_seconds >= 0))
-- lecture_marks · lecture_marks_pkey
-- PRIMARY KEY (id)
-- lecture_marks · lecture_marks_session_id_fkey
-- FOREIGN KEY (session_id) REFERENCES lecture_sessions(id) ON DELETE CASCADE
-- lecture_marks · lecture_marks_text_check
-- CHECK (((char_length(btrim(text)) >= 1) AND (char_length(btrim(text)) <= 120)))
-- lecture_messages · lecture_messages_author_id_fkey
-- FOREIGN KEY (author_id) REFERENCES auth.users(id) ON DELETE SET NULL
-- lecture_messages · lecture_messages_classroom_id_fkey
-- FOREIGN KEY (classroom_id) REFERENCES lecture_classrooms(id) ON DELETE CASCADE
-- lecture_messages · lecture_messages_kind_check
-- CHECK ((kind = ANY (ARRAY[''text''::text, ''system''::text, ''title''::text, ''ended''::text])))
-- lecture_messages · lecture_messages_offset_seconds_check
-- CHECK (((offset_seconds IS NULL) OR (offset_seconds >= 0)))
-- lecture_messages · lecture_messages_pkey
-- PRIMARY KEY (id)
-- lecture_messages · lecture_messages_session_id_fkey
-- FOREIGN KEY (session_id) REFERENCES lecture_sessions(id) ON DELETE SET NULL
-- lecture_messages · lecture_messages_text_check
-- CHECK (((char_length(text) >= 1) AND (char_length(text) <= 240)))
-- lecture_notes · lecture_notes_classroom_id_fkey
-- FOREIGN KEY (classroom_id) REFERENCES lecture_classrooms(id) ON DELETE CASCADE
-- lecture_notes · lecture_notes_duration_seconds_check
-- CHECK ((duration_seconds >= 0))
-- lecture_notes · lecture_notes_pkey
-- PRIMARY KEY (id)
-- lecture_notes · lecture_notes_recorded_by_fkey
-- FOREIGN KEY (recorded_by) REFERENCES auth.users(id) ON DELETE SET NULL
-- lecture_notes · lecture_notes_session_id_fkey
-- FOREIGN KEY (session_id) REFERENCES lecture_sessions(id) ON DELETE SET NULL
-- lecture_notes · lecture_notes_status_check
-- CHECK ((status = ANY (ARRAY[''draft''::text, ''released''::text])))
-- lecture_notes · lecture_notes_title_check
-- CHECK ((char_length(btrim(title)) <= 120))
-- lecture_notes · lecture_notes_transcript_status_check
-- CHECK ((transcript_status = ANY (ARRAY[''pending''::text, ''done''::text, ''failed''::text])))
-- lecture_notes · lecture_notes_window_shape
-- CHECK ((((status = ''draft''::text) AND (released_at IS NULL) AND (window_days IS NULL) AND (expires_at IS NULL)) OR ((status = ''released''::text) AND (released_at IS NOT NULL) AND ((window_days >= 1) AND (window_days <= 90)) AND (expires_at IS NOT NULL) AND (expires_at = (released_at + make_interval(days => (window_days)::integer))))))
-- lecture_poll_votes · lecture_poll_votes_picked_index_check
-- CHECK (((picked_index >= 1) AND (picked_index <= 5)))
-- lecture_poll_votes · lecture_poll_votes_pkey
-- PRIMARY KEY (poll_id, user_id)
-- lecture_poll_votes · lecture_poll_votes_poll_id_fkey
-- FOREIGN KEY (poll_id) REFERENCES lecture_polls(id) ON DELETE CASCADE
-- lecture_poll_votes · lecture_poll_votes_user_id_fkey
-- FOREIGN KEY (user_id) REFERENCES auth.users(id) ON DELETE CASCADE
-- lecture_polls · lecture_polls_classroom_id_fkey
-- FOREIGN KEY (classroom_id) REFERENCES lecture_classrooms(id) ON DELETE CASCADE
-- lecture_polls · lecture_polls_correct_index_check
-- CHECK (((correct_index IS NULL) OR ((correct_index >= 1) AND (correct_index <= 5))))
-- lecture_polls · lecture_polls_options_check
-- CHECK (((array_length(options, 1) >= 2) AND (array_length(options, 1) <= 5)))
-- lecture_polls · lecture_polls_pkey
-- PRIMARY KEY (id)
-- lecture_polls · lecture_polls_question_check
-- CHECK (((char_length(btrim(question)) >= 3) AND (char_length(btrim(question)) <= 160)))
-- lecture_polls · lecture_polls_session_id_fkey
-- FOREIGN KEY (session_id) REFERENCES lecture_sessions(id) ON DELETE CASCADE
-- lecture_polls · lecture_polls_status_check
-- CHECK ((status = ANY (ARRAY[''open''::text, ''closed''::text])))
-- lecture_polls · lecture_polls_time_shape
-- CHECK ((((status = ''open''::text) AND (closed_at IS NULL)) OR ((status = ''closed''::text) AND (closed_at IS NOT NULL))))
-- lecture_profiles · lecture_profiles_check
-- CHECK ((photo_ready = ((photo_url IS NOT NULL) AND (photo_url <> ''''::text))))
-- lecture_profiles · lecture_profiles_display_name_check
-- CHECK (((char_length(btrim(display_name)) >= 2) AND (char_length(btrim(display_name)) <= 40)))
-- lecture_profiles · lecture_profiles_photo_url_check
-- CHECK (((photo_url IS NULL) OR ((photo_url IS NOT NULL) AND (char_length(photo_url) <= 500))))
-- lecture_profiles · lecture_profiles_pkey
-- PRIMARY KEY (user_id)
-- lecture_profiles · lecture_profiles_user_id_fkey
-- FOREIGN KEY (user_id) REFERENCES auth.users(id) ON DELETE CASCADE
-- lecture_quiz_answers · lecture_quiz_answers_latency_ms_check
-- CHECK ((latency_ms >= 0))
-- lecture_quiz_answers · lecture_quiz_answers_picked_check
-- CHECK (((picked >= 1) AND (picked <= 5)))
-- lecture_quiz_answers · lecture_quiz_answers_pkey
-- PRIMARY KEY (quiz_id, question_id, user_id)
-- lecture_quiz_answers · lecture_quiz_answers_question_id_fkey
-- FOREIGN KEY (question_id) REFERENCES lecture_quiz_questions(id) ON DELETE CASCADE
-- lecture_quiz_answers · lecture_quiz_answers_quiz_id_fkey
-- FOREIGN KEY (quiz_id) REFERENCES lecture_quizzes(id) ON DELETE CASCADE
-- lecture_quiz_answers · lecture_quiz_answers_user_id_fkey
-- FOREIGN KEY (user_id) REFERENCES auth.users(id) ON DELETE CASCADE
-- lecture_quiz_questions · lecture_quiz_questions_correct_index_check
-- CHECK (((correct_index >= 1) AND (correct_index <= 5)))
-- lecture_quiz_questions · lecture_quiz_questions_options_check
-- CHECK (((array_length(options, 1) >= 2) AND (array_length(options, 1) <= 5)))
-- lecture_quiz_questions · lecture_quiz_questions_pkey
-- PRIMARY KEY (id)
-- lecture_quiz_questions · lecture_quiz_questions_question_check
-- CHECK (((char_length(btrim(question)) >= 3) AND (char_length(btrim(question)) <= 300)))
-- lecture_quiz_questions · lecture_quiz_questions_quiz_id_fkey
-- FOREIGN KEY (quiz_id) REFERENCES lecture_quizzes(id) ON DELETE CASCADE
-- lecture_quiz_questions · lecture_quiz_questions_quiz_id_sort_key
-- UNIQUE (quiz_id, sort)
-- lecture_quiz_questions · lecture_quiz_questions_timer_seconds_check
-- CHECK (((timer_seconds >= 5) AND (timer_seconds <= 120)))
-- lecture_quizzes · lecture_quizzes_classroom_id_fkey
-- FOREIGN KEY (classroom_id) REFERENCES lecture_classrooms(id) ON DELETE CASCADE
-- lecture_quizzes · lecture_quizzes_pkey
-- PRIMARY KEY (id)
-- lecture_quizzes · lecture_quizzes_session_id_fkey
-- FOREIGN KEY (session_id) REFERENCES lecture_sessions(id) ON DELETE CASCADE
-- lecture_quizzes · lecture_quizzes_status_check
-- CHECK ((status = ANY (ARRAY[''open''::text, ''closed''::text])))
-- lecture_quizzes · lecture_quizzes_time_shape
-- CHECK ((((status = ''open''::text) AND (closed_at IS NULL)) OR ((status = ''closed''::text) AND (closed_at IS NOT NULL))))
-- lecture_seat_bundles · lecture_seat_bundles_buyer_id_fkey
-- FOREIGN KEY (buyer_id) REFERENCES auth.users(id) ON DELETE CASCADE
-- lecture_seat_bundles · lecture_seat_bundles_classroom_id_fkey
-- FOREIGN KEY (classroom_id) REFERENCES lecture_classrooms(id) ON DELETE CASCADE
-- lecture_seat_bundles · lecture_seat_bundles_pkey
-- PRIMARY KEY (id)
-- lecture_seat_bundles · lecture_seat_bundles_reference_key
-- UNIQUE (reference)
-- lecture_seat_bundles · lecture_seat_bundles_refund_state_check
-- CHECK ((refund_state = ANY (ARRAY[''none''::text, ''pending''::text, ''refunded''::text, ''failed''::text])))
-- lecture_seat_bundles · lecture_seat_bundles_seats_total_check
-- CHECK (((seats_total >= 1) AND (seats_total <= 50)))
-- lecture_seat_orders · lecture_seat_orders_buyer_id_fkey
-- FOREIGN KEY (buyer_id) REFERENCES auth.users(id) ON DELETE CASCADE
-- lecture_seat_orders · lecture_seat_orders_classroom_id_fkey
-- FOREIGN KEY (classroom_id) REFERENCES lecture_classrooms(id) ON DELETE CASCADE
-- lecture_seat_orders · lecture_seat_orders_pkey
-- PRIMARY KEY (id)
-- lecture_seat_orders · lecture_seat_orders_reference_key
-- UNIQUE (reference)
-- lecture_seat_orders · lecture_seat_orders_seats_total_check
-- CHECK (((seats_total >= 1) AND (seats_total <= 50)))
-- lecture_seat_orders · lecture_seat_orders_status_check
-- CHECK ((status = ANY (ARRAY[''held''::text, ''paid''::text, ''failed''::text])))
-- lecture_sessions · lecture_sessions_cant_hear_count_check
-- CHECK ((cant_hear_count >= 0))
-- lecture_sessions · lecture_sessions_classroom_id_fkey
-- FOREIGN KEY (classroom_id) REFERENCES lecture_classrooms(id) ON DELETE CASCADE
-- lecture_sessions · lecture_sessions_duration_seconds_check
-- CHECK ((duration_seconds >= 0))
-- lecture_sessions · lecture_sessions_pkey
-- PRIMARY KEY (id)
-- lecture_sessions · lecture_sessions_status_check
-- CHECK ((status = ANY (ARRAY[''live''::text, ''ended''::text])))
-- lecture_sessions · lecture_sessions_time_shape
-- CHECK ((((status = ''live''::text) AND (ended_at IS NULL)) OR ((status = ''ended''::text) AND (ended_at IS NOT NULL) AND (ended_at >= started_at))))
-- lecture_stage_slots · lecture_stage_slots_pkey
-- PRIMARY KEY (id)
-- lecture_stage_slots · lecture_stage_slots_session_id_fkey
-- FOREIGN KEY (session_id) REFERENCES lecture_sessions(id) ON DELETE CASCADE
-- lecture_stage_slots · lecture_stage_slots_user_id_fkey
-- FOREIGN KEY (user_id) REFERENCES auth.users(id) ON DELETE CASCADE
-- lecture_stage_slots · uq_lecture_stage_slot
-- UNIQUE (session_id, user_id)
-- lecturer_permissions · lecturer_permissions_granted_by_fkey
-- FOREIGN KEY (granted_by) REFERENCES auth.users(id) ON DELETE SET NULL
-- lecturer_permissions · lecturer_permissions_pkey
-- PRIMARY KEY (user_id)
-- lecturer_permissions · lecturer_permissions_user_id_fkey
-- FOREIGN KEY (user_id) REFERENCES auth.users(id) ON DELETE CASCADE
-- license_renewal_attempts · license_renewal_attempts_client_request_key
-- UNIQUE (user_id, client_request_id)
-- license_renewal_attempts · license_renewal_attempts_pkey
-- PRIMARY KEY (id)
-- license_renewal_attempts · license_renewal_attempts_user_id_fkey
-- FOREIGN KEY (user_id) REFERENCES auth.users(id) ON DELETE CASCADE
-- live_event_messages · live_event_messages_author_alias_check
-- CHECK (((length(TRIM(BOTH FROM author_alias)) >= 1) AND (length(TRIM(BOTH FROM author_alias)) <= 60)))
-- live_event_messages · live_event_messages_author_id_fkey
-- FOREIGN KEY (author_id) REFERENCES profiles(id) ON DELETE CASCADE
-- live_event_messages · live_event_messages_content_check
-- CHECK (((length(TRIM(BOTH FROM content)) >= 1) AND (length(TRIM(BOTH FROM content)) <= 1000)))
-- live_event_messages · live_event_messages_event_id_fkey
-- FOREIGN KEY (event_id) REFERENCES live_events(id) ON DELETE CASCADE
-- live_event_messages · live_event_messages_pkey
-- PRIMARY KEY (id)
-- live_event_reactions · live_event_reactions_emoji_check
-- CHECK (((length(TRIM(BOTH FROM emoji)) >= 1) AND (length(TRIM(BOTH FROM emoji)) <= 20)))
-- live_event_reactions · live_event_reactions_event_id_fkey
-- FOREIGN KEY (event_id) REFERENCES live_events(id) ON DELETE CASCADE
-- live_event_reactions · live_event_reactions_message_id_fkey
-- FOREIGN KEY (message_id) REFERENCES live_event_messages(id) ON DELETE CASCADE
-- live_event_reactions · live_event_reactions_one_emoji_per_user_per_message
-- UNIQUE (message_id, user_id, emoji)
-- live_event_reactions · live_event_reactions_pkey
-- PRIMARY KEY (id)
-- live_event_reactions · live_event_reactions_user_id_fkey
-- FOREIGN KEY (user_id) REFERENCES profiles(id) ON DELETE CASCADE
-- live_events · live_events_created_by_fkey
-- FOREIGN KEY (created_by) REFERENCES profiles(id) ON DELETE CASCADE
-- live_events · live_events_description_check
-- CHECK (((length(TRIM(BOTH FROM description)) >= 1) AND (length(TRIM(BOTH FROM description)) <= 2000)))
-- live_events · live_events_pkey
-- PRIMARY KEY (id)
-- live_events · live_events_status_check
-- CHECK ((status = ANY (ARRAY[''draft''::text, ''scheduled''::text, ''live''::text, ''closed''::text, ''cancelled''::text])))
-- live_events · live_events_title_check
-- CHECK (((length(TRIM(BOTH FROM title)) >= 1) AND (length(TRIM(BOTH FROM title)) <= 120)))
-- loan_profiles · loan_profiles_pkey
-- PRIMARY KEY (user_id)
-- loan_profiles · loan_profiles_user_id_fkey
-- FOREIGN KEY (user_id) REFERENCES auth.users(id) ON DELETE CASCADE
-- loans · loans_borrower_id_fkey
-- FOREIGN KEY (borrower_id) REFERENCES auth.users(id) ON DELETE CASCADE
-- loans · loans_client_request_key
-- UNIQUE (borrower_id, client_request_id)
-- loans · loans_lender_id_fkey
-- FOREIGN KEY (lender_id) REFERENCES auth.users(id) ON DELETE SET NULL
-- loans · loans_pkey
-- PRIMARY KEY (id)
-- loans · loans_principal_sc_check
-- CHECK ((principal_sc > 0))
-- loans · loans_status_check
-- CHECK ((status = ANY (ARRAY[''requested''::text, ''offered''::text, ''active''::text, ''repaid''::text, ''defaulted''::text, ''cancelled''::text, ''rejected''::text, ''expired''::text])))
-- marketplace_categories · marketplace_categories_name_key
-- UNIQUE (name)
-- marketplace_categories · marketplace_categories_pkey
-- PRIMARY KEY (id)
-- marketplace_categories · marketplace_categories_slug_key
-- UNIQUE (slug)
-- marketplace_products · marketplace_products_access_type_check
-- CHECK ((access_type = ANY (ARRAY[''free''::text, ''premium''::text, ''one-time''::text, ''cosmetic''::text])))
-- marketplace_products · marketplace_products_category_id_fkey
-- FOREIGN KEY (category_id) REFERENCES marketplace_categories(id) ON DELETE SET NULL
-- marketplace_products · marketplace_products_cosmetic_price_check
-- CHECK ((((kind = ''cosmetic''::text) AND (sc_price IS NOT NULL) AND (sc_price > 0) AND (slot IS NOT NULL) AND (sku IS NOT NULL)) OR (kind <> ''cosmetic''::text)))
-- marketplace_products · marketplace_products_kind_check
-- CHECK ((kind = ANY (ARRAY[''standard''::text, ''cosmetic''::text])))
-- marketplace_products · marketplace_products_pkey
-- PRIMARY KEY (id)
-- marketplace_products · marketplace_products_seller_id_fkey
-- FOREIGN KEY (seller_id) REFERENCES marketplace_sellers(id) ON DELETE SET NULL
-- marketplace_products · marketplace_products_slug_key
-- UNIQUE (slug)
-- marketplace_purchases · marketplace_purchases_pkey
-- PRIMARY KEY (id)
-- marketplace_purchases · marketplace_purchases_product_id_fkey
-- FOREIGN KEY (product_id) REFERENCES marketplace_products(id) ON DELETE CASCADE
-- marketplace_purchases · marketplace_purchases_reference_key
-- UNIQUE (reference)
-- marketplace_purchases · marketplace_purchases_status_check
-- CHECK ((status = ANY (ARRAY[''pending''::text, ''complete''::text, ''refunded''::text, ''failed''::text])))
-- marketplace_purchases · marketplace_purchases_unique
-- UNIQUE (user_id, product_id)
-- marketplace_purchases · marketplace_purchases_user_id_fkey
-- FOREIGN KEY (user_id) REFERENCES auth.users(id) ON DELETE CASCADE
-- marketplace_sellers · marketplace_sellers_pkey
-- PRIMARY KEY (id)
-- marketplace_sellers · marketplace_sellers_user_id_fkey
-- FOREIGN KEY (user_id) REFERENCES auth.users(id) ON DELETE SET NULL
-- marketplace_sellers · marketplace_sellers_verification_status_check
-- CHECK ((verification_status = ANY (ARRAY[''none''::text, ''pending''::text, ''approved''::text, ''rejected''::text])))
-- note_attempts · note_attempts_note_id_fkey
-- FOREIGN KEY (note_id) REFERENCES lecture_notes(id) ON DELETE CASCADE
-- note_attempts · note_attempts_pkey
-- PRIMARY KEY (id)
-- note_attempts · note_attempts_score_check
-- CHECK ((score >= 0))
-- note_attempts · note_attempts_total_check
-- CHECK ((total >= 1))
-- note_attempts · note_attempts_user_id_fkey
-- FOREIGN KEY (user_id) REFERENCES auth.users(id) ON DELETE CASCADE
-- note_attempts · uq_note_attempts_request
-- UNIQUE (note_id, user_id, client_request_id)
-- note_key_points · note_key_points_note_id_fkey
-- FOREIGN KEY (note_id) REFERENCES lecture_notes(id) ON DELETE CASCADE
-- note_key_points · note_key_points_offset_seconds_check
-- CHECK ((offset_seconds >= 0))
-- note_key_points · note_key_points_pkey
-- PRIMARY KEY (note_id, offset_seconds)
-- note_key_points · note_key_points_text_check
-- CHECK (((char_length(btrim(text)) >= 1) AND (char_length(btrim(text)) <= 160)))
-- note_listens · note_listens_note_id_fkey
-- FOREIGN KEY (note_id) REFERENCES lecture_notes(id) ON DELETE CASCADE
-- note_listens · note_listens_pkey
-- PRIMARY KEY (note_id, user_id)
-- note_listens · note_listens_seconds_check
-- CHECK ((seconds >= 0))
-- note_listens · note_listens_user_id_fkey
-- FOREIGN KEY (user_id) REFERENCES auth.users(id) ON DELETE CASCADE
-- note_questions · note_questions_kind_check
-- CHECK ((kind = ANY (ARRAY[''ask''::text, ''mistake''::text])))
-- note_questions · note_questions_note_id_fkey
-- FOREIGN KEY (note_id) REFERENCES lecture_notes(id) ON DELETE CASCADE
-- note_questions · note_questions_offset_seconds_check
-- CHECK ((offset_seconds >= 0))
-- note_questions · note_questions_pkey
-- PRIMARY KEY (id)
-- note_questions · note_questions_question_check
-- CHECK (((char_length(btrim(question)) >= 1) AND (char_length(btrim(question)) <= 240)))
-- note_questions · note_questions_status_check
-- CHECK ((status = ANY (ARRAY[''pending''::text, ''dismissed''::text])))
-- note_questions · note_questions_user_id_fkey
-- FOREIGN KEY (user_id) REFERENCES auth.users(id) ON DELETE CASCADE
-- note_transcript_lines · note_transcript_lines_line_no_check
-- CHECK ((line_no >= 0))
-- note_transcript_lines · note_transcript_lines_note_id_fkey
-- FOREIGN KEY (note_id) REFERENCES lecture_notes(id) ON DELETE CASCADE
-- note_transcript_lines · note_transcript_lines_pkey
-- PRIMARY KEY (note_id, line_no)
-- notification_preferences · notification_preferences_pkey
-- PRIMARY KEY (user_id)
-- notification_preferences · notification_preferences_user_id_fkey
-- FOREIGN KEY (user_id) REFERENCES auth.users(id) ON DELETE CASCADE
-- notifications · notifications_actor_id_fkey
-- FOREIGN KEY (actor_id) REFERENCES auth.users(id) ON DELETE SET NULL
-- notifications · notifications_pkey
-- PRIMARY KEY (id)
-- notifications · notifications_user_id_fkey
-- FOREIGN KEY (user_id) REFERENCES auth.users(id) ON DELETE CASCADE
-- nursing_licenses · nursing_licenses_pkey
-- PRIMARY KEY (user_id)
-- nursing_licenses · nursing_licenses_status_check
-- CHECK ((status = ANY (ARRAY[''valid''::text, ''expired''::text, ''suspended''::text])))
-- nursing_licenses · nursing_licenses_user_id_fkey
-- FOREIGN KEY (user_id) REFERENCES auth.users(id) ON DELETE CASCADE
-- payments · payments_pkey
-- PRIMARY KEY (id)
-- payments · payments_reference_key
-- UNIQUE (reference)
-- payments · payments_user_id_fkey
-- FOREIGN KEY (user_id) REFERENCES auth.users(id) ON DELETE SET NULL
-- player_score_awards · player_score_awards_batch_id_fkey
-- FOREIGN KEY (batch_id) REFERENCES quiz_batches(id) ON DELETE CASCADE
-- player_score_awards · player_score_awards_pkey
-- PRIMARY KEY (batch_id)
-- player_score_awards · player_score_awards_user_id_fkey
-- FOREIGN KEY (user_id) REFERENCES auth.users(id) ON DELETE CASCADE
-- player_stats · player_stats_pkey
-- PRIMARY KEY (user_id)
-- player_stats · player_stats_user_id_fkey
-- FOREIGN KEY (user_id) REFERENCES auth.users(id) ON DELETE CASCADE
-- profile_privacy · profile_privacy_pkey
-- PRIMARY KEY (user_id)
-- profile_privacy · profile_privacy_user_id_fkey
-- FOREIGN KEY (user_id) REFERENCES auth.users(id) ON DELETE CASCADE
-- profile_views · profile_views_no_self
-- CHECK ((viewer_id <> profile_id))
-- profile_views · profile_views_pkey
-- PRIMARY KEY (viewer_id, profile_id)
-- profile_views · profile_views_profile_id_fkey
-- FOREIGN KEY (profile_id) REFERENCES auth.users(id) ON DELETE CASCADE
-- profile_views · profile_views_viewer_id_fkey
-- FOREIGN KEY (viewer_id) REFERENCES auth.users(id) ON DELETE CASCADE
-- profiles · profiles_id_fkey
-- FOREIGN KEY (id) REFERENCES auth.users(id) ON DELETE CASCADE
-- profiles · profiles_identity_name_check
-- CHECK ((char_length(COALESCE(identity_name, ''''::text)) <= 24))
-- profiles · profiles_pkey
-- PRIMARY KEY (id)
-- profiles · profiles_referrer_id_fkey
-- FOREIGN KEY (referrer_id) REFERENCES auth.users(id) ON DELETE SET NULL
-- push_log · push_log_pkey
-- PRIMARY KEY (id)
-- push_log · push_log_user_id_fkey
-- FOREIGN KEY (user_id) REFERENCES profiles(id) ON DELETE CASCADE
-- push_log · push_log_user_id_kind_sent_date_key
-- UNIQUE (user_id, kind, sent_date)
-- push_subscriptions · push_subscriptions_endpoint_key
-- UNIQUE (endpoint)
-- push_subscriptions · push_subscriptions_pkey
-- PRIMARY KEY (id)
-- push_subscriptions · push_subscriptions_user_id_fkey
-- FOREIGN KEY (user_id) REFERENCES profiles(id) ON DELETE CASCADE
-- question_attempts · question_attempts_pkey
-- PRIMARY KEY (id)
-- question_attempts · question_attempts_user_id_fkey
-- FOREIGN KEY (user_id) REFERENCES auth.users(id) ON DELETE CASCADE
-- question_feedback · question_feedback_pkey
-- PRIMARY KEY (id)
-- question_feedback · question_feedback_user_id_fkey
-- FOREIGN KEY (user_id) REFERENCES auth.users(id) ON DELETE CASCADE
-- question_feedback · question_feedback_user_question_key
-- UNIQUE (user_id, question_id)
-- questions · questions_pkey
-- PRIMARY KEY (id)
-- quiz_batch_questions · quiz_batch_questions_batch_id_fkey
-- FOREIGN KEY (batch_id) REFERENCES quiz_batches(id) ON DELETE CASCADE
-- quiz_batch_questions · quiz_batch_questions_pkey
-- PRIMARY KEY (batch_id, question_id)
-- quiz_batch_questions · quiz_batch_questions_question_id_fkey
-- FOREIGN KEY (question_id) REFERENCES questions(id) ON DELETE CASCADE
-- quiz_batches · quiz_batches_pkey
-- PRIMARY KEY (id)
-- quiz_batches · quiz_batches_user_id_fkey
-- FOREIGN KEY (user_id) REFERENCES auth.users(id) ON DELETE CASCADE
-- quiz_levels · quiz_levels_difficulty_check
-- CHECK ((difficulty = ANY (ARRAY[''Easy''::text, ''Medium''::text, ''Hard''::text, ''Expert''::text, ''Master''::text, ''Extreme''::text])))
-- quiz_levels · quiz_levels_pkey
-- PRIMARY KEY (id)
-- quiz_questions · quiz_questions_level_id_fkey
-- FOREIGN KEY (level_id) REFERENCES quiz_levels(id) ON DELETE CASCADE
-- quiz_questions · quiz_questions_pkey
-- PRIMARY KEY (id)
-- quiz_results · quiz_results_batch_id_key
-- UNIQUE (batch_id)
-- quiz_results · quiz_results_group_id_fkey
-- FOREIGN KEY (group_id) REFERENCES study_groups(id) ON DELETE SET NULL
-- quiz_results · quiz_results_pkey
-- PRIMARY KEY (id)
-- quiz_results · quiz_results_user_id_fkey
-- FOREIGN KEY (user_id) REFERENCES auth.users(id) ON DELETE CASCADE
-- quiz_rooms · quiz_rooms_code_key
-- UNIQUE (code)
-- quiz_rooms · quiz_rooms_host_id_fkey
-- FOREIGN KEY (host_id) REFERENCES auth.users(id) ON DELETE CASCADE
-- quiz_rooms · quiz_rooms_pkey
-- PRIMARY KEY (id)
-- referrals · referrals_pkey
-- PRIMARY KEY (id)
-- referrals · referrals_referred_id_fkey
-- FOREIGN KEY (referred_id) REFERENCES auth.users(id) ON DELETE CASCADE
-- referrals · referrals_referred_unique
-- UNIQUE (referred_id)
-- referrals · referrals_referrer_id_fkey
-- FOREIGN KEY (referrer_id) REFERENCES auth.users(id) ON DELETE CASCADE
-- referrals · referrals_status_check
-- CHECK ((status = ANY (ARRAY[''pending''::text, ''credited''::text])))
-- room_members · room_members_room_id_fkey
-- FOREIGN KEY (room_id) REFERENCES quiz_rooms(id) ON DELETE CASCADE
-- room_members · room_members_room_user_unique
-- UNIQUE (room_id, user_id)
-- room_members · room_members_user_id_fkey
-- FOREIGN KEY (user_id) REFERENCES auth.users(id) ON DELETE CASCADE
-- room_members · room_members_user_unique
-- UNIQUE (user_id)
-- sc_product_catalog · sc_product_catalog_pkey
-- PRIMARY KEY (product_key)
-- sc_product_catalog · sc_product_catalog_price_check
-- CHECK ((price > 0))
-- server_config · server_config_pkey
-- PRIMARY KEY (key)
-- service_rating_stats · service_rating_stats_pkey
-- PRIMARY KEY (category)
-- service_ratings · service_ratings_category_check
-- CHECK ((category = ANY (ARRAY[''quiz''::text, ''marketplace''::text, ''arena''::text, ''community''::text, ''overall''::text])))
-- service_ratings · service_ratings_pkey
-- PRIMARY KEY (id)
-- service_ratings · service_ratings_rating_check
-- CHECK (((rating >= 1) AND (rating <= 5)))
-- service_ratings · service_ratings_user_category_key
-- UNIQUE (user_id, category)
-- service_ratings · service_ratings_user_id_fkey
-- FOREIGN KEY (user_id) REFERENCES auth.users(id) ON DELETE CASCADE
-- session_listens · session_listens_pkey
-- PRIMARY KEY (session_id, user_id)
-- session_listens · session_listens_seconds_check
-- CHECK ((seconds >= 0))
-- session_listens · session_listens_session_id_fkey
-- FOREIGN KEY (session_id) REFERENCES lecture_sessions(id) ON DELETE CASCADE
-- session_listens · session_listens_user_id_fkey
-- FOREIGN KEY (user_id) REFERENCES auth.users(id) ON DELETE CASCADE
-- smart_coin_ledger · smart_coin_ledger_from_user_id_fkey
-- FOREIGN KEY (from_user_id) REFERENCES auth.users(id) ON DELETE CASCADE
-- smart_coin_ledger · smart_coin_ledger_pkey
-- PRIMARY KEY (id)
-- smart_coin_ledger · smart_coin_ledger_to_user_id_fkey
-- FOREIGN KEY (to_user_id) REFERENCES auth.users(id) ON DELETE CASCADE
-- smart_coin_ledger · smart_coin_ledger_user_id_fkey
-- FOREIGN KEY (user_id) REFERENCES auth.users(id) ON DELETE CASCADE
-- social_activity_events · social_activity_events_key
-- UNIQUE (user_id, event_key)
-- social_activity_events · social_activity_events_kind_check
-- CHECK ((kind = ANY (ARRAY[''study''::text, ''duel_win''::text, ''rank_up''::text, ''streak''::text])))
-- social_activity_events · social_activity_events_pkey
-- PRIMARY KEY (id)
-- social_activity_events · social_activity_events_user_id_fkey
-- FOREIGN KEY (user_id) REFERENCES auth.users(id) ON DELETE CASCADE
-- social_loans · social_loans_borrower_id_fkey
-- FOREIGN KEY (borrower_id) REFERENCES auth.users(id) ON DELETE CASCADE
-- social_loans · social_loans_client_key
-- UNIQUE (borrower_id, client_request_id)
-- social_loans · social_loans_forfeited_sc_check
-- CHECK ((forfeited_sc >= 0))
-- social_loans · social_loans_interest_sc_check
-- CHECK ((interest_sc >= 0))
-- social_loans · social_loans_lender_id_fkey
-- FOREIGN KEY (lender_id) REFERENCES auth.users(id) ON DELETE CASCADE
-- social_loans · social_loans_no_self
-- CHECK ((borrower_id <> lender_id))
-- social_loans · social_loans_pkey
-- PRIMARY KEY (id)
-- social_loans · social_loans_principal_sc_check
-- CHECK ((principal_sc > 0))
-- social_loans · social_loans_recovered_sc_check
-- CHECK ((recovered_sc >= 0))
-- social_loans · social_loans_status_check
-- CHECK ((status = ANY (ARRAY[''pending''::text, ''active''::text, ''repaid''::text, ''defaulted''::text, ''cancelled''::text, ''declined''::text, ''expired''::text])))
-- social_loans · social_loans_total_due_sc_check
-- CHECK ((total_due_sc >= 0))
-- social_reports · social_reports_context_type_check
-- CHECK ((context_type = ANY (ARRAY[''profile''::text, ''community_post''::text, ''community_reply''::text, ''duel''::text, ''other''::text])))
-- social_reports · social_reports_no_self
-- CHECK ((reporter_id <> reported_id))
-- social_reports · social_reports_pkey
-- PRIMARY KEY (id)
-- social_reports · social_reports_reason_check
-- CHECK ((reason = ANY (ARRAY[''harassment''::text, ''spam''::text, ''cheating''::text, ''impersonation''::text, ''inappropriate''::text, ''other''::text])))
-- social_reports · social_reports_reported_id_fkey
-- FOREIGN KEY (reported_id) REFERENCES auth.users(id) ON DELETE CASCADE
-- social_reports · social_reports_reporter_id_fkey
-- FOREIGN KEY (reporter_id) REFERENCES auth.users(id) ON DELETE CASCADE
-- social_reports · social_reports_reviewed_by_fkey
-- FOREIGN KEY (reviewed_by) REFERENCES auth.users(id) ON DELETE SET NULL
-- social_reports · social_reports_status_check
-- CHECK ((status = ANY (ARRAY[''open''::text, ''reviewing''::text, ''resolved''::text, ''dismissed''::text])))
-- social_sc_requests · social_sc_requests_amount_check
-- CHECK (((amount >= 1) AND (amount <= 10)))
-- social_sc_requests · social_sc_requests_client_key
-- UNIQUE (requester_id, client_request_id)
-- social_sc_requests · social_sc_requests_no_self
-- CHECK ((requester_id <> recipient_id))
-- social_sc_requests · social_sc_requests_pkey
-- PRIMARY KEY (id)
-- social_sc_requests · social_sc_requests_recipient_id_fkey
-- FOREIGN KEY (recipient_id) REFERENCES auth.users(id) ON DELETE CASCADE
-- social_sc_requests · social_sc_requests_requester_id_fkey
-- FOREIGN KEY (requester_id) REFERENCES auth.users(id) ON DELETE CASCADE
-- social_sc_requests · social_sc_requests_status_check
-- CHECK ((status = ANY (ARRAY[''pending''::text, ''accepted''::text, ''declined''::text, ''cancelled''::text, ''expired''::text])))
-- squad_members · squad_members_role_check
-- CHECK ((role = ANY (ARRAY[''member''::text, ''owner''::text])))
-- squad_members · squad_members_squad_id_fkey
-- FOREIGN KEY (squad_id) REFERENCES squads(id) ON DELETE CASCADE
-- squad_members · squad_members_squad_user_unique
-- UNIQUE (squad_id, user_id)
-- squad_members · squad_members_user_id_fkey
-- FOREIGN KEY (user_id) REFERENCES auth.users(id) ON DELETE CASCADE
-- squad_members · squad_members_user_unique
-- UNIQUE (user_id)
-- squad_rewards · squad_rewards_pkey
-- PRIMARY KEY (id)
-- squad_rewards · squad_rewards_squad_id_fkey
-- FOREIGN KEY (squad_id) REFERENCES squads(id) ON DELETE CASCADE
-- squad_rewards · squad_rewards_user_id_fkey
-- FOREIGN KEY (user_id) REFERENCES auth.users(id) ON DELETE CASCADE
-- squad_rewards · squad_rewards_user_week_unique
-- UNIQUE (user_id, week_start)
-- squads · squads_code_key
-- UNIQUE (code)
-- squads · squads_name_key
-- UNIQUE (name)
-- squads · squads_owner_id_fkey
-- FOREIGN KEY (owner_id) REFERENCES auth.users(id) ON DELETE CASCADE
-- squads · squads_pkey
-- PRIMARY KEY (id)
-- study_group_members · study_group_members_group_id_fkey
-- FOREIGN KEY (group_id) REFERENCES study_groups(id) ON DELETE CASCADE
-- study_group_members · study_group_members_group_id_user_id_key
-- UNIQUE (group_id, user_id)
-- study_group_members · study_group_members_pkey
-- PRIMARY KEY (id)
-- study_group_members · study_group_members_role_check
-- CHECK ((role = ANY (ARRAY[''owner''::text, ''member''::text])))
-- study_group_members · study_group_members_user_id_fkey
-- FOREIGN KEY (user_id) REFERENCES auth.users(id) ON DELETE CASCADE
-- study_groups · study_groups_creator_id_fkey
-- FOREIGN KEY (creator_id) REFERENCES auth.users(id) ON DELETE CASCADE
-- study_groups · study_groups_event_duration_check
-- CHECK (((event_duration_minutes >= 40) AND (event_duration_minutes <= 60)))
-- study_groups · study_groups_event_ended_reason_check
-- CHECK (((event_ended_reason IS NULL) OR (event_ended_reason = ANY (ARRAY[''deadline''::text, ''moderator''::text, ''admin''::text, ''operational''::text]))))
-- study_groups · study_groups_event_window_check
-- CHECK (((event_ends_at IS NULL) OR ((event_started_at IS NOT NULL) AND (event_ends_at = (event_started_at + make_interval(mins => event_duration_minutes))))))
-- study_groups · study_groups_founding_member_cap_check
-- CHECK ((founding_member_cap >= 0))
-- study_groups · study_groups_free_spectator_cap_check
-- CHECK ((free_spectator_cap >= 0))
-- study_groups · study_groups_member_limit_check
-- CHECK (((member_limit >= 2) AND (member_limit <= 200)))
-- study_groups · study_groups_member_price_check
-- CHECK ((member_price >= (0)::numeric))
-- study_groups · study_groups_pkey
-- PRIMARY KEY (id)
-- study_groups · study_groups_privacy_check
-- CHECK ((privacy = ANY (ARRAY[''public''::text, ''restricted''::text])))
-- study_groups · study_groups_spectator_price_check
-- CHECK ((spectator_price >= (0)::numeric))
-- study_groups · study_groups_state_check
-- CHECK ((group_state = ANY (ARRAY[''normal''::text, ''waiting''::text, ''active''::text, ''wiped''::text])))
-- study_groups · study_groups_type_check
-- CHECK ((type = ANY (ARRAY[''normal''::text, ''anonymous''::text])))
-- subscription_plans · subscription_plans_pkey
-- PRIMARY KEY (id)
-- subscription_plans · subscription_plans_price_non_negative
-- CHECK ((price >= (0)::numeric))
-- subscription_plans · subscription_plans_reference_above_price
-- CHECK (((reference_price IS NULL) OR (reference_price > price)))
-- subscription_plans · subscription_plans_reference_non_negative
-- CHECK (((reference_price IS NULL) OR (reference_price >= (0)::numeric)))
-- subscriptions · subscriptions_pkey
-- PRIMARY KEY (id)
-- subscriptions · subscriptions_reference_unique
-- UNIQUE (reference)
-- subscriptions · subscriptions_user_id_fkey
-- FOREIGN KEY (user_id) REFERENCES profiles(id) ON DELETE CASCADE
-- testimonials · testimonials_pkey
-- PRIMARY KEY (id)
-- transactions · transactions_pkey
-- PRIMARY KEY (id)
-- transactions · transactions_reference_key
-- UNIQUE (reference)
-- transactions · transactions_user_id_fkey
-- FOREIGN KEY (user_id) REFERENCES auth.users(id) ON DELETE SET NULL
-- user_achievements · user_achievements_achievement_id_fkey
-- FOREIGN KEY (achievement_id) REFERENCES achievements(id) ON DELETE CASCADE
-- user_achievements · user_achievements_pkey
-- PRIMARY KEY (id)
-- user_achievements · user_achievements_unique
-- UNIQUE (user_id, achievement_id)
-- user_achievements · user_achievements_user_id_fkey
-- FOREIGN KEY (user_id) REFERENCES auth.users(id) ON DELETE CASCADE
-- user_blocks · user_blocks_blocked_id_fkey
-- FOREIGN KEY (blocked_id) REFERENCES auth.users(id) ON DELETE CASCADE
-- user_blocks · user_blocks_blocker_id_fkey
-- FOREIGN KEY (blocker_id) REFERENCES auth.users(id) ON DELETE CASCADE
-- user_blocks · user_blocks_no_self
-- CHECK ((blocker_id <> blocked_id))
-- user_blocks · user_blocks_pkey
-- PRIMARY KEY (blocker_id, blocked_id)
-- user_cosmetics · user_cosmetics_pair
-- UNIQUE (user_id, sku)
-- user_cosmetics · user_cosmetics_pkey
-- PRIMARY KEY (id)
-- user_cosmetics · user_cosmetics_user_id_fkey
-- FOREIGN KEY (user_id) REFERENCES auth.users(id) ON DELETE CASCADE
-- user_course_difficulty · course_difficulty_unique
-- UNIQUE (user_id, course_key, difficulty)
-- user_course_difficulty · user_course_difficulty_pkey
-- PRIMARY KEY (id)
-- user_course_difficulty · user_course_difficulty_user_id_fkey
-- FOREIGN KEY (user_id) REFERENCES auth.users(id) ON DELETE CASCADE
-- user_course_quota · user_course_quota_pkey
-- PRIMARY KEY (id)
-- user_course_quota · user_course_quota_unique
-- UNIQUE (user_id, course_key)
-- user_course_quota · user_course_quota_user_id_fkey
-- FOREIGN KEY (user_id) REFERENCES auth.users(id) ON DELETE CASCADE
-- user_flashcards · user_flashcards_pkey
-- PRIMARY KEY (id)
-- user_flashcards · user_flashcards_status_check
-- CHECK ((status = ANY (ARRAY[''new''::text, ''learning''::text, ''review''::text, ''mastered''::text])))
-- user_flashcards · user_flashcards_user_id_fkey
-- FOREIGN KEY (user_id) REFERENCES profiles(id) ON DELETE CASCADE
-- user_flashcards · user_flashcards_user_id_flashcard_id_key
-- UNIQUE (user_id, flashcard_id)
-- user_question_history · user_question_history_pkey
-- PRIMARY KEY (id)
-- user_question_history · user_question_history_unique
-- UNIQUE (user_id, question_id)
-- user_question_history · user_question_history_user_id_fkey
-- FOREIGN KEY (user_id) REFERENCES auth.users(id) ON DELETE CASCADE
-- user_quiz_progress · user_quiz_progress_pkey
-- PRIMARY KEY (id)
-- user_quiz_progress · user_quiz_progress_user_id_fkey
-- FOREIGN KEY (user_id) REFERENCES auth.users(id) ON DELETE CASCADE
-- user_quiz_progress · user_quiz_progress_user_id_level_key_key
-- UNIQUE (user_id, level_key)
-- user_relationships · user_relationships_pkey
-- PRIMARY KEY (id)
-- user_relationships · user_relationships_rel_type_check
-- CHECK ((rel_type = ANY (ARRAY[''friend''::text, ''rival''::text])))
-- user_relationships · user_relationships_status_check
-- CHECK ((status = ANY (ARRAY[''pending''::text, ''accepted''::text])))
-- user_relationships · user_relationships_target_id_fkey
-- FOREIGN KEY (target_id) REFERENCES auth.users(id) ON DELETE CASCADE
-- user_relationships · user_relationships_user_id_fkey
-- FOREIGN KEY (user_id) REFERENCES auth.users(id) ON DELETE CASCADE
-- user_sessions · user_sessions_pkey
-- PRIMARY KEY (id)
-- user_sessions · user_sessions_session_unique
-- UNIQUE (session_id)
-- user_sessions · user_sessions_user_id_fkey
-- FOREIGN KEY (user_id) REFERENCES auth.users(id) ON DELETE CASCADE
-- voting_campaigns · voting_campaigns_created_by_fkey
-- FOREIGN KEY (created_by) REFERENCES auth.users(id) ON DELETE SET NULL
-- voting_campaigns · voting_campaigns_pkey
-- PRIMARY KEY (id)
-- voting_campaigns · voting_campaigns_status_check
-- CHECK ((status = ANY (ARRAY[''upcoming''::text, ''active''::text, ''ended''::text])))
-- voting_campaigns · voting_campaigns_votes_per_user_check
-- CHECK (((votes_per_user >= 1) AND (votes_per_user <= 10)))
-- voting_campaigns · voting_campaigns_window
-- CHECK ((ends_at > starts_at))
-- voting_candidates · voting_candidates_campaign_id_fkey
-- FOREIGN KEY (campaign_id) REFERENCES voting_campaigns(id) ON DELETE CASCADE
-- voting_candidates · voting_candidates_campaign_id_name_key
-- UNIQUE (campaign_id, name)
-- voting_candidates · voting_candidates_pkey
-- PRIMARY KEY (id)
-- voting_options · voting_options_pkey
-- PRIMARY KEY (id)
-- voting_options · voting_options_poll_id_fkey
-- FOREIGN KEY (poll_id) REFERENCES voting_polls(id) ON DELETE CASCADE
-- voting_polls · voting_polls_approved_by_fkey
-- FOREIGN KEY (approved_by) REFERENCES auth.users(id) ON DELETE SET NULL
-- voting_polls · voting_polls_creator_id_fkey
-- FOREIGN KEY (creator_id) REFERENCES auth.users(id) ON DELETE SET NULL
-- voting_polls · voting_polls_pkey
-- PRIMARY KEY (id)
-- voting_polls · voting_polls_status_check
-- CHECK ((status = ANY (ARRAY[''pending''::text, ''active''::text, ''closed''::text, ''archived''::text])))
-- voting_responses · voting_responses_option_id_fkey
-- FOREIGN KEY (option_id) REFERENCES voting_options(id) ON DELETE CASCADE
-- voting_responses · voting_responses_pkey
-- PRIMARY KEY (id)
-- voting_responses · voting_responses_poll_id_fkey
-- FOREIGN KEY (poll_id) REFERENCES voting_polls(id) ON DELETE CASCADE
-- voting_responses · voting_responses_unique
-- UNIQUE (poll_id, user_id)
-- voting_responses · voting_responses_user_id_fkey
-- FOREIGN KEY (user_id) REFERENCES auth.users(id) ON DELETE CASCADE
-- wallet_pins · wallet_pins_failed_attempts_check
-- CHECK ((failed_attempts >= 0))
-- wallet_pins · wallet_pins_pkey
-- PRIMARY KEY (user_id)
-- wallet_pins · wallet_pins_user_id_fkey
-- FOREIGN KEY (user_id) REFERENCES auth.users(id) ON DELETE CASCADE
-- worldbank_loans · uq_worldbank_loan_request
-- UNIQUE (user_id, client_request_id)
-- worldbank_loans · worldbank_loans_pkey
-- PRIMARY KEY (id)
-- worldbank_loans · worldbank_loans_principal_check
-- CHECK ((principal > 0))
-- worldbank_loans · worldbank_loans_status_check
-- CHECK ((status = ANY (ARRAY[''active''::text, ''repaid''::text])))
-- worldbank_loans · worldbank_loans_user_id_fkey
-- FOREIGN KEY (user_id) REFERENCES auth.users(id) ON DELETE CASCADE

-- ===== INDEXES =====

-- achievements · achievements_key_key
CREATE UNIQUE INDEX achievements_key_key ON public.achievements USING btree (key);

-- achievements · achievements_pkey
CREATE UNIQUE INDEX achievements_pkey ON public.achievements USING btree (id);

-- admin_audit_log · admin_audit_log_pkey
CREATE UNIQUE INDEX admin_audit_log_pkey ON public.admin_audit_log USING btree (id);

-- admin_audit_log · idx_admin_audit_log_action
CREATE INDEX idx_admin_audit_log_action ON public.admin_audit_log USING btree (action);

-- admin_audit_log · idx_admin_audit_log_user
CREATE INDEX idx_admin_audit_log_user ON public.admin_audit_log USING btree (user_id, created_at DESC);

-- anonymous_combat_events · anonymous_combat_events_pkey
CREATE UNIQUE INDEX anonymous_combat_events_pkey ON public.anonymous_combat_events USING btree (id);

-- anonymous_combat_events · idx_anonymous_combat_group_created
CREATE INDEX idx_anonymous_combat_group_created ON public.anonymous_combat_events USING btree (group_id, created_at DESC);

-- anonymous_combat_events · idx_anonymous_combat_pair
CREATE INDEX idx_anonymous_combat_pair ON public.anonymous_combat_events USING btree (group_id, actor_id, target_id, created_at DESC);

-- anonymous_duels · anonymous_duels_event_id_key
CREATE UNIQUE INDEX anonymous_duels_event_id_key ON public.anonymous_duels USING btree (event_id);

-- anonymous_duels · anonymous_duels_pkey
CREATE UNIQUE INDEX anonymous_duels_pkey ON public.anonymous_duels USING btree (id);

-- anonymous_duels · idx_anonymous_duels_group_created
CREATE INDEX idx_anonymous_duels_group_created ON public.anonymous_duels USING btree (group_id, created_at DESC);

-- anonymous_encoded_messages · anonymous_encoded_messages_pkey
CREATE UNIQUE INDEX anonymous_encoded_messages_pkey ON public.anonymous_encoded_messages USING btree (post_id);

-- anonymous_encoded_messages · idx_anonymous_encoded_recipient
CREATE INDEX idx_anonymous_encoded_recipient ON public.anonymous_encoded_messages USING btree (recipient_user_id);

-- anonymous_event_reactions · anonymous_event_reactions_pkey
CREATE UNIQUE INDEX anonymous_event_reactions_pkey ON public.anonymous_event_reactions USING btree (event_id, user_id, emoji);

-- anonymous_event_reactions · idx_anon_event_reactions_event
CREATE INDEX idx_anon_event_reactions_event ON public.anonymous_event_reactions USING btree (event_id);

-- anonymous_fights · anonymous_fights_pkey
CREATE UNIQUE INDEX anonymous_fights_pkey ON public.anonymous_fights USING btree (id);

-- anonymous_fights · idx_anonymous_fights_group_started
CREATE INDEX idx_anonymous_fights_group_started ON public.anonymous_fights USING btree (group_id, started_at DESC);

-- anonymous_membership_gifts · anonymous_membership_gifts_code_key
CREATE UNIQUE INDEX anonymous_membership_gifts_code_key ON public.anonymous_membership_gifts USING btree (code);

-- anonymous_membership_gifts · anonymous_membership_gifts_pkey
CREATE UNIQUE INDEX anonymous_membership_gifts_pkey ON public.anonymous_membership_gifts USING btree (id);

-- anonymous_membership_gifts · idx_anon_gifts_buyer_status
CREATE INDEX idx_anon_gifts_buyer_status ON public.anonymous_membership_gifts USING btree (buyer_id, status);

-- anonymous_membership_gifts · idx_anon_gifts_group_status
CREATE INDEX idx_anon_gifts_group_status ON public.anonymous_membership_gifts USING btree (group_id, status);

-- anonymous_membership_gifts · idx_anon_gifts_reference
CREATE INDEX idx_anon_gifts_reference ON public.anonymous_membership_gifts USING btree (reference);

-- anonymous_memberships · anonymous_memberships_group_id_user_id_key
CREATE UNIQUE INDEX anonymous_memberships_group_id_user_id_key ON public.anonymous_memberships USING btree (group_id, user_id);

-- anonymous_memberships · anonymous_memberships_pkey
CREATE UNIQUE INDEX anonymous_memberships_pkey ON public.anonymous_memberships USING btree (id);

-- anonymous_memberships · anonymous_memberships_reference_key
CREATE UNIQUE INDEX anonymous_memberships_reference_key ON public.anonymous_memberships USING btree (reference);

-- anonymous_memberships · idx_anonymous_memberships_group
CREATE INDEX idx_anonymous_memberships_group ON public.anonymous_memberships USING btree (group_id, status);

-- anonymous_memberships · idx_anonymous_memberships_user
CREATE INDEX idx_anonymous_memberships_user ON public.anonymous_memberships USING btree (user_id, status);

-- anonymous_message_meta · anonymous_message_meta_pkey
CREATE UNIQUE INDEX anonymous_message_meta_pkey ON public.anonymous_message_meta USING btree (post_id);

-- anonymous_presence · anonymous_presence_pkey
CREATE UNIQUE INDEX anonymous_presence_pkey ON public.anonymous_presence USING btree (group_id, user_id, session_id);

-- anonymous_presence · idx_anonymous_presence_group_seen
CREATE INDEX idx_anonymous_presence_group_seen ON public.anonymous_presence USING btree (group_id, last_seen_at DESC);

-- anonymous_room_events · anonymous_room_events_pkey
CREATE UNIQUE INDEX anonymous_room_events_pkey ON public.anonymous_room_events USING btree (id);

-- anonymous_room_events · idx_anon_room_events_due
CREATE INDEX idx_anon_room_events_due ON public.anonymous_room_events USING btree (group_id, visible_at) WHERE (visible_at IS NOT NULL);

-- anonymous_room_events · idx_anon_room_events_group_created
CREATE INDEX idx_anon_room_events_group_created ON public.anonymous_room_events USING btree (group_id, created_at DESC);

-- anonymous_room_events · idx_anon_room_events_target
CREATE INDEX idx_anon_room_events_target ON public.anonymous_room_events USING btree (target_id, created_at DESC);

-- anonymous_room_identities · anonymous_room_identities_group_id_alias_key
CREATE UNIQUE INDEX anonymous_room_identities_group_id_alias_key ON public.anonymous_room_identities USING btree (group_id, alias);

-- anonymous_room_identities · anonymous_room_identities_pkey
CREATE UNIQUE INDEX anonymous_room_identities_pkey ON public.anonymous_room_identities USING btree (group_id, user_id);

-- anonymous_room_identities · idx_anonymous_room_identities_visit
CREATE INDEX idx_anonymous_room_identities_visit ON public.anonymous_room_identities USING btree (group_id, visit_key);

-- anonymous_room_member_prefs · anonymous_room_member_prefs_pkey
CREATE UNIQUE INDEX anonymous_room_member_prefs_pkey ON public.anonymous_room_member_prefs USING btree (owner_id);

-- anonymous_social_actions · anonymous_social_actions_pkey
CREATE UNIQUE INDEX anonymous_social_actions_pkey ON public.anonymous_social_actions USING btree (id);

-- anonymous_social_actions · anonymous_social_actions_post_id_actor_id_action_key
CREATE UNIQUE INDEX anonymous_social_actions_post_id_actor_id_action_key ON public.anonymous_social_actions USING btree (post_id, actor_id, action);

-- anonymous_social_actions · idx_anonymous_social_actions_actor_created
CREATE INDEX idx_anonymous_social_actions_actor_created ON public.anonymous_social_actions USING btree (actor_id, created_at DESC);

-- anonymous_social_actions · idx_anonymous_social_actions_post
CREATE INDEX idx_anonymous_social_actions_post ON public.anonymous_social_actions USING btree (post_id);

-- anonymous_social_prefs · anonymous_social_prefs_pkey
CREATE UNIQUE INDEX anonymous_social_prefs_pkey ON public.anonymous_social_prefs USING btree (owner_id, peer_id);

-- anonymous_spectators · anonymous_spectators_group_id_user_id_key
CREATE UNIQUE INDEX anonymous_spectators_group_id_user_id_key ON public.anonymous_spectators USING btree (group_id, user_id);

-- anonymous_spectators · anonymous_spectators_pkey
CREATE UNIQUE INDEX anonymous_spectators_pkey ON public.anonymous_spectators USING btree (id);

-- anonymous_spectators · anonymous_spectators_reference_key
CREATE UNIQUE INDEX anonymous_spectators_reference_key ON public.anonymous_spectators USING btree (reference);

-- anonymous_spectators · idx_anonymous_spectators_group
CREATE INDEX idx_anonymous_spectators_group ON public.anonymous_spectators USING btree (group_id, status);

-- anonymous_spectators · idx_anonymous_spectators_user
CREATE INDEX idx_anonymous_spectators_user ON public.anonymous_spectators USING btree (user_id, status);

-- app_settings · app_settings_pkey
CREATE UNIQUE INDEX app_settings_pkey ON public.app_settings USING btree (key);

-- arena_invites · arena_invites_pkey
CREATE UNIQUE INDEX arena_invites_pkey ON public.arena_invites USING btree (id);

-- arena_invites · idx_arena_invites_from_user
CREATE INDEX idx_arena_invites_from_user ON public.arena_invites USING btree (from_user, status, created_at DESC);

-- arena_invites · idx_arena_invites_to_user
CREATE INDEX idx_arena_invites_to_user ON public.arena_invites USING btree (to_user, status, created_at DESC);

-- arena_invites · uq_arena_invites_open_pair
CREATE UNIQUE INDEX uq_arena_invites_open_pair ON public.arena_invites USING btree (LEAST(from_user, to_user), GREATEST(from_user, to_user)) WHERE (status = 'pending'::text);

-- arena_match_events · arena_match_events_pkey
CREATE UNIQUE INDEX arena_match_events_pkey ON public.arena_match_events USING btree (id);

-- arena_match_events · idx_arena_events_match
CREATE INDEX idx_arena_events_match ON public.arena_match_events USING btree (match_id, created_at);

-- arena_presence · arena_presence_pkey
CREATE UNIQUE INDEX arena_presence_pkey ON public.arena_presence USING btree (user_id);

-- arena_presence · idx_arena_presence_seen
CREATE INDEX idx_arena_presence_seen ON public.arena_presence USING btree (last_seen_at DESC);

-- arena_queue · arena_queue_pkey
CREATE UNIQUE INDEX arena_queue_pkey ON public.arena_queue USING btree (user_id);

-- arena_queue · idx_arena_queue_match
CREATE INDEX idx_arena_queue_match ON public.arena_queue USING btree (mode, stake, format, created_at);

-- blitz_duel_questions · blitz_duel_questions_pkey
CREATE UNIQUE INDEX blitz_duel_questions_pkey ON public.blitz_duel_questions USING btree (id);

-- blitz_duel_questions · idx_blitz_duel_questions_subject
CREATE INDEX idx_blitz_duel_questions_subject ON public.blitz_duel_questions USING btree (subject, difficulty);

-- blitz_duel_questions · idx_blitz_duel_questions_topic
CREATE INDEX idx_blitz_duel_questions_topic ON public.blitz_duel_questions USING btree (topic);

-- blitz_duel_rate_limits · blitz_duel_rate_limits_pkey
CREATE UNIQUE INDEX blitz_duel_rate_limits_pkey ON public.blitz_duel_rate_limits USING btree (user_id, action, window_start);

-- blitz_duel_rate_limits · idx_blitz_duel_rate_limits_window
CREATE INDEX idx_blitz_duel_rate_limits_window ON public.blitz_duel_rate_limits USING btree (window_start);

-- blitz_duels · blitz_duels_pkey
CREATE UNIQUE INDEX blitz_duels_pkey ON public.blitz_duels USING btree (id);

-- blitz_duels · idx_blitz_duels_user_created
CREATE INDEX idx_blitz_duels_user_created ON public.blitz_duels USING btree (user_id, created_at DESC);

-- blitz_duels · uq_blitz_duels_active_user
CREATE UNIQUE INDEX uq_blitz_duels_active_user ON public.blitz_duels USING btree (user_id) WHERE (status = 'active'::text);

-- campaign_totals · campaign_totals_pkey
CREATE UNIQUE INDEX campaign_totals_pkey ON public.campaign_totals USING btree (candidate_id);

-- campaign_totals · idx_campaign_totals_campaign
CREATE INDEX idx_campaign_totals_campaign ON public.campaign_totals USING btree (campaign_id);

-- campaign_vote_audit · campaign_vote_audit_pkey
CREATE UNIQUE INDEX campaign_vote_audit_pkey ON public.campaign_vote_audit USING btree (id);

-- campaign_vote_audit · idx_campaign_vote_audit_campaign
CREATE INDEX idx_campaign_vote_audit_campaign ON public.campaign_vote_audit USING btree (campaign_id, created_at DESC);

-- campaign_votes · campaign_votes_one_per_user_per_campaign
CREATE UNIQUE INDEX campaign_votes_one_per_user_per_campaign ON public.campaign_votes USING btree (campaign_id, user_id);

-- campaign_votes · campaign_votes_pkey
CREATE UNIQUE INDEX campaign_votes_pkey ON public.campaign_votes USING btree (id);

-- campaign_votes · campaign_votes_request_id_key
CREATE UNIQUE INDEX campaign_votes_request_id_key ON public.campaign_votes USING btree (client_request_id);

-- campaign_votes · idx_campaign_votes_campaign
CREATE INDEX idx_campaign_votes_campaign ON public.campaign_votes USING btree (campaign_id);

-- campaign_votes · idx_campaign_votes_candidate
CREATE INDEX idx_campaign_votes_candidate ON public.campaign_votes USING btree (candidate_id);

-- challenge_completions · challenge_completions_pkey
CREATE UNIQUE INDEX challenge_completions_pkey ON public.challenge_completions USING btree (id);

-- challenge_completions · uq_challenge_completion_request
CREATE UNIQUE INDEX uq_challenge_completion_request ON public.challenge_completions USING btree (user_id, challenge_key, client_request_id) WHERE (client_request_id IS NOT NULL);

-- challenges · challenges_key_key
CREATE UNIQUE INDEX challenges_key_key ON public.challenges USING btree (key);

-- challenges · challenges_pkey
CREATE UNIQUE INDEX challenges_pkey ON public.challenges USING btree (id);

-- community_comment_likes · community_comment_likes_pkey
CREATE UNIQUE INDEX community_comment_likes_pkey ON public.community_comment_likes USING btree (comment_id, user_id);

-- community_comments · community_comments_pkey
CREATE UNIQUE INDEX community_comments_pkey ON public.community_comments USING btree (id);

-- community_comments · idx_community_comments_author
CREATE INDEX idx_community_comments_author ON public.community_comments USING btree (author_id);

-- community_comments · idx_community_comments_parent
CREATE INDEX idx_community_comments_parent ON public.community_comments USING btree (parent_comment_id);

-- community_comments · idx_community_comments_post
CREATE INDEX idx_community_comments_post ON public.community_comments USING btree (post_id);

-- community_comments · idx_community_comments_post_id
CREATE INDEX idx_community_comments_post_id ON public.community_comments USING btree (post_id);

-- community_notice_acks · community_notice_acks_pkey
CREATE UNIQUE INDEX community_notice_acks_pkey ON public.community_notice_acks USING btree (user_id, notice_key);

-- community_post_likes · community_post_likes_pkey
CREATE UNIQUE INDEX community_post_likes_pkey ON public.community_post_likes USING btree (post_id, user_id);

-- community_post_likes · idx_community_likes_post
CREATE INDEX idx_community_likes_post ON public.community_post_likes USING btree (post_id);

-- community_post_reactions · community_post_reactions_pkey
CREATE UNIQUE INDEX community_post_reactions_pkey ON public.community_post_reactions USING btree (post_id, user_id, emoji);

-- community_post_shares · community_post_shares_pkey
CREATE UNIQUE INDEX community_post_shares_pkey ON public.community_post_shares USING btree (id);

-- community_post_shares · idx_community_shares_post
CREATE INDEX idx_community_shares_post ON public.community_post_shares USING btree (post_id);

-- community_post_votes · community_post_votes_pkey
CREATE UNIQUE INDEX community_post_votes_pkey ON public.community_post_votes USING btree (post_id, user_id);

-- community_post_votes · idx_community_post_votes_post
CREATE INDEX idx_community_post_votes_post ON public.community_post_votes USING btree (post_id);

-- community_post_votes · idx_community_post_votes_user
CREATE INDEX idx_community_post_votes_user ON public.community_post_votes USING btree (user_id);

-- community_posts · community_posts_pkey
CREATE UNIQUE INDEX community_posts_pkey ON public.community_posts USING btree (id);

-- community_posts · idx_community_posts_author
CREATE INDEX idx_community_posts_author ON public.community_posts USING btree (author_id);

-- community_posts · idx_community_posts_created
CREATE INDEX idx_community_posts_created ON public.community_posts USING btree (created_at DESC);

-- community_posts · idx_community_posts_expires_at
CREATE INDEX idx_community_posts_expires_at ON public.community_posts USING btree (expires_at) WHERE (expires_at IS NOT NULL);

-- community_posts · idx_community_posts_group
CREATE INDEX idx_community_posts_group ON public.community_posts USING btree (group_id);

-- community_posts · idx_community_posts_group_created
CREATE INDEX idx_community_posts_group_created ON public.community_posts USING btree (group_id, created_at DESC);

-- community_posts · idx_community_posts_interaction
CREATE INDEX idx_community_posts_interaction ON public.community_posts USING btree (last_interaction_at);

-- community_posts · idx_community_posts_section
CREATE INDEX idx_community_posts_section ON public.community_posts USING btree (section);

-- community_reports · community_reports_pkey
CREATE UNIQUE INDEX community_reports_pkey ON public.community_reports USING btree (id);

-- community_reports · idx_community_reports_post
CREATE INDEX idx_community_reports_post ON public.community_reports USING btree (post_id);

-- community_reports · idx_community_reports_reporter_created
CREATE INDEX idx_community_reports_reporter_created ON public.community_reports USING btree (reporter_id, created_at DESC);

-- community_reports · idx_community_reports_status
CREATE INDEX idx_community_reports_status ON public.community_reports USING btree (status);

-- competitive_match_answers · competitive_match_answers_pkey
CREATE UNIQUE INDEX competitive_match_answers_pkey ON public.competitive_match_answers USING btree (match_id, player_id, question_index);

-- competitive_match_answers · idx_cma_match
CREATE INDEX idx_cma_match ON public.competitive_match_answers USING btree (match_id);

-- competitive_match_answers · idx_cma_match_player
CREATE INDEX idx_cma_match_player ON public.competitive_match_answers USING btree (match_id, player_id, question_index);

-- competitive_match_answers · uq_cma_one_bot_double
CREATE UNIQUE INDEX uq_cma_one_bot_double ON public.competitive_match_answers USING btree (match_id, is_bot, player_id) WHERE ((multiplier = 2) AND is_bot);

-- competitive_match_answers · uq_cma_one_double
CREATE UNIQUE INDEX uq_cma_one_double ON public.competitive_match_answers USING btree (match_id, player_id) WHERE (multiplier = 2);

-- competitive_matches · competitive_matches_pkey
CREATE UNIQUE INDEX competitive_matches_pkey ON public.competitive_matches USING btree (id);

-- competitive_matches · idx_cm_arena_creator_live
CREATE INDEX idx_cm_arena_creator_live ON public.competitive_matches USING btree (creator_id, created_at DESC) WHERE ((format = 'blitz'::text) AND (status = ANY (ARRAY['waiting'::text, 'ready'::text, 'active'::text])));

-- competitive_matches · idx_cm_arena_live
CREATE INDEX idx_cm_arena_live ON public.competitive_matches USING btree (format, status, ends_at) WHERE (format = 'blitz'::text);

-- competitive_matches · idx_cm_arena_opponent_live
CREATE INDEX idx_cm_arena_opponent_live ON public.competitive_matches USING btree (opponent_id, created_at DESC) WHERE ((format = 'blitz'::text) AND (status = ANY (ARRAY['waiting'::text, 'ready'::text, 'active'::text])) AND (opponent_id IS NOT NULL));

-- competitive_matches · idx_cm_creator_status
CREATE INDEX idx_cm_creator_status ON public.competitive_matches USING btree (creator_id, status);

-- competitive_matches · idx_cm_opponent_status
CREATE INDEX idx_cm_opponent_status ON public.competitive_matches USING btree (opponent_id, status);

-- competitive_matches · idx_cm_status_created
CREATE INDEX idx_cm_status_created ON public.competitive_matches USING btree (status, created_at);

-- competitive_stats · competitive_stats_pkey
CREATE UNIQUE INDEX competitive_stats_pkey ON public.competitive_stats USING btree (user_id);

-- conversion_events · conversion_events_pkey
CREATE UNIQUE INDEX conversion_events_pkey ON public.conversion_events USING btree (id);

-- conversion_events · idx_conversion_events_action
CREATE INDEX idx_conversion_events_action ON public.conversion_events USING btree (action, created_at DESC);

-- conversion_events · idx_conversion_events_created
CREATE INDEX idx_conversion_events_created ON public.conversion_events USING btree (created_at DESC);

-- conversion_events · idx_conversion_events_user
CREATE INDEX idx_conversion_events_user ON public.conversion_events USING btree (user_id, created_at DESC);

-- custom_flashcards · custom_flashcards_pkey
CREATE UNIQUE INDEX custom_flashcards_pkey ON public.custom_flashcards USING btree (id);

-- custom_flashcards · idx_custom_cards_global
CREATE INDEX idx_custom_cards_global ON public.custom_flashcards USING btree (user_id);

-- custom_flashcards · idx_custom_cards_subject
CREATE INDEX idx_custom_cards_subject ON public.custom_flashcards USING btree (subject);

-- daily_challenge · daily_challenge_pkey
CREATE UNIQUE INDEX daily_challenge_pkey ON public.daily_challenge USING btree (id);

-- daily_challenge · daily_challenge_unique
CREATE UNIQUE INDEX daily_challenge_unique ON public.daily_challenge USING btree (user_id, challenge_date);

-- difficulty_progress · difficulty_progress_pkey
CREATE UNIQUE INDEX difficulty_progress_pkey ON public.difficulty_progress USING btree (id);

-- difficulty_progress · difficulty_progress_unique
CREATE UNIQUE INDEX difficulty_progress_unique ON public.difficulty_progress USING btree (user_id, course_key, difficulty);

-- difficulty_progress · idx_difficulty_progress_user_course
CREATE INDEX idx_difficulty_progress_user_course ON public.difficulty_progress USING btree (user_id, course_key);

-- duel_challenges · duel_challenges_pkey
CREATE UNIQUE INDEX duel_challenges_pkey ON public.duel_challenges USING btree (id);

-- duel_challenges · idx_duel_challenges_target
CREATE INDEX idx_duel_challenges_target ON public.duel_challenges USING btree (target_id, created_at DESC);

-- duel_reactions · duel_reactions_pkey
CREATE UNIQUE INDEX duel_reactions_pkey ON public.duel_reactions USING btree (id);

-- duel_responses · duel_responses_pkey
CREATE UNIQUE INDEX duel_responses_pkey ON public.duel_responses USING btree (id);

-- duel_responses · duel_responses_round_id_user_id_round_index_key
CREATE UNIQUE INDEX duel_responses_round_id_user_id_round_index_key ON public.duel_responses USING btree (round_id, user_id, round_index);

-- duel_rounds · duel_rounds_pkey
CREATE UNIQUE INDEX duel_rounds_pkey ON public.duel_rounds USING btree (id);

-- duel_rounds · idx_duel_rounds_a
CREATE INDEX idx_duel_rounds_a ON public.duel_rounds USING btree (opponent_a);

-- duel_rounds · idx_duel_rounds_b
CREATE INDEX idx_duel_rounds_b ON public.duel_rounds USING btree (opponent_b);

-- duel_waiting · duel_waiting_pkey
CREATE UNIQUE INDEX duel_waiting_pkey ON public.duel_waiting USING btree (id);

-- duel_waiting · duel_waiting_user_key
CREATE UNIQUE INDEX duel_waiting_user_key ON public.duel_waiting USING btree (user_id);

-- duels · duels_pkey
CREATE UNIQUE INDEX duels_pkey ON public.duels USING btree (id);

-- duels · idx_duels_user
CREATE INDEX idx_duels_user ON public.duels USING btree (user_id, created_at DESC);

-- duels · uq_duels_client_request
CREATE UNIQUE INDEX uq_duels_client_request ON public.duels USING btree (user_id, client_request_id) WHERE (client_request_id IS NOT NULL);

-- exams · exams_pkey
CREATE UNIQUE INDEX exams_pkey ON public.exams USING btree (id);

-- exams · idx_exams_user
CREATE INDEX idx_exams_user ON public.exams USING btree (user_id);

-- feedback_submissions · feedback_submissions_pkey
CREATE UNIQUE INDEX feedback_submissions_pkey ON public.feedback_submissions USING btree (id);

-- feedback_submissions · idx_feedback_status
CREATE INDEX idx_feedback_status ON public.feedback_submissions USING btree (status, created_at DESC);

-- generated_questions · generated_questions_pkey
CREATE UNIQUE INDEX generated_questions_pkey ON public.generated_questions USING btree (id);

-- generated_questions · idx_generated_questions_niche
CREATE INDEX idx_generated_questions_niche ON public.generated_questions USING btree (niche);

-- generated_questions · idx_generated_questions_subject
CREATE INDEX idx_generated_questions_subject ON public.generated_questions USING btree (subject);

-- learning_analytics · learning_analytics_pkey
CREATE UNIQUE INDEX learning_analytics_pkey ON public.learning_analytics USING btree (user_id);

-- lecture_audit_log · idx_lecture_audit_classroom
CREATE INDEX idx_lecture_audit_classroom ON public.lecture_audit_log USING btree (classroom_id, created_at DESC);

-- lecture_audit_log · lecture_audit_log_pkey
CREATE UNIQUE INDEX lecture_audit_log_pkey ON public.lecture_audit_log USING btree (id);

-- lecture_cant_hear · lecture_cant_hear_pkey
CREATE UNIQUE INDEX lecture_cant_hear_pkey ON public.lecture_cant_hear USING btree (session_id, user_id);

-- lecture_classroom_invites · idx_lecture_invites_classroom
CREATE INDEX idx_lecture_invites_classroom ON public.lecture_classroom_invites USING btree (classroom_id);

-- lecture_classroom_invites · lecture_classroom_invites_code_key
CREATE UNIQUE INDEX lecture_classroom_invites_code_key ON public.lecture_classroom_invites USING btree (code);

-- lecture_classroom_invites · lecture_classroom_invites_pkey
CREATE UNIQUE INDEX lecture_classroom_invites_pkey ON public.lecture_classroom_invites USING btree (id);

-- lecture_classroom_members · idx_lecture_members_away
CREATE INDEX idx_lecture_members_away ON public.lecture_classroom_members USING btree (status, away_since);

-- lecture_classroom_members · idx_lecture_members_classroom
CREATE INDEX idx_lecture_members_classroom ON public.lecture_classroom_members USING btree (classroom_id);

-- lecture_classroom_members · idx_lecture_members_heartbeat
CREATE INDEX idx_lecture_members_heartbeat ON public.lecture_classroom_members USING btree (status, last_heartbeat_at);

-- lecture_classroom_members · idx_lecture_members_user
CREATE INDEX idx_lecture_members_user ON public.lecture_classroom_members USING btree (user_id);

-- lecture_classroom_members · lecture_classroom_members_pkey
CREATE UNIQUE INDEX lecture_classroom_members_pkey ON public.lecture_classroom_members USING btree (id);

-- lecture_classroom_members · lecture_classroom_members_unique
CREATE UNIQUE INDEX lecture_classroom_members_unique ON public.lecture_classroom_members USING btree (classroom_id, user_id);

-- lecture_classrooms · idx_lecture_classrooms_cancelled
CREATE INDEX idx_lecture_classrooms_cancelled ON public.lecture_classrooms USING btree (owner_id) WHERE (status = 'cancelled'::text);

-- lecture_classrooms · idx_lecture_classrooms_owner
CREATE INDEX idx_lecture_classrooms_owner ON public.lecture_classrooms USING btree (owner_id, status);

-- lecture_classrooms · lecture_classrooms_pkey
CREATE UNIQUE INDEX lecture_classrooms_pkey ON public.lecture_classrooms USING btree (id);

-- lecture_gifts · idx_lecture_gifts_receiver
CREATE INDEX idx_lecture_gifts_receiver ON public.lecture_gifts USING btree (classroom_id, created_at DESC);

-- lecture_gifts · lecture_gifts_pkey
CREATE UNIQUE INDEX lecture_gifts_pkey ON public.lecture_gifts USING btree (id);

-- lecture_gifts · lecture_gifts_request_key_key
CREATE UNIQUE INDEX lecture_gifts_request_key_key ON public.lecture_gifts USING btree (request_key);

-- lecture_marks · lecture_marks_pkey
CREATE UNIQUE INDEX lecture_marks_pkey ON public.lecture_marks USING btree (id);

-- lecture_messages · idx_lecture_messages_room
CREATE INDEX idx_lecture_messages_room ON public.lecture_messages USING btree (classroom_id, id DESC);

-- lecture_messages · lecture_messages_pkey
CREATE UNIQUE INDEX lecture_messages_pkey ON public.lecture_messages USING btree (id);

-- lecture_notes · idx_lecture_notes_classroom
CREATE INDEX idx_lecture_notes_classroom ON public.lecture_notes USING btree (classroom_id, status);

-- lecture_notes · lecture_notes_pkey
CREATE UNIQUE INDEX lecture_notes_pkey ON public.lecture_notes USING btree (id);

-- lecture_poll_votes · lecture_poll_votes_pkey
CREATE UNIQUE INDEX lecture_poll_votes_pkey ON public.lecture_poll_votes USING btree (poll_id, user_id);

-- lecture_polls · lecture_polls_pkey
CREATE UNIQUE INDEX lecture_polls_pkey ON public.lecture_polls USING btree (id);

-- lecture_profiles · lecture_profiles_pkey
CREATE UNIQUE INDEX lecture_profiles_pkey ON public.lecture_profiles USING btree (user_id);

-- lecture_quiz_answers · lecture_quiz_answers_pkey
CREATE UNIQUE INDEX lecture_quiz_answers_pkey ON public.lecture_quiz_answers USING btree (quiz_id, question_id, user_id);

-- lecture_quiz_questions · lecture_quiz_questions_pkey
CREATE UNIQUE INDEX lecture_quiz_questions_pkey ON public.lecture_quiz_questions USING btree (id);

-- lecture_quiz_questions · lecture_quiz_questions_quiz_id_sort_key
CREATE UNIQUE INDEX lecture_quiz_questions_quiz_id_sort_key ON public.lecture_quiz_questions USING btree (quiz_id, sort);

-- lecture_quizzes · lecture_quizzes_pkey
CREATE UNIQUE INDEX lecture_quizzes_pkey ON public.lecture_quizzes USING btree (id);

-- lecture_seat_bundles · idx_lecture_bundles_classroom
CREATE INDEX idx_lecture_bundles_classroom ON public.lecture_seat_bundles USING btree (classroom_id);

-- lecture_seat_bundles · idx_lecture_bundles_refund_state
CREATE INDEX idx_lecture_bundles_refund_state ON public.lecture_seat_bundles USING btree (classroom_id) WHERE (refund_state = ANY (ARRAY['none'::text, 'pending'::text]));

-- lecture_seat_bundles · lecture_seat_bundles_pkey
CREATE UNIQUE INDEX lecture_seat_bundles_pkey ON public.lecture_seat_bundles USING btree (id);

-- lecture_seat_bundles · lecture_seat_bundles_reference_key
CREATE UNIQUE INDEX lecture_seat_bundles_reference_key ON public.lecture_seat_bundles USING btree (reference);

-- lecture_seat_orders · idx_lecture_seat_orders_classroom
CREATE INDEX idx_lecture_seat_orders_classroom ON public.lecture_seat_orders USING btree (classroom_id, status);

-- lecture_seat_orders · lecture_seat_orders_pkey
CREATE UNIQUE INDEX lecture_seat_orders_pkey ON public.lecture_seat_orders USING btree (id);

-- lecture_seat_orders · lecture_seat_orders_reference_key
CREATE UNIQUE INDEX lecture_seat_orders_reference_key ON public.lecture_seat_orders USING btree (reference);

-- lecture_sessions · idx_lecture_sessions_classroom
CREATE INDEX idx_lecture_sessions_classroom ON public.lecture_sessions USING btree (classroom_id, status);

-- lecture_sessions · lecture_sessions_pkey
CREATE UNIQUE INDEX lecture_sessions_pkey ON public.lecture_sessions USING btree (id);

-- lecture_sessions · uq_lecture_sessions_live
CREATE UNIQUE INDEX uq_lecture_sessions_live ON public.lecture_sessions USING btree (classroom_id) WHERE (status = 'live'::text);

-- lecture_stage_slots · idx_lecture_stage_session
CREATE INDEX idx_lecture_stage_session ON public.lecture_stage_slots USING btree (session_id);

-- lecture_stage_slots · lecture_stage_slots_pkey
CREATE UNIQUE INDEX lecture_stage_slots_pkey ON public.lecture_stage_slots USING btree (id);

-- lecture_stage_slots · uq_lecture_stage_slot
CREATE UNIQUE INDEX uq_lecture_stage_slot ON public.lecture_stage_slots USING btree (session_id, user_id);

-- lecturer_permissions · lecturer_permissions_pkey
CREATE UNIQUE INDEX lecturer_permissions_pkey ON public.lecturer_permissions USING btree (user_id);

-- license_renewal_attempts · idx_license_attempts_user
CREATE INDEX idx_license_attempts_user ON public.license_renewal_attempts USING btree (user_id, started_at DESC);

-- license_renewal_attempts · license_renewal_attempts_client_request_key
CREATE UNIQUE INDEX license_renewal_attempts_client_request_key ON public.license_renewal_attempts USING btree (user_id, client_request_id);

-- license_renewal_attempts · license_renewal_attempts_pkey
CREATE UNIQUE INDEX license_renewal_attempts_pkey ON public.license_renewal_attempts USING btree (id);

-- live_event_messages · idx_live_event_messages_event_created
CREATE INDEX idx_live_event_messages_event_created ON public.live_event_messages USING btree (event_id, created_at);

-- live_event_messages · live_event_messages_pkey
CREATE UNIQUE INDEX live_event_messages_pkey ON public.live_event_messages USING btree (id);

-- live_event_reactions · idx_live_event_reactions_event
CREATE INDEX idx_live_event_reactions_event ON public.live_event_reactions USING btree (event_id);

-- live_event_reactions · idx_live_event_reactions_message
CREATE INDEX idx_live_event_reactions_message ON public.live_event_reactions USING btree (message_id);

-- live_event_reactions · live_event_reactions_one_emoji_per_user_per_message
CREATE UNIQUE INDEX live_event_reactions_one_emoji_per_user_per_message ON public.live_event_reactions USING btree (message_id, user_id, emoji);

-- live_event_reactions · live_event_reactions_pkey
CREATE UNIQUE INDEX live_event_reactions_pkey ON public.live_event_reactions USING btree (id);

-- live_events · live_events_pkey
CREATE UNIQUE INDEX live_events_pkey ON public.live_events USING btree (id);

-- loan_profiles · loan_profiles_pkey
CREATE UNIQUE INDEX loan_profiles_pkey ON public.loan_profiles USING btree (user_id);

-- loans · idx_loans_borrower
CREATE INDEX idx_loans_borrower ON public.loans USING btree (borrower_id, status);

-- loans · idx_loans_due
CREATE INDEX idx_loans_due ON public.loans USING btree (due_at) WHERE (status = 'active'::text);

-- loans · idx_loans_lender
CREATE INDEX idx_loans_lender ON public.loans USING btree (lender_id, status);

-- loans · idx_loans_open
CREATE INDEX idx_loans_open ON public.loans USING btree (status) WHERE (status = 'requested'::text);

-- loans · loans_client_request_key
CREATE UNIQUE INDEX loans_client_request_key ON public.loans USING btree (borrower_id, client_request_id);

-- loans · loans_pkey
CREATE UNIQUE INDEX loans_pkey ON public.loans USING btree (id);

-- marketplace_categories · marketplace_categories_name_key
CREATE UNIQUE INDEX marketplace_categories_name_key ON public.marketplace_categories USING btree (name);

-- marketplace_categories · marketplace_categories_pkey
CREATE UNIQUE INDEX marketplace_categories_pkey ON public.marketplace_categories USING btree (id);

-- marketplace_categories · marketplace_categories_slug_key
CREATE UNIQUE INDEX marketplace_categories_slug_key ON public.marketplace_categories USING btree (slug);

-- marketplace_products · idx_marketplace_products_category
CREATE INDEX idx_marketplace_products_category ON public.marketplace_products USING btree (category_id);

-- marketplace_products · idx_marketplace_products_slug
CREATE INDEX idx_marketplace_products_slug ON public.marketplace_products USING btree (slug);

-- marketplace_products · marketplace_products_pkey
CREATE UNIQUE INDEX marketplace_products_pkey ON public.marketplace_products USING btree (id);

-- marketplace_products · marketplace_products_sku_unique
CREATE UNIQUE INDEX marketplace_products_sku_unique ON public.marketplace_products USING btree (sku) WHERE (sku IS NOT NULL);

-- marketplace_products · marketplace_products_slug_key
CREATE UNIQUE INDEX marketplace_products_slug_key ON public.marketplace_products USING btree (slug);

-- marketplace_purchases · idx_marketplace_purchases_user
CREATE INDEX idx_marketplace_purchases_user ON public.marketplace_purchases USING btree (user_id);

-- marketplace_purchases · marketplace_purchases_pkey
CREATE UNIQUE INDEX marketplace_purchases_pkey ON public.marketplace_purchases USING btree (id);

-- marketplace_purchases · marketplace_purchases_reference_key
CREATE UNIQUE INDEX marketplace_purchases_reference_key ON public.marketplace_purchases USING btree (reference);

-- marketplace_purchases · marketplace_purchases_unique
CREATE UNIQUE INDEX marketplace_purchases_unique ON public.marketplace_purchases USING btree (user_id, product_id);

-- marketplace_sellers · marketplace_sellers_pkey
CREATE UNIQUE INDEX marketplace_sellers_pkey ON public.marketplace_sellers USING btree (id);

-- note_attempts · note_attempts_pkey
CREATE UNIQUE INDEX note_attempts_pkey ON public.note_attempts USING btree (id);

-- note_attempts · uq_note_attempts_request
CREATE UNIQUE INDEX uq_note_attempts_request ON public.note_attempts USING btree (note_id, user_id, client_request_id);

-- note_key_points · note_key_points_pkey
CREATE UNIQUE INDEX note_key_points_pkey ON public.note_key_points USING btree (note_id, offset_seconds);

-- note_listens · idx_note_listens_rollup
CREATE INDEX idx_note_listens_rollup ON public.note_listens USING btree (rolled_up, updated_at);

-- note_listens · note_listens_pkey
CREATE UNIQUE INDEX note_listens_pkey ON public.note_listens USING btree (note_id, user_id);

-- note_questions · note_questions_pkey
CREATE UNIQUE INDEX note_questions_pkey ON public.note_questions USING btree (id);

-- note_transcript_lines · note_transcript_lines_pkey
CREATE UNIQUE INDEX note_transcript_lines_pkey ON public.note_transcript_lines USING btree (note_id, line_no);

-- notification_preferences · notification_preferences_pkey
CREATE UNIQUE INDEX notification_preferences_pkey ON public.notification_preferences USING btree (user_id);

-- notifications · idx_notifications_user
CREATE INDEX idx_notifications_user ON public.notifications USING btree (user_id, created_at DESC);

-- notifications · notifications_pkey
CREATE UNIQUE INDEX notifications_pkey ON public.notifications USING btree (id);

-- nursing_licenses · nursing_licenses_pkey
CREATE UNIQUE INDEX nursing_licenses_pkey ON public.nursing_licenses USING btree (user_id);

-- payments · idx_payments_reference
CREATE INDEX idx_payments_reference ON public.payments USING btree (reference);

-- payments · idx_payments_user
CREATE INDEX idx_payments_user ON public.payments USING btree (user_id);

-- payments · payments_pkey
CREATE UNIQUE INDEX payments_pkey ON public.payments USING btree (id);

-- payments · payments_reference_key
CREATE UNIQUE INDEX payments_reference_key ON public.payments USING btree (reference);

-- player_score_awards · player_score_awards_pkey
CREATE UNIQUE INDEX player_score_awards_pkey ON public.player_score_awards USING btree (batch_id);

-- player_stats · idx_player_stats_score
CREATE INDEX idx_player_stats_score ON public.player_stats USING btree (player_score DESC, correct_answers DESC, score_achieved_at, user_id);

-- player_stats · player_stats_pkey
CREATE UNIQUE INDEX player_stats_pkey ON public.player_stats USING btree (user_id);

-- profile_privacy · profile_privacy_pkey
CREATE UNIQUE INDEX profile_privacy_pkey ON public.profile_privacy USING btree (user_id);

-- profile_views · idx_profile_views_profile
CREATE INDEX idx_profile_views_profile ON public.profile_views USING btree (profile_id, viewed_at DESC);

-- profile_views · profile_views_pkey
CREATE UNIQUE INDEX profile_views_pkey ON public.profile_views USING btree (viewer_id, profile_id);

-- profiles · idx_profiles_email
CREATE INDEX idx_profiles_email ON public.profiles USING btree (email);

-- profiles · idx_profiles_referral_code
CREATE INDEX idx_profiles_referral_code ON public.profiles USING btree (referral_code);

-- profiles · idx_profiles_role
CREATE INDEX idx_profiles_role ON public.profiles USING btree (role);

-- profiles · idx_profiles_smart_coins
CREATE INDEX idx_profiles_smart_coins ON public.profiles USING btree (smart_coins DESC);

-- profiles · profiles_pkey
CREATE UNIQUE INDEX profiles_pkey ON public.profiles USING btree (id);

-- push_log · push_log_pkey
CREATE UNIQUE INDEX push_log_pkey ON public.push_log USING btree (id);

-- push_log · push_log_user_id_kind_sent_date_key
CREATE UNIQUE INDEX push_log_user_id_kind_sent_date_key ON public.push_log USING btree (user_id, kind, sent_date);

-- push_subscriptions · idx_push_subscriptions_user
CREATE INDEX idx_push_subscriptions_user ON public.push_subscriptions USING btree (user_id);

-- push_subscriptions · idx_push_subscriptions_vapid_key_hash
CREATE INDEX idx_push_subscriptions_vapid_key_hash ON public.push_subscriptions USING btree (vapid_key_hash);

-- push_subscriptions · push_subscriptions_endpoint_key
CREATE UNIQUE INDEX push_subscriptions_endpoint_key ON public.push_subscriptions USING btree (endpoint);

-- push_subscriptions · push_subscriptions_pkey
CREATE UNIQUE INDEX push_subscriptions_pkey ON public.push_subscriptions USING btree (id);

-- push_subscriptions · push_subscriptions_user_id_idx
CREATE INDEX push_subscriptions_user_id_idx ON public.push_subscriptions USING btree (user_id);

-- question_attempts · idx_question_attempts_user_created
CREATE INDEX idx_question_attempts_user_created ON public.question_attempts USING btree (user_id, created_at DESC);

-- question_attempts · idx_question_attempts_user_topic
CREATE INDEX idx_question_attempts_user_topic ON public.question_attempts USING btree (user_id, topic);

-- question_attempts · question_attempts_pkey
CREATE UNIQUE INDEX question_attempts_pkey ON public.question_attempts USING btree (id);

-- question_feedback · idx_question_feedback_question
CREATE INDEX idx_question_feedback_question ON public.question_feedback USING btree (question_id);

-- question_feedback · idx_question_feedback_rating
CREATE INDEX idx_question_feedback_rating ON public.question_feedback USING btree (rating);

-- question_feedback · question_feedback_pkey
CREATE UNIQUE INDEX question_feedback_pkey ON public.question_feedback USING btree (id);

-- question_feedback · question_feedback_user_question_key
CREATE UNIQUE INDEX question_feedback_user_question_key ON public.question_feedback USING btree (user_id, question_id);

-- questions · idx_questions_active
CREATE INDEX idx_questions_active ON public.questions USING btree (is_active) WHERE (is_active = true);

-- questions · idx_questions_concept
CREATE INDEX idx_questions_concept ON public.questions USING btree (concept_id) WHERE (concept_id IS NOT NULL);

-- questions · idx_questions_course_diff
CREATE INDEX idx_questions_course_diff ON public.questions USING btree (course_id, difficulty);

-- questions · idx_questions_framework
CREATE INDEX idx_questions_framework ON public.questions USING btree (exam_framework) WHERE (exam_framework IS NOT NULL);

-- questions · idx_questions_subject_topic
CREATE INDEX idx_questions_subject_topic ON public.questions USING btree (subject_id, topic_id);

-- questions · questions_pkey
CREATE UNIQUE INDEX questions_pkey ON public.questions USING btree (id);

-- quiz_batch_questions · idx_batch_questions_batch
CREATE INDEX idx_batch_questions_batch ON public.quiz_batch_questions USING btree (batch_id);

-- quiz_batch_questions · quiz_batch_questions_pkey
CREATE UNIQUE INDEX quiz_batch_questions_pkey ON public.quiz_batch_questions USING btree (batch_id, question_id);

-- quiz_batches · idx_quiz_batches_expires
CREATE INDEX idx_quiz_batches_expires ON public.quiz_batches USING btree (expires_at) WHERE (status = ANY (ARRAY['reserved'::text, 'started'::text]));

-- quiz_batches · idx_quiz_batches_user_status
CREATE INDEX idx_quiz_batches_user_status ON public.quiz_batches USING btree (user_id, status);

-- quiz_batches · quiz_batches_pkey
CREATE UNIQUE INDEX quiz_batches_pkey ON public.quiz_batches USING btree (id);

-- quiz_levels · quiz_levels_pkey
CREATE UNIQUE INDEX quiz_levels_pkey ON public.quiz_levels USING btree (id);

-- quiz_questions · idx_quiz_questions_level
CREATE INDEX idx_quiz_questions_level ON public.quiz_questions USING btree (level_id);

-- quiz_questions · quiz_questions_pkey
CREATE UNIQUE INDEX quiz_questions_pkey ON public.quiz_questions USING btree (id);

-- quiz_results · idx_quiz_results_group
CREATE INDEX idx_quiz_results_group ON public.quiz_results USING btree (group_id, created_at DESC);

-- quiz_results · idx_quiz_results_user
CREATE INDEX idx_quiz_results_user ON public.quiz_results USING btree (user_id, created_at DESC);

-- quiz_results · quiz_results_batch_id_key
CREATE UNIQUE INDEX quiz_results_batch_id_key ON public.quiz_results USING btree (batch_id);

-- quiz_results · quiz_results_pkey
CREATE UNIQUE INDEX quiz_results_pkey ON public.quiz_results USING btree (id);

-- quiz_rooms · quiz_rooms_code_key
CREATE UNIQUE INDEX quiz_rooms_code_key ON public.quiz_rooms USING btree (code);

-- quiz_rooms · quiz_rooms_pkey
CREATE UNIQUE INDEX quiz_rooms_pkey ON public.quiz_rooms USING btree (id);

-- referrals · referrals_pkey
CREATE UNIQUE INDEX referrals_pkey ON public.referrals USING btree (id);

-- referrals · referrals_referred_unique
CREATE UNIQUE INDEX referrals_referred_unique ON public.referrals USING btree (referred_id);

-- room_members · room_members_room_user_unique
CREATE UNIQUE INDEX room_members_room_user_unique ON public.room_members USING btree (room_id, user_id);

-- room_members · room_members_user_unique
CREATE UNIQUE INDEX room_members_user_unique ON public.room_members USING btree (user_id);

-- sc_product_catalog · sc_product_catalog_pkey
CREATE UNIQUE INDEX sc_product_catalog_pkey ON public.sc_product_catalog USING btree (product_key);

-- server_config · server_config_pkey
CREATE UNIQUE INDEX server_config_pkey ON public.server_config USING btree (key);

-- service_rating_stats · service_rating_stats_pkey
CREATE UNIQUE INDEX service_rating_stats_pkey ON public.service_rating_stats USING btree (category);

-- service_ratings · idx_service_ratings_category
CREATE INDEX idx_service_ratings_category ON public.service_ratings USING btree (category);

-- service_ratings · service_ratings_pkey
CREATE UNIQUE INDEX service_ratings_pkey ON public.service_ratings USING btree (id);

-- service_ratings · service_ratings_user_category_key
CREATE UNIQUE INDEX service_ratings_user_category_key ON public.service_ratings USING btree (user_id, category);

-- session_listens · idx_session_listens_rollup
CREATE INDEX idx_session_listens_rollup ON public.session_listens USING btree (rolled_up, updated_at);

-- session_listens · session_listens_pkey
CREATE UNIQUE INDEX session_listens_pkey ON public.session_listens USING btree (session_id, user_id);

-- smart_coin_ledger · idx_smart_coin_ledger_user
CREATE INDEX idx_smart_coin_ledger_user ON public.smart_coin_ledger USING btree (user_id, created_at DESC);

-- smart_coin_ledger · smart_coin_ledger_pkey
CREATE UNIQUE INDEX smart_coin_ledger_pkey ON public.smart_coin_ledger USING btree (id);

-- smart_coin_ledger · uq_smart_coin_ledger_client_request
CREATE UNIQUE INDEX uq_smart_coin_ledger_client_request ON public.smart_coin_ledger USING btree (client_request_id) WHERE (client_request_id IS NOT NULL);

-- social_activity_events · idx_social_activity_events_recent
CREATE INDEX idx_social_activity_events_recent ON public.social_activity_events USING btree (occurred_at DESC);

-- social_activity_events · idx_social_activity_events_user
CREATE INDEX idx_social_activity_events_user ON public.social_activity_events USING btree (user_id, occurred_at DESC);

-- social_activity_events · social_activity_events_key
CREATE UNIQUE INDEX social_activity_events_key ON public.social_activity_events USING btree (user_id, event_key);

-- social_activity_events · social_activity_events_pkey
CREATE UNIQUE INDEX social_activity_events_pkey ON public.social_activity_events USING btree (id);

-- social_loans · idx_social_loans_borrower_active
CREATE INDEX idx_social_loans_borrower_active ON public.social_loans USING btree (borrower_id, due_at) WHERE (status = 'active'::text);

-- social_loans · idx_social_loans_borrower_pending
CREATE INDEX idx_social_loans_borrower_pending ON public.social_loans USING btree (borrower_id, created_at DESC) WHERE (status = 'pending'::text);

-- social_loans · idx_social_loans_expiry
CREATE INDEX idx_social_loans_expiry ON public.social_loans USING btree (expires_at) WHERE (status = 'pending'::text);

-- social_loans · idx_social_loans_grace
CREATE INDEX idx_social_loans_grace ON public.social_loans USING btree (grace_ends_at) WHERE (status = 'active'::text);

-- social_loans · idx_social_loans_lender_active
CREATE INDEX idx_social_loans_lender_active ON public.social_loans USING btree (lender_id, due_at) WHERE (status = 'active'::text);

-- social_loans · idx_social_loans_lender_pending
CREATE INDEX idx_social_loans_lender_pending ON public.social_loans USING btree (lender_id, created_at DESC) WHERE (status = 'pending'::text);

-- social_loans · social_loans_client_key
CREATE UNIQUE INDEX social_loans_client_key ON public.social_loans USING btree (borrower_id, client_request_id);

-- social_loans · social_loans_pkey
CREATE UNIQUE INDEX social_loans_pkey ON public.social_loans USING btree (id);

-- social_reports · idx_social_reports_queue
CREATE INDEX idx_social_reports_queue ON public.social_reports USING btree (status, created_at DESC);

-- social_reports · idx_social_reports_reported
CREATE INDEX idx_social_reports_reported ON public.social_reports USING btree (reported_id, created_at DESC);

-- social_reports · social_reports_pkey
CREATE UNIQUE INDEX social_reports_pkey ON public.social_reports USING btree (id);

-- social_sc_requests · idx_social_sc_requests_expiry
CREATE INDEX idx_social_sc_requests_expiry ON public.social_sc_requests USING btree (expires_at) WHERE (status = 'pending'::text);

-- social_sc_requests · idx_social_sc_requests_incoming
CREATE INDEX idx_social_sc_requests_incoming ON public.social_sc_requests USING btree (recipient_id, status, created_at DESC);

-- social_sc_requests · idx_social_sc_requests_outgoing
CREATE INDEX idx_social_sc_requests_outgoing ON public.social_sc_requests USING btree (requester_id, status, created_at DESC);

-- social_sc_requests · social_sc_requests_client_key
CREATE UNIQUE INDEX social_sc_requests_client_key ON public.social_sc_requests USING btree (requester_id, client_request_id);

-- social_sc_requests · social_sc_requests_pkey
CREATE UNIQUE INDEX social_sc_requests_pkey ON public.social_sc_requests USING btree (id);

-- squad_members · squad_members_squad_user_unique
CREATE UNIQUE INDEX squad_members_squad_user_unique ON public.squad_members USING btree (squad_id, user_id);

-- squad_members · squad_members_user_unique
CREATE UNIQUE INDEX squad_members_user_unique ON public.squad_members USING btree (user_id);

-- squad_rewards · squad_rewards_pkey
CREATE UNIQUE INDEX squad_rewards_pkey ON public.squad_rewards USING btree (id);

-- squad_rewards · squad_rewards_user_week_unique
CREATE UNIQUE INDEX squad_rewards_user_week_unique ON public.squad_rewards USING btree (user_id, week_start);

-- squads · squads_code_key
CREATE UNIQUE INDEX squads_code_key ON public.squads USING btree (code);

-- squads · squads_name_key
CREATE UNIQUE INDEX squads_name_key ON public.squads USING btree (name);

-- squads · squads_pkey
CREATE UNIQUE INDEX squads_pkey ON public.squads USING btree (id);

-- study_group_members · idx_study_group_members_group_streak
CREATE INDEX idx_study_group_members_group_streak ON public.study_group_members USING btree (group_id, group_quiz_streak DESC);

-- study_group_members · idx_study_group_members_user
CREATE INDEX idx_study_group_members_user ON public.study_group_members USING btree (user_id);

-- study_group_members · study_group_members_group_id_user_id_key
CREATE UNIQUE INDEX study_group_members_group_id_user_id_key ON public.study_group_members USING btree (group_id, user_id);

-- study_group_members · study_group_members_pkey
CREATE UNIQUE INDEX study_group_members_pkey ON public.study_group_members USING btree (id);

-- study_groups · idx_study_groups_active
CREATE INDEX idx_study_groups_active ON public.study_groups USING btree (is_active);

-- study_groups · idx_study_groups_created
CREATE INDEX idx_study_groups_created ON public.study_groups USING btree (created_at DESC);

-- study_groups · study_groups_pkey
CREATE UNIQUE INDEX study_groups_pkey ON public.study_groups USING btree (id);

-- subscription_plans · subscription_plans_pkey
CREATE UNIQUE INDEX subscription_plans_pkey ON public.subscription_plans USING btree (id);

-- subscription_plans · subscription_plans_slug_key
CREATE UNIQUE INDEX subscription_plans_slug_key ON public.subscription_plans USING btree (slug);

-- subscriptions · idx_subscriptions_reference
CREATE INDEX idx_subscriptions_reference ON public.subscriptions USING btree (reference);

-- subscriptions · idx_subscriptions_user
CREATE INDEX idx_subscriptions_user ON public.subscriptions USING btree (user_id, created_at DESC);

-- subscriptions · subscriptions_pkey
CREATE UNIQUE INDEX subscriptions_pkey ON public.subscriptions USING btree (id);

-- subscriptions · subscriptions_reference_unique
CREATE UNIQUE INDEX subscriptions_reference_unique ON public.subscriptions USING btree (reference);

-- testimonials · testimonials_pkey
CREATE UNIQUE INDEX testimonials_pkey ON public.testimonials USING btree (id);

-- transactions · idx_transactions_reference
CREATE INDEX idx_transactions_reference ON public.transactions USING btree (reference);

-- transactions · idx_transactions_user
CREATE INDEX idx_transactions_user ON public.transactions USING btree (user_id);

-- transactions · transactions_pkey
CREATE UNIQUE INDEX transactions_pkey ON public.transactions USING btree (id);

-- transactions · transactions_reference_key
CREATE UNIQUE INDEX transactions_reference_key ON public.transactions USING btree (reference);

-- user_achievements · user_achievements_pkey
CREATE UNIQUE INDEX user_achievements_pkey ON public.user_achievements USING btree (id);

-- user_achievements · user_achievements_unique
CREATE UNIQUE INDEX user_achievements_unique ON public.user_achievements USING btree (user_id, achievement_id);

-- user_blocks · idx_user_blocks_blocked
CREATE INDEX idx_user_blocks_blocked ON public.user_blocks USING btree (blocked_id);

-- user_blocks · user_blocks_pkey
CREATE UNIQUE INDEX user_blocks_pkey ON public.user_blocks USING btree (blocker_id, blocked_id);

-- user_cosmetics · idx_user_cosmetics_user
CREATE INDEX idx_user_cosmetics_user ON public.user_cosmetics USING btree (user_id);

-- user_cosmetics · user_cosmetics_one_equipped_per_slot
CREATE UNIQUE INDEX user_cosmetics_one_equipped_per_slot ON public.user_cosmetics USING btree (user_id, slot) WHERE equipped;

-- user_cosmetics · user_cosmetics_pair
CREATE UNIQUE INDEX user_cosmetics_pair ON public.user_cosmetics USING btree (user_id, sku);

-- user_cosmetics · user_cosmetics_pkey
CREATE UNIQUE INDEX user_cosmetics_pkey ON public.user_cosmetics USING btree (id);

-- user_course_difficulty · course_difficulty_unique
CREATE UNIQUE INDEX course_difficulty_unique ON public.user_course_difficulty USING btree (user_id, course_key, difficulty);

-- user_course_difficulty · user_course_difficulty_pkey
CREATE UNIQUE INDEX user_course_difficulty_pkey ON public.user_course_difficulty USING btree (id);

-- user_course_quota · idx_course_quota_user
CREATE INDEX idx_course_quota_user ON public.user_course_quota USING btree (user_id);

-- user_course_quota · user_course_quota_pkey
CREATE UNIQUE INDEX user_course_quota_pkey ON public.user_course_quota USING btree (id);

-- user_course_quota · user_course_quota_unique
CREATE UNIQUE INDEX user_course_quota_unique ON public.user_course_quota USING btree (user_id, course_key);

-- user_flashcards · idx_user_flashcards_user
CREATE INDEX idx_user_flashcards_user ON public.user_flashcards USING btree (user_id);

-- user_flashcards · uq_user_flashcards_card
CREATE UNIQUE INDEX uq_user_flashcards_card ON public.user_flashcards USING btree (user_id, flashcard_id);

-- user_flashcards · user_flashcards_pkey
CREATE UNIQUE INDEX user_flashcards_pkey ON public.user_flashcards USING btree (id);

-- user_flashcards · user_flashcards_user_id_flashcard_id_key
CREATE UNIQUE INDEX user_flashcards_user_id_flashcard_id_key ON public.user_flashcards USING btree (user_id, flashcard_id);

-- user_question_history · idx_uqh_user
CREATE INDEX idx_uqh_user ON public.user_question_history USING btree (user_id);

-- user_question_history · idx_uqh_user_batch
CREATE INDEX idx_uqh_user_batch ON public.user_question_history USING btree (user_id, batch_id);

-- user_question_history · user_question_history_pkey
CREATE UNIQUE INDEX user_question_history_pkey ON public.user_question_history USING btree (id);

-- user_question_history · user_question_history_unique
CREATE UNIQUE INDEX user_question_history_unique ON public.user_question_history USING btree (user_id, question_id);

-- user_quiz_progress · idx_quiz_progress_user
CREATE INDEX idx_quiz_progress_user ON public.user_quiz_progress USING btree (user_id);

-- user_quiz_progress · user_quiz_progress_pkey
CREATE UNIQUE INDEX user_quiz_progress_pkey ON public.user_quiz_progress USING btree (id);

-- user_quiz_progress · user_quiz_progress_user_id_level_key_key
CREATE UNIQUE INDEX user_quiz_progress_user_id_level_key_key ON public.user_quiz_progress USING btree (user_id, level_key);

-- user_relationships · idx_relationships_target
CREATE INDEX idx_relationships_target ON public.user_relationships USING btree (target_id);

-- user_relationships · idx_relationships_user
CREATE INDEX idx_relationships_user ON public.user_relationships USING btree (user_id);

-- user_relationships · user_relationships_pair_unique
CREATE UNIQUE INDEX user_relationships_pair_unique ON public.user_relationships USING btree (LEAST(user_id, target_id), GREATEST(user_id, target_id));

-- user_relationships · user_relationships_pkey
CREATE UNIQUE INDEX user_relationships_pkey ON public.user_relationships USING btree (id);

-- user_sessions · idx_user_sessions_session
CREATE INDEX idx_user_sessions_session ON public.user_sessions USING btree (session_id);

-- user_sessions · idx_user_sessions_user
CREATE INDEX idx_user_sessions_user ON public.user_sessions USING btree (user_id, is_active);

-- user_sessions · user_sessions_pkey
CREATE UNIQUE INDEX user_sessions_pkey ON public.user_sessions USING btree (id);

-- user_sessions · user_sessions_session_unique
CREATE UNIQUE INDEX user_sessions_session_unique ON public.user_sessions USING btree (session_id);

-- voting_campaigns · voting_campaigns_pkey
CREATE UNIQUE INDEX voting_campaigns_pkey ON public.voting_campaigns USING btree (id);

-- voting_campaigns · voting_campaigns_slug_key
CREATE UNIQUE INDEX voting_campaigns_slug_key ON public.voting_campaigns USING btree (slug);

-- voting_candidates · idx_voting_candidates_campaign
CREATE INDEX idx_voting_candidates_campaign ON public.voting_candidates USING btree (campaign_id);

-- voting_candidates · voting_candidates_campaign_id_name_key
CREATE UNIQUE INDEX voting_candidates_campaign_id_name_key ON public.voting_candidates USING btree (campaign_id, name);

-- voting_candidates · voting_candidates_pkey
CREATE UNIQUE INDEX voting_candidates_pkey ON public.voting_candidates USING btree (id);

-- voting_options · idx_voting_options_poll
CREATE INDEX idx_voting_options_poll ON public.voting_options USING btree (poll_id);

-- voting_options · voting_options_pkey
CREATE UNIQUE INDEX voting_options_pkey ON public.voting_options USING btree (id);

-- voting_polls · idx_voting_polls_status
CREATE INDEX idx_voting_polls_status ON public.voting_polls USING btree (status, created_at DESC);

-- voting_polls · voting_polls_pkey
CREATE UNIQUE INDEX voting_polls_pkey ON public.voting_polls USING btree (id);

-- voting_responses · idx_voting_responses_option
CREATE INDEX idx_voting_responses_option ON public.voting_responses USING btree (option_id);

-- voting_responses · voting_responses_pkey
CREATE UNIQUE INDEX voting_responses_pkey ON public.voting_responses USING btree (id);

-- voting_responses · voting_responses_unique
CREATE UNIQUE INDEX voting_responses_unique ON public.voting_responses USING btree (poll_id, user_id);

-- wallet_pins · wallet_pins_pkey
CREATE UNIQUE INDEX wallet_pins_pkey ON public.wallet_pins USING btree (user_id);

-- worldbank_loans · idx_worldbank_loans_user
CREATE INDEX idx_worldbank_loans_user ON public.worldbank_loans USING btree (user_id, status, created_at DESC);

-- worldbank_loans · uq_worldbank_loan_request
CREATE UNIQUE INDEX uq_worldbank_loan_request ON public.worldbank_loans USING btree (user_id, client_request_id);

-- worldbank_loans · worldbank_loans_pkey
CREATE UNIQUE INDEX worldbank_loans_pkey ON public.worldbank_loans USING btree (id);

-- ===== FUNCTIONS (pq_get_functiondef verbatim) =====

-- _anon_event_clock_lock
CREATE OR REPLACE FUNCTION public._anon_event_clock_lock()
 RETURNS trigger
 LANGUAGE plpgsql
AS $function$
begin
  -- No clock has ever run on this row, so this is configuration, not an
  -- extension. Allow it.
  if old.event_started_at is null then
    return new;
  end if;

  if new.event_started_at is distinct from old.event_started_at
     or new.event_ends_at is distinct from old.event_ends_at then
    raise exception 'EVENT_CLOCK_IMMUTABLE'
      using errcode = 'P0001',
            hint = 'A live event''s start time and deadline cannot be moved once the event has started.';
  end if;

  return new;
end;
$function$


-- _anon_event_deadline
CREATE OR REPLACE FUNCTION public._anon_event_deadline(p_group bigint)
 RETURNS timestamp with time zone
 LANGUAGE sql
 STABLE
AS $function$
  select g.event_ends_at
    from public.study_groups g
   where g.id = p_group
     and g.type = 'anonymous';
$function$


-- _anon_event_on_activate
CREATE OR REPLACE FUNCTION public._anon_event_on_activate()
 RETURNS trigger
 LANGUAGE plpgsql
AS $function$
begin
  if new.group_state = 'active'
     and (tg_op = 'INSERT' or old.group_state is distinct from 'active')
     and new.event_started_at is null then
    new.event_started_at := now();
    new.event_ends_at    := now() + make_interval(mins => coalesce(new.event_duration_minutes, 60));
  end if;
  return new;
end;
$function$


-- _anon_event_over
CREATE OR REPLACE FUNCTION public._anon_event_over(p_group bigint)
 RETURNS boolean
 LANGUAGE sql
 STABLE
AS $function$
  select coalesce(
    (
      select (g.event_ended_at is not null)
          or (g.event_ends_at is not null and now() >= g.event_ends_at)
        from public.study_groups g
       where g.id = p_group
         and g.type = 'anonymous'
    ),
    false
  );
$function$


-- _anon_event_seat_guard
CREATE OR REPLACE FUNCTION public._anon_event_seat_guard()
 RETURNS trigger
 LANGUAGE plpgsql
AS $function$
declare
  v_group bigint;
begin
  -- Both guarded tables key on `group_id`: study_group_members (v4c) and
  -- anonymous_spectators (v29) are both (group_id, user_id) shaped.
  v_group := new.group_id;
  if public._anon_event_over(v_group) then
    raise exception 'EVENT_ENDED'
      using errcode = 'P0001',
            hint = 'This live event has closed. New seats cannot be granted.';
  end if;
  return new;
end;
$function$


-- _anon_event_state
CREATE OR REPLACE FUNCTION public._anon_event_state(p_group bigint)
 RETURNS text
 LANGUAGE sql
 STABLE
AS $function$
  select case
    when g.id is null or g.type is distinct from 'anonymous' then null
    -- An authorised close, or the deadline passing, both mean the same thing.
    when g.event_ended_at is not null then 'ended'
    when g.event_ends_at is not null and now() >= g.event_ends_at then 'ended'
    when g.group_state = 'wiped' then 'ended'
    -- Still gathering members. There is deliberately NO clock yet: a countdown
    -- here would be a countdown to something that has not started.
    when g.group_state = 'waiting' then 'waiting'
    -- Active but no clock: a room that was already open before this migration
    -- existed. It is genuinely live for members, so it must not be reported as
    -- waiting; it simply has no deadline to count down to, and the client
    -- renders a LIVE pill with no remaining-time figure rather than a fake one.
    when g.event_ends_at is null then 'live'
    when now() >= g.event_ends_at - interval '5 minutes' then 'ending_soon'
    else 'live'
  end
  from (select 1) seed
  left join public.study_groups g on g.id = p_group;
$function$


-- _arena_board
CREATE OR REPLACE FUNCTION public._arena_board(p_count integer DEFAULT 40)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare
  v_ids text[];
begin
  v_ids := array(
    select z.id
    from (
      select c.id,
             c.diff_rank,
             (floor(random() * 1000000000))::int as sub_key,
             (floor(random() * 1000000000))::int as within_subject,
             row_number() over (partition by c.diff_rank order by c.id) as rn_by_diff
      from (
        select q.id,
               case lower(coalesce(q.difficulty, ''))
                 when 'easy' then 0
                 when 'moderate' then 1
                 when 'hard' then 2
                 when 'expert' then 3
                 else 0
               end as diff_rank
        from public.questions q
        where q.exam_framework = 'NMCN'
          and q.is_active
          and q.question_text is not null
          and q.correct_answer is not null
          and q.options is not null
          and jsonb_typeof(q.options) = 'array'
          and jsonb_array_length(q.options) >= 2
      ) c
    ) z
    left join (
      select t.fill_rank, t.want from (values (0, 8), (1, 12), (2, 12), (3, 8)) as t(fill_rank, want)
    ) t on t.fill_rank = z.diff_rank
    order by
      (case when z.rn_by_diff <= coalesce(t.want, 0) then 0 else 1 end),
      z.sub_key,
      z.within_subject
    limit p_count
  );

  if v_ids is null or array_length(v_ids, 1) < 4 then
    return null;
  end if;

  return (
    select coalesce(jsonb_agg(x.id::text order by x.ord), '[]'::jsonb)
    from unnest(v_ids) with ordinality as x(id, ord)
  );
end;
$function$


-- _arena_bot_id
CREATE OR REPLACE FUNCTION public._arena_bot_id(p_bot text)
 RETURNS uuid
 LANGUAGE sql
 IMMUTABLE
AS $function$
  select md5('arena:bot:' || coalesce(p_bot, 'house'))::uuid;
$function$


-- _arena_bot_rules
CREATE OR REPLACE FUNCTION public._arena_bot_rules()
 RETURNS jsonb
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  select coalesce(
    (select value from public.server_config where key = 'arena_bot_rules'),
    '{"win_rates":{"house":0.40,"zainab":0.60,"apollo":0.90},
      "accuracy":{"win":0.93,"lose":0.42}}'::jsonb);
$function$


-- _arena_bot_skill
CREATE OR REPLACE FUNCTION public._arena_bot_skill(p_bot text)
 RETURNS numeric
 LANGUAGE sql
 IMMUTABLE
AS $function$
  select case p_bot
           when 'apollo' then 0.78
           when 'zainab' then 0.62
           else 0.55
         end;
$function$


-- _arena_bot_turn
CREATE OR REPLACE FUNCTION public._arena_bot_turn(p_match_id uuid, p_index integer)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare
  v_m public.competitive_matches%rowtype;
  v_bot uuid;
  v_qid text;
  v_opts jsonb;
  v_correct text;
  v_wrong jsonb;
  v_is_correct boolean := false;
  v_skip boolean := false;
  v_mult int := 1;
  v_pick text;
  v_points int := 0;
  v_skill numeric;
begin
  select * into v_m from public.competitive_matches where id = p_match_id;
  if v_m.id is null or v_m.opponent_bot is null then
    return null;
  end if;
  if p_index < 0 or p_index >= v_m.question_count then
    return null;
  end if;

  v_bot := public._arena_bot_id(v_m.opponent_bot);

  if exists (
    select 1 from public.competitive_match_answers
    where match_id = p_match_id and player_id = v_bot and question_index = p_index
  ) then
    return jsonb_build_object('ok', true, 'replay', true);
  end if;

  v_qid := jsonb_array_element_text(v_m.question_ids, p_index);
  select q.options, q.correct_answer into v_opts, v_correct
  from public.questions q
  where q.id::text = v_qid and q.exam_framework = 'NMCN' and q.is_active;
  if v_opts is null or v_correct is null then
    return null;
  end if;

  -- THE ONLY CHANGE. The bot plays at 0.93 when this match was decided a win
  -- for it and 0.42 when it was decided a loss, instead of one flat skill.
  -- A null bot_will_win (a match created before v86) falls back to the old
  -- flat skill so historical rows are not rewritten retroactively.
  if v_m.bot_will_win is null then
    v_skill := public._arena_bot_skill(v_m.opponent_bot);
  else
    v_skill := coalesce(
      ((public._arena_bot_rules() -> 'accuracy')
        ->> (case when v_m.bot_will_win then 'win' else 'lose' end))::numeric,
      case when v_m.bot_will_win then 0.93 else 0.42 end);
  end if;

  -- The bot spends its ONE Double on the same deterministic mid-board question
  -- every match, so the power-up is visible and testable rather than random.
  if p_index = (v_m.question_count / 2)
     and not exists (
       select 1 from public.competitive_match_answers
       where match_id = p_match_id and player_id = v_bot and multiplier = 2
     ) then
    v_mult := 2;
  end if;

  -- Same skip semantics as a human skip: 0 points, counted as skipped.
  if random()::numeric < 0.03 then
    v_skip := true;
    v_pick := null;
    v_is_correct := false;
    v_points := 0;
  elsif random()::numeric < v_skill then
    v_is_correct := true;
    v_pick := v_correct;
    v_points := v_mult;
  else
    v_is_correct := false;
    select coalesce(jsonb_agg(e), '[]'::jsonb) into v_wrong
    from jsonb_array_elements_text(v_opts) e
    where public._cm_normalize_answer(e) <> public._cm_normalize_answer(v_correct);
    if v_wrong is null or jsonb_array_length(v_wrong) = 0 then
      v_is_correct := true;
      v_pick := v_correct;
      v_points := v_mult;
    else
      v_pick := v_wrong[(floor(random() * jsonb_array_length(v_wrong)) + 1)::int];
      v_points := 0;
    end if;
  end if;

  insert into public.competitive_match_answers
    (match_id, player_id, question_index, selected_answer, is_correct,
     multiplier, points, skipped, is_bot)
  values
    (p_match_id, v_bot, p_index, v_pick, v_is_correct,
     v_mult, v_points, v_skip, true)
    on conflict (match_id, player_id, question_index) do nothing;

  return jsonb_build_object('ok', true, 'points', v_points,
                            'correct', v_is_correct, 'skipped', v_skip);
end;
$function$


-- _arena_bot_win_rate
CREATE OR REPLACE FUNCTION public._arena_bot_win_rate(p_bot text)
 RETURNS numeric
 LANGUAGE sql
 STABLE
AS $function$
  select coalesce(
    ((public._arena_bot_rules() -> 'win_rates') ->> p_bot)::numeric,
    0.5);
$function$


-- _arena_claim_write
CREATE OR REPLACE FUNCTION public._arena_claim_write()
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
begin
  perform set_config('arena.write', '1', true);
end;
$function$


-- _arena_create_match_core
CREATE OR REPLACE FUNCTION public._arena_create_match_core(p_mode text DEFAULT 'duel'::text, p_stake integer DEFAULT 0, p_opponent_id uuid DEFAULT NULL::uuid, p_bot text DEFAULT NULL::text, p_practice boolean DEFAULT false)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare
  v_user uuid := auth.uid();
  v_rules jsonb;
  v_count int;
  v_dur int;
  v_prof public.profiles%rowtype;
  v_opp_prof public.profiles%rowtype;
  v_m uuid;
  v_qids jsonb;
  v_questions jsonb;
  v_bot text := p_bot;
  v_opp uuid := p_opponent_id;
  v_practice boolean := coalesce(p_practice, false);
  v_stake int := coalesce(p_stake, 0);
  v_min int;
  v_existing uuid;
  v_res jsonb;
  v_status text;
  v_locks text[];
  v_lock text;
begin
  if v_user is null then
    return jsonb_build_object('ok', false, 'error', 'UNAUTHENTICATED');
  end if;
  perform public._arena_claim_write();

  v_rules := public._arena_rules();
  v_count := coalesce((v_rules ->> 'question_count')::int, 40);
  v_dur := coalesce((v_rules ->> 'duration_seconds')::int, 90);

  select * into v_prof from public.profiles where id = v_user;
  if v_prof.id is null then
    return jsonb_build_object('ok', false, 'error', 'NO_PROFILE');
  end if;
  if p_mode <> 'duel' then
    return jsonb_build_object('ok', false, 'error', 'ARENA_IS_1V1');
  end if;

  -- Practice is tutor-only and always free: the stake is forced to 0 server-side
  -- so a client can never buy a coinless duel against a human.
  if v_practice then
    if v_bot is null then
      return jsonb_build_object('ok', false, 'error', 'PRACTICE_NEEDS_BOT');
    end if;
    if v_opp is not null then
      return jsonb_build_object('ok', false, 'error', 'PRACTICE_IS_SOLO');
    end if;
    v_stake := 0;
  elsif v_bot is null and v_opp is null then
    return jsonb_build_object('ok', false, 'error', 'OPPONENT_REQUIRED');
  elsif not exists (
    select 1 from jsonb_array_elements_text(coalesce(v_rules -> 'stakes', '[2]'::jsonb)) t
    where t::int = v_stake
  ) then
    return jsonb_build_object('ok', false, 'error', 'INVALID_STAKE');
  end if;

  -- v107: activation is no longer required. A staked duel needs 5 SC; practice
  -- (stake forced to 0 above) does not.
  v_min := greatest(v_stake, 5);
  if not v_practice and coalesce(v_prof.smart_coins, 0) < v_min then
    return jsonb_build_object('ok', false, 'error', 'INSUFFICIENT_SC',
                              'balance', coalesce(v_prof.smart_coins, 0),
                              'minCoins', v_min);
  end if;

  if v_bot is not null and v_bot not in ('house', 'apollo', 'zainab') then
    return jsonb_build_object('ok', false, 'error', 'INVALID_BOT');
  elsif v_bot is not null then
    v_opp := null;
  elsif v_opp = v_user then
    return jsonb_build_object('ok', false, 'error', 'INVALID_OPPONENT');
  end if;

  perform public._arena_touch_presence(v_user);

  -- Concurrency: advisory lock on BOTH players in sorted order.
  v_locks := array(
    select distinct unnest(
      array[v_user::text, coalesce(v_opp::text, v_user::text)]) order by 1);
  foreach v_lock in array v_locks loop
    perform pg_advisory_xact_lock(hashtext('arena_user:' || v_lock));
  end loop;

  if v_opp is not null then
    select * into v_opp_prof from public.profiles where id = v_opp;
    if v_opp_prof.id is null then
      return jsonb_build_object('ok', false, 'error', 'OPPONENT_NOT_FOUND');
    end if;
    if coalesce(v_opp_prof.smart_coins, 0) < v_min then
      return jsonb_build_object('ok', false, 'error', 'OPPONENT_INSUFFICIENT_SC',
                                'minCoins', v_min);
    end if;
  end if;

  -- Replay for a racing pair: both callers get the SAME match id + SAME board.
  select cm.id into v_existing
  from public.competitive_matches cm
  where cm.format = 'blitz'
    and cm.status in ('waiting', 'ready', 'active')
    and cm.stake = v_stake
    and cm.opponent_bot is not distinct from v_bot
    and cm.created_at > now() - interval '10 minutes'
    and ((cm.creator_id = v_user and cm.opponent_id is not distinct from v_opp)
      or (v_opp is not null and cm.creator_id = v_opp and cm.opponent_id = v_user))
  order by cm.created_at desc
  limit 1;

  if v_existing is not null then
    v_questions := public._cm_serve_questions(
      (select cm.question_ids from public.competitive_matches cm where cm.id = v_existing));
    if v_questions is null then
      return jsonb_build_object('ok', false, 'error', 'MATCH_TAMPERED');
    end if;
    return jsonb_build_object('ok', true, 'replay', true, 'matchId', v_existing,
                              'status', (select cm.status from public.competitive_matches cm where cm.id = v_existing),
                              'format', 'blitz', 'stake', v_stake,
                              'practice', v_practice,
                              'opponentBot', v_bot, 'questionCount', v_count,
                              'balance', coalesce((select smart_coins from public.profiles where id = v_user), 0),
                              'questions', v_questions);
  end if;

  -- ONE active match per player (safe now: both players are locked above).
  if public._arena_in_active_match(v_user) is not null then
    return jsonb_build_object('ok', false, 'error', 'ALREADY_IN_MATCH',
                              'matchId', public._arena_in_active_match(v_user));
  end if;
  if v_opp is not null and public._arena_in_active_match(v_opp) is not null then
    return jsonb_build_object('ok', false, 'error', 'OPPONENT_BUSY',
                              'matchId', public._arena_in_active_match(v_opp));
  end if;

  v_qids := public._arena_board(v_count);
  if v_qids is null then
    return jsonb_build_object('ok', false, 'error', 'NO_QUESTIONS');
  end if;
  v_questions := public._cm_serve_questions(v_qids);
  if v_questions is null then
    return jsonb_build_object('ok', false, 'error', 'MATCH_TAMPERED');
  end if;

  v_m := gen_random_uuid();
  v_status := case when v_bot is not null then 'ready' else 'waiting' end;

  begin
    insert into public.competitive_matches
      (id, match_type, stake, status, framework, format,
       creator_id, opponent_id, opponent_bot, question_ids, question_count,
       creator_ready, opponent_ready, ready_at, duration_seconds,
       wager_creator_held, wager_opponent_held, escrow_amount,
       last_seen_creator_at, last_seen_opponent_at)
    values
      (v_m, 'duel', v_stake, v_status, 'NMCN', 'blitz',
       v_user, v_opp, v_bot, v_qids, jsonb_array_length(v_qids),
       true, (v_bot is not null), (case when v_bot is not null then now() else null end),
       v_dur,
       (v_stake = 0), (v_stake > 0 and v_opp is not null), 0,
       now(), (case when v_opp is not null then now() else null end));

    -- Practice moves no coins: there is nothing to escrow.
    if v_stake > 0 then
      v_res := public._arena_hold(v_m, v_user, v_stake);
      if not coalesce((v_res ->> 'ok')::boolean, false) then
        raise exception 'ESCROW_CREATOR_FAILED' using errcode = 'P0001';
      end if;

      if v_opp is not null then
        v_res := public._arena_hold(v_m, v_opp, v_stake);
        if not coalesce((v_res ->> 'ok')::boolean, false) then
          raise exception 'ESCROW_OPPONENT_FAILED' using errcode = 'P0001';
        end if;
      end if;
    end if;

    update public.competitive_matches
       set wager_creator_held = (v_stake > 0),
           wager_opponent_held = (v_stake > 0 and v_opp is not null),
           escrow_amount = v_stake * (case when v_opp is not null then 2 else 1 end)
     where id = v_m;
  exception when others then
    return jsonb_build_object(
      'ok', false, 'error', 'ESCROW_FAILED',
      'detail', case when sqlerrm like '%ESCROW_OPPONENT%' then 'OPPONENT_INSUFFICIENT_SC'
                     else 'INSUFFICIENT_SC' end,
      'balance', coalesce((select smart_coins from public.profiles where id = v_user), 0));
  end;

  perform public._arena_log(v_m, v_user, 'created', jsonb_build_object(
    'stake', v_stake, 'bot', v_bot, 'opponent', v_opp, 'practice', v_practice,
    'escrow', v_stake * (case when v_opp is not null then 2 else 1 end)));

  delete from public.arena_queue where user_id in (v_user, v_opp);

  return jsonb_build_object('ok', true, 'replay', false, 'matchId', v_m,
                            'status', v_status, 'format', 'blitz',
                            'stake', v_stake, 'practice', v_practice,
                            'opponentBot', v_bot,
                            'durationSeconds', v_dur,
                            'escrowed', v_stake * (case when v_opp is not null then 2 else 1 end),
                            'questionCount', jsonb_array_length(v_qids),
                            'balance', coalesce((select smart_coins from public.profiles where id = v_user), 0),
                            'questions', v_questions);
end;
$function$


-- _arena_expire_invites
CREATE OR REPLACE FUNCTION public._arena_expire_invites()
 RETURNS integer
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare
  v_window int;
  v_n int;
begin
  v_window := coalesce((public._arena_rules() ->> 'invite_expiry_seconds')::int, 600);
  update public.arena_invites
     set status = 'expired', responded_at = now()
   where status = 'pending'
     and created_at < now() - make_interval(secs => v_window);
  get diagnostics v_n = row_count;
  return v_n;
end;
$function$


-- _arena_flow_ms
CREATE OR REPLACE FUNCTION public._arena_flow_ms(p_events jsonb, p_user uuid, p_elapsed_ms bigint)
 RETURNS bigint
 LANGUAGE plpgsql
 IMMUTABLE SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
declare
  v_on boolean := false;
  v_prev bigint := 0;
  v_total bigint := 0;
  ev record;
begin
  if p_events is null or p_user is null
     or jsonb_typeof(p_events) <> 'array' then
    return 0;
  end if;

  for ev in
    select coalesce((e->>'at')::bigint, 0) as at_ms,
           coalesce((e->>'active')::boolean, false) as active
    from jsonb_array_elements(p_events) with ordinality as t(e, ord)
    where e->>'by' = p_user::text
    order by coalesce((e->>'at')::bigint, 0), ord
  loop
    if v_on then
      v_total := v_total + greatest(0, ev.at_ms - v_prev);
    end if;
    v_on := ev.active;
    v_prev := ev.at_ms;
  end loop;

  if v_on then
    v_total := v_total + greatest(0, p_elapsed_ms - v_prev);
  end if;

  return v_total;
end;
$function$


-- _arena_flow_state
CREATE OR REPLACE FUNCTION public._arena_flow_state(p_events jsonb, p_user uuid)
 RETURNS jsonb
 LANGUAGE sql
 IMMUTABLE SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
  select coalesce(
    (
      select jsonb_build_object(
        'active', coalesce((e->>'active')::boolean, false),
        'pace', coalesce((e->>'pace')::integer, 6)
      )
      from jsonb_array_elements(
             case when jsonb_typeof(p_events) = 'array'
                  then p_events else '[]'::jsonb end
           ) with ordinality as t(e, ord)
      where p_user is not null
        and e->>'by' = p_user::text
      order by ord desc
      limit 1
    ),
    jsonb_build_object('active', false, 'pace', 6)
  );
$function$


-- _arena_guard_answers
CREATE OR REPLACE FUNCTION public._arena_guard_answers()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare
  v_id uuid := coalesce(new.match_id, old.match_id);
  v_format text;
begin
  select cm.format into v_format
  from public.competitive_matches cm where cm.id = v_id;

  if coalesce(v_format, 'sudden_death') = 'blitz'
     and coalesce(current_setting('arena.write', true), '') <> '1' then
    raise exception 'ARENA_REQUIRES_ARENA_RPC' using errcode = '42501';
  end if;
  return coalesce(new, old);
end;
$function$


-- _arena_guard_match_ins
CREATE OR REPLACE FUNCTION public._arena_guard_match_ins()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
begin
  -- Blitz is arena-only: no legacy RPC may mint one (that would bypass escrow).
  if new.format = 'blitz'
     and coalesce(current_setting('arena.write', true), '') <> '1' then
    raise exception 'BLITZ_REQUIRES_ARENA' using errcode = '42501';
  end if;
  return new;
end;
$function$


-- _arena_guard_match_upd
CREATE OR REPLACE FUNCTION public._arena_guard_match_upd()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
begin
  if coalesce(old.format, 'sudden_death') = 'blitz'
     and coalesce(current_setting('arena.write', true), '') <> '1' then
    raise exception 'ARENA_REQUIRES_ARENA_RPC' using errcode = '42501';
  end if;
  return new;
end;
$function$


-- _arena_hold
CREATE OR REPLACE FUNCTION public._arena_hold(p_match uuid, p_user uuid, p_stake integer, p_reason text DEFAULT 'arena_wager_hold'::text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare
  v_req uuid;
  v_res jsonb;
begin
  if p_user is null then
    return jsonb_build_object('ok', false, 'error', 'NO_USER');
  end if;
  v_req := md5('arena:hold:' || p_match::text || ':' || p_user::text)::uuid;
  v_res := public._sc_apply(
    p_user, -p_stake, p_reason, 'arena', 'spend',
    'competitive_match', p_match::text,
    jsonb_build_object('match_id', p_match::text, 'escrow', true,
                       'stake', p_stake),
    v_req);
  return v_res;
end;
$function$


-- _arena_in_active_match
CREATE OR REPLACE FUNCTION public._arena_in_active_match(p_user uuid)
 RETURNS uuid
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  select cm.id
  from public.competitive_matches cm
  where cm.format = 'blitz'
    and cm.status in ('waiting', 'ready', 'active')
    and (cm.creator_id = p_user or cm.opponent_id = p_user)
  order by cm.created_at desc
  limit 1;
$function$


-- _arena_log
CREATE OR REPLACE FUNCTION public._arena_log(p_match uuid, p_actor uuid, p_kind text, p_meta jsonb DEFAULT '{}'::jsonb)
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
begin
  insert into public.arena_match_events (match_id, actor_id, kind, meta)
  values (p_match, p_actor, p_kind, coalesce(p_meta, '{}'::jsonb));
exception when others then
  -- Auditing must never break a settlement.
  null;
end;
$function$


-- _arena_name
CREATE OR REPLACE FUNCTION public._arena_name(p_match competitive_matches, p_user uuid)
 RETURNS text
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare
  v_name text;
begin
  if p_user is null then
    return case p_match.opponent_bot
             when 'apollo' then 'Prof. Apollo'
             when 'zainab' then 'Nurse Zainab'
             else 'The House'
           end;
  end if;
  select coalesce(cp.display_name, 'Rival Scholar') into v_name
  from public.community_profiles cp where cp.id = p_user;
  return v_name;
end;
$function$


-- _arena_no_activity_sweep
CREATE OR REPLACE FUNCTION public._arena_no_activity_sweep()
 RETURNS integer
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare
  v_window int;
  v_voided int := 0;
  v_row record;
begin
  perform public._arena_claim_write();

  -- Deliberately tighter than no_show_seconds (120). This branch only fires
  -- when NOBODY has answered, which 9.3 also matches - 9.3 stays in place as
  -- the backstop for the pathological case where an answer exists but the
  -- clock still never opened.
  v_window := coalesce(
    (public._arena_rules() ->> 'no_activity_seconds')::int, 30);

  for v_row in
    select m.id
      from public.competitive_matches m
     where m.format = 'blitz'
       and m.status = 'ready'
       and m.starts_at is null          -- clock assigned but not opened
       and m.ready_at is not null       -- BOTH players are in
       and m.opponent_bot is null       -- never touch tutor practice
       and m.opponent_id is not null    -- two humans only
       and coalesce(m.stake, 0) > 0     -- practice is stake 0; never refundable
       and not exists (
             select 1 from public.competitive_match_answers a
              where a.match_id = m.id)  -- neither player has answered at all
       and now() > m.ready_at + make_interval(secs => v_window)
     limit 50
  loop
    perform public._arena_resolve(v_row.id, 'no_show', null, null, true);
    v_voided := v_voided + 1;
  end loop;

  return v_voided;
end;
$function$


-- _arena_pair_dueled
CREATE OR REPLACE FUNCTION public._arena_pair_dueled(p_a uuid, p_b uuid)
 RETURNS boolean
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  select exists (
    select 1
      from public.competitive_matches cm
     where cm.format = 'blitz'
       and cm.status = 'completed'
       and ((cm.creator_id = p_a and cm.opponent_id = p_b)
         or (cm.creator_id = p_b and cm.opponent_id = p_a))
  );
$function$


-- _arena_players
CREATE OR REPLACE FUNCTION public._arena_players(p_m competitive_matches)
 RETURNS uuid[]
 LANGUAGE sql
 STABLE
AS $function$
  select coalesce(array(
    select u from (values (p_m.creator_id), (p_m.opponent_id)) as x(u)
    where u is not null
  ), '{}'::uuid[]);
$function$


-- _arena_release
CREATE OR REPLACE FUNCTION public._arena_release(p_match uuid, p_user uuid, p_amount integer, p_reason text, p_type text DEFAULT 'earn'::text, p_meta jsonb DEFAULT '{}'::jsonb)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare
  v_req uuid;
  v_res jsonb;
begin
  if p_user is null or p_amount = 0 then
    return jsonb_build_object('ok', true, 'skipped', true, 'amount', 0);
  end if;
  v_req := md5('arena:release:' || p_match::text || ':' || p_user::text)::uuid;
  v_res := public._sc_apply(
    p_user, p_amount, p_reason, 'arena', p_type,
    'competitive_match', p_match::text,
    p_meta || jsonb_build_object('match_id', p_match::text),
    v_req);
  return v_res;
end;
$function$


-- _arena_resolve
CREATE OR REPLACE FUNCTION public._arena_resolve(p_match_id uuid, p_reason text, p_leaver uuid DEFAULT NULL::uuid, p_actor uuid DEFAULT NULL::uuid, p_force boolean DEFAULT false)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare
  v_user uuid := auth.uid();
  v_m public.competitive_matches%rowtype;
  v_match_key text;
  v_players uuid[];
  v_p uuid;
  v_bot_id uuid;
  v_s1 jsonb;
  v_s2 jsonb;
  v_score jsonb;
  v_res jsonb;
  v_req uuid;
  v_release int;
  v_oc text;
  v_delta int;
  v_settled boolean;
  v_bal jsonb;
  v_breakdown jsonb := '[]'::jsonb;
  v_winner uuid := null;
  v_draw boolean := false;
  v_name text;
  v_opp_id uuid;
  v_status text;
  v_reason text;
  v_settled_count int := 0;
  v_stake int;
begin
  -- Re-read under a per-match advisory lock.
  v_match_key := 'arena_match:' || p_match_id::text;
  perform pg_advisory_xact_lock(hashtext(v_match_key));

  select * into v_m from public.competitive_matches where id = p_match_id;
  if v_m.id is null then
    return jsonb_build_object('ok', false, 'error', 'MATCH_NOT_FOUND');
  end if;
  v_stake := coalesce(v_m.stake, 0);

  -- Terminal replay: the stored verdict wins, nothing moves twice.
  if v_m.status in ('completed', 'abandoned') then
    return jsonb_build_object(
      'ok', true, 'replay', true, 'matchId', p_match_id,
      'status', v_m.status, 'outcome', v_m.outcome,
      'breakdown', coalesce(v_m.outcome -> 'breakdown', '[]'::jsonb),
      'draw', coalesce((v_m.outcome ->> 'draw')::boolean, false),
      'winnerId', v_m.outcome -> 'winnerId',
      'reason', coalesce(v_m.abandon_reason, v_m.outcome ->> 'reason'),
      'youWon', (v_m.winner_id is not null and v_m.winner_id = v_user),
      'myDelta', coalesce(v_m.outcome -> 'deltas' ->> v_user::text, '0')::int,
      'myOutcome', coalesce(v_m.outcome -> 'outcomes' ->> v_user::text, 'draw'),
      'balance', (select smart_coins from public.profiles where id = v_user));
  end if;

  if p_reason = 'time' and not p_force then
    if v_m.starts_at is null then
      return jsonb_build_object('ok', false, 'error', 'MATCH_NOT_STARTED');
    end if;
    if now() < v_m.ends_at then
      return jsonb_build_object(
        'ok', false, 'error', 'BLITZ_NOT_ENDED', 'matchId', p_match_id,
        'endsAt', v_m.ends_at,
        'remainingMs', (extract(epoch from (v_m.ends_at - now())) * 1000)::bigint);
    end if;
  end if;
  if p_reason in ('cancel', 'no_show') and v_m.starts_at is not null
     and not p_force then
    return jsonb_build_object('ok', false, 'error', 'MATCH_ALREADY_STARTED');
  end if;
  if p_reason in ('forfeit', 'grace_expired')
     and v_m.status not in ('ready', 'active') then
    return jsonb_build_object('ok', false, 'error', 'MATCH_NOT_FORFEITABLE',
                              'status', v_m.status);
  end if;

  v_players := public._arena_players(v_m);
  v_bot_id := case when v_m.opponent_bot is not null
                   then public._arena_bot_id(v_m.opponent_bot) else null end;

  -- 4.1 Scorecards. Identical query for humans and bots.
  if v_m.opponent_bot is not null then
    v_s1 := public._arena_score(p_match_id, v_players[1]);
    v_s2 := public._arena_score(p_match_id, v_bot_id);
  else
    v_s1 := public._arena_score(p_match_id, v_players[1]);
    v_s2 := public._arena_score(p_match_id, v_players[2]);
  end if;

  -- 4.2 Verdict (unchanged: points DESC, correct DESC, else DRAW).
  if p_reason = 'time' then
    if (v_s1 ->> 'points')::int > (v_s2 ->> 'points')::int then
      v_winner := v_players[1];
    elsif (v_s1 ->> 'points')::int < (v_s2 ->> 'points')::int then
      if v_m.opponent_bot is not null then
        v_winner := null; v_draw := false;
      else
        v_winner := v_players[2];
      end if;
    elsif (v_s1 ->> 'correct')::int > (v_s2 ->> 'correct')::int then
      v_winner := v_players[1];
    elsif (v_s1 ->> 'correct')::int < (v_s2 ->> 'correct')::int then
      if v_m.opponent_bot is not null then
        v_winner := null; v_draw := false;
      else
        v_winner := v_players[2];
      end if;
    else
      v_draw := true;
    end if;
    v_status := 'completed';
    v_reason := 'time';
  elsif p_reason in ('forfeit', 'grace_expired') then
    v_status := 'abandoned';
    v_reason := p_reason;
  else
    v_status := 'abandoned';
    v_reason := p_reason;
    v_draw := true;
  end if;

  -- 4.3 Release the escrow.
  foreach v_p in array v_players loop
    v_score := public._arena_score(p_match_id, v_p);
    v_release := 0;
    v_oc := 'draw';

    if p_reason = 'time' then
      if v_draw then
        v_release := v_stake; v_oc := 'draw';
      elsif v_winner = v_p then
        v_release := v_stake * 2; v_oc := 'win';
      else
        v_release := 0; v_oc := 'loss';
      end if;
    elsif p_reason in ('forfeit', 'grace_expired') then
      if v_p = p_leaver then
        v_release := 0; v_oc := 'loss';
      else
        v_release := v_stake; v_oc := 'draw';   -- refunded
      end if;
    else
      v_release := v_stake; v_oc := 'draw';     -- cancelled: refund both
    end if;

    -- The stake was debited at create, so the NET movement is the release
    -- minus what was held: +stake / -stake / 0.
    v_delta := v_release - v_stake;

    v_settled := true;
    v_bal := to_jsonb(coalesce(
      (select p2.smart_coins from public.profiles p2 where p2.id = v_p), 0));

    if v_stake > 0 and v_release <> 0 then
      v_res := public._arena_release(
        p_match_id, v_p, v_release,
        case when v_release > v_stake then 'arena_win'
             when p_reason in ('forfeit', 'grace_expired') then 'arena_forfeit_refund'
             else 'arena_refund' end,
        case when p_reason = 'time' and v_oc = 'win' then 'earn' else 'refund' end,
        jsonb_build_object('stake', v_stake, 'reason', p_reason,
                           'outcome', v_oc, 'points', v_score -> 'points'));
      v_settled := coalesce((v_res ->> 'ok')::boolean, false);
      if v_settled then
        -- The release moved the balance, so re-read it rather than trusting the
        -- pre-release value.
        v_bal := to_jsonb(coalesce(
          (v_res ->> 'balanceAfter')::int,
          (select p2.smart_coins from public.profiles p2 where p2.id = v_p), 0));
      end if;
      if v_settled then v_settled_count := v_settled_count + 1; end if;
    end if;

    -- Opponent identity for the history row.
    if v_p = v_m.creator_id then
      v_opp_id := v_m.opponent_id;
      v_name := public._arena_name(v_m, v_m.opponent_id);
    else
      v_opp_id := v_m.creator_id;
      v_name := public._arena_name(v_m, v_m.creator_id);
    end if;

    -- A free practice match is not a duel: no history row, no stats, no coins.
    if v_stake > 0 then
      v_req := md5('arena:history:' || p_match_id::text || ':' || v_p::text)::uuid;
      insert into public.duels
        (user_id, opponent, opponent_id, mode, stake, outcome, delta,
         transaction_type, client_request_id)
      values
        (v_p, v_name, v_opp_id, v_m.match_type, v_stake, v_oc, v_delta,
         case when v_oc = 'win' then 'duel_win'
              when v_oc = 'loss' then 'duel_loss'
              else 'duel_draw' end, v_req);
    end if;

    -- Verified competitive stats ONLY for a fully-played, WAGERED HUMAN duel.
    if v_stake > 0
       and v_m.opponent_id is not null
       and coalesce((v_score ->> 'answers')::int, 0) > 0
       and p_reason = 'time'
       and (v_s1 ->> 'answers')::int > 0
       and (v_s2 ->> 'answers')::int > 0 then
      insert into public.competitive_stats
        (user_id, competitive_matches, competitive_wins,
         one_v_one_matches, one_v_one_wins,
         three_v_three_matches, three_v_three_wins,
         last_match_at, updated_at)
      values
        (v_p, 1, case when v_oc = 'win' then 1 else 0 end,
         case when v_m.match_type = 'duel' then 1 else 0 end,
         case when v_m.match_type = 'duel' and v_oc = 'win' then 1 else 0 end,
         case when v_m.match_type = 'triple' then 1 else 0 end,
         case when v_m.match_type = 'triple' and v_oc = 'win' then 1 else 0 end,
         now(), now())
      on conflict (user_id) do update set
        competitive_matches   = public.competitive_stats.competitive_matches + 1,
        competitive_wins      = public.competitive_stats.competitive_wins
                                  + (case when v_oc = 'win' then 1 else 0 end),
        one_v_one_matches     = public.competitive_stats.one_v_one_matches
                                  + (case when v_m.match_type = 'duel' then 1 else 0 end),
        one_v_one_wins        = public.competitive_stats.one_v_one_wins
                                  + (case when v_m.match_type = 'duel' and v_oc = 'win' then 1 else 0 end),
        three_v_three_matches = public.competitive_stats.three_v_three_matches
                                  + (case when v_m.match_type = 'triple' then 1 else 0 end),
        three_v_three_wins    = public.competitive_stats.three_v_three_wins
                                  + (case when v_m.match_type = 'triple' and v_oc = 'win' then 1 else 0 end),
        last_match_at = now(),
        updated_at = now();
    end if;

    perform public.refresh_duel_risk(v_p);

    v_breakdown := v_breakdown || jsonb_build_object(
      'playerId', v_p, 'name', v_name, 'result', v_oc,
      'delta', v_delta, 'stake', v_stake,
      'settled', v_settled, 'balance', v_bal,
      'points', v_score -> 'points', 'correct', v_score -> 'correct',
      'incorrect', v_score -> 'incorrect', 'skipped', v_score -> 'skipped',
      'answers', v_score -> 'answers');
  end loop;

  -- The leaver's held stake is consumed: route it to the treasury when one is
  -- configured so total supply is conserved.
  if p_reason in ('forfeit', 'grace_expired') and p_leaver is not null then
    perform public._arena_treasury(p_match_id, v_stake, 'arena_forfeit_pool');
  end if;

  -- Bot scorecard appended so the client renders ONE identical scorecard for
  -- humans and bots alike.
  if v_bot_id is not null then
    v_breakdown := v_breakdown || jsonb_build_object(
      'playerId', null,
      'name', public._arena_name(v_m, null),
      'isBot', true,
      'result', case when v_winner is null and not v_draw then 'win' else 'loss' end,
      'delta', 0, 'stake', 0,
      'settled', true,
      'points', v_s2 -> 'points', 'correct', v_s2 -> 'correct',
      'incorrect', v_s2 -> 'incorrect', 'skipped', v_s2 -> 'skipped',
      'answers', v_s2 -> 'answers');
  end if;

  update public.competitive_matches
     set status = v_status,
         completed_at = now(),
         winner_id = v_winner,
         wager_released = true,
         abandoned_by = case when p_reason in ('forfeit', 'grace_expired')
                             then p_leaver else null end,
         abandon_reason = case when v_status = 'abandoned' then p_reason else null end,
         outcome = jsonb_build_object(
           'status', v_status, 'reason', p_reason, 'format', 'blitz',
           'winnerId', v_winner, 'draw', v_draw,
           'stake', v_stake,
           'breakdown', v_breakdown,
           'deltas', (
             select jsonb_object_agg(b ->> 'playerId', b ->> 'delta')
             from jsonb_array_elements(v_breakdown) b
             where (b ->> 'playerId') is not null),
           'outcomes', (
             select jsonb_object_agg(b ->> 'playerId', b ->> 'result')
             from jsonb_array_elements(v_breakdown) b
             where (b ->> 'playerId') is not null))
   where id = p_match_id
     and status in ('waiting', 'ready', 'active');

  perform public._arena_log(p_match_id, p_actor, 'settled',
    jsonb_build_object('reason', p_reason, 'leaver', p_leaver,
                       'draw', v_draw, 'winner', v_winner,
                       'stake', v_stake,
                       'players_settled', v_settled_count));

  return jsonb_build_object(
    'ok', true, 'matchId', p_match_id, 'status', v_status, 'reason', p_reason,
    'draw', v_draw, 'winnerId', v_winner, 'stake', v_stake,
    'youWon', (v_winner = v_user and v_user is not null),
    'myDelta', coalesce(
      (select (b ->> 'delta')::int from jsonb_array_elements(v_breakdown) b
        where b ->> 'playerId' = v_user::text), 0),
    'myOutcome', coalesce(
      (select b ->> 'result' from jsonb_array_elements(v_breakdown) b
        where b ->> 'playerId' = v_user::text), 'draw'),
    'balance', (select smart_coins from public.profiles where id = v_user),
    'breakdown', v_breakdown);
end;
$function$


-- _arena_review
CREATE OR REPLACE FUNCTION public._arena_review(p_match_id uuid, p_user uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare
  v_m public.competitive_matches%rowtype;
  v_out jsonb := '[]'::jsonb;
  v_row record;
begin
  select * into v_m from public.competitive_matches where id = p_match_id;
  -- Fail closed: nothing about the answer key leaves before the match ends.
  if v_m.id is null or v_m.status not in ('completed', 'abandoned') then
    return null;
  end if;

  for v_row in
    select q.id::text as id, q.question_text, q.options, q.correct_answer,
           q.explanation, q.hint, q.difficulty,
           a.question_index, a.selected_answer, a.is_correct, a.multiplier,
           a.points, a.skipped
    from public.competitive_match_answers a
    join public.questions q
      on q.id::text = jsonb_array_element_text(v_m.question_ids, a.question_index)
    where a.match_id = p_match_id and a.player_id = p_user
    order by a.question_index
  loop
    v_out := v_out || jsonb_build_object(
      'index', v_row.question_index,
      'question', v_row.question_text,
      'options', v_row.options,
      'difficulty', v_row.difficulty,
      'selected', v_row.selected_answer,
      'isCorrect', v_row.is_correct,
      'skipped', v_row.skipped,
      'multiplier', v_row.multiplier,
      'points', v_row.points,
      'correctAnswer', v_row.correct_answer,
      'explanation', v_row.explanation,
      'hint', v_row.hint);
  end loop;

  return v_out;
end;
$function$


-- _arena_rules
CREATE OR REPLACE FUNCTION public._arena_rules()
 RETURNS jsonb
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  select coalesce(
    (select value from public.server_config where key = 'arena_rules'),
    '{}'::jsonb);
$function$


-- _arena_score
CREATE OR REPLACE FUNCTION public._arena_score(p_match uuid, p_player uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare
  v_answers int := 0;
  v_correct int := 0;
  v_wrong   int := 0;
  v_skipped int := 0;
  v_points  int := 0;
begin
  select count(*)::int,
         count(*) filter (where a.is_correct)::int,
         count(*) filter (where not a.is_correct and not a.skipped)::int,
         count(*) filter (where a.skipped)::int,
         coalesce(sum(a.points), 0)::int
    into v_answers, v_correct, v_wrong, v_skipped, v_points
  from public.competitive_match_answers a
  where a.match_id = p_match and a.player_id = p_player;

  return jsonb_build_object(
    'answers',   v_answers,
    'correct',   v_correct,
    'incorrect', v_wrong,
    'skipped',   v_skipped,
    'points',    v_points);
end;
$function$


-- _arena_sweep
CREATE OR REPLACE FUNCTION public._arena_sweep()
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare
  v_core jsonb;
  v_window int;
  v_expired int := 0;
  v_voided int := 0;
begin
  perform public._arena_claim_write();

  -- v90: nobody played. Runs BEFORE the core so the 30s answer wins over the
  -- core's 120s pass on the same row.
  v_voided := public._arena_no_activity_sweep();

  -- The v63/v64 behaviour, unchanged: heartbeat gaps, grace forfeits, no-show
  -- refunds, presence housekeeping.
  v_core := public._arena_sweep_core();

  -- v84: pending invites past their window.
  v_window := coalesce((public._arena_rules() ->> 'invite_expiry_seconds')::int, 600);
  update public.arena_invites
     set status = 'expired', responded_at = now()
   where status = 'pending'
     and created_at < now() - make_interval(secs => v_window);
  get diagnostics v_expired = row_count;

  return coalesce(v_core, '{}'::jsonb)
         || jsonb_build_object('invitesExpired', v_expired, 'noActivityVoided', v_voided);
end;
$function$


-- _arena_sweep_core
CREATE OR REPLACE FUNCTION public._arena_sweep_core()
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare
  v_rules jsonb;
  v_gap int;
  v_grace int;
  v_noshow int;
  v_invite_ttl int;
  v_row record;
  v_forfeits int := 0;
  v_cancels int := 0;
begin
  perform public._arena_claim_write();
  v_rules := public._arena_rules();
  v_gap := coalesce((v_rules ->> 'heartbeat_gap_seconds')::int, 10);
  v_grace := coalesce((v_rules ->> 'grace_seconds')::int, 15);
  v_noshow := coalesce((v_rules ->> 'no_show_seconds')::int, 120);
  v_invite_ttl := coalesce((v_rules ->> 'invite_ttl_seconds')::int, 60);

  -- 9.1 A live match whose opponent stopped sending heartbeats marks them
  --     disconnected; a second pass past the grace window forfeits for them.
  update public.competitive_matches m
     set disconnected_creator_at = m.last_seen_creator_at + make_interval(secs => v_gap)
   where m.format = 'blitz'
     and m.status = 'active'
     and m.last_seen_creator_at is not null
     and m.disconnected_creator_at is null
     and now() > m.last_seen_creator_at + make_interval(secs => v_gap);

  update public.competitive_matches m
     set disconnected_opponent_at = m.last_seen_opponent_at + make_interval(secs => v_gap)
   where m.format = 'blitz'
     and m.status = 'active'
     and m.opponent_id is not null
     and m.last_seen_opponent_at is not null
     and m.disconnected_opponent_at is null
     and now() > m.last_seen_opponent_at + make_interval(secs => v_gap);

  -- 9.2 Forfeit a player who stayed away past the grace window. Both players
  --     gone = a shared network event, so nobody is punished (refund both).
  for v_row in
    select id, creator_id, opponent_id, grace_seconds,
           disconnected_creator_at, disconnected_opponent_at
    from public.competitive_matches
    where format = 'blitz'
      and status = 'active'
      and (
        (disconnected_creator_at is not null
         and now() > disconnected_creator_at + make_interval(secs => grace_seconds))
        or (disconnected_opponent_at is not null
         and now() > disconnected_opponent_at + make_interval(secs => grace_seconds)))
    limit 50
  loop
    if v_row.disconnected_creator_at is not null
       and v_row.disconnected_opponent_at is not null then
      perform public._arena_resolve(v_row.id, 'both_away', null, null, true);
    else
      perform public._arena_resolve(
        v_row.id, 'grace_expired',
        case when v_row.disconnected_creator_at is not null
             then v_row.creator_id else v_row.opponent_id end);
      v_forfeits := v_forfeits + 1;
    end if;
  end loop;

  -- 9.3 Nobody showed up: refund both sides (nobody is at fault).
  for v_row in
    select id from public.competitive_matches
    where format = 'blitz'
      and status in ('waiting', 'ready')
      and starts_at is null
      and ready_at is not null
      and now() > ready_at + make_interval(secs => v_noshow)
    limit 50
  loop
    perform public._arena_resolve(v_row.id, 'no_show', null, null, true);
    v_cancels := v_cancels + 1;
  end loop;

  -- 9.4 v64: the opponent never readied at all, so ready_at is still null and
  --     9.3 could never fire. Both stakes would stay escrowed forever. The
  --     creator keeps their window open (they may still be browsing); the
  --     opponent's money comes back on schedule.
  for v_row in
    select id, stake from public.competitive_matches
    where format = 'blitz'
      and status = 'waiting'
      and starts_at is null
      and ready_at is null
      and opponent_bot is null
      and opponent_id is not null
      and now() > created_at + make_interval(secs => v_invite_ttl)
    limit 50
  loop
    perform public._arena_resolve(v_row.id, 'no_show', null, null, true);
    v_cancels := v_cancels + 1;
  end loop;

  -- 9.5 Housekeeping: presence rows older than a day are meaningless.
  delete from public.arena_presence where last_seen_at < now() - interval '1 day';

  return jsonb_build_object('ok', true, 'forfeits', v_forfeits,
                            'cancels', v_cancels);
end;
$function$


-- _arena_touch_presence
CREATE OR REPLACE FUNCTION public._arena_touch_presence(p_user uuid)
 RETURNS void
 LANGUAGE sql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  insert into public.arena_presence (user_id, last_seen_at)
  values (p_user, now())
  on conflict (user_id) do update set last_seen_at = now();
$function$


-- _arena_treasury
CREATE OR REPLACE FUNCTION public._arena_treasury(p_match uuid, p_amount integer, p_reason text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare
  v_treasury uuid;
  v_req uuid;
  v_res jsonb;
begin
  if p_amount = 0 then
    return jsonb_build_object('ok', true, 'skipped', true);
  end if;

  select (value ->> 'user_id')::uuid into v_treasury
  from public.server_config where key = 'arena_treasury';

  if v_treasury is null then
    -- No treasury configured: the forfeited stake leaves circulation. This is
    -- still a real debit against the leaver's escrow hold (already applied).
    return jsonb_build_object('ok', true, 'sink', true, 'amount', p_amount);
  end if;

  v_req := md5('arena:treasury:' || p_match::text)::uuid;
  v_res := public._sc_apply(
    v_treasury, p_amount, p_reason, 'arena', 'earn',
    'competitive_match', p_match::text,
    jsonb_build_object('match_id', p_match::text, 'forfeited', true),
    v_req);
  return v_res;
end;
$function$


-- _blitz_bot_state
CREATE OR REPLACE FUNCTION public._blitz_bot_state(p_plan jsonb, p_elapsed_ms bigint)
 RETURNS jsonb
 LANGUAGE sql
 IMMUTABLE SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
  select jsonb_build_object(
    'answered',
      coalesce((
        select count(*)
        from jsonb_array_elements(coalesce(p_plan->'answers', '[]'::jsonb)) e
        where coalesce((e->>'at')::bigint, -1) <= p_elapsed_ms
      ), 0),
    'correct',
      coalesce((
        select count(*)
        from jsonb_array_elements(coalesce(p_plan->'answers', '[]'::jsonb)) e
        where coalesce((e->>'at')::bigint, -1) <= p_elapsed_ms
          and coalesce((e->>'correct')::boolean, false)
      ), 0),
    'flow_active',
      coalesce((
        select coalesce((f->>'active')::boolean, false)
        from jsonb_array_elements(coalesce(p_plan->'flow', '[]'::jsonb)) f
        where coalesce((f->>'at')::bigint, -1) <= p_elapsed_ms
        order by coalesce((f->>'at')::bigint, -1) desc
        limit 1
      ), false)
  );
$function$


-- _blitz_config
CREATE OR REPLACE FUNCTION public._blitz_config()
 RETURNS jsonb
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
  select jsonb_build_object(
           'stake_sc', 2,
           'win_payout_sc', 4,
           'draw_refund_sc', 2,
           'match_seconds', 90,
           'default_pace', 6,
           'min_pace', 3,
           'max_pace', 12,
           'question_count', 32,
           'bot_accuracy', 0.70,
           'bot_min_interval_ms', 3500,
           'bot_max_interval_ms', 7500,
           'bot_flow_min_ms', 8000,
           'bot_flow_max_ms', 16000,
           'rate_create_per_min', 5,
           'rate_answer_per_min', 30,
           'rate_skip_per_min', 30,
           'rate_flow_per_min', 10
         )
         || coalesce(
              (select value from public.server_config where key = 'blitz_duel'),
              '{}'::jsonb
            );
$function$


-- _blitz_ended
CREATE OR REPLACE FUNCTION public._blitz_ended(p_match_id uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
declare
  v_settle jsonb;
  v_state jsonb;
begin
  v_settle := public._blitz_settle_core(p_match_id);
  if coalesce((v_settle->>'ok')::boolean, false) = false then
    return jsonb_build_object(
      'ok', false, 'error', 'SETTLEMENT_FAILED', 'detail', v_settle->'error'
    );
  end if;

  v_state := public._blitz_state(p_match_id);
  return jsonb_build_object(
           'ok', false, 'error', 'MATCH_ENDED', 'action', null
         )
         || jsonb_build_object(
              'settlement', v_settle->'settlement',
              'match', v_state->'match'
            );
end;
$function$


-- _blitz_flow_ms
CREATE OR REPLACE FUNCTION public._blitz_flow_ms(p_events jsonb, p_elapsed_ms bigint)
 RETURNS bigint
 LANGUAGE plpgsql
 IMMUTABLE SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
declare
  v_on boolean := false;
  v_prev bigint := 0;
  v_total bigint := 0;
  ev record;
begin
  if p_events is null or jsonb_typeof(p_events) <> 'array' then
    return 0;
  end if;

  for ev in
    select coalesce((e->>'at')::bigint, 0) as at_ms,
           coalesce((e->>'active')::boolean, false) as active
    from jsonb_array_elements(p_events) e
    order by coalesce((e->>'at')::bigint, 0)
  loop
    if v_on then
      v_total := v_total + greatest(0, ev.at_ms - v_prev);
    end if;
    v_on := ev.active;
    v_prev := ev.at_ms;
  end loop;

  if v_on then
    v_total := v_total + greatest(0, p_elapsed_ms - v_prev);
  end if;

  return v_total;
end;
$function$


-- _blitz_question
CREATE OR REPLACE FUNCTION public._blitz_question(p_id text)
 RETURNS jsonb
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
  select jsonb_build_object(
    'id', id,
    'text', question_text,
    'options', options,
    'subject', subject,
    'topic', topic,
    'difficulty', difficulty
  )
  from public.blitz_duel_questions
  where id = p_id;
$function$


-- _blitz_rate_check
CREATE OR REPLACE FUNCTION public._blitz_rate_check(p_user_id uuid, p_action text, p_limit integer, p_window_seconds integer)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
declare
  v_window timestamptz;
  v_count integer;
  v_retry_ms bigint;
begin
  if p_user_id is null then
    return jsonb_build_object('ok', false, 'error', 'UNAUTHENTICATED');
  end if;

  -- A non-positive limit disables the limiter rather than blocking everyone.
  if p_limit is null or p_limit <= 0 then
    return jsonb_build_object('ok', true, 'count', 0, 'limit', 0);
  end if;

  v_window := to_timestamp(
    floor(extract(epoch from now()) / p_window_seconds) * p_window_seconds
  );

  insert into public.blitz_duel_rate_limits as rl
    (user_id, action, window_start, count, updated_at)
  values (p_user_id, p_action, v_window, 1, now())
  on conflict (user_id, action, window_start)
  do update set count = rl.count + 1, updated_at = now()
  returning rl.count into v_count;

  -- Opportunistic pruning so the table cannot grow without bound.
  delete from public.blitz_duel_rate_limits
  where user_id = p_user_id
    and window_start < now() - interval '1 hour';

  if v_count > p_limit then
    v_retry_ms := greatest(
      0,
      ceil(
        extract(epoch from (v_window + make_interval(secs => p_window_seconds)) - now())
        * 1000
      )
    )::bigint;
    return jsonb_build_object(
      'ok', false, 'error', 'RATE_LIMITED', 'action', p_action,
      'limit', p_limit, 'window_seconds', p_window_seconds,
      'retry_after_ms', v_retry_ms
    );
  end if;

  return jsonb_build_object('ok', true, 'count', v_count, 'limit', p_limit);
end;
$function$


-- _blitz_settle_core
CREATE OR REPLACE FUNCTION public._blitz_settle_core(p_match_id uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
declare
  m public.blitz_duels%rowtype;
  v_match_ms bigint;
  v_bot jsonb;
  v_outcome text;
  v_delta integer := 0;
  v_charge jsonb;
  v_balance integer;
  v_flow_ms bigint;
  v_settlement jsonb;
begin
  -- FOR UPDATE re-reads the newest row version under READ COMMITTED, so a
  -- second concurrent settle sees status='completed' and replays.
  select * into m from public.blitz_duels where id = p_match_id for update;
  if not found then
    return jsonb_build_object('ok', false, 'error', 'MATCH_NOT_FOUND');
  end if;

  if m.status = 'completed' then
    return jsonb_build_object(
      'ok', true, 'replay', true, 'settlement', m.settlement
    );
  end if;

  if now() < m.ends_at then
    return jsonb_build_object(
      'ok', false, 'error', 'MATCH_NOT_ENDED',
      'remaining_ms', greatest(
        0, (extract(epoch from (m.ends_at - now())) * 1000)::bigint
      )
    );
  end if;

  v_match_ms := (extract(epoch from (m.ends_at - m.starts_at)) * 1000)::bigint;
  v_bot := public._blitz_bot_state(m.bot_plan, v_match_ms);
  v_flow_ms := public._blitz_flow_ms(m.flow_events, v_match_ms);

  if m.score > (v_bot->>'correct')::integer then
    v_outcome := 'win';
  elsif m.score < (v_bot->>'correct')::integer then
    v_outcome := 'loss';
  else
    v_outcome := 'draw';
  end if;

  if v_outcome = 'win' then
    v_delta := m.payout_sc;
    v_charge := public._sc_apply(
      m.user_id, v_delta, 'duel_win', 'blitz_duel', 'earn',
      'blitz_duel', m.id::text,
      jsonb_build_object('match_id', m.id, 'outcome', v_outcome),
      (md5('blitz:' || m.id::text || ':win'))::uuid
    );
  elsif v_outcome = 'draw' then
    v_delta := m.stake_sc;
    v_charge := public._sc_apply(
      m.user_id, v_delta, 'duel_refund', 'blitz_duel', 'earn',
      'blitz_duel', m.id::text,
      jsonb_build_object('match_id', m.id, 'outcome', v_outcome),
      (md5('blitz:' || m.id::text || ':refund'))::uuid
    );
  else
    -- The stake is already gone; there is nothing to apply.
    v_charge := jsonb_build_object(
      'ok', true, 'idempotent', false, 'balanceAfter', null
    );
  end if;

  if coalesce((v_charge->>'ok')::boolean, false) = false then
    return jsonb_build_object(
      'ok', false, 'error', 'SETTLEMENT_FAILED', 'detail', v_charge->'error'
    );
  end if;

  select smart_coins into v_balance
  from public.profiles where id = m.user_id;

  v_settlement := jsonb_build_object(
    'outcome', v_outcome,
    'delta', v_delta,
    'score', m.score,
    'bot_score', (v_bot->>'correct')::integer,
    'answered', m.correct_count + m.wrong_count,
    'correct', m.correct_count,
    'wrong', m.wrong_count,
    'skips', m.skip_count,
    'flow_on_ms', v_flow_ms,
    'flow_off_ms', greatest(0, v_match_ms - v_flow_ms),
    'balance_after', v_balance,
    'settled_at', now()
  );

  update public.blitz_duels
  set status = 'completed',
      settlement = v_settlement,
      completed_at = now(),
      bot_score = (v_bot->>'correct')::integer,
      bot_answered = (v_bot->>'answered')::integer,
      flow_active = false
  where id = m.id;

  return jsonb_build_object(
    'ok', true, 'replay', false, 'settlement', v_settlement
  );
end;
$function$


-- _blitz_state
CREATE OR REPLACE FUNCTION public._blitz_state(p_match_id uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
declare
  m public.blitz_duels%rowtype;
  v_now timestamptz := now();
  v_match_ms bigint;
  v_elapsed bigint;
  v_bot jsonb;
  v_qid text;
begin
  select * into m from public.blitz_duels where id = p_match_id;
  if not found then
    return jsonb_build_object('ok', false, 'error', 'MATCH_NOT_FOUND');
  end if;

  v_match_ms := (extract(epoch from (m.ends_at - m.starts_at)) * 1000)::bigint;
  v_elapsed := greatest(
    0,
    least(((extract(epoch from (v_now - m.starts_at))) * 1000)::bigint, v_match_ms)
  );
  v_bot := public._blitz_bot_state(m.bot_plan, v_elapsed);

  -- A finished match still has questions left in the array; do not offer one.
  if m.status = 'active'
     and m.current_index < m.question_count
     and m.current_index < coalesce(array_length(m.question_ids, 1), 0) then
    v_qid := m.question_ids[m.current_index + 1];
  end if;

  return jsonb_build_object(
    'ok', true,
    'match', jsonb_build_object(
      'id', m.id,
      'status', m.status,
      'pace', m.pace_seconds,
      'stake_sc', m.stake_sc,
      'payout_sc', m.payout_sc,
      'question_count', m.question_count,
      'index', m.current_index,
      'starts_at', m.starts_at,
      'ends_at', m.ends_at,
      'server_now', v_now,
      'remaining_ms', greatest(
        0, (extract(epoch from (m.ends_at - v_now)) * 1000)::bigint
      ),
      'elapsed_ms', v_elapsed,
      'question', case when v_qid is null then null
                       else public._blitz_question(v_qid) end,
      'mine', jsonb_build_object(
        'score', m.score,
        'answered', m.correct_count + m.wrong_count,
        'correct', m.correct_count,
        'wrong', m.wrong_count,
        'skips', m.skip_count,
        'flow_active', m.flow_active,
        'flow_on_ms', public._blitz_flow_ms(m.flow_events, v_elapsed)
      ),
      'bot', jsonb_build_object(
        'score', coalesce(v_bot->'correct', '0'::jsonb),
        'answered', coalesce(v_bot->'answered', '0'::jsonb),
        'flow_active', coalesce(v_bot->'flow_active', 'false'::jsonb)
      ),
      'settlement', m.settlement
    )
  );
end;
$function$


-- _blitz_touch
CREATE OR REPLACE FUNCTION public._blitz_touch()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
begin
  new.updated_at := now();
  return new;
end;
$function$


-- _blocked_between
CREATE OR REPLACE FUNCTION public._blocked_between(p_a uuid, p_b uuid)
 RETURNS boolean
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  select exists (
    select 1 from public.user_blocks
     where (blocker_id = p_a and blocked_id = p_b)
        or (blocker_id = p_b and blocked_id = p_a)
  );
$function$


-- _cm_normalize_answer
CREATE OR REPLACE FUNCTION public._cm_normalize_answer(p_text text)
 RETURNS text
 LANGUAGE sql
 IMMUTABLE
AS $function$
  select lower(trim(regexp_replace(coalesce(p_text, ''), '^\s*[a-zA-Z]\s*[.):]\s*', '')))
$function$


-- _cm_serve_questions
CREATE OR REPLACE FUNCTION public._cm_serve_questions(p_ids jsonb)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare
  v_out jsonb := '[]'::jsonb;
  v_ids text[];
  v_row record;
  v_i int := 0;
begin
  v_ids := (select array_agg(v) from jsonb_array_elements_text(p_ids) v);
  if v_ids is null or array_length(v_ids, 1) = 0 then
    return null;
  end if;

  for v_row in
    select q.id::text as id, q.difficulty, q.question_type, q.question_text, q.options
    from public.questions q
    where q.id::text = any(v_ids)
      and q.exam_framework = 'NMCN'
      and q.is_active
      and q.question_text is not null
      and q.correct_answer is not null
      and q.options is not null
      and jsonb_typeof(q.options) = 'array'
      and jsonb_array_length(q.options) >= 2
    order by array_position(v_ids, q.id::text)
  loop
    v_out := v_out || jsonb_build_object(
      'index', v_i,
      'id', v_row.id,
      'difficulty', v_row.difficulty,
      'questionType', v_row.question_type,
      'question', v_row.question_text,
      'options', v_row.options
    );
    v_i := v_i + 1;
  end loop;

  if v_i <> array_length(v_ids, 1) then
    return null;
  end if;
  return v_out;
end;
$function$


-- _competitive_partials
CREATE OR REPLACE FUNCTION public._competitive_partials(p_user uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare
  v_prof public.profiles%rowtype;
  v_cs public.competitive_stats%rowtype;
  v_coin int := 0;
  v_duels1 int := 0;
  v_duels3 int := 0;
  v_matches int := 0;
  v_wins int := 0;
  v_rate numeric := 0;
  v_perf int := 0;
  v_ach int := 0;
  v_score int := 0;
begin
  select * into v_prof from public.profiles where id = p_user;
  if v_prof.id is null then return null; end if;

  v_coin := least(1000,
    round(1000 * ln(1 + greatest(coalesce(v_prof.smart_coins, 0), 0))::numeric
               / ln(1 + 250))::int);

  select * into v_cs from public.competitive_stats where user_id = p_user;

  v_duels1 := least(600, 40 * coalesce(v_cs.one_v_one_wins, 0));
  v_duels3 := least(600, 100 * coalesce(v_cs.three_v_three_wins, 0));
  v_matches := coalesce(v_cs.one_v_one_matches, 0) + coalesce(v_cs.three_v_three_matches, 0);
  v_wins := coalesce(v_cs.one_v_one_wins, 0) + coalesce(v_cs.three_v_three_wins, 0);

  v_rate := case when v_matches > 0 then v_wins::numeric / v_matches else 0 end;
  v_perf := round(400 * v_rate * least(v_matches, 10) / 10)::int;

  select count(*) into v_ach
  from public.user_achievements ua
  join public.achievements a on a.id = ua.achievement_id
  where ua.user_id = p_user and a.category = 'competitive';
  v_perf := v_perf + least(v_ach, 20) * 20;

  v_score := v_coin + v_duels1 + v_duels3 + v_perf;

  return jsonb_build_object(
    'score', v_score,
    'coin', v_coin,
    'duels', v_duels1 + v_duels3,
    'duels1', v_duels1,
    'duels3', v_duels3,
    'perf', v_perf,
    'wins', v_wins,
    'matches', v_matches,
    'achievements', v_ach,
    'oneVOneWins', coalesce(v_cs.one_v_one_wins, 0),
    'threeVThreeWins', coalesce(v_cs.three_v_three_wins, 0),
    'smartCoins', coalesce(v_prof.smart_coins, 0),
    'playerScore', (select coalesce(ps.player_score, 0) from public.player_stats ps where ps.user_id = p_user),
    'correctAnswers', (select coalesce(ps.correct_answers, 0) from public.player_stats ps where ps.user_id = p_user),
    'totalAnswers', (select coalesce(ps.total_answers, 0) from public.player_stats ps where ps.user_id = p_user)
  );
end;
$function$


-- _has_crown
CREATE OR REPLACE FUNCTION public._has_crown(p_user uuid)
 RETURNS boolean
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  select exists (
    select 1 from public.user_cosmetics uc
      join public.marketplace_products mp on mp.sku = uc.sku
     where uc.user_id = p_user
       and uc.sku = 'crown-001'
       and uc.equipped
  );
$function$


-- _lecture_cfg
CREATE OR REPLACE FUNCTION public._lecture_cfg()
 RETURNS jsonb
 LANGUAGE sql
 STABLE
 SET search_path TO 'public'
AS $function$ select coalesce(public.server_config_get('live_classes'), '{}'::jsonb) $function$


-- _lecture_free_seat
CREATE OR REPLACE FUNCTION public._lecture_free_seat(p_classroom uuid, p_reference text)
 RETURNS void
 LANGUAGE plpgsql
 SET search_path TO 'public'
AS $function$
begin
  if coalesce(btrim(coalesce(p_reference, '')), '') = '' then
    return;
  end if;
  update public.lecture_classroom_invites i
     set max_uses = i.max_uses + 1
    from public.lecture_seat_bundles b
   where i.bundle_id = b.id
     and i.kind = 'bundle_link'
     and b.reference = btrim(p_reference)
     and b.classroom_id = p_classroom
     and (i.max_uses is null or i.max_uses < 200);
end;
$function$


-- _lecture_invite_code
CREATE OR REPLACE FUNCTION public._lecture_invite_code()
 RETURNS text
 LANGUAGE plpgsql
 SET search_path TO 'public'
AS $function$
declare
  v_pool text := 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';
  v_code text;
  v_i    int;
  v_try  int;
begin
  for v_try in 1 .. 5 loop
    v_code := '';
    for v_i in 1 .. 8 loop
      v_code := v_code || substr(v_pool, 1 + floor(random() * char_length(v_pool))::int, 1);
    end loop;
    if not exists (
      select 1 from public.lecture_classroom_invites where code = v_code
    ) then
      return v_code;
    end if;
  end loop;
  raise exception 'LECTURE_INVITE_CODE_EXHAUSTED';
end;
$function$


-- _lecture_live_session
CREATE OR REPLACE FUNCTION public._lecture_live_session(p_classroom uuid)
 RETURNS lecture_sessions
 LANGUAGE sql
 STABLE
 SET search_path TO 'public'
AS $function$
  select * from public.lecture_sessions
   where classroom_id = p_classroom and status = 'live'
   limit 1
$function$


-- _lecture_order_mark_paid
CREATE OR REPLACE FUNCTION public._lecture_order_mark_paid(p_reference text, p_classroom uuid, p_buyer uuid, p_seats integer, p_for_me boolean)
 RETURNS void
 LANGUAGE plpgsql
 SET search_path TO 'public'
AS $function$
begin
  insert into public.lecture_seat_orders
    (classroom_id, buyer_id, product, seats_total, for_me, reference, status, hold_expires_at, paid_at)
  values
    (p_classroom, p_buyer, 'lecture_classroom', coalesce(p_seats, 1), coalesce(p_for_me, true),
     p_reference, 'paid', now() - interval '1 second', now())
  on conflict (reference) do update
    set status   = 'paid',
        paid_at  = coalesce(public.lecture_seat_orders.paid_at, now());
end;
$function$


-- _lecture_room_of_owner
CREATE OR REPLACE FUNCTION public._lecture_room_of_owner(p_owner uuid, p_classroom uuid)
 RETURNS lecture_classrooms
 LANGUAGE sql
 SET search_path TO 'public'
AS $function$
  select c.*
    from public.lecture_classrooms c
   where c.id = p_classroom
     and c.owner_id = p_owner
     and exists (
       select 1 from public.lecturer_permissions lp
        where lp.user_id = p_owner and lp.revoked_at is null
     )
     and c.owner_id in (
       select m2.user_id from public.lecture_classroom_members m2
        where m2.classroom_id = c.id and m2.role = 'owner' and m2.status = 'active'
     );
$function$


-- _lecture_staged
CREATE OR REPLACE FUNCTION public._lecture_staged(p_session uuid)
 RETURNS integer
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  select count(*)::integer from public.lecture_stage_slots
   where session_id = p_session and on_stage
$function$


-- _live_event_over
CREATE OR REPLACE FUNCTION public._live_event_over(p_event uuid)
 RETURNS boolean
 LANGUAGE sql
 STABLE
AS $function$
  select coalesce((
    select (e.status = 'closed') or (e.status = 'cancelled')
        or (e.status = 'live' and e.end_at is not null and now() >= e.end_at)
      from public.live_events e
     where e.id = p_event
  ), false);
$function$


-- _live_event_state
CREATE OR REPLACE FUNCTION public._live_event_state(p_event uuid)
 RETURNS text
 LANGUAGE sql
 STABLE
AS $function$
  select case
    when e.id is null then null
    when e.status = 'cancelled' then 'cancelled'
    when e.status = 'closed' then 'closed'
    when e.status = 'live' and e.end_at is not null and now() >= e.end_at then 'closed'
    when e.status = 'live' then 'live'
    when e.status = 'scheduled' and e.start_at is not null and now() >= e.start_at then 'live'
    else e.status
  end
  from public.live_events e
  where e.id = p_event;
$function$


-- _person_name
CREATE OR REPLACE FUNCTION public._person_name(p_user uuid, p_mode text DEFAULT 'pseudonym'::text)
 RETURNS text
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  select case p_mode
           when 'real' then coalesce(
             nullif(btrim(p.full_name), ''),
             nullif(btrim(p.identity_name), ''),
             'Scholar-' || substr(md5(p.id::text), 1, 6))
           else coalesce(
             nullif(btrim(p.identity_name), ''),
             'Scholar-' || substr(md5(p.id::text), 1, 6))
         end
    from public.profiles p
   where p.id = p_user;
$function$


-- _person_pair_name
CREATE OR REPLACE FUNCTION public._person_pair_name(p_viewer uuid, p_other uuid)
 RETURNS text
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  select case
           when public._arena_pair_dueled(p_viewer, p_other)
             then public._person_name(p_other, 'real')
           else public._person_name(p_other, 'pseudonym')
         end;
$function$


-- _player_profile_obj
CREATE OR REPLACE FUNCTION public._player_profile_obj(p_viewer uuid, p_user uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare
  v_prof public.profiles%rowtype;
  v_parts jsonb;
  v_rank int;
  v_total int;
  v_cs public.competitive_stats%rowtype;
  v_ach jsonb;
  v_ach_count int;
  v_h2h jsonb;
  v_year text;
  v_rel text := 'none';
  v_blocked boolean := false;
  v_full boolean := false;
  v_obj jsonb;
begin
  select * into v_prof from public.profiles where id = p_user;
  if v_prof.id is null then return null; end if;

  -- ---- the visibility tier -------------------------------------------------
  if p_viewer is null then
    v_full := false;
  elsif p_viewer = p_user then
    v_full := true;
  else
    select case when r.status = 'accepted' then 'accepted' else 'pending' end
      into v_rel
      from public.user_relationships r
     where (r.user_id = p_viewer and r.target_id = p_user)
        or (r.target_id = p_viewer and r.user_id = p_user)
     limit 1;

    v_blocked := public._blocked_between(p_viewer, p_user);
    v_full := (v_rel = 'accepted' and not v_blocked);
  end if;

  v_cs := null;

  if v_full then
    select parts into v_parts from public.v_competitive_base where user_id = p_user;
    select rank into v_rank from public._player_ranks() where user_id = p_user;
    select count(*) into v_total from public.v_competitive_base;

    select * into v_cs from public.competitive_stats where user_id = p_user;

    -- Latest 12 achievements + the TRUE total. These must be two separate
    -- aggregates: counting rows over a `limit 12` subquery would cap the count
    -- at 12 and quietly under-report anybody with more.
    select coalesce(jsonb_agg(jsonb_build_object(
             'key', a.key, 'name', a.name,
             'emoji', a.emoji, 'description', a.description,
             'unlockedAt', a.unlocked_at
           ) order by a.unlocked_at desc), '[]'::jsonb)
      into v_ach
      from (
        select a.key, a.name, a.emoji, a.description, ua.unlocked_at
        from public.user_achievements ua
        join public.achievements a on a.id = ua.achievement_id
        where ua.user_id = p_user
        order by ua.unlocked_at desc
        limit 12
      ) a;

    select count(*) into v_ach_count
      from public.user_achievements ua
      join public.achievements a on a.id = ua.achievement_id
     where ua.user_id = p_user;

    -- Head to head is scoped to the VIEWER only: null when they have never met,
    -- so a profile never implies a shared history that does not exist.
    select jsonb_build_object(
             'played', count(*),
             'wins',   count(*) filter (where winner_id = p_viewer),
             'losses', count(*) filter (where winner_id = p_user),
             'draws',  count(*) filter (where winner_id is null)
           )
      into v_h2h
      from public.competitive_matches m
     where m.format = 'blitz'
       and m.status = 'completed'
       and ((m.creator_id = p_viewer and m.opponent_id = p_user)
         or (m.creator_id = p_user  and m.opponent_id = p_viewer));

    v_year := case
      when v_prof.level ~ '^\d' then regexp_replace(v_prof.level, '[^0-9]', '', 'g')
      else null end;
  end if;

  -- ---- the tier every viewer gets -----------------------------------------
  v_obj := jsonb_build_object(
    'userId', p_user,
    'isSelf', p_viewer = p_user,
    -- Tells the client WHY the rest is missing, so the sheet can say something
    -- true instead of looking broken.
    'visibility', case
      when p_viewer is null then 'public'
      when p_viewer = p_user then 'self'
      when v_full then 'connected'
      else 'public'
    end,
    -- pseudonym until the two have dueled; real name after. Never 'Scholar'.
    'name', public._person_pair_name(p_viewer, p_user),
    'nameIsReal', public._arena_pair_dueled(p_viewer, p_user),
    'smartCoins', coalesce(v_prof.smart_coins, 0),
    'duels', jsonb_build_object(
      'oneVsOneWins', coalesce(v_cs.one_v_one_wins, 0),
      'oneVsOneMatches', coalesce(v_cs.one_v_one_matches, 0),
      'threeVsThreeWins', coalesce(v_cs.three_v_three_wins, 0),
      'threeVsThreeMatches', coalesce(v_cs.three_v_three_matches, 0)
    )
  );

  -- ---- everything else: owner, friends and rivals only ---------------------
  if v_full then
    v_obj := v_obj || jsonb_build_object(
      'year', v_year,
      'joinedAt', v_prof.created_at,
      'rank', v_rank,
      'totalPlayers', v_total,
      -- Decoration only; never part of any ORDER BY.
      'hasCrown', public._has_crown(p_user),
      'streak', coalesce(v_prof.streak, 0),
      'quizStreak', coalesce(v_prof.quiz_streak, 0),
      'maxQuizStreak', coalesce(v_prof.max_quiz_streak, 0),
      'competitiveScore', coalesce((v_parts ->> 'score')::int, 0),
      'scoreBreakdown', jsonb_build_object(
        'coin',  coalesce((v_parts ->> 'coin')::int, 0),
        'duels', coalesce((v_parts ->> 'duels')::int, 0),
        'perf',  coalesce((v_parts ->> 'perf')::int, 0),
        'wins',  coalesce((v_parts ->> 'wins')::int, 0),
        'matches', coalesce((v_parts ->> 'matches')::int, 0)
      ),
      'answers', jsonb_build_object(
        'correct', coalesce((v_parts ->> 'correctAnswers')::int, 0),
        'total', coalesce((v_parts ->> 'totalAnswers')::int, 0)
      ),
      'achievements', v_ach,
      'achievementCount', coalesce(v_ach_count, 0),
      'headToHead', v_h2h
    );
  end if;

  return v_obj;
end;
$function$


-- _player_ranks
CREATE OR REPLACE FUNCTION public._player_ranks()
 RETURNS TABLE(user_id uuid, rank integer)
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  select b.user_id, r
  from public.v_competitive_base b
  join (
    select x.user_id, row_number() over (
             order by (x.parts ->> 'score')::int desc,
                      (x.parts ->> 'threeVThreeWins')::int desc,
                      (x.parts ->> 'oneVOneWins')::int desc,
                      (x.parts ->> 'wins')::int desc,
                      x.sc_balance desc,
                      x.user_id asc
           )::int as r
    from public.v_competitive_base x
  ) r on r.user_id = b.user_id;
$function$


-- _sc_apply
CREATE OR REPLACE FUNCTION public._sc_apply(p_user_id uuid, p_amount integer, p_reason text, p_source text, p_transaction_type text DEFAULT 'earn'::text, p_ref_type text DEFAULT NULL::text, p_ref_id text DEFAULT NULL::text, p_metadata jsonb DEFAULT '{}'::jsonb, p_client_request_id uuid DEFAULT NULL::uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare
  v_balance_after integer;
  v_ledger_id bigint;
begin
  if p_user_id is null then
    return jsonb_build_object('ok', false, 'status', 'invalid', 'error', 'NO_USER');
  end if;

  -- Idempotency: a client_request_id that already wrote a ledger row returns
  -- the ORIGINAL result — the delta is never applied twice.
  if p_client_request_id is not null then
    select id into v_ledger_id
    from public.smart_coin_ledger
    where client_request_id = p_client_request_id;
    if found then
      return jsonb_build_object('ok', true, 'status', 'verified', 'ledgerId', v_ledger_id,
                                'idempotent', true, 'balanceAfter', null,
                                'amount', p_amount);
    end if;
  end if;

  if p_amount = 0 then
    return jsonb_build_object('ok', false, 'status', 'invalid', 'error', 'ZERO_AMOUNT');
  end if;

  -- Atomic balance + ledger write. One UPDATE .. RETURNING, never two round
  -- trips, so two concurrent calls can never both read the same balance.
  update public.profiles
    set smart_coins = smart_coins + p_amount,
        updated_at = now()
  where id = p_user_id
    and smart_coins + p_amount >= 0
  returning smart_coins into v_balance_after;

  if not found then
    return jsonb_build_object('ok', false, 'status', 'rejected',
                              'error', 'INSUFFICIENT_FUNDS');
  end if;

  insert into public.smart_coin_ledger
    (user_id, from_user_id, to_user_id, amount, balance_after, reason,
     transaction_type, source, status, ref_type, ref_id, metadata,
     client_request_id)
  values
    (p_user_id,
     case when p_amount < 0 then p_user_id else null end,
     case when p_amount > 0 then p_user_id else null end,
     p_amount, v_balance_after, p_reason,
     p_transaction_type, p_source, 'verified',
     p_ref_type, p_ref_id, p_metadata,
     p_client_request_id)
  returning id into v_ledger_id;

  return jsonb_build_object('ok', true, 'status', 'verified',
                            'ledgerId', v_ledger_id, 'idempotent', false,
                            'balanceAfter', v_balance_after, 'amount', p_amount);
end;
$function$


-- _sc_faucets_enabled
CREATE OR REPLACE FUNCTION public._sc_faucets_enabled()
 RETURNS boolean
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  select coalesce(
    (select (c.value ->> 'passive_faucets_enabled')::boolean
       from public.server_config c where c.key = 'economy'),
    true);
$function$


-- _social_activity_log
CREATE OR REPLACE FUNCTION public._social_activity_log(p_user uuid, p_kind text, p_title text, p_detail text, p_emoji text, p_event_key text, p_metadata jsonb DEFAULT '{}'::jsonb, p_occurred_at timestamp with time zone DEFAULT now())
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
begin
  if p_user is null or p_event_key is null then return; end if;
  insert into public.social_activity_events
    (user_id, kind, title, detail, emoji, event_key, metadata, occurred_at)
  values
    (p_user, p_kind, left(coalesce(p_title, 'Activity'), 160),
     nullif(left(coalesce(p_detail, ''), 240), ''),
     nullif(left(coalesce(p_emoji, ''), 16), ''),
     p_event_key, coalesce(p_metadata, '{}'::jsonb), coalesce(p_occurred_at, now()))
  on conflict (user_id, event_key) do nothing;
end;
$function$


-- _social_loan_settle_default
CREATE OR REPLACE FUNCTION public._social_loan_settle_default(p_loan_id uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare
  v_cfg jsonb := public.social_loan_config();
  v_hours int := coalesce((v_cfg->>'grace_hours')::int, 24);
  v_loan public.social_loans;
  v_balance int;
  v_recover int;
  v_debit jsonb;
  v_credit jsonb;
begin
  perform pg_advisory_xact_lock(hashtext('social_loan:' || p_loan_id::text));

  select * into v_loan
    from public.social_loans
   where id = p_loan_id
     for update;

  if v_loan.id is null then
    return jsonb_build_object('ok', false, 'error', 'not_found');
  end if;
  if v_loan.status = 'defaulted' then
    return jsonb_build_object('ok', true, 'replay', true, 'status', 'defaulted');
  end if;
  if v_loan.status <> 'active' then
    return jsonb_build_object('ok', false, 'error', 'not_active', 'status', v_loan.status);
  end if;
  if v_loan.grace_ends_at is not null and now() < v_loan.grace_ends_at then
    return jsonb_build_object('ok', false, 'error', 'not_due',
                              'graceEndsAt', v_loan.grace_ends_at);
  end if;

  select coalesce(smart_coins, 0) into v_balance
    from public.profiles where id = v_loan.borrower_id;

  v_recover := least(greatest(coalesce(v_balance, 0), 0), v_loan.total_due_sc);

  if v_recover > 0 then
    v_debit := public._sc_apply(
      v_loan.borrower_id, -v_recover, 'social_loan_default', 'social', 'transfer',
      'social_loan', v_loan.id::text,
      jsonb_build_object('role', 'borrower', 'loan_id', v_loan.id),
      gen_random_uuid()
    );
    if v_debit is null or (v_debit->>'ok')::boolean is not true then
      raise exception 'social_loan_default debit failed for %', p_loan_id;
    end if;

    v_credit := public._sc_apply(
      v_loan.lender_id, v_recover, 'social_loan_default_in', 'social', 'transfer',
      'social_loan', v_loan.id::text,
      jsonb_build_object('role', 'lender', 'loan_id', v_loan.id),
      gen_random_uuid()
    );
    if v_credit is null or (v_credit->>'ok')::boolean is not true then
      raise exception 'social_loan_default credit failed for %', p_loan_id;
    end if;
  end if;

  update public.social_loans
     set status = 'defaulted',
         defaulted_at = now(),
         recovered_sc = v_recover,
         forfeited_sc = greatest(v_loan.total_due_sc - v_recover, 0),
         updated_at = now()
   where id = p_loan_id
   returning * into v_loan;

  perform public.push_notification(
    v_loan.borrower_id, 'loan_defaulted', v_loan.lender_id,
    jsonb_build_object('loanId', v_loan.id, 'amount', v_loan.total_due_sc,
                       'recovered', v_recover, 'href', '/leaderboard?tab=wallet&view=loans',
                       'title', 'Loan overdue'));
  perform public.push_notification(
    v_loan.lender_id, 'loan_defaulted_lender', v_loan.borrower_id,
    jsonb_build_object('loanId', v_loan.id, 'amount', v_loan.total_due_sc,
                       'recovered', v_recover, 'href', '/leaderboard?tab=wallet&view=loans',
                       'title', 'Loan defaulted'));

  return jsonb_build_object('ok', true, 'replay', false, 'status', 'defaulted',
                            'recovered', v_recover,
                            'forfeited', greatest(v_loan.total_due_sc - v_recover, 0),
                            'graceHours', v_hours);
end;
$function$


-- _social_loan_sweep
CREATE OR REPLACE FUNCTION public._social_loan_sweep(p_user uuid)
 RETURNS integer
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare
  v_row record;
  v_count int := 0;
begin
  if p_user is null then return 0; end if;

  for v_row in
    select id, borrower_id
      from public.social_loans
     where status = 'pending'
       and expires_at <= now()
       and (borrower_id = p_user or lender_id = p_user)
     order by expires_at
     limit 50
     for update skip locked
  loop
    update public.social_loans
       set status = 'expired', updated_at = now()
     where id = v_row.id;

    perform public.push_notification(
      v_row.borrower_id, 'loan_expired', null,
      jsonb_build_object('loanId', v_row.id, 'href', '/leaderboard?tab=wallet&view=loans',
                         'title', 'Loan request expired'));
    v_count := v_count + 1;
  end loop;

  for v_row in
    select id
      from public.social_loans
     where status = 'active'
       and grace_ends_at is not null
       and grace_ends_at <= now()
       and (borrower_id = p_user or lender_id = p_user)
     order by grace_ends_at
     limit 50
     for update skip locked
  loop
    perform public._social_loan_settle_default(v_row.id);
    v_count := v_count + 1;
  end loop;

  return v_count;
end;
$function$


-- _social_pair_accepted
CREATE OR REPLACE FUNCTION public._social_pair_accepted(p_a uuid, p_b uuid)
 RETURNS boolean
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  select exists (
    select 1
      from public.user_relationships r
     where r.status = 'accepted'
       and ((r.user_id = p_a and r.target_id = p_b)
         or (r.user_id = p_b and r.target_id = p_a))
  );
$function$


-- _social_sweep_sc_requests
CREATE OR REPLACE FUNCTION public._social_sweep_sc_requests(p_user uuid)
 RETURNS integer
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare
  v_count integer;
begin
  if p_user is null then return 0; end if;

  update public.social_sc_requests
     set status = 'expired',
         responded_at = coalesce(responded_at, now())
   where status = 'pending'
     and expires_at <= now()
     and (requester_id = p_user or recipient_id = p_user);

  get diagnostics v_count = row_count;
  return v_count;
end;
$function$


-- _squad_roll_week
CREATE OR REPLACE FUNCTION public._squad_roll_week(p_squad_id bigint)
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
begin
  update public.squads
     set week_start = current_date, week_correct = 0, updated_at = now()
   where id = p_squad_id
     and week_start < current_date;
end;
$function$


-- admin_grant_lecturer
CREATE OR REPLACE FUNCTION public.admin_grant_lecturer(p_user_id uuid, p_granted boolean)
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare
  v_target_role public.profiles.role%type;
begin
  if not public.is_admin() then
    raise exception 'Not authorized: admin role required';
  end if;

  select role into v_target_role
    from public.profiles
    where id = p_user_id;
  if not found then
    raise exception 'User not found';
  end if;

  if v_target_role = 'super_admin' then
    raise exception 'Cannot modify a super admin';
  end if;

  insert into public.lecturer_permissions (user_id, granted_by)
    values (p_user_id, auth.uid())
  on conflict (user_id) do update
    set granted_by = case when coalesce(p_granted, false) then auth.uid()
                          else lecturer_permissions.granted_by end,
        revoked_at = case when not coalesce(p_granted, false) then now()
                          else null end;

  insert into public.admin_audit_log (user_id, admin_id, action, metadata)
  values (
    p_user_id,
    auth.uid(),
    case when coalesce(p_granted, false) then 'lecturer_grant' else 'lecturer_revoke' end,
    jsonb_build_object('admin_id', auth.uid(), 'granted', coalesce(p_granted, false))
  );
end;
$function$


-- admin_grant_marketplace_entitlement
CREATE OR REPLACE FUNCTION public.admin_grant_marketplace_entitlement(p_user_id uuid, p_product_id bigint)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare
  v_prod public.marketplace_products%rowtype;
  v_reference text;
  v_rows int := 0;
begin
  if not public.is_admin() then
    return jsonb_build_object('ok', false, 'error', 'NOT_AUTHORIZED');
  end if;
  if p_user_id is null or p_product_id is null then
    return jsonb_build_object('ok', false, 'error', 'INVALID_ARGUMENT');
  end if;

  -- Same protection the other admin RPCs apply: a super-admin account is not a
  -- grant target.
  if exists (select 1 from public.profiles p
              where p.id = p_user_id and p.role = 'super_admin') then
    return jsonb_build_object('ok', false, 'error', 'CANNOT_GRANT_SUPER_ADMIN');
  end if;
  if not exists (select 1 from public.profiles p where p.id = p_user_id) then
    return jsonb_build_object('ok', false, 'error', 'USER_NOT_FOUND');
  end if;

  select * into v_prod from public.marketplace_products where id = p_product_id;
  if v_prod.id is null then
    return jsonb_build_object('ok', false, 'error', 'NOT_FOUND');
  end if;

  -- Cosmetics are refused here too, and for the same reason initiate-payment
  -- refuses them: their entitlement lives in `user_cosmetics`, purchased with
  -- Smart Coins through cosmetic_purchase(). A row in `marketplace_purchases`
  -- would look like a grant and deliver nothing - the exact "charged for an
  -- item that grants nothing" trap. Until an admin Smart-Coin grant path
  -- exists, refusing is the honest answer.
  if v_prod.access_type = 'cosmetic' or v_prod.kind = 'cosmetic' then
    return jsonb_build_object('ok', false, 'error', 'COSMETIC_NOT_CLAIMABLE');
  end if;

  -- Deliberately NOT restricted to free products: an admin can legitimately
  -- grant a paid or premium-included product. The amount is still recorded as
  -- 0 because nothing was charged, and `metadata` carries the reason below.
  v_reference := 'admin:' || md5(p_product_id::text || ':' || p_user_id::text);

  insert into public.marketplace_purchases
         (user_id, product_id, amount, reference, status)
  values (p_user_id, p_product_id, 0, v_reference, 'complete')
  on conflict (user_id, product_id) do nothing;

  get diagnostics v_rows = row_count;

  insert into public.admin_audit_log (user_id, admin_id, action, metadata)
  values (
    p_user_id,
    auth.uid(),
    'marketplace_entitlement_grant',
    jsonb_build_object(
      'admin_id', auth.uid(),
      'product_id', p_product_id,
      'product_title', v_prod.title,
      'access_type', v_prod.access_type,
      'created', (v_rows > 0)
    )
  );

  return jsonb_build_object(
    'ok', true,
    'productId', p_product_id,
    'userId', p_user_id,
    'amount', 0,
    'replay', (v_rows = 0)
  );
end;
$function$


-- admin_lecture_refund_begin
CREATE OR REPLACE FUNCTION public.admin_lecture_refund_begin(p_actor uuid, p_classroom uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare
  v_is_admin boolean;
  v_room public.lecture_classrooms;
  v_sessions integer;
  v_list jsonb;
begin
  select exists (select 1 from public.profiles
                  where id = coalesce(p_actor, '00000000-0000-0000-0000-000000000000'::uuid)
                    and role in ('admin', 'super_admin')) into v_is_admin;
  if not v_is_admin then
    return jsonb_build_object('ok', false, 'error', 'NOT_ADMIN');
  end if;

  select * into v_room from public.lecture_classrooms where id = p_classroom;
  if v_room.id is null then
    return jsonb_build_object('ok', false, 'error', 'CLASSROOM_NOT_FOUND');
  end if;

  -- Eligible = cancelled, OR never went live and still active.
  if v_room.status <> 'cancelled' then
    select count(*) into v_sessions from public.lecture_sessions
     where classroom_id = p_classroom;
    if v_sessions > 0 then
      return jsonb_build_object('ok', false, 'error', 'REFUND_INELIGIBLE');
    end if;
  end if;

  -- Idempotent: a second begin returns the SAME pending list, never double-flags.
  insert into public.lecture_audit_log (classroom_id, actor_id, action, target_id, meta)
  select p_classroom, p_actor, 'lecture_refund_begin', null,
         jsonb_build_object('bundles', count(*), 'seats', coalesce(sum(b.seats_total), 0))
    from public.lecture_seat_bundles b
   where b.classroom_id = p_classroom
     and b.refund_state = 'none'
     and b.seats_total > 0
   having count(*) > 0;

  update public.lecture_seat_bundles
     set refund_state = 'pending'
   where classroom_id = p_classroom
     and refund_state = 'none'
     and seats_total > 0;

  select coalesce(jsonb_agg(jsonb_build_object(
      'reference', b.reference, 'buyerId', b.buyer_id,
      'seatsTotal', b.seats_total,
      'amountKobo', b.seats_total * coalesce((public._lecture_cfg() ->> 'seat_price_kobo')::int, 30000))
    ), '[]'::jsonb)
    into v_list
  from public.lecture_seat_bundles b
   where b.classroom_id = p_classroom and b.refund_state = 'pending';

  return jsonb_build_object('ok', true, 'classroomId', p_classroom, 'charges', v_list);
end;
$function$


-- admin_lecture_refund_settle
CREATE OR REPLACE FUNCTION public.admin_lecture_refund_settle(p_actor uuid, p_reference text, p_ok boolean, p_error text DEFAULT NULL::text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare
  v_b public.lecture_seat_bundles;
  v_is_admin0 boolean;
begin
  select exists (select 1 from public.profiles
                  where id = coalesce(p_actor, '00000000-0000-0000-0000-000000000000'::uuid)
                    and role in ('admin', 'super_admin')) into v_is_admin0;
  if not coalesce(v_is_admin0, false) then
    return jsonb_build_object('ok', false, 'error', 'NOT_ADMIN');
  end if;

  select * into v_b from public.lecture_seat_bundles
   where reference = btrim(coalesce(p_reference, ''));
  if v_b.id is null then
    return jsonb_build_object('ok', false, 'error', 'BUNDLE_NOT_FOUND');
  end if;
  if v_b.refund_state not in ('pending', 'failed') then
    return jsonb_build_object('ok', true, 'replay', true, 'refundState', v_b.refund_state);
  end if;

  update public.lecture_seat_bundles
     set refund_state = case when coalesce(p_ok, false) then 'refunded' else 'failed' end,
         refunded_at = case when coalesce(p_ok, false) then now() else null end,
         refund_error = coalesce(btrim(coalesce(p_error, '')), null)
   where id = v_b.id;

  insert into public.lecture_audit_log (classroom_id, actor_id, action, target_id, meta)
    values (v_b.classroom_id, p_actor,
      case when coalesce(p_ok, false) then 'lecture_refund_ok' else 'lecture_refund_failed' end,
      null, jsonb_build_object('reference', v_b.reference, 'error', p_error));

  return jsonb_build_object('ok', true, 'refundState',
    case when coalesce(p_ok, false) then 'refunded' else 'failed' end);
end;
$function$


-- admin_set_activation
CREATE OR REPLACE FUNCTION public.admin_set_activation(p_user_id uuid, p_activated boolean)
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare
  v_target_role public.profiles.role%type;
begin
  if not public.is_admin() then
    raise exception 'Not authorized: admin role required';
  end if;

  select role into v_target_role
    from public.profiles
    where id = p_user_id;
  if not found then
    raise exception 'User not found';
  end if;

  if v_target_role = 'super_admin' then
    raise exception 'Cannot modify a super admin';
  end if;

  update public.profiles
     set is_activated = coalesce(p_activated, false)
   where id = p_user_id;
end;
$function$


-- admin_set_flashcard_access
CREATE OR REPLACE FUNCTION public.admin_set_flashcard_access(p_user_id uuid, p_granted boolean)
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare
  v_target_role public.profiles.role%type;
begin
  if not public.is_admin() then
    raise exception 'Not authorized: admin role required';
  end if;

  select role into v_target_role
    from public.profiles
    where id = p_user_id;
  if not found then
    raise exception 'User not found';
  end if;

  if v_target_role = 'super_admin' then
    raise exception 'Cannot modify a super admin';
  end if;

  update public.profiles
     set flashcard_access = coalesce(p_granted, false),
         flashcard_granted_by = case when p_granted then auth.uid() else flashcard_granted_by end,
         flashcard_granted_at = case when p_granted then now() else flashcard_granted_at end,
         flashcard_revoked_at = case when not p_granted then now() else flashcard_revoked_at end
   where id = p_user_id;

  insert into public.admin_audit_log (user_id, admin_id, action, metadata)
  values (
    p_user_id,
    auth.uid(),
    case when p_granted then 'flashcard_grant' else 'flashcard_revoke' end,
    jsonb_build_object('admin_id', auth.uid(), 'granted', coalesce(p_granted, false))
  );
end;
$function$


-- admin_set_plan_pricing
CREATE OR REPLACE FUNCTION public.admin_set_plan_pricing(p_plan_id bigint, p_price numeric, p_reference_price numeric DEFAULT NULL::numeric, p_is_active boolean DEFAULT NULL::boolean, p_sort_order integer DEFAULT NULL::integer)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
declare
  v_plan record;
  v_me uuid := auth.uid();
  v_before jsonb;
  v_after jsonb;
begin
  if not public.is_admin() then
    return jsonb_build_object('ok', false, 'code', 'NOT_AUTHORIZED');
  end if;

  select * into v_plan from public.subscription_plans where id = p_plan_id;
  if not found then
    return jsonb_build_object('ok', false, 'code', 'NOT_FOUND');
  end if;

  -- duration_days is NOT settable here on purpose. The billing interval is what
  -- a customer is agreeing to, and it is not a marketing knob.
  if p_price is null or p_price < 0 then
    return jsonb_build_object('ok', false, 'code', 'INVALID_PRICE',
      'message', 'Price must be zero or greater.');
  end if;
  if p_reference_price is not null and p_reference_price < 0 then
    return jsonb_build_object('ok', false, 'code', 'INVALID_REFERENCE_PRICE',
      'message', 'Reference price must be zero or greater.');
  end if;
  if p_reference_price is not null and p_reference_price <= p_price then
    return jsonb_build_object('ok', false, 'code', 'REFERENCE_NOT_ABOVE_PRICE',
      'message', 'A reference price must be higher than the price it is discounting, or it should be left empty.');
  end if;
  if p_sort_order is not null and p_sort_order < 0 then
    return jsonb_build_object('ok', false, 'code', 'INVALID_SORT_ORDER');
  end if;

  select jsonb_build_object('price', price, 'reference_price', reference_price,
                            'is_active', is_active, 'sort_order', sort_order)
    into v_before
    from public.subscription_plans where id = p_plan_id;

  update public.subscription_plans
     set price             = p_price,
         reference_price   = p_reference_price,
         is_active         = coalesce(p_is_active, is_active),
         sort_order        = coalesce(p_sort_order, sort_order)
   where id = p_plan_id;

  select jsonb_build_object('price', price, 'reference_price', reference_price,
                            'is_active', is_active, 'sort_order', sort_order)
    into v_after
    from public.subscription_plans where id = p_plan_id;

  insert into public.admin_audit_log (user_id, admin_id, action, metadata)
  values (p_plan_id, v_me, 'plan_pricing_change',
          jsonb_build_object('before', v_before, 'after', v_after));

  return jsonb_build_object('ok', true, 'plan_id', p_plan_id, 'after', v_after);
end;
$function$


-- admin_set_premium_offer
CREATE OR REPLACE FUNCTION public.admin_set_premium_offer(p_enabled boolean, p_starts_at timestamp with time zone DEFAULT NULL::timestamp with time zone, p_ends_at timestamp with time zone DEFAULT NULL::timestamp with time zone, p_headline text DEFAULT NULL::text, p_subline text DEFAULT NULL::text, p_eligibility_note text DEFAULT NULL::text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
declare
  v_me uuid := auth.uid();
  v_before jsonb;
  v_state text;
begin
  if not public.is_admin() then
    return jsonb_build_object('ok', false, 'code', 'NOT_AUTHORIZED');
  end if;

  if p_enabled then
    if p_starts_at is null or p_ends_at is null then
      return jsonb_build_object('ok', false, 'code', 'MISSING_DATES',
        'message', 'An active offer needs both a start and an end.');
    end if;
    if p_ends_at <= p_starts_at then
      return jsonb_build_object('ok', false, 'code', 'END_BEFORE_START',
        'message', 'The offer must end after it starts.');
    end if;
    -- A window that has already elapsed is refused, because it is a countdown
    -- to a deadline in the past. This is the check that stops "expired offer
    -- still showing as live" from being reachable through configuration.
    if p_ends_at <= now() then
      return jsonb_build_object('ok', false, 'code', 'OFFER_ALREADY_ENDED',
        'message', 'That end time is in the past, so the offer would never be active.');
    end if;
  end if;

  select value into v_before from public.server_config where key = 'premium_offer';

  insert into public.server_config (key, value, description)
  values ('premium_offer',
    jsonb_build_object(
      'enabled', coalesce(p_enabled, false),
      'starts_at', p_starts_at,
      'ends_at', p_ends_at,
      'headline', nullif(trim(coalesce(p_headline, '')), ''),
      'subline', nullif(trim(coalesce(p_subline, '')), ''),
      'eligibility_note', nullif(trim(coalesce(p_eligibility_note, '')), '')
    ),
    'The one authoritative student-promotion window. Countdowns everywhere read these two timestamps.')
  on conflict (key) do update
    set value = excluded.value, description = excluded.description, updated_at = now();

  select public.premium_offer_public() ->> 'state' into v_state;

  insert into public.admin_audit_log (user_id, admin_id, action, metadata)
  values (coalesce(v_me, auth.uid()), v_me, 'premium_offer_change',
          jsonb_build_object('before', v_before, 'state_after', v_state));

  return jsonb_build_object('ok', true, 'state', v_state,
                           'offer', public.premium_offer_public());
end;
$function$


-- admin_set_role
CREATE OR REPLACE FUNCTION public.admin_set_role(p_user_id uuid, p_new_role text)
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare
  v_target_role public.profiles.role%type;
  v_caller_role text := public.my_role();
begin
  if not public.is_admin() then
    raise exception 'Not authorized: admin role required';
  end if;

  if p_new_role not in ('student', 'admin', 'super_admin') then
    raise exception 'Invalid role: %', p_new_role;
  end if;

  select role into v_target_role
    from public.profiles
    where id = p_user_id;
  if not found then
    raise exception 'User not found';
  end if;

  if v_target_role = 'super_admin' then
    raise exception 'Cannot modify a super admin';
  end if;

  if p_new_role = 'super_admin' and v_caller_role <> 'super_admin' then
    raise exception 'Only a super admin can grant the super admin role';
  end if;

  update public.profiles
     set role = p_new_role,
         is_activated = case
           when p_new_role in ('admin', 'super_admin') then true
           else is_activated
         end
   where id = p_user_id;
end;
$function$


-- anonymous_room_delete_host
CREATE OR REPLACE FUNCTION public.anonymous_room_delete_host(p_group bigint, p_user uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare
  v_group public.study_groups;
  v_post_count integer := 0;
begin
  if p_user is null then
    raise exception 'AUTH_REQUIRED' using errcode = '28000';
  end if;
  if p_group is null then
    raise exception 'INVALID_GROUP' using errcode = '22023';
  end if;

  -- Serialise concurrent host deletes / leave attempts on this one group.
  perform pg_advisory_xact_lock(hashtext('anon_room_delete:' || p_group::text));

  select * into v_group from public.study_groups where id = p_group;
  if not found then
    return jsonb_build_object('ok', true, 'deleted', true, 'already_gone', true);
  end if;
  if v_group.type <> 'anonymous' then
    raise exception 'NOT_ANONYMOUS' using errcode = '22023';
  end if;

  -- Host test mirrors the two ways ownership is recorded: the creator column
  -- set at creation, and the membership row created alongside it. Either is
  -- sufficient; a member with no ownership marker is NOT the host.
  if v_group.creator_id is distinct from p_user
     and not exists (
       select 1 from public.study_group_members m
       where m.group_id = p_group
         and m.user_id  = p_user
         and m.role     = 'owner'
     ) then
    raise exception 'OWNER_CANNOT_LEAVE' using errcode = '22023';
  end if;

  -- 1. POSTS FIRST. See the header. This is the step that must never be
  --    skipped, deferred, or moved below the group delete.
  select count(*) into v_post_count
    from public.community_posts where group_id = p_group;

  delete from public.community_posts where group_id = p_group;

  -- 2. Detach quiz results rather than destroying them.
  update public.quiz_results set group_id = null where group_id = p_group;

  -- 3. Now the room. Everything still attached cascades.
  delete from public.study_groups where id = p_group;

  -- 4. The host's own visit key, so a re-join mints a FRESH alias rather than
  --    reusing this tab's pseudonym. Non-fatal by design.
  begin
    delete from public.anonymous_room_identities
     where group_id = p_group and user_id = p_user;
  exception when others then
    null;
  end;

  return jsonb_build_object(
    'ok', true,
    'deleted', true,
    'group_id', p_group,
    'posts_deleted', v_post_count
  );
end;
$function$


-- apply_quiz_batch_score
CREATE OR REPLACE FUNCTION public.apply_quiz_batch_score(p_batch_id uuid, p_user_id uuid, p_difficulty text DEFAULT NULL::text, p_subject text DEFAULT NULL::text, p_duration_seconds integer DEFAULT 0, p_group_id bigint DEFAULT NULL::bigint)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$

declare
  v_batch public.quiz_batches%rowtype;
  v_user uuid;
  v_award public.player_score_awards%rowtype;
  v_stats public.player_stats%rowtype;
  v_difficulty text;
  v_subject text;
  v_duration int;
  v_group_id bigint;
  v_correct int := 0;
  v_total int := 0;
  v_pct numeric;
  v_threshold int;
  v_passed boolean;
  v_result_id bigint;
  v_replay boolean := false;
  v_fresh boolean := false;
  v_sc_payout int := 0;
  v_sc_awarded boolean := false;
  v_sc_res jsonb;
  v_sc_balance integer := 0;
begin
  v_user := coalesce(auth.uid(), p_user_id);
  if v_user is null then
    return jsonb_build_object('ok', false, 'awarded', false, 'error', 'UNAUTHENTICATED');
  end if;

  select * into v_batch from public.quiz_batches where id = p_batch_id;
  if not found then
    return jsonb_build_object('ok', false, 'awarded', false, 'error', 'BATCH_NOT_FOUND');
  end if;
  if v_batch.user_id is distinct from v_user then
    return jsonb_build_object('ok', false, 'awarded', false, 'error', 'FORBIDDEN');
  end if;

  select * into v_award from public.player_score_awards where batch_id = p_batch_id;
  v_replay := v_award.batch_id is not null;

  update public.quiz_batches
    set status = 'completed', completed_at = coalesce(completed_at, now())
  where id = p_batch_id and status in ('reserved', 'started');

  select count(*) filter (where answered and correct),
         count(*) filter (where answered)
    into v_correct, v_total
  from public.quiz_batch_questions
  where batch_id = p_batch_id;

  v_difficulty := case when p_difficulty in ('Easy','Moderate','Hard','Expert','Master','Extreme') then p_difficulty else 'Easy' end;
  v_subject := left(coalesce(nullif(p_subject, ''), ''), 120);
  v_duration := greatest(0, least(coalesce(p_duration_seconds, 0), 60 * 60 * 24 * 7));
  v_group_id := p_group_id;
  if v_group_id is not null
     and not exists (select 1 from public.study_group_members m where m.user_id = v_user and m.group_id = v_group_id)
     and not public.is_admin() then
    v_group_id := null;
  end if;

  v_pct := case when v_total > 0 then ceil(v_correct * 100.0 / v_total) else 0 end;
  v_threshold := case v_difficulty
    when 'Easy' then 50 when 'Moderate' then 60 when 'Hard' then 70
    when 'Expert' then 75 when 'Master' then 80 when 'Extreme' then 85
    else 60 end;
  v_passed := v_pct >= v_threshold;

  insert into public.quiz_results
    (user_id, mode, difficulty, subject, score, total, passed, duration_seconds, group_id, batch_id)
  values
    (v_user, v_batch.mode, v_difficulty, v_subject, v_correct, v_total, v_passed, v_duration, v_group_id, p_batch_id)
  on conflict (batch_id) do nothing;

  select id into v_result_id from public.quiz_results where batch_id = p_batch_id;

  -- SC performance payout formula (matches the client's historical rate set):
  -- Hard/Expert/Extreme pay 0.5 SC per correct answer, everything else 0.1.
  -- The wallet is integer, so the (score × rate) product is rounded.
  -- v80: passive faucets are OFF, so a quiz round no longer pays coins.
  -- player_score is untouched - quizzes still move you up the leaderboard,
  -- they just do not create Smart Coins. Duel/arena wins still do.
  v_sc_payout := case when public._sc_faucets_enabled()
    then round((v_correct::numeric *
      case when v_difficulty in ('Hard','Expert','Extreme') then 0.5 else 0.1 end))::int
    else 0 end;

  if not v_replay then
    insert into public.player_score_awards
      (batch_id, user_id, player_score_delta, correct_delta, total_delta,
       sc_credited, awarded_at)
    values
      (p_batch_id, v_user, v_correct, v_correct, v_total, v_sc_payout, now())
    on conflict (batch_id) do nothing
    returning * into v_award;
  end if;

  -- Single, atomic fresh-award stage: player_score AND the SC wallet move
  -- together and ONLY on the fresh award, so a retry/replay can never double
  -- credit either of them.
  if not v_replay and v_award.batch_id is not null then
    v_fresh := true;

    insert into public.player_stats
      (user_id, player_score, correct_answers, total_answers, score_achieved_at, updated_at)
    values
      (v_user, v_award.player_score_delta, v_award.correct_delta, v_award.total_delta,
       case when v_award.player_score_delta > 0 then now() end, now())
    on conflict (user_id) do update set
      player_score    = public.player_stats.player_score + excluded.player_score,
      correct_answers = public.player_stats.correct_answers + excluded.correct_answers,
      total_answers   = public.player_stats.total_answers + excluded.total_answers,
      score_achieved_at = case
        when excluded.player_score > 0 then now()
        else public.player_stats.score_achieved_at
      end,
      updated_at = now();

    if v_sc_payout > 0 then
      v_sc_res := public._sc_apply(v_user, v_sc_payout, 'quiz_performance', 'quiz',
                                   'earn', 'quiz_batch',
                                   p_batch_id::text,
                                   jsonb_build_object('course', v_batch.mode,
                                                      'score', v_correct,
                                                      'total', v_total));
      v_sc_awarded := coalesce((v_sc_res ->> 'ok')::boolean, false);
    end if;
  end if;

  select coalesce(smart_coins, 0) into v_sc_balance
  from public.profiles where id = v_user;

  select * into v_stats from public.player_stats where user_id = v_user;

  return jsonb_build_object(
    'ok', true,
    'awarded', v_fresh,
    'replay', v_replay,
    'resultId', v_result_id,
    'score', v_correct,
    'total', v_total,
    'passed', v_passed,
    'correctAnswers', v_correct,
    'totalAnswers', v_total,
    'playerScore', coalesce(v_stats.player_score, 0),
    'correctAnswersTotal', coalesce(v_stats.correct_answers, 0),
    'totalAnswersTotal', coalesce(v_stats.total_answers, 0),
    'scAwarded', v_sc_awarded,
    'scBalance', v_sc_balance,
    'difficulty', v_difficulty,
    'subject', v_subject,
    'mode', v_batch.mode,
    'groupId', v_group_id
  );
end;
$function$


-- apply_referral
CREATE OR REPLACE FUNCTION public.apply_referral(p_code text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare
  v_user uuid := auth.uid();
  v_referrer uuid;
begin
  if v_user is null then
    return jsonb_build_object('ok', false, 'error', 'UNAUTHENTICATED');
  end if;
  if p_code is null or btrim(p_code) = '' then
    return jsonb_build_object('ok', false, 'error', 'INVALID_CODE');
  end if;

  select id into v_referrer
    from public.profiles
   where referral_code = upper(btrim(p_code));
  if v_referrer is null then
    return jsonb_build_object('ok', false, 'error', 'UNKNOWN_CODE');
  end if;
  if v_referrer = v_user then
    return jsonb_build_object('ok', false, 'error', 'SELF_REFERRAL');
  end if;

  if exists (select 1 from public.referrals where referred_id = v_user) then
    return jsonb_build_object('ok', false, 'error', 'ALREADY_REFERRED');
  end if;

  update public.profiles set referrer_id = v_referrer, updated_at = now()
   where id = v_user;

  insert into public.referrals (referrer_id, referred_id)
  values (v_referrer, v_user)
  on conflict (referred_id) do nothing;

  return jsonb_build_object('ok', true, 'referrer', v_referrer);
end;
$function$


-- arena_answer
CREATE OR REPLACE FUNCTION public.arena_answer(p_match_id uuid, p_question_index integer, p_selected text DEFAULT NULL::text, p_double boolean DEFAULT false, p_skipped boolean DEFAULT false)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare
  v_user uuid := auth.uid();
  v_m public.competitive_matches%rowtype;
  v_qid text;
  v_correct text;
  v_is_correct boolean := false;
  v_mult int := 1;
  v_points int := 0;
  v_skip boolean := coalesce(p_skipped, false) or p_selected is null;
  v_first boolean := false;
  v_inserted boolean;
  v_bot_turn jsonb;
begin
  if v_user is null then
    return jsonb_build_object('ok', false, 'error', 'UNAUTHENTICATED');
  end if;
  perform public._arena_claim_write();

  select * into v_m from public.competitive_matches where id = p_match_id;
  if v_m.id is null then
    return jsonb_build_object('ok', false, 'error', 'MATCH_NOT_FOUND');
  end if;
  if not (v_m.creator_id = v_user or v_m.opponent_id = v_user) then
    return jsonb_build_object('ok', false, 'error', 'NOT_YOUR_MATCH');
  end if;
  if v_m.status <> 'active' then
    return jsonb_build_object('ok', false, 'error', 'MATCH_NOT_ACTIVE',
                              'status', v_m.status);
  end if;
  if v_m.starts_at is null or now() > v_m.ends_at then
    return jsonb_build_object('ok', false, 'error', 'MATCH_EXPIRED');
  end if;
  if p_question_index < 0 or p_question_index >= v_m.question_count then
    return jsonb_build_object('ok', false, 'error', 'INVALID_QUESTION_INDEX');
  end if;

  if not v_skip then
    v_qid := jsonb_array_element_text(v_m.question_ids, p_question_index);
    select q.correct_answer into v_correct
    from public.questions q
    where q.id::text = v_qid and q.exam_framework = 'NMCN' and q.is_active;
    if v_correct is null then
      return jsonb_build_object('ok', false, 'error', 'NO_ANSWER_KEY');
    end if;
    v_is_correct := public._cm_normalize_answer(p_selected)
                    = public._cm_normalize_answer(v_correct);

    -- The ONE Double: consumed only by a real, non-skipped submit, and only
    -- for this question. A losing race falls through to the stored grade.
    if p_double and not exists (
      select 1 from public.competitive_match_answers
      where match_id = p_match_id and player_id = v_user and multiplier = 2
    ) then
      v_mult := 2;
    end if;

    -- Locked scoring: correct 1 (2 with Double), incorrect 0, skip 0.
    v_points := case when v_is_correct then v_mult else 0 end;
  end if;

  -- FIRST-ANSWER-WINS. The Double is spent only if this insert actually won;
  -- a replay never burns it.
  --
  -- `on conflict do nothing` does NOT raise, so the winning insert is detected
  -- via RETURNING (no row => no insert => replay). A collision on the partial
  -- uq_cma_one_double index is a DIFFERENT constraint, so it raises and is
  -- caught: the race loser falls through to the stored grade.
  begin
    insert into public.competitive_match_answers
      (match_id, player_id, question_index, selected_answer, is_correct,
       multiplier, points, skipped, is_bot)
    values
      (p_match_id, v_user, p_question_index,
       case when v_skip then null else p_selected end,
       v_is_correct, v_mult, v_points, v_skip, false)
    on conflict (match_id, player_id, question_index) do nothing
    returning true into v_inserted;
    v_first := coalesce(v_inserted, false);
  exception when unique_violation then
    v_first := false;
  end;

  if not v_first then
    select a.is_correct, a.multiplier, a.points, a.skipped
      into v_is_correct, v_mult, v_points, v_skip
    from public.competitive_match_answers a
    where a.match_id = p_match_id and a.player_id = v_user
      and a.question_index = p_question_index;
  end if;

  -- The bot answers the same index now, so the scoreboard advances live.
  v_bot_turn := public._arena_bot_turn(p_match_id, p_question_index);

  perform public._arena_log(p_match_id, v_user, 'answered',
    jsonb_build_object('index', p_question_index, 'points', v_points,
                       'multiplier', v_mult, 'skipped', v_skip));

  return jsonb_build_object(
    'ok', true, 'matchId', p_match_id, 'questionIndex', p_question_index,
    'isCorrect', v_is_correct, 'skipped', v_skip,
    'multiplier', v_mult, 'points', v_points,
    'double', (v_mult = 2), 'replay', not v_first,
    'myScore', public._arena_score(p_match_id, v_user),
    'botTurn', v_bot_turn,
    'remainingMs', (extract(epoch from (v_m.ends_at - now())) * 1000)::bigint);
end;
$function$


-- arena_cancel
CREATE OR REPLACE FUNCTION public.arena_cancel(p_match_id uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare
  v_user uuid := auth.uid();
  v_m public.competitive_matches%rowtype;
begin
  if v_user is null then
    return jsonb_build_object('ok', false, 'error', 'UNAUTHENTICATED');
  end if;
  perform public._arena_claim_write();

  select * into v_m from public.competitive_matches where id = p_match_id;
  if v_m.id is null then
    return jsonb_build_object('ok', false, 'error', 'MATCH_NOT_FOUND');
  end if;
  if v_m.creator_id <> v_user then
    return jsonb_build_object('ok', false, 'error', 'NOT_THE_CREATOR');
  end if;
  if v_m.starts_at is not null then
    return jsonb_build_object('ok', false, 'error', 'MATCH_ALREADY_STARTED');
  end if;

  delete from public.arena_queue where user_id = v_user;
  perform public._arena_log(p_match_id, v_user, 'cancel', '{}'::jsonb);
  return public._arena_resolve(p_match_id, 'cancel', null, v_user);
end;
$function$


-- arena_challenge_status
CREATE OR REPLACE FUNCTION public.arena_challenge_status(p_user_ids uuid[] DEFAULT '{}'::uuid[])
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare
  v_me uuid := auth.uid();
  v_stake int := coalesce(
    nullif(public._arena_rules() ->> 'stake_fixed', '')::int,
    (select min((t::int)::int)
       from jsonb_array_elements_text(
              coalesce(public._arena_rules() -> 'stakes', '[2]'::jsonb)) t
      where (t::text) ~ '^\s*\d+\s*$'),
    2);
  v_min int := greatest(coalesce(
    nullif(public._arena_rules() ->> 'stake_fixed', '')::int, 2), 5);
  v_me_coins int := 0;
  v_caller text;
  v_rows jsonb;
begin
  if v_me is null then
    return jsonb_build_object('ok', false, 'error', 'UNAUTHENTICATED');
  end if;

  select coalesce(p.smart_coins, 0)
    into v_me_coins
    from public.profiles p where p.id = v_me;

  v_caller := case
                when public._arena_in_active_match(v_me) is not null
                  then 'ALREADY_IN_MATCH'
                when coalesce(v_me_coins, 0) < v_min then 'INSUFFICIENT_SC'
                else null end;

  select coalesce(jsonb_agg(jsonb_build_object(
           'userId', f.user_id,
           'name', public._person_pair_name(v_me, f.user_id),
           'inMatch', x.busy,
           'canChallenge', f.coins >= v_min
                               and not x.busy
                               and not x.open_pair
                               and not x.blocked,
           'reason', case
                       when x.blocked then 'BLOCKED'
                       when x.busy then 'OPPONENT_BUSY'
                       when f.coins < v_min then 'OPPONENT_INSUFFICIENT_SC'
                       when x.open_pair then 'INVITE_ALREADY_OPEN'
                       else null end,
           'stake', v_stake,
           'isBot', false
         ) order by f.user_id), '[]'::jsonb)
    into v_rows
    from (
      select s.id as user_id,
             coalesce(pb.smart_coins, 0) as coins
        from (
          select distinct t.id
            from unnest(coalesce(p_user_ids, '{}'::uuid[])) as t(id)
           where t.id is not null
             and t.id <> v_me
           limit 200
        ) s
        join public.profiles pb on pb.id = s.id
    ) f
    cross join lateral (
      select (public._arena_in_active_match(f.user_id) is not null) as busy,
             exists (
               select 1 from public.arena_invites i
                where i.status = 'pending'
                  and ((i.from_user = v_me and i.to_user = f.user_id)
                    or (i.to_user = v_me and i.from_user = f.user_id))
             ) as open_pair,
             public._blocked_between(v_me, f.user_id) as blocked
    ) x;

  return jsonb_build_object(
    'ok', true,
    'stake', v_stake,
    'minCoins', v_min,
    'callerBlocked', v_caller,
    'callerReason', v_caller,
    'players', v_rows
  );
end;
$function$


-- arena_challenge_targets
CREATE OR REPLACE FUNCTION public.arena_challenge_targets(p_limit integer DEFAULT 100, p_offset integer DEFAULT 0)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare
  v_me uuid := auth.uid();
  v_stake int := coalesce(
    nullif(public._arena_rules() ->> 'stake_fixed', '')::int,
    (select min((t::int)::int)
       from jsonb_array_elements_text(
              coalesce(public._arena_rules() -> 'stakes', '[2]'::jsonb)) t
      where (t::text) ~ '^\s*\d+\s*$'),
    2);
  v_min int := greatest(coalesce(
    nullif(public._arena_rules() ->> 'stake_fixed', '')::int, 2), 5);
  v_me_coins int := 0;
  v_me_busy boolean := false;
  v_caller text;
  v_limit int := greatest(least(coalesce(p_limit, 100), 500), 1);
  v_offset int := greatest(coalesce(p_offset, 0), 0);
  v_total int;
  v_rows jsonb;
begin
  if v_me is null then
    return jsonb_build_object('ok', false, 'error', 'UNAUTHENTICATED');
  end if;

  select coalesce(p.smart_coins, 0)
    into v_me_coins
    from public.profiles p where p.id = v_me;
  v_me_busy := (public._arena_in_active_match(v_me) is not null);

  -- v107: activation is not a gate. Solvency is.
  v_caller := case
                when v_me_busy then 'ALREADY_IN_MATCH'
                when coalesce(v_me_coins, 0) < v_min then 'INSUFFICIENT_SC'
                else null end;

  select count(*) into v_total from public.v_competitive_base;

  with ranked as (
    select v.user_id,
           row_number() over (
             order by (v.parts ->> 'score')::int desc,
                      (v.parts ->> 'threeVThreeWins')::int desc,
                      (v.parts ->> 'oneVOneWins')::int desc,
                      (v.parts ->> 'wins')::int desc,
                      v.sc_balance desc,
                      v.user_id asc
           )::int as rank
      from public.v_competitive_base v
  ),
  scoped as (
    select r.user_id, r.rank
      from ranked r
     where r.user_id <> v_me
     order by r.rank asc
     limit v_limit offset v_offset
  ),
  facts as (
    select s.user_id, s.rank,
           coalesce(pb.smart_coins, 0) as coins
      from scoped s
      left join public.profiles pb on pb.id = s.user_id
  )
  select coalesce(jsonb_agg(jsonb_build_object(
           'rank', f.rank,
           'userId', f.user_id,
           'name', public._person_pair_name(v_me, f.user_id),
           'inMatch', x.busy,
           'callerBlocked', v_caller,
           'canChallenge', f.coins >= v_min
                               and not x.busy
                               and not x.open_pair
                               and not x.blocked,
           'reason', case
                       when x.blocked then 'BLOCKED'
                       when x.busy then 'OPPONENT_BUSY'
                       when f.coins < v_min then 'OPPONENT_INSUFFICIENT_SC'
                       when x.open_pair then 'INVITE_ALREADY_OPEN'
                       else null end
         ) order by f.rank asc), '[]'::jsonb)
    into v_rows
    from facts f
    cross join lateral (
      select (public._arena_in_active_match(f.user_id) is not null) as busy,
             exists (
               select 1 from public.arena_invites i
                where i.status = 'pending'
                  and ((i.from_user = v_me and i.to_user = f.user_id)
                    or (i.to_user = v_me and i.from_user = f.user_id))
             ) as open_pair,
             public._blocked_between(v_me, f.user_id) as blocked
    ) x;

  return jsonb_build_object(
    'ok', true,
    'stake', v_stake,
    'minCoins', v_min,
    'totalPlayers', v_total,
    'callerBlocked', v_caller,
    'callerReason', v_caller,
    'players', v_rows
  );
end;
$function$


-- arena_create_match
CREATE OR REPLACE FUNCTION public.arena_create_match(p_mode text DEFAULT 'duel'::text, p_stake integer DEFAULT 0, p_opponent_id uuid DEFAULT NULL::uuid, p_bot text DEFAULT NULL::text, p_practice boolean DEFAULT false)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare
  v_core jsonb;
  v_bot text := p_bot;
  v_stake integer := coalesce(p_stake, 0);
  v_practice boolean := coalesce(p_practice, false);
begin
  -- THE COIN-BURN FIX. A tutor bot is never a real opponent, so a bot match is
  -- ALWAYS practice: stake forced to 0, no escrow, no history row, no verified
  -- stats — regardless of what the client asked for. p_practice=true in the
  -- core already rejects a bot-less call (PRACTICE_NEEDS_BOT) and a bot-plus-
  -- opponent call (PRACTICE_IS_SOLO), which are both nonsense anyway.
  if v_bot is not null then
    v_practice := true;
    v_stake := 0;
  end if;

  v_core := public._arena_create_match_core(p_mode, v_stake, p_opponent_id, v_bot, v_practice);

  -- Record the pre-decided outcome once, at creation, so _arena_bot_turn can
  -- play it out for the whole match and the decision is auditable.
  if coalesce((v_core ->> 'ok')::boolean, false)
     and (v_core ->> 'matchId') is not null
     and v_bot is not null then
    update public.competitive_matches
       set bot_will_win = (random()::numeric < public._arena_bot_win_rate(v_bot))
     where id = (v_core ->> 'matchId')::uuid
       and bot_will_win is null;
  end if;

  return v_core;
end;
$function$


-- arena_enqueue
CREATE OR REPLACE FUNCTION public.arena_enqueue(p_mode text DEFAULT 'duel'::text, p_stake integer DEFAULT 0, p_format text DEFAULT 'blitz'::text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare
  v_user uuid := auth.uid();
  v_rules jsonb;
  v_prof public.profiles%rowtype;
  v_lock text;
  v_partner record;
  v_res jsonb;
  v_min int;
begin
  if v_user is null then
    return jsonb_build_object('ok', false, 'error', 'UNAUTHENTICATED');
  end if;
  perform public._arena_claim_write();
  perform public._arena_sweep();
  perform public._arena_touch_presence(v_user);

  v_rules := public._arena_rules();
  if p_mode <> 'duel' then
    return jsonb_build_object('ok', false, 'error', 'ARENA_IS_1V1');
  end if;
  if p_format <> 'blitz' then
    return jsonb_build_object('ok', false, 'error', 'ARENA_FORMAT_LOCKED');
  end if;
  if not exists (
    select 1 from jsonb_array_elements_text(coalesce(v_rules -> 'stakes', '[2]'::jsonb)) t
    where t::int = p_stake
  ) then
    return jsonb_build_object('ok', false, 'error', 'INVALID_STAKE');
  end if;

  select * into v_prof from public.profiles where id = v_user;
  if v_prof.id is null then
    return jsonb_build_object('ok', false, 'error', 'NO_PROFILE');
  end if;

  v_min := greatest(p_stake, 5);
  if coalesce(v_prof.smart_coins, 0) < v_min then
    return jsonb_build_object('ok', false, 'error', 'INSUFFICIENT_SC',
                              'balance', coalesce(v_prof.smart_coins, 0),
                              'minCoins', v_min);
  end if;

  if public._arena_in_active_match(v_user) is not null then
    return jsonb_build_object('ok', false, 'error', 'ALREADY_IN_MATCH',
                              'matchId', public._arena_in_active_match(v_user));
  end if;

  v_lock := 'arena_queue:' || p_mode || ':' || p_stake::text;
  perform pg_advisory_xact_lock(hashtext(v_lock));

  select q.user_id into v_partner
  from public.arena_queue q
  join public.profiles p on p.id = q.user_id
  where q.user_id <> v_user
    and q.mode = p_mode
    and q.stake = p_stake
    and q.format = 'blitz'
    and coalesce(p.smart_coins, 0) >= v_min
    and public._arena_in_active_match(q.user_id) is null
  order by q.created_at asc
  limit 1;

  if v_partner is null then
    insert into public.arena_queue (user_id, mode, stake, format)
    values (v_user, p_mode, p_stake, 'blitz')
    on conflict (user_id) do update
      set created_at = now(), mode = excluded.mode,
          stake = excluded.stake, format = excluded.format;
    return jsonb_build_object('ok', true, 'queued', true, 'stake', p_stake,
                              'minCoins', v_min,
                              'balance', coalesce(v_prof.smart_coins, 0));
  end if;

  delete from public.arena_queue where user_id in (v_user, v_partner.user_id);

  v_res := public.arena_create_match('duel', p_stake, v_partner.user_id, null, false);
  if not coalesce((v_res ->> 'ok')::boolean, false) then
    insert into public.arena_queue (user_id, mode, stake, format)
    values (v_partner.user_id, p_mode, p_stake, 'blitz')
    on conflict (user_id) do nothing;
    return v_res;
  end if;

  perform public._arena_log((v_res ->> 'matchId')::uuid, v_user, 'queued_match'::text,
    jsonb_build_object('partner', v_partner.user_id, 'stake', p_stake));

  return v_res;
end;
$function$


-- arena_flow
CREATE OR REPLACE FUNCTION public.arena_flow(p_match_id uuid, p_active boolean, p_pace integer DEFAULT NULL::integer, p_client_request_id uuid DEFAULT NULL::uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
declare
  v_user uuid := auth.uid();
  v_m public.competitive_matches%rowtype;
  v_state jsonb;
  v_elapsed bigint := 0;
  v_match_ms bigint;
  v_pace integer;
  v_event jsonb;
  v_events jsonb;
  v_seen boolean := false;
  v_changed boolean;
begin
  if v_user is null then
    return jsonb_build_object('ok', false, 'error', 'UNAUTHENTICATED');
  end if;

  if p_active is null then
    return jsonb_build_object('ok', false, 'error', 'INVALID_SELECTION');
  end if;

  -- 3-12s, default 6. A malformed pace is refused before any row is read.
  if p_pace is not null and (p_pace < 3 or p_pace > 12) then
    return jsonb_build_object('ok', false, 'error', 'INVALID_PACE');
  end if;

  -- The v63 guard trigger refuses any mutation of an escrowed row from a
  -- session that has not claimed the arena write. Same call every arena RPC
  -- makes before touching competitive_matches.
  perform public._arena_claim_write();

  select * into v_m
  from public.competitive_matches
  where id = p_match_id
  for update;

  if v_m.id is null then
    return jsonb_build_object('ok', false, 'error', 'MATCH_NOT_FOUND');
  end if;

  if not (v_m.creator_id = v_user or v_m.opponent_id = v_user) then
    return jsonb_build_object('ok', false, 'error', 'NOT_YOUR_MATCH');
  end if;

  if v_m.status <> 'active' then
    return jsonb_build_object(
      'ok', false, 'error', 'MATCH_CLOSED', 'status', v_m.status
    );
  end if;

  -- Flow obeys the shared clock: once it has run out there is nothing to
  -- toggle. Settlement (arena_settle) is the only thing that should run now.
  if now() >= v_m.ends_at then
    return jsonb_build_object(
      'ok', false, 'error', 'MATCH_CLOSED', 'status', 'expired'
    );
  end if;

  -- Elapsed against the SERVER clock, clamped to the match window. Never
  -- negative, never past ends_at.
  if v_m.starts_at is not null and v_m.ends_at is not null then
    v_match_ms := (extract(epoch from (v_m.ends_at - v_m.starts_at)) * 1000)::bigint;
    v_elapsed := greatest(
      0,
      least(
        ((extract(epoch from (now() - v_m.starts_at))) * 1000)::bigint,
        greatest(0, v_match_ms)
      )
    );
  end if;

  v_state := public._arena_flow_state(v_m.flow_events, v_user);
  v_pace := coalesce(p_pace, (v_state->>'pace')::integer, 6);

  -- A replayed request id is answered from the stored log, not appended again.
  if p_client_request_id is not null then
    select exists(
      select 1
      from jsonb_array_elements(v_m.flow_events) e
      where e->>'rid' = p_client_request_id::text
    ) into v_seen;
    if v_seen then
      return jsonb_build_object(
        'ok', true, 'replay', true, 'changed', false,
        'flowActive', coalesce((v_state->>'active')::boolean, false),
        'pace', coalesce((v_state->>'pace')::integer, 6),
        'flowOnMs', public._arena_flow_ms(v_m.flow_events, v_user, v_elapsed)
      );
    end if;
  end if;

  -- Setting the same state (and no new pace) is a no-op, not an event.
  v_changed :=
    (p_active <> coalesce((v_state->>'active')::boolean, false))
    or (p_pace is not null and p_pace <> coalesce((v_state->>'pace')::integer, 6));

  if not v_changed then
    return jsonb_build_object(
      'ok', true, 'replay', false, 'changed', false,
      'flowActive', coalesce((v_state->>'active')::boolean, false),
      'pace', coalesce((v_state->>'pace')::integer, 6),
      'flowOnMs', public._arena_flow_ms(v_m.flow_events, v_user, v_elapsed)
    );
  end if;

  v_event := jsonb_build_object(
    'by', v_user,
    'at', v_elapsed,
    'active', p_active,
    'pace', v_pace
  );
  if p_client_request_id is not null then
    v_event := v_event || jsonb_build_object('rid', p_client_request_id::text);
  end if;

  v_events := v_m.flow_events || jsonb_build_array(v_event);

  update public.competitive_matches
  set flow_events = v_events
  where id = v_m.id;

  return jsonb_build_object(
    'ok', true, 'replay', false, 'changed', true,
    'flowActive', p_active,
    'pace', v_pace,
    'flowOnMs', public._arena_flow_ms(v_events, v_user, v_elapsed)
  );
end;
$function$


-- arena_forfeit
CREATE OR REPLACE FUNCTION public.arena_forfeit(p_match_id uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare
  v_user uuid := auth.uid();
  v_m public.competitive_matches%rowtype;
begin
  if v_user is null then
    return jsonb_build_object('ok', false, 'error', 'UNAUTHENTICATED');
  end if;
  perform public._arena_claim_write();

  select * into v_m from public.competitive_matches where id = p_match_id;
  if v_m.id is null then
    return jsonb_build_object('ok', false, 'error', 'MATCH_NOT_FOUND');
  end if;
  if not (v_m.creator_id = v_user or v_m.opponent_id = v_user) then
    return jsonb_build_object('ok', false, 'error', 'NOT_YOUR_MATCH');
  end if;

  perform public._arena_log(p_match_id, v_user, 'forfeit', '{}'::jsonb);
  return public._arena_resolve(p_match_id, 'forfeit', v_user, v_user);
end;
$function$


-- arena_heartbeat
CREATE OR REPLACE FUNCTION public.arena_heartbeat(p_match_id uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare
  v_user uuid := auth.uid();
  v_m public.competitive_matches%rowtype;
  v_rules jsonb;
begin
  if v_user is null then
    return jsonb_build_object('ok', false, 'error', 'UNAUTHENTICATED');
  end if;
  perform public._arena_claim_write();

  -- Sweep FIRST: this may settle the match.
  perform public._arena_sweep();
  perform public._arena_touch_presence(v_user);

  select * into v_m from public.competitive_matches where id = p_match_id;
  if v_m.id is null then
    return jsonb_build_object('ok', false, 'error', 'MATCH_NOT_FOUND');
  end if;
  if not (v_m.creator_id = v_user or v_m.opponent_id = v_user) then
    return jsonb_build_object('ok', false, 'error', 'NOT_YOUR_MATCH');
  end if;

  v_rules := public._arena_rules();

  if v_m.status = 'active' then
    update public.competitive_matches
       set last_seen_creator_at = case when creator_id = v_user then now() else last_seen_creator_at end,
           last_seen_opponent_at = case when opponent_id = v_user then now() else last_seen_opponent_at end,
           disconnected_creator_at = case when creator_id = v_user then null else disconnected_creator_at end,
           disconnected_opponent_at = case when opponent_id = v_user then null else disconnected_opponent_at end
     where id = p_match_id;
  end if;

  return jsonb_build_object(
    'ok', true, 'matchId', p_match_id, 'status', v_m.status,
    'stake', coalesce(v_m.stake, 0),
    'escrowed', coalesce(v_m.escrow_amount, 0),
    'graceSeconds', coalesce((v_rules ->> 'grace_seconds')::int, 15),
    'opponentDisconnected', (v_m.opponent_id is not null
      and v_m.disconnected_opponent_at is not null),
    'opponentReconnected', (v_m.opponent_id is not null
      and v_m.disconnected_opponent_at is null
      and v_m.last_seen_opponent_at is not null),
    'remainingMs', case when v_m.starts_at is null then null
      else greatest(0, (extract(epoch from (v_m.ends_at - now())) * 1000)::bigint) end,
    'balance', (select smart_coins from public.profiles where id = v_user),
    'myScore', public._arena_score(p_match_id, v_user),
    'opponentScore', public._arena_score(p_match_id, coalesce(
      case when v_m.creator_id = v_user then v_m.opponent_id else v_m.creator_id end,
      public._arena_bot_id(v_m.opponent_bot))));
end;
$function$


-- arena_invite
CREATE OR REPLACE FUNCTION public.arena_invite(p_to_user uuid, p_stake integer DEFAULT 2)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare
  v_user uuid := auth.uid();
  v_rules jsonb;
  v_prof public.profiles%rowtype;
  v_target public.profiles%rowtype;
  v_stake int := coalesce(p_stake, 2);
  v_min int;
  v_id bigint;
begin
  if v_user is null then
    return jsonb_build_object('ok', false, 'error', 'UNAUTHENTICATED');
  end if;
  if p_to_user is null or p_to_user = v_user then
    return jsonb_build_object('ok', false, 'error', 'INVALID_OPPONENT');
  end if;

  perform public._arena_sweep();

  select * into v_prof from public.profiles where id = v_user;
  if v_prof.id is null then
    return jsonb_build_object('ok', false, 'error', 'NO_PROFILE');
  end if;

  v_rules := public._arena_rules();
  if not exists (
    select 1 from jsonb_array_elements_text(coalesce(v_rules -> 'stakes', '[2]'::jsonb)) t
     where t::int = v_stake
  ) then
    return jsonb_build_object('ok', false, 'error', 'INVALID_STAKE');
  end if;

  v_min := greatest(v_stake, 5);
  if coalesce(v_prof.smart_coins, 0) < v_min then
    return jsonb_build_object('ok', false, 'error', 'INSUFFICIENT_SC',
                              'balance', coalesce(v_prof.smart_coins, 0),
                              'minCoins', v_min);
  end if;

  if public._arena_in_active_match(v_user) is not null then
    return jsonb_build_object('ok', false, 'error', 'ALREADY_IN_MATCH');
  end if;

  select * into v_target from public.profiles where id = p_to_user;
  if v_target.id is null then
    return jsonb_build_object('ok', false, 'error', 'OPPONENT_NOT_FOUND');
  end if;

  -- Target-side refusals. busy -> blocked -> open pair -> coins.
  if public._arena_in_active_match(p_to_user) is not null then
    return jsonb_build_object('ok', false, 'error', 'OPPONENT_BUSY');
  end if;
  if public._blocked_between(v_user, p_to_user) then
    return jsonb_build_object('ok', false, 'error', 'BLOCKED');
  end if;
  if exists (select 1 from public.arena_invites i
              where i.status = 'pending'
                and ((i.from_user = v_user and i.to_user = p_to_user)
                  or (i.from_user = p_to_user and i.to_user = v_user))) then
    return jsonb_build_object('ok', false, 'error', 'INVITE_ALREADY_OPEN');
  end if;
  if coalesce(v_target.smart_coins, 0) < v_min then
    return jsonb_build_object('ok', false, 'error', 'OPPONENT_INSUFFICIENT_SC',
                              'balance', coalesce(v_target.smart_coins, 0),
                              'minCoins', v_min);
  end if;

  insert into public.arena_invites (from_user, to_user, stake)
  values (v_user, p_to_user, v_stake)
  on conflict do nothing
  returning id into v_id;

  if v_id is null then
    if exists (select 1 from public.arena_invites i
                where i.status = 'pending'
                  and ((i.from_user = v_user and i.to_user = p_to_user)
                    or (i.from_user = p_to_user and i.to_user = v_user))) then
      return jsonb_build_object('ok', false, 'error', 'INVITE_ALREADY_OPEN');
    end if;
    return jsonb_build_object('ok', false, 'error', 'ALREADY_RELATED');
  end if;

  return jsonb_build_object('ok', true, 'inviteId', v_id, 'stake', v_stake,
                            'minCoins', v_min,
                            'toName', public._person_name(p_to_user, 'pseudonym'),
                            'toUserId', p_to_user);
end;
$function$


-- arena_invite_cancel
CREATE OR REPLACE FUNCTION public.arena_invite_cancel(p_invite_id bigint)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare
  v_user uuid := auth.uid();
  v_inv public.arena_invites%rowtype;
begin
  if v_user is null then
    return jsonb_build_object('ok', false, 'error', 'UNAUTHENTICATED');
  end if;

  select * into v_inv from public.arena_invites where id = p_invite_id;
  if v_inv.id is null or v_inv.status <> 'pending' then
    return jsonb_build_object('ok', false, 'error', 'INVITE_NOT_FOUND');
  end if;
  if v_inv.from_user is null or v_inv.from_user <> v_user then
    return jsonb_build_object('ok', false, 'error', 'NOT_YOUR_INVITE');
  end if;

  update public.arena_invites
     set status = 'cancelled', responded_at = now()
   where id = p_invite_id;
  return jsonb_build_object('ok', true, 'cancelled', true);
end;
$function$


-- arena_invite_ready
CREATE OR REPLACE FUNCTION public.arena_invite_ready(p_invite_id bigint)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare
  v_user uuid := auth.uid();
  v_inv public.arena_invites%rowtype;
begin
  if v_user is null then
    return jsonb_build_object('ok', false, 'error', 'UNAUTHENTICATED');
  end if;

  select * into v_inv from public.arena_invites where id = p_invite_id for update;
  if v_inv.id is null then
    return jsonb_build_object('ok', false, 'error', 'INVITE_NOT_FOUND');
  end if;
  if v_inv.from_user is null or v_inv.from_user <> v_user then
    return jsonb_build_object('ok', false, 'error', 'NOT_YOUR_INVITE');
  end if;
  if v_inv.status <> 'accepted' or v_inv.match_id is null then
    return jsonb_build_object('ok', false, 'error', 'INVITE_NOT_ACCEPTED');
  end if;

  update public.arena_invites
     set joined_at = coalesce(joined_at, now())
   where id = p_invite_id;

  return jsonb_build_object(
    'ok', true,
    'inviteId', p_invite_id,
    'matchId', v_inv.match_id,
    'stake', v_inv.stake,
    'replay', v_inv.joined_at is not null
  );
end;
$function$


-- arena_invite_respond
CREATE OR REPLACE FUNCTION public.arena_invite_respond(p_invite_id bigint, p_accept boolean DEFAULT true)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare
  v_user uuid := auth.uid();
  v_inv public.arena_invites%rowtype;
  v_window int;
  v_res jsonb;
begin
  if v_user is null then
    return jsonb_build_object('ok', false, 'error', 'UNAUTHENTICATED');
  end if;

  select * into v_inv from public.arena_invites where id = p_invite_id for update;
  if v_inv.id is null or v_inv.status <> 'pending' then
    return jsonb_build_object('ok', false, 'error', 'INVITE_NOT_FOUND');
  end if;
  -- NULL-safe on purpose: `to_user <> auth.uid()` alone would be NULL (and so
  -- skipped) for an unauthenticated caller. v78 fixed exactly that bug in
  -- respond_relationship (v77), so the same trap is closed here from the start.
  if v_inv.to_user is null or v_inv.to_user <> v_user then
    return jsonb_build_object('ok', false, 'error', 'NOT_YOUR_INVITE');
  end if;

  v_window := coalesce((public._arena_rules() ->> 'invite_expiry_seconds')::int, 600);
  if v_inv.created_at < now() - make_interval(secs => v_window) then
    update public.arena_invites
       set status = 'expired', responded_at = now()
     where id = p_invite_id;
    return jsonb_build_object('ok', false, 'error', 'INVITE_EXPIRED');
  end if;

  if not p_accept then
    update public.arena_invites
       set status = 'declined', responded_at = now()
     where id = p_invite_id;
    return jsonb_build_object('ok', true, 'declined', true);
  end if;

  -- Accept: build the match through the ONE canonical path, so escrow, the
  -- board, the seal and settlement are byte-identical to a direct challenge.
  -- The accepter becomes creator_id and both sides are escrowed by the same
  -- logic that has been proven by e2e-arena.
  v_res := public.arena_create_match(
    p_mode        => 'duel',
    p_stake       => v_inv.stake,
    p_opponent_id => v_inv.from_user);

  if coalesce((v_res ->> 'ok')::boolean, false) is not true then
    -- Leave the invite pending so they can retry, EXCEPT when the reason makes
    -- retry pointless (they can never afford it / not activated).
    if v_res ->> 'error' in ('OPPONENT_INSUFFICIENT_SC', 'OPPONENT_NOT_ACTIVATED',
                             'OPPONENT_NOT_FOUND', 'INVALID_STAKE') then
      update public.arena_invites
         set status = 'declined', responded_at = now()
       where id = p_invite_id;
      return jsonb_build_object('ok', false, 'error', v_res ->> 'error',
                                'balance', coalesce((select smart_coins
                                                       from public.profiles
                                                      where id = v_user), 0));
    end if;
    return jsonb_build_object('ok', false, 'error', coalesce(v_res ->> 'error', 'INVITE_FAILED'),
                              'detail', v_res);
  end if;

  update public.arena_invites
     set status = 'accepted', responded_at = now(), match_id = (v_res ->> 'matchId')::uuid
   where id = p_invite_id;

  -- The result is the create result plus the invite id, so the client can adopt
  -- the match without a second round trip.
  return v_res || jsonb_build_object('ok', true, 'inviteId', p_invite_id);
end;
$function$


-- arena_invites_list
CREATE OR REPLACE FUNCTION public.arena_invites_list()
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare
  v_user uuid := auth.uid();
  v_window int;
begin
  if v_user is null then
    return jsonb_build_object('ok', false, 'error', 'UNAUTHENTICATED');
  end if;

  perform public._arena_touch_presence(v_user);

  v_window := coalesce((public._arena_rules() ->> 'invite_expiry_seconds')::int, 600);

  update public.arena_invites
     set status = 'expired', responded_at = now()
   where status = 'pending'
     and created_at < now() - make_interval(secs => v_window)
     and (from_user = v_user or to_user = v_user);

  return jsonb_build_object(
    'ok', true,
    'windowSeconds', v_window,
    'incoming', coalesce((
      select jsonb_agg(obj)
        from (
          select jsonb_build_object(
                   'inviteId', i.id,
                   'stake', i.stake,
                   'createdAt', i.created_at,
                   'expiresAt', i.created_at + make_interval(secs => v_window),
                   'userId', other_user,
                   'name', case
                              when public._arena_pair_dueled(v_user, other_user)
                                then public._person_name(other_user, 'real')
                              else public._person_name(other_user, 'pseudonym')
                            end,
                   'isMe', false) as obj
            from (
              select i.id, i.stake, i.created_at, i.from_user as other_user
                from public.arena_invites i
               where i.to_user = v_user and i.status = 'pending'
               order by i.created_at asc
            ) i
        ) t
    ), '[]'::jsonb),
    'outgoing', coalesce((
      select jsonb_agg(obj)
        from (
          select jsonb_build_object(
                   'inviteId', i.id,
                   'stake', i.stake,
                   'createdAt', i.created_at,
                   'expiresAt', i.created_at + make_interval(secs => v_window),
                   'userId', other_user,
                   'name', case
                              when public._arena_pair_dueled(v_user, other_user)
                                then public._person_name(other_user, 'real')
                              else public._person_name(other_user, 'pseudonym')
                            end,
                   'isMe', true) as obj
            from (
              select i.id, i.stake, i.created_at, i.to_user as other_user
                from public.arena_invites i
               where i.from_user = v_user and i.status = 'pending'
               order by i.created_at asc
            ) i
        ) t
    ), '[]'::jsonb),
    'ready', coalesce((
      select jsonb_agg(obj)
        from (
          select jsonb_build_object(
                   'inviteId', i.id,
                   'matchId', i.match_id,
                   'stake', i.stake,
                   'acceptedAt', i.responded_at,
                   'userId', i.to_user,
                   'name', case
                              when public._arena_pair_dueled(v_user, i.to_user)
                                then public._person_name(i.to_user, 'real')
                              else public._person_name(i.to_user, 'pseudonym')
                            end) as obj
            from (
              select i.id, i.match_id, i.stake, i.responded_at, i.to_user
                from public.arena_invites i
               where i.from_user = v_user
                 and i.status = 'accepted'
                 and i.match_id is not null
                 and i.joined_at is null
                 and i.responded_at > now() - interval '10 minutes'
               order by i.responded_at asc
            ) i
        ) t
    ), '[]'::jsonb)
  );
end;
$function$


-- arena_leave_queue
CREATE OR REPLACE FUNCTION public.arena_leave_queue()
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare
  v_user uuid := auth.uid();
  v_removed int;
begin
  if v_user is null then
    return jsonb_build_object('ok', false, 'error', 'UNAUTHENTICATED');
  end if;
  perform public._arena_claim_write();

  delete from public.arena_queue where user_id = v_user;
  get diagnostics v_removed = row_count;

  return jsonb_build_object('ok', true, 'leftQueue', v_removed > 0);
end;
$function$


-- arena_outcome
CREATE OR REPLACE FUNCTION public.arena_outcome(p_match_id uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare
  v_user uuid := auth.uid();
  v_m public.competitive_matches%rowtype;
begin
  if v_user is null then
    return jsonb_build_object('ok', false, 'error', 'UNAUTHENTICATED');
  end if;
  perform public._arena_claim_write();

  select * into v_m from public.competitive_matches where id = p_match_id;
  if v_m.id is null then
    return jsonb_build_object('ok', false, 'error', 'MATCH_NOT_FOUND');
  end if;
  if not (v_m.creator_id = v_user or v_m.opponent_id = v_user) then
    return jsonb_build_object('ok', false, 'error', 'NOT_YOUR_MATCH');
  end if;

  if v_m.status in ('waiting', 'ready', 'active')
     and v_m.starts_at is not null and now() > v_m.ends_at then
    return public._arena_resolve(p_match_id, 'time', null, v_user);
  end if;

  return jsonb_build_object(
    'ok', true, 'matchId', p_match_id, 'status', v_m.status,
    'outcome', v_m.outcome, 'abandonReason', v_m.abandon_reason,
    'remainingMs', case when v_m.starts_at is null then null
      else greatest(0, (extract(epoch from (v_m.ends_at - now())) * 1000)::bigint) end);
end;
$function$


-- arena_ready
CREATE OR REPLACE FUNCTION public.arena_ready(p_match_id uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare
  v_user uuid := auth.uid();
  v_m public.competitive_matches%rowtype;
  v_status text;
begin
  if v_user is null then
    return jsonb_build_object('ok', false, 'error', 'UNAUTHENTICATED');
  end if;
  perform public._arena_claim_write();

  select * into v_m from public.competitive_matches where id = p_match_id;
  if v_m.id is null then
    return jsonb_build_object('ok', false, 'error', 'MATCH_NOT_FOUND');
  end if;
  if not (v_m.creator_id = v_user or v_m.opponent_id = v_user) then
    return jsonb_build_object('ok', false, 'error', 'NOT_YOUR_MATCH');
  end if;
  if v_m.status not in ('waiting', 'ready') then
    return jsonb_build_object('ok', false, 'error', 'MATCH_NOT_WAITING',
                              'status', v_m.status);
  end if;

  update public.competitive_matches
     set creator_ready = (creator_id = v_user) or creator_ready,
         opponent_ready = (opponent_id = v_user) or opponent_ready,
         status = case
                    when (creator_ready or creator_id = v_user)
                     and (opponent_ready or opponent_id = v_user)
                    then 'ready' else status end,
         ready_at = case
                    when (creator_ready or creator_id = v_user)
                     and (opponent_ready or opponent_id = v_user)
                    then coalesce(ready_at, now()) else ready_at end
   where id = p_match_id
  returning status into v_status;

  perform public._arena_log(p_match_id, v_user, 'ready', jsonb_build_object('status', v_status));

  return jsonb_build_object('ok', true, 'matchId', p_match_id, 'status', v_status,
                            'canStart', v_status = 'ready');
end;
$function$


-- arena_roster
CREATE OR REPLACE FUNCTION public.arena_roster(p_stake integer DEFAULT 0, p_format text DEFAULT 'blitz'::text, p_query text DEFAULT NULL::text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare
  v_user uuid := auth.uid();
  v_window int;
  v_players jsonb;
  v_online int := 0;
  v_q text := nullif(btrim(coalesce(p_query, '')), '');
  v_filter boolean := v_q is not null and char_length(v_q) >= 2;
  v_limit int := case when v_filter then 25 else 30 end;
  v_stake_fixed int := coalesce(
    nullif(public._arena_rules() ->> 'stake_fixed', '')::int, 2);
  v_stake int := case
                   when coalesce(p_stake, 0) <= 0 then v_stake_fixed
                   else p_stake
                 end;
  v_min int := greatest(v_stake, 5);
  v_me public.profiles%rowtype;
  v_caller text;
begin
  if v_user is null then
    return jsonb_build_object('ok', false, 'error', 'UNAUTHENTICATED');
  end if;

  perform public._arena_touch_presence(v_user);

  v_window := coalesce((public._arena_rules() ->> 'presence_window_seconds')::int, 90);

  select * into v_me from public.profiles where id = v_user;
  v_caller := case
                when v_me.id is null then 'NO_PROFILE'
                when public._arena_in_active_match(v_user) is not null
                  then 'ALREADY_IN_MATCH'
                when coalesce(v_me.smart_coins, 0) < v_min
                  then 'INSUFFICIENT_SC'
                else null end;

  with rows as (
    select p.id,
           case
             when public._arena_pair_dueled(v_user, p.id)
               then public._person_name(p.id, 'real')
             else public._person_name(p.id, 'pseudonym')
           end as name,
           coalesce(ap.last_seen_at, p.last_active_date::timestamptz) as seen,
           coalesce(p.smart_coins, 0) as coins,
           (public._arena_in_active_match(p.id) is not null) as busy,
           case
             when coalesce(ap.last_seen_at, p.last_active_date::timestamptz)
                  >= now() - make_interval(secs => v_window)
             then 1 else 0
           end as seen_recently,
           exists (
             select 1 from public.arena_invites i
              where i.status = 'pending'
                and ((i.from_user = v_user and i.to_user = p.id)
                  or (i.to_user = v_user and i.from_user = p.id))
           ) as open_pair,
           public._blocked_between(v_user, p.id) as blocked
      from public.profiles p
      left join public.arena_presence ap on ap.user_id = p.id
     where p.id <> v_user
       and (
         not v_filter
         or p.identity_name ilike '%' || v_q || '%'
         or p.full_name ilike '%' || v_q || '%'
         or substr(md5(p.id::text), 1, 6) ilike '%' || v_q || '%'
       )
  ), shaped as (
    select r.id, r.name, r.seen, r.coins, r.busy, r.seen_recently,
           r.open_pair, r.blocked,
           case
             when r.busy then 'in_match'
             when r.seen_recently = 1 then 'available'
             else 'offline'
           end as status
      from rows r
  )
  select
    coalesce(jsonb_agg(obj), '[]'::jsonb),
    count(*) filter (where status <> 'offline')
    into v_players, v_online
  from (
    select case status when 'available' then 0 when 'in_match' then 1 else 2 end as rank,
           seen,
           status,
           jsonb_build_object(
             'userId', id,
             'name', name,
             'status', status,
             'lastSeenAt', seen,
             -- Eligibility is about the duel, not activation and not the dot.
             'canChallenge', (coins >= v_min
                              and not busy
                              and not open_pair
                              and not blocked),
             'inMatch', busy,
             'openInvite', open_pair,
             'reason', case
                         when blocked then 'BLOCKED'
                         when busy then 'OPPONENT_BUSY'
                         when coins < v_min then 'OPPONENT_INSUFFICIENT_SC'
                         when open_pair then 'INVITE_ALREADY_OPEN'
                         else null end,
             'stake', v_stake,
             'isBot', false) as obj
      from shaped
     order by case status when 'available' then 0 when 'in_match' then 1 else 2 end,
              seen desc nulls last
     limit v_limit
  ) top;

  return jsonb_build_object('ok', true, 'stake', v_stake, 'format', 'blitz',
                            'minCoins', v_min,
                            'online', v_online, 'windowSeconds', v_window,
                            'query', v_q,
                            'searching', v_filter,
                            'callerBlocked', v_caller,
                            'callerReason', v_caller,
                            'players', v_players);
end;
$function$


-- arena_settle
CREATE OR REPLACE FUNCTION public.arena_settle(p_match_id uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare
  v_user uuid := auth.uid();
  v_m public.competitive_matches%rowtype;
begin
  if v_user is null then
    return jsonb_build_object('ok', false, 'error', 'UNAUTHENTICATED');
  end if;
  perform public._arena_claim_write();

  select * into v_m from public.competitive_matches where id = p_match_id;
  if v_m.id is null then
    return jsonb_build_object('ok', false, 'error', 'MATCH_NOT_FOUND');
  end if;
  if not (v_m.creator_id = v_user or v_m.opponent_id = v_user) then
    return jsonb_build_object('ok', false, 'error', 'NOT_YOUR_MATCH');
  end if;

  perform public._arena_sweep();
  return public._arena_resolve(p_match_id, 'time', null, v_user);
end;
$function$


-- arena_start
CREATE OR REPLACE FUNCTION public.arena_start(p_match_id uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare
  v_user uuid := auth.uid();
  v_m public.competitive_matches%rowtype;
  v_starts timestamptz;
  v_ends timestamptz;
begin
  if v_user is null then
    return jsonb_build_object('ok', false, 'error', 'UNAUTHENTICATED');
  end if;
  perform public._arena_claim_write();

  select * into v_m from public.competitive_matches where id = p_match_id;
  if v_m.id is null then
    return jsonb_build_object('ok', false, 'error', 'MATCH_NOT_FOUND');
  end if;
  if not (v_m.creator_id = v_user or v_m.opponent_id = v_user) then
    return jsonb_build_object('ok', false, 'error', 'NOT_YOUR_MATCH');
  end if;
  if v_m.starts_at is not null then
    return jsonb_build_object('ok', true, 'replay', true, 'matchId', p_match_id,
                              'startsAt', v_m.starts_at, 'endsAt', v_m.ends_at);
  end if;
  -- The handshake is the whole point: nobody's stake is at risk until both
  -- sides have explicitly confirmed.
  if v_m.status <> 'ready'
     or not (v_m.creator_ready and (v_m.opponent_ready or v_m.opponent_bot is not null)) then
    return jsonb_build_object('ok', false, 'error', 'OPPONENT_NOT_READY',
                              'status', v_m.status,
                              'creatorReady', v_m.creator_ready,
                              'opponentReady', v_m.opponent_ready);
  end if;

  update public.competitive_matches
     set status = 'active',
         starts_at = now(),
         ends_at = now() + make_interval(secs => coalesce(duration_seconds, 90)),
         last_seen_creator_at = now(),
         last_seen_opponent_at = now()
   where id = p_match_id
  returning starts_at, ends_at into v_starts, v_ends;

  perform public._arena_log(p_match_id, v_user, 'started', jsonb_build_object(
    'startsAt', v_starts, 'endsAt', v_ends));

  return jsonb_build_object('ok', true, 'matchId', p_match_id,
                            'startsAt', v_starts, 'endsAt', v_ends);
end;
$function$


-- arena_state
CREATE OR REPLACE FUNCTION public.arena_state(p_match_id uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare
  v_user uuid := auth.uid();
  v_m public.competitive_matches%rowtype;
  v_rules jsonb;
  v_questions jsonb;
  v_review jsonb;
  v_bot_id uuid;
  v_my_answers jsonb;
  v_opp_live uuid;
  v_opp_score jsonb;
  v_opp_answers jsonb;
  v_remaining bigint;
  v_flow jsonb;
  v_elapsed_ms bigint := 0;
  v_flow_on bigint := 0;
begin
  if v_user is null then
    return jsonb_build_object('ok', false, 'error', 'UNAUTHENTICATED');
  end if;
  perform public._arena_claim_write();
  perform public._arena_sweep();
  perform public._arena_touch_presence(v_user);

  select * into v_m from public.competitive_matches where id = p_match_id;
  if v_m.id is null then
    return jsonb_build_object('ok', false, 'error', 'MATCH_NOT_FOUND');
  end if;
  if not (v_m.creator_id = v_user or v_m.opponent_id = v_user) then
    return jsonb_build_object('ok', false, 'error', 'NOT_YOUR_MATCH');
  end if;

  v_rules := public._arena_rules();
  v_questions := public._cm_serve_questions(v_m.question_ids);
  if v_questions is null then
    return jsonb_build_object('ok', false, 'error', 'MATCH_TAMPERED');
  end if;

  v_bot_id := case when v_m.opponent_bot is not null
                   then public._arena_bot_id(v_m.opponent_bot) else null end;
  v_opp_live := case when v_m.creator_id = v_user then v_m.opponent_id
                     else v_m.creator_id end;

  v_my_answers := (
    select coalesce(jsonb_agg(
      jsonb_build_object('index', a.question_index, 'selected', a.selected_answer,
                         'isCorrect', a.is_correct, 'multiplier', a.multiplier,
                         'points', a.points, 'skipped', a.skipped)
      order by a.question_index), '[]'::jsonb)
    from public.competitive_match_answers a
    where a.match_id = p_match_id and a.player_id = v_user
  );

  v_opp_answers := (
    select coalesce(jsonb_agg(
      jsonb_build_object('index', a.question_index, 'selected', a.selected_answer,
                         'isCorrect', a.is_correct, 'multiplier', a.multiplier,
                         'points', a.points, 'skipped', a.skipped)
      order by a.question_index), '[]'::jsonb)
    from public.competitive_match_answers a
    where a.match_id = p_match_id
      and a.player_id = coalesce(v_opp_live, v_bot_id)
  );

  v_opp_score := public._arena_score(p_match_id, coalesce(v_opp_live, v_bot_id));

  v_remaining := case when v_m.starts_at is null then null
    else greatest(0, (extract(epoch from (v_m.ends_at - now())) * 1000)::bigint) end;

  -- Flow: the caller's own rhythm only. Elapsed uses extract(epoch), never a
  -- raw interval cast (v101 42846).
  v_flow := public._arena_flow_state(v_m.flow_events, v_user);
  if v_m.starts_at is not null and v_m.ends_at is not null then
    v_elapsed_ms := greatest(
      0,
      least(
        ((extract(epoch from (now() - v_m.starts_at))) * 1000)::bigint,
        greatest(0, (extract(epoch from (v_m.ends_at - v_m.starts_at)) * 1000)::bigint)
      )
    );
  end if;
  v_flow_on := public._arena_flow_ms(v_m.flow_events, v_user, v_elapsed_ms);

  v_review := public._arena_review(p_match_id, v_user);

  return jsonb_build_object(
    'ok', true, 'matchId', v_m.id, 'status', v_m.status,
    'mode', v_m.match_type, 'format', 'blitz',
    'stake', coalesce(v_m.stake, 0),
    'practice', (coalesce(v_m.stake, 0) = 0),
    'framework', 'NMCN', 'questionCount', v_m.question_count,
    'opponentBot', v_m.opponent_bot,
    'opponentName', public._arena_name(v_m, v_opp_live),
    'opponentIsBot', (v_m.opponent_bot is not null),
    'escrowed', coalesce(v_m.escrow_amount, 0),
    'balance', (select smart_coins from public.profiles where id = v_user),
    'creatorReady', v_m.creator_ready, 'opponentReady', v_m.opponent_ready,
    'startsAt', v_m.starts_at, 'endsAt', v_m.ends_at,
    'remainingMs', v_remaining,
    'graceSeconds', coalesce((v_rules ->> 'grace_seconds')::int, 15),
    'opponentDisconnected', (v_m.opponent_id is not null
      and v_m.disconnected_opponent_at is not null),
    'canCancel', (v_m.creator_id = v_user and v_m.starts_at is null),
    'canForfeit', (v_m.status in ('ready', 'active')),
    'myScore', public._arena_score(p_match_id, v_user),
    'opponentScore', v_opp_score,
    'flowActive', coalesce((v_flow->>'active')::boolean, false),
    'pace', coalesce((v_flow->>'pace')::integer, 6),
    'flowOnMs', coalesce(v_flow_on, 0),
    'myAnswers', v_my_answers,
    'opponentAnswers', v_opp_answers,
    'questions', v_questions,
    'review', v_review,
    'outcome', v_m.outcome,
    'abandonReason', v_m.abandon_reason);
end;
$function$


-- blitz_duel_answer
CREATE OR REPLACE FUNCTION public.blitz_duel_answer(p_user_id uuid, p_match_id uuid, p_question_index integer, p_selected text, p_client_request_id uuid DEFAULT NULL::uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
declare
  cfg jsonb;
  m public.blitz_duels%rowtype;
  v_elapsed bigint;
  v_match_ms bigint;
  v_key text;
  v_sel text;
  v_correct boolean;
  v_points integer;
  v_entry jsonb;
  v_prev jsonb := null;
  v_rl jsonb;
  v_qid text;
  v_new_correct integer;
  v_new_wrong integer;
  v_action jsonb;
begin
  if p_user_id is null then
    return jsonb_build_object('ok', false, 'error', 'UNAUTHENTICATED');
  end if;

  select * into m
  from public.blitz_duels
  where id = p_match_id and user_id = p_user_id
  for update;

  if not found then
    return jsonb_build_object('ok', false, 'error', 'MATCH_NOT_FOUND');
  end if;

  if m.status <> 'active' then
    return jsonb_build_object(
           'ok', false, 'error', 'MATCH_CLOSED', 'action', null
         )
         || jsonb_build_object('settlement', m.settlement);
  end if;

  -- The whistle is absolute: an answer that arrives after ends_at settles the
  -- match rather than counting.
  if now() >= m.ends_at then
    return public._blitz_ended(m.id);
  end if;

  -- Idempotency BEFORE the rate limiter: a retried request must not burn a
  -- slot on a question that was already graded.
  if p_client_request_id is not null then
    select e into v_prev
    from jsonb_array_elements(m.answers) e
    where e->>'rid' = p_client_request_id::text;

    if found then
      v_action := jsonb_build_object(
        'correct', coalesce((v_prev->>'correct')::boolean, false),
        'points', coalesce((v_prev->>'pts')::integer, 0),
        'index', coalesce((v_prev->>'q')::integer, p_question_index),
        'next_index', m.current_index,
        'finished', m.current_index >= m.question_count,
        'skipped', coalesce((v_prev->>'skipped')::boolean, false)
      );
      return jsonb_build_object('ok', true, 'replay', true, 'action', v_action)
             || jsonb_build_object('balance_after', null)
             || public._blitz_state(m.id);
    end if;
  end if;

  cfg := public._blitz_config();
  v_rl := public._blitz_rate_check(
    p_user_id, 'answer', (cfg->>'rate_answer_per_min')::integer, 60
  );
  if coalesce((v_rl->>'ok')::boolean, false) = false then
    return v_rl;
  end if;

  if p_question_index is null
     or p_question_index < 0
     or p_question_index >= m.question_count then
    return jsonb_build_object('ok', false, 'error', 'INVALID_QUESTION_INDEX');
  end if;

  if p_question_index <> m.current_index then
    return jsonb_build_object(
      'ok', false, 'error', 'QUESTION_NOT_CURRENT', 'index', m.current_index
    );
  end if;

  v_sel := upper(trim(coalesce(p_selected, '')));
  if v_sel not in ('A', 'B', 'C', 'D') then
    return jsonb_build_object('ok', false, 'error', 'INVALID_SELECTION');
  end if;

  v_qid := m.question_ids[p_question_index + 1];
  select correct_answer into v_key
  from public.blitz_duel_questions where id = v_qid;

  if v_key is null then
    return jsonb_build_object('ok', false, 'error', 'QUESTION_NOT_FOUND');
  end if;

  v_correct := (v_sel = upper(v_key));
  v_points := case when v_correct then 1 else 0 end;

  v_match_ms := (extract(epoch from (m.ends_at - m.starts_at)) * 1000)::bigint;
  v_elapsed := greatest(
    0,
    least(((extract(epoch from (now() - m.starts_at))) * 1000)::bigint, v_match_ms)
  );

  v_entry := jsonb_build_object(
    'q', p_question_index,
    'sel', v_sel,
    'correct', v_correct,
    'pts', v_points,
    'at', v_elapsed
  );
  if p_client_request_id is not null then
    v_entry := v_entry || jsonb_build_object('rid', p_client_request_id::text);
  end if;

  v_new_correct := m.correct_count + case when v_correct then 1 else 0 end;
  v_new_wrong := m.wrong_count + case when v_correct then 0 else 1 end;

  update public.blitz_duels
  set answers = m.answers || jsonb_build_array(v_entry),
      current_index = m.current_index + 1,
      score = m.score + v_points,
      correct_count = v_new_correct,
      wrong_count = v_new_wrong
  where id = m.id;

  v_action := jsonb_build_object(
    'correct', v_correct,
    'points', v_points,
    'index', p_question_index,
    'next_index', m.current_index + 1,
    'finished', (m.current_index + 1) >= m.question_count,
    'skipped', false
  );

  return jsonb_build_object('ok', true, 'replay', false, 'action', v_action)
         || public._blitz_state(m.id);
end;
$function$


-- blitz_duel_create
CREATE OR REPLACE FUNCTION public.blitz_duel_create(p_user_id uuid, p_pace integer DEFAULT NULL::integer)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
declare
  cfg jsonb;
  v_pace integer;
  v_count integer;
  v_stake integer;
  v_payout integer;
  v_match_seconds integer;
  v_min integer;
  v_max integer;
  v_def integer;
  v_rl jsonb;
  v_bank integer;
  v_ids text[];
  v_answers jsonb := '[]'::jsonb;
  v_flows jsonb := '[]'::jsonb;
  v_plan jsonb;
  v_t bigint := 0;
  v_on boolean := false;
  v_acc double precision;
  v_min_ms bigint;
  v_max_ms bigint;
  v_i integer;
  v_existing public.blitz_duels%rowtype;
  v_new public.blitz_duels%rowtype;
  v_charge jsonb;
begin
  if p_user_id is null then
    return jsonb_build_object('ok', false, 'error', 'UNAUTHENTICATED');
  end if;

  cfg := public._blitz_config();
  v_min := (cfg->>'min_pace')::integer;
  v_max := (cfg->>'max_pace')::integer;
  v_def := (cfg->>'default_pace')::integer;
  v_pace := coalesce(p_pace, v_def);

  if v_pace is null or v_pace < v_min or v_pace > v_max then
    return jsonb_build_object(
      'ok', false, 'error', 'INVALID_PACE',
      'min', v_min, 'max', v_max, 'default', v_def
    );
  end if;

  v_count := (cfg->>'question_count')::integer;
  v_stake := (cfg->>'stake_sc')::integer;
  v_payout := (cfg->>'win_payout_sc')::integer;
  v_match_seconds := (cfg->>'match_seconds')::integer;

  -- Reusing a live match is a replay, never a second stake.
  select * into v_existing
  from public.blitz_duels
  where user_id = p_user_id and status = 'active';

  if found then
    if now() < v_existing.ends_at then
      return jsonb_build_object('ok', true, 'replay', true, 'action', null)
             || public._blitz_state(v_existing.id);
    end if;
    -- Clock already ran out: settle it first, then start a fresh one.
    v_rl := public._blitz_settle_core(v_existing.id);
    if coalesce((v_rl->>'ok')::boolean, false) = false then
      return jsonb_build_object(
        'ok', false, 'error', 'SETTLEMENT_FAILED', 'detail', v_rl->'error'
      );
    end if;
  end if;

  v_rl := public._blitz_rate_check(
    p_user_id, 'create', (cfg->>'rate_create_per_min')::integer, 60
  );
  if coalesce((v_rl->>'ok')::boolean, false) = false then
    return v_rl;
  end if;

  select count(*) into v_bank from public.blitz_duel_questions;
  if v_bank < v_count then
    return jsonb_build_object(
      'ok', false, 'error', 'INSUFFICIENT_QUESTIONS',
      'available', v_bank, 'required', v_count
    );
  end if;

  -- A uniform random subset; the row_number preserves the shuffle order.
  select coalesce(array_agg(id order by rn), '{}'::text[])
  into v_ids
  from (
    select id, row_number() over () as rn
    from (
      select id from public.blitz_duel_questions order by random() limit v_count
    ) shuffled
  ) ordered;

  -- Scholar bot: a cumulative answer schedule, one correctness roll per
  -- question, and Flow toggling on its own 8-16s rhythm.
  v_acc := coalesce((cfg->>'bot_accuracy')::double precision, 0.70);
  v_min_ms := (cfg->>'bot_min_interval_ms')::bigint;
  v_max_ms := (cfg->>'bot_max_interval_ms')::bigint;

  for v_i in 0 .. v_count - 1 loop
    v_t := v_t + v_min_ms
           + floor(random() * (v_max_ms - v_min_ms + 1))::bigint;
    v_answers := v_answers || jsonb_build_array(
      jsonb_build_object(
        'q', v_i, 'at', v_t, 'correct', (random() < v_acc)
      )
    );
  end loop;

  v_t := 0;
  v_min_ms := (cfg->>'bot_flow_min_ms')::bigint;
  v_max_ms := (cfg->>'bot_flow_max_ms')::bigint;
  loop
    v_t := v_t + v_min_ms
           + floor(random() * (v_max_ms - v_min_ms + 1))::bigint;
    exit when v_t >= (v_match_seconds * 1000)::bigint;
    v_on := not v_on;
    v_flows := v_flows || jsonb_build_array(
      jsonb_build_object('at', v_t, 'active', v_on)
    );
  end loop;

  v_plan := jsonb_build_object('answers', v_answers, 'flow', v_flows);

  begin
    insert into public.blitz_duels
      (user_id, status, pace_seconds, stake_sc, payout_sc,
       question_ids, question_count, current_index,
       answers, score, correct_count, wrong_count, skip_count,
       flow_events, flow_active, bot_plan, starts_at, ends_at)
    values
      (p_user_id, 'active', v_pace, v_stake, v_payout,
       v_ids, v_count, 0,
       '[]'::jsonb, 0, 0, 0, 0,
       '[]'::jsonb, false, v_plan,
       now(), now() + make_interval(secs => v_match_seconds))
    returning * into v_new;
  exception when unique_violation then
    -- The only 23505 this table can raise is the partial unique index on an
    -- ACTIVE match per user (the PK is a fresh uuid, the FK is 23503). A
    -- racing second create therefore means "someone already holds the match".
    select * into v_existing
    from public.blitz_duels
    where user_id = p_user_id and status = 'active';
    if found then
      return jsonb_build_object('ok', true, 'replay', true, 'action', null)
             || public._blitz_state(v_existing.id);
    end if;
    raise;
  end;

  -- Stake AFTER the row exists so an overdraft can be refused without ever
  -- leaving a charged match behind.
  v_charge := public._sc_apply(
    p_user_id, -v_stake, 'duel_stake', 'blitz_duel', 'spend',
    'blitz_duel', v_new.id::text,
    jsonb_build_object('match_id', v_new.id, 'pace', v_pace),
    (md5('blitz:' || v_new.id::text || ':stake'))::uuid
  );

  if coalesce((v_charge->>'ok')::boolean, false) = false then
    delete from public.blitz_duels where id = v_new.id;
    if (v_charge->>'error') = 'INSUFFICIENT_FUNDS' then
      return jsonb_build_object(
        'ok', false, 'error', 'INSUFFICIENT_FUNDS', 'required', v_stake
      );
    end if;
    return jsonb_build_object('ok', false, 'error', 'STAKE_FAILED');
  end if;

  return jsonb_build_object('ok', true, 'replay', false, 'action', null)
         || jsonb_build_object('balance_after', v_charge->'balanceAfter')
         || public._blitz_state(v_new.id);
end;
$function$


-- blitz_duel_flow
CREATE OR REPLACE FUNCTION public.blitz_duel_flow(p_user_id uuid, p_match_id uuid, p_active boolean, p_client_request_id uuid DEFAULT NULL::uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
declare
  cfg jsonb;
  m public.blitz_duels%rowtype;
  v_elapsed bigint;
  v_match_ms bigint;
  v_event jsonb;
  v_seen boolean := false;
  v_rl jsonb;
begin
  if p_user_id is null then
    return jsonb_build_object('ok', false, 'error', 'UNAUTHENTICATED');
  end if;

  if p_active is null then
    return jsonb_build_object('ok', false, 'error', 'INVALID_SELECTION');
  end if;

  select * into m
  from public.blitz_duels
  where id = p_match_id and user_id = p_user_id
  for update;

  if not found then
    return jsonb_build_object('ok', false, 'error', 'MATCH_NOT_FOUND');
  end if;

  if m.status <> 'active' then
    return jsonb_build_object(
           'ok', false, 'error', 'MATCH_CLOSED', 'action', null
         )
         || jsonb_build_object('settlement', m.settlement);
  end if;

  if now() >= m.ends_at then
    return public._blitz_ended(m.id);
  end if;

  -- A replayed toggle must not count against the limit.
  if p_client_request_id is not null then
    select exists(
      select 1 from jsonb_array_elements(m.flow_events) e
      where e->>'rid' = p_client_request_id::text
    ) into v_seen;
    if v_seen then
      return jsonb_build_object('ok', true, 'replay', true, 'action', null)
             || public._blitz_state(m.id);
    end if;
  end if;

  -- No cooldown by design: the flow window is a rhythm, not a resource.
  if p_active <> m.flow_active then
    cfg := public._blitz_config();
    v_rl := public._blitz_rate_check(
      p_user_id, 'flow', (cfg->>'rate_flow_per_min')::integer, 60
    );
    if coalesce((v_rl->>'ok')::boolean, false) = false then
      return v_rl;
    end if;
  end if;

  if p_active = m.flow_active then
    return jsonb_build_object(
      'ok', true, 'replay', false, 'action',
      jsonb_build_object('flow_active', m.flow_active, 'changed', false)
    ) || public._blitz_state(m.id);
  end if;

  v_match_ms := (extract(epoch from (m.ends_at - m.starts_at)) * 1000)::bigint;
  v_elapsed := greatest(
    0,
    least(((extract(epoch from (now() - m.starts_at))) * 1000)::bigint, v_match_ms)
  );

  v_event := jsonb_build_object('at', v_elapsed, 'active', p_active);
  if p_client_request_id is not null then
    v_event := v_event || jsonb_build_object('rid', p_client_request_id::text);
  end if;

  update public.blitz_duels
  set flow_events = m.flow_events || jsonb_build_array(v_event),
      flow_active = p_active
  where id = m.id;

  return jsonb_build_object(
    'ok', true, 'replay', false, 'action',
    jsonb_build_object('flow_active', p_active, 'changed', true)
  ) || public._blitz_state(m.id);
end;
$function$


-- blitz_duel_rematch
CREATE OR REPLACE FUNCTION public.blitz_duel_rematch(p_user_id uuid, p_pace integer DEFAULT NULL::integer)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
begin
  return public.blitz_duel_create(p_user_id, p_pace);
end;
$function$


-- blitz_duel_settle
CREATE OR REPLACE FUNCTION public.blitz_duel_settle(p_user_id uuid, p_match_id uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
declare
  m public.blitz_duels%rowtype;
  v_settle jsonb;
begin
  if p_user_id is null then
    return jsonb_build_object('ok', false, 'error', 'UNAUTHENTICATED');
  end if;

  select * into m
  from public.blitz_duels
  where id = p_match_id and user_id = p_user_id;

  if not found then
    return jsonb_build_object('ok', false, 'error', 'MATCH_NOT_FOUND');
  end if;

  v_settle := public._blitz_settle_core(m.id);
  if coalesce((v_settle->>'ok')::boolean, false) = false then
    return v_settle;
  end if;

  return jsonb_build_object(
    'ok', true,
    'replay', coalesce((v_settle->>'replay')::boolean, false),
    'action', null
  ) || public._blitz_state(m.id);
end;
$function$


-- blitz_duel_skip
CREATE OR REPLACE FUNCTION public.blitz_duel_skip(p_user_id uuid, p_match_id uuid, p_question_index integer, p_client_request_id uuid DEFAULT NULL::uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
declare
  cfg jsonb;
  m public.blitz_duels%rowtype;
  v_elapsed bigint;
  v_match_ms bigint;
  v_entry jsonb;
  v_prev jsonb := null;
  v_rl jsonb;
  v_action jsonb;
begin
  if p_user_id is null then
    return jsonb_build_object('ok', false, 'error', 'UNAUTHENTICATED');
  end if;

  select * into m
  from public.blitz_duels
  where id = p_match_id and user_id = p_user_id
  for update;

  if not found then
    return jsonb_build_object('ok', false, 'error', 'MATCH_NOT_FOUND');
  end if;

  if m.status <> 'active' then
    return jsonb_build_object(
           'ok', false, 'error', 'MATCH_CLOSED', 'action', null
         )
         || jsonb_build_object('settlement', m.settlement);
  end if;

  if now() >= m.ends_at then
    return public._blitz_ended(m.id);
  end if;

  if p_client_request_id is not null then
    select e into v_prev
    from jsonb_array_elements(m.answers) e
    where e->>'rid' = p_client_request_id::text;

    if found then
      v_action := jsonb_build_object(
        'correct', false,
        'points', 0,
        'index', coalesce((v_prev->>'q')::integer, p_question_index),
        'next_index', m.current_index,
        'finished', m.current_index >= m.question_count,
        'skipped', true
      );
      return jsonb_build_object('ok', true, 'replay', true, 'action', v_action)
             || public._blitz_state(m.id);
    end if;
  end if;

  cfg := public._blitz_config();
  v_rl := public._blitz_rate_check(
    p_user_id, 'skip', (cfg->>'rate_skip_per_min')::integer, 60
  );
  if coalesce((v_rl->>'ok')::boolean, false) = false then
    return v_rl;
  end if;

  if p_question_index is null
     or p_question_index < 0
     or p_question_index >= m.question_count then
    return jsonb_build_object('ok', false, 'error', 'INVALID_QUESTION_INDEX');
  end if;

  if p_question_index <> m.current_index then
    return jsonb_build_object(
      'ok', false, 'error', 'QUESTION_NOT_CURRENT', 'index', m.current_index
    );
  end if;

  v_match_ms := (extract(epoch from (m.ends_at - m.starts_at)) * 1000)::bigint;
  v_elapsed := greatest(
    0,
    least(((extract(epoch from (now() - m.starts_at))) * 1000)::bigint, v_match_ms)
  );

  v_entry := jsonb_build_object(
    'q', p_question_index,
    'sel', null,
    'correct', false,
    'pts', 0,
    'skipped', true,
    'at', v_elapsed
  );
  if p_client_request_id is not null then
    v_entry := v_entry || jsonb_build_object('rid', p_client_request_id::text);
  end if;

  update public.blitz_duels
  set answers = m.answers || jsonb_build_array(v_entry),
      current_index = m.current_index + 1,
      skip_count = m.skip_count + 1
  where id = m.id;

  v_action := jsonb_build_object(
    'correct', false,
    'points', 0,
    'index', p_question_index,
    'next_index', m.current_index + 1,
    'finished', (m.current_index + 1) >= m.question_count,
    'skipped', true
  );

  return jsonb_build_object('ok', true, 'replay', false, 'action', v_action)
         || public._blitz_state(m.id);
end;
$function$


-- blitz_duel_state
CREATE OR REPLACE FUNCTION public.blitz_duel_state(p_user_id uuid, p_match_id uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
declare
  m public.blitz_duels%rowtype;
  v_settle jsonb;
begin
  if p_user_id is null then
    return jsonb_build_object('ok', false, 'error', 'UNAUTHENTICATED');
  end if;

  select * into m
  from public.blitz_duels
  where id = p_match_id and user_id = p_user_id;

  if not found then
    -- Never confirm that a match id exists when it is not the caller's.
    return jsonb_build_object('ok', false, 'error', 'MATCH_NOT_FOUND');
  end if;

  -- A reconnect past the whistle settles here, so results never depend on the
  -- tab that happened to be open at ends_at.
  if m.status = 'active' and now() >= m.ends_at then
    v_settle := public._blitz_settle_core(m.id);
    if coalesce((v_settle->>'ok')::boolean, false) = false then
      return v_settle;
    end if;
  end if;

  return public._blitz_state(m.id);
end;
$function$


-- bump_group_quiz_streak
CREATE OR REPLACE FUNCTION public.bump_group_quiz_streak(p_group_id bigint, p_user_id uuid)
 RETURNS integer
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare
  v_last date;
  v_today date := current_date;
  v_yesterday date := current_date - 1;
  v_new integer;
  v_exists boolean;
begin
  select exists (
    select 1 from public.study_group_members
    where group_id = p_group_id and user_id = p_user_id
  ) into v_exists;

  if not v_exists then
    return null;
  end if;

  select group_quiz_last_date into v_last
  from public.study_group_members
  where group_id = p_group_id and user_id = p_user_id;

  if v_last is null then
    v_new := 1;
  elsif v_last = v_today then
    v_new := null; -- already advanced today for this group
  elsif v_last = v_yesterday then
    v_new := 1 + coalesce((select group_quiz_streak from public.study_group_members where group_id = p_group_id and user_id = p_user_id), 0);
  else
    v_new := 1; -- missed a day -> reset
  end if;

  if v_new is not null then
    update public.study_group_members
    set group_quiz_streak = v_new,
        group_quiz_last_date = v_today,
        group_quiz_last_activity = now()
    where group_id = p_group_id and user_id = p_user_id;
  end if;

  return v_new;
end;
$function$


-- can_access_flashcards
CREATE OR REPLACE FUNCTION public.can_access_flashcards()
 RETURNS boolean
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  select coalesce(
    (select flashcard_access from public.profiles where id = auth.uid()), false)
$function$


-- cast_campaign_vote
CREATE OR REPLACE FUNCTION public.cast_campaign_vote(p_campaign bigint, p_candidate bigint, p_request uuid DEFAULT NULL::uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare
  v_user     uuid := auth.uid();
  v_campaign public.voting_campaigns;
  v_cand     public.voting_candidates;
  v_request  uuid;
  v_inserted integer;
  v_already  boolean := false;
  v_total    integer;
  v_turnout  integer;
begin
  if v_user is null then
    raise exception 'AUTH_REQUIRED' using errcode = '28000';
  end if;

  select * into v_campaign from public.voting_campaigns where id = p_campaign;
  if v_campaign.id is null then
    raise exception 'CAMPAIGN_NOT_FOUND' using errcode = 'P0002';
  end if;

  -- Server-side status + window. A client cannot vote early, late, or into a
  -- closed campaign by editing the request.
  if v_campaign.status = 'ended' or now() >= v_campaign.ends_at then
    raise exception 'CAMPAIGN_ENDED' using errcode = '22023';
  end if;
  if v_campaign.status = 'upcoming' or now() < v_campaign.starts_at then
    raise exception 'CAMPAIGN_NOT_STARTED' using errcode = '22023';
  end if;

  select * into v_cand from public.voting_candidates
   where id = p_candidate and campaign_id = p_campaign;
  if v_cand.id is null then
    raise exception 'INVALID_CANDIDATE' using errcode = '22023';
  end if;

  v_request := coalesce(p_request, gen_random_uuid());

  -- Replay of the SAME request id: return the authoritative total, change
  -- nothing. This is what makes a double-tap or a retried POST safe.
  if exists (select 1 from public.campaign_votes where client_request_id = v_request) then
    v_already := true;
  else
    begin
      insert into public.campaign_votes (campaign_id, candidate_id, user_id, client_request_id)
      values (p_campaign, p_candidate, v_user, v_request);
      v_inserted := 1;
    exception
      when unique_violation then
        -- One vote per user per campaign (the default rule). Re-voting is a
        -- refusal, not a silent overwrite of somebody's earlier choice.
        v_already := true;
        v_inserted := 0;
    end;
  end if;

  if v_inserted = 1 then
    insert into public.campaign_totals (candidate_id, campaign_id, votes)
    values (v_cand.id, p_campaign, 1)
    on conflict (candidate_id) do update
      set votes      = public.campaign_totals.votes + 1,
          updated_at = now();
  end if;

  select votes into v_total from public.campaign_totals where candidate_id = v_cand.id;
  select count(*) into v_turnout from public.campaign_votes where campaign_id = p_campaign;

  return jsonb_build_object(
    'ok', true,
    'already_voted', v_already,
    'candidate_id',  v_cand.id,
    'votes',         coalesce(v_total, 0),
    'turnout',       v_turnout,
    'results_public', v_campaign.results_public or v_campaign.status = 'ended'
  );
end;
$function$


-- cast_service_rating
CREATE OR REPLACE FUNCTION public.cast_service_rating(p_category text, p_rating integer, p_options text[] DEFAULT '{}'::text[], p_comment text DEFAULT ''::text, p_request uuid DEFAULT NULL::uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare
  v_user uuid := auth.uid();
  v_cat  text;
  v_rat  integer;
  v_opts text[];
  v_comment text;
  v_replay boolean := false;
  v_stats public.service_rating_stats;
begin
  if v_user is null then
    raise exception 'AUTH_REQUIRED' using errcode = '28000';
  end if;

  v_cat := lower(trim(coalesce(p_category, '')));
  if v_cat not in ('quiz','marketplace','arena','community','overall') then
    raise exception 'INVALID_CATEGORY' using errcode = '22023';
  end if;

  v_rat := coalesce(p_rating, 0);
  if v_rat < 1 or v_rat > 5 then
    raise exception 'INVALID_RATING' using errcode = '22023';
  end if;

  -- Only the structured option keys this product defines. Anything else is
  -- dropped rather than stored, so the vocabulary cannot drift client-side.
  v_opts := coalesce(
    (
      select array_agg(o order by array_position(
        array['fast','clear','helpful','reliable','fair','safe',
              'would_recommend','needs_work','confusing','slow'], o))
      from (
        select unnest(coalesce(p_options, '{}'::text[])) as o
      ) s
      where o in ('fast','clear','helpful','reliable','fair','safe',
                  'would_recommend','needs_work','confusing','slow')
    ),
    '{}'::text[]
  );

  v_comment := left(coalesce(p_comment, ''), 500);

  -- ONE REVIEW PER SERVICE, per account. Every one of the five categories is
  -- write-once. The UNIQUE (user_id, category) constraint alone cannot express
  -- this: on its own it only stops duplicate ROWS, and the upsert below would
  -- happily overwrite an existing rating, which is exactly the re-roll this has
  -- to refuse. An account that can edit its score of a service can keep editing
  -- it until it likes the number it landed on, so the aggregate stops meaning
  -- anything.
  --
  -- An IDENTICAL re-submission is the one exception. A double-tapped Save, a
  -- retried request after a dropped connection, or a replayed idempotency key
  -- all look like a second attempt but carry no new opinion, so they are
  -- accepted as a no-op replay instead of an error. Anything that CHANGES the
  -- stored rating is refused.
  if exists (
    select 1 from public.service_ratings
    where user_id = v_user and category = v_cat
  ) then
    if not exists (
      select 1 from public.service_ratings
      where user_id = v_user
        and category = v_cat
        and rating  = v_rat
        and comment is not distinct from v_comment
        and options = v_opts
    ) then
      raise exception 'ALREADY_RATED' using errcode = '22023';
    end if;

    -- Identical replay: fall through to the aggregate recompute so the caller
    -- still gets fresh stats, but do NOT rewrite the row (which would move
    -- updated_at and imply an edit that never happened).
    v_replay := true;
  else
    insert into public.service_ratings (user_id, category, rating, options, comment)
    values (v_user, v_cat, v_rat, v_opts, v_comment)
    on conflict (user_id, category) do update
      set rating     = excluded.rating,
          options    = excluded.options,
          comment    = excluded.comment,
          updated_at = now();
  end if;

  -- Recompute the aggregate from the base rows in the same transaction, so the
  -- chart can never disagree with what was actually stored.
  insert into public.service_rating_stats
    (category, rating_count, rating_sum, r1, r2, r3, r4, r5, avg_rating, updated_at)
  select v_cat,
         count(*),
         coalesce(sum(rating),0),
         count(*) filter (where rating = 1),
         count(*) filter (where rating = 2),
         count(*) filter (where rating = 3),
         count(*) filter (where rating = 4),
         count(*) filter (where rating = 5),
         coalesce(round(avg(rating)::numeric,2),0), now()
  from public.service_ratings where category = v_cat
  on conflict (category) do update
    set rating_count = excluded.rating_count,
        rating_sum   = excluded.rating_sum,
        r1 = excluded.r1, r2 = excluded.r2, r3 = excluded.r3,
        r4 = excluded.r4, r5 = excluded.r5,
        avg_rating   = excluded.avg_rating,
        updated_at   = now()
  returning * into v_stats;

  return jsonb_build_object(
    'ok', true,
    'category', v_cat,
    'rating', v_rat,
    -- true when this call carried no new opinion (a double-tap / retried
    -- request replaying the identical rating). The client uses it to avoid
    -- showing a "saved" toast for something that changed nothing.
    'replay', v_replay,
    'stats', jsonb_build_object(
      'rating_count', v_stats.rating_count,
      'rating_sum',   v_stats.rating_sum,
      'r1', v_stats.r1, 'r2', v_stats.r2, 'r3', v_stats.r3,
      'r4', v_stats.r4, 'r5', v_stats.r5,
      'avg_rating',   v_stats.avg_rating
    )
  );
end;
$function$


-- cast_vote
CREATE OR REPLACE FUNCTION public.cast_vote(p_user_id uuid, p_poll_id bigint, p_option_id bigint)
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare
  poll_status text;
begin
  select status into poll_status from public.voting_polls where id = p_poll_id;
  if poll_status is null or poll_status <> 'active' then
    raise exception 'Poll is not active';
  end if;
  -- Option must belong to the poll.
  if not exists (select 1 from public.voting_options where id = p_option_id and poll_id = p_poll_id) then
    raise exception 'Invalid option for poll';
  end if;
  insert into public.voting_responses (poll_id, option_id, user_id)
  values (p_poll_id, p_option_id, p_user_id)
  on conflict (poll_id, user_id) do update set option_id = excluded.option_id, voted_at = now();
end;
$function$


-- claim_challenge_reward
CREATE OR REPLACE FUNCTION public.claim_challenge_reward(p_challenge_key text, p_client_request_id uuid DEFAULT NULL::uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare
  v_user uuid := auth.uid();
begin
  if v_user is null then
    return jsonb_build_object('ok', false, 'error', 'UNAUTHENTICATED');
  end if;
  if not public._sc_faucets_enabled() then
    return jsonb_build_object('ok', false, 'error', 'FAUCETS_DISABLED',
                              'balance', coalesce((select smart_coins from public.profiles where id = v_user), 0));
  end if;
  return jsonb_build_object('ok', false, 'error', 'CHALLENGE_REWARD_DISABLED');
end;
$function$


-- claim_lecture_invite
CREATE OR REPLACE FUNCTION public.claim_lecture_invite(p_user uuid, p_code text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare
  v_code      text := btrim(coalesce(p_code, ''));
  v_invite    public.lecture_classroom_invites;
  v_room      public.lecture_classrooms;
  v_seat_ref  text;
begin
  if p_user is null or v_code = '' then
    return jsonb_build_object('ok', false, 'error', 'INVALID_CODE');
  end if;

  v_code := upper(v_code);

  perform pg_advisory_xact_lock(hashtext('lecture_invite:' || v_code));

  select * into v_invite
    from public.lecture_classroom_invites
   where code = v_code
     for update;

  if v_invite.id is null then
    return jsonb_build_object('ok', false, 'error', 'INVALID_CODE');
  end if;

  if v_invite.revoked then
    return jsonb_build_object('ok', false, 'error', 'INVITE_REVOKED');
  end if;

  if v_invite.expires_at is not null and v_invite.expires_at <= now() then
    return jsonb_build_object('ok', false, 'error', 'INVITE_EXPIRED');
  end if;

  if v_invite.max_uses is not null and v_invite.used_count >= v_invite.max_uses then
    return jsonb_build_object('ok', false, 'error', 'NO_SEATS_LEFT');
  end if;

  select * into v_room
    from public.lecture_classrooms
   where id = v_invite.classroom_id;

  if v_room.id is null or v_room.status <> 'active' then
    return jsonb_build_object('ok', false, 'error', 'CLASSROOM_UNAVAILABLE');
  end if;

  if exists (
    select 1 from public.lecture_classroom_members
     where classroom_id = v_room.id and user_id = p_user and status = 'active'
  ) then
    return jsonb_build_object(
      'ok', true, 'classroomId', v_room.id, 'title', v_room.title,
      'alreadyMember', true
    );
  end if;

  -- A code minted for one paid bundle is provenance: record the code, and for
  -- bundle seats also mark the claiming with the bundle reference.
  v_seat_ref := v_code;
  if v_invite.bundle_id is not null then
    select reference into v_seat_ref
      from public.lecture_seat_bundles
     where id = v_invite.bundle_id;
  end if;

  insert into public.lecture_classroom_members
    (classroom_id, user_id, role, status, seat_reference)
  values
    (v_room.id, p_user, 'member', 'active', v_seat_ref)
  on conflict (classroom_id, user_id) do update
    set status = 'active',
        seat_reference = coalesce(lecture_classroom_members.seat_reference, excluded.seat_reference),
        updated_at = now();

  update public.lecture_classroom_invites
     set used_count = used_count + 1
   where id = v_invite.id;

  return jsonb_build_object(
    'ok', true, 'classroomId', v_room.id, 'title', v_room.title,
    'alreadyMember', false
  );
end;
$function$


-- claim_squad_reward
CREATE OR REPLACE FUNCTION public.claim_squad_reward()
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare
  v_user uuid := auth.uid();
begin
  if v_user is null then
    return jsonb_build_object('ok', false, 'error', 'UNAUTHENTICATED');
  end if;
  if not public._sc_faucets_enabled() then
    return jsonb_build_object('ok', false, 'error', 'FAUCETS_DISABLED',
                              'balance', coalesce((select smart_coins from public.profiles where id = v_user), 0));
  end if;
  return jsonb_build_object('ok', false, 'error', 'SQUAD_REWARD_DISABLED');
end;
$function$


-- cleanup_expired_batches
CREATE OR REPLACE FUNCTION public.cleanup_expired_batches()
 RETURNS integer
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare
  cleaned int;
begin
  update public.quiz_batches
  set status = 'abandoned', completed_at = now()
  where status in ('reserved', 'started')
    and expires_at < now();

  get diagnostics cleaned = row_count;
  return cleaned;
end;
$function$


-- community_anonymous_create_gifts
CREATE OR REPLACE FUNCTION public.community_anonymous_create_gifts(p_group bigint, p_buyer uuid, p_count integer, p_reference text, p_amount integer)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
declare
  v_gr record;
  v_count integer;
  v_codes text[];
  v_code text;
  v_inserted boolean;
begin
  perform pg_advisory_xact_lock(hashtext('community:anon:' || p_group::text));

  select * into v_gr from public.study_groups where id = p_group;
  if v_gr is null then
    return jsonb_build_object('ok', false, 'code', 'NOT_FOUND');
  end if;
  if v_gr.type is distinct from 'anonymous' then
    return jsonb_build_object('ok', false, 'code', 'NOT_ANONYMOUS');
  end if;
  if v_gr.group_state = 'wiped' or v_gr.is_active = false then
    return jsonb_build_object('ok', false, 'code', 'GROUP_WIPED');
  end if;

  v_count := least(greatest(coalesce(p_count, 1), 1), 50);
  v_codes := '{}';

  -- Replay-safe: ONE checkout = ONE batch. The same payment reference must
  -- never mint a second batch (verify re-runs + webhook replays both call
  -- this after their own guards). Claimed/expired rows still count.
  if exists (select 1 from public.anonymous_membership_gifts
              where reference = p_reference) then
    return jsonb_build_object('ok', true, 'count', 0, 'codes', '[]'::jsonb);
  end if;

  for i in 1..v_count loop
    -- Generate a unique 8-char code (no 0/O/I/L/1 — avoid user confusion when
    -- they type the code). Retry on the rare collision; a fresh random salt
    -- makes a loop spin.
    v_inserted := false;
    while not v_inserted loop
      v_code := upper(regexp_replace(
        substr(md5(now()::text || random()::text || p_reference || i::text), 1, 10),
        '[0OIL1]', 'X', 'g'));
      v_code := substr(v_code, 1, 8);
      begin
        insert into public.anonymous_membership_gifts
          (group_id, buyer_id, code, reference, amount, status)
        values (p_group, p_buyer, v_code, p_reference, greatest(coalesce(p_amount, 0), 0), 'unclaimed');
        v_inserted := true;
      exception when unique_violation then
        v_inserted := false;
      end;
    end loop;
    v_codes := v_codes || v_code;
  end loop;

  return jsonb_build_object('ok', true, 'count', array_length(v_codes, 1), 'codes', to_jsonb(v_codes));
end;
$function$


-- community_anonymous_event_end
CREATE OR REPLACE FUNCTION public.community_anonymous_event_end(p_group bigint, p_reason text DEFAULT 'deadline'::text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
declare
  v_gr record;
begin
  if p_reason is null or p_reason not in ('deadline', 'moderator', 'admin', 'operational') then
    return jsonb_build_object('ok', false, 'code', 'BAD_REASON');
  end if;

  perform pg_advisory_xact_lock(hashtext('anon_event:' || p_group::text));

  select * into v_gr from public.study_groups where id = p_group for update;
  if v_gr is null or v_gr.type is distinct from 'anonymous' then
    return jsonb_build_object('ok', false, 'code', 'NOT_ANONYMOUS');
  end if;

  if v_gr.event_ended_at is not null then
    return jsonb_build_object(
      'ok', true, 'already_ended', true,
      'ended_at', v_gr.event_ended_at,
      'reason', v_gr.event_ended_reason,
      'state', public._anon_event_state(p_group)
    );
  end if;

  update public.study_groups
     set event_ended_at = now(),
         event_ended_reason = p_reason
   where id = p_group;

  return jsonb_build_object(
    'ok', true, 'already_ended', false,
    'ended_at', now(),
    'ends_at', v_gr.event_ends_at,
    'state', public._anon_event_state(p_group)
  );
end;
$function$


-- community_anonymous_event_sweep
CREATE OR REPLACE FUNCTION public.community_anonymous_event_sweep(p_now timestamp with time zone DEFAULT NULL::timestamp with time zone)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
declare
  v_row record;
  v_res jsonb;
  v_cut timestamptz := coalesce(p_now, now());
  v_ended integer := 0;
  v_list jsonb := '[]'::jsonb;
begin
  for v_row in
    select g.id
      from public.study_groups g
     where g.type = 'anonymous'
       and g.event_ended_at is null
       and g.event_ends_at is not null
       and g.event_ends_at <= v_cut
     order by g.id
     limit 500
  loop
    -- community_anonymous_event_end returns jsonb, NOT a boolean. Testing it
    -- directly as an IF condition is a 22P02 ("invalid input syntax for type
    -- boolean") and takes the whole sweep down — caught by probing, not by
    -- reading. Read the `ok` field instead.
    v_res := public.community_anonymous_event_end(v_row.id, 'deadline');
    if coalesce((v_res ->> 'ok')::boolean, false) then
      v_ended := v_ended + 1;
      v_list := v_list || jsonb_build_object('group', v_row.id);
    end if;
  end loop;

  return jsonb_build_object('ok', true, 'events_ended', v_ended, 'ended', v_list);
end;
$function$


-- community_anonymous_grant_membership
CREATE OR REPLACE FUNCTION public.community_anonymous_grant_membership(p_group bigint, p_user uuid, p_reference text, p_amount integer, p_tier text DEFAULT 'paid'::text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
declare
  v_gr record;
  v_count bigint;
  v_spec bigint;
begin
  perform pg_advisory_xact_lock(hashtext('community:anon:' || p_group::text));

  select * into v_gr from public.study_groups where id = p_group for update;
  if v_gr is null then
    return jsonb_build_object('ok', false, 'code', 'NOT_FOUND');
  end if;
  if v_gr.type is distinct from 'anonymous' then
    return jsonb_build_object('ok', false, 'code', 'NOT_ANONYMOUS');
  end if;
  if v_gr.group_state = 'wiped' or v_gr.is_active = false then
    return jsonb_build_object('ok', false, 'code', 'GROUP_WIPED');
  end if;

  -- Replay-safe: an existing paid membership is the seat.
  if exists (select 1 from public.anonymous_memberships m
              where m.group_id = p_group and m.user_id = p_user) then
    return jsonb_build_object('ok', true, 'already_member', true,
      'member_count', public.community_member_count(p_group),
      'group_state', v_gr.group_state);
  end if;

  v_count := public.community_member_count(p_group);
  v_spec := public.community_spectator_count(p_group);
  if v_count + v_spec >= v_gr.member_limit then
    return jsonb_build_object('ok', false, 'code', 'GROUP_FULL',
      'message', 'This room is at capacity.',
      'member_count', v_count, 'spectator_count', v_spec, 'member_limit', v_gr.member_limit);
  end if;

  -- One seat per user: a buyer who was spectating loses the spectator seat.
  update public.anonymous_spectators
     set status = 'revoked', revoked_at = now()
   where group_id = p_group and user_id = p_user and status = 'active';

  insert into public.anonymous_memberships (group_id, user_id, reference, amount, tier, status)
  values (p_group, p_user, p_reference, greatest(coalesce(p_amount, 0), 0),
          coalesce(p_tier, 'paid'), 'active')
  on conflict (group_id, user_id) do nothing;

  insert into public.study_group_members (group_id, user_id, role)
  values (p_group, p_user, 'member')
  on conflict (group_id, user_id) do nothing;

  v_count := public.community_member_count(p_group);
  if v_gr.group_state = 'waiting' and v_count >= v_gr.minimum_members_to_activate then
    update public.study_groups set group_state = 'active', updated_at = now() where id = p_group;
  end if;

  return jsonb_build_object('ok', true, 'already_member', false, 'granted', true,
    'member_count', v_count,
    'group_state', (select group_state from public.study_groups where id = p_group));
end;
$function$


-- community_anonymous_join
CREATE OR REPLACE FUNCTION public.community_anonymous_join(p_group bigint, p_user uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
declare
  v_gr record;
  v_role text;
  v_count bigint;
  v_spec bigint;
  v_total bigint;
begin
  perform pg_advisory_xact_lock(hashtext('community:anon:' || p_group::text));

  select * into v_gr from public.study_groups where id = p_group for update;
  if v_gr is null then
    return jsonb_build_object('ok', false, 'code', 'NOT_FOUND');
  end if;
  if v_gr.type is distinct from 'anonymous' then
    return jsonb_build_object('ok', false, 'code', 'NOT_ANONYMOUS');
  end if;
  if v_gr.group_state = 'wiped' or v_gr.is_active = false then
    return jsonb_build_object('ok', false, 'code', 'GROUP_WIPED');
  end if;

  v_role := public.community_role_for_group(p_user, p_group);
  if v_role in ('member', 'admin') then
    return jsonb_build_object('ok', true, 'already_member', true,
      'member_count', public.community_member_count(p_group),
      'group_state', v_gr.group_state,
      'member_limit', v_gr.member_limit,
      'founding_member_cap', v_gr.founding_member_cap);
  end if;
  if v_role = 'spectator' then
    return jsonb_build_object('ok', false, 'code', 'ALREADY_SPECTATOR',
      'message', 'You already have spectator access to this group. You cannot become a member.');
  end if;

  if exists (select 1 from public.profiles pr where pr.id = p_user and pr.community_banned_at is not null) then
    return jsonb_build_object('ok', false, 'code', 'BANNED');
  end if;

  v_count := public.community_member_count(p_group);
  v_spec := public.community_spectator_count(p_group);
  v_total := v_count + v_spec;

  -- Host hard close takes priority over payment.
  if v_gr.group_state = 'active' and v_gr.membership_locked then
    return jsonb_build_object('ok', false, 'code', 'MEMBERSHIP_LOCKED',
      'message', 'Membership for this room has been closed by the host. Spectator access is available instead.',
      'member_count', v_count, 'member_limit', v_gr.member_limit,
      'spectator_price', v_gr.spectator_price);
  end if;

  if v_total >= v_gr.member_limit then
    return jsonb_build_object('ok', false, 'code', 'GROUP_FULL',
      'message', 'This room is at capacity. Spectator access is available instead.',
      'member_count', v_count, 'spectator_count', v_spec, 'member_limit', v_gr.member_limit,
      'spectator_price', v_gr.spectator_price);
  end if;

  -- Free founding seats first; beyond the cap a paid member seat is required.
  if v_count >= v_gr.founding_member_cap then
    return jsonb_build_object('ok', false, 'code', 'MEMBERSHIP_PAYMENT_REQUIRED',
      'message', 'All free founding member seats are taken. A one-time membership fee unlocks a member seat.',
      'member_count', v_count, 'founding_member_cap', v_gr.founding_member_cap,
      'member_limit', v_gr.member_limit, 'member_price', v_gr.member_price,
      'spectator_price', v_gr.spectator_price, 'group_state', v_gr.group_state);
  end if;

  insert into public.study_group_members (group_id, user_id, role)
  values (p_group, p_user, 'member')
  on conflict (group_id, user_id) do nothing;

  v_count := public.community_member_count(p_group);
  if v_gr.group_state = 'waiting' and v_count >= v_gr.minimum_members_to_activate then
    update public.study_groups set group_state = 'active', updated_at = now() where id = p_group;
  end if;

  return jsonb_build_object('ok', true, 'already_member', false, 'free', true,
    'member_count', v_count,
    'group_state', (select group_state from public.study_groups where id = p_group),
    'member_limit', v_gr.member_limit,
    'founding_member_cap', v_gr.founding_member_cap);
end;
$function$


-- community_anonymous_leave
CREATE OR REPLACE FUNCTION public.community_anonymous_leave(p_group bigint, p_user uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
declare
  v_gr record;
  v_role text;
  v_count bigint;
  v_owner boolean;
begin
  perform pg_advisory_xact_lock(hashtext('community:anon:' || p_group::text));

  select * into v_gr from public.study_groups where id = p_group for update;
  if v_gr is null then
    return jsonb_build_object('ok', false, 'code', 'NOT_FOUND');
  end if;
  if v_gr.type is distinct from 'anonymous' then
    return jsonb_build_object('ok', false, 'code', 'NOT_ANONYMOUS');
  end if;

  v_role := public.community_role_for_group(p_user, p_group);
  if v_role = 'none' then
    return jsonb_build_object('ok', false, 'code', 'NOT_A_MEMBER');
  end if;
  if exists (select 1 from public.study_group_members m
              where m.group_id = p_group and m.user_id = p_user and m.role = 'owner') then
    return jsonb_build_object('ok', false, 'code', 'OWNER_CANNOT_LEAVE');
  end if;

  delete from public.study_group_members where group_id = p_group and user_id = p_user;
  v_count := public.community_member_count(p_group);

  if v_gr.group_state = 'active' and v_count < v_gr.minimum_members_to_remain_active then
    perform public.community_anonymous_wipe(p_group);
    return jsonb_build_object('ok', true, 'wiped', true, 'member_count', v_count,
      'group_state', 'wiped');
  end if;

  if v_gr.group_state = 'waiting' and v_count >= v_gr.minimum_members_to_activate then
    update public.study_groups set group_state = 'active', updated_at = now() where id = p_group;
  end if;

  return jsonb_build_object('ok', true, 'wiped', false, 'member_count', v_count,
    'group_state', (select group_state from public.study_groups where id = p_group));
end;
$function$


-- community_anonymous_redeem_gift
CREATE OR REPLACE FUNCTION public.community_anonymous_redeem_gift(p_group bigint, p_user uuid, p_code text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
declare
  v_gr record;
  v_gift record;
  v_count bigint;
  v_spec bigint;
  v_role text;
begin
  perform pg_advisory_xact_lock(hashtext('community:anon:' || p_group::text));

  select * into v_gr from public.study_groups where id = p_group for update;
  if v_gr is null then
    return jsonb_build_object('ok', false, 'code', 'NOT_FOUND');
  end if;
  if v_gr.type is distinct from 'anonymous' then
    return jsonb_build_object('ok', false, 'code', 'NOT_ANONYMOUS');
  end if;
  if v_gr.group_state = 'wiped' or v_gr.is_active = false then
    return jsonb_build_object('ok', false, 'code', 'GROUP_WIPED');
  end if;

  select * into v_gift from public.anonymous_membership_gifts
   where group_id = p_group and upper(trim(p_code)) = code
   for update;
  if v_gift is null then
    return jsonb_build_object('ok', false, 'code', 'INVALID_GIFT');
  end if;
  if v_gift.status = 'claimed' then
    return jsonb_build_object('ok', false, 'code', 'GIFT_ALREADY_CLAIMED');
  end if;
  if v_gift.status = 'expired' then
    return jsonb_build_object('ok', false, 'code', 'GIFT_EXPIRED');
  end if;

  if exists (select 1 from public.profiles pr where pr.id = p_user and pr.community_banned_at is not null) then
    return jsonb_build_object('ok', false, 'code', 'BANNED');
  end if;

  v_role := public.community_role_for_group(p_user, p_group);
  if v_role in ('member', 'admin') then
    -- Already holds a seat in this room — do NOT consume the gift code.
    return jsonb_build_object('ok', false, 'code', 'ALREADY_MEMBER',
      'message', 'You already have a seat in this room.');
  end if;

  v_count := public.community_member_count(p_group);
  v_spec := public.community_spectator_count(p_group);
  if v_count + v_spec >= v_gr.member_limit then
    -- Purchases never add capacity: the gift must wait for a free seat.
    return jsonb_build_object('ok', false, 'code', 'GROUP_FULL',
      'message', 'This room is at capacity. This gift will be usable as soon as a seat frees up.',
      'member_count', v_count, 'spectator_count', v_spec, 'member_limit', v_gr.member_limit);
  end if;

  -- A gift redemption revokes any spectator seat the claimant holds.
  update public.anonymous_spectators
     set status = 'revoked', revoked_at = now()
   where group_id = p_group and user_id = p_user and status = 'active';

  insert into public.anonymous_memberships (group_id, user_id, reference, amount, tier, status)
  values (p_group, p_user, 'gift:' || v_gift.code, v_gift.amount, 'gift', 'active')
  on conflict (group_id, user_id) do nothing;

  insert into public.study_group_members (group_id, user_id, role)
  values (p_group, p_user, 'member')
  on conflict (group_id, user_id) do nothing;

  update public.anonymous_membership_gifts
     set status = 'claimed', claimed_at = now(), claimed_by = p_user
   where id = v_gift.id;

  v_count := public.community_member_count(p_group);
  if v_gr.group_state = 'waiting' and v_count >= v_gr.minimum_members_to_activate then
    update public.study_groups set group_state = 'active', updated_at = now() where id = p_group;
  end if;

  return jsonb_build_object('ok', true, 'claimed', true,
    'gift_id', v_gift.id, 'code', v_gift.code,
    'member_count', v_count,
    'group_state', (select group_state from public.study_groups where id = p_group),
    'member_limit', v_gr.member_limit);
end;
$function$


-- community_anonymous_set_locked
CREATE OR REPLACE FUNCTION public.community_anonymous_set_locked(p_group bigint, p_locked boolean)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
declare v_gr record;
begin
  perform pg_advisory_xact_lock(hashtext('community:anon:' || p_group::text));
  select * into v_gr from public.study_groups where id = p_group for update;
  if v_gr is null then
    return jsonb_build_object('ok', false, 'code', 'NOT_FOUND');
  end if;
  if v_gr.type is distinct from 'anonymous' then
    return jsonb_build_object('ok', false, 'code', 'NOT_ANONYMOUS');
  end if;
  update public.study_groups
     set membership_locked = coalesce(p_locked, false), updated_at = now()
   where id = p_group;
  return jsonb_build_object('ok', true, 'group_id', p_group,
    'membership_locked', coalesce(p_locked, false),
    'group_state', v_gr.group_state,
    'member_count', public.community_member_count(p_group),
    'member_limit', v_gr.member_limit);
end;
$function$


-- community_anonymous_spectate_free
CREATE OR REPLACE FUNCTION public.community_anonymous_spectate_free(p_group bigint, p_user uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
declare
  v_gr record;
  v_role text;
  v_count bigint;
  v_spec bigint;
  v_total bigint;
begin
  perform pg_advisory_xact_lock(hashtext('community:anon:' || p_group::text));

  select * into v_gr from public.study_groups where id = p_group for update;
  if v_gr is null then
    return jsonb_build_object('ok', false, 'code', 'NOT_FOUND');
  end if;
  if v_gr.type is distinct from 'anonymous' then
    return jsonb_build_object('ok', false, 'code', 'NOT_ANONYMOUS');
  end if;
  if v_gr.group_state <> 'active' or v_gr.is_active = false then
    return jsonb_build_object('ok', false, 'code', 'GROUP_NOT_ACTIVE',
      'message', 'Spectator access unlocks once the Anonymous room is active.');
  end if;

  v_role := public.community_role_for_group(p_user, p_group);
  if v_role in ('member', 'admin') then
    return jsonb_build_object('ok', false, 'code', 'ALREADY_MEMBER',
      'message', 'Members already have full access.');
  end if;

  v_count := public.community_member_count(p_group);
  v_spec := public.community_spectator_count(p_group);
  v_total := v_count + v_spec;

  -- Idempotent: an existing spectator seat is returned as-is.
  if v_role = 'spectator' then
    return jsonb_build_object('ok', true, 'already_spectator', true, 'free', true,
      'spectator_count', v_spec, 'member_count', v_count,
      'free_spectator_cap', v_gr.free_spectator_cap, 'member_limit', v_gr.member_limit);
  end if;

  if exists (select 1 from public.profiles pr where pr.id = p_user and pr.community_banned_at is not null) then
    return jsonb_build_object('ok', false, 'code', 'BANNED');
  end if;

  if v_total >= v_gr.member_limit then
    return jsonb_build_object('ok', false, 'code', 'GROUP_FULL',
      'message', 'This room is at capacity.',
      'member_count', v_count, 'spectator_count', v_spec, 'member_limit', v_gr.member_limit,
      'spectator_price', v_gr.spectator_price);
  end if;

  if v_spec >= v_gr.free_spectator_cap then
    return jsonb_build_object('ok', false, 'code', 'SPECTATOR_PAYMENT_REQUIRED',
      'message', 'All free spectator slots are taken. A one-time spectator pass unlocks access.',
      'spectator_count', v_spec, 'free_spectator_cap', v_gr.free_spectator_cap,
      'member_limit', v_gr.member_limit, 'spectator_price', v_gr.spectator_price);
  end if;

  insert into public.anonymous_spectators (group_id, user_id, reference, amount, tier, status)
  values (p_group, p_user,
          'free-spectate-' || p_group::text || '-' || p_user::text,
          0, 'free', 'active')
  on conflict (group_id, user_id) do update
    set status = 'active', revoked_at = null, tier = 'free', amount = 0,
        reference = excluded.reference;

  v_spec := public.community_spectator_count(p_group);

  return jsonb_build_object('ok', true, 'already_spectator', false, 'free', true,
    'spectator_count', v_spec, 'member_count', v_count,
    'free_spectator_cap', v_gr.free_spectator_cap, 'member_limit', v_gr.member_limit);
end;
$function$


-- community_anonymous_wipe
CREATE OR REPLACE FUNCTION public.community_anonymous_wipe(p_group bigint)
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
declare v_gr record;
begin
  perform pg_advisory_xact_lock(hashtext('community:anon:' || p_group::text));

  select * into v_gr from public.study_groups where id = p_group for update;
  if v_gr is null then
    return;
  end if;

  update public.study_groups
     set group_state = 'wiped', is_active = false, updated_at = now()
   where id = p_group;

  update public.community_posts
     set is_deleted = true, is_hidden = true
   where group_id = p_group and is_deleted = false;

  update public.anonymous_spectators
     set status = 'revoked', revoked_at = now()
   where group_id = p_group and status = 'active';

  update public.anonymous_memberships
     set status = 'revoked', revoked_at = now()
   where group_id = p_group and status = 'active';

  update public.anonymous_membership_gifts
     set status = 'expired'
   where group_id = p_group and status = 'unclaimed';

  delete from public.study_group_members where group_id = p_group;
end;
$function$


-- community_apply_vote_expiry
CREATE OR REPLACE FUNCTION public.community_apply_vote_expiry(p_post uuid)
 RETURNS timestamp with time zone
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
declare
  v_post record;
  v_cfg jsonb;
  v_up_threshold integer;
  v_down_threshold integer;
  v_up integer;
  v_down integer;
  v_exp timestamptz;
begin
  perform pg_advisory_xact_lock(hashtext('community:vote-expiry:' || p_post::text));

  select * into v_post from public.community_posts where id = p_post for update;
  if v_post is null or v_post.expires_at is null then
    return null;
  end if;
  -- NEVER revive an already-expired message.
  if v_post.expires_at <= now() then
    return v_post.expires_at;
  end if;

  v_cfg := coalesce(public.server_config_get('anonymous_message'), '{}'::jsonb);
  v_up_threshold := coalesce((v_cfg->>'upvote_threshold')::int, 7);
  v_down_threshold := coalesce((v_cfg->>'downvote_threshold')::int, 10);

  select count(*) filter (where value = 1), count(*) filter (where value = -1)
    into v_up, v_down
    from public.community_post_votes
   where post_id = p_post;

  if coalesce(v_up, 0) >= v_up_threshold and not coalesce(v_post.upvote_adjust_applied, false) then
    update public.community_posts set upvote_adjust_applied = true where id = p_post;
  end if;
  if coalesce(v_down, 0) >= v_down_threshold and not coalesce(v_post.downvote_adjust_applied, false) then
    update public.community_posts set downvote_adjust_applied = true where id = p_post;
  end if;

  select expires_at into v_exp from public.community_posts where id = p_post;
  return v_exp;
end;
$function$


-- community_assign_post_expiry
CREATE OR REPLACE FUNCTION public.community_assign_post_expiry()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
declare
  v_anon boolean := false;
  v_cfg jsonb;
  v_base_secs integer;
  v_adj integer;
begin
  if new.group_id is not null then
    select (g.type = 'anonymous') into v_anon
      from public.study_groups g
     where g.id = NEW.group_id;
  end if;
  if not coalesce(v_anon, false) then
    return new;
  end if;

  v_cfg := coalesce(public.server_config_get('anonymous_message'), '{}'::jsonb);
  v_base_secs := coalesce((v_cfg->>'base_lifetime_seconds')::int, 600);
  v_adj := coalesce((v_cfg->>'vote_adjust_seconds')::int, 180);

  if new.base_expires_at is null then
    new.base_expires_at := new.created_at + make_interval(secs => v_base_secs);
  end if;

  new.expires_at := new.base_expires_at
    + case when coalesce(new.upvote_adjust_applied, false) then make_interval(secs => v_adj) else interval '0' end
    - case when coalesce(new.downvote_adjust_applied, false) then make_interval(secs => v_adj) else interval '0' end;
  return new;
end;
$function$


-- community_can_view
CREATE OR REPLACE FUNCTION public.community_can_view(p_user uuid, p_group bigint)
 RETURNS boolean
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
declare v_gr record; v_role text;
begin
  if p_group is null then
    return true;
  end if;
  -- Only the invoking user (or an admin) may evaluate another uid.
  if auth.uid() is not null and auth.uid() <> p_user and not public.is_admin() then
    return false;
  end if;
  select * into v_gr from public.study_groups where id = p_group;
  if v_gr is null then
    return false;
  end if;
  if v_gr.group_state = 'wiped' or v_gr.is_active = false then
    return false;
  end if;
  if v_gr.type is distinct from 'anonymous' then
    return true; -- normal/regular groups stay publicly browsable
  end if;
  v_role := public.community_role_for_group(p_user, p_group);
  return v_role in ('member', 'spectator', 'admin');
end;
$function$


-- community_cleanup
CREATE OR REPLACE FUNCTION public.community_cleanup(p_now timestamp with time zone DEFAULT NULL::timestamp with time zone)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
declare
  v_now timestamptz := coalesce(p_now, now());
  v_batch integer := 500;
  v_purged bigint := 0;
  v_hidden bigint := 0;
  v_author_purged bigint := 0;
  v_active bigint := 0;
  v_wiped bigint := 0;
  v_gr record;
  v_count bigint;
  v_loop integer;
begin
  perform pg_advisory_xact_lock(hashtext('community:cleanup'));

  -- Author-shredded / moderator-hidden soft-deleted posts: batched hard purge.
  loop
    with expired as (
      select cp.id from public.community_posts cp
       where cp.is_deleted = true
         and v_now > public.community_post_lives_until(cp)
       limit v_batch
    )
    delete from public.community_posts cp using expired e where cp.id = e.id;
    get diagnostics v_loop = row_count;
    v_author_purged := v_author_purged + v_loop;
    exit when v_loop < v_batch;
  end loop;

  -- Non-anonymous reported posts expire by being retained: soft-hide, keep row
  -- for moderators. Anonymous posts (expires_at is not null) are NOT retained.
  loop
    with expired as (
      select cp.id from public.community_posts cp
       where cp.is_deleted = false
         and cp.is_hidden = false
         and cp.expires_at is null
         and v_now > public.community_post_lives_until(cp)
         and exists (select 1 from public.community_reports r where r.post_id = cp.id)
       limit v_batch
    )
    update public.community_posts cp set is_hidden = true
      from expired e where cp.id = e.id;
    get diagnostics v_loop = row_count;
    v_hidden := v_hidden + v_loop;
    exit when v_loop < v_batch;
  end loop;

  -- Everything else past life: hard purge (cascades reactions/votes/comments;
  -- reply_to_post_id is ON DELETE SET NULL so survivor replies lose preview).
  loop
    with expired as (
      select cp.id from public.community_posts cp
       where cp.is_deleted = false
         and v_now > public.community_post_lives_until(cp)
         and (
           cp.expires_at is not null
           or not exists (select 1 from public.community_reports r where r.post_id = cp.id)
         )
       limit v_batch
    )
    delete from public.community_posts cp using expired e where cp.id = e.id;
    get diagnostics v_loop = row_count;
    v_purged := v_purged + v_loop;
    exit when v_loop < v_batch;
  end loop;

  -- Anonymous group watchdog (overlaps join/leave but is race-safe).
  for v_gr in
    select g.* from public.study_groups g
     where g.type = 'anonymous' and g.group_state in ('waiting', 'active')
  loop
    v_count := public.community_member_count(v_gr.id);
    if v_gr.group_state = 'active' and v_count < v_gr.minimum_members_to_remain_active then
      perform public.community_anonymous_wipe(v_gr.id);
      v_wiped := v_wiped + 1;
    elsif v_gr.group_state = 'waiting' and v_count >= v_gr.minimum_members_to_activate then
      update public.study_groups set group_state = 'active', updated_at = now() where id = v_gr.id;
      v_active := v_active + 1;
    end if;
  end loop;

  return jsonb_build_object(
    'ok', true,
    'posts_purged', v_purged,
    'posts_hidden_reported', v_hidden,
    'soft_deleted_purged', v_author_purged,
    'groups_activated', v_active,
    'groups_wiped', v_wiped,
    'batch_size', v_batch
  );
end;
$function$


-- community_ensure_anonymous_room
CREATE OR REPLACE FUNCTION public.community_ensure_anonymous_room(p_user uuid, p_name text DEFAULT NULL::text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
declare
  v_id bigint;
  v_name text;
begin
  if p_user is null then
    return jsonb_build_object('ok', false, 'code', 'INVALID');
  end if;

  perform pg_advisory_xact_lock(hashtext('community:anon:ensure'));

  select g.id into v_id
    from public.study_groups g
   where g.type = 'anonymous'
     and g.group_state <> 'wiped'
     and g.is_active = true
   order by g.id asc
   limit 1;

  if v_id is not null then
    return jsonb_build_object('ok', true, 'created', false, 'group_id', v_id);
  end if;

  v_name := nullif(btrim(coalesce(p_name, '')), '');
  if v_name is null then
    v_name := 'Anonymous Nursing Room ' || upper(substr(md5(random()::text), 1, 4));
  end if;

  insert into public.study_groups (name, description, creator_id, type, privacy, group_state)
  values (
    left(v_name, 120),
    'A private, member-gated room where you can speak freely on everything nursing. '
      || 'It opens once 10 members join and then closes to new members. If membership '
      || 'ever drops below 5 members, the Anonymous room is wiped.',
    p_user, 'anonymous', 'restricted', 'waiting'
  )
  returning id into v_id;

  insert into public.study_group_members (group_id, user_id, role)
  values (v_id, p_user, 'owner')
  on conflict (group_id, user_id) do nothing;

  return jsonb_build_object('ok', true, 'created', true, 'group_id', v_id);
end;
$function$


-- community_fight_check
CREATE OR REPLACE FUNCTION public.community_fight_check(p_group bigint, p_actor uuid, p_target uuid, p_action text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
declare
  v_cfg jsonb;
  v_window integer;
  v_attacks text[];
  v_lo uuid;
  v_hi uuid;
  v_reciprocal boolean := false;
  v_existing boolean := false;
begin
  if p_group is null or p_actor is null or p_target is null or p_actor = p_target then
    return jsonb_build_object('ok', false, 'code', 'INVALID');
  end if;

  v_cfg := coalesce(public.server_config_get('anonymous_fight'), '{}'::jsonb);
  v_window := coalesce((v_cfg->>'window_seconds')::int, 30);
  v_attacks := coalesce(
    (select array_agg(x) from jsonb_array_elements_text(coalesce(v_cfg->'attack_actions', '["slap","kick"]'::jsonb)) as x),
    array['slap','kick']
  );

  -- Only attacks are recorded / can start a fight.
  if not (p_action = any(v_attacks)) then
    return jsonb_build_object('ok', true, 'fight', false, 'recorded', false);
  end if;

  insert into public.anonymous_combat_events (group_id, actor_id, target_id, action)
  values (p_group, p_actor, p_target, left(p_action, 32));

  select exists (
    select 1 from public.anonymous_combat_events e
     where e.group_id = p_group
       and e.actor_id = p_target
       and e.target_id = p_actor
       and e.action = any(v_attacks)
       and e.created_at > now() - make_interval(secs => v_window)
  ) into v_reciprocal;

  if not v_reciprocal then
    return jsonb_build_object('ok', true, 'fight', false, 'recorded', true);
  end if;

  -- Normalise the pair; record the fight at most once per window.
  v_lo := least(p_actor, p_target);
  v_hi := greatest(p_actor, p_target);

  select exists (
    select 1 from public.anonymous_fights f
     where f.group_id = p_group
       and f.a_id = v_lo
       and f.b_id = v_hi
       and f.started_at > now() - make_interval(secs => v_window)
  ) into v_existing;

  if v_existing then
    return jsonb_build_object('ok', true, 'fight', true, 'deduped', true, 'recorded', true);
  end if;

  insert into public.anonymous_fights (group_id, a_id, b_id) values (p_group, v_lo, v_hi);
  return jsonb_build_object('ok', true, 'fight', true, 'deduped', false, 'recorded', true);
end;
$function$


-- community_group_feed
CREATE OR REPLACE FUNCTION public.community_group_feed(p_group bigint, p_limit integer, p_user uuid)
 RETURNS TABLE(id uuid, author_id uuid, content text, image_url text, group_id bigint, created_at timestamp with time zone, display_name text, avatar_url text, year text, like_count integer, reply_count integer, share_count integer, liked_by_current_user boolean, last_interaction_at timestamp with time zone, lives_until timestamp with time zone, post_state text)
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
declare v_limit integer := greatest(1, least(coalesce(p_limit, 50), 200));
  v_anon boolean;
begin
  if auth.uid() is not null and auth.uid() <> p_user and not public.is_admin() then
    return;
  end if;
  if not public.community_can_view(p_user, p_group) then
    return;
  end if;
  -- Anonymous rooms mask every author's identity — the board is the point.
  select (g.type = 'anonymous') into v_anon from public.study_groups g where g.id = p_group;
  return query
    select
      p.id,
      case when v_anon then null else p.author_id end,
      p.content, p.image_url, p.group_id, p.created_at,
      case when v_anon then 'Anonymous Member' else cp.display_name end,
      case when v_anon then null else cp.avatar_url end,
      case when v_anon then null else cp.year end,
      (select count(*) from public.community_post_likes l where l.post_id = p.id)::int,
      (select count(*) from public.community_comments c where c.post_id = p.id and not c.is_deleted)::int,
      (select count(*) from public.community_post_shares s where s.post_id = p.id)::int,
      exists (select 1 from public.community_post_likes l2 where l2.post_id = p.id and l2.user_id = p_user),
      p.last_interaction_at,
      public.community_post_lives_until(p),
      case when now() <= coalesce(p.last_interaction_at, p.created_at) + interval '110 seconds'
           then 'active' else 'cold' end
    from public.community_posts p
    left join public.community_profiles cp on cp.id = p.author_id
   where p.group_id = p_group
     and not p.is_deleted
     and not p.is_hidden
     and now() <= public.community_post_lives_until(p)
   order by p.created_at desc
   limit v_limit;
end;
$function$


-- community_member_count
CREATE OR REPLACE FUNCTION public.community_member_count(p_group bigint)
 RETURNS bigint
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
declare v_count bigint;
begin
  select count(*)::bigint into v_count
    from public.study_group_members m
    left join public.profiles pr on pr.id = m.user_id
   where m.group_id = p_group
     and (pr.id is null or pr.community_banned_at is null);
  return v_count;
end;
$function$


-- community_membership_reconcile
CREATE OR REPLACE FUNCTION public.community_membership_reconcile(p_group bigint, p_deadline integer DEFAULT NULL::integer, p_warning integer DEFAULT NULL::integer)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
declare
  v_gr record;
  v_cfg jsonb;
  v_deadline integer;
  v_warning integer;
  v_released integer := 0;
  v_warned jsonb := '[]'::jsonb;
  v_count bigint;
  v_wipe boolean := false;
  v_event_live boolean := false;
begin
  perform pg_advisory_xact_lock(hashtext('community:membership:' || p_group::text));

  v_cfg := coalesce(public.server_config_get('anonymous_membership'), '{}'::jsonb);
  v_deadline := coalesce(p_deadline, (v_cfg->>'activity_deadline_seconds')::int, 900);
  v_warning := coalesce(p_warning, (v_cfg->>'warning_seconds')::int, 600);

  select * into v_gr from public.study_groups where id = p_group for update;
  if v_gr is null or v_gr.type is distinct from 'anonymous' then
    return jsonb_build_object('ok', false, 'code', 'NOT_ANONYMOUS');
  end if;

  -- True only while a clock is genuinely running and has not passed. An event
  -- that never started (waiting room) leaves this false and behaves exactly as
  -- v51 left it.
  v_event_live := v_gr.event_started_at is not null
                  and v_gr.event_ended_at is null
                  and v_gr.event_ends_at is not null
                  and now() < v_gr.event_ends_at;

  if v_gr.group_state = 'active' and v_event_live then
    -- Live event: report the count, touch nothing. No idle release, no wipe.
    v_count := public.community_member_count(p_group);
  elsif v_gr.group_state = 'active' then
    -- Members due a warning (idle >= warning seconds, still within the deadline).
    select coalesce(jsonb_agg(distinct m.user_id), '[]'::jsonb) into v_warned
      from public.study_group_members m
     where m.group_id = p_group
       and coalesce(m.role, 'member') <> 'owner'
       and m.last_activity_at <= now() - make_interval(secs => v_warning)
       and m.last_activity_at > now() - make_interval(secs => v_deadline)
       and (m.warning_sent_at is null or m.warning_sent_at < m.last_activity_at);

    -- Stamp the warning so it is delivered once per idle streak.
    update public.study_group_members m
       set warning_sent_at = now()
     where m.group_id = p_group
       and coalesce(m.role, 'member') <> 'owner'
       and m.last_activity_at <= now() - make_interval(secs => v_warning)
       and m.last_activity_at > now() - make_interval(secs => v_deadline)
       and (m.warning_sent_at is null or m.warning_sent_at < m.last_activity_at);

    -- Members idle past the deadline lose their seat (owner exempt).
    with dropped as (
      delete from public.study_group_members m
       where m.group_id = p_group
         and coalesce(m.role, 'member') <> 'owner'
         and m.last_activity_at <= now() - make_interval(secs => v_deadline)
      returning 1
    )
    select count(*) into v_released from dropped;

    v_count := public.community_member_count(p_group);
    if v_count < v_gr.minimum_members_to_remain_active then
      perform public.community_anonymous_wipe(p_group);
      v_wipe := true;
    end if;
  elsif v_gr.group_state = 'waiting' then
    -- v51 behaviour, unchanged: a waiting room sheds offline members but has
    -- no wipe watchdog.
    with dropped as (
      delete from public.study_group_members m
       where m.group_id = p_group
         and coalesce(m.role, 'member') <> 'owner'
         and m.last_activity_at <= now() - make_interval(secs => v_deadline)
      returning 1
    )
    select count(*) into v_released from dropped;

    v_count := public.community_member_count(p_group);
  else
    -- wiped / anything else: nothing to release, just report the live count.
    v_count := public.community_member_count(p_group);
  end if;

  return jsonb_build_object(
    'ok', true,
    'member_count', v_count,
    'released', v_released,
    'warned', v_warned,
    'wipe', v_wipe,
    'event_live', v_event_live
  );
end;
$function$


-- community_membership_touch
CREATE OR REPLACE FUNCTION public.community_membership_touch(p_group bigint, p_user uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
declare v_count bigint;
begin
  update public.study_group_members
     set last_activity_at = now(),
         warning_sent_at = null
   where group_id = p_group and user_id = p_user;
  select public.community_member_count(p_group) into v_count;
  return jsonb_build_object('ok', true, 'member_count', v_count);
end;
$function$


-- community_panel
CREATE OR REPLACE FUNCTION public.community_panel(p_group bigint, p_user uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
declare v_gr record; v_view boolean; v_role text; v_count bigint;
begin
  if auth.uid() is not null and auth.uid() <> p_user and not public.is_admin() then
    return jsonb_build_object('ok', false, 'code', 'NOT_AUTHORIZED');
  end if;
  select * into v_gr from public.study_groups where id = p_group;
  if v_gr is null then
    return jsonb_build_object('ok', false, 'code', 'NOT_FOUND');
  end if;
  v_view := public.community_can_view(p_user, p_group);
  v_role := public.community_role_for_group(p_user, p_group);
  v_count := case
    when v_view
      or (v_gr.type = 'anonymous' and v_gr.group_state = 'waiting')
    then public.community_member_count(p_group) else null end;
  return jsonb_build_object(
    'ok', true,
    'id', v_gr.id,
    'name', v_gr.name,
    'description', v_gr.description,
    'type', v_gr.type,
    'privacy', v_gr.privacy,
    'group_state', v_gr.group_state,
    'is_active', v_gr.is_active,
    'spectator_price', v_gr.spectator_price,
    'minimum_members_to_activate', v_gr.minimum_members_to_activate,
    'minimum_members_to_remain_active', v_gr.minimum_members_to_remain_active,
    'member_limit', v_gr.member_limit,
    'membership_locked', v_gr.membership_locked,
    'can_view', v_view,
    'my_role', v_role,
    'member_count', v_count
  );
end;
$function$


-- community_post_in_anonymous_room
CREATE OR REPLACE FUNCTION public.community_post_in_anonymous_room(p_post uuid)
 RETURNS boolean
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
  select exists (
    select 1
      from public.community_posts p
      join public.study_groups sg on sg.id = p.group_id
     where p.id = p_post
       and sg.type = 'anonymous'
       and not public.is_admin()
  );
$function$


-- community_post_lives_until
CREATE OR REPLACE FUNCTION public.community_post_lives_until(p community_posts)
 RETURNS timestamp with time zone
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
  select case
    when p.expires_at is not null then p.expires_at
    else least(
      coalesce(
        p.grace_until,
        coalesce(p.last_interaction_at, p.created_at) + interval '1 hour'
      ),
      p.created_at + interval '6 hours'
    )
  end
$function$


-- community_post_viewer_allowed
CREATE OR REPLACE FUNCTION public.community_post_viewer_allowed(p_group bigint)
 RETURNS boolean
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
  select public.community_can_view(auth.uid(), p_group)
     and (
       not exists (
         select 1 from public.study_groups sg
          where sg.id = p_group
            and sg.type = 'anonymous'
       )
       or public.is_admin()
     );
$function$


-- community_presence_heartbeat
CREATE OR REPLACE FUNCTION public.community_presence_heartbeat(p_group bigint, p_user uuid, p_session text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
declare v_online integer;
begin
  if p_group is null or p_user is null or p_session is null or length(p_session) = 0 then
    return jsonb_build_object('ok', false, 'code', 'INVALID');
  end if;

  insert into public.anonymous_presence (group_id, user_id, session_id, last_seen_at)
  values (p_group, p_user, left(p_session, 128), now())
  on conflict (group_id, user_id, session_id)
    do update set last_seen_at = now();

  select count(distinct user_id) into v_online
    from public.anonymous_presence
   where group_id = p_group
     and last_seen_at > now() - interval '45 seconds';

  return jsonb_build_object('ok', true, 'online', coalesce(v_online, 0));
end;
$function$


-- community_presence_leave
CREATE OR REPLACE FUNCTION public.community_presence_leave(p_group bigint, p_user uuid)
 RETURNS void
 LANGUAGE sql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
  delete from public.anonymous_presence
   where group_id = p_group and user_id = p_user;
$function$


-- community_presence_online
CREATE OR REPLACE FUNCTION public.community_presence_online(p_group bigint, p_grace integer DEFAULT 45)
 RETURNS integer
 LANGUAGE sql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
  select count(distinct user_id)::int
    from public.anonymous_presence
   where group_id = p_group
     and last_seen_at > now() - make_interval(secs => greatest(coalesce(p_grace, 45), 5));
$function$


-- community_presence_reap
CREATE OR REPLACE FUNCTION public.community_presence_reap(p_group bigint, p_grace integer DEFAULT 45, p_inactivity integer DEFAULT 300)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
declare
  v_grace interval := make_interval(secs => greatest(coalesce(p_grace, 45), 5));
  v_stale integer := 0;
  v_count bigint;
begin
  perform pg_advisory_xact_lock(hashtext('community:presence:' || p_group::text));

  with gone as (
    delete from public.anonymous_presence
     where group_id = p_group
       and last_seen_at <= now() - v_grace
    returning 1
  )
  select count(*) into v_stale from gone;

  v_count := public.community_member_count(p_group);
  return jsonb_build_object('ok', true, 'presence_reaped', v_stale, 'member_count', v_count);
end;
$function$


-- community_role_for_group
CREATE OR REPLACE FUNCTION public.community_role_for_group(p_user uuid, p_group bigint)
 RETURNS text
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
begin
  if p_user is null then
    return 'none';
  end if;
  if auth.uid() is not null and auth.uid() <> p_user and not public.is_admin() then
    return 'none';
  end if;
  if exists (select 1 from public.profiles pr where pr.id = p_user and pr.community_banned_at is not null) then
    return 'none';
  end if;
  if exists (select 1 from public.study_group_members m where m.group_id = p_group and m.user_id = p_user) then
    return 'member';
  end if;
  if exists (select 1 from public.anonymous_spectators s
              where s.group_id = p_group and s.user_id = p_user and s.status = 'active') then
    return 'spectator';
  end if;
  if public.is_admin() then
    return 'admin';
  end if;
  return 'none';
end;
$function$


-- community_spectator_count
CREATE OR REPLACE FUNCTION public.community_spectator_count(p_group bigint)
 RETURNS bigint
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
  select count(*)::bigint
    from public.anonymous_spectators s
   where s.group_id = p_group
     and s.status = 'active';
$function$


-- complete_competitive_match
CREATE OR REPLACE FUNCTION public.complete_competitive_match(p_match_id uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare
  v_user uuid := auth.uid();
  v_match_key text;
  v_m public.competitive_matches%rowtype;
  v_humans uuid[];
  v_human uuid;
  v_human_count int;
  v_score int;
  v_ans int;
  v_max int := -1;
  v_at_max int := 0;
  v_answered_humans int := 0;
  v_total_answers int := 0;
  v_scores jsonb := '{}'::jsonb;
  v_answered jsonb := '{}'::jsonb;
  v_deltas jsonb := '{}'::jsonb;
  v_outcomes jsonb := '{}'::jsonb;
  v_players int;
  v_stake_gain int;
  v_winner_id uuid := null;
  v_winner_name text := 'The House';
  v_draw boolean := false;
  v_delta int;
  v_oc text;
  v_settled boolean := false;
  v_bal text;
  v_res jsonb;
  v_req uuid;
  v_opp text;
  v_opp_id uuid;
  v_my_delta int := 0;
  v_my_oc text := 'draw';
  v_my_balance text := null;
  v_my_settled boolean := false;
  v_breakdown jsonb := '[]'::jsonb;
  -- tutor-bot scratch (v60)
  v_bot_name text := null;
  v_bot_skill numeric := 0;
  v_bot_correct boolean := false;
  -- blitz scratch
  v_p1 uuid;
  v_p2 uuid;
  v_s1 numeric := 0;
  v_s2 numeric := 0;
  v_w1 int := 0;
  v_w2 int := 0;
  v_l1 numeric := 0;
  v_l2 numeric := 0;
  v_a1 int := 0;
  v_a2 int := 0;
  v_blitz_scores jsonb := '{}'::jsonb;
  v_blitz_wrongs jsonb := '{}'::jsonb;
  v_blitz_latency jsonb := '{}'::jsonb;
  v_blitz_answered jsonb := '{}'::jsonb;
begin
  if v_user is null then
    return jsonb_build_object('ok', false, 'error', 'UNAUTHENTICATED');
  end if;

  select * into v_m from public.competitive_matches where id = p_match_id;
  if v_m.id is null then
    return jsonb_build_object('ok', false, 'error', 'MATCH_NOT_FOUND');
  end if;
  if not (v_m.creator_id = v_user or v_m.opponent_id = v_user) then
    return jsonb_build_object('ok', false, 'error', 'NOT_YOUR_MATCH');
  end if;

  -- Serialize concurrent completion by both players.
  v_match_key := 'competitive_match:' || p_match_id::text;
  perform pg_advisory_xact_lock(hashtext(v_match_key));

  -- Re-read under the lock; a completed match replays its stored verdict.
  select * into v_m from public.competitive_matches where id = p_match_id;
  if v_m.status = 'completed' or v_m.status = 'abandoned' then
    return jsonb_build_object('ok', true, 'replay', true, 'status', v_m.status,
                              'matchId', p_match_id, 'outcome', v_m.outcome);
  end if;

  v_humans := array(
    select x.u from (values (v_m.creator_id), (v_m.opponent_id)) as x(u)
    where x.u is not null
  );
  v_human_count := coalesce(cardinality(v_humans), 0);
  v_players := case when v_m.match_type = 'triple' then 3 else 2 end;
  v_stake_gain := v_m.stake * (v_players - 1);

  -- ============================================================
  -- BLITZ BRANCH (1v1 Duel Lobby)
  -- ============================================================
  if v_m.format = 'blitz' then
    if v_m.starts_at is null then
      if now() > v_m.created_at + interval '10 minutes' then
        update public.competitive_matches
          set status = 'abandoned', completed_at = now(),
              outcome = jsonb_build_object('status', 'abandoned', 'reason', 'stale')
          where id = p_match_id;
        return jsonb_build_object('ok', true, 'status', 'abandoned',
                                  'error', 'MATCH_ABANDONED', 'matchId', p_match_id);
      end if;
      return jsonb_build_object('ok', false, 'error', 'MATCH_NOT_STARTED',
                                'matchId', p_match_id);
    end if;

    if now() < v_m.ends_at then
      return jsonb_build_object('ok', false, 'error', 'BLITZ_NOT_ENDED',
                                'matchId', p_match_id, 'endsAt', v_m.ends_at,
                                'remainingMs',
                                (extract(epoch from (v_m.ends_at - now())) * 1000)::bigint);
    end if;

    v_p1 := v_humans[1];
    v_p2 := v_humans[2];

    foreach v_human in array v_humans loop
      select coalesce(sum(
                 case
                   when a.selected_answer is null then 0
                   when a.is_correct then a.multiplier
                   else -a.multiplier
                 end
               ), 0)::numeric,
             coalesce(count(*) filter (
                 where a.selected_answer is not null and not a.is_correct), 0)::int,
             coalesce(sum(extract(epoch from (
                 a.answered_at - coalesce(v_m.starts_at, v_m.started_at))) * 1000), 0)::numeric,
             coalesce(count(*) filter (
                 where a.selected_answer is not null), 0)::int
        into v_s1, v_w1, v_l1, v_a1
      from public.competitive_match_answers a
      where a.match_id = p_match_id and a.player_id = v_p1;

      select coalesce(sum(
                 case
                   when a.selected_answer is null then 0
                   when a.is_correct then a.multiplier
                   else -a.multiplier
                 end
               ), 0)::numeric,
             coalesce(count(*) filter (
                 where a.selected_answer is not null and not a.is_correct), 0)::int,
             coalesce(sum(extract(epoch from (
                 a.answered_at - coalesce(v_m.starts_at, v_m.started_at))) * 1000), 0)::numeric,
             coalesce(count(*) filter (
                 where a.selected_answer is not null), 0)::int
        into v_s2, v_w2, v_l2, v_a2
      from public.competitive_match_answers a
      where a.match_id = p_match_id and a.player_id = v_p2;

      v_blitz_scores := jsonb_set(v_blitz_scores, array[v_p1::text], to_jsonb(v_s1));
      v_blitz_scores := jsonb_set(v_blitz_scores, array[v_p2::text], to_jsonb(v_s2));
      v_blitz_wrongs := jsonb_set(v_blitz_wrongs, array[v_p1::text], to_jsonb(v_w1));
      v_blitz_wrongs := jsonb_set(v_blitz_wrongs, array[v_p2::text], to_jsonb(v_w2));
      v_blitz_latency := jsonb_set(v_blitz_latency, array[v_p1::text], to_jsonb(round(v_l1)::bigint));
      v_blitz_latency := jsonb_set(v_blitz_latency, array[v_p2::text], to_jsonb(round(v_l2)::bigint));
      v_blitz_answered := jsonb_set(v_blitz_answered, array[v_p1::text], to_jsonb(v_a1));
      v_blitz_answered := jsonb_set(v_blitz_answered, array[v_p2::text], to_jsonb(v_a2));
      exit;
    end loop;

    v_answered_humans := (case when v_a1 > 0 then 1 else 0 end)
                       + (case when v_a2 > 0 then 1 else 0 end);

    if v_a1 > 0 or v_a2 > 0 then
      if v_s1 <> v_s2 then
        v_winner_id := case when v_s1 > v_s2 then v_p1 else v_p2 end;
      elsif v_w1 <> v_w2 then
        v_winner_id := case when v_w1 < v_w2 then v_p1 else v_p2 end;
      elsif v_l1 <> v_l2 then
        v_winner_id := case when v_l1 < v_l2 then v_p1 else v_p2 end;
      else
        v_draw := true;
      end if;
    else
      v_draw := true;
    end if;

    if v_winner_id is not null then
      select coalesce(cp.display_name, 'Rival Scholar') into v_winner_name
      from public.community_profiles cp where cp.id = v_winner_id;
    else
      v_winner_name := 'Draw';
    end if;

    foreach v_human in array v_humans loop
      v_delta := 0; v_oc := 'draw';
      if v_human = v_winner_id then
        v_delta := v_stake_gain; v_oc := 'win';
      elsif not v_draw then
        v_delta := -v_m.stake; v_oc := 'loss';
      end if;
      v_deltas := jsonb_set(v_deltas, array[v_human::text], to_jsonb(v_delta));
      v_outcomes := jsonb_set(v_outcomes, array[v_human::text], to_jsonb(v_oc));
    end loop;

    foreach v_human in array v_humans loop
      v_delta := (v_deltas ->> v_human::text)::int;
      v_oc := v_outcomes ->> v_human::text;
      v_ans := ((v_blitz_answered ->> v_human::text)::int);
      v_settled := false; v_bal := null;

      v_req := md5(v_match_key || ':' || v_human::text)::uuid;
      if v_delta <> 0 then
        v_res := public._sc_apply(
          v_human, v_delta,
          case when v_delta > 0 then 'duel_win' else 'duel_loss' end,
          'duel',
          case when v_delta > 0 then 'earn' else 'spend' end,
          'competitive_match', p_match_id::text,
          jsonb_build_object('mode', v_m.match_type, 'stake', v_m.stake,
                             'format', 'blitz', 'match_id', p_match_id::text,
                             'outcome', v_oc),
          v_req);
        if coalesce((v_res ->> 'ok')::boolean, false) then
          v_settled := true;
          v_bal := v_res ->> 'balanceAfter';
        end if;
      end if;

      if v_human = v_m.creator_id then
        v_opp_id := v_m.opponent_id;
        if v_opp_id is null then
          v_opp := coalesce(v_bot_name, 'The House');
        else
          select coalesce(cp.display_name, 'Rival Scholar') into v_opp
          from public.community_profiles cp where cp.id = v_opp_id;
        end if;
      else
        v_opp_id := v_m.creator_id;
        select coalesce(cp.display_name, 'Rival Scholar') into v_opp
        from public.community_profiles cp where cp.id = v_opp_id;
      end if;

      insert into public.duels
        (user_id, opponent, opponent_id, mode, stake, outcome, delta,
         transaction_type, client_request_id)
      values
        (v_human, v_opp, v_opp_id, v_m.match_type, v_m.stake, v_oc,
         v_delta, case when v_oc = 'win' or v_oc = 'loss' then 'duel' else 'duel_draw' end,
         v_req);

      if v_m.opponent_id is not null and v_ans > 0
         and v_answered_humans = v_human_count then
        insert into public.competitive_stats
          (user_id, competitive_matches, competitive_wins,
           one_v_one_matches, one_v_one_wins,
           three_v_three_matches, three_v_three_wins,
           last_match_at, updated_at)
        values
          (v_human, 1, case when v_oc = 'win' then 1 else 0 end,
           case when v_m.match_type = 'duel' then 1 else 0 end,
           case when v_m.match_type = 'duel' and v_oc = 'win' then 1 else 0 end,
           case when v_m.match_type = 'triple' then 1 else 0 end,
           case when v_m.match_type = 'triple' and v_oc = 'win' then 1 else 0 end,
           now(), now())
        on conflict (user_id) do update set
          competitive_matches   = public.competitive_stats.competitive_matches + 1,
          competitive_wins      = public.competitive_stats.competitive_wins
                                    + (case when v_oc = 'win' then 1 else 0 end),
          one_v_one_matches     = public.competitive_stats.one_v_one_matches
                                    + (case when v_m.match_type = 'duel' then 1 else 0 end),
          one_v_one_wins        = public.competitive_stats.one_v_one_wins
                                    + (case when v_m.match_type = 'duel' and v_oc = 'win' then 1 else 0 end),
          three_v_three_matches = public.competitive_stats.three_v_three_matches
                                    + (case when v_m.match_type = 'triple' then 1 else 0 end),
          three_v_three_wins    = public.competitive_stats.three_v_three_wins
                                    + (case when v_m.match_type = 'triple' and v_oc = 'win' then 1 else 0 end),
          last_match_at = now(),
          updated_at = now();
      end if;

      v_breakdown := v_breakdown || jsonb_build_object(
        'playerId', v_human, 'name', v_opp, 'result', v_oc,
        'delta', v_delta, 'settled', v_settled,
        'score', (v_blitz_scores ->> v_human::text)::numeric,
        'wrongs', (v_blitz_wrongs ->> v_human::text)::int,
        'answered', (v_blitz_answered ->> v_human::text)::int);

      if v_human = v_user then
        v_my_delta := v_delta; v_my_oc := v_oc;
        v_my_settled := v_settled; v_my_balance := v_bal;
      end if;

      perform public.refresh_duel_risk(v_human);
    end loop;

    update public.competitive_matches
      set status = 'completed', completed_at = now(), winner_id = v_winner_id,
          outcome = jsonb_build_object(
            'status', 'completed', 'format', 'blitz', 'reason', 'time',
            'winnerId', v_winner_id, 'winner', v_winner_name,
            'draw', v_draw, 'breakdown', v_breakdown)
      where id = p_match_id and status in ('waiting', 'active');

    return jsonb_build_object(
      'ok', true, 'status', 'completed', 'matchId', p_match_id,
      'mode', v_m.match_type, 'stake', v_m.stake, 'players', v_players,
      'format', 'blitz',
      'winnerId', v_winner_id, 'winner', v_winner_name, 'draw', v_draw,
      'youWon', (v_winner_id = v_user),
      'scores', v_blitz_scores, 'wrongs', v_blitz_wrongs,
      'latencyMs', v_blitz_latency, 'answered', v_blitz_answered,
      'outcome', v_my_oc, 'delta', v_my_delta,
      'balance', v_my_balance, 'settled', v_my_settled,
      'breakdown', v_breakdown);
  end if;
  -- ============================================================
  -- END BLITZ BRANCH — everything below is the sudden-death settlement.
  -- ============================================================

  -- Per-player FACTS from the stored answers (never from the request).
  foreach v_human in array v_humans loop
    select coalesce(count(*) filter (where is_correct), 0)::int,
           count(*)::int
      into v_score, v_ans
    from public.competitive_match_answers
    where match_id = p_match_id and player_id = v_human;

    v_scores := jsonb_set(v_scores, array[v_human::text], to_jsonb(v_score));
    v_answered := jsonb_set(v_answered, array[v_human::text], to_jsonb(v_ans));
    v_total_answers := v_total_answers + v_ans;
    if v_ans > 0 then v_answered_humans := v_answered_humans + 1; end if;
    if v_score > v_max then
      v_max := v_score; v_at_max := 1;
    elsif v_score = v_max then
      v_at_max := v_at_max + 1;
    end if;
  end loop;

  -- Nobody played -> abandon. No coins move, no history written.
  if v_total_answers = 0 then
    update public.competitive_matches
      set status = 'abandoned', completed_at = now(),
          outcome = jsonb_build_object('status', 'abandoned')
      where id = p_match_id;
    return jsonb_build_object('ok', true, 'status', 'abandoned',
                              'error', 'MATCH_ABANDONED', 'matchId', p_match_id);
  end if;

  -- Determine the winner from answered humans only.
  --   Tutor bot (v60): the tutor answers its single sudden-death question by a
  --     skill roll, then settles like a fair human duel (correct > wrong =
  --     Draw; silence = Draw/no coins).
  --   Solo/House game: the player wins iff they answered >= 1 correctly.
  --   Full human duel: unique max answer count wins; tie => draw.
  if v_m.opponent_bot is not null and v_human_count = 1 then
    v_bot_name := case v_m.opponent_bot
                    when 'apollo' then 'Prof. Apollo'
                    when 'zainab' then 'Nurse Zainab'
                    else 'The House'
                  end;
    v_bot_skill := case v_m.opponent_bot
                     when 'apollo' then 0.78
                     when 'zainab' then 0.62
                     else 0.55
                   end;
    -- The tutor answers for real: a skill roll decides its lone sudden-death
    -- answer. (Computed once; the completed-match early return makes replays
    -- read the stored verdict, so this never re-rolls.)
    v_bot_correct := random()::numeric < v_bot_skill;

    if (v_answered ->> v_humans[1]::text)::int = 0 then
      v_draw := true;                                  -- human never played
    elsif (v_scores ->> v_humans[1]::text)::int
          > (case when v_bot_correct then 1 else 0 end) then
      v_winner_id := v_humans[1];                       -- human beat the tutor
    elsif (v_scores ->> v_humans[1]::text)::int
          < (case when v_bot_correct then 1 else 0 end) then
      v_winner_id := null;                              -- tutor wins (no account)
    else
      v_draw := true;                                   -- both right / both wrong
    end if;
  elsif v_human_count = 1 then
    if v_max >= 1 then
      v_winner_id := v_humans[1];
    end if;
  elsif v_answered_humans = v_human_count then
    if v_at_max = 1 and v_max >= 1 then
      foreach v_human in array v_humans loop
        if (v_scores ->> v_human::text)::int = v_max then
          v_winner_id := v_human;
          exit;
        end if;
      end loop;
    else
      v_draw := true;
    end if;
  elsif v_max >= 1 then
    foreach v_human in array v_humans loop
      if (v_answered ->> v_human::text)::int > 0
         and (v_scores ->> v_human::text)::int = v_max then
        v_winner_id := v_human;
        exit;
      end if;
    end loop;
  end if;

  -- Per-player settlements (deterministic).
  foreach v_human in array v_humans loop
    v_score := (v_scores ->> v_human::text)::int;
    v_ans := (v_answered ->> v_human::text)::int;
    v_delta := 0; v_oc := 'draw';
    if v_human = v_winner_id then
      v_delta := v_stake_gain; v_oc := 'win';
    elsif v_draw then
      v_delta := 0; v_oc := 'draw';
    elsif v_ans = 0 then
      v_delta := 0; v_oc := 'draw';           -- forfeited: pays/earns nothing
    else
      v_delta := -v_m.stake; v_oc := 'loss';
    end if;
    v_deltas := jsonb_set(v_deltas, array[v_human::text], to_jsonb(v_delta));
    v_outcomes := jsonb_set(v_outcomes, array[v_human::text], to_jsonb(v_oc));
  end loop;

  if v_winner_id is not null then
    select coalesce(cp.display_name, 'Rival Scholar') into v_winner_name
    from public.community_profiles cp where cp.id = v_winner_id;
  elsif not v_draw then
    v_winner_name := 'The House';
  else
    v_winner_name := 'Draw';
  end if;

  -- A tutor that won the duel is the named winner in the verdict.
  if v_m.opponent_bot is not null and v_winner_id is null and not v_draw then
    v_winner_name := v_bot_name;
  end if;

  -- Apply coins (per-player unique client_request_id => no double pay even on a
  -- replayed settle pass), write history + stats, build the verdict.
  foreach v_human in array v_humans loop
    v_delta := (v_deltas ->> v_human::text)::int;
    v_oc := v_outcomes ->> v_human::text;
    v_ans := (v_answered ->> v_human::text)::int;
    v_settled := false; v_bal := null;

    v_req := md5(v_match_key || ':' || v_human::text)::uuid;
    if v_delta <> 0 then
      v_res := public._sc_apply(
        v_human, v_delta,
        case when v_delta > 0 then 'duel_win' else 'duel_loss' end,
        'duel',
        case when v_delta > 0 then 'earn' else 'spend' end,
        'competitive_match', p_match_id::text,
        jsonb_build_object('mode', v_m.match_type, 'stake', v_m.stake,
                           'match_id', p_match_id::text, 'outcome', v_oc),
        v_req);
      if coalesce((v_res ->> 'ok')::boolean, false) then
        v_settled := true;
        v_bal := v_res ->> 'balanceAfter';
      end if;
    end if;

    -- Opponent identity for the duels history row (same masking as finalize_duel).
    if v_human = v_m.creator_id then
      v_opp_id := v_m.opponent_id;
      if v_opp_id is null then
        v_opp := coalesce(v_bot_name, 'The House');
      else
        select coalesce(cp.display_name, 'Rival Scholar') into v_opp
        from public.community_profiles cp where cp.id = v_opp_id;
      end if;
    else
      v_opp_id := v_m.creator_id;
      select coalesce(cp.display_name, 'Rival Scholar') into v_opp
      from public.community_profiles cp where cp.id = v_opp_id;
    end if;

    insert into public.duels
      (user_id, opponent, opponent_id, mode, stake, outcome, delta,
       transaction_type, client_request_id)
    values
      (v_human, v_opp, v_opp_id, v_m.match_type, v_m.stake, v_oc,
       v_delta, case when v_oc = 'win' or v_oc = 'loss' then 'duel' else 'duel_draw' end,
       v_req);

    -- Verified competitive stats ONLY for a fully-played HUMAN duel (a tutor /
    -- the House pays SC but earns no verified wins) AND only for players who
    -- actually battled.
    if v_m.opponent_id is not null and v_ans > 0
       and v_answered_humans = v_human_count then
      insert into public.competitive_stats
        (user_id, competitive_matches, competitive_wins,
         one_v_one_matches, one_v_one_wins,
         three_v_three_matches, three_v_three_wins,
         last_match_at, updated_at)
      values
        (v_human, 1, case when v_oc = 'win' then 1 else 0 end,
         case when v_m.match_type = 'duel' then 1 else 0 end,
         case when v_m.match_type = 'duel' and v_oc = 'win' then 1 else 0 end,
         case when v_m.match_type = 'triple' then 1 else 0 end,
         case when v_m.match_type = 'triple' and v_oc = 'win' then 1 else 0 end,
         now(), now())
      on conflict (user_id) do update set
        competitive_matches   = public.competitive_stats.competitive_matches + 1,
        competitive_wins      = public.competitive_stats.competitive_wins
                                  + (case when v_oc = 'win' then 1 else 0 end),
        one_v_one_matches     = public.competitive_stats.one_v_one_matches
                                  + (case when v_m.match_type = 'duel' then 1 else 0 end),
        one_v_one_wins        = public.competitive_stats.one_v_one_wins
                                  + (case when v_m.match_type = 'duel' and v_oc = 'win' then 1 else 0 end),
        three_v_three_matches = public.competitive_stats.three_v_three_matches
                                  + (case when v_m.match_type = 'triple' then 1 else 0 end),
        three_v_three_wins    = public.competitive_stats.three_v_three_wins
                                  + (case when v_m.match_type = 'triple' and v_oc = 'win' then 1 else 0 end),
        last_match_at = now(),
        updated_at = now();
    end if;

    v_breakdown := v_breakdown || jsonb_build_object(
      'playerId', v_human, 'name', v_opp, 'result', v_oc,
      'delta', v_delta, 'settled', v_settled,
      'score', v_score);

    if v_human = v_user then
      v_my_delta := v_delta; v_my_oc := v_oc;
      v_my_settled := v_settled; v_my_balance := v_bal;
    end if;

    perform public.refresh_duel_risk(v_human);
  end loop;

  -- Add the tutor to the breakdown so the result screen names the opponent.
  if v_m.opponent_bot is not null and v_human_count = 1 then
    v_breakdown := v_breakdown || jsonb_build_object(
      'playerId', null, 'name', v_bot_name, 'isBot', true,
      'result', case when v_draw then 'draw'
                     when v_winner_id is null then 'win'
                     else 'loss' end,
      'delta', 0, 'settled', true,
      'score', case when v_bot_correct then 1 else 0 end);
  end if;

  update public.competitive_matches
    set status = 'completed', completed_at = now(), winner_id = v_winner_id,
        outcome = jsonb_build_object(
          'status', 'completed', 'winnerId', v_winner_id, 'winner', v_winner_name,
          'opponentBot', v_m.opponent_bot,
          'draw', v_draw, 'breakdown', v_breakdown)
    where id = p_match_id and status in ('waiting', 'active');

  return jsonb_build_object(
    'ok', true, 'status', 'completed', 'matchId', p_match_id,
    'mode', v_m.match_type, 'stake', v_m.stake, 'players', v_players,
    'opponentBot', v_m.opponent_bot,
    'winnerId', v_winner_id, 'winner', v_winner_name, 'draw', v_draw,
    'youWon', (v_winner_id = v_user),
    'outcome', v_my_oc, 'delta', v_my_delta,
    'balance', v_my_balance, 'settled', v_my_settled,
    'breakdown', v_breakdown);
end;
$function$


-- consume_course_quota
CREATE OR REPLACE FUNCTION public.consume_course_quota(p_user_id uuid, p_course_key text, p_count integer DEFAULT 10, p_is_premium boolean DEFAULT false)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare
  clamped integer;
  rec public.user_course_quota;
  in_cooldown boolean;
  new_rounds integer;
begin
  -- Server-side clamp: this is the ONLY place counts are trusted.
  if p_is_premium then
    clamped := greatest(10, least(30, coalesce(p_count, 10)));
  else
    clamped := 10; -- FREE: exactly one 10-question round.
  end if;

  select * into rec from public.user_course_quota
   where user_id = p_user_id and course_key = p_course_key;

-- In cooldown? (free users only; premium never has a window)
   if not p_is_premium and rec is not null
      and rec.window_expires_at is not null
      and now() < rec.window_expires_at then
     return jsonb_build_object(
       'allowed', false,
       'premium', false,
       'questions_remaining', 0,
       'round_completed', false,
       'rounds_completed', rec.rounds_completed,
       'window_expires_at', rec.window_expires_at,
       'cooldown_remaining_seconds', greatest(0, floor(extract(epoch from (rec.window_expires_at - now())))),
       'is_ready', false
     );
   end if;

   new_rounds := coalesce(rec.rounds_completed, 0) + 1;

   -- Premium: track rounds but never cooldown.
   if p_is_premium then
     insert into public.user_course_quota (user_id, course_key, questions_used, rounds_completed, last_round_completed_at, window_expires_at)
     values (p_user_id, p_course_key, clamped, new_rounds, now(), null)
     on conflict (user_id, course_key) do update set
       questions_used = public.user_course_quota.questions_used + clamped,
       rounds_completed = public.user_course_quota.rounds_completed + 1,
       last_round_completed_at = now(),
       window_expires_at = null,
       updated_at = now();
     return jsonb_build_object(
       'allowed', true,
       'premium', true,
       'questions_remaining', null,
       'round_completed', true,
       'rounds_completed', new_rounds,
       'window_expires_at', null,
       'cooldown_remaining_seconds', 0,
       'is_ready', true
     );
   end if;

   -- FREE: reserve the 10-question round + start the 30-minute cooldown.
   insert into public.user_course_quota (user_id, course_key, questions_used, rounds_completed, last_round_completed_at, window_expires_at)
   values (p_user_id, p_course_key, clamped, new_rounds, now(), now() + interval '30 minutes')
   on conflict (user_id, course_key) do update set
     questions_used = clamped,
     rounds_completed = public.user_course_quota.rounds_completed + 1,
     last_round_completed_at = now(),
     window_expires_at = now() + interval '30 minutes',
     updated_at = now();

   return jsonb_build_object(
     'allowed', true,
     'premium', false,
     'questions_remaining', 0,
     'round_completed', true,
     'rounds_completed', new_rounds,
     'window_expires_at', (now() + interval '30 minutes'),
     'cooldown_remaining_seconds', 1800,
     'is_ready', false
   );
end;
$function$


-- consume_course_quota
CREATE OR REPLACE FUNCTION public.consume_course_quota(p_user_id uuid, p_course_key text, p_count integer DEFAULT 10, p_is_premium boolean DEFAULT false, p_request_id uuid DEFAULT NULL::uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare
  clamped integer;
  rec public.user_course_quota;
  new_rounds integer;
  cooldown_started timestamptz;
begin
  -- Serialize concurrent calls for the SAME user+course. Two simultaneous
  -- requests can no longer both read "not in cooldown" before either writes.
  -- The advisory lock is released automatically when the tx commits/rolls back.
  perform pg_advisory_xact_lock(
    hashtext(coalesce(p_user_id::text, '') || '|' || coalesce(p_course_key, ''))
  );

  select * into rec from public.user_course_quota
   where user_id = p_user_id and course_key = p_course_key;

  -- Idempotency: the SAME request id replayed must never re-charge. If the
  -- row's last_round_id matches, return the recorded outcome (replayed=true).
  if p_request_id is not null and rec is not null and rec.last_round_id = p_request_id then
    return jsonb_build_object(
      'allowed', true,
      'premium', (rec.window_expires_at is null),
      'questions_remaining', 0,
      'round_completed', true,
      'rounds_completed', rec.rounds_completed,
      'window_expires_at', rec.window_expires_at,
      'cooldown_started_at', rec.cooldown_started_at,
      'cooldown_remaining_seconds',
        case when rec.window_expires_at is null then 0
             else greatest(0, floor(extract(epoch from (rec.window_expires_at - now()))))
        end,
      'is_ready', (rec.window_expires_at is null) or (now() >= rec.window_expires_at),
      'replayed', true
    );
  end if;

  -- Server-side clamp: this is the ONLY place counts are trusted.
  if p_is_premium then
    clamped := greatest(10, least(30, coalesce(p_count, 10)));
  else
    clamped := 10; -- FREE: exactly one 10-question round.
  end if;

  -- In cooldown? (free users only; premium never has a window)
  if not p_is_premium and rec is not null
     and rec.window_expires_at is not null
     and now() < rec.window_expires_at then
    return jsonb_build_object(
      'allowed', false,
      'premium', false,
      'questions_remaining', 0,
      'round_completed', false,
      'rounds_completed', rec.rounds_completed,
      'window_expires_at', rec.window_expires_at,
      'cooldown_started_at', rec.cooldown_started_at,
      'cooldown_remaining_seconds', greatest(0, floor(extract(epoch from (rec.window_expires_at - now())))),
      'is_ready', false
    );
  end if;

  new_rounds := coalesce(rec.rounds_completed, 0) + 1;

  -- Premium: track rounds but never cooldown.
  if p_is_premium then
    insert into public.user_course_quota (user_id, course_key, questions_used, rounds_completed, last_round_completed_at, window_expires_at, cooldown_started_at, last_round_id)
    values (p_user_id, p_course_key, clamped, new_rounds, now(), null, null, p_request_id)
    on conflict (user_id, course_key) do update set
      questions_used = public.user_course_quota.questions_used + clamped,
      rounds_completed = public.user_course_quota.rounds_completed + 1,
      last_round_completed_at = now(),
      window_expires_at = null,
      cooldown_started_at = null,
      last_round_id = coalesce(p_request_id, public.user_course_quota.last_round_id),
      updated_at = now();
    return jsonb_build_object(
      'allowed', true,
      'premium', true,
      'questions_remaining', null,
      'round_completed', true,
      'rounds_completed', new_rounds,
      'window_expires_at', null,
      'cooldown_started_at', null,
      'cooldown_remaining_seconds', 0,
      'is_ready', true,
      'replayed', false
    );
  end if;

  -- FREE: reserve the 10-question round + start the 30-MIN cooldown.
  -- Cooldown begins at launch (reservation = the charge). cooldown_started_at
  -- records the exact backend moment a new cooldown window was opened.
  cooldown_started := now();

  insert into public.user_course_quota (user_id, course_key, questions_used, rounds_completed, last_round_completed_at, window_expires_at, cooldown_started_at, last_round_id)
  values (p_user_id, p_course_key, clamped, new_rounds, cooldown_started, cooldown_started + interval '30 minutes', cooldown_started, p_request_id)
  on conflict (user_id, course_key) do update set
    questions_used = clamped,
    rounds_completed = public.user_course_quota.rounds_completed + 1,
    last_round_completed_at = cooldown_started,
    window_expires_at = cooldown_started + interval '30 minutes',
    cooldown_started_at = cooldown_started,
    last_round_id = coalesce(p_request_id, public.user_course_quota.last_round_id),
    updated_at = now();

  return jsonb_build_object(
    'allowed', true,
    'premium', false,
    'questions_remaining', 0,
    'round_completed', true,
    'rounds_completed', new_rounds,
    'window_expires_at', (cooldown_started + interval '30 minutes'),
    'cooldown_started_at', cooldown_started,
    'cooldown_remaining_seconds', 1800,
    'is_ready', false,
    'replayed', false
  );
end;
$function$


-- conversion_events_prune
CREATE OR REPLACE FUNCTION public.conversion_events_prune(p_days integer DEFAULT 180)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
declare
  v_days integer := greatest(1, coalesce(p_days, 180));
  v_deleted integer := 0;
  v_batch integer;
begin
  loop
    with doomed as (
      delete from public.conversion_events
       where id in (
         select id from public.conversion_events
          where created_at < now() - make_interval(days => v_days)
          order by id
          limit 1000
       )
      returning 1
    )
    select count(*) into v_batch from doomed;
    v_deleted := v_deleted + coalesce(v_batch, 0);
    exit when coalesce(v_batch, 0) = 0;
  end loop;
  return jsonb_build_object('ok', true, 'deleted', v_deleted, 'retention_days', v_days);
end;
$function$


-- cosmetic_catalog
CREATE OR REPLACE FUNCTION public.cosmetic_catalog()
 RETURNS jsonb
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  select jsonb_build_object(
    'ok', true,
    'items', coalesce((
      select jsonb_agg(jsonb_build_object(
               'sku', mp.sku,
               'title', mp.title,
               'description', mp.description,
               'slot', mp.slot,
               'scPrice', mp.sc_price,
               'config', coalesce(mp.cosmetic_config, '{}'::jsonb))
             order by mp.sc_price asc, mp.title asc)
        from public.marketplace_products mp
       where mp.kind = 'cosmetic'
         and mp.is_published
         and not mp.is_archived
    ), '[]'::jsonb)
  );
$function$


-- cosmetic_equip
CREATE OR REPLACE FUNCTION public.cosmetic_equip(p_sku text, p_equipped boolean DEFAULT true)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare
  v_me uuid := auth.uid();
  v_slot text;
begin
  if v_me is null then
    return jsonb_build_object('ok', false, 'error', 'UNAUTHENTICATED');
  end if;

  select uc.slot into v_slot
    from public.user_cosmetics uc
   where uc.user_id = v_me and uc.sku = p_sku;
  if v_slot is null then
    return jsonb_build_object('ok', false, 'error', 'NOT_OWNED');
  end if;

  if p_equipped is not true then
    update public.user_cosmetics set equipped = false
     where user_id = v_me and sku = p_sku;
    return jsonb_build_object('ok', true, 'sku', p_sku, 'equipped', false);
  end if;

  update public.user_cosmetics set equipped = false
   where user_id = v_me and slot = v_slot and sku <> p_sku;
  update public.user_cosmetics set equipped = true
   where user_id = v_me and sku = p_sku;

  return jsonb_build_object('ok', true, 'sku', p_sku, 'equipped', true);
end;
$function$


-- cosmetic_purchase
CREATE OR REPLACE FUNCTION public.cosmetic_purchase(p_sku text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare
  v_me uuid := auth.uid();
  v_prod public.marketplace_products;
  v_owned boolean;
  v_request uuid;
  v_result jsonb;
  v_balance int;
begin
  if v_me is null then
    return jsonb_build_object('ok', false, 'error', 'UNAUTHENTICATED');
  end if;
  if p_sku is null or btrim(p_sku) = '' then
    return jsonb_build_object('ok', false, 'error', 'INVALID_SKU');
  end if;

  select * into v_prod
    from public.marketplace_products
   where sku = p_sku
     and kind = 'cosmetic'
     and is_published
     and not is_archived;
  if v_prod.id is null then
    return jsonb_build_object('ok', false, 'error', 'NOT_FOUND');
  end if;

  select exists (select 1 from public.user_cosmetics
                  where user_id = v_me and sku = p_sku) into v_owned;
  if v_owned then
    return jsonb_build_object('ok', false, 'error', 'ALREADY_OWNED');
  end if;

  -- DETERMINISTIC. Two taps, two tabs, or a retried request all collapse onto
  -- one ledger key, so _sc_apply's own idempotency makes the second attempt a
  -- no-op instead of a second debit.
  v_request := md5('cosmetic:' || p_sku || ':' || v_me::text)::uuid;

  v_result := public._sc_apply(
    v_me,
    -v_prod.sc_price,               -- negative = a debit
    'crown_purchase',
    'cosmetic',
    'cosmetic',
    'cosmetic',
    p_sku,
    jsonb_build_object('sku', p_sku, 'slot', v_prod.slot, 'title', v_prod.title),
    v_request
  );

  if v_result is null or coalesce((v_result ->> 'ok')::boolean, false) is not true then
    return jsonb_build_object(
      'ok', false,
      'error', coalesce(v_result ->> 'error', 'PURCHASE_FAILED'),
      'balance', coalesce((v_result ->> 'balance')::int,
                          (select p.smart_coins from public.profiles p where p.id = v_me))
    );
  end if;

  insert into public.user_cosmetics (user_id, sku, slot, equipped, sc_price)
  values (v_me, p_sku, v_prod.slot, true, v_prod.sc_price)
  on conflict (user_id, sku) do nothing;

  v_balance := coalesce((v_result ->> 'balance')::int,
                        (select p.smart_coins from public.profiles p where p.id = v_me));

  -- Buying auto-equips, which is what "I paid for it" means. The one-per-slot
  -- index guarantees this never leaves two equipped.
  update public.user_cosmetics
     set equipped = false
   where user_id = v_me and slot = v_prod.slot and sku <> p_sku;
  update public.user_cosmetics
     set equipped = true
   where user_id = v_me and sku = p_sku;

  return jsonb_build_object(
    'ok', true,
    'sku', p_sku,
    'equipped', true,
    'balance', v_balance,
    -- true when _sc_apply recognised the request as a replay, so the client
    -- can say "already yours" instead of implying a fresh charge.
    'replay', coalesce((v_result ->> 'replay')::boolean, false)
  );
end;
$function$


-- create_competitive_match
CREATE OR REPLACE FUNCTION public.create_competitive_match(p_mode text, p_stake integer, p_opponent_id uuid DEFAULT NULL::uuid, p_format text DEFAULT 'sudden_death'::text, p_bot text DEFAULT NULL::text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare
  v_user uuid := auth.uid();
  v_prof public.profiles%rowtype;
  v_match_id uuid;
  v_existing uuid;
  v_qids jsonb;
  v_questions jsonb;
  v_count int := 1;
  v_wants int[] := array[8, 12, 12, 8];
  v_ids text[];
  v_opp uuid := p_opponent_id;
  v_bot text := null;
begin
  if v_user is null then
    return jsonb_build_object('ok', false, 'error', 'UNAUTHENTICATED');
  end if;

  select * into v_prof from public.profiles where id = v_user;
  if v_prof.id is null then
    return jsonb_build_object('ok', false, 'error', 'NO_PROFILE');
  end if;
  if not v_prof.is_activated then
    return jsonb_build_object('ok', false, 'error', 'NOT_ACTIVATED',
                              'balance', coalesce(v_prof.smart_coins, 0));
  end if;

  if p_mode not in ('duel', 'triple') then
    return jsonb_build_object('ok', false, 'error', 'INVALID_MODE');
  end if;
  if p_stake not in (1, 2, 5, 10, 20) then
    return jsonb_build_object('ok', false, 'error', 'INVALID_STAKE');
  end if;
  if p_format not in ('sudden_death', 'blitz') then
    return jsonb_build_object('ok', false, 'error', 'INVALID_FORMAT');
  end if;

  -- Tutor bots are the NON-BLITZ 1v1 sudden-death opponents only.
  if p_bot is not null then
    if p_format <> 'sudden_death' or p_mode <> 'duel' then
      return jsonb_build_object('ok', false, 'error', 'BOTS_ARE_1V1');
    end if;
    if p_bot not in ('house', 'apollo', 'zainab') then
      return jsonb_build_object('ok', false, 'error', 'INVALID_BOT');
    end if;
    v_bot := p_bot;
    v_opp := null;   -- a bot match has no human opponent id
  end if;

  if v_opp = v_user then
    return jsonb_build_object('ok', false, 'error', 'INVALID_OPPONENT');
  end if;
  -- Blitz is the 1v1 DUEL LOBBY format: human opponent required, duel only.
  if p_format = 'blitz' then
    if p_mode <> 'duel' then
      return jsonb_build_object('ok', false, 'error', 'BLITZ_IS_1V1');
    end if;
    if v_opp is null then
      return jsonb_build_object('ok', false, 'error', 'HUMAN_DUEL_ONLY');
    end if;
  end if;

  -- The wager is only MOVED at settlement, but the party must be solvent to
  -- enter the hall.
  if coalesce(v_prof.smart_coins, 0) < p_stake then
    return jsonb_build_object('ok', false, 'error', 'INSUFFICIENT_SC',
                              'balance', coalesce(v_prof.smart_coins, 0));
  end if;

  -- Blitz uses the 40-question demo board; sudden-death stays 1 question.
  if p_format = 'blitz' then
    v_count := 40;
  end if;

  -- De-duplicate racing creation (v38 semantics, now format + bot aware): the
  -- two human clients both call create at the same instant; the first owns the
  -- match and the second receives the SAME match + SAME sequence. A tutor match
  -- is de-duped per bot identity so two different tutors are two matches.
  select cm.id into v_existing
  from public.competitive_matches cm
  where cm.status in ('waiting', 'active')
    and cm.match_type = p_mode
    and cm.stake = p_stake
    and cm.format = p_format
    and cm.opponent_bot is not distinct from v_bot
    and cm.created_at > now() - interval '10 minutes'
    and (
      (cm.creator_id = v_user and cm.opponent_id is not distinct from v_opp)
      or (v_opp is not null and cm.creator_id = v_opp and cm.opponent_id = v_user)
    )
  order by cm.created_at desc
  limit 1;

  if v_existing is not null then
    v_questions := public._cm_serve_questions(
      (select cm.question_ids from public.competitive_matches cm where cm.id = v_existing));
    if v_questions is null then
      return jsonb_build_object('ok', false, 'error', 'MATCH_TAMPERED');
    end if;
    return jsonb_build_object('ok', true, 'replay', true, 'matchId', v_existing,
                              'framework', 'NMCN', 'format', p_format,
                              'opponentBot', v_bot,
                              'questionCount', jsonb_array_length(v_questions),
                              'questions', v_questions);
  end if;

  -- SERVER-SIDE balanced selection for blitz: fixed difficulty split + random
  -- subject-block walk (spread), then stored identically for BOTH players.
  -- sudden-death keeps the v38 pure-random single pick.
  if p_format = 'blitz' then
    v_ids := array(
      select z.id
      from (
        select c.id,
               c.diff_rank,
               (floor(random() * 1000000000))::int as sub_key,
               (floor(random() * 1000000000))::int as within_subject,
               row_number() over (
                 partition by c.diff_rank order by c.id
               ) as rn_by_diff
        from (
          select q.id,
                 case lower(coalesce(q.difficulty, ''))
                   when 'easy' then 0
                   when 'moderate' then 1
                   when 'hard' then 2
                   when 'expert' then 3
                   else 0
                 end as diff_rank
          from public.questions q
          where q.exam_framework = 'NMCN'
            and q.is_active
            and q.question_text is not null
            and q.correct_answer is not null
            and q.options is not null
            and jsonb_typeof(q.options) = 'array'
            and jsonb_array_length(q.options) >= 2
        ) c
      ) z
      left join (
        select t.fill_rank, t.want
        from (values (0, 8), (1, 12), (2, 12), (3, 8)) as t(fill_rank, want)
      ) t on t.fill_rank = z.diff_rank
      order by
        (case when z.rn_by_diff <= coalesce(t.want, 0) then 0 else 1 end),
        z.sub_key,
        z.within_subject
      limit v_count
    );
    v_qids := (
      select coalesce(jsonb_agg(x.id::text order by x.ord), '[]'::jsonb)
      from unnest(v_ids) with ordinality as x(id, ord)
    );
  else
    v_qids := (
      select coalesce(jsonb_agg(x.id::text), '[]'::jsonb)
      from (
        select q.id
        from public.questions q
        where q.exam_framework = 'NMCN'
          and q.is_active
          and q.question_text is not null
          and q.correct_answer is not null
          and q.options is not null
          and jsonb_typeof(q.options) = 'array'
          and jsonb_array_length(q.options) >= 2
        order by random()
        limit v_count
      ) x
    );
  end if;

  if v_qids is null or jsonb_array_length(v_qids) < 1 then
    return jsonb_build_object('ok', false, 'error', 'NO_NMCN_CANDIDATES');
  end if;

  v_questions := public._cm_serve_questions(v_qids);
  if v_questions is null then
    return jsonb_build_object('ok', false, 'error', 'NO_VALID_QUESTIONS');
  end if;

  insert into public.competitive_matches
    (match_type, stake, status, framework, format, creator_id, opponent_id,
     opponent_bot, question_ids, question_count)
  values
    (p_mode, p_stake,
     case when p_format = 'blitz' then 'waiting' else 'active' end,
     'NMCN', p_format, v_user, v_opp, v_bot, v_qids, jsonb_array_length(v_qids))
  returning id into v_match_id;

  return jsonb_build_object('ok', true, 'replay', false, 'matchId', v_match_id,
                            'framework', 'NMCN', 'format', p_format,
                            'opponentBot', v_bot,
                            'questionCount', jsonb_array_length(v_qids),
                            'questions', v_questions);
end;
$function$


-- create_room
CREATE OR REPLACE FUNCTION public.create_room(p_name text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare
  v_user uuid := auth.uid();
  v_code text;
  v_room bigint;
begin
  if v_user is null then return jsonb_build_object('ok', false, 'error', 'UNAUTHENTICATED'); end if;
  if exists (select 1 from public.room_members where user_id = v_user) then
    return jsonb_build_object('ok', false, 'error', 'ALREADY_IN_ROOM');
  end if;

  v_code := upper(substr(replace(md5(gen_random_uuid()::text), '-', ''), 1, 6));

  insert into public.quiz_rooms (code, host_id, name)
  values (v_code, v_user, case when p_name is null or btrim(p_name) = ''
                               then 'Study Room' else btrim(p_name) end)
  returning id into v_room;

  insert into public.room_members (room_id, user_id)
  values (v_room, v_user);

  return jsonb_build_object('ok', true, 'roomId', v_room, 'code', v_code);
end;
$function$


-- create_squad
CREATE OR REPLACE FUNCTION public.create_squad(p_name text, p_code text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare
  v_user uuid := auth.uid();
  v_squad bigint;
  v_code text;
begin
  if v_user is null then return jsonb_build_object('ok', false, 'error', 'UNAUTHENTICATED'); end if;
  if p_name is null or btrim(p_name) = '' then return jsonb_build_object('ok', false, 'error', 'INVALID_NAME'); end if;
  if exists (select 1 from public.squad_members where user_id = v_user) then
    return jsonb_build_object('ok', false, 'error', 'ALREADY_IN_SQUAD');
  end if;

  -- A blank/absent code is auto-generated so a squad can NEVER own the empty
  -- string (which would be joinable with a blank input).
  if p_code is null or btrim(p_code) = '' then
    loop
      v_code := upper(substr(replace(md5(v_user::text || '-' || gen_random_uuid()::text), '-', ''), 1, 6));
      exit when not exists (select 1 from public.squads where code = v_code);
    end loop;
  else
    v_code := upper(btrim(p_code));
  end if;

  insert into public.squads (name, code, owner_id)
  values (btrim(p_name), v_code, v_user)
  returning id into v_squad;

  insert into public.squad_members (squad_id, user_id, role)
  values (v_squad, v_user, 'owner');

  return jsonb_build_object('ok', true, 'squadId', v_squad, 'code', v_code);
end;
$function$


-- credit_referral_bonus
CREATE OR REPLACE FUNCTION public.credit_referral_bonus()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare
  v_ref uuid;
begin
  if new.is_activated is not true or old.is_activated is true then
    return new;
  end if;

  select p.referrer_id into v_ref from public.profiles p where p.id = new.id;
  if v_ref is null then
    return new;
  end if;

  if not public._sc_faucets_enabled() then
    insert into public.referrals (referrer_id, referred_id, status, reward_sc, credited_at)
    values (v_ref, new.id, 'credited', 0, now())
    on conflict (referred_id) do nothing;
    return new;
  end if;

  insert into public.referrals (referrer_id, referred_id, status, reward_sc, credited_at)
  values (v_ref, new.id, 'credited', 15, now())
  on conflict (referred_id) do update
    set reward_sc = 15, credited_at = now(), status = 'credited';

  update public.profiles
     set smart_coins = coalesce(smart_coins, 0) + 15
   where id = v_ref;

  return new;
end;
$function$


-- duel_roster
CREATE OR REPLACE FUNCTION public.duel_roster(p_mode text DEFAULT 'duel'::text, p_stake integer DEFAULT 0, p_format text DEFAULT 'sudden_death'::text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare
  v_user uuid := auth.uid();
  v_players jsonb := '[]'::jsonb;
begin
  if v_user is null then
    return jsonb_build_object('ok', false, 'error', 'UNAUTHENTICATED');
  end if;

  select coalesce(jsonb_agg(obj order by created_at), '[]'::jsonb) into v_players
  from (
    select dw.created_at,
           jsonb_build_object(
             'userId', dw.user_id,
             'name', coalesce(cp.display_name, 'Scholar'),
             'stake', dw.stake,
             'createdAt', dw.created_at
           ) as obj
    from public.duel_waiting dw
    join public.community_profiles cp on cp.id = dw.user_id
    join public.profiles p on p.id = dw.user_id
    where dw.user_id <> v_user
      and dw.mode = p_mode
      and dw.format = p_format
      and (p_stake = 0 or dw.stake = p_stake)
      and p.is_activated
      and coalesce(p.smart_coins, 0) >= dw.stake
      and exists (
        select 1 from public.subscriptions s
        where s.user_id = dw.user_id
          and s.status = 'active'
          and coalesce(s.expires_at, s.grace_until) > now()
      )
    order by dw.created_at asc
    limit 30
  ) r;

  return jsonb_build_object('ok', true, 'mode', p_mode, 'stake', p_stake,
                            'format', p_format, 'players', v_players);
end;
$function$


-- evaluate_achievements
CREATE OR REPLACE FUNCTION public.evaluate_achievements()
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare
  v_user uuid := auth.uid();
  v_stats public.player_stats%rowtype;
  v_comp integer;
  v_daily boolean;
  v_streak integer;
  v_rows bigint;
  v_new jsonb := '[]'::jsonb;
  v_ach record;
  v_met boolean := false;
  v_type text;
  v_target numeric := 0;
begin
  if v_user is null then
    return jsonb_build_object('ok', false, 'error', 'UNAUTHENTICATED');
  end if;

  select * into v_stats from public.player_stats where user_id = v_user;
  select (coalesce(one_v_one_wins, 0) + coalesce(three_v_three_wins, 0))
    into v_comp from public.competitive_stats where user_id = v_user;
  select exists (select 1 from public.daily_challenge
                  where user_id = v_user and challenge_date = current_date
                    and completed = true)
    into v_daily;
  select coalesce(streak, 0) into v_streak from public.profiles where id = v_user;

  for v_ach in
    select a.* from public.achievements a order by a.id
  loop
    if exists (
      select 1 from public.user_achievements ua
      where ua.user_id = v_user and ua.achievement_id = v_ach.id
    ) then
      continue;
    end if;

    -- Sub-block keeps per-iteration scratch in its own scope; the result
    -- (v_met) is an OUTER variable so it stays visible after `end`.
    v_met := false;
    v_type := v_ach.criteria ->> 'type';
    v_target := coalesce((v_ach.criteria ->> 'count')::numeric,
                         (v_ach.criteria ->> 'min')::numeric,
                         (v_ach.criteria ->> 'win')::numeric, 0);
    case v_type
      when 'quizzes' then
        v_met := (select count(*) from public.quiz_results qr where qr.user_id = v_user) >= v_target;
      when 'questions' then
        v_met := coalesce(v_stats.correct_answers, 0) >= v_target;
      when 'streak' then
        -- client 'double-digits' is a per-round correct-streak (no server
        -- per-answer store) — server awards only the day-streak variant to
        -- stay honest; the wall may still mark others 'met' for display.
        if v_ach.key like 'streak-%' then
          v_met := v_streak >= v_target;
        end if;
      when 'duels' then
        v_met := v_comp >= v_target;
      when 'daily_goal' then
        v_met := v_daily;
      else
        -- narrator/fun criteria (speed, all_wrong, time_of_day, come_back,
        -- subject streaks, identity tiers) have no server-side per-answer
        -- fact store — LEFT UNAWARDED rather than client-trusted.
        v_met := false;
    end case;

    if v_met then
      insert into public.user_achievements (user_id, achievement_id)
      values (v_user, v_ach.id)
      on conflict (user_id, achievement_id) do nothing;
      if found then
        v_new := v_new || jsonb_build_object(
          'key', v_ach.key, 'name', v_ach.name, 'emoji', v_ach.emoji,
          'narrator', v_ach.narrator, 'category', v_ach.category);
      end if;
    end if;
  end loop;

  select count(*) into v_rows
    from public.user_achievements where user_id = v_user;

  return jsonb_build_object('ok', true, 'unlocked', v_new,
                            'total', v_rows, 'stats',
                            jsonb_build_object('correctAnswers', coalesce(v_stats.correct_answers, 0),
                                               'duelWins', v_comp, 'streak', v_streak,
                                               'dailyGoalDone', v_daily));
end;
$function$


-- finalize_duel
CREATE OR REPLACE FUNCTION public.finalize_duel(p_mode text, p_opponent_id uuid DEFAULT NULL::uuid, p_stake integer DEFAULT 0, p_won boolean DEFAULT false, p_client_request_id uuid DEFAULT NULL::uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare
  v_user uuid := auth.uid();
  v_prof public.profiles%rowtype;
  v_tier text;
  v_players integer;
  v_amount integer;
  v_tx text;
  v_res jsonb;
  v_opp text;
  v_duel_id bigint;
  v_bal integer;
  v_delta integer;
begin
  if v_user is null then
    return jsonb_build_object('ok', false, 'error', 'UNAUTHENTICATED');
  end if;

  select * into v_prof from public.profiles where id = v_user;
  if v_prof.id is null then
    return jsonb_build_object('ok', false, 'error', 'NO_PROFILE');
  end if;

  if not v_prof.is_activated then
    return jsonb_build_object('ok', false, 'error', 'NOT_ACTIVATED',
                              'balance', coalesce(v_prof.smart_coins, 0));
  end if;

  -- Strict whitelist — the client can never choose stake/mode freely.
  if p_mode not in ('duel', 'triple') then
    return jsonb_build_object('ok', false, 'error', 'INVALID_MODE');
  end if;
  if p_stake not in (1, 2, 5, 10, 20) then
    return jsonb_build_object('ok', false, 'error', 'INVALID_STAKE');
  end if;
  if p_opponent_id = v_user then
    return jsonb_build_object('ok', false, 'error', 'INVALID_OPPONENT');
  end if;

  -- RISK GATE (Phase 5): frozen accounts cannot duel today. Re-evaluated on
  -- every settlement via refresh_duel_risk AFTER the gate, so a frozen user
  -- that cools down re-opens automatically.
  select risk_tier into v_tier
    from public.competitive_stats
    where user_id = v_user;
  if v_tier = 'frozen' then
    return jsonb_build_object('ok', false, 'error', 'DUEL_FROZEN',
                              'riskTier', v_tier, 'balance', coalesce(v_prof.smart_coins, 0));
  end if;

  v_players := case when p_mode = 'triple' then 3 else 2 end;
  v_tx      := case when p_won then 'duel_win' else 'duel_loss' end;
  v_amount  := case when p_won then p_stake * (v_players - 1) else -p_stake end;

  -- Serialize duplicate submissions for the same client_request_id.
  if p_client_request_id is not null then
    perform pg_advisory_xact_lock(
      hashtext('finalize_duel:' || v_user::text || ':' || p_client_request_id::text));
  end if;

  -- Idempotency: an already-settled request returns the ORIGINAL result.
  if p_client_request_id is not null then
    select l.balance_after, d.delta
      into v_bal, v_delta
    from public.smart_coin_ledger l
    join public.duels d
      on d.user_id = v_user and d.client_request_id = p_client_request_id
    where l.client_request_id = p_client_request_id
    limit 1;
    if found then
      return jsonb_build_object('ok', true, 'replay', true,
                                'outcome', case when v_delta >= 0 then 'win' else 'loss' end,
                                'delta', v_delta, 'balance', v_bal, 'balanceAfter', v_bal);
    end if;
  end if;

  -- Atomic settlement (amount derived above; _sc_apply refuses a net debit
  -- below zero, idempotent on the same client_request_id as a second layer).
  v_res := public._sc_apply(
    v_user, v_amount,
    case when p_won then 'duel_win' else 'duel_loss' end,
    'duel', v_tx, 'duel', null,
    jsonb_build_object('mode', p_mode, 'opponent_id', p_opponent_id,
                       'stake', p_stake, 'won', p_won),
    p_client_request_id);

  if coalesce((v_res ->> 'ok')::boolean, false) is not true then
    return jsonb_build_object('ok', false, 'error', v_res ->> 'error',
                              'balance', coalesce(v_prof.smart_coins, 0));
  end if;

  -- Competitive stats only for HUMAN opponents (House = SC without verified wins).
  if p_opponent_id is not null then
    insert into public.competitive_stats
      (user_id, competitive_matches, competitive_wins,
       one_v_one_matches, one_v_one_wins,
       three_v_three_matches, three_v_three_wins,
       last_match_at, updated_at)
    values
      (v_user, 1, case when p_won then 1 else 0 end,
       case when p_mode = 'duel' then 1 else 0 end,
       case when p_mode = 'duel' and p_won then 1 else 0 end,
       case when p_mode = 'triple' then 1 else 0 end,
       case when p_mode = 'triple' and p_won then 1 else 0 end,
       now(), now())
    on conflict (user_id) do update set
      competitive_matches   = public.competitive_stats.competitive_matches + 1,
      competitive_wins      = public.competitive_stats.competitive_wins
                                + (case when p_won then 1 else 0 end),
      one_v_one_matches     = public.competitive_stats.one_v_one_matches
                                + (case when p_mode = 'duel' then 1 else 0 end),
      one_v_one_wins        = public.competitive_stats.one_v_one_wins
                                + (case when p_mode = 'duel' and p_won then 1 else 0 end),
      three_v_three_matches = public.competitive_stats.three_v_three_matches
                                + (case when p_mode = 'triple' then 1 else 0 end),
      three_v_three_wins    = public.competitive_stats.three_v_three_wins
                                + (case when p_mode = 'triple' and p_won then 1 else 0 end),
      last_match_at = now(),
      updated_at = now();
  end if;

  -- Opponent display name (identity masking via the public community view).
  if p_opponent_id is null then
    v_opp := 'The House';
  else
    select coalesce(cp.display_name, 'Rival Scholar') into v_opp
      from public.community_profiles cp
      where cp.id = p_opponent_id;
    if v_opp is null then v_opp := 'Rival Scholar'; end if;
  end if;

  -- History row.
  insert into public.duels
    (user_id, opponent, opponent_id, mode, stake, outcome, delta,
     transaction_type, client_request_id)
  values
    (v_user, v_opp, p_opponent_id, p_mode, p_stake,
     case when p_won then 'win' else 'loss' end,
     v_amount, v_tx, p_client_request_id)
  returning id into v_duel_id;

  -- Refresh the caller's risk profile after this settlement — a frozen user
  -- that keeps dueling stays cadence-capped; a cooled user re-opens next call.
  perform public.refresh_duel_risk(v_user);

  return jsonb_build_object('ok', true, 'duelId', v_duel_id, 'replay', false,
                            'outcome', case when p_won then 'win' else 'loss' end,
                            'delta', v_amount,
                            'balance', v_res ->> 'balanceAfter',
                            'balanceAfter', v_res ->> 'balanceAfter',
                            'competitive', p_opponent_id is not null);
end;
$function$


-- friend_list
CREATE OR REPLACE FUNCTION public.friend_list()
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare
  v_user uuid := auth.uid();
begin
  if v_user is null then
    return jsonb_build_object('ok', false, 'error', 'UNAUTHENTICATED');
  end if;

  return jsonb_build_object(
    'ok', true,
    'friends', coalesce((
      select jsonb_agg(obj order by lower(name))
        from (
          select distinct on (other_user)
                 obj,
                 other_user, name, rel_type, responded_at
            from (
              select case when r.user_id = v_user then r.target_id else r.user_id end as other_user,
                     r.rel_type,
                     r.responded_at,
                     public._person_pair_name(v_user,
                       case when r.user_id = v_user then r.target_id else r.user_id end) as name,
                     jsonb_build_object(
                       'userId', case when r.user_id = v_user then r.target_id else r.user_id end,
                       'name', public._person_pair_name(v_user,
                         case when r.user_id = v_user then r.target_id else r.user_id end),
                       'relType', r.rel_type,
                       'since', r.responded_at,
                       'online', coalesce(p.is_online, false),
                       'lastSeenAt', p.last_seen_at,
                       'smartCoins', coalesce(p.smart_coins, 0),
                       'streak', coalesce(p.streak, 0)) as obj
                from public.user_relationships r
                left join public.profiles p
                  on p.id = case when r.user_id = v_user then r.target_id else r.user_id end
               where r.status = 'accepted'
                 and (r.user_id = v_user or r.target_id = v_user)
                 and not public._blocked_between(v_user,
                       case when r.user_id = v_user then r.target_id else r.user_id end)
            ) s
           order by other_user, (rel_type = 'friend') desc, responded_at desc nulls last
        ) t
    ), '[]'::jsonb),
    'incoming', coalesce((
      select jsonb_agg(obj order by created_at)
        from (
          select jsonb_build_object(
                   'requestId', i.id,
                   'userId', i.user_id,
                   'name', public._person_pair_name(v_user, i.user_id),
                   'relType', i.rel_type,
                   'createdAt', i.created_at) as obj,
                 i.created_at
            from public.user_relationships i
           where i.status = 'pending'
             and i.target_id = v_user
             and not public._blocked_between(v_user, i.user_id)
        ) t
    ), '[]'::jsonb),
    'outgoing', coalesce((
      select jsonb_agg(obj order by created_at)
        from (
          select jsonb_build_object(
                   'requestId', i.id,
                   'userId', i.target_id,
                   'name', public._person_pair_name(v_user, i.target_id),
                   'relType', i.rel_type,
                   'createdAt', i.created_at) as obj,
                 i.created_at
            from public.user_relationships i
           where i.status = 'pending'
             and i.user_id = v_user
             and not public._blocked_between(v_user, i.target_id)
        ) t
    ), '[]'::jsonb),
    'blocks', coalesce((
      select jsonb_agg(jsonb_build_object(
               'userId', b.blocked_id,
               'name', public._person_pair_name(v_user, b.blocked_id)
             ) order by b.created_at desc)
        from public.user_blocks b
       where b.blocker_id = v_user
    ), '[]'::jsonb)
  );
end;
$function$


-- friend_search
CREATE OR REPLACE FUNCTION public.friend_search(p_query text DEFAULT NULL::text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare
  v_user uuid := auth.uid();
  v_q text := nullif(btrim(coalesce(p_query, '')), '');
begin
  if v_user is null then
    return jsonb_build_object('ok', false, 'error', 'UNAUTHENTICATED');
  end if;

  return jsonb_build_object(
    'ok', true,
    'query', v_q,
    'results', coalesce((
      -- The candidate list is capped HERE, before the aggregate. Previously the
      -- limit sat on the outer aggregate query, where it limited one row and
      -- did nothing at all.
      select jsonb_agg(jsonb_build_object(
               'userId', s.id,
               'name', public._person_pair_name(v_user, s.id),
               'hasIdentityName', coalesce(nullif(btrim(s.identity_name), ''), '') <> ''
             ) order by lower(public._person_pair_name(v_user, s.id)))
        from (
          select p.id, p.identity_name
            from public.profiles p
           where p.id <> v_user
             and p.is_activated
             and (v_q is null
               or p.identity_name ilike '%' || v_q || '%'
               or p.full_name ilike '%' || v_q || '%'
               or substr(md5(p.id::text), 1, 6) ilike '%' || v_q || '%')
             and not exists (
               select 1 from public.user_relationships r
                where (r.user_id = v_user and r.target_id = p.id)
                   or (r.target_id = v_user and r.user_id = p.id))
             and not public._blocked_between(v_user, p.id)
           order by lower(coalesce(nullif(btrim(p.identity_name), ''), coalesce(p.full_name, '')))
           limit 25
        ) s
    ), '[]'::jsonb)
  );
end;
$function$


-- friend_suggestions
CREATE OR REPLACE FUNCTION public.friend_suggestions(p_limit integer DEFAULT 6)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare
  v_me uuid := auth.uid();
  v_limit int := greatest(least(coalesce(p_limit, 6), 20), 1);
  v_rows jsonb;
begin
  if v_me is null then
    return jsonb_build_object('ok', false, 'error', 'unauthenticated');
  end if;

  with my_friends as (
    select distinct case when r.user_id = v_me then r.target_id else r.user_id end as other
      from public.user_relationships r
     where r.status = 'accepted'
       and (r.user_id = v_me or r.target_id = v_me)
  ),
  candidates as (
    select case when r.user_id = f.other then r.target_id else r.user_id end as candidate,
           count(distinct f.other) as mutual
      from public.user_relationships r
      join my_friends f on f.other in (r.user_id, r.target_id)
     where r.status = 'accepted'
       and (r.user_id = f.other or r.target_id = f.other)
       and case when r.user_id = f.other then r.target_id else r.user_id end <> v_me
     group by 1
  )
  select coalesce(jsonb_agg(jsonb_build_object(
           'userId', c.candidate,
           'name', public._person_pair_name(v_me, c.candidate),
           'mutualCount', c.mutual,
           'online', coalesce(p.is_online, false),
           'lastSeenAt', p.last_seen_at,
           'smartCoins', coalesce(p.smart_coins, 0),
           'streak', coalesce(p.streak, 0)
         ) order by c.mutual desc, lower(public._person_pair_name(v_me, c.candidate))), '[]'::jsonb)
    into v_rows
    from candidates c
    join public.profiles p on p.id = c.candidate
   where p.is_activated
     and not public._blocked_between(v_me, c.candidate)
     and not exists (
       select 1 from public.user_relationships x
        where (x.user_id = v_me and x.target_id = c.candidate)
           or (x.target_id = v_me and x.user_id = c.candidate))
   limit v_limit;

  return jsonb_build_object('ok', true, 'suggestions', coalesce(v_rows, '[]'::jsonb));
end;
$function$


-- get_active_rooms
CREATE OR REPLACE FUNCTION public.get_active_rooms()
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare
  v_out jsonb := '[]'::jsonb;
  v_row record;
begin
  -- Expire stale rooms eagerly on read.
  update public.quiz_rooms set is_active = false
   where is_active = true and expires_at <= now();

  for v_row in
    select r.id, r.code, r.name, r.host_id, r.created_at,
           (r.expires_at - now()) as ttl,
           (select count(*) from public.room_members m where m.room_id = r.id) as members
      from public.quiz_rooms r
     where r.is_active = true
     order by r.created_at desc
     limit 50
  loop
    v_out := v_out || jsonb_build_object(
      'id', v_row.id, 'code', v_row.code, 'name', v_row.name,
      'hostId', v_row.host_id, 'memberCount', v_row.members,
      'expiresInSeconds', greatest(extract(epoch from v_row.ttl)::int, 0));
  end loop;

  return jsonb_build_object('ok', true, 'rooms', v_out);
end;
$function$


-- get_campaign_results
CREATE OR REPLACE FUNCTION public.get_campaign_results(p_campaign bigint)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare
  v_user uuid := auth.uid();
  v_campaign public.voting_campaigns;
  v_visible boolean;
  v_rows jsonb;
begin
  if v_user is null then
    raise exception 'AUTH_REQUIRED' using errcode = '28000';
  end if;

  select * into v_campaign from public.voting_campaigns where id = p_campaign;
  if v_campaign.id is null then
    raise exception 'CAMPAIGN_NOT_FOUND' using errcode = 'P0002';
  end if;

  v_visible := v_campaign.results_public or v_campaign.status = 'ended' or public.is_admin();

  if not v_visible then
    -- Restricted campaign: report the campaign and its candidates, but NO
    -- totals at all, even to people who already voted.
    return jsonb_build_object(
      'ok', true,
      'results_visible', false,
      'campaign_id', p_campaign,
      'turnout', null,
      'candidates', coalesce((
        select jsonb_agg(jsonb_build_object(
          'id', cd.id, 'name', cd.name, 'image_url', cd.image_url,
          'statement', cd.statement,
          'votes', null, 'sort_order', cd.sort_order
        ) order by cd.sort_order, cd.name)
        from public.voting_candidates cd where cd.campaign_id = p_campaign
      ), '[]'::jsonb)
    );
  end if;

  select coalesce(jsonb_agg(jsonb_build_object(
           'id', cd.id,
           'name', cd.name,
           'image_url', cd.image_url,
           'statement', cd.statement,
           'sort_order', cd.sort_order,
           'votes', coalesce(t.votes, 0)
         ) order by coalesce(t.votes,0) desc, cd.sort_order, cd.name), '[]'::jsonb)
    into v_rows
  from public.voting_candidates cd
  left join public.campaign_totals t on t.candidate_id = cd.id
  where cd.campaign_id = p_campaign;

  return jsonb_build_object(
    'ok', true,
    'results_visible', true,
    'campaign_id', p_campaign,
    'turnout', (select count(*) from public.campaign_votes where campaign_id = p_campaign),
    'candidates', v_rows
  );
end;
$function$


-- get_competitive_match
CREATE OR REPLACE FUNCTION public.get_competitive_match(p_match_id uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare
  v_user uuid := auth.uid();
  v_m public.competitive_matches%rowtype;
  v_questions jsonb;
  v_my_answers jsonb;
begin
  if v_user is null then
    return jsonb_build_object('ok', false, 'error', 'UNAUTHENTICATED');
  end if;

  select * into v_m from public.competitive_matches where id = p_match_id;
  if v_m.id is null then
    return jsonb_build_object('ok', false, 'error', 'MATCH_NOT_FOUND');
  end if;
  if not (v_m.creator_id = v_user or v_m.opponent_id = v_user) then
    return jsonb_build_object('ok', false, 'error', 'NOT_YOUR_MATCH');
  end if;

  v_questions := public._cm_serve_questions(v_m.question_ids);
  if v_questions is null then
    return jsonb_build_object('ok', false, 'error', 'MATCH_TAMPERED');
  end if;

  v_my_answers := (
    select coalesce(jsonb_agg(
      jsonb_build_object('index', a.question_index,
                         'selected', a.selected_answer,
                         'isCorrect', a.is_correct,
                         'multiplier', a.multiplier)
      order by a.question_index), '[]'::jsonb)
    from public.competitive_match_answers a
    where a.match_id = p_match_id and a.player_id = v_user
  );

  return jsonb_build_object('ok', true, 'matchId', v_m.id, 'status', v_m.status,
                            'mode', v_m.match_type, 'stake', v_m.stake,
                            'format', v_m.format,
                            'opponentBot', v_m.opponent_bot,
                            'framework', v_m.framework, 'questionCount', v_m.question_count,
                            'createdAt', v_m.created_at,
                            'startsAt', v_m.starts_at, 'endsAt', v_m.ends_at,
                            'myAnswers', v_my_answers,
                            'questions', v_questions);
end;
$function$


-- get_course_difficulty_status
CREATE OR REPLACE FUNCTION public.get_course_difficulty_status(p_user_id uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare
  result jsonb;
begin
  select jsonb_object_agg(course_key, (
    select jsonb_object_agg(difficulty, correct_count)
      from public.user_course_difficulty sub
     where sub.user_id = outer_row.user_id and sub.course_key = outer_row.course_key
  ))
    into result
    from (select distinct user_id, course_key from public.user_course_difficulty where user_id = p_user_id) outer_row;
  return coalesce(result, '{}'::jsonb);
end;
$function$


-- get_course_quota_status
CREATE OR REPLACE FUNCTION public.get_course_quota_status(p_user_id uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare
  result jsonb;
begin
  select jsonb_object_agg(course_key, jsonb_build_object(
    'questions_used', questions_used,
    'rounds_completed', rounds_completed,
    'last_round_completed_at', last_round_completed_at,
    'window_expires_at', window_expires_at,
    'cooldown_remaining_seconds',
      case when window_expires_at is null then 0
           else greatest(0, floor(extract(epoch from (window_expires_at - now()))))
      end,
    'is_ready', (window_expires_at is null) or (now() >= window_expires_at)
  )) into result
  from public.user_course_quota
  where user_id = p_user_id;

  return coalesce(result, '{}'::jsonb);
end;
$function$


-- get_difficulty_status
CREATE OR REPLACE FUNCTION public.get_difficulty_status(p_user_id uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare
  result jsonb;
begin
  select jsonb_object_agg(difficulty, correct_count)
    into result
    from public.difficulty_progress
   where user_id = p_user_id;
  return coalesce(result, '{}'::jsonb);
end;
$function$


-- get_difficulty_status
CREATE OR REPLACE FUNCTION public.get_difficulty_status(p_user_id uuid, p_course_key text DEFAULT NULL::text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare
  result jsonb;
begin
  if p_course_key is null then
    select jsonb_object_agg(difficulty, correct_count)
      into result
      from public.difficulty_progress
     where user_id = p_user_id
       and difficulty in ('Easy','Moderate','Hard','Expert');
  else
    select jsonb_object_agg(difficulty, correct_count)
      into result
      from public.difficulty_progress
     where user_id = p_user_id
       and course_key = p_course_key
       and difficulty in ('Easy','Moderate','Hard','Expert');
  end if;
  return coalesce(result, '{}'::jsonb);
end;
$function$


-- get_my_identity
CREATE OR REPLACE FUNCTION public.get_my_identity(p_user uuid DEFAULT NULL::uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare
  v_user uuid := coalesce(p_user, auth.uid());
  v_total_attempts int;
  v_total_q bigint;
  v_correct_q bigint;
  v_accuracy int;
  v_quiz_streak int;
  v_cards_studied int;
  v_sc_earned int;
  v_identity jsonb;
begin
  if v_user is null then
    return jsonb_build_object('ok', false, 'error', 'UNAUTHENTICATED');
  end if;

  select count(*) into v_total_attempts
    from public.question_attempts a
   where a.user_id = v_user;

  select coalesce(sum(r.total), 0), coalesce(sum(r.score), 0)
    into v_total_q, v_correct_q
    from public.quiz_results r
   where r.user_id = v_user;

  -- Prefer the live attempt log, exactly like the client engine does; fall
  -- back to the quiz-history total when the attempt log is empty.
  if coalesce(v_total_attempts, 0) = 0 and coalesce(v_total_q, 0) > 0 then
    v_total_attempts := least(v_total_q, 2147483647)::int;
  end if;

  v_accuracy := case when coalesce(v_total_q, 0) > 0
                     then round((v_correct_q::numeric / v_total_q) * 100)
                     else 0 end::int;

  select coalesce(p.quiz_streak, 0), coalesce(p.cards_studied, 0)
    into v_quiz_streak, v_cards_studied
    from public.profiles p
   where p.id = v_user;

  v_quiz_streak := coalesce(v_quiz_streak, 0);
  v_cards_studied := coalesce(v_cards_studied, 0);
  v_sc_earned := public.sc_earned_total(v_user);

  -- Highest tier whose every threshold is met. Mirrors identityEngine.js
  -- (IDENTITIES is ordered ascending, and each tier only ADDS constraints).
  v_identity := jsonb_build_object('tier', 0, 'name', 'Auxibaby', 'emoji', '👶');

  if v_total_attempts >= 25 then
    v_identity := jsonb_build_object('tier', 1, 'name', 'The Curious Learner', 'emoji', '📚');
  end if;
  if v_total_attempts >= 75 and v_accuracy >= 40 then
    v_identity := jsonb_build_object('tier', 2, 'name', 'The Steady Hammer', 'emoji', '🔨');
  end if;
  if v_total_attempts >= 150 and v_accuracy >= 50 then
    v_identity := jsonb_build_object('tier', 3, 'name', 'The Medication Master', 'emoji', '💊');
  end if;
  if v_total_attempts >= 250 and v_accuracy >= 55 then
    v_identity := jsonb_build_object('tier', 4, 'name', 'The Systems Thinker', 'emoji', '🧩');
  end if;
  if v_total_attempts >= 400 and v_accuracy >= 60 and v_quiz_streak >= 3 then
    v_identity := jsonb_build_object('tier', 5, 'name', 'The Clinical Strategist', 'emoji', '🧠');
  end if;
  if v_total_attempts >= 550 and v_accuracy >= 62 then
    v_identity := jsonb_build_object('tier', 6, 'name', 'The Fearless Competitor', 'emoji', '⚔️');
  end if;
  if v_total_attempts >= 750 and v_accuracy >= 65 and v_quiz_streak >= 5 then
    v_identity := jsonb_build_object('tier', 7, 'name', 'The Evidence Interpreter', 'emoji', '🔬');
  end if;
  if v_total_attempts >= 1000 and v_accuracy >= 68 and v_sc_earned >= 200 then
    v_identity := jsonb_build_object('tier', 8, 'name', 'The Mentor-in-Training', 'emoji', '🦉');
  end if;
  if v_total_attempts >= 1400 and v_accuracy >= 72 and v_quiz_streak >= 7 then
    v_identity := jsonb_build_object('tier', 9, 'name', 'The Exam Conqueror', 'emoji', '🏆');
  end if;
  if v_total_attempts >= 2000 and v_accuracy >= 75 and v_sc_earned >= 500 then
    v_identity := jsonb_build_object('tier', 10, 'name', 'The Clinical Commander', 'emoji', '🛡️');
  end if;
  if v_total_attempts >= 3000 and v_accuracy >= 80 and v_quiz_streak >= 10 and v_sc_earned >= 1000 then
    v_identity := jsonb_build_object('tier', 11, 'name', 'The Apex Scholar', 'emoji', '👑');
  end if;

  return jsonb_build_object(
    'ok', true,
    'identity', v_identity,
    'stats', jsonb_build_object(
      'totalAttempts', v_total_attempts,
      'accuracy', v_accuracy,
      'quizStreak', v_quiz_streak,
      'cardsStudied', v_cards_studied,
      'scEarned', v_sc_earned));
end;
$function$


-- get_my_player_rank
CREATE OR REPLACE FUNCTION public.get_my_player_rank(p_user_id uuid DEFAULT NULL::uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare
  v_user uuid := coalesce(p_user_id, auth.uid());
  v_parts jsonb;
  v_rank int;
  v_total int;
begin
  if v_user is null then
    return jsonb_build_object('ok', false, 'error', 'UNAUTHENTICATED');
  end if;

  select count(*) into v_total from public.v_competitive_base;

  select parts into v_parts from public.v_competitive_base where user_id = v_user;
  if v_parts is null then
    return jsonb_build_object(
      'ok', true,
      'competitiveRank', null,
      'competitiveScore', 0,
      'scoreBreakdown', jsonb_build_object('coin', 0, 'duels', 0, 'duels1', 0, 'duels3', 0,
                                           'perf', 0, 'wins', 0, 'matches', 0,
                                           'achievements', 0),
      'playerScore', 0, 'correctAnswers', 0, 'totalAnswers', 0,
      'totalPlayers', v_total,
      'totalDuelists', v_total
    );
  end if;

  select x.rank into v_rank
  from (
    select b.user_id,
           row_number() over (
             order by (b.parts ->> 'score')::int desc,
                      (b.parts ->> 'threeVThreeWins')::int desc,
                      (b.parts ->> 'oneVOneWins')::int desc,
                      (b.parts ->> 'wins')::int desc,
                      b.sc_balance desc,
                      b.user_id asc
           )::int as rank
    from public.v_competitive_base b
  ) x
  where x.user_id = v_user;

  return jsonb_build_object(
    'ok', true,
    'competitiveRank', v_rank,
    'competitiveScore', (v_parts ->> 'score')::int,
    'scoreBreakdown', jsonb_build_object(
      'coin', (v_parts ->> 'coin')::int,
      'duels', (v_parts ->> 'duels')::int,
      'duels1', (v_parts ->> 'duels1')::int,
      'duels3', (v_parts ->> 'duels3')::int,
      'perf', (v_parts ->> 'perf')::int,
      'wins', (v_parts ->> 'wins')::int,
      'matches', (v_parts ->> 'matches')::int,
      'achievements', (v_parts ->> 'achievements')::int
    ),
    'playerScore', (v_parts ->> 'playerScore')::int,
    'correctAnswers', (v_parts ->> 'correctAnswers')::int,
    'totalAnswers', (v_parts ->> 'totalAnswers')::int,
    'totalPlayers', v_total,
    'totalDuelists', v_total
  );
end;
$function$


-- get_my_referral
CREATE OR REPLACE FUNCTION public.get_my_referral()
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare
  v_user uuid := auth.uid();
  v_code text;
  v_count int;
  v_sum int;
begin
  if v_user is null then
    return jsonb_build_object('ok', false, 'error', 'UNAUTHENTICATED');
  end if;

  select referral_code into v_code from public.profiles where id = v_user;
  if v_code is null then
    v_code := upper(substr(replace(md5(v_user::text), '-', ''), 1, 8));
    update public.profiles set referral_code = v_code, updated_at = now()
     where id = v_user and referral_code is null;
  end if;

  select count(*), coalesce(sum(case when status = 'credited' then reward_sc else 0 end), 0)
    into v_count, v_sum
  from public.referrals where referrer_id = v_user;

  return jsonb_build_object('ok', true, 'code', v_code, 'count', v_count,
                            'creditedSc', v_sum);
end;
$function$


-- get_my_room
CREATE OR REPLACE FUNCTION public.get_my_room()
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare
  v_user uuid := auth.uid();
  v_room record;
begin
  if v_user is null then return jsonb_build_object('ok', false, 'error', 'UNAUTHENTICATED'); end if;

  select r.* into v_room
    from public.room_members m join public.quiz_rooms r on r.id = m.room_id
   where m.user_id = v_user;
  if v_room.id is null or v_room.expires_at <= now() then
    if v_room.id is not null then
      update public.quiz_rooms set is_active = false where id = v_room.id;
    end if;
    return jsonb_build_object('ok', false, 'error', 'NOT_IN_ROOM');
  end if;

  return jsonb_build_object('ok', true, 'roomId', v_room.id, 'code', v_room.code,
                            'name', v_room.name, 'hostId', v_room.host_id,
                            'memberCount', (select count(*) from public.room_members m where m.room_id = v_room.id));
end;
$function$


-- get_my_squad
CREATE OR REPLACE FUNCTION public.get_my_squad()
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare
  v_user uuid := auth.uid();
  v_squad public.squads%rowtype;
  v_members jsonb := '[]'::jsonb;
  v_row record;
  v_rewarded boolean;
begin
  if v_user is null then return jsonb_build_object('ok', false, 'error', 'UNAUTHENTICATED'); end if;

  select s.* into v_squad
    from public.squad_members m join public.squads s on s.id = m.squad_id
   where m.user_id = v_user;
  if v_squad.id is null then
    return jsonb_build_object('ok', false, 'error', 'NOT_IN_SQUAD');
  end if;

  perform public._squad_roll_week(v_squad.id);

  for v_row in
    select m.user_id, m.role, m.joined_at,
           coalesce(p.full_name, '') as full_name
      from public.squad_members m
      left join public.profiles p on p.id = m.user_id
     where m.squad_id = v_squad.id
     order by m.joined_at asc
  loop
    v_members := v_members || jsonb_build_object(
      'userId', v_row.user_id, 'role', v_row.role,
      'joinedAt', v_row.joined_at, 'fullName', v_row.full_name);
  end loop;

  select exists (select 1 from public.squad_rewards
                  where user_id = v_user and week_start = v_squad.week_start)
    into v_rewarded;

  return jsonb_build_object('ok', true,
    'squad', jsonb_build_object('id', v_squad.id, 'name', v_squad.name,
      'code', v_squad.code, 'ownerId', v_squad.owner_id,
      'weeklyTarget', v_squad.weekly_target_correct,
      'weekStart', v_squad.week_start, 'weekCorrect', v_squad.week_correct,
      'targetMet', v_squad.week_correct >= v_squad.weekly_target_correct),
    'members', v_members, 'rewardedThisWeek', v_rewarded);
end;
$function$


-- get_one_course_difficulty_status
CREATE OR REPLACE FUNCTION public.get_one_course_difficulty_status(p_user_id uuid, p_course_key text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare
  result jsonb;
begin
  select jsonb_object_agg(difficulty, correct_count)
    into result
    from public.user_course_difficulty
   where user_id = p_user_id and course_key = p_course_key;
  return coalesce(result, '{}'::jsonb);
end;
$function$


-- get_player_leaderboard
CREATE OR REPLACE FUNCTION public.get_player_leaderboard(p_limit integer DEFAULT 50, p_offset integer DEFAULT 0)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare
  v_limit int := greatest(least(coalesce(p_limit, 50), 500), 1);
  v_offset int := greatest(coalesce(p_offset, 0), 0);
  v_total int;
begin
  select count(*) into v_total from public.v_competitive_base;

  return jsonb_build_object(
    'ok', true,
    'totalPlayers', v_total,
    'players', coalesce((
      select jsonb_agg(t.row_obj order by (t.row_obj ->> 'rank')::int asc)
      from (
        select jsonb_build_object(
                 'rank', row_number() over (
                           order by (b.parts ->> 'score')::int desc,
                                    (b.parts ->> 'threeVThreeWins')::int desc,
                                    (b.parts ->> 'oneVOneWins')::int desc,
                                    (b.parts ->> 'wins')::int desc,
                                    b.sc_balance desc,
                                    b.user_id asc
                         )::int,
                 'userId', b.user_id,
                 'displayName', public._person_name(b.user_id, 'pseudonym'),
                 'avatarUrl', cp.avatar_url,
                 'year', cp.year,
                 -- Decoration only. The ORDER BY above cannot reference this,
                 -- and does not.
                 'hasCrown', coalesce(cp.has_crown, false),
                 -- "no graded rounds yet" is distinguished from a real zero,
                 -- so NULL is preserved rather than coalesced here.
                 'totalAnswers', (b.parts ->> 'totalAnswers')::int
               ) as row_obj
        from public.v_competitive_base b
        left join public.community_profiles cp on cp.id = b.user_id
        order by (b.parts ->> 'score')::int desc,
                 (b.parts ->> 'threeVThreeWins')::int desc,
                 (b.parts ->> 'oneVOneWins')::int desc,
                 (b.parts ->> 'wins')::int desc,
                 b.sc_balance desc,
                 b.user_id asc
        limit v_limit offset v_offset
      ) t
    ), '[]'::jsonb)
  );
end;
$function$


-- get_session_mode
CREATE OR REPLACE FUNCTION public.get_session_mode()
 RETURNS text
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  select coalesce(
    (select value from public.app_settings where key = 'session_mode'),
    'soft'
  );
$function$


-- get_user_achievements
CREATE OR REPLACE FUNCTION public.get_user_achievements(p_user uuid)
 RETURNS SETOF achievements
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
begin
  if auth.uid() is null then
    raise exception 'unauthenticated' using errcode = '42501';
  end if;
  if p_user is null or p_user <> auth.uid() then
    raise exception 'not your achievements' using errcode = '42501';
  end if;
  return query
    select a.*
      from public.user_achievements ua
      join public.achievements a on a.id = ua.achievement_id
     where ua.user_id = p_user
     order by ua.unlocked_at desc;
end;
$function$


-- handle_new_user
CREATE OR REPLACE FUNCTION public.handle_new_user()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
begin
  insert into public.profiles (id, full_name, email, phone, level)
  values (
    new.id,
    coalesce(new.raw_user_meta_data->>'full_name', ''),
    coalesce(new.email, ''),
    coalesce(new.raw_user_meta_data->>'phone', ''),
    coalesce(new.raw_user_meta_data->>'nursing_year', '')
  )
  on conflict (id) do nothing;
  return new;
end;
$function$


-- is_admin
CREATE OR REPLACE FUNCTION public.is_admin()
 RETURNS boolean
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  select coalesce(
    exists (
      select 1 from public.profiles
      where id = auth.uid() and role in ('admin', 'super_admin')
    ), false);
$function$


-- is_community_admin
CREATE OR REPLACE FUNCTION public.is_community_admin()
 RETURNS boolean
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public', 'auth'
AS $function$
    SELECT COALESCE(
        (auth.jwt() -> 'app_metadata' ->> 'role') = 'admin',
        FALSE
    );
$function$


-- join_room
CREATE OR REPLACE FUNCTION public.join_room(p_code text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare
  v_user uuid := auth.uid();
  v_room record;
begin
  if v_user is null then return jsonb_build_object('ok', false, 'error', 'UNAUTHENTICATED'); end if;
  if exists (select 1 from public.room_members where user_id = v_user) then
    return jsonb_build_object('ok', false, 'error', 'ALREADY_IN_ROOM');
  end if;

  select * into v_room
    from public.quiz_rooms
   where code = upper(btrim(p_code)) and is_active = true;
  if v_room.id is null or v_room.expires_at <= now() then
    if v_room.id is not null then
      update public.quiz_rooms set is_active = false where id = v_room.id;
    end if;
    return jsonb_build_object('ok', false, 'error', 'ROOM_GONE');
  end if;

  insert into public.room_members (room_id, user_id)
  values (v_room.id, v_user)
  on conflict (user_id) do nothing;

  return jsonb_build_object('ok', true, 'roomId', v_room.id, 'code', v_room.code,
                            'name', v_room.name, 'hostId', v_room.host_id);
end;
$function$


-- join_squad
CREATE OR REPLACE FUNCTION public.join_squad(p_code text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare
  v_user uuid := auth.uid();
  v_squad bigint;
begin
  if v_user is null then return jsonb_build_object('ok', false, 'error', 'UNAUTHENTICATED'); end if;
  if p_code is null or btrim(p_code) = '' then
    return jsonb_build_object('ok', false, 'error', 'INVALID_CODE');
  end if;
  if exists (select 1 from public.squad_members where user_id = v_user) then
    return jsonb_build_object('ok', false, 'error', 'ALREADY_IN_SQUAD');
  end if;

  select id into v_squad from public.squads where code = upper(btrim(p_code));
  if v_squad is null then
    return jsonb_build_object('ok', false, 'error', 'UNKNOWN_SQUAD_CODE');
  end if;

  insert into public.squad_members (squad_id, user_id, role)
  values (v_squad, v_user, 'member')
  on conflict (user_id) do nothing;

  return jsonb_build_object('ok', true, 'squadId', v_squad);
end;
$function$


-- leave_room
CREATE OR REPLACE FUNCTION public.leave_room()
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare
  v_user uuid := auth.uid();
  v_room record;
begin
  if v_user is null then return jsonb_build_object('ok', false, 'error', 'UNAUTHENTICATED'); end if;

  select r.* into v_room
    from public.room_members m join public.quiz_rooms r on r.id = m.room_id
   where m.user_id = v_user;
  if v_room.id is null then
    return jsonb_build_object('ok', false, 'error', 'NOT_IN_ROOM');
  end if;

  delete from public.room_members where user_id = v_user;

  if v_room.host_id = v_user and not exists (
    select 1 from public.room_members where room_id = v_room.id
  ) then
    update public.quiz_rooms set is_active = false where id = v_room.id;
  end if;

  return jsonb_build_object('ok', true);
end;
$function$


-- leave_squad
CREATE OR REPLACE FUNCTION public.leave_squad()
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare
  v_user uuid := auth.uid();
  v_squad bigint;
  v_role text;
begin
  if v_user is null then return jsonb_build_object('ok', false, 'error', 'UNAUTHENTICATED'); end if;

  select squad_id, role into v_squad, v_role
    from public.squad_members where user_id = v_user;
  if v_squad is null then
    return jsonb_build_object('ok', false, 'error', 'NOT_IN_SQUAD');
  end if;

  delete from public.squad_members where user_id = v_user;

  -- An owner leaving disbands an empty squad (members left already).
  if v_role = 'owner' and not exists (
    select 1 from public.squad_members where squad_id = v_squad
  ) then
    delete from public.squads where id = v_squad;
  end if;

  return jsonb_build_object('ok', true);
end;
$function$


-- lecture_cant_hear_set
CREATE OR REPLACE FUNCTION public.lecture_cant_hear_set(p_user uuid, p_session uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare
  v_room uuid;
  v_count integer;
begin
  if p_user is null or p_session is null then
    return jsonb_build_object('ok', false, 'error', 'INVALID_REQUEST');
  end if;

  select classroom_id into v_room from public.lecture_sessions
   where id = p_session and status = 'live';
  if v_room is null then
    return jsonb_build_object('ok', false, 'error', 'NOT_LIVE');
  end if;

  if not exists (select 1 from public.lecture_classroom_members
                  where classroom_id = v_room and user_id = p_user) then
    return jsonb_build_object('ok', false, 'error', 'NOT_A_MEMBER');
  end if;

  insert into public.lecture_cant_hear (session_id, user_id)
    values (p_session, p_user)
  on conflict (session_id, user_id) do nothing;

  update public.lecture_sessions
     set cant_hear_count = cant_hear_count + 1
   where id = p_session
   returning cant_hear_count into v_count;

  return jsonb_build_object('ok', true, 'cantHearCount', v_count);
end;
$function$


-- lecture_chat_page
CREATE OR REPLACE FUNCTION public.lecture_chat_page(p_user uuid, p_classroom uuid, p_session uuid DEFAULT NULL::uuid, p_before bigint DEFAULT NULL::bigint, p_limit integer DEFAULT 40)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare
  v_member public.lecture_classroom_members;
  v_session uuid;
  v_page jsonb;
  v_more boolean;
  v_lim int := greatest(least(coalesce(p_limit, 40), 60), 10);
begin
  if p_user is null or p_classroom is null then
    return jsonb_build_object('ok', false, 'error', 'INVALID_REQUEST');
  end if;

  select * into v_member from public.lecture_classroom_members
   where classroom_id = p_classroom and user_id = p_user;
  if v_member.user_id is null
     or (v_member.role <> 'owner' and v_member.status <> 'active') then
    return jsonb_build_object('ok', false, 'error', 'NOT_A_MEMBER');
  end if;

  if p_session is not null then
    select id into v_session from public.lecture_sessions
     where id = p_session and classroom_id = p_classroom;
    if v_session is null then
      return jsonb_build_object('ok', false, 'error', 'SESSION_NOT_FOUND');
    end if;
  else
    select id into v_session from public._lecture_live_session(p_classroom);
  end if;

  select coalesce(jsonb_agg(j) filter (where rn <= v_lim), '[]'::jsonb),
         coalesce(max(rn) > v_lim, false)
    into v_page, v_more
  from (
    select row_number() over (order by m.id desc) as rn,
           jsonb_build_object(
        'id', m.id,
        'kind', m.kind,
        'text', m.text,
        'authorId', m.author_id,
        'authorName', coalesce(p.display_name, 'Scholar'),
        'offsetSeconds', m.offset_seconds,
        'createdAt', m.created_at
      ) as j
      from public.lecture_messages m
      left join public.lecture_profiles p on p.user_id = m.author_id
     where m.classroom_id = p_classroom
       and (p_member.role = 'owner' or m.session_id = v_session)
       and (p_before is null or m.id < p_before)
  ) t;

  return jsonb_build_object('ok', true, 'sessionId', v_session, 'messages', v_page,
    'hasMore', v_more);
end;
$function$


-- lecture_classroom_cancel
CREATE OR REPLACE FUNCTION public.lecture_classroom_cancel(p_owner uuid, p_classroom uuid, p_reason text DEFAULT NULL::text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare
  v_room public.lecture_classrooms;
  v_sessions integer;
  v_seats integer;
begin
  if p_owner is null or p_classroom is null then
    return jsonb_build_object('ok', false, 'error', 'INVALID_REQUEST');
  end if;

  select * into v_room from public.lecture_classrooms
   where id = p_classroom and owner_id = p_owner;
  if v_room.id is null then
    return jsonb_build_object('ok', false, 'error', 'NOT_ROOM_OWNER');
  end if;
  if v_room.status <> 'active' then
    return jsonb_build_object('ok', false, 'error', 'ALREADY_' || upper(v_room.status));
  end if;

  select count(*) into v_sessions from public.lecture_sessions
   where classroom_id = p_classroom;
  if v_sessions > 0 then
    -- A session row exists: the lecture went live at least once, however
    -- briefly. The lecture happened; the refund gate stays closed forever.
    return jsonb_build_object('ok', false, 'error', 'REFUND_INELIGIBLE');
  end if;

  update public.lecture_classrooms
     set status = 'cancelled',
         cancelled_at = now(),
         cancelled_reason = btrim(coalesce(p_reason, '')),
         updated_at = now()
   where id = p_classroom;

  select coalesce(sum(seats_total), 0) into v_seats
    from public.lecture_seat_bundles where classroom_id = p_classroom;

  insert into public.lecture_audit_log (classroom_id, actor_id, action, target_id, meta)
    values (p_classroom, p_owner, 'lecture_classroom_cancelled', null,
      jsonb_build_object('reason', btrim(coalesce(p_reason, '')), 'paidSeats', v_seats));

  return jsonb_build_object('ok', true, 'refundEligible', v_seats > 0, 'paidSeats', v_seats);
end;
$function$


-- lecture_classroom_create
CREATE OR REPLACE FUNCTION public.lecture_classroom_create(p_owner uuid, p_title text, p_subject text DEFAULT NULL::text, p_description text DEFAULT NULL::text, p_ticket_price_kobo integer DEFAULT NULL::integer, p_replay_window_days smallint DEFAULT NULL::smallint)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare
  v_cfg      jsonb;
  v_title    text;
  v_subject  text;
  v_desc     text;
  v_price    integer;
  v_window   smallint;
  v_room_id  uuid;
begin
  if p_owner is null then
    return jsonb_build_object('ok', false, 'error', 'UNAUTHENTICATED');
  end if;

  if not exists (
    select 1 from public.lecturer_permissions
     where user_id = p_owner and revoked_at is null
  ) then
    return jsonb_build_object('ok', false, 'error', 'LECTURER_PERMISSION_REQUIRED');
  end if;

  v_cfg := coalesce(public.server_config_get('live_classes'), '{}'::jsonb);

  v_title := btrim(coalesce(p_title, ''));
  if char_length(v_title) < 3 or char_length(v_title) > 120 then
    return jsonb_build_object('ok', false, 'error', 'INVALID_TITLE');
  end if;

  v_subject := nullif(btrim(coalesce(p_subject, '')), '');
  if v_subject is not null and char_length(v_subject) > 120 then
    return jsonb_build_object('ok', false, 'error', 'INVALID_SUBJECT');
  end if;

  v_desc := nullif(btrim(coalesce(p_description, '')), '');
  if v_desc is not null and char_length(v_desc) > 800 then
    return jsonb_build_object('ok', false, 'error', 'INVALID_DESCRIPTION');
  end if;

  v_price := coalesce(p_ticket_price_kobo,
              coalesce((v_cfg->>'seat_price_kobo')::int, 30000));
  if v_price < 0 or v_price > 5000000 then
    return jsonb_build_object('ok', false, 'error', 'INVALID_PRICE');
  end if;

  v_window := coalesce(p_replay_window_days,
               coalesce((v_cfg->>'replay_window_days')::smallint, 7));
  if v_window < 1 or v_window > coalesce((v_cfg->>'max_replay_window_days')::int, 90) then
    return jsonb_build_object('ok', false, 'error', 'INVALID_WINDOW');
  end if;

  insert into public.lecture_classrooms
    (owner_id, title, subject, description, ticket_price_kobo, replay_window_days)
  values (p_owner, v_title, v_subject, v_desc, v_price, v_window)
  returning id into v_room_id;

  insert into public.lecture_classroom_members (classroom_id, user_id, role, status)
    values (v_room_id, p_owner, 'owner', 'active');

  return jsonb_build_object('ok', true, 'classroomId', v_room_id);
end;
$function$


-- lecture_classroom_grant_bundle
CREATE OR REPLACE FUNCTION public.lecture_classroom_grant_bundle(p_reference text, p_classroom uuid, p_buyer uuid, p_seats integer, p_for_me boolean DEFAULT true)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare
  v_ref      text := btrim(coalesce(p_reference, ''));
  v_existing public.lecture_seat_bundles;
  v_room     public.lecture_classrooms;
  v_seats    int;
  v_for_me   boolean;
  v_shareable int;
  v_bundle   uuid;
  v_code     text;
begin
  if v_ref = '' or p_classroom is null or p_buyer is null then
    return jsonb_build_object('ok', false, 'error', 'INVALID_REQUEST');
  end if;

  if coalesce(p_seats, 0) < 1 or p_seats > 50 then
    return jsonb_build_object('ok', false, 'error', 'INVALID_SEAT_COUNT');
  end if;

  v_for_me := coalesce(p_for_me, true);
  v_seats := p_seats;
  v_shareable := v_seats - (case when v_for_me then 1 else 0 end);

  select * into v_existing
    from public.lecture_seat_bundles
   where reference = v_ref;

  if v_existing.id is not null then
    perform public._lecture_order_mark_paid(v_ref, v_existing.classroom_id, p_buyer, v_seats, v_for_me);

    select code into v_code
      from public.lecture_classroom_invites
     where bundle_id = v_existing.id
       and kind = 'bundle_link'
      order by created_at
      limit 1;

    if v_for_me then
      insert into public.lecture_classroom_members
        (classroom_id, user_id, role, status, seat_reference)
      values (v_existing.classroom_id, p_buyer, 'member', 'active', v_ref)
      on conflict (classroom_id, user_id) do update
        set status = 'active',
            seat_reference = coalesce(lecture_classroom_members.seat_reference, excluded.seat_reference),
            updated_at = now();
    end if;

    return jsonb_build_object(
      'ok', true, 'code', v_code, 'bundleId', v_existing.id, 'grantedForMe', v_for_me
    );
  end if;

  select * into v_room from public.lecture_classrooms where id = p_classroom;
  if v_room.id is null then
    return jsonb_build_object('ok', false, 'error', 'CLASSROOM_NOT_FOUND');
  end if;
  -- Deliberately NO status check here: payment IS CAPTURED by the time this
  -- runs, so the bundle must always land (claim later refuses archived rooms;
  -- restoring 'active' re-opens the door). Refusing post-capture would be a
  -- refund disguised as a permission decision. (v112 rationale, preserved.)

  perform pg_advisory_xact_lock(hashtext('lecture_bundle:' || v_ref));

  select * into v_existing
    from public.lecture_seat_bundles
   where reference = v_ref;

  if v_existing.id is not null then
    perform public._lecture_order_mark_paid(v_ref, v_existing.classroom_id, p_buyer, v_seats, v_for_me);
    select code into v_code
      from public.lecture_classroom_invites
     where bundle_id = v_existing.id and kind = 'bundle_link'
      order by created_at limit 1;
    if v_for_me then
      insert into public.lecture_classroom_members
        (classroom_id, user_id, role, status, seat_reference)
        values (v_existing.classroom_id, p_buyer, 'member', 'active', v_ref)
        on conflict (classroom_id, user_id) do update
          set status = 'active',
              seat_reference = coalesce(lecture_classroom_members.seat_reference, excluded.seat_reference),
              updated_at = now();
    end if;
    return jsonb_build_object(
      'ok', true, 'code', v_code, 'bundleId', v_existing.id, 'grantedForMe', v_for_me
    );
  end if;

  insert into public.lecture_seat_bundles (classroom_id, buyer_id, seats_total, reference)
    values (p_classroom, p_buyer, v_seats, v_ref)
  returning id into v_bundle;

  perform public._lecture_order_mark_paid(v_ref, p_classroom, p_buyer, v_seats, v_for_me);

  if v_shareable >= 1 then
    v_code := public._lecture_invite_code();
    insert into public.lecture_classroom_invites
      (classroom_id, kind, code, max_uses, used_count, created_by, bundle_id)
      values (p_classroom, 'bundle_link', v_code, v_shareable, 0, p_buyer, v_bundle);
  end if;

  if v_for_me then
    insert into public.lecture_classroom_members
      (classroom_id, user_id, role, status, seat_reference)
      values (p_classroom, p_buyer, 'member', 'active', v_ref)
      on conflict (classroom_id, user_id) do update
        set status = 'active',
            seat_reference = coalesce(lecture_classroom_members.seat_reference, excluded.seat_reference),
            updated_at = now();
  end if;

  return jsonb_build_object(
    'ok', true, 'code', v_code, 'bundleId', v_bundle, 'grantedForMe', v_for_me
  );
end;
$function$


-- lecture_classroom_invite_open
CREATE OR REPLACE FUNCTION public.lecture_classroom_invite_open(p_owner uuid, p_classroom uuid, p_max_uses integer DEFAULT NULL::integer, p_expire_days integer DEFAULT NULL::integer)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare
  v_cfg    jsonb;
  v_room   public.lecture_classrooms;
  v_uses   integer;
  v_expiry timestamptz;
  v_code   text;
begin
  select * into v_room from public._lecture_room_of_owner(p_owner, p_classroom);
  if v_room.id is null then
    return jsonb_build_object('ok', false, 'error', 'NOT_ROOM_OWNER');
  end if;

  select * into v_room from public.lecture_classrooms where id = p_classroom;
  if v_room.status <> 'active' then
    return jsonb_build_object('ok', false, 'error', 'CLASSROOM_ARCHIVED');
  end if;

  v_cfg := coalesce(public.server_config_get('live_classes'), '{}'::jsonb);
  v_uses := p_max_uses;
  if v_uses is not null and (v_uses < 1 or v_uses > coalesce((v_cfg->>'invite_max_uses')::int, 200)) then
    return jsonb_build_object('ok', false, 'error', 'INVALID_MAX_USES');
  end if;

  if p_expire_days is not null and (p_expire_days < 1 or p_expire_days > 365) then
    return jsonb_build_object('ok', false, 'error', 'INVALID_EXPIRY');
  end if;
  v_expiry := case when p_expire_days is null then null
                   else now() + make_interval(days => p_expire_days) end;

  v_code := public._lecture_invite_code();
  insert into public.lecture_classroom_invites
    (classroom_id, kind, code, max_uses, used_count, expires_at, created_by)
    values (p_classroom, 'open', v_code, v_uses, 0, v_expiry, p_owner);

  return jsonb_build_object('ok', true, 'code', v_code,
    'maxUses', v_uses, 'expiresAt', v_expiry);
end;
$function$


-- lecture_classroom_invite_revoke
CREATE OR REPLACE FUNCTION public.lecture_classroom_invite_revoke(p_owner uuid, p_classroom uuid, p_code text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare
  v_room public.lecture_classrooms;
  v_used int;
begin
  select * into v_room from public._lecture_room_of_owner(p_owner, p_classroom);
  if v_room.id is null then
    return jsonb_build_object('ok', false, 'error', 'NOT_ROOM_OWNER');
  end if;

  select used_count into v_used
    from public.lecture_classroom_invites
   where code = btrim(coalesce(p_code, ''))
     and classroom_id = p_classroom
     and kind = 'open';

  if not found then
    return jsonb_build_object('ok', false, 'error', 'INVALID_CODE');
  end if;

  update public.lecture_classroom_invites
     set revoked = true
   where code = btrim(coalesce(p_code, ''))
     and classroom_id = p_classroom
     and kind = 'open';

  return jsonb_build_object('ok', true, 'usedCount', v_used);
end;
$function$


-- lecture_classroom_leave
CREATE OR REPLACE FUNCTION public.lecture_classroom_leave(p_user uuid, p_classroom uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
begin
  if p_user is null or p_classroom is null then
    return jsonb_build_object('ok', false, 'error', 'INVALID_REQUEST');
  end if;

  update public.lecture_classroom_members
     set status = 'removed',
         updated_at = now()
   where classroom_id = p_classroom
     and user_id = p_user
     and role = 'member'
     and status = 'active';

  if not found then
    return jsonb_build_object('ok', false, 'error', 'NOT_A_MEMBER');
  end if;

  return jsonb_build_object('ok', true);
end;
$function$


-- lecture_classroom_set_member
CREATE OR REPLACE FUNCTION public.lecture_classroom_set_member(p_owner uuid, p_classroom uuid, p_member uuid, p_action text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare
  v_room public.lecture_classrooms;
  v_new_status text;
  v_seat text;
begin
  select * into v_room from public._lecture_room_of_owner(p_owner, p_classroom);
  if v_room.id is null then
    return jsonb_build_object('ok', false, 'error', 'NOT_ROOM_OWNER');
  end if;

  if p_member = p_owner then
    return jsonb_build_object('ok', false, 'error', 'OWNER_TARGET');
  end if;

  v_new_status := case p_action
    when 'remove' then 'removed'
    when 'block' then 'blocked'
    when 'restore' then 'active'
    else null end;

  if v_new_status is null then
    return jsonb_build_object('ok', false, 'error', 'INVALID_ACTION');
  end if;

  select seat_reference into v_seat
    from public.lecture_classroom_members
   where classroom_id = p_classroom and user_id = p_member and role = 'member';

  update public.lecture_classroom_members
     set status = v_new_status,
         blocked_reason = case v_new_status when 'blocked' then p_action else null end,
         away_since = case p_action when 'restore' then now() else away_since end,
         last_heartbeat_at = case p_action when 'restore' then now() else last_heartbeat_at end,
         updated_at = now()
   where classroom_id = p_classroom
     and user_id = p_member
     and role = 'member';

  if not found then
    return jsonb_build_object('ok', false, 'error', 'NOT_A_MEMBER');
  end if;

  if p_action = 'block' then
    perform public._lecture_free_seat(p_classroom, v_seat);
  end if;

  insert into public.lecture_audit_log (classroom_id, actor_id, action, target_id)
    values (p_classroom, p_owner, 'lecture_member_' || p_action, p_member);

  return jsonb_build_object('ok', true, 'status', v_new_status);
end;
$function$


-- lecture_classroom_set_status
CREATE OR REPLACE FUNCTION public.lecture_classroom_set_status(p_owner uuid, p_classroom uuid, p_status text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare
  v_room public.lecture_classrooms;
begin
  if p_status not in ('active', 'archived') then
    return jsonb_build_object('ok', false, 'error', 'INVALID_STATUS');
  end if;

  select * into v_room from public._lecture_room_of_owner(p_owner, p_classroom);
  if v_room.id is null then
    return jsonb_build_object('ok', false, 'error', 'NOT_ROOM_OWNER');
  end if;

  update public.lecture_classrooms
     set status = p_status,
         updated_at = now()
   where id = p_classroom;

  return jsonb_build_object('ok', true, 'status', p_status);
end;
$function$


-- lecture_classroom_set_window
CREATE OR REPLACE FUNCTION public.lecture_classroom_set_window(p_owner uuid, p_classroom uuid, p_days smallint)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare
  v_cfg       jsonb;
  v_room      public.lecture_classrooms;
  v_max       int;
begin
  select * into v_room from public._lecture_room_of_owner(p_owner, p_classroom);
  if v_room.id is null then
    return jsonb_build_object('ok', false, 'error', 'NOT_ROOM_OWNER');
  end if;

  v_cfg := coalesce(public.server_config_get('live_classes'), '{}'::jsonb);
  v_max := coalesce((v_cfg->>'max_replay_window_days')::int, 90);

  if p_days is null or p_days < 1 or p_days > v_max then
    return jsonb_build_object('ok', false, 'error', 'INVALID_WINDOW', 'max', v_max);
  end if;

  update public.lecture_classrooms
     set replay_window_days = p_days,
         updated_at = now()
   where id = p_classroom;

  return jsonb_build_object('ok', true, 'replayWindowDays', p_days);
end;
$function$


-- lecture_gift_send
CREATE OR REPLACE FUNCTION public.lecture_gift_send(p_giver uuid, p_classroom uuid, p_receiver uuid, p_kind text, p_request_key text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare
  v_cost  integer;
  v_gift_id bigint;
  v_live  uuid;
  v_debit jsonb;
  v_credit jsonb;
begin
  if p_giver is null or p_classroom is null or p_receiver is null
     or coalesce(btrim(coalesce(p_request_key, '')), '') = '' then
    return jsonb_build_object('ok', false, 'error', 'INVALID_REQUEST');
  end if;
  if p_kind not in ('rose', 'tulip', 'bouquet') then
    return jsonb_build_object('ok', false, 'error', 'INVALID_GIFT');
  end if;
  if p_giver = p_receiver then
    return jsonb_build_object('ok', false, 'error', 'INVALID_RECEIVER');
  end if;

  perform pg_advisory_xact_lock(hashtext('lecture_gift:' || p_giver::text || ':' || p_request_key));

  if exists (select 1 from public.lecture_gifts where request_key = btrim(p_request_key)) then
    return jsonb_build_object('ok', true, 'replay', true);
  end if;

  if not exists (select 1 from public.lecture_classroom_members
                  where classroom_id = p_classroom and user_id = p_giver
                    and status = 'active') then
    return jsonb_build_object('ok', false, 'error', 'NOT_A_MEMBER');
  end if;
  if not exists (select 1 from public.lecture_classroom_members
                  where classroom_id = p_classroom and user_id = p_receiver) then
    return jsonb_build_object('ok', false, 'error', 'NOT_A_MEMBER');
  end if;

  v_cost := coalesce((public._lecture_cfg() ->> 'flower_cost_sc')::int, 20);

  select id into v_live from public._lecture_live_session(p_classroom);

  -- THE ONE balance mutator (_sc_apply, 9-arg signature). Debit first —
  -- it refuses insolvent; then the credit, deterministic keys from the
  -- request key so a double tap replays instead of double-charging.
  v_debit := public._sc_apply(
    p_giver, -v_cost, 'lecture_gift', 'lecture', 'transfer',
    'sc', 'flower:' || p_kind,
    jsonb_build_object('classroom', p_classroom, 'receiver', p_receiver),
    md5('lecture:gift:' || btrim(p_request_key) || ':out')::uuid
  );
  if v_debit is null or (v_debit->>'ok')::boolean is not true then
    return jsonb_build_object('ok', false, 'error', 'INSUFFICIENT_SC',
      'balance', coalesce((v_debit->>'balanceAfter')::int, null));
  end if;

  v_credit := public._sc_apply(
    p_receiver, v_cost, 'lecture_gift', 'lecture', 'transfer',
    'sc', 'flower:' || p_kind,
    jsonb_build_object('classroom', p_classroom, 'giver', p_giver),
    md5('lecture:gift:' || btrim(p_request_key) || ':in')::uuid
  );
  if v_credit is null or (v_credit->>'ok')::boolean is not true then
    raise exception 'lecture_gift credit failed for receiver %', p_receiver;
  end if;

  insert into public.lecture_gifts
    (classroom_id, session_id, giver_id, receiver_id, kind, request_key)
  values
    (p_classroom, v_live, p_giver, p_receiver, p_kind, btrim(p_request_key))
  returning id into v_gift_id;

  insert into public.lecture_audit_log (classroom_id, actor_id, action, target_id, meta)
    values (p_classroom, p_giver, 'lecture_gift_sent', p_receiver,
      jsonb_build_object('kind', p_kind, 'amount', v_cost, 'requestKey', btrim(p_request_key)));

  return jsonb_build_object('ok', true, 'giftId', v_gift_id, 'amount', v_cost,
    'kind', p_kind);
end;
$function$


-- lecture_hand_set
CREATE OR REPLACE FUNCTION public.lecture_hand_set(p_user uuid, p_classroom uuid, p_raised boolean)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare
  v_live uuid;
begin
  select id into v_live from public._lecture_live_session(p_classroom);
  if v_live is null then
    return jsonb_build_object('ok', false, 'error', 'NOT_LIVE');
  end if;

  insert into public.lecture_stage_slots (session_id, user_id, hand_raised, hand_raised_at)
    values (v_live, p_user, coalesce(p_raised, false), case when coalesce(p_raised, false) then now() else null end)
  on conflict (session_id, user_id) do update
    set hand_raised = coalesce(p_raised, false),
        hand_raised_at = case when coalesce(p_raised, false) then now() else null end,
        updated_at = now();

  return jsonb_build_object('ok', true);
end;
$function$


-- lecture_join_live
CREATE OR REPLACE FUNCTION public.lecture_join_live(p_user uuid, p_classroom uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare
  v_member public.lecture_classroom_members;
  v_profile public.lecture_profiles;
  v_session uuid;
begin
  if p_user is null or p_classroom is null then
    return jsonb_build_object('ok', false, 'error', 'INVALID_REQUEST');
  end if;

  select * into v_member
    from public.lecture_classroom_members
   where classroom_id = p_classroom
     and user_id = p_user;

  if v_member.user_id is null then
    return jsonb_build_object('ok', false, 'error', 'NOT_A_MEMBER');
  end if;
  if v_member.role <> 'owner' and v_member.status = 'blocked' then
    return jsonb_build_object('ok', false, 'error', 'NO_REENTRY');
  end if;
  if v_member.role <> 'owner' and v_member.status = 'removed' then
    return jsonb_build_object('ok', false, 'error', 'NOT_A_MEMBER');
  end if;

  select * into v_profile from public.lecture_profiles
   where user_id = p_user;

  if v_profile.user_id is null then
    return jsonb_build_object('ok', false, 'error', 'PROFILE_REQUIRED');
  end if;
  if not v_profile.photo_ready then
    return jsonb_build_object('ok', false, 'error', 'PHOTO_REQUIRED');
  end if;

  select id into v_session from public._lecture_live_session(p_classroom);
  if v_session is null then
    return jsonb_build_object('ok', false, 'error', 'NOT_LIVE');
  end if;

  update public.lecture_classroom_members
     set away_since = null, last_heartbeat_at = now(), status = 'active', updated_at = now()
   where classroom_id = p_classroom and user_id = p_user;

  insert into public.lecture_stage_slots (session_id, user_id)
    values (v_session, p_user)
  on conflict (session_id, user_id) do update set updated_at = now();

  insert into public.lecture_audit_log (classroom_id, actor_id, action, target_id)
    values (p_classroom, p_user, 'lecture_joined_live', p_user);

  return jsonb_build_object('ok', true, 'sessionId', v_session, 'role', v_member.role);
end;
$function$


-- lecture_keypoint_set
CREATE OR REPLACE FUNCTION public.lecture_keypoint_set(p_owner uuid, p_note uuid, p_offset_seconds integer, p_text text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare
  v_note public.lecture_notes;
begin
  select * into v_note from public.lecture_notes where id = p_note;
  if v_note.id is null then
    return jsonb_build_object('ok', false, 'error', 'NOTE_NOT_FOUND');
  end if;
  if not exists (select 1 from public._lecture_room_of_owner(p_owner, v_note.classroom_id)) then
    return jsonb_build_object('ok', false, 'error', 'NOT_ROOM_OWNER');
  end if;
  if coalesce(p_offset_seconds, -1) < 0 then
    return jsonb_build_object('ok', false, 'error', 'INVALID_OFFSET');
  end if;
  if char_length(btrim(coalesce(p_text, ''))) < 1 or char_length(btrim(coalesce(p_text, ''))) > 160 then
    return jsonb_build_object('ok', false, 'error', 'INVALID_TEXT');
  end if;

  insert into public.note_key_points (note_id, offset_seconds, text)
    values (p_note, p_offset_seconds, btrim(p_text))
  on conflict (note_id, offset_seconds) do update set text = excluded.text;

  return jsonb_build_object('ok', true);
end;
$function$


-- lecture_listen_tick
CREATE OR REPLACE FUNCTION public.lecture_listen_tick(p_user uuid, p_note uuid, p_seconds integer)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare
  v_note public.lecture_notes;
begin
  if coalesce(p_seconds, 0) < 0 or coalesce(p_seconds, 0) > 3600 then
    return jsonb_build_object('ok', false, 'error', 'INVALID_SECONDS');
  end if;

  select * into v_note from public.lecture_notes where id = p_note;
  if v_note.id is null then
    return jsonb_build_object('ok', false, 'error', 'NOTE_NOT_FOUND');
  end if;
  if not exists (select 1 from public.lecture_classroom_members m
     where m.classroom_id = v_note.classroom_id and m.user_id = p_user
       and m.status = 'active') then
    return jsonb_build_object('ok', false, 'error', 'NOT_A_MEMBER');
  end if;

  insert into public.note_listens (note_id, user_id, seconds)
    values (p_note, p_user, p_seconds)
  on conflict (note_id, user_id) do update
    set seconds = public.note_listens.seconds + excluded.seconds,
        updated_at = now();

  if v_note.session_id is not null then
    insert into public.session_listens (session_id, user_id, seconds)
      values (v_note.session_id, p_user, p_seconds)
    on conflict (session_id, user_id) do update
      set seconds = public.session_listens.seconds + excluded.seconds,
          updated_at = now();
  end if;

  return jsonb_build_object('ok', true);
end;
$function$


-- lecture_listeners_rollup
CREATE OR REPLACE FUNCTION public.lecture_listeners_rollup(p_older_than_days integer DEFAULT 14)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare
  v_days int := greatest(coalesce(p_older_than_days, 14), 1);
  v_note_rows integer;
  v_session_rows integer;
  v_deleted integer;
begin
  -- MERGE the aged per-user rows into the totals, THEN flag them rolled_up.
  -- Nothing is deleted before the totals carry the seconds.
  with aged as (
    select note_id, sum(seconds) as s, count(*) as c
      from public.note_listens
     where rolled_up = false
       and updated_at < now() - make_interval(days => v_days)
     group by note_id
  ), merged as (
    update public.lecture_notes n
       set listen_seconds_total = n.listen_seconds_total + aged.s,
           listener_count_total = n.listener_count_total + aged.c,
           updated_at = now()
      from aged
     where n.id = aged.note_id
    returning 1
  )
  select count(*) into v_note_rows from merged;

  update public.note_listens
     set rolled_up = true
   where rolled_up = false
     and updated_at < now() - make_interval(days => v_days);
  get diagnostics v_deleted = row_count;

  with aged as (
    select session_id, sum(seconds) as s, count(*) as c
      from public.session_listens
     where rolled_up = false
       and updated_at < now() - make_interval(days => v_days)
     group by session_id
  ), merged as (
    update public.lecture_sessions s
       set listen_seconds_total = s.listen_seconds_total + aged.s,
           listener_count_total = s.listener_count_total + aged.c
      from aged
     where s.id = aged.session_id
    returning 1
  )
  select count(*) into v_session_rows from merged;

  delete from public.note_listens
   where rolled_up = true and updated_at < now() - make_interval(days => v_days);
  delete from public.session_listens
   where rolled_up = true and updated_at < now() - make_interval(days => v_days);

  return jsonb_build_object('ok', true, 'note_rows_merged', v_note_rows,
    'session_rows_merged', v_session_rows);
end;
$function$


-- lecture_message_create
CREATE OR REPLACE FUNCTION public.lecture_message_create(p_author uuid, p_classroom uuid, p_kind text, p_text text, p_session uuid DEFAULT NULL::uuid, p_offset_seconds integer DEFAULT NULL::integer)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare
  v_member_status text;
  v_msg_id        bigint;
begin
  if p_author is null or p_classroom is null then
    return jsonb_build_object('ok', false, 'error', 'INVALID_REQUEST');
  end if;
  if p_kind not in ('text', 'system', 'title', 'ended') then
    return jsonb_build_object('ok', false, 'error', 'INVALID_KIND');
  end if;

  if p_kind = 'text' then
    select status into v_member_status
      from public.lecture_classroom_members
     where classroom_id = p_classroom and user_id = p_author;
    if v_member_status is null then
      return jsonb_build_object('ok', false, 'error', 'NOT_A_MEMBER');
    end if;
    if v_member_status not in ('active', 'removed') then
      return jsonb_build_object('ok', false, 'error', 'NOT_A_MEMBER');
    end if;
  end if;

  if char_length(btrim(coalesce(p_text, ''))) < 1 or char_length(btrim(coalesce(p_text, ''))) > 240 then
    return jsonb_build_object('ok', false, 'error', 'INVALID_TEXT');
  end if;

  perform pg_advisory_xact_lock(hashtext('lecture_chat:' || p_author::text));
  if p_kind = 'text' and (
    select count(*) from public.lecture_messages
     where author_id = p_author
       and kind = 'text'
       and created_at > now() - interval '10 seconds'
  ) >= 5 then
    return jsonb_build_object('ok', false, 'error', 'RATE_LIMITED');
  end if;

  insert into public.lecture_messages
    (classroom_id, session_id, kind, author_id, text, offset_seconds, created_at)
  values
    (p_classroom, p_session, p_kind, p_author, btrim(p_text),
     p_offset_seconds, case when p_kind = 'system' then now() else now() end)
  returning id into v_msg_id;

  return jsonb_build_object('ok', true, 'messageId', v_msg_id);
end;
$function$


-- lecture_note_attempt
CREATE OR REPLACE FUNCTION public.lecture_note_attempt(p_user uuid, p_note uuid, p_score integer, p_total integer, p_client_request_id text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare
  v_note public.lecture_notes;
  v_id bigint;
begin
  select * into v_note from public.lecture_notes where id = p_note;
  if v_note.id is null then
    return jsonb_build_object('ok', false, 'error', 'NOTE_NOT_FOUND');
  end if;
  if not exists (select 1 from public.lecture_classroom_members m
     where m.classroom_id = v_note.classroom_id and m.user_id = p_user
       and m.status = 'active') then
    return jsonb_build_object('ok', false, 'error', 'NOT_A_MEMBER');
  end if;
  if coalesce(p_total, 0) < 1 or coalesce(p_score, 0) < 0 or coalesce(p_score, 0) > coalesce(p_total, 0) then
    return jsonb_build_object('ok', false, 'error', 'INVALID_ATTEMPT');
  end if;

  insert into public.note_attempts
    (note_id, user_id, score, total, client_request_id)
  values (p_note, p_user, coalesce(p_score, 0), coalesce(p_total, 0), btrim(coalesce(p_client_request_id, 'x1')))
  on conflict (note_id, user_id, client_request_id) do nothing
  returning id into v_id;

  return jsonb_build_object('ok', true, 'attemptId', v_id);
end;
$function$


-- lecture_note_attend
CREATE OR REPLACE FUNCTION public.lecture_note_attend(p_owner uuid, p_note uuid, p_audio_url text, p_duration_seconds integer)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare
  v_note public.lecture_notes;
begin
  select * into v_note from public.lecture_notes where id = p_note;
  if v_note.id is null then
    return jsonb_build_object('ok', false, 'error', 'NOTE_NOT_FOUND');
  end if;
  if not exists (select 1 from public._lecture_room_of_owner(p_owner, v_note.classroom_id)) then
    return jsonb_build_object('ok', false, 'error', 'NOT_ROOM_OWNER');
  end if;
  if v_note.status <> 'draft' then
    return jsonb_build_object('ok', false, 'error', 'NOTE_ALREADY_RELEASED');
  end if;
  if coalesce(btrim(coalesce(p_audio_url, '')), '') = ''
     or coalesce(p_duration_seconds, 0) < 1 or coalesce(p_duration_seconds, 0) > 86400 then
    return jsonb_build_object('ok', false, 'error', 'INVALID_AUDIO');
  end if;

  update public.lecture_notes
     set audio_url = btrim(p_audio_url),
         duration_seconds = p_duration_seconds,
         updated_at = now()
   where id = p_note;

  return jsonb_build_object('ok', true);
end;
$function$


-- lecture_note_draft
CREATE OR REPLACE FUNCTION public.lecture_note_draft(p_owner uuid, p_classroom uuid, p_title text DEFAULT ''::text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare
  v_room public.lecture_classrooms;
  v_session uuid;
  v_note uuid;
begin
  select * into v_room from public._lecture_room_of_owner(p_owner, p_classroom);
  if v_room.id is null then
    return jsonb_build_object('ok', false, 'error', 'NOT_ROOM_OWNER');
  end if;

  select id into v_session from public._lecture_live_session(p_classroom);

  insert into public.lecture_notes (classroom_id, session_id, title, recorded_by)
    values (p_classroom, v_session, btrim(coalesce(p_title, '')), p_owner)
  returning id into v_note;

  return jsonb_build_object('ok', true, 'noteId', v_note);
end;
$function$


-- lecture_note_question
CREATE OR REPLACE FUNCTION public.lecture_note_question(p_user uuid, p_note uuid, p_offset_seconds integer, p_kind text, p_question text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare
  v_note public.lecture_notes;
  v_id bigint;
begin
  select * into v_note from public.lecture_notes where id = p_note;
  if v_note.id is null or v_note.status <> 'released' then
    return jsonb_build_object('ok', false, 'error', 'NOTE_NOT_FOUND');
  end if;
  if v_note.expires_at is not null and v_note.expires_at <= now() then
    return jsonb_build_object('ok', false, 'error', 'WINDOW_EXPIRED');
  end if;

  if not exists (select 1 from public.lecture_classroom_members m
     where m.classroom_id = v_note.classroom_id and m.user_id = p_user
       and m.status = 'active') then
    return jsonb_build_object('ok', false, 'error', 'NOT_A_MEMBER');
  end if;
  if p_kind not in ('ask', 'mistake') then
    return jsonb_build_object('ok', false, 'error', 'INVALID_KIND');
  end if;
  if coalesce(p_offset_seconds, -1) < 0
     or char_length(btrim(coalesce(p_question, ''))) < 1
     or char_length(btrim(coalesce(p_question, ''))) > 240 then
    return jsonb_build_object('ok', false, 'error', 'INVALID_QUESTION');
  end if;

  insert into public.note_questions (note_id, user_id, offset_seconds, kind, question)
    values (p_note, p_user, p_offset_seconds, p_kind, btrim(p_question))
  returning id into v_id;

  return jsonb_build_object('ok', true, 'questionId', v_id);
end;
$function$


-- lecture_note_release
CREATE OR REPLACE FUNCTION public.lecture_note_release(p_owner uuid, p_note uuid, p_window_days smallint)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare
  v_note public.lecture_notes;
  v_max int;
begin
  select * into v_note from public.lecture_notes where id = p_note;
  if v_note.id is null then
    return jsonb_build_object('ok', false, 'error', 'NOTE_NOT_FOUND');
  end if;
  if not exists (select 1 from public._lecture_room_of_owner(p_owner, v_note.classroom_id)) then
    return jsonb_build_object('ok', false, 'error', 'NOT_ROOM_OWNER');
  end if;
  if v_note.audio_url is null then
    return jsonb_build_object('ok', false, 'error', 'AUDIO_REQUIRED');
  end if;

  v_max := coalesce((public._lecture_cfg() ->> 'max_replay_window_days')::int, 90);
  if coalesce(p_window_days, 0) < 1 or coalesce(p_window_days, 0) > v_max then
    return jsonb_build_object('ok', false, 'error', 'INVALID_WINDOW', 'max', v_max);
  end if;

  if v_note.status = 'draft' then
    update public.lecture_notes
       set status = 'released',
           released_at = now(),
           window_days = p_window_days,
           expires_at = now() + make_interval(days => p_window_days),
           updated_at = now()
     where id = p_note
     returning expires_at into v_note.expires_at;
  else
    if v_note.expires_at <= now() then
      return jsonb_build_object('ok', false, 'error', 'WINDOW_EXPIRED');
    end if;
    update public.lecture_notes
       set window_days = p_window_days,
           expires_at = least(v_note.expires_at, now() + make_interval(days => p_window_days)),
           updated_at = now()
     where id = p_note;
  end if;

  insert into public.lecture_audit_log (classroom_id, actor_id, action, target_id, meta)
    values (v_note.classroom_id, p_owner, 'lecture_note_released', null,
      jsonb_build_object('noteId', p_note, 'windowDays', p_window_days::int));

  return jsonb_build_object('ok', true, 'expiresAt', v_note.expires_at);
end;
$function$


-- lecture_order_hold
CREATE OR REPLACE FUNCTION public.lecture_order_hold(p_classroom uuid, p_buyer uuid, p_reference text, p_seats integer)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare
  v_room       public.lecture_classrooms;
  v_paid       integer;
  v_held       integer;
  v_cap        integer;
  v_existing   uuid;
begin
  if p_classroom is null or p_buyer is null or coalesce(btrim(coalesce(p_reference, '')), '') = '' then
    return jsonb_build_object('ok', false, 'error', 'INVALID_REQUEST');
  end if;
  if coalesce(p_seats, 0) < 1 or p_seats > 50 then
    return jsonb_build_object('ok', false, 'error', 'INVALID_SEAT_COUNT');
  end if;

  select * into v_room from public.lecture_classrooms where id = p_classroom;
  if v_room.id is null then
    return jsonb_build_object('ok', false, 'error', 'CLASSROOM_NOT_FOUND');
  end if;
  if v_room.status <> 'active' then
    return jsonb_build_object('ok', false, 'error', 'CLASSROOM_ARCHIVED');
  end if;

  -- Replay-safe: a reference already held/paid answers with its own verdict.
  select id into v_existing
    from public.lecture_seat_orders where reference = btrim(p_reference);
  if v_existing is not null then
    return jsonb_build_object('ok', true, 'classroomId', p_classroom, 'held', true, 'replay', true);
  end if;

  perform pg_advisory_xact_lock(hashtext('lecture_cap:' || p_classroom::text));

  v_cap  := coalesce((public._lecture_cfg() ->> 'seat_cap')::int, 150);
  select coalesce(sum(b.seats_total), 0) into v_paid
    from public.lecture_seat_bundles b where b.classroom_id = p_classroom;
  select coalesce(sum(o.seats_total), 0) into v_held
    from public.lecture_seat_orders o
   where o.classroom_id = p_classroom
     and o.status = 'held'
     and o.hold_expires_at > now()
     and o.reference <> btrim(p_reference);

  if v_paid + v_held + p_seats > v_cap then
    return jsonb_build_object('ok', false, 'error', 'NO_SEATS_LEFT', 'seatCap', v_cap);
  end if;

  insert into public.lecture_seat_orders
    (classroom_id, buyer_id, product, seats_total, reference, status, hold_expires_at)
  values
    (p_classroom, p_buyer, 'lecture_classroom', p_seats, btrim(p_reference), 'held', now()
      + make_interval(secs => coalesce((public._lecture_cfg() ->> 'seat_hold_seconds')::int, 300)));

  return jsonb_build_object('ok', true, 'classroomId', p_classroom, 'held', true);
end;
$function$


-- lecture_poll_close
CREATE OR REPLACE FUNCTION public.lecture_poll_close(p_owner uuid, p_poll uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare
  v_poll public.lecture_polls;
begin
  select * into v_poll from public.lecture_polls where id = p_poll;
  if v_poll.id is null then
    return jsonb_build_object('ok', false, 'error', 'POLL_NOT_FOUND');
  end if;

  if not exists (select 1 from public._lecture_room_of_owner(p_owner, v_poll.classroom_id)) then
    return jsonb_build_object('ok', false, 'error', 'NOT_ROOM_OWNER');
  end if;

  update public.lecture_polls
     set status = 'closed', closed_at = now()
   where id = p_poll and status = 'open';

  return jsonb_build_object(
    'ok', true,
    'tally', coalesce((
      select jsonb_object_agg(picked_index, n) from (
        select picked_index, count(*) as n
          from public.lecture_poll_votes
         where poll_id = p_poll group by picked_index) t), '{}'::jsonb),
    'correctIndex', v_poll.correct_index
  );
end;
$function$


-- lecture_poll_open
CREATE OR REPLACE FUNCTION public.lecture_poll_open(p_owner uuid, p_classroom uuid, p_question text, p_options text[], p_correct_index smallint DEFAULT NULL::smallint)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare
  v_room public.lecture_classrooms;
  v_live uuid;
  v_poll uuid;
begin
  select * into v_room from public._lecture_room_of_owner(p_owner, p_classroom);
  if v_room.id is null then
    return jsonb_build_object('ok', false, 'error', 'NOT_ROOM_OWNER');
  end if;
  select id into v_live from public._lecture_live_session(p_classroom);
  if v_live is null then
    return jsonb_build_object('ok', false, 'error', 'NOT_LIVE');
  end if;
  if exists (select 1 from public.lecture_polls where session_id = v_live and status = 'open') then
    return jsonb_build_object('ok', false, 'error', 'POLL_ALREADY_OPEN');
  end if;
  if btrim(coalesce(p_question, '')) = '' or p_options is null
     or array_length(p_options, 1) < 2 or array_length(p_options, 1) > 5 then
    return jsonb_build_object('ok', false, 'error', 'INVALID_POLL');
  end if;

  insert into public.lecture_polls (classroom_id, session_id, question, options, correct_index)
    values (p_classroom, v_live, btrim(p_question), p_options, p_correct_index)
  returning id into v_poll;

  perform public.lecture_message_create(p_owner, p_classroom, 'system',
    'A live poll just opened — check the poll card.', v_live, null);

  return jsonb_build_object('ok', true, 'pollId', v_poll);
end;
$function$


-- lecture_poll_vote
CREATE OR REPLACE FUNCTION public.lecture_poll_vote(p_user uuid, p_poll uuid, p_picked smallint)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare
  v_poll public.lecture_polls;
begin
  if not exists (select 1 from public.lecture_classroom_members m
     where m.classroom_id = (select classroom_id from public.lecture_polls where id = p_poll)
       and m.user_id = p_user)
     or not exists (select 1 from public.lecture_polls where id = p_poll and status = 'open') then
    return jsonb_build_object('ok', false, 'error', 'POLL_CLOSED');
  end if;

  select * into v_poll from public.lecture_polls where id = p_poll;
  if v_poll.id is null or v_poll.status <> 'open' then
    return jsonb_build_object('ok', false, 'error', 'POLL_CLOSED');
  end if;
  if coalesce(p_picked, 0) < 1 or coalesce(p_picked, 0) > array_length(v_poll.options, 1) then
    return jsonb_build_object('ok', false, 'error', 'INVALID_PICK');
  end if;

  insert into public.lecture_poll_votes (poll_id, user_id, picked_index)
    values (p_poll, p_user, p_picked)
  on conflict (poll_id, user_id) do update set picked_index = excluded.picked_index;

  return jsonb_build_object('ok', true);
end;
$function$


-- lecture_presence_set
CREATE OR REPLACE FUNCTION public.lecture_presence_set(p_user uuid, p_classroom uuid, p_online boolean)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
begin
  if p_user is null or p_classroom is null or p_online is null then
    return jsonb_build_object('ok', false, 'error', 'INVALID_REQUEST');
  end if;

  update public.lecture_classroom_members
     set away_since = case when p_online then null else now() end,
         updated_at = now()
   where classroom_id = p_classroom
     and user_id = p_user
     and role = 'member'
     and status = 'active';

  if not found then
    return jsonb_build_object('ok', false, 'error', 'NOT_ACTIVE_MEMBER');
  end if;
  return jsonb_build_object('ok', true, 'awaySince', case when p_online then null else now() end);
end;
$function$


-- lecture_profile_get
CREATE OR REPLACE FUNCTION public.lecture_profile_get(p_user uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare
  v_row public.lecture_profiles;
begin
  select * into v_row from public.lecture_profiles where user_id = p_user;
  return jsonb_build_object(
    'ok', true,
    'profile', case when v_row.user_id is null then null
      else jsonb_build_object('displayName', v_row.display_name, 'photoUrl', v_row.photo_url,
        'photoReady', v_row.photo_ready) end
  );
end;
$function$


-- lecture_profile_set
CREATE OR REPLACE FUNCTION public.lecture_profile_set(p_user uuid, p_display_name text, p_photo_url text DEFAULT NULL::text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare
  v_name text := btrim(coalesce(p_display_name, ''));
begin
  if p_user is null then
    return jsonb_build_object('ok', false, 'error', 'UNAUTHENTICATED');
  end if;

  if char_length(v_name) < 2 or char_length(v_name) > 40 then
    return jsonb_build_object('ok', false, 'error', 'INVALID_NAME');
  end if;

  insert into public.lecture_profiles (user_id, display_name, photo_url, photo_ready)
  values (p_user, v_name, nullif(btrim(coalesce(p_photo_url, '')), ''),
          nullif(btrim(coalesce(p_photo_url, '')), '') is not null)
  on conflict (user_id) do update
    set display_name = v_name,
        photo_url = coalesce(excluded.photo_url, public.lecture_profiles.photo_url),
        photo_ready = (coalesce(excluded.photo_url, public.lecture_profiles.photo_url) is not null
                       and coalesce(excluded.photo_url, public.lecture_profiles.photo_url) <> ''),
        updated_at = now();

  return jsonb_build_object('ok', true);
end;
$function$


-- lecture_quiz_answer
CREATE OR REPLACE FUNCTION public.lecture_quiz_answer(p_user uuid, p_quiz uuid, p_question uuid, p_picked smallint, p_latency_ms integer DEFAULT NULL::integer)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare
  v_q public.lecture_quiz_questions;
  v_quiz public.lecture_quizzes;
begin
  select * into v_quiz from public.lecture_quizzes where id = p_quiz;
  if v_quiz.id is null or v_quiz.status <> 'open' then
    return jsonb_build_object('ok', false, 'error', 'QUIZ_CLOSED');
  end if;

  if not exists (select 1 from public.lecture_classroom_members m
     where m.classroom_id = v_quiz.classroom_id and m.user_id = p_user) then
    return jsonb_build_object('ok', false, 'error', 'NOT_A_MEMBER');
  end if;

  select * into v_q from public.lecture_quiz_questions
   where id = p_question and quiz_id = p_quiz;
  if v_q.id is null then
    return jsonb_build_object('ok', false, 'error', 'QUESTION_NOT_FOUND');
  end if;

  insert into public.lecture_quiz_answers
    (quiz_id, question_id, user_id, picked, correct, latency_ms)
  values
    (p_quiz, p_question, p_user, p_picked, v_q.correct_index = coalesce(p_picked, 0), p_latency_ms)
  on conflict (quiz_id, question_id, user_id) do nothing;

  return jsonb_build_object('ok', true,
    'correct', v_q.correct_index = coalesce(p_picked, 0),
    'correctIndex', v_q.correct_index
  );
end;
$function$


-- lecture_quiz_close
CREATE OR REPLACE FUNCTION public.lecture_quiz_close(p_owner uuid, p_quiz uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare
  v_quiz public.lecture_quizzes;
  v_n int;
begin
  select * into v_quiz from public.lecture_quizzes where id = p_quiz;
  if v_quiz.id is null then
    return jsonb_build_object('ok', false, 'error', 'QUIZ_NOT_FOUND');
  end if;
  if not exists (select 1 from public._lecture_room_of_owner(p_owner, v_quiz.classroom_id)) then
    return jsonb_build_object('ok', false, 'error', 'NOT_ROOM_OWNER');
  end if;

  update public.lecture_quizzes
     set status = 'closed', closed_at = now()
   where id = p_quiz and status = 'open';

  select count(distinct a.user_id) into v_n
    from public.lecture_quiz_answers a
   where a.quiz_id = p_quiz
     and a.correct = true;

  return jsonb_build_object('ok', true, 'perfectCount', v_n);
end;
$function$


-- lecture_quiz_open
CREATE OR REPLACE FUNCTION public.lecture_quiz_open(p_owner uuid, p_classroom uuid, p_questions jsonb, p_timer_seconds integer DEFAULT NULL::integer)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare
  v_room public.lecture_classrooms;
  v_live uuid;
  v_quiz uuid;
  v_q jsonb;
  v_timer int;
  v_n int := 0;
  v_correct smallint;
begin
  select * into v_room from public._lecture_room_of_owner(p_owner, p_classroom);
  if v_room.id is null then
    return jsonb_build_object('ok', false, 'error', 'NOT_ROOM_OWNER');
  end if;
  select id into v_live from public._lecture_live_session(p_classroom);
  if v_live is null then
    return jsonb_build_object('ok', false, 'error', 'NOT_LIVE');
  end if;

  if p_questions is null or jsonb_array_length(p_questions) = 0
     or jsonb_array_length(p_questions) > 10 then
    return jsonb_build_object('ok', false, 'error', 'INVALID_QUIZ');
  end if;

  v_timer := coalesce(p_timer_seconds, 20);
  if v_timer < 5 or v_timer > 120 then
    return jsonb_build_object('ok', false, 'error', 'INVALID_QUIZ');
  end if;

  insert into public.lecture_quizzes (classroom_id, session_id)
    values (p_classroom, v_live) returning id into v_quiz;

  for v_q in select * from jsonb_array_elements(p_questions) loop
    v_correct := (v_q ->> 'correctIndex')::smallint;
    if coalesce(btrim(coalesce(v_q ->> 'question', '')), '') = ''
       or jsonb_array_length(coalesce(v_q -> 'options', '[]'::jsonb)) < 2
       or jsonb_array_length(coalesce(v_q -> 'options', '[]'::jsonb)) > 5
       or v_correct is null
       or v_correct < 1
       or v_correct > jsonb_array_length(v_q -> 'options') then
      return jsonb_build_object('ok', false, 'error', 'INVALID_QUIZ');
    end if;
    v_n := v_n + 1;
    insert into public.lecture_quiz_questions
      (quiz_id, sort, question, options, correct_index, timer_seconds)
    values (
      v_quiz, v_n, btrim(v_q ->> 'question'),
      (select coalesce(array_agg(x), '{}'::text[])
         from jsonb_array_elements_text(coalesce(v_q -> 'options', '[]'::jsonb)) as x),
      v_correct, v_timer
    )
    on conflict (quiz_id, sort) do nothing;
  end loop;

  if v_n = 0 then
    return jsonb_build_object('ok', false, 'error', 'INVALID_QUIZ');
  end if;

  perform public.lecture_message_create(p_owner, p_classroom, 'system',
    'A live quiz just opened — check the quiz card.', v_live, null);

  return jsonb_build_object('ok', true, 'quizId', v_quiz, 'questionCount', v_n);
end;
$function$


-- lecture_session_end
CREATE OR REPLACE FUNCTION public.lecture_session_end(p_owner uuid, p_classroom uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare
  v_room public.lecture_classrooms;
  v_sec  integer;
begin
  select * into v_room from public._lecture_room_of_owner(p_owner, p_classroom);
  if v_room.id is null then
    return jsonb_build_object('ok', false, 'error', 'NOT_ROOM_OWNER');
  end if;

  update public.lecture_sessions
     set status = 'ended',
         ended_at = now(),
         duration_seconds = greatest(0, extract(epoch from (now() - started_at)))::integer
   where classroom_id = p_classroom
     and status = 'live'
   returning duration_seconds into v_sec;

  if not found then
    return jsonb_build_object('ok', false, 'error', 'NOT_LIVE');
  end if;

  perform public.lecture_message_create(
    p_owner, p_classroom, 'ended',
    'The lecture has ended. Notes and the recording follow here.', null, null
  );

  insert into public.lecture_audit_log (classroom_id, actor_id, action, target_id)
    values (p_classroom, p_owner, 'lecture_session_ended', p_owner);

  return jsonb_build_object('ok', true, 'durationSeconds', v_sec);
end;
$function$


-- lecture_session_start
CREATE OR REPLACE FUNCTION public.lecture_session_start(p_owner uuid, p_classroom uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare
  v_room public.lecture_classrooms;
  v_live uuid;
  v_session uuid;
begin
  select * into v_room from public._lecture_room_of_owner(p_owner, p_classroom);
  if v_room.id is null then
    return jsonb_build_object('ok', false, 'error', 'NOT_ROOM_OWNER');
  end if;

  select id into v_live from public._lecture_live_session(p_classroom);
  if v_live is not null then
    return jsonb_build_object('ok', false, 'error', 'ALREADY_LIVE', 'sessionId', v_live);
  end if;

  insert into public.lecture_sessions (classroom_id, status) values (p_classroom, 'live')
    returning id into v_session;

  perform public.lecture_message_create(
    p_owner, p_classroom, 'system',
    'The lecture has begun. You are now live.', null, null
  );

  insert into public.lecture_audit_log (classroom_id, actor_id, action, target_id)
    values (p_classroom, p_owner, 'lecture_session_started', p_owner);

  return jsonb_build_object('ok', true, 'sessionId', v_session);
end;
$function$


-- lecture_stage_call
CREATE OR REPLACE FUNCTION public.lecture_stage_call(p_owner uuid, p_classroom uuid, p_member uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare
  v_room public.lecture_classrooms;
  v_live uuid;
begin
  select * into v_room from public._lecture_room_of_owner(p_owner, p_classroom);
  if v_room.id is null then
    return jsonb_build_object('ok', false, 'error', 'NOT_ROOM_OWNER');
  end if;
  select id into v_live from public._lecture_live_session(p_classroom);
  if v_live is null then
    return jsonb_build_object('ok', false, 'error', 'NOT_LIVE');
  end if;

  update public.lecture_stage_slots
     set called_on = true, updated_at = now()
   where session_id = v_live and user_id = p_member;
  if not found then
    return jsonb_build_object('ok', false, 'error', 'NOT_A_MEMBER');
  end if;

  perform public.lecture_message_create(p_owner, p_classroom, 'system',
    'The speaker called on a student to speak.', null, null);

  return jsonb_build_object('ok', true);
end;
$function$


-- lecture_stage_clear
CREATE OR REPLACE FUNCTION public.lecture_stage_clear(p_owner uuid, p_classroom uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare
  v_room public.lecture_classrooms;
  v_live uuid;
begin
  select * into v_room from public._lecture_room_of_owner(p_owner, p_classroom);
  if v_room.id is null then
    return jsonb_build_object('ok', false, 'error', 'NOT_ROOM_OWNER');
  end if;
  select id into v_live from public._lecture_live_session(p_classroom);
  if v_live is null then
    return jsonb_build_object('ok', false, 'error', 'NOT_LIVE');
  end if;
  update public.lecture_stage_slots
     set on_stage = false, hand_raised = false, hand_raised_at = null, updated_at = now()
   where session_id = v_live;
  return jsonb_build_object('ok', true);
end;
$function$


-- lecture_stage_set
CREATE OR REPLACE FUNCTION public.lecture_stage_set(p_owner uuid, p_classroom uuid, p_member uuid, p_on_stage boolean DEFAULT NULL::boolean, p_muted boolean DEFAULT NULL::boolean)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare
  v_room  public.lecture_classrooms;
  v_live  uuid;
  v_staged integer;
  v_max   integer;
begin
  select * into v_room from public._lecture_room_of_owner(p_owner, p_classroom);
  if v_room.id is null then
    return jsonb_build_object('ok', false, 'error', 'NOT_ROOM_OWNER');
  end if;

  select id into v_live from public._lecture_live_session(p_classroom);
  if v_live is null then
    return jsonb_build_object('ok', false, 'error', 'NOT_LIVE');
  end if;

  if exists (select 1 from public.lecture_classroom_members
              where classroom_id = p_classroom and user_id = p_member
                and role = 'member' and status <> 'active')
     or not exists (select 1 from public.lecture_classroom_members
              where classroom_id = p_classroom and user_id = p_member) then
    return jsonb_build_object('ok', false, 'error', 'NOT_A_MEMBER');
  end if;

  if coalesce(p_on_stage, false) then
    v_max := coalesce((public._lecture_cfg() ->> 'stage_max')::int, 5);
    v_staged := public._lecture_staged(v_live);
    if v_staged >= v_max then
      return jsonb_build_object('ok', false, 'error', 'STAGE_FULL', 'stageMax', v_max);
    end if;
  end if;

  insert into public.lecture_stage_slots (session_id, user_id)
    values (v_live, p_member)
  on conflict (session_id, user_id) do update
    set on_stage = case when p_on_stage is not null then p_on_stage else public.lecture_stage_slots.on_stage end,
        muted    = case when p_muted is not null then p_muted else public.lecture_stage_slots.muted end,
        updated_at = now();

  if coalesce(p_on_stage, false) then
    update public.lecture_stage_slots
       set hand_raised = false, hand_raised_at = null
     where session_id = v_live and user_id = p_member;
  end if;

  return jsonb_build_object('ok', true);
end;
$function$


-- lecture_sweep
CREATE OR REPLACE FUNCTION public.lecture_sweep()
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare
  v_away integer := coalesce((public._lecture_cfg() ->> 'away_limit_seconds')::int, 600);
  v_count integer;
  v_gone integer;
begin
  -- Expired holds are failed so the cap races can never resurrect them.
  update public.lecture_seat_orders
     set status = 'failed'
   where status = 'held' and hold_expires_at <= now();
  get diagnostics v_count = row_count;

  with gone as (
    update public.lecture_classroom_members m
       set status = 'blocked',
           blocked_reason = 'away_expired',
           updated_at = now()
     where m.role = 'member'
       and m.status = 'active'
       and m.away_since is not null
       and m.away_since < now() - make_interval(secs => v_away)
       and m.classroom_id in (select id from public.lecture_classrooms where status = 'active')
       and exists (select 1 from public.lecture_sessions s
                    where s.classroom_id = m.classroom_id and s.status = 'live')
    returning m.classroom_id, m.user_id, m.seat_reference
  ), freed as (
    update public.lecture_classroom_invites i
       set max_uses = i.max_uses + 1
      from gone g
      join public.lecture_seat_bundles b on b.reference = g.seat_reference
        and b.classroom_id = g.classroom_id
     where i.bundle_id = b.id
       and i.kind = 'bundle_link'
       and btrim(g.seat_reference) <> ''
       and (i.max_uses is null or i.max_uses < 200)
  ), audited as (
    insert into public.lecture_audit_log (classroom_id, actor_id, action, target_id, meta)
    select classroom_id, null, 'lecture_away_removed', user_id,
           jsonb_build_object('awayLimitSeconds', v_away)
      from gone
  )
  select count(*)::integer into v_gone
    from gone;

  return jsonb_build_object('ok', true, 'holds_failed', v_count,
    'away_removed', v_gone);
end;
$function$


-- lecture_transcript_correct
CREATE OR REPLACE FUNCTION public.lecture_transcript_correct(p_owner uuid, p_note uuid, p_line_no integer, p_text text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare
  v_note public.lecture_notes;
begin
  select * into v_note from public.lecture_notes where id = p_note;
  if v_note.id is null then
    return jsonb_build_object('ok', false, 'error', 'NOTE_NOT_FOUND');
  end if;
  if not exists (select 1 from public._lecture_room_of_owner(p_owner, v_note.classroom_id)) then
    return jsonb_build_object('ok', false, 'error', 'NOT_ROOM_OWNER');
  end if;

  insert into public.note_transcript_lines (note_id, line_no, text, corrected)
    values (p_note, coalesce(p_line_no, 0), btrim(coalesce(p_text, '')), true)
  on conflict (note_id, line_no) do update
    set text = excluded.text, corrected = true;

  return jsonb_build_object('ok', true);
end;
$function$


-- license_apply_result
CREATE OR REPLACE FUNCTION public.license_apply_result(p_user_id uuid, p_batch_id uuid, p_score integer, p_total integer, p_passed boolean, p_fee_sc integer, p_client_request_id uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
declare
  v_validity integer;
  v_attempt_id bigint;
  v_lic public.nursing_licenses;
begin
  if p_user_id is null or p_client_request_id is null then
    return jsonb_build_object('ok', false, 'error', 'NO_USER');
  end if;

  v_validity := coalesce((public.server_config_get('license_renewal')->>'validity_months')::int, 12);

  insert into public.license_renewal_attempts
    (user_id, started_at, submitted_at, score, total, passed, fee_sc, batch_id, client_request_id)
  values
    (p_user_id, now(), now(), p_score, p_total, p_passed, coalesce(p_fee_sc, 0), p_batch_id, p_client_request_id)
  on conflict (user_id, client_request_id) do nothing
  returning id into v_attempt_id;

  if v_attempt_id is null then
    -- Replay: the attempt was already recorded. Do NOT renew twice.
    select * into v_lic from public.nursing_licenses where user_id = p_user_id;
    return jsonb_build_object(
      'ok', true, 'replay', true, 'passed', p_passed,
      'expires_at', v_lic.expires_at, 'renewed_count', coalesce(v_lic.renewed_count, 0)
    );
  end if;

  if p_passed then
    insert into public.nursing_licenses (user_id, issued_at, expires_at, status, renewed_count)
    values (p_user_id, now(), now() + make_interval(months => v_validity), 'valid', 1)
    on conflict (user_id) do update
      set expires_at = greatest(public.nursing_licenses.expires_at, now()) + make_interval(months => v_validity),
          issued_at = now(),
          status = 'valid',
          renewed_count = public.nursing_licenses.renewed_count + 1,
          updated_at = now();
  end if;

  select * into v_lic from public.nursing_licenses where user_id = p_user_id;

  return jsonb_build_object(
    'ok', true, 'replay', false, 'attempt_id', v_attempt_id, 'passed', p_passed,
    'expires_at', v_lic.expires_at, 'renewed_count', coalesce(v_lic.renewed_count, 0)
  );
end;
$function$


-- license_ensure
CREATE OR REPLACE FUNCTION public.license_ensure(p_user_id uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
declare
  v_validity integer;
  v_lic public.nursing_licenses;
begin
  if p_user_id is null then
    return jsonb_build_object('ok', false, 'error', 'NO_USER');
  end if;

  v_validity := coalesce((public.server_config_get('license_renewal')->>'validity_months')::int, 12);

  insert into public.nursing_licenses (user_id, issued_at, expires_at, status)
  values (p_user_id, now(), now() + make_interval(months => v_validity), 'valid')
  on conflict (user_id) do nothing;

  select * into v_lic from public.nursing_licenses where user_id = p_user_id;

  return jsonb_build_object(
    'ok', true,
    'issued_at', v_lic.issued_at,
    'expires_at', v_lic.expires_at,
    'status', case when v_lic.status = 'suspended' then 'suspended'
                   when v_lic.expires_at <= now() then 'expired'
                   else 'valid' end,
    'renewed_count', v_lic.renewed_count
  );
end;
$function$


-- list_active_sessions
CREATE OR REPLACE FUNCTION public.list_active_sessions(p_user_id uuid)
 RETURNS TABLE(id bigint, device_identifier text, is_active boolean, last_seen timestamp with time zone, created_at timestamp with time zone, session_display text, current boolean)
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
begin
  return query
  select
    s.id,
    coalesce(s.device_identifier, ''),
    s.is_active,
    s.last_seen,
    s.created_at,
    left(coalesce(s.device_identifier, s.session_id), 12),
    false
  from public.user_sessions s
  where s.user_id = p_user_id
    and s.is_active = true
  order by s.last_seen desc;
end;
$function$


-- live_event_close
CREATE OR REPLACE FUNCTION public.live_event_close(p_event uuid, p_reason text DEFAULT 'deadline'::text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
declare
  v_ev record;
begin
  if p_reason is null or p_reason not in ('deadline','moderator','admin','operational') then
    return jsonb_build_object('ok', false, 'code', 'BAD_REASON');
  end if;

  perform pg_advisory_xact_lock(hashtext('live_event:' || p_event::text));

  select * into v_ev from public.live_events where id = p_event for update;
  if v_ev is null then
    return jsonb_build_object('ok', false, 'code', 'NOT_FOUND');
  end if;

  if v_ev.status in ('closed','cancelled') then
    return jsonb_build_object(
      'ok', true, 'already_closed', true,
      'status', v_ev.status,
      'state', public._live_event_state(p_event)
    );
  end if;

  update public.live_events
     set status = 'closed',
         updated_at = now()
   where id = p_event;

  return jsonb_build_object(
    'ok', true, 'already_closed', false,
    'status', 'closed',
    'closed_at', now(),
    'reason', p_reason,
    'state', public._live_event_state(p_event)
  );
end;
$function$


-- live_event_sweep
CREATE OR REPLACE FUNCTION public.live_event_sweep(p_now timestamp with time zone DEFAULT NULL::timestamp with time zone)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
declare
  v_row record;
  v_res jsonb;
  v_cut timestamptz := coalesce(p_now, now());
  v_closed integer := 0;
  v_list jsonb := '[]'::jsonb;
begin
  for v_row in
    select e.id
      from public.live_events e
     where e.status = 'live'
       and e.end_at is not null
       and e.end_at <= v_cut
     order by e.id
     limit 500
  loop
    v_res := public.live_event_close(v_row.id, 'deadline');
    if coalesce((v_res ->> 'ok')::boolean, false) then
      v_closed := v_closed + 1;
      v_list := v_list || jsonb_build_object('event', v_row.id);
    end if;
  end loop;

  return jsonb_build_object('ok', true, 'events_closed', v_closed, 'closed', v_list);
end;
$function$


-- loan_accept
CREATE OR REPLACE FUNCTION public.loan_accept(p_user_id uuid, p_loan_id uuid, p_client_request_id uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
declare
  v_cfg jsonb := public.loan_config();
  v_hours integer := coalesce((v_cfg->>'repayment_window_hours')::int, 48);
  v_loan public.loans;
  v_debit jsonb;
  v_credit jsonb;
begin
  if p_user_id is null then return jsonb_build_object('ok', false, 'error', 'NO_USER'); end if;
  perform pg_advisory_xact_lock(hashtext('loan:' || p_loan_id::text));

  select * into v_loan from public.loans where id = p_loan_id for update;
  if v_loan.id is null then return jsonb_build_object('ok', false, 'error', 'LOAN_NOT_FOUND'); end if;
  if v_loan.borrower_id <> p_user_id then
    return jsonb_build_object('ok', false, 'error', 'NOT_BORROWER');
  end if;
  if v_loan.status = 'active' then
    return jsonb_build_object('ok', true, 'replay', true, 'loan', to_jsonb(v_loan));
  end if;
  if v_loan.status <> 'offered' then
    return jsonb_build_object('ok', false, 'error', 'LOAN_NOT_OFFERED', 'status', v_loan.status);
  end if;

  -- Debit the lender's principal (refuses below 0), then credit the borrower.
  -- Both run in this one transaction: if the credit fails, the debit rolls back.
  v_debit := public._sc_apply(v_loan.lender_id, -v_loan.principal_sc, 'loan_principal_out', 'loan',
    'transfer', 'loan', v_loan.id::text, jsonb_build_object('role', 'lender', 'loan_id', v_loan.id),
    gen_random_uuid());
  if v_debit is null or (v_debit->>'ok')::boolean is not true then
    return jsonb_build_object('ok', false,
      'error', coalesce(v_debit->>'error', 'LENDER_INSUFFICIENT_FUNDS'));
  end if;

  v_credit := public._sc_apply(v_loan.borrower_id, v_loan.principal_sc, 'loan_principal_in', 'loan',
    'transfer', 'loan', v_loan.id::text, jsonb_build_object('role', 'borrower', 'loan_id', v_loan.id),
    gen_random_uuid());
  if v_credit is null or (v_credit->>'ok')::boolean is not true then
    raise exception 'loan_accept credit failed for loan %', p_loan_id;
  end if;

  update public.loans
    set status = 'active', accepted_at = now(),
        due_at = now() + make_interval(hours => v_hours),
        updated_at = now()
    where id = p_loan_id
    returning * into v_loan;

  return jsonb_build_object('ok', true, 'replay', false, 'loan', to_jsonb(v_loan),
    'borrower_balance', (v_credit->>'balanceAfter')::int);
end;
$function$


-- loan_cancel
CREATE OR REPLACE FUNCTION public.loan_cancel(p_user_id uuid, p_loan_id uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
declare v_loan public.loans;
begin
  if p_user_id is null then return jsonb_build_object('ok', false, 'error', 'NO_USER'); end if;
  perform pg_advisory_xact_lock(hashtext('loan:' || p_loan_id::text));
  select * into v_loan from public.loans where id = p_loan_id for update;
  if v_loan.id is null then return jsonb_build_object('ok', false, 'error', 'LOAN_NOT_FOUND'); end if;
  if v_loan.borrower_id <> p_user_id then
    return jsonb_build_object('ok', false, 'error', 'NOT_BORROWER');
  end if;
  if v_loan.status not in ('requested','offered') then
    return jsonb_build_object('ok', false, 'error', 'NOT_ACTIONABLE', 'status', v_loan.status);
  end if;
  update public.loans set status = 'cancelled', updated_at = now() where id = p_loan_id returning * into v_loan;
  return jsonb_build_object('ok', true, 'loan', to_jsonb(v_loan));
end;
$function$


-- loan_config
CREATE OR REPLACE FUNCTION public.loan_config()
 RETURNS jsonb
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
  select coalesce(
    public.server_config_get('loan'),
    '{"normal_max_active_loans":3,"shark_max_active_loans":10,"interest_pct":10,"repayment_window_hours":48,"shark_license_fee_sc":500,"shark_require_balance_sc":1500,"min_principal_sc":1,"max_principal_sc":100000}'::jsonb
  );
$function$


-- loan_mark_default
CREATE OR REPLACE FUNCTION public.loan_mark_default(p_caller_id uuid, p_loan_id uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
declare
  v_loan public.loans;
  v_bal integer;
  v_recover integer;
  v_debit jsonb;
  v_credit jsonb;
begin
  perform pg_advisory_xact_lock(hashtext('loan:' || p_loan_id::text));

  select * into v_loan from public.loans where id = p_loan_id for update;
  if v_loan.id is null then return jsonb_build_object('ok', false, 'error', 'LOAN_NOT_FOUND'); end if;
  if v_loan.status = 'defaulted' then
    return jsonb_build_object('ok', true, 'replay', true, 'loan', to_jsonb(v_loan));
  end if;
  if v_loan.status <> 'active' then
    return jsonb_build_object('ok', false, 'error', 'LOAN_NOT_ACTIVE', 'status', v_loan.status);
  end if;
  -- Only the lender (authorized recovery) or the system (null caller) may act.
  if p_caller_id is not null and p_caller_id <> v_loan.lender_id then
    return jsonb_build_object('ok', false, 'error', 'NOT_LENDER');
  end if;
  if v_loan.due_at is not null and now() < v_loan.due_at then
    return jsonb_build_object('ok', false, 'error', 'NOT_DUE', 'due_at', v_loan.due_at);
  end if;

  select coalesce(smart_coins, 0) into v_bal from public.profiles where id = v_loan.borrower_id;
  v_recover := least(greatest(coalesce(v_bal, 0), 0), v_loan.total_due_sc);

  if v_recover > 0 then
    v_debit := public._sc_apply(v_loan.borrower_id, -v_recover, 'loan_default_recovery', 'loan',
      'transfer', 'loan', v_loan.id::text, jsonb_build_object('role', 'borrower', 'loan_id', v_loan.id),
      gen_random_uuid());
    if v_debit is null or (v_debit->>'ok')::boolean is not true then
      raise exception 'loan_default debit failed for loan %', p_loan_id;
    end if;
    v_credit := public._sc_apply(v_loan.lender_id, v_recover, 'loan_default_recovery_in', 'loan',
      'transfer', 'loan', v_loan.id::text, jsonb_build_object('role', 'lender', 'loan_id', v_loan.id),
      gen_random_uuid());
    if v_credit is null or (v_credit->>'ok')::boolean is not true then
      raise exception 'loan_default credit failed for loan %', p_loan_id;
    end if;
  end if;

  update public.loans
    set status = 'defaulted', defaulted_at = now(),
        recovered_sc = v_recover, forfeited_sc = v_loan.total_due_sc - v_recover,
        updated_at = now()
    where id = p_loan_id
    returning * into v_loan;

  update public.loan_profiles set defaults_count = defaults_count + 1, updated_at = now()
    where user_id = v_loan.borrower_id;

  return jsonb_build_object('ok', true, 'replay', false, 'loan', to_jsonb(v_loan),
    'recovered_sc', v_recover, 'forfeited_sc', v_loan.total_due_sc - v_recover);
end;
$function$


-- loan_offer
CREATE OR REPLACE FUNCTION public.loan_offer(p_lender_id uuid, p_loan_id uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
declare
  v_cfg jsonb := public.loan_config();
  v_shark boolean;
  v_cap integer;
  v_active integer;
  v_loan public.loans;
begin
  if p_lender_id is null then return jsonb_build_object('ok', false, 'error', 'NO_USER'); end if;
  perform pg_advisory_xact_lock(hashtext('loan:' || p_loan_id::text));

  select * into v_loan from public.loans where id = p_loan_id for update;
  if v_loan.id is null then return jsonb_build_object('ok', false, 'error', 'LOAN_NOT_FOUND'); end if;
  if v_loan.borrower_id = p_lender_id then
    return jsonb_build_object('ok', false, 'error', 'SELF_LENDING');
  end if;
  if v_loan.status <> 'requested' then
    return jsonb_build_object('ok', false, 'error', 'LOAN_NOT_OPEN', 'status', v_loan.status);
  end if;

  insert into public.loan_profiles (user_id) values (p_lender_id)
    on conflict (user_id) do nothing;
  select shark_license into v_shark from public.loan_profiles where user_id = p_lender_id;
  v_cap := case when v_shark then coalesce((v_cfg->>'shark_max_active_loans')::int, 10)
                else coalesce((v_cfg->>'normal_max_active_loans')::int, 3) end;

  select count(*) into v_active from public.loans
    where lender_id = p_lender_id and status in ('offered','active');
  if v_active >= v_cap then
    return jsonb_build_object('ok', false, 'error', 'LENDER_LIMIT', 'cap', v_cap, 'shark_license', v_shark);
  end if;

  update public.loans
    set lender_id = p_lender_id, status = 'offered', offered_at = now(), updated_at = now()
    where id = p_loan_id
    returning * into v_loan;

  return jsonb_build_object('ok', true, 'loan', to_jsonb(v_loan));
end;
$function$


-- loan_reject
CREATE OR REPLACE FUNCTION public.loan_reject(p_user_id uuid, p_loan_id uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
declare v_loan public.loans;
begin
  if p_user_id is null then return jsonb_build_object('ok', false, 'error', 'NO_USER'); end if;
  perform pg_advisory_xact_lock(hashtext('loan:' || p_loan_id::text));
  select * into v_loan from public.loans where id = p_loan_id for update;
  if v_loan.id is null then return jsonb_build_object('ok', false, 'error', 'LOAN_NOT_FOUND'); end if;
  -- The borrower rejects an offer; the lender withdraws their own offer.
  if v_loan.status = 'offered' and v_loan.borrower_id = p_user_id then
    update public.loans set status = 'rejected', updated_at = now() where id = p_loan_id returning * into v_loan;
    return jsonb_build_object('ok', true, 'loan', to_jsonb(v_loan));
  end if;
  if v_loan.status = 'offered' and v_loan.lender_id = p_user_id then
    update public.loans set status = 'requested', lender_id = null, offered_at = null, updated_at = now()
      where id = p_loan_id returning * into v_loan;
    return jsonb_build_object('ok', true, 'withdrawn', true, 'loan', to_jsonb(v_loan));
  end if;
  return jsonb_build_object('ok', false, 'error', 'NOT_ACTIONABLE', 'status', v_loan.status);
end;
$function$


-- loan_repay
CREATE OR REPLACE FUNCTION public.loan_repay(p_user_id uuid, p_loan_id uuid, p_client_request_id uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
declare
  v_loan public.loans;
  v_debit jsonb;
  v_credit jsonb;
begin
  if p_user_id is null then return jsonb_build_object('ok', false, 'error', 'NO_USER'); end if;
  perform pg_advisory_xact_lock(hashtext('loan:' || p_loan_id::text));

  select * into v_loan from public.loans where id = p_loan_id for update;
  if v_loan.id is null then return jsonb_build_object('ok', false, 'error', 'LOAN_NOT_FOUND'); end if;
  if v_loan.borrower_id <> p_user_id then
    return jsonb_build_object('ok', false, 'error', 'NOT_BORROWER');
  end if;
  if v_loan.status = 'repaid' then
    return jsonb_build_object('ok', true, 'replay', true, 'loan', to_jsonb(v_loan));
  end if;
  if v_loan.status <> 'active' then
    return jsonb_build_object('ok', false, 'error', 'LOAN_NOT_ACTIVE', 'status', v_loan.status);
  end if;

  v_debit := public._sc_apply(v_loan.borrower_id, -v_loan.total_due_sc, 'loan_repayment', 'loan',
    'spend', 'loan', v_loan.id::text, jsonb_build_object('role', 'borrower', 'loan_id', v_loan.id),
    coalesce(p_client_request_id, gen_random_uuid()));
  if v_debit is null or (v_debit->>'ok')::boolean is not true then
    return jsonb_build_object('ok', false, 'error', coalesce(v_debit->>'error', 'INSUFFICIENT_FUNDS'),
      'required_sc', v_loan.total_due_sc);
  end if;

  v_credit := public._sc_apply(v_loan.lender_id, v_loan.total_due_sc, 'loan_repayment_in', 'loan',
    'earn', 'loan', v_loan.id::text, jsonb_build_object('role', 'lender', 'loan_id', v_loan.id),
    gen_random_uuid());
  if v_credit is null or (v_credit->>'ok')::boolean is not true then
    raise exception 'loan_repay credit failed for loan %', p_loan_id;
  end if;

  update public.loans
    set status = 'repaid', repaid_at = now(), updated_at = now()
    where id = p_loan_id
    returning * into v_loan;

  update public.loan_profiles set loans_repaid = loans_repaid + 1, updated_at = now()
    where user_id = v_loan.borrower_id;

  return jsonb_build_object('ok', true, 'replay', false, 'loan', to_jsonb(v_loan),
    'borrower_balance', (v_debit->>'balanceAfter')::int);
end;
$function$


-- loan_request
CREATE OR REPLACE FUNCTION public.loan_request(p_borrower_id uuid, p_principal integer, p_client_request_id uuid, p_note text DEFAULT NULL::text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
declare
  v_cfg jsonb := public.loan_config();
  v_min integer := coalesce((v_cfg->>'min_principal_sc')::int, 1);
  v_max integer := coalesce((v_cfg->>'max_principal_sc')::int, 100000);
  v_pct integer := coalesce((v_cfg->>'interest_pct')::int, 10);
  v_loan public.loans;
begin
  if p_borrower_id is null then return jsonb_build_object('ok', false, 'error', 'NO_USER'); end if;
  if p_principal is null or p_principal < v_min or p_principal > v_max then
    return jsonb_build_object('ok', false, 'error', 'INVALID_AMOUNT', 'min', v_min, 'max', v_max);
  end if;

  insert into public.loan_profiles (user_id) values (p_borrower_id)
    on conflict (user_id) do nothing;

  insert into public.loans
    (borrower_id, principal_sc, interest_pct, interest_sc, total_due_sc, status, note, client_request_id)
  values
    (p_borrower_id, p_principal, v_pct,
     round(p_principal * v_pct / 100.0)::int,
     p_principal + round(p_principal * v_pct / 100.0)::int,
     'requested', nullif(left(coalesce(p_note, ''), 200), ''), coalesce(p_client_request_id, gen_random_uuid()))
  on conflict (borrower_id, client_request_id) do nothing
  returning * into v_loan;

  if v_loan.id is null then
    select * into v_loan from public.loans
      where borrower_id = p_borrower_id and client_request_id = coalesce(p_client_request_id, gen_random_uuid());
    return jsonb_build_object('ok', true, 'replay', true, 'loan', to_jsonb(v_loan));
  end if;

  update public.loan_profiles set loans_taken = loans_taken + 1, updated_at = now()
    where user_id = p_borrower_id;

  return jsonb_build_object('ok', true, 'replay', false, 'loan', to_jsonb(v_loan));
end;
$function$


-- loan_shark_buy
CREATE OR REPLACE FUNCTION public.loan_shark_buy(p_user_id uuid, p_client_request_id uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
declare
  v_cfg jsonb := public.loan_config();
  v_fee integer := coalesce((v_cfg->>'shark_license_fee_sc')::int, 500);
  v_req integer := coalesce((v_cfg->>'shark_require_balance_sc')::int, 1500);
  v_bal integer;
  v_licensed boolean;
  v_charge jsonb;
begin
  if p_user_id is null then return jsonb_build_object('ok', false, 'error', 'NO_USER'); end if;
  perform pg_advisory_xact_lock(hashtext('loan_shark:' || p_user_id::text));

  insert into public.loan_profiles (user_id) values (p_user_id)
    on conflict (user_id) do nothing;
  select shark_license into v_licensed from public.loan_profiles where user_id = p_user_id;
  if v_licensed then
    return jsonb_build_object('ok', true, 'replay', true, 'shark_license', true);
  end if;

  select smart_coins into v_bal from public.profiles where id = p_user_id;
  if coalesce(v_bal, 0) < v_req then
    return jsonb_build_object('ok', false, 'error', 'BALANCE_TOO_LOW',
      'required_sc', v_req, 'balance', coalesce(v_bal, 0));
  end if;

  v_charge := public._sc_apply(p_user_id, -v_fee, 'loan_shark_license', 'loan',
    'spend', 'loan_shark', null, jsonb_build_object('product', 'loan_shark_license'),
    coalesce(p_client_request_id, gen_random_uuid()));
  if v_charge is null or (v_charge->>'ok')::boolean is not true then
    return coalesce(v_charge, jsonb_build_object('ok', false, 'error', 'CHARGE_FAILED'));
  end if;

  update public.loan_profiles
    set shark_license = true, shark_license_at = now(), updated_at = now()
    where user_id = p_user_id;

  return jsonb_build_object('ok', true, 'replay', false, 'shark_license', true,
    'balance_after', (v_charge->>'balanceAfter')::int);
end;
$function$


-- marketplace_claim_free_product
CREATE OR REPLACE FUNCTION public.marketplace_claim_free_product(p_product_id bigint)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare
  v_me uuid := auth.uid();
  v_prod public.marketplace_products%rowtype;
  v_reference text;
  v_rows int := 0;
begin
  if v_me is null then
    return jsonb_build_object('ok', false, 'error', 'UNAUTHENTICATED');
  end if;
  if p_product_id is null then
    return jsonb_build_object('ok', false, 'error', 'INVALID_PRODUCT');
  end if;

  select * into v_prod
    from public.marketplace_products
   where id = p_product_id
     and is_published
     and not is_archived;

  -- One answer for "not there", "unpublished" and "archived": the caller has no
  -- business distinguishing them.
  if v_prod.id is null then
    return jsonb_build_object('ok', false, 'error', 'NOT_FOUND');
  end if;

  -- Cosmetics are bought with Smart Coins through cosmetic_purchase(), which
  -- has its own idempotent ledger key. Letting them be claimed here for free
  -- would be a second, un-metered path to the same entitlement.
  if v_prod.access_type = 'cosmetic' or v_prod.kind = 'cosmetic' then
    return jsonb_build_object('ok', false, 'error', 'COSMETIC_NOT_CLAIMABLE');
  end if;

  if v_prod.access_type = 'premium' then
    -- Included-with-premium is honoured against a REAL subscription row, using
    -- the same rule the client applies in AppContext: inside `expires_at` is
    -- active, inside `grace_until` is still premium.
    if not exists (
      select 1 from public.subscriptions s
       where s.user_id = v_me
         and ((s.status = 'active' and s.expires_at > now())
           or (s.grace_until > now()))
    ) then
      return jsonb_build_object('ok', false, 'error', 'PREMIUM_ONLY');
    end if;

  elsif v_prod.access_type = 'free' then
    -- "Free" has to actually be free. A published row priced above zero while
    -- labelled free is refused rather than silently given away.
    if coalesce(v_prod.price, 0) <> 0 then
      return jsonb_build_object('ok', false, 'error', 'NOT_FREE');
    end if;

  else
    -- one-time: it must go through Paystack, where the amount is resolved
    -- server-side and the grant is made by verify-payment / the webhook.
    return jsonb_build_object('ok', false, 'error', 'PAID_PRODUCT');
  end if;

  -- Deterministic reference, so a double tap, two tabs or a retried request all
  -- collapse onto the same value. `reference` is globally UNIQUE, and so is
  -- (user_id, product_id); either constraint catches a duplicate.
  v_reference := 'claim:' || md5(p_product_id::text || ':' || v_me::text);

  insert into public.marketplace_purchases
         (user_id, product_id, amount, reference, status)
  values (v_me, p_product_id, 0, v_reference, 'complete')
  on conflict (user_id, product_id) do nothing;

  get diagnostics v_rows = row_count;

  return jsonb_build_object(
    'ok', true,
    'productId', p_product_id,
    'accessType', v_prod.access_type,
    'amount', 0,
    -- true when the row was already there, so the client can say "you already
    -- have this" instead of implying a fresh grant.
    'replay', (v_rows = 0)
  );
end;
$function$


-- my_campaign_vote
CREATE OR REPLACE FUNCTION public.my_campaign_vote(p_campaign bigint)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare
  v_user uuid := auth.uid();
  v_cand bigint;
begin
  if v_user is null then
    raise exception 'AUTH_REQUIRED' using errcode = '28000';
  end if;
  select candidate_id into v_cand
    from public.campaign_votes
   where campaign_id = p_campaign and user_id = v_user;
  return jsonb_build_object('ok', true, 'candidate_id', v_cand);
end;
$function$


-- my_cosmetics
CREATE OR REPLACE FUNCTION public.my_cosmetics()
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare
  v_me uuid := auth.uid();
begin
  if v_me is null then
    return jsonb_build_object('ok', false, 'error', 'UNAUTHENTICATED');
  end if;

  return jsonb_build_object(
    'ok', true,
    'balance', coalesce((select p.smart_coins from public.profiles p where p.id = v_me), 0),
    'items', coalesce((
      select jsonb_agg(jsonb_build_object(
               'sku', uc.sku,
               'slot', uc.slot,
               'equipped', uc.equipped,
               'scPrice', uc.sc_price,
               'acquiredAt', uc.acquired_at,
               'title', coalesce(mp.title, uc.sku),
               'description', coalesce(mp.description, ''),
               'config', coalesce(mp.cosmetic_config, '{}'::jsonb))
             order by uc.acquired_at desc)
        from public.user_cosmetics uc
        left join public.marketplace_products mp on mp.sku = uc.sku
       where uc.user_id = v_me
    ), '[]'::jsonb)
  );
end;
$function$


-- my_role
CREATE OR REPLACE FUNCTION public.my_role()
 RETURNS text
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  select role from public.profiles where id = auth.uid();
$function$


-- notifications_list
CREATE OR REPLACE FUNCTION public.notifications_list(p_limit integer DEFAULT 20, p_offset integer DEFAULT 0)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare
  v_me uuid := auth.uid();
  v_limit int := greatest(least(coalesce(p_limit, 20), 100), 1);
  v_offset int := greatest(coalesce(p_offset, 0), 0);
  v_total int;
  v_unread int;
  v_rows jsonb;
begin
  if v_me is null then
    return jsonb_build_object('ok', false, 'error', 'UNAUTHENTICATED');
  end if;

  select count(*) into v_total
    from public.notifications
   where user_id = v_me;

  select count(*) into v_unread
    from public.notifications
   where user_id = v_me and not read;

  select coalesce(jsonb_agg(row_obj order by created_at desc), '[]'::jsonb)
    into v_rows
    from (
      select jsonb_build_object(
               'id', n.id,
               'kind', n.kind,
               'actorId', n.actor_id,
               -- The pair rule: a pseudonym until the two have dueled. Being
               -- told that someone unlocked something must not hand over their
               -- real name as a side effect.
               'actorName', case
                             when n.actor_id is null then null
                             when n.actor_id = v_me then 'You'
                             else public._person_pair_name(v_me, n.actor_id)
                           end,
               'payload', coalesce(n.payload, '{}'::jsonb),
               'read', n.read,
               'createdAt', n.created_at) as row_obj,
             n.created_at
        from public.notifications n
       where n.user_id = v_me
       limit v_limit offset v_offset
    ) s;

  return jsonb_build_object(
    'ok', true,
    'total', v_total,
    'unread', v_unread,
    'notifications', v_rows
  );
end;
$function$


-- notifications_mark_read
CREATE OR REPLACE FUNCTION public.notifications_mark_read(p_ids bigint[] DEFAULT NULL::bigint[])
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare
  v_me uuid := auth.uid();
  v_marked int;
begin
  if v_me is null then
    return jsonb_build_object('ok', false, 'error', 'UNAUTHENTICATED');
  end if;

  -- p_ids NULL means "all of them". Either way the WHERE clause is pinned to
  -- auth.uid(), so one account can never clear another's inbox.
  if p_ids is null or cardinality(p_ids) = 0 then
    update public.notifications
       set read = true
     where user_id = v_me and not read;
  else
    update public.notifications
       set read = true
     where user_id = v_me and id = any(p_ids) and not read;
  end if;

  get diagnostics v_marked = row_count;

  return jsonb_build_object('ok', true, 'marked', v_marked);
end;
$function$


-- notify_achievement_unlock
CREATE OR REPLACE FUNCTION public.notify_achievement_unlock()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare
  v_ach record;
begin
  select a.name, a.emoji into v_ach from public.achievements a where a.id = new.achievement_id;

  -- One row per DISTINCT counterpart. See section 4: iterating rows (rather
  -- than people) is what told an unlocker they had unlocked something.
  insert into public.notifications (user_id, kind, actor_id, payload)
  select s.other,
         'achievement',
         new.user_id,
         jsonb_build_object(
           'name', coalesce(v_ach.name, 'Achievement'),
           'emoji', coalesce(nullif(btrim(v_ach.emoji), ''), '🏅'))
    from (
      select case when r.user_id = new.user_id then r.target_id else r.user_id end as other
        from public.user_relationships r
       where r.status = 'accepted'
         and (r.user_id = new.user_id or r.target_id = new.user_id)
    ) s
   group by s.other;

  return new;
end;
$function$


-- player_public_profile
CREATE OR REPLACE FUNCTION public.player_public_profile(p_user uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare
  v_me uuid := auth.uid();
  v_obj jsonb;
begin
  if v_me is null then
    return jsonb_build_object('ok', false, 'error', 'AUTH_REQUIRED');
  end if;
  if p_user is null then
    return jsonb_build_object('ok', false, 'error', 'INVALID_USER');
  end if;

  v_obj := public._player_profile_obj(v_me, p_user);
  if v_obj is null then
    return jsonb_build_object('ok', false, 'error', 'PROFILE_NOT_FOUND');
  end if;
  return v_obj || jsonb_build_object('ok', true);
end;
$function$


-- player_public_profiles
CREATE OR REPLACE FUNCTION public.player_public_profiles(p_users uuid[])
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare
  v_me uuid := auth.uid();
  v_out jsonb;
begin
  if v_me is null then
    return jsonb_build_object('ok', false, 'error', 'AUTH_REQUIRED');
  end if;
  if p_users is null or array_length(p_users, 1) is null then
    return jsonb_build_object('ok', true, 'profiles', '[]'::jsonb);
  end if;

  select coalesce(jsonb_agg(public._player_profile_obj(v_me, u.id)), '[]'::jsonb)
    into v_out
    from (select distinct unnest(p_users) as id) u
   where exists (select 1 from public.profiles p where p.id = u.id);

  return jsonb_build_object('ok', true, 'profiles', v_out);
end;
$function$


-- premium_offer_public
CREATE OR REPLACE FUNCTION public.premium_offer_public()
 RETURNS jsonb
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
  with cfg as (
    select coalesce(
      (select value from public.server_config where key = 'premium_offer'),
      '{}'::jsonb) as v
  )
  select jsonb_build_object(
    'enabled',      coalesce((v->>'enabled')::boolean, false),
    'starts_at',    nullif(v->>'starts_at', ''),
    'ends_at',      nullif(v->>'ends_at', ''),
    'headline',     nullif(v->>'headline', ''),
    'subline',      nullif(v->>'subline', ''),
    'eligibility_note', nullif(v->>'eligibility_note', ''),
    -- The effective state is computed here, on the server, from now(). A client
    -- cannot make an expired offer look active by editing its own clock, and a
    -- countdown that has passed simply reports `expired`.
    'state', case
      when coalesce((v->>'enabled')::boolean, false) = false then 'inactive'
      when nullif(v->>'starts_at', '') is null or nullif(v->>'ends_at', '') is null then 'inactive'
      when now() < (v->>'starts_at')::timestamptz then 'scheduled'
      when now() >= (v->>'ends_at')::timestamptz then 'expired'
      else 'active'
    end,
    'server_now',   now()
  )
  from cfg;
$function$


-- profile_privacy_get
CREATE OR REPLACE FUNCTION public.profile_privacy_get()
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare
  v_me uuid := auth.uid();
begin
  if v_me is null then
    return jsonb_build_object('ok', false, 'error', 'UNAUTHENTICATED');
  end if;

  return jsonb_build_object(
    'ok', true,
    'showProfileViews', coalesce(
      (select p.show_profile_views from public.profile_privacy p where p.user_id = v_me), false),
    'shareVisitorIdentity', coalesce(
      (select p.share_visitor_identity from public.profile_privacy p where p.user_id = v_me), false)
  );
end;
$function$


-- profile_privacy_set
CREATE OR REPLACE FUNCTION public.profile_privacy_set(p_show_profile_views boolean DEFAULT NULL::boolean, p_share_visitor_identity boolean DEFAULT NULL::boolean)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare
  v_me uuid := auth.uid();
begin
  if v_me is null then
    return jsonb_build_object('ok', false, 'error', 'UNAUTHENTICATED');
  end if;

  -- NULL means "leave this switch alone", so Settings can save one toggle
  -- without having to read-modify-write the other and clobber it.
  insert into public.profile_privacy (user_id, show_profile_views, share_visitor_identity)
  values (
    v_me,
    coalesce(p_show_profile_views, false),
    coalesce(p_share_visitor_identity, false)
  )
  on conflict (user_id) do update
    set show_profile_views = coalesce(p_show_profile_views, profile_privacy.show_profile_views),
        share_visitor_identity = coalesce(p_share_visitor_identity, profile_privacy.share_visitor_identity),
        updated_at = now();

  return public.profile_privacy_get();
end;
$function$


-- profile_view_count
CREATE OR REPLACE FUNCTION public.profile_view_count()
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare
  v_me uuid := auth.uid();
begin
  if v_me is null then
    return jsonb_build_object('ok', false, 'error', 'UNAUTHENTICATED');
  end if;
  return jsonb_build_object(
    'ok', true,
    'viewers', (
      select count(*) from public.profile_views v
       where v.profile_id = v_me
         and not public._blocked_between(v.viewer_id, v_me)),
    'views', (
      select coalesce(sum(v.view_count), 0)::int from public.profile_views v
       where v.profile_id = v_me
         and not public._blocked_between(v.viewer_id, v_me))
  );
end;
$function$


-- profile_view_list
CREATE OR REPLACE FUNCTION public.profile_view_list(p_limit integer DEFAULT 50, p_offset integer DEFAULT 0)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare
  v_me uuid := auth.uid();
  v_limit int := greatest(least(coalesce(p_limit, 50), 200), 1);
  v_offset int := greatest(coalesce(p_offset, 0), 0);
  v_total int;
  v_rows jsonb;
begin
  if v_me is null then
    return jsonb_build_object('ok', false, 'error', 'UNAUTHENTICATED');
  end if;

  select count(*) into v_total
    from public.profile_views
   where profile_id = v_me
     and not public._blocked_between(viewer_id, v_me);

  select coalesce(jsonb_agg(row_obj order by viewed_at desc), '[]'::jsonb)
    into v_rows
    from (
      select jsonb_build_object(
               'userId', v.viewer_id,
               -- The VIEWER's own switch decides whether they are named. An
               -- absent privacy row means false, so the default is unshared.
               'identified', coalesce(
                 (select vp.share_visitor_identity
                    from public.profile_privacy vp where vp.user_id = v.viewer_id), false),
               'name', case
                         when coalesce(
                                (select vp.share_visitor_identity
                                   from public.profile_privacy vp where vp.user_id = v.viewer_id), false)
                           then public._person_pair_name(v_me, v.viewer_id)
                         else null
                       end,
               'viewCount', v.view_count,
               'viewedAt', v.viewed_at) as row_obj,
             v.viewed_at
        from public.profile_views v
       where v.profile_id = v_me
         and not public._blocked_between(v.viewer_id, v_me)
       limit v_limit offset v_offset
    ) s;

  return jsonb_build_object('ok', true, 'total', v_total, 'views', v_rows);
end;
$function$


-- profile_view_record
CREATE OR REPLACE FUNCTION public.profile_view_record(p_profile uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare
  v_me uuid := auth.uid();
  v_allowed boolean;
begin
  if v_me is null then
    return jsonb_build_object('ok', false, 'error', 'UNAUTHENTICATED');
  end if;
  if p_profile is null or p_profile = v_me then
    return jsonb_build_object('ok', true, 'recorded', false);
  end if;

  -- The receiver's switch. No row, or false, means nothing is written - not
  -- an anonymous write, not a deferred one.
  select coalesce(p.show_profile_views, false) into v_allowed
    from public.profiles pr
    left join public.profile_privacy p on p.user_id = pr.id
   where pr.id = p_profile;
  if not coalesce(v_allowed, false) then
    return jsonb_build_object('ok', true, 'recorded', false);
  end if;

  -- Blocking hides you from the person you blocked, and them from you. A view
  -- is a social interaction, so it obeys the same rule as a challenge.
  if public._blocked_between(v_me, p_profile) then
    return jsonb_build_object('ok', true, 'recorded', false);
  end if;

  insert into public.profile_views (viewer_id, profile_id, view_count, viewed_at)
  values (v_me, p_profile, 1, now())
  on conflict (viewer_id, profile_id) do update
    set view_count = public.profile_views.view_count + 1,
        viewed_at = now();

  return jsonb_build_object('ok', true, 'recorded', true);
end;
$function$


-- push_notification
CREATE OR REPLACE FUNCTION public.push_notification(p_user uuid, p_kind text, p_actor uuid, p_payload jsonb)
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
begin
  insert into public.notifications (user_id, kind, actor_id, payload)
  values (p_user, coalesce(p_kind,'info'), p_actor, coalesce(p_payload, '{}'::jsonb));
end;
$function$


-- record_course_difficulty_correct
CREATE OR REPLACE FUNCTION public.record_course_difficulty_correct(p_user_id uuid, p_course_key text, p_difficulty text)
 RETURNS void
 LANGUAGE sql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  insert into public.user_course_difficulty (user_id, course_key, difficulty, correct_count, unlocked_at, updated_at)
  values (p_user_id, p_course_key, p_difficulty, 1, null, now())
  on conflict (user_id, course_key, difficulty) do update set
    correct_count = public.user_course_difficulty.correct_count + 1,
    updated_at = now();
$function$


-- record_difficulty_correct
CREATE OR REPLACE FUNCTION public.record_difficulty_correct(p_user_id uuid, p_difficulty text)
 RETURNS void
 LANGUAGE sql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  insert into public.difficulty_progress (user_id, difficulty, correct_count, unlocked_at, updated_at)
  values (p_user_id, p_difficulty, 1, null, now())
  on conflict (user_id, difficulty) do update set
    correct_count = public.difficulty_progress.correct_count + 1,
    updated_at = now();
$function$


-- record_difficulty_correct
CREATE OR REPLACE FUNCTION public.record_difficulty_correct(p_user_id uuid, p_difficulty text, p_course_key text DEFAULT 'global'::text)
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
begin
  insert into public.difficulty_progress (user_id, course_key, difficulty, correct_count, unlocked_at, updated_at)
  values (p_user_id, p_course_key, p_difficulty, 1, null, now())
  on conflict (user_id, course_key, difficulty) do update set
    correct_count = public.difficulty_progress.correct_count + 1,
    updated_at = now();
end;
$function$


-- record_duel_response
CREATE OR REPLACE FUNCTION public.record_duel_response(p_round_id bigint, p_round_index integer, p_correct boolean)
 RETURNS integer
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare uid uuid := auth.uid();
begin
  insert into public.duel_responses (round_id, user_id, round_index, correct, answered)
  values (p_round_id, uid, p_round_index, coalesce(p_correct,false), true)
  on conflict (round_id, user_id, round_index) do update
    set correct = excluded.correct, answered = true;
  update public.duel_rounds
     set a_score = (a_score + case when auth.uid() = opponent_a and p_correct then 1 else 0 end),
         b_score = (b_score + case when auth.uid() = opponent_b and p_correct then 1 else 0 end)
   where id = p_round_id and (opponent_a = uid or opponent_b = uid);
  return (select case
            when uid = opponent_a then a_score
            else b_score end
          from public.duel_rounds where id = p_round_id);
end;
$function$


-- record_question_seen
CREATE OR REPLACE FUNCTION public.record_question_seen(p_user_id uuid, p_question_id text, p_correct boolean)
 RETURNS void
 LANGUAGE sql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  insert into public.user_question_history
    (user_id, question_id, times_seen, last_seen, last_answered, last_result,
     correct_count, attempt_count, updated_at)
  values
    (p_user_id, p_question_id, 1, now(), now(), p_correct,
     case when p_correct then 1 else 0 end, 1, now())
  on conflict (user_id, question_id) do update set
    times_seen = public.user_question_history.times_seen + 1,
    last_seen = now(),
    last_answered = now(),
    last_result = p_correct,
    correct_count = public.user_question_history.correct_count + case when p_correct then 1 else 0 end,
    attempt_count = public.user_question_history.attempt_count + 1,
    updated_at = now();
$function$


-- refresh_duel_risk
CREATE OR REPLACE FUNCTION public.refresh_duel_risk(p_user_id uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare
  v_score integer := 0;
  v_due integer;
  v_wins24 integer;
  v_matches24 integer;
  v_streak int;
  v_wr7 numeric;
  v_seen7 integer;
  v_wins7 integer;
  v_pairs integer;
  v_tier text;
begin
  if p_user_id is null then
    return jsonb_build_object('ok', false, 'error', 'NO_USER');
  end if;

  -- Abusive daily volume (SC faucet + duel farming).
  select count(*) into v_matches24
    from public.duels
    where user_id = p_user_id and created_at > now() - interval '24 hours';
  v_due := greatest(0, v_matches24 - 8);
  v_score := v_score + least(30, v_due * 6);

  select count(*) into v_wins24
    from public.duels
    where user_id = p_user_id
      and outcome = 'win'
      and created_at > now() - interval '24 hours';
  if v_wins24 >= 12 then
    v_score := v_score + 30;
  end if;

  -- REMATCH PROTECTION: 5+ duels vs the same opponent within 24h signals
  -- collusive/stat-farming rematch loops. Accumulates risk (not a hard block).
  select coalesce(max(c), 0) into v_pairs
  from (
    select count(*) as c
      from public.duels
      where user_id = p_user_id
        and opponent_id is not null
        and created_at > now() - interval '24 hours'
      group by opponent_id
  ) t;
  if v_pairs >= 5 then
    v_score := v_score + 40;
  end if;

  -- Abnormal 7-day win rate against HUMAN opponents (House is excluded from
  -- competitive_stats but still lands in duels — restrict to human duels).
  select count(*), count(*) filter (where outcome = 'win'),
         round(count(*) filter (where outcome = 'win')::numeric
               / nullif(count(*), 0), 3)
    into v_seen7, v_wins7, v_wr7
  from public.duels
  where user_id = p_user_id
    and opponent_id is not null
    and created_at > now() - interval '7 days';
  if v_seen7 >= 5 and v_wr7 >= 0.98 then
    v_score := v_score + 40;
  end if;

  -- Loss streaks can signal throw-farming (deliberately feeding wins).
  select count(*) into v_streak
  from (
    select d.outcome
      from public.duels d
      where d.user_id = p_user_id
      order by d.created_at desc
      limit 5
  ) s
  where s.outcome = 'loss';
  if v_streak >= 5 then
    v_score := v_score + 20;
  end if;

  v_score := least(100, v_score);
  v_tier := case
    when v_score >= 90 then 'frozen'
    when v_score >= 70 then 'limited'
    when v_score >= 40 then 'caution'
    else 'safe'
  end;

  insert into public.competitive_stats (user_id, risk_score, risk_tier, updated_at)
  values (p_user_id, v_score, v_tier, now())
  on conflict (user_id) do update set
    risk_score = excluded.risk_score,
    risk_tier  = excluded.risk_tier,
    updated_at = now();

  return jsonb_build_object('ok', true, 'score', v_score, 'tier', v_tier,
                            'matches24h', v_matches24, 'wins24h', v_wins24,
                            'rematchPairs24h', v_pairs, 'wins7d', v_wins7,
                            'winRate7d', v_wr7);
end;
$function$


-- register_session
CREATE OR REPLACE FUNCTION public.register_session(p_user_id uuid, p_session_id text, p_device_identifier text DEFAULT ''::text)
 RETURNS bigint
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare
  new_id bigint;
begin
  -- Revoke any prior active sessions for this user (force single-device).
  update public.user_sessions
     set is_active = false, revoked_at = now()
   where user_id = p_user_id and is_active = true;

  insert into public.user_sessions (user_id, session_id, device_identifier)
  values (p_user_id, p_session_id, coalesce(p_device_identifier, ''))
  returning id into new_id;

  return new_id;
end;
$function$


-- register_session
CREATE OR REPLACE FUNCTION public.register_session(p_user_id uuid, p_session_id text, p_device_identifier text DEFAULT ''::text, p_grace_seconds integer DEFAULT 600)
 RETURNS bigint
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare
  new_id bigint;
begin
  -- Revoke only devices that have gone quiet for longer than the grace window.
  update public.user_sessions
     set is_active = false, revoked_at = now()
   where user_id = p_user_id
     and is_active = true
     and session_id <> p_session_id
     and last_seen < now() - make_interval(secs => p_grace_seconds);

  -- This device always registers/touches as active.
  insert into public.user_sessions (user_id, session_id, device_identifier, is_active, last_seen)
  values (p_user_id, p_session_id, coalesce(p_device_identifier, ''), true, now())
  on conflict (session_id) do update
    set is_active = true, last_seen = now(),
        device_identifier = coalesce(excluded.device_identifier, public.user_sessions.device_identifier)
  returning id into new_id;

  return new_id;
end;
$function$


-- register_session_soft
CREATE OR REPLACE FUNCTION public.register_session_soft(p_user_id uuid, p_session_id text, p_device_identifier text DEFAULT ''::text)
 RETURNS bigint
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare
  row_id bigint;
begin
  insert into public.user_sessions (user_id, session_id, device_identifier, is_active, last_seen)
  values (p_user_id, p_session_id, coalesce(p_device_identifier, ''), true, now())
  on conflict (session_id) do update
    set is_active = true, last_seen = now(),
        device_identifier = coalesce(excluded.device_identifier, public.user_sessions.device_identifier)
  returning id into row_id;

  return row_id;
end;
$function$


-- remove_relationship
CREATE OR REPLACE FUNCTION public.remove_relationship(p_other uuid)
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare
  v_me uuid := auth.uid();
begin
  if v_me is null or p_other is null then
    return;
  end if;
  delete from public.user_relationships r
   where (r.user_id = v_me and r.target_id = p_other)
      or (r.target_id = v_me and r.user_id = p_other);
end;
$function$


-- request_relationship
CREATE OR REPLACE FUNCTION public.request_relationship(p_target uuid, p_type text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare
  v_me    uuid := auth.uid();
  v_type  text := coalesce(nullif(btrim(p_type), ''), 'friend');
  v_lo    uuid;
  v_hi    uuid;
  v_id    bigint;
begin
  -- v77's lesson, kept: with auth.uid() NULL every `x <> auth.uid()` is NULL,
  -- not TRUE, and PL/pgSQL reads that as "guard not taken".
  if v_me is null then
    return jsonb_build_object('ok', false, 'error', 'unauthenticated');
  end if;
  if p_target is null then
    return jsonb_build_object('ok', false, 'error', 'invalid_target');
  end if;
  if p_target = v_me then
    return jsonb_build_object('ok', false, 'error', 'cannot_add_self');
  end if;
  if v_type not in ('friend', 'rival') then
    return jsonb_build_object('ok', false, 'error', 'invalid_type');
  end if;
  if public._blocked_between(v_me, p_target) then
    return jsonb_build_object('ok', false, 'error', 'blocked');
  end if;

  -- Lock the SORTED pair, so A->B and B->A requests serialise against each
  -- other instead of both passing the exists() check below.
  v_lo := least(v_me, p_target);
  v_hi := greatest(v_me, p_target);
  perform pg_advisory_xact_lock(hashtext('relationship:' || v_lo::text || '>' || v_hi::text));

  if exists (select 1 from public.user_relationships r
               where (r.user_id = v_me and r.target_id = p_target)
                  or (r.target_id = v_me and r.user_id = p_target)) then
    return jsonb_build_object('ok', false, 'error', 'already_related');
  end if;

  insert into public.user_relationships (user_id, target_id, rel_type, status)
  values (v_me, p_target, v_type, 'pending')
  returning id into v_id;

  return jsonb_build_object('ok', true, 'id', v_id);
end;
$function$


-- reset_course_quota
CREATE OR REPLACE FUNCTION public.reset_course_quota(p_user_id uuid)
 RETURNS void
 LANGUAGE sql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  delete from public.user_course_quota where user_id = p_user_id;
$function$


-- respond_duel_challenge
CREATE OR REPLACE FUNCTION public.respond_duel_challenge(p_challenge_id bigint, p_accept boolean)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare ch public.duel_challenges;
begin
  select * into ch from public.duel_challenges where id = p_challenge_id;
  if ch is null or ch.target_id <> auth.uid() then
    return jsonb_build_object('error','not_found');
  end if;
  update public.duel_challenges
     set status = case when p_accept then 'accepted' else 'declined' end, responded_at = now()
   where id = p_challenge_id;
  return jsonb_build_object('ok', true, 'accepted', p_accept);
end;
$function$


-- respond_relationship
CREATE OR REPLACE FUNCTION public.respond_relationship(p_rel_id bigint, p_accept boolean)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare
  v_me uuid := auth.uid();
  v_rel public.user_relationships;
begin
  if v_me is null then
    return jsonb_build_object('ok', false, 'error', 'unauthenticated');
  end if;

  select * into v_rel
    from public.user_relationships
   where id = p_rel_id
     for update;
  if v_rel is null then
    return jsonb_build_object('ok', false, 'error', 'not_found_or_not_target');
  end if;
  if v_rel.target_id is null or v_rel.target_id <> v_me then
    return jsonb_build_object('ok', false, 'error', 'not_found_or_not_target');
  end if;
  if v_rel.status <> 'pending' then
    return jsonb_build_object('ok', false, 'error', 'already_answered');
  end if;

  -- A block raised between the request and the reply wins over the reply.
  if public._blocked_between(v_me, v_rel.user_id) then
    delete from public.user_relationships where id = p_rel_id;
    return jsonb_build_object('ok', false, 'error', 'blocked');
  end if;

  if p_accept then
    -- NOTE: the v77 mirror insert (target_id -> user_id) is deliberately GONE.
    -- Section 3a makes one row per unordered pair, so the mirror is now
    -- impossible; direction means only "who sent it", which is all
    -- friend_list and notify_achievement_unlock ever read.
    update public.user_relationships
       set status = 'accepted', responded_at = now()
     where id = p_rel_id;
    return jsonb_build_object('ok', true, 'id', p_rel_id);
  end if;

  delete from public.user_relationships where id = p_rel_id;
  return jsonb_build_object('ok', true, 'rejected', true);
end;
$function$


-- revoke_session
CREATE OR REPLACE FUNCTION public.revoke_session(p_user_id uuid, p_session_id text, p_device_identifier text DEFAULT ''::text)
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
begin
  update public.user_sessions
     set is_active = false, revoked_at = now()
   where user_id = p_user_id
     and (
       p_session_id <> '' and session_id = p_session_id
       or (p_session_id = '' and p_device_identifier <> '' and device_identifier = p_device_identifier)
     );
end;
$function$


-- sc_claim_daily
CREATE OR REPLACE FUNCTION public.sc_claim_daily()
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare
  v_user uuid := auth.uid();
begin
  if v_user is null then
    return jsonb_build_object('ok', false, 'error', 'UNAUTHENTICATED');
  end if;
  if not public._sc_faucets_enabled() then
    return jsonb_build_object('ok', false, 'error', 'FAUCETS_DISABLED',
                              'balance', coalesce((select smart_coins from public.profiles where id = v_user), 0));
  end if;
  return jsonb_build_object('ok', false, 'error', 'DAILY_DISABLED');
end;
$function$


-- sc_earned_total
CREATE OR REPLACE FUNCTION public.sc_earned_total(p_user uuid DEFAULT NULL::uuid)
 RETURNS integer
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare
  v_user uuid := coalesce(p_user, auth.uid());
  v_total bigint;
begin
  if v_user is null then
    return 0;
  end if;
  -- Lifetime EARNED = every credit, ignoring debits. Spending, transferring,
  -- borrowing and repaying all reduce the balance but must NOT reduce "earned".
  select coalesce(sum(greatest(l.amount, 0)), 0)
    into v_total
    from public.smart_coin_ledger l
   where l.user_id = v_user
     and l.status = 'verified';
  return least(coalesce(v_total, 0), 2147483647)::integer;
end;
$function$


-- sc_record_fail_penalty
CREATE OR REPLACE FUNCTION public.sc_record_fail_penalty(p_ref_type text DEFAULT NULL::text, p_ref_id text DEFAULT NULL::text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare
  v_user uuid := auth.uid();
begin
  if v_user is null then
    return jsonb_build_object('ok', false, 'error', 'UNAUTHENTICATED');
  end if;
  return jsonb_build_object('ok', true, 'amount', 0, 'balance',
    coalesce((select smart_coins from public.profiles where id = v_user), 0));
end;
$function$


-- sc_record_streak_break
CREATE OR REPLACE FUNCTION public.sc_record_streak_break(p_freeze_used boolean DEFAULT false)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare
  v_user uuid := auth.uid();
begin
  if v_user is null then
    return jsonb_build_object('ok', false, 'error', 'UNAUTHENTICATED');
  end if;

  if p_freeze_used then
    return jsonb_build_object('ok', true, 'absorbed', true,
                              'balance', coalesce((select smart_coins from public.profiles where id = v_user), 0));
  end if;

  return public._sc_apply(v_user, -5, 'streak_break', 'streak', 'penalty');
end;
$function$


-- sc_server_adjust
CREATE OR REPLACE FUNCTION public.sc_server_adjust(p_user_id uuid, p_amount integer, p_reason text DEFAULT 'admin_adjust'::text, p_metadata jsonb DEFAULT '{}'::jsonb, p_client_request_id uuid DEFAULT NULL::uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
begin
  return public._sc_apply(p_user_id, p_amount, p_reason, 'admin', 'adjust',
                          null, null, p_metadata, p_client_request_id);
end;
$function$


-- sc_spend
CREATE OR REPLACE FUNCTION public.sc_spend(p_product_key text, p_ref_type text DEFAULT NULL::text, p_ref_id text DEFAULT NULL::text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare
  v_user uuid := auth.uid();
  v_price integer;
begin
  if v_user is null then
    return jsonb_build_object('ok', false, 'error', 'UNAUTHENTICATED');
  end if;

  select price into v_price
  from public.sc_product_catalog
  where product_key = p_product_key and is_active;

  if v_price is null then
    return jsonb_build_object('ok', false, 'error', 'PRODUCT_UNAVAILABLE');
  end if;

  return public._sc_apply(v_user, -v_price, 'powerup_spend', 'powerup', 'spend',
                          p_ref_type, p_ref_id,
                          jsonb_build_object('product', p_product_key));
end;
$function$


-- sc_transfer
CREATE OR REPLACE FUNCTION public.sc_transfer(p_to_user uuid, p_amount integer, p_request uuid DEFAULT NULL::uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare
  v_me uuid := auth.uid();
  v_cfg jsonb;
  v_min int; v_max int; v_daily int; v_hourly int; v_fee int;
  v_req uuid := coalesce(p_request, gen_random_uuid());
  v_to_prof public.profiles%rowtype;
  v_day_total int; v_hour_count int;
  v_out jsonb; v_in jsonb;
begin
  if v_me is null then
    return jsonb_build_object('ok', false, 'error', 'UNAUTHENTICATED');
  end if;

  v_cfg := coalesce((select c.value from public.server_config c where c.key = 'transfers'),
                    '{"min_sc":1,"max_sc":200,"daily_cap_sc":500,"hourly_count":10,"fee_sc":0}'::jsonb);
  if coalesce((v_cfg ->> 'enabled')::boolean, true) is not true then
    return jsonb_build_object('ok', false, 'error', 'TRANSFERS_DISABLED');
  end if;

  v_min := coalesce((v_cfg ->> 'min_sc')::int, 1);
  v_max := coalesce((v_cfg ->> 'max_sc')::int, 200);
  v_daily := coalesce((v_cfg ->> 'daily_cap_sc')::int, 500);
  v_hourly := coalesce((v_cfg ->> 'hourly_count')::int, 10);
  v_fee := coalesce((v_cfg ->> 'fee_sc')::int, 0);

  if p_to_user is null then
    return jsonb_build_object('ok', false, 'error', 'INVALID_RECIPIENT');
  end if;
  if p_to_user = v_me then
    return jsonb_build_object('ok', false, 'error', 'SELF_TRANSFER');
  end if;
  if p_amount is null or p_amount < v_min or p_amount > v_max then
    return jsonb_build_object('ok', false, 'error', 'INVALID_AMOUNT',
                              'min', v_min, 'max', v_max);
  end if;

  select * into v_to_prof from public.profiles where id = p_to_user;
  if v_to_prof.id is null or not v_to_prof.is_activated then
    return jsonb_build_object('ok', false, 'error', 'RECIPIENT_NOT_ELIGIBLE');
  end if;

  -- Caps are counted from the LEDGER, which only records verified movements, so
  -- a failed or replayed transfer can never consume allowance.
  select coalesce(sum(greatest(-l.amount, 0)), 0) into v_day_total
    from public.smart_coin_ledger l
   where l.user_id = v_me
     and l.reason = 'sc_transfer_out'
     and l.status = 'verified'
     and l.created_at >= date_trunc('day', now());
  if v_day_total + p_amount > v_daily then
    return jsonb_build_object('ok', false, 'error', 'DAILY_CAP_REACHED',
                              'cap', v_daily, 'sentToday', v_day_total);
  end if;

  select count(*) into v_hour_count
    from public.smart_coin_ledger l
   where l.user_id = v_me
     and l.reason = 'sc_transfer_out'
     and l.status = 'verified'
     and l.created_at >= now() - interval '1 hour';
  if v_hour_count >= v_hourly then
    return jsonb_build_object('ok', false, 'error', 'HOURLY_CAP_REACHED',
                              'cap', v_hourly);
  end if;

  -- Serialise both wallets in a fixed order so two concurrent transfers between
  -- the same pair cannot deadlock.
  perform pg_advisory_xact_lock(hashtext('sc_xfer:' || least(v_me::text, p_to_user::text)));
  perform pg_advisory_xact_lock(hashtext('sc_xfer:' || greatest(v_me::text, p_to_user::text)));

  v_out := public._sc_apply(v_me, -(p_amount + v_fee), 'sc_transfer_out', 'transfer',
                            'spend', 'sc_transfer', v_req::text,
                            jsonb_build_object('to', p_to_user), v_req);
  -- `_sc_apply` returns the resulting balance under `balanceAfter` (and
  -- `balanceAfter` is null on an idempotent replay), so read THAT key - asking
  -- for `balance` silently returns null and the client cannot refresh its pill.
  if coalesce((v_out ->> 'ok')::boolean, false) is not true then
    return jsonb_build_object('ok', false, 'error',
                              coalesce(v_out ->> 'error', 'TRANSFER_FAILED'),
                              'balance', v_out ->> 'balanceAfter');
  end if;

  -- The credit uses a DERIVED id, so the two legs are separately idempotent:
  -- a replayed debit can never mint a second credit.
  v_in := public._sc_apply(p_to_user, p_amount, 'sc_transfer_in', 'transfer',
                           'earn', 'sc_transfer', v_req::text,
                           jsonb_build_object('from', v_me),
                           md5('sc_transfer_in:' || v_req::text)::uuid);
  if coalesce((v_in ->> 'ok')::boolean, false) is not true then
    raise exception 'TRANSFER_CREDIT_FAILED: %', coalesce(v_in ->> 'error', 'unknown');
  end if;

  return jsonb_build_object('ok', true, 'amount', p_amount, 'fee', v_fee,
                            'balance', v_out ->> 'balanceAfter',
                            'toBalance', v_in ->> 'balanceAfter');
end;
$function$


-- scholar_search
CREATE OR REPLACE FUNCTION public.scholar_search(p_query text DEFAULT NULL::text, p_limit integer DEFAULT 25)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare
  v_user uuid := auth.uid();
  v_q text := nullif(btrim(coalesce(p_query, '')), '');
  v_limit int := greatest(least(coalesce(p_limit, 25), 50), 1);
  v_out jsonb;
begin
  if v_user is null then
    return jsonb_build_object('ok', false, 'error', 'UNAUTHENTICATED');
  end if;

  -- _player_ranks() is materialised once rather than re-evaluated per result
  -- row.
  --
  -- Its output column is `rank`, NOT `r`. `r` is only the alias of the inner
  -- subquery inside its body; for a set-returning function Postgres names the
  -- result columns after the OUT parameters (proargnames = user_id, rank).
  -- Selecting `r` here raises `column "r" does not exist` and the whole RPC
  -- fails - which is what the first live run of e2e-relationships caught.
  with rk as materialized (
         select user_id, rank as rn from public._player_ranks()
       ),
       cand as (
         select p.id,
                p.identity_name,
                coalesce(nullif(btrim(p.identity_name), ''), coalesce(p.full_name, '')) as sort_name,
                case
                  when rel.status = 'accepted'      then rel.rel_type
                  when rel.status = 'pending' and rel.user_id = v_user then 'pending_out'
                  when rel.status = 'pending'       then 'pending_in'
                  else 'none'
                end as rel_status,
                rel.rel_type
           from public.profiles p
           -- One row per pair (v89 pair-unique index), but the caller may be on
           -- either side of it, so join both directions.
           left join public.user_relationships rel
                  on ((rel.user_id = v_user and rel.target_id = p.id)
                   or (rel.target_id = v_user and rel.user_id = p.id))
          where p.id <> v_user
            and p.is_activated
            and (v_q is null
              or p.identity_name ilike '%' || v_q || '%'
              or p.full_name ilike '%' || v_q || '%'
              or substr(md5(p.id::text), 1, 6) ilike '%' || v_q || '%')
            and not public._blocked_between(v_user, p.id)
          order by lower(coalesce(nullif(btrim(p.identity_name), ''), coalesce(p.full_name, '')))
          limit v_limit
       )
  select jsonb_build_object(
           'ok', true,
           'query', v_q,
           'results', coalesce((
             select jsonb_agg(jsonb_build_object(
                      'userId', c.id,
                      'name', public._person_pair_name(v_user, c.id),
                      'hasIdentityName', coalesce(nullif(btrim(c.identity_name), ''), '') <> '',
                      'relStatus', c.rel_status,
                      'relType', c.rel_type,
                      'rank', rk.rn
                    ) order by lower(c.sort_name))
               from cand c
               left join rk on rk.user_id = c.id
           ), '[]'::jsonb)
         )
    into v_out;

  return v_out;
end;
$function$


-- send_duel_challenge
CREATE OR REPLACE FUNCTION public.send_duel_challenge(p_target uuid, p_mode text, p_stake integer)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
begin
  if p_target = auth.uid() then return jsonb_build_object('error','self_challenge'); end if;
  insert into public.duel_challenges (challenger_id, target_id, mode, stake)
  values (auth.uid(), p_target, coalesce(p_mode,'duel'), coalesce(p_stake,0));
  return jsonb_build_object('ok', true);
end;
$function$


-- server_config_get
CREATE OR REPLACE FUNCTION public.server_config_get(p_key text)
 RETURNS jsonb
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
  select value from public.server_config where key = p_key;
$function$


-- session_is_active
CREATE OR REPLACE FUNCTION public.session_is_active(p_user_id uuid, p_session_id text)
 RETURNS boolean
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  select coalesce((
    select is_active from public.user_sessions
     where user_id = p_user_id and session_id = p_session_id
     order by created_at desc limit 1
  ), false);
$function$


-- set_community_updated_at
CREATE OR REPLACE FUNCTION public.set_community_updated_at()
 RETURNS trigger
 LANGUAGE plpgsql
AS $function$
BEGIN
    NEW.updated_at = NOW();
    RETURN NEW;
END;
$function$


-- settle_duel_round
CREATE OR REPLACE FUNCTION public.settle_duel_round(p_round_id bigint)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare r public.duel_rounds;
begin
  select * into r from public.duel_rounds where id = p_round_id;
  if r is null then return jsonb_build_object('error','not_found'); end if;
  if r.status = 'completed' then
    return jsonb_build_object('winner', r.winner, 'a_score', r.a_score, 'b_score', r.b_score, 'already', true);
  end if;
  update public.duel_rounds
     set status='completed', completed_at=now(),
         winner = case
            when a_score > b_score then opponent_a
            when b_score > a_score then opponent_b
            when opponent_b is null and a_score > 0 then opponent_a
            else null end
   where id = p_round_id
   returning * into r;
  return jsonb_build_object('winner', r.winner, 'a_score', r.a_score, 'b_score', r.b_score, 'draw', r.winner is null);
end;
$function$


-- social_activity_feed
CREATE OR REPLACE FUNCTION public.social_activity_feed(p_limit integer DEFAULT 40, p_offset integer DEFAULT 0)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare
  v_me uuid := auth.uid();
  v_limit int := greatest(least(coalesce(p_limit, 40), 100), 1);
  v_offset int := greatest(coalesce(p_offset, 0), 0);
  v_rows jsonb;
begin
  if v_me is null then
    return jsonb_build_object('ok', false, 'error', 'unauthenticated');
  end if;

  with counterparts as (
    select distinct case when r.user_id = v_me then r.target_id else r.user_id end as other
      from public.user_relationships r
     where r.status = 'accepted'
       and (r.user_id = v_me or r.target_id = v_me)
  )
  select coalesce(jsonb_agg(row_obj order by occurred_at desc), '[]'::jsonb)
    into v_rows
    from (
      select jsonb_build_object(
               'id', e.id,
               'scope', case when e.user_id = v_me then 'you' else 'friend' end,
               'userId', e.user_id,
               'name', case when e.user_id = v_me
                            then public._person_name(v_me, 'pseudonym')
                            else public._person_pair_name(v_me, e.user_id) end,
               'kind', e.kind,
               'title', e.title,
               'detail', e.detail,
               'emoji', e.emoji,
               'metadata', e.metadata,
               'occurredAt', e.occurred_at
             ) as row_obj,
             e.occurred_at
        from public.social_activity_events e
       where (e.user_id = v_me or e.user_id in (select other from counterparts))
         and not public._blocked_between(v_me, e.user_id)
       order by e.occurred_at desc
       limit v_limit offset v_offset
    ) s;

  return jsonb_build_object('ok', true, 'activity', coalesce(v_rows, '[]'::jsonb));
end;
$function$


-- social_activity_on_competitive_stats
CREATE OR REPLACE FUNCTION public.social_activity_on_competitive_stats()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare
  v_rank int;
begin
  if coalesce(new.one_v_one_wins, 0) <= coalesce(old.one_v_one_wins, 0)
     and coalesce(new.three_v_three_wins, 0) <= coalesce(old.three_v_three_wins, 0) then
    return new;
  end if;

  select r.rank into v_rank
    from (
      select b.user_id,
             row_number() over (
               order by (b.parts ->> 'score')::int desc,
                        (b.parts ->> 'threeVThreeWins')::int desc,
                        (b.parts ->> 'oneVOneWins')::int desc,
                        (b.parts ->> 'wins')::int desc,
                        b.sc_balance desc,
                        b.user_id asc
             ) as rank
        from public.v_competitive_base b
    ) r
   where r.user_id = new.user_id;

  if v_rank is not null and v_rank <= 50 then
    perform public._social_activity_log(
      new.user_id,
      'rank_up',
      format('Reached global rank #%s', v_rank),
      'Climbed into the top 50.',
      '🏅',
      'rank:' || v_rank::text,
      jsonb_build_object('rank', v_rank),
      now()
    );
  end if;
  return new;
end;
$function$


-- social_activity_on_match
CREATE OR REPLACE FUNCTION public.social_activity_on_match()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
begin
  if new.status = 'completed'
     and new.winner_id is not null
     and (tg_op = 'INSERT' or old.status is distinct from 'completed'
          or old.winner_id is distinct from new.winner_id) then
    perform public._social_activity_log(
      new.winner_id,
      'duel_win',
      case when new.match_type = 'triple' then 'Won a 3v3 duel' else 'Won a 1v1 duel' end,
      format('%s SC stake', new.stake),
      '⚔️',
      'match-win:' || new.id::text,
      jsonb_build_object('matchId', new.id, 'matchType', new.match_type,
                         'stake', new.stake),
      coalesce(new.completed_at, now())
    );
  end if;
  return new;
end;
$function$


-- social_activity_on_quiz
CREATE OR REPLACE FUNCTION public.social_activity_on_quiz()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
begin
  if new.passed then
    perform public._social_activity_log(
      new.user_id,
      'study',
      'Completed a study round',
      concat_ws(' - ',
        nullif(btrim(coalesce(new.subject, '')), ''),
        nullif(btrim(coalesce(new.difficulty, '')), ''),
        format('%s/%s', new.score, new.total)),
      '📚',
      'quiz:' || new.id::text,
      jsonb_build_object('quizId', new.id, 'subject', new.subject,
                         'difficulty', new.difficulty, 'score', new.score,
                         'total', new.total),
      new.created_at
    );
  end if;
  return new;
end;
$function$


-- social_activity_on_streak
CREATE OR REPLACE FUNCTION public.social_activity_on_streak()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
begin
  if new.streak is not null and new.streak >= 3
     and new.streak > coalesce(old.streak, 0)
     and (new.streak in (3, 7, 14, 30, 50, 100) or mod(new.streak, 30) = 0) then
    perform public._social_activity_log(
      new.id,
      'streak',
      format('%s-day study streak', new.streak),
      'Consistency compounds.',
      '🔥',
      'streak:' || new.streak::text,
      jsonb_build_object('streak', new.streak),
      now()
    );
  end if;
  return new;
end;
$function$


-- social_loan_cancel
CREATE OR REPLACE FUNCTION public.social_loan_cancel(p_loan_id uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare
  v_me uuid := auth.uid();
begin
  if v_me is null then
    return jsonb_build_object('ok', false, 'error', 'unauthenticated');
  end if;

  perform public._social_loan_sweep(v_me);

  update public.social_loans
     set status = 'cancelled', updated_at = now()
   where id = p_loan_id
     and borrower_id = v_me
     and status = 'pending';

  if not found then
    return jsonb_build_object('ok', false, 'error', 'not_found');
  end if;
  return jsonb_build_object('ok', true, 'status', 'cancelled');
end;
$function$


-- social_loan_config
CREATE OR REPLACE FUNCTION public.social_loan_config()
 RETURNS jsonb
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  select coalesce(
    public.server_config_get('social_loans'),
    '{"enabled":true,"min_principal_sc":5,"max_principal_sc":50,"min_interest_pct":0,"max_interest_pct":25,"min_term_days":1,"max_term_days":14,"borrower_max_active":1,"lender_max_active":3,"lender_max_outstanding_sc":100,"pending_expiry_hours":72,"grace_hours":24}'::jsonb
  );
$function$


-- social_loan_repay
CREATE OR REPLACE FUNCTION public.social_loan_repay(p_loan_id uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare
  v_me uuid := auth.uid();
  v_loan public.social_loans;
  v_debit jsonb;
  v_credit jsonb;
begin
  if v_me is null then
    return jsonb_build_object('ok', false, 'error', 'unauthenticated');
  end if;
  if p_loan_id is null then
    return jsonb_build_object('ok', false, 'error', 'not_found');
  end if;

  perform public._social_loan_sweep(v_me);
  perform pg_advisory_xact_lock(hashtext('social_loan:' || p_loan_id::text));

  select * into v_loan
    from public.social_loans
   where id = p_loan_id
     for update;

  if v_loan.id is null or v_loan.borrower_id <> v_me then
    return jsonb_build_object('ok', false, 'error', 'not_found');
  end if;
  if v_loan.status = 'repaid' then
    return jsonb_build_object('ok', true, 'replay', true, 'status', 'repaid',
                              'loan', to_jsonb(v_loan));
  end if;
  if v_loan.status <> 'active' then
    return jsonb_build_object('ok', false, 'error', v_loan.status, 'status', v_loan.status);
  end if;

  v_debit := public._sc_apply(
    v_me, -v_loan.total_due_sc, 'social_loan_repayment', 'social', 'transfer',
    'social_loan', v_loan.id::text,
    jsonb_build_object('role', 'borrower', 'loan_id', v_loan.id),
    gen_random_uuid()
  );
  if v_debit is null or (v_debit->>'ok')::boolean is not true then
    return jsonb_build_object('ok', false, 'error', 'insufficient_funds',
                              'required', v_loan.total_due_sc);
  end if;

  v_credit := public._sc_apply(
    v_loan.lender_id, v_loan.total_due_sc, 'social_loan_repayment_in', 'social', 'transfer',
    'social_loan', v_loan.id::text,
    jsonb_build_object('role', 'lender', 'loan_id', v_loan.id),
    gen_random_uuid()
  );
  if v_credit is null or (v_credit->>'ok')::boolean is not true then
    raise exception 'social_loan_repay credit failed for loan %', p_loan_id;
  end if;

  update public.social_loans
     set status = 'repaid',
         repaid_at = now(),
         repayment_debit_ledger_id = (v_debit->>'ledgerId')::bigint,
         repayment_credit_ledger_id = (v_credit->>'ledgerId')::bigint,
         updated_at = now()
   where id = p_loan_id
   returning * into v_loan;

  perform public.push_notification(
    v_loan.lender_id, 'loan_repaid', v_me,
    jsonb_build_object('loanId', v_loan.id, 'amount', v_loan.total_due_sc,
                       'href', '/leaderboard?tab=wallet&view=loans',
                       'title', 'Loan repaid'));

  return jsonb_build_object('ok', true, 'replay', false, 'status', 'repaid',
                            'loan', to_jsonb(v_loan),
                            'balanceAfter', (v_debit->>'balanceAfter')::int);
end;
$function$


-- social_loan_request
CREATE OR REPLACE FUNCTION public.social_loan_request(p_lender_id uuid, p_principal integer, p_interest_pct integer DEFAULT 0, p_term_days integer DEFAULT 7, p_note text DEFAULT NULL::text, p_client_request_id uuid DEFAULT NULL::uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare
  v_me uuid := auth.uid();
  v_cfg jsonb := public.social_loan_config();
  v_min int := coalesce((v_cfg->>'min_principal_sc')::int, 5);
  v_max int := coalesce((v_cfg->>'max_principal_sc')::int, 50);
  v_min_pct int := coalesce((v_cfg->>'min_interest_pct')::int, 0);
  v_max_pct int := coalesce((v_cfg->>'max_interest_pct')::int, 25);
  v_min_days int := coalesce((v_cfg->>'min_term_days')::int, 1);
  v_max_days int := coalesce((v_cfg->>'max_term_days')::int, 14);
  v_expiry_hours int := coalesce((v_cfg->>'pending_expiry_hours')::int, 72);
  v_interest int := coalesce(p_interest_pct, 0);
  v_term int := coalesce(p_term_days, 7);
  v_interest_sc int;
  v_active int;
  v_client uuid := coalesce(p_client_request_id, gen_random_uuid());
  v_loan public.social_loans;
begin
  if v_me is null then
    return jsonb_build_object('ok', false, 'error', 'unauthenticated');
  end if;
  if coalesce((v_cfg->>'enabled')::boolean, true) is not true then
    return jsonb_build_object('ok', false, 'error', 'disabled');
  end if;
  if p_lender_id is null or p_lender_id = v_me then
    return jsonb_build_object('ok', false, 'error', 'invalid_target');
  end if;
  if p_principal is null or p_principal < v_min or p_principal > v_max then
    return jsonb_build_object('ok', false, 'error', 'invalid_amount', 'min', v_min, 'max', v_max);
  end if;
  if v_interest < v_min_pct or v_interest > v_max_pct then
    return jsonb_build_object('ok', false, 'error', 'invalid_interest', 'min', v_min_pct, 'max', v_max_pct);
  end if;
  if v_term < v_min_days or v_term > v_max_days then
    return jsonb_build_object('ok', false, 'error', 'invalid_term', 'min', v_min_days, 'max', v_max_days);
  end if;
  if not public._social_pair_accepted(v_me, p_lender_id) then
    return jsonb_build_object('ok', false, 'error', 'not_connected');
  end if;
  if public._blocked_between(v_me, p_lender_id) then
    return jsonb_build_object('ok', false, 'error', 'blocked');
  end if;

  perform pg_advisory_xact_lock(hashtext('social_loan_borrower:' || v_me::text));
  perform public._social_loan_sweep(v_me);

  select count(*) into v_active
    from public.social_loans
   where borrower_id = v_me and status = 'active';
  if v_active >= coalesce((v_cfg->>'borrower_max_active')::int, 1) then
    return jsonb_build_object('ok', false, 'error', 'borrower_has_active_loan',
                              'limit', coalesce((v_cfg->>'borrower_max_active')::int, 1));
  end if;

  v_interest_sc := round(p_principal * v_interest / 100.0)::int;

  insert into public.social_loans
    (borrower_id, lender_id, principal_sc, interest_pct, interest_sc,
     total_due_sc, term_days, note, client_request_id, expires_at)
  values
    (v_me, p_lender_id, p_principal, v_interest, v_interest_sc,
     p_principal + v_interest_sc, v_term,
     nullif(left(coalesce(p_note, ''), 200), ''), v_client,
     now() + make_interval(hours => v_expiry_hours))
  on conflict (borrower_id, client_request_id) do nothing
  returning * into v_loan;

  if v_loan.id is null then
    select * into v_loan
      from public.social_loans
     where borrower_id = v_me and client_request_id = v_client;
    return jsonb_build_object('ok', true, 'replay', true, 'loan', to_jsonb(v_loan));
  end if;

  perform public.push_notification(
    p_lender_id, 'loan_request', v_me,
    jsonb_build_object('loanId', v_loan.id, 'amount', v_loan.principal_sc,
                       'interest', v_loan.interest_pct, 'termDays', v_loan.term_days,
                       'href', '/leaderboard?tab=wallet&view=loans',
                       'title', 'Loan request'));

  return jsonb_build_object('ok', true, 'replay', false, 'loan', to_jsonb(v_loan));
end;
$function$


-- social_loan_respond
CREATE OR REPLACE FUNCTION public.social_loan_respond(p_loan_id uuid, p_accept boolean)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare
  v_me uuid := auth.uid();
  v_cfg jsonb := public.social_loan_config();
  v_active_cap int := coalesce((v_cfg->>'lender_max_active')::int, 3);
  v_outstanding_cap int := coalesce((v_cfg->>'lender_max_outstanding_sc')::int, 100);
  v_grace_hours int := coalesce((v_cfg->>'grace_hours')::int, 24);
  v_loan public.social_loans;
  v_lender_active int;
  v_lender_outstanding int;
  v_borrower_active int;
  v_debit jsonb;
  v_credit jsonb;
begin
  if v_me is null then
    return jsonb_build_object('ok', false, 'error', 'unauthenticated');
  end if;
  if p_loan_id is null then
    return jsonb_build_object('ok', false, 'error', 'not_found');
  end if;
  if p_accept is null then
    return jsonb_build_object('ok', false, 'error', 'invalid_response');
  end if;

  perform public._social_loan_sweep(v_me);
  perform pg_advisory_xact_lock(hashtext('social_loan:' || p_loan_id::text));

  select * into v_loan
    from public.social_loans
   where id = p_loan_id
     for update;

  if v_loan.id is null or v_loan.lender_id <> v_me then
    return jsonb_build_object('ok', false, 'error', 'not_found');
  end if;

  if v_loan.status = 'active' and p_accept then
    return jsonb_build_object('ok', true, 'replay', true, 'status', 'active',
                              'loan', to_jsonb(v_loan));
  end if;
  if v_loan.status = 'declined' and not p_accept then
    return jsonb_build_object('ok', true, 'replay', true, 'status', 'declined');
  end if;
  if v_loan.status <> 'pending' then
    return jsonb_build_object('ok', false, 'error', v_loan.status, 'status', v_loan.status);
  end if;
  if v_loan.expires_at <= now() then
    update public.social_loans
       set status = 'expired', updated_at = now()
     where id = v_loan.id;
    return jsonb_build_object('ok', false, 'error', 'expired');
  end if;

  if public._blocked_between(v_me, v_loan.borrower_id)
     or not public._social_pair_accepted(v_me, v_loan.borrower_id) then
    update public.social_loans
       set status = 'declined', updated_at = now()
     where id = v_loan.id;
    return jsonb_build_object('ok', false, 'error', 'not_connected');
  end if;

  if not p_accept then
    update public.social_loans
       set status = 'declined', updated_at = now()
     where id = v_loan.id;

    perform public.push_notification(
      v_loan.borrower_id, 'loan_declined', v_me,
      jsonb_build_object('loanId', v_loan.id, 'amount', v_loan.principal_sc,
                         'href', '/leaderboard?tab=wallet&view=loans',
                         'title', 'Loan request declined'));
    return jsonb_build_object('ok', true, 'status', 'declined');
  end if;

  select count(*), coalesce(sum(principal_sc), 0)
    into v_lender_active, v_lender_outstanding
    from public.social_loans
   where lender_id = v_me and status = 'active';

  if v_lender_active >= v_active_cap then
    return jsonb_build_object('ok', false, 'error', 'lender_active_limit',
                              'limit', v_active_cap, 'active', v_lender_active);
  end if;
  if v_lender_outstanding + v_loan.principal_sc > v_outstanding_cap then
    return jsonb_build_object('ok', false, 'error', 'lender_exposure_limit',
                              'limit', v_outstanding_cap,
                              'outstanding', v_lender_outstanding,
                              'requested', v_loan.principal_sc);
  end if;

  select count(*) into v_borrower_active
    from public.social_loans
   where borrower_id = v_loan.borrower_id and status = 'active';
  if v_borrower_active >= coalesce((v_cfg->>'borrower_max_active')::int, 1) then
    return jsonb_build_object('ok', false, 'error', 'borrower_has_active_loan');
  end if;

  v_debit := public._sc_apply(
    v_me, -v_loan.principal_sc, 'social_loan_principal_out', 'social', 'transfer',
    'social_loan', v_loan.id::text,
    jsonb_build_object('role', 'lender', 'loan_id', v_loan.id),
    gen_random_uuid()
  );
  if v_debit is null or (v_debit->>'ok')::boolean is not true then
    return jsonb_build_object('ok', false, 'error', 'lender_insufficient_funds',
                              'required', v_loan.principal_sc);
  end if;

  v_credit := public._sc_apply(
    v_loan.borrower_id, v_loan.principal_sc, 'social_loan_principal_in', 'social', 'transfer',
    'social_loan', v_loan.id::text,
    jsonb_build_object('role', 'borrower', 'loan_id', v_loan.id),
    gen_random_uuid()
  );
  if v_credit is null or (v_credit->>'ok')::boolean is not true then
    raise exception 'social_loan_respond credit failed for loan %', p_loan_id;
  end if;

  update public.social_loans
     set status = 'active',
         accepted_at = now(),
         due_at = now() + make_interval(days => v_loan.term_days),
         grace_ends_at = now() + make_interval(days => v_loan.term_days)
                              + make_interval(hours => v_grace_hours),
         disbursement_debit_ledger_id = (v_debit->>'ledgerId')::bigint,
         disbursement_credit_ledger_id = (v_credit->>'ledgerId')::bigint,
         updated_at = now()
   where id = p_loan_id
   returning * into v_loan;

  perform public.push_notification(
    v_loan.borrower_id, 'loan_accepted', v_me,
    jsonb_build_object('loanId', v_loan.id, 'amount', v_loan.principal_sc,
                       'dueAt', v_loan.due_at, 'href', '/leaderboard?tab=wallet&view=loans',
                       'title', 'Loan funded'));

  return jsonb_build_object('ok', true, 'replay', false, 'status', 'active',
                            'loan', to_jsonb(v_loan),
                            'balanceAfter', (v_debit->>'balanceAfter')::int);
end;
$function$


-- social_loans_list
CREATE OR REPLACE FUNCTION public.social_loans_list(p_limit integer DEFAULT 40, p_offset integer DEFAULT 0)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare
  v_me uuid := auth.uid();
  v_limit int := greatest(least(coalesce(p_limit, 40), 100), 1);
  v_offset int := greatest(coalesce(p_offset, 0), 0);
  v_incoming jsonb;
  v_outgoing jsonb;
  v_active jsonb;
  v_history jsonb;
begin
  if v_me is null then
    return jsonb_build_object('ok', false, 'error', 'unauthenticated');
  end if;

  perform public._social_loan_sweep(v_me);

  select coalesce(jsonb_agg(row_obj order by created_at desc), '[]'::jsonb)
    into v_incoming
    from (
      select jsonb_build_object(
               'loanId', l.id,
               'side', 'lender',
               'userId', l.borrower_id,
               'name', public._person_pair_name(v_me, l.borrower_id),
               'principal', l.principal_sc,
               'interestPct', l.interest_pct,
               'interestSc', l.interest_sc,
               'totalDue', l.total_due_sc,
               'termDays', l.term_days,
               'note', l.note,
               'status', l.status,
               'createdAt', l.created_at,
               'expiresAt', l.expires_at,
               'canRespond', true
             ) as row_obj,
             l.created_at
        from public.social_loans l
       where l.lender_id = v_me
         and l.status = 'pending'
         and l.expires_at > now()
         and not public._blocked_between(v_me, l.borrower_id)
       order by l.created_at desc
       limit v_limit offset v_offset
    ) s;

  select coalesce(jsonb_agg(row_obj order by created_at desc), '[]'::jsonb)
    into v_outgoing
    from (
      select jsonb_build_object(
               'loanId', l.id,
               'side', 'borrower',
               'userId', l.lender_id,
               'name', public._person_pair_name(v_me, l.lender_id),
               'principal', l.principal_sc,
               'interestPct', l.interest_pct,
               'interestSc', l.interest_sc,
               'totalDue', l.total_due_sc,
               'termDays', l.term_days,
               'note', l.note,
               'status', l.status,
               'createdAt', l.created_at,
               'expiresAt', l.expires_at,
               'canCancel', true
             ) as row_obj,
             l.created_at
        from public.social_loans l
       where l.borrower_id = v_me
         and l.status = 'pending'
         and l.expires_at > now()
       order by l.created_at desc
       limit v_limit offset v_offset
    ) s;

  select coalesce(jsonb_agg(row_obj order by due_at), '[]'::jsonb)
    into v_active
    from (
      select jsonb_build_object(
               'loanId', l.id,
               'side', case when l.borrower_id = v_me then 'borrower' else 'lender' end,
               'userId', case when l.borrower_id = v_me then l.lender_id else l.borrower_id end,
               'name', public._person_pair_name(v_me,
                         case when l.borrower_id = v_me then l.lender_id else l.borrower_id end),
               'principal', l.principal_sc,
               'interestPct', l.interest_pct,
               'interestSc', l.interest_sc,
               'totalDue', l.total_due_sc,
               'termDays', l.term_days,
               'note', l.note,
               'status', l.status,
               'acceptedAt', l.accepted_at,
               'dueAt', l.due_at,
               'graceEndsAt', l.grace_ends_at,
               'overdue', now() > l.due_at,
               'canRepay', l.borrower_id = v_me
             ) as row_obj,
             l.due_at
        from public.social_loans l
       where l.status = 'active'
         and (l.borrower_id = v_me or l.lender_id = v_me)
       limit v_limit offset v_offset
    ) s;

  select coalesce(jsonb_agg(row_obj order by finished_at desc nulls last), '[]'::jsonb)
    into v_history
    from (
      select jsonb_build_object(
               'loanId', l.id,
               'side', case when l.borrower_id = v_me then 'borrower' else 'lender' end,
               'userId', case when l.borrower_id = v_me then l.lender_id else l.borrower_id end,
               'name', public._person_pair_name(v_me,
                         case when l.borrower_id = v_me then l.lender_id else l.borrower_id end),
               'principal', l.principal_sc,
               'interestPct', l.interest_pct,
               'interestSc', l.interest_sc,
               'totalDue', l.total_due_sc,
               'status', l.status,
               'createdAt', l.created_at,
               'finishedAt', coalesce(l.repaid_at, l.defaulted_at, l.updated_at),
               'recoveredSc', l.recovered_sc,
               'forfeitedSc', l.forfeited_sc
             ) as row_obj,
             coalesce(l.repaid_at, l.defaulted_at, l.updated_at) as finished_at
        from public.social_loans l
       where l.status in ('repaid','defaulted','cancelled','declined','expired')
         and (l.borrower_id = v_me or l.lender_id = v_me)
       order by coalesce(l.repaid_at, l.defaulted_at, l.updated_at) desc
       limit least(v_limit, 25) offset v_offset
    ) s;

  return jsonb_build_object(
    'ok', true,
    'incoming', coalesce(v_incoming, '[]'::jsonb),
    'outgoing', coalesce(v_outgoing, '[]'::jsonb),
    'active', coalesce(v_active, '[]'::jsonb),
    'history', coalesce(v_history, '[]'::jsonb)
  );
end;
$function$


-- social_report_create
CREATE OR REPLACE FUNCTION public.social_report_create(p_reported uuid, p_context_type text DEFAULT 'profile'::text, p_context_id text DEFAULT NULL::text, p_reason text DEFAULT 'other'::text, p_details text DEFAULT NULL::text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare
  v_me uuid := auth.uid();
  v_context text := coalesce(nullif(btrim(p_context_type), ''), 'profile');
  v_reason text := coalesce(nullif(btrim(p_reason), ''), 'other');
  v_id uuid;
  v_today int;
begin
  if v_me is null then
    return jsonb_build_object('ok', false, 'error', 'unauthenticated');
  end if;
  if p_reported is null or p_reported = v_me then
    return jsonb_build_object('ok', false, 'error', 'invalid_target');
  end if;
  if v_context not in ('profile','community_post','community_reply','duel','other') then
    return jsonb_build_object('ok', false, 'error', 'invalid_context');
  end if;
  if v_reason not in ('harassment','spam','cheating','impersonation','inappropriate','other') then
    return jsonb_build_object('ok', false, 'error', 'invalid_reason');
  end if;

  select count(*) into v_today
    from public.social_reports r
   where r.reporter_id = v_me and r.created_at > now() - interval '24 hours';
  if v_today >= 10 then
    return jsonb_build_object('ok', false, 'error', 'rate_limited', 'limit', 10);
  end if;

  if exists (
    select 1 from public.social_reports r
     where r.reporter_id = v_me
       and r.reported_id = p_reported
       and r.status in ('open','reviewing')
       and coalesce(r.context_type, '') = v_context
       and coalesce(r.context_id, '') = coalesce(left(p_context_id, 160), '')
  ) then
    return jsonb_build_object('ok', false, 'error', 'already_reported');
  end if;

  insert into public.social_reports
    (reporter_id, reported_id, context_type, context_id, reason, details)
  values
    (v_me, p_reported, v_context, nullif(left(coalesce(p_context_id, ''), 160), ''),
     v_reason, nullif(left(coalesce(p_details, ''), 500), ''))
  returning id into v_id;

  return jsonb_build_object('ok', true, 'reportId', v_id, 'status', 'open');
end;
$function$


-- social_report_resolve
CREATE OR REPLACE FUNCTION public.social_report_resolve(p_report_id uuid, p_status text, p_note text DEFAULT NULL::text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
begin
  if not public.is_admin() then
    return jsonb_build_object('ok', false, 'error', 'forbidden');
  end if;
  if p_status not in ('reviewing','resolved','dismissed') then
    return jsonb_build_object('ok', false, 'error', 'invalid_status');
  end if;

  update public.social_reports
     set status = p_status,
         resolution_note = nullif(left(coalesce(p_note, ''), 500), ''),
         reviewed_by = auth.uid(),
         reviewed_at = now()
   where id = p_report_id;

  if not found then
    return jsonb_build_object('ok', false, 'error', 'not_found');
  end if;
  return jsonb_build_object('ok', true, 'status', p_status);
end;
$function$


-- social_reports_admin_list
CREATE OR REPLACE FUNCTION public.social_reports_admin_list(p_status text DEFAULT 'open'::text, p_limit integer DEFAULT 50, p_offset integer DEFAULT 0)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare
  v_limit int := greatest(least(coalesce(p_limit, 50), 100), 1);
  v_offset int := greatest(coalesce(p_offset, 0), 0);
  v_status text := nullif(btrim(coalesce(p_status, '')), '');
  v_rows jsonb;
begin
  if not public.is_admin() then
    return jsonb_build_object('ok', false, 'error', 'forbidden');
  end if;

  select coalesce(jsonb_agg(row_obj order by created_at desc), '[]'::jsonb)
    into v_rows
    from (
      select jsonb_build_object(
               'id', r.id,
               'reporterId', r.reporter_id,
               'reporterName', coalesce(nullif(btrim(rp.identity_name), ''), rp.full_name,
                                        public._person_pair_name(auth.uid(), r.reporter_id)),
               'reportedId', r.reported_id,
               'reportedName', coalesce(nullif(btrim(tp.identity_name), ''), tp.full_name,
                                        public._person_pair_name(auth.uid(), r.reported_id)),
               'contextType', r.context_type,
               'contextId', r.context_id,
               'reason', r.reason,
               'details', r.details,
               'status', r.status,
               'resolutionNote', r.resolution_note,
               'createdAt', r.created_at,
               'reviewedAt', r.reviewed_at
             ) as row_obj,
             r.created_at
        from public.social_reports r
        left join public.profiles rp on rp.id = r.reporter_id
        left join public.profiles tp on tp.id = r.reported_id
       where v_status is null
          or (v_status = 'open' and r.status in ('open','reviewing'))
          or r.status = v_status
       order by r.created_at desc
       limit v_limit offset v_offset
    ) s;

  return jsonb_build_object('ok', true, 'reports', v_rows);
end;
$function$


-- social_sc_request
CREATE OR REPLACE FUNCTION public.social_sc_request(p_recipient uuid, p_amount integer, p_note text DEFAULT NULL::text, p_client_request_id uuid DEFAULT NULL::uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare
  v_me uuid := auth.uid();
  v_amount integer := coalesce(p_amount, 0);
  v_id uuid;
  v_sent_today int;
  v_received_today int;
begin
  if v_me is null then
    return jsonb_build_object('ok', false, 'error', 'unauthenticated');
  end if;
  if p_recipient is null or p_recipient = v_me then
    return jsonb_build_object('ok', false, 'error', 'invalid_target');
  end if;
  if v_amount < 1 or v_amount > 10 then
    return jsonb_build_object('ok', false, 'error', 'invalid_amount', 'min', 1, 'max', 10);
  end if;
  if public._blocked_between(v_me, p_recipient) then
    return jsonb_build_object('ok', false, 'error', 'blocked');
  end if;
  if not public._social_pair_accepted(v_me, p_recipient) then
    return jsonb_build_object('ok', false, 'error', 'not_friends');
  end if;

  perform pg_advisory_xact_lock(hashtext('sc_request:' || least(v_me, p_recipient)::text || '>' || greatest(v_me, p_recipient)::text));
  perform public._social_sweep_sc_requests(v_me);

  if exists (
    select 1 from public.social_sc_requests q
     where q.status = 'pending'
       and ((q.requester_id = v_me and q.recipient_id = p_recipient)
         or (q.requester_id = p_recipient and q.recipient_id = v_me))
       and q.created_at > now() - interval '60 seconds'
  ) then
    return jsonb_build_object('ok', false, 'error', 'cooldown');
  end if;

  select count(*) into v_sent_today
    from public.social_sc_requests q
   where q.requester_id = v_me and q.created_at > now() - interval '24 hours';
  if v_sent_today >= 3 then
    return jsonb_build_object('ok', false, 'error', 'sent_limit', 'limit', 3);
  end if;

  select count(*) into v_received_today
    from public.social_sc_requests q
   where q.recipient_id = p_recipient and q.created_at > now() - interval '24 hours';
  if v_received_today >= 30 then
    return jsonb_build_object('ok', false, 'error', 'received_limit', 'limit', 30);
  end if;

  insert into public.social_sc_requests
    (requester_id, recipient_id, amount, note, client_request_id)
  values
    (v_me, p_recipient, v_amount, nullif(left(coalesce(p_note, ''), 160), ''),
     coalesce(p_client_request_id, gen_random_uuid()))
  on conflict (requester_id, client_request_id) do nothing
  returning id into v_id;

  if v_id is null then
    select q.id into v_id
      from public.social_sc_requests q
     where q.requester_id = v_me
       and q.client_request_id = coalesce(p_client_request_id, gen_random_uuid());
    return jsonb_build_object('ok', true, 'replay', true, 'requestId', v_id);
  end if;

  insert into public.notifications (user_id, kind, actor_id, payload)
  values (
    p_recipient,
    'sc_request',
    v_me,
    jsonb_build_object(
      'amount', v_amount,
      'requestId', v_id,
      'href', '/leaderboard?tab=requests',
      'title', 'Smart Coin request'
    )
  );

  return jsonb_build_object('ok', true, 'replay', false, 'requestId', v_id,
                            'amount', v_amount);
end;
$function$


-- social_sc_request_cancel
CREATE OR REPLACE FUNCTION public.social_sc_request_cancel(p_request_id uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare
  v_me uuid := auth.uid();
begin
  if v_me is null then
    return jsonb_build_object('ok', false, 'error', 'unauthenticated');
  end if;

  update public.social_sc_requests
     set status = 'cancelled', responded_at = now()
   where id = p_request_id
     and requester_id = v_me
     and status = 'pending';

  if not found then
    return jsonb_build_object('ok', false, 'error', 'not_found');
  end if;
  return jsonb_build_object('ok', true, 'status', 'cancelled');
end;
$function$


-- social_sc_request_respond
CREATE OR REPLACE FUNCTION public.social_sc_request_respond(p_request_id uuid, p_accept boolean)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare
  v_me uuid := auth.uid();
  v_req public.social_sc_requests;
  v_debit jsonb;
  v_credit jsonb;
  v_charge_id bigint;
  v_credit_id bigint;
begin
  if v_me is null then
    return jsonb_build_object('ok', false, 'error', 'unauthenticated');
  end if;
  if p_request_id is null then
    return jsonb_build_object('ok', false, 'error', 'not_found');
  end if;
  if p_accept is null then
    return jsonb_build_object('ok', false, 'error', 'invalid_response');
  end if;

  perform public._social_sweep_sc_requests(v_me);

  select * into v_req
    from public.social_sc_requests q
   where q.id = p_request_id
     for update;

  if v_req.id is null or v_req.recipient_id <> v_me then
    return jsonb_build_object('ok', false, 'error', 'not_found');
  end if;
  if v_req.status = 'accepted' and p_accept then
    return jsonb_build_object('ok', true, 'replay', true, 'status', 'accepted');
  end if;
  if v_req.status <> 'pending' then
    return jsonb_build_object('ok', false, 'error', v_req.status, 'status', v_req.status);
  end if;
  if v_req.expires_at <= now() then
    update public.social_sc_requests
       set status = 'expired', responded_at = now()
     where id = v_req.id;
    return jsonb_build_object('ok', false, 'error', 'expired');
  end if;
  if public._blocked_between(v_me, v_req.requester_id) then
    update public.social_sc_requests
       set status = 'declined', responded_at = now()
     where id = v_req.id;
    return jsonb_build_object('ok', false, 'error', 'blocked');
  end if;
  if not public._social_pair_accepted(v_me, v_req.requester_id) then
    update public.social_sc_requests
       set status = 'declined', responded_at = now()
     where id = v_req.id;
    return jsonb_build_object('ok', false, 'error', 'not_friends');
  end if;

  if not p_accept then
    update public.social_sc_requests
       set status = 'declined', responded_at = now()
     where id = v_req.id;
    insert into public.notifications (user_id, kind, actor_id, payload)
    values (v_req.requester_id, 'sc_request_declined', v_me,
            jsonb_build_object('amount', v_req.amount, 'requestId', v_req.id,
                               'href', '/leaderboard?tab=requests'));
    return jsonb_build_object('ok', true, 'status', 'declined');
  end if;

  v_debit := public._sc_apply(
    v_me, -v_req.amount, 'social_sc_request', 'social', 'transfer',
    'social_sc_request', v_req.id::text,
    jsonb_build_object('role', 'recipient', 'request_id', v_req.id),
    gen_random_uuid()
  );
  if v_debit is null or (v_debit->>'ok')::boolean is not true then
    return jsonb_build_object('ok', false, 'error', 'insufficient_funds',
                              'balance', coalesce((v_debit->>'balanceAfter')::int, null));
  end if;

  v_credit := public._sc_apply(
    v_req.requester_id, v_req.amount, 'social_sc_request', 'social', 'transfer',
    'social_sc_request', v_req.id::text,
    jsonb_build_object('role', 'requester', 'request_id', v_req.id),
    gen_random_uuid()
  );
  if v_credit is null or (v_credit->>'ok')::boolean is not true then
    raise exception 'social_sc_request credit failed for %', v_req.id;
  end if;

  v_charge_id := (v_debit->>'ledgerId')::bigint;
  v_credit_id := (v_credit->>'ledgerId')::bigint;

  update public.social_sc_requests
     set status = 'accepted',
         responded_at = now(),
         charge_ledger_id = v_charge_id,
         credit_ledger_id = v_credit_id
   where id = v_req.id;

  insert into public.notifications (user_id, kind, actor_id, payload)
  values (v_req.requester_id, 'sc_request_accepted', v_me,
          jsonb_build_object('amount', v_req.amount, 'requestId', v_req.id,
                             'href', '/leaderboard?tab=requests'));

  return jsonb_build_object('ok', true, 'status', 'accepted',
                            'amount', v_req.amount,
                            'balanceAfter', (v_debit->>'balanceAfter')::int);
end;
$function$


-- social_sc_requests_list
CREATE OR REPLACE FUNCTION public.social_sc_requests_list(p_limit integer DEFAULT 40, p_offset integer DEFAULT 0)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare
  v_me uuid := auth.uid();
  v_limit int := greatest(least(coalesce(p_limit, 40), 100), 1);
  v_offset int := greatest(coalesce(p_offset, 0), 0);
  v_incoming jsonb;
  v_outgoing jsonb;
  v_history jsonb;
begin
  if v_me is null then
    return jsonb_build_object('ok', false, 'error', 'unauthenticated');
  end if;

  perform public._social_sweep_sc_requests(v_me);

  select coalesce(jsonb_agg(row_obj order by created_at desc), '[]'::jsonb)
    into v_incoming
    from (
      select jsonb_build_object(
               'requestId', q.id,
               'userId', q.requester_id,
               'name', public._person_pair_name(v_me, q.requester_id),
               'amount', q.amount,
               'note', q.note,
               'status', q.status,
               'createdAt', q.created_at,
               'expiresAt', q.expires_at,
               'canRespond', true
             ) as row_obj,
             q.created_at
        from public.social_sc_requests q
       where q.recipient_id = v_me
         and q.status = 'pending'
         and q.expires_at > now()
         and not public._blocked_between(v_me, q.requester_id)
       limit v_limit offset v_offset
    ) s;

  select coalesce(jsonb_agg(row_obj order by created_at desc), '[]'::jsonb)
    into v_outgoing
    from (
      select jsonb_build_object(
               'requestId', q.id,
               'userId', q.recipient_id,
               'name', public._person_pair_name(v_me, q.recipient_id),
               'amount', q.amount,
               'note', q.note,
               'status', q.status,
               'createdAt', q.created_at,
               'expiresAt', q.expires_at,
               'canCancel', true
             ) as row_obj,
             q.created_at
        from public.social_sc_requests q
       where q.requester_id = v_me
         and q.status = 'pending'
         and q.expires_at > now()
       limit v_limit offset v_offset
    ) s;

  select coalesce(jsonb_agg(row_obj order by responded_at desc nulls last), '[]'::jsonb)
    into v_history
    from (
      select jsonb_build_object(
               'requestId', q.id,
               'userId', case when q.requester_id = v_me then q.recipient_id else q.requester_id end,
               'name', public._person_pair_name(v_me,
                         case when q.requester_id = v_me then q.recipient_id else q.requester_id end),
               'direction', case when q.requester_id = v_me then 'outgoing' else 'incoming' end,
               'amount', q.amount,
               'status', q.status,
               'createdAt', q.created_at,
               'respondedAt', q.responded_at
             ) as row_obj,
             q.responded_at
        from public.social_sc_requests q
       where q.status <> 'pending'
         and (q.requester_id = v_me or q.recipient_id = v_me)
       limit least(v_limit, 20) offset v_offset
    ) s;

  return jsonb_build_object(
    'ok', true,
    'incoming', v_incoming,
    'outgoing', v_outgoing,
    'history', v_history
  );
end;
$function$


-- squad_weekly_progress
CREATE OR REPLACE FUNCTION public.squad_weekly_progress()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare
  v_squad bigint;
begin
  select squad_id into v_squad
    from public.squad_members where user_id = new.user_id;
  if v_squad is not null then
    perform public._squad_roll_week(v_squad);
    update public.squads
       set week_correct = week_correct + new.correct_delta, updated_at = now()
     where id = v_squad;
  end if;
  return new;
end;
$function$


-- start_competitive_match
CREATE OR REPLACE FUNCTION public.start_competitive_match(p_match_id uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare
  v_user uuid := auth.uid();
  v_m public.competitive_matches%rowtype;
  v_starts timestamptz;
  v_ends timestamptz;
begin
  if v_user is null then
    return jsonb_build_object('ok', false, 'error', 'UNAUTHENTICATED');
  end if;

  select * into v_m from public.competitive_matches where id = p_match_id;
  if v_m.id is null then
    return jsonb_build_object('ok', false, 'error', 'MATCH_NOT_FOUND');
  end if;
  -- Only the two players may drive their battle.
  if not (v_m.creator_id = v_user or v_m.opponent_id = v_user) then
    return jsonb_build_object('ok', false, 'error', 'NOT_YOUR_MATCH');
  end if;
  if v_m.format <> 'blitz' then
    return jsonb_build_object('ok', false, 'error', 'NOT_BLITZ');
  end if;
  if v_m.starts_at is not null then
    return jsonb_build_object('ok', true, 'replay', true, 'matchId', p_match_id,
                              'startsAt', v_m.starts_at, 'endsAt', v_m.ends_at);
  end if;
  if v_m.status <> 'waiting' then
    return jsonb_build_object('ok', false, 'error', 'MATCH_NOT_WAITING', 'status', v_m.status);
  end if;

  -- 90-second shared wall-clock (the demo's timer).
  update public.competitive_matches
    set status = 'active',
        starts_at = now(),
        ends_at = now() + interval '90 seconds'
    where id = p_match_id
    returning starts_at, ends_at into v_starts, v_ends;

  return jsonb_build_object('ok', true, 'matchId', p_match_id,
                            'startsAt', v_starts, 'endsAt', v_ends);
end;
$function$


-- submit_competitive_answer
CREATE OR REPLACE FUNCTION public.submit_competitive_answer(p_match_id uuid, p_question_index integer DEFAULT 0, p_selected text DEFAULT NULL::text, p_double boolean DEFAULT false)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare
  v_user uuid := auth.uid();
  v_m public.competitive_matches%rowtype;
  v_qid text;
  v_correct text;
  v_is_correct boolean;
  v_first boolean := false;
  v_existing_id record;
  v_expires timestamptz;
  v_mult int := 1;
begin
  if v_user is null then
    return jsonb_build_object('ok', false, 'error', 'UNAUTHENTICATED');
  end if;

  select * into v_m from public.competitive_matches where id = p_match_id;
  if v_m.id is null then
    return jsonb_build_object('ok', false, 'error', 'MATCH_NOT_FOUND');
  end if;
  if not (v_m.creator_id = v_user or v_m.opponent_id = v_user) then
    return jsonb_build_object('ok', false, 'error', 'NOT_YOUR_MATCH');
  end if;
  if v_m.status <> 'active' then
    return jsonb_build_object('ok', false, 'error', 'MATCH_NOT_ACTIVE', 'status', v_m.status);
  end if;

  -- Answer window per format: sudden-death = 30s/question from battle start
  -- (unchanged); blitz = the shared 90s wall-clock.
  if v_m.format = 'blitz' then
    if v_m.starts_at is null then
      return jsonb_build_object('ok', false, 'error', 'MATCH_NOT_STARTED');
    end if;
    v_expires := v_m.ends_at;
  else
    v_expires := v_m.started_at + (v_m.question_count * interval '30 seconds');
  end if;
  if now() > v_expires then
    return jsonb_build_object('ok', false, 'error', 'MATCH_EXPIRED');
  end if;

  if p_question_index < 0 or p_question_index >= v_m.question_count then
    return jsonb_build_object('ok', false, 'error', 'INVALID_QUESTION_INDEX');
  end if;

  v_qid := jsonb_array_element_text(v_m.question_ids, p_question_index);

  -- Grade against the stored answer key; the question must still verify NMCN.
  select q.correct_answer into v_correct
  from public.questions q
  where q.id::text = v_qid and q.exam_framework = 'NMCN' and q.is_active;
  if v_correct is null then
    return jsonb_build_object('ok', false, 'error', 'NO_ANSWER_KEY');
  end if;

  -- The request carries NO `correct` field; correctness is always derived here.
  v_is_correct := public._cm_normalize_answer(p_selected) = public._cm_normalize_answer(v_correct);

  -- One-time "???" Double (blitz): the x2 multiplier is granted to at most one
  -- answer per player per match. The partial unique index uq_cma_one_double
  -- enforces it even under a simultaneous double-flag; a losing race simply
  -- falls through to the stored grade (no double).
  if v_m.format = 'blitz' and p_double then
    if not exists (
      select 1 from public.competitive_match_answers
      where match_id = p_match_id and player_id = v_user and multiplier = 2
    ) then
      v_mult := 2;
    end if;
  end if;

  -- FIRST-ANSWER-WINS: concurrent/double submissions collapse onto one row and a
  -- replay returns the stored (first) grade.
  begin
    insert into public.competitive_match_answers
      (match_id, player_id, question_index, selected_answer, is_correct, multiplier)
    values
      (p_match_id, v_user, p_question_index, p_selected, v_is_correct, v_mult)
    on conflict (match_id, player_id, question_index) do nothing
    returning match_id into v_existing_id;
    if v_existing_id.match_id is not null then
      v_first := true;
    else
      v_first := false;
    end if;
  exception when others then
    v_first := false;
  end;

  if not v_first then
    select is_correct, multiplier into v_is_correct, v_mult
    from public.competitive_match_answers
    where match_id = p_match_id and player_id = v_user and question_index = p_question_index;
  end if;

  return jsonb_build_object('ok', true, 'matchId', p_match_id,
                            'questionIndex', p_question_index,
                            'isCorrect', v_is_correct,
                            'multiplier', v_mult,
                            'double', (v_mult = 2),
                            'replay', not v_first);
end;
$function$


-- touch_session
CREATE OR REPLACE FUNCTION public.touch_session(p_user_id uuid, p_session_id text)
 RETURNS void
 LANGUAGE sql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  update public.user_sessions set last_seen = now()
   where user_id = p_user_id and session_id = p_session_id;
$function$


-- touch_updated_at
CREATE OR REPLACE FUNCTION public.touch_updated_at()
 RETURNS trigger
 LANGUAGE plpgsql
AS $function$
begin
  new.updated_at = now();
  return new;
end;
$function$


-- void_campaign_vote
CREATE OR REPLACE FUNCTION public.void_campaign_vote(p_vote bigint, p_reason text DEFAULT ''::text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare
  v_admin  uuid := auth.uid();
  v_vote   public.campaign_votes;
  v_done   boolean := false;
  v_total  integer;
begin
  if v_admin is null then
    raise exception 'AUTH_REQUIRED' using errcode = '28000';
  end if;
  if not public.is_admin() then
    raise exception 'NOT_AUTHORIZED' using errcode = '42501';
  end if;
  if v_admin = (select user_id from public.campaign_votes where id = p_vote) then
    raise exception 'CANNOT_VOID_OWN_VOTE' using errcode = '42501';
  end if;

  select * into v_vote from public.campaign_votes where id = p_vote for update;
  if v_vote.id is null then
    raise exception 'VOTE_NOT_FOUND' using errcode = 'P0002';
  end if;

  delete from public.campaign_votes where id = p_vote;
  if found then
    v_done := true;
    update public.campaign_totals
       set votes = greatest(votes - 1, 0), updated_at = now()
     where candidate_id = v_vote.candidate_id;

    insert into public.campaign_vote_audit
      (campaign_id, vote_id, candidate_id, action, reason, admin_id)
    values
      (v_vote.campaign_id, p_vote, v_vote.candidate_id, 'void', left(coalesce(p_reason,''), 300), v_admin);
  end if;

  select votes into v_total from public.campaign_totals where candidate_id = v_vote.candidate_id;

  return jsonb_build_object(
    'ok', true,
    'voided', v_done,
    'candidate_id', v_vote.candidate_id,
    'votes', coalesce(v_total, 0)
  );
end;
$function$


-- wallet_pin_record_failure
CREATE OR REPLACE FUNCTION public.wallet_pin_record_failure(p_user uuid, p_max_attempts integer DEFAULT 5, p_lock_minutes integer DEFAULT 15)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare
  v_row public.wallet_pins;
  v_attempts int;
  v_retry int;
  v_max int := greatest(coalesce(p_max_attempts, 5), 1);
  v_lock int := greatest(coalesce(p_lock_minutes, 15), 1);
begin
  if p_user is null then
    return jsonb_build_object('ok', false, 'error', 'UNAUTHENTICATED');
  end if;

  perform pg_advisory_xact_lock(hashtext('wallet_pin:' || p_user::text));

  select * into v_row
    from public.wallet_pins
   where user_id = p_user
     for update;

  if v_row.user_id is null then
    return jsonb_build_object('ok', false, 'error', 'NO_PIN');
  end if;

  if v_row.locked_until is not null and v_row.locked_until > now() then
    v_retry := greatest(1, ceil(extract(epoch from (v_row.locked_until - now())))::int);
    return jsonb_build_object(
      'ok', false,
      'error', 'LOCKED',
      'retryAfterSeconds', v_retry
    );
  end if;

  -- A lock that has expired starts a fresh attempt window.
  if v_row.locked_until is not null then
    v_attempts := 1;
  else
    v_attempts := coalesce(v_row.failed_attempts, 0) + 1;
  end if;

  if v_attempts >= v_max then
    v_retry := v_lock * 60;
    update public.wallet_pins
       set failed_attempts = v_attempts,
           locked_until = now() + make_interval(mins => v_lock),
           last_failed_at = now(),
           updated_at = now()
     where user_id = p_user;

    return jsonb_build_object(
      'ok', false,
      'error', 'LOCKED',
      'retryAfterSeconds', v_retry
    );
  end if;

  update public.wallet_pins
     set failed_attempts = v_attempts,
         locked_until = null,
         last_failed_at = now(),
         updated_at = now()
   where user_id = p_user;

  return jsonb_build_object(
    'ok', false,
    'error', 'INCORRECT',
    'attemptsRemaining', greatest(v_max - v_attempts, 0)
  );
end;
$function$


-- worldbank_borrow
CREATE OR REPLACE FUNCTION public.worldbank_borrow(p_amount integer, p_request uuid DEFAULT NULL::uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare
  v_me uuid := auth.uid();
  v_cfg jsonb;
  v_min int; v_max int; v_pct int; v_days int;
  v_outstanding int; v_active int;
  v_bank uuid;
  v_bank_balance int;
  v_req uuid := coalesce(p_request, gen_random_uuid());
  v_loan bigint;
  v_interest int;
  v_out jsonb;
  v_disburse jsonb;
begin
  if v_me is null then
    return jsonb_build_object('ok', false, 'error', 'UNAUTHENTICATED');
  end if;

  v_cfg := coalesce((select c.value from public.server_config c where c.key = 'world_bank'),
                    '{"min_sc":10,"max_sc":200,"interest_pct":10,"term_days":7,
                      "max_outstanding_sc":400,"max_active_loans":1,"capital_sc":10000}'::jsonb);
  if coalesce((v_cfg ->> 'enabled')::boolean, true) is not true then
    return jsonb_build_object('ok', false, 'error', 'WORLD_BANK_DISABLED');
  end if;

  v_min := coalesce((v_cfg ->> 'min_sc')::int, 10);
  v_max := coalesce((v_cfg ->> 'max_sc')::int, 200);
  v_pct := coalesce((v_cfg ->> 'interest_pct')::int, 10);
  v_days := coalesce((v_cfg ->> 'term_days')::int, 7);

  if p_amount is null or p_amount < v_min or p_amount > v_max then
    return jsonb_build_object('ok', false, 'error', 'INVALID_AMOUNT', 'min', v_min, 'max', v_max);
  end if;

  select id into v_bank
    from public.profiles
   where role = 'super_admin'
   order by created_at
   limit 1;
  if v_bank is null then
    return jsonb_build_object('ok', false, 'error', 'BANK_UNAVAILABLE');
  end if;

  -- One active loan per borrower, and a total outstanding cap.
  select count(*) into v_active
    from public.worldbank_loans
   where user_id = v_me and status = 'active';
  if v_active >= coalesce((v_cfg ->> 'max_active_loans')::int, 1) then
    return jsonb_build_object('ok', false, 'error', 'LOAN_LIMIT_REACHED');
  end if;

  select coalesce(sum(principal), 0) into v_outstanding
    from public.worldbank_loans
   where user_id = v_me and status = 'active';
  if v_outstanding + p_amount > coalesce((v_cfg ->> 'max_outstanding_sc')::int, 400) then
    return jsonb_build_object('ok', false, 'error', 'OUTSTANDING_CAP_REACHED',
                              'outstanding', v_outstanding,
                              'cap', coalesce((v_cfg ->> 'max_outstanding_sc')::int, 400));
  end if;

  perform pg_advisory_xact_lock(hashtext('worldbank_user:' || v_me::text));
  perform pg_advisory_xact_lock(hashtext('worldbank_bank'));

  v_out := public._sc_apply(v_bank, -p_amount, 'worldbank_disburse', 'world_bank',
                            'spend', 'world_bank', v_req::text,
                            jsonb_build_object('borrower', v_me), v_req);
  if coalesce((v_out ->> 'ok')::boolean, false) is not true then
    return jsonb_build_object('ok', false, 'error', 'BANK_EMPTY',
                              'balance', v_out ->> 'balanceAfter');
  end if;

  -- THE BORROWER MUST BE CREDITED. The first version of this function debited
  -- the bank and then minted no loan proceeds, which DESTROYED 200 SC per
  -- borrow. The e2e caught it: the bank fell by the principal while the
  -- borrower's balance never rose.
  --
  -- The credit uses a DERIVED client_request_id so the two legs are separately
  -- idempotent; a replayed debit can never pay out twice.
  v_disburse := public._sc_apply(v_me, p_amount, 'worldbank_loan', 'world_bank',
                                 'earn', 'world_bank', v_req::text,
                                 jsonb_build_object('bank', v_bank), 
                                 md5('worldbank_loan:' || v_req::text)::uuid);
  if coalesce((v_disburse ->> 'ok')::boolean, false) is not true then
    raise exception 'WORLD_BANK_DISBURSE_FAILED: %', coalesce(v_disburse ->> 'error', 'unknown');
  end if;

  v_interest := round(p_amount * v_pct / 100.0);
  insert into public.worldbank_loans (user_id, principal, interest_pct, interest_sc, due_at, status, client_request_id)
  values (v_me, p_amount, v_pct, v_interest,
          now() + make_interval(days => v_days), 'active', v_req)
  on conflict (user_id, client_request_id) do nothing
  returning id into v_loan;

  if v_loan is null then
    raise exception 'WORLD_BANK_REPLAY';
  end if;

  select coalesce(smart_coins, 0) into v_bank_balance
    from public.profiles where id = v_bank;

  return jsonb_build_object('ok', true, 'loanId', v_loan, 'principal', p_amount,
                            'interestSc', v_interest, 'dueInDays', v_days,
                            'dueAt', (now() + make_interval(days => v_days)),
                            'balance', v_disburse ->> 'balanceAfter',
                            'bankBalance', v_bank_balance);
end;
$function$


-- worldbank_repay
CREATE OR REPLACE FUNCTION public.worldbank_repay(p_loan bigint, p_request uuid DEFAULT NULL::uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare
  v_me uuid := auth.uid();
  v_loan public.worldbank_loans%rowtype;
  v_bank uuid;
  v_req uuid := coalesce(p_request, gen_random_uuid());
  v_due int;
  v_out jsonb;
begin
  if v_me is null then
    return jsonb_build_object('ok', false, 'error', 'UNAUTHENTICATED');
  end if;

  select * into v_loan from public.worldbank_loans where id = p_loan for update;
  if v_loan.id is null or v_loan.user_id is null or v_loan.user_id <> v_me then
    return jsonb_build_object('ok', false, 'error', 'NOT_YOUR_LOAN');
  end if;
  if v_loan.status <> 'active' then
    return jsonb_build_object('ok', false, 'error', 'LOAN_ALREADY_SETTLED', 'status', v_loan.status);
  end if;

  perform pg_advisory_xact_lock(hashtext('worldbank_user:' || v_me::text));
  perform pg_advisory_xact_lock(hashtext('worldbank_bank'));

  v_due := v_loan.principal + coalesce(v_loan.interest_sc, 0);

  -- Repaying is a DEBIT from the borrower and a CREDIT to the bank, so the
  -- bank always ends up with principal + interest and the system is conserved.
  v_out := public._sc_apply(v_me, -v_due, 'worldbank_repay', 'world_bank',
                            'spend', 'world_bank_loan', v_loan.id::text,
                            jsonb_build_object('principal', v_loan.principal,
                                               'interest', v_loan.interest_sc), v_req);
  if coalesce((v_out ->> 'ok')::boolean, false) is not true then
    return jsonb_build_object('ok', false, 'error', 'INSUFFICIENT_SC',
                              'due', v_due, 'balance', v_out ->> 'balanceAfter');
  end if;

  select id into v_bank from public.profiles where role = 'super_admin' order by created_at limit 1;
  perform public._sc_apply(v_bank, v_due, 'worldbank_repayment', 'world_bank',
                           'earn', 'world_bank_loan', v_loan.id::text,
                           jsonb_build_object('borrower', v_me),
                           md5('worldbank_repayment:' || v_req::text)::uuid);

  update public.worldbank_loans
     set status = 'repaid', repaid_at = now()
   where id = v_loan.id;

  return jsonb_build_object('ok', true, 'paid', v_due,
                            'principal', v_loan.principal,
                            'interest', coalesce(v_loan.interest_sc, 0),
                            'balance', v_out ->> 'balanceAfter');
end;
$function$


-- worldbank_status
CREATE OR REPLACE FUNCTION public.worldbank_status()
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare
  v_me uuid := auth.uid();
  v_cfg jsonb;
begin
  if v_me is null then
    return jsonb_build_object('ok', false, 'error', 'UNAUTHENTICATED');
  end if;
  v_cfg := coalesce((select c.value from public.server_config c where c.key = 'world_bank'), '{}'::jsonb);
  return jsonb_build_object(
    'ok', true,
    'config', v_cfg,
    'loans', coalesce((
      select jsonb_agg(jsonb_build_object(
               'loanId', l.id, 'principal', l.principal,
               'interestSc', l.interest_sc, 'due', l.principal + coalesce(l.interest_sc, 0),
               'dueAt', l.due_at, 'status', l.status, 'repaidAt', l.repaid_at)
             order by l.created_at desc)
        from public.worldbank_loans l where l.user_id = v_me
    ), '[]'::jsonb),
    'outstanding', coalesce((select sum(principal) from public.worldbank_loans
                              where user_id = v_me and status = 'active'), 0),
    'balance', coalesce((select smart_coins from public.profiles where id = v_me), 0)
  );
end;
$function$


-- ===== RLS POLICIES =====

-- achievements · achievements_public_read · SELECT · roles {public}
-- using: true
-- check: 
-- admin_audit_log · admin_audit_log_read_admin · SELECT · roles {public}
-- using: is_admin()
-- check: 
-- app_settings · app_settings_read_public · SELECT · roles {public}
-- using: true
-- check: 
-- campaign_totals · campaign_totals_admin_write · ALL · roles {public}
-- using: is_admin()
-- check: is_admin()
-- campaign_totals · campaign_totals_read · SELECT · roles {public}
-- using: (is_admin() OR (EXISTS ( SELECT 1
   FROM voting_campaigns c
  WHERE ((c.id = campaign_totals.campaign_id) AND (c.results_public OR (c.status = ''ended''::text))))))
-- check: 
-- campaign_vote_audit · campaign_vote_audit_admin_read · SELECT · roles {public}
-- using: is_admin()
-- check: 
-- campaign_votes · campaign_votes_select_own · SELECT · roles {public}
-- using: ((auth.uid() = user_id) OR is_admin())
-- check: 
-- challenge_completions · challenge_completions_own_read · SELECT · roles {public}
-- using: (auth.uid() = user_id)
-- check: 
-- challenges · challenges_public_read · SELECT · roles {public}
-- using: true
-- check: 
-- community_comment_likes · Users can like comments · INSERT · roles {authenticated}
-- using: 
-- check: (auth.uid() = user_id)
-- community_comment_likes · Users can unlike comments · DELETE · roles {authenticated}
-- using: (auth.uid() = user_id)
-- check: 
-- community_comment_likes · Users can view comment likes · SELECT · roles {authenticated}
-- using: true
-- check: 
-- community_comments · comments_admin_moderate · UPDATE · roles {public}
-- using: is_admin()
-- check: is_admin()
-- community_comments · comments_read_gated · SELECT · roles {public}
-- using: ((NOT is_deleted) AND (EXISTS ( SELECT 1
   FROM community_posts p
  WHERE ((p.id = community_comments.post_id) AND (now() <= community_post_lives_until(p.*)) AND community_post_viewer_allowed(p.group_id)))))
-- check: 
-- community_post_likes · likes_read_gated · SELECT · roles {public}
-- using: ((NOT community_post_in_anonymous_room(post_id)) AND ((auth.uid() = user_id) OR (EXISTS ( SELECT 1
   FROM community_posts p
  WHERE ((p.id = community_post_likes.post_id) AND (now() <= community_post_lives_until(p.*)) AND community_post_viewer_allowed(p.group_id))))))
-- check: 
-- community_post_shares · Users can share posts · INSERT · roles {authenticated}
-- using: 
-- check: (auth.uid() = user_id)
-- community_post_shares · Users can view post shares · SELECT · roles {authenticated}
-- using: true
-- check: 
-- community_post_shares · shares_insert_authed · INSERT · roles {public}
-- using: 
-- check: ((auth.uid() = user_id) AND (auth.uid() IS NOT NULL))
-- community_posts · posts_admin_moderate · UPDATE · roles {public}
-- using: is_admin()
-- check: is_admin()
-- community_posts · posts_read_gated · SELECT · roles {public}
-- using: ((NOT is_deleted) AND (NOT is_hidden) AND (now() <= community_post_lives_until(community_posts.*)) AND community_post_viewer_allowed(group_id))
-- check: 
-- community_reports · Admins can manage reports · ALL · roles {authenticated}
-- using: is_community_admin()
-- check: is_community_admin()
-- community_reports · Users can view own reports · SELECT · roles {authenticated}
-- using: ((auth.uid() = reporter_id) OR is_community_admin())
-- check: 
-- community_reports · reports_admin_read · SELECT · roles {public}
-- using: is_admin()
-- check: 
-- competitive_stats · competitive_stats_own_read · SELECT · roles {public}
-- using: (auth.uid() = user_id)
-- check: 
-- competitive_stats · competitive_stats_self_read · SELECT · roles {public}
-- using: (auth.uid() = user_id)
-- check: 
-- conversion_events · conversion_events_admin_read · SELECT · roles {public}
-- using: is_admin()
-- check: 
-- custom_flashcards · custom_cards_delete · DELETE · roles {public}
-- using: ((user_id = auth.uid()) OR is_admin())
-- check: 
-- custom_flashcards · custom_cards_insert_own · INSERT · roles {public}
-- using: 
-- check: ((auth.uid() IS NOT NULL) AND ((user_id = auth.uid()) OR is_admin()))
-- custom_flashcards · custom_cards_read · SELECT · roles {public}
-- using: (can_access_flashcards() OR is_admin())
-- check: 
-- custom_flashcards · custom_cards_update · UPDATE · roles {public}
-- using: ((user_id = auth.uid()) OR is_admin())
-- check: ((user_id = auth.uid()) OR is_admin())
-- daily_challenge · daily_challenge_all_own · ALL · roles {public}
-- using: (auth.uid() = user_id)
-- check: (auth.uid() = user_id)
-- difficulty_progress · difficulty_progress_all_own · ALL · roles {public}
-- using: (auth.uid() = user_id)
-- check: (auth.uid() = user_id)
-- duel_challenges · duel_challenges_involved · ALL · roles {public}
-- using: ((auth.uid() = challenger_id) OR (auth.uid() = target_id))
-- check: ((auth.uid() = challenger_id) OR (auth.uid() = target_id))
-- duel_reactions · duel_reactions_own_insert · INSERT · roles {public}
-- using: 
-- check: (auth.uid() = from_user_id)
-- duel_reactions · duel_reactions_round_read · SELECT · roles {public}
-- using: (EXISTS ( SELECT 1
   FROM duel_rounds dr
  WHERE ((dr.id = duel_reactions.round_id) AND ((dr.opponent_a = auth.uid()) OR (dr.opponent_b = auth.uid())))))
-- check: 
-- duel_responses · duel_responses_involved · ALL · roles {public}
-- using: (auth.uid() = user_id)
-- check: (auth.uid() = user_id)
-- duel_rounds · duel_rounds_involved · ALL · roles {public}
-- using: ((auth.uid() = opponent_a) OR (auth.uid() = opponent_b))
-- check: ((auth.uid() = opponent_a) OR (auth.uid() = opponent_b))
-- duel_waiting · duel_waiting_own_update · ALL · roles {public}
-- using: (auth.uid() = user_id)
-- check: (auth.uid() = user_id)
-- duel_waiting · duel_waiting_select · SELECT · roles {public}
-- using: (auth.uid() IS NOT NULL)
-- check: 
-- duels · duels_own_select · SELECT · roles {public}
-- using: (auth.uid() = user_id)
-- check: 
-- exams · exams_all_own · ALL · roles {public}
-- using: (auth.uid() = user_id)
-- check: (auth.uid() = user_id)
-- feedback_submissions · feedback_admin_all · ALL · roles {public}
-- using: is_admin()
-- check: is_admin()
-- feedback_submissions · feedback_insert_own · INSERT · roles {public}
-- using: 
-- check: ((auth.uid() = user_id) AND (auth.uid() IS NOT NULL))
-- feedback_submissions · feedback_select_own · SELECT · roles {public}
-- using: (auth.uid() = user_id)
-- check: 
-- generated_questions · generated_questions_modify · ALL · roles {public}
-- using: (auth.uid() = user_id)
-- check: (auth.uid() = user_id)
-- generated_questions · generated_questions_select · SELECT · roles {public}
-- using: (auth.uid() IS NOT NULL)
-- check: 
-- learning_analytics · analytics_all_own · ALL · roles {public}
-- using: (auth.uid() = user_id)
-- check: (auth.uid() = user_id)
-- license_renewal_attempts · license_attempts_select_own · SELECT · roles {public}
-- using: (auth.uid() = user_id)
-- check: 
-- live_event_messages · live_event_messages_author_delete · DELETE · roles {authenticated}
-- using: (author_id = auth.uid())
-- check: 
-- live_event_messages · live_event_messages_author_own · UPDATE · roles {authenticated}
-- using: (author_id = auth.uid())
-- check: (author_id = auth.uid())
-- live_event_messages · live_event_messages_insert_live · INSERT · roles {authenticated}
-- using: 
-- check: ((auth.uid() = author_id) AND (EXISTS ( SELECT 1
   FROM live_events le
  WHERE ((le.id = live_event_messages.event_id) AND (le.status = ''live''::text)))))
-- live_event_messages · live_event_messages_read · SELECT · roles {authenticated}
-- using: (EXISTS ( SELECT 1
   FROM live_events le
  WHERE ((le.id = live_event_messages.event_id) AND (le.status = ANY (ARRAY[''scheduled''::text, ''live''::text, ''closed''::text])))))
-- check: 
-- live_event_reactions · live_event_reactions_author_delete · DELETE · roles {authenticated}
-- using: (user_id = auth.uid())
-- check: 
-- live_event_reactions · live_event_reactions_author_own · UPDATE · roles {authenticated}
-- using: (user_id = auth.uid())
-- check: (user_id = auth.uid())
-- live_event_reactions · live_event_reactions_insert_live · INSERT · roles {authenticated}
-- using: 
-- check: ((auth.uid() = user_id) AND (EXISTS ( SELECT 1
   FROM live_events le
  WHERE ((le.id = live_event_reactions.event_id) AND (le.status = ''live''::text)))))
-- live_event_reactions · live_event_reactions_read · SELECT · roles {authenticated}
-- using: (EXISTS ( SELECT 1
   FROM live_events le
  WHERE ((le.id = live_event_reactions.event_id) AND (le.status = ANY (ARRAY[''scheduled''::text, ''live''::text, ''closed''::text])))))
-- check: 
-- live_events · live_events_admin_manage · ALL · roles {authenticated}
-- using: (EXISTS ( SELECT 1
   FROM profiles p
  WHERE ((p.id = auth.uid()) AND (p.role = ANY (ARRAY[''admin''::text, ''super_admin''::text])))))
-- check: (EXISTS ( SELECT 1
   FROM profiles p
  WHERE ((p.id = auth.uid()) AND (p.role = ANY (ARRAY[''admin''::text, ''super_admin''::text])))))
-- live_events · live_events_public_read · SELECT · roles {authenticated}
-- using: (status = ANY (ARRAY[''scheduled''::text, ''live''::text, ''closed''::text]))
-- check: 
-- loan_profiles · loan_profiles_select_own · SELECT · roles {public}
-- using: (auth.uid() = user_id)
-- check: 
-- loans · loans_select_party · SELECT · roles {public}
-- using: ((auth.uid() = lender_id) OR (auth.uid() = borrower_id))
-- check: 
-- marketplace_categories · marketplace_categories_admin_all · ALL · roles {public}
-- using: is_admin()
-- check: is_admin()
-- marketplace_categories · marketplace_categories_public_read · SELECT · roles {public}
-- using: true
-- check: 
-- marketplace_products · marketplace_products_admin_all · ALL · roles {public}
-- using: is_admin()
-- check: is_admin()
-- marketplace_products · marketplace_products_public_read · SELECT · roles {public}
-- using: ((is_published AND (NOT is_archived)) OR is_admin())
-- check: 
-- marketplace_purchases · marketplace_purchases_read_own · SELECT · roles {public}
-- using: (auth.uid() = user_id)
-- check: 
-- marketplace_sellers · marketplace_sellers_admin_all · ALL · roles {public}
-- using: is_admin()
-- check: is_admin()
-- marketplace_sellers · marketplace_sellers_public_read · SELECT · roles {public}
-- using: true
-- check: 
-- notifications · notifications_read_own · SELECT · roles {public}
-- using: (auth.uid() = user_id)
-- check: 
-- nursing_licenses · nursing_licenses_select_own · SELECT · roles {public}
-- using: (auth.uid() = user_id)
-- check: 
-- payments · payments_select_own · SELECT · roles {public}
-- using: (auth.uid() = user_id)
-- check: 
-- player_score_awards · player_score_awards_self_read · SELECT · roles {public}
-- using: (auth.uid() = user_id)
-- check: 
-- player_stats · player_stats_self_read · SELECT · roles {public}
-- using: (auth.uid() = user_id)
-- check: 
-- profile_privacy · profile_privacy_self · ALL · roles {public}
-- using: (auth.uid() = user_id)
-- check: (auth.uid() = user_id)
-- profiles · profiles_admin_read_all · SELECT · roles {public}
-- using: is_admin()
-- check: 
-- profiles · profiles_select_own · SELECT · roles {public}
-- using: (auth.uid() = id)
-- check: 
-- profiles · profiles_update_own · UPDATE · roles {public}
-- using: (auth.uid() = id)
-- check: ((auth.uid() = id) AND (role = my_role()))
-- push_log · push_log_own_read · SELECT · roles {public}
-- using: (auth.uid() = user_id)
-- check: 
-- push_subscriptions · push_subscriptions_own_delete · DELETE · roles {public}
-- using: (auth.uid() = user_id)
-- check: 
-- push_subscriptions · push_subscriptions_own_read · SELECT · roles {public}
-- using: (auth.uid() = user_id)
-- check: 
-- question_attempts · question_attempts_all_own · ALL · roles {public}
-- using: (auth.uid() = user_id)
-- check: (auth.uid() = user_id)
-- question_feedback · question_feedback_all_own · ALL · roles {public}
-- using: (auth.uid() = user_id)
-- check: (auth.uid() = user_id)
-- quiz_batch_questions · batch_questions_own · SELECT · roles {public}
-- using: (EXISTS ( SELECT 1
   FROM quiz_batches
  WHERE ((quiz_batches.id = quiz_batch_questions.batch_id) AND (quiz_batches.user_id = auth.uid()))))
-- check: 
-- quiz_batches · quiz_batches_own · SELECT · roles {public}
-- using: (auth.uid() = user_id)
-- check: 
-- quiz_levels · quiz_levels_admin_write · ALL · roles {public}
-- using: is_admin()
-- check: is_admin()
-- quiz_levels · quiz_levels_public_read · SELECT · roles {public}
-- using: is_active
-- check: 
-- quiz_questions · quiz_questions_admin_write · ALL · roles {public}
-- using: is_admin()
-- check: is_admin()
-- quiz_questions · quiz_questions_public_read · SELECT · roles {public}
-- using: true
-- check: 
-- quiz_results · quiz_results_leaderboard_read · SELECT · roles {public}
-- using: true
-- check: 
-- quiz_results · quiz_results_self_read · SELECT · roles {public}
-- using: (auth.uid() = user_id)
-- check: 
-- quiz_rooms · quiz_rooms_auth_read_active · SELECT · roles {public}
-- using: (auth.uid() IS NOT NULL)
-- check: 
-- referrals · referrals_involved_read · SELECT · roles {public}
-- using: ((auth.uid() = referrer_id) OR (auth.uid() = referred_id))
-- check: 
-- room_members · room_members_own_read · SELECT · roles {public}
-- using: (auth.uid() = user_id)
-- check: 
-- sc_product_catalog · sc_product_catalog_read · SELECT · roles {public}
-- using: true
-- check: 
-- service_rating_stats · service_rating_stats_admin_write · ALL · roles {public}
-- using: is_admin()
-- check: is_admin()
-- service_rating_stats · service_rating_stats_read · SELECT · roles {public}
-- using: ((auth.role() = ''authenticated''::text) OR is_admin())
-- check: 
-- service_ratings · service_ratings_select_own · SELECT · roles {public}
-- using: ((auth.uid() = user_id) OR is_admin())
-- check: 
-- smart_coin_ledger · sc_ledger_select_own · SELECT · roles {public}
-- using: (auth.uid() = user_id)
-- check: 
-- squad_members · squad_members_own_read · SELECT · roles {public}
-- using: (auth.uid() = user_id)
-- check: 
-- squad_rewards · squad_rewards_own_read · SELECT · roles {public}
-- using: (auth.uid() = user_id)
-- check: 
-- squads · squads_auth_read · SELECT · roles {public}
-- using: (auth.uid() IS NOT NULL)
-- check: 
-- study_group_members · members_admin_delete · DELETE · roles {public}
-- using: is_admin()
-- check: 
-- study_group_members · members_delete_own · DELETE · roles {public}
-- using: ((auth.uid() = user_id) AND (EXISTS ( SELECT 1
   FROM study_groups g
  WHERE ((g.id = study_group_members.group_id) AND (g.type <> ''anonymous''::text)))))
-- check: 
-- study_group_members · members_insert_own · INSERT · roles {public}
-- using: 
-- check: ((auth.uid() = user_id) AND (auth.uid() IS NOT NULL) AND (EXISTS ( SELECT 1
   FROM study_groups g
  WHERE ((g.id = study_group_members.group_id) AND (g.type <> ''anonymous''::text)))))
-- study_group_members · members_read_masked · SELECT · roles {public}
-- using: (is_admin() OR (auth.uid() = user_id) OR (EXISTS ( SELECT 1
   FROM study_groups g
  WHERE ((g.id = study_group_members.group_id) AND (g.type <> ''anonymous''::text)))))
-- check: 
-- study_groups · groups_admin_delete · DELETE · roles {public}
-- using: is_admin()
-- check: 
-- study_groups · groups_admin_update · UPDATE · roles {public}
-- using: is_admin()
-- check: is_admin()
-- study_groups · groups_insert_authed · INSERT · roles {public}
-- using: 
-- check: ((auth.uid() = creator_id) AND (auth.uid() IS NOT NULL) AND (type <> ''anonymous''::text))
-- study_groups · groups_owner_delete · DELETE · roles {public}
-- using: ((auth.uid() = creator_id) AND (type <> ''anonymous''::text))
-- check: 
-- study_groups · groups_owner_update · UPDATE · roles {public}
-- using: ((auth.uid() = creator_id) AND (type <> ''anonymous''::text))
-- check: ((auth.uid() = creator_id) AND (type <> ''anonymous''::text))
-- study_groups · groups_public_read_active · SELECT · roles {public}
-- using: is_active
-- check: 
-- subscription_plans · plans_public_read · SELECT · roles {public}
-- using: true
-- check: 
-- subscriptions · subscriptions_admin_all · ALL · roles {public}
-- using: is_admin()
-- check: is_admin()
-- subscriptions · subscriptions_select_own · SELECT · roles {public}
-- using: (auth.uid() = user_id)
-- check: 
-- testimonials · testimonials_admin_write · ALL · roles {public}
-- using: is_admin()
-- check: is_admin()
-- testimonials · testimonials_public_read · SELECT · roles {public}
-- using: true
-- check: 
-- transactions · transactions_select_own · SELECT · roles {public}
-- using: (auth.uid() = user_id)
-- check: 
-- user_achievements · user_achievements_own_read · SELECT · roles {public}
-- using: (auth.uid() = user_id)
-- check: 
-- user_blocks · user_blocks_delete_own · DELETE · roles {public}
-- using: (auth.uid() = blocker_id)
-- check: 
-- user_blocks · user_blocks_insert_own · INSERT · roles {public}
-- using: 
-- check: (auth.uid() = blocker_id)
-- user_blocks · user_blocks_read_own · SELECT · roles {public}
-- using: (auth.uid() = blocker_id)
-- check: 
-- user_cosmetics · user_cosmetics_read_own · SELECT · roles {public}
-- using: (auth.uid() = user_id)
-- check: 
-- user_course_difficulty · course_difficulty_all_own · ALL · roles {public}
-- using: (auth.uid() = user_id)
-- check: (auth.uid() = user_id)
-- user_course_quota · course_quota_all_own · ALL · roles {public}
-- using: (auth.uid() = user_id)
-- check: (auth.uid() = user_id)
-- user_course_quota · course_quota_select_own · SELECT · roles {public}
-- using: (auth.uid() = user_id)
-- check: 
-- user_flashcards · user_flashcards_all_own · ALL · roles {public}
-- using: (auth.uid() = user_id)
-- check: (auth.uid() = user_id)
-- user_question_history · uqh_own · ALL · roles {public}
-- using: (auth.uid() = user_id)
-- check: (auth.uid() = user_id)
-- user_quiz_progress · quiz_progress_all_own · ALL · roles {public}
-- using: (auth.uid() = user_id)
-- check: (auth.uid() = user_id)
-- user_relationships · relationships_delete_involved · DELETE · roles {public}
-- using: ((auth.uid() = user_id) OR (auth.uid() = target_id))
-- check: 
-- user_relationships · relationships_read_involved · SELECT · roles {public}
-- using: ((auth.uid() = user_id) OR (auth.uid() = target_id))
-- check: 
-- user_sessions · user_sessions_delete_own · DELETE · roles {public}
-- using: (auth.uid() = user_id)
-- check: 
-- user_sessions · user_sessions_insert_own · INSERT · roles {public}
-- using: 
-- check: (auth.uid() = user_id)
-- user_sessions · user_sessions_select_own · SELECT · roles {public}
-- using: (auth.uid() = user_id)
-- check: 
-- user_sessions · user_sessions_update_own · UPDATE · roles {public}
-- using: (auth.uid() = user_id)
-- check: (auth.uid() = user_id)
-- voting_campaigns · voting_campaigns_admin_write · ALL · roles {public}
-- using: is_admin()
-- check: is_admin()
-- voting_campaigns · voting_campaigns_read · SELECT · roles {public}
-- using: ((auth.role() = ''authenticated''::text) OR is_admin())
-- check: 
-- voting_candidates · voting_candidates_admin_write · ALL · roles {public}
-- using: is_admin()
-- check: is_admin()
-- voting_candidates · voting_candidates_read · SELECT · roles {public}
-- using: ((auth.role() = ''authenticated''::text) OR is_admin())
-- check: 
-- voting_options · voting_options_admin_all · ALL · roles {public}
-- using: is_admin()
-- check: is_admin()
-- voting_options · voting_options_select_all · SELECT · roles {public}
-- using: true
-- check: 
-- voting_polls · voting_polls_admin_update · UPDATE · roles {public}
-- using: is_admin()
-- check: is_admin()
-- voting_polls · voting_polls_select_all · SELECT · roles {public}
-- using: ((status = ''active''::text) OR (creator_id = auth.uid()) OR is_admin())
-- check: 
-- voting_responses · voting_responses_select_all · SELECT · roles {public}
-- using: true
-- check: 

-- ===== server_config ROWS =====

-- anonymous_fight: {
    "attack_actions": [
        "punch",
        "kick",
        "fuckoff",
        "waka"
    ],
    "window_seconds": 30
}

-- anonymous_membership: {
    "warning_seconds": 600,
    "presence_grace_seconds": 45,
    "activity_deadline_seconds": 900
}

-- anonymous_message: {
    "upvote_threshold": 7,
    "downvote_threshold": 10,
    "vote_adjust_seconds": 180,
    "base_lifetime_seconds": 600
}

-- anonymous_social: {
    "cooldown_seconds": 8
}

-- arena_bot_rules: {
    "accuracy": {
        "win": 0.93,
        "lose": 0.42
    },
    "win_rates": {
        "house": 0.40,
        "apollo": 0.90,
        "zainab": 0.60
    }
}

-- arena_rules: {
    "score": {
        "skip": 0,
        "correct": 1,
        "incorrect": 0,
        "correct_double": 2,
        "incorrect_double": 0
    },
    "format": "blitz",
    "stakes": [
        1,
        2,
        5,
        10,
        20
    ],
    "double_max": 2,
    "stake_fixed": 2,
    "grace_seconds": 15,
    "practice_stake": 0,
    "question_count": 40,
    "no_show_seconds": 120,
    "duration_seconds": 90,
    "invite_ttl_seconds": 60,
    "no_activity_seconds": 30,
    "heartbeat_gap_seconds": 10,
    "invite_expiry_seconds": 600,
    "ready_timeout_seconds": 120,
    "presence_window_seconds": 90
}

-- arena_treasury: {
    "user_id": null
}

-- blitz_duel: {
    "max_pace": 12,
    "min_pace": 3,
    "stake_sc": 2,
    "bot_accuracy": 0.70,
    "default_pace": 6,
    "match_seconds": 90,
    "win_payout_sc": 4,
    "draw_refund_sc": 2,
    "question_count": 32,
    "bot_flow_max_ms": 16000,
    "bot_flow_min_ms": 8000,
    "rate_flow_per_min": 10,
    "rate_skip_per_min": 30,
    "bot_max_interval_ms": 7500,
    "bot_min_interval_ms": 3500,
    "rate_answer_per_min": 30,
    "rate_create_per_min": 5
}

-- economy: {
    "premium_bonus_sc": 30,
    "duel_wins_enabled": true,
    "transfers_enabled": true,
    "passive_faucets_enabled": false
}

-- license_renewal: {
    "fee_sc": 100,
    "pass_pct": 80,
    "reminder_days": [
        30,
        7,
        1
    ],
    "question_count": 50,
    "validity_months": 12,
    "retry_cooldown_hours": 24
}

-- live_classes: {
    "seat_cap": 150,
    "stage_max": 5,
    "flower_cost_sc": 20,
    "invite_max_uses": 200,
    "seat_price_kobo": 30000,
    "seat_hold_seconds": 300,
    "away_limit_seconds": 600,
    "replay_window_days": 7,
    "max_seats_per_bundle": 50,
    "listen_required_ratio": 0.8,
    "max_replay_window_days": 90
}

-- loan: {
    "interest_pct": 10,
    "max_principal_sc": 100000,
    "min_principal_sc": 1,
    "shark_license_fee_sc": 500,
    "repayment_window_hours": 48,
    "shark_max_active_loans": 10,
    "normal_max_active_loans": 3,
    "shark_require_balance_sc": 250
}

-- premium_offer: {
    "enabled": false,
    "ends_at": null,
    "subline": null,
    "headline": null,
    "starts_at": null
}

-- social_loans: {
    "enabled": true,
    "grace_hours": 24,
    "max_term_days": 14,
    "min_term_days": 1,
    "max_interest_pct": 25,
    "max_principal_sc": 50,
    "min_interest_pct": 0,
    "min_principal_sc": 5,
    "lender_max_active": 3,
    "borrower_max_active": 1,
    "pending_expiry_hours": 72,
    "lender_max_outstanding_sc": 100
}

-- transfers: {
    "fee_sc": 0,
    "max_sc": 200,
    "min_sc": 1,
    "enabled": true,
    "daily_cap_sc": 500,
    "hourly_count": 10
}

-- world_bank: {
    "max_sc": 200,
    "min_sc": 10,
    "enabled": true,
    "term_days": 7,
    "capital_sc": 10000,
    "interest_pct": 10,
    "max_active_loans": 1,
    "max_outstanding_sc": 400
}

-- ===== ROW COUNTS (estimates) =====

-- questions: 15240
-- blitz_duel_questions: 2000
-- user_question_history: 1679
-- quiz_batch_questions: 1147
-- community_posts: 745
-- arena_match_events: 487
-- question_attempts: 483
-- refresh_tokens: 464
-- smart_coin_ledger: 441
-- competitive_match_answers: 343
-- quiz_batches: 183
-- user_course_quota: 118
-- quiz_results: 116
-- mfa_amr_claims: 112
-- sessions: 112
-- duels: 98
-- difficulty_progress: 94
-- user_quiz_progress: 88
-- competitive_matches: 87
-- user_sessions: 72
-- anonymous_message_meta: 69
-- anonymous_encoded_messages: 59
-- identities: 59
-- profiles: 59
-- users: 59
-- daily_challenge: 58
-- learning_analytics: 57
-- anonymous_room_events: 56
-- player_score_awards: 44
-- user_achievements: 44
-- user_flashcards: 43
-- arena_invites: 39
-- community_post_votes: 38
-- social_activity_events: 29
-- achievements: 21
-- objects: 19
-- schema_migrations: 18
-- server_config: 16
-- migrations: 13
-- community_notice_acks: 11
-- anonymous_room_identities: 10
-- anonymous_fights: 8
-- nursing_licenses: 8
-- subscriptions: 8
-- marketplace_categories: 7
-- player_stats: 7
-- buckets: 6
-- schema_migrations: 6
-- anonymous_event_reactions: 5
-- subscription_plans: 5
-- anonymous_social_actions: 4
-- challenges: 4
-- community_post_reactions: 4
-- competitive_stats: 4
-- campaign_totals: 3
-- push_subscriptions: 3
-- sc_product_catalog: 3
-- subscription: 3
-- voting_candidates: 3
-- admin_audit_log: 2
-- anonymous_room_member_prefs: 2
-- arena_presence: 2
-- campaign_votes: 2
-- community_reports: 2
-- custom_flashcards: 2
-- job: 2
-- live_events: 2
-- loan_profiles: 2
-- profile_privacy: 2
-- user_cosmetics: 2
-- wallet_pins: 2
-- anonymous_duels: 1
-- app_settings: 1
-- community_comments: 1
-- community_post_likes: 1
-- community_post_shares: 1
-- loans: 1
-- marketplace_products: 1
-- marketplace_sellers: 1
-- question_feedback: 1
-- referrals: 1
-- squad_members: 1
-- squads: 1
-- study_groups: 1
-- user_relationships: 1
-- voting_campaigns: 1
-- worldbank_loans: 1
-- anonymous_combat_events: 0
-- anonymous_membership_gifts: 0
-- anonymous_memberships: 0
-- anonymous_presence: 0
-- anonymous_social_prefs: 0
-- anonymous_spectators: 0
-- arena_queue: 0
-- audit_log_entries: 0
-- blitz_duel_rate_limits: 0
-- blitz_duels: 0
-- buckets_analytics: 0
-- buckets_vectors: 0
-- campaign_vote_audit: 0
-- challenge_completions: 0
-- community_comment_likes: 0
-- conversion_events: 0
-- custom_oauth_providers: 0
-- duel_challenges: 0
-- duel_reactions: 0
-- duel_responses: 0
-- duel_rounds: 0
-- duel_waiting: 0
-- exams: 0
-- feedback_submissions: 0
-- flow_state: 0
-- generated_questions: 0
-- instances: 0
-- job_run_details: 0
-- lecture_audit_log: 0
-- lecture_cant_hear: 0
-- lecture_classroom_invites: 0
-- lecture_classroom_members: 0
-- lecture_classrooms: 0
-- lecture_gifts: 0
-- lecture_marks: 0
-- lecture_messages: 0
-- lecture_notes: 0
-- lecture_poll_votes: 0
-- lecture_polls: 0
-- lecture_profiles: 0
-- lecture_quiz_answers: 0
-- lecture_quiz_questions: 0
-- lecture_quizzes: 0
-- lecture_seat_bundles: 0
-- lecture_seat_orders: 0
-- lecture_sessions: 0
-- lecture_stage_slots: 0
-- lecturer_permissions: 0
-- license_renewal_attempts: 0
-- live_event_messages: 0
-- live_event_reactions: 0
-- marketplace_purchases: 0
-- messages: 0
-- messages_2026_11_02: 0
-- messages_2026_11_03: 0
-- messages_2026_11_04: 0
-- messages_2026_11_05: 0
-- messages_2026_11_06: 0
-- messages_2026_11_07: 0
-- messages_2026_11_08: 0
-- messages_2026_11_09: 0
-- mfa_challenges: 0
-- mfa_factors: 0
-- mfa_recovery_code_sets: 0
-- mfa_recovery_codes: 0
-- note_attempts: 0
-- note_key_points: 0
-- note_listens: 0
-- note_questions: 0
-- note_transcript_lines: 0
-- notification_preferences: 0
-- notifications: 0
-- oauth_authorizations: 0
-- oauth_client_states: 0
-- oauth_clients: 0
-- oauth_consents: 0
-- one_time_tokens: 0
-- payments: 0
-- profile_views: 0
-- push_log: 0
-- quiz_levels: 0
-- quiz_questions: 0
-- quiz_rooms: 0
-- room_members: 0
-- s3_multipart_uploads: 0
-- s3_multipart_uploads_parts: 0
-- saml_providers: 0
-- saml_relay_states: 0
-- scim_tokens: 0
-- scim_users: 0
-- secrets: 0
-- service_rating_stats: 0
-- service_ratings: 0
-- session_listens: 0
-- social_loans: 0
-- social_reports: 0
-- social_sc_requests: 0
-- squad_rewards: 0
-- sso_domains: 0
-- sso_providers: 0
-- study_group_members: 0
-- testimonials: 0
-- transactions: 0
-- user_blocks: 0
-- user_course_difficulty: 0
-- vector_indexes: 0
-- voting_options: 0
-- voting_polls: 0
-- voting_responses: 0
-- webauthn_challenges: 0
-- webauthn_credentials: 0