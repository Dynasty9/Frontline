class_name MaterialPresets
extends RefCounted
## The surface presets Mats builds its materials from: for each kind of
## surface ("brick", "steel", "vehicle/...") the uber-shader's pattern and the
## colours, roughness, relief and photographs it is drawn with. Mats.get_mat
## sets a preset's values as the material's shader parameters.

## The uber-shader's patterns (its `pattern` uniform).
const PLAIN := 0
const BRICK := 1
const PLASTER := 2
const CONCRETE := 3
const SANDBAG := 4
const WOOD := 5
const CAMO := 6
const PAINT := 7
const EARTH := 8
const CORRUGATED := 9
const CANVAS := 10
const STONE := 11
const BARK := 12
const TRACK := 13
const SKIN := 14
const TILES := 15
const HESCO := 16
const ASPHALT := 18
const PAVEMENT := 19
const TURF := 20
const WEATHERED_PHOTO := 21
const ROAD_PAINT := 22
const RUBBER_CRUMB := 23
const FIELDSTONE := 24
const TACTILE := 25
const OIL := 26
const SHEETING := 27
const MILL := 28
const LANDING_MAT := 29
const PAD_CONCRETE := 30
const SCANNED := 31
const PHOTO_MEAN := preload("res://assets/town/material_means.tres")
## The common brick a wall is built of behind its render, its plaster or its
## face: what shows where the plaster has come off, and a ruin's room-side
## leaf (Structure._ruin_crown).
const COMMON_BRICK := Color(0.45, 0.29, 0.235)


## The light grey a scan's own paint is brought to where the game colours it
## (bake_scans.py's `plain`), and the middling colours of the
## scanned sandbag and stones.
const SCAN_PLAIN := Color(0.62, 0.62, 0.62)
const SCAN_SACK := Color(0.433, 0.364, 0.275)
const SCAN_STONE := Color(0.531, 0.512, 0.478)


## The preset for a kind of surface. Unknown kinds get plain grey.
static func of(kind: String) -> Dictionary:
	if kind.begins_with("vehicle/"):
		return VehicleMaterials.preset(kind)
	if kind.begins_with("camo/"):
		return Camo.cloth_preset(kind.substr(5))
	if kind.begins_with("paint") and kind.find(":") == 6:
		return Camo.paint_preset(kind, of(kind.substr(7)))
	match kind:
		"steel":
			return {"pattern": PAINT, "col_a": Color(0.25, 0.26, 0.27), "col_b": Color(0.4, 0.38, 0.35), "rough": 0.6, "metal": 0.6, "bump": 0.8, "grime": 0.4, "rust": 0.3}
		"floor_tiles":
			# (floors indoors: no snow on them)
			return {"pattern": TILES, "col_a": Color(0.45, 0.42, 0.38), "col_b": Color(0.3, 0.28, 0.25), "col_c": Color(0.52, 0.4, 0.32), "rough": 0.7, "bump": 0.8, "grime": 0.0, "snow_hold": 0.0}
		"car_paint":
			return {"pattern": PAINT, "col_a": Color(0.5, 0.5, 0.5), "col_b": Color(0.35, 0.33, 0.3), "rough": 0.38, "metal": 0.3, "bump": 0.4, "grime": 0.9, "rust": 0.45}
		"wood_painted":
			# (old paint on boards out in the weather: matte, no sheen)
			return {"pattern": WEATHERED_PHOTO, "photo_mean": PHOTO_MEAN.get_meta("painted_timber"), "col_a": Color(0.3, 0.34, 0.22), "col_b": Color(0.22, 0.25, 0.16), "rough": 0.93, "grime": 0.7, "bump": 0.0, "scale": 1.0, "weathering": 0.4, "photo_color": Pictures.of("res://assets/town/painted_timber_color.jpg"), "photo_surface": Pictures.of("res://assets/town/painted_timber_surface.png")}
		"weapon":
			# a gun's phosphated steel: near black with a grey-green cast,
			# matte where it's dry and sheened where the oil lies
			return {"pattern": PAINT, "col_a": Color(0.072, 0.075, 0.07), "col_b": Color(0.16, 0.165, 0.155), "rough": 0.5, "metal": 0.5, "bump": 0.3, "grime": 0.12}
		"gunmetal_w":
			return {"pattern": PAINT, "col_a": Color(0.14, 0.14, 0.135), "col_b": Color(0.34, 0.33, 0.31), "rough": 0.52, "metal": 0.55, "bump": 0.35, "grime": 0.2}
		"ruin_render":
			# a ruin's render outside: the same, but with no patches made good
			# in cement, whose hairline squares read beside its broken edge as
			# a second, drawn break (Structure._face_surface)
			var rr := of("plaster")
			rr["patches"] = 0.0
			return rr
		"ruin_plaster_stone":
			# a ruined stone house's rooms: under the plaster its rubble stone,
			# squared roughly and laid in rough courses, in the stone's colour
			var ps := of("ruin_plaster")
			ps["brick_photo"] = false
			ps.erase("stone_texture")
			ps["col_c"] = Color(0.5, 0.47, 0.41)
			ps["col_b"] = Color(0.4, 0.38, 0.34)
			ps["scale"] = 0.45
			return ps
		"plaster", "ruin_plaster":
			# (the brick under it, where it's come off, is the brick wall's own
			# photograph in a common brick's colour)
			# (a room's plaster is never made good in cement patches as a
			# render is: a ruin's room has none)
			return {"plaster_loss": 0.04 if kind == "ruin_plaster" else 0.0, "masonry": 1.0, "salts": 1.0, "patches": 0.0 if kind == "ruin_plaster" else 1.0, "photo_color": Pictures.of("res://assets/town/plastered_wall_color.jpg"), "photo_surface": Pictures.of("res://assets/town/plastered_wall_surface.png"), "brick_photo": true, "stone_texture": Pictures.of("res://assets/town/brick_wall_001_color.jpg"), "photo_mean": PHOTO_MEAN.get_meta("brick_wall_001"), "pattern": PLASTER, "col_a": Color(0.74, 0.69, 0.6), "col_b": Color(0.6, 0.57, 0.5), "col_c": COMMON_BRICK, "col_d": Color(0.45, 0.42, 0.37), "rough": 0.92, "bump": 1.2, "grime": 0.7}
		"room_plaster":
			# a lived-in room's walls: the same plaster kept dry and painted, so
			# none of what the weather does to a render (damp, salts, moss,
			# patches of cement, brick laid bare); scuffed a little low down
			var rp := of("plaster")
			rp["masonry"] = 0.0
			rp["salts"] = 0.0
			rp["patches"] = 0.0
			rp["plaster_loss"] = -0.5
			rp["grime"] = 0.3
			rp["bump"] = 0.6
			rp["snow_hold"] = 0.0
			return rp
		"room_paint":
			# enamel indoors (radiators, skirting, cupboards): none of the chips
			# and rust the weather gives painted steel
			return {"pattern": PLAIN, "col_a": Color(0.86, 0.85, 0.8), "rough": 0.42, "bump": 0.0, "grime": 0.0, "snow_hold": 0.0}
		"furniture":
			# planed, stained and waxed, where "wood" is boards out in the rain; its
			# grain runs upright, as a wardrobe's doors have it
			return {"pattern": WOOD, "col_a": Color(0.42, 0.28, 0.17), "col_b": Color(0.33, 0.21, 0.12), "scale": 1.0, "rough": 0.5, "bump": 0.15, "grime": 0.0, "snow_hold": 0.0, "grain_horizontal": true}
		"ruin_brick", "ruin_brick_z":
			# a ruin's broken brick (Structure._ruin_crown), laid on the brick
			# wall's photograph's joints: its beds and broken ends drawn from
			# the photograph's own bricks (a wall along the world's z, _z)
			var rb := of("brick")
			rb["top_dust"] = 1.0
			rb["bed_axis"] = 1 if kind == "ruin_brick_z" else 0
			return rb
		"brick":
			return {"masonry": 0.9, "salts": 0.8, "pattern": WEATHERED_PHOTO, "photo_mean": PHOTO_MEAN.get_meta("brick_wall_001"), "col_a": Color(0.56, 0.3, 0.21), "col_b": Color(0.62, 0.58, 0.52), "col_c": Color(0.42, 0.24, 0.17), "rough": 0.9, "bump": 0.0, "grime": 0.6, "scale": 1.0, "weathering": 0.5, "photo_color": Pictures.of("res://assets/town/brick_wall_001_color.jpg"), "photo_surface": Pictures.of("res://assets/town/brick_wall_001_surface.png")}
		"concrete":
			return {"pattern": WEATHERED_PHOTO, "photo_mean": PHOTO_MEAN.get_meta("cast_concrete"), "col_a": Color(0.52, 0.51, 0.48), "col_b": Color(0.36, 0.35, 0.32), "rough": 0.9, "grime": 0.8, "bump": 0.0, "scale": 0.5, "weathering": 0.5, "photo_color": Pictures.of("res://assets/town/cast_concrete_color.jpg"), "photo_surface": Pictures.of("res://assets/town/cast_concrete_surface.png")}
		"asphalt":
			return {"street_detail": Pictures.of("res://assets/town/road_damaged_clean_color.jpg"), "pattern": ASPHALT, "col_a": Color(1, 1, 1), "rough": 0.88, "bump": 0.0, "grime": 0.0, "photo_color": Pictures.of("res://assets/town/aerial_asphalt_01_color.jpg"), "photo_surface": Pictures.of("res://assets/town/road_damaged_clean_surface.png")}
		"turf":
			return {"pattern": TURF, "col_a": Color(1, 1, 1), "rough": 0.98, "bump": 0.0, "grime": 0.0, "scale": 0.5, "photo_color": Pictures.of("res://assets/town/leafy_grass_color.jpg"), "photo_surface": Pictures.of("res://assets/town/leafy_grass_surface.png")}
		"pavement":
			return {"pattern": PAVEMENT, "col_a": Color(0.52, 0.51, 0.48), "rough": 0.93, "bump": 0.0, "grime": 0.0, "scale": 0.555556, "photo_color": Pictures.of("res://assets/town/concrete_pavement_color.jpg"), "photo_surface": Pictures.of("res://assets/town/concrete_pavement_surface.png")}
		"square_paving":
			# The square: the same concrete in a larger slab, 0.9 by 0.45 m.
			return {"pattern": PAVEMENT, "col_a": Color(0.52, 0.51, 0.48), "rough": 0.93, "bump": 0.0, "grime": 0.0, "scale": 0.37037, "photo_color": Pictures.of("res://assets/town/concrete_pavement_color.jpg"), "photo_surface": Pictures.of("res://assets/town/concrete_pavement_surface.png")}
		"road_paint":
			# Markings on the road: a thin film over the asphalt, worn by traffic.
			return {"street_detail": Pictures.of("res://assets/town/road_damaged_clean_color.jpg"), "pattern": ROAD_PAINT, "col_a": Color(0.82, 0.82, 0.79), "rough": 0.6, "bump": 0.0, "grime": 0.0, "photo_color": Pictures.of("res://assets/town/aerial_asphalt_01_color.jpg"), "photo_surface": Pictures.of("res://assets/town/road_damaged_clean_surface.png")}
		"oil":
			# Oil soaked into the road under parked cars (Decor "bays"): its
			# merged mesh's vertex alpha is how thick, from the drip's heart to
			# its rim; the road's own grain shows through it (Mats.paving).
			return {"street_detail": Pictures.of("res://assets/town/road_damaged_clean_color.jpg"), "pattern": OIL, "col_a": Color(0.035, 0.032, 0.028), "col_b": Color(0.11, 0.095, 0.075), "rough": 0.45, "bump": 0.0, "grime": 0.0, "use_vcolor": true, "photo_color": Pictures.of("res://assets/town/aerial_asphalt_01_color.jpg"), "photo_surface": Pictures.of("res://assets/town/road_damaged_clean_surface.png")}
		"tactile":
			# Blister paving behind a dropped kerb: cast concrete slabs studded
			# with domes (the pattern draws them; Decor "tactile" lays the slabs).
			return {"pattern": TACTILE, "col_a": Color(0.6, 0.53, 0.4), "rough": 0.86, "bump": 0.35, "grime": 0.0}
		"curbstone":
			return {"pattern": WEATHERED_PHOTO, "photo_mean": PHOTO_MEAN.get_meta("concrete_floor_01"), "col_a": Color(0.47, 0.465, 0.45), "col_b": Color(0.52, 0.51, 0.48), "rough": 0.94, "bump": 0.0, "grime": 0.0, "pitting": 0.1, "seams": 0.0, "scale": 0.5, "weathering": 0.5, "photo_color": Pictures.of("res://assets/town/concrete_floor_01_color.jpg"), "photo_surface": Pictures.of("res://assets/town/concrete_floor_01_surface.png")}
		"concrete_floor":
			return {"pattern": WEATHERED_PHOTO, "photo_mean": PHOTO_MEAN.get_meta("concrete_floor_01"), "col_a": Color(0.42, 0.41, 0.38), "col_b": Color(0.3, 0.28, 0.25), "rough": 0.9, "bump": 0.0, "grime": 0.0, "scale": 0.5, "weathering": 0.5, "photo_color": Pictures.of("res://assets/town/concrete_floor_01_color.jpg"), "photo_surface": Pictures.of("res://assets/town/concrete_floor_01_surface.png")}
		"sandbag":
			return {"pattern": SANDBAG, "col_a": Color(0.62, 0.55, 0.39), "col_b": Color(0.45, 0.39, 0.26), "rough": 0.95, "bump": 2.2, "grime": 0.6}
		"wood":
			return {"pattern": WEATHERED_PHOTO, "photo_mean": PHOTO_MEAN.get_meta("weathered_planks"), "col_a": Color(0.5, 0.37, 0.23), "col_b": Color(0.34, 0.24, 0.14), "rough": 0.85, "bump": 0.0, "grime": 0.5, "scale": 0.5, "weathering": 0.5, "photo_color": Pictures.of("res://assets/town/weathered_planks_color.jpg"), "photo_surface": Pictures.of("res://assets/town/weathered_planks_surface.png")}
		"wood_dark":
			return {"pattern": WEATHERED_PHOTO, "photo_mean": PHOTO_MEAN.get_meta("weathered_planks"), "col_a": Color(0.33, 0.25, 0.17), "col_b": Color(0.22, 0.16, 0.1), "rough": 0.88, "bump": 0.0, "grime": 0.5, "scale": 0.5, "weathering": 0.5, "photo_color": Pictures.of("res://assets/town/weathered_planks_color.jpg"), "photo_surface": Pictures.of("res://assets/town/weathered_planks_surface.png")}
		"bank":
			# earth thrown up and left a season: settled smooth, gone over with
			# moss and thin grass (berms, the mound over a dugout)
			return {"pattern": EARTH, "col_a": Color(0.3, 0.28, 0.18), "col_b": Color(0.2, 0.19, 0.12), "rough": 0.97, "bump": 0.45, "grime": 0.0, "scale": 0.6}
		"earth":
			return {"pattern": EARTH, "col_a": Color(0.33, 0.26, 0.17), "col_b": Color(0.22, 0.17, 0.11), "rough": 0.97, "bump": 1.6, "grime": 0.0}
		"alpine_stone":
			# (Res.alpine_stone's own skin, brought to whatever colour of stone)
			return {"pattern": SCANNED, "col_a": Color(0.44, 0.43, 0.39), "photo_mean": SCAN_STONE, "rough": 0.95, "metal": 0.0, "bump": 0.0, "grime": 0.0,
				"photo_color": Pictures.of("res://assets/scans/stones_color.jpg"), "photo_surface": Pictures.of("res://assets/scans/stones_surface.png")}
		"fieldstone":
			# a dry-laid or pointed field-stone wall (a garden's, a field's):
			# random rubble, grey and brown stones, the mortar darker
			return {"pattern": WEATHERED_PHOTO, "photo_mean": PHOTO_MEAN.get_meta("field_stones"), "col_a": Color(0.58, 0.55, 0.49), "col_b": Color(0.4, 0.38, 0.34), "col_c": Color(0.5, 0.45, 0.37), "rough": 0.93, "grime": 0.7, "bump": 0.0, "scale": 0.6667, "weathering": 0.4, "photo_color": Pictures.of("res://assets/town/field_stones_color.jpg"), "photo_surface": Pictures.of("res://assets/town/field_stones_surface.png")}
		"ruin_core":
			# the broken core of a ruin's wall between its leaves (Structure.
			# _ruin_core): broken brick or rubble packed in lime, smaller than
			# a field wall's stones, the dark between them the gaps it left
			return {"pattern": FIELDSTONE, "col_a": Color(0.5, 0.46, 0.41), "col_b": Color(0.42, 0.39, 0.35), "col_c": Color(0.46, 0.36, 0.3), "rough": 0.96, "bump": 2.2, "grime": 0.3, "scale": 2.6}
		"fieldstone_cope":
			# the stones on edge along a field-stone wall's top (BuildingWalls.
			# cock_and_hen), each skinned with a stone out of the wall's own picture
			return {"pattern": SCANNED, "col_a": Color(0.58, 0.55, 0.49), "col_b": Color(0.4, 0.38, 0.34), "col_c": Color(0.5, 0.45, 0.37), "photo_mean": PHOTO_MEAN.get_meta("field_stones"), "rough": 0.93, "metal": 0.0, "bump": 0.0, "grime": 0.0,
				"photo_color": Pictures.of("res://assets/town/field_stones_color.jpg"), "photo_surface": Pictures.of("res://assets/town/field_stones_surface.png")}
		"fieldstone_cap":
			# the stones on edge along a field-stone wall's top (BuildingWalls.
			# cock_and_hen): the same stone with no joints drawn on it, since
			# each part is a stone of its own, its shade in its vertex colours
			return {"pattern": FIELDSTONE, "col_a": Color(0.58, 0.55, 0.49), "col_b": Color(0.4, 0.38, 0.34), "col_c": Color(0.5, 0.45, 0.37), "rough": 0.93, "bump": 1.6, "grime": 0.7, "seams": 0.0}
		"stone":
			return {"masonry": 0.8, "salts": 0.5, "pattern": WEATHERED_PHOTO, "photo_mean": PHOTO_MEAN.get_meta("rubble_wall"), "col_a": Color(0.58, 0.55, 0.5), "col_b": Color(0.42, 0.4, 0.36), "col_c": Color(0.5, 0.46, 0.4), "rough": 0.9, "grime": 0.7, "bump": 0.0, "scale": 0.5, "weathering": 0.4, "photo_color": Pictures.of("res://assets/town/rubble_wall_color.jpg"), "photo_surface": Pictures.of("res://assets/town/rubble_wall_surface.png")}
		"church_stone":
			# a church's walls: coursed rubble, the stones smaller and more
			# varied than a house's, a little lichen and grime in the joints
			return {"masonry": 0.7, "salts": 0.5, "pattern": WEATHERED_PHOTO, "photo_mean": PHOTO_MEAN.get_meta("rubble_wall"), "col_a": Color(0.58, 0.55, 0.5), "col_b": Color(0.47, 0.44, 0.39), "col_c": Color(0.56, 0.5, 0.42), "rough": 0.92, "grime": 0.8, "bump": 0.0, "scale": 0.66, "weathering": 0.4, "photo_color": Pictures.of("res://assets/town/rubble_wall_color.jpg"), "photo_surface": Pictures.of("res://assets/town/rubble_wall_surface.png")}
		"rubble":
			return {"pattern": STONE, "col_a": Color(0.55, 0.52, 0.47), "col_b": Color(0.36, 0.34, 0.3), "col_c": Color(0.5, 0.33, 0.25), "rough": 0.95, "bump": 2.4, "grime": 0.5, "scale": 2.0}
		"roof_tile":
			return {"pattern": WEATHERED_PHOTO, "photo_mean": PHOTO_MEAN.get_meta("roof_tiles"), "col_a": Color(0.5, 0.22, 0.14), "rough": 0.9, "bump": 0.0, "grime": 0.0, "scale": 0.5, "local_space": true, "weathering": 0.7, "photo_color": Pictures.of("res://assets/town/roof_tiles_color.jpg"), "photo_surface": Pictures.of("res://assets/town/roof_tiles_surface.png")}
		"roof_concrete":
			return {"pattern": WEATHERED_PHOTO, "photo_mean": PHOTO_MEAN.get_meta("concrete_floor_01"), "col_a": Color(0.52, 0.5, 0.47), "rough": 0.95, "bump": 0.0, "grime": 0.0, "scale": 0.5, "local_space": true, "weathering": 1.0, "photo_color": Pictures.of("res://assets/town/concrete_floor_01_color.jpg"), "photo_surface": Pictures.of("res://assets/town/concrete_floor_01_surface.png")}
		"felt":
			# a flat roof's mineral felt: dull granules too fine to see from a
			# few metres, the faint mottling of a membrane laid in rolls and
			# weathered unevenly, no aggregate flecks, no joints
			return {"pattern": CONCRETE, "col_a": Color(0.34, 0.35, 0.33), "col_b": Color(0.24, 0.25, 0.23), "rough": 0.97, "bump": 0.7, "grime": 0.4, "pitting": 0.0, "seams": 0.0, "scale": 2.2}
		"fence_wood", "fence_rail":
			return {"pattern": WEATHERED_PHOTO, "photo_mean": PHOTO_MEAN.get_meta("weathered_planks"), "col_a": Color(0.5, 0.43, 0.33), "rough": 0.94, "bump": 0.0, "grime": 0.0, "scale": 0.5, "grain_horizontal": kind == "fence_rail", "weathering": 0.5, "photo_color": Pictures.of("res://assets/town/weathered_planks_color.jpg"), "photo_surface": Pictures.of("res://assets/town/weathered_planks_surface.png")}
		"fence_painted":
			# boards under paint gone chalky and thin: the grain shows through
			return {"pattern": WEATHERED_PHOTO, "photo_mean": PHOTO_MEAN.get_meta("weathered_planks"), "col_a": Color(0.8, 0.79, 0.74), "rough": 0.78, "bump": 0.0, "grime": 0.7, "scale": 0.5, "weathering": 0.55, "photo_color": Pictures.of("res://assets/town/weathered_planks_color.jpg"), "photo_surface": Pictures.of("res://assets/town/weathered_planks_surface.png")}
		"galvanised":
			# hot-dip galvanised tube and wire: dull spangled zinc, white rust in spots
			return {"pattern": PAINT, "col_a": Color(0.55, 0.56, 0.55), "col_b": Color(0.68, 0.68, 0.65), "rough": 0.55, "metal": 0.35, "bump": 0.2, "grime": 0.4, "rust": 0.12, "scale": 2.5}
		"fence_metal":
			return {"pattern": PAINT, "col_a": Color(0.6, 0.6, 0.6), "col_b": Color(0.28, 0.25, 0.21), "rough": 0.82, "metal": 0.35, "bump": 0.3, "grime": 0.65, "rust": 0.7, "scale": 1.7}
		"corrugated":
			return {"pattern": WEATHERED_PHOTO, "photo_mean": PHOTO_MEAN.get_meta("corrugated_sheet"), "ridged_sheet": true, "col_a": Color(0.5, 0.51, 0.49), "col_b": Color(0.42, 0.24, 0.12), "rough": 0.55, "metal": 0.5, "grime": 0.6, "bump": 0.0, "scale": 0.9259, "weathering": 0.4, "photo_color": Pictures.of("res://assets/town/corrugated_sheet_color.jpg"), "photo_surface": Pictures.of("res://assets/town/corrugated_sheet_surface.png")}
		"canvas":
			return {"pattern": WEATHERED_PHOTO, "photo_mean": PHOTO_MEAN.get_meta("tent_canvas"), "col_a": Color(0.36, 0.38, 0.25), "col_b": Color(0.28, 0.3, 0.2), "rough": 0.95, "grime": 0.5, "bump": 0.0, "scale": 0.8, "weathering": 0.3, "photo_color": Pictures.of("res://assets/town/tent_canvas_color.jpg"), "photo_surface": Pictures.of("res://assets/town/tent_canvas_surface.png")}
		"canvas_white":
			return {"pattern": WEATHERED_PHOTO, "photo_mean": PHOTO_MEAN.get_meta("tent_canvas"), "col_a": Color(0.85, 0.84, 0.79), "col_b": Color(0.7, 0.68, 0.62), "rough": 0.95, "grime": 0.5, "bump": 0.0, "scale": 0.8, "weathering": 0.3, "photo_color": Pictures.of("res://assets/town/tent_canvas_color.jpg"), "photo_surface": Pictures.of("res://assets/town/tent_canvas_surface.png")}
		"charred":
			# timber the fire went through (a ruin's frame and boards,
			# Structure._ruin_timber): burned to charcoal, cracked across the
			# grain in blocks a few centimetres across, dull black with no
			# paint or metal left to shine
			return {"pattern": WEATHERED_PHOTO, "photo_mean": PHOTO_MEAN.get_meta("tree_bark_03"), "col_a": Color(0.05, 0.045, 0.04), "rough": 0.97, "matte": 0.97, "bump": 0.0, "grime": 0.0, "scale": 3.2, "weathering": 0.3, "photo_color": Pictures.of("res://assets/town/tree_bark_03_color.jpg"), "photo_surface": Pictures.of("res://assets/town/tree_bark_03_surface.png")}
		"bark":
			return {"faceted": true, "pattern": WEATHERED_PHOTO, "photo_mean": PHOTO_MEAN.get_meta("tree_bark_03"), "col_a": Color(0.32, 0.25, 0.18), "col_b": Color(0.18, 0.14, 0.1), "rough": 0.95, "bump": 0.0, "grime": 0.2, "scale": 1.1, "weathering": 0.5, "photo_color": Pictures.of("res://assets/town/tree_bark_03_color.jpg"), "photo_surface": Pictures.of("res://assets/town/tree_bark_03_surface.png")}
		"paint":
			return {"pattern": PAINT, "col_a": Color(0.6, 0.6, 0.6), "col_b": Color(0.38, 0.37, 0.35), "rough": 0.45, "metal": 0.15, "bump": 0.6, "grime": 0.7}
		"aircraft":
			# clean matte low-visibility grey, the panel lines left to the light
			return {"pattern": PAINT, "col_a": Color(0.5, 0.52, 0.54), "col_b": Color(0.44, 0.46, 0.48), "rough": 0.62, "metal": 0.2, "bump": 0.25, "grime": 0.0, "rust": 0.0}
		"metal_dark":
			return {"pattern": PAINT, "col_a": Color(0.17, 0.17, 0.17), "col_b": Color(0.35, 0.33, 0.3), "rough": 0.5, "metal": 0.6, "bump": 0.5, "grime": 0.3}
		"iron_black":
			# cast iron under coats of gloss black (a street bollard): the paint
			# is what shines, not the iron, so it's no metal but smooth, the sky
			# and the sun in it, a faint orange peel; where it's chipped is the
			# bollard's own business (BuildingFittings.bollard), not a pattern's;
			# the road's dust only a faint film round its foot, black paint
			# showing through it
			return {"pattern": PLAIN, "col_a": Color(0.12, 0.12, 0.125), "rough": 0.2, "metal": 0.0, "bump": 0.15, "grime": 0.3, "road_film": 0.3}
		"reflective":
			# retroreflective sheeting (a band round a bollard): beads of glass in
			# a white film, so a silvery white with a sheen by day, grubby,
			# scuffed through to the black paint under it (kept rougher than the
			# gloss paint the bounce light leaves alone: see SsgiFx)
			return {"pattern": PAINT, "col_a": Color(0.74, 0.75, 0.76), "col_b": Color(0.46, 0.46, 0.45), "rough": 0.28, "metal": 0.45, "bump": 0.1, "grime": 0.5, "rust": 0.0, "scale": 10.0}
		"burnt":
			# (the rust is a dull brown bloom, not flecks bright enough to read as embers)
			return {"pattern": PAINT, "col_a": Color(0.085, 0.08, 0.075), "col_b": Color(0.2, 0.17, 0.15), "rough": 0.9, "metal": 0.25, "bump": 1.2, "grime": 0.2, "rust": 0.12, "scale": 1.6}
		"burnt_debris":
			# torn-off skin and kit lying round a burnt-out vehicle: charred, rust-brown at the edges
			return {"pattern": PAINT, "col_a": Color(0.05, 0.045, 0.04), "col_b": Color(0.15, 0.09, 0.055), "rough": 0.95, "metal": 0.2, "bump": 1.0, "grime": 0.3, "rust": 0.1, "scale": 2.0}
		"abrams_scorched":
			# Ash catches on the hull plates while the steel fittings and rubber stay dark.
			return {"pattern": CAMO, "col_a": Color("383530"), "col_b": Color("51483f"), "col_c": Color("262628"), "col_d": Color("62594f"), "scale": 0.86, "rough": 0.87, "metal": 0.26, "bump": 0.72, "grime": 0.38, "local_space": true}
		"plain":
			return {"pattern": PLAIN, "col_a": Color(0.55, 0.55, 0.55), "rough": 0.85, "bump": 0.2, "grime": 0.3}
		"plain_dark":
			return {"pattern": PLAIN, "col_a": Color(0.18, 0.18, 0.18), "rough": 0.8, "bump": 0.2, "grime": 0.2}
		"sheeting":
			# a road sign's retroreflective sheeting (the SHEETING pattern): a
			# satin film with no paint to wear through to bare metal in patches
			# (its base dark enough that a sign's red tints to a deep red, not a
			# coral, and a blue to a deep blue)
			# (a trace of grime only so the shader finds the ground under it,
			# which the road spray it carries is measured from)
			# (its top film is a smooth acrylic: a sheen at a glancing angle)
			return {"pattern": SHEETING, "col_a": Color(0.4, 0.4, 0.4), "rough": 0.3, "bump": 0.0, "grime": 0.01}
		"aluminium":
			# a sign's mill-finish aluminium blank and its rails (the MILL
			# pattern): dull grey metal, its oxide mottled, the rolling marks
			# faint along it; nothing to rust or chip
			return {"pattern": MILL, "col_a": Color(0.58, 0.59, 0.6), "rough": 0.52, "metal": 0.35, "bump": 0.0, "grime": 0.5, "seams": 1.0}
		"sign_post":
			# the galvanised tube a sign stands on and the clamps that hold it:
			# the zinc gone dull and spangled, splashed dark toward the pavement
			return {"pattern": MILL, "col_a": Color(0.57, 0.57, 0.55), "rough": 0.68, "metal": 0.28, "bump": 0.0, "grime": 0.75, "seams": 0.0}
		"bronze":
			# cast bronze gone green with weather (a statue, a plaque): the
			# verdigris clouded with the darker bronze where the rain doesn't
			# wash it, and runs of it down the faces (concrete's stains and
			# streaks without its joints or pits, rather than paint's chips)
			return {"pattern": CONCRETE, "col_a": Color(0.27, 0.37, 0.31), "col_b": Color(0.12, 0.14, 0.1), "rough": 0.55, "metal": 0.35, "bump": 0.15, "grime": 0.4, "seams": 0.0, "pitting": 0.0, "scale": 3.2}
		"rubber_crumb":
			# A playground's wet-pour safety surface (BuildingPlay.surfacing):
			# its vertex colours carry the pour's colours, its zones and what
			# the years did to it, and their alpha how far feet wore it through
			# to the black base, so col_a is a pale neutral they darken.
			return {"pattern": RUBBER_CRUMB, "col_a": Color(0.7, 0.7, 0.7), "col_b": Color(0.86, 0.84, 0.8), "rough": 0.92, "bump": 0.9, "grime": 0.0, "scale": 1.0, "use_vcolor": true}
		"powder_coat":
			# a playground frame's polyester powder coat over galvanised tube:
			# matte, gone chalky where the sun gets at it, chipped through to the
			# zinc where it's knocked, mud splashed up its feet and rust round
			# them (kit_weather)
			return {"pattern": PAINT, "col_a": Color(0.6, 0.6, 0.6), "col_b": Color(0.42, 0.41, 0.39), "rough": 0.66, "metal": 0.0, "bump": 0.35, "grime": 0.35, "rust": 0.1, "scale": 3.0, "kit_weather": 1.0}
		"galv_kit":
			# a playground frame left bare galvanised: cool grey zinc with a
			# metal's sheen, its spangle in small brighter crystals (the
			# pattern's patches, a few centimetres across), dirt at its feet
			return {"pattern": PAINT, "col_a": Color(0.55, 0.57, 0.6), "col_b": Color(0.7, 0.72, 0.75), "rough": 0.42, "metal": 0.6, "bump": 0.2, "grime": 0.2, "rust": 0.06, "scale": 7.0, "kit_weather": 0.45}
		"hdpe":
			# moulded polyethylene board (a playground's panels, roofs and
			# animals): a dull waxy sheen, the colour right through it and
			# mottled where the mix swirled in the mould, gone chalky on top,
			# splashed low down (kit_weather)
			return {"pattern": PLAIN, "col_a": Color(0.6, 0.6, 0.6), "rough": 0.52, "bump": 0.15, "grime": 0.3, "kit_weather": 0.9, "kit_rust": 0.0}
		"stainless":
			# a slide's polished stainless chute: bright, smooth, the sky in it,
			# fine lengthwise scratches dulling it a little
			return {"pattern": PLAIN, "col_a": Color(0.72, 0.73, 0.75), "rough": 0.16, "metal": 0.95, "bump": 0.05, "grime": 0.15}
		"landing_mat":
			# AM-2 aluminium landing mat under its dark olive non-skid coat, for a
			# forward helipad: the pattern lays its panels and paints the pad in
			# the pad's own frame (col_b the paint, col_c the bare metal where
			# the coat's worn through, col_d the dust blown over it, and the
			# sand coat of a panel swapped in from a desert mat)
			return {"pattern": LANDING_MAT, "col_a": Color(0.19, 0.2, 0.135), "col_b": Color(0.7, 0.69, 0.64), "col_c": Color(0.66, 0.67, 0.66), "col_d": Color(0.6, 0.53, 0.43), "rough": 0.92, "metal": 0.05, "bump": 0.85, "grime": 0.0, "local_space": true}
		"pad_concrete":
			# an old concrete helipad, cracked, spalled and patched (the same
			# pattern's other half: col_c the newer concrete of its repairs)
			return {"pattern": PAD_CONCRETE, "photo_mean": PHOTO_MEAN.get_meta("concrete_floor_01"), "photo_color": Pictures.of("res://assets/town/concrete_floor_01_color.jpg"), "col_a": Color(0.39, 0.37, 0.33), "col_b": Color(0.72, 0.7, 0.62), "col_c": Color(0.45, 0.43, 0.39), "col_d": Color(0.6, 0.53, 0.43), "rough": 0.92, "bump": 0.8, "grime": 0.0, "local_space": true}
		"gravel":
			# crushed stone graded and rolled for a pad's bed, gone dusty
			return {"pattern": EARTH, "col_a": Color(0.5, 0.46, 0.4), "col_b": Color(0.36, 0.33, 0.28), "rough": 0.96, "bump": 1.2, "grime": 0.0, "scale": 2.2}
		"debris":
			# what a wall comes down as between its bricks: mortar, dust and
			# chips, loose as gravel
			return {"pattern": WEATHERED_PHOTO, "photo_mean": PHOTO_MEAN.get_meta("gravel_floor_02"), "col_a": Color(0.5, 0.46, 0.41), "col_b": Color(0.36, 0.33, 0.28), "rough": 0.96, "bump": 0.0, "grime": 0.0, "scale": 0.8, "weathering": 0.6, "photo_color": Pictures.of("res://assets/town/gravel_floor_02_color_height.png"), "photo_surface": Pictures.of("res://assets/town/gravel_floor_02_surface.png")}
		"beacon":
			# the lens of a lamp that is simply on by night (a helipad's edge
			# lights): amber glass by day, a steady glow as the light goes
			return {"pattern": PLAIN, "col_a": Color(0.62, 0.46, 0.12), "col_c": Color(1.3, 0.9, 0.3), "rough": 0.2, "metal": 0.0, "bump": 0.0, "grime": 0.0, "lit": 2.0, "snow_hold": 0.0}
		"bladder":
			# a collapsible fuel tank's rubberised fabric: matte, near black,
			# its folds and the dust settled on it
			return {"pattern": CANVAS, "col_a": Color(0.125, 0.13, 0.115), "col_b": Color(0.085, 0.09, 0.08), "rough": 0.84, "bump": 0.5, "grime": 0.6, "scale": 1.5}
		"tyre_paint":
			# white paint brushed over an old tyre (a militia's helipad marks its
			# edge with them): chalky, flaking off to the black rubber
			return {"pattern": PAINT, "col_a": Color(0.8, 0.8, 0.77), "col_b": Color(0.06, 0.06, 0.06), "rough": 0.82, "metal": 0.0, "bump": 0.8, "grime": 0.6, "scale": 3.0}
		"rubber":
			return {"pattern": PLAIN, "col_a": Color(0.07, 0.07, 0.07), "rough": 0.85, "bump": 0.3, "grime": 0.4}
		"straw":
			# baled straw: the fibres streaked round the roll, gold and paler
			return {"pattern": BARK, "col_a": Color(0.76, 0.64, 0.38), "col_b": Color(0.56, 0.45, 0.25), "scale": 2.2, "rough": 0.97, "bump": 1.4, "grime": 0.3, "local_space": true}
		"film":
			# stretched plastic film (silage wrap): smooth, a soft sheen
			return {"pattern": PLAIN, "col_a": Color(0.08, 0.08, 0.08), "rough": 0.38, "bump": 0.1, "grime": 0.35}
		"glass":
			return {"pattern": PLAIN, "col_a": Color(0.08, 0.1, 0.12), "rough": 0.08, "metal": 0.4, "bump": 0.0, "grime": 0.0, "snow_hold": 0.0, "fire_glass": 1.0, "interior_rooms": true}
		"glass_open", "window_open_lit":
			# where a pane has gone: the room behind it, with no glass between
			# to darken it or mirror the street (WindowRooms.opening); lit, the
			# lamp in the room shows through the hole as through the glass
			var open := {"pattern": PLAIN, "col_a": Color(0, 0, 0), "rough": 1.0, "metal": 0.0, "bump": 0.0, "grime": 0.0, "snow_hold": 0.0, "fire_glass": 1.0, "interior_rooms": true, "room_open": true}
			if kind == "window_open_lit":
				open["col_c"] = Color(1.1, 0.66, 0.3)
				open["lit"] = 1.0
			return open
		"glass_blind":
			# a window with a venetian blind let down behind it: the glass's
			# sheen lying over the slats, a couple of inches apart (the wood
			# pattern's boards, scaled down: the line between each fades out
			# with distance), dimmer than a slat out in the open would be
			# (each slat a little lighter or darker than the next, as they
			# tilt and catch the light from the room a little differently;
			# one colour, so no grain: they're painted aluminium, not wood)
			return {"pattern": WOOD, "col_a": Color(0.41, 0.41, 0.39), "col_b": Color(0.41, 0.41, 0.39), "scale": 4.0, "rough": 0.08, "metal": 0.4, "bump": 0.0, "grime": 0.0, "snow_hold": 0.0, "fire_glass": 1.0}
		"armor_glass":
			# ballistic glass: laminated blocks a hand thick, green-dark through
			# their depth, scuffed and filmed with dust out in the field
			# (and, like any glass, too slick and upright to hold the snow)
			return {"pattern": PLAIN, "col_a": Color(0.05, 0.075, 0.065), "rough": 0.16, "metal": 0.0, "bump": 0.0, "grime": 0.0, "snow_hold": 0.0}
		"window_lit":
			# the same glass with a lamp on in the room behind it (see `lit`)
			# (a room lamp seen through glass and curtains: warm, and at its
			# brightest only just over the glow threshold, so a window gleams
			# rather than flares)
			return {"pattern": PLAIN, "col_a": Color(0.08, 0.1, 0.12), "col_c": Color(1.1, 0.66, 0.3), "rough": 0.08, "metal": 0.4, "bump": 0.0, "grime": 0.0, "lit": 1.0, "snow_hold": 0.0, "fire_glass": 1.0, "interior_rooms": true}
		"track":
			return {"pattern": TRACK, "col_a": Color(0.13, 0.12, 0.11), "col_b": Color(0.3, 0.27, 0.23), "rough": 0.7, "metal": 0.5, "bump": 2.0, "grime": 0.5, "local_space": true}
		"camo_army":
			return {"pattern": CAMO, "col_a": Color(0.4, 0.4, 0.3), "col_b": Color(0.33, 0.35, 0.25), "col_c": Color(0.43, 0.38, 0.28), "col_d": Color(0.25, 0.24, 0.19), "scale": 10.0, "rough": 0.92, "bump": 0.5, "grime": 0.3, "local_space": true}
		"camo_rebel":
			return {"pattern": CAMO, "col_a": Color(0.5, 0.45, 0.34), "col_b": Color(0.42, 0.36, 0.26), "col_c": Color(0.38, 0.37, 0.3), "col_d": Color(0.3, 0.26, 0.19), "scale": 8.0, "rough": 0.92, "bump": 0.5, "grime": 0.3, "local_space": true}
		"abrams_olive", "abrams_sand":
			var sand := kind == "abrams_sand"
			return {"pattern": CAMO, "col_a": Color("a29471") if sand else Color("707447"), "col_b": Color("918060") if sand else Color("514a35"), "col_c": Color("ae9d7c") if sand else Color("393e30"), "col_d": Color("978665") if sand else Color("939068"), "scale": 0.60, "rough": 0.82, "metal": 0.12, "bump": 0.52, "grime": 0.72, "local_space": true}
		"camo_tank":
			return {"pattern": CAMO, "col_a": Color(0.3, 0.32, 0.23), "col_b": Color(0.27, 0.29, 0.21), "col_c": Color(0.31, 0.29, 0.22), "col_d": Color(0.21, 0.21, 0.17), "scale": 0.7, "rough": 0.68, "metal": 0.25, "bump": 0.6, "grime": 0.9, "local_space": true}
		"camo_gulf":
			# the Iraqi army's desert sand (the Battles campaign): a flat pale
			# coat sprayed over the factory green, faded and sand-scoured
			return {"pattern": CAMO, "col_a": Color(0.56, 0.485, 0.345), "col_b": Color(0.53, 0.455, 0.32), "col_c": Color(0.585, 0.51, 0.37), "col_d": Color(0.47, 0.42, 0.3), "scale": 0.7, "rough": 0.82, "metal": 0.12, "bump": 0.6, "grime": 0.9, "local_space": true}
		"camo_ru":
			# the Russian Army's protective green (4BO): one flat colour from
			# the factory, the mottling only fading and touch-up paint
			return {"pattern": CAMO, "col_a": Color(0.25, 0.3, 0.18), "col_b": Color(0.24, 0.29, 0.175), "col_c": Color(0.26, 0.305, 0.185), "col_d": Color(0.23, 0.275, 0.165), "scale": 0.7, "rough": 0.7, "metal": 0.22, "bump": 0.6, "grime": 0.9, "local_space": true}
		"camo_tank_rebel":
			return {"pattern": CAMO, "col_a": Color(0.46, 0.42, 0.32), "col_b": Color(0.41, 0.37, 0.28), "col_c": Color(0.44, 0.39, 0.29), "col_d": Color(0.32, 0.29, 0.22), "scale": 0.6, "rough": 0.68, "metal": 0.25, "bump": 0.6, "grime": 0.9, "local_space": true}
		"fabric":
			return {"pattern": CANVAS, "col_a": Color(0.6, 0.6, 0.6), "col_b": Color(0.48, 0.48, 0.48), "scale": 3.0, "rough": 0.95, "bump": 0.4, "grime": 0.2, "local_space": true}
		"hesco":
			return {"pattern": HESCO, "col_a": Color(0.6, 0.55, 0.42), "col_b": Color(0.4, 0.35, 0.26), "col_c": Color(0.22, 0.21, 0.2), "rough": 0.95, "bump": 1.6, "grime": 0.8}
		"hesco_cell":
			# one filled HESCO cell (a mesh of its own): the geotextile behind the
			# welded mesh, no cell seams (the cell's own edges are the seams)
			return {"pattern": HESCO, "col_a": Color(0.6, 0.55, 0.42), "col_b": Color(0.42, 0.37, 0.27), "col_c": Color(0.24, 0.23, 0.21), "rough": 0.95, "bump": 1.4, "grime": 1.0, "cell_w": 0.0}
		"precast":
			# precast and cast-in-place defence concrete: smooth formwork faces,
			# weathered and rain-streaked, none of the pitting of old walls
			return {"pattern": WEATHERED_PHOTO, "photo_mean": PHOTO_MEAN.get_meta("cast_concrete"), "col_a": Color(0.56, 0.55, 0.52), "col_b": Color(0.38, 0.37, 0.34), "rough": 0.88, "grime": 0.85, "seams": 0.0, "bump": 0.0, "scale": 0.4, "weathering": 0.4, "photo_color": Pictures.of("res://assets/town/cast_concrete_color.jpg"), "photo_surface": Pictures.of("res://assets/town/cast_concrete_surface.png")}
		"mortar_bed":
			# sand-and-cement mortar filled flush round a bollard's foot where
			# the slabs were cut for it: coarse, mottled where it dried
			# unevenly, the street's dirt worked into it
			return {"pattern": CONCRETE, "col_a": Color(0.34, 0.345, 0.35), "col_b": Color(0.22, 0.22, 0.215), "rough": 0.95, "bump": 1.0, "grime": 0.25, "pitting": 0.0, "seams": 0.0, "scale": 12.0}
		"shuttered":
			# concrete cast in place against plank formwork (a pillbox): the
			# boards' print on its walls, a warmer grey, weathered and dirtied
			return {"pattern": CONCRETE, "col_a": Color(0.58, 0.56, 0.52), "col_b": Color(0.42, 0.41, 0.37), "rough": 0.9, "bump": 0.8, "grime": 0.9, "pitting": 0.06, "seams": 0.0, "boards": 1.0}
		"trim":
			# the trim sheet's strips (TrimSheet): chipped cast concrete and
			# worn painted steel, each brought to one grey for the part's colour
			return {"pattern": SCANNED, "col_a": SCAN_PLAIN, "photo_mean": SCAN_PLAIN, "rough": 0.85, "metal": 0.0, "bump": 0.0, "grime": 0.35,
				"photo_color": Pictures.of("res://assets/town/trim_sheet_color.jpg"), "photo_surface": Pictures.of("res://assets/town/trim_sheet_surface.png")}
		"rust_steel":
			return {"pattern": PAINT, "col_a": Color(0.32, 0.2, 0.12), "col_b": Color(0.22, 0.2, 0.18), "rough": 0.85, "metal": 0.35, "bump": 1.0, "grime": 0.5, "rust": 1.0}
		"wire":
			# new galvanised barbed and razor wire: bright zinc, a little dulled
			return {"pattern": PAINT, "col_a": Color(0.5, 0.51, 0.49), "col_b": Color(0.58, 0.58, 0.55), "rough": 0.58, "metal": 0.6, "bump": 0.0, "grime": 0.15, "rust": 0.06, "scale": 4.0}
		"wire_rust":
			# wire left out for years: the zinc gone, rusted through to a flaky brown
			return {"pattern": PAINT, "col_a": Color(0.25, 0.14, 0.08), "col_b": Color(0.36, 0.21, 0.11), "rough": 0.9, "metal": 0.15, "bump": 0.0, "grime": 0.3, "rust": 1.0, "scale": 4.0}
		"wire_military":
			# the armies' issue wire: dull, dark and olive-grey, no shine to give it away
			return {"pattern": PAINT, "col_a": Color(0.31, 0.32, 0.27), "col_b": Color(0.38, 0.38, 0.32), "rough": 0.72, "metal": 0.3, "bump": 0.0, "grime": 0.3, "rust": 0.18, "scale": 4.0}
		"scan":
			# things scanned with their own skin (assets/scans, baked by
			# tools/generated/bake_scans.py): the picture as it is, or, where a
			# scan's paint was taken out to a light grey, in the part's colour
			return {"pattern": SCANNED, "col_a": SCAN_PLAIN, "photo_mean": SCAN_PLAIN, "rough": 0.9, "metal": 0.0, "bump": 0.0, "grime": 0.35,
				"photo_color": Pictures.of("res://assets/scans/field_color.jpg"), "photo_surface": Pictures.of("res://assets/scans/field_surface.png")}
		"spade":
			# an engineer's spade (SoldierModel.spade), worn steel on an ash shaft
			return {"pattern": SCANNED, "col_a": Color(0.7, 0.7, 0.7), "photo_mean": Color(1, 1, 1), "rough": 0.7, "metal": 0.0, "bump": 0.0, "grime": 0.2,
				"photo_color": Pictures.of("res://assets/scans/spade_color.jpg"), "photo_surface": Pictures.of("res://assets/scans/spade_surface.png")}
		"wall_picture":
			# the pictures on a house's walls, a sheet of sixteen (BuildingFurnishings.picture),
			# yellowed under their varnish
			return {"pattern": SCANNED, "col_a": SCAN_PLAIN * 0.55, "photo_mean": SCAN_PLAIN, "rough": 0.6, "metal": 0.0, "bump": 0.0, "grime": 0.0, "snow_hold": 0.0,
				"photo_color": Pictures.of("res://assets/town/wall_pictures.jpg")}
		"upholstery":
			# a settee's cloth: a close weave, kept indoors
			return {"pattern": WEATHERED_PHOTO, "photo_mean": PHOTO_MEAN.get_meta("tent_canvas"), "col_a": Color(0.72, 0.72, 0.72), "col_b": Color(0.72, 0.72, 0.72), "rough": 0.97, "grime": 0.0, "bump": 0.0, "scale": 1.7, "weathering": 0.0, "snow_hold": 0.0, "photo_color": Pictures.of("res://assets/town/tent_canvas_color.jpg"), "photo_surface": Pictures.of("res://assets/town/tent_canvas_surface.png")}
		"scan_bag", "scan_sack":
			# a filled sandbag (tools/sandbag.py), its hessian brought to the cloth's own colour
			# (scan_bag: drawn as instances, each its own shade: SandbagWalls)
			return {"pattern": SCANNED, "col_a": Color(0.5, 0.45, 0.33), "photo_mean": SCAN_SACK, "rough": 0.97, "metal": 0.0, "bump": 0.0, "grime": 0.45,
				"photo_color": Pictures.of("res://assets/scans/sandbag_color.jpg"), "photo_surface": Pictures.of("res://assets/scans/sandbag_surface.webp"), "use_vcolor": kind == "scan_bag"}
		"canvas_l":
			return {"pattern": CANVAS, "col_a": Color(0.42, 0.4, 0.29), "col_b": Color(0.33, 0.31, 0.22), "scale": 4.0, "rough": 0.95, "bump": 0.6, "grime": 0.2, "local_space": true}
		"suit":
			# close-woven uniform cloth (a combat shirt, a field jacket): a faint
			# weave and soft folds, a little sheen
			return {"pattern": CANVAS, "col_a": Color(0.5, 0.5, 0.5), "col_b": Color(0.43, 0.43, 0.43), "scale": 5.0, "rough": 0.78, "bump": 0.35, "grime": 0.3, "local_space": true, "snow_hold": 0.3}
		"armor":
			# moulded armour and helmet shells: smooth, matte, scuffed
			return {"pattern": PLAIN, "col_a": Color(0.5, 0.5, 0.5), "rough": 0.58, "bump": 0.25, "grime": 0.25, "local_space": true, "snow_hold": 0.35}
		"webbing":
			return {"pattern": CANVAS, "col_a": Color(0.2, 0.2, 0.2), "col_b": Color(0.16, 0.16, 0.16), "scale": 6.0, "rough": 0.9, "bump": 0.5, "grime": 0.2, "local_space": true, "snow_hold": 0.3}
		"wood_l":
			return {"pattern": WOOD, "col_a": Color(0.3, 0.2, 0.12), "col_b": Color(0.2, 0.13, 0.08), "scale": 3.0, "rough": 0.6, "bump": 0.4, "grime": 0.0, "local_space": true}
		"skin":
			return {"pattern": SKIN, "col_a": Color(0.8, 0.62, 0.5), "rough": 0.6, "bump": 0.0, "grime": 0.0, "local_space": true}
		"gunmetal":
			return {"pattern": PAINT, "col_a": Color(0.15, 0.15, 0.145), "col_b": Color(0.36, 0.35, 0.33), "rough": 0.52, "metal": 0.55, "bump": 0.35, "grime": 0.0, "local_space": true, "scale": 3.0}
		"boot":
			return {"pattern": CANVAS, "col_a": Color(0.16, 0.13, 0.1), "col_b": Color(0.11, 0.09, 0.07), "scale": 6.0, "rough": 0.75, "bump": 0.4, "grime": 0.0, "local_space": true, "snow_hold": 0.0}
	return {"pattern": PLAIN, "col_a": Color(0.6, 0.6, 0.6), "rough": 0.85}
