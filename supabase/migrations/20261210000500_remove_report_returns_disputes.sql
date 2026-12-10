-- remove_report now returns the open disputes it closed (contact_email, plate), so the admin app can
-- send each disputer the "upheld" outcome email (spec §5.2: removing a report closes its dispute as
-- upheld, and an upheld dispute is emailed). Everything else is unchanged: admin check inside (42501),
-- report -> archived from verified/contested/pending, open disputes on it -> removed, same notes.
-- A changed return type needs drop + create, so the grants are restated below.
drop function public.remove_report(uuid, text);

create function public.remove_report(p_id uuid, p_note text default null)
returns table (contact_email text, plate text)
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

  return query
  update public.review_requests rr
  set status = 'removed',
      resolved_by = auth.uid(),
      resolved_at = now(),
      admin_note = 'Report removed by a moderator'
  where rr.report_id = p_id
    and rr.status = 'open'
  returning rr.contact_email, rr.plate;
end;
$$;

revoke execute on function public.remove_report(uuid, text) from public, anon;
grant execute on function public.remove_report(uuid, text) to authenticated;
