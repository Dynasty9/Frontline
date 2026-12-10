class_name BattleScars
extends RefCounted
## What shelling does to the ground, built up burst by burst: no decal or mesh
## a shell, but two channels of the grass's scar map (Grass.scar_img, a metre a
## texel, sent to the graphics card a tile at a time), read by the ground's and
## the grass's shaders.
##
##  - blue, churned earth: the soil a burst threw out lies over the turf round
##    its hole, thick at the lip and thinning out in rays; where bursts overlap
##    it adds up until the ground is all turned over and nothing grows.
##  - alpha, soot: dark round a high-explosive burst, black and ashy where fuel
##    burnt or a grass fire went through. Fresh earth thrown over old soot
##    buries most of it.
##
## Each burst touches only the few dozen texels round it, so a barrage of
## hundreds costs what the first shell did: the map holds the sum.

## The map's channels as the shaders read them (Grass.scar_img).
const CHURN := 2
const SOOT := 3

## Rendering on Compatibility (the browser) has no texture unit to spare for
## the map in the ground's shader: there soot stays a decal (Vfx.scorch).
static var _on_ground := -1


static func on_ground() -> bool:
	if _on_ground < 0:
		_on_ground = 0 if RenderingServer.get_current_rendering_method() == "gl_compatibility" else 1
	return _on_ground == 1


## A burst on open ground of `size` (Fx sizes: 0.3 a cannon shell, 1 a mortar
## bomb, 2+ a heavy shell or a bomb), of `kind` ("he", "frag", "fuel", "ac").
static func blast(grass: Grass, p: Vector3, size: float, kind := "he") -> void:
	if grass == null or grass.scar_img == null:
		return
	var rad := 0.6 + 0.8 * size  # the hole's own radius (TerrainMap._stamp_crater)
	var reach := rad * (2.6 if size >= 0.9 else 2.0)
	var throw := 1.0  # how much earth it throws
	var soot := 0.42
	var soot_r := rad * 0.95
	var patchy := 0.35  # (how much the rays break the soot up)
	match kind:
		"frag":
			throw = 0.5
			soot = 0.3
			soot_r = rad * 0.7
		"fuel":
			throw = 0.35  # it burns more than it digs
			soot = 0.95
			soot_r = rad * 2.1
			patchy = 0.1
			reach = maxf(reach, soot_r * 1.2)
		"ac":
			throw = 0.6
			soot = 0.25
	if size < 0.9:
		throw *= 0.75
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(Vector2i(int(round(p.x * 8.0)), int(round(p.z * 8.0))))
	var rays := float(rng.randi_range(5, 9))
	var ph1 := rng.randf() * TAU
	var ph2 := rng.randf() * TAU
	var lean := rng.randf() * TAU  # (a shell comes in at an angle: more is thrown forward)
	_paint(grass, p, reach, func(d: float, ang: float, cur: Color) -> Color:
		var ray := pow(0.5 + 0.5 * sin(ang * rays + ph1), 2.0) * 0.6 + 0.4 * (0.5 + 0.5 * sin(ang * (rays + 3.0) + ph2))
		ray *= 0.8 + 0.2 * cos(ang - lean)
		var earth := 0.0
		if d < rad * 1.1:
			earth = 1.0
		else:
			var u := (d - rad * 1.1) / maxf(reach - rad * 1.1, 0.5)
			earth = pow(clampf(1.0 - u, 0.0, 1.0), 1.6) * lerpf(0.3, 1.0, ray) * 0.85
		earth *= throw
		var burnt := soot * exp(-pow(d / soot_r, 2.0) * 1.6) * lerpf(1.0 - patchy, 1.0, ray)
		var churn := 1.0 - (1.0 - cur.b) * (1.0 - earth)
		var black := cur.a * (1.0 - earth * 0.6)
		black = 1.0 - (1.0 - black) * (1.0 - burnt)
		return Color(cur.r, cur.g, churn, black))


## Soot without a hole: a grass fire's burnt ground, a burnt-out building's
## footprint (`d` across, `strength` how black).
static func scorch(grass: Grass, p: Vector3, d: float, strength := 1.0) -> void:
	if grass == null or grass.scar_img == null:
		return
	var r := d * 0.5
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(Vector2i(int(round(p.x * 4.0)), int(round(p.z * 4.0)))) + 17
	var ph := rng.randf() * TAU
	var k := float(rng.randi_range(3, 6))
	_paint(grass, p, r * 1.2, func(dist: float, ang: float, cur: Color) -> Color:
		var edge := r * (0.85 + 0.15 * sin(ang * k + ph))
		var burnt := strength * (1.0 - smoothstep(edge * 0.6, edge * 1.15, dist))
		return Color(cur.r, cur.g, cur.b, 1.0 - (1.0 - cur.a) * (1.0 - burnt)))


## Runs `f(distance, angle, texel) -> texel` over the map's texels within
## `reach` of `p`, and sends the tiles touched.
static func _paint(grass: Grass, p: Vector3, reach: float, f: Callable) -> void:
	var img := grass.scar_img
	var half := MapDims.HALF
	var n := img.get_width()
	var ri := int(ceil(reach)) + 1
	var cx := floori(p.x + half)
	var cz := floori(p.z + half)
	var x0 := maxi(0, cx - ri)
	var x1 := mini(n - 1, cx + ri)
	var z0 := maxi(0, cz - ri)
	var z1 := mini(n - 1, cz + ri)
	if x1 < x0 or z1 < z0:
		return  # off the map
	for z in range(z0, z1 + 1):
		var dz := z + 0.5 - half - p.z
		for x in range(x0, x1 + 1):
			var dx := x + 0.5 - half - p.x
			var d := sqrt(dx * dx + dz * dz)
			if d > reach:
				continue
			var cur := img.get_pixel(x, z)
			var nv: Color = f.call(d, atan2(dz, dx), cur)
			if not nv.is_equal_approx(cur):
				img.set_pixel(x, z, nv)
	grass.scar_changed(Rect2i(x0, z0, x1 - x0 + 1, z1 - z0 + 1))
