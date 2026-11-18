# TARCare - Codex Project Handoff

**Course:** BMIT2073 Mobile Application Development  
**Academic session:** 202609  
**Project type:** Flutter mobile application  
**Final app name:** TARCare - Smart Campus Facility Maintenance System  
**Team size:** 3 members  
**Database requirement:** SQLite + Supabase in every member's module

> This document is the working implementation brief for Codex. It separates requirements taken from the assignment, classroom instructions relayed by the group, and proposed design decisions. TARCare is the selected application name; detailed feature design may still be refined by the team.

---

## 1. Project brief and source of requirements

### 1.1 Problem to solve

University facility problems such as broken air conditioners, faulty laboratory equipment, plumbing leaks and damaged classroom furniture may go unreported or be delayed because communication channels are inefficient. The application should connect students directly with the university's Department of Facilities Maintenance. Students and staff should be able to submit and track problems; maintenance administrators should be able to review, assign and update reports.

### 1.2 Confirmed assignment requirements

The BMIT2073 assignment brief for Academic Session 202609 establishes the following:

- The project is a mobile application solution for university facility maintenance reporting and management.
- The application must support two distinct perspectives: students and administrators/maintenance personnel. This may be implemented as one role-based app or separate modules.
- The group size is 2-4 students.
- Week 3 includes a graded prototype presentation. The prototype presentation is 10 minutes and up to 10 slides, covering the app title, introduction, problems and solutions, navigation structure, screen design, member roles/modules and conclusion.
- Week 6 includes code and report submission. The brief asks for a runnable app, testing, source-code repository link, database schemas and project report.
- Week 7 is the final presentation, including a live app demonstration and structured code walkthrough. Each member presents their own module. The stated final presentation duration is 30-60 minutes, approximately 15 minutes per member.
- The team submission includes a PDF presentation showing the app's main screens, a private GitHub Flutter project repository, Appendix A (PDF) and Appendix B (Excel). Each member also submits Appendix C and Appendix D as PDFs in an individual ZIP file.
- The repository must show active contributions from all members. The assignment brief says to remove all comments from the codebase before submission.
- AI use is permitted as AI-supported work. The brief mentions disclosure with Appendix A, while the supplied Appendix D contains the detailed AI-disclosure questions. Complete the declaration and the detailed Appendix D disclosure, and confirm with the tutor if a separate prompt log must also be attached. Students remain responsible for correctness and understanding.

### 1.3 Additional classroom instruction relayed by the team

The lecturer has instructed the group to use **both SQLite and Supabase**, and each member's module must demonstrate database management. Treat this as a project constraint in addition to the written assignment brief.

### 1.4 Proposed project decisions

The following are planning recommendations, not wording explicitly mandated by the assignment:

- Use one Flutter app with role-based navigation.
- Use Supabase as the shared cloud source of truth and SQLite as the device-local database/cache and offline outbox.
- Divide the work into Authentication & User Management, Student Reporting, and Admin & Maintenance Management.
- Use a feature-based Flutter folder structure and one shared database/synchronization layer.
- Implement a realistic MVP first; add analytics, notifications and other enhancements only after core workflows work.

### 1.5 Pre-development corrections and scope guardrails

- Build and verify the complete **online** reporter-to-administrator workflow before implementing offline synchronization. SQLite caching and offline drafts remain required project features, but a generalized multi-entity synchronization engine is not a foundation milestone.
- For the assessed MVP, synchronize reporter drafts/reports only. Keep administrator assignment, priority and status changes online-only unless the core app is already stable.
- Treat Supabase as authoritative for identity, roles, report status, priority, assignments and audit history. SQLite must never grant a role or overwrite administrator-controlled fields.
- The public registration flow may create reporter accounts only. Administrator provisioning must happen through a tutor-approved controlled process, and ordinary profile updates must be unable to modify `profiles.role`.
- Decide the state-management and routing packages before feature development begins so all three modules follow one convention.
- Retain useful source comments during development. Remove comments only during the final submission-preparation pass, after tests and the code walkthrough materials are complete.

---

## 2. Product scope and user journeys

### 2.1 Product objective

TARCare is a mobile application that allows students to submit campus maintenance reports, attach photo evidence and track progress. Authorized administrators can review reports, prioritize them, assign maintenance staff and update the report status. The system should retain useful local data when the device is temporarily offline and synchronize supported changes with Supabase when connectivity returns.

### 2.2 User roles

**Student / Staff Reporter**
- Students and eligible staff members use the same reporter-facing workflow.
- Register and sign in.
- Manage their profile.
- Browse available campus facilities.
- Create a maintenance report with a title, description, category, facility/location and optional photo.
- Save a draft locally when offline.
- View their own reports and their status history.

**Administrator**
- Sign in using an administrator account provisioned through a controlled process.
- View maintenance reports permitted by database security rules.
- Review report details and photo evidence.
- Set or update priority.
- Assign a maintenance staff member.
- Update report status and add an update note.
- View basic operational statistics.

**Maintenance staff records**
- For the initial MVP, technicians may be represented as records managed by an administrator. A separate technician login/role is optional and should not be introduced unless the team has time and the lecturer expects it.

### 2.3 Core roles, status and priority values

Use consistent values across Flutter, SQLite and Supabase. Suggested profile role values are `student`, `staff` and `admin`; student and staff accounts share the reporter interface, while administrators receive management access. Suggested initial report values:

- Report status: `submitted`, `under_review`, `assigned`, `in_progress`, `resolved`, `rejected`, `cancelled`.
- Priority: `low`, `medium`, `high`, `urgent`.
- Local synchronization state: `pending`, `synced`, `failed`.

Keep these values in shared constants/enums; do not scatter hard-coded strings across screens and services. Any change to these values must be reflected in both database schemas and validation logic.

### 2.4 Main end-to-end workflow

1. A student or staff reporter signs in.
2. Student creates a report and selects a facility/location.
3. In the first working milestone, the app submits the report online and caches the confirmed result in SQLite. The later offline-draft milestone saves a report to SQLite first with a stable UUID and pending sync state.
4. When online, the synchronization service uploads a pending report and any photo to Supabase.
5. Administrator retrieves the report from Supabase, reviews it and assigns maintenance staff.
6. Administrator updates priority/status and adds a status-history entry.
7. The student's app refreshes from Supabase and updates its SQLite cache so the latest status and timeline are visible.

---

## 3. Three-member work allocation

Each member owns a functional module and must demonstrate meaningful operations in **both** SQLite and Supabase. Shared infrastructure may be coordinated by one member, but it must not become the only database work in the project.

### Member 1 - Authentication & User Management

**Flutter features**
- Registration and login screens.
- Role-aware navigation for student and administrator accounts.
- Profile view/edit.
- User preferences/settings and logout.

**SQLite work**
- Create/read/update locally cached profile and settings records.
- Clear or refresh appropriate user-specific cache during account changes/logout.
- Validate local profile/settings records.

**Supabase work**
- Use Supabase Auth for registration, login, session handling and logout.
- Create/read/update the corresponding `profiles` and `user_settings` rows.
- Handle authentication and profile errors.

**Suggested tables:** `profiles`, `user_settings`.

**Important security rule:** Never store plaintext passwords in SQLite or in a custom profile table. A user must not be allowed to choose the `admin` role during public registration. Administrator accounts/roles must be provisioned securely.

### Member 2 - Student Maintenance Reporting

**Flutter features**
- Student dashboard.
- Create/edit report draft.
- Facility and category selection.
- Photo selection/capture.
- Own report list and report details.
- Status/timeline view.

**SQLite work**
- Create/read/update/delete local drafts.
- Cache submitted reports and reference data.
- Save pending report changes to the outbox for synchronization.

**Supabase work**
- Insert reports, select the signed-in student's reports and update allowed report fields.
- Read facilities and report updates.
- Upload photos to Supabase Storage and save the resulting object path/URL to the report record.

**Suggested tables:** `reports`, `facilities`. Reads `report_updates` for tracking.

**Important business rule:** Allow deletion of an unsent draft. For submitted complaints, prefer cancellation or soft deletion rather than destructive deletion so the maintenance audit trail is retained.

### Member 3 - Admin & Maintenance Management

**Flutter features**
- Admin dashboard.
- Report list, filters and report detail.
- Priority management.
- Maintenance staff list/management.
- Assignment creation and reassignment.
- Status update with notes.
- Basic dashboard counts/charts.

**SQLite work**
- Cache reports, staff and assignments for viewing.
- Create/read/update local assignment records or pending admin actions where supported.
- Cache report update history and dashboard results.

**Supabase work**
- Select authorized reports and maintenance staff.
- Create/read/update assignments.
- Update report priority/status through authorized operations.
- Insert status-history records in `report_updates`.
- Retrieve aggregate data for dashboard statistics.

**Suggested tables:** `maintenance_staff`, `assignments`, `report_updates`; authorized access to `reports`.

**Important business rule:** Do not physically delete assignment or status-history records that are needed for audit. Use inactive/cancelled states or `deleted_at` where appropriate.

### CRUD demonstration plan

Use the following safe database actions as evidence that each member manages both databases. The exact screens and test data can be agreed by the team.

| Member | SQLite demonstration | Supabase demonstration | Safe deletion approach |
|---|---|---|---|
| Member 1 | Create/read/update cached profile and settings; delete a local cache/settings record during reset or logout | Create/read/update `profiles` and `user_settings`; delete/reset a settings row where appropriate | Clear local cache and remove preferences; do not delete the Auth account as an ordinary profile action |
| Member 2 | Create/read/update/delete an unsent report draft; cache submitted reports | Insert/read/update reports; cancel or soft-delete a submitted report if policy permits | Hard-delete only drafts that were never submitted; retain submitted complaint history |
| Member 3 | Create/read/update assignment and staff-cache records; cancel/deactivate local records | Insert/read/update assignments and manage staff availability | Cancel or reassign assignments and deactivate staff; preserve status/audit history in `report_updates` |

The lecturer's stated requirement is that each module uses both databases for database management. This matrix is a practical presentation plan; do not force destructive deletion of records that need to remain auditable.

### Shared ownership

- `reports` is primarily implemented by Member 2, but Member 3 has authorized administrative access to review and update management-controlled fields.
- `report_updates` is written by Member 3 when an administrator changes status; Member 2 reads it for the student tracking timeline.
- Shared database helpers, constants and sync infrastructure should be agreed on together and reviewed by all members.

---

## 4. System architecture

### 4.1 Architecture decision

Use **one Supabase project** for shared cloud data and **one SQLite database per installed app/device** for local data. Supabase is the authoritative source for shared records. SQLite supports local reads, drafts, caching and a durable queue of pending changes.

```text
                 Flutter application
        ┌─────────────────────────────────┐
        │ Authentication / Student / Admin│
        └───────────────┬─────────────────┘
                        │
             Feature repositories/services
                        │
              Local-first data layer
                 ┌──────┴──────┐
                 │             │
             SQLite       Sync service
          local cache +       │
          draft/outbox        │ HTTPS requests
                 │             │
                 └─────────────┼──────────────┐
                               │              │
                         Supabase Auth   Supabase services
                                           ├─ PostgreSQL
                                           ├─ Storage
                                           └─ optional Realtime
```

### 4.2 Responsibilities

**SQLite**
- Store local drafts, cached records and reference data.
- Allow the app to display previously downloaded data without a network request.
- Store pending outbound changes in a durable `sync_queue` table.
- Store local photo paths until photos can be uploaded.

**Supabase**
- Authenticate users.
- Store centralized profiles, facilities, reports, assignments and update history in PostgreSQL.
- Store report photos in Supabase Storage.
- Enforce user/administrator access with Row Level Security (RLS).
- Optionally provide Realtime updates if the core workflow is already stable.

### 4.3 Synchronization rules for the offline milestone

1. Generate a UUID when a new local record is created. Reuse that same UUID when inserting it into Supabase; this makes retries idempotent and helps prevent duplicate records.
2. Only after the end-to-end online workflow is working, enable offline student drafts: write the draft to SQLite immediately and add an item to `sync_queue`.
3. When connectivity appears available, attempt the actual Supabase request. A connectivity package is only a hint; always handle request timeouts and server errors.
4. Process queued changes in a controlled sequence. Mark an item complete only after the remote operation succeeds.
5. Retain failed items, increment a retry counter and keep a readable error for debugging. Do not silently discard pending reports.
6. Pull remote changes and refresh the local cache after successful sync or manual refresh.
7. Supabase remains authoritative for administrator-controlled status, priority and assignments. Do not let a stale student cache overwrite those fields.
8. For the first version, prioritize offline student drafts and cached viewing. Administrator status/assignment changes may require an active connection to reduce conflict complexity.
9. Store a local photo path while offline. Upload the image to Supabase Storage when online, then update the report with the remote storage path/URL.
10. Use soft deletion/cancellation for submitted reports and audit records. A draft that was never uploaded may be deleted locally.
11. Upload into a private Storage path such as `<user_id>/<report_id>/<file_name>`. Create the report first, upload the image, then update `image_path`; handle failed uploads and orphaned objects explicitly.

### 4.4 Conflict handling

Do not overwrite an entire remote row with an old local copy. Update only the fields that the current role is permitted to change. Use server-managed `updated_at` timestamps plus a revision/version value for optimistic concurrency where practical. If a conflict cannot be safely resolved, keep the remote record, preserve the local pending item for review and show a clear sync error rather than silently losing data.

---

## 5. Proposed Supabase database design

Use UUID primary keys. The `profiles.id` should match the authenticated Supabase user's ID (`auth.users.id`). Use `timestamptz` for timestamps and foreign keys for relationships.

| Table | Important columns | Purpose / owner |
|---|---|---|
| `profiles` | `id` (PK, auth user UUID), `full_name`, `role`, `phone`, `created_at`, `updated_at` | User profile and role; Member 1. Supabase Auth remains authoritative for email. |
| `user_settings` | `user_id` (PK and FK), `notifications_enabled`, `theme_mode`, `updated_at` | One preferences row per user; Member 1 |
| `facilities` | `id` (PK), `building`, `room`, `facility_name`, `facility_type`, `is_active`, `created_at` | Campus facility reference data; Member 2 |
| `reports` | `id` (PK), `user_id` (FK), `facility_id` (FK), `title`, `description`, `category`, `priority`, `status`, `image_path`, `created_at`, `updated_at`, `version`, `deleted_at` | Maintenance complaints; Member 2, administered by Member 3. Priority/status are administrator-controlled after submission. |
| `maintenance_staff` | `id` (PK), `full_name`, `contact`, `specialty`, `availability`, `is_active`, `created_at` | Technician directory; Member 3 |
| `assignments` | `id` (PK), `report_id` (FK), `staff_id` (FK), `assigned_by` (FK to profiles), `assigned_at`, `notes`, `assignment_status` | Assignment history; Member 3 |
| `report_updates` | `id` (PK), `report_id` (FK), `actor_user_id` (FK), `old_status`, `new_status`, `note`, `created_at` | Audit/status timeline; Member 3 writes, Member 2 reads |

### Relationship outline

- One profile can create many reports.
- One facility can be referenced by many reports.
- One report can have multiple assignments over time.
- One staff member can be assigned to multiple reports.
- One report can have multiple status-history updates.
- One profile can create many report updates.
- One profile has at most one `user_settings` row, using `user_settings.user_id` as both primary key and foreign key.

### Database constraints and indexes

- Add a check constraint or equivalent validation for allowed profile roles (`student`, `staff`, `admin`), statuses and priorities.
- Add indexes for `reports.user_id`, `reports.status`, `reports.created_at`, `assignments.report_id` and `report_updates.report_id`.
- Add `NOT NULL` constraints for required fields.
- Use database-generated/server-managed timestamps rather than trusting client timestamps for authorization or conflict decisions.
- Retain old assignments with a cancelled/completed state. Add `ended_at` and enforce at most one active assignment per report, preferably with a partial unique index.
- Prevent ordinary users from changing role fields through both column-level design and RLS/controlled RPC policies; hiding the field in Flutter is insufficient.
- Test RLS with student and administrator client sessions using the anon/publishable key, not only with the Supabase SQL editor or service-role access.
- Make multi-table management changes atomic. Use controlled PostgreSQL functions/RPCs for operations such as changing a report status plus inserting its history row, or closing an old assignment plus creating a replacement. Do not rely on two unrelated client requests that can succeed only halfway.

---

## 6. Proposed SQLite design

SQLite should mirror the fields needed by the app locally, with suitable SQLite types and additional local metadata.

- Store UUID values as `TEXT`.
- Store timestamps as ISO-8601 `TEXT` values in UTC.
- Store booleans as `INTEGER` values (`0` or `1`).
- Enable SQLite foreign-key enforcement.
- Use database migrations/versioning rather than relying only on `CREATE TABLE IF NOT EXISTS` for every schema change.

### Local tables

Create local equivalents for the data needed by the installed app: `profiles`, `user_settings`, `facilities`, `reports`, `maintenance_staff`, `assignments` and `report_updates`. Add local metadata such as `sync_status`, `local_updated_at`, `last_synced_at` and `local_image_path` where relevant.

### `sync_queue` table

Suggested columns:

| Column | Purpose |
|---|---|
| `queue_id` | Local primary key |
| `entity_type` | e.g. `report`, `assignment`, `profile` |
| `entity_id` | UUID of the local record |
| `operation` | `insert`, `update` or supported delete/soft-delete action |
| `payload_json` | Serialized data required for the operation |
| `created_at` | When the operation was queued |
| `retry_count` | Number of failed attempts |
| `last_error` | Last failure message, if any |
| `completed_at` | Null until the operation succeeds |

Queue operations must be idempotent. Avoid adding the same pending operation repeatedly when the user taps retry. If a user edits a draft several times before upload, coalesce queued changes when safe rather than creating conflicting copies.

---

## 7. Screens, navigation and code organization

### 7.1 Minimum screen list

**Shared/authentication**
- Splash/loading screen.
- Login.
- Student/staff registration.
- Student profile and settings.

**Student / Staff Reporter**
- Reporter home/dashboard.
- Create maintenance report.
- Select facility/category.
- My reports list.
- Report details and status timeline.

**Administrator**
- Admin dashboard.
- All reports list with filters.
- Report details/review.
- Assign maintenance staff.
- Manage/view maintenance staff.
- Basic maintenance statistics.

### 7.2 Navigation rules

- After authentication, load the user's profile/role and route to the correct dashboard.
- Reporters must not see admin routes or admin actions.
- Hiding an admin button in Flutter is not security. Supabase RLS must independently prevent unauthorized reads/writes.
- Provide loading, empty, offline, validation-error and request-error states for important screens.

### 7.3 Suggested Flutter project structure

```text
lib/
  main.dart
  app/
    app.dart
    router.dart
  core/
    database/
      sqlite_helper.dart
      database_migrations.dart
    sync/
      sync_service.dart
      sync_queue_dao.dart
    supabase/
      supabase_client.dart
    constants/
      app_constants.dart
      report_status.dart
    errors/
  modules/
    authentication/
      models/
      data/
      services/
      screens/
      widgets/
    student/
      models/
      data/
      services/
      screens/
      widgets/
    admin/
      models/
      data/
      services/
      screens/
      widgets/
  shared/
    models/
    widgets/
```

Keep UI, models and data access separate. Use repository/service classes so screens do not contain raw SQL or Supabase query logic. Agree on model names, field names, error conventions and service interfaces before all three members code against them.

### 7.4 Suggested packages

- `sqflite` - SQLite access.
- `path` - database file path handling.
- `supabase_flutter` - Supabase client and authentication.
- `connectivity_plus` - connectivity status hint; still handle failed requests.
- `image_picker` - choose/capture complaint photos.
- `uuid` - stable identifiers.

Use package versions compatible with the project's Flutter/Dart SDK at implementation time. Do not introduce extra dependencies without a clear need.

---

## 8. Security, validation and quality requirements

### 8.1 Security

- Enable RLS on all user-facing Supabase tables.
- Student/staff reporters may read only their own reports and related timeline entries, subject to the final policy design.
- Administrators may read/manage records only after their administrator role is securely verified.
- Do not permit users to set their own administrator role during signup or profile editing.
- Never include the Supabase `service_role` key in the Flutter app. Use only the client-safe project URL and anon/publishable key in the app; enforce protection with RLS.
- Do not store passwords in SQLite or custom tables.
- Validate ownership and permissions on the server through RLS, not only in Flutter code.
- Do not expose private image objects publicly unless the team deliberately chooses a suitable access model. Prefer private Storage access and authenticated downloads when appropriate.

### 8.2 Input validation

- Required report title, description, facility and category.
- Reasonable length limits for text fields.
- Allowed status and priority values only.
- Valid email format and password rules delegated to Supabase Auth where possible.
- Graceful handling for missing/deleted facilities, unavailable staff and failed photo uploads.

### 8.3 Error and offline states

The app should distinguish validation errors, authentication errors, permission errors, no internet, timeout/server errors and synchronization failures. Show users whether a report is saved locally, waiting to sync or synced. Do not display “submitted successfully” until the local save succeeds; distinguish local save from cloud submission.

### 8.4 Testing and acceptance checklist

- [ ] A student/staff reporter can register/sign in and receives the reporter interface.
- [ ] A provisioned administrator can sign in and receives the admin interface.
- [ ] Profile data can be created/read/updated in SQLite and the appropriate Supabase table.
- [ ] A student/staff reporter can create a report and see it in SQLite and Supabase.
- [ ] A student/staff reporter can save a draft offline and sync it after reconnecting.
- [ ] A retry does not create duplicate cloud reports.
- [ ] A photo can be selected, uploaded to Storage and associated with a report.
- [ ] A student/staff reporter cannot read or update another reporter's private report.
- [ ] An administrator can review a report, assign staff and update priority/status.
- [ ] Each status change creates a timeline entry.
- [ ] A student/staff reporter can retrieve the updated status/timeline.
- [ ] The admin's changes refresh the local SQLite cache.
- [ ] Each member can demonstrate meaningful SQLite and Supabase database operations in their own module.
- [ ] Loading, empty, invalid input, offline and server-error states are tested.
- [ ] GitHub shows contributions from all three members.

---

## 9. Delivery plan and Codex working instructions

### 9.1 Suggested work sequence

1. Confirm requirements, screen list, field names, role rules and database relationships.
2. Create the Flutter project and shared conventions.
3. Create Supabase schema, indexes, constraints, RLS policies and Storage bucket rules.
4. Implement SQLite schema and migrations.
5. Implement authentication/profile module.
6. Implement student reporting module.
7. Implement admin/maintenance module.
8. Implement and test the synchronization queue and image upload workflow.
9. Integrate the modules, test end-to-end and prepare presentation/report materials.

### 9.2 Git collaboration

Use a private GitHub repository with feature branches, for example:

- `feature/authentication` - Member 1
- `feature/student-reporting` - Member 2
- `feature/admin-management` - Member 3

Use pull requests and review shared database/model changes. Avoid having all members independently edit shared files such as `main.dart`, the SQLite helper or synchronization service. The assignment requires active contributions from all members. Before final submission, follow the assignment instruction to remove code comments from the codebase, while retaining meaningful documentation outside source comments if useful.

### 9.3 Codex instructions

Codex should:

1. Inspect the current repository before modifying anything. Preserve existing work and identify the current Flutter/Dart version, packages, screens, database code and Supabase configuration.
2. Read this handoff and the official assignment PDF if it is present in the workspace.
3. Treat the requirements in Sections 1.2 and 1.3 as confirmed. Treat other design details as proposed decisions that can be refined without violating the confirmed requirements.
4. Do not invent credentials, project URLs, user IDs, facility data or administrator accounts. Use placeholders and provide setup instructions for values that the team must supply.
5. Never put a Supabase service-role key in Flutter code or a committed file.
6. Build in small, testable phases. Before large changes, summarize the planned files and database changes. After each phase, run formatter, analyzer and relevant tests; report commands and results honestly.
7. Do not claim a database operation works unless it has been implemented and tested against a configured local/remote environment. Clearly distinguish tests that require the team's Supabase project credentials.
8. Keep database access out of UI widgets. Use repositories/services and shared data models.
9. Implement the three modules so each member can demonstrate both SQLite and Supabase operations.
10. Maintain a `PROJECT_DECISIONS.md` file for unresolved choices and assumptions. Do not silently turn a guess into a requirement.
11. Do not generate fake successful network responses or bypass RLS to make a demo appear to work.
12. Prioritize a working, secure core application over optional features.

### 9.4 Copy-and-paste starter prompt for Codex

> You are helping develop TARCare, a BMIT2073 Mobile Application Development assignment. Read `TARCare_Codex_Handoff.md` completely before coding. First inspect the current repository and report: (1) its current structure and implementation state, (2) missing requirements, (3) proposed implementation phases, (4) files to create or change, and (5) Supabase configuration/schema/RLS items the team must supply or approve. Do not overwrite existing work. The app must be Flutter/Dart, use SQLite and Supabase meaningfully in each of the three modules (Authentication & User Management, Student Maintenance Reporting, Admin & Maintenance Management), use Supabase as the shared cloud source of truth and SQLite for local data/cache/offline drafts, and enforce access with Supabase RLS. First complete and verify the online reporter-to-administrator workflow; add offline draft synchronization afterward. Do not embed a service-role key, invent credentials or claim untested functionality works. Keep UI separate from repositories/services. Implement incrementally, run formatting/analyzer/tests after each phase, and update `PROJECT_DECISIONS.md` whenever a design decision remains unresolved. Start by inspecting and planning; then proceed with the first safe foundation phase.

---

## 10. Items the team must confirm

These points are not specified in enough detail by the assignment brief or the group's current decisions. Codex should use sensible defaults for non-blocking details and record assumptions, but the team should confirm them before final implementation:

1. Which campus/building/room/facility list will be used? Will the team create realistic sample data?
2. Will administrators be pre-created/invited, or is there a lecturer-approved admin provisioning method?
3. Does the lecturer expect a separate technician login, or is technician assignment managed by administrators?
4. Are push notifications required, or is in-app status tracking sufficient for the MVP?
5. Which state-management and routing packages will the team standardize on?
6. Which team member will coordinate shared architecture and approve schema changes?
7. Which Supabase project URL, client-safe key, private Storage bucket and test accounts will the team provide?

**Final implementation principle:** Each member must be able to explain and demonstrate their own Flutter screens, SQLite operations, Supabase operations, data model and error handling during the final code walkthrough.
