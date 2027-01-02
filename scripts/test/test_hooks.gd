class_name TestHooks
extends RefCounted
## What a test run's command line asks of the game frame by frame (main.gd
## passes its frames on): the menu opened on a page, screenshots and traces
## taken, demos fired, units selected and followed, a vehicle piloted, the view
## and the interface set up as a shot wants them. Like main.gd it names none
## of the game's classes (GameScripts): the world is reached by name.

## The root (main.gd): its command line, its menu and its battle.
var main: Node
var args: Dictionary:
	get:
		return main.get(&"args")
var world: Variant:
	get:
		return main.get(&"world")
var menu: Variant:
	get:
		return main.get(&"menu")
var _stats_t := 0.0
var _shot_done := false
var _selected_near := false  # (--select-near done)
var _god_opened := false  # (--god done)
var _shot_i := 0
# the demos' and helpers' own clocks and steps
var _fx_next := 2.0
var _fx_i := 0
var _sd_next := 2.0
var _sd_i := 0
var _td_next := 2.0
var _td_i := 0
var _def_step := 0
var _pit_id := 0
var _bot_step := 0
var _ms_i := -1
var _ms_t := 0.0
var _trace_t := 0.0
var _tf_t := 0.0
var _trace_f: FileAccess = null
var _book: Variant = null  # (--shader-book: the ShaderBook, which names game classes)
var _book_next := 0.0


func _init(root: Node) -> void:
	main = root


## A battle's frame, after the screenshots and traces (capture) and the
## measured run (PerfRun): the demos, then the camera, the controls, the view
## and the interface as the command line asks.
func battle_frame(view_time: float) -> void:
	if args.has("shader-book"):
		_shader_book()
	_demo_hooks()
	_focus_hooks()
	_pilot_hooks()
	_view_hooks()
	_photo_hooks(view_time)
	_hud_hooks()


## --shader-book: looked through as the loading battle lights every effect once
## (Fx.warming: they are gone a moment later) and every second of it after,
## until --shader-book-at.
func _shader_book() -> void:
	var lit: bool = world.fx != null and world.fx.lit()
	if _book_next < 0.0 or not lit or (_book != null and world.time < _book_next):
		return
	if _book == null:
		_book = load("res://scripts/test/shader_book.gd").new()
		_book.named()
		if world.atmo != null:
			for shader: Shader in world.atmo.cached_ground_shaders():
				var ground := ShaderMaterial.new()
				ground.shader = shader
				_book.add(ground)
	_book.look(main.get_tree().root)
	_book_next = world.time + 1.0
	if world.time >= float(args.get("shader-book-at", 5.0)):
		_book_next = -1.0
		print("SHADER BOOK saved ", _book.save(String(args["shader-book"])))


func dump_structs() -> void:
	for st: Variant in world.structures:
		if not st.skind in ["floor", "tree"]:
			print("STRUCT %s t%d pos=%s yaw=%.2f size=%s built=%s wrecked=%s" % [st.skind, st.team, str(st.position.snapped(Vector3.ONE * 0.1)), st.yaw, str(st.size), str(st.built), str(st.wrecked)])


## Visual test: rounds fired at each kind of surface in a row across the
## camera's focus - earth, stone, sandbags, wood, leaves, steel, a man - from
## a little way off (no damage). --shot-demo=hmg fires that gun only;
## --shot-demo-every=1.5 fires a volley at all of them at once that often;
## --shot-demo-cannon also fires a tank gun now and then; --shot-demo-range=M
## fires from M metres back (tracers' streaks at night).
func _shot_demo() -> void:
	if world.time < _sd_next or world.cam == null:
		return
	var guns := ["rifle", "mg", "hmg", "smg"]
	var snd: String = String(args["shot-demo"]) if String(args["shot-demo"]) != "1" else guns[(_sd_i / 21) % guns.size()]
	var every := float(args.get("shot-demo-every", 0.09 if snd in ["mg", "hmg", "minigun", "ac"] else 0.13))
	_sd_next = world.time + every
	var fx: Variant = world.fx
	var kinds := [fx.HIT_DIRT, fx.HIT_STONE, fx.HIT_SAND, fx.HIT_WOOD, fx.HIT_LEAVES, fx.HIT_METAL, fx.HIT_FLESH]
	var c: Vector3 = world.cam.focus_pos
	var pick: Array = range(kinds.size()) if every > 0.5 else [_sd_i % kinds.size(), (_sd_i + 3) % kinds.size()]
	for i: int in pick:
		var x := (i - 3) * 2.2
		var to := c + Vector3(x + randf_range(-0.3, 0.3), 0.0 if i == 0 else randf_range(0.6, 1.2), -3.0 + randf_range(-0.3, 0.3))
		var from := c + Vector3(x * 0.4 + (4.0 if i % 2 == 0 else -4.0), 1.3, float(args.get("shot-demo-range", 6.0)))
		fx.play([fx.SHOT, from, to, kinds[i], snd, -1])
	_sd_i += 1
	if args.has("shot-demo-cannon") and (every > 0.5 or _sd_i % 40 == 0):
		if _sd_i % 2 == 0:
			fx.play([fx.CANNON, c + Vector3(7, 2.3, 4), c + Vector3(-8, 0.5, -30)])
		else:
			fx.play([fx.LAUNCH, c + Vector3(6, 1.5, 3), Vector3(-0.3, 0.05, -1).normalized()])


## Visual test: real grenades, rockets and shells thrown across the camera's
## focus, one every --throw-every seconds (2.5): --throw-demo=frag, smoke,
## rocket, recoilless, atgm, mortar, arty, grad, or several with commas, in turn.
func _throw_demo() -> void:
	if world.time < _td_next or world.cam == null or not world.srv:
		return
	_td_next = world.time + float(args.get("throw-every", 2.5))
	var kinds := String(args["throw-demo"]).split(",")
	if kinds[0] == "1":
		kinds = PackedStringArray(["frag"])
	var kind := kinds[_td_i % kinds.size()]
	_td_i += 1
	var c: Vector3 = world.cam.focus_pos
	c.y = world.ground_y(c)
	var to: Vector3 = c + Vector3(world.rng.randf_range(-3.0, -1.0), 0.0, world.rng.randf_range(-3.0, -2.0))
	match kind:
		"frag", "smoke":
			var from: Vector3 = c + Vector3(-10.0, 1.7, -4.0)
			from.y = world.ground_y(from) + 1.7
			world.spawn("projectile", {"ptype": kind, "team": 1, "pos": from, "vel": world.combat.ballistic_vel(from, to), "thrower": -1, "fuse": float(args.get("throw-fuse", 3.4)) if kind == "frag" else 1.0})
		"rocket", "recoilless", "atgm":
			var from: Vector3 = c + Vector3(-34.0, 1.5, 6.0)
			from.y = world.ground_y(from) + 1.5
			var dir: Vector3 = (to + Vector3(0, 0.4, 0) - from).normalized()
			world.spawn("projectile", {"ptype": kind, "team": 1, "pos": from, "vel": dir * (90.0 if kind == "recoilless" else (20.0 if kind == "atgm" else 60.0)), "thrower": 0, "target": to})
			world.fx_event([world.fx.LAUNCH, from, dir])
		_:
			var from: Vector3 = c + Vector3(-70.0, 0.5, 20.0)
			world.spawn("projectile", {"ptype": kind, "team": 1, "pos": from, "origin": from, "target": to, "T": float(args.get("throw-t", 3.0)), "thrower": 0})


## Visual test: fires explosions of every size near the camera focus (no damage).
func _fx_demo() -> void:
	if world.time < _fx_next:
		return
	var sizes := [1.0, 1.4, 0.4, 2.0, 1.2]
	var sz: float = float(args["fx-demo"]) if String(args["fx-demo"]) != "1" else sizes[_fx_i % sizes.size()]
	var c: Vector3 = world.cam.focus_pos if world.cam else Vector3.ZERO
	var off := Vector3(-6 + (_fx_i % 3) * 6.0, 0.0, -3 + (_fx_i % 2) * 5.0)
	if args.has("fx-off"):
		# (every burst on one spot: --fx-off=X,Z from the camera's focus)
		var fo := String(args["fx-off"]).split(",")
		off = Vector3(float(fo[0]), 0.0, float(fo[1]) if fo.size() > 1 else 0.0)
	var at: Vector3 = c + off
	at.y = world.ground_y(at) + float(args.get("fx-up", 0.1))
	world.fx.play([world.fx.EXPLODE, at, sz, String(args.get("fx-kind", "he"))])
	_fx_i += 1
	_fx_next = world.time + float(args.get("fx-every", 2.5))


## Test helper: lay a trench line by "dragging", build a mortar pit, then call a fire mission.
func _bot_defense() -> void:
	var fob: Node3D = null
	for st: Variant in world.structures:
		if st.skind == "fob" and st.team == world.local_team:
			fob = st
	if fob == null:
		return
	var fwd := Vector3.FORWARD if world.local_team == 0 else Vector3.BACK
	if _def_step == 0 and world.time > 3.0:
		_def_step = 1
		var items := []
		var a := fob.position + fwd * 22.0 + Vector3(-12, 0, 0)
		for i in 4:
			items.append([a + Vector3(6.0 * (i + 0.5), 0, 0), 0.0])
		world.send_cmd({"t": "build_many", "kind": "trench", "items": items, "squads": []})
		print("BOT: trench line of 4 ordered")
	elif _def_step == 1 and world.time > 5.0:
		_def_step = 2
		for i in 12:
			var p := fob.position - fwd * 14.0 + Vector3(-10.0 + i * 2.0, 0, 0)
			if world.placement_error(world.local_team, "mortar_pit", p, 0.0) == "":
				world.send_cmd({"t": "build", "kind": "mortar_pit", "pos": p, "yaw": 0.0, "squads": []})
				print("BOT: mortar pit ordered at ", p)
				break
	elif _def_step == 2:
		for st: Variant in world.structures:
			if st.skind == "mortar_pit" and st.team == world.local_team and st.built and st.gunner != null:
				_pit_id = st.eid
				_def_step = 3
				print("BOT: mortar pit built and crewed at t=%.0f" % world.time)
				world.send_cmd({"t": "fire_mission", "building": _pit_id, "pos": fob.position + fwd * 120.0, "kind": "he"})
				print("BOT: fire mission called")


## Test helper: issue a few real commands as the local player.
func _bot_cmds() -> void:
	var mine := {}
	var eng := []
	for s: Variant in world.soldiers:
		if s.owner_peer == world.local_peer and s.sid != 0:
			mine[s.sid] = true
			if Defs.UNITS[s.utype].get("engineer", false) and not s.sid in eng:
				eng.append(s.sid)
	if _bot_step == 0 and world.time > 4.0 and not mine.is_empty():
		_bot_step = 1
		var riflemen := []
		for sid: Variant in mine:
			if not sid in eng:
				riflemen.append(sid)
		world.send_cmd({"t": "move", "squads": riflemen, "pos": Vector3(0, 0, 40), "face": Vector3.FORWARD})
		print("BOT: move sent for ", riflemen)
	elif _bot_step == 1 and world.time > 6.0:
		_bot_step = 2
		var fob: Node3D = null
		for st: Variant in world.structures:
			if st.skind == "fob" and st.team == world.local_team:
				fob = st
		if fob:
			for i in 12:
				var p := fob.position + Vector3(-12.0 + i * 2.0, 0, -14.0 - (i % 3) * 3.0)
				if world.placement_error(world.local_team, "sandbags", p, 0.0) == "":
					world.send_cmd({"t": "build", "kind": "sandbags", "pos": p, "yaw": 0.0, "squads": eng})
					print("BOT: build sandbags at ", p)
					break
	elif _bot_step == 2 and world.time > 8.0:
		_bot_step = 3
		world.send_cmd({"t": "chat", "text": "hello from %s" % Net.my_name})
	elif _bot_step == 3 and world.time > 10.0:
		_bot_step = 4
		var fwd := Vector3.FORWARD if world.local_team == 0 else Vector3.BACK
		var ids := mine.keys()
		world.send_cmd({"t": "defend", "squads": ids, "pos": Vector3(0, 0, 30) * (-fwd.z), "face": fwd})
		print("BOT: defend sent")
	elif _bot_step == 4 and world.time > 16.0:
		_bot_step = 5
		var fwd2 := Vector3.FORWARD if world.local_team == 0 else Vector3.BACK
		world.send_cmd({"t": "assault", "squads": mine.keys(), "pos": fwd2 * 20.0, "face": fwd2})
		print("BOT: assault sent")
	elif _bot_step == 5 and world.time > 24.0:
		_bot_step = 6
		for s: Variant in world.soldiers:
			if s.owner_peer == world.local_peer and s.life == s.Life.ALIVE:
				world.send_cmd({"t": "unit", "soldier": s.eid, "o": "move", "pos": s.position + Vector3(6, 0, 0), "face": Vector3.ZERO})
				world.send_cmd({"t": "unit", "soldier": s.eid, "o": "throw", "pos": s.position + Vector3(10, 0, -15), "kind": "smoke"})
				print("BOT: unit orders sent to ", s.sname)
				break
	elif _bot_step == 6 and world.time > 30.0:
		_bot_step = 7
		for sid: Variant in mine:
			var sq: Variant = world.squads.get(sid) if world.srv else null
			if sq:
				print("BOT: squad %d order=%s" % [sid, sq.order])
		world.send_cmd({"t": "retreat", "squads": mine.keys()})
		print("BOT: retreat sent")


## --model-sheet=key1,key2,... (or a family: nato, csat, indep, civ, heli,
## plane, boat, all) --sheet-dir=DIR [--side=0|1] [--sheet-yaw=radians]
## [--sheet-cat=infantry] (another Field Manual category's pages: men by unit key):
## puts each model on the Field Manual's turntable in turn and saves the
## preview as DIR/KEY.png, then quits. For checking models as they're built.
func _model_sheet_tick() -> void:
	var spec := String(args["model-sheet"])
	var keys: Array[String] = []
	# (a family's models are listed in its builder, scripts/game/vehicles/models/vm_<family>.gd;
	# the fixed-wing ones span several builders, which VehicleModels gathers)
	if spec in ["nato", "csat", "usarmy", "russia", "indep", "civ", "heli", "boat"]:
		keys.assign(GameScripts.load_script("res://scripts/game/vehicles/models/vm_%s.gd" % spec).KEYS)
	elif spec == "plane":
		keys.assign(GameScripts.load_script("res://scripts/game/vehicles/models/vehicle_models.gd").plane_keys())
	elif spec == "all":
		keys.assign(GameScripts.load_script("res://scripts/game/vehicles/models/vehicle_models.gd").family_keys())
	else:
		for k in spec.split(","):
			keys.append(k)
	var now := Time.get_ticks_msec() / 1000.0
	if _ms_i >= 0 and now < _ms_t:
		return
	if _ms_i >= 0 and _ms_i < keys.size():
		var img := main.get_viewport().get_texture().get_image()
		var w := img.get_width()
		var h := img.get_height()
		var r := Rect2i(int(w * 0.3425), int(h * 0.102), int(w * 0.6235), int(h * 0.467))
		img.get_region(r).save_png(String(args.get("sheet-dir", "user://")).path_join(keys[_ms_i] + ".png"))
	_ms_i += 1
	if _ms_i >= keys.size():
		TestRun.quit(main.get_tree())
		return
	menu.open_manual(String(args.get("sheet-cat", "model")), keys[_ms_i], int(args.get("side", 0)))
	if args.has("sheet-yaw"):
		menu.manual._yaw = float(args["sheet-yaw"])
		menu.manual._idle_t = 99.0
	# (from now: the first page waits for the manual to be built)
	_ms_t = Time.get_ticks_msec() / 1000.0 + 1.4


## Before a battle: the menus and the title as a test or a screenshot asks
## for them (--manual, --menu-panel, --menu-shot and the rest).
func menu_frame() -> void:
	# --manual=category[,entry[,side]]: open the field manual on a page
	if args.has("manual") and menu and not main.has_meta("manual_open") and Time.get_ticks_msec() > 800:
		main.set_meta("manual_open", true)
		var mp := String(args["manual"]).split(",")
		menu.open_manual(mp[0], mp[1] if mp.size() > 1 else "", int(mp[2]) if mp.size() > 2 else -1)
	if args.has("model-sheet") and menu and Engine.get_frames_drawn() > 20:
		_model_sheet_tick()
	if args.has("menu-op") and menu and not main.has_meta("op_open") and Engine.get_frames_drawn() > 5:
		main.set_meta("op_open", true)
		menu._open_op(int(args["menu-op"]))
	# --menu-update=X.Y.Z[,available|downloading|ready|failed]: the update
	# notice, as if GitHub had that release (screenshots)
	if args.has("menu-update") and not main.has_meta("update_shown") and Engine.get_frames_drawn() > 5:
		main.set_meta("update_shown", true)
		var mu := String(args["menu-update"]).split(",")
		var st: int = ["available", "downloading", "ready", "failed"].find(mu[1] if mu.size() > 1 else "available") + 1
		Updater.pretend(mu[0], st)
	# --menu-panel=browse|host|account|record|rename|settings|insignia|op|perks: the server browser,
	# the host setup, the sign-in panel, the service record (signed in; rename: the account
	# page with its callsign rename open), the settings, the insignia, Play vs AI's new operation
	if args.has("menu-panel") and menu and not main.has_meta("panel_open") and Engine.get_frames_drawn() > 5:
		main.set_meta("panel_open", true)
		match String(args["menu-panel"]):
			"account":
				menu._open_account()
			"record":
				menu._open_record()
			"rename":
				# (--rename-text=NAME: as if that had been typed into it)
				menu._open_insignia(true)
				if args.has("rename-text"):
					menu.ins_panel.rename_edit.text = String(args["rename-text"])
					menu.ins_panel.check_rename()
			"settings":
				menu.open_settings()
				menu.settings_panel._show_tab(String(args.get("settings-tab", "interface")))
			"host":
				menu._open_host({"mode": String(args.get("host-mode", "coop"))})
			"insignia":
				menu._open_insignia()
			"op":
				menu._open_op(0)
			"perks":
				# (--perk-demo: a made-up profile in a file of its own, some
				# points earned and spent, for screenshots)
				if args.has("perk-demo"):
					HoldoutPerks.path = "user://holdout_demo.cfg"
					DirAccess.remove_absolute(HoldoutPerks.path)
					HoldoutPerks.bank(0, 140, 7, 2, false)
					for id: String in ["supply", "convoys", "wire", "extra", "four"]:
						HoldoutPerks.buy(0, id)
				menu._open_perks()
			_:
				menu._open_browser()
	# --browse-pick=TEXT: choose that battle in the server browser once it's listed
	if args.has("browse-pick") and menu and menu.browser and menu.browser.visible and not main.has_meta("browse_picked"):
		if menu.browser.pick(String(args["browse-pick"])):
			main.set_meta("browse_picked", true)
	# --open-battle (with --menu-panel=record): open the newest battle's after-action report
	if args.has("open-battle") and menu and menu.rec_panel and menu.rec_panel.list.get_child_count() > 0 and not main.has_meta("battle_open"):
		main.set_meta("battle_open", true)
		(menu.rec_panel.list.get_child(0) as Button).pressed.emit()
	# --menu-missions[=KEY]: open the Missions panel (on that mission)
	if args.has("menu-missions") and menu and not main.has_meta("ms_open") and Engine.get_frames_drawn() > 5:
		main.set_meta("ms_open", true)
		if String(args["menu-missions"]) != "1":
			menu._ms_key = String(args["menu-missions"])
		menu._open_missions()
	# (the first frame can take seconds to arrive: count frames drawn, not time)
	if args.has("menu-shot") and Engine.get_frames_drawn() > 30 and Time.get_ticks_msec() > float(args.get("shot-at", 2.5)) * 1000.0 and not _shot_done:
		_shot_done = true
		main.get_viewport().get_texture().get_image().save_png(String(args["menu-shot"]))
		TestRun.quit(main.get_tree())


## The battle recorded or measured for a test: a movement trace, --stats
## lines, the sampler and level-of-detail audits, the screenshots.
func capture(view_time: float) -> void:
	# --trace=path.csv: every half second, where each man is and what he's doing
	# (for plotting squad movement and posture over a fight)
	if args.has("trace") and world.srv and world.time >= _trace_t:
		_trace_t = world.time + 0.5
		if _trace_f == null:
			_trace_f = FileAccess.open(String(args["trace"]), FileAccess.WRITE)
			_trace_f.store_line("t,eid,team,sid,x,z,yaw,life,posture,act,task,goal,cover,supp,phase,role")
			var sf := FileAccess.open(String(args["trace"]) + ".structs", FileAccess.WRITE)
			for st: Variant in world.structures:
				if not st.gone:
					sf.store_line("%s,%.2f,%.2f,%.2f,%.2f,%.2f" % [st.skind, st.position.x, st.position.z, st.yaw, st.size.x, st.size.z])
			sf.close()
		for s: Variant in world.soldiers:
			if s.gone:
				continue
			var ph := ""
			var role := ""
			if s.squad and s.squad.plan:
				var inf: Array = s.squad.plan.info()
				ph = str(inf[0])
				role = "asl"
				for el: Variant in s.squad.plan.support:
					if el.sq == s.squad:
						role = "sup"
			_trace_f.store_line("%.1f,%d,%d,%d,%.2f,%.2f,%.2f,%d,%d,%d,%s,%s,%d,%d,%s,%s" % [world.time, s.eid, s.team, s.squad.sid if s.squad else -1, s.position.x, s.position.z, s.rotation.y, s.life, s.posture, s.act, s.task, s.goal_kind, (s.cover_type if s.at_cover else -1), int(s.suppression), ph, role])
		_trace_f.flush()
	if main.get(&"_stats_every") > 0.0 and world.srv and world.time >= _stats_t:
		_stats_t = world.time + main.get(&"_stats_every")
		print(world.debug_stats())
	# --sampler-audit: every scene shader drawn by then keeps to Compatibility's
	# texture units (ShaderBudget), or the run fails
	if args.has("sampler-audit") and not main.has_meta("sampler_audit") and not world.client_loading() and view_time >= float(args.get("shot-at", 8.0)):
		main.set_meta("sampler_audit", true)
		GameScripts.load_script("res://scripts/game/rendering/shader_budget.gd").print_audit(main.get_tree().root)
	# --lod-audit: what every script's models draw, and how much has a level of detail
	if args.has("lod-audit") and not main.has_meta("lod_audit") and not world.client_loading() and view_time >= float(args.get("shot-at", 8.0)):
		main.set_meta("lod_audit", true)
		GameScripts.load_script("res://scripts/game/rendering/model_lod.gd").print_audit(main.get_tree().root)
	if args.has("screenshot") and not _shot_done and not world.client_loading() and view_time >= float(args.get("shot-at", 8.0)) + _shot_i * float(args.get("shot-every", 0.5)):
		var path := String(args.screenshot)
		var count := int(args.get("shots", 1))
		if count > 1:
			path = path.get_basename() + "_%d.png" % _shot_i
		var img := main.get_viewport().get_texture().get_image()
		img.save_png(path)
		print("screenshot saved ", path)
		if args.has("dump-structs"):
			dump_structs()
		_shot_i += 1
		# --stats-tab=all: the next shot is of the next tab
		if String(args.get("stats-tab", "")) == "all" and world.hud:
			var tabs: Array = GameScripts.load_script(GameScripts.STATS_PANEL).TABS
			var key: String = tabs[_shot_i % tabs.size()][0]
			for sp: Variant in [world.hud.stats_panel, world.hud.over_panel.report]:
				if sp != null and is_instance_valid(sp) and sp.is_visible_in_tree():
					sp.show_tab(key)
		if _shot_i >= count:
			_shot_done = true
			if not args.has("quit-after"):
				TestRun.quit(main.get_tree())


## The demos and pokes a test or a screenshot asks for: effects, smoke,
## support, research, bot commands, a hovered or clicked spot, a blast.
func _demo_hooks() -> void:
	if args.has("fx-demo"):
		_fx_demo()
	if args.has("throw-demo"):
		_throw_demo()
	if args.has("shot-demo"):
		_shot_demo()
	if args.has("open-settings") and world.hud and world.time > 1.0 and not main.has_meta("opened"):
		main.set_meta("opened", true)
		world.hud.open_settings()
	if args.has("smoke-demo") and world.srv and world.time > 1.0 and not main.has_meta("smoked"):
		main.set_meta("smoked", true)
		var c: Vector3 = world.cam.focus_pos if world.cam else Vector3.ZERO
		world.spawn("projectile", {"ptype": "smoke", "team": 0, "pos": c + Vector3(4, 0.2, 0), "vel": Vector3.ZERO, "thrower": 0, "fuse": 0.0})
	if args.has("model-test") and world.cam and not main.has_meta("modeled"):
		main.set_meta("modeled", true)
		var x := -12.0
		for mk in String(args["model-test"]).split(","):
			var vm: Variant = GameScripts.load_script("res://scripts/game/vehicles/models/vehicle_models.gd").build(mk, 0, 7)
			world.add_child(vm.root)
			vm.root.position = world.cam.focus_pos + Vector3(x, float(args.get("model-y", 1.5)), 0)
			x += 24.0
	if args.has("demo-support") and world.srv and world.cam and world.time > float(args.get("demo-at", 2.0)) and not main.has_meta("demoed"):
		main.set_meta("demoed", true)
		var ddir := Defs.flat(world.cam.cam.global_transform.basis.x).normalized()
		world.rules.demo_support(String(args["demo-support"]), world.cam.focus_pos, ddir)
	# --research=KEY,KEY,...: those steps of the doctrine tree already done for
	# the side the player is on (Coalition for observers), and --research-q=KEY
	# under way at its first Research Post (pictures of the tree and the cards)
	if args.has("research") and world.srv and world.time > 0.5 and not main.has_meta("researched"):
		main.set_meta("researched", true)
		var rt := maxi(world.local_team, 0)
		for rk in String(args.research).split(","):
			if rk != "" and Defs.UPGRADES.has(rk):
				world.rules.apply_upgrade(rt, rk)
		if args.has("research-q"):
			for st: Variant in world.structures:
				if st.skind == "research" and st.team == rt and st.built:
					for rk in String(args["research-q"]).split(","):
						st.queue_research(world.local_peer, rk)
					break
	if args.has("bot-cmds"):
		_bot_cmds()
	if args.has("bot-defense"):
		_bot_defense()
	# --hover=squad|vehicle|enemy: the cursor rests on the nearest of the
	# player's own men (or vehicles, or the enemy's men in sight) to the middle
	# of the view (the hover cards), or with --hover-near=X,Z to that spot on
	# the ground (the selection and hover marks)
	if args.has("hover") and world.input and world.cam and world.time > 1.0:
		var hv := String(args.hover)
		var vsz2 := main.get_viewport().get_visible_rect().size
		var near := Vector3.INF
		if args.has("hover-near"):
			var hn := String(args["hover-near"]).split(",")
			near = Vector3(float(hn[0]), 0, float(hn[1]))
		var best_d := INF
		var best_p := Vector2(-1, -1)
		for e: Variant in (world.vehicles if hv == "vehicle" else world.soldiers):
			if (e.team == world.local_team) == (hv == "enemy") or not e.visible or e.gone:
				continue
			if hv != "vehicle" and (e.sid == 0 or e.life != 0):
				continue
			var hp3: Vector3 = e.position + Vector3(0, 0.9 if hv != "vehicle" else 1.2, 0)
			if world.cam.cam.is_position_behind(hp3):
				continue
			var sp: Vector2 = world.cam.cam.unproject_position(hp3)
			var d := sp.distance_to(vsz2 * Vector2(0.5, 0.45)) if near == Vector3.INF else Vector2(e.position.x - near.x, e.position.z - near.z).length()
			if d < best_d:
				best_d = d
				best_p = sp
		world.input.debug_mouse = best_p
	if args.has("cursor") and world.input:
		var cv := String(args.cursor).split(",")
		var vsz := main.get_viewport().get_visible_rect().size
		world.input.debug_mouse = Vector2(float(cv[0]) * vsz.x, float(cv[1]) * vsz.y)
		if args.has("order-mode"):
			world.input.order_mode = String(args["order-mode"])
		# --ping-wheel: hold the ping wheel open, the cursor on one of its spokes
		if args.has("ping-wheel") and not world.input.pinging:
			world.input.pinging = true
			world.input.ping_at = world.input.debug_mouse + Vector2(-48, 46)
			world.input._ping_ms = 0
		# --drag-from=x,z: an order held down at that spot and dragged out to
		# the cursor (its facing): the arrow, the ghosts, the cover they'd take
		if args.has("drag-from") and world.input.has_units():
			var df := String(args["drag-from"]).split(",")
			var dg := Vector3(float(df[0]), 0, float(df[1]))
			dg.y = world.ground_y(dg)
			world.input.rmb = true
			world.input.rmb_gp = dg
			world.input.rmb_start = world.cam.cam.unproject_position(dg)
		# --place=trench [--place-from=x,z]: preview building (a line) at the cursor
		if args.has("place") and world.input.place_kind == "" and not world.input.sel_squads.is_empty():
			world.input.start_place(String(args.place))
			if args.has("place-from"):
				var pf := String(args["place-from"]).split(",")
				world.input.place_a = GameScripts.load_script("res://scripts/game/structures/trench_net.gd").snap_pos(Vector3(float(pf[0]), 0, float(pf[1])))
				world.input.place_drag = true
	# --blast-at=x,z,size,time: a real explosion there (physics / ragdoll tests);
	# x,z of "f,dx" means dx metres beside the camera's focus, "v:kind,dx" beside
	# the first vehicle of that kind (sinking a boat on a headless host)
	if args.has("blast-at") and world.srv and not main.has_meta("blasted"):
		var ba := String(args["blast-at"]).split(",")
		if world.time >= float(ba[3]):
			main.set_meta("blasted", true)
			var bsz := float(ba[2])
			var bp := Vector3(float(ba[0]), 0.3, float(ba[1]))
			if ba[0] == "f" and world.cam:
				bp = world.cam.focus_pos + Vector3(float(ba[1]), 0.3, 0)
			elif ba[0].begins_with("v:"):
				for v: Variant in world.vehicles:
					if v.vkind == ba[0].substr(2):
						bp = Vector3(v.position.x + float(ba[1]), 0.3, v.position.z)
						break
			world.combat.explode(bp, {"dmg": 160.0 * bsz, "radius": 4.0 + bsz * 3.0, "fling": 8.0 + bsz * 4.0, "at": 300.0, "top": true, "src": null, "team": -1, "size": bsz})
	# --destroy-near=x,z,kind,time: the structure of that kind nearest x,z
	# destroyed at that time, the way enough damage destroys it (a single wall
	# knocked down, for the light probes' before-and-after)
	if args.has("destroy-near") and world.srv and not main.has_meta("destroyed_near"):
		var dn := String(args["destroy-near"]).split(",")
		if world.time >= float(dn[3]):
			main.set_meta("destroyed_near", true)
			var at := Vector3(float(dn[0]), 0, float(dn[1]))
			var best: Variant = null  # (untyped: the launch doesn't compile game classes)
			var best_d := INF
			for st: Variant in world.structures_near(at, 30.0):
				var d: float = Vector2(st.position.x - at.x, st.position.z - at.z).length()
				if not st.gone and st.skind == dn[2] and d < best_d:
					best = st
					best_d = d
			if best:
				best.take_damage(best.hp + 1.0)


## The camera put on a town, a structure or a vehicle (--focus-*).
func _focus_hooks() -> void:
	# --focus-town[=dx,dz]: the camera on the middle of town (offset in metres)
	if args.has("focus-town") and world.cam and world.time > 1.0 and not world.has_meta("town_focused") and world.town_rect.size.x > 0.0:
		var off := Vector3.ZERO
		if String(args["focus-town"]).contains(","):
			var ft := String(args["focus-town"]).split(",")
			off = Vector3(float(ft[0]), 0, float(ft[1]))
		var tc: Vector2 = world.town_rect.get_center()
		world.cam.focus(Vector3(tc.x, 0, tc.y) + off)
		world.focused = true
		if world.director:
			world.director.active = false
		world.set_meta("town_focused", true)
	# --focus-struct=kind[,n]: the camera on the nth structure of a kind (--select-struct: selected too)
	if args.has("focus-struct") and world.cam and world.time > 1.0 and not world.has_meta("struct_focused"):
		var fs := String(args["focus-struct"]).split(",")
		var want2 := int(fs[1]) if fs.size() > 1 else 0
		for st: Variant in world.structures:
			if st.skind == fs[0]:
				if want2 == 0:
					world.cam.focus(st.position)
					world.focused = true
					if world.director:
						world.director.active = false
					if args.has("select-struct") and world.input:
						world.input.sel_structure = st.eid
					break
				want2 -= 1
		world.set_meta("struct_focused", true)
	# --focus-vehicle=kind[,n]: choose a vehicle within a convoy or flotilla.
	if args.has("focus-vehicle") and world.cam and world.time > float(args.get("focus-vehicle-at", 1.0)) and not world.has_meta("veh_focused"):
		var pick := String(args["focus-vehicle"]).split(",")
		var remaining := maxi(0, int(pick[1])) if pick.size() > 1 else 0
		for v: Variant in world.vehicles:
			if v.vkind == pick[0]:
				if remaining > 0:
					remaining -= 1
					continue
				world.cam.focus(v.position)
				world.focused = true
				if world.director:
					world.director.active = false
				if args.has("vehicle-view") and world.input:
					var view := StringName(args["vehicle-view"])
					if v.camera_mounts().has(view):
						world.input.clear_selection()
						world.input.sel_vehicles.append(v.eid)
						world.cam.edge_pan = false
						world.cam.cycle_mount(view)
					else:
						push_error("Unknown camera mount for %s: %s" % [v.vkind, view])
				world.set_meta("veh_focused", true)
				break


## His hands at `time` along --pilot-track.
func _tracked_hold(time: float) -> Dictionary:
	var before := {}
	var after := {}
	for mark in String(args["pilot-track"]).split("/", false):
		var held := {}
		for part in mark.split(",", false):
			var kv := part.split(":")
			held[kv[0]] = float(kv[1]) if kv.size() > 1 else 1.0
		if float(held["at"]) <= time or before.is_empty():
			before = held
			after = held
		else:
			after = held
			break
	var u := smoothstep(float(before["at"]), maxf(float(after["at"]), float(before["at"]) + 0.01), time)
	var out := {}
	for key: String in before:
		# (a button is down from its mark until one without it)
		out[key] = lerpf(float(before[key]), float(after.get(key, 0.0)), u) if key in ["throttle", "steer", "strafe", "lift", "aim", "pitch"] else before[key]
	return out


## The dropped man's sight brought onto the nearest enemy (--pilot-aim), and
## his trigger held only while it's on him.
func _lay_on_enemy(cv: Variant) -> void:
	var on := false
	for span: String in String(args["pilot-aim"]).split("/", false):
		var ends := span.split("-")
		on = on or (world.time >= float(ends[0]) and world.time < float(ends[1]))
	if not on:
		return
	var from: Vector3 = cv.s.position + Vector3.UP * float(cv.eye_h)
	var best: Variant = null
	var nearest := 1e9
	for o: Variant in world.soldiers:
		if o.team == cv.s.team or o.life != 0 or not o.visible:
			continue
		var ahead: float = absf(wrapf(Defs.yaw_of(o.position - from) - float(cv.test_hold.get("aim", cv.s.rotation.y)), -PI, PI))
		var far: float = o.position.distance_to(from) * (1.0 + ahead * 2.0)
		if far < nearest and ahead < 1.2:
			nearest = far
			best = o
	if best == null:
		return
	var to: Vector3 = best.eye_pos() + Vector3.DOWN * 0.3 - from
	var yaw: float = Defs.yaw_of(to)
	var pitch := atan2(to.y, Vector2(to.x, to.z).length())
	var hold: Dictionary = cv.test_hold
	var k: float = 1.0 - exp(-float(args.get("pilot-swing", 7.0)) * main.get_process_delta_time())
	hold["aim"] = float(hold.get("aim", yaw)) + wrapf(yaw - float(hold.get("aim", yaw)), -PI, PI) * k
	hold["pitch"] = lerpf(float(hold.get("pitch", 0.0)), pitch, k)
	hold["laid"] = 1.0
	var off := Vector2(wrapf(yaw - float(hold.aim), -PI, PI), pitch - float(hold.pitch)).length()
	if off * to.length() > 0.35:
		hold.erase("fire")


## A new vehicle of --pilot's kind at the start of the road --pilot-road picks.
func _start_on_road() -> void:
	var tracks: Array[PackedVector3Array] = []
	for track: PackedVector3Array in world.roads[2]:
		if track.size() > 1:
			tracks.append(track)
	if tracks.is_empty():
		return
	tracks.sort_custom(func(p: PackedVector3Array, q: PackedVector3Array) -> bool: return _track_length(p) > _track_length(q))
	var road := tracks[clampi(int(args["pilot-road"]), 0, tracks.size() - 1)]
	# (roads start on the map's edge, where nothing flies)
	while road.size() > 2 and not Defs.in_map(road[0], 20.0):
		road.remove_at(0)
	world.set_meta("pilot_road", road)
	var kind := String(args.get("pilot", "humvee")).split(",")[0]
	world.spawn("vehicle", {"vkind": kind, "team": world.local_team, "owner": 0, "pos": road[0], "yaw": Defs.yaw_of(road[1] - road[0])})


func _track_length(track: PackedVector3Array) -> float:
	var sum := 0.0
	for i in range(1, track.size()):
		sum += track[i].distance_to(track[i - 1])
	return sum


## Turns the held wheel toward the road a little way ahead of `v`.
func _steer_on_road(v: Variant) -> void:
	var road: PackedVector3Array = world.get_meta("pilot_road")
	var from := 1
	var nearest := INF
	for i in range(1, road.size()):
		var d: float = Geometry3D.get_closest_point_to_segment(v.position, road[i - 1], road[i]).distance_squared_to(v.position)
		if d < nearest:
			nearest = d
			from = i
	var at := Geometry3D.get_closest_point_to_segment(v.position, road[from - 1], road[from])
	var left: float = 10.0 + absf(v.speed) * 0.7
	while from < road.size() - 1 and at.distance_to(road[from]) < left:
		left -= at.distance_to(road[from])
		at = road[from]
		from += 1
	at = at.move_toward(road[from], left)
	var off: float = wrapf(Defs.yaw_of(at - v.position) - v.rotation.y, -PI, PI)
	world.pilot.view.test_hold["steer"] = clampf(-off * 2.2, -1.0, 1.0)


## A vehicle or a man taken over by hand for a test (--pilot, --drop and
## what the dropped-in man does next).
func _pilot_hooks() -> void:
	# --pilot=kind[,n]: the player takes that vehicle's controls (--pilot-at=S,
	# default 1.5). --pilot-view=Outside|Seat|Sight|Hatch picks the view, and
	# --pilot-hold=throttle:1,steer:0.3,aim:1.2,pitch:0.1,fire,hover holds the
	# controls so (aim: the sight's bearing off the hull's, radians to the left).
	# --pilot-card puts the controls card up (the help key's).
	# --pilot-track=at:4,throttle:1,aim:0/at:6,throttle:1,steer:0.6,aim:-0.4
	# moves his hands as a take goes on: each part is where they are at that
	# time (s into the battle), eased from one to the next.
	# --pilot-road=N puts him in a new vehicle of that kind at the start of the
	# map's Nth longest road, and steers it along the road.
	if args.has("pilot-road") and not world.has_meta("pilot_road"):
		_start_on_road()
	if args.has("pilot") and world.pilot and world.time > float(args.get("pilot-at", 1.5)) and not world.has_meta("pilot_asked"):
		var seat := String(args["pilot"]).split(",")
		var skip := maxi(0, int(seat[1])) if seat.size() > 1 else 0
		for v: Variant in world.vehicles:
			if v.vkind == seat[0] and v.team == world.local_team:
				if skip > 0:
					skip -= 1
					continue
				world.pilot.request(v)
				world.set_meta("pilot_asked", true)
				break
	if world.has_meta("pilot_asked") and not world.has_meta("pilot_set") and world.pilot.vehicle != null and world.pilot.view != null:
		world.set_meta("pilot_set", true)
		if args.has("pilot-view"):
			world.pilot.view.next_view(StringName(args["pilot-view"]))
		var held := {}
		for part in String(args.get("pilot-hold", "")).split(",", false):
			var kv := part.split(":")
			held[kv[0]] = float(kv[1]) if kv.size() > 1 else 1.0
		world.pilot.view.test_hold = held
		world.pilot.view.card = args.has("pilot-card")
	if args.has("pilot-track") and world.has_meta("pilot_set") and world.pilot.view.v != null:
		world.pilot.view.test_hold = _tracked_hold(world.time)
		if world.has_meta("pilot_road"):
			_steer_on_road(world.pilot.vehicle)
	# --barracks=X,Z: into the barracks to kit out his soldier (--barracks-at=S,
	# default 1.5), who'd jump over that spot. --barracks-track=4:muzzle=1/6:grip=2/9:go
	# has him pick as a take goes on: the time, the slot and which choice (no
	# "=": only looking at it), and "go" to go in (by the door if there's one).
	if args.has("barracks") and world.hud and world.time > float(args.get("barracks-at", 1.5)):
		_kit_out()
	# --drop=X,Z: the player's commander comes down by parachute over that spot
	# (--drop-after=S, default 1.5: --drop-at is a client leaving the battle).
	# --pilot-hold holds his hands as it holds a
	# vehicle's controls (throttle, strafe, lift: 1 sprints, -0.5 crouches, -1
	# goes prone; aim: the bearing he looks along, radians to the left of up the
	# map; pitch; fire; ads: the rifle up to his eye; jump; missile: reload;
	# smoke: a grenade; light: the torch or the laser on), --pilot-view=Shoulder|Eyes picks the view and
	# --pilot-card puts the controls card up. --pilot-track moves his hands as a
	# take goes on, as it does a vehicle's; --pilot-aim=S1-S2/S3-S4 lays his
	# sight on the nearest enemy he can see between those times, as a hand on a
	# mouse would, and --pilot-swing=D is how briskly (default 7 a second).
	if args.has("drop") and world.pilot and world.time > float(args.get("drop-after", 1.5)) and not world.has_meta("drop_asked"):
		world.set_meta("drop_asked", true)
		var spot := String(args["drop"]).split(",")
		world.send_cmd({"t": "drop", "pos": Vector3(float(spot[0]), 0.0, float(spot[1]) if spot.size() > 1 else 0.0)})
	if world.has_meta("drop_asked") and not world.has_meta("drop_set") and world.pilot.cview != null and world.pilot.cview.s != null:
		world.set_meta("drop_set", true)
		if args.has("pilot-view"):
			world.pilot.cview.next_view(StringName(args["pilot-view"]))
		var hands := {}
		for part in String(args.get("pilot-hold", "")).split(",", false):
			var kv := part.split(":")
			hands[kv[0]] = float(kv[1]) if kv.size() > 1 else 1.0
		world.pilot.cview.test_hold = hands
		world.pilot.cview.card = args.has("pilot-card")
	if world.has_meta("drop_set") and world.pilot.cview != null and world.pilot.cview.s != null:
		var laid: Dictionary = world.pilot.cview.test_hold
		if args.has("pilot-track"):
			var now := _tracked_hold(world.time)
			if laid.has("laid"):  # (its own aim only till the first man's been picked)
				for key: String in ["aim", "pitch", "laid"]:
					if laid.has(key):
						now[key] = laid[key]
			world.pilot.cview.test_hold = now
		if args.has("pilot-aim"):
			_lay_on_enemy(world.pilot.cview)
	# --pilot-mark=S: at that time the player marks what he's looking at, as
	# the mark key does (on foot or at a vehicle's controls)
	if args.has("pilot-mark") and world.pilot and not world.has_meta("pilot_marked") and world.time > float(args["pilot-mark"]):
		if world.pilot.cview != null and world.pilot.cview.s != null:
			world.set_meta("pilot_marked", true)
			world.pilot.cview.mark()
		elif world.pilot.view != null and world.pilot.view.v != null:
			world.set_meta("pilot_marked", true)
			world.pilot.view.mark()
	# --drop-board=S: at that time he climbs into the vehicle beside him, as
	# the key does; --drop-leave=S: the player hands back what he has then (the
	# vehicle, or with none his commander, for the map)
	if args.has("drop-board") and world.has_meta("drop_set") and not world.has_meta("drop_boarded") and world.time > float(args["drop-board"]) and world.pilot.cview.s != null:
		var beside: Variant = world.pilot.cview.boardable()
		if beside != null:
			world.set_meta("drop_boarded", true)
			world.pilot.request(beside)
	# --drop-climb=S: at that time he climbs the tower at his feet (or comes
	# down the one he's up), as the key does
	if args.has("drop-climb") and world.has_meta("drop_set") and not world.has_meta("drop_climbed") and world.time > float(args["drop-climb"]) and world.pilot.cview.s != null:
		var tower: Node3D = world.pilot.cview.climbable()
		if tower != null:
			world.set_meta("drop_climbed", true)
			world.send_cmd({"t": "climb", "target": 0 if world.pilot.cview.up_on(tower) else tower.eid})
	if args.has("drop-leave") and world.has_meta("drop_set") and not world.has_meta("drop_left") and world.time > float(args["drop-leave"]):
		world.set_meta("drop_left", true)
		world.pilot.release()


## A test's hand in the barracks (--barracks).
func _kit_out() -> void:
	if not world.has_meta("barracks_open"):
		world.set_meta("barracks_open", 0)
		var over := String(args["barracks"]).split(",")
		world.hud.open_barracks(Vector3(float(over[0]), 0.0, float(over[1]) if over.size() > 1 else 0.0))
	var done: int = world.get_meta("barracks_open")
	var steps := String(args.get("barracks-track", "")).split("/", false)
	if done >= steps.size() or world.hud.barracks == null:
		return
	var step := steps[done].split(":")
	if world.time < float(step[0]):
		return
	world.set_meta("barracks_open", done + 1)
	var said := step[1].split("=")
	if said[0] == "go":
		world.set_meta("drop_asked", true)  # (and --pilot-track and the rest have him from there)
		world.hud.barracks.go_in(world.hud.barracks.door() != null)
		return
	world.hud.barracks.choose_named(said[0])
	if said.size() > 1:
		world.hud.barracks.choose(int(said[1]))


## The view and the commander's hand set up for a test: decor in focus, the
## manual, test fire, a pan or a follow, a selection, the HUD hidden.
func _view_hooks() -> void:
	# --focus-decor=kind[,n]: the camera on the nth piece of street furniture of a kind
	if args.has("focus-decor") and world.cam and world.time > 1.0 and not world.has_meta("decor_focused") and not world.decor.is_empty():
		var fd := String(args["focus-decor"]).split(",")
		var want := int(fd[1]) if fd.size() > 1 else 0
		for e: Variant in world.decor:
			if String(e[0]) == fd[0]:
				if want == 0:
					world.cam.focus(e[1])
					world.focused = true
					if world.director:
						world.director.active = false
					break
				want -= 1
		world.set_meta("decor_focused", true)
	# --manual=category[,entry[,side]] in a battle: the field manual open on that page
	if args.has("manual") and world.hud and world.time > 1.0 and not main.has_meta("manual_open_battle"):
		main.set_meta("manual_open_battle", true)
		var mq := String(args["manual"]).split(",")
		world.hud.open_manual(mq[0], mq[1] if mq.size() > 1 else "", int(mq[2]) if mq.size() > 2 else -1)
	# --test-fire: every armed man (and every gunner on a gun) fires straight
	# ahead a few times a second through the real firing path (muzzle tests);
	# --test-fire=ground puts the rounds into the ground 25 m out (impacts);
	# --test-fire-every=0.3 fires that often instead
	if args.has("test-fire") and world.srv and world.time > 2.0 and world.time >= _tf_t:
		_tf_t = world.time + float(args.get("test-fire-every", 0.09))
		var tf_drop := 2.4 if String(args["test-fire"]) == "ground" else 0.0
		for s: Variant in world.soldiers:
			if s.life != s.Life.ALIVE or s.cur_weapon().is_empty():
				continue
			s.mag = maxi(s.mag, 5)
			s._shoot(s.eye_pos() + Defs.dir_of(s.rotation.y) * 40.0 + Vector3(0, -tf_drop, 0), null, false, false)
		for v: Variant in world.vehicles:
			var vmg: String = v.vdef.get("mg", "")
			if v.gone or vmg == "":
				continue
			var vd := Defs.dir_of(v.rotation.y + v.turret_yaw)
			world.combat.fire_bullet(v, v.turret_pos() + vd * 1.5, v.turret_pos() + vd * 40.0, null, Defs.WEAPONS[vmg], 1.0)
	# --pan=vx,vz: drift the camera (metres per second) - shimmer tests
	if args.has("pan") and world.cam and world.time > 1.5:
		var pv := String(args["pan"]).split(",")
		world.cam.focus(world.cam.focus_pos + Vector3(float(pv[0]), 0, float(pv[1])) * main.get_process_delta_time())
	# --follow=team[,n]: keep the camera on that side's nth infantry squad (tactics review)
	if args.has("follow") and world.cam and world.time > 0.5:
		var fw := String(args["follow"]).split(",")
		var want3 := int(fw[1]) if fw.size() > 1 else 0
		var sids: Array = world.squads.keys()
		sids.sort()
		for sid: Variant in sids:
			var sq: Variant = world.squads[sid]
			if sq.team != int(fw[0]) or sq.members.is_empty():
				continue
			if want3 > 0:
				want3 -= 1
				continue
			var c := Vector3.ZERO
			var n := 0
			for m: Variant in sq.members:
				if is_instance_valid(m) and m.life == m.Life.ALIVE:
					c += m.position
					n += 1
			if n > 0:
				world.cam.focus(world.cam.focus_pos.lerp(c / n, 0.08) if world.time > 1.0 else c / n)
				world.focused = true
				if world.director:
					world.director.active = false
			break
	# --focus-fob=team: keep the camera on that side's first FOB (base screenshots)
	if args.has("focus-fob") and world.cam and world.time > 1.0 and not world.has_meta("fob_focused"):
		for st: Variant in world.structures:
			if st.skind == "fob" and st.team == int(args["focus-fob"]):
				world.cam.focus(st.position + Vector3(0, 0, -8.0 if st.team == 0 else 8.0))
				world.focused = true
				if world.director:
					world.director.active = false
				world.set_meta("fob_focused", true)
				break
	# --select-first: just the first of your squads (squad card tests); --tactical: the map view
	# (--select-first=veh: your first vehicle, veh1 the second; --standing=roe:2,stance:1 then gives
	# what's selected those standing orders: command card shots)
	if args.has("select-first") and world.input and world.time > 1.0 and world.input.sel_squads.is_empty() and world.input.sel_vehicles.is_empty():
		if String(args["select-first"]).begins_with("veh"):
			var skip := int(String(args["select-first"]).trim_prefix("veh"))  # (veh1: the second)
			for v: Variant in world.vehicles:
				if v.owner_peer == world.local_peer and not v.gone:
					skip -= 1
					if skip < 0:
						world.input.sel_vehicles.append(v.eid)
						break
		else:
			for s: Variant in world.soldiers:
				if s.owner_peer == world.local_peer and s.sid != 0:
					world.input.sel_squads.append(s.sid)
					break
		if args.has("standing") and world.input.has_units():
			for kv in String(args["standing"]).split(","):
				world.input.set_standing(kv.get_slice(":", 0), int(kv.get_slice(":", 1)))
	if args.has("nohud") and world.hud and world.hud.root.visible:
		world.hud.root.visible = false
	if args.has("nohud") and world.has_node(^"MissionScene"):
		(world.get_node(^"MissionScene") as CanvasLayer).visible = false  # (a mission's scenes, without their bars and words)
	# (and the instruments of a vehicle or a commander on foot in the player's hands)
	if args.has("nohud") and world.pilot:
		if world.pilot.view != null and world.pilot.view.hud != null and world.pilot.view.hud.visible:
			world.pilot.view.hud.visible = false
		if world.pilot.cview != null and world.pilot.cview.hud != null and world.pilot.cview.hud.visible:
			world.pilot.cview.hud.visible = false


## The GPU benchmark and photo mode's shots (--gpu-bench, --photo-at).
func _photo_hooks(view_time: float) -> void:
	# --gpu-bench[=out.json]: what each graphics setting costs the graphics card,
	# measured on the battle held still --gpu-bench-at seconds in (scripts/test/gpu_bench.gd)
	if args.has("gpu-bench") and not main.has_meta("gpu_bench") and not world.client_loading() and view_time >= float(args.get("gpu-bench-at", 8.0)):
		main.set_meta("gpu_bench", true)
		var gb: Node = (load("res://scripts/test/gpu_bench.gd") as Script).new()
		gb.set("world", world)
		gb.set("out", "" if String(args["gpu-bench"]) == "1" else String(args["gpu-bench"]))
		gb.set("frames", maxi(2, int(args.get("gpu-bench-frames", 20))))
		gb.set("cycles", maxi(1, int(args.get("gpu-bench-cycles", 10))))
		if args.has("gpu-bench-only"):
			gb.set("only", String(args["gpu-bench-only"]).split(",", false))
		main.add_child(gb)
	# --photo-at=S: photo mode opens S seconds into the battle, its values set from
	# --photo=key:value,... (fov:30,mood:dusk,blur:0.6,pos:x:y:z,yaw:deg,pitch:deg). The battle
	# is held from then on, so the rest counts real seconds: after --photo-wait (3)
	# --photo-shot=PATH saves the screen as it is (the panel and all) and --photo-capture
	# takes a picture; --photo-quit ends the run once they're done.
	if args.has("photo-at") and world.get("photo") and not main.has_meta("photo_on") and not world.client_loading() and view_time >= float(args["photo-at"]):
		main.set_meta("photo_on", Time.get_ticks_msec())
		if world.photo.enter():
			for kv in String(args.get("photo", "")).split(",", false):
				var pv := kv.split(":", true, 1)
				if pv.size() == 2 and pv[0] == "pos":
					var xyz := pv[1].split(":")
					world.photo.pos = Vector3(float(xyz[0]), float(xyz[1]), float(xyz[2]))
				elif pv.size() == 2 and pv[0] in ["yaw", "pitch"]:
					world.photo.set(pv[0], deg_to_rad(float(pv[1])))
				elif pv.size() == 2 and pv[0] == "aim":
					# aim:D:H - D metres back from where the view was looking, H over the ground, looking at it
					var dh := pv[1].split(":")
					var at: Vector3 = world.cam.focus_pos
					at.y = world.ground_y(at) + 1.5
					var from: Vector3 = at + Vector3(sin(world.cam.yaw), 0.0, cos(world.cam.yaw)) * float(dh[0])
					from.y = world.ground_y(from) + float(dh[1])
					var look: Vector3 = (at - from).normalized()
					world.photo.pos = from
					world.photo.yaw = atan2(-look.x, -look.z)
					world.photo.pitch = asin(look.y)
					world.photo.set_value("focus", from.distance_to(at))
				elif pv.size() == 2:
					world.photo.set_value(pv[0], pv[1])
			world.photo.captured.connect(func(path: String, where: String) -> void:
				print("PHOTO saved %s %s (%s)" % [path, str(world.photo.last_size), where])
				main.set_meta("photo_saved", true))
			print("PHOTO open t=%.2f held=%s pos:%.1f:%.1f:%.1f,yaw:%.1f,pitch:%.1f" % [world.time, world.photo.held, world.photo.pos.x, world.photo.pos.y,
				world.photo.pos.z, rad_to_deg(world.photo.yaw), rad_to_deg(world.photo.pitch)])
		else:
			print("PHOTO couldn't open photo mode")
	# --photo-nopanel: the screen without photo mode's panel (a clean frame, as F2 gives)
	if main.has_meta("photo_on") and args.has("photo-nopanel") and world.photo.panel and world.photo.panel.visible:
		world.photo.panel.visible = false
	if main.has_meta("photo_on") and not main.has_meta("photo_done") and Time.get_ticks_msec() - int(main.get_meta("photo_on")) >= float(args.get("photo-wait", 3.0)) * 1000.0:
		main.set_meta("photo_done", true)
		print("PHOTO t=%.2f time_scale=%.2f" % [world.time, Engine.time_scale])
		if args.has("photo-shot"):
			main.get_viewport().get_texture().get_image().save_png(String(args["photo-shot"]))
			print("PHOTO screen saved ", args["photo-shot"])
		if args.has("photo-capture"):
			world.photo.capture()
		else:
			main.set_meta("photo_saved", true)
	if args.has("photo-quit") and main.has_meta("photo_saved"):
		TestRun.quit(main.get_tree())


## The HUD's panels and the battle's end as a test asks for them: the
## tactical map, panels, god mode, delegation, reports, the stats tabs.
func _hud_hooks() -> void:
	if args.has("tactical") and world.hud and not world.hud.tactical and not main.has_meta("tac"):
		main.set_meta("tac", true)
		world.hud.toggle_tactical()
	# --coop-watch[=N]: watch the Nth --coop-demo commander's view live
	if args.has("coop-watch") and world.cam and world.time > 1.0 and not main.has_meta("coop_watched"):
		var wid := 9001 + int(args["coop-watch"])
		if world.coop.peers.has(wid):
			main.set_meta("coop_watched", true)
			world.cam.toggle_shadow(wid)
	# --hud-panel=settings|help|menu|log|over: open one of the battle's panels (layout
	# checks; "over" is the end of the battle, won by your side)
	if args.has("hud-panel") and world.hud and world.time > 1.0 and not main.has_meta("hud_panel"):
		main.set_meta("hud_panel", true)
		match String(args["hud-panel"]):
			"over":
				world.hud.show_game_over(maxi(world.local_team, 0))
			"doctrine":
				world.hud.toggle_doctrine()
			"menu":
				world.hud.toggle_menu()
			"log":
				world.hud.log_panel.show()
			"help":
				world.hud.open_help()
			"settings":
				world.hud.open_settings()._show_tab(String(args.get("settings-tab", "interface")))
	if args.has("select-all") and world.input and world.time > float(args.get("shot-at", 8.0)) - 1.5 and world.input.sel_squads.is_empty():
		for s: Variant in world.soldiers:
			if s.owner_peer == world.local_peer and s.sid != 0 and not s.sid in world.input.sel_squads:
				world.input.sel_squads.append(s.sid)
		for v: Variant in world.vehicles:
			if v.owner_peer == world.local_peer and not v.eid in world.input.sel_vehicles:
				world.input.sel_vehicles.append(v.eid)
	# --god=KIND:KEY (squad:fighter_cell): god mode open, that unit picked, one
	# put down and the cursor moved on, a second in (for a picture of the editor)
	if args.has("god") and world.get("god") != null and world.time > 1.0 and not world.client_loading() and not _god_opened:
		_god_opened = true
		var g: Node = world.god
		var pick := String(args["god"]).split(":")
		if String(g.enter()) == "" and pick.size() == 2:
			g.set_team(1 if g.catalog(1, pick[0]).has(pick[1]) else 0)
			g.set_cat(pick[0])
			g.pick(pick[1])
			# (and one put down left of the centre, as a click there would; a
			# wall or a trench dragged out from there instead)
			g.turn(PI * 0.25)
			if g.lays_lines():
				# (once the camera has settled, so the line starts on the screen)
				main.get_tree().create_timer(3.0).timeout.connect(func() -> void: g.begin_line(main.get_viewport().get_visible_rect().size * Vector2(0.3, 0.55)))
			else:
				g.place_at(main.get_viewport().get_visible_rect().size * Vector2(0.3, 0.55))
			# (and the cursor right of the centre: the next one's ghost and card there)
			Input.warp_mouse(main.get_viewport().get_visible_rect().size * Vector2(0.5, 0.5))
			g.test_mouse = main.get_viewport().get_visible_rect().size * Vector2(0.5, 0.5)
	# --select-near=X,Z;X,Z...: the player's squad or vehicle nearest each spot
	# (one of each kind within 6 m of it), once, a second in
	if args.has("select-near") and world.input and world.time > 1.0 and not _selected_near:
		_selected_near = true
		for spot in String(args["select-near"]).split(";"):
			var sc := String(spot).split(",")
			var at := Vector2(float(sc[0]), float(sc[1]))
			for s: Variant in world.soldiers:
				if s.owner_peer == world.local_peer and s.sid != 0 and Vector2(s.position.x, s.position.z).distance_to(at) < 6.0 and not s.sid in world.input.sel_squads:
					world.input.sel_squads.append(s.sid)
					break
			for v: Variant in world.vehicles:
				if v.owner_peer == world.local_peer and Vector2(v.position.x, v.position.z).distance_to(at) < 6.0 and not v.eid in world.input.sel_vehicles:
					world.input.sel_vehicles.append(v.eid)
					break
	# --delegate=KIND,X,Z[,FX,FZ] or KIND,here (at --delegate-at=SECONDS, 2 by default): hand
	# all your squads and vehicles to the XO with that intent, the way the
	# Delegate page does (command-by-intent shots); --card-page=intent opens
	# that page of the orders
	if args.has("delegate") and world.time >= float(args.get("delegate-at", 2.0)) and not main.has_meta("delegated"):
		main.set_meta("delegated", true)
		var dp := String(args["delegate"]).split(",")
		var dsq := []
		var dvs := []
		var here := Vector3.ZERO
		for s: Variant in world.soldiers:
			if s.owner_peer == world.local_peer and s.sid != 0 and not s.sid in dsq:
				dsq.append(s.sid)
				here = s.position
		for v: Variant in world.vehicles:
			if v.owner_peer == world.local_peer and not v.is_auto():
				dvs.append(v.eid)
		var dface := Vector3(float(dp[3]), 0, float(dp[4])) if dp.size() > 4 else Vector3.ZERO
		var dpos := here if dp.size() < 3 else Vector3(float(dp[1]), 0, float(dp[2]))
		print("DELEGATE %s %d squads %d vehicles at %s" % [dp[0], dsq.size(), dvs.size(), dpos])
		world.send_cmd({"t": "delegate", "intent": dp[0], "squads": dsq, "vehicles": dvs, "pos": dpos, "face": dface})
	if args.has("card-page") and world.hud and world.time > float(args.get("shot-at", 8.0)) - 1.0 and not main.has_meta("card_page"):
		main.set_meta("card_page", true)
		world.hud.card_page = String(args["card-page"])
	# --report-at=SECONDS: ask the host for the battle statistics then (a client's view of them)
	if args.has("report-at") and not main.has_meta("report_asked") and world.time >= float(args["report-at"]):
		main.set_meta("report_asked", true)
		world.request_report()
	# --end-at=SECONDS: call the battle there (for the side ahead on what it has
	# destroyed), back at normal speed; --stats-tab=summary|commanders|units|timeline opens the
	# battle statistics a second before the screenshot (after-action report tests)
	if args.has("end-at") and world.srv and world.winner < 0 and world.time >= float(args["end-at"]):
		var sd: Array = world.battle.sides
		world.declare_winner(0 if float(sd[0].val_killed) >= float(sd[1].val_killed) else 1)
		Engine.time_scale = 1.0  # the end screens run in real time: shoot them at a real pace
	if args.has("stats-tab") and world.hud and world.winner < 0 and not main.has_meta("stats_open") and world.time > float(args.get("shot-at", 8.0)) - 1.0:
		main.set_meta("stats_open", true)
		world.hud.open_stats(String(args["stats-tab"]))
	if args.has("stats-tab") and world.hud and world.winner >= 0 and not main.has_meta("aar_tab") and world.hud.over_panel.report != null:
		main.set_meta("aar_tab", true)
		world.hud.over_panel.report.show_tab(String(args["stats-tab"]))
