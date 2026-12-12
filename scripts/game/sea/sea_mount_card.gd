class_name SeaMountCard
extends Control
## A stable place to examine the fitted weapon without covering the ship.
## The comparison uses the same card horizontally under its paired views.

var display: SeaInspection
var window := SubViewport.new()
var cam := Camera3D.new()
var gun: Node3D
var current: SeaSpec.Mount
var bounds := AABB()
var orbit := SeaOrbit.new()
var pin: Button
var arrows := HBoxContainer.new()
var area := Rect2()


func _ready() -> void:
	window.own_world_3d = true
	window.gui_disable_input = true
	window.render_target_update_mode = SubViewport.UPDATE_DISABLED
	window.msaa_3d = Viewport.MSAA_4X
	add_child(window)
	window.add_child(cam)
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.environment = Environment.new()
	cam.environment.background_mode = Environment.BG_COLOR
	cam.environment.background_color = Color("163040")
	SeaInspection.light(window,cam.environment)
	orbit.floor_angle = -0.55
	add_child(arrows)
	for pair: Array in [["‹",-1],["›",1]]:
		var b := SeaPort._button(arrows,pair[0],_cycle.bind(pair[1]),38)
		b.add_theme_font_size_override("font_size",18)
		b.tooltip_text = "Previous mount" if pair[1]<0 else "Next mount"
	pin = SeaPort._button(arrows,"Pin",_pin,70)
	pin.tooltip_text = "Keep this weapon selected while inspecting the ship"
	mouse_force_pass_scroll_events = false
	resized.connect(_fit)


func _fit() -> void:
	if size.x < 1 or not pin:
		return
	var wide := size.x > 500
	area = Rect2(0,0,252,size.y) if wide else Rect2(0,45,size.x,130)
	arrows.position = Vector2(size.x-arrows.get_combined_minimum_size().x,5)
	window.size = Vector2i(area.size*clampf(get_viewport().get_stretch_transform().y.y,1.7,3.0))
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
		if display.parts[sites[i]].visible:
			display.select(sites[i])
			display.pinned = true
			break


func _pin() -> void:
	display.pinned = not display.pinned
	display.select(current if display.pinned else null)


func _show(m: SeaSpec.Mount) -> void:
	if not m or m == current:
		return
	var keep_angle := current and current.model == m.model and current.mm == m.mm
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
		var box := part.transform * part.get_aabb()
		bounds = box if gun.get_child_count() == 1 else bounds.merge(box)
	if not keep_angle:
		orbit.preset(Vector2(-2.24,0.36),true)
	tooltip_text = ("Drag to rotate · Scroll to zoom · Double-click to reset\n" + m.model + "\n" + m.source_note).strip_edges()
	_pose()


func _pose() -> void:
	if not current or not area.has_area():
		return
	cam.look_at_from_position(bounds.get_center()+60*orbit.direction(),bounds.get_center())
	var view := cam.transform.affine_inverse()*bounds
	cam.size = maxf(0.1,maxf(view.size.y,view.size.x*area.size.y/area.size.x)*1.08*orbit.zoom)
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
	if orbit.step(dt,UiMotion.reduced()):
		_pose()


func _gui_input(e: InputEvent) -> void:
	if not (e is InputEventMouse or e is InputEventGesture):
		return
	if not area.has_point(e.position) and not orbit.drag:
		return
	if e is InputEventMouseButton and e.double_click and e.pressed:
		orbit.preset(Vector2(-2.24,0.36))
		return
	orbit.input(e,cam,0,func() -> Vector3: return Vector3.ZERO)
	orbit.scale_to = clampf(orbit.scale_to,0.4,1.65)


func _draw() -> void:
	if not current:
		return
	var m := current
	var wide := size.x > 500
	var x := area.end.x+22 if wide else 0.0
	var y := 55.0 if wide else area.end.y+23.0
	var tint := SeaInspection.hue(m.type)
	UiKit.caps_at(self,Vector2(x,28),SeaPort._battery_type(m),15,tint,false)
	draw_texture_rect(window.get_texture(),area,false)
	draw_rect(area,UiKit.RULE2,false,1.0)
	if m.hidden:
		UiKit.text(self,area.position+Vector2(15,67),"Fixed tube · no exterior model",14,UiKit.TEXT)
	UiKit.mono_at(self,Vector2(x,y),"%d × %s mm" % [m.barrels,String.num(m.mm,2)],16,UiKit.TEXT,false)
	UiKit.text_f(self,UiKit.mono(500),Vector2(x,y),m.station,13,tint,HORIZONTAL_ALIGNMENT_RIGHT,size.x-x,false)
	var details := "Light AA   ·   visual only"
	if m.type != SeaSpec.Battery.AA:
		details = "%d°–%d° off bow    ·    %s s reload" % [roundi(rad_to_deg(m.low)),roundi(rad_to_deg(m.high)),String.num(m.reload,2)]
	UiKit.text(self,Vector2(x,y+22),details,14,UiKit.TEXT)
	var note := m.source_note if m.source_note else m.model.trim_prefix(m.model.get_slice("_",0)+"_").replace("_"," ")
	if not note:
		note = "Illustrated mount"
	UiKit.text_f(self,UiKit.font(500),Vector2(x,y+42),note,13,SeaPort.GRAY,HORIZONTAL_ALIGNMENT_LEFT,size.x-x,false)
	UiKit.mono_at(self,Vector2(x,y+64),"X %.4f  Y %.4f  Z %.4f m" % [m.pos.x,m.pos.y,m.pos.z],12,SeaPort.GRAY,false)
