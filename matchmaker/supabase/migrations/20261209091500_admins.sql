-- The developers: accounts that may read the crash and performance reports
-- (the website's /reports page). Only the matchmaker's secret key reads this,
-- and nothing writes it but someone with the database itself:
--   insert into public.admins (user_id) select id from auth.users where email = '...';
create table if not exists public.admins (
	user_id uuid primary key references auth.users (id) on delete cascade,
	added_at timestamptz not null default now()
);

alter table public.admins enable row level security;
revoke all on public.admins from anon, authenticated;
