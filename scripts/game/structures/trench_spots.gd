class_name TrenchSpots
extends RefCounted
## Where men and guns go in a trench line: the fire step, the bays along it, a
## gun bay, a dugout with room, and whether a bay is looked along from a spot.


## A machine gun placed on a trench goes into the trench as a gun bay: the spot
## on the trench line nearest `pos` (not right at its ends) and the heading
## square to the trench closest to the one asked for. {} if no trench is close.
static func trench_mount_spot(w: World, pos: Vector3, yaw: float) -> Dictionary:
	var best := {}
	var bd := 1.7
	for st: Variant in w.structures_near(pos, 8.0):
		if st.skind != StructureKind.TRENCH or st.gone:
			continue
		var sg := TrenchNet.seg_of(st)
		var a: Vector3 = Defs.flat(sg[0])
		var b: Vector3 = Defs.flat(sg[1])
		var ab := b - a
		var span := ab.length()
		if span < 2.0:
			continue
		var t := clampf((Defs.flat(pos) - a).dot(ab) / (span * span), 1.2 / span, 1.0 - 1.2 / span)
		var q := a + ab * t
		var d := Defs.flat(pos - q).length()
		if d < bd:
			bd = d
			var n := Vector3(-ab.z, 0, ab.x).normalized()
			if n.dot(Defs.dir_of(yaw)) < 0.0:
				n = -n
			best = {"pos": q, "yaw": Defs.yaw_of(n)}
	return best


## A spot the coarse cover grid calls "in the trench" can be a pace outside the
## cut, standing on its lip, or at the foot of the back wall. A man sent there
## belongs on the fire step: the nearest point against the wall facing `face`.
static func onto_fire_step(w: World, p: Vector3, face: Vector3) -> Vector3:
	var best := p
	var bd := 1.6
	for st: Variant in w.structures_near(p, 5.0):
		if st.skind != StructureKind.TRENCH or st.trench_depth() < 0.6:
			continue
		var sg := TrenchNet.seg_of(st)
		var a := Defs.flat(sg[0])
		var ab := Defs.flat(sg[1]) - a
		var length := ab.length()
		if length < 1.2:
			continue
		var dir := ab / length
		var side := Vector3(-dir.z, 0, dir.x)
		if side.dot(face) < 0.0:
			side = -side
		var q := a + dir * clampf(Defs.flat(p - a).dot(dir), 0.6, length - 0.6) + side * (TrenchNet.HALF_W - 0.34)
		var d := Defs.flat(q - p).length()
		if d < bd and w.trench_depth(q) >= 0.6:
			bd = d
			best = q
	return best


const TRENCH_ORDER_REACH := 4.0  # how near a trench a move order lands to be taken as into it (m)


## A squad told to hold a trench line mans it: a man to every pace and a half
## of fire step along the bays that face `face` near `pos`, nearest first, in
## the trench rather than spread in a ring on the ground round it. Clear of a
## gun bay's own crew. Fewer than n when the line there is short.
static func trench_spots(w: World, pos: Vector3, face: Vector3, n: int) -> Array:
	var found := []
	for st: Variant in w.structures_near(pos, 12.0):
		if st.skind != StructureKind.TRENCH or st.trench_depth() < 0.85:
			continue
		var sg := TrenchNet.seg_of(st)
		var a := Defs.flat(sg[0])
		var ab := Defs.flat(sg[1]) - a
		var length := ab.length()
		if length < 2.4:
			continue
		var dir := ab / length
		var side := Vector3(-dir.z, 0, dir.x)
		if absf(side.dot(face)) < 0.7:
			continue  # running towards the enemy: nobody fires over its side
		if side.dot(face) < 0.0:
			side = -side
		var guns := TrenchFittings.gun_bays(st)
		var k := 0
		while 0.8 + k * Cover.SPACING * 1.2 <= length - 0.8:
			var t := 0.8 + k * Cover.SPACING * 1.2
			k += 1
			var q := a + dir * t + side * (TrenchNet.HALF_W - 0.34)
			var local := t - length * 0.5
			var clear := true
			for span: Variant in guns:
				if local > span[0] - 0.4 and local < span[1] + 0.4:
					clear = false
			if clear and Defs.flat(q - pos).length() < 10.0 and w.trench_depth(q) >= 0.6:
				found.append([Defs.flat(q - pos).length(), q])
	found.sort_custom(func(x: Array, y: Array) -> bool: return x[0] < y[0])
	var out := []
	for f: Variant in found:
		if out.size() >= n:
			break
		out.append(f[1])
	return out


## A move order given at a trench: its fire-step spots (trench_spots), if
## the spot clicked is in the trench or right at its edge; none otherwise
## (an order to the field beside one doesn't pull the squad into it).
static func trench_spots_at(w: World, pos: Vector3, face: Vector3, n: int) -> Array:
	var spots := trench_spots(w, pos, face, n)
	if spots.is_empty() or Defs.flat((spots[0] as Vector3) - pos).length() > TRENCH_ORDER_REACH:
		return []
	return spots


## The nearest dugout within r of p with room left in it, or null.
static func dugout_for(w: World, p: Vector3, r: float) -> Structure:
	var best: Structure = null
	var bd := r
	for st: Variant in w.structures_near(p, r + 4.0):
		if not TrenchNet.has_dugout(st) or TrenchNet.dugout_room(st) <= 0:
			continue
		var d := Defs.flat(TrenchNet.dugout_door(st) - p).length()
		if d < bd:
			bd = d
			best = st
	return best


## True when a shooter at `from` is looking along the trench bay that `p` is in
## (enfilade): the zig-zag keeps that to one short bay at a time.
static func trench_enfiladed(w: World, p: Vector3, from: Vector3) -> bool:
	var to := Defs.flat(p - from)
	if to.length() < 1.0:
		return true
	to = to.normalized()
	for st: Variant in w.structures_near(p, 4.0):
		if st.skind == StructureKind.TRENCH and st.trench_depth() >= 0.6 and TrenchNet.inside(st, p):
			var sg := TrenchNet.seg_of(st)
			var ax := Defs.flat(sg[1] - sg[0]).normalized()
			return absf(ax.dot(to)) > 0.95
	return false

