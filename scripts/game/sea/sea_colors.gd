class_name SeaColors
extends RefCounted
## Workshop colours, national badges and naval ensigns.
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
## Port badge, naval ensign and jack, indexed across four columns.
const CLOTH := preload("res://assets/sea/ensigns.svg")
const FLAGS := {
	"US": [0,0,1], "UK": [2,3,2], "CA": [4,3,5], "AU": [6,3,6], "NZ": [7,3,7],
	"JP": [8,9,8], "DE": [10,10,11], "IT": [12,12,13], "FR": [14,23,23],
	"NL": [15,15,16], "PL": [17,18,19], "SU": [20,20,21], "AH": [22,22,22]
}
const ASPECT := [1.9,1.41,2,2,2,2,2,2,1.5,1.5,1.67,1.67,1.5,1,1.5,1.5,1.5,1.6,2.1,1.25,1.5,1.5,1.5,1.5]
static var flags: Dictionary[String, Texture2D] = {}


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
		var cell: int = FLAGS[navy][0]
		var tile := AtlasTexture.new()
		tile.atlas = CLOTH
		var width := CLOTH.get_size()/Vector2(4,6)
		tile.region = Rect2(Vector2(cell%4,cell/4)*width,width)
		tile.filter_clip = true
		flags[navy] = tile
	return flags[navy]
