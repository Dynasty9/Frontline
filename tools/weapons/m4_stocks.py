"""The other stocks for the M4 (m4.py), on the same tube: a marksman's, with a cheekpiece and a
butt that wind out, and a skeleton of one that weighs next to nothing.

    python tools/weapons/m4_stocks.py OUT_DIR [--size 2048] [--samples 8] [--no-bake]

The M110 (m110.py) has the marksman's as its own.
"""

import math
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import fittings
import hard_surface as hs
import m4
from hard_surface import box, cut, mirrored, rod, rounded, side, soften, text, turned
from m4 import B


def marksman(p="stock_heavy", shell="polymer"):
    """A heavy one: a square-shouldered body, a cheekpiece on two posts, a thick butt on a screw."""
    body = side("stock", [(-0.0560, B + 0.0190), (-0.2050, B + 0.0190), (-0.2080, B + 0.0160), (-0.2100, B - 0.0960), (-0.2060, B - 0.1010), (-0.1660, B - 0.1010), (-0.1600, B - 0.0960), (-0.1380, B - 0.0520), (-0.1180, B - 0.0360), (-0.0600, B - 0.0300), (-0.0540, B - 0.0240)], 0.0400, shell, part=p, bevel=0.0065, steps=4)
    window = side("window", [(-0.1480, B - 0.0340), (-0.1900, B - 0.0340), (-0.1920, B - 0.0800), (-0.1740, B - 0.0830), (-0.1500, B - 0.0480)], 0.08, shell, part=p)
    cut(body, turned("tube_bore", [(-0.04, 0.0152), (-0.195, 0.0152)], shell, part=p, y=B, sides=32), window)
    # grooves milled along its flanks, and the ribs between them
    for s in (-1, 1):
        for i in range(3):
            y = B + 0.0080 - i * 0.0105
            cut(body, rod("flute", (s * 0.0208, -0.0760, y), (s * 0.0208, -0.1300, y), 0.0028, shell, part=p, sides=14, chamfer=0.0015))
    soften(body, 0.0009, 2, 38)
    # the cheekpiece: a saddle over the top, standing a little proud on its posts
    cheek = side("cheek", [(-0.0720, B + 0.0230), (-0.0760, B + 0.0330), (-0.0840, B + 0.0365), (-0.1860, B + 0.0365), (-0.1930, B + 0.0330), (-0.1960, B + 0.0230)], 0.0370, "rubber", part=p, bevel=0.0085, steps=5)
    soften(cheek, 0.0006, 1, 40)
    for f in (-0.0980, -0.1700):
        rod("cheek_post", (0, f, B + 0.0120), (0, f, B + 0.0260), 0.0046, "steel", part=p, sides=20)
    # the wheels that wind them out, knurled, on the right; their lock screws on the left
    for f, y in ((-0.1340, B + 0.0040), (-0.1990, B - 0.0560)):
        fittings.knob(0.0190, 0.0262, f, y, 0.0098, "steel", p, 22)
        fittings.slot_screw(-0.0198, f, y, 0.0042, p, False)
    # the butt: a plate on two rods, its rubber ribbed across
    for y in (B - 0.0060, B - 0.0780):
        rod("butt_rod", (0, -0.2040, y), (0, -0.2200, y), 0.0050, "steel", part=p, sides=20)
    side("butt_plate", [(-0.2150, B + 0.0170), (-0.2200, B + 0.0190), (-0.2260, B - 0.1000), (-0.2190, B - 0.1030), (-0.2150, B - 0.0990)], 0.0390, "alloy", part=p, bevel=0.0016)
    side("pad", [(-0.2190, B + 0.0185), (-0.2330, B + 0.0120), (-0.2375, B - 0.0300), (-0.2390, B - 0.0950), (-0.2330, B - 0.1030), (-0.2245, B - 0.1000)], 0.0385, "rubber", part=p, bevel=0.0060, steps=4)
    for i in range(9):
        y = B - 0.0080 - i * 0.0098
        back = -0.2330 - 0.0045 * min(1.0, (B + 0.0120 - y) / 0.0420) - 0.0015 * max(0.0, (B - 0.0300 - y) / 0.0650)
        box("pad_rib", (0, back + 0.0003, y), (0.0270, 0.0026, 0.0044), "rubber", part=p, bevel=0.0011)
    # the short rail under its toe, for a rest
    box("toe_rail", (0, -0.1860, B - 0.1030), (0.0210, 0.0330, 0.0060), "alloy", part=p, bevel=0.0010)
    for i in range(3):
        cut(hs.made[-1], box("toe_slot", (0, -0.1760 - i * 0.0100, B - 0.1060), (0.05, 0.0052, 0.0050), "alloy", part=p))
    for s in (-1, 1):  # where a sling's swivel snaps in
        cup = turned("sling_cup", [(0.0188, 0), (0.0188, 0.0072), (0.0206, 0.0072), (0.0210, 0.0066), (0.0210, 0.0050), (0.0186, 0.0046), (0.0186, 0)], "steel", part=p, x=-0.1950, y=B - 0.0180, sides=26, along="x")
        if s < 0:
            mirrored(cup)


def skeleton(p="stock_light"):
    """A light one: a collar on the tube, one raked strut to a thin butt, nothing else."""
    collar = side("collar", [(-0.0860, B + 0.0185), (-0.1960, B + 0.0185), (-0.1990, B + 0.0150), (-0.1990, B - 0.0230), (-0.1940, B - 0.0275), (-0.0920, B - 0.0275), (-0.0860, B - 0.0220)], 0.0345, "polymer", part=p, bevel=0.0060, steps=4)
    cut(collar, turned("tube_bore", [(-0.05, 0.0152), (-0.1900, 0.0152)], "polymer", part=p, y=B, sides=32))
    # windows through the collar's walls, where the tube shows
    for i in range(3):
        f = -0.1100 - i * 0.0270
        cut(collar, side("gill", [(f, B + 0.0070), (f - 0.0150, B + 0.0070), (f - 0.0190, B - 0.0070), (f - 0.0040, B - 0.0070)], 0.08, "polymer", part=p, bevel=0.0018))
    soften(collar, 0.0008, 2, 38)
    strut = side("strut", [(-0.1120, B - 0.0250), (-0.1320, B - 0.0250), (-0.2030, B - 0.0930), (-0.2030, B - 0.1120), (-0.1960, B - 0.1120)], 0.0200, "polymer", part=p, bevel=0.0038, steps=3)
    for s in (-1, 1):
        cut(strut, side("web", [(-0.1330, B - 0.0330), (-0.1400, B - 0.0360), (-0.1950, B - 0.0910), (-0.1950, B - 0.0990)], 0.0060, "polymer", part=p, x=s * 0.0105, bevel=0.0012))
    soften(strut, 0.0006, 2, 38)
    side("back", [(-0.1920, B + 0.0170), (-0.2030, B + 0.0170), (-0.2090, B - 0.1080), (-0.2050, B - 0.1130), (-0.1970, B - 0.1110)], 0.0250, "polymer", part=p, bevel=0.0035, steps=3)
    side("pad", [(-0.2010, B + 0.0180), (-0.2090, B + 0.0150), (-0.2150, B - 0.1060), (-0.2090, B - 0.1140), (-0.2050, B - 0.1120)], 0.0310, "rubber", part=p, bevel=0.0034, steps=3)
    for i in range(10):
        y = B + 0.0020 - i * 0.0110
        box("pad_rib", (0, -0.2102 - 0.00052 * i, y), (0.0220, 0.0026, 0.0050), "rubber", part=p, bevel=0.0011)
    side("lever", [(-0.0980, B - 0.0260), (-0.1180, B - 0.0300), (-0.1220, B - 0.0370), (-0.1160, B - 0.0380), (-0.0980, B - 0.0320)], 0.0130, "polymer", part=p, bevel=0.0013)


if __name__ == "__main__":
    hs.run("m4_stocks", (marksman, skeleton), {**m4.FINISHES, **fittings.FINISHES})
