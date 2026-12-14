-- Indexes for the two foreign keys that had none (Supabase's linter flags
-- them). Postgres doesn't index the referencing side of a foreign key itself,
-- so deleting a user had to scan these tables to find the rows that point at
-- them (both are "on delete set null"). Small tables today, so this costs
-- nothing now and keeps a user's deletion quick as they grow.

create index if not exists admin_keys_creator on public.admin_keys (creator);
create index if not exists battle_orders_uploader on public.battle_orders (uploader);
