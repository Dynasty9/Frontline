//! What a host tells its players of what moves, fifteen times a second.
//!
//! Every entity has a whole record (its `write_state`, a fixed layout for its
//! kind), and only the parts of it that changed go out. The line may lose a
//! packet, and nobody says so: a change therefore goes out again with the
//! next two snapshots, and every record goes out whole now and then
//! (staggered, so that no snapshot carries them all). Each part sent is its
//! value, not a difference, so whatever arrives is right whatever was lost
//! before it.
//!
//! A packet is the host's clock (f32), then sections: the kind, how many
//! records, and for each the step from the last one's number (zigzag varint),
//! which parts follow (varint, a bit a part; the bit past them all: out of
//! this side's sight) and those parts.

use std::collections::{BTreeSet, HashMap};

use godot::prelude::*;

use crate::soldier_body::with_wire_men;

/// how many more snapshots a change goes out with
const REPEATS: usize = 2;
/// a whole record goes out every so many snapshots (2 s)
const REFRESH: u32 = 30;
/// and a building's, once it has changed (4 s)
const REFRESH_STILL: u32 = 60;
/// a player just told of something hears all of it again this many snapshots
/// on, in case it changed as the word travelled
const RENEW_IN: u32 = 4;
/// a packet is closed past this size (it must fit a datagram)
const PACKET: usize = 1100;
/// places go out to 1/256 m, in 24 bits: 32 km either way
const GRID: f32 = 256.0;

/// the longest whole record, and the longest on the wire
const LONGEST: usize = 48;

pub(crate) const SOLDIER: u8 = 0;
const VEHICLE: u8 = 1;
const STRUCTURE: u8 = 2;
const TOWN: u8 = 3;
const PROJECTILE: u8 = 4;
const PET: u8 = 5;
const DRONE: u8 = 6;

/// (Replication's records) or'd with the kind: this side can't see it
const HIDDEN: u8 = 0x80;
/// or'd with the kind: only looked over in case, not known to have changed
const SWEPT: u8 = 0x40;

/// A part of a record: where it lies in the whole one.
#[derive(Clone, Copy)]
enum Part {
    /// x and z, floats at 0 and 8
    Flat,
    /// y, a float at 4
    Height,
    /// so many bytes from there, as they are
    Bytes(usize, usize),
}
use Part::{Bytes, Flat, Height};

impl Part {
    fn len(self) -> usize {
        match self {
            Flat => 6,
            Height => 3,
            Bytes(_, n) => n,
        }
    }
}

/// Each kind's whole record (its length), and its parts, the ones that
/// change most first: the first seven take one byte to name.
struct Layout {
    whole: usize,
    parts: &'static [Part],
}

const LAYOUTS: [Layout; 7] = [
    // Soldier.write_state: bearing, place, suppression, height, act, doing,
    // ammunition | flags, posture, health, cover, life, sight, what he's
    // busy with, squad, side
    Layout {
        whole: 31,
        parts: &[
            Bytes(12, 2),
            Flat,
            Bytes(22, 1),
            Height,
            Bytes(16, 1),
            Bytes(25, 1),
            Bytes(23, 1),
            Bytes(17, 1),
            Bytes(15, 1),
            Bytes(18, 1),
            Bytes(30, 1),
            Bytes(14, 1),
            Bytes(21, 1),
            Bytes(26, 4),
            Bytes(19, 2),
            Bytes(24, 1),
        ],
    },
    // Vehicle.write_state: bearing, place, height, turret, aim, pitch and
    // roll, health | flags, sight, side, sling
    Layout {
        whole: 34,
        parts: &[
            Bytes(12, 2),
            Flat,
            Height,
            Bytes(14, 2),
            Bytes(28, 6),
            Bytes(24, 4),
            Bytes(16, 1),
            Bytes(17, 1),
            Bytes(18, 1),
            Bytes(19, 1),
            Bytes(20, 4),
        ],
    },
    // Structure.write_state: health, stock, production, capture, men inside,
    // sight, seen | progress, flags, side, capturing side, fire
    Layout {
        whole: 14,
        parts: &STRUCTURE_PARTS,
    },
    // (a town's houses also say how much of them stands)
    Layout {
        whole: 15,
        parts: &TOWN_PARTS,
    },
    // Projectile.write_state: place, height, smoke, flying
    Layout {
        whole: 14,
        parts: &[Flat, Height, Bytes(12, 1), Bytes(13, 1)],
    },
    // Pet.write_state: bearing, place, height, state, speed
    Layout {
        whole: 16,
        parts: &[Bytes(12, 2), Flat, Height, Bytes(14, 1), Bytes(15, 1)],
    },
    // Drone.write_state: bearing, place, height, flags, sight
    Layout {
        whole: 16,
        parts: &[Bytes(12, 2), Flat, Height, Bytes(14, 1), Bytes(15, 1)],
    },
];

const STRUCTURE_PARTS: [Part; 12] = [
    Bytes(0, 2),
    Bytes(6, 2),
    Bytes(11, 1),
    Bytes(4, 1),
    Bytes(12, 1),
    Bytes(9, 1),
    Bytes(10, 1),
    Bytes(2, 1),
    Bytes(8, 1),
    Bytes(3, 1),
    Bytes(5, 1),
    Bytes(13, 1),
];
const TOWN_PARTS: [Part; 13] = [
    Bytes(0, 2),
    Bytes(6, 2),
    Bytes(11, 1),
    Bytes(4, 1),
    Bytes(12, 1),
    Bytes(9, 1),
    Bytes(10, 1),
    Bytes(2, 1),
    Bytes(8, 1),
    Bytes(3, 1),
    Bytes(5, 1),
    Bytes(13, 1),
    Bytes(14, 1),
];

fn layout(kind: u8) -> Option<&'static Layout> {
    LAYOUTS.get(kind as usize)
}

impl Layout {
    /// the mask bit that says it's out of sight
    fn hide(&self) -> u32 {
        1 << self.parts.len()
    }

    /// the mask that names every part
    fn all(&self) -> u32 {
        self.hide() - 1
    }
}

type Wire = [u8; LONGEST];

fn put_step(out: &mut [u8], v: f32) {
    let most = ((1 << 23) - 1) as f32;
    // (a place that isn't a number comes out as 0)
    let q = (v * GRID).round().clamp(-most, most) as i32;
    out[..3].copy_from_slice(&q.to_le_bytes()[..3]);
}

fn get_step(b: &[u8]) -> f32 {
    let q = i32::from_le_bytes([0, b[0], b[1], b[2]]) >> 8;
    q as f32 / GRID
}

fn float_at(b: &[u8], at: usize) -> f32 {
    f32::from_le_bytes([b[at], b[at + 1], b[at + 2], b[at + 3]])
}

/// A whole record's parts, one after another, as they go on the wire.
fn to_wire(l: &Layout, whole: &[u8]) -> Wire {
    let mut w = [0; LONGEST];
    let mut at = 0;
    for &p in l.parts {
        match p {
            Flat => {
                put_step(&mut w[at..], float_at(whole, 0));
                put_step(&mut w[at + 3..], float_at(whole, 8));
            }
            Height => put_step(&mut w[at..], float_at(whole, 4)),
            Bytes(from, n) => w[at..at + n].copy_from_slice(&whole[from..from + n]),
        }
        at += p.len();
    }
    w
}

/// And back: the whole record they make.
fn from_wire(l: &Layout, w: &Wire, out: &mut Vec<u8>) {
    let start = out.len();
    out.resize(start + l.whole, 0);
    let whole = &mut out[start..];
    let mut at = 0;
    for &p in l.parts {
        match p {
            Flat => {
                whole[0..4].copy_from_slice(&get_step(&w[at..]).to_le_bytes());
                whole[8..12].copy_from_slice(&get_step(&w[at + 3..]).to_le_bytes());
            }
            Height => whole[4..8].copy_from_slice(&get_step(&w[at..]).to_le_bytes()),
            Bytes(from, n) => whole[from..from + n].copy_from_slice(&w[at..at + n]),
        }
        at += p.len();
    }
}

/// Which parts differ.
fn changed(l: &Layout, a: &Wire, b: &Wire) -> u32 {
    let mut mask = 0;
    let mut at = 0;
    for (i, p) in l.parts.iter().enumerate() {
        let end = at + p.len();
        if a[at..end] != b[at..end] {
            mask |= 1 << i;
        }
        at = end;
    }
    mask
}

fn put_varint(out: &mut Vec<u8>, mut v: u64) {
    while v >= 0x80 {
        out.push(v as u8 | 0x80);
        v >>= 7;
    }
    out.push(v as u8);
}

fn get_varint(b: &[u8], at: &mut usize) -> Option<u64> {
    let mut v = 0;
    for shift in (0..35).step_by(7) {
        let c = *b.get(*at)?;
        *at += 1;
        v |= u64::from(c & 0x7f) << shift;
        if c & 0x80 == 0 {
            return Some(v);
        }
    }
    None
}

/// The packets being filled.
#[derive(Default)]
struct Packets {
    done: Vec<Vec<u8>>,
    now: Vec<u8>,
    clock: [u8; 4],
    /// the open section's kind and where its count is
    section: Option<(u8, usize)>,
    last: i64,
}

impl Packets {
    fn start(&mut self, time: f32) {
        self.done.clear();
        self.clock = time.to_le_bytes();
        self.open();
    }

    fn open(&mut self) {
        self.now = Vec::with_capacity(PACKET + 2 * LONGEST);
        self.now.extend_from_slice(&self.clock);
        self.section = None;
        self.last = 0;
    }

    fn put(&mut self, l: &Layout, kind: u8, eid: u32, mask: u32, w: &Wire) {
        if self.now.len() > PACKET {
            let full = std::mem::take(&mut self.now);
            self.done.push(full);
            self.open();
        }
        let count = match self.section {
            Some((k, at)) if k == kind && self.now[at] < u8::MAX => at,
            _ => {
                self.now.push(kind);
                self.now.push(0);
                let at = self.now.len() - 1;
                self.section = Some((kind, at));
                at
            }
        };
        self.now[count] += 1;
        let step = i64::from(eid) - self.last;
        self.last = i64::from(eid);
        put_varint(&mut self.now, ((step << 1) ^ (step >> 63)) as u64);
        put_varint(&mut self.now, u64::from(mask));
        let mut at = 0;
        for (i, p) in l.parts.iter().enumerate() {
            let end = at + p.len();
            if mask & (1 << i) != 0 {
                self.now.extend_from_slice(&w[at..end]);
            }
            at = end;
        }
    }
}

/// What one side was last told of one entity.
struct Told {
    kind: u8,
    hidden: bool,
    wire: Wire,
    /// what changed in each of the last snapshots, the latest first
    late: [u32; REPEATS],
    /// the snapshot to send it whole at (RENEW_IN)
    renew: Option<u32>,
    /// the snapshot it was last looked at in
    seen: u32,
}

/// One side's snapshots (or an observer's).
#[derive(Default)]
struct Side {
    snap: u32,
    told: HashMap<u32, Told>,
    /// buildings that have changed: they go out again by themselves, as
    /// they're only looked at when something happens to them
    still: BTreeSet<u32>,
}

impl Side {
    /// This entity as it is now (None: out of this side's sight).
    fn put(&mut self, out: &mut Packets, eid: u32, kind: u8, whole: Option<&[u8]>, swept: bool) {
        let Some(l) = layout(kind) else { return };
        let still = kind == STRUCTURE || kind == TOWN;
        let snap = self.snap;
        let known = self.told.get_mut(&eid).filter(|t| t.kind == kind);
        let (now, t) = match (known, whole) {
            (Some(t), Some(whole)) => {
                let w = to_wire(l, whole);
                let now = if t.hidden {
                    t.late = [0; REPEATS];
                    l.all()
                } else {
                    changed(l, &t.wire, &w)
                };
                t.hidden = false;
                t.wire = w;
                (now, t)
            }
            (Some(t), None) => {
                let now = if t.hidden { 0 } else { l.hide() };
                if !t.hidden {
                    t.late = [0; REPEATS];
                }
                t.hidden = true;
                (now, t)
            }
            (None, whole) => {
                let told = Told {
                    kind,
                    hidden: whole.is_none(),
                    wire: whole.map_or([0; LONGEST], |w| to_wire(l, w)),
                    late: [0; REPEATS],
                    renew: None,
                    seen: snap,
                };
                let first = if whole.is_some() { l.all() } else { l.hide() };
                self.told.insert(eid, told);
                (first, self.told.get_mut(&eid).expect("just put there"))
            }
        };
        t.seen = snap;
        // (a building looked over for the first time: the players had it as
        // it is when they were told of it, so it's said once and left)
        let first_look = swept && still && now == l.all() && !self.still.contains(&eid);
        if still && now != 0 && !first_look {
            self.still.insert(eid);
        }
        let repeat = if first_look { 0 } else { now };
        t.say(out, l, eid, snap, now, repeat);
    }

    /// The buildings nothing happened to this time: what they still owe.
    fn put_still(&mut self, out: &mut Packets) {
        let snap = self.snap;
        for eid in &self.still {
            if let Some(t) = self.told.get_mut(eid).filter(|t| t.seen != snap) {
                if let Some(l) = layout(t.kind) {
                    t.say(out, l, *eid, snap, 0, 0);
                }
            }
        }
    }
}

impl Told {
    /// Sends what changed now, what changed just before, and all of it when
    /// it's due.
    fn say(&mut self, out: &mut Packets, l: &Layout, eid: u32, snap: u32, now: u32, repeat: u32) {
        let mut mask = self.late.iter().fold(now, |m, late| m | late);
        self.late.rotate_right(1);
        self.late[0] = repeat;
        let every = if self.kind == STRUCTURE || self.kind == TOWN {
            REFRESH_STILL
        } else {
            REFRESH
        };
        let due = self.renew.is_some_and(|at| snap >= at);
        if due {
            self.renew = None;
        }
        if due || snap.wrapping_add(eid.wrapping_mul(7)).is_multiple_of(every) {
            mask = if self.hidden { l.hide() } else { l.all() };
        }
        // (a vehicle is always mentioned: a player's copy eases her turret
        // round a step with every word of her)
        if mask != 0 || (self.kind == VEHICLE && !self.hidden) {
            out.put(l, self.kind, eid, mask, &self.wire);
        }
    }
}

/// (host) Writes the snapshots: begin(), men() and others(), then finish().
#[derive(GodotClass)]
#[class(base=RefCounted, init)]
struct SnapshotWriter {
    base: Base<RefCounted>,
    sides: HashMap<i32, Side>,
    view: i32,
    out: Packets,
}

#[godot_api]
impl SnapshotWriter {
    #[constant]
    const REPEATS: i32 = REPEATS as i32;
    #[constant]
    const REFRESH: i32 = REFRESH as i32;
    #[constant]
    const REFRESH_STILL: i32 = REFRESH_STILL as i32;
    #[constant]
    const RENEW_IN: i32 = RENEW_IN as i32;
    #[constant]
    const HIDDEN: i32 = HIDDEN as i32;
    #[constant]
    const SWEPT: i32 = SWEPT as i32;
    #[constant]
    const SOLDIER: i32 = SOLDIER as i32;
    #[constant]
    const VEHICLE: i32 = VEHICLE as i32;
    #[constant]
    const STRUCTURE: i32 = STRUCTURE as i32;
    #[constant]
    const TOWN: i32 = TOWN as i32;
    #[constant]
    const PROJECTILE: i32 = PROJECTILE as i32;
    #[constant]
    const PET: i32 = PET as i32;
    #[constant]
    const DRONE: i32 = DRONE as i32;

    /// The next snapshot for one side (-1: for those who see everything).
    #[func]
    fn begin(&mut self, view: i32, time: f32) {
        self.view = view;
        let side = self.sides.entry(view).or_default();
        side.snap = side.snap.wrapping_add(1);
        self.out.start(time);
    }

    /// The men, from their rows (slots: SoldierBody.slot of each).
    #[func]
    fn men(&mut self, slots: PackedInt32Array) {
        let view = self.view;
        let side = self.sides.entry(view).or_default();
        let out = &mut self.out;
        with_wire_men(slots.as_slice(), |man, whole| {
            let hidden =
                view >= 0 && man.team >= 0 && man.team != view && (man.vis_mask >> view) & 1 == 0;
            let whole = (!hidden).then_some(&whole[..]);
            side.put(out, man.eid as u32, SOLDIER, whole, false);
        });
    }

    /// Everything else: for each its number (u32), its kind (with HIDDEN or
    /// SWEPT), and if it's seen, its write_state.
    #[func]
    fn others(&mut self, records: PackedByteArray) {
        let side = self.sides.entry(self.view).or_default();
        let b = records.as_slice();
        let mut at = 0;
        while let Some(head) = b.get(at..at + 5) {
            let eid = u32::from_le_bytes([head[0], head[1], head[2], head[3]]);
            let kind = head[4] & !(HIDDEN | SWEPT);
            at += 5;
            let Some(l) = layout(kind) else { return };
            let whole = if head[4] & HIDDEN != 0 {
                None
            } else {
                let Some(whole) = b.get(at..at + l.whole) else {
                    return;
                };
                at += l.whole;
                Some(whole)
            };
            side.put(&mut self.out, eid, kind, whole, head[4] & SWEPT != 0);
        }
    }

    /// The packets to send. There's always one: it carries the clock.
    #[func]
    fn finish(&mut self) -> Array<PackedByteArray> {
        if let Some(side) = self.sides.get_mut(&self.view) {
            side.put_still(&mut self.out);
        }
        let mut packets: Array<PackedByteArray> = self
            .out
            .done
            .drain(..)
            .map(|p| PackedByteArray::from(p.as_slice()))
            .collect();
        let last = std::mem::take(&mut self.out.now);
        if packets.is_empty() || last.len() > 4 {
            packets.push(&PackedByteArray::from(last.as_slice()));
        }
        packets
    }

    /// A player has just been told of this one, reliably but maybe late: all
    /// of it goes out again soon.
    #[func]
    fn renew(&mut self, eid: i64) {
        for side in self.sides.values_mut() {
            let at = side.snap.wrapping_add(RENEW_IN);
            if let Some(t) = side.told.get_mut(&(eid as u32)) {
                t.renew = Some(at);
            }
        }
    }

    /// It has left the battle.
    #[func]
    fn forget(&mut self, eid: i64) {
        for side in self.sides.values_mut() {
            side.told.remove(&(eid as u32));
            side.still.remove(&(eid as u32));
        }
    }

    /// Another player looks through this side's eyes now (or nobody does):
    /// everything goes out afresh.
    #[func]
    fn forget_side(&mut self, view: i32) {
        self.sides.remove(&view);
    }
}

/// (a player's copy) Puts whole records together again from what changed.
#[derive(GodotClass)]
#[class(base=RefCounted, init)]
struct SnapshotReader {
    base: Base<RefCounted>,
    known: HashMap<u32, (u8, Wire)>,
    records: Vec<u8>,
    /// the men who only moved, turned or took fire (take)
    stirred: Vec<i32>,
    places: Vec<Vector3>,
    bearings: Vec<f64>,
    fire: Vec<u8>,
}

/// A man's parts that change by themselves most of the time: bearing, place,
/// suppression and height (LAYOUTS)
const STIRS: u32 = 0b1111;

#[godot_api]
impl SnapshotReader {
    /// The host told us of this one, and how it is (its write_state).
    #[func]
    fn know(&mut self, eid: i64, kind: i32, state: PackedByteArray) {
        let kind = kind as u8;
        if let Some(l) = layout(kind).filter(|l| l.whole == state.len()) {
            self.known
                .insert(eid as u32, (kind, to_wire(l, state.as_slice())));
        }
    }

    /// It's gone.
    #[func]
    fn forget(&mut self, eid: i64) {
        self.known.remove(&(eid as u32));
    }

    /// The whole record as we have it (empty: never heard of it).
    #[func]
    fn state(&self, eid: i64) -> PackedByteArray {
        let mut out = Vec::new();
        if let Some((kind, w)) = self.known.get(&(eid as u32)) {
            if let Some(l) = layout(*kind) {
                from_wire(l, w, &mut out);
            }
        }
        PackedByteArray::from(out.as_slice())
    }

    /// Takes a packet: for each entity in it that we know, its number, where
    /// in records() its whole record starts and how long it is (0: out of
    /// our sight now). Men who only moved, turned or came under fire, which
    /// is most of them, are in stirred() instead. A packet that makes no
    /// sense is read as far as it does.
    #[func]
    fn take(&mut self, data: PackedByteArray) -> PackedInt32Array {
        self.records.clear();
        self.stirred.clear();
        self.places.clear();
        self.bearings.clear();
        self.fire.clear();
        let mut out = Vec::new();
        let _ = self.read(data.as_slice(), &mut out);
        PackedInt32Array::from(out.as_slice())
    }

    #[func]
    fn records(&self) -> PackedByteArray {
        PackedByteArray::from(self.records.as_slice())
    }

    /// The men in the packet of whom nothing else is new, by number, and for
    /// each, in the same order, where he is, which way he faces (as
    /// Entity.get_ang reads it) and his suppression.
    #[func]
    fn stirred(&self) -> PackedInt32Array {
        PackedInt32Array::from(self.stirred.as_slice())
    }
    #[func]
    fn places(&self) -> PackedVector3Array {
        PackedVector3Array::from(self.places.as_slice())
    }
    #[func]
    fn bearings(&self) -> PackedFloat64Array {
        PackedFloat64Array::from(self.bearings.as_slice())
    }
    #[func]
    fn fire(&self) -> PackedByteArray {
        PackedByteArray::from(self.fire.as_slice())
    }
}

impl SnapshotReader {
    fn read(&mut self, b: &[u8], out: &mut Vec<i32>) -> Option<()> {
        let mut at = 4;
        let mut last = 0i64;
        while at < b.len() {
            let kind = b[at];
            let l = layout(kind)?;
            let count = *b.get(at + 1)?;
            at += 2;
            for _ in 0..count {
                let step = get_varint(b, &mut at)?;
                last += (step >> 1) as i64 ^ -((step & 1) as i64);
                let eid = u32::try_from(last).ok()?;
                let mask = u32::try_from(get_varint(b, &mut at)?).ok()?;
                if mask > l.hide() {
                    return None;
                }
                let sent = (l.parts.iter().enumerate())
                    .filter(|(i, _)| mask & (1 << i) != 0)
                    .map(|(_, p)| p.len())
                    .sum::<usize>();
                let mut from = at;
                at += sent;
                let news = b.get(..at)?;
                let Some((_, w)) = self.known.get_mut(&eid).filter(|(k, _)| *k == kind) else {
                    continue;
                };
                if mask == l.hide() {
                    out.extend_from_slice(&[eid as i32, 0, 0]);
                    continue;
                }
                let mut to = 0;
                for (i, p) in l.parts.iter().enumerate() {
                    if mask & (1 << i) != 0 {
                        w[to..to + p.len()].copy_from_slice(&news[from..from + p.len()]);
                        from += p.len();
                    }
                    to += p.len();
                }
                if kind == SOLDIER && mask & !STIRS == 0 {
                    // (as LAYOUTS has them: bearing 0, x 2, z 5, suppression 8, y 9)
                    self.stirred.push(eid as i32);
                    let (x, y, z) = (get_step(&w[2..]), get_step(&w[9..]), get_step(&w[5..]));
                    self.places.push(Vector3::new(x, y, z));
                    let bearing = f64::from(u16::from_le_bytes([w[0], w[1]]));
                    self.bearings
                        .push(bearing / 65535.0 * std::f64::consts::TAU);
                    self.fire.push(w[8]);
                    continue;
                }
                out.extend_from_slice(&[eid as i32, self.records.len() as i32, l.whole as i32]);
                from_wire(l, w, &mut self.records);
            }
        }
        Some(())
    }
}
