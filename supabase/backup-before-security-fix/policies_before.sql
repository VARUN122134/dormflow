-- =========================================================================
-- Snapshot of all RLS policies in schema public and storage, before the
-- security fix of 11 December 2026.
-- Format:  table | policy | command | roles | USING | WITH CHECK
-- Long expressions are shortened at 180 characters.
-- Run undo_security_fix.sql to restore the changed tables exactly.
-- =========================================================================

-- ---------- public.profiles (7 policies) ----------
-- profiles_select             SELECT authenticated   USING true
-- profiles_insert_self        INSERT authenticated   CHECK (auth.uid() = id)
-- profiles_update_self        UPDATE authenticated   USING (auth.uid() = id) / CHECK (auth.uid() = id)
-- profiles_update_admin       UPDATE authenticated   USING ((select role from profiles where id = auth.uid()) = 'admin')
-- profiles_update_staff       UPDATE authenticated   USING (role = 'student' AND actor role IN (admin, boys_caretaker, girls_caretaker, security, mess_incharge))
-- profiles_update_hod         UPDATE public          USING (role = 'student' AND exists(profiles me where me.id = auth.uid() AND me.role='hod' AND me.department = profiles.department))
-- profiles_delete_admin       DELETE authenticated   USING (actor role = 'admin')

-- ---------- public.leaves (5 policies) ----------
-- leaves_select               SELECT authenticated   USING true
-- leaves_insert_self          INSERT authenticated   CHECK (auth.uid() = student_id)
-- leaves_update_staff         UPDATE authenticated   USING (actor role IN (admin, boys_caretaker, girls_caretaker))
-- leaves_update_hod           UPDATE public          USING (exists(profiles me join profiles st ... me.role='hod' and st.department = me.department))
-- leaves_delete_self_pending  DELETE authenticated   USING (auth.uid() = student_id AND approval_status = 'Pending')

-- ---------- public.outpasses (3 policies) ----------
-- outpasses_select            SELECT authenticated   USING true
-- outpasses_insert_staff      INSERT authenticated   CHECK (actor role IN (admin, boys_caretaker, girls_caretaker, security))
-- outpasses_update_staff      UPDATE authenticated   USING/CHECK (actor role IN (admin, boys_caretaker, girls_caretaker, security))

-- ---------- public.attendance (3 policies) ----------
-- attendance_select           SELECT authenticated   USING (student_id = auth.uid() OR actor role IN (admin, boys_caretaker, girls_caretaker, security, mess_incharge))
-- attendance_write_staff      INSERT authenticated   CHECK (actor role IN (admin, boys_caretaker, girls_caretaker))
-- attendance_update_staff     UPDATE authenticated   USING/CHECK (actor role IN (admin, boys_caretaker, girls_caretaker))

-- ---------- public.notifications (3 policies) ----------
-- "Allow select notifications for self"     SELECT authenticated USING (auth.uid() = user_id)
-- "Allow insert notifications for authenticated" INSERT authenticated CHECK true
-- "Allow update notifications for self"     UPDATE authenticated USING (auth.uid() = user_id)

-- ---------- public.mess_attendance (2 policies) ----------
-- "Allow select mess_attendance for authenticated" SELECT authenticated USING true
-- "Allow insert mess_attendance for mess staff"    INSERT authenticated CHECK true

-- ---------- public.mess_wallets (3 policies) ----------
-- "Allow select mess_wallets for authenticated"    SELECT authenticated USING true
-- "Allow insert mess_wallets for admin"            INSERT authenticated CHECK (actor role IN (admin, mess_incharge))
-- "Allow update mess_wallets for mess_incharge"    UPDATE authenticated USING (actor role IN (admin, mess_incharge))

-- ---------- public.mess_wallet_transactions (2 policies) ----------
-- "Allow select mess_wallet_transactions for authenticated" SELECT authenticated USING true
-- "Allow insert mess_wallet_transactions for mess_incharge" INSERT authenticated CHECK (actor role IN (admin, mess_incharge))

-- ---------- public.mess_stock_items (3 policies) ----------
-- "Allow select mess_stock_items for authenticated" SELECT authenticated USING true
-- "Allow insert mess_stock_items for mess_incharge" INSERT authenticated CHECK (actor role IN (admin, mess_incharge))
-- "Allow update mess_stock_items for mess_incharge" UPDATE authenticated USING (actor role IN (admin, mess_incharge))

-- ---------- public.mess_stock_purchases (2 policies) ----------
-- "Allow select mess_stock_purchases for authenticated" SELECT authenticated USING true
-- "Allow insert mess_stock_purchases for mess_incharge" INSERT authenticated CHECK (actor role IN (admin, mess_incharge))

-- ---------- public.mess_daily_usage (2 policies) ----------
-- "Allow select mess_daily_usage for authenticated" SELECT authenticated USING true
-- "Allow insert mess_daily_usage for mess_incharge" INSERT authenticated CHECK (actor role IN (admin, mess_incharge))

-- ---------- public.mess_daily_usage_items (2 policies) ----------
-- "Allow select mess_daily_usage_items for authenticated" SELECT authenticated USING true
-- "Allow insert mess_daily_usage_items for mess_incharge" INSERT authenticated CHECK (actor role IN (admin, mess_incharge))

-- ---------- public.mess_daily_bills (1 policy) ----------
-- "Allow select mess_daily_bills for authenticated" SELECT authenticated USING true

-- ---------- public.room_maintenance (4 policies) ----------
-- "Allow select room_maintenance for authenticated" SELECT authenticated USING true
-- "Allow insert room_maintenance for students"      INSERT authenticated CHECK (auth.uid() = student_id)
-- "Allow update room_maintenance for admin"         UPDATE authenticated USING (jwt user_metadata role = 'admin')
-- "Allow update room_maintenance for caretakers"    UPDATE authenticated USING (jwt user_metadata role IN (boys_caretaker, girls_caretaker))

-- ---------- public.event_attendance (2 policies) ----------
-- "Allow select event_attendance for authenticated"     SELECT authenticated USING true
-- "Allow insert event_attendance for admin/caretaker"   INSERT authenticated CHECK (jwt user_metadata role IN (admin, boys_caretaker, girls_caretaker))

-- ---------- public.complaints (9 policies) ----------
-- Students view own complaints            SELECT (auth.uid() = student_id)
-- Students create complaints              INSERT (auth.uid() = student_id)
-- Admins view all complaints              SELECT (actor role = 'admin')
-- Admins update complaints                UPDATE (actor role = 'admin')
-- Staff view complaints                   SELECT (actor role IN (boys_caretaker, girls_caretaker, mess_incharge, security))
-- Allow select complaints for self        SELECT (auth.uid() = student_id OR jwt role IN (admin, boys_caretaker, girls_caretaker))
-- Allow insert complaints for students    INSERT (auth.uid() = student_id)
-- Allow update complaints for admin       UPDATE (jwt role = 'admin')
-- Allow update complaints for caretakers  UPDATE (jwt role IN (boys_caretaker, girls_caretaker))

-- ---------- unchanged tables (reference) ----------
-- announcements (2), app_config (2), audit_logs (2), department_settings (2),
-- events (4), mess_menu (4), mess_ratings (3), poll_options (2), poll_votes (2),
-- polls (2), room_allocations (5), rooms (5)
-- These keep their policies; see the live database or the earlier migrations.

-- ---------- storage.objects (3 policies) ----------
-- avatars_public_read   SELECT public        USING (bucket_id = 'avatars')
-- avatars_auth_write    ALL    authenticated USING/CHECK (bucket_id = 'avatars' AND foldername[1] = auth.uid()::text)
-- snapshots_staff       ALL    authenticated USING/CHECK (bucket_id = 'attendance-snapshots')
