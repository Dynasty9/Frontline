"""What a soldier can hang on the M4 (m4.py) in the barracks, each where it sits on the rifle:
sights, a suppressor and a brake, grips, shorter and longer magazines, an aiming laser.

    python tools/weapons/m4_kit.py OUT_DIR [--size 4096] [--samples 8] [--no-bake]

Each is a part of its own (Loadout.FITTINGS names them), all in one set of pictures. The
holographic sight, the torch and the folded sights came with the rifle and are in its own.
"""

import math
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import fittings
import hard_surface as hs
import m4
from hard_surface import box, cut, front, rod, rounded, side, soften, text, turned
from m4 import TOP, B

SIGHT = TOP + 0.0383  # the line of his eye: the same through every sight (ViewmodelRifle.M4_SIGHT)
UNDER = B - 0.0290  # the lowest face of the rail under the fore-end


def dot():
    """A small tube sight on a riser, a red dot in it."""
    p = "dot"
    f0, f1 = 0.0850, 0.1500
    tube = turned("tube", [(f0, 0.0128), (f0, 0.0156), (f0 + 0.0012, 0.0168), (f0 + 0.0120, 0.0168), (f0 + 0.0128, 0.0158), (f1 - 0.0170, 0.0158), (f1 - 0.0160, 0.0172), (f1 - 0.0012, 0.0172), (f1, 0.0160), (f1, 0.0134)], "sight", part=p, y=SIGHT, sides=52)
    cut(tube, turned("bore", [(f0 - 0.01, 0.0128), (f1 + 0.01, 0.0134)], "sight", part=p, y=SIGHT, sides=52))
    # the block under it, the riser's waist, the clamp on the rail
    side("saddle", [(f0 + 0.0060, SIGHT - 0.0148), (f0 + 0.0060, SIGHT - 0.0200), (f1 - 0.0080, SIGHT - 0.0200), (f1 - 0.0080, SIGHT - 0.0148)], 0.0230, "sight", part=p, bevel=0.0012)
    waist = side("waist", [(f0 + 0.0060, SIGHT - 0.0190), (f0 + 0.0120, TOP + 0.0060), (f0 + 0.0060, TOP - 0.0040), (f1 - 0.0080, TOP - 0.0040), (f1 - 0.0140, TOP + 0.0060), (f1 - 0.0080, SIGHT - 0.0190)], 0.0215, "alloy", part=p, bevel=0.0012)
    cut(waist, box("hollow", (0, (f0 + f1) / 2, TOP + 0.0100), (0.05, 0.0240, 0.0080), "alloy", part=p, bevel=0.0020))
    cut(waist, front("seat", [(-0.0108, TOP - 0.01), (0.0108, TOP - 0.01), (0.0108, TOP + 0.0002), (-0.0108, TOP + 0.0002)], f0 - 0.01, f1 + 0.01, "alloy", part=p))
    for s in (-1, 1):
        box("jaw", (s * 0.0135, (f0 + f1) / 2, TOP - 0.0030), (0.0060, 0.0420, 0.0100), "alloy", part=p, bevel=0.0012)
    fittings.knob(0.0165, 0.0225, 0.1050, TOP - 0.0030, 0.0062, "steel", p)
    # the two turrets, capped, and the battery in the taller one with its marks
    fittings.knob(0.0140, 0.0285, 0.1130, SIGHT, 0.0102, "sight", p, 18)
    turned("turret", [(SIGHT + 0.0140, 0), (SIGHT + 0.0140, 0.0082), (SIGHT + 0.0215, 0.0082), (SIGHT + 0.0228, 0.0070), (SIGHT + 0.0228, 0)], "sight", part=p, x=0, y=0.1130, sides=34, along="y")
    box("turret_slot", (0, 0.1130, SIGHT + 0.0228), (0.0014, 0.0100, 0.0004), "paint", part=p)
    for i in range(16):
        a = math.tau * i / 16
        rod("turret_grip", (0.0082 * math.cos(a), 0.1130 + 0.0082 * math.sin(a), SIGHT + 0.0148), (0.0082 * math.cos(a), 0.1130 + 0.0082 * math.sin(a), SIGHT + 0.0212), 0.0006, "sight", part=p, sides=6)
    text("MICRO", (-0.01615, 0.1160, SIGHT + 0.0010), 0.0044, -1, part=p)


def acog():
    """The four-power prism scope: a big front glass, a cast body, the red light-pipe along its back."""
    p = "acog"
    y = SIGHT
    turned("eyepiece", [(0.0512, 0), (0.0512, 0.0150), (0.0470, 0.0158), (0.0470, 0.0176), (0.0482, 0.0188), (0.0700, 0.0188), (0.0712, 0.0178), (0.0780, 0.0172), (0.0780, 0)], "sight", part=p, y=y, sides=48)
    turned("eye_glass", [(0.0510, 0.0151), (0.0500, 0.0090), (0.0497, 0)], "glass", part=p, y=y, sides=40)
    for i in range(4):
        turned("eye_ring", [(0.0510 + i * 0.0045, 0.0186), (0.0516 + i * 0.0045, 0.0193), (0.0536 + i * 0.0045, 0.0193), (0.0542 + i * 0.0045, 0.0186)], "rubber", part=p, y=y, sides=48)
    body = side("prism", [(0.0750, y - 0.0165), (0.0750, y + 0.0160), (0.0900, y + 0.0200), (0.1300, y + 0.0195), (0.1500, y + 0.0145), (0.1500, y - 0.0150), (0.1300, y - 0.0200), (0.0900, y - 0.0205)], 0.0350, "sight", part=p, bevel=0.0060, steps=4)
    soften(body, 0.0008, 1, 40)
    turned("objective", [(0.1440, 0.0140), (0.1480, 0.0150), (0.1660, 0.0205), (0.1690, 0.0214), (0.1960, 0.0214), (0.1974, 0.0202), (0.1974, 0.0178), (0.1900, 0.0172), (0.1900, 0)], "sight", part=p, y=y, sides=56)
    turned("front_glass", [(0.1912, 0.0174), (0.1920, 0)], "glass", part=p, y=y, sides=48)
    # the light-pipe that lights its reticle by day, held down by its cover
    side("pipe", [(0.0920, y + 0.0190), (0.0920, y + 0.0222), (0.1420, y + 0.0205), (0.1640, y + 0.0228), (0.1640, y + 0.0205), (0.1440, y + 0.0165)], 0.0062, "red", part=p, bevel=0.0018, steps=3)
    for f, up in ((0.0935, 0.0214), (0.1400, 0.0190)):
        box("pipe_clip", (0, f, y + up), (0.0125, 0.0060, 0.0050), "sight", part=p, bevel=0.0010)
    # turret caps, on the top and the right
    fittings.knob(0.0160, 0.0235, 0.1130, y + 0.0010, 0.0084, "sight", p, 14)
    turned("turret", [(y + 0.0150, 0), (y + 0.0150, 0.0072), (y + 0.0248, 0.0072), (y + 0.0256, 0.0062), (y + 0.0256, 0)], "sight", part=p, x=0.0110, y=0.1120, sides=30, along="y")
    # its foot on the rail, thumb-screws on the left
    foot = side("foot", [(0.0830, TOP - 0.0040), (0.0830, TOP + 0.0060), (0.0900, y - 0.0170), (0.1380, y - 0.0170), (0.1440, TOP + 0.0060), (0.1440, TOP - 0.0040)], 0.0240, "alloy", part=p, bevel=0.0012)
    cut(foot, front("seat", [(-0.0108, TOP - 0.01), (0.0108, TOP - 0.01), (0.0108, TOP + 0.0002), (-0.0108, TOP + 0.0002)], 0.07, 0.16, "alloy", part=p))
    for f in (0.0960, 0.1300):
        fittings.knob(-0.0115, -0.0200, f, TOP + 0.0004, 0.0066, "steel", p, 14)
        fittings.slot_screw(0.0122, f, TOP + 0.0004, 0.0040, p)
    text("4x32", (-0.01765, 0.1150, y + 0.0010), 0.0062, -1, part=p)
    text("5.56 NATO", (-0.01765, 0.1150, y - 0.0072), 0.0034, -1, part=p)


def irons_up():
    """The rifle's own open sights stood up: a ring to look through, a post between two ears."""
    p = "irons_up"
    for f in (0.0250, 0.4900):
        box("bus_block", (0, f, TOP + 0.0014), (0.0250, 0.0190, 0.0095), "sight", part=p, bevel=0.0013)
        rod("bus_pin", (-0.0138, f - 0.0045, TOP + 0.0036), (0.0138, f - 0.0045, TOP + 0.0036), 0.0021, "steel", part=p, sides=14, chamfer=0.0005)
        turned("bus_screw", [(-0.0140, 0), (-0.0140, 0.0036), (-0.0118, 0.0036)], "steel", part=p, x=f + 0.0035, y=TOP - 0.0012, sides=16, along="x")
    # behind: a leaf cut away under the ring, two horns round it
    f = 0.0205
    leaf = front("leaf", [(-0.0110, TOP + 0.0020), (0.0110, TOP + 0.0020), (0.0110, SIGHT - 0.0150), (0.0060, SIGHT - 0.0100), (-0.0060, SIGHT - 0.0100), (-0.0110, SIGHT - 0.0150)], f, f + 0.0055, "sight", part=p)
    cut(leaf, box("leaf_hole", (0, f, TOP + 0.0110), (0.0100, 0.03, 0.0080), "sight", part=p, bevel=0.0015))
    soften(leaf, 0.0007, 2, 35)
    ring = turned("ring", [(f + 0.0008, 0.0050), (f + 0.0002, 0.0078), (f + 0.0010, 0.0086), (f + 0.0038, 0.0086), (f + 0.0046, 0.0078), (f + 0.0036, 0.0050)], "sight", part=p, y=SIGHT, sides=40)
    cut(ring, turned("ring_hole", [(f - 0.02, 0.0052), (f + 0.02, 0.0052)], "sight", part=p, y=SIGHT, sides=40))
    front("ring_foot", [(-0.0030, SIGHT - 0.0125), (0.0030, SIGHT - 0.0125), (0.0022, SIGHT - 0.0070), (-0.0022, SIGHT - 0.0070)], f + 0.0008, f + 0.0040, "sight", part=p)
    for s in (-1, 1):
        side("horn", [(f - 0.0010, TOP + 0.0030), (f + 0.0085, TOP + 0.0030), (f + 0.0068, SIGHT + 0.0020), (f + 0.0040, SIGHT + 0.0055), (f + 0.0010, SIGHT + 0.0055), (f - 0.0010, SIGHT + 0.0020)], 0.0026, "sight", part=p, x=s * 0.0122, bevel=0.0007)
    fittings.knob(0.0132, 0.0190, f + 0.0030, SIGHT - 0.0140, 0.0052, "sight", p, 12)
    # in front: the post, its ears curving in over it
    f = 0.4860
    front("post_base", [(-0.0125, TOP + 0.0030), (0.0125, TOP + 0.0030), (0.0120, TOP + 0.0130), (0.0050, TOP + 0.0180), (-0.0050, TOP + 0.0180), (-0.0120, TOP + 0.0130)], f, f + 0.0075, "sight", part=p, bevel=0.0008)
    rod("post", (0, f + 0.0036, TOP + 0.0160), (0, f + 0.0036, SIGHT), 0.0011, "steel", part=p, sides=14, chamfer=0.0002)
    rod("post_foot", (0, f + 0.0036, TOP + 0.0160), (0, f + 0.0036, SIGHT - 0.0110), 0.0030, "steel", part=p, sides=16, chamfer=0.0005)
    for s in (-1, 1):
        front("ear", [(s * 0.0125, TOP + 0.0100), (s * 0.0125, SIGHT - 0.0040), (s * 0.0104, SIGHT + 0.0060), (s * 0.0080, SIGHT + 0.0085), (s * 0.0068, SIGHT + 0.0072), (s * 0.0086, SIGHT + 0.0040), (s * 0.0099, SIGHT - 0.0050), (s * 0.0099, TOP + 0.0100)], f, f + 0.0075, "sight", part=p, bevel=0.0006)


def muzzles():
    fittings.suppressor("suppressor", 0.5600, 0.7280, B, 0.0190, 0.0042)
    # the brake: three pairs of ports that throw the gas out sideways
    p = "brake"
    brake = turned("brake", [(0.5600, 0.0076), (0.5600, 0.0122), (0.5612, 0.0132), (0.6370, 0.0132), (0.6384, 0.0120), (0.6384, 0.0050), (0.6300, 0.0036), (0.5900, 0.0036), (0.5900, 0)], "steel", part=p, y=B, sides=44)
    for i in range(3):
        f = 0.5920 + i * 0.0150
        cut(brake, side("port", rounded(f - 0.0045, B - 0.0062, f + 0.0045, B + 0.0062, 0.0030), 0.05, "steel", part=p))
    for x in (-0.0050, 0.0, 0.0050):
        cut(brake, rod("vent", (x, 0.6270, B + 0.002), (x, 0.6270, B + 0.02), 0.0011, "steel", part=p, sides=14))
    for s in (-1, 1):
        cut(brake, box("flat", (s * 0.0142, 0.5700, B), (0.0040, 0.0110, 0.03), "steel", part=p))
    soften(brake, 0.0005, 2, 35)


def grips():
    fittings.upright_grip("upright", 0.3500, UNDER, 0.0700)
    fittings.angled_grip("angled", 0.2560, UNDER)


def magazines():
    m4.magazine("mag_short", 0.1300)
    m4.magazine("mag_long", 0.2350)


def laser():
    fittings.laser("laser", 0.3780, TOP)


if __name__ == "__main__":
    hs.run("m4_kit", (dot, acog, irons_up, muzzles, grips, magazines, laser), {**m4.FINISHES, **fittings.FINISHES})
