class_name SeaFittings
extends RefCounted
## Dimensions are in metres. The shell follows the section drawings. The
## shipwright adds the decks, bridge wings, wells, spars and running rigging.

const U := Vector3.UP
const STEEL := SeaColors.STEEL
const PIPE := SeaColors.PIPE
const IRON := SeaColors.IRON
const DARK := SeaColors.DARK
const TEAK := Color("a9876e")
const SLATE := Color("555f69")
const WIRE := Color("545757")


static func deck_paint(s: SeaSpec) -> Color:
	if s.role == SeaRegister.DD and s.navy in ["UK","CA"]:
		return Color("555b4b")
	if s.role == SeaRegister.DD and s.navy == "SU":
		return Color("884e38")
	if s.role == SeaRegister.DD or (s.navy == "US" and s.year > 1941 and s.id != "missouri"):
		return Color("5a6976")
	if s.navy == "JP" and s.role != SeaRegister.BB:
		return Color("814e38")
	return TEAK


static func deck_finish(s: SeaSpec) -> int:
	if s.role==SeaRegister.DD:
		return 10
	return 9 if s.navy=="JP" and s.role!=SeaRegister.BB else 2


static func skin(s: SeaSpec, shape: SeaArmor, plan: Dictionary, parts: Dictionary) -> void:
	var hull := SeaMesh.new()
	var fittings := SeaMesh.new()
	var wire := SeaMesh.new()
	parts["@hull"] = hull
	parts["@forecastle"] = fittings
	parts["@wire"] = wire
	var paint := Color(SeaColors.HULL[s.navy])
	var steel := paint.lightened(0.12)
	var planks := deck_paint(s)
	var finish := deck_finish(s)
	for p: SeaArmor.Plate in shape.fixed:
		if p.tag == "" or p.title == "Barbette":
			continue
		if p.group == SeaArmor.WORKS:
			# The visual uptake ends under the rolled rim. Keep the armor
			# survey untouched, including flat collision caps over open flues.
			var points := p.v.duplicate()
			for j: int in points.size():
				var v := points[j]
				if s.id == "mutsu" and absf(v.x)<3.25 and v.z > -10.6 and v.z < -3.3:
					points[j].y = minf(v.y,10.1)
				for stack: Array in plan.funnels:
					if absf(v.x-stack[0])>0.56*float(stack[3]) or absf(v.z-stack[2])>0.62*float(stack[4]):
						continue
					var lip := _rim(s,stack,v.z)
					if v.y > lip-0.43 and v.y < lip+2.61:
						points[j].y = lip-0.43
			var top := p.normal.y > 0.65
			var timber := top and points[0].y < 1.71*s.freeboard
			hull.face(points, (planks if timber else SLATE) if top else steel, p.normal, finish if timber else (0 if top else 3))
		elif p.group == SeaArmor.DECK and p.normal.y > 0.56:
			hull.face(p.v,planks,p.normal,finish)
		else:
			hull.face(p.v,paint,p.normal,1)
	for m: SeaSpec.Mount in s.mounts:
		if m.hidden:
			continue
		var r := m.radius * (0.95 if m.mm >= 280 and m.type == SeaSpec.Battery.MAIN else 0.70)
		if m.type == SeaSpec.Battery.TORPEDO:
			r = minf(r,1.45)
		var lift := m.pos.y - _floor(shape,m.pos)
		var rise := maxf(lift,0.32)
		if m.type == SeaSpec.Battery.MAIN:
			rise = maxf(rise,m.pos.y-shape.sheer(m.pos.z).y)
		var base := m.pos-U*(rise+0.11)
		hull.rod(base,m.pos-U*0.045,r,steel,36)
		hull.post(m.pos-U*0.12,0.14,r*1.013,DARK,36)
		fittings.post(m.pos-U*0.26,0.115,r*1.018,steel,36)
		if rise > 1.4 and r > 1.2:
			for side: int in [-1,1]:
				var end := m.pos+Vector3.RIGHT*(side*(r+0.08))
				fittings.ladder(end-(rise-0.16)*U,end-0.1*U,Vector3.BACK*0.23)
			fittings.post(base+U*0.12,0.14,r*1.021,PIPE,36)
		if m.model.get_slice("_",0) in ["GGS003","GGS004","GGS075"]:
			var at := m.pos-.115*U
			fittings.rod(at,at+.12*U,2.225,PIPE,24,1,1,SLATE)
			var end := at + (Vector3.RIGHT if at.x>=0 else Vector3.LEFT)*2.227
			var axis := (end-at).normalized()
			for j: int in 16:
				var step := axis.rotated(U,(float(j)-8.0)*.21)
				var a := at+step*2.23
				var b := at+step.rotated(U,.21)*2.23
				fittings.face([a,b,b+.584*U,a+.584*U],steel,step,4)
				fittings.rod(a+.59*U,b+.59*U,.025,PIPE,5)
		if s.layout.guns[m.number-1].get("well",false):
			_well(hull,fittings,m.pos,3.0,true)
		elif m.pos.y < shape.sheer(m.pos.z).y-0.6 and m.type == SeaSpec.Battery.SECONDARY:
			# Gun ports in the plated casemates sit below the weather deck.
			var side := Vector3.RIGHT * signf(m.pos.x)
			var at := m.pos+U*m.pivot.y+side*maxf(0.18,shape.sheer(m.pos.z).x-absf(m.pos.x))
			fittings.rod(at-0.28*side,at+0.04*side,0.57,IRON,16,1,1.18,SeaColors.HOLE)
	for site: Dictionary in s.layout.aa:
		var p := SeaLayout.vec(site.pos)
		var radius := SeaOrdnance.light_radius(site)
		if site.parent >= 0:
			var key := "@roof%d/platform" % site.parent
			if not parts.has(key):
				parts[key] = SeaMesh.new()
			var roof: SeaMesh = parts[key]
			var plinth := maxf(0.2,p.y-float(s.mounts[site.parent].height)*.73)
			roof.rod(p-U*plinth,p,.93*radius,steel,20,1,1,SLATE)
			if site.n>1:
				_well(roof,roof,p,radius,true)
			continue
		var lift := p.y - _floor(shape,p)
		if lift > 0.25:
			var foot := p - Vector3.UP*minf(lift+0.15,2.48)
			hull.rod(foot,p,0.63*radius,steel,12,1.13)
			_well(hull,fittings,p,radius,site.n > 1 and site.mm >= 25)
		# The larger batteries have local ready-service ammunition.
		if site.n > 1 and site.mm >= 25 and site.mm <= 76:
			var aft := Vector3.BACK.rotated(U,deg_to_rad(site.yaw))
			fittings.block(p+aft*radius*.78,Vector3(.54,.49,.36),PIPE,.03,1,STEEL)
	_forecastle(s,shape,fittings,wire,plan)


## Test the local roof including unrated platform tops. Outside the
## armor envelope a gun is carried on a short sponson and diagonal knee.
static func _floor(shape: SeaArmor, p: Vector3) -> float:
	var height := -INF
	var from := p + 0.025*U
	for zone: SeaArmor.Zone in shape.zones:
		if p.z < zone.box.position.z or p.z > zone.box.end.z or p.x < zone.box.position.x or p.x > zone.box.end.x:
			continue
		for plate: SeaArmor.Plate in zone.plates:
			if plate.group & (SeaArmor.WORKS|SeaArmor.DECK) and plate.normal.y > 0.3:
				height = maxf(height,from.y-plate.cut(from,Vector3.DOWN))
	return height if height > 0.0 else minf(shape.sheer(p.z).y,p.y-0.42)


static func _well(hull: SeaMesh, details: SeaMesh, p: Vector3, r: float, shield: bool) -> void:
	hull.rod(p-U*0.19,p,r,STEEL,20,1,1,SLATE)
	var edge := Vector3.RIGHT * (r if p.x >= 0 else -r)
	for j: int in [-1,1]:
		var start := p+Vector3.BACK*j*r*.39
		details.rod(start-edge*.71-1.1*U,start+edge*.77-0.18*U,0.084,PIPE,5)
	if shield:
		var a := p + edge.rotated(U,-2.1)
		for j: int in 18:
			var b := p + edge.rotated(U,-2.1+4.2*(j+1)/18.0)
			details.face([a,b,b+0.79*U,a+0.79*U],STEEL,a-p,4)
			details.rod(a+0.8*U,b+0.8*U,0.031,PIPE,5)
			a = b


static func _forecastle(s: SeaSpec, shape: SeaArmor, gear: SeaMesh, rails: SeaMesh, plan: Dictionary) -> void:
	var stem := shape.extents.position.z
	var length_m := shape.extents.size.z
	var windlass := 0.118 if s.role == SeaRegister.BB else 0.097
	var size := clampf(s.beam*0.044,0.54,1.55)
	var drums := {}
	for row: Array in plan.gear:
		if row[0]!="capstan":
			continue
		var drum := Vector3(row[1],row[2],row[3])
		var which := signi(roundi(drum.x*10))
		_capstan(gear,drum,float(row[4])/1.46,which)
		if drum.z < stem+length_m*.2:
			drums[which] = drum
	for side: int in [-1,1]:
		var prev := Vector3.ZERO
		for j: int in 99:
			var z := stem + length_m*(0.01*j+0.01)
			var v := shape.sheer(z)
			var p := Vector3(side*maxf(0.02,v.x-0.085),v.y+0.02,z)
			if j>0 and absf(prev.y-p.y)<1.32 and absf(prev.x-p.x)<4.1:
				rails.rail(prev,p)
				gear.rod(prev,p,0.046,IRON,5)
			prev = p
			if j in [4,11,19,33,59,75,88,93]:
				var d := p - side*Vector3.RIGHT*0.44
				gear.block(d,Vector3(.64,.10,1.46),IRON,.095)
				for offset: float in [-.4,.4]:
					var q := d+Vector3.BACK*offset
					gear.post(q,0.47,0.22,PIPE,10)
					gear.post(q+0.41*U,0.08,0.25,STEEL,10)
		var early := stem + length_m*0.035
		var late := stem + length_m*windlass
		var rim := shape.sheer(early)
		var out := Vector3.RIGHT*side
		var hawse := Vector3(side*rim.x*0.72,rim.y,early)
		gear.rod(hawse,hawse+0.14*U,size*0.45,PIPE,16,1,1.54,SeaColors.HOLE)
		var anchor := Vector3(side*(rim.x+0.16),rim.y-1.18*size,early)
		gear.rod(anchor-out*.29,anchor+out*.12,.43*size,PIPE,14,1,1.2,SeaColors.HOLE)
		var end := anchor+size*Vector3(0.23*side,-1.22,0.6)
		gear.rod(anchor,end,.11*size,IRON,8)
		for k: int in [-1,1]:
			var foot := end+size*Vector3(0,0.22*k,0.49*k)
			gear.rod(end,foot,0.125*size,IRON,6)
			gear.rod(foot,foot+Vector3(0,0.86,-.25)*size,.23*size,IRON,5,.14,.64)
		var center := Vector3(side*size*1.33,shape.sheer(late).y,late)
		if drums.has(side):
			center = drums[side]
		elif drums.has(0):
			center = drums[0]+side*.48*size*Vector3.RIGHT
		else:
			_capstan(gear,center,size,side)
		var count := ceili(center.distance_to(hawse)/(.18*size))
		for i: int in count:
			var at := hawse.lerp(center,float(i)/count)
			at.y = shape.sheer(at.z).y + size*0.095
			var loop := U if i & 1 else Vector3.RIGHT
			gear.hoop(at,loop*0.07*size,Vector3.BACK*0.128*size,0.024*size,DARK,6)
	for side: int in [-1,1]:
		var z := stem+length_m*(0.017 if side < 0 else .982)
		var p := Vector3(0,shape.sheer(z).y,z)
		var tip := p+Vector3(0,2.8*size,0.46*side)
		rails.rod(p,tip,0.043*size,STEEL,7,.58)
		rails.post(tip,0.075,.073,SeaColors.CANVAS)
		for k: int in [-1,1]:
			rails.rod(p+Vector3(k*.91,0,-1.42*side),tip,0.012,IRON,4)
	# A breakwater protects the forward barbette from green water.
	if s.role != SeaRegister.DD:
		var z := s.mounts[0].pos.z - 2.27*s.mounts[0].radius
		if s.family == "Bismarck":
			z = -86.36
		var v := shape.sheer(z)
		for side: int in [-1,1]:
			var a := Vector3(0,v.y,z)
			var b := Vector3(side*0.82*v.x,shape.sheer(z+3).y,z+3)
			if s.family=="Bismarck":
				b = Vector3(side*9.11,shape.sheer(-80.49).y,-80.49)
				gear.rail(a,a+Vector3.RIGHT*side*1.35,.74,true)
				a.x += side*1.35
			gear.rail(a,b,0.71,true)
			for j: int in 6:
				var base := a.lerp(b,(j+0.4)/6.0)
				gear.face([base,base+0.71*U,base+0.49*Vector3.FORWARD],PIPE,Vector3.RIGHT)
	# Additional hatches and mushroom vents on clear stretches of deck.
	var used: Array[Vector3] = []
	for row: Array in plan.gear:
		if row[0] in ["hatch","vent","locker","bitts"]:
			used.append(Vector3(row[1],row[2],row[3]))
	for side: int in [-1,1]:
		for j: int in 21:
			var z := stem+(0.081+j*.042)*length_m
			var v := shape.sheer(z)
			var x := side*(v.x*(.76 if (j&1)==0 else .55))
			var at := Vector3(x,v.y,z)
			var clear := true
			for other: Vector3 in used:
				if other.distance_squared_to(at)<3.0:
					clear = false
					break
			if not clear:
				continue
			if j & 1:
				gear.block(at,Vector3(.74,.18,1.08),IRON,.06)
				gear.block(at+0.17*U,Vector3(.78,.06,1.12),PIPE,.06,1,STEEL)
				gear.box(at+0.25*U,Vector3(.22,.04,.05),IRON)
			else:
				gear.post(at,0.39,0.28,PIPE,10)
				gear.post(at+.39*U,0.10,0.38,STEEL,12,.85)


static func _capstan(g: SeaMesh, p: Vector3, r: float, side: int) -> void:
	g.post(p,.14*r,.73*r,IRON,20)
	g.post(p+.11*r*U,.51*r,.56*r,STEEL,24,.91)
	for i: int in 10:
		var x := p + Vector3.RIGHT.rotated(U,TAU*i/10.0)*.52*r
		g.post(x+.18*r*U,.38*r,.062*r,Color("913829") if side<0 else Color("3b574c"),5)
	g.post(p+.56*r*U,.1*r,.64*r,PIPE,24)
	g.post(p+.66*r*U,.052*r,.61*r,STEEL,24)
	g.post(p+.71*r*U,.12*r,.105*r,IRON,8)


static func tops(s: SeaSpec, plan: Dictionary, parts: Dictionary) -> void:
	var steel := Color(SeaColors.HULL[s.navy]).lightened(0.15)
	var upper := SeaMesh.new()
	var rails := SeaMesh.new()
	parts["@tops"] = upper
	parts["@rails"] = rails
	for row: Array in plan.decks:
		var y := float(row[0]) + 0.042
		var outline := PackedVector2Array()
		var floor_level := PackedVector3Array()
		for i: int in range(1,row.size(),3):
			outline.append(Vector2(row[i],row[i+1]))
			floor_level.append(Vector3(row[i],y,row[i+1]))
		var wooden := y < s.freeboard*1.82
		var tone := deck_paint(s) if wooden else SLATE
		var triangles := Geometry2D.triangulate_polygon(outline)
		for i: int in range(0,triangles.size(),3):
			upper.face([floor_level[triangles[i]],floor_level[triangles[i+1]],floor_level[triangles[i+2]]],tone,U,deck_finish(s) if wooden else 0)
		var clockwise := Geometry2D.is_polygon_clockwise(outline)
		for i: int in outline.size():
			var a := floor_level[i]
			var b := floor_level[i+1 if i+1<outline.size() else 0]
			var mode: int = row[3+i*3]
			var out := (b-a).cross(U).normalized() * (1.0 if clockwise else -1.0)
			upper.face([a-0.17*U,b-0.17*U,b,a],steel.darkened(.13),out)
			if mode == 0:
				continue
			var shield := mode == 2
			rails.rail(a,b,1.05 if shield else 0.96,shield)
			if shield:
				rails.rod(a+U*.11,b+U*.11,0.05,steel,4)
				if a.distance_to(b)>1.1:
					for j: int in ceili(a.distance_to(b)/1.08):
						var p := a.lerp(b,(j+.49)/ceilf(a.distance_to(b)/1.08))
						rails.rod(p+out*.042+U*.96,p+out*.042,.024,PIPE,5)
			elif a.distance_to(b)>2.3 and y>s.freeboard*1.6:
				for j: int in ceili(a.distance_to(b)/2.6):
					var p := a.lerp(b,(j+0.53)/ceilf(a.distance_to(b)/2.6))-0.14*U
					rails.face([p,p-out*.83-0.48*U,p-out*.86],PIPE,b-a)
	for stack: Array in plan.funnels:
		_funnel(upper,rails,stack,steel,s)
	if s.id == "de_ruyter":
		# Flared, black-topped baffles either side of the single uptake.
		for side: int in [-1,1]:
			var prev := Vector3.ZERO
			var out := Vector3.RIGHT*side
			for j: int in 13:
				var t := float(j)/12
				var at := Vector3(side*(3.04-1.34*t*t*t),20.48,-14.32+5.72*t)
				var down := 4.38-.49*t
				if j:
					var lip := 1.54*U
					upper.face([prev,at,at-lip,prev-lip],DARK,out,4)
					upper.face([prev-lip,at-lip,at-down*U,prev-(down+.041)*U],steel,out,4)
					rails.rod(at,prev,.054,IRON)
					rails.rod(at-down*U,prev-(down+.041)*U,.071,PIPE)
				if j%3==0:
					rails.rod(at-down*U,at-down*U-1.85*out,.10,PIPE)
				prev = at
	_rig(upper,rails,s,plan,steel)


static func _rim(s: SeaSpec, stack: Array, z: float) -> float:
	var rise := float(stack[1])
	var aft := z-float(stack[2])
	if s.family == "Bismarck":
		return rise+0.36-0.19*aft
	if s.navy == "US" and s.year >= 1940:
		# The wind deflector climbs to a rounded peak forward of centre.
		var t := 2.0*aft/float(stack[4])
		return rise + float(stack[3])*(0.085-0.21*t-0.42*pow(maxf(0.0,-t-0.38),2))
	if s.navy == "JP":
		return rise+0.28-0.082*aft
	return rise+0.22


## A fitted casing has rolled lips, individual steam pipes, a grating
## and a low rim through which the black inner lining can be seen.
static func _funnel(upper: SeaMesh, mesh: SeaMesh, stack: Array, steel: Color, s: SeaSpec) -> void:
	var center := SeaLayout.vec(stack)
	var w := float(stack[3]) * 0.51
	var l := float(stack[4]) * 0.51
	var casing := steel.lerp(IRON,0.67 if s.navy != "US" else 0.18)
	var lining := Color("534d49")
	var depth := clampf(w*0.47,.61,1.6)
	var previous := Vector3.ZERO
	var cap := PackedVector3Array()
	for i: int in 33:
		var angle := TAU*i/32.0
		# Broad, straight sides on long uptakes and a semicircular nose.
		var v := Vector3(w*sin(angle),0,l*cos(angle))
		if l>w*1.22:
			v.z = w*cos(angle)+(l-w)*clampf(5.9*cos(angle),-1,1)
		var a := center+v
		a.y = _rim(s,stack,a.z)
		var b := a - 0.12*v + U*0.26
		cap.append(b-U*0.48)
		if i:
			var back := previous-0.12*Vector3(previous.x-center.x,0,previous.z-center.z)+U*0.26
			upper.face([previous-U*depth,a-U*depth,a,previous],casing,v,4)
			upper.face([previous,a,b,back],lining,U,4)
			upper.face([back,b,b-U*.50,back-U*.50],DARK,-v)
			mesh.rod(a,previous,.043,PIPE,7)
			mesh.rod(a-U*depth,previous-U*depth,.082,steel,6)
			mesh.rod(a-U*depth*1.21,previous-U*depth*1.21,.058,PIPE,6)
			mesh.rod(back,b,.058,IRON,6)
			if w > 1.65 and s.navy != "US":
				for j: int in maxi(1,roundi(a.distance_to(previous)/.51)):
					var base := a.lerp(previous,j/maxf(1,roundf(a.distance_to(previous)/.51)))+v.normalized()*.076
					var y := minf(.66,depth*.59)
					mesh.post(base-U*depth,y,.061,steel,7)
					mesh.post(base+U*(y-depth),.138,.081,PIPE,7)
		previous = a
	cap.remove_at(32)
	var top := center+U*.83
	for i: int in range(1,16):
		upper.face([cap[i-1],cap[i],cap[32-i]],SeaColors.HOLE,U)
		if i>1:
			upper.face([cap[i-1],cap[32-i],cap[33-i]],SeaColors.HOLE,U)
		if (i & 1) or i in [7,8,9]:
			var a := cap[i]+.52*U
			var b := cap[32-i]+.52*U
			mesh.rod(a,a.lerp(b,.5)+.24*U,.031,IRON,6)
			mesh.rod(b,a.lerp(b,.5)+.24*U,.031,IRON,6)
	upper.face([cap[15],cap[16],cap[17]],SeaColors.HOLE,U)
	for j: int in [0,16]:
		mesh.rod(cap[j]+.52*U,top,.043,PIPE,6)
	for side: int in [-1,1]:
		var base := center+Vector3(side*(w+.13),-depth,0)
		var reach := minf(6.2,center.y*.32)
		mesh.ladder(base-U*reach,base,Vector3.BACK*.22,steel)
		for i: int in (3 if l>3 else 1):
			var t := .86+0.41*i
			var casing_x := w*sqrt(maxf(0.04,1.0-pow(maxf(0.0,t-maxf(l-w,0.0))/w,2)))
			var elbow := base+Vector3(side*(casing_x-w+.042),0,t)
			elbow.y = _rim(s,stack,elbow.z)-.28
			var drain := elbow-U*reach
			if s.navy == "JP":
				drain.z -= minf(l*.33,1.3)
			mesh.rod(drain,elbow,.086,steel,8)
			mesh.rod(elbow,elbow+Vector3(-.25*side,.35,0),.086,PIPE,8)
			for j: int in 4:
				var ring := drain.lerp(elbow,(j+.12)/4.0)
				mesh.post(ring,.095,.10,IRON)
				mesh.rod(ring,ring-Vector3.RIGHT*side*.38,.046,PIPE,6)


static func _rig(body: SeaMesh, rails: SeaMesh, s: SeaSpec, plan: Dictionary, steel: Color) -> void:
	var flag := SeaLayout.vec(s.layout.flag)
	var high := Vector3.ZERO
	var stern := Vector3.ZERO
	var yards: Array[Vector3] = []
	var poles: Array[Vector3] = []
	for bar: Array in plan.spars:
		var a := SeaLayout.vec(bar)
		var b := Vector3(bar[3],bar[4],bar[5])
		var radius: float = bar[6]
		var vertical := b.y - a.y > 0.86*a.distance_to(b)
		if vertical and absf(b.x)<1.9:
			poles.append(b)
			if b.z < 2.5 and b.y > high.y:
				high = b
			elif b.z >= 2.5 and b.y > stern.y:
				stern = b
		body.rod(a,b,radius,steel if radius > .155 else PIPE,10,0.74 if vertical else 1.0)
		if vertical and radius > .13 and b.y-a.y > 6 and absf(b.x)<.12:
			rails.ladder(a+Vector3.FORWARD*(radius+.072),b+Vector3.FORWARD*(radius+.064),Vector3.RIGHT*.19)
			for j: int in 6:
				var at := a.lerp(b,(j+.5)/6)
				rails.rod(at,at+(b-a).normalized()*.13,radius*(1.16-.05*j),IRON,10)
		elif absf(b.x-a.x)>4.1 and b.y>s.freeboard*2.8 and absf(b.y-a.y)<.78:
			yards.append(a)
			yards.append(b)
	# A short crosshead carries the topmast over a tripod.
	for bar: Array in plan.spars:
		var heel := SeaLayout.vec(bar)
		if absf(heel.x)>.55 or heel.y<13 or float(bar[4])-heel.y<3.0:
			continue
		for tip: Vector3 in poles:
			if heel.y-tip.y>0.08 and heel.distance_squared_to(tip)<5.76:
				body.rod(tip,heel,bar[6],steel,8)
				body.post(heel-.16*U,.24,.31,PIPE,10)
	if high.y < 2:
		high = Vector3(0,1.9*s.freeboard,s.bridge)
	if stern.y < 2:
		stern = Vector3(0,1.55*s.freeboard,.13*s.length)
	if flag.distance_to(stern) < flag.distance_to(high):
		stern = flag
	elif flag.y > high.y:
		high = flag
	if absf(stern.z-high.z)>5.0:
		for j: int in 4:
			var a := high-U*(.48+j*1.37)
			var b := stern-U*(.5+j*.72)
			_cable(rails,a,b,0.24)
	# Signal halyards hang in a fan from each yard to the nearest platform.
	for point: Vector3 in yards:
		var mast := high if absf(point.z-high.z)<absf(point.z-stern.z) else stern
		if point.y < .54*mast.y or absf(point.z-mast.z)>9 or absf(point.x)<1.25:
			continue
		var anchor_point := Vector3(point.x*.57,point.y*.59,mast.z)
		for row: Array in plan.decks:
			if row[0] < anchor_point.y or row[0] > point.y-3.1:
				continue
			for i: int in range(1,row.size(),3):
				if absf(float(row[i])-point.x*.58)<1.71 and absf(float(row[i+1])-mast.z)<2.9:
					anchor_point = Vector3(row[i],float(row[0])+.82,row[i+1])
		for j: int in 3:
			_cable(rails,point-Vector3.RIGHT*point.x*.14*j,anchor_point+Vector3.BACK*j*.23,.11)
		if mast.y > point.y+1:
			rails.rod(point,mast,.018,WIRE,4)
		if absf(point.x)>2.22 and point.y>s.freeboard*3.0:
			var inner := Vector3(0,point.y,point.z)
			var run := -.47*U
			rails.rod(point+run,inner+run,.022,STEEL)
			for j: int in 4:
				var base := inner.lerp(point,(j+.93)/4.0)
				rails.rod(base,base+run,.024,STEEL,5)
			rails.rod(inner-U*.91,point,.018,PIPE,5)
		for height: float in [.08,.23]:
			rails.post(point+U*height,.12,.077,DARK)
	# A frame at the hoist keeps the flag attached even on a sloped spar.
	rails.rod(flag-U*2.45,flag+U*.11,.048,PIPE,7)
	rails.post(flag,.12,.069,SeaColors.CANVAS,8)


static func _cable(wire: SeaMesh, a: Vector3, b: Vector3, sag: float) -> void:
	var mid := a.lerp(b,.5)-sag*U
	wire.rod(a,mid,.016,WIRE,4)
	wire.rod(mid,b,.016,WIRE,4)
