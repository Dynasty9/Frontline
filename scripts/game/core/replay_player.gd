extends CanvasLayer
## One observer for local archives and the delayed public broadcast.
var main: Node
var source := ""
var manifest := {}
var chunk := {}
var map := {}
var frame := 0
var sequence := -1
var position := 0.0
var speed := 1.0
var busy := false
var refreshing := false
var follow_live := true
var poll_at := 0
var label: Label
var slider: HSlider
var playing: Button
var seeking := false
var failed := false
var record_kinds := {}
var record_lengths := {}
var prop_types := {}
var downloaded := {}
var download_progress: ProgressBar
var playback_buttons: Array[BaseButton] = []
var panel: PanelContainer
var loading_backdrop: TopoBackdrop
## A battle being simulated again from its orders while it's watched
## (main.watch_orders): it plays from the start, and can be seeked as far as
## it's been simulated, which the timeline shows.
var resim := false
var total := 0.0  # (a replay played from its orders) how long the battle went on, from its orders' end
var simulated: ProgressBar
## (resim) how the replay compares with the battle as played, from the
## fingerprints in its orders (OrderFeed writes verify.json beside the recording)
var verify: Dictionary = {}

const SPEEDS := [0.25, 0.5, 1.0, 2.0, 4.0, 8.0, 16.0]

## The recordings this version plays. (A new protocol joins them once its
## recordings are known to.)
const RECORDED_PROTOCOLS: Array[int] = [13, 14, 15, 16, 17, 18, 19, 20, 21]

func _supports_replay_protocol(protocol: Variant) -> bool:
	# v2.0.0 recordings (13) predate the six-byte vehicle aim. 14 to 18
	# record the same entities (15 only added the flare effect and the rules of
	# night; 16 new kinds of unit, vehicle and support, and the decoy effect;
	# 17 a burst shown late, when its grenade gets there; 18 players at
	# vehicles' controls and a commander in a player's own hands: properties
	# and messages of their own, entities recorded the same way; 19 village
	# dogs and cats, a kind of entity of their own; 20 snapshots that send
	# only what changed, which a recording doesn't use; 21 the sea mode, whose
	# orders and mobile armor are separate from the land entity stream), so an
	# older recording plays as it was. This is a replay-only adapter, not
	# permission for old clients to join a current multiplayer game.
	return (protocol is int or protocol is float) and int(protocol) == protocol and int(protocol) in RECORDED_PROTOCOLS

func _ready() -> void:
	layer = 30
	loading_backdrop = TopoBackdrop.new()
	add_child(loading_backdrop)
	panel = PanelContainer.new()
	panel.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	panel.offset_left = 14
	panel.offset_right = -14
	panel.offset_top = -14
	panel.offset_bottom = -14
	panel.grow_vertical = Control.GROW_DIRECTION_BEGIN
	panel.add_theme_stylebox_override("panel", UiKit.frame(Color(-1, 0, 0), 6.0, 0.9, 8.0))
	panel.theme = UiKit.theme()
	add_child(panel)
	var box := VBoxContainer.new()
	panel.add_child(box)
	label = UiKit.mono_label("", 13, UiKit.ACCENT)
	label.text = "Loading recording…"
	box.add_child(label)
	download_progress = ProgressBar.new()
	download_progress.visible = false
	box.add_child(download_progress)
	slider = HSlider.new()
	slider.min_value = 0
	slider.step = 0.1
	slider.custom_minimum_size.y = 24
	slider.tooltip_text = "Battle timeline"
	box.add_child(slider)
	# (behind the timeline: how far the battle has been simulated, in a replay played from its orders)
	simulated = ProgressBar.new()
	simulated.show_percentage = false
	simulated.custom_minimum_size.y = 3
	simulated.visible = false
	box.add_child(simulated)
	slider.drag_started.connect(func() -> void: seeking = true)
	slider.drag_ended.connect(func(changed: bool) -> void:
		seeking = false
		if changed: seek(slider.value))
	slider.value_changed.connect(func(value: float) -> void:
		if not seeking and not busy: seek(value))
	var row := HFlowContainer.new()
	box.add_child(row)
	playing = Button.new()
	playing.text = "PAUSE"
	playing.pressed.connect(func() -> void:
		speed = 1.0 if speed == 0 else 0.0
		if speed == 0:
			follow_live = false
		playing.text = "PLAY" if speed == 0 else "PAUSE")
	row.add_child(playing)
	var rate := OptionButton.new()
	for value: float in SPEEDS:
		rate.add_item("%s×" % value)
	rate.select(2)
	rate.item_selected.connect(func(i: int) -> void:
		speed = SPEEDS[i]
		follow_live = false
		playing.text = "PAUSE")
	row.add_child(rate)
	var live := Button.new()
	live.text = "LATEST"
	live.pressed.connect(func() -> void: seek(maxf(0.0, float(manifest.get("duration", 0)) - 1.0)))
	live.pressed.connect(func() -> void: follow_live = true)
	row.add_child(live)
	var follow := Button.new()
	follow.text = "DIRECTOR"
	follow.pressed.connect(func() -> void:
		if is_instance_valid(main.world) and main.world.director:
			main.world.cam.user_moved = false
			main.world.director.active = true
			main.world.director._pick_shot())
	row.add_child(follow)
	var viewpoint := Button.new()
	viewpoint.text = "VIEW: BOTH"
	viewpoint.pressed.connect(func() -> void:
		if is_instance_valid(main.world) and main.world.director:
			main.world.director.cycle_view()
			viewpoint.text = "VIEW: " + (["COALITION", "REBELS"][main.world.view_team] if main.world.view_team >= 0 else "BOTH"))
	row.add_child(viewpoint)
	var exit_button := Button.new()
	exit_button.text = "CLOSE REPLAY"
	exit_button.pressed.connect(func() -> void:
		main.return_to_menu("")
		queue_free())
	row.add_child(exit_button)
	for button in row.get_children():
		if button is BaseButton:
			button.custom_minimum_size.y = 30
			button.add_theme_font_size_override("font_size", 12)
			if button != exit_button:
				playback_buttons.append(button)
	_refresh()

func fetch_json(path: String) -> Dictionary:
	if downloaded.has(path):
		return downloaded[path]
	if not source.begins_with("http://") and not source.begins_with("https://"):
		var file := source.path_join("index.json" if path.is_empty() else path.trim_prefix("/chunks/") + ".json")
		if not FileAccess.file_exists(file) or FileAccess.get_file_as_bytes(file).size() > 12 * 1024 * 1024:
			return {}
		var value2: Variant = JSON.parse_string(FileAccess.get_file_as_string(file))
		return value2 if value2 is Dictionary else {}
	var request := HTTPRequest.new()
	request.timeout = 20
	request.body_size_limit = 12 * 1024 * 1024
	add_child(request)
	if request.request(source + path) != OK:
		request.queue_free()
		return {}
	var result: Array = await request.request_completed
	request.queue_free()
	if result[0] != HTTPRequest.RESULT_SUCCESS or result[1] != 200:
		return {}
	var value: Variant = JSON.parse_string((result[3] as PackedByteArray).get_string_from_utf8())
	return value if value is Dictionary else {}

func decode(body: Dictionary) -> Dictionary:
	var size := int(body.get("size", 0))
	if size < 1 or size > 64 * 1024 * 1024 or not body.get("data") is String:
		return {}
	var compressed := Marshalls.base64_to_raw(body.data)
	var raw := compressed.decompress(size, FileAccess.COMPRESSION_ZSTD)
	if raw.size() != size:
		return {}
	# Objects are never deserialized: recordings contain only data, not scripts.
	var value: Variant = bytes_to_var(raw)
	if not value is Dictionary or value.get("format") != 1 or not _supports_replay_protocol(value.get("protocol")):
		return {}
	if not manifest.is_empty() and value.protocol != manifest.get("protocol"):
		return {}
	if not value.get("checkpoint") is Dictionary or not value.get("frames") is Array or value.frames.size() > 200:
		return {}
	record_kinds.clear()
	record_lengths.clear()
	var protocol := int(value.protocol)
	if not _valid_state(value.checkpoint, true, protocol):
		return {}
	if protocol == 13:
		_upgrade_legacy_snapshots(value.checkpoint)
	var previous: float = value.checkpoint.time
	for state: Variant in value.frames:
		if not state is Dictionary or not _valid_state(state, false, protocol) or state.time < previous:
			return {}
		if protocol == 13:
			_upgrade_legacy_snapshots(state)
		previous = state.time
	return value

func _upgrade_legacy_snapshots(state: Dictionary) -> void:
	# Only called after validating the original protocol-13 record lengths.
	# Preserve every old field and give vehicles the current no-target sentinel.
	var snapshots := []
	for packet: PackedByteArray in state.snapshots:
		var upgraded := packet.slice(0, 4)
		var ofs := 4
		while ofs < packet.size():
			var id := packet.decode_u32(ofs)
			var length: int = packet[ofs + 4]
			var vehicle: bool = record_kinds[id] == "vehicle"
			upgraded.append_array(packet.slice(ofs, ofs + 4))
			upgraded.append(34 if vehicle else length)
			upgraded.append_array(packet.slice(ofs + 5, ofs + 5 + length))
			if vehicle:
				upgraded.append_array(PackedByteArray([0, 128, 0, 0, 0, 0])) # i16 -32768, 0, 0, little-endian
			ofs += 5 + length
		snapshots.append(upgraded)
	state.snapshots = snapshots

func _valid_state(state: Dictionary, full: bool, protocol: int = Net.NET_VERSION) -> bool:
	if not (state.get("time") is float or state.get("time") is int) or not is_finite(float(state.time)):
		return false
	if not state.get("snapshots") is Array or not state.get("team") is Array or state.team.size() != 2 or not state.get("mission") is Dictionary:
		return false
	if not state.team[0] is Dictionary or not state.team[1] is Dictionary or not state.get("report") is Dictionary or not state.get("winner") is int:
		return false
	if full and not _valid_roads(state.get("roads")):
		return false
	# (the weather: recordings from before it could change mid-battle have none)
	if state.has("mood") and not (state.mood is String and Atmosphere.MOODS.has(state.mood)):
		return false
	if not _valid_records(state.get("entities" if full else "spawn"), protocol):
		return false
	for packet: Variant in state.snapshots:
		if not _valid_packet(packet):
			return false
	return full or _valid_changes(state)


## The entity records (a full state's entities, or a step's spawns): each
## [id, kind, props], noted in record_kinds/record_lengths for the packets.
func _valid_records(records: Variant, protocol: int) -> bool:
	if not records is Array or records.size() > 100000:
		return false
	for rec: Variant in records:
		if not rec is Array or rec.size() != 3 or not rec[0] is int or not rec[1] in World.ENT_KINDS or not rec[2] is Dictionary:
			return false
		if rec[0] <= 0 or not _valid_props(rec[1], rec[2], true):
			return false
		record_kinds[rec[0]] = rec[1]
		record_lengths[rec[0]] = {"soldier": 31, "vehicle": 28 if protocol == 13 else 34, "structure": 15 if rec[2].get("skind") == "town" else 14, "projectile": 14, "drone": 16, "pet": 16}[rec[1]]
	return true


## One snapshot packet: its time, then for each entity its id, its length
## (the one its kind has) and, for all but structures, a position on the map.
func _valid_packet(packet: Variant) -> bool:
	if not packet is PackedByteArray or packet.size() < 4 or packet.size() > 2048:
		return false
	var buffer := StreamPeerBuffer.new()
	buffer.data_array = packet
	if not is_finite(buffer.get_float()):
		return false
	while buffer.get_position() < packet.size():
		if buffer.get_available_bytes() < 5:
			return false
		var id := buffer.get_u32()
		var length := buffer.get_u8()
		var kind: String = record_kinds.get(id, "")
		var expected: int = record_lengths.get(id, 0)
		if expected == 0 or length != expected or length > buffer.get_available_bytes():
			if OS.has_environment("FL_DEBUG_REPLAY"):
				print("REPLAY packet kind=%s id=%d length=%d expected=%d available=%d" % [kind, id, length, expected, buffer.get_available_bytes()])
			return false
		var end := buffer.get_position() + length
		if kind != "structure":
			var pos := Entity.get_v3(buffer)
			if not _sane(pos):
				return false
		buffer.seek(end)
	return true


## A step's changes beyond its spawns: who's gone, props changed, effects.
func _valid_changes(state: Dictionary) -> bool:
	if not state.get("despawn") is Array or not state.get("props") is Dictionary or not state.get("fx") is Array:
		return false
	for id: Variant in state.despawn:
		if not id is int:
			return false
	for id: Variant in state.props:
		if not id is int or not state.props[id] is Dictionary:
			return false
		if record_kinds.has(id) and not _valid_props(record_kinds[id], state.props[id], false):
			return false
	for event: Variant in state.fx:
		if not _valid_fx(event):
			return false
	return true

func _refresh() -> void:
	refreshing = true
	var next := await fetch_json("")
	refreshing = false
	poll_at = Time.get_ticks_msec() + 500
	if next.is_empty():
		label.text = "Simulating the battle from its orders…" if resim else "Recording unavailable. Retrying…"
		return
	if next.get("format") != 1 or not _supports_replay_protocol(next.get("protocol")) or not next.get("chunks") is Array:
		failed = true
		label.text = "This recording needs a different version of Frontline."
		return
	manifest = next
	if resim:
		var checks: Variant = JSON.parse_string(FileAccess.get_file_as_string(source.path_join("verify.json")))
		if checks is Dictionary:
			verify = checks
		follow_live = false
		simulated.visible = manifest.get("status") == "live"
	if follow_live and sequence >= 0 and manifest.get("status") == "live":
		position = maxf(position, float(manifest.duration) - 1.0)
	slider.max_value = maxf(0.1, maxf(total, float(manifest.get("duration", 0))))
	if sequence < 0 and not manifest.chunks.is_empty():
		if manifest.get("status") != "live" and not await _download_recording():
			return
		await seek(maxf(0.0, float(manifest.duration) - 1.0) if manifest.get("status") == "live" and not resim else 0.0)


func _download_recording() -> bool:
	busy = true
	slider.editable = false
	slider.hide()
	download_progress.show()
	for button in playback_buttons:
		button.disabled = true
	var parts: int = manifest.chunks.size()
	var bytes := 0
	for i in parts:
		label.text = "Loading replay · %d / %d parts" % [i, parts]
		var path := "/chunks/%d" % i
		var body := await fetch_json(path)
		bytes += JSON.stringify(body).length()
		if bytes > BattleRecording.MAX_BYTES or body.get("sequence") != i or decode(body).is_empty():
			downloaded.clear()
			failed = true
			busy = false
			label.text = "Could not load the complete replay. Close it and try again."
			download_progress.hide()
			return false
		# Keep compressed data; only the current part is expanded during playback.
		downloaded[path] = body
		download_progress.value = 100.0 * (i + 1) / parts
		await get_tree().process_frame
	busy = false
	slider.editable = true
	slider.show()
	download_progress.hide()
	for button in playback_buttons:
		button.disabled = false
	return true

func seek(target: float) -> void:
	if busy or failed or manifest.get("chunks", []).is_empty():
		return
	if sequence >= 0:
		follow_live = false
	busy = true
	label.text = "Loading battlefield…"
	target = clampf(target, 0, float(manifest.duration))
	var wanted := 0
	for entry: Variant in manifest.chunks:
		if float(entry.start) <= target:
			wanted = int(entry.sequence)
	var next := decode(await fetch_json("/chunks/%d" % wanted))
	if map.is_empty():
		var first := next if wanted == 0 else decode(await fetch_json("/chunks/0"))
		map = first.get("map", {})
	if next.is_empty() or not _valid_map(map):
		busy = false
		failed = true
		label.text = "This recording is damaged or incompatible."
		return
	chunk = next
	sequence = wanted
	# A fresh observer resets transient effects, fog, and entities when rewinding.
	await main._on_game_start({"replay": true, "map_size": int(map.get("map_size", 1024)), "players": {1: {"team": -1, "name": "Observer"}}})
	var world: World = main.world
	world._rpc_join_map(World._pack(map))
	world._rpc_spawn(chunk.checkpoint.entities)
	world._rpc_join_end()
	while is_instance_valid(world) and not world.loaded:
		await get_tree().process_frame
	if not is_instance_valid(world):
		busy = false
		return
	_apply(chunk.checkpoint, true, false)
	frame = 0
	position = target
	while frame < chunk.frames.size() and float(chunk.frames[frame].time) <= target:
		_apply(chunk.frames[frame], false, false)
		frame += 1
	world.time = position
	loading_backdrop.hide()
	for e: Variant in world.entities.values():
		if e.net_init:
			e.position = e.net_pos
			e.rotation.y = e.net_yaw
	if world.cam and not world.soldiers.is_empty():
		world.cam.focus(world.soldiers[0].position)
		world.cam.user_moved = false
		world.director.active = true
		world.director._pick_shot()
	busy = false
	_update_label()

func _apply(state: Dictionary, full: bool, effects: bool) -> void:
	var world: World = main.world
	world.time = float(state.time)
	if not full:
		world._rpc_spawn(state.spawn)
		world._rpc_props(state.props)
		world._rpc_despawn(state.despawn)
	for packet: Variant in state.snapshots:
		world.take_whole_snapshot(packet)
	world.team_info = state.team
	world.mission_info = state.mission
	world.winner = int(state.get("winner", -1))
	world.report = state.get("report", world.report)
	if state.has("mood") and String(state.mood) != world.mood:
		world.take_mood(String(state.mood))
	if full:
		world.report = state.get("report", {})
		world._rpc_roads(state.get("roads", map.roads))
	elif effects:
		world._rpc_fx(state.fx)

func _layout_controls() -> void:
	if not is_instance_valid(main.world) or not main.world.hud:
		return
	var hud: Hud = main.world.hud
	panel.offset_left = hud.minimap_right() + 14.0
	# The director caption sits above the transport, beside the desktop minimap.
	hud.world.settings["replay_controls_height"] = panel.size.y + 28.0

func _process(dt: float) -> void:
	_layout_controls()
	Engine.time_scale = 0.0 if busy or failed else speed
	if failed or busy:
		return
	if not refreshing and Time.get_ticks_msec() >= poll_at and (manifest.get("status", "live") != "complete" or resim and not verify.get("done", false)):
		_refresh()
	if sequence < 0 or not is_instance_valid(main.world):
		return
	position = minf(position + dt, float(manifest.duration))
	while frame < chunk.frames.size() and float(chunk.frames[frame].time) <= position:
		_apply(chunk.frames[frame], false, true)
		frame += 1
	main.world.time = position
	if frame == chunk.frames.size() and sequence + 1 < manifest.chunks.size():
		_next_chunk()
	if not seeking:
		slider.set_value_no_signal(position)
	if simulated.visible:
		simulated.value = 100.0 * float(manifest.duration) / maxf(1.0, total)
	_update_label()

func _next_chunk() -> void:
	busy = true
	var next := decode(await fetch_json("/chunks/%d" % (sequence + 1)))
	if next.is_empty():
		failed = true
		label.text = "Could not read the next part. Reopen the recording to retry."
	else:
		chunk = next
		sequence += 1
		frame = 0
	busy = false

func _update_label() -> void:
	if OS.has_environment("FL_DEBUG_REPLAY") and Engine.get_process_frames() % 30 == 0:
		print("REPLAY at=%.1f of=%.1f status=%s resim=%s busy=%s" % [position, float(manifest.get("duration", 0.0)), String(manifest.get("status", "")), resim, busy])
	var state := String(manifest.get("status", "complete"))
	label.text = "%s / %s · %s%s" % [UiKit.clock(position), UiKit.clock(float(manifest.duration)), state.to_upper(),
		(" · Simulating · %s played" % UiKit.clock(float(manifest.duration)) if state == "live" else " · Replayed from its orders") + _verdict() if resim
		else (" · Live · a few seconds behind" if state == "live" else " · Recorded by host")]


## Whether the replay still matches the battle as it was played.
func _verdict() -> String:
	var drift := float(verify.get("drift_at", -1.0))
	if drift >= 0.0:
		return " · Stopped matching the battle as played at " + UiKit.clock(drift)
	if int(verify.get("of", 0)) == 0:
		return ""
	return " · Matches the battle as played (%d checks)" % int(verify.get("checked", 0))


func _valid_props(kind: String, values: Dictionary, full: bool) -> bool:
	if prop_types.is_empty():
		for prototype: Variant in [Soldier.new(), Vehicle.new(), Structure.new(), Projectile.new(), Drone.new(), Pet.new()]:
			prop_types[prototype.ekind()] = prototype.get_props()
			prototype.free()
		# (a vehicle with a player at its controls; a player's commander, in his hands)
		prop_types.vehicle["pilot"] = 0
		prop_types.soldier["ctl"] = 0
		prop_types.soldier["kit"] = PackedInt32Array()
		prop_types.structure["zc"] = Vector3.ZERO
		prop_types.structure["zr"] = 0.0
		# Empty prototypes omit these properties; destroyed vehicles emit them.
		prop_types.structure.merge({"wreck_turret_yaw": 0.0, "bent_skirts": 0,
			"wreck_finish": {}, "turret_off": false})
		prop_types.structure["look"] = 0  # (a wing's roof: the roof whose looks it shares)
		prop_types.structure["entry"] = 0  # (a furnished floor: the wall its door is in)
		prop_types.structure["shop"] = false  # (a shop's walls: fitted out as a shop's)
		prop_types.structure["party"] = 0  # (a terraced house's roof: the ends it shares)
		prop_types.structure["ends"] = 0  # (a house's long wall: which ends are corners it closes)
		prop_types.structure["holes"] = PackedVector3Array()  # (a house wall's shell holes)
	var schema: Dictionary = prop_types.get(kind, {})
	for key: Variant in values:
		if key == "toss":
			var toss: Variant = values[key]
			if toss != null and (not toss is Array or toss.size() != 4 or not toss[0] is Vector3 or not toss[1] is float or not toss[2] is Vector3 or not toss[3] is Vector3):
				return false
			continue
		if not schema.has(key) or typeof(values[key]) != typeof(schema[key]):
			return false
		if values[key] is Vector3 and not _sane(values[key]):
			return false
		if values[key] is float and not is_finite(values[key]):
			return false
		if values[key] is String and values[key].length() > 1000:
			return false
	if values.has("wreck_finish"):
		var finish: Dictionary = values.wreck_finish
		if finish.size() != 3 or not finish.get("team") is int or not finish.team in [-1, 0, 1]:
			return false
		if not finish.get("seed") is int or not finish.get("since") is float or not is_finite(finish.since) or finish.since < 0.0:
			return false
	if values.has("holes"):
		var holes: PackedVector3Array = values.holes
		if holes.size() > Structure.MAX_HOLES:
			return false
		for h in holes:
			if not _sane(h, 100.0):
				return false
	if values.has("queue"):
		for item: Variant in values.queue:
			if not item is String or item.length() > 100:
				return false
	if full and not values.get("pos") is Vector3:
		return false
	if values.has("utype") and not Defs.UNITS.has(values.utype):
		return false
	if values.has("vkind") and not Defs.VEHICLES.has(values.vkind):
		return false
	if values.has("team") and not int(values.team) in [-1, 0, 1]:
		return false
	return true


func _valid_fx(event: Variant) -> bool:
	# Required fields for the existing effect protocol; trailing optional IDs
	# are numeric. Never feed arbitrary arrays into the renderer.
	const FIELDS := {
		0: [TYPE_VECTOR3, TYPE_VECTOR3, TYPE_INT, TYPE_STRING], 1: [TYPE_VECTOR3, TYPE_FLOAT],
		2: [TYPE_INT, TYPE_STRING], 3: [TYPE_VECTOR3, TYPE_VECTOR3],
		4: [TYPE_VECTOR3, TYPE_COLOR, TYPE_INT], 5: [TYPE_VECTOR3, TYPE_VECTOR3],
		6: [TYPE_VECTOR3, TYPE_VECTOR3], 7: [TYPE_STRING, TYPE_VECTOR3],
		8: [TYPE_VECTOR3, TYPE_VECTOR3], 9: [TYPE_VECTOR3], 10: [TYPE_VECTOR3, TYPE_FLOAT],
		11: [TYPE_VECTOR3, TYPE_INT, TYPE_INT], 12: [TYPE_VECTOR3], 13: [TYPE_VECTOR3, TYPE_FLOAT],
		14: [TYPE_STRING, TYPE_FLOAT], 15: [TYPE_INT, TYPE_VECTOR3, TYPE_INT],
		16: [TYPE_VECTOR3, TYPE_FLOAT, TYPE_FLOAT], 17: [TYPE_VECTOR3, TYPE_VECTOR3], 18: [TYPE_INT, TYPE_VECTOR3],
		19: [TYPE_INT, TYPE_VECTOR3, TYPE_FLOAT],
		20: [TYPE_INT, TYPE_VECTOR3, TYPE_FLOAT, TYPE_FLOAT, TYPE_FLOAT, TYPE_INT], 27: [TYPE_INT, TYPE_VECTOR3, TYPE_VECTOR3],
		28: [TYPE_VECTOR3, TYPE_VECTOR3, TYPE_FLOAT, TYPE_COLOR], 29: [TYPE_VECTOR3, TYPE_VECTOR3],
		30: [TYPE_VECTOR3, TYPE_FLOAT, TYPE_FLOAT], 31: [TYPE_VECTOR3], 32: [TYPE_INT, TYPE_INT, TYPE_INT],
		33: [TYPE_INT, TYPE_INT], 34: [TYPE_VECTOR3]}
	if not event is Array or event.is_empty() or not event[0] is int or not FIELDS.has(event[0]):
		return false
	var fields: Array = FIELDS[event[0]]
	if event.size() < fields.size() + 1 or event.size() > 8:
		return false
	for i in fields.size():
		var value: Variant = event[i + 1]
		if typeof(value) != fields[i] and not (fields[i] == TYPE_FLOAT and value is int):
			return false
		if value is Vector3 and not _sane(value):
			return false
	return true


## Photo mode holds the replay still and puts its controls away (on); let go
## (off), it plays on at the speed it had, following the live end if it was.
var _photo_hold := []  # [speed, following live] while held


func photo_hold(on: bool) -> void:
	if on == (not _photo_hold.is_empty()):
		return
	if on:
		_photo_hold = [speed, follow_live]
		speed = 0.0
		follow_live = false
		visible = false
		return
	speed = float(_photo_hold[0])
	follow_live = bool(_photo_hold[1])
	_photo_hold = []
	visible = true


func _exit_tree() -> void:
	Engine.time_scale = 1.0


func _valid_roads(roads: Variant) -> bool:
	if not roads is Array or roads.size() != 3:
		return false
	for group: Variant in roads:
		if not group is Array or group.size() > 10000:
			return false
		for line: Variant in group:
			if not _valid_points(line):
				return false
	return true


## A point from a replay file that can be trusted to draw: a real number in
## every axis, and no further than `reach` metres from the map's centre.
static func _sane(p: Vector3, reach := 100000.0) -> bool:
	return p.is_finite() and p.length() <= reach


func _valid_points(points: Variant) -> bool:
	if not points is PackedVector3Array or points.size() > 100000:
		return false
	for point: Variant in points:
		if not _sane(point):
			return false
	return true


func _valid_map(value: Dictionary) -> bool:
	var metres: int = int(value.get("map_size", 1024))
	if not Landform.valid(value.get("landform", PackedFloat32Array()), metres):
		return false
	if not metres in [1024, 2048, 3072]:
		return false
	if not value.get("kinds") is PackedByteArray or value.kinds.size() != metres * metres or not _valid_roads(value.get("roads")):
		return false
	if not value.get("town") is Rect2 or not value.get("decor") is Array or value.decor.size() > 100000 or not value.get("water") is Dictionary:
		return false
	for item: Variant in value.decor:
		if not item is Array or item.size() != 4 or not item[0] is String or not item[1] is Vector3 or not item[2] is float:
			return false
		if not _sane(item[1]) or not is_finite(item[2]):
			return false
		if item[0] in ["walk", "walk_corner", "curb", "junction", "drop", "awning", "fence", "garden", "soft", "drive", "path", "pave", "lot_pave", "bays", "street_wide", "tactile", "buildout"] and not item[3] is Vector3:
			return false
		if item[0] in ["zebra", "stall", "hay", "lane_edge", "stop_line"] and item[3] != null and not (item[3] is int or item[3] is float):
			return false
		if item[0] == "front_clods" and not item[3] is PackedVector3Array:
			return false
		if item[0] in ["front_roof", "front_stump", "front_fallen", "front_pole", "front_scrub", "oil_well", "oil_pipe", "oil_tank", "oil_tower", "oil_drums", "oil_tyres", "desert_scrub"] and not item[3] is float:
			return false
		if item[0] == "wire" and (not item[3] is Array or item[3].size() != 2 or not item[3][0] is Vector3 or not item[3][1] is float):
			return false
	var water: Dictionary = value.water
	if not water.get("coast") is Dictionary:
		return false
	if not water.coast.is_empty() and (not water.coast.get("x") is float or not water.coast.get("s") is float):
		return false
	for key: String in ["rivers", "ponds", "fords", "bridges"]:
		if not water.get(key) is Array or water[key].size() > 10000:
			return false
	for river: Variant in water.rivers:
		if not river is Dictionary or not _valid_points(river.get("pts")) or not river.get("w") is float:
			return false
	for pond: Variant in water.ponds:
		if not pond is Dictionary or not pond.get("c") is Vector3 or not pond.get("r") is float or not pond.get("s") is float:
			return false
	for ford: Variant in water.fords:
		if not ford is Vector3:
			return false
	for bridge: Variant in water.bridges:
		if not bridge is Array or bridge.size() != 4 or not bridge[0] is Vector3 or not bridge[1] is Vector3 or not bridge[2] is float or not bridge[3] is String:
			return false
	return true
