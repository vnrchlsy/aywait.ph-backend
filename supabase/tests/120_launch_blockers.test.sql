begin;
select plan(9);

insert into auth.users (id, email) values
  ('00000000-0000-0000-0000-0000000120a1', 'lb-pax1@aywait.test'),
  ('00000000-0000-0000-0000-0000000120a2', 'lb-pax2@aywait.test');

insert into reports (plate_display, platform, categories, summary, incident_date, incident_time, area, source_type, source_url, source_site, evidence_path, submitted_by, status)
values
  -- one passenger, three reports
  ('ONE 1234', 'grab', '{other}', 'a', current_date - 1, '21:15', 'Pasig', 'verified_booking', null, null, 'x/1.jpg', '00000000-0000-0000-0000-0000000120a1', 'verified'),
  ('ONE 1234', 'grab', '{other}', 'b', current_date - 1, null, null, 'verified_booking', null, null, 'x/2.jpg', '00000000-0000-0000-0000-0000000120a1', 'verified'),
  ('ONE 1234', 'grab', '{harassment}', 'c', current_date - 1, null, null, 'verified_booking', null, null, 'x/3.jpg', '00000000-0000-0000-0000-0000000120a1', 'verified'),
  -- one passenger, one post added twice, one other post (all posts are added by the same moderator)
  ('MIX 5678', 'grab', '{other}', 'a', current_date - 1, null, null, 'verified_booking', null, null, 'x/4.jpg', '00000000-0000-0000-0000-0000000120a1', 'verified'),
  ('MIX 5678', 'grab', '{other}', 'b', current_date - 1, null, null, 'public_post', 'https://x.test/1', 'other', null, '00000000-0000-0000-0000-0000000120a2', 'verified'),
  ('MIX 5678', 'grab', '{other}', 'c', current_date - 1, null, null, 'public_post', 'https://x.test/1', 'other', null, '00000000-0000-0000-0000-0000000120a2', 'verified'),
  ('MIX 5678', 'grab', '{other}', 'd', current_date - 1, null, null, 'public_post', 'https://x.test/2', 'other', null, '00000000-0000-0000-0000-0000000120a2', 'verified'),
  -- only report is disputed
  ('CON 1234', 'grab', '{harassment}', 'a', current_date - 1, null, null, 'public_post', 'https://x.test/3', 'other', null, '00000000-0000-0000-0000-0000000120a2', 'contested');

set local role service_role;
select results_eq($$select report_count, source_count from plate_summary where plate = 'ONE1234'$$, $$values (3, 1)$$,
  'three reports from one passenger are one source');
select results_eq($$select report_count, source_count from plate_summary where plate = 'MIX5678'$$, $$values (4, 3)$$,
  'each different post is a source; the same post twice is not');
select results_eq($$select report_count, source_count, under_review_count from plate_summary where plate = 'CON1234'$$, $$values (0, 0, 1)$$,
  'a disputed report is counted only as under review');
select is((select category_counts from plate_summary where plate = 'CON1234'), '{}'::jsonb, 'a disputed report shows no categories');
select is((select last_incident_date from plate_summary where plate = 'CON1234'), null, 'a disputed report shows no date');
select is((select count(*)::int from public_reports where plate = 'CON1234'), 0, 'a disputed report is not listed');
select is((select incident_date from public_reports where plate = 'ONE1234' and summary = 'c'), date_trunc('month', current_date - 1)::date,
  'a harassment report shows only the month');
select is((select incident_date from public_reports where plate = 'ONE1234' and summary = 'a'), current_date - 1,
  'other reports show the date');
select throws_ok($$select area, incident_time from public_reports$$, '42703', null, 'time and area are not public');

reset role;
select * from finish();
rollback;
