extends SceneTree
## Matched wildlife clips for the changelog: a flock of starlings feeding in
## the open, frightened into the air and followed against the sky; a shoal of
## fish in a pond seen from above, frightened and coming back together; or deer
## (a coyote, a bear) at the edge of the woods, seen from the side, grazing and
## then put to flight; or a lineup of every animal standing still side by
## side, for a look at the models (lineup_big.jpg, lineup_small.jpg).
## Run at fixed 30 Hz in the game's project (the same stage records an older
## build, for a before and after):
##   godot --fixed-fps 30 --resolution 854x480 --script tools/showcase/wildlife-motion.gd -- \
##     --scenario=naval --seed=3 --mood=day --preset=low --nohud --set=wildlife:2 \
##     --wl-stage=birds --wl-out=DIR --wl-seconds=12   (birds, fish, deer, coyote, bear, lineup [--wl-shots=big,deer,...] [--wl-lod=0|1|2])
## Frames are written as DIR/f0000.jpg on; the world's loading isn't in them.

const STARLING := 1


func _initialize() -> void:
	call_deferred("capture")


func capture() -> void:
	var stage := "birds"
	var out := "build/wildlife"
	var seconds := 12.0
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--wl-stage="):
			stage = arg.get_slice("=", 1)
		elif arg.begins_with("--wl-out="):
			out = arg.get_slice("=", 1)
		elif arg.begins_with("--wl-seconds="):
			seconds = float(arg.get_slice("=", 1))
	DirAccess.make_dir_recursive_absolute(out)
	var game = load("res://main.tscn").instantiate()
	root.add_child(game)
	current_scene = game
	while game.world == null or game.world.time < 2.0 or game.world.atmo == null or game.world.atmo.wildlife == null:
		await process_frame
	var world = game.world
	var wl = world.atmo.wildlife
	world.cam.set_process(false)
	world.cam.edge_pan = false
	world.cam.cam.fov = 40.0
	if world.director:
		world.director.active = false
	for i in 30:
		await process_frame  # (the wildlife settles in round the camera)
	var cam: Camera3D = world.cam.cam
	var frames := int(seconds * 30.0)
	if stage == "fish":
		await _fish(world, wl, cam, frames, out)
	elif stage == "lineup":
		await _lineup(world, wl, cam, out)
	elif stage in ["deer", "coyote", "bear"]:
		await _beasts(world, wl, cam, frames, out, ["deer", "coyote", "bear"].find(stage))
	else:
		await _birds(world, wl, cam, frames, out)
	print("WILDLIFE_STAGE done %d frames" % frames)
	quit()


## Open feeding ground well away from every man and vehicle.
func _quiet_spot(world, wl) -> Vector3:
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	var lim: float = MapDims.HALF * 0.8
	for k in 4000:
		var q := Vector3(rng.randf_range(-lim, lim), 0.0, rng.randf_range(-lim, lim))
		if not wl._feeding(q) or not wl._field(q):
			continue
		var ok := true
		for s in world.soldiers:
			if not s.gone and Vector2(s.position.x - q.x, s.position.z - q.z).length() < 120.0:
				ok = false
				break
		if ok:
			for v in world.vehicles:
				if not v.gone and Vector2(v.position.x - q.x, v.position.z - q.z).length() < 160.0:
					ok = false
					break
		if ok:
			return q
	return Vector3.ZERO


func _birds(world, wl, cam: Camera3D, frames: int, out: String) -> void:
	var p := _quiet_spot(world, wl)
	world.cam.focus_pos = p
	world.cam.dist = 30.0
	await process_frame
	# one flock, of starlings, down feeding there; every other one gone
	for g in wl._flocks:
		g.on = false
	var f = wl._flocks[0]
	f.want = true
	var first: bool = wl._first
	wl._first = true
	while not f.on:
		wl._spawn_flock(f)
	wl._first = first
	f.kind = STARLING
	f.sz = 1.25
	for i in f.n:
		f.sp[i] = STARLING / 8.0
	f.c = p
	f.goal = p
	f.hd = 0.6
	wl._land(f)
	f.mix = 1.0
	f.stay = 999.0
	var gy: float = world.ground_y(p)
	var eye := p + Vector3(-11.0, 1.6, 7.0)
	eye.y = gy + 1.6
	var look := Vector3(p.x, gy + 0.3, p.z)
	var scared := false
	for n in frames:
		var t := n / 30.0
		for g in wl._flocks:
			if g != f:
				g.on = false
		if t >= 3.0 and not scared:
			scared = true
			wl.startle(p + Vector3(-14.0, 0.0, 6.0), 30.0)
		if f.on and f.air:
			# after the flock: from a little below and off to one side, the sky behind it
			var want: Vector3 = f.c + Vector3(-13.0, -3.5, 9.0)
			want.y = maxf(want.y, world.ground_y(want) + 1.4)
			eye = eye.lerp(want, minf(1.0, 1.4 / 30.0))
			look = look.lerp(f.c, minf(1.0, 4.0 / 30.0))
		world.cam.focus_pos = look
		cam.global_transform = Transform3D(Basis.looking_at(look - eye), eye)
		await process_frame
		root.get_viewport().get_texture().get_image().save_jpg("%s/f%04d.jpg" % [out, n], 0.92)


func _fish(world, wl, cam: Camera3D, frames: int, out: String) -> void:
	# the pond nearest the middle of the map with water deep enough for fish
	var best := Vector3.INF
	for pd in world.water.ponds:
		var c: Vector3 = pd.c
		if wl._fish_water(c) and (best.x == INF or c.length() < best.length()):
			best = c
	if best.x == INF:
		for r in world.water.rivers:
			var pts: PackedVector3Array = r.pts
			for q in pts:
				if wl._fish_water(q):
					best = q
					break
			if best.x != INF:
				break
	world.cam.focus_pos = best
	world.cam.dist = 14.0
	await process_frame
	for g in wl._schools:
		g.on = false
	var s = wl._schools[0]
	s.want = true
	wl.reach = 6.0  # (it comes up right there)
	var tries := 0
	while tries < 400:
		tries += 1
		wl._spawn_school(s)
		if s.on and ("big" not in s or not s.big):
			break
		s.on = false
	var surf: float = wl._surf(s.c)
	var eye: Vector3 = s.c + Vector3(0.0, 5.5, 2.2)
	eye.y = surf + 5.5
	var look := Vector3(s.c.x, surf - 0.6, s.c.z)
	var scared := false
	for n in frames:
		var t := n / 30.0
		for g in wl._schools:
			if g != s:
				g.on = false
		s.next_jump = 99.0
		if t >= 3.0 and not scared:
			scared = true
			wl._dart(s, s.c + Vector3(1.5, 0.0, 1.0))
		var c: Vector3 = s.c
		look = look.lerp(Vector3(c.x, surf - 0.6, c.z), minf(1.0, 2.0 / 30.0))
		eye = Vector3(look.x, surf + 5.5, look.z + 2.2)
		world.cam.focus_pos = look
		cam.global_transform = Transform3D(Basis.looking_at(look - eye), eye)
		await process_frame
		root.get_viewport().get_texture().get_image().save_jpg("%s/f%04d.jpg" % [out, n], 0.92)


func _beasts(world, wl, cam: Camera3D, frames: int, out: String, sp: int) -> void:
	# where that kind lives, well away from every man and vehicle
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	var lim: float = MapDims.HALF * 0.85
	var p := Vector3.INF
	for k in 6000:
		var q := Vector3(rng.randf_range(-lim, lim), 0.0, rng.randf_range(-lim, lim))
		if not wl._beast_spot(q, sp):
			continue
		var ok := true
		for s in world.soldiers:
			if not s.gone and Vector2(s.position.x - q.x, s.position.z - q.z).length() < 150.0:
				ok = false
				break
		if ok:
			p = q
			break
	if p.x == INF:
		print("WILDLIFE_STAGE no ground for it here")
		p = _quiet_spot(world, wl)
	world.cam.focus_pos = p
	world.cam.dist = 30.0
	await process_frame
	var kind: int = wl.DEER + sp
	var h = null
	for g in wl._herds:
		if g.kind == kind:
			h = g
		else:
			g.on = false
	h.want = true
	wl._place_herd(h, p)
	h.shown = true
	var side: Vector3 = Basis(Vector3.UP, rng.randf() * TAU) * Vector3(1.0, 0.0, 0.0)
	var dist: float = [16.0, 11.0, 14.0][sp]
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--wl-dist="):
			dist = float(arg.get_slice("=", 1))
	var scared := false
	var stared := false
	var look: Vector3 = h.c
	for n in frames:
		var t := n / 30.0
		# a bear sees the camera first and stands up to look at it
		if sp == 2 and t >= frames / 30.0 * 0.3 and not stared:
			stared = true
			wl._stare(h, h.c + side * 40.0)
			h.timer = 3.0
		if t >= frames / 30.0 * (0.75 if sp == 2 else 0.55) and not scared:
			scared = true
			wl.startle(h.c + side * 40.0, 30.0)
		if h.on:
			look = look.lerp(h.c, minf(1.0, 2.0 / 30.0))
		var gy: float = world.ground_y(look)
		var at := Vector3(look.x, gy + 0.6, look.z)
		var eye := at + side * dist
		eye.y = maxf(world.ground_y(eye), gy) + 1.4
		world.cam.focus_pos = at
		cam.global_transform = Transform3D(Basis.looking_at(at - eye), eye)
		await process_frame
		root.get_viewport().get_texture().get_image().save_jpg("%s/f%04d.jpg" % [out, n], 0.92)


## One of each, standing still in a row in the open: the big ones from a few
## metres off, then the small ones from close up. Drawn straight into the
## wildlife's own batches, everything else of it sent away.
func _lineup(world, wl, cam: Camera3D, out: String) -> void:
	# a level bit of open grass, so the row stands on even ground
	var p := _quiet_spot(world, wl)
	# the row is seen with the sun behind the camera, so they're lit side on
	var fwd := Vector3(0.0, 0.0, -1.0)
	for l in root.find_children("*", "DirectionalLight3D", true, false):
		var d: Vector3 = -(l as DirectionalLight3D).global_transform.basis.z
		d.y = 0.0
		if d.length() > 0.1:
			fwd = d.normalized()
		break
	var back := -fwd  # (toward the camera)
	var along := Vector3(back.z, 0.0, -back.x)  # (the row's own +x)
	var rng := RandomNumberGenerator.new()
	rng.seed = 21
	var lim: float = MapDims.HALF * 0.8
	for k in 4000:
		var q := Vector3(rng.randf_range(-lim, lim), 0.0, rng.randf_range(-lim, lim))
		if not wl._field(q) or world.terrain.kind_at(q) != 0:
			continue
		var y0: float = world.ground_y(q)
		var flat := true
		for d in [along * -7.0, along * 7.0, back * 11.0, back * -3.0]:
			if absf(world.ground_y(q + d) - y0) > 0.35:
				flat = false
				break
		var clear := true
		for s in world.soldiers:
			if not s.gone and Vector2(s.position.x - q.x, s.position.z - q.z).length() < 120.0:
				clear = false
				break
		if flat and clear:
			p = q
			break
	for arr in [wl._flocks, wl._ducks, wl._soarers, wl._bats, wl._runners, wl._schools, wl._pods, wl._herds]:
		for g in arr:
			g.on = false
			g.want = false
	world.cam.focus_pos = p
	world.cam.dist = 12.0
	var side := Basis.looking_at(-along)  # (facing along the row: seen side on)
	# [mesh, x along the row, z, colour, size, extra pitch, bear risen]
	var big := [
		[wl.DEER, -6.0, 0.0, Color(0.0, 0.1, 0.0, 0.0), 1.0, 0.0, 0.0],
		[wl.DEER, -3.6, 0.6, Color(0.0, 0.0, 0.0, 1.0), 1.0, 0.0, 0.0],
		[wl.COYOTE, -1.4, 0.0, Color(0.0, 1.0 / 8.0, 0.0, 0.0), 1.0, 0.0, 0.0],
		[wl.BEAR, 1.0, 0.0, Color(0.0, 2.0 / 8.0, 0.0, 0.6), 1.0, 0.0, 0.0],
		[wl.BEAR, 3.5, 0.3, Color(0.0, 2.0 / 8.0 + 0.1, 0.0, 0.0), 1.0, 0.0, 1.0],
		[wl.BEAR, 5.0, 0.8, Color(0.0, 2.0 / 8.0, 0.0, 0.0), 0.46, 0.0, 0.0]]
	var small := [
		[wl.HARE, -1.0, 0.0, Color(0.0, 1.0 / 8.0, 0.0, 0.0), 1.0, 0.0, 0.0],
		[wl.RAT, -0.45, 0.1, Color(0.0, 0.0, 0.0, 0.0), 1.0, 0.0, 0.0],
		[wl.SONG, -0.1, 0.0, Color(0.5, 0.0 / 16.0, 1.0, 0.0), 1.2, 0.0, 0.0],
		[wl.SONG, 0.15, 0.05, Color(0.5, 1.0 / 16.0, 1.0, 0.0), 1.25, 0.0, 0.0],
		[wl.SONG, 0.42, 0.0, Color(0.5, 8.0 / 16.0, 1.0, 0.0), 1.6, 0.0, 0.0],
		[wl.BIG, 0.85, 0.05, Color(0.5, 2.0 / 16.0, 1.0, 0.0), 0.9, 0.0, 0.0],
		[wl.DUCK, 1.45, 0.0, Color(0.5, 6.0 / 16.0, 1.0, 0.0), 1.0, 0.0, 0.0],
		[wl.FISH, 2.05, 0.0, Color(0.0, 2.0 / 8.0, 0.0, 0.0), 1.2, 0.0, 0.0]]
	# the birds seen close to: a sparrow, a starling, a pigeon and a sanderling;
	# a pair of mallards; a bald eagle
	var garden := [
		[wl.SONG, -0.5, 0.0, Color(0.5, 0.0, 1.0, 0.0), 1.2, 0.0, 0.0],
		[wl.SONG, -0.2, 0.05, Color(0.5, 1.0 / 16.0, 1.0, 0.0), 1.25, 0.0, 0.0],
		[wl.SONG, 0.15, 0.0, Color(0.5, 8.0 / 16.0, 1.0, 0.0), 1.9, 0.0, 0.0],
		[wl.SONG, 0.5, 0.05, Color(0.5, 9.0 / 16.0, 1.0, 0.0), 1.25, 0.0, 0.0]]
	var mallards := [
		[wl.DUCK, -0.35, 0.0, Color(0.5, 6.0 / 16.0, 1.0, 0.0), 1.0, 0.0, 0.0],
		[wl.DUCK, 0.35, 0.1, Color(0.5, 7.0 / 16.0, 1.0, 0.0), 1.0, 0.0, 0.0]]
	var eagle := [[wl.PERCH_M, 0.0, 0.0, Color(0.5, 15.0 / 16.0, 1.0, 0.0), 1.0, 0.0, 0.0]]
	# a perch and a mackerel, a little way up off the grass, mid-stroke
	var fishes := [
		[wl.FISH, -0.22, 0.0, Color(0.3, 2.0 / 8.0, 0.015, 0.0), 1.2, 0.0, 0.0],
		[wl.FISH, 0.24, 0.05, Color(0.6, 4.0 / 8.0, 0.015, 0.0), 1.2, 0.0, 0.0]]
	# a dolphin, as if breaking the surface
	var sea := [[wl.DOLPHIN, 0.0, 0.0, Color(0.2, 3.0 / 8.0, 0.04, 1.0), 1.0, 0.0, 0.0]]
	# [name, row, eye along the row, eye out in front, eye's height, looking at (along, height)]:
	# the two rows whole, then close up on a few of them
	var shots := [
		["big", big, -0.4, 11.5, 1.2, -0.4, 0.6], ["small", small, 0.5, 3.3, 0.45, 0.5, 0.12],
		["deer", big, -5.2, 3.4, 1.25, -4.9, 0.9], ["coyote", big, -1.4, 2.2, 0.65, -1.4, 0.45],
		["bear", big, 2.3, 4.6, 1.0, 2.3, 0.7], ["hare", small, -0.75, 1.3, 0.3, -0.75, 0.18],
		["birds", small, 0.4, 1.2, 0.22, 0.4, 0.06], ["fish", fishes, 0.0, 0.75, 0.3, 0.0, 0.25],
		["duck", small, 1.45, 1.0, 0.25, 1.4, 0.1], ["dolphin", sea, 0.0, 3.6, 0.9, 0.0, 0.6],
		["garden", garden, 0.0, 1.5, 0.35, 0.0, 0.1], ["mallards", mallards, 0.0, 1.9, 0.5, 0.0, 0.1],
		["eagle", eagle, 0.0, 2.0, 0.75, 0.0, 0.4], ["pets", [], 0.0, 2.1, 0.6, 0.0, 0.25]]
	var only := ""
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--wl-shots="):
			only = arg.get_slice("=", 1)
		elif arg.begins_with("--wl-lod="):
			# (every animal at one level of detail, 0 the finest, for a look at it)
			wl.Batch.force = int(arg.get_slice("=", 1))
	for sh in shots:
		if only != "" and not (sh[0] in only.split(",")):
			continue
		var row: Array = sh[1]
		var eye: Vector3 = p + along * float(sh[2]) + back * float(sh[3])
		eye.y = world.ground_y(eye) + float(sh[4])
		var at: Vector3 = p + along * float(sh[5])
		at.y = world.ground_y(at) + float(sh[6])
		if sh[0] == "pets":
			# a village's dog and cat, stood still
			for one in 2:
				# (by its path: this stage is read before the game's own names are)
				var pet = load("res://scripts/game/map/pet.gd").new()
				pet.species = one
				root.add_child(pet)
				pet.set_process(false)
				pet._build_model()
				var stood: Vector3 = p + along * (-0.4 + 0.95 * one)
				stood.y = world.ground_y(stood)
				pet.global_transform = Transform3D(side, stood)
		for n in 24:
			for e in row:
				var q: Vector3 = p + along * float(e[1]) + back * float(e[2])
				q.y = world.ground_y(q) + (0.25 if e[0] == wl.FISH else (0.6 if e[0] == wl.DOLPHIN else 0.0))
				var stand := 0.2 if e[0] == wl.SONG or e[0] == wl.BIG else 0.0
				var bas: Basis = side * Basis(Vector3.RIGHT, float(e[5]) + stand + float(e[6]) * wl.RISE)
				if float(e[6]) > 0.0:
					var piv := Vector3(0.0, 0.6, 0.46) * float(e[4])
					q += side * (piv - Basis(Vector3.RIGHT, wl.RISE) * piv)
				(wl._b[int(e[0])]).put(q, bas, float(e[4]), e[3])
			world.cam.focus_pos = at
			cam.global_transform = Transform3D(Basis.looking_at(at - eye), eye)
			await process_frame
		root.get_viewport().get_texture().get_image().save_jpg("%s/lineup_%s.jpg" % [out, sh[0]], 0.92)
