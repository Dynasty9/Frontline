class_name StatsTimeline
extends StatsPage
## The stats panel's Timeline tab: the battle over time.

## [title, column of side 0, column of side 1]
const CHARTS := [["Men in the field", 1, 2], ["Vehicles", 3, 4], ["Enemy killed (running total)", 5, 6], ["Supply in hand", 7, 8]]

func _draw() -> void:
	if not begin():
		return
	var tl: Array = p.report.get("tl", [])
	if tl.size() < 2:
		ink = p.appear(0.0)
		cap(0, 64, "The timeline fills in as the battle goes on", 12, UiKit.FAINT, HORIZONTAL_ALIGNMENT_CENTER, size.x, 2)
		settle()
		return
	var t1 := float(tl.back()[0])
	var t0 := float(tl[0][0])
	var gap := 22.0
	var lane := 66.0
	var cw := (size.x - gap) * 0.5
	var ch := (size.y - lane - gap - 10.0) * 0.5
	var rects := []
	for ci in CHARTS.size():
		rects.append(Rect2(floorf((ci % 2) * (cw + gap)), floorf(4.0 + (ci / 2) * (ch + gap)), floorf(cw), floorf(ch)))
	var strip := Rect2(0, ch * 2.0 + gap + 10.0, size.x, lane)
	# the moment under the mouse, in whichever chart (or the events strip) it's over
	var hover_t := -1.0
	if mouse.x >= 0.0:
		for r: Rect2 in rects + [strip]:
			var pl := _plot_x(r)
			if (r as Rect2).has_point(mouse) and mouse.x >= pl.x and mouse.x <= pl.y:
				hover_t = lerpf(t0, t1, (mouse.x - pl.x) / (pl.y - pl.x))
	for ci in CHARTS.size():
		_chart(rects[ci], CHARTS[ci], tl, t0, t1, hover_t, 0.05 + ci * 0.1)
	_events(strip, t0, t1, hover_t)
	settle()

## Where a chart's (or the strip's) time axis starts and ends.
func _plot_x(r: Rect2) -> Vector2:
	return Vector2(r.position.x + 48.0, r.end.x - 12.0)

## How far along the battle the lines have drawn themselves.
func _drawn(delay: float) -> float:
	if UiMotion.reduced():
		return 1.0
	var k := UiFx.span(p.page_t, delay + 0.1, 1.0)
	if k < 1.0:
		p.moving = true
	return UiFx.in_out(k)

func _chart(r: Rect2, spec: Array, tl: Array, t0: float, t1: float, hover_t: float, delay: float) -> void:
	var a := p.appear(delay)
	slide(a, 0.0, UiMotion.TRAVEL_SM)
	# the chart's region: corner ticks on the sheet's ink, no box
	UiKit.ticks(self, r.grow(-1.0), c(UiKit.RULE2), UiKit.TICK_ARM, 0.0)
	cap(r.position.x + 16, r.position.y + 24, String(spec[0]), 11, UiKit.DIM)
	var plot := Rect2(r.position.x + 48, r.position.y + 38, r.size.x - 60, r.size.y - 64)
	var vmax := 1.0
	for row: Array in tl:
		for col: int in [int(spec[1]), int(spec[2])]:
			vmax = maxf(vmax, float(row[col]))
	vmax = _grid(r, plot, vmax, t0, t1, a)
	var span := maxf(1.0, t1 - t0)
	var drawn := _drawn(delay)
	var t_cut := lerpf(t0, t1, drawn)
	# each side's line, thin, in its colour (your own side drawn last, on top)
	var order := p.sides_in_order()
	for kk: int in [1, 0]:
		var t: int = order[kk]
		_side_line(plot, tl, int(spec[1 + t]), t, t0, span, t_cut, vmax, drawn)
	_legend(r, tl, spec, order)
	# the cursor: both sides' figures at that moment
	if hover_t >= 0.0 and drawn >= 1.0:
		_cursor(plot, tl, spec, order, hover_t, t0, span, vmax)
	settle()

## Grid lines on whole, round numbers (these are counts of men and crates),
## and the time along the foot. Returns the top of the scale.
func _grid(r: Rect2, plot: Rect2, vmax: float, t0: float, t1: float, a: float) -> float:
	var step := _step(vmax / 4.0)
	var lines_n := int(ceilf(vmax / step - 0.001))
	vmax = step * lines_n
	for g in lines_n + 1:
		var gy := floorf(plot.end.y - plot.size.y * g / float(lines_n)) + 0.5
		line(Vector2(plot.position.x, gy), Vector2(plot.position.x + plot.size.x * a, gy), UiFx.fade(UiKit.LINE, 0.45) if g > 0 else UiKit.LINE)
		fig(r.position.x + 4, gy + 4, UiKit.fmt_num(step * g), 10, UiKit.FAINT, HORIZONTAL_ALIGNMENT_RIGHT, 38)
	for g in 5:
		var gx := lerpf(plot.position.x, plot.end.x, g / 4.0)
		fig(gx - 30, plot.end.y + 17, UiKit.fmt_time(lerpf(t0, t1, g / 4.0)), 10, UiKit.FAINT, HORIZONTAL_ALIGNMENT_CENTER, 60)
	return vmax

## A side's line up to t_cut, with its head as it draws.
func _side_line(plot: Rect2, tl: Array, col: int, t: int, t0: float, span: float, t_cut: float, vmax: float, drawn: float) -> void:
	var pts := PackedVector2Array()
	var prev: Array = []
	for row: Array in tl:
		var v := float(row[col])
		if v < 0.0:
			continue
		var rt := float(row[0])
		if rt > t_cut:
			# the line's head, partway to the next sample
			if not prev.is_empty() and rt > float(prev[0]):
				var f := (t_cut - float(prev[0])) / (rt - float(prev[0]))
				var hv := lerpf(float(prev[col]), v, f)
				pts.append(Vector2(plot.position.x + plot.size.x * (t_cut - t0) / span, plot.end.y - plot.size.y * hv / vmax))
			break
		pts.append(Vector2(plot.position.x + plot.size.x * (rt - t0) / span, plot.end.y - plot.size.y * v / vmax))
		prev = row
	if pts.size() < 2:
		return
	var sc := StatsPanel.side_col(t)
	draw_polyline(pts, c(sc), 1.5, true)
	if drawn < 1.0:
		# the line's head as it draws: a small square
		var hp := pts[pts.size() - 1]
		rect(Rect2(hp - Vector2(2.5, 2.5), Vector2(5, 5)), sc)

## Legend: each side's square and name (CLASSIFIED when its figures aren't known).
func _legend(r: Rect2, tl: Array, spec: Array, order: Array) -> void:
	var lx := r.end.x - 14.0
	for t: int in [order[1], order[0]]:
		var nm := String(Defs.TEAM_NAMES[t]).to_upper()
		var known: bool = float(tl.back()[int(spec[1 + t])]) >= 0.0
		if not known:
			nm += "  (CLASSIFIED)"
		var f2 := UiKit.cond(600, 1)
		var tw := UiFx.width(f2, nm, 10)
		lx -= tw
		draw_string(f2, Vector2(lx, r.position.y + 24), nm, HORIZONTAL_ALIGNMENT_LEFT, -1, 10, c(UiKit.DIM if known else UiKit.FAINT))
		mark(lx - 13, r.position.y + 16, t, 7.0)
		lx -= 30.0

## The cursor at hover_t: a rule, each side's point, and the readout on ink.
func _cursor(plot: Rect2, tl: Array, spec: Array, order: Array, hover_t: float, t0: float, span: float, vmax: float) -> void:
	var hx := floorf(plot.position.x + plot.size.x * (hover_t - t0) / span) + 0.5
	line(Vector2(hx, plot.position.y), Vector2(hx, plot.end.y), UiKit.RULE2)
	var row2 := _at(tl, hover_t)
	var ty := plot.position.y + 4.0
	var lines := []
	for t: int in order:
		var v2 := float(row2[int(spec[1 + t])])
		if v2 >= 0.0:
			lines.append([t, UiKit.fmt_num(v2)])
			var py := plot.end.y - plot.size.y * v2 / vmax
			rect(Rect2(hx - 3.0, py - 3.0, 6, 6), StatsPanel.side_col(t))
	# the readout: on ink, its corners ticked
	var bw := 96.0
	var bx := hx + 10.0 if hx + 10.0 + bw < plot.end.x else hx - 10.0 - bw
	var bh := 22.0 + 17.0 * lines.size()
	var br := Rect2(floorf(bx), floorf(ty), bw, bh)
	rect(br, UiKit.PANEL)
	UiKit.ticks(self, br, c(UiKit.RULE2), 5.0, 0.0)
	fig(br.position.x + 9, ty + 15, UiKit.fmt_time(hover_t), 11, UiKit.FAINT)
	for li in lines.size():
		var tt: int = lines[li][0]
		mark(br.position.x + 9, ty + 24 + li * 17, tt, 6.0)
		fig(br.position.x + 21, ty + 32 + li * 17, String(lines[li][1]), 13, UiKit.TEXT)

## The sample nearest to time t.
func _at(tl: Array, t: float) -> Array:
	var best: Array = tl[0]
	for row: Array in tl:
		if absf(float(row[0]) - t) < absf(float(best[0]) - t):
			best = row
	return best

## A round step at or above v between grid lines: 1, 2, 5, 10, 20, 50...
func _step(v: float) -> float:
	if v <= 1.0:
		return 1.0
	var e := pow(10.0, floorf(log(v) / log(10.0)))
	for m: float in [1.0, 2.0, 5.0, 10.0]:
		if m * e >= v - 0.0001:
			return m * e
	return 10.0 * e

## FOBs and towns, vehicles lost and fire missions along the bottom, each
## cutting in as the lines reach it; hover one to read it.
func _events(r: Rect2, t0: float, t1: float, hover_t: float) -> void:
	var ev: Array = p.report.get("ev", [])
	var a := p.appear(0.15)
	ink = a
	cap(r.position.x + 16, r.position.y + 14, "Events", 11, UiKit.DIM)
	var px := _plot_x(r)
	var x0 := px.x
	var x1 := px.y
	var plot_w := x1 - x0
	var span := maxf(1.0, t1 - t0)
	var ly := floorf(r.position.y + 34.0) + 0.5
	line(Vector2(x0, ly), Vector2(x0 + (x1 - x0) * a, ly), UiKit.LINE)
	var reach := lerpf(t0, t1, _drawn(0.05))
	var near := []
	var best_d := 1e9
	for e: Array in ev:
		var et := float(e[0])
		if et > reach:
			continue
		var ex := x0 + plot_w * (et - t0) / span
		var t := int(e[1])
		var col := StatsPanel.side_col(t)
		var kind := String(e[2])
		var cy := ly + (-8.0 if kind == "fob" or kind == "town" else (8.0 if kind == "sup" else 0.0))
		var sz := 5.0
		match kind:
			"fob", "town":
				draw_colored_polygon(PackedVector2Array([Vector2(ex, cy - sz), Vector2(ex + sz, cy), Vector2(ex, cy + sz), Vector2(ex - sz, cy)]), c(col))
			"sup":
				draw_colored_polygon(PackedVector2Array([Vector2(ex, cy - sz * 0.9), Vector2(ex + sz * 0.9, cy + sz * 0.7), Vector2(ex - sz * 0.9, cy + sz * 0.7)]), c(col))
			_:
				rect(Rect2(ex - sz * 0.6, cy - sz * 0.6, sz * 1.2, sz * 1.2), col)
		tip(Rect2(ex - 7, cy - 8, 14, 16), "%s  %s" % [UiKit.fmt_time(et), String(e[3])])
		var dd := absf(mouse.x - ex) + absf(mouse.y - cy) * 0.5
		if mouse.x >= 0.0 and dd < best_d and dd < 24.0:
			best_d = dd
			near = e
	if not near.is_empty():
		fig(x0, ly + 28, UiKit.fmt_time(float(near[0])), 12, UiKit.ACCENT)
		txt(x0 + 46, ly + 28, String(near[3]), 13, UiKit.TEXT)
	elif ev.is_empty():
		cap(x0, ly + 27, "Nothing of note yet", 10, UiKit.FAINT)
	else:
		# the key to the marks
		var kx := x0 + 6.0
		var ky := ly + 22.0
		var kc := UiKit.DIM
		var kf := UiKit.cond(600, 1)
		draw_colored_polygon(PackedVector2Array([Vector2(kx, ky - 5), Vector2(kx + 5, ky), Vector2(kx, ky + 5), Vector2(kx - 5, ky)]), c(kc))
		cap(kx + 11, ky + 4, "FOBs and towns", 10, UiKit.FAINT)
		kx += 30.0 + UiFx.width(kf, "FOBS AND TOWNS", 10)
		rect(Rect2(kx - 3, ky - 3, 6, 6), kc)
		cap(kx + 11, ky + 4, "Vehicles lost", 10, UiKit.FAINT)
		kx += 30.0 + UiFx.width(kf, "VEHICLES LOST", 10)
		draw_colored_polygon(PackedVector2Array([Vector2(kx, ky - 4), Vector2(kx + 4, ky + 3), Vector2(kx - 4, ky + 3)]), c(kc))
		cap(kx + 11, ky + 4, "Fire missions", 10, UiKit.FAINT)
		kx += 30.0 + UiFx.width(kf, "FIRE MISSIONS", 10)
		txt(kx, ky + 4, "(hover one to read it)", 11, UiKit.FAINT)
	if hover_t >= 0.0:
		var hx := floorf(x0 + plot_w * (hover_t - t0) / span) + 0.5
		line(Vector2(hx, ly - 12), Vector2(hx, ly + 12), UiKit.RULE2)
	settle()
