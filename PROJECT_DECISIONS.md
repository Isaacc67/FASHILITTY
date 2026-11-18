# TARCare Project Decisions

## Locked decisions

- Product name: TARCare
- Flutter package name: `tarcare`
- Application identifier prefix: `my.edu.tarumt`
- Architecture: one role-based Flutter application
- State management: Riverpod
- Navigation: go_router with role-aware route guards
- Local database: sqflite with versioned migrations
- Cloud platform: Supabase Auth, PostgreSQL and private Storage
- Source of truth: Supabase for shared records and permissions
- SQLite scope: user-scoped cache, settings, offline report drafts and a report-only sync queue
- MVP technician model: administrator-managed technician records without technician login
- MVP delivery order: online core workflow first, SQLite cache second, offline drafts third
- Administrator provisioning: controlled manual provisioning for development; public registration creates reporter accounts only
- Report photos: private Storage paths under `<user_id>/<report_id>/`
- Security: Row Level Security tested with real reporter and administrator client sessions

## Assessed MVP

1. Reporter registration and login
2. Reporter dashboard and profile
3. Facility and category selection
4. Report submission with optional photo
5. Reporter report list, details and status timeline
6. Administrator report list and filtering
7. Administrator assignment, priority and status management
8. Atomic history creation for management changes
9. SQLite cache and visible synchronization state
10. Offline report drafts with idempotent upload

## Deferred until the core workflow is stable

- Push notifications
- Technician accounts
- Advanced analytics
- Multiple report photos
- Background synchronization while the app is closed
- Complex automatic conflict merging

## Team ownership

- Member 1: Authentication, profiles, settings and role-aware navigation
- Member 2: Reporter dashboard, facilities, report creation, photos and tracking
- Member 3: Administrator dashboard, assignments, priorities, status updates and statistics

Shared schema, models, migrations, RLS and synchronization contracts require review by all three members.

## Quality bar

- Every module demonstrates meaningful SQLite and Supabase operations.
- Every screen includes loading, empty, validation, permission and request-error states where applicable.
- No service-role key or password enters the Flutter source or Git history.
- Each member commits through their own GitHub account and presents their own module.
- AI-assisted work is logged with prompts, purpose, changes made and verification performed.
