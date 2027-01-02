"""The M110, the Coalition's marksman's rifle: the M4's big brother for the full-sized 7.62 round,
in flat dark earth, with a longer barrel and fore-end, a twenty-round box and a six-power scope.

    python tools/weapons/m110.py OUT_DIR [--size 4096] [--samples 8] [--no-bake]

Its bore, its rail and its grip lie where the M4's do (m4.py), so a hand closes on both alike and
what hangs on one's rails (m4_kit.py) hangs on the other's.
"""

import math
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import fittings
import hard_surface as hs
import m4
import m4_stocks
from hard_surface import box, circle, cut, front, joined, mirrored, place, rail, rod, rounded, side, soften, text, turned
from m4 import REAR, TOP, B
from mathutils import Matrix

FACE = 0.2160  # the front of the receiver
FORE = 0.5250  # the front of the fore-end
MUZZLE = 0.7560
SIGHT = TOP + 0.0383  # the line of his eye: the same through every sight (ViewmodelRifle.M4_SIGHT)
Y0 = B - 0.0150  # where the two halves of the receiver meet

FINISHES = {
    **m4.FINISHES,
    **fittings.FINISHES,
    # the dark earth it's finished in, aluminium and polymer alike
    "earth": {"colour": (0.190, 0.140, 0.089), "metal": 0.25, "bare": 1.0, "rough": 0.54, "worn": (0.40, 0.36, 0.30), "wear": 0.9, "grain": 0.16},
    "earth_polymer": {"colour": (0.172, 0.127, 0.083), "metal": 0.0, "bare": 0.0, "rough": 0.62, "worn": (0.27, 0.215, 0.155), "wear": 0.6, "worn_rough": 0.45, "grain": 0.38, "grain_size": 1100.0},
}


def upper():
    s = [(0.0125, B - 0.0148), (0.0140, B - 0.0110), (0.0178, B - 0.0045), (0.0186, B + 0.0022), (0.0178, B + 0.0090), (0.0138, B + 0.0155), (0.0090, B + 0.0195), (0.0078, B + 0.0245)]
    body = front("upper", s + [(-x, y) for x, y in reversed(s)], REAR + 0.004, FACE - 0.004, "earth")
    port = box("port", (0.0150, 0.1240, B + 0.0010), (0.02, 0.0760, 0.0185), "earth", bevel=0.002)
    bore = turned("bore", [(-0.03, 0.0138), (0.21, 0.0138)], "earth", y=B, sides=28)
    slot = box("slot", (0, 0.02, B + 0.0165), (0.0132, 0.16, 0.0085), "earth")
    cut(body, port, bore, slot)
    soften(body, 0.0009, 2, 35)
    turned("nut_ring", [(FACE - 0.006, 0.0138), (FACE - 0.006, 0.0196), (FACE - 0.0052, 0.0204), (FACE + 0.0002, 0.0204), (FACE + 0.001, 0.0196), (FACE + 0.001, 0.0138)], "earth", y=B)
    rail("top_rail", REAR + 0.006, FACE, TOP, "earth", foot=0.0)
    side("deflector", [(0.0800, B + 0.0140), (0.0850, B - 0.0100), (0.0730, B - 0.0120), (0.0550, B - 0.0095), (0.0660, B + 0.0125)], 0.0120, "earth", x=0.0195, bevel=0.0025, steps=3)
    rod("assist_tube", (0.0180, 0.066, B + 0.0035), (0.0300, 0.018, B + 0.0035), 0.0086, "earth", sides=28, chamfer=0.001)
    rod("assist", (0.0280, 0.026, B + 0.0035), (0.0333, 0.005, B + 0.0035), 0.0067, "steel", sides=28, chamfer=0.0012)
    rod("cover_rod", (0.0188, 0.0790, B - 0.0105), (0.0188, 0.1700, B - 0.0105), 0.0016, "steel", sides=12)
    lid = front("cover", [(0.0186, B - 0.0105), (0.0200, B - 0.0105), (0.0232, B - 0.0290), (0.0217, B - 0.0293)], 0.0850, 0.1640, "earth", bevel=0.0005)
    joined(lid, box("cover_catch", (0.0239, 0.1240, B - 0.0200), (0.002, 0.014, 0.006), "earth", bevel=0.0006))
    for f in (0.0105, 0.1980):
        side("lug", circle(f, B - 0.0180, 0.0060, 20), 0.0135, "earth", bevel=0.0006)


def lower():
    y0 = Y0
    body = side("lower", [(REAR + 0.002, y0), (FACE - 0.010, y0), (FACE - 0.007, y0 - 0.006), (FACE - 0.011, y0 - 0.018), (0.1960, y0 - 0.0230), (0.0925, y0 - 0.0355), (0.076, y0 - 0.0348), (0.012, y0 - 0.0318), (-0.006, y0 - 0.0288), (-0.0135, y0 - 0.0160)], 0.0244, "earth")
    well = side("well", [(0.0915, y0), (0.1935, y0), (0.1955, y0 - 0.010), (0.1935, y0 - 0.0530), (0.1955, y0 - 0.0585), (0.1945, y0 - 0.0610), (0.0885, y0 - 0.0530), (0.0875, y0 - 0.0500), (0.0900, y0 - 0.0450)], 0.0322, "earth")
    hole = side("hole", [(0.0965, y0 + 0.02), (0.1845, y0 + 0.02), (0.1845, y0 - 0.08), (0.0965, y0 - 0.08)], 0.0262, "earth", bevel=0.001)
    soften(body, 0.0012, 3, 35)
    joined(body, well)
    cut(body, hole)
    soften(body, 0.0009, 2, 40)
    for i in range(7):
        rod("grip_line", (-0.011, 0.1948, y0 - 0.018 - i * 0.0046), (0.011, 0.1948, y0 - 0.018 - i * 0.0046), 0.0010, "earth", sides=8)
    turned("tower", [(REAR + 0.016, 0.0150), (REAR + 0.016, 0.0186), (REAR + 0.015, 0.0196), (-0.0175, 0.0196), (-0.0187, 0.0186), (-0.0187, 0.0150)], "earth", y=B)
    side("web", [(REAR + 0.014, B - 0.012), (-0.0175, B - 0.012), (-0.0165, B - 0.026), (-0.006, B - 0.040), (0.004, B - 0.040)], 0.0225, "earth", bevel=0.002, steps=3)
    side("plate", [(-0.0190, B + 0.0175), (-0.0190, B - 0.0300), (-0.0222, B - 0.0300), (-0.0222, B + 0.0175)], 0.0270, "steel", bevel=0.0009)
    turned("castle", [(-0.0315, 0.0145), (-0.0315, 0.0172), (-0.0307, 0.0180), (-0.0232, 0.0180), (-0.0224, 0.0172), (-0.0224, 0.0145)], "steel", y=B, sides=48)
    # (the guard, the trigger and the grip where the M4's are: m4.B - 0.0138 the line they hang from)
    g = B - 0.0138
    side("guard", [(0.0905, g - 0.0500), (0.0905, g - 0.0535), (0.078, g - 0.0645), (0.070, g - 0.0672), (0.034, g - 0.0660), (0.022, g - 0.0590), (0.012, g - 0.0425), (0.0165, g - 0.0400), (0.0255, g - 0.0560), (0.0360, g - 0.0622), (0.069, g - 0.0634), (0.0755, g - 0.0612), (0.0865, g - 0.0500)], 0.0125, "earth", bevel=0.0011)
    side("trigger", [(0.0560, g - 0.0300), (0.0655, g - 0.0300), (0.0650, g - 0.0400), (0.0672, g - 0.0490), (0.0720, g - 0.0570), (0.0700, g - 0.0585), (0.0632, g - 0.0530), (0.0590, g - 0.0440)], 0.0068, "steel", part="trigger", bevel=0.0010, steps=3)
    for f, y, r in ((0.0530, g - 0.0135, 0.0025), (0.0740, g - 0.0215, 0.0025), (0.0105, B - 0.0210, 0.0036), (0.1980, B - 0.0205, 0.0038)):
        turned("pin", [(-0.0130, 0), (-0.0130, r - 0.0006), (-0.0126, r), (0.0126, r), (0.0130, r - 0.0006), (0.0130, 0)], "steel", x=f, y=y, sides=20, along="x")
    for s in (-1, 1):
        x = s * 0.0122
        drum = turned("drum", [(0, 0), (0, 0.0056), (0.0022, 0.0056), (0.0026, 0.0050), (0.0026, 0)], "steel", sides=28, along="x")
        lever = side("lever", [(0.0, 0.0040), (0.0165, 0.0026), (0.0195, 0.0), (0.0165, -0.0030), (0.0, -0.0040)], 0.0030, "steel", x=0.0030, bevel=0.0008)
        for ob in (drum, lever):
            if s < 0:
                ob.data.transform(Matrix.Scale(-1, 4, (1, 0, 0)))
                ob.data.flip_normals()
            place(ob, (x, 0.0255, g - 0.0165))
        text("SAFE", (s * 0.01225, 0.0475, g - 0.0155), 0.0032, s)
        text("FIRE", (s * 0.01225, 0.0255, g - 0.0075), 0.0032, s)
    text("M110", (-0.01625, 0.1560, y0 - 0.0190), 0.0060, -1)
    text("CAL 7.62x51 MM", (-0.01625, 0.1560, y0 - 0.0275), 0.0032, -1)
    text("SER 0038114", (-0.01625, 0.1560, y0 - 0.0335), 0.0032, -1)
    side("fence", rounded(0.0735, g - 0.0280, 0.0920, g - 0.0120, 0.0045), 0.0035, "earth", x=0.0133, bevel=0.0012)
    turned("mag_button", [(0.0146, 0), (0.0146, 0.0052), (0.0171, 0.0052), (0.0176, 0.0046), (0.0176, 0)], "steel", x=0.0830, y=g - 0.0200, sides=28, along="x")
    side("bolt_catch", [(0.0870, g - 0.0045), (0.0930, g - 0.0045), (0.0935, g - 0.0150), (0.0965, g - 0.0200), (0.0965, g - 0.0290), (0.0840, g - 0.0290), (0.0840, g - 0.0200), (0.0868, g - 0.0150)], 0.0034, "steel", x=-0.0150, bevel=0.0008)
    side("catch_pad", rounded(0.0835, g - 0.0140, 0.0970, g - 0.0010, 0.0042), 0.0032, "steel", x=-0.0161, bevel=0.0010)
    side("grip", [(0.0215, g - 0.0330), (0.0290, g - 0.0430), (0.0225, g - 0.0600), (0.0135, g - 0.0760), (0.0085, g - 0.0900), (-0.0010, g - 0.1180), (-0.0030, g - 0.1275), (-0.0330, g - 0.1200), (-0.0315, g - 0.1090), (-0.0205, g - 0.0800), (-0.0135, g - 0.0560), (-0.0150, g - 0.0400), (-0.0245, g - 0.0270), (-0.0140, g - 0.0265)], 0.0290, "polymer", bevel=0.0075, steps=5)
    for i in range(9):
        t = i / 8
        f, y = -0.0160 - 0.0148 * t, g - 0.0660 - 0.0420 * t
        rod("grip_rib", (-0.0100, f - 0.0002, y), (0.0100, f - 0.0002, y), 0.0009, "rubber", sides=8)
    turned("carrier", [(0.020, 0), (0.020, 0.0120), (0.0215, 0.0134), (0.1560, 0.0134), (0.1572, 0.0122), (0.1572, 0.0095), (0.1750, 0.0095), (0.1760, 0.0086), (0.1760, 0)], "bolt", part="bolt", y=B, sides=36)
    for i in range(7):
        box("carrier_cut", (0.0131, 0.0960 + i * 0.0052, B + 0.0015), (0.0014, 0.0024, 0.0070), "steel", part="bolt")


def stock():
    m4_stocks.marksman("stock", "earth_polymer")


def fore_end():
    """A heavy barrel in a longer free-floating tube: flat-sided like the M4's, so the same hand fits it."""
    turned("barrel", [(FACE, 0.0125), (0.245, 0.0125), (0.246, 0.0108), (0.556, 0.0104), (0.690, 0.0096), (0.6915, 0.0082), (0.706, 0.0082)], "steel", y=B, sides=36)
    hider = turned("hider", [(0.6980, 0.0076), (0.6980, 0.0108), (0.6995, 0.0118), (0.7130, 0.0118), (0.7145, 0.0108), (0.7170, 0.0108), (0.7185, 0.0116), (MUZZLE - 0.0012, 0.0116), (MUZZLE, 0.0106), (MUZZLE, 0.0072), (MUZZLE - 0.006, 0.0052), (0.7080, 0.0050), (0.7080, 0)], "steel", y=B, sides=36)
    for i in range(5):
        a = math.radians(-72 + 36 * i)
        cut(hider, place(box("slot", (0, 0, 0), (0.0038, 0.0270, 0.012), "steel", bevel=0.0017, steps=3), (0.0112 * math.sin(a), 0.7355, B + 0.0112 * math.cos(a)), (0, math.degrees(a), 0)))
    w, c = 0.0198, 0.0112
    octagon = [(w, -c), (w, c), (c, w), (-c, w), (-w, c), (-w, -c), (-c, -w), (c, -w)]
    tube = front("tube", [(x, y + B) for x, y in octagon], FACE + 0.0018, FORE, "earth")
    cut(tube, front("inner", [(x * 0.86, y * 0.86 + B) for x, y in octagon], FACE - 0.01, FORE + 0.01, "earth"))
    # (round holes between the rails, drawn out along the bore)
    for k in range(4):
        for i in range(8):
            hole = turned("oblong", [(0, 0.0042), (0.02, 0.0042)], "earth", sides=20, along="y", at=0.010)
            for v in hole.data.vertices:
                v.co.y += math.copysign(0.0085, v.co.y) if abs(v.co.y) > 1e-6 else 0.0
            cut(tube, place(hole, (0, FACE + 0.028 + i * 0.036, B), (0, 45 + 90 * k, 0)))
    soften(tube, 0.0006, 2, 25)
    top = TOP - B
    rail("rail_top", FACE + 0.0018, FORE, TOP, "earth", foot=0.004, first=0.0032)
    for angle in (90, 180, 270):
        rail("rail_side", FACE + 0.022, FORE - 0.003, B + top - 0.0025, "earth", foot=0.004, angle=angle, about=(0.0, B), first=0.001)
    for s in (-1, 1):
        for f in (FACE + 0.0085, FACE + 0.0175):
            bolt = turned("bolt_head", [(0.0165, 0), (0.0165, 0.0034), (0.0187, 0.0034), (0.0192, 0.0029), (0.0192, 0.0017), (0.0175, 0.0015), (0.0175, 0)], "steel", x=f, y=B - 0.0155, sides=20, along="x")
            if s < 0:
                mirrored(bolt)
                hs.made.remove(bolt)
                hs.bpy.data.objects.remove(bolt)
    for angle in (90, 180, 270):
        f0, f1 = 0.2460, 0.4060
        half = [(0.0126, -0.0062), (0.0126, 0.0016), (0.0108, 0.0034), (-0.0108, 0.0034), (-0.0126, 0.0016), (-0.0126, -0.0062), (-0.0109, -0.0062), (-0.0109, -0.0002), (0.0109, -0.0002), (0.0109, -0.0062)]
        yy = B + top - 0.0025
        turn = Matrix.Translation((0, 0, B)) @ Matrix.Rotation(math.radians(angle), 4, "Y") @ Matrix.Translation((0, 0, -B))
        front("cover", [(x, y + yy) for x, y in half], f0, f1, "rubber", bevel=0.0006).data.transform(turn)
        for i in range(int((f1 - f0 - 0.008) / 0.0062)):
            box("rib", (0, f0 + 0.007 + i * 0.0062, yy + 0.0038), (0.0196, 0.0030, 0.0018), "rubber", bevel=0.0007).data.transform(turn)


def bipod():
    """Two legs folded forward under the barrel, as he carries it."""
    y = B - 0.0290
    box("pod_clamp", (0, 0.5060, y - 0.0040), (0.0300, 0.0320, 0.0130), "alloy", bevel=0.0020, steps=3)
    rod("pod_axle", (-0.0270, 0.5180, y - 0.0110), (0.0270, 0.5180, y - 0.0110), 0.0052, "steel", sides=22, chamfer=0.0010)
    for s in (-1, 1):
        x = s * 0.0215
        rod("pod_leg", (x, 0.5120, y - 0.0110), (x, 0.6180, y - 0.0085), 0.0062, "alloy", sides=24, chamfer=0.0012)
        rod("pod_foot_tube", (x, 0.6150, y - 0.0085), (x, 0.6680, y - 0.0072), 0.0046, "steel", sides=22, chamfer=0.0008)
        rod("pod_ring", (x, 0.6080, y - 0.0087), (x, 0.6200, y - 0.0084), 0.0076, "alloy", sides=24, chamfer=0.0010)
        rod("pod_foot", (x, 0.6620, y - 0.0073), (x, 0.6800, y - 0.0069), 0.0078, "rubber", sides=24, chamfer=0.0024)


def magazine(part="magazine", long=0.1420):
    """A straight steel box of twenty; the long rounds fill it front to back."""
    top, bottom = Y0 - 0.0060, Y0 - long
    f0, f1 = 0.0990, 0.1820
    lean = 0.055  # (it rakes forward a little as it goes down)
    def at(f, y):
        return (f + (top - y) * lean, y)
    side("mag_body", [at(f0, top), at(f1, top), at(f1, bottom), at(f0, bottom + 0.0040)], 0.0238, "magazine", part=part, bevel=0.0024, steps=3)
    # the ribs pressed along its sides and the seam up its back
    for s in (-1, 1):
        for df in (0.0160, 0.0580):
            side("mag_rib", [at(f0 + df - 0.0032, top - 0.0560), at(f0 + df + 0.0032, top - 0.0560), at(f0 + df + 0.0032, bottom + 0.0100), at(f0 + df - 0.0032, bottom + 0.0100)], 0.0026, "magazine", part=part, x=s * 0.0122, bevel=0.0011, steps=2)
        text("7.62 MM", (s * 0.01195, 0.1400 if s < 0 else 0.1250, bottom + 0.0180), 0.0044, s, part=part)
    side("mag_seam", [at(f0 - 0.0014, top - 0.0560), at(f0 + 0.0020, top - 0.0560), at(f0 + 0.0020, bottom + 0.0040), at(f0 - 0.0014, bottom + 0.0040)], 0.0090, "magazine", part=part, bevel=0.0008)
    f, y = at((f0 + f1) / 2, bottom)
    box("mag_floor", (0, f, y + 0.0010), (0.0272, 0.0900, 0.0078), "magazine", part=part, bevel=0.0018, steps=3, turn=(math.degrees(lean) * 0.6, 0, 0))
    for s in (-1, 1):
        front("lip", [(s * 0.0119, top - 0.004), (s * 0.0119, top + 0.0060), (s * 0.0078, top + 0.0092), (s * 0.0064, top + 0.0078), (s * 0.0100, top + 0.0042), (s * 0.0100, top - 0.004)], 0.1010, 0.1560, "magazine", part=part, bevel=0.0004)
    for x, yy in ((-0.0026, top + 0.0040), (0.0042, top - 0.0048)):
        turned("round_case", [(0.1020, 0), (0.1020, 0.0058), (0.1031, 0.0060), (0.1038, 0.0060), (0.1042, 0.0052), (0.1052, 0.0052), (0.1058, 0.0060), (0.1420, 0.0057), (0.1455, 0.0043), (0.1530, 0.0043)], "brass", part=part, x=x, y=yy, sides=20)
        turned("round_ball", [(0.1525, 0.0039), (0.1560, 0.0039), (0.1640, 0.0030), (0.1700, 0.0014), (0.1730, 0)], "copper", part=part, x=x, y=yy, sides=20)


def scope(p="scope6"):
    """Six-power glass in two rings: a wide objective and three drums."""
    y = SIGHT
    turned("tube", [
        (-0.0060, 0), (-0.0060, 0.0186), (-0.0048, 0.0206), (0.0060, 0.0210), (0.0300, 0.0210), (0.0312, 0.0200), (0.0320, 0.0200), (0.0330, 0.0216), (0.0440, 0.0216), (0.0450, 0.0200), (0.0560, 0.0152),
        (0.2040, 0.0152), (0.2380, 0.0238), (0.2400, 0.0242), (0.2860, 0.0242), (0.2872, 0.0232), (0.2872, 0.0212), (0.2820, 0.0208), (0.2820, 0)], "sight", part=p, y=y, sides=60)
    turned("eye_glass", [(-0.0066, 0.0184), (-0.0070, 0)], "glass", part=p, y=y, sides=48)
    turned("front_glass", [(0.2830, 0.0208), (0.2838, 0)], "glass", part=p, y=y, sides=52)
    for i in range(22):  # the ring that sets its power, ribbed for a glove
        a = math.tau * i / 22
        rod("power_grip", (0.0214 * math.cos(a), 0.0338, y + 0.0214 * math.sin(a)), (0.0214 * math.cos(a), 0.0432, y + 0.0214 * math.sin(a)), 0.0011, "sight", part=p, sides=6)
    box("saddle", (0, 0.1260, y), (0.0340, 0.0340, 0.0340), "sight", part=p, bevel=0.0070, steps=4)
    turned("range_drum", [(y + 0.0150, 0), (y + 0.0150, 0.0124), (y + 0.0186, 0.0124), (y + 0.0192, 0.0114), (y + 0.0330, 0.0114), (y + 0.0342, 0.0102), (y + 0.0342, 0)], "sight", part=p, x=0, y=0.1260, sides=40, along="y")
    for i in range(20):
        a = math.tau * i / 20
        rod("drum_grip", (0.0113 * math.cos(a), 0.1260 + 0.0113 * math.sin(a), y + 0.0225), (0.0113 * math.cos(a), 0.1260 + 0.0113 * math.sin(a), y + 0.0325), 0.0008, "sight", part=p, sides=6)
        box("range_mark", (0.0125 * math.cos(a), 0.1260 + 0.0125 * math.sin(a), y + 0.0168), (0.0005, 0.0007, 0.0022 if i % 5 else 0.0032), "paint", part=p, turn=(0, 0, math.degrees(a)))
    fittings.knob(0.0160, 0.0300, 0.1260, y, 0.0112, "sight", p, 18)
    fittings.knob(-0.0160, -0.0270, 0.1260, y, 0.0118, "sight", p, 18)
    # the mount: one piece of aluminium, a ring at each end split and screwed across the top
    side("mount", [(0.0760, TOP - 0.0040), (0.0760, TOP + 0.0060), (0.0820, y - 0.0140), (0.0980, y - 0.0140), (0.1060, TOP + 0.0110), (0.1700, TOP + 0.0110), (0.1780, y - 0.0140), (0.1940, y - 0.0140), (0.2000, TOP + 0.0060), (0.2000, TOP - 0.0040)], 0.0240, "alloy", part=p, bevel=0.0014)
    cut(hs.made[-1], front("seat", [(-0.0108, TOP - 0.01), (0.0108, TOP - 0.01), (0.0108, TOP + 0.0002), (-0.0108, TOP + 0.0002)], 0.06, 0.22, "alloy", part=p))
    for f in (0.0900, 0.1860):
        turned("ring", [(f - 0.0085, 0.0150), (f - 0.0085, 0.0182), (f - 0.0076, 0.0191), (f + 0.0076, 0.0191), (f + 0.0085, 0.0182), (f + 0.0085, 0.0150)], "alloy", part=p, y=y, sides=48)
        for s in (-1, 1):
            box("ring_ear", (s * 0.0195, f, y), (0.0070, 0.0150, 0.0110), "alloy", part=p, bevel=0.0012)
            for df in (-0.0040, 0.0040):
                turned("ring_screw", [(y + 0.0052, 0), (y + 0.0052, 0.0022), (y + 0.0072, 0.0022), (y + 0.0076, 0.0017), (y + 0.0066, 0.0010), (y + 0.0066, 0)], "steel", part=p, x=s * 0.0198, y=f + df, sides=16, along="y")
    for f in (0.0920, 0.1840):
        fittings.knob(0.0120, 0.0190, f, TOP - 0.0010, 0.0060, "steel", p, 8)


def kit():
    """What goes on it alone: its own suppressor and a short box of ten."""
    fittings.suppressor("suppressor", 0.6900, 0.8900, B, 0.0215, 0.0056, "earth")
    magazine("mag_short", 0.1010)


if __name__ == "__main__":
    hs.run("m110", (upper, lower, m4.handle, m4.tube, stock, fore_end, bipod, magazine, scope, kit), FINISHES)
