extends RefCounted
const TEMP := 1 << 50
const SHIFT := 7
const MASK := (1 << SHIFT) - 1


class Page:
	var cells := PackedInt32Array()
	var used := 0

	func _init() -> void:
		cells.resize(1 << SHIFT)
		cells.fill(-1)


var pages := {}
var sparse := {}


func read(id: int) -> int:
	if id >= TEMP:
		return sparse.get(id, -1)
	var page: Page = pages.get(id >> SHIFT)
	return page.cells[id & MASK] if page else -1


func required(id: int) -> int:
	var v := read(id)
	assert(v != -1)
	return v


func put(id: int, value: int) -> void:
	if id >= TEMP:
		sparse[id] = value
		return
	var index := id >> SHIFT
	var page: Page = pages.get(index)
	if not page:
		page = Page.new()
		pages[index] = page
	var offset := id & MASK
	if page.cells[offset] == -1:
		page.used += 1
	page.cells[offset] = value


func erase(id: int) -> void:
	if id >= TEMP:
		sparse.erase(id)
		return
	var index := id >> SHIFT
	var page: Page = pages.get(index)
	var offset := id & MASK
	if not page or page.cells[offset] == -1:
		return
	page.cells[offset] = -1
	page.used -= 1
	if not page.used:
		pages.erase(index)


func keys() -> PackedInt64Array:
	var ids := PackedInt64Array()
	for index: int in pages:
		var page: Page = pages[index]
		for offset in page.cells.size():
			if page.cells[offset] != -1:
				ids.append((index << SHIFT) + offset)
	ids.append_array(PackedInt64Array(sparse.keys()))
	return ids
