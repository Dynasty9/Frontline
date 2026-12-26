use std::collections::HashMap;
use std::hash::{BuildHasherDefault, Hasher};

use godot::classes::Node3D;
use godot::prelude::*;

/// Hashes a cell's place, which is all this ever files by: no guard against
/// chosen keys is called for.
#[derive(Default)]
struct CellHasher(u64);

impl Hasher for CellHasher {
    fn finish(&self) -> u64 {
        self.0
    }
    fn write(&mut self, bytes: &[u8]) {
        for &b in bytes {
            self.write_u64(u64::from(b));
        }
    }
    fn write_u64(&mut self, v: u64) {
        // (the table picks its slot by the low bits: the mixed ones come down)
        self.0 = (self.0 ^ v)
            .wrapping_mul(0x9E37_79B9_7F4A_7C15)
            .rotate_left(26);
    }
}

/// A structure as it was filed: where it stands, how far it reaches, the first
/// of the cells it's listed in, and its footprint (half its size, and the way
/// it's turned).
struct Filed {
    x: f64,
    z: f64,
    radius: f64,
    first: (i32, i32),
    foot: (f64, f64),
    turned: Turned,
}

/// A heading's sine and cosine.
#[derive(Clone, Copy)]
struct Turned {
    sin: f64,
    cos: f64,
}

impl Turned {
    fn by(yaw: f64) -> Self {
        let (sin, cos) = yaw.sin_cos();
        Self { sin, cos }
    }
}

/// How much nearer two footprints may be than they are and still be called
/// apart by `apart`, and how near the edge of a floor a spot must be for
/// `floor_at` to leave it to the scripts (m): far more than the few figures
/// the scripts' own sums drop.
const HAIR: f64 = 0.01;

/// Are two oblong footprints surely clear of each other, `dx`, `dz` between
/// their middles? (Defs.obb_overlap's test on each one's axes, erring towards
/// "they may touch".)
fn apart(dx: f64, dz: f64, a: (f64, f64), ta: Turned, b: (f64, f64), tb: Turned) -> bool {
    // how the one is turned from the other
    let cos = (ta.cos * tb.cos + ta.sin * tb.sin).abs();
    let sin = (ta.sin * tb.cos - ta.cos * tb.sin).abs();
    let along = |t: Turned| {
        (
            (dx * t.cos - dz * t.sin).abs(),
            (dx * t.sin + dz * t.cos).abs(),
        )
    };
    let (ax, az) = along(ta);
    let (bx, bz) = along(tb);
    ax > a.0 + b.0 * cos + b.1 * sin + HAIR
        || az > a.1 + b.0 * sin + b.1 * cos + HAIR
        || bx > b.0 + a.0 * cos + a.1 * sin + HAIR
        || bz > b.1 + a.0 * sin + a.1 * cos + HAIR
}

/// What a cell lists, in the order it came: the figures side by side, as a
/// search reads all of them, and the structures themselves, few of which it
/// wants.
#[derive(Default)]
struct Listed {
    things: Vec<Filed>,
    nodes: Vec<Gd<Node3D>>,
}

/// A house's floor as it was filed.
struct Floor {
    x: f64,
    z: f64,
    half: (f64, f64),
    turned: Turned,
    node: Gd<Node3D>,
}

impl Floor {
    /// How far inside its nearest edge (x, z) is (m): less than nothing for a
    /// spot beside it.
    fn depth(&self, x: f64, z: f64) -> f64 {
        let (dx, dz) = (x - self.x, z - self.z);
        let across = (dx * self.turned.cos - dz * self.turned.sin).abs();
        let along = (dx * self.turned.sin + dz * self.turned.cos).abs();
        (self.half.0 - across).min(self.half.1 - along)
    }
}

/// The world's structures in the same square cells, and in the same order in
/// each, as its own index (World._shash): what StructureSearch asks for what
/// stands near a spot. In a town the few cells round a lorry list dozens of
/// things, of which it wants two or three.
#[derive(GodotClass)]
#[class(base=RefCounted, init)]
pub(crate) struct StructureGrid {
    base: Base<RefCounted>,
    cells: HashMap<u64, Listed, BuildHasherDefault<CellHasher>>,
    /// The houses' floors among them, on their own.
    floors: HashMap<u64, Vec<Floor>, BuildHasherDefault<CellHasher>>,
}

fn key(x: i32, z: i32) -> u64 {
    (u64::from(x as u32) << 32) | u64::from(z as u32)
}

#[godot_api]
impl StructureGrid {
    /// Lists a structure, standing at `at` and reaching `radius` round it, in
    /// every cell from `first` to `last`, after what's there already. `foot`
    /// is half its footprint, turned by `yaw`.
    #[func]
    #[allow(clippy::too_many_arguments)] // (the scripts' call)
    fn file(
        &mut self,
        thing: Gd<Node3D>,
        at: Vector3,
        radius: f64,
        foot: Vector2,
        yaw: f64,
        first: Vector2i,
        last: Vector2i,
    ) {
        for x in first.x..=last.x {
            for z in first.y..=last.y {
                let cell = self.cells.entry(key(x, z)).or_default();
                cell.things.push(Filed {
                    x: f64::from(at.x),
                    z: f64::from(at.z),
                    radius,
                    first: (first.x, first.y),
                    foot: (f64::from(foot.x), f64::from(foot.y)),
                    turned: Turned::by(yaw),
                });
                cell.nodes.push(thing.clone());
            }
        }
    }

    /// Lists a house's floor, `size` across and turned by `yaw`, among the
    /// floors of every cell from `first` to `last`, for `floor_at`.
    #[func]
    fn file_floor(
        &mut self,
        floor: Gd<Node3D>,
        at: Vector3,
        size: Vector3,
        yaw: f64,
        first: Vector2i,
        last: Vector2i,
    ) {
        for x in first.x..=last.x {
            for z in first.y..=last.y {
                self.floors.entry(key(x, z)).or_default().push(Floor {
                    x: f64::from(at.x),
                    z: f64::from(at.z),
                    half: (f64::from(size.x) * 0.5, f64::from(size.z) * 0.5),
                    turned: Turned::by(yaw),
                    node: floor.clone(),
                });
            }
        }
    }

    /// The floor `at` is on: the floor itself where it's surely on that one
    /// and no other, null where it's surely on none, and true where only the
    /// scripts' own sums can say (a hair from an edge, or where two floors
    /// overlap). `side` is how far across a cell is.
    #[func]
    fn floor_at(&self, at: Vector3, side: f64) -> Variant {
        self.on_floor(at, side)
    }

    /// Takes a structure off the lists of the cells from `first` to `last`.
    #[func]
    fn strike(&mut self, thing: Gd<Node3D>, first: Vector2i, last: Vector2i) {
        let id = thing.instance_id_unchecked();
        for x in first.x..=last.x {
            for z in first.y..=last.y {
                let Some(cell) = self.cells.get_mut(&key(x, z)) else {
                    continue;
                };
                let at = cell
                    .nodes
                    .iter()
                    .position(|n| n.instance_id_unchecked() == id);
                if let Some(i) = at {
                    cell.things.remove(i);
                    cell.nodes.remove(i);
                }
                // (a cell with no floor left keeps no list: most asked about have none)
                if let Some(floors) = self.floors.get_mut(&key(x, z)) {
                    floors.retain(|f| f.node.instance_id_unchecked() != id);
                    if floors.is_empty() {
                        self.floors.remove(&key(x, z));
                    }
                }
            }
        }
    }

    /// Every structure whose reach comes within r of (x, z), and perhaps one a
    /// hair further off (the world keeps fewer figures than the sums here),
    /// each once: the cells by x then z, and a structure in the first of them
    /// that lists it. `side` is how far across a cell is.
    #[func]
    fn near(&self, x: f64, z: f64, r: f64, side: f64) -> VarArray {
        self.pick(x, z, r, side, |_| true)
    }

    /// Those of `near` (within r of `mid`) whose footprint a hull may touch on
    /// its way from `from` to `to`, turning from the heading `yaw` by `turn` as
    /// it goes, looked at in `steps` steps. `half` is half the hull's width and
    /// length. One that only just misses may be among them.
    #[func]
    #[allow(clippy::too_many_arguments)] // (the scripts' call)
    fn touching(
        &self,
        mid: Vector3,
        from: Vector3,
        to: Vector3,
        yaw: f64,
        turn: f64,
        steps: i64,
        half: Vector2,
        r: f64,
        side: f64,
    ) -> VarArray {
        let (x0, z0) = (f64::from(from.x), f64::from(from.z));
        let (dx, dz) = (f64::from(to.x) - x0, f64::from(to.z) - z0);
        let hull = (f64::from(half.x), f64::from(half.y));
        let steps = steps.max(1);
        self.pick(f64::from(mid.x), f64::from(mid.z), r, side, |thing| {
            (1..=steps).any(|i| {
                let t = i as f64 / steps as f64;
                !apart(
                    thing.x - (x0 + dx * t),
                    thing.z - (z0 + dz * t),
                    hull,
                    Turned::by(yaw + turn * t),
                    thing.foot,
                    thing.turned,
                )
            })
        })
    }
}

impl StructureGrid {
    /// What `floor_at` says.
    pub(crate) fn on_floor(&self, at: Vector3, side: f64) -> Variant {
        let (x, z) = (f64::from(at.x), f64::from(at.z));
        let cell = key((x / side).floor() as i32, (z / side).floor() as i32);
        let Some(floors) = self.floors.get(&cell) else {
            return Variant::nil();
        };
        let mut on: Option<&Floor> = None;
        for floor in floors {
            let depth = floor.depth(x, z);
            if depth < -HAIR {
                continue;
            }
            if depth < HAIR || on.is_some() {
                return true.to_variant();
            }
            on = Some(floor);
        }
        on.map_or_else(Variant::nil, |floor| floor.node.to_variant())
    }

    /// Whether a hull at `at`, heading `yaw`, surely touches no footprint
    /// while no part of it goes further than `swept` from where it is. (`half`
    /// is half its width and length; `side` is how far across a cell is.)
    pub(crate) fn clear_of(
        &self,
        at: Vector3,
        yaw: f64,
        half: Vector2,
        swept: f64,
        side: f64,
    ) -> bool {
        let (x, z) = (f64::from(at.x), f64::from(at.z));
        let hull = (f64::from(half.x) + swept, f64::from(half.y) + swept);
        let turned = Turned::by(yaw);
        let r = hull.0.hypot(hull.1) + HAIR;
        let cell_of = |v: f64| (v / side).floor() as i32;
        (cell_of(x - r)..=cell_of(x + r)).all(|cx| {
            (cell_of(z - r)..=cell_of(z + r)).all(|cz| {
                self.cells.get(&key(cx, cz)).is_none_or(|cell| {
                    cell.things.iter().all(|thing| {
                        let (dx, dz) = (thing.x - x, thing.z - z);
                        let reach = r + thing.radius;
                        dx * dx + dz * dz > reach * reach
                            || apart(dx, dz, hull, turned, thing.foot, thing.turned)
                    })
                })
            })
        })
    }

    /// What `near` finds, of which `wanted` is true.
    fn pick(&self, x: f64, z: f64, r: f64, side: f64, wanted: impl Fn(&Filed) -> bool) -> VarArray {
        let mut out = VarArray::new();
        let cell_of = |v: f64| (v / side).floor() as i32;
        let (x0, z0) = (cell_of(x - r), cell_of(z - r));
        let (x1, z1) = (cell_of(x + r), cell_of(z + r));
        let pad = r + 0.01;
        for cx in x0..=x1 {
            for cz in z0..=z1 {
                let Some(cell) = self.cells.get(&key(cx, cz)) else {
                    continue;
                };
                for (i, thing) in cell.things.iter().enumerate() {
                    let (dx, dz) = (thing.x - x, thing.z - z);
                    let reach = pad + thing.radius;
                    if dx * dx + dz * dz <= reach * reach
                        && cx == thing.first.0.max(x0)
                        && cz == thing.first.1.max(z0)
                        && wanted(thing)
                    {
                        out.push(&cell.nodes[i].to_variant());
                    }
                }
            }
        }
        out
    }
}
