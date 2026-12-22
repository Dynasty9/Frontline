extends UnitTest
## Bringing a man up close (SoldierModel.build): for one who wears the animated
## character only what it carries is made, and he shares with every other man
## what was measured on the first. He must look just as he did when the whole of
## him was built and measured each time.

const SEEDS: Array[int] = [7, 38, 69, 100, 131]

var _world: World


func before_each() -> void:
	_world = World.new()


func after_each() -> void:
	_world.free()


func _man(utype: String, team: int, rng_seed: int, as_built := false, at := Transform3D.IDENTITY) -> SoldierModel:
	var m := SoldierModel.new()
	m.host_world = _world
	m._as_built = as_built
	add_child(m)
	m.transform = at
	m.build(utype, team, rng_seed)
	return m


## The parts under `n`, each by its mesh and where on the bolt of cloth it was
## cut from: the last dice of his build, so they only match if every one before
## them was thrown the same.
func _parts(n: Node, shown_only := false) -> Array[String]:
	var out: Array[String] = []
	if n == null:
		return out
	for mi: MeshInstance3D in n.find_children("*", "MeshInstance3D", true, false):
		if shown_only and not mi.visible:
			continue
		for si in mi.mesh.get_surface_count():
			var arrays := MeshArrays.of(mi.mesh, si)
			out.append("%d %s %d" % [hash([arrays[Mesh.ARRAY_VERTEX], arrays[Mesh.ARRAY_COLOR]]), mi.get_instance_shader_parameter(&"pofs"), mi.cast_shadow])
	out.sort()
	return out


func test_his_kit_is_the_same_without_the_body_that_is_thrown_away() -> void:
	if InfantryAssets.gameplay_model != InfantryAssets.SWAT:
		return  # (no animated character here: every man is drawn as built)
	var kit := 0
	for team in 2:
		for utype: String in ["rifleman", "medic", "engineer", "at_soldier", "sniper", "mg_gunner", "fighter", "r_medic", "digger", "rpg", "pkm"]:
			for rng_seed in SEEDS:
				var worn := _man(utype, team, rng_seed)
				var built := _man(utype, team, rng_seed, true)
				var who := "%s of side %d, seed %d" % [utype, team, rng_seed]
				check(worn.skinned != null and built.skinned == null, "%s wears the character, and is drawn as built when told to" % who)
				check(worn.root.find_children("*", "MeshInstance3D", true, false).is_empty(), "%s: nothing is built of the body he doesn't show" % who)
				check(not _parts(built.root).is_empty(), "%s: the body is built when it shows" % who)
				if utype != "rifleman":  # (he has the character's own carbine)
					eq(_parts(worn.skinned.weapon, true), _parts(built.gun), "%s: his weapon" % who)
				eq(_parts(worn.tube), _parts(built.tube), "%s: his launcher" % who)
				eq(_parts(worn.back_item), _parts(built.back_item), "%s: his spade" % who)
				eq(_parts(worn.medical_pack), _parts(built.medical_pack), "%s: his medical pack" % who)
				eq(_parts(worn.medical_band), _parts(built.medical_band), "%s: his armband" % who)
				kit += _parts(worn.skinned.weapon, true).size() + _parts(worn.tube).size() + _parts(worn.back_item).size() + _parts(worn.medical_pack).size()
				worn.free()
				built.free()
	check(kit > 100, "there was kit to compare (%d parts)" % kit)


func test_a_later_man_holds_his_rifle_as_one_measured_himself() -> void:
	if InfantryAssets.gameplay_model != InfantryAssets.SWAT:
		return
	for utype: String in ["rifleman", "medic"]:
		_man(utype, 0, 7)  # (whoever comes first is measured)
		var later := _man(utype, 0, 38, false, Transform3D(Basis(Vector3.UP, 2.1), Vector3(310, 4, -200)))
		SoldierModel.MixamoClips._measured.clear()
		var himself := _man(utype, 0, 69, false, Transform3D(Basis(Vector3.UP, -0.8), Vector3(40, 2, 90)))
		var a := later.skinned
		var b := himself.skinned
		_same(a.native_socket, b.native_socket, "%s: his grip" % utype)
		_same(Transform3D(a.native_support_basis), Transform3D(b.native_support_basis), "%s: his other hand" % utype)
		_same(a.magazine.hand_socket, b.magazine.hand_socket, "%s: the magazine in his hand" % utype)
		_same(a.weapon.transform, b.weapon.transform, "%s: where his weapon is" % utype)
		eq(a.native_sockets.keys(), b.native_sockets.keys(), "%s: his reloads" % utype)
		for key: String in a.native_sockets:
			_same(a.native_sockets[key], b.native_sockets[key], "%s: his grip through %s" % [utype, key])
		eq(a.native_fingers, b.native_fingers, "%s: his fingers" % utype)
		eq(a.native_rifle_arms, b.native_rifle_arms, "%s: his arms" % utype)
		eq(a.native_hits.keys(), b.native_hits.keys(), "%s: how he takes a hit" % utype)
		for i in a.skeleton.get_bone_count():
			_same(a.skeleton.get_bone_pose(i), b.skeleton.get_bone_pose(i), "%s: bone %d as he stands" % [utype, i])


## A player looks over all the clips it has before it plays, so a man is given
## only those he's played, as he comes to each. They pose him exactly as they
## would if he had them all.
func test_he_carries_only_the_clips_he_has_played() -> void:
	if InfantryAssets.gameplay_model != InfantryAssets.SWAT:
		return
	_man("medic", 0, 7)  # (whoever comes first is measured, through many clips)
	var man := _man("medic", 0, 38).skinned
	var everything := _man("medic", 0, 38).skinned
	eq(man.native_player.get_animation_list().size(), 1, "a new man has the clip he stands in, and no other")
	var mine := everything.native_player.get_animation_library(&"")
	for clip in everything.native_clips.get_animation_list():
		if not mine.has_animation(clip):
			mine.add_animation(clip, everything.native_clips.get_animation(clip))
	var off := 0
	var clips := man.native_clips.get_animation_list()
	check(clips.size() > 100, "there are clips to compare (%d)" % clips.size())
	for clip in clips:
		for part: float in [0.0, 0.37, 1.0]:
			for a: SkinnedRifleman in [man, everything]:
				a.play_native(clip)
				a.native_player.seek(a.native_clips.get_animation(clip).length * part, true)
			for i in man.skeleton.get_bone_count():
				if man.skeleton.get_bone_pose(i) != everything.skeleton.get_bone_pose(i):
					off += 1
	eq(off, 0, "every bone is where it would be, all through every clip")


func test_his_player_is_given_only_the_clips_he_plays() -> void:
	if InfantryAssets.gameplay_model != InfantryAssets.SWAT:
		return
	_man("rifleman", 0, 7).free()  # (the first man is measured through many of them)
	var man := _man("rifleman", 0, 38)
	var all_of_them: int = (SoldierModel.MixamoClips.libraries[InfantryAssets.SWAT + "true"] as AnimationLibrary).get_animation_list().size()
	check(all_of_them > 100, "there are many clips (%d)" % all_of_them)
	var his := man.skinned.native_player.get_animation_list().size()
	check(his <= 3, "a man just come up close has only those he has played (%d)" % his)


func test_he_moves_the_same_with_only_the_clips_he_plays() -> void:
	if InfantryAssets.gameplay_model != InfantryAssets.SWAT:
		return
	_man("rifleman", 0, 7).free()
	var one := _man("rifleman", 0, 38)
	var other := _man("rifleman", 0, 38)
	# the other man's player has every clip from the start
	var full := other.skinned
	full.native_player.remove_animation_library("")
	full.native_player.add_animation_library("", full.native_clips)
	full.play_native("mixamo_basic_shooter__rifle_aiming_idle")
	full.native_player.advance(0.0)
	_posed_alike(one, other, "as they stand")
	# through everything a man does on foot, each long enough to blend into it
	for posture: int in [Soldier.Post.STAND, Soldier.Post.CROUCH, Soldier.Post.PRONE, Soldier.Post.STAND]:
		for act: int in [Soldier.Act.IDLE, Soldier.Act.WALK, Soldier.Act.SHOOT, Soldier.Act.RELOAD, Soldier.Act.THROW, Soldier.Act.LIMP, Soldier.Act.DAZED, Soldier.Act.DIVE, Soldier.Act.IDLE]:
			for speed: float in [0.0, 1.6]:
				for i in 8:
					for m: SoldierModel in [one, other]:
						m.pose(1.0 / 30.0, Soldier.Life.ALIVE, posture, act, speed, false, false)
				_posed_alike(one, other, "posture %d, act %d, at %.1f m/s" % [posture, act, speed])
	# and straight from any clip to any other
	var keys := full.native_clips.get_animation_list()
	for k in keys.size():
		var clip := String(keys[(k * 37) % keys.size()])
		for m: SoldierModel in [one, other]:
			m.skinned.play_native(clip)
			m.skinned.native_player.seek(m.skinned.native_clips.get_animation(clip).length * 0.4, true)
		_posed_alike(one, other, clip)
	eq(one.skinned.native_player.get_animation_list().size(), keys.size(), "he has been given every clip he played")


func _posed_alike(a: SoldierModel, b: SoldierModel, what: String) -> void:
	var off := 0
	for i in a.skinned.skeleton.get_bone_count():
		if a.skinned.skeleton.get_bone_pose(i) != b.skinned.skeleton.get_bone_pose(i):
			off += 1
	eq(off, 0, "%s: bones placed differently" % what)
	eq(a.skinned.weapon.transform, b.skinned.weapon.transform, "%s: his weapon" % what)


## The same placing to a tenth of a millimetre or so (they're measured in the
## world, at different places in it).
func _same(a: Transform3D, b: Transform3D, what: String) -> void:
	for pair: Array in [[a.basis.x, b.basis.x], [a.basis.y, b.basis.y], [a.basis.z, b.basis.z], [a.origin, b.origin]]:
		near(pair[0], pair[1], 0.0005, what)
