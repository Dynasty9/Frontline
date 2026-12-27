class_name PaintedBirds
## The birds seen close to, on the ground, on the water or on a perch: ducks,
## small birds and the bald eagle at its nest. Each is a modelled bird with its
## plumage painted on (assets/birds), not a body put together in code. The two
## nearer levels of detail draw it; further off WildlifeModels' plain ones do.
## The bodies have their wings shut: in the air the shader levels the body,
## draws up the legs and beats a pair of wings of the usual kind, which on the
## ground shrink away inside it. Baked by tools/generated/bake_parts.gd.

const FOLDER := "res://assets/birds/"
## The wings each kind flies on [span, chord, height of the shoulder, half the
## body's width there], and how far its body tips forward to lie level in the air.
const SMALL_WINGS := [0.24, 0.06, 0.056, 0.02]
const SMALL_LEVEL := 0.42
const DUCK_WINGS := [0.86, 0.16, 0.055, 0.07]
## The part a painted corner is marked with (the shader's palette has 0..5).
const PAINTED := 7.0
## How much a wing that shrinks away when shut is marked as moving.
const TUCKED := 0.75
## Which picture of its kind's skins each species wears (the rest: none).
const SMALL_SKINS := {Wildlife.SPARROW: 0, Wildlife.STARLING: 1, Wildlife.PIGEON: 2, Wildlife.SANDERLING: 3}
const DUCK_SKINS := {Wildlife.DRAKE: 0, Wildlife.HEN: 1}
const EAGLE_SKINS := {Wildlife.BALD_EAGLE: 0}


## The mesh and the material of the kind of bird Wildlife numbers `kind`, at a
## level of detail; empty if it isn't one of these, or is too far off to tell.
static func of(kind: int, lv: int, shader: Shader) -> Array:
	if lv > 1:
		return []
	match kind:
		Wildlife.SONG:
			return [_mesh("songbird", lv, SMALL_WINGS), _material(shader, "songbirds", SMALL_SKINS, SMALL_WINGS[2], SMALL_LEVEL)]
		Wildlife.DUCK:
			return [_mesh("duck", lv, DUCK_WINGS), _material(shader, "ducks", DUCK_SKINS, DUCK_WINGS[2], 0.0)]
		Wildlife.PERCH_M:
			return [_mesh("eagle_perched", lv, []), _material(shader, "eagle_perched", EAGLE_SKINS, 0.0, 0.0)]
	return []


## UV: where on the picture; UV2 x: how far the corner draws up in the air
## (its legs), y: PAINTED / 8.
static func _mesh(bird: String, lv: int, wings: Array) -> ArrayMesh:
	var skin: Dictionary = (load(FOLDER + bird + ".res") as Resource).get_meta(&"skin")
	var v: PackedVector3Array = skin["v"]
	var n: PackedVector3Array = skin["n"]
	var uv: PackedVector2Array = skin["uv"]
	var up: PackedFloat32Array = skin["up"]
	var levels: Array = skin["levels"]
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in levels[mini(lv, levels.size() - 1)] as PackedInt32Array:
		st.set_uv(uv[i])
		st.set_uv2(Vector2(up[i], PAINTED / 8.0))
		st.set_normal(n[i])
		st.add_vertex(v[i])
	if not wings.is_empty():
		WildlifeModels.plain_wings(st, wings[0], wings[1], wings[2], wings[3], TUCKED)
	st.index()
	return st.commit()


static func _material(shader: Shader, skins: String, wears: Dictionary, shoulder: float, level: float) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = shader
	mat.set_shader_parameter("skins", load(FOLDER + skins + ".jpg"))
	var which := PackedInt32Array()
	which.resize(int(Wildlife.BIRD_ROWS))
	which.fill(-1)
	for species: int in wears:
		which[species] = wears[species]
	mat.set_shader_parameter("skin_of", which)
	mat.set_shader_parameter("shoulder", shoulder)
	mat.set_shader_parameter("level_out", level)
	return mat
