class_name PilotInput
extends RefCounted
## What a player at a vehicle's controls is doing with them this tick: the
## pedals and the wheel (or the cyclic, collective and pedals; or the engine
## telegraph and the helm), where the sight is laid, and which triggers are
## down.
##
## Every value is kept at the precision it crosses the wire with (`snap`), so
## the player's own computer, working out where his vehicle goes ahead of the
## host's word on it, moves it by exactly what the host will.

const FIRE := 1  # the main armament: the gun, or the machine gun on a vehicle with nothing heavier
const FIRE2 := 2  # the second: the coaxial machine gun, a gunship's rockets
const MISSILE := 4  # a guided missile at whatever the sight is on
const SMOKE := 8  # the smoke dischargers
const BRAKE := 16
const HOVER := 32  # helicopters: hold her still when the stick is let go
const FOLLOW := 64  # aircraft: the nose swings to where the sight looks (the pedals are the sight's)
const AIM := 128  # on foot: the rifle up at his shoulder, looking down its sights
const JUMP := 256  # on foot: up and over what's in front of him
const MELEE := 512  # on foot: the rifle's butt at a man within arm's reach
const LEAN_L := 1024  # on foot: leaning out round a corner to his left
const LEAN_R := 2048  # and to his right

const BYTES := 12

var seq := 0  # which tick's this is (16 bits, wrapping)
var throttle := 0.0  # -1..1: drive / engines / cyclic fore and aft
var steer := 0.0  # -1..1, right is positive: wheel / helm / pedals
var strafe := 0.0  # -1..1, right is positive: cyclic left and right
var lift := 0.0  # -1..1: collective
var aim_yaw := 0.0  # the sight line, in the world
var aim_pitch := 0.0  # above the horizon
var buttons := 0


func has(button: int) -> bool:
	return buttons & button != 0


## Round everything to what `write` sends.
func snap() -> void:
	throttle = _axis(throttle)
	steer = _axis(steer)
	strafe = _axis(strafe)
	lift = _axis(lift)
	aim_yaw = _angle(aim_yaw)
	aim_pitch = _angle(aim_pitch)
	seq &= 0xFFFF


func copy() -> PilotInput:
	var c := PilotInput.new()
	c.seq = seq
	c.throttle = throttle
	c.steer = steer
	c.strafe = strafe
	c.lift = lift
	c.aim_yaw = aim_yaw
	c.aim_pitch = aim_pitch
	c.buttons = buttons
	return c


func write(b: StreamPeerBuffer) -> void:
	b.put_u16(seq & 0xFFFF)
	b.put_8(roundi(clampf(throttle, -1.0, 1.0) * 127.0))
	b.put_8(roundi(clampf(steer, -1.0, 1.0) * 127.0))
	b.put_8(roundi(clampf(strafe, -1.0, 1.0) * 127.0))
	b.put_8(roundi(clampf(lift, -1.0, 1.0) * 127.0))
	b.put_16(roundi(wrapf(aim_yaw, -PI, PI) / PI * 32767.0))
	b.put_16(roundi(clampf(aim_pitch, -PI * 0.5, PI * 0.5) / PI * 32767.0))
	b.put_u16(buttons & 0xFFFF)


static func read(b: StreamPeerBuffer) -> PilotInput:
	var p := PilotInput.new()
	p.seq = b.get_u16()
	p.throttle = b.get_8() / 127.0
	p.steer = b.get_8() / 127.0
	p.strafe = b.get_8() / 127.0
	p.lift = b.get_8() / 127.0
	p.aim_yaw = b.get_16() / 32767.0 * PI
	p.aim_pitch = b.get_16() / 32767.0 * PI
	p.buttons = b.get_u16()
	return p


## Whether tick `a` comes after tick `b`, the count having wrapped or not.
static func newer(a: int, b: int) -> bool:
	return a != b and ((a - b) & 0xFFFF) < 0x8000


static func _axis(v: float) -> float:
	return roundi(clampf(v, -1.0, 1.0) * 127.0) / 127.0


static func _angle(a: float) -> float:
	return roundi(wrapf(a, -PI, PI) / PI * 32767.0) / 32767.0 * PI
