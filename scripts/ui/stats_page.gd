class_name StatsPage
extends Control
## A page draws itself from the panel's report; inside a ScrollContainer it
## asks for as much height as it drew. Everything goes through the helpers so
## a row can be faded (`ink`) and slid in as one.

var p: StatsPanel
var tips: Array = []  # [Rect2, text] for the tooltip under the mouse
var ink := 1.0
var mouse := Vector2(-1, -1)

func _ready() -> void:
	resized.connect(queue_redraw)
	mouse_exited.connect(func() -> void: mouse = Vector2(-1, -1); queue_redraw())

## The start of every draw: false when there's nothing to show yet.
func begin() -> bool:
	tips.clear()
	p.moving = false
	# The container assigns its page width after the first draw.
	if size.x < 32.0:
		return false
	settle()
	return not waiting()

func fit(h: float) -> void:
	if absf(custom_minimum_size.y - h) > 0.5:
		custom_minimum_size.y = h

func tip(r: Rect2, t: String) -> void:
	tips.append([r, t])

func _get_tooltip(at: Vector2) -> String:
	for t: Array in tips:
		if (t[0] as Rect2).has_point(at):
			return String(t[1])
	return ""

func _gui_input(ev: InputEvent) -> void:
	if ev is InputEventMouseMotion:
		mouse = ev.position
		tooltip_text = _get_tooltip(mouse)
		queue_redraw()

func hot(r: Rect2) -> bool:
	return r.has_point(mouse)

func c(col: Color) -> Color:
	return Color(col.r, col.g, col.b, col.a * ink)

func rect(r: Rect2, col: Color) -> void:
	draw_rect(r, c(col))

func line(a: Vector2, b: Vector2, col: Color, w := 1.0) -> void:
	draw_line(a, b, c(col), w)

## Prose: the few sentences.
func txt(x: float, y: float, s: String, fs := 13, col := UiKit.TEXT, wt := 400, align := HORIZONTAL_ALIGNMENT_LEFT, w := -1.0) -> void:
	draw_string(UiKit.font(wt), Vector2(x, y), s, align, w, fs, c(col))

## Capitals in the label face: headings, labels, names, tags.
func cap(x: float, y: float, s: String, fs := 11, col := UiKit.FAINT, align := HORIZONTAL_ALIGNMENT_LEFT, w := -1.0, sp := 1) -> void:
	draw_string(UiKit.cond(600, sp), Vector2(x, y), s.to_upper(), align, w, fs, c(col))

## The big figures, in heavy mono (a scoreboard).
func big(x: float, y: float, s: String, fs := 20, col := UiKit.TEXT, align := HORIZONTAL_ALIGNMENT_LEFT, w := -1.0) -> void:
	draw_string(UiFx.digits(700), Vector2(x, y), s, align, w, fs, c(col))

## Every other figure, code, time and state, in mono.
func fig(x: float, y: float, s: String, fs := 12, col := UiKit.DIM, align := HORIZONTAL_ALIGNMENT_LEFT, w := -1.0) -> void:
	draw_string(UiKit.mono(400), Vector2(x, y), s, align, w, fs, c(col))

## A side's mark: a small square in its colour.
func mark(x: float, y: float, t: int, s := 8.0) -> void:
	rect(Rect2(x, y, s, s), StatsPanel.side_col(t))

## A hairline under a row.
func rule_under(x: float, y: float, w: float) -> void:
	line(Vector2(x, floorf(y) + 0.5), Vector2(x + w, floorf(y) + 0.5), UiKit.LINE)

## Everything drawn next fades by `a` and comes in from (dx, dy): a few
## pixels, as a display draws a new line.
func slide(a: float, dx := UiMotion.TRAVEL_MD, dy := 0.0) -> void:
	ink = a
	draw_set_transform(Vector2((1.0 - a) * dx, (1.0 - a) * dy))

func settle() -> void:
	ink = 1.0
	draw_set_transform(Vector2.ZERO)

func waiting() -> bool:
	if not p.report.is_empty():
		return false
	var dots := ".".repeat(int(Time.get_ticks_msec() / 350) % 4)
	cap(0, 64, "Gathering reports from the field" + dots, 12, UiKit.FAINT, HORIZONTAL_ALIGNMENT_CENTER, size.x, 2)
	p.moving = true
	fit(120)
	return true

## A section header: faint capitals, a count in mono if there is one, and a
## rule running on to `w` (drawn across as it comes in).
func head(x: float, y: float, s: String, w := 0.0, delay := 0.0, count := "") -> float:
	var a := p.appear(delay)
	ink = a
	var x0 := x + UiFx.width(UiKit.cond(600, 1), s.to_upper(), 11) + 8.0
	cap(x, y + 13, s, 11, UiKit.DIM)
	if count != "":
		fig(x0, y + 13, count, 11, UiKit.FAINT)
		x0 += UiFx.width(UiKit.mono(400), count, 11) + 8.0
	if w > 0.0:
		line(Vector2(x0, y + 9.5), Vector2(x0 + (x + w - x0) * a, y + 9.5), UiKit.LINE)
	ink = 1.0
	return y + 26.0

## A side: its square, its name in capitals, and how it ended for them.
func side_label(x: float, y: float, t: int, extra := "", right := false, w := 0.0) -> void:
	var nm := String(Defs.TEAM_NAMES[t]).to_upper()
	var f := UiKit.cond(600, 2)
	var nw := UiFx.width(f, nm, 15)
	if not right:
		mark(x, y + 6, t)
		draw_string(f, Vector2(x + 16, y + 15), nm, HORIZONTAL_ALIGNMENT_LEFT, -1, 15, c(UiKit.TEXT))
		if extra != "":
			stamp(x + nw + 30.0, y + 1.0, extra, false)
	else:
		var rx := x + w
		mark(rx - 8, y + 6, t)
		draw_string(f, Vector2(rx - 16 - nw, y + 15), nm, HORIZONTAL_ALIGNMENT_LEFT, -1, 15, c(UiKit.TEXT))
		if extra != "":
			stamp(rx - nw - 30.0, y + 1.0, extra, true)

## A tag: how it ended (VICTORIOUS, DEFEATED) in a hairline square of its
## colour, or a count, plain, in mono.
func stamp(x: float, y: float, s: String, right: bool) -> void:
	var state := s == "VICTORIOUS" or s == "DEFEATED"
	if not state:
		var mf := UiKit.mono(400)
		var mw := UiFx.width(mf, s, 11)
		fig(x - (mw if right else 0.0), y + 13, s, 11, UiKit.DIM)
		return
	var f := UiKit.cond(600, 1)
	var w := UiFx.width(f, s, 11) + 12.0
	var col := UiKit.GOOD if s == "VICTORIOUS" else UiKit.BAD
	var r := Rect2(x - (w if right else 0.0), y, w, 18)
	draw_rect(Rect2(r.position + Vector2(0.5, 0.5), r.size - Vector2.ONE), c(UiFx.fade(col, 0.5)), false, 1.0)
	draw_string(f, Vector2(r.position.x + 6, y + 13), s, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, c(col))

func result_tag(t: int) -> String:
	if not bool(p.report.get("over", false)):
		return ""
	return "VICTORIOUS" if int(p.report.get("winner", -1)) == t else "DEFEATED"

## A table's column headings.
func columns(first: String, name_w: float, cols: Array, left_keys: Array) -> void:
	cap(10, 14, first, 10, UiKit.FAINT)
	var x := name_w
	for col: Array in cols:
		var key: String = col[0]
		cap(x, 14, String(col[1]), 10, UiKit.FAINT, HORIZONTAL_ALIGNMENT_LEFT if key in left_keys else HORIZONTAL_ALIGNMENT_RIGHT, float(col[2]) - 8.0, 1)
		if col.size() > 3 and String(col[3]) != "":
			tip(Rect2(x, 0, float(col[2]), 20), String(col[3]))
		x += float(col[2])
	rule_under(0, 22, size.x)
