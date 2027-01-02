class_name SeaSection
extends Control
## A transverse cut through the combat surfaces, looking forward.
## Drag on the plan to move through the ship. No second armor diagram.

const GRAY := Color("a6c3d2")
const COLUMN := 225.0
var ship: SeaShip
var fraction := 0.0
var bow := -0.5
var stern := 0.5
var lines: Dictionary[String, PackedVector2Array] = {}
var plates: Dictionary[String, SeaArmor.Plate] = {}
var dragging := false


func _ready() -> void:
	mouse_exited.connect(queue_redraw)
	resized.connect(queue_redraw)


func select_hull(s: SeaShip) -> void:
	ship = s
	var bounds := s.spec.hull().extents
	bow = bounds.position.z / s.spec.length if bounds.size.z > 0 else -0.5
	stern = bounds.end.z / s.spec.length if bounds.size.z > 0 else 0.5
	fraction = clampf(fraction, bow+0.001, stern-0.001)
	_section()


func _section() -> void:
	lines.clear()
	plates.clear()
	var shape := ship.spec.hull()
	var z := fraction * ship.spec.length
	for plate: SeaArmor.Plate in shape.fixed:
		_intersect(plate, plate.v, z)
	for i: int in ship.spec.mounts.size():
		var frame := Transform3D(Basis(Vector3.UP, ship.train[i]), ship.spec.mounts[i].pos)
		for plate: SeaArmor.Plate in shape.turrets[i]:
			_intersect(plate, frame * plate.v, z)
	queue_redraw()


## Half-open intervals count a vertex shared by two edges only once.
func _intersect(plate: SeaArmor.Plate, corners: PackedVector3Array, z: float) -> void:
	if plate.mm == 0 and plate.tag != "":
		return
	var segment := PackedVector2Array()
	var a := corners[-1]
	for b: Vector3 in corners:
		if (a.z <= z and z < b.z) or (b.z <= z and z < a.z):
			var v := a.lerp(b, (z - a.z) / (b.z - a.z))
			segment.append(Vector2(v.x, -v.y))
		a = b
	if segment.size() != 2 or segment[0].is_equal_approx(segment[1]):
		return
	var key := "%s/%d" % [plate.title, plate.mm]
	if not lines.has(key):
		lines[key] = PackedVector2Array()
		plates[key] = plate
	lines[key].append_array(segment)


func _gui_input(e: InputEvent) -> void:
	var span := size.x - COLUMN - 48.0
	if e is InputEventMouseButton:
		var button := e as InputEventMouseButton
		if button.button_index == MOUSE_BUTTON_LEFT:
			dragging = button.pressed and button.position.y < 100 and button.position.x < span + 30
		if button.pressed and button.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
			fraction = clampf(fraction + (-button.factor if button.button_index == MOUSE_BUTTON_WHEEL_UP else button.factor) / ship.spec.length, bow+0.001, stern-0.001)
			_section()
	if e is InputEventPanGesture:
		fraction = clampf(fraction + e.delta.y / ship.spec.length,bow+0.001,stern-0.001)
		_section()
	if dragging and e is InputEventMouse:
		fraction = lerpf(bow,stern,clampf(((e as InputEventMouse).position.x-16)/span, 0.001, 0.999))
		_section()
	queue_redraw()


func _plan(span: float) -> void:
	var s := ship.spec
	var scale_x := span / (stern - bow)
	var mid := Vector2(16 - bow * scale_x, 51)
	var mark := mid.x + fraction * scale_x
	var outline := PackedVector2Array()
	for side: int in [-1, 1]:
		for i: int in 101:
			var pct := lerpf(bow,stern,0.01*(i if side < 0 else 100-i))
			outline.append(mid + Vector2(scale_x * pct, side * s.half_width(pct * s.length) * 41 / s.beam))
	draw_colored_polygon(outline, Color("304954"))
	outline.append(outline[0])
	draw_polyline(outline, GRAY, 1.0, true)
	for i: int in s.main_count:
		var m := s.mounts[i]
		var centre := mid + Vector2(scale_x*m.pos.z/s.length,-41*m.pos.x/s.beam)
		var frame := Basis(Vector3.UP,ship.train[i])
		for j: int in m.barrels:
			var root := frame * m.trunnion(j)
			var muzzle := frame * m.tip(j,ship.raise_gun[i])
			draw_line(centre+Vector2(scale_x*root.z/s.length,-41*root.x/s.beam),
				centre+Vector2(scale_x*muzzle.z/s.length,-41*muzzle.x/s.beam),GRAY,1.0,true)
		var house := PackedVector2Array()
		for plate: SeaArmor.Plate in s.hull().turrets[i]:
			for v: Vector3 in plate.v:
				var p := frame * v
				house.append(centre+Vector2(scale_x*p.z/s.length,-41*p.x/s.beam))
		if house.size() >= 3:
			house = Geometry2D.convex_hull(house)
			draw_polyline(house,UiKit.TEXT,1.25,true)
		else:
			draw_rect(Rect2(centre-Vector2(4,3),Vector2(8,6)),UiKit.TEXT,false,1.0)
	draw_line(Vector2(mark,24),Vector2(mark,80),UiKit.ACCENT,2)
	draw_circle(Vector2(mark,80),5,UiKit.ACCENT, true, -1, true)
	UiKit.caps_at(self, Vector2(16,18), "Bow", 13, GRAY)
	UiKit.caps_at(self, Vector2(span-24,18), "Stern", 13, GRAY)
	UiKit.text(self, Vector2(16,18), "%.1f m aft of bow" % ((fraction - bow) * s.length), 15, UiKit.ACCENT, 650, HORIZONTAL_ALIGNMENT_CENTER, span)


func _draw() -> void:
	if ship == null:
		return
	var s := ship.spec
	var span := size.x - COLUMN - 48.0
	draw_rect(Rect2(Vector2.ZERO, size), Color("0a1923"))
	_plan(span)
	if lines.is_empty():
		UiKit.text(self,Vector2(16,123),"No rated plates at this cut.",14,GRAY)
		return
	var top := s.freeboard + 2.0
	for line: PackedVector2Array in lines.values():
		for v: Vector2 in line:
			top = maxf(top, -v.y)
	var ppm := minf((span - 125) / s.beam, (size.y - 128) / (s.draft + top))
	var origin := Vector2(span * 0.5 + 16, (size.y + 94 + (top - s.draft) * ppm) * 0.5)
	draw_rect(Rect2(2,origin.y,span + 29,size.y - origin.y - 2), Color("102835"))
	for metres: int in range(-15, 51, 5):
		var level := origin.y - metres * ppm
		if level < 100 or level > size.y - 9:
			continue
		var c := UiKit.INTEL if metres == 0 else GRAY
		UiKit.text(self,Vector2(14,level+4),"%d m" % metres,12,c)
		draw_dashed_line(Vector2(58,level),Vector2(span+10,level),Color(c,0.6 if metres == 0 else 0.12))
	var right := size.x - COLUMN
	UiKit.caps_at(self,Vector2(right,20), "Looking forward  ·  mm", 14, UiKit.ACCENT)
	var dy := minf(25,(size.y-39) / lines.size())
	var mouse := get_local_mouse_position()
	var hover := ""
	var nearest := 8.0
	var y := 32.0
	var mapping := Transform2D(Vector2(ppm,0),Vector2(0,ppm),origin)
	for key: String in lines:
		var points := mapping * lines[key]
		draw_multiline(points, SeaColors.plate(plates[key]), 2.8, true)
		if mouse.x >= right:
			if y <= mouse.y and mouse.y < y + dy:
				hover = key
		else:
			for j: int in range(0,points.size(),2):
				var d := mouse.distance_to(Geometry2D.get_closest_point_to_segment(mouse,points[j],points[j+1]))
				if d < nearest:
					nearest = d
					hover = key
		y += dy
	y = 32
	for key: String in plates:
		var plate := plates[key]
		if key == hover:
			draw_rect(Rect2(right-9,y,COLUMN,dy), Color("224556"))
			draw_multiline(mapping * lines[key], Color.WHITE, 3.6, true)
		var tint := SeaColors.plate(plate)
		draw_rect(Rect2(right,y+dy*0.5-4,8,8),tint)
		var at := Vector2(right + 16, y + dy * 0.5 + 5)
		var fs := clampi(int(dy-2),11,14)
		UiKit.text(self,at,plate.title,fs,UiKit.TEXT)
		if plate.mm > 0:
			UiKit.text_f(self,UiKit.mono(550),at,str(plate.mm),fs,tint,HORIZONTAL_ALIGNMENT_RIGHT,COLUMN - 35)
		y += dy
