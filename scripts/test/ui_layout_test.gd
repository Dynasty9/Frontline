extends Node
## Real UI layout without a battle or the matchmaker. The Node test wrapper
## runs this in CI; --ui-layout-shots=DIR also renders the populated screens.

const MENU := preload("res://scripts/ui/menu/menu.gd")

var stage: Control
var hud: Hud
var battle: World
var _n := 0
var _fails := 0


func _ready() -> void:
	TestRun.watch()
	Settings.no_save = true
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--ui-layout-shots="):
			await _screenshots(arg.trim_prefix("--ui-layout-shots="))
			Sfx._ensure()
			while Music._task >= 0:
				await get_tree().process_frame
			TestRun.quit(get_tree())
			return
	await _run()
	print("UILAYOUT %d/%d passed" % [_n - _fails, _n])
	TestRun.quit(get_tree())


func _check(what: String, ok: bool) -> void:
	_n += 1
	if not ok:
		_fails += 1
		TestRun.fail()
	print("UILAYOUT %s %s" % ["ok" if ok else "FAIL", what])


func _settle() -> void:
	for i in 8:
		await get_tree().process_frame


func _inside(c: Control, bounds: Rect2) -> bool:
	return bounds.grow(1.0).encloses(c.get_global_rect())


func _on_screen(c: Control) -> bool:
	if not c.is_visible_in_tree() or not _inside(c, stage.get_global_rect()):
		return false
	var p := c.get_parent_control()
	while p:
		if p.clip_contents and not _inside(c, p.get_global_rect()):
			return false
		p = p.get_parent_control()
	return true


func _reveal(c: Control) -> void:
	# Work from the innermost scroll to the outer one, like a focused field.
	var p := c.get_parent_control()
	while p:
		if p is ScrollContainer:
			p.ensure_control_visible(c)
			await _settle()
		p = p.get_parent_control()


func _button_named(parent: Node, text: String) -> Button:
	for child in parent.get_children():
		if child is Button and child.text == text:
			return child
		var found := _button_named(child, text)
		if found:
			return found
	return null


func _players(mode: String) -> void:
	Net.players.clear()
	for id in range(1, 9):
		Net.players[id] = {"name": "Commander %d" % id, "team": 0 if mode == "coop" else id % 2, "ready": true}
	Net.settings = {"name": "Eight commanders", "mode": mode, "coop_side": 0, "max_players": 8}


func _populate_browser(browser: ServerBrowser) -> void:
	browser._entries = [{"key": "layout", "name": "Evening operation", "host": "Commander 1", "mode": "coop", "side": 0,
		"players": 3, "max_players": 8, "teams": [3, 0], "nat": "open", "in_game": false}]
	browser._sel = "layout"
	browser._render()


func _run() -> void:
	stage = Control.new()
	stage.theme = UiKit.theme()
	stage.size = Vector2(1600, 900)
	add_child(stage)
	# Only the real dialog builders need a World; no simulation is started.
	battle = World.new()
	battle.mission_info = {"op": "A long operation name that must wrap rather than push a pause dialog off the screen"}
	hud = Hud.new()
	hud.world = battle
	hud.root = stage
	hud.menu_panel = HudPauseMenu.new()
	hud.menu_panel.hud = hud
	hud._center_panel(Vector2(340, 316), hud.menu_panel)
	hud.help_panel = hud._center_panel(Vector2(1000, 640), HudControls.new())
	hud.menu_panel.build()
	hud.help_panel.build()
	hud.menu_panel.show_context()
	# Use the menu's own screen positioning without constructing its backdrop.
	var menu := MENU.new()
	menu.size = stage.size
	var browser := ServerBrowser.new()
	browser.visible = false
	stage.add_child(browser)
	menu._screen(browser)
	# Do not start online refresh when showing this offline fixture.
	browser.set_block_signals(true)
	browser.visible = true
	browser.set_block_signals(false)
	_populate_browser(browser)
	var direct_join := _button_named(browser, "JOIN")
	_check("direct-connect Join control exists", direct_join != null)
	var joined: Array = []
	browser.join_requested.connect(func(entry: Dictionary) -> void: joined.append(entry.key))
	browser._join_btn.pressed.emit()
	_check("browser Join requests the selected battle", joined == ["layout"])
	var direct: Array = []
	browser.direct_requested.connect(func(address: String, port: int, password: String) -> void: direct.append([address, port, password]))
	browser._addr.text = "127.0.0.1"
	if direct_join:
		direct_join.pressed.emit()
	_check("direct Join requests the entered address", direct == [["127.0.0.1", Net.DEFAULT_PORT, ""]])
	var lobby := LobbyScreen.new()
	lobby.visible = false
	stage.add_child(lobby)
	menu._screen(lobby)
	lobby.visible = true
	Settings.v.ui_scale = 4.0
	Settings.ui_menu = true
	for pixels: Vector2 in [Vector2(1920, 1080), Vector2(1280, 720), Vector2(800, 600), Vector2(640, 360)]:
		var factor := Settings.ui_factor_for(pixels)
		var logical: Vector2 = pixels / factor
		_check("4x menu scale respects window %s" % pixels, logical.x >= Settings.UI_MIN_MENU.x - 1.0 and logical.y >= Settings.UI_MIN_MENU.y - 1.0)
		stage.size = logical
		menu.size = logical
		menu.resized.emit()  # a detached Control has no viewport to send this
		for mode: String in ["coop", "versus"]:
			_players(mode)
			lobby.refresh()
			await _settle()
			_check("%s eight-player lobby fits %s" % [mode, pixels], _inside(lobby, stage.get_global_rect()))
			_check("%s Start stays visible %s" % [mode, pixels], _on_screen(lobby._start_btn))
			_check("%s Leave stays visible %s" % [mode, pixels], _on_screen(lobby._leave_btn))
			# A spectator can join either eligible side without the roster
			# pushing its side action below the chat or footer.
			Net.players[1].team = -1
			lobby.refresh()
			await _settle()
			for col: Dictionary in lobby._cols:
				var join: Button = col.join
				if join.visible:
					await _reveal(join)
					_check("%s side Join reachable %s" % [mode, pixels], _on_screen(join))
			# The client footer uses the same container, but Ready instead
			# of Start. Network authority is covered by the multiplayer tests.
			lobby._start_btn.hide()
			lobby._ready_btn.show()
			await _settle()
			_check("%s client Ready stays visible %s" % [mode, pixels], _on_screen(lobby._ready_btn))
		await _reveal(browser._join_btn)
		_check("browser Join reachable %s" % pixels, _on_screen(browser._join_btn) and not browser._join_btn.disabled)
		_check("direct address reachable %s" % pixels, _on_screen(browser._addr))
		_check("direct port reachable %s" % pixels, _on_screen(browser._port))
		_check("direct password reachable %s" % pixels, _on_screen(browser._pw))
		_check("direct Join reachable %s" % pixels, direct_join != null and _on_screen(direct_join))
	# Even a logical viewport below the menu scale floor can scroll to Join.
	stage.size = Vector2(960, 540)
	menu.size = stage.size
	menu.resized.emit()
	await _settle()
	await _reveal(browser._join_btn)
	_check("narrow browser Join scrolls into view", _on_screen(browser._join_btn))
	_check("narrow browser direct address stays in view", _on_screen(browser._addr))
	_check("narrow browser direct Join stays in view", direct_join != null and _on_screen(direct_join))
	_check("narrow browser panel stays in view", _inside(browser, stage.get_global_rect()))
	browser.hide()
	lobby.hide()
	Settings.ui_menu = false
	hud.menu_panel.show()
	hud.help_panel.show()
	for pixels: Vector2 in [Vector2(1920, 1080), Vector2(800, 600), Vector2(640, 360)]:
		stage.size = pixels / Settings.ui_factor_for(pixels)
		await _settle()
		_check("4x pause fits %s" % pixels, _inside(hud.menu_panel, stage.get_global_rect()))
		_check("4x controls fit %s" % pixels, _inside(hud.help_panel, stage.get_global_rect()))
		var content := hud.menu_panel.get_child(0).get_child(0)
		var leave: Button = content.get_child(content.get_child_count() - 1)
		leave.grab_focus()
		await _settle()
		_check("pause last action scrolls into view %s" % pixels, _on_screen(leave))
		var help_content := hud.help_panel.get_child(0).get_child(0)
		var last_help: Control = help_content.get_child(help_content.get_child_count() - 1)
		await _reveal(last_help)
		_check("last controls reference scrolls into view %s" % pixels, _on_screen(last_help))
	hud.help_panel.hide()
	hud.settings_panel = SettingsPanel.new()
	hud.log_panel = PanelContainer.new()
	for panel: Control in [hud.settings_panel, hud.log_panel]:
		panel.hide()
	var before := hud.menu_panel.position
	for i in 12:
		hud.toggle_menu()
		hud.toggle_menu()
		await get_tree().process_frame
	await get_tree().create_timer(0.3).timeout
	_check("repeated pause reopening does not drift", hud.menu_panel.position.distance_to(before) < 0.1)
	UiMotion.arrive(hud.menu_panel, Vector2(0, 1))
	stage.size += Vector2(100, 50)
	await get_tree().create_timer(0.3).timeout
	_check("resize cancels the old pause animation", hud.menu_panel.get_rect().get_center().distance_to(stage.size * 0.5) < 0.1)
	var pause_content := hud.menu_panel.get_child(0).get_child(0)
	(pause_content.get_child(4) as Button).pressed.emit()
	_check("Resume closes the pause dialog", not hud.menu_panel.visible)
	hud.toggle_menu()
	_check("menu shortcut reopens the pause dialog", hud.menu_panel.visible)
	for panel: Control in [hud.settings_panel, hud.log_panel]:
		panel.free()
	var stagger_box := VBoxContainer.new()
	stage.add_child(stagger_box)
	var stagger_row := Label.new()
	stagger_row.text = "Staggered arrival"
	stagger_box.add_child(stagger_row)
	await _settle()
	UiMotion.arrive(stagger_row, Vector2(0, 1), 0.1)
	_check("delayed container arrival hides its first frame", stagger_row.modulate.a == 0.0)
	await _settle()
	await get_tree().create_timer(0.3).timeout
	_check("delayed arrival becomes visible after its delay", stagger_row.modulate.a == 1.0)
	# the log says a report several units make at once in one line
	var toasts := HudToasts.new()
	stage.add_child(toasts)
	toasts.push("info", "Bravo 1 is moving out of the shellfire.")
	toasts.push("info", "Charlie 1 is moving out of the shellfire.")
	toasts.push("info", "Delta 1 is moving out of the shellfire.")
	toasts.push("info", "Bravo 1 is moving out of the shellfire.")
	_check("same report from three units is one log line", toasts.items.size() == 1)
	_check("merged log line names them", String(toasts.items[0][1]) == "Bravo 1, Charlie 1 and Delta 1 are moving out of the shellfire.")
	toasts.push("info", "Echo 1 is digging in.")
	toasts.push("radio", "Bravo 1: Contact east!")
	_check("different reports keep their own lines", toasts.items.size() == 3)
	toasts.push("system", "Sam is back in the battle.")
	toasts.push("system", "Alex is back in the battle.")
	_check("players' comings and goings aren't merged", String(toasts.items[0][1]) == "Alex is back in the battle." and String(toasts.items[1][1]) == "Sam is back in the battle.")
	toasts.items.clear()
	toasts.push("info", "Bravo 1 is digging in.")
	toasts.tick(3.0)
	toasts.push("info", "Charlie 1 is digging in.")
	toasts.tick(1.0)
	toasts.push("info", "Delta 1 is digging in.")
	_check("grouping closes four seconds after the first report", toasts.items.size() == 2)
	toasts.tick(4.0)
	toasts.push("info", "Delta 1 is digging in.")
	_check("a unit's repeat is counted on its line", toasts.items.size() == 2 and int(toasts.items[0][6]) == 2)
	toasts.push("alert", "Delta 1 is digging in.")
	_check("same text with new urgency is a separate report", toasts.items.size() == 3)
	toasts.items.clear()
	toasts.push("chat", "Bravo: Hold here")
	toasts.push("chat", "Bravo: Hold here")
	_check("identical chat remains separate", toasts.items.size() == 2)
	toasts.free()
	var roster := HudOrbat.new()
	roster.size = Vector2(320, 120)
	roster.open = true
	roster._pointer = Vector2(20, 60)
	roster._rows = [[Rect2(0, 44, 320, 26), "sq", 1, true], [Rect2(0, 70, 320, 26), "veh", 9, true]]
	_check("hover maps the visible squad", roster.hovered() == ["sq", 1])
	# Scrolling changes the rows beneath a stationary pointer.
	roster._rows = [[Rect2(0, 24, 320, 26), "sq", 1, true], [Rect2(0, 50, 320, 26), "veh", 9, true]]
	_check("stationary hover follows scrolled vehicle geometry", roster.hovered() == ["veh", 9])
	roster._pointer = Vector2(20, 110)
	_check("blank space does not retain a unit", roster.hovered().is_empty())
	roster.open = false
	roster._pointer = Vector2(20, 60)
	_check("collapsed list has no map hover", roster.hovered().is_empty())
	roster.free()
	# hidden panels still let a new alarm through, once, for a few seconds
	var alarms := HudAlarms.new()
	var seen := {}
	var t0 := Time.get_ticks_msec()
	alarms._note("sq:5", "PINNED", t0, seen)
	_check("a new alarm is said", alarms.current().size() == 1 and String(alarms.current()[0][1]) == "PINNED")
	alarms._since["sq:5"][1] = t0 - int(HudAlarms.SHOW_S * 1000.0) - 1
	alarms._note("sq:5", "PINNED", t0, seen)
	_check("an alarm that stays isn't said again", alarms.current().is_empty())
	alarms._note("sq:5", "ROUTING", t0, seen)
	_check("a worse alarm is said anew", alarms.current().size() == 1 and String(alarms.current()[0][1]) == "ROUTING")
	for i in 6:
		alarms._note("veh:%d" % i, "IMMOBILISED", t0, seen)
	_check("no more than a few alarms at once", alarms.current().size() == HudAlarms.MAX_ROWS)
	alarms.free()
	# the log out of sight keeps only what can't wait
	var quiet_log := HudToasts.new()
	stage.add_child(quiet_log)
	quiet_log.size = Vector2(420, 260)
	quiet_log.reveal = 0.0
	quiet_log.push("info", "Echo 1 is digging in.")
	quiet_log.push("alert", "Strider GMG destroyed at E5.")
	_check("hidden log keeps its lines for when it's shown", quiet_log.items.size() == 2)
	quiet_log.free()
	menu.free()
	hud.free()
	await _check_title_panels()
	_check_battle_panels()
	battle.free()


func _check_title_panels() -> void:
	var menu := MENU.new()
	add_child(menu)
	_check("title waits to build optional menu panels", menu.op_panel == null and menu.ms_panel == null
		and menu.lobby == null and menu.browser == null and menu.host_panel == null and menu.ins_panel == null and menu.rec_panel == null and menu.account_panel == null)
	menu._open_op(0)
	var operation := menu.op_panel
	await _settle()
	_check("weather choices have readable targets", menu._mood_segs[0].get_child(0).size.y >= 36)
	_check("opponent targets are readable", menu._ai_seg.get_child(0).size.y >= 36)
	_check("tooltips use a readable size", UiKit.theme().get_font_size("font_size", "TooltipLabel") >= 16)
	_check("operation opens under the join dialog", operation.visible and operation.get_index() < menu.dialog.get_index())
	menu._open_missions()
	_check("missions replace the operation", menu.ms_panel.visible and not operation.visible and not menu.acct_card.visible)
	_check("the chosen mission is named over its picture", menu._ms_title.text == String(MissionList.find(menu._ms_key).title))
	for m: Dictionary in MissionList.LIST:
		if String(m.key) != "survey":
			_check("mission %s has a picture" % m.key, ResourceLoader.exists(MissionArt.path_of({"mission": m.key})))
	for biome in Biomes.ALL:
		_check("country %s has a picture" % biome, ResourceLoader.exists(MissionArt.path_of({"biome": biome})))
	menu._mission_coop()
	_check("mission carries into host setup", menu.host_panel.visible and menu.host_panel._mission == menu._ms_key)
	menu.host_panel.closed.emit()
	_check("closing host setup restores the account card", menu.acct_card.visible)
	menu._open_insignia()
	_check("collection builds tiles on first open", menu.ins_panel.visible and not menu.ins_panel._tiles.is_empty())
	menu._open_op(-1)
	_check("watching reuses the operation panel", menu.op_panel == operation and operation.visible and not menu.ins_panel.visible and menu._op_side == -1)
	menu._open_browser()
	var browser := menu.browser
	_check("browsing leaves the lobby unloaded", browser.visible and menu.lobby == null)
	menu._show_lobby()
	_check("lobby replaces the browser", menu.lobby.visible and not browser.visible)
	menu.show_menu("")
	menu._open_browser()
	_check("returning to the browser reuses the screen", menu.browser == browser and browser.visible and not menu.lobby.visible)
	await _settle()
	menu.free()


func _check_battle_panels() -> void:
	var view := Hud.new()
	view.world = battle
	battle.settings["replay"] = true  # serve reports locally in this offline fixture
	add_child(view)
	view.peek_stats(false)
	view._on_report()
	_check("battle starts with optional panels unloaded", view.manual == null and view.stats_panel == null and view.settings_panel == null and view.help_panel.get_child_count() == 0)
	view.open_manual("vehicles", "hunter")
	var manual := view.manual
	_check("direct manual link selects the requested entry", manual.visible and manual._sel == "hunter")
	view.toggle_menu()
	view.toggle_manual()
	_check("manual reopens on the same entry", view.manual == manual and manual.visible and manual._sel == "hunter")
	view.toggle_manual()
	view.peek_stats(true)
	var stats := view.stats_panel
	view.peek_stats(false)
	view.open_stats()
	_check("pinned statistics reuse the peek panel", view.stats_panel == stats and stats.visible and not stats.peek)
	view.close_stats()
	var saved_key := Keys.get_bind("manual", 0)
	Keys.set_bind("manual", 0, KEY_F12)
	_check("rebinding before opening help keeps the reference unloaded", view.help_panel.get_child_count() == 0)
	view.open_help()
	_check("controls reference builds on first use", view.help_panel.visible and view.help_panel.get_child_count() == 1)
	var labels := view.help_panel.find_children("*", "Label", true, false)
	_check("first controls reference includes the rebound key", labels.any(func(label: Label) -> bool: return label.text == "F12"))
	Keys.set_bind("manual", 0, saved_key)
	view.toggle_menu()
	var settings := view.open_settings()
	_check("settings starts with only the graphics page", settings._pages.keys() == ["graphics"])
	for key: Variant in settings._tab_btns:
		settings._show_tab(key)
		_check("settings opens the %s page" % key, settings._pages[key].visible)
	settings.closed.emit()
	_check("settings reopens on the last tab", view.open_settings() == settings and settings._tab == "audio")
	view.free()


func _screenshots(folder: String) -> void:
	DirAccess.make_dir_recursive_absolute(folder)
	Settings.v.ui_scale = 4.0
	Settings.v.reduce_motion = true
	Settings.set_ui_menu(true)
	var menu := MENU.new()
	add_child(menu)
	_players("coop")
	menu._show_lobby()
	await _settle()
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(folder.path_join("lobby.png"))
	menu.lobby.hide()
	menu._ensure_browser()
	menu.browser.set_block_signals(true)
	menu.browser.show()
	_populate_browser(menu.browser)
	await _settle()
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(folder.path_join("browser.png"))
