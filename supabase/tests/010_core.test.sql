begin;
select plan(8);

select is(normalize_plate('abc-1234'), 'ABC1234');
select is(normalize_plate(' ABC 1234 '), 'ABC1234');
select is(normalize_plate('123 abc'), '123ABC');
select is(normalize_plate(null), '');

insert into auth.users (id, email) values ('00000000-0000-0000-0000-0000000000a1', 'p@aywait.test');
select is((select role::text from profiles where id = '00000000-0000-0000-0000-0000000000a1'), 'passenger');

set local role authenticated;
set local request.jwt.claims = '{"sub":"00000000-0000-0000-0000-0000000000a1","role":"authenticated"}';
select is(is_admin(), false);
select is((select count(*)::int from profiles), 1);

reset role;
update profiles set role = 'admin' where id = '00000000-0000-0000-0000-0000000000a1';
set local role authenticated;
set local request.jwt.claims = '{"sub":"00000000-0000-0000-0000-0000000000a1","role":"authenticated"}';
select is(is_admin(), true);

select * from finish();
rollback;
