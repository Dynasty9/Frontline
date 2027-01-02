class_name Loadout
extends RefCounted
## What a player's soldier takes into a battle, as he picks it in the barracks
## (`BarracksScreen`): what hangs on his rifle, his armour and what's in his
## pouches. One number for each of `SLOTS`, its place in that slot's list,
## which is how it crosses the wire and is kept in the settings.
##
## Everything has its price: what steadies a rifle slows it to the eye, a long
## magazine is slow to change, plates are heavy. Nothing is better at
## everything than what he's issued (0, in every slot).
##
## `weapon()` turns a side's rifle into this man's own, a weapon as any other
## (Defs.WEAPONS) with a few words more, read by `Gunplay` on the host and on
## the player's computer alike, so neither has to know of attachments.

const SLOTS: Array[String] = ["weapon", "sight", "muzzle", "grip", "magazine", "rail", "stock", "armour", "pouches"]
const SLOT_NAMES := {"weapon": "Weapon", "sight": "Sight", "muzzle": "Muzzle", "grip": "Grip", "magazine": "Magazine", "rail": "Light and laser", "stock": "Stock", "armour": "Armour", "pouches": "Pouches"}
const RIFLE_SLOTS := 7  # the first of them are his weapon and what hangs on it; the rest are on the man

## What each does. A number is a share of what it was: "aim" the time it takes
## to his eye, "climb" the kick up and "side" sideways, "hip" how wide his
## rounds go from the hip, "reload" the time a magazine takes, "pace" how fast
## he goes on foot. "mag" rounds in a magazine; "hp" added to his own; "frags"
## grenades; "ammo" rounds in all; "quiet" a suppressor; "zoom" a scope.
const NOTHING := {"id": "none", "name": "None", "text": "As it comes."}
## The weapons a side's man can take, his side's own rifle first ("as": its key
## in Defs.WEAPONS).
const WEAPONS := {
	"rifle": [
		{"id": "rifle", "name": "M4 carbine", "text": "Thirty rounds, fast and flat. Good at any distance you can see.", "as": "rifle"},
		{"id": "shotgun", "name": "Pump shotgun", "text": "One shot drops a man across a room and does little past 30 m. Eight shells, loaded one at a time.", "as": "shotgun"},
		{"id": "m110", "name": "M110 marksman", "text": "One heavy round for each pull of the trigger, and a six-power scope. Two in the chest put a man down; one in the head at any range.", "as": "m110"},
	],
	"ak": [
		{"id": "ak", "name": "AKM", "text": "Thirty heavy rounds. It hits harder than the M4 and kicks harder.", "as": "ak"},
		{"id": "shotgun", "name": "Pump shotgun", "text": "One shot drops a man across a room and does little past 30 m. Eight shells, loaded one at a time.", "as": "shotgun"},
		{"id": "svd", "name": "SVD marksman", "text": "Ten of the old full-sized rounds, one for each pull of the trigger. It hits hardest of all and kicks with it.", "as": "svd"},
	],
}
const ONE_STOCK := [{"id": "none", "name": "Its own", "text": "Part of the weapon."}]
const FITTINGS := {
	"shotgun": {
		"sight": [{"id": "ring", "name": "Ghost ring", "text": "A big ring close to the eye and an orange post. Quick to find a man in."}],
		"muzzle": [
			{"id": "none", "name": "Open bore", "text": "The pattern spreads fast: hard to miss with across a room."},
			{"id": "choke", "name": "Choke", "text": "Holds the pellets closer together: deadlier further off, less forgiving near.", "pattern": 0.62, "hip": 1.1},
		],
		"grip": [{"id": "none", "name": "Pump", "text": "Haul it back, slam it forward."}],
		"magazine": [
			{"id": "buck", "name": "Buckshot", "text": "Nine pellets in every shell."},
			{"id": "slug", "name": "Slugs", "text": "One heavy ball of lead that carries to 80 m. You have to aim it.", "pellets": 1, "pattern": 0.08, "dmg": 0.6, "cart": "12 gauge slug", "range": 2.0},
		],
		"rail": [NOTHING],
		"stock": ONE_STOCK,
	},
	"m110": {
		"sight": [
			{"id": "scope6", "name": "6x scope", "text": "Six times closer, its wires marked in mils. Slow to bring up, and no good across a room.", "zoom": true},
			{"id": "acog", "name": "4x scope", "text": "Four times closer: lighter, and a wider view round your man.", "aim": 0.88, "zoom": true},
			{"id": "holo", "name": "Holographic sight", "text": "A wide window with a ring and dot, for working closer in.", "aim": 0.76},
		],
		"muzzle": [
			{"id": "none", "name": "Flash hider", "text": "What the rifle is issued with."},
			{"id": "suppressor", "name": "Suppressor", "text": "No flash and little noise: they won't know where it came from. Longer and heavier.", "climb": 0.94, "aim": 1.1, "quiet": true},
		],
		"grip": [
			NOTHING,
			{"id": "upright", "name": "Vertical grip", "text": "A fist round it brings the sights back down sooner.", "climb": 0.86, "side": 0.8, "aim": 1.06},
			{"id": "angled", "name": "Angled grip", "text": "Swings the rifle up faster.", "aim": 0.9, "climb": 1.04},
		],
		"magazine": [
			{"id": "magazine", "name": "20 rounds", "text": "The standard box."},
			{"id": "mag_short", "name": "10 rounds", "text": "Light, and quick to change.", "mag": 10, "reload": 0.82, "aim": 0.95},
		],
		"rail": [
			NOTHING,
			{"id": "torch", "name": "Torch", "text": "Lights up what's in front of you.", "light": true, "aim": 1.03},
			{"id": "laser", "name": "Laser", "text": "A red dot where the rifle points: truer from the hip.", "hip": 0.68, "laser": true, "aim": 1.03},
		],
		"stock": [{"id": "stock", "name": "Marksman's stock", "text": "A cheekpiece and a butt that wind out to fit you."}],
	},
	"svd": {
		"sight": [
			{"id": "scope", "name": "4x scope", "text": "Four times closer, chevrons for the drop, and a scale that tells you how far off a man is.", "zoom": true},
			{"id": "kobra", "name": "Red dot", "text": "A clear window with a lit chevron in it, for working closer in.", "aim": 0.78},
			{"id": "irons", "name": "Iron sights", "text": "Notch and post. Nothing quicker.", "aim": 0.72},
		],
		"muzzle": [
			{"id": "none", "name": "Flash hider", "text": "What the rifle is issued with."},
			{"id": "suppressor", "name": "Suppressor", "text": "No flash and little noise: they won't know where it came from. Longer and heavier.", "climb": 0.94, "aim": 1.1, "quiet": true},
		],
		"grip": [{"id": "none", "name": "Its own", "text": "The wood round the barrel."}],
		"magazine": [
			{"id": "magazine", "name": "10 rounds", "text": "The standard box."},
			{"id": "mag_long", "name": "20 rounds", "text": "Twice as many before you have to change it.", "mag": 20, "reload": 1.18, "aim": 1.08},
		],
		"rail": [NOTHING],
		"stock": ONE_STOCK,
	},
	"rifle": {
		"sight": [
			{"id": "holo", "name": "Holographic sight", "text": "A wide window with a ring and dot. Quick, and easy to keep on a running man."},
			{"id": "dot", "name": "Micro red dot", "text": "Small, light and quick to the eye. One dot, nothing else.", "aim": 0.92},
			{"id": "acog", "name": "4x scope", "text": "Four times closer, with marks for the drop out to 600 m. Slow to bring up.", "aim": 1.3, "zoom": true},
			{"id": "irons", "name": "Iron sights", "text": "The rifle's own ring and post. Nothing to carry, nothing quicker.", "aim": 0.86},
		],
		"muzzle": [
			{"id": "none", "name": "Flash hider", "text": "What the rifle is issued with."},
			{"id": "suppressor", "name": "Suppressor", "text": "No flash and little noise: at night your shots don't show you to the enemy. Longer and heavier.", "climb": 0.94, "aim": 1.1, "quiet": true},
			{"id": "brake", "name": "Muzzle brake", "text": "Throws the gas sideways and holds the muzzle down. A bigger flash.", "climb": 0.76, "side": 1.15, "flash": 1.35},
		],
		"grip": [
			NOTHING,
			{"id": "upright", "name": "Vertical grip", "text": "A fist round it holds a long burst down.", "climb": 0.86, "side": 0.8, "aim": 1.06},
			{"id": "angled", "name": "Angled grip", "text": "Swings the rifle up faster.", "aim": 0.9, "climb": 1.04},
		],
		"magazine": [
			{"id": "magazine", "name": "30 rounds", "text": "The standard magazine."},
			{"id": "mag_short", "name": "20 rounds", "text": "Light and quick to change.", "mag": 20, "reload": 0.82, "aim": 0.95},
			{"id": "mag_long", "name": "40 rounds", "text": "A third more before you have to change it.", "mag": 40, "reload": 1.18, "aim": 1.07},
		],
		"rail": [
			{"id": "torch", "name": "Torch", "text": "Lights up what's in front of you.", "light": true},
			{"id": "laser", "name": "Laser", "text": "A red dot where the rifle points: truer from the hip.", "hip": 0.68, "laser": true},
			{"id": "none", "name": "Nothing", "text": "A clean rail, and a lighter rifle.", "aim": 0.97},
		],
		"stock": [
			{"id": "stock", "name": "Collapsible stock", "text": "What the rifle is issued with."},
			{"id": "stock_heavy", "name": "Marksman's stock", "text": "A cheekpiece and a deep butt: it stays on him through a burst. Heavy.", "climb": 0.84, "side": 0.85, "aim": 1.09, "pace": 0.98},
			{"id": "stock_light", "name": "Skeleton stock", "text": "Next to nothing of it. Quick to the eye, and it jumps more.", "climb": 1.13, "aim": 0.91, "pace": 1.02},
		],
	},
	"ak": {
		"sight": [
			{"id": "irons", "name": "Iron sights", "text": "Notch and post, as it left the works. Nothing quicker."},
			{"id": "kobra", "name": "Red dot", "text": "A clear window over the dust cover, with a lit chevron in it.", "aim": 1.05},
			{"id": "scope", "name": "4x scope", "text": "The marksman's scope, four times closer. Slow to bring up.", "aim": 1.35, "zoom": true},
		],
		"muzzle": [
			{"id": "none", "name": "Slant brake", "text": "What the rifle is issued with."},
			{"id": "suppressor", "name": "Suppressor", "text": "No flash and little noise: at night your shots don't show you to the enemy. Longer and heavier.", "climb": 0.94, "aim": 1.1, "quiet": true},
			{"id": "brake", "name": "Long brake", "text": "Holds the muzzle down in a burst. A bigger flash.", "climb": 0.76, "side": 1.15, "flash": 1.35},
		],
		"grip": [
			NOTHING,
			{"id": "upright", "name": "Vertical grip", "text": "A fist round it holds a long burst down.", "climb": 0.86, "side": 0.8, "aim": 1.06},
			{"id": "angled", "name": "Angled grip", "text": "Swings the rifle up faster.", "aim": 0.9, "climb": 1.04},
		],
		"magazine": [
			{"id": "magazine", "name": "30 rounds", "text": "The standard magazine."},
			{"id": "mag_short", "name": "20 rounds", "text": "Light and quick to change.", "mag": 20, "reload": 0.82, "aim": 0.95},
			{"id": "mag_long", "name": "40 rounds", "text": "A machine gunner's magazine. Long, and slow to change.", "mag": 40, "reload": 1.18, "aim": 1.07},
		],
		"rail": [
			NOTHING,
			{"id": "torch", "name": "Torch", "text": "Lights up what's in front of you.", "light": true, "aim": 1.03},
			{"id": "laser", "name": "Laser", "text": "A red dot where the rifle points: truer from the hip.", "hip": 0.68, "laser": true, "aim": 1.03},
		],
		"stock": [
			{"id": "stock", "name": "Wooden stock", "text": "Birch and a steel plate, as it left the works."},
			{"id": "stock_heavy", "name": "Polymer stock", "text": "A cheekpiece and a rubber butt that soak up the kick. Heavy.", "climb": 0.84, "side": 0.85, "aim": 1.09, "pace": 0.98},
			{"id": "stock_light", "name": "Folding stock", "text": "Two bent steel arms. Quick to the eye, and it jumps more.", "climb": 1.13, "aim": 0.91, "pace": 1.02},
		],
	},
}
const GEAR := {
	"armour": [
		{"id": "standard", "name": "Standard vest", "text": "Plates front and back."},
		{"id": "light", "name": "Light rig", "text": "No plates. You move faster and go down sooner.", "hp": -25.0, "pace": 1.08},
		{"id": "heavy", "name": "Heavy plates", "text": "Plates all round and a helmet. You take more and move slower.", "hp": 30.0, "pace": 0.92},
	],
	"pouches": [
		{"id": "standard", "name": "Rifleman", "text": "210 rounds and 2 grenades."},
		{"id": "grenadier", "name": "Grenadier", "text": "5 grenades, fewer rounds.", "frags": 5, "ammo": 150},
		{"id": "ammo", "name": "Ammunition", "text": "330 rounds and 1 grenade.", "frags": 1, "ammo": 330},
	],
}


## The rifle (its key in Defs.WEAPONS) a player's soldier of `team` carries.
static func rifle_of(team: int) -> String:
	return String(Defs.UNITS["commander" if team == 0 else "r_commander"].weapon)


## The weapon (its key in Defs.WEAPONS) a man of the side whose rifle is `rifle`
## has in his hands with `kit`.
static func carried(rifle: String, kit: PackedInt32Array) -> String:
	var from: Array = WEAPONS.get(rifle, [])
	if kit.is_empty() or kit[0] <= 0 or kit[0] >= from.size():
		return rifle
	return String(from[kit[0]].as)


## Everything that goes in `slot` on a man of the side whose rifle is `rifle`,
## in order: on the weapon that `kit` puts in his hands.
static func choices(rifle: String, slot: String, kit := PackedInt32Array()) -> Array:
	if GEAR.has(slot):
		return GEAR[slot]
	if slot == "weapon":
		return WEAPONS.get(rifle, [NOTHING])
	return (FITTINGS.get(carried(rifle, kit), FITTINGS["rifle"]) as Dictionary)[slot]


## What he's issued: the first of each.
static func issued() -> PackedInt32Array:
	var kit := PackedInt32Array()
	kit.resize(SLOTS.size())
	return kit


## `said` (a player's word, or an old settings file's) as a kit that can be:
## anything out of the lists, or missing, is what he's issued.
static func clean(rifle: String, said: Variant) -> PackedInt32Array:
	var kit := issued()
	if not (said is PackedInt32Array or said is Array):
		return kit
	var told := Array(said)
	if told.size() == SLOTS.size() - 2:
		told.push_front(0)  # (kept from before there was a weapon to choose)
	if told.size() == SLOTS.size() - 1:
		told.insert(SLOTS.find("stock"), 0)  # (and from before there was a stock)
	for i in mini(kit.size(), told.size()):
		var at: Variant = told[i]
		if (at is int or at is float) and int(at) > 0 and int(at) < choices(rifle, SLOTS[i], kit).size():
			kit[i] = int(at)
	return kit


## What `kit` has in `slot`.
static func pick(rifle: String, kit: PackedInt32Array, slot: String) -> Dictionary:
	var i := SLOTS.find(slot)
	var from := choices(rifle, slot, kit)
	return from[kit[i] if i < kit.size() and kit[i] < from.size() else 0]


static func pick_id(rifle: String, kit: PackedInt32Array, slot: String) -> String:
	return String(pick(rifle, kit, slot).id)


## The shares of `what` over the whole kit, one on another.
static func share(rifle: String, kit: PackedInt32Array, what: String) -> float:
	var k := 1.0
	for slot in SLOTS:
		k *= float(pick(rifle, kit, slot).get(what, 1.0))
	return k


## The kit's own number for `what` (rounds, grenades), or `otherwise`.
static func number(rifle: String, kit: PackedInt32Array, what: String, otherwise: float) -> float:
	for slot in SLOTS:
		var it := pick(rifle, kit, slot)
		if it.has(what):
			return float(it[what])
	return otherwise


static func has(rifle: String, kit: PackedInt32Array, what: String) -> bool:
	for slot in SLOTS:
		if pick(rifle, kit, slot).get(what, false):
			return true
	return false


## The side's rifle `w` (Defs.WEAPONS) as `kit` makes it.
static func weapon(rifle: String, w: Dictionary, kit: PackedInt32Array) -> Dictionary:
	if w.is_empty():
		return w
	var key := carried(rifle, kit)
	if key != rifle:
		w = Defs.WEAPONS[key]
	var out := w.duplicate()
	var h := Gunplay.handling(w).duplicate()
	h[1] *= share(rifle, kit, "aim")
	h[2] *= share(rifle, kit, "climb")
	h[3] *= share(rifle, kit, "side")
	h[5] *= sqrt(share(rifle, kit, "climb"))
	out["handling"] = h
	out["hip"] = share(rifle, kit, "hip")
	out["flash"] = share(rifle, kit, "flash")
	out["mag"] = int(number(rifle, kit, "mag", float(w.mag)))
	out["ammo"] = _rounds(rifle, kit, w)
	out["reload"] = float(w.reload) * share(rifle, kit, "reload")
	if w.has("pellets"):
		out["pellets"] = int(number(rifle, kit, "pellets", float(w.pellets)))
		out["spread"] = float(w.spread) * share(rifle, kit, "pattern")
		out["dmg"] = float(w.dmg) * share(rifle, kit, "dmg")
		out["range"] = float(w.range) * share(rifle, kit, "range")
		out["cart"] = String(pick(rifle, kit, "magazine").get("cart", w.cart))
	if has(rifle, kit, "quiet"):
		out["quiet"] = true
		out["snd"] = "quiet"
	return out


# --- what the barracks shows of it --------------------------------------------

## The bars under the rifle: [name, how full (0 to 1), as issued].
static func bars(rifle: String, kit: PackedInt32Array) -> Array:
	var now := _figures(rifle, kit)
	var was := _figures(rifle, issued())
	var out := []
	for i in now.size():
		out.append([now[i][0], now[i][1], was[i][1]])
	return out


## What the choice `n` in `slot` does against what's issued there: [what,
## for the better], worst and best alike.
static func changes(rifle: String, kit: PackedInt32Array, slot: String, n: int) -> Array:
	var i := SLOTS.find(slot)
	var plain := kit.duplicate()
	plain[i] = 0
	var with := kit.duplicate()
	with[i] = n
	var was := _figures(rifle, plain)
	var now := _figures(rifle, with)
	var out := []
	for k in now.size():
		if absf(float(now[k][1]) - float(was[k][1])) > 0.004:
			out.append([now[k][0], now[k][1] > was[k][1]])
	var it: Dictionary = choices(rifle, slot, kit)[n]
	var issued_there: Dictionary = choices(rifle, slot, kit)[0]
	for w: Array in [["zoom", "Magnified"], ["quiet", "No flash, quiet"], ["light", "Light"], ["laser", "Aiming dot"]]:
		if it.get(w[0], false) != issued_there.get(w[0], false):
			out.push_front([w[1], it.has(w[0])])
	if float(it.get("flash", 1.0)) > 1.0:
		out.append(["Bigger flash", false])
	if it.has("frags"):
		out.append([_counted(int(it.frags) - 2, "grenade"), int(it.frags) > 2])
	if it.has("pattern") and not it.has("pellets"):
		out.append(["Tighter pattern", true])
	if it.has("ammo"):
		var w: Dictionary = Defs.WEAPONS[carried(rifle, kit)]
		var more := _rounds(rifle, with, w) - int(w.ammo)
		out.append([_counted(more, "shell" if w.has("shells") else "round"), more > 0])
	return out


## How many rounds he goes with in all. What the pouches hold is told in his
## rifle's: a man with another weapon has the same share of what's usual for it.
static func _rounds(rifle: String, kit: PackedInt32Array, w: Dictionary) -> int:
	var usual := float(Defs.WEAPONS[rifle].ammo)
	return roundi(number(rifle, kit, "ammo", usual) * float(w.ammo) / usual)


static func _counted(n: int, what: String) -> String:
	return "%d %s%s" % [absi(n), what, "" if absi(n) == 1 else "s"]


static func _figures(rifle: String, kit: PackedInt32Array) -> Array:
	var w := weapon(rifle, Defs.WEAPONS[rifle], kit)
	var h: Array = w.handling
	# (a shell at a time: as long as filling it takes)
	var reload := float(w.reload) * (float(w.mag) if w.has("shells") else 1.0)
	return [
		["Damage", _bar(float(w.dmg), 10.0, 165.0)],
		["Range", _bar(float(Ballistics.of(w)[4]), 15.0, 310.0)],
		["Handling", _bar(float(h[1]), 0.34, 0.13)],
		["Recoil control", _bar(float(h[2]) * (1.0 + float(h[3])), 0.017, 0.004)],
		["Hip fire", _bar(float(w.hip), 1.5, 0.45)],
		["Magazine", _bar(float(w.mag), 5.0, 45.0)],
		["Reload", _bar(reload, 5.4 if w.has("shells") else 3.4, 1.5)],
		["Speed", _bar(share(rifle, kit, "pace"), 0.8, 1.15)],
		["Protection", _bar(100.0 + number(rifle, kit, "hp", 0.0), 45.0, 145.0)],
	]


static func _bar(v: float, worst: float, best: float) -> float:
	return clampf((v - worst) / (best - worst), 0.04, 1.0)


# --- the kit he picked last, kept for next time --------------------------------

static func saved(team: int) -> PackedInt32Array:
	return clean(rifle_of(team), Settings.get_v("kit_%d" % team))


static func keep(team: int, kit: PackedInt32Array) -> void:
	Settings.v["kit_%d" % team] = Array(kit)
	Settings.save()
