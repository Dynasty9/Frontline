use godot::prelude::*;

/// Floats a box takes in the list LightProbes hands over (LightProbes._packed_boxes):
/// its centre, its basis' three columns (orthonormal), its half extents (a
/// thin side already fattened to half a cube), how much light it stops (1..15)
/// and the byte a cube it fills takes.
pub const BOX_FLOATS: usize = 17;

/// LightProbes' cubes laid from boxes: the same sums as its script
/// (LightProbes._rasterize: Vector3 sums in floats, the rest in doubles), so a
/// tile laid here holds byte for byte what the script would have laid.
#[derive(GodotClass)]
#[class(base=RefCounted, init)]
pub struct ProbeVoxels {
    base: Base<RefCounted>,
    // whether the last lay filled any cube
    hit: bool,
}

fn dot(a: [f32; 3], b: [f32; 3]) -> f32 {
    a[0] * b[0] + a[1] * b[1] + a[2] * b[2]
}

#[allow(clippy::too_many_arguments)]
fn lay_box(
    bx: &[f32],
    ox: f64,
    oz: f64,
    vsz: f64,
    tile: usize,
    vh: usize,
    geo: &[f32],
    bytes: &mut [u8],
) -> bool {
    let c = [bx[0], bx[1], bx[2]];
    let b0 = [bx[3], bx[4], bx[5]];
    let b1 = [bx[6], bx[7], bx[8]];
    let b2 = [bx[9], bx[10], bx[11]];
    let e = [bx[12], bx[13], bx[14]];
    let dens = bx[15] as u8;
    let code = bx[16] as u8;
    let reach = (b0[0].abs() as f64) * e[0] as f64
        + (b1[0].abs() as f64) * e[1] as f64
        + (b2[0].abs() as f64) * e[2] as f64;
    let reach_z = (b0[2].abs() as f64) * e[0] as f64
        + (b1[2].abs() as f64) * e[1] as f64
        + (b2[2].abs() as f64) * e[2] as f64;
    let reach_y = (b0[1].abs() as f64) * e[0] as f64
        + (b1[1].abs() as f64) * e[1] as f64
        + (b2[1].abs() as f64) * e[2] as f64;
    let last = tile as i64 - 1;
    let x0 = (((c[0] as f64 - reach - ox) / vsz).floor() as i64).max(0);
    let x1 = (((c[0] as f64 + reach - ox) / vsz).floor() as i64).min(last);
    let z0 = (((c[2] as f64 - reach_z - oz) / vsz).floor() as i64).max(0);
    let z1 = (((c[2] as f64 + reach_z - oz) / vsz).floor() as i64).min(last);
    if x0 > x1 || z0 > z1 {
        return false;
    }
    let mut hit = false;
    for z in z0..=z1 {
        for x in x0..=x1 {
            let g = geo[z as usize * tile + x as usize] as f64;
            let y0 = (((c[1] as f64 - reach_y - g) / vsz).floor() as i64).max(0);
            let y1 = (((c[1] as f64 + reach_y - g) / vsz).floor() as i64).min(vh as i64 - 1);
            if y0 > y1 {
                continue;
            }
            let px = (ox + (x as f64 + 0.5) * vsz) as f32;
            let pz = (oz + (z as f64 + 0.5) * vsz) as f32;
            for y in y0..=y1 {
                let py = (g + (y as f64 + 0.5) * vsz) as f32;
                let d = [px - c[0], py - c[1], pz - c[2]];
                let l = [dot(b0, d), dot(b1, d), dot(b2, d)];
                if l[0].abs() > e[0] || l[1].abs() > e[1] || l[2].abs() > e[2] {
                    continue;
                }
                let i = (y as usize * tile + z as usize) * tile + x as usize;
                if (bytes[i] >> 4) < dens {
                    bytes[i] = code;
                }
                hit = true;
            }
        }
    }
    hit
}

#[godot_api]
impl ProbeVoxels {
    /// `into` with every box of `boxes` (BOX_FLOATS each) laid into it: a tile
    /// of `tile` x `tile` columns of `vh` cubes, `vsz` metres each, its corner
    /// at (ox, oz), standing on `geo` (the ground's height at each column).
    #[func]
    #[allow(clippy::too_many_arguments)]
    fn lay(
        &mut self,
        into: PackedByteArray,
        boxes: PackedFloat32Array,
        geo: PackedFloat32Array,
        ox: f64,
        oz: f64,
        vsz: f64,
        tile: i64,
        vh: i64,
    ) -> PackedByteArray {
        let tile = tile.max(0) as usize;
        let vh = vh.max(0) as usize;
        let mut bytes = into.to_vec();
        self.hit = false;
        let geo = geo.as_slice();
        if bytes.len() != tile * tile * vh || geo.len() != tile * tile || vsz <= 0.0 {
            godot_error!("ProbeVoxels.lay: sizes don't fit the tile");
            return PackedByteArray::from(bytes);
        }
        for bx in boxes.as_slice().chunks_exact(BOX_FLOATS) {
            if lay_box(bx, ox, oz, vsz, tile, vh, geo, &mut bytes) {
                self.hit = true;
            }
        }
        PackedByteArray::from(bytes)
    }

    /// Whether the last lay filled any cube.
    #[func]
    fn hit(&self) -> bool {
        self.hit
    }
}
