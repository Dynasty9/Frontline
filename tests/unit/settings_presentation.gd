extends UnitTest


func test_upscaler_display_does_not_change_console_names() -> void:
	var standard := ["Bilinear", "AMD FSR 1", "AMD FSR 2"]
	eq(SettingOptions.upscaler_labels(true), ["Bilinear", "Apple MetalFX", "AMD FSR 2"])
	eq(SettingOptions.upscaler_labels(false), standard)
	var commands := ConsoleCmds.new(null)
	eq(commands._values_of("upscaler"), ["bilinear", "amd_fsr_1", "amd_fsr_2"])
	eq(ConsoleCmds._parse("upscaler", "amd_fsr_1", 0), 1)
	eq(ConsoleCmds._show("upscaler", 1), "AMD FSR 1 (1)")


func test_console_graphics_labels_fall_back_to_the_index() -> void:
	eq(SettingOptions.label("aa", 2), "MSAA 2x")
	eq(SettingOptions.label("aa", -1), "-1")
	eq(SettingOptions.label("aa", 8), "8")
	eq(SettingOptions.label("unknown", 1), "1")


func test_settings_overlay_uses_the_machine_upscaler_names() -> void:
	var host := Control.new()
	add_child(host)
	var panel := SettingsPanel.create_overlay(host)
	var options := {}
	for row: Array in panel._tab_rows("graphics"):
		if row[0] == "option":
			options[row[1]] = row[3]
	eq(options.get("upscaler"), SettingOptions.upscaler_labels(Settings.metalfx()))
	eq(options.get("shadows"), ["Off", "Low", "High", "Ultra"])
	host.free()


func test_option_names_are_independent_of_the_settings_service() -> void:
	var service := FileAccess.get_file_as_string("res://scripts/autoload/settings.gd")
	var options := FileAccess.get_file_as_string("res://scripts/ui/kit/setting_options.gd")
	check(not service.is_empty() and not options.is_empty(), "both scripts are readable")
	for dependency: String in ["SettingOptions", "res://scripts/ui/", "const LABELS", "func upscaler_labels"]:
		check(not service.contains(dependency), "settings must not depend on " + dependency)
	for dependency: String in ["Settings.", "RenderingServer", "GpuPasses", "OS.", "preload(", "load("]:
		check(not options.contains(dependency), "option names must only need data, found " + dependency)
