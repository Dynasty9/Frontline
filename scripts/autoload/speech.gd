extends Node
## The voices: what the men shout, squads answering on the radio, the traffic
## of a mission, and its briefing read out. Every line is still written on
## screen; this plays the recording of it, if there is one.
##
## Each voice's recordings are one file (assets/audio/voice/<voice>.ogg), the
## lines one after another, and voices.json says where each is in it. A line is
## found by its own words, so whatever says a line needs to know nothing about
## how it sounds, and one with no recording (a man's name in it, say) is just
## text. tools/voices/ makes the files (docs/DEVELOPMENT.md, "Voices").
##
## An army has VOICES_EACH soldiers' voices. A man keeps his own, a little
## higher or lower than the next man with it.

const FOLDER := "res://assets/audio/voice/"
const ARMIES := ["coalition", "rebels"]
const VOICES_EACH := 4
## Shouts heard at once at the most: more is a babble, over the guns too.
const AT_ONCE := 5
## Furthest from the camera a shout is heard (m).
const EARSHOT := 130.0
## The radio's own level (dB): the headset sound takes most of a voice's body away.
const RADIO_DB := 6.0
## While somebody's on the radio the shouts and the guns drop this far (dB), or an order's answer is lost in them.
const SHOUTS_UNDER_RADIO := -6.0
const GUNS_UNDER_RADIO := -5.0
const COMPASS := "(?i)\\b(north|south)[- ](east|west)\\b|\\b(north|south|east|west)\\b"

var enabled := false
var _index := {}  # voice -> {line -> [[start, seconds] or the kind of part that goes there, ...]}
var _speakers := {}  # who's talking on the radio -> voice
var _banks := {}  # voice -> its recordings
var _asked := {}  # voice -> true once its recordings are being loaded
var _shouts: Array[Line] = []
var _radio: Line
var _briefing: Line
var _briefed := ""  # the briefing being read, or read last to its end
var _under := 0.0  # how far the battle has made way for the radio (0-1)
var _guns := AudioEffectAmplify.new()  # what turns it down
var _debug := OS.has_environment("FL_DEBUG_VOICES")
var _last := 0  # when _process last ran (msec)
## While the movie writer records, a frame is a fixed time long however long it takes to draw.
var _recording := not Engine.get_write_movie_path().is_empty()
var _grid := RegEx.create_from_string("\\b([A-H])([1-8])\\b")
var _compass := RegEx.create_from_string(COMPASS)
var _number := RegEx.create_from_string("\\b\\d+\\b")


## One player and what it has left to say.
class Line:
	var place: AudioStreamPlayer3D  # a man on the battlefield...
	var flat: AudioStreamPlayer  # ...or a voice in the commander's ear
	var who := -1
	var pieces: Array = []  # [start, seconds], still to say
	var left := 0.0  # s of the piece being said still to go
	var on := false


	func say(bank: AudioStream, what: Array, pitch: float) -> void:
		if place:
			place.stream = bank
			place.pitch_scale = pitch
		else:
			flat.stream = bank
			flat.pitch_scale = pitch
		pieces = what.duplicate()
		on = true
		next()


	func next() -> void:
		if pieces.is_empty():
			hush()
			return
		var piece: Array = pieces.pop_front()
		var pitch := place.pitch_scale if place else flat.pitch_scale
		left = float(piece[1]) / pitch
		if place:
			place.play(float(piece[0]))
		else:
			flat.play(float(piece[0]))


	func hush() -> void:
		on = false
		pieces.clear()
		if place:
			place.stop()
		else:
			flat.stop()


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_process(false)
	_read_index()
	enabled = Sfx.enabled and not _index.is_empty()
	if not enabled:
		return
	for i in AT_ONCE:
		var man := Line.new()
		man.place = AudioStreamPlayer3D.new()
		man.place.unit_size = 16.0
		man.place.max_distance = EARSHOT * 1.2
		man.place.panning_strength = 0.8
		man.place.bus = &"Voices"
		add_child(man.place)
		_shouts.append(man)
	_setup_radio()
	_radio = _flat_line(&"Radio")
	_briefing = _flat_line(&"Voices")


func _flat_line(bus: StringName) -> Line:
	var line := Line.new()
	line.flat = AudioStreamPlayer.new()
	line.flat.bus = bus
	add_child(line.flat)
	return line


func _read_index() -> void:
	var path := FOLDER + "voices.json"
	if not FileAccess.file_exists(path):
		return
	var told: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(path))
	_index = told["voices"]
	_speakers = told["speakers"]


## A headset's narrow, slightly rough sound, on the way to the Voices bus.
func _setup_radio() -> void:
	if AudioServer.get_bus_index(&"Radio") >= 0:
		return
	var bus := AudioServer.bus_count
	AudioServer.add_bus(bus)
	AudioServer.set_bus_name(bus, "Radio")
	AudioServer.set_bus_send(bus, &"Voices")
	AudioServer.set_bus_volume_db(bus, RADIO_DB)
	AudioServer.add_bus_effect(AudioServer.get_bus_index(&"Effects"), _guns)
	var low := AudioEffectHighPassFilter.new()
	low.cutoff_hz = 420.0
	AudioServer.add_bus_effect(bus, low)
	var rough := AudioEffectDistortion.new()
	rough.mode = AudioEffectDistortion.MODE_OVERDRIVE
	rough.drive = 0.18
	AudioServer.add_bus_effect(bus, rough)
	var high := AudioEffectLowPassFilter.new()
	high.cutoff_hz = 3100.0
	AudioServer.add_bus_effect(bus, high)


func _process(dt: float) -> void:
	var now := Time.get_ticks_msec()
	# (real time, whatever speed the battle runs at)
	var passed := (now - _last) / 1000.0
	if _recording:
		passed = dt / Engine.time_scale if Engine.time_scale > 0.0 else 0.0
	_last = now
	var busy := false
	for line: Line in _shouts + [_radio, _briefing]:
		line.left -= passed
		if line.on and line.left <= 0.0:
			line.next()
		busy = busy or line.on
	_make_way(passed, _radio.on)
	set_process(busy or _under > 0.0)


## Turns the battle down while the radio speaks, quickly, and lets it come back more slowly.
func _make_way(passed: float, speaking: bool) -> void:
	_under = move_toward(_under, 1.0 if speaking else 0.0, passed * (8.0 if speaking else 2.5))
	_guns.volume_db = GUNS_UNDER_RADIO * _under
	for line in _shouts:
		line.place.volume_db = SHOUTS_UNDER_RADIO * _under


func _keep_time() -> void:
	if not is_processing():
		_last = Time.get_ticks_msec()
		set_process(true)


# --- who says it, and which recording ------------------------------------------------

## The recordings of an army's voices, loaded in the background (a battle asks
## as it starts, so the first shout doesn't wait for the disk).
func load_army(team: int) -> void:
	if enabled and team >= 0 and team < ARMIES.size():
		for i in VOICES_EACH:
			_ask("%s_%d" % [ARMIES[team], i + 1])


func _ask(voice: String) -> void:
	if not _asked.has(voice) and _index.has(voice):
		_asked[voice] = true
		ResourceLoader.load_threaded_request(FOLDER + voice + ".ogg")


## A voice's recordings; null while they're loading, unless `wait`.
func _bank(voice: String, wait := false) -> AudioStream:
	if _banks.has(voice):
		return _banks[voice]
	_ask(voice)
	var path := FOLDER + voice + ".ogg"
	if not wait and ResourceLoader.load_threaded_get_status(path) == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
		return null
	_banks[voice] = ResourceLoader.load_threaded_get(path)
	return _banks[voice]


## Which of the army's voices says a line for the man (or squad) numbered
## `who`: his own if it has the line, else the next that does. "" for none.
func voice_for(team: int, who: int, text: String) -> String:
	if team < 0 or team >= ARMIES.size():
		return ""
	for i in VOICES_EACH:
		var voice := "%s_%d" % [ARMIES[team], posmod(who + i, VOICES_EACH) + 1]
		if not pieces_of(voice, text).is_empty():
			return voice
	return ""


## Where a line is in the voice's recordings, as [start, seconds] pieces to
## play in turn (none if it isn't there). A grid square, a bearing or a number
## in it is put in from the voice's own recordings of those.
func pieces_of(voice: String, text: String) -> Array:
	var lines: Dictionary = _index.get(voice, {})
	if lines.has(text):
		return lines[text]
	var parts := {"@G": [], "@D": [], "@N": []}
	var plain := text
	for found in _grid.search_all(text):
		parts["@G"].append(["#G" + found.get_string(1), "#G" + found.get_string(2)])
	plain = _grid.sub(plain, "@G", true)
	for found in _compass.search_all(plain):
		parts["@D"].append(["#D" + found.get_string().to_lower().replace(" ", "-")])
	plain = _compass.sub(plain, "@D", true)
	for found in _number.search_all(plain):
		parts["@N"].append(["#N" + found.get_string()])
	plain = _number.sub(plain, "@N", true)
	if plain == text or not lines.has(plain):
		return []
	var out := []
	for piece: Variant in lines[plain]:
		if piece is Array:
			out.append(piece)
			continue
		var keys: Array = (parts[piece] as Array).pop_front()
		for key: String in keys:
			if not lines.has(key):
				return []
			out.append_array(lines[key])
	return out


# --- saying it ------------------------------------------------------------------------

## A man of `team` shouting something, heard from where he stands, `at`; `who` is
## his entity's number. (Told apart rather than as an Entity: naming a game
## class in an autoload compiles them all before the menu, see GameScripts.)
func shout(who: int, team: int, at: Vector3, text: String) -> void:
	if not enabled:
		return
	var camera := get_viewport().get_camera_3d()
	if camera == null or camera.global_position.distance_to(at) > EARSHOT:
		return
	var line := _free_shout(who)
	if line == null:
		return
	var voice := voice_for(team, who, text)
	var bank := _bank(voice) if voice != "" else null
	if _debug:
		print("VOICE %s: %s" % [voice if bank else "(none)", text])
	if bank == null:
		return
	line.who = who
	line.place.global_position = at + Vector3.UP * 1.6
	line.say(bank, pieces_of(voice, text), 1.0 + (posmod(who * 7, 11) - 5) * 0.012)
	_keep_time()


## The player he's already shouting through (he cuts himself short), or a
## free one; null when enough men are shouting as it is.
func _free_shout(who: int) -> Line:
	var free: Line = null
	for line in _shouts:
		if line.on and line.who == who:
			return line
		if not line.on:
			free = line
	return free


## Something said on the radio net by `from`, on `team`'s side: in the voice of
## whoever that is, or one of the army's for a squad. It takes the place of
## what was being said. Returns how long it takes to say (0 if it's only text).
func radio(from: String, text: String, team: int) -> float:
	if not enabled:
		return 0.0
	_radio.hush()
	var voice: String = _speakers.get(from, "")
	if voice == "" or pieces_of(voice, text).is_empty():
		voice = voice_for(team, absi(from.hash()), text) if voice == "" else ""
	if _debug:
		print("RADIO %s: %s" % [voice if voice != "" else "(none)", text])
	if voice == "":
		return 0.0
	hush_briefing()
	var pieces := pieces_of(voice, text)
	_radio.say(_bank(voice, true), pieces, 1.0)
	_keep_time()
	return seconds(pieces)


func hush_radio() -> void:
	if enabled:
		_radio.hush()


## A mission's briefing, read out. One already being read, or just heard, isn't
## started again unless `again` (the loading screen picks up where the menu is).
func brief(mission: String, again := false) -> void:
	if not enabled or (mission == _briefed and not again):
		return
	hush_briefing()
	for voice: String in _index:
		var pieces: Array = (_index[voice] as Dictionary).get("=" + mission, [])
		if not pieces.is_empty():
			_briefed = mission
			_briefing.say(_bank(voice, true), pieces, 1.0)
			_keep_time()
			return


func hush_briefing() -> void:
	if enabled and _briefing.on:
		_briefed = ""  # (not heard to the end)
		_briefing.hush()


static func seconds(pieces: Array) -> float:
	var total := 0.0
	for piece: Array in pieces:
		total += float(piece[1])
	return total
