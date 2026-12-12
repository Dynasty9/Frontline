class_name SeaModel
extends Node3D
## One moving part per turret, one per recoiling gun cradle. Sisters
## share the manufactured parts even when the ship carries a different fit.

const PAINT := preload("res://scripts/game/sea/ship_paint.gdshader")
const FLAG := preload("res://scripts/game/sea/ensign.gdshader")
var ship: SeaShip
var art: SeaExterior
var material := ShaderMaterial.new()
var mount_nodes: Array[Node3D] = []
var barrels: Array[MeshInstance3D] = []
var recoil := PackedFloat32Array()
var aa: Array[SeaSpec.Mount] = []
var outlets := PackedVector3Array()
var detailed := Node3D.new()
var bare := Node3D.new()
var cutaway: Node3D
var mask := 0
var flag: MeshInstance3D


func _init(s: SeaShip) -> void:
	ship = s
	var spec := s.spec
	material.shader = PAINT
	material.set_shader_parameter("grain",Mats.noise_tex())
	material.set_shader_parameter("length_m", spec.length)
	material.set_shader_parameter("freeboard", spec.freeboard)
	material.set_shader_parameter("livery", SeaColors.livery(spec))
	art = SeaExterior.for_ship(spec)
	add_child(bare)
	bare.add_child(detailed)
	aa = SeaOrdnance.stations(spec)
	for port: Array in art.plan.funnels:
		outlets.append(SeaLayout.vec(port))
	_ensign(SeaLayout.vec(spec.layout.flag))
	_numbers()
	for i: int in spec.mounts.size():
		var m := spec.mounts[i]
		var pivot := Node3D.new()
		pivot.visible = not m.hidden
		pivot.position = m.pos
		pivot.rotation.y = ship.train[i]
		mount_nodes.append(pivot)
		bare.add_child(pivot)
		var cradle: MeshInstance3D
		if not m.hidden:
			SeaMesh.mount(pivot,art.parts[m.model],material)
			if m.type != SeaSpec.Battery.TORPEDO:
				cradle = SeaMesh.mount(pivot,art.parts[m.model+"/tubes"],material)
				cradle.position = m.cradle()
		barrels.append(cradle)
	art.equip(self)
	recoil.resize(mount_nodes.size())
	transform = ship.pose


func _ensign(peak: Vector3) -> void:
	var cloth := ShaderMaterial.new()
	cloth.shader = FLAG
	cloth.set_shader_parameter("ensign", SeaColors.flag(ship.spec.navy))
	var w := 0.02 * ship.spec.length
	var mesh := QuadMesh.new()
	mesh.size = Vector2(w, w * 0.57)
	mesh.center_offset = Vector3(w * 0.5, -0.285 * w, 0)
	mesh.subdivide_width = 20
	mesh.subdivide_depth = 2
	flag = SeaMesh.mount(bare, mesh, cloth)
	flag.position = peak
	flag.rotation.y = -1.21


func _numbers() -> void:
	var spec := ship.spec
	if not SeaColors.NUMBERS.has(spec.id):
		return
	var z := spec.length * -0.38
	for side: int in [-1,1]:
		var label := Label3D.new()
		label.text = SeaColors.NUMBERS[spec.id]
		label.font_size = 48
		label.font = UiKit.cond(700, 2)
		label.modulate = SeaColors.LIGHT
		label.outline_size = 2
		label.pixel_size = 0.061 if spec.role == SeaRegister.DD else 0.04
		label.shaded = true
		label.position = Vector3(side * (spec.half_width(z) + 0.16), spec.deck_y(z) * 0.47, z)
		label.rotation.y = side * (PI * 0.5 + atan(spec.half_width(z + 1) - spec.half_width(z)))
		detailed.add_child(label)


func animate(dt: float, pose: Transform3D, time: float, distance: float) -> void:
	transform = pose
	var spec := ship.spec
	detailed.visible = distance < spec.length * 10
	var damage := 1.0 - ship.hp / spec.hp
	material.set_shader_parameter("damage",damage)
	if ship.sunk_at >= 0.0:
		var fall := clampf((time - ship.sunk_at) / 43.0, 0.0, 1.0)
		rotate_object_local(Vector3.BACK, fall * 1.4)
		rotate_object_local(Vector3.RIGHT, -0.46 * sin(fall * PI))
		position.y -= spec.beam * 2.0 * fall * fall
		return
	for i: int in mount_nodes.size():
		var m := spec.mounts[i]
		var pivot := mount_nodes[i]
		pivot.visible = not spec.mounts[i].hidden and (i < spec.main_count or distance < spec.length * 19)
		if not pivot.visible:
			continue
		pivot.rotation.y = ship.train[i]
		if barrels[i]:
			var pitch := ship.raise_gun[i] if ship.disabled[i] <= 0 else -0.03
			recoil[i] = maxf(0.0, recoil[i] - dt * 0.93)
			var stroke := m.mm * 0.0027 * recoil[i]
			barrels[i].rotation.x = pitch
			barrels[i].position = m.cradle() + barrels[i].basis.z * stroke


## Rebuild only on a change of layer. Turrets are drawn at their actual angle.
func inspect(layers: int, show_tubes := true) -> void:
	mask = layers
	if cutaway:
		cutaway.visible = false
		cutaway.queue_free()
		cutaway = null
	bare.visible = layers == 0
	if layers == 0:
		return
	cutaway = Node3D.new()
	add_child(cutaway)
	var batch := SeaMesh.new()
	var spec := ship.spec
	for plate: SeaArmor.Plate in spec.hull().fixed:
		if plate.group & layers and (plate.mm > 0 or plate.tag == ""):
			batch.face(plate.v, SeaColors.plate(plate), plate.normal if plate.tag != "" else plate.v[0])
	if layers & SeaArmor.GUNS:
		for i: int in mount_nodes.size():
			for plate: SeaArmor.Plate in spec.hull().turrets[i]:
				if plate.mm == 0:
					continue
				var points := mount_nodes[i].transform * plate.v
				var normal := mount_nodes[i].basis * plate.normal if plate.tag != "" else points[0] - mount_nodes[i].position
				batch.face(points, SeaColors.armor(plate.mm), normal)
			if show_tubes and barrels[i] and not spec.hull().turrets[i].is_empty():
				var tubes := SeaMesh.mount(cutaway, barrels[i].mesh, material)
				tubes.transform = mount_nodes[i].transform * barrels[i].transform
	if not batch.indices.is_empty():
		SeaMesh.mount(cutaway, batch.build(), armor_material())


static func armor_material() -> StandardMaterial3D:
	var paint := StandardMaterial3D.new()
	paint.vertex_color_use_as_albedo = true
	paint.vertex_color_is_srgb = true
	paint.cull_mode = BaseMaterial3D.CULL_DISABLED
	return paint
