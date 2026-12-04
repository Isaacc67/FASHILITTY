alter table public.reports
  drop constraint if exists reports_status_check;
alter table public.reports
  add constraint reports_status_check check (
    status in (
      'submitted', 'under_review', 'waiting_for_reporter', 'acknowledged',
      'in_progress', 'blocked', 'waiting_for_parts', 'waiting_for_access',
      'resolved', 'rejected'
    )
  );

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
    raise exception 'Assign a technician before using this status.';
  end if;

  if new_technician_id is not null and not exists (
    select 1 from public.profiles
    where id = new_technician_id and role = 'technician'
  ) then
    raise exception 'The selected account is not a technician.';
  end if;

  if new_technician_id is not null and
     new_technician_id is distinct from current_technician_id and
     not exists (
       select 1 from public.technician_details
       where user_id = new_technician_id and is_available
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

create or replace function public.technician_manage_report(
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
  if public.current_app_role() <> 'technician' then
    raise exception 'Only technicians can use this action.';
  end if;

  select status, assigned_technician_id
  into current_status, assigned_id
  from public.reports
  where id = target_report_id;

  if not found then
    raise exception 'Report not found.';
  end if;
  if assigned_id is distinct from (select auth.uid()) then
    raise exception 'This report is not assigned to you.';
  end if;
  if current_status in ('resolved', 'rejected') then
    raise exception 'Closed reports cannot be changed by technicians.';
  end if;
  if new_status not in (
    current_status, 'acknowledged', 'in_progress', 'blocked',
    'waiting_for_parts', 'waiting_for_access', 'resolved'
  ) then
    raise exception 'Invalid technician status.';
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
      target_report_id, new_status, 'technician_update',
      nullif(trim(update_note), ''), (select auth.uid())
    );
  end if;
end;
$$;

revoke all on function public.technician_manage_report(
  uuid, text, text, text
) from public, anon;
grant execute on function public.technician_manage_report(
  uuid, text, text, text
) to authenticated;

create or replace function public.technician_set_availability(
  new_is_available boolean
)
returns void
language plpgsql
security definer
set search_path = ''
as $$
begin
  if public.current_app_role() <> 'technician' then
    raise exception 'Only technicians can update their availability.';
  end if;
  update public.technician_details
  set is_available = new_is_available
  where user_id = (select auth.uid());
end;
$$;

revoke all on function public.technician_set_availability(boolean)
from public, anon;
grant execute on function public.technician_set_availability(boolean)
to authenticated;
