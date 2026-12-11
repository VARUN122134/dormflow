-- Storage bucket settings before the security fix (11 Dec 2026)

-- buckets:
--   avatars              public = true
--   attendance-snapshots public = false

-- To restore the old bucket flags:
insert into storage.buckets (id, name, public)
values ('avatars', 'avatars', true)
on conflict (id) do update set public = true;

insert into storage.buckets (id, name, public)
values ('attendance-snapshots', 'attendance-snapshots', false)
on conflict (id) do update set public = false;

-- Old storage.objects policies (see policies_before.sql):
--   avatars_public_read
--   avatars_auth_write
--   snapshots_staff
