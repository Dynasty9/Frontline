class_name StructureModelShare
extends RefCounted
## Walls of the same shape share one model. A town has some thousand house
## and garden walls but only four or five hundred shapes of them (a length, a
## colour, its openings, which ends it turns), and each took 5 ms to build.
## A wall that can share is built from a key of everything its model is made
## of (its props bar where it stands and who sees it, and its parts), its
## weathering seeded from that key too, so two walls of a shape are the same
## wall, stains and all; the second is a copy of the first. Walls that are
## burnt, holed or a side's own are built as before. FL_NO_SHARE=1 (env)
## turns it off.
const KINDS: Array[String] = ["house_wall", "low_wall"]
const MAX := 4096
const LOOSE: Array[String] = ["pos", "yaw", "seen", "owner", "sname"]
## (what isn't the model's, of what _build_model may leave changed)
const OWN: Array[StringName] = [&"model", &"_bake", &"_build_started", &"_build_stages", &"_vis_cache", &"_streamed"]
static var enabled := not OS.has_environment("FL_NO_SHARE")
static var shared := {}  # share key -> [the model, out of the tree, {var: what it was left}], or null: it can't be shared
static var failed := false


## A node of the model, by the way down to it from the model, a child's place
## among its parent's 3D children at each step (in what a shared model's build
## left its structure holding: a copy's nodes don't keep the names, the engine
## names an unnamed node for itself).
class ModelNode:
	var steps: PackedInt32Array

	func _init(s: PackedInt32Array) -> void:
		steps = s

	static func of(top: Node, n: Node) -> ModelNode:
		var s := PackedInt32Array()
		while n != top:
			var parent := n.get_parent()
			var i := 0
			for c in parent.get_children():
				if c == n:
					break
				if c is Node3D:
					i += 1
			s.append(i)
			n = parent
		s.reverse()
		return ModelNode.new(s)

	func find(top: Node) -> Node:
		var n := top
		for i in steps:
			var k := 0
			for c in n.get_children():
				if c is Node3D:
					if k == i:
						n = c
						break
					k += 1
		return n


## The key a wall's model is shared by, or 0: built for itself.
static func key_of(st: Structure) -> int:
	if not enabled or not st.skind in KINDS or st.team >= 0 or st.burnt or not st.holes.is_empty() or st.world == null or not st.world.has_view:
		return 0
	if ModelBench.old_way:
		return seed_only(st)
	var d := st.get_props()
	for k: String in LOOSE:
		d.erase(k)
	var key := hash([d, st.parts, st._ruin_wall()])
	return key if key != 0 else 1


## (ModelBench: the key, to seed with, but the model built in full)
static func seed_only(st: Structure) -> int:
	var d := st.get_props()
	for k: String in LOOSE:
		d.erase(k)
	var key := hash([d, st.parts, st._ruin_wall()])
	return -(key if key != 0 else 1)


## The structure's own variables, as _build_model may change them.
static func vars_of(st: Structure) -> Dictionary:
	var out := {}
	for prop: Dictionary in st.get_property_list():
		if int(prop.usage) & PROPERTY_USAGE_SCRIPT_VARIABLE and not StringName(prop.name) in OWN:
			var v: Variant = st.get(prop.name)
			out[prop.name] = (v as Array).duplicate() if v is Array else (v as Dictionary).duplicate() if v is Dictionary else v
	return out


## What the build left in a variable, its nodes as their paths in the model
## (failed if it holds a node that isn't the model's).
static func out_of(st: Structure, v: Variant) -> Variant:
	if v is Node:
		var n := v as Node
		if n == st.model or st.model.is_ancestor_of(n):
			var up := n
			while up != st.model and up is Node3D:
				up = up.get_parent()
			if up == st.model:
				return ModelNode.of(st.model, n)
		failed = true  # (copy_tree copies 3D nodes only)
		return null
	if v is Array:
		var a := []
		for e: Variant in v:
			a.append(out_of(st, e))
		return a
	if v is Dictionary:
		var d := {}
		for k: Variant in v:
			if k is Object:
				failed = true
			d[k] = out_of(st, (v as Dictionary)[k])
		return d
	return v


## ...and back, onto this structure's copy of the model.
static func in_of(st: Structure, v: Variant) -> Variant:
	if v is ModelNode:
		return (v as ModelNode).find(st.model)
	if v is Array:
		var a := []
		for e: Variant in v:
			a.append(in_of(st, e))
		return a
	if v is Dictionary:
		var d := {}
		for k: Variant in v:
			d[k] = in_of(st, (v as Dictionary)[k])
		return d
	return v


static func set_var(st: Structure, prop: StringName, v: Variant) -> void:
	var cur: Variant = st.get(prop)
	if cur is Array and (cur as Array).is_typed():
		var t: Array = (cur as Array).duplicate()
		t.assign(v)
		st.set(prop, t)
	elif cur is Dictionary and (cur as Dictionary).is_typed():
		var t: Dictionary = (cur as Dictionary).duplicate()
		t.assign(v)
		st.set(prop, t)
	else:
		st.set(prop, v)


## This wall's model as a copy of its shape's, if one's been built. True if so.
static func copy_into(st: Structure, key: int) -> bool:
	var got: Variant = shared.get(key)
	if got == null:
		return false
	st.model = Mats.copy_tree((got as Array)[0])
	st.add_child(st.model)
	var left: Dictionary = (got as Array)[1]
	for prop: StringName in left:
		set_var(st, prop, in_of(st, left[prop]))
	return true


## The model just built, kept for the walls of its shape (unless the build
## left this structure holding something that isn't the model's).
static func keep(st: Structure, key: int, before: Dictionary, children: int) -> void:
	if shared.has(key) or shared.size() >= MAX:
		return
	failed = st.get_child_count() != children + (1 if st.model.get_parent() == st else 0)  # (the model)
	var left := {}
	var after := vars_of(st)
	for prop: StringName in after:
		if not before.has(prop) or typeof(before[prop]) != typeof(after[prop]) or before[prop] != after[prop]:
			left[prop] = out_of(st, after[prop])
	if failed:
		if OS.has_environment("FL_DEBUG_SHARE"):
			print("SHARE fail %s children %d->%d left=%s" % [st.skind, children, st.get_child_count(), left.keys()])
		shared[key] = null
		return
	shared[key] = [Mats.copy_tree(st.model), left]
