class_name PlayerInput
extends Node
## Selection, orders, building placement and ability targeting for the local
## player. Everything is sent to the host as commands.

var world: World
var sel_squads: Array = []
var _marked_soldiers: Array[Soldier] = []
var sel_vehicles: Array = []
var sel_structure := 0
var drag_start := Vector2.ZERO
var dragging := false
var lmb := false
var place_kind := ""
var place_yaw := 0.0
var _place_turn := 0.0  # Shift + two fingers on a trackpad, gathered into whole steps
var _rounds_turn := 0.0  # the same while aiming a fire mission, for the rounds
## The trackpad tools' stand-ins for Shift and Option (Alt), for a Mac played
## with no keyboard (HudTrackpad): while one is on, every click is read as if
## that key were held with it. They stay on until clicked off again.
var shift_latch := false
var alt_latch := false
var ghost: MeshInstance3D
var build_grid: MeshInstance3D  # the 1 m build grid shown round the cursor while placing
const GRID_SHADER := """
shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled;
varying vec3 wp;
void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}
void fragment() {
	vec2 g = wp.xz;
	vec2 f = abs(fract(g - 0.5) - 0.5) / fwidth(g);
	float minor = 1.0 - clamp(min(f.x, f.y) - 0.1, 0.0, 1.0);
	vec2 g4 = g * 0.25;
	vec2 f4 = abs(fract(g4 - 0.5) - 0.5) / fwidth(g4);
	float major = 1.0 - clamp(min(f4.x, f4.y) - 0.6, 0.0, 1.0);
	float d = length(wp.xz - NODE_POSITION_WORLD.xz);
	float fade = 1.0 - smoothstep(5.0, 15.0, d);
	ALBEDO = vec3(0.92, 0.96, 0.9);
	ALPHA = clamp(minor * 0.09 + major * 0.2, 0.0, 1.0) * fade;
}
"""
var ghost_err := ""
var ability := ""
var groups := {}
const LINE_KINDS := ["sandbags", "hesco", "barricade", "trench", "wire", "concrete_wall", "tank_trap"]
var place_drag := false
var place_a := Vector3.ZERO
var line_items: Array = []  # [pos, yaw, ok]
var _line_ghosts: Array = []
var hover: Entity = null
var _hover_t := 0.0
var _markers: Array = []
var _last_group := -1
var _last_group_t := 0.0
var sel_unit := 0  # one soldier picked out of his squad (Alt+click, or his row in the squad panel)
var order_mode := ""  # "assault" / "defend": the next left-click gives that order
var rmb := false  # an order is being dragged out (drag sets the facing)
var rmb_left := false
var rmb_start := Vector2.ZERO
var rmb_gp := Vector3.ZERO
var rmb_shift := false
var rmb_ctrl := false
var ab_drag := false  # support call being dragged out for its direction
var ab_start := Vector2.ZERO
var ab_gp := Vector3.ZERO
## How the next fire mission is laid (FireMission): the sheaf ("" the gun's
## own: converged for guns and mortars, open for rockets and the batteries
## behind the lines; a drag always lays a line) and the rounds (0 the gun's own).
var fm_sheaf := ""
var fm_rounds := 0
## Fire-mission abilities: which gun aims them (FireMission.GUNS), by ability.
const FM_ABILITIES := {"mortar_he": "mortar", "mortar_smoke": "mortar", "mortar_illum": "mortar", "pit_he": "pit", "pit_smoke": "pit", "pit_illum": "pit", "arty_he": ""}
## A drag longer than this (px) lays a line rather than a click's sheaf.
const FM_DRAG_PX := 18.0
var preview: Array = []  # [[pos, cover level], ...] where the selection would end up
var preview_face := Vector3.FORWARD
## Where each selected vehicle would end up while a facing is dragged out:
## [vehicle, spot, yaw, VehicleApproach mode] (see _vehicle_preview).
var veh_preview: Array = []
var _prev_t := 0.0
## The tactical map's key (Tab unless rebound): a tap switches to the map,
## holding it shows the battle statistics until it's let go.
const TAB_HOLD_MS := 220
var _tab_down := -1  # msec Tab went down (-1: it's up)
var _tab_peek := false
## Alt and the left button held: a ping (a tap) or the ping wheel (held, or dragged).
var pinging := false
var ping_at := Vector2.ZERO
var _ping_ms := 0
const PING_WHEEL_R := 34.0  # let go inside this and the wheel is called off
## Alt and the right button held: drawing on the map for your side.
var sketching := false
var sketch_pts := PackedVector3Array()
var _sk_last := Vector2.ZERO


func _ready() -> void:
	place_yaw = 0.0 if world.local_team != 1 else PI
	if world.has_view and can_command():
		_prepare_grid()


func can_command() -> bool:
	return world.local_team >= 0 and world.winner < 0


## Recruitment ownership is attribution, not an allied selection lock.
func is_mine(e: Entity) -> bool:
	if e == null:
		return false
	# Supply convoys run themselves; they are inspected, not ordered.
	if world.local_team >= 0 and e is Vehicle and (e as Vehicle).is_auto():
		return false
	# observers may select anything to inspect it (they can't give orders)
	return e.team >= 0 and (e.team == world.local_team or world.local_team < 0)


func has_units() -> bool:
	return not sel_squads.is_empty() or not sel_vehicles.is_empty() or sel_unit != 0


func has_infantry() -> bool:
	return not sel_squads.is_empty() or sel_unit != 0


func clear_selection() -> void:
	sel_squads.clear()
	sel_vehicles.clear()
	sel_structure = 0
	sel_unit = 0
	order_mode = ""


## Picks one soldier out of his squad for direct orders.
func select_unit(s: Soldier) -> void:
	if not is_mine(s):
		return
	clear_selection()
	sel_unit = s.eid
	Sfx.ui("click")


func selected_soldiers() -> Array:
	var out := []
	if world.local_team < 0:
		return out
	if sel_squads.is_empty():
		if sel_unit != 0:
			var soldier := world.entity(sel_unit) as Soldier
			if soldier and soldier.team == world.local_team and not soldier.gone:
				out.append(soldier)
		return out
	for s: Soldier in world.soldiers:
		if (s.sid in sel_squads or s.eid == sel_unit) and s.team == world.local_team and not s.gone:
			out.append(s)
	return out


var debug_mouse := Vector2(-1, -1)  # test harness: pretend the cursor is here


func _mouse() -> Vector2:
	if debug_mouse.x >= 0.0:
		return debug_mouse
	return get_viewport().get_mouse_position()


## Whether a click (or a scroll) comes with Shift: held, or latched on by the trackpad tools.
func with_shift(ev: InputEventWithModifiers) -> bool:
	return ev.shift_pressed or shift_latch


## Whether a click comes with Option (Alt): held, or latched on.
func with_alt(ev: InputEventWithModifiers) -> bool:
	return ev.alt_pressed or alt_latch


## Whether Shift is down now, or latched on.
func shift_held() -> bool:
	return shift_latch or Input.is_key_pressed(KEY_SHIFT)


## Whether Option (Alt) is down now, or latched on.
func alt_held() -> bool:
	return alt_latch or Input.is_key_pressed(KEY_ALT)


## Whether two fingers on a trackpad are turning what's being placed or
## setting a fire mission's rounds (Shift, held or latched), so the camera
## should leave them alone.
func pan_is_mine(ev: InputEventPanGesture) -> bool:
	return with_shift(ev) and (place_kind != "" or aiming_fire_mission())


# --- input -------------------------------------------------------------------------

func _unhandled_input(ev: InputEvent) -> void:
	if world.cam == null:
		return
	if ev is InputEventMouseButton:
		var mb := ev as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_XBUTTON1 or mb.button_index == MOUSE_BUTTON_XBUTTON2:
			# the side buttons do whatever they've been bound to
			if mb.pressed:
				_key(mb)
			return
		if mb.button_index == MOUSE_BUTTON_LEFT:
			if mb.pressed:
				# a co-commander's marker at the screen's edge: look where he's looking
				if world.hud and world.hud.coop.click(mb.position):
					return
				if place_kind != "":
					if place_kind in LINE_KINDS:
						place_drag = true
						var gp := world.cam.ground_point(mb.position)
						place_a = TrenchNet.snap_pos(gp)
						return
					_confirm_place(with_shift(mb))
					return
				if ability.begins_with("support:") or ability.begins_with("demo:") or FM_ABILITIES.has(ability):
					ab_drag = true
					ab_start = mb.position
					ab_gp = world.cam.ground_point(mb.position)
					return
				if ability != "":
					_use_ability()
					return
				if order_mode != "":
					_begin_order(mb, true)
					return
				# Alt+click pings (Alt+click on one of your allied men still picks him out)
				if with_alt(mb) and not _alt_picks(mb.position):
					pinging = true
					ping_at = mb.position
					_ping_by_key = false
					_ping_ms = Time.get_ticks_msec()
					return
				lmb = true
				drag_start = mb.position
				dragging = false
			elif pinging:
				_end_ping()
			elif ab_drag:
				if FM_ABILITIES.has(ability):
					var to := fm_line_end()
					ab_drag = false
					_use_ability_at(ab_gp, to)
				else:
					_call_support()
				ab_drag = false
			elif rmb and rmb_left:
				_end_order(mb.position)
			elif place_drag:
				place_drag = false
				if line_items.size() >= 2:
					_confirm_line(with_shift(mb))
				else:
					_confirm_place(with_shift(mb))
				_clear_line()
			elif lmb:
				lmb = false
				if dragging:
					_box_select(drag_start, mb.position, with_shift(mb))
				else:
					_click_select(mb.position, with_shift(mb), mb.double_click)
				dragging = false
		elif mb.button_index == MOUSE_BUTTON_RIGHT and mb.pressed:
			if pinging:
				pinging = false
				return
			if with_alt(mb) and place_kind == "" and ability == "" and order_mode == "":
				sketching = true
				sketch_pts = PackedVector3Array([world.cam.ground_point(mb.position)])
				_sk_last = mb.position
				return
			if place_kind != "" or ability != "" or order_mode != "":
				cancel_modes()
				return
			_begin_order(mb, false)
		elif mb.button_index == MOUSE_BUTTON_RIGHT and not mb.pressed and sketching:
			_end_sketch()
		elif mb.button_index == MOUSE_BUTTON_RIGHT and not mb.pressed and rmb and not rmb_left:
			_end_order(mb.position)
		elif aiming_fire_mission() and mb.pressed and mb.shift_pressed and mb.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN, MOUSE_BUTTON_WHEEL_LEFT, MOUSE_BUTTON_WHEEL_RIGHT]:
			# Shift + the wheel: more or fewer rounds
			fm_step_rounds(1 if mb.button_index == MOUSE_BUTTON_WHEEL_UP or mb.button_index == MOUSE_BUTTON_WHEEL_LEFT else -1)
		elif place_kind != "" and mb.pressed and mb.shift_pressed and mb.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN, MOUSE_BUTTON_WHEEL_LEFT, MOUSE_BUTTON_WHEEL_RIGHT]:
			# (a Mac turns Shift + the wheel into a sideways scroll: up comes as left)
			var up := mb.button_index == MOUSE_BUTTON_WHEEL_UP or mb.button_index == MOUSE_BUTTON_WHEEL_LEFT
			place_yaw = TrenchNet.snap_yaw(place_yaw + (TrenchNet.BUILD_ANGLE if up else -TrenchNet.BUILD_ANGLE))
	elif ev is InputEventPanGesture and place_kind != "" and with_shift(ev as InputEventWithModifiers):
		# Shift + two fingers on a trackpad, like Shift + the wheel: a step for
		# every couple of units scrolled, whichever way the scroll comes
		var pd := (ev as InputEventPanGesture).delta
		_place_turn -= pd.y if absf(pd.y) >= absf(pd.x) else pd.x
		while absf(_place_turn) >= 2.0:
			place_yaw = TrenchNet.snap_yaw(place_yaw + signf(_place_turn) * TrenchNet.BUILD_ANGLE)
			_place_turn -= signf(_place_turn) * 2.0
	elif ev is InputEventPanGesture and aiming_fire_mission() and with_shift(ev as InputEventWithModifiers):
		# Shift + two fingers while aiming a fire mission, like Shift + the
		# wheel: a round more or fewer for every few units scrolled
		var rd := (ev as InputEventPanGesture).delta
		_rounds_turn -= rd.y if absf(rd.y) >= absf(rd.x) else rd.x
		while absf(_rounds_turn) >= 3.0:
			fm_step_rounds(int(signf(_rounds_turn)))
			_rounds_turn -= signf(_rounds_turn) * 3.0
	elif ev is InputEventMouseMotion:
		var mpos := (ev as InputEventMouseMotion).position
		if lmb and mpos.distance_to(drag_start) > 8.0:
			dragging = true
		if sketching and mpos.distance_to(_sk_last) > 7.0 and sketch_pts.size() < 256:
			sketch_pts.append(world.cam.ground_point(mpos))
			_sk_last = mpos
	elif ev is InputEventKey:
		var k := ev as InputEventKey
		if k.pressed and not k.echo:
			_key(k)
		elif not k.pressed and _tab_down >= 0 and not Keys.held("tactical"):
			_tab_up()


## The actions a key press can mean in a battle, most particular first (a tie
## goes to the earlier). Placing a building puts its own keys in front.
const KEY_ACTIONS := ["chat_team", "chat", "support", "grenade", "smoke", "attack_move", "defend", "take_back", "delegate",
	"intent_hold", "intent_take", "intent_screen", "intent_reserve", "intent_ambush", "cam_follow", "cam_mount",
	"stance", "fire_discipline", "target_priority", "fast_rope", "dismount", "pilot_enter", "commander_drop",
	"fire_mission", "demolish", "rig_bridge", "cam_reset", "view_save_1", "view_save_2", "view_save_3", "view_save_4", "view_go_1", "view_go_2",
	"view_go_3", "view_go_4", "retreat", "hold", "tactical", "cycle_fob", "orbat", "doctrine", "jump_alert", "log", "hide_hud",
	"help", "manual", "photo_mode", "director", "pause", "slower", "faster", "view_side", "ping", "coop_next",
	"group_set_1", "group_set_2", "group_set_3", "group_set_4", "group_set_5", "group_set_6", "group_set_7",
	"group_set_8", "group_set_9", "group_set_0", "group_1", "group_2", "group_3", "group_4", "group_5", "group_6",
	"group_7", "group_8", "group_9", "group_0"]
const PLACE_ACTIONS := ["rotate_build"]

var _ping_by_key := false  # the ping (or its wheel) was started by the ping key, not Alt+click
var _coop_i := -1


## A key press (or an extra mouse button) in a battle: Esc always backs out;
## everything else is whatever it's bound to (Settings > Controls).
func _key(ev: InputEvent) -> void:
	if (world.hud and world.hud.typing) or Keys.capturing or Keys.console_open:
		return
	if ev is InputEventKey and (ev as InputEventKey).keycode == KEY_ESCAPE:
		escape()
		return
	var act := Keys.action_for(ev, (PLACE_ACTIONS + KEY_ACTIONS) if place_kind != "" else KEY_ACTIONS)
	if act == "":
		return
	if not _group_key(act) and not _order_key(act) and not _camera_key(act) and not _panel_key(act):
		_director_key(act)


## Esc backs out of one thing at a time: a ping or sketch, then a mode, then a
## mounted camera, then the selection; with nothing left, it opens the menu.
func escape() -> void:
	if pinging or sketching:
		pinging = false
		sketching = false
		sketch_pts = PackedVector3Array()
	elif place_kind != "" or ability != "" or order_mode != "":
		cancel_modes()
	elif world.cam.mount_label != &"":
		world.cam.leave_mount()
	elif has_units() or sel_structure != 0:
		clear_selection()
	elif world.hud:
		world.hud.toggle_menu()


## Ctrl+number sets a group, a number picks it (twice quickly: the camera goes
## to it), and the saved views: true if ACT was one of those.
func _group_key(act: String) -> bool:
	if act.begins_with("group_set_"):
		set_group(int(act.right(1)))
		return true
	if act.begins_with("group_"):
		pick_group(int(act.right(1)))
		return true
	if act.begins_with("view_save_") or act.begins_with("view_go_"):
		# saved views 1-4 are the camera's slots 5-8 (they were F5-F8 to begin with)
		world.cam.bookmark(int(act.right(1)) + 4, act.begins_with("view_save_"))
		return true
	return false


## Makes the selection group N (an empty selection forgets the group).
func set_group(n: int) -> void:
	if sel_squads.is_empty() and sel_vehicles.is_empty():
		groups.erase(n)
		if world.hud:
			world.hud.flash("Group %d cleared." % n)
		return
	groups[n] = {"s": sel_squads.duplicate(), "v": sel_vehicles.duplicate()}
	if world.hud:
		world.hud.flash("Group %d set." % n)


## Selects group N; twice quickly, the camera goes to it too.
func pick_group(n: int) -> void:
	if not groups.has(n):
		return
	sel_squads = groups[n].s.duplicate()
	sel_vehicles = groups[n].v.duplicate()
	sel_structure = 0
	var now := Time.get_ticks_msec() / 1000.0
	if _last_group == n and now - _last_group_t < 0.4:
		_focus_selection()
	_last_group = n
	_last_group_t = now


## The lowest group number not in use (1 to 9, then 0), or -1 when all ten are.
func free_group() -> int:
	for n: int in [1, 2, 3, 4, 5, 6, 7, 8, 9, 0]:
		if not groups.has(n):
			return n
	return -1


## A key for the units picked out, or for an order, ability or build: true if ACT was one.
func _order_key(act: String) -> bool:
	match act:
		"support":
			if world.local_team >= 0:
				var sup: Dictionary = world.team_info[world.local_team].get("sup", {})
				for sk: Variant in Defs.supports_open(world.local_team, world.team_info[world.local_team].get("up", [])):
					if float(sup.get(sk, Defs.support_from(sk))) <= world.time:
						cancel_modes()
						ability = "support:" + String(sk)
						break
		"grenade":
			if has_infantry():
				ability = "frag"
		"smoke":
			if has_infantry():
				ability = "smoke"
			elif not sel_vehicles.is_empty():
				pop_smoke()
		"stance":
			if has_infantry():
				set_standing("stance", (maxi(standing("stance"), 0) + 1) % 4)
		"fire_discipline":
			if has_units():
				set_standing("roe", (maxi(standing("roe"), 0) + 1) % 3)
		"target_priority":
			if not sel_vehicles.is_empty():
				set_standing("prio", (maxi(standing("prio"), 0) + 1) % 3)
		"dismount":
			if not sel_vehicles.is_empty():
				world.send_cmd({"t": "dismount", "vehicles": sel_vehicles})
				Sfx.ui("click")
		"fast_rope":
			if selection_can_rope():
				cancel_modes()
				order_mode = "rope"
		"pilot_enter":
			# into the seat of the one vehicle picked out (see Pilot)
			var seat: Variant = world.entities.get(int(sel_vehicles[0])) if sel_vehicles.size() == 1 and sel_squads.is_empty() else null
			if seat is Vehicle and can_command() and seat.team == world.local_team:
				world.pilot.request(seat)
				Sfx.ui("click")
			elif world.hud:
				world.hud.flash("Select one of your vehicles to take its controls")
		"commander_drop":
			# his commander, by parachute onto the ground under the cursor, or
			# back into the one he has on the field (see Pilot.drop)
			if can_command():
				world.send_cmd({"t": "drop", "pos": world.cam.ground_point(_mouse())})
				Sfx.ui("click")
		"attack_move":
			if has_units():
				cancel_modes()
				order_mode = "assault"
		"defend":
			if has_units():
				cancel_modes()
				order_mode = "defend"
		"delegate":
			if has_units() and sel_unit == 0 and world.hud:
				world.hud.show_intents()
		"take_back":
			take_back()
		"intent_hold", "intent_take", "intent_screen", "intent_reserve", "intent_ambush":
			if has_units() and sel_unit == 0 and (act != "intent_ambush" or not sel_squads.is_empty()):
				cancel_modes()
				order_mode = "intent:" + act.trim_prefix("intent_")
		"demolish":
			if not sel_squads.is_empty() and _has_engineers():
				ability = "blow_bridge"
		"rig_bridge":
			if not sel_squads.is_empty() and _has_engineers():
				ability = "rig_bridge"
		"fire_mission":
			if aiming_fire_mission():
				# pressed again while aiming: the other sheaf
				fm_toggle_sheaf()
				return true
			if selection_has_mortar():
				ability = "mortar_he"
			elif selection_has_arty():
				ability = "arty_he"
		"rotate_build":
			place_yaw += PI * 0.5
		"retreat":
			if has_units():
				retreat()
		"hold":
			if has_units():
				hold()
		"tactical":
			_tab_down = Time.get_ticks_msec()
			_tab_peek = false
		"cycle_fob":
			_cycle_fob()
		"ping":
			# a tap pings what's under the cursor; held, it opens the wheel there
			if not pinging and place_kind == "" and ability == "":
				pinging = true
				_ping_by_key = true
				ping_at = _mouse()
				_ping_ms = Time.get_ticks_msec()
		_:
			return false
	return true


## A key that moves the camera: true if ACT was one.
func _camera_key(act: String) -> bool:
	match act:
		"cam_mount":
			world.cam.cycle_mount()
		"cam_follow":
			world.cam.toggle_follow()
		"cam_reset":
			world.cam.reset_view()
		"jump_alert":
			# the newest of the alerts and the co-commanders' pings
			var at := Vector3.INF
			var came := -INF
			if not world.pings.is_empty():
				at = world.pings.back()[0]
				came = float(world.pings.back()[1]) - 30.0
			if world.coop and world.coop.last_ping_pos != Vector3.INF and world.coop.last_ping_t > came:
				at = world.coop.last_ping_pos
			if at != Vector3.INF:
				world.cam.glide_to(at)
		"coop_next":
			var all: Array = world.coop.list() if world.coop else []
			if all.is_empty():
				if world.hud:
					world.hud.flash("No other commanders on your side")
			else:
				_coop_i = (_coop_i + 1) % all.size()
				var p: Variant = all[_coop_i]
				world.cam.glide_to(p.focus, p.dist, p.yaw, p.tilt)
				if world.hud:
					world.hud.flash("%s's view" % Net.player_name(p.peer))
		_:
			return false
	return true


## A key that opens or hides a panel of the HUD, the chat or photo mode: true if ACT was one.
func _panel_key(act: String) -> bool:
	match act:
		"chat", "chat_team":
			if world.hud:
				world.hud.open_chat(act == "chat_team")
		"orbat":
			if world.hud:
				world.hud.toggle_orbat()
		"doctrine":
			if world.hud:
				world.hud.toggle_doctrine()
		"log":
			if world.hud:
				world.hud.toggle_log()
		"hide_hud":
			if world.hud:
				world.hud.root.visible = not world.hud.root.visible
		"help":
			if world.hud:
				world.hud.toggle_help()
		"manual":
			if world.hud:
				world.hud.toggle_manual()
		"photo_mode":
			if world.photo and world.photo.enter():
				# (the same press mustn't reach photo mode and close it again)
				get_viewport().set_input_as_handled()
		_:
			return false
	return true


## A key for the director camera (spectators and replays).
func _director_key(act: String) -> void:
	match act:
		"director":
			if world.director:
				world.cam.leave_mount()
				world.director.active = not world.director.active
				if world.hud:
					world.hud.flash("Director camera ON" if world.director.active else "Director camera OFF")
		"pause":
			if world.director:
				world.director.toggle_pause()
		"slower":
			if world.director:
				world.director.set_speed_index(world.director.speed_i - 1)
		"faster":
			if world.director:
				world.director.set_speed_index(world.director.speed_i + 1)
		"view_side":
			if world.director:
				world.director.cycle_view()
				if world.hud:
					world.hud.flash("Viewing: %s" % ("everything" if world.view_team < 0 else Defs.TEAM_NAMES[world.view_team] + " fog of war"))


## Alt+click on one of your allied men picks him out of his squad (rather than pinging).
func _alt_picks(at: Vector2) -> bool:
	var s := pick(at) as Soldier
	return s != null and is_mine(s) and s.life == Soldier.Life.ALIVE


## The ping wheel shows once the button has been held a moment, or dragged.
func ping_wheel_open() -> bool:
	return pinging and (Time.get_ticks_msec() - _ping_ms > 220 or _mouse().distance_to(ping_at) > 14.0)


## The wheel's spoke under the cursor ("" in the middle: called off).
func ping_wheel_pick() -> String:
	var d := _mouse() - ping_at
	if d.length() < PING_WHEEL_R:
		return ""
	var n := CoCommand.WHEEL.size()
	return CoCommand.WHEEL[posmod(int(round(atan2(d.x, -d.y) / (TAU / n))), n)]


## Let go: a tap pings whatever is under the cursor (an enemy, one of ours, the
## ground); off the wheel it's the spoke picked, at the spot first pressed.
func _end_ping() -> void:
	var wheel := ping_wheel_open()
	pinging = false
	_ping_by_key = false
	if world.coop == null or world.cam == null:
		return
	var tgt := pick(ping_at)
	var kind: String = ping_wheel_pick() if wheel else world.coop.context_ping(tgt)
	if kind == "":
		return
	var gp := world.cam.ground_point(ping_at)
	var eid := 0
	if (tgt is Soldier or tgt is Vehicle) and tgt.visible and tgt.seen_by_local():
		eid = tgt.eid
		gp = Defs.flat(tgt.position)
	world.coop.ping(kind, gp, eid)


## Let go of a sketch: it goes to your side, thinned out to as many points as a sketch may have.
func _end_sketch() -> void:
	sketching = false
	var pts := sketch_pts
	sketch_pts = PackedVector3Array()
	if world.coop == null:
		return
	var span := 0.0
	for i in range(1, pts.size()):
		span += Defs.flat(pts[i] - pts[i - 1]).length()
	if pts.size() < 2 or span < 3.0:
		if world.hud:
			world.hud.flash("Hold Alt and drag with the right button to draw for your side")
		return
	world.coop.sketch(thin_line(pts, CoCommand.SKETCH_PTS))


## The same line in at most n points, evenly along it.
static func thin_line(pts: PackedVector3Array, n: int) -> PackedVector3Array:
	if pts.size() <= n:
		return pts
	var out := PackedVector3Array()
	for i in n:
		out.append(pts[int(round(float(i) * (pts.size() - 1) / (n - 1)))])
	return out


## A standing order to the selection (World.execute_cmd "stance", "roe",
## "prio"): to the one picked-out soldier, or to the squads and vehicles.
func set_standing(kind: String, v: int) -> void:
	var d := {"t": kind, "v": v}
	if sel_unit != 0:
		d["soldier"] = sel_unit
	else:
		d["squads"] = sel_squads.duplicate()
		d["vehicles"] = sel_vehicles.duplicate()
	world.send_cmd(d)
	Sfx.ui("click")


## The selection's standing order of this kind (as replicated): the one value
## they all share, -1 if they differ, -2 if nothing selected takes it.
func standing(kind: String) -> int:
	return standing_for(kind, [] if kind == "prio" else selected_soldiers())


func standing_for(kind: String, soldiers: Array) -> int:
	var v := -2
	if kind != "prio":
		for s: Soldier in soldiers:
			if s.life == Soldier.Life.DEAD:
				continue
			var x: int = s.stance if kind == "stance" else s.roe
			if v == -2:
				v = x
			elif v != x:
				return -1
	if kind != "stance" and sel_unit == 0:
		for id: Variant in sel_vehicles:
			var veh := world.entity(int(id)) as Vehicle
			if veh == null or veh.gone:
				continue
			var y: int = veh.prio if kind == "prio" else veh.roe
			if v == -2:
				v = y
			elif v != y:
				return -1
	return v


## Fire the smoke dischargers of the selected vehicles.
func pop_smoke() -> void:
	world.send_cmd({"t": "pop_smoke", "vehicles": sel_vehicles.duplicate()})
	Sfx.ui("click")


func retreat() -> void:
	if sel_unit != 0:
		world.send_cmd({"t": "unit", "soldier": sel_unit, "o": "retreat"})
	else:
		world.send_cmd({"t": "retreat", "squads": sel_squads, "vehicles": sel_vehicles})
	Sfx.ui("click")


## Takes the selection back from the XO (see Delegation).
func take_back() -> void:
	if has_units():
		world.send_cmd({"t": "take_back", "squads": sel_squads, "vehicles": sel_vehicles})
		Sfx.ui("click")


func hold() -> void:
	if sel_unit != 0:
		world.send_cmd({"t": "unit", "soldier": sel_unit, "o": "stop"})
	else:
		world.send_cmd({"t": "stop", "squads": sel_squads, "vehicles": sel_vehicles})
	Sfx.ui("click")


## The run-in direction for a support call: dragged out, else across the
## screen (observer) or from our own lines.
func support_dir() -> Vector3:
	var kind := ability.get_slice(":", 1)
	if ab_drag and Defs.SUPPORT.get(kind, {}).get("shape", "circle") in ["line", "strafe", "sweep"]:
		var g2 := world.cam.ground_point(_mouse())
		if _mouse().distance_to(ab_start) > 18.0 and Defs.flat(g2 - ab_gp).length() > 2.0:
			return Defs.flat(g2 - ab_gp).normalized()
	if ability.begins_with("demo:") or world.local_team < 0:
		var r := world.cam.cam.global_transform.basis.x
		return Defs.flat(r).normalized() if Defs.flat(r).length() > 0.1 else Vector3.RIGHT
	return Vector3(0, 0, -1) if world.local_team == 0 else Vector3(0, 0, 1)


func _call_support() -> void:
	var k := ability.get_slice(":", 1)
	var dir := support_dir()
	if ability.begins_with("demo:"):
		var dcmd := {"t": "demo_support", "kind": k, "pos": ab_gp, "dir": dir}
		dcmd.merge(battery_lay())
		world.send_cmd(dcmd)
		# frame the show: aircraft need room to be seen coming in
		var want: float = float({"a10": 80.0, "wipeout": 80.0, "airstrike": 80.0, "ac130": 105.0, "blackfish": 100.0}.get(k, 0.0))
		if world.cam and float(want) > world.cam.target_dist:
			world.cam.target_dist = float(want)
			world.cam.focus(ab_gp)
		if world.director:
			world.director.active = false
	else:
		var cmd := {"t": "support", "kind": k, "pos": ab_gp, "dir": dir}
		cmd.merge(battery_lay())
		world.send_cmd(cmd)
	_marker(ab_gp, Color(1.0, 0.45, 0.3))
	Sfx.ui("click")
	if not shift_held():
		ability = ""


# --- fire missions -------------------------------------------------------------

## Aiming a fire mission: a mortar's, a pit's, a gun's or a battery's.
func aiming_fire_mission() -> bool:
	return FM_ABILITIES.has(ability) or ((ability.begins_with("support:") or ability.begins_with("demo:")) and FireMission.BATTERIES.has(ability.get_slice(":", 1)))


## The gun the fire mission being aimed is fired by (FireMission.GUNS; ""
## for a battery behind the lines, or a vehicle with no gun selected).
func fm_gun() -> String:
	var g := String(FM_ABILITIES.get(ability, ""))
	if ability == "arty_he":
		for id: int in sel_vehicles:
			var v := world.entity(id) as Vehicle
			if v and v.vdef.has("art"):
				return FireMission.gun_of_art(v.vdef.art)
	return g


## Where a fire mission being dragged out ends (INF: not dragged far enough to be a line).
func fm_line_end() -> Vector3:
	if not ab_drag or _mouse().distance_to(ab_start) <= FM_DRAG_PX:
		return Vector3.INF
	var g2 := world.cam.ground_point(_mouse())
	return g2 if Defs.flat(g2 - ab_gp).length() > 2.0 else Vector3.INF


## The sheaf the mission being aimed will be laid in.
func fm_sheaf_now() -> String:
	if ab_drag and fm_line_end() != Vector3.INF:
		return FireMission.LINE
	if ability.begins_with("support:") or ability.begins_with("demo:"):
		var k := ability.get_slice(":", 1)
		var asked := fm_sheaf if fm_sheaf != "" else String(FireMission.BATTERIES.get(k, {}).get("sheaf", FireMission.AREA))
		# (a battery's smoke, only clicked, screens across the line of fire: Rules._battery_mission)
		return FireMission.AREA if k == "barrage" else asked
	if ability.ends_with("_illum"):
		return FireMission.POINT
	return FireMission.sheaf_of(fm_gun(), fm_sheaf, false)


## Rounds the mission being aimed will fire.
func fm_rounds_now() -> int:
	if ability.begins_with("support:") or ability.begins_with("demo:"):
		var b: Dictionary = FireMission.BATTERIES.get(ability.get_slice(":", 1), {})
		return int(b.get("guns", 1)) * int(b.get("rounds", 1))
	if ability.ends_with("_illum"):
		return 2
	return FireMission.rounds_of(fm_gun(), fm_rounds)


## The fire-mission key pressed again while aiming: converged <-> open (a
## battery's smoke: a screen across the line of fire <-> on one spot).
func fm_toggle_sheaf() -> void:
	var k := ability.get_slice(":", 1) if ability.contains(":") else ""
	if k == "barrage" or (k == "" and (fm_gun() == "rockets" or ability.ends_with("_illum"))):
		return  # (rockets only ever fall on an area; star shells go up over one spot)
	var now := fm_sheaf_now()
	if k == "smoke":
		fm_sheaf = FireMission.POINT if now == FireMission.LINE else FireMission.LINE
	else:
		fm_sheaf = FireMission.AREA if now == FireMission.POINT else FireMission.POINT
	Sfx.ui("click")


func fm_step_rounds(step: int) -> void:
	if not FM_ABILITIES.has(ability) or ability.ends_with("_illum"):
		return
	var g := FireMission.gun(fm_gun())
	fm_rounds = clampi(fm_rounds_now() + step, 1, int(g.most))
	Sfx.ui("click")


## A fire_mission command's laying: its target, sheaf, rounds and, for a
## line, where the line ends.
func fm_command(gp: Vector3, to: Vector3) -> Dictionary:
	var cmd := {"t": "fire_mission", "pos": gp, "rounds": fm_rounds_now()}
	if to != Vector3.INF:
		cmd["sheaf"] = FireMission.LINE
		cmd["to"] = to
	else:
		cmd["sheaf"] = fm_sheaf_now()
	return cmd


## A battery's laying for a support call (empty for anything else).
func battery_lay() -> Dictionary:
	if not FireMission.BATTERIES.has(ability.get_slice(":", 1)):
		return {}
	var to := fm_line_end()
	if to != Vector3.INF:
		return {"sheaf": FireMission.LINE, "to": to}
	return {"sheaf": fm_sheaf_now()}


func cancel_modes() -> void:
	place_kind = ""
	ab_drag = false
	ability = ""
	order_mode = ""
	rmb = false
	place_drag = false
	_clear_line()
	if ghost:
		ghost.queue_free()
		ghost = null
	if build_grid:
		build_grid.hide()


func _cycle_fob() -> void:
	var fobs := []
	for st in world.fob_structures:
		if st.skind == StructureKind.FOB and (st.team == world.local_team or world.local_team < 0):
			fobs.append(st)
	if fobs.is_empty():
		return
	var cur := 0
	for i in fobs.size():
		if fobs[i].eid == sel_structure:
			cur = i + 1
	var f: Structure = fobs[cur % fobs.size()]
	clear_selection()
	sel_structure = f.eid
	world.cam.glide_to(f.position)


func _focus_selection() -> void:
	var c := selection_centre()
	if c != Vector3.INF:
		world.cam.glide_to(c)


func camera_subject() -> Entity:
	if sel_unit:
		return world.entity(sel_unit)
	if sel_structure:
		return world.entity(sel_structure)
	if sel_vehicles.size() == 1 and sel_squads.is_empty():
		return world.entity(sel_vehicles[0])
	return null


## The middle of everything selected (INF when nothing is).
func selection_centre() -> Vector3:
	var c := Vector3.ZERO
	var n := 0
	for s: Variant in selected_soldiers():
		if s.life == Soldier.Life.DEAD:
			continue
		c += s.position
		n += 1
	for id: Variant in sel_vehicles:
		var v := world.entity(id)
		if v and not v.gone:
			c += v.position
			n += 1
	return Defs.flat(c / n) if n > 0 else Vector3.INF


# --- picking & selection ---------------------------------------------------------------

func pick(screen: Vector2) -> Entity:
	var cam := world.cam.cam
	var best: Entity = null
	var bd := 20.0
	for arr: Variant in [world.soldiers, world.vehicles]:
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
	var st := _pick_structure(screen)
	if best and st:
		# a man (or a vehicle) wholly behind the building the cursor is on is
		# hidden by it: the click means the building. One in front of it, or
		# in its yard, is still the one taken. (Behind its body, the footprint
		# by its height: a mast or an aerial hides no one.)
		var o := cam.project_ray_origin(screen)
		var exit := _ray_footprint(st, o, cam.project_ray_normal(screen)).y
		if exit == INF or o.distance_to(best.position) <= exit + 0.5:
			return best
		return st
	return best if best else st


## How tall a building stands for the cursor: the walls and roof you click on,
## not just the ground it covers (Structure.size.y is a placeholder for most).
const PICK_H := {"sandbags": 1.1, "concrete_wall": 3.6, "hesco": 1.5, "barricade": 1.3, "trench": 0.6,
	"wire": 1.1, "mines": 0.4, "tank_trap": 1.2, "camo_net": 2.6, "ammo_cache": 1.6, "mg_nest": 1.5,
	"hmg_nest": 1.7, "mortar_pit": 1.1, "bunker": 2.4, "at_post": 1.5, "tunnel": 1.8, "medic_tent": 3.0,
	"dock": 2.0}
const PICK_TOP := 12.0  # nothing that can be selected stands taller than this


## The building under the cursor: the one whose wall the cursor's ray meets
## first, or failing that the nearest whose box (footprint by height) the ray
## goes into. Testing only where the ray meets the ground
## missed the walls and roof of anything tall, since from a slanting camera
## that point lies behind the building. Works stand inside one another (an MG
## nest within the FOB's perimeter, sandbags at a tower's foot, a trench run
## through a gun pit), so of the boxes the ray reaches while still inside the
## nearest, the smallest is the one meant: the big one has the rest of its area.
func _pick_structure(screen: Vector2) -> Structure:
	var cam := world.cam.cam
	var o := cam.project_ray_origin(screen)
	var d := cam.project_ray_normal(screen)
	var gp := world.cam.ground_point(screen)
	var t_g := (gp - o).length()
	# the stretch of the ray from PICK_TOP above the ground down to it
	var t_top := maxf(0.0, t_g - PICK_TOP / maxf(-d.y, 0.05))
	# first the walls themselves (the collision boxes cover is built from): the
	# one the cursor is on, whatever stands round or behind it
	if _ray_q == null:
		_ray_q = PhysicsRayQueryParameters3D.new()
		_ray_q.collision_mask = Defs.L_COVER
	_ray_q.from = o
	_ray_q.to = o + d * (t_g + 1.0)
	var at := Time.get_ticks_usec()
	var hit3: Dictionary = cam.get_world_3d().direct_space_state.intersect_ray(_ray_q)
	_slow_part("pick ray", at)
	if not hit3.is_empty() and hit3.collider is Node:
		var owner_st := (hit3.collider as Node).get_parent() as Structure
		if owner_st and _pickable(owner_st):
			return owner_st
	# then the space a building takes up: a yard inside its fence, a net, a minefield
	var mid := o + d * ((t_top + t_g) * 0.5)
	# (+ PICK_SPILL: what's drawn of a building reaches past the radius its
	# footprint gives it, an aerial or a porch roof)
	var reach := Defs.flat(d * (t_g - t_top)).length() * 0.5 + 2.0 + PICK_SPILL
	var hits: Array = []  # [structure, entry, exit]
	var near_exit := INF
	var near_t := INF
	for st: Structure in world.structures_near(mid, reach):
		if not _pickable(st):
			continue
		var span := _ray_pick_box(st, o, d)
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


var _ray_q: PhysicsRayQueryParameters3D
const PICK_SPILL := 4.0


## Where the cursor's ray (from `o` along `d`) enters and leaves the box a
## building is picked by (Structure.pick_box: all of it that's drawn), or
## INF, INF if it misses. Without a model (no view) the footprint by height.
func _ray_pick_box(st: Structure, o: Vector3, d: Vector3) -> Vector2:
	if st.model == null or not st.is_inside_tree():
		return _ray_footprint(st, o, d)
	var box := st.pick_box()
	var inv := st.global_transform.affine_inverse()
	return _ray_aabb(inv * o, inv.basis * d, box)


## The same for the building's body: its footprint, by the height it stands.
func _ray_footprint(st: Structure, o: Vector3, d: Vector3) -> Vector2:
	var h: float = PICK_H.get(st.skind, st._vis_height())
	return _ray_box(o - st.position, d, st.yaw, st.foot + Vector2(0.4, 0.4), h + 0.3)


## Where a ray enters and leaves an axis-aligned box (slab test), as distances
## along `d`; INF, INF if it misses or the box is all behind it.
static func _ray_aabb(o: Vector3, d: Vector3, box: AABB) -> Vector2:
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
func _pickable(st: Structure) -> bool:
	# (and a bridge that's down or half built: a job for engineers, whoever's)
	return st.visible and not st.gone and (st.team >= 0 or st.skind == StructureKind.TOWN or (st.skind == StructureKind.BRIDGE and st.needs_work()))


## Where a ray (from `rel`, relative to a building's base) enters and leaves
## its box, or INF, INF if it misses: half extents `half` on the ground turned
## by `yaw`, from a little below the ground (a trench) up to `h`.
static func _ray_box(rel: Vector3, d: Vector3, yaw: float, half: Vector2, h: float) -> Vector2:
	var c := cos(yaw)
	var s := sin(yaw)
	# into the building's frame (the axes Defs.point_in_obb uses)
	var lo := Vector3(rel.x * c - rel.z * s, rel.y, rel.x * s + rel.z * c)
	var ld := Vector3(d.x * c - d.z * s, d.y, d.x * s + d.z * c)
	return _ray_aabb(lo, ld, AABB(Vector3(-half.x, -1.0, -half.y), Vector3(half.x * 2.0, h + 1.0, half.y * 2.0)))


func _click_select(screen: Vector2, add: bool, dbl: bool) -> void:
	var e := pick(screen)
	var es := e as Soldier
	if es and is_mine(es) and alt_held() and es.life == Soldier.Life.ALIVE:
		select_unit(es)
		return
	if not add:
		clear_selection()
	if e == null:
		return
	sel_unit = 0
	if es and is_mine(es) and es.sid != 0:
		if dbl:
			var kind_sids := _same_kind_on_screen(es)
			for sid: Variant in kind_sids:
				if not sid in sel_squads:
					sel_squads.append(sid)
		elif es.sid in sel_squads and add:
			sel_squads.erase(es.sid)
		elif not es.sid in sel_squads:
			sel_squads.append(es.sid)
		sel_structure = 0
		Sfx.ui("click")
	elif e is Vehicle and is_mine(e):
		if not e.eid in sel_vehicles:
			sel_vehicles.append(e.eid)
		sel_structure = 0
		Sfx.ui("click")
	elif e is Structure and (e.team == world.local_team or world.local_team < 0 or (e as Structure).skind == StructureKind.TOWN):
		sel_squads.clear()
		sel_vehicles.clear()
		sel_structure = e.eid
		Sfx.ui("click")
	elif world.hud:
		world.hud.inspect(e)


func _same_kind_on_screen(ref: Soldier) -> Array:
	var out := []
	var vs := get_viewport().get_visible_rect().size
	var kind := _squad_kind_of(ref.sid)
	for s in world.soldiers:
		if not is_mine(s) or s.sid == 0 or s.sid in out:
			continue
		if _squad_kind_of(s.sid) != kind:
			continue
		var sp := world.cam.cam.unproject_position(s.position)
		if sp.x >= 0 and sp.y >= 0 and sp.x <= vs.x and sp.y <= vs.y:
			out.append(s.sid)
	return out


func _squad_kind_of(sid: int) -> String:
	var types := []
	for s in world.soldiers:
		if s.sid == sid:
			types.append(s.utype)
	types.sort()
	return ",".join(types)


func _box_select(a: Vector2, b: Vector2, add: bool) -> void:
	var r := Rect2(a, Vector2.ZERO).expand(b)
	if not add:
		clear_selection()
	var cam := world.cam.cam
	for s in world.soldiers:
		if not is_mine(s) or s.sid == 0 or s.gone or s.life == Soldier.Life.HIDDEN or s.life == Soldier.Life.DEAD:
			continue
		if cam.is_position_behind(s.position):
			continue
		if r.has_point(cam.unproject_position(s.position + Vector3(0, 0.8, 0))) and not s.sid in sel_squads:
			sel_squads.append(s.sid)
	for v in world.vehicles:
		if not is_mine(v) or v.is_auto():
			continue
		if not cam.is_position_behind(v.position) and r.has_point(cam.unproject_position(v.position + Vector3(0, 1, 0))) and not v.eid in sel_vehicles:
			sel_vehicles.append(v.eid)
	if has_units():
		sel_structure = 0
		Sfx.ui("click")


# --- orders ------------------------------------------------------------------------------

func _begin_order(mb: InputEventMouseButton, left: bool) -> void:
	rmb = true
	rmb_left = left
	rmb_start = mb.position
	rmb_gp = world.cam.ground_point(mb.position)
	rmb_shift = with_shift(mb)
	rmb_ctrl = mb.ctrl_pressed
	_prev_t = 0.0


## Released: the drag (if any) sets which way the men face.
func _end_order(pos: Vector2) -> void:
	rmb = false
	var face := Vector3.ZERO
	var g2 := world.cam.ground_point(pos)
	if pos.distance_to(rmb_start) > 18.0 and Defs.flat(g2 - rmb_gp).length() > 1.5:
		face = Defs.flat(g2 - rmb_gp).normalized()
	var kind := order_mode
	if kind == "" and rmb_ctrl:
		kind = "assault"
	_order(rmb_start, rmb_shift, face, kind)
	if not rmb_shift:
		order_mode = ""


func drag_face() -> Vector3:
	if not rmb:
		return Vector3.ZERO
	var g2 := world.cam.ground_point(_mouse())
	if _mouse().distance_to(rmb_start) > 18.0 and Defs.flat(g2 - rmb_gp).length() > 1.5:
		return Defs.flat(g2 - rmb_gp).normalized()
	return Vector3.ZERO


func _order(screen: Vector2, shift: bool, face_in := Vector3.ZERO, kind := "") -> void:
	if not can_command():
		return
	var gp := world.cam.ground_point(screen)
	if sel_unit != 0:
		_unit_order(screen, gp, shift, face_in)
		return
	if not has_units():
		var st := world.entity(sel_structure) as Structure
		if st and st.team == world.local_team and Defs.BUILDINGS.get(st.skind, {}).has("produces"):
			world.send_cmd({"t": "rally", "building": sel_structure, "pos": gp})
			_marker(gp, Color(0.4, 1.0, 0.4))
		return
	if kind.begins_with("intent:"):
		# command by intent: the XO places them and carries it out (see Delegation)
		world.send_cmd({"t": "delegate", "intent": kind.trim_prefix("intent:"), "squads": sel_squads, "vehicles": sel_vehicles, "pos": gp, "face": face_in})
		_marker(gp, UiKit.ACCENT)
		Sfx.ui("click")
		return
	if kind == "rope":
		# transport helicopters hover over the spot and their men go down the ropes
		world.send_cmd({"t": "rope", "vehicles": sel_vehicles, "pos": gp})
		_marker(gp, Color(0.6, 0.9, 1.0))
		Sfx.ui("click")
		return
	var tgt := pick(screen)
	# (GDScript doesn't narrow a type on `is`: name each kind the target can be)
	var tst := tgt as Structure
	var tv := tgt as Vehicle
	var lt := world.local_team
	if tst and tst.skind == StructureKind.TOWN and tst.team != lt:
		# a town that isn't ours: go and take it - fight in if the enemy holds
		# it, then hold its ground until the flag is ours
		world.send_cmd({"t": "assault" if tst.team >= 0 else "defend", "squads": sel_squads, "vehicles": sel_vehicles, "pos": tst.zone_c})
		_marker(tst.zone_c, Color(1.0, 0.85, 0.3))
		Sfx.ui("click")
		return
	if tgt and tgt.is_hostile_to(lt) and tgt.seen_by_local():
		var ok := true
		var ts := tgt as Soldier
		if ts and ts.life != Soldier.Life.ALIVE and ts.life != Soldier.Life.DOWNED:
			ok = false
		if tst and tst.skind in [StructureKind.MINES]:
			ok = false
		if ok:
			world.send_cmd({"t": "attack", "squads": sel_squads, "vehicles": sel_vehicles, "target": tgt.eid})
			_marker(tgt.position, Color(1.0, 0.3, 0.25))
			Sfx.ui("click")
			return
	if tst and tst.skind == StructureKind.BRIDGE and tst.needs_work() and not sel_squads.is_empty():
		world.send_cmd({"t": "work", "squads": sel_squads, "target": tgt.eid})
		_marker(tgt.position, Color(1.0, 0.85, 0.3))
		Sfx.ui("click")
		return
	if Vantage.is_vantage(tgt) and not sel_squads.is_empty() and not tgt.is_hostile_to(lt):
		# a tower to climb (whoever's it is): men up it
		world.send_cmd({"t": "enter", "squads": sel_squads, "target": tgt.eid})
		_marker(Vantage.foot(tst), Color(0.6, 0.9, 1.0))
		Sfx.ui("click")
		return
	if tst and tst.team == lt and not sel_squads.is_empty():
		# (a dug trench that's been knocked about is still a trench to get
		# into: a click on it is a move into it, not a call for shovels)
		if tst.needs_work() and not (tst.skind == StructureKind.TRENCH and tst.built):
			world.send_cmd({"t": "work", "squads": sel_squads, "target": tgt.eid})
			_marker(tgt.position, Color(1.0, 0.85, 0.3))
			Sfx.ui("click")
			return
		if tst.skind in [StructureKind.TUNNEL, StructureKind.MG_NEST, StructureKind.WATCHTOWER]:
			world.send_cmd({"t": "enter", "squads": sel_squads, "target": tgt.eid})
			_marker(tgt.position, Color(0.6, 0.9, 1.0))
			Sfx.ui("click")
			return
		# a dugout's doorway (anywhere else on a trench is a place to move to)
		if tst.skind == StructureKind.TRENCH and TrenchNet.has_dugout(tst) and Defs.flat(world.cam.ground_point(screen) - TrenchNet.dugout_door(tst)).length() < 1.6:
			world.send_cmd({"t": "enter", "squads": sel_squads, "target": tst.eid})
			_marker(TrenchNet.dugout_door(tst), Color(0.6, 0.9, 1.0))
			Sfx.ui("click")
			return
	if tv and tv.team == lt and not sel_vehicles.is_empty() and sel_squads.is_empty():
		# a lift helicopter picks up one of our vehicles on its sling
		for id: Variant in sel_vehicles:
			var hv := world.entity(id) as Vehicle
			if hv and hv.base() == "lift_heli" and int(hv.vdef.get("sling", -1)) >= tv.weight() and not tv.is_heli() and not tv.is_boat() and tv != hv:
				world.send_cmd({"t": "sling", "vehicles": [hv.eid], "target": tv.eid})
				# Show the order just outside the load, where the hull cannot hide it.
				var hull: Vector3 = tv._hull_size()
				_marker(tv.position, Color(0.6, 0.9, 1.0), maxf(0.8, 0.56 * maxf(hull.x, hull.z)))
				Sfx.ui("click")
				return
	if tv and tv.team == lt and not sel_squads.is_empty() and tv.seats() > 0 and tv.health_frac() > 0.3 \
			and not (tv.is_heli() and tv.position.y - world.ground_y(tv.position) > 1.0) and not _has_engineers():
		world.send_cmd({"t": "board", "squads": sel_squads, "target": tv.eid})
		_marker(tv.position, Color(0.6, 0.9, 1.0))
		Sfx.ui("click")
		return
	if tv and tv.team == lt and not sel_squads.is_empty() and (tv.health_frac() < 0.99 or (tv.flags & Vehicle.F_TRACK) != 0):
		world.send_cmd({"t": "work", "squads": sel_squads, "target": tv.eid})
		_marker(tv.position, Color(1.0, 0.85, 0.3))
		return
	var c := Vector3.ZERO
	var n := 0
	for s: Variant in selected_soldiers():
		c += s.position
		n += 1
	for id: Variant in sel_vehicles:
		var v := world.entity(id)
		if v:
			c += v.position
			n += 1
	var face := face_in
	if n > 0:
		c /= n
		if face.length() < 0.1:
			face = Defs.flat(gp - c).normalized()
	var t := kind if kind != "" else "move"
	# "faced": the facing was dragged out, so the vehicles end up that way too
	world.send_cmd({"t": t, "squads": sel_squads, "vehicles": sel_vehicles, "pos": gp, "face": face, "mode": 1 if shift else 0,
		"faced": face_in.length() > 0.1})
	_marker(gp, {"assault": Color(1.0, 0.55, 0.3), "defend": Color(0.45, 0.75, 1.0)}.get(t, Color(0.5, 1.0, 0.5)))
	Sfx.ui("click")


## Orders for one hand-picked soldier: move (into the best cover there), attack,
## man a weapon, or (with abilities) throw.
func _unit_order(screen: Vector2, gp: Vector3, shift: bool, face: Vector3) -> void:
	var tgt := pick(screen)
	var lt := world.local_team
	if tgt and tgt.is_hostile_to(lt) and tgt.seen_by_local():
		world.send_cmd({"t": "unit", "soldier": sel_unit, "o": "attack", "target": tgt.eid})
		_marker(tgt.position, Color(1.0, 0.3, 0.25))
	elif tgt is Structure and ((tgt.team == lt and (tgt as Structure).is_mount()) or Vantage.is_vantage(tgt)):
		world.send_cmd({"t": "unit", "soldier": sel_unit, "o": "man", "target": tgt.eid})
		_marker(tgt.position, Color(0.6, 0.9, 1.0))
	else:
		world.send_cmd({"t": "unit", "soldier": sel_unit, "o": "move", "pos": gp, "face": face, "mode": 1 if shift else 0})
		_marker(gp, Color(0.5, 1.0, 0.5))
	Sfx.ui("click")


func order_at(gp: Vector3) -> void:
	if not can_command() or not has_units():
		return
	world.send_cmd({"t": "move", "squads": sel_squads, "vehicles": sel_vehicles, "pos": gp, "face": Vector3.ZERO, "mode": 0})
	_marker(gp, Color(0.5, 1.0, 0.5))


## Engineers in the selection (they'd rather repair a damaged vehicle than ride in it).
func _has_engineers() -> bool:
	for s: Variant in selected_soldiers():
		if s.udef.get("engineer", false):
			return true
	return false


## Is a troop helicopter with men aboard among the selection (one that could
## put them down its ropes)?
func selection_can_rope() -> bool:
	for id: Variant in sel_vehicles:
		var v := world.entity(id) as Vehicle
		if v and v.base() == "lift_heli" and not v.pax.is_empty():
			return true
	return false


func selection_has_arty() -> bool:
	for id: Variant in sel_vehicles:
		var v := world.entity(id) as Vehicle
		if v and v.vdef.has("art"):
			return true
	return false


func _use_ability() -> void:
	_use_ability_at(world.cam.ground_point(_mouse()), Vector3.INF)


## `to`: a fire mission dragged out into a line ends there (INF: clicked).
func _use_ability_at(gp: Vector3, to: Vector3) -> void:
	if ability == "blow_bridge" or ability == "rig_bridge":
		var br := bridge_at(gp)
		if br == null or (ability == "rig_bridge" and br.armed_for(world.local_team)):
			Sfx.ui("error")
			return  # (still choosing: a click off any bridge doesn't spend the order)
		if br.armed_for(world.local_team):
			# (rigged already: the word to fire it)
			world.send_cmd({"t": "detonate", "target": br.eid})
		else:
			world.send_cmd({"t": "demolish", "squads": sel_squads, "target": br.eid, "hold": ability == "rig_bridge"})
		_marker(br.position, Color(1.0, 0.45, 0.2))
		Sfx.ui("click")
		ability = ""
		return
	var round_kind := ability.get_slice("_", 1)  # he, smoke or illum
	var fm := fm_command(gp, to)
	match ability:
		"mortar_he", "mortar_smoke", "mortar_illum":
			fm.merge({"squads": sel_squads, "kind": round_kind})
			world.send_cmd(fm)
		"pit_he", "pit_smoke", "pit_illum":
			fm.merge({"building": sel_structure, "kind": round_kind})
			world.send_cmd(fm)
		"arty_he":
			fm.merge({"vehicles": sel_vehicles, "kind": "he"})
			world.send_cmd(fm)
		"support":
			pass
		_:
			if sel_unit != 0:
				world.send_cmd({"t": "unit", "soldier": sel_unit, "o": "throw", "pos": gp, "kind": ability})
			else:
				world.send_cmd({"t": "throw", "squads": sel_squads, "pos": gp, "kind": ability})
	_marker(gp, Color(0.85, 0.85, 0.85) if round_kind in ["smoke", "illum"] else Color(1.0, 0.6, 0.2))
	Sfx.ui("click")
	ability = ""


## The standing bridge whose deck is under a point on the ground, if any (one
## engineers could blow).
func bridge_at(gp: Vector3) -> Structure:
	for st: Variant in world.structures_near(gp, 40.0):
		if st is Structure and st.can_demolish() and st.box_dist(gp) < 1.5:
			return st
	return null


## Can the selection blow a bridge (has it engineers)?
func selection_can_demolish() -> bool:
	return not sel_squads.is_empty() and _has_engineers()


func selection_has_mortar() -> bool:
	return has_mortar(selected_soldiers())


static func has_mortar(soldiers: Array) -> bool:
	for s: Soldier in soldiers:
		if int(s.udef.get("mortar", 0)) > 0 and s.life == Soldier.Life.ALIVE:
			return true
	return false


func _clear_line() -> void:
	line_items.clear()
	for g: Variant in _line_ghosts:
		g.visible = false


## Click-and-drag a line of walls / trenches / wire / tank traps.
func _update_line(gp: Vector3) -> void:
	var def: Dictionary = Defs.BUILDINGS[place_kind]
	line_items.clear()
	var lay := line_layout(place_kind, place_a, gp, not alt_held())
	if lay.is_empty():
		for g: Variant in _line_ghosts:
			g.visible = false
		ghost.visible = true
		return
	ghost.visible = false
	var n := lay.size()
	var cost := int(def.cost)
	var info: Dictionary = world.team_info[world.local_team] if world.local_team >= 0 else {}
	var budget := int(info.get("supply", 0))
	var h: float = {"concrete_wall": 2.6, "hesco": 1.37, "barricade": 1.2}.get(place_kind, 1.0)
	while _line_ghosts.size() < n:
		var g := MeshInstance3D.new()
		g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		world.add_child(g)
		_line_ghosts.append(g)
	for i in _line_ghosts.size():
		var g: MeshInstance3D = _line_ghosts[i]
		if i >= n:
			g.visible = false
			continue
		var p: Vector3 = lay[i][0]
		var y: float = lay[i][1]
		var ln: float = lay[i][2]
		var ok := world.placement_error(world.local_team, place_kind, p, y) == "" and budget >= cost
		if ok:
			budget -= cost
		line_items.append([p, y, ok, ln])
		g.visible = true
		g.mesh = Res.box(Vector3(ln + (1.2 if place_kind == "trench" else 0.0), h, def.size.y if place_kind != "trench" else 1.44))
		g.position = p + Vector3(0, h * 0.5, 0)
		g.rotation.y = y
		g.material_override = Res.mat(Color(0.3, 1.0, 0.4, 0.35) if ok else Color(1.0, 0.3, 0.25, 0.35), 0.5, 0.0, true)
	var good := 0
	for it: Variant in line_items:
		if it[2]:
			good += 1
	ghost_err = "" if good > 0 else "Can't build any of these here."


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


func _confirm_line(keep: bool) -> void:
	var items := []
	for it: Variant in line_items:
		if it[2]:
			items.append([it[0], it[1], it[3]] if place_kind == "trench" else [it[0], it[1]])
	if items.is_empty():
		if world.hud:
			world.hud.flash(ghost_err if ghost_err != "" else "Can't build there.")
		return
	world.send_cmd({"t": "build_many", "kind": place_kind, "items": items, "squads": sel_squads})
	Sfx.ui("click")
	if not keep:
		cancel_modes()


static var _grid_material: ShaderMaterial


func start_place(kind: String) -> void:
	if not can_command():
		return
	cancel_modes()
	place_kind = kind
	_bridge_cell = Vector2i(1 << 30, 0)
	var def: Dictionary = Defs.BUILDINGS[kind]
	var s: Vector2 = def.size
	var h := 3.0
	if kind in ["sandbags", "trench", "wire", "mines", "tank_trap", "tunnel"]:
		h = 1.0
	elif kind in ["hesco", "barricade", "ammo_cache"]:
		h = 1.3
	ghost = MeshInstance3D.new()
	ghost.mesh = Res.box(Vector3(s.x, h, s.y))
	ghost.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	world.add_child(ghost)
	var arrow := MeshInstance3D.new()
	arrow.mesh = Res.box(Vector3(0.3, 0.1, 1.5))
	arrow.material_override = Res.mat(Color(1, 1, 1, 0.7), 0.5, 0.0, true)
	arrow.position = Vector3(0, -h * 0.5 + 0.1, -s.y * 0.5 - 1.0)
	ghost.add_child(arrow)
	_prepare_grid()
	build_grid.show()


## Instance the placement shader during loading so the first click only
## has to reveal it. Reuse the same grid for subsequent orders.
func _prepare_grid() -> void:
	if build_grid:
		return
	build_grid = MeshInstance3D.new()
	build_grid.hide()
	build_grid.mesh = Res.plane(34.0)
	if _grid_material == null:
		_grid_material = ShaderMaterial.new()
		_grid_material.shader = Shader.new()
		_grid_material.shader.code = GRID_SHADER
	build_grid.material_override = _grid_material
	build_grid.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	world.add_child(build_grid)


## (placing a field bridge) The bridge laid across the water under the cursor
## the shortest way, square across the stream: the ghost stretched from bank
## to bank, and where its middle is (what's sent). Worked out again only when
## the cursor moves a metre.
func _bridge_ghost(gp: Vector3) -> Vector3:
	var cell := Vector2i(roundi(gp.x), roundi(gp.z))
	if cell != _bridge_cell:
		_bridge_cell = cell
		var y := BuildSites.field_bridge_yaw(world, gp)
		if y != INF:
			place_yaw = y
		_bridge_span = BuildSites.field_bridge_span(world, gp, place_yaw)
	if _bridge_span.is_empty():
		ghost.scale = Vector3.ONE
		return gp
	ghost.scale = Vector3(1.0, 1.0, float(_bridge_span[1]) / (Defs.BUILDINGS.field_bridge.size as Vector2).y)
	return _bridge_span[0]


var _bridge_cell := Vector2i(1 << 30, 0)
var _bridge_span: Array = []


## (placing a stone ford) Snapped to the ford nearest the cursor, square
## across the stream and stretched from bank to bank.
func _ford_ghost(gp: Vector3) -> Vector3:
	var sf := BuildSites.stone_ford_at(world, gp)
	if sf.is_empty():
		ghost.scale = Vector3.ONE
		return gp
	place_yaw = sf[1]
	ghost.scale = Vector3(1.0, 1.0, float(sf[2]) / (Defs.BUILDINGS.stone_ford.size as Vector2).y)
	return sf[0]


func _confirm_place(keep: bool) -> void:
	if ghost_err != "":
		if world.hud:
			world.hud.flash(ghost_err)
		return
	var gp: Vector3 = ghost.position
	gp.y = 0.0
	world.send_cmd({"t": "build", "kind": place_kind, "pos": gp, "yaw": place_yaw, "squads": sel_squads})
	Sfx.ui("click")
	if not (keep or place_kind in LINE_KINDS and shift_held()):
		cancel_modes()


func _marker(p: Vector3, c: Color, radius := 0.8) -> void:
	var m := MeshInstance3D.new()
	m.mesh = Res.torus(radius - 0.2, radius)
	var mm := StandardMaterial3D.new()
	mm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mm.albedo_color = c
	m.material_override = mm
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	world.add_child(m)
	var surface := world.ground_y(p)
	if world.water and world.water.wet_at(p):
		surface = maxf(surface, WaterMap.LEVEL)
	m.position = Vector3(p.x, surface + 0.1, p.z)
	_markers.append([m, 0.0])


# --- per frame ----------------------------------------------------------------------------

func _process(dt: float) -> void:
	var t0 := Time.get_ticks_usec()
	_view_process(dt)
	if world:
		world.vp("input", t0)


## Photo mode puts the commander's hands down (on) and back (off): no clicks
## or keys reach the battle meanwhile, a drag in hand is dropped, and what
## marks the selection and a building being placed is off the field. The
## selection, the groups and an order being lined up are kept for after.
var _suspended := []  # [processing, taking input, [helper, was visible]...]


func suspend(on: bool) -> void:
	if on == (not _suspended.is_empty()):
		return
	if on:
		_suspended = [is_processing(), is_processing_unhandled_input(), []]
		set_process(false)
		set_process_unhandled_input(false)
		lmb = false
		dragging = false
		rmb = false
		rmb_left = false
		place_drag = false
		ab_drag = false
		pinging = false
		sketching = false
		sketch_pts = PackedVector3Array()
		for m: Variant in _markers:
			if is_instance_valid(m[0]):
				m[0].queue_free()
		_markers.clear()
		for s in _marked_soldiers:
			if is_instance_valid(s):
				s.selected = false
		_marked_soldiers.clear()
		for v in world.vehicles:
			v.selected = false
		var helpers: Array = _line_ghosts.duplicate()
		helpers.append_array([ghost, build_grid])
		for h: Variant in helpers:
			if is_instance_valid(h):
				_suspended[2].append([h, h.visible])
				h.visible = false
		return
	set_process(bool(_suspended[0]))
	set_process_unhandled_input(bool(_suspended[1]))
	for hv: Variant in _suspended[2]:
		if is_instance_valid(hv[0]):
			hv[0].visible = bool(hv[1])
	_suspended = []


func _tab_up() -> void:
	if _tab_down < 0:
		return
	_tab_down = -1
	if not world.hud:
		return
	if _tab_peek:
		world.hud.peek_stats(false)
	else:
		world.hud.toggle_tactical()


## FL_DEBUG_INPUT: a part of the frame's input work over 8 ms is printed (the
## MacBook showed 37-54 ms "input" frames now and then).
static var _debug_parts := OS.has_environment("FL_DEBUG_INPUT")


func _slow_part(what: String, since: int) -> void:
	if _debug_parts and Time.get_ticks_usec() - since > 8000:
		print("INPUT slow %s %.1f ms at %.1f s" % [what, (Time.get_ticks_usec() - since) / 1000.0, Time.get_ticks_msec() / 1000.0])


func _view_process(dt: float) -> void:
	if _tab_down >= 0:
		if not Keys.held("tactical"):
			_tab_up()  # let go while we weren't looking (the window lost focus)
		elif not _tab_peek and Time.get_ticks_msec() - _tab_down >= TAB_HOLD_MS and world.hud:
			_tab_peek = true
			world.hud.peek_stats(true)
	# a ping or a sketch let go of over a panel: the release never reached us
	if debug_mouse.x < 0.0:
		if pinging and _ping_by_key:
			# started by the ping key: let go of it to send
			if not Keys.held("ping"):
				_end_ping()
		elif pinging and not Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
			_end_ping()
		if sketching and not Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT):
			_end_sketch()
	var at := Time.get_ticks_usec()
	_update_selection()
	_slow_part("selection", at)
	_prev_t -= dt
	if _prev_t <= 0.0:
		_prev_t = 0.05
		at = Time.get_ticks_usec()
		_update_preview()
		_slow_part("preview", at)
	at = Time.get_ticks_usec()
	for v in world.vehicles:
		v.selected = v.eid in sel_vehicles
	_slow_part("vehicles marked", at)
	if place_kind != "" and ghost:
		var gp := world.cam.ground_point(_mouse())
		gp = TrenchNet.snap_pos(gp) if place_drag else TrenchNet.snap_foot(gp, place_kind, place_yaw)
		if place_kind == "field_bridge":
			gp = _bridge_ghost(gp)
		elif place_kind == "stone_ford":
			gp = _ford_ghost(gp)
		gp.y = world.terrain.landform.height(gp)
		if build_grid:
			build_grid.position = Vector3(round(gp.x), gp.y + 0.04, round(gp.z))
		var h: float = Res.box_size(ghost.mesh).y
		ghost.position = gp + Vector3(0, h * 0.5, 0)
		ghost.rotation.y = place_yaw
		ghost_err = world.placement_error(world.local_team, place_kind, gp, place_yaw)
		var cost := int(Defs.BUILDINGS[place_kind].cost)
		var info: Dictionary = world.team_info[world.local_team] if world.local_team >= 0 else {}
		if ghost_err == "" and int(info.get("supply", 0)) < cost:
			ghost_err = "Not enough supply (%d needed)." % cost
		ghost.material_override = Res.mat(Color(0.3, 1.0, 0.4, 0.35) if ghost_err == "" else Color(1.0, 0.3, 0.25, 0.35), 0.5, 0.0, true)
		if place_drag:
			_update_line(gp)
	_hover_t -= dt
	if _hover_t <= 0.0:
		_hover_t = 0.1
		at = Time.get_ticks_usec()
		hover = pick(_mouse())
		_slow_part("hover pick", at)
	for i in range(_markers.size() - 1, -1, -1):
		var m: Array = _markers[i]
		m[1] += dt
		var mi: MeshInstance3D = m[0]
		mi.scale = Vector3.ONE * (1.0 + m[1] * 1.5)
		(mi.material_override as StandardMaterial3D).albedo_color.a = clampf(1.0 - m[1] / 0.7, 0.0, 1.0)
		if m[1] > 0.7:
			mi.queue_free()
			_markers.remove_at(i)



## Where the selection would end up if ordered at the cursor, each man snapped
## to cover the way the server will do it. The HUD draws these as cover pips.
func _update_preview() -> void:
	preview.clear()
	_vehicle_preview()
	if not can_command() or place_kind != "" or ability != "" or pinging or sketching or world.terrain == null or world.cam == null:
		return
	if not Settings.get_v("cover_preview") and not rmb:
		return
	if sel_squads.is_empty() and sel_unit == 0:
		return
	var screen := rmb_start if rmb else _mouse()
	var gp := world.cam.ground_point(screen)
	var h := pick(screen)
	if h and (h.is_hostile_to(world.local_team) or h is Vehicle):
		return
	var hs := h as Structure
	if hs and ((hs.needs_work() and not (hs.skind == StructureKind.TRENCH and hs.built)) or hs.skind in [StructureKind.TUNNEL, StructureKind.MG_NEST, StructureKind.HMG_NEST, StructureKind.WATCHTOWER, StructureKind.BUNKER, StructureKind.MORTAR_PIT, StructureKind.AT_POST] or Vantage.is_vantage(h)):
		return
	var mems := selected_soldiers()
	var c := Vector3.ZERO
	var counts := {}
	for s: Variant in mems:
		if s.life != Soldier.Life.ALIVE:
			continue
		c += s.position
		counts[s.sid] = int(counts.get(s.sid, 0)) + 1
	var total := 0
	for k: Variant in counts:
		total += int(counts[k])
	if total == 0:
		return
	c /= total
	var face := drag_face()
	if face.length() < 0.1:
		face = Defs.flat(gp - c).normalized() if Defs.flat(gp - c).length() > 1.0 else Vector3.FORWARD
	preview_face = face
	if sel_unit != 0:
		var thr := gp + face * 40.0
		preview.append(world.terrain.best_spot_near(gp, 2.0, thr, []))
		return
	var side := face.cross(Vector3.UP).normalized()
	var n := sel_squads.size()
	for i in n:
		var cnt := int(counts.get(sel_squads[i], 0))
		if cnt == 0:
			continue
		var p: Vector3 = gp + side * (i - (n - 1) / 2.0) * 13.0
		# into a trench: its fire step, as Squad.order_move / order_defend place them
		var dug: Array = TrenchSpots.trench_spots(world, p, face, cnt) if order_mode == "defend" else TrenchSpots.trench_spots_at(world, p, face, cnt)
		for q: Vector3 in dug:
			preview.append([q, 2, {"trench": true}])
		if dug.size() < cnt:
			for sl: Variant in world.terrain.slots(p, face, cnt - dug.size(), order_mode == "defend"):
				preview.append(sl)


## While an order's facing is dragged out for vehicles: the spot each will
## stop on (as World.execute_cmd lays them out), and whether it will drive
## in nose first, back in or just turn where it is. The route isn't known
## here, so it's judged on the straight line; the host judges it on the
## route, which mostly agrees.
func _vehicle_preview() -> void:
	veh_preview.clear()
	if not rmb or sel_vehicles.is_empty() or sel_unit != 0 or not can_command() or order_mode.begins_with("intent:") or order_mode == "rope":
		return
	var face := drag_face()
	if face.length() < 0.1:
		return
	var h := pick(rmb_start)
	if h and (h.is_hostile_to(world.local_team) or h is Vehicle):
		return
	var gp := world.cam.ground_point(rmb_start)
	var yaw := Defs.yaw_of(face)
	var side := face.cross(Vector3.UP).normalized()
	var m := sel_vehicles.size()
	var back := 6.0 if not sel_squads.is_empty() else 0.0
	for i in m:
		var v := world.entity(sel_vehicles[i]) as Vehicle
		if v == null or v.gone or v.is_air() or v.is_boat() or v.base() in ["supply", "uav"]:
			continue
		var spot: Vector3 = gp + side * (i - (m - 1) / 2.0) * 9.0 - face * back
		spot.y = world.ground_y(spot)
		var mp := v.motion_profile()
		var armour := clampf(float(v.vdef.get("armor", 0)) / 3.0, 0.25, 1.0)
		var mode := VehicleApproach.choose(v.position, v.rotation.y, PackedVector3Array([spot]), yaw, v.is_tracked(),
			float(mp.hull_turn) * 0.75, float(v.vdef.speed), float((mp.handling as Array)[3]), armour)
		veh_preview.append([v, spot, yaw, mode])


func _update_selection() -> void:
	var live := {}
	if not sel_squads.is_empty():
		for s in world.soldiers:
			if s.sid != 0 and s.sid in sel_squads and is_mine(s) and s.life != Soldier.Life.DEAD:
				live[s.sid] = true
	for i in range(sel_squads.size() - 1, -1, -1):
		if not live.has(sel_squads[i]):
			sel_squads.remove_at(i)
	for i in range(sel_vehicles.size() - 1, -1, -1):
		if not is_mine(world.entity(sel_vehicles[i])):
			sel_vehicles.remove_at(i)
	if sel_structure != 0 and world.entity(sel_structure) == null:
		sel_structure = 0
	if sel_unit != 0:
		var su := world.entity(sel_unit) as Soldier
		if su == null or su.life != Soldier.Life.ALIVE or not is_mine(su):
			sel_unit = 0
	# Clearing an empty selection need only visit the men marked last frame.
	for s in _marked_soldiers:
		if is_instance_valid(s):
			s.selected = false
	_marked_soldiers.clear()
	if not sel_squads.is_empty():
		for s in world.soldiers:
			if (s.sid != 0 and s.sid in sel_squads and is_mine(s)) or (sel_unit != 0 and s.eid == sel_unit):
				s.selected = true
				_marked_soldiers.append(s)
	elif sel_unit != 0:
		var s: Soldier = world.entity(sel_unit)
		s.selected = true
		_marked_soldiers.append(s)
