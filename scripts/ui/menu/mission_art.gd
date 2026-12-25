class_name MissionArt
extends Control
## The painted scene of a mission, or of the kind of country a battle is
## fought over: at the head of the Missions panel and behind the loading
## screen's readout. It fills its rect whole (cropped, never squashed) and
## fades and darkens across it as it's told to, so that text reads over it.
##
## The pictures load on a worker (request), never in the way of a frame: until
## one is in, whatever lies behind shows, and a battle never waits for it. A
## build may leave them out (the browser's does, to spare the download).

const FOLDER := "res://assets/menu_art/"
const FADE := 0.35  # seconds for a picture to come in

static var _asked := ""  # the picture requested and not yet taken

## How the picture is laid over what's behind it, from its left edge to its
## right (or its top to its bottom, `down`): [how far across, strength,
## brightness] at each stop, evened out between them.
var stops: Array[Vector3] = [Vector3(0, 1, 1), Vector3(1, 1, 1)]
var down := false
var focus := Vector2(0.5, 0.5)  # which part is kept where the rect's shape crops it
var push := 0.0  # how far in the view has moved (0: the whole picture)
var _tex: Texture2D
var _path := ""
var _shown := 0.0


## The picture for a battle with these settings: its mission's, or its country's.
static func path_of(settings: Dictionary) -> String:
	var mission := String(settings.get("mission", ""))
	return FOLDER + (mission if mission != "" else Biomes.of(settings)) + ".jpg"


## Starts loading a picture that will be wanted soon.
static func request(path: String) -> void:
	if path == _asked or not ResourceLoader.exists(path):
		return
	if ResourceLoader.load_threaded_request(path, "Texture2D") == OK:
		_release()
		_asked = path


## Lets go of a picture that was requested and never shown.
static func _release() -> void:
	if _asked != "" and ResourceLoader.load_threaded_get_status(_asked) == ResourceLoader.THREAD_LOAD_LOADED:
		ResourceLoader.load_threaded_get(_asked)
	_asked = ""


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	clip_contents = true
	set_process(false)


## Shows the picture at `path`, once it's in, in place of the last one.
func show_picture(path: String) -> void:
	if path == _path:
		return
	_path = path
	_tex = null
	_shown = 0.0
	request(path)
	set_process(true)
	_take(true)
	queue_redraw()


func _process(dt: float) -> void:
	if _tex == null:
		_take(dt > 0.1)
		return
	_shown = move_toward(_shown, 1.0, dt / FADE)
	queue_redraw()
	if _shown >= 1.0:
		set_process(false)


## Takes the picture if it has loaded. `whole`: at full strength at once, not
## fading in (the frames aren't coming steadily: a half-faded picture would
## hang there while the battlefield is built).
func _take(whole: bool) -> void:
	if _asked != _path:
		set_process(false)  # (not in this build)
		return
	var status := ResourceLoader.load_threaded_get_status(_path)
	if status == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
		return
	_asked = ""
	if status != ResourceLoader.THREAD_LOAD_LOADED:
		set_process(false)
		return
	_tex = ResourceLoader.load_threaded_get(_path) as Texture2D
	_shown = 1.0 if whole or UiMotion.reduced() else 0.0
	queue_redraw()


func _draw() -> void:
	if _tex == null or size.x < 1.0 or size.y < 1.0:
		return
	# the part of the picture the rect shows, as a fraction of it
	var shape := (size.x / size.y) / (float(_tex.get_width()) / _tex.get_height())
	var part := Vector2(minf(shape, 1.0), minf(1.0 / shape, 1.0)) / (1.0 + push)
	var from := (Vector2.ONE - part) * focus
	for i in stops.size() - 1:
		var a := stops[i]
		var b := stops[i + 1]
		var corners: Array[Vector2] = [Vector2(a.x, 0), Vector2(b.x, 0), Vector2(b.x, 1), Vector2(a.x, 1)]
		if down:
			corners = [Vector2(0, a.x), Vector2(1, a.x), Vector2(1, b.x), Vector2(0, b.x)]
		var ca := Color(a.z, a.z, a.z, a.y * _shown)
		var cb := Color(b.z, b.z, b.z, b.y * _shown)
		var cols: Array[Color] = [ca, cb, cb, ca]
		if down:
			cols = [ca, ca, cb, cb]
		var points := PackedVector2Array()
		var uvs := PackedVector2Array()
		for c in corners:
			points.append(c * size)
			uvs.append(from + c * part)
		draw_primitive(points, PackedColorArray(cols), uvs, _tex)
