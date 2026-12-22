-- Launch blockers: no bulk copying of public reports, less identifying detail, and fairer counts and disputes.

-- ===== public views =====
-- public_reports: no time or area (the rider could match them to a booking), and harassment reports show
-- only the month (incident_date is the first of that month). Moderators still see everything in reports.
-- plate_summary: source_count counts different reporters (a passenger once, each public post link once), so
-- one person cannot get a plate flagged; under_review_count counts reports hidden by an open dispute;
-- last_incident_date is the first of the month.
drop view public.plate_summary;
drop view public.public_reports;

create view public.public_reports as
select id, plate, plate_display, platform, categories, summary,
       case when 'harassment' = any(categories)
            then date_trunc('month', incident_date::timestamp)::date
            else incident_date end as incident_date,
       source_type, source_url, source_site, created_at
from public.reports
where status = 'verified'
  and incident_date >= ((now() at time zone 'Asia/Manila')::date - interval '18 months');

create view public.plate_summary as
select p.plate,
       p.plate_display,
       p.report_count,
       p.source_count,
       p.under_review_count,
       coalesce(c.category_counts, '{}'::jsonb) as category_counts,
       p.last_incident_date
from (
  select r.plate,
         (array_agg(r.plate_display order by r.created_at desc, r.id))[1] as plate_display,
         (count(*) filter (where r.status = 'verified'))::int as report_count,
         (count(distinct case when r.source_type = 'public_post' then r.source_url
                              else coalesce(r.submitted_by, r.id)::text end)
            filter (where r.status = 'verified'))::int as source_count,
         (count(*) filter (where r.status = 'contested'))::int as under_review_count,
         date_trunc('month', (max(r.incident_date) filter (where r.status = 'verified'))::timestamp)::date as last_incident_date
  from public.reports r
  where r.status in ('verified', 'contested')
    and r.incident_date >= ((now() at time zone 'Asia/Manila')::date - interval '18 months')
  group by r.plate
) p
left join lateral (
  select jsonb_object_agg(x.category, x.n) as category_counts
  from (
    select u.category, count(*)::int as n
    from (
      select distinct r.id, cat::text as category
      from public.reports r, unnest(r.categories) as cat
      where r.plate = p.plate and r.status = 'verified'
        and r.incident_date >= ((now() at time zone 'Asia/Manila')::date - interval '18 months')
    ) u
    group by u.category
  ) x
) c on true;

alter view public.public_reports set (security_barrier = true);
alter view public.plate_summary set (security_barrier = true);

-- The public key ships in the browser, so with it anyone could copy every report in one request.
-- Only the site's server (service role) reads these views, one plate at a time.
revoke all on public.public_reports from public, anon, authenticated;
revoke all on public.plate_summary from public, anon, authenticated;
grant select on public.public_reports to service_role;
grant select on public.plate_summary to service_role;

-- ===== disputes: the 30-day limit is per report =====
-- Still one open dispute per plate at a time, so one person cannot hide a plate's whole history at once.
create or replace function public.submit_dispute(p_email text, p_report_id uuid, p_reason public.review_reason, p_proof_path text default null, p_message text default null)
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

  -- Per report, not per plate: one bogus dispute must not lock an owner out of the plate's other reports.
  if exists (select 1 from public.review_requests rr
             where rr.report_id = p_report_id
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
