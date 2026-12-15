extends UnitTest
## The engine's own rendering features the game turns on in project.godot.
## A setting the engine doesn't know is kept in the file and does nothing, with
## no error, so each one is checked against the settings the engine registers.


## Multi-bounce occlusion (Godot 4.8): ambient occlusion, from the screen-space
## pass and from a material's own map, takes back some of the light that would
## have bounced around inside the crease it darkens, tinted by the surface
## there, so a trench floor or the foot of a wall is darkened less and keeps
## its colour rather than going grey-black.
func test_multi_bounce_occlusion_is_on() -> void:
	const KEY := "rendering/lights_and_shadows/multi_bounce_occlusion/enabled"
	check(ProjectSettings.has_setting(KEY), "the engine registers %s" % KEY)
	eq(ProjectSettings.get_setting(KEY), true, KEY)
