use super::Grid;
use godot::prelude::*;

// Eye indices in original order: the first clear sight line determines
// whether a new contact is credited to a flare or a muzzle flash.
#[derive(GodotClass)]
#[class(base=RefCounted, init)]
struct VisibilityGrid {
    base: Base<RefCounted>,
    eyes: PackedVector4Array,
    cells: Grid<i32>,
}

#[godot_api]
impl VisibilityGrid {
    #[func]
    fn rebuild(&mut self, eyes: PackedVector4Array, size: f64) {
        self.cells.clear();
        self.eyes = eyes;
        if !size.is_finite() || size < 1.0 {
            return;
        }
        let cell = |v: f64| (v / size).floor() as i32;
        for (i, eye) in self.eyes.as_slice().iter().enumerate() {
            let (x, z, r) = (eye.x as f64, eye.z as f64, eye.w as f64);
            for cx in cell(x - r)..=cell(x + r) {
                for cz in cell(z - r)..=cell(z + r) {
                    self.cells.push((cx, cz), i as i32);
                }
            }
        }
    }

    #[func]
    fn candidates(&self, cell: Vector2i, p: Vector3, hide: f64) -> PackedInt32Array {
        let Some(ids) = self.cells.get(&(cell.x, cell.y)) else {
            return PackedInt32Array::new();
        };
        let eyes = self.eyes.as_slice();
        ids.iter()
            .copied()
            .filter(|&i| {
                let eye = eyes[i as usize];
                let dx = eye.x - p.x;
                let dz = eye.z - p.z;
                let r = eye.w as f64;
                (dx * dx + dz * dz) as f64 <= r * r * hide * hide
            })
            .collect()
    }
}
