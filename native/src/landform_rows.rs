use godot::prelude::*;
use std::thread;

/// TerrainMap.install_landform's per-cell passes (TerrainMap.LandformRows):
/// every cell's slope, the vehicles' eight-metre envelope of it, and the
/// ground's height at every half metre. The same sums in the same precision as
/// the GDScript: its locals are doubles, the arrays hold f32, and Vector2
/// holds f32 and takes its length in f32. Godot's clamp, min, max and lerp are
/// written out to match it, so a seed lays out the same ground to the bit with
/// or without this extension. Rows are shared out over threads; every cell is
/// worked out on its own, so the order they're done in changes nothing.
#[derive(GodotClass)]
#[class(base=RefCounted, init)]
struct LandformRowsNative {
    base: Base<RefCounted>,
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

#[inline(always)]
fn lerpf(a: f64, b: f64, t: f64) -> f64 {
    a + (b - a) * t
}

#[inline(always)]
fn maxf(a: f64, b: f64) -> f64 {
    if a < b {
        b
    } else {
        a
    }
}

/// Rows `0..rows` of `out` (each `width` wide), split into one run of rows per
/// thread, each filled by `fill(first_row, rows_slice)`.
fn by_rows<T: Send, F: Fn(usize, &mut [T]) + Sync>(out: &mut [T], width: usize, fill: F) {
    if width == 0 || out.is_empty() {
        return;
    }
    let rows = out.len() / width;
    let threads = thread::available_parallelism()
        .map(|n| n.get())
        .unwrap_or(1)
        .clamp(1, 32);
    let per = rows.div_ceil(threads).max(1);
    thread::scope(|s| {
        for (k, chunk) in out.chunks_mut(per * width).enumerate() {
            let fill = &fill;
            s.spawn(move || fill(k * per, chunk));
        }
    });
}

/// The bilinear sample of a landform grid at (fx, fz), the cell given.
#[inline(always)]
fn sample(g: &[f32], n: usize, cx: usize, cz: usize, tx: f64, tz: f64) -> f64 {
    let i = cz * n + cx;
    lerpf(
        lerpf(g[i] as f64, g[i + 1] as f64, tx),
        lerpf(g[i + n] as f64, g[i + n + 1] as f64, tx),
        tz,
    )
}

#[godot_api]
impl LandformRowsNative {
    /// LandformRows.slope_band over every row: `side` cells a row, the grid
    /// `heights` (`n` a side, `step` metres apart, `half` its half-width),
    /// cell centres offset by `off`.
    #[func]
    fn slopes(
        &self,
        heights: PackedFloat32Array,
        n: i64,
        half: f64,
        step: f64,
        side: i64,
        off: f64,
    ) -> PackedFloat32Array {
        let n = n as usize;
        let side = side as usize;
        let h = heights.as_slice();
        if n < 2 || h.len() != n * n || side == 0 {
            return PackedFloat32Array::new();
        }
        let mut out = vec![0f32; side * side];
        let top = n as f64 - 1.0;
        let last = n as i64 - 2;
        // (GDScript: mini(int(f), last), f never negative after the clamp)
        let cell = |f: f64| -> usize { std::cmp::min(f as i64, last) as usize };
        by_rows(&mut out, side, |first, rows| {
            for (r, row) in rows.chunks_mut(side).enumerate() {
                let z = first + r;
                let pz = z as f64 + 0.5 - off;
                for (x, slot) in row.iter_mut().enumerate() {
                    let px = x as f64 + 0.5 - off;
                    let mut fx = clampf((px + 2.0 + half) / step, 0.0, top);
                    let mut fz = clampf((pz + half) / step, 0.0, top);
                    let mut cx = cell(fx);
                    let mut cz = cell(fz);
                    let east = sample(h, n, cx, cz, fx - cx as f64, fz - cz as f64);
                    fx = clampf((px - 2.0 + half) / step, 0.0, top);
                    cx = cell(fx);
                    let west = sample(h, n, cx, cz, fx - cx as f64, fz - cz as f64);
                    fx = clampf((px + half) / step, 0.0, top);
                    fz = clampf((pz + 2.0 + half) / step, 0.0, top);
                    cx = cell(fx);
                    cz = cell(fz);
                    let south = sample(h, n, cx, cz, fx - cx as f64, fz - cz as f64);
                    fz = clampf((pz - 2.0 + half) / step, 0.0, top);
                    cz = cell(fz);
                    let north = sample(h, n, cx, cz, fx - cx as f64, fz - cz as f64);
                    // Vector2(east - west, south - north).length(): f32 throughout
                    let vx = (east - west) as f32;
                    let vz = (south - north) as f32;
                    let length = (vx * vx + vz * vz).sqrt();
                    *slot = (length as f64 * 0.25) as f32;
                }
            }
        });
        PackedFloat32Array::from(out.as_slice())
    }

    /// LandformRows.across_band then down_band: the steepest slope within four
    /// cells across, then within four cells down of that.
    #[func]
    fn envelope(&self, slopes: PackedFloat32Array, side: i64) -> PackedFloat32Array {
        let side = side as usize;
        let s = slopes.as_slice();
        if side == 0 || s.len() != side * side {
            return PackedFloat32Array::new();
        }
        let mut across = vec![0f32; side * side];
        by_rows(&mut across, side, |first, rows| {
            for (r, row) in rows.chunks_mut(side).enumerate() {
                let base = (first + r) * side;
                for (x, slot) in row.iter_mut().enumerate() {
                    let mut steep = 0.0f64;
                    for xx in x.saturating_sub(4)..std::cmp::min(side, x + 5) {
                        steep = maxf(steep, s[base + xx] as f64);
                    }
                    *slot = steep as f32;
                }
            }
        });
        let mut down = vec![0f32; side * side];
        let a = &across;
        by_rows(&mut down, side, |first, rows| {
            for (r, row) in rows.chunks_mut(side).enumerate() {
                let z = first + r;
                for (x, slot) in row.iter_mut().enumerate() {
                    let mut steep = 0.0f64;
                    for zz in z.saturating_sub(4)..std::cmp::min(side, z + 5) {
                        steep = maxf(steep, a[zz * side + x] as f64);
                    }
                    *slot = steep as f32;
                }
            }
        });
        PackedFloat32Array::from(down.as_slice())
    }

    /// LandformRows.deform_band over every row: the ground's height at every
    /// one of `dside` x `dside` points (`dres` a metre), with the crags' relief
    /// on bare rock, added to `dh_in`. Returns [heights, pixels]: pixels (the
    /// deform image's height and geology by turns) only when `image`.
    #[func]
    #[allow(clippy::too_many_arguments)]
    fn deform(
        &self,
        heights: PackedFloat32Array,
        rocky: PackedFloat32Array,
        crags: PackedFloat32Array,
        n: i64,
        half: f64,
        step: f64,
        crag_cells: i64,
        crag_metres: f64,
        dside: i64,
        dres: f64,
        off: f64,
        dh_in: PackedFloat32Array,
        image: bool,
    ) -> VarArray {
        let mut result = VarArray::new();
        let n = n as usize;
        let dside = dside as usize;
        let h = heights.as_slice();
        let rk = rocky.as_slice();
        let cr = crags.as_slice();
        let dh = dh_in.as_slice();
        let empty = h.is_empty();
        let rocks = !rk.is_empty();
        let cells = crag_cells;
        if dh.len() != dside * dside
            || (!empty && (n < 2 || h.len() != n * n))
            || (rocks && rk.len() != n * n)
            || (rocks && cr.len() != (cells * cells) as usize)
        {
            return result;
        }
        let mask = cells - 1;
        let top = n as f64 - 1.0;
        let last = n as i64 - 2;
        // each point: its height (written to dh_out) and the ground's own (for the image)
        let mut both = vec![[0f32; 2]; dside * dside];
        by_rows(&mut both, dside, |first, rows| {
            for (r, row) in rows.chunks_mut(dside).enumerate() {
                let z = first + r;
                let pz = (z as f64 + 0.5) / dres - off;
                for (x, slot) in row.iter_mut().enumerate() {
                    let px = (x as f64 + 0.5) / dres - off;
                    let mut g = 0.0f64;
                    if !empty {
                        let fx = clampf((px + half) / step, 0.0, top);
                        let fz = clampf((pz + half) / step, 0.0, top);
                        let cx = std::cmp::min(fx as i64, last) as usize;
                        let cz = std::cmp::min(fz as i64, last) as usize;
                        let tx = fx - cx as f64;
                        let tz = fz - cz as f64;
                        g = sample(h, n, cx, cz, tx, tz);
                        if rocks {
                            let rock = sample(rk, n, cx, cz, tx, tz);
                            if rock > 0.0 {
                                // (Landform._crag_at)
                                let u = px * 2.0;
                                let v = pz * 2.0;
                                let x0 = u.floor() as i64;
                                let z0 = v.floor() as i64;
                                let ux = u - x0 as f64;
                                let vz = v - z0 as f64;
                                let xa = (x0 & mask) as usize;
                                let xb = ((x0 + 1) & mask) as usize;
                                let za = ((z0 & mask) * cells) as usize;
                                let zb = (((z0 + 1) & mask) * cells) as usize;
                                g += rock
                                    * crag_metres
                                    * lerpf(
                                        lerpf(cr[za + xa] as f64, cr[za + xb] as f64, ux),
                                        lerpf(cr[zb + xa] as f64, cr[zb + xb] as f64, ux),
                                        vz,
                                    );
                            }
                        }
                    }
                    let d = z * dside + x;
                    *slot = [(dh[d] as f64 + g) as f32, g as f32];
                }
            }
        });
        let out: Vec<f32> = both.iter().map(|p| p[0]).collect();
        result.push(&PackedFloat32Array::from(out.as_slice()).to_variant());
        if image {
            let pixels: Vec<f32> = both.iter().flat_map(|p| [p[0], p[1]]).collect();
            result.push(&PackedFloat32Array::from(pixels.as_slice()).to_variant());
        } else {
            result.push(&PackedFloat32Array::new().to_variant());
        }
        result
    }

    /// PhysicsFx._tile_heights for the samples no trench cuts: the deformed
    /// ground (`dh`, `dn` a side, `dres` samples a metre) every whole metre of
    /// a `side` by `side` tile whose first sample is at whole metres
    /// (`x0`, `z0`) from the map's corner, `half` the map's half-width and
    /// `h` the height grid's. The same sums in the same order and precision as
    /// the script: doubles, stored as f32. Returns nothing if `dh` is too small.
    #[func]
    #[allow(clippy::too_many_arguments)]
    fn tile_heights(
        &self,
        dh: PackedFloat32Array,
        dn: i64,
        dres: f64,
        half: f64,
        h: f64,
        x0: i64,
        z0: i64,
        side: i64,
    ) -> PackedFloat32Array {
        let g = dh.as_slice();
        if dn < 2 || side <= 0 || g.len() < (dn * dn) as usize {
            return PackedFloat32Array::new();
        }
        let n = dn as usize;
        let side = side as usize;
        let last = dn - 2;
        // (GDScript: clampi(floori(f), 0, dn - 2), then clampf(f - c, 0, 1))
        let cell = |f: f64| -> (usize, f64) {
            let c = (f.floor() as i64).clamp(0, last);
            (c as usize, clampf(f - c as f64, 0.0, 1.0))
        };
        let cols: Vec<(usize, f64)> = (0..side)
            .map(|x| cell(((x0 + x as i64) as f64 - half + h) * dres - 0.5))
            .collect();
        let mut out = PackedFloat32Array::new();
        out.resize(side * side);
        let o = out.as_mut_slice();
        for z in 0..side {
            let (cz, tz) = cell(((z0 + z as i64) as f64 - half + h) * dres - 0.5);
            let row = cz * n;
            for (x, &(cx, tx)) in cols.iter().enumerate() {
                let i = row + cx;
                o[z * side + x] = lerpf(
                    lerpf(g[i] as f64, g[i + 1] as f64, tx),
                    lerpf(g[i + n] as f64, g[i + n + 1] as f64, tx),
                    tz,
                ) as f32;
            }
        }
        out
    }

    /// The samples of that tile a trench cuts: those whose texel of the
    /// trench `mask` (`mn` a side, `res` texels a metre) is over 150, as
    /// indices into the tile's heights (PhysicsFx._tile_heights).
    #[func]
    fn tile_cuts(
        &self,
        mask: PackedByteArray,
        mn: i64,
        res: i64,
        x0: i64,
        z0: i64,
        side: i64,
    ) -> PackedInt32Array {
        let m = mask.as_slice();
        let mut out = PackedInt32Array::new();
        if mn <= 0 || side <= 0 || m.len() < (mn * mn) as usize {
            return out;
        }
        let side_u = side as usize;
        let cols: Vec<usize> = (0..side)
            .map(|x| ((x0 + x) * res).clamp(0, mn - 1) as usize)
            .collect();
        for z in 0..side_u {
            let pz = ((z0 + z as i64) * res).clamp(0, mn - 1) as usize * mn as usize;
            for (x, &c) in cols.iter().enumerate() {
                if m[pz + c] > 150 {
                    out.push((z * side_u + x) as i32);
                }
            }
        }
        out
    }
}
