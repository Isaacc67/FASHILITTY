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

## Enable reports and evidence photos

Run `202612020006_create_reports.sql` in the SQL Editor. It creates the
reports, progress events, row-level access policies, and the private
`report-images` Storage bucket used by the create-report form.

Run `202612020007_add_admin_report_controls.sql` after that migration. It adds
the secure administrator update function and report comments used by the admin
report detail screen.

Run `202612020008_expand_admin_workflow.sql` last. It adds due dates, internal
notes, escalation, request-information and rejection statuses, plus richer
activity-history records for administrator actions.

Run `202612030009_add_technician_workflow.sql` after it. This adds the secure
technician job workflow, technician availability updates, and the acknowledged,
blocked, waiting-for-parts, and waiting-for-access report statuses.

Run `202612030010_create_role_inbox.sql` after it. It creates each user's private
inbox, read/unread controls, and automatic notifications for report submissions,
assignments, status changes, escalations, maintenance updates, and comments.

Run `202612030011_merge_technicians_into_admins.sql` after it. This converts
existing technician accounts to administrators temporarily and enforces the
two-role account model.

Run `202612040012_make_technicians_managed_records.sql` after it. It creates the
standalone technician directory managed by administrators, keeps existing
report assignments, disables obsolete technician login accounts, and removes
the technician task and inbox functions. Technicians no longer authenticate;
the only signed-in roles are reporter and administrator.

Run `202612040013_remove_technician_account_remnants.sql` after it. It removes
the obsolete private-notes column and technician-account notification types,
then installs the final administrator report-management function.

Run `202612040014_simplify_report_statuses.sql` after it. It converts legacy
maintenance-only statuses into the five reporter/admin workflow states and
restricts future updates to those states.

Run `202612040015_remove_mark_all_notifications_read.sql` after it. It removes the
unused bulk-read inbox function so notifications are acknowledged individually.

Run `202612080016_include_comment_in_notifications.sql` last. New-comment
notifications will then include the actual submitted comment in inbox details.

Run `202612080017_create_student_rewards.sql` last. It creates the protected
student point ledger, automatic report rewards, achievements, selectable
profile frames and the monthly leaderboard. Existing eligible reports
are credited once when the migration runs.

Run `202612080018_always_show_rewards_leaderboard.sql` after it if migration
017 was already applied. It removes the old opt-in setting and adds profile
photos and equipped frames to leaderboard results.

Run `202612090019_add_reporting_strikes.sql` after rewards setup. It adds
private reporting strikes, review requests, Inbox notices, and server-side
enforcement of temporary submission pauses.

Run `202612090020_paginate_reports.sql` next. It adds server-side report
filtering, pagination, and dashboard totals.

## Run Flutter with Supabase

```shell
flutter run --dart-define-from-file=config/supabase.json
```

The app requires this configuration and does not contain production mock users.
