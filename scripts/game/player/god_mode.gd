class_name GodMode
extends Node
## God mode (the console's god command): an editor laid over a battle. Pick a side and a soldier, a squad or a vehicle, click the
## ground to put it there, turn it first if you like, and click a unit to take
## it off the field. The battle can be held still while you set the scene.
##
## Nothing here touches the simulation itself. The editor (this node, on the
## player's own machine) only sends orders, and the host carries them out
## (GodOrders, on the host): so a solo battle's private simulation, a replay of
## it and the determinism of everything after stay sound, as with any order.
## (Open to every player for now: who may use them is to be narrowed later.)
##
## While it's on the player sees through nobody's fog of war (World.god_peers):
## a squad put down behind enemy lines would vanish otherwise.

signal changed  # the side, the kind, the pick or the heading changed (the panel follows)

const CATS := ["soldier", "squad", "vehicle", "building"]
const CAT_NAMES := ["Soldier", "Squad", "Vehicle", "Building"]
const TURN_STEP := PI / 8.0  # a press of the turn key, or a notch of the wheel: 22.5 degrees
## Soldiers who never take the field on their own: the stretcher bearers belong
## to a medic tent, and a commander is a player's own body (see Pilot).
const SKIP_UNITS := ["bearer", "commander", "r_commander"]
## Vehicles that run themselves along the supply chain, and those that only
## come with a structure: not units to set down.
const SKIP_BASES := ["supply"]
## The most pieces one line of walls, wire or trench lays (as a drag in the
## build menu lays: PlayerInput.line_layout).
const LINE_MOST := 24
## How far a click may land from the map's edge.
const EDGE := 8.0
## How many entities a single remove order may take (a click takes one).
const REMOVE_MOST := 64

var world: World
var active := false
var team := 0  # the side whose units are listed
var cat := "squad"
var key := ""  # what a click puts down ("" picks nothing: a click removes)
var yaw := 0.0  # the heading it's put down facing
var panel: GodPanel = null
var _ghost: Node3D = null
var _ghost_mat: StandardMaterial3D = null
## The pick itself, see-through in the side's colour, built when it's picked.
var _model: Node3D = null
var _model_mat: StandardMaterial3D = null
var _model_of := ""  # the pick the model is of (cat/key/side)
var _view_was := -1
## Why the building picked can't go where the cursor is ("" where it can).
var blocked := ""
## A line of walls, wire or trench being dragged out: where it starts (INF:
## none), its pieces as PlayerPlacing.line_layout gives them with whether each
## can go there ([middle, yaw, length, ok]), their see-through models, and
## how many there are and fit, for the card ("" while there's no line).
var _line_from := Vector3.INF
var _line: Array = []
var _line_ghosts: Array[Node3D] = []
var line_note := ""
var _bad_mat: StandardMaterial3D = null
# (--god test shots: where the cursor stands, since a window on a desktop of its
# own has no cursor to warp; INF reads the real one)
var test_mouse := Vector2.INF


# --- what can be put down ------------------------------------------------------------------

## The keys of one side's soldiers, squads or vehicles, in the order the
## tables list them.
static func catalog(side: int, kind: String) -> Array:
	var out := []
	match kind:
		"soldier":
			for k: Variant in Defs.UNITS:
				if int(Defs.UNITS[k].get("team", -1)) == side and not k in SKIP_UNITS:
					out.append(k)
		"squad":
			for k: Variant in Defs.SQUADS:
				if int(Defs.SQUADS[k].get("team", -1)) == side:
					out.append(k)
		"vehicle":
			for k: Variant in Defs.VEHICLES:
				var vd: Dictionary = Defs.VEHICLES[k]
				if int(vd.get("team", -1)) == side and not vd.get("auto", false) and not String(vd.get("base", "")) in SKIP_BASES:
					out.append(k)
		"building":
			# in the build menu's order (bases first, then defences)
			if side >= 0 and side < Defs.BUILD_MENU.size():
				for k: Variant in Defs.BUILD_MENU[side]:
					if Defs.BUILDINGS.has(k):
						out.append(k)
	return out


## Where a key sits in the panel's list: a vehicle's production page (light,
## armour, air...), a building's base or defence; "" for soldiers and squads.
static func group_of(kind: String, k: String) -> String:
	match kind:
		"vehicle":
			var vd: Dictionary = Defs.VEHICLES[k]
			if vd.has("cat"):
				return String(vd.cat)
			# (the first vehicles, in Defs, predate the production pages)
			match String(vd.get("base", "")):
				"tank", "afv":
					return "armour"
				"attack_heli", "lift_heli", "uav":
					return "air"
				"boat":
					return "naval"
				"spaa", "arty":
					return "support"
			return "light"
		"building":
			return "base" if Defs.BUILDINGS[k].has("produces") or k in ["fob", "medic_tent", "research", "tunnel"] else "defence"
	return ""


static func def_of(kind: String, k: String) -> Dictionary:
	var table: Dictionary = {"soldier": Defs.UNITS, "squad": Defs.SQUADS, "vehicle": Defs.VEHICLES, "building": Defs.BUILDINGS}.get(kind, {})
	return table.get(k, {})


static func label_of(kind: String, k: String) -> String:
	match kind:
		"soldier":
			return String(Defs.UNITS[k].name)
		"squad":
			return String(Defs.SQUADS[k].name)
		"vehicle":
			return String(Defs.VEHICLES[k].name)
		"building":
			return String(Defs.BUILDINGS[k].name)
	return k


## The side a unit belongs to (-1 if none). A building is either side's: the
## side asked for, if it may build it.
static func side_of(kind: String, k: String, asked := -1) -> int:
	if kind == "building":
		return asked if Defs.BUILDINGS.has(k) and asked in Defs.BUILDINGS[k].teams else -1
	var d := def_of(kind, k)
	return int(d.get("team", -1)) if not d.is_empty() else -1


# --- the editor (the player's own machine) -----------------------------------------------------

func _ready() -> void:
	set_process(false)


## Whether god mode can open here: a battle drawn and not over, and not a replay.
func can_use() -> String:
	if world.settings.get("replay", false):
		return "A replay can't be edited."
	if world.cam == null or world.client_loading():
		return "The battle isn't drawn yet."
	if world.winner >= 0:
		return "The battle is over."
	return ""


## Opens the editor. "" if it opened, else why it couldn't.
func enter() -> String:
	if active:
		return ""
	var why := can_use()
	if why != "":
		return why
	active = true
	if world.input:
		world.input.cancel_modes()
		world.input.clear_selection()
	if world.local_team >= 0:
		team = world.local_team
	_view_was = world.view_team
	world.view_team = -1
	world.send_cmd({"t": "god", "on": true})
	panel = GodPanel.new()
	panel.god = self
	add_child(panel)
	_make_ghost()
	set_process(true)
	changed.emit()
	return ""


func exit() -> void:
	if not active:
		return
	active = false
	world.view_team = _view_was
	world.send_cmd({"t": "god", "on": false})
	if panel:
		panel.queue_free()
		panel = null
	_end_line(false)
	for g in _line_ghosts:
		g.queue_free()
	_line_ghosts.clear()
	if _ghost:
		_ghost.queue_free()
		_ghost = null
		_model = null
		_model_of = ""
	set_process(false)


## The player's own view changed while god mode, which sees everything, is open
## (World.set_fog_off): what it goes back to as it closes.
func view_after(view: int) -> void:
	_view_was = view


func toggle() -> String:
	if active:
		exit()
		return ""
	return enter()


func set_team(t: int) -> void:
	team = clampi(t, 0, 1)
	key = ""
	_refit_ghost()
	changed.emit()


func set_cat(c: String) -> void:
	if c in CATS:
		cat = c
		key = ""
		_refit_ghost()
		changed.emit()


func pick(k: String) -> void:
	key = k if k != key else ""
	blocked = ""
	_refit_ghost()
	changed.emit()


func turn(by: float) -> void:
	yaw = wrapf(yaw + by, -PI, PI)
	changed.emit()


func held() -> bool:
	return world.director != null and world.director.speed_i == 0


func toggle_pause() -> void:
	if world.director:
		world.director.toggle_pause()
	changed.emit()


## Puts the pick down where the cursor points.
func place_at(screen: Vector2) -> void:
	if key == "":
		return
	var gp := world.cam.ground_point(screen)
	world.send_cmd({"t": "god_place", "what": cat, "key": key, "pos": gp, "yaw": yaw, "side": team})


## The side shown gets all of its research, or supply for its FOBs (the
## panel's buttons: the console's research all and supply, for either side).
func research_all() -> void:
	world.send_cmd({"t": "god_research", "key": "all", "side": team})


## The battle's weather, for everyone (see weather).
func set_weather(m: String) -> void:
	world.send_cmd({"t": "god_weather", "mood": m})


func supply_side(amount := GodOrders.SUPPLY_DEFAULT) -> void:
	world.send_cmd({"t": "god_supply", "amount": amount, "side": team})


## Takes the soldier or vehicle under the cursor off the field.
func remove_at(screen: Vector2) -> bool:
	var e: Entity = world.input.pick(screen) if world.input else null
	if not (e is Soldier or e is Vehicle):
		return false
	world.send_cmd({"t": "god_remove", "ids": [e.eid]})
	return true


func _unhandled_input(ev: InputEvent) -> void:
	if not active or Keys.console_open or (world.hud and world.hud.typing):
		return
	if ev is InputEventMouseButton:
		var mb := ev as InputEventMouseButton
		if not mb.pressed:
			if mb.button_index == MOUSE_BUTTON_LEFT and _line_from != Vector3.INF:
				_end_line(true, mb.position)
			if mb.button_index in [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT]:
				get_viewport().set_input_as_handled()
			return
		match mb.button_index:
			MOUSE_BUTTON_LEFT:
				if lays_lines():
					# walls, wire, trenches: held and dragged out into a line, as in the build menu
					begin_line(mb.position)
				elif key != "":
					place_at(mb.position)
				else:
					remove_at(mb.position)
				get_viewport().set_input_as_handled()
			MOUSE_BUTTON_RIGHT:
				# right click: drops a line being dragged, takes off what's under
				# the cursor, or drops the pick
				if _line_from != Vector3.INF:
					_end_line(false)
				elif not remove_at(mb.position) and key != "":
					pick(key)
				get_viewport().set_input_as_handled()
			MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN:
				# Shift + the wheel turns the pick (the wheel alone still zooms)
				if mb.shift_pressed and key != "":
					turn(TURN_STEP if mb.button_index == MOUSE_BUTTON_WHEEL_UP else -TURN_STEP)
					get_viewport().set_input_as_handled()
	elif ev is InputEventKey:
		var k := ev as InputEventKey
		if not k.pressed or k.echo:
			return
		if k.keycode == KEY_ESCAPE:
			# Esc drops a line being dragged, then the pick, then leaves god mode
			if _line_from != Vector3.INF:
				_end_line(false)
			elif key != "":
				pick(key)
			else:
				exit()
			get_viewport().set_input_as_handled()
			return
		match Keys.action_for(k, ["god_turn", "god_side", "god_remove"]):
			"god_turn":
				turn(-TURN_STEP if k.shift_pressed else TURN_STEP)
			"god_side":
				set_team(1 - team)
			"god_remove":
				remove_at(get_viewport().get_mouse_position())
			_:
				return
		get_viewport().set_input_as_handled()


# --- the ghost: what a click would put down, and which way it faces ------------------------------

func _make_ghost() -> void:
	_ghost = Node3D.new()
	_ghost.name = "GodGhost"
	_ghost_mat = StandardMaterial3D.new()
	_ghost_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_ghost_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_ghost_mat.no_depth_test = true
	_ghost_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	var ring := MeshInstance3D.new()
	ring.name = "Ring"
	var tm := TorusMesh.new()
	tm.rings = 32
	tm.ring_segments = 4
	ring.mesh = tm
	ring.material_override = _ghost_mat
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_ghost.add_child(ring)
	var foot := MeshInstance3D.new()
	foot.name = "Foot"
	foot.mesh = BoxMesh.new()
	foot.material_override = _ghost_mat
	foot.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_ghost.add_child(foot)
	var arrow := MeshInstance3D.new()
	arrow.name = "Arrow"
	var bm := BoxMesh.new()
	arrow.mesh = bm
	arrow.material_override = _ghost_mat
	arrow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_ghost.add_child(arrow)
	_model_mat = StandardMaterial3D.new()
	# (drawn depth first, so a model seen through is one shape, not its insides)
	_model_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_DEPTH_PRE_PASS
	_model_mat.cull_mode = BaseMaterial3D.CULL_BACK
	_model_mat.roughness = 1.0
	_model_mat.emission_enabled = true
	_bad_mat = _model_mat.duplicate()
	world.add_child(_ghost)
	_refit_ghost()


## Sizes the ghost to the pick: a man, a squad's spread, a vehicle's hull, or
## a building's footprint (a box on the ground, where the ring is a unit's).
func _refit_ghost() -> void:
	if _ghost == null:
		return
	var r := 0.8
	var foot := _ghost.get_node("Foot") as MeshInstance3D
	foot.visible = cat == "building" and Defs.BUILDINGS.has(key)
	(_ghost.get_node("Ring") as MeshInstance3D).visible = not foot.visible
	if foot.visible:
		var sz: Vector2 = Defs.BUILDINGS[key].size
		(foot.mesh as BoxMesh).size = Vector3(sz.x, 0.12, sz.y)
		r = sz.y * 0.5 + 1.0
	match cat:
		"squad":
			r = 3.0
		"vehicle":
			if Defs.VEHICLES.has(key):
				var sz: Vector3 = Defs.VEHICLES[key].get("size", Vector3(2.5, 2.0, 6.0))
				r = maxf(sz.x, sz.z) * 0.55
	var ring := _ghost.get_node("Ring") as MeshInstance3D
	var tm := ring.mesh as TorusMesh
	tm.inner_radius = r - 0.12
	tm.outer_radius = r + 0.12
	var arrow := _ghost.get_node("Arrow") as MeshInstance3D
	(arrow.mesh as BoxMesh).size = Vector3(0.25, 0.08, r)
	arrow.position = Vector3(0, 0, -r * 0.5)
	_refit_model()
	_tint_ghost(true)


## Builds the see-through model of the pick (anew only when the pick or the
## side changes).
func _refit_model() -> void:
	var of := "%s/%s/%d" % [cat, key, team]
	if of == _model_of:
		return
	_model_of = of
	_end_line(false)
	for g in _line_ghosts:
		g.queue_free()
	_line_ghosts.clear()
	if _model:
		_model.queue_free()
		_model = null
	if key == "":
		return
	_model = preview_model(cat, key, team)
	if _model == null:
		return
	_model.name = "Model"
	_model.position = Vector3.DOWN * 0.15  # (the ghost floats its marks a little off the ground)
	_seethrough(_model)
	_ghost.add_child(_model)


## The model a click would put down, as it will stand: a man, a squad in the
## rows it's put down in (_men), a vehicle or a finished building. Facing -Z,
## its feet at the origin.
static func preview_model(kind: String, k: String, side: int) -> Node3D:
	match kind:
		"soldier":
			return _man(k, side, 7) if Defs.UNITS.has(k) else null
		"squad":
			if not Defs.SQUADS.has(k):
				return null
			var g := Node3D.new()
			var members: Array = Defs.SQUADS[k].members
			for i in members.size():
				var m := _man(String(members[i]), side, 11 + i * 7)
				m.position = Vector3(float(i % 3 - 1) * 1.4, 0.0, float(i / 3) * 1.4)
				g.add_child(m)
			return g
		"vehicle":
			return VehicleModels.build(k, side, 7).root if Defs.VEHICLES.has(k) else null
		"building":
			# (a trench is a cut in the ground, not a thing that stands: its footprint shows it)
			return Structure.preview_model(k, side) if Defs.BUILDINGS.has(k) and k != "trench" else null
	return null


static func _man(ut: String, side: int, sd: int) -> Node3D:
	var sm := SoldierModel.new()
	sm.build(ut, side, sd)
	for i in 6:
		sm.pose(0.5, 0, Soldier.Post.STAND, Soldier.Act.IDLE, 0.0, false, false)
	sm.rotation.y = 0.0
	return sm


## Every surface of the model in the ghost's one see-through material, no
## shadows, and nothing of it that lights, smokes or glows.
func _seethrough(n: Node, mat: Material = null) -> void:
	for c in n.get_children():
		if c is GeometryInstance3D:
			var gi := c as GeometryInstance3D
			gi.material_override = mat if mat != null else _model_mat
			gi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			if c is GPUParticles3D or c is CPUParticles3D:
				gi.visible = false
		elif c is Light3D or c is Decal:
			(c as Node3D).visible = false
		_seethrough(c, mat)
	var glow := n.get_node_or_null("Afterburner")
	if glow:
		(glow as Node3D).visible = false


## The side's colour where it can go; dark where a building can't (the Rebels'
## own colour is a red already), and the panel says why.
func _tint_ghost(ok: bool) -> void:
	var col: Color = Defs.TEAM_COLORS[team] if ok else Color(0.08, 0.08, 0.08)
	_ghost_mat.albedo_color = Color(col.r, col.g, col.b, (0.85 if cat != "building" else 0.45) if ok else 0.75)
	# the model: lit, so its shape reads, and lifted out of the shadows a little
	_model_mat.albedo_color = Color(col.r, col.g, col.b, 0.5 if ok else 0.65)
	_model_mat.emission = col * (0.35 if ok else 0.0)
	# (a piece of a line that can't go where it's dragged: dark, as the footprint)
	_bad_mat.albedo_color = Color(0.08, 0.08, 0.08, 0.65)
	_bad_mat.emission = Color.BLACK


var _was_held := false


func _process(_dt: float) -> void:
	# (the pause key, or the console's pause, holds it too: the panel follows)
	if held() != _was_held:
		_was_held = held()
		changed.emit()
	if _ghost == null:
		return
	var over_ui := get_viewport().gui_get_hovered_control() != null
	_ghost.visible = key != "" and not over_ui
	var mouse := test_mouse if test_mouse != Vector2.INF else get_viewport().get_mouse_position()
	if panel:
		panel.follow(mouse if _ghost.visible else Vector2.INF)
	if not _ghost.visible:
		return
	var gp := world.cam.ground_point(mouse)
	_ghost.position = gp + Vector3.UP * 0.15
	_ghost.rotation = Vector3(0, yaw, 0)
	if _line_from != Vector3.INF:
		_drag_line(gp)
		if not _line.is_empty():
			# (the one at the cursor stands in until the drag is long enough for a line)
			_ghost.visible = false
			return
	if cat == "building":
		# (what the host will say, worked out here from the same ground and buildings)
		var err := world.placement_error(team, key, gp, yaw, true)
		if err != blocked:
			blocked = err
			_tint_ghost(err == "")
			changed.emit()



# --- lines: walls, wire, sandbags and trenches dragged out ----------------------------------------

## Whether the pick is laid as a line (held and dragged), as the build menu lays it.
func lays_lines() -> bool:
	return cat == "building" and key in PlayerInput.LINE_KINDS


## Starts a line where `screen` points (the button held down).
func begin_line(screen: Vector2) -> void:
	_line_from = TrenchNet.snap_pos(world.cam.ground_point(screen))


## The line from where the drag began to `gp`: its pieces laid out as the
## build menu lays them, each tried against the ground and what stands there,
## and shown as the pick's see-through model (dark where it can't go).
func _drag_line(gp: Vector3) -> void:
	var lay := PlayerPlacing.line_layout(key, _line_from, gp, not Input.is_key_pressed(KEY_ALT))
	_line.clear()
	var fit := 0
	for it: Array in lay:
		var ok := world.placement_error(team, key, it[0], float(it[1]), true) == ""
		_line.append([it[0], it[1], it[2], ok])
		if ok:
			fit += 1
	while _line_ghosts.size() < _line.size():
		var g: Node3D
		if _model != null:
			g = _model.duplicate() as Node3D
		else:
			# a trench's piece: the strip of ground it cuts, as the build menu shows it
			var cut := MeshInstance3D.new()
			var bm := BoxMesh.new()
			bm.size = Vector3(1.0, 0.25, 1.44)
			cut.mesh = bm
			cut.material_override = _model_mat
			cut.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			g = cut
		g.set_meta("ok", true)
		world.add_child(g)
		_line_ghosts.append(g)
	for i in _line_ghosts.size():
		var g: Node3D = _line_ghosts[i]
		g.visible = i < _line.size()
		if not g.visible:
			continue
		var p: Vector3 = _line[i][0]
		g.position = Vector3(p.x, world.ground_y(p), p.z)
		g.rotation = Vector3(0, float(_line[i][1]), 0)
		# (a trench's pieces are cut to its zigzag, a little longer so they join)
		g.scale = Vector3(float(_line[i][2]) + 1.2, 1.0, 1.0) if g is MeshInstance3D else Vector3.ONE
		if bool(g.get_meta("ok")) != bool(_line[i][3]):
			g.set_meta("ok", _line[i][3])
			if g is MeshInstance3D:
				(g as MeshInstance3D).material_override = _model_mat if _line[i][3] else _bad_mat
			else:
				_seethrough(g, _model_mat if _line[i][3] else _bad_mat)
	var note := "" if _line.is_empty() else ("%d PIECES" % _line.size() + ("" if fit == _line.size() else ", %d FIT" % fit))
	var why := "" if _line.is_empty() or fit > 0 else "None of these can go here."
	if note != line_note or (_line.size() > 0 and why != blocked):
		line_note = note
		if not _line.is_empty():
			blocked = why
		changed.emit()


## Ends a line being dragged: lays the pieces that fit (`lay`), or, a drag too
## short for a line, puts one down at `at` as a click does.
func _end_line(lay: bool, at := Vector2.INF) -> void:
	if _line_from == Vector3.INF:
		return
	_line_from = Vector3.INF
	if lay:
		if _line.is_empty():
			if at != Vector2.INF:
				place_at(at)
		else:
			var items := []
			for it: Array in _line:
				if it[3]:
					items.append([it[0], it[1], it[2]])
			if not items.is_empty():
				world.send_cmd({"t": "god_line", "key": key, "items": items, "side": team})
	_line.clear()
	for g in _line_ghosts:
		g.visible = false
	if line_note != "":
		line_note = ""
		changed.emit()
