class_name FieldMap
## The farmland's fields as the ground draws them: a map of the battlefield,
## a texel every two metres, of which field covers each spot and how. The
## fields are Decor "crop" entries (PremadeGround lays them: a field's
## centre, its rows' heading, [its length along its rows, its crop, its
## depth across them]), so every peer paints the same map from the decor it
## was sent. Red is the crop (0 none), green the rows' heading (half a turn
## over 0..255), blue the field's own shade (no two fields of one crop quite
## alike), alpha how far in from its edge a spot is: low on the headland, the
## strip of grass round the edge where the tractor turns, full inside it.

const RES := 2.0  # metres a texel
const HEADLAND := 5.0  # metres of grass inside the hedge
const EDGE_A := 40  # the headland's alpha
const DECOR_KIND := "crop"


## The map, or null when no field is laid.
static func build(decor: Array) -> Image:
	var n := int(MapDims.SIZE / RES)
	var img: Image = null
	for e: Variant in decor:
		if String(e[0]) != DECOR_KIND:
			continue
		if img == null:
			img = Image.create_empty(n, n, false, Image.FORMAT_RGBA8)
		var c: Vector3 = e[1]
		var yaw: float = e[2]
		var dims: Vector3 = e[3]
		var kind := int(dims.y)
		# (the rows run along the field's x: their heading on the map, x to z)
		var heading := fposmod(-yaw, PI) / PI
		# (the field's shade from where it lies: the same on every peer)
		var shade := float(absi(hash(Vector2i(roundi(c.x), roundi(c.z)))) % 256) / 255.0
		var half := Vector2(dims.x, dims.z) * 0.5
		var col := Color(kind / 255.0, heading, shade, EDGE_A / 255.0)
		_fill(img, c, yaw, half, col)
		if half.x > HEADLAND * 1.5 and half.y > HEADLAND * 1.5:
			col.a = 1.0
			_fill(img, c, yaw, half - Vector2(HEADLAND, HEADLAND), col)
	return img


## The field's crop at p in the map `data` (an Image's bytes), with its rows'
## heading: [kind, heading in radians, inside (0 on the headland, 1 in from
## it)], or [] off the fields.
static func at(data: PackedByteArray, p: Vector3) -> Array:
	var n := int(MapDims.SIZE / RES)
	if data.size() != n * n * 4:
		return []
	var x := clampi(int((p.x + MapDims.HALF) / RES), 0, n - 1)
	var z := clampi(int((p.z + MapDims.HALF) / RES), 0, n - 1)
	var i := (z * n + x) << 2
	var kind := int(data[i])
	if kind == 0:
		return []
	return [kind, float(data[i + 1]) / 255.0 * PI, 1.0 if int(data[i + 3]) > 128 else 0.0]


## The field's rectangle (centre c, turned by yaw, `half` its half sides, its
## x along its rows) painted into img, a row of texels at a time.
static func _fill(img: Image, c: Vector3, yaw: float, half: Vector2, col: Color) -> void:
	var n := img.get_width()
	var ax := Vector2(cos(yaw), -sin(yaw))  # (the field's own x, as Basis(UP, yaw) turns it)
	var az := Vector2(sin(yaw), cos(yaw))
	var cc := Vector2(c.x, c.z)
	var pts: Array[Vector2] = [cc - ax * half.x - az * half.y, cc + ax * half.x - az * half.y, cc + ax * half.x + az * half.y, cc - ax * half.x + az * half.y]
	var lo := INF
	var hi := -INF
	for q: Vector2 in pts:
		lo = minf(lo, q.y)
		hi = maxf(hi, q.y)
	var r0 := maxi(0, ceili((lo + MapDims.HALF) / RES - 0.5))
	var r1 := mini(n - 1, floori((hi + MapDims.HALF) / RES - 0.5))
	for row: int in range(r0, r1 + 1):
		var wz := (row + 0.5) * RES - MapDims.HALF
		var x0 := INF
		var x1 := -INF
		for k: int in 4:
			var a: Vector2 = pts[k]
			var b: Vector2 = pts[(k + 1) & 3]
			if (a.y <= wz and b.y > wz) or (b.y <= wz and a.y > wz):
				var t := (wz - a.y) / (b.y - a.y)
				var wx := lerpf(a.x, b.x, t)
				x0 = minf(x0, wx)
				x1 = maxf(x1, wx)
		if x1 < x0:
			continue
		var c0 := maxi(0, ceili((x0 + MapDims.HALF) / RES - 0.5))
		var c1 := mini(n - 1, floori((x1 + MapDims.HALF) / RES - 0.5))
		if c1 >= c0:
			img.fill_rect(Rect2i(c0, row, c1 - c0 + 1, 1), col)
