-- Hide reports whose incident is more than 18 months old (Manila date) from the public views.
-- Nothing is deleted: moderators still see every report through the reports table.

create or replace view public.public_reports as
select id, plate, plate_display, platform, categories, summary,
       incident_date, incident_time, area, source_type, source_url, source_site, created_at
from public.reports
where status = 'verified'
  and incident_date >= ((now() at time zone 'Asia/Manila')::date - interval '18 months');

create or replace view public.plate_summary as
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

revoke all on public.public_reports from anon, authenticated;
revoke all on public.plate_summary from anon, authenticated;
grant select on public.public_reports to anon, authenticated;
grant select on public.plate_summary to anon, authenticated;
