# FASHILITTY Supabase setup

## Apply the database migration

Open the Supabase SQL Editor and run every file in `migrations/` in filename
order. If the first migration was already applied, run only the newer files.

## Add a test institutional member

Replace the example values with an email address you can access, then run:

```sql
insert into public.institutional_members (
  institutional_id,
  full_name,
  email,
  account_type,
  role
) values (
  '2414248',
  'Test Student',
  'your-email@example.com',
  'student',
  'reporter'
);
```

The registration form must use the same institutional ID and email.

## Deploy authentication functions

Install and authenticate the Supabase CLI, then run from the project root:

```shell
supabase functions deploy login-with-id
```

The function uses Supabase's automatically injected publishable and secret
keys. Never add a secret key to the Flutter application.

## Configure email confirmation redirects

In Authentication > URL Configuration, set the Site URL and add an Additional
Redirect URL with this exact value:

```text
my.edu.tarumt.fashilitty://login-callback/
```

Supabase ignores unapproved redirect URLs and falls back to the Site URL, which
is commonly `http://localhost:3000` on a new project.

The same redirect URL is used for signup confirmation and password recovery.

## Enable editable profiles and profile photos

Run `202611280005_add_editable_profiles_and_avatars.sql` in the SQL Editor.
It adds the optional avatar path, permits users to update only their own name
and avatar path, and creates the private `profile-images` Storage bucket with
per-user policies.

## Run Flutter with Supabase

```shell
flutter run --dart-define-from-file=config/supabase.json
```

The app requires this configuration and does not contain production mock users.
