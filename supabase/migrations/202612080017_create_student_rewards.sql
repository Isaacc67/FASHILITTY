-- Reporter-only rewards. Points are written by database triggers so clients
-- cannot award themselves points or repeat the same reward for one report.

create table if not exists public.reward_profiles (
  user_id uuid primary key references public.profiles(id) on delete cascade,
  total_points integer not null default 0 check (total_points >= 0),
  equipped_frame text not null default 'none' check (
    equipped_frame in ('none', 'helper', 'contributor', 'champion', 'hero')
  ),
  updated_at timestamptz not null default now()
);

create table if not exists public.point_transactions (
  id bigint generated always as identity primary key,
  user_id uuid not null references public.profiles(id) on delete cascade,
  report_id uuid not null references public.reports(id),
  event_type text not null check (
    event_type in (
      'report_submitted', 'photo_evidence', 'detailed_report',
      'report_accepted', 'helpful_comment', 'report_resolved'
    )
  ),
  points integer not null check (points > 0),
  metadata jsonb not null default '{}'::jsonb,
  created_at timestamptz not null default now(),
  unique (user_id, report_id, event_type)
);

create index if not exists point_transactions_user_created_idx
on public.point_transactions (user_id, created_at desc);

create table if not exists public.achievement_definitions (
  id text primary key,
  target integer not null check (target > 0)
);

insert into public.achievement_definitions (id, target) values
  ('first_step', 1),
  ('campus_helper', 5),
  ('active_contributor', 10),
  ('campus_champion', 25),
  ('problem_solver', 5),
  ('clear_reporter', 5),
  ('helpful_communicator', 5),
  ('campus_explorer', 3),
  ('all_round_helper', 4),
  ('consistent_contributor', 3)
on conflict (id) do update set target = excluded.target;

create table if not exists public.user_achievements (
  user_id uuid not null references public.profiles(id) on delete cascade,
  achievement_id text not null references public.achievement_definitions(id),
  unlocked_at timestamptz not null default now(),
  primary key (user_id, achievement_id)
);

insert into public.reward_profiles (user_id)
select id from public.profiles where role = 'reporter'
on conflict (user_id) do nothing;

alter table public.reward_profiles enable row level security;
alter table public.point_transactions enable row level security;
alter table public.achievement_definitions enable row level security;
alter table public.user_achievements enable row level security;

revoke insert, update, delete on public.reward_profiles from anon, authenticated;
revoke insert, update, delete on public.point_transactions from anon, authenticated;
revoke insert, update, delete on public.achievement_definitions from anon, authenticated;
revoke insert, update, delete on public.user_achievements from anon, authenticated;
grant select on public.reward_profiles to authenticated;
grant select on public.point_transactions to authenticated;
grant select on public.achievement_definitions to authenticated;
grant select on public.user_achievements to authenticated;

create policy "reporters read their reward profile"
on public.reward_profiles for select to authenticated
using (user_id = (select auth.uid()));

create policy "reporters read their point ledger"
on public.point_transactions for select to authenticated
using (user_id = (select auth.uid()));

create policy "signed in users read achievement definitions"
on public.achievement_definitions for select to authenticated
using (true);

create policy "reporters read their achievements"
on public.user_achievements for select to authenticated
using (user_id = (select auth.uid()));

create or replace function public.create_reward_profile()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  if new.role = 'reporter' then
    insert into public.reward_profiles (user_id)
    values (new.id)
    on conflict (user_id) do nothing;
  end if;
  return new;
end;
$$;

drop trigger if exists create_reward_profile_after_profile_write
on public.profiles;
create trigger create_reward_profile_after_profile_write
after insert or update of role on public.profiles
for each row execute procedure public.create_reward_profile();

create or replace function public.refresh_reward_achievements(target_user uuid)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  accepted_count integer;
  resolved_count integer;
  photo_count integer;
  comment_count integer;
  location_count integer;
  category_count integer;
  month_count integer;
begin
  select count(*) into accepted_count
  from public.point_transactions
  where user_id = target_user and event_type = 'report_accepted';

  select count(*) into resolved_count
  from public.point_transactions
  where user_id = target_user and event_type = 'report_resolved';

  select count(*) into photo_count
  from public.point_transactions
  where user_id = target_user and event_type = 'photo_evidence';

  select count(*) into comment_count
  from public.point_transactions
  where user_id = target_user and event_type = 'helpful_comment';

  select count(distinct split_part(metadata->>'location', ' ·', 1))
  into location_count
  from public.point_transactions
  where user_id = target_user
    and event_type = 'report_accepted'
    and nullif(metadata->>'location', '') is not null;

  select count(distinct metadata->>'category') into category_count
  from public.point_transactions
  where user_id = target_user
    and event_type = 'report_accepted'
    and nullif(metadata->>'category', '') is not null;

  select count(distinct date_trunc('month', created_at)) into month_count
  from public.point_transactions
  where user_id = target_user and event_type = 'report_accepted';

  insert into public.user_achievements (user_id, achievement_id)
  select target_user, achievement_id
  from (values
    ('first_step', accepted_count >= 1),
    ('campus_helper', accepted_count >= 5),
    ('active_contributor', accepted_count >= 10),
    ('campus_champion', accepted_count >= 25),
    ('problem_solver', resolved_count >= 5),
    ('clear_reporter', photo_count >= 5),
    ('helpful_communicator', comment_count >= 5),
    ('campus_explorer', location_count >= 3),
    ('all_round_helper', category_count >= 4),
    ('consistent_contributor', month_count >= 3)
  ) as progress(achievement_id, earned)
  where earned
  on conflict (user_id, achievement_id) do nothing;
end;
$$;

create or replace function public.award_report_points(
  target_user uuid,
  target_report uuid,
  reward_event text,
  reward_points integer,
  reward_metadata jsonb default '{}'::jsonb
)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  daily_points integer;
  inserted_id bigint;
begin
  if not exists (
    select 1 from public.profiles
    where id = target_user and role = 'reporter'
  ) then
    return;
  end if;

  if reward_event in (
    'report_submitted', 'photo_evidence', 'detailed_report', 'helpful_comment'
  ) then
    select coalesce(sum(points), 0) into daily_points
    from public.point_transactions
    where user_id = target_user
      and event_type in (
        'report_submitted', 'photo_evidence', 'detailed_report',
        'helpful_comment'
      )
      and created_at >= date_trunc('day', now());
    if daily_points + reward_points > 150 then return; end if;
  end if;

  insert into public.point_transactions (
    user_id, report_id, event_type, points, metadata
  ) values (
    target_user, target_report, reward_event, reward_points, reward_metadata
  )
  on conflict (user_id, report_id, event_type) do nothing
  returning id into inserted_id;

  if inserted_id is null then return; end if;

  insert into public.reward_profiles (user_id, total_points, updated_at)
  values (target_user, reward_points, now())
  on conflict (user_id) do update
  set total_points = public.reward_profiles.total_points + reward_points,
      updated_at = now();

  perform public.refresh_reward_achievements(target_user);
end;
$$;

revoke all on function public.award_report_points(
  uuid, uuid, text, integer, jsonb
) from public, anon, authenticated;
revoke all on function public.refresh_reward_achievements(uuid)
from public, anon, authenticated;

create or replace function public.reward_report_submission()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare
  details jsonb;
begin
  details := jsonb_build_object(
    'report_number', 'TC-' || new.report_number,
    'location', new.location,
    'category', new.category
  );
  perform public.award_report_points(
    new.reporter_id, new.id, 'report_submitted', 10, details
  );
  if new.evidence_path is not null then
    perform public.award_report_points(
      new.reporter_id, new.id, 'photo_evidence', 10, details
    );
  end if;
  if char_length(trim(new.description)) >= 80 then
    perform public.award_report_points(
      new.reporter_id, new.id, 'detailed_report', 10, details
    );
  end if;
  return new;
end;
$$;

drop trigger if exists reward_report_after_insert on public.reports;
create trigger reward_report_after_insert
after insert on public.reports
for each row execute procedure public.reward_report_submission();

create or replace function public.reward_report_status_change()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare
  details jsonb;
begin
  details := jsonb_build_object(
    'report_number', 'TC-' || new.report_number,
    'location', new.location,
    'category', new.category
  );
  if old.status in ('submitted', 'rejected') and new.status in (
    'under_review', 'in_progress', 'resolved'
  ) then
    perform public.award_report_points(
      new.reporter_id, new.id, 'report_accepted', 20, details
    );
  end if;
  if old.status is distinct from 'resolved' and new.status = 'resolved' then
    perform public.award_report_points(
      new.reporter_id, new.id, 'report_resolved', 30, details
    );
  end if;
  return new;
end;
$$;

drop trigger if exists reward_report_after_status_change on public.reports;
create trigger reward_report_after_status_change
after update of status on public.reports
for each row execute procedure public.reward_report_status_change();

create or replace function public.reward_reporter_comment()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare
  target_report public.reports%rowtype;
begin
  select * into target_report from public.reports where id = new.report_id;
  if new.author_id = target_report.reporter_id then
    perform public.award_report_points(
      target_report.reporter_id,
      target_report.id,
      'helpful_comment',
      10,
      jsonb_build_object(
        'report_number', 'TC-' || target_report.report_number,
        'location', target_report.location,
        'category', target_report.category
      )
    );
  end if;
  return new;
end;
$$;

drop trigger if exists reward_reporter_comment_after_insert
on public.report_comments;
create trigger reward_reporter_comment_after_insert
after insert on public.report_comments
for each row execute procedure public.reward_reporter_comment();

-- Give existing reports the same one-time rewards as reports created after
-- this migration. The unique ledger constraint keeps this backfill safe.
insert into public.point_transactions (
  user_id, report_id, event_type, points, metadata, created_at
)
select
  reports.reporter_id,
  reports.id,
  'report_submitted',
  10,
  jsonb_build_object(
    'report_number', 'TC-' || reports.report_number,
    'location', reports.location,
    'category', reports.category
  ),
  reports.created_at
from public.reports
on conflict (user_id, report_id, event_type) do nothing;

insert into public.point_transactions (
  user_id, report_id, event_type, points, metadata, created_at
)
select
  reports.reporter_id,
  reports.id,
  'photo_evidence',
  10,
  jsonb_build_object(
    'report_number', 'TC-' || reports.report_number,
    'location', reports.location,
    'category', reports.category
  ),
  reports.created_at
from public.reports
where reports.evidence_path is not null
on conflict (user_id, report_id, event_type) do nothing;

insert into public.point_transactions (
  user_id, report_id, event_type, points, metadata, created_at
)
select
  reports.reporter_id,
  reports.id,
  'detailed_report',
  10,
  jsonb_build_object(
    'report_number', 'TC-' || reports.report_number,
    'location', reports.location,
    'category', reports.category
  ),
  reports.created_at
from public.reports
where char_length(trim(reports.description)) >= 80
on conflict (user_id, report_id, event_type) do nothing;

insert into public.point_transactions (
  user_id, report_id, event_type, points, metadata, created_at
)
select
  reports.reporter_id,
  reports.id,
  'report_accepted',
  20,
  jsonb_build_object(
    'report_number', 'TC-' || reports.report_number,
    'location', reports.location,
    'category', reports.category
  ),
  reports.updated_at
from public.reports
where reports.status in ('under_review', 'in_progress', 'resolved')
on conflict (user_id, report_id, event_type) do nothing;

insert into public.point_transactions (
  user_id, report_id, event_type, points, metadata, created_at
)
select
  reports.reporter_id,
  reports.id,
  'report_resolved',
  30,
  jsonb_build_object(
    'report_number', 'TC-' || reports.report_number,
    'location', reports.location,
    'category', reports.category
  ),
  reports.updated_at
from public.reports
where reports.status = 'resolved'
on conflict (user_id, report_id, event_type) do nothing;

insert into public.point_transactions (
  user_id, report_id, event_type, points, metadata, created_at
)
select distinct on (reports.reporter_id, reports.id)
  reports.reporter_id,
  reports.id,
  'helpful_comment',
  10,
  jsonb_build_object(
    'report_number', 'TC-' || reports.report_number,
    'location', reports.location,
    'category', reports.category
  ),
  report_comments.created_at
from public.reports
join public.report_comments
  on report_comments.report_id = reports.id
  and report_comments.author_id = reports.reporter_id
order by reports.reporter_id, reports.id, report_comments.created_at
on conflict (user_id, report_id, event_type) do nothing;

update public.reward_profiles
set total_points = totals.points,
    updated_at = now()
from (
  select user_id, sum(points)::integer as points
  from public.point_transactions
  group by user_id
) as totals
where reward_profiles.user_id = totals.user_id;

do $$
declare
  reward_user uuid;
begin
  for reward_user in select user_id from public.reward_profiles loop
    perform public.refresh_reward_achievements(reward_user);
  end loop;
end;
$$;

create or replace function public.equip_reward_frame(new_frame text)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  required_points integer;
  current_points integer;
begin
  required_points := case new_frame
    when 'none' then 0
    when 'helper' then 200
    when 'contributor' then 600
    when 'champion' then 1500
    when 'hero' then 3000
    else null
  end;
  if required_points is null then raise exception 'Unknown profile frame.'; end if;

  select total_points into current_points
  from public.reward_profiles where user_id = (select auth.uid());
  if current_points is null then raise exception 'Rewards profile not found.'; end if;
  if current_points < required_points then raise exception 'This frame is still locked.'; end if;

  update public.reward_profiles
  set equipped_frame = new_frame, updated_at = now()
  where user_id = (select auth.uid());
end;
$$;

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

revoke all on function public.equip_reward_frame(text) from public, anon;
grant execute on function public.equip_reward_frame(text) to authenticated;
revoke all on function public.get_monthly_rewards_leaderboard()
from public, anon;
grant execute on function public.get_monthly_rewards_leaderboard()
to authenticated;
