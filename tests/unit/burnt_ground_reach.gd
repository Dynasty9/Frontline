extends UnitTest
## The ground a fire burns is painted on a disc (GroundFires._burn_disc) by
## BURN_SHADER, which lets the burn run out past the fire's own radius in
## places. The disc must be wide enough for all of it: where it isn't, the
## black ground ends in the disc's own clean edge.

const SEEDS := 12
const DIRECTIONS := 90


func test_the_burn_ends_before_its_disc_does() -> void:
	var noise: Image = Vfx.texture_images().noise
	for r: float in [2.2, 3.9, 6.0, 12.0]:
		var worst := 0.0
		var cut := 0.0
		for s in SEEDS:
			for i in DIRECTIONS:
				var dir := Vector2.from_angle(i * TAU / DIRECTIONS)
				var seed_v := s * 10.0 / SEEDS
				worst = maxf(worst, _burnt_at(noise, dir, GroundFires.burn_reach(r), r, seed_v))
				cut = maxf(cut, _burnt_at(noise, dir, r * 1.4, r, seed_v))
		assert(worst < 0.02, "A fire %.1f m across still burns %.2f of the ground at its disc's edge" % [r, worst])
		if r < 4.0:
			assert(cut > 0.2, "A disc 1.4 times the fire should cut the burn off, or this checks nothing (%.2f)" % cut)


## How singed the ground is `d` out along `dir` once the fire has spread all
## the way to `r`, the wind behind it (BURN_SHADER's "singe").
func _burnt_at(noise: Image, dir: Vector2, d: float, r: float, seed_v: float) -> float:
	var wp := dir * d + Vector2(seed_v * 3.1, seed_v * 1.3)
	var rag := _noise(noise, dir * 0.16 + Vector2(seed_v, seed_v * 0.7)).r - 0.5
	var surge := _noise(noise, dir * 0.13 + Vector2(r * 0.09 + seed_v * 1.7, seed_v * 0.3)).g - 0.5
	var f := r * clampf(1.0 + 0.4 + rag * 0.45 + surge * 0.5, 0.45, 1.3)
	var fray := (_noise(noise, wp * 0.17).r - 0.5) * 1.2 + (_noise(noise, wp * 0.38).r - 0.5) + (_noise(noise, wp * 1.1).g - 0.5) * 0.5
	var ash := _noise(noise, wp * 0.55).g
	return (1.0 - smoothstep(f - 0.1, f + 0.5 + 0.5 * fray + 0.3 * ash, d + fray * (0.35 + r * 0.12))) * 0.8


func _noise(noise: Image, uv: Vector2) -> Color:
	var size := noise.get_width()
	return noise.get_pixel(posmod(floori(uv.x * size), size), posmod(floori(uv.y * size), size))
