-- =========================================================================
-- DormFlow — security fix 2 of 4
-- Leave and outpass rules: no self-approval, no approved insert, scoped reads
--
-- Safe to run after 20261211090000_security_helpers_and_role_lock.sql.
-- =========================================================================

-- ─────────────────────────────────────────────────────────────────────────
-- 1. Guards
-- ─────────────────────────────────────────────────────────────────────────

-- A student insert must always start as Pending, with no approver.
create or replace function public.guard_leave_insert()
returns trigger
language plpgsql
security definer
set search_path = public
as $$
begin
  if auth.uid() is null then
    return new;
  end if;

  if public.auth_role() = 'student' then
    if new.approval_status is distinct from 'Pending'
       or new.approved_by is not null
       or coalesce(new.hod_status, 'Pending') <> 'Pending' then
      raise exception 'A leave request must be submitted as Pending'
        using errcode = '42501';
    end if;
  end if;

  return new;
end;
$$;

drop trigger if exists leaves_guard_insert on public.leaves;
create trigger leaves_guard_insert
  before insert on public.leaves
  for each row execute function public.guard_leave_insert();

-- Status changes belong to the approver's role only.
create or replace function public.guard_leave_update()
returns trigger
language plpgsql
security definer
set search_path = public
as $$
declare
  v_role text;
begin
  if auth.uid() is null then
    return new;
  end if;

  v_role := public.auth_role();

  if new.leave_id is distinct from old.leave_id
     or new.student_id is distinct from old.student_id then
    raise exception 'A leave request cannot be moved to another student'
      using errcode = '42501';
  end if;

  if v_role <> 'admin' then
    if new.approval_status is distinct from old.approval_status then
      if v_role not in ('boys_caretaker', 'girls_caretaker', 'hod') then
        raise exception 'Only a caretaker or an admin can approve or reject a leave'
          using errcode = '42501';
      end if;
      -- A HOD clears the leave; the caretaker gives the final approval.
      if v_role = 'hod' and new.approval_status = 'Approved' then
        raise exception 'The HOD clears the leave; the caretaker approves it'
          using errcode = '42501';
      end if;
      if new.approval_status = 'Approved'
         and new.approved_by is not null
         and new.approved_by = new.student_id then
        raise exception 'A student cannot approve their own leave'
          using errcode = '42501';
      end if;
    end if;

    if new.hod_status is distinct from old.hod_status and v_role <> 'hod' then
      raise exception 'Only the HOD can change the HOD decision'
        using errcode = '42501';
    end if;

    if new.approved_by is not null and new.approved_by = new.student_id then
      raise exception 'A student cannot approve their own leave'
        using errcode = '42501';
    end if;
  end if;

  return new;
end;
$$;

drop trigger if exists leaves_guard_update on public.leaves;
create trigger leaves_guard_update
  before update on public.leaves
  for each row execute function public.guard_leave_update();

-- ─────────────────────────────────────────────────────────────────────────
-- 2. Rebuild leave policies
-- ─────────────────────────────────────────────────────────────────────────
do $$
declare pol record;
begin
  for pol in (select policyname from pg_policies where schemaname = 'public' and tablename = 'leaves') loop
    execute format('drop policy %I on public.leaves', pol.policyname);
  end loop;
end $$;

alter table public.leaves enable row level security;

create policy leaves_select_scoped on public.leaves
  for select to authenticated
  using (student_id = auth.uid() or public.can_read_student(student_id));

create policy leaves_insert_self on public.leaves
  for insert to authenticated
  with check (
    auth.uid() = student_id
    and public.auth_role() = 'student'
    and public.is_approved_user()
    and approval_status = 'Pending'
    and approved_by is null
    and coalesce(hod_status, 'Pending') = 'Pending'
  );

create policy leaves_insert_admin on public.leaves
  for insert to authenticated
  with check (public.auth_role() = 'admin');

-- A student may edit a request only while it is still Pending, and the edit
-- must keep it Pending.
create policy leaves_update_self_pending on public.leaves
  for update to authenticated
  using (auth.uid() = student_id and approval_status = 'Pending')
  with check (
    auth.uid() = student_id
    and approval_status = 'Pending'
    and approved_by is null
    and coalesce(hod_status, 'Pending') = 'Pending'
  );

create policy leaves_update_staff on public.leaves
  for update to authenticated
  using (
    public.auth_role() in ('admin', 'boys_caretaker', 'girls_caretaker', 'hod')
    and public.can_read_student(student_id)
  )
  with check (
    public.auth_role() in ('admin', 'boys_caretaker', 'girls_caretaker', 'hod')
    and public.can_read_student(student_id)
  );

create policy leaves_delete_self_pending on public.leaves
  for delete to authenticated
  using (auth.uid() = student_id and approval_status = 'Pending');

create policy leaves_delete_admin on public.leaves
  for delete to authenticated
  using (public.auth_role() = 'admin');

-- ─────────────────────────────────────────────────────────────────────────
-- 3. Rebuild outpass policies
-- ─────────────────────────────────────────────────────────────────────────
do $$
declare pol record;
begin
  for pol in (select policyname from pg_policies where schemaname = 'public' and tablename = 'outpasses') loop
    execute format('drop policy %I on public.outpasses', pol.policyname);
  end loop;
end $$;

alter table public.outpasses enable row level security;

create policy outpasses_select_scoped on public.outpasses
  for select to authenticated
  using (student_id = auth.uid() or public.can_read_student(student_id));

create policy outpasses_insert_staff on public.outpasses
  for insert to authenticated
  with check (
    public.auth_role() in ('admin', 'boys_caretaker', 'girls_caretaker', 'security')
    and public.can_read_student(student_id)
  );

create policy outpasses_update_staff on public.outpasses
  for update to authenticated
  using (
    public.auth_role() in ('admin', 'boys_caretaker', 'girls_caretaker', 'security')
    and public.can_read_student(student_id)
  )
  with check (
    public.auth_role() in ('admin', 'boys_caretaker', 'girls_caretaker', 'security')
    and public.can_read_student(student_id)
  );

create policy outpasses_delete_admin on public.outpasses
  for delete to authenticated
  using (public.auth_role() = 'admin');
