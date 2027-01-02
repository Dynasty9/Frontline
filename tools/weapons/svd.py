"""The SVD, the other side's marksman's rifle: a long thin barrel, laminated birch with a hole
through the stock for his thumb, ten rounds of the old full-sized cartridge.

    python tools/weapons/svd.py OUT_DIR [--size 4096] [--samples 8] [--no-bake]

Its receiver, its grip and the rail on its left lie where the AKM's do (akm.py), so a hand closes
on both alike and the sights that go on one (akm_kit.py) go on the other.
"""

import math
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import akm
import fittings
import hard_surface as hs
from akm import SIGHT, B
from hard_surface import box, cut, front, joined, mirrored, rod, rounded, side, soften, turned

LOW = B - 0.0560  # the receiver's floor
POST = 0.7700  # where the front sight's post stands
MUZZLE = 0.8900

FINISHES = {**akm.FINISHES, **fittings.FINISHES}


def receiver():
    akm.receiver(0.1560, ("1981", "TB 2206", "7.62x54"), False)


def stock():
    """Grip and stock in one: birch, cut away behind the grip and between the comb and the toe."""
    grip = side("grip", [(0.0150, LOW + 0.0010), (-0.0680, LOW + 0.0010), (-0.0680, LOW - 0.0080), (-0.0330, LOW - 0.0110), (-0.0400, LOW - 0.0400), (-0.0560, LOW - 0.0860), (-0.0530, LOW - 0.0930), (-0.0230, LOW - 0.1010), (-0.0170, LOW - 0.0970), (-0.0060, LOW - 0.0560), (0.0040, LOW - 0.0220)], 0.0300, "wood", bevel=0.0080, steps=5)
    comb = side("comb", [(-0.0640, B + 0.0010), (-0.0640, LOW - 0.0080), (-0.1000, LOW - 0.0040), (-0.1500, LOW + 0.0060), (-0.2700, LOW + 0.0010), (-0.3300, LOW - 0.0100), (-0.3380, B - 0.0120), (-0.1500, B - 0.0080), (-0.0950, B - 0.0030)], 0.0370, "wood", bevel=0.0110, steps=6)
    strut = side("strut", [(-0.0250, LOW - 0.1000), (-0.0560, LOW - 0.0820), (-0.1600, LOW - 0.0610), (-0.2800, LOW - 0.0400), (-0.3330, LOW - 0.0200), (-0.3290, LOW - 0.0780), (-0.1700, LOW - 0.0880)], 0.0330, "wood", bevel=0.0095, steps=6)
    heel = side("heel", [(-0.2860, B - 0.0150), (-0.3380, B - 0.0120), (-0.3290, LOW - 0.0780), (-0.2860, LOW - 0.0800)], 0.0370, "wood", bevel=0.0110, steps=6)
    joined(grip, comb, strut, heel)
    soften(grip, 0.0018, 3, 40)
    # the plate on its butt, and the cheekpiece of leather strapped over the comb
    side("butt", [(-0.3340, B - 0.0110), (-0.3260, LOW - 0.0780), (-0.3290, LOW - 0.0800), (-0.3330, LOW - 0.0780), (-0.3410, B - 0.0130), (-0.3385, B - 0.0100)], 0.0375, "steel", bevel=0.0012)
    side("cheek", [(-0.1560, B - 0.0100), (-0.1620, B + 0.0080), (-0.1700, B + 0.0120), (-0.2640, B + 0.0110), (-0.2740, B + 0.0070), (-0.2800, B - 0.0120)], 0.0350, "rubber", bevel=0.0090, steps=5)
    for f in (-0.1800, -0.2560):
        front("cheek_strap", rounded(-0.0196, LOW - 0.0020, 0.0196, B - 0.0060, 0.0090), f - 0.0070, f + 0.0070, "rubber", bevel=0.0010)
    for s in (-1, 1):
        fittings.slot_screw(s * 0.0178, -0.0820, B - 0.0240, 0.0040, "body", s > 0)


def barrel():
    turned("barrel", [(0.18, 0.0100), (0.4900, 0.0096), (0.5600, 0.0088), (0.8000, 0.0080), (0.8200, 0.0076)], "steel", y=B, sides=32)
    # the long flash hider, five slots in it
    hider = turned("hider", [(0.8000, 0.0078), (0.8000, 0.0112), (0.8012, 0.0120), (0.8180, 0.0120), (0.8200, 0.0108), (0.8260, 0.0104), (MUZZLE - 0.0100, 0.0118), (MUZZLE - 0.0012, 0.0118), (MUZZLE, 0.0108), (MUZZLE, 0.0074), (MUZZLE - 0.008, 0.0054), (0.8240, 0.0050), (0.8240, 0)], "steel", y=B, sides=40)
    for i in range(5):
        a = math.radians(72 * i)
        hs.place(box("slot", (0, 0, 0), (0.0036, 0.0400, 0.0130), "steel", bevel=0.0017, steps=3), (0.0112 * math.sin(a), 0.8540, B + 0.0112 * math.cos(a)), (0, math.degrees(a), 0))
        cut(hider, hs.made[-1])
    soften(hider, 0.0004, 1, 40)
    # the gas block with its two-position screw, and the tube back from it into the wood
    side("gas_block", [(0.5020, B - 0.0130), (0.5460, B - 0.0130), (0.5460, B + 0.0120), (0.5400, B + 0.0340), (0.5020, B + 0.0340), (0.4960, B + 0.0180)], 0.0230, "steel", bevel=0.0024, steps=3)
    turned("gas_screw", [(0.5380, 0), (0.5380, 0.0076), (0.5520, 0.0076), (0.5530, 0.0066), (0.5530, 0)], "steel", y=B + 0.0230, sides=26)
    for i in range(12):
        a = math.tau * i / 12
        rod("gas_grip", (0.0076 * math.cos(a), 0.5420, B + 0.0230 + 0.0076 * math.sin(a)), (0.0076 * math.cos(a), 0.5510, B + 0.0230 + 0.0076 * math.sin(a)), 0.0008, "steel", sides=6)
    turned("gas_tube", [(0.4700, 0.0088), (0.5040, 0.0088)], "steel", y=B + 0.0230, sides=28)
    # the front sight on its own block, a hood of two ears round the post
    base = side("post_base", [(0.7440, B - 0.0110), (0.7960, B - 0.0110), (0.7960, B + 0.0110), (0.7820, B + 0.0150), (0.7800, B + 0.0330), (0.7600, B + 0.0330), (0.7580, B + 0.0150), (0.7440, B + 0.0110)], 0.0215, "steel", bevel=0.0018, steps=3)
    cut(base, turned("base_hole", [(-0.02, 0.0046), (0.02, 0.0046)], "steel", x=POST, y=B + 0.0220, sides=22, along="x"))
    for s in (-1, 1):
        side("ear", [(0.7610, B + 0.0310), (0.7790, B + 0.0310), (0.7775, B + 0.0540), (0.7740, B + 0.0610), (0.7660, B + 0.0610), (0.7625, B + 0.0540)], 0.0028, "steel", x=s * 0.0112, bevel=0.0008)
    rod("post", (0, POST, B + 0.0300), (0, POST, SIGHT), 0.0012, "steel", sides=16, chamfer=0.0002)
    rod("post_foot", (0, POST, B + 0.0300), (0, POST, B + 0.0385), 0.0033, "steel", sides=16, chamfer=0.0005)


def furniture():
    """The wood round the barrel in two halves, let through with slots to cool it."""
    lower = side("lower_guard", [(0.2200, B + 0.0080), (0.2200, B - 0.0230), (0.2400, B - 0.0290), (0.3000, B - 0.0320), (0.3800, B - 0.0300), (0.4700, B - 0.0230), (0.4760, B + 0.0080)], 0.0480, "wood", bevel=0.0110, steps=6)
    upper = front("upper_guard", [(0.0225, B + 0.0085)] + [(0.0225 * math.cos(a), B + 0.0175 + 0.0185 * math.sin(a)) for a in (math.pi * i / 18 for i in range(19))] + [(-0.0225, B + 0.0085)], 0.2240, 0.4740, "wood", bevel=0.0024, steps=3)
    for i in range(6):
        f = 0.2620 + i * 0.0340
        for half, y in ((upper, B + 0.0220), (lower, B - 0.0060)):
            cut(half, side("vent", rounded(f - 0.0105, y - 0.0040, f + 0.0105, y + 0.0040, 0.0038), 0.08, "wood"))
    soften(lower, 0.0010, 2, 32)
    soften(upper, 0.0008, 2, 32)
    # the tin liner that shows through the slots, and the steel caps at either end
    front("liner", [(0.0160 * math.cos(a), B + 0.0060 + 0.0270 * math.sin(a)) for a in (math.tau * i / 28 for i in range(28))], 0.2280, 0.4720, "cover")
    for f0, f1 in ((0.2120, 0.2230), (0.4740, 0.4880)):
        front("cap", rounded(-0.0225, B - 0.0240, 0.0225, B + 0.0350, 0.0140), f0, f1, "steel", bevel=0.0016, steps=3)
    rod("cap_lever", (0.0200, 0.4810, B - 0.0060), (0.0275, 0.4810, B - 0.0060), 0.0042, "steel", sides=20, chamfer=0.0008)
    side("sling_loop", [(0.4780, B - 0.0230), (0.4840, B - 0.0230), (0.4890, B - 0.0380), (0.4840, B - 0.0410), (0.4730, B - 0.0400), (0.4740, B - 0.0370), (0.4830, B - 0.0370)], 0.0030, "steel", x=-0.0160, bevel=0.0008)


def magazine(part="magazine", rounds=10):
    """Ten long rimmed rounds in a pressed steel box, all but straight, a cross pressed in each side."""
    top = LOW + 0.0230
    long = 0.0980 + (rounds - 10) * 0.0072
    bend = 0.60
    rows = 10

    def at(i, f):
        d = long * i / rows
        return (f + bend * d * d, top - d)

    f0, f1 = 0.0735, 0.1530
    side("mag_body", [at(i, f1) for i in range(rows + 1)] + [at(i, f0) for i in range(rows, -1, -1)], 0.0240, "magazine", part=part, bevel=0.0026, steps=3)
    for s in (-1, 1):
        # (the waffle that stiffens it: three ribs down, one across)
        for f in (0.0900, 0.1130, 0.1360):
            side("mag_rib", [at(i, f + 0.0034) for i in range(4, rows)] + [at(i, f - 0.0034) for i in range(rows - 1, 3, -1)], 0.0026, "magazine", part=part, x=s * 0.0124, bevel=0.0010, steps=2)
        y = top - long * 0.66
        side("mag_band", [(f0 + 0.0120, y + 0.0030), (f1 - 0.0060, y + 0.0030), (f1 - 0.0060, y - 0.0030), (f0 + 0.0120, y - 0.0030)], 0.0024, "magazine", part=part, x=s * 0.0124, bevel=0.0010, steps=2)
    side("mag_spine", [at(i, f0 + 0.0020) for i in range(4, rows + 1)] + [at(i, f0 - 0.0024) for i in range(rows, 3, -1)], 0.0085, "magazine", part=part, bevel=0.0012)
    f, y = at(rows, (f0 + f1) / 2)
    box("mag_floor", (0, f, y), (0.0285, 0.0860, 0.0060), "magazine", part=part, bevel=0.0014, turn=(math.degrees(math.atan(2 * bend * long)) * 0.5, 0, 0))
    for s in (-1, 1):
        front("lip", [(s * 0.0120, top - 0.004), (s * 0.0120, top + 0.0050), (s * 0.0078, top + 0.0085), (s * 0.0064, top + 0.0072), (s * 0.0100, top + 0.0038), (s * 0.0100, top - 0.004)], 0.0780, 0.1300, "magazine", part=part, bevel=0.0004)
    for x, yy in ((-0.0026, top + 0.0036), (0.0042, top - 0.0056)):
        turned("round_case", [(0.0780, 0), (0.0780, 0.0070), (0.0794, 0.0072), (0.0796, 0.0062), (0.1180, 0.0056), (0.1215, 0.0043), (0.1300, 0.0043)], "brass", part=part, x=x, y=yy, sides=20)
        turned("round_ball", [(0.1295, 0.0039), (0.1330, 0.0039), (0.1410, 0.0030), (0.1470, 0.0014), (0.1500, 0)], "copper", part=part, x=x, y=yy, sides=20)


def kit():
    """What goes on it alone: its own suppressor and a longer box of twenty."""
    fittings.suppressor("suppressor", 0.8050, 1.0050, B, 0.0215, 0.0062)
    magazine("mag_long", 20)


if __name__ == "__main__":
    hs.run("svd", (receiver, stock, akm.rear_sight, barrel, furniture, magazine, kit), FINISHES)
