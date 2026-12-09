-- Intentionally empty.
-- Dev users and report fixtures need auth users (reports.submitted_by is not null),
-- which SQL seeds cannot create. They are inserted by scripts/dev-users.mjs (`pnpm dev:users`).
select 1;
