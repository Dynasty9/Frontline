class_name MapSymbols
extends RefCounted
## Map symbols and icons shared by the HUD widgets: NATO unit symbols, status
## glyphs, guarded polygons and word wrap.

## The icon over a soldier for each Soldier.DOING state ("" = nothing worth an icon).
const DOING_GLYPH := ["", "", "", "fire", "supp", "pinned", "reload", "grenade", "cover",
	"medic", "drag", "medic", "build", "gun", "retreat", "ammo", "eye",
	"wounded", "wounded", "flag", "flag", "wounded", "", "drone", "melee",
	"noammo", "fire", "wounded", "dazed", "fire", "", "grenade", "supp",
	"fire", "supp", "chat", "chat", "smoke", "", "", "", "eye",
	"fire", "supp", ""]
## The badge next to a squad's symbol for its orders (holding: none), and its colour.
const ORDER_GLYPH := {"move": "move", "assault": "assault", "defend": "defend", "retreat": "retreat", "attack": "fire", "build": "build", "tunnel": "tunnel"}
const ORDER_COLORS := {"assault": Color(1.0, 0.56, 0.44), "attack": Color(1.0, 0.5, 0.4), "defend": Color(0.55, 0.85, 1.0), "retreat": Color(1.0, 0.8, 0.4), "build": Color(1.0, 0.84, 0.45)}


# --- NATO (APP-6) unit symbols ----------------------------------------------------------

## Draws a unit symbol centred on c: friendly = rectangle, hostile = diamond,
## the glyph inside says what it is (X infantry, oval armour, both mechanised,
## bow-tie rotary wing), a short tag above for teams (MG, AT, MORT, ENG).
static func nato_vec(ci: CanvasItem, c: Vector2, w: float, friendly: bool, team: int, glyph_v: String, tag := "", alpha := 1.0, subtle := false) -> void:
	var col: Color = Defs.TEAM_COLORS[team] if team >= 0 else Color(0.8, 0.8, 0.8)
	# In the world the men must remain visible through their symbol. The map
	# and roster keep solid counters, where there is no model underneath.
	var fill := Color(col.r, col.g, col.b, (0.14 if subtle else 0.82) * alpha)
	var ink := Color(0.02, 0.03, 0.03, 0.95 * alpha)
	if subtle:
		ink = UiKit.fa(col.lightened(0.15), 0.9 * alpha)
	var hw := w * 0.5
	var hh := w * 0.34
	var box := Rect2(c - Vector2(hw, hh), Vector2(w, hh * 2.0))
	if friendly:
		if subtle:
			ci.draw_rect(box, Color(0, 0, 0, 0.4 * alpha), false, 3.5)
		ci.draw_rect(box, fill)
		ci.draw_rect(box, ink, false, 1.5)
	else:
		var d := PackedVector2Array([c + Vector2(0, -hw * 0.8), c + Vector2(hw * 0.8, 0), c + Vector2(0, hw * 0.8), c + Vector2(-hw * 0.8, 0), c + Vector2(0, -hw * 0.8)])
		MapSymbols.poly(ci, d, fill)
		if subtle:
			ci.draw_polyline(d, Color(0, 0, 0, 0.4 * alpha), 3.5, true)
		ci.draw_polyline(d, ink, 1.5, true)
		box = Rect2(c - Vector2(hw * 0.42, hh * 0.62), Vector2(hw * 0.84, hh * 1.24))
	var lw := 1.4
	if glyph_v in ["inf", "mech"]:
		ci.draw_line(box.position, box.end, ink, lw, true)
		ci.draw_line(Vector2(box.position.x, box.end.y), Vector2(box.end.x, box.position.y), ink, lw, true)
	if glyph_v in ["armor", "mech", "motor"]:
		var ow := box.size.x * 0.62
		var oh := box.size.y * 0.5
		var pts := PackedVector2Array()
		for i in 25:
			var a := TAU * i / 24.0
			pts.append(c + Vector2(cos(a) * ow * 0.5, sin(a) * oh * 0.5))
		ci.draw_polyline(pts, ink, lw, true)
	if glyph_v == "motor":
		ci.draw_line(Vector2(box.position.x, box.end.y), Vector2(box.end.x, box.position.y), ink, lw, true)
	if glyph_v == "air":
		MapSymbols.poly(ci, PackedVector2Array([c, c + Vector2(-box.size.x * 0.35, -box.size.y * 0.3), c + Vector2(-box.size.x * 0.35, box.size.y * 0.3)]), ink)
		MapSymbols.poly(ci, PackedVector2Array([c, c + Vector2(box.size.x * 0.35, -box.size.y * 0.3), c + Vector2(box.size.x * 0.35, box.size.y * 0.3)]), ink)
	if tag != "":
		UiKit.text(ci, c + Vector2(-UiKit.text_width(tag, 9, 600) * 0.5, -hh - 3.0), tag, 9, Color(1, 1, 1, 0.9 * alpha), 600)


## Symbol and tag for a group of soldiers (one squad), from who's in it.
## (The HUD asks this for every squad several times a second, so it walks the
## men once with no allocation, and hands back shared read-only answers.)
static func squad_symbol(mem: Array) -> Array:
	var kinds := 0
	for s: Variant in mem:
		kinds |= int(_SQUAD_KIND_BITS.get(s.utype, 0))
	if kinds & 1:
		return _SYM_MORT
	if kinds & 2:
		return _SYM_ENG
	if kinds & 4 and mem.size() <= 2:
		return _SYM_AT
	if kinds & 8:
		return _SYM_AA
	if kinds & 16 and mem.size() <= 2:
		return _SYM_MG
	if kinds & 64:
		return _SYM_MG  # (a section's tripod gun, its assistant and a rifleman)
	if kinds & 32:
		return _SYM_UAS
	if kinds & 128:
		return _SYM_SNP
	return _SYM_INF

const _SQUAD_KIND_BITS := {"mortar_gunner": 1, "r_mortar": 1, "engineer": 2, "digger": 2, "at_soldier": 4, "rpg": 4,
	"aa_soldier": 8, "igla": 8, "mg_gunner": 16, "pkm": 16, "fpv_op": 32, "gpmg_gunner": 64, "pk_gunner": 64,
	"sniper": 128, "r_sniper": 128}
const _SYM_MORT := ["inf", "MORT"]
const _SYM_ENG := ["inf", "ENG"]
const _SYM_AT := ["inf", "AT"]
const _SYM_AA := ["inf", "AA"]
const _SYM_MG := ["inf", "MG"]
const _SYM_UAS := ["inf", "UAS"]
const _SYM_SNP := ["inf", "SNP"]
const _SYM_INF := ["inf", ""]


static func vehicle_symbol(vk: String) -> Array:
	var d: Dictionary = Defs.VEHICLES.get(vk, {})
	if d.has("symbol"):
		return d.symbol
	match String(d.get("base", "")):
		"tank":
			return ["armor", ""]
		"afv":
			return ["mech", ""]
		"car", "ugv":
			return ["motor", ""]
		"spaa":
			return ["armor" if d.get("tracked", false) else "motor", "AA"]
		"arty":
			return ["arty", "SP"]
		"attack_heli", "lift_heli":
			return ["air", ""]
		"supply", "util":
			return ["motor", "LOG"]
	return ["motor", ""]


## A small status icon, by default on a round dark badge.
static func glyph_vec(ci: CanvasItem, kind: String, c: Vector2, r: float, col: Color, a := 1.0, badge := true) -> void:
	if a <= 0.01:
		return
	if badge:
		ci.draw_circle(c, r + 1.5, Color(0, 0, 0, 0.5 * a))
		ci.draw_circle(c, r, Color(0.05, 0.06, 0.05, 0.86 * a))
		ci.draw_arc(c, r, 0.0, TAU, 20, Color(col.r, col.g, col.b, 0.7 * a), 1.2, true)
	var k := Color(col.r, col.g, col.b, a)
	var s := r * (0.62 if badge else 0.92)
	var lw := maxf(1.3, r * 0.17)
	match kind:
		"fire":
			ci.draw_arc(c, s * 0.55, 0.0, TAU, 16, k, lw, true)
			for d: Vector2 in [Vector2.RIGHT, Vector2.LEFT, Vector2.UP, Vector2.DOWN]:
				ci.draw_line(c + d * s * 0.3, c + d * s * 1.0, k, lw, true)
		"supp", "pinned":
			var n := 2 if kind == "supp" else 3
			for i in n:
				var y := c.y - s * 0.7 + i * s * (1.3 / n)
				ci.draw_polyline(PackedVector2Array([Vector2(c.x - s * 0.75, y), Vector2(c.x, y + s * 0.5), Vector2(c.x + s * 0.75, y)]), k, lw, true)
		"reload", "noammo":
			var mag := PackedVector2Array([c + Vector2(-0.45, -0.85) * s, c + Vector2(0.2, -0.85) * s, c + Vector2(0.5, 0.8) * s, c + Vector2(-0.15, 0.9) * s])
			if kind == "reload":
				MapSymbols.poly(ci, mag, k)
			else:
				mag.append(mag[0])
				ci.draw_polyline(mag, k, lw, true)
				ci.draw_line(c + Vector2(-0.9, 0.9) * s, c + Vector2(0.9, -0.9) * s, k, lw, true)
		"ammo":
			for i in 3:
				var x := c.x + (i - 1) * s * 0.6
				ci.draw_rect(Rect2(x - s * 0.18, c.y - s * 0.45, s * 0.36, s * 1.2), k)
				ci.draw_circle(Vector2(x, c.y - s * 0.45), s * 0.18, k)
		"grenade":
			ci.draw_circle(c + Vector2(0, s * 0.2), s * 0.6, k)
			ci.draw_rect(Rect2(c + Vector2(-0.22, -0.85) * s, Vector2(0.44, 0.45) * s), k)
			ci.draw_line(c + Vector2(0.2, -0.7) * s, c + Vector2(0.75, -0.25) * s, k, lw, true)
		"medic", "wounded":
			var t := s * 0.3
			ci.draw_rect(Rect2(c - Vector2(t, s * 0.85), Vector2(t * 2.0, s * 1.7)), k)
			ci.draw_rect(Rect2(c - Vector2(s * 0.85, t), Vector2(s * 1.7, t * 2.0)), k)
		"drag":
			ci.draw_rect(Rect2(c + Vector2(-0.75, -0.5) * s, Vector2(0.3, 1.0) * s), k)
			ci.draw_rect(Rect2(c + Vector2(-1.1, -0.15) * s, Vector2(1.0, 0.3) * s), k)
			ci.draw_line(c, c + Vector2(0.7, 0) * s, k, lw, true)
			MapSymbols.poly(ci, PackedVector2Array([c + Vector2(1.05, 0) * s, c + Vector2(0.55, -0.4) * s, c + Vector2(0.55, 0.4) * s]), k)
		"build":
			ci.draw_line(c + Vector2(-0.7, 0.8) * s, c + Vector2(0.25, -0.15) * s, k, lw * 1.3, true)
			var d2 := Vector2(0.707, -0.707)
			var n2 := Vector2(0.707, 0.707)
			var h := c + Vector2(0.3, -0.3) * s
			MapSymbols.poly(ci, PackedVector2Array([h + n2 * s * 0.55 + d2 * s * 0.22, h - n2 * s * 0.55 + d2 * s * 0.22, h - n2 * s * 0.55 - d2 * s * 0.22, h + n2 * s * 0.55 - d2 * s * 0.22]), k)
		"gun":
			ci.draw_line(c + Vector2(-0.9, -0.2) * s, c + Vector2(0.95, -0.2) * s, k, lw, true)
			ci.draw_rect(Rect2(c + Vector2(-0.6, -0.45) * s, Vector2(0.75, 0.5) * s), k)
			ci.draw_line(c + Vector2(-0.1, 0.05) * s, c + Vector2(-0.6, 0.85) * s, k, lw, true)
			ci.draw_line(c + Vector2(-0.1, 0.05) * s, c + Vector2(0.4, 0.85) * s, k, lw, true)
		"retreat":
			for i in 2:
				var x2 := c.x + (i - 0.5) * s * 0.7 + s * 0.12
				ci.draw_polyline(PackedVector2Array([Vector2(x2 + s * 0.3, c.y - s * 0.7), Vector2(x2 - s * 0.35, c.y), Vector2(x2 + s * 0.3, c.y + s * 0.7)]), k, lw, true)
		"move":
			ci.draw_line(c + Vector2(-0.85, 0) * s, c + Vector2(0.3, 0) * s, k, lw, true)
			MapSymbols.poly(ci, PackedVector2Array([c + Vector2(0.95, 0) * s, c + Vector2(0.25, -0.55) * s, c + Vector2(0.25, 0.55) * s]), k)
		"assault":
			ci.draw_rect(Rect2(c + Vector2(-0.9, -0.22) * s, Vector2(1.15, 0.44) * s), k)
			MapSymbols.poly(ci, PackedVector2Array([c + Vector2(1.0, 0) * s, c + Vector2(0.2, -0.72) * s, c + Vector2(0.2, 0.72) * s]), k)
		"defend", "cover":
			var sh := PackedVector2Array([c + Vector2(-0.7, -0.8) * s, c + Vector2(0.7, -0.8) * s, c + Vector2(0.7, 0.05) * s, c + Vector2(0, 0.95) * s, c + Vector2(-0.7, 0.05) * s])
			if kind == "defend":
				MapSymbols.poly(ci, sh, k)
			else:
				sh.append(sh[0])
				ci.draw_polyline(sh, k, lw, true)
		"hold":
			ci.draw_rect(Rect2(c + Vector2(-0.55, -0.7) * s, Vector2(0.38, 1.4) * s), k)
			ci.draw_rect(Rect2(c + Vector2(0.17, -0.7) * s, Vector2(0.38, 1.4) * s), k)
		"flag":
			ci.draw_line(c + Vector2(-0.6, -0.9) * s, c + Vector2(-0.6, 0.95) * s, k, lw, true)
			MapSymbols.poly(ci, PackedVector2Array([c + Vector2(-0.6, -0.9) * s, c + Vector2(0.85, -0.65) * s, c + Vector2(0.6, -0.25) * s, c + Vector2(-0.6, -0.1) * s]), Color(1, 1, 1, a))
		"drone":
			ci.draw_line(c + Vector2(-0.7, -0.7) * s, c + Vector2(0.7, 0.7) * s, k, lw, true)
			ci.draw_line(c + Vector2(-0.7, 0.7) * s, c + Vector2(0.7, -0.7) * s, k, lw, true)
			for d3: Vector2 in [Vector2(-0.7, -0.7), Vector2(0.7, 0.7), Vector2(-0.7, 0.7), Vector2(0.7, -0.7)]:
				ci.draw_arc(c + d3 * s, s * 0.3, 0.0, TAU, 10, k, lw * 0.8, true)
		"melee":
			MapSymbols.poly(ci, PackedVector2Array([c + Vector2(0.85, -0.85) * s, c + Vector2(0.15, 0.05) * s, c + Vector2(-0.05, -0.15) * s]), k)
			ci.draw_line(c + Vector2(-0.25, -0.2) * s, c + Vector2(0.2, 0.25) * s, k, lw * 1.2, true)
			ci.draw_line(c + Vector2(0.0, 0.0) * s, c + Vector2(-0.7, 0.75) * s, k, lw * 1.5, true)
		"dazed":
			var tt := Time.get_ticks_msec() / 300.0
			for i in 3:
				var ang := tt + TAU * i / 3.0
				ci.draw_circle(c + Vector2(cos(ang), sin(ang) * 0.5) * s * 0.75, s * 0.2, k)
		"chat":
			ci.draw_rect(Rect2(c + Vector2(-0.9, -0.72) * s, Vector2(1.8, 1.15) * s), k)
			MapSymbols.poly(ci, PackedVector2Array([c + Vector2(-0.45, 0.4) * s, c + Vector2(0.0, 0.4) * s, c + Vector2(-0.55, 0.95) * s]), k)
			for i in 3:
				ci.draw_circle(c + Vector2(-0.45 + i * 0.45, -0.15) * s, s * 0.13, Color(0.05, 0.06, 0.05, a))
		"radio":
			var o := c + Vector2(-0.45, 0.35) * s
			ci.draw_circle(o, s * 0.24, k)
			ci.draw_arc(o, s * 0.65, -PI * 0.5, 0.0, 8, k, lw, true)
			ci.draw_arc(o, s * 1.1, -PI * 0.5, 0.0, 10, k, lw, true)
		"eye":
			var pts := PackedVector2Array()
			for i in 17:
				var ang2 := TAU * i / 16.0
				pts.append(c + Vector2(cos(ang2) * 0.9, sin(ang2) * 0.5) * s)
			ci.draw_polyline(pts, k, lw, true)
			ci.draw_circle(c, s * 0.28, k)
		"smoke":
			ci.draw_line(c + Vector2(-0.8, 0.45) * s, c + Vector2(0.5, 0.45) * s, k, lw * 1.6, true)
			ci.draw_polyline(PackedVector2Array([c + Vector2(0.55, 0.2) * s, c + Vector2(0.35, -0.2) * s, c + Vector2(0.6, -0.55) * s, c + Vector2(0.4, -0.9) * s]), k, lw * 0.8, true)
		"tunnel":
			ci.draw_arc(c + Vector2(0, 0.4) * s, s * 0.7, PI, TAU, 12, k, lw * 1.4, true)
			ci.draw_line(c + Vector2(-0.9, 0.45) * s, c + Vector2(0.9, 0.45) * s, k, lw, true)


## A squad's veterancy: one gold chevron per rank, stacked, its left edge at
## x and centred on y; with the share of the next rank earned as a thin bar
## under them (p < 0: none). Returns how wide it drew (0 for a green squad
## with nothing yet).
const VET_GOLD := Color(0.95, 0.78, 0.35)
const VET_TOP := 3  # (Veterancy.TOP: this file is loaded before the game's classes are)

static func vet_chevrons(ci: CanvasItem, x: float, y: float, rank: int, p: float, a := 1.0, edge := false, k := 1.0) -> float:
	if rank <= 0 and p <= 0.0:
		return 0.0
	var w := 10.0 * k
	var col := Color(VET_GOLD, a)
	var dim := Color(VET_GOLD, 0.25 * a)
	for i in VET_TOP:
		var cy := y + (3.5 - i * 3.6) * k
		if edge and i < rank:
			# (over the battlefield: a dark edge so it reads on sand and snow alike)
			ci.draw_polyline(PackedVector2Array([Vector2(x - 0.6, cy + 1.6 * k + 0.4), Vector2(x + w * 0.5, cy - 1.4 * k - 0.5), Vector2(x + w + 0.6, cy + 1.6 * k + 0.4)]), Color(0, 0, 0, 0.7 * a), 1.6 * k + 1.8, true)
		elif edge:
			continue  # (only the ranks it has, over the battlefield)
		ci.draw_polyline(PackedVector2Array([Vector2(x, cy + 1.6 * k), Vector2(x + w * 0.5, cy - 1.4 * k), Vector2(x + w, cy + 1.6 * k)]), col if i < rank else dim, 1.6 * k, true)
	if p >= 0.0 and rank < VET_TOP:
		ci.draw_rect(Rect2(x, y + 7.0, w, 1.5), dim)
		ci.draw_rect(Rect2(x, y + 7.0, w * clampf(p, 0.0, 1.0), 1.5), col)
	return w


## A filled polygon, skipped when it has collapsed to nothing on screen (points
## projected on top of each other, or off at infinity) so it can't fail to triangulate.
static func poly(ci: CanvasItem, pts: PackedVector2Array, col: Color) -> void:
	if pts.size() < 3:
		return
	var area := 0.0
	for i in pts.size():
		var a: Vector2 = pts[i]
		if not (is_finite(a.x) and is_finite(a.y)) or absf(a.x) > 20000.0 or absf(a.y) > 20000.0:
			return
		var b: Vector2 = pts[(i + 1) % pts.size()]
		area += a.x * b.y - b.x * a.y
	if absf(area) < 0.5:
		if OS.has_environment("FL_DEBUG_POLY"):
			print("degenerate polygon ", pts, """
""", get_stack())
		return
	ci.draw_colored_polygon(pts, col)


static func wrap(t: String, fs: int, weight: int, wmax: float) -> Array:
	var out := []
	var cur := ""
	for word in t.split(" "):
		var cand: String = word if cur == "" else cur + " " + word
		if cur != "" and UiKit.text_width(cand, fs, weight) > wmax:
			out.append(cur)
			cur = word
		else:
			cur = cand
	if cur != "":
		out.append(cur)
	return out



# --- the atlas: every symbol drawn once, then stamped as a sprite ---------------------
# Drawing a symbol from vector primitives every frame is a dozen canvas calls in
# GDScript; the HUD draws hundreds a frame. They're rendered once into a texture
# (an offscreen viewport) and each is then a single textured quad.

const CELL := 64.0
const NATO_W := 46.0  # symbol width inside its cell
const GLYPH_R := 24.0  # badge radius inside its cell
const NATO_GLYPHS := ["inf", "armor", "mech", "motor", "air"]
const GLYPH_KINDS := ["fire", "supp", "pinned", "reload", "noammo", "ammo", "grenade", "medic", "wounded", "drag",
	"build", "gun", "retreat", "move", "assault", "defend", "cover", "hold", "flag", "drone", "melee", "chat",
	"radio", "eye", "smoke", "tunnel"]
const COLS := 16

static var atlas: Texture2D
static var atlas_k := 1  # the atlas's pixels per interface pixel (more on a scaled-up interface)
static var _cells := {}  # key -> Rect2 in the atlas
static var _atlas_vp: SubViewport


static func _nato_key(friendly: bool, team: int, glyph_v: String, subtle := false) -> String:
	return "n%d%d%s%d" % [1 if friendly else 0, team + 1, glyph_v, 1 if subtle else 0]


static func _glyph_key(kind: String, badge: bool) -> String:
	return "g%d%s" % [1 if badge else 0, kind]


## The atlas resolution the interface scale wants: a symbol is never
## stretched past the size it was drawn at.
static func atlas_k_for(ui_factor: float) -> int:
	return clampi(ceili(ui_factor / 1.6), 1, 3)


## Builds the atlas under `parent` (a SubViewport that renders once), `k`
## pixels to each interface pixel. Building it again replaces the old one.
static func build_atlas(parent: Node, k := 1) -> void:
	if is_instance_valid(_atlas_vp):
		_atlas_vp.queue_free()
	atlas = null  # vector symbols until the new one has drawn
	atlas_k = k
	var keys := []
	for f: Variant in [true, false]:
		for t: int in [0, 1, -1]:
			for g: Variant in NATO_GLYPHS:
				for subtle: Variant in [false, true]:
					keys.append(["n", f, t, g, subtle])
	for kind: Variant in GLYPH_KINDS:
		for b: Variant in [true, false]:
			keys.append(["g", kind, b])
	var rows := ceili(keys.size() / float(COLS))
	var vp := SubViewport.new()
	vp.size = Vector2i(int(CELL) * k * COLS, int(CELL) * k * rows)
	vp.transparent_bg = true
	vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	vp.disable_3d = true
	parent.add_child(vp)
	_atlas_vp = vp
	var painter := AtlasPainter.new()
	painter.keys = keys
	painter.k = k
	painter.size = Vector2(vp.size)
	vp.add_child(painter)
	for i in keys.size():
		var it: Array = keys[i]
		var r := Rect2((i % COLS) * CELL * k, (i / COLS) * CELL * k, CELL * k, CELL * k)
		if it[0] == "n":
			_cells[_nato_key(it[1], it[2], it[3], it[4])] = r
		else:
			_cells[_glyph_key(it[1], it[2])] = r
	# the texture is ready once the viewport has drawn
	parent.get_tree().process_frame.connect(func() -> void:
		if is_instance_valid(vp) and vp == _atlas_vp:
			atlas = vp.get_texture(), CONNECT_ONE_SHOT)


class AtlasPainter extends Control:
	var keys: Array = []
	var k := 1

	func _draw() -> void:
		draw_set_transform(Vector2.ZERO, 0.0, Vector2(k, k))
		for i in keys.size():
			var it: Array = keys[i]
			var c := Vector2((i % COLS) * CELL + CELL * 0.5, (i / COLS) * CELL + CELL * 0.5)
			if it[0] == "n":
				MapSymbols.nato_vec(self, c, NATO_W, it[1], it[2], it[3], "", 1.0, it[4])
			else:
				MapSymbols.glyph_vec(self, it[1], c, GLYPH_R, Color(1, 1, 1), 1.0, it[2])


static func nato(ci: CanvasItem, c: Vector2, w: float, friendly: bool, team: int, glyph_v: String, tag := "", alpha := 1.0, subtle := false) -> void:
	var r: Variant = _cells.get(_nato_key(friendly, team, glyph_v, subtle)) if atlas else null
	if r == null:
		nato_vec(ci, c, w, friendly, team, glyph_v, tag, alpha, subtle)
		return
	var sz := CELL * w / NATO_W
	ci.draw_texture_rect_region(atlas, Rect2(c - Vector2(sz, sz) * 0.5, Vector2(sz, sz)), r, Color(1, 1, 1, alpha))
	if tag != "":
		UiKit.text(ci, c + Vector2(-UiKit.text_width(tag, 9, 600) * 0.5, -w * 0.34 - 3.0), tag, 9, Color(1, 1, 1, 0.9 * alpha), 600)


## The atlas cell of a symbol, for drawing it in a batch (SymbolBatch), and
## its key; an empty Rect2 while there's no atlas yet (draw it with nato then).
static func nato_cell(friendly: bool, team: int, glyph_kind: String, subtle := false) -> Array:
	var key := _nato_key(friendly, team, glyph_kind, subtle)
	var r: Variant = _cells.get(key) if atlas else null
	return [key, r if r != null else Rect2()]


## The square a symbol `w` wide fills, its cell's margin included.
static func nato_quad(w: float) -> float:
	return CELL * w / NATO_W


## A symbol's tag (MORT, AT...) above it, as nato draws it.
static func nato_tag(ci: CanvasItem, c: Vector2, w: float, tag: String, alpha: float) -> void:
	if tag != "":
		UiKit.text(ci, c + Vector2(-UiKit.text_width(tag, 9, 600) * 0.5, -w * 0.34 - 3.0), tag, 9, Color(1, 1, 1, 0.9 * alpha), 600)


static func glyph(ci: CanvasItem, kind: String, c: Vector2, r: float, col: Color, a := 1.0, badge := true) -> void:
	if a <= 0.01:
		return
	var cell: Variant = _cells.get(_glyph_key(kind, badge)) if atlas and kind != "dazed" else null
	if cell == null:
		glyph_vec(ci, kind, c, r, col, a, badge)
		return
	var sz := CELL * r / GLYPH_R
	ci.draw_texture_rect_region(atlas, Rect2(c - Vector2(sz, sz) * 0.5, Vector2(sz, sz)), cell, Color(col.r, col.g, col.b, a))
