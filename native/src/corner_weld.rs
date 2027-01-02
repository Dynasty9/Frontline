use godot::prelude::*;

/// Corners that are the same, shared (StructureView's blocks). A merged mesh
/// is a plain triangle list, three corners of its own a triangle, and the
/// graphics card works every one of them out, in the depth pass, the picture
/// and each shadow map, though most are the same corner as a neighbour's.
/// Here each corner is told the first one just like it, for the mesh's index:
/// the vertices stay where they are (a piece leaving the block is blanked out
/// of them by its place), and the triangles drawn are the same to the bit.
#[derive(GodotClass)]
#[class(no_init, base=RefCounted)]
pub struct CornerWeld {
    base: Base<RefCounted>,
}

const NONE: u32 = u32::MAX;

fn mix(h: u64, bits: u32) -> u64 {
    (h.rotate_left(5) ^ u64::from(bits)).wrapping_mul(0x517c_c1b7_2722_0a95)
}

/// For each of `n` corners the first one for which `same` holds.
fn first_of_each(
    n: usize,
    hash: impl Fn(usize) -> u64,
    same: impl Fn(usize, usize) -> bool,
) -> Vec<i32> {
    let size = (n * 2).next_power_of_two().max(2);
    let shift = 64 - size.trailing_zeros();
    let mut table = vec![NONE; size];
    let mut out = vec![0i32; n];
    for (k, slot) in out.iter_mut().enumerate() {
        let mut at = (hash(k) >> shift) as usize;
        loop {
            let held = table[at];
            if held == NONE {
                table[at] = k as u32;
                *slot = k as i32;
                break;
            }
            if same(held as usize, k) {
                *slot = held as i32;
                break;
            }
            at = (at + 1) & (size - 1);
        }
    }
    out
}

fn bits3(v: Vector3) -> [u32; 3] {
    [v.x.to_bits(), v.y.to_bits(), v.z.to_bits()]
}

#[godot_api]
impl CornerWeld {
    /// The first corner just like each (place, normal, colour and texture
    /// place, to the bit; an empty list of any but the first isn't compared),
    /// counted from `at`, where the piece starts in its block's mesh.
    #[func]
    fn weld(
        v: PackedVector3Array,
        n: PackedVector3Array,
        c: PackedColorArray,
        uv: PackedVector2Array,
        at: i32,
    ) -> PackedInt32Array {
        let v = v.as_slice();
        let count = v.len();
        let n = if n.len() == count { n.as_slice() } else { &[] };
        let c = if c.len() == count { c.as_slice() } else { &[] };
        let uv = if uv.len() == count {
            uv.as_slice()
        } else {
            &[]
        };
        let colour = |k: usize| {
            [
                c[k].r.to_bits(),
                c[k].g.to_bits(),
                c[k].b.to_bits(),
                c[k].a.to_bits(),
            ]
        };
        let place = |k: usize| [uv[k].x.to_bits(), uv[k].y.to_bits()];
        let hash = |k: usize| {
            let mut h = 0u64;
            for b in bits3(v[k]) {
                h = mix(h, b);
            }
            if !n.is_empty() {
                for b in bits3(n[k]) {
                    h = mix(h, b);
                }
            }
            if !uv.is_empty() {
                for b in place(k) {
                    h = mix(h, b);
                }
            }
            h
        };
        let same = |a: usize, b: usize| {
            bits3(v[a]) == bits3(v[b])
                && (n.is_empty() || bits3(n[a]) == bits3(n[b]))
                && (uv.is_empty() || place(a) == place(b))
                && (c.is_empty() || colour(a) == colour(b))
        };
        let mut out = first_of_each(count, hash, same);
        for k in &mut out {
            *k += at;
        }
        PackedInt32Array::from(out)
    }

    /// `index` with each corner swapped for the one `shared` (weld's list)
    /// gives it: a lighter version's triangles, sharing the same corners.
    #[func]
    fn through(index: PackedInt32Array, shared: PackedInt32Array) -> PackedInt32Array {
        let shared = shared.as_slice();
        let mut out = index;
        for k in out.as_mut_slice() {
            if let Some(&first) = shared.get(*k as usize) {
                *k = first;
            }
        }
        out
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn a_corner_is_the_first_like_it() {
        let at = [1, 2, 3, 3, 2, 4, 1, 2, 2];
        let map = first_of_each(at.len(), |k| mix(0, at[k]), |a, b| at[a] == at[b]);
        assert_eq!(map, vec![0, 1, 2, 2, 1, 5, 0, 1, 1]);
        assert!(first_of_each(0, |_| 0, |_, _| true).is_empty());
    }

    #[test]
    fn corners_that_hash_alike_stay_apart() {
        let map = first_of_each(4, |_| 0, |a, b| a % 3 == b % 3);
        assert_eq!(map, vec![0, 1, 2, 0]);
    }
}
