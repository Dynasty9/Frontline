class_name SeaFittings
extends RefCounted
## Dimensions are in metres. The shell follows the section drawings. The
## shipwright adds the decks, bridge wings, wells, spars and running rigging.

const U := Vector3.UP
const STEEL := SeaColors.STEEL
const PIPE := SeaColors.PIPE
const IRON := SeaColors.IRON
const DARK := SeaColors.DARK
const TEAK := Color("bb9f78")
const SLATE := Color("555f69")
const WIRE := Color("545757")


static func deck_paint(s: SeaSpec) -> Color:
	if s.role == SeaRegister.DD and s.navy in ["UK","CA"]:
		return Color("555b4b")
	if s.role == SeaRegister.DD and s.navy == "SU":
		return Color("884e38")
	if s.role == SeaRegister.DD:
		return Color("5a6976")
	if s.navy == "JP" and s.role != SeaRegister.BB:
		return Color("814e38")
	return TEAK


static func deck_finish(s: SeaSpec) -> int:
	if s.role==SeaRegister.DD:
		return 10
	return 9 if s.navy=="JP" and s.role!=SeaRegister.BB else 2


static func breakwater(s: SeaSpec) -> float:
	return -86.36 if s.family=="Bismarck" else s.mounts[0].pos.z - 2.27*s.mounts[0].radius


static func skin(s: SeaSpec, shape: SeaArmor, plan: Dictionary, parts: Dictionary) -> void:
	var hull := SeaMesh.new()
	var fittings := SeaMesh.new()
	parts["@hull"] = hull
	parts["@forecastle"] = fittings
	parts["@wire"] = SeaMesh.new()
	var paint := Color(SeaColors.HULL[s.navy])
	var steel := paint.lightened(0.12)
	var planks := deck_paint(s)
	var finish := deck_finish(s)
	for p: SeaArmor.Plate in shape.fixed:
		if p.tag == "" or p.title == "Barbette":
			continue
		if p.group == SeaArmor.WORKS:
			var points := p.v.duplicate()
			if s.torpedo_start<s.mounts.size():
				for j: int in points.size():
					points[j] = _recess(s.id,p,points[j])
			if p.mm==0 and _torpedo_port(s,p):
				# Frame the opening along the original sill and lintel.
				var a := points[-1]
				for b: Vector3 in points:
					if absf(a.y-b.y)<.06:
						fittings.rod(a,b,.061,PIPE,8)
					a = b
				continue
			# The visual uptake ends under the rolled rim. Keep the armor
			# survey untouched, including flat collision caps over open flues.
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
	_fair(hull,shape)


static func foundations(s: SeaSpec, shape: SeaArmor, parts: Dictionary) -> void:
	var hull: SeaMesh = parts["@hull"]
	var fittings: SeaMesh = parts["@forecastle"]
	var steel := Color(SeaColors.HULL[s.navy]).lightened(0.12)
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
		# This pair stands on the platform above the after director.
		# A pedestal to the armored deck would pierce the revolving hood.
		if s.id=="richelieu" and site.mm==20 and absf(p.z-41.82)<.1:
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


## Fair the reflections across adjacent shell plates. Keep the stem,
## deck edge and chines sharp. Shot traces still use the flat plate normal.
static func _fair(hull: SeaMesh, shape: SeaArmor, sheer := true) -> void:
	var normals: Dictionary[Vector3,Vector3] = {}
	var ends: Dictionary[Vector3,Array] = {}
	for p: SeaArmor.Plate in shape.fixed:
		# Raised belt edges and bulkheads must not tip the sides skyward.
		if p.group != SeaArmor.HULL or p.tag.is_empty() or p.normal.y > 0.56:
			continue
		for j: int in p.v.size():
			var v := p.v[j]
			var a := p.v[j-1]
			var b := p.v[(j+1)%p.v.size()]
			var sum: Vector3 = normals.get(v,Vector3.ZERO)
			normals[v] = sum + p.normal*(a-v).angle_to(b-v)
			var open: Array = ends.get_or_add(v,[])
			for edge: Vector3 in [a,b]:
				if edge in open:
					open.erase(edge)
				else:
					open.append(edge)
	# Station cuts can split one side of a shared edge. Match the normal
	# interpolated on the unsplit side, allowing for millimetre rounding.
	for v: Vector3 in ends:
		var open: Array = ends[v]
		if open.size() != 2:
			continue
		var a: Vector3 = open[0]
		var b: Vector3 = open[1]
		if v.distance_to(Geometry3D.get_closest_point_to_segment(v,a,b)) < 0.002:
			normals[v] = normals[a].normalized().lerp(normals[b].normalized(),v.distance_to(a)/a.distance_to(b))
	for i: int in hull.vertices.size():
		if hull.uv[i].x == 1:
			var v := hull.vertices[i]
			if sheer:
				hull.uv[i].y = shape.sheer(v.z).y
			if not normals.has(v):
				continue
			var n := normals[v].normalized()
			if hull.normals[i].dot(n) > 0.86:
				hull.normals[i] = n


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


## A zero-rated panel closes each end of the enclosed torpedo deck in
## the section drawing. Open only the sides beside an installed bank.
static func _torpedo_port(s: SeaSpec, p: SeaArmor.Plate) -> bool:
	if s.family not in ["Myōkō","Takao"] or p.tag!="SS_Side" or absf(p.normal.x)<.94:
		return false
	var box := AABB(p.v[0],Vector3.ZERO)
	for v: Vector3 in p.v:
		box = box.expand(v)
	for i: int in range(s.torpedo_start,s.mounts.size()):
		var m := s.mounts[i]
		var y := m.pos.y+m.fire[0].y
		if y<=box.position.y or y>=box.end.y or absf(box.get_center().z-m.pos.z)>5.1:
			continue
		if (box.get_center().x-m.pos.x)*signf(m.pos.x)>1.0:
			return true
	return false


## Drop lifelines and keep mooring fittings clear of the turning guides.
static func _at_tubes(s: SeaSpec, p: Vector3, margin: float) -> bool:
	for i: int in range(s.torpedo_start,s.mounts.size()):
		var m := s.mounts[i]
		if m.hidden or p.y+1.12<m.pos.y or p.y>m.pos.y+m.height:
			continue
		var reach := Vector2(m.fire[0].x,m.tube_length-m.fire[0].z).length()+margin+.38
		if Vector2(m.pos.x-p.x,m.pos.z-p.z).length_squared()<reach*reach:
			return true
	return false


## Shallow cutbacks on the visible casing clear the rotating breeches
## and guide tips. The plate survey and the mount pivots stay intact.
static func _recess(id: String, p: SeaArmor.Plate, v: Vector3) -> Vector3:
	match id:
		"tirpitz":
			if p.mm==0 and absf(absf(v.x)-13.18)<.02 and absf(v.z-10.67)<.02 and v.y<5.41:
				v.y = 7.21
		"le_fantasque":
			if p.tag=="SS_Side" and p.mm==0 and 29.32<v.z and v.z<31.24 and v.y<6.01:
				v.z = 31.24
		"atago","takao":
			if absf(v.x)>9.82 and absf(v.z-3.06)<.02 and v.y<6.17:
				v.z = 2.46
			if absf(absf(v.x)-3.516)<.005 and v.y<6.17:
				v.x -= signf(v.x)*.104
		"myoko","nachi":
			if absf(absf(v.x)-2.184)<.005 and v.y<7.22 and v.z>11.1:
				v.x -= signf(v.x)*.136
		"maya":
			if absf(v.z+19.016)<.02 and absf(v.x)<5.72:
				v.z -= .916
		"algerie":
			if absf(v.x+4.56)<.013 and absf(v.z+.86)<.019:
				v.x += .71
		"akizuki":
			if 12.68<v.z and v.z<13.01 and v.y<4.4:
				v.z += .226
		"yugumo":
			if absf(v.z-5.195)<.013 and v.y<5.01:
				v.z -= .133
		"kagero","yukikaze":
			if absf(v.x)<1.1 and -3.12<v.z and v.z< -1.23 and v.y<4.43:
				v.y = minf(v.y,3.727+.27*maxf(v.z+2.51,0.0))
		"attilio_regolo":
			if absf(v.z+10.965)<.014 and v.y<7.1:
				v.z -= .127
			if 32.86<v.z and v.z<33.165 and absf(v.x)>2.84 and v.y<6.5:
				v.z += .238
	return v


static func forecastle(s: SeaSpec, shape: SeaArmor, plan: Dictionary, parts: Dictionary) -> void:
	var gear: SeaMesh = parts["@forecastle"]
	var rails: SeaMesh = parts["@wire"]
	var stem := shape.extents.position.z
	var length_m := shape.extents.size.z
	var windlass := 0.118 if s.role == SeaRegister.BB else 0.097
	var size := clampf(s.beam*0.044,0.54,1.55)
	if s.family == "Yamato":
		size = 1.86
	var drums := {}
	for row: Array in plan.gear:
		if row[0]=="catapult" and row.size()<=10:
			# Some plans show the circular walkway without the pedestal below.
			var foot := Vector3(row[1],float(row[2])-.49*float(row[5]),row[3])
			var rise := foot.y-_floor(shape,foot)
			if rise > .08:
				var r := clampf(float(row[4])*.42,1.26,1.93)
				gear.rod(foot-(rise+.17)*U,foot,r,STEEL,24,.91)
				gear.post(foot-U*.207,.099,r*1.075,PIPE,24)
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
				if not _at_tubes(s,(prev+p)*.5,prev.distance_to(p)*.5):
					rails.rail(prev,p)
				gear.rod(prev,p,0.046,IRON,5)
			prev = p
			if j in [7,11,19,33,59,75,88,93] and not _at_tubes(s,p,1.4):
				_bitts(gear,p,side,clampf(size,0.76,1.28))
		var german := s.navy=="DE" and s.role!=SeaRegister.DD
		var early := stem + length_m*(0.05 if german else 0.033)
		var late := stem + length_m*windlass
		var rim := shape.sheer(early)
		var out := Vector3.RIGHT*side
		var hawse := Vector3(side*rim.x*0.7,shape.sheer(early+size).y,early+size)
		var bow := Vector3(side*rim.x,rim.y-size*(0.34 if german else 1.42),early)
		_anchor(gear,_seat(shape,bow,out),size,side*(0.65 if german else 0.4))
		var center := Vector3(side*size*1.33,shape.sheer(late).y,late)
		if drums.has(side):
			center = drums[side]
		elif drums.has(0):
			center = drums[0]+side*.48*size*Vector3.RIGHT
		else:
			_capstan(gear,center,size,side)
		_cable_run(gear,shape,hawse,center,size,side)
	var prow := Vector3(0,shape.sheer(stem+.011*length_m).y-.53,stem)
	if s.id=="bismarck":
		_anchor(gear,_seat(shape,prow,Vector3.FORWARD),size,0)
	if s.family=="Bismarck":
		var z := stem+length_m*.971
		var aft := Vector3(-shape.sheer(z).x,shape.sheer(z).y-1.18,z)
		_anchor(gear,_seat(shape,aft,Vector3.LEFT),size*.72,-.42)
	if s.navy=="JP" and s.role!=SeaRegister.DD:
		var radius := .5 if s.role==SeaRegister.BB else (.3 if s.id=="kitakami" else .4)
		_chrysanthemum(gear,_seat(shape,prow,Vector3.FORWARD),radius)
	for side: int in [-1,1]:
		staff(shape,plan,side,rails)
	# A breakwater protects the forward barbette from green water.
	if s.role != SeaRegister.DD:
		var z := breakwater(s)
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
			if not clear or _at_tubes(s,at,.79):
				continue
			if j & 1:
				gear.block(at,Vector3(.74,.18,1.08),IRON,.06)
				gear.block(at+0.17*U,Vector3(.78,.06,1.12),PIPE,.06,1,STEEL)
				gear.box(at+0.25*U,Vector3(.22,.04,.05),IRON)
			else:
				gear.post(at,0.39,0.28,PIPE,10)
				gear.post(at+.39*U,0.10,0.38,STEEL,12,.85)


## Use the same staff for the standing rigging and the flag's hoist.
## Some plans have a raked staff or two stays with no centre pole.
static func staff(shape: SeaArmor, plan: Dictionary, end: int, rails: SeaMesh = null) -> Transform3D:
	var z := shape.extents.position.z if end<0 else shape.extents.end.z
	var reach := shape.extents.size.z*.035
	var heel := z-reach*.35*end
	var p := Vector3(0,shape.sheer(heel).y,heel)
	var tip := Vector3.ZERO
	for bar: Array in plan.spars:
		if absf(float(bar[2])-z)>reach or absf(float(bar[0]))>.87:
			continue
		var a := SeaLayout.vec(bar)
		var b := Vector3(bar[3],bar[4],bar[5])
		if b.y>tip.y and b.y-a.y>maxf(1.36,absf(b.z-a.z)):
			tip = b
			p = a
	if tip == Vector3.ZERO:
		tip = p+Vector3(0,maxf(2.8,reach*.72),end*.53)
		if rails:
			rails.rod(p,tip,.048,STEEL,8,.58)
			for k: int in [-1,1]:
				rails.rod(p+Vector3(k*.65,0,-1.28*end),tip,.012,IRON,4)
	elif rails:
		var height := shape.sheer(heel).y
		if p.y>height:
			var foot := p+(p-tip)*((p.y-height)/(tip.y-p.y))
			rails.rod(foot-.085*U,p,.075,PIPE,8)
	if rails:
		rails.post(tip,.081,.071,SeaColors.CANVAS,8)
	var axis := (tip-p).normalized()
	return Transform3D(Basis(Quaternion(U,axis)),tip-.12*axis)


## Flared bows can be metres narrower below the deck. Seat the casting
## on the shell itself, with the local Z axis pointing out of the hull.
static func _seat(shape: SeaArmor, hint: Vector3, out: Vector3) -> Transform3D:
	var start := hint+7*out
	var surface := hint
	var best := 17.0
	var axis := out
	for zone: SeaArmor.Zone in shape.zones:
		if not zone.mask & SeaArmor.HULL or zone.box.intersects_ray(start,-out)==null:
			continue
		for p: SeaArmor.Plate in zone.plates:
			if p.group!=SeaArmor.HULL:
				continue
			var distance := p.cut(start,-out)
			if distance<best:
				best = distance
				surface = start-out*distance
				if out.x != 0.0 and absf(p.normal.y)<.92:
					axis = p.normal*signf(p.normal.dot(out))
	var right := U.cross(axis).normalized()
	return Transform3D(Basis(right,axis.cross(right),axis),surface)


static func _anchor(gear: SeaMesh, frame: Transform3D, size: float, rake: float) -> void:
	var g := SeaMesh.new()
	var x := Vector3.RIGHT
	var z := Vector3.BACK
	# Cast hawse bolster, elliptical mouth, shank and rocking crown.
	g.rod(-.28*z,.1*z,.6,PIPE,20,.79,1.13,SeaColors.HOLE)
	g.hoop(.089*z,.456*x,.49*U,.06,STEEL,20)
	var crown := -.7*U + .35*z
	g.rod(.083*z,crown,.146,IRON,6,1.14,.77)
	g.box(crown,Vector3(1.44,.32,.45),IRON,.11)
	g.box(crown+.18*z-.07*U,Vector3(1.49,.09,.23),DARK,.05)
	for side: int in [-1,1]:
		var heel := crown + side*.53*x
		var point := heel + .98*U + side*.18*x - .16*z
		g.rod(heel,point,.202,IRON,6,.27,.78)
		var palm := heel+.34*U+side*.09*x
		g.rod(palm,point,.22,IRON,4,.18,.48)
		g.rod(crown+side*.64*x,crown+side*.76*x,.102,PIPE,8)
	gear.stamp(g,frame.rotated_local(z,rake).scaled_local(Vector3.ONE*size))


static func _bitts(gear: SeaMesh, edge: Vector3, side: int, r: float) -> void:
	var at := edge-Vector3.RIGHT*side*r*.69-.09*U
	gear.block(at,r*Vector3(.69,.175,1.48),IRON,.095)
	for k: int in [-1,1]:
		var base := at+r*(Vector3.BACK*.42*k+.17*U)
		gear.post(base,r*.48,r*.212,DARK,12)
		gear.post(base+r*.44*U,r*.061,r*.245,PIPE,12)
		gear.rod(base+.36*r*U,base+r*(.36*U+Vector3.BACK*.35*k),.045*r,IRON,6)
	var eye := edge+r*(.8*Vector3.BACK+.3*U)
	gear.block(eye-.4*r*U,Vector3(.37,.235,1.06)*r,PIPE,.07)
	gear.hoop(eye,Vector3.BACK*.46*r,.207*r*U,r*.08,STEEL,12)


## Each link has a central stud. A stopper takes the load off the
## windlass. The cable turns around the wildcat into the chain locker.
static func _cable_run(g: SeaMesh, shape: SeaArmor, hawse: Vector3, drum: Vector3, size: float, side: int) -> void:
	var x := Vector3.RIGHT*side
	g.rod(hawse-U*.17,hawse+U*.094,.38*size,PIPE,16,1,1.55,SeaColors.HOLE)
	g.hoop(hawse+.106*U,x*(size*.355),Vector3.BACK*(.561*size),.048*size,STEEL)
	var pin := drum+x*(size*.526)
	var run := (pin-hawse).normalized()
	var count := maxi(4,roundi(hawse.distance_to(pin)/(.185*size)))
	for i: int in count:
		var at := hawse.lerp(pin,float(i)/count)
		at.y = shape.sheer(at.z).y + size*(.12+.22*smoothstep(.91,1.0,float(i)/count))
		var across := (U if i & 1 else x)*.062*size
		g.hoop(at,across,run*.118*size,.023*size,DARK,8)
		g.rod(at-across,at+across,.02*size,IRON,5)
	var shoulder := drum+U*(size*.34)
	g.hoop(shoulder,size*.556*x,size*.556*Vector3.BACK,.062*size,DARK,20)
	var locker := drum+Vector3.BACK*(size*1.28)
	locker.y = shape.sheer(locker.z).y+.014
	g.rod(locker-.17*U,locker+.12*U,.218*size,PIPE,10,1,1,SeaColors.HOLE)
	g.rod(shoulder+x*size*.521,locker+.11*U,.065*size,DARK,7)
	var stopper := hawse.lerp(pin,.16)
	stopper.y = shape.sheer(stopper.z).y
	g.block(stopper-.09*U,Vector3(.63,.14,.87)*size,PIPE,.09)
	for end: int in [-1,1]:
		g.block(stopper+.20*size*end*x,Vector3(.109,.322,.62)*size,IRON,.031,.83)
	g.rod(stopper+(.265*U-.33*x)*size,stopper+(.265*U+.33*x)*size,.046*size,PIPE,8)


## Two ranks of sixteen petals on a gilded disc. The 2016 wreck survey
## puts Yamato's diameter at one metre. Destroyers did not carry the crest.
static func _chrysanthemum(g: SeaMesh, frame: Transform3D, r: float) -> void:
	var out := frame.basis.z
	var gold := Color("d9ac52")
	var center := frame.origin + .42*r*out
	g.rod(center-1.25*r*out,center,r*.99,PIPE,32,1,1,Color("926522"))
	for layer: int in 2:
		var face := center+out*r*.077*layer
		for j: int in 16:
			var ray := U.rotated(out,TAU*(j+0.5*layer)/16.0)*r
			var petal := face+ray*.83
			g.rod(face+ray*.17,petal,r*.028,gold,7,5.2,.59)
			g.rod(petal,face+ray*.997,r*.146,gold,7,.36,.59)
	g.rod(center,center+out*r*.199,r*.22,Color("f0c568"),20,.82)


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
		var landing := base+Vector3.BACK*(2.36 if s.family=="South Dakota" else 0.0)
		mesh.ladder(landing-U*reach,landing,Vector3.BACK*.22,steel)
		for i: int in (3 if l>3 else 1):
			var t := (3.07 if s.family=="South Dakota" else .86)+.41*i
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
	# On ships with the main guns forward both masts can be abaft
	# midships. Jackstaffs and ensign staffs don't carry these stays.
	var split := 10.5 if s.family=="South Dakota" else maxf(2.5,s.bridge+.054*s.length)
	var yards: Array[Vector3] = []
	var poles: Array[Vector3] = []
	for bar: Array in plan.spars:
		var a := SeaLayout.vec(bar)
		var b := Vector3(bar[3],bar[4],bar[5])
		var radius: float = bar[6]
		var vertical := b.y - a.y > 0.86*a.distance_to(b)
		if vertical and absf(b.x)<1.9 and absf(b.z)<.4*s.length:
			poles.append(b)
			if b.z < split and b.y > high.y:
				high = b
			elif b.z >= split and b.y > stern.y:
				stern = b
		if vertical and s.family=="Canadian Tribal" and b.z<0 and b.y-a.y>13.0:
			# Tapered lattice below the radar topmast on Haida and Huron.
			for k: int in 4:
				var corner := Vector3(1,0,1).rotated(U,k*PI*.5)
				var other := corner.rotated(U,PI*.5)
				var lo := a+corner*1.074
				var hi := b+corner*.39
				body.rod(lo,hi,.081,steel,9,.728)
				for j: int in range(1,10):
					var p := lo.lerp(hi,j/9.0)
					var q := (a+other*1.074).lerp(b+other*.39,j/9.0)
					body.rod(p,q,.053,PIPE,7)
					body.rod(p-(hi-lo)/9,q,.044,steel,6)
					body.rod(q-(b-a-other*.684)/9,p,.044,steel,6)
			body.box(b,Vector3(1.153,.124,1.104),PIPE,.12)
			rails.ladder(a-Vector3.FORWARD*1.182,b-Vector3.FORWARD*.488,Vector3.RIGHT*.19)
			continue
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
	if absf(flag.z)<.4*s.length:
		if flag.z>=split and flag.y>stern.y:
			stern = flag
		elif flag.z<split and flag.y>high.y:
			high = flag
	if high.y<2.0: high = stern
	if stern.y<2.0: stern = high
	if absf(stern.z-high.z)>5.0 and minf(stern.y,high.y)>.55*maxf(stern.y,high.y):
		for j: int in 4:
			# The upper span on these mainmasts clears a search aerial.
			var tight := s.id in ["missouri","wisconsin"]
			var a := _wire_pin(plan.spars,high,.48+j*1.37)
			var b := _wire_pin(plan.spars,stern,.22+j*.239 if tight else .5+j*.72)
			_cable(rails,a,b,0.24)
	# Signal halyards hang in a fan from each yard to the nearest platform.
	var rotating: bool = plan.gear.any(func(site: Array) -> bool: return site[0] in SeaDirector.TYPES)
	for point: Vector3 in yards:
		var mast := high if absf(point.z-high.z)<absf(point.z-stern.z) else stern
		# Don't rig the bridge stays as yards across a moving foretop.
		var training := rotating and mast==high
		if point.y < .54*mast.y or absf(point.z-mast.z)>9.0 or absf(point.x)<1.25:
			continue
		var tower_brace := s.navy=="FR" and s.role!=SeaRegister.DD and absf(point.x)<4.22
		if training and (point.z < mast.z-1.0 or tower_brace):
			continue
		var anchor_point := Vector3(point.x*.57,point.y*.59,mast.z)
		for row: Array in plan.decks:
			if row[0] < anchor_point.y or row[0] > point.y-3.1:
				continue
			for i: int in range(1,row.size(),3):
				if training and row[i+1]<mast.z-.15:
					continue
				if absf(float(row[i])-point.x*.58)<1.71 and absf(float(row[i+1])-mast.z)<2.9:
					anchor_point = Vector3(row[i],float(row[0])+.82,row[i+1])
		var interval := Vector3.BACK*.23
		# Tie off outboard of the revolving gunsights.
		if training and s.family=="Le Fantasque":
			anchor_point = Vector3(4.25*signf(point.x),10.04,-23.62)
		if s.id=="richelieu" and mast==stern:
			anchor_point = Vector3(4.96*signf(point.x),26.75,29.59)
		if s.id=="grom" and mast==stern:
			anchor_point = Vector3(3.61*signf(point.x),6.65,27.61)
		if s.id=="oktyabrskaya_revolutsiya" and training:
			anchor_point = Vector3(4.38*signf(point.x),19.17,-31.91)
		if s.family=="Yamato" and mast==stern:
			# Tie off on the lower yard above the aft rangefinder.
			if point.y<30:
				continue
			anchor_point = Vector3(2.52*signf(point.x),28.81,mast.z-1.26)
			interval = -.23*signf(point.x)*Vector3.RIGHT
		for j: int in 3:
			_cable(rails,point-Vector3.RIGHT*point.x*.14*j,anchor_point+interval*j,.11)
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


## Follow the rake of the mast, including a stepped or offset topmast.
static func _wire_pin(spars: Array, peak: Vector3, drop: float) -> Vector3:
	var aim := peak-U*drop
	var pin := aim
	var best := 6.25
	for spar: Array in spars:
		if spar[1]>aim.y or spar[4]<aim.y:
			continue
		var a := SeaLayout.vec(spar)
		var b := Vector3(spar[3],spar[4],spar[5])
		if b.y-a.y<=.86*a.distance_to(b):
			continue
		var spot := a.lerp(b,(aim.y-a.y)/(b.y-a.y))
		var d := spot.distance_squared_to(aim)
		if d<best:
			pin = spot
			best = d
	return pin


static func _cable(wire: SeaMesh, a: Vector3, b: Vector3, sag: float) -> void:
	var mid := a.lerp(b,.5)-sag*U
	wire.rod(a,mid,.016,WIRE,4)
	wire.rod(mid,b,.016,WIRE,4)
