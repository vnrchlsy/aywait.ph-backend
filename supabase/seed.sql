-- Intentionally empty.
-- Dev users and report fixtures need auth users (every passenger report has a submitter),
-- which SQL seeds cannot create. They are inserted by scripts/dev-users.mjs (`pnpm dev:users`).
select 1;
