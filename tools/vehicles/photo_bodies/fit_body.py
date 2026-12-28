"""Fits a generated vehicle body to the game's model of it and bakes its textures.

Run with Blender's Python module (pip install bpy pillow numpy):

    python tools/vehicles/photo_bodies/fit_body.py BODY SOURCE.glb OUT_DIR

SOURCE.glb is the body as it was generated: 1 unit long, nose along +X, Z up.
BODY names it in bodies.json, which says, in the generated mesh's units unless
it says otherwise:

    turn            quarter turns (left, seen from above) that point its nose
                    along +X, if it came facing elsewhere; the rest is said as
                    it lies then
    length, height  where its landmarks (axles, sills, roof) lie in the
                    generated mesh and in the game (metres, z and y)
    width           how much its width is scaled
    triangles       how many the full body may have
    size            width of the colour picture (the other two are half that)
    paint           how light its paint starts, and is surely paint
    even            true where the paint came lit from above, pale on top and dark
                    below: that light is taken back out of it
    lean            how far aside its middle came along its length, as pairs of
                    where and how far, to be straightened
    shade           how much of its brightness the picture keeps
    pitch           how much it rises toward the nose for each unit forward, if
                    it came nose down
    vivid           from what saturation a colour is rust or a lamp, not paint
    coloured        where the paint is the one bright colour on it, from what
                    saturation a colour is that paint, and is surely it; it
                    is then given one hue, so it takes any other cleanly
    matt            how much duller its finish is than it came, 0 to 1
    keep            boxes in the game's metres (x either side) that never take
                    the vehicle's colour
    dark            boxes, likewise, whose windows came as pale solid panels, made
                    dark glass where they are
    panes           windows that came as solid panels, as an axis they face and
                    a box, taken out so they can be glazed
    clear           boxes whose glass came as painted sheets, taken out wherever
                    the skin there isn't the paint's olive or sand
    cut             boxes the game has parts of its own for (axles, an aerial)
    glass           what to glaze: "front" and "back" as half the width and the
                    height at the foot, then at the top; "sides" and "windows"
                    (the ones a panel van has none of) as corners seen from the
                    side; "roof" as half its width and where it starts and ends
                    along the body; "canopy" as boxes round a cockpit glazed all
                    over, whose panes are one sheet just under its outermost
                    shape, seen wherever its frames leave a gap. Corners lie just outside the opening, on its frame,
                    which is where the pane's depth is read from.

The body is moved onto its landmarks, lightened, given new UVs in large pieces
(the generated ones are thousands of scraps, which bleed into each other at a
distance) and its colour, normals and roughness are baked across. OUT_DIR gets
body_color.jpg, body_normal.png and body_surface.jpg (occlusion, roughness, and
how far the paint takes the vehicle's own colour), to copy to
assets/vehicles/BODY, and for pack_body.gd body.glb, with LEVELS lighter
versions for the distance on the same UVs, each named for how far (in metres)
it strays from the full one, and glass.json.
"""

import json
import sys
from pathlib import Path

import bpy
import numpy as np
from PIL import Image

SIZE = 2048
LEVELS = [0.5, 0.25, 0.1, 0.035]  # shares of the full body's triangles
# metres: how far off the body a level may lie
STRAY = 0.14
BODIES = json.loads((Path(__file__).parent / "bodies.json").read_text())


def along(values: np.ndarray, marks: list[list[float]]) -> np.ndarray:
    """Values carried from the generated body's landmarks to the game's."""
    was, now = np.array(sorted(marks)).T
    out = np.interp(values, was, now)
    first = (now[1] - now[0]) / (was[1] - was[0])
    last = (now[-1] - now[-2]) / (was[-1] - was[-2])
    out = np.where(values < was[0], now[0] + (values - was[0]) * first, out)
    return np.where(values > was[-1], now[-1] + (values - was[-1]) * last, out)


def fit(co: np.ndarray, body: dict) -> np.ndarray:
    """The generated body's points as the game has them, in Blender's axes."""
    z = along(co[:, 0], body["length"])
    y = along(co[:, 2], body["height"])
    return np.stack([-co[:, 1] * body["width"], -z, y], axis=1)


def points(mesh: bpy.types.Mesh) -> np.ndarray:
    flat = np.empty(len(mesh.vertices) * 3)
    mesh.vertices.foreach_get("co", flat)
    return flat.reshape(-1, 3)


def bake(
    low: bpy.types.Object, high: bpy.types.Object, kind: str, image: bpy.types.Image
) -> np.ndarray:
    """One map of the generated body baked onto the light one's UVs."""
    material = low.data.materials[0]
    node = material.node_tree.nodes["target"]
    node.image = image
    material.node_tree.nodes.active = node
    scene = bpy.context.scene
    scene.render.bake.use_selected_to_active = True
    scene.render.bake.cage_extrusion = 0.02
    scene.render.bake.max_ray_distance = 0.05
    scene.render.bake.margin = 12
    bpy.ops.object.select_all(action="DESELECT")
    high.select_set(True)
    low.select_set(True)
    bpy.context.view_layer.objects.active = low
    bpy.ops.object.bake(type=kind)
    out = np.empty(SIZE * SIZE * 4, dtype=np.float32)
    image.pixels.foreach_get(out)
    return out.reshape(SIZE, SIZE, 4)[::-1, :, :3]


def paint_mask(color: np.ndarray, at: np.ndarray, body: dict) -> np.ndarray:
    """1 on the paint, 0 on rust, black trim, lamps and bare metal."""
    high = color.max(axis=2)
    low = color.min(axis=2)
    saturation = (high - low) / np.maximum(high, 1e-4)
    warm = color[:, :, 0] - color[:, :, 2]
    coloured = body.get("coloured")

    def step(a: float, b: float, v: np.ndarray) -> np.ndarray:
        t = np.clip((v - a) / (b - a), 0.0, 1.0)
        return t * t * (3.0 - 2.0 * t)

    mask = step(*body["paint"], high) * (
        1.0 - step(*body.get("vivid", [0.26, 0.45]), saturation)
    )
    # (grey is trim, unless it's too light to be anything but shining paint)
    warmth = warm / np.maximum(high, 1e-4)
    mask = mask * np.maximum(step(0.015, 0.045, warmth), step(0.66, 0.78, high))
    if coloured:
        mask = step(*body["paint"], high) * step(*coloured, saturation)
    for box in body.get("keep", []):
        mask[inside(at, box)] = 0.0
    return mask


def even_out(color: np.ndarray, mask: np.ndarray, at: np.ndarray, way: np.ndarray):
    """Takes out of the paint the light it was pictured in: how its colour goes
    with which way it faces and how high it lies. The mask gains the paint that
    light hid from it: bleached to grey on top, nearly black underneath."""
    side, along_, up = np.moveaxis(way * 2.0 - 1.0, 2, 0)
    high = color.max(axis=2)
    warm = color[:, :, 0] - color[:, :, 2]
    bleached = np.clip((up - 0.2) * 4, 0, 1) * np.clip((high - 0.24) * 10, 0, 1)
    bleached *= np.clip(1.0 + warm * 30, 0, 1)
    shaded = np.clip((-up - 0.3) * 4, 0, 1) * np.clip((high - 0.04) * 20, 0, 1)
    shaded *= np.clip((warm / np.maximum(high, 1e-4) - 0.1) * 10, 0, 1)
    np.maximum(mask, np.maximum(bleached, shaded), out=mask)
    height = at[:, :, 2] / 4.0
    terms = np.stack(
        [np.ones_like(up), up, up * up, up**3, height, height**2, np.abs(side), along_],
        2,
    )
    paint = mask > 0.8
    seen = np.maximum(color, 0.02)
    rows = terms[paint]
    for band in range(3):
        value = np.log(seen[:, :, band])
        fitted, *_ = np.linalg.lstsq(rows[::7], value[paint][::7], rcond=None)
        light = np.tensordot(terms, fitted, 1)
        light = np.clip(light - np.median(light[paint]), -1.2, 0.8)
        color[:, :, band] *= np.exp(-light * mask)


def inside(at: np.ndarray, box: list[list[float]]) -> np.ndarray:
    """Where a box in the game's metres, x either side, holds the point baked."""
    place = np.dstack([np.abs(at[:, :, 0]), at[:, :, 2], -at[:, :, 1]])
    return np.all((place > box[0]) & (place < box[1]), axis=2)


def darken_panes(color: np.ndarray, surface: np.ndarray, at: np.ndarray, body: dict):
    """Windows painted on as pale sheets made dark, shining glass."""
    warm = color[:, :, 0] - color[:, :, 2]
    for box in body.get("dark", []):
        pane = inside(at, box) & (warm < 0.02)
        color[pane] = color[pane] * 0.12 + 0.03
        surface[pane] = [1.0, 0.08, 0.0]


def cut_panes(mesh: bpy.types.Mesh, panes: list[dict]) -> None:
    """Takes out windows that came as solid panels."""
    if not panes:
        return
    import bmesh  # (there only once bpy is loaded)
    from mathutils.kdtree import KDTree

    shape = bmesh.new()
    shape.from_mesh(mesh)
    gone = [
        face
        for face in shape.faces
        for pane in panes
        if abs(face.normal[pane["axis"]]) > 0.85
        and all(
            a < v < b
            for a, b, v in zip(*pane["box"], face.calc_center_median(), strict=True)
        )
    ]
    gone = list(set(gone))
    was = KDTree(len(gone))
    for i, face in enumerate(gone):
        was.insert(face.calc_center_median(), i)
    was.balance()
    bmesh.ops.delete(shape, geom=gone, context="FACES")
    # the crumbs a rough pane leaves hanging in its opening
    left = set(shape.verts)
    crumbs = []
    while left:
        piece, edge = [], [left.pop()]
        while edge:
            corner = edge.pop()
            piece.append(corner)
            for link in corner.link_edges:
                other = link.other_vert(corner)
                if other in left:
                    left.remove(other)
                    edge.append(other)
        span = np.ptp([v.co for v in piece], axis=0).max()
        if span < 0.04 and was.find(piece[0].co)[2] < 0.03:
            crumbs += piece
    bmesh.ops.delete(shape, geom=crumbs, context="VERTS")
    shape.to_mesh(mesh)
    shape.free()


def clear_panes(high: bpy.types.Object, boxes: list) -> None:
    """Takes out the glass painted on the skin in the boxes, by its colour."""
    if not boxes:
        return
    from mathutils.bvhtree import BVHTree

    mesh = high.data
    picture = next(
        n.image
        for n in mesh.materials[0].node_tree.nodes
        if n.type == "TEX_IMAGE" and n.image.name.startswith("Color")
    )
    wide, tall = picture.size
    color = np.empty(wide * tall * 4, dtype=np.float32)
    picture.pixels.foreach_get(color)
    color = color.reshape(tall, wide, 4)
    tree = BVHTree.FromPolygons(
        points(mesh).tolist(), [p.vertices[:] for p in mesh.polygons]
    )
    import bmesh  # (there only once bpy is loaded)

    shape = bmesh.new()
    shape.from_mesh(mesh)
    layer = shape.loops.layers.uv.active
    gone = []
    for face in shape.faces:
        at = face.calc_center_median()
        if not any(
            all(a < v < b for a, b, v in zip(*box, at, strict=True)) for box in boxes
        ):
            continue
        u, v = np.mean([loop[layer].uv[:] for loop in face.loops], axis=0)
        r, _, b, _ = color[int(v % 1 * tall) % tall, int(u % 1 * wide) % wide]
        if (r - b) > 0.09 * max(r, 0.05):
            continue
        if tree.ray_cast(at + face.normal * 0.003, face.normal, 0.3)[0] is None:
            gone.append(face)
    bmesh.ops.delete(shape, geom=gone, context="FACES")
    shape.to_mesh(mesh)
    shape.free()


def boxed(mesh: bpy.types.Mesh, boxes: list) -> None:
    """Takes out everything inside the boxes."""
    if not boxes:
        return
    import bmesh  # (there only once bpy is loaded)

    shape = bmesh.new()
    shape.from_mesh(mesh)
    # (cut along the boxes' sides first, for a clean edge)
    for first, last in boxes:
        for axis in range(3):
            for end, way in ((first, -1.0), (last, 1.0)):
                facing = [0.0, 0.0, 0.0]
                facing[axis] = way
                near = [
                    face
                    for face in shape.faces
                    if all(
                        max(v.co[i] for v in face.verts) > first[i]
                        and min(v.co[i] for v in face.verts) < last[i]
                        for i in range(3)
                    )
                ]
                parts = {*near}
                for face in near:
                    parts.update(face.edges, face.verts)
                bmesh.ops.bisect_plane(
                    shape, geom=list(parts), plane_co=end, plane_no=facing
                )
    gone = [
        face
        for face in shape.faces
        if any(
            all(
                a < v < b
                for a, b, v in zip(*box, face.calc_center_median(), strict=True)
            )
            for box in boxes
        )
    ]
    bmesh.ops.delete(shape, geom=gone, context="FACES")
    shape.to_mesh(mesh)
    shape.free()


def depth_of(tree: "BVHTree", rim: np.ndarray, axis: int, way: float) -> np.ndarray:  # noqa: F821
    """How deep a window lies, as a curve a + b v + c u + d u2 over its face,
    from what the rays through its rim meet (a mirror or wiper in the way of
    some of them left out)."""
    rows, depths = [], []
    for u, v in rim:
        start, to = [u, v], [0.0, 0.0]
        start.insert(axis, way * 9.0)
        to.insert(axis, -way)
        hit = tree.ray_cast(start, to)[0]
        if hit is not None:
            rows.append([1.0, v, u, u * u])
            depths.append(hit[axis])
    rows, depths = np.array(rows), np.array(depths)
    pick = np.random.default_rng(1)
    # (flat, unless more of the rim agrees that a side leans in along its
    # length, or that a windscreen bends, alike on both sides)
    best, terms = np.zeros(len(rows), dtype=bool), [0]
    for some_terms in ([0, 1], [0, 1, 2 if axis == 0 else 3]):
        for _ in range(400):
            some = pick.choice(len(rows), len(some_terms) + 1, replace=False)
            curve = np.linalg.lstsq(
                rows[some][:, some_terms], depths[some], rcond=None
            )[0]
            if len(curve) == 3 and abs(curve[2]) > 0.6:  # (no glass bends so)
                continue
            near = np.abs(rows[:, some_terms] @ curve - depths) < 0.02
            if near.sum() > best.sum():
                best, terms = near, some_terms
    curve = np.zeros(4)
    curve[terms] = np.linalg.lstsq(rows[best][:, terms], depths[best], rcond=None)[0]
    return curve


def glaze(high: bpy.types.Object, body: dict) -> dict:
    """The panes, in the game's metres: each a grid of two rows of corners."""
    from mathutils.bvhtree import BVHTree

    tree = BVHTree.FromPolygons(
        points(high.data).tolist(), [p.vertices[:] for p in high.data.polygons]
    )
    glass = body.get("glass", {})
    faces = []
    for name, way in (("front", 1.0), ("back", -1.0)):
        if name in glass:
            (w0, v0), (w1, v1) = glass[name]
            corners = np.array([[-w0, v0], [w0, v0], [w1, v1], [-w1, v1]])
            corners = corners * [body["width"], 1.0]
            corners[:, 1] = along(corners[:, 1], body["height"])
            faces.append(("cab", corners, 1, way, 4))
    if "roof" in glass:
        # (seen from above: half its width, where it starts and ends)
        w, first, last = glass["roof"]
        ends = -along(np.array([first, last]), body["length"])
        w = w * body["width"]
        corners = np.array([[-w, ends[0]], [w, ends[0]], [w, ends[1]], [-w, ends[1]]])
        faces.append(("cab", corners, 2, 1.0, 1))
    for name in ("sides", "windows"):
        for pane in glass.get(name, []):
            corners = np.array(pane, dtype=float)
            corners = np.stack(
                [
                    -along(corners[:, 0], body["length"]),
                    along(corners[:, 1], body["height"]),
                ],
                axis=1,
            )
            for way in (1.0, -1.0):
                faces.append(
                    ("windows" if name == "windows" else "cab", corners, 0, way, 1)
                )
    out = {"cab": [], "windows": [], "canopy": canopy(high, body)}
    for part, corners, axis, way, columns in faces:
        steps = np.linspace(0, 1, 9)[:-1, None]
        rim = np.concatenate(
            [
                c + (d - c) * steps
                for c, d in zip(corners, np.roll(corners, -1, 0), strict=True)
            ]
        )
        curve = depth_of(tree, rim, axis, way)
        rows = []
        for foot, end in ((corners[0], corners[1]), (corners[3], corners[2])):
            row = []
            for t in np.linspace(0, 1, columns + 1):
                u, v = foot + (end - foot) * t
                deep = curve @ [1.0, v, u, u * u] - way * 0.006
                x, y, z = np.insert([u, v], axis, deep)
                row.append([round(float(c), 4) for c in (x, z, -y)])
            rows.append(row)
        out[part].append(rows)
    return out


def canopy(high: bpy.types.Object, body: dict) -> list:
    """The sheet of glass under each glazed cockpit's frames, as triangles."""
    import bmesh  # (there only once bpy is loaded)

    out = []
    for first, last in body.get("glass", {}).get("canopy", []):
        box = fit(np.array([first, last], dtype=float), body)
        low, top = box.min(axis=0), box.max(axis=0)
        shape = bmesh.new()
        shape.from_mesh(high.data)
        for axis in range(3):
            for end, way in ((low, -1.0), (top, 1.0)):
                facing = [0.0, 0.0, 0.0]
                facing[axis] = way
                everything = [*shape.verts, *shape.edges, *shape.faces]
                bmesh.ops.bisect_plane(
                    shape,
                    geom=everything,
                    plane_co=end,
                    plane_no=facing,
                    clear_outer=True,
                )
        outside = bmesh.ops.convex_hull(
            shape, input=shape.verts, use_existing_faces=False
        )
        skin = {f for f in outside["geom"] if isinstance(f, bmesh.types.BMFace)}
        bmesh.ops.delete(
            shape, geom=[f for f in shape.faces if f not in skin], context="FACES"
        )
        bmesh.ops.delete(
            shape, geom=[v for v in shape.verts if not v.link_faces], context="VERTS"
        )
        bmesh.ops.recalc_face_normals(shape, faces=shape.faces)
        bmesh.ops.dissolve_limit(
            shape, angle_limit=np.radians(3), verts=shape.verts, edges=shape.edges
        )
        shape.normal_update()
        inner = {v: v.co - v.normal * 0.018 for v in shape.verts}
        for v, co in inner.items():
            v.co = co
        # (not where the box itself cut the cockpit off)
        middle = (low + top) / 2
        cut = []
        for face in shape.faces:
            axis = int(np.argmax(np.abs(face.normal)))
            end = top if face.normal[axis] > 0 else low
            flat = abs(face.normal[axis]) > 0.98
            if flat and abs(face.calc_center_median()[axis] - end[axis]) < 0.03:
                cut.append(face)
        bmesh.ops.delete(shape, geom=cut, context="FACES")
        bmesh.ops.triangulate(shape, faces=shape.faces)
        for face in shape.faces:
            corners = [v.co for v in face.verts]
            if (
                face.normal.dot(face.calc_center_median() - type(face.normal)(middle))
                < 0
            ):
                corners.reverse()
            out.append([[round(c, 4) for c in (v.x, v.z, -v.y)] for v in corners])
        shape.free()
    return out


def shade_flat(mesh: bpy.types.Object) -> None:
    """Smooth over the bends, with the panels between them flat up to them."""
    bpy.ops.object.shade_smooth_by_angle(angle=np.radians(38))
    mesh.modifiers.new("flat", "WEIGHTED_NORMAL").keep_sharp = True
    bpy.ops.object.modifier_apply(modifier="flat")


def add_levels(low: bpy.types.Object) -> list[bpy.types.Object]:
    """Lighter versions of the body, on its UVs."""
    import bmesh  # (there only once bpy is loaded)
    from mathutils.bvhtree import BVHTree

    # the corners where two pieces of the textures meet are kept the longest: a
    # face across them would show a smear of everything in between
    shape = bmesh.new()
    shape.from_mesh(low.data)
    layer = shape.loops.layers.uv.active
    inner = [
        v.index
        for v in shape.verts
        if len({tuple(np.round(loop[layer].uv, 5)) for loop in v.link_loops}) == 1
    ]
    shape.free()
    group = low.vertex_groups.new(name="inner")
    group.add(range(len(low.data.vertices)), 0.1, "REPLACE")
    group.add(inner, 1.0, "REPLACE")
    low.data.calc_loop_triangles()

    def stray(level: bpy.types.Object) -> float:
        """How far, in metres, a level lies off the body it stands in for."""
        tree = BVHTree.FromPolygons(
            points(level.data).tolist(), [p.vertices[:] for p in level.data.polygons]
        )
        return np.percentile(
            [tree.find_nearest(v.co)[3] for v in low.data.vertices], 95
        )

    def lighter(goal: float) -> bpy.types.Object:
        level = low.copy()
        level.data = low.data.copy()
        bpy.context.collection.objects.link(level)
        bpy.ops.object.select_all(action="DESELECT")
        level.select_set(True)
        bpy.context.view_layer.objects.active = level
        # (slats and the like, all loose edges, only give way once their
        # corners are welded, wider each time)
        for weld in (0.0, 0.01, 0.02, 0.04, 0.08):
            level.data.calc_loop_triangles()
            if weld and len(level.data.loop_triangles) < goal * 1.2:
                break
            before = level.data.copy()
            if weld:
                bpy.ops.object.mode_set(mode="EDIT")
                bpy.ops.mesh.select_all(action="SELECT")
                bpy.ops.mesh.remove_doubles(threshold=weld)
                bpy.ops.object.mode_set(mode="OBJECT")
                level.data.calc_loop_triangles()
            lighten = level.modifiers.new("lighten", "DECIMATE")
            lighten.ratio = min(1.0, goal / len(level.data.loop_triangles))
            lighten.use_collapse_triangulate = True
            lighten.vertex_group = "inner"
            lighten.vertex_group_factor = 1.0
            bpy.ops.object.modifier_apply(modifier="lighten")
            # (a weld that eats a thin boom or a whole pane goes too far)
            if weld and stray(level) > STRAY:
                level.data = before
                break
        level.data.validate()
        level.data.calc_loop_triangles()
        return level

    levels = []
    count = len(low.data.loop_triangles)
    for share in LEVELS:
        # (as light as it can be with its thin parts still there)
        for more in (1.0, 1.5, 2.2):
            level = lighter(share * more * len(low.data.loop_triangles))
            far = stray(level)
            if far <= STRAY:
                break
            bpy.data.objects.remove(level)
        if far > STRAY:
            continue
        if len(level.data.loop_triangles) > count * 0.75:
            bpy.data.objects.remove(level)
            continue
        count = len(level.data.loop_triangles)
        shade_flat(level)
        level.name = level.data.name = f"level {far:.4f}"
        levels.append(level)
        print(f"{level.name}: {count} triangles")
    return levels


def main(name: str, source: str, out: Path) -> None:
    body = BODIES[name]
    out.mkdir(parents=True, exist_ok=True)
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.gltf(filepath=source)
    high = next(o for o in bpy.context.scene.objects if o.type == "MESH")
    for _ in range(body.get("turn", 0) % 4):
        co = points(high.data)
        turned = np.stack([-co[:, 1], co[:, 0], co[:, 2]], axis=1)
        high.data.vertices.foreach_set("co", turned.ravel())
    if "lean" in body or "pitch" in body:
        co = points(high.data)
        lean = np.array(sorted(body.get("lean", [[0, 0]])))
        co[:, 1] -= np.interp(co[:, 0], *lean.T)
        co[:, 2] += co[:, 0] * body.get("pitch", 0.0)
        high.data.vertices.foreach_set("co", co.ravel())
    boxed(high.data, body.get("cut", []))
    cut_panes(high.data, body.get("panes", []))
    clear_panes(high, body.get("clear", []))
    high.data.vertices.foreach_set("co", fit(points(high.data), body).ravel())
    high.data.update()

    (out / "glass.json").write_text(json.dumps(glaze(high, body)))

    low = high.copy()
    low.data = high.data.copy()
    bpy.context.collection.objects.link(low)
    bpy.ops.object.select_all(action="DESELECT")
    low.select_set(True)
    bpy.context.view_layer.objects.active = low
    bpy.ops.object.mode_set(mode="EDIT")
    bpy.ops.mesh.select_all(action="SELECT")
    bpy.ops.mesh.customdata_custom_splitnormals_clear()
    bpy.ops.mesh.remove_doubles(threshold=0.0005)
    bpy.ops.object.mode_set(mode="OBJECT")
    low.data.calc_loop_triangles()
    lighten = low.modifiers.new("lighten", "DECIMATE")
    lighten.ratio = min(1.0, body["triangles"] / len(low.data.loop_triangles))
    lighten.use_collapse_triangulate = True
    bpy.ops.object.modifier_apply(modifier="lighten")
    shade_flat(low)
    while low.data.uv_layers:
        low.data.uv_layers.remove(low.data.uv_layers[0])
    low.data.uv_layers.new(name="UVMap")
    bpy.ops.object.mode_set(mode="EDIT")
    bpy.ops.mesh.select_all(action="SELECT")
    bpy.ops.uv.smart_project(
        angle_limit=np.radians(60), island_margin=0.003, area_weight=0.6
    )
    bpy.ops.object.mode_set(mode="OBJECT")

    target = bpy.data.materials.new("target")
    target.use_nodes = True
    target.node_tree.nodes.new("ShaderNodeTexImage").name = "target"
    low.data.materials.clear()
    low.data.materials.append(target)

    scene = bpy.context.scene
    scene.render.engine = "CYCLES"
    scene.cycles.samples = 4
    scene.render.bake.use_pass_direct = False
    scene.render.bake.use_pass_indirect = False
    flat = bpy.data.images.new("flat", SIZE, SIZE, float_buffer=True)
    flat.colorspace_settings.name = "Non-Color"
    normal = bake(low, high, "NORMAL", flat).copy()
    # (where the ray met the back of something, in a vent or a scoop, there is
    # no telling which way it faces: a face that points into the body glares)
    normal[normal[:, :, 2] < 0.55] = (0.5, 0.5, 1.0)

    # colour and surface as light given off, so nothing is lit or shaded
    tree = high.data.materials[0].node_tree
    textures = {
        n.image.name.split("_")[0]: n for n in tree.nodes if n.type == "TEX_IMAGE"
    }
    glow = tree.nodes.new("ShaderNodeEmission")
    output = next(n for n in tree.nodes if n.type == "OUTPUT_MATERIAL")
    tree.links.new(glow.outputs[0], output.inputs[0])
    for node in textures.values():
        node.image.colorspace_settings.name = "Non-Color"
    maps = {}
    for name in ("Color", "ORM"):
        tree.links.new(textures[name].outputs[0], glow.inputs[0])
        maps[name] = bake(low, high, "EMIT", flat).copy()

    where = tree.nodes.new("ShaderNodeNewGeometry")
    tree.links.new(where.outputs["Position"], glow.inputs[0])
    at = bake(low, high, "EMIT", flat).copy()

    # (sRGB values baked as they are; the mask judged on them too)
    mask = paint_mask(maps["Color"], at, body)
    if body.get("even"):
        half = tree.nodes.new("ShaderNodeVectorMath")
        half.operation = "MULTIPLY_ADD"
        half.inputs[1].default_value = half.inputs[2].default_value = (0.5,) * 3
        tree.links.new(where.outputs["Normal"], half.inputs[0])
        tree.links.new(half.outputs[0], glow.inputs[0])
        even_out(maps["Color"], mask, at, bake(low, high, "EMIT", flat).copy())
    if "coloured" in body:
        light = maps["Color"].mean(axis=2, keepdims=True)
        hue = np.median((maps["Color"] / np.maximum(light, 1e-3))[mask > 0.9], axis=0)
        light = np.minimum(light, 1.0 / hue.max())
        maps["Color"] += (light * hue - maps["Color"]) * mask[:, :, None]
    maps["Color"] *= body.get("shade", 1.0)
    surface = np.dstack([maps["ORM"][:, :, :2], mask])
    surface[:, :, 1] += (1.0 - surface[:, :, 1]) * body.get("matt", 0.0)
    darken_panes(maps["Color"], surface, at, body)
    for name, data in (
        ("color.jpg", maps["Color"]),
        ("normal.png", normal),
        ("surface.jpg", surface),
    ):
        picture = Image.fromarray((np.clip(data, 0, 1) * 255 + 0.5).astype(np.uint8))
        size = body.get("size", SIZE) // (1 if name == "color.jpg" else 2)
        picture = picture.resize((size, size), Image.Resampling.LANCZOS)
        picture.save(out / f"body_{name}", quality=94, subsampling=0)

    bpy.data.objects.remove(high)
    low.data.materials.clear()
    low.name = low.data.name = "body"
    add_levels(low)
    bpy.ops.export_scene.gltf(
        filepath=str(out / "body.glb"), export_tangents=True, export_materials="NONE"
    )
    low.data.calc_loop_triangles()
    co = points(low.data)
    print(
        f"{len(low.data.loop_triangles)} triangles, {co.min(axis=0)} to {co.max(axis=0)}"
    )


if __name__ == "__main__":
    main(sys.argv[-3], sys.argv[-2], Path(sys.argv[-1]))
