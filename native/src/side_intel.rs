use godot::prelude::*;
use std::collections::HashMap;
use std::hash::{BuildHasherDefault, Hasher};

/// The freshest report of each enemy a side's squads know of
/// (Rules.team_summary). At the height of a big fight fifty squads know much
/// the same two hundred enemies: thousands of reports, of which only one of
/// each enemy counts.
#[derive(GodotClass)]
#[class(no_init, base=RefCounted)]
struct SideIntel {
    base: Base<RefCounted>,
}

/// Entity ids are handed out one after another, so spreading them is enough.
#[derive(Default)]
struct IdHasher(u64);

impl Hasher for IdHasher {
    fn finish(&self) -> u64 {
        self.0
    }

    fn write(&mut self, bytes: &[u8]) {
        for &b in bytes {
            self.write_u64(u64::from(b));
        }
    }

    fn write_u64(&mut self, v: u64) {
        let mixed = (self.0 ^ v).wrapping_mul(0x9E37_79B9_7F4A_7C15);
        self.0 = mixed ^ (mixed >> 32);
    }

    fn write_i64(&mut self, v: i64) {
        self.write_u64(v.cast_unsigned());
    }
}

/// How old an enemy's freshest report is, and where it is listed.
struct Report {
    age: f64,
    squad: i32,
    at: i32,
}

#[godot_api]
impl SideIntel {
    /// Of the reports in every squad's list (`ids` says of whom, `times` when),
    /// the freshest of each enemy no older than `max_age`: which squad's list it
    /// is in and where in it, by turns, the enemies in the order they are first
    /// come to. Of two as fresh, the first. As Squad.freshest_contacts asked of
    /// each squad in turn. Lists that don't agree: nothing.
    #[func]
    fn freshest(
        ids: Array<PackedInt64Array>,
        times: Array<PackedFloat64Array>,
        now: f64,
        max_age: f64,
    ) -> PackedInt32Array {
        let mut found: Vec<Report> = Vec::with_capacity(256);
        let mut place: HashMap<i64, usize, BuildHasherDefault<IdHasher>> = HashMap::default();
        place.reserve(256);
        if ids.len() != times.len() {
            return PackedInt32Array::new();
        }
        for (squad, (who, when)) in ids.iter_shared().zip(times.iter_shared()).enumerate() {
            if who.len() != when.len() {
                return PackedInt32Array::new();
            }
            for (at, (&id, &t)) in who.as_slice().iter().zip(when.as_slice()).enumerate() {
                let age = now - t;
                if age > max_age {
                    continue;
                }
                let report = Report {
                    age,
                    squad: squad as i32,
                    at: at as i32,
                };
                let k = *place.entry(id).or_insert(found.len());
                if k == found.len() {
                    found.push(report);
                } else if found[k].age > age {
                    found[k] = report;
                }
            }
        }
        let listed: Vec<i32> = found.iter().flat_map(|r| [r.squad, r.at]).collect();
        PackedInt32Array::from(listed)
    }
}
