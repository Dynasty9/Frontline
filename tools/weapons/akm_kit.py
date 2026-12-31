"""What a soldier can hang on the AKM (akm.py) in the barracks, each where it sits on the rifle:
a red-dot and a scope on the rail at its left side, a suppressor and a brake that go on over the
old one, a grip and a torch strapped to it, a laser, a short magazine and a machine gun's long one.

    python tools/weapons/akm_kit.py OUT_DIR [--size 4096] [--samples 8] [--no-bake]

Each is a part of its own (Loadout.FITTINGS names them), all in one set of pictures.
"""

import math
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import akm
import fittings
import hard_surface as hs
from akm import B
from hard_surface import box, cut, front, rod, rounded, side, soften, text, turned

DOT = B + 0.0660  # the line of his eye through the red dot (ViewmodelRifle.AKM_DOT)
SCOPE = B + 0.0760  # and through the scope
UNDER = B - 0.0310  # the bottom of the wooden handguard


def side_mount(part, f0, f1, top):
    """The arm every sight for this rifle hangs on: clamped to the rail on the receiver's left,
    up past the dust cover and in over the top of it."""
    outline = [(-0.0200, B - 0.0300), (-0.0275, B - 0.0300), (-0.0275, B + 0.0120), (-0.0225, top - 0.0100), (-0.0120, top), (0.0120, top), (0.0120, top - 0.0060), (-0.0095, top - 0.0060), (-0.0190, top - 0.0130), (-0.0232, B + 0.0100), (-0.0232, B - 0.0100), (-0.0200, B - 0.0130)]
    arm = front("arm", outline, f0, f1, "alloy", part=part, bevel=0.0010)
    # windows cut in it to lighten it
    mid = (f0 + f1) / 2
    w = (f1 - f0) * 0.30
    cut(arm, box("lightening", (-0.0250, mid, B + 0.0130), (0.02, w * 2, 0.0170), "alloy", part=part, bevel=0.0040, steps=3))
    # the lever that locks it, and its pivot
    side("lever", [(f0 + 0.0080, B - 0.0200), (f0 + 0.0060, B - 0.0265), (f0 + 0.0140, B - 0.0300), (f1 - 0.0120, B - 0.0265), (f1 - 0.0060, B - 0.0225), (f1 - 0.0120, B - 0.0195)], 0.0034, "steel", part=part, x=-0.0296, bevel=0.0010)
    fittings.knob(-0.0270, -0.0330, f0 + 0.0140, B - 0.0245, 0.0052, "steel", part, 10)


def kobra():
    """An open red-dot: a box with a hooded window at its front, that he looks through."""
    p = "kobra"
    side_mount(p, -0.0180, 0.0420, B + 0.0370)
    f0, f1 = -0.0200, 0.0880
    y0 = B + 0.0365
    box("base", (0, (f0 + f1) / 2, y0 + 0.0060), (0.0330, f1 - f0, 0.0120), "sight", part=p, bevel=0.0024, steps=3)
    side("works", [(f0 + 0.0040, y0 + 0.0100), (f0 + 0.0080, y0 + 0.0165), (0.0260, y0 + 0.0165), (0.0420, y0 + 0.0110)], 0.0290, "sight", part=p, bevel=0.0018)
    hood = front("hood", rounded(-0.0205, y0 + 0.0080, 0.0205, DOT + 0.0190, 0.0070), 0.0500, 0.0840, "sight", part=p)
    cut(hood, front("window", rounded(-0.0176, DOT - 0.0135, 0.0176, DOT + 0.0162, 0.0052), 0.03, 0.10, "sight", part=p))
    cut(hood, side("slope", [(0.0440, DOT + 0.03), (0.0480, DOT - 0.0100), (0.0640, DOT + 0.0200), (0.0640, DOT + 0.03)], 0.08, "sight", part=p))
    soften(hood, 0.0009, 3, 32)
    frame = front("frame", rounded(-0.0178, DOT - 0.0137, 0.0178, DOT + 0.0164, 0.0053), 0.0650, 0.0685, "rubber", part=p)
    cut(frame, front("frame_hole", rounded(-0.0164, DOT - 0.0123, 0.0164, DOT + 0.0150, 0.0042), 0.05, 0.08, "rubber", part=p))
    fittings.knob(0.0160, 0.0235, 0.0060, y0 + 0.0085, 0.0088, "sight", p, 14)
    fittings.knob(-0.0160, -0.0225, 0.0100, y0 + 0.0085, 0.0070, "sight", p, 14)
    for f in (-0.0080, 0.0040):
        turned("button", [(y0 + 0.0150, 0), (y0 + 0.0150, 0.0038), (y0 + 0.0182, 0.0036), (y0 + 0.0186, 0.0028), (y0 + 0.0186, 0)], "rubber", part=p, x=0.0, y=f, sides=24, along="y")
    for s in (-1, 1):
        for f in (0.0555, 0.0785):
            fittings.slot_screw(0.0204, f, DOT - 0.0170, 0.0024, p, s > 0)
    text("1P63", (-0.01665, 0.0450, y0 + 0.0060), 0.0046, -1, part=p)


def scope():
    """The marksman's four-power scope, a rubber cup at its eye end."""
    p = "scope"
    y = SCOPE
    side_mount(p, -0.0160, 0.0500, y - 0.0150)
    turned("cup", [(-0.0410, 0), (-0.0410, 0.0150), (-0.0640, 0.0150), (-0.0640, 0.0205), (-0.0625, 0.0222), (-0.0560, 0.0214), (-0.0500, 0.0222), (-0.0440, 0.0212), (-0.0380, 0.0204), (-0.0300, 0.0196), (-0.0300, 0)], "rubber", part=p, y=y, sides=48)
    turned("eye_glass", [(-0.0420, 0.0152), (-0.0426, 0)], "glass", part=p, y=y, sides=40)
    turned("tube", [(-0.0320, 0), (-0.0320, 0.0178), (-0.0300, 0.0186), (-0.0160, 0.0186), (-0.0140, 0.0160), (-0.0060, 0.0150), (0.1080, 0.0150), (0.1220, 0.0190), (0.1240, 0.0200), (0.1720, 0.0200), (0.1734, 0.0190), (0.1734, 0.0172), (0.1680, 0.0166), (0.1680, 0)], "sight", part=p, y=y, sides=52)
    turned("front_glass", [(0.1690, 0.0167), (0.1698, 0)], "glass", part=p, y=y, sides=44)
    for f in (0.0120, 0.0960):
        turned("tube_ring", [(f - 0.0040, 0.0148), (f - 0.0040, 0.0166), (f - 0.0032, 0.0172), (f + 0.0032, 0.0172), (f + 0.0040, 0.0166), (f + 0.0040, 0.0148)], "alloy", part=p, y=y, sides=44)
    # the turret housing, range on the top drum and windage on the right
    box("housing", (0, 0.0560, y), (0.0340, 0.0360, 0.0340), "sight", part=p, bevel=0.0060, steps=4)
    turned("range_drum", [(y + 0.0150, 0), (y + 0.0150, 0.0125), (y + 0.0190, 0.0125), (y + 0.0200, 0.0110), (y + 0.0280, 0.0110), (y + 0.0292, 0.0098), (y + 0.0292, 0)], "alloy", part=p, x=0, y=0.0560, sides=38, along="y")
    for i in range(12):
        a = math.tau * i / 12
        box("range_mark", (0.0126 * math.cos(a), 0.0560 + 0.0126 * math.sin(a), y + 0.0170), (0.0006, 0.0008, 0.0028), "paint", part=p, turn=(0, 0, math.degrees(a)))
    fittings.knob(0.0160, 0.0270, 0.0560, y, 0.0106, "alloy", p, 16)
    turned("lamp", [(-0.0040, 0), (-0.0040, 0.0060), (0.0010, 0.0068), (0.0300, 0.0068), (0.0310, 0.0058), (0.0310, 0)], "sight", part=p, x=-0.0185, y=y - 0.0085, sides=28)
    text("4x24", (-0.01705, 0.0580, y + 0.0010), 0.0058, -1, part=p)


def muzzles():
    fittings.suppressor("suppressor", 0.6050, 0.7850, B, 0.0205, 0.0060)
    # the later rifle's brake: a long chamber with a window in each side, a flat crown, gas holes up and right
    p = "brake"
    brake = turned("brake", [(0.6020, 0.0084), (0.6020, 0.0126), (0.6032, 0.0136), (0.6240, 0.0136), (0.6250, 0.0128), (0.6870, 0.0128), (0.6884, 0.0118), (0.6884, 0.0066), (0.6860, 0.0052), (0.6560, 0.0052), (0.6560, 0)], "steel", part=p, y=B, sides=44)
    cut(brake, side("windows", rounded(0.6600, B - 0.0066, 0.6760, B + 0.0066, 0.0030), 0.05, "steel", part=p))
    for f, x in ((0.6330, 0.0), (0.6400, 0.0040), (0.6470, 0.0075)):
        cut(brake, rod("vent", (x, f, B + 0.006), (x * 1.5, f, B + 0.02), 0.0015, "steel", part=p, sides=16))
    cut(brake, box("spanner", (0, 0.6120, B - 0.0142), (0.03, 0.0100, 0.0040), "steel", part=p))
    soften(brake, 0.0005, 2, 35)


def strapped():
    """A length of rail on two straps round the wood, for the grips to clamp to."""
    for part, build in (("upright", lambda p: fittings.upright_grip(p, 0.3180, UNDER - 0.0070, 0.0660)), ("angled", lambda p: fittings.angled_grip(p, 0.2400, UNDER - 0.0070))):
        for f in (0.2480, 0.3480):
            strap = front("strap", rounded(-0.0256, B - 0.0330, 0.0256, B + 0.0130, 0.0100), f - 0.0050, f + 0.0050, "steel", part=part)
            cut(strap, front("strap_hole", rounded(-0.0242, B - 0.0316, 0.0242, B + 0.0116, 0.0092), f - 0.02, f + 0.02, "steel", part=part))
            soften(strap, 0.0003, 1, 40)
            fittings.slot_screw(0.0252, f, B + 0.0050, 0.0030, part)
        box("strap_rail", (0, 0.2980, UNDER - 0.0030), (0.0212, 0.1280, 0.0070), "alloy", part=part, bevel=0.0012)
        build(part)


def lights():
    """The torch and the laser, on a collar round the barrel ahead of the wood."""
    for part in ("torch", "laser"):
        f = 0.4850
        collar = front("collar", rounded(-0.0150, B - 0.0135, 0.0150, B + 0.0135, 0.0050), f - 0.0150, f + 0.0150, "alloy", part=part, bevel=0.0012)
        cut(collar, turned("collar_hole", [(0.44, 0.0082), (0.53, 0.0082)], "alloy", part=part, y=B, sides=28))
        fittings.slot_screw(-0.0148, f, B + 0.0040, 0.0034, part, False)
    fittings.torch("torch", 0.0320, B, 0.4530, (0.0185, B))
    # (the laser under the barrel, out of the way of the open sights)
    laser = len(hs.made)
    fittings.laser("laser", 0.4340, 0.0)
    for ob in hs.made[laser:]:
        for v in ob.data.vertices:
            v.co.x, v.co.z = -v.co.x, B - 0.0170 - v.co.z


def magazines():
    akm.magazine("mag_short", 20)
    akm.magazine("mag_long", 40)


if __name__ == "__main__":
    hs.run("akm_kit", (kobra, scope, muzzles, strapped, lights, magazines), {**akm.FINISHES, **fittings.FINISHES})
