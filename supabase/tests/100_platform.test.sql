begin;
select plan(2);

select enum_has_labels('public', 'platform', array['move_it', 'angkas', 'joyride', 'grab', 'green_gsm', 'other']);

insert into auth.users (id, email) values ('00000000-0000-0000-0000-0000000100a1', 'gsm-pax1@aywait.test');
insert into reports (id, plate_display, platform, categories, summary, incident_date, source_type, evidence_path, submitted_by, status)
values ('00000000-0000-0000-0000-0000000101a1', 'GSM 1234', 'green_gsm', '{other}', 'r1', current_date - 1, 'verified_booking', 'a1/1.jpg', '00000000-0000-0000-0000-0000000100a1', 'verified');
set local role service_role;
select is((select platform::text from public_reports where plate = 'GSM1234'), 'green_gsm', 'a verified Green GSM report is public');
reset role;

select * from finish();
rollback;
