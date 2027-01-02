extends Node
## Puts the Mac release's compiled shaders where the engine looks for them,
## once after each update.
##
## Without them a Mac compiles every shader itself, which made the first battle
## after an update take minutes. Exported the engine's way they are 500 MB that
## no download can squeeze: each version of each shader is compressed by itself.
## The release carries them packed together instead (tools/shader_archive.py), a
## fifth of that. Each was opened up first, so here each is compressed again as
## the engine does it, which gives back the very same bytes.
##
## They go in the engine's own cache in the game's data folder, where a shader
## is looked for first. One that is missing there, or doesn't fit, is compiled
## as it always was: so a game without the archive, or on a macOS too old for
## it, still runs.

const ARCHIVE := "res://assets/compiled_shaders/metal.shaders"
const CACHE := "user://shader_cache"
## Which archive the cache was filled from, and with which files.
const MARKER := "unpacked.json"
const MAGIC := "FLSH"
const VERSION := 1
const HEAD := 32
## Blocks opened at a time: each takes up to 250 MB while it is.
const AT_ONCE := 4
## The libraries are made for this macOS and later.
const OLDEST_MACOS := 14


func _init() -> void:
	if not OS.has_feature("macos") or not OS.has_feature("template") or DisplayServer.get_name() == "headless":
		return
	if RenderingServer.get_current_rendering_driver_name() != "metal" or int(OS.get_version().get_slice(".", 0)) < OLDEST_MACOS:
		return
	var started := Time.get_ticks_msec()
	var put := unpack(ARCHIVE, CACHE)
	if put >= 0:
		print("Compiled shaders: %d files unpacked in %d ms" % [put, Time.get_ticks_msec() - started])


## Fills `cache` from `archive` and clears away what an older one left there.
## Returns how many files it wrote, or -1 when there was nothing to do.
static func unpack(archive: String, cache: String) -> int:
	var f := FileAccess.open(archive, FileAccess.READ)
	if f == null or f.get_buffer(4).get_string_from_ascii() != MAGIC or f.get_32() != VERSION:
		return -1
	var id := f.get_buffer(16).hex_encode()
	var before := _marker(cache)
	if String(before.get("id", "")) == id:
		return -1
	var raw := f.get_32()
	var index: Variant = JSON.parse_string(f.get_buffer(f.get_32()).decompress(raw, FileAccess.COMPRESSION_ZSTD).get_string_from_utf8())
	if not index is Array:
		return -1
	var blocks: Array = index
	var start := f.get_position()
	f.close()
	var held: Array[String] = []
	for b: Dictionary in blocks:
		for file: Dictionary in b.files:
			held.append(String(file.path))
			DirAccess.make_dir_recursive_absolute(cache.path_join(String(file.path).get_base_dir()))
	var written: Array[int] = []
	written.resize(blocks.size())
	var task := WorkerThreadPool.add_group_task(func(i: int) -> void:
		written[i] = _unpack_block(archive, start, blocks[i], cache), blocks.size(), AT_ONCE, true, "Compiled shaders")
	WorkerThreadPool.wait_for_group_task_completion(task)
	for old: Variant in before.get("files", []):
		if not String(old) in held and not String(old).contains(".."):
			DirAccess.remove_absolute(cache.path_join(String(old)))
	var total := 0
	for n in written:
		total += n
	# (a disk that filled up: tried again at the next start)
	if total == held.size():
		var mark := FileAccess.open(cache.path_join(MARKER), FileAccess.WRITE)
		if mark != null:
			mark.store_string(JSON.stringify({"id": id, "files": held}))
	return total


static func _marker(cache: String) -> Dictionary:
	if not FileAccess.file_exists(cache.path_join(MARKER)):
		return {}
	var read: Variant = JSON.parse_string(FileAccess.get_file_as_string(cache.path_join(MARKER)))
	return read if read is Dictionary else {}


## One block's files: each is bytes as they are, then a source and its library
## compressed as one, over and over, and bytes as they are to end with.
static func _unpack_block(archive: String, start: int, block: Dictionary, cache: String) -> int:
	var f := FileAccess.open(archive, FileAccess.READ)
	if f == null:
		return 0
	f.seek(start + int(block.at))
	var raw := f.get_buffer(int(block.size)).decompress(int(block.raw), FileAccess.COMPRESSION_ZSTD)
	if raw.size() != int(block.raw):
		return 0
	var written := 0
	for file: Dictionary in block.files:
		var cuts: Array = file.cuts
		var out := PackedByteArray()
		for i in range(0, cuts.size() - 2, 6):
			out.append_array(_part(raw, cuts, i))
			var opened := _part(raw, cuts, i + 2)
			opened.append_array(_part(raw, cuts, i + 4))
			out.append_array(opened.compress(FileAccess.COMPRESSION_ZSTD))
		out.append_array(_part(raw, cuts, cuts.size() - 2))
		if out.size() != int(file.size):
			continue
		# (under another name first: a start cut short leaves no half a shader)
		var path := cache.path_join(String(file.path))
		var w := FileAccess.open(path + ".new", FileAccess.WRITE)
		if w == null or not w.store_buffer(out):
			continue
		w.close()
		if DirAccess.rename_absolute(path + ".new", path) == OK:
			written += 1
	return written


static func _part(raw: PackedByteArray, cuts: Array, i: int) -> PackedByteArray:
	return raw.slice(int(cuts[i]), int(cuts[i]) + int(cuts[i + 1]))
