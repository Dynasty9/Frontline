extends UnitTest
## Meadow stones cast a shadow only within STONE_SHADOW_RANGE of the camera.
## Each chunk's stones are kept to hand and told only when the camera crosses
## that line, rather than every node of every chunk being looked through and
## set again four times a second.


func _stones_at(grass: Grass, keys: Array[Vector2i]) -> Dictionary:
	var nodes := {}
	for key: Vector2i in keys:
		var node := MultiMeshInstance3D.new()
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		grass._built[key] = [node]
		grass._stones[key] = node
		nodes[key] = node
	return nodes


func _casting(node: GeometryInstance3D) -> bool:
	return node.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_ON


func test_stones_cast_a_shadow_only_near_the_camera() -> void:
	var grass := Grass.new()
	var keys: Array[Vector2i] = [Vector2i(0, 0), Vector2i(1, 0), Vector2i(2, 0), Vector2i(3, 0), Vector2i(5, 5)]
	var nodes := _stones_at(grass, keys)
	grass._shade_all_stones(Vector3(16, 10, 16))
	# (the middle of each chunk less its half diagonal, against 60 m)
	check(_casting(nodes[Vector2i(0, 0)]), "The stones under the camera cast a shadow")
	check(_casting(nodes[Vector2i(1, 0)]), "The next chunk's stones cast a shadow")
	check(_casting(nodes[Vector2i(2, 0)]), "Stones 64 m off, their near edge within 60 m, cast a shadow")
	check(not _casting(nodes[Vector2i(3, 0)]), "Stones 96 m off, their near edge 73 m off, cast none")
	check(not _casting(nodes[Vector2i(5, 5)]), "Stones 226 m off cast none")
	# the camera moves on: those it has left stop casting, those it comes to start
	grass._shade_all_stones(Vector3(5 * 32 + 16, 10, 5 * 32 + 16))
	check(not _casting(nodes[Vector2i(0, 0)]), "Stones the camera has left stop casting")
	check(_casting(nodes[Vector2i(5, 5)]), "Stones the camera has come to start casting")
	for node: Node in nodes.values():
		node.free()
	grass.free()


func test_stones_kept_to_hand_go_with_their_chunk() -> void:
	var grass := Grass.new()
	grass.HALF = 1536.0
	var nodes := _stones_at(grass, [Vector2i(0, 0), Vector2i(1, 1)])
	for key: Vector2i in nodes:
		grass._built[key] = []  # (the nodes are freed here, not by the stream)
	grass._stream(Vector3(1400, 0, 1400))
	check(grass._stones.is_empty(), "Chunks the camera has left take their stones off the list")
	nodes.merge(_stones_at(grass, [Vector2i(2, 2)]))
	grass._built[Vector2i(2, 2)] = []
	grass._clear()
	check(grass._stones.is_empty(), "A rebuild takes every chunk's stones off the list")
	for node: Node in nodes.values():
		node.free()
	grass.free()
