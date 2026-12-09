use godot::prelude::*;

/// Landform.reserve_disc for a whole batch of discs: where hills give way to
/// graded ground round roads, rivers, ponds and settlements. The same sums
/// in the same precision as the GDScript (doubles for the locals, f32 for the
/// arrays, Vector2's length taken in f32, Godot's smoothstep and min written
/// out), so a seed lays out the same ground to the bit with or without this
/// extension. A road is reserved as a chain of overlapping discs, a couple of
/// thousand on a map, each over thousands of cells: seconds in GDScript.
#[derive(GodotClass)]
#[class(base=RefCounted, init)]
struct LandformReserve {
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
fn clampf(v: f64, lo: f64, hi: f64) -> f64 {
    if v < lo {
        lo
    } else if v > hi {
        hi
    } else {
        v
    }
}

/// Godot's Math::smoothstep (double).
#[inline(always)]
fn smoothstep(from: f64, to: f64, s: f64) -> f64 {
    if (from - to).abs() < 0.00001 || from == to {
        return if from <= to {
            if s <= from {
                0.0
            } else {
                1.0
            }
        } else if s <= to {
            1.0
        } else {
            0.0
        };
    }
    let t = clampf((s - from) / (to - from), 0.0, 1.0);
    t * t * (3.0 - 2.0 * t)
}

#[godot_api]
impl LandformReserve {
    /// `discs`: x, z, radius, blend and level of each disc in turn (x and z as
    /// the f32 the Vector3 held). Returns [reserve, calm], or an empty array if
    /// the inputs don't fit together.
    #[func]
    fn reserve_discs(
        &self,
        reserve: PackedFloat32Array,
        calm: PackedFloat32Array,
        n: i64,
        half: f64,
        step: f64,
        discs: PackedFloat64Array,
    ) -> VarArray {
        let mut result = VarArray::new();
        let n = n as usize;
        if n < 2 || reserve.len() != n * n || calm.len() != n * n || !discs.len().is_multiple_of(5)
        {
            return result;
        }
        let mut res: Vec<f32> = reserve.as_slice().to_vec();
        let mut cal: Vec<f32> = calm.as_slice().to_vec();
        let top = (n - 1) as i64;
        for d in discs.as_slice().chunks_exact(5) {
            let (px, pz, radius, blend, level) = (d[0], d[1], d[2], d[3], d[4]);
            let reach = radius + if blend > level { blend } else { level };
            let lox = (((px - reach + half) / step).floor() as i64).clamp(0, top);
            let loz = (((pz - reach + half) / step).floor() as i64).clamp(0, top);
            let hix = (((px + reach + half) / step).ceil() as i64).clamp(0, top);
            let hiz = (((pz + reach + half) / step).ceil() as i64).clamp(0, top);
            for z in loz..=hiz {
                let dz = (z as f64 * step - half - pz) as f32;
                for x in lox..=hix {
                    let dx = (x as f64 * step - half - px) as f32;
                    let dist = (dx * dx + dz * dz).sqrt() as f64;
                    let i = z as usize * n + x as usize;
                    res[i] = minf(res[i] as f64, smoothstep(radius, radius + blend, dist)) as f32;
                    if level > 0.0 {
                        cal[i] =
                            minf(cal[i] as f64, smoothstep(radius, radius + level, dist)) as f32;
                    }
                }
            }
        }
        result.push(&PackedFloat32Array::from(res.as_slice()).to_variant());
        result.push(&PackedFloat32Array::from(cal.as_slice()).to_variant());
        result
    }
}
