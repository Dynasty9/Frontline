use godot::prelude::*;

/// The shade under men and vehicles (UnitShade): every frame someone near the
/// camera moves, the capsules found are filed by the grid's cells, each cell's
/// run of them laid out in the shaders' arrays. In script that was two walks
/// over every cell of every capsule's box, a few hundred trips round the loop
/// a frame in a fight; here it is the same walks, in the same order, giving
/// the same arrays to the bit.
#[derive(GodotClass)]
#[class(base=RefCounted, init)]
pub struct ShadeCells {
    base: Base<RefCounted>,
}

#[godot_api]
impl ShadeCells {
    /// UnitShade._lay_out_cells and _fill_cells for the `n` capsules in
    /// u_at, u_size and u_box (x0, x1, z0, z1 a capsule); shape is the grid's
    /// side in cells, the most capsules a cell holds and the most in all. count, fill
    /// and vals are per cell (count nought for every cell between frames, and
    /// left so); touched and was the cells reached this frame and last
    /// (n_was of them); cells, at and size the shaders' arrays. Answers
    /// [count, fill, vals, touched, was, cells, at, size, n_was, total], with
    /// touched and was already swapped for the next frame, as the script did.
    #[func]
    #[allow(clippy::too_many_arguments)]
    fn lay_out(
        u_at: PackedVector4Array,
        u_size: PackedVector4Array,
        u_box: PackedInt32Array,
        n: i32,
        shape: Vector3i,
        mut count: PackedInt32Array,
        mut fill: PackedInt32Array,
        mut vals: PackedInt32Array,
        mut touched: PackedInt32Array,
        was: PackedInt32Array,
        n_was: i32,
        mut cells: PackedVector4Array,
        mut at: PackedVector4Array,
        mut size: PackedVector4Array,
    ) -> VarArray {
        let (grid, per_cell, most) = (shape.x, shape.y, shape.z);
        let mut total = 0i32;
        let mut reached = 0usize;
        {
            let u_at = u_at.as_slice();
            let u_size = u_size.as_slice();
            let bx = u_box.as_slice();
            let was_s = was.as_slice();
            let count = count.as_mut_slice();
            let fill = fill.as_mut_slice();
            let vals = vals.as_mut_slice();
            let touched = touched.as_mut_slice();
            let cells = cells.as_mut_slice();
            let at = at.as_mut_slice();
            let size = size.as_mut_slice();
            let n = (n.max(0) as usize)
                .min(bx.len() / 4)
                .min(u_at.len())
                .min(u_size.len());
            let n_was = (n_was.max(0) as usize).min(was_s.len());
            let g = grid as usize;
            let cells_of = |i: usize| {
                let (x0, x1, z0, z1) = (bx[i * 4], bx[i * 4 + 1], bx[i * 4 + 2], bx[i * 4 + 3]);
                (z0..=z1).flat_map(move |z| (x0..=x1).map(move |x| (z as usize) * g + x as usize))
            };
            // count each cell's capsules, noting each cell the first time one reaches it
            let mut entries = 0i64;
            for i in 0..n {
                for c in cells_of(i) {
                    if count[c] == 0 {
                        touched[reached] = c as i32;
                        reached += 1;
                    }
                    count[c] += 1;
                    entries += 1;
                }
            }
            // (only when there are more than the arrays hold does the order
            // say which go without: then the cells' own order, as the script's)
            let mut sorted: Vec<i32> = Vec::new();
            if entries > most as i64 {
                sorted.extend_from_slice(&touched[..reached]);
                sorted.sort_unstable();
            }
            for &c in &was_s[..n_was] {
                vals[c as usize] = 0;
            }
            for j in 0..reached {
                let c = if sorted.is_empty() {
                    touched[j]
                } else {
                    sorted[j]
                } as usize;
                let k = count[c].min(per_cell).min(most - total);
                count[c] = k;
                fill[c] = total;
                vals[c] = total * 256 + k;
                total += k;
            }
            // the cells' entries that changed: last frame's (now nought) and this frame's
            let mut put = |q: usize| {
                let c = q * 4;
                cells[q] = Vector4::new(
                    vals[c] as f32,
                    vals[c + 1] as f32,
                    vals[c + 2] as f32,
                    vals[c + 3] as f32,
                );
            };
            for &c in &was_s[..n_was] {
                put((c >> 2) as usize);
            }
            for &c in &touched[..reached] {
                put((c >> 2) as usize);
            }
            // each capsule into its cells' room; fill walks forward as each is
            // filled, count is what's left of it (nought again at the end)
            for i in 0..n {
                for c in cells_of(i) {
                    if count[c] <= 0 {
                        continue;
                    }
                    let f = fill[c] as usize;
                    at[f] = u_at[i];
                    size[f] = u_size[i];
                    fill[c] += 1;
                    count[c] -= 1;
                }
            }
        }
        let mut out = VarArray::new();
        out.push(&count.to_variant());
        out.push(&fill.to_variant());
        out.push(&vals.to_variant());
        // (swapped: this frame's cells are next frame's last)
        out.push(&was.to_variant());
        out.push(&touched.to_variant());
        out.push(&cells.to_variant());
        out.push(&at.to_variant());
        out.push(&size.to_variant());
        out.push(&(reached as i32).to_variant());
        out.push(&total.to_variant());
        out
    }
}
