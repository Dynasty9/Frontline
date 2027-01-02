"""Closes the commander's gloved hands round his rifles, finger by finger.

    python tools/weapons/hold_rifle.py --rifles rifles.json --glove build/gloves/tactical.json --out hands.json [--only NAME] [--look DIR]

Each hold starts from where a hand would roughly be. The hand is moved until
its palm lies on the rifle, then each finger is bent, joint by joint, until it
lies along what it holds without going into it. The result is a table of bone
turns the game reads (assets/arms/first_person/gloves/holds.json).

`rifles.json` is every part's triangles in the rifle's own frame: forward -z,
up y, metres (tools/weapons/list_parts.gd writes it, with the helicopter's stick). A left hand is worked out
as a right hand on the rifle's mirror image, and turned back at the end.
"""
import argparse
import json
import math
import multiprocessing
import os
import sys

import numpy as np
from scipy.optimize import minimize

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import gloves
from gloves import NAMES

# The hand's frame (u along the fingers, v out of its back, w to the thumb) as
# the game has a right hand lying palm down, fingers forward.
TO_GAME = np.array([[0.0, 0.0, -1.0], [0.0, 1.0, 0.0], [-1.0, 0.0, 0.0]])  # columns u, v, w
JOINTS = {k: gloves.CHAINS[k][0] @ TO_GAME.T for k in NAMES}
RADII = {k: np.array(gloves.CHAINS[k][1]) for k in NAMES}


def turn(axis, angle):
    x, y, z = axis
    c, s = math.cos(angle), math.sin(angle)
    k = 1.0 - c
    return np.array([[c + x * x * k, x * y * k - z * s, x * z * k + y * s], [y * x * k + z * s, c + y * y * k, y * z * k - x * s],
        [z * x * k - y * s, z * y * k + x * s, c + z * z * k]])


def axes(name):
    """The line each joint of a finger bends about (a bend closes it), and the one it spreads about."""
    points = JOINTS[name]
    up = gloves.CHAINS[name][2] @ TO_GAME.T
    out = []
    for j in range(3):
        along = gloves.unit(points[j + 1] - points[j])
        back = gloves.unit(up - (up @ along) * along)
        out.append(np.cross(back, along) * -1.0)
    return out, back


AXES = {k: axes(k) for k in NAMES}
# (check which way closes: a finger's tip must go down, away from its back)
for _k in NAMES:
    _tip = turn(AXES[_k][0][0], 0.3) @ (JOINTS[_k][3] - JOINTS[_k][0])
    _back = gloves.CHAINS[_k][2] @ TO_GAME.T
    if (_tip - (JOINTS[_k][3] - JOINTS[_k][0])) @ _back > 0:
        AXES[_k] = ([-a for a in AXES[_k][0]], AXES[_k][1])


def finger(name, bend):
    """Each bone's turn (its own, against the one before) for `bend`: spread, then the three joints."""
    ax, back = AXES[name]
    first = turn(back, bend[0]) @ turn(ax[0], bend[1])
    return [first, turn(ax[1], bend[2]), turn(ax[2], bend[3])]


def laid(name, bend):
    """Where its joints come, and each bone's whole turn, in the hand's frame."""
    points = JOINTS[name]
    at = points[0]
    whole = np.eye(3)
    joints, turns = [at], []
    for j, r in enumerate(finger(name, bend)):
        whole = whole @ r
        at = at + whole @ (points[j + 1] - points[j])
        joints.append(at)
        turns.append(whole)
    return joints, turns


class Thing:
    """What's held: how far any point is from its surface (negative inside)."""

    def __init__(self, triangles):
        from mathutils.bvhtree import BVHTree
        t = triangles.reshape(-1, 3)
        self.tree = BVHTree.FromPolygons(t.tolist(), [(i, i + 1, i + 2) for i in range(0, len(t), 3)])
        self.t = t

    def far(self, p):
        at, normal, _, d = self.tree.find_nearest(p.tolist(), 0.2)
        if at is None:
            return 0.2
        # (Godot winds its triangles the other way: outward is against the normal)
        return -d if (p - np.array(at)) @ np.array(normal) > 0 else d


def samples(name):
    """Points along a finger's bones to feel with: (bone, how far along, radius)."""
    out = []
    r = RADII[name]
    for j in range(3):
        for t in ((0.35, 0.65, 0.95) if j < 2 else (0.35, 0.7, 1.0)):
            out.append((j, t, r[j] + (r[j + 1] - r[j]) * t))
    return out


FEEL = {k: samples(k) for k in NAMES}
MOST = {"Index": ((-0.45, 0.45), (-0.55, 1.55), (0.0, 1.9), (0.0, 1.25)), "Thumb": ((-0.3, 0.7), (-0.45, 1.0), (-0.15, 0.9), (-0.25, 1.2))}
USUAL = ((-0.22, 0.22), (-0.12, 1.55), (0.0, 1.85), (0.0, 1.25))


def close(name, hand, thing, start, target=None, wrap=1.0, tight=0.0008, rest=0.02, least=None):
    """Bends a finger onto `thing`: near it all along, never in it (its glove gives by `tight`)."""
    basis, origin = hand
    limits = MOST.get(name, USUAL)
    if least is not None and name not in ("Thumb", "Index"):
        limits = (limits[0], (least, 1.6), (0.5, 1.85), (0.2, 1.25))

    def cost(b):
        out = 0.0
        for value, (lo, hi) in zip(b, limits):
            out += 40.0 * (max(0.0, lo - value) ** 2 + max(0.0, value - hi) ** 2)
        joints, _ = laid(name, b)
        for j, t, r in FEEL[name]:
            p = basis @ (joints[j] + (joints[j + 1] - joints[j]) * t) + origin
            gap = (thing.far(p) - r + tight) * 1000.0
            out += (gap * gap * 0.5 if gap < 0 else wrap * 0.004 * min(gap, 25.0) ** 2 * (1.5 if j == 2 else 1.0))
        out += rest * sum((x - y) ** 2 for x, y in zip(b, start))
        if name != "Thumb":
            out += 0.25 * (b[3] - 0.62 * b[2]) ** 2 + 0.6 * b[0] ** 2
        if target is not None:
            tip = basis @ joints[3] + origin
            out += 0.02 * np.sum(((tip - np.array(target)) * 1000.0) ** 2)
        return out

    best = None
    starts = [start, np.array(start) * 0.7, np.array(start) * 1.2]
    if name == "Thumb":
        starts += [np.array(b) for b in ((-0.5, 0.3, 0.2, 0.1), (0.5, 0.3, 0.2, 0.1), (-0.5, 0.8, 0.3, 0.2), (0.5, 0.8, 0.3, 0.2), (0.0, 0.9, 0.6, 0.4))]
    else:
        starts += [np.array((-0.2, -0.4, 1.3, 0.1)), np.array((0.2, -0.4, 1.5, 0.1))] + [np.array(b) for b in ((0.0, 0.3, 0.7, 0.3), (0.0, -0.05, 0.7, 0.5), (0.0, 0.1, 0.25, 0.15), (0.0, 0.5, 0.35, 0.2), (0.0, 0.15, 0.9, 0.5), (0.0, 1.0, 0.6, 0.3))]
    for s in starts:
        r = minimize(cost, s, method="Nelder-Mead", options={"xatol": 0.004, "fatol": 0.004, "maxiter": 500, "initial_simplex": np.array([s] + [np.array(s) + 0.18 * np.eye(4)[k] for k in range(4)])})
        if best is None or r.fun < best.fun:
            best = r
    return best.x, best.fun


def frame(along, back):
    """A hand's place turned so its fingers run `along` and its back faces `back`."""
    u = gloves.unit(along)
    v = gloves.unit(np.array(back) - (np.array(back) @ u) * u)
    w = np.cross(v, u)  # (thumb side of a right hand)
    return np.stack([u, v, w], 1) @ TO_GAME.T


def settle(hand, thing, points, free=(1, 1, 1), swing=0.12, far=0.012):
    """Moves the hand until the `points` of its palm lie on what it holds."""
    basis, origin = hand

    def cost(x):
        b = turn(np.array((1.0, 0, 0)), x[3]) @ turn(np.array((0, 1.0, 0)), x[4]) @ turn(np.array((0, 0, 1.0)), x[5]) @ basis
        o = origin + x[:3] / 100.0
        out = 0.3 * sum((v / 1.0) ** 2 * (0.12 if f == 1 else (4.0 if f else 30.0)) for v, f in zip(x[:3], free)) + sum((v / swing) ** 2 for v in x[3:]) * 0.6
        for p in points:
            gap = thing.far(b @ p + o) * 1000.0
            out += (gap * gap * 0.6 if gap < 0 else 0.02 * min(gap, far * 1000.0) ** 2)
        for k in NAMES[:4]:  # (nor may a knuckle be in it, or its finger can't be got out)
            gap = (thing.far(b @ JOINTS[k][0] + o) - RADII[k][0]) * 1000.0
            out += 3.0 * min(gap, 0.0) ** 2
        return out

    r = minimize(cost, np.zeros(6), method="Powell", options={"xtol": 0.002, "ftol": 0.002, "maxiter": 12})
    x = r.x
    b = turn(np.array((1.0, 0, 0)), x[3]) @ turn(np.array((0, 1.0, 0)), x[4]) @ turn(np.array((0, 0, 1.0)), x[5]) @ basis
    return b, origin + x[:3] / 100.0


class Glove:
    def __init__(self, path):
        j = json.load(open(path))
        self.at = np.array(j["at"]) @ TO_GAME.T
        self.normal = np.array(j["normal"]) @ TO_GAME.T
        self.bone, self.weight = np.array(j["bone"]), np.array(j["weight"])
        self.bones = j["bones"]
        self.raw = np.array(j["at"])

    def palm(self, u, w, n=40):
        """Points of its palm between these along and across it."""
        near = (self.weight[np.arange(len(self.at)), 0] > 0.75) & (self.bone[:, 0] == 1) & (self.normal[:, 1] < -0.35)
        r = self.raw
        near &= (r[:, 0] > u[0]) & (r[:, 0] < u[1]) & (r[:, 2] > w[0]) & (r[:, 2] < w[1])
        pick = np.flatnonzero(near)
        return self.at[pick[np.linspace(0, len(pick) - 1, min(n, len(pick))).astype(int)]]

    def posed(self, hand, bends, arm=None):
        basis, origin = hand
        turns = {"Hand": (np.eye(3), np.zeros(3)), "ForeArm": (np.eye(3) if arm is None else arm, np.zeros(3))}
        for name in NAMES:
            joints, whole = laid(name, bends[name])
            for j in range(3):
                turns[name + str(j + 1)] = (whole[j], joints[j] - whole[j] @ JOINTS[name][j])
        out = np.zeros_like(self.at)
        normal = np.zeros_like(self.at)
        for k, name in enumerate(self.bones):
            r, o = turns[name]
            w = np.where(self.bone == k, self.weight, 0.0).sum(1)[:, None]
            out += w * (self.at @ r.T + o)
            normal += w * (self.normal @ r.T)
        return out @ basis.T + origin, normal @ basis.T


def quaternion(r):
    from mathutils import Matrix
    q = Matrix(r.tolist()).to_quaternion()
    return [q.x, q.y, q.z, q.w]


CURL = {"Index": (0.0, 0.7, 1.0, 0.6), "Middle": (0.0, 0.9, 1.1, 0.65), "Ring": (0.0, 0.95, 1.1, 0.65), "Pinky": (0.0, 1.0, 1.1, 0.65), "Thumb": (0.0, 0.2, 0.3, 0.3)}
RIGHT, LEFT = "right", "left"

# Every hold: which hand, what it's on, which way its fingers run and its back
# faces (in the rifle's frame, as a right hand: a left hand's x turned about),
# where its wrist starts, which part of the palm bears, and where tips go.
HOLDS = {
    "m4 grip": dict(side=RIGHT, on=["m4/body", "m4/trigger"], along=(-0.30, -0.12, -0.94), back=(0.95, 0.05, -0.30), at=(0.064, 0.036, 0.072), free=(1, 0, 2), swing=0.04, least=0.6,
        palm=((0.02, 0.09), (-0.03, 0.045)), tips={"Index": (-0.006, 0.080, -0.081), "Thumb": (-0.029, 0.066, -0.040)}, elbow=(0.10, -0.150, 0.330)),
    "akm grip": dict(side=RIGHT, on=["akm/body", "akm/trigger"], along=(-0.30, -0.16, -0.94), back=(0.95, 0.05, -0.30), at=(0.064, -0.035, 0.088), free=(1, 0, 2), swing=0.04, least=0.6,
        palm=((0.02, 0.09), (-0.03, 0.045)), tips={"Index": (-0.006, 0.020, -0.038), "Thumb": (-0.030, -0.004, -0.022)}, elbow=(0.10, -0.200, 0.345)),
    "m4 guard": dict(side=LEFT, on=["m4/body"], along=(-0.80, 0.25, -0.55), back=(0.10, -0.97, -0.20), at=(0.046, 0.060, -0.300),
        palm=((0.02, 0.10), (-0.03, 0.045)), tips={"Thumb": (0.040, 0.158, -0.400)}, elbow=(0.215, -0.085, -0.095)),
    "akm guard": dict(side=LEFT, on=["akm/body"], along=(-0.80, 0.25, -0.55), back=(0.10, -0.97, -0.20), at=(0.046, 0.000, -0.290), free=(2, 1, 2),
        palm=((0.02, 0.10), (-0.03, 0.045)), tips={"Thumb": (0.031, 0.108, -0.385)}, elbow=(0.215, -0.135, -0.095)),
    "m4 upright": dict(side=LEFT, on=["m4_kit/upright", "m4/body"], along=(-0.45, 0.05, -0.89), back=(0.89, 0.0, -0.45), at=(0.072, 0.050, -0.305), free=(1, 0, 2), swing=0.05,
        palm=((0.02, 0.09), (-0.03, 0.045)), tips={"Thumb": (-0.022, 0.085, -0.368)}, least=0.6, elbow=(0.235, -0.125, -0.080)),
    "akm upright": dict(side=LEFT, on=["akm_kit/upright", "akm/body"], along=(-0.45, 0.05, -0.89), back=(0.89, 0.0, -0.45), at=(0.072, -0.004, -0.272), free=(1, 0, 2), swing=0.05,
        palm=((0.02, 0.09), (-0.03, 0.045)), tips={"Thumb": (-0.022, 0.030, -0.335)}, least=0.6, elbow=(0.235, -0.175, -0.060)),
    "m4 angled": dict(side=LEFT, on=["m4/body", "m4_kit/angled"], along=(-0.80, 0.30, -0.52), back=(0.18, -0.92, -0.34), at=(0.046, 0.026, -0.285), free=(2, 1, 2), swing=0.05,
        palm=((0.02, 0.10), (-0.03, 0.045)), tips={"Thumb": (0.044, 0.122, -0.370)}, elbow=(0.215, -0.105, -0.085)),
    "akm angled": dict(side=LEFT, on=["akm/body", "akm_kit/angled"], along=(-0.80, 0.30, -0.52), back=(0.18, -0.92, -0.34), at=(0.046, -0.032, -0.255), free=(2, 1, 2), swing=0.05,
        palm=((0.02, 0.10), (-0.03, 0.045)), tips={"Thumb": (0.034, 0.066, -0.340)}, elbow=(0.215, -0.160, -0.075)),
    # the magazine in his palm, his first finger up the front of it
    "m4 magazine": dict(side=LEFT, on=["m4/magazine"], along=(-0.25, 0.10, -0.96), back=(0.96, 0.0, -0.25), at=(0.060, -0.022, -0.082), free=(1, 0, 1), swing=0.08,
        palm=((0.02, 0.09), (-0.03, 0.045)), elbow=(0.200, -0.255, 0.070)),
    "akm magazine": dict(side=LEFT, on=["akm/magazine"], along=(-0.25, 0.10, -0.96), back=(0.96, 0.0, -0.25), at=(0.060, -0.075, -0.075), free=(1, 0, 1), swing=0.08,
        palm=((0.02, 0.09), (-0.03, 0.045)), elbow=(0.200, -0.310, 0.075)),
    # (the full-sized round's boxes are deeper, and the SVD's is a hand short)
    "m110 magazine": dict(side=LEFT, on=["m110/magazine"], along=(-0.25, 0.10, -0.96), back=(0.96, 0.0, -0.25), at=(0.060, -0.018, -0.086), free=(1, 0, 1), swing=0.08,
        palm=((0.02, 0.09), (-0.03, 0.045)), elbow=(0.200, -0.255, 0.070)),
    "svd magazine": dict(side=LEFT, on=["svd/magazine"], along=(-0.25, 0.10, -0.96), back=(0.96, 0.0, -0.25), at=(0.060, -0.018, -0.070), free=(1, 0, 1), swing=0.08,
        palm=((0.02, 0.09), (-0.03, 0.045)), elbow=(0.200, -0.270, 0.075)),
    # the grip again, his first finger straight along the receiver, off the trigger
    "m4 ready": dict(like="m4 grip", tips={"Index": (0.026, 0.112, -0.118), "Thumb": (-0.029, 0.066, -0.040)}, bend={"Index": (0.0, -0.1, 0.12, 0.08)}),
    "akm ready": dict(like="akm grip", tips={"Index": (0.028, 0.056, -0.080), "Thumb": (-0.030, -0.004, -0.022)}, bend={"Index": (0.0, -0.1, 0.12, 0.08)}),
    # two fingers over the M4's charging handle from its left, hooked in front of its wing, his thumb behind it
    "m4 charge": dict(side=LEFT, on=["m4/handle"], along=(-0.88, 0.42, -0.10), back=(0.26, 0.32, -0.91), at=(0.115, 0.180, 0.020), settle=False, keep=NAMES, through=(0.0235, 0.1590, -0.0165),
        bend={"Index": (0.0, 0.45, 0.85, 0.45), "Middle": (0.0, 0.55, 0.95, 0.5), "Ring": (0.0, 0.9, 1.2, 0.7), "Pinky": (0.0, 1.0, 1.3, 0.7), "Thumb": (0.0, 0.15, 0.35, 0.3)}, elbow=(0.32, -0.040, 0.120)),
    # his fist on the AKM's bolt handle: it lies in the crook of his first finger, under
    # his thumb, the rest shut below it, his arm straight behind to haul on it
    "akm bolt": dict(side=RIGHT, on=["akm/bolt", "akm/body"], along=(-0.28, 0.16, -0.95), back=(0.90, 0.38, -0.20), knuckle=(0.066, 0.097, -0.138), settle=False, keep=("Index",),
        tips={"Thumb": (0.032, 0.110, -0.116)}, least=0.7,
        bend={"Index": (0.0, 1.10, 1.45, 0.75), "Middle": (0.0, 1.15, 1.5, 0.8), "Ring": (0.0, 1.2, 1.55, 0.8), "Pinky": (0.0, 1.25, 1.55, 0.8), "Thumb": (0.0, 0.5, 0.5, 0.3)}, elbow=(0.20, -0.170, 0.300)),
    # the flat of his hand on the M4's bolt catch, its fingers up over the receiver
    "m4 slap": dict(side=LEFT, on=["m4/body"], along=(-0.10, 0.34, -0.93), back=(0.98, 0.12, -0.08), at=(0.056, 0.084, -0.020), free=(1, 2, 2), swing=0.10, keep=("Thumb",),
        palm=((0.02, 0.10), (-0.03, 0.045)), bend={"Index": (0.05, 0.05, 0.15, 0.1), "Middle": (0.0, 0.08, 0.18, 0.1), "Ring": (-0.05, 0.1, 0.2, 0.12), "Pinky": (-0.1, 0.12, 0.22, 0.14), "Thumb": (-0.25, 0.0, 0.1, 0.05)},
        elbow=(0.24, -0.220, 0.200)),
    # the shotgun: its grip, its fore-end (a hand under it, to haul it back and
    # throw it forward), and a shell pinched along his first two fingers, his
    # thumb on its base to push it home
    "shotgun grip": dict(side=RIGHT, on=["shotgun/body", "shotgun/trigger"], along=(-0.30, -0.16, -0.94), back=(0.95, 0.05, -0.30), at=(0.064, -0.030, 0.090), free=(1, 0, 2), swing=0.04, least=0.6,
        palm=((0.02, 0.09), (-0.03, 0.045)), tips={"Index": (-0.006, 0.020, -0.040), "Thumb": (-0.033, 0.020, 0.004)}, elbow=(0.10, -0.200, 0.345)),
    "shotgun ready": dict(like="shotgun grip", tips={"Index": (0.030, 0.052, -0.082), "Thumb": (-0.033, 0.020, 0.004)}, bend={"Index": (0.0, -0.1, 0.12, 0.08)}),
    "shotgun guard": dict(side=LEFT, on=["shotgun/pump"], along=(-0.80, 0.25, -0.55), back=(0.10, -0.97, -0.20), at=(0.046, -0.030, -0.350), free=(2, 1, 2),
        palm=((0.02, 0.10), (-0.03, 0.045)), tips={"Thumb": (0.032, 0.052, -0.430)}, elbow=(0.215, -0.135, -0.140)),
    "shell": dict(side=LEFT, on=["shotgun/shell"], along=(-0.10, 0.20, -0.97), back=(0.25, -0.94, -0.22), at=(0.034, -0.060, 0.128), settle=False, keep=("Ring", "Pinky"), wrap={"Index": 0.5, "Middle": 0.5},
        tips={"Thumb": (0.000, 0.004, 0.041), "Index": (-0.011, -0.018, -0.026), "Middle": (0.010, -0.018, -0.030)},
        bend={"Index": (0.0, 0.05, 0.30, 0.2), "Middle": (0.0, 0.05, 0.35, 0.2), "Ring": (0.0, 0.45, 0.8, 0.5), "Pinky": (0.0, 0.6, 0.9, 0.55), "Thumb": (0.0, 0.3, 0.3, 0.2)}, elbow=(0.16, -0.17, 0.33)),
    # the pistol: high on its grip, his other hand over the fingers of the first with
    # both thumbs forward along the frame; that hand on its magazine; and over the top
    # of the slide, his thumb toward him, to haul it back and let it go
    "pistol grip": dict(side=RIGHT, on=["pistol/body", "pistol/trigger", "pistol/slide"], along=(-0.10, -0.11, -0.95), back=(0.87, 0.24, -0.30), at=(0.070, -0.016, 0.095), settle=False, least=0.6,
        tips={"Index": (-0.006, 0.019, -0.036), "Thumb": (-0.028, 0.034, -0.012)}, elbow=(0.12, -0.150, 0.360)),
    "pistol ready": dict(like="pistol grip", tips={"Index": (0.022, 0.036, -0.088), "Thumb": (-0.028, 0.034, -0.012)}, bend={"Index": (0.0, -0.1, 0.12, 0.08)}),
    "pistol guard": dict(side=LEFT, on=["pistol/body", "hand/pistol grip"], along=(-0.42, -0.42, -0.80), back=(0.90, -0.10, -0.42), at=(0.070, 0.000, 0.052), free=(1, 1, 1), swing=0.15, least=0.75,
        palm=((0.02, 0.09), (-0.03, 0.040)), tips={"Thumb": (0.034, 0.014, -0.048)}, bend={"Index": (0.0, 1.2, 0.75, 0.3)}, elbow=(0.22, -0.170, 0.330)),
    "pistol magazine": dict(side=LEFT, on=["pistol/magazine"], along=(-0.25, 0.10, -0.96), back=(0.96, 0.0, -0.25), at=(0.054, -0.052, 0.078), free=(1, 0, 1), swing=0.08,
        palm=((0.02, 0.09), (-0.03, 0.045)), elbow=(0.200, -0.255, 0.270)),
    # the heel of that hand flat up under the magazine it drives home
    "pistol heel": dict(side=LEFT, on=["pistol/magazine", "pistol/body"], along=(0.42, 0.27, -0.87), back=(0.12, -0.956, -0.24), at=(-0.036, -0.108, 0.118), settle=False, keep=("Index", "Middle", "Ring", "Pinky", "Thumb"),
        bend={n: (0.0, 0.12, 0.22, 0.12) for n in ("Index", "Middle", "Ring", "Pinky")} | {"Thumb": (0.0, 0.1, 0.1, 0.05)}, elbow=(-0.02, -0.30, 0.36)),
    "pistol slide": dict(side=LEFT, on=["pistol/slide", "pistol/body"], along=(-0.985, 0.04, -0.12), back=(0.10, 0.99, 0.0), knuckle=(-0.008, 0.099, 0.042), settle=False, least=0.75, keep=("Middle", "Ring", "Pinky"),
        tips={"Thumb": (0.017, 0.055, 0.050), "Index": (-0.018, 0.052, 0.030)}, bend={"Index": (0.0, 0.9, 0.7, 0.4), "Middle": (0.0, 0.86, 0.80, 0.45), "Ring": (0.0, 0.90, 0.80, 0.45), "Pinky": (0.0, 0.92, 0.70, 0.40)}, elbow=(0.37, -0.060, 0.140)),
    # a grenade: round it from his right with his thumb on the lever; and his other hand's
    # first finger through the ring, the rest shut, to haul the pin out
    "m67 grip": dict(side=RIGHT, on=["m67/body", "m67/lever"], along=(-0.42, 0.02, -0.90), back=(0.90, 0.10, -0.42), at=(0.078, -0.012, 0.062), free=(2, 1, 2), swing=0.12,
        palm=((0.03, 0.10), (-0.03, 0.045)), tips={"Thumb": (-0.010, 0.014, 0.042)}, elbow=(0.17, -0.200, 0.330)),
    "f1 grip": dict(side=RIGHT, on=["f1/body", "f1/lever"], along=(-0.42, 0.02, -0.90), back=(0.90, 0.10, -0.42), at=(0.074, -0.012, 0.060), free=(2, 1, 2), swing=0.12,
        palm=((0.03, 0.10), (-0.03, 0.045)), tips={"Thumb": (-0.008, 0.014, 0.038)}, elbow=(0.17, -0.200, 0.330)),
    "m67 ring": dict(side=LEFT, on=["m67/pin"], along=(-0.66, 0.30, -0.69), back=(0.20, 0.95, 0.22), at=(0.0, 0.0, 0.0), through=(0.0226, 0.0420, -0.0030), settle=False, keep=NAMES,
        bend={"Index": (0.0, 0.35, 0.80, 0.55), "Middle": (0.0, 0.95, 1.35, 0.7), "Ring": (0.0, 1.05, 1.4, 0.75), "Pinky": (0.0, 1.1, 1.4, 0.75), "Thumb": (0.0, 0.25, 0.35, 0.35)}, elbow=(0.36, -0.14, 0.32)),
    "f1 ring": dict(like="m67 ring", on=["f1/pin"], through=(0.0245, 0.0471, 0.0)),
    # a helicopter's stick, its middle a little under its head
    "stick": dict(side=RIGHT, on=["stick"], along=(-0.35, -0.10, -0.93), back=(0.93, 0.05, -0.35), at=(0.078, -0.055, 0.085), free=(1, 0, 2), swing=0.06,
        palm=((0.02, 0.09), (-0.03, 0.045)), tips={"Thumb": (-0.010, 0.030, 0.040)}, least=0.4, elbow=(0.36, -0.20, 0.42)),
    # a fist round a wheel's rim or a stick, which runs up y through the middle
    "bar": dict(side=RIGHT, on=["bar"], along=(-0.45, 0.0, -0.89), back=(0.89, 0.0, -0.45), at=(0.070, 0.0, 0.050), free=(1, 0, 1), swing=0.05,
        palm=((0.02, 0.09), (-0.03, 0.045)), least=0.6, tips={"Thumb": (-0.012, 0.030, -0.022)}, elbow=(0.20, -0.16, 0.24)),
    # nothing in it: the hand on its way from one to the next
    "open": dict(side=LEFT, on=["bar"], along=(0.0, 0.0, -1.0), back=(0.0, 1.0, 0.0), at=(0.0, 0.0, 0.0), settle=False, keep=NAMES,
        bend={"Index": (0.04, 0.18, 0.30, 0.18), "Middle": (0.0, 0.24, 0.34, 0.20), "Ring": (-0.03, 0.30, 0.38, 0.22), "Pinky": (-0.08, 0.34, 0.40, 0.24), "Thumb": (0.0, 0.05, 0.10, 0.10)}, elbow=(0.0, 0.0, 0.3)),
}
HOLDS = {k: {**HOLDS[v["like"]], **v} if "like" in v else v for k, v in HOLDS.items()}


def bar(radius, half=0.12, sides=20):
    """A round bar up y, as triangles wound the game's way."""
    out = []
    for i in range(sides):
        a, b = (math.tau * k / sides for k in (i, i + 1))
        p, q = (math.cos(a) * radius, math.sin(a) * radius), (math.cos(b) * radius, math.sin(b) * radius)
        for t in (((p, -half), (q, -half), (q, half)), ((p, -half), (q, half), (p, half))):
            out += [(x, y, z) for (x, z), y in t]
    return np.array(out).reshape(-1).tolist()


def fit(name, spec, rifles, glove):
    parts = [np.array(rifles[k]).reshape(-1, 3) for k in spec["on"]]
    all_ = np.concatenate(parts)
    if spec["side"] == LEFT:
        all_ = all_ * np.array((-1.0, 1.0, 1.0))
        all_ = all_.reshape(-1, 3, 3)[:, ::-1].reshape(-1, 3)
    thing = Thing(all_)
    hand = (frame(spec["along"], spec["back"]), np.array(spec.get("at", (0.0, 0.0, 0.0)), dtype=float))
    if "through" in spec:
        # (put so that the last joint of his first finger is in a ring's middle)
        joints, _ = laid("Index", spec["bend"]["Index"])
        hand = (hand[0], np.array(spec["through"]) - hand[0] @ (joints[2] * 0.7 + joints[3] * 0.3))
    if "knuckle" in spec:
        # (put by the knuckle of his first finger)
        hand = (hand[0], np.array(spec["knuckle"]) - hand[0] @ JOINTS["Index"][0])
    if spec.get("settle", True):
        hand = settle(hand, thing, glove.palm(*spec["palm"]), free=spec.get("free", (1, 1, 1)), swing=spec.get("swing", 0.12))
    bends = {}
    for k in NAMES:
        start = np.array(spec.get("bend", {}).get(k, CURL[k]))
        if k in spec.get("keep", ()):
            bends[k] = start
            continue
        bends[k], left = close(k, hand, thing, start, spec.get("tips", {}).get(k), spec.get("wrap", {}).get(k, 0.15 if k in spec.get("tips", {}) else 1.0), least=spec.get("least"))
        print("  %-7s %s  %.2f" % (k, np.degrees(bends[k]).round(), left))
    at, _ = glove.posed(hand, bends)
    deep = np.array([thing.far(p) for p in at[::5]])
    print("%s: wrist %s, deepest %.1f mm, %.1f%% of the glove more than 1 mm in" % (name, hand[1].round(3), -deep.min() * 1000, (deep < -0.001).mean() * 100), flush=True)
    return hand, bends


def arm_turn(hand, elbow):
    """How the forearm turns at the wrist to come from the elbow."""
    basis, origin = hand
    # (the sleeve lies back along +z in the hand's frame)
    want = basis.T @ gloves.unit(np.array(elbow) - origin)
    rest = np.array((0.0, 0.0, 1.0))
    axis = np.cross(rest, want)
    s = np.linalg.norm(axis)
    return np.eye(3) if s < 1e-6 else turn(axis / s, math.atan2(s, rest @ want))


def work(args):
    """One hold, as a row of the table and as the glove looks in it."""
    name, rifles, path = args
    import bpy  # noqa: F401  (mathutils comes with it)
    spec, glove = HOLDS[name], Glove(path)
    for what in spec["on"]:
        if what.startswith("hand/"):
            # (his other hand is in the way already: closed on the thing as it will be, and turned to face as Godot's triangles do)
            there, _ = glove.posed(*fit(what[5:], HOLDS[what[5:]], rifles, glove))
            rifles = {**rifles, what: there.reshape(-1, 3, 3)[:, ::-1].reshape(-1)}
    hand, bends = fit(name, spec, rifles, glove)
    arm = arm_turn(hand, spec["elbow"])
    mirror = np.diag((-1.0, 1.0, 1.0)) if spec["side"] == LEFT else np.eye(3)

    def out(r):
        return [round(x, 5) for x in quaternion(mirror @ r @ mirror)]

    bones = {"ForeArm": out(arm)}
    for k in NAMES:
        for j, r in enumerate(finger(k, bends[k])):
            bones[k + str(j + 1)] = out(r)
    row = {"side": spec["side"], "at": (mirror @ hand[1]).round(5).tolist(), "turn": out(hand[0]), "bones": bones,
        "bend": {k: np.round(v, 3).tolist() for k, v in bends.items()}}
    at, normal = glove.posed(hand, bends, arm)
    return name, row, {"at": at @ mirror, "normal": normal @ mirror, "left": spec["side"] == LEFT}


def main():
    ask = argparse.ArgumentParser()
    ask.add_argument("--rifles", required=True)
    ask.add_argument("--glove", required=True)
    ask.add_argument("--out", required=True)
    ask.add_argument("--only", default="")
    ask.add_argument("--look", default="")
    a = ask.parse_args()
    rifles = json.load(open(a.rifles))
    rifles["bar"] = bar(0.0145)
    table = json.load(open(a.out)) if os.path.exists(a.out) else {}
    names = [k for k in HOLDS if not a.only or k in a.only.split(",")]
    with multiprocessing.Pool() as pool:
        for name, row, seen in pool.imap(work, [(k, rifles, a.glove) for k in names]):
            table[name] = row
            if a.look:
                np.savez(os.path.join(a.look, name.replace(" ", "_") + ".npz"), **seen)
    with open(a.out, "w") as f:
        json.dump(table, f, indent="\t")


if __name__ == "__main__":
    main()
