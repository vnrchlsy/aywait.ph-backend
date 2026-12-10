-- No-account disputes: email codes, submit-and-hide in one transaction, admin resolve/remove,
-- private proof-photo bucket. A dispute is a review_requests row naming exactly one report.

-- ===== review_requests: message optional, proof photo path =====
-- review_requests_message_length (1..1000) still applies when message is not null.
alter table public.review_requests alter column message drop not null;
alter table public.review_requests add column proof_path text null;

create index review_requests_plate_created_at_idx on public.review_requests (plate, created_at);

-- ===== email codes =====
-- Only a SHA-256 hash of the 6-digit code is stored (hashed in Node, compared here).
create table public.dispute_codes (
  id uuid primary key default gen_random_uuid(),
  email text not null,
  code_hash text not null,
  expires_at timestamptz not null,
  attempts int not null default 0,
  verified_at timestamptz,
  used_at timestamptz,
  created_at timestamptz default now()
);

create index dispute_codes_email_created_at_idx on public.dispute_codes (email, created_at);

alter table public.dispute_codes enable row level security;
revoke all on public.dispute_codes from anon, authenticated;

-- Emails are keyed as lower(trim(email)) everywhere, so case and stray spaces share one bucket.

-- Issue a code: at most 5 per email per hour; valid 10 minutes.
create function public.create_dispute_code(p_email text, p_code_hash text)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_email text := lower(trim(p_email));
begin
  perform pg_advisory_xact_lock(hashtext('dispute_code:' || coalesce(v_email, '')));

  if (select count(*) from public.dispute_codes dc
      where dc.email = v_email
        and dc.created_at > now() - interval '1 hour') >= 5 then
    raise exception 'code_rate_limited';
  end if;

  insert into public.dispute_codes (email, code_hash, expires_at)
  values (v_email, p_code_hash, now() + interval '10 minutes');
end;
$$;

-- Check a code against the newest live one (unexpired, unused, fewer than 5 wrong tries).
-- Match marks it verified; mismatch counts a wrong try.
create function public.check_dispute_code(p_email text, p_code_hash text)
returns boolean
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_id uuid;
  v_hash text;
begin
  select dc.id, dc.code_hash into v_id, v_hash
  from public.dispute_codes dc
  where dc.email = lower(trim(p_email))
    and dc.expires_at > now()
    and dc.used_at is null
    and dc.attempts < 5
  order by dc.created_at desc, dc.id desc
  limit 1
  for update;

  if v_id is null then
    return false;
  end if;

  if v_hash = p_code_hash then
    update public.dispute_codes set verified_at = now() where id = v_id;
    return true;
  end if;

  update public.dispute_codes set attempts = attempts + 1 where id = v_id;
  return false;
end;
$$;

-- ===== submit: save the dispute and hide the report in one transaction =====
create function public.submit_dispute(p_email text, p_report_id uuid, p_reason public.review_reason, p_proof_path text default null)
returns uuid
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_email text := lower(trim(p_email));
  v_code_id uuid;
  v_plate text;
  v_status public.report_status;
  v_id uuid;
begin
  -- A code confirmed in the last 30 minutes and never used. Row lock: one code, one dispute.
  select dc.id into v_code_id
  from public.dispute_codes dc
  where dc.email = v_email
    and dc.verified_at > now() - interval '30 minutes'
    and dc.used_at is null
  order by dc.verified_at desc, dc.id desc
  limit 1
  for update;

  if v_code_id is null then
    raise exception 'code_not_verified';
  end if;

  -- The report must be publicly visible; lock it so it cannot change before it is hidden.
  select r.plate, r.status into v_plate, v_status
  from public.reports r
  where r.id = p_report_id
  for update;

  if v_plate is null or v_status <> 'verified' then
    raise exception 'report_not_disputable';
  end if;

  -- Serialize disputes per plate so concurrent submits cannot both pass the checks below.
  -- Only disputes (report_id set) count; legacy plate-level review rows do not block.
  perform pg_advisory_xact_lock(hashtext(v_plate));

  if exists (select 1 from public.review_requests rr
             where rr.plate = v_plate and rr.report_id is not null and rr.status = 'open') then
    raise exception 'dispute_active';
  end if;

  if exists (select 1 from public.review_requests rr
             where rr.plate = v_plate and rr.report_id is not null
               and rr.created_at > now() - interval '30 days') then
    raise exception 'dispute_recent';
  end if;

  if p_reason is null
     or p_reason not in ('new_owner', 'borrowed_vehicle', 'cleared_by_platform', 'wrong_plate', 'unredacted_pii') then
    raise exception 'invalid_reason';
  end if;

  -- review_requests_rate_limit (3 per email per 24 h) still fires here: 'rate_limited'.
  insert into public.review_requests (plate, report_id, reason, message, contact_email, proof_path)
  values (v_plate, p_report_id, p_reason, null, v_email, p_proof_path)
  returning id into v_id;

  update public.dispute_codes set used_at = now() where id = v_code_id;

  update public.reports
  set status = 'contested', contested_at = now()
  where id = p_report_id;

  return v_id;
end;
$$;

-- ===== admin: resolve a dispute =====
-- uphold -> dispute removed, report archived; reject -> dispute kept, report verified.
-- Only an open dispute is resolved, and only a contested report is moved (stale clicks are no-ops
-- on the report); report_moved says whether this call changed the report's status.
-- A null note keeps the report's earlier admin_note. Lock order report -> dispute, same as remove_report.
create function public.resolve_dispute(p_id uuid, p_outcome text, p_note text default null)
returns table (contact_email text, plate text, outcome text, report_moved boolean)
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_report_id uuid;
  v_dispute public.review_requests%rowtype;
  v_moved boolean := false;
begin
  if not public.is_admin() then
    raise exception 'forbidden' using errcode = '42501';
  end if;

  if p_outcome is null or p_outcome not in ('uphold', 'reject') then
    raise exception 'invalid_outcome';
  end if;

  select rr.report_id into v_report_id from public.review_requests rr where rr.id = p_id;
  if v_report_id is not null then
    perform 1 from public.reports r where r.id = v_report_id for update;
  end if;

  select rr.* into v_dispute from public.review_requests rr where rr.id = p_id for update;
  if v_dispute.id is null or v_dispute.status <> 'open' then
    raise exception 'dispute_not_open';
  end if;

  update public.review_requests rr
  set status = case p_outcome when 'uphold' then 'removed'::public.review_status
                              else 'kept'::public.review_status end,
      resolved_by = auth.uid(),
      resolved_at = now(),
      admin_note = p_note
  where rr.id = p_id;

  if v_dispute.report_id is not null then
    update public.reports r
    set status = case p_outcome when 'uphold' then 'archived'::public.report_status
                                else 'verified'::public.report_status end,
        contested_at = null,
        reviewed_by = auth.uid(),
        reviewed_at = now(),
        admin_note = coalesce(p_note, r.admin_note)
    where r.id = v_dispute.report_id
      and r.status = 'contested';
    v_moved := found;
  end if;

  return query select v_dispute.contact_email, v_dispute.plate, p_outcome, v_moved;
end;
$$;

-- ===== admin: remove a report (from any visible or pending state) =====
create function public.remove_report(p_id uuid, p_note text default null)
returns void
language plpgsql
security definer
set search_path = ''
as $$
begin
  if not public.is_admin() then
    raise exception 'forbidden' using errcode = '42501';
  end if;

  update public.reports r
  set status = 'archived',
      contested_at = null,
      reviewed_by = auth.uid(),
      reviewed_at = now(),
      admin_note = coalesce(p_note, r.admin_note)
  where r.id = p_id
    and r.status in ('verified', 'contested', 'pending');

  update public.review_requests rr
  set status = 'removed',
      resolved_by = auth.uid(),
      resolved_at = now(),
      admin_note = 'Report removed by a moderator'
  where rr.report_id = p_id
    and rr.status = 'open';
end;
$$;

-- ===== execute grants =====
revoke execute on function public.create_dispute_code(text, text) from public, anon, authenticated;
revoke execute on function public.check_dispute_code(text, text) from public, anon, authenticated;
revoke execute on function public.submit_dispute(text, uuid, public.review_reason, text) from public, anon, authenticated;
grant execute on function public.create_dispute_code(text, text) to service_role;
grant execute on function public.check_dispute_code(text, text) to service_role;
grant execute on function public.submit_dispute(text, uuid, public.review_reason, text) to service_role;

revoke execute on function public.resolve_dispute(uuid, text, text) from public, anon;
revoke execute on function public.remove_report(uuid, text) from public, anon;
grant execute on function public.resolve_dispute(uuid, text, text) to authenticated;
grant execute on function public.remove_report(uuid, text) to authenticated;

-- ===== private proof-photo bucket =====
-- Uploads come from the server with the service role (no insert policy); only admins read.
insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values ('dispute-proof', 'dispute-proof', false, 5242880, array['image/jpeg','image/png','image/webp'])
on conflict (id) do update
  set public = excluded.public,
      file_size_limit = excluded.file_size_limit,
      allowed_mime_types = excluded.allowed_mime_types;

create policy dispute_proof_admin_select on storage.objects
  for select to authenticated
  using (bucket_id = 'dispute-proof' and public.is_admin());
