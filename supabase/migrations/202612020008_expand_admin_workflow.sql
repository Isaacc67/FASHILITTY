drop function if exists public.admin_update_report(
  uuid, public.report_status, public.report_priority, uuid
);

-- The trigger is declared as "UPDATE OF status", so PostgreSQL will not let
-- the status column type change while the trigger exists. Recreate it after
-- both status columns have been converted to text.
drop trigger if exists record_report_event_after_change on public.reports;

alter table public.reports alter column status drop default;
alter table public.reports
  alter column status type text using status::text;
alter table public.reports alter column status set default 'submitted';

alter table public.report_events
  alter column status type text using status::text;

alter table public.reports
  drop constraint if exists reports_status_check;
alter table public.reports
  add constraint reports_status_check check (
    status in (
      'submitted', 'under_review', 'waiting_for_reporter',
      'in_progress', 'resolved', 'rejected'
    )
  );

alter table public.reports
  add column if not exists due_at timestamptz,
  add column if not exists internal_notes text not null default '',
  add column if not exists is_escalated boolean not null default false;

alter table public.report_events
  add column if not exists event_type text not null default 'status_changed';

create or replace function public.record_report_event()
returns trigger language plpgsql security definer set search_path = '' as $$
begin
  if tg_op = 'INSERT' then
    insert into public.report_events (
      report_id, status, event_type, created_by
    ) values (
      new.id, new.status, 'report_created', (select auth.uid())
    );
  elsif old.status is distinct from new.status then
    insert into public.report_events (
      report_id, status, event_type, note, created_by
    ) values (
      new.id,
      new.status,
      'status_changed',
      replace(old.status, '_', ' ') || ' → ' || replace(new.status, '_', ' '),
      (select auth.uid())
    );
  end if;
  return new;
end;
$$;

create trigger record_report_event_after_change
after insert or update of status on public.reports
for each row execute procedure public.record_report_event();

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
    'submitted', 'under_review', 'waiting_for_reporter',
    'in_progress', 'resolved', 'rejected'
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

  if new_status in ('in_progress', 'resolved') and
     new_technician_id is null then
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

revoke all on function public.admin_manage_report(
  uuid, text, public.report_priority, uuid, text, text,
  timestamptz, text, boolean, text
) from public, anon;
grant execute on function public.admin_manage_report(
  uuid, text, public.report_priority, uuid, text, text,
  timestamptz, text, boolean, text
) to authenticated;
