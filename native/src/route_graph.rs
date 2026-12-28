use godot::prelude::*;
use std::cmp::Ordering;
use std::collections::{BinaryHeap, HashMap};
use std::sync::Arc;

use crate::route_planner::Batch;

#[derive(Clone)]
struct Point {
    id: i64,
    position: Vector3,
    weight: f64,
    edges: Edges,
}

/// A point's links: kept in the point itself while there are two or fewer, as
/// for most points (a link's cost, halfway between two entrances), so a search
/// stepping through one reads them with the point rather than from elsewhere
/// in memory; more go in a list of their own.
#[derive(Clone, Default)]
struct Edges {
    few: [(usize, f64); 2],
    count: usize,
    many: Vec<(usize, f64)>,
}

impl Edges {
    fn push(&mut self, edge: (usize, f64)) {
        if !self.many.is_empty() {
            self.many.push(edge);
        } else if self.count < 2 {
            self.few[self.count] = edge;
            self.count += 1;
        } else {
            self.many = self.few.to_vec();
            self.many.push(edge);
            self.count = 0;
        }
    }

    fn retain(&mut self, keep: impl FnMut(&(usize, f64)) -> bool) {
        let mut kept: Vec<(usize, f64)> = self.iter().copied().filter(keep).collect();
        if kept.len() > 2 {
            self.many = kept;
            self.count = 0;
        } else {
            self.many = Vec::new();
            self.count = kept.len();
            for (i, edge) in kept.drain(..).enumerate() {
                self.few[i] = edge;
            }
        }
    }
}

impl std::ops::Deref for Edges {
    type Target = [(usize, f64)];
    fn deref(&self) -> &Self::Target {
        if self.many.is_empty() {
            &self.few[..self.count]
        } else {
            &self.many
        }
    }
}

impl std::ops::DerefMut for Edges {
    fn deref_mut(&mut self) -> &mut Self::Target {
        if self.many.is_empty() {
            &mut self.few[..self.count]
        } else {
            &mut self.many
        }
    }
}

impl<'a> IntoIterator for &'a Edges {
    type Item = &'a (usize, f64);
    type IntoIter = std::slice::Iter<'a, (usize, f64)>;
    fn into_iter(self) -> Self::IntoIter {
        self.iter()
    }
}

impl IntoIterator for Edges {
    type Item = (usize, f64);
    type IntoIter = std::vec::IntoIter<(usize, f64)>;
    fn into_iter(self) -> Self::IntoIter {
        let edges = if self.many.is_empty() {
            Vec::from(&self.few[..self.count])
        } else {
            self.many
        };
        edges.into_iter()
    }
}

#[derive(Clone, Copy, PartialEq)]
struct Step {
    index: usize,
    cost: f64,
    estimate: f64,
}
impl Eq for Step {}
impl Ord for Step {
    fn cmp(&self, other: &Self) -> Ordering {
        other
            .estimate
            .total_cmp(&self.estimate)
            .then_with(|| self.cost.total_cmp(&other.cost))
            .then_with(|| other.index.cmp(&self.index))
    }
}
impl PartialOrd for Step {
    fn partial_cmp(&self, other: &Self) -> Option<Ordering> {
        Some(self.cmp(other))
    }
}

/// The ids of a route's own points, in the graph only while path_between runs
/// (the rest count up from FIRST_MID; HNav's own are all far below).
const START: i64 = 1 << 52;
const GOAL: i64 = START + 1;
const FIRST_MID: i64 = START + 2;

/// HPA's two-edge cost nodes need not become separate A* search states.
/// Keep their directional costs and include them when reconstructing the path.
#[derive(Clone)]
pub(crate) struct Graph {
    ids: HashMap<i64, usize>,
    points: Vec<Option<Point>>,
    free: Vec<usize>,
    costs: Vec<f64>,
    parents: Vec<(usize, Option<usize>)>,
    visited: Vec<u64>,
    generation: u64,
    open: BinaryHeap<Step>,
    /// Per point, the least a step that ends there can cost per metre it gets
    /// nearer anywhere (see `ratio_of`); infinite for points no search steps
    /// onto. `floor` is the least of them all: the search's estimate of what
    /// is left scales the straight distance by it.
    ratio: Vec<f64>,
    floor: f64,
    /// How many points' ratio is the floor: it's looked for afresh only once
    /// none is (a route's own start, goal and links come and go every search).
    at_floor: usize,
    floor_stale: bool,
    /// Which part of the graph each point is in (points with a way between
    /// them share a number): worked out only once a search has found no way
    /// since the graph's links last changed, and kept until they change
    /// again. A route between parts with no way between them is then known
    /// to have none without searching the whole of one part (see
    /// `path_between`).
    part: Vec<u32>,
    parts_fresh: bool,
    failed_since_change: bool,
}

impl Default for Graph {
    fn default() -> Self {
        Graph {
            ids: HashMap::new(),
            points: Vec::new(),
            free: Vec::new(),
            costs: Vec::new(),
            parents: Vec::new(),
            visited: Vec::new(),
            generation: 0,
            open: BinaryHeap::new(),
            ratio: Vec::new(),
            floor: f64::INFINITY,
            at_floor: 0,
            floor_stale: false,
            part: Vec::new(),
            parts_fresh: false,
            failed_since_change: false,
        }
    }
}

/// The graph as the scripts hold it. Between ticks its searches may be running
/// on other threads (RoutePlanner), which read it as it stood when they were
/// started: whatever would change it waits for them first (`own`).
#[derive(GodotClass)]
#[class(base=RefCounted, init)]
pub struct RouteGraph {
    base: Base<RefCounted>,
    graph: Arc<Graph>,
    readers: Option<Arc<Batch>>,
}

impl RouteGraph {
    /// The graph, to change: once no search is reading it.
    fn own(&mut self) -> &mut Graph {
        if let Some(batch) = self.readers.take() {
            batch.finish();
        }
        // (nobody else holds it now, so this never copies)
        Arc::make_mut(&mut self.graph)
    }

    /// Readies the graph for searches that only read it, and hands it out.
    pub(crate) fn freeze(&mut self) -> Arc<Graph> {
        let graph = self.own();
        graph.find_floor();
        if graph.failed_since_change && !graph.parts_fresh {
            graph.find_parts();
        }
        self.graph.clone()
    }

    pub(crate) fn read_by(&mut self, batch: Arc<Batch>) {
        self.readers = Some(batch);
    }

    /// A search of it as it stands found no way (see `Graph::part`).
    pub(crate) fn note_no_way(&mut self) {
        self.own().failed_since_change = true;
    }
}

#[godot_api]
impl RouteGraph {
    #[func]
    fn add_point(&mut self, id: i64, position: Vector3, weight: f64) {
        self.own().add_point(id, position, weight);
    }

    #[func]
    fn connect_points(&mut self, a: i64, b: i64) {
        self.own().connect_points(a, b);
    }

    #[func]
    fn add_points(
        &mut self,
        ids: PackedInt64Array,
        positions: PackedVector3Array,
        weights: PackedFloat64Array,
    ) {
        self.own().add_points(ids, positions, weights);
    }

    #[func]
    fn connect_pairs(&mut self, pairs: PackedInt64Array) {
        self.own().connect_pairs(pairs);
    }

    #[func]
    fn copy_from(&mut self, other: Gd<RouteGraph>) {
        let other = other.bind();
        self.own().copy_from(&other.graph);
    }

    #[func]
    fn remove_point(&mut self, id: i64) {
        self.own().remove_point(id);
    }

    #[func]
    fn has_point(&self, id: i64) -> bool {
        self.graph.has_point(id)
    }

    #[func]
    fn get_point_weight_scale(&self, id: i64) -> f64 {
        self.graph.get_point_weight_scale(id)
    }

    #[func]
    fn get_point_count(&self) -> i64 {
        self.graph.get_point_count()
    }

    #[func]
    fn get_point_position(&self, id: i64) -> Vector3 {
        self.graph.get_point_position(id)
    }

    #[func]
    fn set_point_weight_scale(&mut self, id: i64, weight: f64) {
        self.own().set_point_weight_scale(id, weight);
    }

    #[func]
    fn scale_from(&mut self, plain: Gd<RouteGraph>, ids: PackedInt64Array, by: f64) {
        let plain = plain.bind();
        self.own().scale_from(&plain.graph, ids, by);
    }

    #[func]
    #[allow(clippy::too_many_arguments)]
    fn path_between(
        &mut self,
        from: Vector3,
        to: Vector3,
        near_from: PackedInt64Array,
        costs_from: PackedFloat64Array,
        by_from: f64,
        near_to: PackedInt64Array,
        costs_to: PackedFloat64Array,
        by_to: f64,
        direct: f64,
        mut other: Gd<RouteGraph>,
        mut third: Gd<RouteGraph>,
    ) -> PackedInt64Array {
        let (mut other, mut third) = (other.bind_mut(), third.bind_mut());
        self.own().path_between(
            from,
            to,
            near_from,
            costs_from,
            by_from,
            near_to,
            costs_to,
            by_to,
            direct,
            other.own(),
            third.own(),
        )
    }

    #[func]
    fn get_id_path(&mut self, from: i64, to: i64) -> PackedInt64Array {
        self.own().get_id_path(from, to)
    }
}

impl Graph {
    fn add_point(&mut self, id: i64, position: Vector3, weight: f64) {
        if id < 0 || !position.is_finite() || !weight.is_finite() || weight < 0.0 {
            return;
        }
        if let Some(&index) = self.ids.get(&id) {
            let point = self.points[index].as_mut().unwrap();
            point.position = position;
            point.weight = weight;
            let neighbours: Vec<usize> = point.edges.iter().map(|e| e.0).collect();
            for neighbour in neighbours {
                let distance =
                    position.distance_to(self.points[neighbour].as_ref().unwrap().position) as f64;
                self.points[index]
                    .as_mut()
                    .unwrap()
                    .edges
                    .iter_mut()
                    .find(|e| e.0 == neighbour)
                    .unwrap()
                    .1 = distance;
                self.points[neighbour]
                    .as_mut()
                    .unwrap()
                    .edges
                    .iter_mut()
                    .find(|e| e.0 == index)
                    .unwrap()
                    .1 = distance;
            }
            self.touch(index);
            return;
        }
        let index = self.place(id, position, weight);
        self.ids.insert(id, index);
        self.links_changed();
    }

    fn connect_points(&mut self, a: i64, b: i64) {
        let (Some(&a), Some(&b)) = (self.ids.get(&a), self.ids.get(&b)) else {
            return;
        };
        if a == b
            || self.points[a]
                .as_ref()
                .unwrap()
                .edges
                .iter()
                .any(|e| e.0 == b)
        {
            return;
        }
        self.join(a, b);
        self.links_changed();
    }

    /// A new map's graph has a few hundred thousand points and as many links
    /// again: handed over whole, each list in the order add_point and
    /// connect_points would have been called, they make the same graph
    /// without a call across the script boundary for every one.
    fn add_points(
        &mut self,
        ids: PackedInt64Array,
        positions: PackedVector3Array,
        weights: PackedFloat64Array,
    ) {
        let (ids, positions, weights) = (ids.as_slice(), positions.as_slice(), weights.as_slice());
        if positions.len() != ids.len() || weights.len() != ids.len() {
            return;
        }
        self.ids.reserve(ids.len());
        for i in 0..ids.len() {
            self.add_point(ids[i], positions[i], weights[i]);
        }
    }

    /// Links, as pairs of ids in turn (see add_points).
    fn connect_pairs(&mut self, pairs: PackedInt64Array) {
        for pair in pairs.as_slice().chunks_exact(2) {
            self.connect_points(pair[0], pair[1]);
        }
    }

    /// Becomes a copy of `other`: each side's view of a new map starts out as
    /// the plain graph (no danger marked yet), so it's built once and copied.
    fn copy_from(&mut self, other: &Graph) {
        *self = other.clone();
        self.open.clear();
    }

    fn remove_point(&mut self, id: i64) {
        let Some(index) = self.ids.remove(&id) else {
            return;
        };
        let point = self.points[index].take().unwrap();
        self.set_ratio(index, f64::INFINITY);
        for (other, _) in point.edges {
            self.points[other]
                .as_mut()
                .unwrap()
                .edges
                .retain(|e| e.0 != index);
            self.refresh(other);
        }
        self.free.push(index);
        self.links_changed();
    }

    fn has_point(&self, id: i64) -> bool {
        self.ids.contains_key(&id)
    }

    /// The point's weight (-1 if there's none of that id).
    fn get_point_weight_scale(&self, id: i64) -> f64 {
        self.ids
            .get(&id)
            .and_then(|&i| self.points[i].as_ref())
            .map_or(-1.0, |p| p.weight)
    }

    fn get_point_count(&self) -> i64 {
        self.ids.len() as i64
    }

    fn get_point_position(&self, id: i64) -> Vector3 {
        self.ids
            .get(&id)
            .and_then(|&i| self.points[i].as_ref())
            .map_or(Vector3::ZERO, |p| p.position)
    }

    fn set_point_weight_scale(&mut self, id: i64, weight: f64) {
        if !weight.is_finite() || weight < 0.0 {
            return;
        }
        if let Some(&index) = self.ids.get(&id) {
            self.points[index].as_mut().unwrap().weight = weight;
            self.touch(index);
        }
    }

    /// These points' weights become `by` times what they are on `plain`, the
    /// graph this one is a side's view of. The same weights as a
    /// set_point_weight_scale for each, but each point round them has its
    /// ratio redone once, not once for every neighbour that changed: a
    /// cluster's entrances and the links between them are all neighbours.
    fn scale_from(&mut self, plain: &Graph, ids: PackedInt64Array, by: f64) {
        // No route search can run during this mutable call. Reuse its
        // visitation stamps to collect each affected point just once.
        let generation = self.next_generation();
        let mut touched = Vec::with_capacity(ids.len());
        for id in ids.as_slice() {
            let Some(&index) = self.ids.get(id) else {
                continue;
            };
            // (the graphs are built in step, so it's nearly always in the same
            // place in both, which saves looking its id up again)
            let same = plain.points.get(index).and_then(|p| p.as_ref());
            let Some(from) = same.filter(|p| p.id == *id).or_else(|| {
                let &at = plain.ids.get(id)?;
                plain.points[at].as_ref()
            }) else {
                continue;
            };
            let weight = from.weight * by;
            if !weight.is_finite() || weight < 0.0 {
                continue;
            }
            let point = self.points[index].as_mut().unwrap();
            if point.weight == weight {
                continue;
            }
            point.weight = weight;
            if self.visited[index] != generation {
                self.visited[index] = generation;
                touched.push(index);
            }
            // Only a two-edge neighbour uses this weight in ratio_of.
            for edge in 0..point.edges.len() {
                let n = self.points[index].as_ref().unwrap().edges[edge].0;
                if self.visited[n] != generation
                    && self.points[n].as_ref().unwrap().edges.len() == 2
                {
                    self.visited[n] = generation;
                    touched.push(n);
                }
            }
        }
        for index in touched {
            self.refresh(index);
        }
    }

    /// The way from `from` to `to`, two places not in the graph, by the ids it
    /// passes ([START] first, [GOAL] last; empty where there is none).
    /// `near_from` are the entrances `from` can walk to, `costs_from` what each
    /// costs (below nought: no way), `by_from` how dear the ground there is on
    /// this graph; the same for `to`, its costs also counted from `to`.
    /// `direct` is the cost of going straight from one to the other (below
    /// nought: no way).
    ///
    /// The two ends and their links are put in, searched and taken out again
    /// here, as HNav.route otherwise does a call at a time. It does so in all
    /// three graphs. `other` and `third`, the two not searched, need only have their free
    /// places handed round the same way, as a search breaks ties by place.
    #[allow(clippy::too_many_arguments)]
    fn path_between(
        &mut self,
        from: Vector3,
        to: Vector3,
        near_from: PackedInt64Array,
        costs_from: PackedFloat64Array,
        by_from: f64,
        near_to: PackedInt64Array,
        costs_to: PackedFloat64Array,
        by_to: f64,
        direct: f64,
        other: &mut Graph,
        third: &mut Graph,
    ) -> PackedInt64Array {
        if near_from.len() != costs_from.len() || near_to.len() != costs_to.len() {
            return PackedInt64Array::new();
        }
        let sound = |at: Vector3, by: f64| at.is_finite() && by.is_finite() && by >= 0.0;
        if !sound(from, by_from) || !sound(to, by_to) {
            return PackedInt64Array::new();
        }
        let no_way = direct < 0.0 && self.apart(&near_from, &costs_from, &near_to, &costs_to);
        // The ends and their links are gone again before anyone else looks at
        // the graph, so they get places in it but aren't listed by id, its
        // parts stay as they were, and so, once they're out, does its floor.
        if !no_way {
            self.find_floor();
        }
        let before = (self.floor, self.at_floor, self.floor_stale);
        let start = self.place(START, from, by_from);
        let goal = self.place(GOAL, to, by_to);
        let mut mids = Vec::with_capacity(near_from.len() + near_to.len() + 1);
        for (id, &cost) in near_from.as_slice().iter().zip(costs_from.as_slice()) {
            if let Some(&near) = self.ids.get(id) {
                self.link_end(start, near, cost, by_from, &mut mids);
            }
        }
        for (id, &cost) in near_to.as_slice().iter().zip(costs_to.as_slice()) {
            if let Some(&near) = self.ids.get(id) {
                self.link_end(goal, near, cost, by_to, &mut mids);
            }
        }
        self.link_end(start, goal, direct, by_from, &mut mids);
        let path = if no_way {
            PackedInt64Array::new()
        } else {
            self.way(start, goal)
        };
        let count = mids.len() + 2;
        self.take_ends_out(start, goal, &mids);
        (self.floor, self.at_floor, self.floor_stale) = before;
        self.failed_since_change |= path.is_empty();
        other.turn_free(count);
        third.turn_free(count);
        path
    }

    fn get_id_path(&mut self, from: i64, to: i64) -> PackedInt64Array {
        let (Some(&start), Some(&goal)) = (self.ids.get(&from), self.ids.get(&to)) else {
            return PackedInt64Array::new();
        };
        self.way(start, goal)
    }
}

impl Graph {
    /// The cheapest way between two of its points, by the ids it passes
    /// (empty where there is none).
    fn way(&mut self, start: usize, goal: usize) -> PackedInt64Array {
        if self.cut_off(goal, start) {
            return PackedInt64Array::new();
        }
        let generation = self.next_generation();
        let destination = self.points[goal].as_ref().unwrap().position;
        self.find_floor();
        // (the last step, onto the goal itself, is never folded)
        let per_metre = self.floor.min(self.points[goal].as_ref().unwrap().weight);
        self.open.clear();
        self.costs[start] = 0.0;
        self.visited[start] = generation;
        self.open.push(Step {
            index: start,
            cost: 0.0,
            estimate: 0.0,
        });
        while let Some(step) = self.open.pop() {
            if step.cost != self.costs[step.index] {
                continue;
            }
            if step.index == goal {
                let mut path = vec![self.points[goal].as_ref().unwrap().id];
                let mut index = goal;
                while index != start {
                    let (parent, via) = self.parents[index];
                    if let Some(via) = via {
                        path.push(self.points[via].as_ref().unwrap().id);
                    }
                    path.push(self.points[parent].as_ref().unwrap().id);
                    index = parent;
                }
                path.reverse();
                return path.into_iter().collect();
            }
            for &(neighbour, distance) in &self.points[step.index].as_ref().unwrap().edges {
                let point = self.points[neighbour].as_ref().unwrap();
                let mut next = neighbour;
                let mut cost = step.cost + distance * point.weight;
                let mut via = None;
                if neighbour != goal && point.edges.len() == 2 {
                    let &(other, length) = point.edges.iter().find(|e| e.0 != step.index).unwrap();
                    next = other;
                    cost += length * self.points[other].as_ref().unwrap().weight;
                    via = Some(neighbour);
                }
                if self.visited[next] == generation && cost >= self.costs[next] {
                    continue;
                }
                self.visited[next] = generation;
                self.costs[next] = cost;
                self.parents[next] = (step.index, via);
                let estimate = cost
                    + self.points[next]
                        .as_ref()
                        .unwrap()
                        .position
                        .distance_to(destination) as f64
                        * per_metre;
                self.open.push(Step {
                    index: next,
                    cost,
                    estimate,
                });
            }
        }
        PackedInt64Array::new()
    }

    /// Puts a point with no links in the first free place there is.
    fn place(&mut self, id: i64, position: Vector3, weight: f64) -> usize {
        let point = Some(Point {
            id,
            position,
            weight,
            edges: Edges::default(),
        });
        if let Some(index) = self.free.pop() {
            self.points[index] = point;
            self.visited[index] = 0;
            self.ratio[index] = f64::INFINITY;
            index
        } else {
            let index = self.points.len();
            self.points.push(point);
            self.costs.push(0.0);
            self.parents.push((index, None));
            self.visited.push(0);
            self.ratio.push(f64::INFINITY);
            index
        }
    }

    /// Links two points that aren't linked yet. Only their own ratios can
    /// change: a neighbour's hangs on its own links, and on where the points
    /// at their ends are and what they weigh (see `ratio_of`).
    fn join(&mut self, a: usize, b: usize) {
        let distance = self.points[a]
            .as_ref()
            .unwrap()
            .position
            .distance_to(self.points[b].as_ref().unwrap().position) as f64;
        self.points[a].as_mut().unwrap().edges.push((b, distance));
        self.points[b].as_mut().unwrap().edges.push((a, distance));
        self.refresh(a);
        self.refresh(b);
    }

    fn find_floor(&mut self) {
        if self.floor_stale {
            self.floor = self.ratio.iter().copied().fold(f64::INFINITY, f64::min);
            self.at_floor = self.ratio.iter().filter(|&&r| r == self.floor).count();
            self.floor_stale = false;
        }
    }

    fn links_changed(&mut self) {
        self.parts_fresh = false;
        self.failed_since_change = false;
    }

    /// Whether no entrance the start may set off by (a cost of nought or more)
    /// is in the same part of the graph as any the goal may be reached by, so
    /// a search would surely find no way. Only known once a search has found
    /// none since the links last changed (the parts are worked out then);
    /// until then, false.
    fn apart(
        &mut self,
        near_from: &PackedInt64Array,
        costs_from: &PackedFloat64Array,
        near_to: &PackedInt64Array,
        costs_to: &PackedFloat64Array,
    ) -> bool {
        if !self.parts_fresh {
            if !self.failed_since_change {
                return false;
            }
            self.find_parts();
        }
        let ends = |list: &PackedInt64Array, costs: &PackedFloat64Array| -> Vec<u32> {
            let mut out = Vec::new();
            for (&id, &cost) in list.as_slice().iter().zip(costs.as_slice()) {
                if cost >= 0.0 {
                    if let Some(&i) = self.ids.get(&id) {
                        out.push(self.part[i]);
                    }
                }
            }
            out
        };
        let from = ends(near_from, costs_from);
        let to = ends(near_to, costs_to);
        !from.iter().any(|p| to.contains(p))
    }

    fn find_parts(&mut self) {
        let n = self.points.len();
        self.part.clear();
        self.part.resize(n, u32::MAX);
        let mut stack: Vec<usize> = Vec::new();
        let mut next = 0u32;
        for i in 0..n {
            if self.points[i].is_none() || self.part[i] != u32::MAX {
                continue;
            }
            self.part[i] = next;
            stack.push(i);
            while let Some(j) = stack.pop() {
                for &(k, _) in &self.points[j].as_ref().unwrap().edges {
                    if self.part[k] == u32::MAX {
                        self.part[k] = next;
                        stack.push(k);
                    }
                }
            }
            next += 1;
        }
        self.parts_fresh = true;
    }

    fn next_generation(&mut self) -> u64 {
        self.generation = self.generation.wrapping_add(1);
        if self.generation == 0 {
            self.visited.fill(0);
            self.generation = 1;
        }
        self.generation
    }

    /// Whether `goal` is one of a few points linked only to each other, and
    /// `start` isn't among them: then there's no way, and the search needn't
    /// go over every point `start` can reach (the whole map's, 15 ms) to find
    /// that out. A man sent to a walled corner that the links don't reach yet
    /// asked again every tick while the graph had repairs waiting.
    fn cut_off(&mut self, goal: usize, start: usize) -> bool {
        const MOST: usize = 96;
        if goal == start {
            return false;
        }
        let generation = self.next_generation();
        let mut found = [0usize; MOST];
        let mut n = 1;
        found[0] = goal;
        self.visited[goal] = generation;
        let mut k = 0;
        while k < n {
            let at = found[k];
            k += 1;
            for e in 0..self.points[at].as_ref().unwrap().edges.len() {
                let next = self.points[at].as_ref().unwrap().edges[e].0;
                if next == start || n == MOST {
                    return false;
                }
                if self.visited[next] != generation {
                    self.visited[next] = generation;
                    found[n] = next;
                    n += 1;
                }
            }
        }
        true
    }

    /// HNav._link for one of a route's ends: `end` joined to `near` through a
    /// point of its own, weighted so that going by it costs `cost` (below
    /// nought: no way, and no link).
    fn link_end(&mut self, end: usize, near: usize, cost: f64, by: f64, mids: &mut Vec<usize>) {
        if cost.is_nan() || cost < 0.0 {
            return;
        }
        let a = self.points[end].as_ref().unwrap().position;
        let b = self.points[near].as_ref().unwrap().position;
        let length = a.distance_to(b) as f64;
        if length < 0.5 {
            self.join(end, near);
            return;
        }
        let weight = (2.0 * cost / length - 1.0).clamp(0.05, 60.0);
        let mid = self.place(FIRST_MID + mids.len() as i64, (a + b) * 0.5, weight * by);
        mids.push(mid);
        self.join(end, mid);
        self.join(mid, near);
    }

    /// Takes a route's ends and the points between them and their entrances
    /// out again, freeing the places in the order HNav.route does: those
    /// points, then the start and the goal.
    fn take_ends_out(&mut self, start: usize, goal: usize, mids: &[usize]) {
        for &index in mids.iter().chain(&[start, goal]) {
            let point = self.points[index].take().unwrap();
            self.ratio[index] = f64::INFINITY;
            for (other, _) in point.edges {
                // (the ends go whole, links and all)
                if other == start || other == goal {
                    continue;
                }
                let Some(near) = self.points[other].as_mut() else {
                    continue;
                };
                near.edges.retain(|e| e.0 != index);
                self.ratio[other] = self.ratio_of(other);
            }
            self.free.push(index);
        }
    }

    /// Leaves the free places as path_between leaves them in the graph it
    /// searches: `count` points put in (start, goal, then the rest) and taken
    /// out again, the start and goal last.
    fn turn_free(&mut self, count: usize) {
        while self.free.len() < count {
            let index = self.points.len();
            self.points.push(None);
            self.costs.push(0.0);
            self.parents.push((index, None));
            self.visited.push(0);
            self.ratio.push(f64::INFINITY);
            self.free.insert(0, index);
        }
        let first = self.free.len() - count;
        let taken = &mut self.free[first..];
        taken.reverse(); // (as they were handed out: start, goal, the rest)
        taken.rotate_left(2);
    }

    /// What a search step onto point `i` costs per metre that it brings the
    /// search nearer, at the least. A point with two links is passed straight
    /// through (a -> i -> b is one step), so it's that two-edge step, either
    /// way round, over the straight a-b distance; a point with more links is
    /// stepped onto directly, at its own weight; one with fewer is a dead end
    /// (or the goal, which the search allows for itself).
    fn ratio_of(&self, i: usize) -> f64 {
        let Some(point) = self.points[i].as_ref() else {
            return f64::INFINITY;
        };
        match point.edges.len() {
            0 | 1 => f64::INFINITY,
            2 => {
                let (a, da) = point.edges[0];
                let (b, db) = point.edges[1];
                let (pa, pb) = (
                    self.points[a].as_ref().unwrap(),
                    self.points[b].as_ref().unwrap(),
                );
                let span = pa.position.distance_to(pb.position) as f64;
                if span <= 0.0 {
                    return f64::INFINITY;
                }
                let towards_b = da * point.weight + db * pb.weight;
                let towards_a = db * point.weight + da * pa.weight;
                towards_b.min(towards_a) / span
            }
            _ => point.weight,
        }
    }

    fn set_ratio(&mut self, i: usize, ratio: f64) {
        let old = self.ratio[i];
        self.ratio[i] = ratio;
        if self.floor_stale || ratio == old {
            return;
        }
        if ratio < self.floor {
            self.floor = ratio;
            self.at_floor = 1;
        } else if ratio == self.floor {
            self.at_floor += 1;
        } else if old == self.floor {
            self.at_floor -= 1;
            if self.at_floor == 0 {
                self.floor_stale = true;
            }
        }
    }

    fn refresh(&mut self, i: usize) {
        let ratio = self.ratio_of(i);
        self.set_ratio(i, ratio);
    }

    /// Point `i` changed (weight, place or links): its ratio and its
    /// neighbours' (whose two-edge steps may end at it) are redone.
    fn touch(&mut self, i: usize) {
        self.refresh(i);
        for e in 0..self.points[i].as_ref().unwrap().edges.len() {
            let n = self.points[i].as_ref().unwrap().edges[e].0;
            self.refresh(n);
        }
    }
}

/// What a search that only reads the graph works with, one to a thread.
#[derive(Default)]
pub(crate) struct Scratch {
    /// Per point, what the search knows of it, kept together: a step looks
    /// at a point's all at once, and in a long route's search over a graph of
    /// a couple of hundred thousand points, fetching each from memory is most
    /// of what the search costs.
    slots: Vec<Slot>,
    generation: u64,
    open: BinaryHeap<Step>,
    /// Per point, whether it's an entrance linked to either end of the route
    /// (twice the search's generation) or to its goal (one more): looked up
    /// for every link the search follows, where going through the short lists
    /// of them each time was a good part of a long route's search.
    mark: Vec<u64>,
}

#[derive(Clone, Copy, Default)]
struct Slot {
    /// The search that reached the point (none of this counts otherwise).
    generation: u64,
    cost: f64,
    parent: usize,
    via: Option<usize>,
}

impl Scratch {
    fn ready(&mut self, points: usize) {
        if self.slots.len() < points {
            self.slots.resize(points, Slot::default());
            self.mark.resize(points, 0);
        }
        self.generation += 1;
        self.open.clear();
    }

    /// Whether a step to `at` costing `cost` is the cheapest found to it yet
    /// (and so is to be taken: `take`).
    #[inline]
    fn better(&self, at: usize, cost: f64) -> bool {
        let slot = &self.slots[at];
        slot.generation != self.generation || cost < slot.cost
    }

    #[inline]
    fn take(&mut self, at: usize, cost: f64, parent: usize, via: Option<usize>, left: f64) {
        self.slots[at] = Slot {
            generation: self.generation,
            cost,
            parent,
            via,
        };
        self.open.push(Step {
            index: at,
            cost,
            estimate: cost + left,
        });
    }

    fn reach(&mut self, at: usize, cost: f64, parent: usize, via: Option<usize>, left: f64) {
        if self.better(at, cost) {
            self.take(at, cost, parent, via, left);
        }
    }

    fn mark_end(&mut self, at: usize, goal: bool) {
        let m = 2 * self.generation + goal as u64;
        self.mark[at] = self.mark[at].max(m);
    }

    /// Whether `at` is an entrance linked to either end.
    #[inline]
    fn at_end(&self, at: usize) -> bool {
        self.mark[at] >> 1 == self.generation
    }

    /// Whether `at` is an entrance linked to the goal.
    #[inline]
    fn at_goal(&self, at: usize) -> bool {
        self.mark[at] == 2 * self.generation + 1
    }

    fn parent(&self, at: usize) -> (usize, Option<usize>) {
        let slot = &self.slots[at];
        (slot.parent, slot.via)
    }
}

/// One end of a route: where it is, how dear the ground is there on this
/// graph, and the entrances round it (by id) with what each costs to walk to
/// (below nought: no way).
pub(crate) struct End<'a> {
    pub at: Vector3,
    pub by: f64,
    pub near: &'a [i64],
    pub costs: &'a [f64],
}

/// After this many steps a search looks whether its goal is walled in, before
/// it goes over everything the start can reach: few routes take so many.
const LOOK_AT_GOAL: usize = 256;

/// The parent of a point reached straight from the start.
const FROM_START: usize = usize::MAX;

impl Graph {
    /// Where the point `id` is (the entrances are cells' middles).
    pub(crate) fn position(&self, id: i64) -> Option<Vector3> {
        self.points[*self.ids.get(&id)?]
            .as_ref()
            .map(|p| p.position)
    }

    /// An end joined to its entrance `near`, as link_end joins them by a point
    /// halfway: what going from the end to the entrance costs, what coming
    /// from the entrance to the end does, and that point's ratio (`ratio_of`).
    /// The same sums in the same order, as many ways cost the same to the bit
    /// and the least difference picks another of them.
    fn end_link(end: &End, near: &Point, cost: f64) -> (f64, f64, f64) {
        let length = end.at.distance_to(near.position) as f64;
        if length < 0.5 {
            return (length * near.weight, length * end.by, f64::INFINITY);
        }
        let weight = (2.0 * cost / length - 1.0).clamp(0.05, 60.0) * end.by;
        let mid = (end.at + near.position) * 0.5;
        let from_end = end.at.distance_to(mid) as f64;
        let from_near = near.position.distance_to(mid) as f64;
        let out = from_end * weight + from_near * near.weight;
        let back = from_near * weight + from_end * end.by;
        (out, back, out.min(back) / length)
    }

    /// path_between's search without putting anything in the graph, so many
    /// can run side by side: the entrances the cheapest way from `from` to `to`
    /// passes, in turn, by where they are. None where there's no way. (The
    /// graph is as `freeze` leaves it.)
    /// `cluster`: how many metres across one is.
    pub(crate) fn between(
        &self,
        s: &mut Scratch,
        from: &End,
        to: &End,
        cluster: f32,
    ) -> Option<Vec<Vector3>> {
        let known = |end: &End| -> Vec<(usize, f64)> {
            let costs = end.costs.iter().copied();
            let near = end.near.iter().zip(costs).filter(|(_, cost)| *cost >= 0.0);
            near.filter_map(|(id, cost)| Some((*self.ids.get(id)?, cost)))
                .collect()
        };
        let (starts, goals) = (known(from), known(to));
        let part = |ends: &[(usize, f64)], p: u32| ends.iter().any(|e| self.part[e.0] == p);
        if self.parts_fresh && !starts.iter().any(|e| part(&goals, self.part[e.0])) {
            return None;
        }
        let link = |end: &End, ends: &[(usize, f64)]| -> Vec<(usize, (f64, f64, f64))> {
            let join = |&(i, cost): &(usize, f64)| {
                (
                    i,
                    Self::end_link(end, self.points[i].as_ref().unwrap(), cost),
                )
            };
            ends.iter().map(join).collect()
        };
        let (first, last) = (link(from, &starts), link(to, &goals));
        // what is left costs this much a metre at the least (see `ratio`: the
        // ends' links count too, and an entrance linked to one is stepped onto)
        let goal = self.points.len();
        let mut per_metre = self.floor.min(from.by).min(to.by);
        for &(near, (_, _, ratio)) in first.iter().chain(&last) {
            let weight = self.points[near].as_ref().unwrap().weight;
            per_metre = per_metre.min(ratio).min(weight);
        }
        let left = |at: Vector3| at.distance_to(to.at) as f64 * per_metre;
        s.ready(goal + 1);
        for &(near, _) in &first {
            s.mark_end(near, false);
        }
        for &(near, _) in &last {
            s.mark_end(near, true);
        }
        for &(near, (cost, _, _)) in &first {
            let at = self.points[near].as_ref().unwrap().position;
            s.reach(near, cost, FROM_START, None, left(at));
        }
        let mut steps = 0;
        while let Some(step) = s.open.pop() {
            if step.cost != s.slots[step.index].cost {
                continue;
            }
            steps += 1;
            if steps == LOOK_AT_GOAL && self.pocketed(&goals, &starts) {
                return None;
            }
            if step.index == goal {
                return Some(self.way_back(s, goal, cluster));
            }
            if s.at_goal(step.index) {
                for &(_, (_, cost, _)) in last.iter().filter(|l| l.0 == step.index) {
                    s.reach(goal, step.cost + cost, step.index, None, 0.0);
                }
            }
            for &(neighbour, distance) in &self.points[step.index].as_ref().unwrap().edges {
                let point = self.points[neighbour].as_ref().unwrap();
                let mut next = neighbour;
                let mut cost = step.cost + distance * point.weight;
                let mut via = None;
                let mut at = point.position;
                if point.edges.len() == 2 && !s.at_end(neighbour) {
                    let &(other, length) = point.edges.iter().find(|e| e.0 != step.index).unwrap();
                    let other_point = self.points[other].as_ref().unwrap();
                    next = other;
                    cost += length * other_point.weight;
                    via = Some(neighbour);
                    at = other_point.position;
                }
                // (what's left is only worked out for a step that's taken)
                if s.better(next, cost) {
                    s.take(next, cost, step.index, via, left(at));
                }
            }
        }
        None
    }

    /// Whether the goal's entrances lead to a few points linked only to each
    /// other, none of them the start's (see `cut_off`).
    fn pocketed(&self, goals: &[(usize, f64)], starts: &[(usize, f64)]) -> bool {
        const MOST: usize = 96;
        let mut found: Vec<usize> = goals.iter().map(|e| e.0).collect();
        let mut k = 0;
        while k < found.len() {
            if found.len() > MOST || starts.iter().any(|e| e.0 == found[k]) {
                return false;
            }
            for &(next, _) in &self.points[found[k]].as_ref().unwrap().edges {
                if !found.contains(&next) {
                    found.push(next);
                }
            }
            k += 1;
        }
        true
    }

    /// The entrances on the way `between` found, from the start's to the goal's.
    fn way_back(&self, s: &Scratch, goal: usize, cluster: f32) -> Vec<Vector3> {
        let mut out = Vec::new();
        let mut index = s.parent(goal).0;
        while index != FROM_START {
            let point = self.points[index].as_ref().unwrap();
            out.push(point.position);
            let (parent, via) = s.parent(index);
            if let Some(via) = via {
                // Most points passed through only carry a link's cost
                // (HNav._link), halfway between two entrances. An entrance
                // with but two links is passed through too: one of them leads
                // out of its cluster, where a link's point has both ends in one.
                let via = self.points[via].as_ref().unwrap();
                let square = |e: &(usize, f64)| {
                    let at = self.points[e.0].as_ref().unwrap().position;
                    ((at.x / cluster).floor(), (at.z / cluster).floor())
                };
                if square(&via.edges[0]) != square(&via.edges[1]) {
                    out.push(via.position);
                }
            }
            index = parent;
        }
        out.reverse();
        out
    }
}
