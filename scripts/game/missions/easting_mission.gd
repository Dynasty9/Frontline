class_name EastingMission
extends MissionScript
## The Battle of 73 Easting, 26 February 1991: a troop of nine Abrams and
## twelve Bradleys, out ahead of its army in a sandstorm, drives into the
## front of a Republican Guard brigade that doesn't know it's there. It
## follows what happened, in order: the outpost whose crew gives up, the
## village that opens fire, the tanks found dug in behind a rise at a range
## where only one side could see, the order to stop at 70 Easting and the
## decision to keep going, the reserve caught in its laager, and the
## counterattack out of the storm that evening. The one thing left to the
## player is how fast: the reserve starts its engines when the first line
## falls, and a troop that stops to tidy up meets it on the move.
##
## It's shot as well as fought: a film opens it, another catches the first
## volley over the crest and a last one looks back over the burning field
## (MissionScript.scene), and the opening puts the player at the controls of the
## tank in front, with the rest of the troop conforming to it (_on_the_lead). The
## afternoon goes while the second line burns, so the last stand is by the
## light of the fires.
##
## The voices on the radio are posts, not people: nobody's words are put in
## the mouths of the men who were there. The ground is EastingMap's.

const EAST := Vector3.RIGHT
const LATE := 130.0  # (s) after the first line falls, the reserve is up and moving
const HOLD := 165.0  # (s) the counterattack is held off for
const CLOSE_IN := 120.0  # (m) this near the reserve, its crews hear engines
const DUSK := 170.0  # (s) the light takes to go, once the first line is dead
const CONFORM := 3.0  # (s) between the troop's looks at where its lead tank has got to
const IN_SIGHT := 66.0  # (m) a tank this near the first line is over the crest and has it in its sights
const OVERVIEW := 3.2  # (s) the volley's film: over the troop,
const DART_SECS := 2.7  # with a tank's round,
const MISSILE_SECS := 4.0  # and with a missile
const SMOKELESS := 25.0  # (s) our own keep theirs in the dischargers for, from the crest
const QUIET := 3.0  # and nobody else fires on its tank from this long before the shot
const LANE := 12.0  # (m) how far to either side of the filmed missile's way nothing of ours is to burst
const RIDE_LEAD := 0.35  # the gun fires this long into either
const DART_FLIES := 1.05  # and the film has the dart in the air for this long
const LEAD := 4  # which of the tanks is at the point of the wedge

## How each vehicle's place in a line on the ground strays from the drill
## book's: [ahead or behind, left or right] (m). Nobody drives dressed by the
## right through a sandstorm.
const STRAY := [Vector2(3, -2), Vector2(-7, 3), Vector2(5, 1), Vector2(-3, -4), Vector2(9, 2), Vector2(-9, -3), Vector2(2, 4), Vector2(-5, -1), Vector2(6, -4), Vector2(-11, 2), Vector2(1, -3), Vector2(-4, 4)]
## Where the rest of the tanks run when they go by the one in front: [behind
## it, to its left or right].
const ON_LEAD := [Vector2(-9, -17), Vector2(-14, 15), Vector2(-21, -38), Vector2(-17, 33), Vector2(-33, -55), Vector2(-38, 54), Vector2(-46, -74), Vector2(-42, 71)]
## And the scouts, out ahead on its flanks or hanging back behind it.
const SCOUTS_OUT := [Vector2(20, -31), Vector2(27, -58), Vector2(16, 27), Vector2(24, 50), Vector2(6, -84), Vector2(9, 80), Vector2(-24, 98), Vector2(-52, 92), Vector2(-48, 112), Vector2(-76, 104), Vector2(-88, 84), Vector2(-94, 118)]
const SCOUTS_BACK := [Vector2(-52, -24), Vector2(-60, -47), Vector2(-49, 21), Vector2(-63, 42), Vector2(-46, -92), Vector2(-55, 89), Vector2(-38, 104), Vector2(-64, 112), Vector2(-79, 68), Vector2(-86, 98), Vector2(-90, 8), Vector2(-94, -30)]

var tanks: Array[Vehicle] = []
var scouts: Array[Vehicle] = []
var _line: Array[int] = []
var _second: Array[int] = []
var _reserve: Array[Vehicle] = []
var _roused := false  # the reserve has started its engines
var _scarred := false
var _crested := false
var _limit_told := false
var _outpost_met := false
var _foe_tanks := {}  # every enemy vehicle this battle has seen: eid -> its kind (for the count at the end)
var _hold_at := Vector3.ZERO
var _cargo := {}  # lorries whose load goes up with them: eid -> where it was last
var _conform_t := 0.0
var _told_lead := false
var _volleyed := false  # the first rounds over the crest have been fired
var _spared := {}  # those the film can't do without until it has shown them, the guns it goes with and what they're to hit: eid -> when nobody is to shoot at it any more
var _lane: Array = []  # the way that missile goes, to be kept clear of bursts the camera would fly into: [from, to, since when, until when]
var _missile: Array = []  # the missile it follows: [eid, the tank it's for]
var _part := ""  # FL_DEBUG_EASTING: start just before the "crest" film or the one at "dusk", to look at it without playing up to it


func setup(d: MissionDirector) -> void:
	_part = OS.get_environment("FL_DEBUG_EASTING")
	d.focus = _start() + EAST * 34.0
	d.focus_yaw = Defs.yaw_of(EAST)
	_hold_at = EastingMap.RESERVE + EAST * 6.0
	ctx = {"village": EastingMap.VILLAGE, "ridge": Vector3(EastingMap.RIDGE_X, 0, 0), "line": Vector3(EastingMap.LINE_X, 0, 4), "reserve": EastingMap.RESERVE, "hold": _hold_at}
	_troop(d)
	var guns := _village(d)
	_first_line(d)
	_second_line(d)
	_laager(d)
	_objectives(d, guns)
	match _part:
		"crest":
			_from_the_crest(d)
		"dusk":
			_from_the_end(d)
		_:
			_open(d)


# --- the two sides ---------------------------------------------------------------------

## The troop as it drove that afternoon: a scout platoon's six Bradleys ahead in
## a shallow vee, the nine tanks in a wedge behind them, the other scout
## platoon guarding the open southern flank.
func _troop(d: MissionDirector) -> void:
	var c := _start()
	for i: int in 6:
		var off := (i - 2.5) * 17.0
		scouts.append(_ours(d, "m3a2", c + _astray(i, Vector3(44.0 - absf(off) * 0.3, 0, off))))
	for i: int in 9:
		var row := i - LEAD
		tanks.append(_ours(d, "m1a1", c + (Vector3(12, 0, 0) if row == 0 else _astray(i + 3, Vector3(8.0 - absi(row) * 7.5, 0, row * 14.0)))))
	for i: int in 6:
		scouts.append(_ours(d, "m3a2", c + _astray(i + 6, Vector3(6.0 - (i / 2) * 16.0, 0, 78.0 + (i % 2) * 17.0))))


## A place in the line, as the driver who's meant to be in it keeps it.
func _astray(i: int, p: Vector3) -> Vector3:
	var by: Vector2 = STRAY[i % STRAY.size()]
	return p + Vector3(by.x, 0, by.y)


func _ours(d: MissionDirector, kind: String, at: Vector3) -> Vehicle:
	var v := d.vehicle(kind, _walk(d, at), Defs.yaw_of(EAST), d.side, d.next_owner())
	# (rolling when the battle opens, as they were)
	v.order_move(at + EAST * 26.0, -1, Defs.yaw_of(EAST))
	return v


func _theirs(d: MissionDirector, kind: String, at: Vector3, yaw: float) -> Vehicle:
	var v := d.vehicle(kind, at, yaw, d.foe, d.ai_owner(d.foe))
	v.order_stop()
	_foe_tanks[v.eid] = kind
	return v


## An enemy squad told to hold a spot, looking west.
func _dug_in(d: MissionDirector, kind: String, at: Vector3) -> Squad:
	var sq := d.enemy(kind, at)
	sq.order_defend(at, Vector3.LEFT)
	return sq


## The men in a bunker.
func _garrison(d: MissionDirector, kind: String, at: Vector3) -> Squad:
	var sq := d.enemy(kind, at + EAST * 5.0)
	for st: Structure in d.world.structures:
		if st.skind == StructureKind.BUNKER and Defs.flat(st.position - at).length() < 2.0:
			sq.order_enter(st)
	return sq


## The village: its two 23 mm guns, two machine guns, the men in the houses and
## a tank behind them. Returns the ids of what has to be silenced (not the
## machine guns: a nest whose crew is dead still stands there).
func _village(d: MissionDirector) -> Array:
	var w := d.world
	var ids := []
	for g: Vector3 in EastingMap.GUNS:
		ids.append(_theirs(d, "zu23_gun", g, Defs.yaw_of(Vector3.LEFT)).eid)
	for st: Structure in w.structures:
		if st.skind == StructureKind.HMG_NEST and st.team == d.foe:
			d.mg._crew(st, d.ai_owner(d.foe))
	_dug_in(d, "fighter_cell", EastingMap.VILLAGE + Vector3(-20, 0, 8))
	_dug_in(d, "rpg_team", EastingMap.VILLAGE + Vector3(-12, 0, -16))
	_dug_in(d, "fighter_cell", EastingMap.VILLAGE + Vector3(4, 0, 30))
	# the outpost's two men have had enough: they're out in front of it with
	# their hands up before the scouts, coming out of the sand, can fire
	_give_up(d.enemy("r_sniper_team", EastingMap.OUTPOST + Vector3(-5, 0, 0)).members)
	_lorry(d, "zamak_ammo", EastingMap.VILLAGE + Vector3(-14, 0, 21), 1.9)
	# the one tank out ahead of the rise, in the lee of the houses
	ids.append(_theirs(d, "t72m1", EastingMap.VILLAGE + Vector3(52, 0, -34), Defs.yaw_of(Vector3.LEFT)).eid)
	return ids


## A soft-skinned lorry. One with fuel or shells aboard takes everything near
## it when it goes (_cook_off).
func _lorry(d: MissionDirector, kind: String, at: Vector3, yaw: float) -> Vehicle:
	var v := _theirs(d, kind, _walk(d, at), yaw)
	if kind != "zamak":
		_cargo[v.eid] = v.position
	return v


func _first_line(d: MissionDirector) -> void:
	for t: Array in EastingMap.LINE:
		var v := _theirs(d, "t72m1", t[0], Defs.yaw_of(EastingMap.facing(float(t[1]))))
		v.smoke_left = 0  # (caught with the crews out of their seats: nobody fires the dischargers)
		_line.append(v.eid)
	for b: Vector3 in EastingMap.BUNKERS:
		_garrison(d, "fighter_cell", b)
	var men := ["fighter_cell", "rpg_team", "fighter_cell", "pkm_team"]
	for i: int in EastingMap.TRENCHES.size():
		var t: Array = EastingMap.TRENCHES[i]
		_dug_in(d, String(men[i]), (t[0] as Vector3).lerp(t[1], 0.5))


func _second_line(d: MissionDirector) -> void:
	for e: Array in EastingMap.SECOND:
		_second.append(_theirs(d, String(e[0]), e[1], Defs.yaw_of(EastingMap.facing(float(e[2])))).eid)
	_lorry(d, "zamak_ammo", Vector3(178, 0, 28), 2.6)
	_lorry(d, "zamak_ammo", Vector3(186, 0, -52), 0.4)
	_dug_in(d, "fighter_cell", Vector3(EastingMap.SECOND_X + 14.0, 0, -44))
	_dug_in(d, "rpg_team", Vector3(EastingMap.SECOND_X + 10.0, 0, 72))


## The reserve in its laager, engines off, crews asleep or eating, with the
## command post and its lorries in the middle.
func _laager(d: MissionDirector) -> void:
	for at: Array in EastingMap.coil():
		_reserve.append(_theirs(d, "t72m1", at[0], float(at[1])))
	var kinds := ["zamak", "zamak_ammo", "zamak_ammo", "zamak"]
	for i: int in kinds.size():
		var by: Vector2 = STRAY[i]
		_lorry(d, String(kinds[i]), EastingMap.RESERVE + Vector3(68.0 + by.x, 0, -56.0 + i * 13.0 + by.y), 1.2 + i * 0.5)
	_garrison(d, "fighter_cell", EastingMap.RESERVE + Vector3(16, 0, 0))
	_dug_in(d, "fighter_cell", EastingMap.RESERVE + Vector3(44, 0, 14))


# --- the battle --------------------------------------------------------------------------

## Where the troop's tanks start.
func _start() -> Vector3:
	match _part:
		"crest":
			return Vector3(EastingMap.RIDGE_X - 30.0, 0, 0)
		"dusk":
			return EastingMap.RESERVE - EAST * 26.0
	return EastingMap.START


## (FL_DEBUG_EASTING) The troop already short of the rise, going over it.
func _from_the_crest(d: MissionDirector) -> void:
	d.start("whole")
	d.start("line", func() -> void: _press_on(d))
	for v: Vehicle in tanks:
		v.order_assault(Vector3(EastingMap.LINE_X - 30.0, 0, v.position.z))


## (FL_DEBUG_EASTING) The last film, with everything the battle leaves burning
## behind it alight and the day gone.
func _from_the_end(d: MissionDirector) -> void:
	turn_light(d, "sand_dusk", 0.1)
	for id: int in _foe_tanks:
		d.after(1.0 + 0.1 * (id % 40), func() -> void:
			var v := d.world.entity(id) as Vehicle
			if _live(v):
				v.hp = 0.0
				v.knockout.destroyed())
	d.after(12.0, func() -> void: _finish(d))



func _objectives(d: MissionDirector, guns: Array) -> void:
	d.add("village", "Silence the guns in the village", "destroy", {"pos": Vector3(-238, 0, 8), "r": 46.0, "eids": guns})
	d.add("line", "Tanks lead: destroy the armour behind the rise", "destroy", {"pos": Vector3(EastingMap.LINE_X, 0, 4), "r": 70.0, "eids": _line})
	d.add("second", "Keep going: break the second line", "destroy", {"pos": Vector3(EastingMap.SECOND_X, 0, 10), "r": 60.0, "eids": _second, "need": 6})
	d.add("reserve", "Catch the reserve in its laager", "destroy", {"pos": EastingMap.RESERVE, "r": 55.0, "eids": _reserve.map(func(v: Vehicle) -> int: return v.eid), "need": 7})
	d.add("hold", "Hold 73 Easting", "hold", {"pos": _hold_at, "r": 95.0, "secs": HOLD, "grace": 40.0, "fail_text": "The Guard has retaken 73 Easting and the squadron's flank is open."})
	d.add("whole", "Bring every crew home", "protect", {"eids": (tanks + scouts).map(func(v: Vehicle) -> int: return v.eid), "optional": true, "mark": false})
	d.add("cold", "Reach the reserve before it can move", "do", {"optional": true, "mark": false, "want": "easting:cold"})


func _open(d: MissionDirector) -> void:
	var lead := tanks[LEAD].eid
	scene(d, [
		# low in the sand ahead of the lead tank, the sun behind it, as it comes on
		{"on": lead, "secs": 5.4, "up": 1.3, "fov": 34.0, "path": "0,4,2,17,1,2.5;5.4,1,0,8.5,3,2.05"},
		# over the troop, spread out across the desert
		{"on": lead, "secs": 5.0, "up": 2.0, "fov": 46.0, "path": "0,16,-14,74,-15,-1.0;5,34,4,52,-9,-1.45"},
		# and down behind the lead tank as it goes into the storm
		{"on": lead, "secs": 4.4, "up": 2.4, "fov": 50.0, "path": "0,6,0,26,-11,-1.15;4.4,6,0,15,-7,-1.57"},
	], ["73 Easting", "26 February 1991  1522 hours", "Southern Iraq  2nd Armored Cavalry", "Eagle Troop"], lead)
	d.radio("Squadron: Eagle, move east. Enemy security zone ahead of you, main defence somewhere past 70 Easting. Air cavalry is grounded by the sand. You are the eyes.", EastingMap.VILLAGE)
	d.after(9.0, func() -> void:
		d.radio("1st Platoon: Scouts out front. We can see further through this than they can: thermals reach twice as far as anything they've got."))
	d.after(24.0, func() -> void:
		_shell(d, "mortars", 0.0, 46.0)
		d.radio("Red 2: Incoming! Mortars, left side. Keep rolling, keep rolling!"))
	d.start("whole")
	d.start("village", func() -> void: _over_the_rise(d))


func _over_the_rise(d: MissionDirector) -> void:
	d.radio("Troop command: Guns are down. Tanks lead. Bradleys fall in behind and watch the flanks.", ctx.ridge)
	d.after(5.0, func() -> void:
		d.radio("Gunner: The ground's coming up ahead, just barely. Can't see over it. If they can't see us either, they're close.", ctx.ridge))
	d.after(9.0, func() -> void: _shell(d, "mortars", 30.0, -52.0))
	d.start("line", func() -> void: _press_on(d))


func _press_on(d: MissionDirector) -> void:
	d.radio("Black 3: That's their first line gone. Not one of them got turned round.", ctx.line)
	turn_light(d, "sand_dusk", DUSK)
	d.start("second", func() -> void: _to_the_reserve(d))
	d.start("cold")
	_support(d, ["artillery"], 400.0)
	# the men in the trenches have watched it happen
	d.after(4.0, func() -> void:
		var men := d.world.soldiers.filter(func(s: Soldier) -> bool: return s.team == d.foe and absf(s.position.x - EastingMap.LINE_X) < 50.0)
		_give_up(men.slice(0, men.size() * 2 / 3))
		d.radio("Red 1: Infantry's coming up out of the trenches. Hands up, no weapons. Go round them, don't stop.", ctx.line))
	d.after(9.0, func() -> void: _limit(d))
	d.after(16.0, func() -> void: _out_of_the_storm(d))
	d.after(30.0, func() -> void: _shell(d, "barrage", -20.0, 60.0))
	d.after(LATE - 45.0, func() -> void:
		if not _roused:
			d.radio("1st Platoon: Hot spots a long way out, past the next rise. Those are engines being started. We need to be on top of them now.", EastingMap.RESERVE))
	d.after(LATE, func() -> void: _rouse(d, true))


## Two of them come the other way through the sand, and nobody on either side
## sees it until they're a street's width apart.
func _out_of_the_storm(d: MissionDirector) -> void:
	if not _active(d, "second"):
		return
	for u: Array in [["t72m1", Vector3(104, 0, -34)], ["bmp1", Vector3(110, 0, 30)]]:
		var v := _theirs(d, String(u[0]), _walk(d, u[1]), Defs.yaw_of(Vector3.LEFT))
		v.order_assault(Vector3(EastingMap.LINE_X + 20.0, 0, (u[1] as Vector3).z * 0.6))
	d.radio("Gunner: Tank! Close, close, he's right on top of us! Fire!", Vector3(100, 0, -20))


## The Guard's guns, laid by ear on the noise of our engines: `ahead` and
## `aside` of the troop's lead, and so mostly on empty desert.
func _shell(d: MissionDirector, kind: String, ahead: float, aside: float) -> void:
	var lead := _front(d)
	if lead != null:
		_enemy_support(d, kind, lead.position + Vector3(ahead, 0, aside))


## The vehicle the troop is following: the one a player is driving, or the one
## furthest east.
func _front(d: MissionDirector) -> Vehicle:
	var at := _driven(d)
	if at != null:
		return at
	for v: Variant in tanks + scouts:
		if _live(v) and (at == null or (v as Vehicle).position.x > at.position.x):
			at = v
	return at


## A vehicle of the troop with a player at the controls.
func _driven(_d: MissionDirector) -> Vehicle:
	for v: Variant in tanks + scouts:
		if _live(v) and (v as Vehicle).piloted:
			return v
	return null


## "70 Easting is the limit of advance."
func _limit(d: MissionDirector) -> void:
	if _limit_told:
		return
	_limit_told = true
	d.radio("Black 5: Be advised, squadron says 70 Easting is the limit of advance. We're already past it.")
	d.after(5.0, func() -> void:
		d.radio("Troop command: Tell them we can't stop. We're still in contact, and if we give them a minute to think they'll use it. Keep moving east.", Vector3(EastingMap.SECOND_X, 0, 10)))


func _to_the_reserve(d: MissionDirector) -> void:
	d.radio("3rd Platoon: Second line's broken. Nothing between us and the next rise but trucks." if not _roused else "3rd Platoon: Second line's broken, but there's armour moving on the rise. Here they come.", EastingMap.RESERVE)
	_shell(d, "barrage", 10.0, -64.0)
	d.after(8.0, func() -> void:
		d.radio("Loader: I count forty things burning out there. It's like driving through a refinery."))
	d.start("reserve", func() -> void: _hold_fast(d))


## The reserve stops being asleep: it's heard us coming (its crews run for
## their tanks and pull out one by one), or it has had time to form up and
## comes over the rise together.
func _rouse(d: MissionDirector, ready: bool) -> void:
	if _roused:
		return
	_roused = true
	if ready:
		var o := d.obj("cold")
		if int(o.state) == MissionDirector.ACTIVE:
			d._failed(o)
		d.radio("1st Platoon: Too late, they're rolling. Eight tanks coming over the rise at us, line abreast.", Vector3(EastingMap.RISE_X, 0, 0))
	else:
		d.note("easting:cold")
		d.radio("Black 1: They're in a laager. Crews are running for the tanks. Take them before they're out of it!", EastingMap.RESERVE)
	for i: int in _reserve.size():
		var v := _reserve[i]
		d.after((1.0 + i * 0.8) if ready else (7.0 + i * 4.5), func() -> void:
			if _live(v):
				var z := (i - 3.5) * 17.0
				v.order_assault(Vector3(EastingMap.SECOND_X if ready else EastingMap.RISE_X + 14.0, 0, z)))


func _hold_fast(d: MissionDirector) -> void:
	var c := _hold_at
	d.radio("Troop command: Cease fire, cease fire. All platoons, that's 73 Easting. Halt here, tanks on line facing east, and count heads.", c)
	d.after(7.0, func() -> void:
		d.radio("Squadron: Eagle, G and I Troops are up on your flanks and in it too. The brigade behind that line is coming for you. Guns are on call: 155s and the mortars.", c + EAST * 90.0))
	_support(d, ["artillery", "illum"], 1400.0)
	_dump_goes_up(d)
	d.start("hold", func() -> void: _finish(d))
	# out of the storm: carriers feeling for the line, then the tanks, then both flanks at once
	d.after(16.0, func() -> void: _wave(d, [["bmp1", -40.0], ["bmp1", 0.0], ["bmp1", 38.0]], "Gunner: Hot spots, direct front. BMPs, three of them, with men aboard."))
	d.after(34.0, func() -> void:
		d.radio("Squadron: Star shell going up over your front.", c + EAST * 90.0)
		d.world.rules._launch("illum", d.side, c + EAST * 95.0, EAST))
	d.after(46.0, func() -> void: _shell(d, "barrage", 34.0, 58.0))
	d.after(58.0, func() -> void: _wave(d, [["t72m1", -70.0], ["t72m1", -48.0], ["bmp1", -60.0], ["t72m1", -26.0]], "1st Platoon: T-72s from the north-east. They still can't see us."))
	d.after(88.0, func() -> void: d.radio("White 2: We're down to six rounds of sabot."))
	d.after(98.0, func() -> void: d.world.rules._launch("illum", d.side, c + EAST * 95.0, EAST))
	d.after(104.0, func() -> void: _wave(d, [["t72m1", 64.0], ["t72m1", 86.0], ["bmp1", 74.0], ["bmp1", -84.0], ["t72m1", -98.0], ["t72m1", -72.0], ["t72m1", 8.0], ["bmp1", 22.0], ["t72m1", -14.0]], "3rd Platoon: Both flanks and the middle. This is everything they've got left."))
	d.after(HOLD - 32.0, func() -> void:
		d.radio("Squadron: Eagle, stay buttoned up. Every gun and rocket launcher in the corps is firing on the ground in front of you. Shot, out.", c + EAST * 120.0))
	d.after(HOLD - 26.0, func() -> void: _steel_rain(d))


## The reserve's shells and fuel, stacked in the open behind its laager, catch.
func _dump_goes_up(d: MissionDirector) -> void:
	var dump := EastingMap.RESERVE + Vector3(58, 0, 24)
	d.after(3.0, func() -> void:
		d.radio("Black 1: Their ammunition dump's on fire. Get your heads down!", dump))
	var goes := [[4.5, Vector3(-4, 0, -2), 2.2], [5.3, Vector3(5, 0, 6), 2.8], [6.0, Vector3(1, 0, -8), 3.4], [7.8, Vector3(9, 0, 1), 4.4], [9.1, Vector3(-7, 0, 9), 2.6]]
	for g: Array in goes:
		d.after(float(g[0]), func() -> void: _blow(d, dump + (g[1] as Vector3), float(g[2])))


## A big secondary explosion.
func _blow(d: MissionDirector, at: Vector3, size: float) -> void:
	at.y = d.world.ground_y(at) + 0.8
	d.world.combat.explode(at, {"dmg": 90.0, "radius": 5.0 + size, "fling": 11.0, "src": null, "size": size, "vfx": "fuel"})


## The army's guns and rocket launchers, all on the ground the last wave has
## to cross.
func _steel_rain(d: MissionDirector) -> void:
	for i: int in 3:
		var x := _hold_at.x + 104.0 + i * 16.0
		d.after(i * 3.5, func() -> void:
			d.world.rules._launch("barrage" if i != 1 else "artillery", d.side, Vector3(x, 0, -70), EAST, 0, {"sheaf": FireMission.LINE, "to": Vector3(x, 0, 74)}))


func _wave(d: MissionDirector, units: Array, call_text: String) -> void:
	d.radio(call_text, _hold_at + EAST * 120.0)
	for u: Array in units:
		var z := float(u[1])
		var v := _theirs(d, String(u[0]), _walk(d, Vector3(486.0, 0, z * 1.25)), Defs.yaw_of(Vector3.LEFT))
		if v.vdef.has("carry"):
			v.embark_new_squad()
		v.order_assault(_hold_at + Vector3(-4, 0, z * 0.6))


func _finish(d: MissionDirector) -> void:
	_give_up(d.world.soldiers.filter(func(s: Soldier) -> bool: return s.team == d.foe and Defs.flat(s.position - _hold_at).length() < 170.0))
	# back west over everything that's burning, into the last of the light
	scene(d, [{"at": _hold_at, "secs": 8.6, "up": 3.0, "fov": 44.0, "path": "0,2,-34,24,-5,1.3;8.6,-46,-22,58,-10,1.62"}])
	d.radio("PSYOP team: Loudspeakers are up. They're coming out of the holes with their hands in the air. There are hundreds of them.", _hold_at)
	var mine := (tanks + scouts).filter(func(v: Variant) -> bool: return _live(v)).size()
	var all := tanks.size() + scouts.size()
	var armour := 0
	var carriers := 0
	for id: int in _foe_tanks:
		if not d.alive(id):
			match String(_foe_tanks[id]):
				"t72m1":
					armour += 1
				"bmp1":
					carriers += 1
	var lost := "without losing a vehicle" if mine == all else "for %d of your %d vehicles" % [all - mine, all]
	d.after(9.0, func() -> void:
		d.win("73 Easting is held. You destroyed %d tanks and %d carriers %s. In the real battle, a cavalry troop this size destroyed 28 tanks, 16 carriers and 30 trucks in 23 minutes and lost no one. It had come through the sandstorm unseen, and it never gave the Guard the minute it needed." % [armour, carriers, lost]))


# --- as it goes ---------------------------------------------------------------------------

func tick(d: MissionDirector) -> void:
	if not _scarred:
		_scarred = true
		EastingMap.scar(d.world)  # (a client's own: Missions.shell)
	var lead := -1e9
	for v: Variant in tanks + scouts:
		if not _live(v):
			continue
		lead = maxf(lead, (v as Vehicle).position.x)
		if not _outpost_met and Defs.flat((v as Vehicle).position - EastingMap.OUTPOST).length() < 40.0:
			_outpost_met = true
			_at_the_outpost(d)
	if not _crested and lead > EastingMap.RIDGE_X - 34.0:
		_crested = true
		if _active(d, "line"):
			_over_the_top(d)
	if _crested and not _volleyed and _active(d, "line"):
		_first_volley(d)
	if not _roused and _done(d, "line") and lead > EastingMap.RESERVE.x - CLOSE_IN:
		_rouse(d, false)
	for id: int in _spared:
		var spared := d.world.entity(id) as Vehicle
		if _live(spared):
			spared.hp = spared.max_hp * 5.0
			spared.on_fire = false
	_hold_for_the_film(d)
	if not _missile.is_empty() and d.world.entity(int(_missile[0])) == null:
		_goes_up(d, _missile[1])
		_missile.clear()
	_cook_off(d)
	_on_the_lead(d)


## The crest: eight of them, side on to nothing, looking the wrong way.
func _over_the_top(d: MissionDirector) -> void:
	d.radio("Gunner: Contact! Tanks, direct front! Eight of them, dug in on the back of the slope. Fire! Fire sabot!", ctx.line)
	_no_smoke(d)
	for id: int in _line.slice(2, 6):
		var t := d.world.entity(id) as Vehicle
		if t != null:
			t.brew_up_next = 1  # (racked with loose shells, as they were: these ones lose their turrets)


## The first Abrams to have a T-72 in its sights over the top, and the film of
## the volley: from above the troop as it comes over, then with the rounds. Two
## darts and a missile are followed from the gun to a tank whose crew are
## looking at an empty skyline, and then the camera climbs away over the wrecks
## as the rest of the line goes the same way. Each of the first few to be hit
## goes to the first round, as they did.
func _first_volley(d: MissionDirector) -> void:
	for v: Variant in tanks:
		if not _live(v):
			continue
		var at := (v as Vehicle).position
		var near := _line.filter(func(id: int) -> bool: return d.alive(id) and Defs.flat(d.world.entity(id).position - at).length() < IN_SIGHT)
		if near.is_empty():
			continue
		_volleyed = true
		near.sort_custom(func(a: int, b: int) -> bool: return Defs.flat(d.world.entity(a).position - at).length() < Defs.flat(d.world.entity(b).position - at).length())
		for id: int in near.slice(1, 4):
			(d.world.entity(id) as Vehicle).hp = 1.0
		var first := d.world.entity(near[0]) as Vehicle
		if _driven(d) == null:
			_film_the_volley(d, v, first)
		else:
			first.hp = first.max_hp
			d.after(1.7, func() -> void: _goes_up(d, first))
		return


func _film_the_volley(d: MissionDirector, lead: Vehicle, first: Vehicle) -> void:
	var shots: Array = [{"on": lead.eid, "secs": OVERVIEW, "up": 2.0, "fov": 46.0, "path": "0,12,-10,58,-14,-1.15;%.1f,24,0,46,-10.5,-1.42" % OVERVIEW}]
	var t := OVERVIEW
	var guns := []
	var marks := []
	for i: int in 2:
		var pair := _pair(tanks, guns, marks, 25.0)
		if pair.is_empty():
			break
		guns.append(pair[0])
		marks.append(pair[1])
		shots.append(_with_a_dart(d, pair[0], pair[1], t))
		t += DART_SECS
	var next := _pair(scouts, guns, marks, 40.0)
	if not next.is_empty():
		shots.append(_with_a_missile(d, next[0], next[1], t))
		t += MISSILE_SECS
	shots.append({"on": first.eid, "at": first.position, "secs": 5.0, "up": 1.9, "fov": 44.0, "path": "0,-9,3,24,-10,1.5;5.0,-20,6,46,-17,1.74"})
	scene(d, shots)


## Nobody hides behind smoke as they come over the top: they fire. (It would
## stand between the camera and all it's there to see.)
func _no_smoke(d: MissionDirector) -> void:
	for v: Variant in tanks + scouts:
		if _live(v):
			var ours := v as Vehicle
			var had := ours.smoke_left
			ours.smoke_left = 0
			d.after(SMOKELESS, func() -> void:
				if _live(ours):
					ours.smoke_left = had)


## How much room a round from `gun` to `mark` has as it goes past our own on
## either side of it (m): on the left, on the right.
func _room(gun: Vehicle, mark: Vehicle) -> Vector2:
	var way := Defs.flat(mark.position - gun.position)
	var dir := way.normalized()
	var room := Vector2(50.0, 50.0)
	for v: Variant in tanks + scouts:
		if v == gun or not _live(v):
			continue
		var by := Defs.flat((v as Vehicle).position - gun.position)
		var on := by.dot(dir)
		if on < -4.0 or on > way.length():
			continue
		var off := by.dot(dir.cross(Vector3.UP))
		if off < 0.0:
			room.x = minf(room.x, -off)
		else:
			room.y = minf(room.y, off)
	return room


## The camera goes on the side with the more room, unless a telegraph pole would
## stand between where it pulls up and the tank.
func _side(gun: Vehicle, mark: Vehicle) -> float:
	var room := _room(gun, mark)
	var best := -1.0 if room.x > room.y else 1.0
	return -best if _poles_before(gun, mark, best) > _poles_before(gun, mark, -best) else best


func _poles_before(gun: Vehicle, mark: Vehicle, side: float) -> int:
	var way := Defs.flat(mark.position - gun.position).normalized()
	var to := Defs.flat(mark.position)
	var lens := to - way * (RoundRide.SHORT + RoundRide.PLATE) + way.cross(Vector3.UP) * side * RoundRide.OFF.y
	return gun.world.decor.filter(func(e: Array) -> bool:
		if String(e[0]) != "pole":
			return false
		var p := Defs.flat(e[1])
		return p.distance_to(Geometry3D.get_closest_point_to_segment(p, lens - way * 4.0, to)) < 4.0).size()


## Is it hurt, or beside something that burns? Its smoke would fill the lens.
func _in_smoke(v: Vehicle) -> bool:
	return v.on_fire or v.track_broken or v.hp < v.max_hp * 0.75 or v.world.structures.any(func(st: Structure) -> bool: return st.burn > 0.0 and Defs.flat(st.position - v.position).length() < 13.0)


## The one of `from` and the tank of the first line nearest each other, over
## `least` metres apart, with nothing of ours in between, leaving out those
## already spoken for: [gun, mark].
func _pair(from: Array[Vehicle], guns: Array, marks: Array, least: float) -> Array:
	var best := []
	var bd := 150.0
	for v: Variant in from:
		if not _live(v) or v in guns or _in_smoke(v):
			continue
		for id: int in _line:
			var t := (v as Vehicle).world.entity(id) as Vehicle
			if t == null or not _live(t) or t in marks:
				continue
			var far := Defs.flat(t.position - (v as Vehicle).position).length()
			if far <= least or far >= bd:
				continue
			var room := _room(v, t)
			if minf(room.x, room.y) > 3.5 and maxf(room.x, room.y) > 8.0:
				bd = far
				best = [v, t]
	return best


## A shot that goes with the round `gun` fires at `mark`, `t` seconds from now.
## Nothing else gets to that tank first, and it dies as the round arrives.
func _with_a_dart(d: MissionDirector, gun: Vehicle, mark: Vehicle, t: float) -> Dictionary:
	_spared[mark.eid] = d.world.time + t - QUIET
	_spared[gun.eid] = INF
	gun.forced_target = mark
	gun.cannon_t = t + DART_SECS  # (its own next round would beat the film's to it)
	d.after(t + RIDE_LEAD + DART_FLIES, func() -> void:
		_its_turn_is_over(gun)
		if _live(mark):
			var way := (mark.position - gun.position).normalized() if is_instance_valid(gun) else EAST
			d.world.combat.explode(mark.position + Vector3(0, 1.75, 0) - way * 1.5, {"dmg": 200.0, "radius": 2.5, "fling": 9.0, "src": gun if _live(gun) else null, "team": d.side, "size": 1.4, "dir": way, "hull_normal": -way})
		_goes_up(d, mark))
	return {"round": gun.eid, "into": mark.eid, "at": mark.position, "secs": DART_SECS, "lead": RIDE_LEAD, "fly": DART_FLIES, "side": _side(gun, mark)}


## And one that goes with a Bradley's missile, a real one: the tank goes up
## when it gets there.
func _with_a_missile(d: MissionDirector, gun: Vehicle, mark: Vehicle, t: float) -> Dictionary:
	_spared[mark.eid] = d.world.time + t - QUIET
	_spared[gun.eid] = INF
	gun.forced_target = mark
	gun.atgm_t = d.world.time + t + MISSILE_SECS
	_lane = [Defs.flat(gun.position), Defs.flat(mark.position), d.world.time + t - QUIET, d.world.time + t + MISSILE_SECS]
	d.after(t + RIDE_LEAD, func() -> void:
		if not _live(gun) or not _live(mark):
			_goes_up(d, mark)
			return
		gun.gunnery.launch("atgm", mark)
		_missile = [d.world.projectiles.back().eid, mark])
	return {"missile": gun.eid, "into": mark.eid, "at": mark.position, "secs": MISSILE_SECS, "lead": RIDE_LEAD, "side": _side(gun, mark)}


func _its_turn_is_over(v: Variant) -> void:
	if _live(v):
		_spared.erase((v as Vehicle).eid)
		(v as Vehicle).hp = (v as Vehicle).max_hp


## Hit where she keeps her shells: the turret goes, and what's left aboard
## follows it.
func _goes_up(d: MissionDirector, v: Variant) -> void:
	if not is_instance_valid(v):
		return
	var t := v as Vehicle
	var at := t.position
	_spared.erase(t.eid)
	if _live(t):
		t.brew_up_next = 1
		t.hp = 0.0
		t.knockout.destroyed()
	d.after(0.7, func() -> void: _blow(d, at, 2.4))


## For the last moments before a round the film goes with gets to its tank,
## nobody else fires on that one: it's this round that does it.
func _hold_for_the_film(d: MissionDirector) -> void:
	var now := d.world.time
	if not _lane.is_empty() and now > float(_lane[3]):
		_lane.clear()
	var quiet := not _lane.is_empty() or _spared.values().any(func(from: float) -> bool: return now > from)
	for v: Variant in tanks + scouts if quiet else []:
		if not _live(v):
			continue
		var ours := v as Vehicle
		# (a missile takes seconds to get there: none sets off, whatever for)
		ours.atgm_t = maxf(ours.atgm_t, now + 2.0)
		if is_instance_valid(ours.target) and (now > float(_spared.get(ours.target.eid, INF)) or _in_the_lane(ours.target.position, now)):
			ours.cannon_t = maxf(ours.cannon_t, 2.0)
			ours.mg_t = maxf(ours.mg_t, 2.0)


func _in_the_lane(p: Vector3, now: float) -> bool:
	if _lane.is_empty() or now < float(_lane[2]) or now > float(_lane[3]):
		return false
	var at := Defs.flat(p)
	return at.distance_to(Geometry3D.get_closest_point_to_segment(at, _lane[0], _lane[1])) < LANE


## Lorries that had fuel or shells aboard and have just been hit.
func _cook_off(d: MissionDirector) -> void:
	for id: int in _cargo.keys():
		var v := d.world.entity(id) as Vehicle
		if _live(v):
			_cargo[id] = v.position
			continue
		var at: Vector3 = _cargo[id]
		_cargo.erase(id)
		_blow(d, at, 3.6)
		d.after(0.5, func() -> void: _blow(d, at + Vector3(3, 0, -2), 2.4))
		d.after(1.4, func() -> void: _blow(d, at + Vector3(-3, 0, 3), 1.8))


## With a player at the controls of one of the troop's vehicles, the rest go
## by it: they keep their places round it as it moves, the scouts out in front
## until the tanks take the lead at the village.
func _on_the_lead(d: MissionDirector) -> void:
	if d.world.time < _conform_t:
		return
	_conform_t = d.world.time + CONFORM
	var lead := _driven(d)
	if lead == null:
		return
	if not _told_lead:
		_told_lead = true
		d.after(3.0, func() -> void:
			d.radio("Red 1: We're on you. Where you go, the troop goes. Climb out whenever you want the wider picture."))
	# (they drive for where it will be, or they'd be for ever arriving where it was)
	var gone: Vector3 = Defs.flat(lead.position - (ctx.get("lead_was", lead.position) as Vector3))
	ctx["lead_was"] = lead.position
	var to := lead.position + gone.limit_length(30.0) * 2.0
	var out: Array = SCOUTS_OUT if _active(d, "village") else SCOUTS_BACK
	_conform(d, to, tanks.filter(func(v: Variant) -> bool: return v != lead), ON_LEAD)
	_conform(d, to, scouts.filter(func(v: Variant) -> bool: return v != lead), out)


func _conform(d: MissionDirector, about: Vector3, vs: Array, places: Array) -> void:
	for i: int in vs.size():
		var v: Variant = vs[i]
		if not _live(v) or (v as Vehicle).piloted:
			continue
		var by: Vector2 = places[i % places.size()]
		var to := _walk(d, about + Vector3(by.x, 0, by.y))
		var key := "on%d" % (v as Vehicle).eid
		if Defs.flat(to - (ctx.get(key, Vector3.INF) as Vector3)).length() < 12.0:
			continue
		ctx[key] = to
		(v as Vehicle).order_assault(to)


## The two men in the bunker the lead Bradley all but drives over.
func _at_the_outpost(d: MissionDirector) -> void:
	d.radio("1st Platoon: We just drove up on a bunker. Two of them, hands up. It's an outpost, so they know we're here. Village dead ahead.", EastingMap.OUTPOST)
	d.after(3.0, func() -> void: _shell(d, "mortars", 26.0, 40.0))
	d.after(6.0, func() -> void:
		d.radio("Troop command: Twenty-threes in the village, both ends. TOW to mark, then every tank puts one round of HE into it. Fire on my command.", EastingMap.VILLAGE))


## Those of `men` still on their feet throw down their rifles.
func _give_up(men: Array) -> void:
	for s: Soldier in men.duplicate():
		if s.life == Soldier.Life.ALIVE:
			SoldierCaptivity.surrender(s)


# --- nobody in command ---------------------------------------------------------------------

## The troop fights as it did: on line, tanks first once the village is quiet,
## never stopping between one position and the next.
func drive(d: MissionDirector) -> void:
	# (each keeps to its own track across the open desert at first: sent
	# straight for the village they all close on the one road to it)
	if _part.is_empty() and d.world.time < 13.0:
		for v: Variant in tanks + scouts:
			if _live(v) and _once("v%d" % (v as Vehicle).eid, "abreast", 0.0):
				(v as Vehicle).order_move((v as Vehicle).position + EAST * 120.0, -1, Defs.yaw_of(EAST))
		return
	var stage := "village"
	var x := EastingMap.VILLAGE.x - 70.0
	var lead_tanks := false
	# (what's left in the village after a minute is behind the houses)
	if d.world.time > 60.0:
		stage = "into the village"
		x = EastingMap.VILLAGE.x + 14.0
	if _active(d, "line"):
		stage = "line"
		x = EastingMap.RIDGE_X + 20.0
		lead_tanks = true
	elif _active(d, "second"):
		stage = "second"
		x = EastingMap.SECOND_X - 34.0
		lead_tanks = true
	elif _active(d, "reserve"):
		stage = "reserve"
		x = EastingMap.RESERVE.x - 40.0
		lead_tanks = true
	elif _active(d, "hold"):
		stage = "hold"
		x = _hold_at.x + 18.0
	_line_up(tanks, stage, x, 15.0)
	_line_up(scouts, stage, x - (34.0 if lead_tanks else 0.0), 19.0)
	if stage == "hold":
		_call(d, "artillery", _hold_at + EAST * 95.0)


## Vehicles abreast, `gap` metres apart, up to the line at x.
func _line_up(vs: Array[Vehicle], stage: String, x: float, gap: float) -> void:
	for i: int in vs.size():
		var v: Variant = vs[i]
		if _live(v) and _once("v%d" % (v as Vehicle).eid, stage, 30.0):
			(v as Vehicle).order_assault(_astray(i, Vector3(x, 0, 4.0 + (i - (vs.size() - 1) * 0.5) * gap)))
