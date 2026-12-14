extends UnitTest
## Updating by patch (scripts/autoload/update_patch.gd): reading a release's
## manifest, finding this copy's files, and planning what to fetch.
## tests/update-patch.test.mjs has the game go through whole updates.

const Patch := preload("res://scripts/autoload/update_patch.gd")
const UpdaterScript := preload("res://scripts/autoload/updater.gd")


static func _manifest(version: String, files: Array, chunks: Array) -> Dictionary:
	return {"format": 1, "version": version, "platform": "linux", "pack": {"name": "Frontline-linux.pack", "size": 0, "sha256": ""}, "files": files, "chunks": chunks}


func test_a_manifest_the_game_cant_follow_is_refused() -> void:
	var good := _manifest("1.0.0", [{"path": "Frontline.exe", "size": 3, "sha256": "", "chunks": [0]}], [["a", 3, 0, 3]])
	check(not Patch.parse_manifest(JSON.stringify(good)).is_empty(), "A well-formed manifest must be read")
	check(Patch.parse_manifest("<html>Not found</html>").is_empty(), "A page that isn't a manifest must be refused")
	var newer := good.duplicate(true)
	newer.format = 2
	check(Patch.parse_manifest(JSON.stringify(newer)).is_empty(), "A manifest in a later format must be refused, not guessed at")
	var outside := good.duplicate(true)
	outside.files[0].path = "../../elsewhere"
	check(Patch.parse_manifest(JSON.stringify(outside)).is_empty(), "A file outside the game's folder must be refused")
	var dangling := good.duplicate(true)
	dangling.files[0].chunks = [4]
	check(Patch.parse_manifest(JSON.stringify(dangling)).is_empty(), "A file made of pieces the manifest doesn't list must be refused")


func test_each_systems_files_are_found_where_they_are_installed() -> void:
	var exe := "C:/Games/Frontline/Frontline.exe"
	check(Patch.installed_path("Frontline.exe", exe) == exe, "Windows: the executable")
	check(Patch.installed_path("frontline_sim.dll", exe) == "C:/Games/Frontline/frontline_sim.dll", "Windows: the library beside it")
	check(Patch.installed_path("LICENSE", exe) == "", "The licence isn't installed")
	# a copy the player renamed is still the release's executable
	check(Patch.installed_path("Frontline.x86_64", "/home/sam/frontline-game") == "/home/sam/frontline-game", "Linux: a renamed executable")
	var mac := "/Applications/Frontline 2.app/Contents/MacOS/Frontline"
	check(Patch.installed_path("Frontline.app/Contents/Resources/Frontline.pck", mac) == "/Applications/Frontline 2.app/Contents/Resources/Frontline.pck", "A Mac: inside the app, whatever it's called")
	check(Patch.installed_path("LICENSE", mac) == "", "A Mac: the licence beside the app isn't in it")


func test_the_older_releases_manifest_is_beside_the_newer_ones() -> void:
	var url := "https://github.com/Dynasty9/Frontline/releases/download/v2.7.0/Frontline-windows.manifest.json"
	check(Patch.manifest_url_for(url, "2.7.0", "2.6.1") == "https://github.com/Dynasty9/Frontline/releases/download/v2.6.1/Frontline-windows.manifest.json", "The other version's tag goes in the address")
	check(Patch.manifest_url_for("https://example.com/latest/manifest.json", "2.7.0", "2.6.1") == "", "An address without the tag gives none")


func test_a_release_says_where_its_patch_is() -> void:
	var entry := func(file: String) -> Dictionary: return {"name": file, "url": "https://x/v2.0.0/" + file, "size": 5, "sha256": "ab"}
	var ours := {"version": "2.0.0", "assets": {"windows": entry.call("Frontline-windows.zip")},
		"patches": {"windows": {"manifest": entry.call("Frontline-windows.manifest.json"), "pack": entry.call("Frontline-windows.pack")}}}
	var p: Dictionary = UpdaterScript.parse_release(ours, "windows").patch
	check(p == {"manifest": "https://x/v2.0.0/Frontline-windows.manifest.json", "digest": "sha256:ab", "pack": "https://x/v2.0.0/Frontline-windows.pack"}, "The matchmaker's release names the manifest and the pack: %s" % p)
	check((UpdaterScript.parse_release(ours, "linux").patch as Dictionary).is_empty(), "A platform without pieces has no patch")
	ours.erase("patches")
	check((UpdaterScript.parse_release(ours, "windows").patch as Dictionary).is_empty(), "A release from before patches has none")
	var asset := func(file: String) -> Dictionary: return {"name": file, "browser_download_url": "https://x/v2.0.0/" + file, "size": 5, "digest": "sha256:ab"}
	var github := {"tag_name": "v2.0.0", "assets": [asset.call("Frontline-windows.zip"), asset.call("Frontline-windows.manifest.json"), asset.call("Frontline-windows.pack"), asset.call("Frontline-linux.zip")]}
	check(UpdaterScript.parse_release(github, "windows").patch == p, "GitHub's own list of the release gives the same patch")
	check((UpdaterScript.parse_release(github, "linux").patch as Dictionary).is_empty(), "GitHub: a platform without pieces has no patch")


func test_only_the_pieces_this_copy_lacks_are_fetched_and_neighbours_share_a_request() -> void:
	var folder := ProjectSettings.globalize_path("user://patch-plan-test-%d" % Time.get_ticks_usec())
	DirAccess.make_dir_recursive_absolute(folder)
	var exe := folder.path_join("Frontline.x86_64")
	var mine := "aaaabbbbcccc".to_utf8_buffer()
	var file := FileAccess.open(exe, FileAccess.WRITE)
	file.store_buffer(mine)
	file.close()
	var sum := FileAccess.get_sha256(exe)
	var old := _manifest("1.0.0", [{"path": "Frontline.x86_64", "size": 12, "sha256": sum, "chunks": [0, 1, 2]}], [["a", 4, 0, 4], ["b", 4, 4, 4], ["c", 4, 8, 4]])
	# the new release keeps a and c, and has three new pieces: two side by side in its pack, one far off
	var far := 10 * 1024 * 1024
	var fresh := _manifest("1.0.1", [{"path": "Frontline.x86_64", "size": 20, "sha256": "", "chunks": [0, 1, 2, 3, 4]}],
		[["a", 4, 0, 4], ["x", 4, 4, 4], ["y", 4, 8, 4], ["c", 4, 12, 4], ["z", 4, far, 4]])
	var plan := Patch.plan(old, fresh, exe)
	check(plan.reused == 8 and plan.total == 20, "The two pieces already here are reused: %s of %s" % [plan.reused, plan.total])
	check(plan.requests == [[4, 12, [1, 2]], [far, far + 4, [4]]], "Neighbours go in one request, the far piece in its own: %s" % [plan.requests])
	check(plan.download == 12, "Twelve bytes are fetched: %s" % plan.download)
	check(plan.have["c"] == [exe, 8, 4], "A piece is copied from where the old manifest says it is: %s" % [plan.have.get("c")])
	var fetched := {}
	check(Patch.take(fresh, plan.requests[0], "xxxxyyyy".to_utf8_buffer(), fetched) and fetched[2] == "yyyy".to_utf8_buffer(), "A request's answer is split into its pieces")
	check(not Patch.take(fresh, plan.requests[1], "zz".to_utf8_buffer(), fetched), "A short answer is refused")
	# a file that isn't the released one (same size, other bytes) lends nothing
	file = FileAccess.open(exe, FileAccess.WRITE)
	file.store_buffer("aaaabbbbcccX".to_utf8_buffer())
	file.close()
	plan = Patch.plan(old, fresh, exe)
	check(plan.reused == 0 and plan.download == 20, "A changed file's pieces aren't trusted: reused %s, fetching %s" % [plan.reused, plan.download])
	DirAccess.remove_absolute(exe)
	DirAccess.remove_absolute(folder)
