# FASHILITTY test dataset

These files are for manual testing in a Supabase project through migration `023`.
The fixture creates 6 login accounts, 4 managed technicians and 64 reports.
The displayed identities and issues are fictional demo data.

## Keep an existing dataset

If you loaded the original dataset, run `polish-existing-demo.sql` in the SQL
Editor to replace the fixture labels and refresh the related inbox text. The
script keeps the existing logins, report numbers, comments, strikes and reward
balances. You do not need to clear or reseed the database for this update.

Run `expand-existing-demo-locations.sql` to spread the existing demo reports
across classroom blocks H, D, K, M and C, lecture halls DK1–DK8, and the three
sports facilities. The script updates only fixtures still at their original
location. A new run of `seed-reports.sql` already uses the expanded locations.

## Clear the old reports

Before clearing every report, save the photo paths below if you also want to
remove the uploaded files. The query reads the list without changing anything.

```sql
select distinct evidence_path
from public.reports
where evidence_path is not null
order by evidence_path;
```

In the SQL Editor, paste `clear-reports.sql` and change
`select false as clear_all_reports` to `select true as clear_all_reports` to clear
all existing reports. This clears their comments, activity, report notifications,
strikes and related points. It recalculates badges and equipped frames for the
affected users and preserves accounts, technicians and the report number sequence.
Remove any saved evidence paths through **Storage → report-images** in the
Dashboard. [Supabase Storage deletion](https://supabase.com/docs/guides/storage/management/delete-objects).

## Load the accounts and reports

1. From the project root in the **Terminal** tab, run the command below. Use a
   Supabase `sb_secret_` key for the same project as `config/supabase.json`.
   Paste the key, press Enter, then enter a test password with at least 12
   characters and press Enter. The prompts display dots as you type.

   ```zsh
   node supabase/testing/create-users.mjs
   ```

   The helper creates confirmed Auth users with reserved `example.com`
   addresses and does not send emails. Keep the same password if you retry
   after a partial run. Existing QA accounts keep their passwords. [Supabase Auth Admin account creation](https://supabase.com/docs/reference/javascript/auth-admin-createuser).

2. In the same project's SQL Editor, run `seed-reports.sql`. It assigns the
   fixture admin its staff ID, registers the technicians and creates the report
   history, inbox and rewards through the database workflow.

| Sign-in ID | Account | What to check |
| --- | --- | --- |
| `QAADMIN1` | Nur Aisyah Rahman | Dashboard totals, filters, search, pagination, assignments and review decisions |
| `9900002` | Tan Jia En | Empty states, first submission, photos, drafts and locked rewards |
| `9900003` | Muhammad Haziq Azman | 12 reports, every status, comments, reopen history and inbox |
| `9900004` | Craemy Seng Gui Nea | 46 resolved cases, leaderboard, Hero frame and nine unlocked badges |
| `9900005` | Priya Suresh | Three active strikes, suspension notice and blocked submissions |
| `9900006` | Goh Jun Wei | One pending appeal, one upheld strike and one overturned strike |

All six start with the password entered above. If you leave these accounts in
the app and share a reporter login, change the demo admin's password first. The four technician
entries `QATECH01`–`QATECH04` cover available, unavailable and inactive records.

### Restore only the leaderboard collector

If the old collector's Auth account was deleted, run

```bash
node supabase/testing/create-users.mjs --collector
```

Then paste `seed-reports.sql` into the SQL Editor and change
`select false as collector_only` to `select true as collector_only`.
This recreates the 46 resolved cases, points, achievements and Hero frame for
`creamy@example.com`. The report numbers and timestamps are newly generated.

## Test in the app

- **Reports and admin.** Search for `Projector loses signal` to find an escalated
  in-progress report with an overdue date and comments. `Duplicate report about a blocked sink`
  was rejected without a strike. `Door closer still slams` was resolved and reopened. Filter by status, category, priority,
  technician and escalation. Find an unassigned report and verify that moving
  it to In Progress requires a technician. Try assigning the unavailable or
  inactive technician. Load another page as admin and as `9900003`.
- **Inbox and access.** Open a New Comment notification to see the comment
  text, then open its report. Check that the unread badge decreases and that
  another reporter's reports and inbox entries are inaccessible. Goh Jun Wei's
  washbasin, adapter and exposed-wire reports exercise pending, upheld and overturned review states.
- **Rewards.** As `9900004`, open the leaderboard and equip a different frame.
  As `9900002`, check that it is locked and submit a report to see the first
  points appear. To earn the remaining photo badge, use the app to submit five
  separate reports with real photo evidence on one account. Check the photo on
  the card and detail screen as both reporter and admin.
- **Device and authentication flows.** Upload a profile picture from the camera
  and gallery, change appearance and language, and reopen the app to check that
  preferences persist. Save a draft and check cached history while offline. Use
  an email inbox you control and a Google test account for registration, email
  confirmation, reset links and Google sign-in. The seeded accounts are already
  confirmed and have no mailboxes.

If you decide to remove the demo data later, run `clear-reports.sql` with `false` to remove the
QA accounts' reports, including reports submitted manually from those accounts.
You can then reseed or remove the six QA accounts and four QA technicians from
the Dashboard when they are no longer needed. Remove uploaded QA evidence and
avatars through Storage before removing the QA accounts.
