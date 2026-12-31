"""The hand grenades as the man about to throw one sees them: the Coalition's smooth round one with
its yellow lettering, and the Rebels' cast iron one, ribbed like a lemon's skin. Each in three parts:
the body with its fuze, the lever that flies off, and the pin with its ring.

    python tools/weapons/grenades.py OUT_DIR NAME [--size 2048] [--samples 8] [--no-bake]

NAME is `m67` or `f1`. The origin is the middle of the body, the fuze straight up, the lever down the
side toward him (-f) and the ring out to his left, where his other hand comes for it.
"""

import math
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import hard_surface as hs  # (brings in bpy, which the next two come with)
from hard_surface import bmesh, box, cut, rod, side, text, turned
from mathutils import Matrix, Vector

ROUND = 0.0320  # the smooth one's radius
TIPPED = 45.0  # how far the ring leans back from facing him

FINISHES = {
    "olive": {"colour": (0.070, 0.078, 0.036), "metal": 0.0, "bare": 0.9, "rough": 0.50, "worn": (0.30, 0.29, 0.27), "wear": 0.8, "grain": 0.10},
    "iron": {"colour": (0.040, 0.050, 0.026), "metal": 0.0, "bare": 0.8, "rough": 0.60, "worn": (0.24, 0.23, 0.21), "wear": 1.0, "grain": 0.45, "grain_size": 900.0},
    "zinc": {"colour": (0.20, 0.20, 0.19), "metal": 0.8, "bare": 1.0, "rough": 0.46, "worn": (0.50, 0.49, 0.47), "wear": 0.9, "grain": 0.10},
    "lever": {"colour": (0.080, 0.088, 0.044), "metal": 0.0, "bare": 1.0, "rough": 0.46, "worn": (0.42, 0.41, 0.39), "wear": 1.0, "grain": 0.05},
    "steel": {"colour": (0.36, 0.35, 0.33), "metal": 1.0, "bare": 1.0, "rough": 0.32, "worn": (0.60, 0.58, 0.55), "wear": 0.8, "grain": 0.04},
    "yellow": {"colour": (0.62, 0.40, 0.030), "metal": 0.0, "bare": 0.0, "rough": 0.55, "worn": (0.30, 0.22, 0.05), "wear": 0.25, "grain": 0.0, "dirt": 0.3},
    "white": {"colour": (0.50, 0.49, 0.44), "metal": 0.0, "bare": 0.0, "rough": 0.6, "worn": (0.2, 0.2, 0.18), "wear": 0.6, "grain": 0.0, "dirt": 0.3},
}


def strip(name, path, thick, width, material, part):
    """A strip of sheet steel bent along `path`, (f, y) points down its outer face."""
    inner = []
    for i, (f, y) in enumerate(path):
        a, b = path[max(i - 1, 0)], path[min(i + 1, len(path) - 1)]
        d = Vector((b[0] - a[0], b[1] - a[1])).normalized()
        inner.append((f - d.y * thick, y + d.x * thick))
    return side(name, list(path) + inner[::-1], width, material, part=part, bevel=0.0003, steps=1)


def bent(points, steps=6):
    """A smooth line through a few points."""
    out = []
    for i in range(len(points) - 1):
        p = [Vector(points[max(0, min(len(points) - 1, i + k))]) for k in (-1, 0, 1, 2)]
        for s in range(steps):
            t = s / steps
            q = 0.5 * ((2 * p[1]) + (p[2] - p[0]) * t + (2 * p[0] - 5 * p[1] + 4 * p[2] - p[3]) * t * t + (3 * p[1] - p[0] - 3 * p[2] + p[3]) * t**3)
            out.append((q.x, q.y))
    return [*out, tuple(points[-1])]


def pin(y, f, half, radius=0.0145, lean=32.0):
    """The split pin through the fuze and the ring on the end of it, hanging out to his left."""
    rod("pin", (half + 0.0035, f, y), (-half - 0.0030, f, y), 0.00125, "steel", part="pin", sides=14, chamfer=0.0004)
    # (its two legs, opened so it can't work out by itself)
    rod("leg", (half + 0.0030, f, y), (half + 0.0085, f + 0.0035, y - 0.0022), 0.0009, "steel", part="pin", sides=10, chamfer=0.0003)
    rod("leg", (half + 0.0030, f, y), (half + 0.0080, f - 0.0036, y - 0.0012), 0.0009, "steel", part="pin", sides=10, chamfer=0.0003)
    wire = 0.00095
    hoop("eye", 0.0026, wire, (-half - 0.0045, f, y))
    # (swung out and tipped up to him, where a finger hooks down through it)
    a = math.radians(lean)
    at = Vector((-half - 0.0050, f, y)) + Vector((-math.cos(a), 0, -math.sin(a))) * (radius - 0.0010)
    ring = hoop("ring", radius, wire, (0, 0, 0))
    out = Vector((math.cos(a), 0, math.sin(a)))
    ring.data.transform(Matrix.Translation(at) @ Matrix.Rotation(math.radians(TIPPED), 4, out) @ Matrix.Rotation(math.radians(90), 4, "Z"))


def hoop(name, radius, wire, at, sides=56, round_=12):
    """A ring of steel wire about `at`, its hole facing left and right until it's turned."""
    bm = bmesh.new()
    rows = []
    for i in range(sides):
        a = math.tau * i / sides
        rows.append([bm.verts.new((wire * math.sin(b), (radius + wire * math.cos(b)) * math.cos(a), (radius + wire * math.cos(b)) * math.sin(a))) for b in (math.tau * k / round_ for k in range(round_))])
    for i in range(sides):
        for k in range(round_):
            n, m = (i + 1) % sides, (k + 1) % round_
            bm.faces.new((rows[i][k], rows[n][k], rows[n][m], rows[i][m]))
    return hs.place(hs._object(name, bm, "steel", "pin"), at)


def _about(at, lean):
    return Matrix.Translation(at) @ Matrix.Rotation(math.radians(lean), 4, "Y") @ Matrix.Translation(-at)


def lettered(words, size, about, up, radius, material):
    """A line of lettering stencilled round the body, `about` degrees round from his left toward him."""
    ob = text(words, (-radius, 0, up), size, -1, material=material, bold=0.02)
    for v in ob.data.vertices:
        # (wrapped: how far along the line becomes how far round the body)
        lift = -v.co.x - radius
        ring = math.sqrt(max(radius**2 - v.co.z**2, 1e-6))
        a = v.co.y / ring + math.radians(about)
        out = (radius + max(lift, 0.0) + 0.00004) / radius
        v.co = Vector((-ring * math.cos(a) * out, -ring * math.sin(a) * -1 * out, v.co.z * out))
    # (only its face: the edges of letters this small smear dark into it from an arm's length)
    bm = bmesh.new()
    bm.from_mesh(ob.data)
    bm.normal_update()
    bmesh.ops.delete(bm, geom=[f for f in bm.faces if f.normal.dot(f.calc_center_median().normalized()) < 0.7], context="FACES")
    bm.to_mesh(ob.data)
    bm.free()
    return ob


# --- the smooth one ---


def m67_body():
    r = ROUND
    ball = [(r * -math.cos(math.pi * i / 40), r * math.sin(math.pi * i / 40)) for i in range(35)]
    ball = [(0.0 - r, 0.0), *ball[1:], (0.0325, 0.0125), (0.0352, 0.0125), (0.0356, 0.0118), (0.0356, 0)]
    # (two pressings welded round the middle: a low seam)
    seam = [(-0.0011, r - 0.0004), (-0.0007, r + 0.00045), (0.0007, r + 0.00045), (0.0011, r - 0.0004)]
    turned("ball", ball, "olive", sides=96, along="y")
    turned("seam", [(seam[0][0], 0.028), *seam, (seam[-1][0], 0.028)], "olive", sides=96, along="y")
    for i, line in enumerate(("GRENADE, HAND", "FRAG DELAY", "M67", "COMP B")):
        lettered(line, 0.0052, -38, (0.0172, 0.0111, 0.0050, -0.0052)[i], r, "yellow")
    lettered("LOT  MB-93F014-012", 0.0026, -38, -0.0110, r, "yellow")


def m67_fuze():
    turned("neck", [(0.0340, 0), (0.0340, 0.0100), (0.0452, 0.0100), (0.0460, 0.0092), (0.0460, 0)], "zinc", sides=40, along="y")
    turned("flange", [(0.0368, 0.0100), (0.0368, 0.0114), (0.0384, 0.0114), (0.0384, 0.0100)], "zinc", sides=6, along="y")
    head = box("head", (0, -0.0010, 0.0502), (0.0118, 0.0200, 0.0104), "zinc", bevel=0.0010)
    cut(head, box("slot", (0, -0.0060, 0.0550), (0.0072, 0.0140, 0.0060), "zinc"))
    for s in (-1, 1):
        rod("hinge", (s * 0.0050, 0.0064, 0.0530), (s * 0.0068, 0.0064, 0.0530), 0.0019, "zinc", sides=16, chamfer=0.0003)


def m67_lever():
    path = bent([(0.0088, 0.0535), (0.0080, 0.0572), (0.0030, 0.0580), (-0.0090, 0.0580), (-0.0170, 0.0535), (-0.0265, 0.0385), (-0.0345, 0.0200), (-0.0372, 0.0040), (-0.0358, -0.0120), (-0.0335, -0.0200)])
    strip("lever", path, 0.0011, 0.0132, "lever", "lever")
    for s in (-1, 1):
        # (its edges turned down over the fuze, and a rib pressed down its length)
        side("lip", [(0.0070, 0.0575), (-0.0090, 0.0575), (-0.0060, 0.0515), (0.0070, 0.0500)], 0.0010, "lever", part="lever", x=s * 0.0068, bevel=0.0003, steps=1)
    strip("rib", [(f - 0.0006, y) for f, y in path[20:-8]], 0.0011, 0.0034, "lever", "lever")


def m67_pin():
    pin(0.0492, 0.0030, 0.0062)


# --- the ribbed one ---


def f1_body():
    rings, sides, low, high = 90, 128, -0.0330, 0.0310
    bm = bmesh.new()
    rows = []
    for i in range(rings + 1):
        u = i / rings
        y = low + (high - low) * u
        base = 0.0278 * (1 - abs((u - 0.47) / 0.62) ** 2.6) ** 0.55 if 0 < u < 1 else 0.0
        base = max(base, 0.0100)
        row = []
        for k in range(sides):
            a = math.tau * k / sides
            across = min(abs((u - c) * (high - low)) for c in (0.12, 0.31, 0.50, 0.69, 0.87))
            round_ = min(abs(((a / math.tau * 8 + 0.5) % 1.0) - 0.5) * math.tau / 8 * base, 1.0)
            deep = 0.0027 * max(math.exp(-((across / 0.0013) ** 2)), math.exp(-((round_ / 0.0014) ** 2)) * min(1.0, max(0.0, (base - 0.012) / 0.006)))
            r = base - deep
            row.append(bm.verts.new((r * math.cos(a), r * math.sin(a), y)))
        rows.append(row)
    for a, b in zip(rows, rows[1:], strict=False):
        for k in range(sides):
            j = (k + 1) % sides
            bm.faces.new((a[k], a[j], b[j], b[k]))
    bm.faces.new(rows[0])
    bm.faces.new(rows[-1])
    hs._object("lemon", bm, "iron", "body")
    turned("plug", [(-0.0345, 0), (-0.0345, 0.0070), (-0.0325, 0.0078), (-0.0325, 0)], "iron", sides=32, along="y")
    turned("collar", [(0.0300, 0), (0.0300, 0.0108), (0.0342, 0.0108), (0.0348, 0.0100), (0.0348, 0)], "iron", sides=40, along="y")


def f1_fuze():
    turned("tube", [(0.0340, 0), (0.0340, 0.0088), (0.0400, 0.0088), (0.0406, 0.0070), (0.0600, 0.0070), (0.0612, 0.0058), (0.0612, 0)], "zinc", sides=40, along="y")
    turned("nut", [(0.0352, 0.0088), (0.0352, 0.0106), (0.0392, 0.0106), (0.0392, 0.0088)], "zinc", sides=6, along="y")
    for y in (0.0450, 0.0560):
        turned("bead", [(y - 0.0008, 0.0069), (y - 0.0004, 0.0076), (y + 0.0004, 0.0076), (y + 0.0008, 0.0069)], "zinc", sides=40, along="y")
    box("ear", (0, -0.0070, 0.0585), (0.0070, 0.0060, 0.0036), "zinc", bevel=0.0006)


def f1_lever():
    path = bent([(0.0050, 0.0640), (-0.0040, 0.0645), (-0.0130, 0.0615), (-0.0205, 0.0480), (-0.0280, 0.0270), (-0.0322, 0.0080), (-0.0318, -0.0100), (-0.0290, -0.0230)])
    strip("lever", path, 0.0011, 0.0110, "lever", "lever")
    for s in (-1, 1):
        side("lip", [(0.0040, 0.0636), (-0.0100, 0.0620), (-0.0080, 0.0550), (0.0010, 0.0575)], 0.0010, "lever", part="lever", x=s * 0.0058, bevel=0.0003, steps=1)
    strip("rib", [(f - 0.0006, y) for f, y in path[14:-6]], 0.0011, 0.0030, "lever", "lever")


def f1_pin():
    pin(0.0530, 0.0000, 0.0072, radius=0.0150, lean=26.0)


KINDS = {"m67": (m67_body, m67_fuze, m67_lever, m67_pin), "f1": (f1_body, f1_fuze, f1_lever, f1_pin)}

if __name__ == "__main__":
    kind = sys.argv.pop(2)
    hs.run(kind, KINDS[kind], FINISHES)
