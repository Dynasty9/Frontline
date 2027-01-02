class_name RosterModels
extends RefCounted
## The vehicle roster's models for the unit tests that look over every one of
## them (its materials, its levels of detail, its gunner's floor, its gun
## sockets): building the roster takes most of a minute, so each model is built
## once and handed round. A test puts back whatever it moves, and hands the
## model back with done() instead of freeing it; the unit runner lets them all
## go at the end.

## What the seed picks (stowage, paint) is the same for everybody.
const SEED := 3

static var _built := {}


## The intact model of a kind in the first side's colours, out of the tree.
static func of(kind: String) -> VehicleModels:
	if not _built.has(kind):
		_built[kind] = VehicleModels.build(kind, 0, SEED)
	return _built[kind]


## Takes a model back out of the tree, as the next test expects it.
static func done(k: VehicleModels) -> void:
	if k.root.get_parent():
		k.root.get_parent().remove_child(k.root)


static func clear() -> void:
	for kind: String in _built:
		(_built[kind] as VehicleModels).root.free()
	_built.clear()
