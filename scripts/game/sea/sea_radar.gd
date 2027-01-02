class_name SeaRadar
extends SeaMesh
## Search aerials turn about the drive shaft independently of gun directors.
## The plan gives the width, shaft-to-centre height and reflector height.
const RPM := {"sk":4.0,"sk-2":4.0,"sc-1":4.0,"sc-2":4.0,"sp":4.0,"sr":4.0,"sg":8.0,
	"sa-2":4.0,"279":3.0,"279m":3.0,"281":4.0,"281b":4.0,"286m":0.0,"291":4.0,"redut-k":2.0}
const F := Vector3.FORWARD
const U := Vector3.UP
const R := Vector3.RIGHT
const STEEL := SeaColors.STEEL
const PIPE := SeaColors.PIPE
const IRON := SeaColors.IRON


func _init(kind: String, size: Vector3) -> void:
	var at := U*size.y
	if kind.begins_with("2") and kind!="286m":
		_warning(at,size.x*.5,size.z*.5,kind.begins_with("279"))
		return
	var r := clampf(.042*size.x,.103,.232)
	post(-.041*U,.151,r*2.04,IRON,18)
	rod(.102*U,at,r,STEEL,18,.832)
	post(.175*U,.271,1.35*r,PIPE,18)
	post(at-.344*U,.284,.974*r,IRON,16)
	for k: int in 8:
		var p := U*.111+F.rotated(U,TAU*k/8)*(r*1.719)
		post(p,.05,r*.104,PIPE,6)
	match kind:
		"sg": _sg(at)
		"redut-k": _boom(at,F,size.x,size.z,7)
		"286m":
			# The Type 286M could only scan by turning the ship.
			_boom(at,F,.838,.592,3)
			for side: int in [-1,1]:
				var p := at-1.19*U
				var joint := p+side*.938*R
				rod(p,joint,.034,PIPE,7)
				rod(p-.324*U,joint,.018,IRON,6)
				_boom(joint,F.rotated(U,-side*.631),.791,.584,3)
		"sk-2","sp": _dish(at,size.x*.5,kind=="sk-2")
		_: _screen(at,size.x*.5,size.z*.5,kind)


func _boom(at: Vector3, axis: Vector3, width: float, depth: float, count: int) -> void:
	var half := axis*depth*.5
	var beam := axis.cross(U)*width*.5
	rod(at-half,at+half,.053 if count>3 else .027,PIPE,7)
	for i: int in count:
		var t := float(i)/(count-1)
		var p := at+half*(2.0*t-1.0)
		var across := beam*(1.0-.116*t)
		rod(p-across,p+across,.016,STEEL,6)
	if count>3:
		for k: int in [-1,1]:
			rod(at-1.12*U,at+k*.761*half,.029,PIPE,7)


## Paired receivers and transmitters follow the same search bearing.
## The 291 carries the short-wave version of the 281 pole aerial.
func _warning(at: Vector3, w: float, h: float, early: bool) -> void:
	post(-.06*U,.279,.167,IRON,14)
	rod(.064*U,at+h*U,.079,STEEL,11,.636)
	post(.271*U,.39,.135,PIPE,12)
	var depth := w*(.40 if early else .264)
	for i: int in [-1,1]:
		var joint := at+i*h*U
		post(joint-.098*U,.212,.11,IRON,9)
		rod(joint-depth*F,joint+depth*F,.044,PIPE,8)
		for s: int in [-1,1]:
			var p := joint+F*depth*s
			rod(p-R*w,p+R*w,.032,STEEL,7)
			rod(p,joint-.39*U,.025,IRON,7)
			if not early:
				for f: float in [.72,.956]:
					var q := joint+s*w*f*R
					rod(q-F*depth*1.172,q+F*depth*1.172,.024,PIPE,6)
	for k: int in [-1,1]:
		var feed := at+F*depth+k*R*w*(.121 if early else .806)
		rod(feed-U*h,feed+U*h,.009,IRON,5)
		rod(feed,.446*U,.012,IRON,6)


## The 17-foot square SK has six rows of six dipoles. The short
## destroyer array has a horizontal row and vertical IFF elements.
func _screen(at: Vector3, w: float, h: float, kind: String) -> void:
	var face_at := at+.391*F
	var top := h*U
	var edge := w*R
	for k: int in [-1,1]:
		rod(at-.076*U,at+k*.794*edge,.058,PIPE,7)
		for s: int in [-1,1]:
			var corner := face_at+k*edge+s*top
			rod(at+k*.751*edge,corner,.037,PIPE,6)
			rod(at,corner,.038,IRON,7)
	var stacks := 6 if kind=="sk" else 2
	for i: int in 37:
		var p := face_at+(i/18.0-1.0)*edge
		rod(p-top,p+top,.028 if i%6==0 else .008,IRON,6)
	for j: int in stacks*6+1:
		var p := face_at+(float(j)/(stacks*3)-1.0)*top
		rod(p-edge,p+edge,.034 if j%6==0 else .008,PIPE,6)
	var compact := kind in ["sc-1","sa-2"]
	var rows := stacks if kind=="sk" or compact else 1
	var columns := 3 if compact else 6
	for i: int in columns:
		var centre := face_at+edge*((2*i+1.0)/columns-1)
		for j: int in rows:
			var foot := centre+top*((2*j+1.0)/rows-1)
			var tip := foot+F*.376
			rod(foot,tip,.023,PIPE,7)
			var length_m := edge*(.816/columns)
			rod(tip-length_m,tip+length_m,.018,STEEL,6)
		for side: int in [-1,1]:
			var q := centre+.164*edge+(.59*side)*top
			rod(q,q+.249*F,.017,IRON,6)
			rod(q+.249*F-.28*U,q+.249*F+.28*U,.016,PIPE,6)


## The open reflector and its ribs follow the same paraboloid.
func _dish(at: Vector3, r: float, iff: bool) -> void:
	var root := at+.279*F
	var focus := root+.688*r*F
	var rim := root+.363*r*F
	for j: int in range(1,13):
		var f := j/12.0
		hoop(root+(rim-root)*f*f,r*R*f,r*U*f,.031 if j%4==0 else .009,IRON,36)
	for k: int in 36:
		var span := r*R.rotated(F,TAU*k/36)
		var last := root
		for j: int in range(1,7):
			var t := j/6.0
			var p := root+span*t+(rim-root)*t*t
			rod(last,p,.022 if k%3==0 else .009,PIPE,6)
			last = p
		if k%9==0:
			rod(at-.071*F,rim+span,.03,IRON,7)
			rod(rim+span,focus,.017,PIPE,6)
	rod(at,focus,.071,STEEL,9,.476)
	if iff:
		rod(focus-U*.755,focus+U*.755,.023,IRON,7)
		rod(focus-.382*R,focus+.382*R,.026,PIPE,6)
	else:
		rod(focus+.057*F,focus-.123*F,.077,PIPE,10,1.37)


## The SG is a narrow horizontal slice of a polished bowl.
func _sg(at: Vector3) -> void:
	var base := at+.113*F
	var up := U*.19
	var last := Vector3.ZERO
	for k: int in range(-9,10):
		var x := k/9.0
		var p := base+R*x*.61+F*.284*x*x
		if k > -9:
			face([last-up,last+up,p+up,p-up],STEEL,F)
			rod(last+up,p+up,.015,IRON,5)
			rod(last-up,p-up,.015,IRON,5)
		last = p
	rod(at-.37*U,base+.397*F,.037,PIPE,8)
	rod(base+.411*F,base+.317*F,.031,IRON,8,1.479)
