extends UnitTest
## What the host tells players of what moves (Replication, SnapshotWriter)
## and how their copy of the game puts it together again (SnapshotReader):
## only what changed goes out, and a lost packet never leaves a man wrong for
## long.

const PLACE_ERROR := 0.004  # (m) half a step of the wire's grid, each way, and a hair

var host: World
var client: World
var rng := RandomNumberGenerator.new()


func before_each() -> void:
	rng.seed = 11
	host = World.new()
	host.srv = true
	host.has_view = false
	client = World.new()
	client.has_view = false
	client.local_team = 0


func after_each() -> void:
	host.free()
	client.free()


func test_every_kind_reads_as_the_host_wrote_it() -> void:
	for kind: String in ["soldier", "vehicle", "structure", "town", "projectile", "pet", "drone"]:
		for i in 20:
			var e := _pair(kind)
			for step in 4:
				_shake(e)
				_send()
				_same(e, "%s, step %d" % [kind, step])


func test_a_man_written_from_his_row_is_what_his_script_writes() -> void:
	for i in 200:
		var s: Soldier = _pair("soldier")
		_shake(s)
		var b := StreamPeerBuffer.new()
		s.write_state(b)
		eq(SoldierBody.wire_state(s.body.slot()), b.data_array, "his record")


func test_nothing_is_sent_of_a_man_who_has_not_changed() -> void:
	var s: Soldier = _pair("soldier")
	for i in SnapshotWriter.REPEATS + 1:
		_send()
	var quiet := 0
	for i in SnapshotWriter.REFRESH - 1:
		quiet += int(_bytes(_send()) == 4)
	check(quiet >= SnapshotWriter.REFRESH - 2, "Only the clock goes out while nothing happens, but for his refresh (%d quiet)" % quiet)
	while _bytes(_send()) != 4:
		pass
	s.rotation.y += 0.5
	check(_bytes(_send()) <= 4 + 8, "Turning costs his number and his bearing")


func test_what_a_lost_packet_held_comes_again() -> void:
	var s: Soldier = _pair("soldier")
	for i in SnapshotWriter.REPEATS + 1:
		_send()
	s.life = Soldier.Life.DOWNED
	s.position += Vector3(3, 0, 1)
	_send(true)
	_send()
	_same(s, "a snapshot later")
	s.position += Vector3(3, 0, 1)
	for i in SnapshotWriter.REPEATS + 1:
		_send(true)
	for i in SnapshotWriter.REFRESH:
		_send()
	_same(s, "every copy lost, by his refresh")


func test_a_lossy_line_settles_to_the_hosts_battle() -> void:
	var all: Array[Entity] = []
	for kind: String in ["soldier", "soldier", "soldier", "vehicle", "structure", "town", "projectile", "pet", "drone"]:
		for i in 12:
			all.append(_pair(kind))
	for step in 150:
		for e in all:
			if rng.randf() < 0.3:
				_shake(e)
		_send(rng.randf() < 0.25)
	for i in SnapshotWriter.REFRESH_STILL + 1:
		_send()
	for e in all:
		_same(e, "after the line cleared")


func test_a_man_who_only_walks_and_turns() -> void:
	var s: Soldier = _pair("soldier")
	for i in 40:
		s.position += Vector3(rng.randf_range(-0.3, 0.3), rng.randf_range(-0.1, 0.1), rng.randf_range(-0.3, 0.3))
		s.rotation.y = rng.randf_range(-PI, PI)
		s.suppression = rng.randf_range(0, 100)
		_send()
		_same(s, "step %d" % i)


func test_a_man_lost_from_sight_and_found_again() -> void:
	var s: Soldier = _pair("soldier", 1)
	s.vis_mask = 3
	_send()
	s.vis_mask = 2
	s.position = Vector3(40, 0, 40)
	_send()
	var copy: Soldier = client.entity(s.eid)
	check(not copy.visible_to_team(0), "He goes from sight")
	check(copy.net_pos.distance_to(s.position) > 10.0, "Where he went is not given away")
	for i in SnapshotWriter.REPEATS + 1:
		_send()
	check(_bytes(_send()) <= 4 + 8, "A hidden man costs nothing but his refresh")
	s.vis_mask = 3
	_send()
	_same(s, "seen again")


func test_an_enemys_building_unseen_is_never_mentioned() -> void:
	var st: Structure = _pair("structure", 1)
	st.seen_mask = 2
	st.vis_mask = 2
	st.net_dirty = true
	for i in SnapshotWriter.REFRESH_STILL + 2:
		eq(_bytes(_send()), 4, "Only the clock")


func test_a_player_told_late_gets_everything_again() -> void:
	var s: Soldier = _pair("soldier")
	for i in 5:
		_send()
	# another player's copy, spawned from a record older than what was last sent
	var late := World.new()
	late.has_view = false
	client.free()
	client = late
	var stale := _record(s)
	s.posture = Soldier.Post.PRONE
	_send()
	_copy(s, stale)
	host.replication.writer.renew(s.eid)
	for i in SnapshotWriter.RENEW_IN + 1:
		_send()
	_same(s, "soon after he's told of him")


func test_broken_packets_do_no_harm() -> void:
	var s: Soldier = _pair("soldier")
	_shake(s)
	var good: PackedByteArray = _packets()[0]
	for n in good.size():
		client._rpc_snap(good.slice(0, n))
	for i in 300:
		var bad := good.duplicate()
		bad[4 + rng.randi() % (bad.size() - 4)] = rng.randi() % 256
		client._rpc_snap(bad)
	client._rpc_snap(good)
	_same(s, "the whole packet after them")


func test_a_recorded_battle_keeps_whole_records() -> void:
	var s: Soldier = _pair("soldier")
	_shake(s)
	for packet: PackedByteArray in host.replication.build_snapshot([s], -1):
		client.take_whole_snapshot(packet)
	var copy: Soldier = client.entity(s.eid)
	eq(copy.net_pos, s.position, "To the last digit")


# --- a host and a player's copy, with no line between them -------------------------------


func _make(kind: String) -> Entity:
	match kind:
		"soldier":
			return Soldier.new()
		"vehicle":
			return Vehicle.new()
		"projectile":
			return Projectile.new()
		"pet":
			return Pet.new()
		"drone":
			return Drone.new()
	var st := Structure.new()
	st.skind = StructureKind.TOWN if kind == "town" else StructureKind.SANDBAGS
	return st


## An entity on the host, and the player's copy of it as he's first told.
func _pair(kind: String, team := 0) -> Entity:
	var e := _make(kind)
	e.world = host
	e.srv = true
	e.eid = host.entities.size() * 3 + 1
	host.add_child(e)
	e.team = team
	e.vis_mask = 3
	e.seen_mask = 3
	if e is Soldier:
		var s: Soldier = e
		s.utype = "rifleman"
		s.wdef = {"name": "Rifle", "ammo": 210, "mag": 30, "range": 100.0}
		s.body.set_me(s)
		s._sync_body()
	host._register(e)
	if host.ready_peers.is_empty():
		host.ready_peers.append(2)
	_copy(e, _record(e))
	return e


func _record(e: Entity) -> PackedByteArray:
	return host.replication.initial_spawn(e, 0)[3]


func _copy(e: Entity, state: PackedByteArray) -> void:
	var kind := e.ekind()
	if kind == "structure" and (e as Structure).skind == StructureKind.TOWN:
		kind = "town"
	var c := _make(kind)
	c.world = client
	c.eid = e.eid
	client.entities[c.eid] = c
	client.add_child(c)
	var b := StreamPeerBuffer.new()
	b.data_array = state
	c.read_state(b)
	client.snap_reader.know(c.eid, Replication.wire_kind(c), state)


## Something, or everything, about it changes.
func _shake(e: Entity) -> void:
	var some := func() -> bool: return rng.randf() < 0.5
	if some.call():
		e.position = Vector3(rng.randf_range(-3000, 3000), rng.randf_range(-20, 900), rng.randf_range(-3000, 3000))
	if some.call():
		e.rotation.y = rng.randf_range(-PI, PI)
	if some.call():
		e.hp = rng.randf_range(0, 100)
	e.net_dirty = true
	if e is Soldier:
		var s: Soldier = e
		if some.call():
			s.life = rng.randi() % 3
			s.bleed = rng.randf_range(0, 60)
		if some.call():
			s.posture = rng.randi() % 5
			s.act = rng.randi() % 35
		if some.call():
			s.flags = rng.randi() % 256
			s.suppression = rng.randf_range(0, 100)
		if some.call():
			s.mag = rng.randi() % 31
			s.reserve = rng.randi() % 200
			s.gun_override = Soldier.PISTOL if rng.randf() < 0.2 else {}
		if some.call():
			s.doing = rng.randi() % 50
			s.doing_ent = rng.randi() % 100000
			s.sid = rng.randi() % 60000
		if some.call():
			s.at_cover = some.call()
			s.cover_h = rng.randf_range(0, 2.6)
			s.blind = some.call()
			s.path = PackedVector3Array([Vector3.ONE]) if rng.randf() < 0.3 else PackedVector3Array()
	elif e is Vehicle:
		var v: Vehicle = e
		if some.call():
			v.flags = rng.randi() % 256
			v.sling_eid = rng.randi() % 100000
		if some.call():
			v.flight_pitch = rng.randf_range(-1, 1)
			v.flight_roll = rng.randf_range(-1, 1)
	elif e is Structure:
		var st: Structure = e
		if some.call():
			st.progress = rng.randf()
			st.supply = rng.randf_range(0, 900)
			st.cap_prog = rng.randf_range(0, 100)
		if some.call():
			st.manned = some.call()
			st.queue_frac = rng.randf()
	elif e is Projectile:
		var p: Projectile = e
		p.smoke_r = rng.randf_range(0, 12)
		p.flying = some.call()
	elif e is Pet:
		var p: Pet = e
		p.st = rng.randi() % 5
		p.spd = rng.randf_range(0, 6)
	elif e is Drone:
		(e as Drone).diving = some.call()


func _packets() -> Array:
	host.time += 1.0 / 15.0
	return host.replication.changes(host.replication.snapshot_entities(), 0)


func _send(lost := false) -> Array:
	var packets := _packets()
	if not lost:
		for p: PackedByteArray in packets:
			client._rpc_snap(p)
	return packets


func _bytes(packets: Array) -> int:
	var n := 0
	for p: PackedByteArray in packets:
		n += p.size()
	return n


func _bytes_at(b: StreamPeerBuffer, at: int) -> StreamPeerBuffer:
	b.seek(at)
	return b


## The player's copy shows what the host has.
func _same(e: Entity, when: String) -> void:
	var want := StreamPeerBuffer.new()
	host.replication.writing_view = 0
	e.write_state(want)
	host.replication.writing_view = -1
	var got := client.snap_reader.state(e.eid)
	var moves := not e is Structure
	eq(got.slice(12 if moves else 0), want.data_array.slice(12 if moves else 0), "%s: its record" % when)
	if moves:
		var c := client.entity(e.eid)
		near(c.net_pos, e.position, PLACE_ERROR, "%s: where it is" % when)
	if e is Soldier:
		var s: Soldier = client.entity(e.eid)
		eq([s.life, s.posture, s.act, s.doing_ent, s.sid], [e.life, e.posture, e.act, e.doing_ent, e.sid], "%s: the man himself" % when)
		eq([s.supp_net, s.net_yaw], [float(int(e.body.suppression)), Entity.get_ang(_bytes_at(want, 12))], "%s: his bearing and the fire he's under" % when)
