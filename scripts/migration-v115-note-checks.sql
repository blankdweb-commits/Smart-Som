-- v115 — note check questions (post-listening assessments).
-- lecture_note_attempt only records a client-supplied score/total; the
-- questions themselves had nowhere to live. These tables + RPCs close that:
-- the lecturer sets 4-option questions per note, students answer once each,
-- grading happens in SQL, and the correct answer is revealed only after answering.

create table if not exists public.note_check_questions (
  id            uuid primary key default gen_random_uuid(),
  note_id       uuid not null references public.lecture_notes (id) on delete cascade,
  sort          integer not null check (sort >= 1),
  question      text not null check (char_length(btrim(question)) between 3 and 300),
  options       text[] not null check (array_length(options, 1) = 4),
  correct_index smallint not null check (correct_index between 1 and 4),
  created_at    timestamptz not null default now(),
  unique (note_id, sort)
);

alter table public.note_check_questions enable row level security;
revoke all on public.note_check_questions from public, anon, authenticated;

create table if not exists public.note_check_answers (
  question_id uuid not null references public.note_check_questions (id) on delete cascade,
  user_id     uuid not null references auth.users (id) on delete cascade,
  picked      smallint not null check (picked between 1 and 4),
  correct     boolean not null,
  created_at  timestamptz not null default now(),
  primary key (question_id, user_id)
);

alter table public.note_check_answers enable row level security;
revoke all on public.note_check_answers from public, anon, authenticated;

-- Owner sets the check questions for a DRAFT note (replaces the set).
create or replace function public.note_check_set(
  p_owner uuid, p_note uuid, p_questions jsonb
)
returns jsonb
language plpgsql security definer set search_path = public
as $$
declare
  v_note public.lecture_notes;
  v_q jsonb;
  v_correct smallint;
  v_n int := 0;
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
  if p_questions is null or jsonb_array_length(p_questions) = 0
     or jsonb_array_length(p_questions) > 20 then
    return jsonb_build_object('ok', false, 'error', 'INVALID_QUIZ');
  end if;

  delete from public.note_check_questions where note_id = p_note;

  for v_q in select * from jsonb_array_elements(p_questions) loop
    v_correct := (v_q ->> 'correctIndex')::smallint;
    if coalesce(btrim(coalesce(v_q ->> 'question', '')), '') = ''
       or jsonb_array_length(coalesce(v_q -> 'options', '[]'::jsonb)) <> 4
       or v_correct is null or v_correct < 1 or v_correct > 4 then
      return jsonb_build_object('ok', false, 'error', 'INVALID_QUIZ');
    end if;
    v_n := v_n + 1;
    insert into public.note_check_questions (note_id, sort, question, options, correct_index)
    values (
      p_note, v_n, btrim(v_q ->> 'question'),
      (select coalesce(array_agg(x), '{}'::text[])
         from jsonb_array_elements_text(v_q -> 'options') as x),
      v_correct
    );
  end loop;

  if v_n = 0 then
    return jsonb_build_object('ok', false, 'error', 'INVALID_QUIZ');
  end if;

  return jsonb_build_object('ok', true, 'questionCount', v_n);
end;
$$;

revoke all on function public.note_check_set(uuid, uuid, jsonb) from public, anon, authenticated;
grant execute on function public.note_check_set(uuid, uuid, jsonb) to service_role;

-- Student answers once per question. First answer wins; graded in SQL.
create or replace function public.note_check_answer(
  p_user uuid, p_question uuid, p_picked smallint
)
returns jsonb
language plpgsql security definer set search_path = public
as $$
declare
  v_q public.note_check_questions;
  v_note public.lecture_notes;
begin
  select * into v_q from public.note_check_questions where id = p_question;
  if v_q.id is null then
    return jsonb_build_object('ok', false, 'error', 'QUESTION_NOT_FOUND');
  end if;
  select * into v_note from public.lecture_notes where id = v_q.note_id;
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
  if coalesce(p_picked, 0) < 1 or coalesce(p_picked, 0) > 4 then
    return jsonb_build_object('ok', false, 'error', 'INVALID_PICK');
  end if;

  insert into public.note_check_answers (question_id, user_id, picked, correct)
  values (p_question, p_user, p_picked, v_q.correct_index = p_picked)
  on conflict (question_id, user_id) do nothing;

  return jsonb_build_object('ok', true,
    'correct', v_q.correct_index = p_picked,
    'correctIndex', v_q.correct_index);
end;
$$;

revoke all on function public.note_check_answer(uuid, uuid, smallint) from public, anon, authenticated;
grant execute on function public.note_check_answer(uuid, uuid, smallint) to service_role;

notify pgrst, 'reload schema';
