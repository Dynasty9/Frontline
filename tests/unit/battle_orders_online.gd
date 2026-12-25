extends UnitTest
## A battle's orders go online under a key the game and the matchmaker work
## out alike (matchmaker/test/orders.test.js holds the same pair).
const ReplayBrowserScript := preload("res://scripts/ui/menu/replay_browser.gd")
const LinksScript := preload("res://scripts/autoload/links.gd")


func test_a_battle_key_is_its_header_hash_as_the_matchmaker_makes_it() -> void:
	assert(BattleOrders.key_of("{\"frontline_orders\":2,\"name\":\"Ostrevo · Bend\"}") == "b3cbd391823b630004de9d493074ccb3")


func test_an_online_battle_reads_as_a_row() -> void:
	var e: Dictionary = ReplayBrowserScript.from_online({"key": "ab", "version": Updater.version, "platform": "Windows",
		"played_at": "2026-12-10T01:02:03.000Z", "what": "", "who": "Raven", "length_s": 61.5, "winner": 1})
	assert(e.key == "ab" and e.path == "" and bool(e.ours))
	assert(e.date == "2026-12-10 01:02" and e.what == "Battle" and float(e.length) == 61.5)


func test_a_website_link_to_watch_a_battle_reads_as_its_key() -> void:
	assert(LinksScript.parse("frontline://watch/b3cbd391823b630004de9d493074ccb3") == ["watch", "b3cbd391823b630004de9d493074ccb3"])
	assert(LinksScript.parse("frontline://watch/") == ["", ""])
