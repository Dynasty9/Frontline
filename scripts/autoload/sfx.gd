extends Node
## Synthesised effects and recorded heavy vehicle sounds share the spatial mixer.
## Every player feeds one of the mixer's buses, so music, effects, ambience and
## the interface each have their own volume (Settings sets the levels).

const RATE := 22050
## The mixer: each of these feeds Master.
const BUSES := ["Music", "Effects", "Ambience", "Interface"]

const RECORDINGS := {
	"tracked_engine": "res://assets/audio/tracked/diesel.wav",
	"turbine_engine": "res://assets/audio/tracked/turbine.wav",
	"abrams_tracks": "res://assets/audio/tracked/abrams-tracks.wav",
	"track_links": "res://assets/audio/tracked/running-gear.wav",
	"hull_strike": "res://assets/audio/tracked/strike.wav",
	"tank_report": "res://assets/audio/tracked/report.wav",
}

var streams := {}
var _cabin_filters := {}

const EFFECT_RANGE := 300.0
var pool: Array = []
var pool_i := 0
var ui_player: AudioStreamPlayer
var ui_pool: Array = []  # interface sounds overlap (a whoosh under an impact, ticks over both)
var ui_i := 0
var enabled := true
var _last := {}  # name -> msec, throttles very frequent sounds
var far_pool: Array = []  # non-positional players for things heard from far away (aircraft, gunship fire)
var far_i := 0

## Sound takes time to reach you: a shell bursting 300 m off flashes, and its
## bang arrives nearly a second later. This is the speed it travels at.
const SOUND_SPEED := 343.0
## Longest wait for a sound to arrive. Further than this it plays late anyway,
## rather than stacking up long after the battle has moved on.
const MAX_TRAVEL := 1.25
## Nearer than this, a sound arrives at once: the wait would be too short to hear.
const TRAVEL_FROM := 25.0
## Where the player is listening from, for travel time and near misses. The
## battle camera sets it to the ground it looks at (the commander stands there,
## not up where the camera hangs) together with `ear_cam`; while some other
## camera is drawing, the ear is that camera.
var ear := Vector3.INF
var ear_cam: Camera3D = null
## Sounds on their way: [when (msec), far?, name, where, dB, pitch, bus].
var _due: Array = []
## Bangs big enough to roll on past the positional players' range: each is
## also heard as a muffled thump out to a couple of kilometres (Vector2: its
## level just past the range, and how far out it can still be heard, as a
## multiple of EFFECT_RANGE).
const ROLLS_ON := {
	"big_boom": Vector2(-5.0, 7.0), "ac105": Vector2(-6.0, 7.0), "explosion": Vector2(-8.0, 5.5),
	"cannon": Vector2(-9.0, 5.0), "mortar": Vector2(-12.0, 4.0), "small_boom": Vector2(-15.0, 3.0),
}
const FAR_BOOMS := 4
var _snap_ms := 0
## FL_DEBUG_SOUND=1: print each battle sound as it's made, how far off it's
## heard and how long it takes to arrive.
var _debug := OS.has_environment("FL_DEBUG_SOUND")
# the sounds being made: the worker threads' task, and what it's making
var _synth := -1
var _recipes_made: Array = []
var _made: Array = []


func _ready() -> void:
	_setup_buses()
	set_process(false)
	if DisplayServer.get_name() == "headless":
		enabled = false
		if dump_dir() == "":
			return
	# The procedural sounds are made at start-up. None depends on another, so they're
	# made side by side on the worker threads, each with random numbers of its
	# own (seeded by its name, so it sounds the same every launch): the global
	# ones aren't safe to share between threads. Nothing waits for them while
	# the menu is being built; the first synthesised sound asked for before they're done
	# waits for the rest (_ensure).
	_recipes_made = _recipes()
	_made.resize(_recipes_made.size())  # each worker fills in only its own slot
	_synth = WorkerThreadPool.add_group_task(_make.bind(_recipes_made, _made), _recipes_made.size(), -1, true, "Sound synthesis")
	set_process(true)
	for i in 32:
		var p := AudioStreamPlayer3D.new()
		p.unit_size = 14.0
		p.max_distance = EFFECT_RANGE
		p.attenuation_model = AudioStreamPlayer3D.ATTENUATION_INVERSE_DISTANCE
		p.panning_strength = 0.8
		p.bus = &"Effects"
		add_child(p)
		pool.append(p)
	for i in 5:
		var up := AudioStreamPlayer.new()
		up.bus = &"Interface"
		add_child(up)
		ui_pool.append(up)
	ui_player = ui_pool[0]
	for i in 6:
		var fp := AudioStreamPlayer.new()
		fp.bus = &"Effects"
		add_child(fp)
		far_pool.append(fp)


func _process(_dt: float) -> void:
	if _synth >= 0 and WorkerThreadPool.is_group_task_completed(_synth):
		_ensure()
	if not _due.is_empty():
		var now := Time.get_ticks_msec()
		var i := 0
		while i < _due.size():
			var d: Array = _due[i]
			if int(d[0]) > now:
				i += 1
				continue
			_due.remove_at(i)
			var sound := stream(String(d[2]))
			if sound == null:
				continue
			if bool(d[1]):
				_far_now(sound, float(d[4]), float(d[5]), 0.0, d[6])
			else:
				_play_now(sound, d[3], float(d[4]), float(d[5]), d[6])
	set_process(_synth >= 0 or not _due.is_empty())


## The sounds, once they're all made (waiting for them if they aren't yet).
func _ensure() -> void:
	if _synth < 0:
		return
	WorkerThreadPool.wait_for_group_task_completion(_synth)
	_synth = -1
	for i in _recipes_made.size():
		streams[_recipes_made[i][0]] = _made[i]
	_recipes_made = []
	_made = []
	set_process(not _due.is_empty())


## One sound, for a player of your own (null if there's no such sound).
func stream(sname: String) -> AudioStream:
	if not streams.has(sname):
		if RECORDINGS.has(sname):
			streams[sname] = load(RECORDINGS[sname])
		else:
			_ensure()
	return streams.get(sname)


## Every sound: its name, and the synthesis that makes it (called with the
## sound's own RandomNumberGenerator).
func _recipes() -> Array:
	return [
		["rifle", _gun.bind(0.16, 0.9, 1400.0, 0.55)],
		["smg", _gun.bind(0.12, 0.7, 1800.0, 0.4)],
		["mg", _gun.bind(0.14, 0.95, 1100.0, 0.6)],
		["pistol", _gun.bind(0.11, 0.6, 2200.0, 0.35)],
		["sniper", _sniper],
		["hmg", _gun.bind(0.26, 1.0, 650.0, 1.1)],
		["gmg", _gun.bind(0.22, 0.85, 420.0, 1.3)],  # a deep thump per grenade
		["ac", _gun.bind(0.3, 1.0, 520.0, 1.35)],  # autocannon bark
		["minigun", _gun.bind(0.07, 0.75, 1600.0, 0.35)],
		["mortar", _boom.bind(0.45, 0.55, 130.0)],
		["whistle", _whistle],
		["cannon", _boom.bind(1.4, 0.8, 70.0)],
		["explosion", _boom.bind(2.05, 1.0, 55.0)],
		["small_boom", _boom.bind(0.95, 0.7, 90.0)],
		["ricochet", _ricochet],
		# a round striking what it hit, heard close by (Fx._shot)
		["hit_dirt_0", _hit_dirt],
		["hit_dirt_1", _hit_dirt],
		["hit_stone_0", _hit_stone],
		["hit_stone_1", _hit_stone],
		["hit_metal_0", _hit_metal],
		["hit_metal_1", _hit_metal],
		["hit_wood", _hit_wood],
		["hit_flesh", _hit_flesh],
		["drone", _drone_loop],
		["launch", _whoosh],
		["thud", _thud],
		["click", _click],
		["geiger", _geiger],
		["squelch", _squelch],
		["objective", _chime.bind([660.0, 880.0])],
		["siren", _siren],
		["objective_done", _chime.bind([660.0, 880.0, 1320.0])],
		["objective_failed", _chime.bind([520.0, 390.0])],
		["ping", _pip.bind([1320.0, 1760.0], 0.065)],
		["ping_alert", _pip.bind([1560.0, 1170.0, 1560.0], 0.06)],
		["build", _knock],
		["door_kick", _door_kick],
		["door", _creak],
		["jet", _jet],
		["jet_engine", _airflow_loop.bind(true)],
		["falling_air", _airflow_loop.bind(false)],
		["rack_release", _rack_release],
		["big_boom", _boom.bind(2.6, 1.0, 38.0)],
		["nuke_boom", _boom.bind(6.5, 1.0, 19.0)],  # a nuclear burst: the crack, then the long roll of it (NukeFx)
		["rotor", _rotor_loop],
		["wind", _wind_loop],
		["far_gun_0", _far_gun],
		["far_gun_1", _far_gun],
		["far_gun_2", _far_gun],
		["far_gun_3", _far_gun],
		["far_gun_4", _far_gun],
		["far_boom_0", _far_boom],
		["far_boom_1", _far_boom],
		["far_boom_2", _far_boom],
		["far_boom_3", _far_boom],
		# under a shell's bang, heard close (blast_layers)
		["boom_sub_0", _boom_sub],
		["boom_sub_1", _boom_sub],
		["debris_rain_0", _debris_rain],
		["debris_rain_1", _debris_rain],
		["ear_ring", _ear_ring],  # (shell_shock)
		["snap_0", _snap],
		["snap_1", _snap],
		["snap_2", _snap],
		["far_mg_0", _far_mg],
		["far_mg_1", _far_mg],
		["far_mg_2", _far_mg],
		["rain", _rain_loop],
		["thunder", _thunder],
		["brrt", _burst.bind(2.65, 65.0, 0.16, 1.0, 1.55)],
		["ac25", _burst.bind(1.3, 30.0, 0.3, 0.55, 0.95)],
		["ac40", _boom.bind(0.9, 0.95, 92.0)],
		["ac105", _boom.bind(3.0, 1.0, 34.0)],
		["prop", _prop_loop],
		["arty_whistle", _incoming],
		["fire", _fire_loop],
		["collapse", _collapse],
		["cook_off", _cook_off],
		# wildlife (wildlife.gd), on the ambience
		["birdsong", _birdsong],
		["birdsong2", _birdsong],
		["flutter", _flutter],
		["coo", _coo],
		["caw", _caw],
		["gull", _gull],
		["crane", _crane_call],
		["heron", _heron_call],
		["eagle", _eagle_call],
		["plop", _plop],
		["splash", _splash],
		["squeak", _squeak],
		# the stats screens and the end of a battle
		["ui_whoosh", _ui_whoosh],
		["ui_tick", _ui_tick],
		["ui_slam", _ui_slam.bind(false)],
		["ui_slam_low", _ui_slam.bind(true)],
		["ui_medal", _ui_medal],
		# grenades (projectile.gd)
		["grenade_bounce", _grenade_bounce],
		["spoon", _spoon],
		["smoke_pop", _smoke_pop],
		# the commander's own body, heard through his ears (commander_view.gd)
		["step", _step.bind(0.0)],
		["step2", _step.bind(0.0)],
		["land", _step.bind(1.0)],
		["mag_out", _mag.bind(false)],
		["mag_in", _mag.bind(true)],
	]


## (On a worker thread.) Makes sound i of the recipes into made[i]. A recipe
## several sounds share (_gun, _boom, _burst...) and the helpers they all call
## (_wav, _normalize, _seamless) run on several threads at once, so they keep
## to typed values and never divide whole numbers with / or %: that can crash
## (see HNav.build_all).
func _make(i: int, recipes: Array, made: Array) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(String(recipes[i][0]))
	made[i] = (recipes[i][1] as Callable).call(rng)


func _setup_buses() -> void:
	for b: Variant in BUSES:
		if AudioServer.get_bus_index(b) >= 0:
			continue
		var i := AudioServer.bus_count
		AudioServer.add_bus(i)
		AudioServer.set_bus_name(i, b)
		AudioServer.set_bus_send(i, &"Master")
	# a limiter last on the master: a dozen shells landing at once get as loud
	# as the speakers go, not clipped into crackle
	if AudioServer.get_bus_effect_count(0) == 0:
		AudioServer.add_bus_effect(0, AudioEffectHardLimiter.new())


## The turret muffles exterior sounds. Interface and music keep their own mix.
func cabin_listening(inside: bool) -> void:
	if not enabled or (not inside and _cabin_filters.is_empty()):
		return
	for bus_name: StringName in [&"Effects", &"Ambience"]:
		var bus := AudioServer.get_bus_index(bus_name)
		if not _cabin_filters.has(bus_name):
			var filter := AudioEffectLowPassFilter.new()
			filter.cutoff_hz = 1450.0
			_cabin_filters[bus_name] = AudioServer.get_bus_effect_count(bus)
			AudioServer.add_bus_effect(bus, filter)
		AudioServer.set_bus_effect_enabled(bus, _cabin_filters[bus_name], inside)


## --sound-dump=DIR: write every synthesised sound to DIR as a WAV and quit
## (main.gd), so a sound can be listened to or measured on its own.
func dump_dir() -> String:
	for a in OS.get_cmdline_user_args():
		if String(a).begins_with("--sound-dump="):
			return String(a).substr(13)
	return ""


func dump(dir: String) -> void:
	_ensure()
	for sname: Variant in RECORDINGS:
		stream(sname)
	DirAccess.make_dir_recursive_absolute(dir)
	for k: Variant in streams:
		(streams[k] as AudioStreamWAV).save_to_wav(dir.path_join(String(k) + ".wav"))


## Where travel time and near misses are measured from (INF: no camera).
func ear_at() -> Vector3:
	var c := get_viewport().get_camera_3d() if is_inside_tree() else null
	if ear != Vector3.INF and is_instance_valid(ear_cam) and ear_cam == c:
		return ear
	return c.global_position if c else Vector3.INF


## How long a sound made at `pos` takes to reach the listener, in seconds.
func travel_time(pos: Vector3) -> float:
	var e := ear_at()
	if e == Vector3.INF:
		return 0.0
	var d := e.distance_to(pos)
	return 0.0 if d < TRAVEL_FROM else minf(d / SOUND_SPEED, MAX_TRAVEL)


## A sound at `pos`, heard when it gets to the listener (`travel` false: now,
## for a caller that has timed it itself). The film's own buses mix their own
## microphone delays, so only the battle's Effects bus waits. A big bang also
## rolls on as a muffled thump past the range of the positional players.
func play(sname: String, pos: Vector3, vol_db := 0.0, pitch := 1.0, bus := &"Effects", travel := true, delay := 0.0) -> void:
	if not enabled:
		return
	var sound := stream(sname)
	if sound == null:
		return
	var now := Time.get_ticks_msec()
	var key := sname + str(int(pos.x / 8)) + str(int(pos.z / 8))
	if now - int(_last.get(key, 0)) < 25:
		return
	_last[key] = now
	var wait := (travel_time(pos) if travel and bus == &"Effects" else 0.0) + delay
	var c := get_viewport().get_camera_3d()
	var heard := c.global_position.distance_to(pos) if c else 0.0
	if _debug:
		print("SOUND %s heard=%.0f wait=%.2f roll=%s" % [sname, heard, wait, ROLLS_ON.has(sname) and heard > EFFECT_RANGE * 0.6])
	if heard < EFFECT_RANGE:
		if wait > 0.0:
			_due.append([now + int(wait * 1000.0), false, sname, pos, vol_db, pitch, bus])
			set_process(true)
		else:
			_play_now(sound, pos, vol_db, pitch, bus)
	if travel and ROLLS_ON.has(sname):
		_roll_on(sname, heard, bus, now)


## The far-off thump of a big bang: fading in over the last stretch of the
## positional players' range (so the two cross over), then falling away with
## distance until it's lost.
func _roll_on(sname: String, heard: float, bus: StringName, now: int) -> void:
	var r: Vector2 = ROLLS_ON[sname]
	var frac := heard / EFFECT_RANGE
	if frac < 0.6 or frac > r.y:
		return
	var level := r.x - 10.0 * maxf(0.0, frac - 1.0) + linear_to_db(maxf(0.001, smoothstep(0.6, 1.0, frac)))
	var far_name := "far_boom_%d" % (randi() % FAR_BOOMS)
	# (out here the bang arrives late however far off the camera hangs)
	var late := minf(heard / SOUND_SPEED, MAX_TRAVEL * 2.0) if bus == &"Effects" else 0.0
	if late > 0.0:
		_due.append([now + int(late * 1000.0), true, far_name, Vector3.ZERO, level, 1.0, bus])
		set_process(true)
	else:
		var sound := stream(far_name)
		if sound:
			_far_now(sound, level, 1.0, 0.0, bus)


## The layers under a shell's bang, chosen by how far off it is (Fx._explode
## plays the bang itself): close in, a deep thump felt in the chest and,
## after it, the earth it threw raining back down; further off, the roll of
## it coming back off the hills. Close and heavy, it drowns the ambience
## for a moment, as a real one does the birds and the wind.
func blast_layers(pos: Vector3, size: float, bus := &"Effects") -> void:
	if not enabled:
		return
	var e := ear_at()
	if e == Vector3.INF:
		return
	var d := e.distance_to(pos)
	var heavy := clampf((size - 0.6) / 1.8, 0.0, 1.0)
	if d < 220.0 and size >= 0.6:
		play("boom_sub_%d" % (randi() % 2), pos, lerpf(-6.0, 3.0, heavy), lerpf(1.2, 0.85, heavy), bus)
	if d < 70.0 and size >= 0.8:
		play("debris_rain_%d" % (randi() % 2), pos, lerpf(-12.0, -4.0, heavy), 1.0, bus, true, randf_range(0.3, 0.5))
	if d > 60.0 and d < EFFECT_RANGE and size >= 0.8:
		var late := travel_time(pos) + randf_range(0.25, 0.7)
		_due.append([Time.get_ticks_msec() + int(late * 1000.0), true, "far_boom_%d" % (randi() % FAR_BOOMS), Vector3.ZERO, lerpf(-20.0, -11.0, heavy) - d / 60.0, 1.0, bus])
		set_process(true)
	var reach := 45.0 + 35.0 * heavy
	if d < reach:
		duck(lerpf(5.0, 12.0, heavy) * (1.0 - d / reach))


var _shock_filters := {}
var _shock_tw: Tween


## A shell close to the commander's own ears (CommanderView.blast_near): the
## battle goes dull and far away, as through cotton, and comes back over a
## few seconds, while a high ring sounds in his ears over it (on the
## interface's bus: the muffling doesn't touch it). `k` 0..1, how bad.
func shell_shock(k: float) -> void:
	if not enabled or k < 0.05:
		return
	for bus_name: StringName in [&"Effects", &"Ambience"]:
		if not _shock_filters.has(bus_name):
			var bi := AudioServer.get_bus_index(bus_name)
			if bi < 0:
				continue
			var filter := AudioEffectLowPassFilter.new()
			filter.cutoff_hz = 20000.0
			AudioServer.add_bus_effect(bi, filter)
			_shock_filters[bus_name] = filter
	var start := lerpf(2600.0, 380.0, clampf(k, 0.0, 1.0))
	var first: AudioEffectLowPassFilter = _shock_filters.values()[0] if not _shock_filters.is_empty() else null
	if first and first.cutoff_hz < start:
		start = first.cutoff_hz  # (already deafer from the last one)
	if _shock_tw:
		_shock_tw.kill()
	_shock_tw = create_tween().set_parallel(true)
	for f: AudioEffectLowPassFilter in _shock_filters.values():
		f.cutoff_hz = start
		_shock_tw.tween_property(f, "cutoff_hz", 20000.0, 1.0 + 3.5 * k).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_IN)
	# (the ringing comes from a really close one, and one ringing doesn't start
	# again for every burst after it: only for a louder one, once it has faded)
	var now := Time.get_ticks_msec()
	if k >= 0.3 and (now >= _ring_until or k > _ring_k + 0.25):
		_ring_until = now + 6000
		_ring_k = k
		ui("ear_ring", lerpf(-30.0, -13.0, clampf(k, 0.0, 1.0)))
	elif now >= _ring_until:
		_ring_k = 0.0


var _ring_until := 0
var _ring_k := 0.0


var _duck_fx: AudioEffectAmplify
var _duck_tw: Tween


## Pulls the ambience (wind, birds, the far-off battle) down by `db` and lets
## it come back over a couple of seconds.
func duck(db: float) -> void:
	if not enabled or db < 0.5:
		return
	if _duck_fx == null:
		var bi := AudioServer.get_bus_index(&"Ambience")
		if bi < 0:
			return
		_duck_fx = AudioEffectAmplify.new()
		AudioServer.add_bus_effect(bi, _duck_fx)
	if -_duck_fx.volume_db >= db:
		return  # (already under a heavier one)
	if _duck_tw:
		_duck_tw.kill()
	_duck_fx.volume_db = -db
	_duck_tw = create_tween()
	_duck_tw.tween_interval(0.35)
	_duck_tw.tween_property(_duck_fx, "volume_db", 0.0, 1.8).set_trans(Tween.TRANS_SINE)


## A round going past close by: the supersonic crack of it, heard before the
## shot that fired it. `miss` is how close it passed (m); `at` where.
func snap(at: Vector3, miss: float) -> void:
	if not enabled:
		return
	var now := Time.get_ticks_msec()
	if now - _snap_ms < 200:
		return  # (a burst reads as a few cracks, not a buzz)
	if _debug:
		print("SOUND snap miss=%.1f" % miss)
	var sound := stream("snap_%d" % (randi() % 3))
	if sound == null:
		return
	_snap_ms = now
	_play_now(sound, at, lerpf(2.0, -10.0, clampf(miss / 6.0, 0.0, 1.0)), 1.0, &"Effects")


func _play_now(sound: AudioStream, pos: Vector3, vol_db: float, pitch: float, bus: StringName) -> void:
	var p: AudioStreamPlayer3D = pool[pool_i]
	pool_i = (pool_i + 1) % pool.size()
	p.stream = sound
	p.bus = bus
	p.global_position = pos
	p.volume_db = vol_db
	p.pitch_scale = pitch * randf_range(0.9, 1.1)
	p.play()


## Heard rather than placed: aircraft overhead, a gunship's guns two hundred
## metres up. `pan` is ignored (mono), volume falls off with `dist`.
func play_far(sname: String, vol_db := 0.0, pitch := 1.0, dist := 0.0, bus := &"Effects") -> void:
	if not enabled:
		return
	var sound := stream(sname)
	if sound == null:
		return
	_far_now(sound, vol_db, pitch, dist, bus)


func _far_now(sound: AudioStream, vol_db: float, pitch: float, dist: float, bus: StringName) -> void:
	var p: AudioStreamPlayer = far_pool[far_i]
	far_i = (far_i + 1) % far_pool.size()
	p.bus = bus
	p.stream = sound
	p.volume_db = vol_db - clampf(dist / 25.0, 0.0, 14.0)
	p.pitch_scale = pitch * randf_range(0.95, 1.05)
	p.play()


func ui(sname: String, vol_db := -8.0, pitch := 1.0) -> void:
	if not enabled:
		return
	var sound := stream(sname)
	if sound == null:
		return
	var p: AudioStreamPlayer = ui_pool[ui_i % ui_pool.size()]
	ui_i += 1
	p.stream = sound
	p.volume_db = vol_db
	p.pitch_scale = pitch
	p.play()


func make_drone_player() -> AudioStreamPlayer3D:
	var p := AudioStreamPlayer3D.new()
	p.bus = &"Effects"
	if enabled:
		p.stream = stream("drone")
		p.unit_size = 10.0
		p.max_distance = 120.0
		p.volume_db = -4.0
		p.autoplay = true
	return p


# --- synthesis helpers ------------------------------------------------------

func _wav(samples: PackedFloat32Array, loop := false) -> AudioStreamWAV:
	var data := PackedByteArray()
	data.resize(samples.size() * 2)
	for i in samples.size():
		data.encode_s16(i * 2, int(clampf(samples[i], -1.0, 1.0) * 32000.0))
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = RATE
	w.stereo = false
	w.data = data
	if loop:
		w.loop_mode = AudioStreamWAV.LOOP_FORWARD
		w.loop_begin = 0
		w.loop_end = samples.size()
	return w


func _gun(rng: RandomNumberGenerator, dur: float, vol: float, crack_hz: float, body: float) -> AudioStreamWAV:
	var n := int(dur * RATE)
	var s := PackedFloat32Array()
	s.resize(n)
	var lp := 0.0
	var a := clampf(crack_hz / RATE * 6.0, 0.05, 0.9)
	for i in n:
		var t := float(i) / RATE
		var noise := rng.randf() * 2.0 - 1.0
		lp += (noise - lp) * a
		var crack := lp * exp(-t * 38.0)
		var thump := sin(TAU * 95.0 * t) * exp(-t * 28.0) * body
		s[i] = (crack * 1.4 + thump) * vol
	return _wav(s)


## A sniper's magnum: the supersonic crack and the blast behind it, then the
## report rolling back off the ground for a second and more - the one shot in
## a firefight that's heard apart from the rest.
func _sniper(rng: RandomNumberGenerator) -> AudioStreamWAV:
	var dur := 1.7
	var n := int(dur * RATE)
	var s := PackedFloat32Array()
	s.resize(n)
	var lp := 0.0
	var body := 0.0
	var roll := 0.0
	for i in n:
		var t := float(i) / RATE
		var noise := rng.randf() * 2.0 - 1.0
		lp += (noise - lp) * 0.6
		body += (noise - body) * 0.07
		roll += (body - roll) * 0.018
		var crack := lp * exp(-t * 70.0) * 1.5
		var blast := (body * 2.6 + sin(TAU * 68.0 * t) * 0.7) * exp(-t * 13.0)
		var tail := roll * 10.0 * exp(-t / 0.5) * (1.0 - exp(-t * 18.0))
		s[i] = (crack + blast + tail) * 0.85
	# (the slap coming back off a treeline, a hill, a house: a few dull returns)
	var dry := s.duplicate()
	for e: Vector2 in [Vector2(0.21, 0.32), Vector2(0.38, 0.2), Vector2(0.66, 0.12)]:
		var off := int(e.x * RATE)
		var f := 0.0
		for i in range(off, n):
			f += (dry[i - off] - f) * 0.12
			s[i] += f * e.y
	return _wav(s)


## A pressure crack, turbulent body and scattered ground returns. Integrating
## the falling pitch avoids the old sine sweep reversing into a synthetic hum.
func _boom(rng: RandomNumberGenerator, dur: float, vol: float, base_hz: float) -> AudioStreamWAV:
	var n := int(dur * RATE)
	var s := PackedFloat32Array()
	s.resize(n)
	var body := 0.0
	var rumble := 0.0
	var crack := 0.0
	var phase := 0.0
	for i in n:
		var t := float(i) / RATE
		var noise := rng.randf_range(-1.0, 1.0)
		crack += (noise - crack) * 0.62
		body += (noise - body) * lerpf(0.025, 0.20, exp(-t * 12.0))
		rumble += (body - rumble) * 0.025
		phase += TAU * base_hz * (0.75 + 0.9 * exp(-t * 18.0)) / RATE
		var attack := 1.0 - exp(-t * 1800.0)
		var report := (crack - body) * exp(-t * 55.0)
		var punch := (body * 3.2 + sin(phase) * 0.55) * exp(-t * 8.0)
		var tail := rumble * 15.0 * exp(-t / (dur * 0.34)) * (1.0 - exp(-t * 35.0))
		s[i] = (report + punch + tail) * attack
	# Irregular, filtered ground returns keep the report broad without a
	# regular delay train or an indoor reverb washing over the battlefield.
	var direct := s.duplicate()
	for delay: float in [0.071, 0.137, 0.223]:
		var offset := int((delay + rng.randf_range(-0.012, 0.012)) * RATE)
		var echo := 0.0
		for i in range(offset, n):
			echo += (direct[i - offset] - echo) * 0.12
			s[i] += echo * 0.24
	# Sparse grit follows the report, rather than a continuous white-noise hiss.
	for hit in int(6.0 + dur * 4.0):
		var at := rng.randf_range(0.12, dur * 0.8)
		var start := int(at * RATE)
		var level := rng.randf_range(0.035, 0.11) * exp(-at / dur * 2.5)
		var grit := 0.0
		for i in range(start, mini(n, start + int(0.055 * RATE))):
			var t := float(i - start) / RATE
			grit += (rng.randf_range(-1.0, 1.0) - grit) * 0.35
			s[i] += grit * level * exp(-t * 85.0) * minf(t * 2000.0, 1.0)
	var peak := 0.001
	for i in n:
		s[i] *= smoothstep(0.0, 0.08, float(n - 1 - i) / RATE)
		peak = maxf(peak, absf(s[i]))
	for i in n:
		s[i] *= 0.92 * vol / peak
	return _wav(s)


func _ricochet(rng: RandomNumberGenerator) -> AudioStreamWAV:
	var n := int(0.19 * RATE)
	var s := PackedFloat32Array()
	s.resize(n)
	var previous := 0.0
	for i in n:
		var t := float(i) / RATE
		var grit := rng.randf_range(-1.0, 1.0)
		# A short scrape and two damped metal modes leave room for the strike.
		var scrape := (grit - previous) * 0.16 * exp(-t * 46.0)
		var ring := sin(TAU * 724.0 * t) * 0.14 + sin(TAU * 1183.0 * t) * 0.08
		s[i] = (scrape + ring * exp(-t * 37.0)) * minf(t * 1800.0, 1.0)
		previous = grit
	return _wav(s)


func _drone_loop(rng: RandomNumberGenerator) -> AudioStreamWAV:
	var n := int(0.5 * RATE)
	var s := PackedFloat32Array()
	s.resize(n)
	var ph := 0.0
	var ph2 := 0.0
	for i in n:
		var t := float(i) / RATE
		ph += TAU * (196.0 + sin(TAU * 4.0 * t) * 6.0) / RATE
		ph2 += TAU * 392.0 / RATE
		var saw := fmod(ph / TAU, 1.0) * 2.0 - 1.0
		var saw2 := fmod(ph2 / TAU, 1.0) * 2.0 - 1.0
		s[i] = (saw * 0.35 + saw2 * 0.15 + (rng.randf() - 0.5) * 0.08) * 0.8
	return _wav(s, true)


func _whoosh(rng: RandomNumberGenerator) -> AudioStreamWAV:
	var n := int(0.7 * RATE)
	var s := PackedFloat32Array()
	s.resize(n)
	var lp := 0.0
	for i in n:
		var t := float(i) / RATE
		var a := 0.05 + t * 0.4
		lp += ((rng.randf() * 2.0 - 1.0) - lp) * a
		s[i] = lp * exp(-t * 3.0) * (1.0 - exp(-t * 60.0)) * 1.6
	return _wav(s)


## Jet pass: rising roar, a doppler drop as it goes over, rumble trailing off.
func _jet(rng: RandomNumberGenerator) -> AudioStreamWAV:
	var n := int(5.0 * RATE)
	var s := PackedFloat32Array()
	s.resize(n)
	var lp := 0.0
	var lp2 := 0.0
	var ph := 0.0
	for i in n:
		var t := float(i) / RATE
		var t_pass := 2.2
		var near := 1.0 / (1.0 + pow((t - t_pass) * 1.6, 2.0))
		var noise := rng.randf() * 2.0 - 1.0
		lp += (noise - lp) * (0.08 + near * 0.25)
		lp2 += (lp - lp2) * 0.2
		var f := 900.0 if t < t_pass else 900.0 - minf(1.0, (t - t_pass) * 2.0) * 380.0
		ph += TAU * f / RATE
		var whine := sin(ph) * 0.12 * near
		var env := clampf(t / 1.2, 0.0, 1.0) * clampf((5.0 - t) / 1.5, 0.0, 1.0)
		s[i] = (lp2 * 2.6 * (0.35 + near) + whine) * env
	return _wav(s)


## Continuous air sounds travel with their on-screen source. The engine has a
## low exhaust rumble; a falling object has only the uneven rush around it.
func _airflow_loop(rng: RandomNumberGenerator, engine: bool) -> AudioStreamWAV:
	var fade := int(0.12 * RATE)
	var s := PackedFloat32Array()
	s.resize(3 * RATE + fade)
	var bass := 0.0
	var body := 0.0
	var air := 0.0
	var gust := 0.0
	var exhaust := 0.0
	var resonance := 0.0
	for i in s.size():
		var noise := rng.randf_range(-1.0, 1.0)
		bass += 0.016 * (noise - bass)
		body += 0.11 * (noise - body)
		air += 0.46 * (noise - air)
		gust += 0.0008 * (rng.randf_range(-1.0, 1.0) - gust)
		var breath := clampf(1.0 + 7.0 * gust, 0.55, 1.45)
		if engine:
			# Broad exhaust resonance gives the flypast weight on small speakers.
			exhaust += 0.042 * resonance
			resonance += 0.042 * (noise - exhaust - 0.55 * resonance)
			s[i] = tanh(3.1 * exhaust + 2.5 * bass + 0.92 * body) * breath + 0.15 * (air - body)
		else:
			s[i] = (air - body + 0.4 * (body - bass)) * breath
	return _wav(_normalize(_seamless(s, fade), -14.0 if engine else -19.0), true)


## Two close mechanical sounds distinguish the release from the air rushing past.
func _rack_release(rng: RandomNumberGenerator) -> AudioStreamWAV:
	var s := PackedFloat32Array()
	s.resize(int(0.16 * RATE))
	var body := 0.0
	for i in s.size():
		var t := float(i) / RATE
		var noise := rng.randf_range(-1.0, 1.0)
		body += 0.14 * (noise - body)
		var catch := 0.0
		if t >= 0.035:
			var age := t - 0.035
			catch = (0.42 * (noise - body) + 0.4 * sin(TAU * 710.0 * age)) * exp(-age * 80.0)
		s[i] = (2.2 * body + 0.48 * sin(TAU * 190.0 * t)) * exp(-t * 52.0) + catch
	return _wav(s)


## Helicopter rotor: low thudding blade slap over turbine whine.
func _rotor_loop(rng: RandomNumberGenerator) -> AudioStreamWAV:
	var n := int(1.0 * RATE)
	var s := PackedFloat32Array()
	s.resize(n)
	var lp := 0.0
	var ph := 0.0
	for i in n:
		var t := float(i) / RATE
		var noise := rng.randf() * 2.0 - 1.0
		lp += (noise - lp) * 0.12
		var slap := pow(maxf(0.0, sin(TAU * 5.0 * t)), 8.0)
		ph += TAU * 1450.0 / RATE
		s[i] = (lp * (0.4 + 2.2 * slap) + sin(ph) * 0.05) * 0.8
	return _wav(s, true)


## Wind: air rushing past (noise from a few hundred hertz up) and a hollow
## howl whose pitch rises as it blows harder, in gusts that come and go
## irregularly. The gusts are slow swells whose periods divide the loop, so it
## repeats seamlessly and only every ten seconds. Nothing much below 200 Hz:
## low noise that swells and fades sounds like surf on a beach, not wind.
func _wind_loop(rng: RandomNumberGenerator) -> AudioStreamWAV:
	var secs := 10.0
	var n := int(secs * RATE)
	var fade := int(0.5 * RATE)
	var s := PackedFloat32Array()
	s.resize(n + fade)
	var parts := []
	for k: int in [1, 2, 3, 5, 8]:
		parts.append([float(k), rng.randf() * TAU, rng.randf_range(0.5, 1.0) / pow(float(k), 0.6)])
	var top := 0.0
	for p: Variant in parts:
		top += float(p[2])
	var g := 0.0
	var f := 0.0
	var low := 0.0
	var band := 0.0
	var lp := 0.0
	var hp := 0.0
	for i in n + fade:
		if i % 32 == 0:
			var t := float(i) / RATE
			var v := 0.0
			for p: Variant in parts:
				v += float(p[2]) * sin(TAU * float(p[0]) * t / secs + float(p[1]))
			g = 0.5 + 0.5 * v / top
			f = 2.0 * sin(PI * (230.0 + 420.0 * g) / RATE)
		var w := rng.randf() * 2.0 - 1.0
		# the howl: noise through a resonant band-pass (a state-variable filter)
		low += f * band
		band += f * (w - low - 0.45 * band)
		# the rush: noise between ~250 Hz and ~1.5 kHz
		lp += (w - lp) * 0.28
		hp += (lp - hp) * 0.07
		# (the rush swells only a little with the gusts: a deep swell of broad
		# noise, coming and going every few seconds, is what surf sounds like)
		s[i] = band * 0.22 * (0.55 + 0.45 * g) + (lp - hp) * 0.35 * (0.7 + 0.3 * g)
	return _wav(_normalize(_seamless(s, fade), -20.0), true)


## The battle somewhere else, a gun at a time: one far-off thump, muffled by
## the kilometres between (nothing much above a few hundred hertz), with a long
## rolling tail as it echoes off the hills; some guns fire a pair or a ripple.
## Each recipe name seeds its own, so the five variants differ. Played now and
## then by Atmosphere (more often the hotter the battle), never as a loop: a
## loop's pattern of thumps came round every eight seconds, and its bed of low
## noise between them sounded like surf.
func _far_gun(rng: RandomNumberGenerator) -> AudioStreamWAV:
	var secs := rng.randf_range(2.6, 3.6)
	var n := int(secs * RATE)
	var s := PackedFloat32Array()
	s.resize(n)
	var shots := 1 if rng.randf() < 0.6 else rng.randi_range(2, 3)
	var at := 0.0
	for j in shots:
		var k0 := int(at * RATE)
		var amp := rng.randf_range(0.6, 1.0) * (1.0 if j == 0 else 0.7)
		var f0 := rng.randf_range(40.0, 60.0)
		var a := 0.0
		var b := 0.0
		for i in range(k0, n):
			var t := float(i - k0) / RATE
			a += ((rng.randf() * 2.0 - 1.0) - a) * 0.07
			b += (a - b) * 0.07
			# a soft onset (the crack is lost at this range), then the roll
			var env := (1.0 - exp(-t * 40.0)) * (exp(-t * 3.2) + 0.25 * exp(-t * 0.9))
			s[i] += (b * 6.0 + sin(TAU * f0 * t) * 0.35 * exp(-t * 4.0)) * env * amp
		at += rng.randf_range(0.35, 0.9)
	# take out what's below hearing (it only reads as pressure), and fade the end
	var h := 0.0
	for i in n:
		h += (s[i] - h) * 0.01
		s[i] -= h
		s[i] *= clampf(float(n - i) / (0.3 * RATE), 0.0, 1.0)
	return _wav(_normalize(s, -18.0))


## One big bang a long way off: the far gun's thump without its ripple (the
## crack is lost at this range, nothing much above a few hundred hertz is left),
## then the roll as it echoes back off the ground and the hills.
func _far_boom(rng: RandomNumberGenerator) -> AudioStreamWAV:
	var secs := rng.randf_range(2.2, 3.0)
	var n := int(secs * RATE)
	var s := PackedFloat32Array()
	s.resize(n)
	var f0 := rng.randf_range(36.0, 55.0)
	var a := 0.0
	var b := 0.0
	var echo := int(rng.randf_range(0.25, 0.6) * RATE)
	for i in n:
		var t := float(i) / RATE
		a += ((rng.randf() * 2.0 - 1.0) - a) * 0.08
		b += (a - b) * 0.08
		var env := (1.0 - exp(-t * 55.0)) * (exp(-t * 3.6) + 0.22 * exp(-t * 0.8))
		s[i] += (b * 6.0 + sin(TAU * f0 * t) * 0.45 * exp(-t * 5.0)) * env
		if i >= echo:
			s[i] += s[i - echo] * 0.28  # (the hills answer)
	var h := 0.0
	for i in n:
		h += (s[i] - h) * 0.01
		s[i] -= h
		s[i] *= clampf(float(n - i) / (0.3 * RATE), 0.0, 1.0)
	return _wav(_peak(s, 0.85))


## The pressure of a heavy shell, felt as much as heard: a deep thump falling
## fast in pitch under the bang (blast_layers), with no crack of its own.
func _boom_sub(rng: RandomNumberGenerator) -> AudioStreamWAV:
	var dur := rng.randf_range(1.2, 1.5)
	var n := int(dur * RATE)
	var s := PackedFloat32Array()
	s.resize(n)
	var f_end := rng.randf_range(30.0, 38.0)
	var phase := 0.0
	var lp := 0.0
	var lp2 := 0.0
	for i in n:
		var t := float(i) / RATE
		phase += TAU * (f_end + 55.0 * exp(-t * 9.0)) / RATE
		lp += (rng.randf_range(-1.0, 1.0) - lp) * 0.03
		lp2 += (lp - lp2) * 0.03
		var env := (1.0 - exp(-t * 400.0)) * (0.85 * exp(-t * 3.2) + 0.15 * exp(-t * 1.1))
		# (a little rounded off at the top, as a speaker pushed hard does)
		s[i] = tanh((sin(phase) + lp2 * 9.0) * env * 1.6)
	for i in n:
		s[i] *= clampf(float(n - 1 - i) / (0.15 * RATE), 0.0, 1.0)
	return _wav(_peak(s, 0.95))


## The ringing in a man's ears after a blast close by: a thin high tone,
## two near pitches beating slowly against each other, there at once and
## fading over four seconds.
func _ear_ring(rng: RandomNumberGenerator) -> AudioStreamWAV:
	var dur := 4.5
	var n := int(dur * RATE)
	var s := PackedFloat32Array()
	s.resize(n)
	var f := rng.randf_range(3300.0, 3900.0)
	var beat := rng.randf_range(4.0, 7.0)
	for i in n:
		var t := float(i) / RATE
		var env := (1.0 - exp(-t * 60.0)) * exp(-t * 0.75) * clampf((dur - t) / 0.4, 0.0, 1.0)
		s[i] = (sin(TAU * f * t) + 0.6 * sin(TAU * (f + beat) * t)) * env
	return _wav(_peak(s, 0.5))


## The earth a shell threw coming back down round you: a patter of clods
## and grit, thickest a moment after the bang and thinning over a couple of
## seconds, over the soft hiss of sand and dust settling.
func _debris_rain(rng: RandomNumberGenerator) -> AudioStreamWAV:
	var dur := 2.6
	var n := int(dur * RATE)
	var s := PackedFloat32Array()
	s.resize(n)
	var hiss := 0.0
	for i in n:
		var t := float(i) / RATE
		hiss += (rng.randf_range(-1.0, 1.0) - hiss) * 0.25
		s[i] = hiss * 0.05 * smoothstep(0.0, 0.35, t) * exp(-maxf(0.0, t - 0.5) * 1.6)
	for h in 90:
		# (most land early, a few stragglers late)
		var at := 0.04 + pow(rng.randf(), 1.7) * 2.2
		var start := int(at * RATE)
		var big := rng.randf() < 0.22
		var len_s := rng.randf_range(0.03, 0.07) if big else rng.randf_range(0.006, 0.02)
		var level := rng.randf_range(0.25, 1.0) * (1.0 if big else 0.45) * exp(-at * 0.9)
		var tone := rng.randf_range(90.0, 220.0)
		var dark := rng.randf_range(0.08, 0.2) if big else rng.randf_range(0.25, 0.6)
		var lp := 0.0
		for i in range(start, mini(n, start + int(len_s * RATE))):
			var t := float(i - start) / RATE
			lp += (rng.randf_range(-1.0, 1.0) - lp) * dark
			var knock := sin(TAU * tone * t) * 0.6 if big else 0.0
			s[i] += (lp + knock) * level * exp(-t / len_s * 4.0) * minf(t * 3000.0, 1.0)
	for i in n:
		s[i] *= clampf(float(n - 1 - i) / (0.2 * RATE), 0.0, 1.0)
	return _wav(_peak(s, 0.8))


## A rifle round going past close: a supersonic bullet drags a shock wave, heard
## as a sharp crack (an N-shaped jump in pressure, there and gone in a few
## thousandths of a second) and a thin tearing hiss as it goes, with the crack
## slapping back off the ground a moment later.
func _snap(rng: RandomNumberGenerator) -> AudioStreamWAV:
	var n := int(0.14 * RATE)
	var s := PackedFloat32Array()
	s.resize(n)
	var wave := rng.randf_range(0.0018, 0.0028)
	var lp := 0.0
	for i in n:
		var t := float(i) / RATE
		var crack := 0.0
		if t < wave:
			crack = 1.0 - 2.0 * t / wave
		var noise := rng.randf() * 2.0 - 1.0
		lp += (noise - lp) * 0.55
		var hiss := (noise - lp) * exp(-t * 32.0) * (1.0 - exp(-t * 900.0))
		s[i] = crack * 0.95 + hiss * 0.45
	var slap := int(rng.randf_range(0.006, 0.012) * RATE)
	for i in range(n - 1, slap - 1, -1):
		s[i] += s[i - slap] * 0.3
	return _wav(_peak(s, 0.9))


## A machine gun firing a long way off: a short burst of dull taps.
func _far_mg(rng: RandomNumberGenerator) -> AudioStreamWAV:
	var rate := rng.randf_range(8.0, 12.0)
	var taps := rng.randi_range(4, 10)
	var n := int((float(taps) / rate + 0.3) * RATE)
	var s := PackedFloat32Array()
	s.resize(n)
	for q in taps:
		var k0 := int((float(q) / rate + rng.randf_range(0.0, 0.012)) * RATE)
		var a := 0.0
		var b := 0.0
		for i in range(k0, mini(n, k0 + int(0.12 * RATE))):
			a += ((rng.randf() * 2.0 - 1.0) - a) * 0.3
			b += (a - b) * 0.3
			s[i] += b * exp(-float(i - k0) / RATE * 45.0) * rng.randf_range(0.8, 1.0)
	return _wav(_normalize(s, -22.0))


## Rain: dense hiss with patter (seamless 3 s loop).
func _rain_loop(rng: RandomNumberGenerator) -> AudioStreamWAV:
	var n := int(3.0 * RATE)
	var fade := int(0.3 * RATE)
	var s := PackedFloat32Array()
	s.resize(n + fade)
	var lp := 0.0
	var hp := 0.0
	for i in n + fade:
		var w := rng.randf() * 2.0 - 1.0
		lp += (w - lp) * 0.35
		hp += (lp - hp) * 0.05
		var v := (lp - hp) * 0.5
		if rng.randf() < 0.004:
			v += (rng.randf() - 0.5) * 0.6
		s[i] = v
	return _wav(_seamless(s, fade), true)


## Makes a loop without a seam: `s` runs `fade` samples past the loop's end,
## and that overrun is faded into the start (equal power, for noise), so the
## end flows straight on into the beginning.
func _seamless(s: PackedFloat32Array, fade: int) -> PackedFloat32Array:
	var n := s.size() - fade
	for i in fade:
		var k := float(i) / fade
		s[i] = s[i] * sqrt(k) + s[n + i] * sqrt(1.0 - k)
	s.resize(n)
	return s


## Scales `s` to an RMS level (dBFS), so how loud a loop plays is set by its
## player's volume, not by how the synthesis happened to come out.
## Scales a sound so its loudest sample is `top`: for a crack or a thump, whose
## level is all in its first instant, where matching the average would clip it.
func _peak(s: PackedFloat32Array, top: float) -> PackedFloat32Array:
	var m := 0.0
	for x in s:
		m = maxf(m, absf(x))
	var k := top / maxf(1e-6, m)
	for i in s.size():
		s[i] *= k
	return s


func _normalize(s: PackedFloat32Array, rms_db: float) -> PackedFloat32Array:
	var sum := 0.0
	for x in s:
		sum += x * x
	var k := db_to_linear(rms_db) / maxf(1e-6, sqrt(sum / maxf(1.0, s.size())))
	for i in s.size():
		s[i] *= k
	return s


## A fire close to: the breathing roar of the flames under a run of crackles
## and the odd sharp pop of sap or a round cooking off. The roar sits between
## ~150 and ~500 Hz: below that, noise that swells reads as surf, like the old
## wind did. Its breathing repeats twice and five times a loop, so it's seamless.
func _fire_loop(rng: RandomNumberGenerator) -> AudioStreamWAV:
	var n := int(4.0 * RATE)
	var fade := int(0.3 * RATE)
	var s := PackedFloat32Array()
	s.resize(n + fade)
	var a := 0.0
	var b := 0.0
	var hp := 0.0
	var ck := 0.0
	var ck_lp := 0.0
	for i in n + fade:
		var t := float(i) / RATE
		var w := rng.randf() * 2.0 - 1.0
		a += (w - a) * 0.12
		b += (a - b) * 0.12
		hp += (b - hp) * 0.04
		var roar := (b - hp) * (0.7 + 0.18 * sin(t * TAU * 0.5) + 0.12 * sin(t * TAU * 1.25 + 1.0))
		if rng.randf() < 0.0016:
			ck = rng.randf_range(0.25, 0.8)
		elif rng.randf() < 0.00006:
			ck = 1.0
		ck *= 0.988
		ck_lp += (rng.randf() * 2.0 - 1.0 - ck_lp) * 0.55
		s[i] = roar * 0.65 + ck_lp * ck * 0.5
	return _wav(_seamless(s, fade), true)


## Thunder: a crack followed by a long rolling rumble.
func _thunder(rng: RandomNumberGenerator) -> AudioStreamWAV:
	var n := int(5.0 * RATE)
	var s := PackedFloat32Array()
	s.resize(n)
	var lp := 0.0
	var lp2 := 0.0
	for i in n:
		var t := float(i) / RATE
		var w := rng.randf() * 2.0 - 1.0
		lp += (w - lp) * 0.04
		lp2 += (lp - lp2) * 0.05
		var roll := (0.6 + 0.4 * sin(TAU * 1.3 * t) * sin(TAU * 0.7 * t + 2.0)) * exp(-t * 0.7)
		var crack := w * exp(-t * 14.0) * 0.6
		s[i] = (lp2 * 9.0 * roll + crack) * minf(1.0, t * 30.0)
	return _wav(s)


## Masonry coming down: a deep crunch as the wall gives, then a long
## grinding rumble of brick and stone tumbling on itself, the odd chunk
## knocking loose in it, dying away as the heap settles.
func _collapse(rng: RandomNumberGenerator) -> AudioStreamWAV:
	var n := int(3.2 * RATE)
	var s := PackedFloat32Array()
	s.resize(n)
	var lp := 0.0
	var lp2 := 0.0
	var grit := 0.0
	var knock := 0.0
	var kf := 90.0
	var ph := 0.0
	for i in n:
		var t := float(i) / RATE
		var w := rng.randf() * 2.0 - 1.0
		lp += (w - lp) * 0.06
		lp2 += (lp - lp2) * 0.08
		grit += (w - grit) * 0.4
		# chunks knocking loose: more of them early, while it's still falling
		if rng.randf() < 0.0009 * exp(-t * 0.9):
			knock = rng.randf_range(0.4, 1.0)
			kf = rng.randf_range(60.0, 160.0)
		knock *= 0.9993
		ph += TAU * kf / RATE
		var give := exp(-t * 6.0) * (lp2 * 14.0 + w * 0.25)
		var roll := lp2 * 10.0 * (0.7 + 0.3 * sin(TAU * 2.1 * t)) * exp(-t * 1.1) * minf(1.0, t * 8.0)
		var rubble := (grit - lp) * 0.22 * exp(-t * 1.4)
		s[i] = (give + roll + rubble + sin(ph) * knock * 0.35 * exp(-t * 0.6)) * minf(1.0, t * 400.0)
	return _wav(s)


## A round cooking off in a burning hull: a flat, sharp crack (no barrel to
## make a report of it), the rattle of the hull round it.
func _cook_off(rng: RandomNumberGenerator) -> AudioStreamWAV:
	var n := int(0.45 * RATE)
	var s := PackedFloat32Array()
	s.resize(n)
	var hp := 0.0
	var lp := 0.0
	for i in n:
		var t := float(i) / RATE
		var w := rng.randf() * 2.0 - 1.0
		lp += (w - lp) * 0.08
		hp = w - lp
		var crack := hp * exp(-t * 70.0) * 1.1
		var thump := lp * 6.0 * exp(-t * 18.0)
		var rattle := sin(TAU * 410.0 * t) * sin(TAU * 1270.0 * t) * 0.18 * exp(-t * 22.0)
		s[i] = (crack + thump + rattle) * minf(1.0, t * 4000.0)
	return _wav(s)


func make_loop_player(sname: String, unit := 14.0, vol := -2.0) -> AudioStreamPlayer3D:
	var p := AudioStreamPlayer3D.new()
	p.bus = &"Effects"
	p.stream = stream(sname) if enabled else null
	if p.stream:
		p.unit_size = unit
		p.max_distance = 220.0
		p.volume_db = vol
		p.autoplay = true
	return p


## A bed of sound for the whole scene (wind, the distant battle, rain): not
## placed anywhere, on the Ambience bus.
func make_ambience(sname: String, vol_db: float) -> AudioStreamPlayer:
	var p := AudioStreamPlayer.new()
	p.bus = &"Ambience"
	p.stream = stream(sname) if enabled else null
	if p.stream:
		p.volume_db = vol_db
		p.autoplay = true
	return p


func _whistle(_rng: RandomNumberGenerator) -> AudioStreamWAV:
	var n := int(1.4 * RATE)
	var s := PackedFloat32Array()
	s.resize(n)
	var ph := 0.0
	for i in n:
		var t := float(i) / RATE
		var f := 1500.0 - t * 600.0 + sin(TAU * 5.0 * t) * 20.0
		ph += TAU * f / RATE
		s[i] = sin(ph) * 0.35 * minf(1.0, t * 1.5) * (1.0 - exp(-(1.4 - t) * 30.0))
	return _wav(s)


## A round going into the earth: a dull, heavy punch with the soil it threw
## up pattering back down after it.
func _hit_dirt(rng: RandomNumberGenerator) -> AudioStreamWAV:
	var n := int(0.32 * RATE)
	var s := PackedFloat32Array()
	s.resize(n)
	var f := rng.randf_range(70.0, 95.0)
	var lp := 0.0
	for i in n:
		var t := float(i) / RATE
		var noise := rng.randf() * 2.0 - 1.0
		lp += (noise - lp) * 0.18
		var punch := sin(TAU * f * t * (1.0 - t * 0.8)) * exp(-t * 28.0)
		var burst := lp * 2.2 * exp(-t * 40.0)
		var patter := 0.0
		if rng.randf() < 0.012 * exp(-t * 9.0):
			patter = rng.randf_range(-0.5, 0.5)
		s[i] = (punch * 0.9 + burst + patter * 0.4) * minf(t * 4000.0, 1.0)
	return _wav(_peak(s, 0.9))


## A round striking stone or brick: a hard, bright crack and the grit of
## the chips flying off it.
func _hit_stone(rng: RandomNumberGenerator) -> AudioStreamWAV:
	var n := int(0.2 * RATE)
	var s := PackedFloat32Array()
	s.resize(n)
	var f := rng.randf_range(1700.0, 2600.0)
	var prev := 0.0
	for i in n:
		var t := float(i) / RATE
		var noise := rng.randf() * 2.0 - 1.0
		var crack := (noise - prev) * exp(-t * 110.0)
		var ring := sin(TAU * f * t) * 0.25 * exp(-t * 70.0)
		var grit := noise * 0.18 * exp(-t * 22.0)
		var body := sin(TAU * 160.0 * t) * 0.4 * exp(-t * 60.0)
		s[i] = (crack * 0.9 + ring + grit + body) * minf(t * 6000.0, 1.0)
		prev = noise
	return _wav(_peak(s, 0.85))


## A round striking steel: a sharp clang with the plate ringing on after it.
func _hit_metal(rng: RandomNumberGenerator) -> AudioStreamWAV:
	var n := int(0.45 * RATE)
	var s := PackedFloat32Array()
	s.resize(n)
	var f0 := rng.randf_range(900.0, 1400.0)
	var prev := 0.0
	for i in n:
		var t := float(i) / RATE
		var noise := rng.randf() * 2.0 - 1.0
		var hit := (noise - prev) * exp(-t * 150.0)
		var ring := (sin(TAU * f0 * t) * 0.35 + sin(TAU * f0 * 2.76 * t) * 0.22 + sin(TAU * f0 * 5.4 * t) * 0.12) * exp(-t * 11.0)
		s[i] = (hit * 0.8 + ring) * minf(t * 8000.0, 1.0)
		prev = noise
	return _wav(_peak(s, 0.8))


## A round going into timber: a hollow knock and the crack of splinters.
func _hit_wood(rng: RandomNumberGenerator) -> AudioStreamWAV:
	var n := int(0.2 * RATE)
	var s := PackedFloat32Array()
	s.resize(n)
	var f := rng.randf_range(220.0, 300.0)
	var prev := 0.0
	for i in n:
		var t := float(i) / RATE
		var noise := rng.randf() * 2.0 - 1.0
		var knock := (sin(TAU * f * t) * 0.7 + sin(TAU * f * 2.3 * t) * 0.3) * exp(-t * 45.0)
		var splinter := (noise - prev) * 0.5 * exp(-t * 70.0)
		s[i] = (knock + splinter) * minf(t * 5000.0, 1.0)
		prev = noise
	return _wav(_peak(s, 0.85))


## A round striking a man: a short, wet, dull slap.
func _hit_flesh(rng: RandomNumberGenerator) -> AudioStreamWAV:
	var n := int(0.14 * RATE)
	var s := PackedFloat32Array()
	s.resize(n)
	var lp := 0.0
	for i in n:
		var t := float(i) / RATE
		var noise := rng.randf() * 2.0 - 1.0
		lp += (noise - lp) * 0.3
		s[i] = (sin(TAU * 140.0 * t) * 0.7 * exp(-t * 50.0) + lp * 1.4 * exp(-t * 60.0)) * minf(t * 5000.0, 1.0)
	return _wav(_peak(s, 0.8))


func _thud(rng: RandomNumberGenerator) -> AudioStreamWAV:
	var n := int(0.18 * RATE)
	var s := PackedFloat32Array()
	s.resize(n)
	for i in n:
		var t := float(i) / RATE
		s[i] = (sin(TAU * 110.0 * t) * 0.8 + (rng.randf() - 0.5) * 0.3) * exp(-t * 30.0)
	return _wav(s)


## A grenade coming down on the ground: half a kilo of steel, a dull knock
## with a short ring in it.
func _grenade_bounce(rng: RandomNumberGenerator) -> AudioStreamWAV:
	var n := int(0.16 * RATE)
	var s := PackedFloat32Array()
	s.resize(n)
	for i in n:
		var t := float(i) / RATE
		var knock := sin(TAU * 185.0 * t) * exp(-t * 55.0) * 0.8
		var ring := (sin(TAU * 2140.0 * t) * 0.16 + sin(TAU * 3370.0 * t) * 0.09) * exp(-t * 70.0)
		var grit := (rng.randf() - 0.5) * 0.35 * exp(-t * 120.0)
		s[i] = (knock + ring + grit) * minf(t * 3000.0, 1.0)
	return _wav(s)


## The safety lever springing off as a grenade leaves the hand: a light
## metallic ping.
func _spoon(_rng: RandomNumberGenerator) -> AudioStreamWAV:
	var n := int(0.14 * RATE)
	var s := PackedFloat32Array()
	s.resize(n)
	for i in n:
		var t := float(i) / RATE
		s[i] = (sin(TAU * 3120.0 * t) * 0.3 + sin(TAU * 4710.0 * t) * 0.18 + sin(TAU * 6890.0 * t) * 0.08) * exp(-t * 42.0) * minf(t * 4000.0, 1.0)
	return _wav(s)


## A smoke grenade starting to burn: the fuze's pop, then the hiss of the
## smoke forced out of its vents, dying down as the cloud builds.
func _smoke_pop(rng: RandomNumberGenerator) -> AudioStreamWAV:
	var n := int(2.4 * RATE)
	var s := PackedFloat32Array()
	s.resize(n)
	var low := 0.0
	for i in n:
		var t := float(i) / RATE
		var white := rng.randf_range(-1.0, 1.0)
		low += (white - low) * 0.35
		var pop := (sin(TAU * 240.0 * t) * 0.7 + white * 0.5) * exp(-t * 60.0)
		var hiss := (white - low) * 0.34 * minf(t * 14.0, 1.0) * exp(-t * 1.5) * (0.85 + 0.15 * sin(TAU * 9.0 * t))
		s[i] = pop + hiss
	return _wav(s)


## A boot coming down on earth: the dull weight of the heel, the grit and
## grass crushed under the sole, and (`heavy` 1, landing from a jump) the
## whole man's weight and the rattle of his kit with it.
func _step(rng: RandomNumberGenerator, heavy: float) -> AudioStreamWAV:
	var n := int((0.16 + heavy * 0.2) * RATE)
	var s := PackedFloat32Array()
	s.resize(n)
	var low := 0.0
	var f0 := rng.randf_range(70.0, 95.0) * (1.0 - heavy * 0.25)
	for i in n:
		var t := float(i) / RATE
		var white := rng.randf_range(-1.0, 1.0)
		low += (white - low) * 0.22
		var heel := sin(TAU * f0 * t) * exp(-t * (38.0 - heavy * 18.0)) * (0.7 + heavy * 0.3)
		# the crunch a few milliseconds after the heel, as the sole rolls
		var crunch := (white - low) * 0.42 * exp(-maxf(t - 0.012, 0.0) * 45.0) * minf(t * 400.0, 1.0)
		crunch *= 0.6 + 0.4 * absf(sin(TAU * 31.0 * t))
		var kit := 0.0
		if heavy > 0.0:
			kit = (sin(TAU * 2310.0 * t) * 0.08 + sin(TAU * 3470.0 * t) * 0.05) * exp(-maxf(t - 0.03, 0.0) * 30.0) * minf(maxf(t - 0.03, 0.0) * 800.0, 1.0)
		s[i] = (heel + crunch + kit) * minf(t * 2500.0, 1.0)
	return _wav(_normalize(s, -16.0 + heavy * 4.0))


## A rifle's magazine: pressed out of the well (a click and the slide of it
## coming free) or seated (a hard clack, then the bolt let go home).
func _mag(rng: RandomNumberGenerator, seat: bool) -> AudioStreamWAV:
	var n := int((0.32 if seat else 0.18) * RATE)
	var s := PackedFloat32Array()
	s.resize(n)
	var hits := PackedFloat32Array([0.0, 0.09] if seat else [0.0])
	for i in n:
		var t := float(i) / RATE
		var v := 0.0
		for k in hits.size():
			var h: float = hits[k]
			if t < h:
				continue
			var u := t - h
			var hard := 1.0 if k == 0 else 1.4
			v += (sin(TAU * 1850.0 * hard * u) * 0.35 + sin(TAU * 620.0 * u) * 0.3 + rng.randf_range(-0.3, 0.3)) * exp(-u * 85.0)
		if not seat:
			# the magazine sliding out against the well
			v += rng.randf_range(-1.0, 1.0) * 0.08 * clampf((t - 0.02) * 20.0, 0.0, 1.0) * exp(-maxf(t - 0.04, 0.0) * 24.0)
		s[i] = v
	return _wav(_normalize(s, -18.0))


func _click(_rng: RandomNumberGenerator) -> AudioStreamWAV:
	var n := int(0.04 * RATE)
	var s := PackedFloat32Array()
	s.resize(n)
	for i in n:
		var t := float(i) / RATE
		s[i] = sin(TAU * 1600.0 * t) * exp(-t * 120.0) * 0.5
	return _wav(s)


## A Geiger counter's tick: the tube discharging, a hard click with a little
## ring to it - one for each particle it counts.
func _geiger(rng: RandomNumberGenerator) -> AudioStreamWAV:
	var n := int(0.012 * RATE)
	var s := PackedFloat32Array()
	s.resize(n)
	for i in n:
		var t := float(i) / RATE
		s[i] = ((rng.randf() * 2.0 - 1.0) * 0.6 + sin(TAU * 3400.0 * t) * 0.4) * exp(-t * 900.0) * 0.8
	return _wav(s)


## A radio keying up: a key click, a breath of band-limited hiss with the
## carrier's whine under it, and the hiss cut off - how a transmission opens
## on the command net.
func _squelch(rng: RandomNumberGenerator) -> AudioStreamWAV:
	var n := int(0.16 * RATE)
	var s := PackedFloat32Array()
	s.resize(n)
	var lp := 0.0
	var hp := 0.0
	for i in n:
		var t := float(i) / RATE
		var noise := rng.randf() * 2.0 - 1.0
		lp += (noise - lp) * 0.35  # take the top off
		var band := lp - hp
		hp += (lp - hp) * 0.06  # and the bottom
		var env := minf(1.0, t * 400.0) * (1.0 - smoothstep(0.1, 0.16, t))
		var click := sin(TAU * 2400.0 * t) * exp(-t * 260.0) * 0.45
		s[i] = band * env * 0.55 + sin(TAU * 1150.0 * t) * env * 0.05 + click
	return _wav(s)


## A panel sliding in: a short breath of air, rising then gone.
func _ui_whoosh(rng: RandomNumberGenerator) -> AudioStreamWAV:
	var dur := 0.34
	var n := int(dur * RATE)
	var s := PackedFloat32Array()
	s.resize(n)
	var lp := 0.0
	var lp2 := 0.0
	for i in n:
		var t := float(i) / RATE
		var k := t / dur
		var cut := 0.04 + 0.32 * sin(k * PI)
		lp += ((rng.randf() * 2.0 - 1.0) - lp) * cut
		lp2 += (lp - lp2) * 0.5
		s[i] = (lp - lp2 * 0.6) * pow(sin(k * PI), 1.6) * 1.5
	return _wav(s)


## One tick of a number counting up.
func _ui_tick(rng: RandomNumberGenerator) -> AudioStreamWAV:
	var n := int(0.022 * RATE)
	var s := PackedFloat32Array()
	s.resize(n)
	for i in n:
		var t := float(i) / RATE
		s[i] = (sin(TAU * 2700.0 * t) * 0.6 + sin(TAU * 5400.0 * t) * 0.15 + (rng.randf() - 0.5) * 0.12) * exp(-t * 260.0) * 0.55
	return _wav(s)


## The end-of-battle banner landing: a sub drop under a hard transient, a
## metal ring, and a long dark tail. low: the defeat's, heavier and duller.
func _ui_slam(rng: RandomNumberGenerator, low: bool) -> AudioStreamWAV:
	var dur := 1.8
	var n := int(dur * RATE)
	var s := PackedFloat32Array()
	s.resize(n)
	var ph := 0.0
	var lp := 0.0
	var tail := 0.0
	var f0 := 70.0 if low else 95.0
	var f1 := 30.0 if low else 40.0
	for i in n:
		var t := float(i) / RATE
		var f := f1 + (f0 - f1) * exp(-t * 6.0)
		ph += TAU * f / RATE
		var sub := sin(ph) * exp(-t * (2.6 if low else 3.4)) * 0.95
		lp += ((rng.randf() * 2.0 - 1.0) - lp) * (0.35 if low else 0.55)
		var hit := lp * exp(-t * 22.0) * 0.9
		var ring := 0.0
		if not low:
			ring = (sin(TAU * 1830.0 * t) * 0.5 + sin(TAU * 2750.0 * t) * 0.35 + sin(TAU * 4120.0 * t) * 0.15) * exp(-t * 9.0) * 0.16
		tail += ((rng.randf() * 2.0 - 1.0) - tail) * 0.06
		var verb := tail * exp(-t * 2.2) * (1.0 - exp(-t * 30.0)) * 0.55
		s[i] = (sub + hit + ring + verb) * 0.64
	return _wav(s)


## An honour landing: a bright little chord and a sparkle over it.
func _ui_medal(rng: RandomNumberGenerator) -> AudioStreamWAV:
	var dur := 1.1
	var n := int(dur * RATE)
	var s := PackedFloat32Array()
	s.resize(n)
	var notes := [1046.5, 1568.0, 2093.0]
	for i in n:
		var t := float(i) / RATE
		var v := 0.0
		for j in notes.size():
			var lt := t - j * 0.045
			if lt < 0.0:
				continue
			var f: float = notes[j] * (1.0 + 0.003 * sin(TAU * 5.5 * lt))
			v += (sin(TAU * f * lt) * 0.7 + sin(TAU * f * 2.0 * lt) * 0.12) * minf(1.0, lt * 300.0) * exp(-lt * 4.2) * 0.22
		var sp := (rng.randf() - 0.5) * exp(-t * 14.0) * 0.12 * sin(TAU * 7300.0 * t)
		s[i] = v + sp
	return _wav(s)


## A co-commander's ping: a few short, bright pips, clear of the radio chimes
## so it never reads as an objective.
func _pip(_rng: RandomNumberGenerator, notes: Array, step: float) -> AudioStreamWAV:
	var n := int((step * notes.size() + 0.16) * RATE)
	var s := PackedFloat32Array()
	s.resize(n)
	for i in n:
		var t := float(i) / RATE
		var k := mini(int(t / step), notes.size() - 1)
		var lt := t - k * step
		var f: float = notes[k]
		var env := minf(1.0, lt * 500.0) * exp(-lt * (16.0 if k == notes.size() - 1 else 34.0))
		s[i] = (sin(TAU * f * t) * 0.85 + sin(TAU * f * 3.0 * t) * 0.07) * env * 0.3
	return _wav(s)


## A wave coming on (Holdout): a hand-cranked air-raid siren winding up,
## holding and dying away, heard from across the base (a slap back off the
## walls behind it).
func _siren(_rng: RandomNumberGenerator) -> AudioStreamWAV:
	var dur := 3.2
	var n := int(dur * RATE)
	var s := PackedFloat32Array()
	s.resize(n)
	var ph := 0.0
	for i: int in n:
		var t := float(i) / RATE
		var up := smoothstep(0.0, 1.1, t)
		var down := smoothstep(dur - 1.2, dur, t)
		var f := 220.0 + 430.0 * up - 300.0 * down
		ph += TAU * f / RATE
		# the rotor chopping the air: a little flutter on the tone
		var chop := 0.85 + 0.15 * sin(TAU * 31.0 * t)
		var env := minf(1.0, t * 6.0) * (1.0 - down * 0.95)
		s[i] = (sin(ph) + 0.38 * sin(ph * 2.0) + 0.16 * sin(ph * 3.0) + 0.06 * sin(ph * 5.0)) * chop * env * 0.22
	var back := int(0.17 * RATE)
	for i: int in range(n - 1, back - 1, -1):
		s[i] += s[i - back] * 0.3
	return _wav(s)


## A mission's radio chime: a burst of squelch, then a short run of tones
## (rising for good news, falling for bad).
func _chime(_rng: RandomNumberGenerator, notes: Array) -> AudioStreamWAV:
	var step := 0.13
	var n := int((0.06 + step * notes.size() + 0.25) * RATE)
	var s := PackedFloat32Array()
	s.resize(n)
	var seed_v := 12345
	for i in n:
		var t := float(i) / RATE
		var v := 0.0
		if t < 0.06:
			seed_v = (seed_v * 1103515245 + 12345) & 0x7fffffff
			v += (float(seed_v) / 0x7fffffff - 0.5) * 0.18 * (1.0 - t / 0.06)
		var k := int((t - 0.06) / step)
		if t >= 0.06 and k < notes.size():
			var lt := t - 0.06 - k * step
			var env := minf(1.0, lt * 200.0) * exp(-lt * (9.0 if k == notes.size() - 1 else 16.0))
			var f: float = notes[k]
			v += (sin(TAU * f * t) * 0.8 + sin(TAU * f * 2.0 * t) * 0.15) * env * 0.32
		elif t >= 0.06:
			var lt2 := t - 0.06 - (notes.size() - 1) * step
			var f2: float = notes[notes.size() - 1]
			v += sin(TAU * f2 * t) * exp(-lt2 * 9.0) * 0.32 * 0.8
		s[i] = v
	return _wav(s)


## A boot through a door: the crack of the lock giving, a deep boom from
## the panel, and the slam of it hitting the wall inside.
func _door_kick(rng: RandomNumberGenerator) -> AudioStreamWAV:
	var n := int(0.5 * RATE)
	var s := PackedFloat32Array()
	s.resize(n)
	var lp := 0.0
	for i in n:
		var t := float(i) / RATE
		var crack := (rng.randf() - 0.5) * exp(-t * 90.0) * 1.1
		var boom := sin(TAU * 85.0 * t + sin(TAU * 31.0 * t)) * exp(-t * 16.0) * 0.9
		var t2 := t - 0.21
		var slam := 0.0
		if t2 > 0.0:
			lp += ((rng.randf() - 0.5) - lp) * 0.35
			slam = (sin(TAU * 140.0 * t2) * 0.6 + lp * 1.4) * exp(-t2 * 26.0) * 0.8
		s[i] = clampf(crack + boom + slam, -1.0, 1.0)
	return _wav(s)


## Old hinges: a door pushed open.
func _creak(_rng: RandomNumberGenerator) -> AudioStreamWAV:
	var n := int(0.7 * RATE)
	var s := PackedFloat32Array()
	s.resize(n)
	var ph := 0.0
	for i in n:
		var t := float(i) / RATE
		var f := 420.0 + 160.0 * sin(TAU * 2.3 * t) + 60.0 * sin(TAU * 7.0 * t)
		ph += f / RATE
		var saw := fmod(ph, 1.0) * 2.0 - 1.0
		var env := sin(PI * clampf(t / 0.7, 0.0, 1.0)) * (0.7 + 0.3 * sin(TAU * 31.0 * t))
		s[i] = saw * env * 0.22
	return _wav(s)


func _knock(rng: RandomNumberGenerator) -> AudioStreamWAV:
	var n := int(0.1 * RATE)
	var s := PackedFloat32Array()
	s.resize(n)
	for i in n:
		var t := float(i) / RATE
		s[i] = (sin(TAU * 520.0 * t) * 0.5 + (rng.randf() - 0.5) * 0.4) * exp(-t * 55.0)
	return _wav(s)



## Automatic cannon: a train of sharp reports `rate` per second (65 = the A-10's
## GAU-8, a tearing BRRRT; 30 = the gunship's 25 mm buzz).
func _burst(rng: RandomNumberGenerator, dur: float, rate: float, bright: float, bass: float, hold: float) -> AudioStreamWAV:
	var n := int(dur * RATE)
	var s := PackedFloat32Array()
	s.resize(n)
	var lp := 0.0
	var lp2 := 0.0
	var echo := PackedFloat32Array()
	echo.resize(int(0.09 * RATE))
	var ei := 0
	var reflected := 0.0
	for i in n:
		var t := float(i) / RATE
		var on := 1.0 if t < hold else exp(-(t - hold) * 9.0)
		var ph := fmod(t * rate, 1.0)
		var pulse := exp(-ph * 7.0)
		var noise := rng.randf() * 2.0 - 1.0
		lp += (noise - lp) * bright
		lp2 += (lp - lp2) * 0.3
		var saw := (1.0 - ph * 2.0) * 0.4 * bass
		var v := (lp2 * 3.2 * (0.35 + pulse) + saw * pulse) * on * minf(1.0, t * 30.0)
		# a short slap-back off the ground
		reflected += (echo[ei] - reflected) * 0.22
		v += reflected * 0.64
		echo[ei] = v
		ei += 1
		if ei == echo.size():
			ei = 0
		s[i] = clampf(v * 0.8, -1.0, 1.0) * smoothstep(0.0, 0.07, float(n - 1 - i) / RATE)
	return _wav(s)


## Four turboprops droning in a slow orbit (loops).
func _prop_loop(rng: RandomNumberGenerator) -> AudioStreamWAV:
	var n := int(2.0 * RATE)
	var s := PackedFloat32Array()
	s.resize(n)
	var lp := 0.0
	for i in n:
		var t := float(i) / RATE
		var noise := rng.randf() * 2.0 - 1.0
		lp += (noise - lp) * 0.04
		var hum := sin(TAU * 72.0 * t) * 0.3 + sin(TAU * 74.5 * t) * 0.3 + sin(TAU * 144.0 * t) * 0.12 + sin(TAU * 216.0 * t) * 0.05
		var beat := 0.75 + 0.25 * sin(TAU * 2.5 * t)
		s[i] = (hum * beat + lp * 1.6) * 0.5
	return _wav(s, true)


## A heavy shell coming in: a falling tearing whistle.
func _incoming(rng: RandomNumberGenerator) -> AudioStreamWAV:
	var n := int(2.0 * RATE)
	var s := PackedFloat32Array()
	s.resize(n)
	var ph := 0.0
	var lp := 0.0
	for i in n:
		var t := float(i) / RATE
		var f := 900.0 - t * 380.0
		ph += TAU * f / RATE
		var noise := rng.randf() * 2.0 - 1.0
		lp += (noise - lp) * 0.2
		var env := minf(1.0, t * 1.2) * (1.0 - exp(-(2.0 - t) * 25.0))
		s[i] = (sin(ph) * 0.22 + lp * 0.5) * env
	return _wav(s)


# --- wildlife ----------------------------------------------------------------------------------

## A small bird's song: a phrase of quick whistled notes, each a fast sweep
## (some trilled), with short gaps between. Each name seeds a different phrase.
func _birdsong(rng: RandomNumberGenerator) -> AudioStreamWAV:
	var n := int(1.5 * RATE)
	var s := PackedFloat32Array()
	s.resize(n)
	var at := rng.randf_range(0.02, 0.08)
	var ph := 0.0
	for k in rng.randi_range(5, 9):
		var dur := rng.randf_range(0.04, 0.13)
		var f0 := rng.randf_range(2600.0, 4600.0)
		var f1 := f0 + rng.randf_range(-1600.0, 1600.0)
		var trill := rng.randf() < 0.3
		var i0 := int(at * RATE)
		var i1 := mini(n, int((at + dur) * RATE))
		for i in range(i0, i1):
			var u := float(i - i0) / float(i1 - i0)
			var f := lerpf(f0, f1, u) + (sin(TAU * 38.0 * u * dur) * 500.0 if trill else 0.0)
			ph += TAU * f / RATE
			var env := sin(PI * u)
			s[i] += sin(ph) * env * env * 0.45
		at += dur + rng.randf_range(0.015, 0.09)
		if at > 1.4:
			break
	return _wav(s)


## A flock going up: a dozen birds each beating its wings fast, a soft thump
## of air at every beat, all at once and then thinning out as they go.
func _flutter(rng: RandomNumberGenerator) -> AudioStreamWAV:
	var n := int(1.1 * RATE)
	var s := PackedFloat32Array()
	s.resize(n)
	for b in 12:
		var rate := rng.randf_range(14.0, 22.0)
		var start := rng.randf_range(0.0, 0.25)
		var last := start + rng.randf_range(0.35, 0.8)
		var tt := start
		while tt < last:
			var i0 := int(tt * RATE)
			var amp := 0.25 * (1.0 - (tt - start) / (last - start))
			var lp := 0.0
			for i in range(i0, mini(n, i0 + int(0.03 * RATE))):
				var u := float(i - i0) / RATE
				lp += ((rng.randf() * 2.0 - 1.0) - lp) * 0.35
				s[i] += lp * exp(-u * 120.0) * amp
			tt += rng.randf_range(0.9, 1.1) / rate
	return _wav(s)


## A pigeon's coo: a soft, throaty "hoo-roo-coo", the middle note rolled.
func _coo(rng: RandomNumberGenerator) -> AudioStreamWAV:
	var n := int(1.3 * RATE)
	var s := PackedFloat32Array()
	s.resize(n)
	var lp := 0.0
	for c: Variant in [[0.03, 0.22, 400.0, 470.0], [0.32, 0.42, 470.0, 380.0], [0.82, 0.36, 430.0, 360.0]]:
		var at: float = c[0]
		var dur: float = c[1]
		var ph := 0.0
		for i in range(int(at * RATE), mini(n, int((at + dur) * RATE))):
			var u := (float(i) / RATE - at) / dur
			ph += TAU * lerpf(c[2], c[3], u) * (1.0 + 0.04 * sin(TAU * 24.0 * u * dur)) / RATE
			lp += ((rng.randf() * 2.0 - 1.0) - lp) * 0.05
			var tone := sin(ph) * 0.7 + sin(ph * 2.0) * 0.18 + lp * 0.2
			s[i] = tone * sin(PI * u) * (0.75 + 0.25 * sin(TAU * 24.0 * u * dur)) * 0.5
	return _wav(s)


## A crow's caw, twice: a harsh, nasal "kaah", falling a little.
func _caw(rng: RandomNumberGenerator) -> AudioStreamWAV:
	var n := int(0.95 * RATE)
	var s := PackedFloat32Array()
	s.resize(n)
	var lp := 0.0
	var lp2 := 0.0
	for c in 2:
		var at := 0.05 + c * 0.42
		var dur := rng.randf_range(0.26, 0.32)
		var ph := 0.0
		for i in range(int(at * RATE), mini(n, int((at + dur) * RATE))):
			var u := (float(i) / RATE - at) / dur
			ph += lerpf(620.0, 520.0, u) * (1.0 + 0.03 * sin(TAU * 31.0 * u * dur)) / RATE
			var raw := (fmod(ph, 1.0) * 2.0 - 1.0) * (0.75 + 0.5 * (rng.randf() - 0.5))
			# the throat: a band round a kilohertz or so
			lp += (raw - lp) * 0.45
			lp2 += (lp - lp2) * 0.12
			s[i] = (lp - lp2) * smoothstep(0.0, 0.08, u) * (1.0 - smoothstep(0.6, 1.0, u)) * 1.2
	return _wav(s)


## A gull's cry: a long "kee-ow", rising then falling, and two short laughing calls.
func _gull(rng: RandomNumberGenerator) -> AudioStreamWAV:
	var n := int(1.1 * RATE)
	var s := PackedFloat32Array()
	s.resize(n)
	for c: Variant in [[0.02, 0.42, 1500.0, 2300.0, 1300.0], [0.55, 0.16, 1700.0, 2000.0, 1500.0], [0.78, 0.16, 1650.0, 1950.0, 1450.0]]:
		var at: float = c[0]
		var dur: float = c[1]
		var ph := 0.0
		for i in range(int(at * RATE), mini(n, int((at + dur) * RATE))):
			var u := (float(i) / RATE - at) / dur
			var f: float = lerpf(c[2], c[3], u / 0.35) if u < 0.35 else lerpf(c[3], c[4], (u - 0.35) / 0.65)
			ph += TAU * f / RATE
			var tone := sin(ph) * 0.6 + sin(ph * 2.0) * 0.28 + sin(ph * 3.0) * 0.12
			s[i] = tone * (1.0 + (rng.randf() - 0.5) * 0.5) * smoothstep(0.0, 0.1, u) * (1.0 - smoothstep(0.7, 1.0, u)) * 0.5
	return _wav(s)


## A common crane's call, carried a mile on still air: a loud, rolling,
## trumpeted "krooo" (the windpipe coiled in its breastbone rattles it), two
## or three times, the second a little higher, as a pair or a flock calls
## back and forth.
func _crane_call(rng: RandomNumberGenerator) -> AudioStreamWAV:
	var n := int(1.6 * RATE)
	var s := PackedFloat32Array()
	s.resize(n)
	var lp := 0.0
	for c in 3:
		var at := 0.03 + c * 0.5 + rng.randf_range(0.0, 0.05)
		var dur := rng.randf_range(0.32, 0.42)
		var base := rng.randf_range(560.0, 620.0) * (1.08 if c == 1 else 1.0)
		var ph := 0.0
		for i in range(int(at * RATE), mini(n, int((at + dur) * RATE))):
			var u := (float(i) / RATE - at) / dur
			var f := base * (1.0 + 0.06 * sin(u * PI)) * (1.0 + 0.02 * sin(TAU * 23.0 * u * dur))
			ph += TAU * f / RATE
			# (the roll: the note beats against itself some twenty times a second)
			var roll := 0.7 + 0.3 * sin(TAU * 21.0 * u * dur)
			var tone := sin(ph) * 0.55 + sin(ph * 2.0) * 0.3 + sin(ph * 3.0) * 0.15
			lp += (tone - lp) * 0.6
			s[i] = lp * roll * smoothstep(0.0, 0.12, u) * (1.0 - smoothstep(0.65, 1.0, u)) * 0.55
	return _wav(s)


## A grey heron put up: one harsh, croaking "fraank", low and hoarse.
func _heron_call(rng: RandomNumberGenerator) -> AudioStreamWAV:
	var n := int(0.6 * RATE)
	var s := PackedFloat32Array()
	s.resize(n)
	var ph := 0.0
	var lp := 0.0
	var lp2 := 0.0
	var dur := rng.randf_range(0.38, 0.48)
	for i in mini(n, int(dur * RATE)):
		var u := float(i) / RATE / dur
		ph += lerpf(380.0, 300.0, u) / RATE
		var raw := (fmod(ph, 1.0) * 2.0 - 1.0) * (0.7 + 0.6 * (rng.randf() - 0.5))
		lp += (raw - lp) * 0.35
		lp2 += (lp - lp2) * 0.08
		s[i] = (lp - lp2) * smoothstep(0.0, 0.06, u) * (1.0 - smoothstep(0.55, 1.0, u)) * 1.3
	return _wav(s)


## A sea eagle's call: a high, yelping "kli-kli-kli-kli", falling away.
func _eagle_call(rng: RandomNumberGenerator) -> AudioStreamWAV:
	var n := int(1.3 * RATE)
	var s := PackedFloat32Array()
	s.resize(n)
	var notes := rng.randi_range(6, 9)
	for c in notes:
		var at := 0.02 + c * 0.12
		var dur := 0.07
		var f0 := lerpf(2300.0, 1700.0, float(c) / notes)
		var ph := 0.0
		for i in range(int(at * RATE), mini(n, int((at + dur) * RATE))):
			var u := (float(i) / RATE - at) / dur
			ph += TAU * f0 * (1.0 + 0.12 * (1.0 - u)) / RATE
			s[i] = (sin(ph) * 0.7 + sin(ph * 2.0) * 0.2) * smoothstep(0.0, 0.15, u) * (1.0 - smoothstep(0.5, 1.0, u)) * lerpf(0.5, 0.3, float(c) / notes)
	return _wav(s)


## A fish falling back in: a small plop (the bubble's note rising) and a few droplets.
func _plop(rng: RandomNumberGenerator) -> AudioStreamWAV:
	var n := int(0.35 * RATE)
	var s := PackedFloat32Array()
	s.resize(n)
	var ph := 0.0
	var lp := 0.0
	for i in n:
		var t := float(i) / RATE
		ph += TAU * (500.0 + 1400.0 * minf(1.0, t / 0.04)) / RATE
		var noise := rng.randf() * 2.0 - 1.0
		lp += (noise - lp) * 0.6
		s[i] = sin(ph) * exp(-t * 35.0) * 0.5 + (noise - lp) * exp(-t * 14.0) * 0.25
	return _wav(s)


## A dolphin landing back in the sea: a heavy slap and the rush of the water it threw up.
func _splash(rng: RandomNumberGenerator) -> AudioStreamWAV:
	var n := int(1.2 * RATE)
	var s := PackedFloat32Array()
	s.resize(n)
	var lp := 0.0
	var lp2 := 0.0
	for i in n:
		var t := float(i) / RATE
		var noise := rng.randf() * 2.0 - 1.0
		lp += (noise - lp) * 0.35
		lp2 += (lp - lp2) * 0.04
		var slap := (lp - lp2) * exp(-t * 20.0) * 0.9
		var rush := (noise - lp) * exp(-t * 3.5) * (1.0 - exp(-t * 30.0)) * 0.2
		s[i] = slap + rush + sin(TAU * 90.0 * t) * exp(-t * 25.0) * 0.5
	return _wav(s)


## A rat's squeak: two thin, high chirps.
func _squeak(rng: RandomNumberGenerator) -> AudioStreamWAV:
	var n := int(0.24 * RATE)
	var s := PackedFloat32Array()
	s.resize(n)
	for c in 2:
		var at := 0.01 + c * rng.randf_range(0.09, 0.12)
		var dur := rng.randf_range(0.05, 0.07)
		var ph := 0.0
		for i in range(int(at * RATE), mini(n, int((at + dur) * RATE))):
			var u := (float(i) / RATE - at) / dur
			ph += TAU * (5200.0 + 1200.0 * sin(PI * u)) / RATE
			s[i] = sin(ph) * sin(PI * u) * 0.35
	return _wav(s)
