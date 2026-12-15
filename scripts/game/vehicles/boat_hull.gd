class_name BoatHull
extends RefCounted

# A boat isn't driven like a car: nothing grips the road. Her hull slides
# through the water, so in a turn she skids - her bow inside the circle she's
# making, her stern swinging out - and the skid costs her way. There are no
# brakes: the water's drag takes her way off, hard when she's fast and hardly
# at all once she's slow, and to stop she goes astern. Her rudder (or her
# jets) turns her only with water going past it - her own way, or the wash
# when the engines are going ahead, which is how a coxswain turns a boat lying
# stopped - and going astern she hardly steers. Engines, helm and hull all
# answer after a moment, a big hull's after a long one, so he puts the helm
# over before the turn and meets her with opposite helm as she comes round.
# A river carries her down with it. (Steering her down a route: Coxswain.)

## [thrust at full ahead (m/s²), how hard the water stops her sliding sideways
## (1/s), how long she takes to answer the helm (s), how long the engines take
## to answer the throttle (s), the helm to go hard over from amidships (s), how
## hard she'll turn at speed (m/s² sideways)]: light boats quick in all of it,
## a patrol ship slower, a deep displacement hull slowest of all
# Last three values: low-speed radius / length, ahead prop-wash / top speed,
# astern thrust / ahead thrust. Shared riverine hulls deliberately match.
const HULLS := {
	"rhib": [2.5, 2.6, 0.45, 0.65, 0.6, 4.2, 0.85, 0.28, 0.45],
	"motorboat": [2.1, 2.2, 0.55, 0.8, 0.7, 3.6, 0.95, 0.25, 0.4],
	"speedboat_minigun": [1.6, 1.8, 0.85, 1.2, 1.0, 3.0, 1.1, 0.30, 0.5],
	"speedboat_hmg": [1.6, 1.8, 0.85, 1.2, 1.0, 3.0, 1.1, 0.30, 0.5],
	"patrol_ship": [0.95, 1.1, 1.6, 2.4, 1.7, 2.0, 1.06, 0.30, 0.55],
	"gun_trawler": [0.35, 0.7, 3.2, 4.0, 3.0, 0.65, 1.8, 0.18, 0.35],
	# the warships: a torpedo boat as lively as a patrol ship, a cruiser and a
	# battleship long in answering everything, turning in a circle of about
	# their own length on twin screws and twin rudders (Warship)
	"torpedo_boat": [1.3, 1.4, 1.2, 1.8, 1.3, 2.4, 0.95, 0.30, 0.5],
	"torpedo_boat_csat": [1.3, 1.4, 1.2, 1.8, 1.3, 2.4, 0.95, 0.30, 0.5],
	"cruiser": [0.45, 0.8, 3.0, 4.5, 2.5, 0.9, 0.7, 0.22, 0.4],
	"cruiser_csat": [0.45, 0.8, 3.0, 4.5, 2.5, 0.9, 0.7, 0.22, 0.4],
	"battleship": [0.32, 0.7, 3.8, 5.5, 3.0, 0.7, 0.6, 0.18, 0.35],
	"battleship_csat": [0.32, 0.7, 3.8, 5.5, 3.0, 0.7, 0.6, 0.18, 0.35],
}

var sway := 0.0  # how fast she's sliding sideways through the water (m/s, + to her left)
var throttle := 0.0  # her engines as they've answered: -1 full astern .. 1 full ahead
var rudder := 0.0  # her helm as it's answered: -1 hard right .. 1 hard left
var current := Vector3.ZERO  # the way the water's moving where she is (a river's current)
var grounded := false  # her last move would have put her on the bank (see HullContact.move_by)
var _current_t := 0.0
var _v: Vehicle


func _init(v: Vehicle) -> void:
	_v = v


## The figures for her kind of hull (see HULLS).
func handling() -> Array:
	var v := _v
	return HULLS.get(v.vkind, HULLS.gun_trawler)


## The radius of the circle she turns in hard over, going slow: about her own
## length for a boat or a patrol ship on jets, nearly twice that for a
## displacement hull with one screw and a rudder.
func turn_radius() -> float:
	var v := _v
	return v._hull_size().z * float(handling()[6])


## How close behind her a spot has to be for her to back into it rather than
## come about for it: closer than she'd swing out coming about - a few metres
## for an RHIB, which spins round in her own length and runs in bow first;
## fifty for a patrol ship, whose loop would be 150 m and more.
func back_in() -> float:
	return 2.0 * turn_radius()


## The water's drag on her at `u` m/s ahead (or astern): mostly growing with
## the square of her speed, so it takes her way off hard when she's fast and
## barely at all when she's slow (and a transom shoved through the water is
## draggier still).
func drag(u: float) -> float:
	var v := _v
	var x := u / float(v.vdef.speed)
	return float(handling()[0]) * (0.8 * x * absf(x) + 0.2 * x) * (2.5 if u < 0.0 else 1.0)


## The water going past her rudder: her way through it, and the wash of her
## screws (or jets) going ahead, which counts for most when she's slow.
func rudder_flow(u: float) -> float:
	var v := _v
	var vmax := float(v.vdef.speed)
	var wash := float(handling()[7]) * vmax * maxf(throttle, 0.0) * clampf(1.0 - u / (0.5 * vmax), 0.0, 1.0)
	return (u if u >= 0.0 else u * 0.5) + wash


## One tick of her through the water (see above): the engines and the helm
## coming round to their orders, thrust against drag, the hull skidding in a
## turn and - `carried` - the current taking her with it.
func tick(dt: float, engines: float, helm: float, carried := true) -> void:
	var v := _v
	var k: Array = handling()
	throttle = move_toward(throttle, clampf(engines, -1.0, 1.0), dt / float(k[3]))
	rudder = move_toward(rudder, clampf(helm, -1.0, 1.0), dt / float(k[4]))
	var u := v.speed
	var thrust: float = float(k[0]) * (throttle if throttle > 0.0 else throttle * float(k[8]))
	# the helm turns her as fast as the water past it will - and at speed no
	# harder than the hull will take
	var turn := rudder * rudder_flow(u) / turn_radius()
	var most: float = float(k[5]) / maxf(absf(u), 1.0)
	v.yaw_rate += (clampf(turn, -most, most) - v.yaw_rate) * (1.0 - exp(-dt / float(k[2])))
	# her way carries on as the hull swings: she skids, the water stops the
	# slide, and the slide costs her way
	u += (thrust - drag(u) + v.yaw_rate * sway) * dt
	sway = (sway - v.yaw_rate * u * dt) / (1.0 + float(k[1]) * dt)
	v.speed = u
	v.rotation.y += v.yaw_rate * dt
	var fwd := Defs.dir_of(v.rotation.y)
	var through := fwd * v.speed + Vector3.UP.cross(fwd) * sway
	# (the current carries her where there's water to carry her; against the
	# bank it just holds her there)
	if carried and current != Vector3.ZERO and v.world.nav.boat_ok(v.position + (through + current) * dt):
		through += current
	v.hull.move_by(through, dt)


## Lying to: the way taken off her with the engines - the water alone would
## let her drift on at a crawl for minutes - and her helm left where it was,
## so she carries on round the turn she was in as she slows; stopped, she
## keeps her station on her engines.
func lie_to(dt: float) -> void:
	var v := _v
	var engines := 0.0
	if absf(v.speed) > 0.05:
		engines = -signf(v.speed) * minf(1.0, absf(v.speed) * 3.0 / float(v.vdef.speed) + 0.15)
	elif throttle == 0.0:
		v.speed = 0.0
	tick(dt, engines, rudder, absf(v.speed) > 1.0)


## Feel for the current where she is, every half second.
func feel_current(dt: float) -> void:
	var v := _v
	_current_t -= dt
	if _current_t <= 0.0:
		_current_t = 0.5
		current = v.world.water.current_at(v.position) if v.world.water else Vector3.ZERO
