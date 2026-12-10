begin;
select plan(9);

insert into auth.users (id, email) values ('00000000-0000-0000-0000-0000000090a1', 'det-pax1@aywait.test');
insert into reports (id, plate_display, platform, categories, summary, incident_date, source_type, evidence_path, submitted_by, status)
values
  ('00000000-0000-0000-0000-0000000091a1', 'DET 1111', 'grab', '{other}', 'r1', current_date - 1, 'verified_booking', 'a1/1.jpg', '00000000-0000-0000-0000-0000000090a1', 'verified'),
  ('00000000-0000-0000-0000-0000000091a2', 'DET 2222', 'grab', '{other}', 'r2', current_date - 1, 'verified_booking', 'a1/2.jpg', '00000000-0000-0000-0000-0000000090a1', 'verified'),
  ('00000000-0000-0000-0000-0000000091a3', 'DET 3333', 'grab', '{other}', 'r3', current_date - 1, 'verified_booking', 'a1/3.jpg', '00000000-0000-0000-0000-0000000090a1', 'verified');
do $$ begin
  for i in 1..3 loop
    perform public.create_dispute_code('det' || i || '@x.test', 'h' || i);
    perform public.check_dispute_code('det' || i || '@x.test', 'h' || i);
  end loop;
end $$;

-- The old signature is gone: two overloads would make a call without p_message ambiguous.
select is((select count(*)::int from pg_proc where proname = 'submit_dispute' and pronamespace = 'public'::regnamespace), 1,
  'one submit_dispute');
select is((select prosecdef from pg_proc where oid = 'public.submit_dispute(text, uuid, public.review_reason, text, text)'::regprocedure),
  true, 'submit_dispute is security definer');

select lives_ok($$select public.submit_dispute('det1@x.test', '00000000-0000-0000-0000-0000000091a1', 'other', null, E'  Case 1234, closed by Grab.\n')$$,
  'reason other with details accepted');
select results_eq($$select reason::text, message, proof_path from review_requests where report_id = '00000000-0000-0000-0000-0000000091a1'$$,
  $$values ('other'::text, 'Case 1234, closed by Grab.'::text, null::text)$$, 'details are stored trimmed');
select is((select status::text from reports where id = '00000000-0000-0000-0000-0000000091a1'), 'contested', 'the report is hidden');

select lives_ok($$select public.submit_dispute('det2@x.test', '00000000-0000-0000-0000-0000000091a2', 'new_owner', null, E' \n ')$$,
  'blank details accepted');
select is((select message from review_requests where report_id = '00000000-0000-0000-0000-0000000091a2'), null, 'blank details stored as null');

select throws_ok($$select public.submit_dispute('det3@x.test', '00000000-0000-0000-0000-0000000091a3', 'other', null, repeat('x', 1001))$$,
  '23514', null, 'details over 1000 characters refused');
select is((select status::text from reports where id = '00000000-0000-0000-0000-0000000091a3'), 'verified', 'a refused dispute leaves the report public');

select * from finish();
rollback;
