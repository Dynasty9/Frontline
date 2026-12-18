use godot::prelude::*;

/// The smoke clouds a sight line or a round's flight can be closed by, copied
/// out of the smoke rounds and the fires (Combat._smoke_lists), and the test
/// Combat.smoke_blocks puts a line to: the same sums, in the same widths, as
/// the script's own (a Vector3's sums in floats, the rest in doubles), so it
/// gives the same answer for every line.
#[derive(GodotClass)]
#[class(base=RefCounted, init)]
pub struct SmokeSet {
    base: Base<RefCounted>,
    c: Vec<[f32; 3]>,
    r: Vec<f32>,
    // the cloud that closed the last closed line: tried first
    hit: usize,
}

fn sub(a: [f32; 3], b: [f32; 3]) -> [f32; 3] {
    [a[0] - b[0], a[1] - b[1], a[2] - b[2]]
}

fn dot(a: [f32; 3], b: [f32; 3]) -> f32 {
    a[0] * b[0] + a[1] * b[1] + a[2] * b[2]
}

/// Vector3.distance_to: the length of the difference, in floats.
fn dist(a: [f32; 3], b: [f32; 3]) -> f32 {
    let d = sub(b, a);
    (d[0] * d[0] + d[1] * d[1] + d[2] * d[2]).sqrt()
}

/// Combat._seg_dist: how far c is from the segment a-(a + ab).
fn seg_dist(c: [f32; 3], a: [f32; 3], ab: [f32; 3], l2: f64) -> f64 {
    if l2 < 0.0001 {
        return dist(c, a) as f64;
    }
    let t = (dot(sub(c, a), ab) as f64 / l2).clamp(0.0, 1.0) as f32;
    let q = [a[0] + ab[0] * t, a[1] + ab[1] * t, a[2] + ab[2] * t];
    dist(c, q) as f64
}

impl SmokeSet {
    fn closes(
        &self,
        i: usize,
        a: [f32; 3],
        ab: [f32; 3],
        l2: f64,
        lo: [f64; 3],
        hi: [f64; 3],
    ) -> bool {
        let c = self.c[i];
        let r = self.r[i] as f64;
        let (cx, cy, cz) = (c[0] as f64, c[1] as f64, c[2] as f64);
        !(cx + r < lo[0]
            || cx - r > hi[0]
            || cz + r < lo[2]
            || cz - r > hi[2]
            || cy + r < lo[1]
            || cy - r > hi[1])
            && seg_dist(c, a, ab, l2) < r
    }
}

#[godot_api]
impl SmokeSet {
    /// The clouds now: their middles and radii, in pairs.
    #[func]
    fn set_clouds(&mut self, middles: PackedVector3Array, radii: PackedFloat32Array) {
        self.c.clear();
        self.r.clear();
        let n = middles.len().min(radii.len());
        for (m, &r) in middles.as_slice()[..n].iter().zip(&radii.as_slice()[..n]) {
            self.c.push([m.x, m.y, m.z]);
            self.r.push(r);
        }
        if self.hit >= n {
            self.hit = 0;
        }
    }

    /// Whether a cloud closes the line a-b (Combat.smoke_blocks).
    #[func]
    fn blocks(&mut self, a: Vector3, b: Vector3) -> bool {
        self.closes_line(a, b)
    }
}

impl SmokeSet {
    /// SmokeSet.blocks, for the sight lines asked here.
    pub(crate) fn closes_line(&mut self, a: Vector3, b: Vector3) -> bool {
        let n = self.r.len();
        if n == 0 {
            return false;
        }
        let av = [a.x, a.y, a.z];
        let ab = sub([b.x, b.y, b.z], av);
        let l2 = dot(ab, ab) as f64;
        let lo = [
            a.x.min(b.x) as f64,
            a.y.min(b.y) as f64,
            a.z.min(b.z) as f64,
        ];
        let hi = [
            a.x.max(b.x) as f64,
            a.y.max(b.y) as f64,
            a.z.max(b.z) as f64,
        ];
        let first = self.hit;
        if first < n && self.closes(first, av, ab, l2, lo, hi) {
            return true;
        }
        for i in 0..n {
            if i != first && self.closes(i, av, ab, l2, lo, hi) {
                self.hit = i;
                return true;
            }
        }
        false
    }
}
