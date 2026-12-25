class_name FastRopeView
extends RefCounted
## (view) How a troop helicopter's fast ropes look (FastRope works them; the
## count out, Vehicle.ropes, is replicated). Made the first time she rigs them.

const THICK := 0.065  # a 40 mm fast rope, drawn a little heavy so it reads from the air
const TAIL := 3.0  # spare rope lying on the ground at the foot, so it never lifts clear
const HANG := 18  # pieces the hanging rope is drawn in
const LIE := 16  # and the rope lying on the ground
## Eight-strand plaited rope: the strands cross in a diamond weave.
const SHADER := preload("res://scripts/shaders/fast_rope.gdshader")

var _v: Vehicle
var _lines: MultiMeshInstance3D
var _bars: Array[MeshInstance3D] = []
var _len := 0.0  # how much rope has run out of the door
var _run := 0.0  # how fast it's running out
var _drop := -1.0  # how far the cast-off ropes have fallen (-1: still made fast)
var _drop_v := 0.0
var _lie_t := 0.0  # how long they've lain where they fell
var _tops: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]  # where each was made fast when it was let go
var _vt := 0.0  # her own clock for the sway, so it runs as smooth as the picture
var _pts := PackedVector3Array()
var _pins := PackedVector3Array()


func _init(v: Vehicle) -> void:
	_v = v


## (view) The fast ropes. Each is kicked out of its door as a coil and runs out
## under its own weight until the tail is on the ground; then it hangs from
## the bar over the door, bowed and stirred by the downwash, pulled straight
## through the hands and boots of the men on it and loose below the lowest of
## them. Nobody hauls a fast rope back in: the crew chief pulls the pin, it
## falls where it hung and lies there.
func process(dt: float) -> void:
	if _v.ropes <= 0 and _len <= 0.0:
		return
	if _lines == null:
		_build()
	var out := _v.ropes > 0
	if out and _drop >= 0.0:
		# rigged again over the old ropes: start a fresh pair
		_drop = -1.0
		_len = 0.0
		_run = 0.0
	var full := 0.0
	for i in 2:
		if out:
			_tops[i] = _v.to_global(FastRope.top_local(_v._hull_size(), i))
		full = maxf(full, _tops[i].y - _v.world.ground_y(_tops[i]) + TAIL)
	if out:
		if _len <= 0.0:
			_lines.global_transform = Transform3D(Basis.IDENTITY, _v.global_position)
			_lines.scale = Vector3.ONE
		# the coil falls away from the door: slow for the first metre, then it runs
		_run = minf(_run + 14.0 * dt, 22.0)
		_len = minf(_len + _run * dt, full)
	elif _drop < 0.0:
		_drop = 0.0
		_drop_v = 0.0
		_lie_t = 0.0
		_len = maxf(_len, 0.01)
	else:
		_drop_v += 9.8 * dt
		_drop += _drop_v * dt
		if _drop > full:
			# down: it lies a while, then it's lost in the grass
			_lie_t += dt
			if _lie_t > 14.0:
				_len = 0.0
				_lines.visible = false
				return
	for bar in _bars:
		bar.visible = out
	_lines.visible = true
	var thick := THICK * clampf(14.0 - _lie_t, 0.0, 1.0)
	var org := _lines.global_position
	var mm := _lines.multimesh
	_vt += dt
	for i in 2:
		_shape(i, _vt)
		var at := i * (HANG + LIE)
		for k in HANG + LIE:
			var a := _pts[k]
			var span := _pts[k + 1] - a
			var l := span.length()
			if l < 0.004:
				mm.set_instance_transform(at + k, Transform3D(Basis.from_scale(Vector3.ZERO), a - org))
				continue
			var orient := Basis(Quaternion(Vector3.UP, span / l)).scaled_local(Vector3(thick, l + 0.012, thick))
			mm.set_instance_transform(at + k, Transform3D(orient, a + span * 0.5 - org))


func _build() -> void:
	var spans := MultiMesh.new()
	spans.transform_format = MultiMesh.TRANSFORM_3D
	spans.mesh = Res.cyl(0.5, 0.5, 1.0, 8)
	spans.instance_count = 2 * (HANG + LIE)
	var mat := ShaderMaterial.new()
	mat.shader = SHADER
	_lines = MultiMeshInstance3D.new()
	_lines.multimesh = spans
	_lines.material_override = mat
	# drawn in the world, not on her: a rope that's been let go stays where it
	# fell when she flies off
	_lines.top_level = true
	_v.add_child(_lines)
	_pts.resize(HANG + LIE + 1)
	# the bar each rope is made fast to, swung out over the door
	var steel := StandardMaterial3D.new()
	steel.albedo_color = Color(0.09, 0.1, 0.1)
	steel.roughness = 0.6
	steel.metallic = 0.5
	for i in 2:
		var tip := FastRope.top_local(_v._hull_size(), i)
		var root := Vector3(tip.x * 0.55, tip.y + 0.12, tip.z)
		var arm := tip - root
		var bar := MeshInstance3D.new()
		bar.mesh = Res.cyl(0.035, 0.035, 1.0, 6)
		bar.material_override = steel
		bar.transform = Transform3D(Basis(Quaternion(Vector3.UP, arm.normalized())).scaled_local(Vector3(1.0, arm.length() + 0.1, 1.0)), (root + tip) * 0.5)
		_v.add_child(bar)
		_bars.append(bar)


## (view) The line rope `i` takes, top to tail, into _pts: HANG
## pieces in the air and LIE on the ground.
func _shape(i: int, t: float) -> void:
	var top := _tops[i]
	var gy := _v.world.ground_y(top)
	var side := (_v.global_transform.basis.x * (1.0 if (i & 1) == 0 else -1.0)).slide(Vector3.UP).normalized()
	var fore := Vector3.UP.cross(side)
	var ph := float(i) * 2.4 + float(_v.eid) * 0.7
	var paid := _len
	if _drop >= 0.0:
		top.y = maxf(top.y - _drop, gy + 0.03)
	var hang := minf(paid, top.y - gy)  # rope in the air
	var lie := paid - hang  # rope on the ground
	var end := Vector3(top.x, top.y - hang, top.z)
	# What holds it: the bar, the hands and boots of each man on it (highest
	# first), and the ground under the tail.
	_pins.clear()
	_pins.append(top)
	if _drop < 0.0:
		var men: Array = _v.world.soldiers_near(Vector3(top.x, gy, top.z), 1.2)
		var last_y := top.y
		for pass_n in 2:
			var best: Soldier = null
			for s: Soldier in men:
				if s.act != Soldier.Act.ROPE or s.life != Soldier.Life.ALIVE or s.global_position.y + 1.5 >= last_y - 0.2:
					continue
				if best == null or s.global_position.y > best.global_position.y:
					best = s
			if best == null:
				break
			var f := best.global_transform.basis.z.slide(Vector3.UP).normalized() * -1.0
			var p := best.global_position
			if p.y + 1.5 < end.y:
				break
			_pins.append(p + f * 0.3 + Vector3.UP * 1.5)
			_pins.append(Vector3(p.x, maxf(p.y + 0.42, end.y), p.z) + f * 0.2)
			last_y = p.y + 0.42
	_pins.append(end)
	# Loose rope bows out between the things that hold it and swings in the
	# downwash; rope with a man's weight on it only shivers. A tail still in
	# the air has nothing to hold it and whips.
	var grounded := lie > 0.0
	var falling := _drop >= 0.0
	var total := 0.0
	for k in _pins.size() - 1:
		total += _pins[k].distance_to(_pins[k + 1])
	var seg := 0
	var from := 0.0
	var last := _pins.size() - 2
	for k in HANG + 1:
		var d := total * float(k) / float(HANG)
		while seg < last and d > from + _pins[seg].distance_to(_pins[seg + 1]):
			from += _pins[seg].distance_to(_pins[seg + 1])
			seg += 1
		var a := _pins[seg]
		var b := _pins[seg + 1]
		var l := maxf(a.distance_to(b), 0.001)
		var u := clampf((d - from) / l, 0.0, 1.0)
		var p := a.lerp(b, u)
		var loaded := seg < last and _pins.size() > 2
		var free := seg == last and not grounded
		var amp := 0.012 if loaded else minf(l * 0.035, 0.42)
		var bow := sin(u * PI)
		var whip := 0.0
		if free:
			# pinned at the top only: the swing grows all the way down
			bow = u * u * 1.6
			whip = u * minf(l * 0.05, 0.5)
		if falling:
			# let go: it crumples as it comes down
			bow = sin(u * PI * 3.0 + ph) * 0.6
			amp = minf(l * 0.05, 0.3)
		var sway := sin(t * 1.7 + ph) * 0.55 + sin(t * 2.9 + ph * 1.7) * 0.25
		var cross := sin(t * 2.3 + ph * 0.6 + u * 2.6) * 0.5
		p += side * (amp * bow * (0.55 + sway) + whip * sin(t * 4.3 + ph + u * 3.0))
		p += fore * (amp * bow * cross * (2.0 if free else 1.0))
		p.y = maxf(p.y, gy + 0.03)
		_pts[k] = p
	# The tail on the ground: it lands in a loose curl out from under the door,
	# and a rope that's been let go piles more of itself on top.
	var turn := 0.0
	var here := _pts[HANG]
	var step := lie / float(LIE)
	var tight := 2.2 / maxf(lie, 2.0) + 0.55
	for k in LIE:
		turn += step * tight * (1.0 + 0.5 * sin(float(k) * 1.9 + ph))
		var dir := side * cos(turn + ph) + fore * sin(turn + ph)
		here += dir * step
		here.y = _v.world.ground_y(here) + 0.03 + (0.02 if (k & 1) == 1 else 0.0)
		_pts[HANG + 1 + k] = here
