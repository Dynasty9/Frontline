class_name SeaDirector
extends SeaMesh
## A trainable station measured from the bearing. The transverse
## dimension is the optical baseline between objective centres.
const TYPES := ["seetakt","seetakt_top","seetakt_dd"]
const U := Vector3.UP
const F := Vector3.FORWARD
const R := Vector3.RIGHT
const STEEL := SeaColors.STEEL
const PIPE := SeaColors.PIPE
const IRON := SeaColors.IRON
const DARK := SeaColors.DARK


func _init(kind: String, size: Vector3, s: SeaSpec) -> void:
	var top := kind=="seetakt_top"
	var axis := size.y*U
	var radius := size.z*.5
	if kind=="seetakt_dd":
		post(-.041*U,.178,.514,IRON,16)
		rod(.134*U,axis,.324,PIPE,16,.69)
		post(axis-.463*U,.916,.333,STEEL,16)
		post(axis-.582*U,.123,.396,DARK,16)
		_array(axis+.683*F,size.x)
		return
	var hut := s.family=="Scharnhorst" or s.id=="admiral_hipper" or (s.id=="tirpitz" and top)
	_base(axis,radius)
	_optics(axis,radius,size.x*.5)
	if not hut:
		# The enlarged hoods carry the aerial directly on the front.
		_array(axis+.22*U+F*(radius+.45),4.0)
		if top:
			for side: int in [-1,1]:
				rod(axis+.76*U+.39*side*R,axis+1.88*U,.027,PIPE,6)
			post(axis+.74*U,1.28,.038,STEEL,7)
			rod(axis+1.94*U-.11*R,axis+1.94*U+.11*R,.028,IRON)
		return
	var w := minf(1.37,.925*radius)
	var h := 2.37 if top and s.id=="scharnhorst" else 1.95
	var mid := axis + U*(.68+.5*h)
	var roof := mid+U*(.5*h)
	box(mid,Vector3(w*2,h,2*w),STEEL,.175)
	box(roof,Vector3(w*2.07,.093,2.07*w),PIPE,.144)
	var series := 6.0 if s.id=="gneisenau" and top else 4.0
	_array(mid+F*(w+.42),series)
	if top:
		_observer(roof,w)
		match s.id:
			"scharnhorst": _timor(mid+F*(radius+.48)-1.79*U,3.53)
			"tirpitz": _timor(roof+1.37*U+F*(w+.11),2.7)
			"admiral_hipper": _timor(mid-F*(w+.34),3.3)
	else:
		box(roof+U*.06,Vector3(.89,.146,.64),STEEL,.11)
	ladder(axis-F*(radius+.172),roof-F*(w+.16),.213*R)


func _base(axis: Vector3, radius: float) -> void:
	var collar := axis-.671*U
	post(-.062*U,.21,radius*.83,PIPE,24)
	rod(U*.118,collar,radius*.73,STEEL,28)
	post(collar-.132*U,.165,radius*.82,DARK,24)
	post(collar,.172,radius*.96,PIPE,28,1.04)
	rod(collar+.146*U,axis+.589*U,radius,STEEL,28,1,1,Color.TRANSPARENT,3)
	post(axis+.581*U,.169,radius,STEEL,28,.925)
	post(axis+.743*U,.034,radius*.93,PIPE,28)
	for j: int in 14:
		var v := R.rotated(U,j*TAU/14.0)
		post(axis+.769*U+v*.844*radius,.057,.034,IRON,6)
	for side: int in [-1,1]:
		var hatch := axis-F*.95*radius+R*side*.24
		box(hatch,Vector3(.437,.893,.154),PIPE,.04)
		box(hatch-.068*F,Vector3(.393,.854,.136),STEEL,.053)
		rod(hatch-.132*F,hatch-.174*F,.099,IRON,9,1,1,SeaColors.GLASS)


func _optics(axis: Vector3, radius: float, reach: float) -> void:
	for side: int in [-1,1]:
		var arm := side*R
		var start := axis+arm*radius
		var sleeve := start+.731*arm
		var end := axis+arm*reach
		rod(start-arm*.28,sleeve,.728,STEEL,16,.81)
		rod(sleeve,sleeve+arm*.155,.508,PIPE,16,.84)
		rod(sleeve+arm*.11,end,.201,STEEL,16)
		for p: Vector3 in [sleeve+arm*.28,end-arm*.362]:
			rod(p,p+arm*.087,.251,IRON,14)
		box(end,Vector3(.658,.621,.745),STEEL,.11)
		rod(end+F*.336,end+F*.489,.276,PIPE,16,.902,1,SeaColors.HOLE)
		rod(end+F*.493,end+F*.502,.205,SeaColors.GLASS,16,1,1,SeaColors.GLASS,8)
		box(end+F*.38+.288*U,Vector3(.588,.059,.35),PIPE,.04)
		# The protective loop under each arm encloses the end prism.
		var tip := end+arm*.304
		for shift: float in [-.38,.38]:
			var edge := .49*F+shift*U
			rod(sleeve+edge,tip+edge,.027,PIPE,6)
			rod(tip+edge,tip+.12*arm,.024,PIPE,5)
			rod(sleeve, sleeve+edge,.021,IRON)
		for t: float in [.25,.75]:
			var p := sleeve.lerp(tip,t)
			rod(p,p+.49*F-.38*U,.023,IRON,5)


## Eight columns on a four-metre mattress. The outrigger frame,
## horizontal wires and banks of dipoles sit clear of the hood.
func _array(at: Vector3, width: float) -> void:
	var w := R*width*.5
	var bays := roundi(width*2)
	for side: int in [-1,1]:
		var p := at+side*w
		rod(p-U,p+U,.03,DARK,6)
		for end: int in [-1,1]:
			rod(at-.69*F+.4*R*side,p+U*.89*end-.342*F,.048,IRON,6)
	for j: int in bays+1:
		var p := at-w+.5*R*j
		for z: float in [0,-.342]:
			rod(p-U+z*F,p+U+z*F,.022,DARK,5)
		for end: int in [-1,1]:
			rod(p+end*U,p+end*U-.342*F,.021,IRON,5)
		if j==bays:
			break
		for k: int in 4:
			var middle := p+.25*R+U*(.432*(k-1.5))-.342*F
			rod(middle,middle+.22*F,.018,DARK,5)
			rod(middle+.22*F-U*.168,middle+.22*F+U*.168,.017,IRON,6)
			var diag := .25*R+.216*U*(1 if (j+k)%2==0 else -1)
			rod(middle-diag,middle+diag,.016,IRON,5)
	for j: int in 5:
		var p := at+U*(.432*(j-2))-.342*F
		rod(p-w,p+w,.028,DARK,6)
	for j: int in 41:
		var p := at+U*(.05*j-1.0)
		var wire := .025 if j in [0,40] else .005
		rod(p-w,p+w,wire,IRON,5)


func _timor(p: Vector3, width: float) -> void:
	rod(p-.8*U,p,.066,PIPE,7)
	for k: int in [-1,1]:
		rod(p+.516*k*U-R*width*.5,p+.516*k*U+R*width*.5,.029,PIPE,6)
		rod(p+R*k*width*.5-.516*U,p+R*k*width*.5+.516*U,.029,PIPE,6)
	for i: int in 8:
		var q := p+width*R*(float(i)/8-.4375)
		rod(q-.514*U,q+.514*U,.014,IRON,5)
		rod(q-.4*U,q-.09*U,.043,DARK,7)
		rod(q-.145*R+.24*U,q+.145*R+.24*U,.039,DARK,7)


func _observer(p: Vector3, r: float) -> void:
	for side: int in [-1,1]:
		box(p+side*r*.919*R+U*.393,Vector3(.059,.846,r*1.76),STEEL)
		box(p+side*r*.879*F+U*.393,Vector3(r*1.85,.846,.057),STEEL)
		var base := p+R*side*.577
		post(base,.85,.076,PIPE,9)
		for k: int in [-1,1]:
			var tube := base+.863*U+.074*R*k
			rod(tube-.247*F,tube+.314*F,.071,IRON,10,1.45,1,SeaColors.GLASS)
