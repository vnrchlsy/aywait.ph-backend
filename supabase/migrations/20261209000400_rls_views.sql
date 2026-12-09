-- Force server-side timestamps on insert so the rate limit cannot be dodged by backdating.
-- Trigger name sorts before reports_rate_limit, so it fires first.
create function public.reports_force_timestamps() returns trigger
language plpgsql as $$
begin
  new.created_at := now();
  new.updated_at := now();
  return new;
end;
$$;

create trigger reports_force_timestamps
before insert on public.reports
for each row execute function public.reports_force_timestamps();

-- Table privileges: default Supabase grants are too broad.
revoke all on public.reports from anon;
revoke all on public.reports from authenticated;
grant select, insert, update, delete on public.reports to authenticated;

revoke all on public.review_requests from anon;
revoke all on public.review_requests from authenticated;
-- Admin-only via RLS; inserts come from the service role, so no insert grant.
grant select, update, delete on public.review_requests to authenticated;

alter table public.reports enable row level security;
alter table public.review_requests enable row level security;

create policy "reports_insert_passenger" on public.reports
  for insert to authenticated
  with check (
    submitted_by = auth.uid()
    and status = 'pending'
    and source_type = 'verified_booking'
    and evidence_path is not null
    and reviewed_by is null
    and reviewed_at is null
    and admin_note is null
  );

create policy "reports_select_own" on public.reports
  for select to authenticated
  using (submitted_by = auth.uid());

create policy "reports_admin_all" on public.reports
  for all to authenticated
  using (public.is_admin())
  with check (public.is_admin());

create policy "review_requests_admin_all" on public.review_requests
  for all to authenticated
  using (public.is_admin())
  with check (public.is_admin());

-- Public views (owner rights on purpose: anon has no table access).
create view public.public_reports as
select id, plate, plate_display, platform, categories, summary,
       incident_date, incident_time, area, source_type, source_url, source_site, created_at
from public.reports
where status = 'published';

create view public.plate_summary as
select p.plate,
       p.plate_display,
       p.report_count,
       coalesce(c.category_counts, '{}'::jsonb) as category_counts,
       p.last_incident_date
from (
  select r.plate,
         (array_agg(r.plate_display order by r.created_at desc, r.id))[1] as plate_display,
         count(*)::int as report_count,
         max(r.incident_date) as last_incident_date
  from public.reports r
  where r.status = 'published'
  group by r.plate
) p
left join lateral (
  select jsonb_object_agg(x.category, x.n) as category_counts
  from (
    select u.category, count(*)::int as n
    from (
      select distinct r.id, cat::text as category
      from public.reports r, unnest(r.categories) as cat
      where r.plate = p.plate and r.status = 'published'
    ) u
    group by u.category
  ) x
) c on true;

revoke all on public.public_reports from anon, authenticated;
revoke all on public.plate_summary from anon, authenticated;
grant select on public.public_reports to anon, authenticated;
grant select on public.plate_summary to anon, authenticated;
