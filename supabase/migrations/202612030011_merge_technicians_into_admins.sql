-- FASHILITTY has two application roles: reporter and administrator.
-- Maintenance work is an administrator capability, not a separate user type.

drop trigger if exists sync_technician_details_after_profile_change
on public.profiles;

create table if not exists public.legacy_technician_accounts (
  user_id uuid primary key
);

insert into public.legacy_technician_accounts (user_id)
select id from public.profiles where role = 'technician'
on conflict (user_id) do nothing;

update public.institutional_members
set role = 'administrator'
where role = 'technician';

update public.profiles
set role = 'administrator'
where role = 'technician';

alter table public.institutional_members
  drop constraint if exists institutional_members_two_roles_check;
alter table public.institutional_members
  add constraint institutional_members_two_roles_check
  check (role in ('reporter', 'administrator'));

alter table public.profiles
  drop constraint if exists profiles_two_roles_check;
alter table public.profiles
  add constraint profiles_two_roles_check
  check (role in ('reporter', 'administrator'));

create or replace function public.sync_technician_details()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  if new.role = 'administrator' then
    insert into public.technician_details (user_id)
    values (new.id)
    on conflict (user_id) do nothing;
  else
    delete from public.technician_details where user_id = new.id;
  end if;
  return new;
end;
$$;

create trigger sync_technician_details_after_profile_change
after insert or update of role on public.profiles
for each row execute procedure public.sync_technician_details();

insert into public.technician_details (user_id)
select id from public.profiles where role = 'administrator'
on conflict (user_id) do nothing;

create or replace function public.admin_manage_report(
  target_report_id uuid,
  new_status text,
  new_priority public.report_priority,
  new_technician_id uuid,
  new_category text,
  new_location text,
  new_due_at timestamptz,
  new_internal_notes text,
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
    'submitted', 'under_review', 'waiting_for_reporter', 'acknowledged',
    'in_progress', 'blocked', 'waiting_for_parts', 'waiting_for_access',
    'resolved', 'rejected'
  ) then
    raise exception 'Invalid report status.';
  end if;

  select status, assigned_technician_id
  into current_status, current_technician_id
  from public.reports
  where id = target_report_id;

  if not found then
    raise exception 'Report not found.';
  end if;

  if current_status in ('resolved', 'rejected') and
     new_status <> 'under_review' then
    raise exception 'Reopen this closed report before making changes.';
  end if;

  if new_status in (
    'acknowledged', 'in_progress', 'blocked', 'waiting_for_parts',
    'waiting_for_access', 'resolved'
  ) and new_technician_id is null then
    raise exception 'Assign maintenance staff before using this status.';
  end if;

  if new_technician_id is not null and not exists (
    select 1 from public.profiles
    where id = new_technician_id and role = 'administrator'
  ) then
    raise exception 'The selected account is not an administrator.';
  end if;

  if new_technician_id is not null and
     new_technician_id is distinct from current_technician_id and
     not exists (
       select 1 from public.technician_details
       where user_id = new_technician_id and is_available
     ) then
    raise exception 'The selected staff member is unavailable.';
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
      internal_notes = trim(coalesce(new_internal_notes, '')),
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

create or replace function public.maintenance_staff_manage_report(
  target_report_id uuid,
  new_status text,
  new_internal_notes text,
  update_note text default ''
)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  current_status text;
  assigned_id uuid;
begin
  if public.current_app_role() <> 'administrator' then
    raise exception 'Only administrators can update maintenance work.';
  end if;

  select status, assigned_technician_id
  into current_status, assigned_id
  from public.reports
  where id = target_report_id;

  if not found then
    raise exception 'Report not found.';
  end if;
  if assigned_id is distinct from (select auth.uid()) then
    raise exception 'This task is not assigned to you.';
  end if;
  if current_status in ('resolved', 'rejected') then
    raise exception 'Closed reports cannot be changed from My Tasks.';
  end if;
  if new_status not in (
    current_status, 'acknowledged', 'in_progress', 'blocked',
    'waiting_for_parts', 'waiting_for_access', 'resolved'
  ) then
    raise exception 'Invalid maintenance status.';
  end if;
  if new_status = 'resolved' and nullif(trim(update_note), '') is null then
    raise exception 'A completion summary is required.';
  end if;
  if new_status in ('blocked', 'waiting_for_parts', 'waiting_for_access') and
     nullif(trim(update_note), '') is null then
    raise exception 'Explain what is preventing the work from continuing.';
  end if;

  update public.reports
  set status = new_status,
      internal_notes = trim(coalesce(new_internal_notes, '')),
      updated_at = now()
  where id = target_report_id;

  if new_status is distinct from current_status or
     nullif(trim(update_note), '') is not null then
    insert into public.report_events (
      report_id, status, event_type, note, created_by
    ) values (
      target_report_id, new_status, 'maintenance_update',
      nullif(trim(update_note), ''), (select auth.uid())
    );
  end if;
end;
$$;

revoke all on function public.maintenance_staff_manage_report(
  uuid, text, text, text
) from public, anon;
grant execute on function public.maintenance_staff_manage_report(
  uuid, text, text, text
) to authenticated;

drop function if exists public.technician_manage_report(
  uuid, text, text, text
);

create or replace function public.maintenance_staff_set_availability(
  new_is_available boolean
)
returns void
language plpgsql
security definer
set search_path = ''
as $$
begin
  if public.current_app_role() <> 'administrator' then
    raise exception 'Only administrators can update their availability.';
  end if;
  update public.technician_details
  set is_available = new_is_available,
      updated_at = now()
  where user_id = (select auth.uid());
end;
$$;

revoke all on function public.maintenance_staff_set_availability(boolean)
from public, anon;
grant execute on function public.maintenance_staff_set_availability(boolean)
to authenticated;

drop function if exists public.technician_set_availability(boolean);

-- Treat status changes made by the assigned administrator as maintenance
-- updates, while other administrator changes remain management updates.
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
  is_assigned_worker boolean;
begin
  select full_name into actor_name
  from public.profiles
  where id = actor_id;

  is_assigned_worker := actor_id is not null and
    actor_id = new.assigned_technician_id;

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

  if new.assigned_technician_id is distinct from old.assigned_technician_id then
    if new.assigned_technician_id is not null and
       new.assigned_technician_id is distinct from actor_id then
      insert into public.app_notifications (
        recipient_id, report_id, notification_type, data
      ) values (
        new.assigned_technician_id, new.id, 'report_assigned', payload
      );
    end if;
    if old.assigned_technician_id is not null and
       old.assigned_technician_id is distinct from actor_id then
      insert into public.app_notifications (
        recipient_id, report_id, notification_type, data
      ) values (
        old.assigned_technician_id, new.id, 'assignment_removed', payload
      );
    end if;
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
        when is_assigned_worker then 'technician_update'
        else 'report_updated'
      end,
      payload
    );
  end if;

  if is_assigned_worker and new.status is distinct from old.status then
    for admin_profile in
      select id from public.profiles where role = 'administrator'
    loop
      if admin_profile.id is distinct from actor_id then
        insert into public.app_notifications (
          recipient_id, report_id, notification_type, data
        ) values (
          admin_profile.id, new.id, 'technician_update', payload
        );
      end if;
    end loop;
  elsif new.is_escalated and not old.is_escalated then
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
