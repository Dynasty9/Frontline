class_name ViewmodelRifle
extends RefCounted
## A rifle in the player's own hands, modelled part by part to the real one's
## measures (tools/weapons) and worn where hands and slings wear it: seen from
## a forearm's length off, and filling a fifth of the picture. It's only ever
## drawn there. What a soldier carries across the field is SoldierModel's.
##
## In the frame the hands hold a rifle in (CommanderHands): forward -z, the
## origin the trigger hand's knuckle on the grip. The parts that move are
## nodes of their own: the bolt behind the open port, the trigger, the
## magazine, and the M4's charging handle (the AKM's is part of its bolt).

const FOLDER := "res://assets/arms/first_person/%s/%s"
const PARTS: Array[String] = ["body", "bolt", "trigger", "handle", "magazine"]

## The M4: the middle of its holographic sight's window, the muzzle, the middle
## of the port its cases leave by, and where the trigger turns.
const M4_SIGHT := Vector3(0.0, 0.2068, -0.118)
const M4_MUZZLE := Vector3(0.0, 0.137, -0.6185)
const M4_PORT := Vector3(0.022, 0.138, -0.115)
const M4_TRIGGER := Vector3(0.0, 0.093, -0.061)
## The AKM: the line over the notch of its rear sight and the tip of its front
## post, then the same places.
const AKM_SIGHT := Vector3(0.0, 0.138, -0.175)
const AKM_MUZZLE := Vector3(0.0, 0.088, -0.655)
const AKM_PORT := Vector3(0.022, 0.096, -0.095)
const AKM_TRIGGER := Vector3(0.0, 0.034, -0.021)
## How far the bolt runs back with each round, and the trigger's pull.
const BOLT_BACK := 0.058
const TRIGGER_PULL := 0.24

const GLASS := preload("res://scripts/shaders/sight_glass.gdshader")

static var _held: Dictionary[String, Array] = {}
static var _finish: Dictionary[String, StandardMaterial3D] = {}


## Is the modelled rifle in this build? (The browser's leaves it out.)
static func has(rifle: String) -> bool:
	return ResourceLoader.exists(FOLDER % [rifle, "body.res"])


## Its files, for the menu to have read before a battle (World.view_assets):
## a player who drops in mustn't wait for them on the way down.
static func files(rifle: String) -> PackedStringArray:
	var out := PackedStringArray()
	if has(rifle):
		for part in PARTS:
			if ResourceLoader.exists(FOLDER % [rifle, part + ".res"]):
				out.append(FOLDER % [rifle, part + ".res"])
		for picture: String in ["colour.jpg", "normal.jpg", "surface.jpg"]:
			out.append(FOLDER % [rifle, picture])
	return out


## Reads them all and keeps them, as a battle's view is built.
static func hold(rifle: String) -> void:
	if has(rifle) and not _held.has(rifle):
		_held[rifle] = Array(files(rifle)).map(func(path: String) -> Resource: return load(path))
		finish(rifle)


## The rifle's parts hung on `gun`, by name (`PARTS`).
static func add(gun: Node3D, rifle: String) -> Dictionary[String, Node3D]:
	var out: Dictionary[String, Node3D] = {}
	for part in PARTS:
		if not ResourceLoader.exists(FOLDER % [rifle, part + ".res"]):
			continue
		var mi := MeshInstance3D.new()
		mi.name = part.to_pascal_case()
		mi.mesh = load(FOLDER % [rifle, part + ".res"])
		mi.material_override = finish(rifle)
		gun.add_child(mi)
		out[part] = mi
	return out


## Its metal and polymer: one set of pictures for the whole rifle.
static func finish(rifle: String) -> StandardMaterial3D:
	if _finish.has(rifle):
		return _finish[rifle]
	var m := StandardMaterial3D.new()
	m.albedo_texture = load(FOLDER % [rifle, "colour.jpg"])
	m.normal_enabled = true
	m.normal_texture = load(FOLDER % [rifle, "normal.jpg"])
	var surface: Texture2D = load(FOLDER % [rifle, "surface.jpg"])
	m.ao_enabled = true
	m.ao_texture = surface
	m.ao_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_RED
	# (it throws no shadow on itself, this near the lens: what's shut in is
	# darkened in the sun as well as in the shade)
	m.ao_light_affect = 0.65
	m.roughness = 1.0
	m.roughness_texture = surface
	m.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_GREEN
	m.metallic = 1.0
	m.metallic_texture = surface
	m.metallic_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_BLUE
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	_finish[rifle] = m
	return m


## The pane in the holographic sight: all but clear, coated so that it throws
## back a little of the sky, more of it seen aslant.
static func glass(gun: Node3D, at: Vector3, size: Vector2) -> void:
	var mi := MeshInstance3D.new()
	mi.name = "SightGlass"
	var pane := QuadMesh.new()
	pane.size = size
	mi.mesh = pane
	var m := ShaderMaterial.new()
	m.shader = GLASS
	mi.material_override = m
	mi.position = at
	mi.rotation.x = -0.12  # (leant, as they're made, so it doesn't show him his own face)
	gun.add_child(mi)


## How far back the bolt is `t` seconds after a round (0 home, 1 all the way),
## in a rifle that fires one every `interval`: thrown back, and home again
## before the next.
static func bolt_at(t: float, interval: float) -> float:
	var back := interval * 0.3
	if t < back:
		return sin(t / back * PI * 0.5)
	return 1.0 - smoothstep(back, interval * 0.85, t)
