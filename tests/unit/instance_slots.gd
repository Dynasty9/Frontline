extends UnitTest
## Instance uniforms share one list of slots on each object, numbered by the
## engine in the order a shader declares them. Two shaders on one object (a
## merged block of scenery, a man and his kit) that give a name different
## slots make the engine warn for every such object, which in a battle was
## dozens of slow log lines a second, and draw one of them with the other's
## value. Mats.INSTANCE_SLOTS is the agreed numbering.


## name -> slot, as the engine numbers a shader's instance uniforms: in order,
## unless pinned with instance_index(N).
func _slots(src: String) -> Dictionary:
	var out := {}
	var next := 0
	var re := RegEx.create_from_string("^\\s*instance uniform \\w+ (\\w+)([^=;]*)")
	var pin := RegEx.create_from_string("instance_index\\((\\d+)\\)")
	for line in src.split("\n"):
		var m := re.search(line)
		if m == null:
			continue
		var p := pin.search(m.get_string(2))
		if p != null:
			out[m.get_string(1)] = int(p.get_string(1))
		else:
			out[m.get_string(1)] = next
			next += 1
	return out


func test_shared_names_keep_their_slots() -> void:
	var sources := {
		"surface": Mats.SURFACE_SHADER,
		"man": Mats.man_shader(Mats.SURFACE_SHADER),
		"foliage": Mats.FOLIAGE_SHADER,
		"wire mesh": Mats.WIRE_MESH_SHADER,
		"netting": Mats.NETTING_SHADER,
		"camo": Mats.man_shader(Camo.SWAT_SHADER.replace("// CAMO", Camo.GLSL)),
		"snow cap": SnowRoof.CAP_SHADER,
	}
	for what in sources:
		var slots := _slots(sources[what])
		var used := {}
		for name in slots:
			if Mats.INSTANCE_SLOTS.has(name):
				eq(slots[name], Mats.INSTANCE_SLOTS[name], "%s shader: %s's slot" % [what, name])
			check(not used.has(slots[name]), "%s shader: slot %d used once" % [what, slots[name]])
			used[slots[name]] = true
	eq(_slots(Mats.SURFACE_SHADER).get("tint", -1), 0, "the surface shader's tint")


func test_the_browser_drops_the_slot_pins() -> void:
	var was := Mats.per_material
	Mats.per_material = true
	var src := Mats.code(Mats.NETTING_SHADER) + Mats.code(SnowRoof.CAP_SHADER)
	Mats.per_material = was
	check(not src.contains("instance_index"), "no slot pins on plain uniforms")
	check(src.contains("uniform vec4 net_b : source_color = "), "the netting's colour keeps its hint")
	check(src.contains("uniform vec4 snow_k = "), "the snow cap's carry is a plain uniform")
