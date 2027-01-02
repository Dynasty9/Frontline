class_name LadderHands
extends Node3D
## The player's own hands on a ladder, his weapon slung: hand over hand, each
## fist round a rung that's really there, let go of as he hauls himself past it
## and reaching for the one above. The rungs say where his hands are and his
## eyes go by them, so they're still on the steel whatever way he looks.
##
## Built at full size and drawn small and near, as CommanderHands is. View only.

signal grabbed  # a hand has closed on the next rung

const ABOVE := 0.42  # how far over his eyes he reaches for the next one (m)
const STRIDE := 0.9  # about how far up each hand goes at a time (m)
const HELD := 0.68  # how much of that it spends on its rung
const SPREAD := 0.115  # each hand this far out from the middle (m)
const CLEAR := 0.085  # and brought this far off the ladder on its way
## Where his elbows are from his eyes: [out to the side, up, back from the rungs].
const ELBOW := Vector3(0.3, -0.42, -0.04)
const ELBOWS_IN := 0.24  # his fists turned in a little on the rung, so that his elbows come in with them (rad)
const NEAR_BY := 1.25  # his hands start up for it this far off (m),
const REACH := 0.55  # and are on it this near: one held out further was a sleeve with no man in it
const RISES := 0.32  # his hands come up from his sides and close on it (s)
const FROM := Vector3(0.24, -0.62, -0.16)  # from there, off his eyes
const ELBOW_HELD := 0.694  # how far over its elbow is in the hold "bar", its bar turned level (rad)

var dressed := false
var much := 0.0  # 0 off the ladder .. 1 both hands on it
var _arms: Array[FirstPersonArms] = []
var _holds: Array[FirstPersonArms.Hold] = []
var _open: Array[FirstPersonArms.Hold] = []
var _on := [-1000, -1000]  # the rung each hand was last on


static func make(team: int, look: SkinnedRifleman = null) -> LadderHands:
	var h := LadderHands.new()
	h.name = "LadderHands"
	h.scale = Vector3.ONE * CommanderHands.SCALE
	h.dressed = look != null
	for left: bool in [false, true]:
		var arm := FirstPersonArms.make("tactical" if team == 0 else "work", left, look)
		h.add_child(arm)
		h._arms.append(arm)
		var fist := FirstPersonArms.hold("bar")
		var flat := FirstPersonArms.hold("open")  # (the left hand's)
		h._holds.append(fist.mirrored() if left else fist)
		h._open.append(flat if left else flat.mirrored())
	NearLight.take(h)
	h.visible = false
	return h


func dress(look: SkinnedRifleman) -> void:
	dressed = true
	for arm in _arms:
		arm.dress(look)


## Which rung a hand is on, and how far it has gone to the next (0 to 1):
## `eye` how many rungs up his eyes are, `apart` the metres between rungs,
## `hand` 0 his right, 1 his left, of `count` rungs.
static func rung_of(eye: float, apart: float, hand: int, count: int) -> Array:
	var each := maxi(2, roundi(STRIDE / apart))
	@warning_ignore("integer_division")
	var off := hand * (each / 2)
	var q := (eye + ABOVE / apart - off) / each
	var on := floori(q) * each + off
	var going := smoothstep(HELD, 1.0, q - floorf(q))
	return [clampi(on, 0, count - 1), clampi(on + each, 0, count - 1), going]


## This frame, `dt` on. `first`: the lowest rung's middle in the world, its x
## along the rung to his right as he faces it and its z out towards him;
## `next`: from each rung to the one above; `count` of them; `cam` his eyes.
## Null-size `count` 0: he's off it.
func pose(dt: float, cam: Transform3D, first := Transform3D.IDENTITY, next := Vector3.UP, count := 0) -> void:
	var off := (first.affine_inverse() * cam.origin).z if count > 0 else INF
	var there := count > 0 and (much > 0.0 or off < NEAR_BY)
	much = move_toward(much, 1.0, dt / RISES) if there else 0.0
	visible = there
	if not visible:
		_on = [-1000, -1000]
		return
	var to_view := cam.affine_inverse()
	var eye := first.affine_inverse() * cam.origin
	var step := first.basis.inverse() * next
	var apart := next.length()
	var up := eye.y / step.y
	for i in 2:
		var side := 1.0 if i == 0 else -1.0
		var now := rung_of(up, apart, i, count)
		var from: int = now[0]
		var to: int = now[1]
		var going: float = now[2] if from != to else 0.0
		var at := step * lerpf(from, to, going)
		var loose := sin(going * PI)
		# (no two grips in quite the same place)
		var rung := to if going > 0.5 else from
		at += Vector3(side * SPREAD + sin(rung * 2.4 + i) * 0.014, 0.0, CLEAR * loose)
		# his forearm goes down to where his elbow is, whatever height the rung's at
		var elbow := eye + ELBOW * Vector3(side, 1.0, 1.0) - at
		var tip := ELBOW_HELD - atan2(elbow.y, maxf(elbow.z, 0.06))
		var bar := Transform3D(Basis(Vector3.UP, -side * ELBOWS_IN) * Basis(Vector3.RIGHT, tip) * Basis(Vector3.BACK, side * PI * 0.5), at)
		var on_it := to_view * first * bar * _holds[i].at
		# (up from his side and open, as he takes hold of the first, the one hand before the other)
		var got := smoothstep(0.0, 1.0, clampf(much * 1.3 - 0.3 * i, 0.0, 1.0)) * (1.0 - smoothstep(REACH, NEAR_BY, off))
		if got < 1.0:
			on_it.origin += (FROM * Vector3(side, 1.0, 1.0) - on_it * FirstPersonArms.PALM) * (1.0 - got)
			loose = maxf(loose, 1.0 - got * got)
		_arms[i].transform = on_it
		_arms[i].bend(_holds[i].toward(_open[i], loose * 0.75))
		if going <= 0.0 and _on[i] != from:
			if _on[i] > -1000:
				grabbed.emit()
			_on[i] = from
