create table public.reports (
  id uuid primary key default gen_random_uuid(),
  plate text not null,
  plate_display text not null,
  platform public.platform not null,
  categories public.report_category[] not null,
  summary text not null,
  incident_date date not null,
  incident_time time,
  area text,
  source_type public.source_type not null,
  source_url text,
  source_site public.source_site,
  evidence_path text,
  status public.report_status not null default 'pending',
  submitted_by uuid not null references public.profiles (id),
  reviewed_by uuid references public.profiles (id),
  reviewed_at timestamptz,
  admin_note text,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  constraint reports_plate_format check (plate ~ '^[A-Z0-9]{3,8}$'),
  constraint reports_categories_nonempty check (cardinality(categories) >= 1),
  constraint reports_summary_length check (char_length(summary) between 1 and 500),
  constraint reports_area_length check (area is null or char_length(area) <= 80),
  constraint reports_incident_date_not_future check (incident_date <= (now() at time zone 'Asia/Manila')::date),
  constraint reports_public_post_source check (source_type <> 'public_post' or (source_url is not null and source_site is not null)),
  constraint reports_source_url_https check (source_url is null or source_url ~ '^https://')
);

create index reports_plate_status_idx on public.reports (plate, status);
create index reports_status_created_at_idx on public.reports (status, created_at);

create function public.reports_set_plate() returns trigger
language plpgsql as $$
begin
  new.plate := public.normalize_plate(new.plate_display);
  return new;
end;
$$;

create trigger reports_set_plate
before insert or update on public.reports
for each row execute function public.reports_set_plate();

create function public.reports_set_updated_at() returns trigger
language plpgsql as $$
begin
  new.updated_at := now();
  return new;
end;
$$;

create trigger reports_set_updated_at
before update on public.reports
for each row execute function public.reports_set_updated_at();

create function public.reports_rate_limit() returns trigger
language plpgsql security definer set search_path = '' as $$
begin
  if not public.is_admin()
     and (select count(*) from public.reports r
          where r.submitted_by = new.submitted_by
            and r.created_at > now() - interval '24 hours') >= 5 then
    raise exception 'rate_limited';
  end if;
  return new;
end;
$$;

create trigger reports_rate_limit
before insert on public.reports
for each row execute function public.reports_rate_limit();
