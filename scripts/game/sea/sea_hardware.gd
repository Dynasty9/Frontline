class_name SeaHardware
extends RefCounted
## Fittings built to the measured envelopes of the individual ship.
## Small, repeated fittings are stamped into a single draw call per batch.

const BRASS := Color("a58452")
const MAHOGANY := Color("733f2d")
const CREAM := Color("e1dac7")
const NAVY := Color("2e404e")
const STEEL := SeaColors.STEEL
const IRON := SeaColors.IRON
const PIPE := SeaColors.PIPE
const DARK := SeaColors.DARK
const HOLE := SeaColors.HOLE
const GLASS := Color("253742")
const R := Vector3.RIGHT
const U := Vector3.UP
const F := Vector3.FORWARD
const O := Vector3.ZERO
const LARGE := ["dome","finder","director","catapult","crane","davit","lamp","launch","cutter","radar","dish","screw","screw4","horns","floatplane"]


static func equip(s: SeaSpec, plan: Dictionary, large: bool, batch: Dictionary) -> void:
	var cache := {}
	for row: Array in plan.gear + ([] if large else plan.wall):
		var part: String = row[0]
		if (part in LARGE) != large or part=="capstan":
			continue
		if part in ["radar","dish","horns"] and (s.year < 1939 or s.navy=="JP" and s.year<1943):
			continue
		var dims := Vector3(row[4],row[5],row[6])
		var source: SeaMesh = cache.get([part,dims])
		if not source:
			source = SeaMesh.new()
			if large:
				_appliance(source,dims,part,s.navy)
			else:
				_fittings(source,dims,part)
			cache[[part,dims]] = source
		var angles := Vector3.ZERO
		if row.size()>7: angles.y = deg_to_rad(row[7])
		if row.size()>8: angles.x = deg_to_rad(row[8])
		if row.size()>9: angles.z = deg_to_rad(row[9])
		var t := Transform3D(Basis.from_euler(angles),Vector3(row[1],row[2],row[3]))
		if part == "finder" and s.family == "Bismarck" and t.origin.y>30:
			t.origin.y -= .54
		if part == "lamp":
			t.basis *= Basis(U,PI)
		var key := "@equipment" if large else "@fittings"
		if row.size()>10:
			key = "@roof%d/%s" % [row[10],key]
		if not batch.has(key):
			batch[key] = SeaMesh.new()
		var mesh: SeaMesh = batch[key]
		mesh.stamp(source,t)


static func _fittings(g: SeaMesh, dims: Vector3, part: String) -> void:
	var x := R*dims.x*.5
	var y := U*dims.y*.5
	var z := F*dims.z*.5
	var r := minf(dims.x,dims.z)*.5
	match part:
		"duct":
			g.block(-y,dims*Vector3(1,.47,1),STEEL,.055,.76)
			g.block(-.15*y,dims*Vector3(.8,.557,.78),STEEL,.076)
			g.box(-.07*y,dims*Vector3(1.12,.046,1.16),PIPE,.045)
			var hood := .61*y
			g.box(hood,dims*Vector3(.92,.378,.96),STEEL,.083)
			g.box(hood+.975*z,Vector3(.765*dims.x,.247*dims.y,.045),PIPE)
			for j: int in 7:
				g.box(hood+1.032*z+float(j-3)*.08*y,Vector3(.78*dims.x,.044,.087),STEEL)
			g.rail(x*.95+.98*z,-x*.95+.98*z,.66)
		"whip":
			g.rod(-y,y,.027,IRON,6,.38)
			g.rod(-y,-.82*y,x.x,PIPE,10,.32)
		"loop":
			g.rod(-y,y*.33,.04,STEEL)
			g.hoop(y*.36,x,.64*y,.015,PIPE,13)
			g.hoop(y*.36,z,.64*y,.015,PIPE,13)
		"tripod":
			for delta: Vector3 in [z,-.76*z-x,-.76*z+x]:
				g.rod(-y+delta,.88*y,.032,PIPE,6,.74)
				g.rod(-.18*y+delta*.54,.45*y,.017,STEEL)
			g.rod(-x*.55-.44*z-.12*y,x*.55-.44*z-.12*y,.029,PIPE)
			g.post(.83*y,.23*y.y,.036,STEEL)
		"belay":
			var long := x if dims.x > dims.z else z
			var pole := z if dims.x > dims.z else x
			for j: int in range(-1,2):
				g.hoop(float(j)*pole*.54,long*.87,y*.88,minf(.043,r*.27),Color("b1a993"),10)
			g.rod(y*.65-long,y*.65+long,.057,PIPE)
		"net":
			var along := x if dims.x > dims.z else z
			var across := z if dims.x > dims.z else x
			var count := maxi(3,ceili(along.length()*8.4))
			for i: int in count:
				var at := along*((float(i)+.5)*2/count-1)
				g.rod(at-y*.91,at+y*.91,.103,Color("8c7658"),7)
				for k: int in [-1,1]:
					g.rod(at+across*k-y,at+across*k+y,.018,PIPE,4)
			for k: int in [-1,1]:
				for j: int in range(-1,2):
					g.rod(-along+across*k+y*j,along+across*k+y*j,.025,STEEL,5)
		"reserve":
			g.rod(z,-.83*z,r,STEEL,14,.83)
			g.rod(.92*z,z,r,DARK,14,.24)
			g.rod(-.84*z,-z,r*.82,BRASS,12,.26)
			g.box(-z*.88,Vector3(dims.x,.04,.37),IRON)
			g.box(-z*.88,Vector3(.04,dims.y,.37),IRON)
		"stair":
			var slope := y + z
			for side: int in [-1,1]:
				var a := side*x - slope
				var b := side*x + slope
				g.rod(a,b,.043,PIPE,6)
				g.rod(a+.73*U,b+.73*U,.023,STEEL,5)
				for pos: Vector3 in [a, side*x, b]:
					g.rod(pos,pos+.73*U,.021,STEEL,5)
			var steps := maxi(2,roundi(dims.y/.265))
			for i: int in steps:
				var mid := slope * ((i+.52)*2.0/steps-1.0)
				var depth := F*maxf(.093, dims.z*.55/steps)
				g.face([mid-x-depth,mid+x-depth,mid+x+depth,mid-x+depth],PIPE,U)
				g.rod(mid-x-depth,mid+x-depth,.022,STEEL,4)
		"pane":
			# Raised drip edge, dark gasket and recessed glazing.
			g.box(O,dims+Vector3(.114,.092,.02),PIPE,.029)
			g.box(F*.045,dims+Vector3(.028,.021,.012),HOLE,.025)
			var edge := .106*F
			g.face([edge-x-y,edge+x-y,edge+x+y,edge-x+y],GLASS,F,8)
			g.box(y+.072*U+.043*F,Vector3(dims.x+.14,.046,.238),STEEL,.018)
			g.rod(-x-y+.12*F,x-y+.12*F,.021,IRON,5)
		"port":
			var half := dims.x*.5
			g.rod(-.047*F,.051*F,half+.051,PIPE,14,.94,1,IRON)
			g.rod(.051*F,.066*F,half,IRON,16,1,1,HOLE)
			g.rod(.069*F,.076*F,half*.84,GLASS,14)
			g.rod(y+.019*U-.78*x,y+.019*U+.78*x,.033,STEEL,5)
		"ladder":
			g.ladder(.19*F-y,.19*F+y,.91*x)
			for i: int in [-1,1]:
				g.rod(.183*F+i*x-y,i*x-y,.04,IRON,6)
				g.rod(.183*F+i*x+y,i*x+y,.04,IRON,6)
		"drain":
			g.rod(.125*F-y,.125*F+y,.053,PIPE,8)
			for j: int in range(-1,2):
				g.post(.125*F+y*.92*j,.088,.072,STEEL,9)
			g.rod(.125*F+y,y-.06*F,.049,PIPE,8)
			g.rod(.12*R-y,.12*R+y,.019,IRON,5)
		"door":
			g.box(O,dims+Vector3(.082,.094,0),IRON,.041)
			g.box(.06*F,dims,STEEL,.043)
			for j: int in range(-1,2):
				var height := y*j*.79
				g.rod(x+height+.08*F-.07*U,x+height+.08*F+.07*U,.045,PIPE,7)
				g.box(-x+height+.13*F,Vector3(.19,.038,.029),IRON)
			g.rod(.08*F,.19*F,.057,PIPE,8)
			g.hoop(.19*F,.148*R,.148*U,.016,IRON,10)
			g.rod(.19*F-.148*R,.19*F+.148*R,.015,PIPE,5)
			g.rod(.19*F-.148*U,.19*F+.148*U,.015,PIPE,5)
			g.box(-y+.13*F,Vector3(.89,.061,.34),IRON,.043)
		"louver":
			g.box(O,dims,IRON,.026)
			for j: int in 7:
				var p := F*.11+U*dims.y*(float(j)/7-.5)
				g.face([p-x,p+x,p+x-.086*F+.084*U,p-x-.086*F+.084*U],STEEL,F)
		"hatch","locker":
			g.box(O,dims,STEEL,minf(.067,r*.21))
			g.box(y*.74,dims*Vector3(1.015,.085,1.015),PIPE)
			if dims.length()>.74:
				g.rod(y*1.07-x*.22,y*1.07+x*.22,.024,IRON,5)
				for i: int in [-1,1]:
					g.box(i*x*.65+z+.5*y,Vector3(.06,.12,.045),IRON)
		"vent","cowl":
			g.rod(-y,y*.56,r*.67,PIPE,9)
			g.rod(.18*y,.42*y,r*.81,DARK,10)
			g.rod(.42*y,y,r,STEEL,12,.87)
			if part=="cowl":
				g.rod(.62*y,.54*y+z,r*.64,STEEL,10,1.15,1,HOLE)
		"reel":
			var end := x*.88 if dims.x>dims.z else z*.88
			var radius := minf(r,y.y*.91)
			g.rod(-end,end,radius*.68,Color("665340"),10)
			for side: int in [-1,1]:
				var a := end*side
				g.rod(a*.89,a,radius,IRON,10,1,1,PIPE)
				g.rod(a*.98,a*1.11,radius*.25,IRON,8)
				g.rod(a-y,a,radius*.16,STEEL,5)
		"life":
			var a := z if dims.x<dims.z else x
			g.hoop(O,a*.82,y*.82,.075,Color("b13c25"),16,true)
		"raft":
			_raft(g,dims)
		"sight":
			g.rod(-y,y*.75,r*.26,PIPE,8,.9)
			g.rod(.49*y,.61*y,r*.41,DARK,8)
			for side: int in [-1,1]:
				var p := side*x*.38+y*.61
				g.rod(p-.71*z,p+.92*z,r*.26,IRON,8,1.41,1,GLASS)
				g.rod(p-.5*z,p-.9*z,r*.24,HOLE,7)
		"bitts":
			g.box(-y*.85,dims*Vector3(1,.15,1),IRON)
			for side: int in [-1,1]:
				var p := (x if dims.x>dims.z else z)*side*.49
				g.rod(p-y,p+y,.45*r,PIPE,9)
				g.rod(p+y*.8,p+y,r*.6,STEEL,9)
		"light":
			g.rod(-y,y,r*.58,PIPE,7)
			g.rod(y*.42,y*.42+z,r*.69,DARK,9,1.05,1,CREAM)
		"steps":
			var along := z if dims.z>dims.x else x
			g.ladder(-along,along,(x if dims.z>dims.x else z)*.9)
		"bell":
			g.rod(-y,.42*y,r,BRASS,9,.44)
			g.rod(.39*y,y,r*.15,IRON,6)
		"float":
			g.rod(-z,z,.34*dims.y,PIPE,10,.58)
			g.box(-z*.47,Vector3(dims.x,.053,.41*dims.z),IRON,.11)
			g.box(z*.62,Vector3(dims.x*.49,.03,.22*dims.z),STEEL,.085)
		"flask","depth":
			if part=="depth" and dims.z>dims.x*2.16 and dims.z>2.04:
				for k: int in [-1,1]:
					g.box(k*x-y*.56,Vector3(.095,.19,dims.z),PIPE)
					g.rail(k*x-z-y*.52,k*x+z-y*.52,dims.y*.61)
				var count := maxi(3,roundi(dims.z/.55))
				for j: int in count:
					var pos := ((float(j)+.5)*2/count-1)*z
					g.rod(pos-x*.83,pos+x*.83,.27,PIPE,11)
					g.rod(pos-x*.87,pos+x*.87,.088,DARK,9)
				return
			var end := y if dims.y>r*1.84 else x
			g.rod(-end,end,r*.88,IRON,10)
			for side: int in [-1,1]:
				g.rod(end*.75*side,end*.84*side,r*.93,STEEL,9)
		_:
			push_error("Unknown naval fitting "+part)


static func _raft(g: SeaMesh, size: Vector3, cover := Color("9b9074")) -> void:
	var up := U
	var long := F
	var span := R
	if size.x<size.y and size.x<size.z:
		up = R
		span = U
	elif size.z<size.y and size.z<size.x:
		up = F
		long = U
	var w := span.dot(size)*.5
	var h := absf(up.dot(size))*.5
	var b := absf(long.dot(size))*.5
	var radius := minf(h,minf(w,b)*.28)
	w -= radius
	b -= radius
	var prev := Vector3.ZERO
	var ring := PackedVector3Array()
	for i: int in 17:
		var a := TAU*i/16.0
		var t := Vector2(cos(a),sin(a))
		var p := span*w*signf(t.x)*pow(absf(t.x),.55)+long*b*signf(t.y)*pow(absf(t.y),.55)
		if i:
			g.rod(prev,p,radius,cover,8)
			if (i&1)==0:
				g.rod(p.lerp(prev,.33),p.lerp(prev,.51),radius*1.04,IRON,6)
		prev = p
		ring.append(p)
	ring.remove_at(16)
	g.face(ring,Color("75634d"),up,2)
	for i: int in range(-3,4):
		var p := long*b*.212*i+up*.024
		g.rod(p-w*span*.88,p+w*span*.88,.034,SeaColors.TEAK,4)


static func _appliance(g: SeaMesh, size: Vector3, part: String, navy: String) -> void:
	match part:
		"floatplane":
			_floatplane(g,size)
		"launch","cutter":
			_boat(g,size,part=="launch",navy)
		"davit","crane":
			_crane(g,size,part=="crane",navy)
		"dish","radar","horns":
			if navy=="US" and part=="radar" and size.y>2.5 and size.z>2.1 and size.x<3.02:
				_director_radar(g,size)
			else:
				_aerial(g,size,part)
		"dome","finder","director":
			_optics(g,size,part,navy)
		"lamp":
			_searchlight(g,size)
		"catapult":
			_track(g,size)
		"screw","screw4":
			var blades := 4 if part == "screw4" else 3
			var w := size.x*.5
			g.rod(F*7.63*w,-F*w*.38,w*.145,PIPE,10)
			g.rod(.17*w*F,-.42*w*F,.22*w,BRASS,12,.32)
			for j: int in blades:
				var v := U.rotated(F,j*TAU/blades)*w
				var across := F.cross(v)+F*.44*w
				g.face([v*.12,v*.62+across*.3,v*.91+across*.27,v,v*.94-across*.13,v*.5-across*.22],BRASS,F)


static func _optics(g: SeaMesh, size: Vector3, kind: String, navy: String) -> void:
	if kind=="finder" and navy=="JP" and size.x>14 and size.y>5:
		_foretop(g,size)
		return
	var h := size.y
	var tall := kind=="finder" and size.x>6.1 and h>2.85
	if tall:
		h *= .68
	var span := size.x*.5
	var radius := minf(span*.9,size.z*.44)
	var base := -.5*h*U
	var color := Color(SeaColors.HULL[navy]).lightened(.19)
	g.post(base-.22*U,.33*h+.22,radius*.61,PIPE,18)
	g.post(base+.25*h*U,.08*h,radius*.68,DARK,18)
	if kind == "dome":
		g.post(-.63*h*U,.30*h,.99*radius,color,28)
		var low := -.36*h*U
		var high := .06*h*U
		g.rod(low,high,radius*1.09,color,28)
		var rr := radius*1.09
		for i: int in 8:
			var t := float(i+1)*PI/16
			var p := high+U*h*.44*sin(t)
			var v := maxf(.04,cos(t))
			g.rod(low if i else high,p,rr,color,28,v*1.09*radius/rr)
			low = p
			rr = v*1.09*radius
		g.rod(-.38*h*U,-.34*h*U,1.12*radius,PIPE,24)
		for j: int in 14:
			var leg := R.rotated(U,TAU*j/14.0)*radius
			g.rod(-.35*h*U+leg*1.09,.06*h*U+leg*1.09,.017,PIPE,6)
			g.post(leg*1.088-.36*h*U,.12,.041,IRON,6)
		g.post(.46*h*U,.086*h,.182*radius,PIPE,10)
		g.rod(F*(radius+.016),F*radius*1.108,.122*radius,PIPE,12,1,1,GLASS)
	elif kind == "director":
		var dims := Vector3(size.x*.84,h*.64,size.z*.83)
		var shelf := base+U*h*.23
		g.block(shelf,dims*Vector3(1.0,.61,1.0),color,.116*size.x,.98)
		g.block(shelf+.60*dims.y*U,dims*Vector3(.98,.47,.98),color,.115*size.x,.79)
		g.box(U*h*.426,Vector3(.52*size.x,.10,.48*size.z),PIPE,.065)
		for j: int in range(-1,2):
			var eye := dims.x*.21*j*R+dims.z*.44*F+h*.26*U
			var sight := Vector3(dims.x*.104,h*.14,.18)
			g.box(eye,sight,PIPE,.035)
			g.box(eye+.075*F,sight*.68,GLASS,.014)
			g.box(eye+U*h*.088+.114*F,Vector3(sight.x*1.19,.071,.31),color,.022)
			g.rod(eye+F*.123-h*.11*U,eye+F*.188-h*.21*U,.065,STEEL)
		for k: int in [-1,1]:
			var hatch := R*k*dims.x*.496
			g.box(hatch,Vector3(.072,h*.44,dims.z*.31),PIPE,.028)
			g.box(hatch+.045*k*R,Vector3(.086,h*.413,dims.z*.28),STEEL,.046)
			g.rod(hatch+.18*U+.07*k*R,hatch+.18*U+.14*k*R,.136,IRON,12,1,1,GLASS)
	elif size.y > 1.2:
		var dims := Vector3(radius*1.94,h*.627,size.z*.82)
		g.block(base+U*.318*h,dims,color,radius*.38,.94)
		g.box(U*.446*h,Vector3(radius*1.86,.09,size.z*.79),STEEL,radius*.37)
		g.post(U*.457*h,.08,.29*radius,PIPE,12)
	var arm_y := .091*h
	var tube := minf(.24,.127*minf(radius,h)+span*.044)
	g.rod(U*arm_y-R*(span-.08),U*arm_y+R*(span-.08),tube,PIPE,12)
	for side: int in [-1,1]:
		var axis := R*side
		var p := U*arm_y+axis*(span-.65*tube)
		g.rod(p-F*tube*1.12,p+F*1.37*tube,1.15*tube,STEEL,12,.96,1,HOLE)
		g.rod(p+F*1.38*tube,p+F*1.41*tube,.79*tube,GLASS,12)
		var fitting := U*arm_y + axis*(radius*.96)
		g.rod(fitting-axis*tube,fitting+axis*tube,tube*1.75,PIPE,14)
		if span > 3 and h>1.65:
			var low := fitting-U*tube*2.27
			var end := p-U*tube*2.27
			g.rod(low,end,.027,STEEL)
			g.rod(p+axis*.09+U*tube*.67,end,.028,STEEL)
			g.rod(p-axis*.55,end-axis*.66,.022,STEEL)
			g.rod(low,fitting+axis*(span-radius)*.41,tube*.22,IRON)
			g.box(fitting,Vector3(.59,.72,.71),STEEL,.084)
			g.rod(fitting+axis*.27,fitting+axis*.36,tube*1.43,PIPE,13)
			g.rod(p-axis*.28,p-axis*.37,tube*1.13,STEEL)
			var x := axis*radius*.55
			g.box(x+U*.13*h+F*.415*size.z,Vector3(.29,.266,.087),IRON,.026)
			g.rod(x+U*.13*h+F*.419*size.z,x+U*.13*h+F*.478*size.z,.107,PIPE,10,1,1,HOLE)
	if tall:
		# The quoted height includes the aerial and its tripod.
		var top := U*(size.y*.58)
		for side: int in [-1,1]:
			g.rod(U*h*.46+side*.43*R,top,.021,PIPE,5)
		g.rod(U*h*.46,top+.24*U,.035,STEEL,7)
		g.rod(top-.13*R,top+.13*R,.024,BRASS)
		g.rod(-U*(size.y*.60),base+.09*U,.68*radius,STEEL,24)
		g.rod(base+.09*U,base+.24*U,.72*radius,PIPE,24)
	if h > 2.4:
		g.ladder(base-F*size.z*.449, .44*U*h-F*size.z*.426,R*.196)


## Broad transverse optics, the enclosed directing station above them,
## and the two lattice arrays fitted alongside its wings.
static func _foretop(g: SeaMesh, size: Vector3) -> void:
	var color := Color("919398")
	var w := size.x*.5
	var r := size.z*.428
	var h := size.y
	var tier := -.11*h*U
	g.post(-h*.57*U,h*.41,r*.81,color,24)
	g.post(-h*.214*U,h*.215,r,color,24,.87)
	g.post(-h*.02*U,.074*h,r*.95,PIPE,24)
	g.post(.03*h*U,.25*h,r*.66,color,16,.81)
	g.rod(tier-w*R,tier+w*R,.42,color,16)
	for side: int in [-1,1]:
		var arm := R*side
		var p := tier+arm*(w-.44)
		g.box(p,Vector3(.99,1.02,1.23),STEEL,.12)
		g.box(p+.637*F,Vector3(.62,.41,.12),HOLE,.044)
		var mount := SeaMesh.new()
		_aerial(mount,Vector3(w-r-.39,1.23,.55),"radar")
		g.stamp(mount,Transform3D(Basis.IDENTITY,(w+r)*.48*arm+.049*h*U))
		g.rail(tier+arm*r-.45*F-.41*U,p-.43*F-.41*U,.82)
		g.rod(arm*r*.44+.24*h*U,.45*h*U,.069,PIPE)
	for j: int in range(-2,3):
		var ray := F.rotated(U,j*.39)
		g.rod(tier+ray*r*.9,tier+ray*r*.955,.32,IRON,8,1,1.14,HOLE)
		g.rod(U*h*.141+ray*r*.56,U*h*.141+ray*r*.646,.137,DARK,9,1,1,GLASS)
	g.post(.255*h*U,.242*h,.092,PIPE,8)
	g.hoop(.473*h*U,R*.25,U*.27,.023,STEEL,12)


static func _director_radar(g: SeaMesh, size: Vector3) -> void:
	# On top of the US Mk 37 director the two curved reflectors
	# sit clear of the roof on a light tripod.
	var w := size.x*.46
	var x := R*w
	for side: int in [-1,1]:
		var p := .67*side*x
		for k: int in [-1,1]:
			var foot := -.4*size.y*U+p+.62*k*F
			g.rod(foot,p,.043,PIPE)
			g.rod(foot,-p,.021,PIPE,5)
		g.rod(p,p+.37*F,.043,STEEL)
		g.rod(p,p+1.09*U,.041,PIPE)
	for y: float in [.16,.95]:
		for i: int in 7:
			var v := float(i-3)/3
			var p := U*(y+.34*v)+F*(.23+.325*v*v)
			g.rod(p-x,p+x,.036 if absi(i-3)==3 else .013,STEEL,5)
			if i==0:
				continue
			var delta := U*.1133 + F*.325*(v*v-pow(v-.3333,2))
			for j: int in 13:
				var end := p+x*float(j-6)/6.0
				g.rod(end-delta,end,.016 if j%3 else .029,PIPE,5)
		var feed := U*y+F
		g.rod(feed-x,feed+x,.046,IRON)
		for k: int in [-1,1]:
			g.rod(feed+x*k,x*k+.244*F+U*y,.032,PIPE)


static func _aerial(g: SeaMesh, dims: Vector3, shape: String) -> void:
	var w := dims.x*.5
	var h := dims.y*.5
	var d := dims.z*.5
	var center := F*d*.64
	if shape == "horns":
		for k: int in [-1,1]:
			var p := U*k*h*.52
			g.rod(p-F*d,p+F*d,w*.286,PIPE,12,2.95,1,HOLE)
		return
	var rim := maxf(.016,minf(h,w)*.024)
	g.rod(-U*h-F*d*.32,-F*d*.32,rim*1.58,PIPE,10)
	g.rod(-F*d,center,rim*1.67,IRON,8)
	if shape == "dish":
		for i: int in range(1,7):
			var f := float(i)/6.0
			g.hoop(F*d*(f*f-.7),w*f*R,h*f*U,rim*.53,DARK,24)
		for i: int in 24:
			var t := TAU*i/24
			var at := R*w*cos(t)+U*h*sin(t)
			g.rod(-d*F,at+F*d*.3,rim*.65,IRON,5)
		g.rod(-d*F,d*F,.07,IRON,6)
		return
	var horizontal := clampi(roundi(w*9.4),6,32)
	var vertical := clampi(roundi(h*10.3),5,21)
	for i: int in horizontal+1:
		var x := (2.0*i/horizontal-1.0)*w
		var p := center + R*x
		g.rod(p-U*h,p+U*h,rim if i in [0,horizontal] else rim*.88,DARK,5)
		if (i&1)==0 and w > .66:
			for j: int in range(-2,3):
				var end := p+U*h*j*.36
				g.rod(end,end+F*.163,.012,IRON,5)
				g.rod(end+.163*F-.095*R,end+.163*F+.095*R,.014,PIPE,5)
	for i: int in vertical+1:
		var y := (2.0*i/vertical-1.0)*h
		g.rod(center+U*y-R*w,center+U*y+R*w,rim if i in [0,vertical] else rim*.84,DARK,5)
	for side: int in [-1,1]:
		var a := R*w*side
		for j: int in [-1,1]:
			var corner := center+a+U*j*h
			g.rod(-F*d+a*.43,corner,rim*.88,IRON,5)
			g.rod(center-.32*d*F,corner,rim*.65,DARK,5)
		g.rod(-F*d,-F*d+.49*a,rim*1.32,PIPE)


static func _searchlight(g: SeaMesh, d: Vector3) -> void:
	var r := minf(d.x*.39,minf(d.y*.365,d.z*.37))
	var pivot := U*(d.y*.5-1.03*r)
	g.rod(-.5*d.y*U,pivot-r*.81*U,r*.43,PIPE,12,.84)
	g.rod(-.5*d.y*U,U*(-.5*d.y+.09),r*.64,IRON,12)
	var lens := pivot+F*.86*r
	g.rod(pivot-.86*r*F,pivot-.29*r*F,r*.912,PIPE,20)
	g.hoop(pivot-.22*r*F,R*r*1.016,U*r*1.016,.032,PIPE,22)
	for i: int in 8:
		var p := lens+R.rotated(F,TAU*i/8.0)*r
		g.rod(p-.179*r*F,p+.071*r*F,.056*r,STEEL,7)
	g.hoop(pivot+U*r*1.061,U*.083,R*.083,.022,IRON,9)
	g.rod(pivot-.78*r*F,lens,r,STEEL,20,.962,1,GLASS)
	g.rod(lens-.14*r*F,lens,r,IRON,20,1.018,1,GLASS)
	g.hoop(lens+.024*F,R*.98*r,U*.98*r,.035,STEEL,24)
	for j: int in range(-2,3):
		var p := lens+j*.326*r*U+.026*F
		var reach := R*sqrt(maxf(0.0,.91-j*j*.104))*r
		g.rod(p-reach,p+reach,.021,PIPE,4)
	for side: int in [-1,1]:
		var x := side*r*R
		var seat := pivot+x*1.08
		g.rod(seat-U*r*.93,seat,.098*r,IRON)
		g.rod(seat-U*r*.93,pivot-r*1.09*U,.076*r,IRON)
		g.rod(pivot+.93*x,seat+.17*x,.195*r,PIPE,12)
		g.box(seat-U*r*.51,Vector3(.15*r,.68*r,.386*r),STEEL,.052)
		var knob := seat+.22*x
		g.hoop(knob,r*.23*U,r*.23*F,.028,IRON,12)
		g.rod(knob+F*.23*r,knob-F*.23*r,.026,PIPE,6)


## Planked hulls in two finishes. Boats keep their benches, glazing,
## contrasting rubbing strakes, screw and timber chocks in the close view.
static func _boat(g: SeaMesh, size: Vector3, motor: bool, navy: String) -> void:
	var w := size.x*.5
	var h := size.y*(.36 if motor else .51)
	var origin := -U*(size.y*.46)
	var paint := Color("f3eee6") if navy in ["DE","UK","FR","IT","NL"] else STEEL
	var gunwale := PackedVector3Array()
	var keel := PackedVector3Array()
	var count := 19
	for side: int in [-1,1]:
		for j: int in count:
			var t := (float(j) if side<0 else float(count-1-j))/(count-1)
			var beam := (1.0-0.965*pow(1.0-t,5.07)-0.55*pow(t,3.67))
			var rise := 1.0+0.315*pow(absf(1.0-1.82*t),3.0)
			var x := w*side*beam
			var z := size.z*(t-.5)
			gunwale.append(origin+Vector3(x,h*rise,z))
			keel.append(origin+Vector3(x*.53,.13*h*pow(2*absf(t-.5),2.0),z*.94))
	for j: int in keel.size():
		var i := j-1
		var c := gunwale[i]
		var d := gunwale[j]
		var strip_a := keel[i].lerp(c,.19)
		var strip_b := keel[j].lerp(d,.19)
		var out := (c+d)*.5-origin-U*h
		g.face([keel[i],keel[j],strip_b,strip_a],NAVY,out)
		g.face([strip_a,strip_b,d,c],paint,out)
		var shrink := Vector3(.96,1,.984)
		g.face([c*shrink,d*shrink,d*shrink-.29*h*U,c*shrink-.29*h*U],MAHOGANY,-out)
		g.rod(c,d,.038,MAHOGANY,5)
		var a := c.lerp(keel[i],.18)
		var b := d.lerp(keel[j],.18)
		g.rod(a,b,.024,MAHOGANY,5)
		if motor and absf(c.z)>size.z*.17 and absf(d.z)>size.z*.17:
			g.rod(c+U*.35,d+U*.35,.014,CREAM,4)
			if j%2:
				g.rod(c,c+.36*U,.021,STEEL,5)
		if j>0 and j<count:
			var drop := U*h*(.072 if motor else .321)
			g.face([c-drop,d-drop,gunwale[-j-1]-drop,gunwale[-j]-drop],MAHOGANY if motor else Color("997855"),U,2)
	var at := origin+U*h
	for z: float in [-.26,.26]:
		var foot := origin+Vector3.BACK*size.z*z
		g.box(foot-.08*U,Vector3(.96*size.x,.22,.25),PIPE)
		for side: int in [-1,1]:
			g.rod(foot+R*side*w*.93,foot+R*side*w*.66+U*.32,.087,STEEL)
	if motor:
		var cabin := size*Vector3(.67,.362,.302)
		var base := at + F*(.078*size.z)
		g.block(base,cabin,MAHOGANY,.13,.9)
		g.block(base+.955*cabin.y*U,Vector3(cabin.x*.97,.074,cabin.z*.96),MAHOGANY,.128)
		g.box(base+cabin.y*.61*U+.46*cabin.z*F,Vector3(cabin.x*.68,cabin.y*.42,.067),GLASS)
		for side: int in [-1,1]:
			for j: int in range(-1,2):
				g.box(base+.483*cabin.x*side*R+.66*cabin.y*U+F*j*cabin.z*.28,
						Vector3(.08,cabin.y*.363,cabin.z*.251),Color("435260"))
		var cockpit := at-F*size.z*.26
		g.block(cockpit,Vector3(1.47*w,.078,size.z*.251),MAHOGANY,.12,1,NAVY)
		g.post(base+U*cabin.y,size.y*.14,.041,PIPE)
		for side: int in [-1,1]:
			var aft := cockpit+w*.688*side*R
			g.box(aft,Vector3(.17,.24,.244*size.z),MAHOGANY,.027)
			for i: int in [10,13,16]:
				var a := (gunwale[i] if side<0 else gunwale[-1-i])
				g.rod(a-.42*U,a,.068,CREAM,8,.84)
		g.post(at+F*.351*size.z,.084,.168,STEEL,12)
		g.post(at+F*.388*size.z,.164,.081,BRASS,10)
		g.rod(base+.35*cabin.z*F+U*cabin.y,base+.35*cabin.z*F+U*size.y*.58,.025,PIPE,5)
		for j: int in [-1,1]:
			g.hoop(base+j*.485*cabin.x*R+.21*cabin.y*U,.23*U,.23*F,.036,CREAM,12)
	else:
		for j: int in range(-2,3):
			g.box(at-h*.14*U+F*size.z*j*.125,Vector3(w*1.68,.057,.239),SeaColors.TEAK)
		for side: int in [-1,1]:
			var p := at+R*w*.35*side
			g.rod(p-F*size.z*.31,p+F*size.z*.22,.048,BRASS)
			g.box(p+F*size.z*.24,Vector3(.17,.053,.54),MAHOGANY,.067)
	g.rod(at-.45*size.z*F,at-.49*size.z*F+U*h*.58,.031,STEEL,5)


static func _crane(g: SeaMesh, size: Vector3, heavy: bool, navy: String) -> void:
	var w := maxf(.13,size.x)
	var foot := U*size.y*.19
	var head := Vector3(0,size.y*.94,size.z)
	g.rod(O,foot,w*.43,PIPE,16,.91)
	g.rod(foot-.18*U,foot+.04*U,w*.48,IRON,14)
	var axis := (head-foot).normalized()
	var normal := axis.cross(R)
	var spine := U*size.y*.57
	g.rod(foot,spine,w*.34,STEEL,12,.43)
	if heavy and navy!="DE":
		for k: int in [-1,1]:
			for j: int in [-1,1]:
				var edge := (.31*k*R+.42*j*normal)*w
				g.rod(foot+edge,head+edge*.35,w*.027,PIPE,6)
			var last := foot
			for j: int in 15:
				var edge := (.31*k*R+.42*(1 if j&1 else -1)*normal)*w
				var at := foot.lerp(head,float(j)/14)+edge*(1.0-.65*j/14.0)
				g.rod(last,at,.031*w,STEEL,5)
				last = at
	else:
		var start := PackedVector3Array()
		var end := PackedVector3Array()
		for s: Vector2 in [Vector2(-1,-1),Vector2(1,-1),Vector2(1,1),Vector2(-1,1)]:
			var edge := (s.x*.098*R+s.y*.167*normal)*w
			start.append(foot+edge)
			end.append(head+.27*edge)
		g.loft(start,end,foot.lerp(head,.5),STEEL,PIPE)
		if heavy:
			for j: int in 2:
				var side := R*w*.108*(1.0 if j else -1.0)
				for t: float in [.13,.55,.76]:
					var p := foot.lerp(head,t)+side*(1-.73*t)
					g.rod(p-normal*.31,p+normal*.31,.046,PIPE)
				g.rod(foot+side,head+.27*side,.042,PIPE)
			g.rod(foot-.46*R*w,foot+.46*R*w,w*.247,IRON,14)
			g.rod(spine-.17*R*w,spine+.17*R*w,w*.192,PIPE,14,1,1,IRON)
			g.ladder(foot+F*w*.33,spine+F*w*.14,R*.21)
	g.box(foot+U*w*.39,Vector3(.85*w,.89*w,.63*w),PIPE,.093*w)
	g.rod(spine,head,.022,DARK,5)
	g.rod(spine,foot.lerp(head,.72),.026,IRON,5)
	g.rod(spine+.15*R,head+.09*R,.018,DARK,4)
	var pulley := head-minf(1.38,size.y*.72)*U
	g.rod(head,pulley,.021,IRON,5)
	g.rod(head-.12*R,head+.12*R,.171,IRON,10)
	g.hoop(pulley,.131*R,.131*U,.037,PIPE,9)
	if heavy:
		g.ladder(O+R*.47*w,foot+R*.47*w,F*.23)
		g.rod(foot-U*.42,foot-.26*U,w*.55,PIPE,16)
		for side: int in [-1,1]:
			var at := foot+(.64*U+side*.406*R)*w
			g.box(at,Vector3(w*.141,w*.356,w*.398),STEEL,.064)
			g.box(at+side*w*.062*R,Vector3(.079,w*.226,w*.325),GLASS,.033)
			g.rail(at-U*w*.67+side*w*.18*R,at-U*w*.68+side*w*.18*R+.4*w*F,.65)
			var wire := spine+side*R*.162*w
			g.rod(wire,foot.lerp(head,.64)+side*R*w*.119,.034,DARK,5)
			g.rod(wire,foot+R*w*.226*side+.42*F,.033,IRON,5)
			g.rod(wire,wire+side*.09*R,w*.077,STEEL,10,1,1,IRON)


## Single-float scout carried aft on the Littorio class.
static func _floatplane(g: SeaMesh, size: Vector3) -> void:
	var x := R*size.x*.5
	var y := U*size.y*.5
	var z := F*size.z*.5
	var stern := -.86*z+.23*y
	var motor := .81*z+.33*y
	var olive := Color("727d64")
	var red := Color("972b21")
	g.rod(motor,stern,.59,olive,18,.21)
	g.rod(motor+.31*F,motor-.77*F,.61,IRON,18)
	g.rod(motor,motor+.68*F,.23,BRASS,13,.46)
	g.rod(motor+F*.52-U*.97,motor+F*.52+U*.97,.061,DARK,7)
	g.rod(y*.48,y*.48+.48*z,.39,GLASS,12,.65)
	g.box(stern,Vector3(size.x*.29,.09,1.1),olive,.26)
	g.block(stern-.12*U,Vector3(.11,1.02,.92),olive,.049,.68)
	var float_y := -y*.74
	g.rod(float_y+z*.76,float_y-.58*z,.48,STEEL,12,.48,.74)
	g.rod(float_y+z*.76,float_y+.96*z+.18*y,.48,STEEL,12,.041,.74)
	for side: int in [-1,1]:
		for k: float in [-.21,.43]:
			g.rod(float_y+k*z,k*z+.35*side*R,.062,PIPE)
		var reach := x*side
		for tier: int in 2:
			var p := z*(.25+.052*tier)+y*(.06+.85*tier)
			g.box(p+reach*.497,Vector3(x.x,.095,1.31),olive,.36)
			g.box(p+.052*U+reach*.7,Vector3(.28,.022,1.25),red,.01)
		var at := reach*.65+.31*z
		g.rod(at-.52*F,at+.84*y+.57*F,.055,PIPE)
		g.rod(at+.5*F,at+.84*y-.41*F,.046,PIPE)
		g.rod(at,at-.38*y,.034,PIPE)
		g.rod(at-.47*y-.6*F,at-.47*y+.47*F,.2,STEEL,12,.53)


static func _track(g: SeaMesh, size: Vector3) -> void:
	var w := minf(size.x,.76*size.y)*.45
	var h := size.y*.225
	var l := size.z*.5
	g.rod(-size.y*.49*U,-U*h,w*1.23,STEEL,14)
	for i: int in [-1,1]:
		var edge := i*w*R
		for j: int in [-1,1]:
			g.box(edge+j*h*U,Vector3(.157,.135,size.z),STEEL)
		var last := edge-l*F
		for j: int in 19:
			var p := edge+l*(float(j)/9-1.0)*F+(h if j&1 else -h)*U
			g.rod(last,p,.065,PIPE,4)
			last = p
	for j: int in 20:
		var p := U*h+F*l*(float(j)*.1-.95)
		g.rod(p-R*w-F*l*.05,p+R*w+F*l*.05,.048,STEEL,6)
		g.rod(p-R*w+F*l*.05,p+R*w-F*l*.05,.04,STEEL,5)
	g.box(U*h*.78,Vector3(w*.5,.078,size.z*.94),IRON)
	g.box(U*h,Vector3(w*2.3,.27,1.14),PIPE)
	g.ladder(-U*h-F*l+R*w*1.03,U*h-F*l+R*w*1.03,R*.23)
