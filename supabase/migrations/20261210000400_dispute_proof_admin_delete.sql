-- Admins may delete dispute proof photos: the admin app purges them 30 days after a decision with the
-- moderator's own session (no service role). Nothing else changes: passengers and anon still cannot
-- read, upload or delete in this bucket, and admins gain no delete anywhere else.
create policy dispute_proof_admin_delete on storage.objects
  for delete to authenticated
  using (bucket_id = 'dispute-proof' and public.is_admin());
