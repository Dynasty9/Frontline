class_name SettingOptions
extends RefCounted
## Option order matches the stored indices. The console accepts these names
## on every platform, even when the display uses a machine-specific name.

const LABELS := {
	"shadows": ["Off", "Low", "High", "Ultra"],
	"aa": ["Off", "FXAA", "MSAA 2x", "MSAA 4x", "TAA", "SMAA", "MSAA 2x + SMAA", "MSAA 4x + SMAA"],
	"grass": ["Off", "Sparse", "Dense"],
	"wildlife": ["Off", "Some", "Plenty"],
	"effects": ["Low", "Medium", "High"],
	"mountain_clouds": ["Off", "Low", "Medium", "High", "Ultra"],
	"water": ["Low", "Medium", "High", "Ultra"],
	"fps_cap": ["Unlimited", "60", "120", "144", "240"],
	"perf": ["Off", "FPS", "Compact", "Full breakdown"],
	"ao_q": ["Low", "Medium", "High", "Ultra"],
	"upscaler": ["Bilinear", "AMD FSR 1", "AMD FSR 2"],
	"lod": ["Near", "Medium", "Far"],
	"aniso": ["Off", "2x", "4x", "8x", "16x"],
	"window": ["Windowed", "Borderless fullscreen", "Exclusive fullscreen"],
	"look": ["Natural", "Cinematic", "Vivid", "Warm film", "Cold steel", "Bleached war film", "Black & white"],
	"tonemap": ["AgX (filmic, default)", "ACES", "Filmic", "Reinhard"],
	"mmb_mode": ["Turn and tilt", "Pan (grab the map)"],
	"scroll_mode": ["Pan (grab the map)", "Zoom"],
	"minimap_size": ["Small", "Medium", "Large"],
	"light_shadows": ["Off", "Nearest 2", "Nearest 6"],
	"motion_blur": ["Off", "Objects", "Objects + camera"],
	"light_probes": ["Off", "Low", "High"],
	"ssgi": ["Off", "Medium", "High"],
}


static func upscaler_labels(has_metalfx: bool) -> Array:
	var names: Array = LABELS.upscaler.duplicate()
	if has_metalfx:
		names[1] = "Apple MetalFX"
	return names


static func label(key: String, value: int) -> String:
	var names: Array = LABELS.get(key, [])
	return names[value] if value >= 0 and value < names.size() else str(value)
