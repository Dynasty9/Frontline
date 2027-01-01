class_name PumpGun
extends RefCounted
## The pump shotgun in the player's hands (`CommanderHands`), and all that he
## does with it: hauls the pump back after every shot, throws the empty shell
## out and slams the pump home on the next; and loads it a shell at a time, the
## gun rolled over to show the gate under it and his thumb pushing each one up
## the tube (`ShellLoad` says what comes when). Shot dry, he drops one straight
## in at the open port first and slams the pump on that.

## What can be heard of it, as it happens: "pump_back", "pump_home", "shell_in"
## (up the tube), "shell_drop" (in at the port).
signal sounded(what: String)

const TUBE := ViewmodelRifle.SHOTGUN_TUBE
## The gun rolled over to load it, off where he holds it: [how far it's moved,
## how it's turned]. Then the same tipped the other way, its port up.
const ROLLED := [Vector3(-0.11, 0.17, 0.02), Vector3(0.38, 0.0, -1.8)]
const PORT_UP := [Vector3(-0.09, 0.15, -0.06), Vector3(0.25, 0.2, 1.5)]
const POUCH := Vector3(-0.2, -0.4, -0.3)  # (in front of his eyes)
## How far round a shell his hand is as it goes in at the gate, to come at it
## from below and his left with the gun on its back.
const GATE_ABOUT := 0.75
const OVER_ABOUT := -2.0  # and as he drops one in over the top
const OUT := 0.036  # how far its nose sticks out of his fingers, more than he'd hold it at rest (m)
const TIPPED := 0.55  # and how its nose is tipped up into it (rad)
## When in its step a shell has gone in, and lets go of his hand on the way.
const PUSHED := 0.68
const LET_GO := 0.57
const DROPPED := 0.52
## And when the pump is slammed home on the one dropped in at the port.
const SLAM_FROM := 0.80
const SLAM := 0.87

var hands: CommanderHands
var pump: Node3D
var shell: Node3D
var lifter: Node3D
var load_now := ShellLoad.new()
var back := 0.0  # how far back the pump is (0 to 1)
var held_open := false  # it stays back: that was the last one
var rolled := 0.0  # how far over the gun is, to its gate
var port_up := 0.0  # and to its port
var _haul := 0.0  # how far he's turned the gun to work the pump
var _count := 0  # shells since he began: no two go in alike
var _last_u := 0.0
var _clock := 0.0
var _out := true  # the empty of the last shot has been thrown out
var _racked := false  # (this stroke) it's only to make it ready
var _home := true  # and the pump has gone home on the next
var _gone_in := false  # (this step) the shell is in
var _slammed := false
var _lift := 0.0
var _hold: FirstPersonArms.Hold  # how his hand holds a shell
var _grasp: Transform3D  # and where it is from the shell's middle
var _open: FirstPersonArms.Hold


func _init(of: CommanderHands, parts: Dictionary[String, Node3D], slugs: bool) -> void:
	hands = of
	pump = parts["pump"]
	lifter = parts["lifter"]
	shell = parts["slug" if slugs else "shell"]
	parts["shell" if slugs else "slug"].queue_free()
	shell.visible = false
	_hold = FirstPersonArms.hold("shell")
	_grasp = _hold.at.translated(Vector3(0.0, 0.0, OUT))
	_open = FirstPersonArms.hold("open")


func busy() -> bool:
	return load_now.step != ShellLoad.Step.NONE


## A round has gone. `last`: there's no other to slam the pump home on.
func fired() -> void:
	_out = false
	_home = false


## He works it with a shell in it already: back and home, and nothing thrown out.
func rack() -> void:
	_out = true
	_home = false
	_racked = true
	hands.worked()


## How the gun is turned and moved for what he's doing with it, this frame.
func turn(dt: float, aim: float) -> Array:
	var step := load_now.step
	var u := load_now.u
	var over := 0.0
	var up := 0.0
	match step:
		ShellLoad.Step.RAISE:
			over = smoothstep(0.0, 1.0, u)
		ShellLoad.Step.SHELL:
			over = 1.0
		ShellLoad.Step.LOWER:
			over = 1.0 - smoothstep(0.1, 1.0, u)
		ShellLoad.Step.PORT:
			up = smoothstep(0.0, 0.3, u) * (1.0 - smoothstep(0.64, 0.86, u))
	# (never in a jump, whatever the host has just said)
	rolled = move_toward(rolled, over, dt / 0.16)
	port_up = move_toward(port_up, up, dt / 0.2)
	var at: Vector3 = ROLLED[0] * rolled + PORT_UP[0] * port_up
	var rot: Vector3 = ROLLED[1] * rolled + PORT_UP[1] * port_up
	if step == ShellLoad.Step.SHELL:
		# (the gun gives a little to each one, and comes back to meet the next)
		var push := sin(clampf((u - 0.36) / 0.45, 0.0, 1.0) * PI)
		at += Vector3(0.006, 0.016, -0.016) * push
		rot += Vector3(0.07, 0.0, 0.07 + 0.03 * _differs(1)) * push
		# (and while his hand is away for the next it sags, and he hitches it up again)
		var sag := pow(0.5 + 0.5 * cos(u * TAU), 1.5)
		at += Vector3(0.008 * _differs(6), -0.02, 0.012) * sag
		rot += Vector3(-0.075, 0.04 + 0.03 * _differs(7), 0.09) * sag
	# (it's a weight held up in one hand: never still)
	_clock += dt
	at += Vector3(sin(_clock * 2.9), sin(_clock * 4.3) - 0.6, 0.0) * 0.0045 * rolled
	rot += Vector3(sin(_clock * 3.7) * 0.016, sin(_clock * 2.3) * 0.02, sin(_clock * 3.1) * 0.03) * rolled
	# the pump: he tips the gun over across him, so the stroke is seen from the
	# side of it and not end on, and his whole left side goes into it
	var hauling := back > 0.0 or not _home
	_haul += ((1.0 if hauling and not busy() else 0.0) - _haul) * (1.0 - exp(-dt * (17.0 if hauling else 10.0)))
	# (at the sights only a little: he keeps his eye on the man)
	var across := _haul * (1.0 - aim * 0.7)
	at += Vector3(-0.035, 0.08, -0.03) * across + Vector3(0.012, -0.022, 0.03) * back
	rot += Vector3(0.05, 0.52, 0.2) * across + Vector3(-0.1, 0.07, 0.07) * back
	return [at, rot]


## A number between -1 and 1 for this shell, another for each `way` it differs.
func _differs(way: int) -> float:
	return sin(float(_count) * 2.4 + float(way) * 1.7)


## Its works, and his other hand on them.
func work(dt: float, since: float, empty: bool) -> void:
	_pump(since, empty)
	pump.position.z = back * ViewmodelRifle.PUMP_BACK
	_load(dt)


func _pump(since: float, empty: bool) -> void:
	var at := ViewmodelRifle.pump_at(since)
	if _racked and at > 0.0:
		_racked = false
		sounded.emit("pump_back")
		hands.jolt(Vector3(0.75, -0.55, 0.7))
	if not _out and at > 0.0:
		if back <= 0.0:
			sounded.emit("pump_back")
			hands.jolt(Vector3(0.75, -0.55, 0.7))
		if at > 0.75 or since > ViewmodelRifle.PUMP_OPEN:
			_out = true
			hands.throw_case()
	if since > ViewmodelRifle.PUMP_OPEN and empty and not _home:
		held_open = true
		_home = true
	if held_open:
		if load_now.step == ShellLoad.Step.PORT:
			at = 1.0 - pow(clampf((load_now.u - SLAM_FROM) / (SLAM - SLAM_FROM), 0.0, 1.0), 1.7)
			if load_now.u >= SLAM:
				held_open = false
				_slam()
		elif empty or since < ViewmodelRifle.PUMP_OPEN:
			at = 1.0
		else:
			held_open = false  # (he has one in it, and nobody saw it go in)
	elif not _home and since >= ViewmodelRifle.PUMP_HOME:
		_home = true
		_slam()
	back = at


func _slam() -> void:
	sounded.emit("pump_home")
	hands.jolt(Vector3(-1.5, 0.35, -1.4))


## Where the hand on the pump is.
func _on_pump() -> Transform3D:
	return hands.holds.at.translated(Vector3(0.0, 0.0, back * ViewmodelRifle.PUMP_BACK))


## Where his hand is round a shell that's at `at`, its nose tipped up by
## `tip`, the hand turned about it by `about` and swung round by `swung`.
func _round_shell(at: Vector3, tip := 0.0, about := 0.0, swung := 0.0) -> Transform3D:
	return Transform3D(Basis.from_euler(Vector3(tip, swung, 0.0)) * Basis(Vector3.BACK, about), at) * _grasp


## His hand down at his pouches with the next shell: below him and to his left,
## however the gun is turned.
func _pouch(tip: float, about: float) -> Transform3D:
	return _round_shell(hands.gun.transform.affine_inverse() * POUCH, tip, about)


func _load(dt: float) -> void:
	var step := load_now.step
	var u := load_now.u
	var arm := hands.support
	var on := _on_pump()
	_lift = move_toward(_lift, 0.0, dt / 0.07)
	shell.visible = false
	if step == ShellLoad.Step.NONE:
		arm.take(hands.holds)
		arm.transform = on
		_gone_in = false
		_slammed = false
	elif step == ShellLoad.Step.PORT:
		_at_port(arm, on, u)
	else:
		_at_gate(arm, on, step, u)
	lifter.position.y = 0.007 * _lift


## Up from his pouches, in at the gate and away for the next.
func _at_gate(arm: FirstPersonArms, on: Transform3D, step: ShellLoad.Step, u: float) -> void:
	var pouch := _pouch(0.5, GATE_ABOUT)
	if step == ShellLoad.Step.RAISE:
		_gone_in = false
		_go(arm, [[0.0, on, hands.holds, 0.0], [0.22, on.translated(Vector3(-0.03, -0.05, 0.02)), hands.holds, 0.7], [1.0, pouch, _hold, 0.0]], u)
		return
	if step == ShellLoad.Step.LOWER:
		_go(arm, [[0.0, pouch, _hold, 0.3], [0.7, on.translated(Vector3(-0.03, -0.05, 0.02)), hands.holds, 0.7], [1.0, on, hands.holds, 0.0]], u)
		return
	if u < _last_u:
		_count += 1
	_last_u = u
	var mouth := Vector3(0.004 * _differs(2), -0.022 + 0.006 * _differs(3), -0.045)
	var gate := Vector3(0.0, 0.03, -0.092)
	var about := GATE_ABOUT + 0.14 * _differs(4)
	var there := _round_shell(gate, TIPPED, about)
	_go(arm, [
		[0.0, pouch, _hold, 0.0],
		[0.40, _round_shell(mouth, TIPPED + 0.25 + 0.1 * _differs(5), about), _hold, 0.0],
		[LET_GO, there, _hold, 0.0],
		[PUSHED, there.translated(Vector3(0.0, -0.004, -0.045)), _hold, 0.12],
		[0.79, there.translated(Vector3(-0.02, -0.05, -0.01)), _hold, 0.35],
		[1.0, pouch, _hold, 0.0],
	], u)
	if u < LET_GO:
		_gone_in = false
		_carry(arm)
	elif u < PUSHED:
		# his thumb sends it on up the tube
		var on_way := (u - LET_GO) / (PUSHED - LET_GO)
		shell.visible = true
		shell.transform = Transform3D(Basis(Vector3.RIGHT, TIPPED * (1.0 - on_way)), gate.lerp(Vector3(0.0, TUBE, -0.165), on_way))
	elif u > 0.9:
		_carry(arm)  # (the next one, from the pouch)
	if u >= PUSHED and not _gone_in:
		_gone_in = true
		sounded.emit("shell_in")
		hands.jolt(Vector3(-0.35, 0.45, 0.25))
	if u > LET_GO - 0.08 and u < PUSHED:
		_lift = 1.0


## Over an open action: across the top of the gun and in at the port, and back to the pump.
func _at_port(arm: FirstPersonArms, on: Transform3D, u: float) -> void:
	var pouch := _pouch(0.4, 0.0)
	var port := ViewmodelRifle.SHOTGUN_PORT
	# (the gun's on its left side, its port turned up to his eyes: he comes at it
	# from his left and takes his hand away the same side, so the shell is seen
	# going in and lying there)
	var above := _round_shell(port + Vector3(-0.03, 0.09, 0.05), -0.2, OVER_ABOUT * 0.8)
	var over := _round_shell(port + Vector3(0.026, 0.018, 0.0), 0.0, OVER_ABOUT)
	_go(arm, [
		[0.0, on, hands.holds, 0.0],
		[0.07, on.translated(Vector3(-0.03, -0.05, 0.02)), hands.holds, 0.7],
		[0.24, pouch, _hold, 0.0],
		[0.40, above, _hold, 0.0],
		[DROPPED, over, _hold, 0.0],
		[0.59, over.translated(Vector3(-0.005, 0.10, -0.03)), _hold, 0.6],
		[0.72, on.translated(Vector3(-0.03, 0.03, 0.0)), hands.holds, 0.6],
		[SLAM_FROM - 0.02, on, hands.holds, 0.0],
		[1.0, on, hands.holds, 0.0],
	], u)
	if u > 0.18 and u < DROPPED:
		_gone_in = false
		_carry(arm)
	elif u >= DROPPED and u < 0.66:
		# it rolls off his fingers and in
		var fall := smoothstep(DROPPED, 0.6, u)
		shell.visible = true
		var lies := Vector3(0.004, port.y - 0.004, port.z)
		shell.transform = Transform3D(Basis(Vector3.BACK, OVER_ABOUT * (1.0 - fall)), (port + Vector3(0.026, 0.018, 0.0)).lerp(lies, fall))
	elif u >= 0.66 and back > 0.05:
		shell.visible = true
		shell.transform = Transform3D(Basis.IDENTITY, Vector3(0.004, port.y - 0.004, port.z))
	if u >= 0.6 and not _gone_in:
		_gone_in = true
		sounded.emit("shell_drop")
		hands.jolt(Vector3(0.0, -0.2, 0.15))


func _carry(arm: FirstPersonArms) -> void:
	shell.visible = true
	shell.transform = arm.transform * _grasp.affine_inverse()


## His hand `u` of the way along `way`: [when, where it is, how its fingers
## are, how far they're opened].
func _go(arm: FirstPersonArms, way: Array, u: float) -> void:
	var i := 1
	while i < way.size() - 1 and u > float(way[i][0]):
		i += 1
	var from: Array = way[i - 1]
	var to: Array = way[i]
	var k := smoothstep(float(from[0]), float(to[0]), u)
	arm.transform = CommanderHands.between(from[1], to[1], k)
	var fingers: FirstPersonArms.Hold = from[2]
	if from[2] != to[2]:
		fingers = fingers.toward(to[2], k)
	arm.bend(fingers.toward(_open, lerpf(from[3], to[3], k)))
