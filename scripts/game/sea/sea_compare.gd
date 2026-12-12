class_name SeaCompare
extends ColorRect
## Same camera on Frontline's vessel and independently exported PC meshes.
## Client artwork is local to the installation and never a project resource.

const SOURCE := "res://build/sea/Bismarck-41"
const BLUE := Color("93bbce")
const MUTED := Color("819eac")
const ARMOR := SeaArmor.EXTERIOR | SeaArmor.INSIDE
## WoWS records the thickness band of each GLB face in COLOR_0.
## The green channel uniquely identifies each band's swatch.
const MAX_MM := [0,14,16,24,26,28,33,75,160,399,999]
const SWATCH := [204,209,210,201,193,195,171,144,115,78,47]
const QUARTER := Vector2(-1.94, 0.27)
const SIDE := Vector2(-PI * 0.5, 0.018)
const TOP := Vector2(-PI * 0.5, 1.5707)
const BISMARCK := {
	"bridge": [Vector2(-2.48,0.21),Vector3(0,20,-20),43,"Foretop, rangefinders and radar"],
	"turrets": [Vector2(-2.29,0.51),Vector3(0,9,-67),39,"Anton and Bruno    /    twin 380 mm"],
	"deck": [Vector2(-1.84,0.84),Vector3(0,10,6),44,"Boat deck, cranes and catapults"],
}

var ship: SeaShip
var detail: Dictionary
var exterior: SeaModel
var cutaway: SeaModel
var outer: Node3D
var guns: Array[Node3D] = []
var broadside := false
var views: Array[SubViewport] = []
var ink := Control.new()
var controls := HBoxContainer.new()
var points := {}
var stations := 0
var matched := 0
var total := 0
var rated := 0
var focus := ""
var orbit := SeaOrbit.new()
var panel := -1
var cursor := Vector2.INF
var mounts := false
var display: SeaInspection
var card: SeaMountCard
var isolate: Button
var inner := false
var title := ""
var failure := ""
var loading := true
static var reading := false


static func source(id: String) -> String:
	return SOURCE if id == "bismarck" else "res://build/sea/references/" + id


static func available(id := "bismarck") -> bool:
	return FileAccess.file_exists(source(id)+".glb") and (
		id != "bismarck" or FileAccess.file_exists(SOURCE+"-armor.glb"))


func _init(id := "bismarck") -> void:
	ship = SeaPort.docked(id)
	detail = presets(ship.spec)
	orbit.floor_angle = -1.55
	orbit.preset(QUARTER,true)


static func presets(s: SeaSpec) -> Dictionary:
	if s.id == "bismarck":
		return BISMARCK
	var bow := s.mounts[0].pos
	if bow.distance_to(s.mounts[1].pos) < 0.15 * s.length:
		bow = bow.lerp(s.mounts[1].pos,0.5)
	bow.z -= 0.27 * s.mounts[0].tube_length
	return {
		"bridge": [BISMARCK.bridge[0],Vector3(0,2.9*s.freeboard,s.bridge),0.17*s.length+6,"Bridge and directors"],
		"turrets": [BISMARCK.turrets[0],bow,0.16*s.length,"Forward battery"],
		"deck": [BISMARCK.deck[0],Vector3(0,1.5*s.freeboard,0.03*s.length),0.20*s.length,"Amidships"],
	}


func open(close: Callable, preset: String, background := false) -> void:
	var armor := ship.spec.id == "bismarck"
	color = Color("071620")
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(ink)
	ink.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	ink.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ink.draw.connect(_paint)
	add_child(controls)
	for view: Array in [["Quarter", QUARTER], ["Side", SIDE], ["Top", TOP]]:
		SeaPort.tab(controls, view[0], _angle.bind(view[1]), 68)
	if armor:
		SeaPort.tab(controls, "Mounts", _markers, 76)
		SeaPort.tab(controls, "Inner armor", _inside, 97)
		SeaPort.tab(controls, "Broadside", _broadside, 88)
	for view: String in detail:
		SeaPort.tab(controls, view.capitalize(), _angle.bind(detail[view][0],view), 73)
	SeaPort._button(controls, "Close", close, 78)
	controls.add_theme_constant_override("separation",2)
	get_window().focus_exited.connect(func() -> void: orbit.drag = MOUSE_BUTTON_NONE)
	resized.connect(_fit)
	mouse_exited.connect(func() -> void:
		cursor = Vector2.INF
		ink.queue_redraw())
	for i: int in (4 if armor else 2):
		_panel(i)
	exterior = SeaModel.new(ship)
	views[0].add_child(exterior)
	exterior.animate(0,Transform3D.IDENTITY,0,0)
	if armor:
		isolate = SeaPort.tab(self,"Isolate",_update,84)
		isolate.tooltip_text = "Show only the plates in both armor views"
		outer = Node3D.new()
		views[3].add_child(outer)
		cutaway = SeaModel.new(ship)
		views[2].add_child(cutaway)
		cutaway.transform = Transform3D.IDENTITY
		cutaway.inspect(ARMOR, false)
	_preset(preset)
	_read(ship.spec.id,get_tree(),_show_reference,background and not OS.has_feature("nothreads"))


## Only the GLB resources are parsed on a worker. The view stays live
## and may be closed. One read at a time bounds memory on rapid reopen.
static func _read(id: String, tree: SceneTree, apply: Callable, background: bool) -> void:
	var doc := GLTFDocument.new()
	var art := GLTFState.new()
	var plates := GLTFState.new()
	var errors: Array[Error] = [OK]
	var read_files := func() -> void:
		errors[0] = doc.append_from_file(source(id)+".glb",art)
		if errors[0] == OK and id == "bismarck":
			errors[0] = doc.append_from_file(SOURCE+"-armor.glb",plates)
	if background:
		while reading:
			await tree.process_frame
			if not apply.is_valid():
				return
		reading = true
		var task := WorkerThreadPool.add_task(read_files,false,"WoWS comparison")
		while not WorkerThreadPool.is_task_completed(task):
			await tree.process_frame
		WorkerThreadPool.wait_for_task_completion(task)
		reading = false
	else:
		read_files.call()
	if apply.is_valid():
		apply.call(doc,art,plates,errors[0])


func _show_reference(doc: GLTFDocument, art: GLTFState, plates: GLTFState, error: Error) -> void:
	if not is_inside_tree() or is_queued_for_deletion():
		return
	loading = false
	if error != OK or art.get_meshes().is_empty() or (cutaway and plates.get_meshes().is_empty()):
		failure = "Could not open the local WoWS exports for " + ship.spec.full_name() + "."
	else:
		var original := doc.generate_scene(art) as Node3D
		original.scale = 15.0 * Vector3.ONE
		views[1].add_child(original)
		# Older exports and some small parts use metallic=1 without a map.
		for mat: Material in art.get_materials():
			if mat is StandardMaterial3D:
				var surface := mat as StandardMaterial3D
				if surface.metallic_texture == null:
					surface.metallic = 0.05
				surface.cull_mode = BaseMaterial3D.CULL_DISABLED
				# The stock GLB labels radar grids opaque but keeps their alpha.
				if surface.resource_name.begins_with("GRID"):
					surface.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
					surface.alpha_scissor_threshold = 0.4
				if surface.albedo_texture == null:
					surface.albedo_color = Color("435562") if "GLASS" in surface.resource_name else Color("8d999d")
		if cutaway:
			_reference_sites(original)
			_reference_armor(plates)
			if broadside:
				for node: Node3D in guns:
					node.rotation.y = PI * 0.5
	_update()


func _preset(preset: String) -> void:
	if detail.has(preset):
		_angle(detail[preset][0],preset)
		return
	_fit()
	if not cutaway and preset not in ["side","top"]:
		return
	match preset:
		"side": _angle(SIDE)
		"top": _angle(TOP)
		"mounts": _markers()
		"inner": _inside()
		"broadside": _broadside()
		"battery":
			_broadside()
			_markers()


func _reference_sites(original: Node3D) -> void:
	var slots := {}
	for joint: Node3D in original.find_children("HP_GG*", "MeshInstance3D", true, false):
		slots[str(joint.name)] = joint
		points[str(joint.name).get_slice(" ",0)] = joint.global_position
	for m: SeaSpec.Mount in ship.spec.mounts + exterior.aa:
		var part := "%s (%s)" % [m.station,m.model]
		if not slots.has(part):
			continue
		var joint: Node3D = slots[part]
		# The exporter reflects local Z on the 105 mm meshes. The right
		# axis is unchanged and gives the mount bearing even on those nodes.
		var yaw := atan2(-joint.basis.x.z,joint.basis.x.x)
		if m.pos.distance_to(points[m.station]) < 0.001 and absf(angle_difference(m.rest,yaw)) < 0.0001:
			stations += 1
		if m.type == SeaSpec.Battery.MAIN:
			guns.append(joint)


## Compare independent tessellations in the local frame of each moving
## part. A probe in the centre of a PC face must land on a Frontline
## panel in that thickness band within 5 mm. The GLB gives bands only.
static func _corresponding(shape: SeaArmor, at: Vector3, i: int, swatch: int) -> SeaArmor.Plate:
	var groups: Array = []
	if i >= 0:
		groups.append(shape.turrets[i])
	else:
		for zone: SeaArmor.Zone in shape.zones:
			if zone.box.grow(.005).has_point(at):
				groups.append(zone.plates)
	var closest := 0.005
	var best: SeaArmor.Plate
	for group: Array in groups:
		for plate: SeaArmor.Plate in group:
			if plate.tag.is_empty() or SWATCH[MAX_MM.bsearch(plate.mm)] != swatch:
				continue
			var gap := absf(plate.normal.dot(plate.v[0]-at))
			if gap > closest:
				continue
			var a := plate.v[-1]
			var near_edge := false
			for b: Vector3 in plate.v:
				if (b-a).cross(at-a).dot(plate.normal) < 0:
					near_edge = true
					break
				a = b
			if near_edge:
				gap = INF
				a = plate.v[-1]
				for b: Vector3 in plate.v:
					gap = minf(gap,at.distance_to(Geometry3D.get_closest_point_to_segment(at,a,b)))
					a = b
			if gap <= closest:
				closest = gap
				best = plate
	return best


func _reference_armor(state: GLTFState) -> void:
	var shape := ship.spec.hull()
	var hull := SeaMesh.new()
	var core := SeaMesh.new()
	# Pre-0.48 exports leave armor vertices pointing along +Z. The bow
	# identifies the coordinate system regardless of node order.
	var scale_m := Vector3.ONE * 15
	for node: GLTFNode in state.get_nodes():
		if node.original_name == "Armor_Bow" and node.mesh >= 0:
			var bow: PackedVector3Array = state.get_meshes()[node.mesh].mesh.get_surface_arrays(0)[Mesh.ARRAY_VERTEX]
			if bow[0].z > 0:
				scale_m.z = -15
			break
	var count := 0
	for node: GLTFNode in state.get_nodes():
		if node.mesh < 0:
			continue
		var i := -1
		if "HP_GGM_" in node.original_name:
			i = node.original_name.get_slice("HP_GGM_",1).to_int() - 1
		var t := node.xform
		t.origin *= 15.0
		var expect := Transform3D.IDENTITY
		if i >= 0 and i < ship.spec.main_count:
			var gun := ship.spec.mounts[i]
			expect = Transform3D(Basis(Vector3.UP,gun.rest),gun.pos)
		var registered := t.is_equal_approx(expect)
		var turret := SeaMesh.new() if i >= 0 else null
		var mesh := state.get_meshes()[node.mesh].mesh
		var a := mesh.get_surface_arrays(0)
		var src: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
		var ids: PackedInt32Array = a[Mesh.ARRAY_INDEX]
		var color0: PackedColorArray = a[Mesh.ARRAY_COLOR]
		for j: int in range(0, ids.size(), 3):
			count += 1
			var v := PackedVector3Array()
			for k: int in 3:
				v.append(src[ids[j+k]] * scale_m)
			var opaque := color0[ids[j]].a > 0.6
			var at := (v[0]+v[1]+v[2])/3.0
			var p := _corresponding(shape,at,i,color0[ids[j]].g8) if registered else null
			if not p:
				hull.face(t * v, Color.MAGENTA, t * v[0])
				continue
			matched += 1
			if not opaque:
				continue
			rated += 1
			# Color the independently exported vertices in the same legend.
			if turret:
				turret.face(v, SeaColors.armor(p.mm), p.normal)
			else:
				var batch := core if p.group == SeaArmor.INSIDE else hull
				batch.face(t * v, SeaColors.armor(p.mm), t.basis * p.normal)
		if turret and not turret.vertices.is_empty():
			var train := SeaMesh.mount(outer, turret.build(), SeaModel.armor_material())
			train.transform = t
			guns.append(train)
	total = count
	if not hull.vertices.is_empty():
		SeaMesh.mount(outer, hull.build(), SeaModel.armor_material())
	if not core.vertices.is_empty():
		SeaMesh.mount(views[3], core.build(), SeaModel.armor_material())
	if OS.has_environment("FL_DEBUG_SEA"):
		print("BISMARCK reference  faces=%d/%d rated=%d mounts=%d/%d" % [matched,total,rated,stations,points.size()])


func _panel(i: int) -> void:
	var v := SubViewport.new()
	v.own_world_3d = true
	v.transparent_bg = i >= 2
	v.render_target_update_mode = SubViewport.UPDATE_DISABLED
	v.msaa_3d = Viewport.MSAA_4X
	v.gui_disable_input = true
	add_child(v)
	views.append(v)
	var camera := Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.near = 1.0
	camera.far = 800.0
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("173647") if i < 2 else Color("102734")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("e3edfa")
	env.ambient_light_energy = 0.56 if i < 2 else 0.68
	env.ssao_enabled = i < 2 and RenderingServer.get_current_rendering_method() == "forward_plus"
	env.ssao_radius = 1.4
	env.ssao_intensity = 1.1
	camera.environment = env
	v.add_child(camera)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-48, -116, 0)
	sun.light_color = Color("fff0d7")
	sun.light_energy = 1.65 if i < 2 else 0.66
	sun.shadow_enabled = i < 2
	sun.directional_shadow_max_distance = 510
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	sun.shadow_bias = 0.018
	v.add_child(sun)


func _rect(i: int) -> Rect2:
	var width := maxf(2.0,(size.x-58) * 0.5)
	var height := maxf(2.0,size.y-206 if focus or not cutaway else (size.y-211 - (151 if mounts else 0)) * 0.5)
	return Rect2(24+(width+10)*(i%2),123.0 if i<2 else 128.0+height,width,height)


func _fit() -> void:
	controls.position = Vector2(size.x - 24 - controls.get_combined_minimum_size().x, 23)
	if isolate:
		isolate.visible = not focus
		isolate.position = Vector2(size.x-24-isolate.size.x,size.y-76)
	if card:
		card.visible = mounts
		card.size = Vector2(616,132)
		card.position = Vector2((size.x-card.size.x)*0.5,size.y-222)
	var stretch := get_viewport().get_stretch_transform().get_scale()
	for i: int in (2 if focus else views.size()):
		views[i].size = Vector2i((_rect(i).size * stretch).round())
	_update()


func _base(i: int) -> Vector3:
	if focus:
		return detail[focus][1]
	return Vector3(0,11 if i < 2 or not isolate.button_pressed else (1 if inner else 6),-0.3)


func _process(dt: float) -> void:
	if orbit.step(dt,UiMotion.reduced()):
		_update()
	elif loading or mounts:
		ink.queue_redraw()
	if mounts:
		var view := views[0]
		display.sync(view.get_camera_3d(),view.size,view.size.y/_rect(0).size.y)
		display.hover(_pointer(0) if not orbit.drag and not orbit.moving() else Vector2.INF,_rect(0).size)


func _update() -> void:
	var dir := orbit.direction()
	var s := ship.spec
	var w := s.length*absf(sin(orbit.angles.x)) + s.beam*absf(cos(orbit.angles.x))
	var h := (s.length*absf(cos(orbit.angles.x))+s.beam*absf(sin(orbit.angles.x)))*absf(dir.y) + 58*cos(orbit.angles.y)
	for i: int in (2 if focus else views.size()):
		var v := views[i]
		var cam := v.get_camera_3d()
		cam.size = orbit.zoom * maxf((w+14) * v.size.y / v.size.x, h+4)
		var target := orbit.pan + _base(i)
		if focus:
			cam.size = orbit.zoom * float(detail[focus][2]) * maxf(1.0,float(v.size.y)/v.size.x)
		cam.look_at_from_position(target + 340 * dir, target)
		v.render_target_update_mode = SubViewport.UPDATE_ONCE
	var selected := detail.keys().find(focus) + (6 if cutaway else 3) if focus else [QUARTER,SIDE,TOP].find(orbit.goal)
	for i: int in controls.get_child_count()-1:
		var button := controls.get_child(i) as Button
		button.set_pressed_no_signal([mounts,inner,broadside][i-3] if cutaway and i >= 3 and i <= 5 else i == selected)
	ink.queue_redraw()


func _angle(view: Vector2, area := "") -> void:
	orbit.preset(view, area != focus)
	focus = area
	if focus:
		mounts = false
	_fit()


func _markers() -> void:
	mounts = not mounts
	if mounts:
		if not display:
			display = SeaInspection.new(exterior)
			add_child(display)
			card = SeaMountCard.new()
			add_child(card)
			card.use(display)
		_angle(TOP)
	else:
		_fit()


func _inside() -> void:
	if focus:
		_angle(QUARTER)
	inner = not inner
	cutaway.inspect(SeaArmor.INSIDE if inner else ARMOR, false)
	outer.visible = not inner
	_update()


func _broadside() -> void:
	broadside = not broadside
	for i: int in ship.spec.main_count:
		ship.train[i] = PI * 0.5 if broadside else ship.spec.mounts[i].rest
		exterior.mount_nodes[i].rotation.y = ship.train[i]
		cutaway.mount_nodes[i].rotation.y = ship.train[i]
	for node: Node3D in guns:
		node.rotation.y = PI * 0.5 if broadside else (PI if node.position.z > 0 else 0.0)
	if display:
		display.train()
	cutaway.inspect(cutaway.mask, false)
	_update()


func _gui_input(e: InputEvent) -> void:
	if not (e is InputEventMouse or e is InputEventGesture):
		return
	cursor = e.position
	if not orbit.drag:
		panel = -1
		for i: int in (2 if focus else views.size()):
			if _rect(i).has_point(cursor):
				panel = i
				break
	if panel >= 0:
		var r := _rect(panel)
		var cam := views[panel].get_camera_3d()
		var p := (cursor - r.position) * Vector2(views[panel].size) / r.size
		if mounts and panel < 2:
			display.click(e,cursor-r.position,r.size)
		orbit.input(e,cam,cam.size/r.size.y,func() -> Vector3:
			return cam.project_position(p,340) - _base(panel))
		var reach := Vector3(ship.spec.beam,0.24*ship.spec.length,0.54*ship.spec.length)
		orbit.pivot = (orbit.pivot + _base(panel)).clamp(-reach,reach) - _base(panel)
	ink.queue_redraw()


func _paint() -> void:
	var s := ship.spec
	UiKit.caps_at(ink,Vector2(24,29),"Sea battles   /   model comparison",13,UiKit.ACCENT)
	UiKit.text_f(ink,UiKit.cond(730,1),Vector2(23,64),"%s   /   %d" % [s.full_name().to_upper(),s.year],31,UiKit.TEXT)
	if failure != "":
		UiKit.text(ink,Vector2(24,120),failure,16,UiKit.BAD)
		return
	ink.draw_line(Vector2(24,79),Vector2(size.x-24,79),UiKit.RULE2)
	title = ""
	for i: int in (2 if focus else views.size()):
		var r := _rect(i)
		var at := r.position
		if i < 2:
			UiKit.caps_at(ink,at+Vector2(0,-14),"Frontline" if i==0 else "World of Warships",19,UiKit.TEXT)
			var version := "SEA BATTLES   /   HERITAGE" if s.id == SeaRegister.HERITAGE else "SEA BATTLES   /   TIER X"
			if i == 1:
				version = "PC 15.11    /    %s    /    %s" % ["BISMARCK ’41" if cutaway else s.layout.ship,SeaRegister.TIERS[s.tier]]
			UiKit.text_f(ink,UiKit.cond(600,1),at+Vector2(0,-15),version,13,BLUE,HORIZONTAL_ALIGNMENT_RIGHT,r.size.x-18)
		if loading and i%2 == 1:
			ink.draw_rect(r,SeaPort.INK)
			ink.draw_rect(r,UiKit.RULE2,false,1.0)
			var spin := 0.0 if UiMotion.reduced() else Time.get_ticks_msec()*0.004
			ink.draw_arc(r.get_center()-Vector2(0,15),13,spin,spin+4.7,28,UiKit.ACCENT,2,true)
			var task := "Opening WoWS exterior" if i == 1 else "Checking armor and mounts"
			UiKit.text(ink,Vector2(at.x,r.get_center().y+21),task,15,BLUE,500,HORIZONTAL_ALIGNMENT_CENTER,r.size.x)
			continue
		var overlay := i >= 2 and not isolate.button_pressed
		if overlay:
			ink.draw_texture_rect(views[i-2].get_texture(),r,false,Color(0.8,0.8,0.8))
		elif i >= 2:
			ink.draw_rect(r,Color("102734"))
		ink.draw_texture_rect(views[i].get_texture(),r,false,Color(1,1,1,0.68 if overlay else 1.0))
		ink.draw_rect(r,Color("315367"),false,1.0)
		var label := "Exterior" if i < 2 else ("Inner armor" if inner else "Armor")
		if not focus:
			UiKit.caps_at(ink,at+Vector2(14,23),label,13,BLUE)
		if mounts and i == 0:
			ink.draw_texture_rect(display.get_texture(),r,false)
	if mounts:
		_sites()
	var good := matched == total and rated == 3951 and stations == 40 and points.size() == 40
	var result := "%s / %s armor probes" % [UiKit.fmt_num(matched),UiKit.fmt_num(total)]
	var x := _rect(1).position.x
	var help := "Drag to orbit   ·   Shift-drag to pan   ·   Scroll to zoom   ·   Double-click to focus"
	if focus or not cutaway:
		result = "Original Frontline model"
		UiKit.caps_at(ink,Vector2(x,size.y-52),detail[focus][3] if focus else str(s.layout.model),15,UiKit.TEXT)
	else:
		if good:
			_surfaces()
		UiKit.caps_at(ink,Vector2(x,size.y-52),"Steel   /   mm",13,BLUE)
		x += 100
		for row: Array in [[0,"1–29"],[30,"30–74"],[75,"75–149"],[150,"150–299"],[300,"300+"]]:
			ink.draw_rect(Rect2(x,size.y-62,10,10),SeaColors.armor(row[0]))
			x += UiKit.caps_at(ink,Vector2(x+15,size.y-52),row[1],13,UiKit.TEXT) + 32
		help += "   ·   Point at armor to inspect"
	if cutaway:
		result += "    ·    %d / 40 mounts" % stations
	else:
		result += "    ·    %d fit   /   %d × %d mm" % [s.year,s.barrel_count(),s.caliber]
	if loading:
		result = "Reading the local WoWS model"
	UiKit.mono_at(ink,Vector2(24,size.y-52),result,15,BLUE if loading or not cutaway else (UiKit.GOOD if good else UiKit.BAD),false)
	UiKit.text(ink,Vector2(24,size.y-22),title if title else help,14,UiKit.ACCENT if title else BLUE)
	UiKit.text_f(ink,UiKit.font(500),Vector2(24,size.y-22),"%s   ·   WoWS model © Wargaming" % s.layout.ship,13,MUTED,HORIZONTAL_ALIGNMENT_RIGHT,size.x-48)


## Both columns have identical projections. Carry a pointer on either
## side to the matching location in the other view.
func _pointer(row: int) -> Vector2:
	for i: int in range(row,row+2):
		var r := _rect(i)
		if r.has_point(cursor):
			return cursor - r.position
	return Vector2.INF


func _sites() -> void:
	var m := display.selected
	if m:
		title = "%s     %d × %s mm     X %.4f   Y %.4f   Z %.4f m" % [m.station,m.barrels,m.mm,m.pos.x,m.pos.y,m.pos.z]
	var at := Vector2(24,card.position.y+33)
	for row: Array in [[0,"4 main"],[1,"14 secondary"],[3,"22 light AA"]]:
		ink.draw_line(at,at+Vector2(17,0),SeaInspection.hue(row[0]),2.0)
		UiKit.caps_at(ink,at+Vector2(27,5),row[1],14,UiKit.TEXT)
		at.y += 31
	at = Vector2(card.get_rect().end.x + 46,card.position.y+47)
	UiKit.text(ink,at,"Hover over a weapon or click to pin it.",14,BLUE)
	UiKit.text(ink,at+Vector2(0,24),"Drag the preview to rotate the mount.",14,BLUE)


func _surfaces() -> void:
	var cam := views[2].get_camera_3d()
	var scale_xy := Vector2(views[2].size) / _rect(2).size
	var mouse := _pointer(2)
	if mouse.is_finite() and _surface(cam,mouse,scale_xy,0):
		return
	if orbit.angles != QUARTER or orbit.zoom != 1.0 or orbit.pan != Vector3.ZERO or inner or _rect(2).size.x < 560:
		return
	# Cast real rays even for the three initial labels. Turning the guns
	# exposes a different face without changing the sample position.
	for site: Vector3 in [Vector3(-10,4,-89),Vector3(-18,-0.8,1),Vector3(-5,11,56)]:
		_surface(cam,cam.unproject_position(site)/scale_xy,scale_xy,-1 if site.y > 8 else 1)


func _surface(cam: Camera3D, q: Vector2, scale_xy: Vector2, side: int) -> bool:
	var p := q * scale_xy
	var hit := ship.spec.hull().trace(ship.spec,cam.project_ray_origin(p),cam.project_ray_normal(p),ship.train,cutaway.mask)
	if hit.is_empty():
		return false
	var plate := hit[0].plate
	if side == 0:
		title = "%s     %d mm     %s  /  layer %d" % [plate.title,plate.mm,plate.tag,plate.code >> 16]
		side = 1 if q.y < _rect(2).size.y - 100 else -1
	var label := "%s  ·  %d mm" % [plate.title,plate.mm]
	var font := UiKit.cond(640,1)
	var width := font.get_string_size(label,HORIZONTAL_ALIGNMENT_LEFT,-1,16).x + 20
	for i: int in [2,3]:
		var r := _rect(i)
		var at := q + r.position
		var end := at + Vector2(0,side*minf(62.0,0.17*r.size.y))
		var x := clampf(at.x-width*0.5,r.position.x+6,r.end.x-width-6)
		var box := Rect2(x,end.y if side > 0 else end.y-26,width,26)
		ink.draw_line(at,end,UiKit.TEXT,1.1,true)
		ink.draw_circle(at,4,SeaPort.INK,true,-1,true)
		ink.draw_circle(at,2.5,UiKit.TEXT,true,-1,true)
		ink.draw_rect(box,SeaPort.INK)
		UiKit.text_f(ink,font,box.position+Vector2(10,18),label,16,UiKit.TEXT)
	return true
