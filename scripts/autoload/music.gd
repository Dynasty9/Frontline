extends Node
## The soundtrack: recorded orchestral pieces (assets/audio/music), one playing
## at a time and fading into the next.
##
## The menu plays the theme. A battle plays quiet pieces while little is
## happening and combat pieces while the fighting is hot (Atmosphere reports how
## hot). A quiet piece is followed by a rest that leaves the battlefield to the
## wind, and a whole combat piece by a breather, so a long fight isn't scored at
## full strength from end to end. Victory and defeat each have a piece of their
## own, played once.
##
## The website's build leaves the recordings out of the game, which a visitor
## downloads whole before it starts, and serves them beside it: there each piece
## is fetched when it's first wanted, and kept (.github/scripts/viewer_build.py).

const DIR := "res://assets/audio/music/"
## What each mood can play, and each piece's level in dB. The recordings come at
## different loudnesses; these put the quiet pieces well under the guns, the
## combat pieces just under them, and the theme and the endings in front.
const PIECES := {
	"menu": {"menu_theme": -4.5},
	"calm": {"calm_open_ground": -5.5, "calm_waiting": -6.5},
	"combat": {"combat_contact": -10.5, "combat_armour": -9.0},
	"victory": {"victory": -2.5},
	"defeat": {"defeat": -4.0},
}
const FADE_IN := {"calm": 4.0, "combat": 1.0}  # seconds; the rest start as recorded
const TAIL := 3.0  # a piece fades out over its last seconds, since not all of them end quiet
const MENU_REST := 6.0  # silence before the theme comes round again
const CALM_REST := Vector2(25.0, 50.0)
const BREATHER := 45.0
const FETCH_AGAIN := 30.0  # silence before a piece that didn't arrive is asked for again

## Combat music starts above the first and stops below the second, so fighting
## that comes and goes doesn't flick it on and off; nor does it stop before it
## has played COMBAT_MIN seconds.
const HOT := 0.5
const COOL := 0.2
const COMBAT_MIN := 25.0

var enabled := false
var heat := 0.0  # how hot the fighting is, 0..1 (Atmosphere sets it)

var _decks: Array[Deck] = []
var _live := 0  # the deck the current piece is on; the other is fading out or free
var _cue := ""  # what was asked for: "menu", "battle", "victory", "defeat", or "" for silence
var _mood := ""  # the kind of piece playing for it: in battle "calm" or "combat", else the cue
var _piece := ""
var _last_of := {}  # mood -> the piece it played last
var _loading := ""  # the piece on its way from the disk, or from the website
var _site := ""  # where the website keeps the recordings its build leaves out
var _fetching := {}  # piece -> true while it's on its way from there
var _fetched := {}  # piece -> its stream, once here
var _left := 0.0  # seconds left of the piece, up to its tail
var _rest := 0.0  # seconds of silence left before the next piece
var _breather := 0.0  # seconds before combat music may come back
var _played := 0.0  # seconds since the mood began
var _heat := 0.0
var _last_us := 0
var _clock := 0.0
var _rng := RandomNumberGenerator.new()
var _battle_on := true


## One of the two players a crossfade needs.
class Deck:
	var player := AudioStreamPlayer.new()
	var gain_db := 0.0
	var level := 0.0  # 0..1, how far it has faded in
	var pace := 0.0  # change of level a second

	func start(stream: AudioStream, db: float, fade: float) -> void:
		gain_db = db
		level = 0.0 if fade > 0.0 else 1.0
		pace = 1.0 / fade if fade > 0.0 else 0.0
		player.stream = stream
		_apply()
		player.play()

	func release(fade: float) -> void:
		pace = -1.0 / fade

	func step(dt: float) -> void:
		if not player.playing:
			return
		level = clampf(level + pace * dt, 0.0, 1.0)
		if pace < 0.0 and level <= 0.0:
			player.stop()
			player.stream = null
			return
		_apply()

	func _apply() -> void:
		player.volume_db = gain_db + linear_to_db(maxf(0.0001, sin(level * PI * 0.5)))


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	enabled = Sfx.enabled
	for i in 2:
		var d := Deck.new()
		d.player.bus = &"Music"
		add_child(d.player)
		_decks.append(d)
	if OS.has_feature("web"):
		_site = str(JavaScriptBridge.eval("new URL('music/', location.href).href"))
	_battle_on = bool(Settings.get_v("battle_music"))
	Settings.changed.connect(_on_settings)
	_rng.randomize()
	_last_us = Time.get_ticks_usec()
	set_process(enabled)


## Starts a cue: "menu" or "battle", or "" for silence. Whatever was playing
## fades away under it.
func play_cue(cue_name: String) -> void:
	if enabled and cue_name != _cue:
		_begin(cue_name, 2.5)


## The piece for the end of a battle: "victory" or "defeat". Plays once.
func sting(sting_name: String) -> void:
	if enabled:
		_begin(sting_name, 1.2)


func _begin(cue_name: String, fade_out: float) -> void:
	_cue = cue_name
	_rest = 0.0
	_breather = 0.0
	if _cue == "battle":
		heat = 0.0
		_heat = 0.0
	if _cue == "" or (_cue == "battle" and not _battle_on):
		_hush(fade_out)
	else:
		_play("calm" if _cue == "battle" else _cue, fade_out)


func _on_settings() -> void:
	var on := bool(Settings.get_v("battle_music"))
	if on == _battle_on:
		return
	_battle_on = on
	if _cue == "battle":
		_begin("battle", 1.5)


func _process(delta: float) -> void:
	var now := Time.get_ticks_usec()
	var wall := (now - _last_us) / 1000000.0
	_last_us = now
	# music keeps real time whatever speed the battle runs at (the movie writer's
	# fixed frames included)
	_step(delta / Engine.time_scale if Engine.time_scale > 0.0001 else wall)


func _step(dt: float) -> void:
	_heat = lerpf(_heat, heat, 1.0 - exp(-dt / (1.5 if heat > _heat else 10.0)))
	_start_loaded()
	for d in _decks:
		d.step(dt)
	_played += dt
	_breather = maxf(0.0, _breather - dt)
	if _cue == "battle" and _battle_on:
		_follow_fighting()
	if _piece != "" and _loading == "":
		_left -= dt
		if _left <= 0.0:
			_piece_over()
	elif _rest > 0.0:
		_rest -= dt
		if _rest <= 0.0:
			_play(_mood, TAIL)
	_clock += dt
	if OS.has_environment("FL_DEBUG_MUSIC") and int(_clock / 5.0) != int((_clock - dt) / 5.0):
		print("MUSIC t=%.0f cue=%s heat=%.2f mood=%s piece=%s left=%.0f rest=%.0f breather=%.0f" % [_clock, _cue, _heat, _mood, _piece, _left, _rest, _breather])


## Moves the score between quiet and combat as the fighting flares up and dies.
func _follow_fighting() -> void:
	if _mood == "combat":
		if _heat < COOL and _played > COMBAT_MIN:
			_play("calm", 5.0)
	elif _heat > HOT and _breather <= 0.0:
		_play("combat", 2.0)


## The current piece has reached its tail: fade it and decide what follows.
func _piece_over() -> void:
	match _mood:
		"menu":
			_hush(TAIL)
			_rest = TAIL + MENU_REST
		"calm":
			_hush(TAIL)
			_rest = TAIL + _rng.randf_range(CALM_REST.x, CALM_REST.y)
		"combat":
			_breather = BREATHER
			_play("calm", TAIL)
		_:
			_hush(TAIL)
			_cue = ""


func _hush(fade_out: float) -> void:
	_decks[_live].release(fade_out)
	_piece = ""
	_loading = ""


## Fades out what's playing and brings in a piece of this mood, not the one
## heard last if there's another.
func _play(mood: String, fade_out: float) -> void:
	var names: Array = (PIECES[mood] as Dictionary).keys()
	if names.size() > 1:
		names.erase(_last_of.get(mood, ""))
	_hush(fade_out)
	_mood = mood
	_piece = names[_rng.randi() % names.size()]
	_last_of[mood] = _piece
	_played = 0.0
	_rest = 0.0
	# read on a worker, so a battle doesn't stop for it
	_loading = _piece
	if _shipped(_piece):
		ResourceLoader.load_threaded_request(_path(_piece))
	elif not _fetched.has(_piece) and not _fetching.has(_piece):
		_fetch(_piece)


func _start_loaded() -> void:
	if _loading == "" or _fetching.has(_loading):
		return
	var stream: AudioStream = _fetched.get(_loading)
	if _shipped(_loading):
		if ResourceLoader.load_threaded_get_status(_path(_loading)) == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			return
		stream = ResourceLoader.load_threaded_get(_path(_loading))
	_loading = ""
	if stream == null:
		_piece = ""
		# (too late for an ending, but the menu's and a battle's can try again)
		if _cue == "menu" or _cue == "battle":
			_rest = FETCH_AGAIN
		return
	_live = 1 - _live
	_left = stream.get_length() - TAIL
	var db: float = PIECES[_mood][_piece]
	_decks[_live].start(stream, db, float(FADE_IN.get(_mood, 0.0)))


## Whether this build carries the recording itself.
func _shipped(piece: String) -> bool:
	return _site == "" or ResourceLoader.exists(_path(piece))


## Downloads a recording from beside the browser build.
func _fetch(piece: String) -> void:
	_fetching[piece] = true
	var request := HTTPRequest.new()
	# A browser unpacks the reply itself. Asked to, the game would try again.
	request.accept_gzip = false
	add_child(request)
	request.request_completed.connect(func(result: int, code: int, _headers: PackedStringArray, body: PackedByteArray) -> void:
		if result == HTTPRequest.RESULT_SUCCESS and code == 200:
			_fetched[piece] = AudioStreamMP3.load_from_buffer(body)
		_fetching.erase(piece)
		request.queue_free())
	if request.request(_site + piece + ".mp3") != OK:
		_fetching.erase(piece)
		request.queue_free()


func _path(piece: String) -> String:
	return DIR + piece + ".mp3"
