use godot::prelude::*;

/// Which units a side's eyes see (Rules._visibility), worked out in one go:
/// every unit against every eye of the other side, and the ground between
/// them. The same sums, in the same widths, as the script did a pair at a
/// time (a Vector3's in floats, the rest in doubles).
#[derive(GodotClass)]
#[class(base=RefCounted, init)]
pub struct SideSight {
    base: Base<RefCounted>,
}

/// A unit's marks, as Rules.VIS_LIT and the rest there.
const LIT: u8 = 1;
const FLIES: u8 = 2;
/// Side 0's own (side 1's: the next bit), so none of its eyes look for it.
const OWN: u8 = 4;

/// Not seen, seen, or seen only for being lit (or having fired) in the dark.
const UNSEEN: u8 = 0;
const SEEN: u8 = 1;
const PICKED_OUT: u8 = 2;

struct Eye {
    at: Vector3,
    /// how far it sees by day, and in the dark, squared
    day2: f64,
    dark2: f64,
    /// the squares of the map its reach touches, from and to
    x: (i64, i64),
    z: (i64, i64),
}

/// The ground a look has to pass over (TerrainMap's arrays).
struct Ground<'a> {
    dh: &'a [f32],
    dn: i64,
    dres: f64,
    trench: &'a [u8],
    n: i64,
    h: f64,
    /// a line wholly above this meets no ground
    top: f64,
    world: Option<Gd<Object>>,
}

impl Ground<'_> {
    /// TerrainMap.deform_at
    #[inline(always)]
    fn height(&self, p: Vector3) -> f64 {
        let fx = (f64::from(p.x) + self.h) * self.dres - 0.5;
        let fz = (f64::from(p.z) + self.h) * self.dres - 0.5;
        let x0 = (fx.floor() as i64).clamp(0, self.dn - 2);
        let z0 = (fz.floor() as i64).clamp(0, self.dn - 2);
        let tx = (fx - x0 as f64).clamp(0.0, 1.0);
        let tz = (fz - z0 as f64).clamp(0.0, 1.0);
        let i = (z0 * self.dn + x0) as usize;
        let below = i + self.dn as usize;
        let g = |k: usize| f64::from(self.dh[k]);
        let a = g(i) + (g(i + 1) - g(i)) * tx;
        let b = g(below) + (g(below + 1) - g(below)) * tx;
        a + (b - a) * tz
    }

    /// Whether TerrainMap.ray_ground(a, b) finds nothing: the same points, a
    /// metre apart. Only whether any is under the ground counts, not which is
    /// first, so those over a trench, whose floor is the world's to say
    /// (World.ground_y), are asked only if the rest of the line is clear.
    fn clear(&mut self, a: Vector3, b: Vector3) -> bool {
        if f64::from(a.y.min(b.y)) > self.top {
            return true;
        }
        let to = b - a;
        let count = (f64::from((to.x * to.x + to.z * to.z).sqrt()).ceil() as i64).max(1);
        let point = |i: i64| {
            let t = (i as f64 / count as f64) as f32;
            Vector3::new(a.x + to.x * t, a.y + to.y * t, a.z + to.z * t)
        };
        let cell = |v: f32| ((f64::from(v) + self.h).floor() as i64).clamp(0, self.n - 1);
        let mut dug = false;
        for i in 1..=count {
            let p = point(i);
            if f64::from(p.x.abs()) > self.h || f64::from(p.z.abs()) > self.h {
                continue;
            }
            if self.trench[(cell(p.z) * self.n + cell(p.x)) as usize] > 0 {
                dug = true;
            } else if f64::from(p.y) < self.height(p) {
                return false;
            }
        }
        if !dug {
            return true;
        }
        for i in 1..=count {
            let p = point(i);
            if f64::from(p.x.abs()) > self.h
                || f64::from(p.z.abs()) > self.h
                || self.trench[(cell(p.z) * self.n + cell(p.x)) as usize] == 0
            {
                continue;
            }
            let floor = (self.world.as_mut())
                .and_then(|w| w.call("ground_y", &[p.to_variant()]).try_to::<f64>().ok())
                .unwrap_or_else(|| self.height(p));
            if f64::from(p.y) < floor {
                return false;
            }
        }
        true
    }
}

#[godot_api]
impl SideSight {
    /// For each unit, what `side`'s eyes make of it: 0 not seen, 1 seen, 2
    /// seen out of the dark's reach, for being lit.
    ///
    /// `eyes` are Vision.observers' (x, y, z, reach), `nights` each one's
    /// share of its reach left in the dark (empty by day). A unit is at `at`
    /// and looked for at `mid`; `hides` is how much of an eye's reach still
    /// finds it, halved under a net (`netted`) unless it flies; `marks` its
    /// marks. `square`: the side of the squares the map's units are sorted by
    /// (Rules.VC). `dh` is empty on a flat map, where no ground is in the way.
    /// Arrays that don't agree: nobody is seen.
    #[func]
    #[allow(clippy::too_many_arguments)]
    fn seen(
        side: i64,
        eyes: PackedVector4Array,
        nights: PackedFloat64Array,
        at: PackedVector3Array,
        mid: PackedVector3Array,
        hides: PackedFloat64Array,
        marks: PackedByteArray,
        square: f64,
        netted: PackedByteArray,
        dh: PackedFloat32Array,
        trench: PackedByteArray,
        h: f64,
        top: f64,
        world: Option<Gd<Object>>,
    ) -> PackedByteArray {
        let mut out = PackedByteArray::new();
        out.resize(at.len());
        // (cells across the map, and heights)
        let n = trench.len().isqrt() as i64;
        let hilly = !dh.is_empty();
        let dn = dh.len().isqrt() as i64;
        if !(0..2).contains(&side)
            || n == 0
            || square <= 0.0
            || trench.len() as i64 != n * n
            || netted.len() != trench.len()
            || (hilly && (dn < 2 || dh.len() as i64 != dn * dn))
            || [mid.len(), hides.len(), marks.len()] != [at.len(); 3]
            || !(nights.is_empty() || nights.len() == eyes.len())
        {
            return out;
        }
        let in_square = |v: f64| (v / square).floor() as i64;
        let looking: Vec<Eye> = (eyes.as_slice().iter().enumerate())
            .map(|(i, e)| {
                let (x, z, r) = (f64::from(e.x), f64::from(e.z), f64::from(e.w));
                let night = nights.as_slice().get(i).copied().unwrap_or(1.0);
                Eye {
                    at: Vector3::new(e.x, e.y, e.z),
                    day2: r * r,
                    dark2: r * r * night * night,
                    x: (in_square(x - r), in_square(x + r)),
                    z: (in_square(z - r), in_square(z + r)),
                }
            })
            .collect();
        let mut ground = Ground {
            dh: dh.as_slice(),
            dn,
            dres: dn as f64 / n as f64,
            trench: trench.as_slice(),
            n,
            h,
            top,
            world,
        };
        let cell = |v: f32| ((f64::from(v) + h).floor() as i64).clamp(0, n - 1);
        let (netted, mid) = (netted.as_slice(), mid.as_slice());
        let (hides, marks) = (hides.as_slice(), marks.as_slice());
        for (k, (p, seen)) in (at.as_slice().iter().zip(out.as_mut_slice())).enumerate() {
            let mark = marks[k];
            if mark & (OWN << side) != 0 {
                continue;
            }
            let under_net = mark & FLIES == 0 && netted[(cell(p.z) * n + cell(p.x)) as usize] > 0;
            let hide = if under_net { 0.5 * hides[k] } else { hides[k] };
            let (x, z) = (in_square(f64::from(p.x)), in_square(f64::from(p.z)));
            *seen = UNSEEN;
            for eye in &looking {
                let (dx, dz) = (eye.at.x - p.x, eye.at.z - p.z);
                let d2 = f64::from(dx * dx + dz * dz);
                if d2 > eye.day2 * hide * hide
                    || x < eye.x.0
                    || x > eye.x.1
                    || z < eye.z.0
                    || z > eye.z.1
                {
                    continue;
                }
                let far = d2 > eye.dark2 * hide * hide;
                if far && mark & LIT == 0 {
                    continue;
                }
                if !hilly || ground.clear(eye.at, mid[k]) {
                    *seen = if far { PICKED_OUT } else { SEEN };
                    break;
                }
            }
        }
        out
    }
}
