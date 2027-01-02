class_name WreckModel
extends RefCounted
## A vehicle wreck's model as the fight left it (Structure, kind "wreck"): a
## helicopter's rotors broken up, the hulk burnt and stripped, a turret blown
## off and thrown clear, parts flung into the debris. Each builder takes the
## wreck it dresses; the wreck keeps the state its view needs afterwards (the
## turret's seat and resting pose, where its fire burns from).


## A helicopter doesn't come down in one piece. Her blades shatter as they
## strike the ground: stubs at the hub, others snapped part way and bent down,
## some flung clear (they lie in the grass with the rest: ruin). The tail rotor
## is usually gone. Upright after a heavy landing, her undercarriage has folded
## under her and she sits on her belly. Her fire takes hold in the engines,
## just under and behind the rotor head. Returns how many blades were flung.
static func break_up(wreck: Structure, wk: VehicleModels, rng: RandomNumberGenerator) -> int:
	wk.rotor.rotation = Vector3(rng.randf_range(-0.16, 0.16), rng.randf_range(0.0, TAU), rng.randf_range(-0.16, 0.16))
	var holders: Array[Node3D] = [wk.blades]
	for xr: Node3D in wk.rotors:
		xr.rotation.y = rng.randf_range(0.0, TAU)
		var b := xr.get_node_or_null("Blades") as Node3D
		if b:
			holders.append(b)
	# Rolled onto her side, the turning blades beat themselves to pieces on the
	# ground: only stubs are left. Upright, they droop and sag to the ground.
	var rolled := absf(wreck.tilt.y) > 0.6
	var lost := 0
	for holder in holders:
		if holder == null:
			continue
		for c in holder.get_children():
			var blade := c as Node3D
			if blade == null or blade is MeshInstance3D:
				continue
			var fate := rng.randf()
			if fate < (0.55 if rolled else 0.25):
				blade.scale = Vector3(1, 1, rng.randf_range(0.1, 0.25))  # a stub at the hub
			elif fate < (0.55 if rolled else 0.8):
				# snapped part way along and bent down where it struck
				blade.scale = Vector3(1, 1, rng.randf_range(0.4, 0.75))
				blade.rotate_object_local(Vector3.RIGHT, rng.randf_range(0.35, 0.8))  # (+ about X tips the span down)
				blade.rotate_object_local(Vector3.BACK, rng.randf_range(-0.35, 0.35))
			else:
				blade.visible = false  # flung clear
				lost += 1
	if wk.tail_rotor and rng.randf() < 0.7:
		wk.tail_rotor.visible = false
		lost += 1
	if not rolled:
		wk.root.position.y -= clampf(wreck.size.y * 0.22, 0.35, 0.9)
	var hub := Transform3D.IDENTITY
	var n: Node3D = wk.rotor
	while n != null and n != wk.root:
		hub = n.transform * hub
		n = n.get_parent() as Node3D
	wreck._burn_source = wk.root.transform * (hub.origin + Vector3(0, -0.7, 0.9))
	return lost


## A vehicle burnt out: built in its own paint, with the fire's burn laid
## over it, spreading from where the fire took hold over the half minute it
## burns (VehicleModels.scorch_finish): char, heat-greyed steel, rust down the
## sides, ash on top, blistered paint where the fire stopped. The tyres burn
## away and a wheeled hull sits down on its rims. The ground under it is
## scorched black, and pieces torn off it lie round it (more for a helicopter,
## with `blades` lengths of rotor blade among them).


## A vehicle burnt out: built in its own paint, with the fire's burn laid
## over it, spreading from where the fire took hold over the half minute it
## burns (VehicleModels.scorch_finish): char, heat-greyed steel, rust down the
## sides, ash on top, blistered paint where the fire stopped. The tyres burn
## away and a wheeled hull sits down on its rims. The ground under it is
## scorched black, and pieces torn off it lie round it (more for a helicopter,
## with `blades` lengths of rotor blade among them).
static func ruin(wreck: Structure, wk: VehicleModels, rng: RandomNumberGenerator, blades := 0) -> void:
	var mk := wreck.vk if wreck.vk != "" else ("tank" if wreck.variant % 2 == 0 else "old_tank")  # (as _build_model's)
	var tracked := Defs.VEHICLES.has(mk) and bool(Defs.VEHICLES[mk].get("tracked", false))
	if not tracked and not wreck._heli_wreck() and not wk.wheels.is_empty():
		var axle := 0.0
		for w: Node3D in wk.wheels:
			axle += in_root(wk, w).origin.y
		axle /= float(wk.wheels.size())
		# (the rim is about half the tyre: the hull drops by the rest, unevenly)
		wk.root.position.y -= clampf(axle * 0.42, 0.0, 0.6)
		wk.root.rotation.x += rng.randf_range(-0.035, 0.035)
		wk.root.rotation.z += rng.randf_range(-0.04, 0.04)
	if not wreck.wreck_finish.is_empty():
		if not wreck._burn_source.is_finite() and not wreck._wreck_engine_deck.is_finite():
			wreck._burn_source = wk.root.transform * Vector3(rng.randf_range(-0.08, 0.08) * wreck.size.x, wreck.size.y * 0.65, rng.randf_range(-0.12, 0.12) * wreck.size.z)
		# A vehicle that brews up burns out end to end: the burn reaches the
		# hull's farthest corner from where the fire started, whichever end that is.
		var from := wreck._burn_source if wreck._burn_source.is_finite() else wreck._wreck_engine_deck
		var ends_v: Array[Vector3] = []
		for cx: float in [-0.5, 0.5]:
			for cy: float in [0.0, 1.0]:
				for cz: float in [-0.5, 0.5]:
					ends_v.append(Vector3(cx * wreck.size.x, cy * wreck.size.y, cz * wreck.size.z))
		if wk.gun_tip:
			ends_v.append(wk.root.transform * in_root(wk, wk.gun_tip).origin)  # (and out along the gun: its paint burns off too)
		var far := 0.0
		for e in ends_v:
			far = maxf(far, ((e - from) * Vector3(1.0, 0.74, 1.0)).length())
		# ("spread": less than 1 for one whose fire went out before it had her all)
		wreck._wreck_reach = clampf(far * 1.12 / 2.56, 1.0, 4.5) * float(wreck.wreck_finish.get("spread", 1.0))
		wreck._wreck_soot = wk.scorch_finish()
	var debris := Node3D.new()
	debris.name = "Debris"
	wreck.model.add_child(debris)
	if wreck.world.fx and wreck.world.fx.vfx and wreck.world.fx.vfx.scorch_tex:
		# the ground it burnt on, black and ashen a few metres out all round
		# it (a scorch's black heart is about half its size): two laid one
		# over the other, the blacker the nearer the hull (in the browser, where
		# a patch of ground draws only 8 marks, one between the two, and only
		# where there's room: WebDecals)
		var grows: Array[float] = [1.8, 1.3]
		if WebDecals.compat:
			grows = [1.55]
		for grow: float in grows:
			var burnt_ground := Decal.new()
			burnt_ground.texture_albedo = wreck.world.fx.vfx.scorch_tex
			burnt_ground.cull_mask = Res.GROUND_DECAL_LAYER
			burnt_ground.size = Vector3(wreck.size.x * grow + 9.0 * (grow - 0.8), 4.0, wreck.size.z * grow + 9.0 * (grow - 0.8))
			burnt_ground.upper_fade = 0.3
			burnt_ground.lower_fade = 0.3
			burnt_ground.rotation.y = rng.randf_range(-0.25, 0.25) + (PI if rng.randf() < 0.5 else 0.0)
			burnt_ground.modulate = Color(1, 1, 1, 0.95)
			debris.add_child(burnt_ground)
			if WebDecals.compat and burnt_ground.is_inside_tree() and not wreck.world.fx.vfx.room_for_ground_mark(WebDecals.decal_rect(burnt_ground)):
				burnt_ground.queue_free()
				continue
			burnt_ground.add_to_group(WebDecals.GROUP)
	var spread := maxf(3.5, wreck.size.z * 0.65)
	var turn := Basis(Vector3.UP, wreck.rotation.y)
	if wreck.world.atmo and wreck.world.atmo.grass:
		# and the grass round it burnt flat, all along it
		var along := turn * Vector3(0, 0, wreck.size.z * 0.3)
		for end: float in [-1.0, 0.0, 1.0]:
			wreck.world.atmo.grass.scar(wreck.position + along * end, wreck.size.x * 0.5 + 4.5, 1.5)
	for i in clampi(int(wreck.size.z * 0.6), 3, 8) + blades:
		# lengths of broken blade, and torn, crumpled bits of skin and kit
		# half sunk into the ground (one end up where they dug in)
		var piece_of_blade := i < blades
		var s := Vector3(rng.randf_range(0.28, 0.42), 0.05, rng.randf_range(0.8, 2.4)) if piece_of_blade \
			else Vector3(rng.randf_range(0.25, 0.8), rng.randf_range(0.04, 0.2), rng.randf_range(0.25, 0.9))
		var a := rng.randf() * TAU
		var at := Vector3(cos(a), 0.0, sin(a)) * rng.randf_range(wreck.size.x * 0.8, spread)
		at.y = wreck.world.ground_y(wreck.position + turn * at) - wreck.position.y - s.y * 0.2
		var mi := MeshInstance3D.new()
		mi.mesh = Res.box(s)
		mi.position = at
		mi.rotation = Vector3(rng.randf_range(-0.3, 0.3), rng.randf() * TAU, rng.randf_range(-0.45, 0.45))
		if piece_of_blade:
			# (a length of blade lies along the ground: dug in at a slant, all that
			# showed of one on a flat road was a black wedge)
			mi.rotation *= Vector3(0.08, 1.0, 0.15)
			mi.position.y += s.y * 0.6
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		debris.add_child(mi)
		Mats.apply(mi, "burnt_debris", Color(1, 1, 1))
		if piece_of_blade:
			_tear(mi, s)
	wreck._level_debris()


## The torn end of a length of blade `s` in size: bent aside and up where it
## broke, with its skin gone off the spar beyond that.
static func _tear(blade: MeshInstance3D, s: Vector3) -> void:
	var lead := -1.0 if s.x < 0.35 else 1.0  # (which edge the spar runs along)
	var skin := Vector3(s.x * 0.8, s.y * 0.7, s.z * 0.3)
	var spar := Vector3(s.x * 0.3, s.y * 0.9, s.z * 0.34)
	var bent := Basis.from_euler(Vector3(-0.16, lead * 0.3, lead * 0.2))
	var end := Vector3(0, 0, s.z * 0.5)
	for part: Array in [[skin, end + bent * Vector3(0, 0, skin.z * 0.42), bent],
			[spar, end + bent * Vector3(lead * s.x * 0.2, 0, skin.z + spar.z * 0.3), bent * Basis(Vector3.UP, -lead * 0.35)]]:
		var mi := MeshInstance3D.new()
		mi.mesh = Res.box(part[0])
		mi.transform = Transform3D(part[2] as Basis, part[1] as Vector3)
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		blade.add_child(mi)
		Mats.apply(mi, "burnt_debris", Color(1, 1, 1))


## `n`'s place in the model, as a transform in `wk.root`'s space.


## `n`'s place in the model, as a transform in `wk.root`'s space.
static func in_root(wk: VehicleModels, n: Node3D) -> Transform3D:
	var xf := n.transform
	var up := n.get_parent() as Node3D
	while up != null and up != wk.root:
		xf = up.transform * xf
		up = up.get_parent() as Node3D
	return xf


## The box round everything drawn under `n`, in its own space.


## The box round everything drawn under `n`, in its own space.
static func bounds_in(n: Node3D, orientation := Basis.IDENTITY) -> AABB:
	var box := AABB()
	var first := true
	for mi: MeshInstance3D in n.find_children("*", "MeshInstance3D", true, false):
		if mi.mesh == null or mi.has_meta(&"shadow_proxy"):
			continue
		var xf := mi.transform
		var up := mi.get_parent() as Node3D
		while up != null and up != n:
			xf = up.transform * xf
			up = up.get_parent() as Node3D
		xf = Transform3D(orientation, Vector3.ZERO) * xf
		# Models batch many pieces into one mesh. Its box still contains empty
		# corners, so ground contact must use its vertices, not its box corners.
		for vertex: Vector3 in corners_of(mi.mesh):
			var point := xf * vertex
			box = AABB(point, Vector3.ZERO) if first else box.expand(point)
			first = false
	return box


## Every distinct corner of `mesh`'s surfaces, read back from the renderer
## once and kept with the mesh: a read-back waits on the render thread (on the
## MacBook up to a frame each), and a blown turret's dozen meshes are shared
## by every hulk with its look.


## Every distinct corner of `mesh`'s surfaces, read back from the renderer
## once and kept with the mesh: a read-back waits on the render thread (on the
## MacBook up to a frame each), and a blown turret's dozen meshes are shared
## by every hulk with its look.
static func corners_of(mesh: Mesh) -> PackedVector3Array:
	if mesh.has_meta(&"corners"):
		return mesh.get_meta(&"corners")
	var seen := {}
	for surface in mesh.get_surface_count():
		var vertices: PackedVector3Array = mesh.surface_get_arrays(surface)[Mesh.ARRAY_VERTEX]
		for vertex: Vector3 in vertices:
			seen[vertex] = true
	var out := PackedVector3Array(seen.keys())
	mesh.set_meta(&"corners", out)
	return out


## Her ammunition went up: the blast lifted the turret clean off its ring and
## threw it down a few metres away, upside down, on its side or dug in nose
## first, its gun bent. Where it sat there's a black hole in the hull roof.
## It was burning when it went, so the burn reaches it where it fell.


## Her ammunition went up: the blast lifted the turret clean off its ring and
## threw it down a few metres away, upside down, on its side or dug in nose
## first, its gun bent. Where it sat there's a black hole in the hull roof.
## It was burning when it went, so the burn reaches it where it fell.
static func blow_turret(wreck: Structure, wk: VehicleModels, rng: RandomNumberGenerator) -> void:
	var t := wk.turret
	var debris := wreck.model.get_node_or_null("Debris") as Node3D
	if t == null or debris == null:
		return
	# Thin radio whips snap in the cook-off; they cannot prop up inverted armour.
	for whip: Node3D in wk.antennas:
		if t.is_ancestor_of(whip):
			whip.scale.y *= 0.12
			whip.rotation.x += 0.55
	var seat := in_root(wk, t)
	var box := bounds_in(t)
	var aim := seat.basis.inverse() * (in_root(wk, wk.gun_tip).origin - seat.origin) if wk.gun_tip else Vector3.ZERO  # (the gun, in the turret's own space)
	# the ring it sat on, gaping and black
	var ring := clampf(minf(box.size.x, box.size.z) * 0.34, 0.45, 1.15)
	var hole := MeshInstance3D.new()
	hole.mesh = Res.cyl(ring, ring, 0.1, 20)
	hole.position = seat.origin + Vector3(0, 0.02, 0)
	hole.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	wk.root.add_child(hole)
	Mats.apply(hole, "burnt", Color(0.12, 0.11, 0.1))
	if wk.gun_mount:
		wk.gun_mount.rotation.x = rng.randf_range(-0.45, 0.25)  # (bent up or down where it hit)
		if t.is_ancestor_of(wk.gun_mount):
			# the barrel snapped where it struck the ground, the stump bent further
			wk.gun_mount.scale.z *= rng.randf_range(0.35, 0.65)
			wk.gun_mount.rotation.z += rng.randf_range(-0.2, 0.2)
	# the light fittings on it (sights, boxes, the machine gun, the hatches) are
	# blown off it in the blast: what's left is the bare, buckled casting
	for mi: MeshInstance3D in t.find_children("*", "MeshInstance3D", true, false):
		if mi.mesh and mi.mesh.get_aabb().size.length() < 0.6 and rng.randf() < 0.6:
			mi.visible = false
	t.get_parent().remove_child(t)
	debris.add_child(t)
	# thrown off to one side, a little ahead or behind
	var side := -1.0 if rng.randf() < 0.5 else 1.0
	var gap := rng.randf_range(0.8, 2.8)
	var spot := Vector3(0.0, 0.0, rng.randf_range(-0.35, 0.25) * wreck.size.z)
	var fate := rng.randf()
	var tilt_at := Vector3(rng.randf_range(-0.12, 0.12), rng.randf() * TAU, PI + rng.randf_range(-0.18, 0.18))  # upside down
	if fate >= 0.8:
		tilt_at = Vector3(rng.randf_range(0.3, 0.55), tilt_at.y, rng.randf_range(-0.3, 0.3))  # dug in, nose first
	elif fate >= 0.45:
		tilt_at = Vector3(rng.randf_range(-0.2, 0.2), tilt_at.y, side * rng.randf_range(1.15, 1.45))  # on its side
	var b := Basis.from_euler(tilt_at)
	if (b * aim).x * side < -1.0:
		# (its gun points away from the hull, not back across it)
		tilt_at.y += PI
		b = Basis.from_euler(tilt_at)
	# Orient the visible geometry before combining its bounds. Rotating the one large
	# turret box includes empty corners below the gun and leaves it floating.
	var resting_box := bounds_in(t, b)
	var lo := resting_box.position.y
	var inner := resting_box.position.x if side > 0.0 else -resting_box.end.x
	spot.x = side * (wreck.size.x * 0.5 + gap - inner)
	var turn := Basis(Vector3.UP, wreck.rotation.y)
	spot.y = wreck.world.ground_y(wreck.position + turn * spot) - wreck.position.y - lo - 0.18  # (bedded into the ground a little)
	t.transform = Transform3D(b, spot)
	wreck._loose_turret = t
	wreck._turret_seat = debris.transform.affine_inverse() * wk.root.transform * seat
	wreck._turret_rest = t.transform
	# the burn reaches it where it lies
	var from := wreck._burn_source if wreck._burn_source.is_finite() else wreck._wreck_engine_deck
	if from.is_finite() and wreck._wreck_soot:
		var lie := (debris.transform * t.transform).origin  # (in the model's space, as `from` is)
		var reach := ((lie - from) * Vector3(1.0, 0.74, 1.0)).length() + box.size.length() * 0.5
		wreck._wreck_reach = maxf(wreck._wreck_reach, clampf(reach * 1.12 / 2.56, 1.0, 4.5))
	if wreck._wreck_soot:
		# The ammunition went up inside it: it comes down burnt through, not in
		# its paint. It takes a burn of its own, the whole of it charred at once.
		wreck._turret_soot = wreck._wreck_soot.duplicate() as ShaderMaterial
		for mi: MeshInstance3D in t.find_children("*", "MeshInstance3D", true, false):
			if not mi is VehicleModels.ImpactPlate:
				mi.material_overlay = wreck._turret_soot
		if t is MeshInstance3D and not t is VehicleModels.ImpactPlate:
			(t as MeshInstance3D).material_overlay = wreck._turret_soot

	wreck._update_turret_pose()


# --- a wreck shot apart, and recycled --------------------------------------------
#
# A hulk that's still being hit doesn't just soak it up: a heavy blow tears the
# turret off its ring if it was still on, snaps the aerials and throws wheels
# and road wheels clear (battered); more, and the hull itself is caved in and
# sits down lower, the gun bent, the rest of the running gear strewn about
# (gutted); and the blow after that blows what's left apart. Each step comes
# from the hit points it has left, on the host, and goes to the players as two
# props (batter, batter_t); the model takes each step from the wreck's own seed,
# so every player, a late joiner and a replay break it up the same way.


## (server) Hit and still standing: worse than it was?


## (view) A part torn off the hull lands a few metres off, on its side.
static func throw_clear(wreck: Structure, wk: VehicleModels, part: Node3D, debris: Node3D, rng: RandomNumberGenerator) -> void:
	var at := wreck.model.transform * wk.root.transform * in_root(wk, part)  # (the debris lies in the wreck's own space)
	var out := Vector3(at.origin.x, 0.0, at.origin.z)
	out = out.normalized() if out.length() > 0.2 else Vector3(rng.randf_range(-1.0, 1.0), 0.0, rng.randf_range(-1.0, 1.0)).normalized()
	var spot := at.origin + out * rng.randf_range(1.2, 4.0)
	spot.y = wreck.world.ground_y(wreck.to_global(spot)) - wreck.global_position.y + 0.15
	part.get_parent().remove_child(part)
	debris.add_child(part)
	part.transform = Transform3D(Basis.from_euler(Vector3(rng.randf_range(-0.3, 0.3), rng.randf() * TAU, PI * 0.5 + rng.randf_range(-0.25, 0.25))), spot)


## (view) A wreck being recycled settles into the ground over Leftovers.SINK_S
## seconds, slowly and then faster, from when it began (recycle_t) alone.


## A wreck structure's model: the vehicle it was, built burnt out in its own
## paint (or an old hulk on the map, a tank of one generation or the other),
## then dressed by the builders above once it's made.
static func build_wreck(job: StructureModelJob) -> void:
	var st := job.st
	var kind := st.vk if st.vk != "" else ("tank" if st.variant % 2 == 0 else "old_tank")
	st._vehicle_model(kind, int(st.wreck_finish.get("team", -1)), int(st.wreck_finish.get("seed", st.eid)), st.wreck_finish.is_empty())
