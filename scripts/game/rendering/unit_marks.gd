class_name UnitMarks
extends Node3D
## (view) The marks on the ground that say which of the men and vehicles are
## the commander's selection, and which unit is under his hand.
##
## Selected: a ring at each man's feet, and four corner ticks round each
## vehicle's hull, in the accent (docs/UI.md: the accent means selected). They
## lie on the ground they're drawn on, tilted to its slope, and their lines
## never get thinner than a couple of pixels, so a selection reads from the
## command height (some 55 m up) as well as from beside the men.
##
## Under the hand (the cursor on a man or vehicle, or on its row in the order of
## battle or its symbol on the map: Hud.focus_sid / focus_veh): the same marks
## under the whole squad, or the vehicle, thinner and in the text colour, or in
## the enemy's side colour for an enemy in sight. They flicker on as the hand
## arrives (Signal's motion: cut, type on, count or flicker; nothing glows).
## Only what the player can see is marked: a man the fog of war hides is not
## visible, and gets no mark.
##
## Where a building, a tree or the hull itself stands between the camera and a
## mark, a faint copy of it shows through, so a selected squad behind a house
## is still found.
##
## Two MultiMeshes (one for the rings, one for the ticks), so a selection of
## any size is two draw calls; nothing here is replicated.

const RING_R := 0.55  # a man's ring, metres from his feet to its middle
const TICK_ARM := 1.6  # how far a vehicle's corner tick runs along each side (at most)
const TICK_GAP := 0.6  # how far the ticks stand off the hull
const LIFT := 0.07  # above the ground, clear of its own surface
const FLICKER := 0.14  # seconds the hover mark flickers before it holds
const THROUGH_A := 0.28  # the copy seen through whatever stands in front of it
const MOVED := 0.25  # metres a man moves before his ground's slope is taken again

# what a mark is (the instance colour's red channel picks the colour slot)
const SEL := 0.0
const HOVER := 0.5
const HOSTILE := 1.0

var world: World
var _rings: MultiMeshInstance3D
var _ticks: MultiMeshInstance3D
var _ring_mat: ShaderMaterial
var _tick_mat: ShaderMaterial
var _slopes := {}  # eid -> [where the slope was taken, its basis] (men)
var _hover_key := 0  # the squad (sid) or vehicle (-eid) under the hand
var _hover_age := 0.0
var _theme_rev := -1
var _hostile_team := 1
var _n := 0  # marks laid so far this frame (in the layer being filled)
var _buf := PackedFloat32Array()  # that layer's instances, 16 floats each (MultiMesh.buffer)
var _ring_buf := PackedFloat32Array()
var _tick_buf := PackedFloat32Array()
var _vslots := {}  # eid -> [where, yaw, the four ticks] (vehicles)
var marked_men := 0  # (tests) men marked in the last frame
var marked_vehicles := 0  # (tests) vehicles marked in the last frame
var hover_marked := 0  # (tests) of those, under the hand
var hostile_marked := 0  # (tests) of those, the enemy's
var hover_alpha := 1.0  # (tests) the hover mark's strength this frame (the flicker)

static var _shader: Shader


func _ready() -> void:
	_ring_mat = _material(0.0)
	_tick_mat = _material(1.0)
	_rings = _layer(_ring_mat)
	_ticks = _layer(_tick_mat)


func _layer(m: ShaderMaterial) -> MultiMeshInstance3D:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = Res.plane(1.0)
	mm.instance_count = 0
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	mi.custom_aabb = AABB(Vector3(-1e5, -1e4, -1e5), Vector3(2e5, 2e4, 2e5))  # (placed each frame: never culled as a whole)
	add_child(mi)
	return mi


## A mark's material: `shape` 0 draws a ring, 1 a corner tick. Its next pass is
## the faint copy drawn over whatever hides it.
static func _material(shape: float) -> ShaderMaterial:
	if _shader == null:
		_shader = Shader.new()
		_shader.code = SHADER
	var m := ShaderMaterial.new()
	m.shader = _shader
	m.set_shader_parameter("shape", shape)
	m.render_priority = 2
	var through := ShaderMaterial.new()
	through.shader = Shader.new()
	through.shader.code = SHADER.replace("depth_draw_never,", "depth_draw_never, depth_test_disabled,")
	through.set_shader_parameter("shape", shape)
	through.set_shader_parameter("strength", THROUGH_A)
	through.render_priority = 1
	m.next_pass = through
	return m


func _process(dt: float) -> void:
	marked_men = 0
	marked_vehicles = 0
	hover_marked = 0
	hostile_marked = 0
	var inp := world.input
	if inp == null:
		_rings.multimesh.visible_instance_count = 0
		_ticks.multimesh.visible_instance_count = 0
		return
	var lt := world.local_team
	var hover := _hover_target(inp)
	var hover_sid := hover.x
	var hover_veh := hover.y
	_follow_hover(hover_sid if hover_sid != 0 else -hover_veh, dt)
	var hover_a := hover_alpha
	if _theme_rev != UiKit.theme_rev:
		_theme_rev = UiKit.theme_rev  # (the theme's accent and text, as the HUD has them)
		_set_col("sel_col", UiKit.ACCENT)
		_set_col("hover_col", UiKit.TEXT)
	var hostile_team := _mark_soldiers(inp, hover_sid, lt, hover_a)
	hostile_team = maxi(hostile_team, _mark_vehicles(inp, hover_veh, lt, hover_a))
	if hostile_team >= 0 and hostile_team != _hostile_team:
		_hostile_team = hostile_team
		_set_col("hostile_col", Defs.TEAM_COLORS[hostile_team])


## The squad (x: its sid) or vehicle (y: its eid) under the hand, as the HUD
## has it, else as the input does; 0 for none.
func _hover_target(inp: PlayerInput) -> Vector2i:
	var hover_sid := 0
	var hover_veh := 0
	if world.hud:
		hover_sid = world.hud.focus_sid
		hover_veh = world.hud.focus_veh
	elif is_instance_valid(inp.hover) and not inp.hover.gone:
		if inp.hover is Soldier:
			hover_sid = (inp.hover as Soldier).sid
		elif inp.hover is Vehicle:
			hover_veh = inp.hover.eid
	return Vector2i(hover_sid, hover_veh)


## How long the hand has been on the same thing (`key`), and so how strongly
## its marks show (hover_alpha).
func _follow_hover(key: int, dt: float) -> void:
	if key != _hover_key:
		_hover_key = key
		_hover_age = 0.0
	else:
		_hover_age += dt
	# the flicker as the hand arrives: off, on, off, then held
	hover_alpha = 1.0 if _hover_age >= FLICKER or int(_hover_age / FLICKER * 4.0) % 2 == 1 else 0.25


## The rings under the selected men, then under the squad the hand is on if
## it isn't selected too. Returns the highest enemy team marked (-1 for none).
func _mark_soldiers(inp: PlayerInput, hover_sid: int, lt: int, hover_a: float) -> int:
	var hostile_team := -1
	# the selection (PlayerInput keeps its men: no pass over the whole army),
	# then the squad under the hand if it isn't selected too
	_n = 0
	_buf = _ring_buf
	_ring_buf = PackedFloat32Array()  # (one owner while it's written: no copy)
	for s: Soldier in inp._marked_soldiers:
		if is_instance_valid(s):
			hostile_team = maxi(hostile_team, _mark_man(s, s.sid != 0 and s.sid == hover_sid, lt, hover_a))
	if hover_sid != 0:
		for s: Soldier in world.soldiers:
			if s.sid == hover_sid and not s.selected:
				hostile_team = maxi(hostile_team, _mark_man(s, true, lt, hover_a))
	# Submit both selection passes during deployment, without selecting a
	# soldier. The zero-area ring draws no pixels but warms the pipeline.
	if _n == 0 and not world.loaded and world.visible and world.cam:
		_put(Transform3D(Basis.from_scale(Vector3.ZERO), world.cam.focus_pos), Color.TRANSPARENT)
	_flush(_rings.multimesh)
	_ring_buf = _buf
	_buf = PackedFloat32Array()
	return hostile_team


## The corner ticks round the selected vehicles, then round the vehicle the
## hand is on. Returns the highest enemy team marked (-1 for none).
func _mark_vehicles(inp: PlayerInput, hover_veh: int, lt: int, hover_a: float) -> int:
	var hostile_team := -1
	_n = 0
	_buf = _tick_buf
	_tick_buf = PackedFloat32Array()
	for eid: Variant in inp.sel_vehicles:
		var sv := world.entity(int(eid)) as Vehicle
		if sv:
			hostile_team = maxi(hostile_team, _mark_vehicle(sv, sv.eid == hover_veh, lt, hover_a))
	var hv := world.entity(hover_veh) as Vehicle if hover_veh != 0 else null
	if hv and not hv.eid in inp.sel_vehicles:
		hostile_team = maxi(hostile_team, _mark_vehicle(hv, true, lt, hover_a))
	_flush(_ticks.multimesh)
	_tick_buf = _buf
	_buf = PackedFloat32Array()
	return hostile_team

func _set_col(param: StringName, c: Color) -> void:
	for m: ShaderMaterial in [_ring_mat, _tick_mat]:
		m.set_shader_parameter(param, c)
		(m.next_pass as ShaderMaterial).set_shader_parameter(param, c)


## A man's ring, if he is to be seen (returns his team if he's the enemy's).
func _mark_man(s: Soldier, hovered: bool, lt: int, hover_a: float) -> int:
	if not s.visible or s.gone or s.life == Soldier.Life.DEAD or s.life == Soldier.Life.HIDDEN:
		return -1
	var kind := _kind(s, hovered, lt)
	_put(_man_place(s), _mark_col(kind, s.selected, hovered, hover_a))
	marked_men += 1
	return _count(kind, hovered, s.team)


## A vehicle's four ticks, if it is to be seen.
func _mark_vehicle(v: Vehicle, hovered: bool, lt: int, hover_a: float) -> int:
	if not v.visible or v.gone or (world.cam and world.cam.mount_subject == v):
		return -1  # (riding it: the marks would sit round the camera)
	var kind := _kind(v, hovered, lt)
	var c := _mark_col(kind, v.selected, hovered, hover_a)
	for t: Transform3D in _vehicle_ticks(v):
		_put(t, c)
	marked_vehicles += 1
	return _count(kind, hovered, v.team)


func _kind(e: Entity, hovered: bool, lt: int) -> float:
	if e.selected:
		return SEL
	return HOSTILE if hovered and lt >= 0 and e.team != lt else HOVER


## Red: which colour; green: how heavy the line (selected and under the hand
## heavier still, under the hand alone lighter); alpha: the flicker.
static func _mark_col(kind: float, selected: bool, hovered: bool, hover_a: float) -> Color:
	return Color(kind, 1.3 if selected and hovered else (1.0 if selected else 0.7), 0.0, hover_a if hovered else 1.0)


func _count(kind: float, hovered: bool, team: int) -> int:
	if hovered:
		hover_marked += 1
		if kind == HOSTILE:
			hostile_marked += 1
			return team
	return -1


## One more mark into the layer's buffer (a transform's three rows, then the
## colour), grown as it needs: one copy to the renderer a frame, not a call a mark.
func _put(t: Transform3D, c: Color) -> void:
	var i := _n * 16
	if i + 16 > _buf.size():
		_buf.resize(maxi(256, _buf.size() * 2))
	var b := t.basis
	_buf[i] = b.x.x
	_buf[i + 1] = b.y.x
	_buf[i + 2] = b.z.x
	_buf[i + 3] = t.origin.x
	_buf[i + 4] = b.x.y
	_buf[i + 5] = b.y.y
	_buf[i + 6] = b.z.y
	_buf[i + 7] = t.origin.y
	_buf[i + 8] = b.x.z
	_buf[i + 9] = b.y.z
	_buf[i + 10] = b.z.z
	_buf[i + 11] = t.origin.z
	_buf[i + 12] = c.r
	_buf[i + 13] = c.g
	_buf[i + 14] = c.b
	_buf[i + 15] = c.a
	_n += 1


## Hands the layer its marks: the whole buffer, so no instance is ever left
## unwritten (the browser's renderer draws garbage from one that is).
func _flush(mm: MultiMesh) -> void:
	var cap := _buf.size() >> 4
	if mm.instance_count != cap:
		mm.instance_count = cap
	if _n > 0:
		mm.buffer = _buf
	mm.visible_instance_count = _n


## A man's ring: at his feet, tilted to the slope he stands on (on a floor or a
## roof, or a vehicle's deck, it lies flat).
func _man_place(s: Soldier) -> Transform3D:
	var p := s.position  # (entities are the World's own children)
	var slot: Array = _slopes.get(s.eid, [])
	var orient := Basis.IDENTITY
	if not slot.is_empty() and (slot[0] as Vector3).distance_squared_to(p) < MOVED * MOVED:
		orient = slot[1]
	else:
		orient = Basis.IDENTITY
		if absf(world.ground_y(p) - p.y) < 0.3:
			orient = _slope(p, RING_R)
		if _slopes.size() > 4096:
			_slopes.clear()
		_slopes[s.eid] = [p, orient]
	var size := RING_R * 2.0 / 0.86  # (the shader draws the ring at 0.86 of the quad's half)
	return Transform3D(orient.scaled_local(Vector3(size, 1.0, size)), p + orient.y * LIFT)


## The ground's tilt under p, over a span r either side.
func _slope(p: Vector3, r: float) -> Basis:
	var hx := world.ground_y(p + Vector3(r, 0, 0)) - world.ground_y(p - Vector3(r, 0, 0))
	var hz := world.ground_y(p + Vector3(0, 0, r)) - world.ground_y(p - Vector3(0, 0, r))
	var up := Vector3(-hx, 2.0 * r, -hz).normalized()
	if up.y < 0.5:
		return Basis.IDENTITY
	var x := Vector3.RIGHT - up * up.x
	return Basis(x.normalized(), up, x.normalized().cross(up)).orthonormalized()


## A vehicle's ticks, laid again only once it has moved or turned.
func _vehicle_ticks(v: Vehicle) -> Array:
	var slot: Array = _vslots.get(v.eid, [])
	if slot.is_empty() or (slot[0] as Vector3).distance_squared_to(v.position) > 0.0025 or absf(float(slot[1]) - v.rotation.y) > 0.002:
		if _vslots.size() > 1024:
			_vslots.clear()
		slot = [v.position, v.rotation.y, _vehicle_places(v)]
		_vslots[v.eid] = slot
	return slot[2]


## A vehicle's four corner ticks, each on the ground at its corner and turned to
## run along the hull's two sides from it (a helicopter's on the ground under it).
func _vehicle_places(v: Vehicle) -> Array[Transform3D]:
	var hs: Vector3 = v._hull_size()
	var hx := hs.x * 0.5 + TICK_GAP
	var hz := hs.z * 0.5 + TICK_GAP
	var arm := minf(TICK_ARM, minf(hx, hz) * 0.8)
	var yaw := v.rotation.y
	var c := v.position
	var out: Array[Transform3D] = []
	for i in 4:
		var sx := 1.0 if i == 0 or i == 3 else -1.0
		var sz := 1.0 if i < 2 else -1.0
		var corner := c + Vector3(sx * hx, 0, sz * hz).rotated(Vector3.UP, yaw)
		var g := world.ground_y(corner)
		corner.y = g if v.is_heli() or absf(g - c.y) < 1.5 else c.y
		var slope := _slope(corner, 0.8)
		# the tick's quad has its UV corner (local -x, -z) at the hull's corner
		# and runs inwards along both sides: mirrored to face in from this one
		var face := Basis(Vector3.UP, yaw).scaled_local(Vector3(-sx, 1.0, -sz))
		var b := slope * face
		# (a helicopter's stand clear of a pad's deck and its markings)
		var t := Transform3D(b.scaled_local(Vector3(arm, 1.0, arm)), corner + slope.y * (0.36 if v.is_heli() else LIFT))
		# (the quad is centred: move it half an arm in along each side)
		t.origin += b.x.normalized() * arm * 0.5 + b.z.normalized() * arm * 0.5
		out.append(t)
	return out


## Unshaded marks: a line with a thin ink edge (it reads over sunlit sand and
## snow as well as dark grass), never thinner than `min_px` pixels.
const SHADER := """
shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
uniform vec4 sel_col : source_color = vec4(0.96, 0.79, 0.43, 1.0);
uniform vec4 hover_col : source_color = vec4(0.93, 0.93, 0.89, 1.0);
uniform vec4 hostile_col : source_color = vec4(1.0, 0.36, 0.28, 1.0);
uniform vec4 ink : source_color = vec4(0.024, 0.03, 0.028, 1.0);
uniform float shape = 0.0;
uniform float strength = 1.0;
uniform float line_w = 0.055;
uniform float min_px = 2.0;
varying vec4 mark;
void vertex() {
	mark = COLOR;
}
void fragment() {
	// d: how far this pixel is from the mark's middle line, in UV units; px:
	// how much UV one pixel spans here, so the line can be held to min_px
	float d;
	float px;
	float hw;
	if (shape < 0.5) {
		// a ring round the quad's middle, at 0.86 of its half-width
		vec2 p = UV * 2.0 - 1.0;
		float r = length(p);
		px = fwidth(r);
		hw = clamp(max(line_w * 0.5, min_px * 0.5 * px) * mark.g, 0.0, 0.11);
		d = abs(r - 0.86);
	} else {
		// a corner tick: an L whose corner is at UV 0, running along both edges,
		// set in far enough for its ink edge
		vec2 q = UV;
		px = max(fwidth(q.x), fwidth(q.y));
		hw = clamp(max(line_w * 0.5, min_px * 0.5 * px) * mark.g, 0.0, 0.12);
		float o = min(hw + px * 2.5, 0.25);
		float da = length(vec2(q.x - o, max(q.y - 1.0 + o, 0.0) + max(o - q.y, 0.0)));
		float db = length(vec2(q.y - o, max(q.x - 1.0 + o, 0.0) + max(o - q.x, 0.0)));
		d = min(da, db);
	}
	float aa = px * 0.75;
	float line = 1.0 - smoothstep(hw - aa, hw + aa, d);
	float edge = 1.0 - smoothstep(hw + px * 1.0, hw + px * 2.2, d);
	vec3 col = mark.r < 0.25 ? sel_col.rgb : (mark.r < 0.75 ? hover_col.rgb : hostile_col.rgb);
	ALBEDO = mix(ink.rgb, col, line);
	ALPHA = clamp(line + edge * 0.45, 0.0, 1.0) * mark.a * strength;
}
"""
