-- Complaints table — matches the columns and values used by the app:
--   src/store.js (createComplaint uses subject, category, description)
--   src/pages/student/complaints.js (categories food/hygiene/infrastructure/security/staff/other)
--   src/pages/admin/complaints.js (statuses pending/acknowledged/in_progress/resolved/closed)

create table if not exists public.complaints (
  id             uuid primary key default gen_random_uuid(),
  student_id     uuid not null references public.profiles(id) on delete cascade,
  subject        text not null,
  description    text not null,
  category       text not null default 'other'
                 check (category in ('food', 'hygiene', 'infrastructure', 'security', 'staff', 'other')),
  status         text not null default 'pending'
                 check (status in ('pending', 'acknowledged', 'in_progress', 'resolved', 'closed')),
  admin_response text,
  responded_by   uuid references public.profiles(id) on delete set null,
  responded_at   timestamptz,
  created_at     timestamptz not null default now(),
  updated_at     timestamptz not null default now()
);

-- The table normally comes from dormflow_v4 with a different shape; add what the
-- admin panel writes (src/store.js updateComplaintStatus).
alter table public.complaints add column if not exists responded_by uuid references public.profiles(id) on delete set null;
alter table public.complaints add column if not exists responded_at timestamptz;
alter table public.complaints add column if not exists subject text;
alter table public.complaints add column if not exists admin_response text;
alter table public.complaints add column if not exists priority text default 'medium';

create index if not exists complaints_student_idx on public.complaints (student_id);
create index if not exists complaints_status_idx  on public.complaints (status);
create index if not exists complaints_created_idx on public.complaints (created_at desc);

alter table public.complaints enable row level security;

drop policy if exists "Students view own complaints" on public.complaints;
create policy "Students view own complaints"
  on public.complaints for select to authenticated
  using (auth.uid() = student_id);

drop policy if exists "Students create complaints" on public.complaints;
create policy "Students create complaints"
  on public.complaints for insert to authenticated
  with check (auth.uid() = student_id);

drop policy if exists "Admins view all complaints" on public.complaints;
create policy "Admins view all complaints"
  on public.complaints for select to authenticated
  using ((select role from public.profiles where id = auth.uid()) = 'admin');

drop policy if exists "Admins update complaints" on public.complaints;
create policy "Admins update complaints"
  on public.complaints for update to authenticated
  using ((select role from public.profiles where id = auth.uid()) = 'admin')
  with check ((select role from public.profiles where id = auth.uid()) = 'admin');

drop policy if exists "Staff view complaints" on public.complaints;
create policy "Staff view complaints"
  on public.complaints for select to authenticated
  using ((select role from public.profiles where id = auth.uid())
         in ('boys_caretaker', 'girls_caretaker', 'mess_incharge', 'security'));

grant select, insert, update, delete on public.complaints to authenticated;
