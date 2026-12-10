class_name VmPlane
extends RefCounted
## Procedural models: fixed-wing aircraft and fixed-wing drones.
## Conventions as in VehicleModels: local -Z is forward, y = 0 is the ground,
## metres; parts via k._add / k._box / k._cyl, lofted solids via
## VehicleModels.loft / extrude_x / solid (cache keys must be unique per shape).
##
## Aircraft are built in flight (gear up, except the fixed-gear ones) round
## their fuselage: the fuselage is centred on the origin's XZ with its belly a
## little above y = 0. Fuselages, nacelles, canopies, tanks and stores are
## smooth-shaded lofts through superellipse cross-sections (body()); wings,
## tails, fins and blades are airfoil lofts through spanwise sections
## (surf()), with their control surfaces cut out behind a hairline gap.
## Propellers: a pivot per propeller in k.wheels, spinning about its local Z
## (as the AC-130's do), holding "Blades" and a "Blur" disc.
## Jet exhaust glow: a node named "Afterburner" (skipped when burnt).

## Every model key this file builds (the Field Manual's model pages list them).
## VmAttack, VmFighter and VmGunship construct the Wipeout, Black Wasp and
## Blackfish: VehicleModels.build asks them before this file
## (VehicleModels.plane_keys lists every fixed-wing key).
const KEYS: Array[String] = ["buzzard", "gryphon", "caesar", "shikra", "neophron",
	"greyhawk", "sentinel", "fenghuang", "xian"]

const NATO := Color(0.42, 0.45, 0.48)
const CSAT := Color(0.47, 0.44, 0.38)
const AAF := Color(0.4, 0.43, 0.38)
const OLIVE := Color(0.33, 0.35, 0.27)  # bombs and rocket pods
const STORE_GREY := Color(0.55, 0.56, 0.55)  # missiles
## The AAF's roundel in its subdued greens, and its numbers.
const AAF_DARK := Color(0.17, 0.22, 0.15)
const AAF_LIGHT := Color(0.6, 0.62, 0.52)

static var _mc := {}


## Builds the model for `key` into k; false if this file doesn't know it.
static func build(k: VehicleModels, key: String, team: int, rng_seed: int) -> bool:
	match key:
		"buzzard":
			_buzzard(k, team)
		"gryphon":
			_gryphon(k, team)
		"caesar":
			_caesar(k, team, rng_seed)
		"shikra":
			_shikra(k, team)
		"neophron":
			_neophron(k, team)
		"greyhawk":
			_greyhawk(k, team)
		"sentinel":
			_sentinel(k, team)
		"fenghuang":
			_fenghuang(k, team)
		"xian":
			_xian(k, team)
		_:
			return false
	return true


# --- mesh helpers ------------------------------------------------------------------

## A smooth-shaded solid lofted through convex rings (all the same point
## count): normals are averaged across edges flatter than `crease` degrees
## (sharp chines, leading and trailing edges stay hard), both ends capped flat.
## Cached by key.
static func skin(rings: Array, key: String, crease := 40.0) -> ArrayMesh:
	if not _mc.has(key):
		_mc[key] = VehicleProfiles.loft(rings, crease)
	return _mc[key]


## One triangle, wound the way Godot draws front faces (clockwise from outside).
static func _tri(vs: PackedVector3Array, ns: PackedVector3Array, a: Vector3, b: Vector3, c: Vector3, na: Vector3, nb: Vector3, nc: Vector3, f: Vector3) -> void:
	var cr := (b - a).cross(c - a)
	if cr.length_squared() < 1e-14:
		return
	if cr.dot(f) > 0.0:
		vs.append_array([a, c, b])
		ns.append_array([na, nc, nb])
	else:
		vs.append_array([a, b, c])
		ns.append_array([na, nb, nc])


## Pads a station [z, y, w, ht, hb, (et, eb, x, rake_y, rake_x)] to all ten
## values. A raked section (an intake lip) moves aft by rake_y per metre above
## its centre and rake_x per metre outboard.
static func _sp(s: Array) -> Array:
	var o := s.duplicate()
	while o.size() < 10:
		o.append([2.0, 2.0, 0.0, 0.0, 0.0][o.size() - 5])
	return o


## A fuselage cross-section round the axis: centre (x, y) at z, half-width w,
## half-heights ht above and hb below, each half a superellipse of exponent
## et / eb (2 an ellipse; below 2 pinched to a chine; above 2 boxy).
static func sec(s: Array, n := 20, grow := 0.0) -> PackedVector3Array:
	var q := _sp(s)
	var z: float = q[0]
	var y: float = q[1]
	var w: float = q[2]
	var ht: float = q[3]
	var hb: float = q[4]
	if w > 0.0:
		w += grow
		ht += grow
		hb += grow
	var et: float = q[5]
	var eb: float = q[6]
	var x: float = q[7]
	var r := PackedVector3Array()
	for i in n:
		var a := TAU * float(i) / float(n)
		var c := cos(a)
		var sn := sin(a)
		var e := et if sn >= 0.0 else eb
		var px := w * signf(c) * pow(absf(c), 2.0 / e)
		var py := (ht if sn >= 0.0 else hb) * signf(sn) * pow(absf(sn), 2.0 / e)
		r.append(Vector3(x + px, y + py, z + py * float(q[8]) + px * float(q[9])))
	return r


## A body's side from z0 to z1 and heights y0 to y1 as a surface on the right
## (side 1) or the left (-1) flank, q.x along z and q.y up: a door or a window
## laid on the curved skin rather than standing off it.
static func _flank(st: Array, z0: float, z1: float, y0: float, y1: float, side: float) -> VehicleSurface:
	return VehicleSurface.new(func(q: Vector2) -> Vector3:
		var z := lerpf(z0, z1, q.x)
		var y := lerpf(y0, y1, q.y)
		var s := st_at(st, z)
		var top := y >= float(s[1])
		var h: float = s[3] if top else s[4]
		var e: float = s[5] if top else s[6]
		var t := clampf(absf(y - float(s[1])) / maxf(h, 1e-4), 0.0, 1.0)
		return Vector3(float(s[7]) + side * float(s[2]) * pow(maxf(0.0, 1.0 - pow(t, e)), 1.0 / e), y, z), Vector3(side, 0, 0))


## The station interpolated at z.
static func st_at(st: Array, z: float) -> Array:
	var a0 := _sp(st[0])
	if z <= float(a0[0]):
		return a0
	for i in st.size() - 1:
		var a := _sp(st[i])
		var b := _sp(st[i + 1])
		if z <= float(b[0]):
			var t := (z - float(a[0])) / maxf(1e-4, float(b[0]) - float(a[0]))
			var o := []
			for j in 10:
				o.append(lerpf(float(a[j]), float(b[j]), t))
			return o
	return _sp(st[st.size() - 1])


## A smooth lofted body through stations (see sec()).
static func body(k: VehicleModels, p: Node3D, key: String, st: Array, mat: String, col: Variant, n := 20, crease := 40.0, pos := Vector3.ZERO) -> Variant:
	var kk := "pl_" + key
	var rings := []
	if not _mc.has(kk):
		for s in st:
			rings.append(sec(s, n))
	return k._add(p, skin(rings, kk, crease), mat, col, pos)


## body() and its mirror image across x = 0 (stations give their own x).
static func body2(k: VehicleModels, p: Node3D, key: String, st: Array, mat: String, col: Variant, n := 16, crease := 40.0) -> void:
	body(k, p, key, st, mat, col, n, crease)
	var ms := []
	for s in st:
		ms.append(_mx(s))
	body(k, p, key + "_L", ms, mat, col, n, crease)


## The mirror of station s across x = 0.
static func _mx(s: Array) -> Array:
	var q := _sp(s)
	q[7] = -float(q[7])
	q[9] = -float(q[9])
	return q


## A band round a body at z (canopy bows, intake lips, panel joints): the
## section there, grown by `grow`, `len` long.
static func band(k: VehicleModels, p: Node3D, key: String, st: Array, z: float, length: float, grow: float, mat: String, col: Variant, n := 20) -> void:
	var kk := "pl_" + key
	var rings := []
	if not _mc.has(kk):
		rings = [sec(st_at(st, z - length * 0.5), n, grow), sec(st_at(st, z + length * 0.5), n, grow)]
	k._add(p, skin(rings, kk, 50.0), mat, col, Vector3.ZERO)


## The fuselage's panel joints: a band at each z in zs, the paint darkened
## where grime holds in the joint.
static func joints(k: VehicleModels, p: Node3D, key: String, st: Array, zs: Array, mat: String, col: Color) -> void:
	for z: float in zs:
		band(k, p, "%s_pj%.2f" % [key, z], st, z, 0.025, 0.004, mat, col.darkened(0.22), 16)


## A canopy's frame round its glazing (the body `cst`, from z0 to z1): the
## sill rail along each lower edge where the transparency sits in the
## fuselage, and an arch at each z in `arches` (between a two-seater's front
## and rear transparencies). A real canopy is a framed part, and from above
## its sills are what outline it; without them the glass reads as one blob
## poured onto the nose.
static func canopy_frame(k: VehicleModels, p: Node3D, key: String, cst: Array, z0: float, z1: float, mat: String, col: Color, arches := []) -> void:
	stripe(k, p, key + "_sillr", cst, z0, z1, 0.06, 0.3, mat, col, 0.014, 3)
	stripe(k, p, key + "_silll", cst, z0, z1, PI - 0.3, PI - 0.06, mat, col, 0.014, 3)
	for z: float in arches:
		band(k, p, "%s_arch%.2f" % [key, z], cst, z, 0.06, 0.018, mat, col, 18)


## Canopy glass you can see into, as the Black Wasp's gold canopy is: smoked,
## clearest looking straight down through it, the sky's sheen (`sheen`, a
## stealthy canopy's gold or plain grey-blue) taking over toward its edges.
## Glass reads as glass by the sky in it: where the view, mirrored off the
## pane, looks up into the sky, a pale sheen in the tint's own hue lies over
## it (faint where the eye looks straight in, so the crew still shows, full
## toward the edges), and its reflection leans up toward the sky, as the
## opaque glass's does (Mats' surface_glaze), so the sun puts a highlight
## on it from the battle camera, softened a little by the acrylic's scuffs
## (a mirror-sharp one filled a whole flat pane with white). A pane seen from
## the side mirrors the ground and stays dark and clear, as a real side
## window does. (Dark glass alone, clear over a dark cockpit, read from above
## as an open frame round the crew.)
## One material per tint, shared by every aircraft wearing it.
const CLEAR_CANOPY := "shader_type spatial;
render_mode depth_prepass_alpha;
uniform vec3 deep : source_color;
uniform vec3 sheen : source_color;
void fragment() {
	vec3 n = normalize(NORMAL);
	vec3 v = normalize(VIEW);
	float rim = pow(1.0 - max(dot(n, v), 0.0), 2.2);
	vec3 wr = (INV_VIEW_MATRIX * vec4(reflect(-v, n), 0.0)).xyz;
	float sky = smoothstep(-0.2, 0.8, wr.y);
	float g = rim * mix(0.5, 1.0, sky) + 0.22 * sky * (1.0 - rim);
	vec3 lift = sheen * (0.34 / max(max(sheen.r, sheen.g), max(sheen.b, 0.002)));
	ALBEDO = mix(deep, lift, g);
	METALLIC = 0.14;
	ROUGHNESS = 0.17;
	SPECULAR = 0.6;
	ALPHA = mix(0.42, 0.9, g);
	NORMAL = normalize(n + (VIEW_MATRIX * vec4(0.0, 0.3, 0.0, 0.0)).xyz);
}
"
static var _clear_shader: Shader
static var _clear := {}

static func clear_glass(sheen: Color) -> ShaderMaterial:
	var key := sheen.to_html(false)
	if not _clear.has(key):
		if _clear_shader == null:
			_clear_shader = Shader.new()
			_clear_shader.code = CLEAR_CANOPY
		var g := ShaderMaterial.new()
		g.shader = _clear_shader
		g.set_shader_parameter("deep", sheen.darkened(0.78))
		g.set_shader_parameter("sheen", sheen)
		_clear[key] = g
	return _clear[key]


## The cockpit under a jet's canopy (the body `cst`), and the canopy part
## (`canopy`, body()'s return) cleared to `sheen` glass so it shows: a real
## cockpit is what a player sees through the glass from above, the pilot's
## helmet over a dark tub, where opaque glass read as a blue blob. The tub,
## cockpit grey, fills the canopy's lower `floor` over the fuselage top; for
## each seat at z in `seats` (front first) an ejection seat raked back with its
## cushion, guide rails, headbox and the yellow firing handle over it, the
## pilot's shoulders in his nylon flying suit under his harness's webbing, his
## helmet with the visor down and his oxygen mask, and the side consoles by his
## elbows with the throttle; ahead of each seat the black glareshield over the
## instrument panel, the front one carrying the HUD's combiner glass. A
## helicopter's cockpit passes `hud` and `ejection` false: its crew sit in
## armoured crashworthy seats, with no catapult rails, headbox or firing
## handle, wear no oxygen masks, and read their sights off the helmet, not a
## combiner glass. Wrecks
## and burnt hulks keep their old glass and no cockpit.
static func cockpit(k: VehicleModels, p: Node3D, key: String, cst: Array, canopy: Variant, seats: Array, sheen := Color(0.33, 0.37, 0.41), floor_v := 0.3, helmet := Color(0.3, 0.31, 0.28), suit := Color(0.4, 0.42, 0.33), hud := true, ejection := true) -> void:
	if k.wreck or k.burnt or canopy == null:
		return
	k._restyle(canopy, clear_glass(sheen))
	# (clear glass throws next to no shadow, and the cockpit would sit dark in
	# a solid one; a surface of its own shader casting would also cost the
	# model its one shadow proxy)
	k._unshadow(canopy)
	# Everything under the glass sits in the fuselage's own shadow and is seen
	# only through the canopy, close up: none of it casts a shadow (each part
	# cast into the shadow maps is drawn a second time there), and it is made
	# of as few faces as still read through the glass: small fittings as
	# plain blocks, the pilot's rounded kit in a few smooth facets.
	var tub := []
	for s: Array in cst:
		var q := _sp(s)
		tub.append([q[0], q[1], float(q[2]) * 0.9, float(q[3]) * floor_v, q[4], q[5], q[6], q[7]])
	# (the tub's floor and walls are dark under the glass: eight sides round)
	k._unshadow(body(k, p, key + "_tub", tub, "plain_dark", Color(0.2, 0.21, 0.22), 8, 50.0))
	var z_first := float(_sp(cst[0])[0])
	# (the seat's cushions olive drab, the harness's webbing a darker olive)
	var cushion := Color(0.26, 0.27, 0.2)
	var harness := Color(0.17, 0.18, 0.14)
	for i in seats.size():
		var z: float = seats[i]
		var q := st_at(cst, z)
		var x := float(q[7])
		var hc := float(q[1]) + float(q[3]) - 0.2
		# The ejection seat (an ACES II or a Martin-Baker), its back raked 17
		# degrees: a pressed bucket wider than the pilot's shoulders, its back
		# cushion in olive nylon showing round them, the catapult's guide rails
		# standing up its sides, the headbox (the parachute container) behind
		# his head, and the yellow firing handle over it.
		# (One black box read as a crate behind the helmet.)
		var sp := k._pivot(p, Vector3(x, hc - 0.2, z + 0.25))
		sp.rotation = Vector3(0.3, 0, 0)
		# (the bucket and headbox rolled along their top and bottom edges, the
		# ones the light runs along from above; the thin cushion in it a slab)
		k._add(sp, VehicleCab._rolled(Vector3(0.48, 0.6, 0.1), 0.025), "plain_dark", Color(0.11, 0.115, 0.12), Vector3.ZERO, Vector3.ZERO, Vector3.ONE, false)
		k._add(sp, VehicleEquipment._plate(Vector3(0.4, 0.5, 0.05)), "fabric", cushion, Vector3(0, -0.03, -0.07), Vector3.ZERO, Vector3.ONE, false)
		if ejection:
			for s: float in [-1.0, 1.0]:
				# (they stop under the headbox's top: the canopy curves down low
				# over the seat's back corners)
				k._add(sp, VehicleEquipment._plate(Vector3(0.035, 0.5, 0.06)), "steel", null, Vector3(s * 0.225, -0.03, 0.0), Vector3.ZERO, Vector3.ONE, false)
			k._add(sp, VehicleCab._rolled(Vector3(0.32, 0.17, 0.14), 0.035), "plain_dark", Color(0.19, 0.2, 0.17), Vector3(0, 0.219, -0.03), Vector3.ZERO, Vector3.ONE, false)
		else:
			# (a helicopter's armoured seat: its back's headrest pad, padded in
			# the cushion's nylon, where the ejection seat carries its headbox)
			k._add(sp, VehicleEquipment._plate(Vector3(0.26, 0.12, 0.05)), "fabric", cushion, Vector3(0, 0.21, -0.085), Vector3.ZERO, Vector3.ONE, false)
		k._fold(sp)
		if ejection:
			k._add(p, VehicleEquipment._plate(Vector3(0.12, 0.03, 0.035)), "plain", Color(0.72, 0.58, 0.1), Vector3(x, hc + 0.12, z + 0.25), Vector3(0.3, 0, 0), Vector3.ONE, false)
		# The pilot: his shoulders in a sage nylon flying suit, the harness's
		# two olive webbing straps coming off the seat back over them and down
		# his chest; his helmet, its visor down, and the dark rubber oxygen
		# mask over his face, its hose down to the chest connector.
		k._add(p, Res.sphere(0.22, 6), "fabric", suit, Vector3(x, hc - 0.3, z + 0.02), Vector3.ZERO, Vector3(1.0, 0.85, 0.72), false)
		# (his shoulders square across the seat, so the suit shows round his
		# helmet above the cockpit's sill, where the torso alone sank into it)
		k._add(p, Res.sphere(0.2, 6), "fabric", suit, Vector3(x, hc - 0.2, z + 0.03), Vector3.ZERO, Vector3(1.15, 0.38, 0.4), false)
		for s: float in [-1.0, 1.0]:
			var xs := x + s * 0.09
			# (off the seat back, over the top of his shoulder and down his
			# chest, lying on the suit)
			VehicleCloth.strap(k, p, [Vector3(xs, hc - 0.1, z + 0.2), Vector3(x + s * 0.083, hc - 0.118, z - 0.01), Vector3(x + s * 0.07, hc - 0.183, z - 0.12)], 0.045, harness, Vector3.RIGHT, 0.005)
		# (the helmet's shell in a matte finish, as flying helmets are, and off
		# the hull's own paint: a part on a casting surface is drawn into the
		# shadow maps with the rest of that surface)
		k._add(p, Res.sphere(0.135, 8), "plain", helmet, Vector3(x, hc, z - 0.03), Vector3.ZERO, Vector3.ONE, false)
		k._add(p, Res.sphere(0.128, 6), "glass", null, Vector3(x, hc - 0.015, z - 0.08), Vector3.ZERO, Vector3(0.98, 0.6, 0.8), false)
		# (a helicopter's crew fly too low to need oxygen: no mask or hose
		# under the visor, as rotary crews fly)
		if ejection:
			k._add(p, Res.sphere(0.05, 4), "rubber", Color(0.2, 0.21, 0.19), Vector3(x, hc - 0.1, z - 0.15), Vector3(-0.4, 0, 0), Vector3(0.95, 1.1, 0.9), false)
			# (the hose's ends are buried in the mask and the connector)
			VehicleFrames.tube(k, p, Vector3(x + 0.02, hc - 0.13, z - 0.16), Vector3(x + 0.07, hc - 0.23, z - 0.13), 0.016, "rubber", Color(0.2, 0.21, 0.19), 4, false, -1.0, 0)
		# The side consoles either side of his seat, from his hips to the
		# panel, under his elbows, in a lighter grey than the tub, the
		# throttle's grip on the left one.
		var qs := st_at(cst, z - 0.2)
		var w := float(qs[2]) * 0.9
		var y_t := float(qs[1]) + float(qs[3]) * floor_v
		for s: float in [-1.0, 1.0]:
			k._add(p, VehicleEquipment._plate(Vector3(w * 0.3, 0.1, 0.5).snappedf(0.005)), "plain_dark", Color(0.17, 0.175, 0.18), Vector3(x + s * w * 0.6, y_t - 0.03, z - 0.22), Vector3.ZERO, Vector3.ONE, false)
		k._add(p, VehicleEquipment._plate(Vector3(0.05, 0.09, 0.07)), "plain_dark", Color(0.09, 0.095, 0.1), Vector3(x - w * 0.6, y_t + 0.065, z - 0.3), Vector3(-0.25, 0, 0), Vector3.ONE, false)
		# the coaming over the panel, low under the glass ahead of the seat
		var zc := maxf(z - 0.62, z_first + 0.22)
		var qc := st_at(cst, zc)
		var hh := float(qc[3])
		var yt := float(qc[1]) + clampf(hh * 0.55, hh * floor_v + 0.04, hh - 0.1)
		# (the glareshield is a matte black moulding, its rear lip rolled
		# toward the pilot: in ribbed gunmetal it read as a radiator grille)
		k._add(p, VehicleCab._rolled(Vector3(float(qc[2]) * 1.1, 0.09, 0.28), 0.03), "plain_dark", Color(0.06, 0.065, 0.07), Vector3(x, yt - 0.045, zc), Vector3.ZERO, Vector3.ONE, false)
		if i == 0 and hud:
			# the HUD: its glass combiner on a dark frame, leaning toward the pilot
			k._add(p, VehicleEquipment._plate(Vector3(0.15, 0.04, 0.08)), "plain_dark", Color(0.1, 0.1, 0.11), Vector3(x, yt + 0.02, zc + 0.06), Vector3.ZERO, Vector3.ONE, false)
			k._box(p, Vector3(0.13, 0.12, 0.008), Vector3(x, yt + 0.09, zc + 0.08), "glass", null, Vector3(0.45, 0, 0), false)


## A strip of paint (a livery stripe, a radome, a walkway) laid over a body
## from z0 to z1, between section angles a0 and a1 (radians: 0 the right side's
## widest point, PI/2 the top, PI the left side), standing `grow` proud. Each
## slice is the arc closed by its chord: a thin convex sliver.
static func stripe(k: VehicleModels, p: Node3D, key: String, st: Array, z0: float, z1: float, a0: float, a1: float, mat: String, col: Variant, grow := 0.006, steps := 6) -> void:
	var kk := "pl_" + key
	var rings := []
	if not _mc.has(kk):
		var zs: Array = [z0]
		for s in st:
			if float(s[0]) > z0 + 0.05 and float(s[0]) < z1 - 0.05:
				zs.append(float(s[0]))
		zs.append(z1)
		for z in zs:
			var q := st_at(st, z)
			var r := PackedVector3Array()
			for i in steps:
				var a := lerpf(a0, a1, float(i) / float(steps - 1))
				var c := cos(a)
				var sn := sin(a)
				var e: float = q[5] if sn >= 0.0 else q[6]
				var px := (float(q[2]) + grow) * signf(c) * pow(absf(c), 2.0 / e)
				var py := (float(q[3] if sn >= 0.0 else q[4]) + grow) * signf(sn) * pow(absf(sn), 2.0 / e)
				r.append(Vector3(float(q[7]) + px, float(q[1]) + py, z))
			rings.append(r)
	k._add(p, skin(rings, kk, 50.0), mat, col, Vector3.ZERO, Vector3.ZERO, Vector3.ONE, false)


## A dark disc just proud of a body's flat end (an intake mouth, a jet pipe):
## the station s shrunk to `inset`, facing -z (dir -1) or +z (dir 1).
static func mouth(k: VehicleModels, p: Node3D, key: String, s: Array, inset: float, dir := -1.0, mat := "plain_dark") -> void:
	var q := _sp(s)
	var a := q.duplicate()
	var b := q.duplicate()
	for j: int in [2, 3, 4]:
		a[j] = float(q[j]) * inset
		b[j] = float(q[j]) * inset
	a[0] = float(q[0]) + dir * 0.012
	b[0] = float(q[0]) - dir * 0.03
	var kk := "pl_" + key
	var rings := []
	if not _mc.has(kk):
		rings = [sec(a if dir < 0.0 else b, 16), sec(b if dir < 0.0 else a, 16)]
	k._add(p, skin(rings, kk, 50.0), mat, null, Vector3.ZERO, Vector3.ZERO, Vector3.ONE, false)


const FOIL := VehicleAirfoils.PROFILE

static func _foil_t(f: float) -> float:
	return VehicleAirfoils.thickness(f)

static func foil(le: Vector3, chord: float, th: float, up: Vector3, f0 := 0.0, f1 := 1.0, cdir := Vector3.BACK) -> PackedVector3Array:
	return VehicleAirfoils.section(le, chord, th, up, f0, f1, cdir)

static func surf(k: VehicleModels, p: Node3D, _key: String, secs: Array, mat: String, col: Variant, hinge := [], mirror := true, crease := 32.0) -> void:
	var cuts := []
	for fraction: float in hinge:
		cuts.append([[fraction], [fraction]] if fraction > 0.0 else [])
	VehicleAirfoils.surface(k, p, secs, mat, col, cuts, mirror, crease)


## Where a surface is at span x: [leading edge, chord, thickness].
static func surf_at(secs: Array, x: float) -> Array:
	return _sec_at(secs, x, Vector3.AXIS_X)


## Where a vertical fin (sections stacked up y, as surf with a vertical span)
## is at height y: [leading edge, chord, thickness].
static func fin_at(secs: Array, y: float) -> Array:
	return _sec_at(secs, y, Vector3.AXIS_Y)


## The section where the leading edges reach s along `axis`, blended from the
## two sections either side of it (past either end, the end section).
static func _sec_at(secs: Array, s: float, axis: int) -> Array:
	for i in secs.size() - 1:
		var a: Array = secs[i]
		var b: Array = secs[i + 1]
		var la: Vector3 = a[0]
		var lb: Vector3 = b[0]
		if s <= lb[axis] or i == secs.size() - 2:
			var t := clampf((s - la[axis]) / maxf(1e-4, lb[axis] - la[axis]), 0.0, 1.0)
			return [la.lerp(lb, t), lerpf(a[1], b[1], t), lerpf(a[2], b[2], t)]
	return secs[0]


## A rod from a to b (radius r at a, r2 at b): struts, probes, gear legs, barrels.
static func rod(k: VehicleModels, p: Node3D, a: Vector3, b: Vector3, r: float, mat: String, col: Variant = null, segs := 8, r2 := -1.0, shadow := true) -> Variant:
	return VehicleFrames.tube(k, p, a, b, r, mat, col, segs, shadow, r2)


# --- engines, glow, propellers -------------------------------------------------------

## The jet exhaust glow (the "Afterburner" node, as on the old jet): a soft
## additive billboard behind each nozzle. Several nozzles share one node.
## It is the hot core of the plume, about the jet pipe's own width: a glow
## `size` across (what the callers ask, from when it stood for a lit
## afterburner) drew a lamp-like orange ball over the whole tail from the
## battle camera, and a jet cruising over a battlefield runs in military
## power, its burner out.
static func glow(k: VehicleModels, p: Node3D, pts: Array, size: float, col := Color(1.0, 0.55, 0.25)) -> void:
	if k.burnt:
		return
	size *= 0.58
	var gm := StandardMaterial3D.new()
	gm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	gm.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	gm.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	gm.albedo_color = col * 0.85
	gm.albedo_texture = Res.puff_mat(true).albedo_texture
	# (the texture's alpha makes it a soft round glow, not a lit square)
	gm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	gm.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	var q := QuadMesh.new()
	q.size = Vector2(size, size)
	var holder: Node3D = p
	if pts.size() > 1:
		var c := Vector3.ZERO
		for v in pts:
			c += v
		c /= pts.size()
		holder = k._pivot(p, c)
		holder.name = "Afterburner"
		var cp: Array = []
		for v in pts:
			cp.append((v as Vector3) - c)
		pts = cp
	for i in pts.size():
		var g := MeshInstance3D.new()
		g.name = "Afterburner" if pts.size() == 1 else "Glow%d" % i
		g.mesh = q
		g.material_override = gm
		g.position = pts[i]
		g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		holder.add_child(g)


## A round jet nozzle at pos facing aft: the outer can, the darker petals ring,
## the black pipe inside. The can is bare metal, as a jet's nozzle is (no
## paint lasts on it), its heat tint a bronze grey, so it reads apart from the
## painted fuselage it ends; wrecks keep their old darkened paint.
static func nozzle(k: VehicleModels, p: Node3D, pos: Vector3, r: float, length: float, col: Color, taper := 0.9) -> void:
	var lip := PackedVector3Array()
	var back := PackedVector3Array()
	for i in 20:
		var angle := TAU * float(i) / 20.0
		lip.append(pos + Vector3(cos(angle) * r * taper, sin(angle) * r * taper, length * 0.5))
		back.append(pos + Vector3(cos(angle) * r, sin(angle) * r, -length * 0.5))
	if k.wreck or k.burnt:
		VehicleAircraft.duct(k, p, lip, back, r * 0.07, "gunmetal_w", col.darkened(0.45), Color(0.09, 0.10, 0.10), 1.0)
	else:
		VehicleAircraft.duct(k, p, lip, back, r * 0.07, "steel", Color(0.36, 0.32, 0.27), Color(0.09, 0.10, 0.10), 1.0)


## One propeller blade along `d` (unit, in the disc plane), twisted from
## pitch p0 at the root to p1 at the tip, tapered, its own mesh.
static func _blade(key: String, d: Vector3, axis: Vector3, r0: float, r1: float, chord: float, p0: float, p1: float, th: float) -> ArrayMesh:
	var kk := "pl_" + key
	if _mc.has(kk):
		return _mc[kk]
	var t := axis.cross(d).normalized()
	var rings := []
	var fr := [0.0, 0.25, 0.55, 0.85, 1.0]
	var cf := [0.55, 1.0, 0.95, 0.72, 0.45]
	for i in fr.size():
		var u: float = fr[i]
		var pa := lerpf(p0, p1, u)
		var cdir := (t * cos(pa) + axis * sin(pa)).normalized()
		var up := d.cross(cdir).normalized()
		var c: float = chord * float(cf[i])
		var le := d * lerpf(r0, r1, u) - cdir * c * 0.35
		rings.append(foil(le, c, th * lerpf(1.6, 0.7, u) * c / chord, up, 0.0, 1.0, cdir))
	return skin(rings, kk, 40.0)


## A propeller at pos: `nb` twisted, tapered blades out to radius r in a
## "Blades" node, a spinner, and a "Blur" disc (unless burnt). By default its
## pivot spins about its local z and goes in k.wheels (the game turns those,
## as the AC-130's props); rot turns the shaft (a tilting proprotor). With
## `as_rotor` it is a k.rotors rotor instead (spinning about its local y, as
## vehicle.gd turns a drone's rotors), on a fixed mount that lays that y along
## the fuselage; its blur starts hidden. A pusher's spinner points aft.
static func prop(k: VehicleModels, p: Node3D, key: String, pos: Vector3, r: float, nb: int, chord: float, spin_r: float, rot := Vector3.ZERO, pusher := false, bcol := Color(0.15, 0.15, 0.15), tipcol = null, as_rotor := false) -> Node3D:
	var pv: Node3D
	if as_rotor:
		var mount := k._pivot(p, pos)
		mount.rotation = Vector3(PI / 2, 0, 0) + rot  # its y now points aft
		pv = k._pivot(mount, Vector3.ZERO)
	else:
		pv = k._pivot(p, pos)
		pv.rotation = rot
	var dz := 1.0 if pusher else -1.0
	# the axis the blades turn about, in the pivot's own space (aft is +z, or +y for a rotor)
	var srot := Vector3(-PI / 2, 0, 0) if as_rotor else Vector3.ZERO
	# the spinner: a pointed cone ahead of the hub
	var sl := spin_r * 2.6
	var sm := VehiclePropellers.spinner(key, spin_r, sl, dz)
	k._add(pv, sm, "paint", bcol.lightened(0.15) if tipcol == null else Color(0.62, 0.62, 0.6), Vector3.ZERO, srot)
	var bl := k._pivot(pv, Vector3.ZERO)
	bl.name = "Blades"
	for i in nb:
		var a := TAU * float(i) / float(nb) + 0.3
		var prof := [0.0, chord * 0.55, 0.25, chord, 0.55, chord * 0.95, 0.85, chord * 0.72, 1.0, chord * 0.45]
		var direction := Vector3(sin(a), cos(a), 0)
		k._add(bl, VehiclePropellers.blade("%s_b%d" % [key, i], direction, spin_r * 0.6, r, prof, 0.9, 0.28, 0.14, dz), "paint", bcol, Vector3.ZERO, srot)
		if tipcol is Color:
			k._add(bl, VehiclePropellers.blade("%s_t%d" % [key, i], direction, r * 0.9, r * 1.004, [0.0, chord * 0.64, 1.0, chord * 0.45], 0.32, 0.28, 0.15, dz), "paint", tipcol, Vector3.ZERO, srot)
	if not k.wreck:
		var disc := MeshInstance3D.new()
		disc.name = "Blur"
		var pm := PlaneMesh.new()
		pm.size = Vector2(r, r) * 2.0
		pm.orientation = PlaneMesh.FACE_Y if as_rotor else PlaneMesh.FACE_Z
		disc.mesh = pm
		# (the disc in the blades' own paint, as the rotors' are)
		disc.material_override = VehiclePropellers.disc_material(nb, spin_r / r, bcol)
		disc.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		disc.visible = not as_rotor
		pv.add_child(disc)
	if as_rotor:
		k.rotors.append(pv)
	else:
		k.wheels.append(pv)
	return pv


# --- stores ------------------------------------------------------------------------

## A pylon under a wing or fuselage: `at` is its top; returns where the store's
## axis hangs (r below the pylon's foot).
static func pylon(k: VehicleModels, p: Node3D, at: Vector3, length: float, h: float, col: Color, r := 0.0) -> Vector3:
	return VehicleAircraft.hardpoint(k, p, at, length, h, col, r)


## A general-purpose bomb (Mk 82 / 84 style) centred at c, or with `guided` a
## laser-guided one (Paveway: seeker and canards ahead, big tail wings).
static func bomb(k: VehicleModels, p: Node3D, c: Vector3, length: float, r: float, guided := false) -> void:
	VehicleAircraft.bomb(k, p, c, length, r, VehicleAircraft.BOMB_LGB if guided else VehicleAircraft.BOMB_GP, OLIVE)


## A rocket pod (LAU-61 style) centred at c: the faired tube with the
## rockets' noses in a dark honeycomb front.
static func rocket_pod(k: VehicleModels, p: Node3D, c: Vector3, length: float, r: float, col := OLIVE) -> void:
	VehicleAircraft.rocket_pod(k, p, c, r, length, "paint", col)


## An air-to-air missile (AIM-9 style) centred at c, `len` long: the seeker
## dome, canards, the warhead's band, tail fins and the launch rail on its
## back (without `rail`, the lugs a rail grips).
static func missile(k: VehicleModels, p: Node3D, c: Vector3, length: float, r: float, col := STORE_GREY, rail := true) -> void:
	VehicleAircraft.missile(k, p, c, length * 0.97, r, col, VehicleAircraft.seeker(length * 0.1, r * 0.42),
		[VehicleAircraft.fin_set(-0.37 * length, -0.29 * length, r * 1.6), VehicleAircraft.fin_set(0.375 * length, 0.485 * length, r * 2.5)],
		Vector2(-0.3 * length, 0.08), Vector3(0.07, 0.07, length * 0.6) if rail else Vector3.ZERO, 0.05 * length)


## An air-to-ground missile (Maverick / Kh-25 style): a fat body, a glass
## seeker dome, long low wings and tail fins, on its adapter rail.
static func agm(k: VehicleModels, p: Node3D, c: Vector3, length: float, r: float, col := STORE_GREY) -> void:
	VehicleAircraft.missile(k, p, c, length, r, col, VehicleAircraft.seeker(length * 0.1, r * 0.62),
		[VehicleAircraft.fin_set(-0.09 * length, 0.33 * length, r * 0.8), VehicleAircraft.fin_set(0.4 * length, 0.5 * length, r)], Vector2.ZERO, Vector3(0.08, 0.06, length * 0.5), 0.0)


## A drop tank centred at c, pointed both ends, with its three tail fins and
## the seams either side of its barrel.
static func drop_tank(k: VehicleModels, p: Node3D, c: Vector3, length: float, r: float, col: Color) -> void:
	var st := [[-0.5 * length, 0, 0, 0, 0], [-0.42 * length, 0, r * 0.5, r * 0.5, r * 0.5], [-0.25 * length, 0, r * 0.92, r * 0.92, r * 0.92], [-0.05 * length, 0, r, r, r],
		[0.15 * length, 0, r, r, r], [0.35 * length, 0, r * 0.75, r * 0.75, r * 0.75], [0.5 * length, 0, r * 0.1, r * 0.1, r * 0.1]]
	VehicleAircraft.pod(k, p, c, st, "aircraft", col, [-0.05 * length, 0.15 * length], VehicleAircraft.POD_TANK, 3)


## A cannon pod (centreline gun pod) centred at c; returns the muzzle.
static func gun_pod(k: VehicleModels, p: Node3D, c: Vector3, length: float, r: float, col: Color) -> Vector3:
	var st := [[-0.5 * length, 0, r * 0.35, r * 0.35, r * 0.35], [-0.38 * length, 0, r * 0.85, r * 0.85, r * 0.85], [-0.2 * length, 0, r, r, r], [0.3 * length, 0, r, r, r], [0.5 * length, 0, r * 0.3, r * 0.3, r * 0.3]]
	body(k, p, "gpod_%.2f_%.2f" % [length, r], st, "aircraft", col, 16, 50.0, c)
	var mz := c + Vector3(0, -r * 0.1, -0.5 * length - 0.35)
	# the barrel out of the pod's nose (its last few centimetres inside it),
	# the muzzle brake on its end
	VehicleWeapons.autocannon(k, p, mz + Vector3(0, 0, 0.425), mz + Vector3(0, 0, -0.025), Vector2(0.035, 0.075), Vector2(0.035, 0.035), Vector2(0.05, 0.085))
	return mz


## Small details: a blade antenna, navigation lights.
static func antenna(k: VehicleModels, p: Node3D, pos: Vector3, h: float, down := false, col := Color(0.2, 0.2, 0.2)) -> void:
	var s := -1.0 if down else 1.0
	k._box(p, Vector3(0.02, h, h * 0.7), pos + Vector3(0, s * h * 0.45, h * 0.15), "paint", col, Vector3(s * 0.45, 0, 0), false)


## Green on the right wingtip, red on the left, as on every aircraft and ship.
static func nav_lights(k: VehicleModels, p: Node3D, right: Vector3, sz := 0.08) -> void:
	var size := Vector3(sz, sz * 0.6, sz * 1.6)
	nav_light(k, p, right, size, 1.0)
	nav_light(k, p, right * Vector3(-1, 1, 1), size, -1.0)


## The red anti-collision beacon on a fin's tip at `tip` (the tip's top
## surface): a flattened dome on its seat, stretched along the tip, the
## light a strike's jets show from above as the helicopters' roof beacons
## do. Not on wrecks.
static func beacon(k: VehicleModels, p: Node3D, tip: Vector3, r := 0.04) -> void:
	if k.wreck or k.burnt:
		return
	VehicleFittings.dome_light(k, p, tip + Vector3(0, r * 0.5, 0), r, Color(0.82, 0.1, 0.07), Vector3(1, 0.7, 1.4))


## An aircraft's position light at `center` (the old lamp box's centre and
## `size`, X outward), green on the right (`side` > 0) and red on the left: a
## teardrop lens standing out of the tip or flank on a dark seat, its colour
## showing from above and ahead as well as abeam, where the road vehicle's
## sidelight it used to be faced only sideways under a visor and read from
## the battle camera as a dark speck. Wrecks keep the old lamp.
static func nav_light(k: VehicleModels, p: Node3D, center: Vector3, size: Vector3, side: float) -> void:
	if k.wreck or k.burnt:
		VehicleFittings.nav_light(k, p, center, size, side)
		return
	var s := 1.0 if side >= 0.0 else -1.0
	var r := snappedf(clampf(size.z * 0.55, 0.045, 0.08), 0.005)
	k._box(p, Vector3(r * 0.9, r * 0.9, r * 2.4), center, "metal_dark", null, Vector3.ZERO, false)
	var col := Color(0.12, 0.74, 0.36) if s > 0.0 else Color(0.86, 0.1, 0.07)
	k._add(p, Res.sphere(r, 10), "signal_lens", col, center + Vector3(s * r * 0.45, r * 0.12, 0), Vector3.ZERO, Vector3(0.85, 0.7, 1.45), false)


## The side's mark painted across both wings' upper skins as a tip band, in
## the side's mark colour (VehicleModels._mark_col) and the airframe's own
## paint, so it weathers with the wing. Gone with the paint on a wreck.
## No air force paints a side's chevron a metre from its own roundel or star
## (two badges on one wing), but crews in a coalition war paint
## identification bands across the wing tips, where they frame the
## silhouette from above. The band runs the tip's whole chord just inboard
## of the navigation light, `s` x 0.5 wide (at least 0.22 m: wider, it read
## from the battle camera as a painted wingtip rather than a band), wherever the
## caller's span `_x` (the old mark's) lay. The blue side's band is notched
## into a chevron on its inboard edge, the red side's straight, so the sides
## differ in shape as well as colour. It is laid in strips down the chord,
## so it follows the airfoil's curve and takes the skin's light, where one
## flat polygon over the crest showed a crease of its own.
static func wing_marks(k: VehicleModels, p: Node3D, team: int, secs: Array, _x: float, s: float) -> void:
	if k.wreck or team < 0:
		return
	var tip: float = (secs[secs.size() - 1][0] as Vector3).x
	var bw := maxf(s * 0.5, 0.22)
	var x1 := tip - clampf(tip * 0.035, 0.1, 0.3)
	var x0 := x1 - bw
	var w0 := surf_at(secs, x0)
	var w1 := surf_at(secs, x1)
	var le0: Vector3 = w0[0]
	var notch := 0.45 if team == 0 else 0.0
	# rows down the chord, each a quad from the inboard edge (notched at mid
	# chord for the chevron) to the outboard one
	var rows := 8
	# (`e` grows the outline by that much all round: the edge line under it,
	# in `n` rows)
	var edge := func(i: int, e: float, n: int) -> Array:
		var t := float(i) / float(n)
		var u := notch * (1.0 - absf(t * 2.0 - 1.0))
		var xa := lerpf(x0, x1, u) - e
		var wa := surf_at(secs, xa)
		var wb := w1 if e == 0.0 else surf_at(secs, x1 + e)
		var fa := lerpf(0.06 - e / float(wa[1]), 0.9 + e / float(wa[1]), t)
		var fb := lerpf(0.06 - e / float(wb[1]), 0.9 + e / float(wb[1]), t)
		var a := Vector3(xa, 0.0, (wa[0] as Vector3).z + float(wa[1]) * fa)
		var b := Vector3(x1 + e, 0.0, (wb[0] as Vector3).z + float(wb[1]) * fb)
		return [a, b]
	var at := Vector3(x0, le0.y, le0.z)
	# Identification bands are masked and sprayed: where the band meets the
	# camouflage the overspray and the masking tape's line leave a thin dark
	# edge, which frames the band from above as a painted mark and keeps a
	# light band from reading as a lit strip on the wing: a line 2.5 cm wide
	# all round it in the band's colour darkened, under the band (in half the
	# rows: only its rim shows, and the paint's subdivision keeps it on the
	# skin's curve).
	var col := VehicleModels._mark_col(team, true)
	var line := col.darkened(0.55)
	for sd: float in [-1.0, 1.0]:
		var layers := []
		for e: float in [0.025, 0.0]:
			var n := rows >> 1 if e > 0.0 else rows
			var tris := PackedVector2Array()
			var prev: Array = edge.call(0, e, n)
			for i in range(1, n + 1):
				var cur: Array = edge.call(i, e, n)
				var q := []
				for v: Vector3 in [prev[0], prev[1], cur[1], cur[0]]:
					# (the face's x runs to the right and its y forward: the left
					# wing's band is the right's mirrored)
					q.append(Vector2((v.x - at.x) * sd, at.z - v.z))
				tris.append_array([q[0], q[1], q[2], q[0], q[2], q[3]])
				prev = cur
			layers.append([tris, line if e > 0.0 else col])
		VehicleAircraft.paint(k, p, VehicleAircraft.face(Vector3(sd * at.x, at.y, at.z), Vector3.UP, Vector3.RIGHT, wing_skin(secs, 1.0)), layers, "aircraft", 1)


# --- paint: insignia, numbers, panel lines, soot ------------------------------------

## A lifting surface's skin on top (face 1) or underneath (-1): a point moved
## up or down onto the airfoil at its span and chord (secs as surf takes
## them; points on the left wing find the right wing's sections).
static func wing_skin(secs: Array, face: float) -> Callable:
	return func(q: Vector3) -> Vector3:
		var w := surf_at(secs, absf(q.x))
		var le: Vector3 = w[0]
		var f := clampf((q.z - le.z) / float(w[1]), 0.0, 1.0)
		return Vector3(q.x, le.y + face * _foil_t(f) * float(w[2]) * 0.5, q.z)


## A fin's skin (sections stacked up y, as surf takes a fin's) on its right
## (side 1) or left (-1) face.
static func fin_skin(secs: Array, side: float) -> Callable:
	return func(q: Vector3) -> Vector3:
		var w := fin_at(secs, q.y)
		var le: Vector3 = w[0]
		var f := clampf((q.z - le.z) / float(w[1]), 0.0, 1.0)
		return Vector3(le.x + side * _foil_t(f) * float(w[2]) * 0.5, q.y, q.z)


## A body's flank on the right (side 1) or left (-1): a point moved across
## onto the skin at its station and height.
static func side_skin(st: Array, side: float) -> Callable:
	return func(q: Vector3) -> Vector3:
		var s := st_at(st, q.z)
		return Vector3(float(s[7]) + side * VmGunship._half_w(s, q.y), q.y, q.z)


## The national insignia (VehicleAircraft.INSIGNIA_*) `r` across on the
## wings at span x, chord fraction f: a US aircraft's on top of the left wing
## and under the right, as the USAF paints them; anyone else's above and
## below both. Upright toward the nose, seen from above or below.
static func wing_insignia(k: VehicleModels, p: Node3D, secs: Array, x: float, f: float, r: float, style: int, dark := Color(0.2, 0.21, 0.22), light := Color(0.6, 0.62, 0.62)) -> void:
	var w := surf_at(secs, x)
	var le: Vector3 = w[0]
	var layers := VehicleAircraft.insignia(style, r, dark, light)
	for sd: float in [-1.0, 1.0]:
		for face: float in [1.0, -1.0]:
			if style == VehicleAircraft.INSIGNIA_US and (sd > 0.0) == (face > 0.0):
				continue
			var at := Vector3(sd * x, le.y, le.z + float(w[1]) * f)
			VehicleAircraft.paint(k, p, VehicleAircraft.face(at, Vector3.UP * face, Vector3.RIGHT * face, wing_skin(secs, face)), layers, "aircraft", 1 if style == VehicleAircraft.INSIGNIA_STAR else 0)


## A bort number, modex or serial's figures for this airframe: `fixed` for
## scenery and wrecks (one look per kind), otherwise `digits` figures drawn
## from the kit seed (`salt` keeps a type's numbers apart), from `lo` up: a
## strike's jets are different airframes and never carry one number, as two
## neighbours stamped from one mould did.
static func number(k: VehicleModels, fixed: String, digits: int, lo := 1, salt := 0) -> String:
	if k.kit_seed < 0:
		return fixed
	var span := maxi(1, int(pow(10.0, float(digits))) - lo)
	var n := lo + absi((k.kit_seed + salt) * 7919 + 4099) % span
	return str(n).pad_zeros(digits)


## Painted lettering (a serial, a bort number, a registration) `h` tall on
## both flanks of a body, centred at height y and station z, reading from
## nose to tail as each side is seen. `edge` > 0 lays the same strokes that
## much wider underneath in `edge_col`: a Russian bort number's outline.
static func side_text(k: VehicleModels, p: Node3D, st: Array, text: String, z: float, y: float, h: float, col: Color, edge := 0.0, edge_col := Color.WHITE, style := "tail") -> void:
	var layers: Array = []
	if edge > 0.0:
		layers.append([VehicleAircraft.lettering(text, h, style, edge), edge_col])
	layers.append([VehicleAircraft.lettering(text, h, style), col])
	for sd: float in [-1.0, 1.0]:
		var s := st_at(st, z)
		var at := Vector3(float(s[7]) + sd * float(s[2]), y, z)
		VehicleAircraft.paint(k, p, VehicleAircraft.face(at, Vector3(sd, 0, 0), Vector3(0, 0, -sd), side_skin(st, sd)), layers)


## The insignia (VehicleAircraft.INSIGNIA_*) `r` across on both flanks of a
## body at station z, height y.
static func side_insignia(k: VehicleModels, p: Node3D, st: Array, z: float, y: float, r: float, style: int, dark := Color(0.2, 0.21, 0.22), light := Color(0.6, 0.62, 0.62)) -> void:
	var layers := VehicleAircraft.insignia(style, r, dark, light)
	for sd: float in [-1.0, 1.0]:
		var s := st_at(st, z)
		var at := Vector3(float(s[7]) + sd * float(s[2]), y, z)
		VehicleAircraft.paint(k, p, VehicleAircraft.face(at, Vector3(sd, 0, 0), Vector3(0, 0, -sd), side_skin(st, sd)), layers, "aircraft", 2)


## The insignia or a number on both faces of a fin (sections as surf takes
## them) at height y, station z: `layers` from VehicleAircraft.insignia or a
## [lettering, colour] list. `mirror` paints the twin fin across x = 0 too.
static func fin_paint(k: VehicleModels, p: Node3D, secs: Array, layers: Array, z: float, y: float, mirror := false) -> void:
	var fins: Array = [secs]
	if mirror:
		var left: Array = []
		for q: Array in secs:
			var le: Vector3 = q[0]
			left.append([Vector3(-le.x, le.y, le.z), q[1], q[2]])
		fins.append(left)
	for fin: Array in fins:
		for sd: float in [-1.0, 1.0]:
			var w := fin_at(fin, y)
			var le: Vector3 = w[0]
			VehicleAircraft.paint(k, p, VehicleAircraft.face(Vector3(le.x, y, z), Vector3(sd, 0, 0), Vector3(0, 0, -sd), fin_skin(fin, sd)), layers)


## Panel joints over the top of a wing, both sides, in `col` (the paint
## darkened: grime holds in the joints): chordwise joints at the spans in xs,
## from just behind the leading edge back to chord fraction f1 (the hinge
## line; the control surfaces have their own gap), and spanwise along the
## spars at the chord fractions in fs from span x0 to x1. Lines `width` wide.
static func wing_lines(k: VehicleModels, p: Node3D, secs: Array, xs: Array, fs: Array, x0: float, x1: float, f1: float, col: Color, width := 0.022) -> void:
	for sd: float in [-1.0, 1.0]:
		var polys: Array = []
		for x: float in xs:
			var w := surf_at(secs, x)
			var le: Vector3 = w[0]
			var line: Array = []
			for i in 7:
				line.append(Vector2(x, -(le.z + lerpf(0.04, f1, float(i) / 6.0) * float(w[1]))))
			polys.append(line)
		for f: float in fs:
			var line: Array = []
			for i in 5:
				var x := lerpf(x0, x1, float(i) / 4.0)
				var w := surf_at(secs, x)
				var le: Vector3 = w[0]
				line.append(Vector2(x, -(le.z + f * float(w[1]))))
			polys.append(line)
		var mirrored: Array = []
		for line: Array in polys:
			var m: Array = []
			for q: Vector2 in line:
				m.append(Vector2(q.x * sd, q.y))
			mirrored.append(m)
		var root := surf_at(secs, x0)
		VehicleAircraft.paint(k, p, VehicleAircraft.face(Vector3(0, (root[0] as Vector3).y, 0), Vector3.UP, Vector3.RIGHT, wing_skin(secs, 1.0)), [[VehicleAircraft.lines(mirrored, width), col]])


## Heat and soot round a jet pipe: the body's paint (mat, col) darkening
## over the last `len` metres ahead of the nozzle at z1, in three bands each
## darker (VehicleAircraft.SOOT) and a little prouder than the one it
## overlaps.
static func pipe_soot(k: VehicleModels, p: Node3D, key: String, st: Array, z1: float, length: float, mat: String, col: Color) -> void:
	for i in 3:
		var z0 := z1 - length * (1.0 - 0.3 * float(i))
		var d: float = VehicleAircraft.SOOT[i]
		stripe(k, p, "%s_soot%d" % [key, i], st, z0, z1, -PI, PI, mat, Color(col.r * d, col.g * d, col.b * d), 0.003 + 0.002 * float(i), 14)


# --- A-143 Buzzard ------------------------------------------------------------------

## A-143 Buzzard (Aero L-159 ALCA): a long sharp nose, a single bubble canopy,
## semicircular intakes on the fuselage sides behind it, a tapered low wing
## with tip tanks, a tall swept fin with a dorsal fillet, one jet pipe. Seven
## pylons: the 20 mm gun pod on the centreline, bombs, rocket pods and
## Sidewinders under the wings. AAF green-grey.
static func _buzzard(k: VehicleModels, team: int) -> void:
	var m := k.root
	var c := AAF
	var A := "aircraft"
	var st := [
		[-6.36, 1.0, 0.0, 0.0, 0.0],
		[-6.15, 1.0, 0.07, 0.07, 0.07],
		[-5.7, 1.0, 0.19, 0.19, 0.19],
		[-5.0, 1.0, 0.32, 0.33, 0.32],
		[-4.2, 1.0, 0.43, 0.45, 0.43, 2.1, 2.3],
		[-3.4, 1.0, 0.51, 0.55, 0.51, 2.2, 2.5],
		[-2.4, 1.0, 0.58, 0.62, 0.57, 2.3, 2.6],
		[-1.2, 1.0, 0.68, 0.69, 0.61, 2.5, 2.6],
		[0.4, 1.0, 0.7, 0.7, 0.61, 2.5, 2.6],
		[2.0, 1.03, 0.6, 0.62, 0.55, 2.3, 2.4],
		[3.6, 1.07, 0.46, 0.52, 0.44],
		[5.0, 1.1, 0.38, 0.42, 0.36],
		[6.0, 1.12, 0.33, 0.35, 0.32],
		[6.36, 1.12, 0.3, 0.31, 0.29],
	]
	body(k, m, "buz_fus", st, A, c)
	# the radome a shade darker, a joint band behind it
	band(k, m, "buz_rjoint", st, -4.6, 0.03, 0.006, A, c.darkened(0.25))
	band(k, m, "buz_tjoint", st, 3.0, 0.03, 0.005, A, c.darkened(0.2))
	joints(k, m, "buz", st, [-3.6, -1.0, 0.9, 2.1, 4.7], A, c)
	# dorsal spine from the canopy to the fin
	body(k, m, "buz_spine", [[-1.3, 1.42, 0.34, 0.4, 0.1], [-0.4, 1.44, 0.33, 0.37, 0.1], [1.6, 1.45, 0.25, 0.3, 0.1], [3.6, 1.45, 0.14, 0.19, 0.1]], A, c, 16)
	# the canopy: windscreen and bubble, its bows
	var cst := [[-3.45, 1.45, 0.3, 0.08, 0.08], [-3.0, 1.45, 0.43, 0.36, 0.08], [-2.4, 1.46, 0.47, 0.54, 0.08], [-1.7, 1.47, 0.46, 0.57, 0.08],
		[-1.0, 1.48, 0.4, 0.46, 0.08], [-0.5, 1.48, 0.27, 0.28, 0.08]]
	# (the tub's floor low, so the pilot sits up in the bubble with his
	# shoulders over the sill, as an L-159's does)
	cockpit(k, m, "buz", cst, body(k, m, "buz_can", cst, "glass", null, 18, 60.0), [-1.98], Color(0.33, 0.37, 0.41), 0.19)
	band(k, m, "buz_bow0", cst, -2.92, 0.07, 0.02, A, c.darkened(0.2), 18)
	band(k, m, "buz_bow1", cst, -1.05, 0.08, 0.02, A, c.darkened(0.2), 18)
	canopy_frame(k, m, "buz_cf", cst, -2.95, -0.75, A, c.darkened(0.2))
	# the intakes: D-shaped mouths standing off the fuselage on splitter plates
	var ist := [[-2.3, 1.06, 0.24, 0.33, 0.33, 2.4, 2.4, 0.84], [-1.9, 1.05, 0.27, 0.36, 0.36, 2.4, 2.4, 0.83], [-1.2, 1.03, 0.24, 0.35, 0.36, 2.4, 2.4, 0.78],
		[-0.2, 1.01, 0.16, 0.32, 0.34, 2.3, 2.3, 0.68], [1.2, 1.0, 0.06, 0.24, 0.26, 2.0, 2.0, 0.6]]
	body2(k, m, "buz_int", ist, A, c, 16)
	for s: float in [-1.0, 1.0]:
		var q := _sp(ist[0])
		q[7] = s * 0.85
		mouth(k, m, "buz_mouth" + ("L" if s < 0.0 else ""), q, 0.8)
		k._box(m, Vector3(0.03, 0.66, 0.6), Vector3(s * 0.6, 1.05, -2.05), A, c.darkened(0.1))
	# the wing: tapered, a little dihedral, flaps and ailerons
	var ws := [[Vector3(0.45, 0.6, -0.7), 3.0, 0.36], [Vector3(2.55, 0.68, -0.3), 2.4, 0.28], [Vector3(4.42, 0.75, 0.02), 1.8, 0.2]]
	surf(k, m, "buz_wing", ws, A, c, [0.74, 0.74])
	# tip tanks with their navigation lights
	var tt := [[-1.3, 0.75, 0, 0, 0, 2, 2, 4.64], [-1.05, 0.75, 0.12, 0.12, 0.12, 2, 2, 4.64], [-0.55, 0.75, 0.22, 0.22, 0.22, 2, 2, 4.64],
		[0.2, 0.75, 0.26, 0.26, 0.26, 2, 2, 4.64], [0.9, 0.75, 0.25, 0.25, 0.25, 2, 2, 4.64], [1.5, 0.75, 0.17, 0.17, 0.17, 2, 2, 4.64], [1.78, 0.75, 0.05, 0.05, 0.05, 2, 2, 4.64]]
	body2(k, m, "buz_tip", tt, A, c, 16)
	nav_lights(k, m, Vector3(4.9, 0.75, -0.3), 0.07)
	# tailplane and fin (rudder, elevators), the dorsal fillet
	surf(k, m, "buz_tail", [[Vector3(0.25, 1.3, 4.35), 1.5, 0.14], [Vector3(2.3, 1.42, 5.0), 0.8, 0.08]], A, c, [0.66])
	surf(k, m, "buz_fin", [[Vector3(0, 1.45, 3.2), 2.5, 0.2], [Vector3(0, 3.6, 5.3), 1.05, 0.1]], A, c, [0.66], false)
	beacon(k, m, Vector3(0, 3.6, 5.62))
	surf(k, m, "buz_fillet", [[Vector3(0, 1.55, 2.0), 1.6, 0.12], [Vector3(0, 1.95, 3.4), 0.5, 0.08]], A, c, [], false)
	k._box(m, Vector3(0.12, 0.08, 0.3), Vector3(0, 3.62, 6.05), A, c.darkened(0.3))
	# the jet pipe
	nozzle(k, m, Vector3(0, 1.12, 6.4), 0.29, 0.22, c, 0.92)
	glow(k, m, [Vector3(0, 1.12, 6.75)], 1.0, Color(0.7, 0.4, 0.22))
	# probes, antennas, the airbrakes under the belly
	VehicleAircraft.pitot(k, m, Vector3(0, 1.0, -6.3), Vector3(0, 1.0, -6.95), 0.03, "gunmetal_w", null)
	antenna(k, m, Vector3(0, 1.74, 0.9), 0.28)
	antenna(k, m, Vector3(0, 0.38, -1.4), 0.22, true)
	for s: float in [-1.0, 1.0]:
		k._box(m, Vector3(0.36, 0.02, 0.9), Vector3(s * 0.32, 0.42, 1.0), A, c.darkened(0.15), Vector3(0, 0, s * 0.2), false)
	# stores: gun pod on the centreline; bombs, rocket pods, Sidewinders
	var gc := pylon(k, m, Vector3(0, 0.45, 0.2), 1.4, 0.12, c, 0.2)
	var mz := gun_pod(k, m, gc, 2.5, 0.2, c.darkened(0.1))
	k.mg_tip = k._tip(m, mz + Vector3(0, 0, -0.05))
	k.gun_tip = k.mg_tip
	for sd: float in [-1.0, 1.0]:
		for x: float in [1.5, 2.5, 3.45]:
			var w := surf_at(ws, x)
			var le: Vector3 = w[0]
			var at := Vector3(sd * x, le.y - float(w[2]) * 0.3, le.z + float(w[1]) * 0.42)
			if x < 2.0:
				bomb(k, m, pylon(k, m, at, 1.2, 0.22, c, 0.14), 2.2, 0.14)
			elif x < 3.0:
				rocket_pod(k, m, pylon(k, m, at, 1.2, 0.2, c, 0.2), 2.0, 0.2)
			else:
				missile(k, m, pylon(k, m, at, 0.9, 0.12, c, 0.1), 2.85, 0.064)
	# national markings
	wing_marks(k, m, team, ws, 3.3, 0.6)
	for s: float in [-1.0, 1.0]:
		# (on the tail cone's upper flank, laid on the skin 6 mm proud: a flat
		# mark at mid-flank stood off the narrowing cone and lay on its shaded
		# lower half, which from above merged with the ground beside the
		# fuselage and left the mark floating outside its outline)
		var fl := side_skin(st, s)
		var sd: float = s
		k._team_mark(m, team, Vector3(s * 0.47, 1.28, 3.35), Vector3(0.02, 0.3, 0.3), func(q: Vector3) -> Vector3: return (fl.call(q) as Vector3) + Vector3(sd * 0.006, 0, 0))
	# the AAF's paint: roundels above and below the wings and on the fin, the
	# serial on the nose, panel joints over the wings, the tail cone sooted
	# ahead of the jet pipe
	wing_insignia(k, m, ws, 2.0, 0.45, 0.42, VehicleAircraft.INSIGNIA_ROUNDEL, AAF_DARK, AAF_LIGHT)
	fin_paint(k, m, [[Vector3(0, 1.45, 3.2), 2.5, 0.2], [Vector3(0, 3.6, 5.3), 1.05, 0.1]], VehicleAircraft.insignia(VehicleAircraft.INSIGNIA_ROUNDEL, 0.3, AAF_DARK, AAF_LIGHT), 5.05, 2.75)
	side_text(k, m, st, "60" + number(k, "64", 2, 10, 1), -4.3, 0.98, 0.24, AAF_DARK)
	wing_lines(k, m, ws, [1.35, 2.55, 3.6], [0.14, 0.6], 0.62, 4.3, 0.72, c.darkened(0.24), 0.02)
	pipe_soot(k, m, "buz", st, 6.36, 1.3, A, c)


# --- A-149 Gryphon ------------------------------------------------------------------

## A-149 Gryphon (Saab JAS 39 Gripen): a slim fuselage with a long radome,
## a one-piece bubble canopy over a dorsal spine, D-shaped intakes with the
## close-coupled canards on their shoulders, a cranked delta wing with
## elevons, one tall fin, one afterburning engine. Sidewinders on the tips,
## laser-guided bombs and Mavericks under the wings, a centreline tank, the
## 27 mm gun low on the left. AAF green-grey.
static func _gryphon(k: VehicleModels, team: int) -> void:
	var m := k.root
	var c := AAF
	var A := "aircraft"
	var st := [
		[-6.8, 0.96, 0.0, 0.0, 0.0],
		[-6.5, 0.96, 0.1, 0.1, 0.1],
		[-5.9, 0.97, 0.25, 0.26, 0.25],
		[-5.0, 0.99, 0.39, 0.41, 0.39],
		[-4.3, 1.0, 0.46, 0.5, 0.46, 2.1, 2.4],
		[-3.4, 1.0, 0.52, 0.56, 0.52, 2.2, 2.6],
		[-2.4, 1.0, 0.6, 0.6, 0.55, 2.4, 2.6],
		[-1.0, 1.0, 0.8, 0.62, 0.55, 2.8, 2.6],
		[1.0, 1.0, 0.82, 0.6, 0.52, 2.8, 2.6],
		[3.0, 1.02, 0.7, 0.56, 0.5, 2.6, 2.4],
		[5.0, 1.04, 0.56, 0.5, 0.48],
		[6.2, 1.05, 0.48, 0.47, 0.46],
		[6.6, 1.05, 0.46, 0.46, 0.45],
	]
	body(k, m, "gry_fus", st, A, c)
	stripe(k, m, "gry_rad", st, -6.8, -5.05, -PI, PI, A, c.darkened(0.18), 0.004, 20)
	band(k, m, "gry_tjoint", st, 4.4, 0.03, 0.005, A, c.darkened(0.2))
	joints(k, m, "gry", st, [-4.2, -2.3, 0.4, 2.5, 5.7], A, c)
	body(k, m, "gry_spine", [[-2.3, 1.42, 0.36, 0.36, 0.1], [-1.0, 1.44, 0.34, 0.34, 0.1], [1.5, 1.44, 0.28, 0.3, 0.1], [3.5, 1.44, 0.18, 0.22, 0.1], [5.2, 1.42, 0.08, 0.1, 0.1]], A, c, 16)
	var cst := [[-4.55, 1.42, 0.28, 0.06, 0.06], [-4.0, 1.42, 0.4, 0.33, 0.06], [-3.4, 1.43, 0.44, 0.49, 0.06], [-2.7, 1.44, 0.42, 0.47, 0.06],
		[-2.1, 1.45, 0.34, 0.33, 0.06], [-1.7, 1.45, 0.2, 0.17, 0.06]]
	# (the tub's floor low, so the pilot's shoulders show in the bubble, as a
	# Gripen's do)
	cockpit(k, m, "gry", cst, body(k, m, "gry_can", cst, "glass", null, 18, 60.0), [-2.95], Color(0.33, 0.37, 0.41), 0.19)
	band(k, m, "gry_bow0", cst, -3.95, 0.07, 0.018, A, c.darkened(0.2), 18)
	band(k, m, "gry_bow1", cst, -2.15, 0.07, 0.018, A, c.darkened(0.2), 18)
	canopy_frame(k, m, "gry_cf", cst, -3.95, -1.85, A, c.darkened(0.2))
	# D-shaped intakes on splitter plates, the canards on their shoulders
	var ist := [[-3.65, 0.95, 0.23, 0.4, 0.38, 2.5, 2.5, 0.78], [-3.2, 0.95, 0.27, 0.42, 0.4, 2.5, 2.5, 0.78], [-2.0, 0.97, 0.25, 0.42, 0.42, 2.5, 2.5, 0.73],
		[-0.6, 1.0, 0.14, 0.36, 0.38, 2.4, 2.4, 0.68], [0.6, 1.0, 0.05, 0.3, 0.3, 2.2, 2.2, 0.66]]
	body2(k, m, "gry_int", ist, A, c, 16)
	for s: float in [-1.0, 1.0]:
		var q := _sp(ist[0])
		q[7] = s * 0.78
		mouth(k, m, "gry_mouth" + ("L" if s < 0.0 else ""), q, 0.8)
		k._box(m, Vector3(0.03, 0.76, 0.55), Vector3(s * 0.535, 0.95, -3.4), A, c.darkened(0.1))
	surf(k, m, "gry_can_w", [[Vector3(0.8, 1.36, -3.15), 1.75, 0.13], [Vector3(2.45, 1.36, -1.75), 0.72, 0.05]], A, c, [])
	# the cranked delta, elevons along its trailing edge
	var ws := [[Vector3(0.75, 0.88, -1.8), 6.4, 0.36], [Vector3(2.4, 0.9, -0.05), 4.45, 0.22], [Vector3(4.0, 0.92, 1.95), 2.3, 0.12]]
	surf(k, m, "gry_wing", ws, A, c, [0.86, 0.8])
	# the dogtooth: a small step in the leading edge
	for s: float in [-1.0, 1.0]:
		k._box(m, Vector3(0.03, 0.08, 0.35), Vector3(s * 2.42, 0.9, 0.08), A, c.darkened(0.2), Vector3.ZERO, false)
	# tip rails with Sidewinders, navigation lights
	for s: float in [-1.0, 1.0]:
		k._box(m, Vector3(0.08, 0.1, 2.3), Vector3(s * 4.06, 0.92, 2.95), A, c)
		missile(k, m, Vector3(s * 4.06, 0.8, 2.6), 2.85, 0.064, STORE_GREY, false)
	nav_lights(k, m, Vector3(4.1, 0.98, 2.0), 0.06)
	# the fin with its rudder, a fairing at the tip
	surf(k, m, "gry_fin", [[Vector3(0, 1.4, 2.1), 3.6, 0.22], [Vector3(0, 3.9, 5.0), 1.3, 0.1]], A, c, [0.72], false)
	beacon(k, m, Vector3(0, 3.9, 5.42))
	k._box(m, Vector3(0.1, 0.1, 0.5), Vector3(0, 3.9, 5.6), A, c.darkened(0.25))
	# the afterburner nozzle, airbrakes on the tail cone
	nozzle(k, m, Vector3(0, 1.05, 6.8), 0.45, 0.4, c, 0.9)
	glow(k, m, [Vector3(0, 1.05, 7.3)], 1.2)
	for s: float in [-1.0, 1.0]:
		k._box(m, Vector3(0.03, 0.42, 0.75), Vector3(s * 0.53, 1.12, 5.4), A, c.darkened(0.15), Vector3(0, s * 0.08, 0), false)
	# probes and antennas, the gun port low on the left
	VehicleAircraft.pitot(k, m, Vector3(0, 0.96, -6.75), Vector3(0, 0.96, -7.3), 0.03, "gunmetal_w", null)
	antenna(k, m, Vector3(0, 1.74, -0.6), 0.25)
	antenna(k, m, Vector3(0, 0.46, 0.2), 0.2, true)
	k._box(m, Vector3(0.06, 0.1, 0.4), Vector3(-0.62, 0.66, -2.2), "plain_dark", null, Vector3(0, 0, 0.5), false)
	k.mg_tip = k._tip(m, Vector3(-0.64, 0.64, -2.45))
	k.gun_tip = k.mg_tip
	# stores: a centreline tank, Paveways inboard, Mavericks outboard
	drop_tank(k, m, pylon(k, m, Vector3(0, 0.5, 0.6), 1.4, 0.16, c, 0.3), 3.6, 0.3, c)
	for sd: float in [-1.0, 1.0]:
		for x: float in [1.55, 3.0]:
			var w := surf_at(ws, x)
			var le: Vector3 = w[0]
			var at := Vector3(sd * x, le.y - float(w[2]) * 0.3, le.z + float(w[1]) * 0.4)
			if x < 2.0:
				bomb(k, m, pylon(k, m, at, 1.3, 0.22, c, 0.16), 2.4, 0.16, true)
			else:
				agm(k, m, pylon(k, m, at, 1.1, 0.16, c, 0.15), 2.4, 0.15)
	wing_marks(k, m, team, ws, 2.9, 0.55)
	for s: float in [-1.0, 1.0]:
		k._team_mark(m, team, Vector3(s * 0.082, 2.6, 4.15), Vector3(0.02, 0.4, 0.4))
	# roundels above and below the wings and on the fin, the big two-digit
	# number on the nose a Gripen wears, panel joints, the tail cone sooted
	wing_insignia(k, m, ws, 1.75, 0.6, 0.4, VehicleAircraft.INSIGNIA_ROUNDEL, AAF_DARK, AAF_LIGHT)
	fin_paint(k, m, [[Vector3(0, 1.4, 2.1), 3.6, 0.22], [Vector3(0, 3.9, 5.0), 1.3, 0.1]], VehicleAircraft.insignia(VehicleAircraft.INSIGNIA_ROUNDEL, 0.27, AAF_DARK, AAF_LIGHT), 5.05, 3.25)
	side_text(k, m, st, number(k, "28", 2, 1, 2), -4.9, 0.97, 0.36, AAF_DARK)
	wing_lines(k, m, ws, [1.6, 2.4, 3.3], [0.12, 0.55], 0.85, 3.9, 0.8, c.darkened(0.24), 0.02)
	pipe_soot(k, m, "gry", st, 6.6, 1.2, A, c)


# --- Caesar BTT ---------------------------------------------------------------------

## Caesar BTT (Cessna TTx): a sleek four-seat composite single, cowled engine
## and three-blade tractor propeller, a big glazed cabin with gull-wing doors,
## a low tapered wing, swept fin, fixed tricycle gear in wheel spats (down,
## wheels on the ground). Civilian white with a stripe.
static func _caesar(k: VehicleModels, _team: int, rng_seed: int) -> void:
	var m := k.root
	var P := "car_paint"
	var c := Color(0.86, 0.86, 0.83)
	var sc: Color = [Color(0.5, 0.12, 0.1), Color(0.16, 0.25, 0.42), Color(0.2, 0.32, 0.25)][absi(rng_seed) % 3]
	var st := [
		[-3.45, 1.32, 0.3, 0.3, 0.28],
		[-3.1, 1.33, 0.45, 0.43, 0.4, 2.2, 2.4],
		[-2.3, 1.35, 0.57, 0.5, 0.49, 2.3, 2.6],
		[-1.5, 1.36, 0.63, 0.55, 0.53, 2.4, 2.6],
		[-0.6, 1.38, 0.66, 0.58, 0.55, 2.4, 2.6],
		[0.6, 1.4, 0.62, 0.56, 0.52, 2.4, 2.5],
		[1.6, 1.47, 0.47, 0.46, 0.4],
		[2.8, 1.56, 0.25, 0.3, 0.22],
		[3.7, 1.62, 0.09, 0.14, 0.09],
		[3.86, 1.63, 0.03, 0.05, 0.03],
	]
	body(k, m, "cae_fus", st, P, c)
	# the livery: a stripe down each flank, a pinstripe above it
	for s: float in [-1.0, 1.0]:
		var a0 := -0.2 if s > 0.0 else PI + 0.02
		stripe(k, m, "cae_str" + ("L" if s < 0.0 else ""), st, -3.4, 3.7, a0, a0 + 0.18, P, sc, 0.005, 5)
		var a1 := 0.06 if s > 0.0 else PI - 0.1
		stripe(k, m, "cae_pin" + ("L" if s < 0.0 else ""), st, -3.0, 3.5, a1, a1 + 0.04, P, sc.lightened(0.15), 0.005, 3)
	# the cabin: a glass house, its pillars and a painted roof
	var cst := [[-1.75, 1.82, 0.4, 0.05, 0.1], [-1.2, 1.84, 0.58, 0.34, 0.1], [-0.4, 1.86, 0.62, 0.42, 0.1], [0.5, 1.86, 0.58, 0.4, 0.1],
		[1.3, 1.86, 0.45, 0.28, 0.1], [2.0, 1.86, 0.25, 0.1, 0.1]]
	body(k, m, "cae_cab", cst, "glass", null, 20, 60.0)
	for i in 3:
		band(k, m, "cae_pil%d" % i, cst, [-1.15, 0.15, 1.2][i], [0.08, 0.1, 0.12][i], 0.012, P, c, 20)
	body(k, m, "cae_roof", [[-1.2, 1.85, 0.32, 0.35, 0.05, 3.0, 2.0], [-0.4, 1.86, 0.46, 0.43, 0.05, 3.0, 2.0], [0.5, 1.86, 0.44, 0.41, 0.05, 3.0, 2.0],
		[1.3, 1.86, 0.34, 0.29, 0.05, 3.0, 2.0], [2.0, 1.86, 0.18, 0.11, 0.05, 3.0, 2.0]], P, c, 20)
	# door seams: the gull-wing doors' front and back edges, traced down the
	# flank as it curves in under the cabin rather than standing straight off it
	for s: float in [-1.0, 1.0]:
		for z: float in [-1.1, 0.9]:
			var flank := _flank(st, z, z, 1.3, 1.8, s)
			var seam := []
			for i in 5:
				seam.append(flank.point(Vector2(0.0, i / 4.0), 0.004))
			VehicleFrames.path(k, m, seam, 0.006, "gunmetal_w", null, 4)
	# cowl inlets and exhaust stacks, the landing light
	for s: float in [-1.0, 1.0]:
		k._box(m, Vector3(0.18, 0.1, 0.04), Vector3(s * 0.2, 1.42, -3.44), "plain_dark", null, Vector3.ZERO, false)
		rod(k, m, Vector3(s * 0.3, 0.92, -2.3), Vector3(s * 0.32, 0.86, -1.95), 0.04, "steel", null, 8)
	# the wing: low, tapered, dihedral, flaps and ailerons, upturned tips
	var ws := [[Vector3(0.55, 0.85, -1.0), 1.75, 0.26], [Vector3(2.7, 1.0, -0.88), 1.4, 0.2], [Vector3(5.3, 1.2, -0.72), 0.98, 0.12]]
	surf(k, m, "cae_wing", ws, P, c, [0.74, 0.74])
	surf(k, m, "cae_wtip", [[Vector3(5.28, 1.2, -0.71), 0.98, 0.12], [Vector3(5.48, 1.32, -0.6), 0.75, 0.06]], P, c, [])
	nav_lights(k, m, Vector3(5.5, 1.32, -0.42), 0.06)
	# tail: the swept fin and the stabiliser
	surf(k, m, "cae_fin", [[Vector3(0, 1.6, 2.0), 1.55, 0.14], [Vector3(0, 2.72, 3.05), 0.8, 0.07]], P, c, [0.66], false)
	surf(k, m, "cae_stab", [[Vector3(0.1, 1.62, 2.85), 1.0, 0.1], [Vector3(1.85, 1.66, 3.2), 0.6, 0.06]], P, c, [0.6])
	stripe(k, m, "cae_finstr", [[2.3, 2.25, 0.07, 0.05, 0.05], [3.4, 2.25, 0.05, 0.05, 0.05]], 2.3, 3.0, -PI, PI, P, sc, 0.0, 3)
	# fixed tricycle gear: a nose leg, spring-steel mains, wheels in spats
	var wr := 0.22
	rod(k, m, Vector3(0, 0.95, -2.45), Vector3(0, wr, -2.55), 0.045, "steel", Color(0.6, 0.6, 0.58), 8)
	for s: float in [-1.0, 1.0, 0.0]:
		var wp := Vector3(s * 1.32, wr, -0.05) if s != 0.0 else Vector3(0, wr, -2.6)
		if s != 0.0:
			rod(k, m, Vector3(s * 0.45, 0.85, -0.1), wp + Vector3(-s * 0.1, 0.05, 0), 0.05, "car_paint", c, 8, 0.04)
		VehicleWheels.pneumatic(k, m, wp, wr, 0.13, "steel", null, "aircraft", false)
		body(k, m, "cae_spat", [[-0.48, 0.0, 0.04, 0.05, 0.04], [-0.35, 0.0, 0.12, 0.17, 0.12], [-0.05, 0.0, 0.15, 0.2, 0.14], [0.25, 0.0, 0.13, 0.17, 0.1], [0.5, 0.02, 0.03, 0.05, 0.03]], P, c, 14, 50.0, wp + Vector3(0, 0.07, 0.02))
	# the propeller: three blades with painted tips, the spinner
	prop(k, m, "cae_prop", Vector3(0, 1.32, -3.55), 0.97, 3, 0.17, 0.17, Vector3.ZERO, false, Color(0.12, 0.12, 0.12), Color(0.75, 0.72, 0.6))
	# antennas on the roof and belly, the pitot under the left wing
	antenna(k, m, Vector3(0, 2.28, 0.6), 0.18, false, Color(0.25, 0.25, 0.25))
	antenna(k, m, Vector3(0, 0.84, 0.4), 0.14, true, Color(0.25, 0.25, 0.25))
	VehicleAircraft.pitot(k, m, Vector3(-3.6, 0.95, -0.6), Vector3(-3.6, 0.95, -1.1), 0.015, "steel", null)
	# the registration down both sides of the tail cone, in the stripe's
	# colour, picked by the seed from the letters the stencil can cut
	var letters := "ACEFHJLPSTU"
	var reg := "C-F"
	for i in 3:
		reg += letters[(absi(rng_seed) / int(pow(11.0, float(i))) + i * 5) % letters.length()]
	side_text(k, m, st, reg, 2.05, 1.5, 0.22, sc.darkened(0.25))


# --- To-201 Shikra ------------------------------------------------------------------

## To-201 Shikra (Su-57 with Su-35 touches): a long chined nose with the IRST
## ball ahead of the bubble canopy, a flat lifting body between two widely
## spaced engine nacelles (the tunnel under it), raked intakes under the
## LEVCONs, a big trapezoid wing, all-moving canted fins and tailplanes on
## tail booms, the sting between the round nozzles. Two-tone CSAT.
static func _shikra(k: VehicleModels, team: int) -> void:
	var m := k.root
	var c := CSAT
	var c2 := Color(0.37, 0.37, 0.34)
	# CSAT's hex camouflage over the airframe, as its armour wears it; the
	# radome, stores and fittings stay in plain paint
	var A := "camo_tank_rebel"
	var st := [
		[-10.05, 1.3, 0.0, 0.0, 0.0],
		[-9.7, 1.31, 0.13, 0.1, 0.09, 1.7, 1.5],
		[-8.7, 1.34, 0.34, 0.28, 0.24, 1.8, 1.5],
		[-7.4, 1.38, 0.52, 0.46, 0.38, 1.9, 1.5],
		[-6.0, 1.4, 0.66, 0.56, 0.46, 2.0, 1.6],
		[-4.6, 1.42, 0.78, 0.56, 0.46, 2.2, 1.8],
		[-3.0, 1.45, 0.95, 0.48, 0.38, 2.4, 2.0],
		[-0.5, 1.5, 1.15, 0.4, 0.3, 2.8, 2.4],
		[3.0, 1.5, 1.15, 0.36, 0.28, 3.0, 2.6],
		[6.0, 1.48, 0.95, 0.3, 0.25, 3.0, 2.6],
		[7.8, 1.45, 0.6, 0.25, 0.22],
		[8.6, 1.42, 0.3, 0.18, 0.15],
	]
	body(k, m, "shk_fus", st, A, c)
	stripe(k, m, "shk_rad", st, -10.05, -8.0, -PI, PI, "aircraft", c2, 0.004, 20)
	joints(k, m, "shk", st, [-6.2, -3.4, 3.4, 6.6], A, c)
	body(k, m, "shk_spine", [[-4.6, 1.85, 0.42, 0.38, 0.1], [-2.5, 1.86, 0.6, 0.26, 0.1, 2.8], [1.0, 1.86, 0.65, 0.2, 0.1, 3.2], [4.0, 1.82, 0.5, 0.14, 0.1, 3.2], [6.0, 1.75, 0.25, 0.08, 0.1]], A, c, 18)
	var cst := [[-7.6, 1.8, 0.3, 0.05, 0.05], [-7.1, 1.82, 0.44, 0.34, 0.05], [-6.3, 1.84, 0.5, 0.55, 0.05], [-5.4, 1.86, 0.48, 0.55, 0.05],
		[-4.6, 1.88, 0.38, 0.38, 0.05], [-4.1, 1.88, 0.22, 0.18, 0.05]]
	# (the Su-57's canopy carries a faint gold coating, as stealthy ones do)
	cockpit(k, m, "shk", cst, body(k, m, "shk_can", cst, "glass", null, 18, 60.0), [-5.7], Color(0.36, 0.3, 0.18), 0.3, Color(0.52, 0.53, 0.5))
	band(k, m, "shk_bow0", cst, -7.05, 0.08, 0.02, A, c2, 18)
	band(k, m, "shk_bow1", cst, -4.75, 0.08, 0.02, A, c2, 18)
	canopy_frame(k, m, "shk_cf", cst, -7.05, -4.35, A, c2)
	k._add(m, Res.sphere(0.14, 12), "glass", null, Vector3(0.22, 1.76, -7.85))
	# the nacelles, raked intakes under the LEVCONs, round Su-35 nozzles
	var nst := [[-3.7, 1.0, 0.5, 0.45, 0.45, 3.0, 3.0, 1.38, 0.5, 0.0], [-3.0, 1.02, 0.54, 0.48, 0.48, 3.0, 3.0, 1.38], [0.0, 1.05, 0.56, 0.5, 0.5, 2.8, 2.8, 1.38],
		[4.0, 1.07, 0.55, 0.5, 0.5, 2.6, 2.6, 1.38], [7.0, 1.08, 0.5, 0.48, 0.48, 2.3, 2.3, 1.38], [8.2, 1.08, 0.48, 0.48, 0.48, 2.0, 2.0, 1.38]]
	body2(k, m, "shk_nac", nst, A, c, 20)
	for s: float in [-1.0, 1.0]:
		var q: Array = _sp(nst[0]) if s > 0.0 else _mx(nst[0])
		mouth(k, m, "shk_mouth" + ("L" if s < 0.0 else ""), q, 0.82)
		nozzle(k, m, Vector3(s * 1.38, 1.08, 8.55), 0.47, 0.7, c, 0.86)
	glow(k, m, [Vector3(-1.38, 1.08, 9.3), Vector3(1.38, 1.08, 9.3)], 1.3)
	# LEVCONs, the wing with ailerons and flaperons
	surf(k, m, "shk_levcon", [[Vector3(0.85, 1.5, -4.9), 2.9, 0.1], [Vector3(2.4, 1.48, -2.3), 0.9, 0.05]], A, c2, [])
	var ws := [[Vector3(1.3, 1.52, -2.4), 7.2, 0.3], [Vector3(3.8, 1.5, 0.25), 4.6, 0.2], [Vector3(7.05, 1.45, 3.65), 1.6, 0.1]]
	surf(k, m, "shk_wing", ws, A, c, [0.8, 0.78])
	# tail booms carrying the all-moving tailplanes; all-moving canted fins
	body2(k, m, "shk_boom", [[3.0, 1.2, 0.0, 0.0, 0.0, 2, 2, 2.05], [3.8, 1.2, 0.15, 0.14, 0.14, 2, 2, 2.05], [8.2, 1.2, 0.15, 0.14, 0.14, 2, 2, 2.05], [9.4, 1.2, 0.04, 0.05, 0.04, 2, 2, 2.05]], A, c, 12)
	surf(k, m, "shk_stab", [[Vector3(2.22, 1.2, 6.0), 3.0, 0.14], [Vector3(4.85, 1.18, 8.0), 1.15, 0.06]], A, c, [])
	surf(k, m, "shk_fin", [[Vector3(1.42, 1.6, 3.9), 2.9, 0.16], [Vector3(2.42, 3.67, 6.0), 1.2, 0.07]], A, c2, [])
	for s: float in [-1.0, 1.0]:
		k._cyl(m, 0.07, 0.07, 0.16, Vector3(s * 1.5, 1.62, 5.2), Vector3(0, 0, s * 0.45), "gunmetal_w", null, 8, false)
	# the sting between the nozzles
	body(k, m, "shk_sting", [[6.5, 1.42, 0.0, 0.0, 0.0], [7.0, 1.42, 0.28, 0.22, 0.22], [9.0, 1.4, 0.26, 0.2, 0.2], [10.0, 1.4, 0.1, 0.09, 0.09]], A, c, 14)
	# the gun at the right wing root, antennas, navigation lights
	k._box(m, Vector3(0.12, 0.05, 0.5), Vector3(1.0, 1.58, -3.3), "plain_dark", null, Vector3.ZERO, false)
	k.mg_tip = k._tip(m, Vector3(1.0, 1.6, -3.6))
	k.gun_tip = k.mg_tip
	antenna(k, m, Vector3(0, 2.07, -2.0), 0.26)
	antenna(k, m, Vector3(0, 1.2, 3.5), 0.2, true)
	nav_lights(k, m, Vector3(7.08, 1.47, 4.4), 0.06)
	# stores: Kh-38s under the nacelles, KAB bombs and R-73s under the wings
	for sd: float in [-1.0, 1.0]:
		agm(k, m, pylon(k, m, Vector3(sd * 1.38, 0.6, 0.6), 1.6, 0.14, c, 0.17), 3.6, 0.17)
		for x: float in [3.4, 5.4]:
			var w := surf_at(ws, x)
			var le: Vector3 = w[0]
			var at := Vector3(sd * x, le.y - float(w[2]) * 0.3, le.z + float(w[1]) * 0.42)
			if x < 4.0:
				bomb(k, m, pylon(k, m, at, 1.6, 0.26, c, 0.2), 3.0, 0.2, true)
			else:
				missile(k, m, pylon(k, m, at, 1.0, 0.14, c, 0.08), 2.9, 0.08)
	wing_marks(k, m, team, ws, 5.9, 0.65)
	for s: float in [-1.0, 1.0]:
		k._team_mark(m, team, Vector3(s * 1.95, 1.08, 2.5), Vector3(0.02, 0.36, 0.36))
	# the paint a Su-57 wears: red stars above and below the wings and on the
	# fins, the bort number red edged white on the nose, panel joints over
	# the wings, the nacelles sooted ahead of the nozzles
	wing_insignia(k, m, ws, 4.3, 0.42, 0.68, VehicleAircraft.INSIGNIA_STAR)
	fin_paint(k, m, [[Vector3(1.42, 1.6, 3.9), 2.9, 0.16], [Vector3(2.42, 3.67, 6.0), 1.2, 0.07]], VehicleAircraft.insignia(VehicleAircraft.INSIGNIA_STAR, 0.4), 5.6, 2.85, true)
	side_text(k, m, st, number(k, "51", 2, 1, 3), -6.6, 1.3, 0.48, VehicleAircraft.STAR_RED, 0.03, VehicleAircraft.STAR_WHITE)
	wing_lines(k, m, ws, [2.4, 3.8, 5.3], [0.14, 0.56], 1.45, 6.9, 0.78, c.darkened(0.24))
	pipe_soot(k, m, "shk_nr", nst, 8.2, 1.7, A, c)
	var nst_l: Array = []
	for q: Array in nst:
		nst_l.append(_mx(q))
	pipe_soot(k, m, "shk_nl", nst_l, 8.2, 1.7, A, c)


# --- To-199 Neophron ----------------------------------------------------------------

## To-199 Neophron (Yak-130, single-seat Yak-131): a slender nose, a bubble
## canopy, the shoulder wing fed by long wing-root extensions, the two engines
## in nacelles under them with raked intakes, a tall swept fin, low
## stabilators. R-73s on the tips; bombs, rocket pods and missiles underwing,
## the twin-cannon pod on the centreline. CSAT.
static func _neophron(k: VehicleModels, team: int) -> void:
	var m := k.root
	var c := CSAT
	# CSAT's hex camouflage over the airframe, as on the Shikra
	var A := "camo_tank_rebel"
	var st := [
		[-5.75, 1.08, 0.0, 0.0, 0.0],
		[-5.5, 1.08, 0.08, 0.08, 0.08],
		[-4.9, 1.1, 0.24, 0.25, 0.23],
		[-4.0, 1.13, 0.38, 0.4, 0.36],
		[-3.0, 1.15, 0.46, 0.5, 0.45, 2.2, 2.4],
		[-1.8, 1.15, 0.5, 0.56, 0.48, 2.3, 2.5],
		[-0.4, 1.17, 0.5, 0.58, 0.46, 2.4, 2.5],
		[1.4, 1.2, 0.46, 0.54, 0.42, 2.4, 2.4],
		[3.2, 1.25, 0.38, 0.45, 0.32],
		[4.6, 1.3, 0.26, 0.32, 0.2],
		[5.6, 1.32, 0.14, 0.18, 0.1],
		[5.75, 1.32, 0.06, 0.08, 0.05],
	]
	body(k, m, "neo_fus", st, A, c)
	stripe(k, m, "neo_rad", st, -5.75, -4.3, -PI, PI, "aircraft", c.darkened(0.2), 0.004, 20)
	band(k, m, "neo_tjoint", st, 3.4, 0.03, 0.005, A, c.darkened(0.2))
	joints(k, m, "neo", st, [-3.4, -0.5, 1.5, 4.6], A, c)
	body(k, m, "neo_spine", [[-1.4, 1.6, 0.3, 0.32, 0.1], [0.0, 1.6, 0.3, 0.28, 0.1], [2.0, 1.6, 0.2, 0.18, 0.1], [3.2, 1.58, 0.1, 0.1, 0.1]], A, c, 14)
	var cst := [[-3.75, 1.6, 0.26, 0.05, 0.05], [-3.3, 1.6, 0.38, 0.32, 0.05], [-2.6, 1.62, 0.42, 0.5, 0.05], [-1.9, 1.63, 0.4, 0.48, 0.05],
		[-1.3, 1.64, 0.32, 0.32, 0.05], [-0.9, 1.64, 0.18, 0.15, 0.05]]
	cockpit(k, m, "neo", cst, body(k, m, "neo_can", cst, "glass", null, 18, 60.0), [-2.55, -1.6], Color(0.33, 0.37, 0.41), 0.3, Color(0.52, 0.53, 0.5))
	band(k, m, "neo_bow0", cst, -3.25, 0.07, 0.018, A, c.darkened(0.2), 18)
	band(k, m, "neo_bow1", cst, -1.35, 0.07, 0.018, A, c.darkened(0.2), 18)
	# (the Yak-130's two cockpits under separate transparencies, a fixed
	# arch between them)
	canopy_frame(k, m, "neo_cf", cst, -3.25, -1.05, A, c.darkened(0.2), [-2.25])
	# engine nacelles under the wing-root extensions, intakes raked back
	var nst := [[-1.7, 0.74, 0.32, 0.35, 0.35, 2.8, 2.8, 0.7, -0.4, 0.0], [-1.2, 0.74, 0.36, 0.38, 0.38, 2.8, 2.8, 0.7], [1.0, 0.74, 0.37, 0.4, 0.4, 2.6, 2.6, 0.68],
		[3.0, 0.76, 0.34, 0.36, 0.36, 2.4, 2.4, 0.64], [3.95, 0.78, 0.3, 0.3, 0.3, 2.2, 2.2, 0.62]]
	body2(k, m, "neo_nac", nst, A, c, 18)
	for s: float in [-1.0, 1.0]:
		var q: Array = _sp(nst[0]) if s > 0.0 else _mx(nst[0])
		mouth(k, m, "neo_mouth" + ("L" if s < 0.0 else ""), q, 0.8)
		nozzle(k, m, Vector3(s * 0.62, 0.78, 4.08), 0.28, 0.26, c, 0.92)
	glow(k, m, [Vector3(-0.62, 0.78, 4.4), Vector3(0.62, 0.78, 4.4)], 0.9, Color(0.7, 0.4, 0.22))
	# LERX into the shoulder wing, the fin and the stabilators
	surf(k, m, "neo_lerx", [[Vector3(0.42, 1.38, -3.3), 3.3, 0.12], [Vector3(1.2, 1.42, -0.75), 0.9, 0.06]], A, c, [])
	var ws := [[Vector3(0.4, 1.5, -0.35), 2.75, 0.3], [Vector3(2.6, 1.44, 0.45), 1.95, 0.2], [Vector3(4.92, 1.36, 1.3), 1.15, 0.12]]
	surf(k, m, "neo_wing", ws, A, c, [0.75, 0.75])
	surf(k, m, "neo_fin", [[Vector3(0, 1.55, 1.9), 2.8, 0.2], [Vector3(0, 3.55, 4.1), 1.05, 0.09]], A, c, [0.7], false)
	beacon(k, m, Vector3(0, 3.55, 4.42))
	surf(k, m, "neo_stab", [[Vector3(0.3, 1.2, 3.55), 1.6, 0.12], [Vector3(2.25, 1.15, 4.35), 0.75, 0.06]], A, c, [])
	# tip rails with R-73s, lights, probes, antennas
	for s: float in [-1.0, 1.0]:
		k._box(m, Vector3(0.08, 0.1, 1.6), Vector3(s * 4.98, 1.36, 1.9), A, c)
		missile(k, m, Vector3(s * 4.98, 1.25, 1.6), 2.9, 0.08, STORE_GREY, false)
	nav_lights(k, m, Vector3(5.0, 1.42, 1.3), 0.06)
	VehicleAircraft.pitot(k, m, Vector3(0, 1.08, -5.7), Vector3(0, 1.08, -6.2), 0.028, "gunmetal_w", null)
	antenna(k, m, Vector3(0, 1.88, 0.4), 0.24)
	antenna(k, m, Vector3(0, 0.72, -2.4), 0.18, true)
	# stores: the gun pod; bombs, B-8 rocket pods and R-73s underwing
	var gc := pylon(k, m, Vector3(0, 0.72, 0.6), 1.3, 0.12, c, 0.2)
	var mz := gun_pod(k, m, gc, 2.4, 0.2, c.darkened(0.1))
	k.mg_tip = k._tip(m, mz + Vector3(0, 0, -0.05))
	k.gun_tip = k.mg_tip
	for sd: float in [-1.0, 1.0]:
		for x: float in [1.7, 2.8, 3.85]:
			var w := surf_at(ws, x)
			var le: Vector3 = w[0]
			var at := Vector3(sd * x, le.y - float(w[2]) * 0.3, le.z + float(w[1]) * 0.42)
			if x < 2.0:
				bomb(k, m, pylon(k, m, at, 1.2, 0.24, c, 0.16), 2.1, 0.16)
			elif x < 3.0:
				rocket_pod(k, m, pylon(k, m, at, 1.2, 0.2, c, 0.26), 2.5, 0.26, Color(0.4, 0.42, 0.38))
			else:
				missile(k, m, pylon(k, m, at, 0.9, 0.14, c, 0.08), 2.9, 0.08)
	wing_marks(k, m, team, ws, 3.6, 0.5)
	for s: float in [-1.0, 1.0]:
		k._team_mark(m, team, Vector3(s * 0.068, 2.9, 3.8), Vector3(0.02, 0.36, 0.36))
	# a Yak-130's paint: red stars above and below the wings and on the fin,
	# the bort number under the cockpit, panel joints, the nacelles sooted
	wing_insignia(k, m, ws, 2.2, 0.45, 0.4, VehicleAircraft.INSIGNIA_STAR)
	fin_paint(k, m, [[Vector3(0, 1.55, 1.9), 2.8, 0.2], [Vector3(0, 3.55, 4.1), 1.05, 0.09]], VehicleAircraft.insignia(VehicleAircraft.INSIGNIA_STAR, 0.3), 3.55, 2.3)
	side_text(k, m, st, number(k, "12", 2, 1, 4), -3.55, 1.1, 0.34, VehicleAircraft.STAR_RED, 0.025, VehicleAircraft.STAR_WHITE)
	wing_lines(k, m, ws, [1.3, 2.6, 3.8], [0.15, 0.6], 0.5, 4.7, 0.75, c.darkened(0.24), 0.02)
	var nst_l: Array = []
	for q: Array in nst:
		nst_l.append(_mx(q))
	pipe_soot(k, m, "neo_nr", nst, 3.95, 1.1, A, c)
	pipe_soot(k, m, "neo_nl", nst_l, 3.95, 1.1, A, c)


# --- MQ-4A Greyhawk -----------------------------------------------------------------

## MQ-4A Greyhawk (MQ-9 Reaper with canards): a slender fuselage with the
## bulbous satellite-dish nose, the sensor ball under it, small canards, a
## long straight high-aspect wing, the Y tail (a V-tail over a ventral fin
## guarding the propeller), the rear pusher turboprop with its intakes and
## exhaust stubs. A Paveway on each of its two pylons. NATO.
static func _greyhawk(k: VehicleModels, team: int) -> void:
	var m := k.root
	var c := NATO.lightened(0.1)
	var A := "aircraft"
	var st := [
		[-5.45, 0.95, 0.0, 0.0, 0.0],
		[-5.32, 0.95, 0.2, 0.22, 0.2],
		[-5.0, 0.97, 0.34, 0.38, 0.32],
		[-4.4, 1.0, 0.43, 0.55, 0.4],
		[-3.6, 1.0, 0.46, 0.6, 0.42],
		[-2.6, 1.0, 0.46, 0.53, 0.43, 2.2, 2.2],
		[-1.2, 1.0, 0.45, 0.47, 0.44, 2.3, 2.3],
		[0.5, 1.0, 0.44, 0.45, 0.44, 2.3, 2.3],
		[2.0, 1.02, 0.4, 0.42, 0.4],
		[3.4, 1.05, 0.32, 0.33, 0.3],
		[4.5, 1.08, 0.21, 0.22, 0.19],
		[5.0, 1.08, 0.15, 0.15, 0.14],
	]
	body(k, m, "gh_fus", st, A, c)
	# the dish housing a shade lighter, its joint line
	stripe(k, m, "gh_dome", st, -5.45, -2.9, -0.35, PI + 0.35, A, c.lightened(0.08), 0.004, 14)
	joints(k, m, "gh", st, [-1.7, 0.4, 2.3, 3.7], A, c)
	# the sensor ball hanging on its neck under the nose, its windows looking forward
	VehicleEquipment.sensor(k, m, Vector3(0, 0.3, -4.3), Vector3.ONE * 0.54, "paint", Color(0.55, 0.56, 0.55), "ball", Vector3(0.14, 0.12, 0.36))
	# canards, the wing with flaps and ailerons
	surf(k, m, "gh_canard", [[Vector3(0.36, 0.95, -3.4), 0.5, 0.06], [Vector3(1.25, 0.97, -3.2), 0.28, 0.03]], A, c, [0.65])
	var ws := [[Vector3(0.35, 1.28, -0.75), 1.35, 0.2], [Vector3(4.6, 1.38, -0.55), 0.95, 0.12], [Vector3(10.0, 1.52, -0.3), 0.5, 0.06]]
	surf(k, m, "gh_wing", ws, A, c, [0.72, 0.72])
	# its joints from above: the spar line, the hinge of the flaps and
	# ailerons, and the breaks between them and between the wing's panels
	wing_lines(k, m, ws, [2.2, 4.6, 7.4], [0.14, 0.7], 0.5, 9.8, 0.97, c.darkened(0.26), 0.02)
	nav_lights(k, m, Vector3(10.0, 1.52, -0.1), 0.05)
	# the Y tail: ruddervators up, the ventral fin down
	surf(k, m, "gh_vtail", [[Vector3(0.12, 1.25, 3.2), 1.05, 0.09], [Vector3(1.8, 2.75, 3.8), 0.55, 0.04]], A, c, [0.68])
	surf(k, m, "gh_ventral", [[Vector3(0, 0.85, 3.3), 1.0, 0.09], [Vector3(0, -0.25, 3.8), 0.6, 0.04]], A, c, [0.68], false)
	# the turboprop: dorsal NACA inlet, ventral scoop, exhaust stubs; the prop
	k._box(m, Vector3(0.22, 0.03, 0.5), Vector3(0, 1.46, 1.4), "plain_dark", null, Vector3(0.08, 0, 0), false)
	var sst := [[1.5, 0.6, 0.15, 0.1, 0.12, 2.5, 2.5, 0, 0.5], [2.1, 0.6, 0.17, 0.11, 0.13, 2.5, 2.5], [3.1, 0.66, 0.1, 0.08, 0.08]]
	body(k, m, "gh_scoop", sst, A, c, 14)
	mouth(k, m, "gh_scoopm", sst[0], 0.7)
	for s: float in [-1.0, 1.0]:
		VehicleAircraft.turbine_exhaust(k, m, Vector3(s * 0.25, 1.02, 3.5), Vector3(s * 0.36, 1.0, 3.9), 0.06, 0.06)
	prop(k, m, "gh_prop", Vector3(0, 1.08, 5.2), 1.08, 3, 0.2, 0.15, Vector3.ZERO, true, Color(0.3, 0.31, 0.32))
	# antennas: the satcom blades, the belly whips
	antenna(k, m, Vector3(0, 1.45, -1.0), 0.22, false, c.darkened(0.4))
	antenna(k, m, Vector3(0, 1.44, 0.6), 0.18, false, c.darkened(0.4))
	antenna(k, m, Vector3(0, 0.56, -1.8), 0.2, true, c.darkened(0.4))
	# two pylons, a Paveway on each
	for sd: float in [-1.0, 1.0]:
		var w := surf_at(ws, 2.9)
		var le: Vector3 = w[0]
		var at := Vector3(sd * 2.9, le.y - float(w[2]) * 0.3, le.z + float(w[1]) * 0.42)
		bomb(k, m, pylon(k, m, at, 0.9, 0.18, c, 0.16), 2.4, 0.16, true)
	k.gun_tip = k._tip(m, Vector3(0, 0.3, -4.6))
	wing_marks(k, m, team, ws, 7.6, 0.45)
	# an MQ-9's few markings: the wing's tail code on the V-tail, the serial
	# small on the rear fuselage, the turboprop's exhaust sooting the flanks
	fin_paint(k, m, [[Vector3(0.12, 1.25, 3.2), 1.05, 0.09], [Vector3(1.8, 2.75, 3.8), 0.55, 0.04]], [[VehicleAircraft.lettering("CH", 0.2, "tail"), c.darkened(0.55)]], 3.62, 1.95, true)
	side_text(k, m, st, "40" + number(k, "11", 2, 1, 5), 2.6, 1.0, 0.12, c.darkened(0.55))
	for s: float in [-1.0, 1.0]:
		VehicleAircraft.paint(k, m, VehicleAircraft.face(Vector3(s * 0.3, 1.0, 3.95), Vector3(s, 0, 0), Vector3.BACK, side_skin(st, s)), VehicleAircraft.soot(0.9, 0.16, A, c), A)


# --- UCAV Sentinel ------------------------------------------------------------------

## UCAV Sentinel (Northrop Grumman X-47B): a tailless cranked-kite flying wing.
## A thick lifting body swept back from a sharp nose to a point at the tail,
## the dorsal caret intake behind the nose, the buried exhaust on top at the
## back, cranked outer wings with elevons. Internal bays. Dark grey.
static func _sentinel(k: VehicleModels, team: int) -> void:
	var m := k.root
	var c := Color(0.3, 0.32, 0.34)
	var A := "aircraft"
	var yc := 0.7
	var st := [
		[-5.8, yc, 0.0, 0.0, 0.0],
		[-5.3, yc, 0.27, 0.14, 0.08, 1.4, 1.6],
		[-4.0, yc, 0.96, 0.5, 0.22, 1.4, 1.6],
		[-2.5, yc, 1.76, 0.7, 0.3, 1.4, 1.6],
		[-1.0, yc, 2.55, 0.72, 0.32, 1.4, 1.6],
		[0.4, yc, 3.3, 0.66, 0.3, 1.4, 1.6],
		[2.6, yc, 3.3, 0.5, 0.25, 1.4, 1.6],
		[4.2, yc, 1.65, 0.3, 0.16, 1.5, 1.6],
		[5.8, yc, 0.0, 0.0, 0.0],
	]
	body(k, m, "sen_body", st, A, c, 28, 34.0)
	# the dorsal intake: a raked hood standing off the hump, its dark mouth
	var ist := [[-3.6, 1.18, 0.5, 0.24, 0.12, 2.6, 2.0, 0.0, -0.6], [-3.2, 1.22, 0.56, 0.26, 0.14, 2.6, 2.0], [-2.0, 1.3, 0.56, 0.24, 0.15, 2.4, 2.0],
		[-0.4, 1.32, 0.32, 0.14, 0.15, 2.2, 2.0], [0.7, 1.3, 0.05, 0.05, 0.1]]
	body(k, m, "sen_hood", ist, A, c, 18)
	mouth(k, m, "sen_mouth", ist[0], 0.78)
	# the exhaust buried in the upper surface at the back
	var est := [[1.4, 1.12, 0.2, 0.08, 0.1, 2.5, 2.5], [2.4, 1.13, 0.48, 0.13, 0.1, 3.0, 2.5], [3.3, 1.1, 0.55, 0.1, 0.1, 3.5, 2.5]]
	body(k, m, "sen_exh", est, A, c, 18)
	# (no exhaust glow: the pipe is buried in the upper surface to hide it)
	mouth(k, m, "sen_pipe", est[2], 0.8, 1.0)
	# the cranked outer wings: elevons, the fold line
	var ws := [[Vector3(2.6, yc, 0.0), 2.75, 0.2], [Vector3(6.0, yc + 0.06, 1.72), 1.9, 0.12], [Vector3(9.46, yc + 0.12, 3.4), 1.0, 0.07]]
	surf(k, m, "sen_wing", ws, A, c, [0.78, 0.74])
	# the outer panels' joints, the elevons' hinge and their split
	wing_lines(k, m, ws, [4.4, 7.4], [0.12, 0.76], 2.75, 9.3, 0.97, c.darkened(0.3), 0.02)
	nav_lights(k, m, Vector3(9.47, yc + 0.12, 3.8), 0.05)
	# body elevons along the inner trailing edges
	for s: float in [-1.0, 1.0]:
		var a := Vector3(s * 3.1, yc, 2.95)
		var b := Vector3(s * 0.9, yc, 4.95)
		var mid := (a + b) * 0.5
		k._box(m, Vector3(0.012, 0.02, a.distance_to(b)), mid + Vector3(0, 0.12, -0.25), "gunmetal_w", null, Vector3(0, atan2(b.x - a.x, b.z - a.z), 0), false)
	# the sensor window under the nose, belly doors, the hook, antennas
	k._box(m, Vector3(0.3, 0.02, 0.4), Vector3(0, yc - 0.12, -4.4), "glass", null, Vector3(0.1, 0, 0), false)
	for s: float in [-1.0, 1.0]:
		k._box(m, Vector3(0.012, 0.02, 2.8), Vector3(s * 0.55, yc - 0.31, -0.6), "gunmetal_w", null, Vector3.ZERO, false)
	k._box(m, Vector3(1.1, 0.02, 0.012), Vector3(0, yc - 0.31, -2.0), "gunmetal_w", null, Vector3.ZERO, false)
	k._box(m, Vector3(1.1, 0.02, 0.012), Vector3(0, yc - 0.31, 0.8), "gunmetal_w", null, Vector3.ZERO, false)
	rod(k, m, Vector3(0, yc - 0.15, 3.2), Vector3(0, yc - 0.25, 4.6), 0.04, "gunmetal_w", null, 6)
	antenna(k, m, Vector3(0, yc - 0.32, -3.0), 0.16, true, c.darkened(0.3))
	# flush satcom and GPS patches on the hump, the refuelling probe door
	k._box(m, Vector3(0.7, 0.02, 0.5), Vector3(0, yc + 0.73, -0.9), "paint", c.lightened(0.12), Vector3.ZERO, false)
	k._box(m, Vector3(0.25, 0.02, 0.25), Vector3(0.5, yc + 0.62, 0.6), "paint", c.lightened(0.12), Vector3.ZERO, false)
	k._box(m, Vector3(0.4, 0.02, 0.9), Vector3(1.1, yc + 0.5, -1.9), A, c.darkened(0.12), Vector3(0, 0, -0.3), false)
	k.gun_tip = k._tip(m, Vector3(0, yc - 0.3, 0.0))
	wing_marks(k, m, team, ws, 7.6, 0.55)
	# the X-47B's low-visibility star-and-bar, dark grey on the grey, on top
	# of the left wing and under the right
	wing_insignia(k, m, ws, 5.0, 0.42, 0.38, VehicleAircraft.INSIGNIA_US, c.darkened(0.4), c.lightened(0.04))


# --- KH-3A Fenghuang ----------------------------------------------------------------

## KH-3A Fenghuang (CASC CH-3A Rainbow): a small canard drone, a rounded
## fuselage with the sensor ball under it, canards up front, the main wing
## at the back with fins at its tips (no central fin), the rear pusher
## propeller, fixed tricycle gear. Four small missiles. CSAT.
## It's a roster vehicle (vehicle.gd), so its propeller is a k.rotors rotor.
static func _fenghuang(k: VehicleModels, team: int) -> void:
	var m := k.root
	var c := CSAT.lightened(0.06)
	var A := "aircraft"
	var st := [
		[-2.75, 0.8, 0.0, 0.0, 0.0],
		[-2.62, 0.8, 0.15, 0.16, 0.15],
		[-2.3, 0.81, 0.25, 0.28, 0.25, 2.3, 2.3],
		[-1.6, 0.83, 0.29, 0.33, 0.3, 2.6, 2.6],
		[0.0, 0.85, 0.3, 0.34, 0.3, 2.7, 2.7],
		[1.4, 0.87, 0.27, 0.3, 0.27, 2.5, 2.5],
		[2.2, 0.88, 0.2, 0.22, 0.18],
		[2.5, 0.88, 0.13, 0.14, 0.12],
	]
	body(k, m, "fen_fus", st, A, c, 18)
	stripe(k, m, "fen_nose", st, -2.75, -2.1, -PI, PI, A, c.darkened(0.25), 0.004, 18)
	joints(k, m, "fen", st, [-1.3, 0.3, 1.7], A, c)
	# canards with elevators; the main wing with ailerons; fins at its tips
	surf(k, m, "fen_canard", [[Vector3(0.2, 0.93, -2.15), 0.56, 0.07], [Vector3(1.3, 0.96, -2.0), 0.36, 0.04]], A, c, [0.65])
	var ws := [[Vector3(0.2, 1.05, 0.55), 0.95, 0.12], [Vector3(4.0, 1.15, 0.85), 0.55, 0.06]]
	surf(k, m, "fen_wing", ws, A, c, [0.72])
	wing_lines(k, m, ws, [1.5, 2.8], [0.15, 0.7], 0.35, 3.9, 0.97, c.darkened(0.26), 0.016)
	surf(k, m, "fen_tipfin", [[Vector3(4.03, 0.8, 0.95), 0.48, 0.05], [Vector3(4.03, 1.15, 0.8), 0.62, 0.06], [Vector3(4.03, 1.62, 1.08), 0.4, 0.04]], A, c, [0.0, 0.62])
	# the engine's air scoop on top, the exhaust, the pusher propeller
	var sst := [[1.0, 1.13, 0.08, 0.06, 0.06, 2.5, 2.5, 0.0, -0.4], [1.4, 1.15, 0.1, 0.07, 0.07], [2.1, 1.1, 0.04, 0.03, 0.04]]
	body(k, m, "fen_scoop", sst, A, c, 12)
	mouth(k, m, "fen_scoopm", sst[0], 0.7)
	rod(k, m, Vector3(0.16, 0.75, 2.1), Vector3(0.24, 0.72, 2.45), 0.035, "gunmetal_w", null, 8)
	prop(k, m, "fen_prop", Vector3(0, 0.88, 2.62), 0.62, 3, 0.12, 0.1, Vector3.ZERO, true, Color(0.2, 0.2, 0.2), null, true)
	# the sensor ball on its neck, one window looking forward
	VehicleEquipment.sensor(k, m, Vector3(0, 0.38, -1.3), Vector3.ONE * 0.32, "paint", Color(0.5, 0.5, 0.48), "ball", Vector3(0.08, 0.07, 0.22), 1)
	# fixed tricycle gear
	rod(k, m, Vector3(0, 0.58, -1.95), Vector3(0, 0.12, -2.0), 0.022, "steel", Color(0.55, 0.55, 0.52), 6)
	k._cyl(m, 0.11, 0.11, 0.06, Vector3(0, 0.11, -2.0), Vector3(0, 0, PI / 2), "rubber", null, 12)
	for s: float in [-1.0, 1.0]:
		rod(k, m, Vector3(s * 0.18, 0.6, 0.5), Vector3(s * 0.72, 0.14, 0.55), 0.025, "steel", Color(0.55, 0.55, 0.52), 6)
		k._cyl(m, 0.13, 0.13, 0.07, Vector3(s * 0.74, 0.13, 0.55), Vector3(0, 0, PI / 2), "rubber", null, 12)
	# antennas: the satcom blade, a whip raked back under the belly
	antenna(k, m, Vector3(0, 1.18, -0.6), 0.14, false, c.darkened(0.4))
	VehicleFittings.antenna(k, m, Vector3(0, 0.55, 0.0), 0.0, Vector3(0, -0.25, 0.3), 0.008, "gunmetal_w", null, "whip")
	# four small missiles, two under each wing
	for sd: float in [-1.0, 1.0]:
		for x: float in [1.3, 2.3]:
			var w := surf_at(ws, x)
			var le: Vector3 = w[0]
			var at := Vector3(sd * x, le.y - float(w[2]) * 0.3, le.z + float(w[1]) * 0.45)
			agm(k, m, pylon(k, m, at, 0.55, 0.1, c, 0.08), 1.4, 0.08)
	k.gun_tip = k._tip(m, Vector3(0, 0.37, -1.48))
	wing_marks(k, m, team, ws, 3.2, 0.35)
	# red stars above and below the wings between the pylons, the airframe
	# number on the nose
	wing_insignia(k, m, ws, 1.8, 0.42, 0.26, VehicleAircraft.INSIGNIA_STAR)
	side_text(k, m, st, number(k, "03", 2, 1, 6), -1.6, 0.86, 0.2, c.darkened(0.6))


# --- Y-32 Xi'an ---------------------------------------------------------------------

## A ducted lift fan set in a wing: the duct's lip ring on the upper surface,
## a k.rotors fan (spinning about y, with "Blades" and a hidden "Blur" disc)
## over a dark well, louvres on the underside.
static func lift_fan(k: VehicleModels, p: Node3D, _key: String, pos: Vector3, r: float, depth: float, col: Color) -> void:
	k._add(p, Res.torus(r * 0.98, r * 1.12), "aircraft", col.darkened(0.2), pos + Vector3(0, 0.01, 0), Vector3.ZERO, Vector3(1, 0.5, 1))
	k._cyl(p, r, r, depth, pos + Vector3(0, -depth * 0.5, 0), Vector3.ZERO, "plain_dark", null, 24, false)
	k._cyl(p, r * 0.98, r * 0.98, 0.02, pos + Vector3(0, -depth - 0.005, 0), Vector3.ZERO, "plain_dark", null, 24, false)
	for i in 6:
		k._box(p, Vector3(r * 1.9 * sqrt(1.0 - pow((i - 2.5) / 3.0, 2.0)), 0.03, 0.1), pos + Vector3(0, -depth - 0.03, (i - 2.5) * r * 0.32), "gunmetal_w", col.darkened(0.3), Vector3(0.5, 0, 0), false)
	var rt := k._pivot(p, pos + Vector3(0, -0.06, 0))
	k._add(rt, Res.sphere(r * 0.22, 12), "gunmetal_w", null, Vector3.ZERO, Vector3.ZERO, Vector3(1, 0.5, 1))
	var bl := k._pivot(rt, Vector3.ZERO)
	bl.name = "Blades"
	for i in 12:
		var a := TAU * float(i) / 12.0
		k._box(bl, Vector3(0.012, 0.05, r * 0.76), Vector3(sin(a) * r * 0.58, -0.02, cos(a) * r * 0.58), "gunmetal_w", null, Vector3(0, a, 0.6), false)
	if not k.burnt:
		var disc := MeshInstance3D.new()
		disc.name = "Blur"
		var pm := PlaneMesh.new()
		pm.size = Vector2(r, r) * 2.0
		disc.mesh = pm
		disc.material_override = VehiclePropellers.disc_material(12, 0.22)
		disc.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		disc.position = Vector3(0, 0.02, 0)
		disc.visible = false
		rt.add_child(disc)
	k.rotors.append(rt)


## Y-32 Xi'an: CSAT's VTOL gunship, a Quinjet-like airframe. A stepped
## Mi-24-style cockpit (the gunner low in front, the pilot above and behind,
## each under his own framed bubble), a chin turret with a twin 23 mm, a deep
## troop cabin with side doors and a rear ramp, wings with big ducted lift
## fans, stub wings with rocket pods and missile racks below them, two
## turbofans with vectoring nozzles high on the back between twin canted
## tails. CSAT.
static func _xian(k: VehicleModels, team: int) -> void:
	var m := k.root
	var c := CSAT
	var c2 := CSAT.darkened(0.16)
	# CSAT's hex camouflage, as the Y-32 wears it
	var A := "camo_tank_rebel"
	var st := [
		[-9.0, 1.55, 0.0, 0.0, 0.0],
		[-8.75, 1.56, 0.2, 0.2, 0.18],
		[-8.1, 1.6, 0.46, 0.44, 0.4, 2.1, 2.2],
		[-7.1, 1.66, 0.68, 0.62, 0.58, 2.3, 2.4],
		[-5.9, 1.78, 0.86, 0.82, 0.74, 2.5, 2.6],
		[-4.6, 1.92, 1.05, 1.05, 0.9, 2.6, 2.8],
		[-3.0, 2.0, 1.25, 1.22, 1.18, 2.8, 3.0],
		[1.0, 2.0, 1.3, 1.25, 1.22, 2.8, 3.0],
		[4.0, 2.15, 1.18, 1.12, 1.0, 2.7, 2.8],
		[6.5, 2.5, 0.88, 0.88, 0.6, 2.5, 2.5],
		[8.4, 2.85, 0.45, 0.5, 0.3],
		[9.0, 2.9, 0.14, 0.2, 0.1],
	]
	body(k, m, "xi_fus", st, A, c, 22)
	stripe(k, m, "xi_nose", st, -9.0, -7.9, -PI, PI, "aircraft", c2, 0.004, 20)
	joints(k, m, "xi", st, [-3.3, 1.2, 3.6, 6.2], A, c)
	# the stepped cockpit: the gunner's bubble low in front, the pilot's above
	var g := [[-7.75, 2.0, 0.3, 0.05, 0.05, 2.6], [-7.3, 2.02, 0.48, 0.32, 0.05, 2.6], [-6.6, 2.06, 0.55, 0.48, 0.05, 2.6], [-6.0, 2.1, 0.52, 0.42, 0.05, 2.6], [-5.6, 2.12, 0.35, 0.2, 0.05, 2.6]]
	var p := [[-5.6, 2.62, 0.35, 0.05, 0.05, 2.6], [-5.1, 2.64, 0.55, 0.36, 0.05, 2.6], [-4.4, 2.68, 0.6, 0.52, 0.05, 2.6], [-3.7, 2.72, 0.56, 0.45, 0.05, 2.6], [-3.2, 2.74, 0.36, 0.22, 0.05, 2.6]]
	# A Hind's two crew sit high in their bubbles, helmet and shoulders above
	# the fuselage's shoulder line, and from above a player looks down through
	# the glass at them: the bubbles stand half a metre clear of the skin, as
	# the real ones do (sunk to a hand's breadth they read as two dark
	# blisters, nobody aboard), and are clear over the gunner and the pilot.
	# Wrecks keep the low opaque bubbles.
	var crew := not (k.wreck or k.burnt)
	var ck := "_c" if crew else ""
	if crew:
		g = [[-7.75, 2.0, 0.3, 0.12, 0.05, 2.6], [-7.3, 2.02, 0.48, 0.5, 0.05, 2.6], [-6.6, 2.06, 0.55, 0.82, 0.05, 2.6], [-6.0, 2.1, 0.52, 0.78, 0.05, 2.6], [-5.6, 2.12, 0.35, 0.6, 0.05, 2.6]]
		p = [[-5.6, 2.62, 0.35, 0.3, 0.05, 2.6], [-5.1, 2.64, 0.55, 0.72, 0.05, 2.6], [-4.4, 2.68, 0.6, 0.82, 0.05, 2.6], [-3.7, 2.72, 0.56, 0.7, 0.05, 2.6], [-3.2, 2.74, 0.36, 0.5, 0.05, 2.6]]
	for cp in [[g, "g", -7.25, -6.0, -6.6], [p, "p", -5.05, -3.75, -4.4]]:
		var cs: Array = cp[0]
		var glass: Variant = body(k, m, "xi_can" + String(cp[1]) + ck, cs, "glass", null, 18, 30.0)
		band(k, m, "xi_bow0" + String(cp[1]) + ck, cs, float(cp[2]), 0.08, 0.02, A, c2, 18)
		band(k, m, "xi_bow1" + String(cp[1]) + ck, cs, float(cp[3]), 0.08, 0.02, A, c2, 18)
		stripe(k, m, "xi_rail" + String(cp[1]) + ck, cs, float(cs[0][0]), float(cs[cs.size() - 1][0]), PI / 2 - 0.04, PI / 2 + 0.04, A, c2, 0.02, 3)
		# (each in an armoured seat, as a Hind's crew sit, no ejection seat;
		# the gunner's sight and the pilot's collimator on their coamings;
		# CSAT's grey helmets, as the Kajman's)
		cockpit(k, m, "xi_pit" + String(cp[1]), cs, glass, [float(cp[4])], Color(0.33, 0.37, 0.41), 0.45, Color(0.52, 0.53, 0.5), Color(0.4, 0.42, 0.33), true, false)
	# the chin turret: a twin 23 mm that traverses
	k.turret = k._pivot(m, Vector3(0, 1.05, -7.2))
	VehicleAircraft.chin_turret(k, k.turret, Vector3(0, -0.05, 0), Vector2(0.36, 0.36), 0.54, Vector3(0, -0.15, -0.3), Vector3(0.36, 0.3, 0.5), A, c2, 0.0, Vector3.ZERO, true, 14)
	for x: float in [-0.09, 0.09]:
		rod(k, k.turret, Vector3(x, -0.15, -0.5), Vector3(x, -0.15, -1.75), 0.04, "gunmetal_w", null, 8, -1.0, false)
		k._cyl(k.turret, 0.055, 0.055, 0.14, Vector3(x, -0.15, -1.7), Vector3(PI / 2, 0, 0), "gunmetal_w", null, 8, false)
	k.mg_tip = k._tip(k.turret, Vector3(0, -0.15, -1.8))
	# troop doors on both sides, hinged at their front edges, a window in each
	# and another aft of it, all fitted to the curved flanks; the rear ramp
	var square := PackedVector2Array([Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)])
	for s: float in [-1.0, 1.0]:
		VehicleDoors.closed(k, m, _flank(st, -2.2, -0.2, 1.1, 2.8, s), square, [Vector2(0.08, 0.2), Vector2(0.08, 0.8)], Vector2(0.85, 0.55), A, c, "light", 2)
		VehicleGlazing.polygon(k, m, _flank(st, -1.45, -0.95, 2.32, 2.68, s), square, false, null, 0.012, 1, 0.012)
		VehicleGlazing.polygon(k, m, _flank(st, 1.55, 2.05, 2.32, 2.68, s), square, false, null, 0.012, 1)
	for a in [-PI / 2 - 0.75, -PI / 2 + 0.75]:
		stripe(k, m, "xi_ramp%.2f" % a, st, 4.2, 7.6, a - 0.02, a + 0.02, "gunmetal_w", null, 0.01, 3)
	stripe(k, m, "xi_rampx", st, 4.18, 4.26, -PI / 2 - 0.75, -PI / 2 + 0.75, "gunmetal_w", null, 0.01, 10)
	# the wings, a lift fan in each, ailerons outboard
	var ws := [[Vector3(1.2, 2.95, -1.6), 5.0, 0.55], [Vector3(5.6, 3.0, -0.2), 3.4, 0.42], [Vector3(8.0, 3.05, 0.5), 2.6, 0.26]]
	surf(k, m, "xi_wing", ws, A, c, [0.0, 0.74])
	# the wing's joints from above: the front spar ahead of the fan, the
	# crank, the aileron's split (none across the fan's ring)
	wing_lines(k, m, ws, [2.6, 5.6, 7.0], [0.12], 1.3, 7.9, 0.97, c.darkened(0.42), 0.024)
	for s: float in [-1.0, 1.0]:
		var w := surf_at(ws, 4.0)
		var le: Vector3 = w[0]
		var fz := le.z + float(w[1]) * 0.45
		lift_fan(k, m, "xi_fan" + ("L" if s < 0.0 else ""), Vector3(s * 4.0, le.y + float(w[2]) * 0.47, fz), 1.2, float(w[2]) * 0.9, c)
		# wingtip pod with the lights
		body(k, m, "xi_tip" + ("L" if s < 0.0 else ""), [[0.2, 3.05, 0.0, 0.0, 0.0, 2, 2, s * 8.05], [0.6, 3.05, 0.14, 0.14, 0.14, 2, 2, s * 8.05], [2.9, 3.05, 0.14, 0.14, 0.14, 2, 2, s * 8.05], [3.4, 3.05, 0.04, 0.04, 0.04, 2, 2, s * 8.05]], A, c2, 10)
	nav_lights(k, m, Vector3(8.06, 3.05, 0.25), 0.07)
	# stub wings below, with their stores
	var sw := [[Vector3(1.2, 1.55, -1.9), 2.0, 0.22], [Vector3(3.4, 1.5, -1.6), 1.5, 0.15]]
	surf(k, m, "xi_stub", sw, A, c, [])
	for sd: float in [-1.0, 1.0]:
		for x: float in [2.1, 3.05]:
			var w := surf_at(sw, x)
			var le: Vector3 = w[0]
			var at := Vector3(sd * x, le.y - float(w[2]) * 0.3, le.z + float(w[1]) * 0.45)
			if x < 2.5:
				rocket_pod(k, m, pylon(k, m, at, 1.0, 0.16, c, 0.26), 2.4, 0.26, Color(0.4, 0.4, 0.36))
			else:
				# four missile tubes packed two by two under the rack plate,
				# held up to it by two strap cradles
				var rc := pylon(k, m, at, 0.9, 0.12, c, 0.0)
				k._box(m, Vector3(0.42, 0.08, 1.4), rc + Vector3(0, -0.03, 0.1), "gunmetal_w")
				for o: Vector2 in [Vector2(-0.09, -0.16), Vector2(0.09, -0.16), Vector2(-0.09, -0.34), Vector2(0.09, -0.34)]:
					VehicleWeapons.launch_tube(k, m, rc + Vector3(o.x, o.y, 0.05), 0.09, 1.7, "paint", Color(0.36, 0.38, 0.3))
				for z: float in [-0.4, 0.5]:
					for side: float in [-0.19, 0.19]:
						k._box(m, Vector3(0.02, 0.37, 0.05), rc + Vector3(side, -0.255, z), "gunmetal_w", null, Vector3.ZERO, false)
					k._box(m, Vector3(0.4, 0.02, 0.05), rc + Vector3(0, -0.44, z), "gunmetal_w", null, Vector3.ZERO, false)
	# twin turbofans high on the back, vectoring nozzles, a fairing between them
	body(k, m, "xi_dorsal", [[0.6, 3.25, 0.0, 0.0, 0.0], [1.4, 3.3, 0.55, 0.3, 0.1], [5.5, 3.3, 0.6, 0.28, 0.1], [7.2, 3.15, 0.2, 0.1, 0.1]], A, c, 16)
	for s: float in [-1.0, 1.0]:
		var nx: float = s * 0.95
		var nst := [[1.2, 3.72, 0.55, 0.55, 0.55, 2.2, 2.2, nx, 0.3], [1.6, 3.72, 0.62, 0.62, 0.6, 2.2, 2.2, nx], [4.0, 3.72, 0.62, 0.62, 0.6, 2.3, 2.3, nx],
			[6.2, 3.7, 0.5, 0.48, 0.48, 2.6, 2.6, nx], [6.7, 3.68, 0.45, 0.42, 0.42, 3.0, 3.0, nx]]
		body(k, m, "xi_nac" + ("L" if s < 0.0 else ""), nst, A, c2, 20)
		# the fan face in the mouth, square to its lip (raked 0.3 aft per metre
		# up, so it looks a little upward), the spinner standing out ahead
		VehicleAircraft.intake_face(k, m, Vector3(nx, 3.72, 1.2), 0.45, Vector3(0, 0.3, -1.0), 0.16, 0.1, 16)
		var zst := [[6.65, 3.68, 0.44, 0.4, 0.4, 3.2, 3.2, nx], [7.2, 3.6, 0.42, 0.34, 0.34, 3.2, 3.2, nx], [7.55, 3.52, 0.4, 0.28, 0.28, 3.2, 3.2, nx]]
		body(k, m, "xi_noz" + ("L" if s < 0.0 else ""), zst, "gunmetal_w", c.darkened(0.45), 16, 30.0)
		mouth(k, m, "xi_pipe" + ("L" if s < 0.0 else ""), zst[2], 0.8, 1.0)
	glow(k, m, [Vector3(-0.95, 3.52, 7.85), Vector3(0.95, 3.52, 7.85)], 1.1)
	# twin tails canted outboard of the engines, rudders
	surf(k, m, "xi_fin", [[Vector3(1.5, 3.5, 4.6), 3.4, 0.24], [Vector3(2.29, 5.66, 6.9), 1.6, 0.12]], A, c2, [0.7])
	# probes, antennas, the sensor under the nose
	VehicleAircraft.pitot(k, m, Vector3(0.5, 1.7, -8.4), Vector3(0.5, 1.7, -9.3), 0.03, "gunmetal_w", null)
	antenna(k, m, Vector3(0, 3.25, -2.0), 0.3)
	antenna(k, m, Vector3(0, 0.8, 0.5), 0.26, true)
	k._add(m, Res.sphere(0.2, 12), "glass", null, Vector3(0, 1.62, -8.6), Vector3.ZERO, Vector3(1, 0.8, 1))
	k.gun_tip = k.mg_tip
	wing_marks(k, m, team, ws, 6.7, 0.8)
	for s: float in [-1.0, 1.0]:
		k._team_mark(m, team, Vector3(s * 1.28, 2.2, 2.9), Vector3(0.02, 0.6, 0.6))
	# red stars on the flanks aft, the wings' roots and the tails, the bort
	# number red edged white on the nose under the gunner
	side_insignia(k, m, st, 4.7, 2.25, 0.45, VehicleAircraft.INSIGNIA_STAR)
	wing_insignia(k, m, ws, 2.25, 0.22, 0.4, VehicleAircraft.INSIGNIA_STAR)
	fin_paint(k, m, [[Vector3(1.5, 3.5, 4.6), 3.4, 0.24], [Vector3(2.29, 5.66, 6.9), 1.6, 0.12]], VehicleAircraft.insignia(VehicleAircraft.INSIGNIA_STAR, 0.4), 6.62, 4.6, true)
	side_text(k, m, st, number(k, "35", 2, 1, 7), -6.9, 1.62, 0.42, VehicleAircraft.STAR_RED, 0.03, VehicleAircraft.STAR_WHITE)
