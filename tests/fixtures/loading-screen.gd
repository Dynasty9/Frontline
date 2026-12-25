extends Node
## Stills of the loading screen as a battle or a mission shows it, half built:
##   godot --path . --resolution 1600x900 res://tests/fixtures/loading-screen.tscn -- PREFIX kingpin ,steppe
## saves PREFIX_kingpin.png and PREFIX_steppe.png (a mission's key, or a comma and a kind of country).

func _ready() -> void:
	# (tools/launch.py puts switches of its own first)
	var a := Array(OS.get_cmdline_user_args()).filter(func(s: String) -> bool: return not s.begins_with("--"))
	Settings.v.reduce_motion = false
	var layer := CanvasLayer.new()
	add_child(layer)
	Settings.set_ui_menu(true)
	for shot: String in a.slice(1):
		var bits := shot.split(",")
		var s := {"mission": bits[0]} if bits[0] != "" else {"biome": bits[1]}
		var c := Curtain.new()
		c.mode = "loading"
		layer.add_child(c)
		c.picture(MissionArt.path_of(s))
		if bits[0] != "":
			var m := MissionList.find(bits[0])
			c.brief(3, String(m.title), [["SIDE", Defs.TEAM_NAMES[int(m.side)]], ["FORCE", String(m.force)], ["AREA", String(m.area)], ["CONDITIONS", Curtain.MOOD_TEXT[m.mood]]], String(m.op), String(m.brief))
		else:
			c.brief(3, "Command the Coalition against the AI", [["SIDE", "Coalition"], ["AREA", String(Biomes.AREA[bits[1]])], ["AI", "Regular"], ["CONDITIONS", "Overcast, flat light"]])
		c.set_stage("Raising the town", 0.55)
		await get_tree().create_timer(3.0).timeout
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("%s_%s%s.png" % [a[0], bits[0], bits[1] if bits.size() > 1 else ""])
		c.queue_free()
	get_tree().quit()
