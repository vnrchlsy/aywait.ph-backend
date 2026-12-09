begin;
select plan(12);

select lives_ok($$insert into review_requests (id, plate, reason, message, contact_email)
  values ('00000000-0000-0000-0000-0000000000e1', 'abc 1234', 'wrong_plate', 'please check', 'Driver@Example.COM')$$,
  'valid review request accepted');
select is((select plate from review_requests where id = '00000000-0000-0000-0000-0000000000e1'), 'ABC1234', 'plate normalized by trigger');
select is((select contact_email from review_requests where id = '00000000-0000-0000-0000-0000000000e1'), 'driver@example.com', 'contact_email stored lowercase');
select is((select status::text from review_requests where id = '00000000-0000-0000-0000-0000000000e1'), 'open', 'status defaults to open');

select lives_ok($$insert into review_requests (id, plate, reason, message, contact_email)
  values ('00000000-0000-0000-0000-0000000000e2', 'ABC1234', 'new_owner', null, 'other4@example.com')$$,
  'null message accepted');
select is((select message from review_requests where id = '00000000-0000-0000-0000-0000000000e2'), null, 'message stored as null');

select throws_ok(format($$insert into review_requests (plate, reason, message, contact_email)
  values ('ABC1234', 'other', %L, 'other1@example.com')$$, repeat('x', 1001)),
  '23514', 'new row for relation "review_requests" violates check constraint "review_requests_message_length"', '1001-char message rejected');

select throws_ok($$insert into review_requests (plate, reason, message, contact_email)
  values ('AB', 'other', 'x', 'other2@example.com')$$,
  '23514', 'new row for relation "review_requests" violates check constraint "review_requests_plate_format"', 'bad plate rejected');

select throws_ok($$insert into review_requests (plate, reason, message, contact_email)
  values ('ABC1234', 'other', 'x', 'not-an-email')$$,
  '23514', 'new row for relation "review_requests" violates check constraint "review_requests_contact_email_format"', 'bad email rejected');

select throws_ok($$insert into review_requests (plate, report_id, reason, message, contact_email)
  values ('ABC1234', '00000000-0000-0000-0000-0000000000ff', 'false_report', 'x', 'other3@example.com')$$,
  '23503', 'insert or update on table "review_requests" violates foreign key constraint "review_requests_report_id_fkey"', 'nonexistent report_id rejected');

-- Rate limit: 1 already from driver@example.com; 2 more allowed (backdated created_at is forced to now()), 4th rejected.
select lives_ok($$insert into review_requests (plate, reason, message, contact_email, created_at)
  values ('ABC1234', 'other', 'x', 'DRIVER@example.com', now() - interval '3 days'),
         ('ABC1234', 'other', 'x', 'driver@example.com', now() - interval '3 days')$$,
  'second and third request allowed; created_at backdating ignored');

select throws_ok($$insert into review_requests (plate, reason, message, contact_email)
  values ('ABC1234', 'other', 'x', 'Driver@example.com')$$,
  'P0001', 'rate_limited', '4th request from same email (case-insensitive) in 24h rate limited');

select * from finish();
rollback;
