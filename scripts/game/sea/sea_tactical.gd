class_name SeaTactical
extends Control
## Minimap and orders chart use exactly the same coastline as line of sight,
## grounding and shell collision. Concealed ships are never selectable.

var view: SeaView
var full := false
var span := 22800.0
var coasts: Array[PackedVector2Array] = []


func _ready() -> void:
	clip_contents = true
	mouse_filter = Control.MOUSE_FILTER_STOP
	mouse_default_cursor_shape = Control.CURSOR_CROSS
	for land: SeaChart.Island in view.mode.battle.chart.islands:
		var border := PackedVector2Array()
		for j: int in 64:
			var t := TAU * j / 64.0
			border.append(Vector2(cos(t),sin(t)) * land.shore(t))
		border.append(border[0])
		coasts.append(border)
	expand(false)


func expand(on: bool) -> void:
	full = on
	var window := get_viewport_rect().size
	var extent := minf(window.y - 110,window.x - 464) if full else clampf(window.y*0.277,165,270)
	size = Vector2.ONE * extent
	position = (window - size) * 0.5 + Vector2.DOWN * 18 if full else window - size - Vector2(15,14)
	tooltip_text = "" if full else "Click to expand the tactical chart"
	queue_redraw()


func to_chart(pos: Vector3) -> Vector2:
	return size * 0.5 + Vector2(pos.x,pos.z) * size.x / span


func to_sea(p: Vector2) -> Vector3:
	var q := (p - size * 0.5) * span / size.x
	return Vector3(q.x,0,q.y)


func _gui_input(e: InputEvent) -> void:
	if not e is InputEventMouseButton or not e.pressed:
		return
	accept_event()
	if not full and e.button_index == MOUSE_BUTTON_LEFT:
		expand(true)
		return
	var goal := to_sea(e.position)
	if e.button_index == MOUSE_BUTTON_RIGHT:
		var op := SeaBattle.Cmd.APPEND if e.shift_pressed else SeaBattle.Cmd.MOVE
		if view.order(op,goal):
			view.note("Crew steering to waypoint")
		else:
			view.note("Choose open water and an available ally")
	elif e.button_index == MOUSE_BUTTON_LEFT:
		if e.alt_pressed and view.driving():
			view.order(SeaBattle.Cmd.AIM,goal + Vector3.UP*2.0)
			view.note("Guns laid on chart position")
			return
		var seen: SeaShip
		var nearest := 24.0
		for model: SeaModel in view.models:
			var d := to_chart(model.position).distance_to(e.position)
			if model.visible and model.ship.hp > 0 and d < nearest:
				nearest = d
				seen = model.ship
		if seen == null:
			return
		if seen.team == view.mode.side or view.mode.side < 0 or view.mode.battle.winner != SeaBattle.ONGOING:
			view.select_ship(seen.index)
			if e.double_click and view.captain():
				view.order(SeaBattle.Cmd.TAKE)
				expand(false)
		else:
			view.target(seen.index)


func team_color(team: int) -> Color:
	if team < 0:
		return UiKit.TEXT
	return UiKit.INTEL if team == maxi(0,view.mode.side) else UiKit.BAD


func _draw() -> void:
	var b := view.mode.battle
	var s := view.current()
	span = b.chart.half * 2.0 if full else 21400.0
	if not full:
		for model: SeaModel in view.models:
			if model.visible:
				span = maxf(span,2.15 * maxf(absf(model.position.x),absf(model.position.z)))
	var k := size.x / span
	draw_rect(Rect2(Vector2.ZERO,size),Color(0.025,0.104,0.144,0.97))
	_land(b.chart,k)
	for i: int in range(1,10):
		var x := i * 0.1 * size.x
		draw_line(Vector2(x,0),Vector2(x,size.y),UiKit.LINE)
		draw_line(Vector2(0,x),Vector2(size.x,x),UiKit.LINE)
		if full:
			UiKit.mono_at(self,Vector2(x+5,16),str(i),10,SeaPort.GRAY,false)
			UiKit.mono_at(self,Vector2(5,x+14),String.chr(64+i),10,SeaPort.GRAY,false)
	for screen: Vector4 in b.screens:
		draw_circle(to_chart(Vector3(screen.x,0,screen.y)),SeaBattle.SCREEN*k,UiKit.fa(UiKit.TEXT,0.32),true,-1,true)
	var center := to_chart(s.pos)
	if s.hp > 0:
		draw_arc(center,s.range_m()*k,0,TAU,144,UiKit.fa(UiKit.ACCENT,0.65),1.2,true)
		if full:
			draw_arc(center,s.spec.detect*k,0,TAU,144,UiKit.fa(UiKit.INTEL,0.35),1.0,true)
		var aim := b.guns.solution(b,s,s.selected_tubes)
		if s.selected_tubes:
			_launchers(s,aim,k)
		if s.free_aim or s.target >= 0:
			var point := to_chart(aim)
			draw_dashed_line(center,point,UiKit.fa(UiKit.ACCENT,0.74),1.2,4.0)
			draw_arc(point,4,0,TAU,18,UiKit.ACCENT,1.0,true)
	for i: int in b.chart.zones.size():
		var c := to_chart(b.chart.zones[i])
		var r := k * SeaChart.ZONE_RADIUS
		var color := team_color(b.zone_owner[i]) if not b.contested[i] else UiKit.WARN
		draw_circle(c,r,UiKit.fa(color,0.14),true,-1,true)
		draw_arc(c,r,0,TAU,48,color,1.0,true)
		if absf(b.progress[i]) > 0.005:
			draw_arc(c,r+1,-PI*0.5,TAU*absf(b.progress[i])-PI*0.5,44,team_color(0 if b.progress[i]>0 else 1),2.5,true)
		UiKit.caps_at(self,c+Vector2(-4,4),"ABC"[i],13,color)
	for r: SeaGuns.Round in b.guns.rounds:
		var source := b.ships[r.shooter]
		if r.shell or (source.team != view.mode.side and view.mode.side >= 0 and not r.visible):
			continue
		var p := to_chart(r.pos)
		draw_line(p, p - Vector2(r.velocity.x,r.velocity.z).normalized()*6.0,team_color(source.team),1.8,true)
	for model: SeaModel in view.models:
		if model.visible:
			_token(model)
	var distance_km := 5
	draw_line(Vector2(13,size.y-10),Vector2(13+distance_km*1000*k,size.y-10),SeaPort.GRAY,2.0)
	UiKit.mono_at(self,Vector2(13,size.y-14),"%d km" % distance_km,10,SeaPort.GRAY)
	draw_rect(Rect2(Vector2.ONE,size-2.0*Vector2.ONE),UiKit.RULE2,false,1.0)


func _launchers(s: SeaShip, aim: Vector3, k: float) -> void:
	var radius := clampf(s.range_m()*k*.43,23,size.x*.17)
	var ranges := {}
	for i: int in s.battery():
		var bank := s.spec.mounts[i]
		var center := to_chart(s.pose*bank.pos)
		var color := UiKit.GOOD if s.ready(i) else UiKit.INTEL
		var zero := -.5*PI-s.yaw-bank.rest
		for sector: Vector2 in bank.sectors:
			var arc := Vector2(zero+sector.x,zero+sector.y)
			if ranges.has(arc):
				continue
			ranges[arc] = true
			draw_arc(center,radius,arc.x,arc.y,22,UiKit.fa(color,.8),2.1,true)
			for angle_rad: float in [arc.x,arc.y]:
				var edge := Vector2.from_angle(angle_rad)
				draw_line(center+edge*(radius-5),center+edge*radius,color,1.2,true)
		if not s.bearing[i]:
			continue
		for j: int in bank.barrels:
			if not full and j!=0 and j!=bank.barrels-1:
				continue
			var start := s.pose*bank.muzzle(j,s.train[i],0)
			var end := start + SeaGuns.course(s,bank,aim,j)*s.range_m()
			draw_line(to_chart(start),to_chart(end),UiKit.fa(color,.51 if full else .38),1.1,true)


func _land(chart: SeaChart, k: float) -> void:
	for i: int in chart.islands.size():
		var land := chart.islands[i]
		var pos := to_chart(land.center)
		if not Rect2(Vector2.ZERO,size).grow(k * land.radius).has_point(pos):
			continue
		var shape := Transform2D(0.0,Vector2.ONE*k,0.0,pos) * coasts[i]
		draw_colored_polygon(shape, Color("475b55"))
		draw_polyline(shape,Color("7a9181"), 1.0,true)
		if full and land.radius > 900:
			for factor: float in [0.67,0.36]:
				draw_polyline(Transform2D(0.0,Vector2.ONE*k*factor,0.0,pos) * coasts[i],UiKit.LINE,1.0,true)


func _token(model: SeaModel) -> void:
	var ship := model.ship
	var pos := to_chart(model.position)
	var mine := view.focus == ship.index
	var color := UiKit.ACCENT if mine else team_color(ship.team)
	if ship.hp <= 0:
		UiKit.mono_at(self,pos+Vector2(-3,4),"×",14,UiKit.DIM)
		return
	if mine and not ship.manual and ship.orders == SeaShip.Orders.COURSE:
		var p := pos
		var path := PackedVector3Array([ship.waypoint])
		path.append_array(ship.course)
		for waypoint: Vector3 in path:
			var q := to_chart(waypoint)
			draw_line(p,q,UiKit.ACCENT,1.55,true)
			draw_arc(q,4,0,TAU,18,UiKit.ACCENT,1.4,true)
			p = q
	var forward := Vector2.UP.rotated(-ship.yaw)
	var along := forward * (9.0 if full else 6.3)
	var side := along.orthogonal() * 0.52
	var points := PackedVector2Array([pos + along*1.22,pos+side,pos-along*0.8+side,pos-along*0.8-side,pos-side])
	draw_colored_polygon(points,color)
	if mine or view.current().target == ship.index:
		draw_arc(pos,along.length()+4.5,0,TAU,32,color,1.2,true)
	if full:
		UiKit.caps_at(self,pos+Vector2(14,5),ship.spec.title,12,color)
