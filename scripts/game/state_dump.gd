class_name StateDump
extends RefCounted
## --state-dump=DIR (with --play-orders): the battle's state as exact bits, for
## comparing one replay played on two computers (tools/xplat/compare.py, and the
## crossplatform workflow, which plays the same orders on Linux and Windows).
##
## At the first tick it writes the generated map: every terrain and landform
## array as raw bytes (map_<name>.bin) and every structure's kind and place
## (structures.txt). Then, each tick up to --state-dump-ticks (default 90), one
## line per live soldier and vehicle (where it is, which way it faces, its
## health) after the battle's random draws (ticks.txt). Doubles are written as
## their bytes in hex, so two dumps differ exactly where the battles do.

var dir := ""
var until := 90
var _ticks: FileAccess
var _map_done := false


func _init(folder: String, last_tick: int) -> void:
	dir = folder
	until = last_tick
	DirAccess.make_dir_recursive_absolute(dir)
	_ticks = FileAccess.open(dir.path_join("ticks.txt"), FileAccess.WRITE)


func tick(world: World) -> void:
	if not _map_done:
		_map_done = true
		_dump_map(world)
	if _ticks == null or world.battle_ticks > until:
		return
	var lines := PackedStringArray()
	lines.append("TICK %d time=%s rng=%d" % [world.battle_ticks, hex(world.time), world.rng.state])
	for e: Entity in world.soldiers + world.vehicles:
		if e.gone:
			continue
		var p := e.global_position
		# (the basis itself: reading it back as angles would call the system's maths)
		var b := e.global_transform.basis
		lines.append("E %d %s t=%d hp=%s pos=%s,%s,%s x=%s,%s,%s z=%s,%s,%s" % [e.eid, (e.get_script() as Script).get_global_name(),
			e.team, hex(e.hp), hex(p.x), hex(p.y), hex(p.z), hex(b.x.x), hex(b.x.y), hex(b.x.z), hex(b.z.x), hex(b.z.y), hex(b.z.z)])
	_ticks.store_string("\n".join(lines) + "\n")
	if world.battle_ticks == until:
		_ticks.close()
		_ticks = null


func _dump_map(world: World) -> void:
	var t := world.terrain
	if t:
		var arrays := {"base": t.base, "cov": t.cov, "cdir": t.cdir, "solid": t.solid, "woods": t.woods, "crater": t.crater,
			"slopes": t.slopes, "vehicle_slopes": t.vehicle_slopes, "dh": t.dh}
		if t.landform:
			arrays.merge({"landform_heights": t.landform.heights, "landform_reserve": t.landform.reserve,
				"landform_calm": t.landform.calm, "landform_drainage": t.landform.drainage, "landform_rocky": t.landform.rocky})
		for name: String in arrays:
			var v: Variant = arrays[name]
			# (float arrays keep their width in the name, for compare.py)
			var ext := "f32" if v is PackedFloat32Array else "f64" if v is PackedFloat64Array else "bin"
			var bytes: PackedByteArray = v if v is PackedByteArray else v.to_byte_array()
			var f := FileAccess.open(dir.path_join("map_%s.%s" % [name, ext]), FileAccess.WRITE)
			f.store_buffer(bytes)
			f.close()
	var s := FileAccess.open(dir.path_join("structures.txt"), FileAccess.WRITE)
	for b: Structure in world.structures:
		if not is_instance_valid(b):
			continue
		var p := b.global_position
		var x := b.global_transform.basis.x
		s.store_line("%s %s,%s,%s %s,%s" % [b.skind, hex(p.x), hex(p.y), hex(p.z), hex(x.x), hex(x.z)])
	s.close()


static func hex(v: float) -> String:
	var b := PackedByteArray()
	b.resize(8)
	b.encode_double(0, v)
	return b.hex_encode()
