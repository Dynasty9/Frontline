class_name Replication
extends RefCounted
## (host) What each client is told of the battle: entities that came and went,
## changed properties and one-off effects, gathered over a tick and sent at its
## end (flush); snapshots of what changed fifteen times a second (each part of
## a record on its own, see SnapshotWriter); and, for a player, only what his side has seen: the rest is held back until it is
## spotted (reveal_pass). Spectators, players in god mode and players who turned
## the fog of war off see everything.
## The RPCs themselves stay on the world, whose node path every peer shares.

var world: World
var known := {}  # peer -> {eid: true}: what each client has been told exists
var pend_spawn: Array = []
var pend_despawn: Array = []
var pend_props: Dictionary = {}
var pend_fx: Array = []
var dirty_static := {}
## How many snapshots it takes to look over the buildings with something going
## on in them (held by a side, or simulated), and all the others: a change
## nobody marked (net_dirty) is noticed no later than that. Everything marked
## goes at once, and what was sent comes again by itself.
const BUSY_SWEEP := 45  # 3 s
const QUIET_SWEEP := 300  # 20 s
var _marked := {}  # the buildings in this snapshot because they were marked as changed
var _sim_cursor := 0
var _owned_cursor := 0
var _quiet_cursor := 0
var writer := SnapshotWriter.new()
## (--perf-snapshots) A battle with nobody watching writes the first side's
## snapshots all the same, to see what they cost; and how many, and how big.
var measuring := false
var measured_snapshots := 0
var measured_bytes := 0
var _views := {}  # peer -> the view its last snapshot was written for
var unrevealed := {}  # peer -> entities not yet known to that peer
## The team whose snapshot is being written (-1 = full view). Entities use it
## to hide private details such as an enemy FOB's supply.
var writing_view := -1
## Bytes sent this tick (the world's net_out_bps averages them).
var bytes_out := 0.0


func _init(w: World) -> void:
	world = w


func flush() -> void:
	if world.ready_peers.is_empty():
		pend_spawn.clear()
		pend_despawn.clear()
		pend_props.clear()
		pend_fx.clear()
		if not _views.is_empty():
			_watch_views()
		return
	if not pend_spawn.is_empty():
		for p: Variant in world.ready_peers:
			var view := view_of(p)
			var kn: Dictionary = known.get(p, {})
			var arr := []
			for it: Variant in pend_spawn:
				var e: Entity = world.entities.get(it[0])
				if e and not kn.has(e.eid):
					if can_know(e, view):
						arr.append(initial_spawn(e, view))
						kn[e.eid] = true
						writer.renew(e.eid)
					else:
						(unrevealed[p] as Dictionary)[e.eid] = e
			if not arr.is_empty():
				world.rpc_id(p, "_rpc_spawn", arr)
		pend_spawn.clear()
	if not pend_despawn.is_empty():
		for id: int in pend_despawn:
			writer.forget(id)
		for p: Variant in world.ready_peers:
			var kn: Dictionary = known.get(p, {})
			var ids := []
			for id: Variant in pend_despawn:
				if kn.has(id):
					ids.append(id)
					kn.erase(id)
			if not ids.is_empty():
				world.rpc_id(p, "_rpc_despawn", ids)
		pend_despawn.clear()
	if not pend_props.is_empty():
		for p: Variant in world.ready_peers:
			var view := view_of(p)
			var kn: Dictionary = known.get(p, {})
			var d := {}
			for id: Variant in pend_props:
				if not kn.has(id):
					continue
				var props: Dictionary = pend_props[id]
				var e: Entity = world.entities.get(id)
				if e and view >= 0 and e.team >= 0 and e.team != view and props.has("queue"):
					props = props.duplicate()
					props.erase("queue")
					if props.is_empty():
						continue
				d[id] = props
			if not d.is_empty():
				world.rpc_id(p, "_rpc_props", d)
		pend_props.clear()
	if not pend_fx.is_empty():
		# Unreliable events must fit a datagram even during a whole platoon's
		# opening volley. Reserve space for RPC and Variant array headers.
		var batch: Array = []
		var bytes := 64
		for event: Variant in pend_fx:
			var size := var_to_bytes(event).size()
			if bytes + size > 1200 and not batch.is_empty():
				to_ready("_rpc_fx", batch)
				batch = []
				bytes = 64
			batch.append(event)
			bytes += size
		if not batch.is_empty():
			to_ready("_rpc_fx", batch)
		pend_fx.clear()


func to_ready(method: StringName, arg: Variant) -> void:
	for p: Variant in world.ready_peers:
		world.rpc_id(p, method, arg)


## Spectators see everything; players only learn about enemy units and
## buildings their side has actually spotted.
func view_of(p: int) -> int:
	return -1 if sees_through_fog(p) else world.team_of_peer(p)


## Whether a player has a side but is sent both: in god mode, or with the fog
## of war off.
func sees_through_fog(p: int) -> bool:
	return world.god_peers.has(p) or world.fogless_peers.has(p)


static func can_know(e: Entity, view: int) -> bool:
	if view < 0 or e.team < 0 or e.team == view:
		return true
	if e is Projectile:
		return true
	if e is Structure:
		return ((e.seen_mask >> view) & 1) == 1
	return ((e.vis_mask >> view) & 1) == 1


func reveal_pass() -> void:
	for p: Variant in world.ready_peers:
		var view := view_of(p)
		# (an observer knew everything from the start; a player in god mode, or
		# with the fog of war off, still has what it hid to be sent)
		if view < 0 and not sees_through_fog(p):
			continue
		var arr := []
		for e: Entity in take_reveals(p, view):
			arr.append(initial_spawn(e, view))
			if arr.size() >= 80:
				world.rpc_id(p, "_rpc_spawn", arr)
				arr = []
		if not arr.is_empty():
			world.rpc_id(p, "_rpc_spawn", arr)


func take_reveals(peer: int, view: int) -> Array:
	var out := []
	var pending: Dictionary = unrevealed.get(peer, {})
	var kn: Dictionary = known.get(peer, {})
	for e: Entity in pending.values():
		if e.gone or kn.has(e.eid):
			pending.erase(e.eid)
		elif can_know(e, view):
			pending.erase(e.eid)
			kn[e.eid] = true
			writer.renew(e.eid)
			out.append(e)
	return out


func initial_spawn(e: Entity, view: int) -> Array:
	var state := StreamPeerBuffer.new()
	writing_view = view
	e.write_state(state)
	writing_view = -1
	var props := e.get_props()
	if view >= 0 and e.team >= 0 and e.team != view:
		props.erase("queue")
		props.erase("supply")
	return [e.eid, e.ekind(), props, state.data_array]


## What a snapshot looks at besides the men (their rows are read natively):
## everything else that moves, and the buildings marked as changed or due a
## look (_sweep).
func snapshot_entities() -> Array[Entity]:
	var list: Array[Entity] = []
	for kind: Variant in [world.vehicles, world.projectiles, world.drones, world.pets]:
		for e: Entity in kind:
			if not e.gone:
				list.append(e)
	var due := dirty_static.duplicate()
	_marked = dirty_static.duplicate()
	dirty_static.clear()
	_sim_cursor = _sweep(world.sim_structures, _sim_cursor, BUSY_SWEEP, due)
	_owned_cursor = _sweep(world.owned_structures, _owned_cursor, BUSY_SWEEP, due)
	_quiet_cursor = _sweep(world.structures, _quiet_cursor, QUIET_SWEEP, due)
	for e: Entity in due.values():
		if not e.gone:
			e.net_dirty = false
			list.append(e)
	return list


## Adds to `due` the buildings of `all` whose turn it is, a `every`th of them
## from `cursor` on. Returns where the next turn starts.
func _sweep(all: Array[Structure], cursor: int, every: int, due: Dictionary) -> int:
	var n := all.size()
	for i in ceili(float(n) / every):
		cursor = (cursor + 1) % n
		due[all[cursor].eid] = all[cursor]
	return cursor


## The kind a record goes out as (SnapshotWriter's layouts; -1: none).
static func wire_kind(e: Entity) -> int:
	return SnapshotWriter.TOWN if e is Structure and (e as Structure).skind == StructureKind.TOWN else int(WIRE_KINDS.get(e.ekind(), -1))


## The same, for one a player's copy is told of by name and properties.
static func wire_kind_of(ekind: String, props: Dictionary) -> int:
	return SnapshotWriter.TOWN if props.get("skind") == StructureKind.TOWN else int(WIRE_KINDS.get(ekind, -1))


const WIRE_KINDS := {
	"soldier": SnapshotWriter.SOLDIER, "vehicle": SnapshotWriter.VEHICLE, "structure": SnapshotWriter.STRUCTURE,
	"projectile": SnapshotWriter.PROJECTILE, "pet": SnapshotWriter.PET, "drone": SnapshotWriter.DRONE}


func send_snapshots() -> void:
	if world.ready_peers.is_empty():
		if measuring:
			measured_snapshots += 1
			for pk: PackedByteArray in changes(snapshot_entities(), 0):
				measured_bytes += pk.size()
		return
	_watch_views()
	var list := snapshot_entities()
	var by_view := {}
	for p: int in world.ready_peers:
		var v: int = _views[p]
		if not by_view.has(v):
			by_view[v] = changes(list, v)
		for pk: PackedByteArray in by_view[v]:
			world.rpc_id(p, "_rpc_snap", pk)
			bytes_out += pk.size()


## A player new to a view (joined, in or out of god mode, the fog of war on or off) hasn't had what
## the others there were sent: that view starts again with everything. One
## nobody looks through any more is dropped.
func _watch_views() -> void:
	var now := {}
	for p: int in world.ready_peers:
		now[p] = view_of(p)
		if _views.get(p) != now[p]:
			writer.forget_side(now[p])
	for v: int in _views.values():
		if not v in now.values():
			writer.forget_side(v)
	_views = now


## The next snapshot for one view: what changed of the men and of `list`.
func changes(list: Array[Entity], view: int) -> Array[PackedByteArray]:
	writing_view = view
	writer.begin(view, world.time)
	writer.men(world.soldier_rows())
	var b := StreamPeerBuffer.new()
	for e: Entity in list:
		var kind := wire_kind(e)
		var hidden := not can_know(e, view)
		if e is Structure:
			if hidden:
				continue  # (a building he hasn't seen isn't mentioned at all)
			if not _marked.has(e.eid):
				kind |= SnapshotWriter.SWEPT
		b.put_u32(e.eid)
		b.put_u8(kind | (SnapshotWriter.HIDDEN if hidden else 0))
		if not hidden:
			e.write_state(b)
	writer.others(b.data_array)
	writing_view = -1
	return writer.finish()


## Whole records of all of `list`, for a recorded battle (BattleRecording) and
## the battle's fingerprints: a recording is looked into anywhere, so it can't
## lean on what went before. World.take_whole_snapshot reads them.
func build_snapshot(list: Array, view: int) -> Array:
	writing_view = view
	var packets := []
	var b := StreamPeerBuffer.new()
	b.put_float(world.time)
	for e: Variant in list:
		var hidden: bool = view >= 0 and e.team >= 0 and e.team != view and not can_know(e, view)
		if hidden and e is Structure:
			continue
		b.put_u32(e.eid)
		if hidden:
			b.put_u8(0)  # zero-length record: this unit is no longer visible to you
		else:
			var lp := b.get_position()
			b.put_u8(0)
			e.write_state(b)
			var end := b.get_position()
			b.seek(lp)
			b.put_u8(end - lp - 1)
			b.seek(end)
		if b.get_position() > 1100:
			packets.append(b.data_array)
			b = StreamPeerBuffer.new()
			b.put_float(world.time)
	if b.get_position() > 4:
		packets.append(b.data_array)
	writing_view = -1
	return packets
