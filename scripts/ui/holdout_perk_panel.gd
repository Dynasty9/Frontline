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
	add_theme_stylebox_override("panel", UiKit.frame_hot(26.0, 0.9))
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
	head.add_child(UiKit.caps("%d" % pts, 26, UiKit.ACCENT, 700, 1))
	var pl := UiKit.caps("command points to spend", 11, UiKit.FAINT)
	pl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	head.add_child(pl)
	var fill := Control.new()
	fill.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(fill)
	var b := HoldoutPerks.best(side, false)
	var be := HoldoutPerks.best(side, true)
	var bl := UiKit.mono_label("BEST  %d/12%s  ·  ENDLESS %d" % [int(b[0]), (" " + String((HoldoutPerks.LEVELS[int(b[1])] as Dictionary).name).to_upper()) if int(b[0]) > 0 else "", int(be[0])], 11, UiKit.DIM)
	bl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	head.add_child(bl)
	_body.add_child(head)
	var cols := HBoxContainer.new()
	cols.add_theme_constant_override("separation", 12)
	_body.add_child(cols)
	var have := HoldoutPerks.owned(side)
	for br: Array in HoldoutPerks.BRANCHES[side]:
		var col := VBoxContainer.new()
		col.add_theme_constant_override("separation", 8)
		col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		col.add_child(UiKit.caps(String(br[1]), 12, UiKit.TEXT, 700, 2))
		var perks := HoldoutPerks.PERKS.filter(func(p: Dictionary) -> bool: return String(p.branch) == String(br[0]))
		perks.sort_custom(func(a: Dictionary, c: Dictionary) -> bool: return int(a.tier) < int(c.tier))
		for p: Dictionary in perks:
			col.add_child(_perk(p, have))
		cols.add_child(col)


func _perk(p: Dictionary, have: Array) -> Button:
	var id := String(p.id)
	var own := id in have
	var why := HoldoutPerks.cannot(side, id)
	var can := why == ""
	var b := Button.new()
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(176, 104)
	var fill := UiKit.fa(UiKit.ACCENT, 0.16) if own else UiKit.PANEL
	var edge := UiKit.ACCENT if own or can else UiKit.LINE
	b.add_theme_stylebox_override("normal", UiKit.box(fill, 0, edge, 1, 10.0))
	b.add_theme_stylebox_override("disabled", UiKit.box(fill, 0, edge, 1, 10.0))
	var hot := UiKit.box(UiKit.fa(UiKit.ACCENT, 0.1), 0, UiKit.ACCENT, 1, 10.0)
	for st: String in ["hover", "pressed", "hover_pressed"]:
		b.add_theme_stylebox_override(st, hot)
	b.disabled = not can
	var v := VBoxContainer.new()
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_theme_constant_override("separation", 3)
	v.position = Vector2(10, 8)
	v.size = b.custom_minimum_size - Vector2(20, 16)
	var top := HBoxContainer.new()
	top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var t := UiKit.caps(HoldoutPerks.title(id, side), 12, UiKit.ACCENT if own else (UiKit.TEXT if can else UiKit.DIM), 700)
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(t)
	top.add_child(UiKit.mono_label("OWNED" if own else "%d" % int(p.cost), 11, UiKit.GOOD if own else (UiKit.ACCENT if can else UiKit.FAINT)))
	v.add_child(top)
	var body := UiKit.label(HoldoutPerks.text(id, side), 11, UiKit.DIM if own or can else UiKit.FAINT)
	body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	body.custom_minimum_size = Vector2(156, 0)
	v.add_child(body)
	for l: Control in [top, t, body]:
		l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(v)
	b.tooltip_text = "Owned." if own else ("Buy for %d points." % int(p.cost) if can else why)
	b.pressed.connect(func() -> void:
		if HoldoutPerks.buy(side, id):
			Sfx.ui("objective_done")
			refresh())
	return b
