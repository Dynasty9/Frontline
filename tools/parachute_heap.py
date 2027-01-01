"""A parachute's canopy lying on the ground: round silk let fall and blown over by Blender's
cloth, so that its folds are where cloth folds. Writes its mesh (glTF) and the picture of its
gores, seams and reinforced rim.

    python tools/parachute_heap.py OUT_DIR

then: godot --headless --path . --script tools/pack_parachute.gd -- OUT_DIR
"""

import math
import os
import random
import sys

import bpy
import numpy as np

R = 3.3  # the canopy's radius in the air (Paradrop.CANOPY_R)
CLOTH = 1.22  # how much more of it there is than that, flat (m for m)
CELLS = 110
GORES = 24


def disc(u, v):
    """A square of cloth drawn round into a disc: no one point all its folds run to."""
    return u * math.sqrt(1 - v * v / 2), v * math.sqrt(1 - u * u / 2)


def main(out):
    os.makedirs(out, exist_ok=True)
    bpy.ops.wm.read_factory_settings(use_empty=True)
    random.seed(4)
    n = CELLS + 1
    verts, flat = [], []
    for j in range(n):
        for i in range(n):
            x, y = disc(i / CELLS * 2 - 1, j / CELLS * 2 - 1)
            r = min(math.hypot(x, y), 1.0)
            a = math.atan2(y, x)
            # a dome sagging over to one side, its gores scalloped, as the air goes out of it
            t = r * CLOTH * 1.05
            out_r = R * 0.76 * math.sin(t)
            lobe = 1 + 0.05 * r * math.cos(a * GORES) + 0.06 * r * math.sin(a * 3 + 1)
            z = 0.35 + 1.9 * math.cos(t) - 1.9 * math.cos(CLOTH * 1.05) + 0.12 * r * math.sin(a * 5) + random.uniform(-0.01, 0.01)
            verts.append((math.cos(a) * out_r * lobe, math.sin(a) * out_r * lobe * 0.86, max(z, 0.1)))
            flat.append((x, y))
    faces = [(j * n + i, j * n + i + 1, (j + 1) * n + i + 1, (j + 1) * n + i) for j in range(CELLS) for i in range(CELLS)]
    mesh = bpy.data.meshes.new("silk")
    mesh.from_pydata(verts, [], faces)
    uv = mesh.uv_layers.new(name="UVMap")
    for loop in mesh.loops:
        x, y = flat[loop.vertex_index]
        uv.data[loop.index].uv = (x * 0.495 + 0.5, y * 0.495 + 0.5)
    silk = bpy.data.objects.new("silk", mesh)
    scene = bpy.context.scene
    scene.collection.objects.link(silk)
    bpy.ops.mesh.primitive_plane_add(size=40)
    ground = bpy.context.object
    ground.modifiers.new("hit", "COLLISION")
    ground.collision.cloth_friction = 25
    ground.collision.thickness_outer = 0.012
    bpy.ops.object.effector_add(type="WIND", location=(-6, 0, 1), rotation=(0, math.pi / 2, 0))
    bpy.context.object.field.strength = 70
    bpy.context.object.field.noise = 3
    cloth = silk.modifiers.new("cloth", "CLOTH")
    s = cloth.settings
    s.quality = 6
    s.mass = 0.06
    s.air_damping = 2.0
    s.tension_stiffness = s.compression_stiffness = 12
    s.shear_stiffness = 4
    s.bending_stiffness = 0.02
    c = cloth.collision_settings
    c.distance_min = 0.012
    c.use_self_collision = True
    c.self_distance_min = 0.012
    c.self_friction = 8
    last = 130
    cloth.point_cache.frame_end = last
    for f in range(1, last + 1):
        scene.frame_set(f)
    got = silk.evaluated_get(bpy.context.evaluated_depsgraph_get())
    lies = bpy.data.meshes.new_from_object(got)
    co = np.array([v.co[:] for v in lies.vertices])
    co[:, 0] -= (co[:, 0].max() + co[:, 0].min()) / 2
    co[:, 1] -= (co[:, 1].max() + co[:, 1].min()) / 2
    print("lies", co.min(0), co.max(0))
    for v, p in zip(lies.vertices, co):
        v.co = p
    for p in lies.polygons:
        p.use_smooth = True
    rim = [co[np.argmin([(x - math.cos(a)) ** 2 + (y - math.sin(a)) ** 2 for x, y in flat])] for a in (math.tau * (i + 0.5) / GORES for i in range(GORES))]
    for o in list(scene.objects):
        bpy.data.objects.remove(o)
    scene.collection.objects.link(bpy.data.objects.new("silk", lies))
    scene.collection.objects.link(bpy.data.objects.new("cords", cords(rim)))
    bpy.ops.export_scene.gltf(filepath=os.path.join(out, "parachute.glb"), export_format="GLB", export_normals=True)
    picture(os.path.join(out, "parachute.png"))


def cords(rim):
    """A line from each seam's end on the rim, strewn in loose bends over the ground towards
    his harness, which lay upwind of it (-x): three-sided, as thick as they look from his eyes."""
    verts, faces = [], []
    thick = 0.0035
    steps = 22
    for i, p in enumerate(rim):
        end = np.array([-5.0 + random.uniform(-0.25, 0.25), random.uniform(-0.18, 0.18), 0.0])
        bend = [(random.uniform(-0.22, 0.22), random.uniform(0, 6.3)) for _ in range(3)]
        path = []
        for k in range(steps + 1):
            t = k / steps
            q = p * (1 - t) + end * t
            loose = math.sin(math.pi * t)
            q = q + loose * sum(np.array([0.5 * b * math.sin(3.1 * (m + 1) * t + ph), b * math.cos(4.3 * (m + 1) * t + ph), 0]) for m, (b, ph) in enumerate(bend))
            q[2] = max(p[2] * (1 - min(t * 6, 1)), 0.006 + 0.0004 * i)
            path.append(q)
        for k, q in enumerate(path):
            way = path[min(k + 1, steps)] - path[max(k - 1, 0)]
            way = way / np.linalg.norm(way)
            side = np.cross(way, [0, 0, 1])
            side = side / max(np.linalg.norm(side), 1e-6)
            up = np.cross(side, way)
            for a in (math.pi / 2, math.pi * 7 / 6, math.pi * 11 / 6):
                verts.append(tuple(q + thick * (math.cos(a) * side + math.sin(a) * up)))
            if k:
                b = len(verts) - 6
                for j in range(3):
                    faces.append((b + j, b + 3 + j, b + 3 + (j + 1) % 3, b + (j + 1) % 3))
    mesh = bpy.data.meshes.new("cords")
    mesh.from_pydata(verts, [], faces)
    for p in mesh.polygons:
        p.use_smooth = True
    return mesh


def picture(path):
    """Its gores a shade apart, a doubled seam between each two, the band round its rim and its vent."""
    N = 1024
    y, x = np.mgrid[0:N, 0:N]
    x = (x + 0.5) / N * 2 - 1
    y = 1 - (y + 0.5) / N * 2
    x, y = x / 0.99, y / 0.99
    r = np.hypot(x, y)
    g = (np.arctan2(y, x) / math.tau * GORES) % 1.0
    off = np.abs(g - 0.5) * 2  # 1 at a seam
    wide = (1 - off) * math.pi / GORES * r * R * CLOTH  # metres from it
    rng = np.random.default_rng(2)
    shade = rng.uniform(0.9, 1.0, GORES)[np.minimum((np.arctan2(y, x) / math.tau * GORES) % GORES, GORES - 1).astype(int)]
    c = shade * np.where(wide < 0.022, 0.72, 1.0) * np.where(np.abs(wide - 0.022) < 0.005, 0.8, 1.0)
    c *= np.where(np.abs(r - 0.985) < 0.012, 0.7, 1.0) * np.where(np.abs((r * 7) % 1.0 - 0.5) < 0.012, 0.86, 1.0)
    c *= np.where(r < 0.055, 0.55, 1.0) * rng.normal(1.0, 0.015, c.shape)
    from PIL import Image
    Image.fromarray((np.clip(c, 0, 1) * 255).astype(np.uint8), "L").save(path)


main(sys.argv[1])
