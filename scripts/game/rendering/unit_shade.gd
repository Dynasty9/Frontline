class_name UnitShade
extends Node
## The soft shade on the ground round a man's boots and under a vehicle's
## hull: the sky's light shut out where something stands close over the
## ground (ambient occlusion, which the sun's shadow map is far too coarse to
## give and the contact shadows don't: they take only the sun's light). From
## the command camera, fifty metres up, it is what stands a man on the field
## rather than on a photograph of it: the eye finds the dark under him before
## the figure, as it does in an aerial photograph.
##
## The ground draws it itself, so nothing can cover it or flicker against it
## (a dark disc laid at a man's feet was covered by the ground's own relief a
## few centimetres up, and drew differently on each renderer). Each frame the
## men and vehicles the view shows near the camera go to the shaders that
## draw the ground (Atmosphere.GROUND_SHADER), the roads (ROAD_SHADER) and the
## town's paving (Mats' surface shader, on its street materials only) as
## uniform arrays: no texture, as the browser's renderer has none spare for
## the ground (ShaderBudget). Each is a capsule: a round one for a man (drawn
## out along him when he lies down), a long one for a vehicle's hull. They are
## sorted into a grid of cells round where the camera looks, so a pixel of
## ground tests only the few that stand in its own cell.
##
## Only what this view draws (Soldier/Vehicle._view_process decide that from
## the fog of war), so a hidden man's shade never gives him away. Looks only:
## nothing here reaches the simulation.

## Cells along each side of the grid, and how wide each is (m). The shaders
## know GRID (UnitShade.GLSL); the grid stands round where the camera looks,
## AHEAD beyond it (_looking_at).
const GRID := 16
const CELL := 16.0
const AHEAD := 20.0
## Capsules the shaders can take (counting each once per cell it reaches),
## and the most in any one cell (a pixel's worst case).
const MAX := 128
const PER_CELL := 24
## How dark the shade is at its darkest, at the command camera's distance
## (the shaders take some off close up, where a man's own shadow is plenty).
const STRENGTH := 0.8
## How often the list of men and vehicles near the camera is gathered again
## (s); their positions are read every frame.
const GATHER_EVERY := 0.25
## A man or vehicle this far above the ground (m) is on a floor, a roof, a
## bridge or in the air: the ground under him isn't where he stands.
const ABOVE := 1.2

## A man: the capsule's radius, how far past it the shade reaches (m) and how
## dark it is under him (0..1); lying down, he is a capsule HALF_PRONE either
## way along his body.
const MAN := Vector3(0.25, 0.8, 0.9)
const MAN_LOW := Vector3(0.32, 0.8, 0.9)
const HALF_PRONE := 0.6
## The grid, the most capsules and HALF_PRONE, as SoldierBody.shade_capsules
## takes them.
const SHAPE := Vector4(GRID, CELL, MAX, HALF_PRONE)
## A vehicle: past its hull, and how dark at the hull's edge.
const HULL_REACH := 1.1
const HULL_DARK := 0.9

## FL_DEBUG_UNIT_SHADE=0 turns it off (before/after renders), =N scales it.
static var debug_scale := float(OS.get_environment("FL_DEBUG_UNIT_SHADE")) if OS.has_environment("FL_DEBUG_UNIT_SHADE") else 1.0

var world: World
## Off, the shaders are told there is nothing (the GPU bench's probe).
var on := true
## Men and vehicles near the camera, nearest first: what each frame reads;
## and each one's hull (a vehicle's width, height, length; zero for a man).
var _near: Array = []
var _hull := PackedVector3Array()
## Each one's row (SoldierBody.slot) and instance as gathered (-1 and 0 for a
## vehicle), and where each run of men or of vehicles in _near ends (near
## men, near vehicles, the others' men, the others' vehicles): the men's
## capsules are worked out natively, a run at a time.
var _slots := PackedInt32Array()
var _ids := PackedInt64Array()
var _runs := PackedInt32Array([0, 0, 0, 0])
var _gather_t := 0.0
var _mats: Array[ShaderMaterial] = []
var _mats_t := 0.0
## Whether the grid reaches the town's paved streets: only then do the street
## materials need this frame's shade (each is a few more arrays to send).
var _streets := false
var _street_mats: Array[ShaderMaterial] = []
## The shaders' arrays: per cell its first capsule * 256 + how many (four
## cells a vec4), and per capsule where (x, z, half its length as a vector)
## and its size (radius, reach, darkness).
var _cells := PackedVector4Array()
var _at := PackedVector4Array()
var _size := PackedVector4Array()
var _was_empty := false
## What the materials were last sent: the grid, and whether the capsule arrays
## have changed since (_dirty) or the materials were gathered again and must
## have everything (_resend). Each array set hands the renderer a copy and
## marks the ground's material for it to bring up to date before the frame, so
## a frame that changes nothing sends nothing.
var _sent_grid := Vector4(INF, INF, INF, INF)
var _dirty := true
var _resend := true
## Scratch (sized once): every capsule found this frame, and the cells it reaches.
var _u_at := PackedVector4Array()
var _u_size := PackedVector4Array()
var _u_box := PackedInt32Array()
## Last frame's capsules, as _place_capsules left them, and how many the
## shaders held: a frame whose capsules are all as they were (men standing,
## the camera at rest) lays out the very same cells, so it keeps them. Swapped
## with the _u_ arrays rather than copied, so nothing is allocated.
var _last_at := PackedVector4Array()
var _last_size := PackedVector4Array()
var _last_box := PackedInt32Array()
var _last_n := -1
var _last_total := 0
## Per cell: how many capsules it holds (nought for every cell between frames,
## as _fill_cells leaves it), where its run starts, and what _cells holds for
## it (first * 256 + how many; nought for a cell nobody reaches).
var _count := PackedInt32Array()
var _fill := PackedInt32Array()
var _vals := PackedInt32Array()
## The cells some capsule reaches this frame, in the order first reached, and
## last frame's (their entries in _cells go back to nought): a battle has a few
## dozen men near the camera, reaching a few dozen of the 256 cells, so the
## layout walks those rather than the whole grid.
var _touched := PackedInt32Array()
var _was := PackedInt32Array()
var _n_was := 0
## How many capsules the shaders were given last frame (tests read it).
var shown := 0
## FL_DEBUG_UNIT_SHADE_COST=1: what it costs a frame, every 300 frames.
static var _debug_cost := OS.has_environment("FL_DEBUG_UNIT_SHADE_COST")
var _cost_us := 0
var _cost_n := 0


func _init() -> void:
	name = "UnitShade"
	# after the men and vehicles have moved and decided whether they're seen
	process_priority = 100
	_cells.resize(GRID * GRID / 4)
	_at.resize(MAX)
	_size.resize(MAX)
	_u_at.resize(MAX)
	_u_size.resize(MAX)
	_u_box.resize(MAX * 4)
	_last_at.resize(MAX)
	_last_size.resize(MAX)
	_last_box.resize(MAX * 4)
	_count.resize(GRID * GRID)
	_fill.resize(GRID * GRID)
	_vals.resize(GRID * GRID)
	_touched.resize(GRID * GRID)
	_was.resize(GRID * GRID)


## The materials that draw shade: the ground's, the roads', and (while the
## grid reaches the town) the street materials of Mats' surface shader with
## every copy made of them, gathered again now and then as the town's chunks
## are built.
func _materials(streets: bool) -> void:
	_mats.clear()
	_resend = true
	if world.atmo:
		for m: Variant in [world.atmo.ground_mat, world.atmo.road_mat]:
			if m:
				_mats.append(m)
	if not streets:
		# (leaving the town: its paving keeps no shade behind)
		for m in _street_mats:
			m.set_shader_parameter(&"unit_shade_grid", Vector4.ZERO)
		_street_mats.clear()
		return
	_street_mats = Mats.street_mats()
	for m in _street_mats:
		_mats.append(m)
		m.set_shader_parameter(&"unit_shade_on", true)


func _process(dt: float) -> void:
	if world == null or not world.has_view or world.cam == null:
		return
	var t0 := Time.get_ticks_usec()
	_view_tick(dt)
	world.vp("unit_shade", t0)
	if _debug_cost:
		_cost_us += Time.get_ticks_usec() - t0
		_cost_n += 1
		if _cost_n == 300:
			print("UNIT_SHADE %.1f us a frame, %d capsules" % [_cost_us / 300.0, shown])
			_cost_us = 0
			_cost_n = 0



func _view_tick(dt: float) -> void:
	var camera := get_viewport().get_camera_3d()
	if camera == null:
		return
	var centre := _looking_at(camera)
	var half := GRID * CELL * 0.5
	var origin := Vector2(centre.x - half, centre.z - half)
	var streets := world.town_rect.has_area() and world.town_rect.grow(8.0).intersects(Rect2(origin, Vector2(GRID * CELL, GRID * CELL)))
	_mats_t -= dt
	if _mats_t <= 0.0 or streets != _streets:
		_mats_t = 3.0
		_streets = streets
		_materials(streets)
	_gather_t -= dt
	if _gather_t <= 0.0:
		_gather_t = GATHER_EVERY
		_gather(origin, camera.global_position)
	var n := _capsules(origin) if on else 0
	shown = n
	if n == 0 and _was_empty:
		return
	_was_empty = n == 0
	var grid := Vector4(origin.x, origin.y, 1.0 / CELL, STRENGTH * debug_scale if n > 0 else 0.0)
	var send_grid := _resend or grid != _sent_grid
	var send_arrays := n > 0 and (_resend or _dirty)
	if not send_grid and not send_arrays:
		return
	for m in _mats:
		if send_grid:
			m.set_shader_parameter(&"unit_shade_grid", grid)
		if send_arrays:
			m.set_shader_parameter(&"unit_shade_cells", _cells)
			m.set_shader_parameter(&"unit_shade_at", _at)
			m.set_shader_parameter(&"unit_shade_size", _size)
	_sent_grid = grid
	if send_arrays:
		_dirty = false
	# (with nothing to show only the grid goes, its darkness nought: the
	# arrays wait for the next frame that has someone in them)
	if n > 0:
		_resend = false


## Where the camera looks on the ground, and AHEAD beyond it (the far half
## of the picture holds more of the field than the near half). The camera's
## own ray, as the battle's director and photo mode move it as they like.
func _looking_at(camera: Camera3D) -> Vector3:
	var eye := camera.global_position
	var fwd := -camera.global_basis.z
	var flat := Vector3(fwd.x, 0.0, fwd.z)
	flat = flat.normalized() if flat.length_squared() > 0.0001 else Vector3.ZERO
	var height := eye.y - world.ground_y(eye)
	var reach := 120.0
	if fwd.y < -0.05:
		reach = minf(height / -fwd.y, 300.0)
	var at := eye + fwd * reach
	return Vector3(at.x, 0.0, at.z) + flat * AHEAD


## The men and vehicles that could stand in the grid, those within NEAR of
## the camera first (so when there are more than the shaders hold, it's the
## far ones that go without: a sort by distance cost more than all the rest).
const NEAR := 110.0


func _gather(origin: Vector2, eye: Vector3) -> void:
	_near.clear()
	_hull.clear()
	_slots.clear()
	_ids.clear()
	var lo := origin - Vector2(8.0, 8.0)
	var hi := origin + Vector2(GRID * CELL + 8.0, GRID * CELL + 8.0)
	var later: Array = []
	var later_hull := PackedVector3Array()
	var later_slots := PackedInt32Array()
	var later_ids := PackedInt64Array()
	var near2 := NEAR * NEAR
	var terrain := world.terrain
	for e: Variant in world.soldiers:
		if not is_instance_valid(e):
			continue
		var s: Soldier = e
		# where he stands first: most of an army is off the grid, and the rest
		# of the test is the same whichever part of it turns him away
		var p := s.position
		if p.x < lo.x or p.z < lo.y or p.x > hi.x or p.z > hi.y:
			continue
		if s.gone or s.life == Soldier.Life.DEAD or s.life == Soldier.Life.HIDDEN or s.riding != null:
			continue
		# (_ground, without the call: this is the walk over every man)
		if p.y - (terrain.deform_at(p) if terrain else 0.0) > ABOVE:
			continue
		if eye.distance_squared_to(p) < near2:
			_near.append(s)
			_hull.append(Vector3.ZERO)
			_slots.append(s.body.slot())
			_ids.append(s.get_instance_id())
		else:
			later.append(s)
			later_hull.append(Vector3.ZERO)
			later_slots.append(s.body.slot())
			later_ids.append(s.get_instance_id())
	_runs[0] = _near.size()
	var later_men := later.size()
	for e in world.vehicles:
		if not is_instance_valid(e):
			continue
		var v: Vehicle = e
		if v.gone or v.model == null or v.is_boat() or v.is_air():
			continue
		var p := v.position
		if p.x < lo.x or p.z < lo.y or p.x > hi.x or p.z > hi.y:
			continue
		if p.y - _ground(p) > ABOVE + 1.0:
			continue
		if eye.distance_squared_to(p) < near2:
			_near.append(v)
			_hull.append(v._hull_size())
			_slots.append(-1)
			_ids.append(0)
		else:
			later.append(v)
			later_hull.append(v._hull_size())
			later_slots.append(-1)
			later_ids.append(0)
	_runs[1] = _near.size()
	_runs[2] = _runs[1] + later_men
	_near.append_array(later)
	_hull.append_array(later_hull)
	_slots.append_array(later_slots)
	_ids.append_array(later_ids)
	_runs[3] = _near.size()


## The ground under p as the terrain has it, dug and cratered (World.ground_y
## less its trench floors and bridge decks: a man in a trench is still on the
## ground here, a man on a bridge above it).
func _ground(p: Vector3) -> float:
	return world.terrain.deform_at(p) if world.terrain else 0.0


## This frame's capsules, sorted into the grid's cells. Returns how many the
## shaders hold (a capsule in two cells counting twice).
func _capsules(origin: Vector2) -> int:
	var n := _place_capsules(origin)
	if n == _last_n and _u_at == _last_at and _u_size == _last_size and _u_box == _last_box:
		return _last_total
	var total := _lay_out_cells(n)
	_fill_cells(n)
	_dirty = true
	_last_n = n
	_last_total = total
	var at := _last_at
	_last_at = _u_at
	_u_at = at
	var size := _last_size
	_last_size = _u_size
	_u_size = size
	var box := _last_box
	_last_box = _u_box
	_u_box = box
	return total


## Each near man and vehicle's capsule and the box of cells it reaches
## (_u_at, _u_size, _u_box), up to MAX. Returns how many.
func _place_capsules(origin: Vector2) -> int:
	var n := 0
	var from := 0
	for r in 4:
		var to := _runs[r]
		if r % 2 == 0:
			n = _place_men(from, to, origin, n)
		else:
			n = _place_vehicles(from, to, origin, n)
		from = to
	return n


## The men _near[from..to]'s capsules, from the n-th: their rows hold all the
## script asked of each (SoldierBody.shade_capsules), in one call rather than
## a few trips into the engine a man. Returns how many there are now.
func _place_men(from: int, to: int, origin: Vector2, n: int) -> int:
	if from >= to or n >= MAX:
		return n
	var got: Array = SoldierBody.shade_capsules(_slots, _ids, from, to, origin, SHAPE, MAN, MAN_LOW, _u_at, _u_size, _u_box, n)
	_u_at = got[0]
	_u_size = got[1]
	_u_box = got[2]
	return got[3]


## The vehicles _near[from..to]'s capsules, from the n-th, each a long one
## along its hull. Returns how many there are now.
func _place_vehicles(from: int, to: int, origin: Vector2, n: int) -> int:
	# (as floats, not a Vector2: the same sums as before, not rounded to single)
	var far_x: float = origin.x + GRID * CELL
	var far_z: float = origin.y + GRID * CELL
	for k in range(from, to):
		if n >= MAX:
			break
		var o: Variant = _near[k]
		if not is_instance_valid(o):
			continue
		var e: Node3D = o
		if not e.visible:
			continue
		var p := e.position
		var hull := _hull[k]
		var yaw := e.rotation.y
		var r := hull.x * 0.5
		var half := Vector2(sin(yaw), cos(yaw)) * maxf(0.0, hull.z * 0.5 - r)
		var size := Vector3(r, HULL_REACH, HULL_DARK)
		# the cells its shade can reach, grown as far off as the shaders grow
		# it; one wholly off the grid is passed over before they're worked out
		var reach := half.length() + size.x + size.y * 1.8
		if p.x + reach < origin.x or p.z + reach < origin.y or p.x - reach > far_x or p.z - reach > far_z:
			continue
		var x0 := clampi(floori((p.x - reach - origin.x) / CELL), 0, GRID - 1)
		var x1 := clampi(floori((p.x + reach - origin.x) / CELL), 0, GRID - 1)
		var z0 := clampi(floori((p.z - reach - origin.y) / CELL), 0, GRID - 1)
		var z1 := clampi(floori((p.z + reach - origin.y) / CELL), 0, GRID - 1)
		_u_at[n] = Vector4(p.x, p.z, half.x, half.y)
		_u_size[n] = Vector4(size.x, size.y, size.z, 0.0)
		_u_box[n * 4] = x0
		_u_box[n * 4 + 1] = x1
		_u_box[n * 4 + 2] = z0
		_u_box[n * 4 + 3] = z1
		n += 1
	return n


## Each cell's room in the shaders' arrays (_count, _fill, _cells) for `n`
## capsules. Returns how many the shaders hold.
func _lay_out_cells(n: int) -> int:
	# count each cell's capsules, noting each cell the first time one reaches it
	var reached := 0
	var entries := 0
	for i in n:
		for z in range(_u_box[i * 4 + 2], _u_box[i * 4 + 3] + 1):
			for x in range(_u_box[i * 4], _u_box[i * 4 + 1] + 1):
				var c := z * GRID + x
				if _count[c] == 0:
					_touched[reached] = c
					reached += 1
				_count[c] += 1
				entries += 1
	# Each cell's capsules take one run of the arrays, and a pixel reads only its
	# own cell's, so the runs can lie in any order. Only when there are more than
	# the arrays hold does the order say which go without: then it is the cells'
	# own order, the first cells first, as it always was.
	var order := _touched
	if entries > MAX:
		order = _touched.slice(0, reached)
		order.sort()
	for j in _n_was:
		_vals[_was[j]] = 0
	var total := 0
	for j in reached:
		var c := order[j]
		var k := mini(mini(_count[c], PER_CELL), MAX - total)
		_count[c] = k
		_fill[c] = total
		_vals[c] = total * 256 + k
		total += k
	# the cells' entries that changed: last frame's cells (now nought) and this frame's
	for j in _n_was:
		_put_cells(_was[j] >> 2)
	for j in reached:
		_put_cells(_touched[j] >> 2)
	var was := _was
	_was = _touched
	_touched = was
	_n_was = reached
	return total


## The four cells' entries starting at cell q * 4 into the shaders' array.
func _put_cells(q: int) -> void:
	var c := q * 4
	_cells[q] = Vector4(_vals[c], _vals[c + 1], _vals[c + 2], _vals[c + 3])


## The `n` capsules into their cells' room in the shaders' arrays.
func _fill_cells(n: int) -> void:
	# _fill now walks forward as each cell is filled; _count is what's left of its room
	for i in n:
		for z in range(_u_box[i * 4 + 2], _u_box[i * 4 + 3] + 1):
			for x in range(_u_box[i * 4], _u_box[i * 4 + 1] + 1):
				var c := z * GRID + x
				if _count[c] <= 0:
					continue
				_at[_fill[c]] = _u_at[i]
				_size[_fill[c]] = _u_size[i]
				_fill[c] += 1
				_count[c] -= 1


## The shaders' side: the arrays, and how much of the sky's light the men and
## vehicles here take off the ground at p, seen from dist metres (0..1). The
## shade spreads a little and darkens further off, so a man still stands on
## the ground at the command camera's distance; close up it is faint, his own
## shadow and the contact shadows doing the rest. Locals start us_, as a
## uniform may not share a name with any local in the shaders it's pasted into.
const GLSL := """
uniform vec4 unit_shade_grid = vec4(0.0, 0.0, 0.0625, 0.0);  // the grid's corner (x, z), 1 / its cell size, how dark (0: none) (UnitShade)
uniform vec4 unit_shade_cells[64];  // per cell its first capsule * 256 + how many, four cells a vec4
uniform vec4 unit_shade_at[128];  // per capsule: x, z, half its length (a vector)
uniform vec4 unit_shade_size[128];  // per capsule: radius, reach past it, how dark
float unit_shade(vec3 us_p, float us_dist) {
	if (unit_shade_grid.w <= 0.0) { return 0.0; }
	vec2 us_c = (us_p.xz - unit_shade_grid.xy) * unit_shade_grid.z;
	if (min(us_c.x, us_c.y) < 0.0 || max(us_c.x, us_c.y) >= 16.0) { return 0.0; }
	int us_i = int(us_c.y) * 16 + int(us_c.x);
	vec4 us_q = unit_shade_cells[us_i >> 2];
	int us_k = us_i & 3;
	int us_v = int(us_k == 0 ? us_q.x : (us_k == 1 ? us_q.y : (us_k == 2 ? us_q.z : us_q.w)) + 0.5);
	int us_first = us_v >> 8;
	int us_n = us_v & 255;
	float us_grow = mix(1.0, 1.8, smoothstep(25.0, 90.0, us_dist));
	float us_lit = 1.0;
	for (int us_j = 0; us_j < us_n; us_j++) {
		vec4 us_a = unit_shade_at[us_first + us_j];
		vec4 us_s = unit_shade_size[us_first + us_j];
		vec2 us_d = us_p.xz - us_a.xy;
		float us_t = clamp(dot(us_d, us_a.zw) / max(dot(us_a.zw, us_a.zw), 0.0001), -1.0, 1.0);
		float us_r = length(us_d - us_a.zw * us_t) - us_s.x;
		float us_o = clamp(1.0 - us_r / (us_s.y * us_grow), 0.0, 1.0);
		us_lit *= 1.0 - us_o * us_o * us_s.z;
	}
	return (1.0 - us_lit) * unit_shade_grid.w * mix(0.5, 1.0, smoothstep(20.0, 70.0, us_dist)) * (1.0 - smoothstep(200.0, 260.0, us_dist));
}
"""
