use godot::prelude::*;

/// Whether a wall has closed one end of a route in: a few open cells with no
/// way out of them. NavRaster's regions only ever join up (a passage closed in
/// battle doesn't part them again), so they go on saying there may be a way,
/// and the route search looked over the whole map before it knew there wasn't.
/// Looking round the two ends first costs about 10 us.
///
/// NavRaster._closed_in is the same rule in script, for where there is no
/// extension: the two must give the same answers.
#[derive(GodotClass)]
#[class(base=RefCounted, init)]
pub struct CellPockets {
    base: Base<RefCounted>,
}

/// A pocket has at most this many cells (NavRaster.POCKET_CELLS).
const MOST: usize = 256;
/// ...none further than this from where it's looked at from, along a row or
/// a column (NavRaster.POCKET_REACH).
const REACH: i64 = 31;
const WINDOW: usize = 64;

/// True if every cell that can be reached from `from` is a pocket's, and `to`
/// isn't one of them. The same steps as NavRaster.build_regions: along rows
/// and columns, as a route takes a diagonal only where both cells beside it
/// are open.
fn closed_in(solid: &[u8], side: i64, from: (i64, i64), to: (i64, i64)) -> bool {
    let mut seen = [0u64; WINDOW];
    let mut found = [(0i64, 0i64); MOST];
    let mut n = 1;
    found[0] = from;
    seen[REACH as usize] |= 1 << REACH;
    let mut k = 0;
    while k < n {
        let (x, y) = found[k];
        k += 1;
        for (qx, qy) in [(x - 1, y), (x + 1, y), (x, y - 1), (x, y + 1)] {
            if qx < 0 || qy < 0 || qx >= side || qy >= side {
                continue;
            }
            if solid[(qy * side + qx) as usize] != 0 {
                continue;
            }
            let (dx, dy) = (qx - from.0, qy - from.1);
            if (qx, qy) == to || dx.abs() > REACH || dy.abs() > REACH {
                return false;
            }
            let (row, bit) = ((dy + REACH) as usize, 1u64 << (dx + REACH));
            if seen[row] & bit != 0 {
                continue;
            }
            if n == MOST {
                return false;
            }
            seen[row] |= bit;
            found[n] = (qx, qy);
            n += 1;
        }
    }
    true
}

#[godot_api]
impl CellPockets {
    /// Whether `a` or `b`, two open cells of a grid `side` cells across, is
    /// closed in without the other.
    #[func]
    fn apart(&self, solid: PackedByteArray, side: i64, a: Vector2i, b: Vector2i) -> bool {
        let inside =
            |c: Vector2i| c.x >= 0 && c.y >= 0 && i64::from(c.x) < side && i64::from(c.y) < side;
        if a == b || !inside(a) || !inside(b) || solid.len() as i64 != side * side {
            return false;
        }
        let (a, b) = (
            (i64::from(a.x), i64::from(a.y)),
            (i64::from(b.x), i64::from(b.y)),
        );
        let solid = solid.as_slice();
        closed_in(solid, side, a, b) || closed_in(solid, side, b, a)
    }
}
