extends UnitTest

const Runner := preload("res://scripts/test/unit_runner.gd")


func test_cleanup_skips_freed_objects_and_preserves_live_caches() -> void:
	var expired := Node.new()
	var live := Node.new()
	var cache := [{"nodes": [expired]}]
	expired.free()
	check(not Runner._holds_objects(cache), "A freed node must not keep a setting from being restored")
	cache[0].nodes.append(live)
	check(Runner._holds_objects(cache), "A freed entry must not hide a live cache entry")
	live.free()
