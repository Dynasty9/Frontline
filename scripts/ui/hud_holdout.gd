class_name HudHoldout
extends Control
## The wave defence (Holdout) on the HUD, top centre: which wave, how many
## of it are still out there or how long till the next, the waves held as a
## counted bar, and between waves the three offers to pick from (any player
## on the side may pick; the first pick counts) and a button to bring the
## next wave on now.

const CARD := Vector2(236, 112)
const KIND_TEXT := {"unit": "Men", "kit": "Kit", "fires": "Fire support", "supply": "Supply"}

var hud: Hud
var _cards: Array = []  # the card buttons
var _ids: Array = []  # what each is (card id)
var _shown := ""  # the offers on show, as one string (rebuilt when they change)
var _now_btn: Button
var _row: HBoxContainer


func _ready() -> void:
	_row = HBoxContainer.new()
	_row.add_theme_constant_override("separation", 14)
	_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_row)
	_now_btn = UiKit.button("Next wave now", "secondary", 0, 28)
	_now_btn.tooltip_text = "Bring the next wave on now, without waiting out the break."
	_now_btn.pressed.connect(func():
		Sfx.ui("click")
		hud.world.send_cmd({"t": "holdout", "ready": true}))
	add_child(_now_btn)


func _hold() -> Dictionary:
	var info: Dictionary = hud.world.mission_info
	return info.get("hold", {}) if not info.is_empty() else {}


func _process(_dt: float) -> void:
	var h := _hold()
	visible = not h.is_empty() and int(hud.world.mission_info.get("over", 0)) == 0
	if not visible:
		return
	var cards: Array = h.get("cards", [])
	var key := str(cards)
	if key != _shown:
		_shown = key
		_build(cards)
	var brk := String(h.get("phase", "")) == "break"
	_now_btn.visible = brk and _left(h) > 5.0
	_now_btn.position = Vector2((size.x - _now_btn.size.x) * 0.5, 74.0)
	_row.visible = not cards.is_empty()
	_row.position = Vector2((size.x - _row.size.x) * 0.5, 232.0)
	queue_redraw()


func _left(h: Dictionary) -> float:
	return maxf(0.0, float(h.get("end", 0.0)) - hud.world.time)


func _build(cards: Array) -> void:
	for c in _cards:
		c.queue_free()
	_cards.clear()
	_ids.clear()
	for cd: Array in cards:
		var b := Button.new()
		b.custom_minimum_size = CARD
		b.focus_mode = Control.FOCUS_NONE
		b.add_theme_stylebox_override("normal", UiKit.box(UiKit.PANEL, 0, UiKit.LINE, 1, 12.0))
		var hot := UiKit.box(UiKit.PANEL, 0, UiKit.ACCENT, 1, 12.0)
		for st in ["hover", "pressed", "hover_pressed"]:
			b.add_theme_stylebox_override(st, hot)
		var v := VBoxContainer.new()
		v.mouse_filter = Control.MOUSE_FILTER_IGNORE
		v.add_theme_constant_override("separation", 4)
		v.position = Vector2(14, 10)
		v.size = CARD - Vector2(28, 20)
		var kind := UiKit.caps(String(KIND_TEXT.get(String(cd[1]), cd[1])), 11, UiKit.ACCENT)
		var title := UiKit.caps(String(cd[2]), 16, UiKit.TEXT, 700)
		var body := UiKit.label(String(cd[3]), 12, UiKit.DIM)
		body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		body.custom_minimum_size = Vector2(CARD.x - 28, 0)
		for l: Control in [kind, title, body]:
			l.mouse_filter = Control.MOUSE_FILTER_IGNORE
			v.add_child(l)
		b.add_child(v)
		var id := String(cd[0])
		b.pressed.connect(func():
			Sfx.ui("click")
			hud.world.send_cmd({"t": "holdout", "pick": id}))
		_row.add_child(b)
		_cards.append(b)
		_ids.append(id)
	if not cards.is_empty():
		Sfx.ui("objective")


## The wave, top centre: no box, capitals over a mono line and the bar.
func _draw() -> void:
	var h := _hold()
	if h.is_empty():
		return
	var cx := size.x * 0.5
	var wave := int(h.get("wave", 0))
	var of := int(h.get("of", 0))
	var brk := String(h.get("phase", "")) == "break"
	var title := "Wave %d" % maxi(1, wave + (1 if brk else 0))
	if of > 0:
		title += " / %d" % of
	UiKit.caps_at(self, Vector2(cx - UiKit.caps_w(title, 20) * 0.5, 34), title, 20, UiKit.TEXT)
	var line := ""
	var col := UiKit.ACCENT
	if brk:
		var left := _left(h)
		line = ("GET READY  %d:%02d" if wave == 0 else "NEXT WAVE  %d:%02d") % [int(left) / 60, int(left) % 60]
		col = UiKit.WARN if left < 10.0 else UiKit.ACCENT
	else:
		var n := int(h.get("left", 0))
		line = "%d HOSTILE%s" % [n, "" if n == 1 else "S"]
	line += "  ·  %d DOWN" % int(h.get("kills", 0))
	UiKit.mono_at(self, Vector2(cx - UiKit.mono_w(line, 12) * 0.5, 53), line, 12, col)
	if of > 0:
		var held := wave - (0 if brk else 1)
		var bw := of * 9.0 - 2.0
		UiKit.steps(self, Vector2(cx - bw * 0.5, 60), float(held), of, UiKit.GOOD, 7.0, 5.0)
	if not (h.get("cards", []) as Array).is_empty():
		var cap := "Reinforcements: pick one"
		UiKit.caps_at(self, Vector2(cx - UiKit.caps_w(cap, 12) * 0.5, 222), cap, 12, UiKit.ACCENT)
