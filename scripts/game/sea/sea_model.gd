class_name SeaModel
extends Node3D
## One moving part per turret, one per recoiling gun cradle. Sisters
## share the manufactured parts even when the ship carries a different fit.

const FLAG := preload("res://scripts/game/sea/ensign.gdshader")
var ship: SeaShip
var art: SeaExterior
var paint: SeaPaint
var material := ShaderMaterial.new()
var mount_nodes: Array[Node3D] = []
var barrels: Array[MeshInstance3D] = []
var recoil := PackedFloat32Array()
var aa: Array[SeaSpec.Mount] = []
var outlets := PackedVector3Array()
var detailed := Node3D.new()
var roof_gear: Array[MeshInstance3D] = []
var directors: Dictionary[MeshInstance3D,int] = {}
var radars: Dictionary[MeshInstance3D,Vector2] = {}
var bare := Node3D.new()
var cutaway: Node3D
var steel: ShaderMaterial
var mask := 0
var flag: MeshInstance3D
var wear := 0.0


func _init(s: SeaShip, moored := false, finish := SeaPaint.STANDARD) -> void:
	ship = s
	var spec := s.spec
	art = SeaExterior.for_ship(spec,finish,moored)
	add_child(bare)
	bare.add_child(detailed)
	aa = SeaOrdnance.stations(spec)
	for port: Array in art.plan.funnels:
		outlets.append(SeaLayout.vec(port))
	var colors: Array = SeaColors.FLAGS[spec.navy]
	var peak := Transform3D(Basis.IDENTITY,SeaLayout.vec(spec.layout.flag))
	var height := clampf(spec.length*.011,1.45,2.86)
	if moored:
		peak = SeaFittings.staff(spec.hull(),art.plan,1)
		_ensign(detailed,SeaFittings.staff(spec.hull(),art.plan,-1),colors[2],height*.54)
	flag = _ensign(bare,peak,colors[1],height)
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
			SeaMesh.mount(pivot,art.parts[m.housing()],material)
			cradle = SeaMesh.mount(pivot,art.parts[m.model+"/tubes"],material)
			cradle.position = m.cradle()
		barrels.append(cradle)
	art.equip(self,moored)
	repaint(finish)
	recoil.resize(mount_nodes.size())
	transform = ship.pose


## Keep the meshes, camera and live poses. A fresh material also clears
## the previous pattern's deck, boot stripe and numbers on both renderers.
func repaint(key: String) -> void:
	if paint and paint.key == key:
		return
	var s := ship.spec
	if not art.finishes.has(key):
		art.finishes[key] = SeaPaint.new(s.id,key)
	var previous := material
	if paint:
		material = ShaderMaterial.new()
		material.set_shader_parameter("damage",wear)
	paint = art.finishes[key]
	paint.dress(material,s)
	if previous != material:
		for part: GeometryInstance3D in bare.find_children("*","GeometryInstance3D",true,false):
			if Mats.base_of(part.material_override) == previous:
				Mats.set_material(part,material)
	for i: int in mount_nodes.size():
		for part: MeshInstance3D in mount_nodes[i].get_children():
			if Mats.base_of(part.material_override) == material:
				paint.register_mount(part,s.mounts[i],part == barrels[i])
	if paint.pattern:
		for part: MeshInstance3D in directors:
			var p := part.position
			Mats.set_inst(part,&"stowed",Vector4(p.x,p.y,p.z,s.mounts[directors[part]].rest))
		for part: MeshInstance3D in radars:
			var p := part.position
			Mats.set_inst(part,&"stowed",Vector4(p.x,p.y,p.z,radars[part].x))


func _ensign(parent: Node3D, peak: Transform3D, cell: int, h: float) -> MeshInstance3D:
	var cloth := ShaderMaterial.new()
	cloth.shader = FLAG
	cloth.set_shader_parameter("ensign",SeaColors.CLOTH)
	cloth.set_shader_parameter("tile",Vector2(cell%4,cell/4))
	var w := h*float(SeaColors.ASPECT[cell])
	cloth.set_shader_parameter("span",Vector2(w,h))
	var mesh := QuadMesh.new()
	mesh.size = Vector2(w,h)
	mesh.center_offset = Vector3(w,-h,0)*.5
	mesh.subdivide_width = 32
	mesh.subdivide_depth = 6
	var fabric := SeaMesh.mount(parent,mesh,cloth)
	fabric.transform = peak.rotated_local(Vector3.UP,-1.10)
	fabric.extra_cull_margin = w*.18
	return fabric


func animate(dt: float, pose: Transform3D, time: float, distance: float) -> void:
	transform = pose
	var spec := ship.spec
	# Each moving turret carries its own light weapons and fittings.
	# Match the fixed ones even when the sight magnifies a distant ship.
	var close := distance < spec.length * 10
	if close != detailed.visible:
		detailed.visible = close
		for gear: MeshInstance3D in roof_gear:
			gear.visible = close
	var damage := 1.0 - ship.hp / spec.hp
	if wear != damage:
		wear = damage
		Mats.set_shared(material,&"damage",damage)
	if ship.sunk_at >= 0.0:
		var fall := clampf((time - ship.sunk_at) / 43.0, 0.0, 1.0)
		rotate_object_local(Vector3.BACK, fall * 1.4)
		rotate_object_local(Vector3.RIGHT, -0.46 * sin(fall * PI))
		position.y -= spec.beam * 2.0 * fall * fall
		return
	if close:
		for station: MeshInstance3D in directors:
			station.rotation.y = ship.train[directors[station]]
		for antenna: MeshInstance3D in radars:
			var sweep := radars[antenna]
			if sweep.y > 0.0:
				antenna.rotation.y = fposmod(sweep.x+ship.index*1.177-time*sweep.y,TAU)
	for i: int in mount_nodes.size():
		var m := spec.mounts[i]
		var pivot := mount_nodes[i]
		pivot.visible = not spec.mounts[i].hidden and (i < spec.main_count or distance < spec.length * 19)
		if not pivot.visible:
			continue
		pivot.rotation.y = ship.train[i]
		if m.type == SeaSpec.Battery.TORPEDO:
			barrels[i].visible = ship.loads[i] <= 0.0
		elif barrels[i]:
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
		steel = null
	bare.visible = layers == 0
	if layers == 0:
		return
	cutaway = Node3D.new()
	add_child(cutaway)
	var batch := SeaMesh.new()
	var spec := ship.spec
	for plate: SeaArmor.Plate in spec.hull().fixed:
		if plate.group & layers and (plate.mm > 0 or plate.tag == ""):
			batch.face(plate.v, SeaColors.plate(plate), plate.normal if plate.tag != "" else plate.v[0],plate.group,plate.mm)
	if layers & SeaArmor.HULL:
		SeaFittings._fair(batch,spec.hull(),false)
	if layers & SeaArmor.GUNS:
		for i: int in mount_nodes.size():
			for plate: SeaArmor.Plate in spec.hull().turrets[i]:
				if plate.mm == 0:
					continue
				var points := mount_nodes[i].transform * plate.v
				var normal := mount_nodes[i].basis * plate.normal if plate.tag != "" else points[0] - mount_nodes[i].position
				batch.face(points, SeaColors.armor(plate.mm), normal,plate.group,plate.mm)
			if show_tubes and barrels[i] and not spec.hull().turrets[i].is_empty():
				var tubes := SeaMesh.mount(cutaway, barrels[i].mesh, material)
				tubes.transform = mount_nodes[i].transform * barrels[i].transform
				paint.register_mount(tubes,spec.mounts[i],true)
	if not batch.indices.is_empty():
		steel = ShaderMaterial.new()
		steel.shader = preload("res://scripts/game/sea/armor.gdshader")
		SeaMesh.mount(cutaway, batch.build(), steel)
