-- profiles: drop Supabase's default broad grants (incl. TRUNCATE); RLS limits rows.
revoke all on public.profiles from anon, authenticated;
grant select on public.profiles to authenticated;

-- Public views: keep owner rights, add security_barrier. Grants are unchanged (select only).
alter view public.public_reports set (security_barrier = true);
alter view public.plate_summary set (security_barrier = true);
