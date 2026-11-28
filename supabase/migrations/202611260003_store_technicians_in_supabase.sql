create table public.technician_details (
  user_id uuid primary key references public.profiles(id) on delete cascade,
  specialty text not null default 'General',
  is_available boolean not null default true,
  updated_at timestamptz not null default now()
);

alter table public.technician_details enable row level security;

revoke all on table public.technician_details from anon, authenticated;
grant select, update on table public.technician_details to authenticated;

create or replace function public.current_app_role()
returns public.app_role
language sql
stable
security definer
set search_path = ''
as $$
  select role from public.profiles where id = (select auth.uid());
$$;

revoke all on function public.current_app_role() from public, anon;
grant execute on function public.current_app_role() to authenticated;

create policy "administrators read user profiles"
on public.profiles
for select
to authenticated
using (public.current_app_role() = 'administrator');

create policy "administrators read technician details"
on public.technician_details
for select
to authenticated
using (public.current_app_role() = 'administrator');

create policy "technicians read their own details"
on public.technician_details
for select
to authenticated
using ((select auth.uid()) = user_id);

create policy "administrators update technician details"
on public.technician_details
for update
to authenticated
using (public.current_app_role() = 'administrator')
with check (public.current_app_role() = 'administrator');

create or replace function public.sync_technician_details()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  if new.role = 'technician' then
    insert into public.technician_details (user_id)
    values (new.id)
    on conflict (user_id) do nothing;
  else
    delete from public.technician_details where user_id = new.id;
  end if;
  return new;
end;
$$;

revoke all on function public.sync_technician_details() from public, anon, authenticated;

create trigger sync_technician_details_after_profile_change
after insert or update of role on public.profiles
for each row execute procedure public.sync_technician_details();

insert into public.technician_details (user_id)
select id from public.profiles where role = 'technician'
on conflict (user_id) do nothing;
