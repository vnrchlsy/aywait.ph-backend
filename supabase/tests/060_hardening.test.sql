begin;
select plan(9);

insert into auth.users (id, email) values
  ('00000000-0000-0000-0000-0000000000a6', 'h-pax@aywait.test'),
  ('00000000-0000-0000-0000-0000000000a7', 'h-pax2@aywait.test'),
  ('00000000-0000-0000-0000-0000000000a8', 'h-admin@aywait.test');
update profiles set role = 'admin' where id = '00000000-0000-0000-0000-0000000000a8';

-- ===== evidence_path must be in the passenger's own folder =====
set local role authenticated;
set local request.jwt.claims = '{"sub":"00000000-0000-0000-0000-0000000000a6","role":"authenticated"}';
select throws_ok($$insert into reports (plate_display, platform, categories, summary, incident_date, source_type, evidence_path, submitted_by)
  values ('HRD123', 'grab', '{other}', 'x', current_date - 1, 'verified_booking',
          '00000000-0000-0000-0000-0000000000a7/forged.jpg', '00000000-0000-0000-0000-0000000000a6')$$,
  '42501', null, 'passenger cannot insert an evidence_path in another user''s folder');
select throws_ok($$insert into reports (plate_display, platform, categories, summary, incident_date, source_type, evidence_path, submitted_by)
  values ('HRD123', 'grab', '{other}', 'x', current_date - 1, 'verified_booking', 'loose.jpg', '00000000-0000-0000-0000-0000000000a6')$$,
  '42501', null, 'passenger cannot insert an evidence_path outside any folder');
select lives_ok($$insert into reports (id, plate_display, platform, categories, summary, incident_date, source_type, evidence_path, submitted_by)
  values ('00000000-0000-0000-0000-0000000000c6', 'HRD123', 'grab', '{other}', 'x', current_date - 1, 'verified_booking',
          '00000000-0000-0000-0000-0000000000a6/own.jpg', '00000000-0000-0000-0000-0000000000a6')$$,
  'passenger can insert an evidence_path in own folder');
reset role;

-- ===== plate_display length =====
select throws_ok(format($$insert into reports (plate_display, platform, categories, summary, incident_date, source_type, submitted_by)
  values (%L, 'grab', '{other}', 'x', current_date - 1, 'verified_booking', '00000000-0000-0000-0000-0000000000a8')$$,
  'ABC1234' || repeat(' ', 14)),
  '23514', null, '21-char plate_display rejected');

-- ===== deleting users keeps their reports =====
update reports set status = 'published', reviewed_by = '00000000-0000-0000-0000-0000000000a8', reviewed_at = now()
  where id = '00000000-0000-0000-0000-0000000000c6';
insert into review_requests (id, plate, report_id, reason, message, contact_email, status, resolved_by, resolved_at)
values ('00000000-0000-0000-0000-0000000000e6', 'HRD123', '00000000-0000-0000-0000-0000000000c6', 'other', 'x',
        'h-driver@example.com', 'kept', '00000000-0000-0000-0000-0000000000a8', now());

select lives_ok($$delete from auth.users where id = '00000000-0000-0000-0000-0000000000a6'$$,
  'passenger with a report can be deleted');
select lives_ok($$delete from auth.users where id = '00000000-0000-0000-0000-0000000000a8'$$,
  'admin who reviewed a report and resolved a review request can be deleted');
select is((select submitted_by from reports where id = '00000000-0000-0000-0000-0000000000c6'), null::uuid,
  'report remains with submitted_by null');
select is((select reviewed_by from reports where id = '00000000-0000-0000-0000-0000000000c6'), null::uuid,
  'report remains with reviewed_by null');
select is((select resolved_by from review_requests where id = '00000000-0000-0000-0000-0000000000e6'), null::uuid,
  'review request remains with resolved_by null');

select * from finish();
rollback;
