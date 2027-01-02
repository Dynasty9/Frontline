class_name StructureRuin
extends RefCounted
## A building coming apart: shell holes punched in its walls, battered,
## smashed by a tank, destroyed (rubble, floors brought down), falling in
## once too many walls are gone, blown to nothing, and a wreck tossed by a
## blast. The state stays on the Structure; it keeps the public calls
## and those made deferred by name as one-line calls.


## (server) A blast at `p` that did `amount` holes this wall or roof.
static func hole_at(bd: Structure, p: Vector3, amount: float) -> void:
	var l := Basis(Vector3.UP, -bd.yaw) * (p - bd.position)
	var r: float
	var at: Vector2
	if bd.skind == StructureKind.ROOF:
		# (a burst inside the house: the round came down through the roof
		# over it; a church's slate on its great trusses takes more than that)
		if absf(l.x) > bd.size.x * 0.5 or absf(l.z) > bd.size.z * 0.5 or BuildingMaterials.house(bd.variant / 2) == "church":
			return
		r = clampf(0.25 + amount / 400.0, 0.4, 1.1)
		at = Vector2(clampf(l.x, -bd.size.x * 0.5 + r, bd.size.x * 0.5 - r), clampf(l.z, -bd.size.z * 0.5 + r, bd.size.z * 0.5 - r))
	else:
		if absf(l.z) > 1.3 or absf(l.x) > bd.size.x * 0.5 + 0.3:
			return  # (it burst off its end, or against the wall at right angles to it)
		r = clampf(0.12 + amount / 450.0, 0.22, 0.7)
		var half := bd.size.x * 0.5 - r - 0.1
		if half <= 0.0:
			return
		at = Vector2(clampf(l.x, -half, half), clampf(l.y, r + 0.3, 3.0 - r - 0.15))
		# (a round through the window or the door leaves no hole: it went in)
		for g: Rect2 in bd._openings():
			if g.grow(r * 0.5).has_point(at):
				return
	# torn wider where it's holed already
	var near := -1
	for i in bd.holes.size():
		var h := bd.holes[i]
		if Vector2(h.x, h.y).distance_to(at) < (h.z + r) * 0.8:
			near = i
			break
	if near < 0 and bd.holes.size() >= Structure.MAX_HOLES:
		return
	if near >= 0:
		var h := bd.holes[near]
		bd.holes[near] = Vector3(h.x, h.y, minf(h.z + r * 0.5, 1.4 if bd.skind == StructureKind.ROOF else 0.95))
	else:
		bd.holes.append(Vector3(at.x, at.y, r))
	bd.net_dirty = true
	bd.world.push_props(bd, {"holes": bd.holes})
	bd.world.stat("wall_holed")
	if bd.world.has_view and bd.model:
		bd._draw_holes()


static func smash(bd: Structure, _by: Variant) -> void:
	if bd.indestructible or not bd.smashable or bd.gone:
		return
	bd.world.fx_event([Fx.DEBRIS, bd.position + Vector3(0, 0.8, 0), bd._main_color(), 8])
	bd.world.fx_event([Fx.SOUND, "thud", bd.position])
	if bd.skind == StructureKind.HOUSE_WALL:
		bd.house_dark()
		bring_down_floors(bd, true)
		leave_heap(bd, 1.2)
	if bd.skind == StructureKind.TREE:
		bd.world.fx_event([Fx.TREE_FALL, bd.position, Defs.yaw_of(Defs.flat(bd.position - _by.position)), bd.eid, bd.variant])
	bd.world.despawn(bd)


## (server) Hit once too often: what's left of the hull is blown apart and
## scattered, and nothing stands there now.
static func obliterate(bd: Structure) -> void:
	var half := Vector3(bd.size.x, maxf(bd.size.y, 1.2), bd.size.z) * 0.5
	bd.world.fx_event([Fx.DEBRIS, bd.position + Vector3(0, half.y, 0), Color(0.14, 0.13, 0.12), 30])
	bd.world.fx_event([Fx.COLLAPSE, bd.position + Vector3(0, half.y * 0.6, 0), half, bd.yaw, Color(0.3, 0.28, 0.25)])
	bd.world.stat("wreck_obliterated")
	bd.world.despawn(bd)


static func batter_hit(bd: Structure) -> void:
	var stage := 2 if bd.hp < bd.max_hp * 0.35 else (1 if bd.hp < bd.max_hp * 0.7 else 0)
	if stage <= bd.batter:
		return
	var d := {"batter": stage, "batter_t": bd.world.time}
	bd.apply_props(d)
	bd.world.push_props(bd, d)
	bd.world.fx_event([Fx.DEBRIS, bd.position + Vector3(0, maxf(bd.size.y, 1.2) * 0.6, 0), Color(0.13, 0.12, 0.11), 12 if stage == 1 else 18])
	bd.world.stat("wreck_battered")


## The clients fly the model from where it was to where it is now.
static func start_toss(bd: Structure) -> void:
	if bd.toss == null or bd.model == null or bd.world.phys == null:
		return
	var tz: Array = bd.toss
	var from_xf := Transform3D(Basis(Vector3.UP, float(tz[1])), tz[0])
	var mass: float = (float(Defs.VEHICLES[bd.vk].get("mass", [2500.0, 16000.0, 42000.0][int(Defs.VEHICLES[bd.vk].get("weight", 1))])) if Defs.VEHICLES.has(bd.vk) else 2500.0) if bd.skind != StructureKind.CRATES else 300.0
	bd.world.phys.toss(bd, bd.model, from_xf, tz[2], tz[3], Vector3(bd.size.x, maxf(bd.size.y, 0.8), bd.size.z), mass)


## A big blast close by throws a car or a stack of crates across the ground:
## it lands somewhere else, maybe on its side or its roof, and the cover it gave
## goes with it.
static func toss_from(bd: Structure, bp: Vector3, bsize: float) -> void:
	if bd.gone or not bd.srv or not bd.skind in [StructureKind.CAR, StructureKind.CRATES]:
		return
	var rng := bd.world.rng
	var away := Defs.flat(bd.position - bp)
	var dist := away.length()
	away = away.normalized() if dist > 0.1 else Defs.dir_of(rng.randf() * TAU)
	var pw := clampf(bsize * (1.0 - dist / (4.0 + bsize * 3.0)) / 2.6, 0.0, 1.0)
	if pw < 0.15:
		return
	var light := bd.skind == StructureKind.CRATES
	var up := lerpf(3.0, 9.0 if light else 7.0, pw)
	var out := lerpf(2.0, 7.0 if light else 5.0, pw)
	var t_air := 2.0 * up / 19.6
	var dest := bd.position + away * out * t_air
	if not Defs.in_map(dest, 4.0) or not bd.world.nav.walkable(dest):
		return
	var old_p := bd.position
	var old_y := bd.yaw
	var pitch := rng.randf_range(-0.08, 0.08)
	var roll := rng.randf_range(-0.08, 0.08)
	var r := rng.randf()
	if r < 0.35 * pw:
		roll = PI
	elif r < 0.7 * pw:
		roll = PI * 0.5 * (1.0 if rng.randf() < 0.5 else -1.0)
	var dyaw := rng.randf_range(-1.3, 1.3) * pw
	bd.world.nav.remove_structure(bd)
	bd.world.terrain.structure_changed(bd, false)
	bd.world._shash_remove(bd)
	bd.position = Vector3(dest.x, 0.0, dest.z)
	bd.yaw = old_y + dyaw
	bd.rotation.y = bd.yaw
	bd.tilt = Vector2(pitch, roll)
	bd.world._shash_add(bd)
	bd.world.nav.add_structure(bd)
	bd.world.terrain.structure_changed(bd, true)
	bd._compute_cover_pts()
	var axis := away.cross(Vector3.UP).normalized()
	var spin := -axis * (absf(roll) + 1.0) / maxf(t_air, 0.35) + Vector3.UP * dyaw / maxf(t_air, 0.35)
	bd.toss = [old_p, old_y, away * out + Vector3.UP * up, spin]
	bd.world.push_props(bd, {"pos": bd.position, "yaw": bd.yaw, "tilt": bd.tilt, "toss": bd.toss})
	if bd.world.has_view:
		bd._apply_tilt()
		start_toss(bd)
	bd.world.get_tree().create_timer(3.0).timeout.connect(bd.finish_toss)


static func finish_toss(bd: Structure) -> void:
	# A bound callback disconnects if its wreck or the preview is freed early.
	if not bd.gone:
		bd.toss = null
		bd.world.push_props(bd, {"toss": null})


## (server) The heap a fallen wall leaves, `deep` across: where it stood. A
## nuclear burst (Structure.swept_from) carries the masonry off with it: some
## lengths leave nothing, the rest lie strewn downwind, large and small and
## every way round. Each where its wall had stood, every house was the same
## neat ring of heaps.
static func leave_heap(bd: Structure, deep: float) -> void:
	var at := bd.position
	var yaw := bd.yaw
	var size := Vector3(bd.size.x * 0.8, bd._rubble_of(), deep)
	if bd.swept_from.is_finite():
		var rng := bd.world.rng
		if rng.randf() < 0.3:
			return
		var away := Defs.flat(at - bd.swept_from).normalized()
		at += away * rng.randf_range(0.0, 4.5) + Defs.dir_of(rng.randf() * TAU) * rng.randf_range(0.0, 1.6)
		if not Defs.in_map(at, 4.0):
			at = bd.position
		yaw = rng.randf() * TAU
		size.x *= rng.randf_range(0.45, 1.25)
		size.z = deep * rng.randf_range(0.7, 1.9)
	bd.world.call_deferred("spawn", "structure", {"skind": "rubble", "pos": at, "yaw": yaw, "size": size})


## Destroyed. quiet: it burnt away (the fire's own collapse is the effect, no
## blast debris or rubble).
static func destroyed(bd: Structure, quiet := false) -> void:
	if bd.world.battle and bd.team >= 0 and bd.is_player_building():
		bd.world.battle.building_destroyed(bd)
	match bd.skind:
		StructureKind.FOB:
			bd.wrecked = true
			bd.net_dirty = true
			bd.world.send_msg(bd.team, "alert", "FOB %s has been wrecked! Repair it with engineers." % bd.sname, bd.position)
			bd.world.rules.on_fob_changed(bd.team)
			return
		StructureKind.TUNNEL:
			for s: Variant in bd.inside:
				if is_instance_valid(s) and not s.gone:
					s.unhide(bd.position + Vector3(bd.world.rng.randf_range(-2, 2), 0, bd.world.rng.randf_range(-2, 2)))
			bd.inside.clear()
		StructureKind.MG_NEST, StructureKind.WATCHTOWER:
			if bd.gunner and not bd.gunner.gone:
				bd.gunner.release_mount()
		StructureKind.CHURCH, StructureKind.CLOCKTOWER, StructureKind.WATER_TOWER, StructureKind.RADAR:
			Vantage.fall_all(bd)
		StructureKind.AMMO_CACHE:
			bd._cook_off()
		StructureKind.BRIDGE:
			StructureBridges.bridge_down(bd)
			return
		StructureKind.WRECK:
			obliterate(bd)
			return
	if bd.skind == StructureKind.TREE:
		# blown over, away from the blast
		var away := Defs.flat(bd.position - bd.hit_from) if bd.hit_from != Vector3.INF else Vector3.ZERO
		var fy := Defs.yaw_of(away) if away.length() > 0.2 else bd.world.rng.randf() * TAU
		bd.world.fx_event([Fx.DEBRIS, bd.position + Vector3(0, 1.0, 0), bd._main_color(), 8])
		bd.world.fx_event([Fx.TREE_FALL, bd.position, fy, bd.eid, bd.variant])
		bd.world.despawn(bd)
		return
	if bd.skind in [StructureKind.HOUSE_WALL, StructureKind.ROOF]:
		bd.house_dark()  # a wall down or the roof gone: the rest of the house goes dark
	if not quiet:
		bd.world.fx_event([Fx.DEBRIS, bd.position + Vector3(0, 1.0, 0), bd._main_color(), 14])
	# (a house's walls are built in lengths of under 3 m, each one a wall that
	# comes down in its own heap; anything else that small isn't worth one)
	if not quiet and (bd.size.x > 3.0 or (bd.skind == StructureKind.HOUSE_WALL and bd.size.x > 1.5)) and bd.skind in [StructureKind.HOUSE_WALL, StructureKind.TALL_WALL, StructureKind.BARRACKS, StructureKind.FACTORY, StructureKind.RESEARCH, StructureKind.CONCRETE_WALL, StructureKind.MEDIC_TENT, StructureKind.CHURCH, StructureKind.BLOCK_HOUSE]:
		if bd.skind != StructureKind.MEDIC_TENT:
			# (masonry doesn't go up in a flash when it falls: it comes down in
			# a cloud of its own dust)
			# (a house wall's size.y names its colours: it's a storey high)
			collapse_dust(bd, Vector3(bd.size.x, 3.0 if bd.skind == StructureKind.HOUSE_WALL else bd._vis_height(), bd.size.z) * 0.5)
		leave_heap(bd, 1.6 if bd.size.z < 2.0 else bd.size.z * 0.6)
	if bd.team >= 0 and bd.is_player_building():
		bd.world.send_msg(bd.team, "alert", "%s destroyed at %s." % [bd.display_name(), Defs.grid_ref(bd.position)], bd.position)
	if bd.skind == StructureKind.HOUSE_WALL:
		bring_down_floors(bd)
	bd.world.despawn(bd)


## A house wall knocked out brings down the storey drawn over it, and the
## roof that carries it, rather than leave them standing on air.
static func bring_down_floors(bd: Structure, rammed := false) -> void:
	for st: Structure in bd.world.structures_near(bd.position, 16.0):
		if st.gone or st.skind != StructureKind.ROOF:
			continue
		var half := Vector2(st.size.x * 0.5 + 0.3, st.size.z * 0.5 + 0.3)
		if not Defs.point_in_obb(Vector2(bd.position.x, bd.position.z), Vector2(st.position.x, st.position.z), half, st.yaw):
			continue
		if rammed or st.size.y > BuildingStoreys.GROUND + 0.5 or st._walls_gone(half):
			st.call_deferred("_fall_in", rammed)


static func walls_gone(bd: Structure, half: Vector2) -> bool:
	if bd.walls_had == 0:
		for w: Structure in bd.world.structures_near(bd.position, maxf(bd.size.x, bd.size.z)):
			if w.skind == StructureKind.HOUSE_WALL and not w.gone and Defs.point_in_obb(Vector2(w.position.x, w.position.z), Vector2(bd.position.x, bd.position.z), half, bd.yaw):
				bd.walls_had += 1
	bd.walls_lost += 1
	return bd.walls_lost >= maxi(3, ceili(bd.walls_had * 0.34))


## A roof (and the storey under it) falling in: the debris, and it's gone.
static func fall_in(bd: Structure, rammed := false) -> void:
	if bd.gone:
		return
	bd.world.stat("storey_fell")
	bd.world.fx_event([Fx.DEBRIS, bd.position + Vector3(0, bd.size.y * 0.5, 0), bd._main_color(), 18])
	if rammed:
		bd.world.fx_event([Fx.SOUND, "thud", bd.position])
	# the floors and the roof crash down inside the walls, and the dust of it
	# all boils up out of the shell
	collapse_dust(bd, Vector3(bd.size.x * 0.5, bd.size.y * 0.5, bd.size.z * 0.5))
	bd.world.despawn(bd)


## The dust of it coming down (Fx.COLLAPSE), from the middle of the box
## `half` (half extents) it filled.
static func collapse_dust(bd: Structure, half: Vector3) -> void:
	bd.world.stat("collapse_dust")
	bd.world.fx_event([Fx.COLLAPSE, bd.position + Vector3(0, half.y, 0), half, bd.yaw, bd._main_color()])
