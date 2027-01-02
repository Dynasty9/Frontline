"""The M110 as everybody else sees its owner carry it: its shape in a few hundred triangles, which the
one drawn for his own eyes (m110.py) has far too many close-set edges to be cut down to.

    python tools/weapons/m110_carried.py OUT_DIR

Then pack_carried.gd, as for the others. Forward is +y and up +z here, metres, the grip at nought.
"""

import math
import os
import sys

import bpy

B = 0.137  # its bore over the grip


def rod(points, x=0.0, z=B, sides=10):
    """A round bar along the gun, by (how far forward, how thick) from back to front."""
    v, f = [], []
    for y, r in points:
        v += [(x + r * math.cos(math.tau * (i + 0.5) / sides), y, z + r * math.sin(math.tau * (i + 0.5) / sides)) for i in range(sides)]
    for k in range(len(points) - 1):
        for i in range(sides):
            j = (i + 1) % sides
            f.append((k * sides + i, k * sides + j, (k + 1) * sides + j, (k + 1) * sides + i))
    f.append(tuple(reversed(range(sides))))
    f.append(tuple(range(len(v) - sides, len(v))))
    return v, f


def plate(outline, half, edge=0.0025):
    """A side view (forward, up) as thick as `half` either way, its edges taken off."""
    n = len(outline)
    cy, cz = sum(p[0] for p in outline) / n, sum(p[1] for p in outline) / n
    near = [(y + math.copysign(min(edge, abs(cy - y)), cy - y), z + math.copysign(min(edge, abs(cz - z)), cz - z)) for y, z in outline]
    v = [(-half, *p) for p in near] + [(-half + edge, *p) for p in outline] + [(half - edge, *p) for p in outline] + [(half, *p) for p in near]
    f = [tuple(range(n)), tuple(reversed(range(3 * n, 4 * n)))]
    for k in range(3):
        for i in range(n):
            j = (i + 1) % n
            f.append((k * n + j, k * n + i, (k + 1) * n + i, (k + 1) * n + j))
    return v, f


def rows(start, end, count, low, high, half):
    """A rail's teeth."""
    step = (end - start) / count
    return [plate([(start + i * step, low), (start + (i + 0.55) * step, low), (start + (i + 0.55) * step, high), (start + i * step, high)], half, 0.0008) for i in range(count)]


PIECES = [
    rod([(0.525, 0.0105), (0.690, 0.0095), (0.692, 0.0125), (0.756, 0.0125)]),  # barrel and flash hider
    rod([(0.216, 0.0285), (0.221, 0.0300), (0.520, 0.0300), (0.525, 0.0285)], sides=8),  # fore-end
    plate([(-0.030, 0.118), (0.214, 0.118), (0.214, 0.162), (-0.022, 0.162), (-0.030, 0.150)], 0.0165),  # upper receiver
    plate([(-0.030, 0.118), (-0.030, 0.096), (0.090, 0.082), (0.094, 0.066), (0.196, 0.062), (0.200, 0.118)], 0.0155),  # lower, and the magazine's well
    plate([(0.100, 0.070), (0.190, 0.070), (0.193, -0.024), (0.103, -0.016)], 0.0125),  # magazine
    plate([(-0.022, 0.098), (0.022, 0.096), (-0.004, 0.000), (-0.046, 0.006)], 0.0135),  # grip
    plate([(0.020, 0.064), (0.094, 0.064), (0.094, 0.068), (0.024, 0.068)], 0.0045, 0.001),  # under the trigger
    rod([(-0.100, 0.0145), (-0.030, 0.0145)], z=0.1365, sides=8),  # the tube behind
    plate([(-0.060, 0.155), (-0.060, 0.110), (-0.122, 0.092), (-0.172, 0.031), (-0.226, 0.031), (-0.226, 0.158)], 0.0165),  # stock
    plate([(-0.085, 0.155), (-0.190, 0.155), (-0.194, 0.172), (-0.088, 0.172)], 0.0135),  # cheekpiece
    plate([(-0.226, 0.033), (-0.239, 0.036), (-0.239, 0.160), (-0.226, 0.160)], 0.0155),  # butt
    rod([(-0.006, 0.0225), (0.050, 0.0225), (0.060, 0.0150), (0.205, 0.0150), (0.235, 0.0240), (0.287, 0.0240)], z=0.2165),  # scope
    rod([(0.105, 0.0095), (0.135, 0.0095)], z=0.2370, sides=8),  # its drum
    plate([(0.066, 0.172), (0.190, 0.172), (0.180, 0.206), (0.072, 0.206)], 0.0100),  # its mount
    plate([(0.500, 0.094), (0.512, 0.108), (0.530, 0.108), (0.690, 0.101), (0.700, 0.094)], 0.0150, 0.003),  # its legs, folded
    *rows(-0.024, 0.214, 13, 0.160, 0.1735, 0.0105),
    *rows(0.222, 0.522, 16, 0.160, 0.1735, 0.0105),
]


if __name__ == "__main__":
    bpy.ops.wm.read_factory_settings(use_empty=True)
    corners, faces = [], []
    for v, f in PIECES:
        faces += [tuple(len(corners) + i for i in one) for one in f]
        corners += v
    mesh = bpy.data.meshes.new("body")
    mesh.from_pydata(corners, [], faces)
    it = bpy.data.objects.new("body", mesh)
    bpy.context.collection.objects.link(it)
    bpy.context.view_layer.objects.active = it
    bpy.ops.object.mode_set(mode="EDIT")
    bpy.ops.mesh.select_all(action="SELECT")
    bpy.ops.mesh.normals_make_consistent(inside=False)
    bpy.ops.object.mode_set(mode="OBJECT")
    mesh.shade_smooth()
    mesh.set_sharp_from_angle(angle=0.7)
    os.makedirs(sys.argv[1], exist_ok=True)
    bpy.ops.export_scene.gltf(filepath=os.path.join(sys.argv[1], "m110.glb"), export_materials="NONE")
