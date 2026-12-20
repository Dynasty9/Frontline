use godot::prelude::*;

#[derive(GodotClass)]
#[class(base=RefCounted, init)]
struct TerrainRay {
    base: Base<RefCounted>,
}

#[godot_api]
impl TerrainRay {
    // Borrow the current maps for this call only. Retaining them would force a
    // full copy on the next crater or trench edit.
    #[func]
    fn first_sample(
        &self,
        a: Vector3,
        b: Vector3,
        count: i32,
        width: i32,
        heights: PackedFloat32Array,
        trenches: PackedByteArray,
    ) -> i32 {
        trace(a, b, count, width, heights.as_slice(), trenches.as_slice())
    }
}

// Positive = first obstructed sample, zero = clear, -1 = ask the script
// (trench floors depend on the exact shapes of live structures).
fn trace(a: Vector3, b: Vector3, count: i32, width: i32, dh: &[f32], trench: &[u8]) -> i32 {
    let n = width as usize;
    if width <= 0
        || n.checked_mul(n) != Some(trench.len())
        || trench.len().checked_mul(4) != Some(dh.len())
    {
        return -1;
    }
    let half = width as f64 * 0.5;
    let stride = n * 2;
    let delta = b - a;
    for i in 1..=count {
        // Vector3.lerp uses single precision, deform_at uses double.
        let p = a + delta * ((i as f64 / count as f64) as f32);
        if p.x.abs() as f64 > half || p.z.abs() as f64 > half {
            continue;
        }
        let x = p.x as f64 + half;
        let z = p.z as f64 + half;
        if trench[(z as usize).min(n - 1) * n + (x as usize).min(n - 1)] != 0 {
            return -1;
        }
        let fx = x * 2.0 - 0.5;
        let fz = z * 2.0 - 0.5;
        let ix = (fx as usize).min(stride - 2);
        let iz = (fz as usize).min(stride - 2);
        let tx = (fx - ix as f64).clamp(0.0, 1.0);
        let tz = (fz - iz as f64).clamp(0.0, 1.0);
        let offset = iz * stride + ix;
        let row = |j: usize| {
            let left = dh[j] as f64;
            left + (dh[j + 1] as f64 - left) * tx
        };
        let low = row(offset);
        if (p.y as f64) < low + (row(offset + stride) - low) * tz {
            return i;
        }
    }
    0
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn crossing_and_trench_fallback() {
        let a = Vector3::new(-2.0, 1.0, 0.0);
        let b = Vector3::new(2.0, -1.0, 0.0);
        let mut heights = [0.0; 16];
        assert_eq!(trace(a, b, 4, 2, &heights, &[0; 4]), 3);
        assert_eq!(trace(a, b, 4, 2, &heights, &[0, 0, 0, 1]), -1);
        heights[5] = 0.4;
        assert_eq!(trace(a, b, 4, 2, &heights, &[0; 4]), 2);
        assert_eq!(trace(a, a, 1, 2, &heights, &[0; 4]), 0);
        assert_eq!(trace(a, b, 4, 2, &[], &[]), -1);
    }
}
