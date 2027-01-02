class_name SeaHud
extends Control
## Helm and chart share targets, turret states and commands. Badges are
## clickable, with the player's current keyboard bindings as shortcuts.

const INK := SeaPort.INK
const GRAY := SeaPort.GRAY
enum Battery { READY, LOADING, TURNING, MASKED, REACH, CLOSE, DAMAGE, SEARCH }
var states := PackedByteArray()
var charged := 0
var status := ""
var hit_at := -4.0
var hit_pair := Vector2i(-1,-1)
var hit_total := 0
var hit_count := 0
var last_result := ""
var view: SeaView
var chart := SeaTactical.new()
var modal: ColorRect
var keys: Dictionary[Rect2, String] = {}
var hints: Dictionary[Rect2, String] = {}


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	theme = UiKit.theme()
	mouse_filter = Control.MOUSE_FILTER_STOP
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	chart.view = view
	add_child(chart)
	resized.connect(func() -> void: chart.expand(chart.full))


func update() -> void:
	queue_redraw()
	chart.queue_redraw()


func hit_feedback(report: Array) -> void:
	var pair := Vector2i(int(report[1]),int(report[2]))
	if hit_pair!=pair or view.mode.elapsed-hit_at>1.3:
		hit_count = 0
		hit_total = 0
		last_result = ""
		if view.driving():
			Sfx.ui("ui_tick",-13.0,1.21 if int(report[5])>0 else .89)
	hit_pair = pair
	hit_count += 1
	hit_total += int(report[5])
	if last_result!=SeaArmor.VITAL:
		last_result = str(report[4])
	hit_at = view.mode.elapsed


func _has_point(point: Vector2) -> bool:
	for box: Rect2 in keys:
		if box.has_point(point):
			return true
	return false


func _get_tooltip(point: Vector2) -> String:
	for box: Rect2 in hints:
		if box.has_point(point):
			return hints[box]
	return ""


func _gui_input(e: InputEvent) -> void:
	if not e is InputEventMouseButton or e.button_index != MOUSE_BUTTON_LEFT or not e.pressed:
		return
	for box: Rect2 in keys:
		if box.has_point(e.position):
			accept_event()
			_click(keys[box],e.shift_pressed)
			return


func _click(key: String, shift: bool) -> void:
	match key:
		"menu": pause()
		"score": result()
		"wreck": view.watch_wreck()
		"frame": view.frame_aim()
		"rate":
			view.mode.rate = 1.0 if view.mode.rate >= 4.0 else view.mode.rate * 2.0
		"hold": view.order(SeaBattle.Cmd.HOLD)
		"patrol": view.order(SeaBattle.Cmd.PATROL)
		"withdraw": view.order(SeaBattle.Cmd.WITHDRAW)
		_:
			if key.begins_with("fire"):
				view.fire(true,key.trim_prefix("fire").to_int())
			elif key.begins_with("ship"):
				var index := key.trim_prefix("ship").to_int()
				var s := view.mode.battle.ships[index]
				if s.team == view.mode.side or view.mode.side < 0 or view.ending > 0:
					view.select_ship(index)
				else:
					view.target(index)
			else:
				view.action_pressed(key,shift)


func _draw() -> void:
	keys.clear()
	hints.clear()
	if view.watching:
		_wreck()
		return
	status = readiness()
	if chart.full:
		draw_rect(Rect2(Vector2.ZERO,size),UiKit.fa(INK,0.9))
		_chart_panels()
	else:
		SeaPort.shade(self,0,size.x,0,120)
		SeaPort.shade(self,0,size.x,size.y,-192)
		if view.ending == 0:
			_contacts()
			if view.lens != SeaView.Lens.SALVO:
				_sight()
			_ship()
			_weapons()
		_reports()
	_score()
	if view.timer > 0:
		var at := Vector2(size.x*0.5, size.y-20.0 if chart.full else _instrument_y()+34)
		_center(at,view.message.to_upper(),15,UiKit.WARN)
	elif not chart.full and view.current().hp <= 0 and view.ending == 0:
		_center(Vector2(size.x*0.5,size.y*0.71),"SHIP LOST    ·    SELECT AN ALLY ON THE CHART",15,UiKit.WARN)


func _center(p: Vector2, title: String, fs: int, color: Color, face: Font = null) -> void:
	var font := UiKit.cond(650,1) if face == null else face
	UiKit.text_f(self,font,p - Vector2(360,0),title,fs,color,HORIZONTAL_ALIGNMENT_CENTER,720)


func _box(rect: Rect2, id: String, help_text: String, active := false) -> void:
	var over := rect.has_point(get_local_mouse_position()) and modal == null
	draw_rect(rect,UiKit.fa(INK,0.95 if active or over else 0.72))
	draw_rect(rect,UiKit.ACCENT if active or over else UiKit.RULE2,false,1.0)
	keys[rect] = id
	hints[rect] = help_text


func _key(p: Vector2, w: float, label: String, id: String, active := false, hint := "") -> void:
	var binding := Keys.label(id) if Keys.has(id) else ""
	_box(Rect2(p,Vector2(w,28)),id,(binding+"   "+hint).strip_edges(),active)
	_center(p+Vector2(w*0.5,19),label.to_upper(),12,UiKit.ACCENT if active else UiKit.TEXT)


func _score() -> void:
	var b := view.mode.battle
	var m := view.mode
	var x := size.x*0.5
	var small := size.x < 1100
	var title := "REPLAY" if m.replay else ("TIER X   /   SEA CONTROL" if b.fleet else "DUEL")
	if m.listening:
		title += "    /    LAN"
	UiKit.caps_at(self,Vector2(18,27),title,14,UiKit.ACCENT)
	if not m.listening and view.ending == 0:
		_key(Vector2(43 + UiKit.caps_w(title,14),10),46,"%d×" % m.rate,"rate",m.rate != 1.0,"Cycle speed    1× / 2× / 4×")
	var mine := maxi(m.side,0)
	for i: int in 2:
		var col := chart.team_color(i)
		var dir := -1 if i == mine else 1
		var p := Vector2(x + dir * (94 if b.fleet else 65),30)
		if b.fleet:
			_center(p, "%d" % b.score[i],20,col,UiKit.mono(600))
			p.x += dir * 36
		for s: SeaShip in b.ships:
			if s.team == i:
				draw_rect(Rect2(p-Vector2(8,15),Vector2(16,6)),col if s.hp>0 else UiKit.fa(col,0.23))
				p.x += dir * 19
	var clock := UiKit.clock(ceilf(SeaBattle.TIME_LIMIT-b.time))
	if b.fleet:
		for j: int in 3:
			var pos := Vector2(x + (j-1)*35,22)
			var col := UiKit.WARN if b.contested[j] else chart.team_color(b.zone_owner[j])
			var shape := PackedVector2Array([pos+Vector2.UP*15,pos+Vector2.RIGHT*15,pos+Vector2.DOWN*15,pos+Vector2.LEFT*15])
			draw_colored_polygon(shape,UiKit.fa(col,0.32) if b.zone_owner[j]>=0 else INK)
			shape.append(shape[0])
			draw_polyline(shape,col,1.3,true)
			_center(pos+Vector2.DOWN*4,"ABC"[j],12,col)
	_center(Vector2(x,57 if b.fleet else 30),clock,17,UiKit.TEXT,UiKit.mono())
	var edge := size.x-16
	var labels := [["menu","Menu"],["help","?" if small else "Help"],["log","Hits"],["tactical","Back" if chart.full else "Chart"]]
	for item: Array in labels:
		var w := 57.0 if small else 70.0
		edge -= w
		# Keep the click targets below the default FPS readout, even on the chart.
		_key(Vector2(edge,32),w,item[1],item[0],item[0]=="tactical" and chart.full)
		edge -= 4
	if view.ending > 0:
		_key(Vector2(18,45),159,_outcome()+"   ·   Results","score",true)
		if view.wreck and view.wreck.visible:
			_key(Vector2(181,45),126,"Watch sinking","wreck",false,"Orbit the last ship sunk")


static func hp_color(s: SeaShip) -> Color:
	return UiKit.INTEL if s.hp > s.spec.hp*0.45 else (UiKit.WARN if s.hp>s.spec.hp*0.21 else UiKit.BAD)


func _bar(p: Vector2, w: float, s: SeaShip, color: Color, repair := false) -> void:
	var height := 7 if repair else 4
	draw_rect(Rect2(p-Vector2.ONE,Vector2(w+2,height+2)),INK)
	if repair:
		draw_rect(Rect2(p,Vector2(w*minf(s.spec.hp,s.hp+s.recoverable)/s.spec.hp,height)),UiKit.fa(color,0.35))
	draw_rect(Rect2(p,Vector2(w*s.hp/s.spec.hp,height)),color)


func _ship() -> void:
	var s := view.current()
	var spec := s.spec
	var top := size.y-143
	var w := minf(240,size.x*0.208)
	var f := 18 if spec.title.length()<16 else 13
	UiKit.caps_at(self,Vector2(18,top-21),"%s   /   %s   /   %d   /   Tier %s" % [SeaRegister.NAVIES[spec.navy],spec.role,spec.year,SeaRegister.TIERS[spec.tier]],12,UiKit.ACCENT)
	UiKit.caps_at(self,Vector2(18,top),spec.title,f,UiKit.TEXT)
	_bar(Vector2(18,top+11),w,s,hp_color(s),true)
	UiKit.mono_at(self,Vector2(18,top+38),"%s / %s HP" % [UiKit.fmt_num(s.hp),UiKit.fmt_num(spec.hp)],13,UiKit.TEXT)
	var throttle: String = ["ASTERN","STOP","¼","½","¾","FULL"][s.throttle+1]
	UiKit.mono_at(self,Vector2(18,top+70),"%04.1f kn" % s.knots,21,UiKit.TEXT)
	UiKit.caps_at(self,Vector2(128,top+69),throttle,14,UiKit.ACCENT)
	var x := 19.0 + w*0.5
	var y := top+88.0
	draw_line(Vector2(18,y),Vector2(18+w,y),GRAY,1.0)
	for i: int in range(-2,3):
		draw_line(Vector2(x+w*i*0.25,y-4),Vector2(x+w*i*0.25,y+4),GRAY,1.0)
	var tiller := Vector2(x-s.rudder*w*0.5,y)
	draw_rect(Rect2(tiller-Vector2(3,5),Vector2(6,10)),UiKit.ACCENT)
	if view.captain():
		_key(Vector2(18,size.y-42),w*0.63,"Crew" if view.driving() else "Take helm","pilot_exit",not view.driving(),"Switch between crew and manual helm")
	if view.mode.battle.fleet or view.mode.side<0:
		_key(Vector2(23+w*0.63,size.y-42),w*0.35,"Next","sea_cycle",false,"Next ship")
	var trouble := PackedStringArray()
	if s.grounded: trouble.append("Grounded  ·  Engines astern")
	if s.engine>0: trouble.append("Engine hit")
	if s.steering>0: trouble.append("Rudder hit")
	if s.total_fire()>0: trouble.append("%d fires" % s.total_fire())
	if s.floods[0]+s.floods[1]>0: trouble.append("Flooding")
	for i: int in trouble.size():
		UiKit.caps_at(self,Vector2(18,top-43-18*i),trouble[i],14,UiKit.BAD)
	if s.spotted and s.hp>0:
		UiKit.caps_at(self,Vector2(18,top-43-18*trouble.size()),"◆   Detected",13,UiKit.WARN)


func readiness(mount := -1) -> String:
	var s := view.current()
	var b := view.mode.battle
	var dest := b.guns.solution(b,s,s.selected_tubes)
	var ids := s.battery()
	states.resize(s.spec.mounts.size())
	var best := Battery.SEARCH
	charged = 0
	var eta := INF
	var turn := INF
	for i: int in ids:
		var condition := _condition(s,i,dest)
		states[i] = condition
		if condition==Battery.READY:
			charged += 1
		if condition < best:
			best = condition
			eta = INF
		if condition==best:
			eta = minf(eta,maxf(s.loads[i],s.disabled[i]))
		if condition==Battery.MASKED and (mount<0 or mount==i):
			var m := s.spec.mounts[i]
			var wanted := SeaShip.yaw_to(s.pose.basis.transposed()*(dest-s.pose*m.pos))
			var change := m.open_arc(wanted)
			if absf(change)<absf(turn):
				turn = change
	if s.hp <= 0:
		return "Ship lost"
	if turn<INF and (mount>=0 or best==Battery.MASKED):
		return "Turn %d° %s" % [maxi(1,ceili(absf(rad_to_deg(turn)))),"port" if turn>0 else "starboard"]
	if mount in ids:
		return _condition_name(states[mount],maxf(s.loads[mount],s.disabled[mount]))
	if charged:
		if s.selected_tubes and b.chart.blocked(s.pos,dest):
			return "Land in firing lane"
		return "%d / %d ready" % [charged,ids.size()]
	return _condition_name(best,eta)


## Use the real arcs, ship roll, ballistic elevation and authoritative
## bearing bit. A masked turret and a slewing turret need different cues.
static func _condition(s: SeaShip, i: int, dest: Vector3) -> Battery:
	if s.hp<=0 or (s.target<0 and not s.free_aim):
		return Battery.SEARCH
	if s.disabled[i]>0:
		return Battery.DAMAGE
	if s.bearing[i]:
		return Battery.LOADING if s.loads[i]>0 else Battery.READY
	var m := s.spec.mounts[i]
	var delta := dest - s.pose * m.pos
	var metres := Vector2(delta.x,delta.z).length()
	if metres <= 30:
		return Battery.CLOSE
	if metres > s.range_m():
		return Battery.REACH
	var local := SeaGuns.line_of_fire(s,m,delta,metres,s.pose.basis.transposed())
	return Battery.TURNING if m.covers(SeaShip.yaw_to(local)) else Battery.MASKED


func _condition_name(state: int, wait: float) -> String:
	match state:
		Battery.READY: return "Ready"
		Battery.LOADING: return "Reloading  %.1f s" % wait
		Battery.TURNING: return "Training on target"
		Battery.MASKED: return "Turn into firing arc"
		Battery.REACH: return "Out of range"
		Battery.CLOSE: return "Too close"
		Battery.DAMAGE: return "Disabled  %.1f s" % wait
	return "Right click water to aim" if view.driving() else "No contact"


func _weapons() -> void:
	var s := view.current()
	var x := size.x*0.5
	var leader := "Replay" if view.mode.replay else ("Spectator" if view.mode.side < 0 else "Crew steering")
	if s.owner != 0 and s.owner != view.mode.peer and view.mode.side >= 0:
		leader = "Ally at helm"
	var labels := PackedStringArray()
	if not view.driving():
		labels.append(leader)
	labels.append("Torpedoes" if s.selected_tubes else s.main_shell().kind)
	labels.append(status)
	var bar_color := UiKit.GOOD if charged and status.ends_with("ready") else UiKit.WARN
	_center(Vector2(x,size.y-151),"    /    ".join(labels).to_upper(),14,bar_color)
	var strip := size.x-2.0*maxf(size.x*.208+26,chart.size.x+27)
	var ids := s.battery()
	var step := minf(61.0,strip/maxi(1,ids.size()))
	for j: int in ids.size():
		var px := x + (j - ids.size() * 0.5) * step
		_mount(Rect2(px+2,size.y-143,step-4,35),ids[j],j+1)
	var options: Array = []
	if view.driving():
		for i: int in s.spec.shells.size():
			options.append(["sea_first" if i==0 else "sea_second",s.spec.shells[i].kind,i==s.ammo and not s.selected_tubes,0.0])
		if not s.spec.torpedo.is_empty():
			options.append(["sea_tubes","Tubes",s.selected_tubes,0.0])
			if int(s.spec.torpedo[0])>1:
				options.append(["sea_spread","Narrow" if s.narrow else "Wide",s.selected_tubes,0.0])
		options.append(["pilot_missile","D. control",s.guard>0,s.control_cd])
		options.append(["sea_repair","Repair ×%d" % s.repair_left,s.healing>0,s.repair_cd])
		if s.spec.role == SeaRegister.DD:
			options.append(["pilot_smoke","Smoke ×%d" % s.smoke_left,false,s.smoke_cd])
	var w := minf(89,strip / maxf(1,options.size()))
	for i: int in options.size():
		var item: Array = options[i]
		var center := x + (i - (options.size()-1)*0.5) * w
		var name_key := String(item[0])
		var clock := "%d s" % ceili(item[3]) if item[3]>0.0 else Keys.label(name_key)
		_box(Rect2(center-w*0.5+2,size.y-98,w-4,48),name_key,tip(name_key),item[2])
		_center(Vector2(center,size.y-80),clock,12,UiKit.ACCENT if item[2] else GRAY,UiKit.mono())
		var caption := String(item[1]).to_upper()
		if w<78:
			caption = caption.replace("D. CONTROL","DCP").replace("REPAIR ×","FIX ").replace("SMOKE ×","SMK ")
		_center(Vector2(center,size.y-60),caption,11 if w<64 else 12,UiKit.TEXT)
	var following := view.lens==SeaView.Lens.SALVO
	var tools := [["pilot_zoom","Sight", view.lens==SeaView.Lens.SIGHT],["pilot_view","Return" if following else "Follow",following]]
	if view.driving():
		tools.push_front(["pilot_mark","Target",false])
		tools.push_front(["sea_fire","Launch" if s.selected_tubes else "Fire",charged>0])
		tools.append(["sea_auto","Auto",s.auto_fire])
	elif view.captain():
		_key(Vector2(x-85,size.y-89),170,"Take helm   "+Keys.label("pilot_exit"),"pilot_exit",true)
	step = minf(100,strip/tools.size())
	for i: int in tools.size():
		var entry: Array = tools[i]
		var binding := Keys.label(entry[0])
		var caption := (binding+"  " if binding.length()==1 and step>75 else "")+String(entry[1])
		_key(Vector2(x+(i-tools.size()*.5)*step+2,size.y-42),step-4,caption,entry[0],entry[2],tip(entry[0]))


func _mount(box: Rect2, i: int, number: int) -> void:
	var s := view.current()
	var m := s.spec.mounts[i]
	var state := int(states[i])
	var wait := maxf(s.loads[i],s.disabled[i])
	var tint := UiKit.GOOD if state==Battery.READY else GRAY
	if s.disabled[i]>0:
		tint = UiKit.BAD
	elif s.loads[i]>0:
		tint = UiKit.ACCENT
	elif state==Battery.TURNING:
		tint = UiKit.INTEL
	var caption := "%s %d   ·   %d × %d mm\n%s" % [
		"Bank" if s.selected_tubes else "Turret",number,m.barrels,m.mm,_condition_name(state,wait)]
	if view.driving():
		_box(box,"fire%d"%i,caption+"\nClick to fire this mount")
	else:
		draw_rect(box,UiKit.fa(INK,.72))
	var p := box.get_center()
	if box.size.x>=42:
		UiKit.mono_at(self,box.position+Vector2(5,13),str(number),10,GRAY,false)
		p.x += 4
	if wait>0:
		_center(p+Vector2(0,5),"%d"%ceili(wait),13,tint,UiKit.mono(600))
	else:
		# The silhouette retains the barrel count even at small HUD scales.
		for gun: int in m.barrels:
			var dx := (gun-(m.barrels-1)*.5)*3.5
			draw_rect(Rect2(p+Vector2(dx-1,-9),Vector2(2,16 if s.selected_tubes else 10)),tint)
		draw_rect(Rect2(p+Vector2(-9,0),Vector2(18,3 if s.selected_tubes else 7)),tint)
		if state==Battery.MASKED or state==Battery.REACH or state==Battery.SEARCH:
			draw_line(p+Vector2(-10,9),p+Vector2(10,-10),INK,4.0,true)
			draw_line(p+Vector2(-10,9),p+Vector2(10,-10),GRAY,1.2,true)
	var fill := 1.0-clampf(s.loads[i]/m.reload,0,1)
	draw_rect(Rect2(box.position.x,box.end.y-3,box.size.x*fill,3),tint)


func _contacts() -> void:
	var eye := view.camera
	var s := view.current()
	var sight := view.lens == SeaView.Lens.SIGHT
	var labels: Array[Rect2] = []
	for model: SeaModel in view.models:
		var ship := model.ship
		if not model.visible or ship.hp <= 0 or ship == s:
			continue
		var peak := model.position + Vector3.UP * (ship.spec.hull().bridge_height + ship.spec.freeboard + 24)
		if eye.is_position_behind(peak):
			continue
		var q := eye.unproject_position(peak)
		var picked := ship.index == s.target and not s.free_aim
		if picked and sight and view.optical>.99:
			# A close view of a turret can put the masthead off screen.
			q = Vector2(size.x*.5,clampf(q.y,178.0,size.y*.34))
		elif not Rect2(0,72,size.x,size.y-152).has_point(q):
			continue
		var color := chart.team_color(ship.team)
		var from := s.pos
		if view.lens==SeaView.Lens.SALVO:
			from = view.followed.pos if view.followed else eye.position
		var dist := from.distance_to(ship.pos)
		var label := "%.1f km"%(dist*.001) if dist>=1000 else "%d m"%dist
		var caption := "%s   %s" % [ship.spec.role,label]
		if view.mode.battle.chart.blocked(from,ship.pos):
			caption += "  ·  land"
		q.y = maxf(118,q.y - (28 if picked else 10))
		var anchor := q
		var width := maxf(140, UiKit.caps_w(ship.spec.title,15) + 10.0)
		q.x = clampf(q.x, width*0.5, size.x-width*0.5)
		var rect := Rect2(q-Vector2(width*0.5,49),Vector2(width,53))
		for old: Rect2 in labels:
			if rect.intersects(old):
				if old.position.y > 122.0:
					rect.position.y = old.position.y - 55.0
				else:
					rect.position.x = old.end.x + 3.0 if old.end.x+width+3.0 < size.x else old.position.x-width-3.0
		labels.append(rect)
		q = rect.position + Vector2(width*0.5,49)
		if q.distance_squared_to(anchor) > 64:
			draw_line(q,anchor,UiKit.fa(color,0.63),1.25,true)
		var w := 104.0 if picked else 66.0
		_center(q-Vector2(0,35),ship.spec.title.to_upper(),15 if picked else 12,color)
		_bar(q-Vector2(w*0.5,28),w,ship,color)
		_center(q-Vector2(0,7),caption,12,UiKit.TEXT,UiKit.mono())
		var age := view.mode.elapsed-hit_at
		if hit_pair==Vector2i(s.index,ship.index) and age<2.0:
			var text := last_result.to_upper()
			if hit_total>0:
				text = ("CITADEL" if last_result==SeaArmor.VITAL else "%d HIT%s"%[hit_count,"S" if hit_count>1 else ""])
				text += "    −"+UiKit.fmt_num(hit_total)
			var hit_color := UiKit.ACCENT if hit_total>0 else UiKit.TEXT
			_center(q-Vector2(0,55),text,15,UiKit.fa(hit_color,1.0-smoothstep(1.64,2.0,age)))
		if not picked:
			keys[rect] = "ship%d" % ship.index
			hints[rect] = "Track " + ship.spec.title
		if picked and not sight:
			draw_polyline([q+Vector2(-6,1),q+Vector2(0,6),q+Vector2(6,1)],color,2.0,true)
	var danger := INF
	for r: SeaGuns.Round in view.mode.battle.guns.rounds:
		if r.shell or (not r.visible and view.mode.side>=0 and view.mode.battle.ships[r.shooter].team!=view.mode.side):
			continue
		var team := view.mode.battle.ships[r.shooter].team
		var d := s.pos.distance_to(r.pos)
		if d<1700 and team != s.team and (s.pos-r.pos).dot(r.velocity)>0:
			danger = minf(danger,d)
		var point := r.pos + Vector3.UP*3 + r.velocity*view.mode.acc
		if eye.is_position_behind(point):
			continue
		var hit := eye.unproject_position(point)
		# A torpedo crossing the camera plane can project so far off-screen
		# that floats lose the few pixels that make up the marker.
		if not Rect2(Vector2.ZERO,size).grow(9).has_point(hit):
			continue
		var triangle := PackedVector2Array([hit+Vector2(-4,-9),hit,hit+Vector2(4,-9)])
		draw_colored_polygon(triangle,chart.team_color(team))
	if danger<INF:
		_center(Vector2(size.x*0.5,86),"TORPEDOES INBOUND     %d m" % danger,16,UiKit.BAD)


func _sight() -> void:
	var s := view.current()
	if s.hp<=0 or (not s.free_aim and s.target<0):
		return
	var cam := view.camera
	var b := view.mode.battle
	var aim := b.guns.solution(b,s,s.selected_tubes)
	var dist := s.pos.distance_to(aim)
	var seconds := dist/(float(s.spec.torpedo[2])*SeaSpec.TRAVEL) if s.selected_tubes else s.main_shell().flight(dist)
	var magnified := view.lens==SeaView.Lens.SIGHT and view.optical>.995 and view.sweep>.99
	var point := view.impact_point() if magnified else aim
	if cam.is_position_behind(point):
		return
	var at := cam.unproject_position(point)
	var col := UiKit.GOOD if charged else UiKit.WARN
	if magnified:
		var ppm := size.y*cam.near/(cam.size*maxf(30.0,cam.basis.z.dot(cam.position-point)))
		var width := 0.0
		if not s.selected_tubes:
			var sigma := s.spec.dispersion(dist)/(2*s.spec.sigma)
			_brackets(at,ppm*sigma,col)
		elif view.bank>=0:
			width = _spread(at,SeaGuns.spread_at(s,view.bank,aim),ppm,col)
		_optics(s,dist,seconds,ppm,width)
		if view.hover:
			var p := get_local_mouse_position()
			if p.distance_to(at)>10:
				_cross(p,UiKit.TEXT,true)
	elif view.optical<=.005:
		UiKit.caps_at(self,at+Vector2(-50,22),"Aim" if s.free_aim else "Lead",12,col)
		UiKit.mono_at(self,at+Vector2(17,22),"%.1f s" % seconds,13,UiKit.TEXT)
	if Rect2(Vector2.ZERO,size).grow(20).has_point(at):
		_cross(at,col,false)
	elif magnified:
		# Point back to the solution when panning past it. Keep the
		# chevron clear of the edge controls and make it clickable.
		var slide := at-size*.5
		var edge := size*.5-Vector2(67.0,164.0)
		var q := size*.5 + slide / maxf(absf(slide.x)/edge.x, absf(slide.y)/edge.y)
		var axis := slide.normalized()
		for sign_side: int in [-1,1]:
			_line(q,q-12*axis+9*axis.orthogonal()*sign_side,col,2)
		_center(q+Vector2.DOWN*20,"AIM",11,col)
		var rect := Rect2(q-Vector2(23,15),Vector2(46,41))
		keys[rect] = "frame"
		hints[rect] = "Center the selected point at this zoom"


## Leave the impact point unobscured. A dark keyline makes the sight
## legible against a white bow wave as well as a dark hull.
func _line(a: Vector2, b: Vector2, color: Color, w := 1.35) -> void:
	draw_line(a,b,UiKit.fa(INK,.82*color.a),w+2.4,true)
	draw_line(a,b,color,w,true)


func _cross(p: Vector2, color: Color, pointer: bool) -> void:
	var pulse := 0.0 if pointer or UiMotion.reduced() else sin(PI*view.fired)*7.0
	for axis: Vector2 in [Vector2.RIGHT,Vector2.LEFT,Vector2.UP,Vector2.DOWN]:
		_line(p+axis*(4+pulse),p+axis*(11.0 if pointer else 18+pulse),color)
	if not pointer:
		draw_circle(p,2.8,INK,true,-1,true)
		draw_circle(p,1.4,color,true,-1,true)
		if view.current().point_lock:
			for i: int in 4:
				var a := i*PI*.5
				draw_arc(p,11,a+.32,a+1.25,8,INK,3.5,true)
				draw_arc(p,11,a+.32,a+1.25,8,color,1.25,true)


## One standard deviation in each axis, in the plane of the contact.
func _brackets(at: Vector2, span: Vector2, color: Color) -> void:
	if span.x<12 or span.y<5:
		return
	for dir: Vector2 in [Vector2(1,1),Vector2(-1,1),Vector2(1,-1),Vector2(-1,-1)]:
		var p := at + dir*span
		if not Rect2(Vector2.ZERO,size).grow(16).has_point(p):
			continue
		if Rect2(size.x*.5-399,_instrument_y()-76,798,120).has_point(p):
			continue
		var c := UiKit.fa(color,.86)
		_line(p,p-Vector2(dir.x*minf(15,span.x*.32),0),c)
		_line(p,p-Vector2(0,dir.y*minf(8,span.y*.5)),c)


func _spread(at: Vector2, offsets: PackedFloat32Array, ppm: float, col: Color) -> float:
	var width := absf(offsets[-1]-offsets[0])
	var y := at.y+23
	if y<96 or y>_instrument_y()-25:
		return width
	var beyond := Vector2i.ZERO
	for dx: float in offsets:
		var p := Vector2(at.x+dx*ppm,y)
		if p.x<7 or p.x>size.x-7:
			beyond[int(p.x>=7)] += 1
			continue
		_line(p,p+Vector2(-4,6),col)
		_line(p,p+Vector2(4,6),col)
	for i: int in 2:
		if not beyond[i]:
			continue
		var edge := Vector2(16.0 if i==0 else size.x-16.0,y+19)
		var inward := 1 if i==0 else -1
		_line(edge,edge+Vector2(7*inward,-6),col)
		_line(edge,edge+Vector2(7*inward,6),col)
		_center(edge+Vector2(inward*19,4),str(beyond[i]),12,col,UiKit.mono(600))
	return width


func _instrument_y() -> float:
	return size.y-219.0


func _optics(s: SeaShip, dist: float, seconds: float, ppm: float, width: float) -> void:
	var x := size.x*.5
	var y := _instrument_y()
	var panel := Rect2(x-211,y-17,422,31)
	draw_rect(panel,UiKit.fa(INK,.86))
	draw_rect(panel,UiKit.RULE2,false,1)
	for i: int in [-1,1]:
		draw_line(Vector2(x+i*70,y-10),Vector2(x+i*70,y+7),UiKit.RULE2)
	_center(Vector2(x-141,y+4),"%.2f KM"%(dist*.001),14,UiKit.TEXT,UiKit.mono(600))
	_center(Vector2(x,y+4),"%.1f s"%seconds,14,UiKit.TEXT,UiKit.mono(600))
	if not s.free_aim:
		var zoom := Rect2(x+70,y-17,141,31)
		keys[zoom] = "frame"
		hints[zoom] = "Shift + %s or click to center on your aim without changing zoom."%Keys.label("sea_center")
		if zoom.has_point(get_local_mouse_position()):
			draw_rect(zoom,UiKit.ACCENT,false,1.0)
	_center(Vector2(x+141,y+4),"%.2f×"%view.framing.w,14,UiKit.ACCENT,UiKit.mono(600))
	var info := "FIXED AIM" if s.free_aim else ("POINT LOCK" if s.point_lock else "AUTO LEAD")
	if s.selected_tubes:
		if int(s.spec.torpedo[0])>1:
			info += "    ·    NARROW" if s.narrow else "    ·    WIDE"
			if width>0:
				info += "   %d m"%roundi(width)
	else:
		var row := Rect2(panel.position-Vector2(0,28),Vector2(panel.size.x,28))
		if view.on_aim:
			_plate_reading(s,true,dist,row)
			row.position.y -= row.size.y
		if view.hover and view.hover!=view.on_aim:
			_plate_reading(s,false,dist,row)
	if not s.correction.is_zero_approx() and not s.free_aim:
		info += "    %+.0f m   /   %+.0f m" % [s.correction.x,s.correction.y]
	if view.driving():
		if view.hover and not s.selected_tubes:
			info = "CLICK  FIRE HERE    ·    RIGHT CLICK  LOCK    ·    %s  FIRE AT %s"%[Keys.label("sea_fire"),"LOCK" if s.point_lock else "RETICLE"]
		elif s.free_aim:
			info += "    ·    %s  RESET"%Keys.label("sea_center")
		elif s.point_lock or view.framing.w>1.05:
			info += "    ·    SHIFT + %s  CENTER"%Keys.label("sea_center")
		else:
			info += "    ·    RIGHT CLICK  AIM"
	if view.timer<=0:
		_center(Vector2(x,y+34),info,13,UiKit.TEXT)
	# Graduated range bars in physical metres, outside the silhouette.
	var unit := 1
	for n: int in [2,5,10,20,25,50,100,200,500]:
		if n*ppm>minf(160.0,x-252.0):
			break
		unit = n
	var w := unit*ppm
	for side: int in [-1,1]:
		var p := Vector2(x+side*231,y-4)
		_line(p,p+Vector2(w*side,0),UiKit.TEXT,1.0)
		for j: int in 11:
			var tick := p+Vector2(j*w*side*.1,0)
			_line(tick,tick-Vector2(0,8 if j%5==0 else 4),UiKit.TEXT,1.0)
		_center(p+Vector2(w*side*.5,16),"%d m"%unit,11,UiKit.TEXT,UiKit.mono())


## Incidence on the visible plate at the current aspect. Exterior
## penetration says nothing about the next plate, fuse or eventual damage.
func _plate_reading(s: SeaShip, locked: bool, dist: float, row: Rect2) -> void:
	var plate := view.on_aim if locked else view.hover
	var rival := view.models[s.target]
	var shell := s.main_shell()
	var ray := rival.transform*(view.aimed_mark if locked else view.mark)-view.models[s.index].position
	ray.y -= s.spec.freeboard+dist*tan(shell.fall(dist))
	ray = rival.basis.transposed()*ray.normalized()
	if plate.group==SeaArmor.GUNS:
		ray = ray.rotated(Vector3.UP,-rival.ship.train[plate.mount])
	var hit := SeaArmor.Strike.new(plate,0,ray)
	var chance := hit.deflection(shell)
	var verdict := "CAN PIERCE"
	if chance>=1:
		verdict = "RICOCHET"
	elif hit.resistance(shell)>shell.penetration(dist):
		verdict = "BLOCKED"
	elif chance>0:
		verdict = "MAY GLANCE"
	var seam := row.end.x-119
	draw_rect(row,UiKit.fa(INK,.89))
	draw_rect(Rect2(row.position,Vector2(72,row.size.y)),UiKit.fa(UiKit.ACCENT if locked else UiKit.TEXT,.12))
	draw_rect(row,UiKit.RULE2,false,1)
	var y := row.end.y-9
	var font := UiKit.cond(630,0)
	_center(Vector2(row.position.x+36,y),"LOCK" if locked else "POINTER",12,UiKit.ACCENT if locked else UiKit.TEXT)
	draw_line(Vector2(seam,row.position.y+5),Vector2(seam,row.end.y-4),UiKit.RULE2)
	UiKit.text_f(self,font,Vector2(seam-222,y),plate.title,13,UiKit.TEXT,HORIZONTAL_ALIGNMENT_LEFT,128)
	UiKit.text_f(self,font,Vector2(seam-96,y),"%d mm"%plate.mm,13,UiKit.TEXT,HORIZONTAL_ALIGNMENT_RIGHT,58)
	UiKit.text_f(self,font,Vector2(seam-34,y),"%d°"%roundi(hit.angle),13,UiKit.TEXT,HORIZONTAL_ALIGNMENT_RIGHT,26)
	_center(Vector2(seam+59,y),shell.kind+"  "+verdict,12,UiKit.INTEL if verdict=="CAN PIERCE" else UiKit.WARN,font)


func _reports() -> void:
	var s := view.current()
	var x := size.x-19
	var y := 87.0
	UiKit.text_f(self,UiKit.mono(),Vector2(x-230,y),"%s  DMG   /   %d HITS" % [UiKit.fmt_num(s.damage_done),s.hits + s.torpedo_hits],13,UiKit.TEXT,HORIZONTAL_ALIGNMENT_RIGHT,230)
	var counts := {}
	for i: int in range(s.logbook.size()-1,-1,-1):
		var hit: Array = s.logbook[i]
		if view.mode.battle.time - hit[0] > 8:
			break
		var line := ("+" if hit[1]==s.index else "-") + String(hit[4])
		var value: Vector2i = counts.get(line,Vector2i.ZERO)
		counts[line] = value + Vector2i(1,int(hit[5]))
	for label: String in counts:
		var value: Vector2i = counts[label]
		var text := "%d × %s    %s%s" % [value.x,label.substr(1),label[0],UiKit.fmt_num(value.y)]
		y += 25
		var color := UiKit.ACCENT if label[0]=="+" else UiKit.BAD
		UiKit.text_f(self,UiKit.cond(620,1),Vector2(x-250,y),text.to_upper(),14,color,HORIZONTAL_ALIGNMENT_RIGHT,250)
		if y>192: break


func _chart_panels() -> void:
	var b := view.mode.battle
	var left := maxf(16,chart.position.x-278)
	var right := chart.position.x+chart.size.x+19
	var w := minf(258,chart.position.x-36)
	for i: int in 2:
		var team := maxi(0,view.mode.side) if i==0 else 1-maxi(0,view.mode.side)
		var x := left if i==0 else right
		var y := 109.0
		UiKit.caps_at(self,Vector2(x,94),"Your fleet" if i==0 else "Enemy fleet",15,chart.team_color(team))
		for s: SeaShip in b.ships:
			if s.team != team: continue
			var show_ship := b.visible_to(s,view.mode.side)
			var rect := Rect2(x,y,w,56)
			if show_ship:
				_box(rect,"ship%d" % s.index, "Select ship" if i==0 else "Focus fire",s.index in [view.focus,view.current().target])
			UiKit.caps_at(self,Vector2(x+11,y+18),s.spec.title,14 if s.spec.title.length()<=16 else 11,UiKit.TEXT)
			var health := "Unspotted" if not show_ship else ("Sunk" if s.hp<=0 else UiKit.fmt_num(s.hp)+" HP")
			UiKit.mono_at(self,Vector2(x+11,y+38),"%s %s   ·   %s" % [s.spec.role,SeaRegister.TIERS[s.spec.tier],health],12,GRAY)
			if show_ship: _bar(Vector2(x+9,y+45),w-18,s,chart.team_color(team))
			y += 62.0
	var pilot := view.current()
	if view.captain():
		_key(Vector2(left,320),w,"Crew takes over" if view.driving() else "Take helm","pilot_exit",true)
		_key(Vector2(left,354),w,"Hold position","hold", not pilot.manual and pilot.orders==SeaShip.Orders.HOLD)
		_key(Vector2(left,388),w,"Patrol","patrol",not pilot.manual and pilot.orders==SeaShip.Orders.PATROL)
		_key(Vector2(left,422),w,"Withdraw","withdraw",not pilot.manual and pilot.orders==SeaShip.Orders.WITHDRAW)
	var lines := ["Click ally   ·   Select","Double-click   ·   Take helm","Click enemy   ·   Focus fire","Right click   ·   Course","Shift + right   ·   Add waypoint","Alt + click   ·   Fixed aim"]
	for i: int in lines.size():
		UiKit.text(self,Vector2(right,331+22*i),lines[i],13,UiKit.TEXT)
	UiKit.caps_at(self,Vector2(left,482),"Range   %.1f km" % (pilot.range_m()*0.001),13,UiKit.ACCENT)
	UiKit.caps_at(self,Vector2(left,503),"Detection   %.1f km" % (pilot.spec.detect*0.001),13,UiKit.INTEL)


static func tip(id: String) -> String:
	match id:
		"pilot_missile": return "Damage control. Stop fires and leaks and restore disabled equipment."
		"sea_repair": return "Recover the faded part of the health bar over 28 seconds."
		"pilot_smoke": return "Lay a smoke screen that breaks line of sight."
		"sea_auto": return "Fire the selected weapon as soon as it bears."
		"sea_fire": return "Fire at the current aim. Shift fires one mount. Hold "+Keys.label("sea_fire")+" to repeat."
		"pilot_mark": return "Track the next spotted enemy and reset corrections."
		"pilot_zoom": return "Click armor to fire or right click to aim. Scroll or pinch to zoom. Shift + right drag to pan."
		"pilot_view": return "Follow your latest airborne shell or torpedo."
		"sea_tubes": return "Switch between tubes and main battery. Turn to open a launcher’s firing sector."
		"sea_spread": return "Select the tubes and change the angle between torpedoes. The chart shows the tracks."
		_: return "Main battery. AP pierces armor. HE can start fires. SAP strikes plating."


func dismiss() -> void:
	if modal:
		modal.hide()
		modal.queue_free()
		modal = null
	view.mode.paused = false


func _page(title: String, frame: Vector2) -> VBoxContainer:
	dismiss()
	show()
	view.mode.paused = not view.mode.listening
	modal = ColorRect.new()
	add_child(modal)
	return SeaPort.panel_page(modal,title,frame,dismiss)


func pause() -> void:
	var page := _page("Sea Battles", Vector2(402,336))
	var state := "Paused" if view.mode.paused else "LAN match continues"
	page.add_child(UiKit.label(state,15,GRAY))
	SeaPort._button(page,"Resume",dismiss)
	SeaPort._button(page,"Controls & objectives",help)
	SeaPort._button(page,"Hit report",logbook)
	if view.ending > 0:
		SeaPort._button(page,"Battle results",result)
	SeaPort._button(page,"Return to Port",_leave)


func _leave() -> void:
	if view.ending > 0 or view.mode.replay:
		view.mode.open_port({})
		return
	var page := _page("Leave battle?", Vector2(408,199))
	var txt := "This ends the match for everyone." if view.mode.listening and view.mode.server else "Return to Port and leave this match."
	page.add_child(UiKit.label(txt,15,GRAY))
	SeaPort._button(page,"Keep playing",dismiss)
	SeaPort._button(page,"Leave battle",func() -> void: view.mode.open_port({}))


func help() -> void:
	var page := _page("Controls  /  Sea Battles",Vector2(704,651))
	var box := VBoxContainer.new()
	UiKit.scroll_content(page,box)
	var b := view.mode.battle
	box.add_child(UiKit.label("Sink every enemy ship or win on points at 15 minutes.",16))
	if b.fleet:
		box.add_child(UiKit.label("Hold sectors A, B and C. Earn %d points every 5 seconds per sector. First to 1,000 wins." % SeaBattle.POINTS,14,GRAY))
	box.add_child(UiKit.header("Helm and fire control"))
	var table := GridContainer.new()
	table.columns = 2
	table.add_theme_constant_override("h_separation",22)
	table.add_theme_constant_override("v_separation",7)
	box.add_child(table)
	for pair: Array in [
		[Keys.label("drive_fwd")+" / "+Keys.label("drive_back"),"One engine step ahead or astern. " + Keys.label("drive_brake") + " orders stop."],
		[Keys.label("drive_left")+" / "+Keys.label("drive_right"),"Hold for port or starboard. Release to center the rudder."],
		[Keys.label("pilot_fire")+" / "+Keys.label("sea_fire"),"Fire under the pointer / fire at the reticle. Shift fires one. Hold to repeat."],
		["Mount icon","Fire just that mount. A number counts down reload. A slash means it cannot bear."],
		[Keys.label("pilot_mark")+" / "+Keys.label("sea_center"),"Track the next enemy / restore lead and framing on this contact."],
		[Keys.label("pilot_zoom")+" / Wheel","Enter the sight. Scroll or pinch over a point to magnify it."],
		["Sight","Click armor to fire, right click to track. Shift + "+Keys.label("sea_center")+" frames your aim."],
		["Right click","At the helm, track an enemy ship or lay the guns on open water."],
		["Right drag","Orbit or adjust lead. In the sight, Shift + right drag or middle drag pans."],
		["Alt + click","Lay guns on a fixed point. Aim ahead of a moving target."],
		[Keys.label("sea_first")+" / "+Keys.label("sea_second")+" / "+Keys.label("sea_tubes"),"Main shell, alternate shell or torpedo tubes. Turn to unmask mounts."],
		[Keys.label("sea_spread"),"Change torpedo spread. The chart shows firing arcs and outgoing tracks."],
		[Keys.label("sea_auto")+" / "+Keys.label("pilot_view"),"Toggle automatic fire or follow a live round to impact."],
		[Keys.label("pilot_missile")+" / "+Keys.label("sea_repair")+" / "+Keys.label("pilot_smoke"),"Damage control, repair party or destroyer smoke screen."],
		[Keys.label("sea_cycle")+" / "+Keys.label("pilot_exit"),"Select the next ship or switch between its crew and helm."],
		[Keys.label("tactical"),"Orders chart. Select an ally. Right click to steer or click an enemy."],
		[Keys.label("log")+" / "+Keys.label("hide_hud"),"Hit reports or hide the interface."]
	]:
		table.add_child(UiKit.mono_label(pair[0],13,UiKit.ACCENT))
		table.add_child(UiKit.label(pair[1],14))
	box.add_child(UiKit.header("Gunnery"))
	box.add_child(UiKit.label("The sight brackets show one standard deviation of shell spread on either side.",14))
	box.add_child(UiKit.label("The sight estimates whether a shell can pass the visible plate at its present angle.",14))
	box.add_child(UiKit.label("Arrows show one bank's spread at target range. Edge numbers count tracks off screen.",14))
	box.add_child(UiKit.label("Aim AP at a broadside waterline. HE can start fires. SAP can pierce light plating.",14))
	box.add_child(UiKit.label("Turn toward incoming shells to angle the belt. Turn across the target to fire aft guns.",14))


func logbook() -> void:
	var s := view.current()
	var page := _page(s.spec.title + "  /  Hit report",Vector2(811,590))
	page.add_child(UiKit.label("Last 48 impacts in travel order. Angles are measured from the plate normal.",14,GRAY))
	var box := VBoxContainer.new()
	UiKit.scroll_content(page,box)
	box.add_theme_constant_override("separation",8)
	if s.logbook.is_empty():
		box.add_child(UiKit.label("No impacts yet.",14))
	for i: int in range(s.logbook.size()-1,-1,-1):
		var r: Array = s.logbook[i]
		var outgoing: bool = r[1] == s.index
		var key: int = r[2] if outgoing else r[1]
		var ammo := "Secondary" if r[7] else str(r[3])
		var striked := "%s    %s %s   ·   %s   ·   %s   ·   %s HP" % [UiKit.clock(r[0]),
			"Hit" if outgoing else "From",view.models[key].ship.spec.title,ammo,r[4],UiKit.fmt_num(r[5])]
		box.add_child(UiKit.caps(striked,15,UiKit.INTEL if outgoing else UiKit.BAD))
		var path := UiKit.label(r[6],14)
		path.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		box.add_child(path)
		box.add_child(HSeparator.new())


func _wreck() -> void:
	var spec := view.wreck.ship.spec
	SeaPort.shade(self,0,size.x,0,124)
	SeaPort.shade(self,0,size.x,size.y,-94)
	draw_texture_rect(SeaColors.flag(spec.navy),Rect2(27,23,66,38),false)
	UiKit.caps_at(self,Vector2(109,32),"%s   /   SUNK" % spec.role_text(),13,UiKit.ACCENT)
	UiKit.caps_at(self,Vector2(109,60),spec.full_name(),23,UiKit.TEXT)
	_key(Vector2(size.x-198,26),170,_outcome()+"   ·   Results","score",true)
	UiKit.text(self,Vector2(28,size.y-30),"Drag to orbit    ·    Scroll to zoom    ·    Esc for results",14,UiKit.TEXT)


func _outcome() -> String:
	var won := view.mode.battle.winner
	if won == SeaBattle.DRAW:
		return "Draw"
	if view.mode.side < 0:
		return "Blue wins" if won == 0 else "Red wins"
	return "Victory" if won == view.mode.side else "Defeat"


func result() -> void:
	view.results_at = INF
	if view.watching:
		view.watching = false
		chart.show()
		view.select_ship(view.focus)
	var mode := view.mode
	var b := mode.battle
	var page := _page(_outcome(), Vector2(778,438 if b.fleet else 297))
	var team := maxi(mode.side,0)
	page.add_child(UiKit.label("%s   ·   %s elapsed   ·   %d to %d" % [b.reason,UiKit.clock(b.time),b.score[team],b.score[1-team]],16))
	var box := VBoxContainer.new()
	UiKit.scroll_content(page,box)
	var stats := GridContainer.new()
	stats.columns = 7
	stats.add_theme_constant_override("h_separation",19)
	stats.add_theme_constant_override("v_separation",13)
	box.add_child(stats)
	for word: String in ["Ship","Hull","Damage","Hits / guns","Torp.","Citadels","Sunk"]:
		stats.add_child(UiKit.caps(word,13,GRAY))
	for s: SeaShip in b.ships:
		var label := UiKit.label(s.spec.title,15,chart.team_color(s.team),600)
		label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		stats.add_child(label)
		var hp := UiKit.fmt_num(s.hp) if s.hp>0 else "Sunk"
		for data: String in [hp, UiKit.fmt_num(s.damage_done),"%d / %d" % [s.hits,s.shots],str(s.torpedo_hits),str(s.citadels),str(s.kills)]:
			stats.add_child(UiKit.mono_label(data,13,UiKit.TEXT))
	var actions := HBoxContainer.new()
	page.add_child(actions)
	SeaPort._button(actions,"Hit report",logbook)
	if view.wreck and view.ending < view.wreck.sink_duration:
		SeaPort._button(actions,"Watch sinking",view.watch_wreck)
	if mode.server and not mode.listening and mode.recorded:
		SeaPort._button(actions,"Watch replay",func() -> void: mode.watch_last())
	var port := UiKit.primary_button("Return to Port",157,38)
	actions.add_child(port)
	port.pressed.connect(_leave)
