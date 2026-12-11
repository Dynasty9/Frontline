class_name Structure
extends Entity
## Anything static: map cover (walls, houses, crates, cars, wrecks, trees) and
## player buildings. Every structure is built from box "parts" which give it
## collision (bullets/LOS), nav blocking and the cover points soldiers evaluate.

const C_STONE := Color(0.56, 0.53, 0.48)
const C_CONCRETE := Color(0.5, 0.49, 0.46)  # weathered, not new-white
const C_SAND := Color(0.62, 0.55, 0.38)
const C_WOOD := Color(0.5, 0.36, 0.22)
const C_DIRT := Color(0.36, 0.29, 0.2)
const C_STEEL := Color(0.25, 0.26, 0.27)
const C_OLIVE := Color(0.3, 0.34, 0.22)
const HOUSE_COLORS := [Color(0.72, 0.66, 0.55), Color(0.66, 0.6, 0.52), Color(0.62, 0.5, 0.4), Color(0.75, 0.72, 0.66), Color(0.55, 0.52, 0.47)]
const C_TOWN_FLAG := Color(0.86, 0.8, 0.56)  # a town's own colours, flown while nobody holds it
const CAR_COLORS := [Color(0.5, 0.15, 0.12), Color(0.2, 0.3, 0.45), Color(0.75, 0.72, 0.65), Color(0.3, 0.32, 0.28), Color(0.6, 0.5, 0.2)]
## The small works put up by the dozen: nobody reports them finished or under fire.
const LINE_WORKS := ["trench", "sandbags", "wire", "mines", "tank_trap", "concrete_wall", "hesco", "barricade", "camo_net"]
## How far round an ammo cache men fill their pouches from it, and how much
## is in it (a man topping up draws one a second).
const CACHE_REACH := 7.0
const CACHE_STOCK := 160.0
## Kinds with work in sim(). Include unfinished and neutral buildings in the
## world's index: completion and capture change their eligibility in place.
const SIM_KINDS := ["fob", "depot", "town", "barracks", "factory", "research", "helipad", "dock",
	"medic_tent", "mg_nest", "watchtower", "hmg_nest", "mortar_pit", "at_post", "mines", "ammo_cache", "bridge"]

var skind := ""
var size := Vector3.ONE
var yaw := 0.0
var variant := 0
var built := true
var progress := 1.0
var sname := ""
var radius := 1.0
var foot := Vector2.ONE  # half extents of the footprint
var parts: Array = []
var cover_pts := PackedVector3Array()
# fighting positions round it (see Cover): where a man stands, which way he
# faces (across the barrier), how high it is there, and how he uses it
var anc_p := PackedVector3Array()
var anc_n := PackedVector3Array()
var anc_h := PackedFloat32Array()
var anc_k := PackedByteArray()
var nav_cells: Array = []
var hash_cells: Array = []
var body: StaticBody3D
var model: Node3D
var view_active := true
var defer_view := false
var _toss_received_ms := 0
var smashable := true
var indestructible := false

# FOB / economy
var supply := 0.0
var wrecked := false
var cap_prog := 0.0
var cap_team := -1
## A wrecked FOB still being shelled: how far it has gone to being razed,
## 0 to 1 (Defs.FOB_RAZE_HP of damage after it was wrecked). Engineers who
## start repairing it clear the rubble back first. (The host's alone: its
## side is warned by radio.)
var raze := 0.0
var completed_order := 0
var supply_parent: Structure = null
var road := PackedVector3Array()
var truck: Vehicle = null
var truck_t := 4.0
var supply_status := "OK"
var _alert_t := 0.0
# a town or village's supply dump ("town"; variant 1 is the town, 0 a village):
# the ground that has to be held to take the place, and how much of it still
# stands (its houses' roofs, against how many there were)
var zone_c := Vector3.INF
var zone_r := 0.0
var houses0 := -1
var intact := 1.0
var _house_t := 0.0
# production / research
var queue: Array = []
var queue_items: Array = []
var queue_frac := 0.0
var rally := Vector3.INF
var prod_status := ""
# special buildings
var gunner: Soldier = null
var perched: Array = []  # (server) a tower's places up top, the man in each (Vantage)
var _spin: Node3D  # (view) the radar's antenna, turning on its pedestal
var manned := false  # a watchtower with a lookout up it (sees further: Vision)
var inside: Array = []
var inside_n := 0
var bearers: Array = []
var bearer_t := 0.0
var _tick_t := 0.0
var label_h := 0.0  # height of the name plate the HUD draws over FOBs and depots (0: none)
var tilt := Vector2.ZERO  # wrecks and tossed cars can lie at an angle: (pitch, roll)
var toss = null  # [from pos, from yaw, velocity, spin] while it's flying (clients animate it)
var vk := ""  # what a wreck used to be
var wreck_turret_yaw := INF
var wreck_finish := {}
var turret_off := false  # (a wreck) its ammunition went up and blew the turret off (_blow_turret)
var cook_left := 0  # (server, a burning wreck) rounds still to cook off in it (Fires.cook)
var cook_big := 0.0  # (server) the chance one of them goes up whole rather than popping
var recycle_t := -1.0  # (a battle's wreck) when it began to settle into the ground and go (Leftovers), -1 standing
var batter := 0  # (a wreck) how far it's been shot apart since: 1 battered, 2 gutted (_batter)
var batter_t := 0.0  # when it last got worse
var _battered := 0  # (view) how far the model shows it
var _wk: VehicleModels  # (view, a wreck) its model's parts, to break it up further as it's hit
var _turret_t0 := NAN  # (view) when its turret was thrown, if not when it was knocked out
var _rest_y := 0.0  # (view) the model's height as it lies, before it settles into the ground
var _wreck_soot: ShaderMaterial
var _loose_turret: Node3D
var _turret_soot: ShaderMaterial  # (view) the thrown turret's own burn, charred all over
var _turret_seat := Transform3D.IDENTITY
var _turret_rest := Transform3D.IDENTITY
const TURRET_FLIGHT := 1.6
const TURRET_SETTLE := 0.7
var bent_skirts := 0
## (a roof over a house's wing) the roof whose looks it shares, so its
## covering, tint and pitch match the house's: that roof's eid (0: its own)
var look := 0
## (a roof over a house in a terrace) which of its ends it shares with the
## house next door: 1 the -x end, 2 the +x end (MapGen._house). Its storeys
## have no windows there, and it has a gable there, never a hip.
var party := 0
## (a furnished floor) which of its walls the door is in: 0 the front (-z), 1
## the back, 2 the -x end, 3 the +x end; -1 not known. It's laid out from it.
var entry := -1
## (a shop's walls) fitted out inside as a shop's, not a house's: shelving
## where a house has its wardrobe, a blind or nothing at its windows.
var shop := false
## (a house's long wall) which of its ends is a corner of the house, which it
## closes and dresses (BuildingWalls.corner): 1 its -x end, 2 its +x end.
var ends := 0
var door_shut := false  # (a house's doorway) its doors are shut: the first man through kicks them in, or just opens them
var _door_kicked := false
var _door_leaves: Array = []  # (view) the door leaves: [hinge pivot, how far it swings open]
var _flag: MeshInstance3D
var _vis_cache := true
var burn := 0.0  # how hard it's burning, 0..1 (every peer; see Fires)
var burnt := false  # burnt out: a charred snag, a burnt-out car - it won't burn again
var dark := false  # (a house's walls and roof) the lights are out: a ruin, or a house hit, holed or burning
var _lit_glass := false  # (view) its model has a lamp lit behind glass somewhere, to put out when it goes dark
## (view) Its lamp-lit windows as its model was built, in the model's space
## (BuildingKit.lamp): WindowLights lights the street outside them by night.
var lamps: Array = []
var fire_k := ""  # (server) what it burns as, once lit (Fires.FUEL)
var fuel := 0.0  # (server) seconds of full blaze left
var fuel_max := 0.0
var _wreck_engine_deck := Vector3.INF
var _wreck_reach := 1.0  # how far the fire's burn spreads from it (see VehicleModels.spread_soot)
var _burn_source := Vector3.INF  # (model space) where a wreck's fire took hold, if not its engine deck
var _fire_fx: Node3D  # (view) its flames, embers, smoke and glow
var _fire_shown := -1  # (view) the burn level the effects were last set for
var _char := 0.0  # (view) how charred it looks, 0..1
var _char_mats: Array = []  # (view) its materials with the char on them
var _streamed := false  # (view) _build_model is bringing it into view (see _vehicle_model)


func _build_camera_mounts() -> void:
	_add_exterior_cameras(self, size)


func ekind() -> String:
	return "structure"


func is_static() -> bool:
	return true


func display_name() -> String:
	if skind == StructureKind.BRIDGE:
		return BridgeModels.title(variant)
	if skind == StructureKind.FOB:
		return "FOB " + sname
	if skind == StructureKind.DEPOT:
		return Defs.TEAM_NAMES[team] + " HQ"
	if skind == StructureKind.TOWN:
		return sname
	if Defs.BUILDINGS.has(skind):
		return Defs.BUILDINGS[skind].name
	match skind:
		StructureKind.CHURCH:
			return "Church tower"
		StructureKind.CLOCKTOWER:
			return "Clock tower"
		StructureKind.RADAR:
			return "Radar mast"
		StructureKind.ROOF_LADDER:
			return "Roof ladder"
	return skind.capitalize()


## How far `p` is from the footprint, on the ground (0 inside it).
func box_dist(p: Vector3) -> float:
	var l := Basis(Vector3.UP, -yaw) * Defs.flat(p - position)
	return Vector2(maxf(0.0, absf(l.x) - foot.x), maxf(0.0, absf(l.z) - foot.y)).length()


func is_player_building() -> bool:
	return Defs.BUILDINGS.has(skind) or skind == StructureKind.DEPOT


func apply_props(d: Dictionary) -> void:
	var old_depth := trench_depth() if skind == StructureKind.TRENCH else 0.0
	var light := d.has("burnt") or d.has("door") or d.has("pos") or d.has("yaw") or d.has("size") or d.has("variant") or d.has("toss")
	if light:
		_probes_changed()  # (where it was)
	if world and world.structure_view:
		world.structure_view.unbatch(self)
	if d.has("skind"):
		skind = d.skind
	if d.has("team"):
		var was: int = team
		team = d.team
		if team != was and model:
			_recolor()  # (captured: the flag comes down)
	if d.has("owner"):
		owner_peer = d.owner
	if d.has("pos"):
		position = d.pos
	if d.has("yaw"):
		yaw = d.yaw
		rotation.y = yaw
	if d.has("size"):
		size = d.size
	if d.has("variant"):
		variant = d.variant
	if d.has("built"):
		built = d.built
	if d.has("progress"):
		progress = d.progress
	if d.has("hp"):
		hp = d.hp
	if d.has("max_hp"):
		max_hp = d.max_hp
	if d.has("sname"):
		sname = d.sname
	if d.has("supply"):
		supply = d.supply
	if d.has("queue"):
		queue_items = d.queue
	if d.has("seen"):
		seen_mask = d.seen
	if d.has("vk"):
		vk = d.vk
	if d.has("wreck_turret_yaw"):
		wreck_turret_yaw = d.wreck_turret_yaw
		bent_skirts = d.get("bent_skirts", 0)
	if d.has("wreck_finish"):
		wreck_finish = d.wreck_finish  # (built in its own paint, burnt out over it: _ruin)
	if d.has("turret_off"):
		turret_off = d.turret_off
	if d.has("batter_t"):
		batter_t = d.batter_t
	if d.has("batter"):
		batter = d.batter
		if batter > _battered and model and _wk != null:
			_batter_view(true)
	if d.has("recycle"):
		recycle_t = d.recycle
		if recycle_t >= 0.0 and model and view_active:
			set_process(true)
	if d.has("door"):
		door_shut = d.door
	if d.has("look"):
		look = d.look
	if d.has("party"):
		party = d.party
	if d.has("entry"):
		entry = d.entry
	if d.has("shop"):
		shop = d.shop
	if d.has("ends"):
		ends = d.ends
	if d.has("zc"):
		zone_c = d.zc
		zone_r = d.zr
	if d.has("tilt"):
		tilt = d.tilt
		if model:
			_apply_tilt()
	if d.has("toss"):
		_toss_received_ms = Time.get_ticks_msec()
		toss = d.toss
		if toss != null and model:
			_start_toss()
	if not srv and not parts.is_empty() and (d.has("toss") or d.has("built")):
		_compute_cover_pts()  # thrown somewhere else, or finished: its fighting positions moved
	if skind == StructureKind.TRENCH and not parts.is_empty():
		_trench_changed(old_depth)
	if skind == StructureKind.BRIDGE and (d.has("built") or d.has("progress")):
		_bridge_check()
	if skind == StructureKind.STONE_FORD and d.has("built"):
		_ford_check()
	if d.has("burnt"):
		var was := burnt
		burnt = d.burnt
		if burnt and not was and model:
			_rebuild_model()  # the snag or the shell the fire left
	if d.has("dark"):
		var was_dark := dark
		dark = d.dark
		if dark and not was_dark and model and _lit_glass:
			_rebuild_model()  # the same walls with the lamps out
	if d.has("holes"):
		holes = d.holes
		if model:
			_draw_holes()
	if light:
		_probes_changed()  # (and where it is, as it is now)


## The light probes round it trace again: burnt to a snag, a door flung open,
## thrown somewhere else (LightProbes). Only where there's a view to light.
func _probes_changed() -> void:
	if world and world.has_view and world.atmo and world.atmo.light_probes:
		world.atmo.light_probes.structure_changed(self)


func get_props() -> Dictionary:
	var d := {"skind": skind, "team": team, "owner": owner_peer, "pos": position, "yaw": yaw, "size": size,
		"variant": variant, "built": built, "progress": progress, "hp": hp, "max_hp": max_hp, "sname": sname,
		"supply": supply, "queue": queue_items, "seen": seen_mask, "vk": vk, "tilt": tilt, "toss": toss, "door": door_shut,
		"burnt": burnt, "dark": dark}
	if not holes.is_empty():
		d["holes"] = holes
	if skind == StructureKind.TOWN:
		d["zc"] = zone_c
		d["zr"] = zone_r
	if look > 0:
		d["look"] = look
	if party > 0:
		d["party"] = party
	if entry >= 0:
		d["entry"] = entry
	if shop:
		d["shop"] = true
	if ends > 0:
		d["ends"] = ends
	if is_finite(wreck_turret_yaw):
		d["wreck_turret_yaw"] = wreck_turret_yaw
		d["bent_skirts"] = bent_skirts
	if not wreck_finish.is_empty():
		d["wreck_finish"] = wreck_finish  # (every wreck, not just a tank's: the clients build it burnt out from this)
	if turret_off:
		d["turret_off"] = true
	if batter > 0:
		d["batter"] = batter
		d["batter_t"] = batter_t
	if recycle_t >= 0.0:
		d["recycle"] = recycle_t
	return d


func on_spawned() -> void:
	if size == Vector3.ONE:
		if Defs.BUILDINGS.has(skind):
			var s: Vector2 = Defs.BUILDINGS[skind].size
			size = Vector3(s.x, 3.0, s.y)
		else:
			match skind:
				StructureKind.DEPOT:
					size = Vector3(17, 3, 11)
				StructureKind.WRECK:
					size = Vector3(3.4, 2.0, 6.2)
				StructureKind.CAR:
					size = Vector3(1.8, 1.5, 4.2)
				StructureKind.CRATES:
					size = Vector3(2.5 if variant == 1 else 1.2, 1.2, 1.25)
				StructureKind.TREE:
					size = Vector3(0.6, 5.0, 0.6)
				StructureKind.TOWN:
					size = Vector3(3.6, 2.0, 2.4)
	_define_parts()
	foot = Vector2(size.x * 0.5, size.z * 0.5)
	if skind == StructureKind.TRENCH:
		foot.x += TrenchNet.HALF_W  # the hole runs on past the segment's ends
		foot.y = maxf(foot.y, 2.0)
	radius = foot.length() + 0.5
	# (a house's floor slab outlasts its walls; a quay is the harbour wall itself)
	indestructible = skind in [StructureKind.DEPOT, StructureKind.FLOOR, StructureKind.TOWN, StructureKind.STONE_FORD] or (skind == StructureKind.BRIDGE and variant == BridgeModels.QUAY)
	smashable = skind in [StructureKind.LOW_WALL, StructureKind.TALL_WALL, StructureKind.HOUSE_WALL, StructureKind.CRATES, StructureKind.CAR, StructureKind.TREE, StructureKind.SANDBAGS, StructureKind.CONCRETE_WALL, StructureKind.WIRE, StructureKind.RUBBLE, StructureKind.FENCE, StructureKind.BARRICADE]
	if srv:
		if max_hp <= 0.0 or (hp == 100.0 and max_hp == 100.0):
			max_hp = _default_hp()
			hp = max_hp if built else max_hp * 0.1
		world.nav.add_structure(self)
		if built or (skind == StructureKind.TRENCH and trench_depth() > 0.0):
			_make_body()
		if door_shut:
			world.add_door(self)
		if skind == StructureKind.AMMO_CACHE and supply <= 0.0:
			supply = CACHE_STOCK
	_compute_cover_pts()  # every peer: the move preview shows the same spots
	if skind == StructureKind.BRIDGE:
		_bridge_stage = _stage_of_bridge()
		_sync_deck()
	_ford_check()
	if world.has_view:
		if defer_view:
			view_active = false
			set_process(false)
		else:
			set_view_active(true)
	# a vehicle that has just brewed up burns where it died
	if srv and world.fires and variant >= 6 and skind in [StructureKind.WRECK, StructureKind.RUBBLE]:
		world.fires.ignite(self, 1.0)
	if srv and skind == StructureKind.WRECK and not wreck_finish.is_empty() and world.leftovers:
		world.leftovers.add(self)  # (in time it's recycled)


## FL_DEBUG_SLOW_BUILD=1: every piece whose model took more than 8 ms to
## build (on the main thread, in one frame) is printed.
static var _debug_slow := OS.has_environment("FL_DEBUG_SLOW_BUILD")
static var _build_started := 0
static var _build_stages := ""  # (FL_DEBUG_SLOW_BUILD) where the last build's time went


func set_view_active(value: bool) -> void:
	_finish_job()
	if world and world.structure_view:
		world.structure_view.unbatch(self, not value)
	view_active = value
	if value and not srv and (built or (skind == StructureKind.TRENCH and trench_depth() > 0.0)) and body == null:
		var bt := Time.get_ticks_usec()
		_make_body()
		if World.load_prof:
			World.lacc("collision bodies (structures)", bt)
	if value and (model == null or _sliced_model):
		var stamp := Time.get_ticks_usec() if _debug_slow or World.load_prof else 0
		if _sliced_model:
			_sliced_model = false
			stamp = 0  # (its time went in slices: see build_model_step)
		else:
			_streamed = true
			_build_model()
			_streamed = false
		_draw_holes()
		_update_visual()
		_apply_tilt()
		if toss != null and Time.get_ticks_msec() - _toss_received_ms < 2000:
			_start_toss()
		_burn_view()
		if World.load_prof:
			World.lacc("model: structure " + skind, stamp)
			World.lacc("models: all structures", stamp)
		if stamp and _debug_slow and Time.get_ticks_usec() - stamp > 8000:
			print("SLOW BUILD %.1f ms %s variant=%d size=%s at t=%.2f (%s)" % [(Time.get_ticks_usec() - stamp) / 1000.0, skind, variant, size, world.time, _build_stages])
	if _wreck_soot and value:
		_update_wreck_soot()
	if model:
		model.visible = value
	if not srv and body:
		body.collision_layer = Defs.L_COVER if value else 0
	if is_instance_valid(_fire_fx):
		_fire_fx.visible = value
	for wf in _window_fires:
		if is_instance_valid(wf):
			wf.visible = value
	for v in _vents:
		if is_instance_valid(v[0]):
			v[0].visible = value
	if is_instance_valid(_damage_fx):
		_damage_fx.visible = value
	set_process(value and (team >= 0 or not built or skind in SMOKE_KINDS or skind == StructureKind.ROOF or burn > 0.0 or _fire_fx != null or recycle_t >= 0.0))


func _default_hp() -> float:
	if Defs.BUILDINGS.has(skind):
		return Defs.BUILDINGS[skind].hp
	match skind:
		StructureKind.LOW_WALL:
			return 260.0 * size.x / 4.0
		StructureKind.TALL_WALL, StructureKind.HOUSE_WALL:
			return 600.0 * size.x / 4.0
		StructureKind.BRIDGE:
			return BridgeModels.hp_of(variant)
		StructureKind.CRATES:
			return 200.0
		StructureKind.CAR:
			return 300.0
		StructureKind.WRECK:
			# (a burnt-out hull is tough, but a few heavy shells or a dozen
			# rockets more break it up and, in the end, blow it apart: _batter)
			return 1500.0
		StructureKind.TREE:
			return 400.0
		StructureKind.RUBBLE:
			return 2000.0
		StructureKind.CHURCH:
			return 12000.0
		StructureKind.CLOCKTOWER:
			return 9000.0
		StructureKind.WATER_TOWER:
			return 2500.0
		StructureKind.RADAR:
			return 2200.0
		StructureKind.ROOF:
			return 450.0
		StructureKind.DEPOT:
			return 99999.0
	return 300.0


func on_despawn() -> void:
	_drop_stand_in()
	if srv and world.nav:
		world.nav.remove_structure(self)
	if srv and door_shut:
		world.remove_door(self)
	if _fire_fx:
		# blown apart or burnt away: what was alight smoulders where it stood
		world.fx.vfx.smoulder(_fire_fx, 25.0 if burn > 0.0 else 10.0)
		_fire_fx = null
	for wf in _window_fires:
		world.fx.vfx.smoulder(wf, 20.0, false)
	_window_fires.clear()
	_vents_out()


# --- parts ---------------------------------------------------------------------

## Which of the five cars a parked car is (its body and paint): `variant`,
## less the 6 it gains when it burns out, so a burnt-out hatchback is still a
## hatchback's shell. (Variant 5, a farm's tractor, takes the first car's paint.)
func _car_kind() -> int:
	return (variant - 6 if variant >= 6 else variant) % 5


func _part(p: Vector3, s: Vector3, nav: int, veh: int, cover := true, col := true, color := C_STONE, r := 0.0) -> Dictionary:
	return {"p": p, "s": s, "nav": nav, "veh": veh, "cover": cover, "col": col, "color": color, "r": r}


## A shop's display window (house wall variant 3): its sill (the top of the
## stall riser) and head (under the fascia: see BuildingShops.front), and how
## wide it is in a bay `L` long.
const SHOP_SILL := 0.7
const SHOP_HEAD := 2.35


static func shop_window_w(L: float) -> float:
	return maxf(1.3, L - 0.6)


func _define_parts() -> void:
	parts = []
	var L := size.x
	match skind:
		StructureKind.LOW_WALL:
			var c: Color = [C_STONE, Color(0.2, 0.29, 0.13), Color(0.58, 0.37, 0.28)][variant % 3]
			var h := (size.y if size.y > 0.2 else 1.0) if variant % 3 != 1 else 1.15
			parts = [_part(Vector3(0, h * 0.5, 0), Vector3(L, h, 0.5 if variant % 3 != 1 else 0.9), Nav.LOW, Nav.LOW, true, true, c)]
		StructureKind.TALL_WALL:
			parts = [_part(Vector3(0, 1.3, 0), Vector3(L, 2.6, 0.5), Nav.SOLID, Nav.LOW, true, true, C_CONCRETE)]
		StructureKind.CHURCH:
			# a parish church's west tower (its nave and chancel are house walls,
			# floors and roofs: see MapGen._church): its ground stage the west
			# porch - walls north, south and west, the west doorway open, the
			# nave's west door at its east side - and above it solid
			var tc := Color(0.6, 0.58, 0.53)
			var hw := L * 0.5
			var wt := CHURCH_TOWER_WALL
			var dw := CHURCH_WEST_DOOR
			var st := CHURCH_STAGE
			var pw := hw - wt - dw * 0.5
			parts = []
			for sx: float in [-1.0, 1.0]:
				parts.append(_part(Vector3(sx * (hw - wt * 0.5), st * 0.5, 0), Vector3(wt, st, size.z), Nav.SOLID, Nav.SOLID, true, true, tc))
				parts.append(_part(Vector3(sx * (dw * 0.5 + pw * 0.5), st * 0.5, -hw + wt * 0.5), Vector3(pw, st, wt), Nav.SOLID, Nav.SOLID, true, true, tc))
			parts.append(_part(Vector3(0, (st + CHURCH_DOOR_H) * 0.5, -hw + wt * 0.5), Vector3(dw, st - CHURCH_DOOR_H, wt), Nav.FREE, Nav.FREE, false, true, tc))
			parts.append(_part(Vector3(0, st + (size.y - st) * 0.5, 0), Vector3(L, size.y - st, size.z), Nav.FREE, Nav.FREE, false, true, tc))
			# the battlements round the leads: what a man up there (Vantage)
			# fights from behind, waist high to the merlons' tops
			for f in 4:
				var a := f * PI * 0.5
				var out := Vector3(sin(a), 0, cos(a))
				parts.append(_part(out * (hw - 0.05) + Vector3(0, size.y + 0.3 + 0.42, 0), Vector3(L + 0.3, 0.85, 0.3), Nav.FREE, Nav.FREE, false, true, tc, a))
		StructureKind.CLOCKTOWER:
			# the shaft, solid to the gallery floor; the gallery's parapet; the
			# roof on its corner piers (Vantage, BuildingLandmarks.clock_tower)
			var W := Vantage.CLOCK_W
			var G := Vantage.CLOCK_GALLERY
			var P := Vantage.CLOCK_PARAPET
			var E := Vantage.CLOCK_EAVES
			parts = [_part(Vector3(0, G * 0.5, 0), Vector3(W + 0.3, G, W + 0.3), Nav.SOLID, Nav.SOLID, true, true, C_STONE)]
			for f in 4:
				var a := f * PI * 0.5
				var out := Vector3(sin(a), 0, cos(a))
				parts.append(_part(out * (W * 0.5 - 0.11) + Vector3(0, G + P * 0.5, 0), Vector3(W - 0.5, P, 0.22), Nav.FREE, Nav.FREE, false, true, C_STONE, a))
			for cx: float in [-1.0, 1.0]:
				for cz: float in [-1.0, 1.0]:
					parts.append(_part(Vector3(cx * (W * 0.5 - 0.2), G + (E - G) * 0.5, cz * (W * 0.5 - 0.2)), Vector3(0.48, E - G, 0.48), Nav.FREE, Nav.FREE, false, true, C_STONE))
			parts.append(_part(Vector3(0, E + 1.0, 0), Vector3(W + 0.5, 2.0, W + 0.5), Nav.FREE, Nav.FREE, false, true, C_STONE))
		StructureKind.WATER_TOWER:
			# the tank (the legs are thin: the piers are what's in the way on the ground)
			var tb := Vantage.WATER_CATWALK - 0.2
			parts = [_part(Vector3(0, tb + 1.7, 0), Vector3(4.2, 3.6, 4.2), Nav.FREE, Nav.FREE, false, true, C_STEEL)]
			for sx: float in [-1.0, 1.0]:
				for sz: float in [-1.0, 1.0]:
					parts.append(_part(Vector3(sx * BuildingLandmarks.WATER_FOOT, 0.35, sz * BuildingLandmarks.WATER_FOOT), Vector3(0.8, 0.7, 0.8), Nav.SOLID, Nav.SOLID, true, true, C_CONCRETE))
		StructureKind.ROOF_LADDER:
			# a flat roof's parapet, to fight from behind (the roof itself is
			# looks only; Vantage); the ladder's too thin to stop anything
			var ph := 0.65
			var y := size.y + 0.2 + ph * 0.5
			for e: float in [-1.0, 1.0]:
				parts.append(_part(Vector3(0, y, e * (size.z * 0.5 - 0.04)), Vector3(size.x, ph, 0.18), Nav.FREE, Nav.FREE, false, true, C_STONE))
				parts.append(_part(Vector3(e * (size.x * 0.5 - 0.04), y, 0), Vector3(0.18, ph, size.z), Nav.FREE, Nav.FREE, false, true, C_STONE))
		StructureKind.RADAR:
			# the deck and the shelter on it, the piers its legs stand on
			var D := Vantage.RADAR_DECK
			var hut := Vantage.RADAR_HUT
			parts = [_part(Vector3(0, D - 0.08, 0), Vector3(Vantage.RADAR_HALF * 2.0, 0.16, Vantage.RADAR_HALF * 2.0), Nav.FREE, Nav.FREE, false, true, C_STEEL),
				_part(Vector3(0, D + hut.y * 0.5, 0), hut, Nav.FREE, Nav.FREE, false, true, C_STEEL)]
			for sx: float in [-1.0, 1.0]:
				for sz: float in [-1.0, 1.0]:
					parts.append(_part(Vector3(sx * Vantage.RADAR_FOOT, 0.35, sz * Vantage.RADAR_FOOT), Vector3(0.8, 0.7, 0.8), Nav.SOLID, Nav.SOLID, true, true, C_CONCRETE))
		StructureKind.HOUSE_WALL:
			var c: Color = HOUSE_COLORS[int(size.y) % HOUSE_COLORS.size()]
			var th := 0.4
			match variant:
				1:
					var w := 1.3
					var pier := (L - w) * 0.5
					parts = [
						_part(Vector3(-L * 0.5 + pier * 0.5, 1.5, 0), Vector3(pier, 3.0, th), Nav.SOLID, Nav.LOW, true, true, c),
						_part(Vector3(L * 0.5 - pier * 0.5, 1.5, 0), Vector3(pier, 3.0, th), Nav.SOLID, Nav.LOW, true, true, c),
						_part(Vector3(0, 0.5, 0), Vector3(w, 1.0, th), Nav.LOW, Nav.LOW, true, true, c),
						_part(Vector3(0, 2.5, 0), Vector3(w, 1.0, th), Nav.FREE, Nav.FREE, false, true, c),
					]
				2:
					var w := 1.9
					var pier := (L - w) * 0.5
					parts = [
						_part(Vector3(-L * 0.5 + pier * 0.5, 1.5, 0), Vector3(pier, 3.0, th), Nav.SOLID, Nav.LOW, true, true, c),
						_part(Vector3(L * 0.5 - pier * 0.5, 1.5, 0), Vector3(pier, 3.0, th), Nav.SOLID, Nav.LOW, true, true, c),
						_part(Vector3(0, 2.6, 0), Vector3(w, 0.8, th), Nav.FREE, Nav.FREE, false, true, c),
					]
					if door_shut:
						# the shut doors: no-one sees or shoots through them (men still
						# path through the doorway - see open_door)
						var dp := _part(Vector3(0, 1.05, DOOR_Z), Vector3(w, 2.1, 0.08), Nav.FREE, Nav.FREE, false, true, c)
						dp["door"] = true
						parts.append(dp)
				3:
					# a shop's display window: nearly the whole bay glazed over a low
					# stall riser (cover for a man kneeling), the fascia over it
					var w := shop_window_w(L)
					var pier := (L - w) * 0.5
					parts = [
						_part(Vector3(-L * 0.5 + pier * 0.5, 1.5, 0), Vector3(pier, 3.0, th), Nav.SOLID, Nav.LOW, true, true, c),
						_part(Vector3(L * 0.5 - pier * 0.5, 1.5, 0), Vector3(pier, 3.0, th), Nav.SOLID, Nav.LOW, true, true, c),
						_part(Vector3(0, SHOP_SILL * 0.5, 0), Vector3(w, SHOP_SILL, th), Nav.LOW, Nav.LOW, true, true, c),
						_part(Vector3(0, (3.0 + SHOP_HEAD) * 0.5, 0), Vector3(w, 3.0 - SHOP_HEAD, th), Nav.FREE, Nav.FREE, false, true, c),
					]
				_:
					parts = [_part(Vector3(0, 1.5, 0), Vector3(L, 3.0, th), Nav.SOLID, Nav.LOW, true, true, c)]
		StructureKind.FLOOR:
			# (a ruin's tiles under the ash and soot of the fire)
			parts = [_part(Vector3(0, 0.03, 0), Vector3(size.x, 0.06, size.z), Nav.FREE, Nav.FREE, false, false, Color(0.2, 0.195, 0.188) if variant == 1 else Color(0.45, 0.42, 0.38))]
		StructureKind.DOCK:
			# the boat shed over the slipway on the left (see DockModel); the
			# jetty runs out over the water in front
			parts = [_part(Vector3(-size.x * 0.5 + 2.9, 1.85, 0.35), Vector3(4.9, 3.7, size.z - 1.3), Nav.SOLID, Nav.SOLID, true, true, C_STEEL)]
		StructureKind.BRIDGE:
			# a road bridge (a deck between parapet walls) or a harbour quay
			# (an open concrete deck); size.x wide, size.z long
			var W := size.x
			var Lz := size.z
			# (a footbridge's deck keeps vehicles off: it would carry a man, not a lorry)
			var foot_v := BridgeModels.is_foot(variant)
			if variant != BridgeModels.QUAY and not built:
				parts = []  # (not across yet: the far bank is still to reach)
				return
			parts = [_part(Vector3(0, -0.25, 0), Vector3(W, 0.5, Lz), Nav.FREE, Nav.SOLID if foot_v else Nav.FREE, false, true, C_WOOD if variant in [BridgeModels.TIMBER, BridgeModels.PONTOON, BridgeModels.SUSPENSION] else C_CONCRETE)]
			# the solid sides a man can shelter behind: a concrete bridge's
			# parapets, a stone bridge's, a truss's bottom chords and kerbs,
			# a Bailey's panels (a timber, pontoon or footbridge's rails stop nothing)
			var side := {BridgeModels.GIRDER: [0.36, 0.9], BridgeModels.ARCH: [0.5, 1.05], BridgeModels.TRUSS: [0.4, 0.75], BridgeModels.BAILEY: [0.6, 1.15]}
			if side.has(variant):
				var t: float = side[variant][0]
				var h: float = side[variant][1]
				for sx: float in [-1.0, 1.0]:
					parts.append(_part(Vector3(sx * (W * 0.5 - t * 0.5), h * 0.5, 0), Vector3(t, h, Lz - 1.0), Nav.SOLID, Nav.SOLID, true, true, C_STONE if variant == BridgeModels.ARCH else C_CONCRETE))
			if wrecked and variant != BridgeModels.QUAY:
				# the middle spans down in the river: what's left is a stub out
				# from each bank, deck and sides alike
				var gap := Lz * BridgeModels.GAP
				var stubs: Array = []
				for p in parts:
					var hl: float = p.s.z * 0.5
					if hl <= gap + 0.3:
						continue
					for sz: float in [-1.0, 1.0]:
						var q: Dictionary = p.duplicate()
						q.s = Vector3(p.s.x, p.s.y, hl - gap)
						q.p = Vector3(p.p.x, p.p.y, sz * (gap + hl) * 0.5)
						stubs.append(q)
				parts = stubs
		StructureKind.ROOF:
			parts = []  # looks only: no cover, no obstacle (it's 3 m up)
		StructureKind.RUBBLE:
			parts = [
				_part(Vector3(0, 0.35, 0), Vector3(L, 0.7, maxf(1.0, size.z)), Nav.LOW, Nav.FREE, true, true, Color(0.52, 0.49, 0.44)),
				_part(Vector3(L * 0.15, 0.6, 0.1), Vector3(L * 0.45, 1.0, 0.8), Nav.LOW, Nav.FREE, true, true, Color(0.48, 0.45, 0.4), 0.3),
			]
		StructureKind.CRATES:
			if variant == 0:
				parts = [_part(Vector3(0, 0.6, 0), Vector3(1.2, 1.2, 1.2), Nav.LOW, Nav.LOW, true, true, C_WOOD)]
			else:
				parts = [
					_part(Vector3(0, 0.6, 0), Vector3(2.5, 1.2, 1.25), Nav.SOLID, Nav.LOW, true, true, C_WOOD),
					_part(Vector3(-0.6, 1.8, 0), Vector3(1.2, 1.2, 1.2), Nav.FREE, Nav.FREE, false, true, C_WOOD.darkened(0.1), 0.15),
				]
		StructureKind.CAR:
			var c: Color = CAR_COLORS[_car_kind()]
			parts = [
				_part(Vector3(0, 0.55, 0), Vector3(1.8, 0.8, 4.2), Nav.SOLID, Nav.LOW, true, true, c),
				_part(Vector3(0, 1.18, 0.25), Vector3(1.6, 0.5, 2.1), Nav.FREE, Nav.FREE, false, true, c.darkened(0.15)),
			]
		StructureKind.WRECK:
			var ws := size if size != Vector3.ONE else Vector3(3.4, 2.0, 6.2)
			parts = [
				_part(Vector3(0, ws.y * 0.375, 0), Vector3(ws.x, ws.y * 0.75, ws.z), Nav.SOLID, Nav.SOLID, true, true, Color(0.18, 0.17, 0.16)),
				_part(Vector3(0, ws.y * 0.92, ws.z * 0.05), Vector3(ws.x * 0.65, ws.y * 0.35, ws.z * 0.42), Nav.FREE, Nav.FREE, false, true, Color(0.2, 0.19, 0.17), 0.4),
			]
		StructureKind.TREE:
			parts = [_part(Vector3(0, 2.5, 0), Vector3(0.5, 5.0, 0.5), Nav.SOLID, Nav.LOW, true, true, Color(0.32, 0.24, 0.16))]
		StructureKind.FOB:
			parts = [_part(Vector3(0, 1.2, 0), Vector3(4.6, 2.4, 4.6), Nav.SOLID, Nav.SOLID, true, true, C_SAND)]
			for s: float in [-1.0, 1.0]:
				for side: float in [-1.0, 1.0]:
					parts.append(_part(Vector3(side * 4.0, 0.5, s * 6.3), Vector3(4.6, 1.0, 0.9), Nav.LOW, Nav.LOW, true, true, C_SAND))
					parts.append(_part(Vector3(s * 6.3, 0.5, side * 4.0), Vector3(0.9, 1.0, 4.6), Nav.LOW, Nav.LOW, true, true, C_SAND))
		StructureKind.TOWN:
			# the supply dump by the street: stores stacked on pallets, a row of
			# fuel drums (chest-high cover both); the front (-z) faces the road
			parts = [
				_part(Vector3(0.55, 0.62, 0.35), Vector3(2.3, 1.24, 1.4), Nav.SOLID, Nav.SOLID, true, true, C_WOOD),
				_part(Vector3(0.85, 1.7, 0.4), Vector3(1.3, 0.9, 1.1), Nav.FREE, Nav.FREE, false, true, C_WOOD),
				_part(Vector3(-1.15, 0.45, 0.2), Vector3(1.2, 0.9, 1.7), Nav.SOLID, Nav.SOLID, true, true, C_STEEL),
			]
		StructureKind.BARRACKS:
			parts = [_part(Vector3(0, 1.5, 0), Vector3(size.x, 3.0, size.z), Nav.SOLID, Nav.SOLID, true, true, C_OLIVE)]
		StructureKind.FACTORY:
			parts = [_part(Vector3(0, 2.5, 0), Vector3(size.x, 5.0, size.z), Nav.SOLID, Nav.SOLID, true, true, Color(0.45, 0.46, 0.44))]
		StructureKind.MEDIC_TENT:
			parts = [_part(Vector3(0, 1.3, 0), Vector3(size.x, 2.6, size.z), Nav.SOLID, Nav.SOLID, true, true, Color(0.4, 0.41, 0.31))]
		StructureKind.RESEARCH:
			parts = [_part(Vector3(0, 1.6, 0), Vector3(size.x, 3.2, size.z), Nav.SOLID, Nav.SOLID, true, true, RESEARCH_WALL)]
		StructureKind.DEPOT:
			parts = [
				_part(Vector3(-5, 1.3, 0), Vector3(6, 2.6, 2.5), Nav.SOLID, Nav.SOLID, true, true, Color(0.55, 0.3, 0.2)),
				_part(Vector3(5, 1.3, -1), Vector3(6, 2.6, 2.5), Nav.SOLID, Nav.SOLID, true, true, Color(0.25, 0.4, 0.35)),
				_part(Vector3(0, 1.5, 3.5), Vector3(5, 3.0, 4), Nav.SOLID, Nav.SOLID, true, true, C_CONCRETE),
			]
		StructureKind.SANDBAGS:
			parts = [_part(Vector3(0, 0.5, 0), Vector3(L, 1.0, 0.9), Nav.LOW, Nav.LOW, true, true, C_SAND)]
		StructureKind.CONCRETE_WALL:
			parts = [_part(Vector3(0, 1.3, 0), Vector3(L, 2.6, 0.6), Nav.SOLID, Nav.LOW, true, true, C_CONCRETE)]
		StructureKind.HESCO:
			# earth-filled cells, chest high and a metre thick: a man scrambles
			# over, a vehicle doesn't
			parts = [_part(Vector3(0, 0.685, 0), Vector3(L, 1.37, 1.06), Nav.LOW, Nav.SOLID, true, true, C_SAND)]
		StructureKind.BARRICADE:
			# drums, tyres and scrap, chest high; a tank shoves it aside
			parts = [_part(Vector3(0, 0.6, 0), Vector3(L, 1.2, 0.9), Nav.LOW, Nav.LOW, true, true, C_STEEL)]
		StructureKind.AMMO_CACHE:
			# the stacks of stores on their pallets, the sacks along the front
			parts = [
				_part(Vector3(0, 0.6, 0.15), Vector3(2.5, 1.2, 1.1), Nav.SOLID, Nav.SOLID, true, true, C_WOOD),
				_part(Vector3(0, 0.2, -0.95), Vector3(2.6, 0.4, 0.42), Nav.LOW, Nav.LOW, false, true, C_SAND),
			]
		StructureKind.CAMO_NET:
			parts = []  # a net on poles: it hides what's under it, it stops nothing
		StructureKind.TRENCH:
			# the earth either side of the hole and the spoil heaped on its lips:
			# from the duckboards up to the top of the parapet, that's what stops bullets
			var depth := trench_depth()
			var h := depth * 1.28
			var y := -depth + h * 0.5
			var rear := -_enemy_side()
			parts = [_part(Vector3(0, y, -rear * 1.2), Vector3(L, h, 0.95), Nav.LOW, Nav.LOW, true, true, C_DIRT)]
			if TrenchNet.has_recess(self):
				for side: float in [-1.0, 1.0]:
					parts.append(_part(Vector3(side * (L + 1.5) * 0.25, y, rear * 1.2), Vector3((L - 1.5) * 0.5, h, 0.95), Nav.LOW, Nav.LOW, true, true, C_DIRT))
				parts.append(_part(Vector3(0, y, rear * 2.4), Vector3(1.5, h, 0.85), Nav.LOW, Nav.LOW, true, true, C_DIRT))
				if built and trench_depth() >= 0.85 and TrenchFittings.recess(self) != TrenchFittings.Recess.SHELF:
					parts.append(_part(Vector3(0, 0.3, rear * 1.4), Vector3(1.5, 0.12, 1.1), Nav.FREE, Nav.FREE, true, true, C_WOOD))
			else:
				parts.append(_part(Vector3(0, y, rear * 1.2), Vector3(L, h, 0.95), Nav.LOW, Nav.LOW, true, true, C_DIRT))
		StructureKind.WIRE:
			parts = [_part(Vector3(0, 0.45, 0), Vector3(L, 0.9, 1.2), Nav.SLOW, Nav.FREE, false, false, Color(0.4, 0.4, 0.4))]
		StructureKind.MINES, StructureKind.STONE_FORD:
			parts = []  # (nothing to stand behind or bump into: a ford's stone is the bed)
		StructureKind.TANK_TRAP:
			parts = [_part(Vector3(0, 0.6, 0), Vector3(1.8, 1.2, 1.8), Nav.FREE, Nav.SOLID, false, false, C_STEEL)]
		StructureKind.MG_NEST:
			if variant == 1:
				parts = _trench_bay_parts()
			else:
				parts = [
					_part(Vector3(0, 0.43, -1.7), Vector3(3.8, 0.86, 0.8), Nav.LOW, Nav.LOW, true, true, C_SAND),
					_part(Vector3(-1.7, 0.5, -0.4), Vector3(0.8, 1.0, 2.0), Nav.LOW, Nav.LOW, true, true, C_SAND),
					_part(Vector3(1.7, 0.5, -0.4), Vector3(0.8, 1.0, 2.0), Nav.LOW, Nav.LOW, true, true, C_SAND),
				]
		StructureKind.WATCHTOWER:
			for x: float in [-1.2, 1.2]:
				for z: float in [-1.2, 1.2]:
					parts.append(_part(Vector3(x, 2.1, z), Vector3(0.25, 4.2, 0.25), Nav.SOLID, Nav.LOW, false, false, C_WOOD))
			parts.append(_part(Vector3(0, 4.1, 0), Vector3(3.0, 0.25, 3.0), Nav.FREE, Nav.FREE, false, true, C_WOOD))
			parts.append(_part(Vector3(0, 4.7, -1.45), Vector3(3.0, 0.95, 0.15), Nav.FREE, Nav.FREE, false, true, C_WOOD))
			# Leave the ladder opening clear so a climber can step onto the platform.
			for x: float in [-0.95, 0.95]:
				parts.append(_part(Vector3(x, 4.7, 1.45), Vector3(1.1, 0.95, 0.15), Nav.FREE, Nav.FREE, false, true, C_WOOD))
			parts.append(_part(Vector3(-1.45, 4.7, 0), Vector3(0.15, 0.95, 3.0), Nav.FREE, Nav.FREE, false, true, C_WOOD))
			parts.append(_part(Vector3(1.45, 4.7, 0), Vector3(0.15, 0.95, 3.0), Nav.FREE, Nav.FREE, false, true, C_WOOD))
		StructureKind.HMG_NEST:
			if variant == 1:
				parts = _trench_bay_parts()
			else:
				parts = [
					_part(Vector3(0, 0.44, -1.85), Vector3(4.2, 0.88, 0.9), Nav.LOW, Nav.LOW, true, true, C_SAND),
					_part(Vector3(-1.85, 0.55, -0.5), Vector3(0.9, 1.1, 1.9), Nav.LOW, Nav.LOW, true, true, C_SAND),
					_part(Vector3(1.85, 0.55, -0.5), Vector3(0.9, 1.1, 1.9), Nav.LOW, Nav.LOW, true, true, C_SAND),
				]
		StructureKind.MORTAR_PIT:
			for i in 5:
				var a := -PI * 0.75 + i * PI * 0.375
				var c := Vector3(sin(a), 0, -cos(a)) * 2.0
				parts.append(_part(Vector3(c.x, 0.4, c.z), Vector3(1.7, 0.8, 0.8), Nav.LOW, Nav.LOW, true, true, C_SAND, -a))
		StructureKind.AT_POST:
			parts = [
				_part(Vector3(0, 0.45, -1.5), Vector3(3.6, 0.9, 0.8), Nav.LOW, Nav.LOW, true, true, C_SAND),
				_part(Vector3(-1.6, 0.45, -0.5), Vector3(0.7, 0.9, 1.4), Nav.LOW, Nav.LOW, true, true, C_SAND),
			]
		StructureKind.BUNKER:
			var wc: Color = C_CONCRETE.darkened(0.22) if team != 1 else Color(0.42, 0.31, 0.2)  # weathered, stained
			var h := 2.2
			var t := 0.6
			var hz := 2.8 - t * 0.5
			# front wall with a wide firing slit (1.1 m - 1.65 m)
			parts.append(_part(Vector3(-2.05, h * 0.5, -hz), Vector3(1.5, h, t), Nav.SOLID, Nav.SOLID, true, true, wc))
			parts.append(_part(Vector3(2.05, h * 0.5, -hz), Vector3(1.5, h, t), Nav.SOLID, Nav.SOLID, true, true, wc))
			parts.append(_part(Vector3(0, 0.55, -hz), Vector3(2.6, 1.1, t), Nav.SOLID, Nav.SOLID, true, true, wc))
			parts.append(_part(Vector3(0, 1.925, -hz), Vector3(2.6, 0.55, t), Nav.FREE, Nav.FREE, false, true, wc))
			# side walls with slits
			for sx: float in [-1.0, 1.0]:
				parts.append(_part(Vector3(sx * hz, h * 0.5, -1.55), Vector3(t, h, 1.3), Nav.SOLID, Nav.SOLID, true, true, wc))
				parts.append(_part(Vector3(sx * hz, h * 0.5, 1.55), Vector3(t, h, 1.3), Nav.SOLID, Nav.SOLID, true, true, wc))
				parts.append(_part(Vector3(sx * hz, 0.55, 0), Vector3(t, 1.1, 1.8), Nav.SOLID, Nav.SOLID, true, true, wc))
				parts.append(_part(Vector3(sx * hz, 1.925, 0), Vector3(t, 0.55, 1.8), Nav.FREE, Nav.FREE, false, true, wc))
			# back wall with a door
			parts.append(_part(Vector3(-1.9, h * 0.5, hz), Vector3(1.8, h, t), Nav.SOLID, Nav.SOLID, true, true, wc))
			parts.append(_part(Vector3(1.9, h * 0.5, hz), Vector3(1.8, h, t), Nav.SOLID, Nav.SOLID, true, true, wc))
			parts.append(_part(Vector3(0, 2.05, hz), Vector3(2.0, 0.3, t), Nav.FREE, Nav.FREE, false, true, wc))
			# roof: stops fragments from above
			parts.append(_part(Vector3(0, h + 0.18, 0), Vector3(5.8, 0.36, 5.8), Nav.FREE, Nav.FREE, false, true, wc.darkened(0.12)))
		StructureKind.TUNNEL, StructureKind.HELIPAD:
			parts = []


func nav_parts() -> Array:
	var out := []
	var b := Basis(Vector3.UP, yaw)
	for p in parts:
		if p.nav == Nav.FREE and p.veh == Nav.FREE:
			continue
		var wc: Vector3 = position + b * p.p
		out.append({"c": Vector2(wc.x, wc.z), "h": Vector2(p.s.x * 0.5, p.s.z * 0.5), "yaw": yaw + p.r, "i": p.nav, "v": p.veh})
	return out


func provides_cover() -> bool:
	return (built or (skind == StructureKind.TRENCH and trench_depth() >= 0.3)) and not cover_pts.is_empty()


func _compute_cover_pts() -> void:
	Cover.build(self)
	cover_pts = anc_p


func _inside_any_part(wp: Vector3) -> bool:
	var b := Basis(Vector3.UP, yaw)
	for p in parts:
		if not p.col or p.nav == Nav.FREE:
			continue
		var wc: Vector3 = position + b * p.p
		if Defs.point_in_obb(Vector2(wp.x, wp.z), Vector2(wc.x, wc.z), Vector2(p.s.x * 0.5 + 0.25, p.s.z * 0.5 + 0.25), yaw + p.r):
			return true
	return false


func _make_body() -> void:
	if body or parts.is_empty():
		return
	body = StaticBody3D.new()
	body.collision_layer = Defs.L_COVER
	body.collision_mask = 0
	body.set_meta("eid", eid)
	var any := false
	for p in parts:
		if not p.col:
			continue
		var cs := CollisionShape3D.new()
		var bs := BoxShape3D.new()
		bs.size = p.s
		cs.shape = bs
		cs.position = p.p
		cs.rotation.y = p.r
		if p.get("door", false):
			cs.name = "Door"
		body.add_child(cs)
		any = true
	if any:
		add_child(body)
	else:
		body.free()
		body = null


func is_mount() -> bool:
	return skind in [StructureKind.MG_NEST, StructureKind.HMG_NEST, StructureKind.WATCHTOWER, StructureKind.MORTAR_PIT, StructureKind.AT_POST]


func ladder_pos(progress_v: float) -> Vector3:
	var t := clampf(progress_v, 0.0, 1.0)
	# WorksModels.tower places the inclined ladder at z=1.95..1.42.
	return position + Basis(Vector3.UP, yaw) * Vector3(0, t * 3.3, lerpf(1.95, 1.42, t * 3.3 / 4.2) + 0.10)


func mount_pos() -> Vector3:
	var b := Basis(Vector3.UP, yaw)
	match skind:
		StructureKind.WATCHTOWER:
			return position + Vector3(0, 4.25, 0)
		StructureKind.MORTAR_PIT:
			return position + b * Vector3(0, 0, 0.75)
		StructureKind.AT_POST:
			return position + b * Vector3(0, 0, -0.4)
		StructureKind.MG_NEST, StructureKind.HMG_NEST:
			var g: Dictionary = WeaponModels.GUNS[mg_kind()]
			var lp := mg_pivot_local() + Vector3(0, 0, (g.grip_r as Vector3).z + (0.34 if variant == 1 else 0.5))
			var mp := position + b * Vector3(lp.x, 0, lp.z)
			if variant == 1:
				mp.y = world.ground_y(mp)
			return mp
	return position + b * Vector3(0, 0, -0.5)


## A machine-gun bay cut into a trench: just a low wall of bags on the lip in
## front of the gun (the trench itself is the cover), so the trench stays open.
func _trench_bay_parts() -> Array:
	var z := -(TrenchNet.HALF_W + 1.0)
	return [
		_part(Vector3(0, 0.15, z), Vector3(2.2, 0.3, 0.6), Nav.LOW, Nav.LOW, true, true, C_SAND),
		_part(Vector3(-0.95, 0.15, z + 0.55), Vector3(0.5, 0.3, 0.6), Nav.LOW, Nav.LOW, true, true, C_SAND),
		_part(Vector3(0.95, 0.15, z + 0.55), Vector3(0.5, 0.3, 0.6), Nav.LOW, Nav.LOW, true, true, C_SAND),
	]


# --- crew-served machine guns -------------------------------------------------------

var _mg := {}  # the gun's moving parts (view only, see WeaponModels.build)


## Which gun: M240B / M2HB for the Coalition, PKM / DShKM for the Rebels.
func mg_kind() -> String:
	if skind == StructureKind.HMG_NEST:
		return "dshk" if team == 1 else "m2"
	return "pkm" if team == 1 else "m240"


## Where the pintle sits (model space): on a platform of bags behind the front
## wall in a nest, on the front lip of the trench in a trench bay.
func mg_pivot_local() -> Vector3:
	var g: Dictionary = WeaponModels.GUNS[mg_kind()]
	if variant == 1:
		# far enough out that the tripod's rear feet are on the lip, not over the trench
		return Vector3(0, float(g.trench_h), -(TrenchNet.HALF_W + (0.55 if skind == StructureKind.HMG_NEST else 0.5)))
	if skind == StructureKind.HMG_NEST:
		return Vector3(0, 0.45 + float(g.nest_h), -1.1)
	return Vector3(0, 0.5 + float(g.nest_h), -0.95)


## The gun's arc either side of the way the emplacement faces.
const MG_ARC := 1.2


## Where the rounds leave the barrel with the gun laid on `aim_yaw`.
func mg_muzzle(aim_yaw: float) -> Vector3:
	var g: Dictionary = WeaponModels.GUNS[mg_kind()]
	var rel := clampf(wrapf(aim_yaw - yaw, -PI, PI), -MG_ARC, MG_ARC)
	var piv := position + Basis(Vector3.UP, yaw) * mg_pivot_local()
	return piv + Vector3(0, float(g.bore), 0) + Defs.dir_of(yaw + rel) * float(g.muzzle)


## Can the gun be laid that way at all?
func mg_covers(dir: Vector3) -> bool:
	return Defs.flat(dir).normalized().dot(front_dir()) > cos(MG_ARC + 0.1)


## The gunner lays the gun (view): it swings to where he aims, within its arc,
## and bucks on the mount while he fires.
func crew_aim(aim_yaw: float, _firing: bool, dt: float) -> void:
	if _mg.is_empty():
		return
	var rel := clampf(wrapf(aim_yaw - yaw, -PI, PI), -MG_ARC, MG_ARC)
	var pivot: Node3D = _mg.traverse
	pivot.rotation.y = rel  # the replicated gunner bearing already obeys the mount traverse limit
	# each round kicks it back on its mount (crew_kick); it runs forward again between them
	var body_v: Node3D = _mg.body
	var el: Node3D = _mg.elev
	if body_v.position.z != 0.0 or el.rotation.x != 0.0:
		body_v.position.z = lerpf(body_v.position.z, 0.0, 1.0 - exp(-dt * 16.0))
		el.rotation.x = lerpf(el.rotation.x, 0.0, 1.0 - exp(-dt * 12.0))
		if absf(body_v.position.z) < 0.0005 and absf(el.rotation.x) < 0.0005:
			body_v.position.z = 0.0
			el.rotation.x = 0.0


## A round fired (view): the gun recoils on its pintle and the muzzle jumps.
func crew_kick(k: float) -> void:
	if _mg.is_empty():
		return
	var body_v: Node3D = _mg.body
	var el: Node3D = _mg.elev
	body_v.position.z = minf(body_v.position.z + 0.022 * k, 0.05)
	el.rotation.x = clampf(el.rotation.x + randf_range(0.004, 0.014) * k, -0.02, 0.03)


## The gun's muzzle in world space right now (view), INF without a model.
func crew_muzzle_world() -> Vector3:
	if _mg.is_empty():
		return Vector3.INF
	return (_mg.body as Node3D).global_transform * (_mg.muzzle as Vector3)


## Where the gunner's body goes (view): behind the grips wherever the gun is
## laid, swinging round the pintle with it and riding its kick.
func crew_stance(ground_y: float) -> Transform3D:
	var g: Dictionary = WeaponModels.GUNS[mg_kind()]
	var pivot: Node3D = _mg.traverse
	var body_v: Node3D = _mg.body
	var gb := Basis(Vector3.UP, yaw + pivot.rotation.y)
	var piv := position + Basis(Vector3.UP, yaw) * mg_pivot_local()
	var back := (g.grip_r as Vector3).z + (0.34 if variant == 1 else 0.5) + body_v.position.z * 0.8
	var p := piv + gb * Vector3(0, 0, back)
	p.y = ground_y
	return Transform3D(gb, p)


## The gun's handles in world space: [right hand, left hand].
func crew_grips() -> Array:
	if _mg.is_empty():
		return []
	var xf: Transform3D = (_mg.body as Node3D).global_transform
	return [xf * (_mg.grip_r as Vector3), xf * (_mg.grip_l as Vector3)]


func _mg_model(rng: RandomNumberGenerator, bags: Array) -> void:
	var heavy := skind == StructureKind.HMG_NEST
	_mg = WeaponModels.build(mg_kind(), variant == 1)
	var root: Node3D = _mg.root
	root.position = mg_pivot_local()
	model.add_child(root)
	var pz: float = root.position.z
	if variant == 1:
		# dug into the trench's front lip: tripod feet on the parapet, ammo
		# at the gunner's elbow
		WeaponModels.ammo_dump(model, Vector3(0.8, 0.0, -(TrenchNet.HALF_W + 0.3)), heavy, rng)
	else:
		# the gun sits on a platform of filled bags behind the front wall
		var ph := 0.45 if heavy else 0.5
		bags.append({"p": Vector3(0, ph * 0.5, pz + 0.05), "s": Vector3(1.2, ph, 0.9), "r": 0.0})
		WeaponModels.ammo_dump(model, Vector3(1.0, 0.0, 0.25), heavy, rng)
		# spent brass and links round the platform
		for i in 18:
			var bp := Vector3(rng.randf_range(-0.6, 0.6), 0.02, pz + rng.randf_range(0.35, 1.2))
			_mk(Res.cyl(0.007, 0.007, 0.05 if not heavy else 0.09, 5), "paint", bp, Vector3(PI / 2, rng.randf() * TAU, 0), WeaponModels.BRASS, false)


## Gun the crewman uses while manning this emplacement ({} = special behaviour).
func mount_weapon() -> Dictionary:
	match skind:
		StructureKind.MG_NEST:
			return Defs.WEAPONS.mmg
		StructureKind.HMG_NEST:
			return Defs.WEAPONS.m2
	return {}


## Which soldier types are best suited to crew it.
func mount_pref() -> Array:
	match skind:
		StructureKind.MG_NEST, StructureKind.HMG_NEST:
			return ["mg_gunner", "pkm"]
		StructureKind.MORTAR_PIT:
			return ["mortar_gunner", "r_mortar"]
		StructureKind.AT_POST:
			return ["at_soldier", "rpg"]
	return []


var fire_queue: Array = []  # mortar pit fire mission: [[pos, kind], ...]


func queue_fire(pos: Vector3, kind: String, peer: int) -> void:
	if skind != StructureKind.MORTAR_PIT or not built:
		return
	if gunner == null or gunner.gone or gunner.task != SoldierTask.MAN:
		world.rules.notify(peer, team, "Nobody is crewing that mortar pit. Move a squad next to it.")
		return
	var d := Defs.flat(pos - position).length()
	if d < 30.0 or d > 160.0:
		world.rules.notify(peer, team, "Out of mortar range (30-160 m).")
		return
	fire_queue.clear()
	for i in 2 if kind == "illum" else 6:
		fire_queue.append([pos, kind])
	gunner.say("Fire mission, %s! Rounds out!" % {"smoke": "smoke", "illum": "illum"}.get(kind, "HE"), true)


func front_dir() -> Vector3:
	return Defs.dir_of(yaw)


func exit_pos() -> Vector3:
	return position + front_dir() * (size.z * 0.5 + 3.0)


# --- damage ----------------------------------------------------------------------

var hit_from := Vector3.INF  # the last blast that reached it (a tree falls away from it)
var hole_from := Vector3.INF  # the last blast that reached it that could hole masonry
var holes := PackedVector3Array()  # its shell holes: a house wall's along it, up it, radius; a roof's x, z, radius


## Excavation survives bombardment; collapsed earth reduces the usable depth.
func trench_depth() -> float:
	var dug := 1.0 if built else floorf(roundf(clampf(progress, 0.0, 1.0) * 255.0) / 32.0) / 8.0
	var health := roundi(clampf(hp / maxf(max_hp, 1.0), 0.0, 1.0) * 65535.0)
	var intact_v := floorf(float(health) * 5.0 / 65536.0) / 4.0 if built else 1.0
	return 1.2 * dug * (0.45 + 0.55 * intact_v)


func _trench_changed(old_depth: float) -> void:
	if skind != StructureKind.TRENCH or is_equal_approx(old_depth, trench_depth()):
		return
	# only the host paths soldiers (a client has no nav); every peer reshapes
	# the hole, its cover and fighting positions, so the view matches the dig
	if world.nav:
		world.nav.remove_structure(self)
	_define_parts()
	if world.nav:
		world.nav.add_structure(self)
	if body:
		remove_child(body)
		body.queue_free()
		body = null
	# a client keeps bodies only for what it draws, as set_view_active does
	if trench_depth() > 0.0 and (srv or (world.has_view and view_active)):
		_make_body()
	world.terrain.structure_changed(self, true)
	_compute_cover_pts()
	if world.has_view:
		_update_visual()


func take_damage(amount: float, _source = null) -> void:
	if indestructible or gone or not srv:
		return
	if skind == StructureKind.FOB and wrecked:
		_raze_hit(amount, _source)
		return
	if skind == StructureKind.BRIDGE and (wrecked or not built or amount < BRIDGE_SCRATCH):
		return  # (bullets and grenades chip a bridge; shells and bombs bring it down)
	if world.battle and team >= 0 and is_player_building():
		world.battle.structure_hit(self, _source)
	var old_depth := trench_depth() if skind == StructureKind.TRENCH else 0.0
	hp -= amount
	if (skind == StructureKind.HOUSE_WALL or skind == StructureKind.ROOF) and hole_from != Vector3.INF:
		if hp > 0.0 and amount >= HOLE_DMG:
			_hole_at(hole_from, amount)
		hole_from = Vector3.INF
	if skind == StructureKind.TRENCH:
		hp = maxf(1.0, hp)  # a shell can bury a section, never erase the excavation
		_trench_changed(old_depth)
	net_dirty = true
	if door_shut and amount >= 20.0:
		open_door(null, true)
	if amount >= 20.0 and skind in [StructureKind.HOUSE_WALL, StructureKind.ROOF]:
		house_dark()  # a shell through the house: nobody's sitting by a lamp now
	if team >= 0 and is_player_building() and world.time > _alert_t and amount > 5.0 and not skind in LINE_WORKS:
		_alert_t = world.time + 25.0
		world.send_msg(team, "alert", "%s is under attack at %s!" % [display_name(), Defs.grid_ref(position)], position)
	if hp <= 0.0:
		hp = 0.0
		_destroyed()
	elif skind == StructureKind.WRECK:
		_batter_hit()
	elif skind == StructureKind.CAR and burn <= 0.0 and hp < max_hp * 0.5 and world.fires and world.rng.randf() < 0.35:
		world.fires.ignite(self, 0.3)  # holed and leaking: the fuel goes up
	elif skind in SMOKE_KINDS and amount >= 20.0 and burn <= 0.0 and hp < max_hp * 0.3 and world.fires and world.rng.randf() < 0.3:
		# a timber hut, a tent or a log bunker shot to pieces: the splintered
		# wood and whatever's inside catch (stone and concrete only smoke)
		if world.fires.ignite(self, 0.3):
			world.stat("building_hit_fire")


# --- shell holes -------------------------------------------------------------------
#
# A rocket, a shell or a heavy grenade that bursts on a house wall without
# bringing it down punches a hole through it, as big as the blast was heavy:
# brick and block hole cleanly where the charge struck, the render round it
# spalls off, and the face is scarred and sooted further out. A mortar bomb
# or a shell that comes down through a roof and bursts in the house blows
# the tiles and battens out round where it came through. The holes stay as
# the fight goes on, so a house that's been fought over shows it, and one
# holed again near an old hole has it torn wider. (Just looks: what the wall
# stops is its strength, as before; a man can't climb through.)

const HOLE_DMG := 80.0  # (of damage in one blast)
const MAX_HOLES := 4


## (server) A blast at `p` that did `amount` holes this wall or roof.
func _hole_at(p: Vector3, amount: float) -> void:
	var l := Basis(Vector3.UP, -yaw) * (p - position)
	var r: float
	var at: Vector2
	if skind == StructureKind.ROOF:
		# (a burst inside the house: the round came down through the roof
		# over it; a church's slate on its great trusses takes more than that)
		if absf(l.x) > size.x * 0.5 or absf(l.z) > size.z * 0.5 or BuildingMaterials.house(variant / 2) == "church":
			return
		r = clampf(0.25 + amount / 400.0, 0.4, 1.1)
		at = Vector2(clampf(l.x, -size.x * 0.5 + r, size.x * 0.5 - r), clampf(l.z, -size.z * 0.5 + r, size.z * 0.5 - r))
	else:
		if absf(l.z) > 1.3 or absf(l.x) > size.x * 0.5 + 0.3:
			return  # (it burst off its end, or against the wall at right angles to it)
		r = clampf(0.12 + amount / 450.0, 0.22, 0.7)
		var half := size.x * 0.5 - r - 0.1
		if half <= 0.0:
			return
		at = Vector2(clampf(l.x, -half, half), clampf(l.y, r + 0.3, 3.0 - r - 0.15))
		# (a round through the window or the door leaves no hole: it went in)
		for g: Rect2 in _openings():
			if g.grow(r * 0.5).has_point(at):
				return
	# torn wider where it's holed already
	var near := -1
	for i in holes.size():
		var h := holes[i]
		if Vector2(h.x, h.y).distance_to(at) < (h.z + r) * 0.8:
			near = i
			break
	if near < 0 and holes.size() >= MAX_HOLES:
		return
	if near >= 0:
		var h := holes[near]
		holes[near] = Vector3(h.x, h.y, minf(h.z + r * 0.5, 1.4 if skind == StructureKind.ROOF else 0.95))
	else:
		holes.append(Vector3(at.x, at.y, r))
	net_dirty = true
	world.push_props(self, {"holes": holes})
	world.stat("wall_holed")
	if world.has_view and model:
		_draw_holes()


## (view) Its shell holes, as decals (Vfx.hole_texture): through both a
## wall's faces, or down onto a roof's slopes (eaves to ridge; not the
## gables and chimneys, which face aside). They mark only this wall or roof:
## its meshes carry Res.WALL_MARK_LAYER, which the decals keep to. A ruin's
## broken top has none above its break.
func _draw_holes() -> void:
	if model == null:
		return
	var old := model.get_node_or_null("Holes")
	if old:
		model.remove_child(old)
		old.queue_free()
	if holes.is_empty() or not world or not world.fx or not world.fx.vfx:
		return
	var tex: ImageTexture = world.fx.vfx.hole_texture()
	var node := Node3D.new()
	node.name = "Holes"
	var rise := 0.75 * minf(size.x, size.z) * 0.5 + 0.8  # (to over the steepest ridge)
	for h in holes:
		if _ruined and h.y + h.z * 0.5 > RUIN_CUT:
			continue
		var d := Decal.new()
		d.texture_albedo = tex
		d.cull_mask = Res.WALL_MARK_LAYER
		var w := h.z * 2.0 / 0.5  # (the hole is half the texture across, the scar the rest)
		if skind == StructureKind.ROOF:
			d.basis = Basis(Vector3.UP, h.x * 7.0 + h.y)
			d.position = Vector3(h.x, size.y + rise * 0.5 - 0.3, h.y)
			d.size = Vector3(w, rise + 0.6, w)
			d.normal_fade = 0.2
		else:
			# (projected along the wall's thickness: its -Y turned to face it)
			d.basis = Basis(Vector3.RIGHT, PI * 0.5) * Basis(Vector3.UP, h.x * 7.0)
			d.position = Vector3(h.x, h.y, 0.0)
			d.size = Vector3(w, 1.4, w)
		d.upper_fade = 0.0
		d.lower_fade = 0.0
		node.add_child(d)
	model.add_child(node)
	_mark_layer(model)


static func _mark_layer(n: Node) -> void:
	if n is GeometryInstance3D:
		(n as GeometryInstance3D).layers |= Res.WALL_MARK_LAYER
	for ch in n.get_children():
		_mark_layer(ch)


func smash(_by) -> void:
	if indestructible or not smashable or gone:
		return
	world.fx_event([Fx.DEBRIS, position + Vector3(0, 0.8, 0), _main_color(), 8])
	world.fx_event([Fx.SOUND, "thud", position])
	if skind == StructureKind.HOUSE_WALL:
		house_dark()
		_bring_down_floors(true)
		world.call_deferred("spawn", "structure", {"skind": "rubble", "pos": position, "yaw": yaw, "size": Vector3(size.x * 0.8, _rubble_of(), 1.2)})
	if skind == StructureKind.TREE:
		world.fx_event([Fx.TREE_FALL, position, Defs.yaw_of(Defs.flat(position - _by.position)), eid, variant])
	world.despawn(self)


## What a heap of rubble this leaves keeps of what it was built of, in its
## size.y: a house wall's colour index one up (its material and colours
## follow from that, as the wall's do), or 0 for anything else.
func _rubble_of() -> float:
	return size.y + 1.0 if skind == StructureKind.HOUSE_WALL else 0.0


## How thick the smoke that poured out of an opening (`gaps`) up the face
## of a burned house lies at `x` just over a head at most `base` high: a
## plume widening a little as it climbs, 0 to 1.
static func _plume(gaps: Array, x: float, base: float) -> float:
	var p := 0.0
	for g: Rect2 in gaps:
		if g.end.y <= base + 0.15:
			var d := absf(x - g.get_center().x) / (g.size.x * 0.5 + 0.25)
			p = maxf(p, 1.0 - smoothstep(0.55, 1.0, d))
	return p


## The surface a house wall's face is drawn in: its material's, but a
## ruin's render without the cement patches (see Mats "ruin_render").
func _face_surface(material: String) -> String:
	var s := BuildingMaterials.surface(material)
	return "ruin_render" if _ruined and s == "plaster" else s


func _main_color() -> Color:
	if skind == StructureKind.ROOF:
		return Color(0.5, 0.24, 0.16) if variant % 2 == 0 else C_CONCRETE
	if skind == StructureKind.HOUSE_WALL and not parts.is_empty():
		return BuildingMaterials.house_color(int(size.y), parts[0].color)
	return parts[0].color if not parts.is_empty() else C_STONE


## The outside face of a house wall (local +z faces out), dressed as the
## house is built (BuildingMaterials.house: rendered, bare brick or stone): a
## plinth along the foot and a band under the eaves (BuildingWalls); windows
## a sill and head, a painted frame with a mullion and transom, panes (often
## shot out, or cracked to shards) and sometimes shutters; doorways a frame, a
## head, a step and the doors hanging open, now and then a hood over them
## (BuildingOpenings). Everything but the door leaves goes into the bake, and
## the frames and shutters are shared meshes, so a wall stays a few parts.
## A house wall's window or door, in its face (x along it, y up from its foot).
func _openings() -> Array:
	match variant:
		1:
			return [Rect2(-0.65, 1.0, 1.3, 1.0)]
		2:
			return [Rect2(-0.95, 0.0, 1.9, 2.2)]
		3:
			var sw := shop_window_w(size.x)
			return [Rect2(-sw * 0.5, SHOP_SILL, sw, SHOP_HEAD - SHOP_SILL)]
	return []


func _house_wall_detail(rng: RandomNumberGenerator) -> void:
	var L := size.x
	var ci := int(size.y)
	var material := BuildingMaterials.house(ci)
	var wall := BuildingMaterials.house_color(ci, HOUSE_COLORS[ci % HOUSE_COLORS.size()])
	var trim: Color = HOUSE_TRIMS[ci % HOUSE_TRIMS.size()]
	if material == "church":
		_church_wall_detail(rng, L, ci, wall)
		return
	var k := _kit(rng).at_point(Vector3(0, 0, 0.2))
	var gaps := _openings()
	# (a ruin's broken top, worked out first: what's drawn on the face keeps
	# under it)
	var crown: Array = []
	if _ruined:
		BuildingWalls.face(k, L, RUIN_CUT, material, wall, gaps, {})
		crown = _ruin_profile(L, material, wall, gaps, rng)
	else:
		BuildingWalls.face(k, L, 3.0, material, wall, gaps, {"band": 2.9})
	for e in 2:
		if ends & (1 << e):
			var cside := -1.0 if e == 0 else 1.0
			if _ruined:
				# (a ruin's corner stands whole only as far as its body; above
				# that its crown carries on over it, as high as its end stands)
				BuildingWalls.corner(k, L, cside, RUIN_CUT, material, wall, 0.34)
				crown = _ruin_corner(crown, L, cside)
			else:
				BuildingWalls.corner(k, L, cside, 3.0, material, wall, 0.34, 2.9)
	# the foundation, below the ground where it's level, showing where the
	# ground falls away under a house on a slope
	k.box(Vector3(L, 0.5, 0.42), Vector3(0, -0.25, -0.2), "concrete", Color(0.5, 0.49, 0.46))
	# who lives here is drawn from a stream of its own, so a wall's shutters,
	# panes and doors stay as they were
	var life := RandomNumberGenerator.new()
	life.seed = rng.seed ^ 0x5eed11fe
	# time and the weather: weeds in the angle at its foot, ivy up the plain
	# walls of some (most often on old stone), drawn from a stream of their own
	var wear := RandomNumberGenerator.new()
	wear.seed = rng.seed ^ 0x77ea7e12
	if wear.randf() < 0.45:
		BuildingWeathering.weeds(k, L, gaps, wear)
	var ivied := false
	if variant == 0 and wear.randf() < (0.3 if material == "stone" else 0.12):
		ivied = true
		BuildingWeathering.ivy(k, wear.randf_range(-L * 0.25, L * 0.25), wear.randf_range(1.0, 1.8), RUIN_CUT - 0.1 if _ruined else 2.8, wear)
	# rain run off the sill, and the war: bullet strikes, the odd shell hit,
	# soot up from a window or door where a fire was; at the windows tape on
	# the glass, boards across, sandbags along the sill. A stream of its own
	# again, so nothing else about the wall changes.
	var war := RandomNumberGenerator.new()
	war.seed = rng.seed ^ 0x3b0a7c55
	var surf := _face_surface(material)
	var tone := Callable(self, "_tone")
	# (what a strike lays bare: fresh render, pale against the weathered
	# face, and under a shell's blast the brick behind it; or fresh brick
	# or stone)
	var rendered: bool = BuildingMaterials.value(material, "finish", "render") == "render"
	var chips: Color = wall.lightened(0.18).lerp(Color(0.72, 0.7, 0.66), 0.5) if rendered else wall.lightened(0.2)
	var raw: Color = BuildingMaterials.color("brick") if rendered else wall.darkened(0.15)
	if variant == 1 and war.randf() < 0.55:
		BuildingWeathering.streaks(k, 0.0, 1.0, 1.3, surf, tone, war)
	if variant != 0 and war.randf() < 0.07:
		var gap: Rect2 = gaps[0]
		# (on a ruin, no higher than what's left of the wall over it)
		var soot_top := _crown_low(crown, -gap.size.x * 0.5 - 0.5, gap.size.x * 0.5 + 0.5) if _ruined else 2.85
		if not _ruined or soot_top - gap.end.y >= 0.5:
			BuildingWeathering.soot(k, 0.0, gap.end.y, gap.size.x, soot_top, surf, tone, war, L * 0.5 - 0.05)
	# the years' dirt: grime under the eaves, rain splashed up its foot
	# (none on boards or sheet, whose laps stand proud of the face; a stream
	# of its own)
	var finish: String = BuildingMaterials.value(material, "finish", "render")
	if finish in ["render", "brick", "stone", "panels", "cast"]:
		var grime := RandomNumberGenerator.new()
		grime.seed = rng.seed ^ 0x6d1e7a
		var rects: Array = []
		for b: Array in _body:
			rects.append(b[0])
		BuildingWeathering.grime(k, L, 2.9, rects, surf, tone, 1.0 if rendered else 0.55, grime)
	# a crack up or down from a window's corner in the render (a stream of its
	# own): one window in four
	if variant == 1 and rendered:
		var settle := RandomNumberGenerator.new()
		settle.seed = rng.seed ^ 0x5e771e
		if settle.randf() < 0.25:
			var sx := -1.0 if settle.randf() < 0.5 else 1.0
			if settle.randf() < 0.6 and not _ruined:
				BuildingWeathering.crack(k, Vector2(sx * 0.73, 2.13), sx, 2.84, wall, settle)
			else:
				BuildingWeathering.crack(k, Vector2(sx * 0.76, 0.93), sx, 0.36, wall, settle)
	# (on a ruin, the war's marks keep to its body, under its broken crown,
	# as if the crown were an opening)
	var marked: Array = gaps + [Rect2(-L, RUIN_CUT - 0.1, L * 2.0, 2.0)] if _ruined else gaps
	if war.randf() < 0.22:
		BuildingWeathering.pocks(k, Vector2(war.randf_range(-L * 0.35, L * 0.35), war.randf_range(1.0, 2.2)), war.randf_range(0.5, 1.1), war.randi_range(8, 20), chips, war, marked, L * 0.5)
	if variant == 0 and war.randf() < 0.07:
		var r := war.randf_range(0.32, 0.45)
		var room_x := L * 0.5 - r * 1.9 - 0.05
		if room_x > 0.0:
			var sx := war.randf_range(-room_x, room_x)
			var sy := war.randf_range(1.25, 1.9)
			if _ruined:
				sy = minf(sy, RUIN_CUT - r * 1.85)
			BuildingWeathering.scar(k, Vector2(sx, sy), r, surf, tone, raw, chips, war, marked, L * 0.5)
	var at_window := war.randf()
	var lamp_side := 0.0
	var shot_out := false
	# inside: the room's paint and skirting, what hangs on its walls
	var room := _kit(life).at_point(Vector3(0, 0, -0.2), Vector3(0, PI, 0))
	# (a wall doesn't know which house it is, so the paint follows the house's
	# colour: every wall of a room the same)
	# (a barn is bare boards inside: no paint, pictures or radiators)
	var barn := material == "timber"
	if not barn:
		var paint: Color = BuildingFurnishings.INTERIORS[(ci * 4 + 1) % BuildingFurnishings.INTERIORS.size()]
		if _ruined:
			_ruin_lining(room, L, gaps, paint, BuildingMaterials.value(material, "finish", "") == "stone")
			# (what fell on the floor along its foot, a stream of its own)
			var fell := RandomNumberGenerator.new()
			fell.seed = rng.seed ^ 0x3a5e7d
			var doors: Array = []
			for g: Rect2 in gaps:
				if g.position.y < 0.1:
					doors.append(Vector2(-g.end.x, -g.position.x))
			BuildingWeathering.fallen_in(_kit(fell).at_point(Vector3(0, 0, -0.2), Vector3(0, PI, 0)), L, doors, paint, fell)
			# (and what's fixed to it the fire scorched and its smoke blackened,
			# the higher the more; nothing hangs on it any more)
			room.soot = 0.88
		else:
			BuildingFurnishings.lining(room, L, 3.0, gaps, paint, "plaster")
		match variant:
			0:
				# what stands against a wall with no window or door in it (a
				# stream of its own, so the rest of the wall is as it was);
				# pictures and a shelf over it, unless it's tall
				var home := RandomNumberGenerator.new()
				home.seed = rng.seed ^ 0x40e5c1
				if shop:
					# (a shop's: its shelving, a cooler, a rack of fruit)
					BuildingInteriors.shop_wall(room, L, home)
				elif (home.randf() >= 0.8 or not BuildingInteriors.against_wall(room, L, home)) and not _ruined:
					BuildingFurnishings.wall_things(room, L)
			1:
				BuildingFurnishings.radiator(room, 0.0, 1.0)
	elif variant == 0 and not _ruined:
		# (a barn's: the tools hung up over what's stood against it, from a
		# stream of their own; a burned barn's burned or fell with its frame)
		var tools := RandomNumberGenerator.new()
		tools.seed = rng.seed ^ 0x6a2b07
		BuildingFarm.wall_tools(room, L, tools)
	match variant:
		3:
			# a shop's window, in the shop's own paint (the fascia's colours),
			# its stock set out behind the glass; a lamp on in some by night
			var paint := BuildingShops.paint(ci)
			var sw := shop_window_w(L)
			var sopts := {"frame": paint, "glazing": 0.45}
			if life.randf() < 0.4 and not dark:
				sopts["lit"] = true
				sopts["glazing"] = 0.8
				_lit_glass = true
			elif life.randf() < 0.5:
				sopts["glazing"] = 0.8
			if at_window < 0.3:
				sopts["tape"] = true
			BuildingOpenings.shopfront(k, Vector3(0, (SHOP_SILL + SHOP_HEAD) * 0.5, 0), Vector2(sw, SHOP_HEAD - SHOP_SILL), sopts)
			BuildingShops.display(k, sw - 0.1, SHOP_SILL, paint, life)
		1:
			var opts := {"material": material, "wall": wall, "frame": trim}
			# who lives here: curtains or a blind or nets (or none, in an empty
			# house), a lamp left on; flowers under some windows
			opts["curtains"] = ["drapes", "drapes", "blind", "nets", ""][life.randi() % 5]
			opts["curtain"] = BuildingFurnishings.FABRICS[life.randi() % BuildingFurnishings.FABRICS.size()]
			# (and a house still lived in keeps its glass; its lamps are out
			# once it's a ruin, or hit; a barn has none)
			var lived := life.randf() < 0.35 and not barn and not _ruined
			shot_out = not lived and not barn
			if _ruined:
				# (a burned house's: its curtains burned, its glass gone with
				# the heat, a few shards left in the putty)
				opts["curtains"] = ""
				opts["glazing"] = 0.0
				opts["cracked"] = 0.3
			if lived:
				if not dark:
					opts["lit"] = true
					_lit_glass = true
				opts["glazing"] = 0.85
			if barn:
				opts["curtains"] = ""
			elif shop and opts["curtains"] != "blind":
				opts["curtains"] = ""  # (a shop's window: a blind, or nothing)
			if rng.randf() < 0.45:
				opts["shutters"] = [Color(0.24, 0.36, 0.27), Color(0.31, 0.39, 0.46), Color(0.36, 0.25, 0.16), Color(0.5, 0.22, 0.17)][(ci + 1) % 4]
				opts["shutter"] = "louvred" if rng.randf() < 0.5 else "boarded"
				var open: Array = []
				for i in 2:
					if _ruined:
						# (a burned house's hang wide, blistered and scorched
						# nearly black, or have come off their hinges)
						open.append(rng.randf_range(0.5, 1.45) if rng.randf() < 0.55 else (null as Variant))
					else:
						open.append(rng.randf_range(0.0, 0.2) if rng.randf() < 0.85 else (null as Variant))
				opts["open"] = open
				if _ruined:
					opts["shutters"] = (opts["shutters"] as Color).lerp(Color(0.08, 0.072, 0.065), 0.62)
			# (tape on the glass of a house still lived in; boards or sandbags
			# where the war has been)
			if at_window < 0.3 and lived:
				opts["tape"] = true
			# (a burned house's frames scorched, its reveals smoked)
			k.soot = 0.85 if _ruined else 0.0
			BuildingOpenings.window(k, Vector3(0, 1.5, 0), Vector2(1.3, 1.0), opts)
			k.soot = 0.0
			var bagged := at_window >= 0.38 and at_window < 0.44
			var boarded := not opts.has("shutters") and at_window >= 0.3 and at_window < 0.38
			if boarded:
				BuildingWeathering.boards(k, Vector3(0, 1.5, 0), Vector2(1.3, 1.0), war)
			elif bagged:
				BuildingWeathering.sill_bags(k, Vector3(0, 1.5, 0), Vector2(1.3, 1.0), war)
			# (no flowers under boards or sandbags)
			if not opts.has("shutters") and life.randf() < 0.25 and not bagged and not boarded and not barn and not _ruined:
				BuildingFurnishings.window_box(k, 0.0, 1.0, 1.1, [Color(0.75, 0.12, 0.12), Color(0.85, 0.45, 0.6), Color(0.9, 0.75, 0.2), Color(0.55, 0.3, 0.7)][life.randi() % 4])
		2:
			var w := 1.9
			# (a ruin's hood burned and came down with its roof, its frame smoked)
			k.soot = 0.85 if _ruined else 0.0
			BuildingOpenings.doorway(k, Vector3.ZERO, Vector2(w, 2.2), {"material": material, "wall": wall, "frame": trim, "hood": rng.randf() < 0.3 and not _ruined,
				"hood_col": Res.vary(BuildingMaterials.color("roof_tile"), 0.1, rng)})
			k.soot = 0.0
			if L > 2.6 and life.randf() < 0.55:
				lamp_side = 1.0 if life.randf() < 0.5 else -1.0
				BuildingFurnishings.lantern(k, Vector3((w * 0.5 + 0.3) * lamp_side, 2.05, 0), Color(0.12, 0.12, 0.11), not dark)
				_lit_glass = _lit_glass or not dark
			# double doors: shut (till someone comes through), or swung in -
			# one may be gone. Each leaf hangs on its own hinge so it can swing.
			var dc: Color = [Color(0.26, 0.2, 0.16), Color(0.22, 0.32, 0.26), Color(0.26, 0.31, 0.4), Color(0.34, 0.15, 0.12)][(ci + 2) % 4]
			_door_leaves = []
			for sx: float in [-1.0, 1.0]:
				var lost := rng.randf() < 0.25
				var a: float = -sx * rng.randf_range(1.0, 1.55)
				if lost and not door_shut:
					continue
				var pv := Node3D.new()
				pv.position = Vector3(sx * (w * 0.5 - 0.09), 0, DOOR_Z)
				pv.rotation.y = 0.0 if door_shut else a
				model.add_child(pv)
				# (a burned house's doors scorched nearly black)
				var lk := BuildingKit.nodes(pv, rng)
				lk.soot = 0.7 if _ruined else 0.0
				BuildingOpenings.leaf(lk, Vector2(0.88, 2.06), "ledged" if barn else "panelled", dc, -sx)
				_door_leaves.append([pv, a])
	if _ruined and not barn:
		# an opening's reveals, where the flames poured out of it: charred
		# black up under its head, smoked down its sides, ash on its sill
		for g: Rect2 in gaps:
			var h := g.size.y
			k.block(Vector3(g.size.x, 0.006, 0.4), Vector3(g.get_center().x, g.end.y - 0.003, -0.2), "plaster", Color(0.06, 0.055, 0.05), Vector3.ZERO, false)
			for sx: float in [-1.0, 1.0]:
				var jx := g.get_center().x + sx * (g.size.x * 0.5 - 0.003)
				k.block(Vector3(0.006, h * 0.55, 0.4), Vector3(jx, g.end.y - h * 0.275, -0.2), "plaster", Color(0.08, 0.072, 0.065), Vector3.ZERO, false)
				k.block(Vector3(0.006, h * 0.45, 0.4), Vector3(jx, g.position.y + h * 0.225, -0.2), "plaster", Color(0.2, 0.18, 0.16), Vector3.ZERO, false)
			if g.position.y > 0.1:
				k.block(Vector3(g.size.x, 0.006, 0.4), Vector3(g.get_center().x, g.position.y + 0.003, -0.2), "plaster", Color(0.26, 0.245, 0.23), Vector3.ZERO, false)
			# and outside, the smoke that poured out of its top licked up the
			# face either side of it, black at its edge, thinning away
			var lick := minf(0.4, L * 0.5 - g.end.x - 0.02)
			var y0 := g.position.y + g.size.y * 0.45
			if lick > 0.12 and RUIN_CUT - y0 > 0.2:
				for sx: float in [-1.0, 1.0]:
					var rx := g.end.x if sx > 0.0 else g.position.x - lick
					BuildingWeathering.stain(k, Rect2(rx, y0, lick, RUIN_CUT - y0), surf, Callable(self, "_tone"), Color(0.09, 0.085, 0.08), func(u: float, v: float) -> float:
						var near := 1.0 - u if sx > 0.0 else u
						return pow(near, 1.3) * pow(v, 0.7) * 1.25, 4, 4, 6 if sx > 0.0 else 5)
	if _ruined:
		_ruin_crown(_kit(rng), L, material, wall, crown, null if barn else BuildingFurnishings.INTERIORS[(ci * 4 + 1) % BuildingFurnishings.INTERIORS.size()], rng, gaps)
	_wall_fixtures(k, rng, L, barn, ivied, lamp_side)
	# a ruined or shelled house sheds debris at the foot of its walls, and a
	# shot-out window its glass on the ground under it (a stream of its own,
	# so nothing else about the wall changes)
	var fall := RandomNumberGenerator.new()
	fall.seed = rng.seed ^ 0x6b1d5e
	if dark and (_ruined or not barn):
		# (what the wall was built of: its own brick or stone, or the common
		# brick under a house's render, and the render off its face; a
		# burned barn's charred boards)
		BuildingWeathering.spill(k, L, wall, fall, finish, Mats.COMMON_BRICK if finish == "render" else wall)
	if shot_out and fall.randf() < 0.7:
		BuildingWeathering.shards(k, 0.0, 1.3, fall)


## What's fixed to the outside of a house wall (`k` at its face): on a plain
## wall, the cabinet the mains come in at, an outside tap (a hose on a hook
## by some), an air conditioner on brackets or on a pad at its foot, a dish on
## an arm (its top clear of the gutter); by a front door the house's number, a letterbox
## (on the side the lamp isn't), a mat on the step. Kept clear of the corners
## and the downpipes there, and of ivy. A barn has only its meter and tap.
## Drawn from a stream of its own, so nothing else about the wall changes.
func _wall_fixtures(k: BuildingKit, rng: RandomNumberGenerator, L: float, barn: bool, ivied: bool, lamp_side: float) -> void:
	var fix := RandomNumberGenerator.new()
	fix.seed = rng.seed ^ 0x2f1d7a3b
	var room := L * 0.5 - 0.6
	var pick := fix.randf()
	var at := fix.randf()
	if variant == 0 and not ivied and room > 0.3:
		if pick < 0.08:
			var gas := fix.randf() < 0.4
			BuildingFittings.meter_box(k, Vector3(lerpf(-room + 0.25, room - 0.25, at), 0.0 if gas else fix.randf_range(0.4, 0.7), 0), gas)
		elif pick < 0.16:
			var hose: Variant = BuildingFittings.HOSES[fix.randi() % BuildingFittings.HOSES.size()] if fix.randf() < 0.55 else null
			BuildingFittings.tap(k, Vector3(lerpf(-room, room - (0.6 if hose != null else 0.1), at), 0.55, 0), hose)
		elif pick < 0.23 and not barn and room > 0.5:
			var cx := lerpf(-room + 0.4, room - 0.54, at)
			# (a ruin's wall may no longer stand as high as a unit up on it, nor
			# a dish's arm: its unit's on a pad at its foot, its dish gone)
			if fix.randf() < 0.55 and not _ruined:
				BuildingFittings.wall_unit(k, Vector3(cx, fix.randf_range(1.75, 2.05), 0))
			else:
				k.box(Vector3(0.95, 0.08, 0.52), Vector3(cx, 0.04, 0.3), "concrete", Color(0.55, 0.54, 0.5))
				BuildingFittings.ac_unit(k, Vector3(cx, 0.08, 0.28))
		elif pick < 0.29 and not barn and not _ruined:
			BuildingFittings.wall_dish(k, Vector3(lerpf(-room + 0.4, room - 0.4, at), fix.randf_range(1.85, 2.1), 0),
				Vector3(fix.randf_range(0.8, 1.0), fix.randf_range(-0.6, 0.6), 0))
	elif variant == 2 and not barn:
		# the number and letterbox on the wall beside the door, the lamp's
		# other side
		var side := -lamp_side if lamp_side != 0.0 else (1.0 if at < 0.5 else -1.0)
		var sx := side * (0.95 + L * 0.5) * 0.5
		if L > 2.45 and pick < 0.7:
			var c: Array = BuildingFittings.NUMBERS[fix.randi() % BuildingFittings.NUMBERS.size()]
			BuildingFittings.house_number(k, Vector3(sx, 1.72, 0), fix.randi_range(1, 98), c[0], c[1])
		if L > 2.45 and fix.randf() < 0.35:
			BuildingFittings.letterbox(k, Vector3(sx, 1.15, 0), BuildingFittings.LETTERBOXES[fix.randi() % BuildingFittings.LETTERBOXES.size()])
		if fix.randf() < 0.5:
			BuildingFittings.doormat(k, Vector3(0, 0.14, 0.3), BuildingFittings.MATS[fix.randi() % BuildingFittings.MATS.size()])


## A parish church's west tower (`size`: its side, its height to the
## battlements; `variant` the church's colour index): coursed stone over a
## chamfered plinth, dressed quoins long and short up its corners, string
## courses between its three stages - the west door under a pointed arch and
## a hood mould, a tall traceried window over it, a clock on its north and
## south faces, two louvred lancets in each face of the belfry - and over
## them a cornice, battlements, a pinnacle at each corner and a slate spire
## with a gilded cross. Its ground stage is the west porch: the doorway
## stands open, its oak doors folded back against the walls inside, and at
## the far side of it is the nave's west door (Structure.church_walls).
## Above that it is solid: men take cover against it.
func _church_model(rng: RandomNumberGenerator) -> void:
	var k := _kit(rng)
	k.sink.cast_all = true
	var tw := size.x
	var th := size.y
	var hw := tw * 0.5
	var wt := CHURCH_TOWER_WALL
	var dw := CHURCH_WEST_DOOR
	var st := CHURCH_STAGE
	var wall := BuildingMaterials.house_color(variant, CHURCH_DRESS)
	var dress := CHURCH_DRESS
	# the ground stage: its north and south walls, its west wall either side
	# of the doorway and over it; the flags on its floor, the boards of the
	# ringing chamber's floor over it
	var pw := hw - wt - dw * 0.5
	for sx: float in [-1.0, 1.0]:
		k.box(Vector3(wt, st, tw), Vector3(sx * (hw - wt * 0.5), st * 0.5, 0), "church_stone", wall)
		k.box(Vector3(pw, st, wt), Vector3(sx * (dw * 0.5 + pw * 0.5), st * 0.5, -hw + wt * 0.5), "church_stone", wall)
	k.box(Vector3(dw, st - CHURCH_DOOR_H, wt), Vector3(0, (st + CHURCH_DOOR_H) * 0.5, -hw + wt * 0.5), "church_stone", wall)
	k.plate(Vector3(tw - wt * 2.0, 0.05, tw - wt), Vector3(0, 0.03, wt * 0.5), "stone", dress.darkened(0.3))
	k.plate(Vector3(tw - wt * 2.0, 0.04, tw - wt), Vector3(0, st - 0.02, wt * 0.5), "wood_dark", Color(0.2, 0.14, 0.09))
	k.plate(Vector3(0.05, st - 0.2, tw - wt - 0.1), Vector3(hw - wt - 0.02, st * 0.5, wt * 0.5), "plaster", Color(0.84, 0.82, 0.76))
	k.plate(Vector3(0.05, st - 0.2, tw - wt - 0.1), Vector3(-hw + wt + 0.02, st * 0.5, wt * 0.5), "plaster", Color(0.84, 0.82, 0.76))
	# above it, solid to the battlements
	k.box(Vector3(tw, th - st, tw), Vector3(0, st + (th - st) * 0.5, 0), "church_stone", wall)
	# the plinth and its weathering, open across the doorway; string courses
	_church_course(k, tw, -0.3, 1.3, 0.15, dw, dress.darkened(0.2))
	_church_course(k, tw, 0.25, 0.5, 0.07, dw, dress.darkened(0.12))
	for y: float in [5.2, 10.4]:
		_church_course(k, tw, y, 0.18, 0.08, 0.0, dress)
	# quoins, long and short in turn up each corner
	for cx: float in [-1.0, 1.0]:
		for cz: float in [-1.0, 1.0]:
			var y := 0.5
			var i := 0
			while y < th - 0.35:
				var long := i % 2 == 0
				var s := Vector3(0.62, 0.3, 0.32) if long else Vector3(0.32, 0.3, 0.62)
				k.box(s, Vector3(cx * (hw - s.x * 0.5 + 0.025), y + 0.15, cz * (hw - s.z * 0.5 + 0.025)), "stone", dress.darkened(rng.randf_range(0.0, 0.08)), Vector3.ZERO, false)
				y += 0.32
				i += 1
	var faces := []
	for f in 4:
		var a := f * PI * 0.5
		faces.append(k.at_point(Vector3(sin(a) * hw, 0, cos(a) * hw), Vector3(0, a, 0)))
	# the west door (the face at -z): dressed jambs, a pointed arch of two
	# orders, the dark of the porch under it, a hood mould, a step
	var west: BuildingKit = faces[2]
	var spring := 2.2
	west.prism(Vector3(dw, 0.85, 0.02), Vector3(0, spring + 0.425, 0.006), "plain_dark", Color(0.03, 0.03, 0.03))
	west.plate(Vector3(dw, CHURCH_DOOR_H - spring, 0.02), Vector3(0, (spring + CHURCH_DOOR_H) * 0.5, 0.006), "plain_dark", Color(0.03, 0.03, 0.03))
	for sx: float in [-1.0, 1.0]:
		west.box(Vector3(0.22, spring, 0.16), Vector3(sx * (dw * 0.5 + 0.11), spring * 0.5, 0.06), "stone", dress)
		west.box(Vector3(0.14, spring, 0.1), Vector3(sx * (dw * 0.5 + 0.3), spring * 0.5, 0.05), "stone", dress.darkened(0.06))
		west.bar(Vector3(sx * (dw * 0.5 + 0.11), spring, 0.06), Vector3(0, spring + 0.95, 0.06), 0.22, 0.16, "stone", dress)
		west.bar(Vector3(sx * (dw * 0.5 + 0.3), spring, 0.05), Vector3(0, spring + 1.15, 0.05), 0.14, 0.1, "stone", dress.darkened(0.06))
		west.bar(Vector3(sx * (dw * 0.5 + 0.48), spring - 0.05, 0.08), Vector3(0, spring + 1.33, 0.08), 0.08, 0.16, "stone", dress.lightened(0.05))
		west.box(Vector3(0.2, 0.16, 0.18), Vector3(sx * (dw * 0.5 + 0.5), spring - 0.12, 0.09), "stone", dress.lightened(0.05))
	west.box(Vector3(dw + 0.6, 0.14, 0.7), Vector3(0, 0.07, 0.35), "stone", dress.darkened(0.12))
	# the oak doors, folded back inside
	var oak := Color(0.26, 0.17, 0.1)
	for sx: float in [-1.0, 1.0]:
		BuildingOpenings.leaf(west.at_point(Vector3(sx * dw * 0.5, 0, -wt - 0.04), Vector3(0, PI, 0)), Vector2(minf(pw, dw * 0.5) - 0.04, spring), "ledged", oak, -sx)
	# the west window over it, between the string courses
	_church_lights(west, 5.6, 7.0, rng)
	_church_head(west, 7.0, rng)
	# the clock, on the north and south faces
	for ck: BuildingKit in [faces[1], faces[3]]:
		ck.cyl(0.74, 0.74, 0.06, Vector3(0, 8.5, 0.03), "paint", Color(0.9, 0.88, 0.82), Vector3(PI * 0.5, 0, 0), 20)
		ck.part(BuildingKit.ring(0.7, 0.82), "stone", Mats.place(Vector3(0, 8.5, 0.06), Vector3(PI * 0.5, 0, 0)), dress, false)
		for m in 12:
			var ma := TAU * m / 12.0
			ck.plate(Vector3(0.03, 0.1, 0.01), Vector3(sin(ma) * 0.6, 8.5 + cos(ma) * 0.6, 0.065), "metal_dark", Color(0.1, 0.1, 0.1), Vector3(0, 0, -ma))
		var hr := rng.randf() * TAU
		var mn := rng.randf() * TAU
		ck.bar(Vector3(0, 8.5, 0.08), Vector3(sin(hr) * 0.38, 8.5 + cos(hr) * 0.38, 0.08), 0.045, 0.015, "metal_dark", Color(0.08, 0.08, 0.08), false)
		ck.bar(Vector3(0, 8.5, 0.09), Vector3(sin(mn) * 0.58, 8.5 + cos(mn) * 0.58, 0.09), 0.03, 0.015, "metal_dark", Color(0.08, 0.08, 0.08), false)
	# the belfry: two louvred lancets in each face
	for bk: BuildingKit in faces:
		for sx: float in [-1.0, 1.0]:
			var x := sx * 0.62
			bk.box(Vector3(0.74, 2.1, 0.06), Vector3(x, 12.15, -0.02), "plain_dark", Color(0.06, 0.06, 0.06))
			BuildingOpenings.louvre(bk, Vector3(x, 12.15, 0.0), Vector2(0.64, 1.95), Color(0.3, 0.25, 0.2), "wood")
			bk.prism(Vector3(0.74, 0.45, 0.05), Vector3(x, 13.2 + 0.225, -0.02), "plain_dark", Color(0.06, 0.06, 0.06))
			for side: float in [-1.0, 1.0]:
				bk.box(Vector3(0.14, 2.1, 0.14), Vector3(x + side * 0.44, 12.15, 0.04), "stone", dress)
				bk.bar(Vector3(x + side * 0.44, 13.2, 0.04), Vector3(x, 13.75, 0.04), 0.13, 0.12, "stone", dress)
		bk.bar(Vector3(-1.3, 13.2, 0.07), Vector3(0, 14.25, 0.07), 0.08, 0.14, "stone", dress.lightened(0.05))
		bk.bar(Vector3(1.3, 13.2, 0.07), Vector3(0, 14.25, 0.07), 0.08, 0.14, "stone", dress.lightened(0.05))
	# the top: a cornice, battlements, a pinnacle at each corner, the spire
	k.box(Vector3(tw + 0.3, 0.3, tw + 0.3), Vector3(0, th + 0.15, 0), "stone", dress)
	for f in 4:
		var a := f * PI * 0.5
		var along := Vector3(cos(a), 0, -sin(a))
		var out := Vector3(sin(a), 0, cos(a))
		k.box(Vector3(tw + 0.3, 0.35, 0.3), Vector3(0, th + 0.47, 0) + out * (hw), "stone", dress, Vector3(0, a, 0))
		for i in 4:
			k.box(Vector3(0.5, 0.5, 0.3), Vector3(0, th + 0.9, 0) + out * (hw) + along * ((i - 1.5) * 1.15), "stone", dress, Vector3(0, a, 0))
	for cx: float in [-1.0, 1.0]:
		for cz: float in [-1.0, 1.0]:
			var p := Vector3(cx * (hw + 0.02), th + 0.3, cz * (hw + 0.02))
			k.box(Vector3(0.44, 1.0, 0.44), p + Vector3(0, 0.5, 0), "stone", dress)
			k.cyl(0.0, 0.27, 1.4, p + Vector3(0, 1.0 + 0.7, 0), "stone", dress, Vector3(0, PI * 0.25, 0), 4)
	k.cyl(0.0, tw * 0.4, CHURCH_SPIRE, Vector3(0, th + 0.3 + CHURCH_SPIRE * 0.5, 0), "plain_dark", CHURCH_SLATE.darkened(0.05), Vector3(0, PI / 8.0, 0), 8)
	# lucarnes: a little gabled light on each cardinal face of the spire
	for f in 4:
		var a := f * PI * 0.5
		var lk := k.at_point(Vector3(sin(a), 0, cos(a)) * (tw * 0.4 * 0.72), Vector3(0, a, 0))
		var ly := th + 0.3 + CHURCH_SPIRE * 0.28
		lk.box(Vector3(0.5, 0.7, 0.5), Vector3(0, ly, 0), "stone", dress)
		lk.prism(Vector3(0.62, 0.42, 0.6), Vector3(0, ly + 0.56, 0), "plain_dark", CHURCH_SLATE.darkened(0.05))
		lk.box(Vector3(0.22, 0.42, 0.04), Vector3(0, ly - 0.02, 0.25), "plain_dark", Color(0.05, 0.05, 0.05))
	var tip := Vector3(0, th + 0.3 + CHURCH_SPIRE, 0)
	var gold := Color(0.72, 0.58, 0.26)
	k.part(Res.sphere(0.13, 8), "metal", Transform3D(Basis.IDENTITY, tip + Vector3(0, 0.08, 0)), gold, false)
	k.bar(tip, tip + Vector3(0, 1.3, 0), 0.07, 0.07, "metal", gold, false)
	k.bar(tip + Vector3(-0.35, 0.95, 0), tip + Vector3(0.35, 0.95, 0), 0.07, 0.07, "metal", gold, false)


## A course of stone round the tower (`tw` square) at height `y`, `h` deep
## and standing `out` proud of its faces, open across the west doorway (`gap`
## wide) when it has one.
func _church_course(k: BuildingKit, tw: float, y: float, h: float, out: float, gap: float, col: Color) -> void:
	var d := out + 0.1
	var s := tw + out * 2.0
	var r := tw * 0.5 + out - d * 0.5
	for sx: float in [-1.0, 1.0]:
		k.box(Vector3(d, h, s), Vector3(sx * r, y, 0), "stone", col)
	k.box(Vector3(s, h, d), Vector3(0, y, r), "stone", col)
	if gap <= 0.0:
		k.box(Vector3(s, h, d), Vector3(0, y, -r), "stone", col)
		return
	var run := (s - gap) * 0.5
	for sx: float in [-1.0, 1.0]:
		k.box(Vector3(run, h, d), Vector3(sx * (gap * 0.5 + run * 0.5), y, -r), "stone", col)


## The walls of a church's nave (`W` wide, `L` long, its west end at -z) or
## of its chancel (`chancel`), in the body's own frame: [where the wall's
## middle is (x, z), its yaw (its +z out), its length, its variant (0 plain,
## 1 a lancet, 2 a door)]. The long sides in bays of about 2.8 m with a
## lancet in each, the south door (in the porch) in the south side's west
## bay; the nave's west end either side of the tower, and the west door
## between them, under the tower; its east end either side of the chancel
## arch; the chancel's east end, open to the nave at its west. MapGen lays
## the walls by this and the roof draws their upper parts by it.
static func church_walls(W: float, L: float, chancel: bool) -> Array:
	var out := []
	var segs := maxi(1, int(round(L / 2.8)))
	var seg := L / segs
	for side: float in [-1.0, 1.0]:
		for i in segs:
			var v := 2 if not chancel and side < 0.0 and i == 0 else 1
			out.append([Vector2(side * W * 0.5, -L * 0.5 + (i + 0.5) * seg), PI * 0.5 * side, seg, v])
	var e_len := W - 0.4
	if chancel:
		var n := maxi(1, int(round(e_len / 2.8)))
		for i in n:
			out.append([Vector2(-e_len * 0.5 + (i + 0.5) * e_len / n, L * 0.5), 0.0, e_len / n, 1])
	else:
		var west := (e_len - CHURCH_TOWER) * 0.5
		var east := (e_len - (W - 2.4)) * 0.5
		for sx: float in [-1.0, 1.0]:
			out.append([Vector2(sx * (CHURCH_TOWER * 0.5 + west * 0.5), -L * 0.5), PI, west, 0])
			out.append([Vector2(sx * ((W - 2.4) * 0.5 + east * 0.5), L * 0.5), 0.0, east, 0])
		out.append([Vector2(0, -L * 0.5), PI, CHURCH_TOWER, 2])
	return out


## Where the south porch stands in front of a church wall entry (`e`, from
## church_walls) and which way its side walls run: [the porch's middle (x,
## z), its yaw] in the body's frame, or [] if the wall isn't the south door.
static func church_porch(e: Array) -> Array:
	if int(e[3]) != 2 or absf(sin(float(e[1]))) < 0.5:
		return []
	var p: Vector2 = e[0]
	var n := Vector2(sin(float(e[1])), cos(float(e[1])))
	return [p + n * (0.2 + CHURCH_PORCH.y * 0.5), float(e[1])]


## The church's dressed stone (quoins, string courses, window surrounds), its
## slate, and the colours in its windows' glass.
const CHURCH_DRESS := Color(0.74, 0.7, 0.62)
const CHURCH_SLATE := Color(0.31, 0.3, 0.29)
const CHURCH_GLASS := [Color(0.42, 0.09, 0.1), Color(0.1, 0.16, 0.42), Color(0.52, 0.38, 0.1), Color(0.12, 0.3, 0.16), Color(0.32, 0.12, 0.34)]


## A church's wall (the ground floor's part of it; the roof draws the rest
## up to the eaves): coursed stone over a dressed plinth, plastered and
## whitewashed inside; a window wall the lower part of a tall two-light
## lancet (its sill a man's chest high, so men inside fire from it), a door
## wall a door under a pointed stone arch, its oak doors hung to swing; the
## odd bullet strike.
func _church_wall_detail(rng: RandomNumberGenerator, L: float, _ci: int, wall: Color) -> void:
	var k := _kit(rng).at_point(Vector3(0, 0, 0.2))
	var gaps: Array = []
	if variant == 1:
		gaps = [Rect2(-0.65, 1.0, 1.3, 1.0)]
	elif variant == 2:
		gaps = [Rect2(-0.95, 0.0, 1.9, 2.2)]
	BuildingWalls.face(k, L, 3.0, "church", wall, gaps, {"plinth": 0.45})
	k.box(Vector3(L, 0.5, 0.42), Vector3(0, -0.25, -0.2), "stone", CHURCH_DRESS.darkened(0.2))
	var room := _kit(rng).at_point(Vector3(0, 0, -0.2), Vector3(0, PI, 0))
	BuildingFurnishings.lining(room, L, 3.0, gaps, Color(0.86, 0.84, 0.78))
	var war := RandomNumberGenerator.new()
	war.seed = rng.seed ^ 0x3b0a7c55
	if war.randf() < 0.22:
		BuildingWeathering.pocks(k, Vector2(war.randf_range(-L * 0.35, L * 0.35), war.randf_range(1.0, 2.6)), war.randf_range(0.5, 1.1), war.randi_range(8, 20),
			wall.lightened(0.18).lerp(Color(0.72, 0.7, 0.66), 0.5), war, gaps, L * 0.5)
	match variant:
		1:
			_church_lights(k, 1.0, 3.0, rng)
			_church_lights(room, 2.0, 3.0, rng, false)
		2:
			var w := 1.9
			BuildingOpenings.doorway(k, Vector3.ZERO, Vector2(w, 2.2), {"material": "church", "wall": wall, "frame": CHURCH_DRESS, "surround": false})
			# the pointed arch over it, the tympanum dark in it
			k.prism(Vector3(w, 0.7, 0.04), Vector3(0, 2.2 + 0.35, -0.04), "plain_dark", Color(0.12, 0.1, 0.09))
			for sx: float in [-1.0, 1.0]:
				k.bar(Vector3(sx * (w * 0.5 + 0.12), 2.2, 0.05), Vector3(0, 3.0, 0.05), 0.22, 0.14, "stone", CHURCH_DRESS)
				k.box(Vector3(0.24, 2.2, 0.14), Vector3(sx * (w * 0.5 + 0.12), 1.1, 0.05), "stone", CHURCH_DRESS)
			var oak := Color(0.26, 0.17, 0.1)
			_door_leaves = []
			for sx: float in [-1.0, 1.0]:
				var a: float = -sx * rng.randf_range(1.0, 1.55)
				var pv := Node3D.new()
				pv.position = Vector3(sx * (w * 0.5 - 0.09), 0, DOOR_Z)
				pv.rotation.y = 0.0 if door_shut else a
				model.add_child(pv)
				BuildingOpenings.leaf(BuildingKit.nodes(pv, rng), Vector2(0.88, 2.06), "ledged", oak, -sx)
				_door_leaves.append([pv, a])


## A two-light window's straight part, from `y0` up to `y1`, in a face kit:
## two lights of leaded glass either side of a stone mullion, saddle bars
## across them and a coloured panel in each (the glass is stained), dressed
## jambs and a sill where it starts (`outer`: the outside face, which has the
## jambs and the sill).
func _church_lights(k: BuildingKit, y0: float, y1: float, rng: RandomNumberGenerator, outer := true) -> void:
	var glass: Color = [Color(0.2, 0.24, 0.3), Color(0.27, 0.22, 0.25), Color(0.22, 0.26, 0.23), Color(0.24, 0.24, 0.27)][rng.randi() % 4]
	var w := 1.2
	var ym := (y0 + y1) * 0.5
	k.plate(Vector3(w, y1 - y0, 0.02), Vector3(0, ym, 0.012), "glass", glass)
	for sx: float in [-1.0, 1.0]:
		var jewel: Color = CHURCH_GLASS[rng.randi() % CHURCH_GLASS.size()]
		k.plate(Vector3(0.36, minf(0.62, (y1 - y0) * 0.55), 0.008), Vector3(sx * 0.3, ym, 0.024), "glass", jewel)
	k.plate(Vector3(0.08, y1 - y0, 0.06), Vector3(0, ym, 0.035), "stone", CHURCH_DRESS)
	var y := y0 + 0.45
	while y < y1 - 0.05:
		k.plate(Vector3(w, 0.02, 0.016), Vector3(0, y, 0.03), "metal_dark", Color(0.1, 0.1, 0.1))
		y += 0.45
	if outer:
		for sx: float in [-1.0, 1.0]:
			k.box(Vector3(0.16, y1 - y0, 0.12), Vector3(sx * (w * 0.5 + 0.08), ym, 0.05), "stone", CHURCH_DRESS)
		if y0 < 1.5 or y0 > 5.0:
			k.box(Vector3(w + 0.4, 0.12, 0.22), Vector3(0, y0 - 0.06, 0.09), "stone", CHURCH_DRESS)


## A two-light window's head over `top`, in a face kit: the two lights'
## pointed heads, a round light in the tracery over them, all glazed, under
## a pointed arch of dressed stone and a hood mould.
func _church_head(k: BuildingKit, top: float, rng: RandomNumberGenerator) -> void:
	var dress := CHURCH_DRESS
	k.prism(Vector3(1.2, 0.8, 0.02), Vector3(0, top + 0.4, 0.012), "glass", CHURCH_GLASS[rng.randi() % CHURCH_GLASS.size()].darkened(0.3))
	for sx: float in [-1.0, 1.0]:
		k.bar(Vector3(sx * 0.6, top, 0.03), Vector3(sx * 0.3, top + 0.4, 0.03), 0.06, 0.05, "stone", dress)
		k.bar(Vector3(0, top, 0.03), Vector3(sx * 0.3, top + 0.4, 0.03), 0.06, 0.05, "stone", dress)
		k.bar(Vector3(sx * 0.68, top, 0.05), Vector3(0, top + 0.82, 0.05), 0.16, 0.12, "stone", dress)
		k.bar(Vector3(sx * 0.84, top - 0.1, 0.09), Vector3(0, top + 0.98, 0.09), 0.07, 0.14, "stone", dress.lightened(0.05))
		k.box(Vector3(0.14, 0.12, 0.16), Vector3(sx * 0.86, top - 0.12, 0.09), "stone", dress.lightened(0.05))
	k.part(BuildingKit.ring(0.1, 0.14), "stone", Mats.place(Vector3(0, top + 0.53, 0.03), Vector3(PI * 0.5, 0, 0)), dress, false)


## A church's roof (`size`: its body's width, its eaves' height, its length
## along z, the west end at -z; its body a nave, or a chancel if short): the
## walls above the ground floor's up to the eaves (the rest of each window:
## its lights, its traceried head), a stone string course where they start,
## quoins up the corners, stepped buttresses between the nave's bays, the
## south porch's timber frame and roof on its dwarf walls, and a steep slate
## roof with lead flashings, a gable wall at each end (the nave's over the
## chancel and against the tower). All of it lifts off when men go in, as a
## house's roof does.
func _church_roof(rng: RandomNumberGenerator, ci: int) -> void:
	var W := size.x
	var L := size.z
	var h := size.y
	var chancel := L < 6.0
	var wall := BuildingMaterials.house_color(ci, CHURCH_DRESS)
	var k := _kit(rng)
	k.sink.cast_all = true
	var plan := church_walls(W, L, chancel)
	for e: Array in plan:
		var p: Vector2 = e[0]
		var length: float = e[2]
		var wk := k.at_point(Vector3(p.x, 0, p.y), Vector3(0, e[1], 0))
		# (the nave's ends are drawn whole, below)
		if chancel or absf(sin(float(e[1]))) > 0.5:
			wk.box(Vector3(length, h - 3.0, 0.4), Vector3(0, 3.0 + (h - 3.0) * 0.5, 0), "church_stone", wall)
			wk.box(Vector3(length, 0.14, 0.1), Vector3(0, 3.0, 0.23), "stone", CHURCH_DRESS)
		if int(e[3]) == 1:
			var fk := wk.at_point(Vector3(0, 0, 0.2))
			var top := minf(3.0 + 1.3, h - 1.3)
			_church_lights(fk, 3.0, top, rng)
			_church_lights(wk.at_point(Vector3(0, 0, -0.2), Vector3(0, PI, 0)), 3.0, top, rng, false)
			_church_head(fk, top, rng)
		var porch := church_porch(e)
		if not porch.is_empty():
			_church_porch(wk.at_point(Vector3(0, 0, 0.2 + CHURCH_PORCH.y * 0.5)), rng)
	# the nave's end walls above the ground floor: over the chancel arch, and
	# against the tower
	if not chancel:
		for ez: float in [-1.0, 1.0]:
			k.box(Vector3(W - 0.4, h - 3.0, 0.4), Vector3(0, 3.0 + (h - 3.0) * 0.5, ez * L * 0.5), "church_stone", wall)
			k.box(Vector3(W - 0.4, 0.14, 0.1), Vector3(0, 3.0, ez * (L * 0.5 + 0.23)), "stone", CHURCH_DRESS)
		# stepped buttresses between the bays
		var segs := maxi(1, int(round(L / 2.8)))
		for i in range(1, segs):
			var z := -L * 0.5 + L * i / segs
			for sx: float in [-1.0, 1.0]:
				k.box(Vector3(0.55, h * 0.62, 0.7), Vector3(sx * (W * 0.5 + 0.47), h * 0.31, z), "stone", CHURCH_DRESS.darkened(0.06))
				k.box(Vector3(0.36, h * 0.24, 0.56), Vector3(sx * (W * 0.5 + 0.38), h * 0.74, z), "stone", CHURCH_DRESS.darkened(0.06))
				k.prism(Vector3(0.56, 0.36, 0.36), Vector3(sx * (W * 0.5 + 0.38), h * 0.86 + 0.18, z), "stone", CHURCH_DRESS, Vector3(0, PI * 0.5, 0))
	# quoins up the corners above the ground floor's (the floor has theirs)
	for c: Vector2 in _church_corners(W, L, chancel):
		_church_quoins(k, c, 3.0, h, rng)
	var rk := k.at_point(Vector3.ZERO, Vector3(0, PI * 0.5, 0))
	BuildingRoofs.gable(rk, L, W, h, 50.0, 0.35, "roof_tile", CHURCH_SLATE,
		{"gable_material": "church", "gable_col": wall, "trim": Color(0.2, 0.2, 0.21), "gable_inset": -0.07, "gutters": not chancel,
		"downpipes": [[L * 0.5 - 0.6, 1.0], [-(L * 0.5 - 0.6), -1.0]], "wall_face": W * 0.5 + 0.2, "wall_face_x": L * 0.5 + 0.2})
	# (its snow, SnowRoof: the lips along its eaves, as a house's; a church
	# isn't heated through the week, so no icicles hang from it)
	_roof_form = {"L": L, "W": W, "h": h, "pitch": 50.0, "fx": L * 0.5 + 0.2, "fz": W * 0.5 + 0.2, "hipped": false, "barn": false,
		"cold": true, "ang": PI * 0.5}
	# a stone cross on the east gable of each
	var apex := Vector3(0, h + (W * 0.5) * tan(deg_to_rad(50.0)) + 0.05, L * 0.5 + 0.1)
	k.box(Vector3(0.12, 0.9, 0.12), apex + Vector3(0, 0.45, 0), "stone", CHURCH_DRESS)
	k.box(Vector3(0.5, 0.12, 0.12), apex + Vector3(0, 0.62, 0), "stone", CHURCH_DRESS)


## The outer corners of a church body's walls that show (the nave's four; a
## chancel's two at its east end), in its frame.
static func _church_corners(W: float, L: float, chancel: bool) -> Array:
	var out := []
	for sx: float in [-1.0, 1.0]:
		out.append(Vector2(sx * (W * 0.5 + 0.2), L * 0.5 + 0.2))
		if not chancel:
			out.append(Vector2(sx * (W * 0.5 + 0.2), -L * 0.5 - 0.2))
	return out


## Dressed quoins up a church's outer corner `c`, from `y0` to `y1`: long and
## short in turn, each one tight in the corner (and filling it: the walls
## meet short of their outer corner).
func _church_quoins(k: BuildingKit, c: Vector2, y0: float, y1: float, rng: RandomNumberGenerator) -> void:
	var sx := signf(c.x)
	var sz := signf(c.y)
	var y := y0
	var i := 0
	while y + 0.2 < y1:
		var hgt := minf(0.3, y1 - y)
		var s := Vector3(0.62, hgt, 0.42) if i % 2 == 0 else Vector3(0.42, hgt, 0.62)
		k.box(s, Vector3(c.x - sx * (s.x * 0.5 - 0.025), y + hgt * 0.5, c.y - sz * (s.z * 0.5 - 0.025)), "stone", CHURCH_DRESS.darkened(rng.randf_range(0.0, 0.08)), Vector3.ZERO, false)
		y += hgt + 0.02
		i += 1


## The south porch, in a frame at its middle (its +z out from the church):
## an oak frame on its stone dwarf walls (those are low walls of their own:
## MapGen._church) - posts, wall plates, a cambered tie beam and arch braces
## over its mouth, cusped barge boards - under a steep slate roof, a stone
## cross on its gable.
func _church_porch(k: BuildingKit, rng: RandomNumberGenerator) -> void:
	var pw := CHURCH_PORCH.x
	var pd := CHURCH_PORCH.y
	var oak := Color(0.3, 0.21, 0.13)
	var low := 0.9
	var eaves := 2.65
	var sides := pw * 0.5 - 0.25
	for sx: float in [-1.0, 1.0]:
		var x := sx * sides
		for z: float in [-pd * 0.5 + 0.2, 0.0, pd * 0.5 - 0.12]:
			k.box(Vector3(0.16, eaves - low, 0.16), Vector3(x, (low + eaves) * 0.5, z), "wood_dark", oak.darkened(rng.randf_range(0.0, 0.1)))
		k.box(Vector3(0.18, 0.12, pd), Vector3(x, low + 0.06, 0), "wood_dark", oak)
		k.box(Vector3(0.2, 0.18, pd + 0.1), Vector3(x, eaves + 0.09, 0), "wood_dark", oak)
		# the arch brace in the mouth
		k.beam(Vector3(x, eaves - 0.7, pd * 0.5 - 0.12), Vector3(sx * 0.35, eaves, pd * 0.5 - 0.12), 0.12, 0.12, "wood_dark", oak)
	k.box(Vector3(pw - 0.3, 0.2, 0.18), Vector3(0, eaves + 0.1, pd * 0.5 - 0.12), "wood_dark", oak)
	# the roof: two slopes of slate over the frame, rafters' ends under them
	var run := pw * 0.5 + 0.2
	var rise := run * tan(deg_to_rad(50.0))
	var slope := run / cos(deg_to_rad(50.0)) + 0.06
	for sx: float in [-1.0, 1.0]:
		k.box(Vector3(slope, 0.08, pd + 0.35), Vector3(sx * run * 0.5, eaves + 0.2 + rise * 0.5, 0.15), "roof_tile", CHURCH_SLATE, Vector3(0, 0, -sx * deg_to_rad(50.0)))
		# the barge boards, and the gable's open triangle (the dark of the roof)
		k.beam(Vector3(sx * (run + 0.02), eaves + 0.12, pd * 0.5 + 0.3), Vector3(0, eaves + 0.2 + rise, pd * 0.5 + 0.3), 0.22, 0.05, "wood_dark", oak.darkened(0.1))
	k.prism(Vector3(pw - 0.1, rise - 0.05, 0.04), Vector3(0, eaves + 0.2 + (rise - 0.05) * 0.5, pd * 0.5 - 0.16), "wood_dark", oak.darkened(0.35))
	k.box(Vector3(0.24, 0.12, pd + 0.4), Vector3(0, eaves + 0.24 + rise, 0.15), "plain_dark", CHURCH_SLATE.darkened(0.2))
	var top := Vector3(0, eaves + 0.28 + rise, pd * 0.5 + 0.28)
	k.box(Vector3(0.1, 0.6, 0.1), top + Vector3(0, 0.3, 0), "stone", CHURCH_DRESS)
	k.box(Vector3(0.36, 0.1, 0.1), top + Vector3(0, 0.42, 0), "stone", CHURCH_DRESS)


## A church's floor: flagstones (their joints), quoins up its outer corners
## (the walls meet short of them), and in the nave pews either side of a
## red runner down the aisle, facing east, the font by the doors, the pulpit
## by the chancel arch on the north side and the lectern on the south; in
## the chancel a tiled floor, the choir stalls either side, the altar on its
## step, a frontal on it and a cross and candlesticks, the rail before it.
## Wood and stone below a man's head: men inside stand among them.
func _church_floor(rng: RandomNumberGenerator) -> void:
	var k := _kit(rng)
	var top := 0.06
	var nave := size.z > 6.0
	var joint := Color(0.36, 0.34, 0.31)
	var x := -size.x * 0.5 + 0.7
	while x < size.x * 0.5 - 0.1:
		k.plate(Vector3(0.012, 0.003, size.z), Vector3(x, top + 0.002, 0), "plain_dark", joint)
		x += 0.7
	var z := -size.z * 0.5 + 0.55
	while z < size.z * 0.5 - 0.1:
		k.plate(Vector3(size.x - 0.02, 0.003, 0.012), Vector3(0, top + 0.002, z), "plain_dark", joint)
		z += 0.55
	for c: Vector2 in _church_corners(size.x, size.z, not nave):
		_church_quoins(k, c, 0.0, 3.0, rng)
	var oak := Color(0.32, 0.22, 0.14)
	var brass := Color(0.75, 0.6, 0.25)
	if nave:
		var aisle := 1.4
		var pew := (size.x - 0.8 - aisle) * 0.5 - 0.1
		k.plate(Vector3(0.9, 0.006, size.z - 1.2), Vector3(0, top + 0.004, 0.2), "canvas", Color(0.3, 0.08, 0.07))
		var pz := -size.z * 0.5 + 3.4
		while pz < size.z * 0.5 - 2.2:
			for side: float in [-1.0, 1.0]:
				var px := side * (aisle * 0.5 + pew * 0.5)
				k.box(Vector3(pew, 0.05, 0.42), Vector3(px, top + 0.45, pz), "wood_dark", oak)
				k.box(Vector3(pew, 0.42, 0.05), Vector3(px, top + 0.7, pz - 0.22), "wood_dark", oak)
				k.box(Vector3(pew - 0.1, 0.04, 0.12), Vector3(px, top + 0.06, pz + 0.3), "canvas", Color(0.36, 0.12, 0.1))
				for ex: float in [-1.0, 1.0]:
					k.box(Vector3(0.06, 0.95, 0.52), Vector3(px + ex * pew * 0.5, top + 0.475, pz - 0.02), "wood_dark", oak.darkened(0.1))
			pz += 1.0
		# the font by the doors (across from the south door, clear of the way
		# in from the west): a bowl on a shaft, an oak cover
		var fz := -size.z * 0.5 + 1.4
		var fx := size.x * 0.25
		k.box(Vector3(0.9, 0.15, 0.9), Vector3(fx, top + 0.075, fz), "stone", CHURCH_DRESS.darkened(0.08))
		k.cyl(0.2, 0.26, 0.6, Vector3(fx, top + 0.45, fz), "stone", CHURCH_DRESS, Vector3.ZERO, 8)
		k.cyl(0.42, 0.34, 0.3, Vector3(fx, top + 0.9, fz), "stone", CHURCH_DRESS, Vector3.ZERO, 8)
		k.cyl(0.0, 0.4, 0.35, Vector3(fx, top + 1.22, fz), "wood_dark", oak.darkened(0.15), Vector3.ZERO, 8)
		# the pulpit: an oak tub on a stone foot, steps up to it, a desk
		var pp := Vector3(size.x * 0.5 - 1.05, top, size.z * 0.5 - 1.1)
		k.cyl(0.2, 0.28, 0.9, pp + Vector3(0, 0.45, 0), "stone", CHURCH_DRESS, Vector3.ZERO, 6)
		k.cyl(0.58, 0.5, 1.0, pp + Vector3(0, 1.4, 0), "wood_dark", oak, Vector3.ZERO, 6)
		k.cyl(0.62, 0.62, 0.06, pp + Vector3(0, 1.93, 0), "wood_dark", oak.darkened(0.1), Vector3.ZERO, 6)
		k.box(Vector3(0.5, 0.04, 0.32), pp + Vector3(-0.3, 1.97, 0), "wood_dark", oak.darkened(0.1), Vector3(0, 0, 0.3))
		for i in 3:
			var sh := 0.3 * (3 - i)
			k.box(Vector3(0.3, sh, 0.55), pp + Vector3(-0.66 - i * 0.3, sh * 0.5, 0), "wood_dark", oak.darkened(0.05))
		# the lectern: a brass eagle on a turned stand, the Bible on its wings
		var lp := Vector3(-size.x * 0.5 + 1.2, top, size.z * 0.5 - 1.2)
		k.cyl(0.24, 0.3, 0.08, lp + Vector3(0, 0.04, 0), "metal", brass, Vector3.ZERO, 10)
		k.cyl(0.05, 0.07, 1.0, lp + Vector3(0, 0.55, 0), "metal", brass, Vector3.ZERO, 8)
		k.part(Res.sphere(0.13, 8), "metal", Transform3D(Basis.IDENTITY, lp + Vector3(0, 1.1, 0)), brass)
		k.box(Vector3(0.6, 0.04, 0.34), lp + Vector3(0, 1.24, 0.04), "metal", brass, Vector3(-0.45, 0, 0))
		k.box(Vector3(0.44, 0.06, 0.3), lp + Vector3(0, 1.29, 0.04), "canvas", Color(0.14, 0.08, 0.07), Vector3(-0.45, 0, 0))
	else:
		# encaustic tiles: red and buff in a band down the middle, black edges
		k.plate(Vector3(size.x - 0.5, 0.008, size.z - 0.6), Vector3(0, top + 0.004, 0), "paint", Color(0.42, 0.18, 0.12))
		var tz := -size.z * 0.5 + 0.6
		while tz < size.z * 0.5 - 0.6:
			k.plate(Vector3(size.x - 0.8, 0.01, 0.22), Vector3(0, top + 0.006, tz), "paint", Color(0.66, 0.56, 0.4))
			tz += 0.5
		# the choir stalls, a desk before each
		for sx: float in [-1.0, 1.0]:
			var cx := sx * (size.x * 0.5 - 0.55)
			k.box(Vector3(0.45, 0.45, 2.2), Vector3(cx, top + 0.225, -0.6), "wood_dark", oak.darkened(0.08))
			k.box(Vector3(0.06, 0.6, 2.2), Vector3(cx + sx * 0.22, top + 0.75, -0.6), "wood_dark", oak.darkened(0.12))
			k.box(Vector3(0.3, 0.9, 2.2), Vector3(cx - sx * 0.48, top + 0.45, -0.6), "wood_dark", oak)
			k.box(Vector3(0.38, 0.04, 2.24), Vector3(cx - sx * 0.48, top + 0.92, -0.6), "wood_dark", oak.darkened(0.1), Vector3(0, 0, sx * 0.2))
		var az := size.z * 0.5 - 0.75
		k.box(Vector3(size.x - 0.6, 0.15, 1.6), Vector3(0, top + 0.075, size.z * 0.5 - 1.0), "stone", CHURCH_DRESS.darkened(0.05))
		k.box(Vector3(1.8, 0.95, 0.75), Vector3(0, top + 0.15 + 0.475, az), "stone", CHURCH_DRESS)
		k.plate(Vector3(1.9, 0.02, 0.85), Vector3(0, top + 1.11, az), "canvas", Color(0.88, 0.86, 0.8))
		k.plate(Vector3(1.86, 0.7, 0.02), Vector3(0, top + 0.75, az - 0.39), "canvas", Color(0.36, 0.12, 0.3))
		k.plate(Vector3(0.1, 0.7, 0.024), Vector3(0, top + 0.75, az - 0.39), "canvas", brass)
		k.box(Vector3(0.06, 0.55, 0.06), Vector3(0, top + 1.4, az + 0.2), "metal", brass)
		k.box(Vector3(0.3, 0.06, 0.06), Vector3(0, top + 1.52, az + 0.2), "metal", brass)
		for sx: float in [-1.0, 1.0]:
			k.cyl(0.03, 0.04, 0.3, Vector3(sx * 0.6, top + 1.27, az + 0.15), "metal", brass, Vector3.ZERO, 6)
			k.cyl(0.012, 0.012, 0.16, Vector3(sx * 0.6, top + 1.5, az + 0.15), "paint", Color(0.92, 0.9, 0.84), Vector3.ZERO, 6)
		var rz := size.z * 0.5 - 2.2
		k.bar(Vector3(-size.x * 0.5 + 0.5, top + 0.75, rz), Vector3(size.x * 0.5 - 0.5, top + 0.75, rz), 0.08, 0.06, "wood_dark", oak)
		var px2 := -size.x * 0.5 + 0.5
		while px2 <= size.x * 0.5 - 0.45:
			if absf(px2) > 0.5:
				k.box(Vector3(0.05, 0.75, 0.05), Vector3(px2, top + 0.375, rz), "wood_dark", oak)
			px2 += 0.35


## Each part of a house wall's body as drawn: [its rect in the face (x, y),
## its tint], so a stain can fade into exactly the wall it lies on.
var _body: Array = []


## The tint of a house wall's face at `p` (face x and y), as its body was drawn.
func _tone(p: Vector2) -> Color:
	var best: Color = _body[0][1] if not _body.is_empty() else Color(1, 1, 1)
	for b: Array in _body:
		if (b[0] as Rect2).grow(0.001).has_point(p):
			return b[1]
	return best


## A parish church's west tower (square, and how tall to its battlements),
## its chancel's length and its spire's height (see MapGen._church).
const CHURCH_TOWER := 4.6
const CHURCH_TOWER_H := 15.5
const CHURCH_CHANCEL := 4.4
const CHURCH_SPIRE := 9.0
## The tower's ground stage (the west porch: how tall to its ceiling, how
## thick its walls, how wide its west doorway and how tall, its head clear of
## a man), and the south porch (wide, deep).
const CHURCH_STAGE := 3.6
const CHURCH_TOWER_WALL := 0.6
const CHURCH_WEST_DOOR := 1.5
const CHURCH_DOOR_H := 2.6
const CHURCH_PORCH := Vector2(3.0, 2.4)


## The house's painted woodwork (window frames, door frames, fascias and barge
## boards), by its colour index.
## (the whites are an old gloss gone dull and a little yellow: never a new paint's glare)
const HOUSE_TRIMS := [Color(0.77, 0.76, 0.7), Color(0.32, 0.23, 0.16), Color(0.23, 0.34, 0.28), Color(0.74, 0.73, 0.67), Color(0.36, 0.38, 0.43)]


## A concrete road bridge on piers - deck, kerbed footways, parapet walls,
## the girders and pier heads under it, abutments into the banks, a lamp at
## each end - or (variant 1) a harbour quay: a massive concrete wall down to
## the seabed with bollards, fenders and a ladder.
func _bridge_model(rng: RandomNumberGenerator) -> void:
	var W := size.x
	var L := size.z
	if variant >= BridgeModels.ARCH:
		BridgeModels.build(BuildingKit.nodes(model, rng), variant, W, L, rng)
		return
	var conc := Color(0.6, 0.58, 0.54)
	var dark_v := Color(0.42, 0.41, 0.39)
	if variant == 1:
		# the quay: a block of concrete from the seabed up, a lip round the top
		_mk(Res.box(Vector3(W, 3.5, L)), "concrete", Vector3(0, -1.72, 0), Vector3.ZERO, conc)
		_mk(Res.box(Vector3(W + 0.3, 0.25, L + 0.3)), "concrete", Vector3(0, -0.02, 0), Vector3.ZERO, conc.lightened(0.06))
		_mk(Res.box(Vector3(W - 1.2, 0.02, L - 1.2)), "concrete_floor", Vector3(0, 0.115, 0), Vector3.ZERO, Color(0.5, 0.49, 0.46), false)
		for sx: float in [-1.0, 1.0]:
			var n := int(L / 5.0)
			for i in n:
				var z := -L * 0.5 + (i + 0.5) * L / n
				# bollards on the edge, tyre fenders on the wall
				_mk(Res.cyl(0.16, 0.2, 0.42, 10), "metal_dark", Vector3(sx * (W * 0.5 - 0.45), 0.31, z), Vector3.ZERO, Color(0.12, 0.12, 0.12))
				_mk(Res.cyl(0.22, 0.22, 0.06, 10), "metal_dark", Vector3(sx * (W * 0.5 - 0.45), 0.53, z), Vector3.ZERO, Color(0.12, 0.12, 0.12))
				var ty := Res.mi(model, Res.torus(0.18, 0.42), Res.mat(Color(0.05, 0.05, 0.05)), Vector3(sx * (W * 0.5 + 0.22), -0.55, z + 1.2), Vector3(0, 0, PI * 0.5), false)
				ty.scale = Vector3(1.0, 1.0, 1.0)
		# a ladder down the far end, a lamp and a mooring post at the head
		for i in 9:
			_mk(Res.box(Vector3(0.5, 0.04, 0.05)), "metal", Vector3(0, -0.2 - i * 0.32, -L * 0.5 - 0.06), Vector3.ZERO, Color(0.3, 0.3, 0.3), false)
		for sx: float in [-0.28, 0.28]:
			_mk(Res.box(Vector3(0.05, 3.0, 0.05)), "metal", Vector3(sx, -1.4, -L * 0.5 - 0.06), Vector3.ZERO, Color(0.3, 0.3, 0.3), false)
		_lamp(Vector3(W * 0.5 - 0.6, 0.1, L * 0.5 - 2.0))
		return
	# the deck: a thick slab, asphalt down the middle between kerbed footways
	_mk(Res.box(Vector3(W, 0.55, L)), "concrete", Vector3(0, -0.25, 0), Vector3.ZERO, conc)
	_mk(Res.box(Vector3(W - 2.0, 0.02, L)), "asphalt", Vector3(0, 0.035, 0), Vector3.ZERO, null, false)
	for sx: float in [-1.0, 1.0]:
		_mk(Res.box(Vector3(0.62, 0.16, L)), "concrete", Vector3(sx * (W * 0.5 - 0.67), 0.08, 0), Vector3.ZERO, conc.lightened(0.05), false)
		# parapet wall with its coping, drain holes along the foot
		_mk(Res.box(Vector3(0.36, 0.9, L - 1.0)), "concrete", Vector3(sx * (W * 0.5 - 0.18), 0.45, 0), Vector3.ZERO, conc)
		BuildingWalls.coping(BuildingKit.nodes(model, rng).at_point(Vector3(sx * (W * 0.5 - 0.18), 0, 0), Vector3(0, PI * 0.5, 0)), L - 0.96, 0.36, 0.9, "concrete", conc.lightened(0.04))
		# the girder under the edge, stained by the weather
		_mk(Res.box(Vector3(0.5, 0.75, L)), "concrete", Vector3(sx * (W * 0.5 - 0.9), -0.88, 0), Vector3.ZERO, dark_v)
		# a white line along the edge of the carriageway
		_mk(Res.box(Vector3(0.12, 0.01, L)), "road_paint", Vector3(sx * (W * 0.5 - 1.15), 0.048, 0), Vector3.ZERO, Color(0.8, 0.79, 0.74), false)
	# the piers: a wall of concrete under the deck, a cutwater upstream and down
	var spans := maxi(2, int(round(L / 9.0)))
	for i in range(1, spans):
		var z := -L * 0.5 + i * L / spans
		_mk(Res.box(Vector3(W * 0.82, 2.6, 1.1)), "concrete", Vector3(0, -2.0, z), Vector3.ZERO, dark_v)
		_mk(Res.box(Vector3(W * 0.9, 0.35, 1.4)), "concrete", Vector3(0, -0.68, z), Vector3.ZERO, conc)
		for sx: float in [-1.0, 1.0]:
			_mk(Res.cyl(0.55, 0.55, 2.6, 8), "concrete", Vector3(sx * W * 0.41, -2.0, z), Vector3.ZERO, dark_v)
	# the abutments, into the banks at either end
	for sz: float in [-1.0, 1.0]:
		_mk(Res.box(Vector3(W - 2.0, 0.008, 0.06)), "metal_dark", Vector3(0, 0.048, sz * (L * 0.5 - 0.4)), Vector3.ZERO, null, false)
		_mk(Res.box(Vector3(W + 0.8, 1.6, 1.4)), "concrete", Vector3(0, -0.85, sz * (L * 0.5 - 0.6)), Vector3.ZERO, dark_v)
		for sx: float in [-1.0, 1.0]:
			_mk(Res.box(Vector3(0.5, 1.1, 0.5)), "concrete", Vector3(sx * (W * 0.5 - 0.18), 0.55, sz * (L * 0.5 - 0.25)), Vector3.ZERO, conc.lightened(0.04))
	_lamp(Vector3(W * 0.5 - 0.2, 0.95, L * 0.5 - 1.2))
	_lamp(Vector3(-(W * 0.5 - 0.2), 0.95, -(L * 0.5 - 1.2)))


## (view) A bridge that isn't whole: built as if it were, then cut. Brought
## down, its middle (BridgeModels.GAP of its length either side of the
## centre) is gone, and the spans that held it lie broken in the river, their
## ends still on the stubs they fell from. Going up, it's out from the near
## bank (-z) as far as the work has got. A member that runs the bridge's
## way (a deck slab, a girder, a truss's chord, a cable, a stretch of
## railing) is cut where the gap is and what's left of it kept, each piece its
## own, drawn in to fit; a short one is kept or not by where it stands.
func _bridge_ruin(rng: RandomNumberGenerator) -> void:
	var L := size.z
	var W := size.x
	var lo: float
	var hi: float
	if not built:
		lo = -L * 0.5 + 2.0 + clampf(progress, 0.0, 1.0) * (L - 2.0)
		hi = INF
	else:
		lo = -L * BridgeModels.GAP
		hi = L * BridgeModels.GAP
	for c in model.get_children():
		var n3 := c as Node3D
		if n3 == null:
			continue
		var mi := c as MeshInstance3D
		if mi == null or mi.mesh == null:
			# (a lamp and its light: kept or not by where it stands)
			if n3.position.z > lo and n3.position.z < hi:
				model.remove_child(n3)
				n3.queue_free()
			continue
		var bb: AABB = mi.transform * mi.mesh.get_aabb()
		var z0 := bb.position.z
		var z1 := bb.end.z
		if z1 <= lo or z0 >= hi:
			continue
		if z1 - z0 < 3.0:
			var zc := (z0 + z1) * 0.5
			if zc > lo and zc < hi:
				model.remove_child(mi)
				mi.queue_free()
			continue
		# the long member: drawn in to what's left of it each side
		var right: MeshInstance3D = null
		if z1 > hi + 0.3:
			right = mi.duplicate() as MeshInstance3D
			model.add_child(right)
			var k := (z1 - hi) / (z1 - z0)
			right.transform = Transform3D(Basis.from_scale(Vector3(1, 1, k)), Vector3(0, 0, hi - z0 * k)) * mi.transform
			var tint: Variant = Mats.get_inst(mi, &"tint")
			if tint != null:
				Mats.set_inst(right, &"tint", tint)
		if z0 < lo - 0.3:
			var k := (lo - z0) / (z1 - z0)
			mi.transform = Transform3D(Basis.from_scale(Vector3(1, 1, k)), Vector3(0, 0, z0 * (1.0 - k))) * mi.transform
		else:
			model.remove_child(mi)
			mi.queue_free()
	if not built:
		return
	# the fallen spans: a slab broken off each stub, its end still up on the
	# stub and the rest down in the river, and the wreckage between
	var col := BridgeModels.color_of(variant)
	var kind := "wood" if variant in [BridgeModels.TIMBER, BridgeModels.PONTOON, BridgeModels.SUSPENSION] else ("metal_dark" if variant in [BridgeModels.TRUSS, BridgeModels.BAILEY, BridgeModels.FOOT] else "concrete")
	var thick := 0.25 if BridgeModels.is_foot(variant) else 0.5
	var drop := 2.2
	for sz: float in [-1.0, 1.0]:
		var span := hi * rng.randf_range(0.75, 0.95)
		var pitch: float = -atan2(drop, span) * sz
		var roll := rng.randf_range(-0.12, 0.12)
		_mk(Res.box(Vector3(W * rng.randf_range(0.8, 0.95), thick, span)), kind, Vector3(rng.randf_range(-0.3, 0.3), -drop * 0.5 - thick * 0.5, sz * (hi - span * 0.5 + 0.3)), Vector3(pitch, 0, roll), col.darkened(0.08))
	for i in rng.randi_range(3, 5):
		var at := Vector3(rng.randf_range(-0.4, 0.4) * W, -LEVEL_UNDER, rng.randf_range(-0.8, 0.8) * hi)
		var e := Vector3(rng.randf_range(0.6, 1.8), rng.randf_range(0.3, 0.7), rng.randf_range(0.6, 2.2))
		_mk(Res.box(e), kind, at, Vector3(rng.randf_range(-0.3, 0.3), rng.randf() * TAU, rng.randf_range(-0.3, 0.3)), col.darkened(rng.randf_range(0.05, 0.25)))


## (a fallen bridge's wreckage) How far under the deck it lies: in the river
## (whose surface is half a metre down), only its tops showing.
const LEVEL_UNDER := 1.0


## A research post's precast: a weathered concrete's warm mid grey; how
## thick its wall panels are, and how far back in them its glazing stands.
const RESEARCH_WALL := Color(0.53, 0.51, 0.47)
const WALL_T := 0.25
const REVEAL := 0.09


## What a research post carries beyond its walls (in its kit, its front to
## -z, its roof slab's top at 3.4 m). On the roof: a parapet with its coping,
## the deck under a felt membrane lapped every metre and dressed up the
## parapet's inside under a bar, scuppers through the parapet to hoppers and
## downpipes, a hatch, vents, the dish on its ballast frame, and the cables
## from it and the mast in a ladder tray to the hood they go down through.
## On the walls: the generator's cable to a switch and in a conduit up to
## where it goes in; a small dish on a bracket at the back; the years' grime
## under the slab and the rain splashed up their foot. At the door: two
## precast T-walls before it, a hood and a lamp over it, the post's plate
## beside it. The generator stands on its pad, in its canopy on skids.
func _research_dress(rk: BuildingKit, wc: Color, rng: RandomNumberGenerator) -> void:
	# (what the years leave draws from a stream of its own)
	var wear := RandomNumberGenerator.new()
	wear.seed = rng.seed ^ 0x7e5e
	var hx := size.x * 0.5 + 0.15
	var hz := size.z * 0.5 + 0.15
	var roof := 3.4
	var galv := Color(0.42, 0.43, 0.41)
	for face in 4:
		var a := face * PI * 0.5
		var along := size.x + 0.3 if face % 2 == 0 else size.z + 0.3
		var at := Vector3(sin(a) * (hx - 0.08), roof, cos(a) * (hz - 0.08))
		var pk := rk.at_point(at, Vector3(0, a, 0))
		pk.box(Vector3(along, 0.42, 0.16), Vector3(0, 0.21, 0), "precast", wc.darkened(0.04))
		BuildingWalls.coping(pk, along + 0.04, 0.22, 0.42, "precast", wc)
		# (its outer arris worn round by the weather, catching the light)
		pk.plate(Vector3(along + 0.1, 0.03, 0.003), Vector3(0, 0.4950, 0.1450), "precast", wc.lightened(0.2), Vector3(-PI * 0.25, 0, 0))
	# the membrane: mineral felt, its laps a metre apart, turned up the
	# parapet under a bar, and the ponding and patches of a few winters
	var felt := Color(0.32, 0.33, 0.31)
	var ix := size.x - 0.02
	var iz := size.z - 0.02
	var deck := roof + 0.012
	rk.plate(Vector3(ix, 0.012, iz), Vector3(0, roof + 0.006, 0), "felt", felt, Vector3.ZERO, true)
	for i in range(1, int(iz)):
		rk.plate(Vector3(ix, 0.004, 0.06), Vector3(0, deck + 0.002, -iz * 0.5 + i), "felt", felt.darkened(0.12))
	for face in 4:
		var a := face * PI * 0.5
		var along := ix if face % 2 == 0 else iz
		var uk := rk.at_point(Vector3(sin(a) * (ix * 0.5 - 0.005), roof, cos(a) * (iz * 0.5 - 0.005)), Vector3(0, a, 0))
		uk.plate(Vector3(along, 0.26, 0.01), Vector3(0, 0.13, 0), "felt", felt.darkened(0.06))
		uk.plate(Vector3(along, 0.03, 0.01), Vector3(0, 0.25, -0.01), "galvanised", galv.darkened(0.1))
	# (its stains laid just over the laps, so none shows through)
	BuildingRoofs.flat_wear(rk, ix - 0.4, iz - 0.4, deck + 0.004, wear, felt, false, "felt", true)
	# the roof falls to two of its edges: a scupper through the parapet at
	# the end of each, clear of the glass, a hopper under each spout and the
	# downpipe down to a shoe at the foot of the wall
	var iron := Color(0.36, 0.37, 0.36)
	for sc: Array in [[rk.on_face(Vector3(0, 0, size.z * 0.5), Vector3(0, 0, 1)), size.x * 0.5 - 0.35], [rk.on_face(Vector3(-size.x * 0.5, 0, 0), Vector3(-1, 0, 0)), 0.35 - size.z * 0.5]]:
		var sk: BuildingKit = sc[0]
		var sx: float = sc[1]
		sk.block(Vector3(0.2, 0.09, 0.34), Vector3(sx, roof + 0.055, 0.1), "galvanised", galv.darkened(0.15))
		BuildingFittings.hopper(sk, Vector3(sx, roof - 0.03, 0.3), iron)
		BuildingFittings.downpipe(sk, Vector3(sx, roof - 0.23, 0.3), Vector3(sx, 0.12, 0.06), 0.04, iron)
	# the hatch on its curb, the felt dressed up the curb's foot; its lid
	# painted steel, matte with age (galvanised's white rust read as
	# flecks on a lid that size), two ribs across it, its hinges at the back and a handle and
	# hasp at the front
	var hatch := Vector3(0.6, deck, -1.4)
	var lid := Color(0.4, 0.42, 0.4)
	rk.box(Vector3(0.86, 0.3, 0.86), hatch + Vector3(0, 0.15, 0), "precast", wc.darkened(0.1))
	rk.block(Vector3(0.9, 0.12, 0.9), hatch + Vector3(0, 0.06, 0), "felt", felt.darkened(0.06))
	rk.block(Vector3(0.96, 0.05, 0.96), hatch + Vector3(0, 0.325, 0), "plain", lid)
	rk.block(Vector3(0.97, 0.06, 0.97), hatch + Vector3(0, 0.31, 0), "plain", lid.darkened(0.2))
	for rz: float in [-0.18, 0.18]:
		rk.block(Vector3(0.9, 0.025, 0.05), hatch + Vector3(0, 0.36, rz), "plain", lid.lightened(0.05))
	for pin: float in [-0.3, 0.3]:
		rk.cyl(0.018, 0.018, 0.12, hatch + Vector3(pin, 0.33, 0.49), "metal_dark", Color(0.22, 0.22, 0.21), Vector3(0, 0, PI * 0.5), 6, false)
	for leg: float in [-0.11, 0.11]:
		rk.block(Vector3(0.02, 0.06, 0.02), hatch + Vector3(leg, 0.37, -0.42), "metal_dark", Color(0.2, 0.2, 0.2))
	rk.bar(hatch + Vector3(-0.12, 0.4, -0.42), hatch + Vector3(0.12, 0.4, -0.42), 0.022, 0.022, "metal_dark", Color(0.2, 0.2, 0.2), false)
	rk.block(Vector3(0.05, 0.07, 0.012), hatch + Vector3(0, 0.29, -0.49), "metal_dark", Color(0.18, 0.18, 0.17))
	for v: Vector3 in [Vector3(-0.4, 0, 2.3), Vector3(2.4, 0, -0.5)]:
		BuildingFittings.flue(rk, v + Vector3(0, deck, 0), 0.055, 0.45, galv, "galvanised")
	# the cables from the mast's foot and from the dish's frame run in a
	# galvanised ladder tray on its stands to the hood by the hatch, where
	# they go down through the roof
	var hood := Vector3(1.5, deck, -2.2)
	_tray(rk, Vector3(-1.95, deck, -2.2), hood + Vector3(-0.26, 0, 0))
	_tray(rk, Vector3(1.5, deck, 0.6), hood + Vector3(0, 0, 0.26))
	# (the entry: a curb dressed in felt, and over it a hood of painted
	# steel, closed on its two weather sides and open under its eaves on
	# the two the trays come in from, the cables dropping into the dark)
	var entry_v := Color(0.42, 0.44, 0.42)
	rk.box(Vector3(0.44, 0.26, 0.44), hood + Vector3(0, 0.13, 0), "precast", wc.darkened(0.1))
	rk.block(Vector3(0.48, 0.1, 0.48), hood + Vector3(0, 0.05, 0), "felt", felt.darkened(0.06))
	rk.block(Vector3(0.42, 0.02, 0.42), hood + Vector3(0, 0.27, 0), "plain_dark", Color(0.05, 0.05, 0.05))
	rk.plate(Vector3(0.6, 0.024, 0.6), hood + Vector3(0, 0.5, 0), "plain", entry_v, Vector3(0.06, 0, 0), true)
	rk.plate(Vector3(0.6, 0.24, 0.016), hood + Vector3(0, 0.38, -0.29), "plain", entry_v.darkened(0.08), Vector3.ZERO, true)
	rk.plate(Vector3(0.016, 0.24, 0.6), hood + Vector3(0.29, 0.38, 0), "plain", entry_v.darkened(0.08), Vector3.ZERO, true)
	rk.plate(Vector3(0.6, 0.06, 0.016), hood + Vector3(0, 0.47, 0.29), "plain", entry_v.darkened(0.08), Vector3.ZERO, true)
	rk.plate(Vector3(0.016, 0.06, 0.6), hood + Vector3(-0.29, 0.47, 0), "plain", entry_v.darkened(0.08), Vector3.ZERO, true)
	for corner: Vector2 in [Vector2(-0.29, 0.29)]:
		rk.block(Vector3(0.03, 0.24, 0.03), hood + Vector3(corner.x, 0.38, corner.y), "plain", entry_v.darkened(0.08))
	# the generator's cable to its switch on the side wall, and from the
	# switch a conduit along the wall under the window and up beside it to
	# where it goes in
	var gx := size.x * 0.5
	var cz := size.z * 0.5 - 0.4
	var grey := Color(0.3, 0.31, 0.31)
	var run: Array[Vector3] = [Vector3(gx + 0.05, 2.95, cz), Vector3(gx + 0.05, 1.62, cz), Vector3(gx + 0.05, 1.5, cz - 0.12), Vector3(gx + 0.05, 1.5, 1.15)]
	for i in run.size() - 1:
		rk.rod(run[i], run[i + 1], 0.025, "metal_dark", grey, 6, false)
	rk.cyl(0.045, 0.045, 0.05, Vector3(gx + 0.025, 2.95, cz), "metal_dark", grey.darkened(0.2), Vector3(0, 0, PI * 0.5), 8, false)
	rk.box(Vector3(0.14, 0.4, 0.3), Vector3(gx + 0.07, 1.42, 1.0), "plain", Color(0.6, 0.61, 0.58))
	rk.box(Vector3(0.05, 0.12, 0.05), Vector3(gx + 0.16, 1.48, 0.92), "paint", Color(0.62, 0.12, 0.08))
	rk.plate(Vector3(0.004, 0.09, 0.09), Vector3(gx + 0.142, 1.5, 1.07), "paint", Color(0.85, 0.68, 0.1), Vector3(PI * 0.25, 0, 0))
	var feed := PackedVector3Array([Vector3(gx + 0.08, 1.2, 1.0), Vector3(gx + 0.1, 0.3, 1.0), Vector3(gx + 0.22, 0.05, 1.02),
		Vector3(gx + 0.42, 0.13, 0.9), Vector3(gx + 0.56, 0.42, 0.85)])
	rk.part(BuildingKit.tube_mesh(feed, 0.018, 6), "rubber", Transform3D.IDENTITY, Color(0.06, 0.06, 0.06), false)
	# a second, smaller dish on a pole clamped to the parapet at the back
	# corner, looking the same way as the big one (the same satellites)
	var pole := Vector3(-size.x * 0.5 + 0.55, deck, size.z * 0.5 - 0.07)
	BuildingFittings.dish(rk, pole, 0.42, Vector3(0.9, 0.12, 0.0), BuildingFittings.DISH.darkened(0.14), 0.95)
	for cy: float in [0.12, 0.32]:
		rk.bar(pole + Vector3(0, cy, 0), pole + Vector3(0, cy, 0.04), 0.05, 0.03, "galvanised", galv)
		rk.plate(Vector3(0.12, 0.08, 0.012), pole + Vector3(0, cy, 0.046), "galvanised", galv.darkened(0.1))
	# the T-walls before the door (in the face kit's own x the door is 1.5 m
	# along), the hood over it and its lamp, the post's plate beside it
	var front := rk.on_face(Vector3(0, 0, -size.z * 0.5), Vector3(0, 0, -1))
	# the post stands on a concrete apron half a metre wide, and the
	# T-walls (twelve-foot "Alaska" walls, as such doors have) on a slab
	var apron := Color(0.47, 0.45, 0.41)
	for e: float in [-1.0, 1.0]:
		rk.block(Vector3(size.x + 1.0, 0.08, 0.5), Vector3(0, -0.01, e * (size.z * 0.5 + 0.25)), "precast", apron)
		rk.block(Vector3(0.5, 0.08, size.z), Vector3(e * (size.x * 0.5 + 0.25), -0.01, 0), "precast", apron)
	front.block(Vector3(2.9, 0.08, 1.75), Vector3(1.5, -0.01, 0.5 + 0.875), "precast", apron.darkened(0.04))
	for i in 2:
		var tx := 1.5 + (i - 0.5) * 1.27
		BuildingDepot.t_wall(front.at_point(Vector3(tx, 0.03, 1.4 + 0.035 * i), Vector3(0, 0.02 - 0.035 * i, 0)), 1.25, 3.66, Color(0.44, 0.43, 0.4).darkened(0.05 * i), wear)
	front.plate(Vector3(1.5, 0.035, 0.5), Vector3(1.5, 2.42, 0.25), "galvanised", galv, Vector3(0.1, 0, 0), true)
	for bx: float in [0.8, 2.2]:
		front.bar(Vector3(bx, 2.15, 0.01), Vector3(bx, 2.4, 0.46), 0.03, 0.03, "galvanised", galv.darkened(0.1), false)
	front.block(Vector3(0.22, 0.15, 0.1), Vector3(2.5, 2.3, 0.05), "paint", Color(0.24, 0.25, 0.24))
	front.plate(Vector3(0.17, 0.1, 0.01), Vector3(2.5, 2.3, 0.1), "window_lit", Color(0.72, 0.72, 0.68))
	# (the plate: a red band over white, stencilled)
	front.plate(Vector3(0.7, 0.36, 0.02), Vector3(-0.15, 1.35, 0.03), "paint", Color(0.86, 0.86, 0.82))
	front.plate(Vector3(0.66, 0.13, 0.004), Vector3(-0.15, 1.44, 0.042), "paint", Color(0.62, 0.1, 0.08))
	BuildingFittings.stencil(front.at_point(Vector3(-0.15, 1.44, 0.04)), "RESTRICTED", 0.07, Color(0.9, 0.9, 0.86))
	BuildingFittings.stencil(front.at_point(Vector3(-0.15, 1.29, 0.034)), "NO ENTRY", 0.075, Color(0.1, 0.1, 0.09))
	# the building's number stencilled big on its front and back, as the
	# engineers who put it up mark them
	var number := rng.randi_range(101, 989)
	var back := rk.on_face(Vector3(0, 0, size.z * 0.5), Vector3(0, 0, 1))
	for sk: BuildingKit in [front.at_point(Vector3(-1.6, 2.82, 0.0)), back.at_point(Vector3(1.3, 2.82, 0.0))]:
		BuildingFittings.stencil(sk, "R-%d" % number, 0.3, Color(0.1, 0.1, 0.09), wc)
	# lightning protection: an air terminal at each corner of the parapet,
	# copper tape along the coping between them, and the down conductor
	# down the front corner to its test clamp and the earth pit at its foot
	var copper := Color(0.24, 0.2, 0.16)
	var cx := hx - 0.08
	var cz2 := hz - 0.08
	var crest := roof + 0.5
	for e: float in [-1.0, 1.0]:
		rk.plate(Vector3(cx * 2.0, 0.006, 0.03), Vector3(0, crest + 0.004, e * cz2), "metal_dark", copper)
		rk.plate(Vector3(0.03, 0.006, cz2 * 2.0), Vector3(e * cx, crest + 0.004, 0), "metal_dark", copper)
		for e2: float in [-1.0, 1.0]:
			rk.rod(Vector3(e * cx, crest, e2 * cz2), Vector3(e * cx, crest + 0.55, e2 * cz2), 0.008, "metal_dark", copper, 4, false)
	var down := -(size.x * 0.5 - 0.12)
	front.plate(Vector3(0.025, crest - 3.2, 0.004), Vector3(down, (crest + 3.2) * 0.5, 0.152), "metal_dark", copper)
	front.plate(Vector3(0.025, 0.004, 0.15), Vector3(down, 3.198, 0.077), "metal_dark", copper)
	front.plate(Vector3(0.025, 3.2 - 0.3, 0.004), Vector3(down, (3.2 + 0.3) * 0.5, 0.003), "metal_dark", copper)
	front.block(Vector3(0.08, 0.12, 0.04), Vector3(down, 0.56, 0.02), "metal_dark", copper.darkened(0.25))
	front.plate(Vector3(0.025, 0.3, 0.004), Vector3(down, 0.15, 0.053), "metal_dark", copper)
	front.block(Vector3(0.3, 0.05, 0.3), Vector3(down, 0.02, 0.22), "precast", wc.darkened(0.12))
	# the grime on the walls under the slab, where its overhang keeps the
	# rain off (laid only in the band it darkens, never across the glass or
	# the door; the splash at their foot is lost in the grass)
	var body_v := Mats.tint_for("precast", RESEARCH_WALL)
	for face in 4:
		var out: Vector3 = [Vector3(0, 0, -1), Vector3(0, 0, 1), Vector3(-1, 0, 0), Vector3(1, 0, 0)][face]
		var flen := size.x if face < 2 else size.z
		var gaps: Array = [Rect2(-flen * 0.4, 1.75, flen * 0.4 + 0.7, 0.7)] if face == 0 else [Rect2(-flen * 0.4, 1.75, flen * 0.8, 0.7)]
		if face == 0:
			gaps.append(Rect2(0.8, 0.0, 1.4, 2.25))
		var rects: Array = []
		for band: Vector2 in [Vector2(2.45, 3.2)]:
			for r: Vector2 in BuildingWalls.runs(-flen * 0.5, flen * 0.5, band.x + 0.001, band.y - 0.001, gaps):
				rects.append(Rect2(r.x, band.x, r.y - r.x, band.y - band.x))
		BuildingWeathering.grime(rk.on_face(out * Vector3(size.x * 0.5, 0, size.z * 0.5), out), flen, 3.2, rects, "precast", func(_p: Vector2) -> Color: return body_v, 1.0, wear, false, 0.3)
	# the generator on its pad, in its canopy on skids: doors down its sides,
	# louvres for the air in, the radiator's grille at the
	# end, its lifting rails on top, its exhaust with the soot round it
	var gen := rk.at_point(Vector3(gx + 1.0, 0, 1.5), Vector3(0, PI * 0.5, 0))
	var olive := Color(0.32, 0.36, 0.26)
	gen.box(Vector3(2.1, 0.1, 1.3), Vector3(0, 0.05, 0), "precast", wc.darkened(0.1))
	for sz: float in [-0.38, 0.38]:
		gen.block(Vector3(1.7, 0.1, 0.1), Vector3(0, 0.15, sz), "steel", Color(0.25, 0.26, 0.27))
	gen.box(Vector3(1.6, 0.9, 0.9), Vector3(0, 0.65, 0), "paint", olive)
	# its roof a sheet folded down over the body: the top, its edges rolled
	# round (a rod along each), a drip lip turned down below them; the
	# body's panels folded at the corners and swaged across the ends
	gen.box(Vector3(1.62, 0.04, 0.92), Vector3(0, 1.125, 0), "paint", olive.darkened(0.1))
	for e: float in [-1.0, 1.0]:
		gen.rod(Vector3(-0.81, 1.12, e * 0.46), Vector3(0.81, 1.12, e * 0.46), 0.022, "paint", olive.darkened(0.1), 6)
		gen.rod(Vector3(e * 0.81, 1.12, -0.46), Vector3(e * 0.81, 1.12, 0.46), 0.022, "paint", olive.darkened(0.1), 6)
		gen.plate(Vector3(1.66, 0.05, 0.006), Vector3(0, 1.085, e * 0.481), "paint", olive.darkened(0.16))
		gen.plate(Vector3(0.006, 0.05, 0.966), Vector3(e * 0.831, 1.085, 0), "paint", olive.darkened(0.16))
		for ez: float in [-1.0, 1.0]:
			gen.rod(Vector3(e * 0.8, 0.22, ez * 0.45), Vector3(e * 0.8, 1.08, ez * 0.45), 0.018, "paint", olive.darkened(0.04), 6, false)
		for fy: float in [0.45, 0.85]:
			gen.plate(Vector3(0.008, 0.016, 0.8), Vector3(e * 0.803, fy, 0), "paint", olive.lightened(0.08))
			gen.plate(Vector3(0.008, 0.012, 0.8), Vector3(e * 0.803, fy - 0.014, 0), "paint", olive.darkened(0.25))
	for sz: float in [-1.0, 1.0]:
		# (each louvre stands on the door, its dark throat behind the slats:
		# set into the canopy, the box's own face would show between them)
		BuildingOpenings.louvre(gen.at_point(Vector3(0.4, 0, sz * 0.486), Vector3(0, 0.0 if sz > 0.0 else PI, 0)), Vector3(0, 0.62, 0), Vector2(0.48, 0.46), olive.darkened(0.25), "paint")
		# its two doors a side: the seams round them, a handle and lock
		# by each one's meeting edge
		for dx: float in [-0.72, 0.0, 0.72]:
			gen.plate(Vector3(0.012, 0.8, 0.006), Vector3(dx, 0.65, sz * 0.452), "plain_dark", Color(0.06, 0.07, 0.05))
		for dy: float in [0.25, 1.05]:
			gen.plate(Vector3(1.452, 0.012, 0.006), Vector3(0, dy, sz * 0.452), "plain_dark", Color(0.06, 0.07, 0.05))
		for grip: float in [-0.1, 0.1]:
			gen.block(Vector3(0.03, 0.15, 0.03), Vector3(grip, 0.7, sz * 0.47), "metal_dark", Color(0.13, 0.13, 0.12))
			gen.plate(Vector3(0.05, 0.05, 0.006), Vector3(grip, 0.55, sz * 0.454), "galvanised", Color(0.45, 0.46, 0.44))
	BuildingOpenings.louvre(gen.at_point(Vector3(-0.836, 0, 0), Vector3(0, -PI * 0.5, 0)), Vector3(0, 0.65, 0), Vector2(0.7, 0.6), Color(0.12, 0.12, 0.11), "metal_dark")
	for sz: float in [-0.25, 0.25]:
		gen.plate(Vector3(1.2, 0.05, 0.05), Vector3(0, 1.17, sz), "paint", olive.darkened(0.15), Vector3.ZERO, true)
	# the exhaust: a short stack clamped to its outlet, a flap of a rain cap
	# hinged on its mouth and propped open by the gas (a mushroom cowl is a
	# building's flue, not an engine's)
	var stack := Color(0.16, 0.15, 0.14)
	gen.cyl(0.055, 0.055, 0.04, Vector3(0.5, 1.165, 0.0), "metal_dark", stack.lightened(0.1), Vector3.ZERO, 10, false)
	gen.cyl(0.04, 0.04, 0.3, Vector3(0.5, 1.295, 0.0), "metal_dark", stack, Vector3.ZERO, 10)
	gen.cyl(0.05, 0.05, 0.006, Vector3(0.504, 1.469, 0.0), "metal_dark", stack.darkened(0.3), Vector3(0, 0, 0.5), 10, false)
	gen.cyl(0.006, 0.006, 0.05, Vector3(0.46, 1.448, 0.0), "metal_dark", stack, Vector3(PI * 0.5, 0, 0), 6, false)
	# what makes a field set of it: lifting eyes on the roof, the fuel cap,
	# its data plate by the controls, its rating stencilled on a door
	gen.part(BuildingKit.shape("gen_eyes", func() -> Array:
		var out: Array = []
		for ex: float in [-0.35, 0.15]:
			out.append(BuildingKit.piece(Vector3(0.016, 0.07, 0.016), Vector3(ex - 0.03, 1.18, 0)))
			out.append(BuildingKit.piece(Vector3(0.016, 0.07, 0.016), Vector3(ex + 0.03, 1.18, 0)))
			out.append(BuildingKit.piece(Vector3(0.076, 0.016, 0.016), Vector3(ex, 1.215, 0)))
		return out), "steel", Transform3D.IDENTITY, Color(0.3, 0.3, 0.28))
	gen.cyl(0.04, 0.04, 0.035, Vector3(-0.6, 1.162, 0.3), "metal_dark", Color(0.12, 0.12, 0.11), Vector3.ZERO, 8, false)
	gen.plate(Vector3(0.14, 0.09, 0.004), Vector3(-0.5, 0.96, 0.454), "galvanised", Color(0.62, 0.62, 0.58))
	BuildingFittings.stencil(gen.at_point(Vector3(-0.36, 0.86, 0.452)), "10 KW", 0.07, Color(0.78, 0.76, 0.66))
	var top := gen.at_point(Vector3(0, 1.146, 0), Vector3(-PI * 0.5, 0, 0))
	# (its soot over the canopy's roof: black round the stack, and blown off
	# downwind across it in a plume that thins as it spreads, on paint the
	# sun has faded and the dust dulled, as a roof's paint goes first: dark
	# soot on the dark olive of the sides wouldn't show)
	var dull := Mats.tint_for("plain", olive.lightened(0.26))
	var soot := func(u: float, v: float) -> float:
		var d := Vector2(-0.82 + u * 1.64 - 0.5, -0.47 + v * 0.94)
		var drift := clampf(-d.x / 1.2, 0.0, 1.0)
		var plume := exp(-d.y * d.y / (0.012 + 0.05 * drift)) * (1.0 - drift) if d.x < 0.0 else 0.0
		return minf(1.0, maxf(exp(-d.length_squared() / 0.07), plume) * 1.15)
	BuildingWeathering.stain(top, Rect2(-0.82, -0.47, 1.64, 0.94), "plain", func(_p: Vector2) -> Color: return dull, Color(0.04, 0.04, 0.035), soot, 12, 8, 15, 0.003)


## A ladder cable tray along the roof from `a` to `b` (on the deck, level):
## galvanised side rails with rungs between, the black cables laid in it,
## on stands of strut every metre or so whose feet sit on pads, not through
## the membrane.
func _tray(k: BuildingKit, a: Vector3, b: Vector3) -> void:
	var ln := a.distance_to(b)
	var galv := Color(0.56, 0.57, 0.55)
	var lift := 0.16
	var tk := k.at_point((a + b) * 0.5 + Vector3(0, lift, 0), Vector3(0, atan2(b.x - a.x, b.z - a.z), 0))
	var key := "tray|%.2f" % snappedf(ln, 0.05)
	tk.part(BuildingKit.shape(key, func() -> Array:
		var l := snappedf(ln, 0.05)
		var out: Array = []
		for s: float in [-1.0, 1.0]:
			out.append(BuildingKit.piece(Vector3(0.004, 0.06, l), Vector3(s * 0.1, 0.03, 0)))
			out.append(BuildingKit.piece(Vector3(0.02, 0.004, l), Vector3(s * 0.09, 0.002, 0)))
		for i in int(l / 0.45):
			out.append(BuildingKit.piece(Vector3(0.2, 0.018, 0.045), Vector3(0, 0.009, -l * 0.5 + 0.225 + i * 0.45)))
		return out), "galvanised", Transform3D.IDENTITY, galv)
	# (the cables bunched along one side, the rungs showing past them)
	tk.block(Vector3(0.07, 0.03, ln - 0.04), Vector3(-0.05, 0.033, 0), "rubber", Color(0.07, 0.07, 0.07))
	var n := maxi(1, roundi(ln / 1.1))
	for i in n + 1:
		var z := lerpf(-ln * 0.5 + 0.1, ln * 0.5 - 0.1, float(i) / n)
		tk.block(Vector3(0.26, 0.04, 0.04), Vector3(0, -0.02, z), "galvanised", galv.darkened(0.12))
		tk.block(Vector3(0.04, lift - 0.06, 0.04), Vector3(0, -0.04 - (lift - 0.06) * 0.5, z), "galvanised", galv.darkened(0.12))
		tk.block(Vector3(0.18, 0.04, 0.18), Vector3(0, -lift + 0.02, z), "rubber", Color(0.09, 0.09, 0.09))


func _lamp(p: Vector3) -> void:
	BuildingFittings.lamp(BuildingKit.nodes(model), p, Vector3(-signf(p.x), 0, 0), 4.6)


## Where the doors hang in a doorway wall (local z: just inside its outer face).
const DOOR_Z := 0.08


## The doors flung open - kicked in, blown in, or pushed open by a man who
## isn't expecting trouble. They stop hiding the room and stopping rounds.
func open_door(by: Entity, kicked: bool) -> void:
	if world and world.structure_view:
		world.structure_view.unbatch(self)
	if not door_shut:
		return
	door_shut = false
	_door_kicked = kicked
	net_dirty = true
	for i in range(parts.size() - 1, -1, -1):
		if parts[i].get("door", false):
			parts.remove_at(i)
	_probes_changed()  # (the doorway lets the sky in)
	if body:
		var dn := body.get_node_or_null("Door")
		if dn:
			body.remove_child(dn)
			dn.queue_free()
	_swing_leaves(kicked)
	if srv:
		world.remove_door(self)
		world.fx_event([Fx.SOUND, "door_kick" if kicked else "door", position + Vector3(0, 1.0, 0)])
		world.stat("door_kicked" if kicked else "door_opened")
		if kicked and by is Soldier:
			# a door kicked in is loud: whoever's in there hears where they're coming from
			for s in world.soldiers_near(position, 16.0):
				if s.team != by.team and s.team >= 0 and s.squad and s.life == Soldier.Life.ALIVE:
					s.squad.report_pos(by.position)


## Is he walking into the shut doors? (He's within a stride of them, on his
## way through.)
func door_blocks(p: Vector3, dir: Vector3) -> bool:
	var ib := Basis(Vector3.UP, -yaw)
	var lp: Vector3 = ib * (p - position)
	var ld: Vector3 = ib * dir
	var z := lp.z - DOOR_Z
	return absf(lp.x) < 1.05 and absf(z) < 0.9 and absf(ld.z) > 0.3 and z * ld.z < 0.0


func _swing_leaves(kicked: bool) -> void:
	for lf in _door_leaves:
		var pv: Node3D = lf[0]
		if not is_instance_valid(pv):
			continue
		var a: float = lf[1]
		var tw := pv.create_tween()
		if kicked:
			# slammed back against the wall, and a little bounce off it
			var to := signf(a) * minf(absf(a) * 1.15, 1.6)
			tw.tween_property(pv, "rotation:y", to, 0.17).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
			tw.tween_property(pv, "rotation:y", to * 0.86, 0.25).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
		else:
			tw.tween_property(pv, "rotation:y", a * 0.8, 0.9).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)


## A building's model on its own, without a world (the field manual's preview).
## `id` stands in for the entity id its look is seeded from.
static func preview_model(kind: String, side: int, v := 0, sz := Vector3.ZERO, shut := false, id := 0, dark_v := false, shop_v := false, corner_ends := 0, at := Transform3D.IDENTITY) -> Node3D:
	if kind == "field_bridge":
		# (what it is once it's across: a side's own kind of bridge, 24 m)
		var fv := BridgeModels.BAILEY if side == 0 else BridgeModels.PONTOON
		return preview_model("bridge", side, fv, Vector3(BridgeModels.HALF_WIDTH[fv] * 2.0, 1.0, 24.0))
	var st := Structure.new()
	# (where the caller will stand it: what's laid in the world's frame, a
	# ruin's brick bond, lines up with the wall's photograph as it will there)
	st.transform = at
	st.eid = id
	st.dark = dark_v
	st.shop = shop_v
	st.ends = corner_ends
	st.skind = kind
	st.team = side
	st.variant = v
	st.built = true
	st.door_shut = shut
	if sz != Vector3.ZERO:
		st.size = sz
	elif Defs.BUILDINGS.has(kind):
		var s: Vector2 = Defs.BUILDINGS[kind].size
		st.size = Vector3(s.x, 3.0, s.y)
	st._define_parts()
	st._build_model()
	st._update_visual()
	var m := st.model
	st.remove_child(m)
	st.free()
	return m


## A structure's parts (cover, collision, pathing) on their own, without a
## world or a model (for the tests).
static func preview_parts(kind: String, sz: Vector3, v := 0) -> Array:
	var st := Structure.new()
	st.skind = kind
	st.variant = v
	st.size = sz
	st._define_parts()
	var out: Array = st.parts.duplicate(true)
	st.free()
	return out


## A tree. Its id decides the look, so every peer builds the same one and
## the tree that falls when it is felled is the one that stood: broadleaf
## (a third are conifers); variant 1 is an orchard tree, 2 an alpine conifer,
## 4 a street tree (always a broadleaf: a town plants limes and planes). With 16 set the
## fire has been through it: the same tree as a bare black snag. Every part
## of it is merged, so the parts go straight into the merged meshes (a
## battlefield has over a thousand trees, of twenty-odd parts each); `root`
## starts out empty.
##
## A tree is one of TREE_SHAPES shapes of its kind, its id choosing which and
## turning and sizing it, and it draws with that shape's meshes. Building every
## tree from its scanned parts (tens of thousands of leaf-card corners) took
## some 15 ms a tree: half a minute of a host's loading, a slow frame for each
## tree a client streamed in, and a read-back of each from the graphics card
## when the trees were merged into blocks. A wood of shared shapes, turned and
## sized, is how a game's forest is usually planted.
static func tree_model(root: Node3D, id: int, v: int) -> void:
	var snag := (v & 16) != 0
	var kind := v & 15
	var conifer := kind == 2 or (kind == 0 and (id * 2654435761) % 100 < 34)
	var shape := posmod(hash(id * 92821 + 5), TREE_SHAPES)
	var template := _tree_shape(kind, conifer, snag, shape)
	# its own turn about the trunk, up to a sixth bigger or smaller, and its
	# crown a little wider one way than the other (so the same shape twice in
	# a row doesn't show)
	var turn := float(posmod(hash(id * 31 + 7), 3600)) / 3600.0 * TAU
	var font_size := 0.84 + 0.32 * float(posmod(hash(id * 17 + 3), 1000)) / 1000.0
	var wide := 0.9 + 0.2 * float(posmod(hash(id * 13 + 11), 1000)) / 1000.0
	var pose := Transform3D(Basis(Vector3.UP, turn) * Basis.from_scale(Vector3(font_size * wide, font_size, font_size / wide)), Vector3.ZERO)
	for part: Node3D in template.get_children():
		var copy := _copy_part(part)
		for meta in part.get_meta_list():
			copy.set_meta(meta, part.get_meta(meta))
		copy.transform = pose * part.transform
		root.add_child(copy)


## A copy of one of a tree shape's merged meshes. Not Node.duplicate: that
## reads every one of the shader's per-object values back from the renderer,
## and with the renderer on its own thread each read waits for it (a stall for
## every tree streamed into view). A shape's meshes come from Bake.commit and
## carry nothing but these, and per-object values only through Mats.set_inst.
static func _copy_part(part: Node3D) -> Node3D:
	var mi := part as MeshInstance3D
	if mi == null or mi.get_script() != null or mi.get_child_count() > 0:
		return part.duplicate() as Node3D
	var copy := MeshInstance3D.new()
	copy.name = mi.name
	copy.mesh = mi.mesh
	copy.skin = mi.skin
	copy.material_override = mi.material_override
	copy.material_overlay = mi.material_overlay
	for i in mi.get_surface_override_material_count():
		copy.set_surface_override_material(i, mi.get_surface_override_material(i))
	copy.cast_shadow = mi.cast_shadow
	copy.layers = mi.layers
	copy.gi_mode = mi.gi_mode
	copy.visible = mi.visible
	copy.lod_bias = mi.lod_bias
	copy.extra_cull_margin = mi.extra_cull_margin
	copy.custom_aabb = mi.custom_aabb
	copy.visibility_range_begin = mi.visibility_range_begin
	copy.visibility_range_begin_margin = mi.visibility_range_begin_margin
	copy.visibility_range_end = mi.visibility_range_end
	copy.visibility_range_end_margin = mi.visibility_range_end_margin
	copy.visibility_range_fade_mode = mi.visibility_range_fade_mode
	copy.transparency = mi.transparency
	copy.ignore_occlusion_culling = mi.ignore_occlusion_culling
	var own: Dictionary = mi.get_meta(&"inst_own", {})
	for param: StringName in own:
		copy.set_instance_shader_parameter(param, own[param])
	return copy


const TREE_SHAPES := 24
static var _tree_shapes := {}  # kind/conifer/snag/shape -> the shape's parts, out of the tree


## One of the shapes the trees of a kind come in, made the first time it's
## wanted: every tree of that shape is a copy of it, turned and sized.
static func _tree_shape(kind: int, conifer: bool, snag: bool, shape: int) -> Node3D:
	var key := "%d/%s/%s/%d" % [kind, conifer, snag, shape]
	var template: Node3D = _tree_shapes.get(key)
	if template == null:
		template = Node3D.new()
		_snag = snag
		var rng := RandomNumberGenerator.new()
		rng.seed = (shape + 1) * 7919 + kind + (100 if conifer else 0)
		var bake := Mats.Bake.new()
		if conifer:
			_conifer(bake, rng)
		else:
			_broadleaf(bake, rng, kind == 1)
		_snag = false
		bake.commit(template)
		_tree_shapes[key] = template
	return template


## The kinds of living tree a map plants (tree_model: a kind, and whether it
## came out a conifer), each in TREE_SHAPES shapes.
const TREE_KINDS: Array[Array] = [[0, false], [0, true], [1, false], [2, true]]
static var _trees_warmed := 0


## The trees' shapes made ahead, for up to `budget_us` a call (and at least
## one), while the menu is up: a battle's opening view has a few hundred trees
## in some eighty of the shapes, each a couple of milliseconds to make the
## first time, a sixth of a second of every loading screen. They're kept from
## one battle to the next. True once they're all made.
static func warm_tree_shapes(budget_us: int) -> bool:
	var started := Time.get_ticks_usec()
	var kept := Mats.keep_flat
	Mats.keep_flat = true  # (as a view's trees are built: their triangles kept for the blocks they're merged into)
	while _trees_warmed < TREE_KINDS.size() * TREE_SHAPES:
		var kind: Array = TREE_KINDS[_trees_warmed / TREE_SHAPES]
		_tree_shape(kind[0], kind[1], false, _trees_warmed % TREE_SHAPES)
		_trees_warmed += 1
		if Time.get_ticks_usec() - started >= budget_us:
			break
	Mats.keep_flat = kept
	return _trees_warmed >= TREE_KINDS.size() * TREE_SHAPES


## The shapes let go (they were never in the tree): the tests, and the game's end.
static func clear_tree_shapes() -> void:
	_trees_warmed = 0
	for template: Node3D in _tree_shapes.values():
		template.free()
	_tree_shapes.clear()


static var _snag := false  # building a burnt tree: charred limbs, no leaves
const C_CHAR := Color(0.07, 0.06, 0.05)


## The scanned trees' meshes, held for the battle. Loaded where each tree
## was built, one that no tree held any more was freed, and the next tree to
## load it had it read back from the graphics card again to merge it (a
## mesh's flattened triangles stay with it: Mats._flat).
static var _scans := {}


static func _scan(path: String) -> Mesh:
	var mesh: Mesh = _scans.get(path)
	if mesh == null:
		mesh = load(path)
		_scans[path] = mesh
		# its lighter versions go with it into the blocks it's merged into
		# (Mats.LOD_LADDER); a crown's leaf cards are thinned card by card there
		# instead, as the import's simplified leaves are torn cards
		if not path.ends_with("leaves.res"):
			Mats.carry_lods(mesh, _bark_chains(mesh, path, -1), BARK_LOD_BIAS)
	return mesh


## A tree's bark is mostly inside its crown: its lighter versions may show
## well before they would on a bare trunk (Mats.carry_lods' bias), and its
## boughs, all of them inside the crown, go altogether once even the lightest
## would be under a pixel.
const BARK_LOD_BIAS := 0.2


static func _bark_chains(mesh: Mesh, path: String, after: int) -> Dictionary:
	var chains := {}
	for si in mesh.get_surface_count():
		var chain := Mats.engine_lods(mesh, si, after)
		if path.ends_with("branches.res") and not chain.is_empty():
			chain.append([float(chain[-1][0]) * 2.0, PackedInt32Array()])
		chains[si] = chain
	return chains


## A scanned part at one of the lighter levels of detail its import baked.
## Merged into blocks, a tree is drawn whole at every distance (no engine LOD
## picks for it), so the parts the leaves hide (a fir's trunk and boughs, a
## field tree's trunk) are planted at their first reduced level: half the
## corners, the same outline under the crown.
static func _scan_lod(path: String, lod: int) -> Mesh:
	var key := "%s#%d" % [path, lod]
	var mesh: Mesh = _scans.get(key)
	if mesh != null:
		return mesh
	var full := _scan(path)
	var reduced := ArrayMesh.new()
	for si in full.get_surface_count():
		var arrays := full.surface_get_arrays(si)
		var surface: Dictionary = RenderingServer.mesh_get_surface(full.get_rid(), si)
		var lods: Array = surface.get("lods", [])
		var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX] if arrays[Mesh.ARRAY_INDEX] != null else PackedInt32Array()
		if lod < lods.size() and not indices.is_empty():
			var data: PackedByteArray = lods[lod]["index_data"]
			var wide: bool = (surface["index_data"] as PackedByteArray).size() >= indices.size() * 4
			var picked := PackedInt32Array()
			picked.resize(data.size() / (4 if wide else 2))
			for i in picked.size():
				picked[i] = data.decode_u32(i * 4) if wide else data.decode_u16(i * 2)
			arrays[Mesh.ARRAY_INDEX] = picked
		reduced.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	# (the lighter versions after this one: the same vertices)
	Mats.carry_lods(reduced, _bark_chains(full, path, lod), BARK_LOD_BIAS)
	_scans[key] = reduced
	return reduced


## The greens a field tree's leaves come in (the photographed leaf, tinted):
## the yellow green of a young or sunlit crown, a deep summer green, an
## olive, a blue-grey green, and one already turning. A row of trees in a real
## field is never one colour.
const LEAF_PALETTE: Array[Color] = [Color(0.18, 0.26, 0.12), Color(0.22, 0.29, 0.1), Color(0.14, 0.22, 0.11),
	Color(0.2, 0.24, 0.11), Color(0.15, 0.23, 0.15), Color(0.25, 0.26, 0.1), Color(0.17, 0.28, 0.1)]


## Scanned branches break up the repeated forks in mature woodland trees.
## Orchard trees keep their compact, deliberately pruned crowns.
static func _broadleaf(bake: Mats.Bake, rng: RandomNumberGenerator, small: bool) -> void:
	if not small:
		# One scanned tree grown into many: no two trees in a field grow alike.
		# Some shoot up tall and narrow where they were crowded as saplings,
		# some spread low and broad in the open, most lean a little towards the
		# light, and a third forked at the foot into two stems (a coppiced or
		# storm-split tree), each crown of its own.
		var factor := rng.randf_range(1.35, 2.15)
		var habit := rng.randf()
		var tall := 1.0
		var broad := 1.0
		if habit < 0.3:
			tall = rng.randf_range(1.1, 1.25)
			broad = rng.randf_range(0.78, 0.9)
		elif habit < 0.6:
			tall = rng.randf_range(0.78, 0.9)
			broad = rng.randf_range(1.12, 1.3)
		var yaw_v := rng.randf() * TAU
		var lean := rng.randf_range(0.0, 0.09)
		var leaf2 := Res.vary(LEAF_PALETTE[rng.randi() % LEAF_PALETTE.size()], 0.04, rng)
		var color := C_CHAR if _snag else Res.vary(Color(0.3, 0.24, 0.18), 0.08, rng)
		var stems: Array[Transform3D] = []
		var lean_axis := Vector3(cos(yaw_v), 0, sin(yaw_v))
		stems.append(Transform3D(Basis(lean_axis, lean) * Basis(Vector3.UP, yaw_v).scaled(Vector3(factor * broad * rng.randf_range(0.88, 1.12), factor * tall, factor * broad)), Vector3.ZERO))
		if rng.randf() < 0.28:
			# the second stem, smaller, leaning away from the first
			var side := yaw_v + rng.randf_range(2.4, 3.9)
			var away := Vector3(cos(side), 0, sin(side))
			var s2 := factor * rng.randf_range(0.62, 0.8)
			var axis := away.cross(Vector3.UP)
			stems.append(Transform3D(Basis(axis, -rng.randf_range(0.1, 0.2)) * Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(s2 * broad, s2 * tall, s2 * broad)),
				away * rng.randf_range(0.35, 0.6)))
		for i in stems.size():
			var pose := stems[i]
			_bark_part(bake, _scan_lod("res://assets/foliage/woodland/tree_small_02-0-trunk.res", 0), pose, color)
			# (the second stem's limbs, half hidden in the first one's crown, at
			# their lighter level of detail)
			var limbs2 := "res://assets/foliage/woodland/tree_small_02-0-branches.res"
			_bark_part(bake, _scan(limbs2) if i == 0 else _scan_lod(limbs2, 0), pose, color)
			if not _snag:
				bake.part(_scan("res://assets/foliage/woodland/tree_small_02-0-leaves.res"), Mats.leaf_cards(false), pose, Res.vary(leaf2, 0.02, rng))
		return
	var k := 0.62 if small else 1.0
	var bark := Res.vary(Color(0.3, 0.24, 0.18), 0.08, rng)
	if _snag:
		bark = C_CHAR
	var leaf: Color = [Color(0.17, 0.27, 0.11), Color(0.2, 0.29, 0.12), Color(0.15, 0.24, 0.12), Color(0.23, 0.29, 0.11)][rng.randi() % 4]
	leaf = Res.vary(leaf, 0.06, rng)
	var fork := rng.randf_range(1.9, 2.7) * k
	var crown := rng.randf_range(4.6, 5.6) * k  # where the limbs end
	var spread := rng.randf_range(1.3, 2.0) * k
	var top := Vector3(rng.randf_range(-0.25, 0.25) * k, fork, rng.randf_range(-0.25, 0.25) * k)
	_bark(bake, Vector3.ZERO, top, 0.3 * k, 0.2 * k, bark)
	_bark_part(bake, Res.cyl(0.26 * k, 0.46 * k, 0.45 * k, 8), Mats.place(Vector3(0, 0.22 * k, 0)), bark)
	var limbs := rng.randi_range(3, 4)
	var a0 := rng.randf() * TAU
	for i in limbs:
		var a := a0 + TAU * i / limbs + rng.randf_range(-0.35, 0.35)
		var out := Vector3(cos(a), 0, sin(a))
		var end := top + out * spread * rng.randf_range(0.7, 1.1)
		end.y = crown + rng.randf_range(-0.6, 0.5) * k
		var mid := top.lerp(end, 0.45) + out * 0.25 * k
		_bark(bake, top, mid, 0.17 * k, 0.12 * k, bark)
		_bark(bake, mid, end, 0.12 * k, 0.05 * k, bark)
		_bark(bake, end, end + (out + Vector3(0, 0.5, 0)).normalized() * 1.2 * k, 0.05 * k, 0.015, bark)
		for j in rng.randi_range(3, 4):
			var off := Vector3(rng.randf_range(-1.0, 1.0), rng.randf_range(-0.45, 0.75), rng.randf_range(-1.0, 1.0)) * k
			var lc := Res.vary(leaf, 0.05, rng)
			if off.y > 0.3 * k:
				lc = lc.lightened(0.04)
			elif off.y < 0.0:
				lc = lc.darkened(0.14)
			_leaves(bake, end + off, rng.randf_range(0.95, 1.35) * k, rng.randf_range(0.72, 0.88), lc)
	# the heart of the crown and its top
	_leaves(bake, Vector3(top.x, crown - 0.2 * k, top.z), 1.5 * k, 0.8, leaf.darkened(0.18))
	_leaves(bake, Vector3(top.x, crown + 0.9 * k, top.z), 1.35 * k, 0.8, leaf.lightened(0.05))


## Mature firs keep the scanned gaps and bare lower branches of two real trees.
static func _conifer(bake: Mats.Bake, rng: RandomNumberGenerator) -> void:
	var variant_v := rng.randi_range(0, 1)
	var height := rng.randf_range(9.0, 13.5)
	var factor := height / (14.06 if variant_v == 0 else 14.52)
	var pose := Mats.place(Vector3.ZERO, Vector3(0, rng.randf() * TAU, 0), Vector3(factor, factor, factor))
	var path := "res://assets/foliage/woodland/fir_tree_01-%d-" % variant_v
	_bark_part(bake, _scan_lod(path + "trunk.res", 0), pose, C_CHAR if _snag else Color(0.32, 0.26, 0.19))
	if not _snag:
		bake.part(_scan(path + "leaves.res"), Mats.leaf_cards(true), pose, Res.vary(Color(0.13, 0.21, 0.14), 0.08, rng))


static func _bark(bake: Mats.Bake, a: Vector3, b: Vector3, r0: float, r1: float, col: Color) -> void:
	if _snag:
		col = C_CHAR
	var y := b - a
	var L := y.length()
	y /= L
	var x := y.cross(Vector3.FORWARD if absf(y.dot(Vector3.FORWARD)) < 0.9 else Vector3.RIGHT).normalized()
	var z := x.cross(y)
	_bark_part(bake, Res.cyl(r1, r0, 1.0, 7), Transform3D(Basis(x, y * L, z), (a + b) * 0.5), col)


## A piece of trunk or limb, in bark tinted towards `col` (Mats.apply's tint).
static func _bark_part(bake: Mats.Bake, mesh: Mesh, xf: Transform3D, col: Color) -> void:
	var tint := Mats.tint_for("bark", col)
	bake.part(mesh, Mats.get_mat("bark"), xf, tint if tint != Color(1, 1, 1) else (null as Variant))


static func _leaves(bake: Mats.Bake, p: Vector3, r: float, squash: float, col: Color) -> void:
	if _snag:
		return
	bake.part(Res.foliage_cards(false), Mats.leaf_cards(false), Mats.place(p, Vector3.ZERO, Vector3(r, r * squash, r)), col)


## A house roof: tiled and pitched (ridge along the long side, gable ends in
## the walls' colour, eaves) or flat with a parapet and the clutter people put
## on flat roofs. variant: colour index * 2 + style.
## A house's roof (BuildingRoofs), in the house's own materials: pitched and
## tiled, with fascia and barge boards in its paint, gutters and downpipes,
## the gables in its walls' render, brick or stone and often a chimney; or
## flat, behind a coped parapet with a scupper and downpipe, the plant on it
## (a water tank, an air conditioner, a dish).
func _roof_model(rng: RandomNumberGenerator) -> void:
	var ci: int = variant / 2
	var material := BuildingMaterials.house(ci)
	if material == "church":
		_church_roof(rng, ci)
		return
	var wall_col := BuildingMaterials.house_color(ci, HOUSE_COLORS[ci % HOUSE_COLORS.size()])
	var trim: Color = HOUSE_TRIMS[ci % HOUSE_TRIMS.size()]
	var h := size.y
	var long_x := size.x >= size.z
	var L := size.x if long_x else size.z
	var W := size.z if long_x else size.x
	var k := _kit(rng).at_point(Vector3.ZERO, Vector3(0, 0.0 if long_x else PI * 0.5, 0))
	k.sink.cast_all = true
	if variant % 2 == 0:
		# (the same draws as ever: clay or not, and how far its shade is off;
		# which clay or slate it is comes from a stream of its own)
		var clay := rng.randf() < 0.75
		var shade := rng.randf_range(-0.12, 0.12) if clay else 0.0
		var kind_rng := RandomNumberGenerator.new()
		kind_rng.seed = rng.seed ^ 0x2007c0
		var tint := BuildingMaterials.roof_color(clay, shade, kind_rng)
		var barn := material == "timber"
		var covering := "roof_sheet" if barn else "roof_tile"
		if barn:
			# rusted, galvanised or painted red sheet, dulled by the weather
			tint = BuildingMaterials.BARN_SHEET[posmod(ci / BuildingMaterials.HOUSE.size() + 1, 3)]
		var end := L * 0.5 - 0.3
		# its form: a third of them hipped, pitched anywhere from 24 to 36
		# degrees (a stream of its own, so tints and chimneys stay as they were)
		var form := RandomNumberGenerator.new()
		form.seed = rng.seed ^ 0x40f5ca1e
		var pitch := form.randf_range(24.0, 36.0)
		var hipped := form.randf() < 0.35 and not barn and party == 0
		if barn:
			pitch += 4.0
		var fx := L * 0.5 + 0.2
		var fz := W * 0.5 + 0.2
		roof_pitch = pitch
		roof_hipped = hipped
		_roof_form = {"L": L, "W": W, "h": h, "pitch": pitch, "fx": fx, "fz": fz, "hipped": hipped, "barn": barn,
			"ang": 0.0 if long_x else PI * 0.5, "th": BuildingMaterials.value(covering, "thickness", 0.09)}
		var ropts := {"gable_material": material, "gable_col": wall_col, "trim": trim, "gable_inset": -0.07, "gutters": true,
			"downpipes": [[end, 1.0], [-end, -1.0]], "wall_face": fz, "wall_face_x": fx}
		# (grass in the gutters of a house in three, from a stream of its own)
		var silt := RandomNumberGenerator.new()
		silt.seed = rng.seed ^ 0x6e7d5
		if silt.randf() < 0.35:
			ropts["weeds"] = silt
		var rise := BuildingRoofs.hip(k, L, W, h, pitch, 0.35, covering, tint, ropts) if hipped else BuildingRoofs.gable(k, L, W, h, pitch, 0.35, covering, tint, ropts)
		if barn:
			# a loft door high in each gable end, a hoist beam over it
			for e: float in [-1.0, 1.0]:
				var loft := k.at_point(Vector3(e * (L * 0.5 + 0.2), h + 0.2, 0), Vector3(0, e * PI * 0.5, 0))
				# (boards in the barn's colour, framed, ledged and braced in white)
				loft.box(Vector3(1.3, 1.25, 0.05), Vector3(0, 0.62, 0.02), "wood_painted", wall_col.darkened(0.15))
				for y: float in [0.05, 1.2]:
					loft.plate(Vector3(1.42, 0.1, 0.03), Vector3(0, y, 0.06), "paint", trim)
				for x: float in [-0.66, 0.66]:
					loft.plate(Vector3(0.1, 1.25, 0.03), Vector3(x, 0.62, 0.06), "paint", trim)
				loft.plate(Vector3(0.1, 1.5, 0.03), Vector3(0, 0.62, 0.065), "paint", trim, Vector3(0, 0, 0.82))
				loft.plate(Vector3(1.25, 0.08, 0.03), Vector3(0, 0.62, 0.07), "paint", trim)
				loft.bar(Vector3(0, 1.75, -0.1), Vector3(0, 1.75, 0.85), 0.14, 0.14, "wood_dark", Color(0.3, 0.23, 0.16))
		var life := RandomNumberGenerator.new()
		life.seed = rng.seed ^ 0x5eed11fe
		var aerial := life.randf() < 0.5
		if rng.randf() < 0.6 and not barn:
			var z := W * 0.18
			var cx := rng.randf_range(-L * 0.3, L * 0.3)
			var stack_col := Res.vary(BuildingMaterials.color("brick"), 0.08, rng)
			var stack := Vector2(0.6, 0.6)
			# two gabled roofs in five carry the stack on a gable wall, astride
			# the ridge, as a cottage's fireplace on its end wall does (a stream
			# of its own, so the roof's other draws are as they were); never on
			# an end shared in a terrace, where the next roof runs on over it
			# (the gables are the house's ends only when the ridge runs along x)
			var where := RandomNumberGenerator.new()
			where.seed = rng.seed ^ 0x9ab1e5
			if not hipped and where.randf() < 0.4:
				var shares := party if long_x else 0
				var e := -1.0 if where.randf() < 0.5 else 1.0
				if (shares & (1 if e < 0.0 else 2)) != 0:
					e = -e
				if (shares & (1 if e < 0.0 else 2)) == 0:
					cx = (fx - 0.3) * e
					z = 0.0
					stack = Vector2(0.6, 0.9)
			# seated on the lowest point of the roof under it
			var foot_v := INF
			for px: float in [cx - stack.x * 0.5, cx + stack.x * 0.5]:
				for pz: float in [z - stack.y * 0.5, z + stack.y * 0.5]:
					foot_v = minf(foot_v, BuildingRoofs.underside(fx, fz, h, pitch, px, pz, hipped))
			foot_v -= 0.05
			# (the covering's top anywhere over the walls, for the lead round it)
			var cover := float(_roof_form.th) / cos(deg_to_rad(pitch))
			var roof_top := func(px: float, pz: float) -> float:
				return BuildingRoofs.underside(fx, fz, h, pitch, px, pz, hipped) + cover
			BuildingFittings.chimney(k, Vector3(cx, foot_v, z), stack, h + rise + 0.5,
				"brick", stack_col, 2, roof_top)
			_roof_form["chimney"] = Vector3(cx, 0, z)
			if aerial:
				# lashed to the stack, above its pots
				# (on the inner side of a stack on the gable, so it stays over the roof)
				var ax := cx - 0.33 if cx > fx - 0.5 else cx + 0.33
				BuildingFurnishings.aerial(k, Vector3(ax, h + rise - 0.4, z), 1.9, life.randf_range(-0.6, 0.6))
		elif aerial and not barn:
			var ax := L * 0.38 if not hipped else maxf(0.0, fx - fz - 0.2)
			BuildingFurnishings.aerial(k, Vector3(ax, h + rise - 0.06, 0), 1.4, life.randf_range(-0.6, 0.6))
		# wear and mending on the back slope: a tarp weighted down over a hole,
		# or a hole with the battens showing; a skylight in some
		var patch := RandomNumberGenerator.new()
		patch.seed = rng.seed ^ 0x7a39e5
		var lift: float = BuildingMaterials.value("roof_tile", "thickness", 0.09) / cos(deg_to_rad(pitch))
		var reach := (fx - fz) * 0.5 + 0.6 if hipped else L * 0.3
		var roll := patch.randf()
		if roll < 0.18:
			var px := patch.randf_range(-reach, reach)
			var pz := -fz * patch.randf_range(0.35, 0.6)
			# (kept short of the hips, a metre clear either side at least: a
			# hip's slope narrows toward its ridge)
			var top_z := absf(pz) - 1.05 * cos(deg_to_rad(pitch))
			var span := (fx - fz + top_z if hipped else fx - 0.1) - 0.25
			px = clampf(px, -maxf(0.0, span - 1.0), maxf(0.0, span - 1.0))
			var on := k.moved(Transform3D(Basis(Vector3.RIGHT, -deg_to_rad(pitch)), Vector3(px, BuildingRoofs.underside(fx, fz, h, pitch, px, pz, hipped) + lift, pz)))
			if roll < 0.12:
				BuildingWeathering.tarp(on, patch, (fz + 0.35 + pz) / cos(deg_to_rad(pitch)), span - absf(px))
			else:
				BuildingWeathering.hole(on, patch)
		if patch.randf() < 0.15:
			var sx := patch.randf_range(-reach, reach) * 0.6
			var sz := fz * 0.45
			var lamp := patch.randf() < 0.4 and not dark
			_lit_glass = _lit_glass or lamp
			BuildingFurnishings.skylight(k.moved(Transform3D(Basis(Vector3.RIGHT, deg_to_rad(pitch)), Vector3(sx, BuildingRoofs.underside(fx, fz, h, pitch, sx, sz, hipped) + lift, sz))),
				lamp)
		# moss and lichen on the tiles, most on the back (shadier) slope: green
		# where it holds the damp, pale where it's dry (a stream of its own)
		var growth := RandomNumberGenerator.new()
		growth.seed = rng.seed ^ 0x11c4e7
		var tile_tone := Mats.tint_for("roof_tile", tint)
		var on_tile := func(_p: Vector2) -> Color: return tile_tone
		for i in (growth.randi_range(2, 4) if not barn else 0):
			var side := -1.0 if growth.randf() < 0.7 else 1.0
			var r := growth.randf_range(0.6, 1.2)
			var lz := side * fz * growth.randf_range(0.4, 0.68)
			# (inside its own slope: clear of the hips and the verges)
			var room := (fx - fz + absf(lz) - r * 1.7) if hipped else (L * 0.5 - 0.2 - r)
			if room <= 0.0:
				continue
			var lx := growth.randf_range(-room, room)
			var pale := growth.randf() < 0.4
			var ph := growth.randf() * TAU
			# (mottled: how thick it grows at each point of the patch's grid)
			var mottle := PackedFloat32Array()
			for m in 15 * 15:
				mottle.append(growth.randf())
			var face := k.moved(Transform3D(Basis(Vector3.RIGHT, side * deg_to_rad(pitch)), Vector3(lx, BuildingRoofs.underside(fx, fz, h, pitch, lx, lz, hipped) + lift, lz))).at_point(Vector3.ZERO, Vector3(-PI * 0.5, 0, 0))
			BuildingWeathering.stain(face, Rect2(-r, -r * 0.8, r * 2.0, r * 1.6), "roof_tile", on_tile, Color(1.2, 1.4, 1.12) if pale else Color(0.6, 0.72, 0.42), func(u: float, v: float) -> float:
				var q := Vector2(u * 2.0 - 1.0, v * 2.0 - 1.0)
				# (its edge wanders in a few uneven lobes: no two alike, never a star)
				var d := q.length() * (1.0 + 0.17 * sin(q.angle() * 2.0 + ph) + 0.11 * sin(q.angle() * 3.0 - ph * 1.7) + 0.06 * sin(q.angle() * 7.0 + ph * 0.6))
				# (in clumps, thickest in the middle)
				var spots := 0.35 + 0.65 * mottle[roundi(v * 14.0) * 15 + roundi(u * 14.0)]
				return clampf((1.0 - d) * 1.6, 0.0, 1.0) * spots, 14, 14)
		# tiles shaken off by the blasts round about or slipped (a stream of
		# its own): a few places on most tiled roofs, each in its own slope
		var shaken := RandomNumberGenerator.new()
		shaken.seed = rng.seed ^ 0x511b7e
		for i in (shaken.randi_range(0, 5) if not barn else 0):
			var side := -1.0 if shaken.randf() < 0.5 else 1.0
			var lz := side * fz * shaken.randf_range(0.25, 0.85)
			var room := (fx - fz + absf(lz) - 0.9) if hipped else (L * 0.5 - 0.6)
			if room <= 0.0:
				continue
			var lx := shaken.randf_range(-room, room)
			var on := k.moved(Transform3D(Basis(Vector3.RIGHT, side * deg_to_rad(pitch)), Vector3(lx, BuildingRoofs.underside(fx, fz, h, pitch, lx, lz, hipped) + lift, lz)))
			BuildingWeathering.slipped(on, shaken, tint, side)
		# and a roof in four mended in a patch or two of newer tiles (a stream
		# of its own)
		var mend := RandomNumberGenerator.new()
		mend.seed = rng.seed ^ 0x3e711e
		if not barn and mend.randf() < 0.25:
			for i in mend.randi_range(1, 2):
				var side := -1.0 if mend.randf() < 0.5 else 1.0
				var lz := side * fz * mend.randf_range(0.3, 0.7)
				var room := (fx - fz + absf(lz) - 1.4) if hipped else (L * 0.5 - 1.2)
				if room <= 0.0:
					continue
				var lx := mend.randf_range(-room, room)
				var on := k.moved(Transform3D(Basis(Vector3.RIGHT, side * deg_to_rad(pitch)), Vector3(lx, BuildingRoofs.underside(fx, fz, h, pitch, lx, lz, hipped) + lift, lz)))
				BuildingWeathering.retiled(on, mend, tint)
	else:
		# (years of weather on it, from a stream of its own)
		var flat_wear := RandomNumberGenerator.new()
		flat_wear.seed = rng.seed ^ 0x6a7e5d
		roof_pitch = 0.0
		_roof_form = {"flat": true, "L": L, "W": W, "h": h, "ang": 0.0 if long_x else PI * 0.5}
		# (what it's covered in, from a stream of its own too: the wing's
		# roof the house's)
		var covering := RandomNumberGenerator.new()
		covering.seed = rng.seed ^ 0xdec4
		BuildingRoofs.flat(k, L, W, h, {"material": material, "col": wall_col, "wall_face": W * 0.5 + 0.2, "hatch": rng.randf() < 0.3, "wear": flat_wear,
			"deck": BuildingMaterials.deck_color(covering)})
		var top := h + 0.2
		# what's up there: a water tank, an air conditioner, a dish
		if rng.randf() < 0.65:
			BuildingFittings.water_tank(k, Vector3(rng.randf_range(-L * 0.3, L * 0.3), top, rng.randf_range(-W * 0.25, W * 0.25)), 0.45, 1.0,
				[Color(0.15, 0.17, 0.2), Color(0.75, 0.75, 0.72), Color(0.3, 0.42, 0.55)][rng.randi() % 3])
		if rng.randf() < 0.6:
			BuildingFittings.ac_unit(k, Vector3(rng.randf_range(-L * 0.35, L * 0.35), top, rng.randf_range(-W * 0.3, W * 0.3)), rng.randf_range(-0.3, 0.3))
		if rng.randf() < 0.45:
			BuildingFittings.dish(k, Vector3(L * 0.35, top, -W * 0.3), 0.38, Vector3(-0.9, 0.6, 0), Color(0.82, 0.82, 0.8), 0.45, true)


var _roof_t := 0.0
## A house roof's form as its model was built, for what it keeps dry
## (RainCover): its pitch (degrees; 0 flat, -1 not built yet) and whether
## it's hipped rather than gabled.
var roof_pitch := -1.0
var roof_hipped := false
## (view) The roof's form as its model was built, for the snow on it
## (SnowRoof.cap): its size, pitch, the kit's turn, its chimney.
var _roof_form := {}
## (view) The roof's snow as Structure._snow_roof dressed it: its snow_k
## (how much it holds, how warm the house is, its chimney; Mats SURFACE),
## and the lip along its eaves (SnowRoof).
var _snow_k := Vector4.ZERO
var _snow_cap: MeshInstance3D


## A roof is hidden while anyone is inside (so you can see your men), and
## comes back when they leave. While a man is up on it (a lookout gone up a
## roof ladder, Vantage) it stays, men inside or not: he stands on it.
func _roof_view(dt: float) -> void:
	_roof_t -= dt
	if _roof_t > 0.0:
		return
	_roof_t = 0.25
	var inside_v := false
	var half := Vector2(size.x * 0.5 + 0.3, size.z * 0.5 + 0.3)
	var eaves := position.y + size.y - 0.5
	for s in world.soldiers_near(position, half.length()):
		if not s.visible or s.life == Soldier.Life.HIDDEN or not Defs.point_in_obb(Vector2(s.position.x, s.position.z), Vector2(position.x, position.z), half, yaw):
			continue
		if s.position.y >= eaves:
			inside_v = false
			break
		inside_v = true
	if model.visible == inside_v:
		model.visible = not inside_v
	if world.atmo and world.atmo.snow_cover > 0.0 and not _roof_form.is_empty() and not burnt and (_snow_cap == null or not is_instance_valid(_snow_cap) or _snow_cap.get_parent() != model) and SnowRoof.turn():
		_snow_roof()


## (view) Dresses the roof for the snow, the first time it lies on it: how
## much this one holds (one roof more than the next; a barn's cold, so a full
## coat), whether the house under it is lived in and warm (more than half
## are: its snow thaws in wet patches and bare round the chimney, icicles
## hang from its eaves), and the snow's lip along the eaves (SnowRoof).
func _snow_roof() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = ((look if look > 0 else eid) * 7919 + variant) ^ 0x5a0f11
	var barn: bool = _roof_form.get("barn", false)
	var heat := 0.0
	if not barn and not _roof_form.get("cold", false) and rng.randf() < 0.55:
		heat = rng.randf_range(0.5, 1.0)
	var carry := 1.3 if barn else rng.randf_range(0.95, 1.25)
	var stack := Vector2(10000, 10000)
	if _roof_form.has("chimney") and heat > 0.0:
		var at: Vector3 = position + Basis(Vector3.UP, yaw) * (Basis(Vector3.UP, float(_roof_form.ang)) * (_roof_form.chimney as Vector3))
		stack = Vector2(at.x, at.z)
	_snow_k = Vector4(carry, -(1.0 + heat * 0.99), stack.x, stack.y)
	for mi in Mats.snow_parts(model):
		Mats.set_inst(mi, &"snow_k", _snow_k)
	if _snow_cap and is_instance_valid(_snow_cap):
		_snow_cap.queue_free()
	_snow_cap = MeshInstance3D.new()
	_snow_cap.mesh = SnowRoof.cap(_roof_form, heat, carry, yaw, rng)
	_snow_cap.material_override = SnowRoof.material()
	_snow_cap.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_snow_cap.rotation.y = float(_roof_form.ang)
	model.add_child(_snow_cap)
	Mats.set_inst(_snow_cap, &"snow_k", _snow_k)


## Lays the model at its tilt, resting on the ground (on its side, on its roof...).
func _apply_tilt() -> void:
	_lay_model()
	if model:
		_rest_y = model.position.y
		_sink_view()


## The model laid as the thing lies: at the lay of the ground, or tilted.
func _lay_model() -> void:
	if model == null:
		return
	if skind == StructureKind.WRECK and is_finite(wreck_turret_yaw):
		# A stopped tank rests on its two contact runs. Sample their ends
		# so a vehicle knocked out on a crest keeps the lay of the ridge.
		var ahead := Defs.dir_of(yaw)
		var side := ahead.cross(Vector3.UP) * (size.x * 0.39)
		ahead *= size.z * 0.38
		var front_left := world.ground_y(position + ahead - side)
		var front_right := world.ground_y(position + ahead + side)
		var rear_left := world.ground_y(position - ahead - side)
		var rear_right := world.ground_y(position - ahead + side)
		var forward := Vector3(0.0, front_left + front_right - rear_left - rear_right, -4.0 * ahead.length())
		var across := Vector3(4.0 * side.length(), front_right + rear_right - front_left - rear_left, 0.0)
		var height := (front_left + front_right + rear_left + rear_right) * 0.25 - position.y
		model.transform = Transform3D(Basis.looking_at(forward, across.cross(forward)), Vector3.UP * height)
		return
	if tilt == Vector2.ZERO:
		if skind in [StructureKind.CAR, StructureKind.CRATES, StructureKind.WRECK]:
			model.transform = Transform3D.IDENTITY
		_level_debris()
		return
	var b := Basis.from_euler(Vector3(tilt.x, 0, tilt.y))
	var lo := INF
	for cx: float in [-0.5, 0.5]:
		for cy: float in [0.0, 1.0]:
			for cz: float in [-0.5, 0.5]:
				lo = minf(lo, (b * Vector3(cx * size.x, cy * size.y, cz * size.z)).y)
	# (a crashed helicopter has dug herself into the ground a little)
	model.transform = Transform3D(b, Vector3(0, -lo - (0.25 if _heli_wreck() else 0.0), 0))
	_level_debris()


## A crashed helicopter's wreck (see Vehicle._wreck_out).
func _heli_wreck() -> bool:
	return skind == StructureKind.WRECK and Defs.VEHICLES.has(vk) and String(Defs.VEHICLES[vk].get("base", "")) in ["attack_heli", "lift_heli"]


## The pieces strewn round a wreck lie flat on the ground, however the wreck
## itself is lying.
func _level_debris() -> void:
	var d := model.get_node_or_null("Debris") as Node3D
	if d:
		d.transform = model.transform.affine_inverse()


## A helicopter doesn't come down in one piece. Her blades shatter as they
## strike the ground: stubs at the hub, others snapped part way and bent down,
## some flung clear (they lie in the grass with the rest: _ruin). The tail rotor
## is usually gone. Upright after a heavy landing, her undercarriage has folded
## under her and she sits on her belly. Her fire takes hold in the engines,
## just under and behind the rotor head. Returns how many blades were flung.
func _break_up(wk: VehicleModels, rng: RandomNumberGenerator) -> int:
	wk.rotor.rotation = Vector3(rng.randf_range(-0.16, 0.16), rng.randf_range(0.0, TAU), rng.randf_range(-0.16, 0.16))
	var holders: Array[Node3D] = [wk.blades]
	for xr: Node3D in wk.rotors:
		xr.rotation.y = rng.randf_range(0.0, TAU)
		var b := xr.get_node_or_null("Blades") as Node3D
		if b:
			holders.append(b)
	# Rolled onto her side, the turning blades beat themselves to pieces on the
	# ground: only stubs are left. Upright, they droop and sag to the ground.
	var rolled := absf(tilt.y) > 0.6
	var lost := 0
	for holder in holders:
		if holder == null:
			continue
		for c in holder.get_children():
			var blade := c as Node3D
			if blade == null or blade is MeshInstance3D:
				continue
			var fate := rng.randf()
			if fate < (0.55 if rolled else 0.25):
				blade.scale = Vector3(1, 1, rng.randf_range(0.1, 0.25))  # a stub at the hub
			elif fate < (0.55 if rolled else 0.8):
				# snapped part way along and bent down where it struck
				blade.scale = Vector3(1, 1, rng.randf_range(0.4, 0.75))
				blade.rotate_object_local(Vector3.RIGHT, rng.randf_range(0.35, 0.8))  # (+ about X tips the span down)
				blade.rotate_object_local(Vector3.BACK, rng.randf_range(-0.35, 0.35))
			else:
				blade.visible = false  # flung clear
				lost += 1
	if wk.tail_rotor and rng.randf() < 0.7:
		wk.tail_rotor.visible = false
		lost += 1
	if not rolled:
		wk.root.position.y -= clampf(size.y * 0.22, 0.35, 0.9)
	var hub := Transform3D.IDENTITY
	var n: Node3D = wk.rotor
	while n != null and n != wk.root:
		hub = n.transform * hub
		n = n.get_parent() as Node3D
	_burn_source = wk.root.transform * (hub.origin + Vector3(0, -0.7, 0.9))
	return lost


## A vehicle burnt out: built in its own paint, with the fire's burn laid
## over it, spreading from where the fire took hold over the half minute it
## burns (VehicleModels.scorch_finish): char, heat-greyed steel, rust down the
## sides, ash on top, blistered paint where the fire stopped. The tyres burn
## away and a wheeled hull sits down on its rims. The ground under it is
## scorched black, and pieces torn off it lie round it (more for a helicopter,
## with `blades` lengths of rotor blade among them).
func _ruin(wk: VehicleModels, rng: RandomNumberGenerator, blades := 0) -> void:
	var mk := vk if vk != "" else ("tank" if variant % 2 == 0 else "old_tank")  # (as _build_model's)
	var tracked := Defs.VEHICLES.has(mk) and bool(Defs.VEHICLES[mk].get("tracked", false))
	if not tracked and not _heli_wreck() and not wk.wheels.is_empty():
		var axle := 0.0
		for w: Node3D in wk.wheels:
			axle += _in_root(wk, w).origin.y
		axle /= float(wk.wheels.size())
		# (the rim is about half the tyre: the hull drops by the rest, unevenly)
		wk.root.position.y -= clampf(axle * 0.42, 0.0, 0.6)
		wk.root.rotation.x += rng.randf_range(-0.035, 0.035)
		wk.root.rotation.z += rng.randf_range(-0.04, 0.04)
	if not wreck_finish.is_empty():
		if not _burn_source.is_finite() and not _wreck_engine_deck.is_finite():
			_burn_source = wk.root.transform * Vector3(rng.randf_range(-0.08, 0.08) * size.x, size.y * 0.65, rng.randf_range(-0.12, 0.12) * size.z)
		# A vehicle that brews up burns out end to end: the burn reaches the
		# hull's farthest corner from where the fire started, whichever end that is.
		var from := _burn_source if _burn_source.is_finite() else _wreck_engine_deck
		var ends_v: Array[Vector3] = []
		for cx: float in [-0.5, 0.5]:
			for cy: float in [0.0, 1.0]:
				for cz: float in [-0.5, 0.5]:
					ends_v.append(Vector3(cx * size.x, cy * size.y, cz * size.z))
		if wk.gun_tip:
			ends_v.append(wk.root.transform * _in_root(wk, wk.gun_tip).origin)  # (and out along the gun: its paint burns off too)
		var far := 0.0
		for e in ends_v:
			far = maxf(far, ((e - from) * Vector3(1.0, 0.74, 1.0)).length())
		_wreck_reach = clampf(far * 1.12 / 2.56, 1.0, 4.5)
		_wreck_soot = wk.scorch_finish()
	var debris := Node3D.new()
	debris.name = "Debris"
	model.add_child(debris)
	if world.fx and world.fx.vfx and world.fx.vfx.scorch_tex:
		# the ground it burnt on, black and ashen a few metres out all round
		# it (a scorch's black heart is about half its size): two laid one
		# over the other, the blacker the nearer the hull
		for grow: float in [1.8, 1.3]:
			var burnt_ground := Decal.new()
			burnt_ground.texture_albedo = world.fx.vfx.scorch_tex
			burnt_ground.cull_mask = Res.GROUND_DECAL_LAYER
			burnt_ground.size = Vector3(size.x * grow + 9.0 * (grow - 0.8), 4.0, size.z * grow + 9.0 * (grow - 0.8))
			burnt_ground.upper_fade = 0.3
			burnt_ground.lower_fade = 0.3
			burnt_ground.rotation.y = rng.randf_range(-0.25, 0.25) + (PI if rng.randf() < 0.5 else 0.0)
			burnt_ground.modulate = Color(1, 1, 1, 0.95)
			debris.add_child(burnt_ground)
	var spread := maxf(3.5, size.z * 0.65)
	var turn := Basis(Vector3.UP, rotation.y)
	if world.atmo and world.atmo.grass:
		# and the grass round it burnt flat, all along it
		var along := turn * Vector3(0, 0, size.z * 0.3)
		for end: float in [-1.0, 0.0, 1.0]:
			world.atmo.grass.scar(position + along * end, size.x * 0.5 + 4.5, 1.5)
	for i in clampi(int(size.z * 0.6), 3, 8) + blades:
		# lengths of broken blade, and torn, crumpled bits of skin and kit
		# half sunk into the ground (one end up where they dug in)
		var piece_of_blade := i < blades
		var s := Vector3(rng.randf_range(0.28, 0.42), 0.05, rng.randf_range(0.8, 2.4)) if piece_of_blade \
			else Vector3(rng.randf_range(0.25, 0.8), rng.randf_range(0.04, 0.2), rng.randf_range(0.25, 0.9))
		var a := rng.randf() * TAU
		var at := Vector3(cos(a), 0.0, sin(a)) * rng.randf_range(size.x * 0.8, spread)
		at.y = world.ground_y(position + turn * at) - position.y - s.y * 0.2
		var mi := MeshInstance3D.new()
		mi.mesh = Res.box(s)
		mi.position = at
		mi.rotation = Vector3(rng.randf_range(-0.3, 0.3), rng.randf() * TAU, rng.randf_range(-0.45, 0.45))
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		debris.add_child(mi)
		Mats.apply(mi, "burnt_debris", Color(1, 1, 1))
	_level_debris()


## `n`'s place in the model, as a transform in `wk.root`'s space.
static func _in_root(wk: VehicleModels, n: Node3D) -> Transform3D:
	var xf := n.transform
	var up := n.get_parent() as Node3D
	while up != null and up != wk.root:
		xf = up.transform * xf
		up = up.get_parent() as Node3D
	return xf


## The box round everything drawn under `n`, in its own space.
static func _bounds_in(n: Node3D, orientation := Basis.IDENTITY) -> AABB:
	var box := AABB()
	var first := true
	for mi: MeshInstance3D in n.find_children("*", "MeshInstance3D", true, false):
		if mi.mesh == null or mi.has_meta(&"shadow_proxy"):
			continue
		var xf := mi.transform
		var up := mi.get_parent() as Node3D
		while up != null and up != n:
			xf = up.transform * xf
			up = up.get_parent() as Node3D
		xf = Transform3D(orientation, Vector3.ZERO) * xf
		# Models batch many pieces into one mesh. Its box still contains empty
		# corners, so ground contact must use its vertices, not its box corners.
		for surface in mi.mesh.get_surface_count():
			var vertices: PackedVector3Array = mi.mesh.surface_get_arrays(surface)[Mesh.ARRAY_VERTEX]
			for vertex: Vector3 in vertices:
				var point := xf * vertex
				box = AABB(point, Vector3.ZERO) if first else box.expand(point)
				first = false
	return box


## Her ammunition went up: the blast lifted the turret clean off its ring and
## threw it down a few metres away, upside down, on its side or dug in nose
## first, its gun bent. Where it sat there's a black hole in the hull roof.
## It was burning when it went, so the burn reaches it where it fell.
func _blow_turret(wk: VehicleModels, rng: RandomNumberGenerator) -> void:
	var t := wk.turret
	var debris := model.get_node_or_null("Debris") as Node3D
	if t == null or debris == null:
		return
	# Thin radio whips snap in the cook-off; they cannot prop up inverted armour.
	for whip: Node3D in wk.antennas:
		if t.is_ancestor_of(whip):
			whip.scale.y *= 0.12
			whip.rotation.x += 0.55
	var seat := _in_root(wk, t)
	var box := _bounds_in(t)
	var aim := seat.basis.inverse() * (_in_root(wk, wk.gun_tip).origin - seat.origin) if wk.gun_tip else Vector3.ZERO  # (the gun, in the turret's own space)
	# the ring it sat on, gaping and black
	var ring := clampf(minf(box.size.x, box.size.z) * 0.34, 0.45, 1.15)
	var hole := MeshInstance3D.new()
	hole.mesh = Res.cyl(ring, ring, 0.1, 20)
	hole.position = seat.origin + Vector3(0, 0.02, 0)
	hole.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	wk.root.add_child(hole)
	Mats.apply(hole, "burnt", Color(0.12, 0.11, 0.1))
	if wk.gun_mount:
		wk.gun_mount.rotation.x = rng.randf_range(-0.45, 0.25)  # (bent up or down where it hit)
		if t.is_ancestor_of(wk.gun_mount):
			# the barrel snapped where it struck the ground, the stump bent further
			wk.gun_mount.scale.z *= rng.randf_range(0.35, 0.65)
			wk.gun_mount.rotation.z += rng.randf_range(-0.2, 0.2)
	# the light fittings on it (sights, boxes, the machine gun, the hatches) are
	# blown off it in the blast: what's left is the bare, buckled casting
	for mi: MeshInstance3D in t.find_children("*", "MeshInstance3D", true, false):
		if mi.mesh and mi.mesh.get_aabb().size.length() < 0.6 and rng.randf() < 0.6:
			mi.visible = false
	t.get_parent().remove_child(t)
	debris.add_child(t)
	# thrown off to one side, a little ahead or behind
	var side := -1.0 if rng.randf() < 0.5 else 1.0
	var gap := rng.randf_range(0.8, 2.8)
	var spot := Vector3(0.0, 0.0, rng.randf_range(-0.35, 0.25) * size.z)
	var fate := rng.randf()
	var tilt_at := Vector3(rng.randf_range(-0.12, 0.12), rng.randf() * TAU, PI + rng.randf_range(-0.18, 0.18))  # upside down
	if fate >= 0.8:
		tilt_at = Vector3(rng.randf_range(0.3, 0.55), tilt_at.y, rng.randf_range(-0.3, 0.3))  # dug in, nose first
	elif fate >= 0.45:
		tilt_at = Vector3(rng.randf_range(-0.2, 0.2), tilt_at.y, side * rng.randf_range(1.15, 1.45))  # on its side
	var b := Basis.from_euler(tilt_at)
	if (b * aim).x * side < -1.0:
		# (its gun points away from the hull, not back across it)
		tilt_at.y += PI
		b = Basis.from_euler(tilt_at)
	# Orient the visible geometry before combining its bounds. Rotating the one large
	# turret box includes empty corners below the gun and leaves it floating.
	var resting_box := _bounds_in(t, b)
	var lo := resting_box.position.y
	var inner := resting_box.position.x if side > 0.0 else -resting_box.end.x
	spot.x = side * (size.x * 0.5 + gap - inner)
	var turn := Basis(Vector3.UP, rotation.y)
	spot.y = world.ground_y(position + turn * spot) - position.y - lo - 0.18  # (bedded into the ground a little)
	t.transform = Transform3D(b, spot)
	_loose_turret = t
	_turret_seat = debris.transform.affine_inverse() * wk.root.transform * seat
	_turret_rest = t.transform
	# the burn reaches it where it lies
	var from := _burn_source if _burn_source.is_finite() else _wreck_engine_deck
	if from.is_finite() and _wreck_soot:
		var lie := (debris.transform * t.transform).origin  # (in the model's space, as `from` is)
		var reach := ((lie - from) * Vector3(1.0, 0.74, 1.0)).length() + box.size.length() * 0.5
		_wreck_reach = maxf(_wreck_reach, clampf(reach * 1.12 / 2.56, 1.0, 4.5))
	if _wreck_soot:
		# The ammunition went up inside it: it comes down burnt through, not in
		# its paint. It takes a burn of its own, the whole of it charred at once.
		_turret_soot = _wreck_soot.duplicate() as ShaderMaterial
		for mi: MeshInstance3D in t.find_children("*", "MeshInstance3D", true, false):
			if not mi is VehicleModels.ImpactPlate:
				mi.material_overlay = _turret_soot
		if t is MeshInstance3D and not t is VehicleModels.ImpactPlate:
			(t as MeshInstance3D).material_overlay = _turret_soot

	_update_turret_pose()


# --- a wreck shot apart, and recycled --------------------------------------------
#
# A hulk that's still being hit doesn't just soak it up: a heavy blow tears the
# turret off its ring if it was still on, snaps the aerials and throws wheels
# and road wheels clear (battered); more, and the hull itself is caved in and
# sits down lower, the gun bent, the rest of the running gear strewn about
# (gutted); and the blow after that blows what's left apart. Each step comes
# from the hit points it has left, on the host, and goes to the players as two
# props (batter, batter_t); the model takes each step from the wreck's own seed,
# so every player, a late joiner and a replay break it up the same way.


## (server) Hit and still standing: worse than it was?
func _batter_hit() -> void:
	var stage := 2 if hp < max_hp * 0.35 else (1 if hp < max_hp * 0.7 else 0)
	if stage <= batter:
		return
	var d := {"batter": stage, "batter_t": world.time}
	apply_props(d)
	world.push_props(self, d)
	world.fx_event([Fx.DEBRIS, position + Vector3(0, maxf(size.y, 1.2) * 0.6, 0), Color(0.13, 0.12, 0.11), 12 if stage == 1 else 18])
	world.stat("wreck_battered")


## (server) Hit once too often: what's left of the hull is blown apart and
## scattered, and nothing stands there now.
func _obliterate() -> void:
	var half := Vector3(size.x, maxf(size.y, 1.2), size.z) * 0.5
	world.fx_event([Fx.DEBRIS, position + Vector3(0, half.y, 0), Color(0.14, 0.13, 0.12), 30])
	world.fx_event([Fx.COLLAPSE, position + Vector3(0, half.y * 0.6, 0), half, yaw, Color(0.3, 0.28, 0.25)])
	world.stat("wreck_obliterated")
	world.despawn(self)


## (view) Breaks the model up as far as `batter` says (see _batter_hit): each
## step from its own seed, so it comes out the same on every player's screen.
func _batter_view(_animate: bool) -> void:
	var wk := _wk
	if model == null or wk == null or not is_instance_valid(wk.root):
		return
	var debris := model.get_node_or_null("Debris") as Node3D
	while _battered < batter:
		_battered += 1
		var rng := RandomNumberGenerator.new()
		rng.seed = eid * 7919 + variant + 104729 * _battered
		# knocked further askew on what's left under it
		wk.root.rotation.y += rng.randf_range(-0.1, 0.1)
		wk.root.rotation.z += rng.randf_range(-0.05, 0.05)
		wk.root.rotation.x += rng.randf_range(-0.03, 0.03)
		if _battered == 1:
			if wk.turret and not is_instance_valid(_loose_turret) and debris and wk.turret.is_inside_tree():
				# (thrown now, not when she was knocked out: _update_turret_pose)
				_turret_t0 = batter_t
				_blow_turret(wk, rng)
			for whip: Node3D in wk.antennas:
				if is_instance_valid(whip):
					whip.scale.y *= 0.15
		else:
			# the hull caves in and settles, the gun bent down where it was struck
			wk.root.scale *= Vector3(1.04, 0.72, 0.97)
			wk.root.position.y -= clampf(size.y * 0.08, 0.08, 0.25)
			if is_instance_valid(wk.gun_mount) and not is_instance_valid(_loose_turret):
				wk.gun_mount.rotation.x = rng.randf_range(0.2, 0.45)
		if debris:
			# wheels and road wheels torn off and thrown clear: a third of them
			# the first time, most of what's left the next
			var share := 0.34 if _battered == 1 else 0.7
			for w: Variant in wk.wheels:
				var wheel := w as Node3D
				if wheel == null or not is_instance_valid(wheel) or wheel.get_parent() == debris or rng.randf() > share:
					continue
				_throw_clear(wk, wheel, debris, rng)
	if _wreck_soot and not wreck_finish.is_empty():
		_update_wreck_soot()  # (the burn reaches what was thrown, where it lies)


## (view) A part torn off the hull lands a few metres off, on its side.
func _throw_clear(wk: VehicleModels, part: Node3D, debris: Node3D, rng: RandomNumberGenerator) -> void:
	var at := model.transform * wk.root.transform * _in_root(wk, part)  # (the debris lies in the wreck's own space)
	var out := Vector3(at.origin.x, 0.0, at.origin.z)
	out = out.normalized() if out.length() > 0.2 else Vector3(rng.randf_range(-1.0, 1.0), 0.0, rng.randf_range(-1.0, 1.0)).normalized()
	var spot := at.origin + out * rng.randf_range(1.2, 4.0)
	spot.y = world.ground_y(to_global(spot)) - global_position.y + 0.15
	part.get_parent().remove_child(part)
	debris.add_child(part)
	part.transform = Transform3D(Basis.from_euler(Vector3(rng.randf_range(-0.3, 0.3), rng.randf() * TAU, PI * 0.5 + rng.randf_range(-0.25, 0.25))), spot)


## (view) A wreck being recycled settles into the ground over Leftovers.SINK_S
## seconds, slowly and then faster, from when it began (recycle_t) alone.
func _sink_view() -> void:
	if model == null or recycle_t < 0.0:
		return
	var u := clampf((world.time - recycle_t) / Leftovers.SINK_S, 0.0, 1.0)
	model.position.y = _rest_y - (maxf(size.y, 1.2) + 0.8) * u * u


## Evaluate from recorded battle time, so rewinding and late model builds
## reconstruct the same pose without replaying a physics simulation.
func _update_turret_pose() -> void:
	if not is_instance_valid(_loose_turret):
		return
	var t0 := _turret_t0 if not is_nan(_turret_t0) else float(wreck_finish.get("since", -100.0))
	var age := maxf(0.0, world.time - t0)
	if _turret_soot and _loose_turret.is_inside_tree():
		# (its burn centred on it wherever it is, and reaching all over it)
		VehicleModels.spread_soot(_turret_soot, _loose_turret.global_position + Vector3(0, 0.3, 0), VehicleModels.BURN_SPREAD, 2.2)
	if age >= TURRET_FLIGHT + TURRET_SETTLE:
		_loose_turret.transform = _turret_rest
		return
	var u := clampf(age / TURRET_FLIGHT, 0.0, 1.0)
	var pose := _turret_seat.interpolate_with(_turret_rest, u)
	# A short heavy arc clears the ring, then the hull. A single low rebound
	# loses its energy quickly rather than making armour look weightless.
	pose.origin.y += 4.0 * 3.2 * u * (1.0 - u)
	if age > TURRET_FLIGHT:
		var settle := (age - TURRET_FLIGHT) / TURRET_SETTLE
		pose.origin.y += sin(settle * PI) * 0.22 * (1.0 - settle)
		pose.basis = _turret_rest.basis * Basis(Vector3.FORWARD, sin(settle * TAU) * 0.12 * (1.0 - settle))
	_loose_turret.transform = pose


## The clients fly the model from where it was to where it is now.
func _start_toss() -> void:
	if toss == null or model == null or world.phys == null:
		return
	var tz: Array = toss
	var from_xf := Transform3D(Basis(Vector3.UP, float(tz[1])), tz[0])
	var mass: float = (float(Defs.VEHICLES[vk].get("mass", [2500.0, 16000.0, 42000.0][int(Defs.VEHICLES[vk].get("weight", 1))])) if Defs.VEHICLES.has(vk) else 2500.0) if skind != StructureKind.CRATES else 300.0
	world.phys.toss(self, model, from_xf, tz[2], tz[3], Vector3(size.x, maxf(size.y, 0.8), size.z), mass)


## A big blast close by throws a car or a stack of crates across the ground:
## it lands somewhere else, maybe on its side or its roof, and the cover it gave
## goes with it.
func toss_from(bp: Vector3, bsize: float) -> void:
	if gone or not srv or not skind in [StructureKind.CAR, StructureKind.CRATES]:
		return
	var rng := world.rng
	var away := Defs.flat(position - bp)
	var dist := away.length()
	away = away.normalized() if dist > 0.1 else Defs.dir_of(rng.randf() * TAU)
	var pw := clampf(bsize * (1.0 - dist / (4.0 + bsize * 3.0)) / 2.6, 0.0, 1.0)
	if pw < 0.15:
		return
	var light := skind == StructureKind.CRATES
	var up := lerpf(3.0, 9.0 if light else 7.0, pw)
	var out := lerpf(2.0, 7.0 if light else 5.0, pw)
	var t_air := 2.0 * up / 19.6
	var dest := position + away * out * t_air
	if not Defs.in_map(dest, 4.0) or not world.nav.walkable(dest):
		return
	var old_p := position
	var old_y := yaw
	var pitch := rng.randf_range(-0.08, 0.08)
	var roll := rng.randf_range(-0.08, 0.08)
	var r := rng.randf()
	if r < 0.35 * pw:
		roll = PI
	elif r < 0.7 * pw:
		roll = PI * 0.5 * (1.0 if rng.randf() < 0.5 else -1.0)
	var dyaw := rng.randf_range(-1.3, 1.3) * pw
	world.nav.remove_structure(self)
	world.terrain.structure_changed(self, false)
	world._shash_remove(self)
	position = Vector3(dest.x, 0.0, dest.z)
	yaw = old_y + dyaw
	rotation.y = yaw
	tilt = Vector2(pitch, roll)
	world._shash_add(self)
	world.nav.add_structure(self)
	world.terrain.structure_changed(self, true)
	_compute_cover_pts()
	var axis := away.cross(Vector3.UP).normalized()
	var spin := -axis * (absf(roll) + 1.0) / maxf(t_air, 0.35) + Vector3.UP * dyaw / maxf(t_air, 0.35)
	toss = [old_p, old_y, away * out + Vector3.UP * up, spin]
	world.push_props(self, {"pos": position, "yaw": yaw, "tilt": tilt, "toss": toss})
	if world.has_view:
		_apply_tilt()
		_start_toss()
	world.get_tree().create_timer(3.0).timeout.connect(finish_toss)


func finish_toss() -> void:
	# A bound callback disconnects if its wreck or the preview is freed early.
	if not gone:
		toss = null
		world.push_props(self, {"toss": null})


## Destroyed. quiet: it burnt away (the fire's own collapse is the effect, no
## blast debris or rubble).
func _destroyed(quiet := false) -> void:
	if world.battle and team >= 0 and is_player_building():
		world.battle.building_destroyed(self)
	match skind:
		StructureKind.FOB:
			wrecked = true
			net_dirty = true
			world.send_msg(team, "alert", "FOB %s has been wrecked! Repair it with engineers." % sname, position)
			world.rules.on_fob_changed(team)
			return
		StructureKind.TUNNEL:
			for s in inside:
				if is_instance_valid(s) and not s.gone:
					s.unhide(position + Vector3(world.rng.randf_range(-2, 2), 0, world.rng.randf_range(-2, 2)))
			inside.clear()
		StructureKind.MG_NEST, StructureKind.WATCHTOWER:
			if gunner and not gunner.gone:
				gunner.release_mount()
		StructureKind.CHURCH, StructureKind.CLOCKTOWER, StructureKind.WATER_TOWER, StructureKind.RADAR:
			Vantage.fall_all(self)
		StructureKind.AMMO_CACHE:
			_cook_off()
		StructureKind.BRIDGE:
			_bridge_down()
			return
		StructureKind.WRECK:
			_obliterate()
			return
	if skind == StructureKind.TREE:
		# blown over, away from the blast
		var away := Defs.flat(position - hit_from) if hit_from != Vector3.INF else Vector3.ZERO
		var fy := Defs.yaw_of(away) if away.length() > 0.2 else world.rng.randf() * TAU
		world.fx_event([Fx.DEBRIS, position + Vector3(0, 1.0, 0), _main_color(), 8])
		world.fx_event([Fx.TREE_FALL, position, fy, eid, variant])
		world.despawn(self)
		return
	if skind in [StructureKind.HOUSE_WALL, StructureKind.ROOF]:
		house_dark()  # a wall down or the roof gone: the rest of the house goes dark
	if not quiet:
		world.fx_event([Fx.DEBRIS, position + Vector3(0, 1.0, 0), _main_color(), 14])
	# (a house's walls are built in lengths of under 3 m, each one a wall that
	# comes down in its own heap; anything else that small isn't worth one)
	if not quiet and (size.x > 3.0 or (skind == StructureKind.HOUSE_WALL and size.x > 1.5)) and skind in [StructureKind.HOUSE_WALL, StructureKind.TALL_WALL, StructureKind.BARRACKS, StructureKind.FACTORY, StructureKind.RESEARCH, StructureKind.CONCRETE_WALL, StructureKind.MEDIC_TENT, StructureKind.CHURCH]:
		if skind != StructureKind.MEDIC_TENT:
			# (masonry doesn't go up in a flash when it falls: it comes down in
			# a cloud of its own dust)
			# (a house wall's size.y names its colours: it's a storey high)
			_collapse_dust(Vector3(size.x, 3.0 if skind == StructureKind.HOUSE_WALL else _vis_height(), size.z) * 0.5)
		var rub := Vector3(size.x * 0.8, _rubble_of(), 1.6 if size.z < 2.0 else size.z * 0.6)
		world.call_deferred("spawn", "structure", {"skind": "rubble", "pos": position, "yaw": yaw, "size": rub})
	if team >= 0 and is_player_building():
		world.send_msg(team, "alert", "%s destroyed at %s." % [display_name(), Defs.grid_ref(position)], position)
	if skind == StructureKind.HOUSE_WALL:
		_bring_down_floors()
	world.despawn(self)


## A house wall knocked out brings down the storey drawn over it, and the
## roof that carries it, rather than leave them standing on air.
func _bring_down_floors(rammed := false) -> void:
	for st: Structure in world.structures_near(position, 16.0):
		if st.gone or st.skind != StructureKind.ROOF:
			continue
		var half := Vector2(st.size.x * 0.5 + 0.3, st.size.z * 0.5 + 0.3)
		if not Defs.point_in_obb(Vector2(position.x, position.z), Vector2(st.position.x, st.position.z), half, st.yaw):
			continue
		if rammed or st.size.y > BuildingStoreys.GROUND + 0.5 or st._walls_gone(half):
			st.call_deferred("_fall_in", rammed)


## (server, a single storey's roof) Another of the walls under it is down:
## with a third of them gone it has too little left to stand on, and falls in.
var _walls_lost := 0
var _walls_had := 0


func _walls_gone(half: Vector2) -> bool:
	if _walls_had == 0:
		for w: Structure in world.structures_near(position, maxf(size.x, size.z)):
			if w.skind == StructureKind.HOUSE_WALL and not w.gone and Defs.point_in_obb(Vector2(w.position.x, w.position.z), Vector2(position.x, position.z), half, yaw):
				_walls_had += 1
	_walls_lost += 1
	return _walls_lost >= maxi(3, ceili(_walls_had * 0.34))


## A roof (and the storey under it) falling in: the debris, and it's gone.
func _fall_in(rammed := false) -> void:
	if gone:
		return
	world.stat("storey_fell")
	world.fx_event([Fx.DEBRIS, position + Vector3(0, size.y * 0.5, 0), _main_color(), 18])
	if rammed:
		world.fx_event([Fx.SOUND, "thud", position])
	# the floors and the roof crash down inside the walls, and the dust of it
	# all boils up out of the shell
	_collapse_dust(Vector3(size.x * 0.5, size.y * 0.5, size.z * 0.5))
	world.despawn(self)


## The dust of it coming down (Fx.COLLAPSE), from the middle of the box
## `half` (half extents) it filled.
func _collapse_dust(half: Vector3) -> void:
	world.stat("collapse_dust")
	world.fx_event([Fx.COLLAPSE, position + Vector3(0, half.y, 0), half, yaw, _main_color()])


## The storeys under the roof of a house that has them (its eaves above the
## ground floor's: one, or two over a shop in the middle of town): see
## BuildingStoreys. From a stream of its own, so the roof on it is as it would
## be on one storey.
func _storey_model(rng: RandomNumberGenerator) -> void:
	var ci: int = variant / 2
	var material := BuildingMaterials.house(ci)
	var wall_col := BuildingMaterials.house_color(ci, HOUSE_COLORS[ci % HOUSE_COLORS.size()])
	var up := RandomNumberGenerator.new()
	up.seed = rng.seed ^ 0x5702e7
	var k := _kit(up)
	k.sink.cast_all = true
	# (its lamps out with the rest of the house's when it goes dark; a floor
	# at a time, the first as it would be with no more over it)
	var floors := maxi(1, roundi((size.y - BuildingStoreys.GROUND) / BuildingStoreys.STOREY))
	var y := BuildingStoreys.GROUND
	for i in floors:
		var top := size.y if i == floors - 1 else y + BuildingStoreys.STOREY
		if BuildingStoreys.upper(k, size.x, size.z, y, top, material, wall_col, HOUSE_TRIMS[ci % HOUSE_TRIMS.size()], up, not dark, party):
			_lit_glass = true
		y = top


## Builders and repairers call this. amount = work-seconds.
func add_work(amount: float) -> bool:
	var old_depth := trench_depth() if skind == StructureKind.TRENCH else 0.0
	if gone or amount <= 0.0:
		return false
	if not built:
		var t: float = Defs.BUILDINGS[skind].time if Defs.BUILDINGS.has(skind) else 10.0
		if skind == StructureKind.BRIDGE:
			t = Defs.BUILDINGS.field_bridge.time
		if skind == StructureKind.TRENCH:
			t *= maxf(0.25, size.x / 6.0)
			if world.terrain.base[world.terrain.idx_of(position)] == TerrainMap.ROAD:
				t *= 1.5  # compacted roadbeds take longer to break up
		progress = minf(1.0, progress + amount / t)
		hp = maxf(hp, max_hp * progress)
		net_dirty = true
		if progress >= 1.0:
			_complete()
		_trench_changed(old_depth)
		if skind == StructureKind.BRIDGE:
			_bridge_check()
		return true
	if burn > 0.0:
		fuel -= amount * 4.0  # engineers beat the flames out before they patch anything up
	if hp < max_hp:
		var t2: float = Defs.BUILDINGS[skind].time if Defs.BUILDINGS.has(skind) else 20.0
		if skind == StructureKind.BRIDGE:
			t2 = BridgeModels.repair_time(variant, size.z) / 0.8
		hp = minf(max_hp, hp + amount * max_hp / (t2 * 0.8))
		net_dirty = true
		_trench_changed(old_depth)
		if skind == StructureKind.BRIDGE:
			if wrecked and hp >= max_hp:
				_bridge_up()
			return true
		if skind == StructureKind.FOB and wrecked and raze > 0.0:
			# (the rubble is cleared back as fast as the walls go up again)
			raze = maxf(0.0, raze - amount * 2.0 / (t2 * 0.8))
		if wrecked and hp >= max_hp * 0.5:
			wrecked = false
			raze = 0.0
			world.send_msg(team, "info", "FOB %s is back in action." % sname, position)
			world.rules.on_fob_changed(team)
		return true
	return false


func needs_work() -> bool:
	if skind == StructureKind.STONE_FORD:
		return not built
	if skind == StructureKind.BRIDGE:
		return not built or wrecked  # (a standing bridge carries on, scarred; a fallen one is a job)
	return not built or hp < max_hp - 1.0


func _complete() -> void:
	world.stat("built")
	world.stat("built_" + skind)
	built = true
	world.terrain.structure_changed(self, true)
	progress = 1.0
	hp = max_hp
	net_dirty = true
	_make_body()
	world.push_props(self, {"built": true, "progress": 1.0})
	world.rules.on_built(self)
	if skind == StructureKind.BRIDGE:
		_bridge_check()
	if skind == StructureKind.STONE_FORD:
		# (anybody's to use once it's down: nothing of it to hold or knock down)
		team = -1
		net_dirty = true
		world.send_msg(-1, "info", "A stone ford is laid at %s." % Defs.grid_ref(position), position)
		_ford_check()
	if world.has_view:
		_update_visual()


# --- stone fords ---------------------------------------------------------------------
#
# Engineers pave a natural ford (Defs "stone_ford"): quarry stone tipped into
# the river where it's shallow enough to wade and graded into a firm bed, an
# apron of it up each bank where the wheels churn. The water stays (men
# still wade it), but nothing bogs down on the bottom any more, so vehicles
# cross at nearly their pace on the road: the Irish bridge of a farm track,
# or an assault force's own hard crossing. Stone tipped in the river can't be
# blown away, so it's anybody's once it's down.

## Whether this ford's bed is marked on the ground (TerrainMap.ford).
var _ford_laid := false


## (every peer) A finished stone ford marks the cells under it as paved, the
## same everywhere, from its replicated place and size: the routes and the
## going there change with them.
func _ford_check() -> void:
	if skind != StructureKind.STONE_FORD or _ford_laid or not built or world == null or world.terrain == null:
		return
	_ford_laid = true
	var tm: TerrainMap = world.terrain
	var cells := PackedInt32Array()
	var ax := Vector2(cos(yaw), -sin(yaw))
	var az := Vector2(sin(yaw), cos(yaw))
	var hx := size.x * 0.5
	var hz := size.z * 0.5
	var r := Vector2(hx, hz).length() + 1.0
	var H := TerrainMap.H
	var n := TerrainMap.N
	for z in range(maxi(0, floori(position.z - r + H)), mini(n - 1, floori(position.z + r + H)) + 1):
		for x in range(maxi(0, floori(position.x - r + H)), mini(n - 1, floori(position.x + r + H)) + 1):
			var d := Vector2(x - H + 0.5 - position.x, z - H + 0.5 - position.z)
			if absf(d.dot(ax)) > hx or absf(d.dot(az)) > hz:
				continue
			var i := z * n + x
			if tm.base[i] == TerrainMap.WATER:
				continue  # (past the ford's edge: deep water stays deep)
			tm.ford[i] = 1
			cells.append(i)
	tm.refresh_cells(cells)
	tm.version += 1
	world.stat("ford_paved")


## (view) The ford's stones: blocks of quarry stone packed across the bed and
## up the aprons, their tops graded level just under the water, a ragged
## edge of bigger ones up- and downstream holding the rest in place.
func _ford_model(rng: RandomNumberGenerator) -> void:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = Res.box(Vector3.ONE)
	var xfs: Array[Transform3D] = []
	var cols: Array[Color] = []
	var hx := size.x * 0.5
	var hz := size.z * 0.5
	var top := WaterMap.LEVEL - 0.12  # (graded just under the surface)
	var b := Basis(Vector3.UP, yaw)
	var z := -hz
	while z <= hz:
		var x := -hx
		while x <= hx:
			var edge := absf(x) > hx - 0.9
			var s := rng.randf_range(0.45, 0.75) * (1.35 if edge else 1.0)
			var lp := Vector3(x + rng.randf_range(-0.12, 0.12), 0.0, z + rng.randf_range(-0.12, 0.12))
			var wp := position + b * lp
			var gy: float = world.ground_y(wp) if world != null else position.y
			# (on the bed a stone's top is the graded level; up the bank, it
			# sits on the ground)
			var cy := maxf(gy, minf(top, gy + s)) - s * 0.5 + (0.1 if edge else 0.0)
			var orient := Basis.from_euler(Vector3(rng.randf_range(-0.25, 0.25), rng.randf() * TAU, rng.randf_range(-0.25, 0.25))).scaled(Vector3(s, s * 0.7, s * rng.randf_range(0.8, 1.2)))
			xfs.append(Transform3D(orient, Vector3(lp.x, cy - position.y, lp.z)))
			var g := rng.randf_range(0.28, 0.5)
			cols.append(Color(g, g * rng.randf_range(0.93, 1.0), g * rng.randf_range(0.85, 0.97)))
			x += 0.55
		z += 0.55
	mm.instance_count = xfs.size()
	for i in xfs.size():
		mm.set_instance_transform(i, xfs[i])
		mm.set_instance_color(i, cols[i])
	mm.custom_aabb = Structure.bounds_of(mm.mesh, xfs)
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.roughness = 0.95
	mi.material_override = mat
	# (stone under a few inches of water: lost in the river's own colour from
	# a few hundred metres, and casting nothing worth a shadow)
	mi.visibility_range_end = 300.0
	mi.visibility_range_end_margin = 30.0
	mi.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	model.add_child(mi)


# --- bridges: brought down, mended, thrown across -------------------------------------
#
# A bridge that takes enough shells or bombs drops its middle spans into the
# river: a stub is left out from each bank, and the crossing is gone until
# engineers mend it, working from the banks (any side's engineers: a bridge
# is nobody's). A side's engineers can also throw a field bridge across a
# river (Defs "field_bridge"), launched from one bank until it reaches the
# other. What a man or a vehicle can cross is the deck on the water map
# (WaterMap.deck), which every peer lays or lifts for itself as the bridge's
# state comes to it (_sync_deck).

## Less than this in one hit (a rifle round, a grenade) only chips the stone.
const BRIDGE_SCRATCH := 25.0
## The bridge's stage as its deck and model show it: 0 standing, 1 down (its
## middle in the river), 2 not across yet; -1 before it's spawned.
var _bridge_stage := -1
## The stage the water map's deck shows (_sync_deck).
var _deck_stage := 0
## (view) What the model shows (_bridge_look), so it's built again only when
## that changes: down, mended, or a tenth further across.
var _bridge_shown := -1


func _bridge_look() -> int:
	return _stage_of_bridge() * 100 + (10 if built else clampi(int(progress * 10.0), 0, 9))


func _stage_of_bridge() -> int:
	if variant == BridgeModels.QUAY:
		return 0
	return 2 if not built else (1 if wrecked else 0)


## The deck on the water map made to match the bridge (on every peer). With
## `force`, laid or lifted afresh whatever it was: once a peer has laid out its
## water, which paints every one of the map's own bridges as standing.
func _sync_deck(force := false) -> void:
	if skind != StructureKind.BRIDGE or variant == BridgeModels.QUAY or world == null or world.water == null:
		return
	var want := _stage_of_bridge()
	if want == _deck_stage and not force:
		return
	var w: WaterMap = world.water
	if w.deck.is_empty():
		return  # (a peer still to lay out its water: it comes back here when it has)
	_deck_stage = want
	var half := Vector2(size.x * 0.5, size.z * 0.5)
	if want == 2:
		w.set_deck(position, half, yaw, false)
	else:
		w.set_deck(position, half, yaw, true)
		if want == 1:
			w.set_deck(position, Vector2(half.x, size.z * BridgeModels.GAP), yaw, false)
	if OS.has_environment("FL_DEBUG_BRIDGE"):
		print("BRIDGE %s eid=%d stage=%d deck=%s t=%.1f" % ["host" if srv else "client", eid, want, deck_line(), world.time])


## (diagnostics, tests) The deck along the bridge's middle line, a metre at a
## time from its -z end: "#" where the water map has a deck, "." where not.
func deck_line() -> String:
	var out := ""
	var b := Basis(Vector3.UP, yaw)
	for i in int(size.z):
		out += "#" if world.water.on_deck(position + b * Vector3(0, 0, i + 0.5 - size.z * 0.5)) else "."
	return out


## (every peer) Whatever about the bridge has changed since it was last looked
## at: its parts (what's solid, what's cover), its deck, its model.
func _bridge_check() -> void:
	if _bridge_stage < 0:
		return
	var stage := _stage_of_bridge()
	if stage != _bridge_stage:
		_bridge_stage = stage
		if world.nav:
			world.nav.remove_structure(self)
		_define_parts()
		if world.nav:
			world.nav.add_structure(self)
		if body:
			remove_child(body)
			body.queue_free()
			body = null
		if built and (srv or (world.has_view and view_active)):
			_make_body()
		_sync_deck()
		world.terrain.structure_changed(self, true)
		_compute_cover_pts()
		if srv and stage != 0:
			_reroute()
	if world.has_view and model != null and _bridge_look() != _bridge_shown:
		_rebuild_model()


## (server) Brought down: the middle spans drop into the river, and whatever
## was on them goes in too.
func _bridge_down() -> void:
	wrecked = true
	charge = 0.0
	armed = false
	net_dirty = true
	hp = 0.0
	world.stat("bridge_down")
	var b := Basis(Vector3.UP, yaw)
	var gap := size.z * BridgeModels.GAP
	var col := BridgeModels.color_of(variant)
	for k: float in [-0.6, 0.0, 0.6]:
		world.fx_event([Fx.DEBRIS, position + b * Vector3(0, 0.6, k * gap), col, 14])
	world.fx_event([Fx.COLLAPSE, position, Vector3(size.x * 0.5, 1.5, gap), yaw, col])
	# who was on the spans that fell: the men go into the water with them (and
	# swim for the bank: Soldier._alive), a vehicle goes to the bottom
	var inv := b.inverse()
	var fell := func(p: Vector3) -> bool:
		var l := inv * (p - position)
		return absf(l.x) < size.x * 0.5 + 0.3 and absf(l.z) < gap + 0.5
	for s: Soldier in world.soldiers_near(position, gap + size.x):
		if s.life == Soldier.Life.ALIVE or s.life == Soldier.Life.DOWNED:
			if fell.call(s.position):
				s.take_damage(world.rng.randf_range(25.0, 60.0), null, Vector3.DOWN, "explosion")
	for v: Vehicle in world.vehicles_near(position, gap + size.x):
		if not v.gone and not v.is_air() and not v.is_boat() and fell.call(v.position):
			v.into_river()
	world.send_msg(-1, "alert", "The %s at %s is down." % [display_name().to_lower(), Defs.grid_ref(position)], position)
	_bridge_check()


## (server) Engineers blowing the bridge: how far their charges are laid (0 to
## 1), whose they are, and the seconds left on the fuse once they're all set
## (-1: not lit).
var charge := 0.0
var charge_team := -1
var fuse_t := -1.0
## The charges are all set but held, wired to fire when the enemy comes (a
## reserved demolition: fire_charges).
var armed := false
## The fuse: long enough for the men who lit it to get off the spans.
const FUSE := 10.0
## Held charges fired from the bank: no one's out there to get clear.
const FIRE_DELAY := 2.0
## (client) The bridge is rigged by our side: only the side that rigged it is
## told (write_state).
var _armed_seen := false
## (server) How long another side's engineers have been out on the spans
## cutting the charges away, and when they were last looked for.
var _cut_t := 0.0
var _cut_look := 0.0
## Seconds an engineer on the deck takes to find the charges and cut their
## leads: wire and fuse cord cut with pliers, the packs levered off the
## girders into the river.
const CUT_TIME := 4.0


## Is this bridge rigged to blow by side `t`, waiting for the word?
func armed_for(t: int) -> bool:
	if srv:
		return armed and charge_team == t and fuse_t < 0.0
	return _armed_seen and t == world.local_team


## Can engineers blow this bridge? A standing one (a quay is the harbour wall).
func can_demolish() -> bool:
	return skind == StructureKind.BRIDGE and built and not wrecked and not gone and variant != BridgeModels.QUAY


## (server) An engineer's work laying charges on the bridge. Another side's
## half-laid charges are pulled off first (they're found, and cut away).
## When they're all set the fuse is lit, unless they're to be held for the
## enemy (`hold`): then they're armed, to fire on the word (fire_charges).
## True while there's more to lay.
func add_charge(amount: float, by_team: int, hold := false) -> bool:
	if not can_demolish() or fuse_t >= 0.0 or (armed and charge_team == by_team):
		return false
	if by_team != charge_team:
		charge = 0.0
		armed = false
		charge_team = by_team
	charge = minf(1.0, charge + amount / BridgeModels.charge_time(variant))
	if charge < 1.0:
		return true
	if hold:
		armed = true
		world.stat("bridge_rigged")
		world.send_msg(by_team, "info", "The %s at %s is rigged to blow." % [display_name().to_lower(), Defs.grid_ref(position)], position)
		return false
	fuse_t = FUSE
	world.stat("bridge_charged")
	world.send_msg(by_team, "info", "Charges set on the %s at %s. Firing in %d seconds." % [display_name().to_lower(), Defs.grid_ref(position), int(FUSE)], position)
	return false


## (server) The held charges fired: the bridge goes in a moment.
func fire_charges(by_team: int) -> bool:
	if not armed or charge_team != by_team or fuse_t >= 0.0 or not can_demolish():
		return false
	armed = false
	fuse_t = FIRE_DELAY
	world.stat("bridge_fired")
	return true


## (server) The fuse burning down, and the charges going off.
func _fuse_tick(dt: float) -> void:
	if charge > 0.0 and charge_team >= 0:
		_cut_tick(dt)
	if fuse_t < 0.0:
		return
	if not can_demolish():
		fuse_t = -1.0  # (brought down some other way first)
		charge = 0.0
		armed = false
		return
	fuse_t -= dt
	if fuse_t > 0.0:
		return
	fuse_t = -1.0
	charge = 0.0
	world.stat("bridge_demolished")
	_bridge_down()
	# the charges on the piers under the middle spans: their blast and their
	# splinters, for whoever was still out there
	var b := Basis(Vector3.UP, yaw)
	var gap := size.z * BridgeModels.GAP
	for k: float in [-0.5, 0.5]:
		world.combat.explode(position + b * Vector3(0, 0.3, k * gap), {"dmg": 140.0, "radius": 5.0, "size": 1.6, "team": -1})


## (server) The other side's engineers out on a bridge with charges on it,
## laid or being laid: they find them and cut them away, the way the men who
## rushed the Remagen bridge went under the deck with pliers for the firing
## leads. Anyone can see charges strapped under a deck from on it; it takes an
## engineer to know which wire to cut. A lit fuse can be beaten the same way
## if he's out there in time.
func _cut_tick(dt: float) -> void:
	_cut_look -= dt
	if _cut_look > 0.0:
		return
	var step := 0.5 - _cut_look
	_cut_look = 0.5
	var cutter: Soldier = null
	var inv := Basis(Vector3.UP, yaw).inverse()
	for s: Soldier in world.soldiers_near(position, size.z * 0.5 + 2.0):
		if s.life != Soldier.Life.ALIVE or s.team < 0 or s.team == charge_team or s.riding != null \
				or not s.udef.get("engineer", false):
			continue
		var l := inv * (s.position - position)
		if absf(l.x) < size.x * 0.5 + 0.5 and absf(l.z) < size.z * 0.5:
			cutter = s
			break
	if cutter == null:
		_cut_t = 0.0
		return
	_cut_t += step
	if _cut_t < CUT_TIME:
		return
	var what := display_name().to_lower()
	var at := Defs.grid_ref(position)
	world.stat("bridge_charges_cut")
	world.send_msg(cutter.team, "info", "Our engineers cut the charges off the %s at %s." % [what, at], position)
	world.send_msg(charge_team, "alert", "The enemy have cut our charges on the %s at %s." % [what, at], position)
	cutter.say("Leads cut! Bridge is safe!", true)
	charge = 0.0
	charge_team = -1
	armed = false
	fuse_t = -1.0
	_cut_t = 0.0


## Where an engineer lays his charges: on the deck over the middle spans, on
## the side he comes from.
func charge_spot(from: Vector3, rng: RandomNumberGenerator) -> Vector3:
	var b := Basis(Vector3.UP, yaw)
	var end := 1.0 if (b * Vector3(0, 0, 1)).dot(from - position) > 0.0 else -1.0
	var gap := size.z * BridgeModels.GAP
	return position + b * Vector3(rng.randf_range(-0.3, 0.3) * size.x, 0, end * rng.randf_range(0.3, 0.8) * gap)


## Where the men who set the charges wait for them to go: up the road from the
## end they came from, well clear of the spans.
func charge_cover(from: Vector3) -> Vector3:
	var b := Basis(Vector3.UP, yaw)
	var end := 1.0 if (b * Vector3(0, 0, 1)).dot(from - position) > 0.0 else -1.0
	return world.nav.nearest_walkable(position + b * Vector3(0, 0, end * (size.z * 0.5 + 14.0)))


## (server) The bridge is shut (a span down, or not up yet): everyone whose
## route on still runs over its middle plans another now, the way a driver
## told the bridge is out turns off for the next one, rather than driving on
## to the brink and sitting there till he finds out for himself. (Their
## watchdogs would get them there in the end, a few seconds stuck later.)
func _reroute() -> void:
	var inv := Basis(Vector3.UP, yaw).inverse()
	var hx := size.x * 0.5 + 1.0
	var hz := size.z * BridgeModels.GAP + 1.0
	var over := func(pts: PackedVector3Array, from: int) -> bool:
		for i in range(maxi(from - 1, 0), pts.size() - 1):
			var a := inv * (pts[i] - position)
			var d := inv * (pts[i + 1] - position) - a
			# (the leg against the gap's box, in the bridge's own frame)
			var t0 := 0.0
			var t1 := 1.0
			for ax: int in [0, 2]:
				var lo: float = -hx if ax == 0 else -hz
				var hi: float = -lo
				var o: float = a[ax]
				var dd: float = d[ax]
				if absf(dd) < 0.0001:
					if o < lo or o > hi:
						t0 = 2.0
					continue
				var u := (lo - o) / dd
				var v := (hi - o) / dd
				t0 = maxf(t0, minf(u, v))
				t1 = minf(t1, maxf(u, v))
			if t0 <= t1:
				return true
		return false
	for s: Soldier in world.soldiers:
		if s.life != Soldier.Life.ALIVE or s.path_i >= s.path.size() or not over.call(s.path, s.path_i):
			continue
		world.stat("bridge_reroute")
		var g := s.path[s.path.size() - 1]
		s.path = PackedVector3Array()
		s.go_to(g, s.goal_kind, s.move_mode)
	for v: Vehicle in world.vehicles:
		if v.gone or v.is_air() or v.is_boat() or v.path_i >= v.path.size() or not over.call(v.path, v.path_i):
			continue
		world.stat("bridge_reroute")
		v.reroute()


## (server) Mended: the spans are back across.
func _bridge_up() -> void:
	wrecked = false
	hp = max_hp
	net_dirty = true
	world.stat("bridge_repaired")
	world.send_msg(-1, "info", "The %s at %s is open again." % [display_name().to_lower(), Defs.grid_ref(position)], position)
	_bridge_check()


## Where an engineer works on a bridge: on the bank at the end nearest him,
## beside the deck (a fallen span is mended, and a new one launched, from the
## bank).
func bridge_work_spot(from: Vector3, rng: RandomNumberGenerator) -> Vector3:
	var b := Basis(Vector3.UP, yaw)
	var along := b * Vector3(0, 0, 1)
	var end := 1.0 if along.dot(from - position) > 0.0 else -1.0
	if not built:
		end = -1.0  # (a new bridge goes out from the bank it's launched from)
	var p := position + b * Vector3(rng.randf_range(-0.5, 0.5) * size.x, 0, end * (size.z * 0.5 + 1.5))
	return world.nav.nearest_walkable(p)

# --- simulation --------------------------------------------------------------------

func sim(dt: float) -> void:
	if skind == StructureKind.BRIDGE:
		_fuse_tick(dt)
		return
	if (team < 0 and skind != StructureKind.TOWN) or not built:
		return
	_tick_t -= dt
	match skind:
		StructureKind.FOB:
			_fob_tick()
		StructureKind.DEPOT:
			_hq_tick()
		StructureKind.TOWN:
			_town_tick(dt)
		StructureKind.BARRACKS, StructureKind.FACTORY, StructureKind.RESEARCH, StructureKind.HELIPAD, StructureKind.DOCK:
			_prod_tick(dt)
		StructureKind.MEDIC_TENT:
			_tent_tick()
		StructureKind.MG_NEST, StructureKind.WATCHTOWER, StructureKind.HMG_NEST, StructureKind.MORTAR_PIT, StructureKind.AT_POST:
			_mount_tick()
		StructureKind.MINES:
			_mine_tick()
		StructureKind.AMMO_CACHE:
			_cache_tick()


func _fob_tick() -> void:
	if _tick_t > 0.0:
		return
	_tick_t = 0.5
	var counts := [0, 0]
	for s in world.soldiers_near(position, Defs.FOB_RADIUS):
		if s.life == Soldier.Life.ALIVE and s.team >= 0 and s.team <= 1 and not s.is_bearer():
			counts[s.team] += 1
	var enemy := 1 - team
	var old := cap_prog
	if counts[enemy] > 0 and counts[team] == 0:
		# a side's last FOB is its last stand: four times slower to take (and
		# so is a wave defence's HQ, whatever outposts still stand)
		var last: bool = world.rules.fobs(team).size() <= 1 or has_meta("hq")
		if cap_team != enemy:
			cap_team = enemy
			cap_prog = 0.0
			world.send_msg(team, "alert", ("LAST STAND: FOB %s is being captured! Lose it and we lose the battle." if last else "FOB %s is being captured!") % sname, position)
			if last:
				world.fx_event([Fx.SUPPORT, position, 20.0])
		cap_prog += (2.0 + minf(counts[enemy], 6)) * (0.25 if last else 1.0)
		if cap_prog >= 100.0:
			cap_prog = 0.0
			cap_team = -1
			world.rules.capture_fob(self, enemy)
			return
	elif counts[team] > 0:
		cap_prog = maxf(0.0, cap_prog - 8.0)
	else:
		cap_prog = maxf(0.0, cap_prog - 3.0)
	if cap_prog <= 0.0:
		cap_team = -1
	if cap_prog != old:
		net_dirty = true
	if not wrecked:
		for s in world.soldiers_near(position, Defs.FOB_RADIUS + 2.0):
			if s.team == team and s.life == Soldier.Life.ALIVE:
				s.resupply(0.5)


## A side's headquarters. It can't be knocked down (it's the whole army's
## rear: signals, stores, the staff), but it can be overrun: enemy men in its
## yard while none of ours are left there take it, slowly (Defs.HQ_PACE, a
## last stand's pace and slower still), and a side whose HQ falls has lost
## the battle, however many FOBs it still holds. Any man of ours in the yard
## holds it; the clock runs back while they're there.
func _hq_tick() -> void:
	if _tick_t > 0.0:
		return
	_tick_t = 0.5
	if world.mission != null or world.winner >= 0:
		return
	var counts := [0, 0]
	for s: Soldier in world.soldiers_near(position, Defs.HQ_RADIUS):
		if s.life == Soldier.Life.ALIVE and s.team >= 0 and s.team <= 1 and not s.is_bearer():
			counts[s.team] += 1
	var enemy := 1 - team
	var old := cap_prog
	if counts[enemy] > 0 and counts[team] == 0:
		if cap_team != enemy:
			cap_team = enemy
			cap_prog = 0.0
			world.stat("hq_capture_started")
			world.send_msg(team, "alert", "LAST STAND: the enemy is in our HQ! Lose it and we lose the battle.", position)
			world.send_msg(enemy, "info", "We're taking the enemy HQ: hold the yard and the battle is ours.", position)
			world.fx_event([Fx.SUPPORT, position, 20.0])
		cap_prog += (2.0 + minf(counts[enemy], 6)) * Defs.HQ_PACE
		if cap_prog >= 100.0:
			cap_prog = 100.0
			net_dirty = true
			world.rules.capture_hq(self, enemy)
			return
	elif counts[team] > 0:
		cap_prog = maxf(0.0, cap_prog - 8.0)
	else:
		cap_prog = maxf(0.0, cap_prog - 3.0)
	if cap_prog <= 0.0:
		cap_team = -1
	if cap_prog != old:
		net_dirty = true


## (server) A wrecked FOB shelled on: what's left of it is being flattened.
## Enough of that and there's nothing left to repair or to take: it's gone,
## so armour alone can finish a base off once it's been knocked out (men on
## the ground can still take it instead, as long as it stands).
func _raze_hit(amount: float, src: Variant) -> void:
	if not built or team < 0:
		return
	if world.battle:
		world.battle.structure_hit(self, src)
	var was := raze
	raze = minf(1.0, raze + amount / Defs.FOB_RAZE_HP)
	net_dirty = true
	if was <= 0.0 or world.time > _alert_t:
		_alert_t = world.time + 25.0
		world.send_msg(team, "alert", "The ruins of FOB %s are being razed at %s! Repair it before nothing is left." % [sname, Defs.grid_ref(position)], position)
	if raze >= 1.0:
		_razed()


## (server) Razed: the ruin comes down in a heap of rubble, its dump with it,
## and the FOB is no more - its side has lost it as surely as if it were taken.
func _razed() -> void:
	var old := team
	world.stat("fob_razed")
	world.fx_event([Fx.DEBRIS, position + Vector3(0, 1.0, 0), _main_color(), 18])
	_collapse_dust(Vector3(size.x, _vis_height(), size.z) * 0.5)
	world.call_deferred("spawn", "structure", {"skind": "rubble", "pos": position, "yaw": yaw, "size": Vector3(size.x * 0.8, 0.0, size.z * 0.6)})
	world.despawn(self)
	world.rules.fob_razed(self, old)


## A town or village. Whoever has men on its ground while the other side has
## none takes it - a squad holding a village for half a minute, the town for
## nearer a minute; both there, nobody gains; the holder's men there win it
## back. Whoever holds it draws supply from it into the dump for the trucks
## to take away - less the more of it lies in ruins - and their men round the
## dump fill their pouches from it.
func _town_tick(dt: float) -> void:
	var k := clampi(variant, 0, 1)
	if team >= 0:
		var full := float(Defs.TOWN_STOCK[k])
		if supply < full:
			var was := int(supply)
			supply = minf(full, supply + float(Defs.TOWN_YIELD[k]) / 60.0 * dt * town_yield_factor())
			if int(supply) != was:
				net_dirty = true
	if _tick_t > 0.0:
		return
	_tick_t = 0.5
	_house_t -= 0.5
	if _house_t <= 0.0:
		_house_t = 10.0
		_count_houses()
	var counts := [0, 0]
	for s in world.soldiers_near(zone_c, zone_r):
		if s.life == Soldier.Life.ALIVE and s.team >= 0 and s.team <= 1 and not s.is_bearer():
			counts[s.team] += 1
	var old := cap_prog
	var taker := -1
	for t in 2:
		if counts[t] > 0 and counts[1 - t] == 0 and team != t:
			taker = t
	if taker >= 0:
		if cap_team != taker:
			cap_team = taker
			cap_prog = 0.0
			if team >= 0 and world.time > _alert_t:
				_alert_t = world.time + 30.0
				world.send_msg(team, "alert", "%s is being taken! The enemy is in the %s." % [sname, "town" if k == 1 else "village"], zone_c)
		cap_prog += (0.8 + minf(counts[taker], 8) * 0.45) * float(Defs.TOWN_PACE[k]) * 0.5
		if cap_prog >= 100.0:
			cap_prog = 0.0
			cap_team = -1
			world.rules.capture_town(self, taker)
			return
	elif counts[0] == 0 or counts[1] == 0:
		cap_prog = maxf(0.0, cap_prog - (4.0 if team >= 0 and counts[team] > 0 else 1.5))
	if cap_prog <= 0.0:
		cap_team = -1
	if cap_prog != old:
		net_dirty = true
	if team >= 0:
		for s in world.soldiers_near(position, 9.0):
			if s.team == team and s.life == Soldier.Life.ALIVE:
				s.resupply(0.5)


## How much a town gives for what's left of it: a third of its worth from the
## ruins alone, the rest from the houses still standing.
func town_yield_factor() -> float:
	return 0.35 + 0.65 * intact


## Supply a minute the place gives its holder now.
func town_rate() -> float:
	return float(Defs.TOWN_YIELD[clampi(variant, 0, 1)]) * town_yield_factor()


func _count_houses() -> void:
	var n := 0
	for st in world.structures_near(zone_c, zone_r):
		if st.skind == StructureKind.ROOF and Defs.flat(st.position - zone_c).length() <= zone_r:
			n += 1
	if houses0 < 0:
		houses0 = n
	var f := clampf(float(n) / float(houses0), 0.0, 1.0) if houses0 > 0 else 1.0
	if absf(f - intact) > 0.003:
		intact = f
		net_dirty = true


func queue_item(peer: int, item: String) -> void:
	if not built or skind == StructureKind.RESEARCH:
		return
	var prods: Array = Defs.BUILDINGS[skind].produces[team]
	if not item in prods or queue.size() >= 6:
		return
	var def: Dictionary = Defs.SQUADS[item] if Defs.SQUADS.has(item) else Defs.VEHICLES[item]
	var need := world.rules.tier_needed(team, item)
	if need != "":
		world.rules.notify(peer, team, "%s needs research first: %s." % [def.name, need])
		return
	if not world.rules.spend(team, position, def.cost):
		world.rules.notify(peer, team, "Not enough supply at a nearby FOB for %s (%d)." % [def.name, def.cost])
		return
	world.battle.spent(peer, team, def.cost)
	queue.append({"item": item, "t": float(def.time), "total": float(def.time), "owner": peer, "cost": def.cost})
	_queue_changed()


func queue_research(peer: int, item: String) -> void:
	if not built or skind != StructureKind.RESEARCH or not Defs.UPGRADES.has(item):
		return
	var def: Dictionary = Defs.UPGRADES[item]
	if not team in def.teams or world.rules.has_upgrade(team, item) or queue.size() >= 4:
		return
	for rq in Defs.requires_of(item):
		if not world.rules.has_upgrade(team, String(rq)):
			world.rules.notify(peer, team, "%s needs %s first." % [def.name, Defs.item_name(String(rq))])
			return
	for q in queue:
		if q.item == item:
			return
	if not world.rules.spend(team, position, def.cost):
		world.rules.notify(peer, team, "Not enough supply for %s (%d)." % [def.name, def.cost])
		return
	world.battle.spent(peer, team, def.cost)
	queue.append({"item": item, "t": float(def.time), "total": float(def.time), "owner": peer, "cost": def.cost})
	_queue_changed()


func cancel_last(_peer: int) -> void:
	if queue.is_empty():
		return
	var q: Dictionary = queue.pop_back()
	world.rules.refund(team, position, int(q.cost))
	world.battle.spent(int(q.owner), team, -int(q.cost))
	_queue_changed()


func _queue_changed() -> void:
	queue_items = []
	for q in queue:
		queue_items.append(q.item)
	net_dirty = true
	world.push_props(self, {"queue": queue_items})


func _prod_tick(dt: float) -> void:
	if queue.is_empty():
		if queue_frac != 0.0:
			queue_frac = 0.0
			net_dirty = true
		return
	var q: Dictionary = queue[0]
	if skind != StructureKind.RESEARCH:
		var capn := 0
		if Defs.SQUADS.has(q.item):
			capn = (Defs.SQUADS[q.item].members as Array).size()
		else:
			capn = int(Defs.VEHICLES[q.item].cap)
		if not world.rules.has_cap(team, capn):
			if prod_status != "cap":
				prod_status = "cap"
				world.rules.notify(int(q.owner), team, "Unit cap reached. Build another FOB to raise it.")
			return
	prod_status = ""
	q.t -= dt
	var f: float = 1.0 - q.t / q.total
	if absf(f - queue_frac) > 0.02:
		queue_frac = f
		net_dirty = true
	if q.t > 0.0:
		return
	queue.pop_front()
	_queue_changed()
	# (ordered by someone who has since left: whoever took over their forces
	# gets it, and it goes back to them if they rejoin)
	var by := int(q.owner)
	var owner_id := world.acting_owner(by, team)
	world.battle.fielded(owner_id, team, String(q.item))
	if skind == StructureKind.RESEARCH:
		world.rules.apply_upgrade(team, String(q.item))
		return
	var dest := rally if rally != Vector3.INF else exit_pos() + front_dir() * 8.0
	if Defs.SQUADS.has(q.item):
		world.hold_for(by, world.rules.spawn_squad(String(q.item), team, owner_id, exit_pos(), dest))
	else:
		var heli: bool = Defs.VEHICLES.has(q.item) and Defs.VEHICLES[q.item].get("air", false)
		var spawn_at: Vector3 = position if heli else world.nav.nearest_walkable(exit_pos() + front_dir() * 2.0, true)
		if String(Defs.VEHICLES.get(q.item, {}).get("base", "")) == "boat":
			# off the end of the jetty
			spawn_at = world.nav.nearest_boat(position + front_dir() * (size.z * 0.5 + 16.0), 50.0)
			if spawn_at == Vector3.INF:
				spawn_at = position + front_dir() * (size.z * 0.5 + 16.0)
			dest = rally if rally != Vector3.INF else spawn_at + front_dir() * 14.0
		var v = world.spawn("vehicle", {"vkind": q.item, "team": team, "owner": owner_id, "pos": spawn_at, "yaw": yaw})
		if heli:
			v.heli_home = self
			if not v.vdef.get("supply", false):
				v.embark_new_squad()  # a troop helicopter comes with its section aboard
			if v.base() == "uav":
				v.order_move(dest)
		else:
			v.embark_new_squad()
			v.order_move(dest)
		world.hold_for(by, v)
	world.send_msg(team, "info", "%s ready." % Defs.item_name(String(q.item)), null)


func _tent_tick() -> void:
	if _tick_t > 0.0:
		return
	_tick_t = 1.0
	var keep := []
	for b in bearers:
		if is_instance_valid(b) and not b.gone and b.life != Soldier.Life.DEAD and b.team == team:
			keep.append(b)
	bearers = keep
	if bearers.size() < 2:
		bearer_t -= 1.0
		if bearer_t <= 0.0:
			bearer_t = 25.0
			var s: Soldier = world.spawn("soldier", {"utype": "bearer", "team": team, "owner": -1 - team, "pos": exit_pos(), "name": world.rules.random_name(team)})
			s.home = self
			bearers.append(s)
	var idle := []
	for b in bearers:
		if b.life == Soldier.Life.ALIVE and b.task == "":
			idle.append(b)
	if idle.size() >= 2 or (idle.size() == 1 and bearers.size() == 1):
		var cas: Soldier = world.rules.find_casualty(team, position, 120.0)
		if cas:
			var partner: Soldier = idle[1] if idle.size() > 1 else null
			idle[0].start_stretcher(cas, partner, self, true)
			if partner:
				partner.start_stretcher(cas, idle[0], self, false)
			cas.stretcher_claimed = true


func _mount_tick() -> void:
	if _tick_t > 0.0:
		return
	_tick_t = 0.7
	if gunner and (gunner.gone or gunner.life != Soldier.Life.ALIVE or gunner.task != SoldierTask.MAN or gunner.task_ent != self):
		gunner = null
	if gunner == null:
		var best: Soldier = null
		var bd := 6.5
		var pref := mount_pref()
		for s in world.soldiers_near(position, 6.5):
			if s.team != team or s.life != Soldier.Life.ALIVE or s.task != "" or s.is_bearer() or s.is_moving():
				continue
			var d: float = Defs.flat(s.position - position).length() - (4.0 if s.utype in pref else 0.0)
			if d < bd:
				bd = d
				best = s
		if best:
			best.start_man(self)
			gunner = best
	var up: bool = skind == StructureKind.WATCHTOWER and gunner != null and gunner.task_phase == 2
	if up != manned:
		manned = up
		net_dirty = true
		if up:
			world.stat("tower_manned")


func _mine_tick() -> void:
	if _tick_t > 0.0:
		return
	_tick_t = 0.2
	for u in world.units_near(position, 2.6):
		if u.team == team or u.team < 0:
			continue
		if u is Soldier and u.life != Soldier.Life.ALIVE:
			continue
		var at := u is Vehicle
		world.combat.explode(position + Vector3(0, 0.2, 0), {"dmg": 150.0, "radius": 4.0, "fling": 9.0, "at": 520.0 if at else 0.0, "team": team, "src": null, "by": owner_peer, "track": 0.85, "size": 1.0})
		world.despawn(self)
		return


## An ammo cache: every man of its side round it tops up his pouches -
## magazines, grenades, rockets, mortar bombs - till it's empty, and then
## there's nothing left of it but the pallets.
func _cache_tick() -> void:
	if _tick_t > 0.0:
		return
	_tick_t = 0.5
	var was := int(supply)
	for s in world.soldiers_near(position, CACHE_REACH):
		if s.team != team or s.life != Soldier.Life.ALIVE or s.is_bearer():
			continue
		if s.ammo_fraction() >= 0.98 and s.frags >= int(s.udef.frags):
			continue
		s.resupply(0.5)
		supply -= 0.5
		world.stat("cache_draw")
	if int(supply) != was:
		net_dirty = true
	if supply <= 0.0:
		supply = 0.0
		world.send_msg(team, "info", "The ammo cache at %s is empty." % Defs.grid_ref(position), position)
		world.stat("cache_empty")
		world.despawn(self)


## Hit hard enough to wreck it, the stores go up: a blast, then rounds and
## grenades cooking off in all directions for a while.
func _cook_off() -> void:
	var left := clampf(supply / CACHE_STOCK, 0.2, 1.0)
	var at := position + Vector3(0, 0.6, 0)
	world.stat("cache_cook_off")
	var w := world
	# (once it's gone: the blast mustn't find the cache it came from)
	for i in int(4 + 5 * left):
		var big := i == 0
		var p := at if big else at + Vector3(w.rng.randf_range(-1.5, 1.5), 0.0, w.rng.randf_range(-1.5, 1.5))
		var d := {"dmg": 90.0 * left + 40.0, "radius": 4.0 + 2.0 * left, "fling": 8.0, "at": 60.0, "src": null, "size": 1.2 + left} if big \
			else {"dmg": 35.0, "radius": 2.5, "fling": 4.0, "src": null, "size": 0.5}
		w.get_tree().create_timer(0.05 if big else 0.5 + i * w.rng.randf_range(0.35, 0.9), false).timeout.connect(func() -> void:
			if is_instance_valid(w) and w.combat:
				w.combat.explode(p, d))


# --- replication ------------------------------------------------------------------

func write_state(b: StreamPeerBuffer) -> void:
	b.put_u16(roundi(clampf(hp / maxf(1.0, max_hp), 0.0, 1.0) * 65535.0))
	b.put_u8(roundi(progress * 255.0))
	b.put_8(team)
	b.put_u8(int(clampf(cap_prog, 0.0, 100.0)))
	b.put_8(cap_team)
	var private: bool = world.writing_view >= 0 and world.writing_view != team and team >= 0
	b.put_u16(0 if private else int(clampf(supply, 0.0, 65535.0)))
	# (64: rigged to blow by the side this goes to, and only that side)
	var rigged: bool = armed and fuse_t < 0.0 and (world.writing_view < 0 or world.writing_view == charge_team)
	b.put_u8((1 if built else 0) | (2 if wrecked else 0) | (4 if prod_status == "cap" else 0) | (8 if door_shut else 0) | (16 if _door_kicked else 0) | (32 if manned else 0) | (64 if rigged else 0))
	b.put_u8(vis_mask)
	b.put_u8(seen_mask)
	b.put_u8(0 if private else int(clampf(queue_frac, 0.0, 1.0) * 255.0))
	b.put_u8(0 if private else mini(255, inside.size()))
	b.put_u8(int(clampf(burn, 0.0, 1.0) * 255.0))
	if skind == StructureKind.TOWN:
		b.put_u8(int(clampf(intact, 0.0, 1.0) * 255.0))


func read_state(b: StreamPeerBuffer) -> void:
	var old_depth := trench_depth() if skind == StructureKind.TRENCH else 0.0
	hp = b.get_u16() / 65535.0 * max_hp
	progress = b.get_u8() / 255.0
	var t := b.get_8()
	cap_prog = b.get_u8()
	cap_team = b.get_8()
	supply = b.get_u16()
	var f := b.get_u8()
	vis_mask = b.get_u8()
	seen_mask = b.get_u8()
	queue_frac = b.get_u8() / 255.0
	inside_n = b.get_u8()
	var nb := b.get_u8() / 255.0
	if nb != burn:
		if OS.has_environment("FL_DEBUG_FIRE") and (nb <= 0.0) != (burn <= 0.0):
			print("FIRE client %s %d %s" % [skind, eid, "alight" if nb > 0.0 else "out"])
		burn = nb
		_burn_view()
	if skind == StructureKind.TOWN:
		intact = b.get_u8() / 255.0
	var was_built := built
	built = (f & 1) != 0
	wrecked = (f & 2) != 0
	prod_status = "cap" if (f & 4) != 0 else ""
	manned = (f & 32) != 0
	_armed_seen = (f & 64) != 0
	if door_shut and (f & 8) == 0:
		open_door(null, (f & 16) != 0)
	if t != team:
		team = t
		_recolor()
	if was_built != built or not built:
		_update_visual()
	if built and not was_built and not srv and world.has_view and view_active:
		_make_body()
	_trench_changed(old_depth)
	if built != was_built and world.terrain:
		world.terrain.structure_changed(self, true)
	if skind == StructureKind.BRIDGE:
		_bridge_check()
	_ford_check()


# --- visuals -----------------------------------------------------------------------

func _update_wreck_soot() -> void:
	var from := _burn_source if _burn_source.is_finite() else _wreck_engine_deck
	VehicleModels.spread_soot(_wreck_soot, model.to_global(from), world.time - float(wreck_finish.since), _wreck_reach)


func _process(_dt: float) -> void:
	var _t0 := Time.get_ticks_usec()
	_view_process(_dt)
	if world:
		world.vp("structures", _t0)


func _view_process(_dt: float) -> void:
	if not world.has_view or not view_active or model == null:
		return
	_update_turret_pose()
	if recycle_t >= 0.0:
		_sink_view()
	if _wreck_soot and world.time - float(wreck_finish.since) < VehicleModels.BURN_SPREAD:
		_update_wreck_soot()
	if burn > 0.0 or _fire_fx:
		_fire_view(_dt)
	if skind == StructureKind.ROOF:
		_roof_view(_dt)
		return
	if _spin != null:
		_spin.rotation.y = wrapf(_spin.rotation.y + _dt * RADAR_TURN, -PI, PI)
	var v := true
	var lt := world.view_team
	if team >= 0 and lt >= 0 and team != lt:
		v = ((seen_mask >> lt) & 1) == 1
		if skind == StructureKind.MINES:
			v = false
	if v != _vis_cache:
		_vis_cache = v
		visible = v
	if not built:
		_update_visual()
	elif skind in SMOKE_KINDS:
		_damage_view()


## How fast the radar's antenna sweeps round, rad/s (a turn every 6 s).
const RADAR_TURN := TAU / 6.0


var _scaffold: Node3D
const SCAFFOLD_KINDS := ["barracks", "factory", "research", "medic_tent", "fob", "bunker", "helipad", "watchtower", "depot"]


## Construction sites: the building rises out of the ground inside timber
## scaffolding on a dirt foundation; small defences just rise into place.
const SMOKE_KINDS := ["barracks", "factory", "research", "medic_tent", "fob", "bunker", "depot", "helipad", "watchtower"]
var _damage_fx: Node3D
var _dmg_state := 0


## Damaged buildings smoke, badly damaged or wrecked ones thickly. (Flames
## are the fire's own: one that's actually alight burns through Fires, and
## shows it in _burn_view.)
func _damage_view() -> void:
	var f := hp / maxf(1.0, max_hp)
	var st := 0 if f > 0.55 else (1 if f > 0.3 else 2)
	if wrecked:
		st = 2
	if st == _dmg_state:
		return
	_dmg_state = st
	if st > 0 and _damage_fx == null and world.fx and world.fx.vfx:
		_damage_fx = world.fx.vfx.make_burner(1.2 if skind in [StructureKind.FACTORY, StructureKind.BARRACKS, StructureKind.FOB, StructureKind.DEPOT] else 0.8)
		_damage_fx.position = Vector3(foot.x * 0.3, minf(_vis_height() * 0.8, 4.5), -foot.y * 0.2)
		add_child(_damage_fx)
	if _damage_fx:
		world.fx.vfx.set_burning(_damage_fx, 0.0, [0.0, 0.45, 1.0][st])


# --- fire --------------------------------------------------------------------------

## What it burns as (a key of Fires.FUEL), or "" if it won't burn: wood, cloth
## and fuel do; stone, brick, concrete, earth, sandbags and steel don't.
func fire_kind() -> String:
	if burnt or not built or gone:
		return ""
	match skind:
		StructureKind.TREE, StructureKind.CRATES, StructureKind.WATCHTOWER, StructureKind.MEDIC_TENT, StructureKind.BARRACKS:
			return skind
		StructureKind.CAR:
			return "car" if variant < 6 else ""
		StructureKind.WRECK, StructureKind.RUBBLE:
			return "wreck" if variant >= 6 else ""
		StructureKind.LOW_WALL:
			return "hedge" if variant % 3 == 1 else ""
		StructureKind.ROOF:
			if variant % 2 != 0:
				return ""  # flat roofs are concrete
			# pitched roofs are tiles on timber; a church's slate on great oak trusses
			return "church_roof" if BuildingMaterials.house(variant / 2) == "church" else "roof"
		StructureKind.BUNKER:
			return "log_bunker" if team == 1 else ""
		StructureKind.AMMO_CACHE:
			return "crates"  # (and when it's burnt through, it cooks off)
		StructureKind.CAMO_NET, StructureKind.BARRICADE:
			return skind
	return ""


## (server) How hard it's burning now; clients hear of it in the snapshots.
func set_burn(b: float) -> void:
	if int(b * 24.0) != int(burn * 24.0) or (b <= 0.0) != (burn <= 0.0):
		net_dirty = true
	burn = b
	if world.has_view:
		_burn_view()


## (server) The fire has taken it: it falls in, leaving ash and a scorch mark.
func burned_down() -> void:
	if gone:
		return
	var box := _fire_box()
	world.fx_event([Fx.BURNT_OUT, to_global(box[0]), box[1], yaw])
	world.stat("burnt_down")
	_destroyed(true)


## (server) Burnt out, and what's left still stands: a tree's bare black snag,
## a car's burnt-out shell. It won't burn again.
func char_out() -> void:
	if burnt or gone:
		return
	burnt = true
	match skind:
		StructureKind.TREE:
			variant |= 16
		StructureKind.CAR:
			variant += 6
	net_dirty = true
	world.push_props(self, {"burnt": true, "variant": variant})
	world.stat("burnt_out")
	_probes_changed()  # (a tree's crown gone: the sky comes through)
	if world.has_view and model:
		_rebuild_model()


## (server) The lights go out in the house this wall or roof is part of: a
## shell came through it, a wall came down, its roof caught fire or fell in.
## Every wall standing round its floor and the roof over it go dark.
func house_dark() -> void:
	var fl: Structure = null
	for st in world.structures_near(position, 8.0, true):
		if (st as Structure)._covers(position, 0.45):
			fl = st
			break
	var went := false
	if fl == null:
		went = go_dark()
	else:
		for st in world.structures_near(fl.position, maxf(fl.size.x, fl.size.z) * 0.5 + 1.0):
			if st.skind in [StructureKind.HOUSE_WALL, StructureKind.ROOF] and fl._covers(st.position, 0.45):
				went = st.go_dark() or went
	if went:
		world.stat("house_dark")


## A ruin's wall: its body, as drawn, stands whole to RUIN_CUT, and its broken
## crown (_ruin_crown) stands on that, here and there to the old top
## (RUIN_TOP), nowhere lower than RUIN_LOW (over all that hangs or stands on
## it, inside and out: a cupboard, a clock, the lamp by a door) nor than the
## head over an opening. (Its cover stays the whole wall's: all of that is
## above a standing man's eyes.) Between the two its render and its plaster
## may have come away.
const RUIN_CUT := 2.0
const RUIN_LOW := 2.25
const RUIN_TOP := 3.0
## (and the room's plaster stands a little over its body, as high as it can
## and still be under the room's leaf of the crown everywhere: the shader
## takes it back off the brick in flakes below the break)
const RUIN_LINED := 2.2
## A wall of a ruined house (one whose floor is a ruin's, its lamps long out):
## found when its model is built, from the floor it stands on (or, with no
## world, a dark wall).
var _ruined := false
## The parts of a ruin's wall that stood above RUIN_CUT, [x0, x1, colour as
## drawn]: its crown is each one's own masonry in its own colour, so the wall
## carries on up from its body with no seam.
var _crown_parts: Array = []


func _ruin_wall() -> bool:
	if skind != StructureKind.HOUSE_WALL or not dark:
		return false
	if world == null:
		return true
	for st in world.structures_near(position, 8.0, true):
		if (st as Structure)._covers(position, 0.45):
			return st.variant == 1
	return false


## Where the brick wall's photograph (Mats "brick", and the brick the plaster
## shows under it) lays its joints in the world: its bed joints every
## fourteenth of a metre, their middles BRICK_BED up, and in each of its
## fourteen courses from there up the perpends, as fractions of a metre along
## it (read off the photograph). A ruin's broken courses end on them.
const BRICK_BED := 0.012
const BRICK_PERPENDS := [[0.0848, 0.2784, 0.4749, 0.6797, 0.8837], [0.1937, 0.3923, 0.5871, 0.7827, 0.9925],
	[0.0923, 0.2864, 0.4867, 0.6933, 0.8877], [0.1905, 0.3802, 0.596, 0.7962, 0.998], [0.0678, 0.2624, 0.4676, 0.6671, 0.8614],
	[0.1821, 0.3862, 0.5796, 0.7829, 0.9869], [0.0728, 0.278, 0.4714, 0.6848, 0.8871], [0.1512, 0.3579, 0.5531, 0.7535, 0.9573],
	[0.0578, 0.2588, 0.4668, 0.6684, 0.8575], [0.1515, 0.3603, 0.5571, 0.7607, 0.9558], [0.0691, 0.2644, 0.4666, 0.6624, 0.868],
	[0.1821, 0.3876, 0.5805, 0.7718, 0.97], [0.0729, 0.2592, 0.4594, 0.676, 0.8749], [0.1954, 0.3948, 0.5816, 0.7784, 0.9786]]


## The heights a ruin's wall can break off at, from RUIN_CUT up to its old
## top (local, its foot `foot` up in the world): its bed joints, where the
## surface lays them in the world (brick at BRICK_BED and every fourteenth of
## a metre; coursed stone in courses of 0.34, 0.22 and 0.3 m in turn), so a
## course breaks off whole along its joint, as masonry does; boards at their
## laps (BuildingWalls.boards).
static func _ruin_courses(finish: String, foot_v: float) -> PackedFloat32Array:
	var out := PackedFloat32Array([RUIN_CUT])
	var lo := RUIN_CUT + 0.03
	var hi := RUIN_TOP - 0.03
	match finish:
		"stone":
			var n := floori((foot_v + lo) / 0.86)
			while float(n) * 0.86 - foot_v <= hi:
				for o: float in [0.0, 0.34, 0.56]:
					var y := float(n) * 0.86 + o - foot_v
					if y >= lo and y <= hi:
						out.append(y)
				n += 1
		"boards":
			var y := 0.34 + ceilf((lo - 0.34) / 0.24) * 0.24
			while y <= hi:
				out.append(y)
				y += 0.24
		_:
			var n := ceili((foot_v + lo - BRICK_BED) * 14.0)
			while float(n) / 14.0 + BRICK_BED - foot_v <= hi:
				out.append(float(n) / 14.0 + BRICK_BED - foot_v)
				n += 1
	out.append(RUIN_TOP)
	return out


## A ruin's wall's broken top along its `L`, as runs [x0, x1, base, top,
## colour, leaf]. A masonry wall is two leaves, the face's and the room's (a
## brick thick, a stone deep), with its core between them, and each leaf
## stands on its body (or on an opening's head, where that's higher) and
## breaks off along its courses on its own: `leaf` says whose run it is (1
## the face's, -1 the room's; 0 the whole wall's, as a corner is; the core is
## drawn from the two, see _ruin_crown). It breaks a column at a time, every
## width a brick breaks to (a quarter brick to two bricks; a stone's length),
## and how high each stands follows how walls come down: the ends
## (the piers, the corners) hold best, the masonry over an opening goes first
## once its lintel has burned, and some bays took a blast harder than others.
## Along that it's ragged, not stepped: a course or two up and down from one
## column to the next, here a brick or two standing proud, there one knocked
## out, now and then a drop of several courses where a crack ran down; and
## the room's leaf breaks a few courses above or below the face's, wandering
## along the wall.
func _ruin_profile(L: float, material: String, wall: Color, gaps: Array, rng: RandomNumberGenerator) -> Array:
	var crown := RandomNumberGenerator.new()
	crown.seed = rng.seed ^ 0x4c7a91d3
	var finish: String = BuildingMaterials.value(material, "finish", "render")
	if finish == "boards":
		return _ruin_burn(L, wall, gaps, crown)
	var foot_v: float = global_position.y if is_inside_tree() else position.y
	var levels := _ruin_courses(finish, foot_v)
	var top_n := levels.size() - 1
	var half := L * 0.5
	var stone := finish == "stone"
	# the columns, edge to edge: at the parts' and openings' edges, and
	# between them as the masonry broke (under render, its brick)
	var edges: Array[float] = [half]
	for g: Rect2 in gaps:
		edges.append_array([g.position.x, g.end.x])
	for p: Array in _crown_parts:
		edges.append_array([float(p[0]), float(p[1])])
	var x := -half
	while x < half:
		if stone:
			x += crown.randf_range(0.18, 0.5)
		else:
			x += 0.056 * float([1, 2, 2, 3, 4, 4, 6, 8][crown.randi() % 8])
		edges.append(x)
	edges.sort()
	var cols: Array[Vector2] = []
	var last := -half
	for e in edges:
		var c := clampf(e, -half, half)
		if c - last >= 0.04:
			cols.append(Vector2(last, c))
			last = c
	if last < half and not cols.is_empty():
		cols[cols.size() - 1] = Vector2(cols[cols.size() - 1].x, half)
	# (the wall's ends, bonded through, at least a brick or a stone long)
	while cols.size() > 2 and cols[0].y - cols[0].x < 0.2:
		cols[1] = Vector2(cols[0].x, cols[1].y)
		cols.remove_at(0)
	while cols.size() > 2 and cols[-1].y - cols[-1].x < 0.2:
		cols[cols.size() - 2] = Vector2(cols[-2].x, cols[-1].y)
		cols.remove_at(cols.size() - 1)
	# how it stands: knots along it, the ends highest, lower between, lowest
	# over an opening; `blast`, how hard this bay was hit
	var blast := crown.randf()
	var knots: Array[Vector2] = [Vector2(-half, RUIN_TOP - crown.randf() * (0.15 + 0.6 * blast))]
	# (stone, in its few deep courses, breaks more raggedly along than brick)
	var apart := Vector2(0.35, 0.75) if stone else Vector2(0.5, 1.1)
	var kx := -half + crown.randf_range(0.4, 0.9)
	while kx < half - 0.3:
		knots.append(Vector2(kx, lerpf(RUIN_TOP, RUIN_CUT, clampf(crown.randf() * 0.75 + blast * 0.4, 0.0, 1.0))))
		kx += crown.randf_range(apart.x, apart.y)
	knots.append(Vector2(half, RUIN_TOP - crown.randf() * (0.15 + 0.6 * blast)))
	for g: Rect2 in gaps:
		var notch := Vector2(g.get_center().x + crown.randf_range(-0.2, 0.2), g.end.y + crown.randf_range(0.3, 0.55))
		var kept: Array[Vector2] = [notch]
		for kn in knots:
			if absf(kn.x - notch.x) > 0.35 or absf(kn.x) >= half - 0.01:
				kept.append(kn)
		knots = kept
	knots.sort_custom(func(a: Vector2, b: Vector2) -> bool: return a.x < b.x)
	# each column's course: the one under where the knots put it, wandering
	# up and down along the wall, a brick proud or knocked out here and there;
	# and no lower than it has to stand
	var face := PackedInt32Array()
	var least := PackedInt32Array()
	var lows := PackedFloat32Array()
	var bases := PackedFloat32Array()
	var wander := 0.0
	for c in cols:
		var mid := (c.x + c.y) * 0.5
		var want := knots[-1].y
		for i in range(1, knots.size()):
			if mid <= knots[i].x:
				want = lerpf(knots[i - 1].y, knots[i].y, clampf((mid - knots[i - 1].x) / maxf(knots[i].x - knots[i - 1].x, 0.01), 0.0, 1.0))
				break
		# what it stands on: its body, or the head over an opening; and what
		# it has to stand to: over what hangs on it, and the head
		var base := RUIN_CUT
		var low := RUIN_LOW
		for g: Rect2 in gaps:
			if mid > g.position.x and mid < g.end.x and g.end.y > base:
				base = g.end.y
			if c.y > g.position.x - 0.17 and c.x < g.end.x + 0.17:
				low = maxf(low, g.end.y + 0.3)
		var n := 0
		while n < top_n and levels[n + 1] <= want + 0.001:
			n += 1
		wander = clampf(wander * 0.82 + crown.randf_range(-0.8, 0.8), -2.5, 2.5)
		n += roundi(wander * (0.5 if stone else 1.0))
		var r := crown.randf()
		if r < 0.07:
			n += 1
		elif r < (0.27 if stone else 0.17):
			n -= 1 if stone else crown.randi_range(1, 2)
		elif r < 0.2 and not stone:
			n -= crown.randi_range(3, 6)
		var lo := 0
		while lo < top_n and levels[lo] < low - 0.001:
			lo += 1
		# (a shop's front stands whole under its fascia)
		face.append(top_n if variant == 3 else clampi(n, lo, top_n))
		least.append(lo)
		lows.append(low)
		bases.append(base)
	# the room's leaf: a few courses above or below the face's, the
	# difference wandering along the wall (a stone house's is common brick,
	# so it breaks along a brick's courses)
	var inner := _ruin_courses("brick", foot_v) if stone else levels
	var room := PackedInt32Array()
	var room_least := PackedInt32Array()
	var off := crown.randi_range(-3, 1)
	for i in face.size():
		if crown.randf() < 0.18:
			off = clampi(off + crown.randi_range(-1, 1), -4, 2)
		var jit := crown.randi_range(-1, 1) if crown.randf() < 0.15 else 0
		var m := 0
		while m < inner.size() - 1 and inner[m + 1] <= levels[face[i]] + 0.001:
			m += 1
		var lo := 0
		while lo < inner.size() - 1 and inner[lo] < lows[i] - 0.001:
			lo += 1
		room.append(inner.size() - 1 if variant == 3 else clampi(m + off + jit, lo, inner.size() - 1))
		room_least.append(lo)
	var runs: Array = []
	for leaf: int in [1, -1]:
		var at := _ruin_rack(face, least, stone, crown) if leaf == 1 else _ruin_rack(room, room_least, false, crown)
		for i in cols.size():
			var c := cols[i]
			# (a corner's end is the whole wall's, bonded through, as the face's
			# stands; where the wall runs on into its next length, it's two
			# leaves and the core as anywhere along it)
			var whole := ((i == 0 and (ends & 1) != 0) or (i == cols.size() - 1 and (ends & 2) != 0)) and cols.size() > 2
			if whole and leaf < 0:
				continue
			var top := levels[at[i]] if leaf == 1 else inner[at[i]]
			var base := bases[i]
			if top <= base + 0.01:
				continue
			var col := _crown_color((c.x + c.y) * 0.5, wall)
			var prev: Array = runs[-1] if not runs.is_empty() else []
			if not whole and not prev.is_empty() and int(prev[5]) == leaf and absf(float(prev[1]) - c.x) < 0.001 and prev[2] == base and prev[3] == top and prev[4] == col:
				prev[1] = c.y
			else:
				runs.append([c.x, c.y, base, top, col, 0 if whole else leaf])
	# a brick leaf laid course by course, each course ending on its own
	# joints (_ruin_bond): the face's (unless it's stone) and the room's
	var fixed := PackedFloat32Array([-half, half])
	for g: Rect2 in gaps:
		fixed.append_array([g.position.x, g.end.x])
	for p: Array in _crown_parts:
		fixed.append_array([float(p[0]), float(p[1])])
	if cols.size() > 2:
		fixed.append_array([cols[0].y, cols[-1].x])
	var frame := _bond_frame()
	var laid: Array = []
	for leaf: int in [1, -1]:
		var own: Array = runs.filter(func(r: Array) -> bool: return int(r[5]) == leaf or int(r[5]) == 0)
		own.sort_custom(func(a: Array, b: Array) -> bool: return float(a[0]) < float(b[0]))
		if leaf == 1 and stone:
			laid.append_array(own)
		else:
			own = _ruin_bond(own, levels if leaf == 1 else inner, foot_v, frame, fixed, half, wall, crown)
			# (the ends are both leaves', laid as the face's: once)
			laid.append_array(own if leaf == 1 else own.filter(func(r: Array) -> bool: return int(r[5]) != 0))
	runs = laid
	# (along the wall, so each leaf's runs come in order: see _crown_low)
	runs.sort_custom(func(a: Array, b: Array) -> bool: return float(a[0]) < float(b[0]) or (float(a[0]) == float(b[0]) and int(a[5]) > int(b[5])))
	return runs


## How a ruin's wall lies against the brick photograph's joints (see
## BRICK_PERPENDS): [where along the photograph its middle is, which way its x
## runs along it (+1 or -1), 1 if it's square to the world's x or z (as the
## photograph is laid) or 0 if not (then its bond is only a regular one)].
## From where it stands in the world, or for a preview where it's placed.
func _bond_frame() -> Vector3:
	var xf := global_transform if is_inside_tree() else transform
	var bx := xf.basis.x.normalized()
	var bz := xf.basis.z.normalized()
	# (a face turned mostly along z takes the photograph along x, else along z)
	var along := bx.x if absf(bz.z) >= absf(bz.x) else bx.z
	if absf(along) < 0.999:
		return Vector3(0.0, 1.0, 0.0)
	return Vector3(xf.origin.x if absf(bz.z) >= absf(bz.x) else xf.origin.z, signf(along), 1.0)


## The perpend joints of the brick course whose middle is `ym` up in the
## world, along a wall `half` each way (in its x), as it lies on the
## photograph (`frame`, from _bond_frame).
static func _perpends(ym: float, frame: Vector3, half: float) -> PackedFloat32Array:
	var r := posmod(floori((ym - BRICK_BED) * 14.0), 14)
	var us: Array = BRICK_PERPENDS[r] if frame.z > 0.5 else ([0.1, 0.3, 0.5, 0.7, 0.9] if r % 2 == 0 else [0.0, 0.2, 0.4, 0.6, 0.8])
	var out := PackedFloat32Array()
	var lo := frame.x - half - 1.0
	for m in range(floori(lo), ceili(frame.x + half + 1.0) + 1):
		for u: float in us:
			var x := (float(m) + u - frame.x) * frame.y
			if absf(x) < half + 0.3:
				out.append(x)
	out.sort()
	return out


## A brick leaf of a ruin's wall (`outline`, its runs in order along it as
## _ruin_profile made them, on `levels`) laid course by course, as masonry
## breaks: each course ends on one of its own perpend joints (now and then
## mid-brick, a half brick), none reaching out past the course it stands on,
## so its broken top steps a course and a half brick at a time, every edge on
## the photograph's joints. The `fixed` ends stand where they are (the wall's
## own ends, an opening's jambs, a part's edge). Returns the new outline.
func _ruin_bond(outline: Array, levels: PackedFloat32Array, foot_v: float, frame: Vector3, fixed: PackedFloat32Array, half: float, wall: Color, crown: RandomNumberGenerator) -> Array:
	# (a column can straddle one of them by a sliver: see _ruin_profile)
	var is_fixed := func(x: float) -> bool:
		for f in fixed:
			if absf(f - x) < 0.045:
				return true
		return false
	var courses: Array = []  # per course, its pieces [x0, x1]
	for j in range(1, levels.size()):
		var have: Array = []
		for r: Array in outline:
			if float(r[3]) >= levels[j] - 0.001 and float(r[2]) < levels[j] - 0.001:
				if not have.is_empty() and absf(float(have[-1][1]) - float(r[0])) < 0.001:
					have[-1][1] = float(r[1])
				else:
					have.append([float(r[0]), float(r[1])])
		var joints := _perpends(foot_v + (levels[j - 1] + levels[j]) * 0.5, frame, half)
		# (what it stands on: the course under it, or an opening's head)
		var under: Array = []
		if j > 1:
			under = (courses[-1] as Array).duplicate(true)
			for r: Array in outline:
				if float(r[2]) >= levels[j - 1] - 0.001:
					under.append([float(r[0]), float(r[1])])
		var laid: Array = []
		for piece: Array in have:
			var ends_v: Array[float] = [float(piece[0]), float(piece[1])]
			for e in 2:
				if is_fixed.call(ends_v[e]):
					continue
				var best := ends_v[e]
				var gap := INF
				var mid := crown.randf() < 0.15
				for i in joints.size():
					var c := joints[i] if not mid or i == joints.size() - 1 else (joints[i] + joints[i + 1]) * 0.5
					if absf(c - ends_v[e]) < gap:
						gap = absf(c - ends_v[e])
						best = c
				# (never across an end that's fixed: a jamb, the wall's end)
				for f in fixed:
					if (f - ends_v[e]) * (f - best) < 0.0:
						best = f
				ends_v[e] = clampf(best, -half, half)
			if ends_v[1] - ends_v[0] < 0.05:
				continue
			if j == 1:
				laid.append([ends_v[0], ends_v[1]])
				continue
			for u: Array in under:
				var a := maxf(ends_v[0], float(u[0]))
				var b := minf(ends_v[1], float(u[1]))
				if b - a >= 0.05:
					laid.append([a, b])
		laid.sort_custom(func(a: Array, b: Array) -> bool: return float(a[0]) < float(b[0]))
		courses.append(laid)
	# the new outline: at each run's own edges and every course's ends
	var cuts: Array[float] = []
	for r: Array in outline:
		cuts.append_array([float(r[0]), float(r[1])])
	for laid: Array in courses:
		for piece: Array in laid:
			cuts.append_array([float(piece[0]), float(piece[1])])
	cuts.sort()
	var out: Array = []
	for i in cuts.size() - 1:
		if cuts[i + 1] - cuts[i] < 0.002:
			continue
		var m := (cuts[i] + cuts[i + 1]) * 0.5
		var src: Array = []
		for r: Array in outline:
			if m > float(r[0]) and m < float(r[1]):
				src = r
				break
		if src.is_empty():
			continue
		var top := float(src[2])
		for j in courses.size():
			for piece: Array in courses[j]:
				if m > float(piece[0]) and m < float(piece[1]):
					top = maxf(top, levels[j + 1])
		if top <= float(src[2]) + 0.01:
			continue
		var col := _crown_color(m, wall)
		var prev: Array = out[-1] if not out.is_empty() else []
		if not prev.is_empty() and absf(float(prev[1]) - cuts[i]) < 0.002 and prev[2] == src[2] and float(prev[3]) == top and prev[4] == col and int(prev[5]) == int(src[5]):
			prev[1] = cuts[i + 1]
		else:
			out.append([cuts[i], cuts[i + 1], src[2], top, col, int(src[5])])
	return out


## A leaf of a ruin's wall, racked back as masonry breaks (see _ruin_profile):
## its columns' courses `at`, none standing higher than its neighbours let it
## (a few courses at most, unevenly, as it broke), nor alone more than a
## course above both (a stone, as deep as a course, never: a row of them
## would be a battlement), and none below `least`.
static func _ruin_rack(at_in: PackedInt32Array, least: PackedInt32Array, stone: bool, crown: RandomNumberGenerator) -> PackedInt32Array:
	var at := at_in.duplicate()
	var rack := PackedInt32Array()
	for i in at.size():
		rack.append(crown.randi_range(1, 2) if stone else [1, 1, 2, 2, 3, 4][crown.randi() % 6])
	for i in range(1, at.size()):
		at[i] = mini(at[i], at[i - 1] + rack[i])
	for i in range(at.size() - 2, -1, -1):
		at[i] = mini(at[i], at[i + 1] + rack[i + 1])
	var racked := at.duplicate()
	for i in at.size():
		if at.size() > 1:
			at[i] = mini(at[i], maxi(racked[i - 1] if i > 0 else 0, racked[i + 1] if i < at.size() - 1 else 0) + (0 if stone else 1))
		at[i] = maxi(at[i], least[i])
	return at


## A weatherboarded ruin's broken top, as runs (as _ruin_profile's, a tenth
## of a metre wide): a timber frame doesn't break along its courses, it burns,
## down to a line that wanders along the wall. It stands highest at the
## corners (their posts are the heaviest timbers in it), lowest over an
## opening, and some bays burned harder than others; never below what hangs
## or stands on it (RUIN_LOW, a little over an opening's head).
func _ruin_burn(L: float, wall: Color, gaps: Array, crown: RandomNumberGenerator) -> Array:
	var half := L * 0.5
	var blast := crown.randf()
	var knots: Array[Vector2] = [Vector2(-half, RUIN_TOP - crown.randf() * (0.1 + 0.4 * blast))]
	var kx := -half + crown.randf_range(0.5, 1.0)
	while kx < half - 0.4:
		knots.append(Vector2(kx, lerpf(RUIN_TOP, RUIN_CUT, clampf(crown.randf() * 0.7 + blast * 0.45, 0.0, 1.0))))
		kx += crown.randf_range(0.6, 1.2)
	knots.append(Vector2(half, RUIN_TOP - crown.randf() * (0.1 + 0.4 * blast)))
	for g: Rect2 in gaps:
		var notch := Vector2(g.get_center().x + crown.randf_range(-0.2, 0.2), g.end.y + crown.randf_range(0.3, 0.5))
		var kept: Array[Vector2] = [notch]
		for kn in knots:
			if absf(kn.x - notch.x) > 0.35 or absf(kn.x) >= half - 0.01:
				kept.append(kn)
		knots = kept
	knots.sort_custom(func(a: Vector2, b: Vector2) -> bool: return a.x < b.x)
	var n := maxi(1, ceili(L / 0.1))
	var w := L / float(n)
	var drift := 0.0
	var runs: Array = []
	for i in n:
		var x0 := -half + float(i) * w
		var x1 := x0 + w
		var mid := (x0 + x1) * 0.5
		var want := knots[-1].y
		for j in range(1, knots.size()):
			if mid <= knots[j].x:
				want = lerpf(knots[j - 1].y, knots[j].y, clampf((mid - knots[j - 1].x) / maxf(knots[j].x - knots[j - 1].x, 0.01), 0.0, 1.0))
				break
		# (the line wanders: the fire ate further where it found dry wood or
		# a draught)
		drift = drift * 0.8 + crown.randf_range(-0.09, 0.09)
		var top := want + drift + crown.randf_range(-0.04, 0.04)
		var base := _ruin_base(gaps, mid)
		var low := RUIN_LOW
		for g: Rect2 in gaps:
			if x1 > g.position.x - 0.17 and x0 < g.end.x + 0.17:
				low = maxf(low, g.end.y + 0.3)
		# (and where it stopped short of what must stand, it still wanders)
		top = RUIN_TOP if variant == 3 else clampf(maxf(top, low + absf(drift) * 0.6 + crown.randf_range(0.0, 0.05)), low, RUIN_TOP)
		if top > base + 0.01:
			runs.append([x0, x1, base, top, _crown_color(mid, wall), 0])
	return runs


## What a ruin's wall's crown stands on at `x`: its body (RUIN_CUT), or the
## head over an opening, where that's higher.
static func _ruin_base(gaps: Array, x: float) -> float:
	var base := RUIN_CUT
	for g: Rect2 in gaps:
		if x > g.position.x and x < g.end.x and g.end.y > base:
			base = g.end.y
	return base


## How high a ruin's wall stands at `x` (from its runs), or `base` where
## nothing stands.
static func _ruin_top_at(runs: Array, x: float, base: float) -> float:
	for r: Array in runs:
		if x >= float(r[0]) and x < float(r[1]):
			return float(r[3])
	return base


## A ruin's crown (`runs`) carried on over the corner its wall closes at its
## `side` end (BuildingWalls.corner: a square the end wall's thickness out
## past its length), the whole wall's depth, as high as the face's end (the
## end's bonded through: see _ruin_profile).
static func _ruin_corner(runs: Array, L: float, side: float) -> Array:
	var half := L * 0.5
	for i in runs.size():
		var r: Array = runs[i]
		if int(r[5]) < 0:
			continue
		if (side > 0.0 and float(r[1]) >= half - 0.001) or (side < 0.0 and float(r[0]) <= -half + 0.001):
			var x0 := half if side > 0.0 else -half - 0.2
			var c: Array = [x0, x0 + 0.2, r[2], r[3], r[4], 0]
			if side > 0.0:
				runs.append(c)
			else:
				runs.insert(0, c)
			break
	return runs


## The colour a ruin's wall's part at `x` was drawn in (see _crown_parts).
func _crown_color(x: float, fallback: Color) -> Color:
	for p: Array in _crown_parts:
		if x >= float(p[0]) - 0.001 and x <= float(p[1]) + 0.001:
			return p[2]
	return fallback


## How high a ruin's wall stands at its lowest between `a` and `b` (its body
## where nothing stands on it), in its `leaf` (1 the face's, -1 the room's;
## a run of the whole wall's stands in both).
static func _crown_low(runs: Array, a: float, b: float, leaf := 1) -> float:
	var low := RUIN_TOP
	var x := a
	for r: Array in runs:
		if float(r[1]) <= a or float(r[0]) >= b or (int(r[5]) != leaf and int(r[5]) != 0):
			continue
		if float(r[0]) > x + 0.01:
			return RUIN_CUT
		low = minf(low, float(r[3]))
		x = float(r[1])
	return low if x >= b - 0.01 else RUIN_CUT


## A ruin's wall broken off along its top (its `runs`, from _ruin_profile), in
## a kit at the wall's middle (local +z out). Each leaf is the wall's own
## masonry carried on up from its body, square-edged and in the same surface
## and colour, so the break is the same wall; under render it's the brick the
## render was laid on, a little in from the face; the room's leaf is common
## brick, the brick the room's plaster shows where it's flaked off below.
## Between the leaves the core shows where they parted, lower than either and
## rough: broken brick and mortar, or a stone wall's rubble. A brick or a
## stone lies knocked askew on the break here and there and broken bits lie
## in the core; the render has come away back from the break in a jagged
## edge, a sheet of it peeling off; more lies fallen at the foot with a slab of
## render, and where the wall still stands to the eaves the joists that bore
## on it are charred stubs in their pockets (`paint` is the room's: none in a
## barn), the brick round them sooted: the fire burned in the roof, so that's
## where the scorch is.
func _ruin_crown(k: BuildingKit, L: float, material: String, wall: Color, runs: Array, paint: Variant, rng: RandomNumberGenerator, gaps: Array = []) -> void:
	var bits := RandomNumberGenerator.new()
	bits.seed = rng.seed ^ 0x2b7e1516
	var finish: String = BuildingMaterials.value(material, "finish", "render")
	var rendered := finish == "render"
	var stone := finish == "stone"
	var surface := _face_surface(material)
	# (the common brick behind a render, a face or a room's plaster: the brick
	# the plaster shows where it's come off, see Mats.COMMON_BRICK)
	var brick := Res.vary(Mats.COMMON_BRICK, 0.05, bits)
	# (render is a couple of centimetres on its brick)
	var th := 0.37 if rendered else 0.4
	# (each leaf a brick deep, or a squared stone's bed)
	var lt_face := 0.15 if stone else 0.11
	var lt_room := 0.11
	# (its broken brick, its beds drawn along the way the wall runs in the world)
	var xf := global_transform if is_inside_tree() else transform
	var bond := "ruin_brick" if absf(xf.basis.z.z) >= absf(xf.basis.z.x) else "ruin_brick_z"
	if finish == "boards":
		_ruin_timber(k, L, material, wall, gaps, runs, bits, th, paint is Color)
	else:
		# the face's leaf in the wall's own masonry (under render, common
		# brick), the room's in common brick, the ends bonded through as the
		# face; broken brick dusted on its beds with what the course above
		# left (ruin_brick); a stone wall's top course its own stones
		var levels := _ruin_courses(finish, global_position.y if is_inside_tree() else position.y)
		# (how high each run's neighbours stand, to know which of its ends
		# is a step down: an exposed corner, where a brick gets knocked)
		var stands := {}
		for r: Array in runs:
			for e: float in [float(r[0]), float(r[1])]:
				var key := Vector2i(roundi(e * 500.0), int(r[5]))
				if not stands.has(key):
					stands[key] = []
				(stands[key] as Array).append(float(r[3]))
		for r: Array in runs:
			var x0: float = r[0]
			var x1: float = r[1]
			var base: float = r[2]
			var top: float = r[3]
			var leaf := float(r[5])
			# (the face's out to the brick under a render; the room's, and an
			# end's, back to the body's face behind the room's plaster)
			var d := th * 0.5 + 0.2 if leaf == 0.0 else lt_face
			var z := th * 0.5 - d * 0.5
			var col: Color = brick if leaf < 0.0 or rendered else r[4]
			if leaf < 0.0:
				# (the room's leaf from the top of the room's plaster up, flush
				# with its face: under that the plaster covers it; blackened by
				# the smoke that filled the room, as the plaster is)
				base = maxf(base, RUIN_LINED)
				col = col.darkened(0.25)
				d = lt_room + 0.006
				z = -0.206 + d * 0.5
				if top <= base + 0.01:
					continue
			if stone and leaf >= 0.0:
				var bed := base
				for y: float in levels:
					if y > bed and y < top - 0.05:
						bed = y
				if bed > base + 0.01:
					k.block(Vector3(x1 - x0, bed - base, d), Vector3((x0 + x1) * 0.5, (base + bed) * 0.5, z), surface, col)
				# (its top course its own stones, weathered darker than the
				# face; at a bonded end, a stone on each face, not one block
				# through)
				var sc := col.darkened(0.18)
				if leaf == 0.0:
					_ruin_stones(k, Vector2(x0, x1), bed, top, th * 0.5, th * 0.25, sc, bits)
					_ruin_stones(k, Vector2(x0, x1), bed, lerpf(bed, top, bits.randf_range(0.55, 1.0)), th * 0.5, -th * 0.25, sc, bits)
				else:
					_ruin_stones(k, Vector2(x0, x1), bed, top, d, z, sc, bits)
			else:
				# (a stone house's rooms are its own rubble stone behind their
				# plaster, not brick)
				var kind := surface if stone else bond
				if stone:
					col = _crown_color((x0 + x1) * 0.5, wall).darkened(0.25)
				elif leaf >= 0.0:
					# (smoked over an opening, where the fire poured out of it)
					col = col.lerp(Color(0.08, 0.072, 0.065), _plume(gaps, (x0 + x1) * 0.5, base) * 0.85)
				# (a course end standing over a lower neighbour has as often as
				# not had its corner knocked off: a sloping break across it)
				var side := 0.0
				if x1 - x0 > 0.14 and top - base > 0.08 and bits.randf() < 0.45:
					side = -1.0 if bits.randf() < 0.5 else 1.0
					var e := x0 if side < 0.0 else x1
					var tops: Array = (stands.get(Vector2i(roundi(e * 500.0), int(r[5])), []) as Array).duplicate()
					tops.erase(top)
					var other := -1.0
					for t: float in tops:
						other = maxf(other, t)
					# (only where it steps down to its neighbour, not at the
					# wall's end, where the corner carries on round)
					if other > top - 0.03 or absf(e) > L * 0.5 - 0.01:
						side = 0.0
				if side == 0.0:
					k.block(Vector3(x1 - x0, top - base, d), Vector3((x0 + x1) * 0.5, (base + top) * 0.5, z), kind, col)
				else:
					var ch := bits.randf_range(0.03, 0.06)
					var cw := bits.randf_range(0.035, 0.075)
					k.block(Vector3(x1 - x0, top - ch - base, d), Vector3((x0 + x1) * 0.5, (base + top - ch) * 0.5, z), kind, col)
					var ux0 := x0 + (cw if side < 0.0 else 0.0)
					var ux1 := x1 - (cw if side > 0.0 else 0.0)
					k.block(Vector3(ux1 - ux0, ch, d), Vector3((ux0 + ux1) * 0.5, top - ch * 0.5, z), kind, col)
					var wedge := BuildingKit.extrusion("ruin_chip", PackedVector2Array([Vector2(-0.5, -0.5), Vector2(0.5, -0.5), Vector2(0.5, 0.5)]), 1.0)
					var wx := x0 + cw * 0.5 if side < 0.0 else x1 - cw * 0.5
					k.part(wedge, kind, Mats.place(Vector3(wx, top - ch * 0.5, z), Vector3(0, 0.0 if side < 0.0 else PI, 0), Vector3(cw, ch, d)), col.lightened(0.06))
		# (the core between the ends, which are bonded through)
		var ends_v := Vector2(-L * 0.5, L * 0.5)
		for r: Array in runs:
			if int(r[5]) == 0 and float(r[0]) <= -L * 0.5 + 0.001 and float(r[1]) < 0.0:
				ends_v.x = maxf(ends_v.x, float(r[1]))
			elif int(r[5]) == 0 and float(r[1]) >= L * 0.5 - 0.001 and float(r[0]) > 0.0:
				ends_v.y = minf(ends_v.y, float(r[0]))
		_ruin_core(k, ends_v, runs, gaps, Vector2(-0.2 + lt_room, th * 0.5 - lt_face), (brick if not stone else wall.darkened(0.08)).lerp(Color(0.5, 0.48, 0.44), 0.25), bits)
	var loose := "fieldstone_cap"
	var piece_col := func(x: float) -> Color:
		return (brick if rendered else _crown_color(x, wall)).darkened(bits.randf_range(0.0, 0.16))
	# render outside, come away back from the break: a sheet over its leaf up
	# to a jagged edge, as high as the leaf under it less how far it's gone
	# there (wandering along the wall, a bigger piece gone here and there,
	# and never right up to the break: it lets go of a broken edge first).
	# (Inside, the room's plaster comes off the brick in the shader's flakes:
	# see RUIN_LINED.)
	var faces: Array = []
	if rendered:
		faces.append([th * 0.5, 0.2 - th * 0.5, surface, null, 1])
	for f: Array in faces:
		var z0: float = f[0]
		var dz: float = f[1]
		var leaf: int = f[4]
		# the points along its edge, close and uneven (two to ten centimetres
		# apart: no straight run longer than a broken render keeps), and at
		# each part's and opening's edge (no sheet across one)
		var xs: Array[float] = []
		var x := -L * 0.5
		while x < L * 0.5 - 0.03:
			xs.append(x)
			x += bits.randf_range(0.02, 0.05) if bits.randf() < 0.75 else bits.randf_range(0.05, 0.08)
		for p: Array in _crown_parts:
			xs.append_array([float(p[0]), float(p[1])])
		for g: Rect2 in gaps:
			xs.append_array([g.position.x, g.end.x])
		xs.sort()
		var at: Array[float] = []
		for xi in xs:
			if xi >= -L * 0.5 - 0.001 and xi <= L * 0.5 - 0.03 and (at.is_empty() or xi - at[-1] >= 0.02):
				at.append(xi)
		at.append(L * 0.5)
		# how far it's come away at each: a slow wander along the wall, and on
		# that the break's own shape, scallop after scallop where a flake of it
		# let go (rounded, a hand to a forearm across, shallow to deep, now and
		# then a big bite); the points between them blunted, as a cusp that
		# fine snaps off at a touch
		var spall := bits.randf_range(0.08, 0.3)
		var drift := 0.0
		var sc_at := -INF
		var sc := Vector2.ONE  # [width, depth]
		var ys := PackedFloat32Array()
		var last := at[0]
		for xi in at:
			# (wandering by the metre, however close the points)
			var step := (xi - last) / 0.08
			last = xi
			drift = drift * pow(0.85, step) + bits.randf_range(-0.03, 0.03) * step
			spall = clampf(spall + drift * step, 0.07, 0.5)
			if xi >= sc_at + sc.x - 0.01:
				sc_at = xi
				var big := bits.randf() < 0.2
				var sw := bits.randf_range(0.45, 0.9) if big else bits.randf_range(0.2, 0.45)
				sc = Vector2(sw, sw * (bits.randf_range(0.15, 0.32) if big else bits.randf_range(0.12, 0.3)))
			var t := clampf((xi - sc_at) / sc.x, 0.0, 1.0)
			var dip := sc.y * sqrt(maxf(0.0, 1.0 - pow(2.0 * t - 1.0, 2.0)))
			# (and its height there from the brick under it as it stands over a
			# span, not at the point: the render doesn't follow the bricks'
			# steps, it lets go of them)
			# (and never broken back to the body's level top for long: what
			# a bite takes is below that wander)
			var over := _crown_low(runs, xi - 0.12, xi + 0.12, leaf)
			ys.append(over - minf(spall, over - _ruin_base(gaps, xi) - 0.07) - dip + bits.randf_range(-0.004, 0.004))
		for i in range(1, ys.size() - 1):
			ys[i] = minf(ys[i], minf(ys[i - 1], ys[i + 1]) + 0.028)
		var hung := false
		var lip_ph := bits.randf() * TAU
		var fresh: Color = (f[3] if f[3] is Color else wall).lerp(Color(0.8, 0.78, 0.73), 0.35)
		var segs: Array = []
		for i in at.size() - 1:
			var a := at[i]
			var b := at[i + 1]
			var mid := (a + b) * 0.5
			var pbase := _ruin_base(gaps, mid)
			var cap := _crown_low(runs, a, b, leaf) - 0.015
			var ya := clampf(ys[i], pbase, cap)
			var yb := clampf(ys[i + 1], pbase, cap)
			if maxf(ya, yb) - pbase < 0.025:
				continue
			var col: Color = f[3] if f[3] is Color else _crown_color(mid, wall)
			# (its thickness shows at the edge: the fresh break, paler than
			# the weathered face, a lip a finger deep under the face's own)
			# (smoked over an opening, where the fire poured out of it)
			var plume := _plume(gaps, mid, pbase) * 0.85
			var soot := Color(0.09, 0.08, 0.075)
			# (the lip's breadth, how thick the render was there and how it broke:
			# wandering along the edge, a few millimetres to three centimetres)
			var lip_w := 0.004 + 0.026 * (0.5 + 0.5 * sin(mid * 4.3 + lip_ph) * sin(mid * 1.7 + lip_ph * 2.0))
			segs.append([a, b, pbase, ya, yb, col.lerp(soot, plume), fresh.darkened(bits.randf_range(0.0, 0.08)).lerp(soot, plume * 0.6), lip_w])
			# (a sheet of it that has lost its key on the brick peels away
			# from the wall below the edge, its foot out from the face; and
			# here and there a flake still hangs on at the edge)
			var sh := bits.randf_range(0.16, 0.3)
			if not hung and b - a > 0.08 and minf(ya, yb) - pbase > sh + 0.05 and bits.randf() < 0.1:
				hung = true
				var sw := bits.randf_range(0.18, 0.34)
				var peel := bits.randf_range(0.12, 0.32)
				var edge := minf(ya, yb) - 0.01
				# (standing off the face, its own shadow on the render under it)
				k.block(Vector3(sw, sh, absf(dz)), Vector3(mid, edge - sh * 0.5 * cos(peel), z0 + absf(dz) * 1.5 + 0.012 + sh * 0.5 * sin(peel)), f[2], col.darkened(0.06),
					Vector3(-peel, 0, bits.randf_range(-0.1, 0.1)), true)
			elif minf(ya, yb) - pbase > 0.12 and bits.randf() < 0.05:
				var fw := bits.randf_range(0.04, 0.12)
				var fh := bits.randf_range(0.03, 0.08)
				var tilt_v := bits.randf_range(0.15, 0.5)
				k.block(Vector3(fw, fh, 0.008), Vector3(mid, minf(ya, yb) - fh * 0.5 - 0.005, z0 + absf(dz) + 0.004 + fh * 0.5 * sin(tilt_v)), f[2], col.darkened(bits.randf_range(0.0, 0.1)),
					Vector3(-tilt_v, 0, bits.randf_range(-0.4, 0.4)), false)
		_ruin_render_strip(k, segs, z0, dz, f[2])
		# hairline cracks run down the render from the bottoms of a few of the
		# bites (where the flake that let go pulled at what's left), each a
		# fine dark line wandering down a hand or two, finer as it goes; never
		# across an opening
		var bottoms: Array[int] = []
		for i in range(1, ys.size() - 1):
			if ys[i] <= ys[i - 1] and ys[i] <= ys[i + 1] and ys[i - 1] - ys[i] + ys[i + 1] - ys[i] > 0.02:
				bottoms.append(i)
		var cracks := 0
		var want := bits.randi_range(2, 4)
		var cracked: Array[int] = []
		for j in bottoms.size():
			var i: int = bottoms[posmod(j * 7 + bits.randi_range(0, 2), bottoms.size())]
			if cracks >= want:
				break
			var cx := at[i]
			var py := ys[i] - 0.004
			# (down the body's render as far as it runs, but not across an
			# opening)
			var floor_y := 0.5
			for g: Rect2 in gaps:
				if cx > g.position.x - 0.08 and cx < g.end.x + 0.08 and g.end.y < py:
					floor_y = maxf(floor_y, g.end.y + 0.06)
			if py - floor_y < 0.15 or i in cracked:
				continue
			cracks += 1
			cracked.append(i)
			var reach := minf(bits.randf_range(0.18, 0.55), py - floor_y)
			var px := cx
			var y_end := py - reach
			var lean := bits.randf_range(-0.35, 0.35)
			var wd := 0.007
			var ink := bits.randf_range(0.55, 0.75)
			var top_y := py
			while py > y_end + 0.01:
				var step := minf(bits.randf_range(0.025, 0.06), py - y_end)
				var qx := clampf(px + (lean + bits.randf_range(-0.6, 0.6)) * step, -L * 0.5 + 0.03, L * 0.5 - 0.03)
				var qy := py - step
				var dl := Vector2(qx - px, qy - py)
				# (finer and fainter as it runs out, darker where it opened most)
				var run := clampf((top_y - py) / maxf(reach, 0.01), 0.0, 1.0)
				k.block(Vector3(dl.length() + 0.002, wd, 0.002), Vector3((px + qx) * 0.5, (py + qy) * 0.5, z0 + dz + 0.0012 * signf(dz)), f[2], wall.darkened(ink * (1.0 - run * 0.55) * bits.randf_range(0.85, 1.0)),
					Vector3(0, 0, dl.angle()), false)
				px = qx
				py = qy
				wd = maxf(0.002, wd * 0.8)
		# and the rain since, off the broken top: a dark streak or two run
		# down the render from the lowest bites, fading as they go (never
		# over an opening, nor over a crack)
		var face_k := k.at_point(Vector3(0, 0, z0 + dz))
		var streaked := 0
		for j in bottoms.size():
			var i: int = bottoms[posmod(j * 5 + 2, bottoms.size())]
			if streaked >= 2 or i in cracked or bits.randf() < 0.4:
				continue
			var sx := at[i]
			var sy := ys[i] - 0.02
			var stop := 0.45
			for g: Rect2 in gaps:
				if sx > g.position.x - 0.25 and sx < g.end.x + 0.25 and g.end.y < sy:
					stop = maxf(stop, g.end.y + 0.08)
			var reach := minf(bits.randf_range(0.5, 1.1), sy - stop)
			if reach < 0.25:
				continue
			streaked += 1
			var sw := bits.randf_range(0.14, 0.26)
			BuildingWeathering.stain(face_k, Rect2(sx - sw * 0.5, sy - reach, sw, reach), f[2], Callable(self, "_tone"), Color(0.6, 0.58, 0.54), func(u: float, v: float) -> float:
				return pow(1.0 - absf(u * 2.0 - 1.0), 0.8) * pow(v, 0.7) * 0.85, 3, 5, 7, 0.003)
	# knocked askew on its leaf here and there, below the old top: a brick,
	# half of one, or a stone
	for r: Array in runs:
		var leaf := float(r[5])
		if leaf == 0.0 or float(r[3]) > RUIN_TOP - 0.12 or float(r[1]) - float(r[0]) < 0.1 or bits.randf() > (0.16 if stone else 0.1):
			continue
		var stony := stone
		var s := Vector3(bits.randf_range(0.18, 0.3), bits.randf_range(0.08, 0.13), bits.randf_range(0.12, 0.15)) if stony else Vector3(0.21 if bits.randf() < 0.6 else 0.1, 0.065, 0.1)
		var px := clampf(bits.randf_range(float(r[0]), float(r[1])), -L * 0.5 + 0.12, L * 0.5 - 0.12)
		# (on its leaf, a little in from the face: it was knocked askew, not
		# off the wall)
		var pz := (th * 0.5 - lt_face * 0.5 - 0.02) if leaf > 0.0 else (-0.206 + lt_room * 0.5 + 0.03)
		k.block(s, Vector3(px, float(r[3]) + s.y * 0.42, pz + bits.randf_range(-0.01, 0.01)), loose, (_crown_color(px, wall) if stony else brick).darkened(bits.randf_range(0.0, 0.16)),
			Vector3(bits.randf_range(-0.12, 0.12), bits.randf_range(-0.25, 0.25), bits.randf_range(-0.15, 0.15)))
	var piece := func() -> Vector3:
		if stone:
			return Vector3(bits.randf_range(0.2, 0.36), bits.randf_range(0.1, 0.17), bits.randf_range(0.14, 0.24))
		if finish == "boards":
			return Vector3(bits.randf_range(0.3, 0.5), 0.022, bits.randf_range(0.12, 0.2))
		# a brick, half of one, or two or three still mortared together
		return Vector3(0.21 * [1.0, 0.5, 1.0, 2.0][bits.randi() % 4], 0.065 * (2.0 if bits.randf() < 0.25 else 1.0), 0.1)
	# and fallen at its foot, either side (flat: no higher than an ankle), as
	# many more as more of it came down; a slab of render among them; clear
	# of a doorway
	var fallen := L * (RUIN_TOP - RUIN_CUT)
	for r: Array in runs:
		if float(r[5]) >= 0.0:
			fallen -= (float(r[1]) - float(r[0])) * (float(r[3]) - float(r[2]))
	for i in bits.randi_range(2, 3) + clampi(int(fallen * 3.0), 0, 5):
		var s: Vector3 = piece.call()
		var px := bits.randf_range(-L * 0.5 + 0.3, L * 0.5 - 0.3)
		var side := 1.0 if bits.randf() < 0.5 else -1.0
		if variant == 2 and absf(px) < 1.15:
			continue
		k.block(s, Vector3(px, s.y * 0.42, side * bits.randf_range(0.3, 0.75)), "charred" if finish == "boards" else loose, piece_col.call(px),
			Vector3(bits.randf_range(-0.2, 0.2), bits.randf() * TAU, bits.randf_range(-0.2, 0.2)))
	if rendered and variant != 2:
		var px := bits.randf_range(-L * 0.5 + 0.45, L * 0.5 - 0.45)
		k.block(Vector3(bits.randf_range(0.3, 0.55), 0.022, bits.randf_range(0.2, 0.34)), Vector3(px, 0.02, bits.randf_range(0.35, 0.7)), surface,
			_crown_color(px, wall).darkened(0.05), Vector3(bits.randf_range(-0.12, 0.12), bits.randf() * TAU, bits.randf_range(-0.12, 0.12)), false)
	# the joists that bore on it where it stands to the eaves: charred stubs
	# in their pockets under its top, soot up the room's leaf round them
	if paint is Color and finish != "boards":
		var leaf_tone := Mats.tint_for(bond, brick.darkened(0.25))
		for r: Array in runs:
			if int(r[5]) > 0 or float(r[3]) < RUIN_TOP - 0.01 or float(r[1]) - float(r[0]) < 0.3 or bits.randf() < 0.4:
				continue
			var jx := bits.randf_range(float(r[0]) + 0.12, float(r[1]) - 0.12)
			var reach := bits.randf_range(0.08, 0.3)
			k.block(Vector3(0.075, 0.16, reach + 0.08), Vector3(jx, RUIN_TOP - 0.2, -th * 0.5 - reach * 0.5 + 0.04), "wood_dark", Color(0.12, 0.1, 0.085),
				Vector3(bits.randf_range(-0.1, 0.0), bits.randf_range(-0.08, 0.08), 0.0))
			var sw := minf(0.6, float(r[1]) - float(r[0]))
			var sx := clampf(jx, float(r[0]) + sw * 0.5, float(r[1]) - sw * 0.5)
			var stain_kind := surface if stone else bond
			var stain_tone := Mats.tint_for(surface, _crown_color(sx, wall).darkened(0.25)) if stone else leaf_tone
			BuildingWeathering.stain(k.at_point(Vector3(0, 0, -0.206), Vector3(0, PI, 0)), Rect2(-sx - sw * 0.5, RUIN_LINED, sw, RUIN_TOP - 0.04 - RUIN_LINED), stain_kind,
				func(_p: Vector2) -> Color: return stain_tone, Color(0.08, 0.075, 0.07), func(u: float, v: float) -> float:
					var across := 1.0 - absf(u * 2.0 - 1.0)
					return pow(across, 0.7) * pow(v, 1.4) * 1.2, 4, 4, 3, 0.003)


## The core of a ruin's masonry wall (`runs`, from _ruin_profile) between its
## leaves, along `span` and from `across.x` to `across.y` through it: what
## bound the two faces together (the headers' broken ends and their mortar; a
## stone wall's rubble and lime) parts first when a wall breaks, so it stands
## lower than either leaf beside it, ragged, with broken bits lying on it.
static func _ruin_core(k: BuildingKit, span: Vector2, runs: Array, gaps: Array, across: Vector2, col: Color, bits: RandomNumberGenerator) -> void:
	var depth := across.y - across.x
	var zc := (across.x + across.y) * 0.5
	var x := span.x
	while x < span.y - 0.02:
		var w := minf(bits.randf_range(0.2, 0.55), span.y - x)
		# (no length across an opening's edge, where what it stands on changes)
		for g: Rect2 in gaps:
			for e: float in [g.position.x, g.end.x]:
				if e > x + 0.04 and e < x + w:
					w = e - x
		if span.y - (x + w) < 0.08:
			w = span.y - x
		var base := _ruin_base(gaps, x + w * 0.5)
		var top := minf(_crown_low(runs, x, x + w, 1), _crown_low(runs, x, x + w, -1)) - bits.randf_range(0.0, 0.12)
		if top - base > 0.02:
			k.block(Vector3(w, top - base, depth), Vector3(x + w * 0.5, (base + top) * 0.5, zc), "ruin_core", col.darkened(bits.randf_range(0.0, 0.1)))
			for i in bits.randi_range(1, 3) if top < RUIN_TOP - 0.1 else 0:
				var s := Vector3(bits.randf_range(0.05, 0.14), bits.randf_range(0.03, 0.07), bits.randf_range(0.04, minf(0.11, depth)))
				var px := bits.randf_range(x + 0.03, x + w - 0.03)
				k.block(s, Vector3(px, top + s.y * 0.3, zc + bits.randf_range(-0.25, 0.25) * depth), "fieldstone_cap", col.lerp(Color(0.5, 0.47, 0.42), bits.randf_range(0.0, 0.2)).darkened(bits.randf_range(0.0, 0.15)),
					Vector3(bits.randf_range(-0.3, 0.3), bits.randf() * TAU, bits.randf_range(-0.3, 0.3)), false)
		x += w


## The top course of a ruin's stone leaf along `span`, its bed at `bed` and
## the course's top at `top`, `depth` deep at `z`: its own stones, each its
## length and shade, settled a little askew on what's left of their mortar,
## one here and there gone, or spalled shorter than its neighbours.
static func _ruin_stones(k: BuildingKit, span: Vector2, bed: float, top: float, depth: float, z: float, col: Color, bits: RandomNumberGenerator) -> void:
	var x := span.x
	while x < span.y - 0.03:
		var w := minf(bits.randf_range(0.18, 0.42), span.y - x)
		if span.y - (x + w) < 0.12:
			w = span.y - x
		if bits.randf() > 0.12 or w >= span.y - span.x - 0.01:
			var sh := (top - bed) * bits.randf_range(0.8, 1.0)
			var sd := depth * bits.randf_range(0.86, 1.0)
			k.block(Vector3(w - 0.014, sh, sd), Vector3(x + w * 0.5, bed + sh * 0.5 - 0.004, z + bits.randf_range(-0.015, 0.015)), "fieldstone_cap", Res.vary(col, 0.07, bits),
				Vector3(bits.randf_range(-0.03, 0.03), bits.randf_range(-0.05, 0.05), bits.randf_range(-0.04, 0.04)))
		x += w


## How a painted board looks `d` below the line a fire burned down to (its
## top, from the line above it): [its surface ("" for its own paint), its
## colour]. Black and cracked to charcoal just under the burn; scorched near
## black-brown below that, the paint gone, matte; then the paint blistered,
## peeled back to grey wood in patches; then duller and smoke-browned, fading
## a metre and a half down to paint the heat didn't reach. `smoke` darkens
## it more (over an opening, smoke poured up the boards).
static func _scorch(d: float, paint: Color, char_col: Color, timber: Color, smoke: float, bits: RandomNumberGenerator) -> Array:
	d += bits.randf_range(-0.06, 0.06)
	if d < 0.14:
		# (charcoal, some of it furred grey with ash)
		return ["charred", char_col.lerp(timber, bits.randf_range(0.0, 0.25)).lerp(Color(0.34, 0.32, 0.3), bits.randf_range(0.0, 0.3))]
	# below that the paint burned off and the wood under it scorched a pale
	# toasted brown (paler than the paint, a band that reads from afar);
	# then the paint blistered, grey wood showing where it lifted off; then
	# the paint dulled
	var brown := Color(0.36, 0.24, 0.15)
	var kind := "wood"
	var col: Color
	if d < 0.4:
		col = Color(0.1, 0.075, 0.055).lerp(brown, smoothstep(0.14, 0.32, d))
	elif d < 1.0:
		col = brown.lerp(paint.lerp(brown, 0.3), smoothstep(0.4, 0.75, d))
		# (here and there the paint blistered off to the grey wood under it)
		if bits.randf() < 0.35:
			col = col.lerp(Color(0.42, 0.38, 0.33), 0.55)
	else:
		kind = ""
		col = paint.lerp(Color(0.22, 0.17, 0.13), clampf((1.6 - d) / 0.6, 0.0, 1.0) * 0.4)
	return [kind, col.darkened(smoke * bits.randf_range(0.6, 1.0) + bits.randf_range(0.0, 0.06))]


## How a painted board looks `d` below where the fire burned it off (as
## _scorch, but running on smoothly, so that board after board reads as one
## scorch): charcoal under the burn line; then the paint burned off and the
## bare wood toasted a pale brown; then the paint blistered, grey wood
## showing; then the paint `paint`, duller nearer; `smoke` darker over an
## opening.
static func _scorch_col(d: float, paint: Color, smoke: float) -> Color:
	var toast := Color(0.46, 0.31, 0.19)
	var blister := paint.lerp(Color(0.46, 0.42, 0.37), 0.5)
	var col := Color(0.16, 0.145, 0.13).lerp(toast, smoothstep(0.08, 0.45, d))
	col = col.lerp(blister, smoothstep(0.45, 0.95, d))
	col = col.lerp(paint.lerp(Color(0.22, 0.17, 0.13), 0.25), smoothstep(0.95, 1.45, d))
	col = col.lerp(paint, smoothstep(1.45, 2.0, d))
	return col.darkened(smoke * (1.0 - smoothstep(0.8, 1.6, d)))


## A scorched board from `x0` to `x1`, `y0` to `y1`, `z0` (its back) to `z1`
## (its face; the other way, `facing` -1, z0 its face), added to `v`/`n`/`c`
## (a mesh in `kind`, its colours in its
## vertices): each corner as near as the fire came over it (`burn`, how high
## the burned edge is along the wall), so the scorch runs on across it.
static func _scorch_board(v: PackedVector3Array, n: PackedVector3Array, c: PackedColorArray, kind: String, x0: float, x1: float, y0: float, y1: float, z0: float, z1: float, burn_v: Callable, paint: Color, smoke: float, facing := 1.0, back := true) -> void:
	var pack := func(col: Color) -> Color:
		var t := Mats.tint_for(kind, col)
		if not Mats.per_material:
			t = t.srgb_to_linear()
		return Mats.stored_color(Color(t.r / Mats.VC_K, t.g / Mats.VC_K, t.b / Mats.VC_K))
	var b0: float = burn_v.call(x0)
	var b1: float = burn_v.call(x1)
	var c00: Color = pack.call(_scorch_col(b0 - y0, paint, smoke))
	var c10: Color = pack.call(_scorch_col(b1 - y0, paint, smoke))
	var c11: Color = pack.call(_scorch_col(b1 - y1, paint, smoke))
	var c01: Color = pack.call(_scorch_col(b0 - y1, paint, smoke))
	# face, back, top, bottom, ends: [corners], normal, [colours] (the back
	# too: from the room, over a burned skin, a board's back is what shows);
	# its face in lengths of 30 cm or less, each end its own colour, so the
	# scorch runs smoothly along a long board rather than in blocks
	var zb := z0 if facing > 0.0 else z1
	var zf := z1 if facing > 0.0 else z0
	var faces := [] if not back else [
		[[Vector3(x0, y0, zb), Vector3(x1, y0, zb), Vector3(x1, y1, zb), Vector3(x0, y1, zb)], Vector3(0, 0, -facing), [c00, c10, c11, c01]]]
	faces.append_array([
		[[Vector3(x0, y1, z0), Vector3(x1, y1, z0), Vector3(x1, y1, z1), Vector3(x0, y1, z1)], Vector3(0, 1, 0), [c01, c11, c11, c01]],
		[[Vector3(x0, y0, z0), Vector3(x1, y0, z0), Vector3(x1, y0, z1), Vector3(x0, y0, z1)], Vector3(0, -1, 0), [c00, c10, c10, c00]],
		[[Vector3(x0, y0, z0), Vector3(x0, y0, z1), Vector3(x0, y1, z1), Vector3(x0, y1, z0)], Vector3(-1, 0, 0), [c00, c00, c01, c01]],
		[[Vector3(x1, y0, z0), Vector3(x1, y0, z1), Vector3(x1, y1, z1), Vector3(x1, y1, z0)], Vector3(1, 0, 0), [c10, c10, c11, c11]],
	])
	var pieces := maxi(1, ceili((x1 - x0) / 0.3))
	for j in pieces:
		var xa := lerpf(x0, x1, float(j) / pieces)
		var xb := lerpf(x0, x1, float(j + 1) / pieces)
		var ba: float = burn_v.call(xa)
		var bb: float = burn_v.call(xb)
		faces.append([[Vector3(xa, y0, zf), Vector3(xb, y0, zf), Vector3(xb, y1, zf), Vector3(xa, y1, zf)], Vector3(0, 0, facing),
			[pack.call(_scorch_col(ba - y0, paint, smoke)), pack.call(_scorch_col(bb - y0, paint, smoke)), pack.call(_scorch_col(bb - y1, paint, smoke)), pack.call(_scorch_col(ba - y1, paint, smoke))]])
	for f: Array in faces:
		var p: Array = f[0]
		var nm: Vector3 = f[1]
		var cc: Array = f[2]
		var sn := Mats.stored_normal(nm)
		for tri: Array in [[0, 1, 2], [0, 2, 3]]:
			var a: Vector3 = p[tri[0]]
			var b: Vector3 = p[tri[1]]
			var d: Vector3 = p[tri[2]]
			if (b - a).cross(d - a).dot(nm) > 0.0:
				v.append_array([a, d, b])
				c.append_array([cc[tri[0]], cc[tri[2]], cc[tri[1]]])
			else:
				v.append_array([a, b, d])
				c.append_array([cc[tri[0]], cc[tri[1]], cc[tri[2]]])
			n.append_array([sn, sn, sn])


## The skin inside a weatherboarded ruin's frame (boards nailed to the
## studs' backs) at `z` (its face), `pitch` a board, burned lower than the
## line outside (`runs`) and more raggedly: the fire was in the building.
## Charred black near its own line, scorched below. Returns its line as
## runs, as the outside's are.
static func _ruin_skin(k: BuildingKit, L: float, gaps: Array, runs: Array, bits: RandomNumberGenerator, z: float, pitch: float, wood: Color, char_col: Color, timber: Color) -> Array:
	var half := L * 0.5
	var line: Array = []
	var drift := bits.randf_range(0.1, 0.4)
	var x := -half
	while x < half - 0.001:
		var w := minf(0.1, half - x)
		drift = clampf(drift * 0.8 + bits.randf_range(-0.12, 0.14), 0.05, 0.7)
		var base := _ruin_base(gaps, x + w * 0.5)
		var top := maxf(base + 0.02, _ruin_top_at(runs, x + w * 0.5, base) - drift - bits.randf_range(0.0, 0.08))
		line.append([x, x + w, base, top, wood, 0])
		x += w
	var yb := 0.34 + floorf((RUIN_CUT - 0.34) / pitch) * pitch
	while yb < RUIN_TOP - 0.02:
		var lo := maxf(yb, RUIN_CUT)
		var hi := minf(yb + pitch, RUIN_TOP)
		if hi - lo >= 0.05:
			var a := NAN
			for i in line.size() + 1:
				var r: Array = line[i] if i < line.size() else []
				var ok := not r.is_empty() and float(r[3]) >= lo + (hi - lo) * 0.6 and float(r[2]) <= lo + 0.03
				if not r.is_empty():
					for g: Rect2 in gaps:
						var m := (float(r[0]) + float(r[1])) * 0.5
						if m > g.position.x and m < g.end.x and lo < g.end.y and hi > g.position.y:
							ok = false
				if ok and is_nan(a):
					a = float(r[0])
				elif not ok and not is_nan(a):
					var b := float(line[i - 1][1])
					# (the fire was in the room: the skin smoked dark all over)
					var col := wood.lerp(Color(0.12, 0.08, 0.05), 0.85)
					k.block(Vector3(b - a, hi - lo, 0.02), Vector3((a + b) * 0.5, (lo + hi) * 0.5, z + 0.01), "wood", col, Vector3.ZERO, false)
					# (its ends charred black where they burned)
					for e: Vector2 in [Vector2(a, 1.0), Vector2(b, -1.0)]:
						if absf(e.x) < half - 0.01:
							var cl := minf(bits.randf_range(0.03, 0.09), (b - a) * 0.4)
							k.block(Vector3(cl, (hi - lo) * bits.randf_range(0.7, 1.0), 0.022), Vector3(e.x + e.y * cl * 0.5, lo + (hi - lo) * 0.45, z + 0.01), "charred", char_col.lerp(timber, bits.randf_range(0.0, 0.2)), Vector3(0, 0, bits.randf_range(-0.1, 0.1)), false)
					a = NAN
		yb += pitch
	return line


## A ruined room's plaster, in the room's face kit (+z into the room), up to
## RUIN_LINED round the openings in `gaps`, in `paint`: a few grids whose
## vertex colours' alpha carries (Mats, plaster_loss) where the fire and the
## water did most to it (under the break, round the openings, into the
## house's corners: the shader breaks more of it away there, less mid-wall)
## and whose colour the smoke that blackened it: soot-black from about a metre and a half
## up, where the smoke hung under the ceiling, with a grey-brown tide line at
## the smoke's lowest and a dirtier wash below; and in plumes up from the
## openings it poured out of. A stone house's plaster is on rubble stone.
func _ruin_lining(k: BuildingKit, L: float, gaps: Array, paint: Color, stone := false) -> void:
	var kind := "ruin_plaster_stone" if stone else "ruin_plaster"
	var tint := Mats.tint_for(kind, paint)
	# (the room's ends are the wall's the other way round)
	var c_lo := 1.0 if ends & 2 else 0.0
	var c_hi := 1.0 if ends & 1 else 0.0
	var room_gaps: Array = []
	for g: Rect2 in gaps:
		room_gaps.append(Rect2(-g.end.x, g.position.y, g.size.x, g.size.y))
	# (where the smoke settled: its lowest line wanders a little along the wall)
	var tide := 1.1 + float(hash(Vector2i(roundi(L * 100.0), ends)) & 127) * 0.0016
	var shade := func(p: Vector2) -> Color:
		var worse := smoothstep(RUIN_LINED - 0.85, RUIN_LINED, p.y)
		var line := tide + 0.06 * sin(p.x * 1.7 + tide * 9.0)
		# (feathering down over a hand's span and more, never quite black:
		# soot is a charcoal grey)
		var smoke := smoothstep(line - 0.1, line + 0.55, p.y) * 0.6
		smoke = maxf(smoke, 0.26 * exp(-pow((p.y - line) / 0.14, 2.0)) + 0.14 * smoothstep(0.2, line, p.y))
		for g: Rect2 in room_gaps:
			var d := Vector2(maxf(maxf(g.position.x - p.x, p.x - g.end.x), 0.0), maxf(maxf(g.position.y - p.y, p.y - g.end.y), 0.0)).length()
			worse = maxf(worse, (1.0 - smoothstep(0.0, 0.5, d)) * 0.85)
			if p.y > g.end.y - 0.05:
				var spread := g.size.x * 0.5 + 0.1 + (p.y - g.end.y) * 0.6
				smoke = maxf(smoke, (1.0 - smoothstep(0.55, 1.0, absf(p.x - g.get_center().x) / spread)) * 0.74)
		worse = maxf(worse, (1.0 - smoothstep(0.0, 0.6, p.x + L * 0.5)) * c_lo)
		worse = maxf(worse, (1.0 - smoothstep(0.0, 0.6, L * 0.5 - p.x)) * c_hi)
		# (the paint darkened brown-black by the smoke; its alpha how sound)
		var m := 1.0 - clampf(smoke, 0.0, 1.0)
		var t := Color(tint.r * m, tint.g * m * 0.95, tint.b * m * 0.88)
		if not Mats.per_material:
			t = t.srgb_to_linear()
		return Mats.stored_color(Color(t.r / Mats.VC_K, t.g / Mats.VC_K, t.b / Mats.VC_K, 1.0 - clampf(worse, 0.0, 1.0)))
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var c := PackedColorArray()
	var facing := Mats.stored_normal(Vector3.BACK)
	for r: Rect2 in BuildingFurnishings.panels(Rect2(-L * 0.5, 0.0, L, RUIN_LINED), room_gaps):
		if r.size.x < 0.005 or r.size.y < 0.005:
			continue
		var cols := maxi(1, ceili(r.size.x / 0.36))
		var rows := maxi(1, ceili(r.size.y / 0.2))
		var at := PackedVector3Array()
		var sh := PackedColorArray()
		for j in rows + 1:
			for i in cols + 1:
				var p := Vector2(r.position.x + r.size.x * i / cols, r.position.y + r.size.y * j / rows)
				at.append(Vector3(p.x, p.y, 0.006))
				sh.append(shade.call(p))
		for j in rows:
			for i in cols:
				var a0 := j * (cols + 1) + i
				for tri: Array in [[a0, a0 + cols + 2, a0 + 1], [a0, a0 + cols + 1, a0 + cols + 2]]:
					for q: int in tri:
						v.append(at[q])
						c.append(sh[q])
						n.append(facing)
	if not v.is_empty():
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = v
		arrays[Mesh.ARRAY_NORMAL] = n
		arrays[Mesh.ARRAY_COLOR] = c
		var mesh := ArrayMesh.new()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		Mats.keep_arrays(mesh, arrays, true)
		k.part_with(mesh, Mats.vc_variant(Mats.get_mat(kind)), Transform3D.IDENTITY, Color(1, 1, 1), false)
	# the skirting, grimed
	for run: Vector2 in BuildingWalls.runs(-L * 0.5, L * 0.5, 0.0, 0.1, room_gaps):
		if run.y - run.x > 0.05:
			k.plate(Vector3(run.y - run.x, 0.1, 0.018), Vector3((run.x + run.y) * 0.5, 0.05, 0.012), "paint", Color(0.86, 0.84, 0.78).darkened(0.62))


## A render's broken sheet along a run of its edge (`segs`, each [x from, x
## to, base, top at each end, the face's colour, the break's, the lip]), in
## one mesh (its colours in its vertices): the face up to a lip under its
## edge, and over that the fresh break, its thickness from `z0` to `z0 + dz`
## (the face) showing along the top and at each end where it stops.
static func _ruin_render_strip(k: BuildingKit, segs: Array, z0: float, dz: float, kind: String) -> void:
	if segs.is_empty():
		return
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var c := PackedColorArray()
	var out := signf(dz)
	var zf := z0 + dz
	var zl := zf - out * 0.0015
	var zb := z0 + out * 0.0015
	var pack := func(col: Color) -> Color:
		var t := Mats.tint_for(kind, col)
		if not Mats.per_material:
			t = t.srgb_to_linear()
		return Mats.stored_color(Color(t.r / Mats.VC_K, t.g / Mats.VC_K, t.b / Mats.VC_K))
	var quad := func(p: Array, nm: Vector3, col: Color) -> void:
		var sn := Mats.stored_normal(nm)
		for tri: Array in [[p[0], p[1], p[2]], [p[0], p[2], p[3]]]:
			var a: Vector3 = tri[0]
			var b: Vector3 = tri[1]
			var cc: Vector3 = tri[2]
			if (b - a).cross(cc - a).dot(nm) > 0.0:
				v.append_array([a, cc, b])
			else:
				v.append_array([a, b, cc])
			n.append_array([sn, sn, sn])
			c.append_array([col, col, col])
	for i in segs.size():
		var sg: Array = segs[i]
		var a: float = sg[0]
		var b: float = sg[1]
		var base: float = sg[2]
		var ya: float = sg[3]
		var yb: float = sg[4]
		var face: Color = pack.call(sg[5])
		var brk: Color = pack.call(sg[6])
		var lip: float = sg[7]
		var la := maxf(ya - lip, base)
		var lb := maxf(yb - lip, base)
		if maxf(la, lb) > base + 0.002:
			quad.call([Vector3(a, base, zf), Vector3(b, base, zf), Vector3(b, lb, zf), Vector3(a, la, zf)], Vector3(0, 0, out), face)
		quad.call([Vector3(a, la, zl), Vector3(b, lb, zl), Vector3(b, yb, zl), Vector3(a, ya, zl)], Vector3(0, 0, out), brk)
		var up := Vector3(b - a, yb - ya, 0.0).cross(Vector3(0, 0, -out)).normalized()
		if up.y < 0.0:
			up = -up
		quad.call([Vector3(a, ya, zb), Vector3(b, yb, zb), Vector3(b, yb, zl), Vector3(a, ya, zl)], up, brk)
		# (an end where the next piece doesn't carry on from it)
		var prev: Array = segs[i - 1] if i > 0 else []
		if prev.is_empty() or absf(float(prev[1]) - a) > 0.001 or absf(float(prev[4]) - ya) > 0.002:
			quad.call([Vector3(a, base, zb), Vector3(a, base, zf), Vector3(a, ya, zf), Vector3(a, ya, zb)], Vector3(-1, 0, 0), brk)
		var next: Array = segs[i + 1] if i < segs.size() - 1 else []
		if next.is_empty() or absf(float(next[0]) - b) > 0.001 or absf(float(next[3]) - yb) > 0.002:
			quad.call([Vector3(b, base, zb), Vector3(b, base, zf), Vector3(b, yb, zf), Vector3(b, yb, zb)], Vector3(1, 0, 0), brk)
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = v
	arrays[Mesh.ARRAY_NORMAL] = n
	arrays[Mesh.ARRAY_COLOR] = c
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	Mats.keep_arrays(mesh, arrays, true)
	k.part_with(mesh, Mats.vc_variant(Mats.get_mat(kind)), Transform3D.IDENTITY, Color(1, 1, 1), false)


## A weatherboarded ruin's wall above its body (its `runs`, from _ruin_burn),
## in a kit at the wall's middle (local +z out): what a timber frame looks
## like once the fire has been through it. The studs stand charred, each to
## its own height, some above the boards and some burned to stumps, their
## tops gone to a point (charcoal eats in from both faces); the boards nailed
## across them are each burned back to their own length along the line the
## fire reached, the paint blistered dark near it, the ends charred and
## tapering (the upper edge goes first: flames climb); here and there a board
## that lost its nails at one end hangs off the other; where the frame stood
## on the wall's body, or on an opening's head, its charred sole and the ash
## and charcoal that fell into it; and the boards below that didn't burn
## through scorched. (Charred timber is `charred`: cracked to charcoal.)
func _ruin_timber(k: BuildingKit, L: float, material: String, wall: Color, gaps: Array, runs: Array, bits: RandomNumberGenerator, th: float, lined: bool) -> void:
	var half := L * 0.5
	var face := th * 0.5
	var surface := BuildingMaterials.surface(material)
	var pitch: float = BuildingMaterials.value(material, "boards", 0.24)
	# (charcoal is a dark grey, not black: it catches the light in its
	# cracks, see "charred")
	var char_col := Color(0.15, 0.14, 0.13)
	var timber := Color(0.16, 0.12, 0.09)
	# (the scorched boards, in one mesh: see _scorch_board; those burned to
	# charcoal in another)
	var sv := PackedVector3Array()
	var sn := PackedVector3Array()
	var sc_c := PackedColorArray()
	var ch_v := PackedVector3Array()
	var ch_n := PackedVector3Array()
	var ch_c := PackedColorArray()
	# the wall is a frame with a skin either side (its boards outside, boards
	# inside too), so above its body it's hollow: between the skins, where
	# the frame stood on the body (on an opening's head, where that's higher),
	# its charred sole along each skin and the charcoal and ash that fell
	# into it as it burned, black, in lengths (none across an opening's
	# edge), lying unevenly
	var edges: Array[float] = [-half, half]
	for g: Rect2 in gaps:
		edges.append_array([clampf(g.position.x, -half, half), clampf(g.end.x, -half, half)])
	edges.sort()
	for i in edges.size() - 1:
		var x := edges[i]
		while x < edges[i + 1] - 0.02:
			var w := minf(bits.randf_range(0.3, 0.8), edges[i + 1] - x)
			if edges[i + 1] - (x + w) < 0.1:
				w = edges[i + 1] - x
			var base := _ruin_base(gaps, x + w * 0.5)
			var ph := bits.randf_range(0.01, 0.035)
			k.block(Vector3(w, ph, th - 0.05), Vector3(x + w * 0.5, base + ph * 0.5 - 0.006, 0.0), "charred", char_col.darkened(bits.randf_range(0.2, 0.5)),
				Vector3(bits.randf_range(-0.03, 0.03), 0.0, bits.randf_range(-0.02, 0.02)), false)
			for zs: float in [face - 0.055, -face + 0.055]:
				k.block(Vector3(w, 0.045, 0.06), Vector3(x + w * 0.5, base + 0.02, zs), "charred", char_col.lerp(timber, bits.randf_range(0.0, 0.2)),
					Vector3(bits.randf_range(-0.03, 0.03), 0.0, 0.0), false)
			x += w
	# and on it what fell into the wall as it burned: charred ends of
	# boards, lying every way
	for i in int(L * 0.8):
		var bx := bits.randf_range(-half + 0.2, half - 0.2)
		var bl := bits.randf_range(0.12, 0.3)
		k.block(Vector3(bl, bits.randf_range(0.02, 0.035), bits.randf_range(0.05, 0.09)), Vector3(bx, _ruin_base(gaps, bx) + 0.04, bits.randf_range(-face + 0.14, face - 0.14)), "charred",
			char_col.darkened(bits.randf_range(0.0, 0.3)), Vector3(bits.randf_range(-0.15, 0.15), bits.randf() * TAU, bits.randf_range(-0.1, 0.1)), false)
	# the skin inside, boards nailed to the studs' backs: the fire was in the
	# building, so it burned lower than the outside's, raggedly, and scorched
	# the boards under it as the outside's are
	var inside_v := _ruin_skin(k, L, gaps, runs, bits, -face, pitch, Color(0.34, 0.27, 0.19), char_col, timber)
	# and the room's side of the body under it, scorched from that line down
	# as the outside is (the fire was in the room), into the paint
	var inner_edge := func(x: float) -> float:
		var t := 0.0
		for dx: float in [-0.3, -0.15, 0.0, 0.15, 0.3]:
			t += _ruin_top_at(inside_v, x + dx, RUIN_CUT)
		return t * 0.2
	var iy := 0.34 + floorf((RUIN_CUT - 0.34) / pitch) * pitch
	for course in 6:
		var lo := iy - pitch * float(course)
		var hi := minf(lo + pitch, RUIN_CUT)
		if lo < 0.4:
			break
		var x := -half
		while x < half - 0.05:
			var w := minf(bits.randf_range(0.35, 0.9), half - x)
			if half - (x + w) < 0.15:
				w = half - x
			var clear := true
			for g: Rect2 in gaps:
				if x < g.end.x + 0.02 and x + w > g.position.x - 0.02 and lo < g.end.y and hi > g.position.y:
					clear = false
			if clear and hi - lo > 0.05:
				_scorch_board(sv, sn, sc_c, surface, x, x + w, lo, hi, -face - 0.004, -face + 0.016, inner_edge, _crown_color(x + w * 0.5, wall), 0.0, -1.0, false)
			x += w
	# the studs: one at each end, either side of an opening, and a stride
	# apart between (as a carpenter sets them out, near enough)
	var studs: Array[float] = [-half + 0.035, half - 0.035]
	for g: Rect2 in gaps:
		for e: float in [g.position.x - 0.03, g.end.x + 0.03]:
			if e > -half + 0.1 and e < half - 0.1:
				studs.append(e)
	var sx := -half + bits.randf_range(0.45, 0.62)
	while sx < half - 0.25:
		var clear := true
		for s: float in studs:
			if absf(s - sx) < 0.22:
				clear = false
		if clear:
			studs.append(sx)
		sx += bits.randf_range(0.52, 0.64)
	# (a stud a hand deep behind the boards; a house's wall is framed again
	# behind the plaster of its rooms, a barn's isn't)
	var rows: Array[float] = [face - 0.022 - 0.045]
	if lined:
		rows.append(-face + 0.045)
	for s: float in studs:
		var base := _ruin_base(gaps, s)
		var line := _ruin_top_at(runs, s, base)
		var corner := absf(s) > half - 0.06
		var top := line + bits.randf_range(-0.3, 0.45) + (0.15 if corner else 0.0)
		if not corner and bits.randf() < 0.35:
			top = base + bits.randf_range(0.06, 0.3)  # burned to a stump
		top = minf(top, RUIN_TOP - 0.03)
		if top - base < 0.05:
			continue
		# (charcoal, cracked, and greyed with ash in places: never one flat
		# black)
		var sc := char_col.lerp(timber, bits.randf_range(0.05, 0.35)).lerp(Color(0.36, 0.34, 0.32), bits.randf_range(0.1, 0.45))
		var lean := bits.randf_range(-0.035, 0.035)
		for z: float in rows:
			var st := top if z == rows[0] else minf(top, base + (top - base) * bits.randf_range(0.6, 1.0))
			k.block(Vector3(0.045, st - base, 0.09), Vector3(s, (base + st) * 0.5, z), "charred", sc, Vector3(0, 0, lean), false)
			k.block(Vector3(0.032, 0.032, 0.09), Vector3(s - sin(lean) * (st - base) * 0.5, st, z), "charred", sc, Vector3(0, 0, PI * 0.25), false)
	# where it closes a corner (its crown runs on past its ends: see
	# _ruin_corner), the corner post, the heaviest timber in the frame,
	# standing charred over the corner's own charred plate
	for r: Array in runs:
		if float(r[0]) < half - 0.001 and float(r[1]) > -half + 0.001:
			continue
		var cx := (float(r[0]) + float(r[1])) * 0.5
		var cbase: float = r[2]
		var ctop := minf(float(r[3]) + bits.randf_range(0.05, 0.3), RUIN_TOP - 0.03)
		var cc := char_col.lerp(timber, bits.randf_range(0.05, 0.3)).lerp(Color(0.36, 0.34, 0.32), bits.randf_range(0.1, 0.4))
		k.block(Vector3(0.2, bits.randf_range(0.025, 0.045), th - 0.02), Vector3(cx, cbase + 0.012, -0.01), "charred", char_col.darkened(0.45), Vector3.ZERO, false)
		k.block(Vector3(0.12, ctop - cbase, 0.12), Vector3(cx, (cbase + ctop) * 0.5, face - 0.08), "charred", cc, Vector3.ZERO, false)
		k.block(Vector3(0.085, 0.085, 0.12), Vector3(cx, ctop, face - 0.08), "charred", cc, Vector3(0, 0, PI * 0.25), false)
	# the boards, course by course from the body's top: present where the
	# fire's line stays above most of the board's height (each board its own
	# share of it), clear of an opening
	var boards: Array = []  # the boards left: [x0, x1, y0, y1, z0, z1, paint, smoke]
	var yb := 0.34 + floorf((RUIN_CUT - 0.34) / pitch) * pitch
	var step := 0.05
	while yb < RUIN_TOP - 0.02:
		var lo := maxf(yb, RUIN_CUT)
		var hi := minf(yb + pitch, RUIN_TOP)
		if hi - lo < 0.05:
			yb += pitch
			continue
		var need := lo + (hi - lo) * bits.randf_range(0.45, 0.85)
		var spans: Array[Vector2] = []
		var a := NAN
		var x := -half
		while x < half - 0.001:
			var mid := x + step * 0.5
			var ok := _ruin_top_at(runs, mid, RUIN_CUT) >= need and _ruin_base(gaps, mid) <= lo + 0.03
			for g: Rect2 in gaps:
				if mid > g.position.x and mid < g.end.x and lo < g.end.y and hi > g.position.y:
					ok = false
			if ok and is_nan(a):
				a = x
			elif not ok and not is_nan(a):
				spans.append(Vector2(a, x))
				a = NAN
			x += step
		if not is_nan(a):
			spans.append(Vector2(a, half))
		for si in spans.size():
			# (each board burned back as far as it did, not to a line: one
			# that caught well goes shorter than the one over it)
			var sp: Vector2 = spans[si]
			var moved := Vector2(sp.x + bits.randf_range(-0.12, 0.22), sp.y - bits.randf_range(-0.12, 0.22))
			moved = Vector2(maxf(moved.x, -half), minf(moved.y, half))
			if sp.x <= -half + 0.001:
				moved.x = sp.x
			if sp.y >= half - 0.001:
				moved.y = sp.y
			for g: Rect2 in gaps:
				if lo < g.end.y and hi > g.position.y and moved.x < g.end.x and moved.y > g.position.x:
					moved = sp
			if moved.y - moved.x >= 0.08:
				sp = moved
			if sp.y - sp.x < 0.08:
				continue
			var mid := (sp.x + sp.y) * 0.5
			# (each length of board as near as the fire came to it: see
			# _scorch_board)
			var col := _crown_color(mid, wall)
			var bx0 := sp.x
			while bx0 < sp.y - 0.02:
				var bw := minf(bits.randf_range(0.3, 0.7), sp.y - bx0)
				if sp.y - (bx0 + bw) < 0.12:
					bw = sp.y - bx0
				var smoke := 0.0
				for g: Rect2 in gaps:
					if bx0 < g.end.x + 0.15 and bx0 + bw > g.position.x - 0.15 and lo >= g.end.y - 0.01:
						smoke = 0.3
				# (drawn once the burned edge is known: see below)
				boards.append([bx0, bx0 + bw, lo, hi, face - 0.022, face, col, smoke])
				if absf(lo - yb) < 0.001:
					boards.append([bx0, bx0 + bw, yb - 0.011, yb + 0.011, face, face + 0.016, col.darkened(0.12), smoke])
				bx0 += bw
			for e: Vector2 in [Vector2(sp.x, -1.0), Vector2(sp.y, 1.0)]:
				# (how far it could reach on before the wall's end or an
				# opening: there it was sawn, not burned)
				var room := half - 0.01 - e.y * e.x
				for g: Rect2 in gaps:
					if lo < g.end.y and hi > g.position.y:
						var edge2 := g.position.x if e.y > 0.0 else g.end.x
						var d := (edge2 - e.x) * e.y
						if d > -0.01:
							room = minf(room, d - 0.01)
				if room < 0.04:
					continue
				# the end charred and tapering: the flames climbed, so the
				# upper edge burned back furthest and the lower reaches on
				# past it
				var cl := minf(bits.randf_range(0.03, 0.08), (sp.y - sp.x) * 0.3)
				k.block(Vector3(cl, hi - lo, 0.024), Vector3(e.x - e.y * cl * 0.5, (lo + hi) * 0.5, face - 0.011), "charred", char_col, Vector3.ZERO, false)
				var reach := minf(bits.randf_range(0.03, 0.15), room)
				# (not every end burned to a taper: some just to a black edge)
				if reach > 0.02 and bits.randf() < 0.65:
					var q := bits.randi_range(1, 3)
					var tip := PackedVector2Array([Vector2(-0.5, -0.5), Vector2(0.5, -0.5), Vector2(-0.5 + float(q) * 0.25, 0.5), Vector2(-0.5, 0.5)])
					# (the shape reaches right: turned round for an end that reaches left)
					k.part(BuildingKit.extrusion("char_tip|%d" % q, tip, 1.0), "charred", Mats.place(Vector3(e.x + e.y * reach * 0.5, (lo + hi) * 0.5, face - 0.011),
						Vector3(0, 0.0 if e.y > 0.0 else PI, bits.randf_range(-0.06, 0.06)), Vector3(reach, hi - lo, 0.02)), char_col.lerp(timber, bits.randf_range(0.0, 0.25)), false)
		yb += pitch
	# how high the boards still stand along the wall (the burned edge, as the
	# boards left it, smoothed by a board's length or so: the heat that
	# burned them off scorched what's below, whatever length it was in)
	# (worked out once every 5 cm along the wall)
	var stand := PackedFloat32Array()
	stand.resize(ceili(L / 0.05) + 1)
	stand.fill(RUIN_CUT)
	for b: Array in boards:
		for q in range(maxi(0, ceili((float(b[0]) + half) / 0.05)), mini(stand.size(), ceili((float(b[1]) + half) / 0.05))):
			stand[q] = maxf(stand[q], float(b[3]))
	var edge := func(x: float) -> float:
		var t := 0.0
		for dx: float in [-0.45, -0.3, -0.15, 0.0, 0.15, 0.3, 0.45]:
			t += stand[clampi(roundi((x + dx + half) / 0.05), 0, stand.size() - 1)]
		return t / 7.0
	# (a board up at the burned edge is charcoal: in the charred surface,
	# cracked; the rest in the wall's own, the paint)
	for b: Array in boards:
		var top_d: float = minf(float(edge.call(b[0])), float(edge.call(b[1]))) - float(b[3])
		if top_d < 0.14:
			_scorch_board(ch_v, ch_n, ch_c, "charred", b[0], b[1], b[2], b[3], b[4], b[5], edge, b[6], b[7])
		else:
			_scorch_board(sv, sn, sc_c, surface, b[0], b[1], b[2], b[3], b[4], b[5], edge, b[6], b[7])
	# and below where the frame burned out, the boards that didn't burn
	# through, each length as near as the fire came over it (_scorch): black
	# under the burn, scorched brown, then the paint blistered and peeling
	# for a metre and more down, duller to the sound paint below; smoke up
	# over an opening. Each over its own lap (so the lap shadow is its own),
	# in lengths as the boards lie, clear of an opening.
	var by := 0.34 + floorf((RUIN_CUT - 0.34) / pitch) * pitch
	for course in 6:
		var lo := by - pitch * float(course)
		var hi := minf(lo + pitch, RUIN_CUT)
		if lo < 0.4:
			break
		var x := -half
		while x < half - 0.05:
			var w := minf(bits.randf_range(0.35, 0.9), half - x)
			if half - (x + w) < 0.15:
				w = half - x
			var mid := x + w * 0.5
			var near := minf(_ruin_top_at(runs, x + 0.02, RUIN_CUT), _ruin_top_at(runs, x + w - 0.02, RUIN_CUT)) - hi
			var clear := true
			var smoke := 0.0
			for g: Rect2 in gaps:
				if x < g.end.x + 0.02 and x + w > g.position.x - 0.02 and lo - 0.011 < g.end.y and hi > g.position.y:
					clear = false
				if x < g.end.x + 0.2 and x + w > g.position.x - 0.2 and lo >= g.end.y - 0.3:
					smoke = 0.2
			if clear and hi - lo > 0.05 and near < 2.4:
				# (over its lap, up under the next board's, or to the body's top)
				var b0 := lo - 0.011
				var b1 := hi if hi >= RUIN_CUT - 0.001 else hi - 0.011
				_scorch_board(sv, sn, sc_c, surface, x, x + w, b0, b1, face - 0.01, face + 0.018, edge, _crown_color(mid, wall), smoke, 1.0, false)
			x += w
	for group: Array in [[sv, sn, sc_c, surface], [ch_v, ch_n, ch_c, "charred"]]:
		if (group[0] as PackedVector3Array).is_empty():
			continue
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = group[0]
		arrays[Mesh.ARRAY_NORMAL] = group[1]
		arrays[Mesh.ARRAY_COLOR] = group[2]
		var mesh := ArrayMesh.new()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		Mats.keep_arrays(mesh, arrays, true)
		k.part_with(mesh, Mats.vc_variant(Mats.get_mat(group[3])), Transform3D.IDENTITY, Color(1, 1, 1), false)


## (server) This wall's or roof's lamps are out (see house_dark). Whether
## they were on till now.
func go_dark() -> bool:
	if dark or gone:
		return false
	dark = true
	net_dirty = true
	world.push_props(self, {"dark": true})
	if world.has_view and model and _lit_glass:
		_rebuild_model()
	return true


## Whether `p` is on this floor (or within `margin` of its edge, where its
## walls stand).
func _covers(p: Vector3, margin: float) -> bool:
	var q := Basis(Vector3.UP, yaw).inverse() * (p - position)
	return absf(q.x) <= size.x * 0.5 + margin and absf(q.z) <= size.z * 0.5 + margin


## (view) A tree or a car rebuilt as what the fire left of it; a house's wall
## or roof with its lamps out.
func _rebuild_model() -> void:
	if world and world.structure_view:
		world.structure_view.unbatch(self)
	if not skind in [StructureKind.TREE, StructureKind.CAR, StructureKind.HOUSE_WALL, StructureKind.ROOF, StructureKind.BRIDGE]:
		return
	_finish_job()
	if model == null:
		return
	model.queue_free()
	_char_mats.clear()
	_lit_glass = false
	_build_model()
	_apply_tilt()
	_draw_holes()
	model.visible = view_active
	_char = 0.0  # (built charred black already)
	_char_set = -1.0


## (view) Where the flames are: [centre (local), half extents].
func _fire_box() -> Array:
	match skind:
		StructureKind.TREE:
			if variant & 1:
				return [Vector3(0, 2.6, 0), Vector3(1.1, 1.3, 1.1)]
			return [Vector3(0, 3.8, 0), Vector3(1.4, 2.3, 1.4)]
		StructureKind.LOW_WALL:
			return [Vector3(0, 0.6, 0), Vector3(size.x * 0.48, 0.5, 0.35)]
		StructureKind.CRATES:
			return [Vector3(0, 0.7 if variant == 0 else 1.1, 0), Vector3(foot.x * 0.8, 0.6 if variant == 0 else 1.0, foot.y * 0.8)]
		StructureKind.WATCHTOWER:
			return [Vector3(0, 3.6, 0), Vector3(1.4, 3.0, 1.4)]
		StructureKind.ROOF:
			if _roof_form.has("pitch") and not _roof_form.has("flat"):
				# (the fire that's through the roof shows along the ridge, where
				# the hot gas under it finds its way out first; the slopes burn
				# through in vents of their own: _vents_view)
				# (sized as the roof, for its smoke and light; _burn_view keeps its
				# flames to the ridge)
				var ridge := float(_roof_form.h) + tan(deg_to_rad(float(_roof_form.pitch))) * float(_roof_form.W) * 0.5
				return [Vector3(0, ridge - 0.3, 0), Vector3(size.x * 0.4, 0.3, size.z * 0.4)]
			return [Vector3(0, size.y + 1.0, 0), Vector3(size.x * 0.4, 0.9, size.z * 0.4)]
		StructureKind.CAR:
			return [Vector3(0, 0.9, 0.3), Vector3(0.75, 0.45, 1.5)]
		StructureKind.WRECK, StructureKind.RUBBLE:
			if skind == StructureKind.WRECK and _wreck_engine_deck.is_finite():
				return [model.transform * _wreck_engine_deck, Vector3(0.55, 0.45, 0.55)]
			var ws := size if size != Vector3.ONE else Vector3(3.4, 2.0, 6.2)
			if skind == StructureKind.RUBBLE:
				ws.y = 0.0  # (its size.y names what it's of, see _rubble_of)
			return [Vector3(0, ws.y * 0.6, 0), Vector3(ws.x * 0.32, ws.y * 0.35, ws.z * 0.3)]
		StructureKind.BUNKER:
			return [Vector3(0, 2.7, 0), Vector3(2.4, 0.4, 2.4)]
		StructureKind.CAMO_NET:
			return [Vector3(0, 2.0, 0), Vector3(2.6, 0.45, 2.6)]
		StructureKind.BARRICADE:
			return [Vector3(0, 0.7, 0), Vector3(size.x * 0.45, 0.45, 0.35)]
		StructureKind.AMMO_CACHE:
			return [Vector3(0, 0.8, 0.15), Vector3(1.1, 0.5, 0.5)]
	return [Vector3(0, minf(_vis_height(), 3.0) * 0.5, 0), Vector3(foot.x * 0.8, minf(_vis_height(), 3.0) * 0.45, foot.y * 0.8)]


## (view) The flames follow the burn: lit, roaring, dying down, then smoke
## drifting off what's left.
func _burn_view() -> void:
	if not world.has_view or not view_active or model == null or world.fx == null or world.fx.vfx == null:
		return
	var lvl := int(burn * 24.0)
	if lvl == _fire_shown:
		return
	var was := _fire_shown
	_fire_shown = lvl
	if burn > 0.0:
		set_process(true)
		if _fire_fx == null:
			var box := _fire_box()
			var smoke := Vfx.SMOKE_FUEL if skind in [StructureKind.CAR, StructureKind.WRECK, StructureKind.RUBBLE, StructureKind.BARRICADE] else (Vfx.SMOKE_LEAVES if skind == StructureKind.TREE or (skind == StructureKind.LOW_WALL) else Vfx.SMOKE_WOOD)
			_fire_fx = world.fx.vfx.make_fire(box[1], smoke, skind == StructureKind.WRECK and _wreck_engine_deck.is_finite())
			world.fx.vfx.add_child(_fire_fx)
			_fire_fx.global_transform = Transform3D(Basis(Vector3.UP, yaw), to_global(box[0]))
			_fire_fx.set_meta(&"melts", self)  # (its heat melts the snow off it: SnowMelt)
			if _roof_burns():
				var rf := _roof_form
				var run := float(rf.L) * (0.14 if rf.hipped else 0.22)
				var strip := Vector3(run, 0.2, 0.3) if absf(float(rf.ang)) < 0.1 else Vector3(0.3, 0.2, run)
				var fl := _fire_fx.get_node("Fire") as GeometryInstance3D
				Vfx.pm_set(fl, &"emission_box_extents", strip)
				# (most of the flame comes out of the vents as the fire burns
				# through: along the ridge only a few tongues lick up, here and
				# there, not a row of them)
				var n := maxi(6, int(fl.get(&"amount")) / 4)
				fl.set(&"amount", n)
				fl.set_meta(&"amount", n)
				_draw_over_roof(_fire_fx)
		world.fx.vfx.set_fire(_fire_fx, burn)
		if skind == StructureKind.ROOF:
			_window_fires_view()
	elif _fire_fx and was > 0:
		_vents_out()
		# out: it smoulders a while, then the smoke thins away
		world.fx.vfx.smoulder(_fire_fx, 150.0 if skind == StructureKind.WRECK else (45.0 if skind in [StructureKind.RUBBLE, StructureKind.CAR] else 30.0))
		_fire_fx = null
		for wf in _window_fires:
			world.fx.vfx.smoulder(wf, 25.0, false)
		_window_fires.clear()


## (view, a roof) The house under a burning roof is burning too: once it's
## well alight, flames lick out of the tops of its windows and doorways and
## smoke rolls up the wall over them, the way a house fire vents (the roof's
## own flames carry the light; these add none). As the roof dies down so do
## they.
var _window_fires: Array = []
var _windows_lit := false
## (view, a burning pitched roof) Where the fire burns through the roof: one
## vent and then another opening in the slopes as the fire under them takes
## the battens and the tiles fall in, each a ragged black hole with its
## charred edges glowing, flames and smoke pouring out of it, the tiles above
## it sooted. [fire, opens at (of _char), centre (local), widest radius]
var _vents: Array = []
const WINDOW_FIRES := 5


func _vents_view() -> void:
	if _vents.is_empty():
		var rf := _roof_form
		if not rf.has("pitch") or rf.has("flat"):
			return
		var L := float(rf.L)
		var W := float(rf.W)
		var slope := tan(deg_to_rad(float(rf.pitch)))
		var rng := RandomNumberGenerator.new()
		rng.seed = eid * 2654435761 + 17
		var n := clampi(int(L * W / 18.0), 2, 4)
		for i in n:
			# spread along the roof, on either slope, between eaves and ridge
			var along := (float(i) + 0.5) / float(n) * L * 0.8 - L * 0.4 + rng.randf_range(-0.4, 0.4)
			var across := (1.0 if (i + int(eid)) % 2 == 0 else -1.0) * W * 0.5 * rng.randf_range(0.25, 0.6)
			var y := float(rf.h) + slope * (W * 0.5 - absf(across))
			if rf.hipped:
				y = minf(y, float(rf.h) + slope * (L * 0.5 - absf(along)))
			var at := Basis(Vector3.UP, float(rf.ang)) * Vector3(along, 0.0, across)
			at.y = y
			_vents.append([null, 0.05 + 0.6 * float(i) / float(n) + rng.randf_range(0.0, 0.08), at, rng.randf_range(0.7, 1.15)])
	for v in _vents:
		var open := clampf((_char - float(v[1])) / 0.25, 0.0, 1.0)
		if open <= 0.0:
			continue
		if v[0] == null:
			var r: float = v[3]
			var vf: Node3D = world.fx.vfx.make_fire(Vector3(r * 0.8, 0.45, r * 0.8), Vfx.SMOKE_WOOD)
			vf.set_meta(&"unlit", true)
			world.fx.vfx.add_child(vf)
			vf.global_transform = Transform3D(Basis(Vector3.UP, yaw), to_global(v[2] + Vector3(0, 0.25, 0)))
			vf.visible = view_active
			_draw_over_roof(vf)
			v[0] = vf
		if is_instance_valid(v[0]):
			world.fx.vfx.set_fire(v[0], clampf(burn * (0.3 + 0.9 * open), 0.0, 1.0))


## (view) Where the roof has burnt through, in the world, for the char:
## [centre, radius now] for each vent open.
func _vent_holes() -> Array:
	var out: Array = []
	for v in _vents:
		var open := clampf((_char - float(v[1])) / 0.25, 0.0, 1.0)
		if open > 0.0:
			var g := to_global(v[2])
			out.append(Vector4(g.x, g.y, g.z, float(v[3]) * (0.35 + 0.65 * open)))
	return out


## (view) A fire on the roof is drawn after the roof's char: both are
## see-through and write no depth, so sorted by their middles the char, nearer
## the eye, would paint over the flames leaping out in front of it.
static func _draw_over_roof(n: Node) -> void:
	if n is GeometryInstance3D:
		(n as GeometryInstance3D).sorting_offset = 12.0
	for ch in n.get_children():
		_draw_over_roof(ch)


## (view) A pitched roof: it chars as a roof does (soot through its tiles,
## burnt through in vents), not as a timber hut does.
func _roof_burns() -> bool:
	return skind == StructureKind.ROOF and _roof_form.has("pitch") and not _roof_form.has("flat")


func _vents_out() -> void:
	for v in _vents:
		if v[0] != null and is_instance_valid(v[0]):
			world.fx.vfx.smoulder(v[0], 25.0, false)
	_vents.clear()


func _window_fires_view() -> void:
	if not _windows_lit and burn > 0.45:
		_windows_lit = true
		var half := Vector2(size.x * 0.5 + 0.3, size.z * 0.5 + 0.3)
		var found: Array = []
		for st: Structure in world.structures_near(position, maxf(size.x, size.z)):
			if st.skind == StructureKind.HOUSE_WALL and not st.gone and st.variant in [1, 2, 3] \
					and Defs.point_in_obb(Vector2(st.position.x, st.position.z), Vector2(position.x, position.z), half, yaw):
				found.append(st)
		# (a few of them: the fire breaks out of one window here and another there)
		found.sort_custom(func(a: Structure, b: Structure) -> bool: return absi(hash(a.eid * 31 + eid)) < absi(hash(b.eid * 31 + eid)))
		for st: Structure in found.slice(0, WINDOW_FIRES):
			var head := 1.75 if st.variant == 2 else 1.85
			var wf: Node3D = world.fx.vfx.make_fire(Vector3(0.45, 0.3, 0.1), Vfx.SMOKE_WOOD)
			wf.set_meta(&"unlit", true)
			world.fx.vfx.add_child(wf)
			wf.global_transform = Transform3D(Basis(Vector3.UP, st.yaw), st.to_global(Vector3(0, head, 0.32)))
			_window_fires.append(wf)
	for wf in _window_fires:
		if is_instance_valid(wf):
			world.fx.vfx.set_fire(wf, clampf((burn - 0.3) * 1.4, 0.0, 1.0))


## (view) In the snow, the heat of its own fire melting the snow off it
## (`melted` 1: all of it): a burning roof or wreck goes bare, and whitens
## again only slowly, as the ground round it does (SnowMelt).
func melt_snow(melted: float) -> void:
	if model == null or not is_inside_tree():
		return
	if world and world.structure_view:
		world.structure_view.unbatch(self)
	# (a roof keeps what the snow made of it, Structure._snow_roof: only how
	# much is left on it goes down)
	var k := _snow_k if _snow_k != Vector4.ZERO else Vector4(1.0, 0.0, 10000.0, 10000.0)
	k.x *= 1.0 - melted
	for mi in Mats.snow_parts(model):
		Mats.set_inst(mi, &"snow_k", k)
	if _snow_cap and is_instance_valid(_snow_cap):
		Mats.set_inst(_snow_cap, &"snow_k", k)


## (view) While it burns it chars, and the char glows with embers.
func _fire_view(dt: float) -> void:
	if skind == StructureKind.ROOF and burn > 0.0 and _fire_fx != null:
		_vents_view()
	if burn > 0.0:
		# A wreck (or a car the fire has already gutted) was built burnt out:
		# rust and ash with soot along its flanks. The fire on it only
		# blackens it in patches, where its embers glow, instead of painting
		# the whole shell black again.
		var most := 0.3 if skind == StructureKind.WRECK or (skind == StructureKind.CAR and burnt) else 1.0
		_char = minf(most, _char + dt * burn / 32.0)
	if not _wreck_soot and (absf(_char - _char_set) > 0.02 or absf(burn - _glow_set) > 0.04):
		_apply_char(burn)
	elif _wreck_soot and (absf(burn - _glow_set) > 0.04 or (burn <= 0.0 and _glow_set > 0.0)):
		_glow_set = burn
		_wreck_soot.set_shader_parameter("glow", burn)
	if burn <= 0.0 and _fire_fx == null and team < 0 and not skind in SMOKE_KINDS and skind != StructureKind.ROOF and recycle_t < 0.0:
		set_process(false)


var _char_set := -1.0
var _glow_set := -1.0


## (view) A parked car's or a wreck's vehicle model into `model`. One that
## looks like another already made is a copy of it; one that doesn't, coming
## into view in a battle, is built over the next frames by the StructureView
## (a car took 100-250 ms to build: a hitch for each one scrolled into view)
## and arrives in _vehicle_ready. Burning out, or while the world loads, it's
## built at once.
func _vehicle_model(kind: String, vteam: int, vseed: int, is_burnt: bool) -> void:
	var started := Time.get_ticks_usec()
	var look_v := VehicleModels.look(kind, vteam, vseed, is_burnt)
	var k := VehicleModels.stocked(look_v) if look_v != "" else null
	var how := "copied"
	if k == null:
		if _streamed and world != null and world.loaded and world.structure_view != null:
			# (one that can't be shared, a tractor or a van whose seed shapes more
			# than its paint, is built over the frames too, under a key of its own
			# that never goes into the stock: built in the frame, it was 40-95 ms.
			# A battle's wreck too: built in the frame, each vehicle knocked out
			# was a frame of 75-160 ms; meanwhile the vehicle she was stands in.)
			world.structure_view.build_vehicle(self, kind, vteam, vseed, is_burnt, look_v if look_v != "" else "#%d" % eid, skind == StructureKind.WRECK)
			how = "queued"
			if skind == StructureKind.WRECK:
				_borrow_hulk(int(wreck_finish.get("seed", -1)))
		else:
			k = VehicleModels.build(kind, vteam, vseed, is_burnt, skind == StructureKind.WRECK)
			VehicleModels.stock(look_v, k)
			how = "built"
	if k != null:
		_dress_vehicle(k)
	if OS.has_environment("FL_DEBUG_MODELS"):
		print("MODELBUILD %s %s eid=%d at %.0f,%.0f %s %.1f ms" % [skind, look_v if look_v != "" else kind, eid, position.x, position.z, how, (Time.get_ticks_usec() - started) / 1000.0])


## (view) The model of the vehicle a wreck was, standing in for the wreck's
## own while that is built over the next frames (Vehicle.model, taken from the
## vehicle cleared away: World.gone_entity). Freed when the wreck's arrives.
var _stand_in: Node3D


func _borrow_hulk(vehicle_eid: int) -> void:
	var v := world.gone_entity(vehicle_eid) as Vehicle if vehicle_eid >= 0 else null
	if v == null or not is_instance_valid(v.model):
		return
	var hulk := v.model
	var at := v.transform * hulk.transform  # (the vehicle is out of the tree, under the world as before)
	v.model = null
	hulk.get_parent().remove_child(hulk)
	world.add_child(hulk)
	hulk.transform = at
	hulk.visible = true
	_stand_in = hulk
	# (it went up a moment ago: blackened already, never her clean paint)
	if world.fx and world.fx.vfx:
		var burnt_v := world.fx.vfx.char_material()
		burnt_v.set_shader_parameter("amount", 0.85)
		burnt_v.set_shader_parameter("glow", 0.6)
		for mi: MeshInstance3D in hulk.find_children("*", "MeshInstance3D", true, false):
			mi.material_overlay = burnt_v
	# (should the build be given up, the stand-in still goes)
	world.get_tree().create_timer(4.0).timeout.connect(_drop_stand_in)


func _drop_stand_in() -> void:
	if is_instance_valid(_stand_in):
		_stand_in.queue_free()
	_stand_in = null


## (view) The vehicle model built for it over the last frames (see _vehicle_model).
func _vehicle_ready(k: VehicleModels) -> void:
	_drop_stand_in()
	_dress_vehicle(k)
	# (charred while it waited: the char goes on what has arrived)
	_char_mats.clear()
	if _char > 0.0 or burn > 0.0:
		_apply_char(maxf(burn, 0.0))


## The model under `model`, and a wreck laid as it fell: the turret where it
## stopped or knocked askew, a helicopter broken up (see _break_up), burnt out
## where it lay (_ruin).
func _dress_vehicle(wk: VehicleModels) -> void:
	model.add_child(wk.root)
	if skind != StructureKind.WRECK:
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = eid * 7919 + variant  # (as _build_model's)
	var blown := false
	if wk.turret and is_finite(wreck_turret_yaw):
		wk.pose_skirts(bent_skirts)
		wk.turret.rotation.y = wreck_turret_yaw
		if wk.gun_mount:
			wk.gun_mount.rotation.x = -0.095
		blown = turret_off
	elif wk.turret:
		wk.turret.rotation = Vector3(rng.randf_range(-0.12, 0.08), rng.randf_range(-1.4, 1.4), rng.randf_range(-0.08, 0.08))
		# (an old hulk on the map: some had theirs blown off)
		blown = turret_off or (vk == "" and rng.randf() < 0.3)
	if not is_finite(wreck_turret_yaw):
		wk.root.rotation.z = rng.randf_range(-0.04, 0.04)
	if wk.engine_deck.is_finite():
		_wreck_engine_deck = wk.root.transform * wk.engine_deck
	if blown:
		_burn_source = wk.root.transform * (_in_root(wk, wk.turret).origin + Vector3(0, 0.3, 0))  # (the ammunition went up under it)
	var lost := 0
	if wk.rotor and _heli_wreck():
		lost = _break_up(wk, rng)
	_ruin(wk, rng, lost)
	if blown:
		_blow_turret(wk, rng)
	_wk = wk
	_battered = 0
	if batter > 0:
		_batter_view(false)


## (view) Lays the char (and the glow of the embers in it) over the model:
## leaves brown, blacken and burn away; wood, cloth and paint go black.
func _apply_char(glow: float) -> void:
	if world and world.structure_view:
		world.structure_view.unbatch(self)
	if model == null:
		return
	_char_set = _char
	_glow_set = glow
	if _char_mats.is_empty() and (_char > 0.0 or glow > 0.0):
		var fol := Mats.foliage().shader
		var stack: Array = [model]
		while not stack.is_empty():
			var n: Node = stack.pop_back()
			for c in n.get_children():
				stack.append(c)
			var mi := n as MeshInstance3D
			if mi == null or mi.mesh == null:
				continue
			var sm := mi.material_override as ShaderMaterial
			if sm != null and sm.shader == fol:
				var own := sm.duplicate() as ShaderMaterial
				mi.material_override = own
				_char_mats.append([own, true])
			else:
				var ov := world.fx.vfx.roof_char_material() if _roof_burns() else world.fx.vfx.char_material()
				mi.material_overlay = ov
				_char_mats.append([ov, false])
	var holes_v := PackedVector4Array()
	if _roof_burns():
		holes_v.resize(4)
		var open := _vent_holes()
		for i in mini(open.size(), 4):
			holes_v[i] = open[i]
	for cm in _char_mats:
		var m: ShaderMaterial = cm[0]
		if cm[1]:
			m.set_shader_parameter("scorch", minf(1.0, _char * 1.8))  # leaves go long before the wood
			m.set_shader_parameter("embers", glow)
		else:
			m.set_shader_parameter("amount", _char)
			m.set_shader_parameter("glow", glow * _char if holes_v.is_empty() else glow)
			if not holes_v.is_empty():
				var rf := _roof_form
				m.set_shader_parameter("vents", holes_v)
				m.set_shader_parameter("eaves", global_position.y + float(rf.h))
				m.set_shader_parameter("ridge", global_position.y + float(rf.h) + tan(deg_to_rad(float(rf.pitch))) * float(rf.W) * 0.5)


func _update_visual() -> void:
	if world and world.structure_view:
		world.structure_view.unbatch(self)
	if model == null:
		return
	if skind == StructureKind.TRENCH:
		model.position.y = 0.0
		var site := model.get_node_or_null("Site")
		var done := model.get_node_or_null("Done")
		if site:
			site.visible = not built
			var scrape := site.get_node_or_null("Scrape")
			if scrape:
				scrape.visible = trench_depth() <= 0.0
			for i in 3:
				var pl := site.get_node_or_null("Pile%d" % i) as Node3D
				if pl:
					pl.scale = Vector3(1.4, 0.55, 0.9) * clampf(progress * 1.4, 0.15, 1.0)
		if done:
			done.visible = built and trench_depth() >= 0.85
		var damage := model.get_node_or_null("Damage") as Node3D
		if damage:
			damage.visible = built and trench_depth() < 0.85
			damage.position.y = -trench_depth()
		return
	if skind == StructureKind.BRIDGE:
		return  # (a bridge going up shows how far across it is: _bridge_ruin)
	if built:
		model.position.y = 0.0
		model.scale = Vector3.ONE
		if _scaffold:
			_scaffold.queue_free()
			_scaffold = null
			if world.fx:
				world.fx.play([Fx.MELEE, position + Vector3(0, 0.5, 0)])
	else:
		var h := _vis_height()
		model.position.y = -(1.0 - clampf(progress, 0.0, 1.0)) * (h + 0.3)
		if _scaffold == null and skind in SCAFFOLD_KINDS:
			_build_scaffold(h)


## (view) The box the cursor picks it by, in its own frame: everything drawn
## of it (the model as it stands now, risen part way while it's being built,
## and the scaffolding round it), never less than its footprint, so that a
## click anywhere on the building takes it, not just on the walls cover is
## built from. A plain box keeps the test cheap, and it is only for picking:
## nothing collides with it. The meshes are measured once per model and
## scaffold, so a building rising out of the ground costs nothing more.
func pick_box() -> AABB:
	var base := AABB(Vector3(-foot.x - 0.4, -1.0, -foot.y - 0.4), Vector3(foot.x * 2.0 + 0.8, 1.0 + _vis_height() + 0.3, foot.y * 2.0 + 0.8))
	if model == null or not is_inside_tree():
		return base
	var key := hash([model.get_instance_id(), model.get_child_count(), _scaffold.get_instance_id() if _scaffold else 0, built])
	if key != _pick_key:
		_pick_key = key
		_pick_model = _drawn_box(model, Transform3D.IDENTITY)
		_pick_scaffold = _drawn_box(_scaffold, Transform3D.IDENTITY) if _scaffold else AABB()
	var box := base
	if _pick_model.size != Vector3.ZERO:
		box = box.merge(model.transform * _pick_model)
	if _pick_scaffold.size != Vector3.ZERO:
		box = box.merge(_scaffold.transform * _pick_scaffold)
	# (what is still below the ground can't be clicked; a trench goes a metre down)
	var lo := maxf(box.position.y, -1.0)
	box.size.y = box.end.y - lo
	box.position.y = lo
	return box


var _pick_key := 0
var _pick_model := AABB()
var _pick_scaffold := AABB()


## What `mesh` placed at each of `xfs` covers (a MultiMesh's custom_aabb,
## worked out here rather than asked of the renderer).
static func bounds_of(mesh: Mesh, xfs: Array[Transform3D]) -> AABB:
	var box := mesh.get_aabb()
	var out := AABB()
	for i in xfs.size():
		var a := xfs[i] * box
		out = a if i == 0 else out.merge(a)
	return out


## The bounds of the meshes shown under `n`, in the frame `xf` maps n's into:
## decals, labels and particles don't count (a decal's box is the volume it
## projects through, far bigger than the mark it leaves).
static func _drawn_box(n: Node, xf: Transform3D) -> AABB:
	var out := AABB()
	for c in n.get_children():
		if not c is Node3D or not (c as Node3D).visible:
			continue
		var cx: Transform3D = xf * (c as Node3D).transform
		if c is MeshInstance3D or c is MultiMeshInstance3D:
			# (a MultiMesh's own bounds are asked of the renderer, a wait on the
			# render thread: on the MacBook 23-30 ms a hover over a sandbag wall
			# going up. The ones built here say theirs: custom_aabb.)
			var mm: MultiMesh = (c as MultiMeshInstance3D).multimesh if c is MultiMeshInstance3D else null
			var a := cx * (mm.custom_aabb if mm != null and mm.custom_aabb.size != Vector3.ZERO else (c as VisualInstance3D).get_aabb())
			if a.size != Vector3.ZERO:
				out = a if out.size == Vector3.ZERO else out.merge(a)
		var sub := _drawn_box(c, cx)
		if sub.size != Vector3.ZERO:
			out = sub if out.size == Vector3.ZERO else out.merge(sub)
	return out


## Which local side (+-z) of a trench faces the enemy.
func _enemy_side() -> float:
	var enemy := Vector3(0, 0, -1) if team == 0 else Vector3(0, 0, 1)
	var lz := Basis(Vector3.UP, yaw) * Vector3(0, 0, 1)
	return 1.0 if lz.dot(enemy) > 0.0 else -1.0


func _vis_height() -> float:
	match skind:
		StructureKind.STONE_FORD:
			return 0.7
		StructureKind.FACTORY:
			return 6.2
		StructureKind.WATCHTOWER:
			return 7.0
		StructureKind.BARRACKS, StructureKind.RESEARCH:
			return 4.5
		StructureKind.FOB:
			return 3.5
		StructureKind.HELIPAD:
			return 0.3
		StructureKind.RUBBLE:
			return 1.0  # (its size.y names what it's of, see _rubble_of)
	return maxf(1.0, size.y)


func _build_scaffold(h: float) -> void:
	_scaffold = Node3D.new()
	add_child(_scaffold)
	var hx := foot.x + 0.45
	var hz := foot.y + 0.45
	var wood := Mats.get_mat("wood")
	var dirt := MeshInstance3D.new()
	dirt.mesh = Res.box(Vector3(hx * 2.0 + 0.6, 0.06, hz * 2.0 + 0.6))
	dirt.material_override = Mats.get_mat("earth")
	dirt.position.y = 0.03
	dirt.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_scaffold.add_child(dirt)
	if skind == StructureKind.HELIPAD:
		return
	var ph := h + 0.7
	var nx := maxi(1, int(ceil(hx * 2.0 / 2.6)))
	var nz := maxi(1, int(ceil(hz * 2.0 / 2.6)))
	var posts := []
	for i in nx + 1:
		var x := -hx + i * (hx * 2.0 / nx)
		posts.append(Vector3(x, 0, -hz))
		posts.append(Vector3(x, 0, hz))
	for i in range(1, nz):
		var z := -hz + i * (hz * 2.0 / nz)
		posts.append(Vector3(-hx, 0, z))
		posts.append(Vector3(hx, 0, z))
	for p in posts:
		var pole := MeshInstance3D.new()
		pole.mesh = Res.cyl(0.05, 0.06, ph, 5)
		pole.material_override = wood
		pole.position = p + Vector3(0, ph * 0.5, 0)
		_scaffold.add_child(pole)
	var y := 1.3
	while y < ph:
		for sd: float in [-1.0, 1.0]:
			var a := MeshInstance3D.new()
			a.mesh = Res.box(Vector3(hx * 2.0, 0.05, 0.3))
			a.material_override = wood
			a.position = Vector3(0, y, sd * (hz + 0.12))
			_scaffold.add_child(a)
			var b := MeshInstance3D.new()
			b.mesh = Res.box(Vector3(0.3, 0.05, hz * 2.0))
			b.material_override = wood
			b.position = Vector3(sd * (hx + 0.12), y, 0)
			_scaffold.add_child(b)
		y += 1.5
	# a brace on each long side
	for sd: float in [-1.0, 1.0]:
		var br := MeshInstance3D.new()
		br.mesh = Res.cyl(0.035, 0.035, sqrt(hx * hx * 4.0 + ph * ph), 4)
		br.material_override = wood
		br.position = Vector3(0, ph * 0.5, sd * (hz + 0.05))
		br.rotation = Vector3(0, 0, atan2(hx * 2.0, ph))
		_scaffold.add_child(br)


func _recolor() -> void:
	if world and world.structure_view:
		world.structure_view.unbatch(self)
	if world.has_view and view_active and model != null and team >= 0:
		set_process(true)  # a captured neutral site now has ownership and fog to draw
	if _flag:
		_flag.material_override = Res.mat(_flag_color(), 0.8)


## The research post's grouted lifting anchors along a face `flen` long, two
## to a panel near its top: flat rings from `inner` to `outer` round each (a
## disc if `inner` is 0), facing out of the face. Cached.
static func _anchor_discs(flen: float, inner: float, outer: float) -> ArrayMesh:
	var key := "%.2f|%.4f|%.4f" % [flen, inner, outer]
	if _anchors.has(key):
		return _anchors[key]
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	for j in 4:
		for e: float in [-0.3, 0.3]:
			var c := Vector3((j - 1.5) * flen * 0.25 + e * flen * 0.25, 3.02, 0)
			for i in 8:
				var d0 := Vector3(cos(TAU * i / 8.0), sin(TAU * i / 8.0), 0)
				var d1 := Vector3(cos(TAU * (i + 1) / 8.0), sin(TAU * (i + 1) / 8.0), 0)
				BuildingKit._tri(v, n, c + d0 * inner, c + d0 * outer, c + d1 * outer, Vector3.BACK)
				if inner > 0.0:
					BuildingKit._tri(v, n, c + d0 * inner, c + d1 * outer, c + d1 * inner, Vector3.BACK)
	var m := BuildingKit._commit(v, n)
	_anchors[key] = m
	return m


static var _anchors := {}


## A flag `size` long and deep on its halyard in light air (cached): the
## hoist straight down the halyard from the origin, the cloth falling from
## the hoist's top mostly downward, its top edge some 40 degrees off the
## vertical (+x the way it falls out), the fly gathered a little shorter than
## the hoist and folded in soft waves that deepen toward it. Both faces,
## smooth-shaded.
static func _cloth(sz: Vector2) -> ArrayMesh:
	var key := "%.2f|%.2f" % [sz.x, sz.y]
	if _cloths.has(key):
		return _cloths[key]
	var nx := 12
	var ny := 6
	var fall := deg_to_rad(38.0)
	var grid := PackedVector3Array()
	for j in ny + 1:
		var v := float(j) / ny
		for i in nx + 1:
			var u := float(i) / nx
			var fold := 0.09 * smoothstep(0.0, 0.35, u) * (0.8 + 0.2 * v) * sin(TAU * 1.3 * u + 0.6 + 0.8 * v)
			var along := u * sz.x
			grid.append(Vector3(along * sin(fall) * (1.0 - 0.1 * v), -along * cos(fall) - v * sz.y * (1.0 - 0.2 * u), fold))
	var at := func(i: int, j: int) -> Vector3: return grid[clampi(j, 0, ny) * (nx + 1) + clampi(i, 0, nx)]
	var normals := PackedVector3Array()
	for j in ny + 1:
		for i in nx + 1:
			var du: Vector3 = at.call(i + 1, j) - at.call(i - 1, j)
			var dv: Vector3 = at.call(i, j + 1) - at.call(i, j - 1)
			normals.append(dv.cross(du).normalized())
	var verts := PackedVector3Array()
	var norms := PackedVector3Array()
	for j in ny:
		for i in nx:
			var q := [j * (nx + 1) + i, j * (nx + 1) + i + 1, (j + 1) * (nx + 1) + i + 1, (j + 1) * (nx + 1) + i]
			for tri: Array in [[q[0], q[1], q[2]], [q[0], q[2], q[3]]]:
				var pts := [grid[tri[0]], grid[tri[1]], grid[tri[2]]]
				BuildingKit._smooth_tri(verts, norms, pts, [normals[tri[0]], normals[tri[1]], normals[tri[2]]])
				BuildingKit._smooth_tri(verts, norms, pts, [-normals[tri[0]], -normals[tri[1]], -normals[tri[2]]])
	var m := BuildingKit._commit(verts, norms)
	_cloths[key] = m
	return m


static var _cloths := {}


## Flags and markings in the side's colour, but faded cloth, not plastic; a
## town nobody holds flies its own colours. (The research post's flag, seen
## close against grey concrete, is the bleached bunting of a flag that's
## flown all season.)
func _flag_color() -> Color:
	if team >= 0:
		return Defs.TEAM_COLORS[team].lerp(Color(0.45, 0.45, 0.42), 0.68 if skind == StructureKind.RESEARCH else 0.35).darkened(0.12)
	return C_TOWN_FLAG if skind == StructureKind.TOWN else Color.WHITE


func _box(p: Vector3, s: Vector3, c: Color, r := 0.0, shadow := true) -> MeshInstance3D:
	return Res.mi(model, Res.box(s), Res.mat(c), p, Vector3(0, r, 0), shadow)


## Model part with a procedural surface (kind from Mats) and optional colour tint.
func _mk(mesh: Mesh, kind: String, p: Vector3, rot := Vector3.ZERO, col: Variant = null, shadow := true) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.position = p
	mi.rotation = rot
	if not shadow:
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	model.add_child(mi)
	Mats.apply(mi, kind, Mats.tint_for(kind, col) if col is Color else Color(1, 1, 1))
	return mi


## (view) The common kinds of scenery - house walls, garden walls and hedges,
## floors, rubble, crates; the town is thousands of them - put the parts of
## their models that end up merged straight into the merged meshes (see
## Mats.Bake), with the surfaces _skin would have given them. The rest are made
## as nodes as ever: the door leaves (they swing), anything glassy or glowing.
const BAKED := ["house_wall", "low_wall", "floor", "rubble", "crates", "roof", "depot", "medic_tent", "church"]
var _bake: Mats.Bake = null


## _box for a part nothing goes on to use: baked if it would be merged.
func _bx(p: Vector3, s: Vector3, c: Color, r := 0.0, shadow := true) -> void:
	if _bake == null:
		_box(p, s, c, r, shadow)
		return
	_skinned(Res.box(s), Res.mat(c), p, Vector3(0, r, 0), Vector3.ONE, shadow)


## The construction kit for this model (see BuildingKit): straight into the
## bake for the scenery that is baked, else nodes under the model to be merged.
func _kit(rng: RandomNumberGenerator) -> BuildingKit:
	var k := BuildingKit.baked(_bake, rng) if _bake != null else BuildingKit.nodes(model, rng)
	k.sink.lamps = lamps
	return k


## A part in a flat colour (`sm`, from Res.mat) that _skin would put on one of
## our surfaces: into the bake, else made as a node like Res.mi (and scaled).
func _skinned(mesh: Mesh, sm: StandardMaterial3D, p: Vector3, rot: Vector3, scl: Vector3, shadow: bool) -> void:
	if _bake == null or not _skinnable(sm):
		var mi := Res.mi(model, mesh, sm, p, rot, shadow)
		if scl != Vector3.ONE:
			mi.scale = scl
		return
	# (the colour _skin reads off the material: Res.mat shares one between
	# colours a hair apart, the first of them)
	var col := sm.albedo_color
	var xf := Mats.place(p, rot, scl)
	var kind := _surf_kind(col, mesh)
	if kind == "foliage":
		_bake.part(Res.foliage_cards(false), Mats.leaf_cards(false), xf * Transform3D(Basis.from_scale(mesh.get_aabb().size * 0.5), Vector3.ZERO), col, shadow)
	else:
		var t := Mats.tint_for(kind, col)
		_bake.part(mesh, Mats.get_mat(kind), xf, t if t != Color(1, 1, 1) else (null as Variant), shadow)


## How far off a side's own works (a FOB, a gun nest, wire) are drawn as
## their distant mesh: one surface in flat colours, with lighter versions of
## its own (ModelLod.distant_later), from where their sandbag weave and
## timber grain are a few pixels.
const FORT_LOD := 120.0


## Walls of the same shape share one model. A town has some thousand house
## and garden walls but only four or five hundred shapes of them (a length, a
## colour, its openings, which ends it turns), and each took 5 ms to build.
## A wall that can share is built from a key of everything its model is made
## of (its props bar where it stands and who sees it, and its parts), its
## weathering seeded from that key too, so two walls of a shape are the same
## wall, stains and all; the second is a copy of the first. Walls that are
## burnt, holed or a side's own are built as before. FL_NO_SHARE=1 (env)
## turns it off.
const SHARED_KINDS: Array[String] = ["house_wall", "low_wall"]
const SHARED_MAX := 4096
const _SHARE_LOOSE: Array[String] = ["pos", "yaw", "seen", "owner", "sname"]
## (what isn't the model's, of what _build_model may leave changed)
const _SHARE_OWN: Array[StringName] = [&"model", &"_bake", &"_build_started", &"_build_stages", &"_vis_cache", &"_streamed"]
static var share_on := not OS.has_environment("FL_NO_SHARE")
static var _shared := {}  # share key -> [the model, out of the tree, {var: what it was left}], or null: it can't be shared
static var _share_fail := false


## A node of the model, by the way down to it from the model, a child's place
## among its parent's 3D children at each step (in what a shared model's build
## left its structure holding: a copy's nodes don't keep the names, the engine
## names an unnamed node for itself).
class _ModelNode:
	var steps: PackedInt32Array

	func _init(s: PackedInt32Array) -> void:
		steps = s

	static func of(top: Node, n: Node) -> _ModelNode:
		var s := PackedInt32Array()
		while n != top:
			var parent := n.get_parent()
			var i := 0
			for c in parent.get_children():
				if c == n:
					break
				if c is Node3D:
					i += 1
			s.append(i)
			n = parent
		s.reverse()
		return _ModelNode.new(s)

	func find(top: Node) -> Node:
		var n := top
		for i in steps:
			var k := 0
			for c in n.get_children():
				if c is Node3D:
					if k == i:
						n = c
						break
					k += 1
		return n


## The key a wall's model is shared by, or 0: built for itself.
func _share_key() -> int:
	if not share_on or not skind in SHARED_KINDS or team >= 0 or burnt or not holes.is_empty() or world == null or not world.has_view:
		return 0
	if ModelBench.old_way:
		return _share_seed_only()
	var d := get_props()
	for k: String in _SHARE_LOOSE:
		d.erase(k)
	var key := hash([d, parts, _ruin_wall()])
	return key if key != 0 else 1


## (ModelBench: the key, to seed with, but the model built in full)
func _share_seed_only() -> int:
	var d := get_props()
	for k: String in _SHARE_LOOSE:
		d.erase(k)
	var key := hash([d, parts, _ruin_wall()])
	return -(key if key != 0 else 1)


## The structure's own variables, as _build_model may change them.
func _share_vars() -> Dictionary:
	var out := {}
	for prop: Dictionary in get_property_list():
		if int(prop.usage) & PROPERTY_USAGE_SCRIPT_VARIABLE and not StringName(prop.name) in _SHARE_OWN:
			var v: Variant = get(prop.name)
			out[prop.name] = (v as Array).duplicate() if v is Array else (v as Dictionary).duplicate() if v is Dictionary else v
	return out


## What the build left in a variable, its nodes as their paths in the model
## (_share_fail if it holds a node that isn't the model's).
func _share_out(v: Variant) -> Variant:
	if v is Node:
		var n := v as Node
		if n == model or model.is_ancestor_of(n):
			var up := n
			while up != model and up is Node3D:
				up = up.get_parent()
			if up == model:
				return _ModelNode.of(model, n)
		_share_fail = true  # (copy_tree copies 3D nodes only)
		return null
	if v is Array:
		var a := []
		for e: Variant in v:
			a.append(_share_out(e))
		return a
	if v is Dictionary:
		var d := {}
		for k: Variant in v:
			if k is Object:
				_share_fail = true
			d[k] = _share_out((v as Dictionary)[k])
		return d
	return v


## ...and back, onto this structure's copy of the model.
func _share_in(v: Variant) -> Variant:
	if v is _ModelNode:
		return (v as _ModelNode).find(model)
	if v is Array:
		var a := []
		for e: Variant in v:
			a.append(_share_in(e))
		return a
	if v is Dictionary:
		var d := {}
		for k: Variant in v:
			d[k] = _share_in((v as Dictionary)[k])
		return d
	return v


func _share_set(prop: StringName, v: Variant) -> void:
	var cur: Variant = get(prop)
	if cur is Array and (cur as Array).is_typed():
		var t: Array = (cur as Array).duplicate()
		t.assign(v)
		set(prop, t)
	elif cur is Dictionary and (cur as Dictionary).is_typed():
		var t: Dictionary = (cur as Dictionary).duplicate()
		t.assign(v)
		set(prop, t)
	else:
		set(prop, v)


## This wall's model as a copy of its shape's, if one's been built. True if so.
func _shared_model(key: int) -> bool:
	var got: Variant = _shared.get(key)
	if got == null:
		return false
	model = Mats.copy_tree((got as Array)[0])
	add_child(model)
	var left: Dictionary = (got as Array)[1]
	for prop: StringName in left:
		_share_set(prop, _share_in(left[prop]))
	return true


## The model just built, kept for the walls of its shape (unless the build
## left this structure holding something that isn't the model's).
func _share_keep(key: int, before: Dictionary, children: int) -> void:
	if _shared.has(key) or _shared.size() >= SHARED_MAX:
		return
	_share_fail = get_child_count() != children + (1 if model.get_parent() == self else 0)  # (the model)
	var left := {}
	var after := _share_vars()
	for prop: StringName in after:
		if not before.has(prop) or typeof(before[prop]) != typeof(after[prop]) or before[prop] != after[prop]:
			left[prop] = _share_out(after[prop])
	if _share_fail:
		if OS.has_environment("FL_DEBUG_SHARE"):
			print("SHARE fail %s children %d->%d left=%s" % [skind, children, get_child_count(), left.keys()])
		_shared[key] = null
		return
	_shared[key] = [Mats.copy_tree(model), left]


# --- building a model a slice at a time ----------------------------------------------------

## A model being built a slice of time a frame (SlicedBuild), by StructureView
## once the battle is on: a roof or a house's wall took 10-50 ms to make, a
## frame's stutter each time one came into view. It's built off the scene
## tree (only the main thread may add to that) and put in it once whole.
## Between its slices the main thread sees no model (it's kept in _job_model
## meanwhile), so nothing touches it half made; anything that needs it
## finishes it first (_finish_job).
var _job: SlicedBuild = null
var _job_model: Node3D = null
var _job_mats := []  # Mats' and the builders' settings of the build under way, kept aside between its slices
var _main_mats := []  # (the main thread's, while the build runs)
var _sliced_model := false  # built in slices, not yet shown (set_view_active)


## Whether this piece's model is worth building in slices: the scenery's,
## not the cars and wrecks (StructureView builds them a step at a time
## already), nor one that copies a model already made, nor a side's own works.
func can_slice_model() -> bool:
	if not SlicedBuild.allowed() or model != null or srv or team >= 0 or skind in [StructureKind.CAR, StructureKind.WRECK]:
		return false
	var share := _share_key()
	return not (share > 0 and _shared.get(share) != null)


## (StructureView) The model built for about `budget_us` more: true once it's
## whole (then set_view_active shows it as it would a model built at once).
func build_model_step(budget_us: int) -> bool:
	if _sliced_model or model != null:
		return true
	if _job == null:
		_job = SlicedBuild.new(_build_model, _job_pause, _job_resume, _job_end)
	if not _job.slice(budget_us):
		return false
	_job = null
	_job_done()
	return true


## (main thread) The model built in slices off the tree, put in it.
func _job_done() -> void:
	_sliced_model = model != null
	if model != null and model.get_parent() == null:
		add_child(model)


## Finished here and now, if one's under way (anything that needs the model).
func _finish_job() -> void:
	if _job != null and not _job.on_thread():
		var job := _job
		_job = null
		job.finish()
		_job_done()


static func _build_settings() -> Array:
	return [Mats.keep_flat, Mats.for_team, Mats.for_man, _snag, _share_fail, _build_started, _build_stages, Mats.lift_flat]


static func _set_build_settings(a: Array) -> void:
	Mats.lift_flat = a[7]
	Mats.keep_flat = a[0]
	Mats.for_team = a[1]
	Mats.for_man = a[2]
	_snag = a[3]
	_share_fail = a[4]
	_build_started = a[5]
	_build_stages = a[6]


## (the build's thread, handing back) Its half-made model and settings out of
## the main thread's way.
func _job_pause() -> void:
	_job_model = model
	model = null
	_job_mats = _build_settings()
	_set_build_settings(_main_mats)


## (the build's thread, taking over) The main thread's settings kept, its own back.
func _job_resume() -> void:
	_main_mats = _build_settings()
	if not _job_mats.is_empty():
		_set_build_settings(_job_mats)
		model = _job_model
		_job_model = null
	Mats.lift_flat = true  # (the model's built off the tree)


## (the build's thread, done) The main thread's settings back.
func _job_end() -> void:
	_set_build_settings(_main_mats)
	_job_mats = []


func _exit_tree() -> void:
	_finish_job()


func _build_model() -> void:
	if _job != null and not _job.on_thread():
		_finish_job()
		if model != null:
			model.queue_free()
			model = null
	if _debug_slow:
		_build_started = Time.get_ticks_usec()
		_build_stages = ""
	lamps.clear()
	var share := _share_key()
	if share > 0 and _shared.get(share) != null:
		_body = []
		_crown_parts = []
		_ruined = false
		if _shared_model(share):
			return
	var share_before := _share_vars() if share > 0 and not _shared.has(share) else {}
	var share_children := get_child_count()
	model = Node3D.new()
	if _job == null or not _job.on_thread():
		add_child(model)  # (built in slices, it's added once it's whole: see build_model_step)
	# (a host's too, built before its view exists: see Mats.keep_flat)
	Mats.keep_flat = team < 0 and skind in StructureView.BATCHED_KINDS and world != null and world.has_view
	# (a side's own works aren't merged into the scenery blocks and their
	# levels of detail: they get a distant mesh of their own, made of the
	# triangles kept here; see ModelLod.distant_later)
	var own_lod := team >= 0 and ((world != null and world.has_view) or ModelLod.bake_now)
	if own_lod:
		Mats.keep_flat = true
	# (and the concrete bunker and the research post: their stains, which
	# merge_static would leave as a draw call each, go into their merged
	# meshes with the rest)
	_bake = Mats.Bake.new() if skind in BAKED or (skind == StructureKind.BUNKER and team != 1) or skind == StructureKind.RESEARCH else null
	_body = []
	_ruined = _ruin_wall()
	_crown_parts = []
	var rng := RandomNumberGenerator.new()
	rng.seed = (absi(share) if share != 0 else look if look > 0 else eid) * 7919 + variant
	var bags: Array = []
	var works_keep: Array = []
	for p in parts:
		if skind in [StructureKind.WATCHTOWER, StructureKind.TREE, StructureKind.TRENCH, StructureKind.CAR, StructureKind.WRECK, StructureKind.LOW_WALL, StructureKind.ROOF, StructureKind.BRIDGE, StructureKind.DOCK, StructureKind.TOWN, StructureKind.CHURCH, StructureKind.CRATES, StructureKind.CLOCKTOWER, StructureKind.WATER_TOWER, StructureKind.RADAR, StructureKind.ROOF_LADDER] or skind in WorksModels.OWN_KINDS:
			break
		if skind == StructureKind.BUNKER and team != 1:
			break  # (the pillbox draws its walls from its parts itself, as one pour)
		if skind == StructureKind.FOB and p.s.y > 2.0:
			continue  # (the command post: HESCO, drawn below)
		if p.color == C_SAND and p.s.y <= 1.3 and minf(p.s.x, p.s.z) <= 1.0:
			bags.append(p)
			continue
		if p.get("door", false):
			continue  # (the leaves are their own pieces: they swing open)
		var col: Color = p.color
		if skind == StructureKind.HOUSE_WALL:
			col = BuildingMaterials.house_color(int(size.y), col)
		if skind in [StructureKind.HOUSE_WALL, StructureKind.RUBBLE]:
			col = Res.vary(col, 0.05, rng)
		if skind == StructureKind.RUBBLE:
			continue  # (drawn as a heap, below)
		if skind == StructureKind.DEPOT:
			continue  # (its containers and command post stand where its parts are, below)
		if skind == StructureKind.MEDIC_TENT:
			continue  # (its tent stands where its part is, below)
		if skind == StructureKind.RESEARCH:
			continue  # (its walls are panels round the glazing's reveal, below)
		if skind == StructureKind.HOUSE_WALL:
			# (what it was tinted, for stains to fade into: see _tone)
			var drawn := Res.mat(col).albedo_color
			var pp: Vector3 = p.p
			var ps: Vector3 = p.s
			if _ruined:
				# a ruin's wall stands whole only to RUIN_CUT: above it each
				# part's masonry is its broken crown (see _ruin_crown), in the
				# colour it was drawn in
				var bottom: float = pp.y - ps.y * 0.5
				if pp.y + ps.y * 0.5 > RUIN_CUT + 0.01:
					_crown_parts.append([pp.x - ps.x * 0.5, pp.x + ps.x * 0.5, drawn])
				if bottom >= RUIN_CUT - 0.01:
					continue
				ps.y = minf(ps.y, RUIN_CUT - bottom)
				pp.y = bottom + ps.y * 0.5
			_body.append([Rect2(pp.x - ps.x * 0.5, pp.y - ps.y * 0.5, ps.x, ps.y), Mats.tint_for(_surf_kind(drawn, null), drawn)])
			if _ruined:
				# (square-edged, so the crown carries on up from it with no seam)
				_skinned(BuildingKit.plain(ps), Res.mat(col), pp, Vector3(0, p.r, 0), Vector3.ONE, true)
			else:
				_bx(pp, ps, col, p.r, true)
			continue
		_bx(p.p, p.s, col, p.r, skind != StructureKind.FLOOR)
	var tc := _flag_color()
	match skind:
		StructureKind.STONE_FORD:
			_ford_model(rng)
		StructureKind.LOW_WALL:
			var p: Dictionary = parts[0]
			if variant % 3 == 1:
				# a hedge: one continuous mass of overlapping leaf lumps, a little
				# uneven along the top, the odd shoot sticking up
				var n := maxi(3, int(size.x / 0.45))
				var hc := Res.vary(p.color, 0.06, rng)
				for i in n:
					var x := (float(i) + 0.5) / n * size.x - size.x * 0.5
					var r := rng.randf_range(0.5, 0.6)
					# (drawn in this order: the colour, then where it sits)
					var lmesh := Res.sphere(0.55, 8)
					var lmat := Res.mat(Res.vary(hc, 0.05, rng))
					_skinned(lmesh, lmat, Vector3(x, 0.6 + rng.randf_range(-0.04, 0.07), rng.randf_range(-0.05, 0.05)), Vector3.ZERO, Vector3(1.15, 1.12, 0.84) * (r / 0.55), true)
					if rng.randf() < 0.18:
						var smesh := Res.sphere(0.3, 6)
						var smat := Res.mat(Res.vary(hc, 0.05, rng).lightened(0.06))
						_skinned(smesh, smat, Vector3(x, 1.2, rng.randf_range(-0.15, 0.15)), Vector3.ZERO, Vector3(0.8, 1.3, 0.8), true)
			else:
				# a garden wall of field stone finished with stones on edge, or
				# of brick on a darker base course under a brick-on-edge coping
				_bx(p.p, p.s, p.color)
				var lk := _kit(rng)
				var lm := "brick" if variant % 3 == 2 else "fieldstone"
				BuildingWalls.coping(lk, p.s.x, p.s.z, p.s.y, lm, p.color)
				var wear := RandomNumberGenerator.new()
				wear.seed = rng.seed ^ 0x77ea7e12
				if wear.randf() < 0.5:
					for sd: float in [-1.0, 1.0]:
						BuildingWeathering.weeds(lk.at_point(Vector3(0, 0, sd * p.s.z * 0.5), Vector3(0, 0.0 if sd > 0.0 else PI, 0)), p.s.x, [], wear, 0.06)
				if lm == "brick":
					for sd: float in [-1.0, 1.0]:
						BuildingWalls.plinth(lk.at_point(Vector3(0, 0, sd * p.s.z * 0.5), Vector3(0, 0.0 if sd > 0.0 else PI, 0)), p.s.x, 0.22, lm, p.color)
		StructureKind.TALL_WALL:
			# a compound wall: cast in panels, capped, wire along the top
			var p: Dictionary = parts[0]
			var tk := _kit(rng)
			var top := BuildingWalls.coping(tk, p.s.x, p.s.z, p.s.y, "concrete", p.color)
			for sd: float in [-1.0, 1.0]:
				BuildingWalls.joints(tk.at_point(Vector3(0, 0, sd * p.s.z * 0.5), Vector3(0, 0.0 if sd > 0.0 else PI, 0)), p.s.x, p.s.y, 2.0, p.color)
			# new bright wire on some compounds, rusted brown on the older ones
			BuildingWire.topping(tk, p.s.x, top, 1.0, 3, "clean" if rng.randf() < 0.5 else "rust")
		StructureKind.HOUSE_WALL:
			_house_wall_detail(rng)
		StructureKind.CHURCH:
			_church_model(rng)
		StructureKind.CLOCKTOWER:
			# (variant: its masonry, brick or stone, and the tint of it)
			var brick := variant % 2 == 0
			var wall: Color = Color(0.56, 0.33, 0.25) if brick else BuildingMaterials.house_color(variant, CHURCH_DRESS)
			BuildingLandmarks.clock_tower(_kit(rng), Res.vary(wall, 0.04, rng), brick, rng)
		StructureKind.WATER_TOWER:
			BuildingLandmarks.water_tower(_kit(rng), rng)
		StructureKind.ROOF_LADDER:
			# up the back wall (+z) from the ground to over the parapet
			var lk := _kit(rng).at_point(Vector3(Vantage.roof_ladder_x(self), 0, size.z * 0.5 + 0.2))
			BuildingRailing.wall_ladder(lk, size.y + 0.2, 0.75, rng)
		StructureKind.RADAR:
			# (the antenna turns on its pedestal: a piece of its own, see _view_process)
			_spin = Node3D.new()
			_spin.name = "Spin"
			_spin.position = Vector3(0, Vantage.RADAR_DECK + Vantage.RADAR_HUT.y + 0.58, 0)
			_spin.rotation.y = rng.randf() * TAU
			model.add_child(_spin)
			BuildingLandmarks.radar_mast(_kit(rng), BuildingKit.nodes(_spin, rng), rng)
		StructureKind.RUBBLE:
			# a heap of broken masonry over the boxes it covers with: where a
			# house's wall came down (its colour index one up in size.y, see
			# _rubble_of), what that wall was built of
			var made := ""
			var brick := Color(0.5, 0.29, 0.22)
			var face: Variant = null
			if size.y >= 1.0:
				var hci := int(size.y) - 1
				var hmat := BuildingMaterials.house(hci)
				var hcol := BuildingMaterials.house_color(hci, HOUSE_COLORS[hci % HOUSE_COLORS.size()])
				made = BuildingMaterials.value(hmat, "finish", "")
				brick = Mats.COMMON_BRICK if made == "render" else hcol
				face = hcol if made == "render" else (null as Variant)
			BuildingWeathering.heap(_kit(rng), size.x, maxf(1.0, size.z), rng, made, brick, face)
		StructureKind.FLOOR:
			# a rug in most houses' main room, lying flat
			# (a ruin's charred, under what fell on it)
			if size.x > 3.0 and size.z > 3.0 and rng.randf() < 0.65 and variant != 2 and variant != 3:
				var fabric: Color = BuildingFurnishings.FABRICS[rng.randi() % BuildingFurnishings.FABRICS.size()]
				BuildingFurnishings.rug(_kit(rng), Vector3(rng.randf_range(-0.6, 0.6), 0.06, rng.randf_range(-0.5, 0.5)),
					Vector2(minf(size.x * 0.4, 3.0), minf(size.z * 0.4, 2.2)), fabric.lerp(Color(0.1, 0.09, 0.08), 0.72) if variant == 1 else fabric)
			# a ruin: its roof burned and fell in on the floor
			if variant == 1 and size.x > 3.0 and size.z > 3.0:
				BuildingWeathering.ruin(_kit(rng), size, 0.06, rng)
			# a barn: straw over its floor
			if variant == 2:
				BuildingWeathering.straw(_kit(rng), size, 0.06, rng)
			# a church: flagstones, pews, the altar
			if variant == 3:
				_church_floor(rng)
			# a lived-in room big enough for it: the table and its chairs (a
			# stream of its own, so the rug lies where it did)
			var home := RandomNumberGenerator.new()
			home.seed = rng.seed ^ 0x7ab1e5
			if variant == 0 and size.x > 4.5 and size.z > 4.5 and home.randf() < 0.75:
				BuildingInteriors.table(_kit(home), size, BuildingInteriors.WOODS[home.randi() % BuildingInteriors.WOODS.size()], home)
			# a shop's: its shelving, its counter, its stock
			if variant == 3:
				BuildingInteriors.shop(_kit(home), size, home, entry)
			# a barn's: the hay, the stalls, the cart, the bench (clear of the
			# wall its door is in)
			if variant == 2:
				BuildingFarm.barn(_kit(home), size, entry, home)
		StructureKind.BRIDGE:
			_bridge_model(rng)
			_bridge_shown = _bridge_look()
			if variant != BridgeModels.QUAY and (wrecked or not built):
				_bridge_ruin(rng)
		StructureKind.DOCK:
			DockModel.build(model, team, size)
		StructureKind.ROOF:
			if size.y > BuildingStoreys.GROUND + 0.5:
				_storey_model(rng)
			_roof_model(rng)
		StructureKind.CRATES:
			# stores stacked as they came off the lorry: framed crates and ammunition
			# boxes, each load on its pallet, inside the boxes the parts give for cover
			BuildingCargo.stack(_kit(rng), variant, rng)
		StructureKind.CAR:
			# parked cars: the island's own (hatchbacks, SUVs, pickups, 4x4s)
			# (variant 5: a farm's tractor, parked in its yard; 6 on, burnt out)
			var civ_key: String = "tractor" if variant % 6 == 5 else ["hatchback", "suv", "offroad", "mb4wd", "hatchback_sport"][_car_kind()]
			if civ_key in VmCiv.KEYS:
				_vehicle_model(civ_key, -1, eid, variant >= 6)
			else:
				var ck := VehicleModels.build_car(_car_kind(), parts[0].color, variant >= 6)
				model.add_child(ck.root)
		StructureKind.WRECK:
			var kind := vk if vk != "" else ("tank" if variant % 2 == 0 else "old_tank")
			_vehicle_model(kind, int(wreck_finish.get("team", -1)), int(wreck_finish.get("seed", eid)), wreck_finish.is_empty())
		StructureKind.TREE:
			tree_model(model, eid, variant)
		StructureKind.FOB:
			# command post: a square of tall HESCO cells under a roof of sheets
			# and bags (WorksModels.command_post), camouflage netting over it all,
			# the radio mast, stores
			WorksModels.command_post(model, rng, bags)
			for x: float in [-2.2, 2.2]:
				for z: float in [-2.2, 2.2]:
					_mk(Res.cyl(0.06, 0.06, 3.6, 6), "wood_dark", Vector3(x * 1.6, 1.8, z * 1.6))
			# (pitched over the corner poles and the block, a little higher in the
			# middle, its skirts hanging down to head height all round)
			var net := MeshInstance3D.new()
			net.mesh = WorksModels.net_mesh(eid % 2, 4.6, 3.52, 3.85, 3.45, 1.7)
			net.material_override = Mats.netting_tent(9.2)
			Camo.dress_net(net, 1 if team == 1 else 0)
			model.add_child(net)
			var fk := _kit(rng)
			# the net's corner poles guyed out to pegs
			for x: float in [-2.2, 2.2]:
				for z: float in [-2.2, 2.2]:
					BuildingWire.guy(fk, Vector3(x * 1.6, 3.4, z * 1.6), Vector3(x * 2.1, 0.0, z * 2.1), true, "peg")
			# the radio mast up through the net, guyed short to the roof of the block
			BuildingFittings.mast(fk, Vector3(-1.8, 0, -1.8), 9.0, 3, PI * 0.25, Color(0.25, 0.26, 0.27), 0.42, 2.4)
			_flag = _box(Vector3(-1.1, 7.6, -1.8), Vector3(1.4, 0.8, 0.04), tc)
			BuildingFittings.whip(fk, Vector3(1.8, 2.4, 1.6), 3.6)
			BuildingCargo.ammo_row(fk, Vector3(-4.6, 0, 3.8), 4, 3, rng)
			for i in 3:
				BuildingFittings.drum(fk, Vector3(3.6 + i * 0.65, 0, -3.9), Color(0.3, 0.33, 0.24), false, i * 0.7)
			_mk(Res.box(Vector3(1.2, 0.9, 0.8)), "paint", Vector3(4.0, 0.45, 3.6), Vector3(0, 0.3, 0), Color(0.33, 0.35, 0.28))
			_add_label(display_name(), 8.0)
		StructureKind.TOWN:
			# the town's supply dump: stores crated on a pallet with more under a
			# tarp, fuel drums, and a flagpole flying the colours of whoever holds
			# the place (the town's own while nobody does)
			var tk := _kit(rng)
			# (two pallet loads as BuildingCargo stacks them: boxes of rounds, and
			# a crate with boxes on it or a tall crate; the rest under the tarp)
			var top := INF
			for ix in 2:
				top = minf(top, BuildingCargo.pallet_load(tk, Vector3(0.55 + (ix - 0.5) * 1.2, 0, 0.35), 1 if ix == 0 else (0 if rng.randf() < 0.5 else 2), rng))
			_mk(Res.box(Vector3(1.32, 0.86, 1.12)), "canvas", Vector3(0.85, top + 0.43, 0.4), Vector3(0, 0.06, 0), Color(0.33, 0.36, 0.25))
			_mk(Res.prism(Vector3(1.12, 0.18, 1.34)), "canvas", Vector3(0.85, top + 0.95, 0.4), Vector3(0, PI * 0.5 + 0.06, 0), Color(0.31, 0.34, 0.23))
			var drum_cols := [Color(0.45, 0.17, 0.12), Color(0.2, 0.3, 0.42), Color(0.3, 0.33, 0.2), Color(0.62, 0.5, 0.18)]
			for ix in 2:
				for iz in 3:
					if ix == 0 and iz == 0 and rng.randf() < 0.5:
						continue
					var dp := Vector3(-1.45 + ix * 0.6 + rng.randf_range(-0.04, 0.04), 0.0, -0.4 + iz * 0.6)
					BuildingFittings.drum(tk, dp, drum_cols[rng.randi() % drum_cols.size()], false, (ix + iz) * 1.3, "paint")
			BuildingFittings.flagpole(tk, Vector3(-0.2, 0, -0.85), 7.2)
			_flag = _box(Vector3(0.52, 6.62, -0.85), Vector3(1.4, 0.86, 0.04), tc)
			_add_label(display_name(), 8.4)
		StructureKind.BARRACKS:
			# a hut of painted weatherboard on a concrete base under a sheeted
			# gable roof (gutters, downpipes, a stove pipe): framed windows down
			# both long sides, ledged double doors under a canopy, drums and a
			# generator by the walls
			var long_x := size.x >= size.z
			var L := size.x if long_x else size.z
			var W := size.z if long_x else size.x
			var bk := _kit(rng)
			var rk := bk.at_point(Vector3.ZERO, Vector3(0, 0.0 if long_x else PI * 0.5, 0))
			var wc := C_OLIVE
			var sheet := Color(0.42, 0.44, 0.4)
			var frame := Color(0.33, 0.25, 0.17)
			var rise := BuildingRoofs.gable(rk, L, W, 3.0, rad_to_deg(atan2(1.5, W * 0.5)), 0.35, "roof_sheet", sheet, {"gable_material": "timber",
				"gable_col": wc, "trim": wc.darkened(0.3), "gable_inset": 0.125, "gutters": true, "downpipes": [[L * 0.5 - 0.3, 1.0], [-(L * 0.5 - 0.3), -1.0]],
				"wall_face": W * 0.5})
			_mk(Res.box(Vector3(size.x + 0.5, 0.25, size.z + 0.5)), "concrete", Vector3(0, 0.12, 0))
			for face in 4:
				var out: Vector3 = [Vector3(0, 0, -1), Vector3(0, 0, 1), Vector3(-1, 0, 0), Vector3(1, 0, 0)][face]
				var flen := size.x if face < 2 else size.z
				var fk := bk.on_face(out * Vector3(size.x * 0.5, 0, size.z * 0.5), out)
				# the windows down the long sides and the door at the front, in
				# this face's own x (the front face's runs the other way)
				var along := 1.0 if fk.frame.basis.x.dot(Vector3(1, 0, 1)) > 0.0 else -1.0
				var wins: Array = []
				var gaps: Array = []
				var dx := -L * 0.15 * along
				if (face < 2) == long_x:
					for i in 3:
						var wx := (float(i) - 1.0) * L * 0.3 * along
						if face == 0 and absf(wx - dx) < 1.33:
							continue
						wins.append(wx)
						gaps.append(Rect2(wx - 0.62, 1.22, 1.24, 1.06))
				if face == 0:
					gaps.append(Rect2(dx - 0.75, 0.0, 1.5, 2.2))
				BuildingWalls.face(fk, flen, 3.0, "timber", wc, gaps, {"plinth": 0.0, "corners": [-flen * 0.5, flen * 0.5]})
				for wx: float in wins:
					BuildingOpenings.window(fk, Vector3(wx, 1.75, 0), Vector2(1.15, 0.95), {"material": "timber", "wall": wc, "frame": frame,
						"frame_kind": "wood_dark", "inset": -0.03, "glazing": 1.0, "transom": -1.0, "lit": rng.randf() < 0.65,
						"curtains": "blind" if rng.randf() < 0.4 else "", "curtain": Color(0.55, 0.52, 0.42)})
				if face == 0:
					BuildingOpenings.doorway(fk, Vector3(dx, 0, 0), Vector2(1.4, 2.1), {"material": "timber", "wall": wc, "inset": -0.05,
						"frame_kind": "wood_dark", "frame": frame, "step": false})
					for sd: float in [-1.0, 1.0]:
						BuildingOpenings.leaf(fk.at_point(Vector3(dx + sd * 0.69, 0, 0.035)), Vector2(0.68, 2.04), "ledged", wc.darkened(0.12), -sd)
					BuildingRoofs.canopy(fk.at_point(Vector3(dx, 2.75, 0)), 2.4, 1.3, "roof_sheet", sheet, wc.darkened(0.3))
					fk.box(Vector3(2.0, 0.2, 0.9), Vector3(dx, 0.1, 0.5), "concrete")
					for i in 2:
						BuildingFittings.drum(fk, Vector3(L * 0.38 * along - i * 0.66 * along, 0, 0.8), Color(0.3, 0.33, 0.24), false, i * 1.1)
			BuildingFittings.flue(rk, Vector3(-L * 0.3, 3.0 + rise * (1.0 - 0.6 / (W * 0.5)) - 0.08, 0.6), 0.11, 1.1)
			BuildingFittings.ac_unit(bk, Vector3(size.x * 0.5 + 0.55, 0, -0.8), PI * 0.5, Color(0.55, 0.56, 0.52))
			var hoist := BuildingFittings.flagpole(bk, Vector3(size.x * 0.4 - 0.55, 3.0 + rise - 0.1, 0), 1.3, Color(0.6, 0.6, 0.58), false)
			_flag = _box(hoist + Vector3(0.52, -0.25, 0), Vector3(1.0, 0.6, 0.04), tc)
		StructureKind.FACTORY:
			# a sheeted shed on a brick dado under a slab, north lights along
			# the roof, a roller shutter onto a loading apron between bollards,
			# glazing high along the sides and back, gutters and downpipes,
			# pipes on brackets down one side in and out of the wall, extract
			# cowls and the boiler's steel stack for the works chimney
			# (BuildingFactory has the walls and the chimney)
			var fk := _kit(rng)
			_mk(Res.box(Vector3(size.x + 0.4, 0.3, size.z + 0.4)), "concrete", Vector3(0, 5.15, 0), Vector3.ZERO, Color(0.48, 0.48, 0.46))
			BuildingRoofs.sawtooth(fk.at_point(Vector3(0, 5.3, 0)), size.x * 0.9, size.z * 0.8, 3, 0.9, "roof_sheet", Color(0.45, 0.47, 0.45), Color(0.3, 0.32, 0.3), true)
			BuildingFactory.walls(fk, size, Color(0.45, 0.46, 0.44), rng)
			_mk(Res.box(Vector3(6.4, 0.12, 3.4)), "concrete_floor", Vector3(0, 0.06, -size.z * 0.5 - 1.7))
			BuildingFittings.pipe(fk, Vector3(size.x * 0.5 + 0.25, 3.2, -size.z * 0.43), Vector3(size.x * 0.5 + 0.25, 3.2, size.z * 0.43), 0.18, Color(0.5, 0.42, 0.3), Vector3(-0.25, 0, 0), "steel", true)
			BuildingFittings.pipe(fk, Vector3(size.x * 0.5 + 0.25, 2.7, -size.z * 0.43), Vector3(size.x * 0.5 + 0.25, 2.7, size.z * 0.43), 0.12, Color(0.35, 0.37, 0.33), Vector3(-0.25, 0, 0), "steel", true)
			# the cowls stand on the north lights' slopes, through a flashing
			# laid on the sheet (`ang` the slopes' pitch, as sawtooth lays them)
			var ang := atan2(0.9, size.x * 0.9 / 3.0 * 0.78)
			for i in 2:
				var cx := -size.x * 0.25 + i * 1.4
				var cy := 5.3 + BuildingRoofs.sawtooth_rise(size.x * 0.9, 3, 0.9, cx) + 0.04
				fk.plate(Vector3(0.74, 0.012, 0.9), Vector3(cx, cy + 0.008, size.z * 0.32), "steel", Color(0.36, 0.37, 0.36), Vector3(0, 0, ang))
				BuildingFittings.flue(fk, Vector3(cx, cy - 0.38 * tan(ang), size.z * 0.32), 0.3, 0.5, Color(0.4, 0.41, 0.4), "steel")
			var mouth := BuildingFactory.chimney(fk, size, rng)
			if world != null and world.fx and world.fx.vfx and built:
				var stack := world.fx.vfx.make_burner(0.7)
				stack.position = mouth + Vector3(0, 0.15, 0)  # (out from under its rain cap)
				model.add_child(stack)
				world.fx.vfx.set_burning(stack, 0.0, 0.35)
			BuildingFittings.flagpole(fk, Vector3(-size.x * 0.4 - 0.66, 5.3, 0), 1.5, Color(0.6, 0.6, 0.58), false)
			_flag = _box(Vector3(-size.x * 0.4, 6.4, 0), Vector3(1.2, 0.7, 0.04), tc)
		StructureKind.MEDIC_TENT:
			# a field hospital: a frame tent with the red cross, stretchers and
			# stores at its door (BuildingTents; it stands where its part is)
			BuildingTents.field_hospital(_kit(rng), size, team, rng)
		StructureKind.RESEARCH:
			# a precast block under a slab: ribbon glazing round it, a steel
			# door, a dish, a guyed mast with the flag, plant on the roof and
			# a generator by the wall (everything on it casting a shadow: its
			# many small shadowless parts would each cost a draw call apart)
			var rk := _kit(rng)
			rk.sink.cast_all = true
			var wc := RESEARCH_WALL
			# (which panes have a blind drawn: a stream of their own)
			var blinds := RandomNumberGenerator.new()
			blinds.seed = rng.seed ^ 0xb11d
			rk.box(Vector3(size.x + 0.3, 0.2, size.z + 0.3), Vector3(0, 3.3, 0), "precast", wc.darkened(0.06))
			for face in 4:
				var out: Vector3 = [Vector3(0, 0, -1), Vector3(0, 0, 1), Vector3(-1, 0, 0), Vector3(1, 0, 0)][face]
				var flen := size.x if face < 2 else size.z
				var fk := rk.on_face(out * Vector3(size.x * 0.5, 0, size.z * 0.5), out)
				# (the panels' joints a quarter of the face apart, a mullion at
				# each: two panes to a panel, six along a side, three on the
				# front, where the door is beyond the band's end)
				var step := flen / 8.0
				var panes := 3 if face == 0 else 6
				var band := Vector2(panes * step + 0.05, 0.7)
				var bx := -1.5 * step if face == 0 else 0.0
				var gaps: Array = []
				if face == 0:
					gaps.append(Rect2(1.5 - 0.7, 0.0, 1.4, 2.2))
				gaps.append(Rect2(bx - band.x * 0.5, 2.1 - band.y * 0.5, band.x, band.y))
				# the walls: precast panels a quarter of a metre thick round the
				# band of glazing, which stands back in the reveal they leave
				# (a box for the body would fill it)
				var lo := 2.1 - band.y * 0.5
				var hi := 2.1 + band.y * 0.5
				for strip: Vector2 in [Vector2(0.0, lo), Vector2(hi, 3.2)]:
					fk.block(Vector3(flen, strip.y - strip.x, WALL_T), Vector3(0, (strip.x + strip.y) * 0.5, -WALL_T * 0.5), "precast", wc)
				for pier: Vector2 in [Vector2(-flen * 0.5, bx - band.x * 0.5), Vector2(bx + band.x * 0.5, flen * 0.5)]:
					fk.block(Vector3(pier.y - pier.x, band.y, WALL_T), Vector3((pier.x + pier.y) * 0.5, 2.1, -WALL_T * 0.5), "precast", wc)
				# (its plinth the dirt of the rain splashed off the apron)
				BuildingWalls.face(fk, flen, 3.2, "precast", wc, gaps, {"plinth": 0.0})
				BuildingWalls.plinth(fk, flen, 0.3, "precast", Color(0.47, 0.43, 0.37), gaps)
				# the lifting anchors cast into each panel's face, their
				# recesses grouted over once it was stood up: a round patch
				# of mortar where the crane's hook went in, a shade paler than
				# the grimed wall round it there under the slab (laid clear of
				# the grime, at 2 to 4 mm, so it carries its own)
				fk.part(_anchor_discs(flen, 0.0, 0.04), "precast", Transform3D(Basis.IDENTITY, Vector3(0, 0, 0.005)), wc.darkened(0.34), false)
				# the glazing a hand back in its reveal over a cast sill that
				# throws the rain off the wall: grey powder-coated frames
				# standing proud of the glass (the houses' panes, the sky in
				# them), and a slatted blind let down part way behind most panes
				var lit := rng.randf() < 0.8
				var back := -REVEAL - 0.035
				BuildingOpenings.ribbon(fk, Vector3(bx, 2.1, back), band, panes, Color(0.44, 0.46, 0.45), "paint", lit, null)
				fk.block(Vector3(band.x + 0.1, 0.06, REVEAL + 0.1), Vector3(bx, lo - 0.015, (0.06 - REVEAL - 0.04) * 0.5), "precast", wc.lightened(0.04))
				# (the glass in bands, what it mirrors: the sky, lightest high
				# up, then the haze and the dark line of the trees across the
				# way at its foot, for there's no telling it from paint flat)
				var gh := band.y - 0.04
				var top := 2.1 + gh * 0.5
				for g: Array in [[0.0, 0.25, Color(0.47, 0.51, 0.55)], [0.25, 0.5, Color(0.42, 0.46, 0.5)], [0.5, 0.7, Color(0.37, 0.41, 0.45)],
						[0.7, 0.82, Color(0.28, 0.32, 0.31)], [0.82, 1.0, Color(0.21, 0.24, 0.22)]]:
					var g0: float = g[0]
					var g1: float = g[1]
					fk.plate(Vector3(band.x - 0.04, gh * (g1 - g0), 0.006), Vector3(bx, top - gh * (g0 + g1) * 0.5, back - 0.02), "window_lit" if lit else "glass", g[2])
				var pw := (band.x - 0.05) / panes
				# (all but one or none of a side's let down a third of the way
				# or more)
				var up := blinds.randi_range(-1, panes - 1)
				for i in panes:
					var drop := blinds.randf()
					if i == up:
						continue
					var bh := (band.y - 0.1) * minf(1.0, 0.3 + drop * 0.8)
					var px := bx - band.x * 0.5 + 0.025 + (i + 0.5) * pw
					fk.plate(Vector3(pw - 0.05, bh, 0.003), Vector3(px, hi - 0.05 - bh * 0.5, back - 0.016), "glass_blind", Color(0.42, 0.42, 0.4))
					fk.block(Vector3(pw - 0.05, 0.025, 0.012), Vector3(px, hi - 0.05 - bh, back - 0.012), "paint", Color(0.48, 0.48, 0.45))
				if face == 0:
					BuildingOpenings.doorway(fk, Vector3(1.5, 0, 0), Vector2(1.3, 2.1), {"material": "precast", "wall": wc, "inset": -0.05,
						"frame_kind": "metal_dark", "frame": Color(0.25, 0.26, 0.26)})
					BuildingOpenings.leaf(fk.at_point(Vector3(1.5 - 0.62, 0, 0.03)), Vector2(1.22, 2.04), "steel", Color(0.34, 0.37, 0.33), 1.0, "plain")
					# what a man sees of a steel door: its three hinges, the
					# lever on its rose, a kick plate worn bright, the closer
					for hy: float in [0.3, 1.05, 1.8]:
						fk.cyl(0.02, 0.02, 0.13, Vector3(0.9, hy, 0.06), "metal_dark", Color(0.22, 0.22, 0.21), Vector3.ZERO, 6, false)
					fk.block(Vector3(0.06, 0.16, 0.012), Vector3(1.98, 1.02, 0.058), "galvanised", Color(0.46, 0.47, 0.45))
					fk.block(Vector3(0.13, 0.025, 0.03), Vector3(1.93, 1.0, 0.075), "galvanised", Color(0.5, 0.51, 0.49))
					fk.block(Vector3(1.1, 0.24, 0.004), Vector3(1.5, 0.15, 0.054), "galvanised", Color(0.48, 0.49, 0.47))
					fk.block(Vector3(0.3, 0.06, 0.06), Vector3(1.1, 1.95, 0.085), "metal_dark", Color(0.24, 0.25, 0.24))
			BuildingFittings.dish(rk, Vector3(1.5, 3.412, 1.5), 1.2, Vector3(0.75, 0, 0.25), BuildingFittings.DISH.darkened(0.12), 0.9, true)
			BuildingFittings.mast(rk, Vector3(-2.2, 3.4, -2.2), 4.0, 3, 0.4, Color(0.3, 0.31, 0.32), 0.22, 3.4, [0.55])
			BuildingFittings.ac_unit(rk, Vector3(-1.6, 3.412, 1.4), 0.0, Color(0.52, 0.53, 0.5))
			_research_dress(rk, wc, rng)
			# (the flag on the mast's halyard, hanging in light air, the line
			# from the pulley at the mast's head to its top clip and on down
			# from its bottom clip to the cleat; a cloth so thin casts no
			# shadow worth the speckle it throws on itself)
			_flag = Res.mi(model, _cloth(Vector2(0.8, 0.5)), Res.mat(tc), Vector3(-2.12, 7.2, -2.2), Vector3(0, 0.35, 0), false)
			var line := Color(0.7, 0.68, 0.6)
			rk.rod(Vector3(-2.15, 7.38, -2.2), Vector3(-2.12, 7.2, -2.2), 0.006, "canvas", line, 3, false)
			rk.rod(Vector3(-2.12, 6.7, -2.2), Vector3(-2.125, 4.64, -2.2), 0.006, "canvas", line, 3, false)
			rk.plate(Vector3(0.03, 0.12, 0.03), Vector3(-2.13, 4.6, -2.2), "metal_dark", Color(0.18, 0.18, 0.17))
		StructureKind.DEPOT:
			# a side's headquarters: two containers either side of a yard under a
			# net, the command post at the back of it, a barrier at the gate
			# (BuildingDepot; they stand where its parts are)
			var hoist := BuildingDepot.compound(_kit(rng), size if size.z > 5.0 else Vector3(17, 3, 11), team, tc, rng)
			BuildingDepot.net(model, team)
			_flag = _box(hoist + Vector3(0.72, -0.42, 0), Vector3(1.4, 0.84, 0.04), tc)
			_add_label(display_name(), 10.0)
		StructureKind.SANDBAGS:
			WorksModels.apron(model, size.x * 0.5 + 0.25, 0.75)
		StructureKind.CONCRETE_WALL, StructureKind.HESCO, StructureKind.BARRICADE, StructureKind.AMMO_CACHE, StructureKind.CAMO_NET:
			works_keep = WorksModels.build(self, model, rng, bags)
		StructureKind.TRENCH:
			# the hole itself is drawn by the TrenchNet; here: the dig site while it's
			# being dug, and a little kit along the lip once it's done
			var site := Node3D.new()
			site.name = "Site"
			model.add_child(site)
			for sz: float in [-0.75, 0.75]:
				var tape := Res.mi(site, Res.box(Vector3(size.x, 0.03, 0.05)), Res.mat(Color(0.85, 0.82, 0.7)), Vector3(0, 0.3, sz), Vector3.ZERO, false)
				tape.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				for x in [-size.x * 0.5, 0.0, size.x * 0.5]:
					Res.mi(site, Res.box(Vector3(0.05, 0.4, 0.05)), Res.mat(C_WOOD), Vector3(x, 0.2, sz), Vector3.ZERO, false)
			var scrape := Res.mi(site, Res.box(Vector3(size.x, 0.04, 1.4)), Res.mat(Color(0.16, 0.12, 0.08)), Vector3(0, 0.02, 0), Vector3.ZERO, false)
			scrape.name = "Scrape"
			for i in 3:
				var pile := Res.mi(site, Res.sphere(0.55, 8), Res.mat(Res.vary(Color(0.24, 0.19, 0.13), 0.05, rng)), Vector3((i - 1) * size.x * 0.33, 0.0, 1.35 * (1.0 if i % 2 == 0 else -1.0)), Vector3.ZERO, false)
				pile.scale = Vector3(1.4, 0.55, 0.9)
				pile.name = "Pile%d" % i
			var damage := Node3D.new()
			damage.name = "Damage"
			model.add_child(damage)
			for i in 5:
				var x := rng.randf_range(-size.x * 0.35, size.x * 0.35)
				var z := rng.randf_range(-0.35, 0.35)
				Res.mi(damage, Res.box(Vector3(0.12, 0.08, rng.randf_range(0.4, 0.9))), Res.mat(C_WOOD.darkened(0.3)), Vector3(x, 0.18, z), Vector3(0.15, rng.randf() * TAU, 0.2), false)
			_make_trench_furnishings()
		StructureKind.WIRE, StructureKind.MINES, StructureKind.TANK_TRAP:
			works_keep = WorksModels.build(self, model, rng, bags)
		StructureKind.MG_NEST, StructureKind.HMG_NEST:
			_mg_model(rng, bags)
			if variant != 1:
				WorksModels.apron(model, foot.x + 0.3, foot.y + 0.3)
			elif world != null:
				# the trench it's dug into clears its own parapet and kit from the bay
				for other in world.structures_near(position, 8.0):
					if other.skind == StructureKind.TRENCH and not other.gone and other.model != null:
						other.refresh_trench_furnishings()
		StructureKind.MORTAR_PIT:
			# the floor dug out and trodden flat inside the ring of bags
			WorksModels.pit_floor(model, 1.7)
			WorksModels.apron(model, 2.8, 2.8)
			WorksModels.build(self, model, rng, bags)
		StructureKind.AT_POST:
			WorksModels.apron(model, foot.x + 0.3, foot.y + 0.3)
			WorksModels.build(self, model, rng, bags)
		StructureKind.BUNKER:
			if team == 1:
				# a log-and-earth dugout: earth banked against the walls up to the
				# firing slits, a roof of logs under a mound of earth and bags,
				# log posts at the corners and a lintel log over every slit
				for i in 9:
					var lgg := Res.mi(model, Res.cyl(0.15, 0.16, 6.3, 7), Res.mat(C_WOOD.darkened(0.25)), Vector3(-2.8 + i * 0.7, 2.5, 0), Vector3(PI / 2, 0, 0))
					lgg.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				var soil_variant := posmod(eid, 4)
				var mound := _mk(WorksModels.roof_soil(soil_variant), "bank", Vector3(0, 2.6, 0), Vector3.ZERO, Color(0.29, 0.27, 0.17))
				mound.material_override = TrenchNet.bank_material()
				for x: float in [-2.85, 2.85]:
					for z: float in [-2.85, 2.85]:
						Res.mi(model, Res.cyl(0.16, 0.18, 2.5, 7), Res.mat(C_WOOD.darkened(0.3)), Vector3(x, 1.25, z))
				Res.mi(model, Res.cyl(0.13, 0.13, 3.0, 7), Res.mat(C_WOOD.darkened(0.3)), Vector3(0, 1.72, -2.86), Vector3(0, 0, PI / 2))
				for sx: float in [-1.0, 1.0]:
					Res.mi(model, Res.cyl(0.13, 0.13, 2.2, 7), Res.mat(C_WOOD.darkened(0.3)), Vector3(sx * 2.86, 1.72, 0), Vector3(PI / 2, 0, 0))
				WorksModels.berms(model, 2.8, 1.0, 2.0, true, self)
				for i in 6:
					var x := -2.0 + i * 0.8
					var y := 2.6 + WorksModels.roof_soil_height(Vector2(x, -2.2), soil_variant) + 0.08
					bags.append({"p": Vector3(x, y, -2.2), "s": Vector3(0.75, 0.2, 0.45), "r": rng.randf_range(-0.09, 0.09)})
			else:
				# reinforced concrete, cast in place (BuildingPillbox): the walls
				# drawn from their parts as one pour with chamfered corners; the
				# roof slab over them, its observation cupola, hatch and vent; a
				# splayed embrasure at every slit; earth banked up to the slits,
				# the steel doors open at the back, a whip aerial; the grime of a
				# season and the bullet strikes round the slits
				var bk := _kit(rng)
				if team == 0:
					bk.paint = team  # (the Coalition's painted over in its camouflage)
				var wc := BuildingPillbox.CONCRETE
				BuildingPillbox.walls(bk, parts, wc)
				BuildingPillbox.roof(bk, BuildingPillbox.WEATHERED, rng)
				BuildingPillbox.embrasure(bk.on_face(Vector3(0, 0, -BuildingPillbox.HALF), Vector3.FORWARD), 2.6, wc)
				for sx: float in [-1.0, 1.0]:
					BuildingPillbox.embrasure(bk.on_face(Vector3(sx * BuildingPillbox.HALF, 0, 0), Vector3(sx, 0, 0)), 1.8, wc)
				WorksModels.berms(model, 2.8, 0.95, 2.0, false, self)
				var rear := bk.on_face(Vector3(0, 0, BuildingPillbox.HALF), Vector3.BACK)
				BuildingPillbox.door(rear, 2.0, 1.9)
				BuildingPillbox.step_irons(rear, 2.2)
				BuildingFittings.whip(bk, Vector3(-1.2, BuildingPillbox.SLAB_TOP, 1.2), 2.4)
				BuildingPillbox.weather(bk, parts, wc, rng)
			_box(Vector3(0, 0.02, 0), Vector3(4.4, 0.04, 4.4), Color(0.3, 0.29, 0.27), 0.0, false)
		StructureKind.WATCHTOWER:
			for p in parts:
				_box(p.p, p.s, C_WOOD if p.s.y > 1.0 else C_WOOD.lightened(0.05), p.r)
			WorksModels.tower(model, rng, bags)
		StructureKind.HELIPAD:
			# a forward helipad (BuildingAirfield): the pad laid to the ground
			# under it, its markings and edge lights, the windsock, the fuel
			# and the fire point
			var ground := Callable()
			if world != null and not world.terrain.landform.heights.is_empty():
				var site := Transform3D(Basis(Vector3.UP, yaw), position)
				var land: Landform = world.terrain.landform
				var foot_y := position.y
				ground = func(p: Vector3) -> float: return land.height(site * p) - foot_y
			var wind := Basis(Vector3.UP, -yaw) * Fires.WIND
			var hoist := BuildingAirfield.helipad(_kit(rng), size, team, rng, wind, ground)
			# its flag hangs from the halyard as cloth, out with the wind as the
			# windsock flies (the halyard runs 6 cm off the pole)
			var downwind := Vector3(wind.x, 0, wind.z).normalized()
			_flag = Res.mi(model, BuildingAirfield.flag_mesh(), Res.mat(tc), hoist - Vector3(0.06, 0, 0) + downwind * 0.05, Vector3(0, atan2(-wind.z, wind.x), 0), true)
		StructureKind.TUNNEL:
			# a dug shaft, shored, sandbagged, a sheet propped over it (WorksModels)
			var hang := WorksModels.tunnel_mouth(model, rng)
			_flag = _box(hang, Vector3(0.5, 0.3, 0.03), tc)
	if not bags.is_empty():
		_bag_walls(bags, rng)
	var stage_at := Time.get_ticks_usec() if _debug_slow else 0
	_skin(model)
	if stage_at:
		_build_stages = "made %.1f, skin %.1f" % [(stage_at - _build_started) / 1000.0, (Time.get_ticks_usec() - stage_at) / 1000.0]
		stage_at = Time.get_ticks_usec()
	var keep: Array = [_flag] if _flag else []
	keep.append_array(works_keep)
	var lods: Array = []  # [node, what stays out of its distant mesh]
	for lf in _door_leaves:
		keep.append(lf[0])
	if _spin != null:
		keep.append(_spin)
		Mats.merge_static(_spin)
	if not _mg.is_empty():
		# the gun turns and kicks: each moving piece is its own single mesh
		keep.append(_mg.root)
		for n in [_mg.root, _mg.traverse, _mg.elev, _mg.body]:
			Mats.merge_static(n, [], false, false, true)
	# (a wreck's debris stays its own mesh: it lies level however the wreck lies)
	for nm: String in ["Site", "Done", "Damage", "Debris"]:
		var sub := model.get_node_or_null(nm) as Node3D
		if sub:
			keep.append(sub)
			var moving: Array = []
			if nm == "Site":
				for child in sub.get_children():
					if child.name == "Scrape" or String(child.name).begins_with("Pile"):
						moving.append(child)
			Mats.merge_static(sub, moving)
			lods.append([sub, moving])
	if _bake:
		_bake.commit(model)
		_bake = null
	if stage_at:
		_build_stages += ", bake %.1f" % ((Time.get_ticks_usec() - stage_at) / 1000.0)
		stage_at = Time.get_ticks_usec()
	Mats.merge_static(model, keep)
	if stage_at:
		_build_stages += ", merge %.1f" % ((Time.get_ticks_usec() - stage_at) / 1000.0)
	if own_lod:
		lods.append([model, keep])
		for e: Array in lods:
			ModelLod.distant_later(e[0], FORT_LOD, e[1])
	Mats.keep_flat = false
	if share > 0 and not share_before.is_empty():
		_share_keep(share, share_before, share_children)
	# (a freshly killed vehicle's fire is the server's: see Fires and _burn_view)


var _trench_furnishing_key := ""


func _trench_neighbors_key() -> String:
	if world == null:
		return ""
	var ids: Array[int] = []
	for other in world.structures_near(position, size.x * 0.5 + 5.0):
		if other != self and other.skind == StructureKind.TRENCH and not other.gone and other.trench_depth() > 0.15:
			ids.append(other.eid)
		elif other.skind in [StructureKind.MG_NEST, StructureKind.HMG_NEST] and other.variant == 1 and not other.gone:
			ids.append(-other.eid)  # a gun bay dug into the line takes the place of the bay's own kit
	ids.sort()
	return str(ids)


## Joining a cut removes the soil that held an old parapet and its retaining boards.
func refresh_trench_furnishings() -> void:
	if model == null or _trench_furnishing_key == _trench_neighbors_key():
		return
	if world.structure_view:
		world.structure_view.unbatch(self)
	var previous := model.get_node_or_null("Done")
	if previous:
		model.remove_child(previous)
		previous.queue_free()
	_make_trench_furnishings()
	var done := model.get_node("Done") as Node3D
	_skin(done)
	Mats.merge_static(done)
	_update_visual()


func _make_trench_furnishings() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = eid * 7919 + variant + 1709
	var done := Node3D.new()
	done.name = "Done"
	model.add_child(done)
	var kit_bags := TrenchFittings.furnish(self, done, rng)
	if not kit_bags.is_empty():
		_bag_walls(kit_bags, rng, done)
	_trench_furnishing_key = _trench_neighbors_key()

static var _bag_mesh: ArrayMesh


## A filled sandbag in a unit box (its length along x): a pillow pressed flat
## top and bottom by the bags above it, slumped along the middle, the tied
## neck at +x narrower, lower and folded under (`segs` facets round it and
## `rings` along it: fewer for a bag that's one of many in a merged model).
static func _pillow(segs := 16, rings := 9) -> ArrayMesh:
	var k := 0.4
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var grid := []
	for r in rings + 1:
		var row := []
		var th := PI * float(r) / rings
		for sg in segs + 1:
			var ph := TAU * float(sg) / segs
			var n := Vector3(sin(th) * cos(ph), cos(th), sin(th) * sin(ph))
			var p := Vector3(signf(n.x) * pow(absf(n.x), k), signf(n.y) * pow(absf(n.y), k * 1.9), signf(n.z) * pow(absf(n.z), k * 1.1)) * 0.5
			var e := smoothstep(0.2, 0.5, p.x)
			p.y = p.y * (1.0 - 0.3 * e) - 0.07 * e
			p.z *= 1.0 - 0.18 * e
			if p.y > 0.0:
				p.y -= 0.06 * (1.0 - 4.0 * p.x * p.x) * (p.y / 0.5)
			row.append(p)
		grid.append(row)
	for r in rings:
		for sg in segs:
			var q := [grid[r][sg], grid[r][sg + 1], grid[r + 1][sg + 1], grid[r + 1][sg]]
			for idx: int in [0, 2, 1, 0, 3, 2]:
				st.add_vertex(q[idx])
	st.index()
	st.generate_normals()
	# (lighter versions of its own: a FOB lays some eight hundred of them, each
	# drawn in full in every shadow cascade wherever it stood)
	return ModelLod.with_levels(st.commit())


## The bags each side fills, as [colour (against the bag cloth), share]: the
## Coalition's coyote and tan polypropylene with some olive; the Rebels'
## hessian, faded feed sacks and surplus grey-green; a mix for the rest. All
## of them muted and close in tone, as sacks are a season out in the sun and
## the dust: no lot stands out of a wall brighter or redder than the earth
## they're filled with (the first lots, nearly white feed sacks and a
## near-orange hessian, read as candy against the scanned ground and walls).
const BAG_COLS := [
	[[Color(1.0, 0.98, 1.04), 0.55], [Color(1.1, 1.1, 1.2), 0.25], [Color(0.84, 0.92, 0.95), 0.2]],
	[[Color(0.94, 0.92, 0.98), 0.45], [Color(1.12, 1.16, 1.32), 0.3], [Color(0.86, 0.96, 1.1), 0.1], [Color(1.0, 1.0, 1.0), 0.15]],
	[[Color(1.0, 1.0, 1.0), 0.5], [Color(0.94, 0.92, 0.98), 0.3], [Color(1.12, 1.16, 1.32), 0.2]],
]
## The dust of the ground they stand on, against the bag cloth: a dull
## grey-brown that tones every lot down toward the earth round them.
const BAG_DUST := Color(0.84, 0.82, 0.9)
const BAG_CLOTH := Color(0.5, 0.45, 0.33)  # the "bag" surface's own colour
## Bags filled from a trench's own spoil and left out in it: all one hessian,
## caked in the same earth, so a parapet reads as part of the ground.
const TRENCH_BAGS := [[Color(0.86, 0.82, 0.76), 1.0]]


## Bags laid in a trench line (its parapet, a gun bay dug into it).
func _trench_bags() -> bool:
	return skind in [StructureKind.TRENCH, StructureKind.BUNKER] or (skind in [StructureKind.MG_NEST, StructureKind.HMG_NEST] and variant == 1)


## Stacks individual sandbags to fill each part box the way they're laid in
## the field: courses of stretchers (along the wall) and, in a thick wall,
## headers (across it, ends to the face) between them, joints broken from one
## course to the next, each course set back a little from the one below so the
## face leans back; the odd bag a different colour, turned or askew.
func _bag_walls(list: Array, rng: RandomNumberGenerator, parent: Node3D = null) -> void:
	if _bag_mesh == null:
		_bag_mesh = _pillow()
	var pal: Array = BAG_COLS[team] if team >= 0 and team <= 1 else BAG_COLS[2]
	if _trench_bags():
		pal = TRENCH_BAGS
	var lot := rng.randi() % pal.size()  # most of a wall's bags come from one lot
	var xf: Array[Transform3D] = []
	var cols: Array[Color] = []
	for p in list:
		var s: Vector3 = p.s
		var along_x := s.x >= s.z
		var length := s.x if along_x else s.z
		var depth := s.z if along_x else s.x
		var rows := maxi(1, int(round(s.y / 0.19)))
		var rh := s.y / rows
		var pb := Basis(Vector3.UP, float(p.r))
		var headers := depth >= 0.62 and length >= 0.9 and rows > 1
		for row in rows:
			var y := -s.y * 0.5 + rh * (row + 0.5)
			var dr := depth * (1.0 - 0.16 * float(row) / float(rows - 1)) if depth > 0.5 and rows > 2 else depth
			if headers and row % 2 == 1:
				var hn := maxi(1, int(round(dr / 0.6)))
				var cnt := maxi(1, int(floor(length / 0.3)))
				var bw := length / cnt
				for d in hn:
					var dz := (float(d) + 0.5) / hn * dr - dr * 0.5
					for i in cnt:
						var a := (float(i) + 0.5) * bw - length * 0.5
						_bag(xf, cols, p, pb, along_x, Vector3(a, y, dz), PI * 0.5, Vector3(dr / hn * 1.03, rh * 1.12, bw * 1.08), row == rows - 1, rng, pal, lot)
				continue
			var deep := maxi(1, int(round(dr / 0.42)))
			var n := maxi(1, int(ceil(length / 0.5)))
			var bl := length / n
			var course := row / 2 if headers else row
			var shifted := course % 2 == 1
			var cnt2 := n - 1 if shifted else n
			if cnt2 <= 0:
				continue
			for d in deep:
				var dz2 := (float(d) + 0.5) / deep * dr - dr * 0.5
				for i in cnt2:
					var a2 := (float(i) + 0.5) * bl - length * 0.5 + (0.5 * bl if shifted else 0.0)
					_bag(xf, cols, p, pb, along_x, Vector3(a2, y, dz2), 0.0, Vector3(bl * 1.04, rh * 1.12, minf(0.42, dr / deep) * 1.05), row == rows - 1, rng, pal, lot)
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = _bag_mesh
	mm.instance_count = xf.size()
	for i in xf.size():
		mm.set_instance_transform(i, xf[i])
		mm.set_instance_color(i, cols[i])
	mm.custom_aabb = Structure.bounds_of(mm.mesh, xf)
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	mmi.material_override = Mats.get_mat("bag")
	(parent if parent else model).add_child(mmi)


## One bag: `lp` in the wall's own frame (along it, up, across it), `turn`
## more about the vertical (headers lie across), `sz` its size.
func _bag(xf: Array[Transform3D], cols: Array[Color], p: Dictionary, pb: Basis, along_x: bool, lp: Vector3, turn: float, sz: Vector3, top: bool, rng: RandomNumberGenerator, pal: Array, lot: int) -> void:
	lp += Vector3(rng.randf_range(-0.03, 0.03), rng.randf_range(-0.012, 0.012), rng.randf_range(-0.025, 0.025))
	var q := lp if along_x else Vector3(lp.z, lp.y, lp.x)
	var yaw_v := (0.0 if along_x else PI / 2) + turn + rng.randf_range(-0.09, 0.09) + (PI if rng.randf() < 0.5 else 0.0)
	var b := pb * Basis(Vector3.UP, yaw_v) * Basis(Vector3.RIGHT, rng.randf_range(-0.05, 0.05)) * Basis(Vector3.FORWARD, rng.randf_range(-0.04, 0.04))
	xf.append(Transform3D(b.scaled_local(sz), p.p + pb * q))
	# the colour: mostly the wall's lot, bleached a little on top
	var pick := lot
	if rng.randf() < 0.45:
		var r := rng.randf()
		for i in pal.size():
			r -= float(pal[i][1])
			if r <= 0.0:
				pick = i
				break
	var c: Color = pal[pick][0]
	var k := rng.randf_range(0.9, 1.04) + (0.05 if top else 0.0)
	if _trench_bags():
		c = c.lerp(C_DIRT * 1.5, 0.4 if top else 0.55)
		k = rng.randf_range(0.9, 1.0) + (0.04 if top else 0.0)
	else:
		# the earth they were filled from and the dust of the fighting on
		# them: more on the lower courses, where boots and rain splash it
		# (how much, from his tone's own draw: the generator gives the same
		# bags in the same places as before)
		c = c.lerp(BAG_DUST, 0.15 + 1.4 * absf(k - 0.97) + (0.0 if top else 0.15))
	var want := Color(clampf(BAG_CLOTH.r * c.r * k, 0.0, 1.0), clampf(BAG_CLOTH.g * c.g * k, 0.0, 1.0), clampf(BAG_CLOTH.b * c.b * k, 0.0, 1.0)).srgb_to_linear()
	var base := BAG_CLOTH.srgb_to_linear()
	cols.append(Color(want.r / base.r, want.g / base.g, want.b / base.b))


# --- surfaces --------------------------------------------------------------------

const SURF_REFS := [
	[C_STONE, "stone"], [C_CONCRETE, "concrete"], [C_SAND, "sandbag"], [C_WOOD, "wood"],
	[C_DIRT, "earth"], [C_STEEL, "steel"], [C_OLIVE, "canvas"], [Color(0.86, 0.85, 0.8), "canvas_white"],
	[Color(0.45, 0.46, 0.44), "corrugated"], [Color(0.42, 0.31, 0.2), "wood_dark"],
	[Color(0.3, 0.33, 0.2), "paint"], [Color(0.58, 0.37, 0.28), "brick"], [Color(0.28, 0.38, 0.18), "foliage"],
]


## Swaps the flat colour materials of the model for procedural surfaces,
## keeping each part's colour as a tint.
func _skin(n: Node) -> void:
	for c in n.get_children():
		if c is MeshInstance3D and c != _flag:
			var sm := (c as MeshInstance3D).material_override as StandardMaterial3D
			if _skinnable(sm):
				var col := sm.albedo_color
				var kind := _surf_kind(col, (c as MeshInstance3D).mesh)
				if kind == "foliage":
					c.material_override = Mats.foliage()
					Mats.set_inst(c, &"tint", col)
				else:
					Mats.apply(c, kind, Mats.tint_for(kind, col))
		_skin(c)


## A flat colour _skin puts on one of our surfaces (not glowing, unlit or see-through).
static func _skinnable(sm: StandardMaterial3D) -> bool:
	return sm != null and not sm.emission_enabled and sm.shading_mode != BaseMaterial3D.SHADING_MODE_UNSHADED and sm.albedo_color.a > 0.99


func _surf_kind(c: Color, mesh: Mesh) -> String:
	var kind := _plain_surf_kind(c, mesh)
	# (the Coalition's concrete bunker is painted over in its camouflage, as
	# pillboxes were; the base's barracks, works and labs keep their own paint)
	if skind == StructureKind.BUNKER and team == 0:
		return Camo.painted("precast" if kind == "concrete" else kind, team)
	return kind


func _plain_surf_kind(c: Color, mesh: Mesh) -> String:
	var v := maxf(c.r, maxf(c.g, c.b))
	var dark_v := v < 0.16
	match skind:
		StructureKind.HOUSE_WALL:
			return _face_surface(BuildingMaterials.house(int(size.y)))
		StructureKind.FLOOR:
			return "floor_tiles" if variant < 2 else "concrete_floor"
		StructureKind.RUBBLE:
			return "rubble"
		StructureKind.LOW_WALL:
			# a stone garden wall is field stone, random rubble (its top is
			# stones on edge: see BuildingWalls.cock_and_hen)
			if variant % 3 == 0 and Res.box_size(mesh) != Vector3.ZERO:
				return "fieldstone"
		StructureKind.CRATES:
			return "wood" if not dark_v else "metal_dark"
		StructureKind.CAR:
			if c.b > c.r and v < 0.25:
				return "glass"
			return "rubber" if dark_v else "car_paint"
		StructureKind.WRECK:
			return "burnt"
		StructureKind.TREE:
			return "foliage" if c.g > c.r * 1.2 else "bark"
		StructureKind.FACTORY, StructureKind.DEPOT:
			if Res.box_size(mesh) != Vector3.ZERO and c.r > 0.2 and absf(c.r - c.g) > 0.05:
				return "corrugated"
		StructureKind.FOB:
			if Res.box_size(mesh).y > 2.0:
				return "hesco"
		StructureKind.HELIPAD:
			return "concrete" if not dark_v else "metal_dark"
		StructureKind.MEDIC_TENT:
			if c.r > 0.7 and c.g < 0.2:
				return "paint"
		StructureKind.BARRACKS:
			if mesh is PrismMesh:
				return "corrugated"
			if Res.box_size(mesh).y > 2.5:
				return "wood_painted"
		StructureKind.BUNKER:
			if team != 1:
				return "precast"
			if mesh is SphereMesh or mesh is PrismMesh:
				return "earth"  # the dugout's mound and banked earth
			if team == 1 and c.r > c.b * 1.6 and v < 0.5:
				return "wood_dark"
		StructureKind.TRENCH:
			if Res.box_size(mesh).y > 0.5 and c.r < 0.4 and c.r > c.b * 1.5:
				return "earth"
	if dark_v:
		return "gunmetal_w"
	var best := "paint"
	var bd := 1e9
	var cn := Vector3(c.r, c.g, c.b) / v
	for r in SURF_REFS:
		var rc: Color = r[0]
		var rv := maxf(rc.r, maxf(rc.g, rc.b))
		var d := (Vector3(rc.r, rc.g, rc.b) / rv).distance_squared_to(cn) + 0.25 * (v - rv) * (v - rv)
		if d < bd:
			bd = d
			best = r[1]
	return best


func _add_label(_text: String, h: float) -> void:
	label_h = h
