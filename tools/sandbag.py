"""A filled sandbag: two pieces of hessian sewn round three sides, blown full by Blender's
cloth, its neck tied, and pressed between the course under it and the one on top. Writes its
mesh (glTF) and its two pictures: the cloth's colour and its relief with its roughness. The
pictures are laid out flat, as the cloth was cut, so the weave runs true over every fold.

    python tools/sandbag.py OUT_DIR

then: godot --headless --path . --script tools/generated/pack_scans.gd -- OUT_DIR sandbag
and copy the two pictures to assets/scans
"""

import math
import os
import random
import sys

import bpy
import numpy as np

LONG, WIDE = 0.80, 0.50  # the cloth of a side, flat (m)
ALONG, ACROSS = 76, 48
NECK = 64  # the row it's tied at
TALL = 0.2  # as it lies, pressed (m)
ROWS = list(range(0, 60, 4)) + list(range(60, ALONG + 1, 2))  # those the game's own bag keeps: closer together at the neck
FILES = range(0, ACROSS + 1, 4)
PICTURE = 2048
EDGE = 0.008  # the margin round each side's piece of the picture


def where(side, i, j):
    """A point of the cloth on the picture: one side in its lower half, the other above."""
    u = EDGE + (1 - 2 * EDGE) * i / ALONG
    v = EDGE + (0.5 - 2 * EDGE) * j / ACROSS
    return u, v + 0.5 * side


def sack():
    number, verts, tied = {}, [], []
    for side in (0, 1):
        for i in range(ALONG + 1):
            for j in range(ACROSS + 1):
                sewn = j in (0, ACROSS) or i == 0
                key = (0 if sewn else side, i, j)
                if key in number:
                    continue
                number[key] = len(verts)
                x, y = (i / ALONG - 0.5) * LONG, (j / ACROSS - 0.5) * WIDE
                up = 0.0 if sewn else (0.012 if side == 1 else -0.012)
                verts.append((x, y, up + random.uniform(-0.0015, 0.0015)))
                # where the string holds it: the cloth drawn into a few deep pleats
                across = j / ACROSS * 2 - 1
                a = math.pi * 0.5 * (1 - across) * (1 if side == 1 else -1)
                r = 0.017 + 0.008 * math.cos(a * 6)
                tied.append((x - 0.03, math.cos(a) * r, math.sin(a) * r))
    faces, corners = [], []
    for side in (0, 1):
        for i in range(ALONG):
            for j in range(ACROSS):
                ring = [(i, j), (i + 1, j), (i + 1, j + 1), (i, j + 1)]
                if side == 0:
                    ring.reverse()
                faces.append([number[(0 if b in (0, ACROSS) or a == 0 else side, a, b)] for a, b in ring])
                corners += [where(side, a, b) for a, b in ring]
    neck = [n for (_, i, _), n in number.items() if i == NECK]
    return verts, tied, faces, corners, neck


def plank(z):
    bpy.ops.mesh.primitive_cube_add(size=1, location=(0, 0, z))
    o = bpy.context.object
    o.scale = (3, 3, 0.2)
    o.modifiers.new("hit", "COLLISION")
    o.collision.cloth_friction = 12
    o.collision.thickness_outer = 0.004
    return o


def fill(scene):
    verts, tied, faces, corners, neck = sack()
    mesh = bpy.data.meshes.new("sandbag")
    mesh.from_pydata(verts, [], faces)
    uv = mesh.uv_layers.new(name="UVMap")
    for n, at in enumerate(corners):
        uv.data[n].uv = at
    bag = bpy.data.objects.new("sandbag", mesh)
    scene.collection.objects.link(bag)
    held = bag.vertex_groups.new(name="neck")
    held.add(neck, 1.0, "REPLACE")
    bag.shape_key_add(name="flat")
    draw = bag.shape_key_add(name="tied")
    for n in neck:
        draw.data[n].co = tied[n]
    draw.value = 0.0
    draw.keyframe_insert("value", frame=1)
    draw.value = 1.0
    draw.keyframe_insert("value", frame=45)
    cloth = bag.modifiers.new("cloth", "CLOTH")
    s = cloth.settings
    s.quality = 5
    s.mass = 0.04
    s.air_damping = 3.0
    s.tension_stiffness = s.compression_stiffness = 40
    s.shear_stiffness = 12
    s.bending_stiffness = 0.25
    s.vertex_group_mass = "neck"
    s.use_pressure = True
    s.uniform_pressure_force = 25.0
    s.use_pressure_volume = True
    s.target_volume = 0.027
    s.pressure_factor = 1.0
    c = cloth.collision_settings
    c.collision_quality = 2
    c.distance_min = 0.004
    c.use_self_collision = False
    low = plank(-0.24)
    high = plank(0.45)
    high.keyframe_insert("location", frame=50)
    high.location.z = -0.14 + TALL + 0.1
    high.keyframe_insert("location", frame=100)
    last = 130
    cloth.point_cache.frame_end = last
    for f in range(1, last + 1):
        scene.frame_set(f)
        if f % 20 == 0:
            print('frame', f, flush=True)
    lies = bpy.data.meshes.new_from_object(bag.evaluated_get(bpy.context.evaluated_depsgraph_get()))
    for o in (bag, low, high):
        bpy.data.objects.remove(o)
    co = np.array([v.co[:] for v in lies.vertices])
    lo, hi = co.min(0), co.max(0)
    print("lies", hi - lo)
    # (a unit box round its own middle: SandbagWalls gives each its size)
    for v, p in zip(lies.vertices, (co - (lo + hi) / 2) / (hi - lo)):
        v.co = p * (hi - lo)
    for p in lies.polygons:
        p.use_smooth = True
    return lies, hi - lo


def light(scene, full):
    """The bag the game draws: every so many threads of the same one, so each side keeps to its
    own piece of the picture right up to the seam."""
    _, _, faces, corners, _ = sack()
    at = {}
    for loop, n in zip(corners, (n for f in faces for n in f)):
        at[(round(loop[0], 6), round(loop[1], 6))] = n
    verts, number, kept, uvs = [], {}, [], []
    for side in (0, 1):
        for a, b in zip(ROWS, ROWS[1:]):
            for c, d in zip(FILES, FILES[1:]):
                ring = [(a, c), (b, c), (b, d), (a, d)]
                if side == 0:
                    ring.reverse()
                spots = [where(side, i, j) for i, j in ring]
                face = []
                for u, v in spots:
                    n = at[(round(u, 6), round(v, 6))]
                    if n not in number:
                        number[n] = len(verts)
                        verts.append(full.vertices[n].co[:])
                    face.append(number[n])
                kept.append(face)
                uvs += spots
    mesh = bpy.data.meshes.new("sandbag")
    mesh.from_pydata(verts, [], kept)
    uv = mesh.uv_layers.new(name="UVMap")
    for n, spot in enumerate(uvs):
        uv.data[n].uv = spot
    for p in mesh.polygons:
        p.use_smooth = True
    bag = bpy.data.objects.new("sandbag", mesh)
    scene.collection.objects.link(bag)
    return bag


def bake(scene, full, bag, what, size, samples):
    """What the full one shows, laid on the light one's picture."""
    scene.render.engine = "CYCLES"
    scene.cycles.samples = samples
    img = bpy.data.images.new(what, size, size, float_buffer=True, is_data=True)
    mat = bpy.data.materials.new(what)
    mat.use_nodes = True
    node = mat.node_tree.nodes.new("ShaderNodeTexImage")
    node.image = img
    mat.node_tree.nodes.active = node
    bag.data.materials.clear()
    bag.data.materials.append(mat)
    whole = bpy.data.objects.new("whole", full)
    scene.collection.objects.link(whole)
    for o in scene.objects:
        o.select_set(o in (whole, bag))
    bpy.context.view_layer.objects.active = bag
    bpy.ops.object.bake(type=what, use_selected_to_active=True, cage_extrusion=0.012, max_ray_distance=0.03, margin=12)
    bpy.data.objects.remove(whole)
    return np.array(img.pixels[:], dtype=np.float32).reshape(size, size, 4)[:, :, :3]


def grown(a, size):
    """A picture drawn larger, smoothly."""
    n = a.shape[0]
    at = np.clip((np.arange(size) + 0.5) * n / size - 0.5, 0, n - 1.001)
    i = at.astype(int)
    f = (at - i)[:, None, None]
    a = a[i] * (1 - f) + a[i + 1] * f
    f = f.reshape(1, -1, 1)
    return a[:, i] * (1 - f) + a[:, i + 1] * f


def mottle(rng, size, cells):
    """Soft blotches, `cells` across."""
    return grown(rng.random((cells + 1, cells + 1, 1)).astype(np.float32), size)[:, :, 0]


def blotches(rng, size, cells):
    """Stains with no grain to them, about `cells` across the cloth (0..1, middling 0.5): the
    same on both its sides, so that one runs on round the seam into the other."""
    f = np.hypot(np.fft.fftfreq(size // 2)[:, None] * (size // 2) / WIDE, np.fft.rfftfreq(size)[None] * size / LONG) * LONG
    a = np.fft.irfft2(np.fft.rfft2(rng.normal(size=(size // 2, size))) * np.exp(-((f / cells) ** 2)), s=(size // 2, size))
    a = np.clip(0.5 + a / a.std() * 0.2, 0, 1)
    return np.concatenate([a, a]).astype(np.float32)


def weave(rng, size):
    """Plain hessian: threads of uneven thickness, over one and under the next. Returns its
    height (0..1) and each thread's own shade."""
    across, along = 290, 330  # threads over the picture: about 3 mm a thread
    at = (np.arange(size) + 0.5) / size
    y, x = np.meshgrid(at, at, indexing="ij")
    wander = (mottle(rng, size, 40) - 0.5) * 0.9
    p, q = x * across + wander, y * along + (mottle(rng, size, 46) - 0.5) * 0.9
    pi, qi = np.floor(p).astype(int) % across, np.floor(q).astype(int) % along
    thick_p, thick_q = rng.uniform(0.78, 1.0, across), rng.uniform(0.78, 1.0, along)
    shade_p, shade_q = rng.normal(1.0, 0.045, across), rng.normal(1.0, 0.045, along)
    # a thread swells and thins along its length, as jute does
    slub_p = 0.9 + 0.3 * rng.random((across, 60))[pi, (q * 60 / along).astype(int) % 60]
    slub_q = 0.9 + 0.3 * rng.random((along, 60))[qi, (p * 60 / across).astype(int) % 60]
    round_p = np.clip(1 - (np.abs(p % 1 - 0.5) * 2 / (thick_p[pi] * slub_p)) ** 2, 0, 1) ** 0.5
    round_q = np.clip(1 - (np.abs(q % 1 - 0.5) * 2 / (thick_q[qi] * slub_q)) ** 2, 0, 1) ** 0.5
    over = np.where((pi + qi) % 2 == 0, 1.0, -1.0)
    rise_p = round_p * (0.6 + 0.4 * over * np.cos((q % 1 - 0.5) * math.pi))
    rise_q = round_q * (0.6 - 0.4 * over * np.cos((p % 1 - 0.5) * math.pi))
    top = rise_p > rise_q
    return np.maximum(rise_p, rise_q), np.where(top, shade_p[pi], shade_q[qi])


def pictures(out, normal, shade):
    from PIL import Image
    rng = np.random.default_rng(6)
    size = PICTURE
    height, thread = weave(rng, size)
    # the seam round it, turned in and stitched: a raised hem with a row of thread
    at = (np.arange(size) + 0.5) / size
    y, x = np.meshgrid(at, at, indexing="ij")
    side = (np.minimum(y % 0.5, 0.5 - y % 0.5) - EDGE) * 2 * WIDE
    foot = (x - EDGE) * LONG
    hem = np.maximum(np.minimum(side, foot), 0)
    stitch = np.exp(-((hem - 0.016) / 0.0016) ** 2) * (np.sin((np.where(foot < side, y * WIDE * 2, x * LONG)) * math.tau / 0.011) > -0.3)
    relief = height * 0.0011 + np.clip(1 - (hem / 0.02) ** 4, 0, 1) * 0.0012 + stitch * 0.0016
    gx = np.gradient(relief, axis=1) * size / LONG
    gy = np.gradient(relief, axis=0) * size / (WIDE * 2)
    n = grown(normal, size) * 2 - 1
    n[:, :, 0] -= gx * 0.8
    n[:, :, 1] -= gy * 0.8
    n[:, :, 2] = np.maximum(n[:, :, 2], 0.2)
    n /= np.linalg.norm(n, axis=2, keepdims=True)
    ao = np.clip(grown(shade, size)[:, :, 0], 0, 1)
    earth = 0.5 * blotches(rng, size, 4) + 0.3 * blotches(rng, size, 14) + 0.2 * blotches(rng, size, 50)
    damp = np.clip((blotches(rng, size, 3) * 0.6 + blotches(rng, size, 11) * 0.4 - 0.5) * 3.5, 0, 1)
    cloth = np.array([0.56, 0.47, 0.35])[None, None] * (thread * (0.74 + 0.28 * height))[:, :, None]
    dust = np.array([0.50, 0.42, 0.33])[None, None] * (0.86 + 0.2 * earth)[:, :, None]
    # dust lies between the threads and wherever it's been knelt on
    hold = np.clip(0.25 + 0.75 * (1 - height) + (earth - 0.5) * 1.3, 0, 1)[:, :, None]
    col = cloth * (1 - 0.55 * hold) + dust * 0.55 * hold
    col *= (1 - 0.24 * damp)[:, :, None]
    # (the groove beside the seam)
    col *= (1 - 0.5 * np.exp(-((hem / 0.002) ** 2)))[:, :, None]
    col *= (0.42 + 0.58 * ao ** 0.8)[:, :, None]
    print("its middling colour", (col ** 2.2).mean((0, 1)) ** (1 / 2.2))
    Image.fromarray((np.clip(col[::-1], 0, 1) * 255).astype(np.uint8)).save(os.path.join(out, "sandbag_color.jpg"), quality=90)
    rough = np.clip(0.97 - 0.08 * damp, 0, 1)[:, :, None]
    Image.fromarray((np.clip(np.concatenate([n * 0.5 + 0.5, rough], 2)[::-1], 0, 1) * 255).astype(np.uint8), "RGBA").save(os.path.join(out, "sandbag_surface.webp"), quality=90)


def main(out):
    os.makedirs(out, exist_ok=True)
    bpy.ops.wm.read_factory_settings(use_empty=True)
    random.seed(3)
    scene = bpy.context.scene
    full, size = fill(scene)
    bag = light(scene, full)
    normal = bake(scene, full, bag, "NORMAL", 1024, 4)
    shade = bake(scene, full, bag, "AO", 512, 48)
    np.savez_compressed(os.path.join(out, "baked.npz"), normal=normal, shade=shade)
    pictures(out, normal, shade)
    bag.data.materials.clear()
    for v in bag.data.vertices:
        v.co = [c / s for c, s in zip(v.co, size)]
    for o in list(scene.objects):
        if o != bag:
            bpy.data.objects.remove(o)
    bpy.ops.export_scene.gltf(filepath=os.path.join(out, "sandbag.glb"), export_format="GLB", export_normals=True, export_apply=True)


main(sys.argv[1])
