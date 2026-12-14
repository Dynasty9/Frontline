class_name SeaView
extends Node3D
## Presentation only. Helm, chart and sight send the same orders to the
## host, so changing the view never moves a ship or changes a replay.

const ACTIONS := ["drive_fwd","drive_back","drive_brake","pilot_fire","pilot_mark","pilot_exit","pilot_zoom",
	"pilot_view","pilot_smoke","pilot_missile","sea_first","sea_second","sea_tubes","sea_spread","sea_repair","sea_auto",
	"sea_cycle","sea_center","sea_fire","tactical","log","help","hide_hud","cam_zoom_in","cam_zoom_out"]
enum Lens { HELM, SIGHT, SALVO }
var mode: SeaMode
var hud: SeaHud
var fx: SeaFx
var focus := 0
var lens := Lens.HELM
var drift := 0.0
var angle := 0.27
var distance := 1.0
var magnification := 1.0
var framing := Vector4()
var previous_lens := -1
var optical := 0.0
var pan := Vector2.ZERO
var pan_goal := Vector2.ZERO
var pin_offset := Vector2.ZERO
var pan_pin := Vector3.INF
var tracked := -1
var sweep := 1.0
var old_look := Basis()
var old_ratio := 0.0
var old_shift := Vector2.ZERO
var return_lens := Lens.HELM
var chase := 1.0
var chase_goal := 1.0
var chase_pan := Vector2.ZERO
var chase_angles := Vector2.ZERO
var trace := -1
var followed: SeaGuns.Round
var last_tick := -1
var linger := 0.0
var message := ""
var timer := 0.0
var ending := 0.0
var results_at := INF
var wreck: SeaModel
var watching := false
var helm := 0
var correcting := false
var panning := MOUSE_BUTTON_NONE
var drag := Vector2.INF
var orbit_press := Vector2.INF
var hover: SeaArmor.Plate
var on_aim: SeaArmor.Plate
var mark := Vector3.ZERO
var aimed_mark := Vector3.ZERO
var bank := -1
var sample_in := 0.0
var trigger := ""
var single := false
var retry_in := 0.0
var fired := 0.0
var scene := SeaScene.new()
var camera := Camera3D.new()
var stage: Node3D
var models: Array[SeaModel] = []


func _ready() -> void:
	add_child(scene)
	camera.near = 0.35
	camera.far = 58900.0
	camera.environment = scene.env
	add_child(camera)
	camera.make_current()
	get_window().focus_exited.connect(_release)


func _reset(m: SeaMode) -> void:
	mode = m
	wreck = null
	watching = false
	if stage:
		remove_child(stage)
		stage.queue_free()
	models.clear()
	stage = Node3D.new()
	add_child(stage)
	hud = null
	fx = null
	camera.h_offset = 0.0
	camera.v_offset = 0.0
	camera.set_perspective(28.0,0.35,camera.far)
	scene.env.fog_density = 0.000041
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func port(m: SeaMode) -> void:
	_reset(m)
	var chart := SeaChart.new(49,false)
	for land: SeaChart.Island in chart.islands:
		land.center *= 0.43
		land.peak *= 0.75
	scene.load_chart(chart)
	scene.env.fog_density = 0.000155
	scene.env.ambient_light_energy = 0.83
	scene.sea.set_shader_parameter("harbour",true)
	var dock := SeaPort.new()
	dock.mode = mode
	dock.scene = scene
	dock.camera = camera
	stage.add_child(dock)


func engage(m: SeaMode) -> void:
	_reset(m)
	scene.load_chart(m.battle.chart)
	scene.env.ambient_light_energy = 0.58
	scene.sea.set_shader_parameter("harbour",false)
	fx = SeaFx.new()
	fx.camera = camera
	stage.add_child(fx)
	for ship: SeaShip in m.battle.ships:
		var paint: String = str(m.setup.get("finishes",{}).get(ship.spec.id,SeaPaint.STANDARD))
		var model := SeaModel.new(ship,false,paint)
		stage.add_child(model)
		models.append(model)
		fx.attach(model)
	select_ship(maxi(0,m.battle.owns(m.peer)))
	if not m.server and m.side == 1:
		select_ship(3 if m.battle.fleet else 1)
	hud = SeaHud.new()
	hud.view = self
	stage.add_child(hud)
	ending = 0.0
	last_tick = -1
	timer = 0.0
	if m.args.get("camera") == "sight":
		lens = Lens.SIGHT
	elif m.args.get("camera") == "chart":
		hud.chart.expand(true)
	if m.args.has("cam-yaw"):
		drift = float(m.args["cam-yaw"])
	if m.args.has("pitch"):
		angle = deg_to_rad(float(m.args.pitch))
	if m.args.has("zoom"):
		distance = maxf(0.2,float(m.args.zoom) / current().spec.length)
	if m.args.has("nohud"):
		hud.hide()
	_process(0.0)


func current() -> SeaShip:
	return mode.battle.ships[focus]


func captain() -> bool:
	var s := current()
	return mode.side == s.team and (s.owner == 0 or s.owner == mode.peer) and s.hp > 0.0 and mode.battle.winner == SeaBattle.ONGOING


func driving() -> bool:
	return captain() and current().manual and current().owner == mode.peer


func select_ship(index: int) -> void:
	if hud and helm != 0 and driving():
		order(SeaBattle.Cmd.RUDDER)
	focus = index
	previous_lens = -1
	helm = 0
	drift = 0.0
	angle = 0.27
	distance = 1.0
	magnification = 1.0
	lens = Lens.HELM
	trace = -1
	followed = null
	tracked = -1
	sweep = 1.0
	pan = Vector2.ZERO
	pan_goal = pan
	pan_pin = Vector3.INF
	fired = 0
	_release()


func next_ship() -> void:
	var b := mode.battle
	for i: int in range(1,b.ships.size()):
		var s := b.ships[(focus+i) % b.ships.size()]
		if s.hp > 0 and (mode.side < 0 or s.team == mode.side or b.winner != SeaBattle.ONGOING):
			select_ship(s.index)
			return


func event(e: Array) -> void:
	var n := int(e[1])
	fx.event(e,models[n],focus)
	if n == focus and (e[0] == SeaBattle.Fx.LAUNCH or (e[0] == SeaBattle.Fx.GUN and int(e[3]) < current().spec.main_count)):
		fired = 1.0
		timer = 0.0
	if e[0]==SeaBattle.Fx.STRIKE and int(e[3][1])==focus and not e[3][7] and hud:
		hud.hit_feedback(e[3])
	if e[0] == SeaBattle.Fx.SINK:
		var loss := models[n].ship.spec.title + " sunk"
		if hud.hit_pair == Vector2i(focus,n) and mode.elapsed-hud.hit_at < .4 and hud.hit_total > 0:
			loss += "   ·   %s   −%s HP" % [hud.last_result,UiKit.fmt_num(hud.hit_total)]
		note(loss,4.0)
		if n == focus:
			lens = Lens.HELM


func finish() -> void:
	ending = 0.01
	for model: SeaModel in models:
		if is_equal_approx(model.ship.sunk_at,mode.battle.time):
			wreck = model
	results_at = 7.0 if wreck and not UiMotion.reduced() else 3.0
	hud.chart.expand(false)
	Sfx.ui("objective_done" if mode.side == mode.battle.winner else "objective_failed")


## Orbit the last loss without taking the helm or changing whose
## damage and hit report the results page will show.
func watch_wreck() -> void:
	if not wreck or not wreck.visible:
		return
	hud.dismiss()
	hud.chart.expand(false)
	hud.chart.hide()
	watching = true
	results_at = wreck.sink_duration
	select_ship(focus)
	drift = -1.96 if wreck.breach.x < 0.0 else 1.96
	angle = .098
	distance = maxf(.92,1.65*hud.size.y/hud.size.x)


func note(text: String, duration := 2.3) -> void:
	message = text
	timer = duration


func order(op: SeaBattle.Cmd, arg := Vector3.ZERO) -> bool:
	if not captain():
		return false
	return mode.command(focus,op,arg)


func target(index: int) -> void:
	if order(SeaBattle.Cmd.TARGET,Vector3(index,0,0)):
		drift = 0.0
		pan_goal = Vector2.ZERO
		_release()
		note("Tracking " + mode.battle.ships[index].spec.title)


func next_target() -> void:
	var b := mode.battle
	var ship := current()
	for i: int in range(1,b.ships.size()+1):
		var s := b.ships[(maxi(0,ship.target)+i)%b.ships.size()]
		if s.team != ship.team and s.spotted and s.hp > 0:
			target(s.index)
			return
	note("No enemy in sight")


func _process(dt: float) -> void:
	if hud == null:
		return
	var b := mode.battle
	if last_tick < 0 and not mode.server and b.owns(mode.peer) >= 0:
		select_ship(b.owns(mode.peer))
	if mode.server or mode.side < 0 or b.owns(mode.peer) >= 0:
		last_tick = b.tick
	var s := current()
	timer -= dt
	if ending > 0 and not hud.modal:
		ending += dt
		if ending >= results_at:
			hud.result()
	if driving() and not hud.modal:
		var rudder := int(Keys.held("drive_left")) - int(Keys.held("drive_right"))
		if rudder != helm:
			order(SeaBattle.Cmd.RUDDER,Vector3(rudder,0,0))
			helm = rudder
	var time := b.time + (ending if ending > 0 else mode.acc)
	var ratio := camera.size/camera.near if camera.projection==Camera3D.PROJECTION_FRUSTUM else 2.0*tan(deg_to_rad(camera.fov*.5))
	var apparent := minf(1.0,ratio/.83)
	for model: SeaModel in models:
		var vessel := model.ship
		model.visible = b.visible_to(vessel,mode.side) and (vessel.sunk_at < 0 or time < vessel.sunk_at+model.sink_duration)
		if not model.visible:
			continue
		var pose := vessel.pose
		if vessel.hp > 0 and ending == 0:
			pose.origin += vessel.velocity * mode.acc
		var span := pose.origin.distance_to(camera.position) * apparent
		model.animate(dt,pose,time,span)
	var subject := wreck if watching else models[focus]
	var eye := subject.position
	if watching:
		# Follow the end that stays above the water as the hull pitches.
		var raised := -.43 if wreck.breach.z > 0 else .43
		eye += wreck.basis.z*raised*wreck.ship.spec.length*smoothstep(.18,.95,ending/wreck.sink_duration)
	eye.y = 0.0
	eye = _frame(subject.ship,eye,dt)
	var in_scope := lens==Lens.SIGHT and optical>=.96 and not s.free_aim and s.target>=0
	scene.light_target(camera,models[s.target] if in_scope else null)
	fx.animate(mode,models,subject.ship,dt)
	scene.animate(eye,models,time,fx)
	if fx.violent > 0.00006 and not UiMotion.reduced():
		var scale_fov := camera.size/camera.near if camera.projection == Camera3D.PROJECTION_FRUSTUM else camera.fov/45.0
		camera.rotate_object_local(Vector3.RIGHT,cos(time*47.0) * fx.violent * scale_fov)
	_fire_control(dt)
	bank = -1
	if s.selected_tubes and hud.visible and driving() and not hud.chart.full:
		for i: int in s.battery():
			if s.bearing[i] and (bank<0 or s.ready(i)):
				bank = i
				if s.ready(i):
					break
	var on_water := bank if lens==Lens.HELM and not watching else -1
	scene.torpedo_lane(s,on_water,b.guns.solution(b,s,true) if on_water>=0 else Vector3.ZERO)
	hud.update()


func _frame(s: SeaShip, eye: Vector3, dt: float) -> Vector3:
	var instant := UiMotion.reduced() or previous_lens < 0
	var blend := 1.0 if instant else 1.0-exp(-25.0*dt)
	var contact := -1 if watching else (-2 if s.free_aim else s.target)
	if contact != tracked:
		if tracked >= 0 and contact == -1:
			# Keep looking at the last bearing when a ship enters smoke.
			drift = angle_difference(s.yaw,framing.x)
			if lens == Lens.SIGHT:
				lens = Lens.HELM
			note("Contact lost",1.7)
		if previous_lens == Lens.SIGHT and lens == Lens.SIGHT and optical>=1.0:
			old_look = camera.basis
			old_ratio = camera.size/camera.near
			old_shift = camera.frustum_offset/camera.near
			sweep = 0.0
		pan = Vector2.ZERO
		pan_goal = pan
		pan_pin = Vector3.INF
		_release()
		tracked = contact
	sweep = 1.0 if instant else move_toward(sweep,1.0,dt/.31)
	var yaw := (s.yaw if watching else _bearing(s,eye))+drift
	framing.x = lerp_angle(framing.x,yaw,blend)
	framing.y = lerpf(framing.y,angle,blend)
	framing.z = lerpf(framing.z,distance,blend)
	# Interpolate field width and pan together so the point under the
	# cursor stays planted, even while several wheel events arrive.
	framing.w = 1.0/lerpf(1.0/maxf(.7,framing.w),1.0/magnification,blend)
	pan = pan.lerp(pan_goal,blend)
	if lens == Lens.SALVO:
		chase = lerpf(chase,chase_goal,blend)
		chase_angles = chase_angles.lerp(chase_pan,blend)
		if _follow_round(dt):
			scene.env.fog_density = 0.000041
			previous_lens = lens
			return camera.position
		lens = return_lens
	var goal := 1.0 if lens == Lens.SIGHT else 0.0
	optical = goal if instant or previous_lens==Lens.SALVO else move_toward(optical,goal,dt/.24)
	previous_lens = lens
	scene.env.fog_density = lerpf(0.000041,0.000006,optical)
	if optical>=1.0:
		return _sight(s,eye)
	_orbit(s,eye)
	if optical<=0:
		return eye
	var start := camera.transform
	var at := _sight(s,eye)
	var travel := smoothstep(0.0,.68,optical)
	var focus_in := smoothstep(.22,1.0,optical)
	camera.transform = start.interpolate_with(camera.transform,travel)
	camera.position.y += .095*s.spec.length*sin(PI*travel)
	# Move over the bridge first, then narrow the director's field.
	var ratio := exp(lerpf(log(2.0*tan(deg_to_rad(23.0))),log(camera.size/camera.near),focus_in))
	_frustum(ratio,lerpf(2.0,camera.near,focus_in),camera.frustum_offset/camera.near*focus_in)
	return at if focus_in>.54 else eye


func _bearing(s: SeaShip, eye: Vector3) -> float:
	if s.free_aim:
		return SeaShip.yaw_to(s.aim - eye)
	if s.target >= 0:
		return SeaShip.yaw_to(models[s.target].position - eye)
	return s.yaw


func _orbit(s: SeaShip, eye: Vector3) -> void:
	var back := Vector3.BACK.rotated(Vector3.UP,framing.x)
	var span := s.spec.length * framing.z * 1.055
	var pos := eye + back * cos(framing.y) * span + Vector3.UP * (s.spec.freeboard*1.9 + sin(framing.y)*span)
	var at := eye + Vector3.UP * (s.spec.freeboard * 1.85 + span * 0.075)
	if watching:
		at.y = s.spec.freeboard+span*.029
	# Prevent the chase camera from disappearing into a headland.
	for land: SeaChart.Island in mode.battle.chart.islands:
		if land.center.distance_squared_to(pos) < land.radius * land.radius:
			pos.y = maxf(pos.y,land.elevation(pos) + 16.0)
	camera.set_perspective(39.0 if watching else 46.0, 2.0, camera.far)
	camera.look_at_from_position(pos,at)


func _sight(s: SeaShip, eye: Vector3) -> Vector3:
	var at := eye + Vector3.FORWARD.rotated(Vector3.UP,s.yaw+drift) * 5600.0
	var length_m := 260.0
	if s.free_aim:
		at = s.aim
	elif s.target >= 0:
		var rival := models[s.target]
		length_m = rival.ship.spec.length
		at = rival.position + Vector3.UP * rival.ship.spec.freeboard * 0.9
		if rival.ship.sunk_at >= 0:
			at.y = rival.ship.spec.freeboard
	var pos := eye + Vector3.UP * (s.spec.freeboard + s.spec.hull().bridge_height + 16.0)
	var dist := pos.distance_to(at)
	# An elevated gunnery director keeps the fall of shot readable.
	pos.y = maxf(pos.y,dist * 0.0056)
	# Camera3D's perspective FOV stops at 1°. A narrow frustum
	# magnifies distant destroyers without moving the eye through islands.
	var plane := clampf(dist * 0.05, 5.0, 200.0)
	camera.look_at_from_position(pos,at if dist > 1 else pos + Vector3.FORWARD)
	# Translate the field of view on a fixed projection plane. Rotating
	# the eye to pan distorts wheel anchors on a nearby bow or stern.
	var depth := maxf(pos.distance_to(at),length_m*.89/.81)
	var ratio := length_m*.89/(depth*framing.w)
	if s.point_lock and s.target>=0 and magnification>1:
		var local := camera.basis.transposed()*(impact_point()-pos)
		var offset := Vector2(local.x,local.y)*depth/maxf(40,-local.z)
		if pan_pin==s.aim:
			var follow := (offset-pin_offset)*smoothstep(1,2,framing.w)
			pan_goal += follow
			pan += follow
		pin_offset = offset
		pan_pin = s.aim
	else:
		pan_pin = Vector3.INF
	var shift := pan/depth if s.target>=0 and not s.free_aim else Vector2.ZERO
	if sweep < 1.0:
		var u := smoothstep(.18,.82,sweep)
		var arc := old_look.z.angle_to(camera.basis.z)
		ratio = lerpf(old_ratio,ratio,u) + minf(.58,arc)*sin(sweep*PI)
		shift = old_shift.lerp(shift,u)
		camera.basis = old_look.slerp(camera.basis,u).orthonormalized()
	_frustum(ratio,plane,shift)
	return at


func _frustum(ratio: float, plane: float, shift: Vector2) -> void:
	camera.fov = maxf(1.0,rad_to_deg(2*atan(ratio*.5)))
	camera.set_frustum(ratio*plane,shift*plane,plane,camera.far)


## Camera3D.project_ray_normal assumes a centered near plane.
func _pointer_ray(px: Vector2) -> Vector3:
	if camera.projection!=Camera3D.PROJECTION_FRUSTUM:
		return camera.project_ray_normal(px)
	var uv := (px-hud.size*.5)*Vector2(1,-1)/hud.size.y
	var p := camera.frustum_offset+uv*camera.size
	return camera.basis*Vector3(p.x,p.y,-camera.near).normalized()


func _follow_round(dt: float) -> bool:
	for r: SeaGuns.Round in mode.battle.guns.rounds:
		if r.number != trace:
			continue
		followed = r
		var tube := r.shell==null
		var here := r.pos + r.velocity * mode.acc
		# The torpedo dips after launch. Keep a level horizon above
		# the wake while the camera clears the ship's rail and stacks.
		var dir := Vector3(r.velocity.x,0.0 if tube else r.velocity.y,r.velocity.z).normalized()
		var reach := 66.0 if tube else 82.0
		var height := 14.5 if tube else 19.0
		var offset := (Vector3.UP*height-dir*reach).rotated(Vector3.UP,chase_angles.x)
		offset.y += reach*sin(chase_angles.y)
		var pos := here + offset*chase
		var model := models[focus]
		var spec := model.ship.spec
		var local := model.transform.affine_inverse()*pos
		var deck := 1.0-smoothstep(0.0,64.0,maxf(absf(local.x)-spec.beam*.62,absf(local.z)-spec.length*.55))
		pos.y = maxf(pos.y,5+deck*(spec.hull().bridge_height+spec.freeboard))
		camera.set_perspective(43.0, 2.0, camera.far)
		var lead := (38.0 if tube else 64.0)*chase*(1.0-smoothstep(0.0,.51,chase_angles.length()))
		camera.look_at_from_position(pos,here + dir*lead)
		linger = 1.45
		return true
	followed = null
	linger -= dt
	return linger > 0.0


func _salvo_view() -> void:
	if lens == Lens.SALVO:
		lens = return_lens
		return
	var rounds := mode.battle.guns.rounds
	for i: int in range(rounds.size()-1,-1,-1):
		var r := rounds[i]
		if r.shooter == focus and not r.secondary:
			if not r.shell:
				# Adjacent serials in the latest bank. Stay near the
				# director's line instead of riding the outermost track.
				var half := (int(current().spec.torpedo[0])-1)>>1
				for j: int in range(i-1,maxi(-1,i-1-half),-1):
					if rounds[j].shooter!=focus or rounds[j].shell or rounds[j].number!=r.number-1:
						break
					r = rounds[j]
			return_lens = lens
			chase_angles = Vector2.ZERO
			chase_pan = chase_angles
			_release()
			lens = Lens.SALVO
			trace = r.number
			followed = r
			linger = 0.0
			return
	note("Fire a salvo or launch torpedoes first")


## The reticle marks the intended impact on the moving target.
## The second, lead position is where the batteries actually train.
func impact_point() -> Vector3:
	var s := current()
	if s.free_aim or s.target < 0:
		return s.aim
	var ship := models[s.target]
	var point := ship.position
	if s.point_lock:
		point = ship.transform*s.aim
	else:
		point += (ship.position-models[focus].position).cross(Vector3.UP).normalized()*s.correction.x
		point.y = _aim_height(ship.ship.spec)+s.correction.y
	if s.selected_tubes:
		point.y = 0.0
	return point


func _aim_height(target_spec: SeaSpec) -> float:
	return target_spec.freeboard*(.44 if current().main_shell().kind==SeaSpec.AP else .9)


func can_point() -> bool:
	var s := current()
	return lens==Lens.SIGHT and optical>.995 and sweep>.99 and driving() and not s.free_aim and s.target>=0


## Cast against the same surfaces that stop the shells. Starting the
## intersection near the hull keeps the tests precise at long range.
func pick_armor(px: Vector2) -> SeaArmor.Plate:
	if not can_point():
		return null
	var target_model := models[current().target]
	var rival := target_model.ship
	if not target_model.visible or rival.hp<=0:
		return null
	var inv := target_model.basis.transposed()
	var ray := inv*_pointer_ray(px)
	var start := inv*(camera.position-target_model.position)
	start += ray*maxf(0.0,-start.dot(ray)-rival.spec.length)
	var hull := rival.spec.hull()
	if hull.extents.grow(12.0).intersects_ray(start,ray)==null:
		return null
	var hits := hull.trace(rival.spec,start,ray,rival.train,SeaArmor.EXTERIOR)
	if hits.is_empty():
		return null
	mark = start+ray*hits[0].t
	var point := target_model.transform*mark
	if point.y < -.85 or scene.covers(camera.position,point):
		return null
	return hits[0].plate


func _lay_point(px: Vector2, offset: bool) -> void:
	drag = Vector2.INF
	if not can_point():
		return
	var s := current()
	hover = pick_armor(px)
	if hover:
		if not s.locked and not order(SeaBattle.Cmd.TARGET,Vector3(s.target,0,0)):
			return
		order(SeaBattle.Cmd.POINT,mark)
	elif offset:
		# Open water in the sight lets the captain trim the automatic
		# lead. Work in the plane of the target, in metres.
		var rival := models[s.target]
		var from := camera.position-rival.position
		var axis := Vector3(-from.x,0,-from.z).normalized()
		var ray := _pointer_ray(px)
		var at := from-ray*from.dot(axis)/maxf(.1,ray.dot(axis))
		var height := 0.0 if s.selected_tubes else at.y+rival.position.y-_aim_height(rival.ship.spec)
		order(SeaBattle.Cmd.CORRECT,Vector3(at.dot(axis.cross(Vector3.UP)),height,0))


func fire(once := false, mount := -1) -> bool:
	if not driving() or hud.modal or hud.chart.full:
		return false
	var s := current()
	if drag.is_finite():
		_lay_point(drag,true)
	var op := SeaBattle.Cmd.ONE if once or mount>=0 else SeaBattle.Cmd.FIRE
	var expected := 0 if s.free_aim else s.target+1
	if order(op,Vector3(mount+1,expected,0)):
		return true
	Sfx.ui("ui_tick",-15.0,.67)
	note(hud.readiness(mount),1.15)
	return false


func _release() -> void:
	trigger = ""
	correcting = false
	panning = MOUSE_BUTTON_NONE
	drag = Vector2.INF
	orbit_press = Vector2.INF
	hover = null
	on_aim = null


func _fire_control(dt: float) -> void:
	fired = maxf(0.0,fired-dt*2.8)
	if hud.chart.full or hud.modal or (not driving() and panning==MOUSE_BUTTON_NONE):
		_release()
		return
	if panning!=MOUSE_BUTTON_NONE:
		return
	sample_in -= dt
	if can_point() and sample_in<=0.0:
		sample_in = .04
		if drag.is_finite():
			_lay_point(drag,true)
		else:
			hover = pick_armor(get_viewport().get_mouse_position()) if not get_viewport().gui_get_hovered_control() else null
		_read_lock()
	elif not can_point():
		hover = null
		on_aim = null
	retry_in -= dt
	if trigger.is_empty():
		return
	if not Keys.held(trigger):
		trigger = ""
	elif retry_in<=0:
		var s := current()
		for i: int in s.battery():
			if s.ready(i):
				fire(single)
				retry_in = .34 if single else .14
				break


## The reticle may meet a different outer plate as the target turns.
## Keep both intersections so inspecting another plate never moves the lock.
func _read_lock() -> void:
	on_aim = null
	if not current().point_lock or current().selected_tubes:
		return
	var pointer := mark
	on_aim = pick_armor(camera.unproject_position(impact_point()))
	aimed_mark = mark
	mark = pointer


## A release must reach the helm even if it occurs over a button.
func _input(e: InputEvent) -> void:
	if not hud or e.is_pressed() or not (e is InputEventMouseButton or e is InputEventKey):
		return
	if e is InputEventMouseButton and e.button_index==panning:
		panning = MOUSE_BUTTON_NONE
	if e is InputEventMouseButton and e.button_index==MOUSE_BUTTON_RIGHT and correcting:
		if drag.is_finite() and not hud.chart.full and not hud.modal:
			_lay_point(drag,true)
		correcting = false
	if e is InputEventMouseButton and e.button_index==MOUSE_BUTTON_RIGHT and orbit_press.is_finite():
		if not hud.modal and not hud.chart.full and e.position.distance_to(orbit_press)<4.0:
			_helm_pick(e.position)
		orbit_press = Vector2.INF
	if not trigger.is_empty() and not Keys.held(trigger):
		trigger = ""


func _unhandled_input(e: InputEvent) -> void:
	if hud == null:
		return
	if e.is_action_pressed("ui_cancel"):
		if hud.modal:
			hud.dismiss()
		elif hud.chart.full:
			hud.chart.expand(false)
		elif ending > 0:
			hud.result()
		else:
			hud.pause()
		get_viewport().set_input_as_handled()
		return
	if hud.modal:
		return
	if lens==Lens.SIGHT and current().target>=0 and not current().free_aim and not hud.chart.full:
		if e is InputEventMouseMotion and panning!=MOUSE_BUTTON_NONE:
			var enemy := models[current().target].ship.spec
			pan_goal += e.relative*Vector2(-1,1)*(.89*enemy.length/(framing.w*hud.size.y))
			_limit_pan(enemy,1.0)
			return
		if e is InputEventMouseButton and e.pressed and (e.button_index==MOUSE_BUTTON_MIDDLE or (e.shift_pressed and e.button_index==MOUSE_BUTTON_RIGHT)):
			_release()
			if e.double_click:
				frame_aim()
				return
			panning = e.button_index
			return
	var buttons := MOUSE_BUTTON_MASK_RIGHT | (MOUSE_BUTTON_MASK_LEFT if watching else 0)
	if e is InputEventMouseMotion and e.button_mask & buttons and not hud.chart.full:
		if correcting and can_point():
			drag = e.position
		elif lens == Lens.HELM:
			if orbit_press.is_finite():
				if e.position.distance_to(orbit_press)<4.0:
					return
				orbit_press = Vector2.INF
			drift -= e.relative.x * 0.005
			angle = clampf(angle + e.relative.y * 0.004,0.06,1.3)
		elif lens == Lens.SALVO:
			chase_pan.x -= e.relative.x*.006
			chase_pan.y = clampf(chase_pan.y+e.relative.y*.005,-.83,1.4)
		elif lens == Lens.SIGHT and not current().free_aim and current().target < 0:
			drift -= e.relative.x * (camera.size/camera.near)/hud.size.y
		return
	if e is InputEventMagnifyGesture and e.factor > 0:
		_zoom(e.factor > 1,absf(log(e.factor))/(log(1.24) if lens==Lens.SIGHT else .14),e.position)
		return
	if e is InputEventPanGesture:
		_zoom(e.delta.y < 0,absf(e.delta.y)*0.5,e.position)
		return
	if not e.is_pressed() or e.is_echo():
		return
	if e is InputEventMouseButton and e.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]:
		_zoom(e.button_index == MOUSE_BUTTON_WHEEL_UP,e.factor,e.position)
		return
	if watching:
		return
	var action := Keys.action_for(e,ACTIONS)
	if action in ["pilot_fire","sea_fire"] and driving() and not hud.chart.full:
		if action=="pilot_fire" and e is InputEventMouseButton and lens != Lens.SALVO:
			if e.alt_pressed:
				_aim_at(e.position)
				return
			if can_point() and not correcting:
				_lay_point(e.position,false)
			elif current().target<0 and not current().free_aim:
				_aim_at(e.position)
		single = e is InputEventWithModifiers and e.shift_pressed
		trigger = action
		retry_in = .34 if single else .14
		fire(single)
	elif action=="" and e is InputEventMouseButton and e.button_index==MOUSE_BUTTON_RIGHT and driving() and not hud.chart.full:
		if can_point():
			correcting = true
			_lay_point(e.position,true)
		elif lens==Lens.HELM or (lens==Lens.SIGHT and optical>=.99):
			orbit_press = e.position
	elif action != "":
		action_pressed(action, e is InputEventWithModifiers and e.shift_pressed)


func _zoom(closer: bool, steps := 1.0, px := Vector2.INF) -> void:
	if hud.chart.full:
		return
	var motion := clampf(steps,0,5) * (1.0 if closer else -1.0)
	if watching:
		distance = clampf(distance*pow(.87,motion),.36,2.4)
	elif lens == Lens.HELM:
		distance *= pow(0.87,motion)
		if distance < 0.68:
			distance = 0.72
			lens = Lens.SIGHT
			magnification = 1.0
			pan_goal = Vector2.ZERO
		distance = minf(1.95,distance)
	elif lens == Lens.SIGHT:
		var old := magnification
		magnification = minf(5.0,old*pow(1.24,motion))
		if magnification < 0.78:
			magnification = 1.0
			lens = Lens.HELM
			pan_goal = Vector2.ZERO
		elif current().target>=0 and not current().free_aim:
			var enemy := models[current().target].ship.spec
			if not px.is_finite() or optical<.99:
				px = camera.unproject_position(impact_point()) if optical>=.99 else hud.size*.5
			var delta := (px-hud.size*.5)*Vector2(1,-1)/hud.size.y
			pan_goal += delta*enemy.length*.89*(1.0/old-1.0/magnification)
			_limit_pan(enemy,1.0 if closer else clampf(2.0*(magnification-1.0),0.0,1.0))
	elif lens == Lens.SALVO:
		chase_goal = clampf(chase_goal*pow(.84,motion),.38,2.15)


func _limit_pan(enemy: SeaSpec, limit: float) -> void:
	var tilt := enemy.length*.68*absf(camera.basis.z.y)
	pan_goal = pan_goal.clamp(Vector2(-.52*enemy.length,-enemy.freeboard*1.5-tilt)*limit,
		Vector2(.52*enemy.length,enemy.hull().bridge_height+8+tilt)*limit)


## Bring the solution back into frame without sending any battle order.
func frame_aim() -> void:
	var s := current()
	if lens!=Lens.SIGHT or s.target<0 or s.free_aim or optical<.995 or sweep<.99:
		return
	var px := camera.unproject_position(impact_point())-hud.size*.5
	pan_goal = pan+px*Vector2(1,-1)*(.89*models[s.target].ship.spec.length/(hud.size.y*framing.w))


## At the helm a tap picks a contact or lays the guns on water.
## A drag only orbits. Don't change the aim on a click in the sky.
func _helm_pick(px: Vector2) -> void:
	var chosen := -1
	var closest := INF
	for rival: SeaModel in models:
		if not rival.visible or rival.ship.team==current().team or rival.ship.hp<=0 or camera.is_position_behind(rival.position):
			continue
		var center := rival.position+Vector3.UP*rival.ship.spec.freeboard
		var half := rival.basis.z*rival.ship.spec.length*.5
		var near_px := Geometry2D.get_closest_point_to_segment(px,camera.unproject_position(center-half),camera.unproject_position(center+half))
		var gap := px.distance_to(near_px)
		if gap<13 and gap<closest:
			closest = gap
			chosen = rival.ship.index
	if chosen>=0:
		target(chosen)
	elif _pointer_ray(px).y<0:
		_aim_at(px)


func _aim_at(point: Vector2) -> void:
	var s := current()
	var dir := _pointer_ray(point)
	var eye := camera.project_ray_origin(point)
	var range_m := clampf(-eye.y / minf(-0.0005,dir.y), 0, s.range_m()+2.0*s.spec.length)
	var aim := eye + dir*range_m
	aim.y = 0.0
	aim = s.pos+(aim-s.pos).limit_length(s.range_m()-s.spec.length*.5)
	if aim.distance_to(s.pos)<maxf(50.0,.54*s.spec.length):
		return
	aim.y = 1.5
	if order(SeaBattle.Cmd.AIM,aim):
		drift = 0.0
		note("Fixed aim   ·   %s tracks a ship" % Keys.label("pilot_mark"))


func action_pressed(id: String, shift := false) -> void:
	var s := current()
	if id not in ["drive_fwd","drive_back","drive_brake","cam_zoom_in","cam_zoom_out","pilot_fire","sea_fire"]:
		_release()
	match id:
		"tactical": hud.chart.expand(not hud.chart.full)
		"hide_hud": hud.visible = not hud.visible
		"help": hud.help()
		"log": hud.logbook()
		"pilot_view": _salvo_view()
		"pilot_zoom":
			lens = Lens.HELM if lens == Lens.SIGHT else Lens.SIGHT
		"cam_zoom_in","cam_zoom_out": _zoom(id == "cam_zoom_in")
		"sea_cycle": next_ship()
		"sea_center":
			if shift and lens==Lens.SIGHT and not s.free_aim:
				frame_aim()
				return
			pan_goal = Vector2.ZERO
			magnification = 1.0
			drift = 0.0
			if s.target>=0:
				target(s.target)
			elif s.free_aim:
				order(SeaBattle.Cmd.CORRECT)
		"pilot_mark": next_target()
		"pilot_exit":
			if order(SeaBattle.Cmd.CREW if driving() else SeaBattle.Cmd.TAKE):
				helm = 0
			else:
				note("Select an available friendly ship")
		"drive_fwd","drive_back","drive_brake":
			var step := s.throttle + (1 if id == "drive_fwd" else -1)
			order(SeaBattle.Cmd.THROTTLE, Vector3(0 if id == "drive_brake" else step,0,0))
		"sea_first","sea_second": order(SeaBattle.Cmd.AMMO,Vector3(int(id == "sea_second"),0,0))
		"sea_tubes": order(SeaBattle.Cmd.TUBES)
		"sea_spread": order(SeaBattle.Cmd.SPREAD)
		"sea_auto": order(SeaBattle.Cmd.AUTO)
		"pilot_missile":
			if order(SeaBattle.Cmd.CONTROL):
				note("Damage control active")
		"sea_repair":
			if not order(SeaBattle.Cmd.REPAIR):
				note("Repair party unavailable")
		"pilot_smoke":
			if order(SeaBattle.Cmd.SMOKE):
				note("Smoke screen deployed")
		"pilot_fire","sea_fire": fire(shift)
