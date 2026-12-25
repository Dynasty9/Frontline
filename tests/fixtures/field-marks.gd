extends "res://scripts/main.gd"
## Marking from a man's own eyes (FieldMarks): what's under the middle of the
## glass is what gets marked. An enemy in sight is "enemy spotted" on him, the
## man looking is never marked himself, open ground is "look here" where the
## line of sight meets it, and the sky is nothing.
##
## (Like main.gd, this names none of the game's classes: the game compiles
## them behind the title, and a script that named one would compile them
## first, which main.gd reports as an error.)

const FIELD_MARKS := "res://scripts/ui/hud/field_marks.gd"


func _process(dt: float) -> void:
	super._process(dt)
	if not world or not world.rules or world.time < 0.2:
		return
	set_process(false)
	world.view_team = 0
	world.local_team = 0
	var marks: Script = load(FIELD_MARKS)
	var me: Variant = world.rules.spawn_squad("rifle_squad", 0, 1, Vector3(-40, 0, 40)).get_leader()
	var foe: Variant = world.rules.spawn_squad("rifle_squad", 1, 1, Vector3(-40, 0, -20)).get_leader()
	me.position = Vector3(-40, world.ground_y(Vector3(-40, 0, 40)), 40)
	foe.position = Vector3(-40, world.ground_y(Vector3(-40, 0, 0)), 0)
	var cam := Camera3D.new()
	world.add_child(cam)
	cam.current = true
	var eye: Vector3 = me.position + Vector3.UP * 1.62
	cam.look_at_from_position(eye, foe.position + Vector3.UP * 1.0)

	# an enemy his side can't see is just ground
	foe.vis_mask = 0
	var m: Dictionary = marks.aim(world, cam, [me])
	assert(String(m.get("kind", "")) == "look" and int(m.get("eid", -1)) == 0, "an unseen enemy is not marked: %s" % m)
	# one it can see is enemy spotted, on him
	foe.vis_mask = 1
	m = marks.aim(world, cam, [me])
	assert(String(m.get("kind", "")) == "enemy" and int(m.get("eid", 0)) == foe.eid, "the enemy in sight is marked: %s" % m)

	# looking down at his own boots: the ground, never himself
	cam.look_at_from_position(eye, me.position + Vector3(0.0, 0.0, -0.3))
	m = marks.aim(world, cam, [me])
	assert(String(m.get("kind", "")) == "look" and int(m.get("eid", -1)) == 0, "never himself: %s" % m)
	var at: Vector3 = m.pos
	assert(Defs.flat(at - me.position).length() < 2.0, "the ground at his feet: %s" % at)
	# ...as the ground in front of him, further off
	cam.look_at_from_position(eye, me.position + Vector3(12.0, 0.0, 0.0))
	m = marks.aim(world, cam, [me])
	at = m.pos
	assert(absf(at.x - (me.position.x + 12.0)) < 1.5, "where his line of sight meets the ground: %s" % at)

	# the sky: nothing to mark
	cam.look_at_from_position(eye, eye + Vector3(0.0, 10.0, -1.0))
	assert(marks.aim(world, cam, [me]).is_empty(), "the sky is no mark")

	# marking goes to his side as a ping
	cam.look_at_from_position(eye, foe.position + Vector3.UP * 1.0)
	var before := int(world.coop.stats.get("pings_out", 0))
	m = marks.mark(world, cam, [me])
	assert(String(m.get("kind", "")) == "enemy", "marked: %s" % m)
	assert(int(world.coop.stats.get("pings_out", 0)) == before + 1, "the mark went out as a ping")
	print("FIELD_MARKS passed")
	get_tree().quit()
