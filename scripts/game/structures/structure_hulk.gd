class_name StructureHulk
extends RefCounted
## (view) The vehicle model of a parked car or a wreck: copied from one that
## looks the same, or built over the next frames with the vehicle it was
## standing in meanwhile; and a wreck laid as it fell. Structure keeps
## _vehicle_model, _vehicle_ready and _dress_vehicle as one-line calls.


## (view) A parked car's or a wreck's vehicle model into `model`. One that
## looks like another already made is a copy of it; one that doesn't, coming
## into view in a battle, is built over the next frames by the StructureView
## (a car took 100-250 ms to build: a hitch for each one scrolled into view)
## and arrives in _vehicle_ready. Burning out, or while the world loads, it's
## built at once.
static func vehicle_model(bd: Structure, kind: String, vteam: int, vseed: int, is_burnt: bool) -> void:
	var started := Time.get_ticks_usec()
	var look_v := VehicleModels.look(kind, vteam, vseed, is_burnt)
	var k := VehicleModels.stocked(look_v) if look_v != "" else null
	Structure._made("vehicle copied", started)
	var how := "copied"
	if k == null:
		if bd._streamed and bd.world != null and bd.world.loaded and bd.world.structure_view != null:
			# (one that can't be shared, a tractor or a van whose seed shapes more
			# than its paint, is built over the frames too, under a key of its own
			# that never goes into the stock: built in the frame, it was 40-95 ms.
			# A battle's wreck too: built in the frame, each vehicle knocked out
			# was a frame of 75-160 ms; meanwhile the vehicle she was stands in.)
			bd.world.structure_view.build_vehicle(bd, kind, vteam, vseed, is_burnt, look_v if look_v != "" else "#%d" % bd.eid, bd.skind == StructureKind.WRECK)
			how = "queued"
			if bd.skind == StructureKind.WRECK:
				borrow_hulk(bd, int(bd.wreck_finish.get("hulk", bd.wreck_finish.get("seed", -1))))
		else:
			k = VehicleModels.build(kind, vteam, vseed, is_burnt, bd.skind == StructureKind.WRECK)
			VehicleModels.stock(look_v, k)
			how = "built"
	if k != null:
		var dressed := Time.get_ticks_usec()
		dress(bd, k)
		Structure._made("dressed", dressed)
	if OS.has_environment("FL_DEBUG_MODELS"):
		print("MODELBUILD %s %s eid=%d at %.0f,%.0f %s %.1f ms" % [bd.skind, look_v if look_v != "" else kind, bd.eid, bd.position.x, bd.position.z, how, (Time.get_ticks_usec() - started) / 1000.0])


static func borrow_hulk(bd: Structure, vehicle_eid: int) -> void:
	var v := bd.world.gone_entity(vehicle_eid) as Vehicle if vehicle_eid >= 0 else null
	if v == null or not is_instance_valid(v.model):
		return
	var hulk := v.model
	var at := v.transform * hulk.transform  # (the vehicle is out of the tree, under the world as before)
	v.model = null
	hulk.get_parent().remove_child(hulk)
	bd.world.add_child(hulk)
	hulk.transform = at
	hulk.visible = true
	bd._stand_in = hulk
	# (it went up a moment ago: blackened already, never her clean paint)
	if bd.world.fx and bd.world.fx.vfx:
		var burnt_v := bd.world.fx.vfx.char_material()
		burnt_v.set_shader_parameter("amount", 0.85)
		burnt_v.set_shader_parameter("glow", 0.12)
		burnt_v.set_shader_parameter("veins", 0.0)
		for mi: MeshInstance3D in hulk.find_children("*", "MeshInstance3D", true, false):
			mi.material_overlay = burnt_v
	# (should the build be given up, the stand-in still goes)
	bd.world.get_tree().create_timer(4.0).timeout.connect(bd._drop_stand_in)


## (view) The vehicle model built for it over the last frames (see _vehicle_model).
static func vehicle_ready(bd: Structure, k: VehicleModels) -> void:
	bd._drop_stand_in()
	dress(bd, k)
	# (charred while it waited: the char goes on what has arrived)
	bd._char_mats.clear()
	if bd._wreck_soot != null:
		# (a wreck has come with its own burn laid over it. The char would take
		# that one's place and leave the hull in clean paint, on fire)
		bd._update_wreck_soot()
		bd._wreck_soot.set_shader_parameter("glow", maxf(bd.burn, 0.0))
		bd._glow_set = maxf(bd.burn, 0.0)
	elif bd._char > 0.0 or bd.burn > 0.0:
		bd._apply_char(maxf(bd.burn, 0.0))


## The model under `model`, and a wreck laid as it fell: the turret where it
## stopped or knocked askew, a helicopter broken up (see WreckModel.break_up), burnt out
## where it lay (WreckModel.ruin).
static func dress(bd: Structure, wk: VehicleModels) -> void:
	bd.model.add_child(wk.root)
	if bd.skind != StructureKind.WRECK:
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = bd.eid * 7919 + bd.variant  # (as _build_model's)
	var blown := false
	if wk.turret and is_finite(bd.wreck_turret_yaw):
		wk.pose_skirts(bd.bent_skirts)
		wk.turret.rotation.y = bd.wreck_turret_yaw
		if wk.gun_mount:
			wk.gun_mount.rotation.x = -0.095
		blown = bd.turret_off
	elif wk.turret:
		wk.turret.rotation = Vector3(rng.randf_range(-0.12, 0.08), rng.randf_range(-1.4, 1.4), rng.randf_range(-0.08, 0.08))
		# (an old hulk on the map: some had theirs blown off)
		blown = bd.turret_off or (bd.vk == "" and rng.randf() < 0.3)
	if not is_finite(bd.wreck_turret_yaw):
		wk.root.rotation.z = rng.randf_range(-0.04, 0.04)
	if wk.engine_deck.is_finite():
		bd._wreck_engine_deck = wk.root.transform * wk.engine_deck
	if blown:
		bd._burn_source = wk.root.transform * (WreckModel.in_root(wk, wk.turret).origin + Vector3(0, 0.3, 0))  # (the ammunition went up under it)
	var lost := 0
	var at := Time.get_ticks_usec()
	if wk.rotor and bd._heli_wreck():
		lost = WreckModel.break_up(bd, wk, rng)
	WreckModel.ruin(bd, wk, rng, lost)
	Structure._made("ruin", at)
	if blown:
		at = Time.get_ticks_usec()
		WreckModel.blow_turret(bd, wk, rng)
		Structure._made("turret blown", at)
	bd._wk = wk
	bd._battered = 0
	if bd.batter > 0:
		at = Time.get_ticks_usec()
		bd._batter_view(false)
		Structure._made("battered", at)
