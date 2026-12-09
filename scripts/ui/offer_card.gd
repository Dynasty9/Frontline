class_name OfferCard
extends Button
## One Holdout offer between waves, drawn in Signal (docs/UI.md): ink with
## corner ticks, a map-symbol glyph for what it brings, the name in capitals,
## a line of prose, and its cost or size as a mono code at the foot. Hovered,
## its ticks and name light in the accent and PICK shows.

const W := 252.0
const H := 138.0
const PAD := 14.0

var glyph := "kit"
var kind := "kit"
var title := ""
var code := ""
var _body: Label


func _init() -> void:
	custom_minimum_size = Vector2(W, H)
	focus_mode = Control.FOCUS_NONE
	flat = true
	text = ""
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	for s: String in ["normal", "hover", "pressed", "hover_pressed", "focus", "disabled"]:
		add_theme_stylebox_override(s, StyleBoxEmpty.new())
	_body = Label.new()
	_body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_body.add_theme_font_override("font", UiKit.font(400))
	_body.add_theme_font_size_override("font_size", 12)
	_body.add_theme_color_override("font_color", UiKit.DIM)
	_body.add_theme_constant_override("line_spacing", 1)
	_body.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_body.max_lines_visible = 3
	_body.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_body.position = Vector2(PAD, 62)
	_body.size = Vector2(W - PAD * 2.0, 46)
	add_child(_body)
	mouse_entered.connect(func() -> void:
		Sfx.ui("hover")
		queue_redraw())
	mouse_exited.connect(queue_redraw)


## cd: [id, kind, title, text, code, glyph] as Holdout.info sends it.
func set_offer(cd: Array) -> void:
	kind = String(cd[1])
	title = String(cd[2])
	_body.text = String(cd[3])
	code = String(cd[4]) if cd.size() > 4 else ""
	glyph = String(cd[5]) if cd.size() > 5 else kind
	tooltip_text = String(cd[3])
	queue_redraw()


func _kind_word() -> String:
	match glyph:
		"armour":
			return "ARMOUR"
		"infantry", "unit":
			return "INFANTRY"
		"fires":
			return "FIRE SUPPORT"
		"supply":
			return "SUPPLY"
		"village":
			return "POSITION"
	return "EQUIPMENT"


func _draw() -> void:
	var hot := is_hovered() and not disabled
	var r := Rect2(Vector2.ZERO, size)
	draw_rect(r, UiKit.panel_shade(1.0, 0.86))
	draw_rect(r, UiKit.fa(UiKit.TEXT, 0.05 if hot else 0.025))
	UiKit.ticks(self, r, UiKit.ACCENT if hot else UiKit.RULE2, UiKit.TICK_ARM, 0.0, 1.0 if not hot else 2.0)
	# the symbol, and what kind of help it is
	var g := Rect2(PAD, PAD, 30, 20)
	_glyph(g, UiKit.ACCENT if hot else UiKit.TEXT)
	UiKit.caps_at(self, Vector2(PAD + 40, PAD + 15), _kind_word(), 10, UiKit.FAINT, false)
	# the name
	var tf := UiKit.cond(700, 1)
	var tt := title.to_upper()
	var ts := 16
	while ts > 12 and tf.get_string_size(tt, HORIZONTAL_ALIGNMENT_LEFT, -1, ts).x > size.x - PAD * 2.0:
		ts -= 1
	UiKit.text_f(self, tf, Vector2(PAD, 54), tt, ts, UiKit.ACCENT if hot else UiKit.TEXT, HORIZONTAL_ALIGNMENT_LEFT, size.x - PAD * 2.0, false)
	# the foot: a hairline, the code and, hovered, PICK
	var fy := size.y - 24.0
	draw_line(Vector2(PAD, fy), Vector2(size.x - PAD, fy), UiKit.LINE, 1.0)
	UiKit.mono_at(self, Vector2(PAD, size.y - 9.0), code, 11, UiKit.TEXT if hot else UiKit.DIM, false)
	if hot:
		var pw := UiKit.caps_w("PICK ›", 11)
		UiKit.caps_at(self, Vector2(size.x - PAD - pw, size.y - 9.0), "PICK ›", 11, UiKit.ACCENT, false)


## A map symbol in the style of the unit frames on the map: a hairline box with
## what's in it saying what it is.
func _glyph(g: Rect2, col: Color) -> void:
	var lw := 1.5
	var c := g.get_center()
	match glyph:
		"infantry", "unit":
			draw_rect(g, col, false, lw)
			draw_line(g.position, g.end, col, lw)
			draw_line(Vector2(g.position.x, g.end.y), Vector2(g.end.x, g.position.y), col, lw)
		"armour":
			draw_rect(g, col, false, lw)
			var pts := PackedVector2Array()
			for i in 25:
				var an := i * TAU / 24.0
				pts.append(c + Vector2(cos(an) * g.size.x * 0.32, sin(an) * g.size.y * 0.28))
			draw_polyline(pts, col, lw, true)
		"fires":
			draw_rect(g, col, false, lw)
			draw_circle(c, 3.0, col)
		"supply":
			draw_rect(g, col, false, lw)
			draw_line(Vector2(g.position.x, g.end.y - 5.0), Vector2(g.end.x, g.end.y - 5.0), col, lw)
		"village":
			draw_rect(g, col, false, lw)
			draw_colored_polygon(PackedVector2Array([c + Vector2(-7, 5), c + Vector2(0, -6), c + Vector2(7, 5)]), col)
		_:
			for i in 2:
				var y := c.y + 4.0 - i * 6.0
				draw_polyline(PackedVector2Array([Vector2(c.x - 9, y), Vector2(c.x, y - 5), Vector2(c.x + 9, y)]), col, 2.0, true)
