# TARCare

TARCare is a Flutter mobile application for reporting and managing campus facility maintenance issues. Reporters submit evidence and follow progress, while authorized administrators prioritize reports, assign maintenance staff and record status updates.

## Current state

The repository contains the Week 3 high-fidelity prototype foundation:

- Reporter dashboard
- Create-report form
- Report progress timeline
- Administrator dashboard
- Deterministic golden-image tests for all prototype screens
- Project decisions, presentation storyboard and implementation handoff

The current screens use presentation data only. Authentication, SQLite and Supabase integration belong to the next working milestone.

## Architecture decisions

- One role-based Flutter application
- Riverpod for state management
- go_router for navigation
- sqflite for the local database
- Supabase Auth, PostgreSQL and private Storage
- Online reporter-to-administrator workflow before offline synchronization

See [PROJECT_DECISIONS.md](PROJECT_DECISIONS.md) and [TARCare_Codex_Handoff.md](TARCare_Codex_Handoff.md).

## Run and verify

```shell
flutter pub get
flutter run
flutter analyze
flutter test
```

Golden screenshots live in `test/goldens/` and are validated by `test/prototype_golden_test.dart`.

## Team modules

- Teo Lie Pie Isaac: Authentication and user management
- Seng Zi Yang: Reporter maintenance workflow
- Gan Kun Chuan: Administrator and maintenance management

Every module must demonstrate meaningful SQLite and Supabase database operations. Shared schema, migrations, Row Level Security and synchronization contracts require team review.
