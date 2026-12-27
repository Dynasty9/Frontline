extends UnitTest


func test_choices_use_the_supplied_labels_and_prefer_exact_names() -> void:
	var labels := ["Auto", "Auto Bright", "60"]
	eq(ConsoleSettingValue.choices(0, labels), ["auto", "auto_bright", "60"])
	eq(ConsoleSettingValue.parse(" Auto ", 1, labels), 0)
	eq(ConsoleSettingValue.parse("AUTO_b", 0, labels), 1)
	eq(ConsoleSettingValue.parse("au", 0, labels), null)
	eq(ConsoleSettingValue.parse("60", 0, labels), 2)
	eq(ConsoleSettingValue.parse("1", 0, labels), 1)
	eq(ConsoleSettingValue.parse("3", 0, labels), null)
	eq(ConsoleSettingValue.parse("-1", 0, labels), null)
	eq(ConsoleSettingValue.show(1, labels), "Auto Bright (1)")
	eq(ConsoleSettingValue.show(3, labels), "3")
	eq(labels, ["Auto", "Auto Bright", "60"])


func test_unlabelled_values_keep_their_type() -> void:
	eq(ConsoleSettingValue.choices(false, []), ["on", "off"])
	eq(ConsoleSettingValue.choices(0, []), [])
	eq(ConsoleSettingValue.parse(" YES ", false, []), true)
	eq(ConsoleSettingValue.parse("0", true, []), false)
	eq(ConsoleSettingValue.parse("maybe", true, []), null)
	eq(ConsoleSettingValue.show(false, []), "off")
	eq(ConsoleSettingValue.parse("-1", 0, []), -1)
	eq(ConsoleSettingValue.parse("77%", 0, []), null)
	eq(ConsoleSettingValue.parse("77%", 1.0, []), 0.77)
	eq(ConsoleSettingValue.parse("oops%", 1.0, []), null)
	eq(ConsoleSettingValue.parse(" Mixed Case ", "", []), "Mixed Case")


func test_set_completions_round_trip_through_the_console() -> void:
	var commands := ConsoleCmds.new(null)
	for key: String in SettingOptions.LABELS:
		var labels: Array = SettingOptions.LABELS[key]
		var choices := commands.complete("set", [key])
		eq(choices.size(), labels.size(), key)
		for i in choices.size():
			eq(ConsoleCmds._parse(key, choices[i], 0), i, key)
			eq(ConsoleCmds._show(key, i), "%s (%d)" % [labels[i], i], key)
