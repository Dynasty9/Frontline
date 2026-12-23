class_name VehiclesAhead
extends Node
## (view) Has the model of a vehicle on order built before it drives out.
## Making one takes 100-300 ms, and a factory's or helipad's first of a kind
## was made whole in the frame it was delivered: the picture stopped as every
## new sort of vehicle arrived. What a building has on order is known from the
## moment it's asked for, though, half a minute ahead, so its model is asked
## for then as a spare (VehicleModels.want_spare), which is built a slice a
## frame and taken by the vehicle as it comes (Vehicle._build_model).
##
## Only the orders this player may know of are here to be read: the other
## side's never leave the host (Replication).
##
## The same goes for the aircraft called in from off the map (Defs.SUPPORT): a
## strike, a drone or a transport was built whole in the frame it was called,
## every time, 60-600 ms of it (an A-10 the most). A call comes without
## warning, but not before its time: each has a cooldown, and the battle's
## first minutes to wait out. So as one comes due its aircraft is built, and
## waits for the call (VehicleModels.want_aircraft).

## How often the buildings are asked what they have on order, in seconds. A
## vehicle takes ten and more to make, and its model a few.
const LOOK_EVERY := 1.0
## How long before a call can be made its aircraft is begun, in seconds. Most
## of a side's come due together, five minutes in, and they're built one after
## another: a second or two each, an A-10 some five.
const CALL_LEAD := 90.0

var world: World
var _look_in := 0.0


func _process(dt: float) -> void:
	_look_in -= dt
	if _look_in > 0.0 or not world.loaded:
		return
	_look_in = LOOK_EVERY
	look()


## Spares asked for, for every vehicle on order that has none.
func look() -> void:
	# (without its scenery view, a battle builds no spares: see StructureView._build_vehicles)
	if world.structure_view == null:
		return
	for st in world.structures:
		if st.queue_items.is_empty() or st.gone or st.team < 0:
			continue
		for item: String in st.queue_items:
			if Defs.VEHICLES.has(item):
				VehicleModels.want_spare(item, st.team)
	_look_up()


## The next aircraft that can soon be called in and isn't built yet, asked for:
## the soonest first, and only once nothing else is being built, so a vehicle
## on order never waits behind more than one of them.
func _look_up() -> void:
	# (where nothing is built in slices, it would only be the same stop earlier,
	# and one for every aircraft nobody calls)
	if not VehicleModels.spares_ready() or not SlicedBuild.allowed():
		return
	var next := ""
	var next_team := 0
	var soonest := CALL_LEAD
	for team in 2:
		# (a player isn't told the other side's cooldowns: those are taken as
		# ready from the first moment they can be)
		var ready_at: Dictionary = (world.team_info[team] as Dictionary).get("sup", {})
		for kind: String in Defs.supports_for(team):
			var plane := String(Defs.SUPPORT[kind].get("model", ""))
			if plane == "" or not _on_call(kind) or VehicleModels.has_spare(plane, team):
				continue
			var left := float(ready_at.get(kind, Defs.support_from(kind))) - world.time
			if left < soonest:
				soonest = left
				next = plane
				next_team = team
	if next != "":
		VehicleModels.want_aircraft(next, next_team)


## A mission has what's on call for it, and nothing else.
func _on_call(kind: String) -> bool:
	return world.mission_info.is_empty() or kind in world.mission_info.get("sup", [])
