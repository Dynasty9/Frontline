class_name NervousSystem
extends RefCounted
## What a man's nerves do once he's been badly hit, second by second: how awake
## he is, how well each leg still holds him, how hard his muscles pull, and when
## his hands go to the wound. BodyReflexes asks it what to do with his body.
##
## The order is the body's own. The blow itself moves him first. Within a twentieth
## of a second his spine has let go of the limb that was struck (the withdrawal
## reflex). A tenth after that all of him tightens and ducks (the startle). Only
## then, a fifth of a second and more after the round, does he do anything he
## means to: reach for the wound, step to stay up, put a hand out as he falls.
##
## Only for show: it draws nothing from the battle's dice, and how he goes down
## is worked out from who he is, so every player sees much the same fall.

enum Part {HEAD, CHEST, BELLY, PELVIS, LEFT_ARM, RIGHT_ARM, LEFT_LEG, RIGHT_LEG}

const WITHDRAW := 0.05  # the struck limb lets go (s)
const STARTLE := 0.08  # and all of him tightens
const STARTLE_ENDS := 0.42
const REACT := 0.2  # before he does anything he means to
const KNEES_GO := 0.35  # from standing to legs that won't hold him

## Where a round met him, as [part, share of the hits]. A wound that kills at
## once is likelier to be high in the body than one that only puts him down.
const KILLED := [[Part.HEAD, 0.24], [Part.CHEST, 0.5], [Part.BELLY, 0.16], [Part.PELVIS, 0.1]]
const DOWNED := [[Part.CHEST, 0.24], [Part.BELLY, 0.26], [Part.PELVIS, 0.12], [Part.LEFT_LEG, 0.14], [Part.RIGHT_LEG, 0.14], [Part.LEFT_ARM, 0.05], [Part.RIGHT_ARM, 0.05]]
const HURT := [[Part.CHEST, 0.2], [Part.BELLY, 0.12], [Part.LEFT_LEG, 0.16], [Part.RIGHT_LEG, 0.16], [Part.LEFT_ARM, 0.18], [Part.RIGHT_ARM, 0.18]]

var part := Part.CHEST
var dying := false
var age := 0.0
## How long his legs keep him up before they give, and, if the wound is mortal,
## how long he stays awake (s).
var stands_for := 1.0
var awake_for := 2.0
var seed_f := 0.0  # 0..1, his own
var _faded_at := INF  # when he began to go, if he was only wounded before


## `man`: a number of his own (his entity id), for what differs man to man.
func _init(hit_part: Part, mortal: bool, man: int) -> void:
	part = hit_part
	dying = mortal
	seed_f = float(hash(man * 7919 + hit_part) % 1000) / 1000.0
	match part:
		Part.HEAD:
			stands_for = 0.0
			awake_for = 0.04
		Part.CHEST:
			stands_for = lerpf(0.35, 1.1, seed_f)
			awake_for = lerpf(1.6, 3.4, seed_f)
		Part.BELLY:
			stands_for = lerpf(0.6, 1.4, seed_f)
			awake_for = lerpf(3.0, 5.5, seed_f)
		Part.PELVIS:
			stands_for = 0.12
			awake_for = lerpf(2.5, 4.5, seed_f)
		Part.LEFT_LEG, Part.RIGHT_LEG:
			stands_for = lerpf(0.4, 0.9, seed_f)
			awake_for = lerpf(3.5, 6.0, seed_f)
		_:
			stands_for = lerpf(0.8, 1.6, seed_f)
			awake_for = lerpf(3.5, 6.0, seed_f)


## Which part a round met, by `dice` (0..1) against one of the tables above.
static func pick(table: Array, dice: float) -> Part:
	for row: Array in table:
		dice -= float(row[1])
		if dice <= 0.0:
			return row[0]
	return table[-1][0]


## The same man, hit the same number of times, is hit in the same place on
## every player's screen.
static func roll(man: int, hits: int) -> float:
	return float(hash(man * 31 + hits * 1009) % 997) / 997.0


## The wounded man has died: he goes from here.
func expire() -> void:
	if not dying:
		dying = true
		_faded_at = age
		awake_for = lerpf(0.6, 1.8, seed_f)


## How much of him is still there: 1 wide awake, 0 gone. A wounded man is dulled
## by shock, no more.
func awake() -> float:
	if not dying:
		return lerpf(1.0, 0.7, smoothstep(2.0, 8.0, age))
	var t := age - (_faded_at if _faded_at != INF else 0.0)
	return (1.0 if _faded_at == INF else 0.7) * (1.0 - smoothstep(awake_for * 0.35, awake_for, t))


## The startle: everything tight at once, a moment after the blow.
func startle() -> float:
	if part == Part.HEAD:
		return 0.0
	return smoothstep(STARTLE, STARTLE + 0.06, age) * (1.0 - smoothstep(STARTLE + 0.1, STARTLE_ENDS, age))


## How well a leg (0 the left, 1 the right) holds him, 0..1.
func leg(side: int) -> float:
	var holds := minf(1.0, awake() * 1.6) * (1.0 - smoothstep(stands_for, stands_for + KNEES_GO, age))
	if part == (Part.LEFT_LEG if side == 0 else Part.RIGHT_LEG):
		holds *= lerpf(1.0, 0.12, smoothstep(WITHDRAW * 0.5, WITHDRAW + 0.08, age))
	return holds


## How hard his muscles hold the pose they're after, 0 limp.
func tone() -> float:
	return awake() * (1.0 + startle() * 0.8)


## How far a hand has answered him (0 not yet): `late` is how much longer than
## the quickest thing he can mean to do.
func will(late := 0.0) -> float:
	return smoothstep(REACT + late, REACT + late + 0.18, age) * awake()


## Whether an arm (0 the left, 1 the right) is the one that was hit.
func arm_hit(side: int) -> bool:
	return part == (Part.LEFT_ARM if side == 0 else Part.RIGHT_ARM)
