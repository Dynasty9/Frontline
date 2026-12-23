extends Node
## Puts this computer's battles online: every battle's orders (.flr, see
## ReplayBrowser) go up to the matchmaker while the player is signed in,
## whenever the game gets round to it, so anyone's game can watch any battle
## again (the menu's Replays, Online). Nothing waits on it: a battle just
## fought goes up a little after it ends, the rest on the next pass (one every
## few minutes, and at sign-in), one file at a time. What has gone up is noted
## in user://replays/online.json (file -> its key), so each goes once; a file
## the matchmaker turns down as no battle's orders is noted too, with no key.
## (Online's child: Online.orders. Names no game class, like the rest of the
## autoloads: it reads the files itself.)

signal synced(path: String, key: String)  # a battle's orders went up

const DIR := "user://replays"
const NOTED := "user://replays/online.json"
## Battles fetched from online land here (and never go back up).
const FETCHED := "user://replays/online"
const EVERY_S := 300.0
## A file still being written (its battle not over, no @end) is left until it
## has sat this long: the battle was closed outright.
const SETTLE_S := 600
const GAP_S := 2.0
const MAX_A_PASS := 40
const ReplayBrowserScript := preload("res://scripts/ui/menu/replay_browser.gd")

var enabled := true
var error := ""  # why the last fetch failed
var _noted: Dictionary = {}  # path relative to DIR -> key ("" for a file refused)
var _busy := false
var _t := 0.0


func _ready() -> void:
	var v: Variant = JSON.parse_string(FileAccess.get_file_as_string(NOTED)) if FileAccess.file_exists(NOTED) else null
	if v is Dictionary:
		_noted = v
	_t = 20.0  # (the first pass a little after launch, not in the title's way)


func _process(delta: float) -> void:
	_t -= delta
	if _t <= 0.0:
		_t = EVERY_S
		sync()


## Soon: a battle just ended (its host's process writes its file's end a moment after the result).
func soon(seconds := 15.0) -> void:
	_t = minf(_t, seconds)


## The key a battle went online under, or "" (not yet, or never).
func key_of(path: String) -> String:
	return String(_noted.get(_rel(path), ""))


## Every battle on this computer not yet online, up, one by one, newest first.
func sync() -> void:
	var online: Node = get_parent()
	if _busy or not enabled or not online.signed_in() or not online.record_battles:
		return
	_busy = true
	var todo: Array = []
	_scan(DIR, todo, 0)
	todo.sort_custom(func(a: Array, b: Array) -> bool: return int(a[1]) > int(b[1]))
	var sent := 0
	for f: Array in todo:
		if sent >= MAX_A_PASS or not online.signed_in():
			break
		var path := String(f[0])
		var text := FileAccess.get_file_as_string(path)
		var lines := text.strip_edges().split("\n")
		var over := lines.size() > 1 and lines[-1].contains("\"@end\"")
		if not over and Time.get_unix_time_from_system() - int(f[1]) < SETTLE_S:
			continue  # (being written: a battle going on)
		var r: Dictionary = await upload(path, text)
		sent += 1
		if r.ok:
			_note(path, String(r.data.get("key", "")))
			synced.emit(path, String(r.data.get("key", "")))
		elif int(r.code) in [400, 413]:
			_note(path, "")  # (no battle's orders, or too big to take: not again)
		else:
			break  # (the matchmaker is away, or we're signed out: next pass)
		await get_tree().create_timer(GAP_S).timeout
	_busy = false


## One file up: {ok, code, data: {key, kept}, error}.
func upload(path: String, text := "") -> Dictionary:
	if text.is_empty():
		text = FileAccess.get_file_as_string(path)
	var e: Dictionary = ReplayBrowserScript.read(path)
	var who := Array(String(e.get("who", "")).split(", ", false))
	var meta := {"what": String(e.get("what", "")), "who": who, "length": float(e.get("length", 0.0)), "winner": int(e.get("winner", -1))}
	var gz := text.to_utf8_buffer().compress(FileAccess.COMPRESSION_GZIP)
	return await get_parent().api(HTTPClient.METHOD_POST, "/me/orders", {"data": Marshalls.raw_to_base64(gz), "meta": meta},
		PackedStringArray(), 30.0, true)


## Battles kept online, newest first: {ok, data: {battles: [{key, what, who, version, platform, played_at, length_s, ...}]}}.
## version: only those that version plays ("" for all).
func browse(version: String, before := "") -> Dictionary:
	var q := "/orders?limit=50"
	if not version.is_empty():
		q += "&version=" + version.uri_encode()
	if not before.is_empty():
		q += "&before=" + before.uri_encode()
	return await get_parent().api(HTTPClient.METHOD_GET, q)


## One battle's orders fetched to this computer: the file's path, or "" with
## the reason in `error`.
func fetch(key: String) -> String:
	error = ""
	var path := FETCHED.path_join(key + ".flr")
	if FileAccess.file_exists(path):
		return path
	var r: Dictionary = await get_parent().api(HTTPClient.METHOD_GET, "/orders/%s/data" % key.uri_encode(), null, PackedStringArray(), 30.0)
	if not r.ok:
		error = String(r.error)
		return ""
	var raw := Marshalls.base64_to_raw(String(r.data.get("data", ""))).decompress_dynamic(32 * 1024 * 1024, FileAccess.COMPRESSION_GZIP)
	if not raw.get_string_from_utf8().begins_with("{\"frontline_orders\""):
		error = "That battle's orders came back unreadable."
		return ""
	DirAccess.make_dir_recursive_absolute(FETCHED)
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f == null:
		error = "Couldn't save the battle here."
		return ""
	f.store_buffer(raw)
	f.close()
	_note(path, key)  # (it's online already)
	return path


## .flr files not yet online: [path, modified], here and one folder down
## (beside a recording), but not those fetched from online or kept for watching.
func _scan(dir: String, todo: Array, depth: int) -> void:
	for f in DirAccess.get_files_at(dir):
		if f.get_extension() == "flr":
			var path := dir.path_join(f)
			if not _noted.has(_rel(path)):
				todo.append([path, FileAccess.get_modified_time(path)])
	if depth == 0:
		for d in DirAccess.get_directories_at(dir):
			if d != "watched" and d != "online":
				_scan(dir.path_join(d), todo, 1)


func _rel(path: String) -> String:
	return path.trim_prefix(DIR + "/")


func _note(path: String, key: String) -> void:
	_noted[_rel(path)] = key
	DirAccess.make_dir_recursive_absolute(DIR)
	var f := FileAccess.open(NOTED, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(_noted))
