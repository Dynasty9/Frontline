"""Bakes sheets of generated objects into one textured set for the game.

Run with Blender's Python module (pip install bpy numpy pillow):

    python tools/generated/bake_scans.py SET SOURCES_DIR OUT_DIR

SET names a set in scans.json, which lists its sheets: each SOURCES_DIR/SHEET.glb
is several objects made together, standing apart from each other. For each
object the set says:

    at          where its middle lies on the sheet (x, y)
    size        its longest side in the game (metres), or `tall` its height
    turn        degrees about the upright
    tip         degrees about the x axis, then the y axis, to stand it up
    triangles   how many it may have
    smooth      the sharpest corner shaded round, in degrees (50)
    detail      its share of the picture for its size, against the others
    plain       hues (a colour) taken out of its paint, so the game can give
                it another colour: that paint comes out a light grey
    centred     true to put its middle at the origin, not its foot
    unit        true to fill a box one metre each way (the game stretches it)

A scan with a file of its own says, instead of `at`:

    file        its .gltf in SOURCES_DIR
    meshes      which of the file's meshes make it (all of them)
    above       what lies lower than this is left out (metres, as it was made)
    box         true to draw it on a plain box round its sides instead of on
                its own shape cut down: a case whose grilles are fine as paint
    holes       true where its picture is white between a grille's wires, which
                was cut out by a mask: they come out dark
    dull        how rough it is where it's smoothest (0 to 1)

and keeps the size it was made at unless it's given one.

OUT_DIR gets SET_color.jpg and SET_surface.png (normal and roughness, as the
town's surfaces have them) for assets/scans, and SET.glb for pack_scans.gd.
"""

import json
import sys
from pathlib import Path

import bpy
import numpy as np
from PIL import Image

# isort: split
# (Blender's own modules are there only once bpy is loaded)
import bmesh
from mathutils import Matrix

SETS = json.loads((Path(__file__).parent / "scans.json").read_text())


def pieces(mesh: bpy.types.Mesh) -> list[list[int]]:
    """The corners of each object on a sheet, by what is joined to what."""
    shape = bmesh.new()
    shape.from_mesh(mesh)
    shape.verts.ensure_lookup_table()
    # (corners split along the picture's seams count as one)
    twin = {}
    for vert in shape.verts:
        twin.setdefault(tuple(round(v, 5) for v in vert.co), []).append(vert)
    left = set(shape.verts)
    out = []
    while left:
        edge = [left.pop()]
        piece = []
        while edge:
            vert = edge.pop()
            piece.append(vert.index)
            near = [e.other_vert(vert) for e in vert.link_edges]
            for other in near + twin[tuple(round(v, 5) for v in vert.co)]:
                if other in left:
                    left.remove(other)
                    edge.append(other)
        out.append(piece)
    shape.free()
    return out


def taken_apart(path: Path, objects: dict) -> dict[str, bpy.types.Object]:
    """A sheet's objects by name, each given whatever lies nearest its place."""
    bpy.ops.import_scene.gltf(filepath=str(path))
    sheet = next(o for o in bpy.context.selected_objects if o.type == "MESH")
    bpy.ops.object.select_all(action="DESELECT")
    sheet.data.transform(sheet.matrix_world)
    sheet.matrix_world = Matrix()
    flat = np.empty(len(sheet.data.vertices) * 3)
    sheet.data.vertices.foreach_get("co", flat)
    points = flat.reshape(-1, 3)
    names = list(objects)
    owner = np.empty(len(points), dtype=int)
    for piece in pieces(sheet.data):
        middle = (points[piece].min(0) + points[piece].max(0))[:2] / 2
        far = [np.hypot(*(middle - objects[name]["at"])) for name in names]
        # (an object the set doesn't name is left out)
        owner[piece] = int(np.argmin(far)) if min(far) < 0.12 else -1
    out = {}
    for i, name in enumerate(names):
        part = sheet.copy()
        part.data = sheet.data.copy()
        part.name = name + "_full"
        bpy.context.collection.objects.link(part)
        shape = bmesh.new()
        shape.from_mesh(part.data)
        gone = [v for v in shape.verts if owner[v.index] != i]
        bmesh.ops.delete(shape, geom=gone, context="VERTS")
        shape.to_mesh(part.data)
        shape.free()
        out[name] = part
    bpy.data.objects.remove(sheet)
    return out


def whole(path: Path, name: str, spec: dict) -> bpy.types.Object:
    """An object from a file of its own, its meshes joined."""
    before = set(bpy.data.objects)
    bpy.ops.import_scene.gltf(filepath=str(path))
    new = [o for o in bpy.data.objects if o not in before]
    wanted = spec.get("meshes")
    mine = [o for o in new if o.type == "MESH" and (not wanted or o.name in wanted)]
    bpy.ops.object.select_all(action="DESELECT")
    for o in mine:
        o.data = o.data.copy()
        o.data.transform(o.matrix_world)
        o.parent = None
        o.matrix_world = Matrix()
        o.select_set(True)
    bpy.context.view_layer.objects.active = mine[0]
    if len(mine) > 1:
        bpy.ops.object.join()
    part = mine[0]
    part.name = name + "_full"
    for o in new:
        if o not in mine:
            bpy.data.objects.remove(o)
    if "above" in spec:
        shape = bmesh.new()
        shape.from_mesh(part.data)
        gone = [v for v in shape.verts if v.co.z < spec["above"]]
        bmesh.ops.delete(shape, geom=gone, context="VERTS")
        shape.to_mesh(part.data)
        shape.free()
    # (bare metal has no colour of its own to a baker: it's taken as paint; what
    # has no picture is black plastic)
    for material in part.data.materials:
        for node in material.node_tree.nodes:
            if node.type == "BSDF_PRINCIPLED":
                metal = node.inputs["Metallic"]
                for link in list(metal.links):
                    material.node_tree.links.remove(link)
                metal.default_value = 0.0
                if not node.inputs["Base Color"].links:
                    node.inputs["Base Color"].default_value = (0.02, 0.02, 0.02, 1.0)
    return part


def placed(part: bpy.types.Object, spec: dict) -> None:
    """Turned, sized and stood on the ground, its middle over the origin."""
    turn = Matrix.Rotation(np.radians(spec.get("turn", 0.0)), 4, "Z")
    across, along = spec.get("tip", [0.0, 0.0])
    tip = Matrix.Rotation(np.radians(across), 4, "X") @ Matrix.Rotation(
        np.radians(along), 4, "Y"
    )
    part.data.transform(turn @ tip)
    flat = np.empty(len(part.data.vertices) * 3)
    part.data.vertices.foreach_get("co", flat)
    points = flat.reshape(-1, 3)
    low, high = points.min(0), points.max(0)
    span = high - low
    if spec.get("unit"):
        scale = 1.0 / span
        foot = (low + high) / 2
    else:
        side = span[2] if "tall" in spec else span.max()
        scale = np.full(3, spec.get("tall", spec.get("size", side)) / side)
        foot = (low + high) / 2
        if not spec.get("centred"):
            foot[2] = low[2]
    part.data.vertices.foreach_set("co", ((points - foot) * scale).ravel())
    part.data.update()


def _box(low: np.ndarray, high: np.ndarray) -> tuple[list, list, list]:
    ends = (low, high)
    corners = [(x[0], y[1], z[2]) for z in ends for y in ends for x in ends]
    faces = [(4, 5, 7, 6), (0, 1, 5, 4), (1, 3, 7, 5), (3, 2, 6, 7), (2, 0, 4, 6)]
    return corners, [], faces


def shaded(name: str, dark: float) -> bpy.types.Material:
    """A flat grey of its own."""
    out = bpy.data.materials.new(name)
    out.use_nodes = True
    paint = out.node_tree.nodes["Principled BSDF"]
    paint.inputs["Base Color"].default_value = (dark, dark, dark, 1.0)
    paint.inputs["Roughness"].default_value = 0.9
    return out


def boxed(full: bpy.types.Object, name: str) -> bpy.types.Object:
    """A plain box on the object's sides (where nearly all of its skin lies
    between), without the side it stands on. The object gets a dark inside, so
    its grilles aren't seen through to the back of its other side."""
    middles = np.array([p.center for p in full.data.polygons])
    areas = np.array([p.area for p in full.data.polygons])
    low, high = np.zeros(3), np.zeros(3)
    for axis in range(3):
        order = np.argsort(middles[:, axis])
        held = np.cumsum(areas[order]) / areas.sum()
        low[axis] = middles[order[np.searchsorted(held, 0.02)], axis]
        high[axis] = middles[order[np.searchsorted(held, 0.98)], axis]
    inside = 0.03
    dark = bpy.data.meshes.new(name + "_inside")
    dark.from_pydata(*_box(low + inside, high - inside))
    dark.materials.append(shaded(name + "_inside", 0.012))
    core = bpy.data.objects.new(name + "_inside", dark)
    bpy.context.collection.objects.link(core)
    bpy.ops.object.select_all(action="DESELECT")
    core.select_set(True)
    full.select_set(True)
    bpy.context.view_layer.objects.active = full
    bpy.ops.object.join()
    mesh = bpy.data.meshes.new(name)
    mesh.from_pydata(*_box(low, high))
    out = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(out)
    return out


def lightened(full: bpy.types.Object, name: str, spec: dict) -> bpy.types.Object:
    """The object cut down to so many triangles, laid out afresh."""
    if "box" in spec:
        return boxed(full, name)
    triangles = spec["triangles"]
    low = full.copy()
    low.data = full.data.copy()
    low.name = name
    bpy.context.collection.objects.link(low)
    shape = bmesh.new()
    shape.from_mesh(low.data)
    bmesh.ops.remove_doubles(shape, verts=shape.verts, dist=1e-5)
    shape.to_mesh(low.data)
    shape.free()
    low.data.attributes.remove(low.data.attributes["custom_normal"]) if (
        "custom_normal" in low.data.attributes
    ) else None
    bpy.ops.object.select_all(action="DESELECT")
    low.select_set(True)
    bpy.context.view_layer.objects.active = low
    for _ in range(3):
        have = sum(len(p.vertices) - 2 for p in low.data.polygons)
        if have <= triangles:
            break
        cut = low.modifiers.new("cut", "DECIMATE")
        cut.ratio = triangles / have
        cut.use_collapse_triangulate = True
        bpy.ops.object.modifier_apply(modifier=cut.name)
    bpy.ops.object.shade_smooth_by_angle(angle=np.radians(spec.get("smooth", 50.0)))
    if low.modifiers:
        for modifier in list(low.modifiers):
            bpy.ops.object.modifier_apply(modifier=modifier.name)
    return low


def laid_out(lows: dict[str, bpy.types.Object], specs: dict) -> None:
    """Every object's skin unrolled onto the one picture they share."""
    for name, low in lows.items():
        while low.data.uv_layers:
            low.data.uv_layers.remove(low.data.uv_layers[0])
        low.data.uv_layers.new(name="UVMap")
        bpy.ops.object.select_all(action="DESELECT")
        low.select_set(True)
        bpy.context.view_layer.objects.active = low
        bpy.ops.object.mode_set(mode="EDIT")
        bpy.ops.mesh.select_all(action="SELECT")
        bpy.ops.uv.smart_project(
            angle_limit=np.radians(66.0), island_margin=0.0, correct_aspect=True
        )
        bpy.ops.uv.select_all(action="SELECT")
        bpy.ops.uv.average_islands_scale()
        bpy.ops.object.mode_set(mode="OBJECT")
        # (as many pixels to the metre as the others, times its share)
        layer = low.data.uv_layers[0].data
        flat = np.empty(len(layer) * 2)
        layer.foreach_get("uv", flat)
        uv = flat.reshape(-1, 2)
        on_skin = sum(p.area for p in low.data.polygons)
        on_picture = 0.0
        for p in low.data.polygons:
            a, b, c = (uv[i] for i in list(p.loop_indices)[:3])
            on_picture += abs(np.linalg.det([b - a, c - a])) / 2
        share = np.sqrt(on_skin / on_picture) * specs[name].get("detail", 1.0)
        layer.foreach_set("uv", (uv * share).ravel())
    bpy.ops.object.select_all(action="DESELECT")
    for low in lows.values():
        low.select_set(True)
    bpy.ops.object.mode_set(mode="EDIT")
    bpy.ops.mesh.select_all(action="SELECT")
    bpy.ops.uv.select_all(action="SELECT")
    bpy.ops.uv.pack_islands(rotate=True, scale=True, margin=0.004, margin_method="ADD")
    bpy.ops.object.mode_set(mode="OBJECT")


def baked(
    low, full, kind: str, image, reach: float, first: bool, margin: int = 8
) -> None:
    node = low.data.materials[0].node_tree.nodes["target"]
    node.image = image
    low.data.materials[0].node_tree.nodes.active = node
    bake = bpy.context.scene.render.bake
    bake.use_selected_to_active = True
    bake.use_clear = first
    bake.cage_extrusion = reach
    bake.max_ray_distance = reach * 2.5
    bake.margin = margin
    bpy.ops.object.select_all(action="DESELECT")
    full.select_set(True)
    low.select_set(True)
    bpy.context.view_layer.objects.active = low
    bpy.ops.object.bake(type=kind)


def pixels(image, size: int) -> np.ndarray:
    out = np.empty(size * size * 4, dtype=np.float32)
    image.pixels.foreach_get(out)
    return out.reshape(size, size, 4)[::-1, :, :3].copy()


def filled(picture: np.ndarray, skin: np.ndarray) -> np.ndarray:
    """The gaps between the pieces filled with the colour round them, so none
    of it bleeds dark into them far off."""
    if len(picture) <= 1:
        return picture
    half = len(picture) // 2

    def shrunk(v: np.ndarray) -> np.ndarray:
        return v.reshape(half, 2, half, 2, -1).mean(axis=(1, 3))

    weight = shrunk(skin)
    small = shrunk(picture * skin) / np.maximum(weight, 1e-6)
    small = filled(small, np.minimum(weight * 4.0, 1.0))
    return picture * skin + small.repeat(2, 0).repeat(2, 1) * (1.0 - skin)


def bleached(color: np.ndarray, mine: np.ndarray, paint: str) -> None:
    """Takes one paint's colour out of an object's skin: what's as saturated
    and of its hue comes out light grey, keeping its scuffs and shading."""
    want = np.array([int(paint[i : i + 2], 16) for i in (1, 3, 5)]) / 255.0
    way = want - want.mean()
    way /= np.linalg.norm(way)
    grey = color.mean(axis=2)
    off = color - grey[:, :, None]
    like = (off @ way) / np.maximum(grey, 0.02)
    part = np.clip((like - 0.04) / 0.12, 0.0, 1.0) * mine
    lit = grey / max(np.median(grey[(part > 0.7)]), 0.02) * 0.62
    color += (np.clip(lit, 0, 1)[:, :, None] - color) * part[:, :, None]


def main(name: str, sources: Path, out: Path) -> None:
    made = SETS[name]
    bpy.ops.wm.read_factory_settings(use_empty=True)
    fulls, specs = {}, {}
    for sheet, objects in made["sheets"].items():
        single = {k: v for k, v in objects.items() if "file" in v}
        fulls.update({k: whole(sources / v["file"], k, v) for k, v in single.items()})
        if len(single) < len(objects):
            fulls.update(taken_apart(sources / f"{sheet}.glb", objects))
        specs.update(objects)
    for key, full in fulls.items():
        placed(full, specs[key])
    bake_set(name, fulls, specs, made["picture"], out)


def bake_set(name: str, fulls: dict, specs: dict, size: int, out: Path) -> None:
    """The objects, each already where it goes, cut down onto one picture."""
    scene = bpy.context.scene
    scene.render.engine = "CYCLES"
    scene.cycles.samples = 1
    scene.cycles.device = "CPU"
    scene.render.bake.use_pass_direct = False
    scene.render.bake.use_pass_indirect = False
    scene.render.bake.use_pass_color = True
    lows = {key: lightened(full, key, specs[key]) for key, full in fulls.items()}
    laid_out(lows, specs)
    for low in lows.values():
        material = bpy.data.materials.new(low.name)
        material.use_nodes = True
        node = material.node_tree.nodes.new("ShaderNodeTexImage")
        node.name = "target"
        low.data.materials.clear()
        low.data.materials.append(material)
    maps = {}
    for kind in ("DIFFUSE", "NORMAL", "ROUGHNESS"):
        image = bpy.data.images.new(kind, size, size, float_buffer=True)
        image.colorspace_settings.name = "Non-Color"
        for i, (key, low) in enumerate(lows.items()):
            reach = 0.03 * max(low.dimensions)
            baked(low, fulls[key], kind, image, reach, i == 0)
        maps[kind] = pixels(image, size)
    color = maps["DIFFUSE"]
    # (where a ray found nothing the skin is black: filled in like a gap)
    hit = np.asarray(color.max(axis=2) > 0.002, np.float32)
    color = np.where(
        color <= 0.0031308,
        color * 12.92,
        1.055 * np.maximum(color, 1e-6) ** (1 / 2.4) - 0.055,
    )
    skin = np.zeros((size, size))
    for key, low in lows.items():
        mine = drawn(low, size)
        skin = np.maximum(skin, mine)
        if specs[key].get("holes"):
            color[(color.min(axis=2) > 0.88) & (mine > 0)] = 0.1
        if "plain" in specs[key]:
            bleached(color, mine, specs[key]["plain"])
        if "dull" in specs[key]:
            rough = maps["ROUGHNESS"][mine > 0]
            maps["ROUGHNESS"][mine > 0] = np.maximum(rough, specs[key]["dull"])
    skin *= hit
    color = filled(color, skin[:, :, None])
    surface = np.dstack([maps["NORMAL"], maps["ROUGHNESS"][:, :, 0]])
    surface = filled(surface, skin[:, :, None])
    out.mkdir(parents=True, exist_ok=True)
    Image.fromarray((np.clip(color, 0, 1) * 255 + 0.5).astype(np.uint8)).save(
        out / f"{name}_color.jpg", quality=92
    )
    half = Image.fromarray((np.clip(surface, 0, 1) * 255 + 0.5).astype(np.uint8))
    half.resize((size // 2, size // 2), Image.Resampling.BOX).save(
        out / f"{name}_surface.png"
    )
    bpy.ops.object.select_all(action="DESELECT")
    for low in lows.values():
        low.select_set(True)
    bpy.ops.export_scene.gltf(
        filepath=str(out / f"{name}.glb"),
        use_selection=True,
        export_materials="NONE",
    )
    for key, low in lows.items():
        print(key, len(low.data.polygons), [round(v, 3) for v in low.dimensions])


def drawn(low: bpy.types.Object, size: int) -> np.ndarray:
    """1 where the object's skin lies on the picture, a little past its edges."""
    from PIL import ImageDraw, ImageFilter

    mask = Image.new("L", (size, size))
    pen = ImageDraw.Draw(mask)
    layer = low.data.uv_layers[0].data
    for p in low.data.polygons:
        spots = [layer[i].uv for i in p.loop_indices]
        pen.polygon([(u * size, (1 - v) * size) for u, v in spots], fill=255)
    return np.asarray(mask.filter(ImageFilter.MaxFilter(9)), np.float32) / 255.0


if __name__ == "__main__":
    main(sys.argv[1], Path(sys.argv[2]), Path(sys.argv[3]))
