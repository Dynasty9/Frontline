-- A day's XP has a ceiling.
--
-- There's no game server to referee a battle, so end_battle has always taken
-- the game's word for how it ended, and what kept XP honest was the database's
-- own clock: a battle earns for the time it was really open, and no more than
-- 45 minutes of it. That bounds XP by time, not by play. Something that calls
-- begin_battle, waits 45 minutes and calls end_battle('win', 2700), over and
-- over, with no game running, earned 675 XP each time: about 21,600 a day,
-- rank 50 in a day and a half.
--
-- Nothing the game sends could prove a battle was played (a script can send it
-- too), so this caps what it can be worth instead: at most 4,500 XP in any 24
-- hours, which is five hours of straight victories, or seven and a half of
-- defeats. Players who play less than that, which is everyone so far, earn
-- exactly what they did. A script now earns no more than the keenest player,
-- and rank 50 takes it at least a week.
--
-- The day is the 24 hours before the battle ends, counted from xp_log (every
-- battle that earned XP, which end_battle already writes), so a capped player
-- gets room back as their earlier battles fall out of the window. A battle
-- past the ceiling earns what room is left; one that earns nothing doesn't
-- count towards the battles and wins on the record, as before. The answer says
-- "capped" when the ceiling cut it short, so the game can say why.
--
-- The same rule is in matchmaker/src/ranks.js (XP_PER_DAY); keep the two in
-- step. end_battle's arguments are unchanged, so the game and the matchmaker
-- need no change to keep working.

create or replace function public.end_battle(result text, seconds double precision)
returns json
language plpgsql
security definer
set search_path = ''
as $$
declare
	p public.profiles;
	tenths double precision;
	gained integer := 0;
	rank_before integer;
	earned_today integer;
	capped boolean := false;
begin
	if result is null or result not in ('win', 'loss', 'left') then
		raise exception 'A battle ends in a "win", a "loss" or "left".' using errcode = 'PT400';
	end if;
	if seconds is null or seconds < 0 then
		raise exception 'Say how long the battle ran, in seconds.' using errcode = 'PT400';
	end if;
	-- (the row lock also holds a second end_battle back until this one has
	-- logged its XP, so two at once can't both take the same room)
	select * into p from public.profiles where id = (select auth.uid()) for update;
	if not found then
		raise exception 'Sign in first.' using errcode = 'PT401';
	end if;
	rank_before := public.frontline_rank(p.xp);
	if p.battle_started_at is not null then
		tenths := floor(least(extract(epoch from now() - p.battle_started_at)::double precision, seconds, 2700) / 6);
		if tenths >= 20 then
			gained := floor(tenths * case result when 'win' then 1.5 when 'loss' then 1 else 0.5 end);
		end if;
	end if;
	if gained > 0 then
		select coalesce(sum(l.gained), 0) into earned_today
		from public.xp_log l
		where l.user_id = p.id and l.at > now() - interval '1 day';
		if earned_today + gained > 4500 then
			gained := greatest(0, 4500 - earned_today);
			capped := true;
		end if;
	end if;
	update public.profiles set
		xp = xp + gained,
		battles = battles + case when gained > 0 and result <> 'left' then 1 else 0 end,
		wins = wins + case when gained > 0 and result = 'win' then 1 else 0 end,
		battle_started_at = null
	where id = p.id
	returning * into p;
	if gained > 0 then
		insert into public.xp_log (user_id, gained) values (p.id, gained);
	end if;
	return json_build_object(
		'gained', gained, 'capped', capped, 'rank_before', rank_before, 'xp', p.xp, 'rank', public.frontline_rank(p.xp),
		'battles', p.battles, 'wins', p.wins, 'icon', p.icon, 'callsign', p.callsign);
end;
$$;

revoke execute on function public.end_battle(text, double precision) from public, anon;
grant execute on function public.end_battle(text, double precision) to authenticated;
