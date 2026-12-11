-- =========================================================================
-- DormFlow — security fix 3 of 4
-- Close the remaining wide-open read and write rules
--
-- Covers: attendance, notifications, mess attendance, mess wallets, mess
-- stock and bills, room maintenance, event attendance.
--
-- Safe to run after 20261211091000_leave_workflow_lock.sql.
-- =========================================================================

-- ─────────────────────────────────────────────────────────────────────────
-- 1. ATTENDANCE — self or staff of the same hostel
-- ─────────────────────────────────────────────────────────────────────────
do $$
declare pol record;
begin
  for pol in (select policyname from pg_policies where schemaname = 'public' and tablename = 'attendance') loop
    execute format('drop policy %I on public.attendance', pol.policyname);
  end loop;
end $$;

alter table public.attendance enable row level security;

create policy attendance_select_scoped on public.attendance
  for select to authenticated
  using (student_id = auth.uid() or public.can_read_student(student_id));

create policy attendance_insert_staff on public.attendance
  for insert to authenticated
  with check (
    public.auth_role() = 'admin'
    or (
      public.auth_role() in ('boys_caretaker', 'girls_caretaker')
      and hostel_type = public.auth_hostel()
    )
  );

create policy attendance_update_staff on public.attendance
  for update to authenticated
  using (
    public.auth_role() = 'admin'
    or (
      public.auth_role() in ('boys_caretaker', 'girls_caretaker')
      and hostel_type = public.auth_hostel()
    )
  )
  with check (
    public.auth_role() = 'admin'
    or (
      public.auth_role() in ('boys_caretaker', 'girls_caretaker')
      and hostel_type = public.auth_hostel()
    )
  );

-- ─────────────────────────────────────────────────────────────────────────
-- 2. NOTIFICATIONS — only staff or the owner may create one
-- ─────────────────────────────────────────────────────────────────────────
do $$
declare pol record;
begin
  for pol in (select policyname from pg_policies where schemaname = 'public' and tablename = 'notifications') loop
    execute format('drop policy %I on public.notifications', pol.policyname);
  end loop;
end $$;

alter table public.notifications enable row level security;

create policy notifications_select_self on public.notifications
  for select to authenticated
  using (user_id = auth.uid());

create policy notifications_insert_staff_or_self on public.notifications
  for insert to authenticated
  with check (
    user_id = auth.uid()
    or public.auth_role() in ('admin', 'boys_caretaker', 'girls_caretaker', 'security', 'mess_incharge')
  );

create policy notifications_update_self on public.notifications
  for update to authenticated
  using (user_id = auth.uid())
  with check (user_id = auth.uid());

-- ─────────────────────────────────────────────────────────────────────────
-- 3. MESS ATTENDANCE — was insertable by any signed-in user
-- ─────────────────────────────────────────────────────────────────────────
do $$
declare pol record;
begin
  for pol in (select policyname from pg_policies where schemaname = 'public' and tablename = 'mess_attendance') loop
    execute format('drop policy %I on public.mess_attendance', pol.policyname);
  end loop;
end $$;

alter table public.mess_attendance enable row level security;

create policy mess_attendance_select_scoped on public.mess_attendance
  for select to authenticated
  using (
    student_id = auth.uid()
    or public.auth_role() in ('admin', 'mess_incharge')
    or public.can_read_student(student_id)
  );

create policy mess_attendance_insert_staff on public.mess_attendance
  for insert to authenticated
  with check (public.auth_role() in ('admin', 'mess_incharge'));

-- ─────────────────────────────────────────────────────────────────────────
-- 4. MESS WALLETS — only the owner, admin or mess incharge
-- ─────────────────────────────────────────────────────────────────────────
do $$
declare pol record;
begin
  for pol in (select policyname from pg_policies where schemaname = 'public' and tablename = 'mess_wallets') loop
    execute format('drop policy %I on public.mess_wallets', pol.policyname);
  end loop;
end $$;

alter table public.mess_wallets enable row level security;

create policy mess_wallets_select_scoped on public.mess_wallets
  for select to authenticated
  using (student_id = auth.uid() or public.auth_role() in ('admin', 'mess_incharge'));

create policy mess_wallets_insert_staff on public.mess_wallets
  for insert to authenticated
  with check (public.auth_role() in ('admin', 'mess_incharge'));

create policy mess_wallets_update_staff on public.mess_wallets
  for update to authenticated
  using (public.auth_role() in ('admin', 'mess_incharge'))
  with check (public.auth_role() in ('admin', 'mess_incharge'));

do $$
declare pol record;
begin
  for pol in (select policyname from pg_policies where schemaname = 'public' and tablename = 'mess_wallet_transactions') loop
    execute format('drop policy %I on public.mess_wallet_transactions', pol.policyname);
  end loop;
end $$;

alter table public.mess_wallet_transactions enable row level security;

create policy mess_wallet_transactions_select_scoped on public.mess_wallet_transactions
  for select to authenticated
  using (student_id = auth.uid() or public.auth_role() in ('admin', 'mess_incharge'));

create policy mess_wallet_transactions_insert_staff on public.mess_wallet_transactions
  for insert to authenticated
  with check (public.auth_role() in ('admin', 'mess_incharge'));

-- ─────────────────────────────────────────────────────────────────────────
-- 5. MESS STOCK, USAGE AND BILLS — staff only (no student screen uses them)
-- ─────────────────────────────────────────────────────────────────────────
do $$
declare
  t text;
  pol record;
begin
  foreach t in array array[
    'mess_stock_items',
    'mess_stock_purchases',
    'mess_daily_usage',
    'mess_daily_usage_items',
    'mess_daily_bills'
  ] loop
    for pol in (select policyname from pg_policies where schemaname = 'public' and tablename = t) loop
      execute format('drop policy %I on public.%I', pol.policyname, t);
    end loop;

    execute format('alter table public.%I enable row level security', t);

    execute format(
      'create policy %I on public.%I for select to authenticated using (public.auth_role() in (''admin'', ''mess_incharge''))',
      t || '_select_staff', t
    );
    execute format(
      'create policy %I on public.%I for insert to authenticated with check (public.auth_role() in (''admin'', ''mess_incharge''))',
      t || '_insert_staff', t
    );
    execute format(
      'create policy %I on public.%I for update to authenticated using (public.auth_role() in (''admin'', ''mess_incharge'')) with check (public.auth_role() in (''admin'', ''mess_incharge''))',
      t || '_update_staff', t
    );
  end loop;
end $$;

-- ─────────────────────────────────────────────────────────────────────────
-- 6. ROOM MAINTENANCE — own request, or staff of the same hostel
-- ─────────────────────────────────────────────────────────────────────────
do $$
declare pol record;
begin
  for pol in (select policyname from pg_policies where schemaname = 'public' and tablename = 'room_maintenance') loop
    execute format('drop policy %I on public.room_maintenance', pol.policyname);
  end loop;
end $$;

alter table public.room_maintenance enable row level security;

create policy room_maintenance_select_scoped on public.room_maintenance
  for select to authenticated
  using (student_id = auth.uid() or public.can_read_student(student_id));

create policy room_maintenance_insert_self on public.room_maintenance
  for insert to authenticated
  with check (auth.uid() = student_id);

create policy room_maintenance_update_staff on public.room_maintenance
  for update to authenticated
  using (
    public.auth_role() = 'admin'
    or (
      public.auth_role() in ('boys_caretaker', 'girls_caretaker')
      and public.can_read_student(student_id)
    )
  )
  with check (
    public.auth_role() = 'admin'
    or (
      public.auth_role() in ('boys_caretaker', 'girls_caretaker')
      and public.can_read_student(student_id)
    )
  );

-- ─────────────────────────────────────────────────────────────────────────
-- 7. EVENT ATTENDANCE — own row or staff
-- ─────────────────────────────────────────────────────────────────────────
do $$
declare pol record;
begin
  for pol in (select policyname from pg_policies where schemaname = 'public' and tablename = 'event_attendance') loop
    execute format('drop policy %I on public.event_attendance', pol.policyname);
  end loop;
end $$;

alter table public.event_attendance enable row level security;

create policy event_attendance_select_scoped on public.event_attendance
  for select to authenticated
  using (student_id = auth.uid() or public.can_read_student(student_id));

create policy event_attendance_insert_staff on public.event_attendance
  for insert to authenticated
  with check (public.auth_role() in ('admin', 'boys_caretaker', 'girls_caretaker'));
