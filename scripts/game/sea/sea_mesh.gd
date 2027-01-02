class_name SeaMesh
extends RefCounted
## Batch the fittings bolted to one part into one surface. Moving parts
## stay at the measured pivots, and small fittings get a shorter draw range.

const HORIZON := 34000.0
var vertices := PackedVector3Array()
var normals := PackedVector3Array()
var colors := PackedColorArray()
var uv := PackedVector2Array()
var indices := PackedInt32Array()
var pick: TriangleMesh


func face(points: PackedVector3Array, col: Color, out: Vector3, paint := 0, detail := -1.0) -> void:
	var normal := (points[1] - points[0]).cross(points[2] - points[0]).normalized()
	if normal.is_zero_approx():
		return
	var flip := normal.dot(out) < 0.0
	var base := vertices.size()
	var tex := Vector2(paint,detail if detail >= 0.0 else (2.0 if paint == 4 else 0.0))
	for p: Vector3 in points:
		vertices.append(p)
		normals.append(-normal if flip else normal)
		colors.append(col)
		uv.append(tex)
	for i: int in range(1, points.size() - 1):
		indices.append(base)
		indices.append(base + (i if flip else i + 1))
		indices.append(base + (i + 1 if flip else i))


func loft(bottom: PackedVector3Array, top: PackedVector3Array, center: Vector3, col: Color, cap: Color) -> void:
	for i: int in bottom.size():
		var j := i + 1 if i + 1 < bottom.size() else 0
		face([bottom[i], bottom[j], top[j], top[i]], col, (bottom[i] + top[j]) * 0.5 - center)
	face(top, cap, top[0] - center)
	face(bottom, col.darkened(0.18), bottom[0] - center)


## Chamfered rectangular platforms, stepped bridge levels and gun directors.
## Width and depth are full dimensions. The pivot is at the bottom centre.
func block(p: Vector3, size: Vector3, col: Color, corner := 0.0, taper := 1.0, cap := Color.TRANSPARENT) -> void:
	var w := size.x * 0.5
	var d := size.z * 0.5
	var e := minf(minf(d, w) * 0.95, corner)
	var rim: Array = [Vector2(-w,-d), Vector2(w,-d), Vector2(w,d), Vector2(-w,d)]
	if e > 0:
		rim = [Vector2(e-w,-d), Vector2(w-e,-d), Vector2(w,e-d), Vector2(w,d-e),
			Vector2(w-e,d), Vector2(e-w,d), Vector2(-w,d-e), Vector2(-w,e-d)]
	var bottom := PackedVector3Array()
	var top := PackedVector3Array()
	for v: Vector2 in rim:
		bottom.append(p + Vector3(v.x, 0, v.y))
		top.append(p + Vector3(taper * v.x, size.y, taper * v.y))
	loft(bottom, top, p + Vector3.UP * size.y * 0.5, col, cap if cap.a > 0 else col)


## The edge of a barrel is smooth even at low segment counts. Share the
## two rings, but keep separate flat normals on the crown and the muzzle.
func rod(a: Vector3, b: Vector3, radius: float, col: Color, sides := 6, shrink := 1.0, oval := 1.0, cap := Color.TRANSPARENT, paint := 0) -> void:
	var length_m := a.distance_to(b)
	if length_m < 0.0001 or radius <= 0.0:
		return
	var dir := (b-a)/length_m
	var x := dir.cross(Vector3.BACK if absf(dir.z) < 0.85 else Vector3.UP).normalized()
	var z := dir.cross(x)
	var base := vertices.size()
	var bottom := PackedVector3Array()
	var top := PackedVector3Array()
	var close := radius >= 0.083 or cap.a > 0.0
	for i: int in sides:
		var t := TAU * i / sides
		var u := x*cos(t)
		var w := z*sin(t)
		var d := radius*(u+w*oval)
		var normal := (u+w/oval+dir*((1.0-shrink)*radius/length_m)).normalized()
		vertices.append(a+d)
		vertices.append(b+d*shrink)
		normals.append(normal)
		normals.append(normal)
		colors.append(col)
		colors.append(col)
		uv.append(Vector2(7,radius) if radius<0.028 else Vector2(paint,0))
		uv.append(Vector2(7,radius) if radius<0.028 else Vector2(paint,1))
		if close:
			bottom.append(a+d)
			top.append(b+d*shrink)
		var j := base+2*i
		var k := j+2 if i+1 < sides else base
		indices.append_array([j,j+1,k,k,j+1,k+1])
	if close:
		face(top,cap if cap.a > 0 else col,dir)
		face(bottom,col.darkened(0.15),-dir)


func post(p: Vector3, h: float, radius: float, col: Color, sides := 8, shrink := 1.0) -> void:
	rod(p, p + Vector3.UP * h, radius, col, sides, shrink)


## Repeated equipment is drawn in its own coordinates, then stamped
## into one ship surface. Only the moving mounts need separate nodes.
func stamp(mesh: SeaMesh, placement: Transform3D) -> void:
	var offset := vertices.size()
	vertices.append_array(placement * mesh.vertices)
	var normal_frame := Transform3D(placement.basis.inverse().transposed(),Vector3.ZERO)
	normals.append_array(normal_frame * mesh.normals)
	colors.append_array(mesh.colors)
	uv.append_array(mesh.uv)
	for id: int in mesh.indices:
		indices.append(offset + id)


func box(center: Vector3, size: Vector3, col: Color, bevel := 0.0) -> void:
	block(center - Vector3.UP * size.y * 0.5, size, col, bevel)


func hoop(p: Vector3, x: Vector3, y: Vector3, radius: float, color: Color, count := 16, stripe := false) -> void:
	var prev := p + x
	for i: int in range(1,count+1):
		var a := i * TAU / count
		var end := p + x*cos(a) + y*sin(a)
		rod(prev,end,radius,SeaColors.LIGHT if stripe and (i & 3) == 0 else color,5)
		prev = end


func ladder(p: Vector3, q: Vector3, step: Vector3, color := SeaColors.PIPE) -> void:
	rod(p-step,q-step,0.026,color,5)
	rod(p+step,q+step,0.026,color,5)
	var count := maxi(2,roundi(p.distance_to(q)/0.29))
	for i: int in count:
		var at := p.lerp(q,float(i+1)/(count+1))
		rod(at-step,at+step,0.021,SeaColors.STEEL,5)


func rail(a: Vector3, b: Vector3, h := 1.0, sheet := false) -> void:
	if a.distance_squared_to(b) < 0.002:
		return
	var rise := Vector3.UP*h
	rod(a+rise,b+rise,0.028,SeaColors.PIPE,5)
	if sheet:
		face([a,b,b+rise,a+rise],SeaColors.STEEL,(b-a).cross(rise),4)
	else:
		rod(a+0.39*rise,b+0.39*rise,0.014,SeaColors.PIPE,4)
		rod(a+0.68*rise,b+0.68*rise,0.014,SeaColors.PIPE,4)
	var steps := maxi(1,ceili(a.distance_to(b)/2.18))
	for i: int in steps:
		var q := a.lerp(b,float(i)/steps)
		rod(q,q+rise,0.036,SeaColors.STEEL,5,0.74)


## A cold ray against a detailed launcher would read back both buffers
## from the GPU. Index the surface on the worker that drew the part.
func prepare_pick() -> void:
	var faces := PackedVector3Array()
	faces.resize(indices.size())
	for i: int in indices.size():
		faces[i] = vertices[indices[i]]
	pick = TriangleMesh.new()
	pick.create_from_faces(faces)


func build() -> ArrayMesh:
	var mesh := ArrayMesh.new()
	var a: Array = []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = vertices
	a[Mesh.ARRAY_NORMAL] = normals
	a[Mesh.ARRAY_COLOR] = colors
	a[Mesh.ARRAY_TEX_UV] = uv
	a[Mesh.ARRAY_INDEX] = indices
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	if pick:
		mesh.set_meta(&"pick",pick)
	return mesh


static func mount(parent: Node, mesh: Mesh, mat: Material, limit := HORIZON) -> MeshInstance3D:
	var child := MeshInstance3D.new()
	child.mesh = mesh
	child.material_override = mat
	child.visibility_range_end = limit
	parent.add_child(child)
	return child
