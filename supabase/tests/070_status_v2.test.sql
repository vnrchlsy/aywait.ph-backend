begin;
select plan(7);

delete from review_requests;
delete from reports;

select enum_has_labels('public', 'report_status', array['pending', 'verified', 'contested', 'archived']);
select has_column('public', 'reports', 'contested_at', 'reports.contested_at exists');

insert into auth.users (id, email) values ('00000000-0000-0000-0000-0000000000b1', 'sts-pax@aywait.test');

insert into reports (plate_display, platform, categories, summary, incident_date, source_type, evidence_path, submitted_by, status)
select 'STS1234', 'grab', '{other}', 's-' || s, current_date - 1, 'verified_booking', 'b1/' || s || '.jpg',
       '00000000-0000-0000-0000-0000000000b1', s::public.report_status
from unnest(array['pending', 'verified', 'contested', 'archived']) as s;

select is((select count(*) from public_reports where plate = 'STS1234'), 1::bigint, 'public_reports shows only the verified row');
select is((select report_count from plate_summary where plate = 'STS1234'), 1, 'plate_summary counts only the verified row');
select is((select count(*)::int from reports where plate = 'STS1234' and contested_at is null), 4, 'contested_at defaults to null');

set local role authenticated;
set local request.jwt.claims = '{"sub":"00000000-0000-0000-0000-0000000000b1","role":"authenticated"}';
select throws_ok($$insert into reports (plate_display, platform, categories, summary, incident_date, source_type, evidence_path, submitted_by, status)
  values ('STS5678', 'grab', '{other}', 'x', current_date - 1, 'verified_booking', '00000000-0000-0000-0000-0000000000b1/z.jpg', '00000000-0000-0000-0000-0000000000b1', 'verified')$$,
  '42501', null, 'passenger cannot insert a verified report');
select lives_ok($$insert into reports (plate_display, platform, categories, summary, incident_date, source_type, evidence_path, submitted_by)
  values ('STS5678', 'grab', '{other}', 'x', current_date - 1, 'verified_booking', '00000000-0000-0000-0000-0000000000b1/z.jpg', '00000000-0000-0000-0000-0000000000b1')$$,
  'passenger can still insert a pending report');

select * from finish();
rollback;
