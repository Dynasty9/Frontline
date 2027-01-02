extends Node3D
## Photographs the back of each scope as the eye behind it sees it, rifle, hands
## and all with nothing behind them, for the blurred surround of the picture in
## the scope (ScopeView). Run after a change to a scope, a rifle or a hold:
##
##     godot --path . --rendering-driver vulkan --resolution 1600x900 res://tools/weapons/scope_backs.tscn

const SIZE := Vector2i(1024, 576)
## [the scope, side, rifle, the rifle's place in the kit]. (The same scope looks
## the same from behind on the marksman's rifles: all but its rim is out of sight.)
const WANTED := [["acog", 0, "rifle", 0], ["scope6", 0, "rifle", 2], ["scope", 1, "ak", 0]]
const EYE_AT := 0.075  # his eye this far behind the eyepiece's glass (m)


func _ready() -> void:
	var view := SubViewport.new()
	view.size = SIZE
	view.transparent_bg = true
	view.msaa_3d = Viewport.MSAA_4X
	view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(view)
	var holder := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_CLEAR_COLOR
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.75, 0.8, 0.9)
	env.tonemap_mode = Environment.TONE_MAPPER_AGX
	holder.environment = env
	view.add_child(holder)
	var sun := DirectionalLight3D.new()
	sun.rotation = Vector3(-1.0, 0.5, 0.0)
	sun.light_energy = 1.5
	view.add_child(sun)
	var cam := Camera3D.new()
	cam.near = 0.002
	view.add_child(cam)
	cam.make_current()
	for one: Array in WANTED:
		var kit := Loadout.issued()
		kit[0] = one[3]
		var held: String = Loadout.carried(one[2], kit)
		var choices: Array = Loadout.choices(one[2], "sight", kit)
		for i in choices.size():
			if choices[i].id == one[0]:
				kit[1] = i
		var hands := CommanderHands.make(one[1], one[2], null, kit)
		cam.add_child(hands)
		for i in 40:
			hands.pose(0.016, 1.0, 0.0, -1.0, 0.0, 0.0, Vector2.ZERO)
		var sight: Dictionary = ViewmodelRifle.sights(held)[one[0]]
		hands.gun.transform = Transform3D(Basis.IDENTITY, Vector3(0.0, -float(sight.eye), -EYE_AT - float(sight.at)))
		cam.fov = rad_to_deg(atan(ScopeView.MARGIN * float(sight.lens) / (EYE_AT * 2.0 * float(sight.clear)))) * 2.0
		for i in 6:
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		var shot := view.get_texture().get_image()
		shot.fix_alpha_edges()
		shot.save_webp("res://assets/arms/first_person/scope_backs/%s.webp" % sight.mark, true, 0.9)
		hands.free()
	get_tree().quit()
