class_name PaintedBeasts
## The animals that aren't birds, each a modelled one with its coat painted on
## (assets/animals), not a body put together in code: deer, coyotes, bears,
## hares, rats, fish and dolphins, and the village's dogs and cats (Pet). Each
## has a lighter body for every level of detail, all on the one picture. The
## shaders move their legs, necks and tails (BEAST) or bend them (SWIMMER) by
## what bake_animals.py wrote on each corner; where the joints are comes with
## the body, out of tools/generated/animals.json.

const FOLDER := "res://assets/animals/"
## What each kind Wildlife numbers is drawn as.
const KINDS := {Wildlife.DEER: "deer", Wildlife.COYOTE: "coyote", Wildlife.BEAR: "bear", Wildlife.HARE: "hare", Wildlife.RAT: "rat",
	Wildlife.FISH: "fish", Wildlife.DOLPHIN: "dolphin"}
## What the BEAST shader's custom data says past the species: a buck's antlers,
## a bear up on its hind legs.
const EXTRA := {"deer": 1, "bear": 2}
## How coarse each one's coat is (per metre).
const GRAIN := {"deer": 55.0, "coyote": 45.0, "bear": 26.0, "dog": 60.0, "cat": 70.0}

static var _shaders: Array[Shader] = []


## The mesh and the material of the kind of animal Wildlife numbers `kind`, at
## a level of detail (0 the finest); empty if it isn't one of these.
static func of(kind: int, lv: int) -> Array:
	return named(KINDS[kind], lv) if KINDS.has(kind) else []


static func named(animal: String, lv: int) -> Array:
	var baked := load(FOLDER + animal + ".res") as Resource
	var levels: Array = baked.get_meta(&"levels")
	return [_mesh(levels[lv]), _material(animal, baked.get_meta(&"joints"), lv)]


static func _mesh(level: Dictionary) -> ArrayMesh:
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = level["v"]
	arrays[Mesh.ARRAY_NORMAL] = level["n"]
	arrays[Mesh.ARRAY_TEX_UV] = level["uv"]
	arrays[Mesh.ARRAY_TEX_UV2] = level["joints"]
	arrays[Mesh.ARRAY_INDEX] = level["i"]
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh


static func _material(animal: String, joints: Dictionary, lv: int) -> ShaderMaterial:
	if _shaders.is_empty():
		for code: String in [Wildlife.BEAST_SHADER, Wildlife.SWIMMER_SHADER]:
			var shader := Shader.new()
			shader.code = code
			_shaders.append(shader)
	var mat := ShaderMaterial.new()
	mat.shader = _shaders[0 if joints.has("hips") else 1]
	mat.set_shader_parameter("skin", load(FOLDER + animal + ".jpg"))
	mat.set_shader_parameter("detail", Wildlife.LEVELS - 1 - lv)
	for joint: String in joints:
		mat.set_shader_parameter(joint, joints[joint])
	if joints.has("hips"):
		mat.set_shader_parameter("extra_is", EXTRA.get(animal, 0))
		mat.set_shader_parameter("grain", GRAIN[animal])
	return mat
