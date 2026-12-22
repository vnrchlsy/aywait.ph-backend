begin;
select plan(12);

insert into auth.users (id, email) values
  ('00000000-0000-0000-0000-0000000000a1', 'sp1@aywait.test'),
  ('00000000-0000-0000-0000-0000000000a2', 'sp2@aywait.test'),
  ('00000000-0000-0000-0000-0000000000a3', 'sadmin@aywait.test');
update profiles set role = 'admin' where id = '00000000-0000-0000-0000-0000000000a3';

-- Bucket config.
select is((select public from storage.buckets where id = 'evidence'), false, 'evidence bucket is private');
select is((select file_size_limit from storage.buckets where id = 'evidence'), 5242880::bigint, 'evidence bucket limit is 5 MB');
select is((select allowed_mime_types from storage.buckets where id = 'evidence'),
  array['image/png','image/jpeg','image/webp','image/heic'], 'evidence bucket mime types');

-- Seed an object as service/superuser in another folder for visibility checks.
insert into storage.objects (bucket_id, name, owner) values
  ('evidence', '00000000-0000-0000-0000-0000000000a2/seed.jpg', '00000000-0000-0000-0000-0000000000a2');

-- ===== passenger a1 =====
set local role authenticated;
set local request.jwt.claims = '{"sub":"00000000-0000-0000-0000-0000000000a1","role":"authenticated"}';
select lives_ok($$insert into storage.objects (bucket_id, name, owner) values
  ('evidence', '00000000-0000-0000-0000-0000000000a1/own.jpg', '00000000-0000-0000-0000-0000000000a1')$$,
  'passenger can insert under own folder');
select throws_ok($$insert into storage.objects (bucket_id, name, owner) values
  ('evidence', '00000000-0000-0000-0000-0000000000a2/forged.jpg', '00000000-0000-0000-0000-0000000000a1')$$,
  '42501', null, 'passenger cannot insert under another user''s folder');
select throws_ok($$insert into storage.objects (bucket_id, name, owner) values
  ('evidence', 'loose.jpg', '00000000-0000-0000-0000-0000000000a1')$$,
  '42501', null, 'passenger cannot insert at bucket root');
select is((select count(*)::int from storage.objects where bucket_id = 'evidence'), 0, 'passenger cannot select evidence, even own');
select lives_ok($$update storage.objects set name = name || 'x' where bucket_id = 'evidence'$$, 'passenger update is a no-op (no policy)');

-- ===== passenger a2 =====
reset role;
set local role authenticated;
set local request.jwt.claims = '{"sub":"00000000-0000-0000-0000-0000000000a2","role":"authenticated"}';
select is((select count(*)::int from storage.objects where bucket_id = 'evidence'), 0, 'other passenger sees 0 evidence rows');

-- ===== anon =====
reset role;
set local role anon;
select is((select count(*)::int from storage.objects where bucket_id = 'evidence'), 0, 'anon sees 0 evidence rows');

-- ===== admin =====
reset role;
set local role authenticated;
set local request.jwt.claims = '{"sub":"00000000-0000-0000-0000-0000000000a3","role":"authenticated"}';
select is((select count(*)::int from storage.objects where bucket_id = 'evidence' and name like '00000000-%'), 2, 'admin sees all evidence rows (passenger update changed nothing)');
select throws_ok($$insert into storage.objects (bucket_id, name, owner) values
  ('evidence', '00000000-0000-0000-0000-0000000000a1/admin.jpg', '00000000-0000-0000-0000-0000000000a3')$$,
  '42501', null, 'admin cannot insert into another user''s folder');

select * from finish();
rollback;
