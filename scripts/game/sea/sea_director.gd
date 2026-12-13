class_name SeaDirector
extends SeaMesh
## A trainable station measured from the bearing. The transverse
## dimension is the optical baseline between objective centres.
const TYPES := ["seetakt","seetakt_top","seetakt_dd","type98_top","type98","pagoda_top",
	"director_top","type94","stereo","dd_optics","annular_top","telemetro","telemetro_top","collar"]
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
	if kind=="coffa":
		_coffa(size.x*.5,size.y)
		return
	if kind=="collar":
		# Regolo has a fixed shaft through the moving rangefinder.
		_telemetro(axis,radius,size.x*.5,axis.y,false,true)
		return
	if kind=="annular_top":
		_telemetro(1.14*U,radius,3.60,1.08,false)
		_telemetro(axis,radius*.986,3.60,1.32,true)
		if s.id=="littorio":
			_gufo(axis+(radius+.02)*F,false)
		elif s.id=="roma":
			_gufo(10.27*U,true)
		return
	if kind in ["telemetro","telemetro_top","duplex"]:
		var half := minf(axis.y-.061,clampf(size.x*.201,.806,1.46))
		post(-.059*U,axis.y-half+.084,radius*.658,STEEL,28)
		_telemetro(axis,radius,size.x*.5,half,size.x>=4.8)
		if s.id=="giulio_cesare":
			var mast := axis+half*U
			post(mast,2.74,.044,PIPE,8)
			post(mast+2.64*U,.436,.127,IRON,11,.814)
			hoop(mast+.39*U+.514*R,.266*R,.328*U,.026,IRON,14)
			rod(mast+.51*R,mast+.655*U+.512*R,.032,PIPE,7)
		return
	if kind=="hoiban":
		_hoiban(Vector3.ZERO,size.x*.5,size.y,size.z)
		return
	if kind=="type21":
		post(-.031*U,.093,.586,IRON,19)
		post(.059*U,size.y,.334,STEEL,18,.814)
		box(axis-.081*U,Vector3(size.x,.124,.433),PIPE)
		for k: int in [-1,1]:
			rod(axis-.587*U,axis+k*size.x*.39*R,.048,IRON,7)
		_type21(axis+.129*F,size.x,size.z)
		return
	if kind=="director_top":
		_hoiban(Vector3.ZERO,radius,size.y,1.19)
		if s.id=="nagato":
			var front := F*(radius+.32)+U*(axis.y-.23)
			_type21(front,3.05,1.637)
			for side: int in [-1,1]:
				var end := front+side*1.349*R
				rod(radius*F+.5*side*R,end,.069,STEEL,7)
				rod(axis+side*radius*R,end,.065,PIPE,7)
		return
	if kind=="type94":
		if axis.y>1.31:
			post(-.055*U,axis.y-1.198,.619*radius,STEEL,18)
		type94(self,axis,radius)
		return
	if kind in ["stereo","dd_optics"]:
		_stereo(axis,radius,size.x*.5,kind=="dd_optics")
		return
	if kind in ["type98_top","type98","pagoda_top"]:
		_japanese(axis,radius,size.x*.5,kind=="type98_top",kind=="pagoda_top" and s.year>=1943)
		if kind=="pagoda_top":
			_hoiban(axis+.8*U,1.57,1.78,1.75)
		return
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


## The two annular hoods train below the fixed upper lookout.
func _telemetro(axis: Vector3, r: float, reach: float, h: float, duplex: bool, hollow := false) -> void:
	var low := axis-h*U
	if hollow:
		var high := axis+h*U
		for j: int in 32:
			var a := r*F.rotated(U,TAU*j/32)
			var b := a.rotated(U,TAU/32)
			face([low+a,low+b,high+b,high+a],STEEL,a,3)
			face([low+a,low+b,low+.59*b,low+.59*a],DARK,-U)
			face([high+a,high+b,high+.59*b,high+.59*a],PIPE,U)
			rod(low+a,low+b,.058,DARK,7)
			rod(high+a,high+b,.037,PIPE,7)
	else:
		post(low-.072*U,.154,.894*r,DARK,28)
		post(low+.068*U,.097,.912*r,PIPE,32,1.098)
		rod(low+.147*U,axis+(h-.107)*U,r,STEEL,32,.996,1,Color.TRANSPARENT,3)
		post(axis+(h-.115)*U,.113,r*1.016,PIPE,32,.971)
	for j: int in range(-2,3):
		var ray := F.rotated(U,j*.433)
		var p := axis+.373*h*U+ray*.984*r
		rod(p-.062*ray,p+.071*ray,.129*h,PIPE,14,1.09,1,SeaColors.HOLE)
		rod(p+.073*ray,p+.078*ray,.09*h,SeaColors.GLASS,14,1,1,SeaColors.GLASS,8)
	for side: int in [-1,1]:
		var arm := R*side
		var sleeve := axis+arm*(r-h*.246)
		var end := axis+arm*reach
		var tall := .64 if duplex else .415
		rod(sleeve,end,.69*h,STEEL,8,.628,tall*2.05)
		box(end,h*Vector3(.654,2*tall,.796),STEEL,.109*h)
		var hood := end+h*.412*F
		box(hood,h*Vector3(.568,1.73*tall,.075),DARK,.068*h)
		for j: int in (2 if duplex else 1):
			var p := hood+U*h*(.242*(j*2-1) if duplex else 0.0)
			rod(p,p+.091*h*F,.219*h,PIPE,16,.928,1,SeaColors.HOLE)
			rod(p+.092*h*F,p+.099*h*F,.159*h,SeaColors.GLASS,16,1,1,SeaColors.GLASS,8)
		box(hood+h*tall*U,h*Vector3(.72,.06,.374),PIPE,.041)
		var back := -F.rotated(U,side*.685)
		var door := axis+r*back
		rod(door-.074*back,door+.017*back,h*.278,PIPE,14,1,1.926)
		var handle := door+.095*back
		rod(handle-.129*U,handle+.129*U,.026,IRON,6)


func _coffa(r: float, h: float) -> void:
	post(Vector3.ZERO,.17,r*.83,DARK,28)
	post(.156*U,h*.616,r,STEEL,32,.985)
	var top := (.13+h*.616)*U
	post(top,.134,r*1.023,PIPE,32)
	rod(top+.129*U,h*U,r*.786,STEEL,28,.967)
	post((h-.093)*U,.09,r*.851,PIPE,28,.947)
	for j: int in range(-4,5):
		var ray := F.rotated(U,j*.371)
		var p := top+h*.183*U+.756*r*ray
		rod(p,p+.145*ray,.211,IRON,12,1,.684,SeaColors.HOLE)
		rod(p+.146*ray,p+.149*ray,.161,SeaColors.GLASS,12,1,.529,SeaColors.GLASS,8)
		rod(p+.14*U,p+.244*ray+.14*U,.264,STEEL,10,1,.101)
	for side: int in [-1,1]:
		var eye := F.rotated(U,side*1.123)
		var q := top*.731+r*eye*.976
		rod(q,q+.118*eye,.122,PIPE,14,1,1,SeaColors.HOLE)
		rod(q+.121*eye,q+.128*eye,.084,SeaColors.GLASS,14,1,1,SeaColors.GLASS,8)
		var hatch := h*U+r*(.539*side*R+.198*F)
		box(hatch,Vector3(.587,.063,.739),PIPE,.058)
		box(hatch+.053*U,Vector3(.531,.042,.687),STEEL,.048)
		rod(hatch+.085*U-.081*R,hatch+.085*U+.081*R,.022,IRON,7)
	ladder(-F*(r+.099)+.245*U,top-(r+.095)*F,.168*R)


## Stacked transmitter/receiver horns and the balancing screen behind
## the rotating production set. The trial installation rode on the hood.
func _gufo(at: Vector3, rotary: bool) -> void:
	if rotary:
		post(at-2.01*U,.129,.461,PIPE,16)
		post(at-1.94*U,1.66,.276,STEEL,16,.731)
		post(at-1.46*U,.122,.359,IRON,16)
		box(at-.169*U,Vector3(.46,1.22,.48),PIPE,.084)
		var tip := at-2.09*F
		for i: int in range(-7,8):
			var z := U*(.097*i)
			rod(at+z*.282,tip+z,.027 if absi(i)==7 else .011,IRON,5)
		for j: int in 11:
			var p := at.lerp(tip,j*.1)
			var y := U*(.192+.0485*j)
			rod(p-y,p+y,.029 if j==10 else .013,PIPE,6)
	for side: int in [-1,1]:
		var centre := at+.621*U*side
		rod(at-.316*F,centre+.368*F,.097,IRON,9)
		var rim := centre+2.038*F
		var corners := [1.25*R+.597*U,-1.25*R+.597*U,-1.25*R-.597*U,1.25*R-.597*U]
		box(centre+.223*F,Vector3(.247,.849,.247),IRON,.047)
		for j: int in 4:
			var a: Vector3 = corners[j]
			var b: Vector3 = corners[(j+1)%4]
			var neck := centre+.32*F
			var u := neck+a*Vector3(.095,.678,1)
			var v := neck+b*Vector3(.095,.678,1)
			var x := rim+a
			var y := rim+b
			var m := u.lerp(x,.279)
			var n := v.lerp(y,.279)
			face([u,v,n,m],PIPE,a+b)
			rod(u,x,.024,PIPE,5)
			rod(x,y,.025,IRON,6)
			for k: int in 16:
				rod(m.lerp(x,k/16.0),n.lerp(y,k/16.0),.017 if k%5==0 else .006,PIPE,5)
			for k: int in range(1,15):
				rod(m.lerp(n,k/15.0),x.lerp(y,k/15.0),.006,IRON,5)


## Sighting ports round the drum, covered objectives at the ends
## of the baseline and an access walk below each arm.
func _japanese(axis: Vector3, r: float, reach: float, triple: bool, radar: bool) -> void:
	var k := 1.0 if triple else .76
	var foot := axis-.94*k*U
	post(-.044*U,.169,r*.786,PIPE,28)
	rod(.116*U,foot,r*.711,STEEL,32)
	post(foot-.132*U,.146,r*.791,DARK,32)
	post(foot,.191*k,r*.89,PIPE,32,1.12)
	rod(foot+.176*k*U,axis+.858*k*U,r,STEEL,32,.963,1,Color.TRANSPARENT,3)
	post(axis+.851*k*U,.184*k,.977*r,STEEL,32,.87)
	for j: int in range(-3,4):
		var ray := F.rotated(U,j*.335)
		var q := axis+ray*.982*r
		rod(q-.11*ray,q+.09*ray,.316*k,PIPE,12,.91,1.07,SeaColors.HOLE)
		rod(q+.091*ray,q+.097*ray,.21*k,SeaColors.GLASS,12,1,1.18,SeaColors.GLASS,8)
		var hood := q+.296*k*U
		rod(hood-ray*.069,hood+ray*.165,.289*k,STEEL,8,1,.096)
	for side: int in [-1,1]:
		var arm := side*R
		var a := axis+.91*r*arm
		var b := axis+arm*reach
		rod(a,b,.524*k,STEEL,20,.96)
		for t: float in [.12,.51,.78]:
			var p := a.lerp(b,t)
			rod(p,p+.068*arm,.549*k,PIPE,20)
		box(b,Vector3(1.12,1.1,1.2)*k,STEEL,.114*k)
		box(b+.612*k*F,Vector3(.967,.846,.064)*k,IRON,.041)
		for j: int in (3 if triple else 1):
			var q := b+.644*k*F
			if triple:
				q += U.rotated(F,TAU*j/3)*.23
			var lens := .172 if triple else .228
			rod(q,q+.086*F,lens,PIPE,14,1.04,1,SeaColors.HOLE)
			rod(q+.09*F,q+.092*F,lens*.801,SeaColors.GLASS,14,1,1,SeaColors.GLASS,8)
		box(b+k*(.782*F+.486*U),Vector3(1.133,.059,.41)*k,PIPE,.039)
		var walk := k*(.633*F-.844*U)
		var end := b-.631*k*arm
		box((a+end)*.5+walk,Vector3(a.distance_to(end),.068,.479*k),PIPE)
		rail(a+walk+.218*k*F,end+walk+.218*k*F,1.035*k)
		for j: int in 4:
			var joint := a.lerp(end,j/3.0)
			rod(joint-.29*k*U,joint+walk+.177*k*F,.034,IRON,6)
		if triple or radar:
			var outer := reach+.19*k
			var inner := r*.918
			_type21(axis+arm*(inner+outer)*.5+U*.55*k,outer-inner,1.82 if triple else 1.57)
	ladder(foot-F*(r+.121),axis+.92*k*U-F*(r+.132),.188*R)


## The Hoiban tower on the Yamato class was a fixed armoured shell.
## Its centre trunk passed through the moving rangefinder below it.
func _hoiban(base: Vector3, r: float, h: float, spike: float) -> void:
	post(base,.132,r*1.115,PIPE,24)
	post(base+.12*U,h-.23,r,STEEL,24,.92)
	var roof := base+h*U
	post(roof-.125*U,.125,r*.941,PIPE,24,.975)
	for j: int in range(-1,2):
		var ray := F.rotated(U,j*.58)
		var p := base+U*(h*.54)+ray*r*.939
		for side: int in [-1,1]:
			var q := p+ray.cross(U)*side*.088
			rod(q-.067*ray,q+.205*ray,.085,IRON,12,.93,1,SeaColors.GLASS)
		var lid := p+.135*U
		rod(lid-.085*ray,lid+.29*ray,.294,STEEL,12,1,.093)
	# The offset periscope has a canvas cover strapped over its head.
	var sight := roof+.315*r*F
	post(sight,.144,.306*r,PIPE,16)
	post(sight+.131*U,.416,.246*r,STEEL,18,.87)
	var canvas := Color("bfb79d")
	post(sight+.466*U,.371,.251*r,canvas,16,.865)
	post(sight+.837*U,.117,.217*r,canvas,16,.35)
	post(sight+.521*U,.031,.252*r,IRON,16)
	var mast := roof-.461*r*F
	post(mast,spike,.041,PIPE,7,.65)
	for side: int in [-1,1]:
		rod(mast+.473*side*R,mast+U*spike*.79,.024,IRON,6)
		var lamp := roof+.684*r*R*side
		post(lamp,.551,.071,PIPE,9)
		rod(lamp+.55*U-.114*F,lamp+.55*U+.146*F,.148,STEEL,12,1,1,SeaColors.GLASS)
	ladder(base-F*r*1.16,roof-F*r*1.008,.196*R)
	var prev := roof+r*.824*F
	for j: int in 12:
		var next := roof+r*.824*F.rotated(U,(j+1)*TAU/12)
		if j not in [5,6]:
			rail(prev,next,.511)
		prev = next


func _type21(at: Vector3, w: float, h: float) -> void:
	var count := roundi(w/.89)
	for j: int in count+1:
		var p := at+w*(float(j)/count-.5)*R
		rod(p-.067*U,p+h*U,.029,PIPE,6)
		rod(p-.35*F-.271*U,p+h*.912*U,.027,STEEL,6)
	for j: int in 17:
		var p := at+h*j/16*U
		rod(p-.5*w*R,p+.5*w*R,.028 if j%8==0 else .007,PIPE,5)
	for j: int in count:
		var p := at+w*((j+.5)/count-.5)*R
		rod(p,p+h*U,.013,IRON,5)
		for y: float in [.25,.75]:
			var q := p+y*h*U+.321*F
			rod(q-.321*F,q,.023,STEEL,5)
			rod(q-R*.329,q+R*.329,.019,PIPE,5)


## 4.5 m high-angle director, also used for surface fire on Akizuki.
## A vertical pivot plate on each side supports the elevating optics.
static func type94(g: SeaMesh, axis: Vector3, r: float) -> void:
	var sill := axis-.918*U
	g.post(sill-.393*U,.444,.63*r,PIPE,18)
	g.post(sill-.076*U,.172,.748*r,DARK,18)
	g.post(sill,.092,r*1.041,PIPE,24)
	g.rod(sill+.073*U,axis+.768*U,r,STEEL,24,1,1,Color.TRANSPARENT,3)
	var roof := axis+.757*U
	g.post(roof,.073,r*1.032,PIPE,22)
	g.rod(roof-.41*R-.351*F,roof+.41*R-.351*F,.49,STEEL,16)
	for side: int in [-1,1]:
		var arm := R*side
		var a := axis+.974*r*arm
		var b := axis+2.25*arm
		g.rod(a-.081*arm,a+.057*arm,.357,PIPE,18,1,1.85)
		g.rod(a,a+.136*arm,.302,STEEL,18,1,2)
		g.rod(a+.102*arm,b,.196,STEEL,16,.906)
		for t: float in [.211,.73]:
			var p := a.lerp(b,t)
			g.rod(p,p+.046*arm,.213,IRON,12)
		var ray := (F+.264*U).normalized()
		g.rod(b-ray*.214,b+ray*.242,.239,PIPE,14,.871,1,SeaColors.HOLE)
		g.rod(b+ray*.24,b+ray*.254,.156,SeaColors.GLASS,14,1,1,SeaColors.GLASS,8)
		g.box(b+ray*.211+.219*U,Vector3(.473,.037,.467),STEEL,.03)
		var sight := roof+.485*r*F+.326*arm
		g.block(sight,Vector3(.415,.294,.55),STEEL,.036,.84)
		g.box(sight+U*.22+.224*F,Vector3(.285,.092,.097),DARK,.023)
		g.box(sight+.316*U+.041*F,Vector3(.397,.064,.653),PIPE,.023)
	var back := -.874*F+.486*R
	var rail_axis := U.cross(back)
	var low := sill+back*(r+.087)
	g.ladder(low,low+1.862*U,rail_axis*.171)
	for j: int in 4:
		var p := low+U*(.33+j*.463)+back*.129
		g.hoop(p,rail_axis*.283,back*.263,.019,IRON,12)
	g.rod(low+.39*back+.29*U,low+.39*back+1.79*U,.017,PIPE,5)


func _stereo(axis: Vector3, r: float, reach: float, compact: bool) -> void:
	post(-.059*U,.16,.859*r,PIPE,20)
	post(.1*U,.186,.651*r,DARK,20)
	if compact:
		block(.239*U,Vector3(1.796*r,axis.y-.337,1.932*r),STEEL,.275,.912)
		var visor := axis-.249*U+r*.858*F
		box(visor,Vector3(1.182*r,.174,.092),IRON,.018)
		for k: int in range(-1,2):
			var glass := visor+k*.347*r*R
			rod(glass,glass+.152*F,.081,PIPE,11,1,1,SeaColors.GLASS)
		box(visor+.121*U+.062*F,Vector3(1.296*r,.068,.342),PIPE,.041)
		block(axis-.117*U,Vector3(.67,.41,.738),STEEL,.105,.963)
		axis -= F*.216
	else:
		post(.205*U,axis.y+.15,r,STEEL,22,.966)
		post(axis+.327*U,.162,.969*r,STEEL,22,.77)
		post(axis+.49*U,.06,.373*r,PIPE,13)
		for side: int in [-1,1]:
			var look := F.rotated(U,.381*side)
			var eye := axis+look*r*.956
			rod(eye,eye+look*.095,.159,PIPE,12,.83,1,SeaColors.HOLE)
			rod(eye+look*.091,eye+look*.105,.109,SeaColors.GLASS,12)
	var scale_m := .138 if compact else .205
	for side: int in [-1,1]:
		var arm := side*R
		var a := axis+arm*(.28 if compact else r*.937)
		var b := axis+arm*reach
		rod(a,a+.169*arm,1.413*scale_m,PIPE,14)
		rod(a+.164*arm,b,.963*scale_m,STEEL,14)
		box(b,Vector3(2.18,2.09,2.39)*scale_m,STEEL,.046)
		rod(b+F*scale_m,b+F*scale_m*1.39,scale_m,PIPE,12,.923,1,SeaColors.HOLE)
		rod(b+F*scale_m*1.39,b+F*scale_m*1.41,scale_m*.691,SeaColors.GLASS,12,1,1,SeaColors.GLASS,8)
		for t: float in [.229,.758]:
			var q := a.lerp(b,t)
			rod(q,q+.054*arm,scale_m*1.07,IRON,12)
		rod(a-.331*U,b-.34*arm-.16*U,.029,PIPE,7)
	if not compact:
		ladder(.18*U-(r+.091)*F,axis+.346*U-(r+.082)*F,.173*R)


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
