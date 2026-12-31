"""What hangs on more than one rifle: a torch, an aiming laser, the grips under the fore-end,
a suppressor. Each is built where it's told, so the scripts that call these (m4_kit, akm_kit)
place it on their own rifle's rails.
"""

import math
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from hard_surface import box, cut, front, rod, side, soften, text, turned
from mathutils import Matrix

# (as m4.FINISHES: colour, metal, roughness, and what shows where it's worn)
FINISHES = {
    "alloy": {"colour": (0.030, 0.030, 0.033), "metal": 0.35, "bare": 1.0, "rough": 0.52, "worn": (0.34, 0.33, 0.32), "wear": 1.0, "grain": 0.16},
    "steel": {"colour": (0.036, 0.035, 0.034), "metal": 0.6, "bare": 1.0, "rough": 0.46, "worn": (0.30, 0.29, 0.28), "wear": 1.0, "grain": 0.1},
    "burnt": {"colour": (0.060, 0.050, 0.043), "metal": 0.6, "bare": 1.0, "rough": 0.55, "worn": (0.26, 0.23, 0.20), "wear": 0.9, "grain": 0.18, "dirt": 0.7},
    "tan": {"colour": (0.195, 0.145, 0.092), "metal": 0.0, "bare": 0.0, "rough": 0.6, "worn": (0.30, 0.25, 0.18), "wear": 0.7, "worn_rough": 0.45, "grain": 0.35, "grain_size": 1100.0},
    "polymer": {"colour": (0.022, 0.022, 0.023), "metal": 0.0, "bare": 0.0, "rough": 0.64, "worn": (0.075, 0.074, 0.072), "wear": 0.6, "worn_rough": 0.42, "grain": 0.42, "grain_size": 1100.0},
    "rubber": {"colour": (0.016, 0.016, 0.016), "metal": 0.0, "bare": 0.0, "rough": 0.86, "worn": (0.04, 0.04, 0.04), "wear": 0.3, "worn_rough": 0.7, "grain": 0.25},
    "sight": {"colour": (0.026, 0.026, 0.028), "metal": 0.25, "bare": 1.0, "rough": 0.58, "worn": (0.30, 0.29, 0.28), "wear": 0.9, "grain": 0.2},
    "paint": {"colour": (0.42, 0.41, 0.38), "metal": 0.0, "bare": 0.0, "rough": 0.7, "worn": (0.2, 0.2, 0.19), "wear": 0.5, "grain": 0.0, "dirt": 0.3},
    "red": {"colour": (0.35, 0.02, 0.015), "metal": 0.0, "bare": 0.0, "rough": 0.6, "worn": (0.2, 0.05, 0.04), "wear": 0.3, "grain": 0.0},
    "magazine": {"colour": (0.052, 0.050, 0.047), "metal": 0.6, "bare": 1.0, "rough": 0.46, "worn": (0.31, 0.29, 0.27), "wear": 1.0, "grain": 0.05},
    "brass": {"colour": (0.60, 0.38, 0.13), "metal": 1.0, "bare": 1.0, "rough": 0.3, "worn": (0.7, 0.5, 0.22), "wear": 0.3, "grain": 0.0, "dirt": 0.3},
    "copper": {"colour": (0.52, 0.24, 0.12), "metal": 1.0, "bare": 1.0, "rough": 0.32, "worn": (0.6, 0.32, 0.18), "wear": 0.3, "grain": 0.0, "dirt": 0.3},
    "glass": {"colour": (0.01, 0.012, 0.018), "metal": 0.0, "bare": 0.0, "rough": 0.08, "worn": (0.01, 0.01, 0.01), "wear": 0.0, "worn_rough": 0.08, "grain": 0.0, "dirt": 0.0},
}


def knob(x0, x1, f, y, r, material, part, grips=12):
    """A cap on the side, ribbed for the fingers, from x0 out to x1."""
    s = 1 if x1 > x0 else -1
    ob = turned("knob", [(abs(x0), 0), (abs(x0), r), (abs(x1) - 0.0012, r), (abs(x1), r - 0.0012), (abs(x1), 0)], material, part=part, x=f, y=y, sides=30, along="x")
    if s < 0:
        flip(ob)
    for i in range(grips):
        a = math.tau * i / grips
        rod("knob_grip", (x0 + s * 0.0012, f + r * math.cos(a), y + r * math.sin(a)), (x1 - s * 0.0016, f + r * math.cos(a), y + r * math.sin(a)), 0.0007, material, part=part, sides=6)


def flip(ob):
    ob.data.transform(Matrix.Scale(-1, 4, (1, 0, 0)))
    ob.data.flip_normals()
    return ob


def slot_screw(x, f, y, r, part, right=True):
    """A slotted screw's head standing out of a side at `x`."""
    x = abs(x)
    ob = turned("screw", [(x - 0.002, 0), (x - 0.002, r), (x + 0.0010, r), (x + 0.0015, r - 0.0005), (x + 0.0015, 0)], "steel", part=part, x=f, y=y, sides=22, along="x")
    cut(ob, box("screw_slot", (x + 0.0015, f, y), (0.0016, r * 2.4, 0.0009), "steel", part=part, turn=(35, 0, 0)))
    return ob if right else flip(ob)


def suppressor(part, f0, f1, y, r, bore, material="burnt"):
    """A can over the muzzle: a knurled collar, the tube with bands turned in it, its end cap."""
    can = turned("can", [
        (f0, r * 0.62), (f0, r * 0.86), (f0 + 0.0014, r * 0.90), (f0 + 0.0200, r * 0.90), (f0 + 0.0212, r * 0.84), (f0 + 0.0236, r * 0.84), (f0 + 0.0250, r),
        (f0 + 0.0500, r), (f0 + 0.0506, r - 0.0007), (f0 + 0.0526, r - 0.0007), (f0 + 0.0532, r),
        (f1 - 0.0320, r), (f1 - 0.0314, r - 0.0007), (f1 - 0.0294, r - 0.0007), (f1 - 0.0288, r),
        (f1 - 0.0110, r), (f1 - 0.0104, r - 0.0010), (f1 - 0.0088, r - 0.0010), (f1 - 0.0082, r - 0.0002), (f1 - 0.0020, r - 0.0002), (f1, r - 0.0022),
        (f1, bore + 0.0040), (f1 - 0.0030, bore), (f1 - 0.0300, bore), (f1 - 0.0300, 0)], material, part=part, y=y, sides=56)
    # the collar's knurling, and four flats milled on the cap for a spanner
    for i in range(26):
        a = math.tau * i / 26
        x, z = r * 0.90 * math.cos(a), r * 0.90 * math.sin(a)
        rod("collar_grip", (x, f0 + 0.0030, y + z), (x, f0 + 0.0185, y + z), 0.0008, material, part=part, sides=6)
    cutters = []
    for i in range(6):
        a = 60 * i
        ra = math.radians(a)
        cutters.append(box("flat", ((r + 0.0020) * math.sin(ra), f1 - 0.0045, y + (r + 0.0020) * math.cos(ra)), (0.0110, 0.0060, 0.0066), material, part=part, bevel=0.0010, turn=(0, a, 0)))
    cut(can, *cutters)
    return can


def torch(part, x, y, f0, mount):
    """A weapon light, its tail at f0. `mount` (x, y): the middle of the block that holds it to the rail."""
    f = f0
    turned("torch", [(f, 0), (f, 0.0088), (f + 0.0015, 0.0102), (f + 0.0130, 0.0102), (f + 0.0140, 0.0095), (f + 0.0520, 0.0095), (f + 0.0575, 0.0128), (f + 0.0585, 0.0134), (f + 0.0775, 0.0134), (f + 0.0790, 0.0126), (f + 0.0790, 0.0112), (f + 0.0755, 0.0108)], "alloy", part=part, x=x, y=y, sides=36)
    turned("lens", [(f + 0.0750, 0.0110), (f + 0.0752, 0)], "glass", part=part, x=x, y=y, sides=36)
    for i in range(9):
        g = f + 0.0175 + i * 0.0036
        turned("knurl", [(g, 0.0094), (g + 0.0005, 0.0100), (g + 0.0020, 0.0100), (g + 0.0025, 0.0094)], "alloy", part=part, x=x, y=y, sides=24)
    box("torch_mount", (mount[0], f + 0.0320, mount[1]), (abs(x) - abs(mount[0]), 0.0250, 0.0210), "alloy", part=part, bevel=0.0016)


def laser(part, f0, top, side_x=0.0):
    """An aiming laser as they're issued: a flat box of three barrels on the rail, a dial and a switch on it."""
    x = side_x
    f1 = f0 + 0.0980
    w = 0.0330
    body = front("laser", [(x - w, top + 0.0030), (x + w, top + 0.0030), (x + w, top + 0.0190), (x + w - 0.0060, top + 0.0245), (x - 0.0060, top + 0.0245), (x - 0.0130, top + 0.0215), (x - w + 0.0060, top + 0.0215), (x - w, top + 0.0160)], f0, f1, "tan", part=part, bevel=0.0016, steps=3)
    cut(body, box("nose", (x, f1, top + 0.0040), (0.0270, 0.0300, 0.0060), "tan", part=part, bevel=0.0012))
    box("laser_foot", (x, f0 + 0.0400, top - 0.0005), (0.0260, 0.0560, 0.0090), "alloy", part=part, bevel=0.0012)
    knob(x + 0.0150, x + 0.0235, f0 + 0.0400, top - 0.0010, 0.0072, "alloy", part)
    # what looks out of its front: the lamp, the laser, the second one
    for dx, dy, r in ((0.0185, 0.0125, 0.0092), (-0.0035, 0.0150, 0.0052), (-0.0205, 0.0115, 0.0068)):
        turned("window_ring", [(f1 - 0.002, r + 0.0012), (f1 + 0.0032, r + 0.0012), (f1 + 0.0040, r + 0.0004), (f1 + 0.0040, r - 0.0008), (f1 + 0.0010, r - 0.0012), (f1 + 0.0010, 0)], "alloy", part=part, x=x + dx, y=top + dy, sides=30)
        turned("window", [(f1 + 0.0012, r - 0.0012), (f1 + 0.0014, 0)], "glass", part=part, x=x + dx, y=top + dy, sides=30)
    # on top: the dial, the button, screws at its corners, the warning label
    turned("dial", [(top + 0.0200, 0), (top + 0.0200, 0.0092), (top + 0.0282, 0.0088), (top + 0.0290, 0.0078), (top + 0.0290, 0)], "alloy", part=part, x=x + 0.0150, y=f0 + 0.0230, sides=32, along="y")
    box("dial_bar", (x + 0.0150, f0 + 0.0230, top + 0.0300), (0.0034, 0.0170, 0.0034), "alloy", part=part, bevel=0.0010, turn=(0, 0, 0))
    turned("fire", [(top + 0.0200, 0), (top + 0.0200, 0.0062), (top + 0.0236, 0.0058), (top + 0.0242, 0.0048), (top + 0.0242, 0)], "rubber", part=part, x=x - 0.0190, y=f0 + 0.0300, sides=28, along="y")
    for sx in (-0.0270, 0.0270):
        for f in (f0 + 0.0070, f1 - 0.0080):
            yy = top + (0.0225 if sx > 0 else 0.0212)
            turned("lid_screw", [(yy - 0.004, 0), (yy - 0.004, 0.0024), (yy + 0.0022, 0.0024), (yy + 0.0026, 0.0018), (yy + 0.0026, 0.0009), (yy + 0.0016, 0)], "steel", part=part, x=x + sx * 0.93, y=f, sides=18, along="y")
    box("label", (x + 0.0100, f0 + 0.0600, top + 0.0246), (0.0240, 0.0260, 0.0004), "paint", part=part)
    text("LASER", (x - w - 0.0001, f0 + 0.0480, top + 0.0100), 0.0052, -1, part=part)
    # the battery's cap at the back, and the lead to its switch
    turned("laser_cap", [(f0 - 0.0100, 0), (f0 - 0.0100, 0.0070), (f0 - 0.0088, 0.0082), (f0 + 0.002, 0.0082)], "tan", part=part, x=x - 0.0190, y=top + 0.0115, sides=30)


def upright_grip(part, f, top, long, material="polymer"):
    """A stub of a grip straight down from the rail under the fore-end, whose lowest face is at `top`."""
    box("grip_clamp", (0, f, top - 0.0010), (0.0280, 0.0420, 0.0120), material, part=part, bevel=0.0022, steps=3)
    # (oval, waisted for the fingers, flared where it ends)
    rows = [(0.0, 1.06), (0.10, 0.96), (0.30, 0.92), (0.55, 1.0), (0.78, 0.95), (0.92, 1.06), (1.0, 1.02)]
    outline = [(top - 0.0050, 0)] + [(top - 0.0050 - long * t, 0.0158 * k) for t, k in rows] + [(top - 0.0050 - long - 0.0025, 0.0130), (top - 0.0050 - long - 0.0025, 0)]
    grip = turned("upright", outline, material, part=part, x=0.0, y=f, sides=40, along="y")
    for v in grip.data.vertices:
        v.co.y = f + (v.co.y - f) * 1.22
        # (raked forward a little as it goes down)
        v.co.y += (top - v.co.z) * 0.10
    n = int(long * 0.72 / 0.0052)
    for i in range(n):
        y = top - 0.0050 - long * 0.14 - i * 0.0052
        ring = turned("grip_rib", [(y - 0.0012, 0.0140), (y - 0.0008, 0.0158), (y + 0.0008, 0.0158), (y + 0.0012, 0.0140)], material, part=part, x=0.0, y=f, sides=40, along="y")
        for v in ring.data.vertices:
            v.co.y = f + (v.co.y - f) * 1.23 + (top - v.co.z) * 0.10
    for right in (True, False):
        slot_screw(0.0140, f + 0.0100, top - 0.0015, 0.0036, part, right)


def angled_grip(part, f0, top, material="polymer"):
    """A long wedge under the rail: his hand lies along its slope and hooks its front."""
    outline = [(f0, top + 0.0020), (f0 + 0.1080, top + 0.0020), (f0 + 0.1100, top - 0.0040), (f0 + 0.1040, top - 0.0330), (f0 + 0.0960, top - 0.0395), (f0 + 0.0860, top - 0.0370), (f0 + 0.0600, top - 0.0215), (f0 + 0.0250, top - 0.0105), (f0, top - 0.0070)]
    grip = side("angled", outline, 0.0290, material, part=part, bevel=0.0062, steps=5)
    cut(grip, side("window", [(f0 + 0.0700, top - 0.0080), (f0 + 0.0990, top - 0.0080), (f0 + 0.0940, top - 0.0270), (f0 + 0.0880, top - 0.0275)], 0.06, material, part=part, bevel=0.002))
    soften(grip, 0.0008, 2, 35)
    for s in (-1, 1):
        for i in range(7):
            t = i / 6
            f, y = f0 + 0.0140 + 0.0480 * t, top - 0.0045 - 0.0060 * t
            box("angled_rib", (s * 0.0143, f, y), (0.0012, 0.0030, 0.0090 + 0.0050 * t), material, part=part, bevel=0.0005)
        slot_screw(0.0143, f0 + 0.0820 + 0.0, top - 0.0030, 0.0032, part, s > 0)
