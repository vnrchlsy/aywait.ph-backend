begin;
select plan(44);

-- Tests assume empty tables; clear dev fixtures (rolled back at the end).
delete from review_requests;
delete from reports;

insert into auth.users (id, email) values
  ('00000000-0000-0000-0000-0000000000d1', 'pax1@aywait.test'),
  ('00000000-0000-0000-0000-0000000000d2', 'pax2@aywait.test'),
  ('00000000-0000-0000-0000-0000000000d3', 'rls-admin@aywait.test'),
  ('00000000-0000-0000-0000-0000000000d4', 'pax4@aywait.test');
update profiles set role = 'admin' where id = '00000000-0000-0000-0000-0000000000d3';

-- Seed (superuser): 2 verified (same plate), pending, 2 archived.
insert into reports (id, plate_display, platform, categories, summary, incident_date, source_type, evidence_path, submitted_by, status, admin_note) values
  ('00000000-0000-0000-0000-0000000000f1', 'abc-1234', 'angkas', '{harassment,reckless_driving}', 'pub one', current_date - 3, 'verified_booking', 'd1/a.jpg', '00000000-0000-0000-0000-0000000000d1', 'verified', 'secret note'),
  ('00000000-0000-0000-0000-0000000000f2', 'ABC 1234', 'grab', '{harassment}', 'pub two', current_date - 1, 'verified_booking', 'd1/b.jpg', '00000000-0000-0000-0000-0000000000d1', 'verified', null),
  ('00000000-0000-0000-0000-0000000000f3', 'ABC1234', 'grab', '{other}', 'pending', current_date - 1, 'verified_booking', 'd1/c.jpg', '00000000-0000-0000-0000-0000000000d4', 'pending', null),
  ('00000000-0000-0000-0000-0000000000f4', 'ABC1234', 'grab', '{other}', 'rejected', current_date - 1, 'verified_booking', 'd1/d.jpg', '00000000-0000-0000-0000-0000000000d4', 'archived', null),
  ('00000000-0000-0000-0000-0000000000f5', 'ABC1234', 'grab', '{other}', 'removed', current_date - 1, 'verified_booking', 'd1/e.jpg', '00000000-0000-0000-0000-0000000000d4', 'archived', null),
  ('00000000-0000-0000-0000-0000000000f6', 'XYZ999', 'grab', '{other}', 'pax2 pending', current_date - 1, 'verified_booking', 'd2/a.jpg', '00000000-0000-0000-0000-0000000000d2', 'pending', null);
insert into review_requests (id, plate, reason, message, contact_email)
values ('00000000-0000-0000-0000-0000000000e9', 'ABC1234', 'wrong_plate', 'hi', 'x@example.com');

-- Forged timestamps are overwritten on insert (superuser context too).
insert into reports (id, plate_display, platform, categories, summary, incident_date, source_type, evidence_path, submitted_by, created_at, updated_at)
values ('00000000-0000-0000-0000-0000000000f7', 'QQQ111', 'grab', '{other}', 'x', current_date - 1, 'verified_booking', 'd2/b.jpg',
        '00000000-0000-0000-0000-0000000000d2', now() - interval '2 days', now() - interval '2 days');
select ok((select created_at >= now() - interval '1 minute' and updated_at >= now() - interval '1 minute'
           from reports where id = '00000000-0000-0000-0000-0000000000f7'), 'backdated created_at/updated_at forced to now()');

-- Grant hardening and view shape.
select table_privs_are('public', 'profiles', 'anon', array[]::text[], 'anon has no privileges on profiles');
select table_privs_are('public', 'profiles', 'authenticated', array['SELECT'], 'authenticated has only SELECT on profiles');
select ok((select 'security_barrier=true' = any(reloptions) from pg_class where oid = 'public.public_reports'::regclass), 'public_reports is security_barrier');
select ok((select 'security_barrier=true' = any(reloptions) from pg_class where oid = 'public.plate_summary'::regclass), 'plate_summary is security_barrier');
select ok((select not ('security_invoker=true' = any(coalesce(reloptions, '{}'))) from pg_class where oid = 'public.public_reports'::regclass), 'public_reports keeps owner rights');
select columns_are('public', 'public_reports', array['id','plate','plate_display','platform','categories','summary','incident_date','source_type','source_url','source_site','created_at'], 'public_reports exposes exactly the 11 safe columns');

-- ===== anon =====
set local role anon;
select throws_ok($$select * from reports$$, '42501', null, 'anon cannot select reports');
select throws_ok($$select evidence_path from reports$$, '42501', null, 'anon cannot select evidence_path');
select throws_ok($$select * from review_requests$$, '42501', null, 'anon cannot select review_requests');
select throws_ok($$insert into review_requests (plate, reason, message, contact_email) values ('ABC1234','other','x','a@example.com')$$,
  '42501', null, 'anon cannot insert review_requests');
select throws_ok($$select * from public_reports$$, '42501', null, 'anon cannot read public_reports (no bulk copy)');
select throws_ok($$select * from plate_summary$$, '42501', null, 'anon cannot read plate_summary (no bulk copy)');
select throws_ok($$update public_reports set summary = 'x'$$, '42501', null, 'anon cannot update through view');
select throws_ok($$delete from public_reports$$, '42501', null, 'anon cannot delete through view');

-- ===== the site's server =====
reset role;
set local role service_role;
select is((select count(*)::int from public_reports where plate = 'ABC1234'), 2, 'server sees only the 2 verified rows for the plate');
select is((select count(*)::int from public_reports where id in
  ('00000000-0000-0000-0000-0000000000f3','00000000-0000-0000-0000-0000000000f4','00000000-0000-0000-0000-0000000000f5','00000000-0000-0000-0000-0000000000f6')), 0,
  'server never sees pending/archived rows');
select is((select report_count from plate_summary where plate = 'ABC1234'), 2, 'plate_summary report_count counts reports');
select is((select category_counts from plate_summary where plate = 'ABC1234'), '{"harassment":2,"reckless_driving":1}'::jsonb, 'category_counts per category');
select is((select last_incident_date from plate_summary where plate = 'ABC1234'), date_trunc('month', current_date - 1)::date, 'last_incident_date is the month of the latest');
select is((select count(*)::int from plate_summary where plate = 'XYZ999'), 0, 'plate with no verified reports absent from summary');
select throws_ok($$select submitted_by from public_reports$$, '42703', null, 'public_reports hides submitted_by');
select throws_ok($$select admin_note from public_reports$$, '42703', null, 'public_reports hides admin_note');

-- ===== passenger d1 =====
reset role;
set local role authenticated;
set local request.jwt.claims = '{"sub":"00000000-0000-0000-0000-0000000000d1","role":"authenticated"}';
select throws_ok($$select * from public_reports$$, '42501', null, 'signed-in passenger cannot read public_reports');
select is((select count(*)::int from reports), 2, 'passenger reads only own reports (d1 has 2)');
select throws_ok($$insert into reports (plate_display, platform, categories, summary, incident_date, source_type, evidence_path, submitted_by, status)
  values ('NEW1234', 'grab', '{other}', 'x', current_date - 1, 'verified_booking', '00000000-0000-0000-0000-0000000000d1/z.jpg', '00000000-0000-0000-0000-0000000000d1', 'verified')$$,
  '42501', null, 'passenger cannot insert verified report');
select throws_ok($$insert into reports (plate_display, platform, categories, summary, incident_date, source_type, evidence_path, submitted_by)
  values ('NEW1234', 'grab', '{other}', 'x', current_date - 1, 'verified_booking', '00000000-0000-0000-0000-0000000000d1/z.jpg', '00000000-0000-0000-0000-0000000000d2')$$,
  '42501', null, 'passenger cannot insert as another user');
select throws_ok($$insert into reports (plate_display, platform, categories, summary, incident_date, source_type, evidence_path, submitted_by, reviewed_at)
  values ('NEW1234', 'grab', '{other}', 'x', current_date - 1, 'verified_booking', '00000000-0000-0000-0000-0000000000d1/z.jpg', '00000000-0000-0000-0000-0000000000d1', now())$$,
  '42501', null, 'passenger cannot set reviewed_at');
select throws_ok($$insert into reports (plate_display, platform, categories, summary, incident_date, submitted_by, source_type)
  values ('NEW1234', 'grab', '{other}', 'x', current_date - 1, '00000000-0000-0000-0000-0000000000d1', 'verified_booking')$$,
  '42501', null, 'passenger insert without evidence_path rejected');
select throws_ok($$insert into reports (plate_display, platform, categories, summary, incident_date, submitted_by, source_type, evidence_path, source_url, source_site)
  values ('NEW1234', 'grab', '{other}', 'x', current_date - 1, '00000000-0000-0000-0000-0000000000d1', 'public_post', '00000000-0000-0000-0000-0000000000d1/z.jpg', 'https://x.com/p', 'facebook')$$,
  '42501', null, 'passenger cannot insert public_post');
select throws_ok($$insert into reports (plate_display, platform, categories, summary, incident_date, submitted_by, source_type, evidence_path, reviewed_by)
  values ('NEW1234', 'grab', '{other}', 'x', current_date - 1, '00000000-0000-0000-0000-0000000000d1', 'verified_booking', '00000000-0000-0000-0000-0000000000d1/z.jpg', '00000000-0000-0000-0000-0000000000d3')$$,
  '42501', null, 'passenger cannot set reviewed_by');
select throws_ok($$insert into reports (plate_display, platform, categories, summary, incident_date, submitted_by, source_type, evidence_path, admin_note)
  values ('NEW1234', 'grab', '{other}', 'x', current_date - 1, '00000000-0000-0000-0000-0000000000d1', 'verified_booking', '00000000-0000-0000-0000-0000000000d1/z.jpg', 'sneaky')$$,
  '42501', null, 'passenger cannot set admin_note');
select lives_ok($$insert into reports (id, plate_display, platform, categories, summary, incident_date, source_type, evidence_path, submitted_by, created_at)
  values ('00000000-0000-0000-0000-0000000000f8', 'NEW1234', 'grab', '{other}', 'x', current_date - 1, 'verified_booking', '00000000-0000-0000-0000-0000000000d1/z.jpg', '00000000-0000-0000-0000-0000000000d1', now() - interval '2 days')$$,
  'valid pending passenger insert succeeds (backdated created_at accepted but forced)');
select ok((select created_at >= now() - interval '1 minute' from reports where id = '00000000-0000-0000-0000-0000000000f8'), 'passenger backdated insert stored with now()');
update reports set status = 'verified' where id = '00000000-0000-0000-0000-0000000000f8';
select is((select status::text from reports where id = '00000000-0000-0000-0000-0000000000f8'), 'pending', 'passenger update has no effect on status');
delete from reports where id = '00000000-0000-0000-0000-0000000000f8';
select is((select count(*)::int from reports where id = '00000000-0000-0000-0000-0000000000f8'), 1, 'passenger delete has no effect');
select throws_ok($$insert into review_requests (plate, reason, message, contact_email) values ('ABC1234','other','x','a@example.com')$$,
  '42501', null, 'passenger cannot insert review_requests');
select is((select count(*)::int from review_requests), 0, 'passenger sees no review_requests rows');
update review_requests set status = 'kept';
reset role;
select is((select status::text from review_requests where id = '00000000-0000-0000-0000-0000000000e9'), 'open', 'passenger cannot update review_requests');
set local role authenticated;

-- ===== passenger d2 cannot see d1 =====
set local request.jwt.claims = '{"sub":"00000000-0000-0000-0000-0000000000d2","role":"authenticated"}';
select is((select count(*)::int from reports where submitted_by = '00000000-0000-0000-0000-0000000000d1'), 0, 'passenger cannot read another passenger''s reports');

-- ===== admin =====
set local request.jwt.claims = '{"sub":"00000000-0000-0000-0000-0000000000d3","role":"authenticated"}';
select is((select count(*)::int from reports), 8, 'admin reads all reports');
update reports set status = 'verified', reviewed_by = '00000000-0000-0000-0000-0000000000d3', reviewed_at = now()
  where id = '00000000-0000-0000-0000-0000000000f3';
select is((select status::text from reports where id = '00000000-0000-0000-0000-0000000000f3'), 'verified', 'admin can verify a report');
select is((select count(*)::int from review_requests), 1, 'admin can read review_requests');
update review_requests set status = 'kept', resolved_by = '00000000-0000-0000-0000-0000000000d3', resolved_at = now(), admin_note = 'done'
  where id = '00000000-0000-0000-0000-0000000000e9';
select is((select status::text from review_requests where id = '00000000-0000-0000-0000-0000000000e9'), 'kept', 'admin can update review_requests');

select * from finish();
rollback;
