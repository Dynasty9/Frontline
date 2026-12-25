use godot::prelude::*;
use std::cell::RefCell;
use std::panic::{catch_unwind, AssertUnwindSafe};
use std::sync::atomic::{AtomicUsize, Ordering};
use std::sync::{mpsc, Arc, Condvar, Mutex};
use std::thread::JoinHandle;

use crate::cluster_costs::Grid;
use crate::nav_cells::{cell_flags, is_hot, line_on, ASK_SCRIPTS, CLEAR};
use crate::route_graph::{End, Graph, RouteGraph, Scratch};

/// Routes searched for between ticks, on threads of the planner's own.
///
/// Nav hands over the routes a tick asked for at its end (`add`, `start`) and
/// takes them back at the start of the next (`finish`), done or not: whatever
/// isn't done by then is done there and then. So a route always comes back on
/// the same tick, however fast the machine is and however many threads it has.
/// Each is searched for by itself, on the ground and the graphs as they stood
/// at the start, so which thread takes which changes nothing.
///
/// Nothing of Godot's is touched off the main thread. The ground is a copy
/// kept here (`tell` brings it up to date, while nothing runs); the graphs are
/// the RouteGraphs' own, which wait for the searches before they change.
#[derive(GodotClass)]
#[class(base=RefCounted, init)]
struct RoutePlanner {
    base: Base<RefCounted>,
    ground: Arc<Ground>,
    jobs: Vec<Job>,
    graphs: Vec<Gd<RouteGraph>>,
    running: Option<Arc<Batch>>,
    found: Vec<Found>,
    crew: Option<Crew>,
}

/// The most threads the searches are shared over, the main one apart: a
/// battle's sounds, physics and drawing want the others.
const MOST_THREADS: usize = 3;

/// The kinds of ground there are routes over (Nav.inf, veh and tracked).
const FEET: usize = 0;
const TRACKS: usize = 2;

/// The map's cells as Nav has them.
#[derive(Clone, Default)]
struct Ground {
    n: usize,
    h: f64,
    cluster: usize,
    solid: [Vec<u8>; 3],
    weight: [Vec<f32>; 3],
    flags: Vec<u8>, // (as NavCells')
    trench: Vec<u8>,
}

struct Job {
    kind: usize,
    graph: usize, // (in the batch's list)
    from: Vector3,
    to: Vector3,
    start: Vector2i,
    goal: Vector2i,
    from_exact: bool,
    ending: i32,
    near_start: Vec<i64>,
    near_goal: Vec<i64>,
    by_start: f64,
    by_goal: f64,
}

/// How a route ends: at the place asked for, in the middle of the goal's
/// cell, or there and then a last step to the place asked for.
const END_EXACT: i32 = 0;
const END_STEP: i32 = 2;

/// What came of a search.
const NO_WAY: u8 = 0;
const DONE: u8 = 1;
/// (found, but not smoothed: it crosses water, whose depth only the scripts know)
const ROUGH: u8 = 2;
/// (the graph and the ground disagree on the way: the scripts look for it)
const ASK: u8 = 3;

#[derive(Default)]
struct Found {
    what: u8,
    points: Vec<Vector3>,
}

/// What the searches read.
#[derive(Clone)]
struct Frozen {
    ground: Arc<Ground>,
    graphs: Vec<Arc<Graph>>,
}

/// One tick's searches.
pub(crate) struct Batch {
    jobs: Vec<Job>,
    next: AtomicUsize,
    state: Mutex<State>,
    ended: Condvar,
}

struct State {
    frozen: Option<Frozen>, // (until all are done)
    at_work: usize,         // threads holding what's frozen
    found: Vec<Option<Found>>,
    left: usize,
}

struct Tools {
    grid: Grid,
    cluster: usize,
    search: Scratch,
}

thread_local! {
    static TOOLS: RefCell<Option<Tools>> = const { RefCell::new(None) };
}

impl Batch {
    /// Takes searches one after another until none is left to take.
    fn work(&self) {
        let frozen = {
            let mut state = self.state.lock().unwrap();
            let Some(frozen) = state.frozen.clone() else {
                return;
            };
            state.at_work += 1;
            frozen
        };
        let mut done = Vec::new();
        loop {
            let i = self.next.fetch_add(1, Ordering::Relaxed);
            let Some(job) = self.jobs.get(i) else {
                break;
            };
            // (one that falls over is the scripts' to look for, not the end of the battle)
            let found = catch_unwind(AssertUnwindSafe(|| search(&frozen, job)));
            done.push((
                i,
                found.unwrap_or(Found {
                    what: ASK,
                    points: Vec::new(),
                }),
            ));
        }
        drop(frozen);
        let mut state = self.state.lock().unwrap();
        state.at_work -= 1;
        state.left -= done.len();
        for (i, found) in done {
            state.found[i] = Some(found);
        }
        if state.left == 0 {
            state.frozen = None;
            if state.at_work == 0 {
                self.ended.notify_all();
            }
        }
    }

    /// Returns once every search is done and nothing is held any more,
    /// having helped with what was left.
    pub(crate) fn finish(&self) {
        self.work();
        let mut state = self.state.lock().unwrap();
        while state.left > 0 || state.at_work > 0 {
            state = self.ended.wait(state).unwrap();
        }
    }
}

/// The threads, for as long as the planner is there.
struct Crew {
    calls: Vec<mpsc::Sender<Arc<Batch>>>,
    hands: Vec<JoinHandle<()>>,
}

impl Crew {
    fn new() -> Self {
        let mut crew = Crew {
            calls: Vec::new(),
            hands: Vec::new(),
        };
        for _ in 0..(crate::threads() - 1).min(MOST_THREADS) {
            let (call, calls) = mpsc::channel::<Arc<Batch>>();
            let hand = std::thread::Builder::new()
                .name("routes".into())
                .spawn(move || calls.iter().for_each(|batch| batch.work()));
            // (none to be had: finish does the searches itself)
            if let Ok(hand) = hand {
                crew.calls.push(call);
                crew.hands.push(hand);
            }
        }
        crew
    }
}

impl Drop for Crew {
    fn drop(&mut self) {
        self.calls.clear();
        for hand in self.hands.drain(..) {
            let _ = hand.join();
        }
    }
}

impl Ground {
    fn index(&self, c: Vector2i) -> usize {
        c.y as usize * self.n + c.x as usize
    }

    fn cell_of(&self, p: Vector3) -> Vector2i {
        let cell = |v: f32| ((v as f64 + self.h).floor() as i64).clamp(0, self.n as i64 - 1) as i32;
        Vector2i::new(cell(p.x), cell(p.z))
    }

    fn middle(&self, c: Vector2i) -> Vector3 {
        let at = |v: i32| (v as f64 - self.h + 0.5) as f32;
        Vector3::new(at(c.x), 0.0, at(c.y))
    }

    fn square(&self, c: Vector2i) -> Vector2i {
        c / self.cluster as i32
    }

    /// Nav._line_free; None where only the scripts can tell (water).
    fn line_free(&self, a: Vector3, b: Vector3, kind: usize) -> Option<bool> {
        let (ca, cb) = (self.index(self.cell_of(a)), self.index(self.cell_of(b)));
        let feet = kind == FEET;
        let mind_fire = feet && !is_hot(self.flags[ca]);
        let (n, h) = (self.n, self.h);
        match line_on(&self.flags, n, h, a, b, !feet, kind == TRACKS, mind_fire) {
            ASK_SCRIPTS => None,
            CLEAR if feet && self.trench[ca] > 0 && self.trench[cb] > 0 => {
                // (from one spot of a trench to another: along it, not over the top)
                let d = b - a;
                let steps = (d.length() as f64 / 0.5) as i64 + 1;
                Some((1..steps).all(|s| {
                    let p = a + d * (s as f64 / steps as f64) as f32;
                    self.trench[self.index(self.cell_of(p))] > 0
                }))
            }
            line => Some(line == CLEAR),
        }
    }
}

impl Tools {
    fn load(&mut self, ground: &Ground, kind: usize, square: Vector2i) {
        let c = ground.cluster;
        let (x0, z0) = (square.x as usize * c, square.y as usize * c);
        self.grid
            .load(&ground.solid[kind], &ground.weight[kind], ground.n, x0, z0);
    }

    fn at(&self, c: Vector2i) -> usize {
        let across = self.cluster as i32;
        self.grid
            .at((c.x % across) as usize, (c.y % across) as usize)
    }

    /// Adds the cells from p (left out) to q, two cells of one cluster, to
    /// `out`. False if there's no way inside it.
    fn leg(
        &mut self,
        g: &Ground,
        kind: usize,
        p: Vector2i,
        q: Vector2i,
        out: &mut Vec<Vector2i>,
    ) -> bool {
        let solid = &g.solid[kind];
        if solid[g.index(p)] != 0 || solid[g.index(q)] != 0 {
            return false;
        }
        let square = g.square(p);
        self.load(g, kind, square);
        let corner = square * self.cluster as i32;
        let (a, b) = (self.at(p), self.at(q));
        let before = out.len();
        out.extend(
            self.grid
                .way(a, b)
                .skip(1)
                .map(|(x, z)| corner + Vector2i::new(x, z)),
        );
        out.len() > before
    }

    /// What walking from `at` to each of these entrances of its cluster costs.
    fn costs(&mut self, frozen: &Frozen, job: &Job, at: Vector2i, near: &[i64]) -> Vec<f64> {
        let (ground, graph) = (&*frozen.ground, &*frozen.graphs[job.graph]);
        self.load(ground, job.kind, ground.square(at));
        let from = self.at(at);
        let each = near.iter().map(|&id| {
            let Some(p) = graph.position(id) else {
                return -1.0; // (gone from the graph)
            };
            // (the graph's places are counted from the map's corner)
            let to = self.at(Vector2i::new(p.x as i32, p.z as i32));
            self.grid.cost(from, to)
        });
        each.collect()
    }
}

/// The way for one job: Nav._route from its first cell to its last.
fn search(frozen: &Frozen, job: &Job) -> Found {
    TOOLS.with_borrow_mut(|tools| {
        let cluster = frozen.ground.cluster;
        if tools.as_ref().is_none_or(|t| t.cluster != cluster) {
            *tools = Some(Tools {
                grid: Grid::new(cluster),
                cluster,
                search: Scratch::default(),
            });
        }
        let mut cells = vec![job.start];
        let what = cells_between(frozen, job, tools.as_mut().unwrap(), &mut cells);
        if what != DONE {
            return Found {
                what,
                points: Vec::new(),
            };
        }
        walk(&frozen.ground, job, &cells)
    })
}

/// Nav._hier_path: every cell from the start (in `cells` already) to the goal.
fn cells_between(frozen: &Frozen, job: &Job, tools: &mut Tools, cells: &mut Vec<Vector2i>) -> u8 {
    let ground = &*frozen.ground;
    let same = ground.square(job.start) == ground.square(job.goal);
    if same && tools.leg(ground, job.kind, job.start, job.goal, cells) {
        return DONE;
    }
    let from_costs = tools.costs(frozen, job, job.start, &job.near_start);
    let to_costs = tools.costs(frozen, job, job.goal, &job.near_goal);
    let end = |c: Vector2i, by, near, costs| End {
        at: Vector3::new(c.x as f32 + 0.5, 0.0, c.y as f32 + 0.5),
        by,
        near,
        costs,
    };
    let entrances = frozen.graphs[job.graph].between(
        &mut tools.search,
        &end(job.start, job.by_start, &job.near_start, &from_costs),
        &end(job.goal, job.by_goal, &job.near_goal, &to_costs),
        ground.cluster as f32,
    );
    let Some(entrances) = entrances else {
        return NO_WAY;
    };
    let solid = &ground.solid[job.kind];
    let open = |c: Vector2i| solid[ground.index(c)] == 0;
    let stops = entrances
        .iter()
        .map(|p| Vector2i::new(p.x as i32, p.z as i32));
    for q in stops.chain([job.goal]) {
        let p = cells[cells.len() - 1];
        if p == q {
            continue;
        }
        let d = q - p;
        if d.x.abs() <= 1 && d.y.abs() <= 1 {
            if !open(p) || !open(q) {
                return ASK;
            }
            if d.x != 0 && d.y != 0 {
                // (a diagonal step wants both cells beside it clear)
                let (sx, sz) = (Vector2i::new(q.x, p.y), Vector2i::new(p.x, q.y));
                match (open(sx), open(sz)) {
                    (true, true) => {}
                    (true, false) => cells.push(sx),
                    (false, true) => cells.push(sz),
                    (false, false) => return ASK,
                }
            }
            cells.push(q);
        } else if ground.square(p) != ground.square(q) || !tools.leg(ground, job.kind, p, q, cells)
        {
            return ASK;
        }
    }
    DONE
}

/// The cells as the points to walk by: Nav._route's ends and smoothing.
fn walk(ground: &Ground, job: &Job, cells: &[Vector2i]) -> Found {
    let mut points: Vec<Vector3> = cells.iter().map(|&c| ground.middle(c)).collect();
    if job.from_exact && points.len() > 1 {
        points[0] = Vector3::new(job.from.x, 0.0, job.from.z);
    }
    let last = Vector3::new(job.to.x, 0.0, job.to.z);
    if job.ending == END_EXACT {
        *points.last_mut().unwrap() = last;
    } else if job.ending == END_STEP {
        points.push(last);
    }
    let mut out = Vec::new();
    let end = points.len() - 1;
    let mut i = 0;
    while i < end {
        let mut j = (i + 14).min(end);
        while j > i + 1 {
            match ground.line_free(points[i], points[j], job.kind) {
                Some(true) => break,
                Some(false) => j -= 1,
                None => {
                    return Found {
                        what: ROUGH,
                        points,
                    }
                }
            }
        }
        out.push(points[j]);
        i = j;
    }
    Found {
        what: DONE,
        points: out,
    }
}

#[godot_api]
impl RoutePlanner {
    /// The whole map's cells, `n` across and `h` metres from its middle to its
    /// edge, cut into clusters `cluster` cells across: Nav's three grids' solid
    /// cells and weights in turn, and its other arrays (see `tell`). False if
    /// they don't fit together.
    #[func]
    fn reset(&mut self, n: i64, h: f64, cluster: i64, cells: VarArray) -> bool {
        self.settle();
        self.ground = Arc::default();
        if n < 1 || !(1..=255).contains(&cluster) || n % cluster != 0 {
            return false;
        }
        let ground = Arc::make_mut(&mut self.ground);
        let size = (n * n) as usize;
        for k in 0..3 {
            ground.solid[k] = vec![0; size];
            ground.weight[k] = vec![1.0; size];
        }
        ground.flags = vec![0; size];
        ground.trench = vec![0; size];
        (ground.n, ground.h, ground.cluster) = (n as usize, h, cluster as usize);
        self.copy(0..size, &cells)
    }

    /// These cells changed: `cells` as reset is given it, the arrays whole.
    #[func]
    fn tell(&mut self, changed: PackedInt32Array, cells: VarArray) -> bool {
        self.settle();
        let size = self.ground.flags.len();
        let changed = changed.as_slice().iter().map(|&i| i as usize);
        self.copy(changed.filter(|&i| i < size), &cells)
    }

    /// A route to search for once `start` is called: from the free cell
    /// `start` (`from_exact`: `from` is in it) to the free cell `goal`, over
    /// the ground `kind` by `graph`. `near_start` and `near_goal` are the
    /// entrances of the clusters they're in, `by_start` and `by_goal` how dear
    /// the ground there is on that graph; `ending` is as END_EXACT and
    /// END_STEP say.
    #[func]
    #[allow(clippy::too_many_arguments)]
    fn add(
        &mut self,
        kind: i64,
        graph: Gd<RouteGraph>,
        from: Vector3,
        to: Vector3,
        start: Vector2i,
        goal: Vector2i,
        from_exact: bool,
        ending: i32,
        near_start: PackedInt64Array,
        near_goal: PackedInt64Array,
        by_start: f64,
        by_goal: f64,
    ) -> bool {
        let n = self.ground.n as i32;
        let inside = |c: Vector2i| c.x >= 0 && c.y >= 0 && c.x < n && c.y < n;
        if !(0..3).contains(&kind) || !inside(start) || !inside(goal) || self.running.is_some() {
            return false;
        }
        let known = self.graphs.iter().position(|g| *g == graph);
        let graph = known.unwrap_or_else(|| {
            self.graphs.push(graph);
            self.graphs.len() - 1
        });
        self.jobs.push(Job {
            kind: kind as usize,
            graph,
            from,
            to,
            start,
            goal,
            from_exact,
            ending,
            near_start: near_start.to_vec(),
            near_goal: near_goal.to_vec(),
            by_start,
            by_goal,
        });
        true
    }

    /// Sets the threads to the routes added.
    #[func]
    fn start(&mut self) {
        if self.jobs.is_empty() {
            return;
        }
        let jobs = std::mem::take(&mut self.jobs);
        let frozen = Frozen {
            ground: self.ground.clone(),
            graphs: self
                .graphs
                .iter_mut()
                .map(|g| g.bind_mut().freeze())
                .collect(),
        };
        let batch = Arc::new(Batch {
            next: AtomicUsize::new(0),
            state: Mutex::new(State {
                frozen: Some(frozen),
                at_work: 0,
                found: jobs.iter().map(|_| None).collect(),
                left: jobs.len(),
            }),
            ended: Condvar::new(),
            jobs,
        });
        for graph in &mut self.graphs {
            graph.bind_mut().read_by(batch.clone());
        }
        let crew = self.crew.get_or_insert_with(Crew::new);
        for call in &crew.calls {
            let _ = call.send(batch.clone());
        }
        self.running = Some(batch);
    }

    /// What came of each route added, in turn (NO_WAY, DONE, ROUGH or ASK),
    /// finishing whatever isn't done yet. `points` has the ways themselves.
    #[func]
    fn finish(&mut self) -> PackedByteArray {
        self.found.clear();
        if let Some(batch) = self.running.take() {
            batch.finish();
            let found = std::mem::take(&mut batch.state.lock().unwrap().found);
            self.found = found.into_iter().map(Option::unwrap_or_default).collect();
            for (job, found) in batch.jobs.iter().zip(&self.found) {
                if found.what == NO_WAY {
                    self.graphs[job.graph].bind_mut().note_no_way();
                }
            }
        }
        self.graphs.clear();
        self.found.iter().map(|f| f.what).collect()
    }

    /// The way found for the route added as number `i`.
    #[func]
    fn points(&self, i: i64) -> PackedVector3Array {
        let found = usize::try_from(i).ok().and_then(|i| self.found.get(i));
        found.map_or_else(PackedVector3Array::new, |f| {
            PackedVector3Array::from(f.points.as_slice())
        })
    }
}

impl RoutePlanner {
    fn settle(&self) {
        if let Some(batch) = &self.running {
            batch.finish();
        }
    }

    /// `cells`: solid and weight for men, wheels and tracks; Nav.ikind, vkind
    /// and tkind; the ground's kinds and its trenches (both empty with no
    /// ground); Nav.heat.
    fn copy(&mut self, which: impl Iterator<Item = usize>, cells: &VarArray) -> bool {
        let ground = Arc::make_mut(&mut self.ground);
        let size = ground.flags.len();
        let bytes = |i: usize| {
            cells
                .get(i)
                .and_then(|v| v.try_to::<PackedByteArray>().ok())
        };
        let floats = |i: usize| {
            cells
                .get(i)
                .and_then(|v| v.try_to::<PackedFloat32Array>().ok())
        };
        let (Some(s0), Some(s1), Some(s2)) = (bytes(0), bytes(2), bytes(4)) else {
            return false;
        };
        let (Some(w0), Some(w1), Some(w2)) = (floats(1), floats(3), floats(5)) else {
            return false;
        };
        let (Some(ik), Some(vk), Some(tk)) = (bytes(6), bytes(7), bytes(8)) else {
            return false;
        };
        let (Some(base), Some(trench), Some(heat)) = (bytes(9), bytes(10), bytes(11)) else {
            return false;
        };
        let whole = [&s0, &s1, &s2, &ik, &vk, &tk, &heat];
        if whole.iter().any(|a| a.len() != size)
            || [&w0, &w1, &w2].iter().any(|a| a.len() != size)
            || [&base, &trench]
                .iter()
                .any(|a| !a.is_empty() && a.len() != size)
        {
            return false;
        }
        let solid = [s0.as_slice(), s1.as_slice(), s2.as_slice()];
        let weight = [w0.as_slice(), w1.as_slice(), w2.as_slice()];
        let (ik, vk, tk) = (ik.as_slice(), vk.as_slice(), tk.as_slice());
        let (base, trench, heat) = (base.as_slice(), trench.as_slice(), heat.as_slice());
        for i in which {
            for k in 0..3 {
                ground.solid[k][i] = solid[k][i];
                ground.weight[k][i] = weight[k][i];
            }
            let kind = base.get(i).copied().unwrap_or(0);
            ground.flags[i] = cell_flags(ik[i], vk[i], tk[i], kind, heat[i] > 0);
            ground.trench[i] = trench.get(i).copied().unwrap_or(0);
        }
        true
    }
}
