class_name SeaColors
extends RefCounted
## Simplified national ensigns used in Port and at the masthead.
const STEEL := Color("abb1ae")
const LIGHT := Color("c9ceca")
const PIPE := Color("7a8383")
const IRON := Color("424e54")
const ROOF := Color("636a68")
const DARK := Color("242d33")
const HOLE := Color("10191e")
const GLASS := Color("21363e")
const TEAK := Color("b59972")
const CANVAS := Color("cec6a6")
const LIFE := Color("a9512b")
const HULL := {"JP":"758288", "US":"9caab1", "DE":"9fa5a7", "UK":"919da5",
	"IT":"a6acac", "SU":"76828b", "FR":"91a0a9", "AH":"919792", "NL":"798889",
	"CA":"919da5","NZ":"919da5","AU":"919da5","PL":"838f9d"}
const NUMBERS := {"arizona":"39", "north_carolina":"55", "iowa":"61", "new_jersey":"62",
	"missouri":"63", "wisconsin":"64", "massachusetts":"59", "indiana":"58", "alabama":"60",
	"cleveland":"55", "baltimore":"68", "fletcher":"445", "kidd":"661", "johnston":"557",
	"somers":"381", "gearing":"710", "laffey":"724", "aviere":"AV", "cossack":"F03", "jervis":"F00",
	"haida":"G63","huron":"G24","black":"666"}
static var flags: Dictionary[String, Texture2D] = {}


static func livery(s: SeaSpec) -> int:
	if s.id in ["bismarck", "prinz_eugen"]:
		return 1
	if s.id in ["tirpitz", "duke_of_york", "belfast", "cossack", "iowa", "richelieu", "kidd", "admiral_hipper","huron","perth","black","fiji","leander"]:
		return 3
	if s.id in ["gorizia", "johnston", "warspite", "gremyashchy", "fuyutsuki", "le_terrible", "z_39","haida","uganda","hobart","gambia"]:
		return 4
	if s.navy == "IT":
		return 5
	return 2 if s.navy == "US" and s.id != "arizona" else 0


static func plate(p: SeaArmor.Plate) -> Color:
	if p.group == SeaArmor.MACHINERY:
		return UiKit.BAD if p.title == SeaArmor.MAGAZINE else (UiKit.ACCENT if p.title == SeaArmor.BOILER else UiKit.INTEL)
	return armor(p.mm)


static func armor(mm: int) -> Color:
	if mm < 30:
		return Color("4fb5cc")
	if mm < 75:
		return Color("57cfaa")
	if mm < 150:
		return Color("cfce62")
	if mm < 300:
		return Color("ef9344")
	return Color("e55948")


static func flag(navy: String) -> Texture2D:
	if not flags.has(navy):
		var img := Image.create_empty(96, 56, false, Image.FORMAT_RGB8)
		for y: int in 56:
			for x: int in 96:
				img.set_pixel(x, y, _flag(navy, x, y))
		img.generate_mipmaps()
		flags[navy] = ImageTexture.create_from_image(img)
	return flags[navy]


static func _flag(navy: String, x: int, y: int) -> Color:
	var white := Color("f0eee1")
	var red := Color("b63137")
	var blue := Color("17355e")
	match navy:
		"US":
			if x < 49 and y < 30:
				return white if x % 6 in [2,3] and y % 5 in [2,3] else blue
			return red if (y * 13 / 56) % 2 == 0 else white
		"JP":
			return red if Vector2(x - 48, y - 28).length_squared() < 280 else white
		"PL":
			return white if y < 28 else red
		"CA", "AU", "NZ":
			if x < 48 and y < 28:
				return _flag("UK", x * 2, y * 2)
			if navy == "CA":
				# Wartime Red Ensign with a simplified shield.
				if x > 63 and x < 82 and y > 16 and y + absi(x - 72) < 44:
					return white if y > 29 else (blue if x > 72 else Color("deb04a"))
				return red
			if navy == "AU" and Vector2(x-24,y-41).length_squared() < 34:
				return white
			for star: Vector2 in [Vector2(73,10),Vector2(88,22),Vector2(57,28),Vector2(74,45)]:
				var d := star.distance_to(Vector2(x,y))
				if d < 4:
					return red if navy == "NZ" and d < 2.9 else white
			return white if navy == "AU" and Vector2(x-82,y-33).length_squared() < 6 else blue
		"UK":
			var cross := mini(absi(48 - x), absi(28 - y))
			if cross < 9:
				return red if cross < 5 else white
			var saltire := absf(absf(x - 48) * 56.0 / 96.0 - absf(y - 28))
			return red if saltire < 1.6 else (white if saltire < 5.5 else blue)
		"DE":
			var dx := absi(34 - x)
			var dy := absi(28 - y)
			var disc := Vector2(dx,dy).length()
			var cross := mini(dx,dy)
			if disc <= 15:
				# A Maltese cross in place of the wartime political emblem.
				var arm := maxi(dx,dy)
				return DARK if disc >= 13 or (arm <= 10 and cross <= 2.0 + arm*arm*0.028) else white
			return DARK if cross < 4 or cross == 6 else (white if cross < 8 else red)
		"FR", "IT":
			if x < 32:
				return blue if navy == "FR" else Color("20705d")
			return red if x >= 64 else white
		"SU":
			if y > 43:
				return Color("17609a")
			var delta := Vector2(x - 37, 21 - y)
			return red if delta.length() < 11 + 5 * cos(5.0 * atan2(delta.x, delta.y)) else white
		"NL":
			return red if y < 19 else (white if y < 38 else blue)
	return white if y > 18 and y < 38 else red
