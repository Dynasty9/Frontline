class_name SeaMountCard
extends Control
## A stable place to examine the fitted weapon without covering the ship.

signal enlarge
signal locate

var display: SeaInspection
var window := SubViewport.new()
var cam := Camera3D.new()
var gun: Node3D
var current: SeaSpec.Mount
var bounds := AABB()
var orbit := SeaOrbit.new()
var pin: Button
var open: Button
var rounds: Button
var launch: Button
var slide := HSlider.new()
var salvo: Node3D
var playing := false
var travel := 0.0
var floor_mesh := MeshInstance3D.new()
var presets := HBoxContainer.new()
var arrows := HBoxContainer.new()
var area := Rect2()
var expanded := false
var slot := -1


func _ready() -> void:
	window.own_world_3d = true
	window.gui_disable_input = true
	window.render_target_update_mode = SubViewport.UPDATE_DISABLED
	window.msaa_3d = Viewport.MSAA_4X
	add_child(window)
	window.add_child(cam)
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.near = 28.0
	cam.far = 92.0
	cam.environment = Environment.new()
	cam.environment.background_mode = Environment.BG_COLOR
	cam.environment.background_color = Color("163040")
	SeaInspection.light(window,cam.environment)
	floor_mesh.mesh = PlaneMesh.new()
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://scripts/game/sea/inspection_floor.gdshader")
	floor_mesh.material_override = mat
	floor_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	window.add_child(floor_mesh)
	orbit.floor_angle = -1.18
	add_child(arrows)
	for pair: Array in [["‹",-1],["›",1]]:
		var b := SeaPort._button(arrows,pair[0],_cycle.bind(pair[1]),38)
		b.add_theme_font_size_override("font_size",18)
		b.tooltip_text = "Previous mount" if pair[1]<0 else "Next mount"
	pin = SeaPort._button(arrows,"Pin",_pin,70)
	pin.tooltip_text = "Keep this weapon selected while inspecting the ship"
	open = SeaPort._button(self,"↗",func() -> void: enlarge.emit(),34)
	open.tooltip_text = "Expand the 3D weapon view"
	open.add_theme_font_size_override("font_size",18)
	add_child(presets)
	for angle: String in ["Front","Rear","Top","Bores"]:
		SeaPort._button(presets,angle,_angle.bind(angle),72)
	rounds = SeaPort._button(presets,"Loaded",_toggle_load,92)
	rounds.tooltip_text = "Examine the open guides with or without torpedoes"
	launch = SeaPort._button(presets,"Launch",_demonstrate,88)
	launch.tooltip_text = "Watch a slow-motion launch. Drag the slider to examine the torpedoes."
	SeaPort._button(presets,"Locate on ship",func() -> void: locate.emit(),140)
	presets.hide()
	add_child(slide)
	slide.hide()
	slide.max_value = 1.0
	slide.step = 0.001
	slide.tooltip_text = "Launch progress"
	slide.value_changed.connect(func(t: float) -> void:
		playing = false
		_sample(t))
	mouse_default_cursor_shape = Control.CURSOR_MOVE
	mouse_force_pass_scroll_events = false
	resized.connect(_fit)


func move_to(parent: Control, large: bool) -> void:
	if large:
		slot = get_index()
	expanded = large
	reparent(parent,false)
	size_flags_vertical = Control.SIZE_EXPAND_FILL if large else Control.SIZE_FILL
	if not large:
		_clear_demo()
		parent.move_child(self,slot)
		_angle("Front",true)
		if current and current.type==SeaSpec.Battery.TORPEDO and not current.hidden:
			gun.get_child(1).show()
			rounds.text = "LOADED"
	presets.visible = large
	pin.visible = not large
	tooltip_text = "" if large else "Drag to rotate · Scroll to zoom · Double-click to reset"
	_fit()


func _fit() -> void:
	if size.x < 1 or not open:
		return
	area = Rect2(0,45,size.x,maxf(130.0,size.y-114.0) if expanded else 130.0)
	arrows.position = Vector2(size.x-arrows.get_combined_minimum_size().x,5)
	presets.position = Vector2(0,area.end.y+9)
	var left := presets.get_combined_minimum_size().x+18
	slide.position = Vector2(left,area.end.y+13) if size.x>left+165 else area.position+Vector2(16,9)
	slide.size = Vector2(maxf(130,size.x-left-90),22)
	open.position = area.end-Vector2(40,39)
	open.visible = not expanded and current!=null and not current.hidden
	var density := clampf(get_viewport().get_stretch_transform().y.y,1.35 if expanded else 1.95,3.0)
	window.size = Vector2i(area.size*minf(2370.0/area.size.x,density))
	_pose()


func use(source: SeaInspection) -> void:
	display = source
	var first: SeaSpec.Mount
	for m: SeaSpec.Mount in display.parts:
		if display.parts[m].visible:
			first = m
			break
	_show(display.selected if display.selected else first)
	_fit()


func _cycle(delta: int) -> void:
	var sites := display.parts.keys()
	var i := sites.find(current)
	for j: int in sites.size():
		i = posmod(i+delta,sites.size())
		if display.parts[sites[i]].visible and (not expanded or not sites[i].hidden):
			display.select(sites[i])
			display.pinned = true
			_show(sites[i])
			break


func _pin() -> void:
	display.pinned = not display.pinned
	display.select(current if display.pinned else null)


func _show(m: SeaSpec.Mount) -> void:
	if not m or m == current:
		return
	var keep_angle := current and current.model == m.model and current.mm == m.mm
	_clear_demo()
	current = m
	if gun:
		gun.hide()
		gun.queue_free()
	gun = Node3D.new()
	window.add_child(gun)
	bounds = AABB()
	var model := display.model
	for part: MeshInstance3D in display.parts[m].get_children():
		var part_view := SeaMesh.mount(gun,part.mesh,model.material)
		part_view.transform = part.transform
		model.paint.register_mount(part_view,m,part.get_index()==1)
		var box := part.transform * part.get_aabb()
		bounds = box if gun.get_child_count() == 1 else bounds.merge(box)
	floor_mesh.position = Vector3(0,bounds.position.y-.017,0)
	floor_mesh.scale = Vector3.ONE*maxf(2.0,bounds.size.length())
	rounds.visible = m.type==SeaSpec.Battery.TORPEDO and not m.hidden
	launch.visible = rounds.visible
	presets.get_child(3).visible = rounds.visible
	rounds.text = "LOADED"
	open.visible = not expanded and not m.hidden
	if not keep_angle:
		_angle("Front",true)
	tooltip_text = "" if expanded else "Drag to rotate · Scroll to zoom · Double-click to reset\n" + m.designation()
	_pose()


func _angle(view: String, immediate := false) -> void:
	var goal := Vector2(-2.31,.20 if current.type==SeaSpec.Battery.TORPEDO else .36)
	if view=="Rear":
		goal = Vector2(-.94,.39)
	elif view=="Top":
		goal = Vector2(-PI*.5,SeaOrbit.TOP)
	elif view=="Bores":
		goal = Vector2(-2.97,-.158)
	orbit.preset(goal,immediate)
	if view=="Bores":
		orbit.pivot = Vector3(0,-bounds.size.y*.18,-bounds.size.z*.31)
		orbit.scale_to = .71


func _toggle_load() -> void:
	_clear_demo()
	var body := gun.get_child(1) as MeshInstance3D
	body.visible = not body.visible
	rounds.text = "LOADED" if body.visible else "EMPTY"
	_pose()


func _clear_demo() -> void:
	if not salvo:
		return
	playing = false
	travel = 0.0
	salvo.hide()
	salvo.queue_free()
	salvo = null
	slide.hide()
	launch.text = "LAUNCH"


func _demonstrate() -> void:
	if not salvo:
		salvo = Node3D.new()
		gun.add_child(salvo)
		gun.get_child(1).hide()
		rounds.text = "RESET"
		slide.set_value_no_signal(0)
		slide.show()
		var model := display.model
		for rear: Vector3 in current.fire:
			SeaMesh.mount(salvo,model.art.parts[current.model+"/projectile"],model.material).position = rear
		_fit()
	playing = not playing
	_sample(0.0 if slide.value>=1 else slide.value)


## A scrubbed demonstration is separate from the actual loaded bank.
func _sample(t: float) -> void:
	slide.set_value_no_signal(t)
	if t>=1:
		playing = false
	launch.text = "PAUSE" if playing else ("REPLAY" if t>=1 else "PLAY")
	var last := 0.1*(current.barrels-1)
	for j: int in current.barrels:
		var torpedo := salvo.get_child(j) as MeshInstance3D
		var lag := .1*j
		var shift := (current.tube_length+.46)*smoothstep(lag,1.0-last+lag,t)
		torpedo.position = current.fire[j]+shift*Vector3.FORWARD
		if j==0:
			travel = shift
	_pose()


func _pose() -> void:
	if not current or not area.has_area():
		return
	var box := bounds
	box.position.z -= travel
	box.size.z += travel
	var center := box.get_center()+orbit.pan
	cam.look_at_from_position(center+60*orbit.direction(),center)
	var view := cam.transform.affine_inverse()*box
	cam.size = maxf(0.1,maxf(view.size.y,view.size.x*area.size.y/area.size.x)*1.08*orbit.zoom)
	floor_mesh.visible = not current.hidden and orbit.angles.y>0
	window.render_target_update_mode = SubViewport.UPDATE_ONCE
	queue_redraw()


func _process(dt: float) -> void:
	if not visible or not is_instance_valid(display):
		return
	_show(display.selected)
	var text := "UNPIN" if display.pinned else "PIN"
	if pin.text != text:
		pin.text = text
		pin.add_theme_color_override("font_color",UiKit.ACCENT if display.pinned else UiKit.TEXT)
	if playing:
		_sample(1.0 if UiMotion.reduced() else minf(1,slide.value+dt*.42))
	if orbit.step(dt,UiMotion.reduced()):
		_pose()


func _gui_input(e: InputEvent) -> void:
	if not (e is InputEventMouse or e is InputEventGesture):
		return
	if not area.has_point(e.position) and not orbit.drag:
		return
	if e is InputEventMouseButton and e.double_click and e.pressed:
		_angle("Front")
		return
	var scale_m := cam.size/area.size.y
	var off: Vector2 = (e.position-area.get_center())*scale_m
	var anchor := orbit.pan+cam.basis.x*off.x-cam.basis.y*off.y
	orbit.input(e,cam,scale_m,func() -> Vector3: return anchor)
	var limit := (bounds.size+Vector3.BACK*travel)*.55
	orbit.pivot = orbit.pivot.clamp(-limit,limit)


func _draw() -> void:
	if not current:
		return
	var m := current
	var caliber := String.num(m.mm,2).trim_suffix(".0")
	var x := 0.0
	var y := area.end.y+23.0
	var tint := SeaInspection.hue(m.type)
	draw_texture_rect(window.get_texture(),area,false)
	draw_rect(area,UiKit.RULE2,false,1.0)
	if expanded:
		var label := "%s   /   Mount %d" % [SeaPort._battery_type(m),m.number]
		UiKit.caps_at(self,Vector2(0,28),label,16,tint,false)
		var after := UiKit.caps_w(label,16)+23
		var title := "%d × %s mm    ·    %s" % [m.barrels,caliber,m.designation()]
		UiKit.text_f(self,UiKit.font(550),Vector2(after,29),title,16,UiKit.TEXT,HORIZONTAL_ALIGNMENT_LEFT,size.x-after-102,false)
		UiKit.text(self,Vector2(0,size.y-4),"Drag to rotate     ·     Scroll or pinch to zoom     ·     Shift-drag to pan     ·     Double-click to reset",14,SeaPort.GRAY)
		var zoom := "%.1f×"%(1.0/orbit.zoom)
		UiKit.text_f(self,UiKit.mono(550),Vector2(size.x-83,y+6),zoom,15,tint,HORIZONTAL_ALIGNMENT_RIGHT,82,false)
		return
	UiKit.caps_at(self,Vector2(x,28),SeaPort._battery_type(m),15,tint,false)
	if m.hidden:
		UiKit.text(self,area.position+Vector2(15,67),"Fixed tube · no exterior model",14,UiKit.TEXT)
	UiKit.mono_at(self,Vector2(x,y),"%d × %s mm" % [m.barrels,caliber],16,UiKit.TEXT,false)
	UiKit.text_f(self,UiKit.mono(500),Vector2(x,y),"Mount %d" % m.number,13,tint,HORIZONTAL_ALIGNMENT_RIGHT,size.x-x,false)
	var details := "Light AA   ·   visual only"
	if m.type != SeaSpec.Battery.AA:
		details = "%d°–%d° off bow    ·    %s s reload" % [roundi(rad_to_deg(m.low)),roundi(rad_to_deg(m.high)),String.num(m.reload,2)]
	UiKit.text(self,Vector2(x,y+22),details,14,UiKit.TEXT)
	var note := m.source_note if m.source_note else m.designation()
	UiKit.text_f(self,UiKit.font(500),Vector2(x,y+42),note,13,SeaPort.GRAY,HORIZONTAL_ALIGNMENT_LEFT,size.x-x,false)
	UiKit.mono_at(self,Vector2(x,y+64),"X %.4f  Y %.4f  Z %.4f m" % [m.pos.x,m.pos.y,m.pos.z],12,SeaPort.GRAY,false)
