extends UnitTest
## Holdout's progression between runs (HoldoutPerks): points earned by how a
## run went and on what level, perks bought in order down a branch, each side
## its own, and a reset that hands everything back.

var _was := ""


func before_each() -> void:
	super()
	_was = HoldoutPerks.path
	HoldoutPerks.path = "user://unit_holdout_%d.cfg" % OS.get_process_id()
	DirAccess.remove_absolute(HoldoutPerks.path)


func after_each() -> void:
	DirAccess.remove_absolute(HoldoutPerks.path)
	HoldoutPerks.path = _was
	super()


func test_a_run_earns_more_the_further_and_the_harder() -> void:
	eq(HoldoutPerks.earned(0, 0, false, 1), 0, "nothing held, nothing earned")
	eq(HoldoutPerks.earned(12, 4, true, 1), 12 * 5 + 4 * 10 + 25, "a full Regular win")
	check(HoldoutPerks.earned(6, 2, false, 4) > HoldoutPerks.earned(6, 2, false, 1) * 2, "Nightmare pays over twice Regular")
	check(HoldoutPerks.earned(6, 2, false, 0) < HoldoutPerks.earned(6, 2, false, 1), "Recruit pays less")


func test_perks_are_bought_in_order_with_the_side_s_own_points() -> void:
	eq(HoldoutPerks.points(0), 0, "a new profile has no points")
	check(not HoldoutPerks.buy(0, "supply"), "nothing to buy with")
	HoldoutPerks.bank(0, 35, 5, 1, false)
	eq(HoldoutPerks.points(0), 35, "banked")
	eq(HoldoutPerks.points(1), 0, "the Rebels' points are their own")
	check(HoldoutPerks.cannot(0, "convoys") != "", "the second of a branch needs the first")
	check(HoldoutPerks.buy(0, "supply"), "the first of a branch")
	check(HoldoutPerks.buy(0, "convoys"), "then the second")
	eq(HoldoutPerks.points(0), 5, "35 - 10 - 20")
	check(not HoldoutPerks.buy(0, "supply"), "a perk is bought once")
	eq(HoldoutPerks.owned(0), ["supply", "convoys"], "owned")
	eq(HoldoutPerks.owned(1), [], "not by the other side")
	HoldoutPerks.reset(0)
	eq(HoldoutPerks.points(0), 35, "a reset hands every point back")
	eq(HoldoutPerks.owned(0), [], "and the perks go")


func test_the_best_run_is_kept() -> void:
	check(HoldoutPerks.bank(1, 10, 4, 2, false), "the first is a best")
	check(not HoldoutPerks.bank(1, 10, 3, 4, false), "fewer waves isn't")
	check(HoldoutPerks.bank(1, 10, 4, 3, false), "as many on a harder level is")
	eq(HoldoutPerks.best(1, false), [4, 3], "kept")
	eq(HoldoutPerks.best(1, true), [0, 0], "the endless run keeps its own")


func test_the_menu_starts_the_run_for_the_side_chosen() -> void:
	eq(HoldoutPerks.key_for("holdout", 1), "holdout_r", "as the Rebels")
	eq(HoldoutPerks.key_for("holdout_endless", 1), "holdout_r_endless", "endless, as the Rebels")
	eq(HoldoutPerks.key_for("holdout_endless", 0), "holdout_endless", "as the Coalition")
	for k: String in ["holdout", "holdout_endless", "holdout_r", "holdout_r_endless"]:
		eq(int(MissionList.find(k).get("side", -1)), 1 if k.begins_with("holdout_r") else 0, k + "'s side")
		check(String(MissionList.find(k).key) == k, k + " is a mission")
	HoldoutPerks.set_level(3)
	var s := HoldoutPerks.settings(0)
	eq(int(s.holdout_level), 3, "the level goes with it")
