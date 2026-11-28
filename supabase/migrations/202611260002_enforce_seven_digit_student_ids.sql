alter table public.institutional_members
drop constraint if exists institutional_members_institutional_id_check;

alter table public.institutional_members
drop constraint if exists institutional_members_id_format_check;

alter table public.institutional_members
add constraint institutional_members_id_format_check check (
  (account_type = 'student' and institutional_id ~ '^[0-9]{7}$')
  or
  (account_type = 'staff' and institutional_id ~ '^[A-Z][A-Z0-9]{5,}$')
);

alter table public.profiles
drop constraint if exists profiles_id_format_check;

alter table public.profiles
add constraint profiles_id_format_check check (
  (account_type = 'student' and institutional_id ~ '^[0-9]{7}$')
  or
  (account_type = 'staff' and institutional_id ~ '^[A-Z][A-Z0-9]{5,}$')
);
