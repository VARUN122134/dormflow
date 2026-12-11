# FIXES — security review follow-up

Status: **all four migrations applied to the live project (UCE IT,
ref `ytyvrnfeqeuxorcmjnst`) on 11 December 2026**, in this order:

1. `supabase/migrations/20261211090000_security_helpers_and_role_lock.sql`
2. `supabase/migrations/20261211091000_leave_workflow_lock.sql`
3. `supabase/migrations/20261211092000_scope_open_tables.sql`
4. `supabase/migrations/20261211093000_storage_private.sql`

Backup of the state before the change: `supabase/backup-before-security-fix/`.
To undo everything, run `supabase/backup-before-security-fix/undo_security_fix.sql`.

## What changed

- Added helper functions `auth_role()`, `auth_hostel()`, `auth_department()`, `is_approved_user()`, `can_read_student()`, `can_read_profile()` that read the role from the database, not from the browser. — migration 1
- Blocked every change to `profiles.role`, `is_approved`, `email`, `is_mess_member` unless an admin does it. Enforced by trigger `profiles_guard_update`. — migration 1
- Blocked a user from changing their own `hostel_type`, `department`, `active_status`, `room_number` or `block_name`. — migration 1
- New sign-ups always get `role = 'student'`, `is_approved = false`. The role is no longer read from sign-up metadata. — migration 1
- Scoped `profiles` reads: own row, admin all, caretaker own hostel, HOD own department, gate and mess staff student rows only. — migration 1
- Scoped `leaves` and `outpasses` reads the same way; staff writes limited to their hostel or department. — migration 2
- A student insert into `leaves` must be `Pending` with no approver (RLS rule and trigger `leaves_guard_insert`). — migration 2
- A student can update a leave only while it is `Pending`, and the update must keep it `Pending` with no approver. — migration 2
- Only caretaker/admin can change `approval_status`, only HOD/admin can change `hod_status`, and nobody can approve their own leave (trigger `leaves_guard_update`). — migration 2
- Scoped `attendance` reads and limited attendance writes to the caretaker of that hostel. — migration 3
- `notifications` insert was open to all; now staff or the owner only. — migration 3
- `mess_attendance` insert was open to all; now admin/mess incharge only. — migration 3
- Mess wallets and wallet transactions: owner, admin or mess incharge only. — migration 3
- Mess stock, usage and bills: admin/mess incharge only. — migration 3
- `room_maintenance` and `event_attendance` reads scoped to own row or staff. — migration 3
- `attendance-snapshots` bucket is private everywhere; only admin and caretakers can read or write files (`20261211093000_storage_private.sql`, `dormflow_migration_v5.sql`). — migration 4
- Avatar writes must stay inside the user's own folder; the loose v5 rule was fixed in `dormflow_migration_v5.sql` and replaced in migration 4. — migration 4
- App now opens attendance snapshots with a one-hour signed link instead of a public link (`src/pages/caretaker/auto-attendance.js`). — app code
- Android app no longer allows plain HTTP (`android/app/src/main/AndroidManifest.xml`, `usesCleartextTraffic="false"`). — app code
- Added a development-only warning comment at the top of `create_test_users.sql` and `reset_all_passwords.sql`. Test accounts and passwords were kept, as asked. — no migration
- GitHub token in `backup/.git/config` kept, as asked. The `backup/` folder was already in `.gitignore`, so no change was needed. — no migration
- `poll_votes` still allows signed-in users to read votes, because the poll result screen counts them in the browser. Low risk; not changed. — see below

## Live checks after applying

- 28 tables in `public`: RLS is ON for all of them.
- `attendance-snapshots` bucket: private. Only admin and caretakers have policies.
- `profiles_guard_update` trigger exists; a student role change fails with
  `42501 Only an admin can change role, approval or email`.
- A student insert of a leave already marked `Approved` fails with
  `42501 A leave request must be submitted as Pending`.
- A student reading rows: 1 profile (own), 1 leave (own), 0 rows for other users.
- Admin reading rows: 7 profiles, all leaves, all audit logs; admin can set a role.

## Still open

- Real password sign-in with the seeded test accounts could not be tested: the
  live passwords for those accounts are not the password written in the seed
  file (`Invalid login credentials`). The RLS and trigger tests used the same
  signed-in user id and role that the app sends, but not a password login.
- Some `using (true)` read policies remain on shared content: `announcements`,
  `app_config`, `events`, `mess_menu`, `mess_ratings`, `polls`, `poll_options`,
  `poll_votes`, `rooms`, `room_allocations`. These are hostel-wide data that
  every signed-in user is meant to see. No personal leave, profile, wallet or
  attendance rows are exposed by them.
- `poll_votes` still lets a signed-in student read all votes, because the poll
  screen counts them in the browser. Low risk.
- The test accounts, their passwords, and the GitHub token were kept as asked.
