-- Optional summaries, temporary plates, and deleting booking screenshots after a decision.

-- A passenger may pick categories only; an empty summary is stored as ''.
alter table public.reports drop constraint reports_summary_length;
alter table public.reports add constraint reports_summary_length check (char_length(summary) <= 500);

-- A motorcycle waiting for its plate shows its 15-digit MV file number instead.
alter table public.reports drop constraint reports_plate_format;
alter table public.reports add constraint reports_plate_format check (plate ~ '^([A-Z0-9]{3,8}|[0-9]{15})$');
alter table public.review_requests drop constraint review_requests_plate_format;
alter table public.review_requests add constraint review_requests_plate_format check (plate ~ '^([A-Z0-9]{3,8}|[0-9]{15})$');

-- The admin app deletes booking screenshots 28 days after a report is decided, with the moderator's own
-- session (no service role), like dispute proof photos.
create policy evidence_admin_delete on storage.objects
  for delete to authenticated
  using (bucket_id = 'evidence' and public.is_admin());
