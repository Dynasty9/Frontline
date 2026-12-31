class_name Fires
extends RefCounted
## Fire (server). Whatever is made of wood, cloth or fuel can catch alight:
## trees and hedges, crates, watchtowers, log dugouts, tents and plank huts,
## the timbers of a pitched roof, cars. A shell or a bomb sets them going (the
## bigger the blast and the closer, the likelier), and a vehicle brewing up
## burns where it died. A fire takes a few seconds to get hold, roars, then
## dies down as the fuel runs out. While it roars it throws heat and sparks at
## whatever will burn close by, far more readily downwind than up, so a
## hedgerow or a wood can go up one tree after another. A heavy round on grass
## or in the woods' undergrowth can start a grass fire that creeps off
## downwind for a while and burns itself out.
##
## What burns is charred and weakened, and in the end burns away: a tree is
## left a black snag, a car a burnt-out shell, a hedge, a crate stack or a
## roof falls in as ash. Rain damps it all down. Men caught too close get
## burnt and get back out of the heat, and nobody picks a burning wall for
## cover (see hot_at).
##
## Clients see each fire through its structure's replicated `burn` (see
## Structure.write_state) and the grass fires as effect events (Fx.FIRE).

## The way the wind blows (smoke leans the same way, see Vfx).
const WIND := Vector3(0.92, 0.0, 0.38)
## How hard it blows, 0 a calm to 1 a gale: a light breeze (a windsock
## half filled, BuildingAirfield.windsock).
const BREEZE := 0.4

## What burns: [how readily it catches (0..1), seconds it burns at full blaze,
## what's left: "snag" (a charred tree), "shell" (a burnt-out car), "ash"
## (nothing) or "stands" (still standing, the worse for it), how thick a pall
## of smoke it lays downwind at full blaze (its radius in metres)].
const FUEL := {
	"tree": [0.35, 80.0, "snag", 2.5],
	"hedge": [0.6, 45.0, "ash", 2.0],
	"crates": [0.75, 40.0, "ash", 1.8],
	"watchtower": [0.55, 60.0, "ash", 2.5],
	"medic_tent": [0.85, 35.0, "ash", 2.5],
	"barracks": [0.22, 70.0, "stands", 3.5],
	"log_bunker": [0.12, 60.0, "stands", 2.5],
	"roof": [0.3, 75.0, "ash", 4.0],
	"church_roof": [0.06, 120.0, "ash", 5.0],  # slate on oak trusses: hard to light, long to burn out
	"car": [0.45, 55.0, "shell", 3.0],
	"wreck": [0.0, 40.0, "shell", 3.5],  # a vehicle brewing up: lit as it's made, never relit
	"camo_net": [0.9, 16.0, "ash", 1.5],  # a net of dry scrim goes up in a flash
	"barricade": [0.3, 90.0, "stands", 4.0],  # tyres and pallets: slow to catch, they smoulder black for ages
}
## Firebrands: a fire well alight lofts burning embers up its column, and
## the wind carries them on and drops them well beyond the reach of its heat
## (spotting). That's how a fire jumps a street, a firebreak or a field: a
## roof catches two houses down, a spot fire starts in the grass downwind of
## a burning wood. Per kind, how readily it throws them (a roof's timbers and
## a tall tree's crown most; low, compact fires hardly at all), and whether
## they're tall enough to fly far.
const BRANDS := {
	"roof": 1.0, "church_roof": 1.3, "tree": 0.6, "watchtower": 0.7, "barracks": 0.8,
	"wreck": 0.45, "barricade": 0.5, "log_bunker": 0.3, "medic_tent": 0.4, "camo_net": 0.3,
}
## A brand's chance a second, at full blaze and BRANDS 1.
const BRAND_RATE := 0.16
## How far downwind they come down (m): a light breeze carries most a street's
## width or two, a few much further.
const BRAND_REACH := Vector2(7.0, 26.0)
const TICK := 0.25  # how often a fire burns on (s)
## Its heat and sparks, and the men caught in it, are reckoned every so many
## of those: about once a second.
const BEAT := 4
const CELL := 4.0  # the heat map's cells (m)
const MAX_PATCHES := 36
const HEAT_CELLS := 32  # how many the routes hear of in a tick (_heat_up)

var world: World
var burning: Array = []  # what's alight: [structure, where the heat was stamped, how far, its turn (_turn)]
var patches: Array = []  # grass fires: [pos, radius, seconds left, generation, its turn (_turn)]
var hot := PackedByteArray()  # per cell: how many fires are close enough to burn a man
## The smoke a fire lays across the ground downwind once it's well alight:
## [centre, radius]. Nobody sees through it (see Combat.smoke_blocks).
var smokes: Array = []
var wet := false  # raining: fires catch less, spread less and burn lower
var _hn := 0
var _t := 0.0
## The routes' cells still to hear of a fire that has caught or gone out, first
## come first: each twice its index, and one more where it has caught.
var _heating := PackedInt32Array()
var _heated := 0  # how many of them have been told
var _lit := 0  # how many fires have had a turn given them


func _init(w: World) -> void:
	world = w
	_hn = int(ceil(MapDims.SIZE / CELL)) + 1
	hot.resize(_hn * _hn)
	wet = Atmosphere.is_rain(w.mood if w.mood != "" else Atmosphere.pick_mood(w.settings))  # (and World.take_mood, as it changes)


## Sets st alight, if it will burn and isn't burning already. heat: how hard
## it starts (0..1); it takes hold from there.
func ignite(st: Structure, heat := 0.15) -> bool:
	if st == null or st.gone or st.burn > 0.0 or st.burnt:
		return false
	var k := st.fire_kind()
	if k == "":
		return false
	var spec: Array = FUEL[k]
	st.fire_k = k
	st.fuel_max = float(spec[1]) * world.rng.randf_range(0.8, 1.2)
	st.fuel = st.fuel_max
	st.set_burn(clampf(heat, 0.1, 1.0))
	if st.skind == StructureKind.ROOF:
		st.house_dark()  # the house is on fire: its lamps go out
	if k == "wreck":
		_load_rounds(st)
	burning.append([st, st.position, st.radius + 2.5, _turn()])
	_stamp(st.position, st.radius + 2.5, 1)
	world.stat("fire_" + k)
	if st.team >= 0 and st.is_player_building():
		world.send_msg(st.team, "alert", "%s is on fire at %s! Engineers can put it out." % [st.display_name(), Defs.grid_ref(st.position)], st.position)
	return true


## A blast at p (size as Fx.EXPLODE, r its radius): the flash and the burning
## fragments may set alight what's close, and a heavy round on open grass or
## in the woods may start a grass fire.
func blast(p: Vector3, size: float, r: float) -> void:
	var k := clampf((size - 0.6) / 1.6, 0.0, 1.0)  # a grenade 0.25, a mortar bomb 0.4-0.6, a shell or a bomb ~1
	if k <= 0.0:
		return
	if wet:
		k *= 0.3
	for st: Variant in world.structures_near(p, r + 3.0):
		if st.gone or st.burn > 0.0 or st.burnt:
			continue
		var fk: String = st.fire_kind()
		if fk == "":
			continue
		var d := box_dist(st, p)
		if d > r:
			continue
		var chance := float(FUEL[fk][0]) * (0.15 + 0.85 * k) * (1.0 - d / r)
		if world.rng.randf() < chance:
			ignite(st, 0.2 + 0.4 * k)
	if p.y < world.ground_y(p) + 1.6 and not wet and size >= 1.15:
		var woods: bool = world.terrain.woods[world.terrain.idx_of(p)] > 0
		if world.rng.randf() < 0.28 * k * (1.6 if woods else 1.0) and _grass_at(p):
			start_patch(p, world.rng.randf_range(1.6, 2.4) + size * 0.5, world.rng.randf_range(14.0, 24.0), 0)
			world.stat("grass_fire_lit")


## A grass fire at p, r across, burning for `life` seconds. `fuel` is how
## much there is to burn there, 0..1 (fuel_at when not given): it sets how
## fierce the flames look, not how the fire behaves.
func start_patch(p: Vector3, r: float, life: float, gen: int, fuel := -1.0) -> void:
	var at := Vector3(p.x, world.ground_y(p), p.z)
	patches.append([at, r, life, gen, _turn()])
	_stamp(at, r + 1.0, 1)
	if fuel < 0.0:
		fuel = fuel_at(at)
	world.fx_event([Fx.FIRE, at, r, life, snappedf(fuel, 0.05)])
	world.stat("grass_fire")


## A vehicle brewing up at p: its tanks split and burning fuel runs out
## round it, downhill if the ground falls away, and sets the grass going
## there (more often the more fuel: `k` 1 a car or truck, more for a tank or a
## helicopter that came down hard). Nothing catches on a road, in the town or
## in the rain.
func fuel_spill(p: Vector3, k: float) -> void:
	if wet or patches.size() >= MAX_PATCHES:
		return
	if world.rng.randf() >= clampf(0.45 * k, 0.0, 0.9):
		return
	# (it runs off downhill: the lowest of the ground a couple of metres round)
	var at := p
	var low: float = world.ground_y(p)
	for i in 6:
		var q: Vector3 = p + Vector3(cos(i * TAU / 6.0), 0.0, sin(i * TAU / 6.0)) * 2.5
		var h: float = world.ground_y(q)
		if h < low - 0.05:
			low = h
			at = q
	if not _grass_at(at):
		return
	# (grass soaked in fuel burns far fiercer than the grass alone)
	start_patch(at, world.rng.randf_range(2.2, 3.2) * sqrt(k), world.rng.randf_range(16.0, 26.0), 0, maxf(fuel_at(at), 0.8))
	world.stat("fuel_spill_fire")


## Is there a fire close enough to p to burn a man standing there?
func hot_at(p: Vector3) -> bool:
	var cx := int((p.x + MapDims.HALF) / CELL)
	var cz := int((p.z + MapDims.HALF) / CELL)
	if cx < 0 or cz < 0 or cx >= _hn or cz >= _hn:
		return false
	return hot[cz * _hn + cx] > 0


## How far p is from st's footprint (0 inside it).
static func box_dist(st: Structure, p: Vector3) -> float:
	var l := Basis(Vector3.UP, -st.yaw) * (p - st.position)
	var dx := maxf(absf(l.x) - st.foot.x, 0.0)
	var dz := maxf(absf(l.z) - st.foot.y, 0.0)
	return sqrt(dx * dx + dz * dz)


## When a new fire burns on and when it gives off its heat: [seconds since it
## last did the one, how many of those until it does the other]. Every fire has
## its own, spread evenly over the second whatever number are lit, or a burning
## street would do all its work in the one tick.
func _turn() -> PackedFloat64Array:
	_lit += 1
	var part := fposmod(_lit * 0.618034, 1.0) * BEAT
	return PackedFloat64Array([fposmod(part, 1.0) * TICK, floorf(part) + 1.0])


## Moves a fire's turn on by dt: the seconds it has to burn on by now, or -1
## while it isn't its turn. It gives off its heat too once the count is at 0.
static func _wait(turn: PackedFloat64Array, dt: float) -> float:
	turn[0] += dt
	if turn[0] < TICK:
		return -1.0
	var step := turn[0]
	turn[0] = 0.0
	turn[1] = turn[1] - 1.0 if turn[1] > 0.0 else BEAT - 1.0
	return step


## Tells the routes of the next few cells: a cell's weight changes on three
## grids and the graphs over them, and a big fire's eighty or so at once were
## up to 2.5 ms.
func _heat_up() -> void:
	var upto := mini(_heated + HEAT_CELLS, _heating.size())
	for i in range(_heated, upto):
		world.nav.heat_cell(_heating[i] >> 1, 1 if _heating[i] & 1 else -1)
	_heated = upto
	if _heated == _heating.size() and _heated > 0:
		_heating.clear()
		_heated = 0


func tick(dt: float) -> void:
	_heat_up()
	for i in range(burning.size() - 1, -1, -1):
		var bt: Array = burning[i]
		var st: Structure = bt[0]
		var turn: PackedFloat64Array = bt[3]
		var step := _wait(turn, dt)
		if step >= 0.0 and not st.gone:
			_burn(st, step, turn[1] <= 0.0)
		if st.gone or st.burn <= 0.0:
			burning.remove_at(i)
			_stamp(bt[1], bt[2], -1)
	for i in range(patches.size() - 1, -1, -1):
		var pt: Array = patches[i]
		var turn: PackedFloat64Array = pt[4]
		var step := _wait(turn, dt)
		if step < 0.0:
			continue
		pt[2] = float(pt[2]) - step
		if float(pt[2]) <= 0.0:
			patches.remove_at(i)
			_stamp(pt[0], float(pt[1]) + 1.0, -1)
		elif turn[1] <= 0.0:
			_patch_beat(pt)
	_t += dt
	if _t < TICK:
		return
	_t = 0.0
	smokes.clear()
	for bt: Variant in burning:
		var bs: Structure = bt[0]
		var pall := float(FUEL[bs.fire_k][3]) * bs.burn
		if bs.burn > 0.45 and pall > 1.2:
			smokes.append([bs.position + WIND * pall * 1.3 + Vector3(0, 1.4, 0), pall])
	for pt: Variant in patches:
		var pr := float(pt[1]) * 0.9 * clampf(float(pt[2]) / 4.0, 0.3, 1.0)
		smokes.append([(pt[0] as Vector3) + WIND * pr + Vector3(0, 1.2, 0), pr])


func _burn(st: Structure, dt: float, beat: bool) -> void:
	var spec: Array = FUEL[st.fire_k]
	var flam := float(spec[0])
	var left := st.fuel / maxf(st.fuel_max, 1.0)
	# it takes hold over several seconds, roars, then dies down to embers as
	# the last of the fuel goes
	var want := 1.0 if left > 0.3 else 0.08 + 0.92 * left / 0.3
	if wet:
		want *= 0.6
	var b := st.burn
	b = move_toward(b, want, dt * ((0.07 + 0.1 * flam) if b < want else 0.3))
	st.fuel -= dt * b
	# the fire eats it: what burns away is gone about when the fuel is, a snag
	# or a shell is left standing with what the fire didn't take
	var eat := dt * b / maxf(st.fuel_max, 1.0)
	match String(spec[2]):
		"ash":
			st.hp -= st.max_hp * eat * 1.05
		"stands":
			st.hp -= st.max_hp * eat * 0.45
		_:
			if st.fire_k != "wreck":  # (a hulk's armour isn't what's burning)
				st.hp = maxf(minf(st.hp, st.max_hp * 0.3), st.hp - st.max_hp * eat * 0.7)
	st.net_dirty = true
	if st.hp <= 0.0:
		st.hp = 0.0
		st.set_burn(0.0)
		if st.fire_k in ["roof", "church_roof", "watchtower", "barracks"]:
			_fall_shower(st)
		st.burned_down()
		return
	if st.fuel <= 0.0:
		st.set_burn(0.0)
		if String(spec[2]) in ["snag", "shell"]:
			st.char_out()
		return
	st.set_burn(b)
	if st.cook_left > 0 and b > 0.5:
		# (about one every three seconds while it's roaring)
		if world.rng.randf() < dt * COOK_RATE:
			cook(st)
	if beat:
		if b > 0.25:
			_scorch(st.position, b, func(p: Variant) -> Variant: return box_dist(st, p), st.radius + 3.0, 1.0 + 1.2 * b, st.fire_k in ["roof", "church_roof"])
		if b > 0.45:
			_spread(st, b)
		if b > 0.6:
			_brands(st, b)


## Ammunition cooking off in a burning hull (Structure.cook_left). A tank or
## IFV knocked out with its magazine intact burns with its rounds going off
## one at a time as the heat reaches them: mostly a sharp crack and a spray of
## sparks and fragments out of the hatches, now and then a whole round going
## up, and the first may vent as a jet of flame roaring out of the turret for
## a couple of seconds. An ammunition truck is far worse. A light vehicle's
## belts only crackle. (A tank whose magazine went up all at once and blew the
## turret off has nothing left to cook.) Nobody should be near: the fragments
## carry a few metres, and the heat keeps men off already (hot_at).
const COOK_RATE := 0.33


## How much is still aboard to cook off, from what the wreck used to be.
func _load_rounds(st: Structure) -> void:
	var vd: Dictionary = Defs.VEHICLES.get(st.vk, {})
	if vd.is_empty() or st.turret_off:
		return
	if String(vd.get("service", "")) == "ammo":
		st.cook_left = world.rng.randi_range(14, 22)
		st.cook_big = 0.35
	elif bool(vd.get("cannon", false)):
		st.cook_left = world.rng.randi_range(8, 14)
		st.cook_big = 0.18
	elif String(vd.get("mg", "")) != "" and int(vd.get("armor", 0)) >= 1 and int(vd.get("weight", 0)) >= 1:
		# an IFV's or APC's racks of autocannon rounds and its missiles
		st.cook_left = world.rng.randi_range(6, 10)
		st.cook_big = 0.08
	elif String(vd.get("mg", "")) != "":
		st.cook_left = world.rng.randi_range(3, 6)
		st.cook_big = 0.0


## One round cooks off in the burning wreck st.
func cook(st: Structure) -> void:
	if st.cook_left <= 0:
		return
	var first := st.cook_big > 0.0 and st.cook_left >= 8 and not st.has_meta(&"cooked")
	st.set_meta(&"cooked", true)
	st.cook_left -= 1
	world.stat("wreck_cook_off")
	var l := Vector3(world.rng.randf_range(-0.6, 0.6) * st.foot.x, maxf(st.size.y, 1.2) * 0.75, world.rng.randf_range(-0.5, 0.5) * st.foot.y)
	var p := st.position + Basis(Vector3.UP, st.yaw) * l
	# (from the ground up, not from the hulk's own height as well: a wreck on a rise
	# had its flame hanging in the sky as far over it as it stood above the plain)
	p.y = world.ground_y(st.position) + l.y
	if not first and world.rng.randf() < st.cook_big:
		# a whole round goes up: a fireball out of the hull, and the
		# fragments of it
		world.stat("wreck_cook_off_big")
		world.combat.explode(p, {"dmg": 60.0, "radius": 4.5, "fling": 5.0, "src": null, "size": 1.0, "vfx": "fuel"})
		return
	# a crack and a spray of sparks and bits out of the hatches; the first
	# vents as a jet of flame up out of the turret
	world.fx_event([Fx.COOK_OFF, p, 1.0 if first else world.rng.randf_range(0.3, 0.7), 2.6 if first else 0.0])
	for s in world.soldiers_near(p, 3.5):
		if s.life == Soldier.Life.DEAD or s.life == Soldier.Life.HIDDEN:
			continue
		var d := Defs.flat(s.position - p).length()
		if d < 3.0 and world.rng.randf() < 0.6:
			s.take_damage(world.rng.randf_range(8.0, 22.0) * (1.0 - d / 3.5), null, Defs.flat(s.position - p).normalized(), "explosion")
		s.flinch_from(p, d, 3.5)


## Heat and sparks off a fire at full blaze: whatever will burn nearby may
## catch, much more readily downwind.
func _spread(st: Structure, b: float) -> void:
	var reach := 2.0 + 3.0 * b + (1.5 if st.fire_k in ["roof", "church_roof", "watchtower", "tree"] else 0.0)
	for o: Variant in world.structures_near(st.position, reach + st.radius + 6.0):
		if o == st or o.gone or o.burn > 0.0 or o.burnt:
			continue
		var k: String = o.fire_kind()
		if k == "" or float(FUEL[k][0]) <= 0.0:
			continue
		var d := maxf(box_dist(o, st.position) - st.radius * 0.5, 0.0)
		if d > reach:
			continue
		var dir := Defs.flat(o.position - st.position).normalized()
		var rise: float = world.ground_y(o.position) - world.ground_y(st.position)
		var p := 0.1 * float(FUEL[k][0]) * b * (1.0 - d / reach) * (1.0 + 0.9 * dir.dot(WIND)) \
			* slope_factor(rise, Defs.flat(o.position - st.position).length())
		if wet:
			p *= 0.25
		if world.rng.randf() < p:
			ignite(o, 0.15)
	# and a vehicle parked against it: the heat off a burning house or a wreck
	# brewing up blisters the paint and sets the tyres going
	for v in world.vehicles_near(st.position, reach + st.radius):
		var vd := maxf(box_dist(st, v.position) - 1.2, 0.0)
		if vd < reach * 0.6:
			v.scorch(b * (1.0 - vd / (reach * 0.6)) * (0.25 if wet else 0.6))


## Fire runs uphill: its flames lean into the slope above it and dry and
## heat what's there before they reach it, and runs slowly down. How much
## likelier it is to catch something `rise` metres higher over `run` metres
## (lower: less likely): about half again up a one-in-five slope, at most
## two and a half times, never below two fifths.
static func slope_factor(rise: float, run: float) -> float:
	return 1.0 + clampf(rise / maxf(run, 1.0) * 2.5, -0.6, 1.5)


## The way uphill from p, as steep as the ground is (rise over run, on the
## flat): zero on level ground.
func upslope(p: Vector3) -> Vector3:
	var e := 3.0
	var gx: float = world.ground_y(p + Vector3(e, 0, 0)) - world.ground_y(p - Vector3(e, 0, 0))
	var gz: float = world.ground_y(p + Vector3(0, 0, e)) - world.ground_y(p - Vector3(0, 0, e))
	var g := Vector3(gx, 0.0, gz) / (2.0 * e)
	return g if g.length() > 0.02 else Vector3.ZERO


## Firebrands off a fire at full blaze, once a second: now and then one
## comes down downwind, beyond the heat's reach, and may set alight what it
## lands on (a roof, a tree, a crate stack) or the dry grass.
func _brands(st: Structure, b: float) -> void:
	var rate := float(BRANDS.get(st.fire_k, 0.0))
	if rate <= 0.0:
		return
	var p := BRAND_RATE * rate * b * (0.2 if wet else 1.0)
	if world.rng.randf() >= p:
		return
	var land := brand_landing(st)
	if not Defs.in_map(land, 2.0):
		return
	land.y = world.ground_y(land)
	var top := st.position + Vector3(0, maxf(st.size.y, 2.0) * 0.8, 0)
	world.stat("firebrand")
	world.fx_event([Fx.FIREBRAND, top, land])
	land_brand(land, st)


## A burning roof or tower falling in throws up a great shower of sparks
## and burning brands, which rain down all round it, thickest downwind: the
## moment a fire most often leaps to the next house.
func _fall_shower(st: Structure) -> void:
	world.stat("fire_fall_shower")
	var top := st.position + Vector3(0, maxf(st.size.y, 2.0) * 0.8, 0)
	for i: int in (2 if wet else world.rng.randi_range(3, 5)):
		var dir: Vector3 = Basis(Vector3.UP, world.rng.randf_range(-PI, PI)) * Vector3.FORWARD
		dir = (dir + WIND * 1.2).normalized()
		var land: Vector3 = Defs.flat(st.position) + dir * (st.radius * 0.6 + world.rng.randf_range(3.0, 12.0))
		if not Defs.in_map(land, 2.0):
			continue
		land.y = world.ground_y(land)
		world.fx_event([Fx.FIREBRAND, top, land])
		land_brand(land, st)


## Where the next brand off `st` comes down (on the flat): downwind, past
## the reach of its heat (_spread), further off a tall fire.
func brand_landing(st: Structure) -> Vector3:
	# (the taller the fire, the higher they go and the further they're carried)
	var lift := 1.35 if st.fire_k in ["roof", "church_roof", "tree", "watchtower"] else 1.0
	var reach: float = world.rng.randf_range(BRAND_REACH.x, BRAND_REACH.y) * lift * (0.6 + BREEZE)
	# (most within a few degrees either side of the wind, some caught by an eddy)
	var dir: Vector3 = Basis(Vector3.UP, world.rng.randf_range(-0.35, 0.35) * (1.0 + world.rng.randf())) * WIND
	return Defs.flat(st.position) + dir * (st.radius * 0.6 + reach)


## A burning brand comes down at p (from the fire `src`): it may set alight
## whatever will burn there, or start the grass smouldering into a fire.
func land_brand(p: Vector3, src: Structure = null) -> void:
	var best: Structure = null
	var best_k := ""
	var best_d := 2.5
	for o: Variant in world.structures_near(p, 8.0):
		if o == src or o.gone or o.burn > 0.0 or o.burnt:
			continue
		var k: String = o.fire_kind()
		if k == "" or float(FUEL[k][0]) <= 0.0:
			continue
		var d := box_dist(o, p)
		if d < best_d:
			best = o
			best_k = k
			best_d = d
	if best != null:
		# (dry timber and thatch take one readily; a tree in leaf seldom)
		if world.rng.randf() < 0.4 * float(FUEL[best_k][0]) * (0.3 if wet else 1.0):
			if ignite(best, 0.12):
				world.stat("fire_spot")
		return
	if wet or patches.size() >= MAX_PATCHES or not _grass_at(p):
		return
	for o: Variant in patches:
		if Defs.flat((o[0] as Vector3) - p).length() < float(o[1]) + 1.0:
			return  # (it's burning there already)
	if world.rng.randf() < 0.12:
		start_patch(p, world.rng.randf_range(1.2, 1.8), world.rng.randf_range(10.0, 16.0), 1)
		world.stat("fire_spot_grass")


## A grass fire, about once a second: it sets alight what stands in it, burns the
## men in it and may creep on downwind.
func _patch_beat(pt: Array) -> void:
	var c: Vector3 = pt[0]
	var r: float = pt[1]
	var life: float = pt[2]
	var b := clampf(life / 4.0, 0.2, 1.0)  # (it dies down at the end)
	_scorch(c, b, func(p: Variant) -> Variant: return maxf(Defs.flat(p - c).length() - r * 0.8, 0.0), r + 2.0, 1.0, false)
	for st: Variant in world.structures_near(c, r + 4.0):
		if st.gone or st.burn > 0.0 or st.burnt:
			continue
		var fk: String = st.fire_kind()
		if fk != "" and box_dist(st, c) < r + 0.8 and world.rng.randf() < 0.12 * float(FUEL[fk][0]):
			ignite(st, 0.15)
	for v in world.vehicles_near(c, r + 3.0):
		var vd := Defs.flat(v.position - c).length() - r
		if vd < 1.0:
			v.scorch(b * clampf(1.0 - vd, 0.3, 1.0))
	if int(pt[3]) >= 2 or patches.size() >= MAX_PATCHES or life < 5.0 or world.rng.randf() > 0.05:
		return
	# the grass downwind catches (a strike's fire creeps on a way, then dies out:
	# about one more patch for each a shell starts)
	# (and runs up a slope: the way it goes leans uphill as much as downwind
	# where the ground's steep)
	var up := upslope(c)
	var lean := (WIND + up * clampf(up.length() * 4.0, 0.0, 1.5)).normalized() if up != Vector3.ZERO else WIND
	var dir := Basis(Vector3.UP, world.rng.randf_range(-1.1, 1.1)) * lean
	var np: Vector3 = c + dir * r * world.rng.randf_range(1.3, 1.8)
	if not Defs.in_map(np, 6.0) or not _grass_at(np):
		return
	for o: Variant in patches:
		if Defs.flat((o[0] as Vector3) - np).length() < float(o[1]) * 1.1:
			return
	start_patch(np, r * world.rng.randf_range(0.85, 1.05), world.rng.randf_range(12.0, 20.0), int(pt[3]) + 1)
	world.stat("grass_fire_spread")


## Burns the men within `r` of a fire (dist_fn: how far a point is from it)
## and sends them back out of the heat. A roof fire burns whoever's in the
## house under it.
func _scorch(c: Vector3, b: float, dist_fn: Callable, near: float, r: float, roof: bool) -> void:
	for s in world.soldiers_near(c, near + r):
		if s.life == Soldier.Life.DEAD or s.life == Soldier.Life.HIDDEN:
			continue
		var d: float = dist_fn.call(s.position)
		if d > r:
			continue
		var k := 1.0 - d / r
		if OS.has_environment("FL_DEBUG_FIRE"):
			print("FIRE burns %s life=%d task=%s act=%d mounted=%s d=%.1f hp=%.0f" % [s.sname, s.life, s.task, s.act, str(s.mounted != null), d, s.hp])
		s.take_damage((3.0 + 12.0 * k) * b * (0.6 if roof else 1.0), null, Defs.flat(s.position - c).normalized(), "fire")
		SoldierReflexes.flee_fire(s, c)
		world.stat("fire_burns")


## Plain grass or the woods (not a road, the town's paving, mud, water or a trench).
func _grass_at(p: Vector3) -> bool:
	if not Defs.in_map(p, 2.0) or world.town_rect.has_point(Vector2(p.x, p.z)):
		return false
	var tm: TerrainMap = world.terrain
	var i := tm.idx_of(p)
	# (nor a shell hole: the turf there is blown away and buried, bare earth that won't carry a fire)
	if tm.trench[i] > 0 or tm.solid[i] > 0 or tm.crater[i] > 0:
		return false
	if world.water and not world.water.is_empty() and world.water.wet_at(p):
		return false
	return tm.base[i] == TerrainMap.GROUND or tm.base[i] == TerrainMap.WOODS


## How much a fire on the ground at p has to burn, 0..1. Open grass is light
## fuel: it carries a low creeping line of flame that is gone in moments,
## mostly smoke and a glowing edge. Among trees there is undergrowth, scrub,
## bushes and dead wood, which stand up in flames well over a man's height.
func fuel_at(p: Vector3) -> float:
	var trees: int = world.terrain.woods[world.terrain.idx_of(p)]
	return 0.3 if trees <= 0 else clampf(0.55 + 0.12 * float(trees), 0.55, 1.0)


## Marks (d = 1) or clears (d = -1) the ground a fire makes too hot to stand
## on: no cover is taken there, and routes go round it (_heat_up).
func _stamp(p: Vector3, r: float, d: int) -> void:
	for idx in world.nav.cells_within(p, r - 0.5):
		_heating.append(idx * 2 + (1 if d > 0 else 0))
	var x0 := maxi(0, int((p.x - r + MapDims.HALF) / CELL))
	var x1 := mini(_hn - 1, int((p.x + r + MapDims.HALF) / CELL))
	var z0 := maxi(0, int((p.z - r + MapDims.HALF) / CELL))
	var z1 := mini(_hn - 1, int((p.z + r + MapDims.HALF) / CELL))
	for z in range(z0, z1 + 1):
		for x in range(x0, x1 + 1):
			var i := z * _hn + x
			hot[i] = clampi(hot[i] + d, 0, 255)
