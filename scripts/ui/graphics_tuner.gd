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
## With the check off or done, it still watches: a battle whose drawing falls
## under 30 frames a second offers, once a battle, a card with an Optimize
## button (a step down, then the check again), since a player who chose their
## own settings should hear that they're too much rather than have them changed.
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
## The frame rate under which a player who chose their own settings is offered
## Optimize: lower than the check's, since they chose.
const PROMPT_MS := 1000.0 / 30.0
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
var offered := false  # Optimize offered in this battle (once a battle)

var _world: Node
var _wait := 0.0  # battle seconds to go before timing
var _spent := 0.0  # seconds spent timing this stretch
var _ms := PackedFloat32Array()
var _draw := PackedFloat32Array()
var _sim := PackedFloat32Array()
var _gpu := PackedFloat32Array()
var _card: Control


func _ready() -> void:
	process_priority = 1001  # (after the probe has recorded the frame)
	process_mode = Node.PROCESS_MODE_ALWAYS
	if forced() and active() and OS.get_environment("FL_TUNER") != "offer":
		Settings.apply_preset(String(OS.get_environment("FL_TUNER")) if Settings.PRESETS.has(OS.get_environment("FL_TUNER")) else guess_here(), false)
		Settings.v.auto_graphics = TUNE


## Whether the tuner runs in this game at all: not in a test run (whose
## settings are the test's), and not headless. FL_TUNER=1 runs it in a test
## run too (from the guess, saving nothing), to watch it at work with
## FL_DEBUG_TUNER=1; FL_TUNER=offer shows the Optimize card as a battle starts.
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
static func verdict(frame: float, draw: float, sim: float, gpu: float, may_raise: bool, target := TARGET_MS) -> int:
	if frame > target:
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
		offered = false
		_close_card()
		_reset(WARMUP_S)
	if w == null or not (active() or fed):
		return
	var tuning := state == LOWER or state == TUNE
	if not tuning and (offered or String(Settings.preset) == "low"):
		return  # (watching: one offer a battle, and nothing lower to offer)
	if w.get("building") or not w.get("loaded") or get_tree().paused or not (get_window().has_focus() or forced() or fed) or Engine.time_scale > 1.01:
		return  # (frames that say nothing about playing: loading, paused, in the background, sped up)
	if not offered and OS.get_environment("FL_TUNER") == "offer":
		_offer(w, 40.0)  # (FL_TUNER=offer: the card at once, to look at it)
		return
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
	if not tuning:
		if verdict(frame, _median(_draw), _median(_sim), _median(_gpu), false, PROMPT_MS) < 0:
			_offer(w, frame)
		_reset(0.0)  # (and keep watching: a big fight later on can slow it)
		return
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


## The card offering Optimize, under the log top right.
func _offer(w: Node, frame: float) -> void:
	offered = true
	if OS.has_environment("FL_DEBUG_TUNER"):
		print("TUNER offer: %s at %.1f ms" % [Settings.preset, frame])
	var hud: Node = w.get("hud")
	var root: Control = hud.get("root") if hud and is_instance_valid(hud) else null
	if root == null:
		return
	_card = PanelContainer.new()
	_card.name = "OptimizeGraphics"
	_card.process_mode = Node.PROCESS_MODE_ALWAYS  # (its buttons work while paused)
	_card.add_theme_stylebox_override("panel", UiKit.frame(Color(-1, 0, 0), 12.0))
	_card.anchor_left = 1.0
	_card.anchor_right = 1.0
	_card.offset_left = -394
	_card.offset_right = -14
	_card.offset_top = 300
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 8)
	_card.add_child(col)
	col.add_child(UiKit.header("Graphics", "%.0f FPS" % (1000.0 / frame)))
	var say := UiKit.label("The battle is running slowly, and the graphics are what's holding it up. Optimize lowers them until it runs smoothly.", 13)
	say.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	say.custom_minimum_size.x = 350
	col.add_child(say)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	col.add_child(row)
	var go := UiKit.button("Optimize", "primary", 130, 30)
	go.focus_mode = Control.FOCUS_ALL
	go.add_theme_stylebox_override("focus", UiKit.box(Color(0, 0, 0, 0), 0, UiKit.TEXT, 2, 0.0))
	go.pressed.connect(func() -> void: Sfx.ui("click"); optimize())
	row.add_child(go)
	var no := UiKit.button("Not now", "quiet", 0, 30)
	no.focus_mode = Control.FOCUS_ALL
	no.add_theme_stylebox_override("focus", UiKit.box(Color(0, 0, 0, 0), 0, UiKit.TEXT, 2, 0.0))
	no.pressed.connect(func() -> void: Sfx.ui("click"); dismiss())
	row.add_child(no)
	root.add_child(_card)


## Optimize: a step down now, and the check from there (further down only).
func optimize() -> void:
	_close_card()
	var was := String(Settings.preset)
	# a custom setup has no step: a middling preset (Low where Low is the guess)
	var to := step(was, -1) if was != "custom" else ("low" if guess_here() == "low" else "medium")
	Settings.apply_preset(to)
	Settings.set_v("auto_graphics", LOWER)
	_tell(_world, "info", "Graphics set to %s. They'll be timed again in a moment, and lowered further if they need it." % to.capitalize())
	_reset(SETTLE_S)


func dismiss() -> void:
	_close_card()
	_tell(_world, "info", "Settings > Quality > Detect picks graphics for this computer whenever you like.")


func _close_card() -> void:
	if _card and is_instance_valid(_card):
		_card.queue_free()
	_card = null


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
	if w == null or not is_instance_valid(w):
		return
	var hud: Node = w.get("hud")
	if hud and is_instance_valid(hud):
		hud.add_message(kind, text)


static func _median(a: PackedFloat32Array) -> float:
	if a.is_empty():
		return 0.0
	var s := a.duplicate()
	s.sort()
	return s[s.size() >> 1]
