class_name Pictures
extends RefCounted
## The photographs the materials are drawn with: brick, plaster, asphalt,
## bark, the sky. A script that preloads a picture holds it from the moment it
## compiles, in every process that compiles it, and a battle's host compiles
## them all while drawing nothing: 138 MB of pictures in its memory for no
## one. So they're asked for here, and read only where there's a view. The menu
## has them read on the loader's threads (World.view_assets), and a view takes
## the lot as it's built (hold), so none is read in the middle of a battle.

const FILES: Array[String] = [
	"res://assets/foliage/broadleaf.png",
	"res://assets/foliage/fir.png",
	"res://assets/foliage/twigs.png",
	"res://assets/foliage/woodland/rock_moss_set_01-color.png",
	"res://assets/foliage/woodland/rock_moss_set_01-surface.png",
	"res://assets/gear/gear_color.jpg",
	"res://assets/gear/gear_surface.png",
	"res://assets/scans/field_color.jpg",
	"res://assets/scans/field_surface.png",
	"res://assets/scans/stones_color.jpg",
	"res://assets/scans/stones_surface.png",
	"res://assets/sky/cloud_detail.png",
	"res://assets/sky/cloud_shape.png",
	"res://assets/sky/kloofendal_partly_cloudy_2k.hdr",
	"res://assets/terrain/aerial_grass_rock_color_height.png",
	"res://assets/terrain/rock_face_03_color_height.png",
	"res://assets/town/aerial_asphalt_01_color.jpg",
	"res://assets/town/brick_wall_001_color.jpg",
	"res://assets/town/brick_wall_001_surface.png",
	"res://assets/town/cast_concrete_color.jpg",
	"res://assets/town/cast_concrete_surface.png",
	"res://assets/town/concrete_floor_01_color.jpg",
	"res://assets/town/concrete_floor_01_surface.png",
	"res://assets/town/concrete_pavement_color.jpg",
	"res://assets/town/concrete_pavement_surface.png",
	"res://assets/town/corrugated_sheet_color.jpg",
	"res://assets/town/corrugated_sheet_surface.png",
	"res://assets/town/field_stones_color.jpg",
	"res://assets/town/field_stones_surface.png",
	"res://assets/town/gravel_floor_02_color_height.png",
	"res://assets/town/gravel_floor_02_surface.png",
	"res://assets/town/leafy_grass_color.jpg",
	"res://assets/town/leafy_grass_surface.png",
	"res://assets/town/painted_timber_color.jpg",
	"res://assets/town/painted_timber_surface.png",
	"res://assets/town/plastered_wall_color.jpg",
	"res://assets/town/plastered_wall_surface.png",
	"res://assets/town/road_damaged_clean_color.jpg",
	"res://assets/town/road_damaged_clean_surface.png",
	"res://assets/town/roof_tiles_color.jpg",
	"res://assets/town/roof_tiles_surface.png",
	"res://assets/town/rubble_wall_color.jpg",
	"res://assets/town/rubble_wall_surface.png",
	"res://assets/town/tent_canvas_color.jpg",
	"res://assets/town/tent_canvas_surface.png",
	"res://assets/town/tree_bark_03_color.jpg",
	"res://assets/town/tree_bark_03_surface.png",
	"res://assets/town/trim_sheet_color.jpg",
	"res://assets/town/trim_sheet_surface.png",
	"res://assets/town/weathered_planks_color.jpg",
	"res://assets/town/weathered_planks_surface.png",
	"res://assets/vehicles/abrams-numbers.png",
	"res://assets/vfx/gun/flash_0.png",
	"res://assets/vfx/gun/flash_1.png",
	"res://assets/vfx/gun/flash_2.png",
	"res://assets/vfx/gun/smoke_0.png",
	"res://assets/vfx/gun/smoke_1.png",
]

static var _held: Dictionary[String, Texture2D] = {}
## (materials are also made on the threads that build models: Structure's jobs)
static var _lock := Mutex.new()


static func of(path: String) -> Texture2D:
	_lock.lock()
	var picture: Texture2D = _held.get(path)
	_lock.unlock()
	if picture == null:
		picture = load(path)  # (not under the lock: the loader may need the thread that's waiting for it)
		_lock.lock()
		_held[path] = picture
		_lock.unlock()
	return picture


## All of them, read now if they weren't yet.
static func hold() -> void:
	for path in FILES:
		of(path)


## Whether the loader's threads have read them all (the menu's: until then,
## asking for one would hold up its frame).
static func ready() -> bool:
	if _held.size() == FILES.size():
		return true
	for path in FILES:
		if not _held.has(path) and not ResourceLoader.has_cached(path):
			return false
	hold()
	return true
