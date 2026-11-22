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
