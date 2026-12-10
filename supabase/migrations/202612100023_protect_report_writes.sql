begin;

-- Reporters supply the issue details. Database defaults and admin functions
-- control status, priority, assignment, escalation and timestamps.
revoke insert, update, delete, truncate on public.reports
from public, anon, authenticated;
grant insert (reporter_id, title, location, category, description, evidence_path)
on public.reports to authenticated;

-- The legacy technician read rule queried reports from inside the Storage
-- policy. Technician records no longer have login accounts.
alter policy "users read permitted report images" on storage.objects
using (
  bucket_id = 'report-images'
  and (
    (storage.foldername(name))[1] = (select auth.uid())::text
    or (select public.current_app_role()) = 'administrator'
  )
);

alter policy "reporters create their own reports" on public.reports
with check (
  (select auth.uid()) = reporter_id
  and (select public.current_app_role()) = 'reporter'
  and (
    evidence_path is null
    or (
      (storage.foldername(evidence_path))[1] = reporter_id::text
      and exists (
        select 1 from storage.objects
        where bucket_id = 'report-images' and name = evidence_path
      )
    )
  )
);

-- Progress history comes from database triggers. Comments use database timestamps.
revoke insert, update, delete, truncate on public.report_events, public.report_comments
from public, anon, authenticated;
grant insert (report_id, author_id, body) on public.report_comments to authenticated;

-- A Google session can exist before the user has an app profile. Require
-- an administrator role explicitly, including when the role lookup is NULL.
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
  if public.current_app_role() is distinct from 'administrator' then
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
  where id = target_report_id
  for update;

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

commit;
