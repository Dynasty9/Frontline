class_name StepBar
extends Range
## A counted bar that only shows (docs/UI.md, Meter): `count` square steps
## filled with the accent to the value, as far through a rank as the player is.

var count := 10
var step_w := 5.0
var step_h := 6.0


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_PASS
	value_changed.connect(func(_v: Variant) -> void: queue_redraw())
	changed.connect(queue_redraw)


func _get_minimum_size() -> Vector2:
	return Vector2(count * (step_w + 2.0) - 2.0, step_h)


func _draw() -> void:
	var span := max_value - min_value
	var frac := 0.0 if span <= 0.0 else (value - min_value) / span
	UiKit.steps(self, Vector2(0, (size.y - step_h) * 0.5), frac * count, count, UiKit.ACCENT, step_w, step_h)
