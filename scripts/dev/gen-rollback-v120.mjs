import fs from 'fs';
import path from 'path';
import { fileURLToPath } from 'url';

const __filename = fileURLToPath(import.meta.url);
const __dirname = path.dirname(__filename);
const root = path.resolve(__dirname, '..', '..');

const fnFiles = [
  'docs/1v1/_live-_arena_board__p_count_integer.sql',
  'docs/1v1/_live-_arena_create_match_core__p_mode_text_p_stake_integer_p_opponent_id_uuid_p_bot_text_p_practice_boolean.sql',
  'docs/1v1/_live-arena_create_match__p_mode_text_p_stake_integer_p_opponent_id_uuid_p_bot_text_p_practice_boolean.sql',
  'docs/1v1/_live-arena_enqueue__p_mode_text_p_stake_integer_p_format_text.sql',
  'docs/1v1/_live-arena_invite__p_to_user_uuid_p_stake_integer.sql',
  'docs/1v1/_live-arena_invite_respond__p_invite_id_bigint_p_accept_boolean.sql',
  'docs/1v1/_live-fn-_cm_serve_questions__p_ids_jsonb.sql',
  'docs/1v1/_live-fn-arena_invites_list__none.sql',
  'docs/1v1/_live-fn-arena_answer__p_match_id_uuid_p_question_index_integer_p_selected_text_p_double_boolean_p_skipped_boolean.sql',
  'docs/1v1/_live-fn-_arena_bot_turn__p_match_id_uuid_p_index_integer.sql',
];

const out = [];
out.push('-- Rollback for scripts/migration-v120-arena-1v1-bank-functions.sql');
out.push('-- Generated from live pg_get_functiondef snapshots saved in docs/1v1/_live-*.sql.');
out.push('-- Refresh these _live-* defs from a fresh live SQL gateway before applying in a new environment; do not hand-edit function bodies.');
out.push('BEGIN;');
out.push('');
out.push("DROP FUNCTION IF EXISTS public._arena_course_subject(text);");
out.push('');
out.push("DROP FUNCTION IF EXISTS public._arena_board(integer, text);");
out.push("DROP FUNCTION IF EXISTS public._arena_create_match_core(text, integer, uuid, text, boolean, text);");
out.push("DROP FUNCTION IF EXISTS public.arena_create_match(text, integer, uuid, text, boolean, text);");
out.push("DROP FUNCTION IF EXISTS public.arena_enqueue(text, integer, text, text);");
out.push("DROP FUNCTION IF EXISTS public.arena_invite(uuid, integer, text);");
out.push("DROP FUNCTION IF EXISTS public.arena_invite_respond(bigint, boolean);");
out.push("DROP FUNCTION IF EXISTS public._cm_serve_questions(jsonb);");
out.push("DROP FUNCTION IF EXISTS public.arena_invites_list();");
out.push("DROP FUNCTION IF EXISTS public.arena_answer(uuid, integer, text, boolean, boolean);");
out.push("DROP FUNCTION IF EXISTS public._arena_bot_turn(uuid, integer);");
out.push('');
for (const rel of fnFiles) {
  const body = fs.readFileSync(path.join(root, rel), 'utf8').trimEnd();
  out.push(body + ';');
  out.push('');
}
out.push('COMMIT;');
out.push('');

const target = path.join(root, 'scripts', 'rollback-v120-arena-1v1-bank-functions.sql');
fs.writeFileSync(target, out.join('\n'), 'utf8');
console.log('wrote', target);
