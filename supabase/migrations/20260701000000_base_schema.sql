-- =========================================================================
-- DormFlow — Base Schema (core tables that were created by hand in the dashboard)
-- UCE IT Hostel Management System
--
-- This migration was reconstructed from the application code in src/, because
-- the original project was deleted and these tables were never in migrations.
-- Run order: this file runs first (20260701...), then dormflow_v4, mess_wallet,
-- the RLS fixes and complaints.
-- =========================================================================

create extension if not exists pgcrypto;

-- ─────────────────────────────────────────────────────────────────────────
-- 1. PROFILES  (one row per auth user)
-- ─────────────────────────────────────────────────────────────────────────
create table if not exists public.profiles (
  id              uuid primary key references auth.users(id) on delete cascade,
  email           text unique,
  name            text not null default '',
  role            text not null default 'student'
                  check (role in ('student', 'boys_caretaker', 'girls_caretaker', 'security', 'admin', 'mess_incharge')),
  gender          text check (gender in ('Male', 'Female', 'Other')),
  hostel_type     text check (hostel_type in ('Boys', 'Girls')),
  department      text,
  year            text,
  room_number     text,
  block_name      text,
  phone           text,
  guardian_name   text,
  guardian_phone  text,
  active_status   text not null default 'IN' check (active_status in ('IN', 'OUT', 'LEAVE')),
  is_approved     boolean not null default false,
  is_mess_member  boolean not null default false,
  avatar_url      text,
  created_at      timestamptz not null default now(),
  updated_at      timestamptz not null default now()
);

create index if not exists profiles_role_idx         on public.profiles (role);
create index if not exists profiles_hostel_idx       on public.profiles (hostel_type);
create index if not exists profiles_active_idx       on public.profiles (active_status);
create index if not exists profiles_is_mess_member_idx on public.profiles (is_mess_member);

-- ─────────────────────────────────────────────────────────────────────────
-- 2. LEAVES
-- ─────────────────────────────────────────────────────────────────────────
create table if not exists public.leaves (
  leave_id         text primary key default ('LV' || upper(substr(replace(gen_random_uuid()::text, '-', ''), 1, 12))),
  student_id       uuid not null references public.profiles(id) on delete cascade,
  type             text not null default 'General',
  reason           text,
  out_date         date,
  in_date          date,
  approval_status  text not null default 'Pending' check (approval_status in ('Pending', 'Approved', 'Rejected')),
  approved_by      uuid,
  approved_at      timestamptz,
  rejection_reason text,
  created_at       timestamptz not null default now()
);

create index if not exists leaves_student_idx  on public.leaves (student_id);
create index if not exists leaves_status_idx   on public.leaves (approval_status);
create index if not exists leaves_created_idx  on public.leaves (created_at desc);

-- ─────────────────────────────────────────────────────────────────────────
-- 3. OUTPASSES  (QR outpass made when a leave is approved)
-- ─────────────────────────────────────────────────────────────────────────
create table if not exists public.outpasses (
  pass_id        text primary key,
  leave_id       text references public.leaves(leave_id) on delete cascade,
  student_id     uuid not null references public.profiles(id) on delete cascade,
  qr_data        text not null,
  out_time       timestamptz,
  in_time        timestamptz,
  status         text not null default 'Active' check (status in ('Active', 'Used', 'Completed', 'Expired')),
  scanned_out_by uuid,
  scanned_in_by  uuid,
  created_at     timestamptz not null default now()
);

create unique index if not exists outpasses_leave_idx on public.outpasses (leave_id);
create index if not exists outpasses_student_idx on public.outpasses (student_id);
create index if not exists outpasses_status_idx  on public.outpasses (status);

-- ─────────────────────────────────────────────────────────────────────────
-- 4. ATTENDANCE  (daily hostel attendance)
-- ─────────────────────────────────────────────────────────────────────────
create table if not exists public.attendance (
  id           uuid primary key default gen_random_uuid(),
  date         date not null,
  student_id   uuid not null references public.profiles(id) on delete cascade,
  hostel_type  text not null check (hostel_type in ('Boys', 'Girls')),
  department   text,
  year         text,
  status       text not null default 'PRESENT' check (status in ('PRESENT', 'ABSENT', 'LEAVE')),
  marked_by    uuid,
  created_at   timestamptz not null default now(),
  unique (date, student_id)
);

create index if not exists attendance_date_idx   on public.attendance (date desc);
create index if not exists attendance_hostel_idx on public.attendance (date, hostel_type);

-- ─────────────────────────────────────────────────────────────────────────
-- 5. AUDIT_LOGS
-- ─────────────────────────────────────────────────────────────────────────
create table if not exists public.audit_logs (
  id          uuid primary key default gen_random_uuid(),
  action      text not null,
  actor_id    uuid references public.profiles(id) on delete set null,
  target_type text,
  target_id   text,
  details     text,
  created_at  timestamptz not null default now()
);

create index if not exists audit_logs_created_idx on public.audit_logs (created_at desc);

-- ─────────────────────────────────────────────────────────────────────────
-- 6. APP_CONFIG  (key/value system settings)
-- ─────────────────────────────────────────────────────────────────────────
create table if not exists public.app_config (
  key        text primary key,
  value      jsonb not null default '{}'::jsonb,
  updated_by uuid,
  updated_at timestamptz not null default now()
);

-- Default settings shown on Admin > Configuration
insert into public.app_config (key, value) values
  ('hostel_name', '"UCE Ariyalur Hostel"'::jsonb),
  ('contact_phone', '"+91 4329 200000"'::jsonb),
  ('contact_email', '"hostel@ucea.edu.in"'::jsonb),
  ('gate_out_timeout_hours', '"12"'::jsonb),
  ('app_title', '"UCE IT Hostel"'::jsonb)
on conflict (key) do nothing;

-- ─────────────────────────────────────────────────────────────────────────
-- 7. ANNOUNCEMENTS
-- ─────────────────────────────────────────────────────────────────────────
create table if not exists public.announcements (
  id         uuid primary key default gen_random_uuid(),
  title      text not null,
  content    text not null,
  author_id  uuid references public.profiles(id) on delete set null,
  type       text not null default 'announcement',
  event_date date,
  created_at timestamptz not null default now()
);

create index if not exists announcements_created_idx on public.announcements (created_at desc);

-- ─────────────────────────────────────────────────────────────────────────
-- 8. POLLS
-- ─────────────────────────────────────────────────────────────────────────
create table if not exists public.polls (
  id          uuid primary key default gen_random_uuid(),
  title       text not null,
  description text default '',
  created_by  uuid references public.profiles(id) on delete set null,
  expires_at  timestamptz,
  is_active   boolean not null default true,
  created_at  timestamptz not null default now()
);

create table if not exists public.poll_options (
  id          uuid primary key default gen_random_uuid(),
  poll_id     uuid not null references public.polls(id) on delete cascade,
  option_text text not null
);

create table if not exists public.poll_votes (
  id         uuid primary key default gen_random_uuid(),
  poll_id    uuid not null references public.polls(id) on delete cascade,
  option_id  uuid not null references public.poll_options(id) on delete cascade,
  student_id uuid not null references public.profiles(id) on delete cascade,
  created_at timestamptz not null default now(),
  unique (poll_id, student_id)
);

create index if not exists poll_options_poll_idx on public.poll_options (poll_id);
create index if not exists poll_votes_poll_idx   on public.poll_votes (poll_id);

-- ─────────────────────────────────────────────────────────────────────────
-- 9. MESS MENU + RATINGS
-- ─────────────────────────────────────────────────────────────────────────
create table if not exists public.mess_menu (
  id         uuid primary key default gen_random_uuid(),
  menu_date  date not null,
  meal_type  text not null,   -- morning_tea | breakfast | lunch | snacks | dinner (set by the app)
  items      text not null,
  created_by uuid references public.profiles(id) on delete set null,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  unique (menu_date, meal_type)
);

create table if not exists public.mess_ratings (
  id         uuid primary key default gen_random_uuid(),
  menu_id    uuid not null references public.mess_menu(id) on delete cascade,
  student_id uuid not null references public.profiles(id) on delete cascade,
  rating     int not null check (rating between 1 and 5),
  review     text,
  created_at timestamptz not null default now(),
  unique (menu_id, student_id)
);

create index if not exists mess_menu_date_idx  on public.mess_menu (menu_date desc);
create index if not exists mess_ratings_menu_idx on public.mess_ratings (menu_id);

-- ─────────────────────────────────────────────────────────────────────────
-- 10. updated_at trigger
-- ─────────────────────────────────────────────────────────────────────────
create or replace function public.set_updated_at()
returns trigger
language plpgsql
as $$
begin
  new.updated_at = now();
  return new;
end;
$$;

drop trigger if exists profiles_set_updated_at on public.profiles;
create trigger profiles_set_updated_at before update on public.profiles
  for each row execute function public.set_updated_at();

drop trigger if exists mess_menu_set_updated_at on public.mess_menu;
create trigger mess_menu_set_updated_at before update on public.mess_menu
  for each row execute function public.set_updated_at();

-- ─────────────────────────────────────────────────────────────────────────
-- 11. Auto-create a profile row when a user signs up
-- ─────────────────────────────────────────────────────────────────────────
create or replace function public.handle_new_user()
returns trigger
language plpgsql
security definer
set search_path = public
as $$
begin
  insert into public.profiles (
    id, email, name, role, gender, hostel_type, department, year,
    room_number, block_name, phone, guardian_name, guardian_phone,
    active_status, is_approved
  )
  values (
    new.id,
    new.email,
    coalesce(new.raw_user_meta_data->>'name', ''),
    coalesce(new.raw_user_meta_data->>'role', 'student'),
    new.raw_user_meta_data->>'gender',
    new.raw_user_meta_data->>'hostel_type',
    new.raw_user_meta_data->>'department',
    new.raw_user_meta_data->>'year',
    new.raw_user_meta_data->>'room_number',
    new.raw_user_meta_data->>'block_name',
    new.raw_user_meta_data->>'phone',
    new.raw_user_meta_data->>'guardian_name',
    new.raw_user_meta_data->>'guardian_phone',
    'IN',
    false
  )
  on conflict (id) do nothing;
  return new;
end;
$$;

drop trigger if exists on_auth_user_created on auth.users;
create trigger on_auth_user_created
  after insert on auth.users
  for each row execute function public.handle_new_user();

-- ─────────────────────────────────────────────────────────────────────────
-- 12. Row Level Security
-- ─────────────────────────────────────────────────────────────────────────
alter table public.profiles      enable row level security;
alter table public.leaves        enable row level security;
alter table public.outpasses     enable row level security;
alter table public.attendance    enable row level security;
alter table public.audit_logs    enable row level security;
alter table public.app_config    enable row level security;
alter table public.announcements enable row level security;
alter table public.polls         enable row level security;
alter table public.poll_options  enable row level security;
alter table public.poll_votes    enable row level security;
alter table public.mess_menu     enable row level security;
alter table public.mess_ratings  enable row level security;

-- profiles: policies on this table must NOT query profiles (that recurses).
drop policy if exists "profiles_select" on public.profiles;
create policy "profiles_select" on public.profiles
  for select to authenticated using (true);

drop policy if exists "profiles_insert_self" on public.profiles;
create policy "profiles_insert_self" on public.profiles
  for insert to authenticated with check (auth.uid() = id);

drop policy if exists "profiles_update_self" on public.profiles;
create policy "profiles_update_self" on public.profiles
  for update to authenticated
  using (auth.uid() = id)
  with check (auth.uid() = id);

drop policy if exists "profiles_update_admin" on public.profiles;
create policy "profiles_update_admin" on public.profiles
  for update to authenticated
  using ((select role from public.profiles where id = auth.uid()) = 'admin')
  with check ((select role from public.profiles where id = auth.uid()) = 'admin');

-- Staff must be able to change student status (gate check-out, room moves, approvals)
drop policy if exists "profiles_update_staff" on public.profiles;
create policy "profiles_update_staff" on public.profiles
  for update to authenticated
  using (
    role = 'student'
    and (select role from public.profiles where id = auth.uid())
        in ('admin', 'boys_caretaker', 'girls_caretaker', 'security', 'mess_incharge')
  )
  with check (
    role = 'student'
    and (select role from public.profiles where id = auth.uid())
        in ('admin', 'boys_caretaker', 'girls_caretaker', 'security', 'mess_incharge')
  );

drop policy if exists "profiles_delete_admin" on public.profiles;
create policy "profiles_delete_admin" on public.profiles
  for delete to authenticated
  using ((select role from public.profiles where id = auth.uid()) = 'admin');

-- leaves
drop policy if exists "leaves_select" on public.leaves;
create policy "leaves_select" on public.leaves
  for select to authenticated using (true);

drop policy if exists "leaves_insert_self" on public.leaves;
create policy "leaves_insert_self" on public.leaves
  for insert to authenticated with check (auth.uid() = student_id);

drop policy if exists "leaves_update_staff" on public.leaves;
create policy "leaves_update_staff" on public.leaves
  for update to authenticated
  using ((select role from public.profiles where id = auth.uid())
         in ('admin', 'boys_caretaker', 'girls_caretaker'))
  with check ((select role from public.profiles where id = auth.uid())
         in ('admin', 'boys_caretaker', 'girls_caretaker'));

-- outpasses
drop policy if exists "outpasses_select" on public.outpasses;
create policy "outpasses_select" on public.outpasses
  for select to authenticated using (true);

drop policy if exists "outpasses_insert_staff" on public.outpasses;
create policy "outpasses_insert_staff" on public.outpasses
  for insert to authenticated
  with check ((select role from public.profiles where id = auth.uid())
              in ('admin', 'boys_caretaker', 'girls_caretaker', 'security'));

drop policy if exists "outpasses_update_staff" on public.outpasses;
create policy "outpasses_update_staff" on public.outpasses
  for update to authenticated
  using ((select role from public.profiles where id = auth.uid())
         in ('admin', 'boys_caretaker', 'girls_caretaker', 'security'))
  with check ((select role from public.profiles where id = auth.uid())
         in ('admin', 'boys_caretaker', 'girls_caretaker', 'security'));

-- attendance
drop policy if exists "attendance_select" on public.attendance;
create policy "attendance_select" on public.attendance
  for select to authenticated using (true);

drop policy if exists "attendance_write_staff" on public.attendance;
create policy "attendance_write_staff" on public.attendance
  for insert to authenticated
  with check ((select role from public.profiles where id = auth.uid())
              in ('admin', 'boys_caretaker', 'girls_caretaker'));

drop policy if exists "attendance_update_staff" on public.attendance;
create policy "attendance_update_staff" on public.attendance
  for update to authenticated
  using ((select role from public.profiles where id = auth.uid())
         in ('admin', 'boys_caretaker', 'girls_caretaker'))
  with check ((select role from public.profiles where id = auth.uid())
         in ('admin', 'boys_caretaker', 'girls_caretaker'));

-- audit_logs
drop policy if exists "audit_logs_insert" on public.audit_logs;
create policy "audit_logs_insert" on public.audit_logs
  for insert to authenticated with check (auth.uid() = actor_id);

drop policy if exists "audit_logs_select_admin" on public.audit_logs;
create policy "audit_logs_select_admin" on public.audit_logs
  for select to authenticated
  using ((select role from public.profiles where id = auth.uid()) = 'admin');

-- app_config
drop policy if exists "app_config_select" on public.app_config;
create policy "app_config_select" on public.app_config
  for select to authenticated using (true);

drop policy if exists "app_config_write_admin" on public.app_config;
create policy "app_config_write_admin" on public.app_config
  for all to authenticated
  using ((select role from public.profiles where id = auth.uid()) = 'admin')
  with check ((select role from public.profiles where id = auth.uid()) = 'admin');

-- announcements
drop policy if exists "announcements_select" on public.announcements;
create policy "announcements_select" on public.announcements
  for select to authenticated using (true);

drop policy if exists "announcements_write_staff" on public.announcements;
create policy "announcements_write_staff" on public.announcements
  for all to authenticated
  using ((select role from public.profiles where id = auth.uid())
         in ('admin', 'boys_caretaker', 'girls_caretaker', 'mess_incharge'))
  with check ((select role from public.profiles where id = auth.uid())
         in ('admin', 'boys_caretaker', 'girls_caretaker', 'mess_incharge'));

-- polls
drop policy if exists "polls_select" on public.polls;
create policy "polls_select" on public.polls
  for select to authenticated using (true);

drop policy if exists "polls_write_staff" on public.polls;
create policy "polls_write_staff" on public.polls
  for all to authenticated
  using ((select role from public.profiles where id = auth.uid())
         in ('admin', 'boys_caretaker', 'girls_caretaker'))
  with check ((select role from public.profiles where id = auth.uid())
         in ('admin', 'boys_caretaker', 'girls_caretaker'));

drop policy if exists "poll_options_select" on public.poll_options;
create policy "poll_options_select" on public.poll_options
  for select to authenticated using (true);

drop policy if exists "poll_options_write_staff" on public.poll_options;
create policy "poll_options_write_staff" on public.poll_options
  for all to authenticated
  using ((select role from public.profiles where id = auth.uid())
         in ('admin', 'boys_caretaker', 'girls_caretaker'))
  with check ((select role from public.profiles where id = auth.uid())
         in ('admin', 'boys_caretaker', 'girls_caretaker'));

drop policy if exists "poll_votes_select" on public.poll_votes;
create policy "poll_votes_select" on public.poll_votes
  for select to authenticated using (true);

drop policy if exists "poll_votes_insert_self" on public.poll_votes;
create policy "poll_votes_insert_self" on public.poll_votes
  for insert to authenticated with check (auth.uid() = student_id);

-- mess_menu (overridden by 20260704200000 and 20260705120000)
drop policy if exists "mess_menu_select" on public.mess_menu;
create policy "mess_menu_select" on public.mess_menu
  for select to authenticated using (true);

-- mess_ratings
drop policy if exists "mess_ratings_select" on public.mess_ratings;
create policy "mess_ratings_select" on public.mess_ratings
  for select to authenticated using (true);

drop policy if exists "mess_ratings_insert_self" on public.mess_ratings;
create policy "mess_ratings_insert_self" on public.mess_ratings
  for insert to authenticated with check (auth.uid() = student_id);

drop policy if exists "mess_ratings_update_self" on public.mess_ratings;
create policy "mess_ratings_update_self" on public.mess_ratings
  for update to authenticated
  using (auth.uid() = student_id)
  with check (auth.uid() = student_id);

-- ─────────────────────────────────────────────────────────────────────────
-- 13. Data API grants (RLS still limits what each user sees)
-- ─────────────────────────────────────────────────────────────────────────
grant usage on schema public to anon, authenticated;
grant select, insert, update, delete on all tables in schema public to authenticated;
grant select on public.announcements, public.mess_menu, public.polls, public.poll_options to anon;

-- ─────────────────────────────────────────────────────────────────────────
-- 14. Storage buckets
-- ─────────────────────────────────────────────────────────────────────────
insert into storage.buckets (id, name, public)
values ('avatars', 'avatars', true)
on conflict (id) do nothing;

insert into storage.buckets (id, name, public)
values ('attendance-snapshots', 'attendance-snapshots', false)
on conflict (id) do nothing;

drop policy if exists "avatars_public_read" on storage.objects;
create policy "avatars_public_read" on storage.objects
  for select using (bucket_id = 'avatars');

drop policy if exists "avatars_auth_write" on storage.objects;
create policy "avatars_auth_write" on storage.objects
  for all to authenticated
  using (bucket_id = 'avatars' and (storage.foldername(name))[1] = auth.uid()::text)
  with check (bucket_id = 'avatars' and (storage.foldername(name))[1] = auth.uid()::text);

drop policy if exists "snapshots_staff" on storage.objects;
create policy "snapshots_staff" on storage.objects
  for all to authenticated
  using (bucket_id = 'attendance-snapshots')
  with check (bucket_id = 'attendance-snapshots');

-- ─────────────────────────────────────────────────────────────────────────
-- 15. Admin RPC helpers used by the admin panel
-- ─────────────────────────────────────────────────────────────────────────
create or replace function public.admin_delete_user(user_id uuid)
returns void
language plpgsql
security definer
set search_path = public
as $$
begin
  if (select role from public.profiles where id = auth.uid()) <> 'admin' then
    raise exception 'Only an admin can delete a user';
  end if;
  delete from auth.users where id = user_id;
end;
$$;

create or replace function public.admin_reset_password(user_id uuid, new_password text)
returns void
language plpgsql
security definer
set search_path = public, extensions
as $$
begin
  if (select role from public.profiles where id = auth.uid()) <> 'admin' then
    raise exception 'Only an admin can reset a password';
  end if;
  update auth.users
     set encrypted_password = extensions.crypt(new_password, extensions.gen_salt('bf')),
         updated_at = now()
   where id = user_id;
end;
$$;

revoke all on function public.admin_delete_user(uuid) from public, anon;
revoke all on function public.admin_reset_password(uuid, text) from public, anon;
grant execute on function public.admin_delete_user(uuid) to authenticated;
grant execute on function public.admin_reset_password(uuid, text) to authenticated;
