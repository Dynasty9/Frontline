extends UnitTest
## The graphics preset picked for a new player (GraphicsTuner): the guess from
## the hardware, what timed frames say, and what a settings file from before
## the check gets.

const DISCRETE := RenderingDevice.DEVICE_TYPE_DISCRETE_GPU
const BUILT_IN := RenderingDevice.DEVICE_TYPE_INTEGRATED_GPU
const RETINA := 2560 * 1600
const FULL_HD := 1920 * 1080

var _v: Dictionary
var _preset: String


func before_each() -> void:
	_v = Settings.v.duplicate(true)
	_preset = Settings.preset


func after_each() -> void:
	Settings.v = _v
	Settings.preset = _preset


func test_pipeline_sample_count_tracks_the_selected_antialiasing() -> void:
	for aa: int in [6, 7, 1]:
		Settings.v.aa = aa
		Settings.apply_global()
		eq(ProjectSettings.get_setting("rendering/anti_aliasing/quality/msaa_3d"), Settings.get_tree().root.msaa_3d, "pipeline samples for AA %d" % aa)
	Settings.v.aa = _v.aa
	Settings.apply_global()


func test_the_guess_goes_by_the_graphics_chip_and_the_screen() -> void:
	eq(GraphicsTuner.guess(BUILT_IN, "Apple M1", RETINA, "forward_plus"), "low", "an M1 filling a Retina screen")
	eq(GraphicsTuner.guess(BUILT_IN, "Apple M2", FULL_HD, "forward_plus"), "medium", "an M2 on a 1080p monitor")
	eq(GraphicsTuner.guess(BUILT_IN, "Apple M2 Pro", RETINA, "forward_plus"), "medium", "an M2 Pro")
	eq(GraphicsTuner.guess(BUILT_IN, "Apple M1 Max", RETINA, "forward_plus"), "high", "an M1 Max")
	eq(GraphicsTuner.guess(BUILT_IN, "Intel(R) UHD Graphics 620", FULL_HD, "forward_plus"), "medium", "Intel's built-in graphics at 1080p")
	eq(GraphicsTuner.guess(BUILT_IN, "AMD Radeon(TM) Graphics", 3840 * 2160, "forward_plus"), "low", "built-in graphics on a 4K screen")
	eq(GraphicsTuner.guess(DISCRETE, "NVIDIA GeForce RTX 3060", 3840 * 2160, "forward_plus"), "high", "a graphics card")
	eq(GraphicsTuner.guess(RenderingDevice.DEVICE_TYPE_CPU, "llvmpipe", FULL_HD, "forward_plus"), "low", "the software renderer")
	eq(GraphicsTuner.guess(DISCRETE, "NVIDIA GeForce RTX 4090", FULL_HD, "gl_compatibility"), "low", "the compatibility renderer")
	eq(GraphicsTuner.guess(RenderingDevice.DEVICE_TYPE_OTHER, "", FULL_HD, "forward_plus"), "medium", "a chip that doesn't say what it is")


func test_slow_drawing_steps_down_and_a_slow_simulation_doesnt() -> void:
	# 30 fps, the graphics card the hold-up
	eq(GraphicsTuner.verdict(33.0, 6.0, 4.0, 28.0, false), -1, "a card taking 28 ms a frame")
	# 30 fps, the renderer's CPU work the hold-up (no GPU timing on this renderer)
	eq(GraphicsTuner.verdict(33.0, 20.0, 5.0, 0.0, false), -1, "drawing taking 20 ms with no GPU time to go by")
	# 25 fps, the battle's simulation the hold-up: fewer pixels wouldn't help
	eq(GraphicsTuner.verdict(40.0, 5.0, 30.0, 8.0, true), 0, "a simulation taking 30 ms")
	# 60 fps
	eq(GraphicsTuner.verdict(16.7, 4.0, 3.0, 12.0, true), 0, "a frame rate held, without room to spare")
	eq(GraphicsTuner.verdict(16.7, 2.0, 3.0, 5.0, true), 1, "plenty of room, on a guess")
	eq(GraphicsTuner.verdict(16.7, 2.0, 3.0, 5.0, false), 0, "plenty of room, on a preset that may only go down")
	eq(GraphicsTuner.verdict(16.7, 2.0, 3.0, 0.0, true), 0, "no step up without the card's own time to go by")
	# Optimize's offer goes by 30 fps, not the check's 45
	eq(GraphicsTuner.verdict(25.0, 4.0, 3.0, 22.0, false, GraphicsTuner.PROMPT_MS), 0, "40 fps isn't slow enough to offer it")
	eq(GraphicsTuner.verdict(40.0, 4.0, 3.0, 36.0, false, GraphicsTuner.PROMPT_MS), -1, "25 fps is")


func test_steps_stay_between_low_and_high() -> void:
	eq(GraphicsTuner.step("high", -1), "medium", "down from High")
	eq(GraphicsTuner.step("low", -1), "low", "down from Low")
	eq(GraphicsTuner.step("medium", 1), "high", "up from Medium")
	eq(GraphicsTuner.step("high", 1), "high", "never past High")
	eq(GraphicsTuner.step("cinematic", -1), "high", "down from Cinematic")
	eq(GraphicsTuner.step("ultra", 1), "ultra", "Ultra isn't raised further")
	eq(GraphicsTuner.step("custom", -1), "custom", "a custom setup has no step")


func test_settings_from_before_the_check_may_only_be_lowered() -> void:
	var path := "user://graphics_tuner_test.cfg"
	for c in [["high", GraphicsTuner.LOWER], ["custom", GraphicsTuner.OFF]]:
		var cf2 := ConfigFile.new()
		cf2.set_value("main", "preset", c[0])
		cf2.set_value("main", "cfg_version", 3)
		cf2.save(path)
		Settings._load(path)
		eq(int(Settings.v.auto_graphics), int(c[1]), "a saved %s preset's check" % c[0])
	var cf := ConfigFile.new()
	cf.set_value("main", "preset", "medium")
	cf.set_value("main", "cfg_version", 3)
	cf.set_value("main", "auto_graphics", GraphicsTuner.DONE)
	cf.save(path)
	Settings._load(path)
	eq(int(Settings.v.auto_graphics), GraphicsTuner.DONE, "a check that's been done stays done")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))


func test_the_tuner_stands_aside_in_test_runs() -> void:
	var was: bool = Settings.no_save
	Settings.no_save = true
	check(not GraphicsTuner.active(), "a test run's settings are the test's")
	Settings.no_save = was


class FakeProbe extends Node:
	var f_ms := PackedFloat32Array()
	var f_sim := PackedFloat32Array()
	var f_view := PackedFloat32Array()
	var f_rcpu := PackedFloat32Array()
	var f_gpu := PackedFloat32Array()
	@warning_ignore("unused_private_class_variable")  # (read by the code under test)
	var _fi := 1

	func _init() -> void:
		# (each by name: a packed array in a list is a copy)
		f_ms.resize(PerfProbe.RING)
		f_sim.resize(PerfProbe.RING)
		f_view.resize(PerfProbe.RING)
		f_rcpu.resize(PerfProbe.RING)
		f_gpu.resize(PerfProbe.RING)

	## Every frame from now on: this long, the graphics card's time this much.
	func frames(ms: float, gpu: float) -> void:
		f_ms[0] = ms
		f_sim[0] = 2.0
		f_view[0] = 1.0
		f_rcpu[0] = 2.0
		f_gpu[0] = gpu


class FakeBattle extends Node:
	var building := false
	var loaded := true
	var hud: Node = null


class FakeMain extends Node:
	var world: Node


## Plays `n` frames through the tuner's own loop.
func _play(tuner: GraphicsTuner, n: int) -> void:
	for i in n:
		tuner._process(1.0 / 30.0)


func test_a_slow_battle_steps_the_preset_down_and_it_stays_down() -> void:
	var was_save: bool = Settings.no_save
	Settings.no_save = true  # (the test's steps never reach the player's file)
	var probe := FakeProbe.new()
	var main := FakeMain.new()
	main.world = FakeBattle.new()
	var tuner := GraphicsTuner.new()
	tuner.probe = probe
	tuner.main = main
	tuner.fed = true
	add_child(tuner)
	tuner.set_process(false)  # (the test plays its frames)
	Settings.apply_preset("high", false)
	Settings.v.auto_graphics = GraphicsTuner.TUNE
	# 30 fps on High, the graphics card taking 30 ms of each frame
	probe.frames(33.0, 30.0)
	_play(tuner, int(GraphicsTuner.WARMUP_S * 30.0) + GraphicsTuner.SAMPLE + 5)
	eq(Settings.preset, "medium", "the preset after a slow High")
	eq(int(Settings.v.auto_graphics), GraphicsTuner.LOWER, "after a step it may only go down")
	# Medium runs at 60 fps with room to spare: no step back up
	probe.frames(16.7, 5.0)
	_play(tuner, int(GraphicsTuner.SETTLE_S * 30.0) + GraphicsTuner.SAMPLE + 5)
	eq(Settings.preset, "medium", "the preset once Medium runs well")
	eq(int(Settings.v.auto_graphics), GraphicsTuner.DONE, "and the check is done")
	# a battle that's slow in its own simulation leaves the graphics alone
	Settings.apply_preset("high", false)
	Settings.v.auto_graphics = GraphicsTuner.TUNE
	main.world.free()
	main.world = FakeBattle.new()
	probe.frames(40.0, 6.0)
	probe.f_sim[0] = 30.0
	_play(tuner, int(GraphicsTuner.WARMUP_S * 30.0) + GraphicsTuner.SAMPLE + 5)
	eq(Settings.preset, "high", "the preset when the simulation is the slow part")
	main.world.free()
	for n in [tuner, main, probe]:
		n.free()
	Settings.no_save = was_save


func test_a_player_who_chose_is_offered_optimize_and_it_steps_down() -> void:
	var was_save: bool = Settings.no_save
	Settings.no_save = true
	var probe := FakeProbe.new()
	var main := FakeMain.new()
	main.world = FakeBattle.new()
	var tuner := GraphicsTuner.new()
	tuner.probe = probe
	tuner.main = main
	tuner.fed = true
	add_child(tuner)
	tuner.set_process(false)
	Settings.apply_preset("ultra", false)
	Settings.v.auto_graphics = GraphicsTuner.OFF
	var stretch := int(GraphicsTuner.WARMUP_S * 30.0) + GraphicsTuner.SAMPLE + 5
	# 40 fps on settings they chose: left alone, and not asked
	probe.frames(25.0, 22.0)
	_play(tuner, stretch)
	check(not tuner.offered, "no offer at 40 fps")
	eq(Settings.preset, "ultra", "their preset at 40 fps")
	# 25 fps, the card the hold-up: offered, still unchanged until they say
	probe.frames(40.0, 36.0)
	_play(tuner, GraphicsTuner.SAMPLE + 5)
	check(tuner.offered, "Optimize offered at 25 fps")
	eq(Settings.preset, "ultra", "nothing changed before they choose")
	# they press Optimize: a step down, and the check from there
	tuner.optimize()
	eq(Settings.preset, "high", "Optimize's first step")
	eq(int(Settings.v.auto_graphics), GraphicsTuner.LOWER, "the check carries on, downward only")
	_play(tuner, int(GraphicsTuner.SETTLE_S * 30.0) + GraphicsTuner.SAMPLE + 5)
	eq(Settings.preset, "medium", "still slow on High: the check's next step")
	main.world.free()
	for n in [tuner, main, probe]:
		n.free()
	Settings.no_save = was_save
