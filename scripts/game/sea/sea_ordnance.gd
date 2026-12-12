class_name SeaOrdnance
extends RefCounted
## The local Y axis passes through the training ring. Tubes and mantlets
## are drawn about the measured trunnion, including off-centre cradles.
const U := Vector3.UP
const F := Vector3.FORWARD
const R := Vector3.RIGHT
const STEEL := SeaColors.STEEL
const DARK := SeaColors.DARK
const IRON := SeaColors.IRON
const HOLE := SeaColors.HOLE
const PIPE := SeaColors.PIPE
const ROOF := Color("606368")
const BRASS := Color("a18b64")


## Secondary houses without rated rotating plates. Width, front, back
## and crown of the shield, excluding sights and projecting rangefinders.
const CASES := {
	"GGS001": [4.80,-2.42,4.15,2.31], "GGS002": [4.80,-2.42,4.15,2.31],
	"JGS156": [5.96,-3.04,4.95,3.23], "IGS017": [3.44,-1.89,2.57,2.03],
	"IGS014": [5.43,-3.28,5.51,2.27], "IGS023": [5.43,-3.28,5.51,2.27],
	"IGS080": [6.18,-3.31,5.2,2.71], "IGS015": [4.63,-2.38,3.00,1.93],
	"IGS016": [4.86,-2.43,3.74,2.41], "BGS070": [4.12,-2.06,2.07,1.61],
	"BGS055": [5.12,-2.56,2.56,3.66], "BGS2015": [5.12,-2.56,2.56,3.66],
	"FGS002": [6.14,-2.81,4.11,3.45], "FGS008": [6.14,-2.81,4.11,3.45],
	"FGS003": [4.20,-2.38,3.72,2.96], "FGS052": [6.77,-3.06,4.73,3.29],
}


static func stations(s: SeaSpec) -> Array[SeaSpec.Mount]:
	var result: Array[SeaSpec.Mount] = []
	for site: Dictionary in s.layout.aa:
		var m := SeaSpec.Mount.new()
		m.type = SeaSpec.Battery.AA
		m.number = s.mounts.size()+result.size()+1
		m.pos = SeaLayout.vec(site.pos)
		m.rest = deg_to_rad(site.yaw)
		m.model = site.model
		m.barrels = site.n
		m.mm = site.mm
		m.radius = light_radius(site)
		m.parent = site.parent
		if site.has("donor"):
			m.source_note = "Site from " + str(site.donor)
		if site.has("swap"):
			m.source_note += " · Refit" if m.source_note else "Refit on a measured station"
		if m.parent >= 0:
			var turret := s.mounts[m.parent]
			m.pos = turret.pos + m.pos.rotated(U,turret.rest)
			m.rest += turret.rest
		for tip: Array in site.part.fire:
			m.fire.append(SeaLayout.vec(tip))
		result.append(m)
	return result


static func light_radius(site: Dictionary) -> float:
	return maxf(.65,float(site.part.size[0]))


static func battery(s: SeaSpec, armor: SeaArmor, shared: Dictionary, batch: Dictionary) -> void:
	for i: int in s.mounts.size():
		var m := s.mounts[i]
		if m.hidden or batch.has(m.model) or shared.has(m.model):
			continue
		var body := SeaMesh.new()
		batch[m.model] = body
		var steel := Color("919498") if m.model.begins_with("J") else Color("adb4b4")
		if m.type == SeaSpec.Battery.TORPEDO:
			_torpedo(body,m,steel)
			continue
		var tubes := SeaMesh.new()
		batch[m.model+"/tubes"] = tubes
		var plates: Array = armor.turrets[i]
		var box := _house(body,m,plates,steel)
		var opening := minf(0.0,box.position.z-m.pivot.z)
		_tubes(tubes,m,opening,steel)


static func _house(g: SeaMesh, m: SeaSpec.Mount, plates: Array, steel: Color) -> AABB:
	var id := m.model.get_slice("_",0)
	var shield := id in ["GGS003","GGS004","GGS075","FGS024","BGS127","UGS2001","JGS009","JGS042","JGS158","IGS003","RGS065","AGS007"]
	if shield:
		return _open_gun(g,m,steel)
	if id == "JGS157":
		_blast_shield(g,3.30,2.53,[-.326,.326],.19,steel)
		return AABB(Vector3(-3.3,0,-1.33),Vector3(6.6,2.53,4.63))
	var box := AABB()
	var crown := ROOF if id.begins_with("G") else steel.darkened(.13)
	if plates.is_empty():
		var house: Array = CASES.get(id,[m.radius*1.68,-.83*m.radius,1.08*m.radius,m.height])
		var width := float(house[0])
		var h := float(house[3])
		var d := float(house[2])-float(house[1])
		var center := Vector3(0,0,float(house[1])+d*.5)
		g.post(Vector3.ZERO,.17,width*.471,IRON,22)
		g.block(center+.11*U,Vector3(width,h*.65,d),steel,width*.135,.985)
		g.block(center+U*(.11+h*.65),Vector3(width*.985,h*.35-.11,d*.985),steel,width*.134,.792,crown)
		box = AABB(Vector3(-width*.5,0,house[1]),Vector3(width,h,d))
		if id == "JGS156":
			for side: int in [-1,1]:
				var peak := Vector3(side*2.11,h+.88,1.43)
				g.rod(peak-U*1.1-F*2.86,peak,.038,PIPE,7)
				g.rod(peak-U*1.1+F*1.22,peak,.038,PIPE,7)
				g.rod(peak,peak-U*1.08,.031,STEEL,7)
	else:
		for wall: SeaArmor.Plate in plates:
			var roof := wall.normal.y > .967
			var walls := wall.tag != "TurretDown"
			var shade := (crown if roof else steel) if walls else PIPE
			g.face(wall.v,shade,wall.normal,5 if roof and walls else 4)
			if walls:
				for v: Vector3 in wall.v:
					box = box.expand(v)
	for j: int in g.vertices.size():
		if g.uv[j].x == 4:
			g.uv[j].y = box.end.y-g.vertices[j].y
	if box.size.y>.8 and box.size.x>1.52:
		_house_detail(g,m,box,steel,plates)
	return box


## A rear access hatch, periscopes, cheek ports and an optical rangefinder.
## Anton lacks the projecting rangefinder arms of the three other turrets.
static func _house_detail(g: SeaMesh, m: SeaSpec.Mount, box: AABB, steel: Color, plates: Array) -> void:
	var w := box.size.x*.5
	var h := box.end.y
	var d := box.size.z
	var big := m.mm >= 200
	for tip: Vector3 in m.fire:
		_slot(g,tip,m.mm*.001,box,plates,steel)
	var rf := not m.model.get_slice("_",0) in ["GGM2016","GGM006"] and (big or "_RF" in m.model or m.mm>=150 and m.barrels>=3)
	for side: int in [-1,1]:
		var left := side*R
		var pane := Vector3(side*w*.9,m.pivot.y+.34,box.position.z)
		if big:
			for j: int in 2:
				var p := pane + (0.46*j-0.22)*U
				var front := _intersection(plates,p+F*1.7,-F)
				if front < INF:
					p.z += front-1.7
					g.box(p,Vector3(.27,.34,.18),IRON,.032)
					g.box(p+F*.106,Vector3(.179,.25,.03),HOLE)
					g.box(p+.188*U+.073*F,Vector3(.34,.055,.26),steel)
		var eye := Vector3(left.x*w*.73,h,box.get_center().z-.12*d)
		var drop := _intersection(plates,eye+U,-U)
		if drop < INF:
			eye.y += 1.0-drop
		var height := .27 if big else .15
		g.post(eye-.13*U,.19,.19 if big else .135,PIPE,14)
		g.post(eye+.05*U,height,.125 if big else .088,DARK,12)
		g.rod(eye+height*U,eye+height*U+F*.19,.112,IRON,10,1,1,HOLE)
		if big:
			var top := eye-.035*U
			g.rod(top-F*.26,top-F*.3+U*.26,.027,steel)
			g.rod(top-F*.3+U*.26,top+F*.24+U*.26,.022,steel)
			g.rod(top+F*.24+U*.26,top+F*.25,.027,steel)
			for j: int in 8:
				var p := R*side*w*1.16+U*.28+Vector3.BACK*(box.position.z+d*(.32+.075*j))
				var dist := _intersection(plates,p,-left)
				if dist>w*.55:
					continue
				p -= left*dist
				g.rod(p-left*.024,p+left*.1,.044,PIPE,6)
				g.rod(p-F*d*.064,p,.021,steel,5)
		var port := Vector3(0,h*.68,box.end.z-.22*d)
		if rf:
			var end := left*maxf(w*1.09,m.radius*.94)
			g.rod(port+left*w*.69,port+end,.105*h,IRON,14)
			var arm := Vector3(.235*w,.323*h,.185*d)
			g.block(port+end-arm.y*.5*U,arm,steel,.13,0.91)
			var at := port+end+F*arm.z*.49
			g.rod(at,at+F*.15,.097*h,PIPE,14,.9,1,HOLE)
			g.rod(at+F*.152,at+F*.166,.071*h,SeaColors.GLASS,14)
			g.box(port+end+U*arm.y*.49,Vector3(arm.x*.94,.062,arm.z*.91),ROOF,.06)
			for dy: float in [-.38,.38]:
				var clip := at + U*arm.y*dy + left*arm.x*.42
				g.rod(clip-F*.046,clip+F*.075,.051,IRON,6)
		# Follow the changes of slope at the shoulder. A fixed vertical
		# ladder would float free of a sloped turret roof.
		var from := Vector3(left.x*(w+1.6),0,box.end.z-.349*d)
		var prev := Vector3.ZERO
		for j: int in range(1,ceili(h/.32)):
			from.y = j*.32
			var along := _intersection(plates,from,-left)
			if along == INF:
				along = 1.62 + .16*w*smoothstep(.64,1.0,from.y/h)
			var rung := from - left*(along-.087)
			if j>1:
				for k: int in [-1,1]:
					g.rod(prev+k*.23*F,rung+k*.23*F,.022,PIPE,5)
			g.rod(rung-.245*F,rung+.245*F,.019,IRON,5)
			prev = rung
		if plates.size() and m.mm<180:
			# Auxiliary sight flaps and roof hatches alongside the mantlets.
			var source := Vector3(side*w*.86,m.pivot.y,box.position.z-1.3)
			var distance := _intersection(plates,source,-F)
			if distance<INF:
				var slit := source-F*distance
				g.box(slit,Vector3(.31,.41,.19),IRON,.038)
				g.box(slit+F*.093,Vector3(.24,.31,.08),HOLE)
				g.box(slit+F*.154+U*.24,Vector3(.42,.08,.42),steel,.035)
			var cap := Vector3(side*w*.48,h+.18,box.end.z-.32*d)
			distance = _intersection(plates,cap,-U)
			if distance<.42:
				cap -= distance*U
				g.block(cap-.042*U,Vector3(.52,.089,.51),PIPE,.07)
				g.block(cap+.046*U,Vector3(.46,.045,.45),steel,.048)
				g.rod(cap+.096*U-.071*R,cap+.096*U+.071*R,.022,IRON)
	var door := Vector3(0,h*.44,box.end.z)
	g.box(door,Vector3(.91,minf(1.57,h*.64),.085),IRON,.04)
	g.box(door-.056*F,Vector3(.82,minf(1.5,h*.58),.075),steel,.054)
	g.hoop(door-.13*F,.127*R,.127*U,.018,PIPE,10)
	for y: float in [-.35,.35]:
		g.box(door+.4*R+U*y-.07*F,Vector3(.15,.089,.1),PIPE)


## Steel lip and dark slide around a gun port. Each edge follows the
## actual slope of the cheek while the barrel moves independently.
static func _slot(g: SeaMesh, tip: Vector3, r: float, box: AABB, plates: Array, steel: Color) -> void:
	if plates.is_empty():
		return
	var low := maxf(.18, tip.y-2.31*r)
	var high := minf(box.end.y-.064,tip.y+maxf(.81,2.86*r))
	var prev := PackedVector3Array()
	for j: int in 9:
		var y := lerpf(low,high,float(j)/8)
		var half := r * (1.15 if j in [0,8] else 1.76)
		var row := PackedVector3Array()
		for side: int in [-1,1]:
			var start := Vector3(tip.x+half*side,y,box.position.z-1.0)
			var dist := _intersection(plates,start,-F)
			if dist > 1.0+.55*box.size.z:
				break
			row.append(start-F*(dist-.037))
		if row.size()==2 and prev.size()==2:
			g.face([prev[0],prev[1],row[1],row[0]],IRON.darkened(.18),F)
			for i: int in 2:
				g.rod(prev[i],row[i],.036,steel,6)
				if j%2:
					g.rod(row[i],row[i]+F*.072,.03,PIPE,6)
			if j==8:
				g.rod(row[0],row[1],.046,steel)
		prev = row


static func _intersection(plates: Array, from: Vector3, ray: Vector3) -> float:
	var dist := INF
	for plate: SeaArmor.Plate in plates:
		dist = minf(dist,plate.cut(from,ray))
	return dist


static func _open_gun(g: SeaMesh, m: SeaSpec.Mount, steel: Color) -> AABB:
	var r := m.radius
	var y := m.pivot.y
	g.post(Vector3.ZERO,.2,r*.82,IRON,18)
	g.post(U*.2,maxf(.2,y-.18),r*.36,PIPE,14,.77)
	var base := m.pivot
	g.rod(base-.73*r*R,base+.73*r*R,.25,IRON,14)
	for side: int in [-1,1]:
		var edge := base+side*.73*r*R
		g.box(edge-.36*U,Vector3(.31,.92,1.57),PIPE,.082)
		_wheel(g,edge+side*.24*R-F*.42,.31)
		g.rod(edge-.26*side*R,edge+.23*side*R,.321,steel,14,1,1,PIPE)
		g.rod(edge+.22*side*R,edge+.29*side*R,.155,IRON,10,1,1,steel)
		var back := edge-.93*F-.91*U
		g.block(back,Vector3(.47,.43,.54),steel,.085)
		g.post(back+.39*U,.13,.096,BRASS,9)
		g.rod(edge+F*.33,edge+F*.55+U*.51,.079,PIPE)
		g.rod(edge+F*.38+U*.48,edge+F*.92+U*.49,.104,IRON,9,1,1,HOLE)
		_seat(g,Vector3(side*.6*r,.26,.96),.55)
		if not m.model.begins_with("AGS007"):
			var a := Vector3(side*.34*r,.25,-.63*r)
			var b := Vector3(side*.88*r,.25,-.52*r)
			var h := U*(y+.33)-.19*F
			g.face([a,b,b+h,a+h],steel,F,4)
			g.face([b,b-r*.77*F,b-r*.77*F+h*.85,b+h],steel,side*R,4)
			g.rod(a+h,b+h,.054,STEEL,6)
			if m.model.begins_with("GGS"):
				g.face([a+h,b+h,b+h-F*r*.54+.079*U,a+h-F*r*.54+.079*U],steel,U,4)
				g.rod(b+h,b+h-F*r*.71,.041,PIPE,6)
				g.box(a.lerp(b,.57)+h*.73,Vector3(.22,.16,.12),IRON,.022)
	return AABB(Vector3(-r,0,-.53*r),Vector3(2*r,y+.72,1.34*r))


## Rolled canvas sleeves, jacket, chase, reinforcing collars and a black
## bore. The last lip ends exactly at the shell origin for that tube.
static func _tubes(mesh: SeaMesh, m: SeaSpec.Mount, front: float, steel: Color) -> void:
	var r := m.mm*.001
	var navy_color := Color("8b8c88") if m.model.begins_with("J") else steel
	var cloth := Color("6b6662") if m.model.begins_with("A") and m.mm>=250 else Color("cbc9bf")
	for i: int in m.barrels:
		var end := m.fire[i]-m.pivot
		var base := Vector3(end.x,end.y,0)
		var length_m := -end.z
		var lip := clampf(-front+4.74*r,0,length_m*.43)
		mesh.box(base-.53*F,Vector3(2.8*r,2.73*r,1.16),IRON,r*.32)
		mesh.rod(base-.18*F,base+.45*length_m*F,r*1.36,navy_color,20,.86)
		if m.mm >= 127 and not m.model.begins_with("JGS157"):
			var stub := base+F*maxf(0,-front-1.85*r)
			var sleeve := base+F*lip
			_sleeve(mesh,stub,sleeve,r,cloth)
			mesh.rod(sleeve,sleeve+F*r*.29,1.54*r,PIPE,20,.96)
			mesh.rod(sleeve+r*.28*F,sleeve+r*.39*F,1.45*r,steel,20)
		else:
			var recoil := base+U*r*2.29
			mesh.rod(recoil-F*.91,recoil+F*1.31,r*.95,steel,13)
			mesh.rod(recoil+F*1.12,recoil+F*1.63,r*.43,PIPE,10)
			for z: float in [-.79,.06,.87]:
				mesh.rod(recoil+F*z,recoil+F*(z+.092),r,PIPE,10)
			mesh.box(base-F*.88,Vector3(r*3.58,r*3.93,.42),steel,r*.38)
			mesh.rod(base-.72*F,base-1.18*F,r*1.42,PIPE,11,1,1,DARK)
		var shoulder := base+F*.433*length_m
		mesh.rod(shoulder,shoulder+F*.43*r,1.21*r,PIPE,20,.955)
		mesh.rod(shoulder,end-F*.31*r,1.062*r,navy_color,20,.704)
		mesh.rod(end-F*.54*r,end,.789*r,navy_color,24,1.03,1,PIPE)
		mesh.rod(end-F*.002,end+F*.001,.5*r,HOLE,24,1,1,HOLE)


## The mantlet is clamped at the front and gathered over the barrel
## jacket. Gravity pulls the folds down between the two attachment rings.
static func _sleeve(g: SeaMesh, from: Vector3, to: Vector3, r: float, cloth: Color) -> void:
	var offset := g.vertices.size()
	const N := 36
	for j: int in 11:
		var t := j*.1
		var f := pow(t,.65)
		var weight := sin(PI*t)
		var p := from.lerp(to,t)-U*r*weight*.46
		var vertical := lerpf(3.39,1.41,f)
		var horizontal := lerpf(1.91,1.41,f)
		for i: int in N:
			var a := TAU*i/N
			var x := cos(a)
			var y := sin(a)
			var corner := lerpf(.57,1.0,f)
			var arc := Vector3(signf(x)*pow(absf(x),corner)*horizontal,signf(y)*pow(absf(y),corner)*vertical,0)
			var bend := a+.128*sin(a*2.0+t*3.0)+.097*cos(6*t+a)
			var gather := (sin(bend*9)+0.57*sin(15*bend+4.3*t))*.078*(.34+.88*weight)
			g.vertices.append(p+r*arc*(1+gather))
			g.normals.append(Vector3.ZERO)
			g.colors.append(cloth*(.96+gather*.8))
			g.uv.append(Vector2(6,t))
			if j:
				var k := offset+j*N+i
				var b := k+1 if i+1<N else k-N+1
				g.indices.append_array([k-N,b-N,k,k,b-N,b])
	for j: int in 11:
		for i: int in N:
			var k := offset+j*N+i
			var left := k-1 if i>0 else k+N-1
			var right := k+1 if i+1<N else k-N+1
			var across := g.vertices[right]-g.vertices[left]
			var along := g.vertices[k+N if j<10 else k]-g.vertices[k-N if j else k]
			g.normals[k] = along.cross(across).normalized()


static func _torpedo(g: SeaMesh, m: SeaSpec.Mount, steel: Color) -> void:
	var r := m.mm*.000547
	var base := U*minf(.44,m.fire[0].y)
	g.rod(Vector3.ZERO,base,minf(m.radius*.8,1.73),IRON,20)
	for j: int in m.barrels:
		var rear := m.trunnion(j)
		var nose := m.tip(j,0)
		g.rod(rear,nose,r,PIPE,14,1,1,HOLE)
		g.rod(rear,rear-.13*F,r*.9,steel,14,.82)
		for f: float in [.06,.29,.61,.87,.987]:
			var p := rear.lerp(nose,f)
			g.rod(p,p+F*.075,r*1.059,steel,12,1,1,IRON)
		# Breech dogs, air line and a separate valve on each tube.
		g.rod(rear+U*r,rear.lerp(nose,.42)+U*r,.037,BRASS,6)
		var valve := rear+U*r+F*.33
		g.post(valve,.14,.087,IRON,8,.73)
		g.hoop(valve+.14*U,.108*R,.108*F,.017,BRASS,9)
		for side: int in [-1,1]:
			g.box(rear+side*R*r*.91,Vector3(.091,.17,.22),IRON,.018)
		g.rod(rear-F*.13,rear-F*.18,.082,PIPE,8,1,1,DARK)
	var width := absf(m.fire[0].x-m.fire[-1].x)+2*r
	if m.model.begins_with("J") and m.height>1.81:
		_tube_shield(g,m,steel)
	else:
		var top := U*(m.fire[0].y+r)
		var rise := clampf(m.height-top.y,.5,1.32)
		g.block(top,Vector3(width,.11,.45),steel,.09)
		g.block(top,Vector3(.44,rise*.66,.38),steel,.073)
		g.post(top+U*rise*.59,rise*.34,.084,PIPE)
		var sight := top+U*(rise-.096)
		g.rod(sight-F*.14,sight+F*.4,.091,IRON,10,1,1,HOLE)
		for side: int in [-1,1]:
			var at := top + side*(width*.5+.21)*R
			g.block(at-top*.7,Vector3(.46,.07,1.93),PIPE,.11)
			g.rod(top+.12*U,at+.12*U,.061,IRON,8)
			_wheel(g,at+.12*U,.24)
			_seat(g,at-top*.63-F*.56,.49)
			g.rod(at-.69*F+.28*U,at-.74*F-top*.62,.029,STEEL)
			g.rod(at-.74*F-top*.61,top*.32,.038,IRON)


## The Type 93 mounts differ in shield size and in the position of the
## trainer's shelter. Kitakami's port and starboard shields are handed.
static func _tube_shield(g: SeaMesh, m: SeaSpec.Mount, steel: Color) -> void:
	var id := m.model.get_slice("_",0)
	var p := Vector3(0,0,.11)
	var w := m.radius-.12
	var d := 4.7
	match id:
		"JGT171": p.x = -.09
		"JGT036":
			p.z = .56
			d = 5.22
		"JGT077","JGT078":
			p = Vector3(.31 if id=="JGT077" else -.31,0,1.22)
			w = 2.13
			d = 3.07
	var high := m.height-.39
	g.block(p+.22*U,Vector3(2*w,high-.66,d),steel,.46)
	g.block(p+(high-.44)*U,Vector3(2*w,.44,d),steel,.46,.84)
	var roof := p+high*U
	g.block(roof,Vector3(1.48,.31,d*.55),steel,.12,.93)
	for j: int in [-1,0,1]:
		var at := roof+.303*U+F*d*.155*j
		g.post(at,.046,.166,PIPE,12)
		g.post(at+U*.044,.035,.128,steel,12)
	for side: int in [-1,1]:
		var wall := roof+R*side*w-.75*U
		g.box(wall,Vector3(.042,.58,.59),PIPE)
		g.box(wall+R*side*.031,Vector3(.046,.53,.54),steel)
		for end: int in [-1,1]:
			var port := wall+F*end*d*.26+.09*U
			g.box(port,Vector3(.078,.29,.26),HOLE)
			g.box(port+U*.153,Vector3(.27,.053,.31),steel)
			var hatch := roof+R*side*w*.56+F*end*d*.26
			g.block(hatch,Vector3(.49,.066,.47),PIPE,.052)
			g.block(hatch+.062*U,Vector3(.43,.045,.41),steel,.038)
			g.rod(hatch+.115*U-.126*F,hatch+.115*U+.126*F,.025,IRON)
		var edge := roof+R*side*w*.78
		g.rod(edge+F*.32*d+.055*U,edge-F*.32*d+.055*U,.026,PIPE)
		for j: int in [-1,0,1]:
			g.post(edge+j*F*.31*d,.082,.028,IRON,6)


static func lights(s: SeaSpec, shared: Dictionary, batch: Dictionary) -> void:
	for site: Dictionary in s.layout.aa:
		var key: String = site.model
		if shared.has(key) or batch.has(key):
			continue
		var mesh := SeaMesh.new()
		batch[key] = mesh
		_light(mesh,site)


static func _light(g: SeaMesh, site: Dictionary) -> void:
	var shape: Dictionary = site.part
	var name: String = site.model
	var n: int = site.n
	var r := light_radius(site)
	var direction := SeaLayout.vec(shape.aim).normalized()
	var center := Vector3.ZERO
	for p: Array in shape.fire:
		center += SeaLayout.vec(p)
	center /= float(n)
	var rocket: bool = site.mm == 178
	var reach := 1.6 if rocket else maxf(.41,center.z/minf(-.014,direction.z))
	var hub := center-direction*reach
	var h := maxf(.52,hub.y)
	var plated := "closed" in name
	var single := n==1
	var base := minf(.51,r*.56) if single else r*.81
	g.post(Vector3.ZERO,.14,base,IRON,14)
	g.post(.13*U,h*.77,(.18 if single else .41)*base,PIPE,12,.69)
	g.post((h*.71)*U,h*.225,(.27 if single else .37)*base,IRON,12)
	g.rod(hub-R*.49*base,hub+R*.49*base,.135,PIPE,10)
	for side: int in [-1,1]:
		var x := side*R
		var a := x*base*.45
		g.rod(a+U*.15,hub+a,.043 if single else .09,STEEL,6)
		if not single:
			g.block(a+U*.39,Vector3(.23,h*.52,.59),PIPE,.075)
			_seat(g,base*(.66*x-.47*F),.5)
			_wheel(g,hub+x*base*.62-F*.22,.19)
		if not plated and (("Oerlikon" in name and n<3) or ("Bofors" in name) or ("Flack" in name)):
			var left := x*.09 + F*r*.36 + U*h*.27
			var right := left + x*(.62*r) - F*.12*r
			g.face([left,right,right+U*.69*h,left+U*.78*h],STEEL,F,4)
	if plated:
		_blast_shield(g,r,1.54,[-.277,0,.277],.074,Color("8c9399"))
	for a: Array in shape.fire:
		var end := SeaLayout.vec(a)
		var pivot := end-reach*direction
		if rocket:
			g.rod(pivot,end,.095,PIPE,10,1,1,HOLE)
			continue
		var radius := .014+.00071*float(site.mm)
		g.rod(pivot-.31*direction,end,radius,IRON,10,.77,1,HOLE)
		g.rod(pivot,pivot+direction*reach*.37,radius*1.66,DARK,10,.94)
		g.rod(end-direction*.12,end,radius*.9,DARK,10,1.52,1,HOLE)
		g.rod(pivot-.42*direction,pivot+.14*direction,radius*2.12,IRON,5)
		g.box(pivot+U*.077,Vector3(.11,.32,.22),DARK,.02)
		g.rod(pivot+U*.106-direction*.09,pivot+U*.106+direction*.366,.04,STEEL,7)
		g.rod(pivot-.31*direction,pivot-.45*direction,radius*2.56,PIPE,7)
		g.rod(pivot,pivot-.18*U-.13*direction,.035,BRASS,6)
		if n == 1 or "Oerlikon" in name:
			g.rod(pivot+U*.14-.077*R,pivot+U*.14+.077*R,.146,DARK,12,1,1,PIPE)
	if not rocket:
		var at := hub+U*.33+R*(.169 if single else .58*base)
		g.rod(at-U*.37,at,.015,PIPE,5)
		g.hoop(at,.09*R,.09*U,.008,IRON,10)
		g.rod(at-.11*R,at+.11*R,.005,DARK,4)


## The Japanese enclosed mounts have a curved blast screen. Leave real
## slots through the front and crown so the barrels can elevate through it.
static func _blast_shield(g: SeaMesh, radius: float, h: float, slots: Array, half_slot: float, steel: Color) -> void:
	var w := radius*.81
	g.post(Vector3.ZERO,.17,radius,steel,28)
	g.post(.09*U,.083,radius*1.009,PIPE,28)
	var ends := PackedFloat32Array([-w])
	for center: float in slots:
		ends.append(center-half_slot)
		ends.append(center+half_slot)
	ends.append(w)
	# Work in yz sections. The outboard cheek turns down at the edge.
	for i: int in range(0,ends.size(),2):
		var prev := PackedVector3Array()
		for j: int in 10:
			var t := float(j)*PI/18.0
			var row := PackedVector3Array()
			for k: int in 2:
				var x := ends[i+k]
				var side := absf(x)/w
				var at := Vector3(x, .16+(.99-.21*side)*h*sin(t), radius*(.12-(.63-.16*side)*cos(t)))
				row.append(at)
				if j:
					var old := prev[k]
					g.face([old,at,Vector3(x,.17,at.z),Vector3(x,.17,old.z)],steel.darkened(.24),-R if k==0 else R)
					g.rod(old,at,.024,PIPE,6)
			if j:
				g.face([prev[0],row[0],row[1],prev[1]],steel,F+U,4)
			prev = row
	var size := Vector3(w*2.0,.71*h,radius*.85)
	var rear := Vector3(0,.15,.48*radius)
	g.block(rear,size,steel,w*.34,.96)
	g.block(rear+U*size.y,Vector3(size.x*.96,.21*h,size.z*.96),steel,w*.32,.75)
	g.post(rear+U*.90*h,.067,w*.16,PIPE,12)
	for side: int in [-1,1]:
		var p := side*w*R+U*.49*h
		g.rod(p,p+side*.023*R,.059*h,IRON,9,1,1,HOLE)
		g.box(p-F*.33*radius,Vector3(.085,.17*h,.151*radius),PIPE,.03)


static func _seat(g: SeaMesh, p: Vector3, h: float) -> void:
	g.post(p,h,.044,PIPE)
	g.post(p+h*U,.075,.19,DARK,10)
	g.box(p+(h+.116)*U-.159*F,Vector3(.32,.22,.051),IRON,.027)


static func _wheel(g: SeaMesh, p: Vector3, r: float) -> void:
	g.hoop(p,U*r,F*r,.022,IRON,11)
	g.rod(p-U*r,p+U*r,.019,PIPE,5)
	g.rod(p-F*r,p+F*r,.018,PIPE,5)
	g.rod(p,p+R*.094,.045,BRASS,8)
