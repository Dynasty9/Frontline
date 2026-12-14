class_name SeaPaint
extends RefCounted
## Elevations run from stem to stern in thousandths of the ship's length.
## Y is height above water. In plan it is distance to starboard from centre.
const BOOK := preload("res://assets/sea/paint.json")
const SHADER := preload("res://scripts/game/sea/ship_paint.gdshader")
const LETTERS := "0123456789AFGHVX"
const STENCIL := preload("res://assets/sea/stencil.svg")
const STANDARD := "standard"
const PREFERENCES := "user://sea-paint.cfg"
static var shader: Shader

var key: String
var fit: Dictionary
var panels: Image
var pattern: Texture2D
var rows := Vector4(-1,-1,-1,0)


static func choices(id: String) -> Dictionary:
	var ship: Dictionary = BOOK.data.ships[id]
	var standard := {"name":"Standard", "hull":SeaColors.HULL[SeaSpec.of(id).navy],
		"works":"abb1b0", "roof":"70777b"}
	if ship.has("number"):
		standard.number = ship.number
	var finishes := {STANDARD:standard, "service":_mix(ship)}
	for extra: String in ship.get("variants",{}):
		finishes[extra] = _mix(ship.variants[extra])
	return finishes


static func _mix(entry: Dictionary) -> Dictionary:
	var colors: Dictionary = BOOK.data.paints[entry.paint]
	return colors.merged(entry,true)


## The little sample shows the vertical paint, with the deck along the top.
static func swatch(coat: Dictionary) -> Texture2D:
	var chips: Array = [coat.hull,coat.works]
	for shape: Array in coat.get("port",[]):
		chips.append(shape[0])
	var chip := Image.create_empty(32,16,false,Image.FORMAT_RGB8)
	chip.fill(Color(str(coat.get("deck",coat.roof))))
	if coat.get("recognition",false):
		for i: int in 6:
			chip.fill_rect(Rect2i(i*3,0,3,4),Color("b94436") if i%2 else Color("eee6cd"))
	for i: int in chips.size():
		var x := i*32/chips.size()
		chip.fill_rect(Rect2i(x,4,(i+1)*32/chips.size()-x,12),Color(str(chips[i])))
	return ImageTexture.create_from_image(chip)


func _init(id: String, finish := STANDARD) -> void:
	var options := choices(id)
	key = finish if options.has(finish) else STANDARD
	fit = options[key]
	var shapes := ""
	var bands := 0
	for i: int in 3:
		var view: String = ["port","starboard","plan"][i]
		if not fit.has(view):
			if i == 1:
				rows.y = rows.x
			continue
		rows[i] = bands
		var origin := 250*bands + (125 if i == 2 else 0)
		shapes += '<g transform="translate(0 %d)">' % origin
		for path: Array in fit[view]:
			shapes += '<path fill="#%s" d="%s"/>' % path
		shapes += '</g>'
		bands += 1
	if bands == 0:
		return
	rows.w = 1.0/bands
	panels = Image.new()
	var svg := '<svg xmlns="http://www.w3.org/2000/svg" width="1536" height="%d" viewBox="0 0 1000 %d">%s</svg>' % [384*bands,250*bands,shapes]
	var error := panels.load_svg_from_string(svg)
	assert(error == OK, id)
	# Filter colour and coverage together to avoid a dark rim at the edges.
	panels.premultiply_alpha()
	panels.generate_mipmaps()


## Register textures once, on the render thread's caller. An unpatterned
## finish needs no texture. The manufactured parts stay shared.
func dress(material: ShaderMaterial, s: SeaSpec) -> void:
	if not shader:
		shader = SHADER
		if Mats.per_material:
			shader = Shader.new()
			shader.code = Mats.code(SHADER.code)
	material.shader = shader
	material.set_shader_parameter("grain",Mats.noise_tex())
	var bounds := s.hull().extents
	material.set_shader_parameter("length_m",bounds.size.z)
	material.set_shader_parameter("stem",bounds.position.z)
	material.set_shader_parameter("freeboard",s.freeboard)
	for area: String in ["hull","works","roof","deck","bottom"]:
		if fit.has(area):
			var c := Color(str(fit[area]))
			material.set_shader_parameter(area+"_coat",Vector3(c.r,c.g,c.b))
	material.set_shader_parameter("rows",rows)
	if panels:
		pattern = ImageTexture.create_from_image(panels)
		panels = null
	if pattern:
		material.set_shader_parameter("panels",pattern)
	if fit.has("boot"):
		material.set_shader_parameter("belt_y",float(fit.boot)*s.freeboard)
	if fit.get("recognition",false):
		material.set_shader_parameter("recognition_m",SeaFittings.breakwater(s)-bounds.position.z)
	if s.family=="Yamato":
		material.set_shader_parameter("air_walk",Vector2(8.29,.119) if s.id=="yamato" else Vector2(8.12,0))
	material.set_shader_parameter("stencil",STENCIL)
	material.set_shader_parameter("draft_m",s.draft)
	material.set_shader_parameter("feet",s.navy in ["US","UK","AU","NZ","CA"])
	if fit.has("number"):
		var code: String = fit.number[0]
		var digits := Vector4.ZERO
		for i: int in code.length():
			digits[i] = LETTERS.find(code[i])
		var ink := Color(str(fit.number[1]))
		material.set_shader_parameter("digits",digits)
		material.set_shader_parameter("ink",Vector3(ink.r,ink.g,ink.b))
		material.set_shader_parameter("counterchange",fit.get("counterchange",false))
		# Station, letter height, distance below the local sheer, count.
		material.set_shader_parameter("pennant",Vector4(fit.number[2],fit.number[3],fit.number[4],code.length()))


## Paint is laid down with a gun stowed. It turns and recoils with that
## gun afterwards, including in the isolated armament preview.
func register_mount(part: MeshInstance3D, m: SeaSpec.Mount, tube := false, underway := false) -> void:
	if not tube and m.type == SeaSpec.Battery.MAIN:
		var crown: String = fit.crowns[m.number-1] if fit.has("crowns") else ""
		if crown or Mats.get_inst(part,&"crown") != null:
			var c := Color(crown) if crown else Color.BLACK
			Mats.set_inst(part,&"crown",Vector3(c.r,c.g,c.b))
	if (not pattern and not underway) or Mats.get_inst(part,&"stowed") != null:
		return
	var at := m.pos
	if tube:
		at += m.cradle().rotated(Vector3.UP,m.rest)
	Mats.set_inst(part,&"stowed",Vector4(at.x,at.y,at.z,m.rest))
