class_name HudCoach
extends Control
## The coach: for a mission step that carries a prompt (MissionDirector
## set_coach), one sentence beside the thing it's about, the keys in it shown
## as the player has them bound, and that thing picked out - a button of the
## HUD lit through a brief dimming of the rest, a squad or a place on the
## ground ticked at its corners, an arrow at the screen's edge when it's out of
## view. It never takes a click and never stops the battle: the prompt goes
## when the step is done.
##
## It also tells the mission what only this screen sees. A step may wait for
## the player to move the view or select something ("report"); the coach
## watches for it and sends word, once ({"t": "tut", "did": ...}).
##
## It knows nothing of the tutorial: any mission's objective can carry a
## prompt, and it's shown the same way.

const CARD_W := 348.0
const PAD := 14.0
const LINE_H := 22.0
const BODY := 14  # the sentence's size
const KEY := 12  # a key in its box
const GAP := 26.0  # between the card and what it points at
const EDGE := 14.0  # the card keeps this far from the screen's edge
## Parts of the HUD: lit through a dimming of the rest (things in the world are
## only ticked - the battle stays bright).
const HUD_PARTS := ["card:", "fires:", "top:", "minimap", "objectives", "select"]

var hud: Hud
var current := {}  # the prompt showing ({}: none)
var _id := ""  # the step it belongs to (its objective's text)
var _pos: Variant = null  # that objective's place on the ground, if it has one
var _age := 0.0  # seconds it has been up, by the clock on the wall
var _base := {}  # the view when it came up: what "he's moved it" is measured from
var _sent := {}  # what has been reported for it


## The sentence in parts, each a word or a key to draw in its box:
## [[text, is a key], ...]. Punctuation after a key is a part of its own.
static func parts(text: String) -> Array:
	var out := []
	var re := RegEx.create_from_string("\\{([a-z0-9_]+)\\}")
	for word in text.split(" ", false):
		var at := 0
		for m in re.search_all(word):
			if m.get_start() > at:
				out.append([word.substr(at, m.get_start() - at), false])
			var names: Array = Keys.key_names(m.get_string(1))
			if names.is_empty():
				out.append([m.get_string(), false])
			for n: String in names:
				out.append([n.to_upper(), true])
			at = m.get_end()
		if at < word.length():
			out.append([word.substr(at), false])
	return out


## Where the card goes: beside its target on whichever side has room (right,
## left, above, below), always wholly on the screen, and off the panels it's
## told are there (`taken`: the objectives, the minimap) where it can be; with
## nothing to point at, centred in the lower half, above the radio.
static func place(card: Vector2, target: Rect2, view: Vector2, taken: Array[Rect2] = []) -> Vector2:
	var lo := Vector2(EDGE, EDGE)
	var hi := (view - card - Vector2(EDGE, EDGE)).max(lo)
	if not target.has_area() or not Rect2(Vector2.ZERO, view).intersects(target):
		return Vector2((view.x - card.x) * 0.5, view.y * 0.6).clamp(lo, hi)
	var mid := target.get_center() - card * 0.5
	var tries := [
		Vector2(target.end.x + GAP, mid.y), Vector2(target.position.x - GAP - card.x, mid.y),
		Vector2(mid.x, target.position.y - GAP - card.y), Vector2(mid.x, target.end.y + GAP)]
	var clear := Vector2.INF  # the first place clear of the target, panels or no
	for p: Vector2 in tries:
		var q := p.clamp(lo, hi)
		var r := Rect2(q, card)
		if r.intersects(target.grow(8.0)):
			continue
		if not taken.any(func(t: Rect2) -> bool: return r.intersects(t)):
			return q
		if clear == Vector2.INF:
			clear = q
	if clear != Vector2.INF:
		return clear
	# nowhere clear of it (it fills the screen): on the screen comes first
	return tries[0].clamp(lo, hi)


## What to point at: the first of a prompt's targets ("a|b|c") that's there to
## be pointed at now (a button only exists once its panel is up).
static func pick(target: String, find: Callable) -> Rect2:
	for t in target.split("|", false):
		var r: Rect2 = find.call(t)
		if r.has_area():
			return r
	return Rect2()


## How strongly the ticks show: a slow pulse, or steady with motion reduced.
static func tick_alpha(age: float, reduced: bool) -> float:
	return 1.0 if reduced else 0.6 + 0.4 * sin(age * 4.5)


func _process(dt: float) -> void:
	var info: Dictionary = hud.world.mission_info
	var step := []
	if not info.is_empty() and int(info.get("over", 0)) == 0:
		for o: Array in info.get("objs", []):
			if int(o[2]) == MissionDirector.ACTIVE and o.size() > 8 and not (o[8] as Dictionary).is_empty():
				step = o
				break
	if step.is_empty():
		if not current.is_empty():
			current = {}
			_id = ""
			queue_redraw()
		return
	if String(step[1]) != _id:
		_id = String(step[1])
		_age = 0.0
		_sent = {}
		var cam: RtsCamera = hud.world.cam
		_base = {"at": cam.focus_pos, "yaw": cam.yaw, "dist": cam.target_dist}
	current = step[8]
	_pos = step[4]
	_age += dt / maxf(0.0001, Engine.time_scale) if Engine.time_scale > 0.001 else 0.016
	_report()
	queue_redraw()


## Tells the mission what the step waits to hear of this screen, as it happens.
func _report() -> void:
	var cam: RtsCamera = hud.world.cam
	for what: String in current.get("report", []):
		if _sent.has(what):
			continue
		var did := false
		match what:
			"pan":
				did = Defs.flat(cam.focus_pos - (_base.at as Vector3)).length() > 4.0
			"turn":
				did = absf(angle_difference(cam.yaw, float(_base.yaw))) > 0.2
			"zoom":
				did = absf(cam.target_dist - float(_base.dist)) > float(_base.dist) * 0.1
			"select":
				did = hud.world.input.has_units()
		if did:
			_sent[what] = true
			hud.world.send_cmd({"t": "tut", "did": what})


func _find(t: String) -> Rect2:
	if t == "ground":
		return hud.rect_at(_pos) if _pos is Vector3 else Rect2()
	return hud.rect_of(t)


func _draw() -> void:
	if current.is_empty():
		return
	var reduced := UiMotion.reduced()
	var a := 1.0 if reduced else clampf(_age / 0.25, 0.0, 1.0)
	var view := size
	var target := pick(String(current.get("target", "")), _find)
	var on_screen := target.has_area() and Rect2(Vector2.ZERO, view).intersects(target)
	var which := String(current.get("target", ""))
	var lit := on_screen and HUD_PARTS.any(func(part: String) -> bool: return which.begins_with(part))
	if lit:
		# the rest of the screen dims for a moment, so the eye goes to the one
		# thing left bright; then it's given back to the battle
		var dim := 0.36 * a * (1.0 - smoothstep(2.2, 3.6, _age))
		if dim > 0.005:
			var hole := target.grow(8.0)
			var c := UiKit.fa(UiKit.INK, dim)
			draw_rect(Rect2(0, 0, view.x, hole.position.y), c)
			draw_rect(Rect2(0, hole.end.y, view.x, view.y - hole.end.y), c)
			draw_rect(Rect2(0, hole.position.y, hole.position.x, hole.size.y), c)
			draw_rect(Rect2(hole.end.x, hole.position.y, view.x - hole.end.x, hole.size.y), c)
	if on_screen:
		UiKit.ticks(self, target, UiKit.fa(UiKit.ACCENT, a * tick_alpha(_age, reduced)), 10.0, 6.0, 2.0)
	elif target.has_area():
		_edge_arrow(target.get_center(), view, a)

	# the card
	var flow := _flow(parts(String(current.get("text", ""))), CARD_W - PAD * 2.0)
	var card := Vector2(CARD_W, PAD + 18.0 + 8.0 + flow.size() * LINE_H + PAD)
	var taken: Array[Rect2] = []
	for part: String in ["objectives", "minimap", "select", "top:bar", "orbat"]:
		var pr := hud.rect_of(part)
		if pr.has_area():
			taken.append(pr)
	var p := place(card, target if on_screen else Rect2(), view, taken)
	var r := Rect2(p, card)
	if on_screen:
		# a hairline from the card to what it's about
		var from := Vector2(clampf(target.get_center().x, r.position.x, r.end.x), clampf(target.get_center().y, r.position.y, r.end.y))
		var to := Vector2(clampf(from.x, target.position.x, target.end.x), clampf(from.y, target.position.y, target.end.y))
		draw_line(from, to, UiKit.fa(UiKit.ACCENT, 0.5 * a), 1.0)
	draw_rect(r, UiKit.fa(UiKit.INK, 0.9 * a))
	draw_line(r.position + Vector2(0, 0.5), Vector2(r.end.x, r.position.y + 0.5), UiKit.fa(UiKit.ACCENT, a), 1.0)
	UiKit.ticks(self, r, UiKit.fa(UiKit.RULE2, a), UiKit.TICK_ARM, 3.0)
	UiKit.caps_at(self, p + Vector2(PAD, PAD + 12.0), String(current.get("title", "")), 13, UiKit.fa(UiKit.ACCENT, a), false)
	var of := int(current.get("of", 0))
	if of > 0:
		var count := "%d / %d" % [int(current.get("step", 0)), of]
		UiKit.mono_at(self, Vector2(r.end.x - PAD - UiKit.mono_w(count, 11), p.y + PAD + 11.0), count, 11, UiKit.fa(UiKit.DIM, a), false)
	var f := UiKit.font(400)
	var y := p.y + PAD + 18.0 + 8.0 + 15.0
	for line: Array in flow:
		for seg: Array in line:
			var at := Vector2(p.x + PAD + float(seg[2]), y)
			if seg[1]:
				# a key in its box: the one thing in the sentence to go and press
				var kw := maxf(UiKit.mono_w(String(seg[0]), KEY) + 8.0, KEY + 4.0)
				var kr := Rect2(at + Vector2(0, -13.0), Vector2(kw, 17.0))
				draw_rect(kr, UiKit.fa(UiKit.ACCENT, 0.14 * a))
				draw_rect(kr, UiKit.fa(UiKit.ACCENT, 0.8 * a), false, 1.0)
				UiKit.mono_at(self, Vector2(kr.position.x + 4.0, kr.end.y - 4.5), String(seg[0]), KEY, UiKit.fa(UiKit.TEXT, a), false)
			else:
				draw_string(f, at, String(seg[0]), HORIZONTAL_ALIGNMENT_LEFT, -1, BODY, UiKit.fa(UiKit.TEXT, a))
		y += LINE_H


## The sentence set in lines no wider than w: [[text, is a key, x], ...] a line.
func _flow(pts: Array, w: float) -> Array:
	var f := UiKit.font(400)
	var mono := UiKit.mono(400)
	var space := f.get_string_size(" ", HORIZONTAL_ALIGNMENT_LEFT, -1, BODY).x
	var lines := [[]]
	var x := 0.0
	for pt: Array in pts:
		var s := String(pt[0])
		var is_key: bool = pt[1]
		var pw := maxf(mono.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, KEY).x + 8.0, KEY + 4.0) if is_key else f.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, BODY).x
		# punctuation closes up to what it follows; everything else stands a space off
		var tight := not is_key and s.left(1) in [",", ".", ":", ";", ")"]
		var lead := 0.0 if x <= 0.0 else (2.0 if tight else space)
		if x > 0.0 and x + lead + pw > w and not tight:
			lines.append([])
			x = 0.0
			lead = 0.0
		lines[lines.size() - 1].append([s, is_key, x + lead])
		x += lead + pw
	return lines


## What it's about is off the screen: an arrow at the edge, the way to look.
func _edge_arrow(to: Vector2, view: Vector2, a: float) -> void:
	var c := view * 0.5
	var dir := (to - c).normalized()
	if dir == Vector2.ZERO:
		return
	var half := c - Vector2(46, 46)
	var k := minf(half.x / maxf(absf(dir.x), 0.0001), half.y / maxf(absf(dir.y), 0.0001))
	var tip := c + dir * k
	var side := dir.orthogonal()
	var pts := PackedVector2Array([tip, tip - dir * 18.0 + side * 10.0, tip - dir * 18.0 - side * 10.0])
	draw_colored_polygon(pts, UiKit.fa(UiKit.ACCENT, a * tick_alpha(_age, UiMotion.reduced())))
