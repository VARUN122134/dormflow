-- =========================================================================
-- DormFlow — security fix 4 of 4
-- Storage: attendance snapshots are private, avatar writes are folder-scoped
--
-- Safe to run after 20261211092000_scope_open_tables.sql.
-- =========================================================================

-- ─────────────────────────────────────────────────────────────────────────
-- 1. attendance-snapshots must be private (some older files made it public)
-- ─────────────────────────────────────────────────────────────────────────
insert into storage.buckets (id, name, public)
values ('attendance-snapshots', 'attendance-snapshots', false)
on conflict (id) do update set public = false;

do $$
declare pol record;
begin
  for pol in (
    select policyname from pg_policies
    where schemaname = 'storage' and tablename = 'objects'
      and (policyname like '%snapshot%' or policyname like '%attendance_snapshot%')
  ) loop
    execute format('drop policy %I on storage.objects', pol.policyname);
  end loop;
end $$;

-- Caretakers and admins work with the snapshots. Other users get nothing,
-- even if they have the bucket path.
create policy attendance_snapshots_select_staff on storage.objects
  for select to authenticated
  using (
    bucket_id = 'attendance-snapshots'
    and public.auth_role() in ('admin', 'boys_caretaker', 'girls_caretaker')
  );

create policy attendance_snapshots_insert_staff on storage.objects
  for insert to authenticated
  with check (
    bucket_id = 'attendance-snapshots'
    and public.auth_role() in ('admin', 'boys_caretaker', 'girls_caretaker')
  );

create policy attendance_snapshots_update_staff on storage.objects
  for update to authenticated
  using (
    bucket_id = 'attendance-snapshots'
    and public.auth_role() in ('admin', 'boys_caretaker', 'girls_caretaker')
  )
  with check (
    bucket_id = 'attendance-snapshots'
    and public.auth_role() in ('admin', 'boys_caretaker', 'girls_caretaker')
  );

create policy attendance_snapshots_delete_admin on storage.objects
  for delete to authenticated
  using (bucket_id = 'attendance-snapshots' and public.auth_role() = 'admin');

-- ─────────────────────────────────────────────────────────────────────────
-- 2. Avatars: public read (the photo shows inside the app), but a user may
--    only write inside their own folder. Removes the loose v5 rule.
-- ─────────────────────────────────────────────────────────────────────────
do $$
declare pol record;
begin
  for pol in (
    select policyname from pg_policies
    where schemaname = 'storage' and tablename = 'objects'
      and policyname like 'avatars_%'
  ) loop
    execute format('drop policy %I on storage.objects', pol.policyname);
  end loop;
end $$;

create policy avatars_public_read on storage.objects
  for select
  using (bucket_id = 'avatars');

create policy avatars_owner_write on storage.objects
  for insert to authenticated
  with check (
    bucket_id = 'avatars'
    and (storage.foldername(name))[1] = auth.uid()::text
  );

create policy avatars_owner_update on storage.objects
  for update to authenticated
  using (
    bucket_id = 'avatars'
    and (storage.foldername(name))[1] = auth.uid()::text
  )
  with check (
    bucket_id = 'avatars'
    and (storage.foldername(name))[1] = auth.uid()::text
  );

create policy avatars_owner_delete on storage.objects
  for delete to authenticated
  using (
    bucket_id = 'avatars'
    and (storage.foldername(name))[1] = auth.uid()::text
  );
