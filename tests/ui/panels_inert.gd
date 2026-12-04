# Run only via panels_inert.py, which isolates settings and disables service autoloads.
extends Control
class IdlePointer extends PlayerInput:
	func _mouse() -> Vector2:
		return Vector2(800, 450)
var pin: HudPin
var settings: SettingsPanel
var other: Button
var initial_applies := 0
var passive_accepts := 0
var unrelated_hits := 0
var ui_hits := 0
var action_hits := 0
var input_shell: PlayerInput
var world_shell: World
var hud_shell: Hud
var passed := 0
var failed := 0
func check(label: String, ok: bool) -> void:
	print(('PASS ' if ok else 'FAIL ') + label)
	if ok: passed += 1
	else: failed += 1
func frames() -> void:
	await get_tree().process_frame
	await get_tree().process_frame
func key(code: Key) -> void:
	for down in [true, false]:
		var e := InputEventKey.new()
		e.keycode = code
		e.physical_keycode = code
		e.pressed = down
		get_viewport().push_input(e)
		await frames()
func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and event.keycode in [KEY_SPACE, KEY_ENTER]:
		passive_accepts += 1
	if event is InputEventKey and event.pressed and event.keycode == KEY_A:
		unrelated_hits += 1
	# Admit only the isolated UI action to the real dispatch method; no world added.
	if input_shell and event.is_pressed() and Keys.action_for(event, ["panels"]) == "panels":
		action_hits += 1
		input_shell._key(event)
func _ready() -> void:
	await frames()
	initial_applies = Settings.global_apply_calls
	print('PROFILE ', OS.get_user_data_dir(), ' INITIAL hide=', Settings.get_v('hud_hide'))
	if '--restart' in OS.get_cmdline_user_args():
		check('panels choice persisted without subsequent save', not bool(Settings.get_v('hud_hide')))
		get_tree().quit(failed)
		return
	pin = HudPin.new()
	pin.position = Vector2(350, 30)
	pin.size = Vector2(220, 26)
	add_child(pin)
	other = Button.new()
	other.text = 'Ordinary UI control'
	other.position = Vector2(300, 100)
	other.size = Vector2(240, 40)
	add_child(other)
	settings = SettingsPanel.new()
	add_child(settings)
	settings.hide()
	await frames()
	other.pressed.connect(func(): ui_hits += 1)
	if '--custom' in OS.get_cmdline_user_args():
		world_shell = World.new()
		hud_shell = Hud.new()
		input_shell = PlayerInput.new()
		world_shell.hud = hud_shell
		hud_shell.pin = pin
		input_shell.world = world_shell
		Keys.set_bind('panels', 0, KEY_SEMICOLON)
		var initial := bool(Settings.get_v('hud_hide'))
		await key(KEY_SEMICOLON)
		check('saved binding reaches actual UI action dispatcher once', action_hits == 1)
		check('custom action changes panels preference', bool(Settings.get_v('hud_hide')) != initial)
		check('custom action synchronizes Settings row', (settings._rows.hud_hide as UiSeg).selected == (1 if bool(Settings.get_v('hud_hide')) else 0))
		input_shell.free()
		world_shell.free()
		hud_shell.free()
		get_tree().quit(failed)
		return
	check('custom shortcut initially unbound', Keys.label('panels') == '')
	other.grab_focus()
	await key(KEY_TAB)
	check('Tab reaches PANELS', pin.has_focus())
	var before := bool(Settings.get_v('hud_hide'))
	await key(KEY_SPACE)
	check('Space activates focused PANELS', bool(Settings.get_v('hud_hide')) != before)
	var enter_before := bool(Settings.get_v('hud_hide'))
	await key(KEY_ENTER)
	check('Enter activates focused PANELS', bool(Settings.get_v('hud_hide')) != enter_before)
	await key(KEY_A)
	check('unrelated A passes through focused control', unrelated_hits == 1)
	var echo_event := InputEventKey.new()
	echo_event.keycode = KEY_SPACE
	echo_event.pressed = true
	echo_event.echo = true
	var echo_before := bool(Settings.get_v('hud_hide'))
	get_viewport().push_input(echo_event)
	await frames()
	check('held activation does not repeat toggle', bool(Settings.get_v('hud_hide')) == echo_before)
	other.grab_focus()
	await key(KEY_SPACE)
	check('ordinary UI still receives Space', ui_hits >= 1)
	# Restore fixture initial state without saving, then test genuine pointer dispatch.
	Settings.v.hud_hide = true
	var pos := pin.position + Vector2(30, 13)
	var motion := InputEventMouseMotion.new()
	motion.position = pos
	get_viewport().push_input(motion)
	for down in [true, false]:
		var click := InputEventMouseButton.new()
		click.position = pos
		click.button_index = MOUSE_BUTTON_LEFT
		click.pressed = down
		get_viewport().push_input(click)
		await frames()
	check('pointer pins panels preference', not bool(Settings.get_v('hud_hide')))
	check('pin display state agrees', HudPin.pinned())
	var pointer_choice := bool(Settings.get_v('hud_hide'))
	var accepts_before := passive_accepts
	await key(KEY_SPACE)
	check('pointer choice unchanged after Space', bool(Settings.get_v('hud_hide')) == pointer_choice)
	await key(KEY_ENTER)
	check('pointer click does not steal Space or Enter', passive_accepts == accepts_before + 2)
	check('pointer choice unchanged by ordinary Space/Enter', bool(Settings.get_v('hud_hide')) == pointer_choice)
	check('pointer leaves no keyboard focus on PANELS', not pin.has_focus())
	for hide_again in [true, false]:
		for down in [true, false]:
			var click := InputEventMouseButton.new()
			click.position = pos
			click.button_index = MOUSE_BUTTON_LEFT
			click.pressed = down
			get_viewport().push_input(click)
			await frames()
		check('pointer restores hiding' if hide_again else 'pointer pins again', bool(Settings.get_v('hud_hide')) == hide_again)
	other.grab_focus()
	await key(KEY_TAB)
	check('Tab can deliberately focus PANELS again', pin.has_focus())
	await key(KEY_TAB)
	check('Tab can leave PANELS', other.has_focus())
	check('no global graphics/audio reapply', Settings.global_apply_calls == initial_applies)
	check_reveal()
	check('Settings row agrees after pointer', (settings._rows.hud_hide as UiSeg).selected == 0)
	print('FOCUS ', pin.has_focus())

	print('RESULT ', passed, ' passed ', failed, ' failed')
	get_tree().quit(failed)

func check_reveal() -> void:
	# Inert containers exercise the real visibility calculation; no world enters the tree.
	var h := Hud.new()
	var w := World.new()
	var pointer := IdlePointer.new()
	w.input = pointer
	w.local_team = -1
	var owned: Array[Node] = [pointer, w, h]
	h.world = w
	h.root = self
	size = Vector2(1600, 900)
	h.pin = pin
	h.settings_panel = settings
	h._reveal_t = 10.0
	h.top = HudTopInfo.new()
	h.orbat = HudOrbat.new()
	h.alarms = HudAlarms.new()
	h.alarms.hud = h
	h.toasts = HudToasts.new()
	h.layers_ui = HudLayers.new()
	h.objectives = HudObjectives.new()
	h.coop_roster = HudCoopRoster.new()
	h.support_box = VBoxContainer.new()
	h.manual = FieldManual.new()
	h.stats_panel = StatsPanel.new()
	for name in ['log_panel','menu_panel','help_panel','over_panel','card_panel','minimap_panel','obs_bar']:
		var c := PanelContainer.new()
		c.hide()
		h.set(name, c)
		owned.append(c)
	h.minimap_panel.position.y = 700
	for node in [h.top,h.orbat,h.alarms,h.toasts,h.layers_ui,h.objectives,h.coop_roster,h.support_box,h.manual,h.stats_panel]:
		owned.append(node)
	h.manual.hide()
	h.stats_panel.hide()
	for edge in ['top','left','right']:
		var c := UiScrim.new()
		h._scrims[edge] = c
		owned.append(c)
	var motion := InputEventMouseMotion.new()
	motion.position = Vector2(800, 450)
	get_viewport().push_input(motion)
	h._update_calm(1.0)
	check('actual HUD top/map/right reveal while pinned', h.reveal.top == 1.0 and h.reveal.map == 1.0 and h.reveal.right == 1.0)
	check('actual HUD left keeps existing quiet alpha', h.reveal.left == Hud.CALM_ALPHA)
	for n in owned:
		n.free()
