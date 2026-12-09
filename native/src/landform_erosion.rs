use godot::prelude::*;

/// Landform._erode's rain, drop by drop: the same sums in the same order and
/// precision as the GDScript (its locals are doubles; heights, weights and the
/// reserve are stored as f32; Vector2 and Vector3 hold f32 and do their own
/// sums in f32), so a seed lays out the same hills to the bit with or without
/// this extension. Godot's min, max and lerp are written out to match it.
#[derive(GodotClass)]
#[class(base=RefCounted, init)]
struct LandformErosion {
    base: Base<RefCounted>,
}

#[inline(always)]
fn minf(a: f64, b: f64) -> f64 {
    if a < b {
        a
    } else {
        b
    }
}

#[inline(always)]
fn maxf(a: f64, b: f64) -> f64 {
    if a > b {
        a
    } else {
        b
    }
}

#[inline(always)]
fn lerpf(a: f64, b: f64, t: f64) -> f64 {
    a + (b - a) * t
}

#[inline(always)]
fn clampi(v: i64, lo: i64, hi: i64) -> i64 {
    if v < lo {
        lo
    } else if v > hi {
        hi
    } else {
        v
    }
}

#[godot_api]
impl LandformErosion {
    /// `starts` holds each drop's starting x and y (drawn from the seeded
    /// generator in GDScript); `steps` and `weights` are the brush. Returns the
    /// eroded heights, or an empty array if the inputs don't fit together.
    #[func]
    fn erode(
        &self,
        heights: PackedFloat32Array,
        reserve: PackedFloat32Array,
        n: i64,
        starts: PackedFloat32Array,
        steps: PackedInt32Array,
        weights: PackedFloat32Array,
        margin: f64,
    ) -> PackedFloat32Array {
        let cells = (n * n) as usize;
        if n < 8
            || heights.len() != cells
            || reserve.len() != cells
            || steps.len() != weights.len()
            || !starts.len().is_multiple_of(2)
        {
            return PackedFloat32Array::new();
        }
        let mut h: Vec<f32> = heights.as_slice().to_vec();
        let reserve = reserve.as_slice();
        let steps = steps.as_slice();
        let weights = weights.as_slice();
        let reach = steps
            .iter()
            .map(|s| s.unsigned_abs() as i64)
            .max()
            .unwrap_or(0);
        let lo = 3.0 + margin;
        let hi = n as f64 - 4.0 - margin;
        let nn = n as usize;
        for start in starts.as_slice().chunks_exact(2) {
            let (mut px, mut py) = (start[0], start[1]);
            let (mut dirx, mut diry) = (0.0f32, 0.0f32);
            let mut speed = 1.0f64;
            let mut water = 1.0f64;
            let mut sediment = 0.0f64;
            for _age in 0..45 {
                let sx = clampi(px as f64 as i64, 0, n - 2);
                let sz = clampi(py as f64 as i64, 0, n - 2);
                let sfx = px as f64 - sx as f64;
                let sfz = py as f64 - sz as f64;
                let si = (sz * n + sx) as usize;
                let ha = h[si] as f64;
                let hb = h[si + 1] as f64;
                let hc = h[si + nn] as f64;
                let hd = h[si + nn + 1] as f64;
                let old_x = lerpf(hb - ha, hd - hc, sfz) as f32;
                let old_y = lerpf(lerpf(ha, hb, sfx), lerpf(hc, hd, sfx), sfz) as f32;
                let old_z = lerpf(hc - ha, hd - hb, sfx) as f32;
                dirx = dirx * 0.25f32 - old_x * 0.75f32;
                diry = diry * 0.25f32 - old_z * 0.75f32;
                let l2 = dirx * dirx + diry * diry;
                if (l2 as f64) < 0.000001 {
                    break;
                }
                let l = l2.sqrt();
                dirx /= l;
                diry /= l;
                let nx = px + dirx;
                let ny = py + diry;
                if (nx as f64) < lo || (ny as f64) < lo || (nx as f64) >= hi || (ny as f64) >= hi {
                    break;
                }
                let sx = clampi(nx as f64 as i64, 0, n - 2);
                let sz = clampi(ny as f64 as i64, 0, n - 2);
                let sfx = nx as f64 - sx as f64;
                let sfz = ny as f64 - sz as f64;
                let si = (sz * n + sx) as usize;
                let ha = h[si] as f64;
                let hb = h[si + 1] as f64;
                let hc = h[si + nn] as f64;
                let hd = h[si + nn + 1] as f64;
                let delta = (lerpf(lerpf(ha, hb, sfx), lerpf(hc, hd, sfx), sfz) as f32) as f64
                    - old_y as f64;
                let capacity = maxf(-delta, 0.02) * speed * water * 3.0;
                if sediment > capacity || delta > 0.0 {
                    let deposit = if delta > 0.0 {
                        minf(delta, sediment)
                    } else {
                        (sediment - capacity) * 0.3
                    };
                    let dx = px as f64 as i64;
                    let dz = py as f64 as i64;
                    let dfx = px as f64 - dx as f64;
                    let dfz = py as f64 - dz as f64;
                    let di = (dz * n + dx) as usize;
                    h[di] = (h[di] as f64
                        + deposit * (1.0 - dfx) * (1.0 - dfz) * reserve[di] as f64)
                        as f32;
                    h[di + 1] = (h[di + 1] as f64
                        + deposit * dfx * (1.0 - dfz) * reserve[di + 1] as f64)
                        as f32;
                    h[di + nn] = (h[di + nn] as f64
                        + deposit * (1.0 - dfx) * dfz * reserve[di + nn] as f64)
                        as f32;
                    h[di + nn + 1] = (h[di + nn + 1] as f64
                        + deposit * dfx * dfz * reserve[di + nn + 1] as f64)
                        as f32;
                    sediment -= deposit;
                } else {
                    let amount = minf((capacity - sediment) * 0.24, -delta);
                    let cx = px as i32 as i64;
                    let cy = py as i32 as i64;
                    let at = cy * n + cx;
                    if at - reach < 0 || at + reach >= cells as i64 {
                        return PackedFloat32Array::new();
                    }
                    for (step, weight) in steps.iter().zip(weights) {
                        let i = (at + *step as i64) as usize;
                        let removed =
                            minf(h[i] as f64, amount * *weight as f64) * reserve[i] as f64;
                        h[i] = (h[i] as f64 - removed) as f32;
                        sediment += removed;
                    }
                }
                speed = maxf(0.01, speed * speed - delta * 0.4).sqrt();
                water *= 0.97;
                px = nx;
                py = ny;
            }
        }
        PackedFloat32Array::from(h.as_slice())
    }
}
