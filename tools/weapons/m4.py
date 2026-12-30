"""The M4A1 as its owner sees it: SOPMOD Block II, a railed fore-end in earth brown, a
holographic sight, a polymer magazine and the short stock run in.

    python tools/weapons/m4.py OUT_DIR [--size 4096] [--samples 8] [--no-bake]

Its measures are the real rifle's; the origin is the knuckle of the trigger hand on the
grip, the bore `B` above it, as FirstPersonArms has the character hold his carbine.
"""

import argparse
import math
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import hard_surface as hs
import bmesh
import bpy
from mathutils import Matrix
from hard_surface import box, circle, cut, front, joined, mirrored, place, rail, rod, rounded, side, soften, text, turned

B = 0.137  # the bore
TOP = B + 0.0315  # the top of the rail along the receiver
FACE = 0.196  # the front of the receiver, where the fore-end begins
REAR = -0.016  # and the back of it
FORE = 0.505  # the front of the fore-end
MUZZLE = 0.6185

FINISHES = {
    # hard anodised aluminium: nearly black, a little grey-violet, bright where it's rubbed
    "alloy": {"colour": (0.030, 0.030, 0.033), "metal": 0.35, "bare": 1.0, "rough": 0.52, "worn": (0.34, 0.33, 0.32), "wear": 1.0, "grain": 0.16},
    # the fore-end's brown anodising
    "brown": {"colour": (0.165, 0.112, 0.067), "metal": 0.3, "bare": 1.0, "rough": 0.5, "worn": (0.46, 0.41, 0.35), "wear": 1.0, "grain": 0.16},
    "steel": {"colour": (0.036, 0.035, 0.034), "metal": 0.6, "bare": 1.0, "rough": 0.46, "worn": (0.30, 0.29, 0.28), "wear": 1.0, "grain": 0.1},
    "bolt": {"colour": (0.25, 0.24, 0.235), "metal": 1.0, "bare": 1.0, "rough": 0.3, "worn": (0.45, 0.44, 0.43), "wear": 0.6, "grain": 0.04},
    "polymer": {"colour": (0.022, 0.022, 0.023), "metal": 0.0, "bare": 0.0, "rough": 0.64, "worn": (0.075, 0.074, 0.072), "wear": 0.6, "worn_rough": 0.42, "grain": 0.42, "grain_size": 1100.0},
    "rubber": {"colour": (0.016, 0.016, 0.016), "metal": 0.0, "bare": 0.0, "rough": 0.86, "worn": (0.04, 0.04, 0.04), "wear": 0.3, "worn_rough": 0.7, "grain": 0.25},
    "sight": {"colour": (0.026, 0.026, 0.028), "metal": 0.25, "bare": 1.0, "rough": 0.58, "worn": (0.30, 0.29, 0.28), "wear": 0.9, "grain": 0.2},
    "paint": {"colour": (0.42, 0.41, 0.38), "metal": 0.0, "bare": 0.0, "rough": 0.7, "worn": (0.2, 0.2, 0.19), "wear": 0.5, "grain": 0.0, "dirt": 0.3},
    "red": {"colour": (0.35, 0.02, 0.015), "metal": 0.0, "bare": 0.0, "rough": 0.6, "worn": (0.2, 0.05, 0.04), "wear": 0.3, "grain": 0.0},
    "brass": {"colour": (0.60, 0.38, 0.13), "metal": 1.0, "bare": 1.0, "rough": 0.3, "worn": (0.7, 0.5, 0.22), "wear": 0.3, "grain": 0.0, "dirt": 0.3},
    "copper": {"colour": (0.52, 0.24, 0.12), "metal": 1.0, "bare": 1.0, "rough": 0.32, "worn": (0.6, 0.32, 0.18), "wear": 0.3, "grain": 0.0, "dirt": 0.3},
    "glass": {"colour": (0.01, 0.012, 0.018), "metal": 0.0, "bare": 0.0, "rough": 0.08, "worn": (0.01, 0.01, 0.01), "wear": 0.0, "worn_rough": 0.08, "grain": 0.0, "dirt": 0.0},
}


def upper():
    # the forged body: round over the bolt, flat down its sides, a neck up to the rail
    s = [(0.0118, B - 0.0135), (0.0128, B - 0.010), (0.0162, B - 0.004), (0.0170, B + 0.002), (0.0162, B + 0.0085), (0.0128, B + 0.0145), (0.0085, B + 0.0190), (0.0078, B + 0.0245)]
    body = front("upper", s + [(-x, y) for x, y in reversed(s)], REAR + 0.004, FACE - 0.004, "alloy")
    # the ejection port, the bolt behind it, and the groove the charging handle runs in
    port = box("port", (0.014, 0.115, B + 0.001), (0.02, 0.062, 0.0165), "alloy", bevel=0.002)
    bore = turned("bore", [(-0.03, 0.0127), (0.19, 0.0127)], "alloy", y=B, sides=28)
    slot = box("slot", (0, 0.02, B + 0.0165), (0.0132, 0.16, 0.0085), "alloy")
    cut(body, port, bore, slot)
    soften(body, 0.0009, 2, 35)
    # the ring the barrel nut screws on to
    turned("nut_ring", [(FACE - 0.006, 0.0128), (FACE - 0.006, 0.0182), (FACE - 0.0052, 0.0190), (FACE + 0.0002, 0.0190), (FACE + 0.001, 0.0182), (FACE + 0.001, 0.0128)], "alloy", y=B)
    rail("top_rail", REAR + 0.006, FACE, TOP, "alloy", foot=0.0)
    # the hump behind the port that throws the cases clear, and the forward assist
    side("deflector", [(0.079, B + 0.013), (0.083, B - 0.009), (0.072, B - 0.011), (0.055, B - 0.009), (0.066, B + 0.012)], 0.011, "alloy", x=0.0185, bevel=0.0025, steps=3)
    rod("assist_tube", (0.0165, 0.066, B + 0.0035), (0.0285, 0.018, B + 0.0035), 0.0082, "alloy", sides=28, chamfer=0.001)
    rod("assist", (0.0265, 0.026, B + 0.0035), (0.0318, 0.005, B + 0.0035), 0.0064, "steel", sides=28, chamfer=0.0012)
    for i in range(3):
        d = i * 0.0032
        rod("assist_ring", (0.0282 + d * 0.24, 0.0190 - d, B + 0.0035), (0.0286 + d * 0.24, 0.0174 - d, B + 0.0035), 0.0070, "steel", sides=28, chamfer=0.0004)
    # the port's cover, hanging open on its rod
    rod("cover_rod", (0.0172, 0.076, B - 0.0095), (0.0172, 0.153, B - 0.0095), 0.0016, "steel", sides=12)
    lid = front("cover", [(0.0170, B - 0.0095), (0.0184, B - 0.0095), (0.0215, B - 0.0265), (0.0200, B - 0.0268)], 0.0815, 0.1475, "alloy", bevel=0.0005)
    joined(lid, box("cover_catch", (0.0222, 0.115, B - 0.018), (0.002, 0.014, 0.006), "alloy", bevel=0.0006))
    # the lugs that hold it to the lower
    for f in (0.0105, 0.178):
        side("lug", circle(f, B - 0.017, 0.0058, 20), 0.0125, "alloy", bevel=0.0006)


def lower():
    y0 = B - 0.0138  # where the two halves of the receiver meet
    body = side("lower", [(REAR + 0.002, y0), (FACE - 0.012, y0), (FACE - 0.009, y0 - 0.006), (FACE - 0.013, y0 - 0.017), (0.176, y0 - 0.0215), (0.0925, y0 - 0.0355), (0.076, y0 - 0.0360), (0.012, y0 - 0.0330), (-0.006, y0 - 0.0300), (-0.0135, y0 - 0.0170)], 0.0228, "alloy")
    # the wall round the magazine, wider and flared at its mouth
    well = side("well", [(0.0935, y0), (0.1735, y0), (0.1755, y0 - 0.010), (0.1735, y0 - 0.0545), (0.1755, y0 - 0.0600), (0.1745, y0 - 0.0625), (0.0905, y0 - 0.0545), (0.0895, y0 - 0.0515), (0.0920, y0 - 0.0470)], 0.0292, "alloy")
    hole = side("hole", [(0.0985, y0 + 0.02), (0.1645, y0 + 0.02), (0.1645, y0 - 0.08), (0.0985, y0 - 0.08)], 0.0232, "alloy", bevel=0.001)
    soften(body, 0.0012, 3, 35)
    joined(body, well)
    cut(body, hole)
    soften(body, 0.0009, 2, 40)
    # serrations down the front of the well
    for i in range(7):
        rod("grip_line", (-0.010, 0.1748, y0 - 0.018 - i * 0.0048), (0.010, 0.1748, y0 - 0.018 - i * 0.0048), 0.0010, "alloy", sides=8)
    # the tower the stock's tube screws into, its castle nut and plate
    turned("tower", [(REAR + 0.016, 0.0150), (REAR + 0.016, 0.0186), (REAR + 0.015, 0.0196), (-0.0175, 0.0196), (-0.0187, 0.0186), (-0.0187, 0.0150)], "alloy", y=B)
    side("web", [(REAR + 0.014, B - 0.012), (-0.0175, B - 0.012), (-0.0165, B - 0.026), (-0.006, B - 0.040), (0.004, B - 0.040)], 0.0215, "alloy", bevel=0.002, steps=3)
    side("plate", [(-0.0190, B + 0.0175), (-0.0190, B - 0.0300), (-0.0222, B - 0.0300), (-0.0222, B + 0.0175)], 0.0270, "steel", bevel=0.0009)
    nut = turned("castle", [(-0.0315, 0.0145), (-0.0315, 0.0172), (-0.0307, 0.0180), (-0.0232, 0.0180), (-0.0224, 0.0172), (-0.0224, 0.0145)], "steel", y=B, sides=48)
    for i in range(6):
        a = math.tau * i / 6 + 0.3
        cut(nut, place(box("notch", (0, 0, 0), (0.0052, 0.0050, 0.0040), "steel"), (0.0182 * math.sin(a), -0.0310, B + 0.0182 * math.cos(a)), (0, math.degrees(a), 0)))
    # the trigger guard, open below for a gloved finger
    side("guard", [(0.0905, y0 - 0.0500), (0.0905, y0 - 0.0535), (0.078, y0 - 0.0645), (0.070, y0 - 0.0672), (0.034, y0 - 0.0660), (0.022, y0 - 0.0590), (0.012, y0 - 0.0425), (0.0165, y0 - 0.0400), (0.0255, y0 - 0.0560), (0.0360, y0 - 0.0622), (0.069, y0 - 0.0634), (0.0755, y0 - 0.0612), (0.0865, y0 - 0.0500)], 0.0125, "alloy", bevel=0.0011)
    side("trigger", [(0.0560, y0 - 0.0300), (0.0655, y0 - 0.0300), (0.0650, y0 - 0.0400), (0.0672, y0 - 0.0490), (0.0720, y0 - 0.0570), (0.0700, y0 - 0.0585), (0.0632, y0 - 0.0530), (0.0590, y0 - 0.0440)], 0.0068, "steel", part="trigger", bevel=0.0010, steps=3)
    # pins: hammer, trigger, pivot and takedown, on both sides
    for f, y, r in ((0.0530, y0 - 0.0135, 0.0025), (0.0740, y0 - 0.0215, 0.0025), (0.0105, B - 0.0200, 0.0036), (0.178, B - 0.0195, 0.0038)):
        turned("pin", [(-0.0122, 0), (-0.0122, r - 0.0006), (-0.0118, r), (0.0118, r), (0.0122, r - 0.0006), (0.0122, 0)], "steel", x=f, y=y, sides=20, along="x")
    # the selector: a drum and its lever, the markings round it
    for s in (-1, 1):
        x = s * 0.0114
        drum = turned("drum", [(0, 0), (0, 0.0056), (0.0022, 0.0056), (0.0026, 0.0050), (0.0026, 0)], "steel", sides=28, along="x")
        lever = side("lever", [(0.0, 0.0040), (0.0165, 0.0026), (0.0195, 0.0), (0.0165, -0.0030), (0.0, -0.0040)], 0.0030, "steel", x=0.0030, bevel=0.0008)
        for ob in (drum, lever):
            if s < 0:
                ob.data.transform(Matrix.Scale(-1, 4, (1, 0, 0)))
                ob.data.flip_normals()
            place(ob, (x, 0.0255, y0 - 0.0165))
        text("SAFE", (s * 0.01145, 0.0475, y0 - 0.0155), 0.0032, s)
        text("SEMI", (s * 0.01145, 0.0255, y0 - 0.0075), 0.0032, s)
        text("AUTO", (s * 0.01145, 0.0070, y0 - 0.0165), 0.0032, s)
        turned("mark", [(0, 0), (0, 0.0009), (0.00015, 0.0009), (0.00015, 0)], "red", x=0.0255, y=y0 - 0.0096, sides=12, along="x", at=s * 0.0114 - (0.00015 if s < 0 else 0))
    text("M4A1 CARBINE", (-0.01475, 0.1330, y0 - 0.0215), 0.0044, -1)
    text("CAL 5.56 MM", (-0.01475, 0.1330, y0 - 0.0285), 0.0032, -1)
    text("SER 0417263", (-0.01475, 0.1330, y0 - 0.0345), 0.0032, -1)
    # the magazine catch and its fence, on the right; the bolt catch on the left
    side("fence", rounded(0.0755, y0 - 0.0280, 0.0935, y0 - 0.0120, 0.0045), 0.0035, "alloy", x=0.0125, bevel=0.0012)
    turned("mag_button", [(0.0138, 0), (0.0138, 0.0052), (0.0163, 0.0052), (0.0168, 0.0046), (0.0168, 0)], "steel", x=0.0845, y=y0 - 0.0200, sides=28, along="x")
    for i in range(4):
        rod("ridge", (0.0168, 0.0808, y0 - 0.0225 + i * 0.0017), (0.0168, 0.0882, y0 - 0.0225 + i * 0.0017), 0.0004, "steel", sides=6)
    side("bolt_catch", [(0.0870, y0 - 0.0045), (0.0930, y0 - 0.0045), (0.0935, y0 - 0.0150), (0.0965, y0 - 0.0200), (0.0965, y0 - 0.0290), (0.0840, y0 - 0.0290), (0.0840, y0 - 0.0200), (0.0868, y0 - 0.0150)], 0.0034, "steel", x=-0.0137, bevel=0.0008)
    side("catch_pad", rounded(0.0835, y0 - 0.0140, 0.0970, y0 - 0.0010, 0.0042), 0.0032, "steel", x=-0.0148, bevel=0.0010)
    # the pistol grip: a hand-shaped block with a beavertail, a flat pad and a cap
    side("grip", [(0.0215, y0 - 0.0330), (0.0290, y0 - 0.0430), (0.0225, y0 - 0.0600), (0.0135, y0 - 0.0760), (0.0085, y0 - 0.0900), (-0.0010, y0 - 0.1180), (-0.0030, y0 - 0.1275), (-0.0330, y0 - 0.1200), (-0.0315, y0 - 0.1090), (-0.0205, y0 - 0.0800), (-0.0135, y0 - 0.0560), (-0.0150, y0 - 0.0400), (-0.0245, y0 - 0.0270), (-0.0140, y0 - 0.0265)], 0.0290, "polymer", bevel=0.0075, steps=5)
    for i in range(9):
        t = i / 8
        f, y = -0.0160 - 0.0148 * t, y0 - 0.0660 - 0.0420 * t
        rod("grip_rib", (-0.0100, f - 0.0002, y), (0.0100, f - 0.0002, y), 0.0009, "rubber", sides=8)
    # the bolt and its carrier, seen through the open port, run back by each round
    turned("carrier", [(0.020, 0), (0.020, 0.0110), (0.0215, 0.0123), (0.1420, 0.0123), (0.1432, 0.0112), (0.1432, 0.0085), (0.156, 0.0085), (0.157, 0.0078), (0.157, 0)], "bolt", part="bolt", y=B, sides=36)
    for i in range(6):
        box("carrier_cut", (0.0120, 0.094 + i * 0.0052, B + 0.0015), (0.0014, 0.0024, 0.0070), "steel", part="bolt")
    rod("gas_key", (0.0, 0.092, B + 0.0138), (0.0, 0.150, B + 0.0138), 0.0042, "steel", part="bolt", sides=16)


def handle():
    """The charging handle: a stem in the rail's groove and two swept wings to pull it by."""
    y = B + 0.0215
    box("stem", (0, 0.010, y), (0.0126, 0.05, 0.0070), "alloy", part="handle", bevel=0.0008)
    plan = [(-0.0105, -0.0140), (0.0105, -0.0140), (0.0120, -0.0125), (0.0270, -0.0080), (0.0305, -0.0045), (0.0300, 0.0005), (0.0255, 0.0020), (0.0170, -0.0015), (0.0085, -0.0020)]
    plan += [(-x, f) for x, f in reversed(plan[2:])]
    bm = bmesh.new()
    bm.faces.new([bm.verts.new((x, f, y - 0.0040)) for x, f in plan])
    out = bmesh.ops.extrude_face_region(bm, geom=list(bm.faces))
    bmesh.ops.translate(bm, vec=(0, 0, 0.0080), verts=[v for v in out["geom"] if isinstance(v, bmesh.types.BMVert)])
    wings = soften(hs._object("wings", bm, "alloy", "handle"), 0.0014, 3)
    place(wings, (0, -0.0055, 0))
    for s in (-1, 1):
        for i in range(5):
            x = s * (0.0160 + i * 0.0024)
            f = -0.0168 + i * 0.00085
            rod("groove", (x, f, y - 0.0028), (x, f, y + 0.0028), 0.0007, "alloy", part="handle", sides=8)
    rod("latch_pin", (-0.0128, -0.0095, y - 0.0043), (-0.0128, -0.0095, y + 0.0043), 0.0015, "steel", part="handle", sides=12)


def stock():
    turned("tube", [(-0.022, 0.0145), (-0.190, 0.0145), (-0.1915, 0.0135), (-0.1915, 0)], "alloy", y=B, sides=36)
    side("tube_key", [(-0.030, B - 0.013), (-0.186, B - 0.013), (-0.186, B - 0.0215), (-0.030, B - 0.0215)], 0.0100, "alloy", bevel=0.0010)
    for i in range(5):
        turned("tube_hole", [(0, 0), (0, 0.0024), (0.0004, 0.0024), (0.0004, 0)], "rubber", x=0.0, y=-0.040 - i * 0.017, sides=16, along="y", at=B - 0.02195)
    s = side("stock", [(-0.082, B + 0.0185), (-0.2040, B + 0.0185), (-0.2085, B + 0.0140), (-0.2130, B - 0.1080), (-0.2090, B - 0.1130), (-0.1960, B - 0.1130), (-0.1820, B - 0.0900), (-0.1500, B - 0.0480), (-0.1180, B - 0.0330), (-0.0820, B - 0.0300)], 0.0400, "polymer", bevel=0.0060, steps=4)
    hole = turned("tube_bore", [(-0.05, 0.0152), (-0.195, 0.0152)], "polymer", y=B, sides=32)
    window = side("window", [(-0.1500, B - 0.0310), (-0.1890, B - 0.0310), (-0.1920, B - 0.0780), (-0.1870, B - 0.0800)], 0.08, "polymer")
    cut(s, hole, window)
    for x in (-0.0215, 0.0215):
        rod("cell_tube", (x, -0.092, B - 0.0040), (x, -0.200, B - 0.0040), 0.0105, "polymer", sides=24, chamfer=0.0018)
    side("lever", [(-0.095, B - 0.0310), (-0.135, B - 0.0360), (-0.139, B - 0.0440), (-0.133, B - 0.0445), (-0.096, B - 0.0380)], 0.0145, "polymer", bevel=0.0014)
    side("pad", [(-0.2060, B + 0.0190), (-0.2160, B + 0.0150), (-0.2215, B - 0.1080), (-0.2130, B - 0.1150), (-0.2100, B - 0.1130)], 0.0385, "rubber", bevel=0.0035, steps=3)


def fore_end():
    turned("barrel", [(FACE, 0.0118), (0.225, 0.0118), (0.226, 0.0094), (0.395, 0.0094), (0.396, 0.0099), (0.424, 0.0099), (0.425, 0.0092), (0.556, 0.0092), (0.5575, 0.0075), (0.572, 0.0075)], "steel", y=B, sides=32)
    turned("gas_block", [(0.392, 0.0098), (0.392, 0.0128), (0.393, 0.0136), (0.417, 0.0136), (0.418, 0.0128), (0.418, 0.0098)], "steel", y=B, sides=28)
    # the flash hider: a closed-bottomed cage of slots
    hider = turned("hider", [(0.566, 0.0070), (0.566, 0.0102), (0.5675, 0.0111), (0.578, 0.0111), (0.5795, 0.0104), (0.5815, 0.0104), (0.583, 0.0110), (MUZZLE - 0.0012, 0.0110), (MUZZLE, 0.0100), (MUZZLE, 0.0062), (MUZZLE - 0.006, 0.0045), (0.574, 0.0042), (0.574, 0)], "steel", y=B, sides=36)
    for i in range(5):
        a = math.radians(-72 + 36 * i)
        slot = box("slot", (0, 0, 0), (0.0036, 0.0255, 0.012), "steel", bevel=0.0016, steps=3)
        cut(hider, place(slot, (0.0105 * math.sin(a), 0.5995, B + 0.0105 * math.cos(a)), (0, math.degrees(a), 0)))
    # the fore-end itself: an octagon tube, a rail on each of its four sides, holes between them
    w = 0.0198
    c = 0.0112
    octagon = [(w, -c), (w, c), (c, w), (-c, w), (-w, c), (-w, -c), (-c, -w), (c, -w)]
    tube = front("tube", [(x, y + B) for x, y in octagon], FACE + 0.0018, FORE, "brown")
    inner = front("inner", [(x * 0.86, y * 0.86 + B) for x, y in octagon], FACE - 0.01, FORE + 0.01, "brown")
    cutters = [inner]
    for k in range(4):
        a = 45 + 90 * k
        for i in range(8):
            oblong = turned("oblong", [(0, 0.0042), (0.02, 0.0042)], "brown", sides=20, along="y", at=0.010)
            # (a round hole drawn out along the bore)
            for v in oblong.data.vertices:
                v.co.y += math.copysign(0.0085, v.co.y) if abs(v.co.y) > 1e-6 else 0.0
            f = FACE + 0.028 + i * 0.036
            cutters.append(place(oblong, (0, f, B), (0, a, 0)))
    one = cutters[1]
    one_and_more = cutters[2:]
    # (all the holes in one cut: they don't touch)
    bpy.ops.object.select_all(action="DESELECT")
    for ob in cutters[1:]:
        ob.select_set(True)
    bpy.context.view_layer.objects.active = one
    for ob in one_and_more:
        hs.made.remove(ob)
    bpy.ops.object.join()
    cut(tube, inner, one)
    soften(tube, 0.0006, 2, 25)
    top = TOP - B
    rail("rail_top", FACE + 0.0018, FORE, TOP, "brown", foot=0.004, first=0.0032)
    for angle in (90, 180, 270):
        rail("rail_side", FACE + 0.022, FORE - 0.003, B + top - 0.0025, "brown", foot=0.004, angle=angle, about=(0.0, B), first=0.001)
    # the bolts that clamp it, either side at the back
    for s in (-1, 1):
        for f in (0.2045, 0.2135):
            turned("bolt_head", [(0, 0), (0, 0.0034), (0.0022, 0.0034), (0.0027, 0.0029), (0.0027, 0.0017), (0.0010, 0.0015), (0.0010, 0)], "steel", x=f, y=B - 0.0155, sides=20, along="x", at=0.0165)
            if s < 0:
                hs.place(hs.made[-1], (0, 0, 0)).data.transform(Matrix.Scale(-1, 4, (1, 0, 0)))
                hs.made[-1].data.flip_normals()
    # ribbed rubber covers on the side and bottom rails, under his hand
    for angle in (90, 180, 270):
        for f0, f1 in ((0.232, 0.392),):
            half = [(0.0126, -0.0062), (0.0126, 0.0016), (0.0108, 0.0034), (-0.0108, 0.0034), (-0.0126, 0.0016), (-0.0126, -0.0062), (-0.0109, -0.0062), (-0.0109, -0.0002), (0.0109, -0.0002), (0.0109, -0.0062)]
            yy = B + top - 0.0025
            cover = front("cover", [(x, y + yy) for x, y in half], f0, f1, "rubber", bevel=0.0006)
            turn = Matrix.Translation((0, 0, B)) @ Matrix.Rotation(math.radians(angle), 4, "Y") @ Matrix.Translation((0, 0, -B))
            cover.data.transform(turn)
            n = int((f1 - f0 - 0.008) / 0.0062)
            for i in range(n):
                rib = box("rib", (0, f0 + 0.007 + i * 0.0062, yy + 0.0038), (0.0196, 0.0030, 0.0018), "rubber", bevel=0.0007)
                rib.data.transform(turn)
    # a torch on the right rail, near the front, its lead run back along the top
    x, y = 0.0445, B + 0.0065
    turned("torch", [(0.418, 0), (0.418, 0.0088), (0.4195, 0.0102), (0.431, 0.0102), (0.432, 0.0095), (0.470, 0.0095), (0.4755, 0.0128), (0.4765, 0.0134), (0.4955, 0.0134), (0.497, 0.0126), (0.497, 0.0112), (0.4935, 0.0108)], "alloy", x=x, y=y, sides=36)
    turned("lens", [(0.4930, 0.0110), (0.4932, 0)], "glass", x=x, y=y, sides=36)
    for i in range(9):
        turned("knurl", [(0.4355 + i * 0.0036, 0.0094), (0.4360 + i * 0.0036, 0.0100), (0.4375 + i * 0.0036, 0.0100), (0.4380 + i * 0.0036, 0.0094)], "alloy", x=x, y=y, sides=24)
    box("torch_mount", (0.0325, 0.4500, B + 0.002), (0.0100, 0.0250, 0.0235), "alloy", bevel=0.0016)
    turned("torch_screw", [(0, 0), (0, 0.0056), (0.0050, 0.0056), (0.0056, 0.0050), (0.0056, 0)], "steel", x=0.0325, y=0.4500, sides=18, along="y", at=B - 0.0145)


def sights():
    """The holographic sight, and the folded iron sights before and behind it."""
    f0, f1 = 0.0760, 0.1720
    base = side("holo_base", [(f0, TOP - 0.0035), (f0, TOP + 0.0200), (f0 + 0.0030, TOP + 0.0235), (0.1180, TOP + 0.0235), (0.1220, TOP + 0.0205), (f1 - 0.006, TOP + 0.0205), (f1, TOP + 0.0150), (f1, TOP - 0.0035)], 0.0360, "sight", bevel=0.0018, steps=3)
    seat = front("seat", [(-0.0108, TOP - 0.01), (0.0108, TOP - 0.01), (0.0108, TOP + 0.0002), (-0.0108, TOP + 0.0002)], f0 - 0.01, f1 + 0.01, "sight")
    cut(base, seat)
    # the hood: a square-shouldered arch round the window, thick at its feet
    hood0, hood1 = 0.1010, 0.1430
    outer = [(-0.0235, TOP + 0.0120), (0.0235, TOP + 0.0120), (0.0235, TOP + 0.0480), (0.0205, TOP + 0.0545), (0.0150, TOP + 0.0575), (-0.0150, TOP + 0.0575), (-0.0205, TOP + 0.0545), (-0.0235, TOP + 0.0480)]
    hood = front("hood", outer, hood0, hood1, "sight")
    window = front("window", rounded(-0.0168, WINDOW0, 0.0168, WINDOW1, 0.0045), 0.05, 0.20, "sight")
    slope = side("slope", [(hood1 - 0.0125, TOP + 0.07), (hood1 + 0.005, TOP + 0.030), (hood1 + 0.02, TOP + 0.07)], 0.08, "sight")
    under = front("under", [(-0.0178, TOP + 0.0), (0.0178, TOP + 0.0), (0.0178, TOP + 0.0200), (-0.0178, TOP + 0.0200)], 0.05, 0.20, "sight")
    cut(hood, window, slope, under)
    soften(hood, 0.0010, 3, 30)
    # inside it, the frame that holds the glass
    frame = front("frame", rounded(-0.0170, WINDOW0 - 0.0002, 0.0170, WINDOW1 + 0.0002, 0.0046), 0.1165, 0.1200, "rubber")
    cut(frame, front("frame_hole", rounded(-0.0156, WINDOW0 + 0.0012, 0.0156, WINDOW1 - 0.0012, 0.0036), 0.1, 0.14, "rubber"))
    # screws in the hood's sides, the battery's cap, the two buttons, the lever that clamps it
    for s in (-1, 1):
        for f in (0.1085, 0.1300):
            ob = turned("hood_screw", [(0.0232, 0), (0.0232, 0.0030), (0.0243, 0.0030), (0.0247, 0.0026), (0.0247, 0.0015), (0.0238, 0.0013), (0.0238, 0)], "steel", x=f, y=TOP + 0.0170, sides=20, along="x")
            if s < 0:
                mirrored(ob)
                hs.made.remove(ob)
                bpy.data.objects.remove(ob)
    turned("battery", [(0.0165, 0), (0.0165, 0.0095), (0.0245, 0.0095), (0.0255, 0.0085), (0.0255, 0)], "sight", x=0.1575, y=TOP + 0.0090, sides=32, along="x")
    for i in range(14):
        a = math.tau * i / 14
        rod("cap_grip", (0.0172, 0.1575 + 0.0095 * math.cos(a), TOP + 0.0090 + 0.0095 * math.sin(a)), (0.0240, 0.1575 + 0.0095 * math.cos(a), TOP + 0.0090 + 0.0095 * math.sin(a)), 0.0008, "sight", sides=6)
    for y in (TOP + 0.0145, TOP + 0.0055):
        side("button", rounded(0.0800, y - 0.0033, 0.0920, y + 0.0033, 0.0024), 0.0030, "rubber", x=-0.0186, bevel=0.0009)
    box("clamp", (0.0190, 0.1180, TOP - 0.0030), (0.0070, 0.0420, 0.0085), "sight", bevel=0.0012)
    side("clamp_lever", [(0.0930, TOP - 0.0060), (0.0930, TOP + 0.0005), (0.1000, TOP + 0.0020), (0.1360, TOP + 0.0020), (0.1360, TOP - 0.0060)], 0.0036, "steel", x=0.0243, bevel=0.0009)
    # its back, which he looks over: a plate let into it, a screw at each corner, its name
    box("back_plate", (0, f0 - 0.0002, TOP + 0.0098), (0.0290, 0.0014, 0.0155), "sight", bevel=0.0006)
    for sx in (-1, 1):
        for sy in (-1, 1):
            turned("back_screw", [(f0 - 0.0017, 0), (f0 - 0.0017, 0.0008), (f0 - 0.0010, 0.0010), (f0 - 0.0010, 0.0015), (f0 - 0.0014, 0.0019), (f0 - 0.0005, 0.0019)], "steel", x=sx * 0.0121, y=TOP + 0.0098 + sy * 0.0054, sides=18)
    text("HWS", (-0.01815, 0.1480, TOP + 0.0100), 0.0052, -1)
    # the folded iron sights: a hinge block and the leaf lying flat on the rail
    for f, ahead in ((0.0250, -1), (0.4900, -1)):
        box("bus_block", (0, f, TOP + 0.0014), (0.0250, 0.0190, 0.0095), "sight", bevel=0.0013)
        leaf = box("bus_leaf", (0, f + ahead * 0.0190, TOP + 0.0042), (0.0215, 0.0270, 0.0052), "sight", bevel=0.0012)
        cut(leaf, box("leaf_hole", (0, f + ahead * 0.0215, TOP + 0.0042), (0.0110, 0.0125, 0.02), "sight", bevel=0.0015))
        rod("bus_pin", (-0.0138, f + ahead * 0.0045, TOP + 0.0036), (0.0138, f + ahead * 0.0045, TOP + 0.0036), 0.0021, "steel", sides=14, chamfer=0.0005)
        turned("bus_screw", [(-0.0140, 0), (-0.0140, 0.0036), (-0.0118, 0.0036)], "steel", x=f + 0.0035, y=TOP - 0.0012, sides=16, along="x")


WINDOW0 = TOP + 0.0245  # the glass, from its bottom edge to its top
WINDOW1 = TOP + 0.0520


def magazine():
    """A thirty-round polymer magazine: straight in the well, curving forward below it."""
    y0 = B - 0.0138
    rows = 14
    top, bottom = y0 - 0.0060, y0 - 0.1850
    centre = []
    for i in range(rows + 1):
        t = i / rows
        y = top + (bottom - top) * t
        below = max(0.0, (y0 - 0.045) - y)
        centre.append((0.1315 + 0.90 * below * below + 0.045 * below, y))

    def outline(half_back, half_front, a, b):
        pts = centre[a : b + 1]
        return [(f + half_front, y) for f, y in pts] + [(f - half_back, y) for f, y in reversed(pts)]

    side("mag_body", outline(0.0315, 0.0315, 0, rows), 0.0222, "polymer", part="magazine", bevel=0.0022, steps=3)
    # the thicker shell below the well, with its waffle of ribs
    side("mag_shell", outline(0.0332, 0.0332, 5, rows - 1), 0.0250, "polymer", part="magazine", bevel=0.0024, steps=3)
    for i in range(5, rows - 1):
        f, y = centre[i]
        f2, y2 = centre[i + 1]
        lean = math.degrees(math.atan2(f2 - f, y - y2))
        for s in (-1, 1):
            for k in (-1, 1):
                box("mag_rib", (s * 0.0126, (f + f2) / 2 + k * 0.0150, (y + y2) / 2), (0.0016, 0.0215, 0.0068), "polymer", part="magazine", bevel=0.0007, turn=(lean, 0, 0))
        for k in (-1, 1):
            box("mag_ridge", (0, (f + f2) / 2 + k * 0.0333, (y + y2) / 2), (0.0165, 0.0016, 0.0050), "polymer", part="magazine", bevel=0.0006, turn=(lean, 0, 0))
    f, y = centre[rows]
    lean = math.degrees(math.atan2(centre[rows][0] - centre[rows - 1][0], centre[rows - 1][1] - centre[rows][1]))
    box("mag_floor", (0, f, y + 0.001), (0.0285, 0.0740, 0.0105), "polymer", part="magazine", bevel=0.0024, steps=3, turn=(lean, 0, 0))
    # the feed lips, the follower's spring hidden, and the top two rounds between them
    for s in (-1, 1):
        front("lip", [(s * 0.0111, top - 0.004), (s * 0.0111, top + 0.0055), (s * 0.0072, top + 0.0085), (s * 0.0058, top + 0.0072), (s * 0.0092, top + 0.0040), (s * 0.0092, top - 0.004)], 0.1005, 0.1420, "polymer", part="magazine", bevel=0.0004)
    for x, yy in ((-0.0022, top + 0.0042), (0.0036, top - 0.0030)):
        turned("round_case", [(0.1015, 0), (0.1015, 0.0046), (0.1025, 0.0048), (0.1033, 0.0048), (0.1036, 0.0042), (0.1046, 0.0042), (0.1050, 0.0048), (0.1385, 0.0045), (0.1418, 0.0032), (0.1465, 0.0032)], "brass", part="magazine", x=x, y=yy, sides=20)
        turned("round_ball", [(0.1460, 0.00284), (0.1490, 0.00284), (0.1530, 0.0023), (0.1570, 0.0012), (0.1588, 0)], "copper", part="magazine", x=x, y=yy, sides=20)


def main():
    args = argparse.ArgumentParser()
    args.add_argument("out")
    args.add_argument("--size", type=int, default=4096)
    args.add_argument("--samples", type=int, default=8)
    args.add_argument("--no-bake", action="store_true")
    a = args.parse_args()
    hs.reset()
    for build in (upper, lower, handle, stock, fore_end, sights, magazine):
        build()
        print(build.__name__, sum(len(p.vertices) - 2 for ob in hs.made for p in ob.data.polygons), flush=True)
    os.makedirs(a.out, exist_ok=True)
    if a.no_bake:
        # (kept as separate shapes, to look at in Blender)
        bpy.ops.wm.save_as_mainfile(filepath=os.path.join(os.path.abspath(a.out), "m4.blend"))
        return
    parts = hs.bake(hs.made, FINISHES, a.size, a.samples, 5 if a.size > 2048 else 3, a.out, "m4")
    hs.write(parts, os.path.join(a.out, "m4.glb"))


if __name__ == "__main__":
    main()
