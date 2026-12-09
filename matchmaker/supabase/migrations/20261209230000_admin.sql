-- The admin area (the website's /admin pages and the matchmaker's /admin
-- routes, src/admin.js): what a developer needs to look after the game's
-- players and services.
--
--   suspensions   a player can be suspended (banned) until a time, or for good
--                 ('infinity'), with a reason they are shown. The matchmaker
--                 refuses a suspended account anything that acts: hosting,
--                 battles, XP, records, renaming. They can still sign in and
--                 read their own profile, which says why.
--   ip_bans       addresses that may not host, join, match or sign up: for
--                 anonymous hosts, who have no account to suspend.
--   admin_keys    API keys for scripts and agents to read (or, with the write
--                 scope, act through) the admin routes. Only a hash is kept.
--   admin_audit   every change made through the admin routes, by whom.
--
-- As with the admins table, none of this is open to players: only the
-- matchmaker's secret key (service_role) reads or writes it.

alter table public.profiles
	add column if not exists banned_until timestamptz,
	add column if not exists ban_reason text not null default '' check (char_length(ban_reason) <= 200);
-- (players' column grants are unchanged: neither is theirs to write)

create table if not exists public.ip_bans (
	ip text primary key check (char_length(ip) between 2 and 64),
	reason text not null default '' check (char_length(reason) <= 200),
	until timestamptz,
	added_by text not null default '' check (char_length(added_by) <= 60),
	added_at timestamptz not null default now()
);
alter table public.ip_bans enable row level security;
revoke all on public.ip_bans from anon, authenticated;

create table if not exists public.admin_keys (
	id uuid primary key default gen_random_uuid(),
	name text not null check (char_length(name) between 1 and 60),
	-- the first characters of the key, so a list can say which is which
	prefix text not null check (char_length(prefix) <= 16),
	-- sha256 of the whole key, hex: the key itself is shown once and never kept
	hash text not null unique check (hash ~ '^[0-9a-f]{64}$'),
	scope text not null default 'read' check (scope in ('read', 'write')),
	created_by uuid references auth.users (id) on delete set null,
	created_at timestamptz not null default now(),
	last_used_at timestamptz,
	revoked_at timestamptz
);
alter table public.admin_keys enable row level security;
revoke all on public.admin_keys from anon, authenticated;

create table if not exists public.admin_audit (
	id bigint generated always as identity primary key,
	at timestamptz not null default now(),
	actor text not null default '' check (char_length(actor) <= 60),
	-- how they came in: a developer's account, an API key or the reports token
	via text not null check (via in ('account', 'key', 'token')),
	actor_id uuid,
	action text not null check (char_length(action) <= 40),
	target text not null default '' check (char_length(target) <= 120),
	detail jsonb not null default '{}'::jsonb check (pg_column_size(detail) < 8192)
);
create index if not exists admin_audit_at on public.admin_audit (at desc);
alter table public.admin_audit enable row level security;
revoke all on public.admin_audit from anon, authenticated;

-- --- what the admin pages read: players with their sign-in details (which
-- live in auth.users, out of PostgREST's reach), everyone's battles with whose
-- they are, and the totals. Run as the owner; only service_role may call them.

create or replace function public.admin_players(q text default '', lim integer default 50, off integer default 0)
returns table (
	id uuid,
	callsign text,
	email text,
	created_at timestamptz,
	last_sign_in_at timestamptz,
	icon text,
	avatar text,
	github_avatar text,
	xp integer,
	battles integer,
	wins integer,
	hidden boolean,
	hide_history boolean,
	banned_until timestamptz,
	ban_reason text,
	is_admin boolean,
	records bigint,
	last_battle_at timestamptz,
	total bigint
)
language sql
stable
security definer
set search_path = ''
as $$
	select p.id, p.callsign, u.email::text, u.created_at, u.last_sign_in_at, p.icon, p.avatar, p.github_avatar,
		p.xp, p.battles, p.wins, p.hidden, p.hide_history, p.banned_until, p.ban_reason,
		exists (select 1 from public.admins a where a.user_id = p.id),
		(select count(*) from public.battle_records r where r.user_id = p.id),
		(select max(r.played_at) from public.battle_records r where r.user_id = p.id),
		count(*) over ()
	from public.profiles p
	join auth.users u on u.id = p.id
	where coalesce(trim(q), '') = ''
		or p.callsign ilike '%' || trim(q) || '%'
		or u.email ilike '%' || trim(q) || '%'
		or p.id::text = trim(q)
	order by u.created_at desc
	limit least(greatest(lim, 1), 200) offset greatest(off, 0);
$$;

create or replace function public.admin_battles(lim integer default 50, before timestamptz default null, player uuid default null)
returns table (
	id uuid,
	user_id uuid,
	callsign text,
	played_at timestamptz,
	game_version text,
	mode text,
	mission text,
	title text,
	side smallint,
	result text,
	duration_s integer,
	rating real,
	score integer,
	kills integer,
	lost integer,
	veh_kills integer,
	veh_lost integer
)
language sql
stable
security definer
set search_path = ''
as $$
	select r.id, r.user_id, p.callsign, r.played_at, r.game_version, r.mode, r.mission, r.title, r.side, r.result,
		r.duration_s, r.rating, r.score, r.kills, r.lost, r.veh_kills, r.veh_lost
	from public.battle_records r
	left join public.profiles p on p.id = r.user_id
	where (before is null or r.played_at < before) and (player is null or r.user_id = player)
	order by r.played_at desc
	limit least(greatest(lim, 1), 200);
$$;

create or replace function public.admin_overview()
returns jsonb
language sql
stable
security definer
set search_path = ''
as $$
	select jsonb_build_object(
		'players', (select count(*) from public.profiles),
		'new_players_7d', (select count(*) from auth.users where created_at > now() - interval '7 days'),
		'active_players_7d', (select count(distinct user_id) from public.battle_records where played_at > now() - interval '7 days'),
		'battles_24h', (select count(*) from public.battle_records where played_at > now() - interval '24 hours'),
		'battles_7d', (select count(*) from public.battle_records where played_at > now() - interval '7 days'),
		'suspended', (select count(*) from public.profiles where banned_until > now()),
		'hidden', (select count(*) from public.profiles where hidden),
		'crashes_24h', (select count(*) from public.telemetry_reports where kind = 'crash' and received_at > now() - interval '24 hours'),
		'crashes_7d', (select count(*) from public.telemetry_reports where kind = 'crash' and received_at > now() - interval '7 days'),
		'perf_24h', (select count(*) from public.telemetry_reports where kind = 'perf' and received_at > now() - interval '24 hours'),
		'slow_24h', (select count(*) from public.telemetry_reports where kind = 'perf' and bad and received_at > now() - interval '24 hours')
	);
$$;

revoke all on function public.admin_players(text, integer, integer) from public, anon, authenticated;
revoke all on function public.admin_battles(integer, timestamptz, uuid) from public, anon, authenticated;
revoke all on function public.admin_overview() from public, anon, authenticated;
grant execute on function public.admin_players(text, integer, integer) to service_role;
grant execute on function public.admin_battles(integer, timestamptz, uuid) to service_role;
grant execute on function public.admin_overview() to service_role;
