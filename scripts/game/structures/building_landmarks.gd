class_name BuildingLandmarks
extends RefCounted
## The landmarks over a town's roofs: its water tower, the clock tower on its
## square, and the radar mast on the high ground out of town. In a kit
## standing on the ground (y = 0). Each is somewhere a man can climb to and
## fight from (Vantage): they keep their floors where Vantage says.

const STEEL := Color(0.58, 0.6, 0.58)
const RUST := Color(0.42, 0.27, 0.17)
## The water tower's legs: how far out each stands at the ground and under the
## tank (Vantage puts its ladder and catwalk by these).
const WATER_FOOT := 2.7
const WATER_HEAD := 1.7


## A steel water tower about 13.7 m to its finial: four legs of round column
## splayed out to concrete piers, two tiers of struts with crossed tension
## rods between them, the riser pipe up the middle; the tank 4.6 m across on
## its ring girder, a catwalk round its foot with a railing, its plates in
## riveted bands with rust weeping down from the seams, a cone roof with a
## hatch, a vent and a finial; a ladder up one leg in its safety cage to the
## catwalk, another up the tank to the roof.
static func water_tower(k: BuildingKit, rng: RandomNumberGenerator) -> void:
	var paint := STEEL.lerp(Color(0.52, 0.58, 0.54), rng.randf() * 0.5)
	var top := 9.2
	var foot := WATER_FOOT
	var head := WATER_HEAD
	var legs: Array[Vector3] = []
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			var a := Vector3(sx * foot, 0.4, sz * foot)
			var b := Vector3(sx * head, top, sz * head)
			legs.append(b)
			k.box(Vector3(0.8, 0.5, 0.8), Vector3(sx * foot, 0.25, sz * foot), "concrete", Color(0.55, 0.54, 0.5))
			k.box(Vector3(0.36, 0.06, 0.36), Vector3(sx * foot, 0.53, sz * foot), "steel", paint.darkened(0.2), Vector3.ZERO, false)
			k.rod(a, b, 0.13, "paint", paint, 10)
	# the struts and the crossed rods in each face, two tiers
	var ys := [0.4, 3.4, 6.4, top - 0.3]
	var at := func(c: int, y: float) -> Vector3:
		var cx := -1.0 if c < 2 else 1.0
		var cz := -1.0 if c % 2 == 0 else 1.0
		var r := lerpf(foot, head, (y - 0.4) / (top - 0.4))
		return Vector3(cx * r, y, cz * r)
	var faces := [[0, 1], [1, 3], [3, 2], [2, 0]]
	for t in range(1, ys.size()):
		for f: Array in faces:
			var a0: Vector3 = at.call(f[0], ys[t])
			var a1: Vector3 = at.call(f[1], ys[t])
			k.rod(a0, a1, 0.07, "paint", paint, 8)
			if t < ys.size() - 1:
				var b0: Vector3 = at.call(f[0], ys[t - 1] + 0.1)
				var b1: Vector3 = at.call(f[1], ys[t - 1] + 0.1)
				k.rod(b0, a1, 0.022, "steel", paint.darkened(0.15), 6, false)
				k.rod(b1, a0, 0.022, "steel", paint.darkened(0.15), 6, false)
				# a turnbuckle midway along each rod
				k.cyl(0.04, 0.04, 0.22, (b0 + a1) * 0.5, "steel", paint.darkened(0.25), Vector3.ZERO, 6, false)
	# the riser up the middle to the tank's bottom
	k.cyl(0.2, 0.2, top + 0.2, Vector3(0, (top + 0.2) * 0.5, 0), "paint", paint.darkened(0.08), Vector3.ZERO, 12)
	k.cyl(0.32, 0.32, 0.2, Vector3(0, 0.1, 0), "concrete", Color(0.5, 0.5, 0.47), Vector3.ZERO, 12)
	# the ring girder, the catwalk and its railing
	k.cyl(2.45, 2.45, 0.3, Vector3(0, top + 0.05, 0), "steel", paint.darkened(0.12), Vector3.ZERO, 24)
	k.cyl(2.95, 2.95, 0.06, Vector3(0, top + 0.22, 0), "steel", paint.darkened(0.2), Vector3.ZERO, 28)
	# (a lattice railing, as an old mast has: BuildingRailing)
	BuildingRailing.lattice_ring(k, 2.9, top + 0.25, 1.05, paint, 20)
	# the tank: its bottom dished, its plates in riveted bands, rust down the seams
	var tb := top + 0.25
	var th := 2.9
	k.cyl(2.3, 1.6, 0.4, Vector3(0, tb - 0.15, 0), "paint", paint.darkened(0.05), Vector3.ZERO, 24)
	k.cyl(2.3, 2.3, th, Vector3(0, tb + th * 0.5, 0), "paint", paint, Vector3.ZERO, 28)
	for band in 4:
		var y := tb + (band + 0.5) * th / 4.0 + th / 8.0
		if band < 3:
			k.cyl(2.32, 2.32, 0.05, Vector3(0, y, 0), "steel", paint.darkened(0.12), Vector3.ZERO, 28, false)
	# (rust weeping from the top seam: a faint streak, fading as it runs)
	for i in 16:
		var a := TAU * i / 16.0 + rng.randf_range(-0.1, 0.1)
		if rng.randf() < 0.6:
			var length := rng.randf_range(0.5, th * 0.8)
			var w := rng.randf_range(0.12, 0.3)
			var face := Basis(Vector3.UP, -a + PI * 0.5)
			for seg in 3:
				var sl := length / 3.0
				k.part(Res.box(Vector3(w * (1.0 - seg * 0.2), sl, 0.008)), "paint", Transform3D(face, Vector3(cos(a) * 2.306, tb + th - 0.2 - sl * (seg + 0.5), sin(a) * 2.306)), RUST.lerp(paint, 0.55 + seg * 0.14), false)
	# the roof: a cone, its hatch, a vent, the finial
	var rb := tb + th
	k.cyl(2.38, 2.38, 0.08, Vector3(0, rb + 0.04, 0), "steel", paint.darkened(0.1), Vector3.ZERO, 28)
	k.cyl(0.18, 2.4, 0.9, Vector3(0, rb + 0.53, 0), "paint", paint.darkened(0.06), Vector3.ZERO, 28)
	k.cyl(0.22, 0.22, 0.22, Vector3(0, rb + 1.07, 0), "paint", paint.darkened(0.1), Vector3.ZERO, 12)
	k.cyl(0.0, 0.3, 0.2, Vector3(0, rb + 1.28, 0), "paint", paint.darkened(0.15), Vector3.ZERO, 12)
	k.part(Res.sphere(0.07, 8), "steel", Transform3D(Basis.IDENTITY, Vector3(0, rb + 1.42, 0)), paint.darkened(0.2), false)
	k.box(Vector3(0.6, 0.1, 0.5), Vector3(1.1, rb + 0.45, 0), "paint", paint.darkened(0.12), Vector3(0, 0, -0.42), false)
	# the ladder up the +x leg in its cage, and up the tank's side
	var la: Vector3 = Vantage.WATER_LADDER[0]
	var lb: Vector3 = Vantage.WATER_LADDER[1]
	for sz: float in [-0.22, 0.22]:
		k.rod(la + Vector3(0, 0, sz), lb + Vector3(0, 0, sz), 0.02, "steel", paint, 4, false)
	var rungs: int = Vantage.WATER_LADDER[2]
	for i in rungs:
		var p := la.lerp(lb, (i + 0.5) / rungs)
		k.rod(p + Vector3(0, 0, -0.22), p + Vector3(0, 0, 0.22), 0.012, "steel", paint, 4, false)
		if i > 6 and i % 3 == 0:
			k.part(BuildingKit.ring(0.32, 0.35), "steel", Transform3D(Basis(Vector3.BACK, -atan2(lb.x - la.x, lb.y - la.y)), p + Vector3(0.3, 0, 0)), paint.darkened(0.1), false)
	for sz: float in [-0.2, 0.2]:
		k.rod(Vector3(2.32, tb, 0.9 + sz), Vector3(2.32, rb + 0.1, 0.9 + sz), 0.018, "steel", paint, 4, false)
	for i in 10:
		var y := tb + 0.2 + i * (th - 0.2) / 10.0
		k.rod(Vector3(2.33, y, 0.7), Vector3(2.33, y, 1.1), 0.011, "steel", paint, 4, false)


## A town's clock tower: a square shaft of brick or dressed stone on a
## plinth, quoined at its corners and banded by string courses, its door on
## the -z face under a pointed head, slit lights up it; a clock on every face
## under the cornice; over that an open gallery behind a parapet, piers at its
## corners holding up a slated pyramid roof with a weathervane.
static func clock_tower(k: BuildingKit, wall: Color, brick: bool, rng: RandomNumberGenerator) -> void:
	var width := Vantage.CLOCK_W
	var hw := width * 0.5
	var gallery := Vantage.CLOCK_GALLERY
	var eaves := Vantage.CLOCK_EAVES
	var dress := Color(0.74, 0.7, 0.62)
	var mat := "brick" if brick else "church_stone"
	var slate := Color(0.3, 0.3, 0.3)
	# the plinth, the shaft, its bands and its quoins, the cornice
	k.box(Vector3(width + 0.36, 0.9, width + 0.36), Vector3(0, 0.45, 0), "stone", dress.darkened(0.18))
	k.box(Vector3(width, gallery - 1.25, width), Vector3(0, 0.9 + (gallery - 1.25) * 0.5, 0), mat, wall)
	for y: float in [6.0, 11.4]:
		k.box(Vector3(width + 0.16, 0.22, width + 0.16), Vector3(0, y, 0), "stone", dress)
	for cx: float in [-1.0, 1.0]:
		for cz: float in [-1.0, 1.0]:
			k.box(Vector3(0.4, gallery - 1.3, 0.4), Vector3(cx * (hw - 0.17), 0.9 + (gallery - 1.3) * 0.5, cz * (hw - 0.17)), "stone", dress.darkened(rng.randf_range(0.0, 0.08)))
	k.box(Vector3(width + 0.44, 0.38, width + 0.44), Vector3(0, gallery - 0.19, 0), "stone", dress)
	k.box(Vector3(width + 0.6, 0.12, width + 0.6), Vector3(0, gallery - 0.44, 0), "stone", dress.darkened(0.08))
	var faces: Array[BuildingKit] = []
	for f in 4:
		var a := f * PI * 0.5
		faces.append(k.at_point(Vector3(sin(a) * hw, 0, cos(a) * hw), Vector3(0, a, 0)))
	# the door (the -z face): a dark doorway in dressed jambs under a pointed
	# head, its boarded leaves shut, a step
	var door: BuildingKit = faces[2]
	var dw := 1.1
	var dh := 2.3
	door.plate(Vector3(dw, dh, 0.02), Vector3(0, 0.9 + dh * 0.5 - 0.9, 0.006), "plain_dark", Color(0.03, 0.03, 0.03))
	door.prism(Vector3(dw, 0.55, 0.02), Vector3(0, dh + 0.275, 0.006), "plain_dark", Color(0.03, 0.03, 0.03))
	door.box(Vector3(dw - 0.06, dh - 0.04, 0.06), Vector3(0, dh * 0.5, 0.02), "wood_dark", Color(0.28, 0.18, 0.1))
	for i in 5:
		door.plate(Vector3(0.02, dh - 0.1, 0.02), Vector3(-dw * 0.5 + 0.12 + i * (dw - 0.24) / 4.0, dh * 0.5, 0.055), "wood_dark", Color(0.2, 0.13, 0.08))
	for sx: float in [-1.0, 1.0]:
		door.box(Vector3(0.2, dh, 0.14), Vector3(sx * (dw * 0.5 + 0.1), dh * 0.5, 0.05), "stone", dress)
		door.bar(Vector3(sx * (dw * 0.5 + 0.1), dh, 0.05), Vector3(0, dh + 0.72, 0.05), 0.2, 0.14, "stone", dress)
	door.box(Vector3(dw + 0.6, 0.16, 0.55), Vector3(0, 0.08, 0.28), "stone", dress.darkened(0.12))
	# slit lights up each face, and the clocks under the cornice (one time on all four)
	var hr := rng.randf() * TAU
	var mn := rng.randf() * TAU
	for i in 4:
		var fk: BuildingKit = faces[i]
		for y: float in ([8.6] if i == 2 else [3.6, 8.6]):
			fk.plate(Vector3(0.26, 1.2, 0.02), Vector3(0, y, 0.006), "plain_dark", Color(0.04, 0.04, 0.04))
			fk.box(Vector3(0.5, 0.14, 0.12), Vector3(0, y + 0.67, 0.04), "stone", dress)
			fk.box(Vector3(0.5, 0.1, 0.14), Vector3(0, y - 0.65, 0.05), "stone", dress)
		var cy := 13.9
		fk.box(Vector3(2.3, 2.3, 0.1), Vector3(0, cy, 0.04), "stone", dress)
		fk.cyl(0.92, 0.92, 0.06, Vector3(0, cy, 0.11), "paint", Color(0.92, 0.9, 0.84), Vector3(PI * 0.5, 0, 0), 24)
		fk.part(BuildingKit.ring(0.9, 1.02), "metal", Mats.place(Vector3(0, cy, 0.13), Vector3(PI * 0.5, 0, 0)), Color(0.62, 0.5, 0.24), false)
		for m in 12:
			var ma := TAU * m / 12.0
			fk.plate(Vector3(0.04, 0.16 if m % 3 == 0 else 0.1, 0.01), Vector3(sin(ma) * 0.76, cy + cos(ma) * 0.76, 0.145), "metal_dark", Color(0.08, 0.08, 0.08), Vector3(0, 0, -ma))
		fk.bar(Vector3(0, cy, 0.16), Vector3(sin(hr) * 0.46, cy + cos(hr) * 0.46, 0.16), 0.06, 0.015, "metal_dark", Color(0.06, 0.06, 0.06), false)
		fk.bar(Vector3(0, cy, 0.17), Vector3(sin(mn) * 0.72, cy + cos(mn) * 0.72, 0.17), 0.04, 0.015, "metal_dark", Color(0.06, 0.06, 0.06), false)
	# the gallery: its parapet with a coping, piers at the corners
	var parapet := Vantage.CLOCK_PARAPET
	for f in 4:
		var a := f * PI * 0.5
		var out := Vector3(sin(a), 0, cos(a))
		k.box(Vector3(width - 0.5, parapet, 0.22), Vector3(0, gallery + parapet * 0.5, 0) + out * (hw - 0.11), mat, wall, Vector3(0, a, 0))
		k.box(Vector3(width - 0.4, 0.1, 0.34), Vector3(0, gallery + parapet + 0.05, 0) + out * (hw - 0.11), "stone", dress, Vector3(0, a, 0))
	k.plate(Vector3(width - 0.2, 0.04, width - 0.2), Vector3(0, gallery + 0.02, 0), "stone", dress.darkened(0.3))
	for cx: float in [-1.0, 1.0]:
		for cz: float in [-1.0, 1.0]:
			k.box(Vector3(0.48, eaves - gallery, 0.48), Vector3(cx * (hw - 0.2), gallery + (eaves - gallery) * 0.5, cz * (hw - 0.2)), "stone", dress)
	# the roof: an eaves slab, the slated pyramid, the weathervane
	k.box(Vector3(width + 0.5, 0.26, width + 0.5), Vector3(0, eaves + 0.13, 0), "stone", dress)
	var rr := (hw + 0.4) / cos(PI * 0.25)
	k.cyl(0.0, rr, 2.4, Vector3(0, eaves + 0.26 + 1.2, 0), "plain_dark", slate, Vector3(0, PI * 0.25, 0), 4)
	var tip := Vector3(0, eaves + 0.26 + 2.4, 0)
	var gold := Color(0.72, 0.58, 0.26)
	k.part(Res.sphere(0.12, 8), "metal", Transform3D(Basis.IDENTITY, tip + Vector3(0, 0.08, 0)), gold, false)
	k.bar(tip, tip + Vector3(0, 1.5, 0), 0.05, 0.05, "metal", gold, false)
	var vane := rng.randf() * TAU
	var vd := Vector3(cos(vane), 0, sin(vane))
	k.bar(tip + Vector3(0, 1.2, 0) - vd * 0.55, tip + Vector3(0, 1.2, 0) + vd * 0.55, 0.04, 0.04, "metal_dark", Color(0.1, 0.1, 0.1), false)
	k.prism(Vector3(0.24, 0.3, 0.03), tip + Vector3(0, 1.2, 0) + vd * 0.6, "metal_dark", Color(0.1, 0.1, 0.1), Vector3(0, -vane + PI * 0.5, -PI * 0.5), false)
	k.plate(Vector3(0.36, 0.26, 0.02), tip + Vector3(0, 1.2, 0) - vd * 0.5, "metal_dark", Color(0.1, 0.1, 0.1), Vector3(0, -vane + PI * 0.5, 0))


## A radar mast on the high ground: four splayed legs of steel tube braced in
## tiers, standing on concrete piers; a ladder up the -z face in its cage to a
## railed deck of grating; on the deck the equipment shelter, and on that the
## pedestal that turns the antenna (built into `spin`, a kit of its own at the
## pedestal's head, so the view can turn it).
static func radar_mast(k: BuildingKit, spin: BuildingKit, rng: RandomNumberGenerator) -> void:
	var paint := Color(0.42, 0.46, 0.4).lerp(Color(0.5, 0.5, 0.47), rng.randf())
	var deck := Vantage.RADAR_DECK
	var foot := Vantage.RADAR_FOOT
	var head := Vantage.RADAR_HEAD
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			k.box(Vector3(0.8, 0.5, 0.8), Vector3(sx * foot, 0.25, sz * foot), "concrete", Color(0.55, 0.54, 0.5))
			k.rod(Vector3(sx * foot, 0.4, sz * foot), Vector3(sx * head, deck, sz * head), 0.1, "paint", paint, 8)
	var at := func(c: int, y: float) -> Vector3:
		var cx := -1.0 if c < 2 else 1.0
		var cz := -1.0 if c % 2 == 0 else 1.0
		var r := lerpf(foot, head, (y - 0.4) / (deck - 0.4))
		return Vector3(cx * r, y, cz * r)
	var ys := [0.4, 3.4, 6.4, 9.4, deck - 0.2]
	var faces := [[0, 1], [1, 3], [3, 2], [2, 0]]
	for t in range(1, ys.size()):
		for f: Array in faces:
			var a0: Vector3 = at.call(f[0], ys[t])
			var a1: Vector3 = at.call(f[1], ys[t])
			k.rod(a0, a1, 0.06, "paint", paint, 6)
			var b0: Vector3 = at.call(f[0], ys[t - 1] + 0.1)
			var b1: Vector3 = at.call(f[1], ys[t - 1] + 0.1)
			k.rod(b0, a1, 0.035, "paint", paint.darkened(0.1), 6, false)
			k.rod(b1, a0, 0.035, "paint", paint.darkened(0.1), 6, false)
	# the deck: grating on its frame, and round it a lattice railing (open
	# where the ladder comes up), as an old radio mast's
	var half := Vantage.RADAR_HALF
	k.box(Vector3(half * 2.0, 0.16, half * 2.0), Vector3(0, deck - 0.08, 0), "steel", paint.darkened(0.25))
	var corners := [Vector3(-half, deck, -half), Vector3(half, deck, -half), Vector3(half, deck, half), Vector3(-half, deck, half)]
	for f in 4:
		var a: Vector3 = corners[f]
		var b: Vector3 = corners[(f + 1) % 4]
		if f == 0:
			BuildingRailing.lattice(k, a, Vector3(-0.38, deck, -half), 1.08, paint)
			BuildingRailing.lattice(k, Vector3(0.38, deck, -half), b, 1.08, paint)
		else:
			BuildingRailing.lattice(k, a, b, 1.08, paint)
	# the ladder up the -z face in its cage
	var la: Vector3 = Vantage.RADAR_LADDER[0]
	var lb: Vector3 = Vantage.RADAR_LADDER[1]
	for sx: float in [-0.22, 0.22]:
		k.rod(la + Vector3(sx, 0, 0), lb + Vector3(sx, 0, 0), 0.02, "steel", paint, 4, false)
	var rungs: int = Vantage.RADAR_LADDER[2]
	for i in rungs:
		var p := la.lerp(lb, (i + 0.5) / rungs)
		k.rod(p + Vector3(-0.22, 0, 0), p + Vector3(0.22, 0, 0), 0.012, "steel", paint, 4, false)
		if i > 8 and i % 4 == 0:
			k.part(BuildingKit.ring(0.32, 0.35), "steel", Transform3D(Basis(Vector3.RIGHT, atan2(lb.z - la.z, lb.y - la.y)), p + Vector3(0, 0, -0.3)), paint.darkened(0.1), false)
	# the shelter, its door, a vent and the cable down to it; the pedestal
	var hut := Vantage.RADAR_HUT
	var white := Color(0.78, 0.78, 0.74)
	k.box(hut, Vector3(0, deck + hut.y * 0.5, 0), "paint", white)
	k.plate(Vector3(0.02, 1.3, 0.7), Vector3(hut.x * 0.5 + 0.01, deck + 0.7, 0), "paint", white.darkened(0.15))
	k.plate(Vector3(0.02, 0.04, 0.12), Vector3(hut.x * 0.5 + 0.03, deck + 0.72, 0.22), "metal_dark", Color(0.12, 0.12, 0.12))
	k.plate(Vector3(0.5, 0.3, 0.02), Vector3(0, deck + 1.1, hut.z * 0.5 + 0.01), "metal_dark", Color(0.2, 0.2, 0.2))
	k.box(Vector3(hut.x + 0.1, 0.08, hut.z + 0.1), Vector3(0, deck + hut.y + 0.04, 0), "paint", white.darkened(0.1))
	k.cyl(0.3, 0.38, 0.5, Vector3(0, deck + hut.y + 0.33, 0), "paint", paint.darkened(0.1), Vector3.ZERO, 12)
	k.rod(Vector3(0.0, 0.5, 0.0), Vector3(0.0, deck - 0.1, 0.0), 0.06, "metal_dark", Color(0.1, 0.1, 0.1), 6, false)
	# (the antenna, at the pedestal's head: a yoke, the curved reflector tipped
	# back to the sky, its ribs, the feed out on its boom, a light on top)
	spin.cyl(0.2, 0.2, 0.3, Vector3(0, 0.15, 0), "paint", paint, Vector3.ZERO, 12)
	for sx: float in [-1.0, 1.0]:
		spin.bar(Vector3(sx * 0.3, 0.2, 0), Vector3(sx * 0.3, 0.9, 0.0), 0.12, 0.12, "paint", paint)
	var tilt := 0.32
	var seg := 7
	var wide := 4.4
	for i in seg:
		var u := (i + 0.5) / seg - 0.5
		var ang := u * 0.9
		# (an arc whose middle is behind the feed: the concave face toward it)
		var c := Vector3(sin(ang) * 2.6, 0.95, cos(ang) * 2.6 - 2.85)
		spin.box(Vector3(wide / seg + 0.03, 1.3, 0.06), c, "paint", white.darkened(0.05), Vector3(-tilt, ang, 0))
		spin.plate(Vector3(0.05, 1.3, 0.12), c + Vector3(sin(ang), 0, cos(ang)) * 0.08, "steel", paint.darkened(0.2), Vector3(-tilt, ang, 0))
	spin.rod(Vector3(0, 0.6, -0.2), Vector3(0, 0.75, -1.6), 0.04, "steel", paint.darkened(0.2), 6)
	spin.box(Vector3(0.24, 0.24, 0.3), Vector3(0, 0.78, -1.7), "metal_dark", Color(0.15, 0.15, 0.15))
	spin.part(Res.sphere(0.07, 8), "paint", Transform3D(Basis.IDENTITY, Vector3(0, 1.75, 0.0)), Color(1.0, 0.15, 0.1), false)
