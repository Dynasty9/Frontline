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

/// The most cells `nearest` steps to (NavRaster.NEAREST_STEPS). Each step
/// goes one cell on at most, so none is further off than this from the start.
const STEPS: usize = 64;
const SPAN: usize = 2 * STEPS + 1;
/// The most cells found but not yet stepped to: up to eight more a step.
const OPEN: usize = 8 * STEPS + 1;

/// The cell nearest `aim` of those a search from `from` steps to, always on
/// from the open cell nearest `aim`, the first found of those as near. The
/// cells, their order and the ties are NavRaster._nearest_reached's.
fn nearest(solid: &[u8], side: i64, from: (i64, i64), aim: (i64, i64)) -> (i64, i64) {
    // (whole cells, squared: the figures Vector2.length_squared gives)
    let off = |c: (i64, i64)| (c.0 - aim.0).pow(2) + (c.1 - aim.1).pow(2);
    let shut = |x: i64, y: i64| solid[(y * side + x) as usize] != 0;
    let mut seen = [[0u64; SPAN / 64 + 1]; SPAN];
    let mut open = [(0i64, 0i64); OPEN];
    let mut near = [0i64; OPEN];
    let mut n = 1;
    let (mut best, mut best_off) = (from, off(from));
    open[0] = from;
    near[0] = best_off;
    seen[STEPS][STEPS / 64] |= 1 << (STEPS % 64);
    for _ in 0..STEPS {
        // (min_by_key gives the first of equals)
        let Some((i, &d)) = near[..n].iter().enumerate().min_by_key(|e| *e.1) else {
            break;
        };
        let c = open[i];
        open.copy_within(i + 1..n, i);
        near.copy_within(i + 1..n, i);
        n -= 1;
        if d < best_off {
            (best, best_off) = (c, d);
            if c == aim {
                break;
            }
        }
        for dy in -1..=1 {
            for dx in -1..=1 {
                let (x, y) = (c.0 + dx, c.1 + dy);
                // (off the map counts as solid)
                if (dx == 0 && dy == 0) || x < 0 || y < 0 || x >= side || y >= side {
                    continue;
                }
                let row = (y - from.1 + STEPS as i64) as usize;
                let col = (x - from.0 + STEPS as i64) as usize;
                let bit = 1u64 << (col % 64);
                if seen[row][col / 64] & bit != 0 || shut(x, y) {
                    continue;
                }
                // (no cutting a corner beside a solid cell)
                if dx != 0 && dy != 0 && (shut(x, c.1) || shut(c.0, y)) {
                    continue;
                }
                seen[row][col / 64] |= bit;
                open[n] = (x, y);
                near[n] = off((x, y));
                n += 1;
            }
        }
    }
    best
}

#[godot_api]
impl CellPockets {
    /// The cell nearest `aim` that a short search from the open cell `from`
    /// reaches, on a grid `side` cells across (NavRaster.nearest_reached).
    #[func]
    fn nearest(
        &self,
        solid: PackedByteArray,
        side: i64,
        from: Vector2i,
        aim: Vector2i,
    ) -> Vector2i {
        let (x, y) = (i64::from(from.x), i64::from(from.y));
        if x < 0 || y < 0 || x >= side || y >= side || solid.len() as i64 != side * side {
            return from;
        }
        let aim = (i64::from(aim.x), i64::from(aim.y));
        let (x, y) = nearest(solid.as_slice(), side, (x, y), aim);
        Vector2i::new(x as i32, y as i32)
    }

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
