extends UnitTest
## The coach's prompts on their own: key names filled in from the player's own
## bindings, the sentence broken into words and keys, and where the prompt
## card sits beside the thing it points at.

const VIEW := Vector2(1280, 720)
const CARD := Vector2(340, 120)

var _was: Dictionary


func before_each() -> void:
	super()
	_was = Keys.binds.duplicate(true)


func after_each() -> void:
	Keys.binds = _was
	super()


func test_fills_binding() -> void:
	eq(Keys.fill("Press {attack_move}, then click"), "Press X, then click", "the key as it's bound")


func test_fills_a_rebound_key() -> void:
	Keys.binds["attack_move"] = [KEY_V, Keys.NONE]
	eq(Keys.fill("Press {attack_move}, then click"), "Press V, then click", "the player's own key")


func test_an_unbound_key_says_so() -> void:
	Keys.binds["attack_move"] = [Keys.NONE, Keys.NONE]
	eq(Keys.fill("Press {attack_move}, then click"), "Press unbound, then click", "no empty gap where a key should be")


func test_an_unknown_token_is_left() -> void:
	eq(Keys.fill("{nope} and {attack_move}"), "{nope} and X", "what isn't an action is left as written")


func test_pan_is_the_four_camera_keys() -> void:
	eq(Keys.fill("{pan}"), "W A S D", "the four keys that move the view")


func test_words_and_keys() -> void:
	var parts: Array = HudCoach.parts("Press {attack_move}, then click.")
	eq(parts, [["Press", false], ["X", true], [",", false], ["then", false], ["click.", false]], "a key is a part of its own, to be drawn in a box")
	eq(HudCoach.parts("{pan}").size(), 4, "and the camera keys are four")


func test_card_beside_its_target() -> void:
	var target := Rect2(900, 500, 120, 60)
	var r := Rect2(HudCoach.place(CARD, target, VIEW), CARD)
	check(Rect2(Vector2.ZERO, VIEW).encloses(r), "the card is on the screen (%s)" % r)
	check(not r.intersects(target.grow(8.0)), "and clear of what it points at")


func test_card_goes_where_there_is_room() -> void:
	var left := Rect2(20, 300, 200, 200)
	check(HudCoach.place(CARD, left, VIEW).x >= left.end.x, "right of a target on the left edge")
	var right := Rect2(1060, 300, 200, 200)
	check(HudCoach.place(CARD, right, VIEW).x + CARD.x <= right.position.x, "left of one on the right edge")


func test_card_keeps_off_the_panels() -> void:
	# a squad near the top of the screen, the objectives panel top right
	var target := Rect2(560, 60, 120, 80)
	var panel := Rect2(886, 8, 380, 110)
	var taken: Array[Rect2] = [panel]
	var r := Rect2(HudCoach.place(CARD, target, VIEW, taken), CARD)
	check(not r.intersects(panel), "the card doesn't sit on the objectives (%s)" % r)
	check(not r.intersects(target), "nor on its target")
	check(Rect2(Vector2.ZERO, VIEW).encloses(r), "and is on the screen")


func test_card_without_a_target() -> void:
	var p := HudCoach.place(CARD, Rect2(), VIEW)
	near(p.x + CARD.x * 0.5, VIEW.x * 0.5, 1.0, "centred")
	check(p.y > VIEW.y * 0.5 and p.y + CARD.y < VIEW.y, "in the lower half, on the screen")


func test_card_stays_on_screen_whatever_the_target() -> void:
	for target: Rect2 in [Rect2(100, 100, 1000, 500), Rect2(-400, -300, 200, 100), Rect2(1500, 900, 80, 80)]:
		var r := Rect2(HudCoach.place(CARD, target, VIEW), CARD)
		check(Rect2(Vector2.ZERO, VIEW).encloses(r), "on the screen for %s (%s)" % [target, r])


func test_ticks_hold_still_with_motion_reduced() -> void:
	eq(HudCoach.tick_alpha(0.3, true), HudCoach.tick_alpha(1.1, true), "steady")
	check(HudCoach.tick_alpha(0.3, false) != HudCoach.tick_alpha(1.1, false), "a pulse otherwise")


func test_first_target_there_wins() -> void:
	var have := {"card:Defend": Rect2(), "ground": Rect2(10, 10, 50, 50)}
	var find := func(t: String) -> Rect2: return have.get(t, Rect2())
	eq(HudCoach.pick("card:Defend|ground", find), Rect2(10, 10, 50, 50), "a button that isn't up yet gives way to the next thing to point at")
	eq(HudCoach.pick("card:Nope", find), Rect2(), "and nothing to point at is nothing, not an error")
	eq(HudCoach.pick("", find), Rect2(), "as is no target at all")
