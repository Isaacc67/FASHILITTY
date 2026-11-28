create extension if not exists citext with schema extensions;

create type public.account_type as enum ('student', 'staff');
create type public.app_role as enum ('reporter', 'technician', 'administrator');

create table public.institutional_members (
  institutional_id text primary key,
  full_name text not null,
  email extensions.citext not null unique,
  account_type public.account_type not null,
  role public.app_role not null default 'reporter',
  active boolean not null default true,
  claimed_by uuid unique references auth.users(id) on delete set null,
  created_at timestamptz not null default now(),
  constraint institutional_members_id_format_check check (
    (account_type = 'student' and institutional_id ~ '^[0-9]{7}$')
    or
    (account_type = 'staff' and institutional_id ~ '^[A-Z][A-Z0-9]{5,}$')
  )
);

create table public.profiles (
  id uuid primary key references auth.users(id) on delete cascade,
  institutional_id text not null unique references public.institutional_members(institutional_id),
  full_name text not null,
  email extensions.citext not null unique,
  account_type public.account_type not null,
  role public.app_role not null,
  created_at timestamptz not null default now(),
  constraint profiles_id_format_check check (
    (account_type = 'student' and institutional_id ~ '^[0-9]{7}$')
    or
    (account_type = 'staff' and institutional_id ~ '^[A-Z][A-Z0-9]{5,}$')
  )
);

alter table public.institutional_members enable row level security;
alter table public.profiles enable row level security;

revoke all on table public.institutional_members from anon, authenticated;
revoke all on table public.profiles from anon, authenticated;
grant select on table public.profiles to authenticated;

create policy "users read their own profile"
on public.profiles
for select
to authenticated
using ((select auth.uid()) = id);

create or replace function public.handle_new_user()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare
  member public.institutional_members%rowtype;
  requested_id text;
begin
  requested_id := upper(trim(new.raw_user_meta_data ->> 'institutional_id'));

  select *
  into member
  from public.institutional_members
  where institutional_id = requested_id
    and email = new.email
    and active
    and claimed_by is null
  for update;

  if not found then
    raise exception 'The ID and email do not match an available institutional record.';
  end if;

  insert into public.profiles (
    id,
    institutional_id,
    full_name,
    email,
    account_type,
    role
  ) values (
    new.id,
    member.institutional_id,
    member.full_name,
    member.email,
    member.account_type,
    member.role
  );

  update public.institutional_members
  set claimed_by = new.id
  where institutional_id = member.institutional_id;

  return new;
end;
$$;

revoke all on function public.handle_new_user() from public, anon, authenticated;

create trigger on_auth_user_created
after insert on auth.users
for each row execute procedure public.handle_new_user();

create index profiles_role_idx on public.profiles(role);
