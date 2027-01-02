extends Node
## Recorded effects (assets/audio/sfx, one file per sound, named as the recipes
## below), the heavy vehicle recordings and the few sounds still synthesised
## share the spatial mixer.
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

## Where each effect's recording is: <name>.wav. A sound with no file here is
## synthesised by its recipe instead (and FL_SYNTH_SOUNDS=1 synthesises them all,
## to hear the old set).
const RECORDED_DIR := "res://assets/audio/sfx/"

var streams := {}
var _cabin_filters := {}

const EFFECT_RANGE := 300.0
var pool: Array = []
## How loud it all is, and what gives way to what (each player's sound: how loud
## it is at the ear, the level it was asked for, and when it's over, in ms).
var loudness := Loudness.new()
var _loud := PackedFloat32Array()
var _asked_db := PackedFloat32Array()
var _over := PackedInt64Array()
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
## The place he stands in and the camera he wears, while the player is on foot.
var field := FieldMix.new()
## Asks whether something stands between the listener and a place (Surroundings,
## while the player is on foot; not set otherwise).
var behind := Callable()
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
	_loud.resize(pool.size())
	_asked_db.resize(pool.size())
	_over.resize(pool.size())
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


func _process(dt: float) -> void:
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
				_play_now(sound, d[3], float(d[4]), float(d[5]), d[6], String(d[2]))
	var loud := loudness.top > Loudness.QUIET
	if loud:
		loudness.tick(dt)
		_ride()
	set_process(_synth >= 0 or loud or not _due.is_empty())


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


## One sound, for a player of your own (null if there's no such sound).
func stream(sname: String) -> AudioStream:
	if not streams.has(sname):
		if RECORDINGS.has(sname):
			streams[sname] = load(RECORDINGS[sname])
		else:
			_ensure()
	return streams.get(sname)


## Every sound: its name, and the synthesis that makes it if it has no recording
## in RECORDED_DIR (called with the sound's own RandomNumberGenerator).
func _recipes() -> Array:
	return [
		["rifle", SynthBattle.gun.bind(0.16, 0.9, 1400.0, 0.55)],
		["shotgun", SynthBattle.gun.bind(0.4, 1.0, 800.0, 1.2)],
		["quiet", SynthBattle.gun.bind(0.09, 0.4, 900.0, 0.3)],
		["smg", SynthBattle.gun.bind(0.12, 0.7, 1800.0, 0.4)],
		["mg", SynthBattle.gun.bind(0.14, 0.95, 1100.0, 0.6)],
		["pistol", SynthBattle.gun.bind(0.11, 0.6, 2200.0, 0.35)],
		["sniper", SynthBattle.sniper],
		["hmg", SynthBattle.gun.bind(0.26, 1.0, 650.0, 1.1)],
		["gmg", SynthBattle.gun.bind(0.22, 0.85, 420.0, 1.3)],  # a deep thump per grenade
		["ac", SynthBattle.gun.bind(0.3, 1.0, 520.0, 1.35)],  # autocannon bark
		["minigun", SynthBattle.gun.bind(0.07, 0.75, 1600.0, 0.35)],
		["mortar", SynthBattle.bang.bind(0.45, 0.55, 130.0)],
		["whistle", SynthBattle.whistle],
		["cannon", SynthBattle.bang.bind(1.4, 0.8, 70.0)],
		["explosion", SynthBattle.bang.bind(2.05, 1.0, 55.0)],
		["small_boom", SynthBattle.bang.bind(0.95, 0.7, 90.0)],
		["ricochet", SynthBattle.ricochet],
		# a round striking what it hit, heard close by (Fx._shot)
		["hit_dirt_0", SynthBattle.hit_dirt],
		["hit_dirt_1", SynthBattle.hit_dirt],
		["hit_stone_0", SynthBattle.hit_stone],
		["hit_stone_1", SynthBattle.hit_stone],
		["hit_metal_0", SynthBattle.hit_metal],
		["hit_metal_1", SynthBattle.hit_metal],
		["hit_wood", SynthBattle.hit_wood],
		["hit_flesh", SynthBattle.hit_flesh],
		["drone", SynthBattle.drone_loop],
		["launch", SynthBattle.whoosh],
		["thud", SynthBattle.thud],
		["click", SynthUi.click_sound],
		["geiger", SynthUi.geiger],
		["squelch", SynthUi.squelch],
		["objective", SynthUi.chime.bind([660.0, 880.0])],
		["siren", SynthUi.siren],
		["objective_done", SynthUi.chime.bind([660.0, 880.0, 1320.0])],
		["objective_failed", SynthUi.chime.bind([520.0, 390.0])],
		["ping", SynthUi.pip.bind([1320.0, 1760.0], 0.065)],
		["ping_alert", SynthUi.pip.bind([1560.0, 1170.0, 1560.0], 0.06)],
		["build", SynthBattle.build_knock],
		["door_kick", SynthBattle.door_kick],
		["door", SynthBattle.creak],
		["jet", SynthBattle.jet],
		["jet_engine", SynthBattle.airflow_loop.bind(true)],
		["falling_air", SynthBattle.airflow_loop.bind(false)],
		["rack_release", SynthBattle.rack_release],
		["big_boom", SynthBattle.bang.bind(2.6, 1.0, 38.0)],
		["nuke_boom", SynthBattle.bang.bind(6.5, 1.0, 19.0)],  # a nuclear burst: the crack, then the long roll of it (NukeFx)
		["rotor", SynthBattle.rotor_loop],
		["wind", SynthBattle.wind_loop],
		["far_gun_0", SynthBattle.far_gun],
		["far_gun_1", SynthBattle.far_gun],
		["far_gun_2", SynthBattle.far_gun],
		["far_gun_3", SynthBattle.far_gun],
		["far_gun_4", SynthBattle.far_gun],
		["far_boom_0", SynthBattle.far_boom],
		["far_boom_1", SynthBattle.far_boom],
		["far_boom_2", SynthBattle.far_boom],
		["far_boom_3", SynthBattle.far_boom],
		# under a shell's bang, heard close (blast_layers)
		["boom_sub_0", SynthBattle.boom_sub],
		["boom_sub_1", SynthBattle.boom_sub],
		["debris_rain_0", SynthBattle.debris_rain],
		["debris_rain_1", SynthBattle.debris_rain],
		["ear_ring", SynthBattle.ear_ring],  # (shell_shock)
		["snap_0", SynthBattle.snap],
		["snap_1", SynthBattle.snap],
		["snap_2", SynthBattle.snap],
		["far_mg_0", SynthBattle.far_mg],
		["far_mg_1", SynthBattle.far_mg],
		["far_mg_2", SynthBattle.far_mg],
		["rain", SynthBattle.rain_loop],
		["thunder", SynthBattle.thunder],
		["brrt", SynthBattle.burst_fire.bind(2.65, 65.0, 0.16, 1.0, 1.55)],
		["ac25", SynthBattle.burst_fire.bind(1.3, 30.0, 0.3, 0.55, 0.95)],
		["ac40", SynthBattle.bang.bind(0.9, 0.95, 92.0)],
		["ac105", SynthBattle.bang.bind(3.0, 1.0, 34.0)],
		["prop", SynthBattle.prop_loop],
		["arty_whistle", SynthBattle.incoming],
		["fire", SynthBattle.fire_loop],
		["collapse", SynthBattle.collapse],
		["cook_off", SynthBattle.cook_off],
		# wildlife (wildlife.gd), on the ambience
		["birdsong", SynthWildlife.birdsong],
		["birdsong2", SynthWildlife.birdsong],
		["flutter", SynthWildlife.flutter],
		["coo", SynthWildlife.coo],
		["caw", SynthWildlife.caw],
		["gull", SynthWildlife.gull],
		["crane", SynthWildlife.crane_call],
		["heron", SynthWildlife.heron_call],
		["eagle", SynthWildlife.eagle_call],
		["plop", SynthWildlife.plop],
		["splash", SynthWildlife.splash],
		["squeak", SynthWildlife.squeak],
		# the stats screens and the end of a battle
		["ui_whoosh", SynthUi.ui_whoosh],
		["ui_tick", SynthUi.ui_tick],
		["ui_slam", SynthUi.ui_slam.bind(false)],
		["ui_slam_low", SynthUi.ui_slam.bind(true)],
		["ui_medal", SynthUi.ui_medal],
		# grenades (projectile.gd)
		["grenade_bounce", SynthBattle.grenade_bounce],
		["spoon", SynthBattle.spoon],
		["smoke_pop", SynthBattle.smoke_pop],
		# the commander's own body, heard through his ears (commander_view.gd)
		["step", SynthBattle.step.bind(0.0)],
		["step2", SynthBattle.step.bind(0.0)],
		["land", SynthBattle.step.bind(1.0)],
		["mag_out", SynthBattle.mag.bind(false)],
		["mag_in", SynthBattle.mag.bind(true)],
		# his own rifle as he hears it, his cheek on the stock (own_shot)
		["own_m4_0", SynthBattle.gun.bind(0.3, 1.0, 1500.0, 0.9)],
		["own_m4_1", SynthBattle.gun.bind(0.3, 1.0, 1400.0, 0.9)],
		["own_m4_2", SynthBattle.gun.bind(0.3, 1.0, 1600.0, 0.9)],
		["own_ak_0", SynthBattle.gun.bind(0.34, 1.0, 1000.0, 1.1)],
		["own_ak_1", SynthBattle.gun.bind(0.34, 1.0, 950.0, 1.1)],
		["own_ak_2", SynthBattle.gun.bind(0.34, 1.0, 1050.0, 1.1)],
		["own_quiet_0", SynthBattle.gun.bind(0.1, 0.5, 800.0, 0.35)],
		["own_quiet_1", SynthBattle.gun.bind(0.1, 0.5, 860.0, 0.35)],
		["own_quiet_2", SynthBattle.gun.bind(0.1, 0.5, 760.0, 0.35)],
		["own_shotgun_0", SynthBattle.gun.bind(0.5, 1.0, 800.0, 1.4)],
		["own_shotgun_1", SynthBattle.gun.bind(0.5, 1.0, 760.0, 1.4)],
		["own_shotgun_2", SynthBattle.gun.bind(0.5, 1.0, 840.0, 1.4)],
		# and its works in his hands (own_works): a shell up the tube or in at the port, the pump hauled back and slammed home
		["shell_in", SynthBattle.mag.bind(true)],
		["shell_drop", SynthBattle.mag.bind(false)],
		["pump_back", SynthBattle.mag.bind(false)],
		["pump_home", SynthBattle.mag.bind(true)],
		["own_action", SynthBattle.mag.bind(true)],
		["own_tail", SynthBattle.far_gun],
		["brass", SynthBattle.grenade_bounce],
		# and the marks on his glass: a round that found a man, his head, and the one that put him down
		["hit_mark", SynthUi.hit_mark.bind(1.0, 0.0)],
		["hit_mark_head", SynthUi.hit_mark.bind(1.45, 0.0)],
		["hit_mark_kill", SynthUi.hit_mark.bind(0.8, 1.0)],
	]


## (On a worker thread.) Loads sound i of the recipes into made[i], or makes it if
## it has no recording. A recipe
## several sounds share (_gun, _boom, _burst...) and the helpers they all call
## (_wav, _normalize, _seamless) run on several threads at once, so they keep
## to typed values and never divide whole numbers with / or %: that can crash
## (see HNav.build_all).
func _make(i: int, recipes: Array, made: Array) -> void:
	var file := RECORDED_DIR + String(recipes[i][0]) + ".wav"
	if not OS.has_environment("FL_SYNTH_SOUNDS") and ResourceLoader.exists(file):
		made[i] = load(file)
		return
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
	field.fit()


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


## --sound-dump=DIR: write every sound to DIR as a WAV and quit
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
		var w := streams[k] as AudioStreamWAV
		if w.format == AudioStreamWAV.FORMAT_QOA:  # (compressed on import: copy its source)
			DirAccess.copy_absolute(ProjectSettings.globalize_path(String(RECORDINGS.get(k, RECORDED_DIR + String(k) + ".wav"))), dir.path_join(String(k) + ".wav"))
		else:
			w.save_to_wav(dir.path_join(String(k) + ".wav"))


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
			_play_now(sound, pos, vol_db, pitch, bus, sname)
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
	var crack := "snap_%d" % (randi() % 3)
	var sound := stream(crack)
	if sound == null:
		return
	_snap_ms = now
	_play_now(sound, at, lerpf(2.0, -10.0, clampf(miss / 6.0, 0.0, 1.0)), 1.0, &"Effects", crack)


## `sname` says how loud it is for real (Loudness).
func _play_now(sound: AudioStream, pos: Vector3, vol_db: float, pitch: float, bus: StringName, sname := "") -> void:
	var c := get_viewport().get_camera_3d()
	var dist := c.global_position.distance_to(pos) if c else 0.0
	var loud := Loudness.at_ear(sname, vol_db, dist)
	if bus == &"Effects":
		if behind.is_valid():  # (on foot)
			if bool(behind.call(pos)):
				bus = FieldMix.WALLS
				loud += FieldMix.WALLS_DB
			elif dist > FieldMix.FAR_FROM and float(Loudness.BASE.get(sname, 0.0)) >= FieldMix.FAR_LOUD:
				bus = FieldMix.DISTANCE
		if loudness.lost(loud):
			return
		loudness.heard(loud)
		set_process(true)
	var i := _free_player(loud)
	if i < 0:
		return
	var p: AudioStreamPlayer3D = pool[i]
	p.stream = sound
	p.bus = bus
	p.global_position = pos
	_loud[i] = loud
	_asked_db[i] = vol_db
	p.volume_db = vol_db + _yield(i)
	p.pitch_scale = pitch * randf_range(0.9, 1.1)
	_over[i] = Time.get_ticks_msec() + int(sound.get_length() / p.pitch_scale * 1000.0) + 30
	p.play()


## A player that has nothing left to play, or the one playing the faintest
## sound, if this one is louder than that (else -1).
func _free_player(loud: float) -> int:
	var now := Time.get_ticks_msec()
	var faintest := 0
	for i in _over.size():
		if _over[i] <= now:
			return i
		if _loud[i] < _loud[faintest]:
			faintest = i
	return faintest if loud >= _loud[faintest] else -1


## What player i's sound gives up to the louder ones, or gains for being a big one. The ambience keeps its
## own level (`duck`), and so do a film's buses.
func _yield(i: int) -> float:
	var b := (pool[i] as AudioStreamPlayer3D).bus
	return loudness.gain(_loud[i]) + Loudness.lift(_loud[i]) if b == &"Effects" or b == FieldMix.WALLS or b == FieldMix.DISTANCE else 0.0


## The sounds still playing sink as something louder goes off, and come back.
func _ride() -> void:
	var now := Time.get_ticks_msec()
	for i in _over.size():
		if _over[i] > now:
			(pool[i] as AudioStreamPlayer3D).volume_db = _asked_db[i] + _yield(i)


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


var _own_pool: Array[AudioStreamPlayer] = []
var _own_i := 0
var _own_tail: AudioStreamPlayer
var _own_take := 0


## A round from the rifle in the player's own hands (CommanderView): not a
## sound somewhere on the map but the crack and the thump of it right at his
## ear, the action slamming under it, and the report rolling away once he lets
## up. No two rounds running are the same take. `cart`: the cartridge it fires;
## `low` 0 to 1: how near the magazine is to empty, which he hears coming: the
## action rings out more as the last rounds go. `quiet`: through a suppressor,
## when the action is most of what he hears.
func own_shot(cart: String, low: float, quiet := false) -> void:
	if not enabled:
		return
	if _own_pool.is_empty():
		for i in 10:
			_own_pool.append(_own_player())
		_own_tail = _own_player()
	_own_take = (_own_take + 1 + randi() % 2) % 3
	loudness.heard(Loudness.OWN_QUIET if quiet else Loudness.OWN)
	set_process(true)
	if quiet:
		_own_play("own_quiet_%d" % _own_take, -9.0, randf_range(0.97, 1.03))
		_own_play("own_action", lerpf(-13.0, -6.0, low), lerpf(1.0, 1.1, low) * randf_range(0.97, 1.03))
		return
	if cart.begins_with("12 gauge"):
		# (nothing works in it till he works the pump himself)
		_own_play("own_shotgun_%d" % _own_take, 1.5, randf_range(0.97, 1.03))
		_own_tail.stream = stream("own_tail")
		_own_tail.volume_db = -7.0 - 16.0 * (field.roof if field.on else 0.0)
		_own_tail.pitch_scale = randf_range(0.8, 0.88)
		_own_tail.play()
		duck(6.0)
		return
	var gun := ("own_ak_%d" if cart == "7.62x39" else "own_m4_%d") % _own_take
	_own_play(gun, -5.0, randf_range(0.97, 1.03))
	_own_play("own_action", lerpf(-22.0, -9.0, low), lerpf(1.0, 1.12, low) * randf_range(0.97, 1.03))
	_own_tail.stream = stream("own_tail")
	# (under a roof it's the room that answers, not the hills)
	_own_tail.volume_db = -13.0 - 16.0 * (field.roof if field.on else 0.0)
	_own_tail.pitch_scale = randf_range(0.94, 1.06)
	_own_tail.play()
	duck(4.0)


## His own weapon being worked in his hands, right under his ears.
func own_works(what: String) -> void:
	if not enabled:
		return
	if _own_pool.is_empty():
		for i in 10:
			_own_pool.append(_own_player())
		_own_tail = _own_player()
	_own_play(what, -4.0 if what.begins_with("shell") else -8.0, randf_range(0.96, 1.04))


func _own_player() -> AudioStreamPlayer:
	var p := AudioStreamPlayer.new()
	p.bus = &"Effects"
	add_child(p)
	return p


func _own_play(sname: String, vol_db: float, pitch: float) -> void:
	var p := _own_pool[_own_i]
	_own_i = (_own_i + 1) % _own_pool.size()
	p.stream = stream(sname)
	p.volume_db = vol_db
	p.pitch_scale = pitch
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


# --- wildlife ----------------------------------------------------------------------------------
