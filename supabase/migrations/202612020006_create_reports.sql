do $$ begin
  create type public.report_status as enum (
    'submitted', 'under_review', 'in_progress', 'resolved'
  );
exception when duplicate_object then null;
end $$;

do $$ begin
  create type public.report_priority as enum (
    'unassessed', 'low', 'medium', 'high'
  );
exception when duplicate_object then null;
end $$;

create table if not exists public.reports (
  id uuid primary key default gen_random_uuid(),
  report_number bigint generated always as identity (start with 1001) unique,
  reporter_id uuid not null references public.profiles(id) on delete cascade,
  title text not null check (char_length(trim(title)) between 3 and 120),
  location text not null check (char_length(trim(location)) between 2 and 120),
  category text not null check (char_length(trim(category)) between 2 and 60),
  description text not null check (char_length(trim(description)) between 5 and 2000),
  status public.report_status not null default 'submitted',
  priority public.report_priority not null default 'unassessed',
  assigned_technician_id uuid,
  evidence_path text,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  constraint reports_assigned_technician_id_fkey
    foreign key (assigned_technician_id) references public.profiles(id) on delete set null
);

create table if not exists public.report_events (
  id bigint generated always as identity primary key,
  report_id uuid not null references public.reports(id) on delete cascade,
  status public.report_status not null,
  note text,
  created_by uuid references public.profiles(id) on delete set null,
  created_at timestamptz not null default now()
);

alter table public.reports enable row level security;
alter table public.report_events enable row level security;
grant select, insert on public.reports to authenticated;
grant select, insert on public.report_events to authenticated;

create policy "reporters create their own reports" on public.reports
for insert to authenticated
with check ((select auth.uid()) = reporter_id);

create policy "reporters read their own reports" on public.reports
for select to authenticated
using ((select auth.uid()) = reporter_id);

create policy "administrators read all reports" on public.reports
for select to authenticated
using (public.current_app_role() = 'administrator');

create policy "technicians read assigned reports" on public.reports
for select to authenticated
using ((select auth.uid()) = assigned_technician_id);

create policy "users read visible report events" on public.report_events
for select to authenticated
using (exists (
  select 1 from public.reports where reports.id = report_events.report_id
));

create or replace function public.record_report_event()
returns trigger language plpgsql security definer set search_path = '' as $$
begin
  if tg_op = 'INSERT' then
    insert into public.report_events (report_id, status, created_by)
    values (new.id, new.status, (select auth.uid()));
  elsif old.status is distinct from new.status then
    insert into public.report_events (report_id, status, created_by)
    values (new.id, new.status, (select auth.uid()));
  end if;
  return new;
end;
$$;

drop trigger if exists record_report_event_after_change on public.reports;
create trigger record_report_event_after_change
after insert or update of status on public.reports
for each row execute procedure public.record_report_event();

insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values (
  'report-images', 'report-images', false, 5242880,
  array['image/jpeg', 'image/png', 'image/webp']
)
on conflict (id) do update set
  public = excluded.public,
  file_size_limit = excluded.file_size_limit,
  allowed_mime_types = excluded.allowed_mime_types;

create policy "reporters upload their report images" on storage.objects
for insert to authenticated
with check (
  bucket_id = 'report-images'
  and (storage.foldername(name))[1] = (select auth.uid())::text
);

create policy "reporters delete their unused report images" on storage.objects
for delete to authenticated
using (
  bucket_id = 'report-images'
  and (storage.foldername(name))[1] = (select auth.uid())::text
);

create policy "users read permitted report images" on storage.objects
for select to authenticated
using (
  bucket_id = 'report-images'
  and (
    (storage.foldername(name))[1] = (select auth.uid())::text
    or public.current_app_role() = 'administrator'
    or exists (
      select 1 from public.reports
      where reports.evidence_path = name
        and reports.assigned_technician_id = (select auth.uid())
    )
  )
);

create policy "reporters read assigned technician profiles" on public.profiles
for select to authenticated
using (
  role = 'technician'
  and exists (
    select 1 from public.reports
    where reports.reporter_id = (select auth.uid())
      and reports.assigned_technician_id = profiles.id
  )
);

create policy "reporters read assigned technician details"
on public.technician_details
for select to authenticated
using (
  exists (
    select 1 from public.reports
    where reports.reporter_id = (select auth.uid())
      and reports.assigned_technician_id = technician_details.user_id
  )
);
