-- Technicians are managed records and do not authenticate with FASHILITTY.
-- Only reporters and administrators exist in public.profiles.

-- Keep this migration safe for projects where migration 011 was applied
-- before legacy technician IDs were recorded.
create table if not exists public.legacy_technician_accounts (
  user_id uuid primary key
);

create table if not exists public.technicians (
  id uuid primary key default gen_random_uuid(),
  staff_id text not null unique,
  full_name text not null check (char_length(trim(full_name)) between 2 and 120),
  phone text not null default '',
  specialty text not null default 'General',
  is_available boolean not null default true,
  active boolean not null default true,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

-- Preserve technicians that are already referenced by reports. Their UUID is
-- retained so existing report assignments continue to point to the same ID.
insert into public.technicians (
  id, staff_id, full_name, specialty, is_available
)
select distinct
  profiles.id,
  profiles.institutional_id,
  profiles.full_name,
  coalesce(technician_details.specialty, 'General'),
  coalesce(technician_details.is_available, true)
from public.profiles
left join public.technician_details
  on technician_details.user_id = profiles.id
where exists (
  select 1 from public.reports
  where reports.assigned_technician_id = profiles.id
) or exists (
  select 1 from public.legacy_technician_accounts
  where legacy_technician_accounts.user_id = profiles.id
)
on conflict (id) do nothing;

alter table public.reports
  drop constraint if exists reports_assigned_technician_id_fkey;
alter table public.reports
  add constraint reports_assigned_technician_id_fkey
  foreign key (assigned_technician_id)
  references public.technicians(id)
  on delete set null;

alter table public.technicians enable row level security;
grant select, insert, update on public.technicians to authenticated;

create policy "administrators manage technicians"
on public.technicians
for all to authenticated
using (public.current_app_role() = 'administrator')
with check (public.current_app_role() = 'administrator');

create policy "reporters read assigned technicians"
on public.technicians
for select to authenticated
using (exists (
  select 1 from public.reports
  where reports.assigned_technician_id = technicians.id
    and reports.reporter_id = (select auth.uid())
));

drop function if exists public.admin_manage_report(
  uuid, text, public.report_priority, uuid, text, text,
  timestamptz, text, boolean, text
);

create or replace function public.admin_manage_report(
  target_report_id uuid,
  new_status text,
  new_priority public.report_priority,
  new_technician_id uuid,
  new_category text,
  new_location text,
  new_due_at timestamptz,
  new_is_escalated boolean,
  change_note text default null
)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  current_status text;
  current_technician_id uuid;
begin
  if public.current_app_role() <> 'administrator' then
    raise exception 'Only administrators can manage reports.';
  end if;

  if new_status not in (
    'submitted', 'under_review', 'in_progress', 'resolved', 'rejected'
  ) then
    raise exception 'Invalid report status.';
  end if;

  select status, assigned_technician_id
  into current_status, current_technician_id
  from public.reports
  where id = target_report_id;

  if not found then raise exception 'Report not found.'; end if;
  if current_status in ('resolved', 'rejected') and
     new_status <> 'under_review' then
    raise exception 'Reopen this closed report before making changes.';
  end if;
  if new_status in ('in_progress', 'resolved') and
     new_technician_id is null then
    raise exception 'Assign a technician before using this status.';
  end if;
  if new_technician_id is not null and not exists (
    select 1 from public.technicians
    where id = new_technician_id and active
  ) then
    raise exception 'The selected technician is inactive or does not exist.';
  end if;
  if new_technician_id is not null and
     new_technician_id is distinct from current_technician_id and
     not exists (
       select 1 from public.technicians
       where id = new_technician_id and active and is_available
     ) then
    raise exception 'The selected technician is unavailable.';
  end if;
  if char_length(trim(new_category)) < 2 or
     char_length(trim(new_location)) < 2 then
    raise exception 'Category and location are required.';
  end if;

  update public.reports
  set status = new_status,
      priority = new_priority,
      assigned_technician_id = new_technician_id,
      category = trim(new_category),
      location = trim(new_location),
      due_at = new_due_at,
      is_escalated = new_is_escalated,
      updated_at = now()
  where id = target_report_id;

  if nullif(trim(change_note), '') is not null then
    insert into public.report_events (
      report_id, status, event_type, note, created_by
    ) values (
      target_report_id, new_status, 'admin_update', trim(change_note),
      (select auth.uid())
    );
  end if;
end;
$$;

revoke all on function public.admin_manage_report(
  uuid, text, public.report_priority, uuid, text, text,
  timestamptz, boolean, text
) from public, anon;
grant execute on function public.admin_manage_report(
  uuid, text, public.report_priority, uuid, text, text,
  timestamptz, boolean, text
) to authenticated;

-- Technicians have no inbox because they have no login. Report changes and
-- comments notify the reporter and administrators only.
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
    'report_number', 'TC-' || new.report_number,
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
    'report_number', 'TC-' || target_report.report_number,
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

drop function if exists public.maintenance_staff_manage_report(
  uuid, text, text, text
);
drop function if exists public.maintenance_staff_set_availability(boolean);
drop trigger if exists sync_technician_details_after_profile_change
on public.profiles;
drop function if exists public.sync_technician_details();
drop table if exists public.technician_details cascade;

-- Disable obsolete technician login accounts after their staff information has
-- been copied. They remain technician records but can no longer authenticate.
update auth.users
set banned_until = 'infinity'
where id in (select user_id from public.legacy_technician_accounts);

update public.institutional_members
set active = false
where claimed_by in (select user_id from public.legacy_technician_accounts);

drop table if exists public.legacy_technician_accounts;
