PARITY TRIAGE (AE2) - from docs/1v1/_parity-report.md (479 diffs, pre-AE3 fixes)
Scope rule (owner AE decision 1): public schema judged zero-tolerance;
app-authored objects in managed schemas (auth.* triggers, storage.*
policies, storage.buckets) in scope; Supabase template drift inside
auth/realtime/storage is managed drift - reported, never edited.

Category x scope counts:
  category | public | auth | storage | realtime | other
  tables | 3 | 0 | 0 | 19 | 0
  constraints | 280 | 47 | 9 | 2 | 0
  functions | 39 | 0 | 20 | 1 | 2
  triggers | 0 | 1 | 0 | 0 | 0
  policies | 0 | 0 | 7 | 0 | 0
  table_grants | 0 | 0 | 0 | 49 | 0

The 1 trigger (auth):
  schema=auth table=users trigger=on_auth_user_created
  definition: CREATE TRIGGER on_auth_user_created AFTER INSERT ON auth.users FOR EACH ROW EXECUTE FUNCTION handle_new_user()
  tgenabled: O (O=origin/enabled)
  LIVE has it, TEST lacks it (MISSING on TEST). Function handle_new_user()
  exists on TEST (public schema matched); the trigger itself is
  app-authored (migration v1 era hook on auth.users) but sits on a
  managed table the bootstrap generator skips - AE3 emits it explicitly.

The 7 policies (all storage.objects, LIVE has, TEST lacks):
  storage.objects.avatars_owner_write cmd=INSERT roles={public}
  storage.objects.avatars_public_read cmd=SELECT roles={public}
  storage.objects.branding_public_read cmd=SELECT roles={public}
  storage.objects.sounds_public_read cmd=SELECT roles={public}
  storage.objects.sounds_service_write cmd=INSERT roles={public}
  storage.objects.uploads_owner_all cmd=ALL roles={public}
  storage.objects.uploads_public_read cmd=SELECT roles={public}
  All 7 are app-authored bucket policies from migrations; fresh-project
  template does not create them. AE3 tries once to reproduce them.

Managed drift (accepted scope, listed not edited):
  auth examples:
    [constraints] auth.custom_oauth_providers.custom_oauth_providers_authorization_url_https :: DIFFERS fields=check_expr
    [constraints] auth.custom_oauth_providers.custom_oauth_providers_authorization_url_length :: DIFFERS fields=check_expr
    [constraints] auth.custom_oauth_providers.custom_oauth_providers_client_id_length :: DIFFERS fields=check_expr
  storage examples:
    [constraints] storage.bucket_lifecycle_states.bucket_lifecycle_continuation_object_check :: DIFFERS fields=check_expr
    [constraints] storage.bucket_lifecycle_states.bucket_lifecycle_failure_count_check :: DIFFERS fields=check_expr
    [constraints] storage.bucket_lifecycle_states.bucket_lifecycle_last_result_object_check :: DIFFERS fields=check_expr
  realtime examples:
    [tables] realtime.messages.topic :: DIFFERS fields=ordinal_position
    [tables] realtime.messages.extension :: DIFFERS fields=ordinal_position
    [tables] realtime.messages.payload :: DIFFERS fields=ordinal_position
  Auth check-expression diffs are GoTrue template-version drift;
  realtime ordinal_position diffs are column-order template drift;
  realtime table_grants (49) are grants the bootstrap skips with the
  managed schema. None are public-schema defects.

Every PUBLIC diff (322 lines):
  [tables] public.anonymous_message_meta.tag :: DIFFERS fields=ordinal_position
  [tables] public.anonymous_message_meta.is_encoded :: DIFFERS fields=ordinal_position
  [tables] public.anonymous_message_meta.created_at :: DIFFERS fields=ordinal_position
  [constraints] public.anonymous_combat_events.anonymous_combat_events_group_id_fkey :: DIFFERS fields=ref_table
  [constraints] public.anonymous_duels.anonymous_duels_a_move_check :: DIFFERS fields=check_expr
  [constraints] public.anonymous_duels.anonymous_duels_b_move_check :: DIFFERS fields=check_expr
  [constraints] public.anonymous_duels.anonymous_duels_distinct :: DIFFERS fields=check_expr
  [constraints] public.anonymous_duels.anonymous_duels_event_id_fkey :: DIFFERS fields=ref_table
  [constraints] public.anonymous_duels.anonymous_duels_group_id_fkey :: DIFFERS fields=ref_table
  [constraints] public.anonymous_duels.anonymous_duels_status_check :: DIFFERS fields=check_expr
  [constraints] public.anonymous_encoded_messages.anonymous_encoded_messages_post_id_fkey :: DIFFERS fields=ref_table
  [constraints] public.anonymous_event_reactions.anonymous_event_reactions_event_id_fkey :: DIFFERS fields=ref_table
  [constraints] public.anonymous_fights.anonymous_fights_group_id_fkey :: DIFFERS fields=ref_table
  [constraints] public.anonymous_membership_gifts.anonymous_membership_gifts_amount_check :: DIFFERS fields=check_expr
  [constraints] public.anonymous_membership_gifts.anonymous_membership_gifts_group_id_fkey :: DIFFERS fields=ref_table
  [constraints] public.anonymous_membership_gifts.anonymous_membership_gifts_status_check :: DIFFERS fields=check_expr
  [constraints] public.anonymous_memberships.anonymous_memberships_amount_check :: DIFFERS fields=check_expr
  [constraints] public.anonymous_memberships.anonymous_memberships_group_id_fkey :: DIFFERS fields=ref_table
  [constraints] public.anonymous_memberships.anonymous_memberships_status_check :: DIFFERS fields=check_expr
  [constraints] public.anonymous_memberships.anonymous_memberships_tier_check :: DIFFERS fields=check_expr
  [constraints] public.anonymous_message_meta.anonymous_message_meta_post_id_fkey :: DIFFERS fields=ref_table
  [constraints] public.anonymous_presence.anonymous_presence_group_id_fkey :: DIFFERS fields=ref_table
  [constraints] public.anonymous_room_events.anonymous_room_events_group_id_fkey :: DIFFERS fields=ref_table
  [constraints] public.anonymous_room_events.anonymous_room_events_kind_check :: DIFFERS fields=check_expr
  [constraints] public.anonymous_room_events.anonymous_room_events_post_id_fkey :: DIFFERS fields=ref_table
  [constraints] public.anonymous_room_events.anonymous_room_events_status_check :: DIFFERS fields=check_expr
  [constraints] public.anonymous_room_identities.anonymous_room_identities_alias_check :: DIFFERS fields=check_expr
  [constraints] public.anonymous_room_identities.anonymous_room_identities_group_id_fkey :: DIFFERS fields=ref_table
  [constraints] public.anonymous_social_actions.anonymous_social_actions_post_id_fkey :: DIFFERS fields=ref_table
  [constraints] public.anonymous_spectators.anonymous_spectators_amount_check :: DIFFERS fields=check_expr
  [constraints] public.anonymous_spectators.anonymous_spectators_group_id_fkey :: DIFFERS fields=ref_table
  [constraints] public.anonymous_spectators.anonymous_spectators_status_check :: DIFFERS fields=check_expr
  [constraints] public.anonymous_spectators.anonymous_spectators_tier_check :: DIFFERS fields=check_expr
  [constraints] public.arena_invites.arena_invites_match_id_fkey :: DIFFERS fields=ref_table
  [constraints] public.arena_invites.arena_invites_no_self :: DIFFERS fields=check_expr
  [constraints] public.arena_invites.arena_invites_status_check :: DIFFERS fields=check_expr
  [constraints] public.arena_match_events.arena_match_events_match_id_fkey :: DIFFERS fields=ref_table
  [constraints] public.arena_queue.arena_queue_format_check :: DIFFERS fields=check_expr
  [constraints] public.arena_queue.arena_queue_mode_check :: DIFFERS fields=check_expr
  [constraints] public.arena_queue.arena_queue_stake_check :: DIFFERS fields=check_expr
  [constraints] public.blitz_duel_questions.blitz_duel_questions_correct_answer_check :: DIFFERS fields=check_expr
  [constraints] public.blitz_duel_questions.blitz_duel_questions_options_complete :: DIFFERS fields=check_expr
  [constraints] public.blitz_duel_questions.blitz_duel_questions_options_object :: DIFFERS fields=check_expr
  [constraints] public.blitz_duel_questions.blitz_duel_questions_text_present :: DIFFERS fields=check_expr
  [constraints] public.blitz_duels.blitz_duels_correct_count_check :: DIFFERS fields=check_expr
  [constraints] public.blitz_duels.blitz_duels_current_index_check :: DIFFERS fields=check_expr
  [constraints] public.blitz_duels.blitz_duels_index_bounds :: DIFFERS fields=check_expr
  [constraints] public.blitz_duels.blitz_duels_pace_seconds_check :: DIFFERS fields=check_expr
  [constraints] public.blitz_duels.blitz_duels_payout_sc_check :: DIFFERS fields=check_expr
  [constraints] public.blitz_duels.blitz_duels_question_count_check :: DIFFERS fields=check_expr
  [constraints] public.blitz_duels.blitz_duels_score_check :: DIFFERS fields=check_expr
  [constraints] public.blitz_duels.blitz_duels_skip_count_check :: DIFFERS fields=check_expr
  [constraints] public.blitz_duels.blitz_duels_stake_sc_check :: DIFFERS fields=check_expr
  [constraints] public.blitz_duels.blitz_duels_status_check :: DIFFERS fields=check_expr
  [constraints] public.blitz_duels.blitz_duels_window :: DIFFERS fields=check_expr
  [constraints] public.blitz_duels.blitz_duels_wrong_count_check :: DIFFERS fields=check_expr
  [constraints] public.campaign_totals.campaign_totals_campaign_id_fkey :: DIFFERS fields=ref_table
  [constraints] public.campaign_totals.campaign_totals_candidate_id_fkey :: DIFFERS fields=ref_table
  [constraints] public.campaign_vote_audit.campaign_vote_audit_action_check :: DIFFERS fields=check_expr
  [constraints] public.campaign_vote_audit.campaign_vote_audit_campaign_id_fkey :: DIFFERS fields=ref_table
  [constraints] public.campaign_vote_audit.campaign_vote_audit_candidate_id_fkey :: DIFFERS fields=ref_table
  [constraints] public.campaign_vote_audit.campaign_vote_audit_vote_id_fkey :: DIFFERS fields=ref_table
  [constraints] public.campaign_votes.campaign_votes_campaign_id_fkey :: DIFFERS fields=ref_table
  [constraints] public.campaign_votes.campaign_votes_candidate_id_fkey :: DIFFERS fields=ref_table
  [constraints] public.challenge_completions.challenge_completions_challenge_key_fkey :: DIFFERS fields=ref_table
  [constraints] public.challenges.challenges_metric_check :: DIFFERS fields=check_expr
  [constraints] public.community_comment_likes.community_comment_likes_comment_id_fkey :: DIFFERS fields=ref_table
  [constraints] public.community_comments.community_comments_content_check :: DIFFERS fields=check_expr
  [constraints] public.community_comments.community_comments_parent_comment_id_fkey :: DIFFERS fields=ref_table
  [constraints] public.community_comments.community_comments_post_id_fkey :: DIFFERS fields=ref_table
  [constraints] public.community_post_likes.community_post_likes_post_id_fkey :: DIFFERS fields=ref_table
  [constraints] public.community_post_reactions.community_post_reactions_post_id_fkey :: DIFFERS fields=ref_table
  [constraints] public.community_post_shares.community_post_shares_post_id_fkey :: DIFFERS fields=ref_table
  [constraints] public.community_post_votes.community_post_votes_post_id_fkey :: DIFFERS fields=ref_table
  [constraints] public.community_post_votes.community_post_votes_value_check :: DIFFERS fields=check_expr
  [constraints] public.community_posts.community_posts_group_id_fkey :: DIFFERS fields=ref_table
  [constraints] public.community_posts.community_posts_reply_to_post_id_fkey :: DIFFERS fields=ref_table
  [constraints] public.community_posts.community_posts_section_check :: DIFFERS fields=check_expr
  [constraints] public.community_reports.community_reports_check :: DIFFERS fields=check_expr
  [constraints] public.community_reports.community_reports_comment_id_fkey :: DIFFERS fields=ref_table
  [constraints] public.community_reports.community_reports_post_id_fkey :: DIFFERS fields=ref_table
  [constraints] public.community_reports.community_reports_status_check :: DIFFERS fields=check_expr
  [constraints] public.competitive_match_answers.competitive_match_answers_match_id_fkey :: DIFFERS fields=ref_table
  [constraints] public.competitive_match_answers.competitive_match_answers_question_index_check :: DIFFERS fields=check_expr
  [constraints] public.competitive_matches.competitive_matches_format_check :: DIFFERS fields=check_expr
  [constraints] public.competitive_matches.competitive_matches_framework_check :: DIFFERS fields=check_expr
  [constraints] public.competitive_matches.competitive_matches_match_type_check :: DIFFERS fields=check_expr
  [constraints] public.competitive_matches.competitive_matches_opponent_bot_check :: DIFFERS fields=check_expr
  [constraints] public.competitive_matches.competitive_matches_stake_check :: DIFFERS fields=check_expr
  [constraints] public.competitive_matches.competitive_matches_status_check :: DIFFERS fields=check_expr
  [constraints] public.competitive_stats.competitive_stats_risk_tier_check :: DIFFERS fields=check_expr
  [constraints] public.custom_flashcards.custom_flashcards_difficulty_check :: DIFFERS fields=check_expr
  [constraints] public.duel_challenges.duel_challenges_status_check :: DIFFERS fields=check_expr
  [constraints] public.duel_reactions.duel_reactions_emoji_check :: DIFFERS fields=check_expr
  [constraints] public.duel_reactions.duel_reactions_round_id_fkey :: DIFFERS fields=ref_table
  [constraints] public.duel_responses.duel_responses_round_id_fkey :: DIFFERS fields=ref_table
  [constraints] public.duel_rounds.duel_rounds_status_check :: DIFFERS fields=check_expr
  [constraints] public.duel_waiting.duel_waiting_format_check :: DIFFERS fields=check_expr
  [constraints] public.exams.exams_user_id_fkey :: DIFFERS fields=ref_table
  [constraints] public.feedback_submissions.feedback_submissions_status_check :: DIFFERS fields=check_expr
  [constraints] public.feedback_submissions.feedback_submissions_type_check :: DIFFERS fields=check_expr
  [constraints] public.learning_analytics.learning_analytics_user_id_fkey :: DIFFERS fields=ref_table
  [constraints] public.lecture_audit_log.lecture_audit_action_check :: DIFFERS fields=check_expr
  [constraints] public.lecture_audit_log.lecture_audit_log_classroom_id_fkey :: DIFFERS fields=ref_table
  [constraints] public.lecture_cant_hear.lecture_cant_hear_session_id_fkey :: DIFFERS fields=ref_table
  [constraints] public.lecture_classroom_invites.lecture_classroom_invites_bundle_id_fkey :: DIFFERS fields=ref_table
  [constraints] public.lecture_classroom_invites.lecture_classroom_invites_classroom_id_fkey :: DIFFERS fields=ref_table
  [constraints] public.lecture_classroom_invites.lecture_classroom_invites_kind_check :: DIFFERS fields=check_expr
  [constraints] public.lecture_classroom_invites.lecture_classroom_invites_max_uses_check :: DIFFERS fields=check_expr
  [constraints] public.lecture_classroom_invites.lecture_classroom_invites_used_count_check :: DIFFERS fields=check_expr
  [constraints] public.lecture_classroom_invites.lecture_invites_used_within_max :: DIFFERS fields=check_expr
  [constraints] public.lecture_classroom_members.lecture_classroom_members_blocked_reason_check :: DIFFERS fields=check_expr
  [constraints] public.lecture_classroom_members.lecture_classroom_members_classroom_id_fkey :: DIFFERS fields=ref_table
  [constraints] public.lecture_classroom_members.lecture_classroom_members_role_check :: DIFFERS fields=check_expr
  [constraints] public.lecture_classroom_members.lecture_classroom_members_status_check :: DIFFERS fields=check_expr
  [constraints] public.lecture_classrooms.lecture_classrooms_description_check :: DIFFERS fields=check_expr
  [constraints] public.lecture_classrooms.lecture_classrooms_replay_window_days_check :: DIFFERS fields=check_expr
  [constraints] public.lecture_classrooms.lecture_classrooms_status_check :: DIFFERS fields=check_expr
  [constraints] public.lecture_classrooms.lecture_classrooms_subject_check :: DIFFERS fields=check_expr
  [constraints] public.lecture_classrooms.lecture_classrooms_ticket_price_kobo_check :: DIFFERS fields=check_expr
  [constraints] public.lecture_classrooms.lecture_classrooms_title_check :: DIFFERS fields=check_expr
  [constraints] public.lecture_gifts.lecture_gifts_classroom_id_fkey :: DIFFERS fields=ref_table
  [constraints] public.lecture_gifts.lecture_gifts_kind_check :: DIFFERS fields=check_expr
  [constraints] public.lecture_gifts.lecture_gifts_session_id_fkey :: DIFFERS fields=ref_table
  [constraints] public.lecture_marks.lecture_marks_offset_seconds_check :: DIFFERS fields=check_expr
  [constraints] public.lecture_marks.lecture_marks_session_id_fkey :: DIFFERS fields=ref_table
  [constraints] public.lecture_marks.lecture_marks_text_check :: DIFFERS fields=check_expr
  [constraints] public.lecture_messages.lecture_messages_classroom_id_fkey :: DIFFERS fields=ref_table
  [constraints] public.lecture_messages.lecture_messages_kind_check :: DIFFERS fields=check_expr
  [constraints] public.lecture_messages.lecture_messages_offset_seconds_check :: DIFFERS fields=check_expr
  [constraints] public.lecture_messages.lecture_messages_session_id_fkey :: DIFFERS fields=ref_table
  [constraints] public.lecture_messages.lecture_messages_text_check :: DIFFERS fields=check_expr
  [constraints] public.lecture_notes.lecture_notes_classroom_id_fkey :: DIFFERS fields=ref_table
  [constraints] public.lecture_notes.lecture_notes_duration_seconds_check :: DIFFERS fields=check_expr
  [constraints] public.lecture_notes.lecture_notes_session_id_fkey :: DIFFERS fields=ref_table
  [constraints] public.lecture_notes.lecture_notes_status_check :: DIFFERS fields=check_expr
  [constraints] public.lecture_notes.lecture_notes_title_check :: DIFFERS fields=check_expr
  [constraints] public.lecture_notes.lecture_notes_transcript_status_check :: DIFFERS fields=check_expr
  [constraints] public.lecture_notes.lecture_notes_window_shape :: DIFFERS fields=check_expr
  [constraints] public.lecture_poll_votes.lecture_poll_votes_picked_index_check :: DIFFERS fields=check_expr
  [constraints] public.lecture_poll_votes.lecture_poll_votes_poll_id_fkey :: DIFFERS fields=ref_table
  [constraints] public.lecture_polls.lecture_polls_classroom_id_fkey :: DIFFERS fields=ref_table
  [constraints] public.lecture_polls.lecture_polls_correct_index_check :: DIFFERS fields=check_expr
  [constraints] public.lecture_polls.lecture_polls_options_check :: DIFFERS fields=check_expr
  [constraints] public.lecture_polls.lecture_polls_question_check :: DIFFERS fields=check_expr
  [constraints] public.lecture_polls.lecture_polls_session_id_fkey :: DIFFERS fields=ref_table
  [constraints] public.lecture_polls.lecture_polls_status_check :: DIFFERS fields=check_expr
  [constraints] public.lecture_polls.lecture_polls_time_shape :: DIFFERS fields=check_expr
  [constraints] public.lecture_profiles.lecture_profiles_check :: DIFFERS fields=check_expr
  [constraints] public.lecture_profiles.lecture_profiles_display_name_check :: DIFFERS fields=check_expr
  [constraints] public.lecture_profiles.lecture_profiles_photo_url_check :: DIFFERS fields=check_expr
  [constraints] public.lecture_quiz_answers.lecture_quiz_answers_latency_ms_check :: DIFFERS fields=check_expr
  [constraints] public.lecture_quiz_answers.lecture_quiz_answers_picked_check :: DIFFERS fields=check_expr
  [constraints] public.lecture_quiz_answers.lecture_quiz_answers_question_id_fkey :: DIFFERS fields=ref_table
  [constraints] public.lecture_quiz_answers.lecture_quiz_answers_quiz_id_fkey :: DIFFERS fields=ref_table
  [constraints] public.lecture_quiz_questions.lecture_quiz_questions_correct_index_check :: DIFFERS fields=check_expr
  [constraints] public.lecture_quiz_questions.lecture_quiz_questions_options_check :: DIFFERS fields=check_expr
  [constraints] public.lecture_quiz_questions.lecture_quiz_questions_question_check :: DIFFERS fields=check_expr
  [constraints] public.lecture_quiz_questions.lecture_quiz_questions_quiz_id_fkey :: DIFFERS fields=ref_table
  [constraints] public.lecture_quiz_questions.lecture_quiz_questions_timer_seconds_check :: DIFFERS fields=check_expr
  [constraints] public.lecture_quizzes.lecture_quizzes_classroom_id_fkey :: DIFFERS fields=ref_table
  [constraints] public.lecture_quizzes.lecture_quizzes_session_id_fkey :: DIFFERS fields=ref_table
  [constraints] public.lecture_quizzes.lecture_quizzes_status_check :: DIFFERS fields=check_expr
  [constraints] public.lecture_quizzes.lecture_quizzes_time_shape :: DIFFERS fields=check_expr
  [constraints] public.lecture_seat_bundles.lecture_seat_bundles_classroom_id_fkey :: DIFFERS fields=ref_table
  [constraints] public.lecture_seat_bundles.lecture_seat_bundles_refund_state_check :: DIFFERS fields=check_expr
  [constraints] public.lecture_seat_bundles.lecture_seat_bundles_seats_total_check :: DIFFERS fields=check_expr
  [constraints] public.lecture_seat_orders.lecture_seat_orders_classroom_id_fkey :: DIFFERS fields=ref_table
  [constraints] public.lecture_seat_orders.lecture_seat_orders_seats_total_check :: DIFFERS fields=check_expr
  [constraints] public.lecture_seat_orders.lecture_seat_orders_status_check :: DIFFERS fields=check_expr
  [constraints] public.lecture_sessions.lecture_sessions_cant_hear_count_check :: DIFFERS fields=check_expr
  [constraints] public.lecture_sessions.lecture_sessions_classroom_id_fkey :: DIFFERS fields=ref_table
  [constraints] public.lecture_sessions.lecture_sessions_duration_seconds_check :: DIFFERS fields=check_expr
  [constraints] public.lecture_sessions.lecture_sessions_status_check :: DIFFERS fields=check_expr
  [constraints] public.lecture_sessions.lecture_sessions_time_shape :: DIFFERS fields=check_expr
  [constraints] public.lecture_stage_slots.lecture_stage_slots_session_id_fkey :: DIFFERS fields=ref_table
  [constraints] public.live_event_messages.live_event_messages_author_alias_check :: DIFFERS fields=check_expr
  [constraints] public.live_event_messages.live_event_messages_author_id_fkey :: DIFFERS fields=ref_table
  [constraints] public.live_event_messages.live_event_messages_content_check :: DIFFERS fields=check_expr
  [constraints] public.live_event_messages.live_event_messages_event_id_fkey :: DIFFERS fields=ref_table
  [constraints] public.live_event_reactions.live_event_reactions_emoji_check :: DIFFERS fields=check_expr
  [constraints] public.live_event_reactions.live_event_reactions_event_id_fkey :: DIFFERS fields=ref_table
  [constraints] public.live_event_reactions.live_event_reactions_message_id_fkey :: DIFFERS fields=ref_table
  [constraints] public.live_event_reactions.live_event_reactions_user_id_fkey :: DIFFERS fields=ref_table
  [constraints] public.live_events.live_events_created_by_fkey :: DIFFERS fields=ref_table
  [constraints] public.live_events.live_events_description_check :: DIFFERS fields=check_expr
  [constraints] public.live_events.live_events_status_check :: DIFFERS fields=check_expr
  [constraints] public.live_events.live_events_title_check :: DIFFERS fields=check_expr
  [constraints] public.loans.loans_principal_sc_check :: DIFFERS fields=check_expr
  [constraints] public.loans.loans_status_check :: DIFFERS fields=check_expr
  [constraints] public.marketplace_products.marketplace_products_access_type_check :: DIFFERS fields=check_expr
  [constraints] public.marketplace_products.marketplace_products_category_id_fkey :: DIFFERS fields=ref_table
  [constraints] public.marketplace_products.marketplace_products_cosmetic_price_check :: DIFFERS fields=check_expr
  [constraints] public.marketplace_products.marketplace_products_kind_check :: DIFFERS fields=check_expr
  [constraints] public.marketplace_products.marketplace_products_seller_id_fkey :: DIFFERS fields=ref_table
  [constraints] public.marketplace_purchases.marketplace_purchases_product_id_fkey :: DIFFERS fields=ref_table
  [constraints] public.marketplace_purchases.marketplace_purchases_status_check :: DIFFERS fields=check_expr
  [constraints] public.marketplace_sellers.marketplace_sellers_verification_status_check :: DIFFERS fields=check_expr
  [constraints] public.note_attempts.note_attempts_note_id_fkey :: DIFFERS fields=ref_table
  [constraints] public.note_attempts.note_attempts_score_check :: DIFFERS fields=check_expr
  [constraints] public.note_attempts.note_attempts_total_check :: DIFFERS fields=check_expr
  [constraints] public.note_key_points.note_key_points_note_id_fkey :: DIFFERS fields=ref_table
  [constraints] public.note_key_points.note_key_points_offset_seconds_check :: DIFFERS fields=check_expr
  [constraints] public.note_key_points.note_key_points_text_check :: DIFFERS fields=check_expr
  [constraints] public.note_listens.note_listens_note_id_fkey :: DIFFERS fields=ref_table
  [constraints] public.note_listens.note_listens_seconds_check :: DIFFERS fields=check_expr
  [constraints] public.note_questions.note_questions_kind_check :: DIFFERS fields=check_expr
  [constraints] public.note_questions.note_questions_note_id_fkey :: DIFFERS fields=ref_table
  [constraints] public.note_questions.note_questions_offset_seconds_check :: DIFFERS fields=check_expr
  [constraints] public.note_questions.note_questions_question_check :: DIFFERS fields=check_expr
  [constraints] public.note_questions.note_questions_status_check :: DIFFERS fields=check_expr
  [constraints] public.note_transcript_lines.note_transcript_lines_line_no_check :: DIFFERS fields=check_expr
  [constraints] public.note_transcript_lines.note_transcript_lines_note_id_fkey :: DIFFERS fields=ref_table
  [constraints] public.nursing_licenses.nursing_licenses_status_check :: DIFFERS fields=check_expr
  [constraints] public.player_score_awards.player_score_awards_batch_id_fkey :: DIFFERS fields=ref_table
  [constraints] public.profile_views.profile_views_no_self :: DIFFERS fields=check_expr
  [constraints] public.profiles.profiles_identity_name_check :: DIFFERS fields=check_expr
  [constraints] public.push_log.push_log_user_id_fkey :: DIFFERS fields=ref_table
  [constraints] public.push_subscriptions.push_subscriptions_user_id_fkey :: DIFFERS fields=ref_table
  [constraints] public.quiz_batch_questions.quiz_batch_questions_batch_id_fkey :: DIFFERS fields=ref_table
  [constraints] public.quiz_batch_questions.quiz_batch_questions_question_id_fkey :: DIFFERS fields=ref_table
  [constraints] public.quiz_levels.quiz_levels_difficulty_check :: DIFFERS fields=check_expr
  [constraints] public.quiz_questions.quiz_questions_level_id_fkey :: DIFFERS fields=ref_table
  [constraints] public.quiz_results.quiz_results_group_id_fkey :: DIFFERS fields=ref_table
  [constraints] public.referrals.referrals_status_check :: DIFFERS fields=check_expr
  [constraints] public.room_members.room_members_room_id_fkey :: DIFFERS fields=ref_table
  [constraints] public.sc_product_catalog.sc_product_catalog_price_check :: DIFFERS fields=check_expr
  [constraints] public.service_ratings.service_ratings_category_check :: DIFFERS fields=check_expr
  [constraints] public.service_ratings.service_ratings_rating_check :: DIFFERS fields=check_expr
  [constraints] public.session_listens.session_listens_seconds_check :: DIFFERS fields=check_expr
  [constraints] public.session_listens.session_listens_session_id_fkey :: DIFFERS fields=ref_table
  [constraints] public.social_activity_events.social_activity_events_kind_check :: DIFFERS fields=check_expr
  [constraints] public.social_loans.social_loans_forfeited_sc_check :: DIFFERS fields=check_expr
  [constraints] public.social_loans.social_loans_interest_sc_check :: DIFFERS fields=check_expr
  [constraints] public.social_loans.social_loans_no_self :: DIFFERS fields=check_expr
  [constraints] public.social_loans.social_loans_principal_sc_check :: DIFFERS fields=check_expr
  [constraints] public.social_loans.social_loans_recovered_sc_check :: DIFFERS fields=check_expr
  [constraints] public.social_loans.social_loans_status_check :: DIFFERS fields=check_expr
  [constraints] public.social_loans.social_loans_total_due_sc_check :: DIFFERS fields=check_expr
  [constraints] public.social_reports.social_reports_context_type_check :: DIFFERS fields=check_expr
  [constraints] public.social_reports.social_reports_no_self :: DIFFERS fields=check_expr
  [constraints] public.social_reports.social_reports_reason_check :: DIFFERS fields=check_expr
  [constraints] public.social_reports.social_reports_status_check :: DIFFERS fields=check_expr
  [constraints] public.social_sc_requests.social_sc_requests_amount_check :: DIFFERS fields=check_expr
  [constraints] public.social_sc_requests.social_sc_requests_no_self :: DIFFERS fields=check_expr
  [constraints] public.social_sc_requests.social_sc_requests_status_check :: DIFFERS fields=check_expr
  [constraints] public.squad_members.squad_members_role_check :: DIFFERS fields=check_expr
  [constraints] public.squad_members.squad_members_squad_id_fkey :: DIFFERS fields=ref_table
  [constraints] public.squad_rewards.squad_rewards_squad_id_fkey :: DIFFERS fields=ref_table
  [constraints] public.study_group_members.study_group_members_group_id_fkey :: DIFFERS fields=ref_table
  [constraints] public.study_group_members.study_group_members_role_check :: DIFFERS fields=check_expr
  [constraints] public.study_groups.study_groups_event_duration_check :: DIFFERS fields=check_expr
  [constraints] public.study_groups.study_groups_event_ended_reason_check :: DIFFERS fields=check_expr
  [constraints] public.study_groups.study_groups_event_window_check :: DIFFERS fields=check_expr
  [constraints] public.study_groups.study_groups_founding_member_cap_check :: DIFFERS fields=check_expr
  [constraints] public.study_groups.study_groups_free_spectator_cap_check :: DIFFERS fields=check_expr
  [constraints] public.study_groups.study_groups_member_limit_check :: DIFFERS fields=check_expr
  [constraints] public.study_groups.study_groups_member_price_check :: DIFFERS fields=check_expr
  [constraints] public.study_groups.study_groups_privacy_check :: DIFFERS fields=check_expr
  [constraints] public.study_groups.study_groups_spectator_price_check :: DIFFERS fields=check_expr
  [constraints] public.study_groups.study_groups_state_check :: DIFFERS fields=check_expr
  [constraints] public.study_groups.study_groups_type_check :: DIFFERS fields=check_expr
  [constraints] public.subscription_plans.subscription_plans_price_non_negative :: DIFFERS fields=check_expr
  [constraints] public.subscription_plans.subscription_plans_reference_above_price :: DIFFERS fields=check_expr
  [constraints] public.subscription_plans.subscription_plans_reference_non_negative :: DIFFERS fields=check_expr
  [constraints] public.subscriptions.subscriptions_user_id_fkey :: DIFFERS fields=ref_table
  [constraints] public.user_achievements.user_achievements_achievement_id_fkey :: DIFFERS fields=ref_table
  [constraints] public.user_blocks.user_blocks_no_self :: DIFFERS fields=check_expr
  [constraints] public.user_flashcards.user_flashcards_status_check :: DIFFERS fields=check_expr
  [constraints] public.user_flashcards.user_flashcards_user_id_fkey :: DIFFERS fields=ref_table
  [constraints] public.user_relationships.user_relationships_rel_type_check :: DIFFERS fields=check_expr
  [constraints] public.user_relationships.user_relationships_status_check :: DIFFERS fields=check_expr
  [constraints] public.voting_campaigns.voting_campaigns_status_check :: DIFFERS fields=check_expr
  [constraints] public.voting_campaigns.voting_campaigns_votes_per_user_check :: DIFFERS fields=check_expr
  [constraints] public.voting_campaigns.voting_campaigns_window :: DIFFERS fields=check_expr
  [constraints] public.voting_candidates.voting_candidates_campaign_id_fkey :: DIFFERS fields=ref_table
  [constraints] public.voting_options.voting_options_poll_id_fkey :: DIFFERS fields=ref_table
  [constraints] public.voting_polls.voting_polls_status_check :: DIFFERS fields=check_expr
  [constraints] public.voting_responses.voting_responses_option_id_fkey :: DIFFERS fields=ref_table
  [constraints] public.voting_responses.voting_responses_poll_id_fkey :: DIFFERS fields=ref_table
  [constraints] public.wallet_pins.wallet_pins_failed_attempts_check :: DIFFERS fields=check_expr
  [constraints] public.worldbank_loans.worldbank_loans_principal_check :: DIFFERS fields=check_expr
  [constraints] public.worldbank_loans.worldbank_loans_status_check :: DIFFERS fields=check_expr
  [functions] public._anon_event_clock_lock() :: DIFFERS fields=proacl
  [functions] public._anon_event_on_activate() :: DIFFERS fields=proacl
  [functions] public._anon_event_seat_guard() :: DIFFERS fields=proacl
  [functions] public._lecture_cfg() :: DIFFERS fields=proacl
  [functions] public._lecture_live_session(p_classroom uuid) :: DIFFERS fields=proacl
  [functions] public._squad_roll_week(p_squad_id bigint) :: DIFFERS fields=proacl
  [functions] public.bump_group_quiz_streak(p_group_id bigint, p_user_id uuid) :: DIFFERS fields=proacl
  [functions] public.cleanup_expired_batches() :: DIFFERS fields=proacl
  [functions] public.community_can_view(p_user uuid, p_group bigint) :: DIFFERS fields=proacl
  [functions] public.community_group_feed(p_group bigint, p_limit integer, p_user uuid) :: DIFFERS fields=proacl
  [functions] public.community_member_count(p_group bigint) :: DIFFERS fields=proacl
  [functions] public.community_panel(p_group bigint, p_user uuid) :: DIFFERS fields=proacl
  [functions] public.community_post_in_anonymous_room(p_post uuid) :: DIFFERS fields=proacl
  [functions] public.community_post_viewer_allowed(p_group bigint) :: DIFFERS fields=proacl
  [functions] public.community_role_for_group(p_user uuid, p_group bigint) :: DIFFERS fields=proacl
  [functions] public.get_course_difficulty_status(p_user_id uuid) :: DIFFERS fields=proacl
  [functions] public.get_one_course_difficulty_status(p_user_id uuid, p_course_key text) :: DIFFERS fields=proacl
  [functions] public.get_session_mode() :: DIFFERS fields=proacl
  [functions] public.handle_new_user() :: DIFFERS fields=proacl
  [functions] public.is_admin() :: DIFFERS fields=proacl
  [functions] public.is_community_admin() :: DIFFERS fields=proacl
  [functions] public.lecture_note_attempt(p_user uuid, p_note uuid, p_score integer, p_total integer, p_client_request_id text) :: DIFFERS fields=proacl
  [functions] public.list_active_sessions(p_user_id uuid) :: DIFFERS fields=proacl
  [functions] public.my_role() :: DIFFERS fields=proacl
  [functions] public.record_course_difficulty_correct(p_user_id uuid, p_course_key text, p_difficulty text) :: DIFFERS fields=proacl
  [functions] public.record_duel_response(p_round_id bigint, p_round_index integer, p_correct boolean) :: DIFFERS fields=proacl
  [functions] public.record_question_seen(p_user_id uuid, p_question_id text, p_correct boolean) :: DIFFERS fields=proacl
  [functions] public.register_session(p_user_id uuid, p_session_id text, p_device_identifier text) :: DIFFERS fields=proacl
  [functions] public.register_session(p_user_id uuid, p_session_id text, p_device_identifier text, p_grace_seconds integer) :: DIFFERS fields=proacl
  [functions] public.register_session_soft(p_user_id uuid, p_session_id text, p_device_identifier text) :: DIFFERS fields=proacl
  [functions] public.respond_duel_challenge(p_challenge_id bigint, p_accept boolean) :: DIFFERS fields=proacl
  [functions] public.revoke_session(p_user_id uuid, p_session_id text, p_device_identifier text) :: DIFFERS fields=proacl
  [functions] public.send_duel_challenge(p_target uuid, p_mode text, p_stake integer) :: DIFFERS fields=proacl
  [functions] public.session_is_active(p_user_id uuid, p_session_id text) :: DIFFERS fields=proacl
  [functions] public.set_community_updated_at() :: DIFFERS fields=proacl
  [functions] public.settle_duel_round(p_round_id bigint) :: DIFFERS fields=proacl
  [functions] public.squad_weekly_progress() :: DIFFERS fields=proacl
  [functions] public.touch_session(p_user_id uuid, p_session_id text) :: DIFFERS fields=proacl
  [functions] public.touch_updated_at() :: DIFFERS fields=proacl

Diagnosis of public classes (from AE3 probes):
  - tables (3): ordinal_position only (dropped-column gap artifact on
    anonymous_message_meta: LIVE attnum gaps renumber differently).
  - constraints ref_table: inventory format is unqualified for
    public targets, qualified otherwise - checker query format bug,
    fixed in AE4 checker (schema-qualified only for non-public).
  - constraints check_expr: outer-parenthesis deparse difference
    (PG pretty printing) - checker normalisation fix in AE4.
  - functions proacl (13): generator grant replay skips the empty-
    grantee PUBLIC entry present in LIVE proacl (e.g. =X/postgres).
    AE3 generator fix: replay every acl entry incl. PUBLIC.
  - table_grants public: 0 diffs. policies public: 0 diffs.

