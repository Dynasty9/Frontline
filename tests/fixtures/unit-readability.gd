extends Node
## Units read against the ground from the command height (Mats.UNIT_LIFT_GLSL):
## who gets the units' materials and who doesn't. A soldier's surfaces are a
## man's (lit round, as one body), a side's tank's are a vehicle's (lit by its
## plates) down to its distant mesh, and a wreck, a burnt hulk and a vehicle
## nobody owns keep the scenery's. Building one leaves the flag as it was,
## and the shaders drawn only on men carry the term themselves.

var failures := 0


func _ready() -> void:
	call_deferred("check")


func _fail(what: String) -> void:
	failures += 1
	print("UNIT_READABILITY FAIL ", what)


func check() -> void:
	_check_soldier()
	_check_vehicles()
	_check_shaders()
	if failures == 0:
		print("UNIT_READABILITY passed: soldiers, vehicles, wrecks, distant meshes, shaders")
	else:
		print("UNIT_READABILITY failures=%d" % failures)
	get_tree().quit()


## [surface-shader materials of a unit, of anything else] under root, and the
## distant meshes' overrides.
func _survey(root: Node) -> Dictionary:
	var out := {"man": 0, "vehicle": 0, "scenery": 0, "far": []}
	var surface := Mats.shader()
	for n in root.find_children("*", "GeometryInstance3D", true, false):
		var gi := n as GeometryInstance3D
		var mats: Array = []
		if gi.material_override:
			mats.append(gi.material_override)
		var mi := gi as MeshInstance3D
		if mi and mi.mesh:
			for si in mi.mesh.get_surface_count():
				var m := mi.get_active_material(si)
				if m:
					mats.append(m)
		for m: Material in mats:
			var b := Mats.base_of(m) as ShaderMaterial
			if b == null:
				continue
			if b.shader == Mats.distant_material().shader and gi.material_override == m:
				(out.far as Array).append(m)
				continue
			if b.shader != surface:
				continue
			if not Mats.is_unit(b):
				out.scenery += 1
			elif Mats.unit_param(b, &"unit_round") > 0.0:
				out.man += 1
			else:
				out.vehicle += 1
	return out


func _check_soldier() -> void:
	var model := SoldierModel.new()
	add_child(model)
	model.build("mg_gunner", 0, 11)
	if Mats.for_unit != Mats.UNIT_NONE:
		_fail("building a soldier left Mats.for_unit at %d" % Mats.for_unit)
	var s := _survey(model)
	if int(s.man) == 0:
		_fail("a soldier has no man's surfaces")
	if int(s.vehicle) + int(s.scenery) > 0:
		_fail("a soldier has %d vehicle and %d scenery surfaces" % [s.vehicle, s.scenery])
	model.queue_free()


func _check_vehicles() -> void:
	# [what, team, burnt, wreck, a unit]
	for case: Array in [["a side's tank", 0, false, false, true], ["a burnt hulk", 0, true, false, false], ["a wreck", 1, false, true, false], ["a tank nobody owns", -1, false, false, false]]:
		var k := VehicleModels.build("tank", int(case[1]), 7, bool(case[2]), bool(case[3]))
		if Mats.for_unit != Mats.UNIT_NONE:
			_fail("building %s left Mats.for_unit at %d" % [case[0], Mats.for_unit])
		var s := _survey(k.root)
		if bool(case[4]):
			if int(s.vehicle) == 0 or int(s.scenery) > 0 or int(s.man) > 0:
				_fail("%s: %d vehicle, %d scenery, %d man surfaces" % [case[0], s.vehicle, s.scenery, s.man])
			for far: Material in s.far:
				if far != Mats.distant_unit_material(Mats.UNIT_VEHICLE):
					_fail("%s: its distant mesh isn't drawn as a unit's" % case[0])
		else:
			if int(s.vehicle) + int(s.man) > 0:
				_fail("%s takes a unit's surfaces (%d)" % [case[0], int(s.vehicle) + int(s.man)])
			if not (s.far as Array).is_empty():
				_fail("%s: its distant mesh is drawn as a unit's" % case[0])
		k.root.free()


func _check_shaders() -> void:
	var man := Mats.distant_unit_material(Mats.UNIT_MAN)
	var vehicle := Mats.distant_unit_material(Mats.UNIT_VEHICLE)
	if man == vehicle or Mats.unit_param(man, &"unit_round") <= 0.0 or Mats.unit_param(vehicle, &"unit_round") != 0.0:
		_fail("the distant materials don't tell a man from a vehicle")
	if Mats.is_unit(Mats.distant_material()):
		_fail("the scenery's distant material is lifted")
	# the shaders drawn only on men: the term is in, and on by default
	for src: String in [LightProbes.SKIN_SHADER, LightProbes.FLAT_SHADER, Camo.SWAT_SHADER]:
		var code := Mats.unit_shader(src)
		if not ("uniform float unit_lift = 1.0" in code and "uniform float unit_round = 1.0" in code and "u_edge" in code):
			_fail("a man's own shader lacks the units' term")
