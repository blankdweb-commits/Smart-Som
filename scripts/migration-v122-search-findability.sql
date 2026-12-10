-- ###########################################################################
-- migration-v122-search-findability.sql
--
-- THE COMPLAINT: "I search for users in the leaderboard and I cannot find
-- them."
--
-- THE CAUSE, measured against the live DB before this file was written:
--   * public.profiles had 62 rows and only 4 of them had is_activated = true.
--   * Both search RPCs (v96 scholar_search, v79/v96 friend_search) filter on
--     `p.is_activated`, so 58 registered scholars were unsearchable.
--   * The leaderboard itself ranks EVERY profile (v37), so the same 58 people
--     ARE listed on the board. Visible there, invisible in the search box -
--     that inconsistency is the bug, not a missing index.
--   * On top of that, the ILIKE '%...%' predicates had no trigram indexes, so
--     each keystroke was a sequential scan of profiles, and the displayed
--     handle 'Scholar-abcdef' only matched when the user typed 'abcdef'
--     WITHOUT the 'Scholar-' prefix they actually see on screen.
--
-- THIS FILE:
--   1. enables pg_trgm and adds GIN trigram indexes on the two searched
--      columns, so '%query%' is index-backed instead of a seq scan;
--   2. recreates scholar_search and friend_search with the activation filter
--      removed (operator decision: search everyone - the ranking already
--      shows everyone) and the handle match widened to the full displayed
--      'Scholar-<hash>' form.
--
-- NOTHING ELSE CHANGES: same signatures (no PGRST203 overload), same ACLs,
-- same relationship/block handling, same cap-inside-subquery shape that v96
-- fixed, same pseudonym naming rule (_person_pair_name). No rows are read,
-- written or deleted.
--
-- Idempotent: create extension/index are if-not-exists, functions are
-- create-or-replace, ACLs are re-asserted.
-- ###########################################################################

-- ###########################################################################
-- 1. Make the search predicates indexable
-- ###########################################################################
--
-- ILIKE '%x%' can never use a btree index (the leading wildcard defeats the
-- prefix ordering). pg_trgm decomposes the pattern into trigrams and a GIN
-- index answers it. On 62 rows this is invisible; on a real cohort it is the
-- difference between one indexed lookup and a full scan per keystroke.
create extension if not exists pg_trgm;

create index if not exists idx_profiles_identity_name_trgm
  on public.profiles using gin (identity_name gin_trgm_ops);

create index if not exists idx_profiles_full_name_trgm
  on public.profiles using gin (full_name gin_trgm_ops);


-- ###########################################################################
-- 2. friend_search - the activation filter is gone
-- ###########################################################################
--
-- Kept byte-equivalent to v96 apart from:
--   * `and p.is_activated` removed;
--   * the handle predicate now matches the DISPLAYED handle, prefix included.
-- The cap stays INSIDE the subquery (the v96 fix) - moving it back out would
-- return the whole user directory to a blank query again.
create or replace function public.friend_search(p_query text default null)
returns jsonb
language plpgsql security definer set search_path = public
as $$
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
      select jsonb_agg(jsonb_build_object(
               'userId', s.id,
               'name', public._person_pair_name(v_user, s.id),
               'hasIdentityName', coalesce(nullif(btrim(s.identity_name), ''), '') <> ''
             ) order by lower(public._person_pair_name(v_user, s.id)))
        from (
          select p.id, p.identity_name
            from public.profiles p
           where p.id <> v_user
             -- v122: no activation filter. Every registered scholar is
             -- findable, which is what the leaderboard already shows.
             and (v_q is null
               or p.identity_name ilike '%' || v_q || '%'
               or p.full_name ilike '%' || v_q || '%'
               -- The handle users actually see is 'Scholar-<hash>'; match it
               -- whole, so pasting the displayed handle works too.
               or ('Scholar-' || substr(md5(p.id::text), 1, 6)) ilike '%' || v_q || '%')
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
$$;

revoke all on function public.friend_search(text) from public, anon;
grant execute on function public.friend_search(text) to authenticated, service_role;


-- ###########################################################################
-- 3. scholar_search - same two changes, everything else preserved
-- ###########################################################################
--
-- The v96 shape is kept exactly: _player_ranks() materialised once, the
-- relationship reported per row, blocked scholars filtered, the pseudonym
-- naming rule, `rank` as an output of the rank RPC (its column is `rank`, NOT
-- `r` - see the v96 incident).
create or replace function public.scholar_search(
  p_query text default null,
  p_limit int default 25
)
returns jsonb
language plpgsql security definer set search_path = public
as $$
declare
  v_user uuid := auth.uid();
  v_q text := nullif(btrim(coalesce(p_query, '')), '');
  v_limit int := greatest(least(coalesce(p_limit, 25), 50), 1);
  v_out jsonb;
begin
  if v_user is null then
    return jsonb_build_object('ok', false, 'error', 'UNAUTHENTICATED');
  end if;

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
           left join public.user_relationships rel
                  on ((rel.user_id = v_user and rel.target_id = p.id)
                   or (rel.target_id = v_user and rel.user_id = p.id))
          where p.id <> v_user
            -- v122: no activation filter (see the header).
            and (v_q is null
              or p.identity_name ilike '%' || v_q || '%'
              or p.full_name ilike '%' || v_q || '%'
              or ('Scholar-' || substr(md5(p.id::text), 1, 6)) ilike '%' || v_q || '%')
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
$$;

revoke all on function public.scholar_search(text, int) from public, anon;
grant execute on function public.scholar_search(text, int) to authenticated, service_role;

notify pgrst, 'reload schema';
