extends UnitTest
## A man walking with little fire about and no cover to get to is upright
## whatever else is going on, and unless he's at a walk with something to fire
## at, that is all his weapon tick works out. Anyone else is asked the rest.

const STEP := World.SIMULATION_STEP


## Counts the rounds he fires, and how often he is asked his pace.
class Walker extends Soldier:
	var shots := 0
	var paces := 0

	func _speed(upright := false) -> float:
		paces += 1
		return super(upright)

	func _prone_clear_at(_at: Vector3) -> bool:
		return true

	func _has_los_now(_e: Entity) -> bool:
		return true

	func _shoot(_aim_pt: Vector3, _aim_ent: Entity, _moving: bool, _cover_fire: bool, _steady := 1.0, _aimed := false) -> void:
		shots += 1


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


## A rifleman with twenty metres of open ground to walk.
func _man(w: World, kind := MoveGoal.SLOT) -> Walker:
	var s := Walker.new()
	s.world = w
	s.eid = 1
	s.hp = 100.0
	s.max_hp = 100.0
	s.think_t = 100.0  # (not due to think in these tests)
	s.wdef = {"name": "Rifle", "range": 100.0, "mag": 30, "ammo": 300, "interval": 0.1}
	s.mag = 30
	w.add_child(s)
	s.path = PackedVector3Array([Vector3(20.0, 0.0, 0.0)])
	s.goal = Vector3(20.0, 0.0, 0.0)
	s.goal_kind = kind
	return s


func test_a_man_walking_gets_up_and_shows_his_pace() -> void:
	var w := _world()
	var man := _man(w)
	man.posture = Soldier.Post.PRONE
	man.peek_up = true
	man.blind = true
	man.fire_t = 1.0
	man._prone_back_speed = 0.5
	man._fight_tick_work(STEP)
	eq(man.posture, Soldier.Post.STAND, "he's up on his feet")
	check(not man.peek_up and not man.blind, "and done looking over his wall")
	eq(man._prone_back_speed, 0.0, "and done edging back to lie down")
	check(is_equal_approx(man.fire_t, 1.0 - STEP), "his next round comes due meanwhile")
	eq(man.act, Soldier.Act.RUN, "at a jog")
	man.paces = 0
	man._fight_tick_work(STEP)
	eq(man.paces, 1, "his pace is worked out once for the step and how he looks")
	man.set_pace(0.7)
	man._fight_tick_work(STEP)
	eq(man.act, Soldier.Act.WALK, "held back by the squad he walks")
	w.free()


func test_a_man_crouched_at_the_top_of_his_tick_is_shown_at_his_new_pace() -> void:
	var w := _world()
	var man := _man(w)
	man.posture = Soldier.Post.CROUCH  # (2.7 m/s bent double: a walk)
	man._fight_tick_work(STEP)
	eq(man.posture, Soldier.Post.STAND, "he straightens up")
	eq(man.act, Soldier.Act.RUN, "and is shown at the pace of a man upright")
	w.free()


func test_he_crawls_or_ducks_where_he_should() -> void:
	var w := _world()
	var man := _man(w)
	man.suppression = 30.0
	man._fight_tick_work(STEP)
	eq(man.posture, Soldier.Post.CROUCH, "rounds about: bent double")
	man.suppression = 0.0
	man.stance = Soldier.Stance.PRONE
	eq(man._speed(), Soldier.CRAWL_SPEED, "told to stay down: he crawls")
	man._fight_tick_work(STEP)
	eq(man.act, Soldier.Act.CRAWL, "and shows it")
	man.stance = Soldier.Stance.AUTO
	man.goal_kind = MoveGoal.COVER
	man.goal = man.position + Vector3(2.0, 0.0, 0.0)
	man.path = PackedVector3Array([man.goal])
	man.suppression = 80.0
	eq(man._speed(), Soldier.CRAWL_SPEED, "the last metres to cover under heavy fire: on his belly")
	man._fight_tick_work(STEP)
	eq(man.act, Soldier.Act.CRAWL, "and shows that")
	w.free()


func test_he_fires_at_a_walk_and_not_at_a_run() -> void:
	var w := _world()
	var foe := _man(w)
	foe.eid = 2
	foe.position = Vector3(0.0, 0.0, 10.0)
	var man := _man(w)
	man._weapon_tick_work(STEP, true, Soldier.FireMode.NORMAL)
	eq(man.shots, 0, "nothing to fire at")
	man.target = foe
	man._weapon_tick_work(STEP, true, Soldier.FireMode.NORMAL)
	eq(man.shots, 1, "at a walk he fires at the man in his sights")
	man.reload_t = 1.0
	man._weapon_tick_work(STEP, true, Soldier.FireMode.NORMAL)
	eq(man.shots, 1, "not with the magazine out")
	man.reload_t = 0.0
	man.move_mode = 1
	man._weapon_tick_work(STEP, true, Soldier.FireMode.NORMAL)
	eq(man.shots, 1, "nor at a run")
	man.move_mode = 0
	man.target = null
	man.cf_pos = Vector3(0.0, 0.0, 10.0)
	man.cf_until = w.time + 5.0
	man._weapon_tick_work(STEP, true, Soldier.FireMode.NORMAL)
	eq(man.shots, 2, "told to give covering fire he gives it at a walk")
	w.free()
