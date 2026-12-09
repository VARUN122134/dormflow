-- Students may withdraw their own leave request while it is still pending.
drop policy if exists "leaves_delete_self_pending" on public.leaves;
create policy "leaves_delete_self_pending" on public.leaves
  for delete to authenticated
  using (auth.uid() = student_id and approval_status = 'Pending');
