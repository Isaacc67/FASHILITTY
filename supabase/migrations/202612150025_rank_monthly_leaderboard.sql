begin;

create function public.monthly_reward_positions()
returns table (user_id uuid, rank bigint, points bigint)
language sql
stable
set search_path = ''
as $$
  with totals as (
    select p.id, sum(t.points) as points, max(t.created_at) as reached_at
    from public.reward_profiles r
    join public.profiles p on p.id = r.user_id
    join public.point_transactions t on t.user_id = p.id
      and t.created_at >= date_trunc('month', now())
    where p.role = 'reporter'
    group by p.id
  )
  select id, row_number() over (order by points desc, reached_at, id), points
  from totals;
$$;

revoke all on function public.monthly_reward_positions() from public, anon, authenticated;

create or replace function public.get_monthly_rewards_leaderboard()
returns table (
  rank bigint,
  display_name text,
  points bigint,
  is_current_user boolean,
  avatar_path text,
  frame_id text
)
language sql
security definer
set search_path = ''
as $$
  select
    standings.rank,
    case
      when p.id = (select auth.uid()) then 'You'
      when position(' ' in trim(p.full_name)) = 0 then trim(p.full_name)
      else split_part(trim(p.full_name), ' ', 1) || ' ' ||
        left(regexp_replace(trim(p.full_name), '^.*\s', ''), 1) || '.'
    end,
    standings.points,
    p.id = (select auth.uid()),
    p.avatar_path,
    r.equipped_frame
  from public.monthly_reward_positions() standings
  join public.profiles p on p.id = standings.user_id
  join public.reward_profiles r on r.user_id = p.id
  where standings.rank <= 10 or p.id = (select auth.uid())
  order by standings.rank;
$$;

create or replace function public.is_monthly_leaderboard_profile(target_user text)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select exists (
    select 1 from public.monthly_reward_positions() standings
    where standings.user_id::text = target_user and standings.rank <= 10
  );
$$;

commit;
