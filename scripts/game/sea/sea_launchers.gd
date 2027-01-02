class_name SeaLaunchers
extends RefCounted
## Surface torpedo batteries. The breech and spoon follow each registered
## bore. Loaded banks need only the visible warheads. The firing view
## and the Port demonstration share the complete running torpedo.
const U := Vector3.UP
const F := Vector3.FORWARD
const R := Vector3.RIGHT
const PIPE := SeaColors.PIPE
const IRON := SeaColors.IRON
const DARK := SeaColors.DARK
const HOLE := SeaColors.HOLE
const EDGE := SeaColors.LIGHT
const VALVE := Color("b29355")
const BORE := Color("28313a")
const HEAD := Color("67777c")
## Representative wartime surface rounds in metres. See SEA_EXTERIORS.
const LENGTH := {"A":7.315,"B":7.277,"F":8.28,"G":7.186,"H":7.277,
	"I":7.2,"J":9.0,"R":7.2,"U":7.277,"W":7.2}


## Clearance behind the screws varies with the length of the guide.
static func nose(m: SeaSpec.Mount) -> float:
	return maxf(.018+float(LENGTH[m.model[0]]),m.tube_length-.45)


static func build(g: SeaMesh, rounds: SeaMesh, m: SeaSpec.Mount, coat: Color) -> void:
	var id := m.model.get_slice("_",0)
	var r := m.mm*.00054
	var bank := AABB(m.fire[0],Vector3.ZERO)
	for p: Vector3 in m.fire:
		bank = bank.expand(p)
	var width := bank.size.x+2*r
	var deck := maxf(.036,bank.position.y-r)
	var top := bank.end.y+r
	var covered := (id.begins_with("J") and m.height>1.81) or id=="GGT084"
	var bearing := minf(width*.52,1.57)
	g.post(Vector3.ZERO,deck*.21,bearing,IRON,32)
	g.post(.19*deck*U,deck*.72,bearing*.89,PIPE,32,.96)
	g.post(.66*deck*U,deck*.26,bearing*.96,DARK,32)
	g.post(.89*deck*U,deck*.12,bearing*.98,coat,32)
	# Continuous steel saddles carry both banks of the Italian stacked mount.
	for z: float in [-1.55,.94]:
		var beam := Vector3(bank.get_center().x,deck-.024,z)
		g.box(beam,Vector3(width,.113,.25),IRON,.038)
		if bank.size.y > r:
			g.box(beam+bank.size.y*U,Vector3(width-.33,.15,.22),PIPE,.03)
			for side: int in [-1,1]:
				g.rod(beam+side*R*.43,beam+side*R*.33+bank.size.y*U,.086,coat)
				g.rod(beam-side*R*.43,beam+side*R*.33+bank.size.y*U,.047,PIPE)
	for side: int in [-1,1]:
		g.box(Vector3(side*width*.39,.82*deck,-.3),Vector3(.18,.35*deck,3.16),PIPE,.04)
	for j: int in m.barrels:
		var rear := m.trunnion(j)
		var tip := m.tip(j,0)
		_warhead(rounds,rear+F*nose(m),r)
		# Tirpitz's launch reference lies abaft the tube. Seat the
		# breech just behind the propellers, clear of the uptake.
		if id=="GGT014":
			rear += F*(nose(m)-float(LENGTH["G"])-.062)
		elif id=="FGT042":
			rear += F*.016
		var guide := 1.31 if id.begins_with("A") else (.85 if id.begins_with("B") else 1.14)
		if id.begins_with("J") or id in ["GGT014","GGT078"]:
			guide = 1.69
		var lip := tip-F*(guide+.32)
		g.rod(rear,lip,r,coat.darkened(.11),24,1,1,HOLE)
		_spoon(g,lip,r,guide,coat,1.32 if id.begins_with("A") else 1.04)
		for z: float in [rear.z-.31,.94,-1.55,lip.z+.08]:
			var p := Vector3(rear.x,rear.y,z)
			g.rod(p-F*.066,p+F*.066,r*1.037,IRON,24)
			g.rod(p-F*.045,p+F*.042,r*1.066,coat,24)
		_breech(g,rear,r,coat)
		if not covered and rear.y > bank.end.y-.1:
			_air(g,rear+U*r,id,coat)
	if covered:
		_shield(g,m,top,coat)
	else:
		_controls(g,m,top,width,coat)


## A rolled sheet continues past the barrel. The lower half sweeps
## back into the tube, leaving the underside of the guide open.
static func _spoon(g: SeaMesh, p: Vector3, r: float, length_m: float, coat: Color, angle: float) -> void:
	const N := 32
	var inside := .93*r
	for j: int in N:
		var a := (j-N*.5)*TAU/N
		var b := a+TAU/N
		var n := R*sin(a)+U*cos(a)
		var t := R*sin(b)+U*cos(b)
		var x := p+F*(.32+length_m*(1.0-smoothstep(angle,1.93,absf(a))))
		var y := p+F*(.32+length_m*(1.0-smoothstep(angle,1.93,absf(b))))
		var k := g.vertices.size()
		g.face([p+r*n,p+r*t,y+r*t,x+r*n],coat,n+t)
		g.normals[k] = n
		g.normals[k+1] = t
		g.normals[k+2] = t
		g.normals[k+3] = n
		g.face([p+inside*n,p+inside*t,y+inside*t,x+inside*n],BORE,-n-t)
		g.colors[k+4] = HOLE
		g.colors[k+5] = HOLE
		g.face([x+r*n,y+r*t,y+inside*t,x+inside*n],PIPE,F)
		g.rod(x+r*n,y+r*t,.015,PIPE,5)
	g.box(p+r*U+length_m*.42*F,Vector3(.084,.034,length_m*1.25),IRON,.02)
	g.box(p+(r+.021)*U+length_m*.42*F,Vector3(.058,.02,length_m*1.19),coat,.018)
	for i: int in 4:
		g.post(p+U*(r+.029)+F*length_m*(.03+.297*i),.018,.017,PIPE,6)


static func _warhead(g: SeaMesh, front: Vector3, r: float) -> void:
	var base := front-F*(1.43*r+.013)
	g.rod(front-F*2.17,base,.915*r,HEAD,24,1,1,HEAD,8)
	var n := g.vertices.size()
	for j: int in 7:
		var a := j*.235
		for i: int in 24:
			var t := i*TAU/24
			var side := R*sin(t)+U*cos(t)
			g.vertices.append(base+r*(side*.915*cos(a)+F*1.45*sin(a)))
			g.normals.append((side*cos(a)+F*sin(a)*.63).normalized())
			g.colors.append(HEAD)
			g.uv.append(Vector2(8,0))
			if j>0:
				var k := n+j*24+i
				var l := k+1 if i<23 else k-23
				g.indices.append_array([k-24,k,l-24,l-24,k,l])
	g.rod(front-.02*F,front,r*.161,IRON,16,.75,1,VALVE)


## One mesh sits on any of the bank's actual breech axes. The exposed
## tank, seams, four vanes and opposite-handed screws fit inside the bore.
static func projectile(m: SeaSpec.Mount) -> SeaMesh:
	var g := SeaMesh.new()
	var front := F*nose(m)
	var tail := front-F*float(LENGTH[m.model[0]])
	var shoulder := front-F*2.17
	var waist := tail+2.04*F
	var r := m.mm*.00054
	var steel := Color("a7aaab")
	_warhead(g,front,r)
	g.rod(waist,shoulder,r*.915,steel,32)
	g.rod(waist,tail+1.36*F,r*.915,PIPE,32,.89)
	g.rod(tail+1.36*F,tail+.41*F,r*.814,PIPE,32,.36)
	g.rod(tail+.41*F,tail,r*.296,IRON,24,.48)
	for p: Vector3 in [shoulder,waist,waist+.25*F]:
		g.rod(p-.014*F,p+.014*F,r*.925,IRON,32)
		g.rod(p-.003*F,p+.003*F,r*.928,EDGE,32)
	for j: int in 4:
		var vane := r*U.rotated(F,j*PI*.5)
		g.face([tail+.42*F+.27*vane,tail+.42*F+.89*vane,tail+.59*F+.89*vane,tail+1.37*F+.775*vane],DARK,vane.cross(F))
		g.rod(tail+.42*F+.89*vane,tail+1.37*F+.775*vane,.009,IRON)
	for shaft: int in [-1,1]:
		var hub := tail+F*(.227+.083*shaft)
		g.rod(hub-.049*F,hub+.049*F,r*(.249+.032*shaft),VALVE,16)
		for j: int in 3:
			var tip := r*U.rotated(F,(j+.25*shaft)*TAU/3.0)
			var blade := (.23*tip.cross(F)+.034*F*shaft)
			g.face([hub+.18*tip,hub+.63*tip-blade,hub+.84*tip-.67*blade,
				hub+.89*tip+.09*blade,hub+.74*tip+.82*blade,hub+.22*tip+.41*blade],VALVE,F)
	for i: int in g.uv.size():
		g.uv[i] = Vector2(8,0)
	return g


static func _breech(g: SeaMesh, p: Vector3, r: float, coat: Color) -> void:
	g.rod(p+.08*F,p-.02*F,1.07*r,PIPE,24)
	g.rod(p-.02*F,p-.056*F,1.04*r,DARK,24)
	g.rod(p-.052*F,p-.111*F,1.05*r,coat,24,.84)
	g.rod(p-.109*F,p-.134*F,.87*r,coat,24,.61)
	# Over-centre dogs, hinges and lifting grips sit proud of the gasket.
	for i: int in 6:
		var radial := U.rotated(F,i*TAU/6.0)
		var lug := p+r*radial
		g.rod(lug+.068*F,lug-.104*F,.032,IRON)
		g.rod(lug-.104*F,lug-.138*F-.07*radial,.029,PIPE)
		g.rod(lug-.101*F,lug-.142*F,.031,VALVE,6,1,1,IRON)
	var shut := p-.131*F
	g.rod(shut,shut-.043*F,.056,IRON,8,1,1,PIPE)
	g.rod(shut-.046*F,shut-.051*F+.15*U+.069*R,.02,DARK)
	var handle := shut-R*.121
	for i: int in [-1,1]:
		g.rod(handle+i*.07*U,handle+i*.07*U-F*.053,.014,IRON)
	g.rod(handle-.07*U-F*.053,handle+.07*U-F*.053,.017,PIPE)


static func _valve(g: SeaMesh, p: Vector3, r: float) -> void:
	g.rod(p,p+U*r*1.2,r*.49,IRON,8,.62,1,VALVE)
	var hand := p+U*r*1.15
	g.hoop(hand,r*R,r*F,r*.152,VALVE,10)
	for j: int in 3:
		g.rod(hand,hand+r*F.rotated(U,TAU*j/3),r*.112,VALVE,5)


## On the British mounts the long impulse chambers sit visibly above
## the breech. The American breech mechanism is considerably shorter.
static func _air(g: SeaMesh, p: Vector3, id: String, coat: Color) -> void:
	var british := id.begins_with("B") or id.begins_with("W") or id.begins_with("U")
	var length_m := .88 if british else (.36 if id.begins_with("A") else .64)
	var r := .148 if british else .103
	var back := p+.39*F+U*(r+.045)
	var head := back+length_m*F
	g.post(p+.41*F-.024*U,r+.05,.112,PIPE,10,.61)
	g.rod(back-.21*F,back,.064,IRON,10)
	g.rod(back,back+.1*F,r*.62,coat,12,1.61)
	g.rod(back+.09*F,head,r,coat,12)
	g.rod(head,head+.104*F,r,coat,12,.66)
	g.rod(head+.089*F,head+.166*F,r*.77,IRON,10)
	g.rod(head+.124*F,head+.146*F,r*.79,VALVE,10)
	var valve := head+.22*F
	g.rod(head+.13*F,valve,.053,PIPE)
	g.rod(valve,valve-(r+.072)*U,.06,IRON)
	_valve(g,valve,.085)
	var line := p+.153*R+.035*U
	g.rod(line+.22*F,back-.17*F,.016,VALVE)
	g.rod(line+.22*F,line+1.8*F,.016,VALVE)
	g.rod(line+1.8*F,p+1.82*F,.022,PIPE)
	_valve(g,p+1.82*F,.063)


static func _controls(g: SeaMesh, m: SeaSpec.Mount, top: float, width: float, coat: Color) -> void:
	var id := m.model.get_slice("_",0)
	var left := m.model.ends_with("L")
	var handed := left or m.model.ends_with("R")
	var side := -1.0 if left else 1.0
	var at := U*top
	var reach := width*.5
	var rise := maxf(.51,m.height-top)
	if m.housing() != m.model:
		_armored_hood(g,m,at,reach,coat)
		return
	# Anti-slip walkways between the valves and the training gear.
	for i: int in [-1,1]:
		var step := at+.049*U+i*.74*F
		g.box(step,Vector3(width*.89,.092,.38),PIPE,.025)
		g.box(step+.048*U,Vector3(width*.87,.019,.34),IRON,.024)
		for j: int in 7:
			var a := step+.058*U+F*float(j-3)*.047
			g.rod(a-reach*.83*R,a+reach*.83*R,.009,PIPE,4)
	var axle := at+.153*U-.17*F
	g.rod(axle-reach*R,axle+reach*R,.039,EDGE,8)
	for p: Vector3 in m.fire:
		if top-p.y>m.mm*.00056:
			continue
		var dog := axle+R*p.x
		g.rod(dog-R*.061,dog+R*.061,.062,IRON,10)
		g.rod(dog,dog-U*.151,.033,PIPE)
		g.rod(dog,Vector3(p.x,top+.035,p.z-1.82),.015,PIPE)
	for flank: int in [-1,1]:
		if handed and flank!=side:
			continue
		var right := R*flank
		var stand := (reach+.174)*right+.171*U
		g.box(stand,Vector3(.412,.078,1.77),IRON,.12)
		for j: int in [-1,1]:
			g.rod(stand+j*.72*F,stand-.65*right+j*.66*F,.044,PIPE)
			g.rod(stand+j*.72*F,at+.74*j*F+(reach-.15)*right,.032,coat)
		var bearing := axle+(reach-.04)*right
		g.block(bearing-.397*U,Vector3(.203,.51,.36),coat,.04)
		g.rod(bearing,bearing+.192*right,.059,PIPE,10,.75)
		var hand := bearing+.187*right
		SeaOrdnance._wheel(g,hand,.195)
		g.rod(hand-.175*F,hand-.175*F+.093*right,.019,IRON,6)
		# Low cruiser mounts are worked from the side.
		if id=="IGT054":
			g.ladder(stand-.45*F,at+(reach-.08)*right-.45*F,.17*F)
		elif not handed:
			SeaOrdnance._seat(g,stand-.62*F+.035*U,.42)
	if id=="AGT005":
		_cupola(g,at+.15*F,rise,coat)
		return
	var p := at+(reach*(.82 if handed else .33)*side)*R+.16*F
	g.block(p,Vector3(.46,rise*.61,.38),coat,.087,.88)
	g.box(p+U*(rise*.54)-F*.205,Vector3(.45,.263,.067),IRON,.03)
	for i: int in [-1,1]:
		var gauge := p+U*(rise*.54)+R*.116*i-F*.229
		g.rod(gauge,gauge-.031*F,.084,VALVE,16,1,1,SeaColors.CANVAS)
		g.rod(gauge-.036*F,gauge-.036*F+.037*U+.039*R*i,.008,DARK,4)
	var index := p+U*(rise*.61)
	g.post(index,.044,.226,IRON,16)
	g.rod(index+.044*U,index+.073*U,.212,VALVE,16,1,1,PIPE)
	var optics := p+(rise-.067)*U
	g.rod(index,optics,.059,IRON,10)
	g.rod(optics-F*.18,optics+F*.36,.068,PIPE,10,1.18,1,SeaColors.GLASS)
	g.rod(optics-F*.14,optics-F*.256,.043,DARK,8,1,1,HOLE)
	g.rod(index+.055*U,index+.067*U-.44*R*side,.027,PIPE)
	var drive := at-side*reach*.34*R+.22*F
	g.box(drive+.112*U,Vector3(.38,.235,.53),PIPE,.069)
	g.rod(drive+.247*U,drive+.247*U+.42*F,.157,IRON,12)
	for i: int in 5:
		var ring := drive+.247*U+.077*i*F
		g.rod(ring,ring+F*.034,.167,PIPE,12)
	if id in ["GGT014","GGT078","BGT090","AGT004","AGT072"]:
		# The trainer works on top of the bank behind a guard rail.
		for j: int in [-1,1]:
			var x := at+.08*U+.66*F+j*(reach*.68)*R
			g.rod(x,x+U*.64,.02,coat)
			g.rod(x+U*.64,x+U*.64-1.27*F,.021,PIPE)
			g.rod(x+U*.64-1.27*F,x-1.27*F,.02,coat)
			g.rod(x+U*.64,at+.72*U+.79*F,.023,coat)


## Z-39, Boston, 1945. The conical hood sat ahead of the race. The
## access ladder, paired doors and raft rack all turned with the tubes.
static func _armored_hood(g: SeaMesh, m: SeaSpec.Mount, at: Vector3, reach: float, coat: Color) -> void:
	var p := at+1.58*F
	g.block(at+.77*F-.04*U,Vector3(2.42,.092,3.51),PIPE,.09,1,IRON)
	g.block(p+.045*U,Vector3(1.66,.81,1.84),PIPE,.12)
	g.block(p+.85*U,Vector3(1.74,.049,1.90),coat,.14)
	g.post(p+.891*U,.074,.82,IRON,32)
	g.post(p+.949*U,.41,.802,coat,32,.85)
	g.post(p+1.35*U,.065,.684,coat,32,.92)
	g.post(p+1.413*U,.05,.63,coat,32,.58)
	g.post(p+1.46*U,.065,.181,PIPE,18,.88)
	for sign_x: int in [-1,1]:
		var side := sign_x*R
		var port := p+1.11*U+side*.751
		g.rod(port-.042*side,port+.055*side,.155,PIPE,16,.92,1,coat)
		g.rod(port+.05*side,port+.064*side,.081,IRON,16,1,1,SeaColors.GLASS)
		for j: int in [-1,1]:
			var door := p+.45*U+side*.839+.39*j*F
			g.box(door,Vector3(.051,.713,.731),IRON,.01)
			g.box(door+.024*side,Vector3(.05,.665,.69),coat,.023)
			var handle := door+.085*side-.245*j*F
			g.rod(handle-.06*U,handle+.06*U,.016,IRON)
			for end: int in [-1,1]:
				g.box(door+side*.055+.23*end*U+.31*j*F,Vector3(.06,.061,.105),PIPE,.016)
				g.rod(handle+.06*end*U,handle+.06*end*U-.042*side,.012,IRON,5)
		var ladder := at+.57*F+side*(reach+.075)
		g.ladder(ladder-.87*U,ladder+.09*U,.18*F)
	# Firing linkages run across the back of the platform to each breech.
	var axis := at-.91*F+.176*U
	g.rod(axis-reach*R,axis+reach*R,.036,PIPE,10)
	for end: Vector3 in m.fire:
		var box := axis+end.x*R
		g.box(box-.06*U,Vector3(.135,.155,.218),IRON,.018)
		g.rod(box-.033*R,box+.063*R,.095,coat,12)
		g.rod(box,box+.14*U,.027,PIPE,8)
		var latch := end+.416*U+.23*F-.096*R
		g.rod(box+.128*U,latch,.014,IRON)
		g.rod(latch,latch+.22*U+.14*F,.022,PIPE)
		g.rod(latch+.22*U+.12*F,latch+.22*U+.252*F,.026,DARK)
	g.rod(axis,at+.63*F+.145*U,.037,IRON,10)
	var raft := SeaMesh.new()
	SeaHardware._raft(raft,Vector3(1.51,.32,1.81),SeaColors.CANVAS)
	for i: int in 2:
		g.stamp(raft,Transform3D(Basis.IDENTITY,at+3.53*F+(.17+.306*i)*U))


## The after quintuple on the American destroyers carried a cylindrical
## shelter to protect the crew from the blast of the nearby five-inch guns.
static func _cupola(g: SeaMesh, p: Vector3, h: float, coat: Color) -> void:
	var radius := .86
	g.post(p,.16,radius+.087,IRON,32)
	g.post(p+.09*U,h-.32,radius,coat,32)
	for ring: float in [.162,h-.257]:
		g.post(p+ring*U,.032,radius+.033,PIPE,32)
	g.post(p+(h-.24)*U,.187,radius+.069,coat,32,.14)
	g.post(p+(h-.055)*U,.056,.137,IRON,14,.8)
	for i: int in 16:
		var out := F.rotated(U,TAU*i/16)
		var foot := p+out*radius
		g.rod(foot+.166*U,foot+(h-.25)*U,.012,PIPE,5)
		g.rod(foot+(h-.214)*U,p+(h-.052)*U+.12*out,.01,PIPE,5)
	var hatch := p+.23*U-F*radius
	g.block(hatch,Vector3(.576,.99,.057),IRON,.025)
	g.block(hatch+.023*U-.023*F,Vector3(.532,.942,.06),coat,.026)
	g.rod(hatch-.18*R+.44*U-.076*F,hatch-.18*R+.55*U-.076*F,.013,IRON)
	g.ladder(p-R*radius-U*.056,p-R*(radius+.106)+U*(h-.2),F*.176)


## Blast shields have a separate trainer's station, overhanging hood
## and service hatches. The twin installations on Kitakami are handed.
static func _shield(g: SeaMesh, m: SeaSpec.Mount, top: float, coat: Color) -> void:
	var id := m.model.get_slice("_",0)
	var p := Vector3(0,0,.11)
	var w := m.radius-.12
	var d := 4.7
	match id:
		"GGT084":
			d = 3.42
			p.z = -.18
		"JGT171": p.x = -.09
		"JGT036":
			p.z = .56
			d = 5.22
		"JGT077","JGT078":
			p = Vector3(.31 if id=="JGT077" else -.31,0,1.22)
			w = 2.09
			d = 2.86
	var high := m.height-.16
	var eave := high-.43
	g.block(p+.165*U,Vector3(2*w,eave-.165,d),coat,.43)
	g.block(p+eave*U,Vector3(2*w,.43,d),coat,.43,.84,coat.darkened(.13))
	# Drip rail and the coaming at the bottom of the sheet steel.
	for y: float in [.17,eave-.024]:
		g.block(p+y*U,Vector3(2*w+.05,.038,d+.05),PIPE,.46)
	var roof := p+high*U
	for port: Vector3 in m.fire:
		# Glands seal the tube against the front and rear bulkheads.
		for end: int in [-1,1]:
			var out := F*end
			var throat := Vector3(port.x,port.y,p.z)+out*d*.5
			var r := m.mm*.00054
			g.rod(throat-out*.10,throat+out*.07,r*1.109,IRON,24)
			g.rod(throat+out*.057,throat+out*.156,r*1.097,coat,24,.912)
		var hatch := roof+R*(port.x-p.x)-F*d*.227
		g.block(hatch,Vector3(.543,.048,.566),IRON,.05)
		g.block(hatch+.044*U,Vector3(.505,.051,.514),coat,.044)
		g.rod(hatch+.105*U-.14*R,hatch+.105*U+.14*R,.014,IRON)
		g.rod(hatch+.08*U+.233*F-.197*R,hatch+.08*U+.233*F+.197*R,.023,PIPE)
	for side: int in [-1,1]:
		var out := R*side
		var wall := p+out*w+.26*U
		var h := eave-.37
		g.block(wall,Vector3(.064,h,.637),IRON,.025)
		g.block(wall+.033*U+.021*out,Vector3(.08,h-.065,.572),coat,.024)
		for s: int in [-1,1]:
			g.box(wall+.06*out+F*.293+U*(.5+.33*s)*h,Vector3(.05,.08,.103),PIPE)
			var port := wall+F*s*d*.254+U*(eave-.49)
			g.box(port,Vector3(.084,.196,.383),IRON)
			g.box(port+.028*out,Vector3(.078,.12,.312),SeaColors.GLASS)
			g.box(port+U*.114+out*.062,Vector3(.24,.037,.42),coat)
		var grip := wall+.088*out-.19*F+.46*h*U
		g.rod(grip,grip+.154*U,.018,DARK)
		var edge := roof+out*w*.78
		g.rod(edge+.31*d*F+.117*U,edge-.31*d*F+.117*U,.019,PIPE)
		for j: int in [-1,0,1]:
			g.post(edge+j*.31*d*F,.124,.019,IRON,6)
		var vent := roof+w*.38*out+.15*d*F
		g.post(vent,.122,.183,DARK,16)
		g.post(vent+.106*U,.057,.22,coat,16,.91)
		# Sight aperture with an armoured eyebrow.
		var window := p+d*.5*F+out*.47*w+.53*(eave+top)*U
		g.box(window,Vector3(.451,.138,.036),DARK)
		g.box(window+.093*U+.033*F,Vector3(.488,.037,.158),PIPE)
	if id=="GGT084":
		var entry := p-d*.5*F+top*U
		g.block(entry,Vector3(.708,eave-top,.036),IRON)
		g.block(entry-.022*F+.038*U,Vector3(.65,eave-top-.076,.031),coat)
