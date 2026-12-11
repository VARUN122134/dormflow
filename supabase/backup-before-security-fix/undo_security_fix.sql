-- =========================================================================
-- UNDO the security fix of 11 December 2026.
-- Run this only if the new rules break the app and you want the old state.
-- It restores every policy that the four 2026121109* migrations changed.
-- =========================================================================

-- ---------- 1. Remove the new triggers and helper functions ----------
drop trigger if exists profiles_guard_update on public.profiles;
drop trigger if exists leaves_guard_insert on public.leaves;
drop trigger if exists leaves_guard_update on public.leaves;

drop function if exists public.guard_profile_update();
drop function if exists public.guard_leave_insert();
drop function if exists public.guard_leave_update();
drop function if exists public.can_read_profile(uuid, text, text, text);
drop function if exists public.can_read_student(uuid);
drop function if exists public.is_approved_user();
drop function if exists public.auth_department();
drop function if exists public.auth_hostel();
drop function if exists public.auth_role();

-- ---------- 2. Restore handle_new_user (old version) ----------
create or replace function public.handle_new_user()
returns trigger
language plpgsql
security definer
set search_path = public
as $function$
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
$function$;

-- ---------- 3. PROFILES ----------
do $$
declare pol record;
begin
  for pol in (select policyname from pg_policies where schemaname='public' and tablename='profiles') loop
    execute format('drop policy %I on public.profiles', pol.policyname);
  end loop;
end $$;

create policy profiles_select on public.profiles
  for select to authenticated using (true);
create policy profiles_insert_self on public.profiles
  for insert to authenticated with check (auth.uid() = id);
create policy profiles_update_self on public.profiles
  for update to authenticated using (auth.uid() = id) with check (auth.uid() = id);
create policy profiles_update_admin on public.profiles
  for update to authenticated
  using ((select role from public.profiles where id = auth.uid()) = 'admin')
  with check ((select role from public.profiles where id = auth.uid()) = 'admin');
create policy profiles_update_staff on public.profiles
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
create policy profiles_update_hod on public.profiles
  for update using (
    role = 'student' and exists (
      select 1 from public.profiles me
      where me.id = auth.uid() and me.role = 'hod' and me.department = profiles.department
    )
  ) with check (
    role = 'student' and exists (
      select 1 from public.profiles me
      where me.id = auth.uid() and me.role = 'hod' and me.department = profiles.department
    )
  );
create policy profiles_delete_admin on public.profiles
  for delete to authenticated
  using ((select role from public.profiles where id = auth.uid()) = 'admin');

-- ---------- 4. LEAVES ----------
do $$
declare pol record;
begin
  for pol in (select policyname from pg_policies where schemaname='public' and tablename='leaves') loop
    execute format('drop policy %I on public.leaves', pol.policyname);
  end loop;
end $$;

create policy leaves_select on public.leaves
  for select to authenticated using (true);
create policy leaves_insert_self on public.leaves
  for insert to authenticated with check (auth.uid() = student_id);
create policy leaves_update_staff on public.leaves
  for update to authenticated
  using ((select role from public.profiles where id = auth.uid())
         in ('admin', 'boys_caretaker', 'girls_caretaker'))
  with check ((select role from public.profiles where id = auth.uid())
         in ('admin', 'boys_caretaker', 'girls_caretaker'));
create policy leaves_update_hod on public.leaves
  for update using (
    exists (
      select 1 from public.profiles me
      join public.profiles st on st.id = leaves.student_id
      where me.id = auth.uid() and me.role = 'hod'
        and st.role = 'student' and st.department = me.department
    )
  ) with check (
    exists (
      select 1 from public.profiles me
      join public.profiles st on st.id = leaves.student_id
      where me.id = auth.uid() and me.role = 'hod'
        and st.role = 'student' and st.department = me.department
    )
  );
create policy leaves_delete_self_pending on public.leaves
  for delete to authenticated
  using (auth.uid() = student_id and approval_status = 'Pending');

-- ---------- 5. OUTPASSES ----------
do $$
declare pol record;
begin
  for pol in (select policyname from pg_policies where schemaname='public' and tablename='outpasses') loop
    execute format('drop policy %I on public.outpasses', pol.policyname);
  end loop;
end $$;

create policy outpasses_select on public.outpasses
  for select to authenticated using (true);
create policy outpasses_insert_staff on public.outpasses
  for insert to authenticated
  with check ((select role from public.profiles where id = auth.uid())
              in ('admin', 'boys_caretaker', 'girls_caretaker', 'security'));
create policy outpasses_update_staff on public.outpasses
  for update to authenticated
  using ((select role from public.profiles where id = auth.uid())
         in ('admin', 'boys_caretaker', 'girls_caretaker', 'security'))
  with check ((select role from public.profiles where id = auth.uid())
         in ('admin', 'boys_caretaker', 'girls_caretaker', 'security'));

-- ---------- 6. ATTENDANCE ----------
do $$
declare pol record;
begin
  for pol in (select policyname from pg_policies where schemaname='public' and tablename='attendance') loop
    execute format('drop policy %I on public.attendance', pol.policyname);
  end loop;
end $$;

create policy attendance_select on public.attendance
  for select to authenticated
  using (
    student_id = auth.uid()
    or (select role from public.profiles where id = auth.uid())
       in ('admin', 'boys_caretaker', 'girls_caretaker', 'security', 'mess_incharge')
  );
create policy attendance_write_staff on public.attendance
  for insert to authenticated
  with check ((select role from public.profiles where id = auth.uid())
              in ('admin', 'boys_caretaker', 'girls_caretaker'));
create policy attendance_update_staff on public.attendance
  for update to authenticated
  using ((select role from public.profiles where id = auth.uid())
         in ('admin', 'boys_caretaker', 'girls_caretaker'))
  with check ((select role from public.profiles where id = auth.uid())
         in ('admin', 'boys_caretaker', 'girls_caretaker'));

-- ---------- 7. NOTIFICATIONS ----------
do $$
declare pol record;
begin
  for pol in (select policyname from pg_policies where schemaname='public' and tablename='notifications') loop
    execute format('drop policy %I on public.notifications', pol.policyname);
  end loop;
end $$;

create policy "Allow select notifications for self" on public.notifications
  for select to authenticated using (auth.uid() = user_id);
create policy "Allow insert notifications for authenticated" on public.notifications
  for insert to authenticated with check (true);
create policy "Allow update notifications for self" on public.notifications
  for update to authenticated using (auth.uid() = user_id);

-- ---------- 8. MESS ATTENDANCE ----------
do $$
declare pol record;
begin
  for pol in (select policyname from pg_policies where schemaname='public' and tablename='mess_attendance') loop
    execute format('drop policy %I on public.mess_attendance', pol.policyname);
  end loop;
end $$;

create policy "Allow select mess_attendance for authenticated" on public.mess_attendance
  for select to authenticated using (true);
create policy "Allow insert mess_attendance for mess staff" on public.mess_attendance
  for insert to authenticated with check (true);

-- ---------- 9. MESS WALLETS ----------
do $$
declare pol record;
begin
  for pol in (select policyname from pg_policies where schemaname='public' and tablename='mess_wallets') loop
    execute format('drop policy %I on public.mess_wallets', pol.policyname);
  end loop;
end $$;

create policy "Allow select mess_wallets for authenticated" on public.mess_wallets
  for select to authenticated using (true);
create policy "Allow insert mess_wallets for admin" on public.mess_wallets
  for insert to authenticated
  with check ((select role from public.profiles where id = auth.uid()) in ('admin', 'mess_incharge'));
create policy "Allow update mess_wallets for mess_incharge" on public.mess_wallets
  for update to authenticated
  using ((select role from public.profiles where id = auth.uid()) in ('admin', 'mess_incharge'));

do $$
declare pol record;
begin
  for pol in (select policyname from pg_policies where schemaname='public' and tablename='mess_wallet_transactions') loop
    execute format('drop policy %I on public.mess_wallet_transactions', pol.policyname);
  end loop;
end $$;

create policy "Allow select mess_wallet_transactions for authenticated" on public.mess_wallet_transactions
  for select to authenticated using (true);
create policy "Allow insert mess_wallet_transactions for mess_incharge" on public.mess_wallet_transactions
  for insert to authenticated
  with check ((select role from public.profiles where id = auth.uid()) in ('admin', 'mess_incharge'));

-- ---------- 10. MESS STOCK, USAGE, BILLS ----------
do $$
declare
  t text;
  pol record;
begin
  foreach t in array array[
    'mess_stock_items', 'mess_stock_purchases', 'mess_daily_usage',
    'mess_daily_usage_items', 'mess_daily_bills'
  ] loop
    for pol in (select policyname from pg_policies where schemaname='public' and tablename = t) loop
      execute format('drop policy %I on public.%I', pol.policyname, t);
    end loop;
    execute format(
      'create policy %I on public.%I for select to authenticated using (true)',
      'Allow select ' || t || ' for authenticated', t
    );
  end loop;
end $$;

create policy "Allow insert mess_stock_items for mess_incharge" on public.mess_stock_items
  for insert to authenticated
  with check ((select role from public.profiles where id = auth.uid()) in ('admin', 'mess_incharge'));
create policy "Allow update mess_stock_items for mess_incharge" on public.mess_stock_items
  for update to authenticated
  using ((select role from public.profiles where id = auth.uid()) in ('admin', 'mess_incharge'));
create policy "Allow insert mess_stock_purchases for mess_incharge" on public.mess_stock_purchases
  for insert to authenticated
  with check ((select role from public.profiles where id = auth.uid()) in ('admin', 'mess_incharge'));
create policy "Allow insert mess_daily_usage for mess_incharge" on public.mess_daily_usage
  for insert to authenticated
  with check ((select role from public.profiles where id = auth.uid()) in ('admin', 'mess_incharge'));
create policy "Allow insert mess_daily_usage_items for mess_incharge" on public.mess_daily_usage_items
  for insert to authenticated
  with check ((select role from public.profiles where id = auth.uid()) in ('admin', 'mess_incharge'));

-- ---------- 11. ROOM MAINTENANCE ----------
do $$
declare pol record;
begin
  for pol in (select policyname from pg_policies where schemaname='public' and tablename='room_maintenance') loop
    execute format('drop policy %I on public.room_maintenance', pol.policyname);
  end loop;
end $$;

create policy "Allow select room_maintenance for authenticated" on public.room_maintenance
  for select to authenticated using (true);
create policy "Allow insert room_maintenance for students" on public.room_maintenance
  for insert to authenticated with check (auth.uid() = student_id);
create policy "Allow update room_maintenance for admin" on public.room_maintenance
  for update to authenticated
  using (coalesce(auth.jwt() -> 'user_metadata' ->> 'role', '') = 'admin');
create policy "Allow update room_maintenance for caretakers" on public.room_maintenance
  for update to authenticated
  using (coalesce(auth.jwt() -> 'user_metadata' ->> 'role', '') in ('boys_caretaker', 'girls_caretaker'));

-- ---------- 12. EVENT ATTENDANCE ----------
do $$
declare pol record;
begin
  for pol in (select policyname from pg_policies where schemaname='public' and tablename='event_attendance') loop
    execute format('drop policy %I on public.event_attendance', pol.policyname);
  end loop;
end $$;

create policy "Allow select event_attendance for authenticated" on public.event_attendance
  for select to authenticated using (true);
create policy "Allow insert event_attendance for admin/caretaker" on public.event_attendance
  for insert to authenticated
  with check (coalesce(auth.jwt() -> 'user_metadata' ->> 'role', '') in ('admin', 'boys_caretaker', 'girls_caretaker'));

-- ---------- 13. STORAGE ----------
update storage.buckets set public = true where id = 'avatars';
update storage.buckets set public = false where id = 'attendance-snapshots';

drop policy if exists avatars_public_read on storage.objects;
drop policy if exists avatars_owner_write on storage.objects;
drop policy if exists avatars_owner_update on storage.objects;
drop policy if exists avatars_owner_delete on storage.objects;
drop policy if exists avatars_auth_write on storage.objects;
drop policy if exists snapshots_staff on storage.objects;
drop policy if exists attendance_snapshots_select_staff on storage.objects;
drop policy if exists attendance_snapshots_insert_staff on storage.objects;
drop policy if exists attendance_snapshots_update_staff on storage.objects;
drop policy if exists attendance_snapshots_delete_admin on storage.objects;

create policy avatars_public_read on storage.objects
  for select using (bucket_id = 'avatars');
create policy avatars_auth_write on storage.objects
  for all to authenticated
  using (bucket_id = 'avatars' and (storage.foldername(name))[1] = auth.uid()::text)
  with check (bucket_id = 'avatars' and (storage.foldername(name))[1] = auth.uid()::text);
create policy snapshots_staff on storage.objects
  for all to authenticated
  using (bucket_id = 'attendance-snapshots')
  with check (bucket_id = 'attendance-snapshots');
