-- ============================================================
-- HOD role + department special period
-- Each department (CSE, ECE, EEE, MECH, CIVIL) can have one HOD.
-- During a special period a leave needs HOD approval before the
-- caretaker can approve it.
-- ============================================================

-- 1. Allow the new role
alter table public.profiles drop constraint if exists profiles_role_check;
alter table public.profiles
  add constraint profiles_role_check
  check (role in ('student', 'boys_caretaker', 'girls_caretaker', 'security', 'admin', 'mess_incharge', 'hod'));

-- 2. One HOD per department
create unique index if not exists profiles_one_hod_per_department
  on public.profiles (department) where role = 'hod';

-- 3. Special period switch per department
create table if not exists public.department_settings (
  department      text primary key,
  special_period  boolean not null default false,
  updated_by      uuid references public.profiles (id) on delete set null,
  updated_at      timestamptz not null default now()
);

insert into public.department_settings (department)
values ('CSE'), ('ECE'), ('EEE'), ('MECH'), ('CIVIL')
on conflict (department) do nothing;

alter table public.department_settings enable row level security;

drop policy if exists department_settings_select on public.department_settings;
create policy department_settings_select on public.department_settings
  for select using (auth.uid() is not null);

drop policy if exists department_settings_write_hod on public.department_settings;
create policy department_settings_write_hod on public.department_settings
  for update
  using (
    exists (select 1 from public.profiles p
            where p.id = auth.uid() and p.role = 'hod' and p.department = department_settings.department)
    or exists (select 1 from public.profiles p where p.id = auth.uid() and p.role = 'admin')
  )
  with check (
    exists (select 1 from public.profiles p
            where p.id = auth.uid() and p.role = 'hod' and p.department = department_settings.department)
    or exists (select 1 from public.profiles p where p.id = auth.uid() and p.role = 'admin')
  );

-- 4. HOD decision on a leave
alter table public.leaves add column if not exists hod_status     text default 'Pending';
alter table public.leaves add column if not exists hod_approved_by uuid references public.profiles (id) on delete set null;
alter table public.leaves add column if not exists hod_approved_at timestamptz;
alter table public.leaves add column if not exists hod_remark      text;

alter table public.leaves drop constraint if exists leaves_hod_status_check;
alter table public.leaves
  add constraint leaves_hod_status_check
  check (hod_status in ('Pending', 'Approved', 'Rejected'));

-- 5. Helpers
create or replace function public.hod_special_period_active(p_department text)
returns boolean
language sql
stable
security definer
set search_path = public
as $$
  select coalesce((select ds.special_period from public.department_settings ds
                   where ds.department = p_department), false);
$$;

create or replace function public.leave_needs_hod(p_leave_id text)
returns boolean
language sql
stable
security definer
set search_path = public
as $$
  select coalesce(public.hod_special_period_active(p.department), false)
  from public.leaves l
  join public.profiles p on p.id = l.student_id
  where l.leave_id = p_leave_id;
$$;

-- 6. Block a caretaker approval that skips the HOD
create or replace function public.enforce_hod_before_approval()
returns trigger
language plpgsql
security definer
set search_path = public
as $$
declare
  v_dept          text;
  v_special       boolean;
  v_actor_role    text;
begin
  if new.approval_status = 'Approved' and coalesce(old.approval_status, '') <> 'Approved' then
    select department into v_dept from public.profiles where id = new.student_id;
    v_special := public.hod_special_period_active(v_dept);
    select role into v_actor_role from public.profiles where id = auth.uid();

    if v_special
       and coalesce(new.hod_status, 'Pending') <> 'Approved'
       and coalesce(v_actor_role, '') <> 'admin' then
      raise exception 'Special period is on for %. The HOD must approve this request first.', v_dept;
    end if;
  end if;
  return new;
end;
$$;

drop trigger if exists leaves_hod_gate on public.leaves;
create trigger leaves_hod_gate
  before update on public.leaves
  for each row execute function public.enforce_hod_before_approval();

-- 7. Row level security for HOD
drop policy if exists leaves_update_hod on public.leaves;
create policy leaves_update_hod on public.leaves
  for update
  using (
    exists (select 1 from public.profiles me
            join public.profiles st on st.id = leaves.student_id
            where me.id = auth.uid() and me.role = 'hod'
              and st.role = 'student' and st.department = me.department)
  )
  with check (
    exists (select 1 from public.profiles me
            join public.profiles st on st.id = leaves.student_id
            where me.id = auth.uid() and me.role = 'hod'
              and st.role = 'student' and st.department = me.department)
  );

drop policy if exists profiles_update_hod on public.profiles;
create policy profiles_update_hod on public.profiles
  for update
  using (
    role = 'student'
    and exists (select 1 from public.profiles me
                where me.id = auth.uid() and me.role = 'hod' and me.department = profiles.department)
  )
  with check (
    role = 'student'
    and exists (select 1 from public.profiles me
                where me.id = auth.uid() and me.role = 'hod' and me.department = profiles.department)
  );
