"""The AKM as its owner sees it: a stamped steel receiver, laminated birch, a bakelite grip,
a ribbed steel magazine, the blueing gone wherever it's been handled.

    python tools/weapons/akm.py OUT_DIR [--size 4096] [--samples 8] [--no-bake]

Its measures are the real rifle's; the origin is the knuckle of the trigger hand on the
grip, the bore `B` above it, where ViewmodelRifle.AKM_* expects them.
"""

import math
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import hard_surface as hs
from mathutils import Matrix
from hard_surface import box, circle, cut, front, joined, rod, rounded, side, soften, text, turned

B = 0.088  # the bore
SIGHT = B + 0.050  # the line over the notch and the post
REAR = 0.175  # where the rear sight's notch stands
POST = 0.565  # and the front sight's post
MUZZLE = 0.655

FINISHES = {
    # blued sheet steel, gone grey and brown
    "steel": {"colour": (0.047, 0.045, 0.043), "metal": 0.65, "bare": 1.0, "rough": 0.42, "worn": (0.33, 0.31, 0.29), "wear": 1.0, "grain": 0.05},
    "cover": {"colour": (0.041, 0.039, 0.038), "metal": 0.6, "bare": 1.0, "rough": 0.46, "worn": (0.30, 0.285, 0.27), "wear": 1.0, "grain": 0.05},
    "bolt": {"colour": (0.27, 0.26, 0.25), "metal": 1.0, "bare": 1.0, "rough": 0.3, "worn": (0.48, 0.46, 0.44), "wear": 0.7, "grain": 0.03},
    "wood": {"colour": (0.235, 0.088, 0.032), "metal": 0.0, "bare": 0.0, "rough": 0.40, "worn": (0.30, 0.175, 0.09), "wear": 0.85, "worn_rough": 0.6, "grain": 0.05, "round": 0.0012, "lamina": 0.0042, "glue": (0.085, 0.028, 0.012), "dirt": 0.75},
    "bakelite": {"colour": (0.105, 0.026, 0.012), "metal": 0.0, "bare": 0.0, "rough": 0.42, "worn": (0.19, 0.07, 0.035), "wear": 0.6, "worn_rough": 0.5, "grain": 0.12},
    "magazine": {"colour": (0.052, 0.050, 0.047), "metal": 0.6, "bare": 1.0, "rough": 0.46, "worn": (0.31, 0.29, 0.27), "wear": 1.0, "grain": 0.05},
    "paint": {"colour": (0.40, 0.39, 0.36), "metal": 0.0, "bare": 0.0, "rough": 0.7, "worn": (0.2, 0.2, 0.19), "wear": 0.5, "grain": 0.0, "dirt": 0.3},
    "brass": {"colour": (0.60, 0.38, 0.13), "metal": 1.0, "bare": 1.0, "rough": 0.3, "worn": (0.7, 0.5, 0.22), "wear": 0.3, "grain": 0.0, "dirt": 0.3},
    "copper": {"colour": (0.52, 0.24, 0.12), "metal": 1.0, "bare": 1.0, "rough": 0.32, "worn": (0.6, 0.32, 0.18), "wear": 0.3, "grain": 0.0, "dirt": 0.3},
}


def receiver(mouth_to=0.1390, marks=("1974", "KP 4817", "7.62x39"), gripped=True):
    """The stamped box and what works in it. `mouth_to`: how far forward its magazine reaches;
    `gripped`: with a grip of its own (not part of its stock, as svd.py's is)."""
    low, high = B - 0.0560, B + 0.0035
    shell = side("shell", [(-0.0720, high), (0.1960, high), (0.1960, low + 0.0060), (0.1480, low), (-0.0560, low), (-0.0720, low + 0.0120)], 0.0330, "steel")
    inside = side("inside", [(-0.0680, high + 0.01), (0.1800, high + 0.01), (0.1800, low + 0.0160), (-0.0680, low + 0.0160)], 0.0300, "steel")
    mouth = side("mouth", [(0.0700, low - 0.01), (0.0700, low + 0.03), (mouth_to, low + 0.03), (mouth_to, low - 0.01)], 0.0250, "steel")
    cut(shell, inside, mouth)
    # the dimple pressed in over the magazine, each side
    for s in (-1, 1):
        cut(shell, box("dimple", (s * 0.0168, 0.1040, low + 0.0195), (0.0016, 0.0400, 0.0085), "steel", bevel=0.0007))
    soften(shell, 0.0011, 3, 35)
    # rivets, domed: the front trunnion's, the middle ones, the rear's, the trigger guard's
    for s in (-1, 1):
        for f, y, r in ((0.1880, B - 0.0110, 0.0031), (0.1880, B - 0.0330, 0.0031), (0.1660, B - 0.0400, 0.0031), (0.1660, B - 0.0170, 0.0028), (0.0560, B - 0.0445, 0.0026), (0.1480, B - 0.0490, 0.0026), (-0.0560, B - 0.0130, 0.0031), (-0.0560, B - 0.0350, 0.0031)):
            ob = turned("rivet", [(0.0163, 0), (0.0163, r), (0.0170, r * 0.93), (0.0176, r * 0.62), (0.0179, 0)], "steel", x=f, y=y, sides=18, along="x")
            if s < 0:
                flip(ob)
        for f, y in ((0.0060, B - 0.0330), (0.0290, B - 0.0320)):  # the trigger's and hammer's pins
            ob = turned("pin", [(0.0163, 0), (0.0163, 0.0026), (0.0170, 0.0026), (0.0173, 0.0021), (0.0173, 0.0010), (0.0168, 0)], "steel", x=f, y=y, sides=18, along="x")
            if s < 0:
                flip(ob)
    # the rail for a night sight on its left, dovetailed and riveted on, and what the works stamped there
    rail = side("side_rail", [(-0.0440, B - 0.0300), (-0.0440, B - 0.0150), (0.0360, B - 0.0150), (0.0400, B - 0.0190), (0.0400, B - 0.0300)], 0.0030, "steel", x=-0.0180)
    cut(rail, box("rail_slot", (-0.0190, -0.0020, B - 0.0225), (0.0030, 0.0500, 0.0044), "steel", bevel=0.0008))
    soften(rail, 0.0007, 2, 35)
    side("rail_lip", [(-0.0440, B - 0.0185), (-0.0440, B - 0.0138), (0.0350, B - 0.0138), (0.0380, B - 0.0185)], 0.0020, "steel", x=-0.0200, bevel=0.0005)
    for f, y in ((-0.0380, B - 0.0225), (0.0310, B - 0.0225), (-0.0020, B - 0.0275)):
        flip(turned("rail_rivet", [(0.0190, 0), (0.0190, 0.0028), (0.0200, 0.0024), (0.0204, 0.0012), (0.0205, 0)], "steel", x=f, y=y, sides=18, along="x"))
    text(marks[0], (-0.01655, 0.1500, B - 0.0110), 0.0050, -1)
    text(marks[1], (-0.01655, 0.1500, B - 0.0185), 0.0050, -1)
    text(marks[2], (-0.01655, 0.0900, B - 0.0110), 0.0036, -1)
    # the dust cover: rolled sheet, ribbed across, cut away on the right for the bolt
    r = 0.0166
    arc = [(r, B + 0.0020)] + [(r * math.cos(a), B + 0.0095 + 0.0175 * math.sin(a)) for a in (math.pi * i / 16 for i in range(17))] + [(-r, B + 0.0020)]
    lid = front("lid", arc, -0.0700, 0.1520, "cover")
    hollow = front("hollow", [(x * 0.92, y - 0.0014) for x, y in arc[:1]] + [(x * 0.92, y - 0.0014) for x, y in arc[1:]], -0.0660, 0.1540, "cover")
    slot = box("slot", (0.0150, 0.0900, B + 0.0055), (0.0170, 0.1250, 0.0190), "cover", bevel=0.0030, steps=3)
    cut(lid, hollow, slot)
    soften(lid, 0.0005, 1, 40)
    for f in (-0.0480, -0.0330, -0.0180, -0.0030):
        band = [(x * 1.035, B + 0.0095 + (y - B - 0.0095) * 1.045) for x, y in arc[1:-1]]
        front("rib", [*band, (0.0, B + 0.012)], f, f + 0.0062, "cover", bevel=0.0009, steps=2)
    rod("catch", (0.0, -0.0700, B + 0.0120), (0.0, -0.0755, B + 0.0120), 0.0052, "steel", sides=20, chamfer=0.0010)
    # the selector: a long pressed lever on the right, its thumb-piece turned out
    side("selector", [(-0.0480, B - 0.0100), (-0.0480, B - 0.0230), (0.0050, B - 0.0170), (0.0760, B - 0.0060), (0.0820, B - 0.0020), (0.0780, B + 0.0025), (0.0020, B - 0.0050)], 0.0018, "steel", x=0.0186, bevel=0.0005)
    box("thumb", (0.0212, 0.0700, B - 0.0052), (0.0058, 0.0130, 0.0020), "steel", bevel=0.0006, turn=(9, 0, 0))
    turned("selector_boss", [(0.0163, 0), (0.0163, 0.0076), (0.0202, 0.0076), (0.0208, 0.0068), (0.0208, 0)], "steel", x=-0.0410, y=B - 0.0165, sides=26, along="x")
    for y in (B - 0.0215, B - 0.0345):  # the notches it clicks into
        turned("stop", [(0.0164, 0), (0.0164, 0.0018), (0.0168, 0.0016), (0.0168, 0)], "steel", x=0.0790, y=y, sides=14, along="x")
    # the trigger guard, a bent strap, and the magazine's catch before it
    side("guard", [(0.0660, low + 0.0005), (0.0660, low - 0.0020), (0.0520, low - 0.0030), (0.0505, low - 0.0360), (0.0460, low - 0.0400), (-0.0080, low - 0.0400), (-0.0130, low - 0.0370), (-0.0190, low - 0.0020), (-0.0190, low + 0.0005), (-0.0165, low + 0.0005), (-0.0107, low - 0.0358), (-0.0070, low - 0.0378), (0.0450, low - 0.0378), (0.0482, low - 0.0350), (0.0500, low + 0.0005)], 0.0135, "steel", bevel=0.0005)
    side("mag_catch", [(0.0660, low - 0.0010), (0.0690, low - 0.0060), (0.0660, low - 0.0250), (0.0610, low - 0.0290), (0.0585, low - 0.0270), (0.0600, low - 0.0100), (0.0580, low - 0.0010)], 0.0110, "steel", bevel=0.0010)
    side("trigger", [(0.0170, low + 0.0040), (0.0250, low + 0.0040), (0.0225, low - 0.0080), (0.0240, low - 0.0180), (0.0290, low - 0.0280), (0.0270, low - 0.0300), (0.0205, low - 0.0235), (0.0165, low - 0.0100)], 0.0062, "steel", part="trigger", bevel=0.0012, steps=3)
    if gripped:
        grip("bakelite")
    # the bolt carrier under the cover, its handle out through the slot, sent back by each round
    # (short enough to stay under it, drawn right back)
    turned("carrier", [(0.0120, 0), (0.0120, 0.0128), (0.0140, 0.0138), (0.1430, 0.0138), (0.1450, 0.0126), (0.1450, 0)], "bolt", part="bolt", y=B + 0.0060, sides=32)
    side("handle_root", [(0.1180, B - 0.0010), (0.1360, B - 0.0010), (0.1360, B + 0.0110), (0.1180, B + 0.0110)], 0.0110, "bolt", part="bolt", x=0.0165, bevel=0.0018, steps=3)
    h = turned("handle", [(0.0200, 0.0040), (0.0240, 0.0044), (0.0330, 0.0058), (0.0385, 0.0060), (0.0405, 0.0048), (0.0410, 0)], "bolt", part="bolt", x=0.1270, y=B + 0.0050, sides=24, along="x")
    h.data.transform(Matrix.Translation((0.0165, 0.127, B + 0.005)) @ Matrix.Rotation(math.radians(-14), 4, "Z") @ Matrix.Rotation(math.radians(-10), 4, "Y") @ Matrix.Translation((-0.0165, -0.127, -B - 0.005)))


def grip(material):
    """The grip: checkered bakelite on a long screw."""
    low = B - 0.0560
    side("grip", [(0.0140, low + 0.0010), (-0.0260, low + 0.0010), (-0.0330, low - 0.0100), (-0.0400, low - 0.0400), (-0.0560, low - 0.0860), (-0.0530, low - 0.0930), (-0.0230, low - 0.1010), (-0.0170, low - 0.0970), (-0.0060, low - 0.0560), (0.0040, low - 0.0220)], 0.0290, material, bevel=0.0070, steps=5)
    for s in (-1, 1):
        for i in range(17):
            f, y = -0.0170 - 0.0016 * i, low - 0.0260 - 0.0037 * i
            box("check", (s * 0.0143, f, y), (0.0010, 0.0215, 0.0019), material, bevel=0.0004, turn=(18, 0, 0))


def flip(ob):
    ob.data.transform(Matrix.Scale(-1, 4, (1, 0, 0)))
    ob.data.flip_normals()
    return ob


def barrel():
    turned("barrel", [(0.18, 0.0092), (0.4200, 0.0092), (0.4210, 0.0080), (0.6300, 0.0076)], "steel", y=B, sides=30)
    # the brake: a tube cut off aslant, so the gas holds the muzzle down
    brake = turned("brake", [(0.6120, 0.0080), (0.6120, 0.0112), (0.6130, 0.0120), (MUZZLE - 0.001, 0.0120), (MUZZLE, 0.0112), (MUZZLE, 0.0070), (0.6300, 0.0050), (0.6300, 0)], "steel", y=B, sides=36)
    slant = side("slant", [(0.6380, B + 0.02), (0.6620, B - 0.0125), (0.70, B - 0.0125), (0.70, B + 0.02)], 0.05, "steel")
    cut(brake, slant)
    soften(brake, 0.0005, 2, 35)
    # the gas block at its slope, and the tube back from it
    side("gas_block", [(0.4080, B - 0.0125), (0.4480, B - 0.0125), (0.4480, B + 0.0110), (0.4330, B + 0.0230), (0.4270, B + 0.0370), (0.4000, B + 0.0370), (0.4000, B + 0.0150), (0.4080, B + 0.0100)], 0.0235, "steel", bevel=0.0022, steps=3)
    turned("gas_tube", [(0.2080, 0.0098), (0.4020, 0.0098)], "steel", y=B + 0.0260, sides=28)
    for i in range(4):
        for s in (-1, 1):
            turned("vent", [(0, 0), (0, 0.0022), (0.0003, 0.0022), (0.0003, 0)], "cover", x=0.3780 + i * 0.0062, y=B + 0.0260, sides=12, along="x", at=s * 0.0098)
    # the front sight: a drilled base, two ears round the post
    base = side("post_base", [(0.5400, B - 0.0110), (0.5860, B - 0.0110), (0.5860, B + 0.0110), (0.5760, B + 0.0150), (0.5740, B + 0.0330), (0.5560, B + 0.0330), (0.5540, B + 0.0150), (0.5400, B + 0.0110)], 0.0220, "steel", bevel=0.0018, steps=3)
    cut(base, turned("base_hole", [(-0.02, 0.0046), (0.02, 0.0046)], "steel", x=0.5650, y=B + 0.0220, sides=22, along="x"))
    for s in (-1, 1):
        ear = side("ear", [(0.5560, B + 0.0310), (0.5740, B + 0.0310), (0.5725, B + 0.0540), (0.5690, B + 0.0610), (0.5610, B + 0.0610), (0.5575, B + 0.0540)], 0.0028, "steel", x=s * 0.0108, bevel=0.0008)
        ear.data.transform(Matrix.Translation((0, 0, B + 0.031)) @ Matrix.Rotation(math.radians(s * 6), 4, "Y") @ Matrix.Translation((0, 0, -B - 0.031)))
    rod("post", (0, POST, B + 0.0300), (0, POST, SIGHT), 0.0012, "steel", sides=16, chamfer=0.0002)
    rod("post_foot", (0, POST, B + 0.0300), (0, POST, B + 0.0385), 0.0033, "steel", sides=16, chamfer=0.0005)
    side("lug", [(0.5480, B - 0.0100), (0.5750, B - 0.0100), (0.5740, B - 0.0250), (0.5480, B - 0.0230)], 0.0115, "steel", bevel=0.0012)
    rod("cleaning_rod", (0, 0.3900, B - 0.0180), (0, 0.6060, B - 0.0180), 0.0027, "steel", sides=14, chamfer=0.0006)
    turned("rod_tip", [(0.5960, 0.0027), (0.5970, 0.0037), (0.6070, 0.0037), (0.6080, 0.0030), (0.6080, 0)], "steel", y=B - 0.0180, sides=16)


def rear_sight():
    # the block over the chamber, the ramp the slide climbs, and the leaf lying on it
    side("sight_block", [(0.1560, B - 0.0100), (0.2180, B - 0.0100), (0.2180, B + 0.0200), (0.2120, B + 0.0330), (0.1900, B + 0.0330), (0.1620, B + 0.0285), (0.1560, B + 0.0220)], 0.0300, "steel", bevel=0.0018, steps=3)
    for s in (-1, 1):
        side("sight_wall", [(0.1620, B + 0.0270), (0.2120, B + 0.0310), (0.2110, B + 0.0400), (0.2040, B + 0.0410), (0.1720, B + 0.0330)], 0.0030, "steel", x=s * 0.0098, bevel=0.0007)
    # (it drops toward the target from the notch, so from behind only its near edge is seen)
    side("leaf", [(REAR - 0.0010, SIGHT - 0.0110), (REAR + 0.0010, SIGHT - 0.0085), (0.2090, B + 0.0390), (0.2090, B + 0.0358), (REAR + 0.0010, SIGHT - 0.0120)], 0.0135, "steel", bevel=0.0004)
    plate = front("notch_plate", [(-0.0076, SIGHT - 0.0125), (0.0076, SIGHT - 0.0125), (0.0076, SIGHT - 0.0010), (0.0068, SIGHT), (-0.0068, SIGHT), (-0.0076, SIGHT - 0.0010)], REAR - 0.0030, REAR, "steel")
    cut(plate, front("notch", [*circle(0, SIGHT - 0.0024, 0.0025, 14, math.pi, math.pi), (0.0027, SIGHT + 0.01), (-0.0027, SIGHT + 0.01)], REAR - 0.01, REAR + 0.01, "steel"))
    soften(plate, 0.0003, 2, 40)
    box("slide", (0, 0.1890, SIGHT - 0.0098), (0.0190, 0.0075, 0.0062), "steel", bevel=0.0011)
    for s in (-1, 1):
        for i in range(4):
            rod("slide_grip", (s * 0.0096, 0.1866 + i * 0.0016, SIGHT - 0.0122), (s * 0.0096, 0.1866 + i * 0.0016, SIGHT - 0.0074), 0.0005, "steel", sides=6)


def furniture():
    # the lower handguard, swelling at the palm, a finger groove along each side; the upper round the gas tube
    lower = side("lower_guard", [(0.2100, B + 0.0095), (0.2100, B - 0.0230), (0.2300, B - 0.0290), (0.2900, B - 0.0320), (0.3500, B - 0.0290), (0.3840, B - 0.0220), (0.3840, B + 0.0095)], 0.0480, "wood", bevel=0.0110, steps=6)
    for s in (-1, 1):
        groove = rod("groove", (s * 0.0262, 0.2350, B - 0.0010), (s * 0.0262, 0.3600, B - 0.0010), 0.0052, "wood", sides=20, chamfer=0.003)
        cut(lower, groove)
    soften(lower, 0.0010, 2, 32)
    upper = front("upper_guard", [(0.0205, B + 0.0125)] + [(0.0205 * math.cos(a), B + 0.0225 + 0.0170 * math.sin(a)) for a in (math.pi * i / 18 for i in range(19))] + [(-0.0205, B + 0.0125)], 0.2200, 0.3700, "wood", bevel=0.0022, steps=3)
    joined(upper)
    for f0, f1, over in ((0.2090, 0.2200, 0.0008), (0.3700, 0.3790, 0.0008)):
        front("guard_ferrule", [(0.0205 + over, B + 0.0120)] + [((0.0205 + over) * math.cos(a), B + 0.0225 + (0.0170 + over) * math.sin(a)) for a in (math.pi * i / 18 for i in range(19))] + [(-0.0205 - over, B + 0.0120)], f0, f1, "steel", bevel=0.0010)
    front("cap", rounded(-0.0215, B - 0.0250, 0.0215, B + 0.0120, 0.0080), 0.3820, 0.3960, "steel", bevel=0.0016, steps=3)
    rod("cap_lever", (0.0190, 0.3890, B - 0.0040), (0.0255, 0.3890, B - 0.0040), 0.0042, "steel", sides=20, chamfer=0.0008)
    side("sling_loop", [(0.3900, B - 0.0230), (0.3960, B - 0.0230), (0.4010, B - 0.0380), (0.3960, B - 0.0410), (0.3850, B - 0.0400), (0.3860, B - 0.0370), (0.3950, B - 0.0370)], 0.0030, "steel", x=-0.0160, bevel=0.0008)


def stock():
    """Laminated birch, a steel plate on its butt."""
    p = "stock"
    side("stock", [(-0.0680, B + 0.0010), (-0.0680, B - 0.0460), (-0.0980, B - 0.0520), (-0.1500, B - 0.0640), (-0.3000, B - 0.1120), (-0.3060, B - 0.0100), (-0.1400, B - 0.0080), (-0.0950, B - 0.0040)], 0.0400, "wood", part=p, bevel=0.0120, steps=6)
    side("butt", [(-0.3010, B - 0.0090), (-0.2960, B - 0.1130), (-0.2990, B - 0.1150), (-0.3030, B - 0.1130), (-0.3085, B - 0.0110), (-0.3060, B - 0.0080)], 0.0405, "steel", part=p, bevel=0.0012)
    side("tang", [(-0.0700, B + 0.0040), (-0.0700, B - 0.0040), (-0.1200, B - 0.0090), (-0.1200, B - 0.0052)], 0.0140, "steel", part=p, bevel=0.0008)
    for f, y in ((-0.0860, B - 0.0005), (-0.1100, B - 0.0032)):
        turned("tang_screw", [(0, 0), (0, 0.0040), (0.0016, 0.0036), (0.0016, 0.0012), (0.0008, 0)], "steel", part=p, x=0.0, y=f, sides=20, along="y", at=y)


def magazine(part="magazine", rounds=30):
    """Thirty rounds of 7.62 (or as many as asked) in a pressed steel box, curved as its tapered cases stack."""
    low = B - 0.0560
    # its spine: an arc bending forward, from inside the well to the floor
    bend, span = 0.300, 0.640 * rounds / 30
    rows = round(18 * rounds / 30)
    start = (0.1045, low + 0.0230)
    lean0 = -0.02
    spine = []
    f, y, lean = start[0], start[1], lean0
    step = bend * span / rows
    for _ in range(rows + 1):
        spine.append((f, y, lean))
        lean += span / rows
        f += math.sin(lean) * step
        y -= math.cos(lean) * step

    def at(i, out):
        f, y, lean = spine[i]
        return (f + math.cos(lean) * out, y + math.sin(lean) * out)

    def shell(back, ahead, a, b):
        return [at(i, ahead) for i in range(a, b + 1)] + [at(i, -back) for i in range(b, a - 1, -1)]

    side("mag_body", shell(0.0300, 0.0320, 0, rows), 0.0240, "magazine", part=part, bevel=0.0026, steps=3)
    # the ribs pressed out of its sides, following the curve, and the spine down its back
    for ahead in (0.0205, 0.0060, -0.0090, -0.0215):
        for s in (-1, 1):
            strip = [at(i, ahead + 0.0032) for i in range(5, rows)] + [at(i, ahead - 0.0032) for i in range(rows - 1, 4, -1)]
            side("mag_rib", strip, 0.0026, "magazine", part=part, x=s * 0.0124, bevel=0.0010, steps=2)
    side("mag_spine", shell(0.0328, -0.0280, 5, rows), 0.0085, "magazine", part=part, bevel=0.0012)
    f, y, lean = spine[rows]
    box("mag_floor", (0, f + 0.001 * math.cos(lean), y), (0.0285, 0.0690, 0.0060), "magazine", part=part, bevel=0.0014, turn=(math.degrees(lean), 0, 0))
    top = start[1]
    for s in (-1, 1):
        front("lip", [(s * 0.0120, top - 0.004), (s * 0.0120, top + 0.0050), (s * 0.0078, top + 0.0085), (s * 0.0064, top + 0.0072), (s * 0.0100, top + 0.0038), (s * 0.0100, top - 0.004)], 0.0760, 0.1200, "magazine", part=part, bevel=0.0004)
    for x, yy in ((-0.0026, top + 0.0036), (0.0042, top - 0.0046)):
        turned("round_case", [(0.0770, 0), (0.0770, 0.0054), (0.0780, 0.00565), (0.0786, 0.00565), (0.0790, 0.0048), (0.0800, 0.0048), (0.0806, 0.0056), (0.1075, 0.0051), (0.1100, 0.0043), (0.1156, 0.0043)], "brass", part=part, x=x, y=yy, sides=20)
        turned("round_ball", [(0.1150, 0.0039), (0.1190, 0.0039), (0.1250, 0.0030), (0.1300, 0.0013), (0.1328, 0)], "copper", part=part, x=x, y=yy, sides=20)


if __name__ == "__main__":
    hs.run("akm", (receiver, barrel, rear_sight, furniture, stock, magazine), FINISHES)
