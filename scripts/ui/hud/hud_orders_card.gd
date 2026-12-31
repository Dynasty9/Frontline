class_name HudOrdersCard
extends RefCounted
## The orders card (docs/UI.md, "The orders grid"): the buttons for one
## picked soldier, a squad's orders and what it can build, vehicles' orders,
## a building's production or research, and the standing orders rows under
## them. Hud._update_card decides when the selection has changed and calls
## one of these to fill the card again.


## One soldier picked out of his squad.
static func soldier(hud: Hud, inp: PlayerInput, stance: int, roe: int) -> void:
	var su: Soldier = hud.world.entity(inp.sel_unit) as Soldier
	hud.card_title.text = "Orders · %s" % (su.sname if su else "")
	button(hud, "Grenade", Keys.label("grenade"), "Throw a frag grenade at a spot.", func() -> void: inp.ability = "frag")
	button(hud, "Smoke", Keys.label("smoke"), "Throw smoke to block line of sight.", func() -> void: inp.ability = "smoke")
	button(hud, "Hold", Keys.label("hold"), "Stop right here.", func() -> void: inp.hold())
	button(hud, "Fall back", Keys.label("retreat"), "Run back to the nearest FOB.", func() -> void: inp.retreat())
	button(hud, "Squad", "", "Select his whole squad again (any squad order brings him back in).", func() -> void:
		var s2: Soldier = hud.world.entity(inp.sel_unit) as Soldier
		if s2 and s2.sid != 0:
			inp.clear_selection()
			inp.sel_squads.append(s2.sid))
	infantry_standing(hud, inp, stance, roe)


## Delegating the selection to the XO: one button per intent.
static func intent(hud: Hud, inp: PlayerInput, key: String) -> void:
	hud.card_title.text = "Delegate · the XO carries it out"
	button(hud, "Back", "‹", "Back to orders.", func() -> void: hud.card_page = "main")
	for ik: Variant in Hud.INTENTS:
		if ik == "ambush" and inp.sel_squads.is_empty():
			continue
		var row: Array = Hud.INTENTS[ik]
		var mode: String = "intent:" + ik
		button(hud, String(row[0]), Keys.label(String(row[1])), String(row[2]) + "\nAny order of your own to one of them takes it back.", func() -> void: inp.cancel_modes(); inp.order_mode = mode)
	if key.contains(":xo"):
		button(hud, "Take back", Keys.label("take_back"), "Take the selected units back from the XO: they carry on with what they were last doing until you give them an order.", func() -> void: inp.take_back())


## Whole squads: the main orders page.
static func infantry(hud: Hud, inp: PlayerInput, key: String, stance: int, roe: int) -> void:
	hud.card_title.text = "Orders"
	button(hud, "Attack-move", Keys.label("attack_move"), "Push to a spot in bounds, one fire team moving while the other covers. They stop to fight anything they meet, then dig in at the objective. (Ctrl+right-click)", func() -> void: inp.cancel_modes(); inp.order_mode = "assault")
	button(hud, "Defend", Keys.label("defend"), "Hold an area: the squad spreads into the best cover there facing the way you drag, and stays put.", func() -> void: inp.cancel_modes(); inp.order_mode = "defend")
	button(hud, "Delegate", Keys.label("delegate"), "Command by intent: hand the selection to your XO to hold a sector, take an objective, screen, wait in reserve or ambush a road. He places them, orders them and reports.", func() -> void: hud.card_page = "intent")
	if key.contains(":xo"):
		button(hud, "Take back", Keys.label("take_back"), "Take the selected units back from the XO: they carry on with what they were last doing until you give them an order.", func() -> void: inp.take_back())
	button(hud, "Base", "Build", "FOBs, barracks, factory, medic tent, research...", func() -> void: hud.card_page = "base")
	button(hud, "Defenses", "Build", "Trenches, sandbags, wire, mines, nests, mortar pits, bunkers...", func() -> void: hud.card_page = "def")
	if key.contains(":mortar"):
		button(hud, "Mortar HE", Keys.label("fire_mission"), "Fire mission: 4 high-explosive rounds, 25-140 m. Click for one spot, drag for a line; while aiming, %s again spreads them over an area and Shift+wheel sets the rounds. The crew call the shot and, five seconds out, the splash." % Keys.label("fire_mission"), func() -> void: inp.ability = "mortar_he")
		button(hud, "Mortar smoke", "", "Fire mission: 4 smoke rounds to screen an advance or a rescue.", func() -> void: inp.ability = "mortar_smoke")
		button(hud, "Mortar illum", "", "Fire mission: 2 star shells, one after the other, over a spot: flares on parachutes that light the ground for most of a minute. At night whoever is in their light is seen as far as by day, on both sides.", func() -> void: inp.ability = "mortar_illum")
	if inp.selection_can_demolish():
		button(hud, "Blow bridge", Keys.label("demolish"), "Engineers: click a bridge, anybody's. They go out onto it and lay charges under its middle spans (longer for stone), then everyone pulls back up the road before it goes. A bridge your side has rigged goes at once.", func() -> void: inp.ability = "blow_bridge")
		button(hud, "Rig bridge", Keys.label("rig_bridge"), "Engineers: click a bridge. They lay the charges and pull back, leaving them ready: Blow bridge on it fires them in a moment, when the enemy comes.", func() -> void: inp.ability = "rig_bridge")
	button(hud, "Grenade", Keys.label("grenade"), "Throw a frag grenade at a spot.", func() -> void: inp.ability = "frag")
	button(hud, "Smoke", Keys.label("smoke"), "Throw smoke to block line of sight.", func() -> void: inp.ability = "smoke")
	button(hud, "Retreat", Keys.label("retreat"), "Run back to the nearest FOB, keeping clear of known enemy fire. Retreating men shrug off half the suppression.", func() -> void: inp.retreat())
	button(hud, "Hold", Keys.label("hold"), "Stop and hold position here.", func() -> void: inp.hold())
	infantry_standing(hud, inp, stance, roe)


## Whole squads: the base or defences build page.
static func build(hud: Hud, inp: PlayerInput, lt: int) -> void:
	hud.card_title.text = "Build %s" % ("base" if hud.card_page == "base" else "defences")
	button(hud, "Back", "‹", "Back to orders.", func() -> void: hud.card_page = "main")
	for kind: Variant in Defs.BUILD_MENU[lt]:
		if (kind in Hud.BASE_KINDS) != (hud.card_page == "base"):
			continue
		var d: Dictionary = Defs.BUILDINGS[kind]
		var where := " Goes up anywhere: no FOB needed." if kind in Defs.FIELD_DEFENCES else ""
		button(hud, d.name, str(d.cost), "%s\nCost %d supply. Build time %ds (engineers are twice as fast).%s" % [d.desc, d.cost, int(d.time), where], func() -> void: inp.start_place(kind))


## Vehicles: their orders and standing orders.
static func vehicles(hud: Hud, inp: PlayerInput, key: String, roe: int, prio: int) -> void:
	hud.card_title.text = "Vehicle orders"
	button(hud, "Attack-move", Keys.label("attack_move"), "Drive to a spot, halting for a steady shot at anything in range on the way. Troops inside dismount when the enemy is close.", func() -> void: inp.cancel_modes(); inp.order_mode = "assault")
	button(hud, "Delegate", Keys.label("delegate"), "Command by intent: hand the selection to your XO to hold a sector, take an objective, screen or wait in reserve.", func() -> void: hud.card_page = "intent")
	if key.contains(":xo"):
		button(hud, "Take back", Keys.label("take_back"), "Take the selected vehicles back from the XO.", func() -> void: inp.take_back())
	if inp.selection_has_arty():
		button(hud, "Fire mission", Keys.label("fire_mission"), "Artillery: click a spot in range for a salvo there, or drag a line to spread it along one; while aiming, %s again opens the sheaf over an area and Shift+wheel sets the rounds. They also fire on their own at anything your side has spotted." % Keys.label("fire_mission"), func() -> void: inp.ability = "arty_he")
	if inp.sel_vehicles.size() == 1:
		button(hud, "Take controls", Keys.label("pilot_enter"), "Into the seat yourself: you drive, fly or steer it and lay its guns until you hand it back.", func() -> void: inp.take_controls())
	button(hud, "Hold", Keys.label("hold"), "Stop moving.", func() -> void: inp.hold())
	button(hud, "Retreat", Keys.label("retreat"), "Drive back to the nearest FOB.", func() -> void: inp.retreat())
	vehicle_orders(hud, inp)
	standing_row(hud, "Fire", "fire_discipline", ["Free", "Return", "Hold"], roe,
		"Fire at will; return fire only once shot at; or hold fire - not a round unless the enemy is on top of it (within 22 m) or is the target you gave. Smoke and getting out of a missile's way are the crew's own.",
		func(i: int) -> void: inp.set_standing("roe", i))
	standing_row(hud, "Target", "target_priority", ["Auto", "Armour", "Infantry"], prio,
		"What the crew shoots at first: their own judgement; armour (the main gun saved for vehicles); or infantry (high explosive on men in the open).",
		func(i: int) -> void: inp.set_standing("prio", i))


## One of our own finished buildings.
static func structure(hud: Hud, inp: PlayerInput, st: Structure, lt: int) -> void:
	if Defs.BUILDINGS.get(st.skind, {}).has("produces"):
		production(hud, st, lt)
	elif st.skind == "research":
		research(hud, st, lt)
	elif st.skind == "mortar_pit":
		mortar_pit(hud, inp)
	elif st.skind == "tunnel":
		tunnel(hud, st, lt)


## A building that trains squads or vehicles: by category when the list is long.
static func production(hud: Hud, st: Structure, lt: int) -> void:
	var def: Dictionary = Defs.BUILDINGS.get(st.skind, {})
	var items: Array = def.produces[lt]
	if st.skind == StructureKind.BARRACKS and not hud.card_page.begins_with("prod:"):
		button(hud, "Your soldier", Keys.label("commander_drop"), "Kit out your own soldier here, and walk him out of the door or drop him by parachute.", func() -> void: hud.open_barracks(st.global_position))
	var have: Array = hud.world.team_info[lt].get("up", [])
	var cats := []
	for item: Variant in items:
		var c := prod_cat(item)
		if not c in cats:
			cats.append(c)
	var page := hud.card_page.trim_prefix("prod:") if hud.card_page.begins_with("prod:") else ""
	if cats.size() > 1 and items.size() > 9 and page == "":
		# a long list: pick a category first
		hud.card_title.text = "Train · RMB sets the rally point"
		for c: Variant in cats:
			var n := 0
			var open_n := 0
			for item: Variant in items:
				if prod_cat(item) == c:
					n += 1
					if Defs.locked_by(lt, item, have) == "":
						open_n += 1
			var cc: String = c
			button(hud, Hud.PROD_CATS[cc][0], "%d/%d" % [open_n, n], "%s\n%d of %d unlocked; the doctrine tree (%s) opens the rest." % [Hud.PROD_CATS[cc][1], open_n, n, Keys.label("doctrine")], func() -> void: hud.card_page = "prod:" + cc)
	else:
		hud.card_title.text = ("Train %s · RMB sets the rally point" % String(Hud.PROD_CATS[page][0]).to_lower()) if page != "" else "Train · RMB sets the rally point"
		if page != "":
			button(hud, "Back", "‹", "Back to the categories.", func() -> void: hud.card_page = "main")
		for item: Variant in items:
			if page != "" and prod_cat(item) != page:
				continue
			var d2: Dictionary = Defs.SQUADS[item] if Defs.SQUADS.has(item) else Defs.VEHICLES[item]
			var sid := st.eid
			var needs := Defs.locked_by(lt, item, have)
			if needs != "":
				var lb := button(hud, d2.name, "locked", "%s\nLocked: research %s in the doctrine tree (%s)." % [d2.desc, needs, Keys.label("doctrine")], func() -> void: hud.toggle_doctrine())
				lb.disabled = true
			else:
				button(hud, d2.name, str(d2.cost), "%s\nCost %d, %ds." % [d2.desc, d2.cost, int(d2.time)], func() -> void: hud.world.send_cmd({"t": "train", "building": sid, "item": item}))
	button(hud, "Cancel", "", "Cancel the last item in the queue (refunded).", func() -> void: hud.world.send_cmd({"t": "cancel", "building": st.eid}))


## The research post: every upgrade that can start now.
static func research(hud: Hud, st: Structure, lt: int) -> void:
	hud.card_title.text = "Research · the doctrine tree"
	button(hud, "Doctrine", Keys.label("doctrine"), "The whole tree: land, air, sea and the infantry's kit, what each step needs and what it unlocks.", func() -> void: hud.toggle_doctrine())
	var have: Array = hud.world.team_info[lt].get("up", [])
	for k: Variant in Defs.UPGRADES:
		var u: Dictionary = Defs.UPGRADES[k]
		if not lt in u.teams or k in have:
			continue
		var is_ready := true
		for rq: Variant in Defs.requires_of(k):
			if not rq in have:
				is_ready = false
		if not is_ready:
			continue
		var sid2 := st.eid
		button(hud, u.name, str(u.cost), "%s\nCost %d, %ds." % [u.desc, u.cost, int(u.time)], func() -> void: hud.world.send_cmd({"t": "research", "building": sid2, "item": k}))


## A mortar pit's fire missions.
static func mortar_pit(hud: Hud, inp: PlayerInput) -> void:
	hud.card_title.text = "Mortar pit · fires on spotted enemies"
	button(hud, "Fire HE", "", "Fire mission: 6 high-explosive rounds, 30-160 m. Click for one spot, drag for a line; while aiming, %s again spreads them over an area and Shift+wheel sets the rounds." % Keys.label("fire_mission"), func() -> void: inp.ability = "pit_he")
	button(hud, "Fire smoke", "", "Fire mission: 6 smoke rounds. Drag a line to lay a screen along it.", func() -> void: inp.ability = "pit_smoke")
	button(hud, "Fire illum", "", "Fire mission: 2 star shells over a spot, flares that light the ground for most of a minute. At night whoever is under them is seen as far as by day.", func() -> void: inp.ability = "pit_illum")


## A tunnel entrance: come out here or at any other.
static func tunnel(hud: Hud, st: Structure, lt: int) -> void:
	hud.card_title.text = "Tunnel network"
	button(hud, "Exit here", "", "Bring everyone inside back out at this entrance.", func() -> void: hud.world.send_cmd({"t": "tunnel_exit", "building": st.eid, "exit": st.eid}))
	for t in hud.world.structures:
		if t.skind == "tunnel" and t.team == lt and t.built and t != st:
			var ex: int = t.eid
			button(hud, "Exit " + Defs.grid_ref(t.position), "", "Move everyone inside to the entrance at %s." % Defs.grid_ref(t.position), func() -> void: hud.world.send_cmd({"t": "tunnel_exit", "building": st.eid, "exit": ex}))


## The standing orders for men (one picked out, or whole squads): stance and
## fire discipline, each a row of segments with the one in force filled (none
## filled when the selection differs).
static func infantry_standing(hud: Hud, inp: PlayerInput, stance: int, roe: int) -> void:
	standing_row(hud, "Stance", "stance", ["Auto", "Prone", "Crouch", "Stand"], stance,
		"Auto: their own judgement. Prone: down on the ground, crawling at a walk. Crouch: kept low. Stand: up, unless pinned. Hitting the dirt and deep water still win.",
		func(i: int) -> void: inp.set_standing("stance", i))
	standing_row(hud, "Fire", "fire_discipline", ["Free", "Return", "Hold"], roe,
		"Free: fire at will. Return: only once they (or their squad) are shot at. Hold: not a shot, grenade or rocket - unless an enemy gets within 15 m, or is the one you told them to attack.",
		func(i: int) -> void: inp.set_standing("roe", i))


## Smoke and dismounting for the selected vehicles: the dischargers with the
## salvoes left; everyone out, half of them (a fire team), or one squad of
## several aboard.
static func vehicle_orders(hud: Hud, inp: PlayerInput) -> void:
	var smokes := -1
	var aps := -1
	var aps_of := 0
	var cram := -1
	var cram_of := 0
	var pax: Array = []
	var men := 0
	var with_pax := 0
	for id: Variant in inp.sel_vehicles:
		var v := hud.world.entity(int(id)) as Vehicle
		if v == null or v.gone:
			continue
		if int(v.vdef.get("armor", 0)) >= 1 and not v.is_air():
			smokes = maxi(smokes, v.smoke_left)
		if v.vdef.has("aps"):
			aps = maxi(aps, 0) + v.aps_left
			aps_of += int(v.vdef.aps.n)
		if v.vdef.has("cram"):
			cram = maxi(cram, 0) + v.cram_left
			cram_of += int(v.vdef.cram.n)
		if not v.pax.is_empty():
			with_pax += 1
			pax = v.pax
			for row: Variant in v.pax:
				men += int(row[1])
	if smokes >= 0:
		var sb := button(hud, "Smoke", Keys.label("smoke"), "Fire the smoke dischargers now: a wall of smoke towards the nearest threat (or the way the turret points). %d salvo%s left; the crew also fire them on their own at a missile launch." % [smokes, "" if smokes == 1 else "es"], func() -> void: inp.pop_smoke())
		sb.disabled = smokes <= 0
		(sb.get_meta("name") as Label).text = "SMOKE %d" % smokes
	# what is left to shoot rounds down with: a readout, not an order (the
	# systems fire on their own)
	if aps >= 0:
		var ab := button(hud, "APS", str(aps), "Active protection: %d of %d charges left. Each shoots down one rocket or guided missile a few metres off the hull, with a pause before the next - a volley, a missile diving on the roof or a tank gun gets through. Men standing by the tank are hurt by the burst. An ammo truck reloads it." % [aps, aps_of], func() -> void: pass)
		ab.disabled = true
	if cram >= 0:
		var cb := button(hud, "C-RAM", str(cram), "Counter-rocket, artillery and mortar gun: %d of %d bursts left. Halted, it fires on enemy shells, rockets and missiles coming into the 60 m round it: it gets most of a mortar's or a gun's rounds, but a rocket salvo saturates it. An ammo truck refills it." % [cram, cram_of], func() -> void: pass)
		cb.disabled = true
	if men == 0:
		return
	button(hud, "Dismount", Keys.label("dismount"), "Drop the ramp: all %d inside get out and dig in." % men, func() -> void: hud.world.send_cmd({"t": "dismount", "vehicles": inp.sel_vehicles}))
	if inp.selection_can_rope():
		button(hud, "Fast-rope", Keys.label("fast_rope"), "Then click a spot: the helicopter hovers over it and the men slide down two ropes, a pair every second or so, and form up underneath. It needs no clear ground to land on - a street, a yard, a wood - but she is a still target until the last man is off. Order her away and whoever is still aboard stays aboard.", func() -> void: inp.cancel_modes(); inp.order_mode = "rope")
	if with_pax != 1:
		return
	if men >= 2:
		var half := (men + 1) / 2
		button(hud, "Drop %d" % half, "", "Drop a fire team: %d of the %d get out and hold by the vehicle, the rest stay aboard until you dismount them or it moves on." % [half, men], func() -> void: hud.world.send_cmd({"t": "dismount", "vehicles": inp.sel_vehicles, "n": half}))
	if pax.size() >= 2:
		for row: Variant in pax:
			var sq_id := int(row[0])
			var nm := String(row[2]) if String(row[2]) != "" else "squad"
			button(hud, "Drop " + nm, str(int(row[1])), "Only %s gets out (%d men); the others stay aboard." % [nm, int(row[1])], func() -> void: hud.world.send_cmd({"t": "dismount", "vehicles": inp.sel_vehicles, "squad": sq_id}))


## A standing order under the grid: its key in a box, its name in capitals,
## and its choices as segments (UiSeg) with the one in force filled.
static func standing_row(hud: Hud, label: String, action: String, items: Array, sel: int, tip: String, cb: Callable) -> void:
	if sel == -2:
		return
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 7)
	row.tooltip_text = tip
	if Keys.label(action) != "":
		var kb := HudControls.key_box(Keys.label(action).to_upper())
		kb.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(kb)
	var l := UiKit.caps(label, 12, UiKit.TEXT, 600, 1)
	l.custom_minimum_size.x = 58
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	row.add_child(l)
	var seg := UiSeg.make(items, sel, 10)
	seg.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	seg.set_tooltip(tip)
	seg.changed.connect(func(i: int) -> void: cb.call(i); hud.card_key = "")
	row.add_child(seg)
	hud.standing.add_child(row)


## Which production page an item is on.
static func prod_cat(item: String) -> String:
	if Defs.SQUADS.has(item):
		return "inf"
	var d: Dictionary = Defs.VEHICLES.get(item, {})
	if d.has("cat"):
		return String(d.cat)
	match String(d.get("base", "")):
		"tank", "afv":
			return "armour"
		"spaa", "arty":
			return "support"
		"supply", "util", "ugv":
			return "logistics"
		"attack_heli", "lift_heli", "uav":
			return "air"
	return "light"


## An order in the orders grid (docs/UI.md, Keys): its key in a box, its name
## in capitals, and (for a build, a train or a page) its cost or a mark at the
## end. A key fills with the accent while its order is the one in hand.
static func button(hud: Hud, text: String, sub: String, tip: String, cb: Callable) -> Button:
	var b := Button.new()
	b.tooltip_text = tip
	b.custom_minimum_size = Hud.CARD_BTN
	b.focus_mode = Control.FOCUS_NONE
	var n := UiKit.box(Color(0, 0, 0, 0), 0, Color(0, 0, 0, 0), 0, 0.0)
	var h := UiKit.box(UiKit.fa(UiKit.TEXT, 0.05), 0, Color(0, 0, 0, 0), 0, 0.0)
	for st: String in ["normal", "disabled", "focus"]:
		b.add_theme_stylebox_override(st, n)
	for st: String in ["hover", "pressed", "hover_pressed"]:
		b.add_theme_stylebox_override(st, h)
	var row := HBoxContainer.new()
	row.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	row.add_theme_constant_override("separation", 7)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(row)
	var is_key := sub != "" and not sub.is_valid_int() and sub != "Build" and sub != "‹" and not sub.begins_with("tier ") and not sub.ends_with(" types")
	var kb: PanelContainer = null
	if is_key:
		kb = HudControls.key_box(sub.to_upper())
		kb.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		kb.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(kb)
	var danger := text in ["Retreat", "Fall back", "Cancel"]
	var l := UiKit.caps(text, 14, UiKit.BAD if danger else UiKit.TEXT, 600, 0)
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.clip_text = true
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(l)
	if sub != "" and not is_key:
		var tag := sub
		if sub == "Build":
			tag = "›"
		elif sub.begins_with("tier "):
			tag = "T" + sub.trim_prefix("tier ")
		elif sub.ends_with(" types"):
			tag = sub.trim_suffix(" types")
		var sl := UiKit.mono_label(tag, 13, UiKit.DIM)
		sl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		sl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(sl)
	b.set_meta("name", l)
	if kb:
		b.set_meta("key", kb)
	b.set_meta("order", text)
	b.pressed.connect(func() -> void: Sfx.ui("click"); cb.call(); hud.card_key = "")
	hud.card.add_child(b)
	return b
