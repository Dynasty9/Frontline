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

/// A structure as it was filed: where it stands, how far it reaches, and the
/// first of the cells it's listed in.
struct Filed {
    x: f64,
    z: f64,
    radius: f64,
    first: (i32, i32),
}

/// What a cell lists, in the order it came: the figures side by side, as a
/// search reads all of them, and the structures themselves, few of which it
/// wants.
#[derive(Default)]
struct Listed {
    things: Vec<Filed>,
    nodes: Vec<Gd<Node3D>>,
}

/// The world's structures in the same square cells, and in the same order in
/// each, as its own index (World._shash): what StructureSearch asks for what
/// stands near a spot. In a town the few cells round a lorry list dozens of
/// things, of which it wants two or three.
#[derive(GodotClass)]
#[class(base=RefCounted, init)]
struct StructureGrid {
    base: Base<RefCounted>,
    cells: HashMap<u64, Listed, BuildHasherDefault<CellHasher>>,
}

fn key(x: i32, z: i32) -> u64 {
    (u64::from(x as u32) << 32) | u64::from(z as u32)
}

#[godot_api]
impl StructureGrid {
    /// Lists a structure, standing at `at` and reaching `radius` round it, in
    /// every cell from `first` to `last`, after what's there already.
    #[func]
    fn file(
        &mut self,
        thing: Gd<Node3D>,
        at: Vector3,
        radius: f64,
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
                });
                cell.nodes.push(thing.clone());
            }
        }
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
            }
        }
    }

    /// Every structure whose reach comes within r of (x, z), and perhaps one a
    /// hair further off (the world keeps fewer figures than the sums here),
    /// each once: the cells by x then z, and a structure in the first of them
    /// that lists it. `side` is how far across a cell is.
    #[func]
    fn near(&self, x: f64, z: f64, r: f64, side: f64) -> VarArray {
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
                    {
                        out.push(&cell.nodes[i].to_variant());
                    }
                }
            }
        }
        out
    }
}
