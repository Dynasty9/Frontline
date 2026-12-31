"""Models the gloves the commander wears in the first-person view, and paints them.

    python tools/weapons/gloves.py --kind tactical --out build/gloves [--size 4096] [--cell 0.0008]

A glove is a solid worked out from distances (how far any point is from the
hand's surface): fingers of tapered capsules run together with the palm, then
panels, seams, folds and guards raised from it or sunk into it. The mesh is cut
from that at a coarse setting. The pictures are read straight from the solid
at every texel, so a stitch 0.6 mm across is as sharp as the picture allows.

Everything is measured in the hand's own frame, in metres, lying flat with its
palm down: `u` along the fingers from the wrist, `v` up out of the back of the
hand, `w` toward the thumb of a right hand. The left hand is its mirror image,
made in the game.

Needs Blender's Python module (`pip install bpy`), numpy and scikit-image.
"""
import argparse
import json
import math
import multiprocessing
import os
import time

import numpy as np

# ------------------------------------------------------------------ the hand
# Each finger: where its knuckle is, how it spreads, the lengths of its three
# bones and its thickness (radius) at the knuckle, the two joints and the tip.
FINGERS = {
    "Index": ((0.096, -0.019, 0.044), 0.15, (0.043, 0.026, 0.0205), (0.0118, 0.0106, 0.0097, 0.0086)),
    "Middle": ((0.101, -0.018, 0.0205), 0.06, (0.047, 0.029, 0.0215), (0.0120, 0.0108, 0.0099, 0.0088)),
    "Ring": ((0.095, -0.020, -0.0025), -0.03, (0.043, 0.027, 0.0210), (0.0114, 0.0102, 0.0094, 0.0084)),
    "Pinky": ((0.083, -0.0245, -0.0235), -0.13, (0.034, 0.021, 0.0180), (0.0104, 0.0092, 0.0084, 0.0075)),
}
DROP = (0.12, 0.24, 0.34)  # how far each bone of a finger points down, lying at rest
THUMB = [(0.018, -0.022, 0.026), (0.050, -0.040, 0.052), (0.0755, -0.0565, 0.0705), (0.0945, -0.0675, 0.0850)]
THUMB_R = (0.0170, 0.0142, 0.0122, 0.0100)
NAMES = ["Index", "Middle", "Ring", "Pinky", "Thumb"]
CUFF = -0.060  # where the glove ends, back along the forearm


def unit(a):
    a = np.asarray(a, dtype=np.float64)
    return a / np.linalg.norm(a)


def chains():
    """The joints of every finger (4 points), and the way its back faces."""
    out = {}
    for name, (knuckle, spread, lengths, radii) in FINGERS.items():
        at = np.array(knuckle, dtype=np.float64)
        points = [at]
        for drop, length in zip(DROP, lengths):
            at = at + unit((1.0, -drop, spread)) * length
            points.append(at)
        out[name] = (np.array(points), radii, unit((0.0, 1.0, {"Index": 0.12, "Pinky": -0.22, "Ring": -0.08}.get(name, 0.0))))
    # (the thumb's back faces out to the side and up: it closes across the palm)
    out["Thumb"] = (np.array(THUMB), THUMB_R, unit((-0.25, 0.62, 0.74)))
    return out


CHAINS = chains()
OFF = {name: i * 10.0 for i, name in enumerate(NAMES)}


# ------------------------------------------------------------------ numbers
_rng = np.random.default_rng(7)
_PERM = np.concatenate([_rng.permutation(256)] * 3).astype(np.int32)
_GRAD = _rng.normal(size=(256, 3)).astype(np.float32)
_GRAD /= np.linalg.norm(_GRAD, axis=1, keepdims=True)


def noise(p):
    """Smooth noise, about -0.6 to 0.6, one bump to the unit."""
    i = np.floor(p).astype(np.int32)
    f = (p - i).astype(np.float32)
    i &= 255
    s = f * f * f * (f * (f * 6.0 - 15.0) + 10.0)
    out = 0.0
    for a in (0, 1):
        wa = s[:, 0] if a else 1.0 - s[:, 0]
        for b in (0, 1):
            wb = s[:, 1] if b else 1.0 - s[:, 1]
            for c in (0, 1):
                wc = s[:, 2] if c else 1.0 - s[:, 2]
                h = _PERM[_PERM[_PERM[i[:, 0] + a] + i[:, 1] + b] + i[:, 2] + c]
                g = _GRAD[h]
                out = out + wa * wb * wc * (g[:, 0] * (f[:, 0] - a) + g[:, 1] * (f[:, 1] - b) + g[:, 2] * (f[:, 2] - c))
    return out


def fbm(p, octaves=3):
    out, size = 0.0, 1.0
    for k in range(octaves):
        out = out + noise(p * (2.03 ** k) + 17.3 * k) * size
        size *= 0.5
    return out


def cells(p):
    """How far to the nearest and second nearest of scattered points: leather's grain."""
    i = np.floor(p).astype(np.int32)
    f = p - i
    a = np.full(len(p), 9.0, dtype=np.float32)
    b = a.copy()
    for x in (-1, 0, 1):
        for y in (-1, 0, 1):
            for z in (-1, 0, 1):
                h = _PERM[_PERM[_PERM[(i[:, 0] + x) & 255] + ((i[:, 1] + y) & 255)] + ((i[:, 2] + z) & 255)]
                q = _GRAD[h] * 0.45 + 0.5
                d = (f[:, 0] - x - q[:, 0]) ** 2 + (f[:, 1] - y - q[:, 1]) ** 2 + (f[:, 2] - z - q[:, 2]) ** 2
                near = d < a
                b = np.where(near, a, np.minimum(b, d))
                a = np.where(near, d, a)
    return np.sqrt(a), np.sqrt(b)


def step(a, b, x):
    t = np.clip((x - a) / (b - a), 0.0, 1.0)
    return t * t * (3.0 - 2.0 * t)


def bump(x, width):
    """1 at 0, smoothly to 0 at `width` either side."""
    t = np.clip(1.0 - np.abs(x) / width, 0.0, 1.0)
    return t * t * (3.0 - 2.0 * t)


def smin(a, b, k):
    h = np.clip(0.5 + 0.5 * (b - a) / k, 0.0, 1.0)
    return b + (a - b) * h - k * h * (1.0 - h)


def cone(p, a, b, ra, rb):
    """A capsule tapering from ra at a to rb at b: the distance, and how far along (0 to 1)."""
    ab = b - a
    t = np.clip(((p - a) @ ab) / (ab @ ab), 0.0, 1.0)
    q = p - a - t[:, None] * ab
    return np.sqrt((q * q).sum(1)) - (ra + (rb - ra) * t), t


def blob(p, middle, size, turn=None):
    q = p - np.array(middle)
    if turn is not None:
        q = q @ turn
    q = q / np.array(size)
    k = np.sqrt((q * q).sum(1))
    return (k - 1.0) * min(size)


def round_box(x, y, hx, hy, r):
    """Signed distance to a rectangle with round corners, in the flat."""
    qx = np.abs(x) - hx + r
    qy = np.abs(y) - hy + r
    return np.minimum(np.maximum(qx, qy), 0.0) + np.sqrt(np.maximum(qx, 0) ** 2 + np.maximum(qy, 0) ** 2) - r


def line(x, y, points):
    """How far (x, y) is from a run of straight lines, how far along it, and which side."""
    best = np.full(len(x), 9.0, dtype=np.float32)
    along = np.zeros(len(x), dtype=np.float32)
    side = np.zeros(len(x), dtype=np.float32)
    gone = 0.0
    for (ax, ay), (bx, by) in zip(points[:-1], points[1:]):
        dx, dy = bx - ax, by - ay
        length = math.hypot(dx, dy)
        t = np.clip(((x - ax) * dx + (y - ay) * dy) / length ** 2, 0.0, 1.0)
        ex, ey = x - ax - t * dx, y - ay - t * dy
        d = np.sqrt(ex * ex + ey * ey)
        near = d < best
        best = np.where(near, d, best)
        along = np.where(near, gone + t * length, along)
        side = np.where(near, np.sign(dx * ey - dy * ex), side)
        gone += length
    return best, along, side


def curve(points, steps=8):
    """A smooth run through `points` (Catmull-Rom), as short straight lines."""
    p = [points[0]] + list(points) + [points[-1]]
    out = []
    for i in range(1, len(p) - 2):
        for k in range(steps):
            t = k / steps
            out.append(tuple(0.5 * (2 * p[i][c] + (p[i + 1][c] - p[i - 1][c]) * t
                + (2 * p[i - 1][c] - 5 * p[i][c] + 4 * p[i + 1][c] - p[i + 2][c]) * t * t
                + (3 * p[i][c] - p[i - 1][c] - 3 * p[i + 1][c] + p[i + 2][c]) * t ** 3) for c in (0, 1)))
    return out + [points[-1]]


# ------------------------------------------------------------------ the shape
FABRIC, LEATHER, RUBBER, THREAD, WEBBING = range(5)


def bare(p):
    """The hand in its glove with nothing sewn on: the distance, which finger a
    point is nearest, how far along that finger, and round it (0 at its back)."""
    # the palm: its four long bones run together, with the heel of the thumb,
    # the heel of the little finger, and the wrist
    palm = None
    roots = [(0.004, -0.004, 0.018), (0.002, -0.002, 0.006), (0.002, -0.003, -0.007), (0.004, -0.007, -0.018)]
    for name, root in zip(NAMES[:4], roots):
        points, radii, _ = CHAINS[name]
        d, _ = cone(p, np.array(root), points[0] - np.array((0.004, 0.0005, 0.0)), 0.0168, radii[0] * 1.09)
        palm = d if palm is None else smin(palm, d, 0.011)
    lean = np.array([[0.86, 0.10, 0.50], [-0.28, 0.92, 0.28], [-0.43, -0.38, 0.82]])
    palm = smin(palm, blob(p, (0.036, -0.030, 0.027), (0.031, 0.0155, 0.0165), lean), 0.012)
    palm = smin(palm, blob(p, (0.034, -0.026, -0.021), (0.036, 0.0150, 0.0125)), 0.012)
    palm = smin(palm, blob(p, (0.050, -0.020, 0.004), (0.040, 0.0135, 0.026)), 0.012)
    # the wrist, wider than it is thick, into the cuff
    squash = np.array((1.0, 1.32, 1.0))
    q = p * squash
    d, _ = cone(q, np.array((-0.10, -0.004, 0.0)), np.array((0.004, -0.0085, 0.0)), 0.0385, 0.0300)
    palm = smin(palm, d / 1.2, 0.014)
    best = np.full(len(p), 9.0, dtype=np.float32)
    which = np.zeros(len(p), dtype=np.int8)
    s = np.zeros(len(p), dtype=np.float32)
    angle = np.zeros(len(p), dtype=np.float32)
    radius = np.full(len(p), 0.01, dtype=np.float32)
    fingers = None
    for k, name in enumerate(NAMES):
        points, radii, up = CHAINS[name]
        whole = None
        near = np.full(len(p), 9.0, dtype=np.float32)
        along = np.zeros(len(p), dtype=np.float32)
        gone = 0.0
        ang = np.zeros(len(p), dtype=np.float32)
        rad = np.zeros(len(p), dtype=np.float32)
        for j in range(3):
            a, b = points[j], points[j + 1]
            d, t = cone(p, a, b, radii[j], radii[j + 1])
            # fuller between the joints, and flat rather than round toward the tip
            d = d - 0.0007 * np.sin(t * math.pi)
            axis = b - a
            length = np.linalg.norm(axis)
            axis = axis / length
            back = up - (up @ axis) * axis
            back /= np.linalg.norm(back)
            across = np.cross(axis, back)
            r = p - a
            y, x = r @ back, r @ across
            if j == 2:
                d = np.maximum(d, -9.0) + 0.0012 * step(0.3, 1.0, t) * step(0.0, 0.006, np.abs(y)) * np.where(y > 0, 1.2, 0.6)
            whole = d if whole is None else smin(whole, d, 0.003)
            take = d < near
            near = np.where(take, d, near)
            raw = (r @ axis)
            along = np.where(take, gone + (np.clip(raw, 0, None) if j == 2 else np.clip(raw, 0 if j else -0.03, length)), along)
            ang = np.where(take, np.arctan2(x, y), ang)
            rad = np.where(take, radii[j] + (radii[j + 1] - radii[j]) * t, rad)
            gone += length
        take = whole < best
        best = np.where(take, whole, best)
        which = np.where(take, k, which)
        s = np.where(take, along, s)
        angle = np.where(take, ang, angle)
        radius = np.where(take, rad, radius)
        if name == "Thumb":
            thumb = whole
        else:
            fingers = whole if fingers is None else np.minimum(fingers, whole)
    d = smin(palm, fingers, 0.0062)
    d = smin(d, thumb, 0.0125)
    # the web of skin between thumb and first finger
    d = np.maximum(d, (CUFF - p[:, 0]))
    return d, palm, which, s, angle, radius


def seam(away, along, welt=0.0004, sink=0.0006, wide=0.0009, pitch=0.0029, out=0.0017):
    """A sewn seam: the join sunk, the edge beside it stood up, and a row of
    stitches. What it raises, and where there's thread (0 to 1)."""
    raise_ = -sink * bump(away, wide) + welt * bump(away - out, 0.0022)
    phase = (along / pitch) % 1.0 - 0.5
    lies = np.clip(1.0 - (phase / 0.36) ** 2, 0.0, 1.0)
    thread = np.sqrt(lies) * np.sqrt(np.clip(1.0 - ((away - out) / 0.00042) ** 2, 0.0, 1.0))
    # each stitch pulls the cloth down at its ends
    raise_ = raise_ - 0.00022 * bump(np.abs(phase) - 0.5, 0.18) * bump(away - out, 0.0011)
    return raise_ + thread * 0.00034, thread


BACK_SEAMS = [
    curve([(-0.004, 0.020), (0.030, 0.021), (0.062, 0.028), (0.080, 0.0335)]),
    curve([(-0.004, -0.018), (0.030, -0.015), (0.062, -0.013), (0.078, -0.0125)]),
]
PALM_PATCH = curve([(0.082, 0.047), (0.072, 0.034), (0.052, 0.018), (0.030, 0.006), (0.010, 0.002), (0.006, -0.012),
    (0.012, -0.026), (0.040, -0.031), (0.068, -0.030), (0.080, -0.028)])
SADDLE = curve([(0.006, 0.030), (0.030, 0.038), (0.050, 0.048), (0.066, 0.050), (0.078, 0.049)])


def glove(p, kind, fine=True):
    """The whole glove: its distance, and (when `fine`) what each point of it is made of."""
    d, palm, which, s, angle, radius = bare(p)
    u, v, w = p[:, 0], p[:, 1], p[:, 2]
    n = len(p)
    tactical = kind == "tactical"
    on_finger = step(-0.0005, 0.003, palm)  # (0 on the palm, 1 clear of it)
    # which way is up: the hand's own back against its palm, about the line of
    # the bones, which falls away toward the knuckles
    middle_v = -0.004 - 0.165 * np.clip(u, -0.06, 0.12)
    dorsal = v - middle_v
    is_back = step(-0.002, 0.002, dorsal)
    round_ = angle * radius
    thumb = which == 4
    h = np.zeros(n, dtype=np.float32)
    thread = np.zeros(n, dtype=np.float32)
    mat = np.full(n, LEATHER, dtype=np.int8)
    lengths = np.array([sum(np.linalg.norm(np.diff(CHAINS[k][0], axis=0), axis=1)) for k in NAMES])[which]
    j1 = np.array([np.linalg.norm(CHAINS[k][0][1] - CHAINS[k][0][0]) for k in NAMES])[which]
    j2 = np.array([np.linalg.norm(CHAINS[k][0][2] - CHAINS[k][0][0]) for k in NAMES])[which]
    clear = on_finger * np.where(thumb, step(0.030, 0.042, s), 1.0)

    # ---- fingers: a stretch panel along the back, leather round the rest
    edge = np.where(thumb, 1.15, 1.32)
    past = lengths - s  # (how far from the end)
    panel = (np.abs(angle) < edge) & (past > 0.004)
    soft = clear > 0.5
    if tactical:
        mat = np.where(soft & panel, FABRIC, mat)
        mat = np.where(~soft & (is_back > 0.5), FABRIC, mat)
    side_away = (np.abs(angle) - edge) * radius
    if fine:
        r, t = seam(side_away, s + (angle > 0) * 0.0013)
        keep = clear * step(0.003, 0.006, past)
        h += r * keep
        thread = np.maximum(thread, t * keep)
        # the cap over the fingertip
        r, t = seam(-(past - 0.0045), round_ + 1.0)
        keep = clear * (np.abs(angle) < edge)
        h += r * keep
        thread = np.maximum(thread, t * keep)
    # the joints: ribs across the back that open as the finger bends, and the
    # folds it closes on underneath
    wander = noise(np.stack([u * 220, v * 220, w * 220], 1)) if fine else 0.0
    for at, wide, deep in ((j1, 0.0085, 1.0), (j2, 0.0062, 0.8)):
        x = s - at
        over = bump(x, wide) ** 0.6 * step(1.12, 0.8, np.abs(angle)) * clear
        if fine:
            h += over * 0.00042 * deep * np.cos(x * math.tau / 0.0027 + wander * 0.5)
        under = step(1.25, 1.9, np.abs(angle)) * clear
        fold = 0.0
        for off, much in ((0.0, 1.0), (-0.0032, 0.55), (0.0034, 0.45)):
            y = x - off - 0.0011 * wander - 0.0012 * np.cos(angle * 2.0)
            fold = fold - much * bump(y, 0.0013) + 0.35 * much * bump(np.abs(y) - 0.0021, 0.0016)
        h += under * 0.0009 * deep * fold * (1.0 if fine else 0.6)
    # ---- the back of the hand
    if fine:
        for k, run in enumerate(BACK_SEAMS):
            away, along, side = line(u, w, run)
            r, t = seam(away * side * (1 if k else -1), along)
            keep = is_back * (1.0 - on_finger) * step(-0.004, 0.0, u) * step(0.080, 0.076, u)
            h += r * keep
            thread = np.maximum(thread, t * keep)
    # ---- the palm: a second layer of leather sewn on where it wears
    if True:
        away, along, side = line(u, w, PALM_PATCH + [PALM_PATCH[0]])
        inside = side * away  # (positive within)
        keep = (1.0 - is_back) * step(0.002, -0.001, palm - d - 0.0005) * step(0.0, 0.004, -(v - middle_v) - 0.004)
        h += 0.0008 * step(-0.0006, 0.0006, inside) * keep
        if fine:
            r, t = seam(inside, along, welt=0.0, sink=0.0004, out=0.0020)
            h += r * keep
            thread = np.maximum(thread, t * keep)
        patch = (inside > 0) & (keep > 0.5)
    # the lines a palm folds on
    if fine:
        for run, deep in ((curve([(0.078, 0.030), (0.064, 0.010), (0.062, -0.012), (0.070, -0.030)]), 0.8),
                (curve([(0.070, 0.040), (0.050, 0.020), (0.030, 0.008), (0.008, 0.006)]), 1.0)):
            away, along, side = line(u + 0.0016 * wander, w, run)
            h -= 0.0007 * deep * bump(away, 0.0016) * (1.0 - is_back) * (1.0 - on_finger)

    # ---- hard guards moulded over the knuckles and along the fingers
    rubber = np.zeros(n, dtype=np.float32)
    if tactical:
        arc = [(0.0935, 0.0565), (0.0975, 0.044), (0.1015, 0.0205), (0.0955, -0.0030), (0.0835, -0.0245), (0.0785, -0.0335)]
        away, along, side = line(u, w, curve(arc))
        across = away * side
        # (narrower between the knuckles than over them)
        near = np.min([np.abs(w - k) for k in (0.044, 0.0205, -0.003, -0.0245)], axis=0)
        half = 0.0105 - 0.0032 * step(0.004, 0.0115, near)
        ends = np.maximum(w - 0.0545, -0.0325 - w)
        shape = np.maximum(away - half, ends + 0.0)
        up = step(0.004, 0.009, dorsal) 
        plate = step(0.0006, -0.0010, shape) * up
        dome = step(0.0115, 0.0, near)
        rise = plate * (0.0017 + 0.0021 * dome * step(0.0, -0.007, shape))
        if fine:
            # a rib over each knuckle, and a line cut round the edge
            rise -= plate * 0.0005 * bump(shape + 0.0026, 0.0007)
            rise -= plate * 0.0008 * bump(across, 0.0009) * dome * step(0.008, 0.005, near)
            for off in (-0.0032, 0.0032):
                rise -= plate * 0.0006 * bump(across - off, 0.0007) * step(0.007, 0.004, near)
        h = h * (1.0 - plate) + rise
        rubber = np.maximum(rubber, plate)
        for lo, half_w, tall in ((0.0165, 0.0058, 0.0015), (None, 0.0048, 0.0012)):
            if lo is not None:
                a, b = np.full(n, lo), j1 - 0.0085
            else:
                a, b = j1 + 0.0080, j2 - 0.0055
            skip = thumb & (lo is not None)
            a = np.where(thumb, j1 + 0.0085, a)
            b = np.where(thumb, j2 - 0.0070, b)
            shape = round_box(s - (a + b) * 0.5, round_, (b - a) * 0.5, half_w, 0.0028)
            plate = step(0.0003, -0.0009, shape) * clear * (np.abs(angle) < 1.3) * ~skip
            rise = plate * tall * (1.0 + 0.25 * step(0.0, -0.004, shape))
            if fine:
                for off in (-0.25, 0.25):
                    rise -= plate * 0.0006 * bump(s - (a + b) * 0.5 - off * (b - a), 0.0008) * step(-0.0010, -0.0018, shape)
            h = h * (1.0 - plate) + rise
            rubber = np.maximum(rubber, plate)
        mat = np.where(rubber > 0.5, RUBBER, mat)

    # ---- the cuff: gathered, a strap round it and a rolled hem
    cuff = step(0.004, -0.004, u)
    around = np.arctan2(w, (v - middle_v) * 1.3) * 0.031
    if tactical:
        strap = round_box(u + 0.0215, around + 0.004, 0.0125, 0.060, 0.003)
        on = step(0.0002, -0.0007, strap)
        h = h * (1.0 - on) + on * 0.0019
        mat = np.where(on > 0.5, WEBBING, mat)
        # the tab it's pulled by, at the back
        tab = round_box(u + 0.0215, around - 0.012, 0.0100, 0.0125, 0.003)
        lies = step(0.0002, -0.0007, tab)
        h += lies * 0.0013
        if fine:
            for off in (-0.006, -0.003, 0.0, 0.003, 0.006):
                h -= lies * 0.0005 * bump(around - 0.012 - off, 0.0006) * step(-0.0015, -0.0022, tab)
            r, t = seam(-strap, around + 1.0, welt=0.0, sink=0.0, out=0.0019)
            h += r * on * (1.0 - lies)
            thread = np.maximum(thread, t * on * (1.0 - lies))
        mat = np.where(lies > 0.5, RUBBER, mat)
        rubber = np.maximum(rubber, lies)
        mat = np.where((on < 0.5) & (u < -0.002), FABRIC, mat)
        calm = np.maximum(on, rubber)
    else:
        # a band of gathered leather over elastic at the back of the wrist
        gather = bump(u + 0.004, 0.017) * is_back
        h -= 0.0012 * gather
        if fine:
            h += gather * 0.0006 * np.cos(around * math.tau / 0.0042 + 2.0 * wander)
            for at in (-0.013, 0.004):
                r, t = seam(u - at, around + 1.0, out=0.0)
                h += r * is_back
                thread = np.maximum(thread, t * is_back)
        calm = np.zeros(n, dtype=np.float32)
    h += 0.0011 * bump(u - CUFF - 0.004, 0.0045)
    if fine:
        r, t = seam(u - CUFF - 0.0095, around + 1.0, out=0.0)
        h += r
        thread = np.maximum(thread, t)

    # ---- the way it all hangs: slack that has to go somewhere
    calm = np.maximum(calm, rubber)
    q = np.stack([u, v, w], 1)
    slack = fbm(q * np.array((95.0, 60.0, 60.0)) + 5.0, 2)
    h += (1.0 - calm) * 0.0009 * slack
    creases = np.exp(-(noise(q * np.array((95.0, 38.0, 42.0))) / 0.085) ** 2) * np.clip(0.15 + 2.2 * noise(q * 55.0 + 41.0), 0.0, 1.0)
    where = np.clip(0.30 + cuff * 0.6 + step(0.010, 0.0, np.abs(palm - thumb_gap(p))) * 0.3, 0.0, 1.0)
    h += (1.0 - calm) * where * 0.0009 * (0.12 - creases) * (0.7 if tactical else 1.25)
    if not fine:
        return d - h
    patch = patch & (mat == LEATHER)
    mat = np.where(thread > 0.25, THREAD, mat)
    return d - h, mat, thread, patch, rubber


def thumb_gap(p):
    points, radii, _ = CHAINS["Thumb"]
    return cone(p, points[0], points[1], radii[0], radii[1])[0]


def grain(p, normal, mat, patch, kind):
    """What each stuff is like up close: how far its surface stands (m)."""
    out = np.zeros(len(p), dtype=np.float32)
    # the cloth's weave lies in the plane the surface faces
    a = np.abs(normal)
    flat = a.argmax(1)
    x = np.where(flat == 0, p[:, 1], p[:, 0])
    y = np.where(flat == 2, p[:, 1], p[:, 2])
    m = mat == FABRIC
    if m.any():
        pitch = 0.00080
        row = np.floor(y[m] / pitch)
        k = np.sin((x[m] / pitch + 0.5 * (row % 2)) * math.pi) ** 2 * np.sin(y[m] / pitch * math.pi) ** 2
        out[m] = k * 0.00016
    m = mat == WEBBING
    if m.any():
        pitch = 0.0013
        k = np.sin((x[m] + y[m]) / pitch * math.pi) ** 2
        out[m] = (k * 0.6 + 0.4 * np.sin((x[m] - y[m]) / pitch * math.pi) ** 2) * 0.00014
    m = mat == LEATHER
    if m.any():
        near, second = cells(p[m] / 0.00085)
        out[m] = np.clip((second - near) * 2.2, 0.0, 1.0) * np.where(patch[m], 0.00006, 0.00009)
        if patch[m].any():
            # (the sewn-on layer is suede, with a print of dots to hold by)
            q = p[m] / 0.0042
            row = np.floor(q[:, 0] / 0.866)
            dx = (q[:, 2] + 0.5 * (row % 2)) % 1.0 - 0.5
            dy = (q[:, 0] / 0.866) % 1.0 - 0.5
            dot = np.clip((0.27 - np.sqrt(dx * dx + dy * dy * 0.75)) / 0.06, 0.0, 1.0)
            out[m] += np.where(patch[m], dot * (0.00022 if kind == "tactical" else 0.0), 0.0)
    m = mat == RUBBER
    if m.any():
        out[m] = noise(p[m] / 0.0004) * 0.00003
    m = mat == THREAD
    if m.any():
        out[m] = np.sin((x[m] + y[m]) / 0.0004 * math.tau) * 0.00004
    return out


# ------------------------------------------------------------------ the mesh
def _coarse(args):
    p, kind = args
    return glove(p, kind, False).astype(np.float32)


def solid(kind, cell, pool):
    lo = np.array((CUFF - 0.004, -0.098, -0.052))
    hi = np.array((0.212, 0.032, 0.108))
    axes = [np.arange(a, b, cell) for a, b in zip(lo, hi)]
    shape = tuple(len(a) for a in axes)
    # (a rough pass first, to skip the empty space)
    rough = 4
    small = [a[::rough] for a in axes]
    grid = np.stack(np.meshgrid(*small, indexing="ij"), -1).reshape(-1, 3)
    d = np.concatenate(pool.map(_coarse, [(c, kind) for c in np.array_split(grid, 64)])).reshape([len(a) for a in small])
    out = np.repeat(np.repeat(np.repeat(d, rough, 0), rough, 1), rough, 2)[:shape[0], :shape[1], :shape[2]]
    close = np.argwhere(np.abs(out) < cell * rough * 1.6 + 0.004)
    p = np.stack([axes[k][close[:, k]] for k in range(3)], 1)
    values = np.concatenate(pool.map(_coarse, [(c, kind) for c in np.array_split(p, 256)]))
    out[close[:, 0], close[:, 1], close[:, 2]] = values
    print("solid", shape, len(close), flush=True)
    from skimage.measure import marching_cubes
    verts, faces, _, _ = marching_cubes(out, 0.0, spacing=(cell,) * 3)
    return verts + lo, faces[:, ::-1]


def cut_mesh(verts, faces, triangles, kind):
    """Thins the solid's skin to a mesh the game can draw, and lays it flat."""
    import bpy
    import bmesh  # (part of bpy: only there once that is loaded)
    bpy.ops.wm.read_factory_settings(use_empty=True)
    me = bpy.data.meshes.new("glove")
    # (Blender's up is z: its x, y, z here are u, w, v)
    me.from_pydata(verts[:, [0, 2, 1]].tolist(), [], faces[:, ::-1].tolist())
    ob = bpy.data.objects.new("glove", me)
    bpy.context.scene.collection.objects.link(ob)
    bpy.context.view_layer.objects.active = ob
    ob.select_set(True)
    m = ob.modifiers.new("thin", "DECIMATE")
    m.ratio = triangles / len(faces)
    m.use_collapse_triangulate = True
    bpy.ops.object.modifier_apply(modifier="thin")
    bm = bmesh.new()
    bm.from_mesh(me)
    # keep the largest piece, without the flat end inside the sleeve
    end = [f for f in bm.faces if all(v.co.x < CUFF + 0.0008 for v in f.verts)]
    bmesh.ops.delete(bm, geom=end, context="FACES")
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    for f in bm.faces:
        f.smooth = True
    # cut it to lie flat where a glove is sewn: round the sides of the fingers
    bm.faces.ensure_lookup_table()
    centre = np.array([[*f.calc_center_median()] for f in bm.faces])[:, [0, 2, 1]]
    _, palm, which, s, angle, _ = bare(centre)
    middle_v = -0.004 - 0.165 * np.clip(centre[:, 0], -0.06, 0.12)
    on = (palm > 0.0025) & ((which < 4) | (s > 0.034))
    # (a finger's back is one piece with the back of the hand, its front with the palm)
    side = np.where(on, np.abs(angle) < 1.45, centre[:, 1] > middle_v).astype(int)
    side = np.where(on & (which == 4), 2 + (np.abs(angle) < 1.45), side)
    for _ in range(4):  # (smooth the edge between them)
        new = side.copy()
        for f in bm.faces:
            around = [side[e2.index] for e in f.edges for e2 in e.link_faces if e2 is not f]
            if around and around.count(max(set(around), key=around.count)) >= 2:
                new[f.index] = max(set(around), key=around.count)
        side = new
    for e in bm.edges:
        e.seam = bool(len(e.link_faces) == 2 and side[e.link_faces[0].index] != side[e.link_faces[1].index])
    bm.to_mesh(me)
    bm.free()
    bpy.ops.object.mode_set(mode="EDIT")
    bpy.ops.mesh.select_all(action="SELECT")
    bpy.ops.uv.unwrap(method="ANGLE_BASED", margin=0.004)
    bpy.ops.uv.average_islands_scale()
    bpy.ops.uv.pack_islands(rotate=True, margin=0.004)
    bpy.ops.object.mode_set(mode="OBJECT")
    me.calc_tangents()
    tri = np.array([[me.loops[i].vertex_index for i in p.loop_indices] for p in me.polygons])
    loops = np.array([list(p.loop_indices) for p in me.polygons])
    co = np.array([v.co for v in me.vertices])[:, [0, 2, 1]]
    normal = np.array([l.normal for l in me.loops])[:, [0, 2, 1]]
    tangent = np.array([l.tangent for l in me.loops])[:, [0, 2, 1]]
    sign = np.array([l.bitangent_sign for l in me.loops])
    uv = np.array([d.uv for d in me.uv_layers.active.data])
    print("mesh", len(tri), "triangles", len(co), "points", flush=True)
    return co, tri, loops, normal, tangent, sign, uv


# ------------------------------------------------------------------ the pictures
def spread(loops, uv, size):
    """Which triangle covers each texel, and where in it."""
    face = np.full((size, size), -1, dtype=np.int32)
    bary = np.zeros((size, size, 3), dtype=np.float32)
    for k, corners in enumerate(loops):
        a, b, c = uv[corners] * size - 0.5
        lo = np.floor(np.minimum(np.minimum(a, b), c)).astype(int) - 1
        hi = np.ceil(np.maximum(np.maximum(a, b), c)).astype(int) + 2
        lo, hi = np.clip(lo, 0, size), np.clip(hi, 0, size)
        x, y = np.meshgrid(np.arange(lo[0], hi[0]), np.arange(lo[1], hi[1]))
        area = (b[0] - a[0]) * (c[1] - a[1]) - (b[1] - a[1]) * (c[0] - a[0])
        if abs(area) < 1e-9 or x.size == 0:
            continue
        w1 = ((x - a[0]) * (c[1] - a[1]) - (y - a[1]) * (c[0] - a[0])) / area
        w2 = ((b[0] - a[0]) * (y - a[1]) - (b[1] - a[1]) * (x - a[0])) / area
        w0 = 1.0 - w1 - w2
        # (a texel over its edge too, so nothing shows between pieces)
        slack = 0.6 / max(1.0, math.sqrt(abs(area)))
        inside = (w0 >= -slack) & (w1 >= -slack) & (w2 >= -slack)
        strict = (w0 >= 0) & (w1 >= 0) & (w2 >= 0)
        take = inside & (strict | (face[y, x] < 0))
        face[y[take], x[take]] = k
        bary[y[take], x[take]] = np.stack([w0, w1, w2], -1)[take]
    return face, bary


LOOKS = {
    # colour (as painted, 0 to 1), how rough
    "tactical": {FABRIC: ((0.100, 0.084, 0.060), 0.92), LEATHER: ((0.062, 0.043, 0.028), 0.72), RUBBER: ((0.030, 0.030, 0.031), 0.50),
        THREAD: ((0.17, 0.142, 0.100), 0.80), WEBBING: ((0.055, 0.047, 0.036), 0.90)},
    "work": {FABRIC: ((0.20, 0.17, 0.12), 0.92), LEATHER: ((0.058, 0.041, 0.026), 0.60), RUBBER: ((0.03, 0.03, 0.03), 0.6),
        THREAD: ((0.24, 0.19, 0.12), 0.80), WEBBING: ((0.12, 0.10, 0.08), 0.9)},
}


def _paint(args):
    p, n, kind = args
    p = p.astype(np.float64)
    n = n.astype(np.float64)
    # out to the solid's own surface, along the mesh's normal
    for _ in range(4):
        d = glove(p, kind)[0]
        p = p - n * np.clip(d, -0.0015, 0.0015)[:, None] * 0.85
    _, mat, thread, patch, rubber = glove(p, kind)
    e = 0.00005
    def full(q):
        return glove(q, kind)[0] - grain(q, n, mat, patch, kind)
    g = np.stack([full(p + np.array(a) * e) - full(p - np.array(a) * e) for a in ((1, 0, 0), (0, 1, 0), (0, 0, 1))], 1)
    g /= np.maximum(np.linalg.norm(g, axis=1, keepdims=True), 1e-12)
    # how shut in it is: what the solid leaves open along the normal
    shade = np.zeros(len(p))
    for far, much in ((0.0008, 0.30), (0.002, 0.30), (0.005, 0.25), (0.011, 0.15)):
        shade += much * np.clip(1.0 - np.maximum(glove(p + g * far, kind, far < 0.003)[0] if far < 0.003 else glove(p + g * far, kind, False), 0.0) / far, 0.0, 1.0)
    ao = np.clip(1.0 - shade, 0.0, 1.0)
    height = grain(p, n, mat, patch, kind)
    # ---- colour
    looks = LOOKS[kind]
    colour = np.array([looks[k][0] for k in range(5)])[mat]
    rough = np.array([looks[k][1] for k in range(5)])[mat]
    big = fbm(p * 38.0 + 3.0, 3)
    small = fbm(p * 420.0, 3)
    colour = colour * (1.0 + 0.34 * big + 0.20 * small)[:, None]
    # the weave's own light and dark
    m = (mat == FABRIC) | (mat == WEBBING)
    colour[m] *= (0.72 + 0.5 * height[m] / 0.00016)[:, None]
    m = mat == LEATHER
    colour[m] *= (0.80 + 0.28 * np.clip(height[m] / 0.00009, 0, 1))[:, None]
    # worn: pale and dry where it stands out and rubs, polished where it's held
    proud = np.clip(-(glove(p - g * 0.0016, kind, False) + 0.0016) / 0.0010, -1.0, 1.0)
    del proud
    rub = np.clip((ao - 0.86) / 0.14, 0.0, 1.0) * np.clip(0.55 + 1.3 * fbm(p * 90.0 + 9.0, 3), 0.0, 1.0)
    pale = {FABRIC: 0.12, LEATHER: 0.55, RUBBER: 0.0, THREAD: 0.1, WEBBING: 0.1}
    much = np.array([pale[k] for k in range(5)])[mat] * rub
    colour = colour * (1.0 + much)[:, None]
    m = mat == RUBBER
    colour[m] += (rub[m] * 0.030)[:, None]
    # dirt: dust in the weave and the folds, a greasy dark on the palm side
    dust = np.array((0.20, 0.168, 0.122))
    held = step(0.05, 0.35, fbm(p * 55.0 + 31.0, 3) + 0.25 * (1.0 - ao))
    colour = colour + (dust - colour) * (0.16 * held + 0.10 * np.clip(1.0 - ao, 0, 1) * (mat == RUBBER))[:, None]
    grease = np.clip(1.0 - ao, 0.0, 1.0) ** 0.8
    colour = colour * (1.0 - 0.50 * grease)[:, None]
    rough = rough + 0.10 * small - 0.10 * rub * (mat == LEATHER) + 0.12 * held * (mat == RUBBER)
    return np.clip(colour, 0, 1).astype(np.float32), np.clip(rough, 0.05, 1).astype(np.float32), ao.astype(np.float32), g.astype(np.float32), mat


def fill(picture, have, rounds):
    """Carries the edges of what's painted out over the empty texels beside them."""
    from scipy import ndimage
    at = ndimage.distance_transform_edt(~have, return_distances=False, return_indices=True)
    return picture[at[0], at[1]]


def paint(co, tri, loops, normal, tangent, sign, uv, kind, size, pool):
    face, bary = spread(loops, uv, size)
    have = face >= 0
    f, b = face[have], bary[have].astype(np.float64)
    p = np.einsum("ij,ijk->ik", b, co[tri[f]])
    n = np.einsum("ij,ijk->ik", b, normal[loops[f]])
    n /= np.linalg.norm(n, axis=1, keepdims=True)
    t = np.einsum("ij,ijk->ik", b, tangent[loops[f]])
    t -= n * (t * n).sum(1)[:, None]
    t /= np.linalg.norm(t, axis=1, keepdims=True)
    print("%.0f%% of the picture used" % (have.mean() * 100), flush=True)
    jobs = np.array_split(np.arange(len(p)), max(8, len(p) // 60000))
    t0 = time.time()
    done = []
    for k, r in enumerate(pool.imap(_paint, [(p[j].astype(np.float32), n[j].astype(np.float32), kind) for j in jobs])):
        done.append(r)
        if k % max(1, len(jobs) // 10) == 0:
            print("painted %d of %d, %.0f s" % (k + 1, len(jobs), time.time() - t0), flush=True)
    colour, rough, ao, g, mat = [np.concatenate([d[i] for d in done]) for i in range(5)]
    # (the hand's frame is left-handed as Blender had it: across is n x t the other way about)
    bt = -np.cross(n, t) * sign[loops[f][:, 0]][:, None]
    local = np.stack([(g * t).sum(1), (g * bt).sum(1), (g * n).sum(1)], 1)
    local[:, 2] = np.maximum(local[:, 2], 0.15)
    local /= np.linalg.norm(local, axis=1, keepdims=True)
    def whole(values, empty):
        out = np.zeros((size, size, values.shape[1]), dtype=np.float32) + np.array(empty, dtype=np.float32)
        out[have] = values
        return np.flipud(fill(out, have, 0))
    srgb = np.where(colour < 0.0031308, colour * 12.92, 1.055 * np.power(np.maximum(colour, 1e-6), 1 / 2.4) - 0.055)
    # (which stuff it is, for the game to dress: blue 1 where it's rubber)
    surface = np.stack([ao, rough, (mat == RUBBER).astype(np.float32)], 1)
    return {"colour": whole(srgb, (0, 0, 0)), "surface": whole(surface, (1, 1, 0)), "normal": whole(local * 0.5 + 0.5, (0.5, 0.5, 1))}


# ------------------------------------------------------------------ the bones
BONES = ["ForeArm", "Hand"] + [name + str(j) for name in NAMES for j in (1, 2, 3)]


def weights(co, tri):
    """How much each point goes with each bone, easing from one to the next across a joint."""
    _, palm, which, s, _, _ = bare(co)
    out = np.zeros((len(co), len(BONES)))
    wrist = step(-0.022, 0.012, co[:, 0])
    out[:, 0] = 1.0 - wrist
    for k, name in enumerate(NAMES):
        points = CHAINS[name][0]
        bones = np.linalg.norm(np.diff(points, axis=0), axis=1)
        m = which == k
        if name == "Thumb":
            whole = step(0.004, 0.030, s) * step(0.010, -0.002, bare_thumb(co))
        else:
            whole = step(-0.007, 0.007, s)
        # (between two fingers, share with the palm)
        first = whole * m
        second = step(-0.0065, 0.0065, s - bones[0]) * m
        third = step(-0.0055, 0.0055, s - bones[0] - bones[1]) * m
        at = 2 + k * 3
        out[:, at] = first * (1.0 - second)
        out[:, at + 1] = first * second * (1.0 - third)
        out[:, at + 2] = first * second * third
    out[:, 1] = np.maximum(0.0, wrist - out[:, 2:].sum(1))
    # eased over the skin itself, most round the foot of the thumb, which
    # swings far and takes the web and the ball of the palm with it
    from scipy.sparse import coo_matrix
    ends = np.concatenate([tri[:, [0, 1]], tri[:, [1, 2]], tri[:, [2, 0]]])
    ends = np.concatenate([ends, ends[:, ::-1]])
    beside = coo_matrix((np.ones(len(ends)), (ends[:, 0], ends[:, 1])), shape=(len(co), len(co))).tocsr()
    beside.data[:] = 1.0
    count = np.asarray(beside.sum(1)).ravel()[:, None]
    foot = np.exp(-(np.linalg.norm(co - np.array((0.045, -0.030, 0.040)), axis=1) / 0.032) ** 2)[:, None]
    for k in range(60):
        much = 0.7 * (foot if k >= 4 else np.maximum(foot, 0.5))
        out = out * (1.0 - much) + (beside @ out) / count * much
    # four to a point, as the graphics card has it
    order = np.argsort(-out, axis=1)[:, :4]
    top = np.take_along_axis(out, order, 1)
    return order, top / top.sum(1, keepdims=True)


def bare_thumb(p):
    points, radii, _ = CHAINS["Thumb"]
    return np.minimum.reduce([cone(p, points[j], points[j + 1], radii[j], radii[j + 1])[0] for j in range(3)])


def main():
    ask = argparse.ArgumentParser()
    ask.add_argument("--kind", default="tactical", choices=list(LOOKS))
    ask.add_argument("--out", default="build/gloves")
    ask.add_argument("--size", type=int, default=4096)
    ask.add_argument("--cell", type=float, default=0.0008)
    ask.add_argument("--triangles", type=int, default=14000)
    ask.add_argument("--unpainted", action="store_true", help="only the mesh and its bones")
    a = ask.parse_args()
    os.makedirs(a.out, exist_ok=True)
    t0 = time.time()
    with multiprocessing.Pool() as pool:
        verts, faces = solid(a.kind, a.cell, pool)
        made = cut_mesh(verts, faces, a.triangles, a.kind)
        co, tri, loops, normal, tangent, sign, uv = made
        bones, much = weights(co, tri)
        with open(os.path.join(a.out, a.kind + ".json"), "w") as f:
            corner = loops.reshape(-1)
            point = tri.reshape(-1)
            json.dump({"bones": BONES, "at": co[point].round(6).tolist(), "normal": normal[corner].round(4).tolist(),
                "tangent": np.concatenate([tangent[corner], sign[corner][:, None]], 1).round(4).tolist(),
                "uv": np.stack([uv[corner][:, 0], 1.0 - uv[corner][:, 1]], 1).round(6).tolist(),
                "bone": bones[point].tolist(), "weight": much[point].round(4).tolist(),
                "joints": {k: CHAINS[k][0].round(6).tolist() for k in NAMES}, "backs": {k: CHAINS[k][2].round(6).tolist() for k in NAMES}}, f)
        print("%.0f s" % (time.time() - t0), flush=True)
        if a.unpainted:
            return
        from PIL import Image
        for name, picture in paint(*made, a.kind, a.size, pool).items():
            Image.fromarray((np.clip(picture, 0, 1) * 255 + 0.5).astype(np.uint8)).save(os.path.join(a.out, "%s_%s.png" % (a.kind, name)))
    print("%.0f s in all" % (time.time() - t0))


if __name__ == "__main__":
    main()
