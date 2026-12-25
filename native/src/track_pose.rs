use godot::prelude::*;

/// Floats an instance takes in the MultiMesh's buffer: its transform as three
/// rows of four, then its colour.
const STRIDE: usize = 16;

/// Where every shoe of a tank's track lies, in one call: the sums of
/// track_belt.gd's `_point` and `_shoe_between`, which lay 64 to 84 shoes a
/// belt every frame a tank moves near the camera. `set_run` takes what never
/// changes about a belt, `pose` how far round it has run and how far each road
/// wheel has risen, and gives the whole buffer its MultiMesh draws from.
#[derive(GodotClass)]
#[class(base=RefCounted, init)]
pub struct TrackPose {
    base: Base<RefCounted>,
    // the outline as the Curve2D baked it, and how far along it each point is
    points: Vec<Vector2>,
    along: Vec<f32>,
    // the wheels' places nose to tail: the road wheels, then the idler and sprocket
    wheels: Vec<f64>,
    // the free spans of the return run, each as its two ends, nose first
    spans: Vec<Vector2>,
    rests_on_wheels: bool,
    pitch: f64,
    // the buffer, its shoes' colours already in place
    buffer: Vec<f32>,
}

fn smoothstep(from: f64, to: f64, x: f64) -> f64 {
    let s = ((x - from) / (to - from)).clamp(0.0, 1.0);
    s * s * (3.0 - 2.0 * s)
}

/// How a hanging run dips, 0 at its ends and 1 in the middle.
fn dip(fraction: f64) -> f64 {
    (std::f64::consts::PI * fraction).sin().powi(2)
}

impl TrackPose {
    fn length(&self) -> f64 {
        self.along.last().copied().unwrap_or(0.0) as f64
    }

    /// Curve2D.sample_baked: between the two baked points either side.
    fn sample(&self, offset: f64) -> (f64, f64) {
        let offset = offset as f32;
        let last = self.points.len() - 1;
        let i = self.along.partition_point(|&d| d <= offset).clamp(1, last);
        let (a, b) = (self.points[i - 1], self.points[i]);
        let span = self.along[i] - self.along[i - 1];
        let k = if span > 0.0 {
            ((offset - self.along[i - 1]) / span).clamp(0.0, 1.0)
        } else {
            0.0
        };
        (
            (a.x + (b.x - a.x) * k) as f64,
            (a.y + (b.y - a.y) * k) as f64,
        )
    }

    fn point(&self, offset: f64, travel: &[f32]) -> (f64, f64) {
        let (x, y) = self.sample(offset.rem_euclid(self.length()));
        let n = self.wheels.len();
        let road = n - 2;
        let mut lift = 0.0;
        let mut sag = 0.0;
        for (i, &rise) in travel.iter().enumerate().take(road) {
            let prev = if i == 0 { n - 2 } else { i - 1 };
            let next = if i == road - 1 { n - 1 } else { i + 1 };
            let z = self.wheels[i];
            let (before, after) = (self.wheels[prev], self.wheels[next]);
            if x < before || x > after {
                continue;
            }
            if self.rests_on_wheels && x >= z && next == i + 1 && next < road {
                let span = after - z;
                sag = 0.035 * span * dip((x - z) / span);
            }
            let edge = if x < z { before } else { after };
            lift += rise as f64 * (1.0 - ((x - z) / (edge - z)).abs());
        }
        for ends in self.spans.chunks_exact(2) {
            let (ax, ay) = (ends[0].x as f64, ends[0].y as f64);
            let (bx, by) = (ends[1].x as f64, ends[1].y as f64);
            if x > ax && x < bx {
                let fraction = (x - ax) / (bx - ax);
                if (y - (ay + (by - ay) * fraction)).abs() < 0.01 {
                    sag = 0.02 * (bx - ax) * dip(fraction);
                    break;
                }
            }
        }
        let top = smoothstep(0.18, 0.60, y);
        let upper = if self.rests_on_wheels {
            lift - sag
        } else {
            -sag
        };
        (x, y + lift + (upper - lift) * top)
    }
}

#[godot_api]
impl TrackPose {
    /// A belt's fixed shape: its outline's baked points, its wheels' places,
    /// its free spans, whether its return run rests on the wheels, the shoes'
    /// pitch and each shoe's colour. False if they make no belt.
    #[func]
    fn set_run(
        &mut self,
        baked: PackedVector2Array,
        centers: PackedVector3Array,
        spans: PackedVector2Array,
        rests_on_wheels: bool,
        pitch: f64,
        colors: PackedColorArray,
    ) -> bool {
        self.points = baked.to_vec();
        self.along.clear();
        let mut far = 0.0_f32;
        for (i, p) in self.points.iter().enumerate() {
            if i > 0 {
                far += self.points[i - 1].distance_to(*p);
            }
            self.along.push(far);
        }
        self.wheels = centers.as_slice().iter().map(|c| c.z as f64).collect();
        self.spans = spans.to_vec();
        self.rests_on_wheels = rests_on_wheels;
        self.pitch = pitch;
        self.buffer = vec![0.0; colors.len() * STRIDE];
        for (shoe, c) in self.buffer.chunks_exact_mut(STRIDE).zip(colors.as_slice()) {
            shoe[0] = 1.0;
            shoe[12..].copy_from_slice(&[c.r, c.g, c.b, c.a]);
        }
        let whole = self.points.len() >= 2 && far > 0.0 && self.wheels.len() >= 3;
        if !whole {
            self.buffer.clear();
        }
        whole
    }

    /// The belt's buffer with its first shoe `phase` metres round the outline
    /// and each wheel risen by its `travel`.
    #[func]
    fn pose(&mut self, phase: f64, travel: PackedFloat32Array) -> PackedFloat32Array {
        if travel.len() != self.wheels.len() || self.buffer.is_empty() {
            godot_error!("TrackPose.pose: no belt set, or not one travel a wheel");
            return PackedFloat32Array::new();
        }
        let travel = travel.as_slice();
        let mut buffer = std::mem::take(&mut self.buffer);
        let mut a = self.point(phase, travel);
        for (i, shoe) in buffer.chunks_exact_mut(STRIDE).enumerate() {
            let b = self.point(phase + (i + 1) as f64 * self.pitch, travel);
            // (the turn about X that lays the shoe from a to b)
            let (run, fall) = (b.0 - a.0, a.1 - b.1);
            let long = run.hypot(fall);
            let (cos, sin) = if long > 0.0 {
                ((run / long) as f32, (fall / long) as f32)
            } else {
                (1.0, 0.0)
            };
            shoe[5] = cos;
            shoe[6] = -sin;
            shoe[7] = ((a.1 + b.1) * 0.5) as f32;
            shoe[9] = sin;
            shoe[10] = cos;
            shoe[11] = ((a.0 + b.0) * 0.5) as f32;
            a = b;
        }
        self.buffer = buffer;
        PackedFloat32Array::from(self.buffer.as_slice())
    }
}
