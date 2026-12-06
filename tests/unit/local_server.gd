extends UnitTest
## The simulation started ahead of a battle (LocalServer's standby) and the
## battlefield it lays out before the battle is chosen.


func test_a_battlefield_laid_out_ahead_fits_only_the_battle_it_was_laid_out_for() -> void:
	var hinted := {"ai_fill": true, "map_size": 1024}
	var mine: Dictionary = LocalServer._battle_settings(hinted)
	mine["seed"] = 77
	mine["mood"] = "day"
	# the battle as Net.start_game hands it out: the same ground, and who
	# plays, who commands the rest and how well, which the ground doesn't hang on
	var started: Dictionary = LocalServer._battle_settings({"ai_fill": true, "map_size": 1024, "ai_difficulty": "veteran", "team": 0, "token": "t", "parent_pid": 4})
	started.merge({"seed": 77, "mood": "day", "fixed_seed": 77, "ai_teams": [1], "players": {1: {}, 2: {"team": 0}}})
	check(LocalServer.fits(mine, started), "the battle hinted at takes the battlefield")
	for change: Dictionary in [{"map_size": 2048}, {"seed": 78}, {"mood": "night"}, {"mission": "bridgehead"}, {"scenario": "attack"}, {"static": true}, {"something_new": 1}]:
		var other := started.duplicate(true)
		other.merge(change, true)
		check(not LocalServer.fits(mine, other), "a battle with %s is laid out afresh" % change)
	var less := started.duplicate(true)
	less.erase("map_size")
	check(not LocalServer.fits(mine, less), "so is one that leaves a setting of the ground out")
	check(not LocalServer.fits({}, started), "and any battle when nothing was laid out")
