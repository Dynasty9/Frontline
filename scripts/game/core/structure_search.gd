class_name StructureSearch
## The buildings, walls, trees and wrecks within reach of a spot, for those who
## ask all through a battle: each vehicle on the move sweeping its hull past
## what it might hit, men looking for cover, a gun looking for a building to
## shell. In a town the few cells round a lorry hold dozens of things, and two
## or three of them are near enough to touch it. So how far off a thing is
## comes first, and the rest is asked only of what's near. The host's battle
## asks a native copy of the world's index (StructureGrid) which those are.


## What World.structures_near(p, r) answers, in the same order: each thing
## whose own radius comes within r of p on the ground.
static func near(world: World, p: Vector3, r: float) -> Array[Structure]:
	var out: Array[Structure] = []
	if world.combat != null and world.combat.standing != null:
		for st: Structure in world.combat.standing.near(p.x, p.z, r, World.SCELL):
			# (its sums keep more figures than a Vector3 does: the last word is ours)
			if not st.gone and Defs.flat(st.position - p).length() <= r + st.radius:
				out.append(st)
		return out
	var index := world._shash
	var px := p.x
	var pz := p.z
	var x0 := floori((px - r) / World.SCELL)
	var z0 := floori((pz - r) / World.SCELL)
	var z1 := floori((pz + r) / World.SCELL)
	# (a hair over, as the sums here keep more figures than a Vector3 does)
	var pad := r + 0.01
	for x in range(x0, floori((px + r) / World.SCELL) + 1):
		for z in range(z0, z1 + 1):
			var here: Variant = index.get(Vector2i(x, z))
			if here == null:
				continue
			for st: Structure in here:
				var at := st.position
				var dx := at.x - px
				var dz := at.z - pz
				var reach := pad + st.radius
				if dx * dx + dz * dz > reach * reach or st.gone:
					continue
				# a big one is listed under every cell it reaches: it counts in
				# the first of them this search comes to
				var first: Vector2i = st.hash_cells[0]
				if x != maxi(first.x, x0) or z != maxi(first.y, z0):
					continue
				if Defs.flat(at - p).length() <= r + st.radius:
					out.append(st)
	return out


## A native copy of the world's index, kept as structures are listed in it and
## taken off (Structure.hash_cells). Null without the extension, or where the
## world lists some already: how they're ordered is only the index's to know.
static func grid_for(world: World) -> RefCounted:
	if not world._shash.is_empty() or not ClassDB.class_exists("StructureGrid"):
		return null
	return ClassDB.instantiate("StructureGrid")


## A structure that was listed in the cells `was` is listed in its hash_cells
## now (either may be none).
static func refile(grid: RefCounted, st: Structure, was: Array) -> void:
	if not was.is_empty():
		grid.strike(st, was[0], was[-1])
	var cells := st.hash_cells
	if not cells.is_empty():
		grid.file(st, st.position, st.radius, cells[0], cells[-1])
