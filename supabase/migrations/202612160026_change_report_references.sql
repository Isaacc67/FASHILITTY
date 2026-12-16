begin;

create function public.format_report_reference(report_number bigint)
returns text language sql immutable strict set search_path = ''
as $$
  select 'FASH-' || lpad(report_number::text,
    greatest(6, length(report_number::text)), '0')
$$;

revoke all on function public.format_report_reference(bigint) from public, anon;
grant execute on function public.format_report_reference(bigint) to authenticated;

create or replace function public.notify_report_change()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare
  actor_id uuid := (select auth.uid());
  actor_name text;
  payload jsonb;
  admin_profile record;
begin
  select full_name into actor_name from public.profiles where id = actor_id;
  payload := jsonb_build_object(
    'report_number', public.format_report_reference(new.report_number),
    'report_title', new.title,
    'status', new.status,
    'actor_name', coalesce(actor_name, 'FASHILITTY')
  );

  if tg_op = 'INSERT' then
    for admin_profile in
      select id from public.profiles where role = 'administrator'
    loop
      if admin_profile.id is distinct from actor_id then
        insert into public.app_notifications (
          recipient_id, report_id, notification_type, data
        ) values (admin_profile.id, new.id, 'new_report', payload);
      end if;
    end loop;
    return new;
  end if;

  if new.reporter_id is distinct from actor_id and (
    new.status is distinct from old.status or
    new.priority is distinct from old.priority or
    new.assigned_technician_id is distinct from old.assigned_technician_id or
    new.due_at is distinct from old.due_at or
    new.is_escalated is distinct from old.is_escalated
  ) then
    insert into public.app_notifications (
      recipient_id, report_id, notification_type, data
    ) values (
      new.reporter_id,
      new.id,
      case
        when new.is_escalated and not old.is_escalated
          then 'report_escalated'
        else 'report_updated'
      end,
      payload
    );
  end if;

  if new.is_escalated and not old.is_escalated then
    for admin_profile in
      select id from public.profiles where role = 'administrator'
    loop
      if admin_profile.id is distinct from actor_id then
        insert into public.app_notifications (
          recipient_id, report_id, notification_type, data
        ) values (
          admin_profile.id, new.id, 'report_escalated', payload
        );
      end if;
    end loop;
  end if;
  return new;
end;
$$;

create or replace function public.notify_report_comment()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare
  target_report public.reports%rowtype;
  author_name text;
  payload jsonb;
  admin_profile record;
begin
  select * into target_report from public.reports where id = new.report_id;
  select full_name into author_name
  from public.profiles where id = new.author_id;
  payload := jsonb_build_object(
    'report_number', public.format_report_reference(target_report.report_number),
    'report_title', target_report.title,
    'status', target_report.status,
    'actor_name', coalesce(author_name, 'FASHILITTY user'),
    'comment_body', new.body
  );

  if target_report.reporter_id is distinct from new.author_id then
    insert into public.app_notifications (
      recipient_id, report_id, notification_type, data
    ) values (
      target_report.reporter_id, new.report_id, 'new_comment', payload
    );
  end if;

  for admin_profile in
    select id from public.profiles where role = 'administrator'
  loop
    if admin_profile.id is distinct from new.author_id then
      insert into public.app_notifications (
        recipient_id, report_id, notification_type, data
      ) values (
        admin_profile.id, new.report_id, 'new_comment', payload
      );
    end if;
  end loop;
  return new;
end;
$$;

create or replace function public.reporting_notice(
  target_user uuid, target_report uuid, notice_type text,
  notice_reason text, notice_deadline timestamptz
)
returns void language sql security definer set search_path = ''
as $$
  insert into public.app_notifications (recipient_id, report_id, notification_type, data)
  select target_user, id, notice_type, jsonb_build_object(
    'report_number', public.format_report_reference(report_number), 'report_title', title,
    'moderation_reason', notice_reason, 'moderation_deadline', notice_deadline
  )
  from public.reports where id = target_report
$$;

create or replace function public.get_reporting_status(target_report uuid default null)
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
      'report_id', s.report_id, 'report_number', public.format_report_reference(r.report_number),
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
    'report_number', public.format_report_reference(new.report_number),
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
    'report_number', public.format_report_reference(new.report_number),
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
        'report_number', public.format_report_reference(target_report.report_number),
        'location', target_report.location,
        'category', target_report.category
      )
    );
  end if;
  return new;
end;
$$;

create or replace function public.list_report_page(
  status_filter text, priority_filter text, category_filter text,
  technician_filter text, escalated_only boolean, search_term text,
  before_number bigint
)
returns setof public.reports
language sql stable security invoker set search_path = ''
as $$
  select r.*
  from public.reports r
  where (before_number is null or r.report_number < before_number)
    and (r.reporter_id = (select auth.uid()) or
      (select public.current_app_role()) = 'administrator')
    and (status_filter is null or
      case when status_filter = 'open' then r.status not in ('resolved', 'rejected')
        else r.status = status_filter end)
    and (priority_filter is null or r.priority::text = priority_filter)
    and (category_filter is null or r.category = category_filter)
    and (technician_filter is null or
      case when technician_filter = 'unassigned' then r.assigned_technician_id is null
        else r.assigned_technician_id::text = technician_filter end)
    and (not escalated_only or r.is_escalated)
    and (search_term = '' or
      strpos(lower(r.title), lower(search_term)) > 0 or
      strpos(lower(r.location), lower(search_term)) > 0 or
      strpos(lower(public.format_report_reference(r.report_number)), lower(search_term)) > 0 or
      strpos(lower('TC-' || r.report_number), lower(search_term)) > 0)
  order by r.report_number desc
  limit 21
$$;

-- Update saved references, including points that an appeal can restore.
update public.app_notifications n
set data = jsonb_set(n.data, '{report_number}',
  to_jsonb(public.format_report_reference(r.report_number)))
from public.reports r
where n.report_id = r.id
  and n.data->>'report_number' like 'TC-%';

update public.point_transactions p
set metadata = jsonb_set(p.metadata, '{report_number}',
  to_jsonb(public.format_report_reference(r.report_number)))
from public.reports r
where p.report_id = r.id
  and p.metadata->>'report_number' like 'TC-%';

update public.withheld_report_points p
set metadata = jsonb_set(p.metadata, '{report_number}',
  to_jsonb(public.format_report_reference(r.report_number)))
from public.reports r
where p.report_id = r.id
  and p.metadata->>'report_number' like 'TC-%';

commit;
