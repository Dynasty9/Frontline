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

const SLOTS: Array[String] = ["sight", "muzzle", "grip", "magazine", "rail", "armour", "pouches"]
const SLOT_NAMES := {"sight": "Sight", "muzzle": "Muzzle", "grip": "Grip", "magazine": "Magazine", "rail": "Light and laser", "armour": "Armour", "pouches": "Pouches"}
const RIFLE_SLOTS := 5  # the first of them hang on the rifle; the rest are on the man

## What each does. A number is a share of what it was: "aim" the time it takes
## to his eye, "climb" the kick up and "side" sideways, "hip" how wide his
## rounds go from the hip, "reload" the time a magazine takes, "pace" how fast
## he goes on foot. "mag" rounds in a magazine; "hp" added to his own; "frags"
## grenades; "ammo" rounds in all; "quiet" a suppressor; "zoom" a scope.
const NOTHING := {"id": "none", "name": "None", "text": "As it comes."}
const FITTINGS := {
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


## Everything that goes in `slot` on `rifle`, in order.
static func choices(rifle: String, slot: String) -> Array:
	if GEAR.has(slot):
		return GEAR[slot]
	return (FITTINGS.get(rifle, FITTINGS["rifle"]) as Dictionary)[slot]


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
	for i in mini(kit.size(), said.size()):
		var at: Variant = said[i]
		if (at is int or at is float) and int(at) > 0 and int(at) < choices(rifle, SLOTS[i]).size():
			kit[i] = int(at)
	return kit


## What `kit` has in `slot`.
static func pick(rifle: String, kit: PackedInt32Array, slot: String) -> Dictionary:
	var i := SLOTS.find(slot)
	var from := choices(rifle, slot)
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
	out["ammo"] = int(number(rifle, kit, "ammo", float(w.ammo)))
	out["reload"] = float(w.reload) * share(rifle, kit, "reload")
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
	var it: Dictionary = choices(rifle, slot)[n]
	var issued_there: Dictionary = choices(rifle, slot)[0]
	for w: Array in [["zoom", "Four times closer"], ["quiet", "No flash, quiet"], ["light", "Light"], ["laser", "Aiming dot"]]:
		if it.get(w[0], false) != issued_there.get(w[0], false):
			out.push_front([w[1], it.has(w[0])])
	if float(it.get("flash", 1.0)) > 1.0:
		out.append(["Bigger flash", false])
	if it.has("frags"):
		out.append([_counted(int(it.frags) - 2, "grenade"), int(it.frags) > 2])
	if it.has("ammo"):
		var usual := int(Defs.WEAPONS[rifle].ammo)
		out.append([_counted(int(it.ammo) - usual, "round"), int(it.ammo) > usual])
	return out


static func _counted(n: int, what: String) -> String:
	return "%d %s%s" % [absi(n), what, "" if absi(n) == 1 else "s"]


static func _figures(rifle: String, kit: PackedInt32Array) -> Array:
	var w := weapon(rifle, Defs.WEAPONS[rifle], kit)
	var h: Array = w.handling
	return [
		["Handling", _bar(float(h[1]), 0.34, 0.13)],
		["Recoil control", _bar(float(h[2]) * (1.0 + float(h[3])), 0.017, 0.004)],
		["Hip fire", _bar(float(w.hip), 1.5, 0.45)],
		["Magazine", _bar(float(w.mag), 5.0, 45.0)],
		["Reload", _bar(float(w.reload), 3.4, 1.5)],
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
