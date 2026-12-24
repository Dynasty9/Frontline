class_name FieldMarks
extends RefCounted
## Marking from behind a man's own eyes, or a vehicle's sight: the player
## puts his side's pings (`CoCommand.ping`) on what he's looking at, as he
## does from the map with Alt + click, and sees everyone's marks standing over
## the ground in front of him.
##
## What the mark says is what's under the middle of the glass: an enemy he can
## see is "enemy spotted" (on the man, following him while he's seen), one of
## ours "watch this", and anything else "look here", on the ground where the
## line of his eyes first meets it. A soldier calling a target does just that:
## points, and his section looks where he points.

const REACH := 2000.0  # how far along his line of sight a mark can go (m)
const NEAR_PX := 34.0  # how close to the middle of the glass a man or a vehicle must be to be the one marked (px on a 900 px tall glass)


## The mark the player would put down looking through `cam` now:
## {"kind", "pos", "eid"}, or empty when his eyes meet nothing (the sky).
## `own` (his own man, his own vehicle) is never the one marked.
static func aim(world: World, cam: Camera3D, own: Array = []) -> Dictionary:
	var vs := cam.get_viewport().get_visible_rect().size
	var mid := vs * 0.5
	var from := cam.global_position
	var dir := -cam.global_basis.z
	var to := from + dir * REACH
	var ground := Vector3.INF
	var hit: Dictionary = world.terrain.ray_ground(from, to) if world.terrain != null else {}
	if not hit.is_empty():
		ground = hit.position
	elif dir.y < -0.001:
		# (no ground map: a flat field at the ground under him)
		var t := (world.ground_y(from) - from.y) / dir.y
		if t > 0.0 and t < REACH:
			ground = from + dir * t
	var far := from.distance_to(ground) if ground != Vector3.INF else REACH
	var best: Entity = null
	var bd := NEAR_PX * vs.y / 900.0
	for arr: Array in [world.soldiers, world.vehicles]:
		for e: Entity in arr:
			if e.gone or not e.visible or e in own or not e.seen_by_local():
				continue
			if e is Soldier and ((e as Soldier).life == Soldier.Life.HIDDEN or (e as Soldier).life == Soldier.Life.DEAD):
				continue
			if e is Soldier and (e as Soldier).riding != null:
				continue  # (a man aboard: the vehicle is what's marked)
			var p: Vector3 = e.position + Vector3(0, 0.9 if e is Soldier else 1.2, 0)
			if cam.is_position_behind(p):
				continue
			# (one beyond the bank or the hill the line of sight runs into is hidden by it)
			var d := from.distance_to(p)
			if d > far + 3.0:
				continue
			var px := cam.unproject_position(p).distance_to(mid)
			# (a vehicle is a bigger thing to point at)
			if e is Vehicle:
				px *= 0.6
			if px < bd:
				bd = px
				best = e
	if best != null:
		return {"kind": world.coop.context_ping(best), "pos": Defs.flat(best.position), "eid": best.eid}
	if ground == Vector3.INF:
		return {}
	return {"kind": "look", "pos": Defs.flat(ground), "eid": 0}


## The player marks what he's looking at, for his side. Returns the mark put
## down (empty if nothing was).
static func mark(world: World, cam: Camera3D, own: Array = []) -> Dictionary:
	if world == null or world.coop == null or cam == null:
		return {}
	var m := aim(world, cam, own)
	if m.is_empty():
		if world.hud:
			world.hud.flash("Nothing there to mark")
		return {}
	world.coop.ping(String(m.kind), m.pos, int(m.eid))
	return m


## Everyone's marks on the glass `ci` (sized `size`), seen through the
## world's camera: a pin standing over each, its sign in the sender's colour, what it
## says and how far it is; one off the glass waits at its edge, pointing the
## way to turn. `k` scales it as the glass is scaled.
static func draw(ci: CanvasItem, size: Vector2, world: World, k := 1.0) -> void:
	var co := world.coop if world != null else null
	if co == null or co.pings.is_empty() or world.cam == null:
		return
	var cam := world.cam.cam
	var eye := cam.global_position
	var now := Time.get_ticks_msec()
	var mid := size * 0.5
	for pg: CoCommand.Ping in co.pings:
		var age := (now - pg.born) / 1000.0
		var fade := clampf((pg.life - age) / 1.5, 0.0, 1.0) * clampf(age * 8.0, 0.0, 1.0)
		if fade <= 0.01:
			continue
		var flat := co.ping_pos(pg)
		var e: Entity = world.entity(pg.eid) if pg.eid != 0 else null
		# (over a man's head or a vehicle's roof; over the ground where it's ground)
		var lift := 2.4 if e is Soldier else (4.0 if e is Vehicle else 1.6)
		var base := Vector3(flat.x, e.position.y if e != null and not e.gone else world.ground_y(flat), flat.z)
		var top := base + Vector3.UP * lift
		var col := co.color(pg.peer)
		var mark_v: Color = CoCommand.PING_COLORS.get(pg.kind, UiKit.TEXT)
		var dm := int(round(Defs.flat(base - eye).length() / 5.0) * 5.0)
		var r := 11.0 * k * (1.0 + maxf(0.0, 0.25 - age) * 2.0)
		var behind := cam.is_position_behind(top)
		var sp := cam.unproject_position(top)
		var room := Rect2(Vector2(48.0, 72.0) * k, size - Vector2(96.0, 72.0 + 190.0) * k)
		if not behind and room.has_point(sp):
			var foot := cam.unproject_position(base) if not cam.is_position_behind(base) else sp
			# the pin, down to the spot
			ci.draw_line(sp + Vector2(0, r), foot, Color(0, 0, 0, 0.5 * fade), 3.0)
			ci.draw_line(sp + Vector2(0, r), foot, UiKit.fa(col, 0.9 * fade), 1.5)
			ci.draw_circle(foot, 2.6, UiKit.fa(col, fade))
			_badge(ci, sp, pg.kind, col, mark_v, r, fade)
			# who, what and how far, on a dark tab beside the sign (off the line
			# of the pin, so it never sits on what's marked)
			var who := "YOU" if pg.peer == world.local_peer else co.pname(pg.peer).to_upper()
			var dist := "%dM" % dm
			var fs := int(10.0 * k + 0.5)
			var nw := UiKit.mono_w(who, fs)
			var tw := UiKit.mono_w(pg.text.to_upper(), fs)
			var dw := UiKit.mono_w(dist, fs)
			var h := 18.0 * k
			var tab := Rect2(sp + Vector2(r + 5.0 * k, -h * 0.5), Vector2(nw + tw + dw + 26.0 * k, h))
			ci.draw_rect(tab, UiKit.fa(UiKit.INK, 0.8 * fade))
			ci.draw_rect(Rect2(tab.position, Vector2(2.0, h)), UiKit.fa(col, fade))
			var y := tab.position.y + h * 0.5 + fs * 0.36
			UiKit.mono_at(ci, Vector2(tab.position.x + 8.0 * k, y), who, fs, UiKit.fa(col, fade), false)
			UiKit.mono_at(ci, Vector2(tab.position.x + 14.0 * k + nw, y), pg.text.to_upper(), fs, UiKit.fa(UiKit.TEXT, fade), false)
			UiKit.mono_at(ci, Vector2(tab.position.x + 20.0 * k + nw + tw, y), dist, fs, UiKit.fa(UiKit.DIM, fade), false)
		else:
			# off the glass: at its edge, the way to turn to see it
			var d := sp - mid
			if behind:
				d = -d
			if d.length() < 1.0:
				d = Vector2(0, 1)
			var dn := d.normalized()
			var t := minf((room.size.x * 0.5) / maxf(absf(dn.x), 0.0001), (room.size.y * 0.5) / maxf(absf(dn.y), 0.0001))
			var ec := room.get_center() + dn * t
			var pulse := 1.0 + 0.12 * sin(age * 9.0) if age < 3.0 else 1.0
			var tip := ec + dn * (r + 9.0 * k)
			var nv := Vector2(-dn.y, dn.x)
			ci.draw_colored_polygon(PackedVector2Array([tip + dn * 6.0 * k, tip + nv * 6.0 * k, tip - nv * 6.0 * k]), UiKit.fa(col, fade))
			_badge(ci, ec, pg.kind, col, mark_v, r * pulse, fade)
			var lbl := "%dM" % dm
			var fs2 := int(10.0 * k + 0.5)
			UiKit.mono_at(ci, ec + Vector2(-UiKit.mono_w(lbl, fs2) * 0.5, r + 14.0 * k), lbl, fs2, UiKit.fa(col, fade))


## A mark's sign: a dark disc ringed in the sender's colour, the sign in the
## colour of what it means (as the map's own pings are drawn).
static func _badge(ci: CanvasItem, c: Vector2, kind: String, ring: Color, mark_v: Color, r: float, a: float) -> void:
	ci.draw_circle(c, r + 2.0, Color(0, 0, 0, 0.45 * a))
	ci.draw_circle(c, r, Color(0.04, 0.05, 0.05, 0.92 * a))
	ci.draw_arc(c, r, 0.0, TAU, 28, UiKit.fa(ring, a), 2.2, true)
	if kind == "danger":
		var s := r * 0.55
		ci.draw_colored_polygon(PackedVector2Array([c + Vector2(0, -s * 1.05), c + Vector2(s * 1.05, s * 0.8), c + Vector2(-s * 1.05, s * 0.8)]), UiKit.fa(mark_v, a))
	else:
		MapSymbols.glyph(ci, String(CoCommand.PING_GLYPH.get(kind, "eye")), c, r * 0.62, mark_v, a, false)
