extends UnitTest
## Only the new graphics recommendation controls; no world or timing loop.
class CardHost extends Node:
	var hud: Node
class Notices extends Node:
	var root: Control
func _button(root: Node, text: String) -> Button:
	for b in root.find_children('*', 'Button', true, false):
		if b.text.to_lower() == text.to_lower(): return b
	return null
func _accessible(b: Button) -> void:
	check(b != null, 'recommendation button exists')
	if b == null: return
	eq(b.focus_mode, Control.FOCUS_ALL, b.text + ' participates in keyboard navigation')
	var outline := b.get_theme_stylebox('focus') as StyleBoxFlat
	check(outline != null and outline.border_width_left > 0 and outline.border_color.a > 0, b.text + ' has a visible focus outline')
func test_recommendation_controls_have_keyboard_focus_and_visible_outlines() -> void:
	var panel := SettingsPanel.new()
	add_child(panel)
	_accessible(_button(panel, 'Detect'))
	var root := Control.new()
	add_child(root)
	var host := CardHost.new()
	var notices := Notices.new()
	notices.root = root
	host.hud = notices
	var tuner := GraphicsTuner.new()
	# Build only the genuine card, with inert timing text; no process/startup.
	tuner._offer(host, 40.0)
	_accessible(_button(root, 'Optimize'))
	_accessible(_button(root, 'Not now'))
	tuner.free()
	notices.free()
	host.free()
	root.free()
	panel.free()
