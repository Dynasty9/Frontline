class_name PeriodDress
extends RefCounted
## What the men wear in a battle fought in another year or another country: a
## mission names its own (MissionList "dress"), and both sides are dressed for
## it instead of for this war. It takes the place of the colours
## SoldierModel._palette picks and the items SoldierGear.outfit does; how a man
## fights is no different for it.

## Mogadishu, 1993: Rangers in three-colour desert uniforms under tan-covered
## helmets, assault teams in black vests, and militia in whatever they had on
## when the helicopters came over: a shirt, light trousers, one spare magazine.
const MOGADISHU := "mogadishu"

## A Ranger's helmet cover and vest, tinted from the grey ones.
const TAN := Color(1.0, 0.86, 0.62)
const OLIVE := Color(0.74, 0.74, 0.5)
const BLACK := Color(0.2, 0.2, 0.21)
## Somali faces, tinted from the faces everyone shares.
const BROWN: Array[Color] = [Color(0.46, 0.37, 0.31), Color(0.37, 0.29, 0.24), Color(0.53, 0.42, 0.35), Color(0.32, 0.25, 0.21)]
const SHIRTS: Array[String] = ["shirt_white", "shirt_blue", "shirt_ochre", "shirt_red", "shirt_green", "shirt_stripe", "shirt_white", "shirt_stripe"]
const TROUSERS: Array[Color] = [Color(0.36, 0.31, 0.24), Color(0.2, 0.22, 0.27), Color(0.46, 0.42, 0.34), Color(0.26, 0.24, 0.2), Color(0.3, 0.34, 0.36), Color(0.5, 0.47, 0.42)]
const HEADS: Array[String] = ["head_a", "head_b", "head_c", "shemagh", "head_a", "head_c"]

static var on := ""  # the dress of the battle being fought ("": this war's own)


## The colours of his clothes, over those his side would have had on.
static func palette(k: Dictionary, team: int, utype: String, rng_seed: int) -> void:
	if on != MOGADISHU or team < 0:
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = rng_seed ^ 0x1993
	if team == 0:
		k.top_kind = "camo/desert"
		k.top = Res.vary(Color(Camo.PATTERNS["desert"].cols[0]), 0.015, rng)
		k.armor = Color(0.13, 0.13, 0.13) if _operator(utype) else Color(0.27, 0.28, 0.19)
		k.web = Color(0.2, 0.2, 0.14)
		k.pouch = Color(0.24, 0.25, 0.17)
		k.boot = Color(0.36, 0.28, 0.19)
		k.swat_pattern = "desert"
		k.swat_gear = Color(0.1, 0.09, 0.07)
	else:
		var skin := BROWN[posmod(rng_seed, BROWN.size())]
		k.skin = Color(0.56, 0.45, 0.38) * skin * 1.4
		k.glove = k.skin
		k.glove_kind = "skin"
		k.hair = Color(0.04, 0.035, 0.03)
		var shirt: String = SHIRTS[rng.randi() % SHIRTS.size()]
		k.top_kind = "camo/" + shirt
		k.top = Color(Camo.PATTERNS[shirt].cols[0])
		k.armor = Color(0.3, 0.27, 0.2)
		k.rolled = true
		k.swat_pattern = shirt
		k.swat_legs = TROUSERS[rng.randi() % TROUSERS.size()]
		# (bare hands and dusty sandals, near enough)
		k.swat_gear = Color(0.13, 0.085, 0.06)
		k.pants_kind = "suit"
		k.pants = k.swat_legs
		return
	k.pants_kind = k.top_kind
	k.pants = k.top


## What he wears over them.
static func outfit(utype: String, team: int, way: int, rng: RandomNumberGenerator) -> Dictionary:
	var u: Dictionary = Defs.UNITS.get(utype, {})
	var out := {}
	if team == 0:
		out[SoldierGear.FACES[way % SoldierGear.FACES.size()]] = Color.WHITE
		var black := _operator(utype)
		out["helmet"] = BLACK if black else TAN
		if way % 2 == 0:
			out["goggles"] = Color.WHITE
		out["carrier" if not u.get("crew", false) else "flak_vest"] = BLACK if black else OLIVE
		out["canteen"] = OLIVE
		out["aid_pouch"] = OLIVE
		out["dump_pouch" if u.get("mg", false) else "mag_pouch"] = OLIVE
		return out
	var head: String = HEADS[way % HEADS.size()]
	out[head] = BROWN[way % BROWN.size()]
	# one in three has a rig, off a soldier who doesn't need it any more
	if u.get("mg", false) or way % 3 == 0:
		out["chest_rig"] = Color(rng.randf_range(0.85, 1.05), rng.randf_range(0.82, 1.0), rng.randf_range(0.72, 0.9))
	elif way % 3 == 1:
		out["dump_pouch"] = Color.WHITE
	if _launcher(u) and rng.randf() < 0.5:
		out["canteen"] = Color.WHITE
	return out


## The assault teams' breachers and rocket men are told apart from the Rangers.
static func _operator(utype: String) -> bool:
	return utype == "at_soldier" or utype == "engineer"


static func _launcher(u: Dictionary) -> bool:
	return int(u.get("rockets", 0)) > 0
