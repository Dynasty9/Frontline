class_name GrassTrample
extends RefCounted
## Where men and vehicles are pushing the grass down: a small map of the ground
## round the camera, half a metre a texel, that the grass and bush shaders bend
## away from and flatten under (Grass.GRASS_SHADER). A man wading through a
## field parts it round his legs and leaves a lane of bent stems behind him
## that stands up again over some seconds; a vehicle presses it flat where it
## stands and leaves a wider swathe. From the command height that parting is
## what lets a man's body read against the meadow, as it does from a hill.
##
## Only the view draws it, and only from what the local player is shown (a
## soldier or vehicle node's `visible`, set from fog of war and concealment),
## so it can't give away a man the player can't see: when one is lost from view
## the grass where he was stands straight up again at once.
##
## The map is painted on the main thread with the Image's own blits (C++): a
## soft brush per unit, and a decay that fades it back towards standing, a row
## of tiles a frame and only the tiles that have been pressed. Its luminance is
## how hard the grass is pushed down, 0..1; the shader works out which way from
## the slope of it.

const RES := 0.5  # metres a texel
const SIZE := 256  # texels across: 128 m, the near ground under the command camera
const SNAP := 32  # the window moves in steps of this many texels (16 m), keeping its paint
const AHEAD := 30.0  # how far ahead of the camera, along its flat facing, the window is centred
const RECOVER := 6.0  # seconds for pressed grass to come a good way back up (the decay's time constant)
const SETTLED := RECOVER * 6.0  # seconds after its last press a band has all stood up again
const TILE := 32  # texels a side of the decay's tiles (16 m)
const TILES := SIZE / TILE  # across
const STEPS := TILES * 2  # the decay's frame cycle: half a row of tiles a frame
const RESTAMP := 0.25  # seconds a still unit's patch is renewed after (a moving one each 0.3 m)
const SCAN := 4  # updates to look over every man once (a quarter of them an update)
const SUB := 2  # sub-texel brush offsets per axis (a walking man's lane, not a row of blots)
## Two bytes a texel, the push and the alpha the Image's blends need: half
## what RGBA would send to the graphics card each upload.
const FORMAT := Image.FORMAT_LA8
## Camera heights above the ground (m) it starts below and stands down above.
## Higher up a man's parting is a pixel or two that nobody sees, and the
## command camera sits higher than this, so there it costs nothing.
const NEAR := 30.0
const FAR := 36.0

var image: Image
var texture: ImageTexture
## World xz of the window's corner (texel 0, 0): a multiple of SNAP * RES.
var origin := Vector2(INF, INF)
## Frame cost of the last update, microseconds (FL_DEBUG_TRAMPLE=1 prints it).
var cost_us := 0
var _brushes := {}  # (radius, sub-texel offset, strength) packed in an int -> Image
var _step := 0  # the half row of tiles to decay next
var _step_age := PackedFloat32Array()  # seconds since each half row of tiles last decayed
var _tile_quiet := PackedFloat32Array()  # seconds since each tile was last pressed (INF: settled and clean)
var _veil := Image.create(TILE, TILE, false, FORMAT)  # (the decay's wash over a tile)
var _dirty := false
var _frame := 0
var _clock := 0.0
var _scan := 0  # the next man to look at
var _last := {}  # unit -> [Vector3 where it last pressed, _clock then, radius, length, yaw]
var _vehicles := {}  # this frame's pressing vehicles
var _on := false  # near enough the ground to run (update's `near`)
var _odd := false  # (a frame it waits out)
var _held := 0.0  # (the time it waited)


func _init() -> void:
	image = Image.create(SIZE, SIZE, false, FORMAT)
	image.fill(Color(0, 0, 0, 1))
	texture = ImageTexture.create_from_image(image)
	_step_age.resize(STEPS)
	_tile_quiet.resize(TILES * TILES)
	_tile_quiet.fill(INF)


## The window's corner and the reciprocal of its size, for the shaders.
## (Off, so the shaders skip it, while nothing is pressed.)
func rect() -> Vector4:
	return Vector4(origin.x, origin.y, 1.0 / (SIZE * RES), 1.0 if origin.x != INF and pressing() else 0.0)


## Whether any of the map is pushed down (or still standing back up).
func pressing() -> bool:
	for i in TILES * TILES:
		if _tile_quiet[i] < INF:
			return true
	return false


## Everything stands straight again, and the map waits, costing nothing, till
## the camera comes back down.
func stand_down() -> void:
	image.fill(Color(0, 0, 0, 1))
	_tile_quiet.fill(INF)
	_last.clear()
	_dirty = true
	upload()


## Centres the window on a point of the ground (snapped, so the map can be
## shifted in whole texels and the paint already on it kept).
func centre_on(p: Vector2) -> void:
	var step := SNAP * RES
	var want := Vector2(floorf(p.x / step) * step, floorf(p.y / step) * step) - Vector2.ONE * (SIZE * RES * 0.5)
	if want == origin:
		return
	if origin.x == INF:
		origin = want
		return
	var shift := Vector2i(roundi((want.x - origin.x) / RES), roundi((want.y - origin.y) / RES))
	var moved := Image.create(SIZE, SIZE, false, FORMAT)
	moved.fill(Color(0, 0, 0, 1))
	if absi(shift.x) < SIZE and absi(shift.y) < SIZE:
		var src := Rect2i(maxi(0, shift.x), maxi(0, shift.y), SIZE - absi(shift.x), SIZE - absi(shift.y))
		moved.blit_rect(image, src, Vector2i(maxi(0, -shift.x), maxi(0, -shift.y)))
	image = moved
	origin = want
	# (the tiles' bookkeeping doesn't move with it: those pressed lately all
	# decay till they settle again, wherever the paint has gone)
	var lately := INF
	for i in TILES * TILES:
		lately = minf(lately, _tile_quiet[i])
	if lately < INF:
		_tile_quiet.fill(lately)
	_dirty = true


## Presses the grass down round `p`: a disc `radius` across, drawn out along
## `yaw` to `length` (a prone man, a hull), as hard as `strength`.
func press(p: Vector3, radius: float, strength: float, length := 0.0, yaw := 0.0) -> void:
	_stamp(p, radius, length, yaw, strength)


## The grass where a man was stands up again (he's been lost from view).
func release(p: Vector3, radius: float, length := 0.0, yaw := 0.0) -> void:
	_stamp(p, radius + RES, length, yaw, 0.0)


## How hard the grass at `p` is pushed down, 0..1 (as the shader reads it, to
## the nearest texel).
func value_at(p: Vector3) -> float:
	var x := floori((p.x - origin.x) / RES)
	var z := floori((p.z - origin.y) / RES)
	if origin.x == INF or x < 0 or z < 0 or x >= SIZE or z >= SIZE:
		return 0.0
	return image.get_pixel(x, z).r


## Fades half a row of tiles of the map back towards standing grass, each once
## every STEPS frames by the time it's been since: only the tiles pressed since
## they last settled, and wiped clean once they have.
func recover(dt: float) -> void:
	for i in STEPS:
		_step_age[i] += dt
	for i in TILES * TILES:
		_tile_quiet[i] += dt
	var step := _step
	_step = (_step + 1) % STEPS
	var fade := 1.0 - exp(-_step_age[step] / RECOVER)
	_step_age[step] = 0.0
	if fade > 0.002:
		_veil.fill(Color(0, 0, 0, fade))
	var row := step >> 1
	var half := (step & 1) * (TILES >> 1)
	for col in range(half, half + (TILES >> 1)):
		var quiet := _tile_quiet[row * TILES + col]
		if quiet == INF:
			continue
		var at := Vector2i(col * TILE, row * TILE)
		if quiet > SETTLED:
			# (all stood up: wiped clean, and left alone till it's pressed again)
			image.fill_rect(Rect2i(at, Vector2i(TILE, TILE)), Color(0, 0, 0, 1))
			_tile_quiet[row * TILES + col] = INF
		elif fade > 0.002:
			image.blend_rect(_veil, Rect2i(0, 0, TILE, TILE), at)
		_dirty = true


## Sends the map to the shaders, if it's changed (update runs every other
## frame: a frame's lag in the grass's bending isn't seen).
func upload() -> void:
	_frame += 1
	if _dirty:
		_dirty = false
		texture.update(image)


## Where on the ground the window should be centred for this camera: a
## little ahead of it, under what it's looking at.
static func centre_for(camera: Camera3D) -> Vector2:
	var forward := -camera.global_basis.z
	var flat := Vector2(forward.x, forward.z)
	var at := Vector2(camera.global_position.x, camera.global_position.z)
	if flat.length() > 0.01:
		at += flat.normalized() * AHEAD
	return at


## The brush's radius and the length of the row of them that cover a hull
## `size` across and long (Vehicle._hull_size): the brushes soften at their
## edge, so the row runs on nearly to the hull's ends.
static func footprint(size: Vector3) -> Vector2:
	return Vector2(size.x * 0.5, maxf(0.0, size.z - size.x * 0.6))


## Every other frame, while the camera is `near` the ground: the window
## follows it (`at`, centre_for), the grass recovers, and the units the local
## player is shown on the ground near it push it down: every vehicle, and a
## quarter of the men (a man moves a few centimetres a frame; the brush he
## presses is well over a metre across).
func update(world, at: Vector2, dt: float, near := true) -> void:
	if not near:
		if _on:
			_on = false
			stand_down()
		return
	_on = true
	# (every other frame, with both frames' time: the grass moves slowly)
	_held += dt
	_odd = not _odd
	if _odd:
		return
	dt = _held
	_held = 0.0
	var started := Time.get_ticks_usec()
	_clock += dt
	centre_on(at)
	recover(dt)
	var t_recover := Time.get_ticks_usec()
	var men: Array = world.soldiers
	var count := men.size()
	for k in ceili(float(count) / SCAN):
		if _scan >= count:
			_scan = 0
		_soldier(men[_scan])
		_scan += 1
	_vehicles.clear()
	for v: Vehicle in world.vehicles:
		_vehicle(v)
	# (vehicles gone from view or from the ground; and once in a while, the
	# men and vehicles that have left the world altogether)
	for unit in _last.keys():
		if is_instance_valid(unit) and unit is Vehicle and not _vehicles.has(unit):
			_lost(unit)
	if _frame % 120 == 0:
		for unit in _last.keys():
			if not is_instance_valid(unit) or unit.gone:
				_last.erase(unit)
	var t_units := Time.get_ticks_usec()
	upload()
	cost_us = Time.get_ticks_usec() - started
	if OS.get_environment("FL_DEBUG_TRAMPLE") == "1" and _frame % 60 == 0:
		print("TRAMPLE %d us: recover %d, units %d, upload %d (%d pressing)" % [cost_us, t_recover - started, t_units - t_recover, Time.get_ticks_usec() - t_units, _last.size()])


func _soldier(s: Soldier) -> void:
	var p := s.position
	if s.gone or not _inside(p, 1.0):
		_last.erase(s)  # (gone, or off the map: it'll stand up on its own)
		return
	# (riding in a vehicle, under a canopy or up on a gun's mount, he isn't in the grass)
	if not s.visible or s.riding != null or s.act == Soldier.Act.CHUTE or s.mounted != null:
		_lost(s)
		return
	# A man stood up parts it round his legs; lying down he flattens a man's
	# length of it.
	var lying := s.posture == Soldier.Post.PRONE or s.life == Soldier.Life.DEAD or s.life == Soldier.Life.DOWNED
	_unit(s, p, 0.85 if lying else 0.8, 1.2 if lying else 0.0, s.rotation.y, 0.95 if lying else 0.85)


func _vehicle(v: Vehicle) -> void:
	if v.gone or not v.visible or v.is_boat() or v.is_air():
		return
	var p := v.position
	if not _inside(p, 8.0):
		return
	var size: Vector3 = v.vdef.get("size", Vector3(2.3, 2.6, 6.0))
	if v.is_heli():
		size = Vector3(2.4, size.y, 4.0)  # (landed: its skids or wheels, not its rotor's sweep)
	_vehicles[v] = true
	# The hull's own footprint, its tracks or wheels pressing the grass flat
	var foot := footprint(size)
	_unit(v, p, foot.x, foot.y, v.rotation.y, 1.0)


func _inside(p: Vector3, margin: float) -> bool:
	return p.x > origin.x - margin and p.z > origin.y - margin and p.x < origin.x + SIZE * RES + margin and p.z < origin.y + SIZE * RES + margin


## A unit the player's lost sight of: the grass where it was stands up at
## once, so a flattened patch never marks where a hidden man lies.
func _lost(unit) -> void:
	var was: Array = _last.get(unit, [])
	if was.is_empty():
		return
	_last.erase(unit)
	if is_instance_valid(unit) and not unit.gone:
		release(was[0], was[2], was[3], was[4])


func _unit(unit, p: Vector3, radius: float, length: float, yaw: float, strength: float) -> void:
	var was = _last.get(unit)
	if was != null:
		var from: Vector3 = was[0]
		var dx := p.x - from.x
		var dz := p.z - from.z
		if dx * dx + dz * dz < 0.09 and _clock - float(was[1]) < RESTAMP and absf(angle_difference(yaw, was[4])) < 0.3:
			return
	press(p, radius, strength, length, yaw)
	_last[unit] = [p, _clock, radius, length, yaw]


## A brush laid down at `p` (a row of them along `yaw`, `length` long: a disc
## a metre or so apart), pressing to `strength`, or at 0 lifting it again.
func _stamp(p: Vector3, radius: float, length: float, yaw: float, strength: float) -> void:
	if origin.x == INF:
		return
	var discs := maxi(1, ceili(length / maxf(0.5, radius)) + 1)
	var along := Vector2(sin(yaw), cos(yaw))  # (the facing's axis: Defs.dir_of)
	for i in discs:
		var t := 0.0 if discs == 1 else (float(i) / float(discs - 1) - 0.5) * length
		var q := Vector2(p.x, p.z) + along * t
		var fx := (q.x - origin.x) / RES
		var fz := (q.y - origin.y) / RES
		var sx := clampi(floori((fx - floorf(fx)) * SUB), 0, SUB - 1)
		var sz := clampi(floori((fz - floorf(fz)) * SUB), 0, SUB - 1)
		var brush := _brush(radius, sx * SUB + sz, strength)
		var w := brush.get_width()
		var dst := Vector2i(floori(fx) - (w >> 1), floori(fz) - (w >> 1))
		if dst.x <= -w or dst.y <= -w or dst.x >= SIZE or dst.y >= SIZE:
			continue
		image.blend_rect(brush, Rect2i(0, 0, w, w), dst)
		if strength > 0.0:
			# (the tiles it's pressed: they decay till they settle)
			for tz in range(clampi(dst.y, 0, SIZE - 1) / TILE, clampi(dst.y + w - 1, 0, SIZE - 1) / TILE + 1):
				for tx in range(clampi(dst.x, 0, SIZE - 1) / TILE, clampi(dst.x + w - 1, 0, SIZE - 1) / TILE + 1):
					_tile_quiet[tz * TILES + tx] = 0.0
	_dirty = true


## A soft round brush: full in the middle, falling off to nothing at `radius`
## plus a texel, offset by a fraction of a texel (`sub`) so a moving unit's
## lane is smooth. White at `strength` presses it down; black (strength 0)
## lets it stand.
func _brush(radius: float, sub: int, strength: float) -> Image:
	var key := (roundi(radius * 4.0) << 8) | (sub << 5) | roundi(strength * 20.0)
	var hit: Image = _brushes.get(key)
	if hit:
		return hit
	var r := radius / RES
	var w := ceili(r + 1.0) * 2 + 1
	var brush := Image.create(w, w, false, FORMAT)
	var mid := Vector2(w >> 1, w >> 1) + (Vector2(sub / SUB, sub % SUB) + Vector2.ONE * 0.5) / SUB
	var v := 1.0 if strength > 0.0 else 0.0
	for z in w:
		for x in w:
			var d := (Vector2(x, z) + Vector2.ONE * 0.5).distance_to(mid) / (r + 0.5)
			var a := 1.0 - smoothstep(0.55, 1.0, d)
			brush.set_pixel(x, z, Color(v, v, v, a * (strength if strength > 0.0 else 1.0)))
	_brushes[key] = brush
	return brush
