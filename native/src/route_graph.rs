use godot::prelude::*;
use std::cmp::Ordering;
use std::collections::{BinaryHeap, HashMap};

#[derive(Clone)]
struct Point {
    id: i64,
    position: Vector3,
    weight: f64,
    edges: Vec<(usize, f64)>,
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

/// HPA's two-edge cost nodes need not become separate A* search states.
/// Keep their directional costs and include them when reconstructing the path.
#[derive(GodotClass)]
#[class(base=RefCounted, init)]
pub struct RouteGraph {
    base: Base<RefCounted>,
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
    #[init(val = f64::INFINITY)]
    floor: f64,
    /// How many points' ratio is the floor: it's looked for afresh only once
    /// none is (a route's own start, goal and links come and go every search).
    at_floor: usize,
    floor_stale: bool,
}

#[godot_api]
impl RouteGraph {
    #[func]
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
        let point = Some(Point {
            id,
            position,
            weight,
            edges: Vec::new(),
        });
        let index = if let Some(index) = self.free.pop() {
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
        };
        self.ids.insert(id, index);
    }

    #[func]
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
        let distance = self.points[a]
            .as_ref()
            .unwrap()
            .position
            .distance_to(self.points[b].as_ref().unwrap().position) as f64;
        self.points[a].as_mut().unwrap().edges.push((b, distance));
        self.points[b].as_mut().unwrap().edges.push((a, distance));
        self.touch(a);
        self.touch(b);
    }

    /// A new map's graph has a few hundred thousand points and as many links
    /// again: handed over whole, each list in the order add_point and
    /// connect_points would have been called, they make the same graph
    /// without a call across the script boundary for every one.
    #[func]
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
    #[func]
    fn connect_pairs(&mut self, pairs: PackedInt64Array) {
        for pair in pairs.as_slice().chunks_exact(2) {
            self.connect_points(pair[0], pair[1]);
        }
    }

    /// Becomes a copy of `other`: each side's view of a new map starts out as
    /// the plain graph (no danger marked yet), so it's built once and copied.
    #[func]
    fn copy_from(&mut self, other: Gd<RouteGraph>) {
        let other = other.bind();
        self.ids = other.ids.clone();
        self.points = other.points.clone();
        self.free = other.free.clone();
        self.costs = other.costs.clone();
        self.parents = other.parents.clone();
        self.visited = other.visited.clone();
        self.generation = other.generation;
        self.ratio = other.ratio.clone();
        self.floor = other.floor;
        self.at_floor = other.at_floor;
        self.floor_stale = other.floor_stale;
        self.open.clear();
    }

    #[func]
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
    }

    #[func]
    fn has_point(&self, id: i64) -> bool {
        self.ids.contains_key(&id)
    }

    /// The point's weight (-1 if there's none of that id).
    #[func]
    fn get_point_weight_scale(&self, id: i64) -> f64 {
        self.ids
            .get(&id)
            .and_then(|&i| self.points[i].as_ref())
            .map_or(-1.0, |p| p.weight)
    }

    #[func]
    fn get_point_count(&self) -> i64 {
        self.ids.len() as i64
    }

    #[func]
    fn get_point_position(&self, id: i64) -> Vector3 {
        self.ids
            .get(&id)
            .and_then(|&i| self.points[i].as_ref())
            .map_or(Vector3::ZERO, |p| p.position)
    }

    #[func]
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
    #[func]
    fn scale_from(&mut self, plain: Gd<RouteGraph>, ids: PackedInt64Array, by: f64) {
        let plain = plain.bind();
        let mut touched = Vec::with_capacity(ids.len() * 3);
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
            point.weight = weight;
            touched.push(index);
            touched.extend(point.edges.iter().map(|e| e.0));
        }
        touched.sort_unstable();
        touched.dedup();
        for index in touched {
            self.refresh(index);
        }
    }

    #[func]
    fn get_id_path(&mut self, from: i64, to: i64) -> PackedInt64Array {
        let (Some(&start), Some(&goal)) = (self.ids.get(&from), self.ids.get(&to)) else {
            return PackedInt64Array::new();
        };
        self.generation = self.generation.wrapping_add(1);
        if self.generation == 0 {
            self.visited.fill(0);
            self.generation = 1;
        }
        let generation = self.generation;
        let destination = self.points[goal].as_ref().unwrap().position;
        if self.floor_stale {
            self.floor = self.ratio.iter().copied().fold(f64::INFINITY, f64::min);
            self.at_floor = self.ratio.iter().filter(|&&r| r == self.floor).count();
            self.floor_stale = false;
        }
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
                let mut path = vec![to];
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
}

impl RouteGraph {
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
