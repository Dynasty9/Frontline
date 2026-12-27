class_name BT
extends RefCounted
## A small behaviour tree. A tree is built once out of composites and leaves
## and shared by every agent; each think walks it from the root for one agent.
## Leaves are functions of the agent: a condition returns a bool, an action
## returns OK, FAIL or RUN. Whatever an agent is in the middle of (a dive, a
## throw, a task) he carries himself between thinks: the tree decides, his own
## tick carries it out. The leaf that acted is left in the agent's bt_path
## (what he's doing and why, for the debug view and the stats).

enum {FAIL, OK, RUN}


class Branch extends RefCounted:
	var label := ""

	func tick(_a: Object) -> int:
		return FAIL


## Tries each child in priority order: the first that doesn't fail wins.
class Sel extends Branch:
	var kids: Array = []

	func _init(l: String, k: Array) -> void:
		label = l
		kids = k

	func tick(a: Object) -> int:
		for k: Variant in kids:
			var r: int = k.tick(a)
			if r != FAIL:
				return r
		return FAIL


## Each child in turn, as long as they succeed.
class Seq extends Branch:
	var kids: Array = []

	func _init(l: String, k: Array) -> void:
		label = l
		kids = k

	func tick(a: Object) -> int:
		for k: Variant in kids:
			var r: int = k.tick(a)
			if r != OK:
				return r
		return OK


## A question about the agent (f(agent) -> bool).
class Cond extends Branch:
	var f: Callable

	func _init(l: String, fn: Callable) -> void:
		label = l
		f = fn

	func tick(a: Object) -> int:
		return OK if f.call(a) else FAIL


## Something the agent does (f(agent) -> FAIL, OK or RUN).
class Do extends Branch:
	var f: Callable

	func _init(l: String, fn: Callable) -> void:
		label = l
		f = fn

	func tick(a: Object) -> int:
		var r: int = f.call(a)
		if r != FAIL:
			a.bt_path = label
		return r


## A question and what to do if the answer's yes, in one: as a Seq of a Cond
## and a Do, for a tree that asks many questions and mostly hears no.
class When extends Branch:
	var asks: Callable
	var f: Callable

	func _init(l: String, question: Callable, fn: Callable) -> void:
		label = l
		asks = question
		f = fn

	func tick(a: Object) -> int:
		if not asks.call(a):
			return FAIL
		var r: int = f.call(a)
		if r != FAIL:
			a.bt_path = label
		return r


## The child, whatever it returns, counts as done.
class Always extends Branch:
	var kid: Branch

	func _init(k: Branch) -> void:
		kid = k
		label = k.label

	func tick(a: Object) -> int:
		kid.tick(a)
		return OK


## The child gets a turn at most once every t seconds per agent (once it has
## acted: a failed try doesn't start the clock).
class Cooldown extends Branch:
	var kid: Branch
	var t := 1.0
	var key: StringName

	func _init(secs: float, k: Branch) -> void:
		t = secs
		kid = k
		label = k.label
		key = StringName("cd_" + k.label)

	func tick(a: Object) -> int:
		if a.world.time < float(a.bt_cd.get(key, -1e9)):
			return FAIL
		var r: int = kid.tick(a)
		if r != FAIL:
			a.bt_cd[key] = a.world.time + t
		return r


static func sel(l: String, kids: Array) -> Branch:
	return Sel.new(l, kids)


static func seq(l: String, kids: Array) -> Branch:
	return Seq.new(l, kids)


static func cond(l: String, fn: Callable) -> Branch:
	return Cond.new(l, fn)


static func act(l: String, fn: Callable) -> Branch:
	return Do.new(l, fn)


static func when(l: String, question: Callable, fn: Callable) -> Branch:
	return When.new(l, question, fn)


static func always(k: Branch) -> Branch:
	return Always.new(k)


static func cooldown(secs: float, k: Branch) -> Branch:
	return Cooldown.new(secs, k)

