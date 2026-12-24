"""Fits a generated pickup body to the game's truck and bakes its textures.

Run with Blender's Python module (pip install bpy pillow numpy):

    python tools/vehicles/pickup/fit_body.py SOURCE.glb OUT_DIR

SOURCE.glb is the body as it was generated: 1 unit long, nose along +X. The
body is moved onto the truck's axles and bed floor, lightened to TRIANGLES,
given new UVs in large pieces (the generated ones are thousands of scraps,
which bleed into each other at a distance) and its colour, normals and
roughness are baked across. OUT_DIR gets body.glb, body_color.jpg,
body_normal.png and body_surface.jpg (occlusion, roughness, and how far the
paint takes the truck's own colour). Copy the three pictures to
assets/vehicles/pickup and pack the mesh with pack_body.gd.
"""

import sys
from pathlib import Path

import bpy
import numpy as np
from PIL import Image

TRIANGLES = 14000
SIZE = 2048

# The generated body's landmarks, in its own units ...
FRONT_AXLE = 0.330
REAR_AXLE = -0.223
BED_END = -0.310  # behind the rear arch
TAIL = -0.490
BED_FLOOR = -0.050
# ... and where the truck has them, in metres (its nose is along -Z).
GAME_FRONT_AXLE = -1.65
GAME_REAR_AXLE = 1.40
GAME_TAIL = 2.66
GAME_BED_FLOOR = 0.885
HEIGHT_SCALE = 5.1
WIDTH_SCALE = 5.5


def fit(co: np.ndarray) -> np.ndarray:
    """The generated body's points as the game has them, in Blender's axes."""
    slope = (GAME_REAR_AXLE - GAME_FRONT_AXLE) / (REAR_AXLE - FRONT_AXLE)
    z = GAME_FRONT_AXLE + (co[:, 0] - FRONT_AXLE) * slope
    # the tail drawn in behind the rear arch, to the length of the truck's bed
    z_end = GAME_FRONT_AXLE + (BED_END - FRONT_AXLE) * slope
    behind = co[:, 0] < BED_END
    z[behind] = z_end + (BED_END - co[behind, 0]) / (BED_END - TAIL) * (
        GAME_TAIL - z_end
    )
    x = -co[:, 1] * WIDTH_SCALE
    y = GAME_BED_FLOOR + (co[:, 2] - BED_FLOOR) * HEIGHT_SCALE
    return np.stack([x, -z, y], axis=1)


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


def paint_mask(color: np.ndarray) -> np.ndarray:
    """1 on the cream paint, 0 on rust, black trim, lamps and bare metal."""
    high = color.max(axis=2)
    low = color.min(axis=2)
    saturation = (high - low) / np.maximum(high, 1e-4)
    warm = color[:, :, 0] - color[:, :, 2]

    def step(a: float, b: float, v: np.ndarray) -> np.ndarray:
        t = np.clip((v - a) / (b - a), 0.0, 1.0)
        return t * t * (3.0 - 2.0 * t)

    return (
        step(0.1, 0.2, high)
        * (1.0 - step(0.26, 0.45, saturation))
        * step(0.004, 0.02, warm)
    )


def main(source: str, out: Path) -> None:
    out.mkdir(parents=True, exist_ok=True)
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.gltf(filepath=source)
    high = next(o for o in bpy.context.scene.objects if o.type == "MESH")
    high.data.vertices.foreach_set("co", fit(points(high.data)).ravel())
    high.data.update()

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
    lighten.ratio = min(1.0, TRIANGLES / len(low.data.loop_triangles))
    lighten.use_collapse_triangulate = True
    bpy.ops.object.modifier_apply(modifier="lighten")
    bpy.ops.object.shade_smooth_by_angle(angle=np.radians(38))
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

    # (sRGB values baked as they are; the mask judged on them too)
    surface = np.dstack([maps["ORM"][:, :, :2], paint_mask(maps["Color"])])
    for name, data in (
        ("color.jpg", maps["Color"]),
        ("normal.png", normal),
        ("surface.jpg", surface),
    ):
        picture = Image.fromarray((np.clip(data, 0, 1) * 255 + 0.5).astype(np.uint8))
        picture.save(out / f"body_{name}", quality=94, subsampling=0)

    bpy.data.objects.remove(high)
    low.data.materials.clear()
    bpy.ops.export_scene.gltf(
        filepath=str(out / "body.glb"), export_tangents=True, export_materials="NONE"
    )
    low.data.calc_loop_triangles()
    co = points(low.data)
    print(
        f"{len(low.data.loop_triangles)} triangles, {co.min(axis=0)} to {co.max(axis=0)}"
    )


if __name__ == "__main__":
    main(sys.argv[-2], Path(sys.argv[-1]))
