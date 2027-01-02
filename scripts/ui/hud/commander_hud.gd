class_name CommanderHud
extends PilotHud
## What a player in his commander's boots has on the glass: the same glass a
## vehicle's instruments are drawn on (`PilotHud`: its layout, its parts, its
## tokens), carrying what a first-person game puts in front of a player. The
## heading tape at the top; bottom left who he is, how he's standing and how
## whole he is; bottom right the rounds in his magazine and his pouches and his
## grenades; the keys along the foot.
##
## On his feet: a cross where his rifle is laid that opens as he moves and
## fires and closes as he steadies (gone when the rifle's at his eye, where the
## sight is the mark), a mark on it when one of his rounds finds a man (red
## when it puts him down), a red arc at the edge of the glass the way a round
## that hit him came, the edges reddening as he weakens, and the key that
## climbs into the vehicle beside him when there is one.
##
## Under his canopy: how high he is, how fast he's coming down and how long
## he has, and a mark on the ground where he lands if he holds his line.

const HIT_MARK := 0.24  # how long the mark of a hit stays (s)
const KILL_MARK := 0.55  # and of a man put down
const KEYS_FOR := 14.0  # how long the keys along the foot stay once he's down (s), and how long they take to go
const KEYS_GO := 1.5
const POINTS := {0: "N", 45: "NE", 90: "E", 135: "SE", 180: "S", 225: "SW", 270: "W", 315: "NW"}
const RING := 0.019  # the reflex sight's ring, the angle from its dot (rad)
const SIGHT_RED := Color(1.0, 0.2, 0.12)
const SIGHT_HOT := Color(1.0, 0.36, 0.26)  # the brightest of it

var cv: CommanderView
var _fall := 0.0  # how fast he's coming down, as it's drawn (m/s)
var _drift := Vector3.ZERO  # and how he's going across the ground: the wind's carry and his slip together
var _last := Vector3.INF
var _hits_seen := -1.0  # the host's count of his rounds that found a man, as last marked
var _kills_seen := -1.0
var _hp_seen := -1.0
var _hit_t := 0.0  # the hit marker, fading
var _head_t := 0.0  # and for one in the head
var _heads_seen := -1.0
var _down_words := ""  # what's said under it for a man put down
var _down_t := 0.0
var _kill_t := 0.0
var _afoot := 0.0  # how long he's been on his feet (s)
var _hurt_t := 0.0  # the arc the last round that hit him came from, fading
var _hurt_from := Vector3.ZERO  # (on the map: toward whoever fired it)


func _process(dt: float) -> void:
	if cv != null and is_instance_valid(cv.s) and dt > 0.0:
		# (read off how he moves: what flies him is the host's, as it is every paratrooper's)
		var at := cv.s.position
		if _last != Vector3.INF:
			var e := 1.0 - exp(-dt * 4.0)
			_fall = lerpf(_fall, (_last.y - at.y) / dt, e)
			_drift = _drift.lerp(Defs.flat(at - _last) / dt, e)
		_last = at
		_news(dt)
	_afoot += dt
	super(dt)


## What's changed in the host's word on him since the last frame: a round of
## his found a man, put one down, or a round found him.
func _news(dt: float) -> void:
	_hit_t = maxf(0.0, _hit_t - dt)
	_kill_t = maxf(0.0, _kill_t - dt)
	_head_t = maxf(0.0, _head_t - dt)
	_down_t = maxf(0.0, _down_t - dt)
	_hurt_t = maxf(0.0, _hurt_t - dt)
	var t := cv.pilot.body_telemetry()
	if float(t.hp) < 0.0:
		return
	# a hit heard as well as seen: a tick, a higher one for the head, and one
	# with a knock under it for a man put down
	var head := _heads_seen >= 0.0 and float(t.heads) > _heads_seen
	if _kills_seen >= 0.0 and float(t.kills) > _kills_seen:
		_kill_t = KILL_MARK
		var n := int(float(t.kills) - _kills_seen)
		_down_words = "enemy down" if n == 1 else "%d enemies down" % n
		if head:
			_down_words += " · headshot"
		_down_t = 1.6
		Sfx.ui("hit_mark_kill", -3.0, 1.12 if head else 1.0)
	elif head:
		Sfx.ui("hit_mark_head", -5.0)
	elif _hits_seen >= 0.0 and float(t.hits) > _hits_seen:
		Sfx.ui("hit_mark", -8.0, randf_range(0.97, 1.03))
	if _hits_seen >= 0.0 and float(t.hits) > _hits_seen:
		_hit_t = HIT_MARK
		if head:
			_head_t = HIT_MARK
	if _hp_seen >= 0.0 and float(t.hp) < _hp_seen - 0.004:
		_hurt_t = 1.4
		_hurt_from = -Vector3(float(t.hurt_x), 0.0, float(t.hurt_z))
		cv.flinch(_hurt_from)
	_hits_seen = float(t.hits)
	_kills_seen = float(t.kills)
	_heads_seen = float(t.heads)
	_hp_seen = float(t.hp)


func _on_draw() -> void:
	if cv == null or not is_instance_valid(cv.s) or not cv.s.is_inside_tree():
		return
	k = face.size.y / 900.0
	FieldMarks.draw(face, face.size, cv.world, k)
	draw_hud(face, face.size)
	if cv.card:
		part_card(face, face.size, cv.s.sname, controls())


## Which way he's looking, in degrees, 0 north (up the map), clockwise.
func heading() -> float:
	return fposmod(-rad_to_deg(cv.pilot.controls.aim_yaw), 360.0)


func sight_bearing() -> float:
	return heading()


func project(p: Vector3) -> Vector2:
	var cam := cv.world.cam.cam
	if cam.is_position_behind(p):
		return Vector2.INF
	return cam.unproject_position(p)


## Height over the ground (m).
func agl() -> float:
	return maxf(0.0, cv.s.position.y - cv.world.ground_y(cv.s.position))


## His kit as the host last told it: {"hp", "mag", "reserve", "frags",
## "reload", ...} (before its first word, what can be seen from here).
func kit() -> Dictionary:
	return cv.kit()


func draw_hud(ci: CanvasItem, size: Vector2) -> void:
	var s := cv.s
	var aloft := CommanderBody.in_air(s)
	if not aloft:
		_draw_hurt(ci, size)
	if not cv.scoped():
		part_heading(ci, size)  # (it would lie across the scope's eyepiece)
	if aloft:
		_draw_landing(ci, size)
		# (light: his own hands and the ground he lands on are behind it)
		_draw_descent(ci, part_console(ci, size, false, 0.42))
		_draw_vitals(ci, size)
	else:
		_draw_corners(ci, size)
		_draw_cross(ci, size)
		_draw_hit(ci, size)
		_draw_board(ci, size)
		_draw_vitals(ci, size)
		_draw_ammo(ci, size)
	if aloft:
		_afoot = 0.0
	_draw_keys(ci, Vector2(size.x * 0.5, size.y - 9.0 * k), 1.0 if aloft else keys_shown(_afoot))
	var front := HudTrench.state(cv.world)
	if not front.is_empty():
		HudTrench.front(ci, Vector2(roundf(size.x * 0.5), 62.0 * k), front, cv.world.local_team)
		if cv.buying:
			HudTrench.strip(ci, Vector2(size.x * 0.5, size.y - 128.0 * k), cv.world, front)


## The compass he steers by: the eight points in letters he can read at a
## glance, the degrees between them small, a soft strip of shade behind and
## all of it fading out to the sides, so nothing ends in a hard line.
func draw_heading_tape(ci: CanvasItem, at: Vector2, width: float) -> void:
	var hdg := heading()
	width *= 1.3
	var px := width / 110.0
	var line := at.y + 2.0 * k
	var ink := UiKit.panel_shade(0.16)
	var none := UiKit.fa(ink, 0.0)
	for side: float in [-1.0, 1.0]:
		var top := Vector2(at.x, 0.0)
		var far := Vector2(at.x + side * width * 0.56, 0.0)
		var deep := Vector2(0.0, line + 30.0 * k)
		ci.draw_primitive(PackedVector2Array([top, far, far + deep, top + deep]), PackedColorArray([ink, none, none, none]), PackedVector2Array())
	var first := int(floor((hdg - 55.0) / 5.0)) * 5
	for deg in range(first, first + 120, 5):
		var off := (deg - hdg) * px
		var a := tape_fade(absf(off) / (width * 0.5))
		if a <= 0.0:
			continue
		var x := at.x + off
		var point: String = POINTS.get(posmod(deg, 360), "")
		if point != "":
			var big := fs(20 if point.length() == 1 else 15)
			caps_c(ci, Vector2(x + 1.0, line - 2.0 * k + 1.0), point, big, UiKit.fa(SHADE, 0.7 * a))
			caps_c(ci, Vector2(x, line - 2.0 * k), point, big, UiKit.fa(UiKit.TEXT, a))
		elif posmod(deg, 15) == 0:
			mono_c(ci, Vector2(x + 1.0, line - 3.0 * k + 1.0), str(posmod(deg, 360)), fs(12), UiKit.fa(SHADE, 0.6 * a))
			mono_c(ci, Vector2(x, line - 3.0 * k), str(posmod(deg, 360)), fs(12), UiKit.fa(UiKit.TEXT, 0.72 * a))
		# (a thin shade beside each: a full outline would be wider than the mark)
		var foot := line + (10.0 if posmod(deg, 15) == 0 else 7.0) * k
		ci.draw_line(Vector2(x + 1.0, line + 3.0 * k), Vector2(x + 1.0, foot + 1.0), UiKit.fa(SHADE, 0.5 * a), 2.0 * k)
		ci.draw_line(Vector2(x, line + 3.0 * k), Vector2(x, foot), UiKit.fa(UiKit.TEXT, 0.9 * a), 2.0 * k)
	var tip := Vector2(at.x, line + 13.0 * k)
	ci.draw_colored_polygon(PackedVector2Array([tip, tip + Vector2(-5.0, 7.0) * k, tip + Vector2(5.0, 7.0) * k]), UiKit.ACCENT)


## How much of a mark on the compass is seen, `out` of the way to its end.
static func tape_fade(out: float) -> float:
	return 1.0 - smoothstep(0.72, 1.0, out)


## How much of the keys along the foot is seen `afoot` seconds after he came
## down: all of it while he finds his feet, then none. The controls card has
## them whenever he asks, and the bottom of the view is his rifle's.
static func keys_shown(afoot: float) -> float:
	return clampf((KEYS_FOR + KEYS_GO - afoot) / KEYS_GO, 0.0, 1.0)


## A soft shade in the two bottom corners, under what's written there, and
## nothing between them: a band right across would lie over his rifle.
func _draw_corners(ci: CanvasItem, size: Vector2) -> void:
	var ink := UiKit.panel_shade(0.62)
	var none := UiKit.fa(ink, 0.0)
	var reach := Vector2(430.0, 215.0) * k
	for side: float in [0.0, 1.0]:
		var corner := Vector2(size.x * side, size.y)
		var was := corner + Vector2(0.0, -reach.y)
		for i in range(1, 13):
			var turn := PI * 0.5 * i / 12.0
			var now := corner + Vector2(sin(turn) * reach.x * (1.0 - side * 2.0), -cos(turn) * reach.y)
			ci.draw_primitive(PackedVector2Array([corner, was, now]), PackedColorArray([ink, none, none]), PackedVector2Array())
			was = now


## Every key he answers to, for the controls card.
func controls() -> Array:
	return [
		["moving", [["@mouse", "look"], ["foot_fwd", "forward"], ["foot_back", "back"], ["foot_left", "left"],
			["foot_right", "right"], ["foot_sprint", "sprint"], ["foot_jump", "jump, vault"], ["foot_crouch", "crouch (sprinting: slide)"],
			["foot_crouch_hold", "crouch (hold)"], ["foot_prone", "go prone"]]],
		["fighting", [["foot_fire", "fire"], ["foot_aim", "aim down the sights"], ["foot_reload", "reload"],
			["foot_grenade", "grenade (hold: burn the fuze)"], ["foot_melee", "rifle butt"], ["foot_sidearm", "your pistol"], ["foot_primary", "your main weapon"], ["foot_inspect", "look over your weapon"]]],
		["the rest", [["foot_mark", "mark for your side (an enemy: spotted)"], ["foot_use", "get in a vehicle"], ["foot_view", "first / third person"], ["foot_map", "back to the map"],
			["foot_light", "torch on or off (with one on the rifle)"], ["help", "this card"], ["@W A S D", "under the canopy: steer it"]]],
	]


## How he's holding himself, in a word.
func _stance_word() -> String:
	var s := cv.s
	if CommanderBody.in_air(s):
		return "under canopy"
	if CommanderBody.sprinting(cv.pilot.controls) and cv.stride > 0.3:
		return "sprinting"
	match s.posture:
		Soldier.Post.CROUCH:
			return "crouched"
		Soldier.Post.PRONE:
			return "prone"
	return "aiming" if cv.ads > 0.5 else "standing"


## The small print in the corners: there's no ink behind it on foot, so it's
## lighter than a panel's or bright grass swallows it.
static func _small() -> Color:
	return UiKit.TEXT.lerp(UiKit.DIM, 0.3)


## Bottom left: his name, how he's standing, and how whole he is as a bar of
## steps and a figure.
func _draw_vitals(ci: CanvasItem, size: Vector2) -> void:
	var t := kit()
	var x := MARGIN * k
	var y := size.y - FOOT * k - 86.0 * k
	UiKit.caps_at(ci, Vector2(x, y), cv.s.sname, fs(15), UiKit.TEXT)
	UiKit.caps_at(ci, Vector2(x, y + 17.0 * k), "commander · " + _stance_word(), fs(11), _small())
	var hp := clampf(float(t.hp), 0.0, 1.0)
	var col := hull_col(hp)
	var w := UiKit.mono_at(ci, Vector2(x, y + 58.0 * k), "%3d" % int(round(hp * 100.0)), fs(30), col)
	UiKit.caps_at(ci, Vector2(x + w + 8.0 * k, y + 58.0 * k), "health", fs(10), _small())
	UiKit.steps(ci, Vector2(x, y + 66.0 * k), hp * 16.0, 16, col, 9.0 * k, 6.0 * k)


## Bottom right: the rounds in the magazine large, those in his pouches
## beside, the weapon's name, a bar while he changes the magazine, his grenades.
func _draw_ammo(ci: CanvasItem, size: Vector2) -> void:
	var t := kit()
	var w := cv.gun()
	if w.is_empty():
		return
	var right := size.x - MARGIN * k
	var y := size.y - FOOT * k - 28.0 * k
	var full := maxf(float(w.get("mag", 1)), 1.0)
	var mag := int(t.mag)
	var loading := float(t.reload) < 1.0
	var col := UiKit.BAD if mag == 0 else (UiKit.WARN if float(mag) <= full * 0.3 else UiKit.TEXT)
	var reserve := "/ %d" % int(t.reserve)
	var rw := UiKit.mono_w(reserve, fs(16))
	UiKit.mono_at(ci, Vector2(right - rw, y), reserve, fs(16), _small())
	var count := "%d" % mag
	var cw := UiKit.mono_w(count, fs(40))
	UiKit.mono_at(ci, Vector2(right - rw - 10.0 * k - cw, y), count, fs(40), col)
	var nm := String(w.get("name", "rifle"))
	UiKit.caps_at(ci, Vector2(right - UiKit.caps_w(nm, fs(11)), y - 44.0 * k), nm, fs(11), _small())
	if loading:
		var bar := Rect2(right - 160.0 * k, y + 10.0 * k, 160.0 * k, 3.0 * k)
		ci.draw_rect(bar, UiKit.RULE2)
		# (a gun loaded a shell at a time: how full it is, not how far he is with the one)
		var done := float(mag) / full if w.has("shells") else clampf(float(t.reload), 0.0, 1.0)
		ci.draw_rect(Rect2(bar.position, Vector2(bar.size.x * done, bar.size.y)), UiKit.ACCENT)
		UiKit.caps_at(ci, Vector2(right - 160.0 * k, y + 26.0 * k), "loading" if w.has("shells") else "reloading", fs(10), UiKit.ACCENT)
	# grenades: a pip each
	var frags := int(t.frags)
	var gx := right - 160.0 * k
	var gy := y - 66.0 * k
	UiKit.caps_at(ci, Vector2(gx, gy), "grenades", fs(10), _small())
	for i in maxi(frags, 0):
		ci.draw_circle(Vector2(right - 6.0 * k - i * 14.0 * k, gy - 4.0 * k), 4.0 * k, UiKit.TEXT)
	if frags <= 0:
		mono_c(ci, Vector2(right - 6.0 * k, gy), "0", fs(11), _small())
	# (a gun fed a shell at a time he starts on by himself)
	if mag == 0 and not loading and not w.has("shells") and int(t.reserve) > 0:
		# the empty click: say what to press (under the word of a man he's just put down)
		var key := Keys.label("foot_reload")
		_draw_press(ci, size.x * 0.5, size.y * 0.5 + 96.0 * k, key, "reload", UiKit.WARN)


## Under the canopy: the readouts a jumper counts down by, in the console.
func _draw_descent(ci: CanvasItem, room: Rect2) -> void:
	var h := agl()
	var x := room.position.x + 24.0 * k
	var y := room.position.y + 26.0 * k
	x += part_readout(ci, Vector2(x, y), "height", "%3d" % int(round(h)), "m") + 44.0 * k
	x += part_readout(ci, Vector2(x, y), "descent", "%.1f" % maxf(_fall, 0.0), "m/s") + 44.0 * k
	# (still falling free, the canopy has yet to fill: the whole of a jump from here)
	var open := _fall < float(Defs.PARA.fall) * 1.5
	var left := h / float(Defs.PARA.fall) if open else Paradrop.fall_time(h)
	x += part_readout(ci, Vector2(x, y), "to ground", "%2d" % int(ceil(left)), "s") + 44.0 * k
	part_readout(ci, Vector2(x, y), "drift", "%.1f" % _drift.length(), "m/s")
	part_lamp(ci, Vector2(room.position.x + 24.0 * k, y + 74.0 * k), "canopy", open, UiKit.GOOD)


## Where he comes down if he holds his line: a ring on the ground, ticked at
## its quarters, and how far off it is. High up it's under his feet and off
## the glass: then it sits at the edge it lies beyond, with an arrow to it.
func _draw_landing(ci: CanvasItem, size: Vector2) -> void:
	var s := cv.s
	var at := CommanderBody.landing(s.position, _drift, _fall, agl())
	at.y = cv.world.ground_y(at)
	var r := 13.0 * k
	var room := Rect2(MARGIN * k + r, 84.0 * k, size.x - 2.0 * (MARGIN * k + r), size.y - CONSOLE_H * k - 84.0 * k - r - 44.0 * k)
	var p := project(at)
	if not p.is_finite():
		p = Vector2(size.x * 0.5, size.y)  # (under and behind the lens: off the bottom)
	var on := Vector2(clampf(p.x, room.position.x, room.end.x), clampf(p.y, room.position.y, room.end.y))
	if on.distance_to(p) > 1.0:
		var way := (p - on).normalized()
		var tip := on + way * (r + 12.0 * k)
		var side := way.orthogonal() * 5.0 * k
		ci.draw_colored_polygon(PackedVector2Array([tip, tip - way * 8.0 * k + side, tip - way * 8.0 * k - side]), UiKit.ACCENT)
	p = on
	ci.draw_arc(p, r, 0.0, TAU, 32, SHADE, 3.0, true)
	ci.draw_arc(p, r, 0.0, TAU, 32, UiKit.ACCENT, 1.5, true)
	for d: Vector2 in [Vector2.LEFT, Vector2.RIGHT, Vector2.UP, Vector2.DOWN]:
		ln(ci, p + d * (r - 4.0 * k), p + d * (r + 6.0 * k), UiKit.ACCENT)
	caps_c(ci, p + Vector2(0.0, r + 20.0 * k), "landing", fs(10), UiKit.TEXT)
	mono_c(ci, p + Vector2(0.0, r + 33.0 * k), "%d m" % int(round(Defs.flat(at - s.position).length())), fs(10), UiKit.DIM)


## Where his rifle is laid: four ticks round the middle of the glass, apart
## by how wide his rounds may go (`CommanderView.spread`), fading as the
## rifle comes up to his eye. There the rifle's own sight is the mark: the
## ACOG's red chevron is drawn on the lens; an AK's iron sights are on the
## rifle itself. From over his shoulder the cross sits on the first ground
## along his line of sight.
func _draw_cross(ci: CanvasItem, size: Vector2) -> void:
	var c := size * 0.5
	var eyes := cv.view_name() == CommanderView.EYES
	if not eyes:
		var from := cv.drawn() + Vector3.UP * cv.eye_height()
		var to := from + cv.aim_dir() * 90.0
		var hit: Dictionary = cv.world.terrain.ray_ground(from, to) if cv.world.terrain != null else {}
		var p := project(hit.position if not hit.is_empty() else to)
		if p.is_finite():
			c = p
	var a := clampf(1.0 - cv.ads * 1.8, 0.0, 1.0) if eyes else 1.0
	if cv.on_ladder():
		a = 0.0  # (his weapon's slung)
	if a > 0.01:
		# (the cone itself, as it looks through this lens: a round goes nowhere outside it)
		var gap := maxf(4.0 * k, tan(cv.spread) / tan(deg_to_rad(cv.world.cam.cam.fov) * 0.5) * size.y * 0.5)
		var arm := 9.0 * k
		for d: Vector2 in [Vector2.LEFT, Vector2.RIGHT, Vector2.UP, Vector2.DOWN]:
			ci.draw_line(c + d * gap, c + d * (gap + arm), UiKit.fa(SHADE, 0.5 * a), 3.0)
			ci.draw_line(c + d * (gap + 0.5), c + d * (gap + arm - 0.5), UiKit.fa(UiKit.TEXT, a), 1.5)
		ci.draw_circle(c, 1.2, UiKit.fa(UiKit.TEXT, a * 0.8))
	if cv.frag.live():
		_draw_fuze(ci, c)
	if eyes and cv.ads > 0.6 and cv.hands != null and cv.hands.reflex:
		_draw_reflex(ci, size)
	if cv.scoped():
		_draw_scope(ci, size)


## What's left of the fuze of the grenade in his hand: a ring round the cross that burns away.
func _draw_fuze(ci: CanvasItem, c: Vector2) -> void:
	var left := clampf(1.0 - cv.frag.burnt / HandGrenade.FUZE, 0.0, 1.0)
	var col := UiKit.BAD if left < 0.35 else (UiKit.WARN if left < 0.65 else UiKit.TEXT)
	var r := 30.0 * k
	ci.draw_arc(c, r, 0.0, TAU, 48, UiKit.fa(SHADE, 0.35), 3.0 * k, true)
	ci.draw_arc(c, r, -PI * 0.5, -PI * 0.5 + TAU * left, 48, col, 2.0 * k, true)


## A lit sight's mark (a ring and dot, a dot, a chevron) is a light a long way off: however the window
## jumps about as the rifle kicks, they stay on what he's aiming at, and are
## seen only through the glass. Drawn here and not on the rifle, where the
## smoothing between frames drags them across the view.
func _draw_reflex(ci: CanvasItem, size: Vector2) -> void:
	var glass := PackedVector2Array()
	for corner in cv.hands.glass():
		var p := project(corner)
		if not p.is_finite():
			return
		glass.append(p)
	var c := size * 0.5
	var px := size.y * 0.5 / tan(deg_to_rad(cv.world.cam.cam.fov) * 0.5)  # pixels a radian, near the middle
	var on := Geometry2D.is_point_in_polygon(c, glass)
	match cv.hands.mark:
		"dot":
			if on:
				_point_of_light(ci, c, 2.4 * k)
			return
		"chevron":
			# (its point is where the round goes; the ticks either side are for a man running)
			if on:
				var h := 0.0052 * px
				for wide: Array in [[5.0, 0.26], [2.0, 1.0]]:
					var red := UiKit.fa(SIGHT_RED, float(wide[1]))
					ci.draw_polyline(PackedVector2Array([c + Vector2(-h, h * 1.1), c, c + Vector2(h, h * 1.1)]), red, float(wide[0]) * k, true)
					for side: float in [-1.0, 1.0]:
						ci.draw_line(c + Vector2(side * h * 2.0, h * 1.1), c + Vector2(side * h * 3.6, h * 1.1), red, float(wide[0]) * k, true)
			return
	var r := RING * px
	var was := c + Vector2(r, 0.0)
	var lit := Geometry2D.is_point_in_polygon(was, glass)
	for i in range(1, 49):
		var now := c + Vector2.from_angle(TAU * i / 48.0) * r
		var now_lit := Geometry2D.is_point_in_polygon(now, glass)
		if lit and now_lit:
			# (a hologram's made with a laser: it's never quite even, and crawls as the eye moves)
			var grain := 0.80 + 0.20 * sin(i * 12.9898 + cv.hands.gun.position.x * 9000.0) * sin(i * 4.1 + cv.hands.gun.position.y * 7000.0)
			ci.draw_line(was, now, UiKit.fa(SIGHT_RED, 0.10), 9.0 * k)
			ci.draw_line(was, now, UiKit.fa(SIGHT_RED, 0.24), 4.2 * k)
			ci.draw_line(was, now, UiKit.fa(SIGHT_HOT, grain), 1.5 * k, true)
		was = now
		lit = now_lit
	if on:
		_point_of_light(ci, c, 1.6 * k)


## A lit sight's dot: too bright for the eye at its middle, glowing into the coating round it.
func _point_of_light(ci: CanvasItem, c: Vector2, r: float) -> void:
	for halo: Array in [[5.0, 0.05], [3.3, 0.09], [2.1, 0.20]]:
		ci.draw_circle(c, r * float(halo[0]), UiKit.fa(SIGHT_RED, float(halo[1])))
	ci.draw_circle(c, r, SIGHT_RED, true, -1.0, true)
	ci.draw_circle(c, r * 0.55, Color(1.0, 0.62, 0.50), true, -1.0, true)


## Through a scope: the wires of the one that's on his rifle, in the picture its
## glass makes (ScopeView). They're fixed to what he aims at, the middle of the
## view, and end at the glass's edge wherever the kick has put that.
func _draw_scope(ci: CanvasItem, size: Vector2) -> void:
	var glass := cv.scope
	if glass == null:
		return
	var seen := glass.seen()
	if seen < 0.02:
		return
	var c := size * 0.5
	_glass_r = glass.clear * size.y * 0.985
	_glass_c = c + glass.at * size.y
	# (a thousandth of the distance, across or up, is this much of the glass)
	var mil := size.y * 0.5 / tan(deg_to_rad(cv.world.cam.cam.fov) * 0.5) * 0.001
	var ink := UiKit.fa(EYEPIECE, 0.9 * seen)
	var lit := UiKit.fa(GLASS_RED, seen)
	match cv.hands.mark:
		"mils":
			_draw_mils(ci, c, mil, ink, lit)
		"pso":
			_draw_pso(ci, c, _glass_r, mil, ink, lit)
		_:
			_draw_acog(ci, c, _glass_r, ink, lit)


var _glass_r := 0.0  # the eyepiece's glass on the screen, for the wires (px)
var _glass_c := Vector2.ZERO


## The edge of the scope's glass from `from`, going `way` (a unit).
func _to_rim(from: Vector2, way: Vector2) -> Vector2:
	var d := from - _glass_c
	var along := d.dot(way)
	return from + way * (-along + sqrt(maxf(along * along - d.length_squared() + _glass_r * _glass_r, 0.0)))


## Something lit in the glass: the line itself, and its glow on the coatings.
func _glows(ci: CanvasItem, line: PackedVector2Array, col: Color, wide: float) -> void:
	ci.draw_polyline(line, UiKit.fa(col, 0.10 * col.a), wide * 4.5, true)
	ci.draw_polyline(line, UiKit.fa(col, 0.22 * col.a), wide * 2.3, true)
	ci.draw_polyline(line, col, wide, true)


## The ACOG's: the lit red chevron on the middle and the bullet-drop marks below
## it (the ranges they're for beside them), the horizontal wire either side.
func _draw_acog(ci: CanvasItem, c: Vector2, r: float, ink: Color, lit: Color) -> void:
	# the wire across, broken round the middle
	for way: Vector2 in [Vector2.LEFT, Vector2.RIGHT]:
		ci.draw_line(c + way * r * 0.3, _to_rim(c, way), ink, 1.6 * k, true)
	ci.draw_line(c + Vector2(0.0, r * 0.5), _to_rim(c, Vector2.DOWN), ink, 1.6 * k, true)
	var h := 9.0 * k
	_glows(ci, PackedVector2Array([c + Vector2(-h, h * 1.15), c, c + Vector2(h, h * 1.15)]), lit, 2.5 * k)
	for i in 4:
		var yy := c.y + (26.0 + i * 20.0) * k
		var half := (13.0 - i * 2.5) * k
		ci.draw_line(Vector2(c.x - half, yy), Vector2(c.x + half, yy), ink, 1.5 * k, true)
		UiKit.mono_at(ci, Vector2(c.x + half + 6.0 * k, yy + 4.0 * k), "%d" % (4 + i * 2), fs(9), UiKit.fa(ink, ink.a * 0.8), false)


## The six-power's: a fine cross with a stroke every thousandth of the distance
## and a longer one every five, heavy posts out to the rim to find it by, and
## a red point lit in the middle.
func _draw_mils(ci: CanvasItem, c: Vector2, mil: float, ink: Color, lit: Color) -> void:
	var fine := maxf(1.0, 1.1 * k)
	var out := mil * 20.0
	for way: Vector2 in [Vector2.LEFT, Vector2.RIGHT, Vector2.UP, Vector2.DOWN]:
		ci.draw_line(c + way * mil * 0.8, c + way * out, ink, fine, true)
		ci.draw_line(c + way * out, _to_rim(c, way), ink, 4.5 * k)
		var off := Vector2(way.y, way.x).abs()
		for i in range(1, 20):
			var half := (5.5 if i % 5 == 0 else 2.2) * k
			ci.draw_line(c + way * mil * i - off * half, c + way * mil * i + off * half, ink, fine, true)
	for i: int in [5, 10, 15]:
		UiKit.mono_at(ci, c + Vector2(10.0 * k, mil * i + 3.5 * k), str(i), fs(8), UiKit.fa(ink, ink.a * 0.85), false)
	ci.draw_circle(c, 5.0 * k, UiKit.fa(lit, 0.14 * lit.a))
	ci.draw_circle(c, 1.5 * k, lit, true, -1.0, true)


## How tall a man stands, for the scale that tells how far off one is (m).
const MAN_TALL := 1.75

## The PSO's: a chevron to lay on him, three more below it for 600, 800 and a
## thousand metres, each as far down as the round falls by there; strokes either
## side to allow for the wind; and, low on the left, the scale he stands a man
## between: the number over his head is how many hundreds of metres off he is.
func _draw_pso(ci: CanvasItem, c: Vector2, r: float, mil: float, ink: Color, lit: Color) -> void:
	var line := 1.5 * k
	var round_of: Array = Ballistics.CARTRIDGES["7.62x54R"]
	var h := 6.5 * k
	for far: float in [0.0, 600.0, 800.0, 1000.0]:
		var at := c
		if far > 0.0:
			at.y -= Ballistics.height(round_of, far) / far * 1000.0 * mil
		var chevron := PackedVector2Array([at + Vector2(-h, h * 1.3), at, at + Vector2(h, h * 1.3)])
		if far == 0.0:
			_glows(ci, chevron, lit, 2.2 * k)
		else:
			ci.draw_polyline(chevron, ink, line, true)
	for side: float in [-1.0, 1.0]:
		ci.draw_line(c + Vector2(side * mil * 12.0, 0.0), c + Vector2(side * mil * 30.0, 0.0), ink, line, true)
		for i in range(2, 11):
			ci.draw_line(c + Vector2(side * mil * i, 0.0), c + Vector2(side * mil * i, (8.0 if i % 5 == 0 else 4.5) * k), ink, line, true)
		UiKit.mono_at(ci, c + Vector2(side * mil * 10.0 - 6.0 * k, -5.0 * k), "10", fs(8), UiKit.fa(ink, ink.a * 0.9), false)
	var foot := c + Vector2(-r * 0.52, r * 0.52)
	var step := 24.0 * k
	var heads := PackedVector2Array()
	for hundreds: float in [1.0, 1.25, 1.5, 2.0, 2.5, 3.0, 4.0, 5.0, 6.0]:
		var head := foot + Vector2((hundreds - 1.0) * step, -MAN_TALL / hundreds * 10.0 * mil)
		heads.append(head)
		if is_equal_approx(hundreds, roundf(hundreds)):
			ci.draw_line(head, head - Vector2(0.0, 5.0 * k), ink, line, true)
			UiKit.mono_at(ci, head + Vector2(-2.5 * k, -8.0 * k), str(int(hundreds)), fs(9), UiKit.fa(ink, ink.a * 0.95), false)
	ci.draw_polyline(heads, ink, line, true)
	ci.draw_line(foot, foot + Vector2(step * 5.0, 0.0), ink, line, true)


## How far below the middle of the view the word of a man put down is: under
## the cross from the hip; through a scope, below its marks for the drop; and
## with any other sight at his eye, clear above it, where it hides neither the
## glass nor the next man.
static func down_at(high: float, ads: float, optic: bool, scaled: float) -> float:
	if ads <= 0.5:
		return 62.0 * scaled
	return high * (0.3 if optic else -0.17)


## A round of his found a man: four short strokes round the middle, snapping
## in from wide and gone in a blink; longer for his head; red, larger and
## slower to go for the one that puts him down, with a word under it.
func _draw_hit(ci: CanvasItem, size: Vector2) -> void:
	var c := size * 0.5
	if _down_t > 0.0 and _down_words != "":
		var under := down_at(size.y, cv.ads, cv.hands != null and cv.hands.optic, k)
		var at := c + Vector2(-UiKit.caps_w(_down_words, fs(12)) * 0.5, under)
		var fade := clampf(_down_t / 0.4, 0.0, 1.0)
		# (a shade under the letters: it may lie on a bright cloud)
		for off: Vector2 in [Vector2(1.0, 1.0), Vector2(-1.0, 1.0), Vector2(0.0, 2.0)]:
			UiKit.caps_at(ci, at + off * k, _down_words, fs(12), UiKit.fa(SHADE, 0.6 * fade))
		UiKit.caps_at(ci, at, _down_words, fs(12), UiKit.fa(UiKit.TEXT, fade))
	var down := _kill_t > 0.0
	var left := _kill_t / KILL_MARK if down else _hit_t / HIT_MARK
	if left <= 0.0:
		return
	var a := clampf(left * 1.8, 0.0, 1.0)
	var col := UiKit.BAD if down else UiKit.TEXT
	var out := (6.0 + 9.0 * pow(left, 5.0)) * k
	var arm := (9.0 if _head_t <= 0.0 else 13.0) * (1.35 if down else 1.0) * k
	for d: Vector2 in [Vector2(1, 1), Vector2(-1, 1), Vector2(1, -1), Vector2(-1, -1)]:
		var u := d.normalized()
		ci.draw_line(c + u * out, c + u * (out + arm), UiKit.fa(SHADE, 0.6 * a), 4.5 * k)
		ci.draw_line(c + u * out, c + u * (out + arm), UiKit.fa(col, a), 2.2 * k)


## Hurt: an arc at the edge of the glass the way the round came, fading; and
## the whole edge reddening as he weakens.
func _draw_hurt(ci: CanvasItem, size: Vector2) -> void:
	var hp := clampf(float(kit().hp), 0.0, 1.0)
	var low := clampf((0.4 - hp) / 0.4, 0.0, 1.0) * 0.55 + clampf(_hurt_t - 0.9, 0.0, 0.5) * 0.5
	if low > 0.01:
		_vignette(ci, size, UiKit.fa(UiKit.BAD, low), 150.0 * k)
	if _hurt_t <= 0.0 or _hurt_from.length_squared() < 0.0001:
		return
	# the round's way, against where he's looking: an angle round the glass
	# from its top, clockwise
	var yaw := cv.pilot.controls.aim_yaw
	var fwd := Vector2(-sin(yaw), -cos(yaw))
	var rgt := Vector2(cos(yaw), -sin(yaw))
	var from := Vector2(_hurt_from.x, _hurt_from.z).normalized()
	var ang := atan2(from.dot(rgt), from.dot(fwd))
	var c := size * 0.5
	var r := minf(size.x, size.y) * 0.3
	var mid := ang - PI * 0.5  # (draw_arc counts from +x, clockwise on the screen)
	var a := clampf(_hurt_t / 1.4, 0.0, 1.0)
	ci.draw_arc(c, r, mid - 0.3, mid + 0.3, 24, UiKit.fa(SHADE, 0.5 * a), 9.0 * k)
	ci.draw_arc(c, r, mid - 0.28, mid + 0.28, 24, UiKit.fa(UiKit.BAD, 0.9 * a), 5.0 * k)


## A soft band of `col` in from each edge, `depth` px deep.
func _vignette(ci: CanvasItem, size: Vector2, col: Color, depth: float) -> void:
	var none := UiKit.fa(col, 0.0)
	var w := size.x
	var h := size.y
	for quad: Array in [
			[Vector2(0, 0), Vector2(w, 0), Vector2(w - depth, depth), Vector2(depth, depth)],
			[Vector2(0, h), Vector2(w, h), Vector2(w - depth, h - depth), Vector2(depth, h - depth)],
			[Vector2(0, 0), Vector2(0, h), Vector2(depth, h - depth), Vector2(depth, depth)],
			[Vector2(w, 0), Vector2(w, h), Vector2(w - depth, h - depth), Vector2(w - depth, depth)]]:
		ci.draw_polygon(PackedVector2Array(quad), PackedColorArray([col, col, none, none]))


## The vehicle beside him he can climb into, and the key that does it.
func _draw_board(ci: CanvasItem, size: Vector2) -> void:
	var seat := cv.boardable()
	var text := ""
	if seat != null:
		text = "get in " + seat.display_name()
	else:
		# (or the tower at his feet, or the one he's up: Vantage)
		var tower := cv.climbable()
		if tower == null:
			return
		text = ("climb down " if cv.up_on(tower) else "climb ") + tower.display_name()
	var key := Keys.label("foot_use")
	_draw_press(ci, size.x * 0.5, size.y * 0.5 + 104.0 * k, key, text, UiKit.TEXT)


## A key and what it does, over whatever he's looking at: on a strip of shade
## that fades out at its ends, or pale paint and bright grass swallow it.
func _draw_press(ci: CanvasItem, mid: float, y: float, key: String, text: String, col: Color) -> void:
	var cap := fs(15)
	var say := fs(17)
	var gap := 9.0 * k
	var cap_w := maxf(UiKit.mono_w(key, cap) + 8.0, cap + 4.0)
	var w := cap_w + gap + UiKit.caps_w(text, say)
	var ink := UiKit.panel_shade(0.5)
	var none := UiKit.fa(ink, 0.0)
	var top := y - say - 5.0 * k
	var foot := y + 9.0 * k
	var run := 46.0 * k
	for side: float in [-1.0, 1.0]:
		var near := mid + side * (w * 0.5 - run * 0.3)
		var far := mid + side * (w * 0.5 + run)
		ci.draw_primitive(PackedVector2Array([Vector2(mid, top), Vector2(near, top), Vector2(near, foot), Vector2(mid, foot)]), PackedColorArray([ink, ink, ink, ink]), PackedVector2Array())
		ci.draw_primitive(PackedVector2Array([Vector2(near, top), Vector2(far, top), Vector2(far, foot), Vector2(near, foot)]), PackedColorArray([ink, none, none, ink]), PackedVector2Array())
	var x := mid - w * 0.5
	UiKit.key(ci, Vector2(x, y - cap - 0.5), key, true, cap)
	UiKit.caps_at(ci, Vector2(x + cap_w + gap, y), text, say, col)


## The keys he's most likely to want, across the foot of the glass, `shown`
## of the way in. (In a trench battle, what he can call up stays.)
func _draw_keys(ci: CanvasItem, at: Vector2, shown: float) -> void:
	var keys := []
	if CommanderBody.in_air(cv.s):
		keys = [["foot_fwd", "steer (with the movement keys)"], ["foot_view", "view"], ["foot_map", "map"], ["help", "controls"]]
	elif shown > 0.0:
		keys = [["foot_aim", "aim"], ["foot_crouch", "crouch"], ["foot_prone", "prone"], ["foot_grenade", "grenade"], ["foot_mark", "mark"],
			["foot_view", "view"], ["foot_map", "map"], ["help", "controls"]]
		if cv.hands != null and cv.hands.lamp != null:
			keys.insert(5, ["foot_light", "torch"])
	if not CommanderBody.in_air(cv.s) and not HudTrench.state(cv.world).is_empty():
		keys.push_front(["foot_supply", "supply %d" % HudTrench.supply(cv.world)])
		shown = 1.0
	var sz := fs(12)
	var total := 0.0
	for key: Array in keys:
		total += maxf(UiKit.mono_w(Keys.label(String(key[0])), sz) + 8.0, sz + 4.0) + 6.0 * k + UiKit.caps_w(String(key[1]), sz) + 18.0 * k
	var x := at.x - total * 0.5
	ci.draw_set_transform(Vector2(0.0, (1.0 - shown) * 26.0 * k))  # (they go down off the edge)
	for key: Array in keys:
		x += UiKit.key(ci, Vector2(x, at.y - sz - 1.0), Keys.label(String(key[0])), false, sz) + 6.0 * k
		x += UiKit.caps_at(ci, Vector2(x, at.y), String(key[1]), sz, _small()) + 18.0 * k
	ci.draw_set_transform(Vector2.ZERO)
