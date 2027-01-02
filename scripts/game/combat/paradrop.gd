class_name Paradrop
extends RefCounted
## Parachute drops: a transport runs in along a line and a squad goes out of
## its door, one man after another, to come down behind the enemy.
##
## The aircraft is a support aircraft like the others (a Projectile flown as a
## "jet", its `drop` the squad it carries), but a slow one at 75 m with a hold
## full of men: anything that shoots at aircraft shoots at it (Vehicle._scan),
## and one that's brought down takes whoever hasn't jumped with it.
##
## A paratrooper is a soldier from the moment he leaves the door. He falls
## free for a second on his static line, the canopy opens, and he comes down
## at a few metres a second, carried downwind (Fires.WIND, the wind the flares
## and the smoke drift on) and slipping his canopy toward a clear place to
## land: open ground near the spot the stick was called on, clear of water,
## roofs and woods if there is any within reach. He can be shot as he hangs and
## cannot shoot back. On the ground he gets out of his harness and goes to his
## place in the squad, which is the player's from the first man out.
##
## The host decides all of it (the scatter from world.rng, so a seed drops the
## same stick in the same place); the other players are sent the men as they
## are sent any soldier, and draw a canopy over each one who is coming down
## (Soldier.Act.CHUTE).

## How far a man is thrown forward as he leaves the door: the aircraft's speed
## is gone in about this long (s) once he's in the slipstream.
const THROW_TAU := 0.45
## The canopy: how far over the man's shoulders it rides (m), how wide it is
## drawn, and how long it lies on the ground once he's out of it (s).
const LINE := 6.2
const CANOPY_R := 3.3
const HIS_HARNESS := 0.7  # how long a man in a player's hands takes to get out of his (s)
const LINGER := 24.0
const SINKS_AWAY := 4.0  # and the last of that it takes to go down among the grass (s)


## Is this the squad a paradrop support carries? (false for a support that drops nobody)
static func is_drop(kind: String) -> bool:
	return Defs.SUPPORT.get(kind, {}).has("drop")


const SILK := preload("res://assets/gear/parachute/silk.res")
const CORDS := preload("res://assets/gear/parachute/cords.res")


## A canopy down on the ground, full size: silk let fall in Blender's cloth
## (tools/parachute_heap.py), downwind along its x; and its cords, strewn back
## to where he stepped out of it.
static func heaped() -> Mesh:
	return SILK


static func heaped_cords() -> Mesh:
	return CORDS


## A transport on a drop run (alive, whoever's it is).
static func is_plane(e: Variant) -> bool:
	return e is Projectile and (e as Projectile).drop != "" and not (e as Projectile).gone


## Something in the air that anti-aircraft weapons engage: a helicopter, or a
## transport on its drop run.
static func flying(e: Variant) -> bool:
	return (e is Vehicle and (e as Vehicle).is_air()) or is_plane(e)


## How long a man is in the air from a height `h` over the ground (s).
static func fall_time(h: float) -> float:
	var pd: Dictionary = Defs.PARA
	var free := 0.5 * 9.8 * float(pd.open) * float(pd.open)
	return float(pd.open) + maxf(h - free, 0.0) / float(pd.fall)


## How far downwind a man is carried coming down from `h` (flat).
static func wind_carry(h: float) -> Vector3:
	var pd: Dictionary = Defs.PARA
	return Fires.WIND * float(pd.drift) * maxf(fall_time(h) - float(pd.open), 0.0)


## Where along the run (metres past the release point) man `i` of `n` leaves the door.
static func exit_along(i: int, n: int) -> float:
	return (float(i) - float(n - 1) * 0.5) * float(Defs.PARA.gap)


## The point the aircraft's track is laid through so that the stick comes down
## on `spot`: short of it by the men's forward throw, and upwind of it by what
## the wind will carry them (the jumpmaster's release point).
static func release_point(spot: Vector3, dir: Vector3) -> Vector3:
	var pd: Dictionary = Defs.PARA
	return spot - dir * float(pd.speed) * THROW_TAU - wind_carry(float(pd.alt))


## (host) Sends the transport: in along `dir` at drop height, through the
## release point for `spot`.
static func launch(world: World, kind: String, team: int, spot: Vector3, dir: Vector3, by: int) -> Projectile:
	var pd: Dictionary = Defs.PARA
	var sd: Dictionary = Defs.SUPPORT[kind]
	var aim := release_point(spot, dir)
	aim.y = 0.0
	var st := aim - dir * 380.0
	st.y = maxf(world.terrain.landform.height(aim), world.terrain.landform.height(st)) + float(pd.alt)
	world.stat("para_drop")
	return world.spawn("projectile", {"ptype": ProjectileKind.JET, "team": team, "pos": st, "vel": dir * float(pd.speed), "target": aim, "fuse": 0.0, "thrower": 0, "by": by,
		"mk": String(sd.get("model", "")), "drop": String(sd.drop) if team >= 0 else "", "land": spot})


## (host) The transport's run, each tick: the next man goes when the aircraft
## reaches his place in the stick. `along`: metres past the release point.
static func plane_tick(p: Projectile, along: float) -> void:
	if p.aboard <= 0:
		return
	var n := stick_of(p.drop)
	var i := n - p.aboard
	if along < exit_along(i, n):
		return
	p.aboard -= 1
	_jump(p, i, n)


## How many men a drop's squad is.
static func stick_of(squad_kind: String) -> int:
	return (Defs.SQUADS.get(squad_kind, {}).get("members", []) as Array).size()


static func _jump(p: Projectile, i: int, n: int) -> void:
	var w := p.world
	var pd: Dictionary = Defs.PARA
	var run := p.heading_run()
	var sq: Squad = w.squads.get(p.drop_sid)
	if sq == null:
		# the first man out: the squad is its commander's from here
		sq = w.new_squad(p.team, p.by, p.drop)
		p.drop_sid = sq.sid
		sq.order_pos = w.nav.nearest_walkable(p.land)
		sq.facing = run
		var who := String(Defs.SQUADS[p.drop].name)
		w.send_msg(p.team, "info", "%s jumping over %s." % [who, Defs.grid_ref(p.land)], p.land)
		w.send_msg(1 - p.team, "alert", "Enemy paratroopers coming down at %s!" % Defs.grid_ref(p.land), p.land)
	var ut := String(Defs.SQUADS[p.drop].members[i])
	# out of the door on the left, just aft of the wing, and down into the slipstream
	var door := p.position - run * 3.0 + run.cross(Vector3.UP) * -1.6 + Vector3(0, -1.2, 0)
	var s: Soldier = w.spawn("soldier", {"utype": ut, "team": p.team, "owner": p.by, "pos": door, "yaw": Defs.yaw_of(run), "squad": sq.sid,
		"name": w.rules.random_name(p.team), "chute": true})
	sq.add(s)
	s.chute_v = Defs.flat(p.vel) + Vector3(0, -1.5, 0)
	# his place when they form up, and where he means to come down: the stick
	# closes up a little on its centre, each man a few metres off the line
	var slots: Array = sq.formation(sq.order_pos, run, n)
	s.hold_pos = slots[mini(i, slots.size() - 1)] if not slots.is_empty() else sq.order_pos
	s.hold_face = run
	var off := Defs.dir_of(w.rng.randf() * TAU) * sqrt(w.rng.randf()) * float(pd.scatter)
	s.chute_land = clear_spot(w, p.land + run * exit_along(i, n) * 0.6 + off, true)
	w.stat("para_jumped")
	if i == 0:
		s.say("Go! Go! Go!" if p.team == 0 else "Out! Everybody out!", true)


## Somewhere a man can come down at or near `p`: `p` itself if it's clear, else
## the nearest clear place found working outward from it. `open`: on open
## ground (not in the woods, in the shallows or on rubble) rather than merely
## where a man can stand.
static func clear_spot(w: World, p: Vector3, open: bool) -> Vector3:
	p = Vector3(clampf(p.x, -MapDims.HALF + 6.0, MapDims.HALF - 6.0), 0.0, clampf(p.z, -MapDims.HALF + 6.0, MapDims.HALF - 6.0))
	if _clear(w, p, open):
		return p
	for r: float in [4.0, 8.0, 13.0, 19.0, 26.0]:
		for k in 8:
			var q: Vector3 = p + Defs.dir_of(float(k) * TAU / 8.0 + r * 0.37) * r
			if Defs.in_map(q, 6.0) and _clear(w, q, open):
				return q
	return clear_spot(w, p, false) if open else w.nav.nearest_walkable(p)


static func _clear(w: World, p: Vector3, open: bool) -> bool:
	if w.water and (w.water.too_deep(p) or (open and w.water.depth_at(p) > 0.15)):
		return false
	var k := w.nav.kind_at(p)
	if k == Nav.SOLID or (open and k != Nav.FREE):
		return false
	if open and w.terrain.kind_at(p) == TerrainMap.WOODS:
		return false
	return SoldierBrain.house_at(w, p) == null


## (host) One tick of a man in the air, or on the ground getting out of his
## harness. Takes the place of everything else he does: he can't fight, move
## or take cover until he is out of it.
static func fall(s: Soldier, dt: float) -> void:
	var w := s.world
	var pd: Dictionary = Defs.PARA
	if s.chute < 0.0:
		# down: out of the harness, then to his place in the squad
		s.chute_cut -= dt
		if s.chute_cut <= 0.0 or s.life != Soldier.Life.ALIVE:
			s.chute_cut = 0.0
			if s.life == Soldier.Life.ALIVE:
				s.posture = Soldier.Post.STAND
				s.next_cover_eval = 0.0
				if s.ctl_peer == 0:  # (a man in a player's hands stays where he is till he's told)
					s.go_to(s.hold_pos, "slot", 1)
		return
	s.chute += dt
	if s.life == Soldier.Life.DEAD:
		s.chute_v.y = maxf(s.chute_v.y - 9.8 * dt, -30.0)  # nothing holds a dead man up: the canopy streams
		s.chute_v.x *= exp(-dt)
		s.chute_v.z *= exp(-dt)
	elif s.chute < float(pd.open):
		# on the static line: falling free, the aircraft's speed bleeding off
		s.chute_v.y -= 9.8 * dt
		var k := exp(-dt / THROW_TAU)
		s.chute_v.x *= k
		s.chute_v.z *= k
	else:
		s.chute_v.y = lerpf(s.chute_v.y, -float(pd.fall), 1.0 - exp(-dt * 3.0))
		var wind := Fires.WIND * float(pd.drift)
		var hv := wind
		if s.life == Soldier.Life.ALIVE:
			# where the wind alone would put him, and the slip that puts him on his spot instead
			var left := maxf((s.position.y - w.ground_y(s.position)) / float(pd.fall), 0.6)
			var slip := (Defs.flat(s.chute_land - s.position - wind * left) / left).limit_length(float(pd.steer))
			if s.ctl_peer != 0:
				# a commander in his player's hands (CommanderBody) slips his
				# canopy the way the player pushes, as hard as any man can slip
				# one; with the hands off him, or pushing him off the edge of
				# the map, he makes for his spot like the rest
				s.ctl_starve += dt
				var push := CommanderBody.wish(CommanderBody.hands(s))
				if push.length_squared() > 0.0001 and Defs.in_map(s.position, 6.0):
					slip = push * float(pd.steer)
			hv += slip
		var e := 1.0 - exp(-dt * 2.5)
		s.chute_v.x = lerpf(s.chute_v.x, hv.x, e)
		s.chute_v.z = lerpf(s.chute_v.z, hv.z, e)
	s.position += s.chute_v * dt
	if s.life == Soldier.Life.ALIVE:
		s.act = Soldier.Act.CHUTE
		s.posture = Soldier.Post.STAND
		s._face(Defs.flat(s.chute_v), dt, 2.0)
	if s.position.y <= w.ground_y(s.position):
		_touch_down(s)


static func _touch_down(s: Soldier) -> void:
	var w := s.world
	var pd: Dictionary = Defs.PARA
	var p := s.position
	# what he came down on, and the chance it hurt him
	var risk := float(pd.open_ground)
	var what := ""
	if w.water and w.water.too_deep(p):
		what = "water"  # he swims for the bank and loses nothing but his dignity
		risk = 0.0
	elif w.nav.kind_at(p) == Nav.SOLID or SoldierBrain.house_at(w, p) != null:
		what = "hard"
		risk = float(pd.hard)
	elif w.terrain.kind_at(p) == TerrainMap.WOODS:
		what = "woods"
		risk = float(pd.woods)
	if what == "water" or what == "hard":
		p = clear_spot(w, p, false)
	s.position = Vector3(p.x, w.ground_y(p), p.z)
	var air_t := s.chute
	s.chute = -1.0
	s.chute_v = Vector3.ZERO
	s._gy_t = -1.0
	s.act = Soldier.Act.IDLE
	if what != "":
		w.stat("para_landed_" + what)
	if OS.has_environment("FL_DEBUG_PARA"):
		print("PARA t=%.1f %s down at (%.0f, %.0f) %s (risk %.2f), %.1f m from his spot, %.1f s in the air, life %d" % [w.time, s.sname, p.x, p.z, what if what != "" else "in the open", risk,
			Defs.flat(s.chute_land - p).length(), air_t, s.life])
	if s.life != Soldier.Life.ALIVE:
		return  # shot on the way down: he lies where he fell
	w.stat("para_landed")
	s.posture = Soldier.Post.CROUCH
	# (a player's own man is out of it as his hands let go of the toggles)
	s.chute_cut = float(pd.harness) if s.ctl_peer == 0 else HIS_HARNESS
	if w.rng.randf() < risk:
		# a bad landing: an ankle, a knee, a branch (it hurts him; it doesn't put him out of the fight)
		var hurt := minf(w.rng.randf_range(12.0, 38.0), s.hp - 5.0)
		if hurt > 0.0:
			w.stat("para_hurt")
			s.take_damage(hurt, null, Vector3.DOWN, "fall")
			s.say("Agh, my ankle!" if what != "woods" else "Hung up in the trees!", true)


## (host) A transport has taken all it can (Projectile.air_hit): it goes down,
## and the men still aboard go with it.
static func plane_down(p: Projectile, src: Variant) -> void:
	if p.gone or p.drop == "":
		return
	if OS.has_environment("FL_DEBUG_PARA"):
		print("PARA t=%.1f transport down, %d aboard" % [p.world.time, p.aboard])
	var w := p.world
	var sd_name := String(p.mk).capitalize()
	for k: Variant in Defs.SUPPORT:
		if String(Defs.SUPPORT[k].get("model", "")) == p.mk and Defs.SUPPORT[k].has("drop"):
			sd_name = String(Defs.SUPPORT[k].name).get_slice(" ", 0) + " " + String(Defs.SUPPORT[k].name).get_slice(" ", 1)
	w.stat("para_plane_down")
	for i in p.aboard:
		w.stat("para_lost")
	var gr := Defs.grid_ref(p.position)
	if p.aboard > 0:
		w.send_msg(p.team, "alert", "%s shot down over %s with %d %s still aboard!" % [sd_name, gr, p.aboard, "man" if p.aboard == 1 else "men"], p.position)
	else:
		w.send_msg(p.team, "alert", "%s shot down over %s. The stick was out." % [sd_name, gr], p.position)
	if src is Entity and (src as Entity).team >= 0:
		w.send_msg((src as Entity).team, "info", "Enemy transport shot down over %s!" % gr, p.position)
	p.aboard = 0
	w.fx_event([Fx.EXPLODE, p.position, 2.2, "he"])
	w.fx_event([Fx.DEBRIS, p.position, Color(0.2, 0.21, 0.22), 14])
	w.despawn(p)


## The transport a vehicle with anti-aircraft weapons would engage from `eye`:
## the nearest hostile one on a drop run within `reach` metres over the ground
## that it can see (null if none).
static func plane_for(v: Vehicle, eye: Vector3, ex: Array, reach: float) -> Projectile:
	var w := v.world
	var best: Projectile = null
	var bd := reach
	for p: Projectile in w.projectiles:
		if p.drop == "" or p.gone or p.team == v.team or p.team < 0:
			continue
		var d := Defs.flat(p.position - v.position).length()
		if d < bd and w.combat.can_see_from(eye, p, ex):
			bd = d
			best = p
	return best


# --- the canopy (view) ---------------------------------------------------------------

static var _cloth: Array[StandardMaterial3D] = [null, null]


## The canopy's cloth: olive drab for the Coalition, a pale khaki for the Rebels' CSAT chutes.
static func cloth(team: int) -> StandardMaterial3D:
	var t := 1 if team == 1 else 0
	if _cloth[t] == null:
		var m := StandardMaterial3D.new()
		m.albedo_color = Color(0.2, 0.23, 0.15) if t == 0 else Color(0.56, 0.52, 0.4)
		m.roughness = 0.95
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		m.vertex_color_use_as_albedo = true
		# (the sun shows through the nylon from underneath)
		m.backlight_enabled = true
		m.backlight = Color(0.12, 0.14, 0.09) if t == 0 else Color(0.28, 0.26, 0.2)
		_cloth[t] = m
	return _cloth[t]


static var _gores: Array[ShaderMaterial] = [null, null]


## The same cloth spilled and lying on the ground, near enough to see its gores and seams.
static func lying_cloth(team: int) -> ShaderMaterial:
	var t := 1 if team == 1 else 0
	if _gores[t] == null:
		var air := cloth(team)
		var m := ShaderMaterial.new()
		m.shader = preload("res://scripts/shaders/spilled_silk.gdshader")
		m.set_shader_parameter("gores", load("res://assets/gear/parachute/gores.jpg"))
		m.set_shader_parameter("colour", air.albedo_color)
		m.set_shader_parameter("sunlit", air.backlight)
		m.set_shader_parameter("wide", CANOPY_R / 0.9)
		NearLight.follow(m)  # (the sky shining through it)
		_gores[t] = m
	return _gores[t]


static var _strewn: ShaderMaterial


## The cords as they lie strewn: the same nylon, dulled by the dirt.
static func strewn() -> ShaderMaterial:
	if _strewn == null:
		_strewn = ThinLine.material(Color(0.5, 0.49, 0.43))
		_strewn.set_shader_parameter("laid", 0.0035)
	return _strewn


static var _cord: ShaderMaterial


## The suspension lines' cord: off-white nylon.
static func cord() -> ShaderMaterial:
	if _cord == null:
		_cord = ThinLine.material(Color(0.8, 0.79, 0.74))
	return _cord


## A man's parachute, drawn on every player's machine from what is replicated
## of him (his place, and that he is under it): it streams out of the pack and
## fills in his first second and a half, rides over him swaying as he comes
## down, and when he lands (or is killed in the air) it spills its air, sinks
## downwind of him and lies there a few seconds before it's gone.
class Canopy extends Node3D:
	var man: Soldier
	var world: World
	var age := 0.0
	var down_t := -1.0  # since he let go of it (-1: still flying)
	var _hang: Node3D
	var _silk: MeshInstance3D
	var _lines: Array[MeshInstance3D] = []
	var _ph := 0.0
	var _sink_from := Vector3.ZERO
	var _spilled := false
	var _cords: MeshInstance3D
	var _team := 0

	static func make(s: Soldier) -> Canopy:
		var c := Canopy.new()
		c.man = s
		c.world = s.world
		c._ph = float(s.eid % 97) * 0.41
		if OS.has_environment("FL_DEBUG_PARA"):
			print("PARA canopy over %s at %.0f m (%s)" % [s.display_name(), s.position.y - s.world.ground_y(s.position), "host" if s.world.srv else "client"])
		c._hang = Node3D.new()
		c.add_child(c._hang)
		c._silk = MeshInstance3D.new()
		c._silk.mesh = FlareViews.canopy()
		c._silk.material_override = Paradrop.cloth(s.team)
		c._silk.position = Vector3(0, Paradrop.LINE, 0)
		c._team = s.team
		Paradrop.lying_cloth(s.team)  # (its picture read now, not as he lands)
		c._hang.add_child(c._silk)
		# the suspension lines, rim to risers
		var k := Paradrop.CANOPY_R / 0.9
		for i in 8:
			var a := (float(i) + 0.5) * TAU / 8.0
			var rim := Vector3(cos(a) * Paradrop.CANOPY_R, Paradrop.LINE, sin(a) * Paradrop.CANOPY_R)
			var riser := Vector3(cos(a) * 0.22, 0.15, sin(a) * 0.1)
			var seg := rim - riser
			var line := Res.mi(c._hang, Res.cyl(0.012, 0.012, 1.0, 4), Paradrop.cord(), riser + seg * 0.5, Vector3.ZERO, false)
			line.quaternion = Quaternion(Vector3.UP, seg.normalized())
			line.scale = Vector3(1.0, seg.length(), 1.0)
			c._lines.append(line)
		c._silk.scale = Vector3(k, k, k) * 0.05
		s.world.add_child(c)
		c._follow(0.0)
		return c

	func _process(dt: float) -> void:
		if down_t < 0.0 and is_instance_valid(man) and not man.gone and man.act == Soldier.Act.CHUTE and man.life != Soldier.Life.DEAD:
			_follow(dt)
			return
		if down_t < 0.0:
			down_t = 0.0
			_sink_from = _silk.global_position
			for l in _lines:
				l.visible = false
		down_t += dt
		if down_t > Paradrop.LINGER:
			_press(Vector3.ZERO, 0.0)
			queue_free()
			return
		# spilled: it sinks, sliding off downwind and crumpling as it comes, and
		# goes flat on the ground (well clear of him: it lay round his feet like a lid)
		var at := _sink_from + Fires.WIND * minf(down_t, 2.6) * 2.2
		var floor_y: float = world.ground_y(at) + 0.01
		var lands := maxf(_sink_from.y - floor_y, 0.5) / SINKS
		at.y = maxf(_sink_from.y - SINKS * down_t, floor_y)
		if not _spilled:
			_spill()
		_silk.set_instance_shader_parameter("spilt", SPILT * minf(down_t / lands, 1.0) + (1.0 - SPILT) * clampf((down_t - lands) / SETTLES, 0.0, 1.0))
		var sunk := 0.9 * smoothstep(Paradrop.LINGER - Paradrop.SINKS_AWAY, Paradrop.LINGER, down_t)
		_hang.global_transform = Transform3D(Basis.IDENTITY, at).interpolate_with(_lie(at), smoothstep(0.0, lands, down_t)).translated(Vector3.DOWN * sunk)
		_press(at, smoothstep(lands * 0.8, lands + SETTLES, down_t) * (1.0 - smoothstep(Paradrop.LINGER - Paradrop.SINKS_AWAY, Paradrop.LINGER, down_t)))
		_cords.visible = down_t > lands * 0.75
		# (strewn on the ground from the first: let down with the silk, they swept across the eyes of the man who landed)
		_cords.global_transform = _lie(Vector3(at.x, floor_y - 0.12 * (1.0 - smoothstep(lands * 0.75, lands * 0.75 + 0.4, down_t)) - sunk, at.z))

	const SINKS := 3.6  # how fast it comes down with no one under it (m/s)
	const SPILT := 0.55  # how far gone it is as it touches the ground
	const SETTLES := 0.9  # and how long the last of its air takes to leave it, down (s)

	## The grass under it goes down with it, and gets up again as it goes.
	func _press(at: Vector3, flat: float) -> void:
		if world != null and world.atmo != null and world.atmo.grass != null:
			world.atmo.grass.press(get_instance_id(), at, flat)

	## The air goes out of it: the cloth that will lie there, its cords back to him.
	func _spill() -> void:
		_spilled = true
		_silk.mesh = Paradrop.heaped()
		_silk.material_override = Paradrop.lying_cloth(_team)
		_silk.custom_aabb = AABB(Vector3(-4, -0.5, -4), Vector3(8, 3.5, 8))
		_silk.position = Vector3.ZERO
		_silk.scale = Vector3.ONE
		var cords := MeshInstance3D.new()
		_cords = cords
		cords.mesh = Paradrop.heaped_cords()
		cords.material_override = Paradrop.strewn()
		cords.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		cords.visibility_range_end = 30.0
		_hang.add_child(cords)

	## How it lies at `at`: downwind, along the slope of the ground.
	func _lie(at: Vector3) -> Transform3D:
		var down := Vector3(Fires.WIND.x, 0.0, Fires.WIND.z).normalized()
		var across := Vector3.UP.cross(down)
		var along := down * 4.0 + Vector3.UP * (world.ground_y(at + down * 2.0) - world.ground_y(at - down * 2.0))
		var over := across * 3.0 + Vector3.UP * (world.ground_y(at + across * 1.5) - world.ground_y(at - across * 1.5))
		var x := along.normalized()
		var y := along.cross(over).normalized()
		return Transform3D(Basis(x, y, x.cross(y)), at)

	func _follow(dt: float) -> void:
		age += dt
		visible = man.life != Soldier.Life.HIDDEN and man.seen_by_local()
		# the risers meet at his shoulders; the whole rig swings a little under the canopy
		var sway := Vector3(sin(age * 1.5 + _ph) * 0.07, 0.0, cos(age * 1.2 + _ph * 1.7) * 0.05)
		_hang.global_transform = Transform3D(Basis.from_euler(sway), man.global_position + Vector3(0, 1.45, 0))
		# streaming out of the pack, then it fills with a snap
		var open := smoothstep(0.55, 1.35, age)
		var k := Paradrop.CANOPY_R / 0.9
		var breathe := 1.0 + 0.025 * sin(age * 2.3 + _ph)
		_silk.scale = Vector3(k * lerpf(0.1, 1.0, open) * breathe, k * lerpf(1.7, 1.0, open), k * lerpf(0.1, 1.0, open) * breathe)
		# (not from his own eyes, a hand's breadth from the risers: there they
		# were white beams across the view, ending in mid air)
		var cam := get_viewport().get_camera_3d()
		var away := cam == null or cam.global_position.distance_to(_hang.global_position) > 2.5
		for l in _lines:
			l.visible = open > 0.6 and away
