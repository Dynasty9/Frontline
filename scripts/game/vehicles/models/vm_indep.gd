class_name VmIndep
extends RefCounted
## Procedural models: AAF and LDF ground vehicles (Strider, Gorgon, Mora, Kuma, Nyx, Zamak, Zamak MRL).
## Conventions as in VehicleModels: local -Z is forward, y = 0 is the ground,
## metres; parts via k._add / k._box / k._cyl, lofted solids via
## VehicleModels.loft / extrude_x / solid (cache keys must be unique per shape).
##
## Each vehicle's builder has a file of its own (VmStrider, VmMora, VmKuma,
## VmNyx, VmGorgon, VmZamak); this one picks the builder by key and keeps the
## parts they share.

## Every model key this file builds (the Field Manual's model pages list them).
const KEYS: Array[String] = ["strider", "strider_hmg", "strider_gmg", "gorgon", "mora", "kuma", "nyx_ac", "nyx_at", "nyx_aa", "nyx_recon",
	"zamak", "zamak_cargo", "zamak_ammo", "zamak_repair", "zamak_medical", "zamak_fuel", "zamak_mrl"]

## AAF digital green: camo_tank tinted greener.
const AAF := Color(0.36, 0.39, 0.28)
const Z90 := Vector3(0, 0, PI / 2)  # a cylinder lying along X (axles, wheels)
const X90 := Vector3(PI / 2, 0, 0)  # a cylinder lying along Z (barrels, pointing fore and aft)


## Builds the model for `key` into k; false if this file doesn't know it.
static func build(k: VehicleModels, key: String, team: int, rng_seed: int) -> bool:
	match key:
		"strider":
			VmStrider.build(k, team, 0)
		"strider_hmg":
			VmStrider.build(k, team, 1)
		"strider_gmg":
			VmStrider.build(k, team, 2)
		"gorgon":
			VmGorgon.build(k, team, rng_seed)
		"mora":
			VmMora.build(k, team, rng_seed)
		"kuma":
			VmKuma.build(k, team, rng_seed)
		"nyx_ac", "nyx_at", "nyx_aa", "nyx_recon":
			VmNyx.build(k, team, key.substr(4), rng_seed)
		"zamak", "zamak_cargo", "zamak_ammo", "zamak_repair", "zamak_medical", "zamak_fuel", "zamak_mrl":
			VmZamak.build(k, team, key, rng_seed)
		_:
			return false
	return true


# --- shared helpers ---------------------------------------------------------------

## The paint: AAF green; vehicles the Rebels also field (`either`) go khaki for them.
## (AAF green is camo_tank brightened and greened; a tint above 1 is lost
## when the parts are merged and the tint baked into 8-bit vertex colours,
## so it is reached by scaling camo_tank_rebel's lighter palette down to the
## AAF colour instead: the same four camo tones, nothing clamped.)
static func _paint(team: int, either := false) -> Array:
	if either and team == 1:
		return ["camo_tank_rebel", null]
	return ["camo_tank_rebel", AAF]


## A chamfered rectangle outline (x0..x1, z0..z1; z0 the front), for lofts.
static func _oct(x0: float, x1: float, z0: float, z1: float, c: float) -> Array:
	return [x0 + c, z0, x1 - c, z0, x1, z0 + c, x1, z1 - c, x1 - c, z1, x0 + c, z1, x0, z1 - c, x0, z0 + c]


static func _ring(pts: Array, y: float) -> PackedVector3Array:
	return VehicleModels.ring_y(VehicleModels._v2(pts), y)


## The AAF's three-figure tactical number (company, platoon, vehicle), drawn
## from the vehicle's own seed by VehicleMarkings.tactical_number: two tanks
## of a kind differ, and a tank reads the same on every peer. It is painted
## in heavy stencil bars on both flanks (VehicleMarkings.side_number) in the
## AAF's grey-white.
const TAC := ["1234", "123", "1234"]


## Level rings (bottom to top, as VehicleModels.solid takes them) as cut and
## welded armour plate: the top edge chamfered `b` all round and the upright
## corners broken as much (VehicleBody.armour). Armour plate is cut and welded,
## or cast, with a broken edge; a knife-sharp roof edge or corner is what makes
## a model read as CG, and the narrow facets catch the light from the RTS
## camera.
static func _armour(rings: Array, key: String, b: float) -> ArrayMesh:
	return VehicleBody.armour(rings, key, b, 0.0, b)


## A hull block lofted from the outline `bottom` at y0 to `top` at y1 (x, z
## pairs, as VehicleModels.loft) whose top meets the hull above it: its
## upright corners and its bottom edge broken `b`, as cut plate is, its top
## left square so it seats flush under the next block (VehicleBody.armour).
static func _block(key: String, bottom: Array, top: Array, y0: float, y1: float, b: float) -> ArrayMesh:
	return VehicleBody.armour([_ring(bottom, y0), _ring(top, y1)], key, 0.0, b, b)


## A plate lying along a face of a side profile, from a to b (each (z, y));
## `lift` moves it off the face (positive: away from the hull for a front face
## walked bottom to top, or a rear face walked top to bottom). Glass is a
## shared pane, sealed round its edges (VehicleGlazing).
static func _plate(k: VehicleModels, p: Node3D, x: float, w: float, a: Vector2, b: Vector2, th: float, mat: String, col: Variant = null, lift := 0.0, shadow := true, ext := 0.0) -> Variant:
	var d := b - a
	var l := d.length()
	var n := Vector2(-d.y, d.x) / l
	var mid := (a + b) * 0.5 + n * (lift + th * 0.5)
	var rot := Vector3(atan2(d.x, d.y), 0, 0)
	if mat == "glass":
		return VehicleGlazing.rectangle(k, p, Vector2(w, l + ext), Vector3(x, mid.y, mid.x), rot, false, col, th)
	return k._box(p, Vector3(w, l + ext, th), Vector3(x, mid.y, mid.x), mat, col, rot, shadow)


## Engine louvres on a glacis face of a side profile, w wide at x, from t0 to
## t1 of the way from a to b (each (z, y), the face walked bottom to top). The
## grille stands 3 cm off the plate so its recessed radiator core shows.
static func _glacis_grille(k: VehicleModels, p: Node3D, x: float, w: float, a: Vector2, b: Vector2, t0: float, t1: float, mat: String, col: Variant, count: int) -> void:
	var d := b - a
	var mid := a.lerp(b, (t0 + t1) * 0.5) + Vector2(-d.y, d.x).normalized() * 0.03
	# Turned half a turn past the plate's own tilt, so the grille's +Z faces out.
	# (in the woven mesh the AAF's hulls wear over their intakes)
	VehicleFittings.grille(k, p, Vector3(x, mid.y, mid.x), Vector2(w, d.length() * (t1 - t0)), Vector3(atan2(d.x, d.y) + PI, 0, 0), mat, col, count, false, 4)


## A rectangular convoy-light cluster set in a housing, facing -Z (or +Z
## with face = 1), with a two-bar guard in front: the headlamp insert beside
## its amber indicator, or at the rear the red tail lens beside the amber one.
static func _light(k: VehicleModels, p: Node3D, pos: Vector3, w: float, h: float, face := -1.0, guard := true, rear := false) -> void:
	var housing := Vector3(w + 0.05, h + 0.05, 0.08)
	var rails := "rails" if guard else ""
	var reach := Vector3(w + 0.05, h + 0.12, 0.12)
	if rear:
		VehicleFittings.lamp_unit(k, p, pos, housing, face, [], Rect2(Vector2(w * 0.24, 0), Vector2(w * 0.45, h * 0.7)), rails, reach)
		VehicleFittings.signal_lens(k, p, pos + Vector3(-w * 0.24, 0, face * housing.z * 0.5), Vector2(w * 0.45, h * 0.7), Color(0.45, 0.035, 0.025), face)
	else:
		VehicleFittings.lamp_unit(k, p, pos, housing, face, [Rect2(Vector2(-w * 0.18, 0), Vector2(w * 0.55, h * 0.72))], Rect2(Vector2(w * 0.3, 0), Vector2(w * 0.25, h * 0.5)), rails, reach)


## A round headlight in a deep housing facing -Z, with a crossed wire guard.
static func _round_light(k: VehicleModels, p: Node3D, pos: Vector3, r: float) -> void:
	VehicleFittings.lamp_unit(k, p, pos, Vector3(r * 2.6, r * 2.4, 0.16), -1.0, [r], Rect2(), "cross", Vector3(r * 2.3, r * 2.3, 0.13), "round")


## A cluster of n smoke-grenade dischargers on their bracket, fanned out, the
## bracket turned by yaw (0 faces forward) and the tubes pitched up.
static func _smoke(k: VehicleModels, p: Node3D, pos: Vector3, n: int, yaw: float, pitch := 0.45, r := 0.045) -> void:
	var t := Transform3D(Basis.from_euler(Vector3(0, yaw, 0)), pos)
	var tubes := []
	for i in n:
		var fx := (i - (n - 1) * 0.5) * r * 2.3
		tubes.append(Transform3D(t.basis * Basis.from_euler(Vector3(-PI / 2 + pitch, fx * 1.6, 0)), t * Vector3(fx, 0.06 + absf(fx) * 0.2, -0.04)))
	VehicleFittings.smoke_bank(k, p, t * Vector3(0, -0.02, 0.04), Vector3(n * r * 2.3 + 0.04, 0.08, 0.16), Vector3(0, yaw, 0), tubes, r, 0.24)


## A whip antenna on a small base.
static func _antenna(k: VehicleModels, p: Node3D, pos: Vector3, h: float) -> void:
	VehicleFittings.antenna(k, p, pos, h)


## A 20 l jerrycan (standing, its face toward +X or -X when yaw = 0).
static func _jerrycan(k: VehicleModels, p: Node3D, pos: Vector3, col: Color, yaw := 0.0) -> void:
	VehicleFittings.jerrycan(k, p, pos + Vector3(0, 0.23, 0), col, Vector3(0, yaw, 0))


## A rubber-tyred road wheel (twin discs with the guide gap between them) on
## a spinning pivot, the disc painted like the hull.
static func _road_wheel(k: VehicleModels, p: Node3D, pos: Vector3, r: float, w: float, mat: String, col: Variant = null) -> Node3D:
	return VehicleWheels.road(k, p, pos, r, w, mat, col)


## A steel idler (no tyre) on a spinning pivot.
static func _idler(k: VehicleModels, p: Node3D, pos: Vector3, r: float, w: float, mat: String, col: Variant = null) -> Node3D:
	return VehicleWheels.road(k, p, pos, r, w, mat, col, 0, false)


## A toothed drive sprocket on a spinning pivot.
static func _sprocket(k: VehicleModels, p: Node3D, pos: Vector3, r: float, w: float, mat: String, col: Variant = null) -> Node3D:
	return VehicleWheels.sprocket(k, p, pos, r, w, mat, col, 8, true)


## A track: a belt of link plates round the convex hull of its wheels (each
## circle (z, y, r)), so the road wheels show between the runs. The Leopard
## 2's, Warrior's and Wiesel's tracks are double-pin with a centre guide
## running between the twin road wheels.
static func _track_belt(k: VehicleModels, p: Node3D, x: float, w: float, circles: Array, th := 0.08, segs := 16) -> void:
	VehicleTracks.shoes(k, p, x, w, VehicleTracks.on_rollers(k, VehicleTracks.wheel_envelope(circles, th, segs), circles, th * 0.5), th, 0.20, true, true)


# --- Strider: KMW Fennek LGS scout car ---------------------------------------------
# --- Mora: BAE FV510 Warrior ---------------------------------------------------------
# --- Kuma: Leopard 2 with the Revolution urban upgrade --------------------------
# --- Nyx: Rheinmetall Wiesel AWC tankette -----------------------------------------
# --- Gorgon: Pandur II 8x8 ----------------------------------------------------------
# --- Zamak: KamAZ-4310 6x6 -------------------------------------------------------


# --- parts shared by several vehicles' builders ----------------------------------------

## An electro-optical sensor head: a box with a camera window, a thermal
## imager's round lens and the rangefinder's, facing -Z.
static func _sensor_head(k: VehicleModels, p: Node3D, pos: Vector3, cam: String, col: Variant, sc := 1.0) -> void:
	VehicleEquipment.sensor(k, p, pos, Vector3(0.5, 0.26, 0.3) * sc, cam, col)
	k._box(p, Vector3(0.12, 0.2, 0.12) * sc, pos + Vector3(0, -0.2, 0.02) * sc, "gunmetal_w")


## A remote weapon station (the FLW 200 pattern): a turntable, the cradle on
## a cross shaft between two yoke arms with the 12.7 mm HMG or the 40 mm GMG,
## and the elevating mass the station lays as one: the gun's ammunition box
## hung outboard on its left, the belt's chute arched over into the feed, and
## the sensor head (the day camera's window over the thermal imager's round
## lens) on its right, each on a stub of the shaft. Sets k.turret and k.mg_tip.
static func _rcws(k: VehicleModels, p: Node3D, pos: Vector3, gmg: bool, cam: String, col: Variant, sc := 1.0) -> void:
	var t := k._pivot(p, pos)
	k.turret = t
	VehicleMounts.turret_ring(k, t, Vector3(0, 0.04, 0) * sc, 0.32 * sc, 0.35 * sc, 0.08 * sc, "gunmetal_w", null, 16)
	k._add(t, VehicleModels.loft("indep_rcws_base", _oct(-0.26, 0.26, -0.28, 0.3, 0.06), _oct(-0.22, 0.22, -0.2, 0.26, 0.05), 0.0, 0.2, 0.015), cam, col, Vector3(0, 0.08, 0) * sc, Vector3.ZERO, Vector3.ONE * sc)
	for s: float in [-1.0, 1.0]:
		k._box(t, Vector3(0.06, 0.3, 0.26) * sc, Vector3(s * 0.2, 0.38, 0.0) * sc, cam, col)
	k._cyl(t, 0.05 * sc, 0.05 * sc, 0.46 * sc, Vector3(0, 0.44, 0) * sc, Z90, "gunmetal_w", null, 10, false)
	# the gun's own pivot where its receiver was, so it lays about the same point
	var g := k._pivot(t, Vector3(0, 0.46, 0.0 if gmg else 0.02) * sc)
	var length := 0.78 if gmg else 1.56
	var ammo := Color(0.3, 0.33, 0.23)
	if gmg:
		# HK GMG: a squat receiver, a short thick barrel, the big belt box
		VehicleWeapons.gmg(k, g, Vector3.ZERO, Vector3(0, 0, -length) * sc, sc, -1.0, false, "gunmetal_w", ammo, 0.36)
	else:
		# M2: the long receiver, the barrel with its carrying handle, flash
		# hider; its box is the station's, chuted over the yoke into the feed
		VehicleWeapons.hmg(k, g, Vector3.ZERO, Vector3(0, 0, -length) * sc, sc, 0.0)
		VehicleFittings.ammo_can(k, g, Vector3(-0.32, -0.03, 0.02) * sc, ammo, Vector3.ZERO, Vector3(0.17, 0.24, 0.32) * sc)
		var a := Vector3(-0.26, 0.1, -0.06) * sc
		var m := Vector3(-0.16, 0.135, -0.03) * sc
		var f := Vector3(-0.09, 0.075, -0.01) * sc
		for leg: Array in [[a, m], [m, f]]:
			_strip(k, g, leg[0], leg[1], Vector2(0.09, 0.026) * sc, "metal_dark", Color(0.12, 0.12, 0.11))
		k._cyl(g, 0.018 * sc, 0.018 * sc, 0.1 * sc, m, X90, "metal_dark", Color(0.12, 0.12, 0.11), 8, false)
	# the shaft's stubs out through the arms to the box and the sensor head
	for s: float in [-1.0, 1.0]:
		k._cyl(g, 0.032 * sc, 0.032 * sc, 0.1 * sc, Vector3(s * 0.25, -0.02, 0.0) * sc, Z90, "gunmetal_w", null, 10, false)
	VehicleMounts.sight(k, g, Vector3(0.34, 0.0, -0.07) * sc, Vector3(0.16, 0.2, 0.3) * sc, [Rect2(Vector2(0, 0.02) * sc, Vector2(0.11, 0.09) * sc)], cam, col)
	k._cyl(g, 0.035 * sc, 0.035 * sc, 0.02 * sc, Vector3(0.34, -0.07, -0.225) * sc, X90, "glass" if k.wreck else "armor_glass", (null as Variant) if k.wreck else VehicleMounts.OPTIC, 10, false)
	k.gun_assembly(g, Vector3(0, 0, -length) * sc)
	k.mg_tip = k._tip(t, Vector3(0, 0.46, -0.78 if gmg else -1.54) * sc)


## A flat strip from a to b, `size` its width (along `across`) and
## thickness: a feed chute's run of links.
static func _strip(k: VehicleModels, p: Node3D, a: Vector3, b: Vector3, size: Vector2, mat: String, col: Variant = null, across := Vector3.BACK) -> void:
	var y := (b - a).normalized()
	var x := across
	var z := x.cross(y).normalized()
	x = y.cross(z).normalized()
	k._add(p, Res.box(Vector3(size.x, a.distance_to(b), size.y)), mat, col, (a + b) * 0.5, Basis(x, y, z).get_euler(), Vector3.ONE, false)


## The armoured port a coaxial machine gun's barrel leaves its gun mask by:
## a collar round the barrel standing proud of the mask's face at `at`.
static func _coax_port(k: VehicleModels, p: Node3D, at: Vector3, radius: float) -> void:
	k._cyl(p, radius * 2.6, radius * 2.4, 0.04, at + Vector3(0, 0, -0.02), X90, "gunmetal_w", null, 12)
	k._cyl(p, radius * 1.5, radius * 1.5, 0.012, at + Vector3(0, 0, -0.044), X90, "metal_dark", null, 10, false)


## A slat cage panel: top and bottom rails, end posts and the vertical slats,
## centred at c; along X (a rear cage) or along Z (a side cage). The slats
## take `mat` / `col` (the hull's paint: a cage comes painted with the tank).
static func _slats(k: VehicleModels, p: Node3D, c: Vector3, l: float, h: float, along_x: bool, gap := 0.17, mat := "gunmetal_w", col: Variant = null) -> void:
	var axis := Vector3.RIGHT if along_x else Vector3.BACK
	VehicleMounts.slats(k, p, c - axis * l * 0.5 - Vector3.UP * h * 0.5, c + axis * l * 0.5 - Vector3.UP * h * 0.5, h, gap, true, mat, col, mat, col)


## A track set on one side: road wheels, sprocket, idler, return rollers and
## the belt round them all. side -1 / +1; rw the road wheels' z; sprocket and
## idler as (z, y, r).
static func _running_gear(k: VehicleModels, side: float, x: float, tw: float, rw: Array, rr: float, sprocket: Vector3, idler: Vector3, rollers: Array, roller_y: float, th: float, cam: String, col: Variant) -> void:
	var m := k.root
	var wy := rr + th
	var circles := []
	for z: Variant in rw:
		_road_wheel(k, m, Vector3(side * x, wy, z), rr, tw * 0.86, cam, col)
		circles.append(Vector3(z, wy, rr))
	_sprocket(k, m, Vector3(side * x, sprocket.y, sprocket.x), sprocket.z, tw * 0.8, cam, col)
	_idler(k, m, Vector3(side * x, idler.y, idler.x), idler.z, tw * 0.8, cam, col)
	circles.append(sprocket)
	circles.append(idler)
	for z: Variant in rollers:
		VehicleWheels.roller(k, m, Vector3(side * x, roller_y, z), 0.075, tw * 0.6)
		circles.append(Vector3(z, roller_y, 0.075))
	_track_belt(k, m, side * x, tw, circles, th)
