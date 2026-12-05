-- ###########################################################################
-- migration-v116-community-view-security-invoker.sql
--
-- PURPOSE
--   Resolve Supabase Security Advisor `security_definer_view` (0010) for:
--     - public.community_profiles
--     - public.community_feed
--
-- SAFETY / COMPATIBILITY CONTRACT
--   - Preserves exact view names.
--   - Preserves exact output columns, column order, types, aliases, joins,
--     filters, and front-end-facing semantics.
--   - Preserves underlying table structures (no table DDL changes).
--   - No DROP CASCADE. No unrelated RPC changes. No SC Coin / _sc_apply changes.
--   - No storage policy changes. No legacy audio migration.
--   - Does NOT broaden public profile visibility. Private profile columns remain
--     protected by existing profiles RLS and are not exposed by broad new SELECT
--     policies.
--
-- DESIGN
--   Both views are set to SECURITY INVOKER (satisfies 0010). To avoid exposing
--   private profiles.* fields or broadening profiles RLS, community_profiles
--   reads only the already-public Community fields through a narrow SECURITY
--   DEFINER helper that returns exactly those 5 fields. This is not a SECURITY
--   DEFINER view; the view itself is invoker. The helper exposes no field that
--   community_profiles did not already expose publicly.
--
-- Idempotent: CREATE OR REPLACE / GRANTs.
-- ###########################################################################

begin;

-- ---------------------------------------------------------------------------
-- 1) Narrow public-profile helper (already-public fields only)
-- ---------------------------------------------------------------------------
create or replace function public._community_public_profiles()
returns table (
  id uuid,
  display_name text,
  avatar_url text,
  year text,
  has_crown boolean
)
language sql
stable
security definer
set search_path = public
as $$
  select
    p.id,
    case
      when coalesce(nullif(btrim(p.identity_name), ''::text), ''::text) = ''::text then 'Scholar'::text
      else btrim(p.identity_name)
    end as display_name,
    ''::text as avatar_url,
    case
      when p.level ~ '^\d'::text then regexp_replace(p.level, '[^0-9]'::text, ''::text, 'g'::text)
      else null::text
    end as year,
    public._has_crown(p.id) as has_crown
  from public.profiles p;
$$;

revoke all on function public._community_public_profiles() from public;
grant execute on function public._community_public_profiles() to anon, authenticated, service_role;

-- Share counts are visible through community_feed to anon/authenticated today.
-- community_post_shares SELECT RLS is authenticated-only; this narrow definer
-- helper preserves the existing aggregate visibility without granting direct
-- anon SELECT on share rows.
create or replace function public._community_post_share_count(p_post_id uuid)
returns integer
language sql
stable
security definer
set search_path = public
as $$
  select count(*)::integer
    from public.community_post_shares s
   where s.post_id = p_post_id;
$$;

revoke all on function public._community_post_share_count(uuid) from public;
grant execute on function public._community_post_share_count(uuid) to anon, authenticated, service_role;

-- ---------------------------------------------------------------------------
-- 2) community_profiles - security invoker, exact contract preserved
-- ---------------------------------------------------------------------------
create or replace view public.community_profiles
with (security_invoker = true)
as
  select
    cp.id,
    cp.display_name,
    cp.avatar_url,
    cp.year,
    cp.has_crown
  from public._community_public_profiles() cp;

comment on view public.community_profiles is
  'Public-safe Community profile projection. security_invoker=true; exposes only id/display_name/avatar_url/year/has_crown via narrow definer helper. Private profile columns remain protected by profiles RLS.';

revoke all on public.community_profiles from anon, authenticated;
grant select on public.community_profiles to anon, authenticated, service_role;

-- ---------------------------------------------------------------------------
-- 3) community_feed - security invoker, exact contract preserved
-- ---------------------------------------------------------------------------
create or replace view public.community_feed
with (security_invoker = true)
as
  select
    p.id,
    p.author_id,
    p.content,
    p.image_url,
    p.section,
    p.group_id,
    p.created_at,
    p.last_interaction_at,
    public.community_post_lives_until(p.*) as lives_until,
    cp.display_name,
    cp.avatar_url,
    cp.year,
    (select count(*)::integer as count
       from public.community_post_likes l
      where l.post_id = p.id) as like_count,
    (select count(*)::integer as count
       from public.community_comments c
      where c.post_id = p.id and not c.is_deleted) as reply_count,
    public._community_post_share_count(p.id) as share_count,
    (exists (
      select 1
        from public.community_post_likes l2
       where l2.post_id = p.id and l2.user_id = auth.uid()
    )) as liked_by_current_user,
    case
      when now() <= (coalesce(p.last_interaction_at, p.created_at) + '00:01:50'::interval) then 'active'::text
      else 'cold'::text
    end as post_state,
    coalesce(cp.has_crown, false) as has_crown
  from public.community_posts p
  left join public.community_profiles cp on cp.id = p.author_id
  where not p.is_deleted
    and not p.is_hidden
    and now() <= public.community_post_lives_until(p.*)
    and (
      p.group_id is null
      or not (exists (
        select 1
          from public.study_groups ag
         where ag.id = p.group_id and ag.type = 'anonymous'::text
      ))
    );

comment on view public.community_feed is
  'Public Community feed projection. security_invoker=true; preserves existing output contract and privacy filters (deleted/hidden/expired/anonymous-group exclusion).';

revoke all on public.community_feed from anon, authenticated;
grant select on public.community_feed to anon, authenticated, service_role;

commit;
