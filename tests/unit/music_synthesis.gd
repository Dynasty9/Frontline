extends UnitTest


## Leave the live player's settings, worker and random state alone.
class QuietMusic extends "res://scripts/autoload/music.gd":
	func _ready() -> void:
		set_process(false)


func test_synthesizing_over_several_frames_preserves_each_note() -> void:
	var synth := QuietMusic.new()
	add_child(synth)
	for inst: String in ["choir", "piano", "timp"]:
		synth._synth_rng.seed = 1944
		synth._slice_end = 0
		var first := Engine.get_process_frames()
		var reference := await synth._render(inst, 57)
		eq(Engine.get_process_frames(), first, "Worker never suspends")
		synth._synth_rng.seed = 1944
		synth._slice_end = 1
		var sliced := await synth._render(inst, 57)
		check(Engine.get_process_frames() > first, inst + " yields within a note")
		var sample: AudioStreamWAV = sliced[1]
		eq(sliced[0], reference[0], inst + " pitch")
		check(sample.data == reference[1].data, inst + " waveform")
		eq(sample.loop_begin, reference[1].loop_begin, inst + " loop")
