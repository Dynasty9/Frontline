-- Battles' orders (the game's .flr replays): every battle a signed-in
-- player's game kept, for anyone's game to fetch and watch again. One row per
-- battle, keyed by its header's hash (orders.js), its file gzipped in the
-- storage bucket battle-orders as <key>.flr.gz. Only the matchmaker (the
-- service key) reads or writes either: players reach them through it.
create table if not exists public.battle_orders (
	key text primary key check (key ~ '^[a-f0-9]{32}$'),
	format smallint not null default 0,
	version text not null default '' check (char_length(version) <= 20),
	commit text not null default '' check (char_length(commit) <= 48),
	platform text not null default '' check (char_length(platform) <= 20),
	protocol integer not null default 0,
	native boolean not null default true,
	what text not null default '' check (char_length(what) <= 60),
	who text not null default '' check (char_length(who) <= 200),
	played_at timestamptz not null default now(),
	length_s real not null default 0 check (length_s >= 0),
	winner smallint not null default -1 check (winner between -1 and 1),
	finished boolean not null default false,
	bytes integer not null default 0 check (bytes >= 0),
	uploader uuid references auth.users (id) on delete set null,
	uploaded_at timestamptz not null default now()
);

create index if not exists battle_orders_played on public.battle_orders (played_at desc);
create index if not exists battle_orders_version_played on public.battle_orders (version, played_at desc);

alter table public.battle_orders enable row level security;
revoke all on public.battle_orders from anon, authenticated;
grant all on public.battle_orders to service_role;

-- the files: a private bucket (the service key reads and writes it)
do $$
begin
	if to_regclass('storage.buckets') is not null then
		insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
		values ('battle-orders', 'battle-orders', false, 4194304, array['application/gzip'])
		on conflict (id) do nothing;
	end if;
end
$$;
