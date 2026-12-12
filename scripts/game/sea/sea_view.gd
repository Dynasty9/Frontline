class_name SeaView
extends Node3D
## Presentation only. Helm, chart and sight send the same orders to the
## host, so changing the view never moves a ship or changes a replay.

const ACTIONS := ["drive_fwd","drive_back","drive_brake","pilot_fire","pilot_mark","pilot_exit","pilot_zoom",
	"pilot_view","pilot_smoke","pilot_missile","sea_first","sea_second","sea_tubes","sea_repair","sea_auto",
	"sea_cycle","tactical","log","help","hide_hud","cam_zoom_in","cam_zoom_out"]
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
var trace := -1
var last_tick := -1
var linger := 0.0
var message := ""
var timer := 0.0
var ending := 0.0
var helm := 0
var correcting := false
var nudge := Vector3.ZERO
var applied := Vector3.ZERO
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


func _reset(m: SeaMode) -> void:
	mode = m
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
		var model := SeaModel.new(ship)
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
	correcting = false
	trace = -1
	nudge = current().correction
	applied = nudge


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
	if e[0] == SeaBattle.Fx.SINK:
		note(models[n].ship.spec.title + " sunk",4.0)
		if n == focus:
			lens = Lens.HELM


func finish() -> void:
	ending = 0.01
	hud.chart.expand(false)
	Sfx.ui("objective_done" if mode.side == mode.battle.winner else "objective_failed")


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
		nudge = Vector3.ZERO
		applied = nudge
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
	if ending > 0:
		if ending < 3.0 and ending + dt >= 3.0:
			hud.result()
		ending += dt
	if driving() and not hud.modal:
		var rudder := int(Keys.held("drive_left")) - int(Keys.held("drive_right"))
		if rudder != helm:
			order(SeaBattle.Cmd.RUDDER,Vector3(rudder,0,0))
			helm = rudder
		if nudge != applied:
			order(SeaBattle.Cmd.CORRECT,nudge)
			applied = nudge
	var time := b.time + ending
	for model: SeaModel in models:
		var vessel := model.ship
		model.visible = b.visible_to(vessel,mode.side) and (vessel.sunk_at < 0 or time < vessel.sunk_at + 44)
		if not model.visible:
			continue
		var pose := vessel.pose
		if vessel.hp > 0 and ending == 0:
			pose.origin += vessel.velocity * mode.acc
		var span := pose.origin.distance_to(camera.position) * minf(1.0,camera.fov / 45.0)
		model.animate(dt,pose,time,span)
	var eye := models[focus].position
	eye.y = 0.0
	if lens == Lens.SALVO and not _follow_round(dt):
		lens = Lens.HELM
	var wanted := Vector4(drift,angle,distance,magnification)
	if lens != previous_lens or UiMotion.reduced():
		framing = wanted
	else:
		framing.x = drift + angle_difference(drift,framing.x)
		framing = framing.lerp(wanted,1.0-exp(-31.0*dt))
	previous_lens = lens
	if lens == Lens.HELM:
		_orbit(s,eye)
	elif lens == Lens.SIGHT:
		eye = _sight(s,eye)
	elif lens == Lens.SALVO:
		eye = camera.position
	scene.env.fog_density = 0.000006 if lens == Lens.SIGHT else 0.000041
	fx.animate(mode,models,s,dt)
	scene.animate(eye,models,time + mode.acc,fx)
	if fx.violent > 0.00006 and not UiMotion.reduced():
		camera.rotate_object_local(Vector3.RIGHT,cos(time*47.0) * fx.violent * camera.fov/45.0)
	hud.update()


func _bearing(s: SeaShip, eye: Vector3) -> float:
	if s.free_aim:
		return SeaShip.yaw_to(s.aim - eye)
	if s.target >= 0:
		return SeaShip.yaw_to(models[s.target].position - eye)
	return s.yaw


func _orbit(s: SeaShip, eye: Vector3) -> void:
	var yaw := _bearing(s,eye) + framing.x
	var back := Vector3.BACK.rotated(Vector3.UP,yaw)
	var span := s.spec.length * framing.z * 1.055
	var pos := eye + back * cos(framing.y) * span + Vector3.UP * (s.spec.freeboard*1.9 + sin(framing.y)*span)
	var at := eye + Vector3.UP * (s.spec.freeboard * 1.85 + span * 0.075)
	# Prevent the chase camera from disappearing into a headland.
	for land: SeaChart.Island in mode.battle.chart.islands:
		if land.center.distance_squared_to(pos) < land.radius * land.radius:
			pos.y = maxf(pos.y,land.elevation(pos) + 16.0)
	camera.set_perspective(46.0, 2.0, camera.far)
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
	var pos := eye + Vector3.UP * (s.spec.freeboard + s.spec.hull().bridge_height + 16.0)
	var dist := pos.distance_to(at)
	# An elevated gunnery director keeps the fall of shot readable.
	pos.y = maxf(pos.y,dist * 0.0056)
	# Camera3D's perspective FOV stops at 1°. A narrow frustum
	# magnifies distant destroyers without moving the eye through islands.
	var plane := clampf(dist * 0.05, 5.0, 200.0)
	var ratio := minf(0.81, length_m * 0.89 / (maxf(80,dist) * framing.w))
	camera.fov = maxf(1.0,rad_to_deg(ratio))
	camera.set_frustum(ratio * plane,Vector2.ZERO,plane,camera.far)
	camera.look_at_from_position(pos,at if dist > 1 else pos + Vector3.FORWARD)
	return at


func _follow_round(dt: float) -> bool:
	for r: SeaGuns.Round in mode.battle.guns.rounds:
		if r.number != trace:
			continue
		var dir := r.velocity.normalized()
		var here := r.pos + r.velocity * mode.acc
		var pos := here - dir * 82.0 + Vector3.UP * 19.0
		pos.y = maxf(5.0,pos.y)
		camera.set_perspective(43.0, 2.0, camera.far)
		camera.look_at_from_position(pos,here + dir * 64.0)
		linger = 1.45
		return true
	linger -= dt
	return linger > 0.0


func _salvo_view() -> void:
	if lens == Lens.SALVO:
		lens = Lens.HELM
		return
	for i: int in range(mode.battle.guns.rounds.size()-1,-1,-1):
		var r := mode.battle.guns.rounds[i]
		if r.shooter == focus and not r.secondary:
			lens = Lens.SALVO
			trace = r.number
			return
	note("Fire a salvo or launch torpedoes first")


func _unhandled_input(e: InputEvent) -> void:
	if hud == null:
		return
	if e.is_action_pressed("ui_cancel"):
		if hud.modal:
			hud.dismiss()
		elif hud.chart.full:
			hud.chart.expand(false)
		else:
			hud.pause()
		get_viewport().set_input_as_handled()
		return
	if hud.modal:
		return
	if e is InputEventMouseMotion and e.button_mask & MOUSE_BUTTON_MASK_RIGHT and not hud.chart.full:
		if lens == Lens.SIGHT and driving() and current().target >= 0:
			if not correcting:
				nudge = current().correction
			correcting = true
			var span := models[focus].position.distance_to(models[current().target].position)
			var scale_m := camera.size / camera.near * span / hud.size.y
			nudge = (nudge + Vector3(e.relative.x,-e.relative.y,0)*scale_m).clamp(Vector3(-300,-15,0),Vector3(300,32,0))
		else:
			drift -= e.relative.x * 0.005
			angle = clampf(angle + e.relative.y * 0.004,0.06,1.3)
		return
	if e is InputEventMouseButton and not e.pressed:
		correcting = false
	if e is InputEventMagnifyGesture and e.factor > 0:
		_zoom(e.factor > 1,absf(log(e.factor))/0.14)
		return
	if e is InputEventPanGesture:
		_zoom(e.delta.y < 0,absf(e.delta.y)*0.5)
		return
	if not e.is_pressed() or e.is_echo():
		return
	if e is InputEventMouseButton and e.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]:
		_zoom(e.button_index == MOUSE_BUTTON_WHEEL_UP,e.factor)
		return
	var action := Keys.action_for(e,ACTIONS)
	if action == "pilot_fire" and e is InputEventMouseButton and e.alt_pressed:
		_aim_at(e.position)
	elif action != "":
		action_pressed(action, e is InputEventWithModifiers and e.shift_pressed)


func _zoom(closer: bool, steps := 1.0) -> void:
	if hud.chart.full:
		return
	var motion := clampf(steps,0,5) * (1.0 if closer else -1.0)
	if lens == Lens.HELM:
		distance *= pow(0.87,motion)
		if distance < 0.68:
			distance = 0.72
			lens = Lens.SIGHT
			magnification = 1.0
		distance = minf(1.95,distance)
	elif lens == Lens.SIGHT:
		magnification *= pow(1.29,motion)
		if magnification < 0.75:
			magnification = 1.0
			lens = Lens.HELM
		magnification = minf(3.6,magnification)


func _aim_at(point: Vector2) -> void:
	var dir := camera.project_ray_normal(point)
	var eye := camera.project_ray_origin(point)
	var range_m := clampf(-eye.y / minf(-0.0005,dir.y), 100, current().range_m())
	var aim := eye + dir * range_m
	aim.y = 1.5
	if order(SeaBattle.Cmd.AIM,aim):
		drift = 0.0
		note("Fixed aim   ·   %s tracks a ship" % Keys.label("pilot_mark"))


func action_pressed(id: String, shift := false) -> void:
	var s := current()
	match id:
		"tactical": hud.chart.expand(not hud.chart.full)
		"hide_hud": hud.visible = not hud.visible
		"help": hud.help()
		"log": hud.logbook()
		"pilot_view": _salvo_view()
		"pilot_zoom":
			lens = Lens.HELM if lens == Lens.SIGHT else Lens.SIGHT
			magnification = 1.0
		"cam_zoom_in","cam_zoom_out": _zoom(id == "cam_zoom_in")
		"sea_cycle": next_ship()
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
		"pilot_fire":
			if not hud.chart.full and driving():
				if not order(SeaBattle.Cmd.ONE if shift else SeaBattle.Cmd.FIRE):
					note(hud.readiness(),1.3)
