class_name HudAfterAction
extends PanelContainer
## The end of the battle on the HUD: the banner with the result (EndBanner),
## then the after-action report in its place: who won (or how the mission
## went), what the battle was worth to the player's rank, the whole battle's
## figures in the stats tabs, whether it went on the service record, and the
## way on (play again, back to the menu).

var hud: Hud
var world: World
var report: Control  # the after-action report (StatsPanel) on the end-of-battle screen
var account_panel: AccountPanel  # signing in at the end of a battle, to keep it on the record
var _xp_box: VBoxContainer  # in the report's header: what the battle was worth to the rank
var _rec_note: Label  # whether this battle went on the service record
var _rec_btn: Button
var _over_row: HBoxContainer  # the report's footer: its note and buttons come in last


func _ready() -> void:
	Online.battle_reported.connect(_on_battle_reported)


## The end of the battle: who won, and the after-action report - the whole
## battle's figures, both sides', in the stats tabs.
func show_result(w: int) -> void:
	for c in get_children():
		c.queue_free()
	UiKit.fit_center(self, Vector2(1180, 840), 30.0)
	_set_glass()
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 10)
	add_child(vb)
	_result_head(vb, w)
	_report_tabs(vb)
	_footer(vb)
	_end_sequence(w)


## The report sits on the same glass as the statistics.
func _set_glass() -> void:
	var glass := StyleBoxEmpty.new()
	glass.set_content_margin_all(26.0)
	glass.content_margin_top = 22.0
	add_theme_stylebox_override("panel", glass)
	if not draw.is_connected(_draw_over):
		draw.connect(_draw_over)


## The header: the mission's or battle's result, what it was worth to the
## rank, and the battle's facts at the right.
func _result_head(vb: VBoxContainer, w: int) -> void:
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 16)
	vb.add_child(head)
	var hv := VBoxContainer.new()
	hv.add_theme_constant_override("separation", 0)
	hv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(hv)
	var facts := ""
	if not world.mission_info.is_empty():
		facts = _mission_head(hv)
		if String(world.mission_info.get("key", "")) == "tutorial" and int(world.mission_info.get("over", 0)) == 1:
			_tutorial_done(hv)
	else:
		facts = _battle_head(hv, w)
	if world.local_team >= 0 and Online.signed_in():
		_xp_row(head)
	var fl := UiKit.mono_label(facts, 12, UiKit.DIM)
	fl.size_flags_vertical = Control.SIZE_SHRINK_END
	fl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	head.add_child(fl)


## The tutorial, played to the end: remembered, and a word on what it left
## out and where that's to be found.
func _tutorial_done(hv: VBoxContainer) -> void:
	if world.local_team >= 0:
		Settings.set_v("tutorial", Settings.TUTORIAL_DONE)
	var more := UiKit.label(Keys.fill("Not covered here: vehicles, engineers and building, your XO, doctrine, control groups and the tactical map. The Field Manual ({manual}) has them all, and Play vs AI is the place to try them."), 14, UiKit.DIM)
	more.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	more.custom_minimum_size = Vector2(520, 0)
	hv.add_child(more)


## A battle's result: who won, from the player's side. Returns the facts line.
func _battle_head(hv: VBoxContainer, w: int) -> String:
	hv.add_child(UiKit.caps("After-action report", 11, UiKit.FAINT, 600, 2))
	var t := UiKit.caps("", 34, UiKit.TEXT, 600, 4)
	if world.local_team < 0:
		t.text = "%s VICTORY" % Defs.TEAM_NAMES[w].to_upper()
		t.add_theme_color_override("font_color", Defs.TEAM_COLORS[w].lightened(0.3))
	elif w == world.local_team:
		t.text = "VICTORY"
		t.add_theme_color_override("font_color", UiKit.GOOD)
	else:
		t.text = "DEFEAT"
		t.add_theme_color_override("font_color", UiKit.BAD)
	hv.add_child(t)
	hv.add_child(UiKit.label("%s have taken the battlefield." % Defs.TEAM_NAMES[w], 14, UiKit.DIM))
	Music.sting("defeat" if world.local_team >= 0 and w != world.local_team else "victory")
	return "T+%s" % UiKit.fmt_time(world.time)


## The whole battle's figures, both sides', in the stats tabs.
func _report_tabs(vb: VBoxContainer) -> void:
	report = hud._new_stats_panel()
	report.embedded = true
	report.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vb.add_child(report)
	report.set_report(world.report)


## The footer: the service record note, and the way on.
func _footer(vb: VBoxContainer) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	vb.add_child(row)
	# the service record: saved, or sign in to keep it
	_rec_note = UiKit.label("", 13, UiKit.FAINT)
	_rec_note.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_rec_note.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_rec_note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	# a width to wrap at from the start: laid out while the report is still
	# hidden, a wrapping label with none breaks at every letter and stretches it
	_rec_note.custom_minimum_size = Vector2(380, 0)
	row.add_child(_rec_note)
	_rec_btn = _cta("Sign in", false, _sign_in_for_record)
	_rec_btn.custom_minimum_size = Vector2(130, 42)
	row.add_child(_rec_btn)
	if not Online.record_changed.is_connected(_update_record_note):
		Online.record_changed.connect(_update_record_note)
	_update_record_note()
	if not world.mission_info.is_empty() and Net.is_host():
		row.add_child(_cta("Play Again" if int(world.mission_info.get("over", 0)) == 1 else "Try Again", false, func() -> void: visible = false; Net.start_game()))
	row.add_child(_cta("Return to Menu", true, hud._leave))
	_over_row = row


## The report's buttons: the one to press next is the primary (docs/UI.md).
func _cta(text: String, primary: bool, cb: Callable) -> Button:
	var b := UiKit.button(text, "primary" if primary else "secondary", 190, 40)
	b.mouse_entered.connect(func() -> void: Sfx.ui("ui_tick", -26.0, 1.4))
	b.pressed.connect(func() -> void: Sfx.ui("click"); cb.call())
	return b


func _spaced_label(text: String, fs: int, col: Color, spacing: int) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_override("font", UiFx.spaced(700, spacing))
	l.add_theme_font_size_override("font_size", fs)
	l.add_theme_color_override("font_color", col)
	return l


func _draw_over() -> void:
	UiFx.panel(self, Rect2(Vector2.ZERO, size), 1.0)


## The end of the battle as a moment: the battlefield greys out behind a
## banner with the result (and the player's rating filling its bar), then the
## after-action report rises into its place (EndBanner).
func _end_sequence(w: int) -> void:
	var won := world.local_team < 0 or w == world.local_team
	var ban := EndBanner.new()
	ban.world = world
	if not world.mission_info.is_empty():
		var ok := int(world.mission_info.get("over", 0)) == 1
		won = ok
		ban.headline = "MISSION ACCOMPLISHED" if ok else ("RUN OVER" if bool((world.mission_info.get("hold", {}) as Dictionary).get("endless", false)) else "MISSION FAILED")
		ban.sub = String(world.mission_info.get("op", ""))
	elif world.local_team < 0:
		ban.headline = "%s VICTORY" % String(Defs.TEAM_NAMES[w]).to_upper()
		ban.sub = "Battle lasted %s" % UiKit.fmt_time(world.time)
	else:
		ban.headline = "VICTORY" if won else "DEFEAT"
		ban.sub = "%s have taken the battlefield" % Defs.TEAM_NAMES[w]
	ban.won = won
	ban.accent = (Defs.TEAM_COLORS[w] as Color).lightened(0.25) if world.local_team < 0 and world.mission_info.is_empty() else (UiKit.GOOD if won else UiKit.BAD)
	# the player's own rating, if they fought
	var r: Dictionary = world.report
	if world.local_team >= 0 and not r.is_empty():
		for c: Variant in r.get("players", []):
			if int(c.id) == world.local_peer:
				var rv := BattleStats.rating(c, (r.sides as Array)[world.local_team])
				ban.rating = rv
				ban.rating_word = UiKit.rating_word(rv)
	var host := get_parent()
	var old := host.get_node_or_null("OverGrade")
	if old:
		old.queue_free()
	var grade := EndBanner.make_grade(won)
	host.add_child(grade)
	host.move_child(grade, get_index())
	ban.grade = grade
	host.add_child(ban)
	visible = false
	ban.finished.connect(_reveal_report)


## The report rises into place under where the banner was.
func _reveal_report() -> void:
	visible = true
	UiKit.fit_center(self, Vector2(1180, 840), 30.0)
	modulate.a = 0.0
	var y := position.y
	position.y = y + 56.0
	var tw := create_tween().set_parallel(true).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.set_ignore_time_scale(true)
	tw.tween_property(self, "modulate:a", 1.0, 0.35)
	tw.tween_property(self, "position:y", y, 0.55)
	Sfx.ui("ui_whoosh", -12.0, 0.85)
	if is_instance_valid(_over_row):
		UiFx.slide_in(_over_row, 0.0, 0.4, 1.1)


## Under the after-action report: whether this battle went on the player's
## service record, and if they're signed out, a way to sign in and keep it.
func _update_record_note() -> void:
	if not is_instance_valid(_rec_note):
		return
	var st := String(Online.last_record.get("state", ""))
	_rec_btn.visible = false
	_rec_note.add_theme_color_override("font_color", UiKit.DIM)
	match st:
		"saving":
			_rec_note.text = "Saving this battle to your service record..."
		"saved":
			_rec_note.text = "This battle is on your service record (main menu > Service Record)."
			_rec_note.add_theme_color_override("font_color", UiKit.GOOD)
		"waiting":
			if Online.signed_in():
				_rec_note.text = "Couldn't reach the matchmaker: this battle goes on your service record next time it can."
				_rec_note.add_theme_color_override("font_color", UiKit.WARN)
			else:
				_rec_note.text = "Sign in to keep this battle, and every one after it, on a service record, and to earn ranks and insignia."
				_rec_btn.visible = true
		_:
			_rec_note.text = ""


func _sign_in_for_record() -> void:
	if account_panel == null:
		account_panel = AccountPanel.new()
		get_parent().add_child(account_panel)
		UiKit.fit_center(account_panel, AccountPanel.SIZE)
	account_panel.open(false, Net.my_name)


## The rank's corner of the report's header. It waits for the matchmaker to
## say what the battle was worth (Online.battle_reported): the XP, how far
## through the rank, and a promotion with the patch that comes with it.
func _xp_row(parent: Control) -> void:
	_xp_box = VBoxContainer.new()
	_xp_box.add_theme_constant_override("separation", 4)
	_xp_box.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_xp_box.custom_minimum_size = Vector2(320, 0)
	parent.add_child(_xp_box)
	_xp_box.add_child(UiKit.label("Counting your XP...", 13, UiKit.DIM))


## The XP line under the rank: what the battle earned, and why it earned less
## than it might have (the matchmaker caps a day's XP; see its README, Ranks).
static func _xp_line(gained: int, capped: bool, nxt: String) -> String:
	if gained > 0:
		return ("+%d XP (the day's limit)  \u00b7  %s" if capped else "+%d XP  \u00b7  %s") % [gained, nxt]
	if capped:
		return "No XP: you've earned the most XP a day allows. Battles count again as the day goes on"
	return "No XP: battles under two minutes don't count"


func _on_battle_reported(rep: Dictionary) -> void:
	if not is_instance_valid(_xp_box):
		return
	for c in _xp_box.get_children():
		c.queue_free()
	if rep.has("error"):
		var e := UiKit.label("Couldn't count this battle towards your rank: %s" % String(rep.error), 13, UiKit.BAD)
		e.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		e.custom_minimum_size = Vector2(320, 0)
		_xp_box.add_child(e)
		return
	var gained: int = int(rep.get("gained", 0))
	var before: int = int(rep.get("rank_before", Online.rank))
	var promoted: bool = Online.rank > before
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	_xp_box.add_child(row)
	# promoted: the new rank's patch is theirs to wear
	var id: String = ("r%02d" % Online.rank) if promoted else Online.icon
	var pic := TextureRect.new()
	pic.texture = Insignia.texture(id, 128)
	pic.custom_minimum_size = Vector2(52, 52)
	pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	pic.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	row.add_child(pic)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 1)
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_child(v)
	var rname := Insignia.rank_name(Online.rank).to_upper()
	v.add_child(_spaced_label(("PROMOTED: " + rname) if promoted else rname, 12, UiKit.GOOD if promoted else UiKit.ACCENT, 2))
	var nxt := ("%s / %s XP" % [Insignia.thousands(Online.xp - Online.rank_xp), Insignia.thousands(Online.next_xp - Online.rank_xp)]) if Online.next_xp > 0 else "Top rank"
	v.add_child(UiKit.label(_xp_line(gained, bool(rep.get("capped", false)), nxt), 14, UiKit.TEXT, 600))
	if promoted:
		var more: int = Online.rank - before - 1
		v.add_child(UiKit.label("New insignia: %s%s" % [String(Insignia.find(id).get("n", "")), (" and %d more" % more) if more > 0 else ""], 12, UiKit.DIM))
	var bar := ProgressBar.new()
	bar.show_percentage = false
	bar.custom_minimum_size = Vector2(320, 4)
	bar.max_value = maxf(1.0, Online.next_xp - Online.rank_xp) if Online.next_xp > 0 else 1.0
	bar.value = float(Online.xp - Online.rank_xp) if Online.next_xp > 0 else 1.0
	bar.add_theme_stylebox_override("background", UiKit.box(Color(1, 1, 1, 0.08), 2, Color(0, 0, 0, 0), 0, 0.0))
	bar.add_theme_stylebox_override("fill", UiKit.box(UiKit.ACCENT, 2, Color(0, 0, 0, 0), 0, 0.0))
	_xp_box.add_child(bar)


## A Holdout run's own line in the report: how far it got, at what level,
## and the command points it earned to spend in the menu.
func _holdout_head(vb: VBoxContainer) -> void:
	var aw := hud.holdout.award()
	if aw.is_empty():
		return
	var lv: Dictionary = HoldoutPerks.LEVELS[clampi(int(aw.level), 0, HoldoutPerks.LEVELS.size() - 1)]
	var held := "WAVES HELD %d" % int(aw.held) + ("/%d" % int(aw.of) if int(aw.of) > 0 else "")
	vb.add_child(UiKit.mono_label("%s  ·  NAMED ENEMIES DESTROYED %d  ·  %s" % [held, int(aw.bosses), String(lv.name).to_upper()], 12, UiKit.DIM))
	if bool(aw.played):
		var r := HBoxContainer.new()
		r.add_theme_constant_override("separation", 14)
		r.add_child(UiKit.caps("+%d command points" % int(aw.points), 16, UiKit.ACCENT, 700, 2))
		r.add_child(UiKit.mono_label("%d TO SPEND ON PERKS IN THE MENU" % int(aw.total), 12, UiKit.FAINT))
		if bool(aw.best):
			r.add_child(UiKit.caps("New best", 12, UiKit.GOOD, 700, 2))
		vb.add_child(r)


## The end of a mission: accomplished or failed and why, the headline of the
## after-action report. Returns what it cost, in a line.
func _mission_head(vb: VBoxContainer) -> String:
	var info: Dictionary = world.mission_info
	var ok := int(info.get("over", 0)) == 1
	Music.sting("victory" if ok else "defeat")
	vb.add_child(UiKit.caps(String(info.get("op", "")), 11, UiKit.FAINT, 600, 2))
	# (an endless Holdout run always ends with the HQ falling: it's over, not failed)
	var run_over := not ok and bool((info.get("hold", {}) as Dictionary).get("endless", false))
	vb.add_child(UiKit.caps("Run over" if run_over else ("Mission accomplished" if ok else "Mission failed"), 30, UiKit.GOOD if ok else (UiKit.WARN if run_over else UiKit.BAD), 600, 4))
	var s := UiKit.label(String(info.get("end", "")), 14, UiKit.TEXT)
	s.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	s.custom_minimum_size = Vector2(420, 0)
	vb.add_child(s)
	if info.has("hold") and hud.holdout != null:
		_holdout_head(vb)
	var done := 0
	var all := 0
	var optional_done := 0
	var optional_all := 0
	var optional_lines := PackedStringArray()
	for o: Variant in info.get("objs", []):
		if bool(o[7]):
			optional_all += 1
			var completed := int(o[2]) == MissionDirector.DONE
			if completed:
				optional_done += 1
			optional_lines.append(("Complete: " if completed else "Not completed: ") + String(o[1]))
			continue
		all += 1
		if int(o[2]) == MissionDirector.DONE:
			done += 1
	if optional_all > 0:
		var bonus := UiKit.mono_label("OPTIONAL OBJECTIVES %d/%d" % [optional_done, optional_all], 12, UiKit.GOOD if optional_done == optional_all else UiKit.FAINT)
		bonus.mouse_filter = Control.MOUSE_FILTER_PASS
		bonus.tooltip_text = "\n".join(optional_lines)
		vb.add_child(bonus)
	var el := float(info.get("el", 0.0))
	var lost: Array = info.get("lost", [0, 0])
	return "T+%s · OBJECTIVES %d/%d · LOST %d/%d · KILLED %d" % [UiKit.fmt_time(el), done, all, int(lost[0]), int(lost[1]), int(info.get("kills", 0))]
