# aywait.ph-backend

Supabase backend (Postgres schema, RLS, storage, tests) for AyWait PH.

## Prerequisites

- Docker-compatible runtime (Docker Desktop, or Colima: `colima start`)
- Node >= 20 and pnpm 9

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
