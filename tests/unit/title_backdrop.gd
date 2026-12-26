extends UnitTest


class MenuStub:
	extends Control

	var backdrop := Control.new()
	var arrived := false

	func _ready() -> void:
		add_child(backdrop)

	func arrive() -> void:
		arrived = true


## Only the title and the menu underneath it, without starting the game.
class Title:
	extends "res://scripts/main.gd"

	func _ready() -> void:
		set_process(false)
		menu = MenuStub.new()
		add_child(menu)
		_curtain_layer = CanvasLayer.new()
		add_child(_curtain_layer)

	func _exit_tree() -> void:
		pass


func test_title_restores_the_menu_map_on_interruption_and_before_the_fade() -> void:
	var title := Title.new()
	add_child(title)
	var menu := title.menu as MenuStub
	title._intro()
	check(not menu.backdrop.visible, "the opaque title draws the only map")
	title._curtain_layer.get_child(0).free()
	await get_tree().process_frame
	check(menu.backdrop.visible and not menu.arrived, "an interrupted title uncovers the menu without playing its entrance")

	title._intro()
	var intro := title._curtain_layer.get_child(0) as Curtain
	check(not menu.backdrop.visible, "the next title covers the map again")
	var key := InputEventKey.new()
	key.pressed = true
	intro._input(key)
	await get_tree().process_frame
	check(menu.arrived and menu.backdrop.visible and intro._fading, "skipping reveals the map as the fade starts")
