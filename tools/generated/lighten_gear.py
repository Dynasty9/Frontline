"""Gives each item bake_gear.py made two lighter versions for men further off.

    python tools/generated/lighten_gear.py BAKED_DIR OUT_DIR

Each is cut down and laid out afresh, and its picture is taken from the item's
own: they go in a strip added under the picture. OUT_DIR gets gear_color.jpg,
gear_surface.png, gear.glb (ITEM, ITEM_1 and ITEM_2) and gear_levels.json (how
far each version strays from the item, in metres) for pack_gear.gd.
"""

import json
import sys
from pathlib import Path

import bake_scans
import bpy
import numpy as np
from PIL import Image

# isort: split
import bmesh
from mathutils import Vector
from mathutils.bvhtree import BVHTree

# how much of the item is left in each version, and at the least (triangles)
SHARES = [0.36, 0.18]
LEAST = 60
# the strip is this many squares side by side, and those each version gets
SQUARES = 8
TAKEN = [6, 2]
# a face shows more of its picture than a pouch does
DETAIL = {"head": 1.7, "torso": 1.0, "hips": 1.0}


def corners(obj) -> tuple[np.ndarray, np.ndarray]:
    """Its triangles' corners, and where each lies on the picture."""
    mesh = obj.data
    mesh.calc_loop_triangles()
    at = np.array([[mesh.vertices[v].co[:] for v in t.vertices] for t in mesh.loop_triangles])
    layer = mesh.uv_layers[0].data
    uv = np.array([[layer[i].uv[:] for i in t.loops] for t in mesh.loop_triangles])
    return at, uv


def cut_down(full, name: str, most: int):
    """The item with no more than so many triangles. Loose straps and flaps
    can't be thinned out as they are, so what lies close together is joined
    first, only as much as it takes."""
    joined = full.copy()
    joined.data = full.data.copy()
    near = 0.0005
    while True:
        low = bake_scans.lightened(joined, name, {"triangles": most, "smooth": 180.0})
        if len(low.data.polygons) <= most * 1.1 or near > 0.04:
            bpy.data.objects.remove(joined)
            return low
        bpy.data.objects.remove(low)
        shape = bmesh.new()
        shape.from_mesh(joined.data)
        bmesh.ops.remove_doubles(shape, verts=shape.verts, dist=near)
        shape.to_mesh(joined.data)
        shape.free()
        near *= 1.35


def tree_of(at: np.ndarray) -> BVHTree:
    return BVHTree.FromPolygons(
        [Vector(v) for v in at.reshape(-1, 3)],
        [(i, i + 1, i + 2) for i in range(0, len(at) * 3, 3)],
    )


def faced(low, tree: BVHTree) -> None:
    """Joining turns some triangles over: each back the way the item faces."""
    shape = bmesh.new()
    shape.from_mesh(low.data)
    shape.normal_update()
    over = []
    for face in shape.faces:
        near = tree.find_nearest(face.calc_center_median())
        if near[1].dot(face.normal) < -0.3:
            over.append(face)
    bmesh.ops.reverse_faces(shape, faces=over)
    shape.to_mesh(low.data)
    shape.free()


def shaded(low, tree: BVHTree) -> None:
    """Each corner lit as the item is there. (Where two sheets were joined, the
    mean of both would face nowhere.)"""
    mesh = low.data
    ways = [None] * len(mesh.loops)
    for face in mesh.polygons:
        for i in face.loop_indices:
            near = tree.find_nearest(mesh.vertices[mesh.loops[i].vertex_index].co)
            way = (near[1] + mesh.corner_normals[i].vector).normalized()
            ways[i] = way if way.dot(face.normal) > 0.5 else face.normal.copy()
    mesh.normals_split_custom_set(ways)


def shares_of(spots: np.ndarray, tri: np.ndarray) -> np.ndarray:
    """How much of each corner of its triangle there is at each spot."""
    a, b, c = tri[:, 0], tri[:, 1], tri[:, 2]
    v0, v1, v2 = b - a, c - a, spots - a
    d00, d01, d11 = (v0 * v0).sum(1), (v0 * v1).sum(1), (v1 * v1).sum(1)
    d20, d21 = (v2 * v0).sum(1), (v2 * v1).sum(1)
    under = np.maximum(d00 * d11 - d01 * d01, 1e-20)
    v = (d11 * d20 - d01 * d21) / under
    w = (d00 * d21 - d01 * d20) / under
    return np.stack([1 - v - w, v, w], 1)


def texels(uv: np.ndarray, size: int):
    """Every pixel (row, column) a triangle covers on its square, a little past
    its edges, with its triangle and the corners' shares there."""
    rows, tris, parts = [], [], []
    spots = np.stack([uv[:, :, 0] * size, (1 - uv[:, :, 1]) * size], 2)
    for t, tri in enumerate(spots):
        low = np.clip(np.floor(tri.min(0) - 1.5), 0, size - 1).astype(int)
        high = np.clip(np.ceil(tri.max(0) + 1.5), 1, size).astype(int)
        x, y = np.meshgrid(np.arange(low[0], high[0]), np.arange(low[1], high[1]))
        spot = np.stack([x.ravel() + 0.5, y.ravel() + 0.5], 1)
        part = shares_of(spot, np.broadcast_to(tri, (len(spot), 3, 2)))
        # (past its edges by so many pixels, whatever its size)
        across = abs(np.linalg.det([tri[1] - tri[0], tri[2] - tri[0]]))
        longest = max(np.linalg.norm(tri[i] - tri[i - 1]) for i in range(3))
        slack = min(1.2 * longest / max(across, 1e-6), 0.5)
        inside = part.min(1) > -slack
        rows.append(np.stack([y.ravel(), x.ravel()], 1)[inside])
        tris.append(np.full(inside.sum(), t))
        parts.append(part[inside])
    return np.concatenate(rows), np.concatenate(tris), np.concatenate(parts)


def sampled(picture: np.ndarray, uv: np.ndarray) -> np.ndarray:
    size = np.array([picture.shape[1], picture.shape[0]])
    spot = np.stack([uv[:, 0], 1 - uv[:, 1]], 1) * size
    at = np.clip(spot.astype(int), 0, size - 1)
    return picture[at[:, 1], at[:, 0]]


def shared_out(levels: dict, squares: int) -> list[list[str]]:
    """The versions shared out so every square holds as much skin."""
    held = [0.0] * squares
    out = [[] for _ in range(squares)]
    skin = {k: sum(p.area for p in o.data.polygons) for k, o in levels.items()}
    for key in sorted(skin, key=skin.get, reverse=True):
        least = held.index(min(held))
        held[least] += skin[key]
        out[least].append(key)
    return out


def main(baked: Path, out: Path) -> None:
    items = json.loads((Path(__file__).parent / "gear.json").read_text())["items"]
    color = np.asarray(Image.open(baked / "gear_color.jpg").convert("RGB"))
    surface = np.asarray(Image.open(baked / "gear_surface.png"))
    big = len(color)
    size = big // SQUARES
    coarse = big // len(surface)
    # (what each pixel is seen as when a version is smaller: its own surroundings)
    soft = np.asarray(Image.fromarray(color).reduce(2))
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.gltf(filepath=str(baked / "gear.glb"))
    fulls = {o.name: o for o in bpy.data.objects if o.type == "MESH"}
    for full in fulls.values():
        full.data.transform(full.matrix_world)
        full.matrix_world.identity()
    trees = {name: tree_of(corners(full)[0]) for name, full in fulls.items()}
    strip = np.zeros((size, big, 3), np.float32)
    rough = np.full((size, big), 0.8, np.float32)
    skin = np.zeros((size, big, 1), np.float32)
    astray = {}
    lows = {}
    square = 0
    for level, share in enumerate(SHARES):
        cut = {}
        for name, full in fulls.items():
            have = len(full.data.polygons)
            most = max(round(have * share), LEAST)
            cut[name] = cut_down(full, f"{name}_{level + 1}", most)
            cut[name].data.validate()
            faced(cut[name], trees[name])
            shaded(cut[name], trees[name])
        for names in shared_out(cut, TAKEN[level]):
            detail = {n: {"detail": DETAIL[items[n]["hang"]]} for n in names}
            bake_scans.laid_out({n: cut[n] for n in names}, detail)
            for name in names:
                at, uv = corners(cut[name])
                own_at, own_uv = corners(fulls[name])
                rows, tri, part = texels(uv, size)
                spots = (at[tri] * part[:, :, None]).sum(1)
                mine = tree_of(at)
                off = [mine.find_nearest(v)[3] for v in own_at.mean(1)]
                stray = float(np.percentile(off, 95))
                astray[f"{name}_{level + 1}"] = round(stray, 5)
                # (what's seen from outside there, not a lining behind it)
                out_of = np.cross(at[:, 1] - at[:, 0], at[:, 2] - at[:, 0])
                out_of /= np.maximum(np.linalg.norm(out_of, axis=1), 1e-12)[:, None]
                over = spots + out_of[tri] * stray
                found = []
                for from_, spot, way in zip(over, spots, -out_of[tri], strict=True):
                    hit = trees[name].ray_cast(from_, way, stray * 2.5)
                    if hit[0] is None or hit[1].dot(way) > -0.1:
                        hit = trees[name].find_nearest(spot)
                    found.append(hit)
                near = np.array([f[0][:] for f in found])
                its = np.array([f[2] for f in found])
                there = np.clip(shares_of(near, own_at[its]), 0, 1)
                where = (own_uv[its] * there[:, :, None]).sum(1)
                y, x = rows[:, 0], rows[:, 1] + square * size
                strip[y, x] = sampled(soft, where)
                rough[y, x] = sampled(surface, where)[:, 3] / 255.0
                skin[y, x] = 1.0
                layer = cut[name].data.uv_layers[0].data
                for spot in layer:
                    u, v = spot.uv
                    spot.uv = ((u + square) / SQUARES, v / (SQUARES + 1))
                lows[f"{name}_{level + 1}"] = cut[name]
            square += 1
    for full in fulls.values():
        for spot in full.data.uv_layers[0].data:
            spot.uv.y = (spot.uv.y * SQUARES + 1) / (SQUARES + 1)
    for s in range(SQUARES):
        here = slice(s * size, (s + 1) * size)
        both = np.dstack([strip[:, here], rough[:, here]])
        both = bake_scans.filled(both, skin[:, here])
        strip[:, here], rough[:, here] = both[:, :, :3], both[:, :, 3]
    out.mkdir(parents=True, exist_ok=True)
    under = np.clip(strip + 0.5, 0, 255).astype(np.uint8)
    Image.fromarray(np.vstack([color, under])).save(out / "gear_color.jpg", quality=92)
    flat = np.full((size, big, 4), (128, 128, 255, 0), np.uint8)
    flat[:, :, 3] = np.clip(rough * 255 + 0.5, 0, 255)
    flat = flat[::coarse, ::coarse]
    Image.fromarray(np.vstack([surface, flat])).save(out / "gear_surface.png")
    (out / "gear_levels.json").write_text(json.dumps(astray, indent=1))
    bpy.ops.object.select_all(action="DESELECT")
    for low in [*fulls.values(), *lows.values()]:
        low.select_set(True)
    bpy.ops.export_scene.gltf(
        filepath=str(out / "gear.glb"), use_selection=True, export_materials="NONE"
    )
    for name in fulls:
        both = [f"{name}_{n + 1}" for n in range(len(SHARES))]
        print(name, [(len(lows[b].data.polygons), astray[b]) for b in both])


if __name__ == "__main__":
    main(Path(sys.argv[1]), Path(sys.argv[2]))
