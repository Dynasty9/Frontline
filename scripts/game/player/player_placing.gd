class_name PlayerPlacing
extends RefCounted
## Laying out what the player builds: a line of defences dragged across
## the ground (sandbags, wire, trenches), a building's ghost on the
## placement grid, a field bridge or stone ford snapped across the water,
## and confirming them as orders. PlayerInput keeps start_place and
## _confirm_place as one-line calls.


static func clear_line(pi: PlayerInput) -> void:
	pi.line_items.clear()
	for g: Variant in pi._line_ghosts:
		g.visible = false


## Click-and-drag a line of walls / trenches / wire / tank traps.
static func update_line(pi: PlayerInput, gp: Vector3) -> void:
	var def: Dictionary = Defs.BUILDINGS[pi.place_kind]
	pi.line_items.clear()
	var lay := line_layout(pi.place_kind, pi.place_a, gp, not Input.is_key_pressed(KEY_ALT))
	if lay.is_empty():
		for g: Variant in pi._line_ghosts:
			g.visible = false
		pi.ghost.visible = true
		return
	pi.ghost.visible = false
	var n := lay.size()
	var cost := int(def.cost)
	var info: Dictionary = pi.world.team_info[pi.world.local_team] if pi.world.local_team >= 0 else {}
	var budget := int(info.get("supply", 0))
	var h: float = {"concrete_wall": 2.6, "hesco": 1.37, "barricade": 1.2}.get(pi.place_kind, 1.0)
	while pi._line_ghosts.size() < n:
		var g := MeshInstance3D.new()
		g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		pi.world.add_child(g)
		pi._line_ghosts.append(g)
	for i in pi._line_ghosts.size():
		var g: MeshInstance3D = pi._line_ghosts[i]
		if i >= n:
			g.visible = false
			continue
		var p: Vector3 = lay[i][0]
		var y: float = lay[i][1]
		var ln: float = lay[i][2]
		var ok := pi.world.placement_error(pi.world.local_team, pi.place_kind, p, y) == "" and budget >= cost
		if ok:
			budget -= cost
		pi.line_items.append([p, y, ok, ln])
		g.visible = true
		g.mesh = Res.box(Vector3(ln + (1.2 if pi.place_kind == "trench" else 0.0), h, def.size.y if pi.place_kind != "trench" else 1.44))
		g.position = p + Vector3(0, h * 0.5, 0)
		g.rotation.y = y
		g.material_override = Res.mat(Color(0.3, 1.0, 0.4, 0.35) if ok else Color(1.0, 0.3, 0.25, 0.35), 0.5, 0.0, true)
	var good := 0
	for it: Variant in pi.line_items:
		if it[2]:
			good += 1
	pi.ghost_err = "" if good > 0 else "Can't build any of these here."


## The pieces of a line of `kind` dragged from `a` (already on the build
## grid) to `b`: [[middle, yaw, length], ...]. Lines run along the build grid,
## 45 degree headings from a whole-metre start, at most 24 pieces; a trench
## zigzags (TrenchNet.layout) unless `zig` is off. [] if the drag is too short
## for one. (God mode lays its lines out the same way.)
static func line_layout(kind: String, a: Vector3, b: Vector3, zig := true) -> Array:
	var def: Dictionary = Defs.BUILDINGS[kind]
	var seg: float = def.size.x + (1.2 if kind == "tank_trap" else 0.0)
	var to := Defs.flat(b - a)
	if to.length() < seg * 0.6:
		return []
	if kind == "trench":
		return TrenchNet.layout(a, b, zig, def.size.x, 24)
	var dir := TrenchNet.snap_dir(to)
	var yaw := atan2(-dir.z, dir.x)
	var out := []
	for i in clampi(int(round(to.dot(dir) / seg)), 1, 24):
		out.append([a + dir * seg * (i + 0.5), yaw, float(def.size.x)])
	return out


static func confirm_line(pi: PlayerInput, keep: bool) -> void:
	var items := []
	for it: Variant in pi.line_items:
		if it[2]:
			items.append([it[0], it[1], it[3]] if pi.place_kind == "trench" else [it[0], it[1]])
	if items.is_empty():
		if pi.world.hud:
			pi.world.hud.flash(pi.ghost_err if pi.ghost_err != "" else "Can't build there.")
		return
	pi.world.send_cmd({"t": "build_many", "kind": pi.place_kind, "items": items, "squads": pi.sel_squads})
	Sfx.ui("click")
	if not keep:
		pi.cancel_modes()


static func start_place(pi: PlayerInput, kind: String) -> void:
	if not pi.can_command():
		return
	pi.cancel_modes()
	pi.place_kind = kind
	pi.bridge_cell = Vector2i(1 << 30, 0)
	var def: Dictionary = Defs.BUILDINGS[kind]
	var s: Vector2 = def.size
	var h := 3.0
	if kind in ["sandbags", "trench", "wire", "mines", "tank_trap", "tunnel"]:
		h = 1.0
	elif kind in ["hesco", "barricade", "ammo_cache"]:
		h = 1.3
	pi.ghost = MeshInstance3D.new()
	pi.ghost.mesh = Res.box(Vector3(s.x, h, s.y))
	pi.ghost.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	pi.world.add_child(pi.ghost)
	var arrow := MeshInstance3D.new()
	arrow.mesh = Res.box(Vector3(0.3, 0.1, 1.5))
	arrow.material_override = Res.mat(Color(1, 1, 1, 0.7), 0.5, 0.0, true)
	arrow.position = Vector3(0, -h * 0.5 + 0.1, -s.y * 0.5 - 1.0)
	pi.ghost.add_child(arrow)
	prepare_grid(pi)
	pi.build_grid.show()


## Instance the placement shader during loading so the first click only
## has to reveal it. Reuse the same grid for subsequent orders.
static func prepare_grid(pi: PlayerInput) -> void:
	if pi.build_grid:
		return
	pi.build_grid = MeshInstance3D.new()
	pi.build_grid.hide()
	pi.build_grid.mesh = Res.plane(34.0)
	if PlayerInput.grid_material == null:
		PlayerInput.grid_material = ShaderMaterial.new()
		PlayerInput.grid_material.shader = Shader.new()
		PlayerInput.grid_material.shader.code = PlayerInput.GRID_SHADER
	pi.build_grid.material_override = PlayerInput.grid_material
	pi.build_grid.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	pi.world.add_child(pi.build_grid)


## (placing a field bridge) The bridge laid across the water under the cursor
## the shortest way, square across the stream: the ghost stretched from bank
## to bank, and where its middle is (what's sent). Worked out again only when
## the cursor moves a metre.
static func bridge_ghost(pi: PlayerInput, gp: Vector3) -> Vector3:
	var cell := Vector2i(roundi(gp.x), roundi(gp.z))
	if cell != pi.bridge_cell:
		pi.bridge_cell = cell
		var y := BuildSites.field_bridge_yaw(pi.world, gp)
		if y != INF:
			pi.place_yaw = y
		pi.bridge_span = BuildSites.field_bridge_span(pi.world, gp, pi.place_yaw)
	if pi.bridge_span.is_empty():
		pi.ghost.scale = Vector3.ONE
		return gp
	pi.ghost.scale = Vector3(1.0, 1.0, float(pi.bridge_span[1]) / (Defs.BUILDINGS.field_bridge.size as Vector2).y)
	return pi.bridge_span[0]


## (placing a stone ford) Snapped to the ford nearest the cursor, square
## across the stream and stretched from bank to bank.
static func ford_ghost(pi: PlayerInput, gp: Vector3) -> Vector3:
	var sf := BuildSites.stone_ford_at(pi.world, gp)
	if sf.is_empty():
		pi.ghost.scale = Vector3.ONE
		return gp
	pi.place_yaw = sf[1]
	pi.ghost.scale = Vector3(1.0, 1.0, float(sf[2]) / (Defs.BUILDINGS.stone_ford.size as Vector2).y)
	return sf[0]


static func confirm_place(pi: PlayerInput, keep: bool) -> void:
	if pi.ghost_err != "":
		if pi.world.hud:
			pi.world.hud.flash(pi.ghost_err)
		return
	var gp: Vector3 = pi.ghost.position
	gp.y = 0.0
	pi.world.send_cmd({"t": "build", "kind": pi.place_kind, "pos": gp, "yaw": pi.place_yaw, "squads": pi.sel_squads})
	Sfx.ui("click")
	if not (keep or pi.place_kind in PlayerInput.LINE_KINDS and Input.is_key_pressed(KEY_SHIFT)):
		pi.cancel_modes()
