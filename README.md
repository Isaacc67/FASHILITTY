# FASHILITTY

FASHILITTY is a Flutter mobile application for reporting and managing campus facility maintenance issues. Reporters submit evidence and follow progress, while authorized administrators prioritize reports, assign maintenance staff and record status updates.

## Current state

The repository contains an interactive Week 3 application flow built with the
same core Flutter concepts used in the practical exercises:

- Mock student/staff authentication and registration
- Role-based reporter, technician and administrator routing
- Reporter dashboard
- Validated create-report form
- Shared reporter-to-administrator report flow
- Report IDs, submission dates and dynamic progress timeline
- Administrator filtering, priority, technician and status management
- Navigator-based screen changes

The current application flow uses sample data only. Authentication, SQLite and
Supabase will be added in the next development milestone.

## Architecture decisions

- One role-based Flutter application
- StatefulWidget and setState for the current interactive flow
- Navigator.push and Navigator.pop for navigation
- sqflite for the local database
- Supabase Auth, PostgreSQL and private Storage
- Online reporter-to-administrator workflow before offline synchronization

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
