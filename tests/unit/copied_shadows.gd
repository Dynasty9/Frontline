extends UnitTest
## Tracks and sandbag walls, one shape drawn many times over, cast their
## shadows through a shadows-only twin (ShadowProxies.cast_copies_through_proxy)
## that steps down its levels of detail sooner than what the eye sees.


func _check_twin(mmi: MultiMeshInstance3D, what: String) -> void:
	var twins := mmi.get_children().filter(func(c: Node) -> bool: return c.has_meta(&"shadow_proxy"))
	eq(twins.size(), 1, "%s casts through one twin" % what)
	if twins.size() != 1:
		return
	var twin: MultiMeshInstance3D = twins[0]
	eq(mmi.cast_shadow, GeometryInstance3D.SHADOW_CASTING_SETTING_OFF, "%s casts nothing itself" % what)
	eq(ShadowProxies.shadow_of(mmi), GeometryInstance3D.SHADOW_CASTING_SETTING_ON, "%s remembers that it casts" % what)
	eq(twin.cast_shadow, GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY, "%s: its twin is never seen" % what)
	eq(twin.gi_mode, GeometryInstance3D.GI_MODE_DISABLED, "%s: the bounced light holds it once, not its twin too" % what)
	eq(twin.multimesh, mmi.multimesh, "%s: its twin lies where it does" % what)
	eq(twin.transform, Transform3D.IDENTITY, "%s: its twin stands where it does" % what)
	check(twin.lod_bias < mmi.lod_bias, "%s: its shadow is drawn lighter" % what)
	check(ModelLod.has_levels(twin.multimesh.mesh), "%s has lighter versions for its shadow to use" % what)


func test_each_track_casts_through_a_lighter_twin() -> void:
	for kind: String in ["tank", "old_tank", "ifv"]:
		var model := VehicleModels.build(kind, 0, 3)
		add_child(model.root)
		eq(model.belts.size(), 2, "%s has two tracks" % kind)
		for belt: MultiMeshInstance3D in model.belts:
			_check_twin(belt, "%s's track" % kind)
		model.root.free()


func test_a_sandbag_wall_casts_through_a_lighter_twin() -> void:
	var wall := Structure.preview_model("sandbags", 0)
	add_child(wall)
	var seen := 0
	for mmi: MultiMeshInstance3D in wall.find_children("*", "MultiMeshInstance3D", true, false):
		if not mmi.has_meta(&"shadow_proxy"):
			_check_twin(mmi, "a sandbag wall")
			seen += 1
	check(seen > 0, "the wall is laid of bags")
	wall.free()
