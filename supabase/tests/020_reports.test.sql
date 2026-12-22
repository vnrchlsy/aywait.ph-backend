begin;
select plan(15);

insert into auth.users (id, email) values
  ('00000000-0000-0000-0000-0000000000b1', 'sub1@aywait.test'),
  ('00000000-0000-0000-0000-0000000000b2', 'sub2@aywait.test');

-- Valid baseline insert (superuser context), plate normalized by trigger.
insert into reports (id, plate_display, platform, categories, summary, incident_date, source_type, submitted_by)
values ('00000000-0000-0000-0000-0000000000c1', 'abc-1234', 'angkas', '{harassment}', 'ok', current_date - 1,
        'verified_booking', '00000000-0000-0000-0000-0000000000b1');
select is((select plate from reports where id = '00000000-0000-0000-0000-0000000000c1'), 'ABC1234', 'plate normalized by trigger');

-- updated_at trigger
update reports set created_at = created_at, updated_at = '2020-01-01' where id = '00000000-0000-0000-0000-0000000000c1';
update reports set summary = 'changed' where id = '00000000-0000-0000-0000-0000000000c1';
select ok((select updated_at > '2020-01-01' from reports where id = '00000000-0000-0000-0000-0000000000c1'), 'updated_at refreshed on update');

select throws_ok($$insert into reports (plate_display, platform, categories, summary, incident_date, source_type, submitted_by)
  values ('AB', 'angkas', '{harassment}', 'x', current_date - 1, 'verified_booking', '00000000-0000-0000-0000-0000000000b2')$$,
  '23514', null, 'plate too short rejected');

select throws_ok($$insert into reports (plate_display, platform, categories, summary, incident_date, source_type, submitted_by)
  values ('ABC1234', 'angkas', '{}', 'x', current_date - 1, 'verified_booking', '00000000-0000-0000-0000-0000000000b2')$$,
  '23514', null, 'empty categories rejected');

select lives_ok($$insert into reports (plate_display, platform, categories, summary, incident_date, source_type, submitted_by)
  values ('1301-00000123456', 'angkas', '{harassment}', '', current_date - 1, 'verified_booking', '00000000-0000-0000-0000-0000000000b2')$$,
  'a 15-digit temporary plate and an empty summary are accepted');
select is((select plate from reports where submitted_by = '00000000-0000-0000-0000-0000000000b2'), '130100000123456', 'temporary plate normalized');
select throws_ok($$insert into reports (plate_display, platform, categories, summary, incident_date, source_type, submitted_by)
  values ('1301-0000012345', 'angkas', '{harassment}', 'x', current_date - 1, 'verified_booking', '00000000-0000-0000-0000-0000000000b2')$$,
  '23514', null, 'a 14-digit number is rejected');

select throws_ok(format($$insert into reports (plate_display, platform, categories, summary, incident_date, source_type, submitted_by)
  values ('ABC1234', 'angkas', '{harassment}', %L, current_date - 1, 'verified_booking', '00000000-0000-0000-0000-0000000000b2')$$, repeat('x', 501)),
  '23514', null, '501-char summary rejected');

select throws_ok($$insert into reports (plate_display, platform, categories, summary, incident_date, source_type, submitted_by)
  values ('ABC1234', 'angkas', '{harassment}', 'x', (now() at time zone 'Asia/Manila')::date + 1, 'verified_booking', '00000000-0000-0000-0000-0000000000b2')$$,
  '23514', null, 'future incident_date rejected');

select throws_ok($$insert into reports (plate_display, platform, categories, summary, incident_date, source_type, submitted_by)
  values ('ABC1234', 'angkas', '{harassment}', 'x', current_date - 1, 'public_post', '00000000-0000-0000-0000-0000000000b2')$$,
  '23514', null, 'public_post without source_url rejected');

select throws_ok($$insert into reports (plate_display, platform, categories, summary, incident_date, source_type, source_url, source_site, submitted_by)
  values ('ABC1234', 'angkas', '{harassment}', 'x', current_date - 1, 'public_post', 'javascript:alert(1)', 'facebook', '00000000-0000-0000-0000-0000000000b2')$$,
  '23514', null, 'javascript: source_url rejected');

select throws_ok($$insert into reports (plate_display, platform, categories, summary, incident_date, source_type, source_url, source_site, submitted_by)
  values ('ABC1234', 'angkas', '{harassment}', 'x', current_date - 1, 'public_post', 'http://x.com', 'facebook', '00000000-0000-0000-0000-0000000000b2')$$,
  '23514', null, 'http source_url rejected');

select lives_ok($$insert into reports (plate_display, platform, categories, summary, incident_date, source_type, source_url, source_site, submitted_by)
  values ('ABC1234', 'angkas', '{harassment}', 'x', current_date - 1, 'public_post', 'https://x.com/p', 'facebook', '00000000-0000-0000-0000-0000000000b2')$$,
  'valid public_post accepted');

-- Passenger rate limit: b1 already has 1 report; 4 more allowed, 6th rejected.
set local role authenticated;
set local request.jwt.claims = '{"sub":"00000000-0000-0000-0000-0000000000b1","role":"authenticated"}';

select lives_ok($$insert into reports (plate_display, platform, categories, summary, incident_date, source_type, evidence_path, submitted_by)
  select 'XYZ' || g, 'grab', '{other}', 'x', current_date - 1, 'verified_booking', '00000000-0000-0000-0000-0000000000b1/e.jpg', '00000000-0000-0000-0000-0000000000b1'
  from generate_series(1, 4) g$$, 'passenger may reach 5 reports in 24h');

select throws_ok($$insert into reports (plate_display, platform, categories, summary, incident_date, source_type, evidence_path, submitted_by)
  values ('XYZ9', 'grab', '{other}', 'x', current_date - 1, 'verified_booking', '00000000-0000-0000-0000-0000000000b1/e.jpg', '00000000-0000-0000-0000-0000000000b1')$$,
  'P0001', 'rate_limited', '6th report in 24h rate limited');

select * from finish();
rollback;
