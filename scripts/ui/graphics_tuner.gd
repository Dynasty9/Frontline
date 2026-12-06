class_name GraphicsTuner
extends Node
## Picks the graphics preset this computer can carry, as a player new to the
## game would want it picked: first a guess from what the hardware is (before
## anything is drawn), then a check in the first battles, from how long the
## frames really take there.
##
## The guess: a separate graphics card starts on High, a chip built into the
## processor (an Apple M1 or M2, Intel's, AMD's) on Medium, or on Low when it
## also has a dense screen to fill (a Retina Mac: four or five million pixels
## a frame), and the software renderer on Low.
##
## The check: once a battle has run a while (shaders compiled, the camera
## moving about), it times the frames for a while. If the drawing side
## (the graphics card, the renderer, the view's scripts) can't hold 45 frames
## a second, it steps down a preset, says so, and times again. A guess with
## room to spare steps up once (never past High). If it's the battle's
## simulation that's slow, fewer pixels wouldn't help, so the graphics are
## left as they are. A player who picks a preset or a setting themselves turns
## it off; Settings' Detect starts it again.
##
## Settings.v.auto_graphics: OFF, LOWER (may only step down: a player with
## settings from before this existed, or after a step), TUNE (a guess: may
## step up once too), DONE.

enum { OFF, LOWER, TUNE, DONE }

## Frames timed at a stretch (or as many as come in SAMPLE_S seconds, a slow
## computer's few: at least SAMPLE_MIN), and the frame rate the drawing must hold.
const SAMPLE := 480
const SAMPLE_S := 15.0
const SAMPLE_MIN := 60
const TARGET_MS := 1000.0 / 45.0
## Battle seconds to wait before timing (the first frames compile shaders and
## settle the streaming), and again after a change of preset.
const WARMUP_S := 12.0
const SETTLE_S := 4.0
## Room to spare for a step up: the graphics card and the CPU's drawing both
## under this (about half of a 60 Hz frame).
const ROOM_MS := 7.5
## The order presets step through. Ultra and Cinematic are never picked for
## the player: they're a choice, not a fit.
const LADDER := ["low", "medium", "high"]

var probe: Node  # PerfProbe (main.gd's), whose frame records this reads
var main: Node
var fed := false  # (a test feeding it frames: it runs whatever the window and the run)

var _world: Node
var _wait := 0.0  # battle seconds to go before timing
var _spent := 0.0  # seconds spent timing this stretch
var _ms := PackedFloat32Array()
var _draw := PackedFloat32Array()
var _sim := PackedFloat32Array()
var _gpu := PackedFloat32Array()


func _ready() -> void:
	process_priority = 1001  # (after the probe has recorded the frame)
	process_mode = Node.PROCESS_MODE_ALWAYS
	if forced() and active():
		Settings.apply_preset(String(OS.get_environment("FL_TUNER")) if Settings.PRESETS.has(OS.get_environment("FL_TUNER")) else guess_here(), false)
		Settings.v.auto_graphics = TUNE


## Whether the tuner runs in this game at all: not in a test run (whose
## settings are the test's), and not headless. FL_TUNER=1 runs it in a test
## run too (from the guess, saving nothing), to watch it at work with
## FL_DEBUG_TUNER=1.
static func active() -> bool:
	return (not Settings.no_save or forced()) and DisplayServer.get_name() != "headless"


static func forced() -> bool:
	return OS.has_environment("FL_TUNER")


## The preset to start on, from the graphics chip's kind (RenderingDevice
## DEVICE_TYPE_*), its name, how many pixels the screen has, and the renderer.
static func guess(kind: int, adapter: String, pixels: int, method: String) -> String:
	var dense := pixels >= 3_500_000  # (a Retina laptop, a 1440p monitor or more)
	if method == "gl_compatibility" or kind == RenderingDevice.DEVICE_TYPE_CPU:
		return "low"
	var a := adapter.to_lower()
	if "apple" in a:
		# Apple's chips are all built in, so their size is what counts: the base
		# ones (M1, M2...) have a few GPU cores, the Max and Ultra dozens.
		if "max" in a or "ultra" in a:
			return "high"
		if "pro" in a:
			return "medium"
		return "low" if dense else "medium"
	match kind:
		RenderingDevice.DEVICE_TYPE_DISCRETE_GPU:
			return "high"
		RenderingDevice.DEVICE_TYPE_INTEGRATED_GPU:
			return "low" if dense else "medium"
		RenderingDevice.DEVICE_TYPE_VIRTUAL_GPU:
			return "low"
	return "medium"


## This computer's guess.
static func guess_here() -> String:
	var scr := DisplayServer.screen_get_size(DisplayServer.window_get_current_screen())
	return guess(RenderingServer.get_video_adapter_type(), RenderingServer.get_video_adapter_name(), scr.x * scr.y,
		RenderingServer.get_current_rendering_method())


## What the timed frames say: -1 step down, +1 step up, 0 keep it. Each is a
## median over the stretch (ms): the whole frame, the drawing's share (the
## renderer's CPU time and the view's scripts), the battle's simulation, and
## the graphics card's own time (0 where the renderer can't measure it).
static func verdict(frame: float, draw: float, sim: float, gpu: float, may_raise: bool) -> int:
	if frame > TARGET_MS:
		# who held the frame up: lower graphics only help the drawing
		var drawing := maxf(gpu, draw) if gpu > 0.0 else maxf(0.0, frame - sim)
		return -1 if drawing >= sim else 0
	if may_raise and gpu > 0.0 and gpu < ROOM_MS and draw + sim < ROOM_MS:
		return 1
	return 0


## The preset a step away from `preset` (the same one at either end).
static func step(preset: String, by: int) -> String:
	var i := LADDER.find(preset)
	if i < 0:
		# Ultra or Cinematic stepping down go to High; a custom setup has nothing to step from
		return "high" if by < 0 and preset in ["ultra", "cinematic"] else preset
	return LADDER[clampi(i + by, 0, LADDER.size() - 1)]


## Starts over from the guess (Settings' Detect): the guessed preset now, and
## a check in the next battle (or this one).
static func detect() -> void:
	Settings.apply_preset(guess_here())
	Settings.set_v("auto_graphics", TUNE)


func _process(dt: float) -> void:
	var state := int(Settings.get_v("auto_graphics"))
	var w: Node = main.world if main and is_instance_valid(main.world) else null
	if w != _world:
		_world = w
		_reset(WARMUP_S)
	if (state != LOWER and state != TUNE) or w == null or not (active() or fed):
		return
	if w.get("building") or not w.get("loaded") or get_tree().paused or not (get_window().has_focus() or forced() or fed) or Engine.time_scale > 1.01:
		return  # (frames that say nothing about playing: loading, paused, in the background, sped up)
	if _wait > 0.0:
		_wait -= dt * Engine.time_scale
		return
	var i: int = (int(probe.get("_fi")) - 1 + PerfProbe.RING) % PerfProbe.RING
	_ms.append(probe.f_ms[i])
	_sim.append(probe.f_sim[i])
	_draw.append(probe.f_rcpu[i] + probe.f_view[i])
	_gpu.append(probe.f_gpu[i])
	_spent += probe.f_ms[i] / 1000.0  # (the wall clock's: a test run steps the game by a fixed dt)
	if _ms.size() < SAMPLE and (_spent < SAMPLE_S or _ms.size() < SAMPLE_MIN):
		return
	var frame := _median(_ms)
	var v := verdict(frame, _median(_draw), _median(_sim), _median(_gpu), state == TUNE)
	var was := String(Settings.preset)
	var to := step(was, v)
	if OS.has_environment("FL_DEBUG_TUNER"):
		print("TUNER %s: frame %.1f ms, drawing %.1f, sim %.1f, gpu %.1f -> %+d (%s)" % [was, frame, _median(_draw), _median(_sim), _median(_gpu), v, to])
	if v == 0 or to == was:
		Settings.set_v("auto_graphics", DONE)
		if v == 0 and frame > TARGET_MS:
			_tell(w, "warn", "The battle's simulation is what's slow on this computer (%.0f fps), not the graphics, so they're left as they are." % (1000.0 / frame))
		elif v < 0:
			_tell(w, "warn", "Even the Low graphics run at %.0f fps here. Render scale (Settings > Graphics) can go lower still." % (1000.0 / frame))
		return
	Settings.apply_preset(to)
	# after a step either way, it may only go down: one up at most, and never
	# back up after a step down (in this battle or a later one)
	Settings.set_v("auto_graphics", LOWER)
	if v < 0:
		_tell(w, "info", "Graphics set to %s: %s ran at %.0f fps on this computer. Settings > Quality to choose for yourself." % [to.capitalize(), was.capitalize(), 1000.0 / frame])
	else:
		_tell(w, "info", "Graphics set to %s: this computer has room to spare. Settings > Quality to choose for yourself." % to.capitalize())
	_reset(SETTLE_S)


func _reset(wait: float) -> void:
	_wait = wait
	_spent = 0.0
	# (each by name: a packed array in a list is a copy)
	_ms.clear()
	_draw.clear()
	_sim.clear()
	_gpu.clear()


## A line in the battle's message log, and a notice top right.
static func _tell(w: Node, kind: String, text: String) -> void:
	var hud: Node = w.get("hud")
	if hud and is_instance_valid(hud):
		hud.add_message(kind, text)


static func _median(a: PackedFloat32Array) -> float:
	if a.is_empty():
		return 0.0
	var s := a.duplicate()
	s.sort()
	return s[s.size() >> 1]
