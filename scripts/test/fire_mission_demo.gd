class_name FireMissionDemo
extends Node
## The firemission scenario's commander: aims three fire missions through
## the player's own controls, cursor and all, so a recording shows what a
## player sees doing it - the 155 battery behind the lines laid open over
## the men in the field (the longest flight, so it goes first), the howitzer
## converged on the bunker, then the mortar pit's linear sheaf dragged
## along the enemy trench.

var world: World
var pit: Structure
var how: Vehicle
var field: Squad
var _step := 0
var _from := Vector3.ZERO
var _to := Vector3.ZERO
var _t0 := 0.0
var _dur := 1.0

## What the commander aims at.
const TRENCH_A := Vector3(-24, 0, -88)
const TRENCH_B := Vector3(24, 0, -88)
const BUNKER := Vector3(8, 0, -112)
const FIELD := Vector3(-49, 0, -68)


func setup(w: World, p: Structure, h: Vehicle, f: Squad) -> void:
	world = w
	pit = p
	how = h
	field = f


func _glide(a: Vector3, b: Vector3, dur: float) -> void:
	_from = a
	_to = b
	_t0 = world.time
	_dur = dur


func _press(down: bool) -> void:
	var inp := world.input
	var ev := InputEventMouseButton.new()
	ev.button_index = MOUSE_BUTTON_LEFT
	ev.pressed = down
	ev.position = inp.debug_mouse
	inp._unhandled_input(ev)


## With nobody to watch (a headless run, a test), the same three missions as
## orders, at the moments a commander's clicks would send them.
func _orders_only() -> void:
	var t := world.time
	if _step == 0 and t >= 1.0:
		world.rules._launch("artillery", 0, FIELD, Vector3(0, 0, -1), 0, {"sheaf": FireMission.AREA})
		_step = 2
	elif _step == 2 and t >= 2.3:
		how.fire_queue.append(FireMission.queue(world.combat.next_mission(), "howitzer", BUNKER, "he", {"sheaf": FireMission.POINT}))
		how.arty_t = minf(how.arty_t, world.time)
		_step = 5
	elif _step == 5 and t >= 3.7:
		pit.queue_fire(TRENCH_A, "he", 0, {"sheaf": FireMission.LINE, "to": TRENCH_B})
		_step = 8


func _physics_process(_dt: float) -> void:
	var inp := world.input
	if inp == null or world.cam == null or world.cam.cam == null:
		_orders_only()
		return
	var t := world.time
	var k := clampf((t - _t0) / maxf(_dur, 0.01), 0.0, 1.0)
	var g := _from.lerp(_to, k * k * (3.0 - 2.0 * k))
	g.y = world.ground_y(g)
	if _step > 0 and not world.cam.cam.is_position_behind(g):
		inp.debug_mouse = world.cam.cam.unproject_position(g)
	match _step:
		0:
			if t >= 0.2:
				# the 155s behind the lines first, open over the men in the
				# field: theirs is the longest flight
				inp.cancel_modes()
				inp.ability = "support:artillery"
				_glide(Vector3(10, 0, -40), FIELD, 0.7)
				_step = 1
		1:
			if t >= 1.0:
				world.rules._launch("artillery", 0, FIELD, Vector3(0, 0, -1), 0, inp.battery_lay())
				inp.cancel_modes()
				_step = 2
		2:
			if t >= 1.5:
				# the howitzer: every round on the bunker
				inp.sel_vehicles = [how.eid]
				inp.ability = "arty_he"
				_glide(FIELD, BUNKER, 0.7)
				_step = 3
		3:
			if t >= 2.3:
				_press(true)
				_press(false)
				_step = 4
		4:
			if t >= 2.5:
				# the mortar pit: dragged along the trench
				inp.sel_vehicles = []
				inp.sel_structure = pit.eid
				inp.ability = "pit_he"
				_glide(BUNKER, TRENCH_A, 0.6)
				_step = 5
		5:
			if t >= 3.2:
				_press(true)
				_glide(TRENCH_A, TRENCH_B, 0.9)
				_step = 6
		6:
			if t >= 4.2:
				_press(false)
				_step = 7
		7:
			if t >= 4.6:
				inp.cancel_modes()
				inp.sel_structure = 0
				inp.debug_mouse = Vector2(-1, -1)
				_step = 8
