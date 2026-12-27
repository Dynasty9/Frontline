class_name VmScooter
extends RefCounted
## water scooter: one of VmBoat's models (VmBoat.build picks it by key).
## Conventions and shared parts as in VmBoat.


## A three-seat jet ski, one of four colours a seed picks.
static func build(k: VehicleModels, rng_seed: int) -> void:
	var liv: Color = [Color(0.58, 0.17, 0.13), Color(0.15, 0.38, 0.42), Color(0.17, 0.27, 0.46), Color(0.85, 0.47, 0.1)][rng_seed % 4]
	# the craft whole: only its deck takes the colour, the hull stays white
	VehiclePhotoBody.add(k, "water_scooter", liv)
