class_name TopoBackdrop
extends ColorRect
## The living map behind every screen outside a battle: the title, the menu and
## the loading screen (and, see-through, behind the menus in a battle). A
## survey sheet of rolling ground seen from high up: fine contours with every
## fifth an index contour lettered with its height, spot heights on the
## summits, a map grid with its numbers and a ruler round the margins. The
## ground folds and drifts so slowly you notice it more than see it, and its
## lines are tinted in colours that wander round the interface theme's six
## (brass, ember, rose, violet, blue and jade in Field Brass). It stays a
## backdrop: awake it is only a little brighter than the boot splash's map. The
## whole sheet leans a little after the cursor, and a click sends a faint ring
## out across it. The view pans slowly to the right over the sheet, clouds
## drift over it, and on the title and the menu the map is at work: now and
## then a band of interference races across it and what it passes over turns
## up for a few seconds, a contact, a unit moving off, an axis of advance to an
## objective.
##
## Every copy draws the same picture at the same moment (one shared clock, one
## shared cursor, one survey), so one screen can fade into another and only
## what's in front of the map changes.

static var SHADER: String = preload("res://scripts/shaders/topo_backdrop/shader.gdshaderinc").code

## Clouds over the map, nearer than the ground: they slide across faster than
## the view pans and lean further after the cursor, and each casts a soft
## shadow a little below and to the right of itself. Drawn over the lettering,
## so a shadow darkens the figures under it too.
static var CLOUDS: String = preload("res://scripts/shaders/topo_backdrop/clouds.gdshaderinc").code

const LEAN := 0.04  # how far the sheet follows the cursor (screen heights, with it at the edge)
const PAN := 0.007  # how fast the view pans to the right over the sheet (screen heights a second)
const GRID := 6.0  # grid squares per screen height (as the shader's)
const EASTING := 31  # the grid's numbers: the first square right of the centre
const NORTHING := 58  # and the first above it
const BG := Color(0.031, 0.039, 0.043)
const SLEEP_LINE := Color(0.105, 0.115, 0.115)
const SURVEY_EVERY := 0.5  # seconds between surveys of the drifting ground
# The menu's survey: now and then a band of interference races across the
# screen, and what it passes over turns up for a few seconds: a contact, a unit
# on the move, an axis of advance to an objective. Nothing stays; it's the map
# at work.
const TACT_START := 4.0  # the first pass, seconds in (after the title)
const TACT_CYCLE := 11.0  # from one pass to the next
const TACT_SWEEP := 1.1  # how long a pass takes to cross the screen
const TACT_LIFE := 9.0  # how long what it turns up stays
const TACT_INK := 0.55  # how strongly it's drawn: a backdrop, never a display
const CALLSIGNS := ["BRAVO 2", "CHARLIE 1", "FOXTROT 3", "GOLF 1", "ECHO 2", "DELTA 4", "KILO 1"]
const OBJECTIVES := ["OBJ IRON", "OBJ RIDGE", "OBJ LANTERN", "OBJ ANVIL", "OBJ FALCON", "OBJ HARVEST"]
enum Tact { CONTACT, UNIT, AXIS }


## A height lettered on the map: on an index contour, along the line, or a
## spot height on a summit.
class Mark:
	var id := 0
	var spot := false
	var at := Vector2.ZERO  # on the ground (TopoSurvey's positions), easing toward the last survey's
	var to := Vector2.ZERO
	var ang := 0.0
	var ang_to := 0.0
	var level := 0
	var text := ""
	var half := 0.0  # half the figure's length (screen heights), for the gap in the line
	var a := 0.0  # how far it's shown
	var keep := true  # the last survey still had it (else it fades out)


## One survey, run on a worker thread.
class Job:
	var t := 0.0
	var centre := Vector2.ZERO
	var aspect := 1.0
	var old: Array = []
	var out: Array = []

	func run() -> void:
		out = TopoSurvey.survey(t, aspect, centre, old)


## Draws the lettering over the map (a child, so the map's shader isn't on it).
class Ink:
	extends Control
	var map: TopoBackdrop

	func _draw() -> void:
		map._draw_ink(self)


static var _shader: Shader
static var _cloud_shader: Shader
static var _clock := 0.0
static var _frame := -1
static var _mouse := Vector2(0.5, 0.5)
static var _mouse_to := Vector2(0.5, 0.5)
static var _mouse_on := 0.0
static var _moved := false  # the cursor has moved since the game started
static var _pinned := false  # --menu-cursor: held still for screenshots
static var _held := false  # --intro-at: the clock stopped for screenshots
static var _taps: Array = []  # [Vector2 (fraction of the screen), clock when clicked]
static var _tap_frame := -1
static var _keys: Array = (UiKit.THEMES.brass.map as Array).duplicate()  # the colours drawn now
static var _keys_to: Array = _keys.duplicate()  # and the theme's, which they ease toward
static var _keys_packed := PackedVector3Array()
static var _marks: Array = []  # Mark
static var _next_mark := 0
static var _surveyed := -1.0  # the clock when the last survey began
static var _task := -1  # the survey under way on a worker
static var _job: Job
static var _aspect := 16.0 / 9.0
static var _copies := 0
static var _tact_rng := RandomNumberGenerator.new()

var wake_at := Vector2(0.5, 0.5)
var wake_t := 1000.0
var shade := 0.0
var scan := 0.0
var quiet := Vector3(0.5, 0.5, 0.0)
var zoom := 1.0
var see_through := 0.0
var _mat: ShaderMaterial
var _ink: Ink
var _clouds: ColorRect
var _cloud_mat: ShaderMaterial
var _gaps := PackedVector4Array()
var _gap_size := PackedVector2Array()


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	color = BG
	if _shader == null:
		_shader = Shader.new()
		_shader.code = SHADER.format({"SCALE": _glsl(TopoSurvey.SCALE), "LEVELS": _glsl(TopoSurvey.LEVELS), "ROUGH": _glsl(TopoSurvey.ROUGH),
			"CREASED": str(TopoSurvey.CREASED), "CREASE": _glsl(TopoSurvey.CREASE), "CREEP": _glsl(TopoSurvey.CREEP),
			"WARP": _glsl(TopoSurvey.WARP), "DRIFT": _glsl(TopoSurvey.DRIFT), "TILT": _glsl(TopoSurvey.TILT)})
	_mat = ShaderMaterial.new()
	_mat.shader = _shader
	material = _mat
	_ink = Ink.new()
	_ink.map = self
	_ink.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_ink)
	_ink.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	if _cloud_shader == null:
		_cloud_shader = Shader.new()
		_cloud_shader.code = CLOUDS
	_cloud_mat = ShaderMaterial.new()
	_cloud_mat.shader = _cloud_shader
	_clouds = ColorRect.new()
	_clouds.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_clouds.material = _cloud_mat
	add_child(_clouds)
	_clouds.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_gaps.resize(12)
	_gap_size.resize(12)
	_push()


func _enter_tree() -> void:
	_copies += 1


func _exit_tree() -> void:
	_copies -= 1
	if _copies <= 0 and _task >= 0:
		WorkerThreadPool.wait_for_task_completion(_task)  # nothing may be left running on a worker at exit
		_task = -1


static func _glsl(v: Variant) -> String:
	if v is Vector2:
		return "vec2(%.6f, %.6f)" % [v.x, v.y]
	return "%.6f" % float(v)


## How far the intro's wave has spread, in screen heights, t seconds after it
## went out (as the shader has it).
static func wave_front(t: float) -> float:
	return 2.4 * (1.0 - exp(-t * 0.8))


## The shared clock, cursor and survey, once a frame. The clock runs in real
## time (not a test's --timescale) and from 0 on the first frame drawn, which is
## the boot splash; it advances by at most a tenth of a second, so a long build
## frame doesn't jump the map.
static func _tick(vp: Viewport, delta: float) -> void:
	var f := Engine.get_process_frames()
	if f == _frame:
		return
	var first := _frame < 0
	var dt := 0.0 if first or _held else minf(delta / maxf(Engine.time_scale, 0.001), 0.1)
	_frame = f
	_clock += dt
	# a new theme's colours flow into the map over a second or so
	var k := 1.0 - exp(-dt * 2.5)
	_keys_packed.resize(6)
	for i in 6:
		_keys[i] = (_keys[i] as Color).lerp(_keys_to[i], k)
		var c: Color = _keys[i]
		_keys_packed[i] = Vector3(c.r, c.g, c.b)
	if vp:
		var vs := vp.get_visible_rect().size
		_aspect = vs.x / maxf(vs.y, 1.0)
		if not _pinned:
			var m := vp.get_mouse_position()
			var inside := Rect2(Vector2.ZERO, vs).has_point(m) and DisplayServer.window_is_focused()
			if inside and _moved:
				_mouse_to = m / vs
			_mouse_on = move_toward(_mouse_on, 1.0 if inside and _moved else 0.0, dt * 0.8)
	_mouse = _mouse.lerp(_mouse_to, 1.0 - exp(-dt * 2.0))  # the map follows lazily, never snaps
	for i in range(_taps.size() - 1, -1, -1):
		if _clock - float(_taps[i][1]) > 1.6:
			_taps.remove_at(i)
	_letter(dt, first)


## Keep the lettering on the drifting ground: a survey at once on the first
## frame (the boot splash has its figures), then one after another on a worker,
## each carrying the figures along and finding room for new ones, which fade in
## as the ones the ground has shrugged off fade out.
static func _letter(dt: float, first: bool) -> void:
	if _task >= 0 and WorkerThreadPool.is_task_completed(_task):
		WorkerThreadPool.wait_for_task_completion(_task)
		_task = -1
		_take(_job.out, false)
	if first:
		_surveyed = _clock
		_take(TopoSurvey.survey(_clock, _aspect, camera(), []), true)
	elif _task < 0 and _clock - _surveyed >= SURVEY_EVERY:
		_surveyed = _clock
		_job = Job.new()
		_job.t = _clock
		_job.aspect = _aspect
		_job.centre = camera()
		for mk: Mark in _marks:
			if mk.keep:
				_job.old.append([mk.id, mk.spot, mk.to, mk.level])
		_task = WorkerThreadPool.add_task(_job.run, false, "Topo survey")
	var k := 1.0 - exp(-dt * 3.0)
	for i in range(_marks.size() - 1, -1, -1):
		var mk: Mark = _marks[i]
		mk.at = mk.at.lerp(mk.to, k)
		mk.ang = lerp_angle(mk.ang, mk.ang_to, k)
		mk.a = move_toward(mk.a, 1.0 if mk.keep else 0.0, dt * 1.2)
		if not mk.keep and mk.a <= 0.0:
			_marks.remove_at(i)


static func _take(out: Array, at_once: bool) -> void:
	var seen := {}
	for r: Variant in out:
		var mk: Mark = null
		for o: Mark in _marks:
			if o.id == int(r[0]):
				mk = o
				break
		if mk == null:
			mk = Mark.new()
			mk.id = _next_mark
			_next_mark += 1
			mk.spot = r[1]
			mk.at = r[2]
			mk.ang = r[3]
			mk.a = 1.0 if at_once else 0.0
			_marks.append(mk)
		mk.to = r[2]
		mk.ang_to = r[3]
		mk.level = r[4]
		mk.text = r[5]
		mk.half = (UiKit.text_width(mk.text, 11, 500) * 0.5 + 4.0) / 1080.0
		mk.keep = true
		seen[mk.id] = true
	for mk: Mark in _marks:
		if not seen.has(mk.id):
			mk.keep = false


## The theme's six colours for the contours. Before the first frame they're
## taken at once (the boot splash must match); after it they ease in.
static func set_palette(cols: Array) -> void:
	_keys_to = cols.duplicate()
	if _frame < 0:
		_keys = cols.duplicate()


## Start the clock that far in (screenshots of later colours).
static func start_at(seconds: float) -> void:
	_clock = seconds


## Stop the clock at a moment (screenshots of the title, and the boot splash).
static func hold(seconds: float) -> void:
	_clock = seconds
	_held = true


## Hold the cursor at a spot (fractions of the screen) and the map leaning
## after it, for screenshots.
static func pin_cursor(at: Vector2) -> void:
	_pinned = true
	_mouse = at
	_mouse_to = at
	_mouse_on = 1.0


func _input(ev: InputEvent) -> void:
	if not is_visible_in_tree():
		return
	if ev is InputEventMouseMotion:
		_moved = true
	elif ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT and _tap_frame != Engine.get_process_frames():
		_tap_frame = Engine.get_process_frames()
		var vs := get_viewport().get_visible_rect().size
		_taps.append([(ev as InputEventMouseButton).position / vs, _clock])
		if _taps.size() > 4:
			_taps.pop_front()


func _process(dt: float) -> void:
	if not is_visible_in_tree():
		return
	_tick(get_viewport(), dt)
	_push()
	_ink.queue_redraw()


## How far the sheet has slid after the cursor, on a screen of that aspect
## (screen heights).
static func _lean(aspect: float) -> Vector2:
	return (_mouse - Vector2(0.5, 0.5)) * Vector2(aspect, 1.0) * LEAN * _mouse_on


## Where the view is over the sheet (screen heights): it pans slowly to the
## right with the clock, so the ground, its grid and its figures drift left.
static func camera() -> Vector2:
	return Vector2(_clock * PAN, 0.0)


func _push() -> void:
	if _mat == null:
		return
	var aspect := size.x / maxf(size.y, 1.0)
	var lean := _lean(aspect)
	var cam := camera()
	_mat.set_shader_parameter("aspect", aspect)
	_mat.set_shader_parameter("cam", cam)
	_mat.set_shader_parameter("clock", _clock)
	_mat.set_shader_parameter("wake_at", wake_at)
	_mat.set_shader_parameter("wake_t", wake_t)
	_mat.set_shader_parameter("lean", lean)
	_mat.set_shader_parameter("shade", shade)
	_mat.set_shader_parameter("scan", scan)
	_mat.set_shader_parameter("survey", _sweep(aspect) if _tactical() else Vector2.ZERO)
	_mat.set_shader_parameter("quiet", quiet)
	_mat.set_shader_parameter("zoom", zoom)
	_mat.set_shader_parameter("grain", 0.0 if _held else 1.0)
	_mat.set_shader_parameter("see_through", see_through)
	if _keys_packed.size() < 6:
		_keys_packed.resize(6)
		for i in 6:
			var c: Color = _keys[i]
			_keys_packed[i] = Vector3(c.r, c.g, c.b)
	_mat.set_shader_parameter("keys", _keys_packed)  # a held frame is a still (the boot splash is one: no grain keeps it small)
	var taps := PackedVector3Array()
	for i in 4:
		if i < _taps.size():
			var tp: Vector2 = _taps[i][0]
			taps.append(Vector3(tp.x, tp.y, _clock - float(_taps[i][1])))
		else:
			taps.append(Vector3(0.5, 0.5, 99.0))
	_mat.set_shader_parameter("taps", taps)
	# the gaps in the index contours under their figures
	var n := 0
	for mk: Mark in _marks:
		if n >= 12:
			break
		if mk.spot or mk.a <= 0.0:
			continue
		var p := (mk.at - cam) * zoom + lean
		_gaps[n] = Vector4(p.x, p.y, cos(mk.ang), sin(mk.ang))
		_gap_size[n] = Vector2(mk.half, _shown(mk, p, aspect))
		n += 1
	for i in range(n, 12):
		_gap_size[i] = Vector2.ZERO
	_mat.set_shader_parameter("gaps", _gaps)
	_mat.set_shader_parameter("gap_size", _gap_size)
	# the clouds come in after the wake, and stay off over a battle
	var cloud := 0.0 if see_through > 0.0 else smoothstep(0.6, 3.0, _clock)
	_clouds.visible = cloud > 0.0
	if _clouds.visible:
		_cloud_mat.set_shader_parameter("aspect", aspect)
		_cloud_mat.set_shader_parameter("clock", _clock)
		_cloud_mat.set_shader_parameter("lean", lean)
		_cloud_mat.set_shader_parameter("pan", PAN)
		_cloud_mat.set_shader_parameter("strength", cloud)


## How far a figure is shown at a point on the screen (screen heights from the
## centre): as it fades in or out, and not at all in the calm patch behind a
## title or a briefing, asleep or awake.
func _shown(mk: Mark, p: Vector2, aspect: float) -> float:
	return mk.a * _calm(p, aspect)


## 0 in the middle of the calm patch behind a title or a briefing, 1 clear of it.
func _calm(p: Vector2, aspect: float) -> float:
	return clampf(1.0 - quiet.z * 1.6 * _quiet_falloff(p, aspect), 0.0, 1.0)


## 1 in the middle of the calm patch, falling away to 0 clear of it.
func _quiet_falloff(p: Vector2, aspect: float) -> float:
	var dq := (p - (Vector2(quiet.x, quiet.y) - Vector2(0.5, 0.5)) * Vector2(aspect, 1.0)) / Vector2(0.6, 0.27)
	return exp(-dq.dot(dq))


## How much of the map's light reaches a point on the screen (screen heights
## from the centre), as the shader has it, and how awake the map is there.
func _lit(p: Vector2, aspect: float) -> Vector2:
	var uv := p / Vector2(aspect, 1.0) + Vector2(0.5, 0.5)
	var wp := (wake_at - Vector2(0.5, 0.5)) * Vector2(aspect, 1.0)
	var front := -1.0 if wake_t < 0.0 else wave_front(wake_t)
	var awake := smoothstep(front + 0.02, front - 0.22, p.distance_to(wp))
	var vu := uv - Vector2(0.5, 0.5)
	var k := 1.0 - 0.9 * vu.dot(vu)
	var sx := clampf(uv.x * aspect / 0.75, 0.0, 1.0)
	var dark := lerpf(0.82, 0.5, sx / 0.55) if sx < 0.55 else lerpf(0.5, 0.0, (sx - 0.55) / 0.45)
	k *= 1.0 - dark * shade
	k *= 1.0 - quiet.z * awake * _quiet_falloff(p, aspect)
	return Vector2(k, awake)


static func _wheel(x: float) -> Color:
	x = fposmod(x, 1.0) * 6.0
	var c: Color = _keys[0]
	for i in 6:
		c = c.lerp(_keys[(i + 1) % 6], smoothstep(float(i), float(i + 1), x))
	return c


## The colour of the map's ink at a point on the screen (screen heights from the
## centre), as the shader lights its index contours there: grey asleep, tinted
## awake, under the same vignette, shading and calm patch.
func _ink_colour(p: Vector2, aspect: float, lean: Vector2, h: float, boost := 1.4) -> Color:
	var lit := _lit(p, aspect)
	var dir := Vector2(cos(_clock * 0.008), sin(_clock * 0.008))
	var lc := _wheel(_clock / 180.0 + (p - lean).dot(dir) * 0.16 + h * 0.1)
	var line := (SLEEP_LINE * 1.25).lerp(SLEEP_LINE * 0.6 + lc * 0.21, lit.y)
	var c := BG + line * boost
	return Color(c.r * lit.x, c.g * lit.x, c.b * lit.x)


## Whether this copy shows the survey's sweep and what it turns up: on the
## menu and the title, not over a battle or on the loading screen (which has
## its own beam).
func _tactical() -> bool:
	return see_through <= 0.0 and scan <= 0.0


## Where the survey's band of interference is across the screen (its leading
## edge, screen heights from the centre) and how strongly it shows: it races
## across once a cycle, left to right, and is gone between.
static func _sweep(aspect: float) -> Vector2:
	var c := _clock - TACT_START
	if c < 0.0:
		return Vector2.ZERO
	var u := fposmod(c, TACT_CYCLE) / TACT_SWEEP
	if u >= 1.0:
		return Vector2.ZERO
	var x0 := -aspect * 0.5 - 0.15
	return Vector2(lerpf(x0, -x0, u), smoothstep(0.0, 0.05, u) * (1.0 - smoothstep(0.95, 1.0, u)))


## What the passes of this cycle and the last have turned up and is still on the
## map: [kind, place on the sheet, seconds since the pass found it, angle,
## length, label]. A pure function of the clock (each cycle's events come from
## its own seed), so every copy shows the same, and a held clock the same again.
static func _tactics(aspect: float) -> Array:
	var out: Array = []
	var c := _clock - TACT_START
	if c < 0.0:
		return out
	var cur := int(floorf(c / TACT_CYCLE))
	var x0 := -aspect * 0.5 - 0.15
	for n: int in [cur - 1, cur]:
		if n < 0:
			continue
		_tact_rng.seed = 7919 * n + 104729
		var count := 2 + _tact_rng.randi() % 2
		var placed: Array = []
		for k in count:
			# the right of the screen mostly: the menu's column covers the left
			var g := Vector2.ZERO
			for attempt in 8:
				g = Vector2(_tact_rng.randf_range(-0.12, aspect * 0.5 - 0.14), _tact_rng.randf_range(-0.36, 0.34))
				var clear := true
				for o: Variant in placed:
					if g.distance_to(o) < 0.24:
						clear = false
				if clear:
					break
			placed.append(g)
			var ang := _tact_rng.randf_range(-PI, PI)
			var length := _tact_rng.randf_range(0.17, 0.25)
			var kind: int = (n + k) % 3
			var label := ""
			if kind == Tact.UNIT:
				label = CALLSIGNS[_tact_rng.randi() % CALLSIGNS.size()]
			elif kind == Tact.AXIS:
				label = OBJECTIVES[_tact_rng.randi() % OBJECTIVES.size()]
				# an axis heads into the sheet, not off it
				var end := g + Vector2(cos(ang), sin(ang)) * length
				if absf(end.x) > aspect * 0.5 - 0.1 or absf(end.y) > 0.4:
					ang += PI
			var seen := float(n) * TACT_CYCLE + (g.x - x0) / (-2.0 * x0) * TACT_SWEEP
			var age := c - seen
			if age >= 0.0 and age < TACT_LIFE:
				# found where it was on the screen then; it stays put on the sheet
				out.append([kind, g + Vector2((TACT_START + seen) * PAN, 0.0), age, ang, length, label])
	return out


## A six-figure grid reference for a point on the sheet, as the margins number it.
static func _grid_ref(g: Vector2) -> String:
	var ex := g.x * GRID
	var ny := g.y * GRID
	var south := ceilf(ny)
	var e := posmod(EASTING + int(floorf(ex)), 100) * 10 + int(floorf((ex - floorf(ex)) * 10.0))
	var n := posmod(NORTHING - int(south), 100) * 10 + int(floorf((south - ny) * 10.0))
	return "%03d %03d" % [e, n]


## The survey's finds as drawn this frame: where a point on the sheet lands on
## the screen, and the canvas, scale and lettering to draw them with.
class TactPen:
	var ci: Control
	var font: Font
	var fs := 0
	var u := 1.0  # pixels per 1080th of the screen's height
	var hgt := 1.0
	var mid := Vector2.ZERO
	var cam := Vector2.ZERO
	var zoom := 1.0
	var lean := Vector2.ZERO

	## A point on the sheet, in pixels on the screen.
	func px(q: Vector2) -> Vector2:
		return ((q - cam) * zoom + lean) * hgt + mid


## What the survey turns up, drawn faint: a contact (a hostile frame, a ring as
## it's found, its grid square bracketed for a moment and its reference), a unit
## moving off along a track, and an axis of advance pencilled in to an
## objective. They fade in as the band finds them and out after a few seconds,
## and drift left with the sheet as the view pans.
func _draw_tactics(ci: Control, vs: Vector2, aspect: float, lean: Vector2, font: Font, fs: int) -> void:
	var pen := TactPen.new()
	pen.ci = ci
	pen.font = font
	pen.fs = fs
	pen.hgt = maxf(vs.y, 1.0)
	pen.u = pen.hgt / 1080.0
	pen.mid = vs * 0.5
	pen.cam = camera()
	pen.zoom = zoom
	pen.lean = lean
	for ev: Variant in _tactics(aspect):
		var g: Vector2 = ev[1]
		var age: float = ev[2]
		var p := (g - pen.cam) * zoom + lean
		var lit := _lit(p, aspect)
		var a := TACT_INK * lit.x * lit.y * _calm(p, aspect) * smoothstep(0.0, 0.35, age) * (1.0 - smoothstep(TACT_LIFE - 1.6, TACT_LIFE, age))
		if a <= 0.01:
			continue
		var at := p * pen.hgt + pen.mid
		var ink := _ink_colour(p, aspect, lean, 0.0, 2.2)
		ink.a = a / TACT_INK
		match int(ev[0]):
			Tact.CONTACT:
				_draw_contact(pen, g, at, age, a, ink)
			Tact.UNIT:
				_draw_unit(pen, ev, at, age, a, ink)
			Tact.AXIS:
				_draw_axis(pen, ev, age, a)


## A contact: a hostile frame, a ring going out as it's found, its grid square
## bracketed while it's fresh, and its grid reference.
static func _draw_contact(pen: TactPen, g: Vector2, at: Vector2, age: float, a: float, ink: Color) -> void:
	var ci := pen.ci
	var u := pen.u
	var red := Defs.TEAM_COLORS[1] as Color
	var s := 7.0 * u
	var dia := PackedVector2Array([at + Vector2(0, -s), at + Vector2(s, 0), at + Vector2(0, s), at + Vector2(-s, 0), at + Vector2(0, -s)])
	ci.draw_colored_polygon(dia, Color(red, a * 0.18))
	ci.draw_polyline(dia, Color(red, a), 1.5 * u, true)
	var e := age / 1.4
	if e < 1.0:
		ci.draw_arc(at, (9.0 + 30.0 * UiFx.out_cubic(e)) * u, 0.0, TAU, 48, Color(red, a * (1.0 - e)), 1.2 * u, true)
	var b := a * (1.0 - smoothstep(1.0, 2.6, age))
	if b > 0.01:
		_bracket_square(pen, g, b)
	ci.draw_string(pen.font, at + Vector2(12.0 * u, -1.0 * u), "CONTACT", HORIZONTAL_ALIGNMENT_LEFT, -1, pen.fs - 1, Color(red, a))
	ci.draw_string(pen.font, at + Vector2(12.0 * u, pen.fs + 1.0 * u), _grid_ref(g), HORIZONTAL_ALIGNMENT_LEFT, -1, pen.fs - 1, ink)


## The corners of the grid square a point on the sheet is in, bracketed.
static func _bracket_square(pen: TactPen, g: Vector2, alpha: float) -> void:
	var sq0 := pen.px(Vector2(floorf(g.x * GRID), floorf(g.y * GRID)) / GRID)
	var side := pen.hgt / GRID * pen.zoom
	var arm := 9.0 * pen.u
	var lines := PackedVector2Array()
	for cx: float in [0.0, 1.0]:
		for cy: float in [0.0, 1.0]:
			var o: Vector2 = sq0 + Vector2(cx, cy) * side
			var dx: float = 1.0 - 2.0 * cx
			var dy: float = 1.0 - 2.0 * cy
			lines.append_array([o, o + Vector2(arm * dx, 0.0), o, o + Vector2(0.0, arm * dy)])
	pen.ci.draw_multiline(lines, Color(UiKit.ACCENT, alpha), 1.5 * pen.u)


## A unit moving off along a track from where it was found, with its callsign.
static func _draw_unit(pen: TactPen, ev: Array, at: Vector2, age: float, a: float, ink: Color) -> void:
	var ci := pen.ci
	var u := pen.u
	var blue := Defs.TEAM_COLORS[0] as Color
	var dir := Vector2(cos(float(ev[3])), sin(float(ev[3])))
	var g: Vector2 = ev[1]
	var now := pen.px(g + dir * 0.045 * UiFx.in_out((age - 0.6) / (TACT_LIFE - 2.0)))
	if at.distance_to(now) > 2.0 * u:
		ci.draw_dashed_line(at, now, Color(blue, a * 0.7), 1.2 * u, 4.0 * u)
	var r := Rect2(now - Vector2(8.0, 5.5) * u, Vector2(16.0, 11.0) * u)
	ci.draw_rect(r, Color(blue, a * 0.18))
	ci.draw_rect(r, Color(blue, a), false, 1.5 * u)
	ci.draw_multiline(PackedVector2Array([r.position, r.end, Vector2(r.position.x, r.end.y), Vector2(r.end.x, r.position.y)]), Color(blue, a), 1.2 * u)
	ci.draw_string(pen.font, now + Vector2(12.0 * u, 4.0 * u), String(ev[5]), HORIZONTAL_ALIGNMENT_LEFT, -1, pen.fs - 1, ink)


## An axis of advance, pencilled in as it's planned: the line grows to its
## objective, which is then ringed and named.
static func _draw_axis(pen: TactPen, ev: Array, age: float, a: float) -> void:
	var ci := pen.ci
	var u := pen.u
	var g: Vector2 = ev[1]
	var dir := Vector2(cos(float(ev[3])), sin(float(ev[3])))
	var length: float = ev[4]
	var bend := Vector2(-dir.y, dir.x) * length * 0.18
	var drawn := UiFx.out_cubic((age - 0.2) / 2.4)
	var col := Color(UiKit.ACCENT, a)
	var pts := PackedVector2Array()
	for i in 19:
		var t := drawn * float(i) / 18.0
		pts.append(pen.px(g + dir * length * t + bend * 4.0 * t * (1.0 - t)))
	if drawn > 0.02:
		ci.draw_polyline(pts, col, 2.0 * u, true)
	if drawn <= 0.97:
		return
	var tip := pts[pts.size() - 1]
	var back := (pts[pts.size() - 3] - tip).normalized() * 10.0 * u
	ci.draw_polyline(PackedVector2Array([tip + back.rotated(0.45), tip, tip + back.rotated(-0.45)]), col, 2.0 * u, true)
	var obj := pen.px(g + dir * length * 1.12)
	for i in 8:
		var a0 := float(i) / 8.0 * TAU
		ci.draw_arc(obj, 13.0 * u, a0, a0 + TAU / 16.0, 6, col, 1.5 * u, true)
	ci.draw_string(pen.font, obj + Vector2(17.0 * u, 4.0 * u), String(ev[5]), HORIZONTAL_ALIGNMENT_LEFT, -1, pen.fs - 1, col)


## The lettering: the grid's numbers in the margins, the heights along the
## index contours and the spot heights, in the map's own ink.
func _draw_ink(ci: Control) -> void:
	var vs := size
	var hgt := maxf(vs.y, 1.0)
	var aspect := vs.x / hgt
	var u := hgt / 1080.0
	var lean := _lean(aspect)
	var cam := camera()
	var font := UiKit.font(500)
	var fs := maxi(9, roundi(11.0 * u))
	var gs := maxi(9, roundi(12.0 * u))
	var cap := fs * 0.36
	var mid := vs * 0.5
	# the grid's numbers: eastings along the top and bottom, northings up the sides
	var wx := (Vector2(-aspect * 0.5, aspect * 0.5) - Vector2(lean.x, lean.x)) / zoom + Vector2(cam.x, cam.x)
	for i in range(floori(wx.x * GRID) - 1, ceili(wx.y * GRID) + 2):
		var x := ((float(i) / GRID - cam.x) * zoom + lean.x) * hgt + mid.x
		if x < 4.0 * u or x > vs.x - 24.0 * u:
			continue
		var s := "%02d" % posmod(EASTING + i, 100)
		var p := Vector2(x, 0.0) - mid
		ci.draw_string(font, Vector2(x + 3.0 * u, 12.0 * u + gs * 0.72), s, HORIZONTAL_ALIGNMENT_LEFT, -1, gs, _ink_colour(Vector2(p.x / hgt, -0.47), aspect, lean, 0.0, 1.8))
		ci.draw_string(font, Vector2(x + 3.0 * u, vs.y - 12.0 * u), s, HORIZONTAL_ALIGNMENT_LEFT, -1, gs, _ink_colour(Vector2(p.x / hgt, 0.47), aspect, lean, 0.0, 1.8))
	var wy := (Vector2(-0.5, 0.5) - Vector2(lean.y, lean.y)) / zoom + Vector2(cam.y, cam.y)
	for j in range(floori(wy.x * GRID) - 1, ceili(wy.y * GRID) + 2):
		var y := ((float(j) / GRID - cam.y) * zoom + lean.y) * hgt + mid.y
		if y < 30.0 * u or y > vs.y - 8.0 * u:
			continue
		var s := "%02d" % posmod(NORTHING - j, 100)
		var py := (y - mid.y) / hgt
		var w := font.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, gs).x
		ci.draw_string(font, Vector2(13.0 * u, y - 3.0 * u), s, HORIZONTAL_ALIGNMENT_LEFT, -1, gs, _ink_colour(Vector2(-aspect * 0.5 + 0.02, py), aspect, lean, 0.0, 1.8))
		ci.draw_string(font, Vector2(vs.x - 13.0 * u - w, y - 3.0 * u), s, HORIZONTAL_ALIGNMENT_LEFT, -1, gs, _ink_colour(Vector2(aspect * 0.5 - 0.02, py), aspect, lean, 0.0, 1.8))
	# the heights: along the index contours (upright, the line broken under
	# them) and beside a dot on each summit
	for mk: Mark in _marks:
		if mk.a <= 0.0:
			continue
		var p := (mk.at - cam) * zoom + lean
		var at := p * hgt + mid
		if at.x < -40.0 or at.y < -20.0 or at.x > vs.x + 40.0 or at.y > vs.y + 20.0:
			continue
		var h := (float(mk.level) - _clock * TopoSurvey.CREEP) / TopoSurvey.LEVELS
		var col := _ink_colour(p, aspect, lean, h)
		col.a = _shown(mk, p, aspect)
		if col.a <= 0.01:
			continue
		if mk.spot:
			ci.draw_circle(at, 1.6 * u, col, true, -1.0, true)
			ci.draw_string(font, at + Vector2(4.0 * u, cap), mk.text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, col)
		else:
			var w := font.get_string_size(mk.text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
			ci.draw_set_transform(at, mk.ang)
			ci.draw_string(font, Vector2(-w * 0.5, cap), mk.text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, col)
			ci.draw_set_transform(Vector2.ZERO)
	if _tactical():
		_draw_tactics(ci, vs, aspect, lean, font, fs)
