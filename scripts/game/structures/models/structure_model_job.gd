class_name StructureModelJob
extends RefCounted
## One structure's model being built (Structure._build_model): what every
## kind's builder in StructureModels is handed. The builder builds into
## `st.model`; sandbag runs it wants laid go in `bags` (Structure lays them
## once the kind's model is in), and nodes that must stay out of the merge
## (they move, or have levels of detail of their own) in `keep`.

var st: Structure
var rng: RandomNumberGenerator
## The side's colour, for flags and markings.
var flag_color: Color
var bags: Array
var keep: Array = []


func _init(structure: Structure, random: RandomNumberGenerator, flag: Color, bag_runs: Array) -> void:
	st = structure
	rng = random
	flag_color = flag
	bags = bag_runs
