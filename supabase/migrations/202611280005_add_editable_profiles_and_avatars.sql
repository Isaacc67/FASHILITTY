alter table public.profiles
add column if not exists avatar_path text;

revoke update on table public.profiles from authenticated;
grant update (full_name, avatar_path) on table public.profiles to authenticated;

drop policy if exists "users update their own editable profile" on public.profiles;
create policy "users update their own editable profile"
on public.profiles
for update
to authenticated
using ((select auth.uid()) = id)
with check ((select auth.uid()) = id);

insert into storage.buckets (id, name, public, file_size_limit)
values ('profile-images', 'profile-images', false, 5242880)
on conflict (id) do update
set public = excluded.public,
    file_size_limit = excluded.file_size_limit;

drop policy if exists "users read their own profile image" on storage.objects;
create policy "users read their own profile image"
on storage.objects
for select
to authenticated
using (
  bucket_id = 'profile-images'
  and (storage.foldername(name))[1] = (select auth.uid())::text
);

drop policy if exists "users upload their own profile image" on storage.objects;
create policy "users upload their own profile image"
on storage.objects
for insert
to authenticated
with check (
  bucket_id = 'profile-images'
  and (storage.foldername(name))[1] = (select auth.uid())::text
);

drop policy if exists "users replace their own profile image" on storage.objects;
create policy "users replace their own profile image"
on storage.objects
for update
to authenticated
using (
  bucket_id = 'profile-images'
  and (storage.foldername(name))[1] = (select auth.uid())::text
)
with check (
  bucket_id = 'profile-images'
  and (storage.foldername(name))[1] = (select auth.uid())::text
);

drop policy if exists "users delete their own profile image" on storage.objects;
create policy "users delete their own profile image"
on storage.objects
for delete
to authenticated
using (
  bucket_id = 'profile-images'
  and (storage.foldername(name))[1] = (select auth.uid())::text
);
