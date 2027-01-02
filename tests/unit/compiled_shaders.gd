extends UnitTest
## The Mac release's compiled shaders, packed together for the download, come
## back as the engine's own cache files, once for each release
## (scripts/autoload/compiled_shaders.gd, tools/shader_archive.py).

const CompiledShaders := preload("res://scripts/autoload/compiled_shaders.gd")
const A := "Scene/one/a.metal.cache"
const B := "Scene/one/b.metal.cache"

var _root := ""


func before_each() -> void:
	super()
	_root = OS.get_temp_dir().path_join("frontline_shaders_%d" % Time.get_ticks_usec())
	DirAccess.make_dir_recursive_absolute(_root)


func after_each() -> void:
	_remove(_root)
	super()


func _remove(path: String) -> void:
	for f: String in DirAccess.get_files_at(path):
		DirAccess.remove_absolute(path.path_join(f))
	for d: String in DirAccess.get_directories_at(path):
		_remove(path.path_join(d))
	DirAccess.remove_absolute(path)


## A cache file as the engine writes one: a head, and a source with its library compressed.
func _cache_file(library: String) -> PackedByteArray:
	var out := "HEAD".to_ascii_buffer()
	out.append_array(("source " + library).to_ascii_buffer().compress(FileAccess.COMPRESSION_ZSTD))
	out.append_array("END".to_ascii_buffer())
	return out


## An archive of the files named, each with the library given for it.
func _archive(id: int, libraries: Dictionary[String, String]) -> String:
	var raw := "HEADENDsource ".to_ascii_buffer()
	var files: Array[Dictionary] = []
	for path: String in libraries:
		var library := libraries[path].to_ascii_buffer()
		files.append({"path": path, "size": _cache_file(libraries[path]).size(), "cuts": [0, 4, 7, 7, raw.size(), library.size(), 4, 3]})
		raw.append_array(library)
	var block := raw.compress(FileAccess.COMPRESSION_ZSTD)
	var index := JSON.stringify([{"at": 0, "size": block.size(), "raw": raw.size(), "files": files}]).to_utf8_buffer()
	var small := index.compress(FileAccess.COMPRESSION_ZSTD)
	var made := _root.path_join("%d.shaders" % id)
	var f := FileAccess.open(made, FileAccess.WRITE)
	f.store_buffer("FLSH".to_ascii_buffer())
	f.store_32(1)
	var which := PackedByteArray()
	which.resize(16)
	which[0] = id
	f.store_buffer(which)
	f.store_32(index.size())
	f.store_32(small.size())
	f.store_buffer(small)
	f.store_buffer(block)
	f.close()
	return made


func test_the_files_come_back_the_same_and_only_once() -> void:
	var archive := _archive(1, {A: "MTLB first", B: "MTLB second"})
	var cache := _root.path_join("cache")
	eq(CompiledShaders.unpack(archive, cache), 2, "both files were written")
	eq(FileAccess.get_file_as_bytes(cache.path_join(A)), _cache_file("MTLB first"), "the first is the engine's own file")
	eq(FileAccess.get_file_as_bytes(cache.path_join(B)), _cache_file("MTLB second"), "and the second")
	eq(CompiledShaders.unpack(archive, cache), -1, "the next start has nothing to do")


func test_an_update_clears_the_last_releases_files_and_no_others() -> void:
	var cache := _root.path_join("cache")
	CompiledShaders.unpack(_archive(1, {A: "MTLB first", B: "MTLB second"}), cache)
	var own := FileAccess.open(cache.path_join("Scene/one/own.metal.cache"), FileAccess.WRITE)
	own.store_string("compiled here")
	own.close()
	eq(CompiledShaders.unpack(_archive(2, {B: "MTLB third"}), cache), 1, "the update's one file was written")
	check(not FileAccess.file_exists(cache.path_join(A)), "the file it no longer has is gone")
	eq(FileAccess.get_file_as_bytes(cache.path_join(B)), _cache_file("MTLB third"), "the one it changed is the new one")
	check(FileAccess.file_exists(cache.path_join("Scene/one/own.metal.cache")), "what the engine compiled itself stays")


func test_a_release_without_an_archive_starts_as_before() -> void:
	eq(CompiledShaders.unpack(_root.path_join("none.shaders"), _root.path_join("cache")), -1, "nothing to unpack")
	check(not DirAccess.dir_exists_absolute(_root.path_join("cache")), "and nothing made")
