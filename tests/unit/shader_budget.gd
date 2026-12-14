extends UnitTest
## The scene shaders keep to the textures Compatibility (the browser) gives a
## shader: past 16, the engine's own included, one fails to link and draws
## nothing (the ground white, the town's houses gone). Each is counted as the
## game builds it, the clouds' shade on (the most it ever takes); the count
## itself is checked on a few small shaders first. `--sampler-audit` makes the
## same count of everything drawn in a rendered run.


func test_the_counter_reads_the_preprocessor_as_compatibility_does() -> void:
	var src := """
shader_type spatial;
uniform sampler2D a;
uniform sampler2D unused;
global uniform sampler2D g;
uniform sampler2D screen_a : hint_screen_texture;
uniform sampler2D screen_b : hint_screen_texture;
uniform sampler2D many[3];
#define WANT_B
#if CURRENT_RENDERER != RENDERER_COMPATIBILITY
uniform sampler2D desktop_only;
#endif
#ifdef WANT_B
uniform sampler2D b;
#endif
#ifndef WANT_B
uniform sampler2D not_b;
#endif
// uniform sampler2D in_a_comment;
void fragment() {
	ALBEDO = texture(a, UV).rgb + texture(g, UV).rgb + texture(b, UV).rgb;
	ALBEDO += texture(screen_a, UV).rgb + texture(screen_b, UV).rgb + texture(many[1], UV).rgb;
#if CURRENT_RENDERER != RENDERER_COMPATIBILITY
	ALBEDO += texture(desktop_only, UV).rgb;
#elif WANT_B
	ALBEDO += texture(not_b, UV).rgb + texture(in_a_comment, UV).rgb;
#endif
}
"""
	var s := ShaderBudget.samplers(src)
	assert(s.has("a") and s.has("g") and s.has("b"), "missed a sampler in use: %s" % [s])
	assert(not s.has("unused"), "counted a sampler nothing reads")
	assert(not s.has("desktop_only"), "counted a sampler Compatibility leaves out")
	assert(not s.has("not_b") and not s.has("in_a_comment"), "counted a sampler that isn't declared there")
	assert(int(s.get("many", 0)) == 3, "an array of samplers takes a unit each")
	assert(int(s.get("<hint_screen_texture>", 0)) == 1, "the screen texture is bound once")
	assert(ShaderBudget.count(src) == 7, "counted %d" % ShaderBudget.count(src))
	# Forward+ reads the same source with its own branch
	assert(ShaderBudget.preprocess(src, 2).contains("desktop_only"))


func test_every_scene_shader_keeps_to_compatibility_s_texture_units() -> void:
	var shaders := {
		"ground": [Atmosphere.ground_source(), Atmosphere.GROUND_FLAGS],
		"roads and paving": [Atmosphere.road_source(), CloudShadow.PROBES],
		"buildings and vehicles": [Mats.surface_source(), Mats.SURFACE_FLAGS],
		"grass": [MapDims.shader(Grass.GRASS_SHADER), CloudShadow.BACKLIGHT | CloudShadow.NO_SPECULAR | CloudShadow.FOLD | CloudShadow.PROBES_VERTEX],
		"bushes": [MapDims.shader(Grass.BUSH_SHADER), CloudShadow.BACKLIGHT | CloudShadow.NO_SPECULAR | CloudShadow.FOLD | CloudShadow.PROBES_VERTEX],
		"stones": [Grass.STONE_SHADER, 0],
		"rip rap": [MapDims.shader(RipRapView.SHADER), 0],
		"woodland": [MapDims.shader(Woodland.SHADER), CloudShadow.BACKLIGHT | CloudShadow.NO_SPECULAR | CloudShadow.FOLD | CloudShadow.PROBES_VERTEX],
		"trench walls": [TrenchNet.WALL_SHADER, CloudShadow.PROBES],
		"trench berms": [TrenchNet.BERM_SHADER, CloudShadow.PROBES],
		"trench floors": [TrenchNet.FLOOR_SHADER, CloudShadow.PROBES],
		"trench boards": [TrenchNet.BOARD_SHADER, CloudShadow.PROBES],
		"snow drifts": [MapDims.shader(SnowDrift.DRIFT_SHADER), CloudShadow.NO_SPECULAR],
		"distant forest": [MapDims.shader(DistantForest.SHADER.replace("// BACKDROP_HEIGHT", Atmosphere.BACKDROP_HEIGHT)), CloudShadow.OWN_LIGHT],
		"skin": [LightProbes.SKIN_SHADER, CloudShadow.PROBES],
	}
	for nm: String in shaders:
		var e: Array = shaders[nm]
		var code := CloudShadow.shader(e[0], e[1], true)
		var n := ShaderBudget.count(code)
		assert(n <= ShaderBudget.BUDGET, "the %s shader takes %d textures in Compatibility, %d allowed: %s" % [nm, n, ShaderBudget.BUDGET, ",".join(PackedStringArray(ShaderBudget.samplers(code).keys()))])
	# and Forward+ keeps what Compatibility does without
	var ground := ShaderBudget.preprocess(CloudShadow.shader(Atmosphere.ground_source(), Atmosphere.GROUND_FLAGS, true), 2)
	for k in ["material_surfaces", "meadow_grass", "forest_cover", "contact_shadow", "smoke_shadow", "probe_occ"]:
		assert(ground.contains("sampler2D") and RegEx.create_from_string("\\b%s\\b" % k).search(ground) != null, "Forward+ lost %s" % k)


func test_units_are_given_out_in_the_order_samplers_are_declared() -> void:
	var src := """
shader_type spatial;
uniform sampler2D a;
uniform sampler2D unused;
#if CURRENT_RENDERER != RENDERER_COMPATIBILITY
uniform sampler2D desktop_only;
#endif
uniform sampler2D screen : hint_screen_texture;
uniform sampler2D pair[2];
global uniform sampler2D g;
void fragment() {
	ALBEDO = texture(a, UV).rgb + texture(pair[1], UV).rgb + texture(g, UV).rgb + texture(screen, UV).rgb;
}
"""
	eq(",".join(ShaderBudget.unit_order(src)), "a,unused,pair,pair,g", "a unit each, unread ones too, in declaration order")
	eq(ShaderBudget.decal_atlas_unit(), 4, "the decal atlas sits 12 units below a browser's 16")


func test_ground_decals_land_on_a_unit_nothing_reads_in_the_browser() -> void:
	# With a scorch mark, crater or burnt patch on it, Compatibility (Godot 4.8)
	# binds its decal atlas to unit 4, in place of the shader's fifth texture:
	# that must be ShaderBudget.DECAL_SLOT, or the ground loses its soil detail
	# (and its bare earth) round every mark.
	var unit := ShaderBudget.decal_atlas_unit()
	for clouds: bool in [true, false]:
		var on_decal_layer := {
			"ground": CloudShadow.shader(Atmosphere.ground_source(), Atmosphere.GROUND_FLAGS, clouds),
			"roads and paving": CloudShadow.shader(Atmosphere.road_source(), CloudShadow.PROBES, clouds),
		}
		for nm: String in on_decal_layer:
			var order := ShaderBudget.unit_order(on_decal_layer[nm])
			var at: String = order[unit] if order.size() > unit else ""
			eq(at, ShaderBudget.DECAL_SLOT_NAME, "the %s shader's unit %d (clouds %s): %s" % [nm, unit, clouds, ",".join(order)])
			check(not ShaderBudget.samplers(on_decal_layer[nm]).has(ShaderBudget.DECAL_SLOT_NAME), "the %s shader never reads the slot" % nm)
			# and Forward+, where decals have their own bindings, goes without it
			check(not ShaderBudget.preprocess(on_decal_layer[nm], 2).contains(ShaderBudget.DECAL_SLOT_NAME), "Forward+ keeps the %s shader as it was" % nm)
