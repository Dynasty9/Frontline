-- Crash and performance reports from players' games (src/telemetry.js): what
-- went wrong or ran slowly, on what kind of machine and settings, with the
-- frame times that led up to it. Nothing in them says who sent them.
--
-- Only the matchmaker writes and reads them, with the service key (which
-- passes row-level security): no player, signed in or not, can see a row.
create table if not exists public.telemetry_reports (
	id uuid primary key default gen_random_uuid(),
	received_at timestamptz not null default now(),
	kind text not null check (kind in ('crash', 'perf')),
	version text not null default '' check (char_length(version) <= 20),
	os text not null default '' check (char_length(os) <= 60),
	gpu text not null default '' check (char_length(gpu) <= 80),
	driver text not null default '' check (char_length(driver) <= 80),
	session text not null default '' check (char_length(session) <= 32),
	title text not null default '' check (char_length(title) <= 200),
	bad boolean not null default false,
	body jsonb not null default '{}'::jsonb check (pg_column_size(body) < 262144)
);

create index if not exists telemetry_reports_received on public.telemetry_reports (received_at desc);
create index if not exists telemetry_reports_kind_received on public.telemetry_reports (kind, received_at desc);

alter table public.telemetry_reports enable row level security;
revoke all on public.telemetry_reports from anon, authenticated;
