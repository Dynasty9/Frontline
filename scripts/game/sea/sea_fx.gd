class_name SeaFx
extends Node3D
## Reuse Frontline's simulated fireballs, rolling smoke, spray and sound.
## Cosmetic randomness stays out of the host's ballistic seed.

var fx := Vfx.new()
var guns := BatteryFx.new()
var streaks := MultiMesh.new()
var boilers: Dictionary[int, Array] = {}
var fires: Dictionary[int, Node3D] = {}
var wreck_times: Dictionary[int, float] = {}
var screens: Dictionary[Vector4, Node3D] = {}
var tracks := PackedVector4Array()
var track_count := 0
var boils := PackedVector4Array()
var engine: AudioStreamPlayer
var camera: Camera3D
var violent := 0.0
var _alert := -3.0
const BOUNDS := AABB(Vector3(-62000,-10,-62000),Vector3(124000,14000,124000))


## Share the land game's pooled metal, sparks and smoke without its
## terrain or camera. No nodes or lights per fragment of a salvo.
class BatteryFx extends GunFx:
	func _ready() -> void:
		process_priority = -100
		_fl = _ring(vfx.quad, FLASH_SHADER, 128, false, 0.0)
		_sp = _ring(vfx.quad, SPARK_SHADER, 384, false, 0.0)
		_ch = _ring(_shard_mesh(), CHUNK_SHADER, 256, false, 0.0)
		_pf = _ring(vfx.quad, PUFF_SHADER, 320, false, 0.0)
		(_fl.mi.material_override as ShaderMaterial).set_shader_parameter("noise_tex", vfx.noise_tex)
		(_pf.mi.material_override as ShaderMaterial).set_shader_parameter("noise_tex", vfx.noise_tex)
		for ring: Ring in [_fl, _sp, _ch, _pf]:
			ring.mm.custom_aabb = SeaFx.BOUNDS
			ring.mi.custom_aabb = SeaFx.BOUNDS

	func _process(dt: float) -> void:
		_dt = dt
		now += dt
		for mat: ShaderMaterial in _mats:
			mat.set_shader_parameter("now", now)


func _ready() -> void:
	add_child(fx)
	guns.vfx = fx
	add_child(guns)
	tracks.resize(32)
	for mat: ShaderMaterial in [fx.smoke_mat, fx.spray_mat, fx.screen_volume_mat, fx.flare_smoke_mat]:
		Mats.set_shared(mat, &"sun_dir", Basis.from_euler(Vector3(deg_to_rad(-46),deg_to_rad(-72),0)).z)
	# Feed the same luminous head and tapered trail as the land guns
	# a fresh tangent for each ballistic arc. Only live rounds draw.
	var ink := ShaderMaterial.new()
	ink.shader = Shader.new()
	ink.shader.code = GunFx.TRACER_SHADER
	ink.set_shader_parameter("now",1.0)
	ink.set_shader_parameter("focus_d",0.0)
	streaks.transform_format = MultiMesh.TRANSFORM_3D
	streaks.use_colors = true
	streaks.mesh = QuadMesh.new()
	streaks.custom_aabb = BOUNDS
	var node := MultiMeshInstance3D.new()
	node.multimesh = streaks
	node.material_override = ink
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(node)
	add_child(Sfx.make_ambience("wind",-17.0))
	engine = Sfx.make_ambience("prop",-24.0)
	engine.pitch_scale = 0.56
	add_child(engine)


func attach(model: SeaModel) -> void:
	var s := model.ship
	var list: Array = []
	boilers[s.index] = list
	var span: float = model.art.plan.funnels[0][3]
	for p: Vector3 in model.outlets:
		var pm := fx._pm(Vector3.UP,15.0,6.0,10.0,Vector3(0.8,-1.1,6.0),0.96*span,1.46*span)
		pm.scale_curve = fx._curve([Vector2(0,0.75),Vector2(0.25,1.35),Vector2(1,3.9)])
		pm.color_ramp = fx._ramp([0.0,0.07,0.52,1.0],[Color(0.12,0.13,0.14,0),Color(0.1,0.105,0.11,0.29),Color(0.22,0.19,0.17,0.11),Color(0.25,0.24,0.22,0)])
		var steam := fx._sys(34,5.0,pm,fx.smoke_mat)
		steam.one_shot = false
		steam.local_coords = true
		steam.visibility_aabb = AABB(Vector3(-60,-40,-40),Vector3(130,130,180))
		steam.explosiveness = 0
		var emitter := Vfx.part(steam)
		model.add_child(emitter)
		emitter.position = p
		list.append(emitter)


## Bring a contact in the director's narrow field into earshot, but
## keep its bearing, attenuation and a short acoustic delay.
func _sound_position(p: Vector3) -> Vector3:
	var scale_m := .092
	if camera.projection == Camera3D.PROJECTION_FRUSTUM and camera.is_position_in_frustum(p):
		scale_m *= clampf(pow(camera.size/(.83*camera.near),.63),.032,1.0)
	return camera.position.lerp(p,scale_m)


func event(e: Array, model: SeaModel, focus: int) -> void:
	var s := model.ship
	var own := s.index == focus
	var p: Vector3 = e[2]
	# Match the compressed time and distances at sea, keeping the real bearing.
	var audio := _sound_position(p)
	match int(e[0]):
		SeaBattle.Fx.GUN:
			var m := s.spec.mounts[e[3]]
			model.recoil[e[3]] = 1.0
			var k := m.mm / 380.0
			# The bearing to the target misses the guns' elevation. Each
			# jet starts at its own bore, then feeds one cloud per mount.
			var yaw := s.train[e[3]]
			var pitch := s.raise_gun[e[3]]
			var bore := s.pose.basis * Vector3.FORWARD.rotated(Vector3.RIGHT,pitch).rotated(Vector3.UP,yaw)
			for barrel: int in m.barrels:
				var tip := s.pose * m.muzzle(barrel,yaw,pitch)
				guns.flame(tip, bore * k * randf_range(14.0,18.0), 4.3*k, 0.16, GunFx.HOT)
			_boom(p + bore * k * 11.0, 17.0 * k * k * sqrt(m.barrels), bore)
			Sfx.play("cannon",audio,2.0 if k > 0.7 else -4.0,clampf(1.14 - k * 0.52,0.54,1.1))
			if own:
				violent = maxf(violent,0.0013 * k)
		SeaBattle.Fx.SPLASH:
			var k: float = e[3] / 380.0
			fx.splash(p, minf(2.6,1.1 + k),1.1+k*2.4)
			_boil(p,9.0 + k*16.0)
			Sfx.play("splash",audio, 3.0,0.48)
		SeaBattle.Fx.ROCK:
			_boom(p, float(e[3]) * 0.006)
		SeaBattle.Fx.STRIKE:
			_strike(e,model,audio)
			if own:
				violent = maxf(violent,0.0012 + float(e[3][5]) * 0.00000052)
		SeaBattle.Fx.LAUNCH:
			Sfx.play("launch",audio,-2.0,0.55)
			_eject(model,int(e[3]))
		SeaBattle.Fx.SINK:
			Sfx.play("hit_metal_1",audio,2.0,0.27)


func _strike(e: Array, model: SeaModel, audio: Vector3) -> void:
	var s := model.ship
	var entry: Array = e[3]
	var kind: String = entry[4]
	# Older LAN hosts sent the report and world position alone.
	var at: Vector3 = e[4] if e.size() >= 8 else s.pose.inverse()*Vector3(e[2])
	var spray: Vector3 = e[5] if e.size() >= 8 else Vector3.UP
	var k := clampf(float(e[6])/380.0,.24,1.3) if e.size() >= 8 else .75
	var gun := int(e[7]) if e.size() >= 8 else -1
	var p := s.pose*at
	var d := s.pose.basis*spray
	var hole := kind != SeaArmor.STOP and kind != SeaArmor.BOUNCE
	if hole:
		model.impact_time = float(entry[0])
		model.loss = kind
		model.breach = at
		model.burst = e[8] if kind == SeaArmor.VITAL and e.size() > 8 else Vector3.INF
	if kind == SeaArmor.TUBE:
		model.scar(at,-1,6.4)
		_torpedo_hit(p,int(entry[5]))
		Sfx.play("big_boom",audio,1.0,.58)
		Sfx.play("splash",audio,2.0,.51)
		return
	model.scar(at,gun,k*(1.65 if hole else -1.21))
	Sfx.play("hit_metal_0" if hole else "hit_metal_1",audio,-2.5,.94-.36*k)
	_spall(p+d*.36,d,s.velocity,k,kind == SeaArmor.BOUNCE)
	if kind == SeaArmor.BOUNCE:
		Sfx.play("ricochet",audio,0.0,.73)
	elif kind == SeaArmor.OVER:
		if e.size() >= 10 and at.distance_to(e[8]) > .1:
			var through: Vector3 = e[8]
			model.scar(through,int(e[9]),k*2.06)
			_spall(s.pose*through,s.pose.basis*(through-at).normalized(),s.velocity,.76*k,false)
	elif hole or entry[3] == SeaSpec.HE:
		_boom(p+d*.62,1.4*k*k)
		guns.flame(p,(d+Vector3.UP*.83)*11.0*k,6.0*k,.27,GunFx.HOT)
		for i: int in 3:
			var delay := .078*i
			var gas := d*13+Vector3.UP*11+GunFx._jit(5.0)
			guns.puff(p+s.velocity*delay,s.velocity+gas*k,1.37*k,6.8*k,2.2,Color(.19,.17,.14,.78),
				1.1,1.8,0.0,.8,delay,.31-i*.057)
		Sfx.play("explosion",audio,.5,.68 if kind == SeaArmor.VITAL else .87)
		if kind == SeaArmor.VITAL:
			var vent := _vent(model,at.z)
			_erupt(s.pose*vent,k*.62)
			model.scar(vent,-1,k*5.8)


func _spall(p: Vector3, dir: Vector3, velocity: Vector3, k: float, skip: bool) -> void:
	guns.flash(p,4.9*k,.14,GunFx.HOT)
	if skip:
		guns.spark(p,velocity+dir*348.0,.53,GunFx.HOT,.19*k,.048,.18,19.0,0.0)
	for i: int in int(23*sqrt(k)*Settings.fx_mult()):
		var axis := dir + GunFx._jit(.32 if skip else 1.0) + Vector3.UP*.32
		var v := axis.normalized()*randf_range(21,72)*sqrt(k)
		guns.spark(p,velocity+v,randf_range(.24,.75),GunFx.HOT,.087*k,.042,1.06,13.0,0.0)
		if not skip and i%3 == 0:
			guns.chunk(p,velocity+.54*v,Vector3(.4,.09,.23)*k,2.8,SeaColors.STEEL,-2.0)
	guns.puff(p,velocity+dir*6.0,.65*k,4.8*k,1.8,Color(.38,.35,.33,.66),1.3,1.7)


func _vent(model: SeaModel, z: float) -> Vector3:
	var s := model.ship.spec
	return Vector3(signf(model.breach.x)*s.half_width(z)*.66,s.deck_y(z)+.25,z)


func _erupt(p: Vector3, k: float) -> void:
	_boom(p,20.0*k*k)
	guns.flame(p,Vector3.UP*36.0*k,12.0*k,.62,Color(1.0,.34,.06,.77))
	guns.flash(p+Vector3.UP*3.0,12.0*k,.23,GunFx.HOT)
	for i: int in int(45*Settings.fx_mult()):
		var v := (GunFx._jit(.76)+Vector3.UP)*randf_range(20,51)*sqrt(k)
		guns.spark(p,v,randf_range(.62,2.0),GunFx.HOT,.13*k,.041,.69,11.4,0.0)
		if i%2 == 0:
			var shard := Vector3(1.3,.18,.71)*randf_range(.35,1.24)*k
			guns.chunk(p,v*.71,shard,6.0,SeaColors.STEEL*randf_range(.26,.88),-2.0)


## Time comes from the wreck, so fast play, late snapshots and the
## post-battle view all fire a cue just once. Flooding doesn't blow a magazine.
func _wreck(model: SeaModel) -> void:
	var s := model.ship
	var age := model.sink_age
	var last: float = wreck_times.get(s.index,maxf(-.01,age-.2))
	if not wreck_times.has(s.index):
		model.air_pockets = model.outlets.duplicate()
		for i: int in s.spec.main_count:
			model.air_pockets.append(s.spec.mounts[i].pos)
		for side: int in [-1,1]:
			var z := side*s.spec.length*.476
			model.air_pockets.append(Vector3(0,s.spec.deck_y(z),z))
	wreck_times[s.index] = age
	var explosive := model.loss in [SeaArmor.VITAL,SeaArmor.PEN] and s.sunk_at-model.impact_time < .1
	var k := sqrt(s.spec.beam/34.0)
	var vent := _vent(model,clampf(model.breach.z,-.32*s.spec.length,.32*s.spec.length))
	var p := model.transform*vent
	if explosive and last < .62 and age >= .62:
		_erupt(p,1.74*k if model.loss == SeaArmor.VITAL else .93*k)
		model.scar(vent,-1,10.2*k)
		Sfx.play("big_boom",_sound_position(p),2.2,.68)
	if last < 2.35 and age >= 2.35:
		if explosive and model.loss == SeaArmor.VITAL:
			var rupture := model.transform*model.rupture()
			_erupt(rupture,k*(1.25 if model.blown_mount >= 0 else .84))
			Sfx.play("explosion",_sound_position(rupture),-2.2,.63)
		else:
			var funnel := model.transform*model.outlets[0]
			guns.puff(funnel,Vector3.UP*15,2*k,13*k,5.0,Color(.55,.56,.57,.74),.66,2.4)
	if floorf(age/.33) > floorf(last/.33) and explosive and p.y > 0:
		var wind := Vector3(4,12,1)+GunFx._jit(2.8)
		guns.puff(p,wind,2.8*k,12*k,4.6,Color(.10,.093,.084,.86),.36,3.6,0.0,1.0,0.0,.85)
		guns.flame(p,wind*k,5.2*k,.43,Color(1.0,.59,.15,.82))
	# A spray of trapped air exactly as each barbette, funnel and end
	# crosses the waterline. Skip long-submerged parts on a late join.
	for i: int in range(model.air_pockets.size()-1,-1,-1):
		p = model.transform*model.air_pockets[i]
		if p.y > 0.0:
			continue
		model.air_pockets.remove_at(i)
		if p.y < -4.0:
			continue
		p.y = 0.0
		var last_air := model.air_pockets.is_empty()
		_boil(p,(43.0 if last_air else randf_range(17,34))*k)
		guns.puff(p,Vector3.UP*5,2*k,12*k,3.3,Color(.66,.73,.76,.43),.87,1.2)
		fx.splash(p,1.6,k*(1.63 if last_air else .84))
		Sfx.play("splash",_sound_position(p),.7 if last_air else -3.2,.42)


## Visual release from the actual guides. The simulation already owns
## the fan and the running depth, and the wake follows its positions.
func _eject(model: SeaModel, i: int) -> void:
	var s := model.ship
	var bank := s.spec.mounts[i]
	if bank.hidden:
		return
	var frame := s.pose*Transform3D(Basis(Vector3.UP,s.train[i]),bank.pos)
	var center := bank.fire[0].lerp(bank.fire[-1],.5)
	frame.origin = frame*center
	var rail := -frame.basis.z
	fx.puff("smoke",frame.origin+rail*bank.tube_length,rail)
	var eject := Node3D.new()
	add_child(eject)
	eject.transform = frame
	for rear: Vector3 in bank.fire:
		SeaMesh.mount(eject,model.art.parts[bank.model+"/projectile"],model.material).position = rear-center
	var speed := float(s.spec.torpedo[2])*SeaSpec.TRAVEL
	var velocity := s.velocity
	var drop := func(run: float) -> void:
		var t := smoothstep(bank.tube_length*.79,23.0,run)
		eject.transform = frame.rotated_local(Vector3.RIGHT,-.34*sin(t*PI))
		eject.position += rail*run+velocity*(run/speed)*(1.0-t)
		eject.position.y = lerpf(eject.position.y,-2.1,t*t)
	var release := eject.create_tween()
	release.tween_method(drop,0.0,16.0,16.0/speed)
	release.tween_callback(func() -> void:
		var entry := eject.position+rail*(bank.tube_length*.7)
		entry.y = .11
		fx.splash(entry,.70,.97))
	release.tween_method(drop,16.0,23.0,7.0/speed)
	release.tween_callback(eject.queue_free)


## Most of a submerged detonation stays below the waterline.
func _torpedo_hit(p: Vector3, damage: int) -> void:
	var power := clampf(damage/16000.0,0.35,1.0)
	p.y = 0.0
	guns.flash(p+Vector3.UP,8.0 + 5.0*power,0.18,GunFx.HOT)
	fx.splash(p,2.6,(1.65 + 0.72*power)*randf_range(0.88,1.12))
	_boil(p,36.0 + 20.0*power)


func _boil(p: Vector3, radius: float) -> void:
	if boils.size() == 8:
		boils.remove_at(0)
	boils.append(Vector4(p.x,p.z,0.0,radius))


func _boom(p: Vector3, size: float, bore := Vector3.ZERO) -> void:
	var powder := bore != Vector3.ZERO
	var cloud := fx.blasts.burst(p,maxf(size,2.0),"core",1.0,false)
	cloud.mesh.scale *= sqrt(minf(size*.5,1.0))
	cloud.mesh.visibility_range_end = 41000.0
	# Powder disperses along the bore. A deck rupture keeps its tall
	# column; a shell burst hangs low against the plate it struck.
	cloud.life = randf_range(3.6,4.3) if powder else minf(8.4,2.6+.82*sqrt(size))
	cloud.material.set_shader_parameter("duration",cloud.life)
	cloud.material.set_shader_parameter("wind",Fires.WIND*3.0+bore*8.0)
	if powder:
		cloud.material.set_shader_parameter("burn",.38)
		cloud.material.set_shader_parameter("center_height",4.8)
		cloud.material.set_shader_parameter("last_frame",38.0)
		cloud.material.set_shader_parameter("opacity",.34)
		cloud.material.set_shader_parameter("tint",Color("7d7f84"))
		cloud.material.set_shader_parameter("thin_tint",Color("bcbcc0"))
		cloud.material.set_shader_parameter("fade_start",.19)
	else:
		cloud.material.set_shader_parameter("burn",minf(2.5,.28+.30*sqrt(size)))
		cloud.material.set_shader_parameter("center_height",6.3)
	var scoped := camera.projection == Camera3D.PROJECTION_FRUSTUM and camera.is_position_in_frustum(p)
	if size < 1.25 or (not scoped and camera.position.distance_to(p) > 1700):
		return
	var flash := OmniLight3D.new()
	flash.omni_range = 17.0 * sqrt(size)
	flash.omni_attenuation = 0.65
	flash.light_color = Color("ffc066")
	flash.light_energy = 13.0 if powder else 8.0
	add_child(flash)
	flash.position = p
	var light := flash.create_tween()
	light.tween_property(flash, "light_energy", 0.0, 0.37)
	light.tween_callback(flash.queue_free)


func animate(m: SeaMode, models: Array[SeaModel], focus: SeaShip, dt: float) -> void:
	violent *= exp(-dt*4.0)
	engine.volume_db = -23.0 + absf(focus.knots) * 0.16 if focus.hp > 0 else -70.0
	for model: SeaModel in models:
		_smoke(model)
		if model.visible and model.ship.sunk_at >= 0:
			_wreck(model)
	for key: Vector4 in screens.keys():
		if not key in m.battle.screens:
			screens[key].queue_free()
			screens.erase(key)
	for key: Vector4 in m.battle.screens:
		if not screens.has(key):
			var h := fx.projectiles.make_smoke_screen()
			h.scale = Vector3(40,6,40)
			add_child(h)
			h.position = Vector3(key.x,0,key.y)
			screens[key] = h
			fx.projectiles.set_smoke_screen(h,SeaBattle.SCREEN/40.0)
		var d := camera.position.distance_to(screens[key].position)
		# Inside the bank the lookout still sees his own deck.
		screens[key].visible = d > SeaBattle.SCREEN * 1.12
	_projectiles(m, focus)
	for i: int in range(boils.size()-1,-1,-1):
		boils[i].z += dt/5.0
		if boils[i].z >= 1.0:
			boils.remove_at(i)


func _smoke(model: SeaModel) -> void:
	var s := model.ship
	for plume: GeometryInstance3D in boilers[s.index]:
		Vfx.set_emitting(plume,model.visible and s.hp > 0 and absf(s.knots) > 0.3)
	for i: int in 4:
		var id := s.index * 4 + i
		var burning := model.visible and s.fires[i] > 0.0
		if burning and s.hp <= 0:
			burning = fires.has(id) and fires[id].global_position.y > 0.0
		if burning and not fires.has(id):
			var flame := fx.fire_views.make_burner(3.5)
			model.add_child(flame)
			for part: Node in flame.get_children():
				if part is CPUParticles3D or part is GPUParticles3D:
					part.set(&"local_coords",true)
			flame.scale = Vector3.ONE * 2.7
			var z := s.spec.length * (i - 1.5) * 0.22
			flame.position = Vector3((0.3 if i%2==0 else -0.3)*s.spec.half_width(z),s.spec.deck_y(z)+1.0,z)
			fires[id] = flame
			fx.fire_views.set_burning(flame,1.0,0.85)
		elif not burning and fires.has(id):
			fx.fire_views.set_burning(fires[id],0.0,0.0)
			fires[id].queue_free()
			fires.erase(id)


func _projectiles(m: SeaMode, focus: SeaShip) -> void:
	track_count = 0
	if m.battle.winner != SeaBattle.ONGOING:
		streaks.visible_instance_count = 0
		return
	if m.battle.guns.rounds.size()>streaks.instance_count:
		streaks.instance_count = maxi(32,nearest_po2(m.battle.guns.rounds.size()))
	var drawn := 0
	var tan_half := camera.size/(2*camera.near) if camera.projection==Camera3D.PROJECTION_FRUSTUM else tan(deg_to_rad(camera.fov*.5))
	for r: SeaGuns.Round in m.battle.guns.rounds:
		if not r.visible and m.side >= 0 and m.battle.ships[r.shooter].team != m.side:
			continue
		var head := r.pos + r.velocity * m.acc
		var dist := head.distance_to(camera.position)
		var scale_m := dist*tan_half
		var width := 1.14
		var dir := r.velocity.normalized()
		var col := Color(.62,.82,1.0,1.15)
		if r.shell:
			width = maxf(.20,r.shell.caliber*.0015)
			col = Color(1.0,.81,.55,3.0) if r.shell.kind==SeaSpec.AP else GunFx.TRACER_COLS[1]
		else:
			if head.y>0:
				continue
			head.y = maxf(head.y, 0.93)
			dir.y = 0
			dir = dir.normalized()
			if m.battle.ships[r.shooter].team != focus.team and head.distance_to(focus.pos) < 1700 and m.elapsed > _alert + 3.0:
				_alert = m.elapsed
				Sfx.ui("ping_alert")
			# Nearby bubbles belong to the ocean surface. Only use a thin
			# distant trace once the wake is smaller than a pixel.
			if scale_m < 1450 and track_count < tracks.size():
				var length_m := clampf(head.distance_to(r.origin)-18.0,1,165) if m.server else 165.0
				tracks[track_count] = Vector4(head.x, head.z, dir.x * length_m, dir.z * length_m)
				track_count += 1
				continue
		var span := clampf(scale_m*.18,36.0,174.0) if r.shell else 118.0
		if m.server:
			span = minf(span,head.distance_to(r.origin))
		var v := dir*span
		streaks.set_instance_transform(drawn,Transform3D(Basis(v,Vector3(span,width,span),Vector3.ZERO),head-v))
		streaks.set_instance_color(drawn,col)
		drawn += 1
	streaks.visible_instance_count = drawn
