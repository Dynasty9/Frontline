extends UnitTest
## A man at a halt has no step to take, so his fight tick works out neither
## his pace nor his step. A man hesitating, or waiting for his route, still
## does: both count as travelling. And he only looks for water under him again
## if he has moved since he last found dry ground there, or the water has.

const STEP := World.SIMULATION_STEP


## Counts the walking steps he is asked to take, and his looks at the ground.
class Walker extends Soldier:
	var steps := 0
	var looks := 0

	func _on_water_cell() -> bool:
		looks += 1
		return super()

	func _move_tick_work(dt: float, speed: float) -> bool:
		steps += 1
		return super(dt, speed)


func _world() -> World:
	MapDims.N = 64
	MapDims.HALF = 32.0
	MapDims.SIZE = 64.0
	TerrainMap.N = 64
	TerrainMap.H = 32.0
	TerrainMap.DN = 128
	Nav.N = 64
	Nav.H = 32.0
	HNav.C = 16
	HNav.NC = 4
	var w := World.new()
	w.srv = true
	w.has_view = false
	w.settings = {"seed": 3}
	w.rules = Rules.new(w)
	w.rng.seed = 4
	w.time = 50.0
	w.terrain = TerrainMap.new(w)
	w.nav = Nav.new()
	w.nav.terrain = w.terrain
	w.nav.recompute_all()
	return w


func _man(w: World) -> Walker:
	var s := Walker.new()
	s.world = w
	s.eid = 1
	s.hp = 100.0
	s.max_hp = 100.0
	s.think_t = 100.0  # (not due to think in these tests)
	w.add_child(s)
	return s


## His fight tick and the end of his tick, where his body works out what he's doing.
func _tick(man: Walker) -> void:
	man._fight_tick_work(STEP)
	man._posture_sanity(STEP)


func test_only_a_man_with_a_step_to_take_is_walked() -> void:
	var w := _world()
	var man := _man(w)
	_tick(man)
	eq(man.steps, 0, "at a halt: no step worked out")
	eq(man.act, Soldier.Act.IDLE, "and he stands idle")
	man._path_pending = true
	_tick(man)
	eq(man.steps, 1, "waiting for his route he is still travelling")
	check(man.act == Soldier.Act.WALK or man.act == Soldier.Act.RUN, "and shows it")
	man._path_pending = false
	man._hesit_t = STEP * 1.5
	_tick(man)
	eq(man.steps, 2, "a man hesitating gets over it in the walking step")
	check(is_equal_approx(man._hesit_t, STEP * 0.5), "his hesitation runs down")
	eq(man.act, Soldier.Act.IDLE, "he stands while he does")
	_tick(man)
	check(man._hesit_t <= 0.0, "and it is over")
	_tick(man)
	eq(man.steps, 3, "then he is at a halt again")
	w.free()


func test_a_man_watching_his_sector_is_not_at_his_ease() -> void:
	var w := _world()
	var man := _man(w)
	_tick(man)
	check(man.calm_t > 0.0, "nothing to watch: a quiet moment")
	man.idle_act = Soldier.Act.IDLE_SMOKE
	man._sector = Vector3.FORWARD
	_tick(man)
	eq(man.calm_t, 0.0, "a sector to watch: no quiet moment")
	eq(man.idle_act, 0, "and he puts his cigarette out")
	w.free()


class Shallows extends WaterMap:
	func depth_at(_p: Vector3) -> float:
		return 0.4

	func wet_at(p: Vector3) -> bool:
		return (world as World).terrain.base[(world as World).terrain.idx_of(p)] == TerrainMap.SHALLOW


## Nobody takes a knee in water. A man who went into it since the top of his
## tick (made room for another man, say) is seen to stand in it all the same.
func test_a_man_in_water_stands_however_he_got_there() -> void:
	var w := _world()
	w.water = Shallows.new(w)
	var dry := Vector3(-4.5, 0.0, 0.5)
	var wet := Vector3(4.5, 0.0, 0.5)
	w.terrain.base[w.terrain.idx_of(wet)] = TerrainMap.SHALLOW
	var man := _man(w)
	man._sector = Vector3.FORWARD  # (on a war footing: he takes a knee at a halt)
	man.position = dry
	man._alive(STEP)
	man._weapon_tick_work(STEP, false, Soldier.FireMode.NORMAL)
	eq(man.posture, Soldier.Post.CROUCH, "on dry ground he takes a knee")
	man.position = wet
	man._weapon_tick_work(STEP, false, Soldier.FireMode.NORMAL)
	eq(man.posture, Soldier.Post.STAND, "moved into the water since: he stands")
	man._alive(STEP)
	man._weapon_tick_work(STEP, false, Soldier.FireMode.NORMAL)
	eq(man.posture, Soldier.Post.STAND, "in the water from the start: he stands")
	w.free()


## Dry ground stays dry while he stands on it: he looks once, and again when he
## has moved. A bridge that falls opens the river under a man who hasn't.
func test_a_man_looks_at_his_ground_again_only_when_it_may_have_changed() -> void:
	var w := _world()
	w.water = Shallows.new(w)
	var man := _man(w)
	man._sector = Vector3.FORWARD
	man.position = Vector3(-4.5, 0.0, 0.5)
	for i in 5:
		man._alive(STEP)
	eq(man.looks, 1, "standing still he looks once")
	man.position.x += 0.3
	man._weapon_tick_work(STEP, false, Soldier.FireMode.NORMAL)
	eq(man.looks, 2, "a step further he looks again")
	man._alive(STEP)
	eq(man.looks, 2, "and not again at the top of his next tick")
	eq(man.posture, Soldier.Post.CROUCH, "he is down on a knee")
	w.terrain.base[w.terrain.idx_of(man.position)] = TerrainMap.SHALLOW
	w.water.version += 1
	man._alive(STEP)
	check(man.looks > 2, "the water changed: he looks though he hasn't moved")
	eq(man.posture, Soldier.Post.STAND, "and stands in it")
	w.free()


## His weapon tick asks how much fire pins him only once enough has come his
## way to pin the most easily pinned man there is.
func test_nobody_is_pinned_below_the_fire_that_pins_nobody() -> void:
	var lowest: float = Squad.PIN_BY_MORALE.min() + Veterancy.pin_bonus(0) - 8.0
	check(Soldier.PINS_NOBODY < lowest, "the shakiest, most careful man is pinned by more than that")


## The walking half of his "act" asks for his pace knowing he isn't crawling.
func test_an_upright_mans_pace_is_the_same_either_way() -> void:
	var w := _world()
	var man := _man(w)
	for mode in 3:
		man.move_mode = mode
		for post: Soldier.Post in [Soldier.Post.STAND, Soldier.Post.CROUCH]:
			man.posture = post
			for breath: float in [1.0, 0.2]:
				man.body.stamina = breath
				check(not man._crawling(), "he is on his feet")
				eq(man._speed(true), man._speed(), "his pace")
	w.free()
