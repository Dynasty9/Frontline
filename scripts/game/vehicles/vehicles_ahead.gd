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

## How often the buildings are asked what they have on order, in seconds. A
## vehicle takes ten and more to make, and its model a few.
const LOOK_EVERY := 1.0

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
