class_name Pet
extends Entity
## A village dog or cat. It lives round its village, keeps out of the way of
## men and runs from shooting; it comes up to a man resting nearby and hopes.
## Feed it (an idle soldier now and then, or a player's own man crouched
## still beside it) and it starts to like him; liked enough, it follows him
## about, runs from the shooting and comes back to him, and if he's killed it
## lies down by him. Nobody's side: both sides see it, neither shoots it.
## Its choices come off its own random numbers, never the battle's, and it
## takes eids from a range of its own, so a battle with animals in it plays the
## same for everyone else as one without.

const EID0 := 1 << 28  # (pets' eids: well clear of everything else's)
enum {DOG, CAT}
enum {ST_IDLE, ST_WANDER, ST_FLEE, ST_FOLLOW, ST_BEG, ST_EAT, ST_MOURN}
const NAMES := ["dog", "cat"]
const SIZE := [0.82, 0.48]  # on the coyote's frame
const WALK := [1.3, 0.9]
const TROT := [3.2, 2.4]
const RUN := [7.0, 6.0]
## Liking: what one meal is worth, and how much it takes to follow a man.
const MEAL := [0.25, 0.17]
const FOLLOWS_AT := 0.66
const WANDER_R := 22.0

var species: int = DOG
var home := Vector3.ZERO
var st: int = ST_IDLE
var spd := 0.0  # how fast it's going (m/s), sent for the gait
var friend_id := -1  # the man it follows
var fond := {}  # (host) eid -> how much it likes him, 0..1
var _goal := Vector3.ZERO
var _st_t := 0.0
var _think_t := 0.0
var _r := 1  # (host) its own random numbers
var _offer_t := 0.0  # (host) a player's man crouched beside it, holding something out
var _offer_by := -1
var _mourned := false
var _grief_t := 0.0
var _asked := false  # (host) begging: it has had its answer from this man
var _bark_t := 0.0
var _flee_from := Vector3.ZERO

var _mm: MultiMesh
var _ph := 0.0
var _head := 0.0
static var _mesh: Mesh
static var _mat: ShaderMaterial


func ekind() -> String:
	return "pet"


func display_name() -> String:
	return "the " + NAMES[species]


func apply_props(d: Dictionary) -> void:
	if d.has("species"):
		species = int(d.species)
	if d.has("pos"):
		position = d.pos
		net_pos = d.pos
	if d.has("home"):
		home = d.home
	if d.has("friend"):
		friend_id = int(d.friend)


func get_props() -> Dictionary:
	return {"species": species, "pos": position, "home": home, "friend": friend_id}


func on_spawned() -> void:
	net_pos = position
	net_init = true
	if srv:
		_r = (int(world.settings.get("seed", 1)) * 2654435761 + eid * 40503) & 0xFFFFFFFF
		if _r == 0:
			_r = 1
		_goal = position
		_st_t = 2.0 + float(_rand() & 0xFF) / 32.0
	if world.has_view:
		_build_model()


func exposed_points() -> Array:
	return [position + Vector3(0, 0.4, 0)]


func center_point() -> Vector3:
	return position + Vector3(0, 0.4, 0)


func hit_factor() -> float:
	return 0.0


## (host) Its own little stream of random numbers (xorshift).
func _rand() -> int:
	var x := _r
	x ^= (x << 13) & 0xFFFFFFFF
	x ^= x >> 17
	x ^= (x << 5) & 0xFFFFFFFF
	_r = x
	return x


func _randf() -> float:
	return float(_rand() & 0xFFFF) / 65535.0


func friend() -> Soldier:
	if friend_id < 0:
		return null
	var f := world.entity(friend_id) as Soldier
	return f if f != null and not f.gone else null


# --- what it does (host) ------------------------------------------------------------------

func sim(dt: float) -> void:
	_think_t -= dt
	if _think_t <= 0.0:
		_think_t = 0.5
		_think()
	_st_t -= dt
	var want := 0.0
	match st:
		ST_WANDER:
			want = WALK[species]
		ST_FLEE:
			want = RUN[species]
		ST_FOLLOW:
			var d := Defs.flat(_goal - position).length()
			want = 0.0 if d < 0.6 else (WALK[species] if d < 4.0 else (TROT[species] if d < 12.0 else RUN[species]))
		ST_BEG, ST_MOURN:
			want = 0.0 if Defs.flat(_goal - position).length() < 0.5 else WALK[species]
	spd = move_toward(spd, want, dt * 6.0)
	if spd > 0.05:
		var to := Defs.flat(_goal - position)
		var d2 := to.length()
		if d2 < 0.3:
			spd = 0.0
		else:
			var dir := to / d2
			var step := position + dir * minf(spd * dt, d2)
			if world.nav and not world.nav.walkable(step):
				# something in the way: try along it, else give up this way
				var side := Vector3(-dir.z, 0, dir.x)
				var alt := position + side * spd * dt
				if world.nav.walkable(alt):
					step = alt
				else:
					spd = 0.0
					_goal = position
					step = position
			step.y = world.ground_y(step)
			position = step
			rotation.y = lerp_angle(rotation.y, Defs.yaw_of(dir), 1.0 - exp(-dt * 8.0))
	if st == ST_BEG or st == ST_EAT or st == ST_MOURN or st == ST_FOLLOW:
		# looking at whoever it's with
		var who := _with()
		if who != null and spd < 0.1:
			var to2 := Defs.flat(who.position - position)
			if to2.length() > 0.2:
				rotation.y = lerp_angle(rotation.y, Defs.yaw_of(to2), 1.0 - exp(-dt * 4.0))
	if not is_processing() and not _settled():
		set_process(true)


func _with() -> Soldier:
	if st == ST_FOLLOW or st == ST_MOURN:
		return friend()
	return world.entity(_offer_by) as Soldier if _offer_by >= 0 else null


func _set_st(s: int, t: float) -> void:
	if s != st:
		net_dirty = true
	st = s
	_st_t = t


func _think() -> void:
	# the shooting: away from it, fast, and back when it's quiet
	var scare := _scare()
	if scare != Vector3.INF:
		_flee(scare)
		return
	if st == ST_FLEE and _st_t > 0.0:
		return
	if st == ST_EAT and _st_t > 0.0:
		return
	var f := friend()
	if f != null and _keep_to(f):
		return
	if _offered():
		return
	if _beg():
		return
	_offer_by = -1
	# its own business: a wander round its village, a sit, a lie down
	if _st_t > 0.0 and (st == ST_IDLE or st == ST_WANDER):
		return
	_own_business()


## Off away from the shooting at `scare`, fast, for a few seconds.
func _flee(scare: Vector3) -> void:
	_flee_from = scare
	var away := Defs.flat(position - scare)
	if away.length() < 0.1:
		away = Vector3(_randf() - 0.5, 0, _randf() - 0.5)
	_goal = position + away.normalized() * (18.0 + 10.0 * _randf())
	_goal = world.nav.nearest_walkable(_goal) if world.nav else _goal
	_set_st(ST_FLEE, 5.0 + 4.0 * _randf())
	_offer_t = 0.0


## With a friend: mourning him, at his heels, or waiting where it lost him.
## False once it has forgotten him (it goes about its own business then).
func _keep_to(f: Soldier) -> bool:
	if f.life == Soldier.Life.DEAD or f.life == Soldier.Life.HIDDEN:
		_mourn(f)
		return true
	if f.riding == null and Defs.flat(f.position - position).length() < 90.0:
		# at his heels: a little behind him and to one side
		var back := Basis(Vector3.UP, f.rotation.y) * Vector3(0.9 if (eid & 1) == 0 else -0.9, 0, 1.8)
		_goal = f.position + back
		_set_st(ST_FOLLOW, 1.0)
		_offered()
		return true
	# he's gone off in a vehicle, or too far: it waits where it lost him, and forgets him slowly
	fond[friend_id] = float(fond.get(friend_id, 0.0)) - 0.004
	if float(fond[friend_id]) < 0.4:
		_lose_friend()
		return false
	_set_st(ST_IDLE, 1.0)
	return true


## Begging: someone resting nearby, it goes over and hopes; sat at his feet,
## it looks up at him. False when there's no one to beg from.
func _beg() -> bool:
	if st != ST_BEG or _st_t <= 0.0:
		var man := _resting_man()
		if man != null and (species == DOG or (_rand() & 3) == 0):
			_offer_by = man.eid
			_asked = false
			_goal = man.position + Defs.flat(position - man.position).normalized() * 1.4
			_set_st(ST_BEG, 20.0 + 15.0 * _randf())
			_bark_t -= 0.5
			if species == DOG and _bark_t <= 0.0:
				_bark_t = 12.0 + 10.0 * _randf()
				world.say(self, ["Woof!", "Wuff!", "*whines*", "Arf!"][_rand() & 3])
			return true
	if st == ST_BEG and _st_t > 0.0:
		var m := world.entity(_offer_by) as Soldier
		if m != null and m.life == Soldier.Life.ALIVE and Defs.flat(m.position - home).length() < WANDER_R * 2.0:
			if m.is_moving():
				_goal = m.position + Defs.flat(position - m.position).normalized() * 1.4
			elif not _asked and Defs.flat(m.position - position).length() < 2.2:
				# sat at his feet, looking up at him: does he give it anything?
				_asked = true
				SoldierDowntime.maybe_feed(m, self)
			return true
	return false


## A wander round its village, or a sit or lie down where it is.
func _own_business() -> void:
	if (_rand() & 0xFF) < (90 if species == DOG else 60):
		var a := _randf() * TAU
		var r := WANDER_R * sqrt(_randf())
		_goal = home + Vector3(cos(a), 0, sin(a)) * r
		if world.nav:
			_goal = world.nav.nearest_walkable(_goal)
		_set_st(ST_WANDER, 12.0)
	else:
		_set_st(ST_IDLE, (6.0 if species == DOG else 14.0) + 10.0 * _randf())


## Where the nearest shooting or a vehicle bearing down is, or INF.
func _scare() -> Vector3:
	var ears := 28.0 if species == DOG else 34.0
	var f := friend()
	for s in world.soldiers_near(position, ears):
		if s.life == Soldier.Life.ALIVE and world.time - s.last_shot_t < 1.2:
			# (its own man's shooting it's used to, a little)
			if s == f and Defs.flat(s.position - position).length() > 6.0:
				continue
			return s.position
	for v in world.vehicles:
		if v.gone or v.is_air():
			continue
		var d := Defs.flat(v.position - position).length()
		if d < 14.0 and v.velocity.length() > 1.5:
			return v.position
	return Vector3.INF


## A soldier sitting about in the quiet near its village.
func _resting_man() -> Soldier:
	for s in world.soldiers_near(position, 12.0):
		if s.life != Soldier.Life.ALIVE or s.riding != null or s.mounted != null or s.is_moving() or s.task != "" or world.time - s.last_shot_t < 15.0 or s._danger():
			continue
		return s
	return null


## (host) A player's own man crouched still right beside it, a hand held out:
## after a couple of seconds it takes what he's offering.
func _offered() -> bool:
	for s in world.soldiers_near(position, 2.4):
		if s.ctl_peer == 0 or s.life != Soldier.Life.ALIVE or s.posture != Soldier.Post.CROUCH or s.is_moving():
			continue
		if _offer_by != s.eid:
			_offer_by = s.eid
			_offer_t = 0.0
		_offer_t += 0.5
		_goal = position
		_set_st(ST_BEG, 2.0)
		if _offer_t >= 2.0:
			_offer_t = 0.0
			fed_by(s)
			world.stat("pet_fed_by_player")
		return true
	_offer_t = 0.0
	return false


## (host) A man has given it something to eat.
func fed_by(s: Soldier) -> void:
	_set_st(ST_EAT, 4.0)
	_offer_by = s.eid
	_goal = position
	var was := float(fond.get(s.eid, 0.0))
	var now := minf(1.0, was + MEAL[species])
	fond[s.eid] = now
	world.stat("pet_fed")
	if species == CAT:
		world.say(self, ["Mrrp.", "*purrs*", "Mew."][_rand() % 3])
	if friend_id < 0 and was < FOLLOWS_AT and now >= FOLLOWS_AT and s.team >= 0:
		friend_id = s.eid
		net_dirty = true
		world.push_props(self, {"friend": friend_id})
		world.emote(self, Personality.MOOD_LOVE)
		world.emote(s, Personality.MOOD_LOVE)
		s.say(String(ADOPT_LINES[species][_rand() % ADOPT_LINES[species].size()]), true)
		world.send_msg(s.team, "info", "%s has made a friend: a %s follows him about now." % [s.sname, NAMES[species]], position)
		world.stat("pet_adopted")
	elif now > was:
		world.emote(self, Personality.MOOD_LOVE)


const ADOPT_LINES := [
	["Looks like I've got a dog now.", "Alright, alright. You can come.", "Who's a good boy? You are.", "Don't tell the sergeant."],
	["Fine. You can stay.", "Cat's decided I'm hers, apparently.", "Don't get attached, cat.", "Huh. She likes me."],
]


## Its man is dead: it goes and lies by him, and won't be moved for a while.
func _mourn(f: Soldier) -> void:
	if not _mourned:
		_mourned = true
		_goal = f.position + Defs.flat(position - f.position).normalized() * 0.9
		_set_st(ST_MOURN, 90.0)
		world.stat("pet_mourns")
	if st == ST_MOURN and _st_t > 0.0:
		_grief_t -= 0.5
		if Defs.flat(_goal - position).length() < 0.6 and _grief_t <= 0.0:
			_grief_t = 15.0
			world.emote(self, Personality.MOOD_GRIEF)
			if species == DOG:
				world.say(self, "*whimpers*")
		return
	_lose_friend()
	home = position
	world.push_props(self, {"home": home})


func _lose_friend() -> void:
	fond.erase(friend_id)
	friend_id = -1
	_mourned = false
	net_dirty = true
	world.push_props(self, {"friend": -1})
	_set_st(ST_IDLE, 3.0)


# --- the wire -----------------------------------------------------------------------------

func is_static() -> bool:
	return spd < 0.01 and st != ST_FOLLOW and st != ST_FLEE


func write_state(b: StreamPeerBuffer) -> void:
	put_v3(b, position)
	put_ang(b, rotation.y)
	b.put_u8(st)
	b.put_u8(clampi(roundi(spd * 20.0), 0, 255))


func read_state(b: StreamPeerBuffer) -> void:
	net_pos = get_v3(b)
	net_yaw = get_ang(b)
	st = b.get_u8()
	spd = float(b.get_u8()) / 20.0
	if not is_processing():
		set_process(true)


# --- view ---------------------------------------------------------------------------------

func _process(dt: float) -> void:
	var t0 := Time.get_ticks_usec()
	_view_process(dt)
	if world:
		world.vp("pets", t0)


func _view_process(dt: float) -> void:
	if not world.has_view or _mm == null:
		return
	if not srv:
		net_smooth(dt)
	_pose(dt)
	if _settled():
		set_process(false)


## Whether its pose has come to rest: standing or lying still with its head
## where it wants it, and (on a client) arrived where the host last put it.
## Then a frame would change nothing, so it stops being drawn anew each frame
## until it moves again (the host wakes it in sim, a client in read_state).
## Most of a battle's dogs and cats spend most of it like this.
func _settled() -> bool:
	if spd != 0.0 or _head != _head_down():
		return false
	if srv:
		return true
	if not position.is_equal_approx(net_pos) or absf(angle_difference(rotation.y, net_yaw)) > 0.0001:
		return false
	# (the last fraction of a millimetre the smoothing would creep over)
	position = net_pos
	rotation.y = net_yaw
	return true


## How far down it wants its head: down to eat, or to sniff about when it's
## standing idle.
func _head_down() -> float:
	return 0.95 if st == ST_EAT or st == ST_MOURN else (0.35 if st == ST_IDLE else 0.0)


## Stride length (on the coyote's frame) and how far the legs swing, by gait.
const STRIDE := [0.9, 1.5, 3.0]
const SWING := [0.34, 0.45, 0.72]
## What the shader was last given to animate it by.
var _shown := Color(-1.0, -1.0, -1.0, -1.0)
var _sent := 0  # (how many times it has been: for the tests)


## Moves the legs on and the head up or down, and hands the shader the new
## pose. Most of a battle's dogs and cats lie or stand about, and a still
## animal's pose is the same as last frame's: it isn't sent again.
func _pose(dt: float) -> void:
	var v := spd
	var gait := 0 if v < 1.8 else (1 if v < 4.5 else 2)
	var amp := 0.0
	if v != 0.0:
		_ph = fposmod(_ph + v * dt / (float(STRIDE[gait]) * float(SIZE[species])), 1.0)
		amp = float(SWING[gait]) * clampf(v / 0.5, 0.0, 1.0)
	_head = move_toward(_head, _head_down(), dt * 1.5)
	var c := Color(_ph, (3.0 + species) / 8.0, amp, gait * 2.0 + minf(_head, 0.99))
	if c != _shown:
		_shown = c
		_sent += 1
		_mm.set_instance_custom_data(0, c)


func _build_model() -> void:
	if _mesh == null:
		WildlifeModels.lod = 0
		_mesh = WildlifeModels.coyote_mesh()
		var sh := Shader.new()
		sh.code = Wildlife.BEAST_SHADER
		_mat = ShaderMaterial.new()
		_mat.shader = sh
		_mat.set_shader_parameter("detail", 2)
	_mm = MultiMesh.new()
	_mm.transform_format = MultiMesh.TRANSFORM_3D
	_mm.use_custom_data = true
	_mm.mesh = _mesh
	_mm.instance_count = 1
	var s: float = SIZE[species]
	_mm.set_instance_transform(0, Transform3D(Basis().scaled(Vector3.ONE * s), Vector3.ZERO))
	_mm.set_instance_custom_data(0, Color(0, (3.0 + species) / 8.0, 0, 0))
	_mm.custom_aabb = AABB(Vector3(-1.5, -0.5, -1.5), Vector3(3, 2, 3))
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = _mm
	mi.material_override = _mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	add_child(mi)


# --- where they live ----------------------------------------------------------------------

## (host, at the start of a battle) Two or three dogs and cats round each
## village and town. Laid down off the battle's seed with numbers of their own,
## and on eids of their own, so nothing else in the battle changes for them.
static func populate(w: World) -> void:
	if OS.has_environment("FL_NO_PETS") or w.rules == null:
		return
	var r := RandomNumberGenerator.new()
	r.seed = int(w.settings.get("seed", 1)) * 7349 + 101
	var keep := w.next_eid
	var n := 0
	for tn: Variant in w.rules.town_list:
		if not is_instance_valid(tn) or tn.gone:
			continue
		var c: Vector3 = tn.zone_c if tn.zone_c != Vector3.INF else tn.position
		var count := 2 + (1 if tn.variant >= 1 else 0) + (1 if r.randf() < 0.3 else 0)
		for i in count:
			var p := c + Vector3(r.randf_range(-18.0, 18.0), 0, r.randf_range(-18.0, 18.0))
			if w.nav:
				p = w.nav.nearest_walkable(p)
			p.y = w.ground_y(p)
			w.next_eid = EID0 + n
			w.spawn("pet", {"species": DOG if r.randf() < 0.55 else CAT, "pos": p, "home": p})
			n += 1
	w.next_eid = keep
	w.stat("pets")
