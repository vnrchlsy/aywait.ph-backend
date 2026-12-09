create type public.platform as enum ('move_it', 'angkas', 'joyride', 'grab', 'other');
create type public.report_category as enum ('harassment', 'reckless_driving', 'route_deviation', 'unsafe_gear', 'overcharging', 'other');
create type public.source_type as enum ('verified_booking', 'public_post');
create type public.source_site as enum ('facebook', 'tiktok', 'reddit', 'other');
create type public.report_status as enum ('pending', 'published', 'rejected', 'removed');
create type public.review_reason as enum ('wrong_plate', 'false_report', 'other');
create type public.review_status as enum ('open', 'kept', 'removed');
create type public.user_role as enum ('passenger', 'admin');

create function public.normalize_plate(text)
returns text
language sql
immutable
as $$
  select upper(regexp_replace(coalesce($1, ''), '[^A-Za-z0-9]', '', 'g'));
$$;

create table public.profiles (
  id uuid primary key references auth.users (id) on delete cascade,
  role public.user_role not null default 'passenger',
  created_at timestamptz default now()
);

alter table public.profiles enable row level security;

create function public.is_admin()
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select coalesce(
    (select p.role = 'admin' from public.profiles p where p.id = auth.uid()),
    false
  );
$$;

create policy "profiles_select_own" on public.profiles
  for select using (id = auth.uid());

create policy "profiles_select_admin" on public.profiles
  for select using (public.is_admin());

create function public.handle_new_user()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  insert into public.profiles (id) values (new.id);
  return new;
end;
$$;

create trigger on_auth_user_created
  after insert on auth.users
  for each row execute function public.handle_new_user();

grant execute on function public.normalize_plate(text) to anon, authenticated;
grant execute on function public.is_admin() to anon, authenticated;
