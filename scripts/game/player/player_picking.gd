class_name PlayerPicking
extends RefCounted
## Picking and selecting with the mouse: what's under the cursor (a man,
## a vehicle, a building by its drawn shape or its footprint), a click,
## a double click for all of a kind on screen, and a box drawn round
## units. PlayerInput keeps pick, _click_select and _box_select as
## one-line calls.


static func pick(pi: PlayerInput, screen: Vector2) -> Entity:
	var cam := pi.world.cam.cam
	var best: Entity = null
	var bd := 20.0
	for arr: Variant in [pi.world.soldiers, pi.world.vehicles]:
		for e: Variant in arr:
			if e.gone or not e.visible:
				continue
			# (the dead lie where they fell, often right by a building: clicking
			# there means the building)
			if e is Soldier and (e.life == Soldier.Life.HIDDEN or e.life == Soldier.Life.DEAD):
				continue
			var p: Vector3 = e.position + Vector3(0, 0.9 if e is Soldier else 1.2, 0)
			if cam.is_position_behind(p):
				continue
			var d := cam.unproject_position(p).distance_to(screen)
			if e is Vehicle:
				d *= 0.5
			if d < bd:
				bd = d
				best = e
	var st := pick_structure(pi, screen)
	if best and st:
		# a man (or a vehicle) wholly behind the building the cursor is on is
		# hidden by it: the click means the building. One in front of it, or
		# in its yard, is still the one taken. (Behind its body, the footprint
		# by its height: a mast or an aerial hides no one.)
		var o := cam.project_ray_origin(screen)
		var exit := ray_footprint(st, o, cam.project_ray_normal(screen)).y
		if exit == INF or o.distance_to(best.position) <= exit + 0.5:
			return best
		return st
	return best if best else st


## The building under the cursor: the one whose wall the cursor's ray meets
## first, or failing that the nearest whose box (footprint by height) the ray
## goes into. Testing only where the ray meets the ground
## missed the walls and roof of anything tall, since from a slanting camera
## that point lies behind the building. Works stand inside one another (an MG
## nest within the FOB's perimeter, sandbags at a tower's foot, a trench run
## through a gun pit), so of the boxes the ray reaches while still inside the
## nearest, the smallest is the one meant: the big one has the rest of its area.
static func pick_structure(pi: PlayerInput, screen: Vector2) -> Structure:
	var cam := pi.world.cam.cam
	var o := cam.project_ray_origin(screen)
	var d := cam.project_ray_normal(screen)
	var gp := pi.world.cam.ground_point(screen)
	var t_g := (gp - o).length()
	# the stretch of the ray from PICK_TOP above the ground down to it
	var t_top := maxf(0.0, t_g - PlayerInput.PICK_TOP / maxf(-d.y, 0.05))
	# first the walls themselves (the collision boxes cover is built from): the
	# one the cursor is on, whatever stands round or behind it
	if pi.ray_q == null:
		pi.ray_q = PhysicsRayQueryParameters3D.new()
		pi.ray_q.collision_mask = Defs.L_COVER
	pi.ray_q.from = o
	pi.ray_q.to = o + d * (t_g + 1.0)
	var at := Time.get_ticks_usec()
	var hit3: Dictionary = cam.get_world_3d().direct_space_state.intersect_ray(pi.ray_q)
	pi._slow_part("pick ray", at)
	if not hit3.is_empty() and hit3.collider is Node:
		var owner_st := (hit3.collider as Node).get_parent() as Structure
		if owner_st and pickable(owner_st):
			return owner_st
	# then the space a building takes up: a yard inside its fence, a net, a minefield
	var mid := o + d * ((t_top + t_g) * 0.5)
	# (+ PICK_SPILL: what's drawn of a building reaches past the radius its
	# footprint gives it, an aerial or a porch roof)
	var reach := Defs.flat(d * (t_g - t_top)).length() * 0.5 + 2.0 + PlayerInput.PICK_SPILL
	var hits: Array = []  # [structure, entry, exit]
	var near_exit := INF
	var near_t := INF
	for st: Structure in pi.world.structures_near(mid, reach):
		if not pickable(st):
			continue
		var span := ray_pick_box(st, o, d)
		if span.x == INF:
			continue
		hits.append([st, span.x, span.y])
		if span.x < near_t:
			near_t = span.x
			near_exit = span.y
	var best: Structure = null
	var best_a := INF
	for hit: Variant in hits:
		var st: Structure = hit[0]
		var a: float = st.foot.x * st.foot.y
		if float(hit[1]) <= near_exit and a < best_a:
			best_a = a
			best = st
	return best


## Where the cursor's ray (from `o` along `d`) enters and leaves the box a
## building is picked by (Structure.pick_box: all of it that's drawn), or
## INF, INF if it misses. Without a model (no view) the footprint by height.
static func ray_pick_box(st: Structure, o: Vector3, d: Vector3) -> Vector2:
	if st.model == null or not st.is_inside_tree():
		return ray_footprint(st, o, d)
	var box := st.pick_box()
	var inv := st.global_transform.affine_inverse()
	return ray_aabb(inv * o, inv.basis * d, box)


## The same for the building's body: its footprint, by the height it stands.
static func ray_footprint(st: Structure, o: Vector3, d: Vector3) -> Vector2:
	var h: float = PlayerInput.PICK_H.get(st.skind, st._vis_height())
	return ray_box(o - st.position, d, st.yaw, st.foot + Vector2(0.4, 0.4), h + 0.3)


## Where a ray enters and leaves an axis-aligned box (slab test), as distances
## along `d`; INF, INF if it misses or the box is all behind it.
static func ray_aabb(o: Vector3, d: Vector3, box: AABB) -> Vector2:
	var mn := box.position
	var mx := box.end
	var t0 := 0.0
	var t1 := INF
	for i in 3:
		if absf(d[i]) < 1e-6:
			if o[i] < mn[i] or o[i] > mx[i]:
				return Vector2(INF, INF)
			continue
		var a := (mn[i] - o[i]) / d[i]
		var b := (mx[i] - o[i]) / d[i]
		t0 = maxf(t0, minf(a, b))
		t1 = minf(t1, maxf(a, b))
		if t0 > t1:
			return Vector2(INF, INF)
	return Vector2(t0, t1)


## A building the cursor can pick: a side's own works, or a town (not the
## houses, walls and trees the map is made of).
static func pickable(st: Structure) -> bool:
	# (and a bridge that's down or half built: a job for engineers, whoever's)
	return st.visible and not st.gone and (st.team >= 0 or st.skind == StructureKind.TOWN or (st.skind == StructureKind.BRIDGE and st.needs_work()))


## Where a ray (from `rel`, relative to a building's base) enters and leaves
## its box, or INF, INF if it misses: half extents `half` on the ground turned
## by `yaw`, from a little below the ground (a trench) up to `h`.
static func ray_box(rel: Vector3, d: Vector3, yaw: float, half: Vector2, h: float) -> Vector2:
	var c := cos(yaw)
	var s := sin(yaw)
	# into the building's frame (the axes Defs.point_in_obb uses)
	var lo := Vector3(rel.x * c - rel.z * s, rel.y, rel.x * s + rel.z * c)
	var ld := Vector3(d.x * c - d.z * s, d.y, d.x * s + d.z * c)
	return ray_aabb(lo, ld, AABB(Vector3(-half.x, -1.0, -half.y), Vector3(half.x * 2.0, h + 1.0, half.y * 2.0)))


static func click_select(pi: PlayerInput, screen: Vector2, add: bool, dbl: bool) -> void:
	var e := pick(pi, screen)
	var es := e as Soldier
	if es and pi.is_mine(es) and Input.is_key_pressed(KEY_ALT) and es.life == Soldier.Life.ALIVE:
		pi.select_unit(es)
		return
	if not add:
		pi.clear_selection()
	if e == null:
		return
	pi.sel_unit = 0
	if es and pi.is_mine(es) and es.sid != 0:
		if dbl:
			var kind_sids := same_kind_on_screen(pi, es)
			for sid: Variant in kind_sids:
				if not sid in pi.sel_squads:
					pi.sel_squads.append(sid)
		elif es.sid in pi.sel_squads and add:
			pi.sel_squads.erase(es.sid)
		elif not es.sid in pi.sel_squads:
			pi.sel_squads.append(es.sid)
		pi.sel_structure = 0
		Sfx.ui("click")
	elif e is Vehicle and pi.is_mine(e):
		if not e.eid in pi.sel_vehicles:
			pi.sel_vehicles.append(e.eid)
		pi.sel_structure = 0
		Sfx.ui("click")
	elif e is Structure and (e.team == pi.world.local_team or pi.world.local_team < 0 or (e as Structure).skind == StructureKind.TOWN):
		pi.sel_squads.clear()
		pi.sel_vehicles.clear()
		pi.sel_structure = e.eid
		Sfx.ui("click")
	elif pi.world.hud:
		pi.world.hud.inspect(e)


static func same_kind_on_screen(pi: PlayerInput, ref: Soldier) -> Array:
	var out := []
	var vs := pi.get_viewport().get_visible_rect().size
	var kind := squad_kind_of(pi, ref.sid)
	for s in pi.world.soldiers:
		if not pi.is_mine(s) or s.sid == 0 or s.sid in out:
			continue
		if squad_kind_of(pi, s.sid) != kind:
			continue
		var sp := pi.world.cam.cam.unproject_position(s.position)
		if sp.x >= 0 and sp.y >= 0 and sp.x <= vs.x and sp.y <= vs.y:
			out.append(s.sid)
	return out


static func squad_kind_of(pi: PlayerInput, sid: int) -> String:
	var types := []
	for s in pi.world.soldiers:
		if s.sid == sid:
			types.append(s.utype)
	types.sort()
	return ",".join(types)


static func box_select(pi: PlayerInput, a: Vector2, b: Vector2, add: bool) -> void:
	var r := Rect2(a, Vector2.ZERO).expand(b)
	if not add:
		pi.clear_selection()
	var cam := pi.world.cam.cam
	for s in pi.world.soldiers:
		if not pi.is_mine(s) or s.sid == 0 or s.gone or s.life == Soldier.Life.HIDDEN or s.life == Soldier.Life.DEAD:
			continue
		if cam.is_position_behind(s.position):
			continue
		if r.has_point(cam.unproject_position(s.position + Vector3(0, 0.8, 0))) and not s.sid in pi.sel_squads:
			pi.sel_squads.append(s.sid)
	for v in pi.world.vehicles:
		if not pi.is_mine(v) or v.is_auto():
			continue
		if not cam.is_position_behind(v.position) and r.has_point(cam.unproject_position(v.position + Vector3(0, 1, 0))) and not v.eid in pi.sel_vehicles:
			pi.sel_vehicles.append(v.eid)
	if pi.has_units():
		pi.sel_structure = 0
		Sfx.ui("click")
