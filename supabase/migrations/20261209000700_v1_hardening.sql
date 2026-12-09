-- v1 hardening: user deletion keeps reports, passenger evidence must be in own folder,
-- plate_display length cap.

-- Deleting a user (Data Privacy Act requests) must never fail: references to the
-- user's profile are nulled, the reports and review requests themselves remain.
alter table public.reports alter column submitted_by drop not null;

alter table public.reports drop constraint reports_submitted_by_fkey;
alter table public.reports add constraint reports_submitted_by_fkey
  foreign key (submitted_by) references public.profiles (id) on delete set null;

alter table public.reports drop constraint reports_reviewed_by_fkey;
alter table public.reports add constraint reports_reviewed_by_fkey
  foreign key (reviewed_by) references public.profiles (id) on delete set null;

alter table public.review_requests drop constraint review_requests_resolved_by_fkey;
alter table public.review_requests add constraint review_requests_resolved_by_fkey
  foreign key (resolved_by) references public.profiles (id) on delete set null;

-- Passenger inserts: the evidence object must sit in the passenger's own storage folder.
drop policy "reports_insert_passenger" on public.reports;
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

alter table public.reports add constraint reports_plate_display_length
  check (char_length(plate_display) <= 20);
