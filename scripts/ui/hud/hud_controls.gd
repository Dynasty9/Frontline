class_name HudControls
extends PanelContainer


## The controls (F1), with the keys as they're bound now: rebuilt when they
## change. A key reference (docs/UI.md): [KEY] and what it does, in groups;
## the how-it-works lives in the Field Manual, with a few lines of it here.
## Built the first time it opens, and again when a key or the theme changes.
func build() -> void:
	for c in get_children():
		c.queue_free()
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 12)
	UiKit.scroll_content(self, vb)
	var head := HBoxContainer.new()
	vb.add_child(head)
	var t := UiKit.caps("Controls", 12, UiKit.ACCENT)
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(t)
	head.add_child(UiKit.mono_label("CHANGE ANY KEY: SETTINGS › CONTROLS", 11, UiKit.FAINT))
	var cols := HFlowContainer.new()
	cols.add_theme_constant_override("h_separation", 28)
	cols.add_theme_constant_override("v_separation", 14)
	vb.add_child(cols)
	var groups := [
		[["Camera", [[_kk(["cam_up", "cam_left", "cam_down", "cam_right"]), "Pan (or the screen's edge)"], [_kk(["cam_fast"]), "Pan faster"],
			[_kk(["cam_zoom_in", "cam_zoom_out"]), "Zoom (or the wheel)"], [_kk(["cam_turn_left", "cam_turn_right"]), "Turn"], [_kk(["cam_tilt_up", "cam_tilt_down"]), "Tilt"],
			[["MMB"], "Turn and tilt (Alt: grab)"], [_kk(["cam_reset"]), "Square the view up"], [_kk(["cam_follow"]), "Follow the selection"], [_kk(["cam_mount"]), "Cycle object cameras"],
			[_kr("view_save_1", "view_save_4"), "Save a view"], [_kr("view_go_1", "view_go_4"), "Go to a view"], [_kk(["cycle_fob"]), "Cycle your FOBs"], [_kk(["jump_alert"]), "Last alert or ping"]]],
		["Command", [[["LMB"], "Select · drag a box"], [["2× LMB"], "Every squad of that type"], [["RMB"], "Move · attack · build · enter"], [["SHIFT+RMB"], "Run there"],
			[["ALT+LMB"], "Command one man"], [_kr("group_set_1", "group_set_9"), "Set a group"], [_kr("group_1", "group_9"), "Recall a group (twice: go there)"],
			[_kk(["tactical"]), "Tactical map (hold: statistics)"], [_kk(["orbat"]), "Order of battle"], [_kk(["doctrine"]), "Doctrine tree (research)"]]]],
		[["Orders", [[_kk(["attack_move"]), "Attack-move (Ctrl+RMB)"], [_kk(["defend"]), "Defend an area"], [_kk(["hold"]), "Hold"], [_kk(["retreat"]), "Retreat"],
			[_kk(["grenade"]), "Grenade"], [_kk(["smoke"]), "Smoke"], [_kk(["fire_mission"]), "Mortar fire mission"], [_kk(["support"]), "First ready fire support"],
			[_kk(["rotate_build"]), "Rotate a building (Shift+wheel: 45°)"], [_kk(["pilot_enter"]), "Take a vehicle's controls"],
			[_kk(["commander_drop"]), "Drop your commander at the cursor"]]],
		["Co-commanders", [[["ALT+LMB"] if Keys.label("ping") == "" else _kk(["ping"]), "Ping (hold: the wheel)"], [["ALT+RMB"], "Draw on the map"],
			[_kk(["coop_next"]), "Next commander's view"]]]],
		[["Other", [[_kk(["chat"]), "Chat"], [_kk(["chat_team"]), "Team chat"], [_kk(["log"]), "Message history"], [_kk(["hide_hud"]), "Hide the interface"],
			[_kk(["perf"]), "Performance overlay"], [_kk(["manual"]), "Field Manual"], [_kk(["console"]), "Console (type why)"], [["ESC"], "Menu and settings"]]],
		["Observer", [[_kk(["director"]), "Director camera"], [_kk(["view_side"]), "Whose eyes to watch through"], [_kk(["pause"]), "Pause"],
			[_kk(["slower", "faster"]), "Slower · faster"]]],
		["Trackpad", [[["CLICK"], "Select · drag a box"], [["2 FINGERS"], "Click: move, attack, build, enter. Slide: grab the map"],
			[["PINCH"], "Zoom"], [["OPTION+2 FINGERS"], "Turn and tilt"],
			[["TOOLS"], "No keyboard: Settings › Interface › Trackpad tools. A column of buttons by the map: back out and the menu, a dial that turns the view, Shift and Option held for you, panels; the control groups as chips"],
			[["AT THE CONTROLS"], "Slide two fingers up to open the throttle (it stays open), down to stop or reverse, sideways to steer. Pinch to zoom the sight; pinch in hard for the other actions (reload, jump, missiles, boarding...) and the way back to the map"]]]],
	]
	for col: Array in groups:
		var cv := VBoxContainer.new()
		cv.add_theme_constant_override("separation", 3)
		cv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		cv.custom_minimum_size.x = 280
		cols.add_child(cv)
		for g: Variant in col:
			cv.add_child(UiKit.header(String(g[0])))
			for row: Variant in g[1]:
				var keys: Array = row[0]
				if keys.is_empty():
					continue
				var hb := HBoxContainer.new()
				hb.add_theme_constant_override("separation", 4)
				for k: Variant in keys:
					hb.add_child(key_box(String(k)))
				var l := UiKit.label(String(row[1]), 13, UiKit.DIM)
				l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
				l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
				var sp := Control.new()
				sp.custom_minimum_size = Vector2(6, 0)
				hb.add_child(sp)
				hb.add_child(l)
				cv.add_child(hb)
			cv.add_child(UiKit.spacer(8))
	vb.add_child(UiKit.header("How it works"))
	for line: Variant in ["Cover pips under the cursor: green hard, lime medium, yellow soft, red open. The tick shows where he'll fire from.",
			"Supply runs by truck down each FOB's road. Cut the road and the FOBs beyond it starve.",
			"Towns: men in the ring with none of theirs take it. It fills its dump and trucks it to your nearest FOB.",
			"Minimap: click to look, right-click to send the selection. The wedge is your view; orange rings are firefights.",
			"Win: take or destroy every enemy FOB. The Field Manual (%s) has the rest." % (Keys.label("manual") if Keys.label("manual") != "" else "Esc › Field manual")]:
		var l2 := UiKit.label(line, 13, UiKit.DIM)
		l2.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		vb.add_child(l2)




## The keys bound to these actions ("" ones left out).
func _kk(ids: Array) -> Array:
	var out := []
	for id: Variant in ids:
		var k := Keys.label(String(id))
		if k != "":
			out.append(k.to_upper())
	return out




## A run of numbered keys as one, "F5–F8".
func _kr(first: String, last: String) -> Array:
	var a := Keys.label(first)
	var b := Keys.label(last)
	if a == "" or b == "":
		return _kk([first, last])
	return ["%s–%s" % [a.to_upper(), b.to_upper()]]




## A key in its box, for the key reference.
static func key_box(k: String) -> PanelContainer:
	var p := PanelContainer.new()
	var sb := UiKit.box(Color(0, 0, 0, 0), 0, UiKit.RULE2, 1, 0.0)
	sb.content_margin_left = 5
	sb.content_margin_right = 5
	sb.content_margin_top = 1
	sb.content_margin_bottom = 1
	p.add_theme_stylebox_override("panel", sb)
	p.add_child(UiKit.mono_label(k, 11, UiKit.TEXT))
	return p
