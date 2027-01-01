"""The pump shotgun as its owner sees it: a parkerised receiver open on its right and below,
a tube of shells under the barrel, a ribbed fore-end on two bars, ghost-ring sights, a
pierced shield over the barrel, and the shells he thumbs into it.

    python tools/weapons/shotgun.py OUT_DIR [--size 4096] [--samples 8] [--no-bake]

Its measures are a military twelve-bore's; the origin is the knuckle of the trigger hand on
the grip, the bore `B` above it, where ViewmodelRifle.SHOTGUN_* expects them. The parts that
move: the pump and its bars, the bolt, the trigger, the lifter in the loading port, and a
shell of each kind, lying along the bore about its own middle.
"""

import math
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import hard_surface as hs
from hard_surface import box, circle, cut, front, rod, rounded, side, soften, text, turned
from mathutils import Matrix

B = 0.084  # the bore
TUBE = B - 0.0285  # the line of the magazine under it
SIGHT = B + 0.0440  # the middle of the ring, and the tip of the post
LOW = B - 0.0470  # the receiver's floor
REAR, FACE = -0.0480, 0.1980  # its two ends
MUZZLE = 0.6350

FINISHES = {
    # parkerised steel: grey, matt, polished where hands and bars rub it
    "steel": {"colour": (0.060, 0.060, 0.060), "metal": 0.55, "bare": 1.0, "rough": 0.52, "worn": (0.35, 0.34, 0.33), "wear": 0.9, "grain": 0.10},
    # the sights, an inch from his eye: near black, and rubbed to bare bright metal on every edge
    "sight": {"colour": (0.030, 0.030, 0.032), "metal": 0.7, "bare": 1.0, "rough": 0.40, "worn": (0.52, 0.51, 0.49), "wear": 1.9, "grain": 0.16},
    "alloy": {"colour": (0.047, 0.047, 0.049), "metal": 0.45, "bare": 1.0, "rough": 0.48, "worn": (0.42, 0.42, 0.43), "wear": 0.85, "grain": 0.12},
    "bolt": {"colour": (0.36, 0.35, 0.34), "metal": 1.0, "bare": 1.0, "rough": 0.26, "worn": (0.55, 0.54, 0.52), "wear": 0.6, "grain": 0.03},
    "polymer": {"colour": (0.030, 0.030, 0.031), "metal": 0.0, "bare": 0.0, "rough": 0.62, "worn": (0.085, 0.085, 0.088), "wear": 0.6, "worn_rough": 0.45, "grain": 0.35, "grain_size": 1300.0},
    "rubber": {"colour": (0.018, 0.018, 0.018), "metal": 0.0, "bare": 0.0, "rough": 0.85, "worn": (0.05, 0.05, 0.05), "wear": 0.3, "worn_rough": 0.7, "grain": 0.2},
    "paint": {"colour": (0.42, 0.41, 0.38), "metal": 0.0, "bare": 0.0, "rough": 0.7, "worn": (0.2, 0.2, 0.19), "wear": 0.5, "grain": 0.0, "dirt": 0.3},
    "orange": {"colour": (0.75, 0.17, 0.02), "metal": 0.0, "bare": 0.0, "rough": 0.5, "worn": (0.6, 0.2, 0.06), "wear": 0.4, "grain": 0.0, "dirt": 0.3},
    "red": {"colour": (0.42, 0.018, 0.014), "metal": 0.0, "bare": 0.0, "rough": 0.34, "worn": (0.5, 0.06, 0.05), "wear": 0.35, "worn_rough": 0.5, "grain": 0.03, "dirt": 0.35, "dusty": False},
    "green": {"colour": (0.030, 0.115, 0.045), "metal": 0.0, "bare": 0.0, "rough": 0.36, "worn": (0.08, 0.2, 0.1), "wear": 0.35, "worn_rough": 0.5, "grain": 0.03, "dirt": 0.35, "dusty": False},
    "brass": {"colour": (0.62, 0.41, 0.15), "metal": 1.0, "bare": 1.0, "rough": 0.24, "worn": (0.75, 0.55, 0.25), "wear": 0.4, "grain": 0.0, "dirt": 0.3},
    "primer": {"colour": (0.50, 0.44, 0.36), "metal": 1.0, "bare": 1.0, "rough": 0.3, "worn": (0.6, 0.55, 0.46), "wear": 0.3, "grain": 0.0, "dirt": 0.4},
}


def flip(ob):
    ob.data.transform(Matrix.Scale(-1, 4, (1, 0, 0)))
    ob.data.flip_normals()
    return ob


def receiver():
    top = B + 0.0180
    shell = side("receiver", [(REAR + 0.010, top - 0.0005), (0.010, top), (FACE, top), (FACE, LOW + 0.0040), (FACE - 0.006, LOW), (0.0020, LOW), (-0.0200, LOW + 0.0030), (REAR, LOW + 0.0200), (REAR, top - 0.0130)], 0.0350, "alloy")
    soften(shell, 0.0052, 5, 35)
    # hollow for the bolt, open on the right where the empties leave and below where the shells go in
    way = turned("bolt_way", [(0.0060, 0.0140), (FACE - 0.004, 0.0140)], "alloy", y=B, sides=32)
    port = box("port", (0.0150, 0.1130, B + 0.0010), (0.0200, 0.0800, 0.0215), "alloy", bevel=0.0040, steps=4)
    well = side("well", [(0.0700, LOW - 0.01), (0.0700, B - 0.004), (0.1560, B - 0.004), (0.1690, TUBE + 0.0130), (0.1690, TUBE - 0.0130), (0.1570, LOW - 0.01)], 0.0246, "alloy", bevel=0.0040, steps=4)
    mouth = turned("tube_mouth", [(0.1400, 0.0122), (FACE - 0.003, 0.0122)], "alloy", y=TUBE, sides=32)
    cut(shell, way, port, well, mouth)
    soften(shell, 0.0007, 2, 38)
    for s in (-1, 1):
        # (a step milled along each side, and the line where the bars run in)
        cut(shell, box("step", (s * 0.0181, 0.0650, LOW + 0.0085), (0.0020, 0.1900, 0.0012), "alloy", bevel=0.0004))
        cut(shell, box("relief", (s * 0.0183, FACE - 0.0080, TUBE + 0.0040), (0.0022, 0.0240, 0.0125), "alloy", bevel=0.0010, steps=3))
    # the shoulder milled along its top for a sight, screws in it, and its pins
    side("top_flat", [(0.0000, top - 0.0008), (0.0000, top + 0.0011), (0.1500, top + 0.0011), (0.1520, top - 0.0008)], 0.0150, "alloy", bevel=0.0005)
    for f in (0.0620, 0.0820, 0.1220, 0.1400):
        screw = turned("top_screw", [(0, 0), (0, 0.0026), (0.0006, 0.0024), (0.0006, 0)], "steel", x=0.0, y=f, sides=20, along="y", at=top + 0.0011)
        cut(screw, box("slot", (0, f, top + 0.0018), (0.0060, 0.0007, 0.0008), "steel"))
    for s in (-1, 1):
        for f, y, r in ((0.0560, LOW + 0.0070, 0.0033), (-0.0060, LOW + 0.0090, 0.0026), (0.1820, B - 0.0170, 0.0030)):
            ob = turned("pin", [(0.0172, 0), (0.0172, r), (0.0178, r - 0.0004), (0.0180, r - 0.0012), (0.0177, 0)], "steel", x=f, y=y, sides=22, along="x")
            if s < 0:
                flip(ob)
    text("M12 COMBAT", (-0.01755, 0.1180, B + 0.0010), 0.0074, -1)
    text("12 GAUGE  2 3/4 AND 3 IN. SHELLS", (-0.01755, 0.1180, B - 0.0085), 0.0032, -1)
    text("SER  T 206 418", (-0.01755, 0.1180, B - 0.0150), 0.0032, -1)
    # the safety: a ridged slide on the tang, where his thumb finds it
    side("tang", [(0.0140, top - 0.0010), (0.0140, top + 0.0012), (REAR + 0.0130, top + 0.0006), (REAR + 0.0040, top - 0.0060), (REAR + 0.0100, top - 0.0080)], 0.0170, "alloy", bevel=0.0010)
    side("safety", [(-0.0260, top + 0.0002), (-0.0245, top + 0.0040), (-0.0120, top + 0.0046), (-0.0095, top + 0.0008)], 0.0100, "steel", bevel=0.0010, steps=3)
    for i in range(5):
        rod("safety_rib", (-0.0045, -0.0235 + i * 0.0026, top + 0.0044), (0.0045, -0.0235 + i * 0.0026, top + 0.0044), 0.0006, "steel", sides=8)
    turned("dot", [(0, 0), (0, 0.0016), (0.0002, 0.0016), (0.0002, 0)], "red", x=0.0, y=-0.0045, sides=16, along="y", at=top + 0.0012)
    # the ribs of the carrier's cut and the trigger's plate and guard below
    side("plate", [(-0.0260, LOW + 0.0045), (-0.0260, LOW - 0.0012), (0.0690, LOW - 0.0022), (0.0690, LOW + 0.0045)], 0.0215, "polymer", bevel=0.0010)
    side("guard", [(0.0690, LOW + 0.0005), (0.0690, LOW - 0.0050), (0.0600, LOW - 0.0310), (0.0530, LOW - 0.0370), (-0.0050, LOW - 0.0380), (-0.0120, LOW - 0.0340), (-0.0190, LOW - 0.0020), (-0.0150, LOW + 0.0005), (-0.0080, LOW - 0.0310), (-0.0030, LOW - 0.0348), (0.0500, LOW - 0.0340), (0.0555, LOW - 0.0295), (0.0625, LOW + 0.0005)], 0.0135, "polymer", bevel=0.0013, steps=3)
    side("release", [(0.0000, LOW + 0.0020), (-0.0040, LOW - 0.0120), (-0.0020, LOW - 0.0135), (0.0040, LOW + 0.0020)], 0.0045, "steel", x=-0.0112, bevel=0.0008)
    side("trigger", [(0.0190, LOW + 0.0040), (0.0270, LOW + 0.0040), (0.0245, LOW - 0.0070), (0.0255, LOW - 0.0165), (0.0305, LOW - 0.0260), (0.0285, LOW - 0.0280), (0.0220, LOW - 0.0215), (0.0185, LOW - 0.0090)], 0.0068, "steel", part="trigger", bevel=0.0013, steps=3)


def works():
    # the bolt, bright under the port, its extractor along the side of it
    b = turned("bolt", [(0.0560, 0), (0.0560, 0.0120), (0.0575, 0.0132), (0.1535, 0.0132), (0.1550, 0.0122), (0.1550, 0)], "bolt", part="bolt", y=B, sides=36)
    cut(b, box("extractor_way", (0.0125, 0.1330, B + 0.0010), (0.0050, 0.0460, 0.0058), "bolt"))
    soften(b, 0.0004, 1, 40)
    side("extractor", [(0.1110, B - 0.0014), (0.1110, B + 0.0034), (0.1540, B + 0.0034), (0.1562, B + 0.0010), (0.1540, B - 0.0014)], 0.0030, "steel", part="bolt", x=0.0116, bevel=0.0006)
    side("slide_block", [(0.0700, B - 0.0100), (0.0700, B - 0.0185), (0.1080, B - 0.0185), (0.1080, B - 0.0100)], 0.0200, "steel", part="bolt", bevel=0.0010)
    # the lifter: a scoop in the port that a shell pushes up out of its way
    cup = side("lifter", [(0.0730, LOW + 0.0110), (0.0730, LOW + 0.0060), (0.1500, LOW + 0.0036), (0.1530, LOW + 0.0056), (0.1500, LOW + 0.0070)], 0.0200, "steel", part="lifter")
    cut(cup, turned("scoop", [(0.0850, 0.0117), (0.1700, 0.0117)], "steel", y=LOW + 0.0168, sides=36))
    soften(cup, 0.0006, 2, 38)


def barrel():
    turned("barrel", [(FACE - 0.012, 0.0142), (0.2150, 0.0142), (0.2220, 0.0122), (0.3200, 0.0112), (MUZZLE - 0.0010, 0.0108), (MUZZLE, 0.0100), (MUZZLE, 0.0093), (MUZZLE - 0.05, 0.0092), (MUZZLE - 0.05, 0)], "steel", y=B, sides=40)
    # the magazine's tube, its cap, and the band that holds the two together
    turned("tube", [(FACE - 0.012, 0.0130), (0.5400, 0.0130)], "steel", y=TUBE, sides=36)
    cap = turned("cap", [(0.5360, 0.0130), (0.5360, 0.0150), (0.5375, 0.0158), (0.5560, 0.0158), (0.5640, 0.0135), (0.5660, 0.0100), (0.5660, 0)], "steel", y=TUBE, sides=40)
    for i in range(14):
        a = math.tau * i / 14
        cut(cap, rod("flute", (0.0166 * math.cos(a), 0.5400, TUBE + 0.0166 * math.sin(a)), (0.0166 * math.cos(a), 0.5540, TUBE + 0.0166 * math.sin(a)), 0.0016, "steel", sides=10))
    soften(cap, 0.0003, 1, 40)
    front("band", [(x, y) for x, y in rounded(-0.0165, TUBE - 0.0165, 0.0165, B + 0.0150, 0.0155, 10)], 0.5130, 0.5290, "steel", bevel=0.0012, steps=3)
    for s in (-1, 1):
        ob = turned("band_screw", [(0.0160, 0), (0.0160, 0.0038), (0.0178, 0.0034), (0.0178, 0)], "steel", x=0.5210, y=(B + TUBE) / 2, sides=20, along="x")
        if s < 0:
            flip(ob)
    # the lug for a bayonet and a loop for the sling
    side("lug", [(0.5300, TUBE - 0.0120), (0.5300, TUBE - 0.0235), (0.5330, TUBE - 0.0250), (0.5470, TUBE - 0.0250), (0.5500, TUBE - 0.0220), (0.5500, TUBE - 0.0120)], 0.0100, "steel", bevel=0.0010)
    # the shield: half a tube over the barrel, pierced to let the heat out
    r = 0.0200
    f0, f1 = 0.2350, 0.5080
    over = [(r * math.cos(a), B + r * math.sin(a)) for a in (math.radians(-12) + math.radians(204) * i / 24 for i in range(25))]
    under = [((r - 0.0014) * math.cos(a), B + (r - 0.0014) * math.sin(a)) for a in (math.radians(192) - math.radians(204) * i / 24 for i in range(25))]
    shield = front("shield", over + under, f0, f1, "steel")
    slots = []
    for k, turn in enumerate((-58, -20, 20, 58)):
        for i in range(8):
            f = f0 + 0.0220 + i * 0.0325 + (0.0160 if k in (1, 2) else 0.0)
            if f + 0.013 > f1:
                continue
            slot = box("slot", (0, 0, 0), (0.0062, 0.0200, 0.0120), "steel", bevel=0.0030, steps=4)
            a = math.radians(turn)
            slots.append(hs.place(slot, (r * math.sin(a), f, B + r * math.cos(a)), (0, turn, 0)))
    cut(shield, *slots)
    soften(shield, 0.0004, 1, 40)
    for f in (f0 + 0.0060, f1 - 0.0100):  # the straps that clamp it on
        front("strap", [((r + 0.0013) * math.cos(a), B + (r + 0.0013) * math.sin(a)) for a in (math.radians(-14) + math.radians(208) * i / 24 for i in range(25))] + [((r - 0.0004) * math.cos(a), B + (r - 0.0004) * math.sin(a)) for a in (math.radians(194) - math.radians(208) * i / 24 for i in range(25))], f - 0.0040, f + 0.0040, "steel", bevel=0.0004)


def sights():
    top = B + 0.0191
    # behind, a ring on a leaf between two wings; ahead, a post with an orange face
    # between two lower ones: only its tip stands up against the man he aims at
    side("ring_base", [(0.0060, top - 0.0004), (0.0060, top + 0.0060), (0.0100, top + 0.0082), (0.0360, top + 0.0082), (0.0420, top + 0.0040), (0.0420, top - 0.0004)], 0.0180, "sight", bevel=0.0010)
    ring = turned("ring", [(0.0190, 0.0050), (0.0190, 0.0062), (0.0198, 0.0070), (0.0222, 0.0070), (0.0230, 0.0062), (0.0230, 0.0050)], "sight", y=SIGHT, sides=48)
    cut(ring, turned("ring_hole", [(0.01, 0.0052), (0.03, 0.0052)], "sight", y=SIGHT, sides=48))
    side("ring_stem", [(0.0192, top + 0.0070), (0.0192, SIGHT - 0.0050), (0.0228, SIGHT - 0.0050), (0.0228, top + 0.0070)], 0.0060, "sight", bevel=0.0005)
    for s in (-1, 1):
        side("wing", [(0.0090, top + 0.0060), (0.0130, SIGHT + 0.0040), (0.0170, SIGHT + 0.0062), (0.0270, SIGHT + 0.0062), (0.0330, SIGHT + 0.0010), (0.0380, top + 0.0060)], 0.0015, "sight", x=s * 0.0092, bevel=0.0004)
    knob = turned("windage", [(0.0100, 0), (0.0100, 0.0044), (0.0168, 0.0044), (0.0174, 0.0036), (0.0174, 0)], "sight", x=0.0230, y=top + 0.0098, sides=24, along="x")
    for i in range(8):
        a = math.tau * i / 8
        cut(knob, rod("nick", (0.0110, 0.0230 + 0.0046 * math.cos(a), top + 0.0098 + 0.0046 * math.sin(a)), (0.02, 0.0230 + 0.0046 * math.cos(a), top + 0.0098 + 0.0046 * math.sin(a)), 0.0007, "sight", sides=8))
    f = 0.6120
    front("post_band", [(x, y) for x, y in circle(0, B, 0.0128, 32)], f - 0.0130, f + 0.0100, "steel", bevel=0.0010)
    side("post_base", [(f - 0.0140, B + 0.0100), (f - 0.0120, B + 0.0190), (f + 0.0080, B + 0.0190), (f + 0.0110, B + 0.0100)], 0.0150, "steel", bevel=0.0012)
    side("post", [(f - 0.0060, B + 0.0170), (f - 0.0050, SIGHT), (f - 0.0020, SIGHT), (f + 0.0060, B + 0.0170)], 0.0022, "steel", bevel=0.0002, steps=1)
    side("post_face", [(f - 0.00605, SIGHT - 0.0095), (f - 0.0053, SIGHT - 0.0006), (f - 0.0049, SIGHT - 0.0006), (f - 0.0056, SIGHT - 0.0095)], 0.0019, "orange")
    for s in (-1, 1):
        ear = side("ear", [(f - 0.0110, B + 0.0170), (f - 0.0080, SIGHT - 0.0105), (f - 0.0040, SIGHT - 0.0070), (f + 0.0030, SIGHT - 0.0070), (f + 0.0060, SIGHT - 0.0115), (f + 0.0080, B + 0.0170)], 0.0022, "steel", x=s * 0.0072, bevel=0.0007)
        ear.data.transform(Matrix.Translation((0, 0, B + 0.018)) @ Matrix.Rotation(math.radians(s * 7), 4, "Y") @ Matrix.Translation((0, 0, -B - 0.018)))


def pump():
    # the fore-end: ribbed polymer all round the tube, swelling at each end so a hand can't slip off it
    f0, f1 = 0.2900, 0.4600
    across = [(x, y) for x, y in rounded(-0.0235, TUBE - 0.0240, 0.0235, TUBE + 0.0150, 0.0165, 8)]
    body = front("fore_end", across, f0, f1, "polymer", part="pump", bevel=0.0040, steps=4)
    cut(body, turned("barrel_way", [(f0 - 0.01, 0.0215), (f1 + 0.01, 0.0215)], "polymer", y=B, sides=40))
    grooves = []
    n = 11
    for i in range(n):
        f = f0 + 0.0200 + i * (f1 - f0 - 0.0400) / (n - 1)
        ring = [(x * 1.2, TUBE - 0.0045 + (y - TUBE + 0.0045) * 1.2) for x, y in across]
        inner = [(x * 0.925, TUBE - 0.0045 + (y - TUBE + 0.0045) * 0.925) for x, y in across]
        outer = front("groove", ring, f - 0.0032, f + 0.0032, "polymer", part="pump")
        cut(outer, front("core", inner, f - 0.01, f + 0.01, "polymer", part="pump"))
        grooves.append(outer)
    cut(body, *grooves)
    soften(body, 0.0012, 2, 32)
    turned("collar", [(f0 - 0.0070, 0.0134), (f0 - 0.0070, 0.0165), (f0 + 0.0020, 0.0175), (f0 + 0.0020, 0.0134)], "steel", part="pump", y=TUBE, sides=36)
    # and the bars from it into the receiver, either side of the tube
    for s in (-1, 1):
        box("bar", (s * 0.0148, (0.1000 + f0) / 2, TUBE + 0.0040), (0.0020, f0 - 0.1000, 0.0085), "steel", part="pump", bevel=0.0005)


def stock():
    side("grip", [(0.0120, LOW + 0.0010), (-0.0360, LOW + 0.0060), (-0.0370, LOW - 0.0080), (-0.0420, LOW - 0.0380), (-0.0580, LOW - 0.0860), (-0.0550, LOW - 0.0940), (-0.0250, LOW - 0.1030), (-0.0180, LOW - 0.0990), (-0.0070, LOW - 0.0560), (0.0030, LOW - 0.0220)], 0.0300, "polymer", bevel=0.0078, steps=5)
    for s in (-1, 1):
        for i in range(17):
            f, y = -0.0185 - 0.0016 * i, LOW - 0.0270 - 0.0037 * i
            box("check", (s * 0.0148, f, y), (0.0010, 0.0225, 0.0019), "polymer", bevel=0.0004, turn=(18, 0, 0))
    # the stock behind it, a hollow of its own so the grip stands clear
    side("stock", [(REAR + 0.0060, B + 0.0130), (REAR + 0.0040, LOW + 0.0050), (-0.0800, LOW - 0.0060), (-0.1150, LOW - 0.0250), (-0.1700, LOW - 0.0550), (-0.2650, LOW - 0.0830), (-0.2720, B + 0.0020), (-0.1500, B + 0.0080), (-0.0900, B + 0.0125)], 0.0390, "polymer", bevel=0.0110, steps=6)
    side("pad", [(-0.2640, LOW - 0.0850), (-0.2715, B + 0.0040), (-0.2880, B + 0.0020), (-0.2905, B - 0.0350), (-0.2850, LOW - 0.0840)], 0.0400, "rubber", bevel=0.0060, steps=4)
    for i in range(3):
        side("pad_line", [(-0.2745 - i * 0.0040, LOW - 0.0700), (-0.2800 - i * 0.0040, B - 0.0120), (-0.2812 - i * 0.0040, B - 0.0120), (-0.2757 - i * 0.0040, LOW - 0.0700)], 0.0406, "rubber", bevel=0.0002, steps=1)
    rod("swivel", (-0.0205, -0.2200, LOW - 0.0350), (0.0205, -0.2200, LOW - 0.0350), 0.0048, "steel", sides=20, chamfer=0.0010)


def shells():
    """A shell of buckshot and one with a slug, each 66 mm long about its middle, its brass to the rear."""
    for name, hull in (("shell", "red"), ("slug", "green")):
        turned("head", [(-0.0330, 0), (-0.0330, 0.0106), (-0.0325, 0.0111), (-0.0312, 0.0111), (-0.0306, 0.0103), (-0.0170, 0.0103), (-0.0166, 0.01005)], "brass", part=name, sides=36)
        turned("cap", [(-0.0334, 0), (-0.0334, 0.0028), (-0.0330, 0.0031), (-0.0326, 0.0031)], "primer", part=name, sides=20)
        turned("hull", [(-0.0168, 0.0100), (0.0290, 0.0100), (0.0318, 0.0096), (0.0330, 0.0086), (0.0326, 0.0072), (0.0304, 0.0060), (0.0296, 0)], hull, part=name, sides=36)
        for i in range(24):  # (the ribs moulded down the plastic)
            a = math.tau * i / 24
            rod("rib", (0.00995 * math.cos(a), -0.0140, 0.00995 * math.sin(a)), (0.00995 * math.cos(a), 0.0250, 0.00995 * math.sin(a)), 0.0004, hull, part=name, sides=6)
        for i in range(6):  # (and the folds of its crimp)
            a = math.tau * i / 6
            rod("fold", (0, 0.0300, 0), (0.0070 * math.cos(a), 0.0312, 0.0070 * math.sin(a)), 0.0007, hull, part=name, sides=6)


if __name__ == "__main__":
    hs.run("shotgun", (receiver, works, barrel, sights, pump, stock, shells), FINISHES)
