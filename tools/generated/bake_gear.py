"""Bakes what the soldiers wear onto one picture, each item where it sits on
the animated character.

Run with Blender's Python module (pip install bpy numpy pillow):

    python tools/generated/bake_gear.py SOURCES_DIR OUT_DIR [ITEM ...]

gear.json lists the items. SOURCES_DIR/SHEET.glb holds one or several of them,
facing +x. Lengths are metres on the character as he stands in his bind pose:
x to his left, y up, z the way he faces. For each item:

    sheet       the file it comes from
    at          where its middle lies on the sheet (its left, its up)
    scale       how much larger it's drawn, one number or one an axis; or
    wide, tall  how wide or tall it comes out
    yaw         degrees it's turned about the upright, towards his left
    pitch       degrees it's tipped back
    to          where the middle of its box goes
    neck        how much of its width is left at the foot of a head's neck, so
                it goes down inside the collar
    below       nothing under this height is kept
    triangles   how many it may have
    detail      its share of the picture for its size, against the others
    hang        what carries it: head, torso or hips (pack_gear.gd)
    lies        its straps are laid flat on his back (pack_gear.gd)

OUT_DIR gets gear_color.jpg, gear_surface.png (normal and roughness) and
gear.glb for pack_gear.gd. Names after OUT_DIR bake only those items.
"""

import json
import sys
from pathlib import Path

import bake_scans
import bpy
import numpy as np

# isort: split
import bmesh
from mathutils import Matrix

SPEC = json.loads((Path(__file__).parent / "gear.json").read_text())
# (a source faces +x with its left at +y; he faces -y with his left at +x)
FACING = Matrix.Rotation(np.radians(-90.0), 4, "Z")
# a head's neck narrows from this height down, about the middle of the collar
CHIN = 1.6
COLLAR = -0.005
# how far (part of its sheet) an object's middle may lie from where it's said
NEAR = 0.12


def points_of(mesh: bpy.types.Mesh) -> np.ndarray:
    flat = np.empty(len(mesh.vertices) * 3)
    mesh.vertices.foreach_get("co", flat)
    return flat.reshape(-1, 3)


def sheet_items(path: Path, items: dict) -> dict[str, bpy.types.Object]:
    """The items on a sheet by name, each what lies nearest its place."""
    bpy.ops.import_scene.gltf(filepath=str(path))
    sheet = next(o for o in bpy.context.selected_objects if o.type == "MESH")
    bpy.ops.object.select_all(action="DESELECT")
    sheet.data.transform(sheet.matrix_world)
    sheet.matrix_world = Matrix()
    names = list(items)
    owner = np.zeros(len(sheet.data.vertices), dtype=int)
    if "at" in items[names[0]]:
        points = points_of(sheet.data)
        for piece in bake_scans.pieces(sheet.data):
            middle = (points[piece].min(0) + points[piece].max(0))[1:] / 2
            far = [np.hypot(*(middle - items[name]["at"])) for name in names]
            owner[piece] = int(np.argmin(far)) if min(far) < NEAR else -1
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


def worn(part: bpy.types.Object, spec: dict) -> None:
    """The item sized, turned and put where he wears it."""
    part.data.transform(FACING)
    points = points_of(part.data)
    low, high = points.min(0), points.max(0)
    span = high - low
    if "wide" in spec:
        scale = [spec["wide"] / span[0]] * 3
    elif "tall" in spec:
        scale = [spec["tall"] / span[2]] * 3
    else:
        given = spec["scale"]
        scale = given if isinstance(given, list) else [given] * 3
    x, y, z = spec["to"]
    grown = np.diag([scale[0], scale[2], scale[1], 1.0])
    turn = Matrix.Rotation(np.radians(spec.get("yaw", 0.0)), 4, "Z")
    tip = Matrix.Rotation(np.radians(spec.get("pitch", 0.0)), 4, "X")
    part.data.transform(
        Matrix.Translation((x, -z, y))
        @ turn
        @ tip
        @ Matrix(grown.tolist())
        @ Matrix.Translation(-(low + high) / 2)
    )
    if "below" in spec:
        shape = bmesh.new()
        shape.from_mesh(part.data)
        bmesh.ops.bisect_plane(
            shape,
            geom=shape.verts[:] + shape.edges[:] + shape.faces[:],
            plane_co=(0, 0, spec["below"]),
            plane_no=(0, 0, 1),
            clear_inner=True,
        )
        shape.to_mesh(part.data)
        shape.free()
    if "neck" in spec:
        points = points_of(part.data)
        down = np.clip((CHIN - points[:, 2]) / (CHIN - spec["below"]), 0.0, 1.0)
        # (his jaw, in front of it, keeps its shape)
        jaw = np.clip((points[:, 1] + 0.1) / 0.06, 0.0, 1.0)
        kept = 1.0 - (1.0 - spec["neck"]) * down * down * (3.0 - 2.0 * down) * jaw
        points[:, 0] *= kept
        points[:, 1] = COLLAR + (points[:, 1] - COLLAR) * kept
        part.data.vertices.foreach_set("co", points.ravel())
    part.data.update()


def gathered(sources: Path, only: list[str]) -> dict[str, bpy.types.Object]:
    """Every item (or those named) as made, where he wears it."""
    sheets = {}
    for name, spec in SPEC["items"].items():
        if not only or name in only:
            sheets.setdefault(spec["sheet"], {})[name] = spec
    fulls = {}
    for sheet, items in sheets.items():
        fulls.update(sheet_items(sources / f"{sheet}.glb", items))
    for name, full in fulls.items():
        worn(full, SPEC["items"][name])
    return fulls


def main(sources: Path, out: Path, only: list[str]) -> None:
    bpy.ops.wm.read_factory_settings(use_empty=True)
    fulls = gathered(sources, only)
    bake_scans.bake_set("gear", fulls, SPEC["items"], SPEC["picture"], out)


if __name__ == "__main__":
    main(Path(sys.argv[1]), Path(sys.argv[2]), sys.argv[3:])
