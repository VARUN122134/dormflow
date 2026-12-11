-- =========================================================================
-- DormFlow — security fix 1 of 4
-- Role lock + helper functions + scoped profile reads
--
-- Fixes: any signed-in user could change their own profiles.role and make
-- themselves admin. Now the database refuses role / approval / hostel /
-- department / email / active-status changes unless an admin does it.
--
-- Safe to run once, after 20260715090000_hod_role.sql.
-- =========================================================================

-- ─────────────────────────────────────────────────────────────────────────
-- 1. Helper functions (SECURITY DEFINER so they can read profiles without
--    causing an RLS recursion)
-- ─────────────────────────────────────────────────────────────────────────
create or replace function public.auth_role()
returns text
language sql
stable
security definer
set search_path = public
as $$
  select p.role from public.profiles p where p.id = auth.uid();
$$;

create or replace function public.auth_hostel()
returns text
language sql
stable
security definer
set search_path = public
as $$
  select coalesce(
    p.hostel_type,
    case p.role
      when 'boys_caretaker' then 'Boys'
      when 'girls_caretaker' then 'Girls'
      else null
    end
  )
  from public.profiles p
  where p.id = auth.uid();
$$;

create or replace function public.auth_department()
returns text
language sql
stable
security definer
set search_path = public
as $$
  select p.department from public.profiles p where p.id = auth.uid();
$$;

create or replace function public.is_approved_user()
returns boolean
language sql
stable
security definer
set search_path = public
as $$
  select coalesce((select p.is_approved from public.profiles p where p.id = auth.uid()), false);
$$;

-- Can the current user read this student's leave / outpass / attendance row?
create or replace function public.can_read_student(p_student_id uuid)
returns boolean
language sql
stable
security definer
set search_path = public
as $$
  select exists (
    select 1
    from public.profiles me
    join public.profiles st on st.id = p_student_id
    where me.id = auth.uid()
      and coalesce(me.is_approved, false)
      and (
        me.role in ('admin', 'security')
        or (
          me.role in ('boys_caretaker', 'girls_caretaker')
          and st.role = 'student'
          and st.hostel_type = coalesce(
            me.hostel_type,
            case me.role when 'boys_caretaker' then 'Boys' else 'Girls' end
          )
        )
        or (
          me.role = 'hod'
          and st.role = 'student'
          and st.department = me.department
        )
      )
  );
$$;

-- Can the current user read this profile row?
create or replace function public.can_read_profile(
  p_id uuid,
  p_role text,
  p_hostel text,
  p_department text
)
returns boolean
language sql
stable
security definer
set search_path = public
as $$
  select
    p_id = auth.uid()
    or exists (
      select 1
      from public.profiles me
      where me.id = auth.uid()
        and coalesce(me.is_approved, false)
        and (
          me.role = 'admin'
          or (me.role in ('security', 'mess_incharge') and p_role = 'student')
          or (
            me.role in ('boys_caretaker', 'girls_caretaker')
            and p_role = 'student'
            and p_hostel = coalesce(
              me.hostel_type,
              case me.role when 'boys_caretaker' then 'Boys' else 'Girls' end
            )
          )
          or (me.role = 'hod' and p_role = 'student' and p_department = me.department)
        )
    );
$$;

revoke all on function public.auth_role() from public, anon;
revoke all on function public.auth_hostel() from public, anon;
revoke all on function public.auth_department() from public, anon;
revoke all on function public.is_approved_user() from public, anon;
revoke all on function public.can_read_student(uuid) from public, anon;
revoke all on function public.can_read_profile(uuid, text, text, text) from public, anon;

grant execute on function public.auth_role() to authenticated;
grant execute on function public.auth_hostel() to authenticated;
grant execute on function public.auth_department() to authenticated;
grant execute on function public.is_approved_user() to authenticated;
grant execute on function public.can_read_student(uuid) to authenticated;
grant execute on function public.can_read_profile(uuid, text, text, text) to authenticated;

-- ─────────────────────────────────────────────────────────────────────────
-- 2. New sign-ups always become a plain, unapproved student.
--    The role is no longer taken from client sign-up metadata.
--    An admin sets staff roles later in Admin > Users.
-- ─────────────────────────────────────────────────────────────────────────
create or replace function public.handle_new_user()
returns trigger
language plpgsql
security definer
set search_path = public
as $$
declare
  meta jsonb := coalesce(new.raw_user_meta_data, '{}'::jsonb);
begin
  insert into public.profiles (
    id, email, name, role, gender, hostel_type, department, year,
    room_number, block_name, phone, guardian_name, guardian_phone,
    active_status, is_approved
  )
  values (
    new.id,
    new.email,
    coalesce(meta ->> 'name', ''),
    'student',                         -- never trust the client for the role
    meta ->> 'gender',
    meta ->> 'hostel_type',
    meta ->> 'department',
    meta ->> 'year',
    meta ->> 'room_number',
    meta ->> 'block_name',
    meta ->> 'phone',
    meta ->> 'guardian_name',
    meta ->> 'guardian_phone',
    'IN',
    false
  )
  on conflict (id) do nothing;
  return new;
end;
$$;

-- ─────────────────────────────────────────────────────────────────────────
-- 3. Column guard. RLS cannot protect single columns, a trigger can.
--    - no JWT user (SQL editor / service role)  -> allowed
--    - admin                                     -> allowed
--    - user editing their own row                -> blocked for sensitive fields
--    - staff editing a student                   -> blocked for role/approval etc.
-- ─────────────────────────────────────────────────────────────────────────
create or replace function public.guard_profile_update()
returns trigger
language plpgsql
security definer
set search_path = public
as $$
declare
  v_role     text;
  v_is_self  boolean;
begin
  -- Direct database access (SQL editor, service role, migrations) is trusted.
  if auth.uid() is null then
    return new;
  end if;

  v_role := public.auth_role();
  if v_role = 'admin' then
    return new;
  end if;

  -- Role, approval and identity always need an admin.
  if new.role          is distinct from old.role
     or new.is_approved is distinct from old.is_approved
     or new.email       is distinct from old.email
     or new.is_mess_member is distinct from old.is_mess_member then
    raise exception 'Only an admin can change role, approval or email'
      using errcode = '42501';
  end if;

  v_is_self := (new.id = auth.uid());

  if v_is_self then
    -- A user may edit contact and photo fields only.
    if new.hostel_type   is distinct from old.hostel_type
       or new.department is distinct from old.department
       or new.active_status is distinct from old.active_status
       or new.room_number is distinct from old.room_number
       or new.block_name  is distinct from old.block_name then
      raise exception 'You cannot change your hostel, room or status'
        using errcode = '42501';
    end if;
  else
    -- Staff editing a student: hostel and department stay fixed.
    if new.hostel_type is distinct from old.hostel_type
       or new.department is distinct from old.department then
      raise exception 'Only an admin can change hostel or department'
        using errcode = '42501';
    end if;
  end if;

  return new;
end;
$$;

drop trigger if exists profiles_guard_update on public.profiles;
create trigger profiles_guard_update
  before update on public.profiles
  for each row execute function public.guard_profile_update();

-- ─────────────────────────────────────────────────────────────────────────
-- 4. Rebuild the profiles policies with real scoping
-- ─────────────────────────────────────────────────────────────────────────
do $$
declare pol record;
begin
  for pol in (select policyname from pg_policies where schemaname = 'public' and tablename = 'profiles') loop
    execute format('drop policy %I on public.profiles', pol.policyname);
  end loop;
end $$;

alter table public.profiles enable row level security;

-- Read: own row, plus what the role needs (admin all, caretaker own hostel,
-- HOD own department, security and mess staff need student names).
create policy profiles_select_scoped on public.profiles
  for select to authenticated
  using (public.can_read_profile(id, role, hostel_type, department));

-- A new user may create only their own student row, never approved, never staff.
create policy profiles_insert_self on public.profiles
  for insert to authenticated
  with check (
    auth.uid() = id
    and role = 'student'
    and is_approved = false
  );

-- Own row (the trigger above limits which columns can change).
create policy profiles_update_self on public.profiles
  for update to authenticated
  using (auth.uid() = id)
  with check (auth.uid() = id);

create policy profiles_update_admin on public.profiles
  for update to authenticated
  using (public.auth_role() = 'admin')
  with check (public.auth_role() = 'admin');

-- Caretakers keep the hostel residents, security keeps the gate status,
-- HOD keeps the department students.
create policy profiles_update_caretaker on public.profiles
  for update to authenticated
  using (
    role = 'student'
    and public.auth_role() in ('boys_caretaker', 'girls_caretaker')
    and hostel_type = public.auth_hostel()
  )
  with check (
    role = 'student'
    and public.auth_role() in ('boys_caretaker', 'girls_caretaker')
    and hostel_type = public.auth_hostel()
  );

create policy profiles_update_security on public.profiles
  for update to authenticated
  using (role = 'student' and public.auth_role() = 'security')
  with check (role = 'student' and public.auth_role() = 'security');

create policy profiles_update_hod on public.profiles
  for update to authenticated
  using (
    role = 'student'
    and public.auth_role() = 'hod'
    and department = public.auth_department()
  )
  with check (
    role = 'student'
    and public.auth_role() = 'hod'
    and department = public.auth_department()
  );

create policy profiles_delete_admin on public.profiles
  for delete to authenticated
  using (public.auth_role() = 'admin');
