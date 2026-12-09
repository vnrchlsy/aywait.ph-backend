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

### Dev users and fixtures

Users `admin@aywait.test` (role admin) and `passenger@aywait.test`, password from `DEV_USER_PASSWORD`.

| Plate | Fixture |
| --- | --- |
| ABC1234 | 3 published (2 public_post: facebook, tiktok; 1 verified_booking): harassment 2, reckless_driving 1, route_deviation 1 |
| XYZ5678 | 1 published |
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
7. **Security advisor:** it flags `public_reports` and `plate_summary` as "Security Definer View". This is intended: `anon` has no access to `reports`, so the views run with owner rights and are `security_barrier`, and they expose only safe columns of published reports. Do not switch them to `security_invoker`.

### User deletion procedure (Data Privacy Act requests)

For a passenger who asks to have their account and data deleted:

1. In **Auth → Users**, find the user by email and copy their user id.
2. Set their reports to `removed`, either one by one on the admin site or in the SQL editor:

   ```sql
   update public.reports set status = 'removed' where submitted_by = '<user id>';
   ```
3. Delete their evidence screenshots under `evidence/<user id>/`: in **Storage → evidence**, open the folder and delete its files, or use the storage API with the service role key (`supabase.storage.from('evidence').remove([...paths])`).
4. Delete the auth user (**Auth → Users → Delete user**). Their profile is deleted with it; their reports stay (status `removed`) with `submitted_by` set to null.

For a review request contact (e.g. a driver who asked for a review) who asks to have their data deleted, delete their review requests:

```sql
delete from public.review_requests where contact_email = lower('<email>');
```
