class_name SeaOrbit
extends RefCounted
## Port and the weapon card share the same camera controls.
## Offsets are in ship metres relative to the selected view's pivot.

const TOP := 1.5707
const HOME := Vector2(-2.0,0.16)
const CLOSEUPS := {
	"bridge": Vector2(-2.48,0.21),
	"turrets": Vector2(-2.29,0.51),
	"deck": Vector2(-1.84,0.84),
}
var angles := HOME
var zoom := 1.0
var pan := Vector3.ZERO
var goal := HOME
var scale_to := 1.0
var closest := 0.065
var pivot := Vector3.ZERO
var floor_angle := 0.018
var drag := MOUSE_BUTTON_NONE
var panning := false
var speed := 20.0


static func center(s: SeaSpec, site: String) -> Vector3:
	if s.id == "bismarck":
		return {"bridge":Vector3(0,20,-20),"turrets":Vector3(0,9,-67),"deck":Vector3(0,10,6)}[site]
	if site == "bridge":
		return Vector3(0,2.9*s.freeboard,s.bridge)
	if site == "deck":
		return Vector3(0,1.5*s.freeboard,0.03*s.length)
	var bow := s.mounts[0].pos
	if bow.distance_to(s.mounts[1].pos) < 0.15*s.length:
		bow = bow.lerp(s.mounts[1].pos,0.5)
	return bow + Vector3.FORWARD * (0.27*s.mounts[0].tube_length)


## Frame fittings in metres. Sister ships keep the same bookmark even
## when the weapon, its position or the hull length changes.
static func landmarks(model: SeaModel) -> Dictionary[String,Array]:
	var s := model.ship.spec
	var sights: Dictionary[String,Array] = {
		"bow": ["Bow",Vector3(0,s.freeboard*.91,-s.length*.453),Vector2(-2.48,.24),.157],
		"stern": ["Stern",Vector3(0,s.freeboard*.99,s.length*.424),Vector2(-.869,.43),.18],
	}
	var tube := 0
	for i: int in s.mounts.size():
		var m := s.mounts[i]
		if m.type!=SeaSpec.Battery.TORPEDO or m.hidden:
			continue
		tube += 1
		var box := model.art.parts[m.housing()].get_aabb()
		var centre := model.mount_nodes[i].transform*box.get_center()
		var view := tube_view(s,m,model.ship.train[i])
		var width := 1.56*box.size.length()
		if s.family in ["Takao","Myōkō"]:
			centre.y = m.pos.y+m.fire[0].y
			width = m.tube_length*1.24
		var caption := "Torpedoes   ·   Bank %d   /   %d × %d mm" % [tube,m.barrels,m.mm]
		sights["tube%d" % tube] = [caption,centre,view,width/s.length]
	var count := 0
	for row: Array in model.art.plan.gear:
		var equipment: String = row[0]
		if equipment in SeaDirector.TYPES:
			var site := "Foretop" if equipment.ends_with("_top") else ("Aft" if row[7] else "Forward")
			var pos := Vector3(row[1],row[2]+row[5]+.36,row[3])
			var yaw := -.686 if row[7] else -2.41
			var width := maxf(10.8,row[4]*1.74)
			if equipment=="mk37":
				pos.y += .512
				if absf(pos.x)>1.0:
					yaw = signf(pos.x)*1.969
					site = "Port" if pos.x<0 else "Starboard"
				if s.role != SeaRegister.DD:
					site = "Mk 37   /   "+site
			if equipment=="annular_top":
				pos.y += .972 if s.id=="roma" else 0.0
				width = 21.46 if s.id=="roma" else 16.53
			elif equipment=="mk3w":
				site = "Mk III"
				yaw = -1.85
			elif equipment in ["spotting_top","dct284"]:
				width = 12.36
			elif equipment=="opl_152":
				site = "152 mm"
			elif equipment=="opl_top" and s.family in ["Dunkerque","Richelieu"]:
				pos.y += 2.177
			elif equipment=="opl_top" and s.id=="algerie":
				# Keep the range dial below the director in the frame.
				pos.y -= 1.38
				yaw = -2.962
				width = 19.43
			elif equipment=="opl" and s.family=="Dunkerque":
				pos.y += .855
				width = 16.73
			sights[site] = ["Fire control   ·   "+site,pos,Vector2(yaw,.27),width/s.length]
		elif equipment in ["hacs","hacs285"] and not sights.has("hacs"):
			var pos := Vector3(row[1],row[2]+row[5],row[3])
			var yaw := (2.261 if row[7]==0 else 1.207)*(1 if pos.x>0 else -1)
			sights["hacs"] = ["Fire control   ·   High angle",pos,Vector2(yaw,.82),9.84/s.length]
		elif equipment in ["sk","sk-2","sc-1","sc-2","279","279m","281","281b","286m","291","redut-k"] and (row.size()==7 or row[7]==0):
			var pos := Vector3(row[1],row[2]+row[5]-.335,row[3])
			var aerial := ("Type " if equipment.begins_with("2") else "")+equipment.to_upper()
			var width := maxf(8.6,row[6]*(3.21 if equipment.begins_with("279") else 2.7))
			if equipment=="redut-k":
				aerial = "Redut-K"
				width = 11.68
			sights["search"] = ["Air search   ·   "+aerial,pos,Vector2(-2.38,.137),width/s.length]
		elif SeaScout.NAMES.has(equipment):
			count += 1
			var pos := Vector3(row[1],row[2]+row[5]*.37,row[3])
			if row.size()>10:
				pos = model.mount_nodes[row[10]].transform*pos
			var side := 1 if pos.x>.01 else -1
			var across := absf(sin(deg_to_rad(row[7])))>.59
			var view := Vector2(side*(1.11 if across else 2.19),.45)
			# Look down the launch lane, past the cranes, toward the pilot.
			if across and equipment in ["walrus","swordfish","cxi"]:
				view = Vector2(-side*2.11,.48)
				if s.family=="King George V" or s.id=="warspite":
					view = Vector2(-side*.902,.685)
				elif s.id=="perth":
					view = Vector2(-side*1.128,.565)
			elif equipment=="loire" and is_zero_approx(pos.x):
				view = Vector2(2.17,.36)
			var spot := "   ·   "+("Starboard" if side==1 else "Port") if absf(pos.x)>4 else ""
			var nameplate := str(SeaScout.NAMES[equipment])+spot
			sights["scout%d" % count] = [nameplate,pos,view,1.65*maxf(row[4],row[6])/s.length]
	return sights


static func tube_view(s: SeaSpec, m: SeaSpec.Mount, train: float) -> Vector2:
	var trained := absf(sin(train))>.78
	var side := -signf(sin(train)) if trained else (1.0 if m.pos.x>.4 else -1.0)
	# Look along the opening on the Japanese cruisers and under
	# the boat deck above the two Italian double-tier banks.
	if s.family in ["Takao","Myōkō"]:
		if trained:
			return Vector2(side*1.38,.08)
		return Vector2(side*(1.91 if m.pos.z<0 else 1.26),.031)
	if s.family=="Capitani Romani":
		return Vector2(side*1.31,.08) if trained else Vector2(side*1.46,.10)
	if trained:
		if s.family in ["Kagerō","Yūgumo","Canadian Tribal"]:
			return Vector2(side*1.38,.22 if s.family=="Canadian Tribal" else .138)
		return Vector2(side*1.88,.138)
	# Clear the cranes and floats above wing mounts. On a destroyer
	# keep the controls in view between the funnels and gun platforms.
	if absf(m.pos.x)>.4 or s.family=="J class":
		return Vector2(side*1.94,.32)
	if s.family=="Soldati" or (s.family in ["Kagerō","Yūgumo"] and m.pos.z<0):
		return Vector2(-1.46,.217)
	match s.family:
		"Canadian Tribal","Le Fantasque": return Vector2(-1.91,.49)
		"Type 1936A": return Vector2(-1.46,.43)
	return Vector2(-1.41,.62)


func preset(view: Vector2, immediate := false) -> void:
	drag = MOUSE_BUTTON_NONE
	goal = view
	scale_to = 1.0
	pivot = Vector3.ZERO
	speed = 16.0
	if immediate:
		step(0.0,true)


func moving() -> bool:
	return angles != goal or zoom != scale_to or pan != pivot


func step(dt: float, reduced: bool) -> bool:
	goal.y = clampf(goal.y,floor_angle,TOP)
	if not moving():
		return false
	var t := 1.0 if reduced else 1.0 - exp(-speed * dt)
	var delta := Vector2(angle_difference(angles.x,goal.x), goal.y-angles.y)
	angles = goal if delta.length_squared()<1e-8 or reduced else angles+delta*t
	zoom = scale_to if absf(zoom-scale_to)<1e-5 else lerpf(zoom,scale_to,t)
	pan = pivot if pan.distance_squared_to(pivot)<1e-5 else pan.lerp(pivot,t)
	return true


func direction() -> Vector3:
	return Vector3(sin(angles.x)*cos(angles.y),sin(angles.y),cos(angles.x)*cos(angles.y))


## Keep a metre of steel the same size at maximum zoom on any hull.
func fit_length(metres: float) -> void:
	closest = 3.6/metres
	scale_to = maxf(scale_to,closest)
	zoom = maxf(zoom,closest)


## Moving the eye and the pivot by the same ratio about the picked point
## keeps that point under the pointer throughout the zoom.
func dolly(ratio: float, anchor: Vector3) -> void:
	var z := clampf(scale_to*ratio,closest,1.65)
	if z == scale_to:
		return
	pivot = anchor.lerp(pivot,z/scale_to)
	if ratio > 1 and z > 0.75:
		pivot *= clampf((1.0-z) / maxf(0.001,1.0-maxf(0.75,scale_to)),0,1)
	scale_to = z
	speed = 24.0


func input(e: InputEvent, cam: Camera3D, metres_per_pixel: float, pick: Callable) -> void:
	if e is InputEventMouseButton:
		var b := e as InputEventMouseButton
		if b.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]:
			if b.pressed:
				dolly(pow(1.18, b.factor if b.button_index == MOUSE_BUTTON_WHEEL_DOWN else -b.factor),pick.call())
		elif b.button_index in [MOUSE_BUTTON_LEFT,MOUSE_BUTTON_MIDDLE,MOUSE_BUTTON_RIGHT]:
			if b.pressed and b.double_click and b.button_index == MOUSE_BUTTON_LEFT:
				drag = MOUSE_BUTTON_NONE
				pivot = pick.call()
				scale_to = minf(scale_to,0.22)
				speed = 16.0
			elif b.pressed:
				drag = b.button_index
				panning = drag == MOUSE_BUTTON_MIDDLE or b.shift_pressed
				goal = angles
				speed = 52.0
			elif b.button_index == drag:
				drag = MOUSE_BUTTON_NONE
				# A flick coasts briefly. Holding still before release cancels it.
				if not panning and not UiMotion.reduced():
					var lag := Vector2(angle_difference(angles.x,goal.x), goal.y-angles.y)
					goal += (lag*1.6).limit_length(0.26)
					speed = 14.0
	elif e is InputEventMouseMotion and drag:
		if not e.button_mask & (1 << (int(drag)-1)):
			drag = MOUSE_BUTTON_NONE
		elif panning:
			pivot += (cam.basis.y * e.relative.y - cam.basis.x * e.relative.x)*metres_per_pixel
		else:
			goal += e.relative * Vector2(-0.006,0.0045)
	elif e is InputEventMagnifyGesture and e.factor > 0:
		dolly(1.0/e.factor,pick.call())
	elif e is InputEventPanGesture:
		dolly(exp(clampf(e.delta.y,-5,5)*0.08),pick.call())
	goal.y = clampf(goal.y,floor_angle,TOP)
