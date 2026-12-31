"""The service pistol as its owner sees it: an open-topped slide with the barrel bright inside it,
an alloy frame, chequered grips, a hammer that comes back with the slide and stays there, and a
magazine with the top round showing between its lips.

    python tools/weapons/pistol.py OUT_DIR [--size 2048] [--samples 8] [--no-bake]

Its measures are a full-sized 9 mm's; the origin is the knuckle of the trigger hand on the
grip, the bore `B` above it, where ViewmodelRifle.PISTOL_* expects them. The parts that move:
the slide, the hammer (about `HAMMER`), the trigger, the slide's catch, the magazine, and the
round on top of it.
"""

import math
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import hard_surface as hs
from hard_surface import box, cut, front, joined, mirrored, rod, side, soften, text, turned

B = 0.060  # the bore
TOP = B + 0.0122  # the slide's
LOW = B - 0.0098  # and where it runs on the frame
REAR, FRONT = -0.0500, 0.1480
MUZZLE = 0.1560
BREECH = 0.0330
SIGHT = TOP + 0.0068
HAMMER = (-0.0470, B - 0.0060)
LEAN = 17.0  # how far the grip and what's in it lie back from upright (degrees)
AXIS = (0.0010, B - 0.0100)  # a point on the magazine's middle line, at the top of the grip

FINISHES = {
    # the slide: hard black oxide, gone grey at its corners; the frame's anodised alloy
    "slide": {"colour": (0.030, 0.030, 0.032), "metal": 0.60, "bare": 1.0, "rough": 0.40, "worn": (0.40, 0.39, 0.38), "wear": 1.0, "grain": 0.05},
    "alloy": {"colour": (0.036, 0.036, 0.038), "metal": 0.45, "bare": 1.0, "rough": 0.50, "worn": (0.46, 0.46, 0.46), "wear": 0.9, "grain": 0.12},
    "barrel": {"colour": (0.13, 0.13, 0.13), "metal": 1.0, "bare": 1.0, "rough": 0.28, "worn": (0.52, 0.51, 0.49), "wear": 0.8, "grain": 0.03},
    "steel": {"colour": (0.045, 0.045, 0.046), "metal": 0.65, "bare": 1.0, "rough": 0.42, "worn": (0.42, 0.41, 0.40), "wear": 1.0, "grain": 0.06},
    "grip": {"colour": (0.020, 0.020, 0.021), "metal": 0.0, "bare": 0.0, "rough": 0.60, "worn": (0.060, 0.060, 0.062), "wear": 0.5, "worn_rough": 0.45, "grain": 0.2, "grain_size": 1300.0, "checker": 0.0012},
    "polymer": {"colour": (0.020, 0.020, 0.021), "metal": 0.0, "bare": 0.0, "rough": 0.55, "worn": (0.060, 0.060, 0.062), "wear": 0.6, "worn_rough": 0.42, "grain": 0.25, "grain_size": 1300.0},
    "box": {"colour": (0.050, 0.051, 0.054), "metal": 0.75, "bare": 1.0, "rough": 0.36, "worn": (0.40, 0.39, 0.37), "wear": 1.0, "grain": 0.03},
    "paint": {"colour": (0.40, 0.39, 0.37), "metal": 0.0, "bare": 0.0, "rough": 0.7, "worn": (0.2, 0.2, 0.19), "wear": 0.6, "grain": 0.0, "dirt": 0.3},
    "white": {"colour": (0.80, 0.80, 0.74), "metal": 0.0, "bare": 0.0, "rough": 0.5, "worn": (0.6, 0.6, 0.55), "wear": 0.2, "grain": 0.0, "dirt": 0.2},
    "red": {"colour": (0.55, 0.020, 0.014), "metal": 0.0, "bare": 0.0, "rough": 0.5, "worn": (0.4, 0.03, 0.02), "wear": 0.3, "grain": 0.0, "dirt": 0.3},
    "brass": {"colour": (0.62, 0.41, 0.15), "metal": 1.0, "bare": 1.0, "rough": 0.24, "worn": (0.75, 0.55, 0.25), "wear": 0.4, "grain": 0.0, "dirt": 0.3},
    "copper": {"colour": (0.52, 0.25, 0.13), "metal": 1.0, "bare": 1.0, "rough": 0.26, "worn": (0.7, 0.4, 0.24), "wear": 0.3, "grain": 0.0, "dirt": 0.3},
}


def leaned(along, down):
    """A point in the grip as (f, y): `down` its middle line from AXIS and `along`, square to it, forward."""
    a = math.radians(LEAN)
    return (AXIS[0] + along * math.cos(a) - down * math.sin(a), AXIS[1] - along * math.sin(a) - down * math.cos(a))


def lean_box(name, x, along, down, size, material, **more):
    f, y = leaned(along, down)
    return box(name, (x, f, y), size, material, turn=(-LEAN, 0, 0), **more)


def slide():
    half = 0.0142
    # its section: flat sides leaning in a little to a rounded top
    arc = [(half * math.cos(a) ** 0.62, B + 0.0036 + (TOP - B - 0.0036) * math.sin(a) ** 0.8) for a in (math.radians(90) * i / 9 for i in range(9))]
    across = [(-half, LOW), (half, LOW), *arc, *[(-x, y) for x, y in reversed(arc)]]
    body = front("slide", across, REAR, FRONT, "slide", part="slide")
    soften(body, 0.0007, 2, 40)
    # hollow for the barrel and its spring
    tunnel = turned("tunnel", [(BREECH, 0.0089), (FRONT + 0.01, 0.0089)], "barrel", y=B, sides=40)
    below = box("spring_way", (0, (BREECH + FRONT) / 2 - 0.004, LOW - 0.001), (0.0196, FRONT - BREECH, 0.0140), "slide", bevel=0.0020, steps=3)
    # the open top, from the breech to the ring at the muzzle: its walls cut down in a long curve
    y = B + 0.0012
    gone = side("open_top", [(BREECH, TOP + 0.01), (BREECH, y + 0.0032), (BREECH + 0.0022, y + 0.0010), (BREECH + 0.0050, y), (0.1080, y - 0.0016), (0.1190, y + 0.0004), (0.1255, y + 0.0060), (0.1282, TOP + 0.01)], 0.05, "slide")
    cut(body, tunnel, below, gone)
    # (the front of it is thinner: a step along each side)
    for s in (-1, 1):
        cut(body, side("thinned", [(0.0480, LOW - 0.001), (0.0540, B - 0.0040), (0.1560, B - 0.0040), (0.1560, LOW - 0.001)], 0.0030, "slide", x=s * (half + 0.0004), bevel=0.0008))
        for i in range(11):  # the grooves he pulls it back by
            cut(body, box("groove", (s * (half + 0.0002), -0.0440 + i * 0.0030, B - 0.0006), (0.0016, 0.0014, 0.0150), "slide", turn=(-14, 0, 0)))
    # the slot the hammer comes up through, and the firing pin's block over it
    cut(body, box("hammer_way", (0, REAR, B - 0.0030), (0.0092, 0.0170, 0.0200), "slide", bevel=0.0008))
    soften(body, 0.0004, 1, 38)
    turned("pin_block", [(-0.0445, 0), (-0.0445, 0.0040), (-0.0360, 0.0044), (-0.0360, 0)], "steel", part="slide", y=B, sides=24)
    side("extractor", [(0.0060, B + 0.0008), (0.0060, B + 0.0046), (0.0340, B + 0.0052), (0.0362, B + 0.0030), (0.0340, B + 0.0006)], 0.0024, "steel", part="slide", x=half - 0.0008, bevel=0.0005)
    box("breech_face", (0, BREECH - 0.0008, B - 0.0010), (0.0150, 0.0020, 0.0160), "barrel", part="slide", bevel=0.0004)
    # the safety: a lever on each side of it at the back, its thumb-piece ridged
    for s in (-1, 1):
        turned("safety_hub", [(0.0134, 0), (0.0134, 0.0050), (0.0160, 0.0050), (0.0166, 0.0044), (0.0166, 0)], "steel", part="slide", x=-0.0300, y=B - 0.0010, sides=28, along="x") if s > 0 else None
    hub = hs.made[-1]
    mirrored(hub)
    for s in (-1, 1):
        lever = side("safety", [(-0.0330, B + 0.0020), (-0.0280, B + 0.0028), (-0.0150, B - 0.0010), (-0.0130, B - 0.0048), (-0.0170, B - 0.0060), (-0.0300, B - 0.0052)], 0.0034, "steel", part="slide", x=s * 0.0166, bevel=0.0008, steps=2)
        for i in range(4):
            cut(lever, box("rib", (s * 0.0185, -0.0245 + i * 0.0026, B - 0.0030), (0.0012, 0.0010, 0.0100), "steel", part="slide", turn=(20, 0, 0)))
        rod("red_dot", (s * (half - 0.0005), -0.0208, B + 0.0052), (s * (half + 0.0002), -0.0208, B + 0.0052), 0.0012, "red", part="slide", sides=16)
    # the sights: a notch in a dovetailed block, and a post on the ring in front, a white dot on each side of the one and on the other
    rear = side("rear_sight", [(-0.0400, TOP - 0.0008), (-0.0396, SIGHT - 0.0006), (-0.0386, SIGHT), (-0.0330, SIGHT - 0.0004), (-0.0270, TOP - 0.0008)], 0.0200, "steel", part="slide", bevel=0.0006)
    cut(rear, box("notch", (0, -0.0340, SIGHT), (0.0036, 0.0300, 0.0068), "steel"))
    side("front_sight", [(0.1310, TOP - 0.0008), (0.1325, SIGHT), (0.1360, SIGHT), (0.1430, TOP - 0.0008)], 0.0031, "steel", part="slide", bevel=0.0003, steps=1)
    for x, f, y in ((-0.0052, -0.0398, SIGHT - 0.0031), (0.0052, -0.0398, SIGHT - 0.0031), (0.0, 0.1319, SIGHT - 0.0024)):
        rod("sight_dot", (x, f - 0.0002, y), (x, f + 0.0006, y), 0.00115, "white", part="slide", sides=20)
    text("CAL 9 mm PARABELLUM", (-half - 0.00002, 0.0860, B - 0.0014), 0.0036, -1, part="slide")
    text("M9", (-half - 0.00002, 0.0230, B - 0.0014), 0.0060, -1, part="slide")


def barrel():
    turned("barrel", [(BREECH + 0.0010, 0), (BREECH + 0.0010, 0.0082), (0.0560, 0.0084), (0.0590, 0.0076), (0.1440, 0.0075), (MUZZLE - 0.0008, 0.0075), (MUZZLE, 0.0068), (MUZZLE, 0.0047), (MUZZLE - 0.05, 0.0046), (MUZZLE - 0.05, 0)], "barrel", y=B, sides=44)
    # the block that locks it to the slide, the spring's guide under it and the spring
    box("lock_block", (0, 0.0700, B - 0.0100), (0.0172, 0.0230, 0.0110), "barrel", bevel=0.0010)
    rod("guide", (0, 0.0800, B - 0.0168), (0, FRONT - 0.0010, B - 0.0168), 0.0030, "barrel", chamfer=0.0008)
    for i in range(22):
        turned("coil", [(-0.0006, 0.0034), (-0.0006, 0.0040), (0.0006, 0.0040), (0.0006, 0.0034)], "barrel", y=B - 0.0168, at=0.0840 + i * 0.0028, sides=16)


def frame():
    w = 0.0268
    # the dust cover and the rails the slide rides, one piece with the guard and the grip
    body = side("frame", [
        (-0.0470, LOW - 0.0002), (FRONT - 0.0080, LOW - 0.0002), (FRONT - 0.0080, B - 0.0215), (FRONT - 0.0120, B - 0.0245), (0.0660, B - 0.0262), (0.0600, B - 0.0285),
        (0.0050, B - 0.0285), (-0.0020, B - 0.0330), leaned(0.0250, 0.0400), leaned(0.0262, 0.0620), leaned(0.0240, 0.0880), leaned(0.0250, 0.1010),
        leaned(-0.0250, 0.1010), leaned(-0.0264, 0.0900), leaned(-0.0276, 0.0760), leaned(-0.0282, 0.0620), leaned(-0.0276, 0.0490), leaned(-0.0262, 0.0380), leaned(-0.0250, 0.0300),
        (-0.0388, B - 0.0300), (-0.0410, B - 0.0258), (-0.0450, B - 0.0226), (-0.0510, B - 0.0200), (-0.0580, B - 0.0184), (-0.0600, B - 0.0170), (-0.0585, B - 0.0156), (-0.0520, B - 0.0140),
    ], w, "alloy")
    soften(body, 0.0052, 5, 50)
    # hollow above for the works, and down the grip for the magazine
    cut(body, box("spring_bed", (0, 0.0950, LOW + 0.0010), (0.0180, 0.1100, 0.0230), "alloy", bevel=0.0030, steps=3))
    cut(body, box("works", (0, -0.0140, LOW), (0.0150, 0.0560, 0.0200), "alloy", bevel=0.0015))
    cut(body, box("hammer_bed", (0, -0.0500, LOW - 0.0010), (0.0096, 0.0400, 0.0150), "alloy", bevel=0.0010))
    cut(body, lean_box("well", 0, 0.0, 0.0560, (0.0222, 0.0364, 0.1200), "alloy", bevel=0.0030, steps=3))
    cut(body, lean_box("flare", 0, 0.0, 0.1030, (0.0244, 0.0400, 0.0080), "alloy", bevel=0.0024, steps=3))
    # where his fingers go round the front of the grip, and the back of it: fine grooves up and down
    for i in range(9):
        x = -0.0080 + i * 0.0020
        for along in (0.0262, -0.0272):
            f, y = leaned(along, 0.0660)
            cut(body, box("strap_groove", (x, f, y), (0.0008, 0.0024 if along > 0 else 0.0020, 0.0520), "alloy", turn=(-LEAN, 0, 0)))
    soften(body, 0.0004, 1, 40)
    # the guard, squared at its front for the other hand's finger
    guard = side("guard", [
        (0.0640, B - 0.0265), (0.0600, B - 0.0420), (0.0608, B - 0.0540), (0.0570, B - 0.0590), (0.0500, B - 0.0600), (0.0100, B - 0.0590), (0.0010, B - 0.0540), (-0.0060, B - 0.0440),
        (-0.0010, B - 0.0420), (0.0050, B - 0.0512), (0.0120, B - 0.0552), (0.0480, B - 0.0560), (0.0540, B - 0.0550), (0.0566, B - 0.0500), (0.0555, B - 0.0420), (0.0530, B - 0.0265),
    ], 0.0125, "alloy")
    soften(guard, 0.0017, 3, 30)
    side("trigger", [(0.0230, B - 0.0230), (0.0300, B - 0.0240), (0.0290, B - 0.0330), (0.0262, B - 0.0420), (0.0272, B - 0.0492), (0.0292, B - 0.0530), (0.0268, B - 0.0540), (0.0230, B - 0.0480), (0.0216, B - 0.0400), (0.0226, B - 0.0310)], 0.0076, "steel", part="trigger", bevel=0.0018, steps=3)
    # the grips, chequered, two screws in each
    for s in (-1, 1):
        panel = side("grip", [leaned(0.0205, 0.0300), leaned(0.0222, 0.0450), leaned(0.0232, 0.0640), leaned(0.0208, 0.0960), leaned(-0.0205, 0.0960), leaned(-0.0232, 0.0760), leaned(-0.0240, 0.0560), leaned(-0.0195, 0.0330), leaned(-0.0100, 0.0250), leaned(0.0120, 0.0240)], 0.0052, "grip", x=s * 0.0152, bevel=0.0024, steps=4)
        f, y = leaned(0.0165, 0.0330)
        cut(panel, rod("button_bed", (s * 0.0100, f, y), (s * 0.0250, f, y), 0.0072, "grip", sides=32))
        for down in (0.0420, 0.0860):
            f, y = leaned(-0.0030, down)
            cut(panel, rod("screw_bed", (s * 0.0165, f, y), (s * 0.0200, f, y), 0.0046, "grip", sides=24))
            screw = rod("screw", (s * 0.0150, f, y), (s * 0.0172, f, y), 0.0040, "steel", sides=24, chamfer=0.0006)
            cut(screw, box("slot", (s * 0.0174, f, y), (0.0012, 0.0009, 0.0100), "steel", turn=(35 * s, 0, 0)))
    # the catches: the magazine's button, the takedown lever, pins
    f, y = leaned(0.0165, 0.0330)
    button = rod("mag_button", (-0.0130, f, y), (-0.0172, f, y), 0.0042, "steel", sides=26, chamfer=0.0008)
    for i in range(5):
        cut(button, box("rib", (-0.0174, f - 0.0032 + i * 0.0016, y), (0.0010, 0.0007, 0.0100), "steel"))
    side("takedown", [(0.0420, LOW - 0.0030), (0.0420, LOW - 0.0088), (0.0560, LOW - 0.0100), (0.0650, LOW - 0.0060), (0.0650, LOW - 0.0030)], 0.0030, "steel", x=-0.0142, bevel=0.0008)
    for s in (-1, 1):
        for f, y, r in ((0.0300, B - 0.0225, 0.0022), (-0.0350, B - 0.0215, 0.0020), (0.0480, B - 0.0180, 0.0026)):
            rod("pin", (s * 0.0130, f, y), (s * 0.0139, f, y), r, "steel", sides=20, chamfer=0.0003)
    text("U.S. 9 mm  M9", (-0.01345, 0.0930, B - 0.0180), 0.0042, -1)
    text("SER  1187 604", (-0.01345, 0.0930, B - 0.0228), 0.0030, -1)
    # the bed of the magazine's catch, seen down the empty well
    box("ejector", (-0.0050, 0.0040, LOW + 0.0020), (0.0020, 0.0180, 0.0060), "steel", bevel=0.0004)


def catch():
    """The slide's catch, on the left over the grip: up under his thumb when the slide stays back."""
    lever = side("catch", [(-0.0040, LOW - 0.0014), (0.0060, LOW + 0.0002), (0.0300, LOW - 0.0020), (0.0330, LOW - 0.0050), (0.0300, LOW - 0.0080), (0.0060, LOW - 0.0064), (-0.0060, LOW - 0.0050)], 0.0024, "steel", part="lifter", x=-0.0148, bevel=0.0007)
    pad = box("catch_pad", (-0.0168, 0.0010, LOW - 0.0016), (0.0036, 0.0110, 0.0046), "steel", part="lifter", bevel=0.0010)
    for i in range(4):
        cut(pad, box("rib", (-0.0186, -0.0024 + i * 0.0022, LOW - 0.0016), (0.0012, 0.0009, 0.0080), "steel", part="lifter"))
    joined(lever, pad)


def hammer():
    f, y = HAMMER
    ob = side("hammer", [(f - 0.0040, y - 0.0050), (f + 0.0040, y - 0.0050), (f + 0.0050, y + 0.0060), (f + 0.0026, y + 0.0130), (f - 0.0020, y + 0.0168), (f - 0.0078, y + 0.0172), (f - 0.0112, y + 0.0138), (f - 0.0096, y + 0.0096), (f - 0.0040, y + 0.0060)], 0.0078, "steel", part="bolt", bevel=0.0012, steps=3)
    cut(ob, rod("hammer_hole", (-0.01, f - 0.0050, y + 0.0122), (0.01, f - 0.0050, y + 0.0122), 0.0026, "steel", sides=24))
    for i in range(4):
        cut(ob, box("spur_rib", (0, f - 0.0112 + i * 0.0021, y + 0.0178), (0.0100, 0.0009, 0.0014), "steel", part="bolt", turn=(15, 0, 0)))


def magazine():
    long = 0.1130
    shell = lean_box("tube", 0, 0.0, long / 2 - 0.0060, (0.0206, 0.0338, long), "box", part="magazine", bevel=0.0040, steps=4)
    # (drawn in to its lips at the top, and open there)
    for s in (-1, 1):
        cut(shell, lean_box("drawn_in", s * 0.0128, 0.0, -0.0020, (0.0110, 0.05, 0.0220), "box", part="magazine", bevel=0.0060, steps=4))
    cut(shell, lean_box("mouth", 0, 0.0020, -0.0060, (0.0118, 0.0310, 0.0140), "box", part="magazine", bevel=0.0010))
    for i in range(5):  # the holes he counts his rounds by, up its back
        f, y = leaned(-0.0150, 0.0300 + i * 0.0140)
        cut(shell, rod("hole", (-0.0040 + 0.0080 * (i % 2), f - 0.01, y - 0.003), (-0.0040 + 0.0080 * (i % 2), f + 0.0050, y + 0.0015), 0.0016, "box", sides=14))
    side("seam", [leaned(-0.0168, 0.0180), leaned(-0.0174, 0.0180), leaned(-0.0174, 0.0980), leaned(-0.0168, 0.0980)], 0.0060, "box", part="magazine", bevel=0.0002, steps=1)
    lean_box("floor", 0, 0.0012, long - 0.0050, (0.0240, 0.0410, 0.0075), "polymer", part="magazine", bevel=0.0020, steps=3)
    lean_box("follower", 0, 0.0020, 0.0040, (0.0108, 0.0290, 0.0060), "polymer", part="magazine", bevel=0.0016, steps=3)


def cartridge():
    """The round on top, lying nose up a little between the lips, ready for the slide to strip."""
    at = leaned(-0.0125, -0.0020)
    tilt = math.radians(9)
    for name, outline, of in (
        ("case", [(0, 0), (0, 0.0044), (0.0004, 0.0050), (0.0012, 0.0050), (0.0015, 0.0043), (0.0024, 0.0043), (0.0030, 0.00496), (0.0191, 0.00484), (0.0191, 0.0045)], "brass"),
        ("bullet", [(0.0185, 0.0045), (0.0210, 0.00448), (0.0240, 0.0040), (0.0270, 0.0029), (0.0288, 0.0016), (0.0296, 0)], "copper"),
    ):
        ob = turned(name, outline, of, part="shell", sides=32)
        hs.place(ob, (0, at[0], at[1]), (math.degrees(tilt), 0, 0))


if __name__ == "__main__":
    hs.run("pistol", (slide, barrel, frame, catch, hammer, magazine, cartridge), FINISHES)
