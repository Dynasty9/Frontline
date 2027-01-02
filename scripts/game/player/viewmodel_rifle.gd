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

const ALL: Array[String] = ["m4", "akm", "shotgun", "pistol", "m110", "svd"]
const THROWN: Array[String] = ["m67", "f1"]  # each side's grenade (GrenadeHands)
const FOLDER := "res://assets/arms/first_person/%s/%s"
const PARTS: Array[String] = ["body", "bolt", "trigger", "handle", "magazine", "pump", "slide", "lifter", "shell", "slug", "lever", "pin"]
## And everything that can be hung on them.
const FITTED: Array[String] = ["holo", "irons_down", "irons_up", "dot", "acog", "kobra", "scope", "suppressor", "brake", "upright", "angled", "mag_short", "mag_long", "torch", "laser", "scope6", "stock", "stock_heavy", "stock_light"]
## Where else a fitting for each may be, after its own folder: what goes on the M4's
## rails goes on the M110's, and the AKM's sights on the SVD.
const ALSO := {"m4": ["m4_kit", "m4_stocks"], "akm": ["akm_kit", "akm_stocks"], "m110": ["m4", "m4_kit"], "svd": ["akm_kit"]}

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
## The M110 and the SVD lie as the M4 and the AKM do, but for these.
const M110_MUZZLE := Vector3(0.0, 0.137, -0.756)
const M110_PORT := Vector3(0.024, 0.138, -0.124)
const SVD_MUZZLE := Vector3(0.0, 0.088, -0.890)
const SVD_PORT := Vector3(0.022, 0.096, -0.105)
## The shotgun: the ring behind and the post's tip, then the same places. The
## line its magazine tube lies on, and how far the pump comes back.
const SHOTGUN_SIGHT := Vector3(0.0, 0.128, -0.021)
const SHOTGUN_MUZZLE := Vector3(0.0, 0.084, -0.635)
const SHOTGUN_PORT := Vector3(0.018, 0.085, -0.113)
const SHOTGUN_TRIGGER := Vector3(0.0, 0.040, -0.023)
const SHOTGUN_TUBE := 0.0555
const PUMP_BACK := 0.088
const SHOTGUN_SIGHTS := {
	"ring": {"eye": SHOTGUN_SIGHT.y, "at": SHOTGUN_SIGHT.z, "aim_z": -0.115},
}
## The pistol: the line over its notch and post, then the same places.
const PISTOL_SIGHT := Vector3(0.0, 0.079, -0.132)
const PISTOL_MUZZLE := Vector3(0.0, 0.060, -0.156)
const PISTOL_PORT := Vector3(0.008, 0.072, -0.030)
const PISTOL_TRIGGER := Vector3(0.0, 0.036, -0.027)
## How far the bolt runs back with each round, and the trigger's pull.
const BOLT_BACK := 0.058
const TRIGGER_PULL := 0.24


## What can be hung on them in the barracks (Loadout) that changes how they're
## held or looked through, by rifle and by the fitting's id.
## A sight: "eye" the line of his eye through it (above the grip) and "at" how
## far along the rifle its glass is; "mark" what's lit in the glass (HUD);
## "glass" the clear part of it, half its width and height ("round": a tube);
## "aim_z" how far ahead of his eye the grip is held. A scope: "zoom" the share
## of the usual view that fills the picture in it, "lens" how wide its eyepiece's
## glass is (the radius, m) and "clear" on the screen (of its height, ScopeView).
const M4_SIGHTS := {
	"holo": {"eye": M4_SIGHT.y, "at": M4_SIGHT.z, "mark": "ring", "glass": Vector2(0.0156, 0.0126), "aim_z": -0.13},
	"dot": {"eye": M4_SIGHT.y, "at": -0.143, "mark": "dot", "glass": Vector2(0.0128, 0.0128), "round": true, "aim_z": -0.13},
	"acog": {"eye": M4_SIGHT.y, "at": -0.05, "optic": true, "mark": "acog", "lens": 0.0149, "clear": 0.365, "aim_z": -0.115},
	"scope6": {"eye": M4_SIGHT.y, "at": 0.006, "optic": true, "mark": "mils", "zoom": 0.18, "lens": 0.0182, "clear": 0.4, "aim_z": -0.125},
	"irons": {"eye": M4_SIGHT.y, "at": -0.02, "aim_z": -0.092},
}
const AKM_SIGHTS := {
	"irons": {"eye": AKM_SIGHT.y, "at": AKM_SIGHT.z, "aim_z": -0.135},
	"kobra": {"eye": 0.154, "at": -0.067, "mark": "chevron", "glass": Vector2(0.0164, 0.0135), "aim_z": -0.15},
	"scope": {"eye": 0.164, "at": 0.042, "optic": true, "mark": "pso", "lens": 0.0147, "clear": 0.335, "aim_z": -0.19},
}
## Where the muzzle ends with something on it.
const M4_MUZZLES := {"suppressor": -0.7285, "brake": -0.6390}
const AKM_MUZZLES := {"suppressor": -0.7855, "brake": -0.6890}
const M110_MUZZLES := {"suppressor": -0.8905}
const SVD_MUZZLES := {"suppressor": -1.0055}
## Where the torch's lens is, and where the laser leaves its box.
const M4_LAMP := Vector3(0.0445, 0.1435, -0.497)
const AKM_LAMP := Vector3(0.032, 0.088, -0.532)

const GLASS := preload("res://scripts/shaders/sight_glass.gdshader")

static var _held: Dictionary[String, Array] = {}
static var _finish: Dictionary[String, StandardMaterial3D] = {}


## Is the modelled rifle in this build? (The browser's leaves it out.)
static func has(rifle: String) -> bool:
	return ResourceLoader.exists(FOLDER % [rifle, "body.res"])


## The rifle's name here (`FOLDER`), from a unit's weapon key.
static func of(weapon: String) -> String:
	return String({"ak": "akm", "shotgun": "shotgun", "pistol": "pistol", "m110": "m110", "svd": "svd"}.get(weapon, "m4"))


## The rifle whose shape `rifle` has where his hands go: one hold does for both.
static func like(rifle: String) -> String:
	return String({"m110": "m4", "svd": "akm"}.get(rifle, rifle))


## The sights that go on it, by their ids.
static func sights(weapon: String) -> Dictionary:
	return {"ak": AKM_SIGHTS, "svd": AKM_SIGHTS, "shotgun": SHOTGUN_SIGHTS}.get(weapon, M4_SIGHTS)


## Where its muzzle is with nothing on it.
static func muzzle_of(weapon: String) -> Vector3:
	return {"ak": AKM_MUZZLE, "svd": SVD_MUZZLE, "m110": M110_MUZZLE, "shotgun": SHOTGUN_MUZZLE}.get(weapon, M4_MUZZLE)


## Is there a kit of fittings for it in this build?
static func has_kit(rifle: String) -> bool:
	return ResourceLoader.exists(FOLDER % [rifle + "_kit", "suppressor.res"])


## Which folder a fitting's mesh is in: some came with the rifle. "" for one
## there's nothing to see of.
static func _folder_of(rifle: String, part: String) -> String:
	for folder: String in [rifle] + ALSO.get(rifle, []):
		if ResourceLoader.exists(FOLDER % [folder, part + ".res"]):
			return folder
	return ""


## One fitting hung on `gun`, by its id (Loadout.FITTINGS); null for one that
## is only the rifle as it is.
static func fit(gun: Node3D, rifle: String, part: String) -> MeshInstance3D:
	var folder := _folder_of(rifle, part)
	if folder == "":
		return null
	var mi := MeshInstance3D.new()
	mi.name = part.to_pascal_case()
	mi.mesh = load(FOLDER % [folder, part + ".res"])
	mi.material_override = finish(folder)
	gun.add_child(mi)
	_load_rounds(mi, folder, part)
	return mi


## The rounds showing at the lips of the magazine `mi`, hung on it by themselves
## ("Rounds"), as an empty one has none.
static func _load_rounds(mi: MeshInstance3D, folder: String, part: String) -> void:
	var path := FOLDER % [folder, part + "_rounds.res"]
	if not part.begins_with("mag") or not ResourceLoader.exists(path):
		return
	var rounds := MeshInstance3D.new()
	rounds.name = "Rounds"
	rounds.mesh = load(path)
	rounds.material_override = finish(folder)
	mi.add_child(rounds)


## The meshes of everything `kit` (Loadout) hangs on `weapon`, by slot, in the
## order they go on. The magazine is `add`'s.
static func fittings(weapon: String, kit: PackedInt32Array) -> Array:
	var out := []
	var held := Loadout.carried(weapon, kit)
	if held == "shotgun":
		return out  # (everything on it is its own)
	for slot: String in ["sight", "muzzle", "grip", "rail", "stock"]:
		var id := Loadout.pick_id(weapon, kit, slot)
		if held == "rifle" and slot == "sight":
			out.append([slot, "irons_up" if id == "irons" else "irons_down"])
			if id == "irons":
				continue
		if id != "none" and id != "irons":
			out.append([slot, id])
	return out


## Its files, for the menu to have read before a battle (World.view_assets):
## a player who drops in mustn't wait for them on the way down.
static func files(rifle: String) -> PackedStringArray:
	var out := PackedStringArray()
	for folder: String in [rifle] + ALSO.get(rifle, []):
		if not ResourceLoader.exists(FOLDER % [folder, "colour.jpg"]):
			continue
		for part in PARTS + FITTED:
			if ResourceLoader.exists(FOLDER % [folder, part + ".res"]):
				out.append(FOLDER % [folder, part + ".res"])
			if ResourceLoader.exists(FOLDER % [folder, part + "_rounds.res"]):
				out.append(FOLDER % [folder, part + "_rounds.res"])
		for picture: String in ["colour.jpg", "normal.jpg", "surface.jpg"]:
			out.append(FOLDER % [folder, picture])
	return out


## The weapons a player on `side` may have in his hands: only theirs are read
## for a battle and kept on the graphics card (an onlooker has none).
static func of_side(side: int) -> Array[String]:
	if side < 0:
		return []
	var out: Array[String] = ["pistol"]
	for it: Dictionary in Loadout.WEAPONS[Loadout.rifle_of(side)]:
		out.append(of(it["as"]))
	return out


## Reads them all and keeps them, as a battle's view is built.
static func hold(rifle: String) -> void:
	if has(rifle) and not _held.has(rifle):
		_held[rifle] = Array(files(rifle)).map(func(path: String) -> Resource: return load(path))
		finish(rifle)
		for folder: String in ALSO.get(rifle, []):
			if ResourceLoader.exists(FOLDER % [folder, "colour.jpg"]):
				finish(folder)


## The rifle's parts hung on `gun`, by name (`PARTS`), the magazine `magazine`
## of its kit in it.
static func add(gun: Node3D, rifle: String, magazine := "magazine") -> Dictionary[String, Node3D]:
	var out: Dictionary[String, Node3D] = {}
	for part in PARTS:
		if part == "magazine" and magazine != part:
			var other := fit(gun, rifle, magazine)
			if other != null:
				out[part] = other
				continue
		if not ResourceLoader.exists(FOLDER % [rifle, part + ".res"]):
			continue
		var mi := MeshInstance3D.new()
		mi.name = part.to_pascal_case()
		mi.mesh = load(FOLDER % [rifle, part + ".res"])
		mi.material_override = finish(rifle)
		gun.add_child(mi)
		_load_rounds(mi, rifle, part)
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
static func glass(gun: Node3D, at: Vector3, size: Vector2, tube := false) -> void:
	var mi := MeshInstance3D.new()
	mi.name = "SightGlass"
	if tube:
		var disc := CylinderMesh.new()
		disc.top_radius = size.x * 0.5
		disc.bottom_radius = disc.top_radius
		disc.height = 0.0004
		disc.radial_segments = 40
		disc.rings = 0
		mi.mesh = disc
	else:
		var pane := QuadMesh.new()
		pane.size = size
		mi.mesh = pane
	var m := ShaderMaterial.new()
	m.shader = GLASS
	m.set_shader_parameter("tube", tube)
	m.set_shader_parameter("wide", size.x * 0.5)
	mi.material_override = m
	mi.position = at
	mi.rotation.x = -0.12 + (PI * 0.5 if tube else 0.0)  # (leant, as they're made, so it doesn't show him his own face)
	gun.add_child(mi)


## How far back a pump is `t` seconds after a round (0 forward, 1 all the way):
## hauled back once the kick has gone through him, held an instant against its
## stop and slammed home.
static func pump_at(t: float) -> float:
	if t < PUMP_FROM:
		return 0.0
	if t < PUMP_OPEN:
		# (it starts stiff and then flies)
		return pow((t - PUMP_FROM) / (PUMP_OPEN - PUMP_FROM), 1.7)
	return 1.0 - pow(clampf((t - PUMP_SHUT) / (PUMP_HOME - PUMP_SHUT), 0.0, 1.0), 1.7)


const PUMP_FROM := 0.19
const PUMP_OPEN := 0.33
const PUMP_SHUT := 0.39
const PUMP_HOME := 0.51


## How far back the bolt is `t` seconds after a round (0 home, 1 all the way),
## in a rifle that fires one every `interval`: thrown back, and home again
## before the next.
static func bolt_at(t: float, interval: float) -> float:
	var back := interval * 0.3
	if t < back:
		return sin(t / back * PI * 0.5)
	return 1.0 - smoothstep(back, interval * 0.85, t)
