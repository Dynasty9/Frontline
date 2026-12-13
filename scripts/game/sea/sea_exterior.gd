class_name SeaExterior
extends RefCounted
## Original meshes are built once for each hull at sea. Repeated weapons
## and their cradles are shared by every ship using that manufactured part.
var plan: Dictionary
var finishes: Dictionary[String,SeaPaint] = {}
var parts: Dictionary[String,ArrayMesh] = {}
static var _ships := {}
static var guns := {}


## Only the main thread registers GPU resources. Each worker owns its
## batches and writes to one slot. Cancelling a request drops the result.
class Preview:
	const LANES := 4
	var id: String
	var armor: SeaArmor
	var art: SeaExterior
	var batches: Array[Dictionary] = []
	var tasks := -1
	var lane_next := LANES
	var finish: String

	func _init(spec: SeaSpec, preferred := SeaPaint.STANDARD, dock := false) -> void:
		id = spec.id
		finish = preferred
		armor = spec.armor
		art = SeaExterior.cached(id)
		if art:
			armor = spec.hull()
			return
		art = SeaExterior.new()
		art.plan = (load("res://assets/sea/plans/" + id + ".json") as JSON).data
		for site: Dictionary in spec.layout.guns + spec.layout.aa:
			for key: String in [str(site.model),str(site.model)+"/tubes",str(site.model)+"/projectile"]:
				if SeaExterior.guns.has(key):
					var mesh := SeaExterior.guns[key].get_ref() as ArrayMesh
					if mesh:
						art.parts[key] = mesh
		batches.resize(LANES)
		if not OS.has_feature("nothreads"):
			tasks = WorkerThreadPool.add_group_task(_draw.bind(spec,dock),LANES,LANES,true,"Build warship")
		else:
			lane_next = 0

	func _draw(lane: int, spec: SeaSpec, dock := false) -> void:
		var batch := {}
		match lane:
			0:
				if not armor:
					armor = SeaArmor.new(spec)
				SeaFittings.skin(spec,armor,art.plan,batch)
				SeaOrdnance.battery(spec,armor,art.parts,batch)
			1:
				SeaFittings.tops(spec,art.plan,batch)
			2,3:
				SeaHardware.equip(spec,art.plan,lane == 2,batch)
				if lane == 2:
					art.finishes[finish] = SeaPaint.new(spec.id,finish)
				else:
					SeaOrdnance.lights(spec,art.parts,batch)
		if dock:
			for key: String in batch:
				var weapon := not key.begins_with("@") and not key.ends_with("/projectile")
				if weapon or key.get_slice("/",0) in ["@equipment","@tops","@scouts","@station","@search"] or key.begins_with("@roof"):
					var part: SeaMesh = batch[key]
					if not part.indices.is_empty():
						part.prepare_pick()
		batches[lane] = batch

	func join() -> void:
		if tasks >= 0:
			WorkerThreadPool.wait_for_group_task_completion(tasks)
			tasks = -1

	func advance(wanted: bool, equip := true) -> bool:
		if tasks >= 0 and not WorkerThreadPool.is_group_task_completed(tasks):
			return false
		join()
		if not wanted:
			return true
		if lane_next < LANES:
			# A single-threaded browser can draw one batch per frame and
			# cancel between batches, including while assembling a fleet.
			_draw(lane_next,SeaSpec.of(id))
			lane_next += 1
			return false
		if equip and not SeaSpec.of(id).armor:
			SeaSpec.of(id).armor = armor
		var until := Time.get_ticks_usec()+5500
		while not batches.is_empty():
			var batch: Dictionary = batches.back()
			for key: String in batch.keys():
				var part: SeaMesh = batch[key]
				batch.erase(key)
				if part.indices.is_empty():
					continue
				var mesh := part.build()
				mesh.resource_name = key.get_slice("/",0)
				art.parts[key] = mesh
				if not key.begins_with("@"):
					SeaExterior.guns[key] = weakref(mesh)
				if Time.get_ticks_usec() >= until:
					return false
			batches.pop_back()
		SeaExterior._ships[id] = weakref(art)
		return true


static func cached(id: String) -> SeaExterior:
	return _ships[id].get_ref() as SeaExterior if _ships.has(id) else null


static func for_ship(spec: SeaSpec, finish := SeaPaint.STANDARD, dock := false) -> SeaExterior:
	var art := cached(spec.id)
	if not art:
		var build := Preview.new(spec,finish,dock)
		build.join()
		while not build.advance(true):
			pass
		art = build.art
	return art


## Some mounts follow the slope of the deck or rotate with a turret.
## The mask and the visible mesh use the very same local transform.
static func light_site(site: Dictionary) -> Transform3D:
	var basis := Basis(Vector3.UP,deg_to_rad(site.yaw))
	if site.has("rotation"):
		var q: Array = site.rotation
		basis = Basis(Quaternion(q[0],q[1],q[2],q[3]).normalized())
	return Transform3D(basis,SeaLayout.vec(site.pos))


func equip(model: SeaModel, moored: bool) -> void:
	var spec := model.ship.spec
	for key: String in parts:
		if not key.begins_with("@"):
			continue
		# At action stations the launch rails are clear of aircraft.
		# Folded reserves on their deck trolleys can remain in place.
		if not moored and key.ends_with("@scouts"):
			continue
		var parent := model.detailed
		if key in ["@hull","@tops"]:
			parent = model.bare
		elif key.begins_with("@roof"):
			parent = model.mount_nodes[key.trim_prefix("@roof").get_slice("/",0).to_int()]
		var material := SeaScout.finish(spec) if key.contains("@scouts") else model.material
		var instance := SeaMesh.mount(parent,parts[key],material)
		if key.begins_with("@station/"):
			var site: Array = plan.gear[key.get_slice("/",1).to_int()]
			instance.position = Vector3(site[1],site[2],site[3])
			var gun := SeaDirector.gun(spec,site)
			instance.rotation.y = model.ship.train[gun]
			model.directors[instance] = gun
		if key.begins_with("@search/"):
			var site: Array = plan.gear[key.get_slice("/",1).to_int()]
			instance.position = Vector3(site[1],site[2],site[3])
			var yaw := deg_to_rad(site[7]) if site.size()>7 else 0.0
			instance.rotation.y = yaw
			model.radars[instance] = Vector2(yaw,0.0 if moored else SeaRadar.RPM[site[0]]*TAU/60.0)
		if key.begins_with("@roof"):
			model.roof_gear.append(instance)
		if key in ["@wire","@rails"]:
			instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var sets := {}
	for site: Dictionary in spec.layout.aa:
		var key: String = site.model
		var frame := light_site(site)
		if site.parent >= 0:
			var mount := SeaMesh.mount(model.mount_nodes[site.parent],parts[key],model.material)
			mount.transform = frame
			model.roof_gear.append(mount)
		else:
			if not sets.has(key):
				sets[key] = []
			sets[key].append(frame)
	for key: String in sets:
		var frames: Array = sets[key]
		var batch := MultiMesh.new()
		batch.transform_format = MultiMesh.TRANSFORM_3D
		batch.mesh = parts[key]
		batch.instance_count = frames.size()
		for i: int in frames.size():
			batch.set_instance_transform(i,frames[i])
		var mounts := MultiMeshInstance3D.new()
		mounts.multimesh = batch
		mounts.material_override = model.material
		mounts.visibility_range_end = SeaMesh.HORIZON
		model.detailed.add_child(mounts)
