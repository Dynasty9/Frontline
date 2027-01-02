class_name TestScenarios
extends RefCounted

## Small hand-built test setups that automated checks load by name
## (--scenario=NAME, or a test port's load with "scenario"): one function per
## scenario, each laid out on the plain field MapGen leaves for them, between
## the two sides' depots and starting FOBs.

var gen: MapGen
var world: World
var r: Rules
var d0: Structure  # each side's depot (0: Coalition, south; 1: Rebels, north)
var d1: Structure
var f0: Structure  # each side's starting FOB
var f1: Structure
var a := -1  # the owner of side 0's men: 1 (you) in a game played from the menu, else the AI
var b := -2  # the owner of side 1's men


func _init(g: MapGen) -> void:
	gen = g
	world = g.world


## Lays out the scenario SNAME: the depots and FOBs every scenario has, then its own setup.
func lay_out(sname: String) -> void:
	r = world.rules
	d0 = gen._spawn("depot", Vector3(0, 0, 116), 0.0, 0)
	d1 = gen._spawn("depot", Vector3(0, 0, -116), PI, 1)
	r.depots = [d0, d1]
	f0 = gen._spawn("fob", Vector3(60, 0, 95), 0.0, 0, {"sname": r.next_fob_name(0), "supply": 2000.0})
	f1 = gen._spawn("fob", Vector3(60, 0, -95), PI, 1, {"sname": r.next_fob_name(1), "supply": 2000.0})
	r.register_start_fob(f0)
	r.register_start_fob(f1)
	var played: bool = world.settings.get("scenario_player", false)
	var rebel: bool = played and int((Net.players.get(1, {}) as Dictionary).get("team", 0)) == 1  # (--team=1)
	a = 1 if played and not rebel else -1
	b = 1 if rebel else -2
	match sname:
		"motion":
			_motion()
		"stress":
			_stress()
		"air":
			_air()
		"airdef":
			_airdef()
		"support":
			_support()
		"nuke":
			_nuke()
		"recon":
			_recon()
		"paradrop":
			_paradrop()
		"marks":
			_marks()
		"showroom":
			_showroom()
		"wrecks":
			_wrecks()
		"works":
			_works()
		"cache":
			_cache()
		"guns":
			_guns()
		"drone":
			_drone()
		"cover":
			_cover()
		"tank":
			_tank()
		"modern_armour":
			_modern_armour()
		"convoy":
			_convoy()
		"mounted":
			_mounted()
		"defense":
			_defense()
		"trenches":
			_trenches()
		"attack":
			_attack()
		"mgsection":
			_mgsection()
		"snipers":
			_snipers()
		"solo":
			_solo()
		"gunnery":
			_gunnery()
		"mgfire":
			_mgfire()
		"lineup":
			_lineup()
		"poses":
			_poses()
		"roster":
			_roster()
		"alley":
			_alley()
		"lean":
			_lean()
		"heli":
			_heli()
		"tunnel":
			_tunnel()
		"grenade":
			_grenade()
		"sling":
			_sling()
		"fastrope":
			_fastrope()
		"bridges":
			_bridges()
		"bridge_down":
			_bridge_down()
		"bridge_blow":
			_bridge_blow()
		"bridge_seize":
			_bridge_seize()
		"stone_ford":
			_stone_ford()
		"bridge_ai":
			_bridge_ai()
		"bridge_cross":
			_bridge_cross()
		"naval":
			_naval()
		"fleet":
			_fleet()
		"navy":
			_navy()
		"tactics":
			_tactics()
		"town":
			_town()
		"flares":
			_flares()
		"fire":
			_fire()
		"burn":
			_burn()
		"strikes":
			_strikes()
		"shelling":
			_shelling()
		"underfire":
			_underfire()
		"smoke":
			_smoke()
		"breach":
			_breach()
		"towers":
			_towers()
		"church":
			_church()
		"storeys":
			_storeys()
		"hidden":
			_hidden()
		"gdrill":
			_gdrill()
		"aps":
			_aps()
		"firemission":
			_firemission()
		"cram":
			_cram()
		_:
			push_error("Unknown scenario: %s" % sname)
	r.rebuild_network(0)
	r.rebuild_network(1)


## Repeatable combat close enough to inspect skins, rifle sockets and hits.
func _motion() -> void:
	gen._spawn("tall_wall", Vector3(-4, 0, -3), 0.0, -1, {"size": Vector3(3, 2.4, 0.45)})
	gen._spawn("low_wall", Vector3(3, 0, -7), 0.0, -1, {"size": Vector3(4, 0.8, 0.5)})
	gen._spawn("crates", Vector3(-7, 0, -6), 0.25, -1)
	gen._house(Vector3(11, 0, -15), 7.0, 6.0, 0.0, 1.0, false, 0.0)
	var friendly := r.spawn_squad("rifle_squad", 0, a, Vector3(0, 0, 5), Vector3(0, 0, -3))
	var enemy := r.spawn_squad("fighter_cell", 1, b, Vector3(0, 0, -22), Vector3(0, 0, -10))
	var armour: Vehicle = world.spawn("vehicle", {"vkind": "tank", "team": 0, "owner": a, "pos": Vector3(8, 0, 5), "yaw": 0.0})
	armour.order_stop()
	var motion_camera: Node3D = null
	if "--motion-camera" in OS.get_cmdline_user_args():
		motion_camera = load("res://tests/mocap/combat_camera.gd").new()
		world.add_child(motion_camera)
		motion_camera.setup(friendly, armour)
	world.timer(10.0, true, true).timeout.connect(func() -> void:
		if is_instance_valid(armour) and is_instance_valid(enemy) and not enemy.members.is_empty():
			armour.take_damage(140.0, enemy.members[0])
			world.fx_event([Fx.EXPLODE, armour.position + Vector3(0,1,-2), 0.35]))
	world.timer(22.0, true, true).timeout.connect(func() -> void:
		if is_instance_valid(armour):
			armour.take_damage(2000.0, null))
	world.timer(2.0, true, true).timeout.connect(func() -> void:
		if not is_instance_valid(friendly): return
		for man in friendly.alive_members():
			if man.utype == "rifleman":
				if is_instance_valid(motion_camera): motion_camera.subject = man
				man.mag = 0
				man._start_reload()
				world.stat("motion_demo_reload")
				break)
	world.timer(8.0, true, true).timeout.connect(func() -> void:
		if not is_instance_valid(friendly): return
		for man in friendly.alive_members():
			if man.utype == "rifleman":
				if is_instance_valid(motion_camera): motion_camera.subject = man
				man.take_damage(18.0, null, Vector3.RIGHT, "bullet")
				world.stat("motion_demo_hit")
				break)
	world.timer(17.0, true, true).timeout.connect(func() -> void:
		if not is_instance_valid(friendly): return
		for man in friendly.alive_members():
			if man.utype == "rifleman":
				if is_instance_valid(motion_camera): motion_camera.subject = man
				world.fx_event([Fx.EXPLODE, man.position + Vector3(0,0,-1), 1.0])
				man.take_damage(300.0, null, Vector3.BACK, "explosion")
				world.stat("motion_demo_blast")
				break)


func _stress() -> void:
	StressBattle.populate(world)


func _air() -> void:
	gen._spawn("helipad", Vector3(0, 0, 60), 0.0, 0)
	var gs: Vehicle = world.spawn("vehicle", {"vkind": "gunship", "team": 0, "owner": a, "pos": Vector3(0, 20, 50), "yaw": 0.0})
	gs.order_move(Vector3(0, 0, -20))
	world.spawn("vehicle", {"vkind": "humvee", "team": 0, "owner": a, "pos": Vector3(12, 0, 20), "yaw": 0.0}).order_move(Vector3(12, 0, -10))
	world.spawn("vehicle", {"vkind": "aa_tech", "team": 1, "owner": b, "pos": Vector3(-20, 0, -60), "yaw": PI}).order_move(Vector3(-15, 0, -45))
	world.spawn("vehicle", {"vkind": "technical", "team": 1, "owner": b, "pos": Vector3(20, 0, -55), "yaw": PI}).order_stop()
	for i in 2:
		r.spawn_squad("fighter_cell", 1, b, Vector3(-10 + i * 20, 0, -40))


## air defence, both ways. North: a Rebel S-750 Rhea back from the line
## and two Igla teams forward of it, under a Coalition Blackfoot (which
## has flares) and an AC-130. South-east: a Coalition Defender and an AA
## team under a Kajman and a Xi'an. Out west, beyond either radar: an
## AA team by itself and an Orca, which has no flares, flying over it.
## FL_DEBUG_AA=1 prints each launch, decoy and hit.
func _airdef() -> void:
	world.spawn("vehicle", {"vkind": "tempest_sam", "team": 1, "owner": b, "pos": Vector3(0, 0, -240), "yaw": PI}).order_stop()
	for x: float in [-25.0, 25.0]:
		r.spawn_squad("igla_team", 1, b, Vector3(x, 0, -40))
	var bf: Vehicle = world.spawn("vehicle", {"vkind": "blackfoot", "team": 0, "owner": a, "pos": Vector3(0, 20, 110), "yaw": 0.0})
	r.spawn_squad("aa_team", 0, a, Vector3(-350, 0, 60))
	var oc: Vehicle = world.spawn("vehicle", {"vkind": "orca", "team": 1, "owner": b, "pos": Vector3(-350, 20, -110), "yaw": PI})
	world.spawn("vehicle", {"vkind": "hemtt_sam", "team": 0, "owner": a, "pos": Vector3(300, 0, 230), "yaw": 0.0}).order_stop()
	r.spawn_squad("aa_team", 0, a, Vector3(280, 0, 120))
	var kj: Vehicle = world.spawn("vehicle", {"vkind": "kajman", "team": 1, "owner": b, "pos": Vector3(280, 20, -40), "yaw": PI})
	r.support_ready = [{"ac130": 0.0}, {"xian": 0.0}]
	if not world.settings.get("static", false):
		bf.order_move(Vector3(0, 0, -20))
		oc.order_move(Vector3(-350, 0, 150))
		kj.order_move(Vector3(280, 0, 100))
		r.call_support(-1, 0, "ac130", Vector3(0, 0, -150))
		r.call_support(-2, 1, "xian", Vector3(290, 0, 170))


func _support() -> void:
	for i in 3:
		r.spawn_squad("fighter_cell", 1, b, Vector3(-12 + i * 12, 0, -30))
	r.spawn_squad("rifle_squad", 0, a, Vector3(0, 0, 40))
	r.support_ready = [{"airstrike": 0.0, "a10": 0.0, "wipeout": 0.0, "ac130": 0.0, "blackfish": 0.0, "artillery": 0.0}, {"barrage": 0.0, "mortars": 0.0}]
	r.call_support(-1, 0, "airstrike", Vector3(0, 0, -30))
	r.call_support(-2, 1, "barrage", Vector3(30, 0, 30))


## a tactical nuclear strike (Nuke): three Rebel cells, a technical and
## a machine-gun nest round the spot; a Coalition squad caught inside
## the warning ring (it has to run for it) and another watching from
## well outside. The strike is called at once and bursts ten
## seconds later; the fallout lingers. (static: nothing is called in.)
func _nuke() -> void:
	for i in 3:
		r.spawn_squad("fighter_cell", 1, b, Vector3(-18 + i * 18, 0, -40))
	world.spawn("vehicle", {"vkind": "technical", "team": 1, "owner": b, "pos": Vector3(12, 0, -58), "yaw": PI}).order_stop()
	gen._spawn("mg_nest", Vector3(-10, 0, -22), PI, 1, {"built": true})
	r.spawn_squad("rifle_squad", 0, a, Vector3(30, 0, 30)).order_defend(Vector3(30, 0, 30), Vector3(0, 0, -1))
	r.spawn_squad("rifle_squad", 0, a, Vector3(-20, 0, 180)).order_defend(Vector3(-20, 0, 180), Vector3(0, 0, -1))
	# and a hamlet round the spot to show what it does: houses, parked
	# cars, a few vehicles and the trees about them, the near ones inside
	# the blast ring (flattened, thrown, burning), the far ones outside
	var gz := Vector3(0, 0, -40)
	for i in 8:
		var ha := TAU * (float(i) + 0.35) / 8.0
		gen._house(gz + Vector3(cos(ha), 0, sin(ha)) * (50.0 if i % 2 == 0 else 64.0), 8.0, 6.0, 0.0, 1.0 if sin(ha) < 0.0 else -1.0, false, 0.0)
	for i in 5:
		var ha := TAU * (float(i) + 0.1) / 5.0
		gen._house(gz + Vector3(cos(ha), 0, sin(ha)) * 112.0, 8.0, 6.0, 0.0, 1.0, false, 0.0)
	for i in 10:
		var ca := TAU * (float(i) + 0.8) / 10.0
		gen._spawn("car", gz + Vector3(cos(ca), 0, sin(ca)) * (36.0 + 7.0 * float(i % 4)), ca + 0.4 * float(i % 3), -1, {"variant": i % 4})
	for i in 26:
		var ta := TAU * (float(i) * 0.618)
		gen._spawn("tree", gz + Vector3(cos(ta), 0, sin(ta)) * (42.0 + float(i) * 4.0), float(i) * 1.3, -1)
	for vp: Array in [["humvee", Vector3(-44, 0, -12)], ["humvee", Vector3(40, 0, -70)], ["tank", Vector3(-30, 0, -95)]]:
		world.spawn("vehicle", {"vkind": vp[0], "team": 1, "owner": b, "pos": vp[1], "yaw": 0.7}).order_stop()
	r.upgrades[0]["c_nuke"] = true
	if not world.settings.get("static", false):
		r.call_support(-1, 0, "nuke", Vector3(0, 0, -40))


## getting eyes on: a Coalition squad at a manned watchtower, three
## Rebel cells out beyond its sight (the west one inside the tower's
## reach only with a lookout up it), a recon pass across them, and a
## Rebel spotter plane and drone over the Coalition; FL_DEBUG_VISION=1
## prints what each side sees as it goes
func _recon() -> void:
	gen._spawn("watchtower", Vector3(-40, 0, 64), 0.0, 0, {"built": true})
	r.spawn_squad("rifle_squad", 0, a, Vector3(-36, 0, 60))
	r.spawn_squad("rifle_squad", 0, a, Vector3(10, 0, 70))
	for p: Vector3 in [Vector3(-60, 0, -40), Vector3(0, 0, -50), Vector3(60, 0, -40)]:
		r.spawn_squad("fighter_cell", 1, b, p)
	world.spawn("vehicle", {"vkind": "technical", "team": 1, "owner": b, "pos": Vector3(30, 0, -70), "yaw": PI}).order_stop()
	r.support_ready = [{"gryphon_recon": 0.0, "greyhawk_watch": 0.0}, {"caesar_spotter": 0.0, "fenghuang_watch": 0.0}]
	r.call_support(-1, 0, "gryphon_recon", Vector3(0, 0, -45), Vector3(1, 0, 0))
	r.call_support(-2, 1, "fenghuang_watch", Vector3(0, 0, 60))
	r.call_support(-2, 1, "caesar_spotter", Vector3(0, 0, 40))


## airborne drops (Paradrop). A Blackfish runs in from the west and an
## Airborne Section jumps onto the field between a farmhouse and a wood:
## six canopies coming down on the wind, and a Rebel cell coming across
## the fields for them once they're seen. From the east a Xi'an brings
## a Desant Cell in over a Cheetah, which shoots it down with its men
## still aboard. With --static nothing is called in and nobody moves
## (tests/paradrop.test.mjs calls its own drops).
func _paradrop() -> void:
	gen._house(MapGen.PARA_HOUSE, 9.0, 7.0, 0.0, 1.0, false, 0.0)
	gen._woods(Vector3(64, 0, -74), 12)
	var cell := r.spawn_squad("fighter_cell", 1, b, Vector3(-30, 0, -150))
	world.spawn("vehicle", {"vkind": "cheetah", "team": 0, "owner": a, "pos": Vector3(190, 0, 80), "yaw": 0.0}).order_stop()
	r.support_ready = [{"blackfish_drop": 0.0}, {"xian_drop": 0.0}]
	if not world.settings.get("static", false):
		r.call_support(a, 0, "blackfish_drop", Vector3(-30, 0, -30), Vector3(1, 0, 0))
		r.call_support(b, 1, "xian_drop", Vector3(40, 0, 80), Vector3(-1, 0, 0))
		world.timer(16.0, true, true).timeout.connect(func() -> void:
			if is_instance_valid(world) and world.winner < 0:
				world.execute_cmd(b, {"t": "assault", "squads": [cell.sid], "pos": Vector3(-30, 0, -40), "face": Vector3(0, 0, 1)}))


## the stage for the selection and hover marks (UnitMarks): two rifle
## squads and an MG team out in the open, an IFV and a tank beside
## them, a third squad behind a house, and a Rebel cell in sight
## across the field. Everyone holds his fire and stays put, so a
## picture taken with --select-all or --hover keeps.
func _marks() -> void:
	gen._house(Vector3(26, 0, -6), 8.0, 6.0, 0.0, 1.0, false, 0.0)
	var held: Array[Squad] = []
	held.append(r.spawn_squad("rifle_squad", 0, a, Vector3(-14, 0, 4)))
	held.append(r.spawn_squad("rifle_squad", 0, a, Vector3(4, 0, 6)))
	held.append(r.spawn_squad("mg_team", 0, a, Vector3(-4, 0, 14)))
	held.append(r.spawn_squad("rifle_squad", 0, a, Vector3(26, 0, -16)))
	held.append(r.spawn_squad("fighter_cell", 1, b, Vector3(-2, 0, -40)))
	for sq in held:
		for m: Soldier in sq.members:
			m.roe = Soldier.Roe.HOLD
		sq.order_stop()
	for vk: Variant in [["ifv", Vector3(-16, 0, -10)], ["tank", Vector3(14, 0, -2)]]:
		var mv: Vehicle = world.spawn("vehicle", {"vkind": vk[0], "team": 0, "owner": a, "pos": vk[1], "yaw": 0.3})
		mv.roe = Soldier.Roe.HOLD
		mv.order_stop()


func _showroom() -> void:
	var kinds := ["tank", "old_tank", "technical", "truck"]
	for i in kinds.size():
		var v: Vehicle = world.spawn("vehicle", {"vkind": kinds[i], "team": 0, "owner": a, "pos": Vector3(-14 + i * 9.0, 0, 0), "yaw": 0.4})
		v.order_stop()
	gen._spawn("barracks", Vector3(-20, 0, -22), 0.0, 0)
	gen._spawn("research", Vector3(-38, 0, -22), 0.0, 0)
	gen._spawn("fob", Vector3(42, 0, -34), 0.0, 0, {"sname": "Showroom"})
	gen._spawn("factory", Vector3(0, 0, -24), 0.0, 0)
	gen._spawn("medic_tent", Vector3(18, 0, -20), 0.0, 0)
	gen._spawn("bunker", Vector3(-22, 0, 16), 0.0, 0)
	gen._spawn("bunker", Vector3(-8, 0, 18), 0.0, 1)
	gen._spawn("hmg_nest", Vector3(5, 0, 16), 0.0, 0)
	gen._spawn("mortar_pit", Vector3(14, 0, 16), 0.0, 0)
	gen._spawn("watchtower", Vector3(24, 0, 14), 0.0, 0)
	for i in 3:
		gen._spawn("trench", Vector3(-12 + i * 6.0, 0, 28), 0.0, 0)
		gen._spawn("sandbags", Vector3(10 + i * 4.2, 0, 26), 0.0, 0, {"size": Vector3(4, 1, 0.9)})
	gen._spawn("wreck", Vector3(30, 0, -2), 0.7, -1, {"variant": 0})
	gen._spawn("wreck", Vector3(30, 0, -14), 2.1, -1, {"variant": 1})
	for i in 4:
		gen._spawn("tree", Vector3(-36 + i * 4.0, 0, -6 + (i % 2) * 5.0), 0.0, -1)
	gen._spawn("house_wall", Vector3(36, 0, 20), 0.0, -1, {"size": Vector3(6, 0, 0.4), "variant": 1})
	gen._spawn("house_wall", Vector3(36, 0, 28), 0.0, -1, {"size": Vector3(6, 2, 0.4)})
	gen._spawn("low_wall", Vector3(-30, 0, 30), 0.0, -1, {"size": Vector3(4, 1, 0.5), "variant": 2})
	gen._spawn("low_wall", Vector3(-30, 0, 24), 0.0, -1, {"size": Vector3(4, 1, 0.5), "variant": 0})
	gen._spawn("car", Vector3(-30, 0, 8), 0.5, -1, {"variant": 1})


## a row of five tanks knocked out where they stood, then each left
## at a later stage of its life (Leftovers): as it burnt out, shot
## up again (battered), shot up more (gutted), blown apart, and the
## last settling into the ground to be recycled
func _wrecks() -> void:
	var made: Array[Structure] = []
	for i in 5:
		var wv: Vehicle = world.spawn("vehicle", {"vkind": "tank", "team": i % 2, "owner": a if i % 2 == 0 else b, "pos": Vector3(-24 + i * 12.0, 0, 0), "yaw": 0.3})
		wv.brew_up_next = -1  # (the turrets stay on: the shelling throws them)
		wv.hp = 0.0
		wv.knockout.destroyed()
		for st: Structure in world.structures:
			if st.skind == StructureKind.WRECK and not st in made and not st.wreck_finish.is_empty():
				made.append(st)
	for i in made.size():
		var wr := made[i]
		match i:
			1:
				wr.take_damage(wr.max_hp * 0.45)
			2:
				wr.take_damage(wr.max_hp * 0.8)
			3:
				# (blown apart a moment later, once every player has seen it lying there)
				world.timer(2.0).timeout.connect(func() -> void:
					if not wr.gone:
						wr.take_damage(wr.max_hp * 1.1))
			4:
				world.leftovers.start(wr)


## every defensive work both sides can build, finished, in a row facing
## south (the camera): the Coalition's in front, the Rebels' behind -
## lines of the linear works, a short zig-zag of trench at the end
func _works() -> void:
	for tm in 2:
		var x := -46.0
		var z := 10.0 - tm * 18.0
		for k: Variant in MapGen.WORKS:
			if not tm in Defs.BUILDINGS[k].teams:
				continue
			var w: float = Defs.BUILDINGS[k].size.x
			var n := 2 if k in ["sandbags", "concrete_wall", "wire", "hesco", "barricade"] else (3 if k == "tank_trap" else 1)
			for i in n:
				x += w * 0.5 + (0.6 if k == "tank_trap" and i > 0 else 0.0)
				gen._spawn(k, Vector3(x, 0, z), PI, tm, {"built": true})
				if k == "camo_net":
					gen._spawn("car", Vector3(x, 0, z), PI * 0.8, -1, {"variant": 2})  # something to hide under it
				x += w * 0.5
			x += 3.0
		gen._trench_line(Vector3(x, 0, z - 1.0), Vector3(x + 16.0, 0, z - 1.0), tm)


## the ammo cache and the camouflage net at work. Out of the way, a rifle
## squad with its pouches empty beside a cache (blown up at 12 s: it
## cooks off). At the front, a rifle squad looking at two Rebel cells
## 34 m off - inside a man's sight, outside half of it - one under a net,
## one in the open. FL_DEBUG_WORKS=1 prints what the Coalition sees
## before the shooting starts, and who has filled up.
func _cache() -> void:
	var cache := gen._spawn("ammo_cache", Vector3(70, 0, 48), 0.0, 0, {"built": true})
	var sq := r.spawn_squad("rifle_squad", 0, a, Vector3(70, 0, 52))
	for m in sq.members:
		m.mag = 0
		m.reserve = 0
	var eyes := r.spawn_squad("rifle_squad", 0, a, Vector3(0, 0, 12))
	gen._spawn("camo_net", Vector3(-6, 0, -22), 0.0, 1, {"built": true})
	var hid := r.spawn_squad("fighter_cell", 1, b, Vector3(-6, 0, -22))
	var open := r.spawn_squad("fighter_cell", 1, b, Vector3(16, 0, -22))
	for q: Variant in [eyes, hid, open]:
		q.order_defend(q.centroid(), Vector3(0, 0, -1 if q == eyes else 1))
	if OS.has_environment("FL_DEBUG_WORKS"):
		world.timer(2.5, true, true).timeout.connect(func() -> void:
			var n := [0, 0, 0, 0]  # under the net / of them seen, in the open / of them seen
			for m in hid.members + open.members:
				var k := 0 if world.terrain.net_cover(m.position) < 1.0 else 2
				n[k] += 1
				n[k + 1] += m.vis_mask & 1
			print("WORKS t=2.5 under_net=%d seen=%d  in_open=%d seen=%d" % n))
		world.timer(8.0, true, true).timeout.connect(func() -> void:
			var full := 0
			for m in sq.members:
				if is_instance_valid(m) and m.ammo_fraction() > 0.9:
					full += 1
			print("WORKS t=8 resupplied=%d/%d cache_left=%.0f" % [full, sq.members.size(), cache.supply]))
	world.timer(12.0, true, true).timeout.connect(func() -> void:
		if is_instance_valid(cache) and not cache.gone:
			cache.take_damage(9999.0))


## the crew-served guns side by side, each crewed: M240B and M2HB nests,
## PKM and DShKM nests, and a machine-gun bay of each side in a trench
func _guns() -> void:
	var row := [["mg_nest", 0], ["hmg_nest", 0], ["mg_nest", 1], ["hmg_nest", 1]]
	for i in row.size():
		var st := gen._spawn(String(row[i][0]), Vector3(-16 + i * 10.0, 0, 0), PI, int(row[i][1]), {"built": true})
		gen._crew(st, a if int(row[i][1]) == 0 else b)
	gen._trench_line(Vector3(-18, 0, 16), Vector3(18, 0, 16), 0, false)
	for i in 4:
		var sp := TrenchSpots.trench_mount_spot(world, Vector3(-13.5 + i * 9.0, 0, 16), PI)
		if sp.is_empty():
			continue
		var bay := gen._spawn(["mg_nest", "hmg_nest"][i % 2], sp.pos, float(sp.yaw), 0 if i < 2 else 1, {"built": true, "variant": 1})
		gen._crew(bay, a if i < 2 else b)
	# something for each side's guns to shoot at, out in front
	r.spawn_squad("fighter_cell", 1, b, Vector3(-10, 0, 38), Vector3(-10, 0, 46))
	r.spawn_squad("rifle_squad", 0, a, Vector3(10, 0, 38), Vector3(10, 0, 46))


func _drone() -> void:
	r.spawn_squad("fpv_team", 1, b, Vector3(0, 0, -105))
	var tank: Vehicle = world.spawn("vehicle", {"vkind": "tank", "team": 0, "owner": a, "pos": Vector3(0, 0, 0), "yaw": 0.0})
	tank.order_stop()
	r.spawn_squad("rifle_squad", 0, a, Vector3(10, 0, 5))


func _cover() -> void:
	for i in 3:
		gen._spawn("low_wall", Vector3(-6 + i * 4.2, 0, -12), 0.0, -1, {"size": Vector3(4, 1, 0.5)})
	gen._spawn("tall_wall", Vector3(14, 0, -12), 0.0, -1, {"size": Vector3(4, 2.6, 0.5)})
	gen._spawn("crates", Vector3(-14, 0, -12), 0.0, -1, {"variant": 1})
	gen._spawn("car", Vector3(-20, 0, -12), PI * 0.5, -1, {"variant": 1})
	r.spawn_squad("rifle_squad", 0, a, Vector3(0, 0, -6), Vector3(0, 0, -10))
	r.spawn_squad("fighter_cell", 1, b, Vector3(0, 0, -60), Vector3(0, 0, -52))


func _tank() -> void:
	gen._spawn("low_wall", Vector3(0, 0, -20), 0.0, -1, {"size": Vector3(4, 1, 0.5)})
	gen._spawn("tall_wall", Vector3(4.2, 0, -20), 0.0, -1, {"size": Vector3(4, 2.6, 0.5)})
	var t2: Vehicle = world.spawn("vehicle", {"vkind": "tank", "team": 0, "owner": a, "pos": Vector3(2, 0, 0), "yaw": 0.0})
	t2.order_move(Vector3(2, 0, -45))
	r.spawn_squad("rpg_team", 1, b, Vector3(-30, 0, -50))
	r.spawn_squad("fighter_cell", 1, b, Vector3(20, 0, -55))


## the US Army's and the Russian Army's current armour meet across
## open ground: each side's tanks in front, its carriers and armoured
## cars behind, all driving for the far side, so they fight it out
## in the middle (and the camera has every new model in one field)
func _modern_armour() -> void:
	var sides := [
		[["m1a2_sepv3", -14.0, 0.0], ["tank", 14.0, 0.0], ["stryker_dragoon", -24.0, 16.0], ["ifv", 0.0, 14.0], ["stryker", 24.0, 16.0], ["jltv", -8.0, 30.0], ["humvee", 10.0, 30.0]],
		[["t90m", -14.0, 0.0], ["t72b3", 14.0, 0.0], ["bmp3", -24.0, 16.0], ["btr82a", 24.0, 16.0], ["bmp3", 0.0, 14.0], ["tigr", -8.0, 30.0], ["tigr", 10.0, 30.0]]]
	for tm in 2:
		var side := 1.0 if tm == 0 else -1.0
		for e: Array in sides[tm]:
			var at := Vector3(float(e[1]) * side, 0, side * (75.0 + float(e[2])))
			var mv: Vehicle = world.spawn("vehicle", {"vkind": String(e[0]), "team": tm, "owner": a if tm == 0 else b, "pos": at, "yaw": 0.0 if tm == 0 else PI})
			if not world.settings.get("static", false):
				mv.order_move(Vector3(at.x, 0, -side * 60.0))


## a column of four driving down a dirt road and on across the field: the
## dust it raises and leaves hanging along its route by day, its
## headlights in the night's damp air after dark (--set=mood:night)
func _convoy() -> void:
	var track := PackedVector3Array()
	for i in 30:
		track.append(Vector3(0, 0, 150 - i * 12.0))
	world.roads[2] = [track]
	world._rebuild_roads()
	var kinds := ["humvee", "ifv", "ifv", "humvee"]
	for i in kinds.size():
		var cv: Vehicle = world.spawn("vehicle", {"vkind": kinds[i], "team": 0, "owner": a, "pos": Vector3(0, 0, 50 + i * 16.0), "yaw": 0.0})
		if not world.settings.get("static", false):
			cv.order_move(Vector3(0, 0, -140))


## two IFVs halted with men aboard: one its own mech team, the other an MG
## team and an AT team. Unless static, the first drops a fire team and the
## second only its AT team; the rest stay aboard. A fighter cell watches
## from the far hedge.
func _mounted() -> void:
	var ifv1: Vehicle = world.spawn("vehicle", {"vkind": "ifv", "team": 0, "owner": a, "pos": Vector3(-8, 0, 0), "yaw": 0.0})
	ifv1.embark_new_squad()
	var ifv2: Vehicle = world.spawn("vehicle", {"vkind": "ifv", "team": 0, "owner": a, "pos": Vector3(8, 0, 0), "yaw": 0.0})
	for k: String in ["mg_team", "at_team"]:
		var mq: Squad = r.spawn_squad(k, 0, a, ifv2.position)
		for m in mq.members:
			ifv2.board(m)
	for v: Variant in [ifv1, ifv2]:
		v.order_stop()
		v.keep_aboard = true  # (halted, a carrier would let them out at once)
	r.spawn_squad("fighter_cell", 1, b, Vector3(0, 0, -110), Vector3(0, 0, -100))
	if not world.settings.get("static", false):
		var at_sid: int = ifv2.passengers[ifv2.passengers.size() - 1].sid
		world.timer(3.0, true, true).timeout.connect(func() -> void:
			if is_instance_valid(ifv1) and not ifv1.gone:
				ifv1.dismount(2))
		world.timer(6.0, true, true).timeout.connect(func() -> void:
			if is_instance_valid(ifv2) and not ifv2.gone:
				ifv2.dismount(0, at_sid))


## Carry the protective line across both flank emplacements.
func _defense() -> void:
	for i in 7:
		gen._spawn("trench", Vector3(-18 + i * 6.0, 0, -10), 0.0, 0)
	gen._spawn("hmg_nest", Vector3(-20, 0, -7), 0.0, 0)
	gen._spawn("mortar_pit", Vector3(0, 0, 14), 0.0, 0)
	var bk := gen._spawn("bunker", Vector3(18, 0, -7), 0.0, 0)
	gen._spawn("at_post", Vector3(6, 0, -3), 0.0, 0)
	r.spawn_squad("rifle_squad", 0, a, Vector3(-4, 0, 0), Vector3(-3, 0, -10))
	var sq2 := r.spawn_squad("rifle_squad", 0, a, Vector3(14, 0, 4))
	sq2.order_enter(bk)
	r.spawn_squad("mg_team", 0, a, Vector3(-18, 0, -2))
	r.spawn_squad("mortar_team", 0, a, Vector3(3, 0, 17))
	r.spawn_squad("at_team", 0, a, Vector3(7, 0, 1))
	for i in 3:
		r.spawn_squad("fighter_cell", 1, b, Vector3(-25 + i * 25, 0, -95), Vector3(-25 + i * 25, 0, -18))
	var tech: Vehicle = world.spawn("vehicle", {"vkind": "technical", "team": 1, "owner": b, "pos": Vector3(35, 0, -100), "yaw": PI})
	tech.order_move(Vector3(15, 0, -25))
	var otk: Vehicle = world.spawn("vehicle", {"vkind": "old_tank", "team": 1, "owner": b, "pos": Vector3(-35, 0, -105), "yaw": PI})
	otk.order_move(Vector3(-10, 0, -28))


## a Rebel trench system: zig-zag front line, a second line, communication
## trenches between them, MG nests and a bunker; a Coalition armoured assault
func _trenches() -> void:
	gen._trench_line(Vector3(-36, 0, -28), Vector3(36, 0, -28), 1)
	gen._trench_line(Vector3(-24, 0, -52), Vector3(24, 0, -52), 1)
	gen._trench_line(Vector3(-12, 0, -28), Vector3(-12, 0, -52), 1, false)
	gen._trench_line(Vector3(12, 0, -28), Vector3(12, 0, -52), 1, false)
	# a gun bay in the front line, and a sandbagged .50 behind it
	var bay2 := TrenchSpots.trench_mount_spot(world, Vector3(-22, 0, -28), PI)
	if not bay2.is_empty():
		gen._spawn("mg_nest", bay2.pos, float(bay2.yaw), 1, {"variant": 1})
	gen._spawn("hmg_nest", Vector3(24, 0, -33), PI, 1)
	gen._spawn("bunker", Vector3(0, 0, -58), PI, 1)
	# A rear communication route reaches the dugout entrance and its stores.
	gen._trench_line(Vector3(6, 0, -52), Vector3(6, 0, -64), 1, false)
	gen._trench_line(Vector3(6, 0, -64), Vector3(0, 0, -64), 1, false)
	gen._spawn("ammo_cache", Vector3(-8, 0, -61), PI, 1)
	gen._spawn("camo_net", Vector3(-8, 0, -61), PI, 1)
	gen._spawn("sandbags", Vector3(-8, 0, -57), 0.15, 1)
	gen._spawn("tank_trap", Vector3(-25, 0, -13), 0.3, 1)
	gen._spawn("tank_trap", Vector3(26, 0, -13), -0.4, 1)
	gen._spawn("wire", Vector3(-15, 0, -16), 0.0, 1)
	gen._spawn("wire", Vector3(-8, 0, -15), 0.0, 1)
	gen._spawn("wire", Vector3(8, 0, -16), 0.0, 1)
	world.terrain.tick(1 << 30)
	for i in 3:
		var dq := r.spawn_squad("fighter_cell" if i != 1 else "rpg_team", 1, b, Vector3(-20 + i * 20, 0, -40))
		dq.order_defend(Vector3(-20 + i * 20, 0, -28), Vector3(0, 0, 1))
	var pq := r.spawn_squad("pkm_team", 1, b, Vector3(4, 0, -48))
	pq.order_defend(Vector3(4, 0, -52), Vector3(0, 0, 1))
	if not world.settings.get("static", false):
		for i in 2:
			var tk: Vehicle = world.spawn("vehicle", {"vkind": "tank", "team": 0, "owner": a, "pos": Vector3(-14 + i * 28, 0, 70), "yaw": 0.0})
			tk.order_assault(Vector3(-14 + i * 28, 0, -30))
		for i in 2:
			var ifv: Vehicle = world.spawn("vehicle", {"vkind": "ifv", "team": 0, "owner": a, "pos": Vector3(-6 + i * 12, 0, 80), "yaw": 0.0})
			ifv.embark_new_squad()
			ifv.order_assault(Vector3(-6 + i * 12, 0, -22))
		for i in 2:
			var aq := r.spawn_squad("rifle_squad", 0, a, Vector3(-10 + i * 20, 0, 82))
			aq.order_assault(Vector3(-10 + i * 20, 0, -30), Vector3(0, 0, -1))


## a deliberate attack: two rifle squads and a gun team against a
## fighter cell holding a walled farmyard
func _attack() -> void:
	for i in 3:
		gen._spawn("low_wall", Vector3(-8 + i * 4.2, 0, -40), 0.0, -1, {"size": Vector3(4, 1, 0.5)})
	gen._spawn("sandbags", Vector3(6, 0, -41), 0.0, 1)
	gen._spawn("low_wall", Vector3(-12, 0, -44), PI * 0.5, -1, {"size": Vector3(4, 1, 0.5)})
	for i in 5:
		gen._try("tree", Vector3(-34 + i * 3.0, 0, -12 - i * 4.0), 0.0, -1)
		gen._try("tree", Vector3(30 + i * 2.0, 0, -6 - i * 5.0), 0.0, -1)
	gen._spawn("crates", Vector3(-24, 0, 6), 0.4, -1, {"variant": 1})
	gen._spawn("low_wall", Vector3(18, 0, 8), 0.0, -1, {"size": Vector3(4, 1, 0.5), "variant": 1})
	if world.settings.get("scenario_barracks", false):
		gen._spawn("barracks", Vector3(16, 0, 46), 0.0, 0, {"built": true})  # (its door to the fight: --scenario-barracks)
	var dq1 := r.spawn_squad("fighter_cell", 1, b, Vector3(-4, 0, -44))
	dq1.order_defend(Vector3(-2, 0, -42), Vector3(0, 0, 1))
	var sqa := []
	for i in 2:
		sqa.append(r.spawn_squad("rifle_squad", 0, a, Vector3(-10 + i * 20, 0, 30)))
	sqa.append(r.spawn_squad("mg_team", 0, a, Vector3(0, 0, 34)))
	if not world.settings.get("static", false):
		var ids := []
		for sq: Variant in sqa:
			ids.append(sq.sid)
		world.execute_cmd(a, {"t": "assault", "squads": ids, "pos": Vector3(-2, 0, -42), "face": Vector3(0, 0, -1)})


## a machine-gun section halts 70 m from a fighter cell crossing
## open ground: the gunner carries the gun onto the sandbags beside
## his place, sets it up and opens fire on his own, and the cell is
## pinned flat in the grass
func _mgsection() -> void:
	gen._spawn("sandbags", Vector3(4, 0, 30), 0.0, 0, {"size": Vector3(4, 1, 0.9)})
	r.spawn_squad("fighter_cell", 1, b, Vector3(40, 0, -36), Vector3(14, 0, -36))
	var gun := r.spawn_squad("mg_section", 0, a, Vector3(0, 0, 40))
	if not world.settings.get("static", false):
		gun.order_defend(Vector3(0, 0, 34), Vector3(0, 0, -1))


## a sniper pair lying up at the edge of a wood, and an enemy patrol
## - a fighter cell and its PKM - crossing the field 90 m off: the
## sniper picks the gunner and the leader first, and nobody over
## there can tell where the shots are coming from
func _snipers() -> void:
	for i in 7:
		gen._try("tree", Vector3(-14 + i * 4.5, 0, 52 + (i % 2) * 3.0), 0.0, -1)
	var pair := r.spawn_squad("sniper_team", 0, a, Vector3(0, 0, 48))
	pair.order_defend(Vector3(0, 0, 47), Vector3(0, 0, -1))
	r.spawn_squad("fighter_cell", 1, b, Vector3(-40, 0, -42), Vector3(40, 0, -42))
	r.spawn_squad("pkm_team", 1, b, Vector3(-46, 0, -44), Vector3(34, 0, -44))


## one squad attacks on its own: fire team Alpha fixes, Bravo flanks
func _solo() -> void:
	gen._spawn("sandbags", Vector3(0, 0, -36), 0.0, 1)
	gen._spawn("low_wall", Vector3(-6, 0, -36), 0.0, -1, {"size": Vector3(4, 1, 0.5)})
	for i in 5:
		gen._try("tree", Vector3(-26 + i * 3.0, 0, -6 - i * 5.0), 0.0, -1)
	var dq2 := r.spawn_squad("fighter_cell", 1, b, Vector3(-2, 0, -39))
	dq2.order_defend(Vector3(-2, 0, -37), Vector3(0, 0, 1))
	var sq2 := r.spawn_squad("rifle_squad", 0, a, Vector3(0, 0, 30))
	if not world.settings.get("static", false):
		world.execute_cmd(a, {"t": "assault", "squads": [sq2.sid], "pos": Vector3(-2, 0, -37), "face": Vector3(0, 0, -1)})


## a tank on a gunnery range: enemy men standing, kneeling and lying
## still in the open at 25, 45, 65 and 120 m up the field, each on a
## bearing of his own (nobody shelters behind the man in front), for
## the gun and the coax laid on them by hand (tests/pilot.test.mjs)
func _gunnery() -> void:
	var gun: Vehicle = world.spawn("vehicle", {"vkind": "tank", "team": 0, "owner": a, "pos": Vector3(0, 0, 0), "yaw": 0.0})
	gun.order_stop()
	var post := Soldier.Post
	var poses := [post.STAND, post.CROUCH, post.PRONE]
	var ranges := [25.0, 45.0, 65.0, 120.0]
	for ri in ranges.size():
		for pi in poses.size():
			var bearing := deg_to_rad(-33.0 + (ri * 3 + pi) * 6.0)
			var at := Vector3(sin(bearing), 0, -cos(bearing)) * float(ranges[ri])
			world.spawn("soldier", {"utype": "fighter", "team": 1, "owner": b, "pos": at, "yaw": 0.0,
				"name": "G%d%d" % [ri, pi], "dpose": [poses[pi], Soldier.Act.IDLE, 0, 0.0]})


## mounted machine guns at work: a Humvee's .50 and a strike car's
## minigun on the left, a technical's DShK across the field, each
## laid on men frozen in the open and behind sandbags and a low
## wall 40-80 m off, so the guns keep firing (frozen men don't die)
## and their rounds strike earth, sand and stone (gunfire footage)
func _mgfire() -> void:
	var hv2: Vehicle = world.spawn("vehicle", {"vkind": "humvee", "team": 0, "owner": a, "pos": Vector3(-8, 0, 0), "yaw": 0.0})
	hv2.order_stop()
	var qm: Vehicle = world.spawn("vehicle", {"vkind": "qilin_mg", "team": 0, "owner": a, "pos": Vector3(8, 0, 0), "yaw": 0.0})
	qm.order_stop()
	var tq: Vehicle = world.spawn("vehicle", {"vkind": "technical", "team": 1, "owner": b, "pos": Vector3(40, 0, -60), "yaw": -PI / 2.0})
	tq.order_stop()
	for i in 3:
		gen._spawn("sandbags", Vector3(-10 + i * 4.2, 0, -50), 0.0, 1, {"size": Vector3(4, 1, 0.9)})
	gen._spawn("low_wall", Vector3(10, 0, -64), 0.0, -1, {"size": Vector3(6, 1, 0.5)})
	var mp := Soldier.Post
	var spots := [[Vector3(-8, 0, -52), mp.CROUCH], [Vector3(-2, 0, -52), mp.CROUCH], [Vector3(10, 0, -66), mp.CROUCH],
		[Vector3(-16, 0, -44), mp.STAND], [Vector3(20, 0, -78), mp.PRONE], [Vector3(2, 0, -40), mp.PRONE]]
	for i in spots.size():
		world.spawn("soldier", {"utype": "fighter", "team": 1, "owner": b, "pos": spots[i][0], "yaw": 0.0,
			"name": "M%d" % i, "dpose": [spots[i][1], Soldier.Act.IDLE, 0, 0.0]})
	# and the technical's targets: men of ours frozen by the cars
	for i in 2:
		world.spawn("soldier", {"utype": "rifleman", "team": 0, "owner": a, "pos": Vector3(-2 + i * 4.0, 0, -6), "yaw": 0.0,
			"name": "N%d" % i, "dpose": [mp.CROUCH, Soldier.Act.IDLE, 0, 0.0]})


## every kind of man on foot, side by side and standing easy: the
## Coalition's in a row in front, the Rebels' behind (how each job
## is dressed and what he carries, for screenshots)
func _lineup() -> void:
	var post2 := Soldier.Post
	var act2 := Soldier.Act
	var rows2 := [["rifleman", "mg_gunner", "at_soldier", "aa_soldier", "engineer", "medic", "mortar_gunner", "commander"],
		["fighter", "pkm", "rpg", "igla", "digger", "r_medic", "r_mortar", "fpv_op"]]
	for team in 2:
		var row: Array = rows2[team]
		for i in row.size():
			world.spawn("soldier", {"utype": row[i], "team": team, "owner": a if team == 0 else b, "pos": Vector3(-8.75 + i * 2.5, 0, 4.0 - team * 4.0),
				"yaw": 0.0, "name": "L%d%d" % [team, i], "dpose": [post2.STAND, act2.IDLE, 0, 0.0]})


## animation gallery: every stance frozen in a row, three-quarter view
func _poses() -> void:
	var posts := Soldier.Post
	var act := Soldier.Act
	var rows := [
		[[posts.STAND, act.IDLE, 0, 0.0], [posts.STAND, act.SHOOT, 0, 0.0], [posts.STAND, act.RELOAD, 0, 0.0], [posts.STAND, act.WALK, 0, 1.6], [posts.STAND, act.RUN, 0, 4.8], [posts.STAND, act.THROW, 0, 0.0]],
		[[posts.CROUCH, act.IDLE, 0, 0.0], [posts.CROUCH, act.SHOOT, 0, 0.0], [posts.CROUCH, act.WALK, 0, 1.5], [posts.LEAN_L, act.SHOOT, 0, 0.0], [posts.LEAN_R, act.SHOOT, 0, 0.0], [posts.CROUCH, act.RELOAD, 0, 0.0]],
		[[posts.PRONE, act.IDLE, 0, 0.0], [posts.PRONE, act.SHOOT, 0, 0.0], [posts.PRONE, act.CRAWL, 0, 1.0], [posts.STAND, act.IDLE, 2, 0.0], [posts.STAND, act.IDLE, 2, 0.0], [posts.STAND, act.IDLE, 2, 0.0]],
		[[posts.STAND, act.SHOOT, 0, 0.0, Soldier.F_OVERWALL], [posts.STAND, act.IDLE, 0, 0.0, Soldier.F_OVERWALL], [posts.PRONE, act.CRAWL, 0, 0.75], [posts.CROUCH, act.IDLE, 0, 0.0], [posts.STAND, act.SHOOT, 0, 0.0, Soldier.F_OVERWALL], [posts.PRONE, act.CRAWL, 0, 0.75, 0, 0, 1.57]],
	]
	# a low wall in front of the over-the-wall men
	for wx: float in [-7.5, -4.5, 4.5]:
		gen._spawn("low_wall", Vector3(wx, 0, 8.0 - 0.75), 0.0, -1, {"size": Vector3(2.6, 1, 0.5)})
	# fighting from cover, each man behind a wall of the height he's posed
	# for: kneeling over it, ducked behind it, standing over a chest-high
	# one, prone behind a low one, firing blind, reloading down behind it
	var overwall := Soldier.F_OVERWALL
	var cov := [[posts.CROUCH, act.SHOOT, 0, 0.0, overwall, 0.92, 1], [posts.CROUCH, act.IDLE, 0, 0.0, 0, 0.92, 1], [posts.STAND, act.SHOOT, 0, 0.0, overwall, 1.32, 1],
		[posts.PRONE, act.SHOOT, 0, 0.0, overwall, 0.48, 1], [posts.CROUCH, act.SHOOT, 0, 0.0, 0, 1.0, 2], [posts.CROUCH, act.RELOAD, 0, 0.0, 0, 1.0, 1]]
	for ci in cov.size():
		var c: Array = cov[ci]
		var h: float = c[5]
		var z := 16.0
		gen._spawn("low_wall", Vector3(-7.5 + ci * 3.0, 0, z - Cover.offset(h) - 0.25), 0.0, -1, {"size": Vector3(2.4, h - 0.08, 0.5)})
		var code := clampi(int(round(h / 0.04)), 1, 63) | (int(c[6]) << 6)
		world.spawn("soldier", {"utype": "rifleman", "team": 0 if ci % 2 == 0 else 1, "owner": a, "pos": Vector3(-7.5 + ci * 3.0, 0, z), "yaw": 0.0,
			"name": "C%d" % ci, "dpose": [c[0], c[1], c[2], c[3], c[4], code]})
	# gaits (walk, jog, sprint, crouched walk, low rush, walking while
	# firing off to the side) and the grenade reflexes (kick, lying on
	# it, cooking it standing and kneeling, the throw)
	var gaits := [
		[[posts.STAND, act.WALK, 0, 1.5], [posts.STAND, act.RUN, 0, 3.4], [posts.STAND, act.RUN, 0, 5.3], [posts.CROUCH, act.WALK, 0, 1.6], [posts.CROUCH, act.RUN, 0, 3.6], [posts.STAND, act.SHOOT, 0, 1.5, Soldier.F_SHOOTING, 0, 1.4]],
		[[posts.STAND, act.KICK, 0, 0.0], [posts.PRONE, act.SMOTHER, 0, 0.0], [posts.STAND, act.COOK, 0, 0.0], [posts.CROUCH, act.COOK, 0, 0.0], [posts.STAND, act.THROW, 0, 0.0], [posts.CROUCH, act.SHOOT, 0, 1.2, Soldier.F_SHOOTING, 0, -1.4]],
	]
	for gi in gaits.size():
		for ci: Variant in gaits[gi].size():
			world.spawn("soldier", {"utype": "rifleman", "team": 0 if ci % 2 == 0 else 1, "owner": a, "pos": Vector3(-7.5 + ci * 3.0, 0, -8.0 - gi * 4.0), "yaw": 2.3, "name": "G%d%d" % [gi, ci], "dpose": gaits[gi][ci]})
	for ri in rows.size():
		var row: Array = rows[ri]
		for ci in row.size():
			var ut := "rifleman" if ri != 1 or ci != 2 else "mg_gunner"
			world.spawn("soldier", {"utype": ut, "team": 0 if ci % 2 == 0 else 1, "owner": a, "pos": Vector3(-7.5 + ci * 3.0, 0, -4.0 + ri * 4.0), "yaw": 2.3 if ri < 3 else 0.35, "name": "P%d%d" % [ri, ci], "dpose": row[ci]})


## every vehicle both sides can field, facing each other across the
## middle: ground vehicles push in, artillery stays back and shoots,
## helicopters and drones fly over (a test of every behaviour)
func _roster() -> void:
	var cols := [0, 0]
	for k: Variant in Defs.VEHICLES:
		var d: Dictionary = Defs.VEHICLES[k]
		var tm := int(d.team)
		if tm < 0 or tm > 1 or d.get("auto", false) or d.get("campaign", false):
			continue
		if String(d.base) == "boat" and (d.size as Vector3).z > 25.0:
			continue  # (a warship won't fit a 12 m slot, nor sit on dry land: see the fleet scenario)
		var side := 1.0 if tm == 0 else -1.0
		var i: int = cols[tm]
		cols[tm] = i + 1
		var x := -96.0 + float(i % 17) * 12.0
		var z := side * (40.0 + float(i / 17) * 14.0)
		var owner := a if tm == 0 else b
		var v: Vehicle = world.spawn("vehicle", {"vkind": k, "team": tm, "owner": owner, "pos": Vector3(x, 0, z), "yaw": 0.0 if tm == 0 else PI})
		v.heli_home = f0 if tm == 0 else f1
		v.embark_new_squad()
		if String(d.base) == "arty":
			continue
		if d.get("air", false):
			v.order_move(Vector3(x * 0.5, 0, -side * 30.0))
		else:
			v.order_assault(Vector3(x * 0.6, 0, side * 6.0))


## two houses across a narrow alley with a car parked in it under the
## eaves, a gun team holding the houses and a rifle squad out in the
## street, all one side's: the light probes' shade on men indoors and in
## the open, and on wet paint and glass the sky can't reach (--mood=rain)
func _alley() -> void:
	gen._house(Vector3(0, 0, -30), 8.0, 6.0, 0.0, 1.0, false, 0.0)
	gen._house(Vector3(0, 0, -38.5), 8.0, 6.0, 0.0, -1.0, false, 0.0)
	gen._spawn("car", Vector3(1.0, 0, -34.25), PI * 0.5, -1, {"variant": 1})
	var gq := r.spawn_squad("mg_team", 0, a, Vector3(0, 0, -30))
	gq.order_defend(Vector3(0, 0, -30), Vector3(0, 0, 1))
	var rq := r.spawn_squad("rifle_squad", 0, a, Vector3(0, 0, -20))
	rq.order_defend(Vector3(0, 0, -20), Vector3(0, 0, 1))
	# and an AT team put in the alley's shade, a squad out in the sun at its mouth
	var aq := r.spawn_squad("at_team", 0, a, Vector3(-2.5, 0, -34.25))
	for i in aq.members.size():
		aq.members[i].position = Vector3(-3.0 + i * 1.6, 0, -34.25)
	var sq := r.spawn_squad("rifle_squad", 0, a, Vector3(-12, 0, -34.25))
	sq.order_move(Vector3(-12, 0, -34.25), Vector3(-1, 0, 0), 0, false)


func _lean() -> void:
	for i in 3:
		gen._spawn("tall_wall", Vector3(-14 + i * 14.0, 0, -10), 0.0, -1, {"size": Vector3(6, 2.6, 0.5)})
	r.spawn_squad("rifle_squad", 0, a, Vector3(0, 0, 0), Vector3(0, 0, -6))
	r.spawn_squad("fighter_cell", 1, b, Vector3(0, 0, -55), Vector3(0, 0, -45))


func _heli() -> void:
	var pad := gen._spawn("helipad", Vector3(30, 0, 100), 0.0, 0, {"built": true})
	pad.queue_item(a, "heli")
	f0.supply = 100.0


func _tunnel() -> void:
	var t1 := gen._spawn("tunnel", Vector3(-20, 0, -60), 0.0, 1, {"built": true})
	var t2 := gen._spawn("tunnel", Vector3(30, 0, 10), 0.0, 1, {"built": true})
	var sq := r.spawn_squad("fighter_cell", 1, b, Vector3(-20, 0, -50))
	sq.order_enter(t1)
	# the scenario may be torn down before it fires
	world.timer(12.0, true, true).timeout.connect(func() -> void:
		if is_instance_valid(r) and is_instance_valid(t1) and is_instance_valid(t2) and not t1.gone and not t2.gone:
			r.tunnel_exit(t1, t2, b))


func _grenade() -> void:
	for i in 2:
		gen._spawn("low_wall", Vector3(-2 + i * 4.2, 0, -16), 0.0, -1, {"size": Vector3(4, 1, 0.5)})
	r.spawn_squad("rifle_squad", 0, a, Vector3(0, 0, 0), Vector3(0, 0, -6))
	r.spawn_squad("fighter_cell", 1, b, Vector3(0, 0, -40), Vector3(0, 0, -20))


## sling loads: a Mohawk picks up a Humvee and carries it 150 m; a
## Taru does the same with a BTR
func _sling() -> void:
	var mh := world.spawn("vehicle", {"vkind": "mohawk", "team": 0, "owner": a, "pos": Vector3(-20, 0, 40), "yaw": PI})
	var hv: Vehicle = world.spawn("vehicle", {"vkind": "humvee", "team": 0, "owner": a, "pos": Vector3(-20, 0, 10), "yaw": PI})
	var tr_v := world.spawn("vehicle", {"vkind": "taru_lift", "team": 1, "owner": b, "pos": Vector3(170, 0, -60), "yaw": 0.0})
	var bt := world.spawn("vehicle", {"vkind": "btr", "team": 1, "owner": b, "pos": Vector3(170, 0, -30), "yaw": 0.0})
	if not world.settings.get("static", false):
		world.timer(1.0, true, true).timeout.connect(func() -> void:
			mh.order_sling(hv)
			tr_v.order_sling(bt))
		world.timer(16.0, true, true).timeout.connect(func() -> void:
			mh.order_move(Vector3(-60, 0, -120))
			tr_v.order_move(Vector3(220, 0, 60)))
		for k in 10:
			world.timer(4.0 + k * 5.0, true, true).timeout.connect(func() -> void:
				if OS.has_environment("FL_DEBUG_SLING"):
					print("SLING t=%.0f mohawk=%s ph=%d humvee=%s btr=%s" % [world.time, mh.position.snapped(Vector3.ONE * 0.1), mh.lift_phase, hv.position.snapped(Vector3.ONE * 0.1), bt.position.snapped(Vector3.ONE * 0.1)]))


## fast-roping: a Ghost Hawk puts its rifle squad down the ropes into
## a walled yard among trees, where it couldn't land; an Orca's
## fighter cell is sent in by the Rebel commander, to go down the
## ropes short of a hut and attack it; and a Hummingbird is shot
## down with the first of its fire team on the ropes
func _fastrope() -> void:
	var yard := Vector3(-20, 0, -50)
	for i in 4:
		var out := Defs.dir_of(i * PI * 0.5)
		gen._spawn("tall_wall", yard + out * 9.0, i * PI * 0.5, -1, {"size": Vector3(14, 2.6, 0.5)})
		gen._try("tree", yard + out * 13.0 + out.cross(Vector3.UP) * 6.0, 0.0, -1)
		gen._try("tree", yard + out * 14.0 - out.cross(Vector3.UP) * 5.0, 0.0, -1)
	var gh := world.spawn("vehicle", {"vkind": "ghosthawk", "team": 0, "owner": a, "pos": Vector3(-20, 0, 60), "yaw": 0.0})
	gh.embark_new_squad()
	var hut := Vector3(190, 0, 70)
	gen._house(hut, 8.0, 6.0, 0.0, 1.0, false, 0.0)
	var oc := world.spawn("vehicle", {"vkind": "orca", "team": 1, "owner": b, "pos": Vector3(190, 0, -70), "yaw": PI})
	oc.embark_new_squad()
	var hb := world.spawn("vehicle", {"vkind": "hummingbird", "team": 0, "owner": a, "pos": Vector3(-150, 0, 60), "yaw": 0.0})
	hb.embark_new_squad()
	if not world.settings.get("static", false):
		var hit := func(again: Callable) -> void:
			if not is_instance_valid(world) or not is_instance_valid(hb) or hb.gone or hb.hp <= 0.0:
				return
			if hb.fast_rope.on_rope.size() >= 2:
				hb.take_damage(hb.max_hp * 2.0, null)
			else:
				world.timer(0.25, true, true).timeout.connect(again.bind(again))
		world.timer(1.0, true, true).timeout.connect(func() -> void:
			hb.order_rope(Vector3(-150, 0, -20))
			hit.call(hit)
			gh.order_rope(yard)
			if b < 0:
				CommanderAI.new(world, 1).air.air_assault([oc], hut, Vector3(0, 0, 1))
			else:
				oc.order_rope(hut - Vector3(0, 0, CommanderAir.ROPE_SHORT), hut))
		for k in 10:
			world.timer(4.0 + k * 4.0, true, true).timeout.connect(func() -> void:
				if OS.has_environment("FL_DEBUG_ROPE"):
					print("ROPE t=%.0f ghosthawk=%s ph=%d aboard=%d on_rope=%d orca=%s ph=%d aboard=%d" % [world.time, gh.position.snapped(Vector3.ONE * 0.1), gh.lift_phase, gh.passengers.size(), gh.fast_rope.on_rope.size(), oc.position.snapped(Vector3.ONE * 0.1), oc.lift_phase, oc.passengers.size()]))


## every kind of bridge, side by side over one river from south to
## north: a rifle squad crosses where the footbridges are, a humvee
## and a tank are sent over at the same place and must go round
## by a road bridge (no vehicle sets a wheel on a footbridge)
func _bridges() -> void:
	var w: WaterMap = world.water
	var bend := func(z: float) -> float: return -40.0 + 4.0 * sin(z * 0.02)
	var pts := PackedVector3Array()
	var rz := -MapDims.HALF - 24.0
	while rz <= MapDims.HALF + 24.0:
		pts.append(Vector3(bend.call(rz), 0, rz))
		rz += 10.0
	w.rivers = [{"pts": pts, "w": 20.0}]
	for i in MapGen.BRIDGE_ROW.size():
		var bz := -105.0 + i * 30.0
		var cx: float = bend.call(bz)
		var kind: String = MapGen.BRIDGE_ROW[i]
		w.bridges.append([Vector3(cx + 15.0, 0, bz), Vector3(cx - 15.0, 0, bz), BridgeModels.half_width(kind), kind])
	w.paint_kinds()
	w.carve()
	world.nav.build_boat_grid(w)
	gen._spawn_bridges()
	var sq := r.spawn_squad("rifle_squad", 0, a, Vector3(-4, 0, 82), Vector3(-30, 0, 78))
	var hv: Vehicle = world.spawn("vehicle", {"vkind": "humvee", "team": 0, "owner": a, "pos": Vector3(8, 0, 66), "yaw": -PI * 0.5})
	var tk := world.spawn("vehicle", {"vkind": "tank", "team": 0, "owner": a, "pos": Vector3(8, 0, 88), "yaw": -PI * 0.5})
	if not world.settings.get("static", false):
		world.timer(1.0, true, true).timeout.connect(func() -> void:
			sq.order_move(Vector3(-80, 0, 75), Vector3(-1, 0, 0))
			hv.order_move(Vector3(-78, 0, 68))
			tk.order_move(Vector3(-82, 0, 86)))


## one road bridge over a river with no ford: bombed at the start, it
## drops its middle into the water and the humvee parked on it goes in
## too, and the rifle squad sent over is stuck on the near bank;
## engineers mend it and the squad crosses. Up the river, a second
## engineer team throws a field bridge across, and a humvee drives
## over it.
func _bridge_down() -> void:
	var bend := func(z: float) -> float: return MapGen._bridge_river_x(z)
	var cx := gen._bridge_river()
	var sq := r.spawn_squad("rifle_squad", 0, a, Vector3(-2, 0, 12), Vector3(-30, 0, 6))
	var fixers := r.spawn_squad("engineer_team", 0, a, Vector3(-2, 0, -12))
	var layers := r.spawn_squad("engineer_team", 0, a, Vector3(-8, 0, 66))
	var lost := world.spawn("vehicle", {"vkind": "humvee", "team": 0, "owner": a, "pos": Vector3(cx - 6.0, 0.06, 0.0), "yaw": -PI * 0.5})
	var hv: Vehicle = world.spawn("vehicle", {"vkind": "humvee", "team": 0, "owner": a, "pos": Vector3(8, 0, 80), "yaw": -PI * 0.5})
	lost.order_stop()
	var span: Structure = null
	for st: Structure in world.structures:
		if st.skind == StructureKind.BRIDGE:
			span = st
	if not world.settings.get("static", false):
		world.timer(1.0, true, true).timeout.connect(func() -> void:
			# (a stick of heavy bombs across the eastern span)
			for k in 9:
				world.combat.explode(Vector3(cx + 3.0 + (k % 3 - 1) * 1.5, 0.5, (k / 3 - 1) * 1.5), {"dmg": 220.0, "radius": 3.0, "struct_mult": 3.0, "size": 2.0, "team": -1}))
		world.timer(2.5, true, true).timeout.connect(func() -> void:
			sq.order_move(Vector3(-80, 0, 2), Vector3(-1, 0, 0))
			r.try_place(a, 0, "field_bridge", Vector3(bend.call(75.0), 0, 75.0), PI * 0.5, [layers]))
		world.timer(14.0, true, true).timeout.connect(func() -> void:
			fixers.order_work(span))
		world.timer(45.0, true, true).timeout.connect(func() -> void:
			sq.order_move(Vector3(-80, 0, 2), Vector3(-1, 0, 0))
			hv.order_move(Vector3(-80, 0, 76)))


## the same river and road bridge: Coalition engineers go out onto it,
## lay charges under its middle, pull back up the road with the rifle
## squad covering them, and blow it
func _bridge_blow() -> void:
	var cx := gen._bridge_river()
	var eng := r.spawn_squad("engineer_team", 0, a, Vector3(-2, 0, -12))
	var cover := r.spawn_squad("rifle_squad", 0, a, Vector3(-14, 0, 10), Vector3(-30, 0, 6))
	cover.order_defend(Vector3(-16, 0, 8), Vector3(-1, 0, 0))
	var span: Structure = null
	for st: Structure in world.structures:
		if st.skind == StructureKind.BRIDGE:
			span = st
	if not world.settings.get("static", false):
		world.timer(1.0, true, true).timeout.connect(func() -> void:
			eng.order_demolish(span))
	if OS.has_environment("FL_DEBUG_BRIDGE"):
		print("BRIDGEBLOW bridge at x=%.1f" % cx)


## the same road bridge, rigged by the Rebels and left to fire later:
## a Coalition engineer team rushes over it ahead of a rifle squad,
## finds the charges under the deck and cuts them away, and the
## squad follows them over a bridge that stays up
func _bridge_seize() -> void:
	gen._bridge_river()
	var eng := r.spawn_squad("engineer_team", 0, a, Vector3(-4, 0, -4))
	var sq := r.spawn_squad("rifle_squad", 0, a, Vector3(-2, 0, 12))
	var span: Structure = null
	for st: Structure in world.structures:
		if st.skind == StructureKind.BRIDGE:
			span = st
	span.charge = 1.0
	span.charge_team = 1
	span.armed = true
	if not world.settings.get("static", false):
		world.timer(1.0, true, true).timeout.connect(func() -> void:
			eng.order_move(Vector3(-70, 0, -2), Vector3(-1, 0, 0))
			sq.order_move(Vector3(-76, 0, 6), Vector3(-1, 0, 0)))


## the river with no bridge, only a ford: a humvee splashes across
## it at a wader's pace, then Coalition engineers pave it with stone
## from the FOB by the bank, and the humvee comes back over at
## nearly its pace on the road
func _stone_ford() -> void:
	var cx := gen._bridge_river(false, 0.0)
	gen._spawn("fob", Vector3(10, 0, 30), 0.0, 0, {"sname": r.next_fob_name(0), "built": true})
	var eng := r.spawn_squad("engineer_team", 0, a, Vector3(-6, 0, -8))
	var hv: Vehicle = world.spawn("vehicle", {"vkind": "humvee", "team": 0, "owner": a, "pos": Vector3(cx + 30.0, 0, 0), "yaw": -PI * 0.5})
	hv.order_stop()
	if not world.settings.get("static", false):
		world.timer(1.0, true, true).timeout.connect(func() -> void:
			hv.order_move(Vector3(cx - 30.0, 0, 0)))
		world.timer(30.0, true, true).timeout.connect(func() -> void:
			r.try_place(a, 0, "stone_ford", Vector3(cx, 0, 0), 0.0, [eng]))
		world.timer(100.0, true, true).timeout.connect(func() -> void:
			hv.order_move(Vector3(cx + 30.0, 0, 0)))


## the Coalition's commander holding the river: his engineers rig the
## road bridge to blow while it's quiet, and when a Rebel cell comes
## down the far bank for it he fires it in their faces, a rifle squad
## covering the bank. When the Rebels have pulled back and it's been
## quiet a while, he has it mended. (Only his bridge work runs: the squads
## are the scenario's, CommanderBridges.tick.)
func _bridge_ai() -> void:
	gen._bridge_river()
	gen._spawn("barracks", Vector3(40, 0, 70), 0.0, 0, {"built": true})  # (his base is up: CommanderBridges.tick)
	# (and a FOB by the river: the crossing is on his side of the map)
	gen._spawn("fob", Vector3(30, 0, 24), 0.0, 0, {"sname": r.next_fob_name(0), "built": true})
	r.spawn_squad("engineer_team", 0, a, Vector3(-8, 0, -10))
	r.spawn_squad("engineer_team", 0, a, Vector3(36, 0, 60))  # (the base's builders)
	var cover := r.spawn_squad("rifle_squad", 0, a, Vector3(-14, 0, 10), Vector3(-30, 0, 6))
	cover.order_defend(Vector3(-18, 0, 8), Vector3(-1, 0, 0))
	var cells := [r.spawn_squad("fighter_cell", 1, b, Vector3(-200, 0, -6))]
	if not world.settings.get("static", false):
		world.timer(2.0, true, true).timeout.connect(func() -> void:
			for c: Squad in cells:
				c.order_move(Vector3(20, 0, 0), Vector3(1, 0, 0)))
		world.timer(80.0, true, true).timeout.connect(func() -> void:
			for c: Squad in cells:
				c.order_move(Vector3(-240, 0, 0), Vector3(-1, 0, 0)))
		if a < 0:
			var cmdr := CommanderAI.new(world, 0)
			var look := func(again: Callable) -> void:
				if is_instance_valid(world) and world.winner < 0:
					cmdr.bridges.tick(cmdr._my_squads())
					world.timer(2.0, true, true).timeout.connect(again.bind(again))
			world.timer(2.0, true, true).timeout.connect(look.bind(look))


## the same river with no bridge over it: the Coalition's commander,
## meaning to attack across it, finds no way over and has his
## engineers throw a field bridge across from the FOB by the bank.
## (Only his crossing runs: the squads are the scenario's,
## CommanderBridges.cross_river.)
func _bridge_cross() -> void:
	gen._bridge_river(false)
	gen._spawn("fob", Vector3(0, 0, 30), 0.0, 0, {"sname": r.next_fob_name(0), "supply": 600.0, "built": true})
	r.spawn_squad("engineer_team", 0, a, Vector3(-6, 0, 22))
	if not world.settings.get("static", false) and a < 0:
		var cmdr := CommanderAI.new(world, 0)
		var look := func(again: Callable) -> void:
			if is_instance_valid(world) and world.winner < 0:
				cmdr.bridges.cross_river(cmdr._my_squads(), Vector3(-170, 0, 30))
				world.timer(2.0, true, true).timeout.connect(again.bind(again))
		world.timer(2.0, true, true).timeout.connect(look.bind(look))


## boats on the sea: a Coalition RHIB lands a squad on the coast the
## Rebels hold, its patrol ship covering it; Rebel boats come out to fight
func _naval() -> void:
	gen._lay_water()
	var w: WaterMap = world.water
	w.carve()
	world.nav.build_boat_grid(w)
	var dz := 70.0
	var dk := gen._spawn("dock", Vector3(w.coast_x(dz) - 9.0, 0, dz), -PI * 0.5, 0, {"built": true})
	if OS.has_environment("FL_DEBUG_WATER"):
		print("NAVALSC dock=%s rhib_at=%s" % [dk.position, Vector3(w.coast_x(dz) + 30.0, 0, dz - 10.0)])
		# (the beach as it's cut, up from the waterline: the ground, and the ground before the sea was cut into it)
		var cut := ""
		for up in range(0, 22, 2):
			var q := Vector3(w.coast_x(-45.0) - up, 0, -45.0)
			cut += " %d:%.2f/%.2f" % [up, world.ground_y(q) - WaterMap.LEVEL, world.terrain.landform.height(q) - WaterMap.LEVEL]
		print("NAVALSC beach above the sea (m up the sand: cut/uncut)" + cut)
	dk.built = true
	var rh := world.spawn("vehicle", {"vkind": "rhib", "team": 0, "owner": a, "pos": world.nav.nearest_boat(Vector3(w.coast_x(dz) + 30.0, 0, dz - 10.0)), "yaw": PI})
	var rq := r.spawn_squad("rifle_squad", 0, a, Vector3(w.coast_x(dz) - 20.0, 0, dz))
	for m in rq.members:
		rh.board(m)
	world.spawn("vehicle", {"vkind": "patrol_ship", "team": 0, "owner": a, "pos": world.nav.nearest_boat(Vector3(w.coast_x(30.0) + 60.0, 0, 30.0)), "yaw": PI})
	var sb := world.spawn("vehicle", {"vkind": "speedboat_hmg", "team": 1, "owner": b, "pos": world.nav.nearest_boat(Vector3(w.coast_x(-90.0) + 50.0, 0, -90.0)), "yaw": 0.0})
	var mb := world.spawn("vehicle", {"vkind": "motorboat", "team": 1, "owner": b, "pos": world.nav.nearest_boat(Vector3(w.coast_x(-110.0) + 30.0, 0, -110.0)), "yaw": 0.0})
	var bq := r.spawn_squad("fighter_cell", 1, b, Vector3(w.coast_x(-30.0) - 18.0, 0, -30.0))
	bq.order_defend(Vector3(w.coast_x(-30.0) - 18.0, 0, -30.0), Vector3(1, 0, 0))
	if not world.settings.get("static", false):
		world.timer(2.0, true, true).timeout.connect(func() -> void:
			# the beach up the coast from the Rebels' cell, under the patrol
			# ship's guns: an open boat run in on the cell itself is shot to
			# pieces by its rifles before it touches the sand (a raid lands
			# away from them too: NavalAI._launch)
			rh.order_move(Vector3(w.coast_x(40.0) - 4.0, 0, 40.0))
			sb.order_assault(Vector3(w.coast_x(40.0) + 40.0, 0, 40.0))
			mb.order_assault(Vector3(w.coast_x(20.0) + 25.0, 0, 20.0)))


## the warships (Warship): a Coalition battleship and cruiser with a
## torpedo boat ahead of them steam down the coast; CSAT's cruiser
## and two torpedo boats come up it to meet them. Ashore a Rebel
## fighter cell holds the beach the Coalition's scouts can see, for
## the big ships' guns. A torpedo action and a bombardment.
func _fleet() -> void:
	gen._lay_water()
	var fw: WaterMap = world.water
	fw.carve()
	world.nav.build_boat_grid(fw)
	var sea := func(z: float, off: float) -> Vector3:
		return world.nav.nearest_boat(Vector3(fw.coast_x(z) + off, 0, z), 60.0)
	var fleet := [["battleship", 0, 230.0, 75.0], ["cruiser", 0, 150.0, 70.0], ["torpedo_boat", 0, 80.0, 60.0],
		["cruiser_csat", 1, -230.0, 75.0], ["torpedo_boat_csat", 1, -140.0, 55.0], ["torpedo_boat_csat", 1, -170.0, 95.0]]
	var ships := []
	for f: Array in fleet:
		var tm := int(f[1])
		ships.append(world.spawn("vehicle", {"vkind": f[0], "team": tm, "owner": a if tm == 0 else b, "pos": sea.call(float(f[2]), float(f[3])), "yaw": 0.0 if tm == 0 else PI}))
	# the beach: a Rebel cell dug in on it, a Coalition scout team on
	# the headland up the coast who can see them
	var bz := -20.0
	var cell := r.spawn_squad("fighter_cell", 1, b, Vector3(fw.coast_x(bz) - 22.0, 0, bz))
	cell.order_defend(Vector3(fw.coast_x(bz) - 22.0, 0, bz), Vector3(1, 0, 0))
	var scouts := r.spawn_squad("recon_team" if Defs.SQUADS.has("recon_team") else "rifle_squad", 0, a, Vector3(fw.coast_x(60.0) - 30.0, 0, 60.0))
	scouts.order_defend(Vector3(fw.coast_x(60.0) - 30.0, 0, 60.0), Vector3(0, 0, -1))
	if not world.settings.get("static", false):
		world.timer(1.0, true, true).timeout.connect(func() -> void:
			for v: Vehicle in ships:
				if is_instance_valid(v) and not v.gone:
					v.order_assault(sea.call(-60.0 if v.team == 0 else 40.0, 70.0)))


## the AI's navies on their own (NavalAI): each side has a dock and
## a FOB full of supply beside it, the sea branch researched, and
## only its admiral thinking. What it builds and how it fights them.
func _navy() -> void:
	gen._lay_water()
	var nw: WaterMap = world.water
	nw.carve()
	world.nav.build_boat_grid(nw)
	for tm in 2:
		var z := 150.0 * (1.0 if tm == 0 else -1.0)
		gen._spawn("dock", Vector3(nw.coast_x(z) - 9.0, 0, z), -PI * 0.5, tm, {"built": true})
		gen._spawn("fob", Vector3(nw.coast_x(z) - 45.0, 0, z), 0.0, tm, {"sname": r.next_fob_name(tm), "supply": 6000.0, "built": true})
		for k: String in Defs.UPGRADES:
			var u: Dictionary = Defs.UPGRADES[k]
			if String(u.get("branch", "")) == "sea" and tm in u.teams and not world.rules.has_upgrade(tm, k):
				world.rules.apply_upgrade(tm, k)
	if not world.settings.get("static", false):
		var admirals := [CommanderAI.new(world, 0), CommanderAI.new(world, 1)]
		var think := func(again: Callable) -> void:
			if not is_instance_valid(world) or world.winner >= 0:
				return
			for c: CommanderAI in admirals:
				var sup := 0
				for st: Structure in c._my_structs("fob", true):
					sup += int(st.supply)
				NavalAI.produce(c, sup, 0)
				var boats := []
				for v: Vehicle in world.vehicles:
					if v.team == c.team and not v.gone and v.is_boat():
						boats.append(v)
				NavalAI.tick(c, boats)
			world.timer(1.0, true, true).timeout.connect(again.bind(again))
		world.timer(1.0, true, true).timeout.connect(think.bind(think))


## a rifle squad sent 120 m up to hold a hamlet, with the enemy
## reported about: it bounds there by teams and clears the houses
func _tactics() -> void:
	gen.doors_shut = 1
	gen._house(Vector3(-6, 0, -82), 8.0, 6.0, 0.0, 1.0, false, 0.0)
	gen._house(Vector3(9, 0, -84), 7.0, 6.0, 0.0, 1.0, false, 0.0)
	gen.doors_shut = -1
	for i in 4:
		gen._try("tree", Vector3(-30 + i * 2.5, 0, -40 - i * 4.0), 0.0, -1)
	gen._spawn("low_wall", Vector3(14, 0, -45), 0.0, -1, {"size": Vector3(4, 1, 0.5)})
	var tq := r.spawn_squad("rifle_squad", 0, a, Vector3(0, 0, -2))
	var tm := r.spawn_squad("mg_team", 0, a, Vector3(6, 0, 0))
	for q2: Variant in [tq, tm]:
		q2.alert_t = 1.0  # shots heard up ahead
		q2.heard.append([Vector3(-20, 0, -110), 1.0])
	if not world.settings.get("static", false):
		world.timer(1.5, true, true).timeout.connect(func() -> void:
			tq.alert_t = world.time
			tm.alert_t = world.time
			tq.order_defend(Vector3(0, 0, -80), Vector3(0, 0, -1))
			tm.order_defend(Vector3(14, 0, -76), Vector3(0, 0, -1)))


## a village between the lines, nobody's yet, its dump half full: a rifle
## squad goes up and takes it, then the village lorry runs the supply to
## FOB Alpha - until a Rebel cell comes to take it back
func _town() -> void:
	for i in 3:
		gen._house(Vector3(-24 + i * 13.0, 0, -32), 8.0, 6.0, 0.0, -1.0, false, 0.0)
	gen._house(Vector3(-16, 0, -6), 8.0, 6.0, 0.0, 1.0, false, 0.0)
	var tn := gen._town_dump(Vector3(4.7, 0, -19), Defs.yaw_of(Vector3(-1, 0, 0)), 0, "Testvale", Vector3(0, 0, -19))
	tn.supply = 100.0
	var road := PackedVector3Array()
	for i in 26:
		road.append(Vector3(0, 0, 100 - i * 9.0))
	world.roads[2] = [road]
	world._rebuild_roads()
	var tq := r.spawn_squad("rifle_squad", 0, a, Vector3(-6, 0, 40))
	var rq := r.spawn_squad("fighter_cell", 1, b, Vector3(10, 0, -150))
	if not world.settings.get("static", false):
		world.timer(1.0, true, true).timeout.connect(func() -> void:
			tq.order_defend(Vector3(0, 0, -19), Vector3(0, 0, -1)))
		world.timer(75.0, true, true).timeout.connect(func() -> void:
			if is_instance_valid(r) and is_instance_valid(world) and world.winner < 0:
				world.execute_cmd(b, {"t": "assault", "squads": [rq.sid], "pos": Vector3(0, 0, -19), "face": Vector3(0, 0, 1)}))


## a night attack (main.gd plays it at night): a rifle squad holds a line
## of walls with a mortar team behind it; two fighter cells creep up out
## of the dark. Men see a short way at night, so the first the squad
## knows is the muzzle flashes; then the commander has the mortar put
## star shells up over them, and in the flares' light the cells are
## seen - and shot - as far off as by day. One cell starts 52 m out:
## by day the squad would see it from the walls; at night only a flare
## shows it (tests/flares.test.mjs).
func _flares() -> void:
	for i in 5:
		gen._spawn("low_wall", Vector3(-8 + i * 4.1, 0, -4), 0.0, -1, {"size": Vector3(4, 1, 0.5)})
	gen._woods(Vector3(-34, 0, -36), 9)
	gen._house(Vector3(26, 0, -30), 8.0, 6.0, 0.0, 1.0, false, 0.0)
	for i in 4:
		gen._try("tree", Vector3(-4 + i * 7.0, 0, -70 - i * 2.5), 0.0, -1)
	var line := r.spawn_squad("rifle_squad", 0, a, Vector3(0, 0, -1))
	var mortar := r.spawn_squad("mortar_team", 0, a, Vector3(4, 0, 46))
	var near := r.spawn_squad("fighter_cell", 1, b, Vector3(-6, 0, -52))
	var far := r.spawn_squad("fighter_cell", 1, b, Vector3(16, 0, -125))
	if not world.settings.get("static", false):
		world.timer(1.0, true, true).timeout.connect(func() -> void:
			line.order_defend(Vector3(0, 0, -2), Vector3(0, 0, -1))
			mortar.order_defend(Vector3(4, 0, 46), Vector3(0, 0, -1)))
		world.timer(4.0, true, true).timeout.connect(func() -> void:
			if is_instance_valid(world) and world.winner < 0:
				world.execute_cmd(b, {"t": "assault", "squads": [near.sid, far.sid], "pos": Vector3(0, 0, -2), "face": Vector3(0, 0, 1)}))
		if a < 0:
			# the Coalition's commander, for its fire missions only: the
			# squads are the scenario's (CommanderIllumination.illuminate)
			var cmdr := CommanderAI.new(world, 0)
			var look := func(again: Callable) -> void:
				if is_instance_valid(world) and world.winner < 0:
					cmdr.illumination.illuminate(cmdr._my_squads())
					world.timer(2.0, true, true).timeout.connect(again.bind(again))
			world.timer(2.0, true, true).timeout.connect(look.bind(look))


## what burns and how it spreads: a wood, a hedgerow, a crate dump, parked
## cars, a watchtower and a house, a fighter cell dug in among them. The
## edge of the wood, the hedge and the crates are alight from the start,
## and a rifle squad comes up to find the cell burnt out of its cover.
func _fire() -> void:
	gen._woods(Vector3(-22, 0, -30), 12)
	for i in 6:
		gen._spawn("low_wall", Vector3(-4 + i * 4.1, 0, -18), 0.0, -1, {"size": Vector3(4, 1, 0.9), "variant": 1})
	var cr := gen._spawn("crates", Vector3(12, 0, -26), 0.3, -1, {"variant": 1})
	gen._spawn("crates", Vector3(15, 0, -23.5), -0.2, -1, {"variant": 0})
	gen._spawn("car", Vector3(20, 0, -29), PI * 0.5, -1, {"variant": 1})
	gen._spawn("car", Vector3(24, 0, -29.5), PI * 0.5, -1, {"variant": 3})
	gen._spawn("watchtower", Vector3(5, 0, -33), 0.0, 1)
	gen._house(Vector3(32, 0, -44), 8.0, 6.0, 0.0, 1.0, false, 0.0)
	var cell := r.spawn_squad("fighter_cell", 1, b, Vector3(-14, 0, -26))
	cell.order_defend(Vector3(-14, 0, -24), Vector3(0, 0, 1))
	r.spawn_squad("rifle_squad", 0, a, Vector3(0, 0, 30), Vector3(0, 0, 0))
	# the upwind edge of the wood: the wind carries it through the trees
	var trees: Array = world.structures.filter(func(st: Variant) -> bool: return st.skind == StructureKind.TREE)
	trees.sort_custom(func(p: Variant, q: Variant) -> bool: return p.position.dot(Fires.WIND) < q.position.dot(Fires.WIND))
	for i in mini(2, trees.size()):
		world.fires.ignite(trees[i], 0.6)
	for st in world.structures:
		if st.skind == StructureKind.LOW_WALL and st.position.x < 0.0:
			world.fires.ignite(st, 0.5)
		if st.skind == StructureKind.ROOF:
			world.fires.ignite(st, 0.4)
	world.fires.ignite(cr, 0.8)
	world.fires.start_patch(Vector3(2, 0, -24), 2.5, 22.0, 0)


## what fire and destruction do, set going on cue: a tank knocked out
## with its magazine whole (it burns and cooks off), a technical
## brewing up on the grass (its fuel runs out burning), a house's
## roof alight with another house downwind of it (firebrands), and a
## third house that loses a wall (it comes down in its dust), and a
## truck parked downwind of the tank (the heat off the wreck sets it going)
func _burn() -> void:
	var tank: Vehicle = world.spawn("vehicle", {"vkind": "old_tank", "team": 1, "owner": b, "pos": Vector3(-10, 0, -10), "yaw": 0.4})
	tank.brew_up_next = -1
	world.spawn("vehicle", {"vkind": "fia_truck", "team": 1, "owner": b, "pos": Vector3(-10, 0, -10) + Fires.WIND * 7.0, "yaw": 0.4})
	var tech: Vehicle = world.spawn("vehicle", {"vkind": "technical", "team": 1, "owner": b, "pos": Vector3(12, 0, -12), "yaw": -0.3})
	gen._house(Vector3(-6, 0, -40), 8.0, 6.0, 0.0, 1.0, false, 0.0, [], false, {"pitched": true})
	gen._house(Vector3(-6, 0, -40) + Fires.WIND * 15.0, 8.0, 6.0, 0.0, 1.0, false, 0.0, [], false, {"pitched": true})
	gen._house(Vector3(22, 0, -36), 8.0, 6.0, 0.0, 1.0, false, 0.0)
	r.spawn_squad("rifle_squad", 0, a, Vector3(0, 0, 30), Vector3(0, 0, 0))
	var cue := func(secs: float, f: Callable) -> void:
		world.timer(secs, true, false, true).timeout.connect(func() -> void:
			if is_instance_valid(world) and world.winner < 0:
				f.call())
	cue.call(1.0, func() -> void:
		if is_instance_valid(tank) and not tank.gone:
			tank.take_damage(tank.max_hp * 1.2, null)
		if is_instance_valid(tech) and not tech.gone:
			tech.take_damage(tech.max_hp * 1.2, null))
	for st in world.structures:
		if st.skind == StructureKind.ROOF and Defs.flat(st.position - Vector3(-6, 0, -40)).length() < 4.0:
			world.fires.ignite(st, 0.8)
	# (and two rockets burst on its face either side, holing it)
	cue.call(2.5, func() -> void:
		for at: Vector3 in [Vector3(26.6, 1.5, -35.6), Vector3(19.4, 1.8, -32.6)]:
			world.combat.explode(at, {"dmg": 110.0, "radius": 4.0, "struct_mult": 2.0, "size": 1.0, "team": -1})
		# (and a mortar bomb comes down through the roof of the house downwind)
		var inside: Vector3 = Vector3(-6, 0, -40) + Fires.WIND * 15.0 + Vector3(1.2, 0.3, 1.0)
		world.combat.explode(inside, {"dmg": 150.0, "radius": 4.0, "struct_mult": 2.0, "size": 1.3, "team": -1}))
	cue.call(4.0, func() -> void:
		for st in world.structures:
			if st.skind == StructureKind.HOUSE_WALL and not st.gone and Defs.flat(st.position - Vector3(22, 0, -33)).length() < 3.0:
				st.take_damage(st.hp + 1.0, null)
				break)


## everything that goes off but isn't a shell in the ground, side by side, over
## and over: rounds against a tank's armour, shells bursting in the air, a
## wreck's ammunition roaring out of its hatch, and a house brought down wall
## by wall
func _strikes() -> void:
	var tank: Vehicle = world.spawn("vehicle", {"vkind": "tank", "team": 0, "owner": a, "pos": Vector3(-14, 0, -12), "yaw": 0.9})
	var hulk: Vehicle = world.spawn("vehicle", {"vkind": "old_tank", "team": 1, "owner": b, "pos": Vector3(2, 0, -16), "yaw": 0.5})
	hulk.brew_up_next = -1
	gen._house(Vector3(20, 0, -20), 9.0, 7.0, 0.0, 1.0, false, 0.0)
	r.spawn_squad("rifle_squad", 0, a, Vector3(0, 0, 40), Vector3(0, 0, 0))
	var cue := func(first: float, every: float, times: int, f: Callable) -> void:
		for i: int in times:
			world.timer(first + every * i, true, false, true).timeout.connect(func() -> void:
				if is_instance_valid(world) and world.winner < 0:
					f.call(i))
	cue.call(1.0, 4.0, 8, func(i: int) -> void:
		var side := Vector3(-0.4, 0, 1).normalized()
		world.fx_event([Fx.EXPLODE, tank.position + Vector3(-1.2 + 0.8 * (i % 4), 1.5, 1.9), 1.0, "he", true, side]))
	cue.call(2.0, 3.0, 10, func(i: int) -> void:
		world.fx_event([Fx.EXPLODE, Vector3(-22 + 9 * (i % 4), 15.0 + 4.0 * (i % 3), -30), 1.0, "he"]))
	cue.call(1.5, 1.0, 1, func(_i: int) -> void: hulk.take_damage(hulk.max_hp * 1.2, null))
	cue.call(3.0, 3.0, 8, func(_i: int) -> void:
		# (the wall nearest the camera first)
		var next: Structure = null
		for st: Structure in world.structures:
			if st.skind == StructureKind.HOUSE_WALL and not st.gone and Defs.flat(st.position - Vector3(20, 0, -20)).length() < 7.0:
				if next == null or st.position.z > next.position.z:
					next = st
		if next:
			next.take_damage(next.hp + 1.0, null))


## what a minute's shelling does to a field, to look at: a barrage
## walks across a meadow between a wood and a farm wall, field-gun
## shells with heavy shells and mortar bombs among them, more than two
## hundred, and a napalm drop burns the far corner. By the end the
## middle is turned right over, the holes running together, the edges
## spattered with thrown earth and the grass there buried
## (shell_landed in the counters; BattleScars draws it)
func _shelling() -> void:
	gen._woods(Vector3(-46, 0, -20), 10)
	for i: int in 6:
		gen._spawn("low_wall", Vector3(30, 0, -36 + i * 4.1), PI * 0.5, -1, {"size": Vector3(4, 1, 0.5)})
	var shells := 220
	var fired := [0]
	var salvo := func(again: Callable) -> void:
		if not is_instance_valid(world) or world.winner >= 0 or fired[0] >= shells:
			return
		for k: int in 4:
			var t := float(fired[0]) / float(shells)
			# (the barrage's aim walks forward as it goes, and wanders)
			var aim := Vector3(-4.0 + 8.0 * sin(t * 5.0), 0, -34.0 + 40.0 * t)
			var at := aim + Vector3(world.rng.randfn(0.0, 9.0), 0, world.rng.randfn(0.0, 7.0))
			var roll := world.rng.randf()
			var size := 2.4 if roll < 0.15 else (1.0 if roll < 0.45 else 1.5)
			at.y = world.ground_y(at)
			world.combat.explode(at, {"dmg": 80.0 * size, "radius": 3.0 + 2.0 * size, "size": size, "team": -1})
			world.stat("shell_landed")
			fired[0] += 1
		world.timer(0.8, true, true).timeout.connect(again.bind(again))
	world.timer(1.0, true, true).timeout.connect(salvo.bind(salvo))
	# (on the flank the barrage doesn't reach, so its burnt ground stays to be seen)
	world.timer(40.0, true, true).timeout.connect(func() -> void:
		if is_instance_valid(world) and world.winner < 0:
			for at: Vector3 in [Vector3(22, 0, 2), Vector3(25, 0, 9), Vector3(19, 0, 13)]:
				at.y = world.ground_y(at)
				world.combat.explode(at, {"dmg": 60.0, "radius": 6.0, "size": 2.2, "vfx": "fuel", "team": -1}))


## what it is to be shot at, for the player's own man on foot (UnderFire;
## --play --drop=0,0 --pilot-view=Eyes, his hands held off the triggers).
## Once he's down two machine guns across the field work on him, each round
## laid where it's wanted: a few wide of him, a burst round his ears, one into
## the ground at his feet, one that hits him and one that hits him badly;
## then a shell well off and one close. With no player a rifleman stands in.
func _underfire() -> void:
	var guns: Array[Soldier] = []
	for x: float in [-16.0, 13.0]:
		gen._spawn("sandbags", Vector3(x, 0, -60), 0.0, 1, {"size": Vector3(4, 1, 0.9)})
		guns.append(world.spawn("soldier", {"utype": "pk_gunner", "team": 1, "owner": b, "pos": Vector3(x, 0, -61.5), "yaw": PI,
			"name": "G%d" % guns.size(), "dpose": [Soldier.Post.CROUCH, Soldier.Act.IDLE, 0, 0.0]}))
	gen._spawn("low_wall", Vector3(-7, 0, -5), 0.0, -1, {"size": Vector3(4, 1, 0.5)})
	var stand_in: Soldier = world.spawn("soldier", {"utype": "rifleman", "team": 0, "owner": a, "pos": Vector3(9, 0, 4), "yaw": 0.0,
		"name": "S", "dpose": [Soldier.Post.STAND, Soldier.Act.IDLE, 0, 0.0]})
	# [when, what, and for a round: how far to his right, and how high, it goes
	# by; for one into the ground, how far to his right and in front of him]
	var acts := []
	for one: Array in [[2.0, -3.2], [2.7, 2.1], [3.3, -1.2], [3.8, 0.7]]:
		acts.append([one[0], "by", one[1], 0.15])
	for i in 14:
		acts.append([5.5 + i * 0.085, "by", 1.6 * sin(i * 1.9) + 0.4, 0.35 * cos(i * 2.3)])
	for i in 9:
		acts.append([8.0 + i * 0.1, "ground", -2.2 + i * 0.5, 3.4 - 0.15 * i])
	acts.append([10.4, "hit", 0.28, 0.0])
	for i in 10:
		acts.append([11.0 + i * 0.09, "by", 1.3 * cos(i * 2.1), 0.3])
	acts.append([13.2, "hit", 0.42, 0.0])
	acts.append([17.5, "shell", 9.0, 33.0])
	acts.append([20.0, "shell", 3.0, 7.5])
	var at := [0, -1.0]  # which is next, and when he came down
	var go := func(again: Callable) -> void:
		if not is_instance_valid(world) or world.winner >= 0 or int(at[0]) >= acts.size():
			return
		world.timer(0.03, true, true).timeout.connect(again.bind(again))
		var him: Soldier = null
		for s: Soldier in world.soldiers:
			if s.ctl_peer != 0 and s.life == Soldier.Life.ALIVE and not CommanderBody.in_air(s):
				him = s
		if him == null and world.time > 25.0:
			him = stand_in
		if him == null:
			return
		if float(at[1]) < 0.0:
			at[1] = world.time
		while int(at[0]) < acts.size() and world.time - float(at[1]) >= float(acts[at[0]][0]):
			_under_fire(him, guns[int(at[0]) % 2], acts[at[0]])
			at[0] = int(at[0]) + 1
	world.timer(1.0, true, true).timeout.connect(go.bind(go))


## One of `_underfire`'s rounds or shells at `him`, from `gun`.
func _under_fire(him: Soldier, gun: Soldier, act: Array) -> void:
	var w: Dictionary = Defs.WEAPONS["gpmg"]
	var eye := CommanderBody.eye(him)
	var muzzle := gun.position + Vector3(0, 1.1, 0.6)
	var right := Defs.flat(eye - muzzle).normalized().cross(Vector3.UP) * -1.0
	var x: float = act[2]
	var y: float = act[3]
	match String(act[1]):
		"by":
			var past := eye + right * x + Vector3.UP * y
			world.combat.fire_bullet(gun, muzzle, past + (past - muzzle).normalized() * 30.0, null, w, 1.0, 1.0)
			world.stat("underfire_by")
		"ground":
			var spot := him.position + right * x + Defs.flat(muzzle - eye).normalized() * y
			spot.y = world.ground_y(spot)
			world.combat.fire_bullet(gun, muzzle, spot + (spot - muzzle).normalized() * 0.5, null, w, 1.0, 1.0)
			world.stat("underfire_ground")
		"hit":
			world.combat.fire_bullet(gun, muzzle, him.center_point(), him, w, 1.0, x * him.max_hp / float(w.dmg))
			world.stat("underfire_hit")
		"shell":
			var burst := him.position + right * x + Defs.flat(muzzle - eye).normalized() * y
			burst.y = world.ground_y(burst)
			world.combat.explode(burst, {"dmg": 4.0, "radius": 5.0, "size": 1.3, "team": -1})
			world.stat("underfire_shell")


## every kind of smoke and dust side by side, set off on cue, to look
## at: from the left a hand grenade's burst, a mortar bomb's and a
## heavy shell's on open ground, a house whose roof is alight and
## whose end wall comes down, a technical brewing up, and a smoke
## grenade's screen. A rifle squad stands well back.
func _smoke() -> void:
	var tech: Vehicle = world.spawn("vehicle", {"vkind": "technical", "team": 1, "owner": b, "pos": Vector3(16, 0, -20), "yaw": -0.3})
	gen._house(Vector3(2, 0, -24), 8.0, 6.0, 0.0, 1.0, false, 0.0, [], false, {"pitched": true})
	r.spawn_squad("rifle_squad", 0, a, Vector3(0, 0, 40), Vector3(0, 0, 0))
	for st in world.structures:
		if st.skind == StructureKind.ROOF:
			world.fires.ignite(st, 0.8)
	var cue := func(secs: float, f: Callable) -> void:
		world.timer(secs, true, false, true).timeout.connect(func() -> void:
			if is_instance_valid(world) and world.winner < 0:
				f.call())
	var burst := func(at: Vector3, dmg: float, size: float) -> void:
		world.combat.explode(at, {"dmg": dmg, "radius": 2.0 + size * 2.5, "size": size, "team": -1})
	cue.call(1.0, func() -> void:
		if is_instance_valid(tech) and not tech.gone:
			tech.take_damage(tech.max_hp * 1.2, null)
		world.spawn("projectile", {"ptype": ProjectileKind.SMOKE, "team": 0, "pos": Vector3(30, 0.2, -18), "vel": Vector3.ZERO, "fuse": 0.0}))
	cue.call(2.0, burst.bind(Vector3(-14, 0, -18), 150.0, 1.3))
	cue.call(3.0, burst.bind(Vector3(-24, 0, -22), 300.0, 2.5))
	cue.call(4.0, burst.bind(Vector3(-32, 0, -16), 60.0, 0.5))
	cue.call(3.5, func() -> void:
		# the house's east end wall comes down
		for st in world.structures:
			if st.skind == StructureKind.HOUSE_WALL and not st.gone and absf(st.position.x - 6.0) < 0.5:
				st.take_damage(st.hp + 1.0, null)
				break)
	cue.call(9.0, burst.bind(Vector3(-14, 0, -18), 150.0, 1.3))


## a fighter cell holed up in a house (doors shut); a rifle squad sent to clear it
func _breach() -> void:
	gen.doors_shut = 1
	gen._house(Vector3(0, 0, -30), 8.0, 6.0, 0.0, 1.0, false, 0.0)
	gen._house(Vector3(14, 0, -32), 7.0, 6.0, 0.0, 1.0, false, 0.0)
	gen.doors_shut = -1
	var hq := r.spawn_squad("fighter_cell", 1, b, Vector3(0, 0, -30))
	hq.order_defend(Vector3(0, 0, -30), Vector3(0, 0, 1))
	for i in 3:
		gen._spawn("low_wall", Vector3(-8 + i * 4.2, 0, -8), 0.0, -1, {"size": Vector3(4, 1, 0.5)})
	for i in 4:
		gen._try("tree", Vector3(-16 + i * 1.5, 0, -14 - i * 3.0), 0.0, -1)
	var sqb := []
	for i in 2:
		sqb.append(r.spawn_squad("rifle_squad", 0, a, Vector3(-8 + i * 16, 0, 2)))
	sqb.append(r.spawn_squad("mg_team", 0, a, Vector3(0, 0, 4)))
	if not world.settings.get("static", false):
		var ids2 := []
		for sq: Variant in sqb:
			ids2.append(sq.sid)
		world.execute_cmd(a, {"t": "assault", "squads": ids2, "pos": Vector3(0, 0, -30), "face": Vector3(0, 0, -1)})


## high places to fight from (Vantage): the parish church's tower, a
## clock tower, a water tower and a radar mast, hedges across the
## ground beyond them. A Coalition squad is sent up the clock tower; a
## gun team holding by the water tower puts its gunner up it of its own
## accord, and a squad holding behind a flat-roofed house puts a man up
## the ladder on its back wall. A Rebel cell lies out past the hedges, further than a man on
## the ground sees, but not a man up the clock tower.
func _towers() -> void:
	gen._church(Vector3(-42, 0, 14), 0.0, BuildingMaterials.HOUSE.find("church"), Vector3(8.0, 6.5, 23.0))
	var ct := gen._spawn("clocktower", Vector3(0, 0, 20), 0.0, -1, {"size": Vector3(Vantage.CLOCK_W + 0.3, 21.0, Vantage.CLOCK_W + 0.3), "variant": 1})
	gen._spawn("water_tower", Vector3(30, 0, 30), 0.0, -1, {"size": Vector3(5.6, 13.7, 5.6)})
	gen._spawn("radar", Vector3(44, 0, -6), 0.0, -1, {"size": Vector3(5.6, 17.0, 5.6)})
	for i in 7:
		gen._spawn("low_wall", Vector3(-36 + i * 12, 0, -14), 0.0, -1, {"size": Vector3(11, 1.0, 0.9), "variant": 1})
	# a two-storey house with a flat roof and a ladder up its back wall
	gen._house(Vector3(-14, 0, 44), 8.0, 7.0, 0.0, 1.0, false, 0.0, [], false, {"storeys": 2, "flat": true})
	gen._spawn("roof_ladder", Vector3(-14, 0, 44), 0.0, -1, {"size": Vector3(8.0, BuildingStoreys.GROUND + BuildingStoreys.STOREY, 7.0)})
	var up := r.spawn_squad("rifle_squad", 0, a, Vector3(0, 0, 36))
	var gun := r.spawn_squad("mg_team", 0, a, Vector3(32, 0, 40))
	# and a squad holding behind the house: one of its men goes up the ladder
	var yard := r.spawn_squad("rifle_squad", 0, a, Vector3(-12, 0, 56))
	yard.order_defend(Vector3(-12, 0, 56), Vector3(0, 0, -1))
	gun.order_defend(Vector3(32, 0, 38), Vector3(0, 0, -1))
	var far := r.spawn_squad("fighter_cell", 1, b, Vector3(6, 0, -76))
	far.order_defend(Vector3(6, 0, -76), Vector3(0, 0, 1))
	if not world.settings.get("static", false):
		world.execute_cmd(a, {"t": "enter", "squads": [up.sid], "target": ct.eid})


## a fighter cell holed up in the parish church (its doors shut); two
## rifle squads and a gun team sent to clear it, one squad coming up
## the road to the west door under the tower, the other round to the
## south porch
func _church() -> void:
	gen.doors_shut = 1
	var cc := Vector3(0, 0, -40)
	gen._church(cc, PI, BuildingMaterials.HOUSE.find("church"), Vector3(8.0, 6.5, 23.0))
	gen.doors_shut = -1
	var cell2 := r.spawn_squad("fighter_cell", 1, b, cc + Vector3(0, 0, -1))
	cell2.order_defend(cc, Vector3(0, 0, 1))
	for i in 3:
		gen._spawn("low_wall", Vector3(-6 + i * 4.2, 0, -12), 0.0, -1, {"size": Vector3(4, 1, 0.5)})
	for i in 3:
		gen._try("tree", Vector3(22 + i * 1.5, 0, -14 - i * 2.5), 0.0, -1)
	var sqc := [r.spawn_squad("rifle_squad", 0, a, Vector3(-2, 0, 4)), r.spawn_squad("rifle_squad", 0, a, Vector3(26, 0, 0)),
		r.spawn_squad("mg_team", 0, a, Vector3(8, 0, 6))]
	if not world.settings.get("static", false):
		# each squad its own way in
		world.execute_cmd(a, {"t": "assault", "squads": [sqc[0].sid, sqc[2].sid], "pos": cc + Vector3(0, 0, 14), "face": Vector3(0, 0, -1)})
		world.execute_cmd(a, {"t": "assault", "squads": [sqc[1].sid], "pos": cc + Vector3(10, 0, 5), "face": Vector3(-1, 0, 0)})


## a house on two floors with a wing out of the back (as the town
## plans the bigger ones), and a charge that blows in one of its
## front walls: the floor above comes down with the roof over it,
## the wing, on one floor, stands
func _storeys() -> void:
	var plan := {"storeys": 2, "wing": [0, 2, 4.4, false], "seed": 7}
	var ent: Array[Vector3] = []
	gen._house(Vector3(0, 0, -30), 11.2, 8.0, 0.0, 1.0, false, 0.0, ent, false, plan)
	gen._spawn_late()
	r.spawn_squad("rifle_squad", 0, a, Vector3(0, 0, 10))
	r.spawn_squad("fighter_cell", 1, b, Vector3(0, 0, -160))
	world.timer(3.0, true, true).timeout.connect(func() -> void:
		if is_instance_valid(world):
			world.combat.explode(Vector3(-4.2, 0.6, -34.6), {"dmg": 500.0, "radius": 1.6, "struct_mult": 3.0, "size": 1.2, "team": -1}))


## men out of the camera's sight (UnitSilhouette): a rifle squad and a
## tank waiting behind two houses, an MG team under the trees of a
## wood, and a Rebel cell behind a third house, seen from the side by
## an AT team out on the flank. Everyone holds his fire, so the
## picture keeps.
func _hidden() -> void:
	gen._house(Vector3(-14, 0, -20), 8.0, 6.0, 0.0, 1.0, false, 0.0)
	gen._house(Vector3(-30, 0, -18), 8.0, 6.0, 0.0, 1.0, false, 0.0)
	gen._house(Vector3(24, 0, -53), 8.0, 6.0, 0.0, 1.0, false, 0.0)
	gen._woods(Vector3(14, 0, -22), 30)
	var held: Array[Squad] = []
	held.append(r.spawn_squad("rifle_squad", 0, a, Vector3(-14, 0, -26.5)))
	held.append(r.spawn_squad("mg_team", 0, a, Vector3(14, 0, -22)))
	held.append(r.spawn_squad("at_team", 0, a, Vector3(54, 0, -60)))
	held.append(r.spawn_squad("fighter_cell", 1, b, Vector3(24, 0, -61)))
	for sq in held:
		for m: Soldier in sq.members:
			m.roe = Soldier.Roe.HOLD
		sq.order_stop()
	var held_tank: Vehicle = world.spawn("vehicle", {"vkind": "tank", "team": 0, "owner": a, "pos": Vector3(-30, 0, -25), "yaw": 0.0})
	held_tank.roe = Soldier.Roe.HOLD
	held_tank.order_stop()


## grenade drill: frags with all sorts of fuses land among a squad
## crowded round a wounded man (the reflexes, over and over)
func _gdrill() -> void:
	gen._spawn("low_wall", Vector3(8, 0, -2), 0.0, -1, {"size": Vector3(4, 1, 0.5)})
	var gq := r.spawn_squad("rifle_squad", 0, a, Vector3(0, 0, 0))
	gq.order_defend(Vector3(0, 0, 0), Vector3(0, 0, -1))
	for di in 2:
		var tm: Soldier = world.spawn("soldier", {"utype": "rifleman", "team": 0, "owner": a, "pos": Vector3(1.2 - di * 2.4, 0, 0.6), "yaw": 0.0, "name": "W%d" % di})
		tm.call_deferred("_go_down")
	for gi in 14:
		world.timer(4.0 + gi * 4.5, true, true).timeout.connect(func() -> void:
			if not is_instance_valid(world) or world.winner >= 0:
				return
			# by one of the wounded if any are still lying there, else among the squad
			var c := Vector3.INF
			var hurt := []
			var up := []
			for s in world.soldiers:
				if s.team == 0 and s.life == Soldier.Life.DOWNED:
					hurt.append(s)
				elif s.team == 0 and s.life == Soldier.Life.ALIVE:
					up.append(s)
			if not hurt.is_empty():
				c = hurt[world.rng.randi() % hurt.size()].position
			elif not up.is_empty():
				c = up[world.rng.randi() % up.size()].position
			else:
				return
			var off := Vector3(world.rng.randf_range(-1.5, 1.5), 0, world.rng.randf_range(-1.5, 1.5))
			world.spawn("projectile", {"ptype": ProjectileKind.FRAG, "team": 1, "pos": c + off + Vector3(0, 0.3, 0), "vel": Vector3(0, 0.5, 0), "thrower": 0,
				"fuse": world.rng.randf_range(1.2, 3.4)}))


## active protection: a Slammer UP (charges all round) and, well out of
## its sight, a T-140 Angara (charges across the way its turret faces),
## each holding its fire while rockets and missiles come at it from the
## front, the flank, the rear and above, one at a time and in volleys.
## Two men stand where no man should, by the Slammer's flank; an ammo
## truck comes up at the end and reloads it. (static: no rounds are
## fired, the truck stays where it is.)
func _aps() -> void:
	var sl: Vehicle = world.spawn("vehicle", {"vkind": "slammer_up", "team": 0, "owner": a, "pos": Vector3(-20, 0, 0), "yaw": 0.0})
	var an: Vehicle = world.spawn("vehicle", {"vkind": "angara", "team": 1, "owner": b, "pos": Vector3(150, 0, 0), "yaw": PI})
	var at_truck: Vehicle = world.spawn("vehicle", {"vkind": "hemtt_ammo", "team": 0, "owner": a, "pos": Vector3(-20, 0, 60), "yaw": 0.0})
	for tk: Vehicle in [sl, an, at_truck]:
		tk.order_stop()
		tk.set_standing("roe", 2)
		# (their smoke dischargers are empty, so neither crew answers a
		# launch with a wall of smoke and a dash for cover: each sits where
		# it is and its protection is all that's between it and the round)
		tk.smoke_left = 0
	for bi in 2:
		world.spawn("soldier", {"utype": "rifleman", "team": 0, "owner": a, "pos": Vector3(-27.5, 0, 1.0 - bi * 2.0), "yaw": PI * 0.5, "name": "B%d" % bi})
	if not world.settings.get("static", false):
		# [when, what, whose, from, at whom]
		var shots := [
			[3.0, "rocket", 1, Vector3(-20, 1.6, -55), sl],  # head on: shot down
			[6.0, "rocket", 1, Vector3(-75, 1.6, 0), sl],  # a pair from the flank: the first is shot down,
			[6.3, "rocket", 1, Vector3(-75, 1.6, 2), sl],  # the second is on the armour before the next charge is up
			[10.0, "atgm", 1, Vector3(-20, 1.6, 95), sl],  # a missile over the back deck: all round, and up
			[14.0, "recoilless", 1, Vector3(20, 1.6, 40), sl],  # the last charge
			[16.0, "rocket", 1, Vector3(-20, 1.6, -55), sl],  # and nothing left for this one
			[34.0, "rocket", 1, Vector3(-20, 1.6, -55), sl],  # reloaded: shot down
			[4.0, "rocket", 0, Vector3(150, 1.6, 55), an],  # head on: shot down
			[8.0, "rocket", 0, Vector3(150, 1.6, -55), an],  # from behind, where it has nothing
			[12.0, "atgm", 0, Vector3(150, 1.6, 95), an],  # diving on the roof: nothing there either
		]
		for sh: Array in shots:
			world.timer(float(sh[0]), true, true).timeout.connect(func() -> void:
				var tgt: Vehicle = sh[4]
				if not is_instance_valid(world) or not is_instance_valid(tgt) or tgt.gone:
					return
				var from: Vector3 = sh[3]
				from.y += world.ground_y(from)
				var aim := tgt.center_point()
				var kind := String(sh[1])
				var dir := (aim - from).normalized()
				if kind == "atgm":
					world.spawn("projectile", {"ptype": kind, "team": int(sh[2]), "pos": from, "vel": (dir + Vector3(0, 0.3, 0)).normalized() * 26.0, "thrower": 0, "tgt": tgt.eid, "target": aim})
				else:
					world.spawn("projectile", {"ptype": kind, "team": int(sh[2]), "pos": from, "vel": dir * (90.0 if kind == "recoilless" else 60.0), "thrower": 0}))
		world.timer(18.0, true, true).timeout.connect(func() -> void:
			if is_instance_valid(world) and is_instance_valid(at_truck) and not at_truck.gone:
				at_truck.order_move(Vector3(-20, 0, 9)))


## fire missions to watch being aimed and coming down: a Coalition
## mortar pit, a mortar team and a self-propelled howitzer behind a
## hedge of trees, and across the valley a Rebel trench line, a bunker
## behind it and men in the open on its flank. Unless static, a
## commander (FireMissionDemo) lays the 155s open over the field, the
## howitzer converged on the bunker and a linear sheaf on the trench.
func _firemission() -> void:
	gen._woods(Vector3(-70, 0, 60), 9)
	gen._woods(Vector3(75, 0, 45), 7)
	gen._woods(Vector3(-60, 0, -125), 8)
	gen._trench_line(Vector3(-30, 0, -88), Vector3(30, 0, -88), 1)
	gen._spawn("bunker", Vector3(8, 0, -112), PI, 1)
	gen._spawn("sandbags", Vector3(-48, 0, -66), 0.2, 1)
	var pit := gen._spawn("mortar_pit", Vector3(0, 0, 40), 0.0, 0)
	r.spawn_squad("rifle_squad", 0, a, Vector3(4, 0, 44))
	r.spawn_squad("mortar_team", 0, a, Vector3(-22, 0, 36))
	var how: Vehicle = world.spawn("vehicle", {"vkind": "scorcher", "team": 0, "owner": a, "pos": Vector3(34, 0, 62), "yaw": 0.0})
	how.order_stop()
	how.set_standing("roe", 2)
	world.terrain.tick(1 << 30)
	for i in 3:
		var dq := r.spawn_squad("fighter_cell", 1, b, Vector3(-20 + i * 20, 0, -94))
		dq.order_defend(Vector3(-20 + i * 20, 0, -88), Vector3(0, 0, 1))
	var fq := r.spawn_squad("fighter_cell", 1, b, Vector3(-50, 0, -70))
	fq.order_defend(Vector3(-50, 0, -70), Vector3(0, 0, 1))
	if not world.settings.get("static", false):
		var demo := FireMissionDemo.new()
		demo.setup(world, pit, how, fq)
		world.add_child(demo)


## counter-rocket, artillery and mortar guns: a Praetorian gun truck
## guards a squad's position while the Rebels' off-map mortars, the
## Coalition's own 155s turned on it (a drill), a rocket barrage and a
## rocket truck's ripple come down on it, until its drums are empty and
## an ammo truck comes up; across the field a Kashtan guards a fighter
## cell against a mortar barrage of its own. (static: nothing is fired
## but what a test orders; the rocket truck is in range of the position.)
func _cram() -> void:
	var gun: Vehicle = world.spawn("vehicle", {"vkind": "hemtt_cram", "team": 0, "owner": a, "pos": Vector3(0, 0, 12), "yaw": 0.0})
	var kash: Vehicle = world.spawn("vehicle", {"vkind": "tempest_cram", "team": 1, "owner": b, "pos": Vector3(170, 0, -150), "yaw": PI})
	var ammo: Vehicle = world.spawn("vehicle", {"vkind": "hemtt_ammo", "team": 0, "owner": a, "pos": Vector3(0, 0, 80), "yaw": 0.0})
	var mrl: Vehicle = world.spawn("vehicle", {"vkind": "zamak_mrl", "team": 1, "owner": b, "pos": Vector3(-60, 0, -190), "yaw": PI})
	for cv: Vehicle in [gun, kash, ammo, mrl]:
		cv.order_stop()
		cv.set_standing("roe", 2)
	var held := r.spawn_squad("rifle_squad", 0, a, Vector3(0, 0, -6))
	held.order_defend(Vector3(0, 0, -6), Vector3(0, 0, -1))
	var cell := r.spawn_squad("fighter_cell", 1, b, Vector3(170, 0, -135))
	cell.order_defend(Vector3(170, 0, -135), Vector3(0, 0, 1))
	if not world.settings.get("static", false):
		# [when, which support, whose, where]
		var fire := [
			[3.0, "mortars", 1, Vector3(0, 0, -8)],
			[6.0, "mortars", 0, Vector3(170, 0, -132)],
			[14.0, "artillery", 1, Vector3(0, 0, -18)],
			[26.0, "barrage", 1, Vector3(0, 0, -22)],
		]
		for fm: Array in fire:
			world.timer(float(fm[0]), true, true).timeout.connect(func() -> void:
				if is_instance_valid(world) and world.winner < 0:
					world.rules._launch(String(fm[1]), int(fm[2]), fm[3], Vector3(0, 0, 1) if int(fm[2]) == 1 else Vector3(0, 0, -1)))
		for mt: float in [36.0, 44.0]:
			world.timer(mt, true, true).timeout.connect(func() -> void:
				if is_instance_valid(world) and is_instance_valid(mrl) and not mrl.gone:
					mrl.fire_queue.append(Vector3(0, 0, -16))
					mrl.arty_t = minf(mrl.arty_t, world.time))
		world.timer(56.0, true, true).timeout.connect(func() -> void:
			if is_instance_valid(world) and is_instance_valid(ammo) and not ammo.gone:
				ammo.order_move(Vector3(6, 0, 22)))
