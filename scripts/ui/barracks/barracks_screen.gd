class_name BarracksScreen
extends Control
## Where a player kits out his soldier before he goes in: the barracks
## (`BarracksRoom`) over the whole screen, his rifle on the bench and himself
## beside it, the slots of `Loadout` down the left, what goes in the one he's
## on along the foot, and what it all comes to on the right.
##
## He goes in from here too: out of the door of a Barracks he's built, or by
## parachute over the spot the cursor was on when he opened it (in Trench
## Assault, into his own trench). The battle goes on meanwhile, but isn't
## drawn: nothing of it shows, and the room has the graphics card to itself.
##
## Keys: up and down for the slot, left and right for what goes in it, Enter
## to go in, Esc or the drop key again to leave. All of it works with clicks
## alone.

const LEFT := 56.0
const ROW := Vector2(300.0, 58.0)
const TILE := Vector2(212.0, 92.0)
const GAP := 10.0
const SIDE_W := 320.0
const LEAST_W := 1360.0  # the page is laid out at least this wide
const FADE := 0.22  # s, in from black
const OUT := 0.16  # s to black as he leaves, and as long again to the battle
const HELD := 1.5  # s, the longest the black waits for the battle to be ready
const WARM_FRAMES := 4  # drawn ahead, behind the loading screen
const LAYER := 7  # over all that's on the glass on foot too (PilotHud)

var hud: Hud
var world: World
var room: BarracksRoom
var team := 0
var rifle := ""
var kit := PackedInt32Array()
var slot := 0
var over := Vector3.INF  # the ground under the cursor as it opened: where he'd come down
var _stage: SubViewportContainer
var _view: SubViewport
var _row_y := ROW.y  # how tall a slot in the list is on this screen
var _rows: Array[Button] = []
var _tiles: Array[Button] = []
var _page: Control
var _marks: Control
var _name: Label
var _text: Label
var _bars: Control
var _shown_bars := PackedFloat32Array()
var _jump: Button
var _walk: Button
var _t := 0.0
var _leaving := -1.0  # s since he left (under 0: he hasn't)
var _held := 0.0  # s the black has waited
var _going := false  # into a body of his own, not back to the map
var _drew_battle := true


## The screen, made the first time it's wanted, over everything on `on`.
static func create(on: Hud) -> BarracksScreen:
	var b := BarracksScreen.new()
	b.hud = on
	b.world = on.world
	b.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	b.hide()
	# (on a sheet of its own: nothing of the battle's shows over it or its black)
	var sheet := CanvasLayer.new()
	sheet.layer = LAYER
	on.add_child(sheet)
	sheet.add_child(b)
	return b


func _ready() -> void:
	theme = UiKit.theme()
	mouse_filter = Control.MOUSE_FILTER_STOP
	var black := ColorRect.new()
	black.color = Color.BLACK
	black.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	black.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(black)
	_stage = SubViewportContainer.new()
	_stage.stretch = true
	_stage.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_stage.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_stage)
	_view = SubViewport.new()
	_view.own_world_3d = true
	_view.gui_disable_input = true
	_view.mesh_lod_threshold = 0.5
	_view.positional_shadow_atlas_size = 4096
	_view.render_target_update_mode = SubViewport.UPDATE_DISABLED
	_stage.add_child(_view)
	_page = Control.new()
	_page.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_page)
	_marks = Control.new()
	_marks.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_marks.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_marks.draw.connect(_draw_marks)
	_page.add_child(_marks)
	for i in Loadout.SLOTS.size():
		var b := _bare_button(ROW)
		b.pressed.connect(func() -> void: choose_slot(i))
		b.draw.connect(func() -> void: _draw_row(b, i))
		_rows.append(b)
	_name = UiKit.label("", 24, UiKit.TEXT, 600)
	_name.add_theme_font_override("font", UiKit.cond(700, 1))
	_page.add_child(_name)
	_text = UiKit.label("", 14, UiKit.DIM)
	_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_page.add_child(_text)
	_bars = Control.new()
	_bars.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bars.draw.connect(_draw_bars)
	_page.add_child(_bars)
	_walk = UiKit.primary_button("Walk out", SIDE_W, 46.0, 16)
	_walk.pressed.connect(go_in.bind(true))
	_page.add_child(_walk)
	_jump = UiKit.primary_button("Parachute in", SIDE_W, 46.0, 16)
	_jump.pressed.connect(go_in.bind(false))
	_page.add_child(_jump)
	var back := UiKit.button("Back", "quiet", 70.0, 30.0)
	back.name = "Back"
	back.pressed.connect(close)
	_page.add_child(back)
	back.position = Vector2(LEFT - 4.0, 28.0)
	resized.connect(_lay_out)


func _bare_button(s: Vector2) -> Button:
	var b := Button.new()
	b.focus_mode = Control.FOCUS_NONE
	b.size = s
	for st: String in ["normal", "hover", "pressed", "hover_pressed", "disabled", "focus"]:
		b.add_theme_stylebox_override(st, StyleBoxEmpty.new())
	_page.add_child(b)
	return b


## The room built and drawn a few frames where nobody sees it, behind a
## battle's loading screen (World._view_warm_up): drawn first as he opened it,
## a Mac stopped for twenty seconds to compile what it's drawn with.
func prepare() -> void:
	_furnish(maxi(world.local_team, 0))
	_stage.stretch = false  # (it sizes the picture to the screen: this one's nobody's to see)
	_view.size = Vector2i(480, 270)
	_view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	var from := Engine.get_frames_drawn()
	while Engine.get_frames_drawn() - from < WARM_FRAMES:
		await get_tree().process_frame
		if not is_inside_tree() or visible:
			return
	_rest()


## The room, with his rifle and himself in it as he last left them.
func _furnish(side: int) -> void:
	team = side
	rifle = Loadout.rifle_of(team)
	kit = Loadout.saved(team)
	if room == null:
		room = BarracksRoom.new()
		room.world = world
		_view.add_child(room)
	_stage.stretch = true
	room.process_mode = Node.PROCESS_MODE_INHERIT
	room.camera.make_current()
	room.show_rifle(team, kit)
	room.show_man(team, kit)
	# (smoothed as the battle is: another way would be every shader over again.
	# It's drawn larger than it's shown instead, small as the room is)
	var battle := get_viewport()
	_view.msaa_3d = battle.msaa_3d
	_view.use_taa = battle.use_taa
	_view.screen_space_aa = Viewport.SCREEN_SPACE_AA_SMAA
	_view.scaling_3d_scale = clampf(1800.0 / maxf(battle.get_visible_rect().size.y, 1.0), 1.0, 1.5) if battle.msaa_3d == Viewport.MSAA_DISABLED else 1.0


## Neither drawn nor moving, till he's next in it.
func _rest() -> void:
	_view.render_target_update_mode = SubViewport.UPDATE_DISABLED
	room.process_mode = Node.PROCESS_MODE_DISABLED


## Into the barracks: he'll come down over `at` if he jumps.
func open(at: Vector3) -> void:
	_furnish(maxi(world.local_team, 0))
	over = at
	_t = 0.0
	_leaving = -1.0
	_held = 0.0
	_going = false
	modulate.a = 1.0
	mouse_filter = Control.MOUSE_FILTER_STOP
	_page.show()
	_shown_bars.clear()
	show()
	_view.render_target_update_mode = SubViewport.UPDATE_WHEN_VISIBLE
	# (what's behind it can't be seen: the card draws the room alone)
	_drew_battle = not get_viewport().disable_3d
	get_viewport().disable_3d = true
	choose_slot(0, true)
	Sfx.ui("ui_whoosh", -8.0)


## Out of it: down to black, and the battle up out of the black. It's drawn
## and played again from the moment he leaves.
func close() -> void:
	if not open_now():
		return
	_leaving = 0.0
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	Sfx.ui("click")


## Is he in it? (Not once he's left, though the black may still be lifting.)
func open_now() -> bool:
	return visible and _leaving < 0.0


func _leave(dt: float) -> void:
	var was := _leaving
	if was >= OUT and _held < HELD and not _ready_out_there():
		_held += dt
		world.soldier_view.hurry = true  # (under the black a long frame isn't seen)
		return
	world.soldier_view.hurry = false
	if was >= OUT and was < OUT + 0.05 and OS.has_environment("FL_DEBUG_PILOT"):
		print("BARRACKS black held %.2f s" % _held)
	_leaving += minf(dt, 0.05)  # (the battle's first frame back can be a long one: not all of it black)
	_stage.modulate.a = clampf(1.0 - _leaving / OUT, 0.0, 1.0)
	_page.modulate.a = _stage.modulate.a
	if was < OUT and _leaving >= OUT:
		_page.hide()
		_rest()
		get_viewport().disable_3d = not _drew_battle
	elif _leaving >= OUT:
		modulate.a = clampf(2.0 - _leaving / OUT, 0.0, 1.0)
		if modulate.a <= 0.0:
			hide()


## Is what he'll see as the black lifts all there: he in his own boots, and
## each man near him the soldier he is, not the plain figure that stands in for
## him from afar till his own is made (a few frames a man, and only in sight)?
func _ready_out_there() -> bool:
	if _going and world.pilot.cview.s == null:
		return false
	if _held < 0.05:
		return false  # (they've not been looked at from there yet)
	var eye := get_viewport().get_camera_3d()
	if eye == null:
		return true
	for man: Soldier in world.soldiers:
		if is_instance_valid(man) and man.model == null and man.visible and man.position.distance_squared_to(eye.global_position) < 3600.0 and eye.is_position_in_frustum(man.position + Vector3.UP):
			return false
	return true


func _exit_tree() -> void:
	if visible and get_viewport() != null and _leaving < OUT:
		get_viewport().disable_3d = not _drew_battle


# --- choosing -----------------------------------------------------------------

func choose_slot(i: int, quiet := false) -> void:
	slot = wrapi(i, 0, Loadout.SLOTS.size())
	for b in _tiles:
		b.hide()  # (gone at the end of the frame, and not to be drawn again before)
		b.queue_free()
	_tiles.clear()
	var from := Loadout.choices(rifle, Loadout.SLOTS[slot], kit)
	for n in from.size():
		var b := _bare_button(TILE)
		b.pressed.connect(func() -> void: choose(n))
		b.draw.connect(func() -> void: _draw_tile(b, n))
		_tiles.append(b)
	room.look_at_slot(Loadout.SLOTS[slot])
	_lay_out()
	_tell()
	if not quiet:
		Sfx.ui("ui_tick")


## The same by the slot's name in Loadout.SLOTS (test_hooks.gd, which can't
## name Loadout: it's compiled before the menu, and would bring the game with it).
func choose_named(what: String) -> void:
	choose_slot(Loadout.SLOTS.find(what))


## Puts choice `n` in the slot he's on.
func choose(n: int) -> void:
	var from := Loadout.choices(rifle, Loadout.SLOTS[slot], kit)
	n = clampi(n, 0, from.size() - 1)
	if kit[slot] == n:
		return
	kit[slot] = n
	if Loadout.SLOTS[slot] == "weapon":
		for i in range(1, Loadout.RIFLE_SLOTS):
			kit[i] = 0  # (what hung on the other doesn't fit this one)
	Loadout.keep(team, kit)
	if slot < Loadout.RIFLE_SLOTS:
		room.show_rifle(team, kit)
	else:
		room.show_man(team, kit)
	_tell()
	Sfx.ui("click")


func _tell() -> void:
	var it := Loadout.pick(rifle, kit, Loadout.SLOTS[slot])
	_name.text = String(it.name).to_upper()
	_text.text = String(it.text)
	for b in _rows + _tiles:
		b.queue_redraw()


# --- going in -----------------------------------------------------------------

## The Barracks of his nearest to where he was looking, or null.
func door() -> Structure:
	var best: Structure = null
	for st in world.owned_structures:
		if Pilot.can_leave_by(st, team) and (best == null or st.global_position.distance_squared_to(over) < best.global_position.distance_squared_to(over)):
			best = st
	return best


## Seconds before another can go in.
func wait() -> float:
	var trench := HudTrench.state(world)
	if not trench.is_empty():
		return maxf(0.0, float((trench.wait as Dictionary).get(world.local_peer, 0.0)) - world.time)
	return maxf(0.0, world.pilot.lost_here + CommanderBody.COOLDOWN - world.time)


func go_in(walking: bool) -> void:
	if not open_now():
		return
	if wait() > 0.0:
		Sfx.ui("ui_tick")
		return
	var order := {"t": "drop", "pos": over, "kit": kit}
	var by := door() if walking else null
	if by != null:
		order["from"] = by.eid
	world.send_cmd(order)
	close()
	_going = true
	if by != null:
		Sfx.ui("door", -6.0)


func _input(ev: InputEvent) -> void:
	if not open_now() or not ev is InputEventKey:
		return
	# (none of them is an order to the battle behind)
	get_viewport().set_input_as_handled()
	if not ev.is_pressed():
		return
	var key := (ev as InputEventKey).keycode
	match key:
		KEY_UP, KEY_W:
			choose_slot(slot - 1)
		KEY_DOWN, KEY_S:
			choose_slot(slot + 1)
		KEY_LEFT, KEY_A:
			choose(kit[slot] - 1)
		KEY_RIGHT, KEY_D:
			choose(kit[slot] + 1)
		_:
			if ev.is_echo():
				return
			if key == KEY_ESCAPE or Keys.is_event(ev, "commander_drop"):
				close()
			elif key in [KEY_ENTER, KEY_KP_ENTER, KEY_SPACE]:
				go_in(_walk.visible)


# --- the page -----------------------------------------------------------------

func _process(dt: float) -> void:
	if not visible:
		return
	if _leaving >= 0.0:
		_leave(dt)
		return
	_t += dt
	_stage.modulate.a = clampf(_t / FADE, 0.0, 1.0)
	_page.modulate.a = 1.0
	var trench := not HudTrench.state(world).is_empty()
	var way := not trench and door() != null
	if _walk.visible != way or _t <= dt * 1.5:
		_walk.visible = way
		_lay_out()
	var left := wait()
	_jump.disabled = left > 0.0
	_walk.disabled = left > 0.0
	_jump.text = "READY IN %d" % ceili(left) if left > 0.0 else ("DROP IN" if trench else "PARACHUTE IN")
	_walk.text = "READY IN %d" % ceili(left) if left > 0.0 else "WALK OUT"
	var want := Loadout.bars(rifle, kit)
	if _shown_bars.size() != want.size():
		_shown_bars.resize(want.size())
		for i in want.size():
			_shown_bars[i] = want[i][1]
	for i in want.size():
		_shown_bars[i] = lerpf(_shown_bars[i], want[i][1], 1.0 - exp(-dt * 12.0))
	_bars.queue_redraw()
	_marks.queue_redraw()


func _lay_out() -> void:
	if _rows.is_empty():
		return
	# (never narrower than its columns and four choices need: drawn smaller instead)
	var fit := minf(1.0, size.x / LEAST_W)
	_page.scale = Vector2.ONE * fit
	_page.size = size / fit
	var foot := _page.size.y - 44.0 - TILE.y
	# (a low screen has the list drawn closer together, to end above the choices' heading)
	_row_y = clampf(floorf((foot - 34.0 - 110.0 - 12.0) / _rows.size()), 46.0, ROW.y)
	var tall := _rows.size() * _row_y + 12.0
	# (clear of the choices at the foot and what's written over them)
	var top := maxf(110.0, minf((_page.size.y - tall) * 0.5 - 10.0, _page.size.y - 44.0 - TILE.y - 66.0 - tall))
	for i in _rows.size():
		_rows[i].size = Vector2(ROW.x, _row_y)
		_rows[i].queue_redraw()
		_rows[i].position = Vector2(LEFT - 12.0, top + i * _row_y + (12.0 if i >= Loadout.RIFLE_SLOTS else 0.0))
	var side := _page.size.x - SIDE_W - LEFT
	_name.position = Vector2(side, top - 4.0)
	_text.position = Vector2(side, top + 32.0)
	_text.size = Vector2(SIDE_W, 60.0)
	_bars.position = Vector2(side, top + 116.0)
	_bars.size = Vector2(SIDE_W, 9.0 * 32.0)
	for n in _tiles.size():
		_tiles[n].position = Vector2(LEFT + n * (TILE.x + GAP), foot)
	_jump.position = Vector2(side, _page.size.y - 44.0 - 46.0)
	_walk.position = Vector2(side, _page.size.y - 44.0 - 46.0 * 2.0 - GAP)
	# one main thing to do on a screen: with a door to go by, jumping is the other way
	_jump.modulate.a = 0.72 if _walk.visible else 1.0


## The dark the words stand on, the title, and the line from the slot to the
## part of the rifle it's about.
func _draw_marks() -> void:
	var ink := Color(0.02, 0.024, 0.024)
	var left := LEFT + ROW.x - 90.0
	var right := _page.size.x - LEFT - SIDE_W - 24.0
	_wash(Rect2(0, 0, left, _page.size.y), Color(ink, 0.86), Color(ink, 0.66), true)
	_wash(Rect2(left, 0, 230.0, _page.size.y), Color(ink, 0.66), Color(ink, 0.0), true)
	_wash(Rect2(right - 170.0, 0, 170.0, _page.size.y), Color(ink, 0.0), Color(ink, 0.84), true)
	_wash(Rect2(right, 0, _page.size.x - right, _page.size.y), Color(ink, 0.84), Color(ink, 0.90), true)
	_wash(Rect2(0, _page.size.y * 0.70, _page.size.x, _page.size.y * 0.30), Color(ink, 0.0), Color(ink, 0.82), false)
	_wash(Rect2(0, 0, _page.size.x, 120.0), Color(ink, 0.62), Color(ink, 0.0), false)
	UiKit.text_f(_marks, UiKit.cond(700, 3), Vector2(LEFT, 88.0), "BARRACKS", 26, UiKit.TEXT)
	UiKit.rule(_marks, Vector2(LEFT, 100.0), Vector2(LEFT + ROW.x - 24.0, 100.0))
	var foot := _page.size.y - 44.0 - TILE.y
	UiKit.caps_at(_marks, Vector2(LEFT, foot - 12.0), String(Loadout.SLOT_NAMES[Loadout.SLOTS[slot]]), 12, UiKit.ACCENT)
	if _t < 0.15:
		return
	var row := _rows[slot]
	var a := row.position + Vector2(ROW.x - 6.0, _row_y * 0.5)
	var b := room.point_of(Loadout.SLOTS[slot]) * (_page.size / Vector2(_view.size))
	var elbow := Vector2(maxf(a.x + 26.0, b.x - absf(b.y - a.y)), a.y)
	var line := UiKit.fa(UiKit.ACCENT, 0.75 * clampf((_t - 0.15) * 4.0, 0.0, 1.0))
	_marks.draw_polyline(PackedVector2Array([a, elbow, b]), line, 1.0, true)
	_marks.draw_arc(b, 5.0, 0.0, TAU, 24, line, 1.5, true)
	_marks.draw_circle(b, 1.5, line)


func _wash(r: Rect2, from: Color, to: Color, across: bool) -> void:
	var pts := PackedVector2Array([r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)])
	_marks.draw_polygon(pts, PackedColorArray([from, to, to, from] if across else [from, from, to, to]))


func _draw_row(b: Button, i: int) -> void:
	var on := i == slot
	var s := Loadout.SLOTS[i]
	if on or b.is_hovered():
		b.draw_rect(Rect2(Vector2.ZERO, Vector2(ROW.x - 18.0, _row_y - 4.0)), UiKit.fa(UiKit.ACCENT if on else UiKit.TEXT, 0.13 if on else 0.05))
	if on:
		b.draw_rect(Rect2(0, 0, 2.0, _row_y - 4.0), UiKit.ACCENT)
	UiKit.caps_at(b, Vector2(12.0, _row_y * 0.5 - 9.0), String(Loadout.SLOT_NAMES[s]), 11, UiKit.ACCENT if on else UiKit.FAINT)
	UiKit.text_f(b, UiKit.cond(600, 1), Vector2(12.0, _row_y * 0.5 + 13.0), String(Loadout.pick(rifle, kit, s).name), 18, UiKit.TEXT if on else UiKit.DIM)


func _draw_tile(b: Button, n: int) -> void:
	var s := Loadout.SLOTS[slot]
	var it: Dictionary = Loadout.choices(rifle, s, kit)[n]
	var on := kit[slot] == n
	var r := Rect2(Vector2.ZERO, TILE)
	b.draw_rect(r, UiKit.panel_shade(0.78 if on or b.is_hovered() else 0.58))
	b.draw_rect(r, UiKit.ACCENT if on else (UiKit.DIM if b.is_hovered() else UiKit.LINE), false, 1.0)
	if on:
		b.draw_rect(Rect2(0, 0, TILE.x, 3.0), UiKit.ACCENT)
	UiKit.text_f(b, UiKit.cond(650, 1), Vector2(12.0, 28.0), String(it.name), 17, UiKit.TEXT if on or b.is_hovered() else UiKit.DIM)
	var y := 50.0
	var told := Loadout.changes(rifle, kit, s, n)
	if told.is_empty():
		UiKit.text(b, Vector2(12.0, y), "As issued", 12, UiKit.FAINT)
	for c: Array in told.slice(0, 3):
		UiKit.text(b, Vector2(12.0, y), ("+ " if c[1] else "− ") + String(c[0]), 12, UiKit.GOOD if c[1] else UiKit.BAD)
		y += 16.0


func _draw_bars() -> void:
	var told := Loadout.bars(rifle, kit)
	for i in mini(told.size(), _shown_bars.size()):
		var y := i * 32.0
		var was := float(told[i][2])
		var now := _shown_bars[i]
		UiKit.caps_at(_bars, Vector2(0, y + 11.0), String(told[i][0]), 11, UiKit.DIM)
		var full := Rect2(0, y + 18.0, SIDE_W, 4.0)
		_bars.draw_rect(full, UiKit.fa(UiKit.TEXT, 0.12))
		_bars.draw_rect(Rect2(full.position, Vector2(SIDE_W * minf(was, now), 4.0)), UiKit.TEXT)
		if absf(now - was) > 0.004:
			# (what he's gained or given up against what he was issued)
			_bars.draw_rect(Rect2(SIDE_W * minf(was, now), y + 18.0, SIDE_W * absf(now - was), 4.0), UiKit.GOOD if now > was else UiKit.BAD)
