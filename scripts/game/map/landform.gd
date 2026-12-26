class_name Landform
extends RefCounted
## Broad geology is immutable; shell holes remain in TerrainMap's finer grid.
## Roads and settlements occupy graded valley floors, with talus and ridges above.

const STEP := 4.0
const FORMS = preload("res://assets/terrain/alpine_forms.tres")
var n: int
var half: float
var heights := PackedFloat32Array()
var reserve := PackedFloat32Array()
var calm := PackedFloat32Array()  # 0 where the ground lies level as well: water and settlements
var drainage := PackedFloat32Array()
var peak := 0.0
## How much of the metre-scale crag relief each grid vertex carries (empty: none);
## see prepare_crags. Every peer derives it from the same heights.
var rocky := PackedFloat32Array()
const CRAG_METRES := 3.5  # knobs, ledges and clefts on bare rock, top to bottom
const CRAG_CELLS := 256  # the crag tile's texels: 0.5 m, like the ground mesh (a 128 m repeat)
static var _crags := PackedFloat32Array()


static func valid(data: Variant, size: int) -> bool:
	if not data is PackedFloat32Array:
		return false
	if data.is_empty():
		return true
	var width := int(size / STEP) + 1
	if data.size() != width * width:
		return false
	for h: Variant in data:
		if not is_finite(h) or h < 0.0 or h > 512.0:
			return false
	return true


func _init(size: int) -> void:
	n = int(size / STEP) + 1
	half = size * 0.5


## `biome`: the country (Biomes): how high its hills stand and how its low
## ground rolls. A fen is level and the steppe all long swells.
func generate(seed_value: int, roads: Array, water: Variant, settlements: Array, fractured := true, biome := Biomes.VALLEY) -> void:
	var relief := Biomes.relief(biome)
	var rolling := Biomes.roll(biome)
	drainage.clear()
	rocky = PackedFloat32Array()  # (the new heights get theirs when installed)
	heights.resize(n * n)
	reserve.resize(n * n)
	reserve.fill(1.0)
	calm.resize(n * n)
	calm.fill(1.0)
	var noise := FastNoiseLite.new()
	noise.seed = seed_value + 701
	noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	noise.frequency = 0.0028
	noise.fractal_type = FastNoiseLite.FRACTAL_RIDGED
	noise.fractal_octaves = 7
	noise.fractal_gain = 0.55
	noise.domain_warp_enabled = true
	noise.domain_warp_amplitude = 75.0
	noise.domain_warp_frequency = 0.004
	var amplitude := minf(half * 0.45, 300.0)
	if fractured:
		# Skirmishes occupy the foothills; towering massifs belong in the distant scenery.
		amplitude = minf(amplitude, 80.0)
	amplitude *= relief
	for z in n:
		for x in n:
			var wx := x * STEP - half
			var wz := z * STEP - half
			var ridge := clampf((noise.get_noise_2d(wx, wz) + 1.0) * 0.5, 0.0, 1.0)
			# A broad mountain belt, not a field of unrelated cones.
			var belt := 0.55 + 0.45 * sin(wx / half * 3.1 + sin(wz / half * 2.6 + seed_value * 0.1))
			heights[z * n + x] = amplitude * pow(ridge, 1.2 if fractured else 1.8) * belt
	if fractured:
		# Jointed bedrock forms shelves and buttresses before weathering loosens its edges.
		var joints := FastNoiseLite.new()
		joints.seed = seed_value + 331
		joints.frequency = 0.018
		joints.fractal_octaves = 3
		for z in n:
			for x in n:
				var i := z * n + x
				var h := heights[i]
				var wx := x * STEP - half
				var wz := z * STEP - half
				var fracture := joints.get_noise_2d(wx, wz)
				var bedding := h / 14.0 + wx * 0.006 + wz * 0.003 + fracture * 1.4
				var shelf := (smoothstep(0.22, 0.78, fposmod(bedding, 1.0)) - fposmod(bedding, 1.0)) * 14.0
				heights[i] = maxf(0.0, h + (shelf * 0.65 + fracture * 11.0) * smoothstep(12.0, 45.0, h))
	_weather(seed_value, roads, water, settlements, fractured, fractured and relief >= 0.5, rolling)


## (a premade map) The ground as its maker drew it: hills, ridges and plateaus
## (`shapes`, each {"kind", "h", and "c" + "r" or "pts" + "w"}) on a level
## valley floor, their faces broken by the same ridged rock as the generated
## mountains (`detail`, 0 smooth to 1 as craggy as those), then weathered,
## graded under the roads, water and towns and cut by rain like any other.
## The rock's grain is the same turned half round the middle (a point
## symmetric map's two halves get the same hills).
func generate_premade(seed_value: int, shapes: Array, detail: float, roads: Array, water: Variant, settlements: Array) -> void:
	drainage.clear()
	rocky = PackedFloat32Array()
	heights.resize(n * n)
	reserve.resize(n * n)
	reserve.fill(1.0)
	calm.resize(n * n)
	calm.fill(1.0)
	var noise := FastNoiseLite.new()
	noise.seed = seed_value + 701
	noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	noise.frequency = 0.0045
	noise.fractal_type = FastNoiseLite.FRACTAL_RIDGED
	noise.fractal_octaves = 6
	noise.fractal_gain = 0.55
	noise.domain_warp_enabled = true
	noise.domain_warp_amplitude = 40.0
	noise.domain_warp_frequency = 0.006
	for z: int in n:
		for x: int in n:
			var wx := x * STEP - half
			var wz := z * STEP - half
			var p := Vector2(wx, wz)
			var base := 0.0
			for sh: Dictionary in shapes:
				# (blended where two shapes meet: a hard max leaves a sharp
				# crease down the slope, which catches the light like a seam)
				var v := shape_height(sh, p)
				if v > 0.0:
					base = v if base <= 0.0 else _smooth_max(base, v, 10.0)
			if base <= 0.0:
				heights[z * n + x] = 0.0
				continue
			var ridge := (noise.get_noise_2d(wx, wz) + noise.get_noise_2d(-wx, -wz)) * 0.25 + 0.5
			heights[z * n + x] = base * (1.0 - detail * 0.35 + detail * 0.7 * ridge)
	# jointed bedrock, as on the generated mountains, where the ground stands high
	var joints := FastNoiseLite.new()
	joints.seed = seed_value + 331
	joints.frequency = 0.018
	joints.fractal_octaves = 3
	for z: int in n:
		for x: int in n:
			var i := z * n + x
			var h := heights[i]
			if h < 12.0:
				continue
			var wx := x * STEP - half
			var wz := z * STEP - half
			var fracture := (joints.get_noise_2d(wx, wz) + joints.get_noise_2d(-wx, -wz)) * 0.5
			var bedding := h / 14.0 + fracture * 1.4
			var shelf := (smoothstep(0.22, 0.78, fposmod(bedding, 1.0)) - fposmod(bedding, 1.0)) * 14.0
			heights[i] = maxf(0.0, h + (shelf * 0.65 + fracture * 11.0) * detail * smoothstep(12.0, 45.0, h))
	_weather(seed_value, roads, water, settlements, true, false)


## How high one of a premade map's shapes stands at p (0 off it): a hill's
## rounded dome, a plateau's flat top and steep shoulder, a ridge's crest
## along its line falling away either side.
static func shape_height(sh: Dictionary, p: Vector2) -> float:
	var h := float(sh.h)
	match String(sh.kind):
		"hill":
			var d: float = p.distance_to(sh.c) / float(sh.r)
			if d >= 1.0:
				return 0.0
			return h * pow(cos(d * PI * 0.5), 2.0)
		"plateau":
			var d2: float = p.distance_to(sh.c)
			var r := float(sh.r)
			var edge := float(sh.get("edge", r * 0.35))
			return h * (1.0 - smoothstep(r - edge, r, d2))
		"ridge":
			var pts: PackedVector2Array = sh.pts
			var best := INF
			var along := 0.0
			var total := 0.0
			for i: int in pts.size() - 1:
				var a := pts[i]
				var b := pts[i + 1]
				var ab := b - a
				var t := clampf((p - a).dot(ab) / maxf(ab.length_squared(), 0.0001), 0.0, 1.0)
				var dd := p.distance_to(a + ab * t)
				if dd < best:
					along = total + ab.length() * t
				# (rounded off on the inside of a bend, where the nearest
				# segment changes: a hard min there is a straight crease down
				# the mountain's face)
				best = dd if best == INF else _smooth_min(best, dd, float(sh.w) * 0.3)
				total += ab.length()
			var w := float(sh.w)
			if best >= w:
				return 0.0
			# (the crest falls off towards both ends of the line, so a ridge
			# runs out into the valley rather than stopping at a wall)
			var ends := smoothstep(0.0, w * 0.8, along) * smoothstep(0.0, w * 0.8, total - along)
			if bool(sh.get("open", false)):
				ends = 1.0
			return h * pow(cos(best / w * PI * 0.5), 1.6) * ends
	return 0.0


## The smaller of a and b, rounded off within k of each other.
static func _smooth_min(a: float, b: float, k: float) -> float:
	var h := clampf(0.5 + 0.5 * (b - a) / k, 0.0, 1.0)
	return lerpf(b, a, h) - k * h * (1.0 - h)


## The larger of a and b, rounded off within k of each other.
static func _smooth_max(a: float, b: float, k: float) -> float:
	return -_smooth_min(-a, -b, k)


## The generated ground's shared finish: rock masses (`forms`), weathering, the
## roads', water's and towns' level ground, the valley floor's roll and rain.
func _weather(seed_value: int, roads: Array, water: Variant, settlements: Array, fractured: bool, forms: bool, rolling := 1.0) -> void:
	if forms:
		_place_forms(seed_value)
	# Thermal weathering moves loose material down the steepest face, conserving volume.
	for iteration in 6:
		var delta := PackedFloat32Array()
		delta.resize(heights.size())
		for z in range(1, n - 1):
			for x in range(1, n - 1):
				# (the lowest of the four neighbours, the first of those as low:
				# west, east, north, south, each written out rather than listed
				# in an array made for every cell of every pass)
				var i := z * n + x
				var low := i
				var floor_h := heights[i]
				if heights[i - 1] < floor_h:
					low = i - 1
					floor_h = heights[low]
				if heights[i + 1] < floor_h:
					low = i + 1
					floor_h = heights[low]
				if heights[i - n] < floor_h:
					low = i - n
					floor_h = heights[low]
				if heights[i + n] < floor_h:
					low = i + n
					floor_h = heights[low]
				var amount := maxf(0.0, heights[i] - floor_h - STEP * 0.8) * 0.22
				delta[i] -= amount
				delta[low] += amount
		for i in heights.size():
			heights[i] += delta[i]
	if fractured:
		_aprons()
	for group: Variant in roads:
		for path: Variant in group:
			_note_path(path, 15.0, 110.0)
	for river: Variant in water.rivers:
		_note_path(river.pts, float(river.w) * 0.5 + 18.0, 125.0, 125.0)
	for pond: Variant in water.ponds:
		_note_disc(pond.c, float(pond.r) + 12.0, 45.0, 110.0)
	for site: Variant in settlements:
		_note_disc(site[0], site[1], 100.0, 100.0)
	_reserve_noted()
	# Till and old river terraces leave a valley floor rolling, not planed: a few
	# metres over a few hundred, enough to fold a squad from view. Roads ride over
	# it; water and settlements keep their level ground.
	var ragged := FastNoiseLite.new()
	ragged.seed = seed_value + 613
	ragged.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	ragged.frequency = 1.0 / 70.0
	ragged.fractal_octaves = 3
	var roll := FastNoiseLite.new()
	roll.seed = seed_value + 977
	roll.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	roll.frequency = 1.0 / 330.0
	roll.fractal_type = FastNoiseLite.FRACTAL_FBM
	roll.fractal_octaves = 2
	roll.fractal_gain = 0.35
	var seaside: bool = not water.coast.is_empty()
	for z in n:
		var wz := z * STEP - half
		var coast_x: float = water.coast_x(wz) if seaside else 0.0  # (the shoreline at this row)
		for x in n:
			var i := z * n + x
			var wx := x * STEP - half
			var coast := 1.0 if not seaside else smoothstep(0.0, 85.0, coast_x - wx - 18.0)
			# Blend the boundary into the distant ground ring without a vertical seam.
			var edge := smoothstep(0.0, 36.0, half - maxf(absf(wx), absf(wz)))
			# Keep the beach graded when runoff deposits sediment at the foot of the hills.
			reserve[i] *= coast
			var kept := reserve[i] * edge
			if fractured:
				# Where a hill gives way to a road, the river or the shore it ends in
				# spurs and re-entrants, not a planed ramp that rain would comb into rills.
				kept = clampf(kept + ragged.get_noise_2d(wx, wz) * 2.4 * kept * (1.0 - kept), 0.0, 1.0)
			heights[i] *= kept
			if fractured:
				# (fading over a wider margin than the hills, so the floor never banks up steeply)
				var margin := smoothstep(0.0, 140.0, half - maxf(absf(wx), absf(wz)))
				var shore := 1.0 if not seaside else smoothstep(0.0, 140.0, coast_x - wx - 18.0)
				var swell := ROLL_METRES * rolling * (1.0 + clampf(roll.get_noise_2d(wx, wz) * 1.5, -1.0, 1.0))
				heights[i] += swell * calm[i] * shore * margin
	# Rain cuts branching gullies and deposits scree at their feet. Do not clamp
	# every face to one angle: that turns ridges into artificial pyramids.
	_erode(seed_value + 1093, fractured)
	peak = 0.0
	for h in heights:
		peak = maxf(peak, h)
	reserve = PackedFloat32Array()
	calm = PackedFloat32Array()


const ROLL_METRES := 3.0  # the valley floor's rolling ground: 0 to twice this above the water


## Weathered rock and soil creep gather round the foot of every rise in a concave
## apron, so hills climb out of the valley floor rather than stand on it.
func _aprons() -> void:
	var spread := _box_blur(_box_blur(heights, 6), 6)
	for i in heights.size():
		heights[i] = maxf(heights[i], spread[i] * 0.6)


## A separable running-sum box blur over the grid, `radius` cells each way.
func _box_blur(src: PackedFloat32Array, radius: int) -> PackedFloat32Array:
	var across := PackedFloat32Array()
	across.resize(src.size())
	var out := PackedFloat32Array()
	out.resize(src.size())
	var width := 2 * radius + 1
	for z in n:
		var row := z * n
		var total := 0.0
		for x in range(-radius, radius + 1):
			total += src[row + clampi(x, 0, n - 1)]
		for x in n:
			across[row + x] = total / width
			total += src[row + mini(x + radius + 1, n - 1)] - src[row + maxi(x - radius, 0)]
	for x in n:
		var total := 0.0
		for z in range(-radius, radius + 1):
			total += across[clampi(z, 0, n - 1) * n + x]
		for z in n:
			out[z * n + x] = total / width
			total += across[mini(z + radius + 1, n - 1) * n + x] - across[maxi(z - radius, 0) * n + x]
	return out


## Baked buttresses, cirques and saddles replace patches of noise with coherent rock masses.
## They enter the authoritative heightfield before road grading and erosion, not a visual shell.
func _place_forms(seed_value: int) -> void:
	if half < 100.0:
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value + 2753
	var original := heights.duplicate()
	var names := ["buttress", "cirque", "saddle"]
	var spacing := 224.0
	for iz in ceili(half * 2.0 / spacing):
		for ix in ceili(half * 2.0 / spacing):
			var c := Vector2(-half + (ix + 0.5) * spacing, -half + (iz + 0.5) * spacing)
			c += Vector2(rng.randf_range(-35, 35), rng.randf_range(-35, 35))
			var cell := Vector2i((c + Vector2.ONE * half) / STEP).clamp(Vector2i.ZERO, Vector2i.ONE * (n - 1))
			var base := original[cell.y * n + cell.x]
			var radius := rng.randf_range(85.0, 145.0)
			var angle := rng.randf_range(-PI, PI)
			var form: PackedFloat32Array = FORMS.get_meta(names[rng.randi_range(0, 2)])
			if base < 28.0:
				continue
			var cells := ceili(radius / STEP)
			for z in range(maxi(0, cell.y - cells), mini(n, cell.y + cells + 1)):
				for x in range(maxi(0, cell.x - cells), mini(n, cell.x + cells + 1)):
					var q := (Vector2(x * STEP - half, z * STEP - half) - c).rotated(angle) / radius
					var blend := 1.0 - smoothstep(0.55, 1.0, q.length())
					if blend <= 0.0:
						continue
					var uv := (q * 0.5 + Vector2.ONE * 0.5) * 32.0
					var a := Vector2i(uv).clamp(Vector2i.ZERO, Vector2i(31, 31))
					var f := uv - Vector2(a)
					var j := a.y * 33 + a.x
					var h := lerpf(lerpf(form[j], form[j + 1], f.x), lerpf(form[j + 33], form[j + 34], f.x), f.y)
					heights[z * n + x] = lerpf(heights[z * n + x], minf(490.0, base * (0.32 + h * 1.1)), blend)


func _sample(p: Vector2) -> Vector3:
	var x := clampi(int(p.x), 0, n - 2)
	var z := clampi(int(p.y), 0, n - 2)
	var fx := p.x - x
	var fz := p.y - z
	var i := z * n + x
	var a := heights[i]
	var b := heights[i + 1]
	var c := heights[i + n]
	var d := heights[i + n + 1]
	return Vector3(lerpf(b - a, d - c, fz), lerpf(lerpf(a, b, fx), lerpf(c, d, fx), fz), lerpf(c - a, d - b, fx))


func _deposit(p: Vector2, amount: float) -> void:
	var x := int(p.x)
	var z := int(p.y)
	var fx := p.x - x
	var fz := p.y - z
	var i := z * n + x
	heights[i] += amount * (1.0 - fx) * (1.0 - fz) * reserve[i]
	heights[i + 1] += amount * fx * (1.0 - fz) * reserve[i + 1]
	heights[i + n] += amount * (1.0 - fx) * fz * reserve[i + n]
	heights[i + n + 1] += amount * fx * fz * reserve[i + n + 1]


## Rain cuts gullies and leaves its sediment lower down. On skirmish maps the
## flanks are roughened first (weathering left every face at one angle, and rain on
## a plane runs in parallel rills) and wider rills gather it into branching gullies.
func _erode(seed_value: int, branching := false) -> void:
	var brush := 3.5 if branching else 2.5
	if branching:
		var bump := 3.0
		var rough := FastNoiseLite.new()
		rough.seed = seed_value + 51
		rough.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
		rough.frequency = 1.0 / 46.0
		rough.fractal_octaves = 3
		for z in n:
			for x in n:
				var i := z * n + x
				heights[i] = maxf(0.0, heights[i] + rough.get_noise_2d(x * STEP, z * STEP) * bump * smoothstep(4.0, 30.0, heights[i]) * reserve[i])
	var rain := RandomNumberGenerator.new()
	rain.seed = seed_value
	var offsets: Array[Vector2i] = []
	var weights := PackedFloat32Array()
	var total := 0.0
	var reach := ceili(brush)
	var margin := 1.0 if branching else 0.0  # (the wider brush needs a cell more; campaigns keep their rain exactly)
	for z in range(-reach, reach + 1):
		for x in range(-reach, reach + 1):
			var weight := maxf(0.0, brush - Vector2(x, z).length())
			if weight > 0.0:
				offsets.append(Vector2i(x, z))
				weights.append(weight)
				total += weight
	for i in weights.size():
		weights[i] /= total
	# (each brush cell as an offset in the height grid, for the inner loop)
	var steps := PackedInt32Array()
	for o in offsets:
		steps.append(o.y * n + o.x)
	var brush_cells := steps.size()
	if ClassDB.class_exists("LandformErosion") and not OS.has_environment("FL_GD_EROSION"):
		# The same rain in the native extension, where there is one (Windows and
		# Linux): the same drops from the same generator and the same sums to
		# the bit, in a twentieth of the time (ten seconds of laying out a 2 km
		# map). FL_GD_EROSION keeps it here, to compare.
		var starts := PackedFloat32Array()
		starts.resize(int(n * n * 0.5) * 2)
		for drop in int(n * n * 0.5):
			var p := Vector2(rain.randf_range(3.0 + margin, n - 4.0 - margin), rain.randf_range(3.0 + margin, n - 4.0 - margin))
			starts[drop * 2] = p.x
			starts[drop * 2 + 1] = p.y
		var eroded: PackedFloat32Array = ClassDB.instantiate("LandformErosion").erode(heights, reserve, n, starts, steps, weights, margin)
		if eroded.size() == heights.size():
			heights = eroded
			return
		push_error("Landform: the native erosion refused its inputs")
		rain.seed = seed_value  # (the same drops again, here)
	for drop in int(n * n * 0.5):
		var p := Vector2(rain.randf_range(3.0 + margin, n - 4.0 - margin), rain.randf_range(3.0 + margin, n - 4.0 - margin))
		var direction := Vector2.ZERO
		var speed := 1.0
		var water := 1.0
		var sediment := 0.0
		for age in 45:
			# (_sample and _deposit written out: a third of a million drops' steps,
			# each two samples and often a deposit, were most of laying out the
			# hills; the same sums, rounded alike, so the same hills)
			var sx := clampi(int(p.x), 0, n - 2)
			var sz := clampi(int(p.y), 0, n - 2)
			var sfx := p.x - sx
			var sfz := p.y - sz
			var si := sz * n + sx
			var ha := heights[si]
			var hb := heights[si + 1]
			var hc := heights[si + n]
			var hd := heights[si + n + 1]
			var old := Vector3(lerpf(hb - ha, hd - hc, sfz), lerpf(lerpf(ha, hb, sfx), lerpf(hc, hd, sfx), sfz), lerpf(hc - ha, hd - hb, sfx))
			direction = direction * 0.25 - Vector2(old.x, old.z) * 0.75
			if direction.length_squared() < 0.000001:
				break
			direction = direction.normalized()
			var next := p + direction
			if next.x < 3.0 + margin or next.y < 3.0 + margin or next.x >= n - 4.0 - margin or next.y >= n - 4.0 - margin:
				break
			sx = clampi(int(next.x), 0, n - 2)
			sz = clampi(int(next.y), 0, n - 2)
			sfx = next.x - sx
			sfz = next.y - sz
			si = sz * n + sx
			ha = heights[si]
			hb = heights[si + 1]
			hc = heights[si + n]
			hd = heights[si + n + 1]
			var delta := Vector3(0.0, lerpf(lerpf(ha, hb, sfx), lerpf(hc, hd, sfx), sfz), 0.0).y - old.y
			var capacity := maxf(-delta, 0.02) * speed * water * 3.0
			if sediment > capacity or delta > 0.0:
				var deposit := minf(delta, sediment) if delta > 0.0 else (sediment - capacity) * 0.3
				var dx := int(p.x)
				var dz := int(p.y)
				var dfx := p.x - dx
				var dfz := p.y - dz
				var di := dz * n + dx
				heights[di] += deposit * (1.0 - dfx) * (1.0 - dfz) * reserve[di]
				heights[di + 1] += deposit * dfx * (1.0 - dfz) * reserve[di + 1]
				heights[di + n] += deposit * (1.0 - dfx) * dfz * reserve[di + n]
				heights[di + n + 1] += deposit * dfx * dfz * reserve[di + n + 1]
				sediment -= deposit
			else:
				var amount := minf((capacity - sediment) * 0.24, -delta)
				var cell := Vector2i(p)
				var at := cell.y * n + cell.x
				for j in brush_cells:
					var i := at + steps[j]
					var removed := minf(heights[i], amount * weights[j]) * reserve[i]
					heights[i] -= removed
					sediment += removed
			speed = sqrt(maxf(0.01, speed * speed - delta * 0.4))
			water *= 0.97
			p = next


func _note_path(points: PackedVector3Array, width: float, blend: float, level := 0.0) -> void:
	for i in range(points.size() - 1):
		var a := points[i]
		var b := points[i + 1]
		var steps := maxi(1, ceili(Defs.flat(b - a).length() / (STEP * 2.0)))
		for j in steps + 1:
			_note_disc(a.lerp(b, float(j) / steps), width, blend, level)


## (generate) A disc to reserve, noted to be laid with the rest (_reserve_noted).
func _note_disc(p: Vector3, radius: float, blend: float, level := 0.0) -> void:
	_discs.append_array([p.x, p.z, radius, blend, level])


## The noted discs, laid on the ground: in the native extension when it's
## loaded (Windows and Linux; a road is a chain of a couple of thousand
## overlapping discs, each over thousands of cells, seconds of script), the
## same sums to the bit; or here, in the order they came (each takes the
## least of what it and the rest give a cell, so the order changes nothing).
var _discs := PackedFloat64Array()


func _reserve_noted() -> void:
	# (the extension's bindings belong to the main thread)
	if ClassDB.class_exists("LandformReserve") and not OS.has_environment("FL_GD_RESERVE") and OS.get_thread_caller_id() == OS.get_main_thread_id():
		var out: Array = ClassDB.instantiate("LandformReserve").call("reserve_discs", reserve, calm, n, half, STEP, _discs)
		if out.size() == 2:
			reserve = out[0]
			calm = out[1]
			_discs.clear()
			return
	for k in range(0, _discs.size(), 5):
		_reserve_one(Vector3(_discs[k], 0.0, _discs[k + 1]), _discs[k + 2], _discs[k + 3], _discs[k + 4])
	_discs.clear()


func _reserve_one(p: Vector3, radius: float, blend: float, level: float) -> void:
	var reach := radius + maxf(blend, level)
	var lo := Vector2i(floori((p.x - reach + half) / STEP), floori((p.z - reach + half) / STEP)).clamp(Vector2i.ZERO, Vector2i.ONE * (n - 1))
	var hi := Vector2i(ceili((p.x + reach + half) / STEP), ceili((p.z + reach + half) / STEP)).clamp(Vector2i.ZERO, Vector2i.ONE * (n - 1))
	for z in range(lo.y, hi.y + 1):
		for x in range(lo.x, hi.x + 1):
			var d := Vector2(x * STEP - half - p.x, z * STEP - half - p.z).length()
			var i := z * n + x
			reserve[i] = minf(reserve[i], smoothstep(radius, radius + blend, d))
			if level > 0.0:
				calm[i] = minf(calm[i], smoothstep(radius, radius + level, d))


## The ground's height: the 4 m geology, and on bare rock of skirmish maps the
## crag relief a 4 m grid cannot hold (what the men stand on and the eye sees).
func height(p: Vector3) -> float:
	if heights.is_empty():
		return 0.0
	var fx := clampf((p.x + half) / STEP, 0.0, n - 1.0)
	var fz := clampf((p.z + half) / STEP, 0.0, n - 1.0)
	var x := mini(int(fx), n - 2)
	var z := mini(int(fz), n - 2)
	var i := z * n + x
	var tx := fx - x
	var tz := fz - z
	var h := lerpf(lerpf(heights[i], heights[i + 1], tx), lerpf(heights[i + n], heights[i + n + 1], tx), tz)
	if rocky.is_empty():
		return h
	var r := lerpf(lerpf(rocky[i], rocky[i + 1], tx), lerpf(rocky[i + n], rocky[i + n + 1], tx), tz)
	if r <= 0.0:
		return h
	return h + r * CRAG_METRES * _crag_at(p.x * 2.0, p.z * 2.0)


## The smooth geology alone: slopes for movement and growth read this, so the
## crags roughen the rock without re-routing anyone across the hills.
func smooth_height(p: Vector3) -> float:
	if heights.is_empty():
		return 0.0
	var fx := clampf((p.x + half) / STEP, 0.0, n - 1.0)
	var fz := clampf((p.z + half) / STEP, 0.0, n - 1.0)
	var x := mini(int(fx), n - 2)
	var z := mini(int(fz), n - 2)
	var i := z * n + x
	return lerpf(lerpf(heights[i], heights[i + 1], fx - x), lerpf(heights[i + n], heights[i + n + 1], fx - x), fz - z)


func slope(p: Vector3) -> float:
	return Vector2(smooth_height(p + Vector3.RIGHT * 2.0) - smooth_height(p - Vector3.RIGHT * 2.0), smooth_height(p + Vector3.BACK * 2.0) - smooth_height(p - Vector3.BACK * 2.0)).length() * 0.25


## Bare rock (steep, well above the valley floor) takes crag relief on skirmish
## maps; campaign ground stays exactly as authored. Call on the main thread once
## the heights are final, on every peer.
func prepare_crags(enabled: bool) -> void:
	rocky = PackedFloat32Array()
	if not enabled or heights.is_empty():
		return
	if _crags.is_empty():
		var noise := FastNoiseLite.new()
		noise.seed = 4177
		noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
		noise.fractal_type = FastNoiseLite.FRACTAL_RIDGED
		noise.frequency = 1.0 / 16.0  # (texels: ~8 m ribs and clefts)
		noise.fractal_octaves = 4
		noise.fractal_gain = 0.55
		var tile := noise.get_seamless_image(CRAG_CELLS, CRAG_CELLS, false, false, 0.12, true)
		_crags.resize(CRAG_CELLS * CRAG_CELLS)
		for z in CRAG_CELLS:
			for x in CRAG_CELLS:
				_crags[z * CRAG_CELLS + x] = tile.get_pixel(x, z).r - 0.5
	rocky.resize(n * n)
	for z in range(1, n - 1):
		for x in range(1, n - 1):
			var i := z * n + x
			var gx := (heights[i + 1] - heights[i - 1]) / (2.0 * STEP)
			var gz := (heights[i + n] - heights[i - n]) / (2.0 * STEP)
			rocky[i] = smoothstep(0.45, 0.85, sqrt(gx * gx + gz * gz)) * smoothstep(6.0, 14.0, heights[i])


## The crag tile at texel coordinates, repeating (bit masks: safe on worker threads).
static func _crag_at(u: float, v: float) -> float:
	var x0 := floori(u)
	var z0 := floori(v)
	var tx := u - x0
	var tz := v - z0
	var mask := CRAG_CELLS - 1
	var xa := x0 & mask
	var xb := (x0 + 1) & mask
	var za := (z0 & mask) * CRAG_CELLS
	var zb := ((z0 + 1) & mask) * CRAG_CELLS
	return lerpf(lerpf(_crags[za + xa], _crags[za + xb], tx), lerpf(_crags[zb + xa], _crags[zb + xb], tx), tz)


func fits(p: Vector3, footprint: Vector2, yaw: float, tolerance := 0.35) -> bool:
	var basis := Basis(Vector3.UP, yaw)
	var h := height(p)
	for z: float in [-1.0, 0.0, 1.0]:
		for x: float in [-1.0, 0.0, 1.0]:
			if absf(height(p + basis * Vector3(x * footprint.x, 0, z * footprint.y)) - h) > tolerance:
				return false
	return true


## Rain follows every downhill neighbour; accumulated flow marks weathered gullies.
static func bake_drainage(samples: PackedFloat32Array, width: int, rainfall := 1.0) -> PackedFloat32Array:
	# The cells from the highest down. Sorted as whole numbers, a sample's
	# bits above its index (a float's bits rise with it, a negative one's the
	# other way): a comparison that called back into the script for every pair
	# of a quarter of a million cells was a second and more of a battle's loading.
	var bits := samples.to_byte_array().to_int32_array()
	var keys := PackedInt64Array()
	keys.resize(samples.size())
	for i in keys.size():
		var b := bits[i]
		if b < 0:
			b = -(b & 0x7FFFFFFF)
		keys[i] = b * 4294967296 + i
	keys.sort()
	var flow := PackedFloat32Array()
	flow.resize(samples.size())
	flow.fill(rainfall)
	var directions: Array[Vector2i] = [Vector2i(-1, -1), Vector2i(0, -1), Vector2i(1, -1),
		Vector2i(-1, 0), Vector2i(1, 0), Vector2i(-1, 1), Vector2i(0, 1), Vector2i(1, 1)]
	var weights := PackedFloat32Array()
	weights.resize(8)
	var targets := PackedInt32Array()
	targets.resize(8)
	for at in range(keys.size() - 1, -1, -1):
		var i := keys[at] & 0xFFFFFFFF
		var z := int(float(i) / width)
		var x := i - z * width
		var total := 0.0
		for k in 8:
			var d := directions[k]
			var nx := x + d.x
			var nz := z + d.y
			weights[k] = 0.0
			if nx < 0 or nz < 0 or nx >= width or nz >= width:
				continue
			var j := nz * width + nx
			targets[k] = j
			var distance := 1.41421356237 if d.x != 0 and d.y != 0 else 1.0
			weights[k] = pow(maxf(0.0, samples[i] - samples[j]) / distance, 1.1)
			total += weights[k]
		if total > 0.0:
			for k in 8:
				if weights[k] > 0.0:
					flow[targets[k]] += flow[i] * weights[k] / total
	for i in flow.size():
		flow[i] = clampf((log(flow[i]) / log(2.0) - 3.0) / 7.0, 0.0, 1.0)
	# A narrow blur hides grid steps without spreading stains across the watershed.
	var smooth := flow.duplicate()
	for z in width:
		for x in width:
			var i := z * width + x
			smooth[i] = flow[z * width + maxi(0, x - 1)] * 0.209 + flow[i] * 0.582 + flow[z * width + mini(width - 1, x + 1)] * 0.209
	for z in width:
		for x in width:
			var i := z * width + x
			flow[i] = smooth[maxi(0, z - 1) * width + x] * 0.209 + smooth[i] * 0.582 + smooth[mini(width - 1, z + 1) * width + x] * 0.209
	return flow


## Bake sky visibility, concavity, sun occlusion and drainage; crater normals stay live.
## Sixty-odd thousand cells of some fifty height samples each, seconds of a
## battle's loading on one thread: the rows go out to the workers in bands
## (SurfaceBand), and come back the same image.
func bake_surface(sun_direction := Vector3.UP, threaded := true) -> Image:
	var size := ceili(half * 2.0 / 8.0)
	if drainage.is_empty() and not heights.is_empty():
		drainage = bake_drainage(heights, n)
	var bands: Array[SurfaceBand] = []
	for z0 in range(0, size, SurfaceBand.ROWS):
		bands.append(SurfaceBand.new(self, size, z0, sun_direction))
	if threaded and bands.size() > 1 and OS.get_thread_caller_id() == OS.get_main_thread_id() and not OS.has_feature("nothreads"):
		var task := WorkerThreadPool.add_group_task(func(b: int) -> void: bands[b].run(), bands.size(), -1, true, "Baking the ground's light")
		WorkerThreadPool.wait_for_group_task_completion(task)
	else:
		for band: SurfaceBand in bands:
			band.run()
	return _join_bands(bands)


## bake_surface without holding up the frame: the drainage, then the bands,
## on the workers, while the loading screen (or the battle) goes on drawing.
## Done in one go it was a frame of a second and a half and more of every
## battle's loading (the main thread sorting the drainage, then waiting on
## the bands). Call step() once a frame; it gives the image once it's made,
## the same image bake_surface gives.
func bake_surface_later(sun_direction := Vector3.UP) -> SurfaceBake:
	return SurfaceBake.new(self, sun_direction)


class SurfaceBake:
	var land: Landform
	var sun: Vector3
	var _drain_task := -1
	var _drained := PackedFloat32Array()
	var _group := -1
	var _bands: Array[SurfaceBand] = []

	func _init(of: Landform, sun_direction: Vector3) -> void:
		land = of
		sun = sun_direction
		if land.drainage.is_empty() and not land.heights.is_empty():
			var samples := land.heights
			var width := land.n
			_drain_task = WorkerThreadPool.add_task(func() -> void: _drained = Landform.bake_drainage(samples, width), false, "Baking the ground's drainage")

	## The image, once it's baked; null until then.
	func step() -> Image:
		if _drain_task >= 0:
			if not WorkerThreadPool.is_task_completed(_drain_task):
				return null
			WorkerThreadPool.wait_for_task_completion(_drain_task)
			_drain_task = -1
			land.drainage = _drained
		if _group < 0:
			var size := ceili(land.half * 2.0 / 8.0)
			for z0 in range(0, size, SurfaceBand.ROWS):
				_bands.append(SurfaceBand.new(land, size, z0, sun))
			var bands := _bands
			_group = WorkerThreadPool.add_group_task(func(b: int) -> void: bands[b].run(), bands.size(), -1, false, "Baking the ground's light")
			return null
		if not WorkerThreadPool.is_group_task_completed(_group):
			return null
		WorkerThreadPool.wait_for_group_task_completion(_group)
		return Landform._join_bands(_bands)

	## Lets go of a bake no longer wanted (a battle closed mid-bake): its
	## workers finish, as they must, first.
	func cancel() -> void:
		if _drain_task >= 0:
			WorkerThreadPool.wait_for_task_completion(_drain_task)
			_drain_task = -1
		if _group >= 0:
			WorkerThreadPool.wait_for_group_task_completion(_group)
			_group = -1


static func _join_bands(bands: Array[SurfaceBand]) -> Image:
	var size := bands[0].size if not bands.is_empty() else 0
	var pixels := PackedByteArray()
	for band: SurfaceBand in bands:
		pixels.append_array(band.pixels)
	var img := Image.create_from_data(size, size, false, Image.FORMAT_RGBA8, pixels)
	img.generate_mipmaps()
	return img


## A band of bake_surface's rows, one worker thread's share: it paints an
## image of its own, and the bands are put together in order. Each is an
## object to itself with the ground's samples to hand (threads calling into
## the one Landform got in each other's way), and keeps to typed values (see
## AGENTS.md on worker threads).
class SurfaceBand:
	const ROWS := 8
	const REACHES: Array[float] = [8.0, 16.0, 32.0, 64.0, 128.0]
	var size: int
	var z0: int
	var n: int
	var half: float
	var heights: PackedFloat32Array
	var rocky: PackedFloat32Array
	var crags: PackedFloat32Array
	var drainage: PackedFloat32Array
	var toward_sun: Vector3
	var sun_slope: float
	var directions := PackedVector3Array()
	var pixels := PackedByteArray()

	func _init(land: Landform, image_size: int, first_row: int, sun_direction: Vector3) -> void:
		size = image_size
		z0 = first_row
		n = land.n
		half = land.half
		heights = land.heights
		rocky = land.rocky
		crags = Landform._crags
		drainage = land.drainage
		toward_sun = Vector3(sun_direction.x, 0, sun_direction.z)
		sun_slope = sun_direction.y / maxf(toward_sun.length(), 0.001)
		toward_sun = toward_sun.normalized()
		for i in 8:
			directions.append(Vector3(cos(i * TAU / 8.0), 0, sin(i * TAU / 8.0)))

	func run() -> void:
		var rows := mini(ROWS, size - z0)
		var img := Image.create(size, rows, false, Image.FORMAT_RGBA8)
		var drained := not drainage.is_empty()
		for row in rows:
			var z := z0 + row
			for x in size:
				var p := Vector3((x + 0.5) * 8.0 - half, 0, (z + 0.5) * 8.0 - half)
				var h := height(p)
				var occlusion := 0.0
				var basin := 0.0
				for direction: Vector3 in directions:
					var horizon := 0.0
					for distance: float in REACHES:
						var rise := height(p + direction * distance) - h
						horizon = maxf(horizon, rise / distance)
						if distance == 16.0:
							basin += rise
					occlusion += horizon / sqrt(1.0 + horizon * horizon)
				var sun_horizon := 0.0
				for distance: float in Landform.SUN_REACHES:
					sun_horizon = maxf(sun_horizon, (height(p + toward_sun * distance) - h - 0.5) / distance)
				var sunlight := 1.0 - smoothstep(sun_slope - 0.035, sun_slope + 0.035, sun_horizon)
				var flow := drainage[(z * 2 + 1) * n + x * 2 + 1] if drained else 0.0
				img.set_pixel(x, row, Color(1.0 - occlusion / 8.0 * 0.75, clampf(0.5 + basin / 128.0, 0.0, 1.0), sunlight, flow))
		pixels = img.get_data()

	## Landform.height, on this band's own samples.
	func height(p: Vector3) -> float:
		if heights.is_empty():
			return 0.0
		var fx := clampf((p.x + half) / Landform.STEP, 0.0, n - 1.0)
		var fz := clampf((p.z + half) / Landform.STEP, 0.0, n - 1.0)
		var x := mini(int(fx), n - 2)
		var z := mini(int(fz), n - 2)
		var i := z * n + x
		var tx := fx - x
		var tz := fz - z
		var h := lerpf(lerpf(heights[i], heights[i + 1], tx), lerpf(heights[i + n], heights[i + n + 1], tx), tz)
		if rocky.is_empty():
			return h
		var r := lerpf(lerpf(rocky[i], rocky[i + 1], tx), lerpf(rocky[i + n], rocky[i + n + 1], tx), tz)
		if r <= 0.0:
			return h
		var u := p.x * 2.0
		var v := p.z * 2.0
		var x0 := floori(u)
		var v0 := floori(v)
		var cx := u - x0
		var cz := v - v0
		var mask := Landform.CRAG_CELLS - 1
		var xa := x0 & mask
		var xb := (x0 + 1) & mask
		var za := (v0 & mask) * Landform.CRAG_CELLS
		var zb := ((v0 + 1) & mask) * Landform.CRAG_CELLS
		return h + r * Landform.CRAG_METRES * lerpf(lerpf(crags[za + xa], crags[za + xb], cx), lerpf(crags[zb + xa], crags[zb + xb], cx), cz)


## Whether the sun clears the hills between it and p (1) or not (0), soft
## over the sun's own width.
func _sunlight(p: Vector3, h: float, toward_sun: Vector3, sun_slope: float) -> float:
	var sun_horizon := 0.0
	for distance: float in SUN_REACHES:
		sun_horizon = maxf(sun_horizon, (height(p + toward_sun * distance) - h - 0.5) / distance)
	return 1.0 - smoothstep(sun_slope - 0.035, sun_slope + 0.035, sun_horizon)


const SUN_REACHES: Array[float] = [8.0, 16.0, 32.0, 48.0, 64.0, 96.0, 128.0, 192.0, 256.0, 384.0, 512.0]


## bake_surface's sunlight (blue) again for cells [from, to) of its image, row
## by row, for a sun that has moved on: Atmosphere re-bakes it a few hundred
## cells a frame while time passes. The rest of the bake doesn't hang on the sun.
func bake_sunlight(img: Image, sun_direction: Vector3, from: int, to: int) -> void:
	var size := img.get_width()
	var toward_sun := Vector3(sun_direction.x, 0, sun_direction.z)
	var sun_slope := sun_direction.y / maxf(toward_sun.length(), 0.001)
	toward_sun = toward_sun.normalized()
	for i in range(from, to):
		var z := floori(float(i) / float(size))
		var x := i - z * size
		var p := Vector3((x + 0.5) * 8.0 - half, 0, (z + 0.5) * 8.0 - half)
		var c := img.get_pixel(x, z)
		c.b = _sunlight(p, height(p), toward_sun, sun_slope)
		img.set_pixel(x, z, c)
