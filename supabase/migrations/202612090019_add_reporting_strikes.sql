begin;

alter table public.reports add column strike_issued boolean not null default false;

create table public.report_strikes (
  report_id uuid primary key references public.reports(id) on delete cascade,
  reporter_id uuid not null references public.profiles(id) on delete cascade,
  issued_by uuid references public.profiles(id) on delete set null,
  reason text not null,
  issued_at timestamptz not null default now(),
  expires_at timestamptz not null default (now() + interval '90 days'),
  suspended_until timestamptz,
  suspension_end_notified boolean not null default false,
  appeal_reason text,
  appeal_at timestamptz,
  reviewed_at timestamptz,
  reviewed_by uuid references public.profiles(id) on delete set null,
  review_reason text,
  overturned_at timestamptz
);
create index report_strikes_reporter_idx on public.report_strikes (reporter_id, issued_at);
alter table public.report_strikes enable row level security;
revoke all on public.report_strikes from public, anon, authenticated;

-- Keep the original ledger rows and timestamps so a successful review can
-- restore exactly the same points without minting new monthly points.
create table public.withheld_report_points (like public.point_transactions including constraints);
alter table public.withheld_report_points
  add primary key (id),
  add foreign key (report_id) references public.report_strikes(report_id) on delete cascade;
alter table public.withheld_report_points enable row level security;
revoke all on public.withheld_report_points from public, anon, authenticated;

alter table public.app_notifications
  drop constraint app_notifications_notification_type_check,
  add constraint app_notifications_notification_type_check check (
    notification_type in (
      'new_report', 'report_updated', 'new_comment', 'report_escalated',
      'strike_issued', 'strike_final_warning', 'strike_overturned',
      'strike_reviewed', 'strike_appealed',
      'suspension_started', 'suspension_ended'
    )
  );

create function public.reporting_suspension_end(target_user uuid)
returns timestamptz language sql stable security definer set search_path = ''
as $$
  select max(anchor.suspended_until)
  from public.report_strikes anchor
  where anchor.reporter_id = target_user
    and not anchor.suspension_end_notified
    and anchor.suspended_until > statement_timestamp()
    and 3 <= (
      select count(*) from public.report_strikes strike
      where strike.reporter_id = target_user
        and strike.overturned_at is null
        and strike.expires_at > anchor.issued_at
    )
$$;

create function public.reporting_notice(
  target_user uuid, target_report uuid, notice_type text,
  notice_reason text, notice_deadline timestamptz
)
returns void language sql security definer set search_path = ''
as $$
  insert into public.app_notifications (recipient_id, report_id, notification_type, data)
  select target_user, id, notice_type, jsonb_build_object(
    'report_number', 'TC-' || report_number, 'report_title', title,
    'moderation_reason', notice_reason, 'moderation_deadline', notice_deadline
  )
  from public.reports where id = target_report
$$;

-- Expiry is automatic. Deliver the end notice on the next status/inbox refresh.
create function public.sync_reporting_notices()
returns void language sql security definer set search_path = ''
as $$
  with ended as (
    update public.report_strikes
    set suspension_end_notified = true
    where reporter_id = (select auth.uid())
      and suspended_until <= statement_timestamp()
      and not suspension_end_notified
    returning reporter_id, report_id, suspended_until
  )
  select public.reporting_notice(reporter_id, report_id, 'suspension_ended', null,
    suspended_until)
  from ended
  where public.reporting_suspension_end(reporter_id) is null
$$;

create function public.get_reporting_status(target_report uuid default null)
returns jsonb language plpgsql security definer set search_path = ''
as $$
declare
  target_user uuid := auth.uid();
  result jsonb;
begin
  if target_report is not null then
    if public.current_app_role() is distinct from 'administrator' then
      raise exception 'Only administrators can view another reporter’s status.';
    end if;
    select reporter_id into target_user from public.reports where id = target_report;
  elsif target_user is null then
    raise exception 'Sign in to view reporting status.';
  else
    perform public.sync_reporting_notices();
  end if;

  select jsonb_build_object(
    'active_count', count(*) filter (
      where s.overturned_at is null and s.expires_at > statement_timestamp()
    ),
    'suspended_until', public.reporting_suspension_end(target_user),
    'strikes', coalesce(jsonb_agg(jsonb_build_object(
      'report_id', s.report_id, 'report_number', 'TC-' || r.report_number,
      'reason', s.reason, 'expires_at', s.expires_at,
      'appeal_reason', s.appeal_reason, 'reviewed_at', s.reviewed_at,
      'review_reason', s.review_reason, 'overturned_at', s.overturned_at
    ) order by s.issued_at desc) filter (
      where (target_report is null and (
        s.expires_at > statement_timestamp() or
        (s.appeal_at is not null and s.reviewed_at is null)
      )) or s.report_id = target_report
    ), '[]'::jsonb)
  ) into result
  from public.report_strikes s join public.reports r on r.id = s.report_id
  where s.reporter_id = target_user;
  return result;
end;
$$;

create function public.guard_report_submission_and_strike()
returns trigger language plpgsql security definer set search_path = ''
as $$
declare
  suspended_until timestamptz;
begin
  if tg_op = 'INSERT' then
    perform pg_advisory_xact_lock(hashtextextended(new.reporter_id::text, 19));
    suspended_until := public.reporting_suspension_end(new.reporter_id);
    if suspended_until is not null then
      raise exception using message = 'reporting_suspended',
        detail = to_jsonb(suspended_until) #>> '{}';
    end if;
    new.strike_issued := false;
  elsif new.strike_issued and new.status <> 'rejected' then
    raise exception 'Overturn the strike before reopening this report.';
  end if;
  return new;
end;
$$;
create trigger guard_report_submission_and_strike
before insert or update on public.reports
for each row execute function public.guard_report_submission_and_strike();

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
  earned_ids text[];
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

  select array(select achievement_id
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
  where earned) into earned_ids;

  delete from public.user_achievements
  where user_id = target_user and not (achievement_id = any(earned_ids));

  insert into public.user_achievements (user_id, achievement_id)
  select target_user, unnest(earned_ids)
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
  perform pg_advisory_xact_lock(hashtextextended(target_user::text, 19));
  if exists (
    select 1 from public.report_strikes
    where report_id = target_report and overturned_at is null
  ) then
    return;
  end if;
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

create function public.admin_moderate_report(
  target_report uuid, action text, decision_reason text
)
returns void language plpgsql security definer set search_path = ''
as $$
declare
  actor uuid := auth.uid();
  report public.reports%rowtype;
  strike public.report_strikes%rowtype;
  deadline timestamptz;
  prior_deadline timestamptz;
  clean_reason text := trim(decision_reason);
  total integer;
  active_strikes integer;
  issued_time timestamptz;
begin
  if public.current_app_role() is distinct from 'administrator' then
    raise exception 'Only administrators can moderate reports.';
  end if;
  if clean_reason is null or char_length(clean_reason) not between 1 and 500 then
    raise exception 'Enter a reason of 1 to 500 characters.';
  end if;
  select * into strict report from public.reports where id = target_report for no key update;
  perform pg_advisory_xact_lock(hashtextextended(report.reporter_id::text, 19));
  select * into strike from public.report_strikes where report_id = target_report;
  prior_deadline := public.reporting_suspension_end(report.reporter_id);

  if action = 'issue' then
    if strike.report_id is not null then
      raise exception 'This report has already had a strike decision.';
    end if;
    issued_time := clock_timestamp();
    insert into public.report_strikes (report_id, reporter_id, issued_by, reason, issued_at, expires_at)
    values (target_report, report.reporter_id, actor, clean_reason,
      issued_time, issued_time + interval '90 days')
    returning * into strike;
    select count(*) into active_strikes from public.report_strikes
    where reporter_id = report.reporter_id and overturned_at is null
      and expires_at > issued_time;
    if prior_deadline is null and active_strikes >= 3 then
      deadline := issued_time + interval '7 days';
      update public.report_strikes set suspended_until = deadline where report_id = target_report;
      perform public.reporting_notice(report.reporter_id, target_report,
        'suspension_started', clean_reason, deadline);
    end if;
    update public.reports set status = 'rejected', strike_issued = true,
      is_escalated = false, updated_at = now() where id = target_report;
    with moved as (
      delete from public.point_transactions where report_id = target_report
      returning *
    )
    insert into public.withheld_report_points select * from moved;
    perform public.reporting_notice(report.reporter_id, target_report,
      case when active_strikes = 2 then 'strike_final_warning' else 'strike_issued' end,
      clean_reason, strike.expires_at);
  elsif action in ('overturn', 'uphold') then
    if strike.report_id is null or strike.overturned_at is not null then
      raise exception 'There is no strike to review.';
    end if;
    if action = 'uphold' and (strike.appeal_at is null or strike.reviewed_at is not null) then
      raise exception 'There is no pending review request.';
    end if;
    update public.report_strikes set reviewed_at = now(), reviewed_by = actor,
      review_reason = clean_reason,
      overturned_at = case when action = 'overturn' then now() end
    where report_id = target_report;
    if action = 'overturn' then
      update public.reports set strike_issued = false, updated_at = now()
      where id = target_report;
      with moved as (
        delete from public.withheld_report_points where report_id = target_report
        returning *
      )
      insert into public.point_transactions overriding system value select * from moved;
      perform public.reporting_notice(report.reporter_id, target_report,
        'strike_overturned', clean_reason, null);
      if prior_deadline is not null and public.reporting_suspension_end(report.reporter_id) is null then
        update public.report_strikes set suspension_end_notified = true
        where reporter_id = report.reporter_id and suspended_until > statement_timestamp();
        perform public.reporting_notice(report.reporter_id, target_report,
          'suspension_ended', clean_reason, null);
      end if;
    else
      perform public.reporting_notice(report.reporter_id, target_report,
        'strike_reviewed', clean_reason, strike.expires_at);
    end if;
  else
    raise exception 'Unknown moderation action.';
  end if;

  if action in ('issue', 'overturn') then
    select coalesce(sum(points), 0) into total
    from public.point_transactions where user_id = report.reporter_id;
    update public.reward_profiles set total_points = total, updated_at = now(),
      equipped_frame = case when total < case equipped_frame
        when 'helper' then 200 when 'contributor' then 600
        when 'champion' then 1500 when 'hero' then 3000 else 0 end
        then 'none' else equipped_frame end
    where user_id = report.reporter_id;
    perform public.refresh_reward_achievements(report.reporter_id);
  end if;
  insert into public.report_events (report_id, status, event_type, note, created_by)
  select id, status, 'admin_update', case action
    when 'issue' then 'Strike issued: ' when 'overturn' then 'Strike overturned: '
    else 'Strike upheld: ' end || clean_reason, actor
  from public.reports where id = target_report;
end;
$$;

create function public.request_strike_review(target_report uuid, explanation text)
returns void language plpgsql security definer set search_path = ''
as $$
declare
  clean_reason text := trim(explanation);
begin
  if clean_reason is null or char_length(clean_reason) not between 1 and 500 then
    raise exception 'Enter a reason of 1 to 500 characters.';
  end if;
  update public.report_strikes set appeal_at = now(), appeal_reason = clean_reason
  where report_id = target_report and reporter_id = auth.uid()
    and appeal_at is null and reviewed_at is null and overturned_at is null
    and expires_at > statement_timestamp();
  if not found then raise exception 'This strike is no longer eligible for review.'; end if;
  perform public.reporting_notice(id, target_report, 'strike_appealed', null, null)
  from public.profiles where role = 'administrator';
end;
$$;

revoke all on function public.reporting_suspension_end(uuid),
  public.reporting_notice(uuid, uuid, text, text, timestamptz),
  public.guard_report_submission_and_strike(),
  public.award_report_points(uuid, uuid, text, integer, jsonb)
  from public, anon, authenticated;
revoke all on function public.sync_reporting_notices(), public.get_reporting_status(uuid),
  public.admin_moderate_report(uuid, text, text), public.request_strike_review(uuid, text)
  from public, anon, authenticated;
grant execute on function public.sync_reporting_notices(), public.get_reporting_status(uuid),
  public.admin_moderate_report(uuid, text, text), public.request_strike_review(uuid, text)
  to authenticated;

commit;
