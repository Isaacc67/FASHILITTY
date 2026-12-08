-- Leaderboard participation is automatic. Show the top monthly student
-- contributors with their selected frame and profile image.

drop function if exists public.set_leaderboard_participation(boolean);

alter table public.reward_profiles
drop column if exists leaderboard_opt_in;

drop function if exists public.get_monthly_rewards_leaderboard();
create function public.get_monthly_rewards_leaderboard()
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
  with totals as (
    select
      profiles.id,
      profiles.full_name,
      profiles.avatar_path,
      reward_profiles.equipped_frame,
      coalesce(sum(point_transactions.points), 0)::bigint as month_points
    from public.reward_profiles
    join public.profiles on profiles.id = reward_profiles.user_id
    left join public.point_transactions
      on point_transactions.user_id = reward_profiles.user_id
      and point_transactions.created_at >= date_trunc('month', now())
    where profiles.role = 'reporter'
    group by profiles.id, profiles.full_name, profiles.avatar_path,
      reward_profiles.equipped_frame
  ), ranked as (
    select
      id,
      full_name,
      avatar_path,
      equipped_frame,
      month_points,
      dense_rank() over (order by month_points desc) as position
    from totals
    where month_points > 0
  )
  select
    position,
    case
      when id = (select auth.uid()) then 'You'
      when position(' ' in trim(full_name)) = 0 then trim(full_name)
      else split_part(trim(full_name), ' ', 1) || ' ' ||
        left(regexp_replace(trim(full_name), '^.*\s', ''), 1) || '.'
    end as display_name,
    month_points as points,
    id = (select auth.uid()) as is_current_user,
    avatar_path,
    equipped_frame as frame_id
  from ranked
  where position <= 10 or id = (select auth.uid())
  order by position, display_name;
$$;

revoke all on function public.get_monthly_rewards_leaderboard()
from public, anon;
grant execute on function public.get_monthly_rewards_leaderboard()
to authenticated;

create or replace function public.is_monthly_leaderboard_profile(
  target_user text
)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  with totals as (
    select
      profiles.id,
      coalesce(sum(point_transactions.points), 0)::bigint as month_points
    from public.reward_profiles
    join public.profiles on profiles.id = reward_profiles.user_id
    left join public.point_transactions
      on point_transactions.user_id = reward_profiles.user_id
      and point_transactions.created_at >= date_trunc('month', now())
    where profiles.role = 'reporter'
    group by profiles.id
  ), ranked as (
    select
      id,
      dense_rank() over (order by month_points desc) as position
    from totals
    where month_points > 0
  )
  select exists (
    select 1 from ranked
    where id::text = target_user and position <= 10
  );
$$;

revoke all on function public.is_monthly_leaderboard_profile(text)
from public, anon;
grant execute on function public.is_monthly_leaderboard_profile(text)
to authenticated;

drop policy if exists "users read leaderboard profile images"
on storage.objects;
create policy "users read leaderboard profile images"
on storage.objects
for select
to authenticated
using (
  bucket_id = 'profile-images'
  and public.is_monthly_leaderboard_profile(
    (storage.foldername(name))[1]
  )
);
