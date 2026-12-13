class_name SeaScout
extends SeaMesh
## A static shipboard scout. Local Z runs from the nose to the tail.
## The stations use fractions of the full length, including the float.
const F := Vector3.FORWARD
const R := Vector3.RIGHT
const U := Vector3.UP
const NAMES := {"os2u":"Vought OS2U Kingfisher", "sc1":"Curtiss SC-1 Seahawk",
	"ar196":"Arado Ar 196", "e13a":"Aichi E13A1", "e8n":"Nakajima E8N2",
	"f1m":"Mitsubishi F1M2", "ro43":"IMAM Ro.43", "ro43_fold":"IMAM Ro.43   ·   Folded",
	"re2000":"Reggiane Re.2000"}
const BADGES := {"US":1,"JP":3,"DE":4,"NL":5,"FR":6,"IT":7,"SU":8}
const SHADER := preload("res://scripts/game/sea/scout.gdshader")
const MARKINGS := preload("res://assets/sea/air_badges.svg")
const DARK := Color("263238")
const GLASS := Color("29475924")
const YELLOW := Color("e5b841")
const RIM := Color("69767c")
var plane: String
var span: float
var length_m: float
var height: float
var coat := Color("33485a")
var lower := Color("bfc7ca")
var middle := Color("6e8292")
var axis: float
var radius: float
var wing_z: float
var early := false
var folded := false


static func finish(s: SeaSpec) -> ShaderMaterial:
	var wing := int(BADGES.get(s.navy,2))
	if s.navy=="US" and s.year<1942:
		wing = 0
	var mat := ShaderMaterial.new()
	mat.shader = SHADER
	mat.set_shader_parameter("grain",Mats.noise_tex())
	mat.set_shader_parameter("markings",MARKINGS)
	mat.set_shader_parameter("wing",wing)
	mat.set_shader_parameter("side",9 if wing==2 else (11 if wing==7 else wing))
	mat.set_shader_parameter("striped",wing==7 and s.year<1942)
	return mat


func _init(equipment: String, size: Vector3, year: int) -> void:
	folded = equipment.ends_with("_fold")
	plane = equipment.trim_suffix("_fold")
	span = size.x
	length_m = size.z
	height = size.y
	axis = height*.598
	early = year<1942
	radius = .594
	wing_z = .398
	var chord := 2.34
	var tip := .84
	var twin := false
	var blades := 2
	var glazing := Vector2(.294,.665)
	match plane:
		"os2u":
			if early:
				coat = Color("778b94")
				middle = Color("82949e")
		"sc1":
			coat = Color("25364a")
			middle = Color("28394c")
			lower = Color("3a4c5f")
			radius = .714
			wing_z = .417
			chord = 2.87
			tip = .54
			blades = 4
			glazing.y = .51
		"ar196":
			coat = Color("44564f")
			middle = Color("354740")
			lower = Color("96afba")
			radius = .705
			wing_z = .38
			chord = 2.72
			tip = .68
			blades = 3
			twin = true
			glazing = Vector2(.319,.589)
		"e13a","e8n","f1m":
			coat = Color("293f34")
			middle = Color("35483a")
			lower = Color("bdc1ad")
			blades = 3
			if plane=="e13a":
				radius = .691
				wing_z = .402
				chord = 3.08
				tip = .58
				twin = true
				glazing = Vector2(.308,.657)
			elif plane=="f1m":
				radius = .646
				chord = 1.65
				tip = .78
			else:
				radius = .589
				wing_z = .377
				blades = 2
				chord = 1.43
				tip = .93
		"ro43","re2000":
			coat = Color("babcbc") if early else Color("4b5341")
			middle = Color("a6adb2") if early else Color("555c46")
			lower = Color("bcc2b9")
			blades = 3
			if plane=="ro43":
				axis = 2.168
				radius = .596
				wing_z = .39
			else:
				radius = .681
				axis = 1.84
				wing_z = .372
				chord = 2.31
				tip = .54
				glazing = Vector2(.338,.512)
	var open := plane in ["f1m","e8n","ro43"]
	_hull(open)
	_cowl(at(.042 if plane=="re2000" else .112,axis),blades)
	if plane=="ro43":
		_gull()
	elif open:
		_biplane(chord,tip)
	else:
		_canopy(glazing.x,glazing.y)
		_wings(chord,tip)
	_tail()
	if plane=="re2000":
		# The wheels are retracted. Struts on the launch car support
		# the fuselage at four pickup points clear of the propeller.
		for side: int in [-1,1]:
			for t: float in [.265,.414]:
				var foot := at(t,-.442)+R*side*.62
				var lug := at(t,axis-.566)+R*side*.347
				rod(foot,lug,.087,RIM,9)
				rod(foot,lug+F*length_m*(.149 if t>.4 else -.149),.054,DARK,7)
				rod(lug-.074*U,lug+.039*U,.129,DARK,9)
	else:
		_floats(twin)
	_carriage(.108*span if twin else 0.0)


func at(station: float, y: float) -> Vector3:
	return Vector3(0,y,(station-.5)*length_m)


## Shared vertices preserve curvature at the leading edges and between
## fuselage stations. Reserve separate UV bands for the aircraft skin
## so wing paint never spills onto structural parts or the launch car.
func _skin(rings: Array[PackedVector3Array], color: Color, belly: Color, side := 1, badge := "", mark := Vector3.ZERO, diameter := 1.0) -> void:
	var start := vertices.size()
	var n := rings[0].size()
	for i: int in rings.size():
		var ring := rings[i]
		for j: int in n:
			var left := ring[(j+1)%n]-ring[(j-1+n)%n]
			var along := rings[mini(i+1,rings.size()-1)][j]-rings[maxi(i-1,0)][j]
			var normal := side*left.cross(along).normalized()
			var p := ring[j]
			var tint := belly.lerp(color,smoothstep(-.62,.15,normal.y))
			var coord := Vector2.ZERO
			if badge=="side" or badge=="crew":
				tint = tint.lerp(middle,1.0-smoothstep(.18,.64,absf(normal.y)))
				coord = Vector2(.5,-7.5)+Vector2(.5*(p.z-mark.z),mark.y-p.y)/diameter
			elif badge=="float":
				coord = Vector2(16.0+.5+p.z/length_m,p.y)
			elif badge=="wing":
				coord = Vector2(.5,8.5)+Vector2(.5*(p.x-mark.x),p.z-mark.z)/diameter
				if plane=="ro43":
					coord.x = .5+.5*(absf(p.x)-absf(mark.x))/diameter
				if not early and plane in ["os2u","sc1"] and side*normal.y>0.0:
					tint.a = .74
				if plane=="e13a" and i<=2 and (j<=2 or j>=22):
					tint = YELLOW
			vertices.append(p)
			normals.append(normal)
			colors.append(tint)
			uv.append(coord)
			if i==0 or (badge=="crew" and i in [3,5] and j>=3 and j<7):
				continue
			var a := start+(i-1)*n+j
			var b := start+(i-1)*n+(j+1)%n
			if side<0:
				indices.append_array([a,b,a+n,b,b+n,a+n])
			else:
				indices.append_array([a,a+n,b,b,a+n,b+n])
	face(rings[0],color,rings[0][0]-rings[1][0])
	face(rings[-1],color,rings[-1][0]-rings[-2][0])


func _rings(rows: Array[Vector4], x := 0.0) -> Array[PackedVector3Array]:
	var result: Array[PackedVector3Array] = []
	for row: Vector4 in rows:
		var ring := PackedVector3Array()
		var p := at(row.x,row.y)+R*x
		for j: int in 20:
			var a := TAU*j/20.0
			ring.append(p+R*row.z*cos(a)+U*row.w*sin(a))
		result.append(ring)
	return result


func _hull(open: bool) -> void:
	var r := radius
	var rings := _rings([Vector4(.142,axis,.94*r,.94*r),
		Vector4(.242,axis,.89*r,1.04*r),Vector4(.348,axis,.893*r,1.11*r),
		Vector4(.49,axis-.016,.846*r,r),Vector4(.63,axis,.715*r,.90*r),
		Vector4(.80,axis+.048,.405*r,.62*r),Vector4(.91,axis+.082,.193*r,.397*r),Vector4(.99,axis+.085,.04,.056)])
	if open:
		rings.insert(3,_rings([Vector4(.445,axis,.864*r,1.05*r)])[0])
		_cockpit(rings[2],rings[3],true)
		_cockpit(rings[4],rings[5],false)
	_skin(rings,coat,lower,1,"crew" if open else "side",at(.697,axis+.012),r*1.41)


## Leave the top four panels out of each crew position. A recessed
## seat and a framed windscreen remain visible between the wings.
func _cockpit(front: PackedVector3Array, rear: PackedVector3Array, pilot: bool) -> void:
	var rim := PackedVector3Array()
	for i: int in 5:
		rim.append(front[3+i])
	for i: int in 5:
		rim.append(rear[7-i])
	var bottom := front[5].lerp(rear[5],.5)-.61*U
	for i: int in rim.size():
		var a := rim[i-1]
		var b := rim[i]
		face([a,b,b-.63*U,a-.63*U],DARK,bottom-(a+b)*.5)
		rod(a,b,.029,Color("5c4939"),7)
	box(bottom,Vector3(radius,.11,front[5].distance_to(rear[5])),SeaColors.HOLE,.058)
	var seat := bottom-(.187*F if pilot else -.235*F)
	box(seat+.135*U,Vector3(.379,.071,.388),Color("614b3c"),.047)
	box(seat+.301*U+F*(-.161 if pilot else .161),Vector3(.372,.392,.055),Color("62483b"),.033)
	if pilot:
		var top := front[5]+.299*U-.13*F
		for k: int in [-1,1]:
			var foot := front[5-k*2]
			var corner := top+k*R*.132
			face([front[5],foot,corner,top],GLASS,F)
			face([foot,foot-.305*F,corner],GLASS,k*R)
			rod(corner,foot,.017,middle)
			rod(corner,foot-.302*F,.016,middle)
			rod(top,corner,.021,middle)
	else:
		rod(rear[4]-.031*U,rear[4]+.101*U,.025,DARK)
		var p := rear[4]+.112*U+.162*F
		rod(p,p-.32*F,.044,DARK,7)
		rod(p-.32*F,p-.921*F,.021,SeaColors.IRON)
		rod(p-.14*F,p-.14*F+U*.081,.11,DARK,8)


func _cowl(hub: Vector3, blades: int) -> void:
	var r := radius
	var p := hub-F*.29
	rod(p-F*.82,p,r,coat,28,.967,1,SeaColors.HOLE)
	hoop(p-F*.027,R*r*.919,U*r*.919,r*.093,coat,24)
	for j: int in 9:
		var side := U.rotated(F,j*TAU/9.0)*r
		rod(p+.23*side,p+.78*side,.079,SeaColors.IRON,7,.83)
		rod(p+.17*side+.079*F,p+.65*side+.061*F,.017,RIM,5)
		rod(p-F*.77+.95*side,p-F*.92+.958*side,.057,DARK,8)
		if plane=="ar196":
			for s: float in [-.11,.11]:
				var valve := p+.96*side.rotated(F,s)-F*.112
				rod(valve,valve-.124*F,.042,middle,9,2.0)
				rod(valve-.124*F,valve-.355*F,.084,middle,9,.58)
	rod(p,hub+.019*F,r*.34,RIM,18,.63)
	rod(hub-.077*F,hub+.183*F,r*.314,middle,18,.24)
	for j: int in blades:
		var reach := U.rotated(F,j*TAU/blades+.55)*(2.25*r)
		var edge := reach.cross(F)*.065+.027*F
		var mid := hub+.51*reach
		var end := hub+.93*reach
		face([hub+.06*reach,mid-edge,end-.73*edge,end+.79*edge,mid+edge],DARK,F)
		face([end-.73*edge,hub+reach-.29*edge,hub+reach+.51*edge,end+.79*edge],DARK if plane=="ar196" else YELLOW,F)
	if plane in ["ar196","f1m","re2000"]:
		rod(hub-.044*F,hub+.101*F,.231,coat,16,.83)
		rod(hub+.1*F,hub+.321*F,.192,coat,16,.22)


func _canopy(front: float, back: float) -> void:
	var r := radius*.733
	var prev := PackedVector3Array()
	var steps := 4 if plane in ["sc1","re2000"] else 8
	for i: int in steps+1:
		var u := float(i)/steps
		var low := at(lerpf(front,back,u),axis+radius*.555)
		var dome := (.68 if i in [0,steps] else 1.55-.24*u)*r
		var rim := PackedVector3Array()
		var width := r*(.79 if i in [0,steps] else 1.0-.186*u)
		for k: int in 7:
			var a := PI*k/6
			var q := low+R*width*cos(a)+U*dome*pow(maxf(0,sin(a)),.54)
			rim.append(q)
			if i>0 and (k!=3 or plane!="sc1"):
				rod(prev[k],q,.016,middle,5)
			if k>0:
				rod(rim[k-1],q,.023,coat,6)
				if i>0:
					face([prev[k-1],rim[k-1],q,prev[k]],GLASS,(q+rim[k-1])*.5-low)
		prev = rim
	var mast := at(front+.089,axis+radius*1.61)
	rod(mast,mast+.39*U,.034,coat,8,.38)
	rod(mast+.39*U,at(.936,height-.113),.009,DARK,5)
	if plane=="ar196":
		var gun := at(back-.003,axis+radius)+.09*R
		rod(gun,gun-.21*F,.068,SeaColors.IRON,9)
		rod(gun-.21*F,gun-.985*F,.027,DARK,8)
		rod(gun-.098*F,gun-.098*F+.137*R,.092,DARK,10)


func _wings(chord: float, tip: float) -> void:
	var root := at(wing_z,axis-radius*.46)
	for side: int in [-1,1]:
		_foil(root,side,span*.5,chord,tip,.072,true)
		if plane=="ar196":
			var muzzle := root+side*1.63*R+U*.16
			rod(muzzle+1.09*F,muzzle+1.77*F,.042,DARK,9)
		var lamp := root+R*side*(span*.497)+U*(span*.035)
		rod(lamp+.091*F,lamp-.065*F,.043,Color("b63522") if side<0 else Color("119461"),9,.76)


func _biplane(chord: float, tip: float) -> void:
	var lower_root := at(wing_z,axis-radius*.46)
	var upper_root := at(wing_z-.045,height*.93)
	for side: int in [-1,1]:
		var out := side*R
		_foil(lower_root,side,.475*span,chord*.97,tip,.072)
		_foil(upper_root,side,span*.50,chord,tip,.028,true)
		var foot := lower_root+(out+.072*U)*(.292*span)
		var cap := upper_root+(out+.028*U)*(.297*span)
		if plane=="f1m":
			rod(foot,cap,.091,middle,12,1,2.71)
		else:
			for s: int in [-1,1]:
				var forward := F*s*.223*chord
				rod(foot+forward,cap+forward,.048,middle,8,1,1.74)
				rod(foot+forward,cap-forward,.012,DARK)
		for s: int in [-1,1]:
			var tie := s*.20*F*chord
			var root := lower_root+out*radius*.86+tie
			var top := upper_root+out*radius*.983+tie
			rod(at(.29,axis+radius*.65)+out*radius*.612+tie*.81,top,.047,middle,8)
			rod(root,cap+tie,.012,DARK,5)
			rod(top,foot+tie,.012,DARK,5)
		var lamp := upper_root+(out+.028*U)*(.497*span)
		rod(lamp+.085*F,lamp-.061*F,.036,Color("b63522") if side<0 else Color("119461"),8)
	rod(upper_root-F*chord*.452,at(.902,height-.13),.009,DARK,5)


## Both Ro.43 wings bend into the fuselage. The outer wing cell,
## bracing and stabilizing float fold aft together at the two hinges.
func _gull() -> void:
	var upper := at(.352,3.291)
	var bottom := at(wing_z,1.451)
	for side: int in [-1,1]:
		var out := side*R
		_foil(upper,side,.5*span,1.682,.891,.022,true)
		_foil(bottom,side,.433*span,1.561,.92,.011)
		var first := vertices.size()
		for k: int in [-1,1]:
			var lead := .424*k*F
			var a := bottom+out*3.641+.041*U+lead
			var b := upper+out*4.101+.093*U+lead
			rod(a,b,.049,middle,8,1,1.69)
			var c := bottom+out*1.041+lead
			var d := upper+out*1.041+lead
			rod(c,d,.042,middle,8)
			rod(a,d,.014,DARK,6)
			rod(b,c,.014,DARK,6)
			if k==1:
				rod(a,b-2*lead,.024,RIM,5)
			var strut := at(wing_z,.996)+out*4.341+lead
			rod(strut,a,.036,middle,7)
			rod(strut,bottom+out*4.41+lead,.047,middle,7)
		_float(4.34*side,.655,.26,.497,.204)
		_fold(first,side)
		for y: float in [1.46,3.303]:
			var hinge := at(.432,y)+out*.979
			post(hinge-.102*U,.231,.085,RIM,9)
	rod(at(.433,3.083),at(.912,height-.081),.011,DARK,5)


func _fold(first: int, side: int) -> void:
	if not folded:
		return
	var hinge := at(.432,0)+R*.979*side
	var pivot := Basis(U,-1.515*side)
	for i: int in range(first,vertices.size()):
		vertices[i] = hinge+pivot*(vertices[i]-hinge)
		normals[i] = pivot*normals[i]


func _foil(root: Vector3, side: int, wide: float, chord: float, tip: float, rise: float, painted := false) -> void:
	var rings: Array[PackedVector3Array] = []
	var rib := Vector3.ZERO
	var gull := plane=="ro43" and wide>span*.25
	var hinge := .979/wide if gull else .2
	var first := vertices.size()
	for f: float in [0.0,hinge,.37,.69,.91,.96,.987,1.0]:
		var p := root+(side*R+U*rise)*wide*f
		if gull and f==0:
			p.y += -.417 if painted else .369
		var taper := lerpf(1.0,tip,maxf(0.0,(f-.22)/.78))
		var round_tip := sqrt(1.0-pow(maxf(0.0,(f-.91)/.094),2))
		var section := chord*taper*round_tip
		var ring := PackedVector3Array()
		for i: int in 24:
			var t := .5-.5*cos(i*TAU/24.0)
			var mean := .087*t*(1.0-t)
			var thick := .136*sqrt(t)*(1.0-t)
			var offset := mean+thick if i<12 else mean-thick
			ring.append(p+section*(F*(.5-t)+U*offset))
		# Aileron and elevator hinges end at the rounded tip.
		if f>.36 and f<.97:
			var end := ring[8]+U*.001
			if rib!=Vector3.ZERO:
				rod(rib,end,.009,coat.darkened(.21),5)
			rib = end
		rings.append(ring)
		if gull and f==hinge:
			_skin(rings,coat,lower,side)
			rings = [ring]
			first = vertices.size()
	var mark := root+R*wide*(.816 if gull else .689)*side
	_skin(rings,coat,lower,side,"wing" if painted else "",mark,minf(1.43,chord*tip*.85))
	if gull: _fold(first,side)


func _tail() -> void:
	var top := height-.04
	var tail := at(.895,axis+.097)
	var shape := PackedVector3Array([at(.747,axis),at(.789,axis+.32),at(.838,top-.406),at(.872,top-.086),
		at(.906,top),at(.943,top-.099),at(.976,top-.305),at(1,axis+.24),at(.979,axis-.054),at(.895,axis-.122)])
	var rim := PackedVector3Array()
	for i: int in shape.size():
		rim.append(shape[i])
		if i>=2 and i<=6:
			for w: float in [.333,.667]:
				rim.append(shape[i].cubic_interpolate(shape[i+1],shape[i-1],shape[i+2],w))
	for side: int in [-1,1]:
		_foil(tail,side,span*.174,length_m*.148,.54,.012)
		var offset := R*side*.043
		var profile := Transform3D(Basis.IDENTITY,offset)*rim
		face(profile,coat,R*side)
		if plane in ["ro43","re2000"]:
			var cross := at(.911,axis+.61)+1.066*offset
			var white := Color("edeadf")
			box(cross,Vector3(.008,.204,1.04),white)
			box(cross,Vector3(.009,1.181,.209),white)
		rod(at(.917,top-.085)+offset,tail+offset,.012,middle,6)
	for i: int in rim.size():
		rod(rim[i-1],rim[i],.043,coat,6)


func _floats(twin: bool) -> void:
	var gap := .108*span if twin else 0.0
	for x: float in [-gap,gap] if twin else [0.0]:
		_float(x,0,0.0,.85,.454 if twin else .508)
	if plane=="f1m":
		rod(at(.266,.84),at(.307,axis-.264),.209,middle,14,.98,1.87)
	for side: int in [-1,1]:
		var a := at(.266,.85)+R*side*maxf(.25,gap)
		var b := at(.466,.819)+R*side*maxf(.25,gap)
		var high := R*side*(radius*.68)
		var c := at(.318,axis-.32)+high
		var d := at(.483,axis-.298)+high
		rod(a,c,.083,middle,10,.75,.57)
		rod(b,d,.081,middle,10,.74,.63)
		rod(a,d,.009,DARK,5)
		rod(b,c,.009,DARK,5)
		if twin:
			rod(a,at(.334,axis-.26)+R*side*gap*1.35,.048,middle)
			rod(b,at(.469,axis-.26)+R*side*gap*1.35,.055,middle)
			continue
		if plane=="ro43": continue
		var wingtip := .401*side*span
		var foot := axis*.312
		_float(wingtip,foot,wing_z-.151,wing_z+.133,.192)
		for z: float in [-.049,.035]:
			var spar := at(wing_z+z,foot+.313)+R*wingtip
			var y := axis-radius*.46+absf(wingtip)*.072
			rod(spar,at(wing_z+z*.85,y)+R*wingtip,.044,middle,8)
			rod(spar,at(wing_z-z,y-.108)+R*wingtip*.79,.012,DARK,5)


## Raised bow, planing step and tapered stern. Float struts attach to
## the crown. The catapult's trolley supports the keel below the step.
func _float(x: float, y: float, front: float, stern: float, r: float) -> void:
	var d := stern-front
	var rings := _rings([Vector4(front,y+1.37*r,.018,r*.137),
		Vector4(front+.058*d,y+1.19*r,r*.681,r*.663),
		Vector4(front+.186*d,y+1.05*r,r*.928,r*.951),
		Vector4(front+.50*d,y+r,r,r),
		Vector4(front+.513*d,y+r*1.082,r*.939,r*.846),
		Vector4(front+.736*d,y+r*1.05,r*.716,r*.708),
		Vector4(stern,y+r*1.14,r*.163,r*.313)],x)
	_skin(rings,middle,lower,1,"float" if r>.4 else "")
	for j: int in [0,10]:
		for i: int in range(1,rings.size()):
			rod(rings[i-1][j],rings[i][j],r*.044,coat,5)


## Rail shoes 1.32 m apart. A pair of padded saddles holds the keel.
## The craft is located by its waterline, 66 cm above the guide rails.
func _carriage(gap: float) -> void:
	for side: int in [-1,1]:
		var x := R*side*.66
		box(at(.343,-.534)+x,Vector3(.194,.245,.24*length_m),RIM,.04)
		rod(at(.274,-.405)+x,at(.411,.05)+x*.69,.045,DARK,6)
	for station: float in [.265,.414]:
		var p := at(station,0)
		box(p-U*.474,Vector3(maxf(1.59,2.0*gap+.89),.181,.23),RIM,.025)
		for x: float in [-gap,gap] if gap>0 else [0.0]:
			var center := p+x*R+U*(.037 if station<.35 else .003)
			for side: int in [-1,1]:
				var lip := center+side*.37*R+.138*U
				rod(center-.076*U,lip,.093,DARK,8)
				rod(p+(.55*side+x)*R-.45*U,lip,.067,RIM,6)
				rod(p+(.55*side+x)*R-.45*U,center-.087*U,.045,RIM,6)
