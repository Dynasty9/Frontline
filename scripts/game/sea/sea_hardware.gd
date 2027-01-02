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
const FIXED_OPTICS := ["hoiban","type21","coffa","duplex","hacs","hacs285","opl_aa","spn"]
const LARGE := ["dome","finder","director","lantern","dial","catapult","fixedrail","crane","davit","lamp","launch",
	"cutter","radar","dish","screw","screw4","horns","sponson","sight_tub"]+FIXED_OPTICS


static func equip(s: SeaSpec, plan: Dictionary, large: bool, batch: Dictionary) -> void:
	var cache := {}
	for row: Array in plan.gear + ([] if large else plan.wall):
		var part: String = row[0]
		var scout := SeaScout.NAMES.has(part)
		var trainable := part in SeaDirector.TYPES
		var radar := part in SeaRadar.RPM
		if (part in LARGE or scout or trainable or radar) != large or part=="capstan":
			continue
		if part in ["radar","dish","horns"] and (s.year < 1939 or s.navy=="JP" and s.year<1943):
			continue
		var dims := Vector3(row[4],row[5],row[6])
		if radar:
			batch["@search/%d" % plan.gear.find(row)] = SeaRadar.new(part,dims)
			continue
		if trainable:
			batch["@station/%d" % plan.gear.find(row)] = SeaDirector.new(part,dims,s)
			continue
		var source: SeaMesh = cache.get([part,dims])
		if not source:
			if scout:
				source = SeaScout.new(part,dims,s.year)
			elif part in FIXED_OPTICS:
				source = SeaDirector.new(part,dims,s)
			else:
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
		if part == "lamp":
			t.basis *= Basis(U,PI)
		var key := "@equipment" if large else "@fittings"
		if scout:
			key = "@scouts/parked" if part.ends_with("_fold") else "@scouts"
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
		"sumatra":
			g.rod(-z*2.6,z,.046,PIPE,6)
			for j: int in range(-1,2):
				g.rod(-x+y*j,x+y*j,.019,IRON,5)
				g.rod(-y+x*j,y+x*j,.019,IRON,5)
			for side: int in [-1,1]:
				var a := side*x*.51
				g.rod(a,a+z,.026,DARK)
				g.rod(a+z-.73*y,a+z+.73*y,.025,IRON)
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
		"lookout":
			g.rod(-y,y,r,STEEL,32,1,1,STEEL,3)
			g.post(y-.025*U,.104,r*1.051,PIPE,32)
			var port := SeaMesh.new()
			_fittings(port,Vector3(.254,.327,.10),"pane")
			for j: int in 12:
				var ring := Basis(U,TAU*j/12)
				g.stamp(port,Transform3D(ring,.341*y+ring*F*(r-.014)))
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
		"hangar","gable":
			_hangar(g,dims,part=="gable")
		"guide":
			for s: int in [-1,1]:
				g.box(x*s,Vector3(.213,dims.y,dims.z),DARK)
				g.box(x*s+y,Vector3(.074,.021,dims.z),IRON)
		"turntable":
			g.rod(-y,y,r,DARK,32,1,.99,IRON)
			g.hoop(y,R*r*.93,F*r*.93,.043,PIPE,28)
			for i: int in [-1,1]:
				g.box(y+R*i*.66,Vector3(.113,.043,2.0*sqrt(maxf(.01,r*r-.46))),DARK)
		"jib":
			# A short lifting beam slung from the funnel gallery.
			var root := y-z
			g.rod(root,root-.91*y,x.x,PIPE,12,.73)
			g.box(.27*y,Vector3(.288,.278,dims.z),STEEL,.038)
			g.rod(root,.28*y+z,.046,IRON,6)
			g.rod(.25*y+z-x*.36,.25*y+z+x*.36,.171,PIPE,10)
			for s: int in [-1,1]:
				g.rod(.25*y+z+F*.127*s,z-y+F*.057*s,.016,DARK,5)
			g.rod(z-y-.067*R,z-y+.067*R,.083,IRON,9)
			g.hoop(z-y-.15*U,R*.084,U*.099,.027,DARK,10)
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
		"mk51":
			SeaOrdnance.mk51(g,dims.y)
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
			_paravane(g,dims)
		"loader","drill":
			_loader(g,dims,part=="loader")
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


## A streamlined mine guard with a towing shoe, main plane, cruciform
## tail and two retaining straps. Some racks present the long axis in X.
static func _paravane(g: SeaMesh, d: Vector3) -> void:
	var z := (R if d.x>d.z else F)*maxf(d.x,d.z)*.5
	var x := (F if d.x>d.z else R)*minf(d.x,d.z)*.5
	var y := U*d.y*.5
	var r := minf(x.length()*.73,y.y*.506)
	g.rod(z*.90,z*.66,r*.26,STEEL,16,3.58)
	g.rod(z*.66,z*.16,r*.93,STEEL,16,1.08)
	g.rod(z*.16,-z*.72,r,STEEL,16,.31)
	g.rod(-z*.72,-z,r*.31,PIPE,12,.38)
	g.rod(z*.86,z*.96,r*.34,IRON,10,.75)
	g.hoop(z*.955,z*.05,y*.134,.022,IRON,10)
	for k: int in [-1,1]:
		var wing := x*k
		var root := .37*z-.24*y
		var tip := .36*z+wing-.18*y
		g.face([root+.264*z,tip+.173*z,tip-.184*z,root-.231*z],STEEL,U)
		g.rod(root+.265*z,tip+.174*z,.039,PIPE,6)
		g.rod(root-.231*z,tip-.184*z,.026,IRON,5)
		g.rod(.38*z+.512*y,tip,.029,PIPE)
		for fin: Vector3 in [wing*.56,y*k*.93]:
			g.face([-.614*z,-.748*z+fin,-.991*z+fin,-.937*z],PIPE,fin.cross(z))
			g.rod(-.752*z+fin,-.986*z+fin,.022,IRON,5)
		var strap := z*(.34*k+.15)
		var ring := (.97 if k>0 else .74)*r
		g.rod(strap-z*.024,strap+z*.024,ring+.017,IRON,14)
		g.rod(strap-y*.916,strap-U*ring,ring*.36,PIPE,8)
		g.rod(strap-y*.897-.29*x,strap-y*.897+.29*x,.048,IRON,6)


## The 5-inch loading machine has a real rammer and a dummy breech.
## Its open loading tray is distinct from a torpedo guide or a barrel.
static func _loader(g: SeaMesh, size: Vector3, powered: bool) -> void:
	var y := U*size.y*.5
	var z := F*size.z*.47
	var x := R*size.x*.284
	var axle := U*(size.y*.138)
	g.box(.08*z-.919*y,Vector3(size.x*.73,.151,size.z*.41),PIPE,.106)
	for k: int in [-1,1]:
		var side := x*k
		for foot: int in [-1,1]:
			var p := side+z*(.37*foot+.074)-.907*y
			g.rod(p,side+axle,.089,STEEL,6,1.33)
			g.rod(p,axle+side*.53,.047,PIPE,6)
			g.post(p+R*k*.079,.102,.039,IRON,6)
		g.rod(axle+side*.56,axle+side*1.23,.233,PIPE,16)
		g.rod(axle+side*1.23,axle+side*1.34,.16,IRON,14)
	var crank := axle-x*1.49
	g.rod(axle-x,crank,.071,PIPE,8)
	g.hoop(crank,.233*F,.233*U,.022,IRON,14)
	for k: int in 3:
		g.rod(crank,crank+F.rotated(R,k*TAU/3)*.228,.018,DARK,5)
	g.rod(crank+.208*F,crank+.208*F-.12*R,.024,MAHOGANY)
	var action := SeaMesh.new()
	action.box(.109*F,Vector3(.599,.539,.68),STEEL,.085)
	action.box(-.182*F,Vector3(.521,.444,.158),IRON,.032)
	action.rod(-.264*F,-.271*F,.122,PIPE,14,1,1,HOLE)
	action.rod(.422*F,z*.89,.208,STEEL,16,.76,1,HOLE)
	action.rod(z*.84,z*.92,.172,PIPE,14,1,1,HOLE)
	# Rolled sheet cradles the round along its lower half.
	var left := -.169*R
	for i: int in range(1,9):
		var right := -.169*(R*cos(PI*i/8)+U*sin(PI*i/8))
		action.face([left-.236*F,right-.236*F,right-z,left-z],PIPE,-left-right)
		left = right
	for k: int in [-1,1]:
		var rail := k*.168*R
		action.rod(rail-.219*F,rail-z,.029,STEEL,6)
		action.rod(rail-.154*U-.229*F,rail-.154*U-z,.025,IRON,5)
	if powered:
		var piston := x*.78-.043*U
		action.rod(piston-.34*z,piston-.95*z,.154,STEEL,16,.83)
		action.rod(piston-.352*z,piston+.114*z,.067,IRON,10)
		action.box(piston-.477*z,Vector3(.33,.389,.541),STEEL,.054)
		for n: int in [-1,1]:
			for j: int in 4:
				action.post(piston+.126*R*n+.176*U-.477*z+F*.128*(j-1.5),.035,.019,IRON,6)
		action.rod(piston-.911*z,-.98*z,.058,IRON,7)
		action.box(-.977*z,Vector3(.202,.216,.053),PIPE,.015)
		action.rod(piston-.39*z,piston-.17*z+.38*U,.026,DARK,6)
		action.rod(piston-.17*z+.38*U,piston-.14*z+.46*U,.045,BRASS,8)
	var angle := .371 if powered else .176
	g.stamp(action,Transform3D(Basis(R,angle),axle))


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


## Ribbed sliding leaves run under the roof. Forward side hangars
## on the German battleships have sloping eaves at both ends.
static func _hangar(g: SeaMesh, size: Vector3, peaked: bool) -> void:
	var panels := maxi(2,roundi(size.x/1.35)*2)
	var foot := U*(-.5*size.y)+F*.5*size.z
	var prev := Vector3.ZERO
	var eave := Vector3.ZERO
	for j: int in panels+1:
		var u := float(j)*2.0/panels-1.0
		var p := foot+R*u*.5*size.x
		var top := p+U*size.y*(1.0-(.353*absf(u) if peaked else 0.0))
		g.rod(p,top,.047,PIPE,6)
		if j:
			g.face([prev,p,top,eave],STEEL,F,3)
			g.face([eave,top,top-F*size.z,eave-F*size.z],PIPE,U)
			g.rod(eave,top,.089,IRON,6)
			g.rod(prev,p,.061,IRON,6)
		if j in [0,panels]:
			g.face([p,top,top-F*size.z,p-F*size.z],PIPE,u*R)
		prev = p
		eave = top
	for side: int in [-1,1]:
		var width := R*side*size.x*.5
		var handle := foot+U*1.051+R*side*.137+F*.056
		g.rod(handle,handle+U*.317,.031,IRON,7)
		for level: float in [.09,.56]:
			var p := foot+U*(size.y*level)+F*.041
			g.rod(p,p+width,.038,PIPE,5)
			g.rod(p+width-.13*U,p+width+.13*U,.081,IRON,8)


static func _appliance(g: SeaMesh, size: Vector3, part: String, navy: String) -> void:
	match part:
		"launch","cutter":
			_boat(g,size,part=="launch",navy)
		"davit","crane":
			_crane(g,size,part=="crane",navy)
		"dish","radar","horns":
			if navy=="JP" and part=="horns":
				_type22(g,size)
			elif navy=="JP" and part=="radar" and size.y>4.5:
				_type13(g,size)
			else:
				_aerial(g,size,part)
		"dome","finder","director":
			_optics(g,size,part,navy)
		"lamp":
			_searchlight(g,size)
		"sponson","sight_tub":
			_sponson(g,size,part=="sight_tub")
		"dial":
			_dial(g,size.x*.5)
		"lantern":
			# The surface-search aerial turned behind a faceted Perspex cover.
			var r := .5*size.x
			var foot := U*(size.y-size.z)
			var roof := U*size.y
			g.rod(-.044*U,foot,r*.901,STEEL,22)
			g.post(foot-.092*U,.117,r*1.046,PIPE,22)
			g.rod(foot,roof,r,SeaColors.GLASS,16,1,1,Color.TRANSPARENT,8)
			g.post(roof-.032*U,.103,r*1.07,PIPE,16)
			g.post(roof+.066*U,.123,r*1.032,STEEL,16,.74)
			for i: int in 16:
				var rim := (r*R).rotated(U,TAU*i/16)
				g.rod(foot+rim,roof+rim,.029,STEEL,6)
			g.hoop((foot+roof)*.5,r*R,r*F,.028,PIPE,16)
			g.ladder(-.978*r*F,roof-r*1.122*F,.161*R)
		"catapult","fixedrail":
			_track(g,size,navy,part=="fixedrail")
		"screw","screw4":
			var blades := 4 if part == "screw4" else 3
			var w := size.x*.5
			g.rod(F*7.63*w,-F*w*.38,w*.145,PIPE,10)
			g.rod(.17*w*F,-.42*w*F,.22*w,BRASS,12,.32)
			for j: int in blades:
				var v := U.rotated(F,j*TAU/blades)*w
				var across := F.cross(v)+F*.44*w
				g.face([v*.12,v*.62+across*.3,v*.91+across*.27,v,v*.94-across*.13,v*.5-across*.22],BRASS,F)


## Algérie's bridge dial. A ship looking back from the bow sees +X to the left.
static func _dial(g: SeaMesh, r: float) -> void:
	g.rod(-F*.179,F*.082,r,IRON,48,1,1,HOLE)
	g.hoop(F*.094,R*r,U*r,.031,PIPE,48)
	for i: int in 12:
		var spoke := U.rotated(-F,i*TAU/12)
		var p := spoke*.745*r+.094*F
		var number := str(12 if i==0 else i)
		for j: int in number.length():
			var at := p+(.5*(number.length()-1)-j)*.16*r*R
			var w := -.08*r*R
			var h := .119*r*U
			var u := 16+number[j].to_int()
			g.face([at-w+h,at+w+h,at+w-h,at-w-h],HOLE,F)
			g.uv[-4] = Vector2(u,0)
			g.uv[-3] = Vector2(u+1,0)
			g.uv[-2] = Vector2(u+1,1)
			g.uv[-1] = Vector2(u,1)
	var hand := F*.153
	g.rod(.061*F,hand+.065*F,.099*r,PIPE,14,1,1,CREAM)
	g.rod(hand-.202*r*U,hand+.736*r*U,.04*r,CREAM,7)
	g.rod(hand+.693*r*U,hand+.937*r*U,.074*r,CREAM,8,.091)
	g.rod(hand-.217*r*U,hand-.134*r*U,.061*r,CREAM,10)


static func _optics(g: SeaMesh, size: Vector3, kind: String, navy: String) -> void:
	if navy=="JP" and kind=="finder" and size.x>4.8 and size.x<5.1 and size.y>2.0:
		SeaDirector.type94(g,U*(1.3-.5*size.y),.434*size.z)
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


## A pair of horn antennas fed by bent waveguides. The lower horn
## projects farther forward on its own shorter stand.
static func _type22(g: SeaMesh, size: Vector3) -> void:
	var floor_y := -size.y*.5*U
	g.box(floor_y,Vector3(.714,.079,size.z*.902),PIPE,.122)
	for k: int in [-1,1]:
		var foot := floor_y-size.z*(.148+.173*k)*F
		var throat := U*(k*.252*size.y+.04)+F*foot.dot(F)
		var bell := throat+.619*size.z*F
		var r := minf(.47*size.x,.202*size.y)
		g.post(foot,.096,.224,IRON,12)
		g.rod(foot,throat-.07*U,.063,STEEL,12,.75)
		g.rod(throat-.11*U,throat+.074*F,.054,STEEL,9)
		g.rod(throat+.058*F,bell,r*.181,STEEL,20,5.33,1,HOLE)
		g.rod(bell-.034*F,bell+.013*F,r,IRON,20,1,1,HOLE)
		g.hoop(bell+.024*F,r*.988*U,r*.988*R,.017,PIPE,20)
		for j: int in [-1,1]:
			g.rod(foot+j*.26*R,throat+.34*size.z*F+j*.49*r*R,.025,PIPE,6)
		g.rod(throat+.126*F,throat-.145*F,.036,IRON,7)
		g.rod(throat-.145*F,foot-.139*F,.034,IRON,7)
		g.rod(throat+.218*F,throat+.274*F,r*.397,PIPE,12)


## Four horizontal dipoles and reflectors on an open vertical truss.
static func _type13(g: SeaMesh, size: Vector3) -> void:
	var leg := size.y*.484*U
	for out: Vector3 in [R,-R,F,-F]:
		var right := out.cross(U)
		var a := .111*(out+right)-leg
		var b := .111*(out-right)-leg
		g.rod(a,a+2*leg,.024,PIPE,6)
		for j: int in 12:
			var p := leg*j/6.0
			g.rod(a+p,b+p+leg/6.0,.014,IRON,4)
	for end: int in [-1,1]:
		g.post(leg*end-.083*U,.166,.184,IRON,9)
	for j: int in 4:
		var p := leg*(j*.54-.81)
		g.rod(p-.487*size.z*F,p+.476*size.z*F,.043,IRON,8)
		for side: int in [-1,1]:
			var q := p+.452*side*size.z*F
			var reach := size.x*(.49 if side<0 else .421)*R
			g.rod(q-reach,q+reach,.018,PIPE,6)
			g.rod(q-.144*R,q+.144*R,.043,STEEL,7)


static func _aerial(g: SeaMesh, dims: Vector3, shape: String) -> void:
	var w := dims.x*.5
	var h := dims.y*.5
	var d := dims.z*.5
	var center := F*d*.64
	if shape == "horns":
		var bell := .457*h
		g.rod(-.781*d*F-.53*h*U,-.781*d*F+.53*h*U,.091,IRON,10)
		for k: int in [-1,1]:
			var p := U*k*h*.52
			g.rod(p-F*d,p+.648*d*F,bell*.39,PIPE,16,1.54)
			g.rod(p-.931*d*F,p-.806*d*F,.526*bell,STEEL,16)
			g.rod(p+.637*d*F,p+.986*d*F,bell*.59,PIPE,22,1.69,1,HOLE)
			g.hoop(p+F*d,bell*U,bell*R,.019,STEEL,22)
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


## The fitting sits at the origin. Z reaches inboard to the bulkhead
## and Y drops to the foot of the knee. Z = 0 stands on the deck.
static func _sponson(g: SeaMesh, size: Vector3, shield := false) -> void:
	var r := size.x*.5
	var end := maxf(.31*r,size.z) if size.z>0 else r
	var cut := .39*r
	g.block(F*(r-end)*.5-.135*U,Vector3(2*r,.137,r+end),STEEL,cut,1,SeaFittings.SLATE)
	if size.z<=0:
		var foot := -size.y*U
		g.rod(foot,-.124*U,r*.59,STEEL,16,.85)
		g.post(foot,.146,r*.68,PIPE,16)
		if size.y>1.1:
			g.ladder(foot-F*(r+.068),-F*(r+.068),.202*R)
			for v: Vector3 in [F,R,-R]:
				g.rod(-U*.661+v*r*.45,-U*.145+v*r*.937,.052,PIPE,6)
	else:
		for side: int in [-1,1]:
			var heel := -size.z*F+side*.478*r*R
			var edge := .807*r*F+side*.478*r*R-.144*U
			var foot := heel-size.y*U
			g.rod(heel-.128*U,edge,.061,PIPE,6)
			g.rod(foot,edge,.072,STEEL,8)
			if size.z>1.1:
				var seam := foot.lerp(edge,.44)
				g.rod(seam,Vector3(seam.x,-.14,seam.z),.036,PIPE,6)
				g.rod(seam,heel-.128*U,.041,PIPE,6)
	if r>=1 or shield:
		var back := .14*r if shield else end-cut
		var rim := PackedVector3Array([R*r-F*back,R*r+F*(r-cut),R*(r-cut)+F*r,
			-R*(r-cut)+F*r,-R*r+F*(r-cut),-R*r-F*back])
		for j: int in range(1,rim.size()):
			g.rail(rim[j-1],rim[j],.88,shield)
		g.post(rim[-1],.88,.035,STEEL)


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
	if heavy and navy not in ["DE","FR"]:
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


## Measure from the bearing on the deck. The powder catapult's longer
## arm points in the direction of launch. Fixed rails span a deck or roof.
static func _track(g: SeaMesh, size: Vector3, navy: String, fixed: bool) -> void:
	var w := .66
	var h := size.y*.225
	var l := size.z*.5
	var mid := F*(2.55 if not fixed and navy in ["US","JP"] else 0.0)
	if not fixed and navy=="IT":
		mid = F*9.61
	if not fixed and navy=="FR":
		mid = F*(l-6.0)
	var foot := -size.y*.49*U
	var bays := roundi(l/1.22)*2
	if fixed:
		for f: float in [-.57,0,.57]:
			g.block(F*l*f+foot,Vector3(1.69,size.y*.29,.56),STEEL,.065,.85)
	else:
		var r := clampf(size.x*.42,1.26,1.93)
		g.rod(foot,-U*h,r*.83,PIPE,20,1.03)
		g.post(foot,.135,r,STEEL,24)
		g.post(-U*(h+.132),.132,r*.94,IRON,24)
		for j: int in 12:
			g.post(foot+U*.132+R.rotated(U,TAU*j/12.0)*r*.927,.071,.058,IRON,6)
	for i: int in [-1,1]:
		var edge := mid+i*w*R
		for j: int in [-1,1]:
			g.box(edge+j*h*U,Vector3(.157,.135,size.z),STEEL)
		g.box(edge+(h+.076)*U,Vector3(.198,.026,size.z),IRON)
		var last := edge-l*F-h*U
		for j: int in bays+1:
			var beam := edge+F*l*(float(j)*2/bays-1.0)
			var p := beam+(h if j&1 else -h)*U
			g.rod(last,p,.069,STEEL,4)
			if j%2==0:
				g.rod(beam-h*U,beam+h*U,.078,STEEL,4)
			last = p
		var brake := edge+F*l-U*.05
		g.rod(brake-F*1.67,brake,.141,PIPE,10)
		g.rod(brake-F*1.61,brake-F*2.5,.086,IRON,9)
		g.box(edge+F*(l-.17)+U*(h+.128),Vector3(.17,.21,.31),DARK,.029)
	for j: int in bays:
		var p := mid+U*h+F*l*((float(j)*2+1.0)/bays-1.0)
		var diagonal := F*l/bays+R*w*(-1 if j%2==0 else 1)
		g.rod(p-diagonal,p+diagonal,.043,STEEL,5)
	g.rod(mid-F*l*.94,mid+F*l*.64,minf(.283,h*.62),PIPE,12)
	g.rod(mid-F*l,mid-F*l*.91,minf(.333,h*.71),IRON,12)
	g.rod(mid-F*l*.98+U*h*.65,mid+F*l*.94+U*h*.65,.023,DARK,5)
	if not fixed:
		g.box(R*1.16-U*h,Vector3(.99,.086,2.68),PIPE,.08)
		g.rail(R*1.645-U*h-F*1.24,R*1.645-U*h+F*.96,.91)
		g.ladder(R*1.19+F*1.51+foot,R*1.19+F*1.33-U*h,R*.46)
		g.rod(R*w,R*1.037,.042,IRON)
		g.hoop(R*1.039,U*.224,F*.224,.025,DARK,14)
		g.rod(R*1.04-U*.224,R*1.04+U*.224,.022,IRON)
		g.rod(R*1.04-F*.224,R*1.04+F*.224,.022,IRON)
