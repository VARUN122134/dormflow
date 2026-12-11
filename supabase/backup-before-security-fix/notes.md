# Backup before the security fix — 11 December 2026

Project: UCE IT (ref `ytyvrnfeqeuxorcmjnst`), PostgreSQL 17.
Taken before running the four migrations in `supabase/migrations/2026121109*.sql`.

## What was in the database before the change

- 28 tables in `public`, RLS ON for every one.
- `storage.objects` RLS ON.
- Bucket `avatars`: **public = true**.
- Bucket `attendance-snapshots`: **public = false** (already private).
- `storage.objects` policies:
  - `avatars_public_read` (SELECT, public) on bucket `avatars`
  - `avatars_auth_write` (ALL, authenticated) with folder check `foldername[1] = auth.uid()`
  - `snapshots_staff` (ALL, authenticated, bucket only — every signed-in user could read/write snapshots)
- Functions that were replaced or added by the fix:
  - replaced: `public.handle_new_user()` (took `role` from client sign-up metadata)
  - added: `auth_role`, `auth_hostel`, `auth_department`, `is_approved_user`,
    `can_read_student`, `can_read_profile`, `guard_profile_update`,
    `guard_leave_insert`, `guard_leave_update`
- Triggers that existed before and are kept:
  - `on_auth_user_created` → `handle_new_user()` on `auth.users`
  - `profiles_set_updated_at` → `set_updated_at()` on `public.profiles`
  - `mess_menu_set_updated_at` → `set_updated_at()` on `public.mess_menu`
  - `leaves_hod_gate` → `enforce_hod_before_approval()` on `public.leaves`
- Triggers added by the fix:
  - `profiles_guard_update` on `public.profiles`
  - `leaves_guard_insert` and `leaves_guard_update` on `public.leaves`
- All existing `public` policies are listed in `policies_before.sql`.
- The full undo script is `undo_security_fix.sql`. Run it to go back to the
  state in this folder.

## Not changed by the fix

`rooms`, `room_allocations`, `events`, `announcements`, `polls`,
`poll_options`, `poll_votes`, `mess_menu`, `mess_ratings`, `complaints`,
`audit_logs`, `app_config`, `department_settings` keep their old policies.
Their entries in `policies_before.sql` are for reference only.
