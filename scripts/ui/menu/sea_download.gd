class_name SeaDownload
extends CanvasLayer
## Sea Battles' ships, fetched the first time a browser player opens it. The
## website's build leaves the hull drawings and deck plans out of the game and
## puts them beside it as sea.pck (.github/scripts/viewer_build.py). Every
## other build carries them, so there's nothing to wait for.

signal finished(ready: bool)

const PACK := "sea.pck"
## One of the files the pack carries: without it, the pack is still to come.
const SAMPLE := "res://assets/sea/plans/yamato.json"
const WHY := "The ships didn't arrive. Check your connection, then open Sea Battles again."
const UPDATED := "Frontline has been updated since you opened it. Reload the page, then open Sea Battles again."

var url := ""
## Where the pack is written. A browser keeps it in memory, with the game's own.
var file := PACK
## The size the page expects, unpacked (viewer_manifest.py). 0: it doesn't say.
var size := 0
var dialog: JoinDialog
var _request: HTTPRequest


static func needed() -> bool:
	return not ResourceLoader.exists(SAMPLE)


func _init() -> void:
	layer = 110  # over the menu and the Field Manual, under the curtain
	if OS.has_feature("web"):
		url = str(JavaScriptBridge.eval("new URL('%s', location.href).href" % PACK))
		size = int(JavaScriptBridge.eval("Number((window.frontlineLaterPacks || {})['%s'] || 0)" % PACK))


func _ready() -> void:
	set_process(false)
	dialog = JoinDialog.new()
	dialog.theme = UiKit.theme()
	add_child(dialog)
	dialog.cancelled.connect(_end.bind(false))
	# (closing the box after a failure emits no `cancelled`)
	dialog.visibility_changed.connect(func() -> void:
		if not dialog.visible:
			_end.call_deferred(false))


## Fetches the pack and mounts it. True once the ships are in the game; false
## if the player cancelled, or when they close the box that says what failed.
func fetch() -> bool:
	_start.call_deferred()
	return await finished


func _start() -> void:
	dialog.begin("Sea Battles", "Preparing the fleet")
	dialog.step("Downloading the ships")
	_request = HTTPRequest.new()
	# A browser unpacks the reply itself. Asked to, the game would try again.
	_request.accept_gzip = false
	_request.download_file = file
	add_child(_request)
	_request.request_completed.connect(_arrived)
	if _request.request(url) != OK:
		dialog.fail("Download failed", WHY)
		return
	set_process(true)


func _process(_dt: float) -> void:
	var got := _request.get_downloaded_bytes()
	if size > 0 and got > 0:
		dialog.update_step("Downloading the ships  %d%%" % mini(100, int(100.0 * got / size)))


func _arrived(result: int, code: int, _headers: PackedStringArray, _body: PackedByteArray) -> void:
	set_process(false)
	if result != HTTPRequest.RESULT_SUCCESS or code != 200:
		dialog.fail("Download failed", WHY)
	elif size > 0 and FileAccess.get_size(file) != size:
		dialog.fail("Download failed", UPDATED)
	elif not ProjectSettings.load_resource_pack(file, false) or needed():
		dialog.fail("Download failed", WHY)
	else:
		_end(true)


func _end(ready_to_sail: bool) -> void:
	set_process(false)
	if _request:
		_request.cancel_request()
	finished.emit(ready_to_sail)
