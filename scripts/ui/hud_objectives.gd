class_name HudObjectives
extends Control
## A mission's objectives, top right: the operation, the mission clock and each
## objective with its letter (the same letter marks it on the ground and the
## minimap), what's left of it and whether it's done. When one is set, met or
## lost, a banner says so across the top of the screen with a radio chime.
## Objectives met or lost stay a few seconds, then fold into one line (3 DONE)
## so the list holds only what's still to do.
## Out of a mission, in Play vs AI, the same panel carries the adviser's
## suggestions (Adviser), and under them whatever quiet word it has to say.

const W := 380.0

var hud: Hud
var need_h := 0.0  # how tall the panel is (the notifications go under it)
var _states := {}  # objective text -> state, to spot the changes
var _banners: Array = []  # [caption, text, colour, age]
var _settled := {}  # objective text -> battle time it was met or lost
var _panel := Rect2()  # (the adviser) where the panel is, for the pointer
var _close := Rect2()  # ...its × (closed for this battle)
var _never := Rect2()  # ...and its "don't show again", shown while the pointer is over the panel
var _over := false  # the pointer is over the adviser's panel
const FOLD_AFTER := 6.0  # seconds a finished objective stays in the list


## What the panel shows: the mission's objectives, else the adviser's
## (as a mission's info, marked "adviser"), else nothing.
static func shown(w: World) -> Dictionary:
	if not w.mission_info.is_empty():
		return w.mission_info
	if w.adviser != null and w.adviser.showing() and (not w.adviser.objs.is_empty() or w.adviser.current() != ""):
		return {"op": "Adviser", "title": "Suggested" if not w.adviser.objs.is_empty() else "", "objs": w.adviser.objs, "adviser": true}
	return {}


func _process(dt: float) -> void:
	var info: Dictionary = shown(hud.world)
	visible = not info.is_empty()
	# the adviser's panel takes the pointer (its × and "don't show again");
	# a mission's never does
	var adv := bool(info.get("adviser", false))
	mouse_filter = Control.MOUSE_FILTER_STOP if visible and adv else Control.MOUSE_FILTER_IGNORE
	_over = visible and adv and _panel.has_point(get_local_mouse_position())
	if not adv:
		_close = Rect2()
		_never = Rect2()
	if not visible:
		need_h = 0.0
		return
	var rdt := dt / maxf(0.0001, Engine.time_scale) if Engine.time_scale > 0.001 else 0.016
	if not info.get("adviser", false):
		_spot_changes(info)
	if not _banners.is_empty():
		_banners[0][3] = float(_banners[0][3]) + rdt
		if float(_banners[0][3]) > 4.2:
			_banners.pop_front()
	queue_redraw()


## Only the adviser's × and "don't show again" take the pointer: the rest of
## this full-screen layer, the panel included, lets clicks through to the
## battle (an order onto the ground under the panel still goes).
func _has_point(p: Vector2) -> bool:
	return mouse_filter == Control.MOUSE_FILTER_STOP and (_close.has_point(p) or (_over and _never.has_point(p)))


func _gui_input(ev: InputEvent) -> void:
	var mb := ev as InputEventMouseButton
	if mb == null or not mb.pressed or mb.button_index != MOUSE_BUTTON_LEFT or hud.world.adviser == null:
		return
	if _close.has_point(mb.position):
		Sfx.ui("click")
		hud.world.adviser.dismiss()
	elif _never.has_point(mb.position) and _over:
		Sfx.ui("click")
		hud.world.adviser.dismiss(true)
		hud.add_message("system", "Adviser off. Settings > Interface turns it back on.")
	accept_event()


func _spot_changes(info: Dictionary) -> void:
	for o: Variant in info.get("objs", []):
		var key := String(o[1])
		var st := int(o[2])
		var was := int(_states.get(key, -1))
		if was == st:
			continue
		_states[key] = st
		if st == MissionDirector.DONE or st == MissionDirector.FAILED:
			_settled[key] = hud.world.time if was >= 0 else -1e9
		# a step with a prompt of its own (HudCoach) says what's wanted there:
		# a banner across the top as well would only be in its way, and a run
		# of quick steps would leave the banners a step or two behind
		if o.size() > 8 and not (o[8] as Dictionary).is_empty():
			if st == MissionDirector.DONE:
				Sfx.ui("objective_done")
			continue
		match st:
			MissionDirector.ACTIVE:
				_banner("NEW OBJECTIVE" if not bool(o[7]) else "OPTIONAL OBJECTIVE", key, UiKit.ACCENT, "objective")
			MissionDirector.DONE:
				_banner("OBJECTIVE COMPLETE", key, UiKit.GOOD, "objective_done")
			MissionDirector.FAILED:
				_banner("OBJECTIVE FAILED", key, UiKit.BAD, "objective_failed")


func _banner(cap: String, text: String, col: Color, snd: String) -> void:
	# a run of them at once (the start of a mission, one done and the next set):
	# each gets its turn
	_banners.append([cap, text, col, 0.0])
	if _banners.size() > 4:
		_banners.remove_at(1)
	Sfx.ui(snd)


## The mission clock: from the last update, run on locally.
func elapsed(info: Dictionary) -> float:
	var el := float(info.get("el", 0.0))
	if int(info.get("over", 0)) == 0:
		el += hud.world.time - hud.world.mission_rx_t
	return el


func _draw() -> void:
	var info: Dictionary = shown(hud.world)
	if info.is_empty():
		return
	_draw_panel(info)
	if not _banners.is_empty():
		_draw_banner(_banners[0])


## The objectives on the right scrim (docs/UI.md, Layout): the operation and
## the mission clock, the mission's name, then a line per objective with its
## mark; no box.
func _draw_panel(info: Dictionary) -> void:
	var x0 := size.x - W - 14.0
	var y0 := 12.0 if int(Settings.get_v("perf")) < 1 else 34.0  # clear of the frame-rate readout
	var objs: Array = info.get("objs", [])
	var adv := bool(info.get("adviser", false))
	# measure first: each objective's text wraps
	var rows := []
	var h := 50.0
	var folded := 0
	var lost := 0
	for o: Variant in objs:
		if not adv and _folded(o):  # (the adviser shows its own done a moment, then drops it)
			folded += 1
			if int(o[2]) == MissionDirector.FAILED:
				lost += 1
			rows.append([])
			continue
		var lines: Array = MapSymbols.wrap(String(o[1]), 15, 500, W - 110.0)
		rows.append(lines)
		h += 6.0 + lines.size() * 20.0
	if folded > 0:
		h += 22.0
	var left := float(info.get("left", -1.0))
	if left >= 0.0:
		left -= hud.world.time - hud.world.mission_rx_t if int(info.get("over", 0)) == 0 else 0.0
		h += 24.0
	# the adviser's word, under its suggestions
	var word: String = Keys.fill(hud.world.adviser.current()) if adv else ""
	var word_lines: Array = MapSymbols.wrap(word, 15, 400, W - 26.0) if word != "" else []
	if not word_lines.is_empty():
		h += 4.0 + word_lines.size() * 20.0
	need_h = h + y0 - 12.0
	draw_rect(Rect2(x0 - 8, y0 - 4, W + 16, h + 4), UiKit.PANEL_SOFT)
	_panel = Rect2(x0 - 8.0, y0 - 4.0, W + 16.0, h + 4.0) if bool(info.get("adviser", false)) else Rect2()
	# the operation, the mission and the clock (the adviser has no clock)
	UiKit.caps_at(self, Vector2(x0, y0 + 12), String(info.get("op", "")), 11, UiKit.ACCENT if not adv else UiKit.DIM)
	if not adv:
		var el := elapsed(info)
		var clock := UiKit.clock(el)
		UiKit.mono_at(self, Vector2(x0 + W - UiKit.mono_w(clock, 13), y0 + 12), clock, 13, UiKit.TEXT)
	else:
		_adviser_close(x0, y0)
	UiKit.caps_at(self, Vector2(x0, y0 + 34), String(info.get("title", "")), 17, UiKit.TEXT)
	UiKit.rule(self, Vector2(x0, y0 + 43.5), Vector2(x0 + W, y0 + 43.5))
	var y := y0 + 58.0
	if folded > 0:
		_done_line(x0, y, folded, lost)
		y += 22.0
	for i in objs.size():
		var lines: Array = rows[i]
		if lines.is_empty():
			continue
		_objective_row(objs[i], lines, x0, y, adv)
		y += 6.0 + lines.size() * 20.0
	if left >= 0.0:
		_time_left(x0, y, maxf(0.0, left))
		y += 24.0
	if not word_lines.is_empty():
		_adviser_word(x0, y, word_lines)


## A faint × to close the adviser for this battle; with the pointer over the
## panel, "don't show again" beside it.
func _adviser_close(x0: float, y0: float) -> void:
	var mp := get_local_mouse_position()
	var c := Vector2(x0 + W - 5.0, y0 + 8.0)
	_close = Rect2(c - Vector2(11, 11), Vector2(22, 22))
	var xc := UiKit.TEXT if _close.has_point(mp) else (UiKit.DIM if _over else UiKit.FAINT)
	draw_line(c + Vector2(-4, -4), c + Vector2(4, 4), xc, 1.4, true)
	draw_line(c + Vector2(4, -4), c + Vector2(-4, 4), xc, 1.4, true)
	_never = Rect2()
	if _over:
		var nt := "DON'T SHOW AGAIN"
		var nw := UiKit.mono_w(nt, 10)
		_never = Rect2(Vector2(x0 + W - 22.0 - nw - 4.0, y0), Vector2(nw + 8.0, 18.0))
		UiKit.mono_at(self, Vector2(x0 + W - 22.0 - nw, y0 + 12), nt, 10, UiKit.TEXT if _never.has_point(mp) else UiKit.FAINT)


## How many objectives are done (and lost), folded into one line.
func _done_line(x0: float, y: float, folded: int, lost: int) -> void:
	var ft := "%d DONE" % (folded - lost) + (" · %d LOST" % lost if lost > 0 else "")
	draw_polyline(PackedVector2Array([Vector2(x0 + 4, y - 4), Vector2(x0 + 7, y), Vector2(x0 + 15, y - 9)]), UiKit.fa(UiKit.GOOD, 0.6), 1.4, true)
	UiKit.mono_at(self, Vector2(x0 + 26, y), ft, 11, UiKit.FAINT)


## One objective: its mark, its wrapped text, and what is happening there.
func _objective_row(o: Array, lines: Array, x0: float, y: float, adv: bool) -> void:
	var st := int(o[2])
	var col := UiKit.TEXT
	var mark_col := UiKit.ACCENT
	match st:
		MissionDirector.DONE:
			col = UiKit.FAINT
			mark_col = UiKit.GOOD
		MissionDirector.FAILED:
			col = UiKit.BAD
			mark_col = UiKit.BAD
	if bool(o[7]) and st == MissionDirector.ACTIVE and not adv:
		col = UiKit.DIM
	# the mark: its letter in a diamond, a tick when it's done, a cross when lost
	var mc := Vector2(x0 + 9, y - 4)
	match st:
		MissionDirector.DONE:
			draw_polyline(PackedVector2Array([mc + Vector2(-5, 0), mc + Vector2(-2, 4), mc + Vector2(6, -5)]), mark_col, 1.6, true)
		MissionDirector.FAILED:
			draw_line(mc + Vector2(-4, -4), mc + Vector2(4, 4), mark_col, 1.6, true)
			draw_line(mc + Vector2(4, -4), mc + Vector2(-4, 4), mark_col, 1.6, true)
		_:
			if String(o[0]) != "":
				diamond(self, mc, 8.0, String(o[0]), mark_col, 1.0)
			else:
				# nowhere in particular (keep something alive, a timer): a square
				draw_rect(Rect2(mc - Vector2(4, 4), Vector2(8, 8)), mark_col, false, 1.2)
	var ly := y
	for ln: Variant in lines:
		UiKit.text(self, Vector2(x0 + 26, ly), String(ln), 15, col, 500 if st == MissionDirector.ACTIVE else 400)
		ly += 20.0
	if st == MissionDirector.DONE or st == MissionDirector.FAILED:
		# struck through, faintly
		var tw := minf(UiKit.text_width(String(lines[0]), 15, 500), W - 110.0)
		draw_line(Vector2(x0 + 26, y - 4), Vector2(x0 + 26 + tw, y - 4), UiKit.fa(col, 0.6), 1.0)
	var pt := String(o[6])
	if pt == "" and bool(o[7]) and st == MissionDirector.ACTIVE and not adv:
		UiKit.mono_at(self, Vector2(x0 + W - UiKit.mono_w("OPTIONAL", 10), y), "OPTIONAL", 10, UiKit.FAINT)
	if pt != "" and st == MissionDirector.ACTIVE:
		var pu := pt.to_upper()
		var contested := pt.ends_with("contested") or pt == "clear area"
		UiKit.mono_at(self, Vector2(x0 + W - UiKit.mono_w(pu, 12), y), pu, 12, UiKit.WARN if contested else UiKit.ACCENT)


## The mission's time left, red in the last minute.
func _time_left(x0: float, y: float, left: float) -> void:
	var lc := UiKit.WARN if left > 60.0 else UiKit.BAD
	UiKit.caps_at(self, Vector2(x0, y + 8), "Time left", 11, lc)
	var tl := UiKit.clock(left)
	UiKit.mono_at(self, Vector2(x0 + W - UiKit.mono_w(tl, 13), y + 8), tl, 13, lc)


## The adviser's word: ruled off from the suggestions as the title is, and set
## in line with their text, an accent bar beside it in the marks' column.
func _adviser_word(x0: float, y: float, word_lines: Array) -> void:
	var ry := y - 8.5
	UiKit.rule(self, Vector2(x0, ry), Vector2(x0 + W, ry))
	var wy := ry + 20.0
	draw_rect(Rect2(x0 + 8, wy - 11.0, 2, word_lines.size() * 20.0 - 2.0), UiKit.ACCENT)
	for ln: Variant in word_lines:
		UiKit.text(self, Vector2(x0 + 26, wy), String(ln), 15, UiKit.DIM, 400)
		wy += 20.0


## A finished objective that has had its moment: off the list.
func _folded(o: Array) -> bool:
	var st := int(o[2])
	if st != MissionDirector.DONE and st != MissionDirector.FAILED:
		return false
	return hud.world.time - float(_settled.get(String(o[1]), -1e9)) > FOLD_AFTER


## An objective set, met or lost, across the top of the screen: a band of ink
## ruled off in its colour, the word, then the objective; it flickers on.
func _draw_banner(b: Array) -> void:
	var age: float = b[3]
	var a := clampf((4.2 - age) / 0.2, 0.0, 1.0)
	if not UiMotion.reduced() and age < 0.12 and fmod(age, 0.12) >= 0.06:
		a = 0.0
	var col: Color = b[2]
	var cy := 150.0
	var cx := size.x * 0.5
	var text := String(b[1])
	var tw := UiKit.caps_w(text, 22)
	var bw := maxf(tw + 80.0, 360.0)
	var r := Rect2(cx - bw * 0.5, cy - 30, bw, 64)
	draw_rect(r, UiKit.fa(UiKit.INK, 0.82 * a))
	draw_line(r.position + Vector2(0, 0.5), Vector2(r.end.x, r.position.y + 0.5), UiKit.fa(col, a), 1.0)
	draw_line(Vector2(r.position.x, r.end.y - 0.5), r.end - Vector2(0, 0.5), UiKit.fa(col, a), 1.0)
	var cap := String(b[0])
	UiKit.caps_at(self, Vector2(cx - UiKit.caps_w(cap, 12) * 0.5, cy - 8), cap, 12, UiKit.fa(col, a))
	UiKit.caps_at(self, Vector2(cx - tw * 0.5, cy + 20), text, 22, UiKit.fa(UiKit.TEXT, a))


## Text set off a point: align 0 left of it, 0.5 centred on it, 1 right of it.
static func _at(ci: CanvasItem, p: Vector2, s: String, fs: int, col: Color, wt: int, align: float) -> void:
	UiKit.text(ci, Vector2(p.x - UiKit.text_width(s, fs, wt) * align, p.y), s, fs, col, wt)


## An objective's mark: a diamond with its letter (also used by the overlay
## and the minimap).
static func diamond(ci: CanvasItem, c: Vector2, s: float, letter: String, col: Color, a: float) -> void:
	var pts := PackedVector2Array([c + Vector2(0, -s), c + Vector2(s, 0), c + Vector2(0, s), c + Vector2(-s, 0)])
	ci.draw_colored_polygon(pts, UiKit.fa(UiKit.INK, 0.85 * a))
	pts.append(pts[0])
	ci.draw_polyline(pts, Color(col.r, col.g, col.b, a), 1.2, true)
	if letter != "":
		var fs := int(maxf(9.0, s * 1.1))
		var f := UiKit.mono(400)
		var lw := f.get_string_size(letter, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		ci.draw_string(f, c + Vector2(-lw * 0.5, fs * 0.36), letter, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(col.r, col.g, col.b, a))
