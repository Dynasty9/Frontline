class_name MuzzleBlast
extends Node3D
## What comes out of the player's own rifle at each round, seen from behind it:
## the burning gas at the muzzle for a frame or two (a star thrown out by the
## slots of the flash hider and a tongue ahead of the bore, no two alike), the
## puff of smoke it turns into, a thread of smoke off a hot barrel, and the
## empty case thrown out of the port. `CommanderHands` hangs it on the rifle.
##
## The rifle is drawn small and close to the lens, but smoke and cases belong
## to the air round him: they're kept where they'd be in the world at full
## size, so they stay behind as he turns and walks, and drawn at the rifle's
## scale from there.

const FLASH_LIFE := 0.042  # (s) seen for two or three frames, each dimmer than the last
const FLASH_SIZE := 0.34  # the star's quad across, for an ordinary round (m)
const TONGUE := Vector2(0.11, 0.34)  # and the tongue's: its width and its length

const PUFFS := 14
const PUFF_LIFE := 0.55
const WISP_LIFE := 1.1
const CASES := 8
const CASE_LIFE := 0.7
const SHUTTER := 1.0 / 150.0  # how long a picture is open: what a case flies in that time is its smear (s)

const FLASH_SHADER := """shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
uniform float age;      // 0 as the round leaves, 1 when it has burnt out
uniform float seed;
uniform float petals;   // how many slots throw it out
uniform float tongue;   // 1: the gas ahead of the bore, seen from the side
uniform float heat = 1.0;
const float BRIGHTEST = 5.0;
float hash(vec2 p) {
	vec3 q = fract(vec3(p.xyx) * 0.1031);
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
}
float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}
float billow(vec2 p) {
	return noise(p) * 0.55 + noise(p * 2.3 + 7.1) * 0.3 + noise(p * 5.1 + 3.7) * 0.15;
}
void fragment() {
	float gas;
	if (tongue > 0.5) {
		// from the muzzle (the quad's near end) to the tip: narrow, swelling, torn off
		float along = 1.0 - UV.y;
		float side = (UV.x - 0.5) * 2.0;
		side += (billow(vec2(along * 5.0, seed)) - 0.5) * 0.5 * along;
		float wide = 0.16 + 0.62 * smoothstep(0.0, 0.45, along) * (1.0 - 0.75 * smoothstep(0.45, 1.0, along));
		gas = exp(-side * side / (wide * wide) * 2.2) * (1.0 - smoothstep(0.35, 1.0, along)) * smoothstep(0.0, 0.05, along);
		gas *= 0.35 + 1.1 * billow(vec2(side * 2.5, along * 7.0 - age * 3.0) + seed);
		gas *= 1.0 - smoothstep(0.7, 1.0, abs(UV.x - 0.5) * 2.0);
	} else {
		vec2 p = (UV - 0.5) * 2.0;
		float r = length(p);
		float turn = atan(p.y, p.x) / TAU + 0.5;
		// (each jet its own length, breadth and lean)
		float slot = turn * petals + seed;
		float which = mod(floor(slot), petals);
		float own = hash(vec2(which, floor(seed * 13.0)));
		float across = abs(fract(slot) - 0.5 + (own - 0.5) * 0.3) * 2.0;
		// (a slant brake throws two or three broad ones, a flash hider five thin ones)
		float reach = mix(petals < 4.0 ? 0.55 : 0.22, 0.95, own * own);
		float ragged = billow(p * 4.5 - normalize(p + 0.001) * age * 1.6 + seed * 3.0);
		float jet = exp(-across * across * mix(9.0, 4.0, own) * (0.35 + r * 1.5)) * (1.0 - smoothstep(reach * 0.25, reach, r + (ragged - 0.5) * 0.35));
		float core = exp(-r * r * 38.0) * 1.5;
		float glow = exp(-r * 5.0) * 0.16;
		gas = jet * (0.25 + ragged * 1.15) * 0.8 + core + glow;
		gas *= 1.0 - smoothstep(0.75, 1.0, r);
	}
	// it burns out from its thin edges in
	gas = max(gas - age * 0.45, 0.0) * (1.0 - age * 0.6);
	vec3 hot = mix(vec3(1.0, 0.2, 0.03), vec3(1.0, 0.58, 0.2), smoothstep(0.02, 0.4, gas));
	hot = mix(hot, vec3(1.0, 0.88, 0.66), smoothstep(0.35, 1.0, gas));
	// (hot, but never so hot that the lens blooms over his rifle and the whole
	// view: thirteen of those a second is a strobe)
	float shine = gas * 2.0 + gas * gas * 9.0;
	ALBEDO = hot * shine / (1.0 + shine / BRIGHTEST) * heat;
}
"""

## Smoke takes its light from the sky and the sun like the ground does, from
## whichever side, so it's no brighter than what's behind it at dusk.
const SMOKE_SHADER := """shader_type spatial;
render_mode cull_disabled, depth_draw_never, shadows_disabled, specular_disabled;
uniform sampler2D puff : source_color, hint_default_white;
uniform float thick = 0.0;
void vertex() {
	NORMAL = vec3(0.0, 0.0, 1.0);
}
void fragment() {
	// (fresh gas is soft all over: the picture only breaks it up)
	float r = length(UV - 0.5) * 2.0;
	float body = exp(-r * r * 3.5) * (1.0 - smoothstep(0.7, 1.0, r));
	float cloud = body * (0.45 + 0.9 * textureLod(puff, UV, 1.5).a);
	ALBEDO = vec3(0.62, 0.6, 0.57);
	ROUGHNESS = 1.0;
	// (never a wall right before his eye)
	ALPHA = cloud * thick * smoothstep(0.02, 0.12, -VERTEX.z);
}
void light() {
	DIFFUSE_LIGHT += LIGHT_COLOR * ATTENUATION * (0.34 + 0.16 * dot(LIGHT, VIEW)) / PI;
}
"""

## A case crosses the view in a few frames: drawn as the streak a camera would
## see, drawn out along its way, fading to its ends and thinner for being
## spread out.
const CASE_SHADER := """shader_type spatial;
render_mode world_vertex_coords, shadows_disabled, depth_prepass_alpha;
uniform vec3 smear;     // what it moves in the time a picture is open (m, drawn size)
uniform vec2 size;      // how thick and how long it is (m, drawn size)
uniform float focus = 1.0;  // less, right before his eye while he looks past it at the sight
uniform float solid = 0.0;  // a shotgun's shell is big and tumbles out slowly: seen whole, not as a streak
varying float along;    // from the trailing end of the streak (-1) to the leading one (1)
void vertex() {
	float far = length(smear);
	along = 0.0;
	if (far > 0.00001) {
		vec3 way = smear / far;
		float lies = abs(dot(normalize(MODEL_MATRIX[1].xyz), way));
		float half_way = 0.5 * (size.y * lies + size.x * sqrt(1.0 - min(lies * lies, 1.0)));
		along = clamp(dot(VERTEX - MODEL_MATRIX[3].xyz, way) / half_way, -1.0, 1.0);
		VERTEX += smear * 0.5 * along;
	}
}
void fragment() {
	ALBEDO = COLOR.rgb;
	METALLIC = 0.9 * COLOR.a;  // (a shotgun shell's hull is plastic)
	ROUGHNESS = 0.36;
	float drawn_out = length(smear) / size.x * (1.0 - solid);
	float ends = 1.0 - along * along;
	float middle = smoothstep(0.0, 0.7, abs(dot(NORMAL, VIEW)));  // (and to its sides)
	ALPHA = mix(1.0, ends * ends * middle, smoothstep(0.1, 1.5, drawn_out)) / (1.0 + drawn_out * 0.25) * focus;
}
"""

static var _flash_shader: Shader
static var _smoke_shader: Shader
static var _case_shader: Shader

var scale_drawn := 1.0  # the size the rifle is drawn at (CommanderHands.SCALE)
var quiet := false  # a suppressor: hardly any flame, and more smoke
var flare := 1.0  # how big its flash is
var slots := 5.0  # and how many ways it's thrown: a flash hider's five, a slant brake's two or three
var brightness := 0.0  # of the flash this frame, for the light it throws
var going := Vector3.ZERO  # how he's moving through the world (m/s): his cases go with him

var star: MeshInstance3D
var tongue: MeshInstance3D
var cases: Array[MeshInstance3D] = []

var _age := 9.0  # since the last round (s)
var _size := 1.0
var _aim := 0.0  # how far up to his eye the rifle was for the last round
var _rounds := 0
var _heat := 0.0  # how hot the barrel is from firing (0 to 1)
var _wisp_in := 0.0
var _puffs: Array[MeshInstance3D] = []
## Of each puff: [its age (s), its life (s), where it is and how it's going (world, full size),
## how wide it starts and ends (m), how thick it is]
var _puff: Array[Array] = []
var _puff_i := 0
var _case_at: Array[Vector3] = []
var _case_v: Array[Vector3] = []
var _case_t: Array[float] = []
var _case_spin: Array[float] = []
var _case_i := 0


## `rig`: what the rifle hangs from, drawn small; smoke and cases go beside the rifle in it.
func build(rig: Node3D, outline: Array) -> void:
	if _flash_shader == null:
		_flash_shader = _shader(FLASH_SHADER)
		_smoke_shader = _shader(SMOKE_SHADER)
		_case_shader = _shader(CASE_SHADER)
	scale_drawn = rig.scale.x
	star = _flame(Vector2.ONE * FLASH_SIZE, 0.0)
	tongue = _flame(TONGUE, 1.0)
	var pictures: Array[Texture2D] = [Pictures.of("res://assets/vfx/gun/smoke_0.png"), Pictures.of("res://assets/vfx/gun/smoke_1.png")]
	for i in PUFFS:
		var quad := QuadMesh.new()
		quad.size = Vector2.ONE
		var m := ShaderMaterial.new()
		m.shader = _smoke_shader
		m.set_shader_parameter(&"puff", pictures[i % 2])
		_puffs.append(_loose(rig, quad, m))
		_puff.append([9.0, 1.0, Vector3.ZERO, Vector3.ZERO, 0.0, 0.0, 0.0])
	var case := ViewmodelCarbine.case(outline)
	for i in CASES:
		var m := ShaderMaterial.new()
		m.shader = _case_shader
		m.set_shader_parameter(&"size", Vector2(case.get_aabb().size.x, case.get_aabb().size.y) * scale_drawn)
		cases.append(_loose(rig, case, m))
		_case_at.append(Vector3.ZERO)
		_case_v.append(Vector3.ZERO)
		_case_t.append(0.0)
		_case_spin.append(0.0)


static func _shader(code: String) -> Shader:
	var s := Shader.new()
	s.code = code
	return s


func _flame(size: Vector2, ahead: float) -> MeshInstance3D:
	var quad := QuadMesh.new()
	quad.size = size
	var m := ShaderMaterial.new()
	m.shader = _flash_shader
	m.set_shader_parameter(&"tongue", ahead)
	var one := _loose(self, quad, m)
	if ahead > 0.0:
		quad.center_offset = Vector3(0.0, size.y * 0.5, 0.0)
	return one


static func _loose(under: Node3D, mesh: Mesh, m: Material) -> MeshInstance3D:
	var one := MeshInstance3D.new()
	one.mesh = mesh
	one.material_override = m
	one.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	one.visible = false
	under.add_child(one)
	return one


## A round has gone. `aim`: how far up to his eye the rifle is (all of it is
## less there: it mustn't hide what he's shooting at). `eye`: where his eye is
## in the world; `rifle`: the rifle in its frame at full size.
func fired(aim: float, eye: Transform3D, rifle: Transform3D) -> void:
	_rounds += 1
	_aim = aim
	_age = 0.0
	_heat = minf(1.0, _heat + (0.16 if quiet else 0.09))
	# (now and then the powder is nearly all burnt before the muzzle, and now and then it isn't)
	var luck := fposmod(float(_rounds) * 0.618, 1.0)
	_size = lerpf(0.62, 1.25, luck * luck) * lerpf(1.0, 0.5, aim) * flare
	for one: MeshInstance3D in [star, tongue]:
		var m := one.material_override as ShaderMaterial
		m.set_shader_parameter(&"seed", fposmod(float(_rounds) * 3.7, 29.0))
		m.set_shader_parameter(&"petals", slots)
	var world := eye * rifle
	var ahead := -world.basis.z.normalized()
	var side := world.basis.x.normalized()
	var up := world.basis.y.normalized()
	var off := sin(float(_rounds) * 2.4)
	# the gas goes on as smoke: some of it shot ahead and stopped by the air, some out of the sides
	var thick := lerpf(0.34, 0.055, aim) * (1.5 if quiet else 1.0)
	var at := world * position
	_smoke(at + ahead * 0.06, going + ahead * (7.0 + 2.0 * off) + up * 0.5, PUFF_LIFE, 0.07, 0.5, thick)
	_smoke(at, going + (side * (1.6 if _rounds & 1 == 0 else -1.6) + up * (0.7 + 0.5 * off) + ahead * 0.8), PUFF_LIFE * 0.8, 0.05, 0.34, thick * 0.8)


## The empty case, out of the rifle's `port`: hard out to the right and a little
## up and back, tumbling. `hard`: how hard it's thrown, of a rifle's (a pump's
## goes as his arm throws it).
func throw_case(eye: Transform3D, rifle: Transform3D, port: Vector3, hard := 1.0) -> void:
	var world := eye * rifle
	var ahead := -world.basis.z.normalized()
	var side := world.basis.x.normalized()
	var up := world.basis.y.normalized()
	var off := sin(float(_rounds) * 2.4)
	_case_i = (_case_i + 1) % CASES
	_case_at[_case_i] = world * port
	_case_v[_case_i] = going + (side * (3.7 + 0.5 * off) + up * (1.7 + 0.4 * cos(float(_rounds) * 1.9))) * hard - ahead * (0.35 + 0.35 * off)
	if hard < 1.0:
		# (a fat shell this close to his eye is a red blur: at the sights it's thrown on ahead, where he can see it)
		_case_v[_case_i] += (ahead * 2.6 + side * 0.5) * _aim
	_case_spin[_case_i] = (34.0 + _case_i * 2.3) * hard * hard
	_case_t[_case_i] = CASE_LIFE
	(cases[_case_i].material_override as ShaderMaterial).set_shader_parameter(&"focus", lerpf(1.0, 0.42 if hard >= 1.0 else 1.0, _aim))
	(cases[_case_i].material_override as ShaderMaterial).set_shader_parameter(&"solid", 0.0 if hard >= 1.0 else 1.0)
	cases[_case_i].position = rifle * port
	cases[_case_i].basis = rifle.basis.orthonormalized() * Basis(Vector3.RIGHT, PI * 0.5)


func _smoke(at: Vector3, v: Vector3, life: float, from: float, to: float, thick: float) -> void:
	_puff_i = (_puff_i + 1) % PUFFS
	_puff[_puff_i] = [0.0, life, at, v, from, to, thick]
	_puffs[_puff_i].rotation.z = float(_puff_i) * 1.7 + float(_rounds)


## All of it, this frame.
func step(dt: float, eye: Transform3D, rifle: Transform3D) -> void:
	# (one frame of flame at least, however slow the frames)
	var u := _age / FLASH_LIFE
	var lit := u < 1.0
	brightness = (1.0 - u) * _size if lit else 0.0
	_age += dt
	star.visible = lit
	tongue.visible = lit
	if lit:
		var from := eye.origin - eye * rifle * position
		_burn(star, u)
		_burn(tongue, u)
		_face(from * (eye.basis * rifle.basis), _size * (1.0 + u * 0.4))
	var back := eye.affine_inverse()
	_heat = maxf(0.0, _heat - dt * 0.6)
	_wisp_in -= dt
	if _heat > 0.3 and _age > 0.12 and _wisp_in <= 0.0:
		_wisp_in = 0.11
		_smoke(eye * rifle * position, going + Vector3(sin(_heat * 40.0) * 0.05, 0.22, 0.0), WISP_LIFE, 0.04, 0.17, lerpf(0.16, 0.07, _aim))
	for i in PUFFS:
		var p := _puff[i]
		p[0] += dt
		var gone: float = p[0] / p[1]
		_puffs[i].visible = gone < 1.0
		if gone >= 1.0:
			continue
		# (the air stops it within a hand's breadth or two, and then it only rises)
		p[3] = (p[3] as Vector3).lerp(Vector3(0.0, 0.25, 0.0), 1.0 - exp(-dt * 13.0))
		p[2] += p[3] * dt
		_puffs[i].position = back * (p[2] as Vector3)
		var wide := lerpf(p[4], p[5], 1.0 - pow(1.0 - gone, 2.5))
		_puffs[i].scale = Vector3.ONE * wide
		(_puffs[i].material_override as ShaderMaterial).set_shader_parameter(&"thick", float(p[6]) * minf(gone * 9.0, 1.0) * pow(1.0 - gone, 1.6))
	for i in CASES:
		_case_t[i] -= dt
		cases[i].visible = _case_t[i] > 0.0
		if _case_t[i] <= 0.0:
			continue
		_case_v[i].y -= 9.8 * dt
		_case_at[i] += _case_v[i] * dt
		cases[i].position = back * _case_at[i]
		cases[i].rotate(Vector3(0.35, 0.8, 0.45).normalized(), _case_spin[i] * dt)
		(cases[i].material_override as ShaderMaterial).set_shader_parameter(&"smear", (_case_v[i] - going) * SHUTTER * scale_drawn)


func _burn(one: MeshInstance3D, u: float) -> void:
	var m := one.material_override as ShaderMaterial
	m.set_shader_parameter(&"age", u)
	m.set_shader_parameter(&"heat", 0.12 if quiet else 1.0)


## The star square to his eye and the tongue lying along the bore, turned about
## it to show him its flat. `eye`: the way to his eye from the muzzle, in the rifle's frame.
func _face(eye: Vector3, size: float) -> void:
	var z := eye.normalized()
	var x := Vector3.UP.cross(z).normalized()
	var spun := Basis(z, fmod(float(_rounds) * 2.4, TAU))
	star.basis = spun * Basis(x, z.cross(x), z) * Basis.from_scale(Vector3.ONE * size)
	star.position = Vector3(0.0, 0.0, -0.03)
	var y := Vector3.FORWARD
	var wide := y.cross(z)
	# (looking straight down the bore there's nothing of it to see but the star)
	tongue.visible = wide.length() > 0.08
	if tongue.visible:
		wide = wide.normalized()
		tongue.basis = Basis(wide, y, wide.cross(y)) * Basis.from_scale(Vector3.ONE * size)
