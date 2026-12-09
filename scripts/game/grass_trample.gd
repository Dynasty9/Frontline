class_name GrassTrample
extends RefCounted
## Where men and vehicles are pushing the grass down: a small map of the ground
## round the camera, half a metre a texel, that the grass and bush shaders bend
## away from and flatten under (Grass.GRASS_SHADER). A man wading through a
## field parts it round his legs and leaves a lane of bent stems behind him
## that stands up again over some seconds; a vehicle presses it flat where it
## stands and leaves a wider swathe.
##
## Only the view draws it, and only from what the local player is shown (a
## soldier or vehicle node's `visible`, set from fog of war and concealment),
## so it can't give away a man the player can't see: when one is lost from view
## the grass where he was stands straight up again at once.
##
## It's made to cost next to nothing. It runs only with the camera low over the
## ground (higher up a parted stem is under a pixel), every EVERY frames. Each
## texel holds how hard it was pressed (alpha) and when (luminance: the time,
## wrapping every PERIOD seconds), so the grass standing back up is worked out
## by the shaders from the time, not repainted here: the map changes only
## where a unit moves, with the Image's own blits (C++), and is sent to the
## graphics card only then.

const RES := 0.5  # metres a texel
const SIZE := 128  # texels across: 64 m, the ground a camera this low looks at
const SNAP := 16  # the window moves in steps of this many texels (8 m), keeping its paint
const AHEAD := 20.0  # how far ahead of the camera, along its flat facing, the window is centred
const RECOVER := 6.0  # seconds for pressed grass to come a good way back up (the time constant)
## The time stamps wrap every PERIOD seconds (a byte: a quarter second a step),
## so a tile is wiped once it has stood up again, well before its stamps wrap.
const PERIOD := 64.0
const SETTLED := RECOVER * 5.0  # seconds after its last press a tile has all stood up again (and is wiped)
const LOST_AGE := 24.0  # how old a lost man's patch is made: stood up, and wiped before it wraps
const TILE := 32  # texels a side of the bookkeeping's tiles (16 m)
const TILES := SIZE / TILE  # across
const RESTAMP := 0.5  # seconds a still unit's patch is renewed after (a moving one each 0.3 m)
const SCAN := 4  # updates to look over every man once (a quarter of them an update: each a quarter second)
const EVERY := 4  # frames an update: a walking man moves a fifth of a metre in that time
const SUB := 2  # sub-texel brush offsets per axis (a walking man's lane, not a row of blots)
## Two bytes a texel: when (luminance) and how hard (alpha, which the Image's
## blends add up as coverage).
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
var on := true  # shown (the GPU bench's probe turns it off to price it)
var _brushes := {}  # (radius, sub-texel offset, strength) packed in an int -> Image, white
var _painted := {}  # the same with a time stamp painted in (key | stamp << 20)
var _tile_quiet := PackedFloat32Array()  # seconds since each tile was last pressed (INF: settled and clean)
var _dirty := false
var _frame := 0
var _clock := 0.0
var _scan := 0  # the next man to look at
var _last := {}  # unit -> [Vector3 where it last pressed, _clock then, radius, length, yaw]
var _vehicles := {}  # this update's pressing vehicles
var _on := false  # near enough the ground to run (update's `near`)
var _wait := 0  # (frames it has waited out)
var _held := 0.0  # (the time it waited)


func _init() -> void:
	image = Image.create(SIZE, SIZE, false, FORMAT)
	image.fill(Color(0, 0, 0, 0))
	texture = ImageTexture.create_from_image(image)
	_tile_quiet.resize(TILES * TILES)
	_tile_quiet.fill(INF)


## The window's corner, the reciprocal of its size, and the time now (1 plus
## the stamps' phase), for the shaders: 0 in the last while nothing is pressed,
## so they skip it.
func rect() -> Vector4:
	var now := 1.0 + fposmod((_clock + _held) / PERIOD, 1.0)
	return Vector4(origin.x, origin.y, 1.0 / (SIZE * RES), now if on and origin.x != INF and pressing() else 0.0)


## Whether any of the map is pushed down (or still standing back up).
func pressing() -> bool:
	for i in TILES * TILES:
		if _tile_quiet[i] < INF:
			return true
	return false


## Everything stands straight again, and the map waits, costing nothing, till
## the camera comes back down.
func stand_down() -> void:
	image.fill(Color(0, 0, 0, 0))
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
	if absi(shift.x) < SIZE and absi(shift.y) < SIZE:
		var src := Rect2i(maxi(0, shift.x), maxi(0, shift.y), SIZE - absi(shift.x), SIZE - absi(shift.y))
		moved.blit_rect(image, src, Vector2i(maxi(0, -shift.x), maxi(0, -shift.y)))
	image = moved
	origin = want
	# (the tiles' bookkeeping doesn't move with it: those pressed lately are
	# all kept till they settle, wherever the paint has gone)
	var lately := INF
	for i in TILES * TILES:
		lately = minf(lately, _tile_quiet[i])
	if lately < INF:
		_tile_quiet.fill(lately)
	_dirty = true


## Presses the grass down round `p`: a disc `radius` across, drawn out along
## `yaw` to `length` (a prone man, a hull), as hard as `strength`.
func press(p: Vector3, radius: float, strength: float, length := 0.0, yaw := 0.0) -> void:
	_stamp(p, radius, length, yaw, strength, 0.0)


## The grass where a man was stands up again (he's been lost from view): his
## patch is stamped as pressed long ago.
func release(p: Vector3, radius: float, length := 0.0, yaw := 0.0) -> void:
	_stamp(p, radius + RES, length, yaw, 1.0, LOST_AGE)


## How hard the grass at `p` is pushed down now, 0..1, as the shaders work it
## out (at the nearest texel).
func value_at(p: Vector3) -> float:
	var x := floori((p.x - origin.x) / RES)
	var z := floori((p.z - origin.y) / RES)
	if origin.x == INF or x < 0 or z < 0 or x >= SIZE or z >= SIZE:
		return 0.0
	var c := image.get_pixel(x, z)
	var age := fposmod((_clock + _held) / PERIOD - c.r, 1.0) * PERIOD
	return c.a * exp(-age / RECOVER)


## Time passes: the tiles that have all stood up again are wiped clean (before
## their stamps could wrap round and press them again) and left alone.
func recover(dt: float) -> void:
	_clock += dt
	for i in TILES * TILES:
		var quiet := _tile_quiet[i] + dt
		if quiet > SETTLED and quiet < INF:
			image.fill_rect(Rect2i((i % TILES) * TILE, (i / TILES) * TILE, TILE, TILE), Color(0, 0, 0, 0))
			quiet = INF
			_dirty = true
		_tile_quiet[i] = quiet


## Sends the map to the shaders, if it's changed.
func upload() -> void:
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


## Every EVERY frames, while the camera is `near` the ground: the window
## follows it (`at`, centre_for), and the units the local player is shown on
## the ground near it push it down: every vehicle, and a quarter of the men (a walking
## man moves under half a metre between his turns; the brush he presses is well
## over a metre across). Up high it does nothing at all.
func update(world: Variant, at: Vector2, dt: float, near := true) -> void:
	if not near:
		if _on:
			_on = false
			stand_down()
		return
	_on = true
	_held += dt
	_wait += 1
	if _wait < EVERY:
		return
	_wait = 0
	dt = _held
	_held = 0.0
	var started := Time.get_ticks_usec()
	_frame += 1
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
	for unit: Variant in _last.keys():
		if is_instance_valid(unit) and unit is Vehicle and not _vehicles.has(unit):
			_lost(unit)
	if _frame % 30 == 0:
		for unit: Variant in _last.keys():
			if not is_instance_valid(unit) or unit.gone:
				_last.erase(unit)
	var t_units := Time.get_ticks_usec()
	upload()
	cost_us = Time.get_ticks_usec() - started
	if OS.get_environment("FL_DEBUG_TRAMPLE") == "1" and _frame % 15 == 0:
		print("TRAMPLE %d us an update (every %d frames): recover %d, units %d, upload %d (%d pressing)" % [cost_us, EVERY, t_recover - started, t_units - t_recover, Time.get_ticks_usec() - t_units, _last.size()])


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
func _lost(unit: Variant) -> void:
	var was: Array = _last.get(unit, [])
	if was.is_empty():
		return
	_last.erase(unit)
	if is_instance_valid(unit) and not unit.gone:
		release(was[0], was[2], was[3], was[4])


func _unit(unit: Variant, p: Vector3, radius: float, length: float, yaw: float, strength: float) -> void:
	var was: Variant = _last.get(unit)
	if was != null:
		var from: Vector3 = was[0]
		var dx := p.x - from.x
		var dz := p.z - from.z
		if dx * dx + dz * dz < 0.09 and _clock - float(was[1]) < RESTAMP and absf(angle_difference(yaw, was[4])) < 0.3:
			return
	press(p, radius, strength, length, yaw)
	_last[unit] = [p, _clock, radius, length, yaw]


## A brush laid down at `p` (a row of them along `yaw`, `length` long: a disc
## a metre or so apart), pressing to `strength`, stamped `age` seconds ago.
func _stamp(p: Vector3, radius: float, length: float, yaw: float, strength: float, age: float) -> void:
	if origin.x == INF:
		return
	var code := posmod(roundi((_clock + _held - age) / PERIOD * 255.0), 255)
	var discs := maxi(1, ceili(length / maxf(0.5, radius)) + 1)
	var along := Vector2(sin(yaw), cos(yaw))  # (the facing's axis: Defs.dir_of)
	for i in discs:
		var t := 0.0 if discs == 1 else (float(i) / float(discs - 1) - 0.5) * length
		var q := Vector2(p.x, p.z) + along * t
		var fx := (q.x - origin.x) / RES
		var fz := (q.y - origin.y) / RES
		var sx := clampi(floori((fx - floorf(fx)) * SUB), 0, SUB - 1)
		var sz := clampi(floori((fz - floorf(fz)) * SUB), 0, SUB - 1)
		var brush := _brush(radius, sx * SUB + sz, strength, code)
		var w := brush.get_width()
		var dst := Vector2i(floori(fx) - (w >> 1), floori(fz) - (w >> 1))
		if dst.x <= -w or dst.y <= -w or dst.x >= SIZE or dst.y >= SIZE:
			continue
		image.blend_rect(brush, Rect2i(0, 0, w, w), dst)
		# (the tiles it's touched: kept till they settle, then wiped)
		for tz in range(clampi(dst.y, 0, SIZE - 1) / TILE, clampi(dst.y + w - 1, 0, SIZE - 1) / TILE + 1):
			for tx in range(clampi(dst.x, 0, SIZE - 1) / TILE, clampi(dst.x + w - 1, 0, SIZE - 1) / TILE + 1):
				_tile_quiet[tz * TILES + tx] = 0.0
	_dirty = true


## A soft round brush: full in the middle, falling off to nothing at `radius`
## plus a texel, offset by a fraction of a texel (`sub`) so a moving unit's
## lane is smooth; its alpha `strength` and its luminance the time stamp
## `code` (0..254: the few in use are painted anew each quarter second).
func _brush(radius: float, sub: int, strength: float, code: int) -> Image:
	if _painted.size() > 48:
		_painted.clear()
	var key := (roundi(radius * 4.0) << 8) | (sub << 5) | roundi(strength * 20.0)
	var hit: Image = _painted.get(key | (code << 20))
	if hit:
		return hit
	var white: Image = _brushes.get(key)
	if not white:
		var r := radius / RES
		var w := ceili(r + 1.0) * 2 + 1
		white = Image.create(w, w, false, FORMAT)
		var mid := Vector2(w >> 1, w >> 1) + (Vector2(sub / SUB, sub % SUB) + Vector2.ONE * 0.5) / SUB
		for z in w:
			for x in w:
				var d := (Vector2(x, z) + Vector2.ONE * 0.5).distance_to(mid) / (r + 0.5)
				white.set_pixel(x, z, Color(1, 1, 1, (1.0 - smoothstep(0.55, 1.0, d)) * strength))
		_brushes[key] = white
	hit = Image.new()
	hit.copy_from(white)
	hit.adjust_bcs(code / 255.0, 1.0, 1.0)  # (scales the luminance, leaves the alpha)
	_painted[key | (code << 20)] = hit
	return hit
