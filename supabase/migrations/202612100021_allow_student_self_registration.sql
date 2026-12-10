begin;

-- Keep existing profiles and their IDs. Only the roster foreign key goes away.
alter table public.profiles
  drop constraint profiles_institutional_id_fkey;

create or replace function public.handle_new_user()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare
  student_id text := btrim(new.raw_user_meta_data ->> 'institutional_id');
  student_name text := btrim(new.raw_user_meta_data ->> 'full_name');
begin
  if student_id is null or student_id !~ '^[0-9]{7}$' then
    raise exception 'Student ID must contain exactly 7 numbers.';
  end if;

  if student_name is null or student_name = '' then
    raise exception 'Enter your full name.';
  end if;

  -- Public signup metadata never decides the account type or privileges.
  insert into public.profiles (
    id, institutional_id, full_name, email, account_type, role
  ) values (
    new.id, student_id, student_name, new.email, 'student', 'reporter'
  );
  return new;
end;
$$;

-- Keep the existing RPC signature so older builds can still sign up.
-- The unique profiles constraint remains authoritative for concurrent signups.
create or replace function public.registration_status(
  requested_id text,
  requested_email text
)
returns text
language sql
stable
security definer
set search_path = ''
as $$
  select case
    when requested_id is null or btrim(requested_id) !~ '^[0-9]{7}$'
      then 'invalid_id'
    when exists (
      select 1 from public.profiles
      where institutional_id = btrim(requested_id)
    ) then 'duplicate'
    else 'available'
  end
$$;

drop table public.institutional_members;

commit;
