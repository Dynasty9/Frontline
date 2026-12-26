class_name HudGroups
extends Control
## The control groups as a strip of chips, for a Mac played with its trackpad
## alone (shown with the trackpad tools, HudTrackpad): a chip for each group
## that's set, with how many squads and vehicles are in it, and a "+" that
## makes the selection the next free group. Click a chip to select its group
## (twice quickly: the camera goes there); right-click (two fingers) to make
## it the selection now, or, with nothing selected, to forget it. The number
## keys and Ctrl+number still do the same.

const H := 26.0
const CHIP_W := 40.0
const GAP := 4.0
const ORDER := [1, 2, 3, 4, 5, 6, 7, 8, 9, 0]

var hud: Hud
var _hover := -1  # the chip under the cursor: its index in _chips()


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	custom_minimum_size = Vector2(CHIP_W, H)


func _inp() -> PlayerInput:
	return hud.world.input if hud != null and hud.world != null else null


func _has_sel(inp: PlayerInput) -> bool:
	return not inp.sel_squads.is_empty() or not inp.sel_vehicles.is_empty()


## The chips as they stand: each group's number, then -1 for the "+" (when
## there's a selection to make a group of and a number free for it).
func chips() -> Array[int]:
	var out: Array[int] = []
	var inp := _inp()
	if inp == null:
		return out
	for n: int in ORDER:
		if inp.groups.has(n):
			out.append(n)
	if _has_sel(inp) and inp.free_group() >= 0:
		out.append(-1)
	return out


## How wide the strip is now.
func want_w() -> float:
	var n := chips().size()
	return maxf(CHIP_W, n * CHIP_W + maxf(0.0, n - 1.0) * GAP)


func _index(p: Vector2) -> int:
	var n := chips().size()
	for i in n:
		if Rect2(i * (CHIP_W + GAP), 0, CHIP_W, H).has_point(p):
			return i
	return -1


func _get_tooltip(at: Vector2) -> String:
	var cs := chips()
	var i := _index(at)
	if i < 0:
		return ""
	if cs[i] < 0:
		return "New group\nMakes the selection group %d." % _inp().free_group()
	return "Group %d\nClick to select it, twice to go there. Right-click (two fingers) to make it the selection now; with nothing selected, to forget it." % cs[i]


func _gui_input(ev: InputEvent) -> void:
	if ev is InputEventMouseMotion:
		var h := _index((ev as InputEventMouseMotion).position)
		if h != _hover:
			_hover = h
			queue_redraw()
	elif ev is InputEventMouseButton and (ev as InputEventMouseButton).pressed:
		var mb := ev as InputEventMouseButton
		if mb.button_index != MOUSE_BUTTON_LEFT and mb.button_index != MOUSE_BUTTON_RIGHT:
			return
		var i := _index(mb.position)
		if i < 0:
			return
		accept_event()
		press(chips()[i], mb.button_index == MOUSE_BUTTON_RIGHT)


## What a click on chip N does (-1: the "+"); `set` for a right click.
func press(n: int, set_it := false) -> void:
	var inp := _inp()
	if inp == null:
		return
	if n < 0:
		var f := inp.free_group()
		if f >= 0:
			inp.set_group(f)
	elif set_it:
		inp.set_group(n)
	else:
		inp.pick_group(n)
	Sfx.ui("click")
	queue_redraw()


func _notification(what: int) -> void:
	if what == NOTIFICATION_MOUSE_EXIT:
		_hover = -1
		queue_redraw()


## Is group N what's selected now?
func _is_sel(inp: PlayerInput, n: int) -> bool:
	var g: Dictionary = inp.groups[n]
	return _has_sel(inp) and g.s == inp.sel_squads and g.v == inp.sel_vehicles


## Each chip a figure over a rule, as the layer tools: no boxes; the group
## that's selected in the accent, its size in small figures beside it.
func _draw() -> void:
	var inp := _inp()
	if inp == null:
		return
	var cs := chips()
	for i in cs.size():
		var r := Rect2(i * (CHIP_W + GAP), 0, CHIP_W, H)
		if i == _hover:
			draw_rect(r, UiKit.fa(UiKit.TEXT, 0.06))
		var n: int = cs[i]
		if n < 0:
			var col := UiKit.TEXT if i == _hover else UiKit.FAINT
			var c := r.get_center()
			draw_line(c + Vector2(-6, 0), c + Vector2(6, 0), col, 1.6)
			draw_line(c + Vector2(0, -6), c + Vector2(0, 6), col, 1.6)
			continue
		var lit := _is_sel(inp, n)
		var col2 := UiKit.ACCENT if lit else (UiKit.TEXT if i == _hover else UiKit.FAINT)
		draw_line(Vector2(r.position.x + 4.0, r.end.y - 1.0), Vector2(r.end.x - 4.0, r.end.y - 1.0), col2, 1.4)
		UiKit.text_f(self, UiKit.mono(600), r.position + Vector2(7.0, 18.0), str(n), 15, col2)
		var g: Dictionary = inp.groups[n]
		var size_n: int = (g.s as Array).size() + (g.v as Array).size()
		UiKit.text_f(self, UiKit.mono(400), r.position + Vector2(20.0, 17.0), str(size_n), 10, UiKit.fa(col2, 0.8))
