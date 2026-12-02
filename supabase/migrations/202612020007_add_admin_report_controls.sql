create or replace function public.admin_update_report(
  target_report_id uuid,
  new_status public.report_status,
  new_priority public.report_priority,
  new_technician_id uuid default null
)
returns void
language plpgsql
security definer
set search_path = ''
as $$
begin
  if public.current_app_role() <> 'administrator' then
    raise exception 'Only administrators can manage reports.';
  end if;

  if new_technician_id is not null and not exists (
    select 1 from public.profiles
    where id = new_technician_id and role = 'technician'
  ) then
    raise exception 'The selected account is not a technician.';
  end if;

  update public.reports
  set status = new_status,
      priority = new_priority,
      assigned_technician_id = new_technician_id,
      updated_at = now()
  where id = target_report_id;

  if not found then
    raise exception 'Report not found.';
  end if;
end;
$$;

revoke all on function public.admin_update_report(
  uuid, public.report_status, public.report_priority, uuid
) from public, anon;
grant execute on function public.admin_update_report(
  uuid, public.report_status, public.report_priority, uuid
) to authenticated;

create table if not exists public.report_comments (
  id bigint generated always as identity primary key,
  report_id uuid not null references public.reports(id) on delete cascade,
  author_id uuid not null,
  body text not null check (char_length(trim(body)) between 1 and 1000),
  created_at timestamptz not null default now(),
  constraint report_comments_author_id_fkey
    foreign key (author_id) references public.profiles(id) on delete cascade
);

alter table public.report_comments enable row level security;
grant select, insert on public.report_comments to authenticated;

create policy "users read comments for visible reports"
on public.report_comments
for select to authenticated
using (exists (
  select 1 from public.reports where reports.id = report_comments.report_id
));

create policy "users comment on visible reports"
on public.report_comments
for insert to authenticated
with check (
  author_id = (select auth.uid())
  and exists (
    select 1 from public.reports where reports.id = report_comments.report_id
  )
);
