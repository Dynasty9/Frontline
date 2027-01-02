class_name UnitSilhouette
extends RefCounted
## Men and vehicles behind a building or under the trees, drawn through what
## hides them as a faint shape in their side's colour (an RTS's occluded-unit
## silhouette): in a town or a wood a commander loses track of his men the
## moment they step out of sight of the camera, though they are in plain sight
## of him on the map.
##
## Only what the player may see gets one: his own side's men and vehicles, and
## the enemy he can see right now. Fog of war and concealment hide a man's
## whole node (Soldier/Vehicle `visible`), and the shapes go with it.
##
## A shape is drawn where the unit is behind something, and only where that
## something is neither the ground nor the unit itself. The depth buffer says
## what is in front of each of its pixels; what lies close in front (closer
## than SELF_DEPTH) is the man's own body or the tank's own turret, and what
## lies near the ground (GROUND_CLEAR) is a fold of the ground, a crater's rim,
## a trench's lip, the grass he lies in or a low wall: that is cover a man
## lies in, not a building that hides him, and the ground would otherwise
## outline every man's boots. Nor does a man beside him
## hide him (COMRADE_NEAR, only where one stands there: a wall as high as a man
## hides him as a building does). The ground's height comes from the landform's
## 4 m grid, as a small texture (set_ground).
##
## Men are drawn as one MultiMesh a pose (SoldierViewBatch: the baked distant
## poses, close men too, since the shape needn't follow every finger), so a
## hundred men behind a row of houses are a few draws, not a hundred models'
## worth. Vehicles' shapes are drawn from the coarse meshes they show from
## afar (dress). Only a man or a vehicle a building or the trees may hide gets
## one at all (may_be_hidden).

const SHADER := """
shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, depth_test_disabled, cull_back, shadows_disabled, fog_disabled;

uniform sampler2D depth_tex : hint_depth_texture, filter_nearest;
uniform sampler2D ground_height : filter_linear, repeat_disable;
// (the landform's half size, 1 / its grid step, its grid's points a side; 0 there: flat at height 0)
uniform vec3 ground_grid = vec3(0.0);
uniform vec4 tint : source_color = vec4(1.0);
uniform float self_depth = 0.6;
uniform float ground_clear = 1.3;
// The box her whole vehicle fills, in this part's own space (none: 0 to 0):
// seen from behind, a truck's canopy stands further in front of her cab than
// self_depth, and she shone through herself in plain view.
instance uniform vec3 own_from = vec3(0.0);
instance uniform vec3 own_to = vec3(0.0);
uniform float comrade_height = 2.1;  // no taller than a man (m) ...
uniform float comrade_near = 0.0;  // ... and as near as the man in front of him (0: no one is)

const float OWN_HANDS = 0.6;  // as far as his rifle reaches from the lens (m)

void fragment() {
	float depth = texture(depth_tex, SCREEN_UV).r;
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	vec3 ndc = vec3(SCREEN_UV, depth) * 2.0 - 1.0;
#else
	vec3 ndc = vec3(SCREEN_UV * 2.0 - 1.0, depth);
#endif
	vec4 seen = INV_PROJECTION_MATRIX * vec4(ndc, 1.0);
	seen.xyz /= seen.w;
	// In plain sight, or behind no more than its own body.
	if (seen.z - VERTEX.z < self_depth) {
		discard;
	}
	// Behind the rifle in the player's own hands (drawn small, a hand's breadth
	// from the lens): it hides nobody, and men shone blue through its sights.
	if (seen.z > -OWN_HANDS) {
		discard;
	}
	vec3 occluder = (INV_VIEW_MATRIX * vec4(seen.xyz, 1.0)).xyz;
	float ground = 0.0;
	if (ground_grid.z > 0.0) {
		vec2 cell = (occluder.xz + ground_grid.x) * ground_grid.y + 0.5;
		ground = texture(ground_height, cell / ground_grid.z).r;
	}
	float above = occluder.y - ground;
	if (above < ground_clear) {
		discard;
	}
	// Behind the man next to him, who is no building: in a tight group the
	// men behind shone in patches of their side's colour.
	if (above < comrade_height && seen.z - VERTEX.z < comrade_near) {
		discard;
	}
	if (own_to.y > own_from.y) {
		vec3 on_her = (inverse(MODEL_MATRIX) * vec4(occluder, 1.0)).xyz;
		if (all(greaterThan(on_her, own_from)) && all(lessThan(on_her, own_to))) {
			discard;
		}
	}
	// A flat wash, a little stronger at the edges where the shape turns away:
	// enough to find the man, not a glowing figure.
	float edge = 1.0 - abs(dot(NORMAL, VIEW));
	ALBEDO = tint.rgb;
	ALPHA = tint.a * (0.55 + 0.9 * edge * edge);
}
"""

## How strong the wash is (its alpha), by side: the player's own and allied
## men a little stronger than the enemy he can see.
const OWN_ALPHA := 0.3
const ENEMY_ALPHA := 0.24
## How far in front an occluder must be to be something else (m, along the
## view): a man's body is under half a metre through; a tank's turret stands
## up to three in front of its own engine deck.
const MAN_SELF_DEPTH := 0.6
const VEHICLE_SELF_DEPTH := 3.5
## Occluders lower than this above the ground are the ground's (m).
const GROUND_CLEAR := 1.3
## A man this near (m) between another and the camera may cover part of him.
const COMRADE_NEAR := 3.0
## Vehicles longer than this (ships) aren't outlined: they hide nothing's
## shape and their own decks stand further off than VEHICLE_SELF_DEPTH.
const VEHICLE_MAX_LENGTH := 12.0

## How far behind a building a man may be and still be hidden by it from the
## command camera (m): a church tower's height over the camera's slope.
const HIDDEN_REACH := 24.0

## FL_DEBUG_SILHOUETTE=0: no shapes, for before/after pictures; =all: every
## man drawn as a shape, in the open too (the worst case, for measuring).
static var enabled := OS.get_environment("FL_DEBUG_SILHOUETTE") != "0"
static var everyone := OS.get_environment("FL_DEBUG_SILHOUETTE") == "all"
## A mission's film has the picture (MissionScene): the shapes are for whoever is
## giving orders, and so is each side's colour on its men from afar (Mats.MAN_KEYS:
## down a long lens at dawn, a squad glowed pale blue).
static var filmed := false:
	set(value):
		if value != filmed:
			RenderingServer.global_shader_parameter_set(&"unit_marks", 0.0 if value else 1.0)
			SmokeColumn.film(value)
			VehicleRotors.film(value)
		filmed = value
static var _shader: Shader
static var _mats := {}
static var _ground_tex: Texture2D
static var _ground_grid := Vector3.ZERO
static var _ground_of := 0  # (the landform's instance id: holding the landform itself kept a battle's ground alive after it)
static var _ground_points := -1
const SHAPE_NODE := "UnitShape"


## Are the shapes drawn at the moment? Not in a photograph, nor in a film, nor
## through someone's own eyes: they're for finding men from above, and on foot
## his friends shone blue through every wall and trunk.
static func shown(world: World) -> bool:
	return enabled and not filmed and not (world.photo != null and world.photo.active) and not FogView.in_person(world)


## The material for a side's men (`vehicle` false) or vehicles, as seen by
## `view_team` (-1: an observer, who sees both sides as their own); `crowded`
## for a man with another in front of him.
static func material(team: int, view_team: int, vehicle: bool, crowded := false) -> ShaderMaterial:
	var own := view_team < 0 or team == view_team
	var key := Vector3i(team, 1 if own else 0, 1 if vehicle else (2 if crowded else 0))
	var mat: ShaderMaterial = _mats.get(key)
	if mat != null:
		return mat
	return _make(key)


## Both sides' materials, as their own and as the enemy's, for men and for
## vehicles, made while the menu is up (World.warm_models): a material's
## first settings wait on the render thread for its shader's uniforms, most
## of a frame on a busy card (20 ms on an RTX 3090 at Cinematic, the first
## time a vehicle took its shape). True once they're made.
static func warm() -> bool:
	if not enabled:
		return true
	for team in 2:
		for own in 2:
			for kind in 3:
				var key := Vector3i(team, own, kind)
				if not _mats.has(key):
					_make(key)
	return true


## The material for `key` (team, own side; 0 a man, 1 a vehicle, 2 a man with
## another in front of him) made and kept.
static func _make(key: Vector3i) -> ShaderMaterial:
	var team := key.x
	var own := key.y == 1
	var vehicle := key.z == 1
	if _shader == null:
		_shader = Shader.new()
		_shader.code = Mats.code(SHADER)
	var mat := ShaderMaterial.new()
	mat.shader = _shader
	# drawn after everything else that's see-through: smoke doesn't wash it out
	mat.render_priority = 3
	var colour: Color = Defs.TEAM_COLORS[team] if team >= 0 and team < Defs.TEAM_COLORS.size() else Color.WHITE
	colour.a = OWN_ALPHA if own else ENEMY_ALPHA
	mat.set_shader_parameter("tint", colour)
	mat.set_shader_parameter("self_depth", VEHICLE_SELF_DEPTH if vehicle else MAN_SELF_DEPTH)
	mat.set_shader_parameter("ground_clear", GROUND_CLEAR)
	mat.set_shader_parameter("comrade_near", COMRADE_NEAR if key.z == 2 else 0.0)
	_apply_ground(mat)
	_mats[key] = mat
	return mat


## Keeps the ground's heights (the landform's grid as a texture) up to date
## with the battle's terrain: built once a landform has its heights.
static func set_ground(form: Landform) -> void:
	var points := form.n if form != null and not form.heights.is_empty() else 0
	var form_id := form.get_instance_id() if form != null else 0
	if form_id == _ground_of and points == _ground_points:
		return
	_ground_of = form_id
	_ground_points = points
	if points == 0:
		_ground_tex = null
		_ground_grid = Vector3.ZERO
	else:
		var img := Image.create_from_data(points, points, false, Image.FORMAT_RF, form.heights.to_byte_array())
		# half floats: filtered in a browser too (WebGL 2 doesn't filter 32-bit floats)
		img.convert(Image.FORMAT_RH)
		_ground_tex = ImageTexture.create_from_image(img)
		_ground_grid = Vector3(form.half, 1.0 / Landform.STEP, points)
	for mat: ShaderMaterial in _mats.values():
		_apply_ground(mat)


static func _apply_ground(mat: ShaderMaterial) -> void:
	mat.set_shader_parameter("ground_height", _ground_tex)
	mat.set_shader_parameter("ground_grid", _ground_grid)


## Whether a building or the trees may stand between something at `pos` and
## the camera at `eye`: trees, a building's walls or the heavy cover along
## them lie under it or in the cells towards the camera, as far as
## HIDDEN_REACH. (A wall is a cell or two of `solid`, so the steps look at the
## cover the wall gives along both its faces too, and don't step over it.) A
## man or a vehicle in the open needs no shape, most are, and drawing one
## costs its draws all the same.
static func may_be_hidden(tm: TerrainMap, pos: Vector3, eye: Vector3) -> bool:
	if everyone or tm == null or tm.solid.is_empty() or not eye.is_finite():
		return true
	var toward := Vector3(eye.x - pos.x, 0.0, eye.z - pos.z)
	toward = toward.normalized() if toward.length_squared() > 0.01 else Vector3.ZERO
	var d := 0.0
	while d <= HIDDEN_REACH:
		var i := tm.idx_of(pos + toward * d)
		if tm.woods[i] > 0 or tm.solid[i] > 0 or tm.cov[i] == TerrainMap.HEAVY + 1:
			return true
		d += 1.5
	return false


## Gives a vehicle's model its shape (or with `mat` null, takes it away). A
## tank is some 150 surfaces close up, so the shape is drawn from the coarse
## meshes it shows from afar (DistantMeshes.attach_distance_lod: one or two surfaces a
## moving part, the turret's turning with it), each under its part. False
## while the model hasn't its coarse meshes yet (they're made on a worker).
static func dress(model: Node3D, mat: ShaderMaterial) -> bool:
	for old: Node in model.find_children(SHAPE_NODE, "MeshInstance3D", true, false):
		old.get_parent().remove_child(old)
		old.queue_free()
	if mat == null:
		return true
	var shapes: Array[MeshInstance3D] = []
	var fills := AABB()
	for part: Node in model.find_children("*", "MeshInstance3D", true, false):
		var coarse := part as MeshInstance3D
		# (not the far model's shadow, which is never seen: DistantMeshes.attach_distance_lod)
		if coarse.visibility_range_begin <= 0.0 or coarse.mesh == null or coarse.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY:
			continue
		var shape := MeshInstance3D.new()
		shape.name = SHAPE_NODE
		shape.mesh = coarse.mesh
		shape.material_override = mat
		shape.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		shape.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
		coarse.add_child(shape)
		var box := _within(model, coarse) * coarse.mesh.get_aabb()
		fills = box if shapes.is_empty() else fills.merge(box)
		shapes.append(shape)
	# (the browser's renderer has no values of an object's own: self_depth does there)
	if not Mats.per_material:
		for shape in shapes:
			var own := _own_box(model, shape.get_parent() as MeshInstance3D, fills.grow(0.15))
			shape.set_instance_shader_parameter(&"own_from", own.position)
			shape.set_instance_shader_parameter(&"own_to", own.end)
	return not shapes.is_empty()


## Where `part` stands in `model`'s space.
static func _within(model: Node3D, part: Node3D) -> Transform3D:
	var at := part.transform
	var up := part.get_parent() as Node3D
	while up != null and up != model:
		at = up.transform * at
		up = up.get_parent() as Node3D
	return at


## The box `fills` (in `model`'s space) as `part` sees it. A part that turns on
## the hull (a turret) sees one that holds it whichever way it's turned, and one
## that rolls (a wheel: small) one as high as it's long.
static func _own_box(model: Node3D, part: MeshInstance3D, fills: AABB) -> AABB:
	var own := _within(model, part).affine_inverse() * fills
	if part.get_parent() == model:
		return own
	var reach := maxf(Vector2(own.position.x, own.position.z).length(), Vector2(own.end.x, own.end.z).length())
	if part.mesh.get_aabb().get_longest_axis_size() < 1.8:
		return AABB(Vector3.ONE * -reach, Vector3.ONE * reach * 2.0)
	return AABB(Vector3(-reach, own.position.y, -reach), Vector3(reach * 2.0, own.size.y, reach * 2.0))
