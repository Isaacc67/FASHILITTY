# FASHILITTY

FASHILITTY is a Flutter mobile application for reporting and managing campus facility maintenance issues. Reporters submit evidence and follow progress, while authorized administrators prioritize reports, assign maintenance staff and record status updates.

## Current state

- Supabase-backed student self-registration and sign-in by student ID,
  with separate reporter and administrator dashboards.
- Report submission with validated input, optional exact location details and
  photo evidence stored in private Supabase Storage.
- **My Reports** with status filters, report details, progress, comments and
  pull-to-refresh.
- Administrator report review, priority and status changes, and technician
  assignment. Technicians are managed records.
- Private inboxes, reporting strikes and appeals, and reporter rewards with
  achievements, profile frames, and a monthly leaderboard.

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

## Run on Android

```shell
flutter pub get
cp -n config/supabase.example.json config/supabase.json
```

Fill in the Supabase project URL and publishable key in `config/supabase.json`.
For a new Supabase project, follow the [Supabase setup guide](supabase/README.md).

```shell
flutter run --dart-define-from-file=config/supabase.json
```

## Verify and build

```shell
flutter analyze
flutter test
flutter build apk --release --dart-define-from-file=config/supabase.json
```

Flutter tests run with local fixtures. The APK is built at
`build/app/outputs/flutter-apk/app-release.apk` and uses debug signing for
classroom installation.

## Team modules

- Seng Zi Yang: Authentication and user management
- Teo Lie Pie Isaac: Reporter maintenance workflow
- Gan Kun Chuan: Administrator and maintenance management

Every module must demonstrate meaningful SQLite and Supabase database operations. Shared schema, migrations, Row Level Security and synchronization contracts require team review.
