class_name Stun
extends RefCounted
## Asking public STUN servers how this machine's router shows a local UDP
## port to the internet (Online's hosting and joining use it to punch through
## home routers).

const SERVERS := [["stun.cloudflare.com", 3478], ["stun.l.google.com", 19302]]

## [[ip, port]] of the STUN servers, resolved once (Online keeps the hosting
## port's mapping alive by sending to them).
static var resolved: Array = []


## What probe() answers when it learns nothing.
static func failed() -> Dictionary:
	return {"ok": false, "ip": "", "port": 0, "nat": "unknown"}


## Which address and port this machine's router shows the internet for local
## UDP `port`, asked of two public STUN servers. The same answer from both
## means the router keeps one public port per socket and can be punched
## through ("cone"); different answers mean it picks a new port for every
## destination ("strict"). Borrows the port, so it must run before ENet binds
## it. {ok, ip, port, nat}
static func probe(tree: SceneTree, port: int) -> Dictionary:
	var out := failed()
	var servers: Array = await _servers(tree)
	if servers.is_empty():
		return out
	var udp := PacketPeerUDP.new()
	if udp.bind(port) != OK:
		return out
	var reqs := []
	var tx := {}  # transaction id (hex) -> server index
	for i in servers.size():
		var r := PackedByteArray([0x00, 0x01, 0x00, 0x00, 0x21, 0x12, 0xA4, 0x42])
		for k in 12:
			r.append(randi() % 256)
		reqs.append(r)
		tx[r.slice(8, 20).hex_encode()] = i
	var seen := {}  # server index -> [ip, port]
	var t0 := Time.get_ticks_msec()
	var resend := 0
	while Time.get_ticks_msec() - t0 < 1600 and seen.size() < servers.size():
		if Time.get_ticks_msec() >= resend:
			# it's UDP: ask again every few hundred ms until each one answers
			resend = Time.get_ticks_msec() + 350
			for i in servers.size():
				if not seen.has(i):
					udp.set_dest_address(String(servers[i][0]), int(servers[i][1]))
					udp.put_packet(reqs[i])
		while udp.get_available_packet_count() > 0:
			var m := parse(udp.get_packet())
			if not m.is_empty() and tx.has(m.tx):
				seen[tx[m.tx]] = [m.ip, m.port]
		await tree.process_frame
	udp.close()
	if seen.is_empty():
		return out
	var first: Array = seen.values()[0]
	out.ok = true
	out.ip = String(first[0])
	out.port = int(first[1])
	var ports := {}
	for v: Variant in seen.values():
		ports[v[1]] = true
	if ports.size() > 1:
		out.nat = "strict"
	elif out.ip in IP.get_local_addresses() and out.port == port:
		out.nat = "open"
	elif seen.size() > 1:
		out.nat = "cone"
	return out


## A STUN binding success: {tx, ip, port} from its (XOR-)MAPPED-ADDRESS, or {}.
static func parse(p: PackedByteArray) -> Dictionary:
	const COOKIE := [0x21, 0x12, 0xA4, 0x42]
	if p.size() < 20 or p[0] != 0x01 or p[1] != 0x01 or p[4] != 0x21 or p[5] != 0x12 or p[6] != 0xA4 or p[7] != 0x42:
		return {}
	var end := mini(p.size(), 20 + ((p[2] << 8) | p[3]))
	var tid := p.slice(8, 20).hex_encode()
	var plain := {}
	var i := 20
	while i + 4 <= end:
		var kind := (p[i] << 8) | p[i + 1]
		var n := (p[i + 2] << 8) | p[i + 3]
		var v := i + 4
		if v + n > end:
			break
		# IPv4 only: what ENet is given to punch towards
		if (kind == 0x0020 or kind == 0x0001) and n >= 8 and p[v + 1] == 0x01:
			var port := (p[v + 2] << 8) | p[v + 3]
			var ip := [p[v + 4], p[v + 5], p[v + 6], p[v + 7]]
			if kind == 0x0020:
				port ^= 0x2112
				for k in 4:
					ip[k] = int(ip[k]) ^ int(COOKIE[k])
			var d := {"tx": tid, "ip": "%d.%d.%d.%d" % ip, "port": port}
			if kind == 0x0020:
				return d
			plain = d
		i = v + ((n + 3) & ~3)
	return plain


## The STUN servers' addresses, resolved once.
static func _servers(tree: SceneTree) -> Array:
	if not resolved.is_empty():
		return resolved
	var ids := []
	for s: Variant in SERVERS:
		ids.append(IP.resolve_hostname_queue_item(String(s[0]), IP.TYPE_IPV4))
	var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < 3000:
		var waiting := false
		for id: Variant in ids:
			if IP.get_resolve_item_status(id) == IP.RESOLVER_STATUS_WAITING:
				waiting = true
		if not waiting:
			break
		await tree.process_frame
	var out := []
	for i in ids.size():
		if IP.get_resolve_item_status(ids[i]) == IP.RESOLVER_STATUS_DONE:
			var a := IP.get_resolve_item_address(ids[i])
			if a != "":
				out.append([a, int(SERVERS[i][1])])
		IP.erase_resolve_item(ids[i])
	resolved = out
	return out
