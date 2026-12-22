# aywait.ph-backend

Supabase backend (Postgres schema, RLS, storage, tests) for AyWait PH.

## Prerequisites

- Docker-compatible runtime (Docker Desktop, or Colima: `colima start`)
- Node >= 20.12 and pnpm 9

## Local setup

```sh
pnpm i
cp .env.example .env     # DEV_USER_PASSWORD is used for the dev users
pnpm db:start            # starts the local Supabase stack
pnpm dev:users           # dev users + report fixtures (idempotent)
```

`pnpm db:reset` rebuilds the database from migrations; run `pnpm dev:users` again afterwards.

Report statuses: `pending` (waiting for a moderator), `verified` (public), `contested` (hidden while a dispute is open) and `archived` (removed for good, or a dispute against it was upheld). Only `verified` reports are public.

### Dev users and fixtures

Users `admin@aywait.test` (role admin) and `passenger@aywait.test`, password from `DEV_USER_PASSWORD`.

| Plate | Fixture |
| --- | --- |
| ABC1234 | 3 verified (2 public_post: facebook, tiktok; 1 verified_booking): harassment 2, reckless_driving 1, route_deviation 1 |
| XYZ5678 | 1 verified |
| DEF4321 | 1 pending (submitted by the passenger) |
| GHI7890 | 1 pending (submitted by the passenger) |
| NAA9012 | no reports |

## Scripts

- `pnpm db:start` / `pnpm db:reset`: start the stack / reset the database
- `pnpm db:test`: run the pgTAP tests in `supabase/tests`
- `pnpm db:types`: generate `types/database.types.ts` and copy it to `../aywait.ph-frontend/src/lib` and `../aywait.ph-admin/src/lib` when those directories exist
- `pnpm dev:users`: create dev users and fixtures

## Making a user an admin (production)

The user signs in once so a profile exists, then in the SQL editor:

```sql
update public.profiles set role = 'admin' where id = '<auth user id>';
```

## Deploying

1. Create a Supabase project in the **Singapore** region (closest to the Philippines).
2. Link and push the schema from this repo:

   ```sh
   pnpm supabase login
   pnpm supabase link --project-ref <project-ref>
   pnpm supabase db push
   ```

   Do not run `pnpm dev:users` against production; it is for the local stack only.
3. **Auth → Providers → Email:** disable the Email provider (or at least turn off sign-ups) in production. The email/password "dev login" in both apps exists only for local development (`NEXT_PUBLIC_DEV_LOGIN=true`).
4. **Auth → Providers → Google:** enable it with the Google OAuth client ID and secret. In the Google Cloud console, the authorized redirect URI is `https://<project-ref>.supabase.co/auth/v1/callback`.
5. **Auth → URL Configuration:** set the Site URL to `https://aywait.ph` and add both apps' callbacks to the redirect URLs:
   - `https://aywait.ph/auth/callback`
   - `https://admin.aywait.ph/auth/callback`

   (Use your real domains if they differ; add Vercel preview URLs only if you need sign-in on previews.)
6. Make yourself admin: sign in once on either site so your profile exists, then run the SQL from "Making a user an admin" above.
7. **Security advisor:** it may flag `public_reports` and `plate_summary` as "Security Definer View". This is intended: the views run with owner rights, are `security_barrier`, and expose only safe columns. Only the service role can read them, so nobody can copy every report with the public key. Do not switch them to `security_invoker`, and do not grant them to `anon` or `authenticated`.

### User deletion procedure (Data Privacy Act requests)

Run the SQL in the SQL editor. Where a step says "on the admin site", do it there instead: the
moderator functions check the signed-in admin, so they don't run from the SQL editor.

#### A passenger (has an account and submitted reports)

1. In **Auth → Users**, find the user by email and copy their user id.
2. Check whether any of their reports has an open dispute:

   ```sql
   select r.id, r.plate_display, r.status
   from public.reports r
   join public.review_requests rr on rr.report_id = r.id and rr.status = 'open'
   where r.submitted_by = '<user id>';
   ```

   For each row, open the report on the admin site and **Remove** it. That archives the report, closes
   the dispute as upheld and emails the disputer the outcome.
3. Archive the rest of their reports (hidden from the public; the record stays):

   ```sql
   update public.reports
   set status = 'archived', contested_at = null
   where submitted_by = '<user id>' and status <> 'archived';
   ```
4. Delete their evidence screenshots under `evidence/<user id>/`: in **Storage → evidence**, open the folder and delete its files, or use the storage API with the service role key (`supabase.storage.from('evidence').remove([...paths])`).
5. Delete the auth user (**Auth → Users → Delete user**). Their profile is deleted with it; their reports stay (status `archived`) with `submitted_by` set to null.

#### A disputer (driver or owner who filed a dispute; no account)

Disputers are identified only by the email they confirmed. Use it trimmed and lowercase, as stored.

1. List their disputes and any proof photos:

   ```sql
   select id, plate, report_id, status, proof_path
   from public.review_requests
   where contact_email = lower(trim('<email>'));
   ```
2. If any is `open`, its report is hidden (`contested`) until the dispute is decided. Either decide it
   first on the admin site (**Disputes → Uphold** or **Reject**), or, if the person withdraws it, put
   the report back up before deleting the dispute:

   ```sql
   update public.reports r
   set status = 'verified', contested_at = null
   from public.review_requests rr
   where rr.report_id = r.id
     and rr.status = 'open'
     and rr.contact_email = lower(trim('<email>'))
     and r.status = 'contested';
   ```

   Don't skip this: once the dispute row is gone, nothing in the admin site can bring a contested
   report back.
3. Delete each `proof_path` from step 1 (if not null) from the private `dispute-proof` bucket: in
   **Storage → dispute-proof** delete those files, or use the storage API with the service role key
   (`supabase.storage.from('dispute-proof').remove([...paths])`). Do this before step 4; the paths are
   only recorded in those rows.
4. Delete their disputes and their email codes:

   ```sql
   delete from public.review_requests where contact_email = lower(trim('<email>'));
   delete from public.dispute_codes where email = lower(trim('<email>'));
   ```
