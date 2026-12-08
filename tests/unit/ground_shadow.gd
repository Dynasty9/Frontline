extends UnitTest
## The ground in the sun's shadow map: all the shadow pass needs of it is where
## it lies and where the trenches cut holes in it. Its trench discard has the
## pass run the fragment, so everything after that discard sits behind
## IN_SHADOW_PASS; run in full, it cost 3 to 4 ms a frame on High.


## The ground shader's fragment function, from its opening line to its closing brace.
func _fragment(src: String) -> PackedStringArray:
	var lines := src.split("\n")
	var start := lines.find("void fragment() {")
	check(start >= 0, "the ground shader has a fragment function")
	var end := start
	while end < lines.size() and lines[end] != "}":
		end += 1
	return lines.slice(start, end + 1)


func test_the_shadow_pass_reads_only_the_trench_holes() -> void:
	var f := _fragment(Atmosphere.ground_source())
	var gate := -1
	for i in f.size():
		if f[i].strip_edges() == "if (!IN_SHADOW_PASS) {":
			gate = i
			break
	check(gate > 0, "the fragment's work is gated on the shadow pass")
	# Before the gate: the trench hole and comments, nothing else of cost.
	var before := ""
	for i in range(1, gate):
		var line := f[i].strip_edges()
		if not line.begins_with("//"):
			before += line + " "
	check(before.contains("trench_mask") and before.contains("discard"), "the trench holes are cut before the gate: " + before)
	eq(before.count("texture("), 1, "texture reads before the gate")
	# The gate holds everything else: it closes on the fragment's last line.
	eq(f[f.size() - 2], "\t}", "the gate's closing brace")
	var depth := 0
	for i in range(gate, f.size() - 1):
		depth += f[i].count("{") - f[i].count("}")
		if depth == 0:
			eq(i, f.size() - 2, "the gate closes at the end of the fragment")
			break
