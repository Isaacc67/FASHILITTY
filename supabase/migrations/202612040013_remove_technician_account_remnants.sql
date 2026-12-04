-- Finalize the two-account-role model. Technicians are managed directory
-- records, so they do not have private notes or account-specific inbox events.

delete from public.app_notifications
where notification_type in (
  'report_assigned', 'assignment_removed', 'technician_update'
);

alter table public.app_notifications
  drop constraint if exists app_notifications_notification_type_check;
alter table public.app_notifications
  add constraint app_notifications_notification_type_check
  check (notification_type in (
    'new_report', 'report_updated', 'new_comment', 'report_escalated'
  ));

drop function if exists public.admin_manage_report(
  uuid, text, public.report_priority, uuid, text, text,
  timestamptz, text, boolean, text
);
drop function if exists public.admin_manage_report(
  uuid, text, public.report_priority, uuid, text, text,
  timestamptz, boolean, text
);

alter table public.reports drop column if exists internal_notes;

create function public.admin_manage_report(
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
