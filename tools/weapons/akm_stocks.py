"""The other stocks for the AKM (akm.py): one of bent steel that folds, for getting in and out of
things, and a later rifle's of black polymer with a cheekpiece and a rubber butt.

    python tools/weapons/akm_stocks.py OUT_DIR [--size 2048] [--samples 8] [--no-bake]
"""

import math
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import akm
import fittings
import hard_surface as hs
from akm import B
from hard_surface import box, cut, mirrored, rod, rounded, side, soften, turned


def folding(p="stock_light"):
    """Two pressed steel arms from a hinge to a shoulder piece, a triangle with nothing in it."""
    hinge = side("hinge", [(-0.0690, B + 0.0020), (-0.0690, B - 0.0480), (-0.0930, B - 0.0480), (-0.0990, B - 0.0420), (-0.0990, B - 0.0100), (-0.0930, B - 0.0020)], 0.0320, "steel", part=p, bevel=0.0024, steps=3)
    cut(hinge, box("hinge_slot", (0, -0.0960, B - 0.0250), (0.0120, 0.0220, 0.0600), "steel", part=p, bevel=0.0010))
    rod("hinge_pin", (0.0110, -0.0905, B + 0.0005), (0.0110, -0.0905, B - 0.0500), 0.0048, "steel", part=p, sides=24, chamfer=0.0010)
    turned("latch", [(-0.0160, 0), (-0.0160, 0.0060), (-0.0186, 0.0060), (-0.0194, 0.0050), (-0.0194, 0)], "steel", part=p, x=-0.0830, y=B - 0.0120, sides=26, along="x")
    # the arms: channels pressed from sheet, a groove down each side
    upper = [(-0.0920, B - 0.0040), (-0.0920, B - 0.0170), (-0.2900, B - 0.0250), (-0.3020, B - 0.0250), (-0.3020, B - 0.0120)]
    lower = [(-0.0920, B - 0.0330), (-0.0920, B - 0.0470), (-0.2900, B - 0.1180), (-0.3020, B - 0.1180), (-0.3020, B - 0.1050), (-0.2940, B - 0.1040)]
    for name, outline, a, b in (("upper_arm", upper, (-0.1120, B - 0.0112), (-0.2800, B - 0.0184)), ("lower_arm", lower, (-0.1120, B - 0.0470), (-0.2800, B - 0.1068))):
        arm = side(name, outline, 0.0165, "steel", part=p, bevel=0.0030, steps=3)
        for s in (-1, 1):
            cut(arm, rod("groove", (s * 0.0094, a[0], a[1]), (s * 0.0094, b[0], b[1]), 0.0030, "steel", part=p, sides=16, chamfer=0.0016))
        soften(arm, 0.0006, 2, 38)
    # the shoulder piece: a bent plate, its edges turned in, ribbed where it bears
    plate = side("butt", [(-0.2960, B - 0.0090), (-0.3040, B - 0.0060), (-0.3075, B - 0.0300), (-0.3070, B - 0.1000), (-0.3030, B - 0.1230), (-0.2950, B - 0.1230), (-0.2990, B - 0.0990), (-0.2995, B - 0.0310)], 0.0330, "steel", part=p, bevel=0.0016)
    cut(plate, box("butt_hole", (0, -0.3030, B - 0.0650), (0.0120, 0.03, 0.0400), "steel", part=p, bevel=0.0050, steps=4))
    soften(plate, 0.0005, 2, 38)
    for y in (B - 0.0180, B - 0.0250, B - 0.0320, B - 0.0970, B - 0.1040, B - 0.1110):
        box("butt_rib", (0, -0.3070, y), (0.0260, 0.0020, 0.0026), "steel", part=p, bevel=0.0008)


def polymer(p="stock_heavy"):
    """Black polymer over a steel spine: a straight comb, a raised cheekpiece, a thick rubber butt."""
    body = side("stock", [(-0.0680, B + 0.0010), (-0.0680, B - 0.0470), (-0.1000, B - 0.0520), (-0.1500, B - 0.0620), (-0.2960, B - 0.1120), (-0.3000, B - 0.1080), (-0.3000, B - 0.0040), (-0.2960, B - 0.0010), (-0.0920, B - 0.0010)], 0.0400, "polymer", part=p, bevel=0.0095, steps=5)
    cut(body, side("window", [(-0.1900, B - 0.0420), (-0.2720, B - 0.0420), (-0.2760, B - 0.0460), (-0.2760, B - 0.0820), (-0.2700, B - 0.0850), (-0.1880, B - 0.0570)], 0.08, "polymer", part=p, bevel=0.0030))
    # its flanks pressed in, with the ribs left standing
    for s in (-1, 1):
        for i in range(4):
            f = -0.1080 - i * 0.0170
            cut(body, side("panel", [(f, B - 0.0160), (f - 0.0110, B - 0.0160), (f - 0.0110, B - 0.0430 - i * 0.0026), (f, B - 0.0400 - i * 0.0026)], 0.0030, "polymer", part=p, x=s * 0.0200, bevel=0.0010))
    soften(body, 0.0009, 2, 38)
    side("cheek", [(-0.1380, B - 0.0040), (-0.1460, B + 0.0120), (-0.1560, B + 0.0155), (-0.2640, B + 0.0155), (-0.2740, B + 0.0120), (-0.2800, B - 0.0040)], 0.0360, "rubber", part=p, bevel=0.0080, steps=5)
    fittings.knob(0.0190, 0.0262, -0.2090, B - 0.0180, 0.0092, "steel", p, 20)
    fittings.slot_screw(-0.0198, -0.2090, B - 0.0180, 0.0042, p, False)
    side("pad", [(-0.2980, B + 0.0000), (-0.3120, B - 0.0060), (-0.3170, B - 0.0500), (-0.3150, B - 0.1080), (-0.3080, B - 0.1160), (-0.2970, B - 0.1130)], 0.0395, "rubber", part=p, bevel=0.0060, steps=4)
    for i in range(8):
        y = B - 0.0210 - i * 0.0108
        back = -0.3120 - 0.0050 * min(1.0, (B - 0.0060 - y) / 0.0440) + 0.0020 * max(0.0, (B - 0.0500 - y) / 0.0580)
        box("pad_rib", (0, back + 0.0003, y), (0.0280, 0.0026, 0.0046), "rubber", part=p, bevel=0.0011)
    for s in (-1, 1):
        fittings.slot_screw(s * 0.0194, -0.0800, B - 0.0160, 0.0034, p, s > 0)
    cup = turned("sling_cup", [(0.0188, 0), (0.0188, 0.0072), (0.0208, 0.0072), (0.0212, 0.0066), (0.0212, 0.0050), (0.0186, 0.0046), (0.0186, 0)], "steel", part=p, x=-0.2860, y=B - 0.0240, sides=26, along="x")
    mirrored(cup)


if __name__ == "__main__":
    hs.run("akm_stocks", (folding, polymer), {**akm.FINISHES, **fittings.FINISHES})
