# FASHILITTY

FASHILITTY is a Flutter mobile application for reporting and managing campus facility maintenance issues. Reporters submit evidence and follow progress, while authorized administrators prioritize reports, assign maintenance staff and record status updates.

## Current state

- Supabase-backed registration and sign-in for eligible institutional accounts,
  with separate reporter and administrator dashboards.
- Report submission with validated input, optional exact location details and
  photo evidence stored in private Supabase Storage.
- **My Reports** with status filters, report details, progress, comments and
  pull-to-refresh.
- Administrator report review, priority and status changes, and technician
  assignment. Technicians are managed records.

### Reporter data

SQLite stores one draft per reporter, including optional photo evidence. A
confirmed submission clears the saved draft. SQLite also caches submitted report
details per reporter and records the last successful refresh from Supabase.

During an active reporter session, a connection failure leaves the cached
history available. Photos on submitted reports, comments, full activity history
and submission require a connection. Restoring sign-in after a cold start also
requires a connection.

## Architecture decisions

- One role-based Flutter application
- `StatefulWidget` and `setState` for screen state
- `Navigator.push` and `Navigator.pop` for navigation
- `sqflite` for reporter drafts and cached history
- Supabase Auth, PostgreSQL and private Storage
- Supabase is the source of truth for submitted reports and status updates

Detailed requirements, decisions, delivery planning and team responsibilities are
maintained in the [FASHILITTY Planning document](https://docs.google.com/document/d/1bAo9QXMGQ5Yg-5EfX47UMpocPvQWjwP5e6Gn1rJl8lc/edit).

## Run and verify

```shell
flutter pub get
flutter run --dart-define-from-file=config/supabase.json
flutter analyze
flutter test
```

Supabase configuration is required. See `supabase/README.md` for database and
Edge Function setup.

## Team modules

- Seng Zi Yang: Authentication and user management
- Teo Lie Pie Isaac: Reporter maintenance workflow
- Gan Kun Chuan: Administrator and maintenance management

Every module must demonstrate meaningful SQLite and Supabase database operations. Shared schema, migrations, Row Level Security and synchronization contracts require team review.
