class_name StatsTabBar
extends Control
## The tabs as capitals, the open one in the accent and underlined (it cuts
## to the new one: a display doesn't glide); the classified note sits on the right.

const FS := 13
var p: StatsPanel
var note := ""
var _hover := -1
var _rects: Array = []

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	mouse_exited.connect(func() -> void: _hover = -1; queue_redraw())

func _draw() -> void:
	_rects.clear()
	var f := UiKit.cond(600, 2)
	var base := size.y - 14.0
	var x := 2.0
	for i in StatsPanel.TABS.size():
		var lab := String(StatsPanel.TABS[i][1]).to_upper()
		var w := UiFx.width(f, lab, FS)
		_rects.append(Rect2(x - 12.0, 0.0, w + 24.0, size.y))
		var on: bool = StatsPanel.TABS[i][0] == p.tab
		var col := UiKit.ACCENT if on else (UiKit.TEXT if i == _hover else UiKit.FAINT)
		draw_string(f, Vector2(x, base), lab, HORIZONTAL_ALIGNMENT_LEFT, -1, FS, col)
		x += w + 30.0
	draw_line(Vector2(0, size.y - 0.5), Vector2(size.x, size.y - 0.5), UiKit.LINE, 1.0)
	for i in StatsPanel.TABS.size():
		if StatsPanel.TABS[i][0] == p.tab:
			var ur: Rect2 = _rects[i]
			draw_rect(Rect2(ur.position.x + 12.0, size.y - 2.0, ur.size.x - 24.0, 2.0), UiKit.ACCENT)
	if note != "":
		draw_string(UiKit.cond(600, 1), Vector2(0, base), note.to_upper(), HORIZONTAL_ALIGNMENT_RIGHT, size.x - 4.0, 11, UiKit.FAINT)

func _gui_input(ev: InputEvent) -> void:
	if ev is InputEventMouseMotion:
		var h := -1
		for i in _rects.size():
			if (_rects[i] as Rect2).has_point(ev.position):
				h = i
		if h != _hover:
			_hover = h
			queue_redraw()
	elif ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT:
		for i in _rects.size():
			if (_rects[i] as Rect2).has_point(ev.position):
				var key: String = StatsPanel.TABS[i][0]
				if key != p.tab:
					Sfx.ui("click", -10.0)
					Sfx.ui("ui_whoosh", -22.0, 1.35)
					p.show_tab(key)
				return
