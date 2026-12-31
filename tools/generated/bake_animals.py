"""Bakes generated animals into jointed, painted ones for the game.

Run with Blender's Python module (pip install bpy numpy pillow):

    python tools/generated/bake_animals.py SOURCES_DIR OUT_DIR [NAME ...]

SOURCES_DIR holds the generated GLB files. animals.json says of each animal
(metres and degrees; y up, the animal's head toward -z):

    sheet       the file it's in (its own name), and `at` (x, y, z in the
                file) which of several things standing apart there it is
    turn        about the upright, to face it the right way
    tall/long   how high, or how long, it is
    middle      where its middle lies along z (0: between its feet)
    centred     true to put its middle at the origin's height, not its feet
    triangles   how many it may have at each level of detail
    picture     how many pixels across its picture is
    hips        where the legs hang from: fore y, z, hind y, z
    belly       how high the legs leave the body
    neck        where the neck bends from (y, z), and the way it goes (y, z)
    poll        where the head hangs on the neck (y, z)
    knees       where the forelegs' knees and the hocks are (y, z, y, z)
    look        how far its head is turned aside, to be turned back
    tail        where the tail hinges (y, z), and its tip (y, z)
    antlers     a stag's: a thing off another sheet, with its `size`, its
                `foot` (x, y, z) and how much of it to `cut` off the bottom
    sways       for one that swims or scurries: from which z back it sways,
                and to which z the sway grows
    graze, nod, reach, up, wave, rough, silver
                how it moves and shines, for the game's shaders (PaintedBeasts)
    with        another animal that shares its mesh and picture; the shader
                draws one or the other

OUT_DIR gets NAME.jpg for assets/animals and NAME.glb for pack_animals.gd,
its second UVs saying what moves each corner:

    x   which leg (0 to 3: fore left, fore right, hind left, hind right) plus
        how far it goes along with it (0.1 to 0.9); of a swimmer, how far it sways
    y   how far it goes with the neck (0 to 1) and then the head (1 to 2) or,
        below 0, with the tail; antlers 3;
        of a swimmer, which of the two animals it belongs to
"""

import heapq
import json
import sys
from pathlib import Path

import bpy
import numpy as np
from bake_scans import baked, drawn, filled, laid_out, lightened, pieces, pixels
from PIL import Image

# isort: split
# (Blender's own modules are there only once bpy is loaded)
import bmesh
from mathutils import Matrix
from mathutils.kdtree import KDTree

ANIMALS = json.loads((Path(__file__).parent / "animals.json").read_text())


def points(mesh: bpy.types.Mesh) -> np.ndarray:
    flat = np.empty(len(mesh.vertices) * 3)
    mesh.vertices.foreach_get("co", flat)
    return flat.reshape(-1, 3)


def moved(mesh: bpy.types.Mesh, where: np.ndarray) -> None:
    mesh.vertices.foreach_set("co", where.ravel())
    mesh.update()


def ramp(a: float, b: float, v: np.ndarray) -> np.ndarray:
    t = np.clip((v - a) / (b - a), 0.0, 1.0)
    return t * t * (3.0 - 2.0 * t)


def brought_in(path: Path, at: list | None) -> bpy.types.Object:
    """The one thing in a file, or the one of several nearest `at`."""
    bpy.ops.import_scene.gltf(filepath=str(path))
    body = next(o for o in bpy.context.selected_objects if o.type == "MESH")
    bpy.ops.object.select_all(action="DESELECT")
    body.data.transform(body.matrix_world)
    body.parent = None
    body.matrix_world = Matrix()
    if at is not None:
        where = points(body.data)
        keep = np.zeros(len(where), dtype=bool)
        for piece in pieces(body.data):
            middle = (where[piece].min(0) + where[piece].max(0)) / 2
            if np.linalg.norm(middle - at) < 0.17:
                keep[piece] = True
        shape = bmesh.new()
        shape.from_mesh(body.data)
        gone = [v for v in shape.verts if not keep[v.index]]
        bmesh.ops.delete(shape, geom=gone, context="VERTS")
        shape.to_mesh(body.data)
        shape.free()
    return body


def stood(body: bpy.types.Object, spec: dict) -> None:
    """Faced the right way (its head toward y here), sized, on its feet."""
    body.data.transform(Matrix.Rotation(np.radians(spec["turn"]), 4, "Z"))
    where = points(body.data)
    low, high = where.min(0), where.max(0)
    if "tall" in spec:
        scale = spec["tall"] / (high[2] - low[2])
    else:
        scale = (spec.get("long") or spec["size"]) / (high - low).max()
    feet = where[where[:, 2] < low[2] + 0.03 * (high[2] - low[2])]
    foot = (feet.min(0) + feet.max(0)) / 2
    foot[2] = low[2]
    if "middle" in spec:
        foot = (low + high) / 2
        foot[1] += spec["middle"] / scale
        foot[2] = foot[2] if spec.get("centred") else low[2]
    moved(body.data, (where - foot) * scale)


def in_game(where: np.ndarray) -> np.ndarray:
    return np.stack([where[:, 0], where[:, 2], -where[:, 1]], axis=1)


def necked(p: np.ndarray, spec: dict) -> np.ndarray:
    """How far each point goes with the neck."""
    y, z, up, on = spec["neck"]
    way = np.array([up, on]) / np.hypot(up, on)
    along = (p[:, 1] - y) * way[0] + (p[:, 2] - z) * way[1]
    reach = 0.3 * along.max()
    return ramp(-0.15 * reach, reach, along)


def straightened(body: bpy.types.Object, spec: dict) -> None:
    """A head that looks aside, looking ahead."""
    where = points(body.data)
    turn = np.radians(spec["look"]) * necked(in_game(where), spec)
    base = -spec["neck"][1]
    x, y = where[:, 0], where[:, 1] - base
    where[:, 0] = x * np.cos(turn) - y * np.sin(turn)
    where[:, 1] = x * np.sin(turn) + y * np.cos(turn) + base
    moved(body.data, where)


def walked(a, b, apart: np.ndarray, start: int, count: int) -> np.ndarray:
    """How far each point is from one of them, along the edges a to b."""
    near = [[] for _ in range(count)]
    for i, j, far in zip(a.tolist(), b.tolist(), apart.tolist(), strict=True):
        near[i].append((j, far))
        near[j].append((i, far))
    off = np.full(count, np.inf)
    off[start] = 0.0
    edge = [(0.0, int(start))]
    while edge:
        so_far, i = heapq.heappop(edge)
        if so_far > off[i]:
            continue
        for j, far in near[i]:
            if so_far + far < off[j]:
                off[j] = so_far + far
                heapq.heappush(edge, (off[j], j))
    return off


def jointed(body: bpy.types.Object, spec: dict) -> tuple[np.ndarray, np.ndarray]:
    """Each corner's joints: which leg and how far along with it, and how far
    along with the neck (or the tail, below 0)."""
    p = in_game(points(body.data))
    fore_y, fore_z, hind_y, hind_z = spec["hips"]
    neck = necked(p, spec)
    # (corners split along the picture's seams count as one)
    twin = {}
    same = np.array(
        [twin.setdefault(tuple(one), len(twin)) for one in np.round(p, 5).tolist()]
    )
    edges = np.empty(len(body.data.edges) * 2, dtype=int)
    body.data.edges.foreach_get("vertices", edges)
    a, b = edges.reshape(-1, 2).T
    tail = np.zeros(len(p))
    if spec["tail"]:
        y, z, tip_y, tip_z = spec["tail"]
        tip = np.argmin(np.hypot(p[:, 1] - tip_y, p[:, 2] - tip_z))
        apart = np.linalg.norm(p[a] - p[b], axis=1)
        # (over the skin, so a hock close behind it is still far off)
        off = walked(same[a], same[b], apart, same[tip], len(twin))[same]
        length = 1.1 * np.hypot(y - tip_y, z - tip_z)
        tail = 1.0 - ramp(length - 0.13, length, off)
    hind = p[:, 2] > (fore_z + hind_z) / 2
    leg = hind * 2 + (p[:, 0] > 0)
    hip_y = np.where(hind, hind_y, fore_y)
    hip_z = np.where(hind, hind_z, fore_z)
    # wholly a leg's below the belly, wholly the body's by the hip and between
    # the legs, and settling evenly from one to the other across the skin
    girth = 0.36 * (hind_z - fore_z)
    held = (tail > 0) | (p[:, 1] > hip_y) | (neck > 0.4)
    held |= (np.abs(p[:, 2] - hip_z) > girth * 0.8) & (p[:, 1] > spec["belly"])
    held |= (np.abs(p[:, 0]) < 0.015) & (p[:, 1] > spec["belly"] * 0.9)
    free = (p[:, 1] < spec["belly"] * 0.93) & ~held
    weight = np.where(free, 1.0, np.where(held, 0.0, 0.5))
    a, b = same[a], same[b]
    w = np.zeros(len(twin))
    w[same] = weight
    fixed = np.zeros(len(twin), dtype=bool)
    fixed[same] = free | held
    near = np.bincount(a, minlength=len(w)) + np.bincount(b, minlength=len(w))
    for _ in range(3000):
        total = np.bincount(a, w[b], len(w)) + np.bincount(b, w[a], len(w))
        w = np.where(fixed, w, total / np.maximum(near, 1))
    # (a slow start and stop, so neither end of the join shows a crease)
    w = w * w * (3.0 - 2.0 * w)
    # (the head nods back up on the neck, from the poll on)
    y, z = spec["poll"]
    up, on = spec["neck"][2:]
    along = ((p[:, 1] - y) * up + (p[:, 2] - z) * on) / np.hypot(up, on)
    head = ramp(-0.04, 0.08, along) * (neck > 0.9)
    # (kept clear of the whole numbers, which a rounding would make another leg)
    return leg + 0.1 + 0.8 * w[same], np.where(tail > 0, -tail, neck + head)


def swaying(body: bpy.types.Object, spec: dict, which: int) -> tuple[np.ndarray, np.ndarray]:
    p = in_game(points(body.data))
    return ramp(*spec["sways"], p[:, 2]), np.full(len(p), float(which))


def told(low: bpy.types.Object, full: bpy.types.Object, joints: tuple) -> None:
    """The light one's corners given the joints and the smooth shading of the
    full one's nearest."""
    tree = KDTree(len(full.data.vertices))
    for v in full.data.vertices:
        tree.insert(v.co, v.index)
    tree.balance()
    near = [tree.find(v.co)[1] for v in low.data.vertices]
    layer = low.data.uv_layers.new(name="Joints")
    for loop in low.data.loops:
        i = near[loop.vertex_index]
        layer.data[loop.index].uv = (joints[0][i], 1.0 - joints[1][i])
    # (a leg's corners must agree on the leg, or its triangles tear)
    low.data.uv_layers.active_index = 0
    normals = []
    for v in low.data.vertices:
        round_it = [full.data.vertices[i].normal for _, i, _ in tree.find_n(v.co, 12)]
        mean = sum(round_it[1:], round_it[0].copy())
        own = v.normal
        normals.append((mean.normalized() if mean.dot(own) > 0.0 else own))
    low.data.shade_smooth()
    low.data.normals_split_custom_set_from_vertices(normals)


def main(sources: Path, out: Path, names: list[str]) -> None:
    out.mkdir(parents=True, exist_ok=True)
    for name in names or ANIMALS:
        made(name, sources, out)


def made(name: str, sources: Path, out: Path) -> None:
    spec = ANIMALS[name]
    size = spec["picture"]
    bpy.ops.wm.read_factory_settings(use_empty=True)
    scene = bpy.context.scene
    scene.render.engine = "CYCLES"
    scene.cycles.samples = 1
    scene.cycles.device = "CPU"
    scene.render.bake.use_pass_direct = False
    scene.render.bake.use_pass_indirect = False
    scene.render.bake.use_pass_color = True
    fulls, joints, wants = {}, {}, {}
    both = [(name, spec)] + ([("other", spec["with"])] if "with" in spec else [])
    for which, (key, one) in enumerate(both):
        body = brought_in(sources / f"{one.get('sheet', name)}.glb", one.get("at"))
        stood(body, one)
        if "look" in one:
            straightened(body, one)
        fulls[key], wants[key] = body, one
        joints[key] = jointed(body, one) if "hips" in one else swaying(body, one, which)
    if "antlers" in spec:
        one = spec["antlers"]
        body = brought_in(sources / f"{one['sheet']}.glb", one["at"])
        stood(body, one)
        shape = bmesh.new()
        shape.from_mesh(body.data)
        base = one["cut"] * one["size"]
        low = [v for v in shape.verts if v.co.z < base]
        bmesh.ops.delete(shape, geom=low, context="VERTS")
        shape.to_mesh(body.data)
        shape.free()
        x, y, z = one["foot"]
        moved(body.data, points(body.data) + np.array([x, -z, y]))
        fulls["antlers"], wants["antlers"] = body, one
        count = len(body.data.vertices)
        joints["antlers"] = (np.full(count, 0.1), np.full(count, 3.0))
    lows, specs = {}, {}
    for key, full in fulls.items():
        for level, most in enumerate(wants[key]["triangles"]):
            one = f"{key}_{level}"
            # (further off, it's drawn smaller: so is its share of the picture)
            specs[one] = {"triangles": most, "smooth": 180.0, "detail": [1.0, 0.45, 0.2][level]}
            lows[one] = lightened(full, one, specs[one])
    laid_out(lows, specs)
    for low in lows.values():
        material = bpy.data.materials.new(low.name)
        material.use_nodes = True
        material.node_tree.nodes.new("ShaderNodeTexImage").name = "target"
        low.data.materials.clear()
        low.data.materials.append(material)
    skin = np.zeros((size, size))
    for low in lows.values():
        skin = np.maximum(skin, drawn(low, size))
    color = np.zeros((size, size, 3), dtype=np.float32)
    # (what a short reach misses, in a fold or a fin, a longer one finds)
    for reach in (0.03, 0.09):
        image = bpy.data.images.new("color", size, size, float_buffer=True)
        image.colorspace_settings.name = "Non-Color"
        for i, (key, low) in enumerate(lows.items()):
            full = fulls[key.rsplit("_", 1)[0]]
            baked(low, full, "DIFFUSE", image, reach * max(low.dimensions), i == 0, 2)
        found = color.max(axis=2, keepdims=True) > 0.002
        color = np.where(found, color, pixels(image, size))
    skin *= color.max(axis=2) > 0.002
    color = np.where(
        color <= 0.0031308,
        color * 12.92,
        1.055 * np.maximum(color, 1e-6) ** (1 / 2.4) - 0.055,
    )
    color = filled(color, skin[:, :, None])
    Image.fromarray((np.clip(color, 0, 1) * 255 + 0.5).astype(np.uint8)).save(
        out / f"{name}.jpg", quality=90
    )
    bpy.ops.object.select_all(action="DESELECT")
    for key, low in lows.items():
        kind = key.rsplit("_", 1)[0]
        told(low, fulls[kind], joints[kind])
        low.select_set(True)
        print(key, len(low.data.polygons), [round(v, 3) for v in low.dimensions])
    bpy.ops.export_scene.gltf(
        filepath=str(out / f"{name}.glb"), use_selection=True, export_materials="NONE"
    )


if __name__ == "__main__":
    main(Path(sys.argv[1]), Path(sys.argv[2]), sys.argv[3:])
