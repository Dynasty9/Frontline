class_name FlareViews
extends Node3D
## (view) Illumination flares (Flares) drifting down, swinging under their
## chutes: each flare in world.flares drawn where it is now, with its light,
## glare and trailing smoke. Atmosphere makes one the first time a flare goes up.

var world: World


func _init(w: World) -> void:
	world = w


static var _flare_canopy_mesh: ArrayMesh
static var _flare_cloth_shader: Shader
var _flare_glow_mat: ShaderMaterial
var _flare_line_mat: StandardMaterial3D
var views := {}  # flare id -> [root, hang, light, glow, trail, charge, chute, smoke]
## Magnesium burns a hard, cold, bluish white, far whiter than fire; the light
## is the brightest thing on a night battlefield.
const FLARE_COLOR := Color(0.80, 0.88, 1.0)
## Energy at the charge, falling off with the square of the distance as real
## light does (measured, flare 47 m up: the ground under it about eight times
## the moonlit ground's brightness, a third of that 50 m out, the dark again
## past 100 m). Low, near the end of its burn, it glares and the shadows run long.
const FLARE_ENERGY := 3000.0
const FLARE_DECAY := 2.0
const FLARE_RANGE := 160.0
## (its light in the volumetric fog: the falloff makes it fierce close to the
## charge, a halo round it, and faint shafts further off)
const FLARE_FOG := 0.03
## Its light on its own smoke, where the smoke leaves the charge (linear), and
## how far from the charge that has halved: the smoke beside it blazes white,
## ten metres up the column it is a dim grey lit from below.
const FLARE_SMOKE_LIGHT := Vector3(6.0, 6.3, 6.8)
const FLARE_SMOKE_HALF := 1.6
## How bright the canopy's underside is in the charge's light (its own light
## is kept off it: four metres from 3000 it would burn to a flat white disc).
const FLARE_CLOTH_GLOW := 1.5


## Each flare in the air (world.flares, the same on every player's machine)
## drawn where it is now: the chute, the shroud lines and the burning charge
## swinging under them, its light (with a shadow, for the nearest, so the
## shadows of everything below swing and stretch as it goes), the white glare
## round it, and the smoke it trails.
func tick() -> void:
	world.flares.tick()
	if _debug_flares_hide:
		return  # (FL_DEBUG_FLARES_HIDE: the same battle with no flare drawn, for before/after renders)
	if _debug_flares and fmod(world.time, 0.5) < 0.034 and not world.flares.list.is_empty():
		_debug_flare_samples()
	var live := {}
	for f in world.flares.list:
		var id := int(f.id)
		var age := world.time - float(f.t0)
		if age < 0.0:
			continue
		live[id] = true
		var v: Array = views.get(id, [])
		if v.is_empty():
			v = _make_flare()
			views[id] = v
		var ph := float(f.ph)
		var life := float(f.life)
		var root: Node3D = v[0]
		var hang: Node3D = v[1]
		var b := Flares.brightness(age, life)
		var at := Flares.chute_at(f.p, age, ph)
		# (it comes down to the ground in the end, burnt out, the chute over it)
		at.y = maxf(at.y, world.ground_y(at) + (float(Defs.FLARE.line) + 0.3 if b > 0.0 else 0.3))
		root.position = at
		# the canopy, the lines and the charge swing together about the chute
		var down := Flares.swing(age, ph).normalized()
		hang.quaternion = Quaternion(Vector3.DOWN, down)
		# a magnesium flare flickers fast and unevenly as it burns
		var flick := 0.86 + 0.06 * sin(age * 23.0 + ph) + 0.05 * sin(age * 37.3 + ph * 3.0) + 0.04 * sin(age * 61.7)
		var l: OmniLight3D = v[2]
		l.light_energy = FLARE_ENERGY * b * flick
		l.visible = b > 0.0
		var glow: MeshInstance3D = v[3]
		glow.visible = b > 0.0
		glow.scale = Vector3.ONE * (2.4 + 0.25 * sin(age * 31.0)) * b
		var charge: MeshInstance3D = v[5]
		charge.visible = b > 0.0
		Mats.set_inst(v[6], &"glow", snappedf(FLARE_CLOTH_GLOW * b * (0.85 + 0.15 * flick), 0.02))
		# the smoke is lit from where the charge burns now (in the browser's
		# renderer a value is a material, so only every half metre there)
		var smoke: GeometryInstance3D = v[7]
		if is_instance_valid(smoke):
			var c := charge.global_position
			if Mats.per_material:
				c = c.snapped(Vector3.ONE * 0.5)
			Mats.set_inst(smoke, &"local_at", Vector4(c.x, c.y, c.z, FLARE_SMOKE_HALF))
			Mats.set_inst(smoke, &"local_light", FLARE_SMOKE_LIGHT * snappedf(b, 0.05))
		if age >= life and is_instance_valid(v[4]):
			for emitter: GeometryInstance3D in (v[4] as Node3D).get_children():
				Vfx.set_emitting(emitter, false)
	for id: Variant in views.keys():
		if not live.has(id):
			(views[id][0] as Node3D).queue_free()
			views.erase(id)


var _debug_flares := OS.has_environment("FL_DEBUG_FLARES")
var _debug_flares_hide := OS.has_environment("FL_DEBUG_FLARES_HIDE")


## FL_DEBUG_FLARES: where on the screen the ground lies 0, 25, 50, 100 and 200 m
## from the point under the first flare (on the far side of it from the camera, so
## all of them are in view), to measure its
## light's falloff in a render.
func _debug_flare_samples() -> void:
	var f: Dictionary = world.flares.list[0]
	var age := world.time - float(f.t0)
	var c := Flares.charge_at(f.p, age, float(f.ph))
	var cam := world.cam.cam
	var away := Vector3(c.x - cam.global_position.x, 0.0, c.z - cam.global_position.z).normalized()
	var sw := Flares.swing(age, float(f.ph))
	var line := "FLARESAMPLE t=%.2f age=%.1f/%.1f height=%.1f swing=(%.2f, %.2f) at=(%.0f, %.0f)" % [world.time, age, float(f.life), c.y - world.ground_y(c), sw.x, sw.z, c.x, c.z]
	for d: float in [0.0, 25.0, 50.0, 100.0, 200.0]:
		var q := Vector3(c.x, 0.0, c.z) + away * d
		q.y = world.ground_y(q)
		var sp := cam.unproject_position(q)
		line += " d%d=(%d,%d)%s" % [int(d), int(sp.x), int(sp.y), "" if cam.is_position_in_frustum(q) else "!"]
	print(line)


func _make_flare() -> Array:
	var line_l := float(Defs.FLARE.line)
	var root := Node3D.new()
	add_child(root)
	var hang := Node3D.new()
	root.add_child(hang)
	var chute := _flare_chute(hang)
	# shroud lines from the canopy's rim down to the charge
	var end := Vector3(0, -line_l, 0)
	_flare_lines(hang, end)
	var charge := Res.mi(hang, Res.cyl(0.045, 0.045, 0.22, 8), Res.mat(Color(1.0, 0.98, 0.95), 0.5, 12.0, true), end)
	charge.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var l := _flare_light(hang, end)
	var glow := _flare_glow(hang, end)
	var pivot: Node3D = null
	var smoke: GeometryInstance3D = null
	if world.fx and world.fx.vfx:
		pivot = world.fx.vfx.projectiles.make_flare_trail()
		pivot.position = end
		hang.add_child(pivot)
		smoke = pivot.get_child(0) as GeometryInstance3D
	return [root, hang, l, glow, pivot, charge, chute, smoke]


## The canopy, its cloth lit from under by the charge.
func _flare_chute(hang: Node3D) -> MeshInstance3D:
	var chute := MeshInstance3D.new()
	chute.mesh = canopy()
	if _flare_cloth_shader == null:
		_flare_cloth_shader = Shader.new()
		_flare_cloth_shader.code = Mats.code(FLARE_CLOTH_SHADER)
	var cloth := ShaderMaterial.new()
	cloth.shader = _flare_cloth_shader
	chute.material_override = cloth
	Mats.set_inst(chute, &"glow", 0.0)
	chute.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF  # (its own light is under it)
	hang.add_child(chute)
	return chute


## Eight shroud lines from the canopy's rim down to the charge at `end`.
func _flare_lines(hang: Node3D, end: Vector3) -> void:
	if _flare_line_mat == null:
		# (a lit grey, a little thicker than real cord: one a pixel thin
		# flickers to dashes as it swings)
		_flare_line_mat = StandardMaterial3D.new()
		_flare_line_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_flare_line_mat.albedo_color = Color(0.42, 0.42, 0.4)
	for i in 8:
		var a := i * TAU / 8.0
		var seam := pow(absf(sin(a * 6.0)), 2.0)
		var radius := 0.9 * (1.0 - 0.035 * seam)
		var rim := Vector3(cos(a) * radius, 0.045 * seam, sin(a) * radius)
		var seg := end - rim
		var line := Res.mi(hang, Res.cyl(0.009, 0.009, seg.length(), 4), _flare_line_mat, rim + seg * 0.5)
		line.quaternion = Quaternion(Vector3.UP, seg.normalized())
		line.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


## The charge's light, hung just under it.
func _flare_light(hang: Node3D, end: Vector3) -> OmniLight3D:
	var l := OmniLight3D.new()
	l.light_color = FLARE_COLOR
	l.omni_range = FLARE_RANGE
	l.omni_attenuation = FLARE_DECAY
	l.light_energy = 0.0
	l.light_size = 0.15
	l.light_specular = 0.6
	# the nearest two cast shadows if shadows are on at all ("Shadows from fire
	# and flares" may lend more): what makes a flare is its shadows moving
	l.shadow_enabled = views.size() < 2 and int(Settings.get_v("shadows")) >= 1 and not OS.has_feature("web")
	l.shadow_bias = 0.06
	l.shadow_normal_bias = 1.2
	l.omni_shadow_mode = OmniLight3D.SHADOW_CUBE
	# lights the air round it in the volumetric fog (AirLayers): a halo, and
	# shafts where the trees and houses stand in its way
	l.light_volumetric_fog_energy = FLARE_FOG
	l.add_to_group(Atmosphere.LIGHT_GROUP)
	l.position = end + Vector3(0, -0.3, 0)  # (just under the charge: its own lines and can don't shadow everything)
	hang.add_child(l)
	return l


## The bright point of the burning charge.
func _flare_glow(hang: Node3D, end: Vector3) -> MeshInstance3D:
	var glow := MeshInstance3D.new()
	if world.fx and world.fx.vfx:
		glow.mesh = world.fx.vfx.quad
		if _flare_glow_mat == null:
			_flare_glow_mat = world.fx.vfx.flash_mat.duplicate()
			_flare_glow_mat.set_shader_parameter("col", Color(0.9, 0.93, 1.0))
			_flare_glow_mat.set_shader_parameter("intensity", 9.0)
		glow.material_override = _flare_glow_mat
	else:
		glow.mesh = QuadMesh.new()
	Mats.set_inst(glow, &"rays", 0.6)
	glow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	glow.position = end
	hang.add_child(glow)
	return glow

## The canopy's cloth, lit by the charge hanging under it (glow, set as it
## burns): seen from below, the inside of the dome bright, brightest at the
## crown straight over the charge, the gores' seams drawn as darker lines;
## from above or the side, the light coming through the nylon, dimmer. (It
## takes no light from the scene: four metres from the charge's 3000 it would
## burn to a flat white disc.)
const FLARE_CLOTH_SHADER := """
shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled;
instance uniform float glow = 0.0;
uniform vec3 cloth : source_color = vec3(0.78, 0.77, 0.72);
void fragment() {
	float rim = UV.y;  // 0 at the crown, 1 at the hem
	// the twelve taped seams between the gores (where the mesh pulls the
	// cloth in), a line a few pixels wide at any distance; the hem's band
	float d = 1.0 - abs(sin(UV.x * 6.2831853 * 6.0));
	float seam = (1.0 - smoothstep(0.0, max(fwidth(d) * 1.5, 0.004), d)) * smoothstep(0.08, 0.25, rim);
	seam = max(seam, smoothstep(0.94, 0.97, rim));
	float inside = (1.0 - 0.5 * rim * rim) * (1.0 - 0.22 * seam);
	float through = 0.32 * (1.0 - 0.35 * rim) * (1.0 - 0.4 * seam);
	float lit = FRONT_FACING ? through : inside;
	ALBEDO = cloth * (glow * lit + 0.03);
}
"""


## A sewn canopy has a rounded crown and scalloped gores, open underneath.
## One shared mesh replaces a flattened sphere, including when seen from below.
static func canopy() -> ArrayMesh:
	if _flare_canopy_mesh:
		return _flare_canopy_mesh
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	for ring in 8:
		for segment in 48:
			for corner: Vector2i in [Vector2i(0, 0), Vector2i(1, 1), Vector2i(1, 0), Vector2i(0, 0), Vector2i(0, 1), Vector2i(1, 1)]:
				var theta := float(ring + corner.x) / 8.0 * PI * 0.5
				var phi := float(segment + corner.y) / 48.0 * TAU
				var seam := pow(absf(sin(phi * 6.0)), 2.0)
				var radius := 0.9 * sin(theta) * (1.0 - 0.035 * seam)
				var y := 0.48 * cos(theta) + 0.045 * pow(sin(theta), 6.0) * seam
				var tint := 0.92 + 0.08 * seam
				surface.set_color(Color(tint, tint, tint))
				surface.set_uv(Vector2(phi / TAU, theta / (PI * 0.5)))
				surface.add_vertex(Vector3(cos(phi) * radius, y, sin(phi) * radius))
	surface.generate_normals()
	_flare_canopy_mesh = surface.commit()
	return _flare_canopy_mesh
