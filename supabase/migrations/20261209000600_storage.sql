-- Private evidence bucket: passengers upload booking screenshots; only admin can read.
-- Object path convention: {auth.uid()}/{uuid}.{ext}
insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values ('evidence', 'evidence', false, 5242880, array['image/png','image/jpeg','image/webp','image/heic'])
on conflict (id) do update
  set public = excluded.public,
      file_size_limit = excluded.file_size_limit,
      allowed_mime_types = excluded.allowed_mime_types;

-- Passengers may upload only into their own folder. No passenger select/update/delete
-- (orphan cleanup uses the service role).
create policy evidence_insert_own_folder on storage.objects
  for insert to authenticated
  with check (bucket_id = 'evidence' and (storage.foldername(name))[1] = auth.uid()::text);

-- Admin can read everything in the bucket.
create policy evidence_admin_select on storage.objects
  for select to authenticated
  using (bucket_id = 'evidence' and public.is_admin());
