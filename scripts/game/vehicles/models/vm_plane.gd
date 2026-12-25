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
##
## Each aircraft's builder has a file of its own (VmBuzzard, VmGryphon,
## VmCaesar, VmShikra, VmNeophron, VmGreyhawk, VmSentinel, VmFenghuang,
## VmXian); this one picks the builder by key and keeps the parts they share.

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
			VmBuzzard.build(k, team)
		"gryphon":
			VmGryphon.build(k, team)
		"caesar":
			VmCaesar.build(k, team, rng_seed)
		"shikra":
			VmShikra.build(k, team)
		"neophron":
			VmNeophron.build(k, team)
		"greyhawk":
			VmGreyhawk.build(k, team)
		"sentinel":
			VmSentinel.build(k, team)
		"fenghuang":
			VmFenghuang.build(k, team)
		"xian":
			VmXian.build(k, team)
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
		for s: Variant in st:
			rings.append(sec(s, n))
	return k._add(p, skin(rings, kk, crease), mat, col, pos)


## body() and its mirror image across x = 0 (stations give their own x).
static func body2(k: VehicleModels, p: Node3D, key: String, st: Array, mat: String, col: Variant, n := 16, crease := 40.0) -> void:
	body(k, p, key, st, mat, col, n, crease)
	var ms := []
	for s: Variant in st:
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
const CLEAR_CANOPY := """shader_type spatial;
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
"""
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
		k._add(sp, BevelMesh.rolled(Vector3(0.48, 0.6, 0.1), 0.025), "plain_dark", Color(0.11, 0.115, 0.12), Vector3.ZERO, Vector3.ZERO, Vector3.ONE, false)
		k._add(sp, VehicleEquipment._plate(Vector3(0.4, 0.5, 0.05)), "fabric", cushion, Vector3(0, -0.03, -0.07), Vector3.ZERO, Vector3.ONE, false)
		if ejection:
			for s: float in [-1.0, 1.0]:
				# (they stop under the headbox's top: the canopy curves down low
				# over the seat's back corners)
				k._add(sp, VehicleEquipment._plate(Vector3(0.035, 0.5, 0.06)), "steel", null, Vector3(s * 0.225, -0.03, 0.0), Vector3.ZERO, Vector3.ONE, false)
			k._add(sp, BevelMesh.rolled(Vector3(0.32, 0.17, 0.14), 0.035), "plain_dark", Color(0.19, 0.2, 0.17), Vector3(0, 0.219, -0.03), Vector3.ZERO, Vector3.ONE, false)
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
		k._add(p, BevelMesh.rolled(Vector3(float(qc[2]) * 1.1, 0.09, 0.28), 0.03), "plain_dark", Color(0.06, 0.065, 0.07), Vector3(x, yt - 0.045, zc), Vector3.ZERO, Vector3.ONE, false)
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
		for s: Variant in st:
			if float(s[0]) > z0 + 0.05 and float(s[0]) < z1 - 0.05:
				zs.append(float(s[0]))
		zs.append(z1)
		for z: Variant in zs:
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
		for v: Variant in pts:
			c += v
		c /= pts.size()
		holder = k._pivot(p, c)
		holder.name = "Afterburner"
		var cp: Array = []
		for v: Variant in pts:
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


## A propeller at pos: `nb` twisted, tapered blades out to radius r in a
## "Blades" node, a spinner, and a "Blur" disc (unless burnt). By default its
## pivot spins about its local z and goes in k.wheels (the game turns those,
## as the AC-130's props); rot turns the shaft (a tilting proprotor). With
## `as_rotor` it is a k.rotors rotor instead (spinning about its local y, as
## vehicle.gd turns a drone's rotors), on a fixed mount that lays that y along
## the fuselage; its blur starts hidden. A pusher's spinner points aft.
static func prop(k: VehicleModels, p: Node3D, key: String, pos: Vector3, r: float, nb: int, chord: float, spin_r: float, rot := Vector3.ZERO, pusher := false, bcol := Color(0.15, 0.15, 0.15), tipcol: Variant = null, as_rotor := false) -> Node3D:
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
		# (the disc in the blades' own paint, as the rotors' are)
		var face := PlaneMesh.FACE_Y if as_rotor else PlaneMesh.FACE_Z
		VehiclePropellers.blur_disc(pv, Vector2(r, r) * 2.0, VehiclePropellers.disc_material(nb, spin_r / r, bcol), face, Vector3.ZERO, not as_rotor)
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
# --- A-149 Gryphon ------------------------------------------------------------------
# --- Caesar BTT ---------------------------------------------------------------------
# --- To-201 Shikra ------------------------------------------------------------------
# --- To-199 Neophron ----------------------------------------------------------------
# --- MQ-4A Greyhawk -----------------------------------------------------------------
# --- UCAV Sentinel ------------------------------------------------------------------
# --- KH-3A Fenghuang ----------------------------------------------------------------
# --- Y-32 Xi'an ---------------------------------------------------------------------