class_name Gunplay
extends RefCounted
## How a rifle handles in a player's own hands (`CommanderBody` on the host,
## `CommanderView` on his screen): how fast it cycles, how quickly it comes up
## to his eye, how it climbs, and where a round of his lands on a man.
##
## His rounds are not a rifleman's. A soldier under his own head rolls for
## each shot, which stands for all that spoils a man's aim; a player spoils
## his own. Aimed, his round goes where the sight is and nowhere else; from the
## hip it goes somewhere inside a cone, the very one the cross on his glass is
## drawn to. What it meets is a man's body, not a chance of hitting him.

## [seconds between rounds, seconds to bring it to his eye, muzzle climb a round
## when aimed (rad), how far that wanders sideways (of the climb), how fast it
## settles back after a burst (1/s), how hard it jumps in his hands]
const M4 := [0.075, 0.2, 0.0062, 0.3, 8.0, 1.0]
const AKM := [0.1, 0.23, 0.0098, 0.42, 6.5, 1.35]
const SHOTGUN := [0.82, 0.24, 0.05, 0.12, 5.0, 3.4]
## A pistol snaps up in his fists and is back on the man before the next pull. It
## fires once for each (`semi`), however fast he can make them.
const PISTOL := [0.12, 0.13, 0.019, 0.22, 9.5, 1.9]
## The marksmen's rifles: long and heavy to bring up, and each round throws the
## scope off him, so the next has to be aimed again.
const M110 := [0.17, 0.3, 0.021, 0.25, 7.5, 1.9]
const SVD := [0.2, 0.32, 0.027, 0.3, 6.8, 2.4]
const HANDLING := {"7.62x51": M110, "7.62x54R": SVD, "9x19 pistol": PISTOL, "5.56": M4, "7.62x39": AKM, "12 gauge": SHOTGUN, "12 gauge slug": SHOTGUN}
## A pellet in the head does this much more (the whole charge seldom goes there).
const HEAD_PELLET := 1.5

const SPRINT_OUT := 0.18  # from a sprint, before the rifle is round to fire (s)
const HIP_CLIMB := 1.4  # it climbs this much more from the hip
## The climb of a burst: the first rounds throw it up hardest, then he leans
## into it and it steadies.
const CLIMB := [0.8, 1.15, 1.2, 1.05, 0.9, 0.8, 0.7]
const CLIMB_HELD := 0.62
## Which way each round of a burst pushes the muzzle sideways (right is
## positive), the same every time: something to learn and pull against.
const WANDER := [0.0, 0.35, 0.7, 0.9, 0.5, -0.1, -0.7, -1.0, -0.8, -0.3, 0.3, 0.8]

## The cone his rounds go into from the hip (rad, its half angle).
const HIP := {Soldier.Post.STAND: 0.026, Soldier.Post.CROUCH: 0.02, Soldier.Post.PRONE: 0.014}
const HIP_MOVING := 0.017  # and this much wider at a walk
const HIP_AIRBORNE := 0.04
const HIP_BLOOM := 0.014  # and at the end of a long burst
const BLOOM_ROUND := 0.17  # of that, each round
const BLOOM_SETTLE := 4.5  # (1/s)

## A man, as a round meets him: his trunk and legs a capsule, his head a ball on top.
const BODY_R := 0.24
const HEAD_R := 0.145
## A hair's forgiveness, as every shooter gives, and a little more with the
## distance (m, and m a metre).
const FORGIVE := 0.03
const FORGIVE_FAR := 0.0006
## What the player sees is a moment old by the time the host hears of his shot:
## a running man is hit where he was on the player's screen, too (s).
const SEEN_LATE := 0.12
const HEAD := 4.0  # a round in the head does this much more


## (A soldier's own rifle, with what he hung on it in the barracks, says for
## itself: Loadout.weapon.)
static func handling(w: Dictionary) -> Array:
	if w.has("handling"):
		return w.handling
	var h: Variant = HANDLING.get(String(w.get("cart", "")))
	if h is Array:
		return h
	return [float(w.get("interval", 0.12)), 0.25, 0.008, 0.35, 7.0, 1.1]


static func interval(w: Dictionary) -> float:
	return handling(w)[0]


static func aim_time(w: Dictionary) -> float:
	return handling(w)[1]


## How wide his rounds may go (rad, off the middle): nothing at all with the
## rifle at his eye (`ads` 1), and from the hip wider moving (`moving` 0 to 1),
## in the air and as a burst goes on (`bloom` 0 to 1). `hip`: his rifle's own
## share of it (a laser's is smaller).
static func cone(posture: int, ads: float, moving: float, aloft: bool, bloom: float, hip := 1.0) -> float:
	var c: float = HIP.get(posture, HIP[Soldier.Post.STAND])
	c += HIP_MOVING * clampf(moving, 0.0, 1.0) + HIP_BLOOM * clampf(bloom, 0.0, 1.0)
	if aloft:
		c += HIP_AIRBORNE
	return c * hip * (1.0 - smoothstep(0.35, 0.95, ads))


## `dir` turned off somewhere inside a cone `c` wide: `u` and `v` are two dice
## (0 to 1), and the middle comes up more often than the edge.
static func scatter(dir: Vector3, c: float, u: float, v: float) -> Vector3:
	if c <= 0.0:
		return dir
	var side := dir.cross(Vector3.UP).normalized()
	var up := side.cross(dir)
	var off := tan(c) * u
	return (dir + (side * cos(TAU * v) + up * sin(TAU * v)) * off).normalized()


## The climb of the `n`th round of a burst (from 1), aimed or from the hip:
## (left, up) in radians, as `CommanderView.look` turns his head.
static func climb(w: Dictionary, n: int, aimed: bool, posture: int) -> Vector2:
	var h := handling(w)
	var up: float = float(h[2]) * (float(CLIMB[n - 1]) if n <= CLIMB.size() else CLIMB_HELD)
	if not aimed:
		up *= HIP_CLIMB
	if posture == Soldier.Post.PRONE:
		up *= 0.5
	elif posture == Soldier.Post.CROUCH:
		up *= 0.8
	return Vector2(-float(WANDER[(n - 1) % WANDER.size()]) * float(h[3]) * up, up)


## Where a round from `from` along `dir` meets the man `o`: [how far out (m),
## what it does there (1 his body, HEAD his head)], or [] if it goes by him.
static func strike(o: Soldier, from: Vector3, dir: Vector3) -> Array:
	var parts := body(o)
	var v := o.motion_velocity
	var late := [0.0] if v.length_squared() < 0.25 else [0.0, 0.5, 1.0]
	for u: float in late:
		var back := v * (SEEN_LATE * u)
		var hit := _strike_at(from + back, dir, parts)
		if not hit.is_empty():
			return hit
	return []


static func _strike_at(from: Vector3, dir: Vector3, parts: Array) -> Array:
	var head: Vector3 = parts[2]
	var along := (head - from).dot(dir)
	if along < 0.3:
		return []
	var give := FORGIVE + along * FORGIVE_FAR
	if (from + dir * along).distance_to(head) <= HEAD_R + give:
		return [along - HEAD_R, HEAD]
	var near := Geometry3D.get_closest_points_between_segments(from, from + dir * (along + 2.0), parts[0], parts[1])
	if near[0].distance_to(near[1]) <= BODY_R + give:
		return [maxf(from.distance_to(near[0]) - BODY_R, 0.0), 1.0]
	return []


## His body as a round meets it: [one end of his trunk, the other, the middle of his head].
static func body(o: Soldier) -> Array:
	var at := o.position
	var ahead := Defs.dir_of(o.rotation.y)
	if o.life != Soldier.Life.ALIVE and o.life != Soldier.Life.SURRENDER and o.life != Soldier.Life.CAPTIVE or o.posture == Soldier.Post.PRONE:
		# flat, his head the way he faces
		return [at - ahead * 0.75 + Vector3.UP * 0.18, at + ahead * 0.35 + Vector3.UP * 0.2, at + ahead * 0.7 + Vector3.UP * 0.3]
	# (his eyes say where the rest of him is: round a corner, over a wall, on a gun)
	var head := o.eye_pos() + Vector3.UP * 0.13
	if o.posture == Soldier.Post.STAND:
		return [Vector3(lerpf(at.x, head.x, 0.2), at.y + 0.25, lerpf(at.z, head.z, 0.2)), head + Vector3.DOWN * 0.36, head]
	return [at + Vector3.UP * 0.25, head + Vector3.DOWN * 0.36, head]
