class_name Replication
extends RefCounted
## (host) What each client is told of the battle: entities that came and went,
## changed properties and one-off effects, gathered over a tick and sent at its
## end (flush); snapshots of what moves fifteen times a second; and, for a
## player, only what his side has seen: the rest is held back until it is
## spotted (reveal_pass). Spectators and players in god mode see everything.
## The RPCs themselves stay on the world, whose node path every peer shares.

var world: World
var known := {}  # peer -> {eid: true}: what each client has been told exists
var pend_spawn: Array = []
var pend_despawn: Array = []
var pend_props: Dictionary = {}
var pend_fx: Array = []
var dirty_static := {}
var _static_cursor := 0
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
					else:
						(unrevealed[p] as Dictionary)[e.eid] = e
			if not arr.is_empty():
				world.rpc_id(p, "_rpc_spawn", arr)
		pend_spawn.clear()
	if not pend_despawn.is_empty():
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
	return -1 if world.god_peers.has(p) else world.team_of_peer(p)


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
		# (an observer knew everything from the start; a player in god mode
		# still has what his fog of war hid to be sent)
		if view < 0 and not world.god_peers.has(p):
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


func snapshot_entities() -> Array:
	var list := []
	for e: Variant in world.soldiers + world.vehicles + world.projectiles + world.drones + world.pets:
		if e.gone:
			continue
		if e.is_static():
			if not e.net_dirty and world.time < e.resend_t:
				continue
			e.net_dirty = false
			e.resend_t = world.time + 2.5 + randf() * 1.5
		list.append(e)
	# Changed buildings go immediately; unchanged scenery is refreshed over
	# three seconds, rather than scanning the whole map fifteen times a second.
	var selected := dirty_static.duplicate()
	dirty_static.clear()
	for i in ceili(world.structures.size() / 45.0):
		if world.structures.is_empty():
			break
		_static_cursor %= world.structures.size()
		var e: Entity = world.structures[_static_cursor]
		_static_cursor += 1
		selected[e.eid] = e
	for e: Entity in selected.values():
		if not e.gone:
			e.net_dirty = false
			list.append(e)
	return list


func send_snapshots() -> void:
	if world.ready_peers.is_empty():
		return
	var list := snapshot_entities()
	var by_view := {}
	for p: Variant in world.ready_peers:
		var v := view_of(p)
		if not by_view.has(v):
			by_view[v] = build_snapshot(list, v)
		for pk: Variant in by_view[v]:
			world.rpc_id(p, "_rpc_snap", pk)
			bytes_out += pk.size()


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
