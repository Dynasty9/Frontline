class_name Wildlife
extends Node3D
## (view) The life that carries on round a battle. Small birds feed in the
## fields and burst up and away from men, vehicles and gunfire; crows,
## buzzards and now and then an eagle turn in the sky, gulls along the coast;
## a heron stands in the shallows and cranes walk the bogs and fields (and go
## over high up, calling); bats flit about at night.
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
enum {SONG, BIG, DUCK, RAT, HARE, FISH, DOLPHIN, CRAB, DEER, COYOTE, BEAR, HERON_M, CRANE_M, EAGLE_M, PERCH_M}
const CAPS := [160, 16, 24, 32, 12, 112, 16, 40, 16, 8, 6, 8, 24, 6, 4]  # (the living and the dead)

## The bird shader's palette rows (and the small birds' kinds).
enum {SPARROW, STARLING, CROW, GULL, BUZZARD, BAT, DRAKE, HEN, PIGEON, SANDERLING, EAGLE, SEA_EAGLE, CRANE, HERON, BLUE_HERON, BALD_EAGLE}
## How the bird shader is told the palette row: row / this, in the green of
## each bird's custom data.
const BIRD_ROWS := 16.0
## The critter shader's palette rows.
enum {C_RAT, C_HARE, C_FISH, C_DOLPHIN, C_SEAFISH, C_CRAB}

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

## Herons (one a time, standing alone) and flocks of cranes about at once, at
## Some and at Plenty; how near (m) a man or a vehicle comes before they're up
## (they're wary); how often a heron is a great blue; how often either turns up,
## when it gets the chance, in each country; how high a wader's body is above
## its feet (m, at its own size).
const HERONS := [1, 2]
const CRANE_FLOCKS := [1, 1]
const SHY_HERON := Vector2(38.0, 75.0)
const SHY_CRANE := Vector2(70.0, 140.0)
const BLUE_ODDS := 0.08
const HERON_ODDS := {Biomes.VALLEY: 0.6, Biomes.MARSH: 1.0, Biomes.STEPPE: 0.4, Biomes.FOREST: 0.6, Biomes.DESERT: 0.15}
const CRANE_ODDS := {Biomes.VALLEY: 0.25, Biomes.MARSH: 0.85, Biomes.STEPPE: 0.6, Biomes.FOREST: 0.1, Biomes.DESERT: 0.0}
const WADER_BODY := 0.66
## How often a soaring bird that comes is an eagle, in each country (one at a
## time; a white-tailed sea eagle or a bald eagle near water or out over the
## marshes, a golden eagle or now and then a bald one over dry country).
const EAGLE_ODDS := {Biomes.VALLEY: 0.12, Biomes.MARSH: 0.1, Biomes.STEPPE: 0.2, Biomes.FOREST: 0.1, Biomes.DESERT: 0.2}

## How big each soaring bird (and bat) is against its mesh.
const SOAR_SIZE := [1.0, 1.0, 1.0, 1.15, 1.35, 1.25, 1.0, 1.0, 1.0, 1.0, 1.0, 1.1, 1.0, 1.0, 1.0, 1.05]  # (an eagle has a mesh of its own, life size)
const HEAVE_TIME := 3.5  # (seconds) a bald eagle put off its nest takes to get under way

## How close a round has to pass to hit one (m, at its own size): a small
## bird, a crow, a duck, a rat, a hare, a fish, a dolphin - a mesh each - and
## (three along the body) a deer, a coyote, a bear.
const HIT_R := [0.1, 0.3, 0.22, 0.1, 0.18, 0.14, 0.4, 0.1, 0.22, 0.14, 0.32, 0.2, 0.24, 0.5, 0.3]
## How high above its origin each lies when it's down on its side (m, at its
## own size), and how it lies: on its side, or (fish, dolphins) belly up.
const REST_Y := [0.03, 0.07, 0.02, 0.05, 0.1, -0.02, -0.12, 0.03, 0.17, 0.11, 0.3, 0.1, 0.12, 0.1, 0.1]
const REST_ROLL := [PI * 0.5, PI * 0.5, PI * 0.5, PI * 0.5, PI * 0.5, PI, PI * 0.6, PI, PI * 0.5, PI * 0.5, PI * 0.5, PI * 0.5, PI * 0.5, PI * 0.5, PI * 0.5]
## How many dead lie about at most (the oldest out of sight go first), and for how long.
const DEAD_MAX := 30
const DEAD_LIFE := 150.0
## Feathers knocked out of a bird hit, by its palette row.
const FEATHER := [Color(0.5, 0.38, 0.26), Color(0.12, 0.12, 0.12), Color(0.08, 0.08, 0.09), Color(0.92, 0.93, 0.94),
	Color(0.42, 0.3, 0.2), Color(0.0, 0.0, 0.0, 0.0), Color(0.55, 0.52, 0.46), Color(0.5, 0.4, 0.28), Color(0.6, 0.62, 0.66), Color(0.8, 0.8, 0.78),
	Color(0.3, 0.21, 0.13), Color(0.38, 0.3, 0.21), Color(0.55, 0.56, 0.58), Color(0.6, 0.62, 0.65), Color(0.4, 0.46, 0.55), Color(0.24, 0.16, 0.1)]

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
const LOD_LEN := [0.15, 0.46, 0.52, 0.28, 0.5, 0.4, 2.2, 0.3, 1.8, 1.1, 1.6, 0.95, 1.1, 2.1, 0.8]
const LOD_NEAR := 50.0
const LOD_MID := 160.0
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
var _waders: Array = []  # Wader
var _nests: WildlifeNests = null  # (built once the map's scenery is here: see _tick)
var _nests_of := -1  # (how many pieces of scenery there were when it was)
var _country := Biomes.VALLEY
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
var _look_q := Vector3.INF  # (FL_WILDLIFE_LOOK) where the camera looks, eased
var _look_xf := Transform3D.IDENTITY  # (FL_WILDLIFE_LOOK) the camera, as last placed
var _look_eye := Vector3.INF  # (FL_WILDLIFE_LOOK) where the camera is, eased behind a bird put off its nest
var _launched: Soarer = null  # (FOLLOW=nest) the last bird put off its nest, followed up as it climbs away
var _launched_t := 0.0  # and how long ago
var _followed_nest := Vector3.INF  # (FOLLOW=nest) the nest the camera keeps on (the first found with its bird home)


func _ready() -> void:
	rng.seed = int(world.settings.get("seed", 1)) * 31 + 7
	if OS.has_environment("FL_WILDLIFE_LOOK"):
		process_priority = 1000  # (after the camera rig: its framing is what's kept)
	_country = Biomes.of(world.settings)
	# every kind built three times over, finest first (see Batch), each level
	# with materials of its own that skip the detail it can't show
	var shaders := [_shader(BIRD_SHADER), _shader(CRITTER_SHADER), _shader(BEAST_SHADER)]
	var by_level: Array = []
	var mats: Array = []
	for lv in LEVELS:
		WildlifeModels.lod = lv
		by_level.append([
			WildlifeModels.bird_mesh(0.15, 0.03, 0.24, 0.06, 0.021, 0.014, Vector2(0.0, 0.012), 0.05, 0.0, 0.02),
			WildlifeModels.bird_mesh(0.46, 0.075, 1.0, 0.22, 0.055, 0.06, Vector2(0.0, 0.025), 0.13, 0.0, 0.045),
			WildlifeModels.bird_mesh(0.52, 0.1, 0.86, 0.16, 0.05, 0.055, Vector2(0.03, 0.12), 0.06, 0.085),
			WildlifeModels.rat_mesh(), WildlifeModels.hare_mesh(), WildlifeModels.fish_mesh(), WildlifeModels.dolphin_mesh(), WildlifeModels.crab_mesh(), WildlifeModels.deer_mesh(), WildlifeModels.coyote_mesh(), WildlifeModels.bear_mesh(),
			WildlifeModels.wader_mesh(false), WildlifeModels.wader_mesh(true),
			WildlifeModels.bird_mesh(0.85, 0.11, 2.1, 0.5, 0.055, 0.075, Vector2(0.03, 0.05), 0.3, 0.0, 0.1, 7),
			WildlifeModels.perched_raptor_mesh()])
		var m: Array = []
		for sh: Variant in shaders:
			var mat := ShaderMaterial.new()
			mat.shader = sh
			mat.set_shader_parameter("detail", LEVELS - 1 - lv)
			m.append(mat)
		mats.append(m)
	WildlifeModels.lod = 0
	for k in CAPS.size():
		var ms: Array = []
		var mt: Array = []
		for lv in LEVELS:
			ms.append(by_level[lv][k])
			mt.append(mats[lv][0 if k <= DUCK or k >= HERON_M else (1 if k <= CRAB else 2)])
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
		for k: int in [BIG, HERON_M, CRANE_M, EAGLE_M, PERCH_M]:
			for mi: MultiMeshInstance3D in (_b[k] as Batch).mi:
				mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if int(Settings.get_v("shadows")) > 0 \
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
	_waders.clear()
	_dead.clear()
	_fires.clear()
	for b: Variant in _b:
		(b as Batch).clear()
	_first = true
	if level == 0:
		return
	var li := level - 1
	for i: Variant in FLOCKS[li]:
		_flocks.append(Flock.new(false))
	for i: Variant in DUCKS[li]:
		_ducks.append(Flock.new(true))
	for i in int(SOARERS[li]) + 1:  # (and one for an eagle put up off its nest)
		_soarers.append(Soarer.new())
	for i: Variant in BATS[li]:
		var s := Soarer.new()
		s.kind = BAT
		_bats.append(s)
	for i in int(RATS[li] * 1.5):  # (more come out at night)
		_runners.append(Runner.new(false))
	for i: Variant in HARES[li]:
		_runners.append(Runner.new(true))
	for i: Variant in CRABS[li]:
		_crabs.append(Crab.new())
	for i: Variant in SCHOOLS[li]:
		_schools.append(School.new())
	for i: Variant in PODS[li]:
		_pods.append(Pod.new())
	for i: Variant in DEER_HERDS[li]:
		_herds.append(Herd.new(DEER))
	_herds.append(Herd.new(COYOTE))
	_herds.append(Herd.new(BEAR))
	for i: int in HERONS[li]:
		_waders.append(Wader.new(false))
	for i: int in CRANE_FLOCKS[li]:
		_waders.append(Wader.new(true))
	_plan_t = 0.0


func _process(dt: float) -> void:
	if level <= 0 or world.cam == null or world.building:
		return
	var t0 := Time.get_ticks_usec()
	_tick(dt)
	world.vp("wildlife", t0)
	if _dbg:
		_debug_report(t0, dt)
	# FL_WILDLIFE_FOLLOW=dolphins (birds, waders, heron, cranes, eagle, nest, ducks, soarer, bat, rat, hare, fish, crab, deer, coyote, bear, dead): the camera keeps on one (for a look at it)
	if OS.has_environment("FL_WILDLIFE_FOLLOW"):
		var q := _one_of(OS.get_environment("FL_WILDLIFE_FOLLOW"))
		if q.x != INF:
			# (at its own height: a flock in the air, a soaring bird, framed against the sky)
			world.cam.focus(world.cam.focus_pos.lerp(q, minf(1.0, dt * 3.0)))
			# FL_WILDLIFE_LOOK=dx,dy,dz (with FOLLOW): the camera that far off it and
			# looking at it, in the air too (the camera's own focus keeps to the ground)
			if OS.has_environment("FL_WILDLIFE_LOOK"):
				var o := OS.get_environment("FL_WILDLIFE_LOOK").split_floats(",")
				if o.size() == 3:
					_look_q = _look_q.lerp(q, minf(1.0, dt * 4.0)) if _look_q.x != INF else q
					var eye := _look_q + Vector3(o[0], o[1], o[2])
					if _launched != null and _launched.on:
						# (a bird off its nest: the camera holds and turns to watch it go,
						# then keeps 9-20 m off it, below it, so it climbs against the sky)
						_launched_t += dt
						var bird := _launched.p
						var off := Vector3(_look_eye.x - bird.x, 0.0, _look_eye.z - bird.z)
						var dist := off.length()
						var want := bird + (off / maxf(dist, 0.01)) * clampf(dist, 9.0, 20.0)
						want.y = maxf(_gy(want) + 1.8, bird.y - 4.0)
						var rate := 0.0 if _launched_t < 1.2 else minf(1.4, (_launched_t - 1.2) * 0.6)
						if dist < 7.0:
							rate = 3.0  # (never so close it fills the frame)
						_look_eye = _look_eye.lerp(want, minf(1.0, dt * rate))
						eye = _look_eye
					else:
						_look_eye = eye
					_look_xf = Transform3D(Basis.looking_at(_look_q - eye), eye)
		if _look_xf != Transform3D.IDENTITY:
			# (and once it's gone - put up, flown off - the camera stays where it
			# was rather than going back to the battle's)
			world.cam.cam.global_transform = _look_xf


## (FL_DEBUG_WILDLIFE) Every five seconds: what it costs, how many of each are
## drawn, what took fright at what, and where one of each is.
func _debug_report(t0: int, dt: float) -> void:
	_dbg_us += Time.get_ticks_usec() - t0
	_dbg_n += 1
	_dbg_t += dt
	if _dbg_t < 5.0:
		return
	var drawn: Array = []
	for b: Variant in _b:
		drawn.append((b as Batch).drawn())
	print("WILDLIFE %.3f ms/frame  drawn %s (song big duck rat hare fish dolphin crab deer coyote bear heron crane eagle perched)  reach %d  fright %s" % [_dbg_us / 1000.0 / maxf(1.0, _dbg_n), str(drawn), int(reach), str(_dbg_fright)])
	_dbg_fright.clear()
	var at := ""
	for k: String in ["birds", "waders", "heron", "cranes", "eagle", "nest", "ducks", "soarer", "bat", "rat", "hare", "fish", "dolphins", "crab", "deer", "coyote", "bear"]:
		var q := _one_of(k)
		if q.x != INF:
			at += "  %s %d,%d" % [k, int(q.x), int(q.z)]
	var down := 0
	var up := 0
	for f: Variant in _flocks:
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
		for r: Variant in world.water.rivers:
			var pts: PackedVector3Array = r.pts
			wat += "  river %d,%d" % [int(pts[pts.size() / 2].x), int(pts[pts.size() / 2].z)]
		for pd: Variant in world.water.ponds:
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
	if kind == "nest":
		# (the one nest, then its bird once it's put up: never another's)
		if _launched != null and _launched.on:
			return _launched.p
		if _followed_nest.x == INF and _nests != null:
			_followed_nest = _nests.one_home()
		return _followed_nest
	var groups: Array = {"birds": _flocks, "ducks": _ducks, "soarer": _soarers, "bat": _bats, "rat": _runners, "hare": _runners,
		"fish": _schools, "dolphins": _pods, "crab": _crabs, "deer": _herds, "coyote": _herds, "bear": _herds}.get(kind, [])
	var flying := Vector3.INF
	if kind == "heron" or kind == "cranes" or kind == "eagle":
		for w: Wader in _waders:
			if kind != "eagle" and w.on and w.crane == (kind == "cranes"):
				return w.c
		for s: Soarer in _soarers:
			if kind == "eagle" and s.on and _eagle(s):
				return s.p
		return Vector3.INF
	if kind == "waders":
		for f: Flock in _flocks:
			if f.on and f.shore:
				return f.c
	for e: Variant in groups:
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
	for f: Variant in _flocks:
		_flock(f, dt)
	for f: Variant in _ducks:
		_flock(f, dt)
	for s: Variant in _soarers:
		_soar(s, dt)
	for s: Variant in _bats:
		_soar(s, dt)
	for r: Variant in _runners:
		_run(r, dt)
	for c: Variant in _crabs:
		_crab(c, dt)
	for s: Variant in _schools:
		_swim(s, dt)
	for p: Variant in _pods:
		_pod(p, dt)
	for h: Variant in _herds:
		_herd(h, dt)
	for w: Wader in _waders:
		_wade(w, dt)
	if world.decor.size() != _nests_of:
		_nests_of = world.decor.size()
		_nests = WildlifeNests.new(world.decor)
	_nests.tick(self, dt)
	_carcasses(dt)
	if _first:
		# every kind drawn once, out of sight under the ground, so its shaders compile
		# while the battle is still being revealed: a browser compiles a shader the
		# first time it's drawn, which would otherwise be a hitch at the first rat
		for b: Variant in _b:
			for lv in LEVELS:
				(b as Batch).put_at(lv, focus + Vector3(0.0, -30.0, 0.0), Basis(), 1.0, Color(0.5, 0.0, 0.0, 0.0))
	for b: Variant in _b:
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
	for r: Variant in _runners:
		if r.hare:
			r.want = not rain
		else:
			r.want = rats < int(RATS[li] * (1.5 if night else 1.0))
			rats += 1
	for c: Variant in _crabs:
		c.want = true
	for s: Variant in _schools:
		s.want = true
	for p: Variant in _pods:
		p.want = true
	for h: Variant in _herds:
		h.want = not (h.kind == BEAR and mood == "snow")  # (a bear sleeps the winter through)
	for w: Wader in _waders:
		w.want = not night and mood != "snow"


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
	for f: Variant in _flocks:
		if f.on and not f.air and _d2(f.c, p) < r2:
			_fright("birds", "fire")
			_take_off(f, p)
	for f: Variant in _ducks:
		if f.on and not f.air and _d2(f.c, p) < r2:
			_fright("ducks", "fire")
			_take_off(f, p)
	for s: Variant in _soarers:
		if s.on and s.scared <= 0.0 and _d2(s.p, p) < r2 * 0.6:
			_fright("soarer", "fire")
			_scare(s, p)
	for s: Variant in _bats:
		if s.on and s.scared <= 0.0 and _d2(s.p, p) < r2 * 0.6:
			_scare(s, p)
	for ru: Variant in _runners:
		if ru.on and ru.state != Runner.FLEE and _d2(ru.p, p) < r2 * (0.5 if ru.hare else 0.3):
			_fright("hare" if ru.hare else "rat", "fire")
			_flee(ru, p)
	for cr: Crab in _crabs:
		if cr.on and cr.state != Crab.FLEE and _d2(cr.p, p) < r2 * 0.3:
			_fright("crab", "fire")
			_crab_flee(cr)
	for sc: Variant in _schools:
		if sc.on and _d2(sc.c, p) < r2 * 0.2:
			_dart(sc, p)
	for pd: Variant in _pods:
		if pd.on and _d2(pd.c, p) < r2 * 0.5:
			pd.aim = _yaw_away(pd.c, p)  # (turning away, not snapping round)
			pd.hurry = 8.0
	for w: Wader in _waders:
		if w.on and not w.air and _d2(w.c, p) < r2 * 2.5:
			_fright("cranes" if w.crane else "heron", "fire")
			_wader_off(w, p)
	if _nests != null:
		_nests.startle(self, p, r)
	# (big game hears a shot from further off than a hare does)
	for h: Variant in _herds:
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
	var aim := PackedFloat32Array()  # a duck afloat: the heading it's turning onto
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
		aim.remove_at(i)
		n -= 1
		if n <= 0:
			on = false

	func resize(k_v: int) -> void:
		n = k_v
		p.resize(k_v)
		was.resize(k_v)
		slot.resize(k_v)
		yaw.resize(k_v)
		act.resize(k_v)
		hop.resize(k_v)
		ph.resize(k_v)
		lag.resize(k_v)
		peck.resize(k_v)
		sp.resize(k_v)
		v.resize(k_v)
		dst.resize(k_v)
		bh.resize(k_v)
		bank.resize(k_v)
		aim.resize(k_v)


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
		f.aim[i] += sin(t * 0.37 + i * 1.9) * 0.25 * dt
	# (a duck comes round slowly onto a new heading, it never spins on the spot)
	f.yaw[i] += clampf(wrapf(f.aim[i] - y, -PI, PI), -0.9 * dt, 0.9 * dt)
	f.act[i] -= dt
	if f.act[i] <= 0.0:
		f.act[i] = rng.randf_range(1.5, 5.0)
		var to := f.c - f.p[i]
		if not _fresh(f.p[i] + fw * 1.2) or Vector2(to.x, to.z).length() > 4.5:
			f.aim[i] = atan2(-to.x, -to.z) + rng.randf_range(-0.4, 0.4)
		elif i > 0 and rng.randf() < 0.45:
			# ducks swim one after another: in behind the next one along
			var ly := f.yaw[i - 1]
			var go := f.p[i - 1] + Vector3(sin(ly), 0.0, cos(ly)) * 0.9 - f.p[i]
			if Vector2(go.x, go.z).length() > 0.4:
				f.aim[i] = atan2(-go.x, -go.z)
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
		for g: Variant in _flocks:
			_alarm(g, f, from_p)
		for g: Variant in _ducks:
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
		f.aim[i] = f.yaw[i]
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
		f.sp[i] = ((DRAKE if rng.randf() < 0.5 else HEN) if f.duck else f.kind) / BIRD_ROWS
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
	var lead: Variant = null  # (Soarer) the one it keeps company with, if any
	var dalt := 0.0  # how much higher than that one it keeps
	var alt0 := 25.0  # its height when it came
	var thermal := 20.0  # how much longer it circles in this current of air
	var lift := 0.0  # put up off its nest: how far below its height it still is, climbing
	var heave := 1.0  # and how far it is through its take-off (0 just off the nest, 1 under way)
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
	# a big bird off its nest is slow to get going: it drops off the edge,
	# then gathers way and height with deep, heavy beats
	var go := 1.0
	if s.heave < 1.0:
		s.heave = minf(1.0, s.heave + dt / HEAVE_TIME)
		go = 0.18 + 0.82 * smoothstep(0.0, 1.0, s.heave)
	s.c += s.drift * dt * go
	var spin := 1.0 + (0.7 * sin(t * 2.7 + s.k) if bat else 0.0)
	if s.glide <= 0.0:
		s.a += s.w * spin * dt * go
	var rr := s.r * ((0.55 + 0.45 * sin(t * 1.3 + s.k * 3.0)) if bat else 1.0)
	s.climb = maxf(0.0, s.climb - dt * 0.08)
	if s.heave < 0.15:
		s.lift += dt * 1.4  # (the drop)
	else:
		s.lift = maxf(0.0, s.lift - dt * (1.0 + s.lift * 0.07) * go * go)
	var h := s.alt + (1.6 * sin(t * 2.1 + s.k) if bat else 2.5 * sin(t * 0.13 + s.k)) + s.climb * 22.0 - s.lift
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
		EAGLE, SEA_EAGLE, BALD_EAGLE:
			rate = 2.1
	if s.heave < 1.0:
		s.flap = maxf(s.flap, 0.6)
		rate = lerpf(1.5, rate, s.heave)  # (slow, deep beats to begin with)
	if s.flap > 0.0:
		s.flap -= dt
		s.ph += dt * TAU * rate
		flap = sin(s.ph)
		if s.flap <= 0.0:
			s.rest = rng.randf_range(1.0, 2.5) if s.kind == CROW else (rng.randf_range(10.0, 25.0) if _eagle(s) else rng.randf_range(5.0, 14.0))
	else:
		s.rest -= dt
		# (a buzzard holds its wings up in a shallow V, a golden eagle a little
		# less, a sea eagle out flat, a great plank of a bird, a bald eagle
		# flat too, the hand just lifted)
		flap = 0.15 if s.kind == BUZZARD else (0.11 if s.kind == EAGLE else (0.07 if s.kind == BALD_EAGLE else 0.05))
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
				EAGLE:
					if rng.randf() < 0.3:  # (a golden eagle is mostly silent)
						_call("eagle", s.p, -10.0, rng.randf_range(1.1, 1.2))
				SEA_EAGLE:
					_call("eagle", s.p, -6.0, rng.randf_range(0.95, 1.05))
				BALD_EAGLE:
					# (a thin, high, chittering whistle: nothing like the scream films give it)
					if rng.randf() < 0.6:
						_call("eagle", s.p, -9.0, rng.randf_range(1.35, 1.5))
	# (a big bird's shadow can fall in view from well outside it)
	s.shown = _seen(s.p, 2.0, SEE_SMALL) if bat else _seen(s.p, 45.0, 400.0)
	if bat and not s.shown:
		return
	var bas := Basis.from_euler(Vector3(clampf(atan2(v.y, maxf(flat, 0.1)), -0.6, 0.6), hd, clampf(turn * flat / 9.8, -0.8, 0.8)))
	var b: Batch = _b[_soar_mesh(s)]
	var up := clampf(cos(s.ph), 0.0, 1.0) * 0.6 if s.flap > 0.0 and not bat else 0.0
	b.put(s.p, bas, SOAR_SIZE[s.kind], Color(0.5 + 0.5 * flap, s.kind / BIRD_ROWS, 0.0, up))


## Riding the air: a buzzard or a gull goes up turning circles in a rising
## current of warm air, and near the top sets off in a long, straight, sinking
## glide to find the next, always leaving as it comes round to face the way it
## means to go. Birds in company share the current, going round the same way a
## little above or below each other, and leave it one after another.
func _thermal(s: Soarer, dt: float) -> void:
	var ld: Variant = s.lead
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
	if s.kind != BUZZARD and s.kind != GULL and not _eagle(s):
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
		if s.kind != GULL and rng.randf() < float(EAGLE_ODDS.get(_country, 0.1)) and not _eagle_about():
			var wet := sea or _country == Biomes.MARSH or _near_water(focus)
			if wet:
				s.kind = BALD_EAGLE if rng.randf() < 0.55 else (SEA_EAGLE if rng.randf() < 0.7 else EAGLE)
			else:
				s.kind = BALD_EAGLE if rng.randf() < 0.3 else EAGLE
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
		EAGLE, SEA_EAGLE, BALD_EAGLE:
			s.r = rng.randf_range(40.0, 70.0)
			s.alt = rng.randf_range(60.0, 110.0)
	var speed := 6.0 if bat else (7.0 if s.kind == BUZZARD else (9.5 if _eagle(s) else 9.0))
	s.w = speed / s.r * (1.0 if rng.randf() < 0.5 else -1.0)
	s.k = rng.randf() * 100.0
	s.drift = Vector3.ZERO if bat else _wind_drift()
	s.climb = 0.0
	s.scared = 0.0
	s.lift = 0.0
	s.heave = 1.0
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


## A bald eagle put up off its nest at `p` by what's at `from_p` (WildlifeNests):
## from there it goes off away from it beating hard, climbing, and turns to
## soar like the rest. (It takes the place of a soaring bird that's not about,
## or one nobody is looking at.)
func launch_eagle(p: Vector3, from_p: Vector3) -> void:
	var s: Soarer = null
	for o: Soarer in _soarers:
		if not o.on:
			s = o
			break
	if s == null:
		for o: Soarer in _soarers:
			if not o.shown and not _eagle(o):
				s = o
				break
	if s == null:
		return
	for o: Soarer in _soarers:
		if o.lead == s:
			o.lead = null
	s.kind = BALD_EAGLE
	s.lead = null
	s.glide = 0.0
	s.pend = false
	s.thermal = rng.randf_range(20.0, 40.0)
	s.r = rng.randf_range(35.0, 55.0)
	s.k = rng.randf() * 100.0
	# on a circle that carries it off away from the fright at once
	var away := Vector3(p.x - from_p.x, 0.0, p.z - from_p.z)
	if away.length() < 0.1:
		away = Vector3(1.0, 0.0, 0.0)
	away = away.normalized()
	var turn := 1.0 if rng.randf() < 0.5 else -1.0
	s.w = 9.5 / s.r * turn
	s.a = atan2(-away.x * turn, away.z * turn)  # (its tangent there, _tangent, points away)
	s.c = Vector3(p.x - cos(s.a) * s.r, 0.0, p.z - sin(s.a) * s.r)
	s.p = p
	s.hd = atan2(-away.x, -away.z)
	s.cry = rng.randf_range(1.0, 3.0)
	s.on = true
	s.shown = true
	s.owed = 0.0
	_scare(s, from_p, false)
	s.climb = 0.0
	s.drift = away * 4.0
	s.alt = p.y + rng.randf_range(35.0, 55.0)
	s.alt0 = s.alt
	s.lift = s.alt + 2.5 * sin(t * 0.13 + s.k) - p.y
	s.heave = 0.0
	if _followed_nest.x == INF or p.distance_to(_followed_nest) < 1.0:
		_launched = s
		_launched_t = 0.0


## The mesh a soaring bird (or a bat) is drawn with.
static func _soar_mesh(s: Soarer) -> int:
	return SONG if s.kind == BAT else (EAGLE_M if _eagle(s) else BIG)


static func _eagle(s: Soarer) -> bool:
	return s.kind == EAGLE or s.kind == SEA_EAGLE or s.kind == BALD_EAGLE


## An eagle is about already (there's never more than a pair).
func _eagle_about() -> bool:
	for o: Soarer in _soarers:
		if o.on and _eagle(o):
			return true
	return false


## Others of its kind that come with it: a crow's mate or two close behind it
## on the same circle, gulls or a second buzzard in the same rising air.
func _company(s: Soarer) -> void:
	var most := 1 if s.kind == BUZZARD or _eagle(s) else (2 if s.kind == CROW else 3)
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


# --- herons and cranes ---------------------------------------------------------------------------

## A grey heron (now and then, one in BLUE_ODDS, a great blue) standing alone
## in the shallows or out on a bog, still as a post and now and then taking a
## slow step; or a flock of cranes walking about a bog or an open field. Both
## are wary and go up long before anyone is close: a heron croaking, with its
## neck drawn back and slow deep beats; cranes calling, necks stretched out
## ahead, falling into a V as they climb away. Cranes cross over high up too,
## calling all the way, without ever coming down.
class Wader:
	var crane := false
	var on := false
	var want := false
	var wait := 0.0
	var n := 0
	var air := false
	var c := Vector3.ZERO  # the middle of them (aloft: the leader)
	var hd := 0.0  # aloft: the way they're flying
	var speed := 10.0
	var alt := 35.0  # how high they're making for
	var ph := 0.0
	var cry := 3.0
	var shown := true
	var p := PackedVector3Array()
	var yaw := PackedFloat32Array()
	var go := PackedVector3Array()  # (on the ground) where each is stepping to
	var tmr := PackedFloat32Array()  # until each next moves
	var sz := PackedFloat32Array()
	var row := PackedFloat32Array()  # its palette row
	var lift := PackedFloat32Array()  # 0 on the ground, 1 up and in its place (each goes a moment after the last)
	var bow := PackedFloat32Array()  # how far each leans into a stab or a peck (eased, so it never snaps)

	func _init(cr: bool) -> void:
		crane = cr

	func clear() -> void:
		n = 0
		p.clear()
		yaw.clear()
		go.clear()
		tmr.clear()
		sz.clear()
		row.clear()
		lift.clear()
		bow.clear()

	func add(q: Vector3, y: float, s: float, r: int) -> void:
		n += 1
		p.append(q)
		yaw.append(y)
		go.append(q)
		tmr.append(0.0)
		sz.append(s)
		row.append(r)
		lift.append(0.0)
		bow.append(0.0)

	func remove(i: int) -> void:
		n -= 1
		p.remove_at(i)
		yaw.remove_at(i)
		go.remove_at(i)
		tmr.remove_at(i)
		sz.remove_at(i)
		row.remove_at(i)
		lift.remove_at(i)
		bow.remove_at(i)
		if n <= 0:
			on = false


func _wade(w: Wader, dt: float) -> void:
	if not w.on:
		_appear(w, _spawn_wader, dt)
		return
	var far := reach * (1.6 if w.air else 1.3)
	if _d2(w.c, focus) > far * far and _unseen(w.c + Vector3(0.0, 1.0, 0.0), 400.0):
		w.on = false
		return
	if not w.want and not w.air and _unseen(w.c, 200.0):
		w.on = false
		return
	if w.air:
		_wader_fly(w, dt)
	else:
		_wader_walk(w, dt)
	w.shown = _seen(w.c, 30.0, 420.0)
	if not w.shown:
		return
	var b: Batch = _b[CRANE_M if w.crane else HERON_M]
	for i in w.n:
		var lf := clampf(w.lift[i], 0.0, 1.0)
		var flap := 0.5
		var up := 0.0
		var pitch := 0.0
		# a stab at something in the water, a crane's peck at the ground: a
		# lean down and back up again, eased so that walking off mid-stab (or
		# taking fright) never jerks the bird upright from one frame to the next
		var bow_to := 0.0
		var st := fposmod(t * 0.37 + i * 1.7, 4.0)
		if lf <= 0.0 and w.tmr[i] > 0.0 and w.p[i].distance_squared_to(w.go[i]) < 0.01 and st < 0.6:
			bow_to = sin(st / 0.6 * PI)
		w.bow[i] = lerpf(w.bow[i], bow_to, minf(1.0, dt * 6.0))
		if lf > 0.0:
			var ph: float = w.ph + i * 0.9
			flap = 0.5 + 0.5 * sin(ph)
			up = clampf(cos(ph), 0.0, 1.0) * 0.5
			pitch = 0.12 * (1.0 - lf)  # (beating hard up off the ground)
		pitch -= 0.22 * w.bow[i]
		b.put(w.p[i], Basis.from_euler(Vector3(pitch, w.yaw[i], 0.0)), w.sz[i], Color(flap, w.row[i] / BIRD_ROWS, 1.0 - lf, up))


## On the ground: a heron mostly stands, now and then a slow step or two; cranes
## walk about feeding, never far from each other. Anyone the player can see
## coming near, and they're up and away.
func _wader_walk(w: Wader, dt: float) -> void:
	if _scanned:
		var shy := SHY_CRANE if w.crane else SHY_HERON
		var ti := _threat(w.c, shy.x, shy.y)
		if ti >= 0:
			_fright("cranes" if w.crane else "heron", "man" if _big[ti] == 0 else "vehicle")
			_wader_off(w, _threats[ti])
			return
	var pace := 0.45 if w.crane else 0.22
	var mid := Vector3.ZERO
	for i in w.n:
		var q: Vector3 = w.p[i]
		var to: Vector3 = w.go[i] - q
		to.y = 0.0
		if to.length() > 0.05:
			var stp := minf(to.length(), pace * dt)
			q += to.normalized() * stp
			w.yaw[i] = lerp_angle(w.yaw[i], atan2(-to.x, -to.z), minf(1.0, dt * 3.0))
		else:
			w.tmr[i] -= dt
			if w.tmr[i] <= 0.0:
				w.tmr[i] = rng.randf_range(2.0, 6.0) if w.crane else rng.randf_range(4.0, 14.0)
				if rng.randf() < (0.7 if w.crane else 0.35):
					var a := rng.randf() * TAU
					var nq := q + Vector3(cos(a), 0.0, sin(a)) * rng.randf_range(0.6, 2.5 if w.crane else 1.4)
					# (keeping together, and to where each likes to be)
					if w.crane and _d2(nq, w.c) > 7.0 * 7.0:
						nq = q + (w.c - q).normalized() * 1.5
					if _wader_spot(nq, w.crane):
						w.go[i] = nq
		q.y = _gy(q)
		w.p[i] = q
		mid += q
	if w.n > 0:
		w.c = mid / w.n


## Up and away from from_p, all of them, one after another.
func _wader_off(w: Wader, from_p: Vector3) -> void:
	if w.air:
		return
	w.air = true
	w.hd = _yaw_away(w.c, from_p) + rng.randf_range(-0.5, 0.5)
	w.speed = rng.randf_range(12.0, 14.0) if w.crane else rng.randf_range(9.0, 10.5)
	w.alt = rng.randf_range(40.0, 60.0) if w.crane else rng.randf_range(22.0, 34.0)
	w.c.y = _gy(w.c)
	w.ph = rng.randf() * TAU
	for i in w.n:
		w.lift[i] = -rng.randf_range(0.0, 0.25) - i * 0.18  # (one after another)
	if w.crane:
		_call("crane", w.c, -4.0, rng.randf_range(0.95, 1.05), true)
	else:
		_call("heron", w.c, -5.0, rng.randf_range(0.92, 1.05), true)
	w.cry = rng.randf_range(1.5, 4.0)


## In the air: on the way they're going, climbing; cranes fall in behind the
## leader in a V, each a little out to one side of the one ahead.
func _wader_fly(w: Wader, dt: float) -> void:
	var fwd := Vector3(-sin(w.hd), 0.0, -cos(w.hd))
	var right := Vector3(-fwd.z, 0.0, fwd.x)
	w.c += fwd * w.speed * dt
	var floor_y := _gy(w.c) if _in_map(w.c) else w.c.y - w.alt
	var want_y := floor_y + w.alt
	w.c.y = move_toward(w.c.y, want_y, (3.0 if w.c.y < want_y else 0.8) * dt)
	w.ph += dt * TAU * (2.5 if w.crane else 2.1)
	for i in w.n:
		var rank := (i + 1) / 2
		var side := 0.0 if i == 0 else (1.0 if i % 2 == 1 else -1.0)
		var slot := w.c + right * side * 1.7 * rank * w.sz[i] - fwd * 2.3 * rank * w.sz[i]
		slot.y += sin(t * 0.7 + i) * 0.3
		var lf: float = w.lift[i]
		if lf < 0.0:
			w.lift[i] = lf + dt  # (not yet: still on the ground)
		elif lf < 1.0:
			# (from where it stood up into its place, beating hard)
			w.lift[i] = minf(1.0, lf + dt * 0.7)
			w.p[i] = w.p[i].lerp(slot, minf(1.0, dt * (0.6 + 2.5 * lf)))
			w.yaw[i] = lerp_angle(w.yaw[i], w.hd, minf(1.0, dt * 2.5))
		else:
			w.p[i] = slot
			w.yaw[i] = w.hd
	w.cry -= dt
	if w.cry <= 0.0:
		w.cry = rng.randf_range(2.0, 5.0) if w.crane else rng.randf_range(8.0, 20.0)
		if cam_pos.distance_to(w.c) < 260.0:
			if w.crane:
				_call("crane", w.c, -6.0, rng.randf_range(0.93, 1.07), true)
			elif rng.randf() < 0.3:
				_call("heron", w.c, -9.0, rng.randf_range(0.92, 1.05))


## Where a heron fishes (the shallows, a bog's pools) or cranes feed (a bog, or
## open fields well away from the woods and the town).
func _wader_spot(q: Vector3, crane: bool) -> bool:
	if not _in_map(q) or _solid(q) or world.water.on_deck(q):
		return false
	var k := world.terrain.kind_at(q)
	if k == TerrainMap.BOG:
		return true
	if crane:
		return k == TerrainMap.GROUND and not _town(q) and _woodland(q) < 0.05
	if k == TerrainMap.SHALLOW or k == TerrainMap.FORD:
		return true
	return k == TerrainMap.WATER and world.terrain.deform_at(q) > WaterMap.LEVEL - 0.45


## Somewhere near the camera's focus a heron or cranes might be: round the
## edges of ponds and along rivers, out on the bogs (cranes: the open fields too).
func _wader_place(crane: bool) -> Vector3:
	var wm: WaterMap = world.water
	for k in 14:
		var q := Vector3.INF
		var pick := rng.randi() % 3
		if pick == 0 and not wm.bogs.is_empty():
			var bg: Dictionary = wm.bogs[rng.randi() % wm.bogs.size()]
			var a := rng.randf() * TAU
			q = (bg.c as Vector3) + Vector3(cos(a), 0.0, sin(a)) * float(bg.r) * rng.randf_range(0.0, 0.8)
		elif pick == 1 and not crane and not wm.ponds.is_empty():
			var pd: Dictionary = wm.ponds[rng.randi() % wm.ponds.size()]
			var a := rng.randf() * TAU
			q = (pd.c as Vector3) + Vector3(cos(a), 0.0, sin(a)) * float(pd.r) * rng.randf_range(0.82, 1.0)
		elif pick == 1 and not crane and not wm.rivers.is_empty():
			var rv: Dictionary = wm.rivers[rng.randi() % wm.rivers.size()]
			var pts: PackedVector3Array = rv.pts
			if pts.size() >= 2:
				var j := rng.randi() % (pts.size() - 1)
				var along := pts[j + 1] - pts[j]
				var off := Vector3(-along.z, 0.0, along.x).normalized() * float(rv.w) * 0.5 * rng.randf_range(0.8, 1.0) * (1.0 if rng.randf() < 0.5 else -1.0)
				q = pts[j].lerp(pts[j + 1], rng.randf()) + off
		else:
			q = _around(0.2, 0.95)
		q.y = 0.0
		if _d2(q, focus) > reach * reach * 0.9 or not _wader_spot(q, crane):
			continue
		q.y = _gy(q)
		if _unseen(q + Vector3(0.0, 1.0, 0.0), 300.0):
			return q
	return Vector3.INF


func _spawn_wader(w: Wader) -> void:
	w.clear()
	w.air = false
	var odds: float = (CRANE_ODDS if w.crane else HERON_ODDS).get(_country, 0.3)
	if rng.randf() >= odds:
		w.wait = rng.randf_range(20.0, 45.0)
		return
	var cross := w.crane and rng.randf() < 0.35
	var q := Vector3.INF
	if cross:
		# a skein going over, high up, across the camera's surroundings
		var a := rng.randf() * TAU
		q = focus + Vector3(cos(a), 0.0, sin(a)) * reach * 1.25
		q.y = _gy(Vector3(clampf(q.x, -MapDims.HALF + 3.0, MapDims.HALF - 3.0), 0.0, clampf(q.z, -MapDims.HALF + 3.0, MapDims.HALF - 3.0))) + rng.randf_range(45.0, 70.0)
	else:
		q = _wader_place(w.crane)
	if q.x == INF:
		w.wait = rng.randf_range(6.0, 12.0)
		return
	var num := 1
	if w.crane:
		num = rng.randi_range(4, 12 if _country == Biomes.MARSH or _country == Biomes.STEPPE else 7)
	w.c = q
	for i in num:
		var s := rng.randf_range(0.92, 1.08)
		var r := CRANE
		if not w.crane:
			r = BLUE_HERON if rng.randf() < BLUE_ODDS else HERON
			s *= 1.15 if r == BLUE_HERON else 1.0  # (a great blue stands taller than a grey)
		var at := q
		if w.crane and not cross:
			for tries in 4:
				at = q + Vector3(rng.randf_range(-6.0, 6.0), 0.0, rng.randf_range(-6.0, 6.0))
				if _wader_spot(at, true):
					break
				at = q
			at.y = _gy(at)
		w.add(at, rng.randf() * TAU, s, r)
	w.on = true
	w.cry = rng.randf_range(2.0, 6.0)
	if cross:
		w.air = true
		w.hd = atan2(-(focus.x - q.x), -(focus.z - q.z)) + rng.randf_range(-0.5, 0.5)
		w.speed = rng.randf_range(13.0, 15.0)
		w.alt = q.y - _gy(focus)
		w.ph = rng.randf() * TAU
		for i in w.n:
			w.lift[i] = 1.0
		_wader_fly(w, 0.0)


## A heron or crane killed (the rest go up).
func _kill_wader(w: Wader, i: int, v: Vector3) -> void:
	var r: int = int(w.row[i])
	var mesh := CRANE_M if w.crane else HERON_M
	var q: Vector3 = w.p[i] + Vector3(0.0, (WADER_BODY if w.air and w.lift[i] > 0.0 else REST_Y[mesh]) * w.sz[i], 0.0)
	_kill(CRANE_M if w.crane else HERON_M, q, v, w.yaw[i], w.sz[i], Color(0.62, r / BIRD_ROWS, 0.35, 0.0), FEATHER[r])
	w.remove(i)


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
			for d: float in [1.5, 3.0, 5.0]:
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
	return k != TerrainMap.WATER and k != TerrainMap.SHALLOW and k != TerrainMap.FORD and k != TerrainMap.TRENCH and (not hare or k != TerrainMap.ROAD)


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
			for d: Variant in [0.8, -0.8, 1.6, -1.6, PI]:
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
			for d: Variant in [0.7, -0.7, 1.4, -1.4, 2.2, -2.2, PI]:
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


## Something a bored man by `from`, facing `fwd`, might take a shot at: the
## nearest animal in his arc within `range_m` that's out where he can see it
## (sitting, feeding, grazing, not already running), as [where a round would
## hit it, Personality.Q_*], or [] if there's none. A hunter only looks at
## game: deer, hares, ducks and the coyote after the scraps.
func quarry(from: Vector3, fwd: Vector3, range_m: float, game_only: bool) -> Array:
	if level <= 0:
		return []
	var best: Array = []
	var bd := range_m * range_m
	for r: Runner in _runners:
		if not r.on or r.state == Runner.FLEE or (game_only and not r.hare):
			continue
		var mesh := HARE if r.hare else RAT
		var d := _in_arc(from, fwd, r.p, bd)
		if d >= 0.0:
			bd = d
			best = [r.p + Vector3(0.0, REST_Y[mesh], 0.0), Personality.Q_HARE if r.hare else Personality.Q_RAT]
	for h: Herd in _herds:
		if not h.on or h.kind == BEAR or h.mode == Herd.FLEE:
			continue
		var by: float = BACK_Y[h.kind - DEER]
		for i in h.n:
			var d := _in_arc(from, fwd, h.p[i], bd)
			if d >= 0.0:
				bd = d
				best = [Vector3(h.p[i].x, _gy(h.p[i]) + by * h.sz[i] * 0.8, h.p[i].z), Personality.Q_DEER if h.kind == DEER else Personality.Q_COYOTE]
	for g in 2:
		for f: Flock in (_flocks if g == 0 else _ducks):
			if not f.on or f.air or f.n <= 0 or (game_only and not f.duck):
				continue
			var mesh := DUCK if f.duck else SONG
			var q := Vector3(f.p[0].x, f.gy + REST_Y[mesh] * f.sz, f.p[0].z)
			var d := _in_arc(from, fwd, q, bd)
			if d >= 0.0:
				bd = d
				best = [q, Personality.Q_DUCK if f.duck else Personality.Q_BIRD]
	return best


## How far (squared) `q` is from `from` if it's in front of him (within 50
## degrees), past arm's length and nearer than `bd`; else -1.
static func _in_arc(from: Vector3, fwd: Vector3, q: Vector3, bd: float) -> float:
	var to := Vector3(q.x - from.x, 0.0, q.z - from.z)
	var d := to.length_squared()
	if d >= bd or d < 64.0:
		return -1.0
	return d if to.dot(fwd) > 0.64 * sqrt(d) else -1.0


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
			var mesh := _soar_mesh(s)
			var hr: float = HIT_R[mesh] * float(SOAR_SIZE[s.kind])
			if d2 < hr * hr:
				_kill(mesh, s.p, Vector3(-sin(s.hd), 0.0, -cos(s.hd)) * 6.0 + dir * 2.0, s.hd, SOAR_SIZE[s.kind], Color(0.62, s.kind / BIRD_ROWS, 0.35, 0.0), FEATHER[s.kind])
				s.on = false
			elif d2 < 12.0 * 12.0 and s.scared <= 0.0:
				_scare(s, a + ab * _seg_t(a, ab, ll, s.p))
	for w: Wader in _waders:
		if not w.on or (_seg_d2(a, ab, ll, w.c) > 40.0 * 40.0 and _d2(b, w.c) > 30.0 * 30.0):
			continue
		var wm := CRANE_M if w.crane else HERON_M
		for i in range(w.n - 1, -1, -1):
			var q: Vector3 = w.p[i] + Vector3(0.0, WADER_BODY * w.sz[i], 0.0)
			var hr: float = HIT_R[wm] * w.sz[i]
			if _seg_d2(a, ab, ll, q) < hr * hr:
				_kill_wader(w, i, dir * 2.0 + Vector3(0.0, 1.0, 0.0))
		if w.on and not w.air:
			_fright("cranes" if w.crane else "heron", "round")
			_wader_off(w, a + ab * _seg_t(a, ab, ll, w.c))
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
				var mesh := _soar_mesh(s)
				_kill(mesh, s.p, (s.p - p).normalized() * 6.0, s.hd, SOAR_SIZE[s.kind], Color(0.62, s.kind / BIRD_ROWS, 0.35, 0.0), FEATHER[s.kind])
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
	for w: Wader in _waders:
		if not w.on or _d2(w.c, p) > pow(kr + 25.0, 2.0):
			continue
		for i in range(w.n - 1, -1, -1):
			var q: Vector3 = w.p[i] + Vector3(0.0, WADER_BODY * w.sz[i], 0.0)
			if q.distance_squared_to(p) < kr2 * 1.2:
				_kill_wader(w, i, (q - p).normalized() * (3.0 + 4.0 * size) + Vector3(0.0, 2.0 + 2.0 * size, 0.0))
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
	var sp: int = int(f.sp[i] * BIRD_ROWS + 0.5)
	_kill(mesh, q, v, f.yaw[i] if not f.air else f.hd, f.sz, Color(0.62, f.sp[i], 0.35, 0.0), FEATHER[sp])
	f.remove(i)


## Something killed at p, moving at v: a puff of blood (and feathers, from a
## bird), the rest nearby take fright, and the body falls and lies there.
func _kill(mesh: int, p: Vector3, v: Vector3, yaw: float, sz: float, c: Color, feather := Color(0, 0, 0, 0)) -> void:
	_fright(["bird", "crow", "duck", "rat", "hare", "fish", "dolphin", "crab", "deer", "coyote", "bear", "heron", "crane", "eagle"][mesh], "killed")
	var k := Carcass.new()
	k.b = mesh
	k.p = p
	k.v = v
	k.yaw = yaw
	k.sz = sz
	k.c = c
	k.side = 1.0 if rng.randf() < 0.5 else -1.0
	k.tumble = rng.randf_range(4.0, 9.0) if v.length() > 2.0 and (mesh < DEER or mesh == EAGLE_M) else 0.0  # (a deer doesn't cartwheel)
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
	if k == TerrainMap.WATER or k == TerrainMap.SHALLOW or k == TerrainMap.FORD or k == TerrainMap.TRENCH:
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


## Water about the camera's surroundings: a river, a pond, a lake (where a
## fish-eating eagle hunts). A few looks round a ring, when one comes.
func _near_water(c: Vector3) -> bool:
	for k in 9:
		var q := c if k == 8 else c + Vector3(WOOD_RING[k].x, 0.0, WOOD_RING[k].y) * reach * 0.06
		if _in_map(q):
			var b: int = world.terrain.base[world.terrain.idx_of(q)]
			if b == TerrainMap.WATER or b == TerrainMap.SHALLOW:
				return true
	return false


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
	var body_len := 1.0

	func _init(meshes: Array, mats: Array, size: int, length: float) -> void:
		body_len = length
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
			var l := body_len * s * Batch.reach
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


# --- shaders (their bodies are in scripts/shaders/wildlife/*.gdshaderinc) -----------------

## Deer, coyotes and bears. INSTANCE_CUSTOM: r how far through a stride, g the
## species (/ 8) plus a tenth of how far up on its hind legs (a bear) or of
## whether he has antlers (a deer), b how far
## the legs swing (rad), a the gait (0 walk, 1 trot, 2 gallop) twice over plus
## how far the head is down (0..1).
static var BEAST_SHADER: String = preload("res://scripts/shaders/wildlife/beast.gdshaderinc").code


## Small birds, soaring birds, bats and ducks. INSTANCE_CUSTOM: r the wings'
## beat (0 down, 0.5 level, 1 up), g the species, b how far they're folded,
## a how far through an upstroke (a small bird half-folds its wings coming up).
static var BIRD_SHADER: String = preload("res://scripts/shaders/wildlife/bird.gdshaderinc").code

## Rats, hares, fish and dolphins. INSTANCE_CUSTOM: r how far through a beat
## of the tail (or flukes), g the species, b how hard it beats (m), a 1 when
## it beats up and down (a dolphin) rather than side to side.
static var CRITTER_SHADER: String = preload("res://scripts/shaders/wildlife/critter.gdshaderinc").code
