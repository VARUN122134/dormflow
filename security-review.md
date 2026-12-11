# DormFlow — Security Review

Date: 11 December 2026
Scope: this repository only (code, SQL, config, APK project). I did not open the live Supabase dashboard, so live settings may differ from the files.
Mode: read only. No code, database or git changes.

**Overall state: the app is safe to show people, but not safe for real student data yet.**

The auth layer is built well, but the database lets a student promote themselves to admin. Once that is fixed, most other issues are small.

---

## The three most serious problems

### 1. A student can make themselves admin (critical)
Any signed-in user can change their own row in the `profiles` table, and the rule does not stop them from changing the `role` column. In the browser console a student can run one update and set `role = 'admin'`. After that, every admin-only rule in the database passes for them: they can read all data, approve their own leave, delete users and reset passwords.

### 2. Default admin password `Test@1234` is in the repository (critical)
`create_test_users.sql` creates an admin, a gate guard and wardens with the password `Test@1234`, and `reset_all_passwords.sql` sets **every** account to that password. Both files are committed to git. Anyone who can read the repo can log in as admin if these accounts still exist.

### 3. Every signed-in user can read every profile and every leave request (high)
The rules `profiles_select` and `leaves_select` use `using (true)`. So any student can read all students' names, phone numbers, guardian phone numbers, rooms, and every leave reason and date. The attendance snapshot bucket also looks public, and those files hold names, registration numbers and rooms.

---

## Full list

### 1. Login and accounts — **partly done**
- Sign in: Supabase Auth `signInWithPassword`, with email + password. Registration number `312221104001` is turned into `312221104001@ucea.edu.in`. Done.
- Passwords are handled by Supabase Auth (hashed by the Auth service). No password is stored in the front end. Done.
- Email confirmation: **off** in `supabase/config.toml:226` (`enable_confirmations = false`). Any 12-digit number can register. If the live project matches, email is not verified. Partly done.
- Password reset: **missing in practice.** The "Forgot password?" link only shows a message that says "contact the Admin" (`src/pages/login.js:85`). There is no `resetPasswordForEmail` call anywhere, so the `#/reset-password` page can never be reached by a real reset link. An admin can set a password with the `admin_reset_password` SQL function (`supabase/migrations/20260701000000_base_schema.sql:524`, called from `src/pages/admin/users.js:275`). Partly done.
- Password policy: minimum 6 characters, no complexity rule (`supabase/config.toml:182-185`); the app also enforces 6 (`src/pages/student/profile.js`). Weak but present.
- Account approval: `is_approved` is checked only in the front end (`src/auth.js:17`). The database still lets a new, unapproved user read data if they call the API directly. Partly done.

### 2. Roles — **missing (the rule exists but does not protect the role)**
- Where: `profiles.role`, a text column with a check constraint (`supabase/migrations/20260701000000_base_schema.sql:19-20`, extended for `hod` in `supabase/migrations/20260715090000_hod_role.sql:11-19`). The app also reads the role from the JWT in older files (`dormflow_migration_v5.sql`), but the current rules read the table.
- Can a user change their own role? **Yes.** `profiles_update_self` allows `update` where `auth.uid() = id`, with the same check on the new row. There is no column restriction and no trigger on `profiles`. So a student can set their own `role`, `is_approved`, `hostel_type` or `department` from the console.
- Registration sends `role: 'student'` from the browser (`src/pages/register.js:138`), and `handle_new_user()` copies the role from sign-up metadata (`base_schema.sql:235-250`). That metadata can also be set by the client, so roles are client-controlled at create time too.
- Admin and staff can also change roles from the app (`src/store.js:103` `updateUser` includes `role`). That is intended for admin, but the same function is the one a student can call on their own row.
- No server-side check of role on sign-up, no role-change trigger, no column-level grant. **Missing.**

### 3. Data rules (RLS)

RLS is enabled on all app tables. That part is done. But many rules are too open. Files below are in `supabase/migrations/` unless written out.

| Table | Read | Write | Verdict |
|---|---|---|---|
| `profiles` | **every signed-in user reads all rows** (`base_schema.sql:293`) | self update incl. `role`; admin; staff on students; HOD on own dept | **too open / role escalation** |
| `leaves` | **every signed-in user reads all rows** (`base_schema.sql:334`) | insert own (`:337`); staff update (`:341`); no student update rule in migrations | **too open; insert can set `Approved`** |
| `outpasses` | **every signed-in user reads all rows** (`base_schema.sql:351`) | staff only | too open (QR data of all students) |
| `attendance` | self or staff (`20260714130000_attendance_select_own.sql`) | staff | OK |
| `audit_logs` | admin | insert own | OK |
| `app_config` | all signed-in | admin | OK |
| `announcements` | all signed-in | admin/caretaker/mess | OK |
| `polls`, `poll_options` | all signed-in | staff | OK |
| `poll_votes` | **all signed-in read all votes** (`base_schema.sql:447`) | insert own | votes are not secret, low risk |
| `mess_menu` | all signed-in | admin/mess | OK |
| `mess_ratings` | all signed-in | self | OK |
| `rooms`, `room_allocations`, `room_maintenance` | all signed-in | admin/caretaker; students insert own | OK |
| `complaints` | self + admin + caretakers (`20260713100000_complaints.sql`) | self insert; admin update | OK |
| `mess_attendance` | all signed-in | **`with check (true)`** (`20260702190000_dormflow_v4.sql:173`) | **any user can insert any mess attendance** |
| `events`, `event_attendance` | all signed-in | staff | OK |
| `notifications` | self | **insert `with check (true)`** (`20260702190000_dormflow_v4.sql:247`) | any user can send a notification to any user |
| `mess_stock_*`, `mess_daily_*`, `mess_wallets`, `mess_wallet_transactions` | **all signed-in read all rows** (`20260704120000_mess_wallet.sql`) | admin/mess | **wallet balances and spending are visible to every student** |
| `department_settings` | all signed-in | HOD of dept or admin | OK |

Notes:
- **`using (true)` for all users appears in:** `profiles_select`, `leaves_select`, `outpasses_select`, `attendance` (older file), `rooms`, `room_allocations`, `room_maintenance`, `mess_attendance`, `events`, `event_attendance`, `poll_votes`, and every mess stock/wallet select. Listed with exact lines above and in the migration files.
- **`with check (true)`:** `mess_attendance` insert, `notifications` insert.
- **No table has RLS turned off**, as far as the migrations show. All created tables call `enable row level security`.
- Several older files (`dormflow_migration_v4.sql`, `dormflow_migration_v5.sql`, `supabase_setup.sql`) use role names like `boys_warden` and JWT metadata. These conflict with the current `boys_caretaker` role and with the table-based rules. Whoever ran what is unclear; the app is safer if only `supabase/migrations/` was applied, and worst if `dormflow_migration_v5.sql` was. Either way the `profiles` self-update rule is the same.

### 4. Keys and secrets — **partly done**
- **GitHub token in plain text**: `backup/.git/config`, line 9, as `https://VARUN122134:<token>@github.com/...`. This grants push access to the repo. It is inside `backup/`, which `.gitignore` excludes, so it is **not** committed — but it is on disk and in any copy of this folder. Known and confirmed. Rotate it.
- **Supabase anon key**: `src/supabase.js:6-7` reads it from `.env` (good). The real key is in `.env` line 6. Anon keys are public by design; not a secret. The project URL is in `.env` line 5.
- **Anon key and URL hard-coded**: `warden-stock-portal/index.html:430-431` (a second, separate app in this folder). Public by design, but a hard-coded key is a bad habit and ties the file to one project.
- **Firebase keys**: `.env` lines 8-14 (template only, values empty). No real key found.
- **Service role key**: not in the repo. Edge functions read it from the environment (`supabase/functions/*/index.ts`). Done.
- **Database password / connection string**: none found.
- **Default test logins**: `create_test_users.sql` (lines 10, 33, 56, 79, 102) and `reset_all_passwords.sql:6`, both tracked by git. Hard-coded passwords. See item 8.
- `.env` is not tracked by git (`.gitignore:5`), correct.

### 5. File uploads — **partly done**
- Only two buckets: `avatars` and `attendance-snapshots`.
- `avatars` is `public = true` (`base_schema.sql:484`). Anyone with the URL can read a photo, no login needed. The write rule in the base schema is folder-scoped to the user's id (`:495-499`), but `dormflow_migration_v5.sql:403` would replace it with `with check (bucket_id = 'avatars')`, which lets any signed-in user overwrite another user's photo. Conflicting; check the live project.
- `attendance-snapshots` is created as private (`base_schema.sql:488`) but `dormflow_migration_v5.sql:414` creates it as **public**, and the code builds public links (`src/pages/caretaker/auto-attendance.js:33`). Those files are CSVs of student names, registration numbers and rooms. If the bucket is public, the link works for anyone. **Unclear, and risky if public.**
- Leave proof documents: **no bucket, no upload code**. Missing (feature not built, so no exposure).
- Result: photo links work for anyone who has them; document storage does not exist yet.

### 6. Approval flow — **partly done**
- A student cannot update their own leave after approval **if** `dormflow_migration_v5.sql` was applied (`leaves_update_self_pending`: self update only while `Pending`, and the same condition is used as the post-update check). If only `supabase/migrations/` was applied, students cannot update a leave at all. Either way, editing after approval is blocked. Done.
- A student cannot set `approval_status` on update. Done.
- **But** `leaves_insert_self` only checks `auth.uid() = student_id`. It does not force `approval_status = 'Pending'` (`base_schema.sql:337-339`). A student can insert a row that is already `Approved`, with `approved_by` set to themselves. The HOD gate trigger only fires on update, so it is skipped. The leave then shows as approved with no caretaker action. **Partly done.**
- A student cannot create an outpass directly (staff-only insert). Done.
- Self-approval becomes trivial anyway through problem 1 (become admin, then approve).
- The HOD-first rule is enforced by trigger (`20260715090000_hod_role.sql:96-118`) — a good control. Done.

### 7. Phone app — **partly done**
- The APK loads `https://varun122134.github.io/dormflow/app/` (`capacitor.config.json:5`) and talks to `https://<project>.supabase.co`. Both are HTTPS. Done.
- `android/app/src/main/AndroidManifest.xml:11` sets `android:usesCleartextTraffic="true"`, which allows plain HTTP from the WebView. Not needed for this app. Partly done.
- Keys inside the APK: only the Supabase anon key, which is public by design and not a secret (no service role key in `dist`). Done.
- The APK runs remote code from GitHub Pages. Whoever can change that page can change what the installed app runs, without a new APK. This is an update-channel risk to note, not a leak.

### 8. Test logins — **missing**
From `create_test_users.sql` and `reset_all_passwords.sql` (both committed):
- `boyswarden@ucea.edu.in` / `Test@1234`
- `girlswarden@ucea.edu.in` / `Test@1234`
- `security@ucea.edu.in` / `Test@1234`
- `admin@ucea.edu.in` / `Test@1234`
- `312221104001@ucea.edu.in` / `Test@1234`
- `reset_all_passwords.sql` sets every existing user to `Test@1234`.

Note: those seed scripts use role names `boys_warden` / `girls_warden`, which the current `profiles_role_check` does not allow, so the profile updates in that file would fail on today's schema. The auth users and passwords would still be created.

I did not print any real key or password value from `.env`.

---

## Five things to fix first

1. **Lock the `role` column on `profiles`.** Split `profiles_update_self` into a rule that only allows personal fields, add a `before update` trigger that refuses any change to `role`, `is_approved`, `hostel_type` or `department` by the row owner, and revoke table-wide update. This closes the admin takeover.
2. **Remove the default passwords.** Delete the test accounts, delete `reset_all_passwords.sql` and `create_test_users.sql` from the repo and from git history, and set a new admin password. Also rotate the GitHub token in `backup/.git/config`.
3. **Tighten read rules.** Change `profiles_select`, `leaves_select` and `outpasses_select` from `using (true)` to self-or-staff, and restrict `mess_wallets` / `mess_wallet_transactions` to the owner or admin. Students should not see other students' phone numbers and leave reasons.
4. **Make the storage buckets private** (especially `attendance-snapshots`), serve files with short-lived signed links, and add the folder check back to the avatar write rule.
5. **Close the approval holes.** Force `approval_status = 'Pending'` and `approved_by = null` on student insert (use `with check` plus defaults), block `notifications` and `mess_attendance` open inserts, and check `is_approved` in the database, not only in the app.

Estimated effort: about 1 to 2 working days for items 1–5, plus testing with each role. Item 2 also needs a token rotation and a git history cleanup.

---

## What I could not check

- The live Supabase project settings: whether email confirmation is really off, which migrations were really run, and whether the buckets are public right now.
- Whether the test accounts still exist in the live database.
- The APK itself (I read the source and manifest, not a built APK).
