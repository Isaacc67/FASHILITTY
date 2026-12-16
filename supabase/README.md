# FASHILITTY Supabase setup

## Database migrations

- **New project.** In the Supabase SQL Editor, run every file in `migrations/`
  once in filename order, from `202611260001` through `202612160026`.
- **Existing project.** Start with the first migration you have not applied and
  continue in order.

The full sequence sets up accounts, reports, the technician directory, inboxes,
rewards, strikes, and the private `profile-images` and `report-images` Storage
buckets. Historical migrations are part of the upgrade path. The current
schema has two account roles, reporter and administrator. Technicians are
directory entries managed by administrators.

Migration `202612100021` removes the old institutional roster while preserving
existing Auth accounts, profiles, and roles. Migration `202612100022` adds
first-time Google profile setup and normalizes names to uppercase. Migration
`202612100023` restricts report submissions to fields populated by the app,
checks that photo evidence was uploaded under the reporter's own folder, and
requires a completed administrator profile for report management.
Migration `202612120024` restores missing comment previews when the original
comment can be matched uniquely.
Migration `202612160026` formats report references as `FASH-001001`, updates
saved notification and rewards references, and lets search match either prefix.

## Student ID sign-in

Install and authenticate the Supabase CLI, then deploy the function to the
project you are configuring. Replace `<project-ref>` with its project reference.

```shell
supabase functions deploy login-with-id --project-ref <project-ref>
```

Use only the project URL and publishable key in the Flutter configuration.
The function uses server-side keys injected by Supabase.

## Email confirmation and password recovery

In **Authentication → URL Configuration**, add this exact URL under the
allowed redirect URLs. Keep email confirmation enabled.

```text
my.edu.tarumt.fashilitty://login-callback/
```

Register a reporter in the app using a full name, a unique seven-digit student
ID, and an email address you can access. Confirm the email, then sign in with
the ID and password. The student ID is provided by the reporter. Email
confirmation verifies access to the email address.

To provision an administrator, a project owner can update the verified
account's `public.profiles.role` to `administrator` in the SQL Editor.
Existing staff ID logins continue to work.

## Google sign-in

Create a Google OAuth **Web application** client. Use the callback URL shown
in Supabase's Google provider settings as the authorized Google redirect URI.
Enter the Google client ID and secret in those Supabase settings and enable
the provider. Add your demo Google account to the consent screen test users
if the Google app is in testing mode. Keep the mobile redirect URL above on
the Supabase allowlist. [Supabase Google sign-in setup](https://supabase.com/docs/guides/auth/social-sign-in/auth-google).

First-time Google users choose a student ID after authentication. They can
continue signing in with Google or set a password through the password reset
flow to use student ID sign-in.

## Verify the deployed project

On Android, use confirmed reporter and administrator accounts to check your
demo flows. Sign in with a student ID, submit a report with a photo, then open
the report as an administrator and change its status. As the reporter, open
the status notification and confirm the report shows the updated status and
photo. Also check that email confirmation, password reset, and Google sign-in
return to the installed app.
