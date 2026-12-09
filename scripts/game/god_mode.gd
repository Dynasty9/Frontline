class_name GodMode
extends Node
## God mode (the console's god command): an editor laid over a battle. Pick a side and a soldier, a squad or a vehicle, click the
## ground to put it there, turn it first if you like, and click a unit to take
## it off the field. The battle can be held still while you set the scene.
##
## Nothing here touches the simulation itself. The editor (this node, on the
## player's own machine) only sends orders, and the host carries them out
## (execute, on the host): so a solo battle's private simulation, a replay of
## it and the determinism of everything after stay sound, as with any order.
## The host takes them from any player (allowed), never from an AI commander
## or in a replay; in multiplayer everyone is told when one is used (_announce).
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
## Buildings god mode can't put down whole: a trench is dug as a connected
## line (TrenchNet), not set down as one piece.
const SKIP_BUILDINGS := ["trench"]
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
var _view_was := -1
## Why the building picked can't go where the cursor is ("" where it can).
var blocked := ""


# --- what can be put down ------------------------------------------------------------------

## The keys of one side's soldiers, squads or vehicles, in the order the
## tables list them.
static func catalog(side: int, kind: String) -> Array:
	var out := []
	match kind:
		"soldier":
			for k in Defs.UNITS:
				if int(Defs.UNITS[k].get("team", -1)) == side and not k in SKIP_UNITS:
					out.append(k)
		"squad":
			for k in Defs.SQUADS:
				if int(Defs.SQUADS[k].get("team", -1)) == side:
					out.append(k)
		"vehicle":
			for k in Defs.VEHICLES:
				var vd: Dictionary = Defs.VEHICLES[k]
				if int(vd.get("team", -1)) == side and not vd.get("auto", false) and not String(vd.get("base", "")) in SKIP_BASES:
					out.append(k)
		"building":
			# in the build menu's order (bases first, then defences)
			if side >= 0 and side < Defs.BUILD_MENU.size():
				for k in Defs.BUILD_MENU[side]:
					if not k in SKIP_BUILDINGS and Defs.BUILDINGS.has(k):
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


# --- the host: carrying out the orders ---------------------------------------------------------

## Whether the host takes god mode's orders from this peer: any player, in a
## solo battle or in multiplayer; never an AI commander, and never in a replay.
static func allowed(w: World, peer: int) -> bool:
	return peer > 0 and not w.settings.get("replay", false)


## In a battle with others in it, everyone hears what a player did with god
## mode or the console's cheats (nobody is surprised by a battle ending, or a
## FOB's stock leaping). A solo battle's private simulation has nobody else.
static func _announce(w: World, peer: int, text: String) -> void:
	if LocalServer.child or Net.players.size() < 2:
		return
	var who := String(Net.players[peer].get("name", "A player")) if Net.players.has(peer) else "A player"
	w.send_msg(-1, "system", "%s %s." % [who, text])


## God mode's orders and the console's cheats (see allowed).
const ORDERS := ["god", "god_place", "god_remove", "god_end", "god_supply", "god_research", "god_weather", "god_vet"]
## The most supply one order hands out, and what it hands out if not told.
const SUPPLY_MOST := 100000
const SUPPLY_DEFAULT := 1000


## (host) One of god mode's orders (the console's god, win, lose and supply):
## "god" (on / off: the fog of war lifted for this player), "god_place" (what,
## key, pos, yaw; side, for a building), "god_remove" (ids), "god_end" (win:
## the battle won or lost there and then), "god_supply" (amount, to the
## player's own FOBs), "god_research" (key, or "all"; side, or the player's)
## or "god_weather" (mood: the battle's time of day and weather, for everyone).
static func execute(w: World, peer: int, d: Dictionary) -> void:
	if not allowed(w, peer):
		if peer > 0:
			w.send_msg_to(peer, "alert", "God mode can't change a replay.")
		return
	match String(d.get("t", "")):
		"god":
			if bool(d.get("on", false)):
				if not w.god_peers.has(peer):
					_announce(w, peer, "turned god mode on")
				w.god_peers[peer] = true
			else:
				w.god_peers.erase(peer)
			w.stat("god_on" if bool(d.get("on", false)) else "god_off")
		"god_place":
			if place(w, peer, String(d.get("what", "")), String(d.get("key", "")), d.get("pos", Vector3.INF), float(d.get("yaw", 0.0)), int(d.get("side", -1))) != null:
				w.stat("god_placed")
		"god_remove":
			var ids: Array = d.get("ids", [])
			for i in mini(ids.size(), REMOVE_MOST):
				if remove(w, w.entities.get(int(ids[i]))):
					w.stat("god_removed")
		"god_end":
			end_battle(w, peer, bool(d.get("win", true)))
		"god_supply":
			give_supply(w, peer, int(d.get("amount", SUPPLY_DEFAULT)), int(d.get("side", -1)))
		"god_research":
			research(w, peer, String(d.get("key", "all")), int(d.get("side", -1)))
		"god_weather":
			weather(w, peer, String(d.get("mood", "")))
		"god_vet":
			set_vet(w, peer, int(d.get("rank", 0)), int(d.get("side", -1)))
	# A held battle sends nothing until it runs on (World._simulate flushes
	# each tick): send what changed now, so the editor sees it at once.
	if Engine.time_scale <= 0.0:
		w._flush()
		w._reveal_pass()


## (host) Turns the battle's time of day and weather to `m` for every player
## (World.set_mood): the night's short sight and the rain's damp fires with it.
static func weather(w: World, peer: int, m: String) -> bool:
	if not Atmosphere.MOODS.has(m):
		_refuse(w, peer, "No such weather.")
		return false
	if not w.set_mood(m):
		return false
	_announce(w, peer, "turned the weather to %s" % SettingsPanel.weather_name(m).to_lower())
	w.stat("god_weather")
	return true


## (host) Puts a soldier, a squad or a vehicle down at `pos` facing `heading`.
## Units of the player's own side are his to command; the other side's go to
## its AI commander. Returns the squad or vehicle (null if it can't go there).
static func place(w: World, peer: int, what: String, k: String, pos: Variant, heading: float, asked := -1) -> Variant:
	if not pos is Vector3 or not what in CATS:
		return null
	var p: Vector3 = pos
	if absf(p.x) > MapDims.HALF - EDGE or absf(p.z) > MapDims.HALF - EDGE:
		_refuse(w, peer, "Too close to the map's edge.")
		return null
	var side := side_of(what, k, asked)
	if side < 0 or side > 1 or catalog(side, what).find(k) < 0:
		return null
	var owner := peer if w.team_of_peer(peer) == side else -1 - side
	var face := Vector3(-sin(heading), 0.0, -cos(heading))
	match what:
		"vehicle":
			var vd: Dictionary = Defs.VEHICLES[k]
			var at: Vector3
			if String(vd.get("base", "")) == "boat":
				at = w.nav.nearest_boat(p, 40.0)
				if at == Vector3.INF:
					_refuse(w, peer, "A boat goes on open water.")
					return null
			else:
				at = w.nav.nearest_walkable(p, true)
			var v: Vehicle = w.spawn("vehicle", {"vkind": k, "team": side, "owner": owner, "pos": at, "yaw": heading})
			# (a vehicle comes with its section aboard, as one from the factory does)
			if not vd.get("supply", false) and String(vd.get("carry", "")) != "":
				v.embark_new_squad()
			if not vd.get("air", false):
				v.order_stop()
			return v
		"squad":
			var def: Dictionary = Defs.SQUADS[k]
			var sq: Squad = w.new_squad(side, owner, k)
			_men(w, sq, def.members, p, heading, face)
			return sq
		"building":
			return _build(w, peer, side, owner, k, p, heading)
		"soldier":
			# a man on his own still needs a squad to think with: one of his own
			var sq: Squad = w.new_squad(side, owner, "rifle_squad" if side == 0 else "fighter_cell")
			_men(w, sq, [k], p, heading, face)
			return sq
	return null


## (host) A building put down finished, as if its engineers had just packed up:
## no FOB in reach needed, nor supply, but the ground has to take it (not
## steep, not in the water, nothing already standing there).
static func _build(w: World, peer: int, side: int, owner: int, k: String, p: Vector3, heading: float) -> Structure:
	var err := w.placement_error(side, k, p, heading, true)
	if err != "":
		_refuse(w, peer, err)
		return null
	p.y = w.terrain.landform.height(p) if w.terrain != null else 0.0
	var props := {"skind": k, "team": side, "owner": owner, "pos": p, "yaw": heading, "built": false, "progress": 0.0}
	if k == "fob":
		props["sname"] = w.rules.next_fob_name(side)
	var st: Structure = w.spawn("structure", props)
	st._complete()
	return st


## Says why a click put nothing down, to the player who clicked.
static func _refuse(w: World, peer: int, why: String) -> void:
	if peer > 0:
		w.send_msg_to(peer, "alert", why)


## Lines the men up three abreast behind `p`, the rows turned to face the way
## they were put down (Rules.spawn_squad's formation, turned).
static func _men(w: World, sq: Squad, members: Array, p: Vector3, heading: float, face: Vector3) -> void:
	var right := Vector3(-face.z, 0.0, face.x)
	var i := 0
	for ut in members:
		var off := right * float(i % 3 - 1) * 1.4 - face * float(i / 3) * 1.4
		var at := w.nav.nearest_walkable(p + off)
		var s: Soldier = w.spawn("soldier", {"utype": ut, "team": sq.team, "owner": sq.owner, "pos": at, "yaw": heading,
			"squad": sq.sid, "name": w.rules.random_name(sq.team)})
		sq.add(s)
		i += 1
	sq.order_pos = p
	sq.facing = face


## (host) Ends the battle there and then, won or lost for the player's side. A
## mission ends as its own way does (accomplished or failed, the objectives as
## they stand); a battle goes to the side that "won" it.
static func end_battle(w: World, peer: int, win: bool) -> bool:
	if w.winner >= 0:
		return false
	var side := w.team_of_peer(peer)
	if w.mission:
		_announce(w, peer, "ended the mission from the console")
		w.mission._finish(win, "Ended from the console.")
	elif side >= 0:
		_announce(w, peer, "ended the battle from the console")
		w.declare_winner(side if win else 1 - side)
	else:
		# (an observer has no side to win or lose for)
		w.send_msg_to(peer, "alert", "You're watching: there's no side of yours to win or lose.")
		return false
	w.stat("god_won" if win else "god_lost")
	return true


## (host) Supply for the player's side, shared out among its FOBs that stand
## (as if lorries had brought it). False if it has none to put it in.
static func give_supply(w: World, peer: int, amount: int, asked := -1) -> bool:
	var side := asked if asked == 0 or asked == 1 else w.team_of_peer(peer)
	var fobs: Array = w.rules.fobs(side, false) if side >= 0 else []
	if fobs.is_empty():
		w.send_msg_to(peer, "alert", "No FOB of yours to put supply in." if side >= 0 else "You're watching: there's no side of yours to supply.")
		return false
	amount = clampi(amount, 1, SUPPLY_MOST)
	var each := amount / fobs.size()
	for i in fobs.size():
		var f: Structure = fobs[i]
		f.supply += float(each + (amount - each * fobs.size() if i == 0 else 0))
		f.net_dirty = true
	w.stat("god_supply")
	_announce(w, peer, "gave %s %d supply from the console" % [Defs.TEAM_NAMES[side], amount])
	w.send_msg_to(peer, "info", "%d supply delivered to %s FOBs." % [amount, "your" if side == w.team_of_peer(peer) else Defs.TEAM_NAMES[side] + "'"])
	return true


## (host) Every squad of the player's side (or the side asked) made this
## veterancy rank, 0 green to Veterancy.TOP; -1 gives each one a different
## rank (to see them side by side). Returns how many squads changed.
static func set_vet(w: World, peer: int, rank: int, asked := -1) -> int:
	var side := asked if asked == 0 or asked == 1 else w.team_of_peer(peer)
	if side < 0:
		w.send_msg_to(peer, "alert", "You're watching: there's no side of yours.")
		return 0
	var n := 0
	for q: Squad in w.squads.values():
		if q.team != side or not q.has_alive_members():
			continue
		var r := clampi(rank if rank >= 0 else n % (Veterancy.TOP + 1), 0, Veterancy.TOP)
		q.vet_xp = Veterancy.XP_AT[r]
		q.vet = r
		n += 1
	w.stat("god_vet")
	_announce(w, peer, "set %s squads' veterancy from the console" % Defs.TEAM_NAMES[side])
	return n


## (host) Research done at once for a side (the player's, unless asked): one
## step and every step it needs first, or "all" of its side's tree. Returns
## how many steps it took (0: nothing new, or nothing by that name).
static func research(w: World, peer: int, key: String, asked := -1) -> int:
	var side := asked if asked == 0 or asked == 1 else w.team_of_peer(peer)
	if side < 0:
		_refuse(w, peer, "You're watching: say which side's research (coalition or rebels).")
		return 0
	var want := []
	if key == "all":
		for k in Defs.UPGRADES:
			if side in Defs.UPGRADES[k].teams:
				want.append(k)
	elif Defs.UPGRADES.has(key) and side in Defs.UPGRADES[key].teams:
		want.append(key)
	else:
		_refuse(w, peer, "No research \"%s\" for the %s." % [key, Defs.TEAM_NAMES[side]])
		return 0
	# and every step those need first
	var i := 0
	while i < want.size():
		for r in Defs.requires_of(String(want[i])):
			if not want.has(r) and Defs.UPGRADES.has(r) and side in Defs.UPGRADES[r].teams:
				want.append(r)
		i += 1
	# each done once what it needs is (the tree is shallow: a few passes settle it)
	var done := 0
	var moved := true
	while moved:
		moved = false
		for k in want:
			if w.rules.has_upgrade(side, String(k)):
				continue
			var ready := true
			for r in Defs.requires_of(String(k)):
				if not w.rules.has_upgrade(side, String(r)):
					ready = false
			if ready:
				w.rules.apply_upgrade(side, String(k))
				done += 1
				moved = true
	if done > 0:
		w.stat("god_research")
		_announce(w, peer, "gave the %s %s from the console" % [Defs.TEAM_NAMES[side], "all their research" if key == "all" else String(Defs.UPGRADES[key].name)])
	elif peer > 0:
		w.send_msg_to(peer, "info", "The %s have that already." % Defs.TEAM_NAMES[side])
	return done


## (host) Takes a soldier or a vehicle off the field, and whoever rides in the
## vehicle with it. A vehicle a player is driving, or a player's own body,
## stays. True if it went.
static func remove(w: World, e: Variant) -> bool:
	if not is_instance_valid(e) or not (e is Soldier or e is Vehicle) or e.gone:
		return false
	if e is Vehicle:
		var v: Vehicle = e
		if v.piloted:
			return false
		for m in v.passengers.duplicate():
			if is_instance_valid(m) and not m.gone:
				w.despawn(m)
		v.passengers.clear()
	elif e is Soldier and (e.ctl_peer > 0 or e.utype in SKIP_UNITS):
		return false
	w.despawn(e)
	return true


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
	if _ghost:
		_ghost.queue_free()
		_ghost = null
	set_process(false)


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


func supply_side(amount := SUPPLY_DEFAULT) -> void:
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
			if mb.button_index in [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT]:
				get_viewport().set_input_as_handled()
			return
		match mb.button_index:
			MOUSE_BUTTON_LEFT:
				if key != "":
					place_at(mb.position)
				else:
					remove_at(mb.position)
				get_viewport().set_input_as_handled()
			MOUSE_BUTTON_RIGHT:
				# right click: takes off what's under the cursor, or drops the pick
				if not remove_at(mb.position) and key != "":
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
			# Esc drops the pick, then leaves god mode
			if key != "":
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
	_tint_ghost(true)


## The side's colour where it can go; dark where a building can't (the Rebels'
## own colour is a red already), and the panel says why.
func _tint_ghost(ok: bool) -> void:
	var col: Color = Defs.TEAM_COLORS[team] if ok else Color(0.08, 0.08, 0.08)
	_ghost_mat.albedo_color = Color(col.r, col.g, col.b, (0.85 if cat != "building" else 0.45) if ok else 0.75)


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
	if not _ghost.visible:
		return
	var gp := world.cam.ground_point(get_viewport().get_mouse_position())
	_ghost.position = gp + Vector3.UP * 0.15
	_ghost.rotation = Vector3(0, yaw, 0)
	if cat == "building":
		# (what the host will say, worked out here from the same ground and buildings)
		var err := world.placement_error(team, key, gp, yaw, true)
		if err != blocked:
			blocked = err
			_tint_ghost(err == "")
			changed.emit()
