class_name HudTrench
extends Control
## Trench Assault on the HUD, over the map and on foot alike. Top centre, the
## front: the five positions as lettered squares in the order they fall, the
## ones taken filled in the attackers' colour and the one being fought over
## filling as it's taken, with its name, who's on it and what the attack has
## left to spend. Under it, over the map, the button that puts the player into
## the trench and what supply buys (a tile each).
##
## On foot the same front is drawn on the glass (CommanderHud), and what
## supply buys is a strip along the foot of it, opened with a key and bought
## with the number keys, so nobody has to leave the fight for it.

const CELL := 26.0  # a position's square
const LINK := 20.0  # and the line to the next
const TILE := Vector2(56, 38)
const TILE_GAP := 6.0
const DROP_W := 132.0  # the drop-in button, first in the row
const PLATE_H := 94.0
const LEFT := 356.0  # clear of the order of battle

var hud: Hud
var _tiles: Array[Button] = []
var _drop: Button
var _built := -1  # the side the tiles are for


## What the battle says of it ({} out of this mode).
static func state(w: World) -> Dictionary:
	return w.mission_info.get("trench", {}) if not w.mission_info.is_empty() and int(w.mission_info.get("over", 0)) == 0 else {}


static func supply(w: World) -> int:
	return int((w.team_info[w.local_team] as Dictionary).get("supply", 0)) if w.local_team in [0, 1] else 0


## Seconds till an item ([id, name, code, cost, ready at, cd]) can be bought again.
static func wait(w: World, it: Array) -> float:
	return maxf(0.0, float(it[4]) - w.time)


static func can_buy(w: World, it: Array) -> bool:
	return wait(w, it) <= 0.0 and supply(w) >= int(it[3])


static func buy(w: World, it: Array) -> void:
	Sfx.ui("click" if can_buy(w, it) else "ui_tick")
	w.send_cmd({"t": "trench", "buy": String(it[0])})


func _ready() -> void:
	_drop = UiKit.primary_button("Drop in", DROP_W, TILE.y)
	_drop.pressed.connect(func() -> void:
		Sfx.ui("click")
		hud.world.send_cmd({"t": "trench", "deploy": true}))
	add_child(_drop)


func _process(_dt: float) -> void:
	var st := state(hud.world)
	visible = not st.is_empty()
	if not visible:
		return
	var w := hud.world
	var mine := w.local_team == int(st.side)
	if _built != int(st.side):
		_build(st)
	var shop: Array = st.shop
	var row := shop.size() * (TILE.x + TILE_GAP) + DROP_W + 4.0
	var x := maxf(LEFT, roundf((size.x - row) * 0.5))
	for i: int in _tiles.size():
		var b := _tiles[i]
		b.visible = mine
		b.position = Vector2(x + DROP_W + 10.0 + i * (TILE.x + TILE_GAP), PLATE_H)
		b.disabled = not can_buy(w, shop[i])
	_drop.visible = mine
	_drop.position = Vector2(x, PLATE_H)
	var left := maxf(0.0, float((st.wait as Dictionary).get(w.local_peer, 0.0)) - w.time)
	var body := has_body(w)
	_drop.disabled = left > 0.0 and not body
	_drop.text = "YOUR SOLDIER" if body else ("DROP IN  %d" % ceili(left) if left > 0.0 else "DROP IN")
	_drop.tooltip_text = "Fight on foot, from your side's trench nearest the front (%s)." % Keys.label("commander_drop")
	queue_redraw()


## Whether the player here has a soldier on the field already.
static func has_body(w: World) -> bool:
	for s in w.soldiers:
		if s.owner_peer == w.local_peer and s.utype in ["commander", "r_commander"] and s.life == Soldier.Life.ALIVE:
			return true
	return false


func _build(st: Dictionary) -> void:
	_built = int(st.side)
	for b: Button in _tiles:
		b.queue_free()
	_tiles.clear()
	for it: Array in st.shop:
		var b := UiKit.button("", "secondary", TILE.x, TILE.y)
		b.size = TILE
		b.tooltip_text = "%s: %d supply" % [String(it[1]), int(it[3])]
		var i := _tiles.size()
		b.pressed.connect(func() -> void: buy(hud.world, (state(hud.world).shop as Array)[i]))
		b.draw.connect(func() -> void: _draw_tile(b, i))
		add_child(b)
		_tiles.append(b)


func _draw_tile(b: Button, i: int) -> void:
	var st := state(hud.world)
	if not st.is_empty():
		tile(b, Rect2(Vector2.ZERO, TILE), hud.world, (st.shop as Array)[i])


## One item: its code, its price, and while it can't be had again yet the wait
## draining across its foot.
static func tile(ci: CanvasItem, r: Rect2, w: World, it: Array, number := 0) -> void:
	var left := wait(w, it)
	var ok := can_buy(w, it)
	ci.draw_rect(r, UiKit.panel_shade(0.72 if ok else 0.5))
	ci.draw_rect(r, UiKit.ACCENT if ok else UiKit.LINE, false, 1.0)
	var col := UiKit.TEXT if ok else UiKit.FAINT
	if number > 0:
		UiKit.mono_at(ci, r.position + Vector2(6, 13), str(number), 10, UiKit.ACCENT if ok else UiKit.FAINT, false)
	var code := String(it[2])
	UiKit.caps_at(ci, r.position + Vector2((r.size.x - UiKit.caps_w(code, 14)) * 0.5, 18), code, 14, col, false)
	var cost := "%d s" % ceili(left) if left > 0.0 else str(int(it[3]))
	UiKit.mono_at(ci, r.position + Vector2((r.size.x - UiKit.mono_w(cost, 11)) * 0.5, 33), cost, 11, (UiKit.WARN if left > 0.0 else UiKit.GOOD) if ok or left > 0.0 else UiKit.FAINT, false)
	if left > 0.0:
		ci.draw_rect(Rect2(r.position + Vector2(0, r.size.y - 2.0), Vector2(r.size.x * (1.0 - left / maxf(1.0, float(it[5]))), 2.0)), UiKit.WARN)


func _draw() -> void:
	var st := state(hud.world)
	if not st.is_empty():
		front(self, Vector2(roundf(size.x * 0.5), 14.0), st, hud.world.local_team)


## The front, `at` its top centre.
static func front(ci: CanvasItem, at: Vector2, st: Dictionary, team: int) -> void:
	var names: Array = st.names
	var active := int(st.active)
	var prog := clampf(float(st.prog), 0.0, 1.0)
	var atk: Color = Defs.TEAM_COLORS[TrenchAssault.ATTACK]
	var dfn: Color = Defs.TEAM_COLORS[TrenchAssault.DEFEND]
	var wide := names.size() * CELL + (names.size() - 1) * LINK
	var x := at.x - wide * 0.5
	for i: int in names.size():
		var r := Rect2(roundf(x), at.y, CELL, CELL)
		if i > 0:
			ci.draw_rect(Rect2(r.position.x - LINK, at.y + CELL * 0.5 - 1.0, LINK, 2.0), UiKit.fa(atk if i <= active else UiKit.DIM, 0.8))
		ci.draw_rect(r, UiKit.panel_shade(0.8))
		if i < active:
			ci.draw_rect(r, UiKit.fa(atk, 0.75))
		elif i == active:
			ci.draw_rect(r, UiKit.fa(dfn, 0.35))
			ci.draw_rect(Rect2(r.position.x, r.end.y - r.size.y * prog, r.size.x, r.size.y * prog), UiKit.fa(atk, 0.85))
			ci.draw_rect(r, UiKit.TEXT, false, 2.0)
		else:
			ci.draw_rect(r, UiKit.fa(dfn, 0.3))
		var letter := String.chr(65 + i)
		UiKit.caps_at(ci, Vector2(r.get_center().x - UiKit.caps_w(letter, 14) * 0.5, at.y + 18.0), letter, 14, UiKit.TEXT if i <= active else UiKit.DIM)
		x += CELL + LINK
	var place := String(names[active]).to_upper()
	var ours: bool = team == TrenchAssault.ATTACK
	var say: Array = {"take": ["TAKING" if ours else "LOSING IT", ours], "lose": ["PUSHED BACK" if ours else "RETAKING", not ours],
		"even": ["CONTESTED", true], "hold": ["TAKE IT" if ours else "HOLDING", true]}[String(st.state)]
	var col := UiKit.WARN if String(st.state) == "even" else ((UiKit.GOOD if bool(say[1]) else UiKit.BAD) if String(st.state) != "hold" else UiKit.ACCENT)
	# what the attack has left to spend: the clock both sides watch
	var left := int(st.tickets)
	var tick := "%d LEFT" % left
	var men := "%d v %d" % [int(st.att if ours else st.def), int(st.def if ours else st.att)]
	var nw := UiKit.caps_w(place, 13)
	var sw := UiKit.caps_w(String(say[0]), 12)
	var mw := UiKit.mono_w(men, 12)
	var tw := UiKit.mono_w(tick, 12)
	var px := roundf(at.x - (nw + sw + mw + tw + 36.0) * 0.5)
	var y := at.y + CELL + 20.0
	UiKit.caps_at(ci, Vector2(px, y), place, 13, UiKit.TEXT)
	UiKit.caps_at(ci, Vector2(px + nw + 12.0, y), String(say[0]), 12, col)
	UiKit.mono_at(ci, Vector2(px + nw + sw + 24.0, y), men, 12, UiKit.DIM)
	UiKit.mono_at(ci, Vector2(px + nw + sw + mw + 36.0, y), tick, 12, UiKit.TEXT if left > 25 else (UiKit.BAD if ours else UiKit.GOOD))
	if prog > 0.0:
		UiFx.bar(ci, Rect2(roundf(at.x - 90.0), y + 8.0, 180.0, 5.0), prog, atk)


## (on foot) What supply buys, a strip centred on `at`, each with its number.
static func strip(ci: CanvasItem, at: Vector2, w: World, st: Dictionary) -> void:
	var shop: Array = st.shop
	var row := shop.size() * (TILE.x + TILE_GAP) + DROP_W + 4.0
	var x := roundf(at.x - row * 0.5)
	var t := "SUPPLY %d" % supply(w)
	UiKit.caps_at(ci, Vector2(x, at.y - 10.0), t, 12, UiKit.ACCENT)
	var up := "+%d/M" % int(float(st.inc) * 60.0)
	UiKit.mono_at(ci, Vector2(x + UiKit.caps_w(t, 12) + 10.0, at.y - 10.0), up, 11, UiKit.DIM)
	for i: int in shop.size():
		tile(ci, Rect2(Vector2(x + DROP_W + 10.0 + i * (TILE.x + TILE_GAP), at.y), TILE), w, shop[i], i + 1)
