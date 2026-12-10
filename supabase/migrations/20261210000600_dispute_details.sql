-- The dispute form gains an optional "Supporting details" note and an "Other privacy or accuracy concern"
-- reason. submit_dispute takes the note as p_message (blank is stored as null; review_requests_message_length
-- still caps it at 1000) and accepts reason 'other'. Everything else is unchanged.
-- The old signature is dropped so a four-argument call resolves to this function.

drop function public.submit_dispute(text, uuid, public.review_reason, text);

create function public.submit_dispute(p_email text, p_report_id uuid, p_reason public.review_reason, p_proof_path text default null, p_message text default null)
returns uuid
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_email text := lower(trim(p_email));
  v_message text := nullif(btrim(p_message, E' \t\r\n'), '');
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
     or p_reason not in ('new_owner', 'borrowed_vehicle', 'cleared_by_platform', 'wrong_plate', 'unredacted_pii', 'other') then
    raise exception 'invalid_reason';
  end if;

  -- review_requests_rate_limit (3 per email per 24 h) still fires here: 'rate_limited'.
  insert into public.review_requests (plate, report_id, reason, message, contact_email, proof_path)
  values (v_plate, p_report_id, p_reason, v_message, v_email, p_proof_path)
  returning id into v_id;

  update public.dispute_codes set used_at = now() where id = v_code_id;

  update public.reports
  set status = 'contested', contested_at = now()
  where id = p_report_id;

  return v_id;
end;
$$;

revoke execute on function public.submit_dispute(text, uuid, public.review_reason, text, text) from public, anon, authenticated;
grant execute on function public.submit_dispute(text, uuid, public.review_reason, text, text) to service_role;
