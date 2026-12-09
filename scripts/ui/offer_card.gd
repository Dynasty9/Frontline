class_name OfferCard
extends Button
## One Holdout offer between waves, drawn in Signal (docs/UI.md): ink with
## corner ticks, a field at the top with the offer's map symbol large in it,
## what kind of help it is, the name in capitals, a line of prose, and what it
## brings as a mono code at the foot.
##
## It's dealt like a signal coming in: after its delay the card scans on from
## the top in four cut steps with a bright line at the edge, its symbol
## flickers on and its name types on. Hovered, it stands up a few pixels and
## its ticks, field and name light in the accent. Picked, it's stamped.

const H := 248.0
const PAD := 16.0
const FIELD_H := 86.0
const SCAN := [0.0, 0.035, 0.07, 0.105, 0.14]  # the reveal's cut steps (s)

var glyph := "kit"
var kind := "kit"
var title := ""
var code := ""
## The interface's own clock, in seconds of frames drawn (HudHoldout steps it):
## it keeps the deal's motion exact in a recording, whatever the battle's speed.
static var clock := 0.0

var picked := false  # stamped (the side took it)
var _body: Label
var _born := 0.0  # when its reveal begins (ticks, s)
var _hot := false


func _init() -> void:
	custom_minimum_size = Vector2(224, H)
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
	_body.visible = false
	add_child(_body)
	mouse_entered.connect(func() -> void:
		if _revealed() and not disabled:
			Sfx.ui("click", -18.0, 1.6)
		queue_redraw())
	mouse_exited.connect(queue_redraw)
	resized.connect(_lay_out)


## cd: [id, kind, title, text, code, glyph] as Holdout.info sends it; `delay`
## is when, after now, it's dealt.
func set_offer(cd: Array, delay := 0.0) -> void:
	kind = String(cd[1])
	title = String(cd[2])
	_body.text = String(cd[3])
	code = String(cd[4]) if cd.size() > 4 else ""
	glyph = String(cd[5]) if cd.size() > 5 else kind
	_born = _now() + (0.0 if UiMotion.reduced() else delay)
	queue_redraw()


func _now() -> float:
	return clock


func _revealed() -> bool:
	return _now() - _born >= float(SCAN[SCAN.size() - 1])


func _lay_out() -> void:
	_body.position = Vector2(PAD, FIELD_H + 66.0)
	_body.size = Vector2(size.x - PAD * 2.0, 50.0)


func _process(_dt: float) -> void:
	_hot = is_hovered() and not disabled and _revealed()
	if _now() - _born < 0.6 or picked or _hot:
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
	var age := _now() - _born
	if age < 0.0:
		_body.visible = false
		return
	# the reveal: how far down the card is on, in cut steps
	var step := 0
	for i: int in SCAN.size():
		if age >= float(SCAN[i]):
			step = i
	var on := float(step) / float(SCAN.size() - 1)
	var hot := _hot and not picked
	var lit := hot or picked
	var lift := -6.0 if hot else 0.0
	var r := Rect2(Vector2(0, lift), size)
	var shown := Rect2(r.position, Vector2(r.size.x, maxf(2.0, r.size.y * on)))
	var acc := UiKit.GOOD if picked else UiKit.ACCENT
	draw_rect(shown, UiKit.panel_shade(1.0, 0.9))
	if on < 1.0:
		# the edge of the scan, bright
		draw_rect(Rect2(shown.position.x, shown.end.y - 2.0, shown.size.x, 2.0), UiKit.ACCENT)
		_body.visible = false
		return
	_body.position.y = FIELD_H + 66.0 + lift
	# the field: a lighter ink, a fine hatch like a plotting sheet, and the
	# symbol large in it
	var f := Rect2(r.position, Vector2(r.size.x, FIELD_H))
	draw_rect(f, UiKit.fa(acc if lit else UiKit.TEXT, 0.09 if lit else 0.04))
	var hx := 6.0
	while hx < f.size.x:
		draw_line(Vector2(f.position.x + hx, f.position.y), Vector2(f.position.x + hx, f.end.y), UiKit.fa(UiKit.TEXT, 0.035), 1.0)
		hx += 12.0
	draw_line(Vector2(f.position.x, f.end.y), Vector2(f.end.x, f.end.y), UiKit.fa(acc, 0.7) if lit else UiKit.LINE, 1.0)
	var gflick := age > 0.17 and age < 0.22 and not UiMotion.reduced()
	if not gflick:
		_glyph(Rect2(f.get_center() + Vector2(-34, -18), Vector2(68, 44)), acc if lit else UiKit.TEXT, 2.0)
	UiKit.caps_at(self, Vector2(PAD, f.position.y + 22.0), _kind_word(), 10, acc if lit else UiKit.FAINT, false)
	# the name, typed on, as big as fits
	var tf := UiKit.cond(700, 1)
	var tt := title.to_upper()
	var ts := 20
	while ts > 13 and tf.get_string_size(tt, HORIZONTAL_ALIGNMENT_LEFT, -1, ts).x > size.x - PAD * 2.0:
		ts -= 1
	var t0 := float(SCAN[SCAN.size() - 1])
	var typed := 1.0 if UiMotion.reduced() else clampf((age - t0) / minf(UiMotion.TYPE_MAX, tt.length() * UiMotion.TYPE), 0.0, 1.0)
	var tshown := tt.substr(0, ceili(tt.length() * typed))
	UiKit.text_f(self, tf, Vector2(PAD, f.end.y + 34.0), tshown, ts, acc if lit else UiKit.TEXT, HORIZONTAL_ALIGNMENT_LEFT, -1, false)
	# the rest comes on once its name has
	_body.visible = typed >= 1.0
	if typed < 1.0:
		return
	# the foot: a hairline, the code, and PICK when it's under the cursor
	var fy := r.end.y - 30.0
	draw_line(Vector2(PAD, fy), Vector2(size.x - PAD, fy), UiKit.LINE, 1.0)
	UiKit.mono_at(self, Vector2(PAD, r.end.y - 11.0), code, 11, UiKit.TEXT if lit else UiKit.DIM, false)
	var tag := "TAKEN" if picked else ("PICK  ›" if hot else "")
	if tag != "":
		var pw := UiKit.caps_w(tag, 12)
		UiKit.caps_at(self, Vector2(size.x - PAD - pw, r.end.y - 11.0), tag, 12, acc, false)
	# the ticks: resting, lit, or stamped
	if lit:
		UiKit.ticks(self, r, acc, 12.0, 4.0, 2.0)
	else:
		UiKit.ticks(self, r, UiKit.RULE2, UiKit.TICK_ARM, 0.0)
	if picked:
		draw_rect(Rect2(r.position.x, r.position.y, 3.0, r.size.y), UiKit.GOOD)


## A map symbol in the style of the unit frames on the map: a box with what's
## in it saying what it is.
func _glyph(g: Rect2, col: Color, lw: float) -> void:
	var c := g.get_center()
	match glyph:
		"infantry", "unit":
			draw_rect(g, col, false, lw)
			draw_line(g.position, g.end, col, lw)
			draw_line(Vector2(g.position.x, g.end.y), Vector2(g.end.x, g.position.y), col, lw)
		"armour":
			draw_rect(g, col, false, lw)
			var pts := PackedVector2Array()
			for i in 33:
				var an := i * TAU / 32.0
				pts.append(c + Vector2(cos(an) * g.size.x * 0.32, sin(an) * g.size.y * 0.28))
			draw_polyline(pts, col, lw, true)
		"fires":
			draw_rect(g, col, false, lw)
			draw_circle(c, 5.0, col)
			for d: Vector2 in [Vector2.UP, Vector2.DOWN, Vector2.LEFT, Vector2.RIGHT]:
				draw_line(c + d * 10.0, c + d * 16.0, col, lw)
		"supply":
			draw_rect(g, col, false, lw)
			draw_line(Vector2(g.position.x, g.end.y - 9.0), Vector2(g.end.x, g.end.y - 9.0), col, lw)
		"village":
			draw_rect(g, col, false, lw)
			draw_colored_polygon(PackedVector2Array([c + Vector2(-12, 9), c + Vector2(0, -11), c + Vector2(12, 9)]), col)
		_:
			for i in 3:
				var y := c.y + 12.0 - i * 10.0
				draw_polyline(PackedVector2Array([Vector2(c.x - 18, y), Vector2(c.x, y - 9), Vector2(c.x + 18, y)]), col, 3.0, true)
