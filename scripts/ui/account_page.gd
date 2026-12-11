class_name AccountPage
extends PanelContainer
## The account page, opened from your insignia or name top right. Who you are
## and how far you've come at the head, with the account's own actions (the
## record, signing out) beside it; then your callsign, as a setting; then the
## insignia to wear. Signed out it's just the collection, and the way in.
##
## (AccountPanel is the sign-in form; this is the page of the account itself.)
## It sits on the right of the menu, where the menu's other side panels do
## (Menu._attach_side_panel places it); what it asks of the menu goes by signal.

signal record_wanted  ## Service record
signal sign_out_wanted
signal sign_in_wanted
signal worn_changed  ## a new insignia is on (or the one asked for was refused)
signal said(text: String)  ## a line for under the menu

## Ranks as codes (SSG III), from the names Insignia gives them in full.
const RANK_CODES := {"Recruit": "RCT", "Private": "PVT", "Corporal": "CPL", "Sergeant": "SGT", "Staff Sergeant": "SSG",
	"Master Sergeant": "MSG", "Lieutenant": "LT", "Captain": "CPT", "Major": "MAJ", "Colonel": "COL", "Brigadier General": "BG",
	"Major General": "MG", "Lieutenant General": "LTG", "General": "GEN", "General of the Army": "GA"}


var rename_edit: LineEdit
var _head: Dictionary = {}  # the account's head: icon, name, rank, bar, xp, record
var _tiles := {}  # id -> the tile's button
var _counts := {}  # group -> its "7/50" count in the group's header
var _msg: Label
var _collection: VBoxContainer  # the collection, which steps aside while the callsign is being changed
var _total: Label  # the collection's count: unlocked of all
var _gap: Control  # holds the foot down while the collection steps aside
var _foot: HBoxContainer
var _to_draw: Array = []  # tiles still waiting for their picture (a few are drawn each frame)
var _pending := ""  # an insignia being put on, until the matchmaker answers
var _callsign_sec: VBoxContainer  # the callsign's section (signed in only)
var _callsign_row: HBoxContainer  # the setting: the callsign, what it's for, Change
var _callsign: Label
var _callsign_note: Label  # under the callsign: what it's for, or that it was just renamed
var _change: Button
var _rename_box: VBoxContainer  # the rename: the new callsign, what changing it does, and the go-ahead
var _rename_from: Label  # RENAME RAVEN TO, over the field
var _rename_len: Label  # 6/20
var _rename_msg: Label  # the rule, or what's wrong with the name typed
var _rename_go: Button


func _init() -> void:
	add_theme_stylebox_override("panel", UiKit.frame_hot(26.0, 0.9))
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 0)
	add_child(v)
	_build_head(v)
	v.add_child(UiKit.spacer(22))
	_build_callsign(v)
	_build_collection(v)
	_gap = Control.new()
	_gap.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_gap.visible = false
	v.add_child(_gap)
	v.add_child(UiKit.spacer(12))
	_build_foot(v)


## Ready to show: the collection as it stands, the callsign, and the rename
## open if `rename`.
func open(rename := false) -> void:
	_msg.text = ""
	refresh()
	_refresh_callsign()
	show_rename(rename)


## Whether the callsign's rename is open (Esc shuts it before the page).
func renaming() -> bool:
	return _rename_box.visible


## The account's title line and its head: the insignia worn, large; the
## callsign; the rank and the way to the next; the career in three figures.
func _build_head(v: VBoxContainer) -> void:
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 4)
	v.add_child(top)
	var kicker := UiKit.caps("Account", 12, UiKit.ACCENT)
	kicker.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	kicker.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	top.add_child(kicker)
	var recb := UiKit.button("Service record", "quiet", 0, 26)
	recb.pressed.connect(func() -> void: Sfx.ui("click"); record_wanted.emit())
	top.add_child(recb)
	var outb := UiKit.button("Sign out", "quiet", 0, 26)
	outb.pressed.connect(func() -> void: Sfx.ui("click"); sign_out_wanted.emit())
	top.add_child(outb)
	v.add_child(UiKit.spacer(14))

	# the head: the insignia worn, large; the callsign; the rank and the way
	# to the next; the career in three figures
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 22)
	v.add_child(head)
	var big := ins_rect(Insignia.DEFAULT, 104)
	head.add_child(big)
	var hv := VBoxContainer.new()
	hv.add_theme_constant_override("separation", 0)
	hv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hv.alignment = BoxContainer.ALIGNMENT_CENTER
	head.add_child(hv)
	var nm := UiKit.caps("", 26, UiKit.TEXT, 600, 2)
	hv.add_child(nm)
	var rk := UiKit.caps("", 12, UiKit.ACCENT)
	hv.add_child(rk)
	hv.add_child(UiKit.spacer(8))
	var br := HBoxContainer.new()
	br.add_theme_constant_override("separation", 10)
	hv.add_child(br)
	var bar := xp_bar(30, 7.0, 8.0)
	bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	br.add_child(bar)
	var xpl := UiKit.mono_label("", 11, UiKit.DIM)
	xpl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	br.add_child(xpl)
	var rec := UiKit.label("", 12, UiKit.FAINT)
	rec.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hv.add_child(rec)
	hv.add_child(UiKit.spacer(10))
	var figs := HBoxContainer.new()
	figs.add_theme_constant_override("separation", 30)
	hv.add_child(figs)
	var fig := {}
	for k: String in ["Battles", "Won", "Wearing"]:
		var fv := VBoxContainer.new()
		fv.add_theme_constant_override("separation", 0)
		fv.add_child(UiKit.caps(k, 11, UiKit.FAINT))
		var val := UiKit.mono_label("", 14, UiKit.TEXT) if k != "Wearing" else UiKit.caps("", 14, UiKit.TEXT)
		fv.add_child(val)
		figs.add_child(fv)
		fig[k] = val
	var sgn := UiKit.button("Sign in", "secondary", 0, 30)
	sgn.pressed.connect(func() -> void: Sfx.ui("click"); sign_in_wanted.emit())
	sgn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	head.add_child(sgn)
	_head = {"icon": big, "name": nm, "rank": rk, "bar": bar, "xp": xpl, "record": rec, "sign": sgn,
		"figs": figs, "battles": fig["Battles"], "won": fig["Won"], "wearing": fig["Wearing"],
		"acts": [recb, outb], "bar_row": br}


## The callsign on the account page, as a setting: what it is and what it's
## for, and Change. Change opens the rename in its place: the new name
## checked as it's typed, then what renaming keeps and what it changes, side
## by side, then the go-ahead naming the new callsign. A callsign is how other
## players know you, and the old one is free for anyone the moment it's let
## go, so it's never changed by accident.
func _build_callsign(v: VBoxContainer) -> void:
	_callsign_sec = VBoxContainer.new()
	_callsign_sec.add_theme_constant_override("separation", 0)
	v.add_child(_callsign_sec)
	_callsign_sec.add_child(UiKit.header("Callsign"))
	# the setting: the name in mono, what it's for, Change on the right
	_callsign_row = HBoxContainer.new()
	_callsign_row.add_theme_constant_override("separation", 16)
	_callsign_row.custom_minimum_size = Vector2(0, 52)
	_callsign_sec.add_child(_callsign_row)
	var rv := VBoxContainer.new()
	rv.add_theme_constant_override("separation", 2)
	rv.alignment = BoxContainer.ALIGNMENT_CENTER
	rv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_callsign_row.add_child(rv)
	_callsign = UiKit.mono_label("", 16, UiKit.TEXT)
	rv.add_child(_callsign)
	_callsign_note = UiKit.label("", 12, UiKit.FAINT)
	_callsign_note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	rv.add_child(_callsign_note)
	_change = UiKit.button("Change", "secondary", 96, 30)
	_change.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_change.pressed.connect(func() -> void: Sfx.ui("click"); show_rename(true))
	_callsign_row.add_child(_change)

	# the rename, in the setting's place
	_rename_box = VBoxContainer.new()
	_rename_box.add_theme_constant_override("separation", 0)
	_rename_box.visible = false
	_callsign_sec.add_child(_rename_box)
	_rename_box.add_child(UiKit.spacer(12))
	_rename_from = UiKit.caps("", 11, UiKit.FAINT)
	_rename_box.add_child(_rename_from)
	_rename_box.add_child(UiKit.spacer(2))
	var fr := HBoxContainer.new()
	fr.add_theme_constant_override("separation", 12)
	_rename_box.add_child(fr)
	rename_edit = LineEdit.new()
	rename_edit.max_length = 20
	rename_edit.custom_minimum_size = Vector2(300, 32)
	rename_edit.add_theme_font_override("font", UiKit.mono())
	rename_edit.add_theme_font_size_override("font_size", 16)
	rename_edit.text_changed.connect(func(_t: Variant) -> void: check_rename())
	rename_edit.text_submitted.connect(func(_t: Variant) -> void: _rename())
	fr.add_child(rename_edit)
	_rename_len = UiKit.mono_label("", 11, UiKit.FAINT)
	_rename_len.size_flags_vertical = Control.SIZE_SHRINK_END
	fr.add_child(_rename_len)
	_rename_msg = UiKit.mono_label("", 11, UiKit.FAINT)
	_rename_box.add_child(UiKit.spacer(4))
	_rename_box.add_child(_rename_msg)
	_rename_box.add_child(UiKit.spacer(16))
	# what renaming does: what stays with you, and what changes (the caution)
	var cols := HBoxContainer.new()
	cols.add_theme_constant_override("separation", 28)
	_rename_box.add_child(cols)
	cols.add_child(_rename_col("Stays with you", UiKit.DIM, [
		"Your rank and experience",
		"Your insignia",
		"Your service record",
	]))
	cols.add_child(_rename_col("▲ Changes", UiKit.WARN, [
		"Every player sees the new name, in battle and on the leaderboards.",
		"Your page on the website moves. Links to the old one stop working.",
		"Your old callsign is released. Anyone can take it.",
	]))
	_rename_box.add_child(UiKit.spacer(18))
	var cancel := UiKit.button("Cancel", "quiet")
	cancel.pressed.connect(func() -> void: Sfx.ui("click"); show_rename(false))
	_rename_go = UiKit.primary_button("Rename", 190, 36, 13)
	_rename_go.pressed.connect(func() -> void: Sfx.ui("click"); _rename())
	_rename_box.add_child(UiKit.actions(cancel, [_rename_go]))


## One side of what renaming does: a label in its colour over a line each.
func _rename_col(title: String, col: Color, lines: Array) -> VBoxContainer:
	var c := VBoxContainer.new()
	c.add_theme_constant_override("separation", 5)
	c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	c.size_flags_stretch_ratio = 0.6 if col != UiKit.WARN else 1.0
	c.add_child(UiKit.caps(title, 11, col))
	var r := ColorRect.new()
	r.color = UiKit.fa(col, 0.35)
	r.custom_minimum_size = Vector2(0, 1)
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.add_child(r)
	for t: String in lines:
		var l := UiKit.label(t, 12, UiKit.TEXT if col == UiKit.WARN else UiKit.DIM)
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		c.add_child(l)
	return c


## The collection: one header with the count, each group a line of capitals
## and what it's for, then its patches.
func _build_collection(v: VBoxContainer) -> void:
	_collection = VBoxContainer.new()
	_collection.add_theme_constant_override("separation", 0)
	_collection.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(_collection)
	_collection.add_child(UiKit.spacer(20))
	var ih := UiKit.header("Insignia", "0/0")
	_total = ih.get_node("Count")
	_collection.add_child(ih)
	_collection.add_child(UiKit.spacer(10))
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_collection.add_child(scroll)
	var list := VBoxContainer.new()
	list.add_theme_constant_override("separation", 6)
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(list)
	for g: Variant in Insignia.GROUPS:
		if list.get_child_count() > 0:
			list.add_child(UiKit.spacer(12))
		var gh := HBoxContainer.new()
		gh.add_theme_constant_override("separation", 8)
		gh.add_child(UiKit.caps(String(g[1]), 11, UiKit.DIM))
		var cnt := UiKit.mono_label("0/0", 11, UiKit.FAINT)
		gh.add_child(cnt)
		_counts[g[0]] = cnt
		var gb := UiKit.label(String(g[2]), 12, UiKit.FAINT)
		gb.clip_text = true
		gb.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		gb.tooltip_text = String(g[2])
		gb.mouse_filter = Control.MOUSE_FILTER_PASS
		gb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		gh.add_child(gb)
		list.add_child(gh)
		var flow := HFlowContainer.new()
		flow.add_theme_constant_override("h_separation", 6)
		flow.add_theme_constant_override("v_separation", 6)
		list.add_child(flow)
		for e: Dictionary in Insignia.all():
			if Insignia.group(String(e.id)) == g[0]:
				flow.add_child(_tile(e))


## The foot: Close, and the insignia under the hand (its name and what
## unlocks it) or what just happened.
func _build_foot(v: VBoxContainer) -> void:
	var foot := HBoxContainer.new()
	foot.add_theme_constant_override("separation", 10)
	v.add_child(foot)
	_foot = foot
	var close := UiKit.button("Close", "quiet")
	close.pressed.connect(func() -> void: visible = false)
	close.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	foot.add_child(close)
	_msg = UiKit.label("", 12, UiKit.DIM)
	_msg.clip_text = true
	_msg.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_msg.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_msg.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_msg.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	foot.add_child(_msg)


## One insignia in the collection. Its picture is drawn a few frames later
## (_process), so opening the collection never stalls the menu.
func _tile(e: Dictionary) -> Button:
	var id := String(e.id)
	var b := Button.new()
	b.custom_minimum_size = Vector2(54, 54)
	b.focus_mode = Control.FOCUS_NONE
	var tr_v := ins_rect("", 46)
	tr_v.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	tr_v.offset_left = 4
	tr_v.offset_top = 4
	tr_v.offset_right = -4
	tr_v.offset_bottom = -4
	tr_v.name = "Pic"
	b.add_child(tr_v)
	var lock := LockGlyph.new()
	lock.name = "Lock"
	lock.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lock.anchor_left = 1.0
	lock.anchor_right = 1.0
	lock.offset_left = -16
	lock.offset_top = 4
	lock.offset_right = -4
	lock.offset_bottom = 19
	b.add_child(lock)
	b.pressed.connect(func() -> void: _pick(id))
	# detail is one hover away (docs/UI.md): the name and how it's had, in the foot
	b.mouse_entered.connect(func() -> void: _hover(id))
	b.mouse_exited.connect(func() -> void:
		if _msg.get_meta("hover", "") == id:
			_msg.text = "")
	_tiles[id] = b
	_to_draw.append(id)
	return b


func _process(_dt: float) -> void:
	# the collection's pictures, a few each frame while it's open
	if visible and not _to_draw.is_empty():
		for i in mini(8, _to_draw.size()):
			var id: String = _to_draw.pop_front()
			var t: Button = _tiles[id]
			(t.get_node("Pic") as TextureRect).texture = Insignia.texture(id, 128)


## The collection as it stands: what's unlocked, what's worn.
func refresh() -> void:
	var on := Online.signed_in()
	var rank := Online.rank if on else 0
	var worn := _pending if _pending != "" else (Online.icon if on else "")
	var h := _head
	(h.icon as TextureRect).texture = Insignia.texture(worn if worn != "" else Insignia.DEFAULT, 128)
	(h.icon as TextureRect).modulate = Color.WHITE if on else Color(1, 1, 1, 0.45)
	(h.sign as Button).visible = not on
	for b: Button in h.acts:
		b.visible = on
	(h.bar_row as Control).visible = on
	(h.figs as Control).visible = on
	(h.record as Label).visible = not on
	_callsign_sec.visible = on
	if on:
		(h.name as Label).text = Online.callsign
		(h.rank as Label).text = "%s  \u00b7  RANK %d OF %d" % [Insignia.rank_name(rank).to_upper(), rank, Insignia.MAX_RANK]
		(h.xp as Label).text = xp_text() + ("" if Online.next_xp < 0 else "  \u00b7  %s TO %s" % [Insignia.thousands(Online.next_xp - Online.xp), rank_code(rank + 1)])
		(h.battles as Label).text = "%d" % Online.fought
		(h.won as Label).text = "%d" % Online.wins
		(h.wearing as Label).text = String(Insignia.find(worn).get("n", "")).to_upper()
		if not _rename_box.visible:
			_callsign.text = Online.callsign
	else:
		(h.name as Label).text = "Not signed in"
		(h.rank as Label).text = ""
		(h.record as Label).text = "Sign in and play: every battle earns XP, and a win half as much again. Fifty ranks from Recruit to General of the Army, each with its own patch."
	set_bar(h.bar as Range)
	var have := {}
	var total := {}
	for e: Dictionary in Insignia.all():
		var id := String(e.id)
		var g := Insignia.group(id)
		var unlocked := Insignia.unlocked(id, rank)
		total[g] = int(total.get(g, 0)) + 1
		if unlocked:
			have[g] = int(have.get(g, 0)) + 1
		var t: Button = _tiles[id]
		var sel := id == worn
		# square tiles on a hairline: the one worn edged in the accent, the
		# locked ones sunk into the ink
		var bg := UiKit.fa(UiKit.TEXT, 0.03) if unlocked else UiKit.fa(UiKit.INK, 0.5)
		var edge := UiKit.ACCENT if sel else (UiKit.LINE if unlocked else UiKit.fa(UiKit.LINE, 0.5))
		var hov := UiKit.boxc(UiKit.fa(UiKit.TEXT, 0.07 if unlocked else 0.04), 0, UiKit.ACCENT if sel else (UiKit.RULE2 if unlocked else UiKit.LINE), 2 if sel else 1, 0.0)
		t.add_theme_stylebox_override("normal", UiKit.boxc(bg, 0, edge, 2 if sel else 1, 0.0))
		t.add_theme_stylebox_override("hover", hov)
		t.add_theme_stylebox_override("pressed", hov)
		(t.get_node("Pic") as TextureRect).modulate = Color.WHITE if unlocked else Color(0.5, 0.5, 0.5, 0.55)
		(t.get_node("Lock") as Control).visible = not unlocked
		var how := "Wearing it." if sel else Insignia.unlock_text(id)
		if unlocked and not sel:
			how += " Click to wear it." if on else " Sign in to wear it."
		t.tooltip_text = "%s\n%s\n%s" % [String(e.n), String(e.d), how]
	var n_have := 0
	var n_all := 0
	for g: Variant in Insignia.GROUPS:
		(_counts[g[0]] as Label).text = "%d/%d" % [int(have.get(g[0], 0)), int(total.get(g[0], 0))]
		n_have += int(have.get(g[0], 0))
		n_all += int(total.get(g[0], 0))
	_total.text = "%d/%d UNLOCKED" % [n_have, n_all]


## The setting as it stands: the callsign, and a line under it (what it's for,
## or what just happened to it).
func _refresh_callsign(note := "", good := false) -> void:
	_callsign.text = Online.callsign
	_callsign_note.text = note if note != "" else "How other players know you. No one else can take it while it's yours."
	_callsign_note.add_theme_color_override("font_color", UiKit.GOOD if good else UiKit.FAINT)


## The rename open (or shut): it takes the setting's place, and the
## collection steps aside while it's open, so only the decision is on screen.
func show_rename(on: bool) -> void:
	on = on and Online.signed_in()
	_rename_box.visible = on
	_callsign_row.visible = not on
	if _collection:
		_collection.visible = not on
		_gap.visible = on
		_foot.visible = not on  # (one way out while it's open: Cancel, or Esc)
	if on:
		_rename_from.text = "RENAME %s TO" % Online.callsign.to_upper()
		rename_edit.text = Online.callsign
		check_rename()
		rename_edit.grab_focus()
		rename_edit.select_all()
		UiFx.slide_in(_rename_box, 4.0, 0.12)
	elif rename_edit and rename_edit.has_focus():
		rename_edit.release_focus()


## The go-ahead only for a name that could be one (the matchmaker's rule:
## 3-20 letters, digits, spaces, _ . or -) and isn't the one you have; it
## names the callsign you'd become, so the click says what it does.
func check_rename() -> String:
	var want := rename_edit.text.strip_edges()
	var why := ""
	if want.length() < 3:
		why = "AT LEAST 3 CHARACTERS"
	else:
		for c in want:
			if not (c in " _.-" or (c >= "a" and c <= "z") or (c >= "A" and c <= "Z") or (c >= "0" and c <= "9")):
				why = "LETTERS, DIGITS, SPACES, _ . - ONLY"
				break
	var same := want == Online.callsign
	_rename_go.disabled = same or why != ""
	_rename_go.text = "RENAME" if _rename_go.disabled else "RENAME TO %s" % want.to_upper()
	_rename_len.text = "%d/20" % want.length()
	_rename_msg.text = why if why != "" else ("YOUR CALLSIGN NOW" if same else "3-20 · LETTERS, DIGITS, SPACES, _ . -")
	_rename_msg.add_theme_color_override("font_color", UiKit.BAD if why != "" else UiKit.FAINT)
	return why


func _rename() -> void:
	if not Online.signed_in() or _rename_go.disabled:
		return
	var want := rename_edit.text.strip_edges()
	var was := Online.callsign
	_rename_go.disabled = true
	_rename_go.text = "RENAMING..."
	rename_edit.editable = false
	var r: Dictionary = await Online.rename(want)
	rename_edit.editable = true
	if r.ok:
		# (account_changed has put the new name everywhere)
		show_rename(false)
		_refresh_callsign("Renamed from %s. Other players see %s from your next battle." % [was, Online.callsign], true)
		said.emit("You are now %s." % Online.callsign)
	else:
		check_rename()
		_rename_msg.text = String(r.error).to_upper()
		_rename_msg.add_theme_color_override("font_color", UiKit.BAD)


func _hover(id: String) -> void:
	var e := Insignia.find(id)
	var on := Online.signed_in()
	var how := "Wearing it." if on and id == Online.icon else Insignia.unlock_text(id)
	if on and id != Online.icon and Insignia.unlocked(id, Online.rank):
		how = "Click to wear it."
	_msg.text = "%s  \u00b7  %s" % [String(e.n).to_upper(), how]
	_msg.set_meta("hover", id)


## Put an insignia on: shown at once, and taken back if the matchmaker says no.
func _pick(id: String) -> void:
	var e := Insignia.find(id)
	_msg.set_meta("hover", "")  # (what the click did stays when the hand moves on)
	if not Online.signed_in():
		_msg.text = "Sign in to wear an insignia. Every account starts with the ten starter patches."
		return
	if not Insignia.unlocked(id, Online.rank):
		_msg.text = "%s: %s" % [String(e.n), Insignia.unlock_text(id)]
		return
	if id == Online.icon or _pending != "":
		return
	Sfx.ui("click")
	_pending = id
	_msg.text = "Wearing %s." % String(e.n)
	refresh()
	var r: Dictionary = await Online.set_icon(id)
	_pending = ""
	if not r.ok:
		_msg.text = String(r.error)
	refresh()
	worn_changed.emit()


## An insignia as a picture `px` across ("" for none yet).
static func ins_rect(id: String, px: int) -> TextureRect:
	var rect := TextureRect.new()
	rect.texture = Insignia.texture(id, 128) if id != "" else null
	rect.custom_minimum_size = Vector2(px, px)
	rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	rect.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rect.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return rect


## The way through a rank as a counted bar of `steps` steps.
static func xp_bar(steps: int, sw := 5.0, h := 6.0) -> StepBar:
	var bar := StepBar.new()
	bar.count = steps
	bar.step_w = sw
	bar.step_h = h
	bar.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	return bar


## How far through the rank the player is (full at the top rank).
static func set_bar(bar: Range) -> void:
	var top := Online.next_xp < 0
	bar.max_value = 1.0 if top else maxf(1.0, Online.next_xp - Online.rank_xp)
	bar.value = (1.0 if top else float(Online.xp - Online.rank_xp)) if Online.signed_in() else 0.0


static func xp_text() -> String:
	if Online.next_xp < 0:
		return "%s XP \u00b7 TOP RANK" % Insignia.thousands(Online.xp)
	return "%s/%s XP" % [Insignia.thousands(Online.xp - Online.rank_xp), Insignia.thousands(Online.next_xp - Online.rank_xp)]


## A rank as a code: SSG III for Staff Sergeant III, GEN for General.
static func rank_code(r: int) -> String:
	var n := Insignia.rank_name(r)
	var grade := ""
	var sp := n.rfind(" ")
	if sp > 0 and n.substr(sp + 1) in ["I", "II", "III", "IV", "V"]:
		grade = n.substr(sp)
		n = n.substr(0, sp)
	return String(RANK_CODES.get(n, n.to_upper())) + grade


## A small padlock on the insignia not yet unlocked: square, like everything
## else (a shackle over a body with a slot for the key), on a dark edge.
class LockGlyph extends Control:
	func _draw() -> void:
		var w := size.x
		var h := size.y
		var body := Rect2(w * 0.1, h * 0.46, w * 0.8, h * 0.5)
		var arch := PackedVector2Array([Vector2(w * 0.28, h * 0.46), Vector2(w * 0.28, h * 0.12), Vector2(w * 0.72, h * 0.12), Vector2(w * 0.72, h * 0.46)])
		draw_polyline(arch, Color(0, 0, 0, 0.85), 4.0)
		draw_polyline(arch, UiKit.DIM, 2.0)
		draw_rect(body.grow(1.0), Color(0, 0, 0, 0.85))
		draw_rect(body, UiKit.DIM)
		draw_rect(Rect2(w * 0.45, h * 0.6, w * 0.1, h * 0.2), UiKit.INK)
