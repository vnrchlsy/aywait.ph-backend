-- Report statuses v2: pending / verified / contested / archived.
-- Mapping: pending->pending, published->verified, rejected->archived, removed->archived.

-- Dependents of reports.status: public views and the passenger insert policy
-- (recreated below exactly as before, with 'verified').
drop view public.plate_summary;
drop view public.public_reports;
drop policy "reports_insert_passenger" on public.reports;

create type public.report_status_new as enum ('pending', 'verified', 'contested', 'archived');

alter table public.reports alter column status drop default;
alter table public.reports alter column status type public.report_status_new
  using (case status::text
           when 'published' then 'verified'
           when 'rejected' then 'archived'
           when 'removed' then 'archived'
           else status::text
         end)::public.report_status_new;
alter table public.reports alter column status set default 'pending';

drop type public.report_status;
alter type public.report_status_new rename to report_status;

alter table public.reports add column contested_at timestamptz null;

-- Passenger inserts (latest definition from v1_hardening).
create policy "reports_insert_passenger" on public.reports
  for insert to authenticated
  with check (
    submitted_by = auth.uid()
    and status = 'pending'
    and source_type = 'verified_booking'
    and evidence_path is not null
    and split_part(evidence_path, '/', 1) = auth.uid()::text
    and reviewed_by is null
    and reviewed_at is null
    and admin_note is null
  );

-- Public views (owner rights on purpose: anon has no table access).
create view public.public_reports as
select id, plate, plate_display, platform, categories, summary,
       incident_date, incident_time, area, source_type, source_url, source_site, created_at
from public.reports
where status = 'verified';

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
  where r.status = 'verified'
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
    ) u
    group by u.category
  ) x
) c on true;

alter view public.public_reports set (security_barrier = true);
alter view public.plate_summary set (security_barrier = true);

revoke all on public.public_reports from anon, authenticated;
revoke all on public.plate_summary from anon, authenticated;
grant select on public.public_reports to anon, authenticated;
grant select on public.plate_summary to anon, authenticated;
