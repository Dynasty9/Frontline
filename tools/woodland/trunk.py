"""The field tree's trunk (tree_small_02), cut down from its scan with its detail kept where a man stands.

A plain decimation spreads a trunk's triangles evenly over its foot and the
thin boughs up in the leaves, and a man on foot saw a post with four or five
flat sides. Here most of them go to the bare stem below the crown.

    pip install bpy numpy
    python tools/woodland/bake.py --textures-only     (fetches the scan)
    python tools/woodland/trunk.py
    godot --headless --path tools/woodland/.baker --script meshes.gd
"""
import json
from pathlib import Path

import bpy
import numpy as np

ROOT = Path(__file__).resolve().parents[2]
SOURCE = ROOT / 'build/woodland/source/tree_small_02/tree_small_02.gltf'
OUTPUT = ROOT / 'build/woodland/meshes'
NAME = 'tree_small_02-0-trunk'
STEM = (1.5, 2.1)  # the bare stem ends about here, in the scan's metres
STEM_TRIS = 760
CROWN_TRIS = 440


def scanned():
    """The scan's trunk, its corners joined where the scan's picture had split them."""
    bpy.ops.object.select_all(action='SELECT')
    bpy.ops.object.delete(use_global=False)
    bpy.ops.import_scene.gltf(filepath=str(SOURCE))
    mesh = next(o for o in bpy.context.scene.objects if o.type == 'MESH').data
    places = np.empty(len(mesh.vertices) * 3)
    mesh.vertices.foreach_get('co', places)
    corners = np.empty(len(mesh.loops), int)
    mesh.loops.foreach_get('vertex_index', corners)
    of = np.empty(len(mesh.polygons), int)
    mesh.polygons.foreach_get('material_index', of)
    trunk = next(i for i, m in enumerate(mesh.materials) if 'trunk' in m.name)
    used, faces = np.unique(corners.reshape(-1, 3)[of == trunk], return_inverse=True)
    places = places.reshape(-1, 3)[used]
    places, joined = np.unique(places.round(5), axis=0, return_inverse=True)
    faces = joined.ravel()[faces.reshape(-1, 3)]
    faces = faces[(faces[:, 0] != faces[:, 1]) & (faces[:, 1] != faces[:, 2]) & (faces[:, 0] != faces[:, 2])]
    return places, faces


def reduced(places, faces):
    """Decimated in two goes: the crown's boughs first, then the stem."""
    mesh = bpy.data.meshes.new(NAME)
    mesh.from_pydata(places.tolist(), [], faces.tolist())
    trunk = bpy.data.objects.new(NAME, mesh)
    bpy.context.collection.objects.link(trunk)
    bpy.ops.object.select_all(action='DESELECT')
    trunk.select_set(True)
    bpy.context.view_layer.objects.active = trunk
    low = places[:, 2].min()

    def cut(above, tris):
        height = np.empty(len(trunk.data.vertices) * 3)
        trunk.data.vertices.foreach_get('co', height)
        height = height.reshape(-1, 3)[:, 2] - low
        part = trunk.vertex_groups.new(name='part')
        inside = height > STEM[1] if above else height <= STEM[1]
        part.add(np.flatnonzero(inside).tolist(), 1.0, 'REPLACE')
        corners = np.empty(len(trunk.data.loops), int)
        trunk.data.loops.foreach_get('vertex_index', corners)
        held = int(inside[corners.reshape(-1, 3)].all(axis=1).sum())
        total = len(trunk.data.polygons)
        modifier = trunk.modifiers.new('cut', 'DECIMATE')
        modifier.ratio = (total - held + tris) / total
        modifier.vertex_group = part.name
        modifier.vertex_group_factor = 1000.0
        modifier.use_collapse_triangulate = True
        bpy.ops.object.modifier_apply(modifier=modifier.name)
        trunk.vertex_groups.clear()

    cut(True, CROWN_TRIS)
    cut(False, STEM_TRIS)
    trunk.data.shade_smooth()
    return trunk


def main():
    OUTPUT.mkdir(parents=True, exist_ok=True)
    trunk = reduced(*scanned())
    bpy.ops.export_scene.gltf(filepath=str(OUTPUT / (NAME + '.glb')), export_format='GLB', use_selection=True,
                              export_materials='NONE', export_animations=False)
    (OUTPUT / 'manifest.json').write_text(json.dumps([NAME + '.glb'], indent=2))
    heights = np.array([sum(trunk.data.vertices[i].co.z for i in p.vertices) / 3 for p in trunk.data.polygons])
    print('WOODLAND_MESH', NAME, 'faces', len(heights), 'on the stem', int((heights < STEM[1]).sum()))


if __name__ == '__main__':
    main()
