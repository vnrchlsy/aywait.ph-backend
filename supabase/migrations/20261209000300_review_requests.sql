create table public.review_requests (
  id uuid primary key default gen_random_uuid(),
  plate text not null,
  report_id uuid references public.reports (id) on delete set null,
  reason public.review_reason not null,
  message text not null,
  contact_email text not null,
  status public.review_status not null default 'open',
  resolved_by uuid references public.profiles (id),
  resolved_at timestamptz,
  admin_note text,
  created_at timestamptz not null default now(),
  constraint review_requests_plate_format check (plate ~ '^[A-Z0-9]{3,8}$'),
  constraint review_requests_message_length check (char_length(message) between 1 and 1000),
  constraint review_requests_contact_email_format check (position('@' in contact_email) > 1)
);

create index review_requests_status_created_at_idx on public.review_requests (status, created_at);
create index review_requests_contact_email_created_at_idx on public.review_requests (contact_email, created_at);

create function public.review_requests_prepare() returns trigger
language plpgsql as $$
begin
  new.plate := public.normalize_plate(new.plate);
  new.contact_email := lower(new.contact_email);
  return new;
end;
$$;

create trigger review_requests_prepare
before insert or update on public.review_requests
for each row execute function public.review_requests_prepare();

create function public.review_requests_rate_limit() returns trigger
language plpgsql security definer set search_path = '' as $$
begin
  new.created_at := now();
  if (select count(*) from public.review_requests rr
      where rr.contact_email = lower(new.contact_email)
        and rr.created_at > now() - interval '24 hours') >= 3 then
    raise exception 'rate_limited';
  end if;
  return new;
end;
$$;

create trigger review_requests_rate_limit
before insert on public.review_requests
for each row execute function public.review_requests_rate_limit();
