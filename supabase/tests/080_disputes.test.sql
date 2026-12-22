begin;
select plan(98);

-- ===== seed =====
insert into auth.users (id, email) values
  ('00000000-0000-0000-0000-0000000080a1', 'dsp-pax1@aywait.test'),
  ('00000000-0000-0000-0000-0000000080a2', 'dsp-pax2@aywait.test'),
  ('00000000-0000-0000-0000-0000000080a3', 'dsp-pax3@aywait.test'),
  ('00000000-0000-0000-0000-0000000080ad', 'dsp-admin@aywait.test');
update profiles set role = 'admin' where id = '00000000-0000-0000-0000-0000000080ad';

-- R1, R2 verified on DSP1234; R3 pending; R6 archived (stale);
-- R4 (uphold), R5 (remove), R7 (email limit), R8 (moved meanwhile), R9 (legacy row) verified.
insert into reports (id, plate_display, platform, categories, summary, incident_date, source_type, evidence_path, submitted_by, status)
values
  ('00000000-0000-0000-0000-0000000081a1', 'DSP 1234', 'grab', '{other}', 'r1', current_date - 1, 'verified_booking', 'a1/1.jpg', '00000000-0000-0000-0000-0000000080a1', 'verified'),
  ('00000000-0000-0000-0000-0000000081a2', 'DSP 1234', 'grab', '{other}', 'r2', current_date - 1, 'verified_booking', 'a1/2.jpg', '00000000-0000-0000-0000-0000000080a1', 'verified'),
  ('00000000-0000-0000-0000-0000000081a3', 'DSP 5678', 'grab', '{other}', 'r3', current_date - 1, 'verified_booking', 'a1/3.jpg', '00000000-0000-0000-0000-0000000080a1', 'pending'),
  ('00000000-0000-0000-0000-0000000081a4', 'UPH 1234', 'grab', '{other}', 'r4', current_date - 1, 'verified_booking', 'a2/4.jpg', '00000000-0000-0000-0000-0000000080a2', 'verified'),
  ('00000000-0000-0000-0000-0000000081a5', 'RMV 1234', 'grab', '{other}', 'r5', current_date - 1, 'verified_booking', 'a2/5.jpg', '00000000-0000-0000-0000-0000000080a2', 'verified'),
  ('00000000-0000-0000-0000-0000000081a6', 'STL 1234', 'grab', '{other}', 'r6', current_date - 1, 'verified_booking', 'a3/6.jpg', '00000000-0000-0000-0000-0000000080a3', 'archived'),
  ('00000000-0000-0000-0000-0000000081a7', 'RTL 1234', 'grab', '{other}', 'r7', current_date - 1, 'verified_booking', 'a3/7.jpg', '00000000-0000-0000-0000-0000000080a3', 'verified'),
  ('00000000-0000-0000-0000-0000000081a8', 'MVD 1234', 'grab', '{other}', 'r8', current_date - 1, 'verified_booking', 'a3/8.jpg', '00000000-0000-0000-0000-0000000080a3', 'verified'),
  ('00000000-0000-0000-0000-0000000081a9', 'LGC 1234', 'grab', '{other}', 'r9', current_date - 1, 'verified_booking', 'a3/9.jpg', '00000000-0000-0000-0000-0000000080a3', 'verified');

-- ===== schema =====
select enum_has_labels('public', 'review_reason',
  array['wrong_plate', 'false_report', 'other', 'new_owner', 'borrowed_vehicle', 'cleared_by_platform', 'unredacted_pii']);
select has_column('public', 'review_requests', 'proof_path', 'review_requests.proof_path exists');
select col_is_null('public', 'review_requests', 'message', 'review_requests.message is nullable');
select has_table('public', 'dispute_codes', 'dispute_codes table exists');
select is((select relrowsecurity from pg_class where oid = 'public.dispute_codes'::regclass), true, 'dispute_codes has RLS on');
select is(has_table_privilege('anon', 'public.dispute_codes', 'select'), false, 'anon has no select on dispute_codes');
select is(has_table_privilege('authenticated', 'public.dispute_codes', 'select'), false, 'authenticated has no select on dispute_codes');

-- ===== function grants =====
select is(has_function_privilege('anon', 'public.submit_dispute(text, uuid, public.review_reason, text, text)', 'execute'), false, 'anon cannot execute submit_dispute');
select is(has_function_privilege('authenticated', 'public.submit_dispute(text, uuid, public.review_reason, text, text)', 'execute'), false, 'authenticated cannot execute submit_dispute');
select is(has_function_privilege('service_role', 'public.submit_dispute(text, uuid, public.review_reason, text, text)', 'execute'), true, 'service_role can execute submit_dispute');
select is(has_function_privilege('anon', 'public.create_dispute_code(text, text)', 'execute')
       or has_function_privilege('authenticated', 'public.create_dispute_code(text, text)', 'execute'), false, 'anon/authenticated cannot execute create_dispute_code');
select is(has_function_privilege('anon', 'public.check_dispute_code(text, text)', 'execute')
       or has_function_privilege('authenticated', 'public.check_dispute_code(text, text)', 'execute'), false, 'anon/authenticated cannot execute check_dispute_code');
select is(has_function_privilege('service_role', 'public.create_dispute_code(text, text)', 'execute')
      and has_function_privilege('service_role', 'public.check_dispute_code(text, text)', 'execute'), true, 'service_role can execute the code functions');
select is(has_function_privilege('authenticated', 'public.resolve_dispute(uuid, text, text)', 'execute')
      and has_function_privilege('authenticated', 'public.remove_report(uuid, text)', 'execute'), true, 'authenticated can execute resolve_dispute and remove_report');
select is(has_function_privilege('anon', 'public.resolve_dispute(uuid, text, text)', 'execute')
       or has_function_privilege('anon', 'public.remove_report(uuid, text)', 'execute'), false, 'anon cannot execute resolve_dispute or remove_report');

-- ===== email codes =====
select is(public.check_dispute_code('nobody@x.test', 'h-any'), false, 'unknown email: check false');
select lives_ok($$select public.create_dispute_code('Code@X.test', 'h-code')$$, 'create code');
select is((select email from dispute_codes where code_hash = 'h-code'), 'code@x.test', 'code email stored lowercase');
select ok((select expires_at = now() + interval '10 minutes' from dispute_codes where code_hash = 'h-code'), 'code expires in 10 minutes');
select is(public.check_dispute_code('code@x.test', 'h-wrong'), false, 'wrong hash: check false');
select is((select attempts from dispute_codes where code_hash = 'h-code'), 1, 'wrong hash: attempts 1');
select is(public.check_dispute_code('CODE@x.test', 'h-code'), true, 'right hash (any email case): check true');
select isnt((select verified_at from dispute_codes where code_hash = 'h-code'), null, 'right hash: verified_at set');

select lives_ok($$select public.create_dispute_code('code@x.test', 'h-code' || g) from generate_series(2, 5) g$$, '2nd-5th code within an hour allowed');
select throws_ok($$select public.create_dispute_code('CODE@x.test', 'h-code6')$$, 'P0001', 'code_rate_limited', '6th code within an hour (any email case) rate limited');

select lives_ok($$select public.create_dispute_code(' A@B.ph ', 'h-ab1')$$, 'create code for padded mixed-case email');
select is((select email from dispute_codes where code_hash = 'h-ab1'), 'a@b.ph', 'padded email stored trimmed and lowercase');
select is(public.check_dispute_code('a@b.ph', 'h-ab1'), true, 'code for '' A@B.ph '' confirmed via ''a@b.ph''');
select lives_ok($$select public.create_dispute_code(case when g % 2 = 0 then 'a@b.ph' else ' A@B.ph ' end, 'h-ab' || g) from generate_series(2, 5) g$$,
  '2nd-5th code for '' A@B.ph '' / ''a@b.ph'' allowed');
select throws_ok($$select public.create_dispute_code('a@b.ph', 'h-ab6')$$, 'P0001', 'code_rate_limited',
  ''' A@B.ph '' and ''a@b.ph'' share one code bucket');

do $$ begin perform public.create_dispute_code('exp@x.test', 'h-exp'); end $$;
update dispute_codes set expires_at = now() - interval '1 second' where code_hash = 'h-exp';
select is(public.check_dispute_code('exp@x.test', 'h-exp'), false, 'expired code: check false');

do $$ begin perform public.create_dispute_code('dead@x.test', 'h-dead'); end $$;
select is((select bool_or(public.check_dispute_code('dead@x.test', 'h-nope')) from generate_series(1, 5)), false, '5 wrong tries: all false');
select is(public.check_dispute_code('dead@x.test', 'h-dead'), false, 'after 5 wrong tries the right hash is refused');

-- ===== submit_dispute =====
select throws_ok($$select public.submit_dispute('d1@x.test', '00000000-0000-0000-0000-0000000081a1', 'new_owner', null)$$,
  'P0001', 'code_not_verified', 'submit without a verified code refused');

do $$ begin
  perform public.create_dispute_code('d1@x.test', 'h-d1');
end $$;
select throws_ok($$select public.submit_dispute('d1@x.test', '00000000-0000-0000-0000-0000000081a1', 'new_owner', null)$$,
  'P0001', 'code_not_verified', 'submit with an unconfirmed code refused');
select ok(public.check_dispute_code('d1@x.test', 'h-d1'), 'd1 code confirmed');

select isnt(public.submit_dispute('D1@x.test', '00000000-0000-0000-0000-0000000081a1', 'new_owner', 'proof/d1.jpg'), null::uuid,
  'verified code + R1 + new_owner returns a dispute id');
select is((select status::text from reports where id = '00000000-0000-0000-0000-0000000081a1'), 'contested', 'R1 contested');
select isnt((select contested_at from reports where id = '00000000-0000-0000-0000-0000000081a1'), null, 'R1 contested_at set');
select is((select status::text from reports where id = '00000000-0000-0000-0000-0000000081a2'), 'verified', 'R2 (same plate) still verified');
select isnt((select used_at from dispute_codes where code_hash = 'h-d1'), null, 'code used_at set');
select results_eq(
  $$select plate, reason::text, message, contact_email, status::text, proof_path
    from review_requests where report_id = '00000000-0000-0000-0000-0000000081a1'$$,
  $$values ('DSP1234'::text, 'new_owner'::text, null::text, 'd1@x.test'::text, 'open'::text, 'proof/d1.jpg'::text)$$,
  'dispute row: plate from report, null message, lowercase email, open, proof path');

select throws_ok($$select public.submit_dispute('d1@x.test', '00000000-0000-0000-0000-0000000081a2', 'new_owner', null)$$,
  'P0001', 'code_not_verified', 'reusing a used code refused');

do $$ begin
  perform public.create_dispute_code('d2@x.test', 'h-d2');
  perform public.check_dispute_code('d2@x.test', 'h-d2');
end $$;
select throws_ok($$select public.submit_dispute('d2@x.test', '00000000-0000-0000-0000-0000000081a2', 'wrong_plate', null)$$,
  'P0001', 'dispute_active', 'second dispute on a plate with an open dispute refused');
select is((select status::text from reports where id = '00000000-0000-0000-0000-0000000081a2'), 'verified', 'R2 stays verified after refused dispute');
select is((select used_at from dispute_codes where code_hash = 'h-d2'), null, 'refused dispute does not consume the code');

do $$ begin
  perform public.create_dispute_code('d3@x.test', 'h-d3');
  perform public.check_dispute_code('d3@x.test', 'h-d3');
end $$;
select throws_ok($$select public.submit_dispute('d3@x.test', '00000000-0000-0000-0000-0000000081a3', 'new_owner', null)$$,
  'P0001', 'report_not_disputable', 'pending report not disputable');
select throws_ok($$select public.submit_dispute('d3@x.test', '00000000-0000-0000-0000-0000000081a6', 'new_owner', null)$$,
  'P0001', 'report_not_disputable', 'archived report not disputable');
select throws_ok($$select public.submit_dispute('d3@x.test', '00000000-0000-0000-0000-0000000081ff', 'new_owner', null)$$,
  'P0001', 'report_not_disputable', 'unknown report not disputable');
select throws_ok($$select public.submit_dispute('d3@x.test', '00000000-0000-0000-0000-0000000081a4', null, null)$$,
  'P0001', 'invalid_reason', 'missing reason refused');
select throws_ok($$select public.submit_dispute('d3@x.test', '00000000-0000-0000-0000-0000000081a4', 'false_report', null)$$,
  'P0001', 'invalid_reason', 'legacy reason false_report refused');

-- ===== resolve_dispute =====
create temp table d1_dispute as
  select id from review_requests where report_id = '00000000-0000-0000-0000-0000000081a1';
grant select on d1_dispute to authenticated;
select is((select count(*)::int from d1_dispute), 1, 'd1 dispute id captured');

set local role authenticated;
set local request.jwt.claims = '{"sub":"00000000-0000-0000-0000-0000000080a1","role":"authenticated"}';
select throws_ok($$select * from public.resolve_dispute((select id from d1_dispute), 'reject', 'x')$$,
  '42501', null, 'non-admin cannot resolve');
select throws_ok($$select public.remove_report('00000000-0000-0000-0000-0000000081a2', 'x')$$,
  '42501', null, 'non-admin cannot remove a report');

set local role authenticated;
set local request.jwt.claims = '{"sub":"00000000-0000-0000-0000-0000000080ad","role":"authenticated"}';
select throws_ok($$select * from public.resolve_dispute((select id from d1_dispute), 'maybe', 'x')$$,
  'P0001', 'invalid_outcome', 'unknown outcome refused');
select results_eq($$select * from public.resolve_dispute((select id from d1_dispute), 'reject', 'Report stands')$$,
  $$values ('d1@x.test'::text, 'DSP1234'::text, 'reject'::text, true)$$,
  'admin reject returns contact email, plate, outcome, report_moved true');
select throws_ok($$select * from public.resolve_dispute((select id from d1_dispute), 'uphold', 'again')$$,
  'P0001', 'dispute_not_open', 'second resolve refused');
reset role;

select results_eq(
  $$select status::text, contested_at, reviewed_by, admin_note from reports where id = '00000000-0000-0000-0000-0000000081a1'$$,
  $$values ('verified'::text, null::timestamptz, '00000000-0000-0000-0000-0000000080ad'::uuid, 'Report stands'::text)$$,
  'reject: R1 verified, contested_at null, reviewed_by admin, note');
select results_eq(
  $$select status::text, resolved_by, admin_note from review_requests where id = (select id from d1_dispute)$$,
  $$values ('kept'::text, '00000000-0000-0000-0000-0000000080ad'::uuid, 'Report stands'::text)$$,
  'reject: dispute kept, resolved_by admin, note');
select isnt((select resolved_at from review_requests where id = (select id from d1_dispute)), null, 'reject: resolved_at set');

select throws_ok($$select public.submit_dispute('d2@x.test', '00000000-0000-0000-0000-0000000081a1', 'wrong_plate', null)$$,
  'P0001', 'dispute_recent', 'the same report cannot be disputed again within 30 days');
select lives_ok($$select public.submit_dispute('d2@x.test', '00000000-0000-0000-0000-0000000081a2', 'wrong_plate', null)$$,
  'another report on the plate can be disputed once the first is settled');

-- uphold path on a fresh plate
do $$ begin
  perform public.create_dispute_code('d4@x.test', 'h-d4');
  perform public.check_dispute_code('d4@x.test', 'h-d4');
  perform public.submit_dispute(' D4@X.test ', '00000000-0000-0000-0000-0000000081a4', 'cleared_by_platform');
end $$;
select is((select contact_email from review_requests where report_id = '00000000-0000-0000-0000-0000000081a4'), 'd4@x.test',
  'submit with padded mixed-case email uses the same code and stores the trimmed email');
update reports set admin_note = 'Earlier note' where id = '00000000-0000-0000-0000-0000000081a4';
set local role authenticated;
select results_eq($$select outcome, report_moved from public.resolve_dispute(
    (select id from public.review_requests where report_id = '00000000-0000-0000-0000-0000000081a4'), 'uphold')$$,
  $$values ('uphold'::text, true)$$, 'admin uphold without a note: report_moved true');
reset role;
select is((select admin_note from reports where id = '00000000-0000-0000-0000-0000000081a4'), 'Earlier note',
  'resolve with null note keeps the earlier report note');
select results_eq(
  $$select r.status::text, r.contested_at, rr.status::text from reports r join review_requests rr on rr.report_id = r.id
    where r.id = '00000000-0000-0000-0000-0000000081a4'$$,
  $$values ('archived'::text, null::timestamptz, 'removed'::text)$$,
  'uphold: report archived, contested_at null, dispute removed');

-- stale resolve: report was archived while its dispute was open -> report must not be revived
insert into review_requests (plate, report_id, reason, contact_email)
values ('STL1234', '00000000-0000-0000-0000-0000000081a6', 'wrong_plate', 'stale@x.test');
set local role authenticated;
select results_eq($$select report_moved from public.resolve_dispute(
    (select id from public.review_requests where report_id = '00000000-0000-0000-0000-0000000081a6'), 'reject', 'late')$$,
  $$values (false)$$, 'reject on a dispute whose report is no longer contested: report_moved false');
reset role;
select is((select status::text from reports where id = '00000000-0000-0000-0000-0000000081a6'), 'archived',
  'stale reject leaves a non-contested report unchanged');

-- report set back to verified by an admin while the dispute was open -> uphold must not archive it
do $$ begin
  perform public.create_dispute_code('d8@x.test', 'h-d8');
  perform public.check_dispute_code('d8@x.test', 'h-d8');
  perform public.submit_dispute('d8@x.test', '00000000-0000-0000-0000-0000000081a8', 'borrowed_vehicle', null);
end $$;
update reports set status = 'verified', contested_at = null where id = '00000000-0000-0000-0000-0000000081a8';
set local role authenticated;
select results_eq($$select outcome, report_moved from public.resolve_dispute(
    (select id from public.review_requests where report_id = '00000000-0000-0000-0000-0000000081a8'), 'uphold', 'late uphold')$$,
  $$values ('uphold'::text, false)$$, 'uphold after report was set to verified meanwhile: report_moved false');
reset role;
select results_eq(
  $$select r.status::text, rr.status::text from reports r join review_requests rr on rr.report_id = r.id
    where r.id = '00000000-0000-0000-0000-0000000081a8'$$,
  $$values ('verified'::text, 'removed'::text)$$,
  'moved-meanwhile: dispute closed, report stays verified');

-- ===== remove_report =====
do $$ begin
  perform public.create_dispute_code('d5@x.test', 'h-d5');
  perform public.check_dispute_code('d5@x.test', 'h-d5');
  perform public.submit_dispute('d5@x.test', '00000000-0000-0000-0000-0000000081a5', 'unredacted_pii');
end $$;
select is((select status::text from reports where id = '00000000-0000-0000-0000-0000000081a5'), 'contested', 'R5 contested by dispute');
set local role authenticated;
select results_eq($$select contact_email, plate from public.remove_report('00000000-0000-0000-0000-0000000081a5', 'Shows a face')$$,
  $$values ('d5@x.test'::text, 'RMV1234'::text)$$, 'admin removes contested report: returns the dispute it closed (email, plate)');
reset role;
select results_eq(
  $$select status::text, contested_at, admin_note from reports where id = '00000000-0000-0000-0000-0000000081a5'$$,
  $$values ('archived'::text, null::timestamptz, 'Shows a face'::text)$$,
  'remove: report archived, contested_at null');
select results_eq(
  $$select status::text, admin_note, resolved_by from review_requests where report_id = '00000000-0000-0000-0000-0000000081a5'$$,
  $$values ('removed'::text, 'Report removed by a moderator'::text, '00000000-0000-0000-0000-0000000080ad'::uuid)$$,
  'remove: open dispute removed with moderator note');
update reports set admin_note = 'Pending note' where id = '00000000-0000-0000-0000-0000000081a3';
set local role authenticated;
select is_empty($$select * from public.remove_report('00000000-0000-0000-0000-0000000081a3')$$,
  'admin removes a pending report without a note: no dispute closed, no rows returned');
reset role;
select results_eq($$select status::text, admin_note from reports where id = '00000000-0000-0000-0000-0000000081a3'$$,
  $$values ('archived'::text, 'Pending note'::text)$$, 'pending report archived; null note keeps the earlier note');
set local role authenticated;
select is_empty($$select * from public.remove_report('00000000-0000-0000-0000-0000000081a5', 'again')$$,
  'removing an already-removed report returns no rows (its dispute is already closed)');
select is_empty($$select * from public.remove_report('00000000-0000-0000-0000-0000000081ff')$$,
  'removing an unknown report returns no rows');
reset role;
select is((select admin_note from reports where id = '00000000-0000-0000-0000-0000000081a5'), 'Shows a face',
  'removing an already-archived report changes nothing');
select is((select pg_get_function_result('public.remove_report(uuid, text)'::regprocedure)),
  'TABLE(contact_email text, plate text)', 'remove_report returns table(contact_email, plate)');
select is((select prosecdef from pg_proc where oid = 'public.remove_report(uuid, text)'::regprocedure), true,
  'remove_report is security definer');

-- ===== legacy plate-level rows (report_id null) do not block disputes =====
insert into review_requests (plate, reason, message, contact_email)
values ('LGC1234', 'false_report', 'legacy plate-level request', 'legacy@x.test');
do $$ begin
  perform public.create_dispute_code('d9@x.test', 'h-d9');
  perform public.check_dispute_code('d9@x.test', 'h-d9');
end $$;
select lives_ok($$select public.submit_dispute('d9@x.test', '00000000-0000-0000-0000-0000000081a9', 'wrong_plate')$$,
  'open legacy row with report_id null on the plate does not block a dispute');
select is((select status::text from reports where id = '00000000-0000-0000-0000-0000000081a9'), 'contested', 'R9 contested');

-- ===== per-email limit still applies =====
insert into review_requests (plate, reason, contact_email) values
  ('LIM0001', 'wrong_plate', 'busy@x.test'), ('LIM0002', 'wrong_plate', 'busy@x.test'), ('LIM0003', 'wrong_plate', 'busy@x.test');
do $$ begin
  perform public.create_dispute_code('busy@x.test', 'h-busy');
  perform public.check_dispute_code('busy@x.test', 'h-busy');
end $$;
select throws_ok($$select public.submit_dispute('busy@x.test', '00000000-0000-0000-0000-0000000081a7', 'new_owner', null)$$,
  'P0001', 'rate_limited', '4th dispute from one email in 24h rate limited');
select is((select status::text from reports where id = '00000000-0000-0000-0000-0000000081a7'), 'verified', 'rate-limited dispute leaves report verified');

-- ===== proof bucket =====
select is((select public from storage.buckets where id = 'dispute-proof'), false, 'dispute-proof bucket is private');
select is((select file_size_limit from storage.buckets where id = 'dispute-proof'), 5242880::bigint, 'dispute-proof limit is 5 MB');
select is((select allowed_mime_types from storage.buckets where id = 'dispute-proof'),
  array['image/jpeg','image/png','image/webp'], 'dispute-proof mime types');

insert into storage.objects (bucket_id, name) values ('dispute-proof', 'seed/proof.jpg');
set local role authenticated;
set local request.jwt.claims = '{"sub":"00000000-0000-0000-0000-0000000080a1","role":"authenticated"}';
select is((select count(*)::int from storage.objects where bucket_id = 'dispute-proof'), 0, 'passenger cannot read dispute proof');
select throws_ok($$insert into storage.objects (bucket_id, name) values ('dispute-proof', 'x/forged.jpg')$$,
  '42501', null, 'passenger cannot upload dispute proof');
reset role;
set local role anon;
select is((select count(*)::int from storage.objects where bucket_id = 'dispute-proof'), 0, 'anon cannot read dispute proof');
reset role;
set local role authenticated;
set local request.jwt.claims = '{"sub":"00000000-0000-0000-0000-0000000080ad","role":"authenticated"}';
select is((select count(*)::int from storage.objects where bucket_id = 'dispute-proof'), 1, 'admin can read dispute proof');
reset role;

-- Delete: admins only (the storage API path; the GUC lets SQL delete here).
set local storage.allow_delete_query = 'true';
insert into storage.objects (bucket_id, name) values ('evidence', 'seed/evidence-keep.jpg');
select ok(exists(select 1 from pg_policies where schemaname = 'storage' and tablename = 'objects'
                 and policyname = 'dispute_proof_admin_delete' and cmd = 'DELETE'),
  'dispute_proof_admin_delete policy exists');
set local role authenticated;
set local request.jwt.claims = '{"sub":"00000000-0000-0000-0000-0000000080a1","role":"authenticated"}';
delete from storage.objects where bucket_id = 'dispute-proof';
reset role;
select is((select count(*)::int from storage.objects where bucket_id = 'dispute-proof'), 1, 'passenger cannot delete dispute proof');
set local role authenticated;
delete from storage.objects where bucket_id = 'evidence';
reset role;
select is((select count(*)::int from storage.objects where bucket_id = 'evidence' and name = 'seed/evidence-keep.jpg'), 1, 'passenger cannot delete evidence');
set local role anon;
delete from storage.objects where bucket_id = 'dispute-proof';
reset role;
select is((select count(*)::int from storage.objects where bucket_id = 'dispute-proof'), 1, 'anon cannot delete dispute proof');
set local role authenticated;
set local request.jwt.claims = '{"sub":"00000000-0000-0000-0000-0000000080ad","role":"authenticated"}';
delete from storage.objects where bucket_id = 'evidence' and name = 'seed/evidence-keep.jpg';
delete from storage.objects where bucket_id = 'dispute-proof' and name = 'seed/proof.jpg';
reset role;
select is((select count(*)::int from storage.objects where bucket_id = 'dispute-proof'), 0, 'admin can delete dispute proof');
select is((select count(*)::int from storage.objects where bucket_id = 'evidence' and name = 'seed/evidence-keep.jpg'), 0,
  'admin can delete evidence objects');

select * from finish();
rollback;
