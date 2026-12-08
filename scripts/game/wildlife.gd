class_name Wildlife
extends Node3D
## (view) The life that carries on round a battle. Small birds feed in the
## fields and burst up and away from men, vehicles and gunfire; crows and
## buzzards turn in the sky, gulls along the coast; bats flit about at night.
## Rats run along the walls in town and hares sit out in the open; deer graze
## at the edge of the woods, a coyote goes by, and deep in the forest, once in a
## while, there's a bear. Fish swim in
## the rivers and ponds and now and then jump, ducks paddle on fresh water and
## dolphins roll through the swell out at sea; crabs scuttle sideways about
## the beach and make for the water when anyone comes near.
##
## None of it is simulated on the server or sent to anyone: each player's game
## makes up its own, round its own camera, and it never touches the battle's
## random numbers. Only the camera's surroundings are alive; whatever falls
## behind is moved on ahead, out of sight, so it costs the same however big
## the map is. Every kind is one MultiMesh, written in one go each frame, and
## wings, tails and flukes are moved by the shaders. Animals take fright only
## at what the player can see, so a hidden enemy flushes no birds, on the
## host's screen or on a client's. They can be killed - a round through a
## flock, a shell among them - and fall and lie where they fell, but only
## for the eye: the round flies on as it would have. Settings > Graphics >
## Wildlife sets how much there is, or turns it off.

## The meshes, one MultiMesh each, and how many each can draw.
enum {SONG, BIG, DUCK, RAT, HARE, FISH, DOLPHIN, CRAB, DEER, COYOTE, BEAR}
const CAPS := [160, 16, 24, 32, 12, 112, 16, 40, 16, 8, 6]  # (the living and the dead)

## The bird shader's palette rows (and the small birds' kinds).
enum {SPARROW, STARLING, CROW, GULL, BUZZARD, BAT, DRAKE, HEN, PIGEON, SANDERLING}
## The critter shader's palette rows.
enum {C_RAT, C_HARE, C_FISH, C_DOLPHIN, C_SEAFISH, C_CRAB}
## Parts of a body (the palette's columns): a bird's back, belly, wing, wing
## tip and tail, head, bill and feet; a critter's back, belly, fins and tail,
## dark (eyes, ear tips), pink (nose, ears, a rat's tail), white.
enum {P_BACK, P_BELLY, P_WING, P_TIP, P_HEAD, P_BILL}

## How much life the camera's surroundings hold, at Some and at Plenty.
const FLOCKS := [3, 6]
const FLOCK_SIZE := [7, 11]
const SOARERS := [2, 5]
const BATS := [4, 9]
const RATS := [4, 9]
const HARES := [2, 4]
const SCHOOLS := [3, 6]
const PODS := [1, 2]
const DUCKS := [1, 2]
const CRABS := [10, 22]

## How near (m) a man or a vehicle the player can see comes before each takes
## fright: small birds, ducks, rats, hares.
const SHY_BIRD := Vector2(13.0, 32.0)
const SHY_DUCK := Vector2(16.0, 34.0)
const SHY_RAT := Vector2(4.5, 12.0)
const SHY_HARE := Vector2(22.0, 45.0)
const SHY_CRAB := Vector2(6.0, 16.0)

## How big each soaring bird (and bat) is against its mesh.
const SOAR_SIZE := [1.0, 1.0, 1.0, 1.15, 1.35, 1.25]

## How close a round has to pass to hit one (m, at its own size): a small
## bird, a crow, a duck, a rat, a hare, a fish, a dolphin - a mesh each - and
## (three along the body) a deer, a coyote, a bear.
const HIT_R := [0.1, 0.3, 0.22, 0.1, 0.18, 0.14, 0.4, 0.1, 0.22, 0.14, 0.32]
## How high above its origin each lies when it's down on its side (m, at its
## own size), and how it lies: on its side, or (fish, dolphins) belly up.
const REST_Y := [0.03, 0.07, 0.02, 0.05, 0.1, -0.02, -0.12, 0.03, 0.17, 0.11, 0.3]
const REST_ROLL := [PI * 0.5, PI * 0.5, PI * 0.5, PI * 0.5, PI * 0.5, PI, PI * 0.6, PI, PI * 0.5, PI * 0.5, PI * 0.5]
## How many dead lie about at most (the oldest out of sight go first), and for how long.
const DEAD_MAX := 30
const DEAD_LIFE := 150.0
## Feathers knocked out of a bird hit, by its palette row.
const FEATHER := [Color(0.5, 0.38, 0.26), Color(0.12, 0.12, 0.12), Color(0.08, 0.08, 0.09), Color(0.92, 0.93, 0.94),
	Color(0.42, 0.3, 0.2), Color(0.0, 0.0, 0.0, 0.0), Color(0.55, 0.52, 0.46), Color(0.5, 0.4, 0.28), Color(0.6, 0.62, 0.66), Color(0.8, 0.8, 0.78)]

## Beyond this far from the camera each is too small to make out, so isn't drawn.
const SEE_SMALL := 150.0  # small birds
const SEE_RAT := 90.0
const SEE_FISH := 110.0
const SEE_CRAB := 70.0

## Herds of deer about at once, at Some and at Plenty (and a coyote or two, and a bear).
const DEER_HERDS := [1, 2]
## Deer, coyote, bear: how near (m) a man, or a vehicle, the player can see
## comes before they're off (half as far again, and they stop and stare).
const SHY_BEAST := [Vector2(50.0, 110.0), Vector2(40.0, 90.0), Vector2(35.0, 80.0)]
## How often each turns up when it gets the chance (they're seldom seen), and
## how long (s) until the next chance.
const BEAST_ODDS := [0.5, 0.3, 0.15]
const BEAST_WAIT := [Vector2(10.0, 25.0), Vector2(25.0, 60.0), Vector2(90.0, 240.0)]
## How far a stride carries each (m, one cycle of the legs) walking, trotting
## and galloping; the fastest it walks and trots (m/s); how fast it runs off.
const STRIDE := [Vector3(1.4, 2.0, 4.2), Vector3(0.9, 1.5, 3.0), Vector3(1.3, 1.8, 3.2)]
const GAIT_TOP := [Vector2(1.6, 4.5), Vector2(1.3, 5.5), Vector2(1.9, 3.5)]
const RUN := [Vector2(10.0, 13.0), Vector2(8.0, 10.5), Vector2(7.0, 9.0)]
## How high each one's back is (m, at its own size: where a round finds it).
const BACK_Y := [0.8, 0.49, 0.6]
## How far a bear rears back to stand on its hind legs (rad; the shader's RISE too).
const RISE := 1.2
const BEAST_NAME := ["deer", "coyote", "bear"]
## Each kind is drawn at three levels of detail: in full near the camera (eyes,
## toes, fins, antler points; the grain of fur and feathers, a fish's or a
## drake's markings), then coarser and without the small parts and the grain,
## then coarsest of all in plain colours. A level holds out to so many times the
## animal's length (m, below) - its size on the screen, so a sparrow goes plain
## a few metres off and a deer a hundred - times Batch.reach (the Detail
## distance setting).
const LEVELS := 3
const LOD_LEN := [0.15, 0.46, 0.52, 0.28, 0.5, 0.4, 2.2, 0.3, 1.8, 1.1, 1.6]
const LOD_NEAR := 50.0
const LOD_MID := 160.0
## (while the meshes are built: the level being built, 0 the finest)
static var _lod := 0
## They're big: made out from further off.
const SEE_BEAST := 220.0
## The points round a place that are looked at for trees.
const WOOD_RING := [Vector2(10, 0), Vector2(7, 7), Vector2(0, 10), Vector2(-7, 7), Vector2(-10, 0), Vector2(-7, -7), Vector2(0, -10), Vector2(7, -7)]

var world: World
var level := -1
var rng := RandomNumberGenerator.new()
var t := 0.0
var _frame := 0
var focus := Vector3.ZERO  # what the camera looks at
var reach := 120.0  # how far round it there's life
var cam_pos := Vector3.ZERO
var _cam: Camera3D
var _planes: Array[Plane] = []  # the camera's view (this frame)
var _b: Array = []  # Batch per mesh
var _flocks: Array = []
var _ducks: Array = []
var _soarers: Array = []
var _bats: Array = []
var _runners: Array = []
var _crabs: Array = []
var _schools: Array = []
var _pods: Array = []
var _herds: Array = []
var _threats := PackedVector3Array()  # men and vehicles round the camera the player can see (and fires)
var _big := PackedByteArray()  # 1: a vehicle or a fire (heard and seen from further off), 2: an aircraft
var _fires: Array = []  # [where, until]: grass fires burning
var _dead: Array = []  # Carcass
var _scan_t := 0.0
var _scanned := false  # (this frame)
var _plan_t := 0.0
var _spawns := 0  # this frame's: a few a frame, so a jump across the map doesn't hitch
var _first := true  # nothing placed yet: the first lot may appear in view
var _call_t := 2.0  # until the next call or song may be heard
var _dbg_us := 0
var _dbg_n := 0
var _dbg_t := 0.0
var _dbg_fright := {}  # (FL_DEBUG_WILDLIFE) what took fright at what, since the last report
var _dbg := OS.has_environment("FL_DEBUG_WILDLIFE")


func _ready() -> void:
	rng.seed = int(world.settings.get("seed", 1)) * 31 + 7
	# every kind built three times over, finest first (see Batch), each level
	# with materials of its own that skip the detail it can't show
	var shaders := [_shader(BIRD_SHADER), _shader(CRITTER_SHADER), _shader(BEAST_SHADER)]
	var by_level: Array = []
	var mats: Array = []
	for lv in LEVELS:
		_lod = lv
		by_level.append([
			_bird_mesh(0.15, 0.03, 0.24, 0.06, 0.021, 0.014, Vector2(0.0, 0.012), 0.05, 0.0, 0.02),
			_bird_mesh(0.46, 0.075, 1.0, 0.22, 0.055, 0.06, Vector2(0.0, 0.025), 0.13, 0.0, 0.045),
			_bird_mesh(0.52, 0.1, 0.86, 0.16, 0.05, 0.055, Vector2(0.03, 0.12), 0.06, 0.085),
			_rat_mesh(), _hare_mesh(), _fish_mesh(), _dolphin_mesh(), _crab_mesh(), _deer_mesh(), _coyote_mesh(), _bear_mesh()])
		var m: Array = []
		for sh in shaders:
			var mat := ShaderMaterial.new()
			mat.shader = sh
			mat.set_shader_parameter("detail", LEVELS - 1 - lv)
			m.append(mat)
		mats.append(m)
	_lod = 0
	for k in CAPS.size():
		var ms: Array = []
		var mt: Array = []
		for lv in LEVELS:
			ms.append(by_level[lv][k])
			mt.append(mats[lv][0 if k <= DUCK else (1 if k <= CRAB else 2)])
		var b := Batch.new(ms, mt, CAPS[k], LOD_LEN[k])
		for mi in b.mi:
			add_child(mi)
		_b.append(b)
	apply_settings()


func _shader(code: String) -> Shader:
	var sh := Shader.new()
	sh.code = code
	return sh


func apply_settings() -> void:
	# soaring birds' shadows sweep over the ground (the rest are too small to bother)
	if not _b.is_empty():
		for mi in (_b[BIG] as Batch).mi:
			(mi as MultiMeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if int(Settings.get_v("shadows")) > 0 \
				else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# (how far off each level of detail holds: Settings > Graphics > Detail distance)
	Batch.reach = [0.6, 1.0, 1.5][clampi(int(Settings.get_v("lod")), 0, 2)]
	var lv := clampi(int(Settings.get_v("wildlife")), 0, 2)
	if lv == level:
		return
	level = lv
	visible = level > 0
	_flocks.clear()
	_ducks.clear()
	_soarers.clear()
	_bats.clear()
	_runners.clear()
	_crabs.clear()
	_schools.clear()
	_pods.clear()
	_herds.clear()
	_dead.clear()
	_fires.clear()
	for b in _b:
		(b as Batch).clear()
	_first = true
	if level == 0:
		return
	var li := level - 1
	for i in FLOCKS[li]:
		_flocks.append(Flock.new(false))
	for i in DUCKS[li]:
		_ducks.append(Flock.new(true))
	for i in SOARERS[li]:
		_soarers.append(Soarer.new())
	for i in BATS[li]:
		var s := Soarer.new()
		s.kind = BAT
		_bats.append(s)
	for i in int(RATS[li] * 1.5):  # (more come out at night)
		_runners.append(Runner.new(false))
	for i in HARES[li]:
		_runners.append(Runner.new(true))
	for i in CRABS[li]:
		_crabs.append(Crab.new())
	for i in SCHOOLS[li]:
		_schools.append(School.new())
	for i in PODS[li]:
		_pods.append(Pod.new())
	for i in DEER_HERDS[li]:
		_herds.append(Herd.new(DEER))
	_herds.append(Herd.new(COYOTE))
	_herds.append(Herd.new(BEAR))
	_plan_t = 0.0


func _process(dt: float) -> void:
	if level <= 0 or world.cam == null or world.building:
		return
	var t0 := Time.get_ticks_usec()
	_tick(dt)
	world.vp("wildlife", t0)
	if _dbg:
		_debug_report(t0, dt)
	# FL_WILDLIFE_FOLLOW=dolphins (birds, waders, ducks, soarer, bat, rat, hare, fish, crab, deer, coyote, bear, dead): the camera keeps on one (for a look at it)
	if OS.has_environment("FL_WILDLIFE_FOLLOW"):
		var q := _one_of(OS.get_environment("FL_WILDLIFE_FOLLOW"))
		if q.x != INF:
			# (at its own height: a flock in the air, a soaring bird, framed against the sky)
			world.cam.focus(world.cam.focus_pos.lerp(q, minf(1.0, dt * 3.0)))


## (FL_DEBUG_WILDLIFE) Every five seconds: what it costs, how many of each are
## drawn, what took fright at what, and where one of each is.
func _debug_report(t0: int, dt: float) -> void:
	_dbg_us += Time.get_ticks_usec() - t0
	_dbg_n += 1
	_dbg_t += dt
	if _dbg_t < 5.0:
		return
	var drawn: Array = []
	for b in _b:
		drawn.append((b as Batch).drawn())
	print("WILDLIFE %.3f ms/frame  drawn %s (song big duck rat hare fish dolphin crab deer coyote bear)  reach %d  fright %s" % [_dbg_us / 1000.0 / maxf(1.0, _dbg_n), str(drawn), int(reach), str(_dbg_fright)])
	_dbg_fright.clear()
	var at := ""
	for k in ["birds", "waders", "ducks", "soarer", "bat", "rat", "hare", "fish", "dolphins", "crab", "deer", "coyote", "bear"]:
		var q := _one_of(k)
		if q.x != INF:
			at += "  %s %d,%d" % [k, int(q.x), int(q.z)]
	var down := 0
	var up := 0
	for f in _flocks:
		if f.on:
			if f.air:
				up += 1
			else:
				down += 1
	print("WILDLIFE at" + at + "  (flocks down %d, up %d)" % [down, up])
	for f: Flock in _flocks:
		if f.on and f.shore and not f.air:
			# (sanderlings: how far each stands up the sand from the water's edge just now, m)
			var from_edge := ""
			for i in f.n:
				from_edge += " %.1f" % (_swash_edge(f.p[i].z) - f.p[i].x)
			print("WILDLIFE waders %d at %d,%d from the water's edge:%s" % [f.n, int(f.c.x), int(f.c.z), from_edge])
	if t < 6.0:  # (the first report: where the water is, to look at the fish and ducks)
		var wat := ""
		for r in world.water.rivers:
			var pts: PackedVector3Array = r.pts
			wat += "  river %d,%d" % [int(pts[pts.size() / 2].x), int(pts[pts.size() / 2].z)]
		for pd in world.water.ponds:
			wat += "  pond %d,%d" % [int(pd.c.x), int(pd.c.z)]
		print("WILDLIFE water" + wat)
	_dbg_us = 0
	_dbg_n = 0
	_dbg_t = 0.0


## (debugging) Where the first of a kind is (a flock down on the ground
## first); INF if there's none about.
func _one_of(kind: String) -> Vector3:
	if kind == "dead":
		return (_dead[0] as Carcass).p if not _dead.is_empty() else Vector3.INF
	var groups: Array = {"birds": _flocks, "ducks": _ducks, "soarer": _soarers, "bat": _bats, "rat": _runners, "hare": _runners,
		"fish": _schools, "dolphins": _pods, "crab": _crabs, "deer": _herds, "coyote": _herds, "bear": _herds}.get(kind, [])
	var flying := Vector3.INF
	if kind == "waders":
		for f: Flock in _flocks:
			if f.on and f.shore:
				return f.c
	for e in groups:
		if not e.on or (e is Runner and e.hare != (kind == "hare")) or (e is Herd and BEAST_NAME[e.kind - DEER] != kind):
			continue
		if e is Herd:
			return e.c
		if e is Runner or e is Soarer or e is Crab:
			return e.p
		if e is Flock and e.air:
			if flying.x == INF:
				flying = e.c
			continue
		return e.c
	return flying


func _tick(dt: float) -> void:
	t += dt
	_frame += 1
	_cam = world.cam.cam
	cam_pos = _cam.global_position
	Batch.eye = cam_pos
	_planes = _cam.get_frustum()
	focus = world.cam.focus_pos
	reach = clampf(50.0 + world.cam.dist * 1.2, 80.0, 240.0)
	_spawns = 0
	_call_t -= dt
	_plan_t -= dt
	if _plan_t <= 0.0:
		_plan_t = 2.0
		_plan()
	_scan_t -= dt
	_scanned = _scan_t <= 0.0
	if _scanned:
		_scan_t = 0.3
		_scan()
	for f in _flocks:
		_flock(f, dt)
	for f in _ducks:
		_flock(f, dt)
	for s in _soarers:
		_soar(s, dt)
	for s in _bats:
		_soar(s, dt)
	for r in _runners:
		_run(r, dt)
	for c in _crabs:
		_crab(c, dt)
	for s in _schools:
		_swim(s, dt)
	for p in _pods:
		_pod(p, dt)
	for h in _herds:
		_herd(h, dt)
	_carcasses(dt)
	if _first:
		# every kind drawn once, out of sight under the ground, so its shaders compile
		# while the battle is still being revealed: a browser compiles a shader the
		# first time it's drawn, which would otherwise be a hitch at the first rat
		for b in _b:
			for lv in LEVELS:
				(b as Batch).put_at(lv, focus + Vector3(0.0, -30.0, 0.0), Basis(), 1.0, Color(0.5, 0.0, 0.0, 0.0))
	for b in _b:
		(b as Batch).flush()
	_first = false


## What's about at this time of day and in this weather: no small birds or
## soaring ones at night (bats instead, and more rats), fewer in the rain or snow.
func _plan() -> void:
	var mood: String = world.atmo.mood if world.atmo else "day"
	var night := Atmosphere.is_night(mood)
	var rain := Atmosphere.is_rain(mood) or mood == "snow"
	var li := level - 1
	var all: int = FLOCKS[li]
	var nf: int = 0 if night else (ceili(all * 0.5) if rain else all)
	for i in _flocks.size():
		_flocks[i].want = i < nf
	for i in _ducks.size():
		_ducks[i].want = not night or i == 0
	for i in _soarers.size():
		_soarers[i].want = not night and not (rain and i > 0)
	for i in _bats.size():
		_bats[i].want = night
	var rats := 0
	for r in _runners:
		if r.hare:
			r.want = not rain
		else:
			r.want = rats < int(RATS[li] * (1.5 if night else 1.0))
			rats += 1
	for c in _crabs:
		c.want = true
	for s in _schools:
		s.want = true
	for p in _pods:
		p.want = true
	for h in _herds:
		h.want = not (h.kind == BEAR and mood == "snow")  # (a bear sleeps the winter through)


## The men and vehicles round the camera that the player can see.
func _scan() -> void:
	_threats.clear()
	_big.clear()
	var r := reach + 60.0
	var r2 := r * r
	for s in world.soldiers:
		if s.gone or s.life == Soldier.Life.DEAD or s.life == Soldier.Life.HIDDEN:
			continue
		if _d2(s.position, focus) < r2 and s.seen_by_local():
			_threats.append(s.position)
			_big.append(0)
	for v in world.vehicles:
		if v.gone:
			continue
		if _d2(v.position, focus) < r2 and v.seen_by_local():
			_threats.append(v.position)
			_big.append(2 if v.is_air() else 1)
	# a grass fire keeps everything off like a vehicle would
	for i in range(_fires.size() - 1, -1, -1):
		if t > float(_fires[i][1]):
			_fires.remove_at(i)
		elif _d2(_fires[i][0], focus) < r2:
			_threats.append(_fires[i][0])
			_big.append(1)


## The nearest man within `man` metres of p, or vehicle within `veh`; -1 if none.
func _threat(p: Vector3, man: float, veh: float) -> int:
	var best := -1
	var bd := INF
	for i in _threats.size():
		var r := veh if _big[i] >= 1 else man
		var d := _d2(p, _threats[i])
		if d < r * r and d < bd:
			bd = d
			best = i
	return best


## Gunfire, a shell, a rocket at p (Fx calls this): what's within r of it takes fright.
func startle(p: Vector3, r: float) -> void:
	if level <= 0 or _d2(p, focus) > (reach + r) * (reach + r):
		return
	var r2 := r * r
	for f in _flocks:
		if f.on and not f.air and _d2(f.c, p) < r2:
			_fright("birds", "fire")
			_take_off(f, p)
	for f in _ducks:
		if f.on and not f.air and _d2(f.c, p) < r2:
			_fright("ducks", "fire")
			_take_off(f, p)
	for s in _soarers:
		if s.on and s.scared <= 0.0 and _d2(s.p, p) < r2 * 0.6:
			_fright("soarer", "fire")
			_scare(s, p)
	for s in _bats:
		if s.on and s.scared <= 0.0 and _d2(s.p, p) < r2 * 0.6:
			_scare(s, p)
	for ru in _runners:
		if ru.on and ru.state != Runner.FLEE and _d2(ru.p, p) < r2 * (0.5 if ru.hare else 0.3):
			_fright("hare" if ru.hare else "rat", "fire")
			_flee(ru, p)
	for cr: Crab in _crabs:
		if cr.on and cr.state != Crab.FLEE and _d2(cr.p, p) < r2 * 0.3:
			_fright("crab", "fire")
			_crab_flee(cr)
	for sc in _schools:
		if sc.on and _d2(sc.c, p) < r2 * 0.2:
			_dart(sc, p)
	for pd in _pods:
		if pd.on and _d2(pd.c, p) < r2 * 0.5:
			pd.aim = _yaw_away(pd.c, p)  # (turning away, not snapping round)
			pd.hurry = 8.0
	# (big game hears a shot from further off than a hare does)
	for h in _herds:
		if h.on and h.mode != Herd.FLEE and _d2(h.c, p) < r2 * 2.0:
			_fright(BEAST_NAME[h.kind - DEER], "fire")
			_bolt(h, p)


# --- small birds and ducks ---------------------------------------------------------------------

## A flock of small birds (or a few ducks): down feeding (afloat), or in the
## air on the way somewhere. Each bird has its own place in the flock; taking
## off and coming down, each goes from where it was to where it's going, a
## moment apart from the next.
class Flock:
	var duck := false
	var kind := SPARROW  # SPARROW, STARLING, PIGEON, SANDERLING (ducks: DRAKE)
	var shore := false  # sanderlings: they keep to a beach, at the water's edge
	var along := 1.0  # (which way along it they're working)
	var on := false
	var want := false
	var wait := 0.0  # until it next looks for somewhere to appear
	var air := false
	var leaving := false  # flying off for good: gone once out of the camera's surroundings
	var n := 0
	var sz := 1.0
	var c := Vector3.ZERO  # where it feeds, or where it is in the air
	var gy := 0.0  # the ground (the water) where it feeds
	var hd := 0.0  # heading in the air
	var vy := 0.0
	var turn := 0.0  # how hard it's turning (banks the birds)
	var goal := Vector3.ZERO  # where it means to come down
	var cruise := 8.0
	var speed := 10.0
	var stay := 0.0  # on the ground: until it moves on of its own accord
	var alarm := 0.0  # another flock went up near it: going up too in this long
	var alarm_from := Vector3.ZERO
	var mix := 1.0  # 0 -> 1: from where each was to where it's going
	var song := 3.0
	var p := PackedVector3Array()  # each bird (on the ground: its spot; in the air: where it's drawn)
	var was := PackedVector3Array()  # where each was as the flock took off, or began to come down
	var slot := PackedVector3Array()  # each one's place in the flock in the air
	var yaw := PackedFloat32Array()  # each one's heading on the ground
	var act := PackedFloat32Array()  # until each next hops or pecks (dabbles)
	var hop := PackedFloat32Array()  # how far through its hop or peck, 1: done
	var peck := PackedByteArray()  # 1: the hop is a peck
	var ph := PackedFloat32Array()  # wing beat
	var lag := PackedFloat32Array()  # each one's moment's delay
	var sp := PackedFloat32Array()  # palette row (as the shader takes it)
	var v := PackedVector3Array()  # each one's own velocity in the air
	var dst := PackedVector3Array()  # on the ground: where a short flight to the front of the flock ends
	var bh := PackedFloat32Array()  # each one's heading in the air last frame (how hard it's turning)
	var bank := PackedFloat32Array()  # how far each is banked over
	var fdir := 0.0  # on the ground: the way the flock works across the field as it feeds
	var k := 0.0  # its own offset in time

	func _init(is_duck: bool) -> void:
		duck = is_duck

	## One of them gone (killed).
	func remove(i: int) -> void:
		p.remove_at(i)
		was.remove_at(i)
		slot.remove_at(i)
		yaw.remove_at(i)
		act.remove_at(i)
		hop.remove_at(i)
		ph.remove_at(i)
		lag.remove_at(i)
		peck.remove_at(i)
		sp.remove_at(i)
		v.remove_at(i)
		dst.remove_at(i)
		bh.remove_at(i)
		bank.remove_at(i)
		n -= 1
		if n <= 0:
			on = false

	func resize(k: int) -> void:
		n = k
		p.resize(k)
		was.resize(k)
		slot.resize(k)
		yaw.resize(k)
		act.resize(k)
		hop.resize(k)
		ph.resize(k)
		lag.resize(k)
		peck.resize(k)
		sp.resize(k)
		v.resize(k)
		dst.resize(k)
		bh.resize(k)
		bank.resize(k)


func _flock(f: Flock, dt: float) -> void:
	if not f.on:
		_appear(f, _spawn_flock, dt)
		return
	var far := _d2(f.c, focus) > reach * reach * 1.7
	if f.air:
		_fly(f, dt)
		if (f.leaving or not f.want) and far:
			f.on = false
		return
	if far and _unseen(f.c, SEE_SMALL):
		f.on = false  # out of the camera's surroundings: off somewhere else (unseen, it just goes)
		return
	if not f.want or far:
		f.leaving = not f.want
		_take_off(f, f.c + Vector3(rng.randf_range(-1, 1), 0, rng.randf_range(-1, 1)), false)
		return
	_feed(f, dt)


## On the ground (or the water): hopping about and pecking (paddling, dabbling).
func _feed(f: Flock, dt: float) -> void:
	f.stay -= dt
	if f.mix >= 1.0 and f.stay <= 0.0:
		# moving on to another patch
		_take_off(f, f.c + Vector3(rng.randf_range(-1, 1), 0, rng.randf_range(-1, 1)), false)
		return
	if f.alarm > 0.0:
		# the flock next to it went up: so does this one, a moment after
		f.alarm -= dt
		if f.alarm <= 0.0:
			_fright("ducks" if f.duck else "birds", "others")
			_take_off(f, f.alarm_from)
			return
	if _scanned:
		var shy: Vector2 = SHY_DUCK if f.duck else SHY_BIRD
		var ti := _threat(f.c, shy.x + 3.0, shy.y)
		if ti >= 0:
			_fright("ducks" if f.duck else "birds", "near")
			_take_off(f, _threats[ti])
			return
	var landed := f.mix >= 1.0
	f.mix = minf(1.0, f.mix + dt / 0.9)
	if f.duck:
		f.gy = _surf(f.c)
	var vis := _seen(f.c, 6.0, SEE_SMALL)
	if landed and f.shore:
		# sanderlings work along the beach at the swash's edge, down the sand
		# after each wave as it draws back and up again ahead of the next
		f.c.z += f.along * 0.4 * dt
		if _scanned:
			f.c.x = _swash_edge(f.c.z) - 0.6
			var on := f.c.z + f.along * 5.0
			if not _crab_sand(Vector3(world.water.coast_x(on) - 1.5, 0.0, on)):
				f.along = -f.along
	elif vis and landed and not f.duck:
		# a feeding flock works its way slowly across the field, all one way
		# (starlings steadily, pigeons less so, sparrows hardly at all), and turns
		# when the good ground runs out
		var fw := Vector3(-sin(f.fdir), 0.0, -cos(f.fdir))
		f.c += fw * (0.22 if f.kind == STARLING else (0.12 if f.kind == PIGEON else 0.05)) * dt
		if _scanned and not _feeding(f.c + fw * 3.0):
			f.fdir += (1.0 if rng.randf() < 0.5 else -1.0) * rng.randf_range(1.6, 2.6)
	var b: Batch = _b[DUCK if f.duck else SONG]
	for i in f.n:
		if not vis:
			continue  # (off the screen they keep still: nobody sees where each one is)
		if landed:
			if f.duck:
				_paddle(f, i, dt)
			elif f.shore:
				_scurry(f, i, dt)
			else:
				_hop(f, i, dt)
		var q := f.p[i]
		q.y = f.gy if f.duck else _gy(q)
		# (a bird stood on the ground carries its head up, the tail down behind)
		var stand := 0.0 if f.duck else 0.2
		var pitch := stand
		var h := f.hop[i]
		var wing := 0.5
		var fold := 1.0
		if h < 1.0:
			match f.peck[i]:
				1:
					pitch = stand - sin(PI * h) * (1.4 if f.duck else 0.9)
				2:
					# a short flight over the others, wings going
					q.y += sin(PI * h) * 0.45 * sqrt(f.sz)
					f.ph[i] += dt * TAU * 11.0
					wing = 0.5 + 0.5 * sin(f.ph[i])
					fold = 0.0
					pitch = 0.25 * cos(PI * h)
				3:
					pitch = stand + sin(PI * h) * 0.3  # head up, looking round
				_:
					# (a hop; a sanderling runs, its legs a blur under it)
					q.y += absf(sin(t * 26.0 + i * 1.7)) * 0.01 if f.shore else sin(PI * h) * 0.05
		if f.duck:
			q.y += 0.012 * sin(t * 2.1 + i)
		if landed:
			b.put(q, Basis.from_euler(Vector3(pitch, f.yaw[i], 0.0)), f.sz, Color(wing, f.sp[i], fold, 0.0))
		else:
			# coming down: from where it was in the air to its spot, wings beating, then folded
			var k := smoothstep(0.0, 1.0, clampf((f.mix - f.lag[i]) / (1.0 - f.lag[i]), 0.0, 1.0))
			f.ph[i] += dt * TAU * 9.0
			# the last moment before touching down it flares: nose up, wings spread
			# and held high to brake, then folded once it's down
			var flare := smoothstep(0.55, 0.85, k) * (1.0 - smoothstep(0.92, 1.0, k))
			wing = lerpf(0.5 + 0.5 * sin(f.ph[i]) * (1.0 - k), 0.9, flare)
			b.put(f.was[i].lerp(q, k), Basis.from_euler(Vector3((1.0 - k) * 0.5 + flare * 0.55, f.yaw[i], 0.0)), f.sz,
				Color(wing, f.sp[i], smoothstep(0.85, 1.0, k), 0.0))
	# a song now and then, from a flock feeding near the camera
	f.song -= dt
	if f.song <= 0.0:
		f.song = rng.randf_range(4.0, 11.0)
		if not f.duck and not f.shore and landed and cam_pos.distance_to(f.c) < 75.0:
			var song := "coo" if f.kind == PIGEON else ("birdsong" if rng.randf() < 0.5 else "birdsong2")
			_call(song, f.p[rng.randi() % f.n], -9.0, rng.randf_range(0.92, 1.12))


## A small bird on the ground: now and then a hop (mostly the way the flock is
## working, back towards the others if it's strayed), a peck at something, or
## a look round. A starling or a pigeon that has fallen behind flies over the
## rest to the front, so the flock rolls across the field.
func _hop(f: Flock, i: int, dt: float) -> void:
	if f.hop[i] < 1.0:
		var pk := f.peck[i]
		f.hop[i] = minf(1.0, f.hop[i] + dt / (0.18 if pk == 0 else (0.35 if pk == 1 else (0.6 if pk == 2 else 0.9))))
		if pk == 0:
			var y := f.yaw[i]
			f.p[i] += Vector3(-sin(y), 0.0, -cos(y)) * (0.8 if f.kind == PIGEON else 1.1) * dt
		elif pk == 2:
			f.p[i] = f.was[i].lerp(f.dst[i], smoothstep(0.0, 1.0, f.hop[i]))
		return
	f.act[i] -= dt
	if f.act[i] > 0.0:
		return
	f.act[i] = rng.randf_range(0.3, 1.8)
	f.hop[i] = 0.0
	var fw := Vector3(-sin(f.fdir), 0.0, -cos(f.fdir))
	var to := f.c - f.p[i]
	var ahead := -to.dot(fw)
	var roll := rng.randf()
	if f.kind != SPARROW and ahead < -2.2 and roll < 0.5:
		# left at the back: over the others to the front
		f.peck[i] = 2
		f.was[i] = f.p[i]
		var side := Vector3(-fw.z, 0.0, fw.x)
		f.dst[i] = f.c + fw * rng.randf_range(1.2, 2.6) * sqrt(f.sz) + side * rng.randf_range(-1.8, 1.8) * sqrt(f.sz)
		if not _feeding(f.dst[i]):
			f.peck[i] = 1  # (nowhere to come down there: a peck instead)
			return
		var go := f.dst[i] - f.p[i]
		f.yaw[i] = atan2(-go.x, -go.z)
	elif roll < 0.12:
		f.peck[i] = 3  # (a look round for danger)
	elif roll < 0.6:
		f.peck[i] = 0
		if Vector2(to.x, to.z).length() > 2.8 * sqrt(f.sz):
			f.yaw[i] = atan2(-to.x, -to.z) + rng.randf_range(-0.5, 0.5)
		elif f.kind != SPARROW and rng.randf() < 0.6:
			f.yaw[i] = f.fdir + rng.randf_range(-0.8, 0.8)
		else:
			f.yaw[i] = lerp_angle(f.yaw[i] + rng.randf_range(-1.3, 1.3), _upwind(), 0.3)
	else:
		f.peck[i] = 1


## A sanderling at the water's edge: it never hops. It runs, stops dead,
## stabs at the wet sand, runs again - down the beach after the backwash to
## what it has uncovered, and up again just ahead of the next wave, which
## never quite wets its feet.
func _scurry(f: Flock, i: int, dt: float) -> void:
	var here := f.p[i]
	if f.hop[i] < 1.0:
		if f.peck[i] != 0:
			f.hop[i] = minf(1.0, f.hop[i] + dt / (0.22 if f.peck[i] == 1 else 0.6))
		else:
			var to := f.dst[i] - here
			to.y = 0.0
			var step := f.lag[i] * dt
			var far := to.length()
			if far <= step:
				f.p[i] = f.dst[i]
				f.hop[i] = 1.0
			else:
				f.p[i] = here + to * (step / far)
				f.yaw[i] = atan2(-to.x, -to.z)
			return
	if _awash(here, 0.0) and (f.peck[i] != 0 or f.hop[i] >= 1.0):
		# the wave's on it: up the beach (the sea's to the east), smartly
		_run_to(f, i, here + Vector3(-rng.randf_range(0.7, 1.6), 0.0, rng.randf_range(-0.6, 0.6)), 3.6)
		return
	if f.hop[i] < 1.0:
		return
	f.act[i] -= dt
	if f.act[i] > 0.0:
		return
	f.act[i] = rng.randf_range(0.1, 0.6)
	var roll := rng.randf()
	# (left behind by the backwash, or by the rest of them: after it at once)
	var behind := _swash_edge(here.z) - here.x > 1.6
	var strayed := absf(here.z - f.c.z) > 3.5 * sqrt(f.sz)
	if behind or strayed or roll < 0.4:
		var z := here.z + rng.randf_range(-1.5, 1.5)
		if strayed or (roll < 0.15 and not behind):
			z = f.c.z + rng.randf_range(-3.0, 3.0) * sqrt(f.sz)
		_run_to(f, i, Vector3(_swash_edge(z) - rng.randf_range(0.3, 1.1), 0.0, z), rng.randf_range(2.0, 3.0))
	else:
		f.hop[i] = 0.0
		f.peck[i] = 1 if roll < 0.92 else 3


func _run_to(f: Flock, i: int, q: Vector3, speed: float) -> void:
	if not _in_map(q) or _solid(q) or world.water.on_deck(q):
		return
	f.dst[i] = q
	f.lag[i] = speed  # (on the ground a sanderling's `lag` is how fast it's running)
	f.peck[i] = 0
	f.hop[i] = 0.5


## The water is over the sand at p just now (or within `near` m of its top):
## the sea itself, or the swash's film.
func _awash(p: Vector3, near := 0.005) -> bool:
	var wv := _wv()
	return WaterMap.LEVEL + (wv.swash_at(p) if wv != null else 0.0) > _gy(p) - near


## Where along the beach at z the water's edge is just now (x): the sea's
## own, or as far up the sand as the last wave has run.
func _swash_edge(z: float) -> float:
	# (from out in the first of the water: between waves the sea draws back below its own line)
	var x: float = world.water.coast_x(z) + 3.0
	for k in 32:
		if not _awash(Vector3(x, 0.0, z)):
			break
		x -= 0.4
	return x


## A stretch of beach near `near` for sanderlings to come down on.
func _shore_spot(near: Vector3, spread: float) -> Vector3:
	if world.water.coast.is_empty():
		return Vector3.INF
	for k in 8:
		var z := near.z + rng.randf_range(-spread, spread)
		var q := Vector3(world.water.coast_x(z) - 1.5, 0.0, z)
		if _d2(q, focus) < pow(reach * 0.95, 2.0) and _crab_sand(q) and _threat(q, 30.0, 60.0) < 0:
			return q
	return Vector3.INF


## A duck afloat: paddling slowly about, keeping near the others and off the
## bank, and now and then upending to feed.
func _paddle(f: Flock, i: int, dt: float) -> void:
	var y := f.yaw[i]
	var fw := Vector3(-sin(y), 0.0, -cos(y))
	if f.hop[i] < 1.0:
		f.hop[i] = minf(1.0, f.hop[i] + dt / 2.6)  # (upended)
	else:
		f.p[i] += fw * 0.16 * dt
		f.yaw[i] += sin(t * 0.37 + i * 1.9) * 0.25 * dt
	f.act[i] -= dt
	if f.act[i] <= 0.0:
		f.act[i] = rng.randf_range(1.5, 5.0)
		var to := f.c - f.p[i]
		if not _fresh(f.p[i] + fw * 1.2) or Vector2(to.x, to.z).length() > 4.5:
			f.yaw[i] = atan2(-to.x, -to.z) + rng.randf_range(-0.4, 0.4)
		elif i > 0 and rng.randf() < 0.45:
			# ducks swim one after another: in behind the next one along
			var ly := f.yaw[i - 1]
			var go := f.p[i - 1] + Vector3(sin(ly), 0.0, cos(ly)) * 0.9 - f.p[i]
			if Vector2(go.x, go.z).length() > 0.4:
				f.yaw[i] = atan2(-go.x, -go.z)
		elif rng.randf() < 0.3:
			f.peck[i] = 1
			f.hop[i] = 0.0


func _fly(f: Flock, dt: float) -> void:
	var to := f.goal - f.c
	to.y = 0.0
	var dist := to.length()
	if not f.leaving and dist > reach * 1.6:
		f.leaving = true  # (the camera has gone elsewhere)
	if not f.leaving:
		var dh := wrapf(atan2(-to.x, -to.z) - f.hd, -PI, PI)
		# (a flock on its way wanders a little either side of the line, never straight)
		var wander := sin(t * 0.6 + f.k) * 0.5 * clampf((dist - 25.0) / 30.0, 0.0, 1.0)
		f.turn = clampf(dh * 1.6 + wander, -1.8, 1.8)
	else:
		f.turn = lerpf(f.turn, 0.0, dt)
	f.hd += f.turn * dt
	var alt := f.cruise if f.leaving or dist > 40.0 else lerpf(0.0, f.cruise, dist / 40.0)
	f.vy = clampf((f.gy + alt - f.c.y) * 1.3, -3.0, 4.0)
	var fs := f.speed if f.leaving or dist > 14.0 else lerpf(2.2, f.speed, dist / 14.0)
	f.c += Vector3(-sin(f.hd) * fs, f.vy, -cos(f.hd) * fs) * dt
	f.c.y = maxf(f.c.y, _gy(f.c) + 0.5)
	var k0 := f.mix
	f.mix = minf(1.0, f.mix + dt / 1.1)
	if not f.leaving and dist < 1.2 and f.c.y - f.gy < 0.7:
		_land(f)
		return
	# wing beats: sparrows bound (a burst of beats, then wings shut), starlings
	# and pigeons beat and glide, ducks beat steadily
	var rate := 13.0
	match f.kind:
		STARLING:
			rate = 11.0
		PIGEON:
			rate = 7.5
		DRAKE:
			rate = 6.5
	# (harder and faster climbing away, easier on the level, and on the way
	# down most of them just glide)
	rate *= TAU * dt * (1.25 if k0 < 1.0 else 1.0) * (1.0 + clampf(f.vy * 0.12, -0.3, 0.35))
	var sink := not f.duck and f.vy < -0.8
	var vis := _seen(f.c, 12.0, SEE_SMALL * 1.2)
	var hb := Basis(Vector3.UP, f.hd)
	var b: Batch = _b[DUCK if f.duck else SONG]
	var fv := Vector3(-sin(f.hd) * fs, f.vy, -cos(f.hd) * fs)  # the flock's own way and speed
	var idt := 1.0 / maxf(dt, 0.001)
	var near := cam_pos.distance_squared_to(f.c) < 70.0 * 70.0  # (further off, nobody sees them jostle)
	for i in f.n:
		if not vis:
			f.p[i] = f.c + hb * f.slot[i]  # (out of sight: just where it is)
			f.v[i] = fv
			f.bh[i] = f.hd
			continue
		f.ph[i] += rate
		var k := 1.0
		if k0 < 1.0:
			k = smoothstep(0.0, 1.0, clampf((k0 - f.lag[i]) / (1.0 - f.lag[i]), 0.0, 1.0))
		# wing beats: sparrows bound (a burst of beats, then wings shut, dipping
		# as they glide), starlings and pigeons beat and glide, ducks beat steadily
		var flap := sin(f.ph[i])
		var fold := 0.0
		var dip := 0.0
		if not f.duck:
			var cyc := fmod(f.ph[i] / TAU + f.lag[i] * 7.0, 6.0)
			if f.kind == SPARROW:
				var c4 := fmod(cyc, 4.0)
				dip = 0.35 * sin(c4 / 4.0 * TAU)
				if c4 > 3.0 and k >= 1.0:
					flap = 0.2
					fold = 0.85
			elif (cyc > 4.5 or (sink and cyc > 2.0)) and k >= 1.0:
				flap = 0.1  # gliding
		var q: Vector3
		if k < 1.0:
			# taking off: up from the ground into its place, each a moment after the last
			q = f.was[i].lerp(f.c + hb * f.slot[i], k) + Vector3(0.0, sin(PI * k) * 0.6, 0.0)
			f.v[i] = (q - f.p[i]) * idt if k > 0.0 else fv * 0.2
			f.p[i] = q
		else:
			q = _steer(f, i, hb, fv, dip, near, dt)
		var vel := f.v[i]
		var hz := Vector2(vel.x, vel.z).length()
		var yaw := atan2(-vel.x, -vel.z) if hz > 0.6 else f.hd
		# banked over by how hard it's turning, as a bird leans into a turn
		var yr := wrapf(yaw - f.bh[i], -PI, PI) * idt
		f.bh[i] = yaw
		f.bank[i] = lerpf(f.bank[i], clampf(yr * hz / 9.8, -1.1, 1.1), minf(1.0, dt * 8.0))
		var pitch := clampf(atan2(vel.y, maxf(hz, 1.0)), -0.7, 0.7) * 0.7
		var up := clampf(cos(f.ph[i]), 0.0, 1.0) if fold == 0.0 and flap != 0.1 and not f.duck else 0.0
		b.put(q, Basis.from_euler(Vector3(pitch + (1.0 - k) * 0.7, yaw, -f.bank[i])), f.sz,
			Color(0.5 + 0.5 * flap * (0.85 if f.duck else 1.0), f.sp[i], fold, up))


## One bird in a flock in the air. Nobody leads: each steers for its own place
## in the flock (which swings round as the flock turns, so the ones on the
## outside of a turn go wide and the inside ones bunch up), tries to match the
## others' speed, and keeps a wingspan off whoever is beside it. Each answers a
## moment late, so the flock stretches, bunches and ripples as it turns.
func _steer(f: Flock, i: int, hb: Basis, fv: Vector3, dip: float, near: bool, dt: float) -> Vector3:
	var me := f.p[i]
	var wob := Vector3(sin(t * 1.3 + i * 1.7), sin(t * 1.9 + i * 2.3) * 0.5, cos(t * 1.1 + i * 0.9)) * 0.45
	var tgt := f.c + hb * (f.slot[i] + wob) + Vector3(0.0, dip, 0.0)
	var acc := (tgt - me) * 2.6 + (fv - f.v[i]) * 2.4
	var room := 0.45 * f.sz * f.sz
	for j in (f.n if near else 0):
		if j == i:
			continue
		var d := me - f.p[j]
		var dd := d.length_squared()
		if dd < room and dd > 1e-6:
			acc += d * ((room - dd) / dd) * 2.5
	acc = acc.limit_length(40.0)
	var nv := f.v[i] + acc * dt
	nv = nv.limit_length(f.speed * 1.5 + 3.0)
	f.v[i] = nv
	return me + nv * dt


## Up and away from what frightened them (from_p), towards somewhere quieter
## to come down; out of the camera's surroundings altogether if there isn't
## one. A fright spreads: the flocks feeding nearby go up after it.
func _take_off(f: Flock, from_p: Vector3, fright := true) -> void:
	if f.air:
		return
	f.air = true
	f.mix = 0.0
	f.alarm = 0.0
	# frightened, the nearest go first and the rest after them, a wave going
	# through the flock away from the danger; moving on, they go up as they like
	var near := INF
	if fright:
		for i in f.n:
			near = minf(near, _d2(f.p[i], from_p))
		near = sqrt(near)
	for i in f.n:
		var q := f.p[i]
		q.y = f.gy if f.duck else _gy(q)
		f.was[i] = q
		f.v[i] = Vector3.ZERO
		if fright:
			f.lag[i] = clampf((sqrt(_d2(q, from_p)) - near) * 0.07, 0.0, 0.3) + rng.randf_range(0.0, 0.05)
		else:
			f.lag[i] = rng.randf_range(0.0, 0.35)
	var away := f.c - from_p
	away.y = 0.0
	if away.length() < 0.1:
		away = Vector3(rng.randf_range(-1, 1), 0, rng.randf_range(-1, 1))
	f.hd = atan2(-away.x, -away.z) + rng.randf_range(-0.5, 0.5)
	f.turn = 0.0
	f.c.y = f.gy
	if not f.leaving:
		var fw := Vector3(-sin(f.hd), 0.0, -cos(f.hd))
		var to := _landing(f, f.c + fw * (rng.randf_range(45.0, 100.0) if fright else rng.randf_range(25.0, 70.0)))
		if to.x == INF:
			f.leaving = true
		else:
			f.goal = to
	if cam_pos.distance_to(f.c) < 90.0 and not f.duck:
		var pitch := rng.randf_range(0.75, 0.9) if f.kind == PIGEON else rng.randf_range(0.95, 1.1)
		_call("flutter", f.c, -4.0 + minf(4.0, f.n * 0.3), pitch, true)
	if fright:
		for g in _flocks:
			_alarm(g, f, from_p)
		for g in _ducks:
			_alarm(g, f, from_p)


func _alarm(g: Flock, f: Flock, from_p: Vector3) -> void:
	if g != f and g.on and not g.air and g.alarm <= 0.0 and _d2(g.c, f.c) < 35.0 * 35.0:
		g.alarm = rng.randf_range(0.25, 0.9)
		g.alarm_from = from_p


## Somewhere to come down near `near`: bare ground (fresh water for ducks)
## inside the camera's surroundings, with nobody about. INF if there's none.
func _landing(f: Flock, near: Vector3) -> Vector3:
	if f.shore:
		return _shore_spot(near, 45.0)
	for k in 12:
		var q := near + Vector3(rng.randf_range(-24, 24), 0, rng.randf_range(-24, 24))
		if _d2(q, focus) > pow(reach * 0.95, 2.0):
			continue
		if (_fresh(q) if f.duck else _feeding(q)) and _threat(q, 30.0, 60.0) < 0:
			return q
	return Vector3.INF


func _land(f: Flock) -> void:
	f.air = false
	f.mix = 0.0
	f.stay = rng.randf_range(20.0, 60.0)
	f.gy = _surf(f.goal) if f.duck else _gy(f.goal)
	# each comes down about where it was in the flock, the ones in front first
	var hb := Basis(Vector3.UP, f.hd)
	var deep := 4.0 * sqrt(f.sz)
	var jit := 1.2 if f.duck else 0.7
	for i in f.n:
		f.was[i] = f.p[i]
		var sl := f.slot[i]
		var q := f.goal + hb * Vector3(sl.x, 0.0, sl.z) * (0.6 if f.duck else 0.8) + Vector3(rng.randf_range(-jit, jit), 0, rng.randf_range(-jit, jit))
		if f.duck and not _fresh(q):
			q = f.goal
		f.p[i] = q
		f.lag[i] = clampf((sl.z / deep + 1.0) * 0.15, 0.0, 0.3) + rng.randf_range(0.0, 0.05)
		# (birds on the ground stand mostly into the wind, which keeps their feathers flat)
		f.yaw[i] = (_upwind() if rng.randf() < 0.7 else f.hd) + rng.randf_range(-0.9, 0.9)
		f.act[i] = rng.randf_range(0.5, 2.0)
		f.hop[i] = 1.0
		f.peck[i] = 0
		if f.shore:
			# (strung out along the water's edge, not in a knot)
			q.z = f.goal.z + rng.randf_range(-3.0, 3.0) * sqrt(f.sz)
			q.x = _swash_edge(q.z) - rng.randf_range(0.3, 1.6)
			f.p[i] = q
			f.act[i] = rng.randf_range(0.0, 0.6)
		if f.duck and cam_pos.distance_to(q) < 80.0 and _wv() != null:
			_wv().foam(q, 0.7, 1.4, WaterView.RING)
	f.c = f.goal
	f.fdir = _upwind() + rng.randf_range(-0.7, 0.7)  # (feeding their way up into the wind)


func _spawn_flock(f: Flock) -> void:
	var spot := Vector3.INF
	f.shore = false
	if not f.duck:
		# where there's a beach about, the first flock is its sanderlings (and now and then another)
		var others := 0
		for o: Flock in _flocks:
			if o.on and o.shore:
				others += 1
		if others == 0 or (others == 1 and rng.randf() < 0.3):
			spot = _shore_spot(focus, reach * 0.9)
			f.shore = spot.x != INF
	for k in (0 if f.shore else 12):
		var q := _around(0.1, 0.9)
		if (_fresh(q) if f.duck else _feeding(q)) and _threat(q, 30.0, 60.0) < 0:
			spot = q
			break
	if spot.x == INF:
		return
	var li := level - 1
	var fs: int = FLOCK_SIZE[li]
	if f.duck:
		f.kind = DRAKE
		f.resize(rng.randi_range(3, 6))
	elif f.shore:
		f.kind = SANDERLING
		f.along = 1.0 if rng.randf() < 0.5 else -1.0
		f.resize(rng.randi_range(5, 9))
	else:
		# pigeons about the town, sparrows anywhere, starlings out on the fields
		var town := world.town_rect.size.x > 0.0 and world.town_rect.grow(15.0).has_point(Vector2(spot.x, spot.z))
		var r := rng.randf()
		f.kind = (PIGEON if r < 0.55 else SPARROW) if town else (STARLING if r < 0.45 else SPARROW)
		f.resize(fs + rng.randi_range(-2, 3) - (3 if f.kind == PIGEON else 0))
	f.sz = 1.9 if f.kind == PIGEON else (1.25 if f.kind == STARLING or f.shore else 1.0)
	f.cruise = rng.randf_range(5.0, 8.0) if f.duck else rng.randf_range(5.0, 12.0)
	f.speed = rng.randf_range(13.0, 16.0) if f.duck else rng.randf_range(9.0, 12.0)
	# a loose cloud, wider than it is tall and longer than it is wide, thicker
	# in the middle; starlings bunch closer than sparrows. Ducks fly in a line
	# or a ragged V, each just off the wing of the one ahead.
	var spread := Vector3(2.6, 0.9, 3.2) * sqrt(f.sz) * (0.8 if f.kind == STARLING else 1.0)
	f.k = rng.randf() * 100.0
	var arm := 1.0 if rng.randf() < 0.5 else -1.0
	for i in f.n:
		f.sp[i] = ((DRAKE if rng.randf() < 0.5 else HEN) if f.duck else f.kind) / 8.0
		if f.duck:
			var rank := (i + 1) >> 1
			var side := arm if i % 2 == 1 or rng.randf() < 0.3 else -arm
			f.slot[i] = Vector3(side * rank * 1.0, rank * 0.12, rank * 1.4) + Vector3(rng.randf_range(-0.2, 0.2), rng.randf_range(-0.1, 0.1), rng.randf_range(-0.2, 0.2))
		else:
			var u := Vector3(rng.randf_range(-1, 1), rng.randf_range(-1, 1), rng.randf_range(-1, 1))
			f.slot[i] = u * u.length() * 0.8 * spread  # (more of them towards the middle)
		f.ph[i] = rng.randf() * TAU
		f.lag[i] = rng.randf_range(0.0, 0.35)
		f.bank[i] = 0.0
	f.on = true
	f.leaving = false
	f.goal = spot
	f.gy = _surf(spot) if f.duck else _gy(spot)
	if _first:
		# the battle opens with them already down
		f.c = spot
		f.p.fill(spot)
		f.hd = rng.randf() * TAU
		_land(f)
		f.mix = 1.0
		f.stay = rng.randf_range(5.0, 60.0)
		return
	# otherwise they fly in from beyond the camera's surroundings
	var a := rng.randf() * TAU
	for k in 6:
		if _unseen(focus + Vector3(cos(a), 0.0, sin(a)) * reach * 1.15 + Vector3(0, 10, 0), SEE_SMALL):
			break
		a += TAU / 6.0
	f.c = focus + Vector3(cos(a), 0.0, sin(a)) * reach * 1.15
	f.c.y = f.cruise
	f.air = true
	f.mix = 1.0
	var to := spot - f.c
	f.hd = atan2(-to.x, -to.z)
	f.turn = 0.0
	var hb := Basis(Vector3.UP, f.hd)
	for i in f.n:
		f.p[i] = f.c + hb * f.slot[i]
		f.v[i] = Vector3(-sin(f.hd), 0.0, -cos(f.hd)) * f.speed
		f.bh[i] = f.hd


# --- soaring birds and bats ----------------------------------------------------------------------

## A crow, gull or buzzard turning circles on the air, or a bat flitting
## about low down: a point going round a circle whose middle drifts, the
## bird pointed and banked along its own path. Buzzards and gulls ride the
## rising air, climbing in circles and then gliding off straight to the next;
## crows go about in twos and threes, gulls and buzzards often with company.
class Soarer:
	var kind := CROW
	var on := false
	var want := false
	var wait := 0.0  # until it next looks for somewhere to appear
	var c := Vector3.ZERO  # the middle of its circle
	var r := 20.0
	var a := 0.0
	var w := 0.3  # how fast it goes round (rad/s; the sign is which way)
	var alt := 25.0
	var drift := Vector3.ZERO
	var p := Vector3.ZERO
	var hd := 0.0
	var ph := 0.0
	var flap := 0.0  # flapping for this much longer
	var rest := 2.0  # gliding for this much longer
	var climb := 0.0  # frightened: climbing away
	var scared := 0.0  # frightened: making off for this much longer
	var cry := 6.0
	var k := 0.0  # its own offset in time
	var shown := true  # drawn last frame (off the screen it's moved every other frame)
	var owed := 0.0  # time it hasn't been moved for
	var lead = null  # (Soarer) the one it keeps company with, if any
	var dalt := 0.0  # how much higher than that one it keeps
	var alt0 := 25.0  # its height when it came
	var thermal := 20.0  # how much longer it circles in this current of air
	var glide := 0.0  # gliding straight on to the next for this much longer
	var pend := false  # about to glide: coming round to face the way
	var gdir := Vector3.ZERO  # the way it means to glide
	var gt := 0.0  # and for how long


func _soar(s: Soarer, dt: float) -> void:
	if not s.on:
		_appear(s, _spawn_soarer, dt)
		return
	if not s.shown and not _scanned and (_frame + int(s.k)) % 2 == 0:
		s.owed += dt
		return
	dt += s.owed
	s.owed = 0.0
	var bat := s.kind == BAT
	if not s.want:
		s.drift = (s.c - focus).normalized() * 8.0  # off elsewhere
	if _d2(s.c, focus) > pow(reach * 1.3, 2.0) and (not s.want or _unseen(s.p, 400.0)):
		s.on = false
		return
	if s.scared > 0.0:
		s.scared -= dt
		if s.scared <= 0.0:
			s.drift = s.drift.normalized() * 1.2
	elif _scanned:
		# a helicopter coming close
		for i in _threats.size():
			if _big[i] == 2 and _threats[i].distance_squared_to(s.p) < 45.0 * 45.0:
				_fright("soarer", "aircraft")
				_scare(s, _threats[i])
				break
	if not bat and s.want and s.scared <= 0.0:
		_thermal(s, dt)
	s.c += s.drift * dt
	var spin := 1.0 + (0.7 * sin(t * 2.7 + s.k) if bat else 0.0)
	if s.glide <= 0.0:
		s.a += s.w * spin * dt
	var rr := s.r * ((0.55 + 0.45 * sin(t * 1.3 + s.k * 3.0)) if bat else 1.0)
	s.climb = maxf(0.0, s.climb - dt * 0.08)
	var h := s.alt + (1.6 * sin(t * 2.1 + s.k) if bat else 2.5 * sin(t * 0.13 + s.k)) + s.climb * 22.0
	var np := s.c + Vector3(cos(s.a) * rr, h, sin(s.a) * rr)
	var v := (np - s.p) / maxf(dt, 0.001)
	s.p = np
	var flat := Vector2(v.x, v.z).length()
	var hd := atan2(-v.x, -v.z) if flat > 0.1 else s.hd
	var turn := wrapf(hd - s.hd, -PI, PI) / maxf(dt, 0.001)
	s.hd = hd
	# flapping: crows mostly beat, gulls and buzzards mostly glide, bats never stop
	var flap := 0.0
	var rate := 4.5
	match s.kind:
		BAT:
			rate = 11.0
			s.flap = 1.0
		GULL:
			rate = 3.2
		BUZZARD:
			rate = 3.0
	if s.flap > 0.0:
		s.flap -= dt
		s.ph += dt * TAU * rate
		flap = sin(s.ph)
		if s.flap <= 0.0:
			s.rest = rng.randf_range(1.0, 2.5) if s.kind == CROW else rng.randf_range(5.0, 14.0)
	else:
		s.rest -= dt
		flap = 0.15 if s.kind == BUZZARD else 0.05  # (a buzzard holds its wings up in a shallow V)
		if s.rest <= 0.0 or s.climb > 0.3:
			s.flap = rng.randf_range(2.0, 4.0) if s.kind == CROW else rng.randf_range(0.8, 2.0)
	# a cry now and then
	s.cry -= dt
	if s.cry <= 0.0:
		s.cry = rng.randf_range(7.0, 18.0)
		if not bat and cam_pos.distance_to(s.p) < 110.0:
			match s.kind:
				CROW:
					_call("caw", s.p, -6.0, rng.randf_range(0.9, 1.1))
				GULL:
					_call("gull", s.p, -6.0, rng.randf_range(0.92, 1.1))
				BUZZARD:
					_call("gull", s.p, -9.0, rng.randf_range(0.66, 0.72))
	# (a big bird's shadow can fall in view from well outside it)
	s.shown = _seen(s.p, 2.0, SEE_SMALL) if bat else _seen(s.p, 45.0, 400.0)
	if bat and not s.shown:
		return
	var bas := Basis.from_euler(Vector3(clampf(atan2(v.y, maxf(flat, 0.1)), -0.6, 0.6), hd, clampf(turn * flat / 9.8, -0.8, 0.8)))
	var b: Batch = _b[SONG if bat else BIG]
	var up := clampf(cos(s.ph), 0.0, 1.0) * 0.6 if s.flap > 0.0 and not bat else 0.0
	b.put(s.p, bas, SOAR_SIZE[s.kind], Color(0.5 + 0.5 * flap, s.kind / 8.0, 0.0, up))


## Riding the air: a buzzard or a gull goes up turning circles in a rising
## current of warm air, and near the top sets off in a long, straight, sinking
## glide to find the next, always leaving as it comes round to face the way it
## means to go. Birds in company share the current, going round the same way a
## little above or below each other, and leave it one after another.
func _thermal(s: Soarer, dt: float) -> void:
	var ld = s.lead
	if ld != null and not ld.on:
		s.lead = null  # (on its own now: it finds its own air)
		s.thermal = rng.randf_range(5.0, 20.0)
		ld = null
	if s.glide > 0.0:
		s.glide -= dt
		s.alt = maxf(s.alt0 - 8.0, s.alt - 0.8 * dt)
		if s.glide <= 0.0:
			_end_glide(s)
		return
	if s.pend:
		if _tangent(s).dot(s.gdir) > 0.9:
			_start_glide(s, s.gt)
		return
	if ld != null:
		if ld.scared > 0.0:
			return
		if ld.glide > 0.0:
			# the other has gone: after it, the same way, as soon as it comes round
			s.pend = true
			s.gdir = ld.drift.normalized()
			s.gt = ld.glide + rng.randf_range(0.5, 2.0)
			return
		if not ld.pend:
			s.c = s.c.move_toward(ld.c, 2.5 * dt)
			s.drift = ld.drift
		s.alt = move_toward(s.alt, ld.alt + s.dalt, dt)
		return
	if s.kind != BUZZARD and s.kind != GULL:
		return
	s.thermal -= dt
	s.alt = minf(s.alt0 + 18.0, s.alt + 0.45 * dt)
	if s.thermal <= 0.0:
		s.thermal = rng.randf_range(15.0, 35.0)
		# on towards the camera's surroundings, if it's drifted off to the edge of them
		var to := focus - s.c
		to.y = 0.0
		var a := rng.randf() * TAU
		if to.length() > reach * 0.4:
			a = atan2(to.z, to.x) + rng.randf_range(-0.7, 0.7)
		s.gdir = Vector3(cos(a), 0.0, sin(a))
		s.gt = rng.randf_range(6.0, 12.0)
		s.pend = true


## The heading (yaw) that faces into the wind.
static func _upwind() -> float:
	return atan2(Fires.WIND.x, Fires.WIND.z)


## How a soaring bird's circle moves: rising air drifts downwind with the
## smoke, more or less.
func _wind_drift() -> Vector3:
	return Basis(Vector3.UP, rng.randf_range(-0.35, 0.35)) * Fires.WIND.normalized() * rng.randf_range(0.9, 1.6)


## The way it's going round its circle.
static func _tangent(s: Soarer) -> Vector3:
	return Vector3(-sin(s.a), 0.0, cos(s.a)) * signf(s.w)


## Out of the circle into a straight glide, without a kink: on the way it's going.
func _start_glide(s: Soarer, secs: float) -> void:
	s.drift = _tangent(s) * absf(s.w) * s.r
	s.glide = secs
	s.pend = false


## Into a new circle, which it joins going the way it was gliding.
func _end_glide(s: Soarer) -> void:
	var u := s.drift.normalized()
	var sg := signf(s.w)
	s.a = atan2(-u.x * sg, u.z * sg)
	s.c = Vector3(s.p.x - cos(s.a) * s.r, 0.0, s.p.z - sin(s.a) * s.r)
	s.drift = _wind_drift()
	s.glide = 0.0
	s.alt0 = s.alt


## Off and away from what frightened it (from_p), climbing and beating hard;
## those with it go too.
func _scare(s: Soarer, from_p: Vector3, spread := true) -> void:
	if s.glide > 0.0:
		_end_glide(s)
	s.pend = false
	if spread and s.kind != BAT:
		for o: Soarer in _soarers:
			if o != s and o.on and o.scared <= 0.0 and (o.lead == s or s.lead == o or (s.lead != null and o.lead == s.lead)):
				_scare(o, from_p, false)
	var away := s.p - from_p
	away.y = 0.0
	if away.length() < 0.1:
		away = Vector3(rng.randf_range(-1, 1), 0, rng.randf_range(-1, 1))
	s.drift = away.normalized() * (5.0 if s.kind == BAT else 8.0)
	s.scared = rng.randf_range(5.0, 9.0)
	s.climb = 0.6 if s.kind == BAT else 1.0
	s.flap = rng.randf_range(1.5, 3.0)


func _spawn_soarer(s: Soarer) -> void:
	var bat := s.kind == BAT
	for o: Soarer in _soarers:
		if o.lead == s:
			o.lead = null  # (that one's gone: this is another bird)
	s.lead = null
	s.glide = 0.0
	s.pend = false
	s.thermal = rng.randf_range(5.0, 30.0)
	var sea := not world.water.coast.is_empty() and absf(world.water.coast_x(focus.z) - focus.x) < reach
	if not bat:
		s.kind = GULL if sea and rng.randf() < 0.75 else (BUZZARD if rng.randf() < 0.35 else CROW)
	match s.kind:
		BAT:
			s.r = rng.randf_range(4.0, 9.0)
			s.alt = rng.randf_range(3.0, 7.0)
		CROW:
			s.r = rng.randf_range(12.0, 30.0)
			s.alt = rng.randf_range(14.0, 30.0)
		GULL:
			s.r = rng.randf_range(15.0, 40.0)
			s.alt = rng.randf_range(12.0, 35.0)
		BUZZARD:
			s.r = rng.randf_range(25.0, 45.0)
			s.alt = rng.randf_range(35.0, 60.0)
	var speed := 6.0 if bat else (7.0 if s.kind == BUZZARD else 9.0)
	s.w = speed / s.r * (1.0 if rng.randf() < 0.5 else -1.0)
	s.k = rng.randf() * 100.0
	s.drift = Vector3.ZERO if bat else _wind_drift()
	s.climb = 0.0
	s.scared = 0.0
	s.flap = 0.0
	s.rest = rng.randf_range(0.5, 4.0)
	# somewhere it isn't seen arriving (a bat over open ground or the trees)
	for k in 8:
		var c := _around(0.0, 0.85)
		if s.kind == GULL:
			c.z = clampf(focus.z + rng.randf_range(-0.7, 0.7) * reach, -MapDims.HALF, MapDims.HALF)
			c.x = world.water.coast_x(c.z) + rng.randf_range(-25.0, 50.0)
		s.c = c
		s.a = rng.randf() * TAU
		s.p = s.c + Vector3(cos(s.a) * s.r, s.alt, sin(s.a) * s.r)
		if _unseen(s.p, 400.0) and (not bat or _field(c)):
			break
	s.hd = s.a
	s.alt0 = s.alt
	s.on = true
	if not bat:
		_company(s)


## Others of its kind that come with it: a crow's mate or two close behind it
## on the same circle, gulls or a second buzzard in the same rising air.
func _company(s: Soarer) -> void:
	var most := 1 if s.kind == BUZZARD else (2 if s.kind == CROW else 3)
	var crow := s.kind == CROW
	var sp := absf(s.w) * s.r
	for o: Soarer in _soarers:
		if most <= 0:
			return
		if o == s or o.on or not o.want or rng.randf() < 0.4:
			continue
		o.kind = s.kind
		o.r = s.r * (rng.randf_range(0.85, 1.15) if crow else rng.randf_range(0.7, 1.3))
		o.w = sp / o.r * signf(s.w)
		o.dalt = rng.randf_range(-3.0, 4.0) if crow else rng.randf_range(-8.0, 10.0)
		o.alt = s.alt + o.dalt
		o.a = s.a - signf(s.w) * (rng.randf_range(0.2, 0.5) if crow else rng.randf_range(0.6, PI))
		o.c = s.c
		o.p = o.c + Vector3(cos(o.a) * o.r, o.alt, sin(o.a) * o.r)
		if not _unseen(o.p, 400.0):
			continue
		for q: Soarer in _soarers:
			if q.lead == o:
				q.lead = null
		o.lead = s
		o.drift = s.drift
		o.alt0 = o.alt
		o.k = rng.randf() * 100.0
		o.hd = o.a
		o.climb = 0.0
		o.scared = 0.0
		o.flap = 0.0
		o.rest = rng.randf_range(0.5, 4.0)
		o.glide = 0.0
		o.pend = false
		o.thermal = 999.0
		o.cry = rng.randf_range(6.0, 18.0)
		o.on = true
		most -= 1


# --- rats and hares -------------------------------------------------------------------------------

## A rat in town, scurrying along the walls from one bit of cover to the next,
## or a hare out in the fields; either bolts from anyone who comes near, a rat
## for the nearest hole in a wall.
class Runner:
	enum {SIT, GO, FLEE}
	var hare := false
	var on := false
	var want := false
	var wait := 0.0  # until it next looks for somewhere to appear
	var p := Vector3.ZERO
	var yaw := 0.0
	var state := SIT
	var timer := 0.0
	var speed := 0.0
	var ph := 0.0  # gait
	var tail := 0.0
	var away := Vector3.ZERO  # running from here
	var home := Vector3.ZERO  # a rat's own bit of wall it keeps to
	var hole := Vector3.INF  # a rat's way in
	var up := 0.0  # sitting up (a hare on the alert): 0..1
	var zig := 0.0
	var shown := true  # drawn last frame (off the screen, sitting, it's looked at every fourth)
	var owed := 0.0

	func _init(is_hare: bool) -> void:
		hare = is_hare


func _run(r: Runner, dt: float) -> void:
	if not r.on:
		_appear(r, _spawn_runner, dt)
		return
	if not r.shown and r.state == Runner.SIT and not _scanned and (_frame + int(r.zig * 10.0)) % 4 != 0:
		r.owed += dt
		return
	dt += r.owed
	r.owed = 0.0
	if (_d2(r.p, focus) > pow(reach * 1.15, 2.0) or not r.want) and _unseen(r.p, SEE_RAT):
		r.on = false
		return
	if _scanned and r.state != Runner.FLEE:
		var shy: Vector2 = SHY_HARE if r.hare else SHY_RAT
		var ti := _threat(r.p, shy.x, shy.y)
		if ti >= 0:
			_fright("hare" if r.hare else "rat", "near")
			_flee(r, _threats[ti])
	r.timer -= dt
	var bob := 0.0
	var pitch := 0.0
	match r.state:
		Runner.SIT:
			r.up = move_toward(r.up, 1.0 if fmod(t + r.zig, 7.0) < 2.5 else 0.0, dt * 2.0)
			r.tail += dt * 2.0
			if r.timer <= 0.0:
				r.state = Runner.GO
				r.speed = rng.randf_range(0.9, 1.6) if r.hare else rng.randf_range(2.2, 3.8)
				r.timer = rng.randf_range(1.0, 3.0) if r.hare else rng.randf_range(0.4, 1.4)
				r.yaw = _wall_yaw(r) if not r.hare else r.yaw + rng.randf_range(-1.2, 1.2)
				if not r.hare and _d2(r.p, r.home) > 36.0:
					var back := r.home - r.p
					r.yaw = atan2(-back.x, -back.z) + rng.randf_range(-0.5, 0.5)
		Runner.GO, Runner.FLEE:
			r.up = move_toward(r.up, 0.0, dt * 6.0)
			var fleeing := r.state == Runner.FLEE
			if fleeing:
				if r.hare:
					r.zig -= dt
					if r.zig <= 0.0:
						r.zig = rng.randf_range(0.4, 0.9)
						r.yaw = _yaw_away(r.p, r.away) + rng.randf_range(-0.7, 0.7)
				elif r.hole.x != INF:
					var to := r.hole - r.p
					r.yaw = atan2(-to.x, -to.z)
			var fw := Vector3(-sin(r.yaw), 0.0, -cos(r.yaw))
			var nx := r.p + fw * r.speed * dt
			if not r.hare and fleeing and _solid(nx):
				r.on = false  # in through the hole and gone
				return
			if not _passable(nx, r.hare):
				r.yaw += (PI * 0.5 if rng.randf() < 0.5 else -PI * 0.5) + rng.randf_range(-0.4, 0.4)
				if not fleeing:
					r.state = Runner.SIT
					r.timer = rng.randf_range(0.2, 0.8)
			else:
				r.p = nx
			r.ph += dt * TAU * (r.speed * 0.45 + 1.6 if r.hare else 9.0)
			r.tail += dt * 12.0
			if r.hare:
				bob = absf(sin(r.ph * 0.5)) * (0.24 if fleeing else 0.1)
				pitch = cos(r.ph * 0.5) * 0.22
			else:
				bob = absf(sin(r.ph)) * 0.012
			if r.timer <= 0.0:
				r.state = Runner.SIT
				r.timer = rng.randf_range(2.0, 8.0) if r.hare else rng.randf_range(0.5, 3.0)
				r.zig = rng.randf() * 7.0
	r.shown = _seen(r.p, 1.0, SEE_RAT * (1.4 if r.hare else 1.0))
	if not r.shown:
		return
	var q := r.p
	q.y = _gy(q) + bob
	# sitting up: a rat sniffing the air, a hare up on its haunches; grazing, a hare's head goes down
	pitch += r.up * (0.5 if not r.hare else 0.35)
	if r.hare and r.state == Runner.SIT and r.up < 0.5:
		pitch -= 0.12
	var bas := Basis.from_euler(Vector3(pitch, r.yaw, 0.0))
	if r.hare:
		_b[HARE].put(q, bas, 1.0, Color(fmod(r.tail / TAU, 1.0), C_HARE / 8.0, 0.0, 0.0))
	else:
		_b[RAT].put(q, bas, 1.0, Color(fmod(r.tail / TAU, 1.0), C_RAT / 8.0, 0.03 if r.state != Runner.SIT else 0.015, 0.0))


## A shore crab: it lives on the sand between the turf and the water's edge,
## sits a while, then goes a few quick paces sideways (a crab's legs only bend
## that way); when a man comes near it runs for the sea and is gone under it.
class Crab:
	enum {SIT, GO, FLEE}
	var on := false
	var want := false
	var wait := 0.0
	var p := Vector3.ZERO
	var yaw := 0.0
	var side := 1.0  # which way it's going: to its right, or its left
	var state := SIT
	var timer := 0.0
	var speed := 0.0
	var ph := 0.0  # its legs
	var size := 1.0
	var slot := 0  # (which frames it's looked at, sitting off the screen)
	var shown := true
	var owed := 0.0


func _crab(c: Crab, dt: float) -> void:
	if not c.on:
		# (only where there's a beach about)
		if not world.water.coast.is_empty() and absf(world.water.coast_x(focus.z) - focus.x) < reach + 12.0:
			_appear(c, _spawn_crab, dt)
		return
	if not c.shown and c.state == Crab.SIT and not _scanned and (_frame + c.slot) % 4 != 0:
		c.owed += dt
		return
	dt += c.owed
	c.owed = 0.0
	if (_d2(c.p, focus) > pow(reach * 1.15, 2.0) or not c.want) and _unseen(c.p, SEE_CRAB):
		c.on = false
		return
	if _scanned and c.state != Crab.FLEE and _threat(c.p, SHY_CRAB.x, SHY_CRAB.y) >= 0:
		_fright("crab", "near")
		_crab_flee(c)
	c.timer -= dt
	var moving := c.state != Crab.SIT
	if c.state == Crab.SIT:
		if c.timer <= 0.0:
			c.state = Crab.GO
			c.speed = rng.randf_range(0.5, 1.3)
			c.timer = rng.randf_range(0.3, 1.6)
			c.side = 1.0 if rng.randf() < 0.5 else -1.0
			c.yaw += rng.randf_range(-0.9, 0.9)
	else:
		var fleeing := c.state == Crab.FLEE
		var way := Vector3(cos(c.yaw), 0.0, -sin(c.yaw)) * c.side
		var nx := c.p + way * c.speed * dt
		var wet: bool = _in_map(nx) and world.water.wet_at(nx)
		if fleeing:
			if not _in_map(nx):
				c.on = false
				return
			c.p = nx
			# (a pace or two into the water and it's under)
			if not wet:
				c.timer = maxf(c.timer, 0.5)
			elif c.timer <= 0.0:
				c.on = false
				return
		elif wet or not _crab_sand(nx):
			c.side = -c.side
			c.timer = minf(c.timer, 0.4)
		else:
			c.p = nx
		c.ph += dt * TAU * (4.0 + 5.0 * c.speed)
		if not fleeing and c.timer <= 0.0:
			c.state = Crab.SIT
			c.timer = rng.randf_range(0.6, 5.0)
	c.shown = _seen(c.p, 0.5, SEE_CRAB)
	if not c.shown:
		return
	var q := c.p
	q.y = _gy(q)
	_b[CRAB].put(q, Basis(Vector3.UP, c.yaw), c.size, Color(fmod(c.ph / TAU, 1.0), C_CRAB / 8.0, 0.007 if moving else 0.0, 1.0))


## Sideways down the beach to the sea, as fast as it goes.
func _crab_flee(c: Crab) -> void:
	c.state = Crab.FLEE
	c.speed = rng.randf_range(2.4, 3.6)
	c.timer = 0.5
	# (the sea's to the east: whichever flank is nearer to it leads)
	c.side = 1.0 if cos(c.yaw) >= 0.0 else -1.0
	var bear := rng.randf_range(-0.35, 0.35)  # (off straight down the beach)
	c.yaw = bear if c.side > 0.0 else PI + bear


func _spawn_crab(c: Crab) -> void:
	for k in 8:
		var z := focus.z + rng.randf_range(-0.9, 0.9) * reach
		var q := Vector3(world.water.coast_x(z) - rng.randf_range(0.6, 9.0), 0.0, z)
		if absf(q.x - focus.x) > reach or not _crab_sand(q) or not _unseen(q, SEE_CRAB) or _threat(q, 8.0, 20.0) >= 0:
			continue
		c.p = q
		c.yaw = rng.randf() * TAU
		c.state = Crab.SIT
		c.timer = rng.randf_range(0.3, 4.0)
		c.size = rng.randf_range(1.3, 2.1)
		c.slot = rng.randi() % 4
		c.ph = rng.randf() * TAU
		c.on = true
		return


## The beach's sand, above the water: a crab's ground.
func _crab_sand(q: Vector3) -> bool:
	if not _in_map(q) or _solid(q) or world.water.wet_at(q) or world.water.on_deck(q):
		return false
	var cx: float = world.water.coast_x(q.z)
	return q.x < cx and q.x > cx - 11.0 and world.terrain.kind_at(q) == TerrainMap.GROUND


func _flee(r: Runner, from_p: Vector3) -> void:
	r.state = Runner.FLEE
	r.away = from_p
	r.yaw = _yaw_away(r.p, from_p) + rng.randf_range(-0.4, 0.4)
	if r.hare:
		r.speed = rng.randf_range(9.0, 12.0)
		r.timer = rng.randf_range(3.0, 5.0)
		r.zig = 0.0
	else:
		r.speed = rng.randf_range(5.0, 6.5)
		r.timer = 2.5
		# the nearest way into a building, unless it's past whoever frightened it
		r.hole = Vector3.INF
		for k in 16:
			var a := TAU * k / 16.0
			for d in [1.5, 3.0, 5.0]:
				var q := r.p + Vector3(cos(a), 0, sin(a)) * float(d)
				if _solid(q) and _d2(q, from_p) > _d2(r.p, from_p) * 0.6:
					if r.hole.x == INF or _d2(q, r.p) < _d2(r.hole, r.p):
						r.hole = q
					break
		if cam_pos.distance_to(r.p) < 35.0:
			_call("squeak", r.p, -10.0, rng.randf_range(0.9, 1.2))


## A rat's way: along the nearest wall, if there's one beside it.
func _wall_yaw(r: Runner) -> float:
	for k in 8:
		var a := TAU * k / 8.0
		if _solid(r.p + Vector3(cos(a), 0, sin(a)) * 1.2):
			# run along it (one way or the other)
			var along := a + (PI * 0.5 if rng.randf() < 0.5 else -PI * 0.5)
			return atan2(-cos(along), -sin(along))
	return r.yaw + rng.randf_range(-2.0, 2.0)


func _passable(p: Vector3, hare: bool) -> bool:
	if not _in_map(p) or _solid(p):
		return false
	var k := world.terrain.kind_at(p)
	return k != TerrainMap.WATER and k != TerrainMap.SHALLOW and k != TerrainMap.TRENCH and (not hare or k != TerrainMap.ROAD)


func _spawn_runner(r: Runner) -> void:
	for k in 14:
		var q := _around(0.05, 0.9)
		if not _unseen(q, SEE_RAT):
			continue
		if (_hare_spot(q) if r.hare else _rat_spot(q)) and _threat(q, 25.0 if r.hare else 8.0, 40.0) < 0:
			r.p = q
			r.home = q
			r.yaw = rng.randf() * TAU
			r.state = Runner.SIT
			r.timer = rng.randf_range(0.5, 4.0)
			r.up = 0.0
			r.zig = rng.randf() * 7.0
			r.on = true
			return


## Beside a wall, or among the rubble.
func _rat_spot(q: Vector3) -> bool:
	if not _feeding(q):
		return false
	if world.terrain.rubble[world.terrain.idx_of(q)] > 0:
		return true
	for k in 8:
		var a := TAU * k / 8.0
		if _solid(q + Vector3(cos(a), 0, sin(a)) * 1.3):
			return true
	return false


## Out in the grass, well clear of the town and of buildings.
func _hare_spot(q: Vector3) -> bool:
	if not _field(q) or world.terrain.kind_at(q) != TerrainMap.GROUND or world.atmo.grass_amount(q) < 0.45:
		return false
	if world.town_rect.size.x > 0.0 and world.town_rect.grow(25.0).has_point(Vector2(q.x, q.z)):
		return false
	for k in 4:
		var a := TAU * k / 4.0
		if _solid(q + Vector3(cos(a), 0, sin(a)) * 8.0):
			return false
	return true


# --- deer, coyotes and bears ----------------------------------------------------------------------

## A few deer at the edge of the woods, a coyote or two going about its
## business, now and then a bear deep in the forest. A herd keeps to one bit
## of ground: grazing (heads down, a step or two, a look round), drifting
## slowly on and turning back for the trees when it strays out of them.
## Something the player can see coming, they stop and stare at it; nearer, or
## a shot, and they're off - deer bounding with their white tails up, a
## coyote loping away and stopping to look back, a bear up on its hind legs
## for a look first - away from it and for the nearest trees.
class Herd:
	enum {GRAZE, ALERT, FLEE}
	enum {A_GRAZE, A_STEP, A_LOOK, A_POUNCE}
	var kind := 0  # which mesh (DEER, COYOTE, BEAR)
	var on := false
	var want := false
	var wait := 0.0
	var n := 0
	var mode := GRAZE
	var timer := 0.0  # left of this mode
	var c := Vector3.ZERO  # where they are, about
	var hd := 0.0  # the way they're drifting
	var away := Vector3.ZERO  # what they're staring at, or running from
	var fly := 0.0  # the way they run
	var rise := 0.0  # (a bear) up on its hind legs, 0..1
	var p := PackedVector3Array()
	var yaw := PackedFloat32Array()
	var spd := PackedFloat32Array()  # going at (m/s)
	var go := PackedFloat32Array()  # wants to go at
	var aim := PackedFloat32Array()  # wants to face
	var ph := PackedFloat32Array()  # through a stride
	var head := PackedFloat32Array()  # 0 up .. 1 down to the ground
	var tmr := PackedFloat32Array()  # until it does something else
	var act := PackedByteArray()
	var lag := PackedFloat32Array()  # the moment it takes to follow the others off
	var sz := PackedFloat32Array()
	var hop := PackedFloat32Array()  # (a coyote) how far through a pounce
	var buck := PackedByteArray()  # (a deer) 1 if he carries antlers
	var shown := true
	var owed := 0.0

	func _init(k: int) -> void:
		kind = k

	func resize(k: int) -> void:
		n = k
		p.resize(k)
		yaw.resize(k)
		spd.resize(k)
		go.resize(k)
		aim.resize(k)
		ph.resize(k)
		head.resize(k)
		tmr.resize(k)
		act.resize(k)
		lag.resize(k)
		sz.resize(k)
		hop.resize(k)
		buck.resize(k)

	func remove(i: int) -> void:
		p.remove_at(i)
		yaw.remove_at(i)
		spd.remove_at(i)
		go.remove_at(i)
		aim.remove_at(i)
		ph.remove_at(i)
		head.remove_at(i)
		tmr.remove_at(i)
		act.remove_at(i)
		lag.remove_at(i)
		sz.remove_at(i)
		hop.remove_at(i)
		buck.remove_at(i)
		n -= 1
		if n <= 0:
			on = false


func _herd(h: Herd, dt: float) -> void:
	if not h.on:
		_appear(h, _spawn_herd, dt)
		return
	if not h.shown and h.mode == Herd.GRAZE and not _scanned and (_frame + h.kind) % 4 != 0:
		h.owed += dt  # (out of sight and at peace: looked at every fourth frame)
		return
	dt += h.owed
	h.owed = 0.0
	var sp := h.kind - DEER
	if (_d2(h.c, focus) > pow(reach * 1.25, 2.0) or not h.want) and _unseen(h.c, SEE_BEAST):
		h.on = false
		h.wait = _beast_wait(sp)
		return
	if _scanned and h.mode != Herd.FLEE:
		var shy: Vector2 = SHY_BEAST[sp]
		var ti := _threat(h.c, shy.x * 1.5, shy.y * 1.5)
		if ti >= 0:
			if _threat(h.c, shy.x, shy.y) >= 0 or (h.mode == Herd.ALERT and h.timer <= 0.0):
				_fright(BEAST_NAME[sp], "near")
				_bolt(h, _threats[ti])
			elif h.mode == Herd.GRAZE:
				_stare(h, _threats[ti])
		elif h.mode == Herd.ALERT and h.timer <= 0.0:
			h.mode = Herd.GRAZE  # (whatever it was has gone: back to it)
			for i in h.n:
				h.tmr[i] = rng.randf_range(0.3, 2.0)
	h.timer -= dt
	if h.mode == Herd.FLEE and h.timer <= 0.0:
		_calm(h, sp)
	if h.mode == Herd.GRAZE:
		h.hd += sin(t * 0.11 + h.kind * 2.3) * 0.08 * dt
		if _scanned and rng.randf() < 0.08:
			_keep_to_woods(h, sp)
	# a bear stands up for a better look while it makes up its mind
	h.rise = move_toward(h.rise, 1.0 if sp == 2 and h.mode == Herd.ALERT and h.timer > 0.5 else 0.0, dt * 1.5)
	var cs := Vector3.ZERO
	for i in h.n:
		_beast(h, i, sp, dt)
		cs += h.p[i]
	h.c = cs / h.n
	h.shown = _seen(h.c, 8.0, SEE_BEAST)
	if h.shown:
		for i in h.n:
			_beast_draw(h, i, sp)


## One of a herd: what it's doing, where it's facing and how fast it goes.
func _beast(h: Herd, i: int, sp: int, dt: float) -> void:
	var held := false  # (still waiting to follow the others off)
	match h.mode:
		Herd.GRAZE:
			h.tmr[i] -= dt
			if h.act[i] == Herd.A_POUNCE:
				_pounce(h, i, dt)
			elif i > 0 and sp != 0 and h.act[0] == Herd.A_STEP and h.go[0] > 0.5:
				# a coyote's mate, a bear's cub: along behind the one in front
				var lead := h.p[i - 1] + Vector3(sin(h.yaw[i - 1]), 0.0, cos(h.yaw[i - 1])) * (1.6 if sp == 1 else 1.3)
				var to := lead - h.p[i]
				h.act[i] = Herd.A_STEP
				h.aim[i] = atan2(-to.x, -to.z)
				h.go[i] = h.go[0] * clampf(Vector2(to.x, to.z).length() / 1.5, 0.0, 1.5)
				h.tmr[i] = 0.4
			elif h.tmr[i] <= 0.0:
				_next_act(h, i, sp)
		Herd.FLEE:
			if h.lag[i] > 0.0:
				h.lag[i] -= dt
				held = true
			else:
				# (not dead straight: a little weave, each its own)
				h.aim[i] = h.fly + sin(t * 0.9 + i * 1.3) * 0.18 + (i - h.n * 0.5) * 0.06
	var hw := 0.0
	match h.act[i]:
		Herd.A_GRAZE:
			hw = 0.8 if sp == 1 else 1.0
		Herd.A_STEP:
			hw = 0.0 if h.mode == Herd.FLEE else [0.15, 0.35, 0.55][sp]
		Herd.A_POUNCE:
			hw = 0.3 if h.hop[i] < 0.8 else 1.0
	h.head[i] = move_toward(h.head[i], hw, dt * (1.1 if h.mode == Herd.GRAZE else 3.0))
	var g := 0.0 if held else h.go[i]
	h.spd[i] = move_toward(h.spd[i], g, (9.0 if g > h.spd[i] else 5.0) * dt)
	h.yaw[i] = rotate_toward(h.yaw[i], h.aim[i], (4.5 if h.mode == Herd.FLEE else 1.4 + minf(h.spd[i], 6.0) * 0.25) * dt)
	var mv := Vector3(-sin(h.yaw[i]), 0.0, -cos(h.yaw[i])) * h.spd[i] * dt
	# they keep a little apart
	var room: float = [1.6, 1.2, 1.9][sp] * h.sz[i]
	for j in h.n:
		if j != i:
			var d := h.p[i] - h.p[j]
			d.y = 0.0
			var l := d.length()
			if l < room and l > 0.001:
				mv += d / l * (room - l) * dt * 1.5
	if mv.length_squared() > 1e-8:
		var nx := h.p[i] + mv
		if _passable(nx, false):
			h.p[i] = nx
		elif h.spd[i] > 0.2:
			# (a wall, the water: round it)
			var side := PI * 0.6 if rng.randf() < 0.5 else -PI * 0.6
			h.aim[i] = h.yaw[i] + side
			if h.mode == Herd.FLEE:
				h.fly += side * 0.5
			else:
				h.go[i] = 0.0
				h.tmr[i] = 0.5
	var gait := _gait(sp, h.spd[i])
	var st: Vector3 = STRIDE[sp]
	h.ph[i] += h.spd[i] * dt / ((st.x if gait == 0 else (st.y if gait == 1 else st.z)) * maxf(h.sz[i], 0.4))


## What one does next while they're at peace: a deer grazes, takes a step or
## two and looks up; a coyote trots on its way, stops to sniff, and now and
## then pounces on a mouse in the grass; a bear ambles and roots about.
func _next_act(h: Herd, i: int, sp: int) -> void:
	var r := rng.randf()
	h.go[i] = 0.0
	match sp:
		0:
			if r < 0.55:
				h.act[i] = Herd.A_GRAZE
				h.tmr[i] = rng.randf_range(3.0, 9.0)
			elif r < 0.85:
				_step_to(h, i, rng.randf_range(0.6, 1.0), 6.0, 2.5)
			else:
				h.act[i] = Herd.A_LOOK
				h.tmr[i] = rng.randf_range(1.5, 4.0)
				h.aim[i] = h.yaw[i] + rng.randf_range(-0.7, 0.7)
		1:
			if i == 0 and r < 0.6:
				_step_to(h, i, rng.randf_range(1.8, 2.6), 3.0, 14.0)
			elif r > 0.85 and _field(h.p[i]) and world.atmo.grass_amount(h.p[i]) > 0.3:
				h.act[i] = Herd.A_POUNCE
				h.hop[i] = 0.0
				h.tmr[i] = 9.0
			else:
				h.act[i] = Herd.A_GRAZE  # (nose down, sniffing)
				h.tmr[i] = rng.randf_range(1.5, 4.0)
		_:
			if r < 0.5:
				h.act[i] = Herd.A_GRAZE
				h.tmr[i] = rng.randf_range(4.0, 10.0)
			elif r < 0.93:
				_step_to(h, i, rng.randf_range(0.8, 1.2), 4.0, 5.0)
			else:
				h.act[i] = Herd.A_LOOK
				h.tmr[i] = rng.randf_range(2.0, 4.0)


## A walk to somewhere about the herd's ground, a little on the way it's drifting.
func _step_to(h: Herd, i: int, speed: float, spread: float, along: float) -> void:
	var q := h.c + Vector3(-sin(h.hd), 0.0, -cos(h.hd)) * along * rng.randf_range(0.5, 1.0) \
		+ Vector3(rng.randf_range(-spread, spread), 0.0, rng.randf_range(-spread, spread))
	var to := q - h.p[i]
	h.act[i] = Herd.A_STEP
	h.aim[i] = atan2(-to.x, -to.z)
	h.go[i] = speed
	h.tmr[i] = clampf(Vector2(to.x, to.z).length() / speed, 0.8, 8.0)


## A coyote mousing: it freezes, ears up, then springs up and comes down
## nose first into the grass, and noses about where it landed.
func _pounce(h: Herd, i: int, dt: float) -> void:
	h.go[i] = 0.0
	h.hop[i] += dt / 1.3
	var u := h.hop[i]
	if u > 0.35 and u < 0.8:
		var nx := h.p[i] + Vector3(-sin(h.yaw[i]), 0.0, -cos(h.yaw[i])) * (1.8 / (0.45 * 1.3)) * dt
		if _passable(nx, false):
			h.p[i] = nx
	if u >= 1.0:
		h.hop[i] = 0.0
		h.act[i] = Herd.A_GRAZE
		h.tmr[i] = rng.randf_range(1.5, 3.0)


## Something coming, not near yet: they stop, heads up, and stare at it - a
## deer stiff and still, half turned - before they make up their minds.
func _stare(h: Herd, from_p: Vector3) -> void:
	h.mode = Herd.ALERT
	h.away = from_p
	h.timer = rng.randf_range(2.5, 3.5) if h.kind == BEAR else rng.randf_range(1.2, 2.8)
	for i in h.n:
		h.go[i] = 0.0
		h.act[i] = Herd.A_LOOK
		h.hop[i] = 0.0
		var to := from_p - h.p[i]
		var face := atan2(-to.x, -to.z)
		h.aim[i] = lerp_angle(h.yaw[i], face, 0.6) if h.kind == DEER else face


## Off: away from it, and (deer, a bear) for the nearest trees - the one
## nearest it first, the rest a moment after.
func _bolt(h: Herd, from_p: Vector3) -> void:
	var sp := h.kind - DEER
	h.mode = Herd.FLEE
	h.away = from_p
	h.fly = _escape(h.c, from_p, sp)
	h.timer = rng.randf_range(4.0, 7.0)
	var near := INF
	for i in h.n:
		near = minf(near, h.p[i].distance_to(from_p))
	var run: Vector2 = RUN[sp]
	for i in h.n:
		h.act[i] = Herd.A_STEP
		h.hop[i] = 0.0
		h.lag[i] = clampf((h.p[i].distance_to(from_p) - near) * 0.05, 0.0, 0.4) + rng.randf_range(0.0, 0.25)
		h.go[i] = rng.randf_range(run.x, run.y) * (0.8 + 0.2 * h.sz[i])
		h.aim[i] = h.fly + rng.randf_range(-0.25, 0.25)


## Far enough: they slow and go on away at a walk (a coyote stops first and
## looks back), and settle again.
func _calm(h: Herd, sp: int) -> void:
	h.mode = Herd.GRAZE
	h.hd = h.fly
	for i in h.n:
		h.lag[i] = 0.0
		if sp == 1:
			h.act[i] = Herd.A_LOOK
			h.go[i] = 0.0
			var to := h.away - h.p[i]
			h.aim[i] = atan2(-to.x, -to.z)
			h.tmr[i] = rng.randf_range(1.0, 2.0)
		else:
			h.act[i] = Herd.A_STEP
			h.go[i] = rng.randf_range(1.0, 1.4)
			h.aim[i] = h.fly + rng.randf_range(-0.3, 0.3)
			h.tmr[i] = rng.randf_range(3.0, 6.0)


## The way to run from something: straight away (a coyote), or (a deer, a
## bear) whichever way near that has the most trees.
func _escape(c: Vector3, from_p: Vector3, sp: int) -> float:
	var base := _yaw_away(c, from_p)
	if sp == 1:
		return base + rng.randf_range(-0.4, 0.4)
	var best := base
	var bw := -1.0
	for k in 5:
		var a := base + (k - 2) * 0.45
		var q := c + Vector3(-sin(a), 0.0, -cos(a)) * 30.0
		if not _in_map(q):
			continue
		var w := _woodland(q) - absf(k - 2.0) * 0.08
		if w > bw:
			bw = w
			best = a
	return best


## A herd drifting out into the open (a bear out of the deep woods) turns back for the trees.
func _keep_to_woods(h: Herd, sp: int) -> void:
	var lo: float = [0.2, 0.05, 0.45][sp]
	var ahead := h.c + Vector3(-sin(h.hd), 0.0, -cos(h.hd)) * 14.0
	if _in_map(ahead) and not _town(ahead) and _woodland(ahead) >= lo:
		return
	var best := h.hd + PI
	var bw := -1.0
	for k in 6:
		var a := h.hd + TAU * k / 6.0
		var q := h.c + Vector3(-sin(a), 0.0, -cos(a)) * 14.0
		if not _in_map(q) or _town(q):
			continue
		var w := _woodland(q) + rng.randf() * 0.1
		if w > bw:
			bw = w
			best = a
	h.hd = best


## 0 walk, 1 trot, 2 gallop: by how fast it's going.
static func _gait(sp: int, v: float) -> int:
	var top: Vector2 = GAIT_TOP[sp]
	return 0 if v < top.x else (1 if v < top.y else 2)


func _beast_draw(h: Herd, i: int, sp: int) -> void:
	var s := h.sz[i]
	var v := h.spd[i]
	var gait := _gait(sp, v)
	var amp: float = [0.34, 0.45, 0.72][gait] * clampf(v / 0.5, 0.0, 1.0)
	var cyc := fposmod(h.ph[i], 1.0)
	var q := h.p[i]
	var fw := Vector3(-sin(h.yaw[i]), 0.0, -cos(h.yaw[i]))
	# standing on a slope, it leans with it
	var gf := _gy(q + fw * 0.5 * s)
	var gb := _gy(q - fw * 0.5 * s)
	q.y = (gf + gb) * 0.5
	var pitch := atan2(gf - gb, s) - 0.05 * h.head[i]
	if gait == 2:
		# bounding: up off the ground, then the forelegs reach down for it
		q.y += (0.16 if sp == 0 else 0.08) * s * maxf(0.0, sin(TAU * cyc - 0.6))
		pitch += 0.1 * cos(TAU * cyc)
	else:
		q.y += 0.012 * s * absf(sin(TAU * cyc * 2.0)) * clampf(v, 0.0, 1.0)
	if h.act[i] == Herd.A_POUNCE:
		var u := h.hop[i]
		if u < 0.35:
			q.y -= 0.04 * s * smoothstep(0.0, 0.2, u)  # (crouched to spring)
		elif u < 0.8:
			var k := (u - 0.35) / 0.45
			q.y += 0.75 * s * sin(PI * k)
			pitch += lerpf(0.6, -0.8, k)
		else:
			pitch += lerpf(-0.8, -0.1, (u - 0.8) / 0.2)
	var bas := Basis.from_euler(Vector3(pitch + h.rise * RISE, h.yaw[i], 0.0))
	if h.rise > 0.0:
		# reared up, it turns about its hips, the hind legs straight under them
		var piv := Vector3(0.0, 0.58 * s, 0.36 * s)
		q += Basis(Vector3.UP, h.yaw[i]) * (piv - Basis(Vector3.RIGHT, h.rise * RISE) * piv)
	(_b[h.kind] as Batch).put(q, bas, s, Color(cyc, sp / 8.0 + (h.rise if sp == 2 else float(h.buck[i])) * 0.1, amp, gait * 2.0 + minf(h.head[i], 0.99)))


func _kill_beast(h: Herd, i: int, v: Vector3) -> void:
	var sp := h.kind - DEER
	var q := h.p[i]
	q.y = _gy(q) + float(BACK_Y[sp]) * h.sz[i] * 0.5
	_kill(h.kind, q, v, h.yaw[i], h.sz[i], Color(0.0, sp / 8.0 + h.buck[i] * 0.1, 0.0, 0.0))
	h.remove(i)
	if h.on and h.mode != Herd.FLEE:
		_bolt(h, q)


func _beast_wait(sp: int) -> float:
	var w: Vector2 = BEAST_WAIT[sp]
	return rng.randf_range(w.x, w.y)


func _spawn_herd(h: Herd) -> void:
	var sp := h.kind - DEER
	# (they're rarely about: most chances, there's none)
	if rng.randf() > float(BEAST_ODDS[sp]):
		h.wait = _beast_wait(sp)
		return
	var shy: Vector2 = SHY_BEAST[sp]
	for k in 12:
		var q := _around(0.3, 0.95)
		if _unseen(q, SEE_BEAST) and _beast_spot(q, sp) and _threat(q, shy.x * 1.6, shy.y * 1.6) < 0:
			_place_herd(h, q)
			return


## A herd out at q: a few deer (or a buck on his own), a coyote or a pair, a
## bear (now and then a sow with her cub).
func _place_herd(h: Herd, q: Vector3) -> void:
	var sp := h.kind - DEER
	var n := 1
	match sp:
		0:
			n = 1 if rng.randf() < 0.2 else rng.randi_range(2, 5)
		1:
			n = 1 if rng.randf() < 0.55 else (2 if rng.randf() < 0.8 else 3)
		_:
			n = 2 if rng.randf() < 0.2 else 1
	h.resize(n)
	h.hd = rng.randf() * TAU
	for i in n:
		var o := q + Vector3(rng.randf_range(-4.0, 4.0), 0.0, rng.randf_range(-4.0, 4.0)) * (1.0 if sp == 0 else 0.5)
		h.p[i] = o if i > 0 and _passable(o, false) else q
		h.yaw[i] = h.hd + rng.randf_range(-1.2, 1.2)
		h.aim[i] = h.yaw[i]
		h.spd[i] = 0.0
		h.go[i] = 0.0
		h.ph[i] = rng.randf()
		h.head[i] = 1.0 if rng.randf() < 0.6 else 0.0
		h.act[i] = Herd.A_GRAZE
		h.tmr[i] = rng.randf_range(0.5, 4.0)
		h.lag[i] = 0.0
		h.hop[i] = 0.0
		h.sz[i] = rng.randf_range(0.9, 1.08)
		h.buck[i] = 0
	if sp == 0:
		# (a deer alone is most often a buck; with the does, now and then one
		# walks with them, the biggest of them)
		if n == 1 and rng.randf() < 0.7 or n > 1 and rng.randf() < 0.3:
			h.buck[0] = 1
			h.sz[0] = maxf(h.sz[0], 1.06)
	if sp == 2 and n == 2:
		h.sz[1] = rng.randf_range(0.42, 0.5)  # (a cub, with its mother)
	h.c = q
	h.mode = Herd.GRAZE
	h.timer = 0.0
	h.rise = 0.0
	h.shown = false
	h.owed = 0.0
	h.on = true


## Where each is found: deer at the edge of the woods (among the trees or in
## the grass beside them), a coyote where there's a little cover about, a bear
## only deep in the forest; none of them in or by the town.
func _beast_spot(q: Vector3, sp: int) -> bool:
	if not _in_map(q) or _solid(q) or world.water.on_deck(q) or _town(q):
		return false
	var k := world.terrain.kind_at(q)
	if k != TerrainMap.GROUND and k != TerrainMap.WOODS and k != TerrainMap.MUD:
		return false
	var w := _woodland(q)
	match sp:
		0:
			return w >= 0.2
		1:
			return w >= 0.1 and w <= 0.7
	return w >= 0.55


## How wooded it is round q (0..1): how much of the ground about it has trees.
func _woodland(q: Vector3) -> float:
	var tm: TerrainMap = world.terrain
	var n := 0
	for k in 9:
		var s := q if k == 8 else q + Vector3(WOOD_RING[k].x, 0.0, WOOD_RING[k].y)
		if _in_map(s) and tm.woods[tm.idx_of(s)] > 0:
			n += 1
	return n / 9.0


func _town(q: Vector3) -> bool:
	return world.town_rect.size.x > 0.0 and world.town_rect.grow(40.0).has_point(Vector2(q.x, q.z))


# --- fish -----------------------------------------------------------------------------------------

## Fish under the surface: a shoal of small fish keeping close, or a few big
## ones going about loosely together, keeping to water deep enough to hide in;
## now and then one jumps. Each fish steers for its own place in the group and
## swims as fish do, a flick of the tail and a glide, a flick and a glide, so
## the group is never quite the same shape twice. Frightened, they burst away
## from it all at once and come back together a few seconds later.
class School:
	var on := false
	var want := false
	var wait := 0.0  # until it next looks for somewhere to appear
	var sea := false
	var big := false  # a few big fish (not a shoal of small ones)
	var sz := 1.0
	var c := Vector3.ZERO
	var yaw := 0.0
	var aim := 0.0
	var speed := 0.6
	var dart := 0.0
	var turn_t := 0.0
	var look_t := 0.0
	var sy := INF  # the surface over it (worked out every other frame)
	var n := 0
	var off := PackedVector3Array()  # each one's place in the group
	var p := PackedVector3Array()  # where each one is
	var v := PackedVector3Array()  # and how it's moving
	var fy := PackedFloat32Array()  # its heading
	var ph := PackedFloat32Array()  # its tail
	var depth := PackedFloat32Array()
	var go := PackedFloat32Array()  # how long the flick of its tail (> 0) or its glide (< 0) has to run
	var jumper := -1  # the one in the air
	var jt := 0.0
	var j0 := Vector3.ZERO
	var jv := Vector3.ZERO
	var next_jump := 10.0

	func resize(k: int) -> void:
		n = k
		off.resize(k)
		p.resize(k)
		v.resize(k)
		fy.resize(k)
		ph.resize(k)
		depth.resize(k)
		go.resize(k)

	## One of them gone (killed).
	func remove(i: int) -> void:
		off.remove_at(i)
		p.remove_at(i)
		v.remove_at(i)
		fy.remove_at(i)
		ph.remove_at(i)
		depth.remove_at(i)
		go.remove_at(i)
		if jumper == i:
			jumper = -1
		elif jumper > i:
			jumper -= 1
		n -= 1
		if n <= 0:
			on = false


func _swim(s: School, dt: float) -> void:
	if not s.on:
		_appear(s, _spawn_school, dt)
		return
	if _d2(s.c, focus) > pow(reach * 1.15, 2.0) and s.jumper < 0:
		s.on = false  # (under the water: nobody sees it go)
		return
	if s.dart <= 0.0 and _scanned:
		# a boat coming through
		var ti := _threat(s.c, 0.0, 9.0)
		if ti >= 0:
			_dart(s, _threats[ti])
	s.dart -= dt
	s.turn_t -= dt
	if s.turn_t <= 0.0:
		s.turn_t = rng.randf_range(1.0, 3.5) * (2.0 if s.big else 1.0)
		s.aim = s.yaw + rng.randf_range(-0.9, 0.9)
	var sp := s.speed + (2.0 if s.dart > 0.0 else 0.0)
	# a look ahead a few times a second (it goes no more than a metre between)
	s.look_t -= dt
	if s.look_t <= 0.0:
		s.look_t = 0.25
		var look := 2.0 + sp
		if not _fish_water(s.c + Vector3(-sin(s.aim), 0, -cos(s.aim)) * look):
			for d in [0.8, -0.8, 1.6, -1.6, PI]:
				var y: float = s.aim + float(d)
				if _fish_water(s.c + Vector3(-sin(y), 0, -cos(y)) * look):
					s.aim = y
					break
	s.yaw = lerp_angle(s.yaw, s.aim, minf(1.0, dt * 2.0))
	var fw := Vector3(-sin(s.yaw), 0.0, -cos(s.yaw))
	var nc := s.c + fw * sp * dt
	if _in_map(nc) and world.terrain.base[world.terrain.idx_of(nc)] >= TerrainMap.WATER:
		s.c = nc
	else:
		s.aim += PI * 0.5
		s.look_t = 0.0
	var vis := _seen(s.c, 3.0, SEE_FISH)
	var hb := Basis(Vector3.UP, s.yaw)
	# a jump: up out of the water in an arc and back in with a splash
	s.next_jump -= dt
	if s.next_jump <= 0.0:
		s.next_jump = rng.randf_range(6.0, 25.0) * (1.6 if s.big else 1.0)
		if vis and s.jumper < 0 and cam_pos.distance_to(s.c) < 90.0:
			s.jumper = rng.randi() % s.n
			s.jt = 0.0
			s.j0 = s.p[s.jumper]
			s.j0.y = _surf(s.j0)
			var jf := Vector3(-sin(s.fy[s.jumper]), 0.0, -cos(s.fy[s.jumper]))
			s.jv = jf * rng.randf_range(1.0, 2.0) + Vector3(0.0, rng.randf_range(2.6, 3.6), 0.0)
			if _wv():
				_wv().foam(s.j0, 0.35 * s.sz, 1.0, WaterView.RING)
	var sv := fw * sp
	if not vis:
		for i in s.n:
			if i != s.jumper:
				s.p[i] = s.c + hb * s.off[i]  # (out of sight: just where it is)
				s.v[i] = sv
				s.fy[i] = s.yaw
		if s.jumper >= 0:
			s.jumper = -1
		return
	var b: Batch = _b[FISH]
	var pal := (C_SEAFISH if s.sea else C_FISH) / 8.0
	# (under the surface as it is just now: the swell drops it in the troughs; too
	# near it and the water shows them as a bright shoal, not a dark shape)
	if _frame % 2 == 0 or s.sy == INF:
		s.sy = _surf(s.c)  # (every other frame: the swell is dear to work out)
	var surf := s.sy
	var bed := world.terrain.deform_at(s.c) + 0.12
	var near := cam_pos.distance_squared_to(s.c) < 45.0 * 45.0
	var room := 0.3 * s.sz * s.sz  # (squared: how close another may come)
	var wide := 0.35 if not s.big else 0.9
	for i in s.n:
		if i == s.jumper:
			s.ph[i] += dt * TAU * 4.0
			s.jt += dt
			var jp := s.j0 + s.jv * s.jt + Vector3(0.0, -4.9 * s.jt * s.jt, 0.0)
			var vy := s.jv.y - 9.8 * s.jt
			var hs := Vector2(s.jv.x, s.jv.z).length()
			b.put(jp, Basis.from_euler(Vector3(atan2(vy, hs), s.fy[i], 0.0)), s.sz, Color(fmod(s.ph[i] * 2.0 / TAU, 1.0), pal, 0.06, 0.0))
			if s.jt > 0.2 and jp.y < _surf(jp):
				s.jumper = -1
				s.p[i] = Vector3(jp.x, 0.0, jp.z)
				s.v[i] = Vector3(s.jv.x, 0.0, s.jv.z)
				if _wv():
					_wv().foam(jp, 0.5 * s.sz, 1.4, WaterView.RING)
				_call("plop", jp, -8.0 + 3.0 * (s.sz - 1.0), rng.randf_range(0.85, 1.2) / sqrt(s.sz), true)
			continue
		# a flick of the tail, then a glide; frightened, it flicks and flicks
		var flick := _fish_flick(s, i, dt)
		var me := s.p[i]
		var tgt := s.c + hb * (s.off[i] + Vector3(sin(t * 0.5 + i * 2.1), 0.0, cos(t * 0.43 + i * 1.3)) * wide)
		var to := tgt - me
		to.y = 0.0
		var acc := Vector3.ZERO
		if flick:
			acc = to * 1.4 + (sv - s.v[i]) * 1.6
		else:
			acc = to * 0.35 - s.v[i] * 0.45  # (gliding: slowing, drifting round towards its place)
		for j in (s.n if near else 0):
			if j == i:
				continue
			var d := me - s.p[j]
			d.y = 0.0
			var dd := d.length_squared()
			if dd < room and dd > 1e-6:
				acc += d * ((room - dd) / dd) * 2.0
		var nv := s.v[i] + acc.limit_length(25.0) * dt
		nv = nv.limit_length(4.5 if s.dart > 0.0 else 2.0 + sp)
		var np := me + nv * dt
		if _in_map(np) and world.terrain.base[world.terrain.idx_of(np)] >= TerrainMap.WATER:
			s.p[i] = np
			s.v[i] = nv
		else:
			s.v[i] = -nv * 0.3  # (the bank: it turns back)
		var hz := Vector2(nv.x, nv.z).length()
		if hz > 0.08:
			s.fy[i] = lerp_angle(s.fy[i], atan2(-nv.x, -nv.z), minf(1.0, dt * (7.0 if flick else 3.0)))
		s.ph[i] += dt * TAU * ((2.2 + hz * 2.5) if flick else 0.6)
		var q := s.p[i]
		q.y = clampf(surf - s.depth[i] - 0.1 * sin(t * 0.3 + i), bed, surf - 0.35)
		b.put(q, Basis(Vector3.UP, s.fy[i]), s.sz, Color(fmod(s.ph[i] / TAU, 1.0), pal, (0.03 + 0.008 * minf(hz, 2.5)) if flick else 0.008, 0.0))


## Whether fish i is beating its tail just now (not gliding): it beats for a
## moment, glides for a little longer, and beats again. `go` counts down the
## beat (> 0) or the glide (< 0).
func _fish_flick(s: School, i: int, dt: float) -> bool:
	if s.dart > 0.0:
		return true
	var g := s.go[i]
	if g > 0.0:
		g -= dt
		if g <= 0.0:
			g = -rng.randf_range(0.3, 1.1) * (1.6 if s.big else 1.0)
	else:
		g += dt
		if g >= 0.0:
			g = rng.randf_range(0.25, 0.5) * (1.4 if s.big else 1.0)
	s.go[i] = g
	return g > 0.0


## Frightened by something at from_p: every fish bursts straight away from it
## at once, the group flying apart, and then they find each other again.
func _dart(s: School, from_p: Vector3) -> void:
	s.dart = 1.6
	s.aim = _yaw_away(s.c, from_p)
	for i in s.n:
		var away := s.p[i] - from_p
		away.y = 0.0
		var out := s.p[i] - s.c
		out.y = 0.0
		var dir := (away.normalized() + out.normalized() * 0.6).normalized()
		if dir.length_squared() < 0.5:
			dir = Vector3(-sin(s.aim), 0.0, -cos(s.aim))
		s.v[i] = dir * rng.randf_range(2.8, 4.2)


func _spawn_school(s: School) -> void:
	for k in 10:
		var q := _around(0.0, 1.0)
		if _fish_water(q):
			s.c = q
			s.sea = _sea(q)
			# mostly shoals of small fish; now and then a few big ones about together
			s.big = rng.randf() < 0.3
			var li := level - 1
			if s.big:
				s.resize(rng.randi_range(2, 4))
				s.sz = rng.randf_range(1.25, 1.55)
				s.speed = rng.randf_range(0.3, 0.55)
			else:
				s.resize(rng.randi_range(5, 8) + li * 4)
				s.sz = rng.randf_range(0.6, 0.8)
				s.speed = rng.randf_range(0.5, 0.95)
			var spread := Vector2(1.6, 2.4) if s.big else Vector2(0.55, 0.9) * sqrt(s.n / 6.0)
			s.yaw = rng.randf() * TAU
			s.aim = s.yaw
			var hb := Basis(Vector3.UP, s.yaw)
			for i in s.n:
				s.off[i] = Vector3(rng.randf_range(-spread.x, spread.x), 0.0, rng.randf_range(-spread.y, spread.y))
				s.p[i] = q + hb * s.off[i]
				s.v[i] = Vector3(-sin(s.yaw), 0.0, -cos(s.yaw)) * s.speed
				s.fy[i] = s.yaw
				s.ph[i] = rng.randf() * TAU
				s.depth[i] = rng.randf_range(0.45, 1.0) + (0.2 if s.big else 0.0)
				s.go[i] = -rng.randf_range(0.01, 1.0)
			s.dart = 0.0
			s.jumper = -1
			s.next_jump = rng.randf_range(3.0, 20.0)
			s.on = true
			return


# --- dolphins -------------------------------------------------------------------------------------

## A pod of dolphins cruising out at sea, each rolling up through the surface
## to breathe - the back and the fin showing, then gone - and now and then one
## leaping clear.
class Pod:
	var on := false
	var want := false
	var wait := 0.0  # until it next looks for somewhere to appear
	var c := Vector3.ZERO
	var yaw := 0.0
	var aim := 0.0
	var speed := 4.5
	var hurry := 0.0
	var turn_t := 0.0
	var look_t := 0.0
	var n := 0
	var off := PackedVector3Array()
	var cyc := PackedFloat32Array()  # how far through its breath each is (0..1)
	var dur := PackedFloat32Array()  # that breath's length (s)
	var leap := PackedByteArray()  # 1: this breath is a leap
	var beat := PackedFloat32Array()  # its flukes
	var was := PackedFloat32Array()  # how high it was last frame against the surface
	var size := PackedFloat32Array()

	## One of them gone (killed).
	func remove(i: int) -> void:
		off.remove_at(i)
		cyc.remove_at(i)
		dur.remove_at(i)
		leap.remove_at(i)
		beat.remove_at(i)
		was.remove_at(i)
		size.remove_at(i)
		n -= 1
		if n <= 0:
			on = false


const BREATH := 0.3  # of a breath, the part up through the surface
const LEAP := 0.45


func _pod(s: Pod, dt: float) -> void:
	if not s.on:
		_appear(s, _spawn_pod, dt)
		return
	if _d2(s.c, focus) > pow(reach * 1.25, 2.0):
		s.on = false
		return
	if _scanned:
		var ti := _threat(s.c, 0.0, 28.0)
		if ti >= 0:
			s.aim = _yaw_away(s.c, _threats[ti])
			s.hurry = 4.0
	s.hurry -= dt
	s.turn_t -= dt
	if s.turn_t <= 0.0:
		s.turn_t = rng.randf_range(3.0, 8.0)
		s.aim = s.yaw + rng.randf_range(-0.6, 0.6)
	s.look_t -= dt
	if s.look_t <= 0.0:
		s.look_t = 0.5
		if not _open_sea(s.c + Vector3(-sin(s.aim), 0, -cos(s.aim)) * 16.0):
			for d in [0.7, -0.7, 1.4, -1.4, 2.2, -2.2, PI]:
				var y: float = s.aim + float(d)
				if _open_sea(s.c + Vector3(-sin(y), 0, -cos(y)) * 16.0):
					s.aim = y
					break
	s.yaw = lerp_angle(s.yaw, s.aim, minf(1.0, dt * 0.6))
	var sp := s.speed * (1.6 if s.hurry > 0.0 else 1.0)
	var fw := Vector3(-sin(s.yaw), 0.0, -cos(s.yaw))
	s.c += fw * sp * dt
	var wv := _wv()
	var vis := _seen(s.c, 8.0, 220.0)
	var hb := Basis(Vector3.UP, s.yaw)
	var b: Batch = _b[DOLPHIN]
	var surf := (WaterMap.LEVEL + wv.height_at(s.c) if wv else WaterMap.LEVEL) if vis else 0.0  # (once a pod: dear to work out)
	for i in s.n:
		s.cyc[i] += dt / s.dur[i]
		if s.cyc[i] >= 1.0:
			s.cyc[i] -= 1.0
			s.dur[i] = rng.randf_range(2.8, 4.2)
			s.leap[i] = 1 if rng.randf() < 0.1 else 0
		s.beat[i] += dt * TAU * (1.2 + sp * 0.12)
		var q := _dolphin_at(s, hb, i)
		var y := _breath_y(s.cyc[i], s.leap[i] == 1)
		# a splash as it breaks the surface (a big one, leaping) and as it goes back in
		var top := y + 0.2 * s.size[i]
		if vis and (signf(top) != signf(s.was[i])):
			var big := s.leap[i] == 1
			if wv and (big or top > 0.0):
				wv.foam(q, 1.2 if big else 0.55, 1.8 if big else 1.0, WaterView.RING)
			if big and top < 0.0:
				_call("splash", q, -4.0, rng.randf_range(0.85, 1.1), true)
		s.was[i] = top
		if not vis:
			continue
		q.y = surf + y
		var pitch := atan2((_breath_y(s.cyc[i] + 0.01, s.leap[i] == 1) - y) / (0.01 * s.dur[i]), sp)
		var bas := Basis.from_euler(Vector3(pitch, s.yaw, sin(s.beat[i] * 0.3 + i) * 0.08))
		b.put(q, bas, s.size[i], Color(fmod(s.beat[i] / TAU, 1.0), C_DOLPHIN / 8.0, 0.09, 1.0))


## Where dolphin i is (on the surface's plane): its place in the pod, which it
## doesn't keep to exactly - they weave in and out and change places, a calf
## keeping close by its mother.
func _dolphin_at(s: Pod, hb: Basis, i: int) -> Vector3:
	var w := 0.35 if s.size[i] < 0.7 else 1.0
	return s.c + hb * (s.off[i] + Vector3(sin(t * 0.31 + i * 2.3) * 1.3, 0.0, sin(t * 0.23 + i * 1.7) * 1.8) * w)


## A dolphin's height against the surface (its middle) through a breath: up
## through the surface in an arc, the back and fin showing (clear of the water
## altogether in a leap), then down and along underneath.
static func _breath_y(s: float, leap: bool) -> float:
	s = fmod(s, 1.0)
	var up := LEAP if leap else BREATH
	if s < up:
		return -0.75 + (2.9 if leap else 0.72) * sin(PI * s / up)
	return -0.75 - 0.8 * sin(PI * (s - up) / (1.0 - up))


func _spawn_pod(s: Pod) -> void:
	if world.water.coast.is_empty():
		return
	for k in 10:
		var q := _around(0.15, 1.0)
		if not _open_sea(q):
			continue
		s.c = q
		s.n = rng.randi_range(2, 5)
		s.off.resize(s.n)
		s.cyc.resize(s.n)
		s.dur.resize(s.n)
		s.beat.resize(s.n)
		s.was.resize(s.n)
		s.size.resize(s.n)
		s.leap.resize(s.n)
		var base := rng.randf()
		for i in s.n:
			s.off[i] = Vector3(rng.randf_range(-4.0, 4.0), 0.0, rng.randf_range(-3.0, 5.0))
			s.cyc[i] = fmod(base + rng.randf_range(0.0, 0.2), 1.0)  # (they tend to come up together)
			s.dur[i] = rng.randf_range(2.8, 4.2)
			s.beat[i] = rng.randf() * TAU
			s.was[i] = -1.0
			s.leap[i] = 0
			s.size[i] = rng.randf_range(0.85, 1.1)
		if s.n >= 4:
			s.size[s.n - 1] = 0.6  # a calf
			s.off[s.n - 1] = s.off[0] + Vector3(1.2, 0.0, 0.6)
		s.yaw = rng.randf() * TAU
		s.aim = s.yaw
		s.speed = rng.randf_range(3.5, 5.5)
		s.on = true
		return


# --- shot, blown up, dead ---------------------------------------------------------------------

## A round's flight from a to b (Fx calls this for every shot): a bird or a
## beast it passes through dies - only for the eye: the round flies on as it
## would have - and everything it cracks past, or strikes the ground near,
## takes fright.
func shot(a: Vector3, b: Vector3) -> void:
	if level <= 0 or _cam == null:
		return
	var t0 := Time.get_ticks_usec()
	_shot(a, b)
	_cost(t0)


## What it costs goes in the performance overlay (and FL_DEBUG_WILDLIFE's report).
func _cost(t0: int) -> void:
	world.vp("wildlife", t0)
	if _dbg:
		_dbg_us += Time.get_ticks_usec() - t0


func _shot(a: Vector3, b: Vector3) -> void:
	var ab := b - a
	var ll := ab.length_squared()
	if ll < 0.01 or _seg_d2(Vector3(a.x, 0, a.z), Vector3(ab.x, 0, ab.z), maxf(ab.x * ab.x + ab.z * ab.z, 0.0001), Vector3(focus.x, 0, focus.z)) > pow(reach + 20.0, 2.0):
		return
	var dir := ab / sqrt(ll)
	for g in 2:
		for f: Flock in (_flocks if g == 0 else _ducks):
			if not f.on:
				continue
			var mid := f.c if f.air else Vector3(f.c.x, f.gy, f.c.z)
			var d2 := _seg_d2(a, ab, ll, mid)
			if d2 > 10.0 * 10.0 and _d2(b, mid) > 12.0 * 12.0:
				continue
			var mesh := DUCK if f.duck else SONG
			var hr: float = HIT_R[mesh] * f.sz
			for i in range(f.n - 1, -1, -1):
				var q := f.p[i] if f.air else Vector3(f.p[i].x, f.gy + REST_Y[mesh] * f.sz, f.p[i].z)
				if _seg_d2(a, ab, ll, q) < hr * hr:
					_kill_bird(f, i, dir)
			if f.on and not f.air:
				_fright("ducks" if f.duck else "birds", "round")
				_take_off(f, a + ab * _seg_t(a, ab, ll, mid))
	for g in 2:
		for s: Soarer in (_soarers if g == 0 else _bats):
			if not s.on:
				continue
			var d2 := _seg_d2(a, ab, ll, s.p)
			var mesh := SONG if s.kind == BAT else BIG
			var hr: float = HIT_R[mesh] * float(SOAR_SIZE[s.kind])
			if d2 < hr * hr:
				_kill(mesh, s.p, Vector3(-sin(s.hd), 0.0, -cos(s.hd)) * 6.0 + dir * 2.0, s.hd, SOAR_SIZE[s.kind], Color(0.62, s.kind / 8.0, 0.35, 0.0), FEATHER[s.kind])
				s.on = false
			elif d2 < 12.0 * 12.0 and s.scared <= 0.0:
				_scare(s, a + ab * _seg_t(a, ab, ll, s.p))
	for r: Runner in _runners:
		if not r.on:
			continue
		var mesh := HARE if r.hare else RAT
		var q := r.p + Vector3(0.0, REST_Y[mesh], 0.0)
		var d2 := _seg_d2(a, ab, ll, q)
		if d2 < HIT_R[mesh] * HIT_R[mesh]:
			_kill(mesh, q, dir * 1.5 + Vector3(0.0, 1.5, 0.0), r.yaw, 1.0, Color(0.0, (C_HARE if r.hare else C_RAT) / 8.0, 0.0, 0.0))
			r.on = false
		elif r.state != Runner.FLEE and (d2 < 6.0 * 6.0 or _d2(b, r.p) < 8.0 * 8.0):
			_fright("hare" if r.hare else "rat", "round")
			_flee(r, b)
	for c: Crab in _crabs:
		if not c.on:
			continue
		var cq := c.p + Vector3(0.0, REST_Y[CRAB], 0.0)
		var cd2 := _seg_d2(a, ab, ll, cq)
		if cd2 < HIT_R[CRAB] * HIT_R[CRAB] * c.size * c.size:
			_kill(CRAB, cq, dir * 1.5 + Vector3(0.0, 1.5, 0.0), c.yaw, c.size, Color(0.0, C_CRAB / 8.0, 0.0, 1.0))
			c.on = false
		elif c.state != Crab.FLEE and (cd2 < 4.0 * 4.0 or _d2(b, c.p) < 6.0 * 6.0):
			_fright("crab", "round")
			_crab_flee(c)
	for h: Herd in _herds:
		if not h.on or _seg_d2(a, ab, ll, h.c) > 30.0 * 30.0 and _d2(b, h.c) > 30.0 * 30.0:
			continue
		var by: float = BACK_Y[h.kind - DEER]
		for i in range(h.n - 1, -1, -1):
			var s := h.sz[i]
			var q := Vector3(h.p[i].x, _gy(h.p[i]) + by * s * 0.8, h.p[i].z)
			var fw := Vector3(-sin(h.yaw[i]), 0.0, -cos(h.yaw[i])) * 0.42 * s
			var hr: float = HIT_R[h.kind] * s
			for k in 3:
				if _seg_d2(a, ab, ll, q + fw * (k - 1)) < hr * hr:
					_kill_beast(h, i, dir * 1.2 + Vector3(0.0, 0.6, 0.0))
					break
		if h.on and h.mode != Herd.FLEE:
			_fright(BEAST_NAME[h.kind - DEER], "round")
			_bolt(h, b)
	# into the water: a fish right under where it struck, and a dolphin at the surface
	var wet: bool = world.water.wet_at(b) and b.y < 0.3
	for sc: School in _schools:
		if not sc.on or not wet or _d2(sc.c, b) > 6.0 * 6.0:
			continue
		for i in range(sc.n - 1, -1, -1):
			var q := sc.p[i]
			if _d2(q, b) < pow(0.45 * sc.sz, 2.0):
				q.y = _surf(q) - sc.depth[i]
				_kill(FISH, q, Vector3.ZERO, sc.fy[i], sc.sz, Color(0.0, (C_SEAFISH if sc.sea else C_FISH) / 8.0, 0.0, 0.0))
				sc.remove(i)
		if sc.on:
			_dart(sc, b)
	for pd: Pod in _pods:
		if not pd.on or _d2(pd.c, b) > 15.0 * 15.0 and _seg_d2(a, ab, ll, pd.c) > 15.0 * 15.0:
			continue
		var hb := Basis(Vector3.UP, pd.yaw)
		for i in range(pd.n - 1, -1, -1):
			var y := _breath_y(pd.cyc[i], pd.leap[i] == 1)
			if y < -0.5:
				continue  # (under the water: the round never gets to it)
			var q := _dolphin_at(pd, hb, i)
			q.y = _surf(q) + y
			var hr: float = HIT_R[DOLPHIN] * pd.size[i]
			if _seg_d2(a, ab, ll, q) < hr * hr:
				_kill(DOLPHIN, q, Vector3.ZERO, pd.yaw, pd.size[i], Color(0.0, C_DOLPHIN / 8.0, 0.0, 1.0))
				pd.remove(i)
		if pd.on:
			pd.aim = _yaw_away(pd.c, b)
			pd.hurry = 6.0


## A shell, a bomb, a grenade at p (Fx calls this, `size` as it's drawn): what's
## close is killed and thrown; in the water, the fish near it are stunned and
## float up. (startle() then sends everything further off running.)
func blast(p: Vector3, size: float) -> void:
	if level <= 0 or _cam == null or _d2(p, focus) > pow(reach + 30.0, 2.0):
		return
	var t0 := Time.get_ticks_usec()
	_blast(p, size)
	_cost(t0)


func _blast(p: Vector3, size: float) -> void:
	var kr := 1.5 + 2.5 * size
	var kr2 := kr * kr
	for g in 2:
		for f: Flock in (_flocks if g == 0 else _ducks):
			if not f.on or _d2(f.c, p) > pow(kr + 6.0, 2.0):
				continue
			for i in range(f.n - 1, -1, -1):
				var q := f.p[i] if f.air else Vector3(f.p[i].x, f.gy, f.p[i].z)
				if q.distance_squared_to(p) < kr2:
					_kill_bird(f, i, (q - p).normalized(), (q - p).normalized() * (4.0 + 5.0 * size) + Vector3(0.0, 3.0 + 3.0 * size, 0.0))
	for g in 2:
		for s: Soarer in (_soarers if g == 0 else _bats):
			if s.on and s.p.distance_squared_to(p) < kr2 * 1.5:
				var mesh := SONG if s.kind == BAT else BIG
				_kill(mesh, s.p, (s.p - p).normalized() * 6.0, s.hd, SOAR_SIZE[s.kind], Color(0.62, s.kind / 8.0, 0.35, 0.0), FEATHER[s.kind])
				s.on = false
	for r: Runner in _runners:
		if r.on and _d2(r.p, p) < kr2:
			var mesh := HARE if r.hare else RAT
			var away := r.p - p
			away.y = 0.0
			_kill(mesh, r.p + Vector3(0.0, REST_Y[mesh], 0.0), away.normalized() * (3.0 + 4.0 * size) + Vector3(0.0, 3.0 + 2.0 * size, 0.0), r.yaw, 1.0,
				Color(0.0, (C_HARE if r.hare else C_RAT) / 8.0, 0.0, 0.0))
			r.on = false
	for c: Crab in _crabs:
		if c.on and _d2(c.p, p) < kr2:
			var flung := c.p - p
			flung.y = 0.0
			_kill(CRAB, c.p + Vector3(0.0, REST_Y[CRAB], 0.0), flung.normalized() * (3.0 + 4.0 * size) + Vector3(0.0, 3.0 + 2.0 * size, 0.0), c.yaw, c.size,
				Color(0.0, C_CRAB / 8.0, 0.0, 1.0))
			c.on = false
	for h: Herd in _herds:
		if not h.on or _d2(h.c, p) > pow(kr + 15.0, 2.0):
			continue
		for i in range(h.n - 1, -1, -1):
			if _d2(h.p[i], p) < kr2 * 1.2:
				var away := h.p[i] - p
				away.y = 0.0
				_kill_beast(h, i, away.normalized() * (1.0 + 1.5 * size) + Vector3(0.0, 1.0 + size, 0.0))
	if world.water.wet_at(p) and p.y < 1.0:
		var fr := 3.0 + 6.0 * size
		for sc: School in _schools:
			if not sc.on or _d2(sc.c, p) > pow(fr + 3.0, 2.0):
				continue
			for i in range(sc.n - 1, -1, -1):
				var q := sc.p[i]
				if _d2(q, p) < fr * fr:
					q.y = _surf(q) - sc.depth[i]
					_kill(FISH, q, Vector3.ZERO, sc.fy[i] + rng.randf_range(-1, 1), sc.sz, Color(0.0, (C_SEAFISH if sc.sea else C_FISH) / 8.0, 0.0, 0.0))
					sc.remove(i)
		for pd: Pod in _pods:
			if not pd.on:
				continue
			var hb := Basis(Vector3.UP, pd.yaw)
			for i in range(pd.n - 1, -1, -1):
				var q := _dolphin_at(pd, hb, i)
				if _d2(q, p) < pow(1.5 + 2.0 * size, 2.0):
					q.y = _surf(q) + _breath_y(pd.cyc[i], pd.leap[i] == 1)
					_kill(DOLPHIN, q, Vector3.ZERO, pd.yaw, pd.size[i], Color(0.0, C_DOLPHIN / 8.0, 0.0, 1.0))
					pd.remove(i)


## A grass fire at p (Fx calls this): everything keeps clear of it while it burns.
func fire(p: Vector3, r: float, secs: float) -> void:
	if level <= 0:
		return
	_fires.append([p, t + secs])
	startle(p, r + 20.0)


func _kill_bird(f: Flock, i: int, dir: Vector3, thrown := Vector3.INF) -> void:
	var mesh := DUCK if f.duck else SONG
	var q := f.p[i] if f.air else Vector3(f.p[i].x, f.gy + REST_Y[mesh] * f.sz, f.p[i].z)
	var v := thrown
	if v.x == INF:
		# shot: out of the air with the way it was flying; on the ground, knocked over
		v = Vector3(-sin(f.hd) * f.speed * 0.5, f.vy, -cos(f.hd) * f.speed * 0.5) if f.air else dir * 0.6 + Vector3(0.0, 0.8, 0.0)
	var sp: int = int(f.sp[i] * 8.0 + 0.5)
	_kill(mesh, q, v, f.yaw[i] if not f.air else f.hd, f.sz, Color(0.62, f.sp[i], 0.35, 0.0), FEATHER[sp])
	f.remove(i)


## Something killed at p, moving at v: a puff of blood (and feathers, from a
## bird), the rest nearby take fright, and the body falls and lies there.
func _kill(mesh: int, p: Vector3, v: Vector3, yaw: float, sz: float, c: Color, feather := Color(0, 0, 0, 0)) -> void:
	_fright(["bird", "crow", "duck", "rat", "hare", "fish", "dolphin", "deer", "coyote", "bear"][mesh], "killed")
	var k := Carcass.new()
	k.b = mesh
	k.p = p
	k.v = v
	k.yaw = yaw
	k.sz = sz
	k.c = c
	k.side = 1.0 if rng.randf() < 0.5 else -1.0
	k.tumble = rng.randf_range(4.0, 9.0) if v.length() > 2.0 and mesh < DEER else 0.0  # (a deer doesn't cartwheel)
	k.water = mesh == FISH or mesh == DOLPHIN or (world.water.wet_at(p) and world.terrain.deform_at(p) < WaterMap.LEVEL - 0.1)
	if _dead.size() >= DEAD_MAX:
		# room for it: the oldest out of sight goes (the oldest of all if none is)
		var gone := 0
		for i in _dead.size():
			if _unseen((_dead[i] as Carcass).p, 60.0):
				gone = i
				break
		_dead.remove_at(gone)
	_dead.append(k)
	var g: GunFx = world.fx.gunfx if world.fx else null
	if g and cam_pos.distance_to(p) < 130.0 and mesh != FISH:
		var s := sqrt(sz) * (2.0 if mesh == DOLPHIN or mesh >= DEER else (1.0 if mesh == BIG or mesh == DUCK or mesh == HARE else 0.6))
		g.puff(p, v * 0.2 + Vector3(0.0, 0.4, 0.0), 0.02 * s, 0.14 * s, 0.35, Color(0.3, 0.03, 0.02, 0.6), 8.0, 0.0, 1.0, 0.2)
		if feather.a > 0.0:
			for i in int(4 + 6 * s):
				var fv := Vector3(rng.randf_range(-1, 1), rng.randf_range(0.2, 1.2), rng.randf_range(-1, 1)) * rng.randf_range(0.8, 2.2) + v * 0.15
				var fl := rng.randf_range(0.025, 0.045) * s
				g.chunk(p, fv, Vector3(fl * 0.6, fl * 0.06, fl), rng.randf_range(6.0, 10.0), feather * rng.randf_range(0.85, 1.15), _gy(p), 5.0, 3.6)
	if mesh == RAT and cam_pos.distance_to(p) < 35.0:
		_call("squeak", p, -9.0, rng.randf_range(1.1, 1.3), true)
	startle(p, 14.0)


## A dead creature: falling (a bird out of the air, something thrown by a
## blast), or floating up (a fish), then lying where it came down (afloat, if
## that's the water) until it's been out of sight a good while.
class Carcass:
	var b := 0  # which mesh
	var p := Vector3.ZERO
	var v := Vector3.ZERO
	var yaw := 0.0
	var side := 1.0  # which side it lies on
	var tumble := 0.0  # how fast it turns over as it falls
	var spin := 0.0
	var sz := 1.0
	var c := Color()  # what its shader draws it by
	var water := false
	var sy := WaterMap.LEVEL  # the surface it floats on
	var down := false
	var lain := 0.0


func _carcasses(dt: float) -> void:
	for i in range(_dead.size() - 1, -1, -1):
		var k: Carcass = _dead[i]
		var rest: float = REST_Y[k.b] * k.sz
		if not k.down:
			var lo := _surf(k.p) + rest if k.water else _gy(k.p) + rest
			if k.water and k.p.y < lo:
				# (underwater: it floats up)
				k.p.y = minf(lo, k.p.y + dt * 0.5)
				k.p += Vector3(k.v.x, 0.0, k.v.z) * dt
				k.v *= 1.0 - minf(1.0, dt * 2.0)
				if k.p.y >= lo:
					k.down = true
					k.sy = lo - rest
			else:
				k.v.y -= 9.8 * dt
				k.v *= 1.0 - minf(1.0, dt * (0.9 if k.b == SONG else 0.3))  # (a small bird's wings and feathers drag)
				k.p += k.v * dt
				k.spin += k.tumble * dt
				if k.p.y <= lo:
					k.water = k.water or (world.water.wet_at(k.p) and world.terrain.deform_at(k.p) < WaterMap.LEVEL - 0.1)
					k.sy = _surf(k.p)
					k.p.y = k.sy + rest if k.water else lo
					k.down = true
					if k.water and _wv() and cam_pos.distance_to(k.p) < 90.0:
						_wv().foam(k.p, 0.3 + 0.3 * k.sz, 1.2, WaterView.RING)
		else:
			k.lain += dt
			if k.water:
				if (_frame + i) % 3 == 0 and _seen(k.p, 1.0, 160.0):
					k.sy = _surf(k.p)  # (the swell is dear to work out: now and then, and only when it shows)
				k.p.y = k.sy + rest + 0.01 * sin(t * 1.3 + i)
				k.yaw += sin(t * 0.2 + i) * 0.03 * dt
			if (k.lain > DEAD_LIFE or _d2(k.p, focus) > pow(reach * 1.5, 2.0)) and _unseen(k.p, 60.0):
				_dead.remove_at(i)
				continue
		if not _seen(k.p, 1.0, 160.0):
			continue
		var roll: float = REST_ROLL[k.b] * k.side
		var bas := Basis.from_euler(Vector3(k.spin, k.yaw, roll + k.spin * 0.7)) if not k.down else Basis.from_euler(Vector3(0.0, k.yaw, roll))
		(_b[k.b] as Batch).put(k.p, bas, k.sz, k.c)


static func _seg_t(a: Vector3, ab: Vector3, ll: float, p: Vector3) -> float:
	return clampf((p - a).dot(ab) / ll, 0.0, 1.0)


## How far (squared) p is from the segment from a along ab (ll: its length squared).
static func _seg_d2(a: Vector3, ab: Vector3, ll: float, p: Vector3) -> float:
	return (a + ab * _seg_t(a, ab, ll, p)).distance_squared_to(p)


# --- where things are ----------------------------------------------------------------------------

## (FL_DEBUG_WILDLIFE) Counts a fright (or a death): what, and at what.
func _fright(what: String, at: String) -> void:
	if not _dbg:
		return
	var k := what + "@" + at
	_dbg_fright[k] = int(_dbg_fright.get(k, 0)) + 1


## A group that isn't about yet looks for somewhere to appear, now and then
## (not every frame: where there's no water or no town, it would find none
## every frame).
func _appear(g: Object, spawn: Callable, dt: float) -> void:
	g.wait -= dt
	if not g.want or g.wait > 0.0 or not _can_spawn():
		return
	spawn.call(g)
	if not g.on and g.wait <= 0.0:
		g.wait = rng.randf_range(1.5, 3.0)

func _can_spawn() -> bool:
	if _first:
		return true
	_spawns += 1
	return _spawns <= 3


static func _d2(a: Vector3, b: Vector3) -> float:
	var dx := a.x - b.x
	var dz := a.z - b.z
	return dx * dx + dz * dz


static func _yaw_away(p: Vector3, from_p: Vector3) -> float:
	var d := p - from_p
	if Vector2(d.x, d.z).length() < 0.01:
		return 0.0
	return atan2(-d.x, -d.z)


## A random spot round the camera's focus, from lo to hi of the way out.
func _around(lo: float, hi: float) -> Vector3:
	var a := rng.randf() * TAU
	var d := reach * sqrt(rng.randf_range(lo * lo, hi * hi))
	var lim := MapDims.HALF - 4.0
	return Vector3(clampf(focus.x + cos(a) * d, -lim, lim), 0.0, clampf(focus.z + sin(a) * d, -lim, lim))


## In the camera's view (give or take `pad` metres) and near enough to make
## out: worth drawing. A group is checked as one, so it's a few calls a group,
## not one a creature.
func _seen(p: Vector3, pad: float, far: float) -> bool:
	if cam_pos.distance_squared_to(p) > far * far:
		return false
	for pl in _planes:
		if pl.distance_to(p) > pad:
			return false
	return true


## Somewhere a creature can appear (or vanish) without the player seeing it:
## off the screen, or too far off to make out.
func _unseen(p: Vector3, far: float) -> bool:
	return _first or cam_pos.distance_squared_to(p) > far * far or not _cam.is_position_in_frustum(p)


func _in_map(p: Vector3) -> bool:
	var lim := MapDims.HALF - 2.0
	return absf(p.x) < lim and absf(p.z) < lim


func _solid(p: Vector3) -> bool:
	return _in_map(p) and world.terrain.solid[world.terrain.idx_of(p)] > 0


func _gy(p: Vector3) -> float:
	return world.terrain.deform_at(p)


func _wv() -> WaterView:
	return world.atmo.water_view if world.atmo else null


## The water's surface at p (the swell lifts it at sea).
func _surf(p: Vector3) -> float:
	var wv := _wv()
	return WaterMap.LEVEL + (wv.height_at(p) if wv else 0.0)


## Open ground small birds come down on to feed.
func _field(p: Vector3) -> bool:
	if not _in_map(p) or _solid(p):
		return false
	var k := world.terrain.kind_at(p)
	return k == TerrainMap.GROUND or k == TerrainMap.MUD or k == TerrainMap.CRATER


## Where small birds come down to feed, and rats run: ground the grass won't
## hide them in (roads, yards, pavements, mud, shell holes).
func _feeding(p: Vector3) -> bool:
	if not _in_map(p) or _solid(p) or world.water.on_deck(p):
		return false
	var k := world.terrain.kind_at(p)
	if k == TerrainMap.WATER or k == TerrainMap.SHALLOW or k == TerrainMap.TRENCH:
		return false
	if k == TerrainMap.ROAD or k == TerrainMap.MUD or k == TerrainMap.CRATER or k == TerrainMap.RUBBLE:
		return true
	var g: Grass = world.atmo.grass
	return g == null or g.bare(p) or world.atmo.grass_amount(p) < 0.15


## Water deep enough for a fish to keep under.
func _fish_water(p: Vector3) -> bool:
	if not _in_map(p):
		return false
	var b: int = world.terrain.base[world.terrain.idx_of(p)]
	return (b == TerrainMap.WATER or b == TerrainMap.SHALLOW) and world.terrain.deform_at(p) < WaterMap.LEVEL - 0.7


func _sea(p: Vector3) -> bool:
	return not world.water.coast.is_empty() and p.x > world.water.coast_x(p.z) - 6.0


## The open sea, well off the beach: dolphins' water.
func _open_sea(p: Vector3) -> bool:
	if not _in_map(p) or world.water.coast.is_empty() or p.x < world.water.coast_x(p.z) + 22.0:
		return false
	return world.terrain.base[world.terrain.idx_of(p)] == TerrainMap.WATER


## Ponds and rivers, off the bank: ducks.
func _fresh(p: Vector3) -> bool:
	if not _in_map(p) or _sea(p):
		return false
	var b: int = world.terrain.base[world.terrain.idx_of(p)]
	return (b == TerrainMap.WATER or b == TerrainMap.SHALLOW) and world.terrain.deform_at(p) < WaterMap.LEVEL - 0.2


## A bird's song, a cry, a splash: heard on the ambience, and only now and
## then (`always`: a flock going up, a splash, which happen when they happen).
func _call(sname: String, p: Vector3, vol_db: float, pitch: float, always := false) -> void:
	if not always:
		if _call_t > 0.0:
			return
		_call_t = rng.randf_range(1.0, 3.0)
	Sfx.play(sname, p, vol_db, pitch, &"Ambience")


# --- drawing -------------------------------------------------------------------------------------

## All of one kind of creature, written into its MultiMesh's buffer each frame
## and uploaded in one go, however many there are.
class Batch:
	## Where the camera is (set each frame), and how far each level of detail
	## holds, as a share of the usual (the Detail distance setting); a level to
	## draw everything at instead, for a look at one (-1: by distance).
	static var eye := Vector3.ZERO
	static var reach := 1.0
	static var force := -1
	var levels: Array[Level] = []
	var mi: Array[MultiMeshInstance3D] = []
	var len_ := 1.0

	func _init(meshes: Array, mats: Array, size: int, length: float) -> void:
		len_ = length
		for lv in meshes.size():
			var l := Level.new(meshes[lv], mats[lv], size)
			levels.append(l)
			mi.append(l.mi)

	## One creature: where, its turn, its size, and what the shader animates it
	## by; drawn at the level of detail its distance from the camera, for its
	## size, calls for.
	func put(o: Vector3, b: Basis, s: float, c: Color) -> void:
		var lv := force
		if lv < 0:
			var l := len_ * s * Batch.reach
			var d2 := o.distance_squared_to(Batch.eye)
			lv = 0 if d2 < l * l * (LOD_NEAR * LOD_NEAR) else (1 if d2 < l * l * (LOD_MID * LOD_MID) else 2)
		levels[mini(lv, levels.size() - 1)].put(o, b, s, c)

	func put_at(lv: int, o: Vector3, b: Basis, s: float, c: Color) -> void:
		levels[lv].put(o, b, s, c)

	func flush() -> void:
		for l in levels:
			l.flush()

	func clear() -> void:
		for l in levels:
			l.clear()

	func drawn() -> int:
		var k := 0
		for l in levels:
			k += l.mm.visible_instance_count
		return k


## One level of detail of one kind: a MultiMesh written in one go a frame.
class Level:
	var mm := MultiMesh.new()
	var mi := MultiMeshInstance3D.new()
	var buf := PackedFloat32Array()
	var n := 0
	var cap := 0

	func _init(mesh: Mesh, mat: Material, size: int) -> void:
		cap = size
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_custom_data = true
		mm.mesh = mesh
		mm.instance_count = size
		mm.visible_instance_count = 0
		# (they're all round the camera: never culled as a whole)
		mm.custom_aabb = AABB(Vector3(-MapDims.HALF - 400.0, -20.0, -MapDims.HALF - 400.0), Vector3(MapDims.N + 800.0, 200.0, MapDims.N + 800.0))
		buf.resize(size * 16)
		mi.multimesh = mm
		mi.material_override = mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	func put(o: Vector3, b: Basis, s: float, c: Color) -> void:
		if n >= cap:
			return
		var i := n * 16
		buf[i] = b.x.x * s
		buf[i + 1] = b.y.x * s
		buf[i + 2] = b.z.x * s
		buf[i + 3] = o.x
		buf[i + 4] = b.x.y * s
		buf[i + 5] = b.y.y * s
		buf[i + 6] = b.z.y * s
		buf[i + 7] = o.y
		buf[i + 8] = b.x.z * s
		buf[i + 9] = b.y.z * s
		buf[i + 10] = b.z.z * s
		buf[i + 11] = o.z
		buf[i + 12] = c.r
		buf[i + 13] = c.g
		buf[i + 14] = c.b
		buf[i + 15] = c.a
		n += 1

	func flush() -> void:
		if n > 0:
			mm.buffer = buf
		if mm.visible_instance_count != n:
			mm.visible_instance_count = n
		n = 0

	func clear() -> void:
		n = 0
		mm.visible_instance_count = 0


# --- the models (forward is -z, up +y). UV2 carries x: how much that point
# moves (1 on a wing; how far down the tail), y: the part (/ 8); UV x how far
# out along a wing from the shoulder. (Not the vertex colour: the browser
# build's renderer multiplies that by an instance colour these MultiMeshes
# don't have, and it comes out black.) ---------------------------------------------------

## A body lofted along z through cross-sections [z, half width, half height,
## middle's height], each an ellipse `seg` points round (front to back, a
## section of size 0 closing each end). Above the middle is `top`, below it
## `under`; from z = bend.x back to bend.y the bend weight grows 0 -> 1.
static func _loft(st: SurfaceTool, secs: Array, seg: int, top: int, under: int, bend := Vector2(INF, INF), flag := 0.0, uvx := 0.0) -> void:
	seg = maxi(4, int(seg * [1.0, 0.75, 0.5][_lod]))
	var rings: Array = []
	for si in secs.size():
		var s: Array = secs[si]
		var prv: Array = secs[maxi(si - 1, 0)]
		var nxt: Array = secs[mini(si + 1, secs.size() - 1)]
		var dz := float(nxt[0]) - float(prv[0])
		var slope := ((float(nxt[1]) + float(nxt[2])) - (float(prv[1]) + float(prv[2]))) * 0.5 / dz if absf(dz) > 1e-5 else 0.0
		var z := float(s[0])
		var w := 0.0
		if bend.x != INF:
			w = pow(clampf((z - bend.x) / (bend.y - bend.x), 0.0, 1.0), 1.6)
		var ring: Array = []
		for k in seg:
			var a := TAU * k / seg
			var ca := cos(a)
			var sa := sin(a)
			var v := Vector3(ca * float(s[1]), float(s[3]) + sa * float(s[2]), z)
			var nrm := Vector3(ca * maxf(float(s[2]), 1e-4), sa * maxf(float(s[1]), 1e-4), 0.0).normalized()
			nrm.z = -slope
			ring.append([v, nrm.normalized(), Vector2(w if flag == 0.0 else flag, float(top if sa >= -0.15 else under) / 8.0)])
		rings.append(ring)
	for si in rings.size() - 1:
		var r0: Array = rings[si]
		var r1: Array = rings[si + 1]
		for k in seg:
			var k2 := (k + 1) % seg
			for v in [r0[k], r1[k], r1[k2], r0[k], r1[k2], r0[k2]]:
				st.set_uv(Vector2(uvx, 0.0))
				st.set_uv2(v[2])
				st.set_normal(v[1])
				st.add_vertex(v[0])


## A flat triangle (both sides drawn), each corner [point, part, weight]. A
## wing's (shoulder >= 0) carries how far out from the shoulder each corner
## is, which folding it draws in by.
static func _flat(st: SurfaceTool, pts: Array, nrm: Vector3, shoulder := -1.0) -> void:
	for v in pts:
		st.set_uv(Vector2(maxf(absf((v[0] as Vector3).x) - shoulder, 0.0) if shoulder >= 0.0 else 0.0, 0.0))
		st.set_uv2(Vector2(float(v[2]), float(v[1]) / 8.0))
		st.set_normal(nrm)
		st.add_vertex(v[0])


## A tapered round stick from a to b (legs, necks, ears), with a UV at each
## end: six-sided but smooth-shaded, so it reads as round, each end closed
## with a shallow dome.
static func _stick(st: SurfaceTool, a: Vector3, b: Vector3, r0: float, r1: float, pa: int, pb: int, w := 0.0, ua := Vector2.ZERO, ub := Vector2.ZERO) -> void:
	var ax := (b - a).normalized()
	var side := ax.cross(Vector3.FORWARD if absf(ax.dot(Vector3.FORWARD)) < 0.9 else Vector3.RIGHT).normalized()
	var up := side.cross(ax).normalized()
	var sides: int = [6, 4, 3][_lod]
	var dirs: Array[Vector3] = []
	for k in sides:
		var ang := TAU * k / sides
		dirs.append(side * cos(ang) + up * sin(ang))
	for k in sides:
		var d0 := dirs[k]
		var d1 := dirs[(k + 1) % sides]
		var quad := [[a + d0 * r0, pa, ua, d0], [b + d0 * r1, pb, ub, d0], [b + d1 * r1, pb, ub, d1], [a + d0 * r0, pa, ua, d0], [b + d1 * r1, pb, ub, d1], [a + d1 * r0, pa, ua, d1]]
		for q in quad:
			st.set_uv(q[2])
			st.set_uv2(Vector2(w, float(q[1]) / 8.0))
			st.set_normal(q[3])
			st.add_vertex(q[0])
	# the ends
	for e in [[b, r1, pb, ax, ub], [a, r0, pa, -ax, ua]]:
		var c: Vector3 = e[0]
		var r: float = e[1]
		var out: Vector3 = e[3]
		var tip := c + out * r * 0.45
		for k in sides:
			for v in [[c + dirs[k] * r, dirs[k]], [c + dirs[(k + 1) % sides] * r, dirs[(k + 1) % sides]], [tip, out]]:
				st.set_uv(e[4])
				st.set_uv2(Vector2(w, float(e[2]) / 8.0))
				st.set_normal(((v[1] as Vector3) + out).normalized())
				st.add_vertex(v[0])


## A bird: its length, body half-width, wingspan and the wing's chord, the
## head's radius, the bill's length, where the head sits (forward of the
## breast, above the middle), the tail's length, and how high the body rides
## (a duck sits in the water), and how long its legs show (it stands on them,
## the body that much off the ground; in the air the shader draws them up).
static func _bird_mesh(ln: float, bw: float, span: float, chord: float, head: float, bill: float, neck: Vector2, tail: float, lift: float, legs := 0.0) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var h := ln * 0.5
	var y := lift + (bw * 0.9 + legs if legs > 0.0 else 0.0)
	if legs > 0.0:
		# the legs, just behind the middle, and the toes forward along the ground
		# (UV y: how far each point draws up into the body in the air)
		for sx in [1.0, -1.0]:
			var top := Vector3(sx * bw * 0.32, y - bw * 0.6, h * 0.08)
			var ft := Vector3(sx * bw * 0.36, 0.0, h * 0.02)
			var up := Vector2(0.0, legs + bw * 0.3)
			_stick(st, top, ft + Vector3(0.0, bw * 0.06, 0.0), bw * 0.1, bw * 0.08, P_BILL, P_BILL, 0.0, Vector2.ZERO, up)
			if _lod == 0:
				_stick(st, ft + Vector3(0.0, bw * 0.06, 0.0), ft + Vector3(0.0, bw * 0.05, -bw * 0.75), bw * 0.07, bw * 0.05, P_BILL, P_BILL, 0.0, up, up)
	_loft(st, [[-h * 0.62, 0.0, 0.0, y], [-h * 0.52, bw * 0.7, bw * 0.7, y], [-h * 0.22, bw, bw * 0.95, y - bw * 0.05],
		[h * 0.2, bw * 0.86, bw * 0.8, y], [h * 0.55, bw * 0.42, bw * 0.36, y + bw * 0.1], [h * 0.72, 0.0, 0.0, y + bw * 0.16]], 8, P_BACK, P_BELLY)
	var hz := -h * 0.6 - head * 0.4 - neck.x
	var hy := y + neck.y
	if neck.y > head:
		_stick(st, Vector3(0.0, y + bw * 0.4, -h * 0.4), Vector3(0.0, hy - head * 0.3, hz + head * 0.2), bw * 0.42, head * 0.6, P_HEAD, P_HEAD)
	_loft(st, [[hz - head, 0.0, 0.0, hy - head * 0.1], [hz - head * 0.7, head * 0.7, head * 0.68, hy], [hz, head, head, hy],
		[hz + head * 0.7, head * 0.72, head * 0.72, hy], [hz + head, 0.0, 0.0, hy]], 7, P_HEAD, P_HEAD)
	for sx in ([1.0, -1.0] if _lod == 0 else []):
		var e := Vector3(sx * head * 0.8, hy + head * 0.2, hz - head * 0.38)
		_stick(st, e - Vector3(sx * head * 0.08, 0.0, 0.0), e + Vector3(sx * head * 0.1, 0.0, 0.0), head * 0.2, head * 0.17, P_TIP, P_TIP)
	var bz := hz - head * 0.75
	_loft(st, [[bz - bill, 0.0, 0.0, hy - head * 0.22], [bz, head * 0.36, head * 0.22, hy - head * 0.15], [bz + head * 0.3, 0.0, 0.0, hy - head * 0.15]], 5, P_BILL, P_BILL)
	# the tail
	var ty := y + bw * 0.15
	for sx in [1.0, -1.0]:
		_flat(st, [[Vector3(0.0, ty, h * 0.45), P_TIP, 0.0], [Vector3(sx * bw * 0.85, ty, h * 0.5 + tail), P_TIP, 0.0], [Vector3(0.0, ty, h * 0.55 + tail), P_TIP, 0.0]], Vector3.UP)
	# the wings: inner half and outer, swept back to the tip
	var wy := y + bw * 0.45
	for sx in [1.0, -1.0]:
		var rf := Vector3(sx * bw * 0.6, wy, -chord * 0.5)
		var rb := Vector3(sx * bw * 0.6, wy, chord * 0.5)
		var ef := Vector3(sx * span * 0.27, wy, -chord * 0.45)
		var eb := Vector3(sx * span * 0.27, wy, chord * 0.62)
		var tip := Vector3(sx * span * 0.5, wy, chord * 0.2)
		var tb := Vector3(sx * span * 0.45, wy, chord * 0.7)
		for tri in [[[rf, P_WING], [ef, P_WING], [rb, P_WING]], [[ef, P_WING], [eb, P_WING], [rb, P_WING]],
				[[ef, P_WING], [tip, P_TIP], [eb, P_WING]], [[tip, P_TIP], [tb, P_TIP], [eb, P_WING]]]:
			_flat(st, [[tri[0][0], tri[0][1], 1.0], [tri[1][0], tri[1][1], 1.0], [tri[2][0], tri[2][1], 1.0]], Vector3.UP, bw * 0.6)
	return st.commit()


## A brown rat: a long low body, a pointed snout, round ears and a long bare
## tail that swings as it runs.
static func _rat_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	# (up off the ground on its legs: the pointed head, a neck, the body widest
	# over the haunches)
	_loft(st, [[-0.15, 0.0, 0.0, 0.04], [-0.14, 0.01, 0.01, 0.04], [-0.115, 0.02, 0.021, 0.046], [-0.085, 0.027, 0.029, 0.053],
		[-0.06, 0.03, 0.032, 0.056], [-0.03, 0.04, 0.04, 0.06], [0.03, 0.05, 0.048, 0.064], [0.08, 0.048, 0.044, 0.06],
		[0.11, 0.028, 0.028, 0.05], [0.125, 0.0, 0.0, 0.046]], 8, P_BACK, P_BELLY)
	_loft(st, [[-0.158, 0.0, 0.0, 0.04], [-0.15, 0.007, 0.007, 0.04], [-0.143, 0.0, 0.0, 0.04]], 4, P_HEAD, P_HEAD)
	for sx in [1.0, -1.0]:
		_flat(st, [[Vector3(sx * 0.013, 0.07, -0.09), P_HEAD, 0.0], [Vector3(sx * 0.03, 0.092, -0.085), P_HEAD, 0.0], [Vector3(sx * 0.026, 0.068, -0.075), P_HEAD, 0.0]], Vector3(sx, 0.4, 0.0).normalized())
		if _lod == 0:
			_stick(st, Vector3(sx * 0.017, 0.058, -0.112), Vector3(sx * 0.02, 0.058, -0.115), 0.005, 0.0045, P_TIP, P_TIP)
		# the little legs, pink feet forward
		for z in ([-0.06, 0.06] if _lod < 2 else []):
			_stick(st, Vector3(sx * 0.026, 0.04, z), Vector3(sx * 0.03, 0.006, z - 0.012), 0.009, 0.006, P_BACK, P_HEAD)
			_stick(st, Vector3(sx * 0.03, 0.006, z - 0.012), Vector3(sx * 0.031, 0.004, z - 0.03), 0.006, 0.004, P_HEAD, P_HEAD)
	# the tail, as a thin strip
	var n := 7
	for k in n:
		var z0 := 0.11 + 0.2 * k / n
		var z1 := 0.11 + 0.2 * (k + 1) / n
		var w0 := lerpf(0.007, 0.002, float(k) / n)
		var w1 := lerpf(0.007, 0.002, float(k + 1) / n)
		var y0 := lerpf(0.046, 0.008, float(k) / n)
		var y1 := lerpf(0.046, 0.008, float(k + 1) / n)
		var a := float(k) / n
		var b := float(k + 1) / n
		_flat(st, [[Vector3(-w0, y0, z0), P_HEAD, a], [Vector3(w0, y0, z0), P_HEAD, a], [Vector3(w1, y1, z1), P_HEAD, b]], Vector3.UP)
		_flat(st, [[Vector3(-w0, y0, z0), P_HEAD, a], [Vector3(w1, y1, z1), P_HEAD, b], [Vector3(-w1, y1, z1), P_HEAD, b]], Vector3.UP)
	return st.commit()


## A shore crab, a hand's width across: a flat shell widest at the front,
## four walking legs a side out and down, the two claws held in front, eyes on
## short stalks. It faces -z and walks along x; the shader lifts its feet.
static func _crab_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	_loft(st, [[-0.026, 0.0, 0.0, 0.024], [-0.023, 0.03, 0.007, 0.024], [-0.012, 0.04, 0.011, 0.025], [0.004, 0.036, 0.012, 0.025],
		[0.018, 0.026, 0.009, 0.024], [0.025, 0.0, 0.0, 0.023]], 8, P_BACK, P_BELLY)
	for sx in [1.0, -1.0]:
		for k in (4 if _lod < 2 else 2):
			var z := -0.006 + 0.0085 * k * (1.0 if _lod < 2 else 2.0)
			var splay := (k - 1.5) * 0.012
			var knee := Vector3(sx * 0.058, 0.034, z + splay)
			_stick(st, Vector3(sx * 0.03, 0.024, z), knee, 0.0045, 0.0035, P_WING, P_WING, 0.4)
			_stick(st, knee, Vector3(sx * 0.082, 0.0, z + splay * 1.9), 0.0035, 0.0012, P_WING, P_HEAD, 1.0)
		# the claw: an arm out and forward, the pincer turned in across the front
		var elbow := Vector3(sx * 0.046, 0.02, -0.03)
		_stick(st, Vector3(sx * 0.027, 0.022, -0.018), elbow, 0.006, 0.0065, P_WING, P_WING)
		_stick(st, elbow, Vector3(sx * 0.024, 0.017, -0.05), 0.0085, 0.003, P_WING, P_HEAD)
		if _lod == 0:
			_stick(st, Vector3(sx * 0.014, 0.032, -0.022), Vector3(sx * 0.016, 0.041, -0.025), 0.0022, 0.003, P_BACK, P_TIP)
	return st.commit()


## A brown hare: a long back, big haunches, long black-tipped ears up and a
## white scut.
static func _hare_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	_loft(st, [[-0.15, 0.0, 0.0, 0.18], [-0.12, 0.05, 0.06, 0.175], [-0.05, 0.075, 0.085, 0.16], [0.05, 0.095, 0.105, 0.155],
		[0.14, 0.1, 0.11, 0.15], [0.2, 0.07, 0.08, 0.14], [0.23, 0.0, 0.0, 0.14]], 8, P_BACK, P_BELLY)
	_loft(st, [[-0.29, 0.0, 0.0, 0.2], [-0.27, 0.025, 0.025, 0.205], [-0.22, 0.05, 0.055, 0.22], [-0.16, 0.05, 0.055, 0.22], [-0.12, 0.044, 0.05, 0.205], [-0.08, 0.0, 0.0, 0.19]], 7, P_BACK, P_BELLY)
	for sx in [1.0, -1.0]:
		if _lod == 0:
			_stick(st, Vector3(sx * 0.045, 0.24, -0.215), Vector3(sx * 0.052, 0.24, -0.225), 0.012, 0.011, P_TIP, P_TIP)
		# the long ears, flat leaves up and back, black at the tips
		var en := Vector3(sx, 0.1, -0.3).normalized()
		var b1 := Vector3(sx * 0.015, 0.25, -0.195)
		var b2 := Vector3(sx * 0.025, 0.26, -0.16)
		var m1 := Vector3(sx * 0.03, 0.37, -0.17)
		var m2 := Vector3(sx * 0.04, 0.36, -0.125)
		var tip := Vector3(sx * 0.045, 0.43, -0.12)
		_flat(st, [[b1, P_BACK, 0.0], [m1, P_BACK, 0.0], [m2, P_BACK, 0.0]], en)
		_flat(st, [[b1, P_BACK, 0.0], [m2, P_BACK, 0.0], [b2, P_BACK, 0.0]], en)
		_flat(st, [[m1, P_TIP, 0.0], [tip, P_TIP, 0.0], [m2, P_TIP, 0.0]], en)
		_stick(st, Vector3(sx * 0.035, 0.12, -0.07), Vector3(sx * 0.03, 0.0, -0.09), 0.014, 0.01, P_BELLY, P_BELLY)
		# the long hind feet along the ground, under the haunch
		_stick(st, Vector3(sx * 0.06, 0.08, 0.14), Vector3(sx * 0.055, 0.01, 0.0), 0.022, 0.014, P_BACK, P_BELLY)
	_loft(st, [[0.2, 0.0, 0.0, 0.17], [0.225, 0.032, 0.03, 0.175], [0.26, 0.0, 0.0, 0.175]], 6, P_BILL, P_BILL)
	return st.commit()


## A fish a third of a metre long: a perch in the rivers, a mackerel at sea
## (the shader paints which). Deepest behind the head, narrowing to the tail
## stock; a big eye, spiny and soft dorsal fins, a pair of fins under the
## chest and behind the gills, an anal fin, and a deep-forked tail.
static func _fish_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var bend := Vector2(-0.08, 0.22)
	_loft(st, [[-0.172, 0.0, 0.0, -0.004], [-0.165, 0.01, 0.012, -0.003], [-0.148, 0.018, 0.026, 0.0], [-0.12, 0.025, 0.04, 0.004],
		[-0.085, 0.029, 0.05, 0.007], [-0.04, 0.03, 0.054, 0.008], [0.01, 0.027, 0.049, 0.007], [0.055, 0.02, 0.036, 0.005],
		[0.09, 0.012, 0.022, 0.003], [0.115, 0.007, 0.012, 0.001], [0.13, 0.0, 0.0, 0.0]], 10, P_BACK, P_BELLY, bend)
	var side := Vector3.RIGHT
	for sx in [1.0, -1.0]:
		# the eye: a gold ring flush with the head, the black pupil standing proud of it
		if _lod > 0:
			continue
		var ec := Vector3(sx * 0.02, 0.012, -0.132)
		_stick(st, ec - Vector3(sx * 0.004, 0.0, 0.0), ec, 0.0098, 0.0094, P_HEAD, P_HEAD)
		_stick(st, ec, ec + Vector3(sx * 0.0042, 0.0, 0.0), 0.0058, 0.0052, P_TIP, P_TIP)
		# the fins behind the gills, and under the chest, laid back along the body
		var sn := Vector3(sx * 0.3, 1.0, 0.0).normalized()
		_flat(st, [[Vector3(sx * 0.026, -0.008, -0.098), P_WING, 0.1], [Vector3(sx * 0.044, -0.02, -0.052), P_WING, 0.2], [Vector3(sx * 0.03, -0.022, -0.075), P_WING, 0.15]], sn)
		_flat(st, [[Vector3(sx * 0.01, -0.043, -0.078), P_WING, 0.1], [Vector3(sx * 0.02, -0.07, -0.04), P_WING, 0.2], [Vector3(sx * 0.008, -0.047, -0.045), P_WING, 0.15]], Vector3(sx, -0.3, 0.0).normalized())
	# the tail: two pointed lobes and the fork between
	var rt := Vector3(0.0, 0.011, 0.122)
	var rb := Vector3(0.0, -0.011, 0.122)
	var ut := Vector3(0.0, 0.072, 0.232)
	var lt := Vector3(0.0, -0.072, 0.232)
	var fk := Vector3(0.0, 0.0, 0.192)
	_flat(st, [[rt, P_WING, 0.85], [Vector3(0.0, 0.045, 0.16), P_WING, 0.92], [ut, P_WING, 1.0]], side)
	_flat(st, [[rt, P_WING, 0.85], [ut, P_WING, 1.0], [fk, P_WING, 1.0]], side)
	_flat(st, [[rt, P_WING, 0.85], [fk, P_WING, 1.0], [rb, P_WING, 0.85]], side)
	_flat(st, [[rb, P_WING, 0.85], [fk, P_WING, 1.0], [lt, P_WING, 1.0]], side)
	_flat(st, [[rb, P_WING, 0.85], [lt, P_WING, 1.0], [Vector3(0.0, -0.045, 0.16), P_WING, 0.92]], side)
	# the spiny first dorsal fin (tall at the front) and the soft second, and the anal fin
	var d0 := Vector3(0.0, 0.056, -0.075)
	var d1 := Vector3(0.0, 0.098, -0.05)
	var d2 := Vector3(0.0, 0.088, -0.02)
	var d3 := Vector3(0.0, 0.07, 0.012)
	var d4 := Vector3(0.0, 0.052, 0.018)
	_flat(st, [[d0, P_WING, 0.05], [d1, P_WING, 0.08], [Vector3(0.0, 0.06, -0.03), P_WING, 0.1]], side)
	_flat(st, [[Vector3(0.0, 0.06, -0.03), P_WING, 0.1], [d1, P_WING, 0.08], [d2, P_WING, 0.12]], side)
	_flat(st, [[Vector3(0.0, 0.06, -0.03), P_WING, 0.1], [d2, P_WING, 0.12], [d3, P_WING, 0.2]], side)
	_flat(st, [[Vector3(0.0, 0.06, -0.03), P_WING, 0.1], [d3, P_WING, 0.2], [d4, P_WING, 0.22]], side)
	_flat(st, [[Vector3(0.0, 0.047, 0.022), P_WING, 0.25], [Vector3(0.0, 0.074, 0.04), P_WING, 0.3], [Vector3(0.0, 0.03, 0.07), P_WING, 0.4]], side)
	_flat(st, [[Vector3(0.0, 0.074, 0.04), P_WING, 0.3], [Vector3(0.0, 0.05, 0.078), P_WING, 0.45], [Vector3(0.0, 0.03, 0.07), P_WING, 0.4]], side)
	_flat(st, [[Vector3(0.0, -0.032, 0.035), P_WING, 0.3], [Vector3(0.0, -0.064, 0.055), P_WING, 0.38], [Vector3(0.0, -0.022, 0.078), P_WING, 0.45]], side)
	return st.commit()


## A bottlenose dolphin, 2.2 m: the short beak, the rounded melon, a tall
## curved dorsal fin, flippers, and flukes that beat up and down.
static func _dolphin_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var bend := Vector2(-0.2, 1.15)
	# (slim from above: the beak, the melon rising behind it, the widest at the
	# flippers, then the tail stock narrowing and deepening to the flukes)
	_loft(st, [[-1.1, 0.0, 0.0, -0.03], [-1.06, 0.028, 0.024, -0.03], [-0.97, 0.042, 0.04, -0.025], [-0.92, 0.065, 0.075, 0.0],
		[-0.85, 0.11, 0.125, 0.03], [-0.7, 0.15, 0.165, 0.04], [-0.45, 0.185, 0.205, 0.03], [-0.15, 0.2, 0.215, 0.02], [0.15, 0.175, 0.2, 0.02],
		[0.45, 0.12, 0.15, 0.03], [0.7, 0.06, 0.1, 0.04], [0.88, 0.032, 0.06, 0.04], [0.98, 0.018, 0.03, 0.035], [1.02, 0.0, 0.0, 0.035]], 12, P_BACK, P_BELLY, bend)
	var side := Vector3.RIGHT
	# the dorsal fin, curving back
	_flat(st, [[Vector3(0, 0.2, -0.12), P_WING, 0.0], [Vector3(0, 0.4, 0.08), P_WING, 0.05], [Vector3(0, 0.21, 0.2), P_WING, 0.1]], side)
	_flat(st, [[Vector3(0, 0.4, 0.08), P_WING, 0.05], [Vector3(0, 0.47, 0.27), P_WING, 0.1], [Vector3(0, 0.21, 0.2), P_WING, 0.1]], side)
	for sx in [1.0, -1.0]:
		if _lod == 0:
			_stick(st, Vector3(sx * 0.118, 0.04, -0.8), Vector3(sx * 0.13, 0.04, -0.805), 0.016, 0.013, P_TIP, P_TIP)
		# the flukes
		_flat(st, [[Vector3(0, 0.035, 0.92), P_WING, 1.0], [Vector3(sx * 0.3, 0.035, 1.12), P_WING, 1.0], [Vector3(sx * 0.1, 0.035, 1.17), P_WING, 1.0]], Vector3.UP)
		_flat(st, [[Vector3(0, 0.035, 0.92), P_WING, 1.0], [Vector3(sx * 0.1, 0.035, 1.17), P_WING, 1.0], [Vector3(0, 0.035, 1.09), P_WING, 1.0]], Vector3.UP)
		# a flipper
		_flat(st, [[Vector3(sx * 0.15, -0.1, -0.5), P_WING, 0.0], [Vector3(sx * 0.36, -0.2, -0.3), P_WING, 0.0], [Vector3(sx * 0.15, -0.1, -0.36), P_WING, 0.0]], Vector3(0, 1, 0))
	return st.commit()


## A leg from the hip down: the thigh, the shank, and a hoof or paw. UV x is
## which leg it is (1 fore left, 2 fore right, 3 hind left, 4 hind right), UV
## y how far down it (0 at the hip, 1 at the foot): the shader swings it from
## the hip and lifts the foot as it comes forward.
static func _leg(st: SurfaceTool, leg: int, hip: Vector3, knee: Vector3, foot: Vector3, r: Vector3, paw: int) -> void:
	var u := float(leg + 1)
	var hy := hip.y
	var ank := foot + Vector3(0.0, r.z * 1.8, 0.0)
	var kd := 1.0 - knee.y / hy
	var ad := 1.0 - ank.y / hy
	_stick(st, hip, knee, r.x, r.y, P_WING, P_WING, 0.0, Vector2(u, 0.0), Vector2(u, kd))
	_stick(st, knee, ank, r.y, r.z, P_WING, P_WING, 0.0, Vector2(u, kd), Vector2(u, ad))
	# the hoof or paw, set forward under the ankle
	_stick(st, ank, foot + Vector3(0.0, r.z * 0.7, -r.z * 1.1), r.z * 1.0, r.z * 0.75, paw, paw, 0.0, Vector2(u, ad), Vector2(u, 1.0))


## Four legs, a pair at each hip (left is -x: it faces -z).
static func _legs(st: SurfaceTool, fore: Array, hind: Array, rf: Vector3, rh: Vector3, paw: int) -> void:
	for leg in 4:
		var sx := -1.0 if leg % 2 == 0 else 1.0
		var pts: Array = fore if leg < 2 else hind
		var a: Vector3 = pts[0]
		var b: Vector3 = pts[1]
		var c: Vector3 = pts[2]
		_leg(st, leg, Vector3(a.x * sx, a.y, a.z), Vector3(b.x * sx, b.y, b.z), Vector3(c.x * sx, c.y, c.z), rf if leg < 2 else rh, paw)


## A white-tailed deer, a doe of 1.6 m: a deep chest and slim legs, a long
## neck, big ears, and the tail brown on top and white under (it goes up when
## she runs).
static func _deer_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var no := Vector2(INF, INF)
	# the deep chest behind the shoulders, the flank tucked up, the round haunch,
	# and the rump falling away to the tail
	_loft(st, [[-0.68, 0.0, 0.0, 0.88], [-0.63, 0.09, 0.12, 0.88], [-0.54, 0.145, 0.2, 0.84], [-0.4, 0.165, 0.225, 0.8], [-0.2, 0.16, 0.2, 0.81],
		[0.02, 0.148, 0.172, 0.84], [0.22, 0.165, 0.19, 0.84], [0.38, 0.16, 0.18, 0.85], [0.5, 0.125, 0.14, 0.87], [0.57, 0.06, 0.07, 0.89],
		[0.6, 0.0, 0.0, 0.9]], 10, P_BACK, P_BELLY)
	# the neck, up and forward, and the long head: they come down together to graze
	_stick(st, Vector3(0.0, 0.86, -0.48), Vector3(0.0, 1.22, -0.8), 0.145, 0.082, P_BACK, P_BACK, 1.0)
	_loft(st, [[-1.08, 0.0, 0.0, 1.19], [-1.05, 0.026, 0.03, 1.19], [-0.98, 0.04, 0.05, 1.21], [-0.9, 0.055, 0.065, 1.25],
		[-0.82, 0.068, 0.078, 1.28], [-0.76, 0.06, 0.065, 1.3], [-0.72, 0.0, 0.0, 1.3]], 8, P_BACK, P_HEAD, no, 1.0)
	# the black nose, and the white band behind it
	_loft(st, [[-1.1, 0.0, 0.0, 1.19], [-1.085, 0.022, 0.022, 1.19], [-1.06, 0.0, 0.0, 1.19]], 5, P_TIP, P_TIP, no, 1.0)
	if _lod == 0:
		_loft(st, [[-1.065, 0.0, 0.0, 1.19], [-1.045, 0.031, 0.035, 1.192], [-1.02, 0.0, 0.0, 1.195]], 6, P_BILL, P_BILL, no, 1.0)
	for sx in [1.0, -1.0]:
		if _lod == 0:
			_stick(st, Vector3(sx * 0.052, 1.3, -0.87), Vector3(sx * 0.06, 1.3, -0.885), 0.014, 0.012, P_TIP, P_TIP, 1.0)
		# the big ears, a leaf each, held out and turned to listen
		var bf := Vector3(sx * 0.04, 1.33, -0.8)
		var bb := Vector3(sx * 0.05, 1.35, -0.75)
		var mf := Vector3(sx * 0.12, 1.43, -0.8)
		var mb := Vector3(sx * 0.14, 1.39, -0.72)
		var tip := Vector3(sx * 0.2, 1.45, -0.75)
		var en := Vector3(0.0, 0.3, -1.0).normalized()
		_flat(st, [[bf, P_BACK, 1.0], [mf, P_BACK, 1.0], [mb, P_BACK, 1.0]], en)
		_flat(st, [[bf, P_BACK, 1.0], [mb, P_BACK, 1.0], [bb, P_BACK, 1.0]], en)
		_flat(st, [[mf, P_BACK, 1.0], [tip, P_TIP, 1.0], [mb, P_BACK, 1.0]], en)
		# a buck's antlers (UV x -2: a doe's are folded away): the main beam
		# back, out and round forward, a brow tine and two points up off it
		var ua := Vector2(-2.0, 0.0)
		var b0 := Vector3(sx * 0.04, 1.34, -0.82)
		var b1 := Vector3(sx * 0.13, 1.45, -0.78)
		var b2 := Vector3(sx * 0.18, 1.5, -0.86)
		var b3 := Vector3(sx * 0.13, 1.53, -0.97)
		_stick(st, b0, b1, 0.018, 0.015, P_HEAD, P_HEAD, 1.0, ua, ua)
		_stick(st, b1, b2, 0.015, 0.012, P_HEAD, P_HEAD, 1.0, ua, ua)
		_stick(st, b2, b3, 0.012, 0.008, P_HEAD, P_HEAD, 1.0, ua, ua)
		if _lod < 2:
			_stick(st, b1.lerp(b2, 0.5), Vector3(sx * 0.16, 1.62, -0.82), 0.011, 0.006, P_HEAD, P_HEAD, 1.0, ua, ua)
			_stick(st, b2.lerp(b3, 0.5), Vector3(sx * 0.16, 1.63, -0.93), 0.01, 0.006, P_HEAD, P_HEAD, 1.0, ua, ua)
		if _lod == 0:
			_stick(st, Vector3(sx * 0.07, 1.38, -0.81), Vector3(sx * 0.075, 1.47, -0.86), 0.01, 0.006, P_HEAD, P_HEAD, 1.0, ua, ua)
	_loft(st, [[0.55, 0.0, 0.0, 0.88], [0.58, 0.045, 0.022, 0.88], [0.68, 0.055, 0.024, 0.84], [0.77, 0.0, 0.0, 0.8]], 6, P_BACK, P_BILL, no, 0.0, -1.0)
	_legs(st, [Vector3(0.1, 0.78, -0.42), Vector3(0.09, 0.42, -0.4), Vector3(0.08, 0.0, -0.42)],
		[Vector3(0.11, 0.8, 0.38), Vector3(0.09, 0.4, 0.47), Vector3(0.08, 0.0, 0.4)], Vector3(0.065, 0.034, 0.022), Vector3(0.095, 0.036, 0.022), P_TIP)
	return st.commit()


## A coyote, 0.85 m and long-legged: grizzled grey-brown, tawny legs, a narrow
## muzzle, tall ears, and a bushy tail carried low.
static func _coyote_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var no := Vector2(INF, INF)
	# (a deep chest, the belly tucked up behind it, lean haunches)
	_loft(st, [[-0.43, 0.0, 0.0, 0.5], [-0.39, 0.065, 0.1, 0.49], [-0.3, 0.1, 0.145, 0.47], [-0.16, 0.095, 0.13, 0.48],
		[0.02, 0.078, 0.095, 0.5], [0.18, 0.085, 0.1, 0.5], [0.32, 0.075, 0.085, 0.51], [0.39, 0.0, 0.0, 0.52]], 10, P_BACK, P_BELLY)
	# (the ruff makes the neck thick)
	_stick(st, Vector3(0.0, 0.5, -0.3), Vector3(0.0, 0.62, -0.44), 0.1, 0.07, P_BACK, P_BACK, 1.0)
	_loft(st, [[-0.72, 0.0, 0.0, 0.58], [-0.7, 0.018, 0.02, 0.585], [-0.62, 0.028, 0.032, 0.6], [-0.54, 0.055, 0.055, 0.635],
		[-0.46, 0.068, 0.07, 0.655], [-0.41, 0.0, 0.0, 0.66]], 8, P_BACK, P_HEAD, no, 1.0)
	_loft(st, [[-0.735, 0.0, 0.0, 0.58], [-0.72, 0.014, 0.014, 0.58], [-0.7, 0.0, 0.0, 0.58]], 5, P_TIP, P_TIP, no, 1.0)
	for sx in [1.0, -1.0]:
		if _lod == 0:
			_stick(st, Vector3(sx * 0.042, 0.66, -0.555), Vector3(sx * 0.05, 0.662, -0.565), 0.01, 0.009, P_TIP, P_TIP, 1.0)
		# tall pointed ears, dark at the back
		var en := Vector3(0.0, 0.2, -1.0).normalized()
		_flat(st, [[Vector3(sx * 0.02, 0.69, -0.5), P_BACK, 1.0], [Vector3(sx * 0.065, 0.81, -0.475), P_TIP, 1.0], [Vector3(sx * 0.075, 0.68, -0.45), P_BACK, 1.0]], en)
	# the bushy tail carried low, black at the tip
	_loft(st, [[0.36, 0.0, 0.0, 0.49], [0.4, 0.035, 0.04, 0.46], [0.5, 0.05, 0.055, 0.38], [0.58, 0.044, 0.047, 0.29], [0.64, 0.0, 0.0, 0.22]], 7, P_BACK, P_BELLY, no, 0.0, -1.0)
	_loft(st, [[0.59, 0.0, 0.0, 0.28], [0.61, 0.036, 0.038, 0.255], [0.66, 0.0, 0.0, 0.2]], 6, P_TIP, P_TIP, no, 0.0, -1.0)
	_legs(st, [Vector3(0.06, 0.47, -0.27), Vector3(0.055, 0.24, -0.27), Vector3(0.05, 0.0, -0.29)],
		[Vector3(0.07, 0.47, 0.25), Vector3(0.055, 0.2, 0.3), Vector3(0.05, 0.0, 0.26)], Vector3(0.05, 0.024, 0.016), Vector3(0.075, 0.025, 0.016), P_TIP)
	return st.commit()


## A black bear, 1.6 m: a heavy body higher at the rump, thick legs, a short
## neck, small round ears and a pale muzzle.
static func _bear_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var no := Vector2(INF, INF)
	# (a hump of muscle over the shoulders, the back sagging behind it, the rump high)
	_loft(st, [[-0.68, 0.0, 0.0, 0.6], [-0.62, 0.16, 0.19, 0.6], [-0.5, 0.25, 0.29, 0.61], [-0.36, 0.28, 0.33, 0.63], [-0.12, 0.29, 0.3, 0.6],
		[0.18, 0.3, 0.31, 0.61], [0.4, 0.27, 0.285, 0.63], [0.54, 0.17, 0.18, 0.63], [0.62, 0.0, 0.0, 0.6]], 10, P_BACK, P_BELLY)
	_stick(st, Vector3(0.0, 0.68, -0.55), Vector3(0.0, 0.72, -0.74), 0.2, 0.16, P_BACK, P_BACK, 1.0)
	# the big round head, and the pale muzzle out in front of it
	_loft(st, [[-0.88, 0.0, 0.0, 0.73], [-0.86, 0.1, 0.09, 0.73], [-0.8, 0.15, 0.135, 0.74], [-0.73, 0.145, 0.13, 0.735], [-0.67, 0.0, 0.0, 0.72]], 8, P_BACK, P_BACK, no, 1.0)
	_loft(st, [[-1.02, 0.0, 0.0, 0.67], [-1.0, 0.04, 0.04, 0.67], [-0.94, 0.06, 0.056, 0.68], [-0.86, 0.08, 0.075, 0.7], [-0.8, 0.0, 0.0, 0.71]], 7, P_HEAD, P_HEAD, no, 1.0)
	_loft(st, [[-1.035, 0.0, 0.0, 0.675], [-1.02, 0.028, 0.025, 0.675], [-1.0, 0.0, 0.0, 0.675]], 5, P_TIP, P_TIP, no, 1.0)
	for sx in [1.0, -1.0]:
		if _lod == 0:
			_stick(st, Vector3(sx * 0.07, 0.79, -0.85), Vector3(sx * 0.078, 0.79, -0.866), 0.013, 0.011, P_TIP, P_TIP, 1.0)
		# small round ears, well apart
		_stick(st, Vector3(sx * 0.095, 0.83, -0.76), Vector3(sx * 0.11, 0.885, -0.755), 0.042, 0.036, P_BACK, P_BACK, 1.0)
	_legs(st, [Vector3(0.15, 0.55, -0.38), Vector3(0.14, 0.28, -0.37), Vector3(0.14, 0.0, -0.42)],
		[Vector3(0.16, 0.58, 0.36), Vector3(0.15, 0.28, 0.4), Vector3(0.14, 0.0, 0.34)], Vector3(0.12, 0.085, 0.07), Vector3(0.14, 0.09, 0.075), P_TIP)
	return st.commit()


## Deer, coyotes and bears. INSTANCE_CUSTOM: r how far through a stride, g the
## species (/ 8) plus a tenth of how far up on its hind legs (a bear) or of
## whether he has antlers (a deer), b how far
## the legs swing (rad), a the gait (0 walk, 1 trot, 2 gallop) twice over plus
## how far the head is down (0..1).
const BEAST_SHADER := """
shader_type spatial;
render_mode cull_disabled;

// deer, coyote, black bear (sRGB): back, belly, legs, dark (nose, hooves, eyes), muzzle (and antler), white
const vec3 PAL[18] = {
	vec3(0.45, 0.36, 0.27), vec3(0.72, 0.64, 0.54), vec3(0.44, 0.35, 0.27), vec3(0.06, 0.05, 0.045), vec3(0.62, 0.56, 0.47), vec3(0.93, 0.92, 0.89),
	vec3(0.5, 0.46, 0.4), vec3(0.82, 0.77, 0.69), vec3(0.6, 0.51, 0.41), vec3(0.08, 0.07, 0.065), vec3(0.72, 0.6, 0.45), vec3(0.9, 0.88, 0.84),
	vec3(0.31, 0.25, 0.2), vec3(0.2, 0.165, 0.135), vec3(0.17, 0.14, 0.115), vec3(0.05, 0.045, 0.04), vec3(0.47, 0.39, 0.31), vec3(0.85, 0.83, 0.8)
};
// where each one's legs hang from (y, z): fore, hind
const vec2 HIP[6] = {vec2(0.78, -0.42), vec2(0.8, 0.38), vec2(0.47, -0.27), vec2(0.47, 0.25), vec2(0.55, -0.38), vec2(0.58, 0.36)};
// where the neck bends from (y, z), and how far it comes down (rad)
const vec3 NECK[3] = {vec3(0.88, -0.5, 1.85), vec3(0.52, -0.3, 1.45), vec3(0.66, -0.55, 1.2)};
// where the tail hinges (y, z), and how far it comes up at the gallop
const vec3 TAIL[3] = {vec3(0.88, 0.56, 1.5), vec3(0.49, 0.37, 0.9), vec3(0.6, 0.6, 0.0)};
// each leg's place in the stride (fore left, fore right, hind left, hind right):
// walking (one foot after another round the body), trotting (diagonal pairs), galloping
const float OFF[12] = {0.25, 0.75, 0.0, 0.5, 0.0, 0.5, 0.5, 0.0, 0.5, 0.58, 0.0, 0.08};
// how far the body rears back on its hind legs, up all the way (matches the script)
const float RISE = 1.2;
// how coarse the coat's grain is (per metre): a deer's short summer coat, a coyote's, a bear's shaggy one
const float GRAIN[3] = {55.0, 45.0, 26.0};

// the level of detail this material draws (2 near: fur and feathers' grain and
// markings; 1 further: markings, no grain; 0 far: plain colours)
uniform int detail = 2;

varying vec3 col;
varying vec3 lp;  // where on the body, as modelled (for the coat's grain)
varying float low;
varying float fur;

vec2 turn(vec2 yz, vec2 piv, float a) {
	vec2 d = yz - piv;
	float c = cos(a);
	float s = sin(a);
	return piv + vec2(d.x * c - d.y * s, d.x * s + d.y * c);
}

float hash(vec3 p) {
	p = fract(p * 0.3183099 + 0.1);
	p *= 17.0;
	return fract(p.x * p.y * p.z * (p.x + p.y + p.z));
}

float vnoise(vec3 x) {
	vec3 i = floor(x);
	vec3 f = fract(x);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(hash(i), hash(i + vec3(1.0, 0.0, 0.0)), f.x), mix(hash(i + vec3(0.0, 1.0, 0.0)), hash(i + vec3(1.0, 1.0, 0.0)), f.x), f.y),
		mix(mix(hash(i + vec3(0.0, 0.0, 1.0)), hash(i + vec3(1.0, 0.0, 1.0)), f.x), mix(hash(i + vec3(0.0, 1.0, 1.0)), hash(i + vec3(1.0, 1.0, 1.0)), f.x), f.y), f.z);
}

void vertex() {
	float g8 = INSTANCE_CUSTOM.g * 8.0;
	int sp = clamp(int(floor(g8 + 0.01)), 0, 2);
	// (the tenth past the species: a bear up on its hind legs, or a deer that's a buck)
	float extra = clamp((g8 - float(sp)) * 1.25, 0.0, 1.0);
	float rise = sp == 2 ? extra : 0.0;
	int gait = clamp(int(floor(INSTANCE_CUSTOM.a * 0.5 + 0.001)), 0, 2);
	float head = clamp(INSTANCE_CUSTOM.a - float(gait) * 2.0, 0.0, 1.0);
	float amp = INSTANCE_CUSTOM.b;
	lp = VERTEX;
	low = smoothstep(0.0, HIP[sp * 2].x, VERTEX.y);
	int part = clamp(int(UV2.y * 8.0 + 0.5), 0, 5);
	// countershaded: dark along the back, shading to the pale belly round the flanks
	if (part <= 1) {
		col = mix(PAL[sp * 6 + 1], PAL[sp * 6], smoothstep(-0.6, 0.3, NORMAL.y));
		col *= mix(1.0, 0.86, smoothstep(0.8, 1.0, NORMAL.y));
	} else if (part == 2) {
		// a leg is the coat where it leaves the body, darkening down to the foot
		col = mix(mix(PAL[sp * 6 + 1], PAL[sp * 6], smoothstep(-0.6, 0.3, NORMAL.y)), PAL[sp * 6 + 2], smoothstep(0.1, 0.65, UV.y));
	} else {
		col = PAL[sp * 6 + part];
	}
	// (hooves and claws are hard and dark, but a bear's paw is fur all round)
	fur = part == 3 && (UV.x < 0.5 || sp == 0) ? 0.0 : 1.0;
	if (UV.x > 0.5) {
		// a leg swings from the hip; the foot comes up and tucks under as it goes forward
		int leg = clamp(int(UV.x - 0.5), 0, 3);
		vec2 hip = HIP[sp * 2 + (leg < 2 ? 0 : 1)];
		float ph = (INSTANCE_CUSTOM.r + OFF[gait * 4 + leg]) * TAU;
		// (reared up, the hind legs stay straight under it and the forelegs hang)
		float a = amp * sin(ph) - rise * RISE * (leg < 2 ? 0.7 : 1.0);
		VERTEX.yz = turn(VERTEX.yz, hip, a);
		NORMAL.yz = turn(NORMAL.yz, vec2(0.0), a);
		float lift = max(0.0, cos(ph)) * amp * UV.y * hip.x;
		VERTEX.y += lift * 0.55;
		VERTEX.z += lift * 0.3;
	} else if (UV.x < -1.5) {
		// antlers: a buck's (a doe has none, so they're folded away inside the head)
		if (extra < 0.5) {
			VERTEX = vec3(0.0, 1.26, -0.86);
		}
		fur = 0.0;
	} else if (UV.x < -0.5) {
		// the tail, up at the gallop (a deer's white flag)
		vec3 tl = TAIL[sp];
		float up = gait == 2 ? tl.z : (gait == 1 ? tl.z * 0.25 : 0.0);
		VERTEX.yz = turn(VERTEX.yz, tl.xy, -up);
		NORMAL.yz = turn(NORMAL.yz, vec2(0.0), -up);
	}
	if (UV2.x > 0.5) {
		// the neck and head come down to graze (and stay level when it rears up)
		vec3 nk = NECK[sp];
		float a = -head * nk.z - rise * RISE * 0.8;
		VERTEX.yz = turn(VERTEX.yz, nk.xy, a);
		NORMAL.yz = turn(NORMAL.yz, vec2(0.0), a);
	}
	lp *= GRAIN[sp];
}

void fragment() {
	if (!FRONT_FACING) {
		NORMAL = -NORMAL;
	}
	// the coat's grain: fine, a little longer along the body than across it
	float n = 0.5;
	if (detail >= 2) {
		n = vnoise(vec3(lp.x, lp.y, lp.z * 0.45)) * 0.6 + vnoise(lp * 2.3) * 0.4;
	}
	float grain = mix(1.0, 0.84 + 0.3 * n, fur);
	// (clamped: see the bird shader) a little darker low down, under the body and down the legs
	ALBEDO = pow(clamp(col, 0.0, 1.0), vec3(2.2)) * grain * mix(0.62, 1.0, clamp(low, 0.0, 1.0));
	ROUGHNESS = mix(0.6, 0.88, fur);
	SPECULAR = mix(0.3, 0.22, fur);
	// fur catches the light at the edge of the body
	RIM = 0.45 * fur;
	RIM_TINT = 0.6;
}
"""


## Small birds, soaring birds, bats and ducks. INSTANCE_CUSTOM: r the wings'
## beat (0 down, 0.5 level, 1 up), g the species, b how far they're folded,
## a how far through an upstroke (a small bird half-folds its wings coming up).
const BIRD_SHADER := """
shader_type spatial;
render_mode cull_disabled;

// each species' colours (as picked: sRGB): back, belly, wing, wing tip and tail, head, bill and feet.
// Sparrow, starling, crow, gull, buzzard, bat, mallard drake and duck, pigeon, sanderling
const vec3 PAL[60] = {
	vec3(0.47, 0.34, 0.22), vec3(0.72, 0.66, 0.56), vec3(0.44, 0.31, 0.2), vec3(0.22, 0.17, 0.13), vec3(0.42, 0.38, 0.35), vec3(0.3, 0.26, 0.22),
	vec3(0.1, 0.11, 0.1), vec3(0.16, 0.15, 0.14), vec3(0.13, 0.13, 0.12), vec3(0.08, 0.08, 0.08), vec3(0.09, 0.12, 0.1), vec3(0.78, 0.64, 0.22),
	vec3(0.07, 0.07, 0.08), vec3(0.09, 0.09, 0.1), vec3(0.08, 0.08, 0.09), vec3(0.05, 0.05, 0.06), vec3(0.07, 0.07, 0.08), vec3(0.05, 0.05, 0.05),
	vec3(0.66, 0.69, 0.72), vec3(0.93, 0.94, 0.95), vec3(0.64, 0.67, 0.71), vec3(0.1, 0.1, 0.11), vec3(0.94, 0.95, 0.96), vec3(0.88, 0.72, 0.22),
	vec3(0.38, 0.26, 0.16), vec3(0.66, 0.56, 0.44), vec3(0.36, 0.25, 0.16), vec3(0.14, 0.11, 0.09), vec3(0.44, 0.33, 0.22), vec3(0.22, 0.2, 0.16),
	vec3(0.17, 0.13, 0.11), vec3(0.21, 0.17, 0.14), vec3(0.12, 0.1, 0.09), vec3(0.09, 0.07, 0.06), vec3(0.16, 0.13, 0.11), vec3(0.1, 0.08, 0.07),
	vec3(0.52, 0.48, 0.42), vec3(0.76, 0.75, 0.71), vec3(0.47, 0.44, 0.4), vec3(0.24, 0.22, 0.2), vec3(0.06, 0.32, 0.16), vec3(0.88, 0.76, 0.22),
	vec3(0.5, 0.38, 0.25), vec3(0.6, 0.48, 0.34), vec3(0.46, 0.35, 0.23), vec3(0.28, 0.22, 0.16), vec3(0.48, 0.37, 0.26), vec3(0.78, 0.5, 0.18),
	vec3(0.52, 0.54, 0.6), vec3(0.58, 0.59, 0.64), vec3(0.6, 0.62, 0.67), vec3(0.22, 0.23, 0.27), vec3(0.4, 0.46, 0.46), vec3(0.72, 0.42, 0.42),
	vec3(0.66, 0.65, 0.62), vec3(0.95, 0.95, 0.94), vec3(0.58, 0.57, 0.54), vec3(0.14, 0.13, 0.13), vec3(0.8, 0.79, 0.77), vec3(0.07, 0.07, 0.07)
};

// the level of detail this material draws (2 near: fur and feathers' grain and
// markings; 1 further: markings, no grain; 0 far: plain colours)
uniform int detail = 2;

varying vec3 col;
varying vec3 lp;  // where on the bird, as modelled (for the feathers' grain)
varying vec3 mp;  // (the same, unscaled and unfolded: for a drake's markings)
varying float pt;  // the part
varying float spf;  // the species

float hash(vec3 p) {
	p = fract(p * 0.3183099 + 0.1);
	p *= 17.0;
	return fract(p.x * p.y * p.z * (p.x + p.y + p.z));
}

float vnoise(vec3 x) {
	vec3 i = floor(x);
	vec3 f = fract(x);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(hash(i), hash(i + vec3(1.0, 0.0, 0.0)), f.x), mix(hash(i + vec3(0.0, 1.0, 0.0)), hash(i + vec3(1.0, 1.0, 0.0)), f.x), f.y),
		mix(mix(hash(i + vec3(0.0, 0.0, 1.0)), hash(i + vec3(1.0, 0.0, 1.0)), f.x), mix(hash(i + vec3(0.0, 1.0, 1.0)), hash(i + vec3(1.0, 1.0, 1.0)), f.x), f.y), f.z);
}

void vertex() {
	lp = VERTEX * 60.0 / max(length(MODEL_MATRIX[0].xyz), 0.01);
	mp = VERTEX;
	// the legs: stood on, on the ground; drawn up into the feathers in the air
	VERTEX.y += UV.y * (1.0 - INSTANCE_CUSTOM.b);
	if (UV2.x > 0.5) {
		// folded, the wings lie back along the body (UV.x: how far out from the
		// shoulder), tucked down against the flanks with the long feathers over
		// the tail; spread, they beat about its long axis
		float fold = INSTANCE_CUSTOM.b;
		float out_ = UV.x * (fold + INSTANCE_CUSTOM.a * 0.45 * (1.0 - fold));
		VERTEX.x -= sign(VERTEX.x) * out_ * 0.93;
		VERTEX.z = VERTEX.z * (1.0 - 0.45 * fold) + out_ * 0.32;
		VERTEX.y -= out_ * 0.05 * fold;
		float a = (INSTANCE_CUSTOM.r * 2.0 - 1.0) * 1.05 * (1.0 - fold);
		// (a wing isn't a board: the hand sweeps further than the arm, so it bends through the beat)
		float th = a * (0.6 + 0.6 * UV.x) * sign(VERTEX.x);
		float c = cos(th);
		float s = sin(th);
		VERTEX.xy = vec2(VERTEX.x * c - VERTEX.y * s, VERTEX.x * s + VERTEX.y * c);
		NORMAL.xy = vec2(NORMAL.x * c - NORMAL.y * s, NORMAL.x * s + NORMAL.y * c);
	}
	int sp = clamp(int(INSTANCE_CUSTOM.g * 8.0 + 0.5), 0, 9);
	int part = clamp(int(UV2.y * 8.0 + 0.5), 0, 5);
	// (the back shades into the breast round the sides, not at a line)
	col = part <= 1 && UV2.x < 0.5 ? mix(PAL[sp * 6 + 1], PAL[sp * 6], smoothstep(-0.5, 0.35, NORMAL.y)) : PAL[sp * 6 + part];
	pt = float(part);
	spf = float(sp);
}

void fragment() {
	// the normal as modelled (the engine turns a back face's round); a wing or a
	// tail is a single sheet, seen from either side, so it faces the eye
	// whichever way its triangle winds
	bool sheet = pt > 1.5 && pt < 3.5;
	if (sheet ? dot(NORMAL, VIEW) < 0.0 : !FRONT_FACING) {
		NORMAL = -NORMAL;
	}
	vec3 c = col;
	if (detail >= 1 && spf > 5.5 && spf < 6.5) {
		// a mallard drake: the white collar under the green head, the chestnut
		// breast, the black curl over his tail and the blue patch on each wing
		if (pt > 3.5 && pt < 4.5) {
			c = mix(c, vec3(0.92), 1.0 - smoothstep(0.004, 0.008, abs(mp.y - 0.142)));
			c = mix(c, vec3(0.4, 0.22, 0.13), smoothstep(0.138, 0.132, mp.y));
		} else if (pt < 1.5) {
			c = mix(c, vec3(0.42, 0.24, 0.14), smoothstep(-0.07, -0.11, mp.z) * smoothstep(0.03, 0.07, mp.y));
			c = mix(c, vec3(0.05, 0.05, 0.06), smoothstep(0.12, 0.15, mp.z) * smoothstep(0.08, 0.1, mp.y));
		} else if (pt > 1.5 && pt < 2.5) {
			float patch = smoothstep(0.015, 0.03, mp.z) * smoothstep(0.1, 0.13, abs(mp.x)) * smoothstep(0.3, 0.26, abs(mp.x));
			c = mix(c, vec3(0.16, 0.2, 0.58), patch);
		}
	}
	// (clamped: with MSAA a pixel a sliver of a triangle only partly covers is
	// shaded at its middle, outside the triangle, where the colour runs past its
	// range - and a power of a negative number is NaN, a black blot spreading)
	// feathers: a soft mottle, and a sheen at the edge where they catch the light
	float n = 0.5;
	if (detail >= 2) {
		n = vnoise(lp) * 0.6 + vnoise(lp * 2.7) * 0.4;
	}
	ALBEDO = pow(clamp(c, 0.0, 1.0), vec3(2.2)) * (0.88 + 0.24 * n);
	ROUGHNESS = 0.7;
	SPECULAR = 0.35;
	RIM = 0.3;
	RIM_TINT = 0.5;
}
"""

## Rats, hares, fish and dolphins. INSTANCE_CUSTOM: r how far through a beat
## of the tail (or flukes), g the species, b how hard it beats (m), a 1 when
## it beats up and down (a dolphin) rather than side to side.
const CRITTER_SHADER := """
shader_type spatial;
render_mode cull_disabled;

// rat, hare, river fish (a perch), dolphin, sea fish (a mackerel), crab (sRGB): back, belly, fins and tail (a crab's legs), dark, pink, white
const vec3 PAL[36] = {
	vec3(0.4, 0.34, 0.28), vec3(0.6, 0.55, 0.49), vec3(0.4, 0.33, 0.28), vec3(0.06, 0.05, 0.05), vec3(0.68, 0.5, 0.47), vec3(0.85, 0.83, 0.8),
	vec3(0.52, 0.41, 0.28), vec3(0.82, 0.77, 0.68), vec3(0.5, 0.4, 0.28), vec3(0.08, 0.07, 0.06), vec3(0.62, 0.46, 0.4), vec3(0.95, 0.95, 0.93),
	vec3(0.38, 0.44, 0.26), vec3(0.82, 0.78, 0.6), vec3(0.78, 0.42, 0.22), vec3(0.06, 0.06, 0.05), vec3(0.78, 0.62, 0.3), vec3(0.85, 0.85, 0.82),
	vec3(0.24, 0.27, 0.31), vec3(0.74, 0.76, 0.78), vec3(0.21, 0.23, 0.27), vec3(0.06, 0.06, 0.07), vec3(0.62, 0.62, 0.64), vec3(0.9, 0.9, 0.9),
	vec3(0.22, 0.42, 0.42), vec3(0.88, 0.9, 0.9), vec3(0.42, 0.48, 0.5), vec3(0.06, 0.06, 0.07), vec3(0.6, 0.6, 0.62), vec3(0.9, 0.9, 0.9),
	vec3(0.5, 0.27, 0.17), vec3(0.84, 0.72, 0.56), vec3(0.6, 0.35, 0.21), vec3(0.05, 0.04, 0.04), vec3(0.88, 0.72, 0.58), vec3(0.9, 0.9, 0.88)
};
// how many waves to the metre run down each one's body
const float WAVE[6] = {28.0, 8.0, 15.0, 2.6, 15.0, 150.0};

// the level of detail this material draws (2 near: fur and feathers' grain and
// markings; 1 further: markings, no grain; 0 far: plain colours)
uniform int detail = 2;

varying vec3 col;
varying float wet;
varying vec3 lp;  // where on the body, as modelled (for fur and scales)
varying vec3 mp;  // (the same, unscaled and unbent: for a fish's markings)
varying float up;  // how far the surface faces up, on the body as modelled
varying float fin;

float hash(vec3 p) {
	p = fract(p * 0.3183099 + 0.1);
	p *= 17.0;
	return fract(p.x * p.y * p.z * (p.x + p.y + p.z));
}

float vnoise(vec3 x) {
	vec3 i = floor(x);
	vec3 f = fract(x);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(hash(i), hash(i + vec3(1.0, 0.0, 0.0)), f.x), mix(hash(i + vec3(0.0, 1.0, 0.0)), hash(i + vec3(1.0, 1.0, 0.0)), f.x), f.y),
		mix(mix(hash(i + vec3(0.0, 0.0, 1.0)), hash(i + vec3(1.0, 0.0, 1.0)), f.x), mix(hash(i + vec3(0.0, 1.0, 1.0)), hash(i + vec3(1.0, 1.0, 1.0)), f.x), f.y), f.z);
}

void vertex() {
	int sp = clamp(int(INSTANCE_CUSTOM.g * 8.0 + 0.5), 0, 5);
	bool crab = sp == 5;
	lp = VERTEX * (sp >= 2 ? (sp == 3 ? 6.0 : 90.0) : 70.0);
	mp = VERTEX;
	up = NORMAL.y;
	float bend = sin(INSTANCE_CUSTOM.r * TAU - VERTEX.z * WAVE[sp]) * INSTANCE_CUSTOM.b * UV2.x;
	if (INSTANCE_CUSTOM.a > 0.5) {
		VERTEX.y += bend;
	} else {
		VERTEX.x += bend;
	}
	int part = clamp(int(UV2.y * 8.0 + 0.5), 0, 5);
	// countershaded, as nearly every animal is: dark above, pale beneath, the
	// two blending round the flanks (a fish's line sits a little higher)
	if (part <= 1) {
		col = mix(PAL[sp * 6 + 1], PAL[sp * 6], smoothstep(sp >= 2 ? -0.35 : -0.6, sp >= 2 ? 0.45 : 0.3, NORMAL.y));
	} else {
		col = PAL[sp * 6 + part];
	}
	// (a crab's shell has a dull shine: neither fur nor fish)
	wet = crab ? 0.3 : (sp >= 2 ? (sp == 3 ? 0.6 : 1.0) : 0.0);
	// (a fish's fins and eyes aren't silvered like its sides; the code for a
	// perch's or a mackerel's markings rides in the fourth place)
	fin = sp >= 2 && !crab && part >= 2 ? 1.0 : 0.0;
	wet += sp == 4 ? 2.0 : (sp == 2 ? 1.0 : 0.0);
}

void fragment() {
	// (a fin is a single sheet, seen from either side: it faces the eye
	// whichever way its triangle happens to wind)
	if (fin > 0.5 ? dot(NORMAL, VIEW) < 0.0 : !FRONT_FACING) {
		NORMAL = -NORMAL;
	}
	// fur has a grain, a fish's scales a fine glint; a dolphin's skin is smooth
	float n = 0.5;
	if (detail >= 2) {
		n = vnoise(lp) * 0.6 + vnoise(lp * 2.4) * 0.4;
	}
	float w = clamp(wet, 0.0, 1.0);
	float fish = wet > 2.5 ? 2.0 : (wet > 1.5 ? 1.0 : 0.0);  // 1 a perch, 2 a mackerel
	vec3 c = col;
	float silver = 0.0;
	if (detail < 1 && fin < 0.5) {
		silver = fish > 0.5 ? 0.35 : 0.0;  // (far off: plain colours, no markings)
	} else if (fish > 0.5 && fin < 0.5) {
		// above the belly, the markings: a perch's dark bars down the flanks, a
		// mackerel's wavy black stripes across its back; a line along each side,
		// and the gill cover's edge
		float flank = smoothstep(-0.55, 0.1, up);
		float mark = 0.0;
		if (fish < 1.5) {
			float bars = smoothstep(0.45, 0.85, sin((mp.z + 0.06) * 165.0 + mp.y * 20.0) * 0.5 + 0.5);
			mark = bars * flank * smoothstep(-0.11, -0.07, mp.z) * smoothstep(0.1, 0.06, mp.z) * 0.75;
		} else {
			float wave = sin((mp.z + sin(mp.y * 260.0) * 0.006) * 330.0);
			mark = smoothstep(0.55, 0.9, wave) * smoothstep(0.15, 0.55, up) * smoothstep(-0.12, -0.08, mp.z) * 0.85;
		}
		mark = max(mark, (1.0 - smoothstep(0.0, 0.0018, abs(mp.y - 0.012 + mp.z * 0.06))) * smoothstep(-0.6, -0.2, up) * smoothstep(0.1, 0.05, mp.z) * 0.35);
		mark = max(mark, (1.0 - smoothstep(0.0, 0.003, abs(mp.z + 0.108 - mp.y * 0.25))) * 0.4);
		// the mouth, a dark cut back from the snout
		mark = max(mark, (1.0 - smoothstep(0.0, 0.0016, abs(mp.y + 0.0045))) * (1.0 - smoothstep(-0.158, -0.148, mp.z)) * 0.8);
		c = mix(c, PAL[int(fish) == 1 ? 15 : 27], mark);
		// the scales: silver under the colour, brightest on the belly
		silver = mix(0.55, 0.25, smoothstep(-0.4, 0.5, up)) * (1.0 - mark);
	} else if (fish > 0.5 && mp.x * mp.x < 0.0001) {
		// the fins down the middle: a perch's dorsals are grey-green (the first
		// with a black spot at its back), only the fins below bright orange, the
		// tail between; each fin's rays show as fine lines
		if (fish < 1.5 && mp.y > 0.04 && mp.z < 0.1) {
			c = mix(PAL[12], PAL[15], 0.35 + 0.5 * (1.0 - smoothstep(0.0, 0.012, length(mp.yz - vec2(0.068, -0.005)))));
		} else if (mp.z > 0.11) {
			c = mix(c, PAL[fish < 1.5 ? 12 : 24], 0.4);
		}
		if (detail >= 1) {
			float ray = mp.z > 0.11 ? atan(mp.y, mp.z - 0.11) * 70.0 : mp.z * 900.0;
			c *= 0.86 + 0.14 * sin(ray);
		}
	}
	if (wet > 0.5 && wet < 0.7 && fin < 0.5) {
		// a bottlenose: a dark cape along the back, a paler grey down the flanks
		// sweeping up behind the flipper, the belly palest
		float cape = smoothstep(0.35, 0.6, up + 0.18 * sin(mp.z * 2.6 + 0.6));
		c = mix(mix(PAL[19], PAL[18], 0.55), PAL[18] * 0.8, cape);
		c = mix(PAL[19], c, smoothstep(-0.75, -0.35, up));
	}
	ALBEDO = pow(clamp(c, 0.0, 1.0), vec3(2.2)) * mix(0.82 + 0.34 * n, 0.94 + 0.12 * n, w);  // (clamped: see the bird shader)
	// fur is matte and catches the light at the edge; a fish is silvered, a dolphin wet
	ROUGHNESS = fish > 0.5 ? mix(0.3 + 0.15 * n, 0.55, fin) : mix(0.9, 0.28, w);
	SPECULAR = mix(0.18, 0.55, w);
	METALLIC = fish > 0.5 ? silver * (1.0 - fin) : 0.0;
	RIM = fish > 0.5 ? 0.25 * (1.0 - fin) : 0.4 * (1.0 - w);
	RIM_TINT = 0.6;
}
"""
