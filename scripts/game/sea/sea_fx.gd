class_name SeaFx
extends Node3D
## Reuse Frontline's simulated fireballs, rolling smoke, spray and sound.
## Cosmetic randomness stays out of the host's ballistic seed.

var fx := Vfx.new()
var streaks := MultiMesh.new()
var boilers: Dictionary[int, Array] = {}
var fires: Dictionary[int, Node3D] = {}
var screens: Dictionary[Vector4, Node3D] = {}
var tracks := PackedVector4Array()
var track_count := 0
var engine: AudioStreamPlayer
var camera: Camera3D
var violent := 0.0
var _alert := -3.0


func _ready() -> void:
	add_child(fx)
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
	streaks.custom_aabb = AABB(Vector3(-62000,-2,-62000),Vector3(124000,14000,124000))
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


func event(e: Array, model: SeaModel, focus: int) -> void:
	var s := model.ship
	var own := s.index == focus
	var p: Vector3 = e[2]
	# Match the compressed time and distances at sea, keeping the real bearing.
	var audio := camera.position.lerp(p,0.092)
	match int(e[0]):
		SeaBattle.Fx.GUN:
			var m := s.spec.mounts[e[3]]
			model.recoil[e[3]] = 1.0
			var k := m.mm / 380.0
			_boom(p + Vector3(e[4]) * k * 12.0, 21.0 * k * k * sqrt(m.barrels), true)
			Sfx.play("cannon",audio,2.0 if k > 0.7 else -4.0,clampf(1.14 - k * 0.52,0.54,1.1))
			if own:
				violent = maxf(violent,0.0013 * k)
		SeaBattle.Fx.SPLASH:
			var k: float = e[3] / 380.0
			fx.splash(p, minf(2.6,1.1 + k),1.1+k*2.4)
			Sfx.play("splash",audio, 3.0,0.48)
		SeaBattle.Fx.ROCK:
			_boom(p, float(e[3]) * 0.006)
		SeaBattle.Fx.STRIKE:
			var entry: Array = e[3]
			var damage := int(entry[5])
			if entry[4] == SeaArmor.TUBE:
				fx.splash(p,2.6,3.3)
			_boom(p, clampf(0.56 + damage * 0.00062,0.56,7.6))
			Sfx.play("ricochet" if entry[4] == SeaArmor.BOUNCE else "explosion",audio,-3.0,0.79)
			if own:
				violent = maxf(violent,0.0012 + damage * 0.00000052)
				Sfx.play("hit_metal_0",audio,1,0.45)
		SeaBattle.Fx.LAUNCH:
			Sfx.play("launch",audio,-2.0,0.55)
			_eject(model,int(e[3]))
		SeaBattle.Fx.SINK:
			_boom(p,13.0)
			Sfx.play("big_boom",audio,2.2,0.68)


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


func _boom(p: Vector3, size: float, powder := false) -> void:
	var cloud := fx.blasts.burst(p, size,"core",1.0,false)
	cloud.mesh.visibility_range_end = 41000.0
	if powder:
		cloud.material.set_shader_parameter("burn",0.69)
		cloud.material.set_shader_parameter("center_height",1.55)
		cloud.material.set_shader_parameter("opacity",1.36)
	else:
		cloud.material.set_shader_parameter("center_height",7.0)
	if size < 1.25 or camera.position.distance_to(p) > 1700:
		return
	var flash := OmniLight3D.new()
	flash.omni_range = 17.0 * sqrt(size)
	flash.omni_attenuation = 0.65
	flash.light_color = Color("ffc066")
	flash.light_energy = 19.0 if powder else 8.0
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
	for key: Vector4 in screens.keys():
		if not key in m.battle.screens:
			screens[key].queue_free()
			screens.erase(key)
	for key: Vector4 in m.battle.screens:
		if not screens.has(key):
			var h := fx.make_smoke_screen()
			h.scale = Vector3(40,6,40)
			add_child(h)
			h.position = Vector3(key.x,0,key.y)
			screens[key] = h
			fx.set_smoke_screen(h,SeaBattle.SCREEN/40.0)
		var d := camera.position.distance_to(screens[key].position)
		# Inside the bank the lookout still sees his own deck.
		screens[key].visible = d > SeaBattle.SCREEN * 1.12
	_projectiles(m, focus)


func _smoke(model: SeaModel) -> void:
	var s := model.ship
	for plume: GeometryInstance3D in boilers[s.index]:
		Vfx.set_emitting(plume,model.visible and s.hp > 0 and absf(s.knots) > 0.3)
	for i: int in 4:
		var id := s.index * 4 + i
		var burning := model.visible and s.fires[i] > 0.0 and s.hp > 0
		if burning and not fires.has(id):
			var flame := fx.make_burner(3.5)
			model.add_child(flame)
			for part: Node in flame.get_children():
				if part is CPUParticles3D or part is GPUParticles3D:
					part.set(&"local_coords",true)
			flame.scale = Vector3.ONE * 2.7
			var z := s.spec.length * (i - 1.5) * 0.22
			flame.position = Vector3((0.3 if i%2==0 else -0.3)*s.spec.half_width(z),s.spec.deck_y(z)+1.0,z)
			fires[id] = flame
			fx.set_burning(flame,1.0,0.85)
		elif not burning and fires.has(id):
			fx.set_burning(fires[id],0.0,0.0)
			fires[id].queue_free()
			fires.erase(id)


func _projectiles(m: SeaMode, focus: SeaShip) -> void:
	if m.battle.guns.rounds.size()>streaks.instance_count:
		streaks.instance_count = maxi(32,nearest_po2(m.battle.guns.rounds.size()))
	track_count = 0
	var drawn := 0
	var dt := m.acc if m.battle.winner == SeaBattle.ONGOING else 0.0
	var tan_half := camera.size/(2*camera.near) if camera.projection==Camera3D.PROJECTION_FRUSTUM else tan(deg_to_rad(camera.fov*.5))
	for r: SeaGuns.Round in m.battle.guns.rounds:
		if not r.visible and m.side >= 0 and m.battle.ships[r.shooter].team != m.side:
			continue
		var head := r.pos + r.velocity * dt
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
