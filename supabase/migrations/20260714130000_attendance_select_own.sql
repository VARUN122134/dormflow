-- Students may read only their own attendance rows. Staff read all rows.
drop policy if exists "attendance_select" on public.attendance;
create policy "attendance_select" on public.attendance
  for select to authenticated
  using (
    student_id = auth.uid()
    or (select role from public.profiles where id = auth.uid())
       in ('admin', 'boys_caretaker', 'girls_caretaker', 'security', 'mess_incharge')
  );
