class_name Entity
extends Node3D
## Base for everything the server replicates. The server simulates in sim();
## clients receive props on spawn and compact state in snapshots.

var world: World
var eid := 0
var team := -1:
	set(value):
		var was := team
		team = value
		if self is Soldier:
			if value != was:
				Soldier.lineup_rev += 1
			(self as Soldier).body.team = value  # (his row: the spatial hash reads it)
		if world != null and self is Structure:
			world.refresh_owned_structure(self)
var owner_peer := 0
var hp := 100.0:
	set(value):
		hp = value
		if self is Soldier:
			(self as Soldier).body.hp = value  # (his row: his snapshot record is written from it)
var max_hp := 100.0:
	set(value):
		max_hp = value
		if self is Soldier:
			(self as Soldier).body.max_hp = value
var srv := false
## Ever reported to a squad as a contact (Squad.report): its going is counted
## (World.contacts_gone), so squads know to look for it.
var reported := false
var gone := false:
	set(value):
		gone = value
		if self is Soldier:
			(self as Soldier).body.gone = value  # (his row: his squad's middle leaves him out)
		if value and reported and world != null:
			world.contacts_gone += 1  # (the squads that know of it look again)
var vis_mask := 0:
	set(value):
		vis_mask = value
		if self is Soldier:
			(self as Soldier).body.vis_mask = value
var seen_mask := 0
var net_dirty := true:
	set(value):
		net_dirty = value
		if value and world != null and self is Structure:
			world.mark_static_dirty(self)
var net_pos := Vector3.ZERO:
	set(value):
		net_pos = value
		if self is Soldier:
			(self as Soldier).body.set_net_pos(value)  # (his row: his frame is run from it, SoldierBody.view_men)
var net_yaw := 0.0:
	set(value):
		net_yaw = value
		if self is Soldier:
			(self as Soldier).body.set_net_yaw(value)
var net_init := false:
	set(value):
		net_init = value
		if self is Soldier:
			(self as Soldier).body.set_net_known(value)
var selected := false:
	set(value):
		selected = value
		if self is Soldier:  # (the minimap reads a man's from his row)
			(self as Soldier).body.selected = value
var hit_by: Array = []  # (server) the last enemy to hurt it: [owner, team, unit, soldier eid] (see BattleStats)


func _ready() -> void:
	# Entity frame callbacks only draw; authority advances them through sim().
	if world != null and not world.has_view:
		set_process(false)


## Camera markers are local presentation. Only an inspected or filmed object builds them.
var _camera_mounts: Dictionary[StringName, Marker3D] = {}

func camera_mounts() -> Dictionary[StringName, Marker3D]:
	if _camera_mounts.is_empty():
		_build_camera_mounts()
	return _camera_mounts

func _build_camera_mounts() -> void:
	_add_exterior_cameras(self, Vector3(0.8, 1.8, 0.8))

func _add_exterior_cameras(body: Node3D, size: Vector3) -> void:
	var span := maxf(size.x, maxf(size.y, size.z))
	var centre := Vector3.UP * size.y * 0.53
	_camera_mount(&"Behind", body, centre + Vector3(span * 0.54, span * 0.45, span * 1.65), centre)
	_camera_mount(&"Aerial", body, centre + Vector3(0, span * 2.6, span * 0.7), centre)

func _camera_mount(label: StringName, parent: Node3D, eye: Vector3, subject: Vector3, level_horizon := false) -> void:
	var mount := Marker3D.new()
	mount.name = label
	mount.transform = Transform3D(Basis.looking_at(eye.direction_to(subject)), eye)
	if level_horizon:
		mount.set_meta(&"level_horizon", true)
	parent.add_child(mount)
	_camera_mounts[label] = mount


func ekind() -> String:
	return ""


func apply_props(_d: Dictionary) -> void:
	pass


func get_props() -> Dictionary:
	return {}


func on_spawned() -> void:
	pass


func on_despawn() -> void:
	pass


func sim(_dt: float) -> void:
	pass


func write_state(_b: StreamPeerBuffer) -> void:
	pass


func read_state(_b: StreamPeerBuffer) -> void:
	pass


func is_static() -> bool:
	return false


func get_exclude() -> Array:
	return []


func exposed_points() -> Array:
	return [position + Vector3(0, 1.0, 0)]


func center_point() -> Vector3:
	return position + Vector3(0, 1.0, 0)


func hit_factor() -> float:
	return 1.0


func is_hostile_to(t: int) -> bool:
	return team >= 0 and t >= 0 and team != t


func display_name() -> String:
	return ekind()


## True if the local player's team can currently see this entity (fog of war).
func seen_by_local() -> bool:
	var lt := world.view_team
	if lt < 0 or team < 0 or team == lt:
		return true
	return ((vis_mask >> lt) & 1) == 1


func visible_to_team(t: int) -> bool:
	if team == t or team < 0:
		return true
	return ((vis_mask >> t) & 1) == 1


# --- smooth motion on the host -------------------------------------------------------
# Battle updates run at 30 Hz independently of the smaller physics steps.
# The host draws between its last two battle transforms, including physics
# ticks between battle updates. Clients smooth the network stream instead.
var _ip_a := Transform3D.IDENTITY
var _ip_b := Transform3D.IDENTITY
var _ip_moving := false


func ip_capture() -> void:
	if self is Soldier:  # (a man's are kept in his row: SoldierBody.ip_capture_all)
		var me := PackedInt32Array([(self as Soldier).body.slot()])
		SoldierBody.ip_capture_all(me)
		return
	_ip_a = _ip_b
	_ip_b = transform
	if _ip_a.origin.distance_squared_to(_ip_b.origin) > 16.0:
		_ip_a = _ip_b  # a jump (spawn, teleport): no blur across it
	_ip_moving = not _ip_a.is_equal_approx(_ip_b)


## The offset that puts a child model where the unit "is" this frame.
func ip_offset() -> Transform3D:
	if self is Soldier:  # (a man's are kept in his row)
		var body: SoldierBody = (self as Soldier).body
		if not body.ip_moving():
			return Transform3D.IDENTITY
		return body.ip_offset(transform, world.simulation_fraction())
	if not _ip_moving:
		return Transform3D.IDENTITY
	var g := _ip_a.interpolate_with(_ip_b, world.simulation_fraction())
	return transform.affine_inverse() * g


func net_smooth(dt: float, blend := -1.0) -> void:
	if not net_init:
		return
	if blend < 0.0:
		blend = 1.0 - exp(-dt * 14.0)
	var next_pos := net_pos if position.distance_to(net_pos) > 8.0 else position.lerp(net_pos, blend)
	var next_rotation := rotation
	next_rotation.y = lerp_angle(rotation.y, net_yaw, blend)
	# Unchanged transforms still dirty every child model in the scene tree.
	if next_pos != position:
		position = next_pos
	if next_rotation != rotation:
		rotation = next_rotation


static func put_v3(b: StreamPeerBuffer, p: Vector3) -> void:
	b.put_float(p.x)
	b.put_float(p.y)
	b.put_float(p.z)


static func get_v3(b: StreamPeerBuffer) -> Vector3:
	var x := b.get_float()
	var y := b.get_float()
	var z := b.get_float()
	return Vector3(x, y, z)


static func put_ang(b: StreamPeerBuffer, a: float) -> void:
	b.put_u16(int(wrapf(a, 0.0, TAU) / TAU * 65535.0) & 0xFFFF)


static func get_ang(b: StreamPeerBuffer) -> float:
	return float(b.get_u16()) / 65535.0 * TAU
