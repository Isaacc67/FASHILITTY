begin;

create function public.normalize_full_name()
returns trigger language plpgsql set search_path = ''
as $$
begin
  new.full_name := upper(btrim(new.full_name));
  return new;
end;
$$;

create trigger normalize_profile_full_name
before insert or update of full_name on public.profiles
for each row execute function public.normalize_full_name();

create trigger normalize_technician_full_name
before insert or update of full_name on public.technicians
for each row execute function public.normalize_full_name();

update public.profiles set full_name = upper(btrim(full_name))
where full_name is distinct from upper(btrim(full_name));
update public.technicians set full_name = upper(btrim(full_name))
where full_name is distinct from upper(btrim(full_name));

create or replace function public.handle_new_user()
returns trigger
language plpgsql security definer set search_path = ''
as $$
declare
  student_id text := btrim(new.raw_user_meta_data ->> 'institutional_id');
  student_name text := btrim(new.raw_user_meta_data ->> 'full_name');
begin
  -- GoTrue sets the provider in protected app metadata, not signup metadata.
  if new.raw_app_meta_data ->> 'provider' = 'google' then
    return new;
  end if;

  if student_id is null or student_id !~ '^[0-9]{7}$' then
    raise exception 'Student ID must contain exactly 7 numbers.';
  end if;
  if student_name is null or student_name = '' then
    raise exception 'Enter your full name.';
  end if;

  insert into public.profiles (
    id, institutional_id, full_name, email, account_type, role
  ) values (
    new.id, student_id, student_name, new.email, 'student', 'reporter'
  );
  return new;
end;
$$;

create function public.complete_google_profile(student_id text, student_name text)
returns void language plpgsql security definer set search_path = ''
as $$
declare
  account_id uuid := auth.uid();
  account_email text;
begin
  select u.email into account_email
  from auth.users u
  where u.id = account_id and u.email_confirmed_at is not null
    and exists (
      select 1 from auth.identities i where i.user_id = u.id and i.provider = 'google'
    );
  if account_email is null then
    raise exception 'Sign in with Google to complete your profile.';
  end if;

  if student_id is null or btrim(student_id) !~ '^[0-9]{7}$' then
    raise exception 'Student ID must contain exactly 7 numbers.';
  end if;
  if student_name is null or btrim(student_name) = '' then
    raise exception 'Enter your full name.';
  end if;

  insert into public.profiles (
    id, institutional_id, full_name, email, account_type, role
  ) values (
    account_id, btrim(student_id), student_name, account_email, 'student', 'reporter'
  ) on conflict do nothing;

  if not exists (select 1 from public.profiles where id = account_id) then
    if exists (select 1 from public.profiles where institutional_id = btrim(student_id)) then
      raise exception 'An account has already been registered with this ID.';
    end if;
    raise exception 'Supabase could not create the account.';
  end if;
end;
$$;

revoke all on function public.complete_google_profile(text, text) from public, anon;
grant execute on function public.complete_google_profile(text, text) to authenticated;

commit;
