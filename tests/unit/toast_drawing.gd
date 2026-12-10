extends UnitTest
class Log extends HudToasts:
	var draws := 0
	func _draw_content() -> void:
		draws += 1

func flush() -> void:
	await get_tree().process_frame
	await get_tree().process_frame

func test_notifications_redraw_on_arrival_flashing_fading_and_removal_but() -> void:
	var log_node := Log.new()
	add_child(log_node)
	await flush()
	log_node.push("alert", "Contact")
	await flush()
	var count := log_node.draws
	assert(count > 0)
	log_node.tick(0.07)
	await flush()
	assert(log_node.draws > count)
	log_node.tick(0.3)
	await flush()
	count = log_node.draws
	log_node.tick(1.0)
	await flush()
	assert(log_node.draws == count)
	log_node.push("alert", "Contact")
	await flush()
	assert(log_node.draws > count and log_node.items.size() == 1 and log_node.items[0][2] == 0.0)
	log_node.tick(HudToasts.LIFE_LOUD - 0.1)
	await flush()
	count = log_node.draws
	log_node.tick(0.05)
	await flush()
	assert(log_node.draws > count)
	count = log_node.draws
	log_node.tick(0.2)
	await flush()
	assert(log_node.items.is_empty() and log_node.draws > count)
	count = log_node.draws
	log_node.tick(1.0)
	await flush()
	assert(log_node.draws == count)
	# only a few lines at once, and the same news again counts on one line
	for i in 5:
		log_node.push("info", "Squad %s ready." % "ABCDE"[i])
	assert(log_node.items.size() == HudToasts.MAX_LINES)
	log_node.items.clear()
	log_node.push("alert", "The supply truck from Ruvel was destroyed at E6 with 120 supply aboard!")
	log_node.push("alert", "The supply truck from Ilmen was destroyed at D4 with 80 supply aboard!")
	assert(log_node.items.size() == 2)
	log_node.push("alert", "The supply truck from Ilmen was destroyed at D5 with 90 supply aboard!")
	assert(log_node.items.size() == 2 and int(log_node.items[0][6]) == 2)
	# a warning outlasts newer routine news when the lines run out
	log_node.items.clear()
	log_node.push("alert", "FOB Bravo is under attack at E5!")
	for i in 4:
		log_node.push("info", "Squad %s ready." % "ABCD"[i])
	var kept := false
	for it in log_node.items:
		kept = kept or it[0] == "alert"
	assert(kept)
