extends UnitTest


func test_roster_has_real_tiers_and_three_wartime_roles_per_fleet() -> void:
	var roles := {}
	for id: String in SeaRegister.SHIPS:
		var spec := SeaSpec.of(id)
		check(spec.year == 1915 if id == SeaRegister.HERITAGE else spec.year >= 1939 and spec.year <= 1945, id)
		check(spec.hp > 0 and spec.radius > spec.length and spec.traverse > 0.0, id)
		check(spec.main_count >= 2 and spec.shells.size() >= 1, id)
		eq(spec.mounts.size() == spec.torpedo_start, spec.torpedo.is_empty(), id)
		var shape := spec.hull()
		for plate: SeaArmor.Plate in shape.fixed:
			check(plate.normal.length() > 0.99, id + " / " + plate.title)
		for shell: SeaSpec.Shell in spec.shells:
			check(shell.damage > 0 and shell.velocity > 0 and shell.penetration(8000) > 0, id + " / " + shell.kind)
		if not SeaRegister.SPECIAL.has(id):
			roles[spec.navy + spec.category()] = true
	for navy: String in ["DE", "UK", "US", "JP", "FR", "IT", "SU"]:
		for role: String in ["BB", "CA", "DD"]:
			check(roles.has(navy + role), navy + role)
	eq(SeaSpec.of("yamato").tier, 10)
	eq(SeaSpec.of("bismarck").tier, 8)
	eq(SeaSpec.of("missouri").tier, 9)
	eq(SeaSpec.of("wisconsin").family, SeaSpec.of("missouri").family)
	eq(SeaSpec.of("zara").torpedo.size(), 0)
	eq(SeaSpec.of("mutsu").torpedo.size(), 0)
	eq(SeaSpec.of("gneisenau").barrel_count(), 9)
	eq(SeaSpec.of("aviere").barrel_count(), 4)
	eq(SeaSpec.of("oktyabrskaya_revolutsiya").secondary_count, 10)
	eq(SeaSpec.of("shimakaze").torpedo[0], 5)


func _guns(id: String, angle: float) -> int:
	var spec := SeaSpec.of(id)
	var count := 0
	for i: int in spec.main_count:
		if spec.mounts[i].covers(deg_to_rad(angle)):
			count += spec.mounts[i].barrels
	return count


func test_sister_ships_share_a_class_without_losing_their_wartime_refits() -> void:
	for id: String in ["kongo","haruna","hiei","kirishima"]:
		var s := SeaSpec.of(id)
		check(s.matches_name("KONGO") and s.matches_name("kongō"), id)
		eq(s.tier, 5)
		eq(_guns(id, 29), 4)
		eq(_guns(id, 30), 8)
		eq(_guns(id, 147), 8)
		eq(_guns(id, 148), 4)
		eq(s.secondary_count, {"kongo":14, "haruna":16}.get(id,18))
	eq(SeaSpec.of("atago").barrel_count(), 10)
	eq(SeaSpec.of("maya").barrel_count(), 8)
	eq(SeaSpec.of("maya").secondary_count, 6)
	eq(SeaSpec.of("maya").hull().magazines.size(), 4)
	for id: String in ["ashigara","haguro","nachi","myoko"]:
		var s := SeaSpec.of(id)
		check(s.matches_name("Myoko"), id)
		eq(s.mounts.size() - s.torpedo_start, 2 if id in ["ashigara","haguro"] else 4)
	eq(SeaSpec.of("yukikaze").torpedo[2], 76)
	eq(SeaSpec.of("littorio").family, SeaSpec.of("roma").family)


func test_denmark_strait_mounts_ranges_and_shells() -> void:
	var b := SeaSpec.of("bismarck")
	var w := SeaSpec.of("prince_of_wales")
	for side: int in [-1, 1]:
		for row: Array in [[34,4,6], [35,8,6], [36,8,6], [40,8,6], [41,8,6], [42,8,10], [43,8,10],
				[137,8,10], [138,8,10], [139,6,10], [140,6,10], [142,6,10], [143,6,4], [146,4,4]]:
			eq(_guns(b.id, side * row[0]), row[1])
			eq(_guns(w.id, side * row[0]), row[2])
	eq(b.layout.aa.size(),22)
	eq(b.secondary_count, 14)
	eq(w.secondary_count, 8)
	eq(SeaSpec.of("tirpitz").mounts.size(), b.mounts.size() + 2)
	eq(_guns("richelieu", 0), 8)
	for i: int in 4:
		var pos := Vector3(0, [6.1695,9.39,9.513,6.2085][i], [-71.0385,-53.298,56.388,74.6325][i])
		check(b.mounts[i].pos.distance_to(pos) < 0.0001, "Measured main turret")
		eq(b.mounts[i].number,i+1)
	check(is_equal_approx(b.shells[0].flight(12000), 6.2) and is_equal_approx(w.shells[0].flight(12000), 6.8), "Flight")
	check(is_equal_approx(b.shells[0].fuse, 0.033) and is_equal_approx(w.shells[0].fuse, 0.015), "Fuse")
	eq(b.dispersion(12000).x, 180.0)
	eq(w.dispersion(12000).x, 149.0)
	check(b.shells[0].overmatches(25) and not w.shells[0].overmatches(32), "Bow plating")
	check(SeaSpec.of("yamato").shells[0].overmatches(32) and not SeaSpec.of("missouri").shells[0].overmatches(32), "32 mm plating")


func test_sight_uses_the_same_outer_plate_checks_as_the_hit() -> void:
	var s := SeaSpec.of("bismarck")
	var ap := s.shells[0]
	var he := s.shells[1]
	var face := SeaArmor.Plate.new(SeaArmor.HULL,"Belt",320,[Vector3.ZERO,Vector3.UP,Vector3.BACK],-1)
	var ray := Vector3.LEFT.rotated(Vector3.UP,deg_to_rad(ap.bounce+5))
	var strike := SeaArmor.Strike.new(face,1,ray)
	eq(strike.deflection(ap),1.0)
	eq(strike.deflection(he),0.0)
	check(strike.resistance(ap)>320 and strike.resistance(he)==320,"AP obliquity")
	var rng := RandomNumberGenerator.new()
	var state := rng.state
	eq(s.hull().resolve(s,ap,-ray,ray,[strike],12000,rng).result,SeaArmor.BOUNCE)
	eq(s.hull().resolve(s,he,-ray,ray,[strike],12000,rng).result,SeaArmor.STOP)
	eq(rng.state,state,"Deterministic impacts leave replay randomness alone")
	strike.angle = (ap.glance+ap.bounce)*.5
	eq(strike.deflection(ap),.5)
	face.mm = 25
	eq(strike.deflection(ap),0.0,"Overmatch")
	eq(strike.resistance(ap),25.0)


func test_port_tabs_keep_their_size_when_hovered_or_selected() -> void:
	var row := HBoxContainer.new()
	for title: String in SeaPort.TITLES:
		var button := SeaPort.tab(row,title,row.hide,76)
		var rest := button.get_theme_stylebox("normal").get_minimum_size()
		for state: String in ["hover","pressed","hover_pressed","disabled"]:
			eq(button.get_theme_stylebox(state).get_minimum_size(),rest,title + " / " + state)
	row.free()


func test_orbit_zooms_about_the_pointer_and_takes_the_short_turn() -> void:
	var orbit := SeaOrbit.new()
	var bow := Vector3(1,4,-70)
	orbit.dolly(0.4,bow)
	check(orbit.step(1.0/60,false),"Camera in motion")
	check(orbit.zoom > 0.4 and orbit.zoom < 1.0,"Smooth zoom")
	check(orbit.pan.is_equal_approx(bow*(1.0-orbit.zoom)),"Anchor held during dolly")
	orbit.step(0.0,true)
	eq(orbit.zoom,0.4)
	check(not orbit.moving(),"Reduced motion snaps")
	orbit.preset(Vector2(PI-0.02,0.3),true)
	orbit.preset(Vector2(-PI+0.02,0.4))
	orbit.step(1.0/60,false)
	check(orbit.angles.x > PI-0.02,"Cross north without spinning around")
	orbit.dolly(0.001,bow)
	eq(orbit.scale_to,0.065)
	orbit.dolly(100.0,bow)
	eq(orbit.pivot,Vector3.ZERO,"Zooming out recovers the full ship")
	orbit.fit_length(270)
	orbit.dolly(0.0001,bow)
	orbit.step(0.0,true)
	var span := orbit.zoom * 270
	orbit.fit_length(112)
	check(is_equal_approx(orbit.zoom*112,span) and span<4.0,"A fitting keeps its size on a shorter hull")
	eq(orbit.scale_to,orbit.zoom,"Switching hulls leaves no stale zoom target")


func test_sight_keeps_a_close_bow_under_the_mouse_and_fires_the_locked_point() -> void:
	var area := SubViewport.new()
	area.size = Vector2i(1440,810)
	area.own_world_3d = true
	add_child(area)
	var mode := SeaMode.new()
	area.add_child(mode)
	mode.battle = SeaBattle.new("gearing","bismarck",false,7)
	check(mode.command(0,SeaBattle.Cmd.TAKE),"Take helm")
	check(mode.command(0,SeaBattle.Cmd.TARGET,Vector3.RIGHT),"Select rival")
	var view := SeaView.new()
	mode.add_child(view)
	view.engage(mode)
	var s := view.current()
	var rival := view.models[1]
	rival.position = s.pos+315*Vector3.FORWARD
	rival.rotation = Vector3.UP*2.84
	var bow := Vector3(-2,3,-98)
	var world := rival.transform*bow
	view.lens = SeaView.Lens.SIGHT
	view._frame(s,s.pos,1.0)
	var px := view.camera.unproject_position(world)
	for i: int in 8:
		view._zoom(true,1,px)
		view._frame(s,s.pos,.045)
		check(px.distance_to(view.camera.unproject_position(world))<.2,"Stationary zoom anchor")
	check(view._pointer_ray(px).angle_to(world-view.camera.position)<.0001,"Picking accounts for lens shift")
	check(mode.command(0,SeaBattle.Cmd.POINT,bow),"Lock")
	view.frame_aim()
	view._frame(s,s.pos,.5)
	rival.rotate_y(.74)
	view._frame(s,s.pos,.02)
	check(view.camera.unproject_position(view.impact_point()).distance_to(view.hud.size*.5)<.2,"Track through the turn")
	rival.rotation = Vector3.UP*-PI*.5
	view._frame(s,s.pos,.5)
	var belt := rival.transform*Vector3(0,1.7,-4)
	view.hover = view.pick_armor(view.camera.unproject_position(belt))
	var cursor := view.mark
	view._read_lock()
	check(view.hover and view.on_aim and view.hover!=view.on_aim,"Read both outer plates")
	check(view.aimed_mark.distance_to(cursor)>50,"Separate contacts for each angle")
	eq(view.mark,cursor)
	mode.battle.guns.lay(mode.battle,s,true)
	view.action_pressed("sea_fire",true)
	eq(s.aim,bow)
	eq(s.shots,2)
	area.free()


func test_armor_window_tracks_the_sample_in_both_port_views() -> void:
	var area := SubViewport.new()
	area.size = Vector2i(1440,810)
	area.own_world_3d = true
	add_child(area)
	var mode := SeaMode.new()
	area.add_child(mode)
	mode.args = {"ship":"bismarck","inspect":"1"}
	var view := SeaView.new()
	mode.add_child(view)
	view.port(mode)
	var dock := view.stage.get_child(0) as SeaPort
	dock.orbit.preset(Vector2(-PI*0.5,0.0),true)
	dock._process(1)
	dock.mouse = view.camera.unproject_position(Vector3(-16,1.2,-60))
	dock._hover()
	var steel := dock.model.steel
	eq(steel.get_shader_parameter("rating"),Vector2(SeaArmor.HULL,320))
	eq(steel.get_shader_parameter("probe"),dock.probe)
	eq(dock.display.shapes.get_child(-1).material_override,steel,"Overlay shares the isolated material")
	dock._isolate(true)
	dock.mouse = Vector2.INF
	dock._hover()
	eq(steel.get_shader_parameter("rating"),-Vector2.ONE,"Clear the window when the pointer leaves")
	dock._isolate(false)
	check(dock.display.dirty,"Refresh even if the camera stayed still")
	area.free()


func test_hovering_another_warship_does_not_install_its_armor() -> void:
	var s := SeaSpec.of("fletcher")
	var previous := s.armor
	s.armor = null
	var preview := SeaExterior.Preview.new(s)
	preview.join()
	while not preview.advance(true,false):
		pass
	check(preview.armor != null and preview.art.parts.has("@hull"),"Preload hull and fittings")
	check(s.armor == null,"Moving through the roster need not keep every armor mesh")
	check(preview.advance(true) and s.armor == preview.armor,"Equip only on selection")
	s.armor = previous


func test_weapon_inspector_reuses_the_fit_and_filters_pinned_weapons() -> void:
	var model := SeaModel.new(SeaPort.docked("gneisenau"))
	add_child(model)
	model.animate(0.0,Transform3D.IDENTITY,0.0,0.0)
	var mask := SeaInspection.new(model)
	add_child(mask)
	var main := model.ship.spec.mounts[0]
	eq(main.barrels,3,"Wartime fit")
	eq(mask.parts.size(),model.ship.spec.mounts.size()+model.aa.size())
	eq(mask.parts[main].get_child(0).mesh,model.mount_nodes[0].get_child(0).mesh)
	model.ship.train[0] = PI*.5
	model.ship.raise_gun[0] = .187
	model.animate(0.0,Transform3D.IDENTITY,0.0,0.0)
	mask.train()
	check(mask.parts[main].transform.is_equal_approx(model.mount_nodes[0].transform),"Outline follows traverse")
	check(mask.parts[main].get_child(1).transform.is_equal_approx(model.barrels[0].transform),"Outline follows elevation")
	var card := SeaMountCard.new()
	add_child(card)
	card.use(mask)
	eq(card.gun.get_child(0).mesh,mask.parts[main].get_child(0).mesh)
	card._pin()
	check(mask.pinned and mask.selected == main,"Pin the current weapon")
	mask.filter(SeaSpec.Battery.AA)
	check(not mask.pinned and mask.selected == null,"Discard pins outside the filter")
	card.use(mask)
	card._cycle(1)
	check(mask.pinned and mask.selected.type == SeaSpec.Battery.AA,"Cycle only visible mounts")
	card.free()
	model.inspect(SeaArmor.EXTERIOR,false)
	mask.fit(model)
	check(mask.parts.is_empty() and not mask.pinned,"No stale weapon selection on armor")
	eq(mask.shapes.get_child(-1).mesh,model.cutaway.get_child(-1).mesh,"One plate mesh for isolate and overlay")
	mask.free()
	model.free()


func test_port_closeups_follow_the_selected_fit() -> void:
	eq(SeaOrbit.center(SeaSpec.of("bismarck"),"bridge"),Vector3(0,20,-20))
	for id: String in SeaRegister.SHIPS:
		var spec := SeaSpec.of(id)
		for site: String in SeaOrbit.CLOSEUPS:
			var at := SeaOrbit.center(spec,site)
			check(at.y > 0 and absf(at.z) < spec.length*0.5,id+" "+site)
	var dd := SeaModel.new(SeaPort.docked("gearing"),true)
	var stowed := SeaOrbit.landmarks(dd)
	check(stowed.has("tube1") and stowed.has("tube2"),"Inspect either bank")
	dd.ship.train[dd.ship.spec.torpedo_start] = -PI*.5
	dd.animate(0,Transform3D.IDENTITY,0,0)
	var beam: Array = SeaOrbit.landmarks(dd).tube1
	check(beam[2].x>0 and beam[2].y<stowed.tube1[2].y,"Show the muzzles from outboard")
	dd.free()


func test_port_can_see_stowed_launchers_below_boat_decks() -> void:
	for id: String in ["attilio_regolo","belfast","perth","kirov"]:
		var model := SeaModel.new(SeaPort.docked(id),true)
		var s := model.ship.spec
		var sights := SeaOrbit.landmarks(model)
		var orbit := SeaOrbit.new()
		for i: int in range(s.torpedo_start,s.mounts.size()):
			var mark: Array = sights["tube%d" % (i-s.torpedo_start+1)]
			orbit.preset(mark[2],true)
			var eye: Vector3 = mark[1]+orbit.direction()*mark[3]*s.length*1.3
			for key: String in ["@tops","@equipment","@fittings"]:
				var decks := model.art.parts[key].generate_triangle_mesh()
				check(decks.intersect_segment(eye,mark[1]).is_empty(),id+" stowed bank hidden by "+key)
		model.free()


func test_recessed_tubes_open_only_the_fitted_ports() -> void:
	for id: String in ["atago","takao","myoko","nachi","ashigara","haguro","maya"]:
		var model := SeaModel.new(SeaPort.docked(id),true)
		var hull := model.art.parts["@hull"].generate_triangle_mesh()
		var s := model.ship.spec
		var views := SeaOrbit.landmarks(model)
		for i: int in range(s.torpedo_start,s.mounts.size()):
			var m := s.mounts[i]
			var beam := -signf(m.pos.x)*PI*.5
			var yaw := m.train(m.rest,beam,TAU)
			for j: int in m.barrels:
				var from := m.pos+m.fire[j].rotated(Vector3.UP,yaw)
				var outside := from+Vector3.FORWARD.rotated(Vector3.UP,yaw)*12
				check(hull.intersect_segment(from,outside).is_empty(),id+" open tube port")
			var eye: Vector2 = views["tube%d" % (i-s.torpedo_start+1)][2]
			check(eye.x*m.pos.x>0 and eye.y<.09,id+" Inspect from outside the opening")
		if id in ["ashigara","haguro"]:
			check(not hull.intersect_segment(Vector3(6,5.4,32),Vector3(12,5.4,32)).is_empty(),id+" Closed after bay")
		model.free()


func test_fire_control_follows_the_battery_and_aircraft_keep_their_paint() -> void:
	var model := SeaModel.new(SeaPort.docked("bismarck"),true)
	add_child(model)
	var views := SeaOrbit.landmarks(model)
	check(views.has("Foretop") and views.has("Forward") and views.has("Aft") and views.has("scout1"),"Bismarck landmarks")
	eq(model.directors.size(),3)
	model.ship.train[0] = 1.91
	model.ship.train[3] = -1.12
	model.animate(0,Transform3D.IDENTITY,0,25)
	var scout: MeshInstance3D
	for part: Node in model.detailed.get_children():
		if part is MeshInstance3D and part.mesh == model.art.parts["@scouts"]:
			scout = part
	var coat := scout.material_override
	for paint: String in ["service","standard"]:
		model.repaint(paint)
		eq(scout.material_override,coat,"Scouts keep their own markings")
		for station: MeshInstance3D in model.directors:
			check(Mats.base_of(station.material_override)==model.material,"The hood wears the ship's paint")
			check(station.basis.is_equal_approx(model.mount_nodes[model.directors[station]].basis),"Follow the fore or aft battery")
	model.free()


func test_search_antennas_scan_at_sea_and_wing_directors_follow_their_own_battery() -> void:
	var ship := SeaPort.docked("iowa")
	for moored: bool in [true,false]:
		var model := SeaModel.new(ship,moored)
		eq(model.directors.size(),6)
		eq(model.radars.size(),3)
		var wings := 0
		for director: MeshInstance3D in model.directors:
			if absf(director.position.x)<1.0:
				continue
			wings += 1
			var mount := ship.spec.mounts[model.directors[director]]
			eq(mount.mm,127)
			check(mount.pos.x*director.position.x>0.0,"Train with the same side")
		eq(wings,2)
		var array := model.radars.keys()[0] as MeshInstance3D
		model.animate(0,Transform3D.IDENTITY,0,25)
		var start := array.basis
		model.animate(0,Transform3D.IDENTITY,3,25)
		eq(array.basis.is_equal_approx(start),moored)
		model.repaint("service")
		model.repaint(SeaPaint.STANDARD)
		model.animate(0,Transform3D.IDENTITY,15,25)
		check(array.basis.is_equal_approx(start),"Return to the same bearing after a full turn")
		model.free()


func test_project_7_refits_keep_the_fixed_warning_aerial_with_the_mast() -> void:
	var early := SeaModel.new(SeaPort.docked("gnevny"))
	check(early.radars.is_empty(),"1941 fit")
	early.free()
	var later := SeaModel.new(SeaPort.docked("gremyashchy"))
	eq(later.radars.size(),1)
	var aerial: MeshInstance3D = later.radars.keys()[0]
	var start := aerial.basis
	later.ship.train[0] = PI*.48
	later.animate(0,Transform3D.IDENTITY,8,25)
	check(aerial.basis.is_equal_approx(start),"Type 286M turns with the hull")
	var sight: MeshInstance3D = later.directors.keys()[0]
	check(is_equal_approx(sight.rotation.y,later.ship.train[0]),"The separate command post follows the guns")
	later.free()


func test_rodneys_walrus_travels_with_the_third_turret() -> void:
	var ship := SeaPort.docked("rodney")
	var port := SeaModel.new(ship,true)
	var plane := port.art.parts["@roof2/@scouts"]
	var turret := port.mount_nodes[2]
	var point: Vector3 = SeaOrbit.landmarks(port)["scout1"][1]
	var mount := turret.transform.affine_inverse()*point
	ship.train[2] = PI*.5
	port.animate(0,Transform3D.IDENTITY,0,24)
	var turned: Vector3 = SeaOrbit.landmarks(port)["scout1"][1]
	check(turned.distance_to(point)>1.0 and turned.is_equal_approx(turret.transform*mount),"Track the aircraft")
	var battle := SeaModel.new(ship)
	for model: SeaModel in [port,battle]:
		var parked := false
		for part: MeshInstance3D in model.mount_nodes[2].get_children():
			if part.mesh==plane:
				parked = true
		eq(parked,model==port,"Clear the turret roof before firing")
		model.free()


func test_action_stations_clear_the_catapult_but_keep_the_folded_reserve() -> void:
	var port := SeaModel.new(SeaPort.docked("roma"),true,"service")
	var battle := SeaModel.new(SeaPort.docked("roma"),false,"service")
	eq(port.art,battle.art,"Use the same hull and paint")
	var launch := port.art.parts["@scouts"]
	var reserve := port.art.parts["@scouts/parked"]
	for view: SeaModel in [port,battle]:
		var shown := []
		for fitting: Node in view.detailed.get_children():
			if fitting is MeshInstance3D:
				shown.append(fitting.mesh)
		check(shown.has(reserve),"Reserve stays on the trolley")
		eq(shown.has(launch),view==port,"Clear the firing lane in battle")
	port.free()
	battle.free()


func test_mounts_keep_individual_armor_and_pitch_limits() -> void:
	var s := SeaSpec.of("richelieu")
	eq(s.mounts[0].model, s.mounts[1].model)
	for i: int in 2:
		var aft := 0
		for p: SeaArmor.Plate in s.hull().turrets[i]:
			if p.tag == "TurretAft" and p.code >> 16 == 1:
				aft = p.mm
		eq(aft, 270 if i == 0 else 260)
	var bow := SeaSpec.of("wisconsin").mounts[0]
	for side: int in [-1,1]:
		near(rad_to_deg(bow.elevate(deg_to_rad(side * 135), -0.2)), -2.0, 0.001)
		near(rad_to_deg(bow.elevate(deg_to_rad(side * 145), -0.2)), 2.0, 0.001)


func test_trace_uses_rotating_plates_and_inner_layers() -> void:
	var b := SeaSpec.of("bismarck")
	var start := Vector3(50,-0.8,1)
	var hits := b.hull().trace(b, start, Vector3.LEFT, [])
	eq(hits[0].plate.mm, 320)
	eq(hits[1].plate.title, "Deck slope")
	eq(hits[1].plate.mm, 110)
	eq(hits[2].plate.tag, "Cit_Bulge")
	eq(hits[2].plate.mm, 45)
	var shot := b.hull().resolve(b, SeaSpec.of("prince_of_wales").shells[0], start, Vector3.LEFT, hits, 12000, RandomNumberGenerator.new())
	check(shot.result != SeaArmor.VITAL, "A belt penetration alone cannot penetrate the turtleback")
	start = b.mounts[0].pos + Vector3(20, 1, 0)
	eq(b.hull().trace(b, start, Vector3.LEFT, [], SeaArmor.GUNS)[0].plate.mm, 220)
	eq(b.hull().trace(b, start, Vector3.LEFT, [-PI * 0.5], SeaArmor.GUNS)[0].plate.mm, 360)


func test_strike_keeps_the_turret_contact_and_the_original_hit_report() -> void:
	var b := SeaBattle.new("hood","bismarck",false,7)
	var target := b.ships[1]
	var m := target.spec.mounts[0]
	target.train[0] = -PI*.5
	target.previous = target.pose
	var start := m.pos+Vector3(34,1,0)
	var events: Array = []
	b.effect.connect(events.append)
	var r := b.guns._round(b.ships[0],target.pose*start)
	r.shell = b.ships[0].spec.shells[0]
	check(b.guns._intersect(b,r,target.pose*(start+Vector3.LEFT*38)),"Hit the turned gun house")
	var e: Array = events[0]
	eq(e[0],SeaBattle.Fx.STRIKE)
	eq(e[3],target.logbook[0])
	eq(e[3].size(),8,"No cosmetic coordinates in the public hit report")
	eq(e[7],0)
	check(Vector3(e[5]).x>0.9,"Outward normal in the ship's frame")
	var model := SeaModel.new(target)
	model.scar(e[4],0,1.4)
	var mark := model.scars[0]
	var painted := Vector3(mark.x,mark.y,mark.z)-m.pos
	var contact := painted.rotated(Vector3.UP,target.train[0]-m.rest)+m.pos
	check(contact.distance_to(e[4])<.001,"Turret paint stays with the struck plate")
	for i: int in 23:
		model.scar(Vector3.BACK*i,-1,-.44)
	eq(model.scars.size(),16)
	eq(model.scars[-1].z,22.0)
	model.free()


func test_internal_burst_damages_only_the_matching_wreck_structure() -> void:
	var s := SeaPort.docked("hood")
	s.hp = 0
	s.sunk_at = 10
	s.velocity = Vector3.FORWARD*30
	var shape := s.spec.hull()
	var before := var_to_bytes(s.state(true))
	for side: int in [-1,1]:
		var model := SeaModel.new(s)
		model.breach = Vector3(13,0,65)*side
		model.burst = shape.boilers.get_center() if side<0 else shape.magazines[-1].get_center()
		var rupture := model.rupture()
		var age := .44*model.sink_duration
		model.animate(.1,Transform3D.IDENTITY,s.sunk_at+age,40)
		check(model.position.z<0 and model.position.y<0,"Coast forward and settle")
		check(side*model.basis.x.y<0 and side*model.basis.z.y<0,"List and trim toward the entry hole")
		if side<0:
			check(rupture in model.outlets,"Crumple a boiler uptake")
			eq(model.blown_mount,-1)
		else:
			eq(model.blown_mount,s.spec.main_count-1)
			check(model.mount_nodes[model.blown_mount].position.distance_to(rupture)>1,"Gun house off its seat")
		model.animate(.1,Transform3D.IDENTITY,s.sunk_at+model.sink_duration,40)
		for end: int in [-1,1]:
			check((model.transform*Vector3(0,s.spec.freeboard,.5*s.spec.length*end)).y<0,"Both ends submerged")
		model.free()
	eq(var_to_bytes(s.state(true)),before,"Wreck animation does not write to the fight")


func test_final_wreck_can_be_watched_or_skipped_without_changing_captain() -> void:
	var mode := SeaMode.new()
	add_child(mode)
	mode.battle = SeaBattle.new("bismarck","hood",false,8)
	var view := SeaView.new()
	mode.add_child(view)
	view.engage(mode)
	var s := view.current()
	mode.battle.ships[1].hp = 0
	mode.battle.ships[1].sunk_at = mode.battle.time
	mode.battle.winner = 0
	view.finish()
	view._process(.02)
	view.hud.result()
	check(is_inf(view.results_at),"Opening results cancels the automatic popup")
	view.watch_wreck()
	view._zoom(true,5)
	check(view.watching and not view.hud.modal and not view.hud.chart.visible,"Clear view of the loss")
	eq(view.lens,SeaView.Lens.HELM,"Zoom cannot switch a wreck into the sight")
	eq(view.fx.streaks.visible_instance_count,0,"No frozen rounds")
	view._process(view.wreck.sink_duration)
	check(not view.watching and view.hud.modal and not view.wreck.visible,"Results after the plunge")
	eq(view.current(),s,"Keep the player's hit report")
	mode.free()


func test_battle_commands_fire_from_independent_mounts() -> void:
	var b := SeaBattle.new("bismarck", "prince_of_wales", false, 7)
	var ship := b.ships[0]
	check(b.issue(41, 0, 0, SeaBattle.Cmd.TAKE), "Helm")
	check(not b.issue(41, 0, 1, SeaBattle.Cmd.TAKE), "No enemy helm")
	check(not b.issue(42, 0, 0, SeaBattle.Cmd.AMMO, Vector3.ONE), "No stolen orders")
	check(not b.issue(41, 0, 0, SeaBattle.Cmd.AIM, Vector3.INF), "Invalid sight")
	ship.disabled[0] = 19
	check(b.issue(41, 0, 0, SeaBattle.Cmd.ONE), "Fire one")
	eq(ship.shots, 2)
	check(ship.loads[1] > 0 and ship.loads[0] == 0 and ship.loads[2] == 0, "Independent turrets")
	check(ship.damage_control(), "Damage control")
	check(not ship.damage_control(), "Cooldown")
	check(b.issue(41, 0, 0, SeaBattle.Cmd.FIRE), "Broadside")
	for i: int in 300:
		b.step()
	check(b.guns.rounds.size() == 0, "Every shot landed")
	check(ship.shots >= 4 and b.ships[1].shots >= 4, "Both sides fired")
	var clone := SeaShip.new(ship.spec.id, 0, 0, Vector3.ZERO, 0)
	clone.read_state(ship.state(true), b.time)
	eq(clone.state(true), ship.state(true))
	for participant: SeaShip in b.ships:
		participant.hp = 0
	b.adjudicate()
	eq(b.winner, SeaBattle.DRAW)


func test_selected_point_follows_a_turning_hull_and_only_the_named_turret_fires() -> void:
	var b := SeaBattle.new("bismarck","prince_of_wales",false,7)
	var s := b.ships[0]
	var target := b.ships[1]
	var spot := target.spec.mounts[0].pos
	check(b.issue(1,0,0,SeaBattle.Cmd.TAKE),"Take helm")
	check(b.issue(1,0,0,SeaBattle.Cmd.TARGET,Vector3.RIGHT),"Spotted")
	check(not b.issue(1,0,0,SeaBattle.Cmd.POINT,spot+Vector3.RIGHT*130),"Reject remote points")
	check(b.issue(1,0,0,SeaBattle.Cmd.POINT,spot),"Track forward turret")
	target.velocity = Vector3.ZERO
	for yaw: float in [.85,-.91]:
		target.yaw = yaw
		target.update_pose(b.time)
		check(b.guns.solution(b,s,false).is_equal_approx(target.pose*spot),"Aim rotates with the target")
	b.guns.lay(b,s,true)
	check(not b.issue(1,0,0,SeaBattle.Cmd.ONE,Vector3(2,4,0)),"Refuse a stale target")
	check(not b.issue(1,0,0,SeaBattle.Cmd.ONE,Vector3(6,2,0)),"No secondary masquerading as a primary")
	check(b.issue(1,0,0,SeaBattle.Cmd.ONE,Vector3(2,2,0)),"Single named mount")
	check(s.loads[1]>0 and s.loads[0]==0 and s.shots==2,"Only B fired")
	check(not b.issue(1,0,0,SeaBattle.Cmd.ONE,Vector3(2,2,0)),"No fallback when B is empty")
	check(b.issue(1,0,0,SeaBattle.Cmd.TARGET,Vector3.RIGHT),"Restore automatic lead")
	check(not s.point_lock,"Old point cleared")


func test_torpedo_director_spread_bearings_and_reload_state() -> void:
	var b := SeaBattle.new("gearing","yamato",false,7)
	var s := b.ships[0]
	var target := b.ships[1]
	s.yaw = 0
	s.update_pose(0)
	target.pos = s.pos+Vector3.RIGHT*2500
	target.velocity = Vector3(55,0,18)
	target.update_pose(0)
	check(b.issue(1,0,0,SeaBattle.Cmd.TAKE),"Take helm")
	check(b.issue(1,0,0,SeaBattle.Cmd.SPREAD),"Select narrow")
	var speed := float(s.spec.torpedo[2])*SeaSpec.TRAVEL
	var aim := b.guns.solution(b,s,true)
	var time := s.pos.distance_to(aim)/speed
	check(aim.distance_to(target.pos+time*target.velocity)<.01,"Receding diagonal intercept")
	var i := s.spec.torpedo_start
	var m := s.spec.mounts[i]
	for angle: float in [-PI,-1.32,0.0,1.32]:
		check(m.covers(angle-m.open_arc(angle)),"Reported helm correction unblocks the tubes")
	b.guns.lay(b,s,true)
	check(b.issue(1,0,0,SeaBattle.Cmd.ONE,Vector3(i+1,0,0)),"Launch only the first bank")
	eq(b.guns.rounds.size(),m.barrels)
	var courses := PackedVector3Array()
	var offsets := SeaGuns.spread_at(s,i,aim)
	var axis := (aim-s.pose*m.pos).slide(Vector3.UP).normalized()
	for j: int in m.barrels:
		var v := b.guns.rounds[j].velocity
		v.y = 0
		courses.append(v.normalized())
		check(courses[j].distance_to(SeaGuns.course(s,m,aim,j))<.0001,"Chart track agrees with projectile")
		var origin := b.guns.rounds[j].origin
		var arrival := origin+v*((aim-origin).dot(axis)/v.dot(axis))
		check(absf(offsets[j]-(arrival-aim).dot(axis.cross(Vector3.UP)))<.01,"Sight mark agrees with launch")
	var narrow := courses[0].angle_to(courses[-1])
	check(s.narrow and s.loads[i]>0 and s.loads[i+1]==0,"Other bank stays loaded")
	var copy := SeaShip.new(s.spec.id,0,0,s.pos,0)
	copy.read_state(s.state(true),b.time)
	check(copy.narrow and copy.selected_tubes,"Spread is shared with allies")
	copy.read_state(s.state(true).slice(0,47),b.time)
	check(not copy.narrow and not copy.point_lock,"Old snapshot defaults")
	check(b.issue(1,0,0,SeaBattle.Cmd.SPREAD),"Wide")
	var wide := SeaGuns.course(s,m,aim,0).angle_to(SeaGuns.course(s,m,aim,m.barrels-1))
	check(wide>narrow*2 and not s.narrow,"Two physically distinct fans")


func test_screens_shoals_and_arming() -> void:
	var b := SeaBattle.new("fletcher", "shimakaze", true, 23)
	var s := b.ships[0]
	check(b.issue(1, 0, 0, SeaBattle.Cmd.SMOKE), "Smoke laid")
	b.update_contacts()
	check(not b.visible_to(s, 1), "Smoke covers destroyer")
	b.ships[3].pos = s.pos + Vector3(1000, 0, 0)
	b.update_contacts()
	check(b.visible_to(s, 1), "Close contact")
	var c := b.chart.islands[0].center
	check(not b.chart.clear_keel(c, c, 20, 10), "Island collision")
	check(b.chart.blocked(c + Vector3.LEFT * 4000, c + Vector3.RIGHT * 4000), "Island blocks sight")
	var t := SeaBattle.new("shimakaze", "yamato", false, 5)
	var dd := t.ships[0]
	var bb := t.ships[1]
	bb.pos = dd.pos + Vector3.RIGHT * 500
	bb.knots = 0
	bb.velocity = Vector3.ZERO
	bb.yaw = 0
	bb.update_pose(0)
	bb.previous = bb.pose
	dd.yaw = 0
	dd.update_pose(0)
	dd.manual = true
	dd.selected_tubes = true
	t.guns.lay(t, dd, true)
	check(t.guns.salvo(t, dd, true), "Bank fires")
	eq(t.guns.rounds.size(), 5)
	var bank := dd.spec.torpedo_start
	for j: int in t.guns.rounds.size():
		var tip := dd.spec.mounts[bank].muzzle(j, dd.train[bank], 0)
		check(t.guns.rounds[j].pos.is_equal_approx(dd.pose * tip), "Torpedo exits its own tube")
	for i: int in 125:
		t.guns.advance(t)
	eq(dd.torpedo_hits, 5)
	check(bb.hp > 0 and bb.hp < bb.spec.hp, "Belt protection")


func test_packaged_sections_match_the_replay_and_network_fingerprint() -> void:
	var folder := "res://assets/sea/sections/"
	var names := DirAccess.get_files_at(folder)
	names.sort()
	var digest := HashingContext.new()
	digest.start(HashingContext.HASH_SHA256)
	for file: String in names:
		if file.ends_with(".json"):
			digest.update(FileAccess.get_file_as_bytes(folder + file))
	eq(digest.finish().hex_encode(), SeaLayout._index.sections, "Update the fleet digest when changing a section")
	var book := FileAccess.get_sha256(SeaLayout.BOOK)
	eq(SeaLayout.key(), "fl1-" + (SeaLayout.ORIGINAL if book == SeaLayout.RELABELED else book))


func test_blyskawica_bow_shades_continuously_across_split_plate_edges() -> void:
	var s := SeaSpec.of("blyskawica")
	var parts := {}
	SeaFittings.skin(s,s.hull(),{"funnels":[]},parts)
	var hull: SeaMesh = parts["@hull"]
	for side: int in [-1,1]:
		var a := Vector3(side*2.838,5.361,-51.343)
		var cut := Vector3(side*2.838,5.351,-51.313)
		var b := Vector3(side*2.828,4.448,-48.554)
		var i := hull.vertices.find(a)
		var j := hull.vertices.find(b)
		check(i >= 0 and j >= 0 and hull.vertices.has(cut),"Split bow plate")
		var expected := hull.normals[i].lerp(hull.normals[j],a.distance_to(cut)/a.distance_to(b))
		for k: int in hull.vertices.size():
			if hull.vertices[k] == cut:
				check(hull.normals[k].angle_to(expected) < 0.001,"Bow flare on side %d" % side)


func test_bismarck_belt_lip_stays_sharp_above_a_smooth_side() -> void:
	var s := SeaSpec.of("bismarck")
	var parts := {}
	SeaFittings.skin(s,s.hull(),{"funnels":[]},parts)
	var hull: SeaMesh = parts["@hull"]
	var sides := {}
	var lip := false
	for i: int in hull.vertices.size():
		if hull.vertices[i] == Vector3(-14.687,2.648,-48.597):
			if hull.normals[i].y > 0.56:
				lip = true
			else:
				sides[hull.normals[i]] = true
	check(lip and sides.size()==1,"Only the ledge should break the reflection")


func test_sister_ships_reuse_weapons_and_have_distinct_detailed_exteriors() -> void:
	var b := SeaSpec.of("bismarck")
	var t := SeaSpec.of("tirpitz")
	var first := SeaExterior.for_ship(b)
	var second := SeaExterior.for_ship(t)
	for part: String in ["@hull", "@tops", "@wire", "@rails", "@equipment", "@fittings", "@forecastle"]:
		check(first.parts[part].get_surface_count() > 0 and second.parts[part].get_surface_count() > 0, part)
		check(first.parts[part] != second.parts[part], part + " follows the individual plan")
	var common := b.mounts[b.main_count].model
	eq(common, t.mounts[t.main_count].model, "Twin 150 mm")
	check(first.parts[common] == second.parts[common], "Shared hood")
	check(first.parts[common + "/tubes"] == second.parts[common + "/tubes"], "Shared cradle")
	check(SeaExterior.for_ship(b) == first, "One exterior per hull")


func test_each_ship_defaults_to_standard_and_reskins_keep_the_fitted_model() -> void:
	for id: String in SeaRegister.SHIPS:
		var colors := SeaPaint.choices(id)
		eq(colors.keys()[0],SeaPaint.STANDARD,id)
		check(colors.size() >= 2 and not colors.standard.has("port"),id)
		for key: String in colors:
			var coat: Dictionary = colors[key]
			check(not str(coat.name).is_empty() and Color.html_is_valid(str(coat.hull)),id)
			if coat.has("crowns"):
				eq(coat.crowns.size(),SeaSpec.of(id).main_count,id)
			if coat.has("number"):
				var code: String = coat.number[0]
				check(code.length() <= 4,id)
				for c: String in code:
					check(c in SeaPaint.LETTERS,id)
	var ship := SeaPort.docked("arizona")
	var a := SeaModel.new(ship,true,"retired")
	var b := SeaModel.new(ship)
	eq(a.paint.key,SeaPaint.STANDARD,"Unknown skin falls back to Standard")
	var gun := a.mount_nodes[0].get_child(0) as MeshInstance3D
	var mesh := gun.mesh
	a.repaint("service")
	check(gun.mesh == mesh and a.art == b.art and a.material != b.material,"Shared parts, independent paint")
	check(Mats.get_inst(gun,&"crown") != Vector3.ZERO,"Arizona's red turret roof")
	eq(b.paint.key,SeaPaint.STANDARD)
	a.repaint(SeaPaint.STANDARD)
	eq(Mats.get_inst(gun,&"crown"),Vector3.ZERO,"Clear turret markings on return to Standard")
	check(Mats.base_of(gun.material_override) == a.material,"Both renderers see the new material")
	a.free()
	b.free()


func test_yamato_class_keeps_its_own_aircraft_deck_in_each_skin() -> void:
	for id: String in ["yamato","musashi"]:
		var model := SeaModel.new(SeaPort.docked(id),true)
		eq(model.directors.size(),2)
		var walk: Vector2 = model.material.get_shader_parameter("air_walk")
		eq(walk.y>0,id=="yamato","Only Yamato's walkways converge")
		var armament := model.ship.spec.mounts
		for finish: String in ["leyte","truk",SeaPaint.STANDARD]:
			model.repaint(finish)
			eq(model.paint.key,finish)
			eq(model.material.get_shader_parameter("air_walk"),walk)
			eq(model.paint.pattern!=null,finish=="truk","Clear the white foretop when switching back")
			eq(model.ship.spec.mounts,armament)
		model.free()


func test_gun_cradles_and_origins_agree_in_the_rendered_model() -> void:
	for id: String in ["prince_of_wales", "tirpitz", "yamato", "kirov", "fletcher"]:
		var ship := SeaShip.new(id, 0, 0, Vector3.ZERO, 0)
		var model := SeaModel.new(ship)
		for i: int in ship.spec.main_count:
			var m := ship.spec.mounts[i]
			ship.train[i] = -1.42
			ship.raise_gun[i] = 0.14
			model.animate(0.1, ship.pose, 0.1, 40)
			var cradle := model.barrels[i].transform
			for j: int in m.barrels:
				var local := m.tip(j, 0) - m.cradle()
				var tip := model.mount_nodes[i].transform * cradle * local
				check(tip.distance_to(m.muzzle(j, ship.train[i], ship.raise_gun[i])) < 0.002, id + " gun tip")
		check(ModelLod.bare(model)[1] == 0, id + " LOD")
		model.animate(.1,ship.pose,0,16000)
		check(not model.detailed.visible,id+" Distant deck fittings")
		model.animate(.1,ship.pose,0,16000*.004)
		check(model.detailed.visible,id+" Magnified deck fittings")
		for gear: GeometryInstance3D in model.detailed.get_children()+model.roof_gear:
			check(gear.visible and gear.visibility_range_end>16000,id+" Magnified weapon range")
		model.free()


func test_sections_use_local_armor_at_magazines_and_machinery() -> void:
	var view := SeaSection.new()
	var b := SeaShip.new("bismarck", 0, 0, Vector3.ZERO, 0)
	view.select_hull(b)
	check(view.lines.has("Casemate belt/320") and view.lines.has("Deck slope/110"), "Bismarck amidships")
	check(view.lines.has("Armored deck/80") and not view.lines.has("Magazine/0"), "Machinery deck")
	view.fraction = b.spec.mounts[0].pos.z / b.spec.length
	view.select_hull(b)
	check(view.lines.has("Magazine/0") and view.lines.has("Armored deck/100"), "Forward magazine")
	check(view.lines.has("Barbette/150") and view.lines.has("Barbette/340"), "Upper and lower barbette")
	var y := SeaShip.new("yamato", 0, 0, Vector3.ZERO, 0)
	view.fraction = (y.spec.hull().fore + 4) / y.spec.length
	view.select_hull(y)
	check(view.lines.has("Citadel slope/340") and view.lines.has("Transverse bulkhead/350"), "Forward citadel")
	view.free()


func test_all_ships_build_their_own_exterior_and_fitted_weapons() -> void:
	var missing := {"nagato":4,"wisconsin":2,"shimakaze":2,"baltimore":1,"north_carolina":4}
	var total := 0
	var hulls := {}
	var models := {}
	var hidden := 0
	eq(SeaRegister.SHIPS.size(),93)
	for id: String in SeaRegister.SHIPS:
		var s := SeaSpec.of(id)
		var art := SeaExterior.for_ship(s)
		var plan := art.plan
		check(art.parts.has("@hull") and art.parts.has("@tops") and art.parts.has("@equipment"), id + " exterior")
		for field: String in ["decks", "spars", "gear", "wall"]:
			check(not plan[field].is_empty(), id + " has " + field)
		eq(plan.funnels.size(),s.stacks.size(),id+" uptakes")
		check(plan.gear.any(func(r: Array) -> bool: return r[0] in SeaDirector.TYPES),id+" trainable fire control")
		for row: Array in plan.gear:
			if SeaScout.NAMES.has(row[0]):
				var aboard := false
				for rail: Array in plan.gear:
					if rail[0] not in ["catapult","fixedrail","guide"]:
						continue
					var offset := Vector3(row[1]-rail[1],row[2]-rail[2],row[3]-rail[3])
					if rail.size()>7:
						offset = offset.rotated(Vector3.UP,-deg_to_rad(rail[7]))
					var lift: float = rail[5]*.5+.67 if rail[0]=="guide" else rail[5]*.225+.75
					if absf(offset.x)<.03 and absf(offset.z)<rail[6]*.5 and absf(offset.y-lift)<.02:
						aboard = true
				check(aboard,id+" "+str(row[0])+" sits on a launch or stowage rail")
		var aa := SeaOrdnance.stations(s)
		hulls[s.layout.drawing] = true
		var number := 0
		for weapon: SeaSpec.Mount in s.mounts+aa:
			number += 1
			eq(weapon.number,number,id)
			check(not weapon.designation().is_empty(),id+" weapon name")
			if weapon.hidden:
				hidden += 1
			else:
				check(art.parts.has(weapon.housing()), id + " " + weapon.designation())
				if weapon.type != SeaSpec.Battery.AA:
					check(art.parts.has(weapon.model + "/tubes"), id + " gun cradle or loaded torpedoes")
				if weapon.type == SeaSpec.Battery.TORPEDO:
					var shell := art.parts[weapon.model+"/projectile"].get_aabb()
					check(absf(shell.size.z-float(SeaLaunchers.LENGTH[weapon.model[0]]))<.002,id+" Torpedo length")
					check(shell.end.z<=0 and absf(shell.position.z+weapon.tube_length)<.51,id+" Stowed inside the guide")
				models[weapon.model] = true
				total += 1
			eq(weapon.fire.size(),weapon.barrels,id+" bore count")
		var count := 0
		for group: Array in SeaRegister.AA.get(id,SeaRegister.AA[s.family]):
			count += int(group[2])
		var pending := 0
		for pair: Vector2i in s.unplaced:
			pending += s.unplaced[pair]
		eq(pending,int(missing.get(id,0)),id+" AA inventory without a measured station")
		eq(aa.size()+pending,count,id+" fitted AA")
		check(s.hull().boilers.size.z>0,id+" boiler room")
	eq(hulls.size(),85)
	eq(total,2796)
	eq(models.size(),211)
	eq(hidden,2)


func test_every_flagship_fires_a_broadside_and_gets_three_distinct_roles() -> void:
	for id: String in SeaRegister.SHIPS:
		var roles := {}
		for escort: String in SeaBattle.division(id, true):
			roles[SeaSpec.of(escort).category()] = true
			check(escort == id or not SeaRegister.SPECIAL.has(escort), id + " / automatic escort")
		eq(roles.size(), 1 if id == SeaRegister.HERITAGE else 3, id)
		var b := SeaBattle.new(id, "bismarck", false, 15)
		var ship := b.ships[0]
		var target := b.ships[1]
		target.pos = ship.pos + Vector3.RIGHT * 900
		for s: SeaShip in b.ships:
			s.yaw = 0.0
			s.velocity = Vector3.ZERO
			s.update_pose(0.0)
			s.previous = s.pose
		ship.target = 1
		b.guns.lay(b, ship, true)
		check(b.guns.salvo(b, ship, false), id + " / salvo")
		for tick: int in 40:
			if b.guns.rounds.is_empty():
				break
			b.guns.advance(b)
		check(b.guns.rounds.is_empty() and ship.hits > 0, id + " / impact")


func test_escort_choices_respect_role_and_operating_navy() -> void:
	var picks := ["admiral_hipper", "z_39", "edinburgh", "jervis"]
	var b := SeaBattle.new("bismarck", "hood", true, 9, picks)
	eq(b.ships[1].spec.id, picks[0])
	eq(b.ships[2].spec.id, picks[1])
	eq(b.ships[4].spec.id, picks[2])
	eq(b.ships[5].spec.id, picks[3])
	eq(SeaBattle.division("haida", true), ["haida", "king_george_v", "uganda"])
	eq(SeaBattle.division("bismarck", true, ["laffey", "admiral_hipper"]), SeaBattle.division("bismarck", true))


func test_replay_rejects_incompatible_ships_and_invalid_orders() -> void:
	var cfg := {"layout":SeaLayout.key(), "ship":"wisconsin", "opponent":"yamato", "seed":1, "fleet":true, "escorts":["baltimore","johnston"]}
	var take := [0, 1, 0, 0, SeaBattle.Cmd.TAKE, Vector3.ZERO]
	var fire := [20, 1, 0, 0, SeaBattle.Cmd.FIRE, Vector3.ZERO]
	check(SeaMode.valid_record([SeaMode.VERSION, cfg, [take,fire]]), "Journal")
	var invalid := cfg.duplicate()
	invalid.layout = "unknown fleet"
	check(not SeaMode.valid_record([SeaMode.VERSION, invalid, []]), "Changed armor data")
	check(not SeaMode.valid_record([SeaMode.VERSION+1, cfg, []]), "Unknown version")
	check(not SeaMode.valid_record([SeaMode.VERSION, cfg, [fire,take]]), "Tick reversal")
	fire[5] = Vector3.INF
	check(not SeaMode.valid_record([SeaMode.VERSION, cfg, [fire]]), "Invalid vector")
	cfg.escorts = ["imaginary"]
	check(not SeaMode.valid_record([SeaMode.VERSION, cfg, []]), "Unknown ship")
	cfg.escorts = []
	cfg.ship = 7
	check(not SeaMode.valid_record([SeaMode.VERSION, cfg, []]), "Invalid flagship")


func test_destroyer_changes_course_without_crossing_the_headland() -> void:
	var b := SeaBattle.new("giulio_cesare", "warspite", true, 7)
	var dd := b.ships[2]
	eq(dd.spec.id, "aviere")
	# Her first change of target used to send her back through the same
	# shoal every time the crew tried to back off it.
	for i: int in 135 * 30:
		b.step()
		if dd.grounded:
			check(false, "Aviere grounded after %d s" % b.time)
			return
	check(dd.pos.z < 2800.0, "The destroyer made way toward the zones")


func test_classes_have_distinct_gun_spacing_and_secondary_armor() -> void:
	# In firing order, including the off-center triple mounts.
	var fixtures := [["bismarck",-3.75,0],["iowa",-3.1485,0],["yamato",-3.054,0],
			["king_george_v",2.4405,2.439],["richelieu",1.95,2.931],["dunkerque",-1.689,-2.469]]
	for row: Array in fixtures:
		var m := SeaSpec.of(row[0]).mounts[0]
		check(is_equal_approx(m.trunnion(1).x - m.trunnion(0).x, row[1]), str(row[0]))
		if m.barrels == 4:
			check(is_equal_approx(m.trunnion(2).x - m.trunnion(1).x, row[2]), str(row[0]))
	var b := SeaSpec.of("bismarck")
	var top := b.mounts[0].pos + Vector3.UP * 12
	eq(b.hull().trace(b, top, Vector3.DOWN, [], SeaArmor.GUNS)[0].plate.mm, 130)
	top.z -= b.mounts[0].radius * 0.65
	eq(b.hull().trace(b, top, Vector3.DOWN, [], SeaArmor.GUNS)[0].plate.mm, 150)
	var iowa := SeaSpec.of("iowa")
	var at := iowa.mounts[iowa.main_count].pos + Vector3.UP * 12
	eq(iowa.hull().trace(iowa, at, Vector3.DOWN, [], SeaArmor.GUNS)[0].plate.mm,64)
	var roma := SeaSpec.of("roma")
	for i: int in range(roma.main_count, roma.torpedo_start):
		var m := roma.mounts[i]
		if m.mm == 152:
			check(roma.hull().turrets[i].is_empty(), "Unrated secondary mount")


func test_main_barrels_clear_the_ship_at_rest_and_at_the_sector_limits() -> void:
	for id: String in SeaRegister.SHIPS:
		var spec := SeaSpec.of(id)
		for i: int in spec.main_count:
			var m := spec.mounts[i]
			for angle: float in [m.rest, m.low, -m.low, m.high, -m.high]:
				if angle != m.rest and not m.covers(angle):
					continue
				var dir := Vector3.FORWARD.rotated(Vector3.UP,angle)
				for j: int in m.barrels:
					var start := m.muzzle(j,angle,0) - dir * m.tube_length
					for h: SeaArmor.Strike in spec.hull().trace(spec,start,dir,[],SeaArmor.GUNS | SeaArmor.WORKS):
						if h.plate.mount != i and h.t < m.tube_length:
							check(false, "%s turret %d crosses %s at %.0f°" % [id,i+1,h.plate.title,rad_to_deg(angle)])
							return
