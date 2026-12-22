begin;
select plan(8);

-- "Today" in Manila, matching the views' retention cutoff.
create temp table t as select (now() at time zone 'Asia/Manila')::date as today;
grant select on t to service_role;

insert into auth.users (id, email) values ('00000000-0000-0000-0000-0000000110a1', 'ret-pax1@aywait.test');
insert into reports (plate_display, platform, categories, summary, incident_date, source_type, evidence_path, submitted_by, status)
select v.plate_display, 'grab', v.categories, 'r', v.incident_date, 'verified_booking', 'a1/1.jpg',
       '00000000-0000-0000-0000-0000000110a1', 'verified'
from t, lateral (values
  ('OLD 1234',  '{harassment}'::report_category[], (t.today - interval '18 months' - interval '1 day')::date),
  ('EDGE 1234', '{other}'::report_category[],      (t.today - interval '18 months')::date),
  ('MIX 1234',  '{harassment}'::report_category[], (t.today - interval '19 months')::date),
  ('MIX 1234',  '{other}'::report_category[],      t.today - 1)
) as v(plate_display, categories, incident_date);

set local role service_role;

select is((select count(*)::int from public_reports where plate = 'OLD1234'), 0,
  'a report one day past 18 months is not public');
select is((select count(*)::int from public_reports where plate = 'EDGE1234'), 1,
  'a report exactly 18 months old is still public');
select is((select count(*)::int from plate_summary where plate = 'OLD1234'), 0,
  'a plate whose reports are all past 18 months has no summary');
select is((select report_count from plate_summary where plate = 'MIX1234'), 1,
  'a mixed plate counts only recent reports');
select is((select category_counts from plate_summary where plate = 'MIX1234'), '{"other": 1}'::jsonb,
  'a mixed plate counts only recent categories');
select is((select last_incident_date from plate_summary where plate = 'MIX1234'), (select date_trunc('month', today - 1)::date from t),
  'a mixed plate reports the month of the latest recent incident');
select is((select count(*)::int from public_reports where plate = 'MIX1234'), 1,
  'a mixed plate lists only recent reports');
reset role;
set local role anon;
select throws_ok('select * from reports', '42501', null, 'anon still cannot read reports directly');

reset role;
select * from finish();
rollback;
