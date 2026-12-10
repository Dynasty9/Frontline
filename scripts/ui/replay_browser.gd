class_name ReplayBrowser
extends PanelContainer
## The menu's Replays: every battle kept on this computer, newest first. A
## battle is kept as its orders (a .flr file: its set-up and what the players
## did, BattleOrders), which the game plays again to watch it, StarCraft's way;
## so a replay plays back only in the version of the game it was played in,
## and one from another version says which. Open File takes a replay from
## anywhere (one a friend sent), an AI benchmark battle's orders, or an older
## recording (a folder).
## Signal (docs/UI.md): ruled rows on the sheet's ink, names in capitals, every
## figure in mono; a replay this version can't play in the bad colour.
## (Part of the menu: it names no game class, and reads the files itself.)

signal closed

const DIR := "user://replays"
const ROW_H := 40
const SHOWN := 200

var _list: VBoxContainer
var _empty: Label
var _count: Label
var _note: Label


func _ready() -> void:
	add_theme_stylebox_override("panel", UiKit.frame(Color(-1, 0, 0), 22.0, 0.0, 14.0, 0.93))
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 14)
	add_child(v)
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 22)
	v.add_child(top)
	top.add_child(UiKit.caps("Replays", 18, UiKit.TEXT, 600, 2))
	_count = UiKit.mono_label("", 11, UiKit.FAINT)
	_count.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_count.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	top.add_child(_count)
	var open := UiKit.button("Open file", "secondary", 120, 30)
	open.pressed.connect(_open_file)
	top.add_child(open)
	var folder := UiKit.button("Show folder", "quiet", 120, 30)
	folder.pressed.connect(func() -> void:
		DirAccess.make_dir_recursive_absolute(DIR)
		OS.shell_open(ProjectSettings.globalize_path(DIR)))
	top.add_child(folder)
	var close := UiKit.button("Close", "quiet", 90, 30)
	close.pressed.connect(func() -> void: closed.emit())
	top.add_child(close)
	_note = UiKit.label("", 13, UiKit.DIM)
	_note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_note.text = "Every battle you play is kept here as its orders: a few kilobytes that play the whole battle again, as it happened. Pick one to watch it."
	v.add_child(_note)
	_list = VBoxContainer.new()
	_list.add_theme_constant_override("separation", 0)
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var scroll := UiKit.scroll_content(v, _list)
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_empty = UiKit.label("No battles kept yet. Play one, and it's here when it's over.", 13, UiKit.FAINT)
	v.add_child(_empty)


func refresh() -> void:
	for c in _list.get_children():
		c.queue_free()
	var found: Array = []
	_scan(DIR, found, 0)
	found.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return int(a.when) > int(b.when))
	_empty.visible = found.is_empty()
	_count.text = "%d kept" % found.size()
	for i in mini(found.size(), SHOWN):
		_list.add_child(_row(found[i]))


## .flr files here and one folder down (a recorded battle keeps its orders in its folder).
func _scan(dir: String, found: Array, depth: int) -> void:
	for f in DirAccess.get_files_at(dir):
		if f.get_extension() == "flr":
			var e := read(dir.path_join(f))
			if not e.is_empty():
				found.append(e)
	if depth == 0:
		for d in DirAccess.get_directories_at(dir):
			if d != "watched":
				_scan(dir.path_join(d), found, 1)


## What a replay file says about its battle: when, what kind, who, how long,
## and whether this version plays it ({} when it isn't one).
static func read(path: String) -> Dictionary:
	var text := FileAccess.get_file_as_string(path)
	var lines := text.strip_edges().split("\n")
	var head: Variant = JSON.parse_string(lines[0]) if not lines.is_empty() else null
	if not head is Dictionary or not (head as Dictionary).has("frontline_orders"):
		return {}
	var s: Variant = bytes_to_var(Marshalls.base64_to_raw(String(head.get("settings", "")))) if head.get("settings") is String else {}
	var settings: Dictionary = s if s is Dictionary else {}
	var length := 0.0
	var winner := -1
	var last: Variant = JSON.parse_string(lines[-1]) if lines.size() > 1 else null
	if last is Array and (last as Array).size() == 4 and String(last[2]) == "@end" and last[3] is Dictionary:
		length = float(last[3].get("time", 0.0))
		winner = int(last[3].get("winner", -1))
	var who: Array = []
	for p: Variant in (settings.get("players", {}) as Dictionary).values():
		if p is Dictionary and int(p.get("team", -1)) >= 0:
			who.append(String(p.get("name", "")))
	var what := String(settings.get("name", ""))
	if settings.has("mission"):
		what = "Mission · " + String(settings.mission).capitalize()
	elif what.is_empty():
		what = ("Co-op" if String(settings.get("mode", "")) == "coop" else "Battle") + " · %d m" % int(settings.get("map_size", 1024))
	var version := String(head.get("version", "?"))
	return {"path": path, "when": FileAccess.get_modified_time(path), "date": String(head.get("date", "")).replace("T", " ").left(16),
		"what": what, "who": ", ".join(who), "length": length, "winner": winner, "version": version, "ours": version == Updater.version}


func _row(e: Dictionary) -> Control:
	var b := Button.new()
	b.flat = true
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(0, ROW_H)
	b.tooltip_text = String(e.path)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 18)
	h.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	h.offset_left = 12
	h.offset_right = -12
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(h)
	var date := UiKit.mono_label(String(e.date), 12, UiKit.DIM)
	date.custom_minimum_size.x = 140
	h.add_child(date)
	var what := UiKit.caps(String(e.what), 13, UiKit.TEXT, 600)
	what.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	what.clip_text = true
	h.add_child(what)
	var who := UiKit.label(String(e.who), 12, UiKit.DIM)
	who.custom_minimum_size.x = 220
	who.clip_text = true
	h.add_child(who)
	var length := UiKit.mono_label(UiKit.fmt_time(float(e.length)) if float(e.length) > 0.0 else "--:--", 12, UiKit.DIM)
	length.custom_minimum_size.x = 64
	h.add_child(length)
	var ver := UiKit.mono_label(String(e.version) if bool(e.ours) else "needs " + String(e.version), 12, UiKit.FAINT if bool(e.ours) else UiKit.BAD)
	ver.custom_minimum_size.x = 130
	h.add_child(ver)
	for c in h.get_children():
		(c as Control).mouse_filter = Control.MOUSE_FILTER_IGNORE
		(c as Control).size_flags_vertical = Control.SIZE_SHRINK_CENTER
	b.pressed.connect(func() -> void: _watch(String(e.path)))
	var rule := ColorRect.new()
	rule.color = UiKit.LINE
	rule.custom_minimum_size.y = 1
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 0)
	box.add_child(b)
	box.add_child(rule)
	return box


func _watch(path: String) -> void:
	var main := get_tree().root.get_node("Main")
	var why: String = main.watch_orders(path) if path.get_extension() in ["flr", "jsonl"] else ""
	if path.get_extension() not in ["flr", "jsonl"]:
		main.open_replay(path)
	if not why.is_empty():
		_note.text = why
		_note.add_theme_color_override("font_color", UiKit.BAD)


func _open_file() -> void:
	var dialog := FileDialog.new()
	dialog.title = "Open a replay"
	# (a replay is a .flr file; a benchmark battle's orders a .jsonl; an older recording a folder)
	dialog.file_mode = FileDialog.FILE_MODE_OPEN_ANY
	dialog.filters = PackedStringArray(["*.flr ; Frontline replay", "*.jsonl ; AI benchmark battle"])
	dialog.access = FileDialog.ACCESS_FILESYSTEM
	DirAccess.make_dir_recursive_absolute(DIR)
	dialog.current_dir = ProjectSettings.globalize_path(DIR)
	dialog.dir_selected.connect(func(path: String) -> void:
		_watch(path)
		dialog.queue_free())
	dialog.file_selected.connect(func(path: String) -> void:
		_watch(path)
		dialog.queue_free())
	dialog.canceled.connect(dialog.queue_free)
	add_child(dialog)
	dialog.popup_centered_ratio(0.7)
