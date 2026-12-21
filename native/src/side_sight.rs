use godot::prelude::*;

use crate::ground_view::{whole, Heights, HighGround, Lie, Line};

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
    /// how far it sees in the dark, squared
    dark2: f64,
    /// the squares of the map its reach touches, from and to
    x: (i64, i64),
    z: (i64, i64),
}

/// How many eyes are measured from a unit at once.
const ABREAST: usize = 8;

/// Where a few eyes are on the map and how far each sees by day, squared,
/// side by side: nearly every eye is too far off to see a given unit, and
/// this is all it takes to say so.
struct Abreast {
    x: [f32; ABREAST],
    z: [f32; ABREAST],
    day2: [f64; ABREAST],
}

impl Abreast {
    /// How far each eye is from `p` on the map, squared, and whether that's
    /// too far for it to see something so hidden.
    #[inline(always)]
    fn measure(&self, p: Vector3, hide: f64) -> ([f32; ABREAST], [bool; ABREAST]) {
        let mut d2 = [0.0; ABREAST];
        let mut beyond = [true; ABREAST];
        for i in 0..ABREAST {
            let (dx, dz) = (self.x[i] - p.x, self.z[i] - p.z);
            d2[i] = dx * dx + dz * dz;
            beyond[i] = f64::from(d2[i]) > self.day2[i] * hide * hide;
        }
        (d2, beyond)
    }
}

/// The ground a look has to pass over (TerrainMap's arrays).
struct Ground<'a> {
    lie: Lie<'a>,
    high: Gd<HighGround>,
    /// a line wholly above this meets no ground
    top: f64,
    world: Option<Gd<Object>>,
}

impl Ground<'_> {
    /// Whether TerrainMap.ray_ground(a, b) finds nothing: the same points, a
    /// metre apart. Only whether any is under the ground counts, not which is
    /// first, so those over a trench, whose floor is the world's to say
    /// (World.ground_y), are asked only if the rest of the line is clear.
    fn clear(&mut self, a: Vector3, b: Vector3) -> bool {
        if f64::from(a.y.min(b.y)) > self.top {
            return true;
        }
        let lie = &self.lie;
        let line = Line::new(a, b);
        let mut high = self.high.bind_mut();
        let mut dug = false;
        for i in 1..=line.steps {
            let p = line.at(i);
            if !lie.on_map(p) || high.clears(p, lie) {
                continue;
            }
            if lie.dug(p) {
                dug = true;
            } else if f64::from(p.y) < lie.heights.at(p) {
                return false;
            }
        }
        if !dug {
            return true;
        }
        for i in 1..=line.steps {
            let p = line.at(i);
            if !lie.on_map(p) || !lie.dug(p) {
                continue;
            }
            let floor = (self.world.as_mut())
                .and_then(|w| w.call("ground_y", &[p.to_variant()]).try_to::<f64>().ok())
                .unwrap_or_else(|| lie.heights.at(p));
            if f64::from(p.y) < floor {
                return false;
            }
        }
        true
    }
}

/// TerrainMap.high_ground of the world's own ground, or one to work out for
/// this look alone where there is no such world (the tests').
fn high_ground(world: Option<&Gd<Object>>) -> Gd<HighGround> {
    let terrain = world.and_then(|w| w.get("terrain").try_to::<Gd<Object>>().ok());
    (terrain.filter(|t| t.has_method("high_ground")))
        .and_then(|mut t| t.call("high_ground", &[]).try_to().ok())
        .unwrap_or_else(HighGround::new_gd)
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
        out.fill(UNSEEN);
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
                    dark2: r * r * night * night,
                    x: (in_square(x - r), in_square(x + r)),
                    z: (in_square(z - r), in_square(z + r)),
                }
            })
            .collect();
        // (a place left over at the end sees nothing: its reach squared is
        // less than nothing)
        let abreast: Vec<Abreast> = (eyes.as_slice().chunks(ABREAST))
            .map(|some| {
                let mut a = Abreast {
                    x: [0.0; ABREAST],
                    z: [0.0; ABREAST],
                    day2: [-1.0; ABREAST],
                };
                for (i, e) in some.iter().enumerate() {
                    let r = f64::from(e.w);
                    (a.x[i], a.z[i], a.day2[i]) = (e.x, e.z, r * r);
                }
                a
            })
            .collect();
        let mut ground = Ground {
            lie: Lie {
                heights: Heights {
                    dh: dh.as_slice(),
                    dn,
                    h,
                    dres: dn as f64 / n as f64,
                },
                trench: trench.as_slice(),
                n,
            },
            high: high_ground(world.as_ref()),
            top,
            world,
        };
        let cell = |v: f32| whole(f64::from(v) + h).clamp(0, n - 1);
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
            'looks: for (some, near) in looking.chunks(ABREAST).zip(&abreast) {
                let (d2, beyond) = near.measure(*p, hide);
                if beyond == [true; ABREAST] {
                    continue;
                }
                for (i, eye) in some.iter().enumerate() {
                    if beyond[i] || x < eye.x.0 || x > eye.x.1 || z < eye.z.0 || z > eye.z.1 {
                        continue;
                    }
                    let far = f64::from(d2[i]) > eye.dark2 * hide * hide;
                    if far && mark & LIT == 0 {
                        continue;
                    }
                    if !hilly || ground.clear(eye.at, mid[k]) {
                        *seen = if far { PICKED_OUT } else { SEEN };
                        break 'looks;
                    }
                }
            }
        }
        out
    }
}
