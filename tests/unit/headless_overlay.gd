extends UnitTest
## The performance overlay (F3) draws nothing in a process with no window,
## such as the one a solo battle's simulation runs in: nobody could see it, and
## laying out its text cost that process every frame. With a screen it shows
## as the settings say.

const Overlay := preload("res://scripts/ui/debug/perf_overlay.gd")


func test_nothing_is_drawn_without_a_screen() -> void:
	var probe := PerfProbe.new()
	var overlay := Overlay.new()
	overlay.probe = probe
	add_child(overlay)
	overlay.drawn = false
	overlay._process(0.0)
	check(not overlay.canvas.visible, "with no screen the overlay is put away")
	overlay._process(0.0)
	check(not overlay.canvas.visible, "and stays away")
	overlay.drawn = true
	overlay._process(0.0)
	eq(overlay.canvas.visible, int(Settings.get_v("perf")) > 0, "with a screen it shows as the settings say")
	overlay.free()
	probe.free()
