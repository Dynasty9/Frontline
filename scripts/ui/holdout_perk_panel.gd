class_name HoldoutPerkPanel
extends PanelContainer
## The Holdout perk trees, in the menu: one side's command points, and its
## three branches of four perks side by side, each to be bought in order from
## the top. A perk owned is filled with the accent; the next one in a branch,
## if the points run to it, is outlined; the rest wait, dim, with what they
## need. A reset hands every point back. (HoldoutPerks keeps them.)

signal closed

var side := 0
var _body: VBoxContainer
var _seg: UiSeg


func _init() -> void:
	add_theme_stylebox_override("panel", UiKit.frame_hot(28.0, 0.94))
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 0)
	add_child(v)
	v.add_child(UiKit.caps("Holdout", 12, UiKit.ACCENT))
	v.add_child(_gap(18))
	v.add_child(UiKit.header("Perk trees"))
	v.add_child(_gap(10))
	var intro := UiKit.label("Every run earns command points: for each wave held, each named enemy destroyed, and for winning, more on the harder levels. Spend them here between runs. Each side has its own.", 13, UiKit.DIM)
	intro.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	intro.custom_minimum_size = Vector2(520, 0)
	v.add_child(intro)
	v.add_child(_gap(12))
	_seg = UiSeg.make(["Coalition", "Rebels"], side)
	_seg.changed.connect(func(i: int) -> void: side = i; refresh())
	v.add_child(_seg)
	v.add_child(_gap(14))
	_body = VBoxContainer.new()
	_body.add_theme_constant_override("separation", 10)
	_body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(_body)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	var back := UiKit.button("Back", "quiet")
	back.pressed.connect(func() -> void: Sfx.ui("click"); closed.emit())
	row.add_child(back)
	var fill := Control.new()
	fill.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(fill)
	var reset := UiKit.button("Reset perks", "secondary", 150, 36)
	reset.tooltip_text = "Hand back every perk of this side for its points, to spend another way."
	reset.pressed.connect(func() -> void:
		Sfx.ui("click")
		HoldoutPerks.reset(side)
		refresh())
	row.add_child(reset)
	v.add_child(row)


func _gap(h: float) -> Control:
	var g := Control.new()
	g.custom_minimum_size = Vector2(0, h)
	g.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return g


func open(s: int) -> void:
	side = s
	_seg.select(s)
	refresh()


## Lays the trees out afresh, as they stand.
func refresh() -> void:
	for c: Node in _body.get_children():
		c.queue_free()
	var pts := HoldoutPerks.points(side)
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 12)
	var big := Label.new()
	big.text = "%03d" % pts
	big.add_theme_font_override("font", UiKit.mono(700))
	big.add_theme_font_size_override("font_size", 34)
	big.add_theme_color_override("font_color", UiKit.ACCENT if pts > 0 else UiKit.DIM)
	head.add_child(big)
	var pl := VBoxContainer.new()
	pl.add_theme_constant_override("separation", 0)
	pl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	pl.add_child(UiKit.caps("Command points", 11, UiKit.DIM))
	pl.add_child(UiKit.caps("to spend", 11, UiKit.FAINT))
	head.add_child(pl)
	var fill := Control.new()
	fill.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(fill)
	var b := HoldoutPerks.best(side, false)
	var be := HoldoutPerks.best(side, true)
	var bv := VBoxContainer.new()
	bv.add_theme_constant_override("separation", 0)
	bv.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var lvl := (" " + String((HoldoutPerks.LEVELS[int(b[1])] as Dictionary).name).to_upper()) if int(b[0]) > 0 else ""
	var r1 := UiKit.mono_label("BEST %02d/12%s" % [int(b[0]), lvl], 11, UiKit.TEXT if int(b[0]) > 0 else UiKit.FAINT)
	r1.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	bv.add_child(r1)
	var r2 := UiKit.mono_label("ENDLESS %02d" % int(be[0]), 11, UiKit.DIM if int(be[0]) > 0 else UiKit.FAINT)
	r2.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	bv.add_child(r2)
	head.add_child(bv)
	_body.add_child(head)
	_body.add_child(_gap(4))
	var cols := HBoxContainer.new()
	cols.add_theme_constant_override("separation", 22)
	_body.add_child(cols)
	var have := HoldoutPerks.owned(side)
	for br: Array in HoldoutPerks.BRANCHES[side]:
		var col := VBoxContainer.new()
		col.add_theme_constant_override("separation", 12)
		col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var perks := HoldoutPerks.PERKS.filter(func(p: Dictionary) -> bool: return String(p.branch) == String(br[0]))
		perks.sort_custom(func(a: Dictionary, c: Dictionary) -> bool: return int(a.tier) < int(c.tier))
		var n := perks.filter(func(p: Dictionary) -> bool: return String(p.id) in have).size()
		col.add_child(UiKit.header(String(br[1]), "%d/%d" % [n, perks.size()]))
		var prev := true
		for p: Dictionary in perks:
			var node := _perk(p, have)
			node.link = 1 if prev and node.own else (0 if prev or node.own else -1)
			if col.get_child_count() == 1:
				node.link = -2
			prev = node.own
			col.add_child(node)
		cols.add_child(col)
	UiMotion.stagger(cols.get_children(), Vector2(0, 1))


func _perk(p: Dictionary, have: Array) -> PerkNode:
	var id := String(p.id)
	var why := HoldoutPerks.cannot(side, id)
	var b := PerkNode.new()
	b.own = id in have
	b.can = why == ""
	b.title = HoldoutPerks.title(id, side)
	b.cost = int(p.cost)
	b.tier = int(p.tier)
	b.set_body(HoldoutPerks.text(id, side))
	b.disabled = b.own or not b.can
	b.tooltip_text = "Owned." if b.own else ("Buy for %d points." % b.cost if b.can else why)
	b.pressed.connect(func() -> void:
		if HoldoutPerks.buy(side, id):
			Sfx.ui("objective_done")
			refresh())
	return b


## One perk in a tree, drawn in Signal: owned ones carry a GOOD edge down
## their left and OWNED; the one that can be bought now has accent ticks and
## its price; the rest are faint, with a lock. A hairline joins each to the
## one above it, lit once both are owned.
class PerkNode:
	extends Button
	var own := false
	var can := false
	var title := ""
	var cost := 0
	var tier := 1
	var link := 0  # -2 none (the first), 1 lit, 0 resting, -1 faint
	var _body: Label

	func _init() -> void:
		custom_minimum_size = Vector2(196, 90)
		focus_mode = Control.FOCUS_NONE
		flat = true
		for s: String in ["normal", "hover", "pressed", "hover_pressed", "focus", "disabled"]:
			add_theme_stylebox_override(s, StyleBoxEmpty.new())
		_body = Label.new()
		_body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_body.add_theme_font_override("font", UiKit.font(400))
		_body.add_theme_font_size_override("font_size", 11)
		_body.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_body.max_lines_visible = 3
		_body.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		_body.position = Vector2(14, 40)
		_body.size = Vector2(168, 44)
		add_child(_body)
		mouse_entered.connect(queue_redraw)
		mouse_exited.connect(queue_redraw)

	func set_body(t: String) -> void:
		_body.text = t

	func _draw() -> void:
		var hot := is_hovered() and can and not own
		var r := Rect2(Vector2.ZERO, size)
		_body.add_theme_color_override("font_color", UiKit.DIM if own or can else UiKit.FAINT)
		if link > -2:
			var lc := UiKit.GOOD if link == 1 else (UiKit.RULE2 if link == 0 else UiKit.LINE)
			draw_line(Vector2(22, -12), Vector2(22, 0), lc, 1.0)
		draw_rect(r, UiKit.panel_shade(1.0, 0.8 if own or can else 0.55))
		if own:
			draw_rect(r, UiKit.fa(UiKit.GOOD, 0.06))
			draw_rect(Rect2(0, 0, 2, size.y), UiKit.GOOD)
		elif hot:
			draw_rect(r, UiKit.fa(UiKit.ACCENT, 0.07))
		if own:
			UiKit.ticks(self, r, UiKit.fa(UiKit.GOOD, 0.6), UiKit.TICK_ARM, 0.0)
		elif can:
			UiKit.ticks(self, r, UiKit.ACCENT, UiKit.TICK_ARM, 0.0, 2.0 if hot else 1.0)
		else:
			UiKit.ticks(self, r, UiKit.LINE, UiKit.TICK_ARM, 0.0)
		# tier, name, and on the right what it costs or that it's owned
		UiKit.mono_at(self, Vector2(14, 22), "T%d" % (tier + 1), 10, UiKit.FAINT, false)
		var tc := UiKit.GOOD if own else (UiKit.ACCENT if hot else (UiKit.TEXT if can else UiKit.DIM))
		var tf := UiKit.cond(700, 1)
		var tt := title.to_upper()
		var ts := 13
		while ts > 10 and tf.get_string_size(tt, HORIZONTAL_ALIGNMENT_LEFT, -1, ts).x > size.x - 100.0:
			ts -= 1
		UiKit.text_f(self, tf, Vector2(36, 22), tt, ts, tc, HORIZONTAL_ALIGNMENT_LEFT, -1, false)
		var tag := "OWNED" if own else "%d CP" % cost
		var col := UiKit.GOOD if own else (UiKit.ACCENT if can else UiKit.FAINT)
		var w := UiKit.mono_w(tag, 11)
		UiKit.mono_at(self, Vector2(size.x - 12.0 - w, 22), tag, 11, col, false)
		if not own and not can:
			var lx := size.x - 30.0 - w
			draw_arc(Vector2(lx + 4.0, 14.0), 3.0, PI, TAU, 10, UiKit.FAINT, 1.0, true)
			draw_rect(Rect2(lx, 14.0, 8.0, 7.0), UiKit.FAINT)
		draw_line(Vector2(14, 30), Vector2(size.x - 12.0, 30), UiKit.LINE, 1.0)
