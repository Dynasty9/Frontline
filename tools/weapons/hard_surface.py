"""Shared shapes and baking for the rifles seen close to in first person (Blender's `bpy`, offline).

A rifle is put together in its own frame, in metres: x to its right, f forward along the
bore, y up. Blender's axes are (x, f, y), which its glTF writer turns into the game's
(x, y, -f): the muzzle to -z, as CommanderHands holds a rifle.
"""

import argparse
import math
import os

import bpy  # (first: it brings the other two with it)
import bmesh  # isort: skip
from mathutils import Matrix, Vector
import numpy as np
from PIL import Image
from scipy.ndimage import distance_transform_edt

made = []  # every part so far, in the order it was made


def reset():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    made.clear()


def _object(name, bm, material, part):
    mesh = bpy.data.meshes.new(name)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.to_mesh(mesh)
    bm.free()
    ob = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(ob)
    ob["made_of"] = material
    ob["part"] = part
    made.append(ob)
    return ob


def side(name, outline, width, material, part="body", x=0.0, bevel=0.0, steps=2):
    """An outline seen from the side, (f, y) points, `width` across."""
    bm = bmesh.new()
    low = [bm.verts.new((x - width / 2, f, y)) for f, y in outline]
    bm.faces.new(low)
    out = bmesh.ops.extrude_face_region(bm, geom=list(bm.faces))
    bmesh.ops.translate(bm, vec=(width, 0, 0), verts=[v for v in out["geom"] if isinstance(v, bmesh.types.BMVert)])
    return soften(_object(name, bm, material, part), bevel, steps)


def front(name, outline, f0, f1, material, part="body", bevel=0.0, steps=2):
    """An outline seen from the front, (x, y) points, from f0 to f1 along the bore."""
    bm = bmesh.new()
    low = [bm.verts.new((x, f0, y)) for x, y in outline]
    bm.faces.new(low)
    out = bmesh.ops.extrude_face_region(bm, geom=list(bm.faces))
    bmesh.ops.translate(bm, vec=(0, f1 - f0, 0), verts=[v for v in out["geom"] if isinstance(v, bmesh.types.BMVert)])
    return soften(_object(name, bm, material, part), bevel, steps)


def box(name, middle, size, material, part="body", bevel=0.0, steps=2, turn=(0, 0, 0)):
    """A block: its middle and size as (x, f, y); `turn` in degrees about x, f and y."""
    bm = bmesh.new()
    bmesh.ops.create_cube(bm, size=1.0)
    bmesh.ops.scale(bm, vec=size, verts=bm.verts)
    ob = soften(_object(name, bm, material, part), bevel, steps)
    return place(ob, middle, turn)


def turned(name, outline, material, part="body", x=0.0, y=0.0, sides=32, along="f", at=0.0):
    """Turned on a lathe: (how far along, radius) points. `along` f, x or y; `at` moves it along that axis."""
    bm = bmesh.new()
    rings = []
    for d, r in outline:
        if r <= 1e-6:
            rings.append([bm.verts.new((0, d, 0))])
        else:
            rings.append([bm.verts.new((r * math.cos(a), d, r * math.sin(a))) for a in (math.tau * i / sides for i in range(sides))])
    for a, b in zip(rings, rings[1:], strict=False):
        for i in range(sides):
            j = (i + 1) % sides
            if len(a) == 1 and len(b) == 1:
                continue
            if len(a) == 1:
                bm.faces.new((a[0], b[i], b[j]))
            elif len(b) == 1:
                bm.faces.new((a[i], b[0], a[j]))
            else:
                bm.faces.new((a[i], b[i], b[j], a[j]))
    for ring in (rings[0], rings[-1]):
        if len(ring) > 1:
            bm.faces.new(ring)
    ob = _object(name, bm, material, part)
    if along == "x":
        return place(ob, (at, x, y), (0, 0, -90))
    if along == "y":
        return place(ob, (x, y, at), (90, 0, 0))
    return place(ob, (x, at, y))


def rod(name, a, b, r, material, part="body", sides=20, chamfer=0.0):
    """A round bar from a to b."""
    a, b = Vector(a), Vector(b)
    long = (b - a).length
    c = min(chamfer, r * 0.6)
    ends = [(0, 0), (0, r - c), (c, r), (long - c, r), (long, r - c), (long, 0)] if c else [(0, 0), (0, r), (long, r), (long, 0)]
    ob = turned(name, ends, material, part, sides=sides)
    ob.data.transform(Matrix.Translation(a) @ Vector((0, 1, 0)).rotation_difference(b - a).to_matrix().to_4x4())
    return ob


def text(words, middle, size, facing, material="paint", part="body", deep=0.00012, bold=0.0):
    """Lettering on the rifle's side, `facing` -1 left or 1 right, its strokes `bold` (of its size) thicker all round."""
    curve = bpy.data.curves.new("letters", "FONT")
    curve.body = words
    curve.size = size
    curve.align_x = "CENTER"
    curve.align_y = "CENTER"
    curve.resolution_u = 2
    curve.extrude = deep
    curve.offset = bold * size
    ob = bpy.data.objects.new("letters", curve)
    bpy.context.collection.objects.link(ob)
    bpy.context.view_layer.update()
    mesh = bpy.data.meshes.new_from_object(ob.evaluated_get(bpy.context.evaluated_depsgraph_get()))
    bpy.data.objects.remove(ob)
    out = bpy.data.objects.new("letters", mesh)
    bpy.context.collection.objects.link(out)
    out["made_of"] = material
    out["part"] = part
    made.append(out)
    # (it's written facing up; stood on edge and turned to face out)
    out.data.transform(Matrix.Rotation(math.radians(90 * facing), 4, "Z") @ Matrix.Rotation(math.radians(90), 4, "X"))
    return place(out, middle)


def place(ob, at, turn=(0, 0, 0)):
    m = Matrix.Translation(at)
    for angle, axis in zip(turn, "XYZ", strict=True):
        m = m @ Matrix.Rotation(math.radians(angle), 4, axis)
    ob.data.transform(m)
    return ob


def mirrored(ob, about=0.0):
    """The same part on the other side."""
    copy = ob.copy()
    copy.data = ob.data.copy()
    bpy.context.collection.objects.link(copy)
    copy.data.transform(Matrix.Translation((2 * about, 0, 0)) @ Matrix.Scale(-1, 4, (1, 0, 0)))
    copy.data.flip_normals()
    made.append(copy)
    return copy


def apply(ob):
    mesh = bpy.data.meshes.new_from_object(ob.evaluated_get(bpy.context.evaluated_depsgraph_get()))
    ob.modifiers.clear()
    ob.data = mesh
    return ob


def soften(ob, width, steps=2, angle=30.0):
    """Its corners broken, as a machined part's are."""
    if width <= 0:
        return ob
    m = ob.modifiers.new("bevel", "BEVEL")
    m.width = width
    m.segments = steps
    m.limit_method = "ANGLE"
    m.angle_limit = math.radians(angle)
    m.use_clamp_overlap = True
    return apply(ob)


def cut(ob, *tools):
    """Takes the shapes `tools` out of a part (and uses them up)."""
    for tool in tools:
        m = ob.modifiers.new("cut", "BOOLEAN")
        m.operation = "DIFFERENCE"
        m.solver = "EXACT"
        m.object = tool
        bpy.context.view_layer.update()
        apply(ob)
        made.remove(tool)
        bpy.data.objects.remove(tool)
    return ob


def joined(ob, *others):
    """Several shapes made one solid."""
    for other in others:
        m = ob.modifiers.new("join", "BOOLEAN")
        m.operation = "UNION"
        m.solver = "EXACT"
        m.object = other
        bpy.context.view_layer.update()
        apply(ob)
        made.remove(other)
        bpy.data.objects.remove(other)
    return ob


def circle(x, y, r, sides=24, start=0.0, turn=math.tau):
    n = sides if turn >= math.tau else sides + 1
    return [(x + r * math.cos(start + turn * i / sides), y + r * math.sin(start + turn * i / sides)) for i in range(n)]


def rounded(x0, y0, x1, y1, r, steps=5):
    """A rectangle with round corners, as an outline."""
    out = []
    for cx, cy, a in ((x1 - r, y1 - r, 0), (x0 + r, y1 - r, 1), (x0 + r, y0 + r, 2), (x1 - r, y0 + r, 3)):
        out += [(cx + r * math.cos((a + i / steps) * math.pi / 2), cy + r * math.sin((a + i / steps) * math.pi / 2)) for i in range(steps + 1)]
    return out


def rail(name, f0, f1, y, material, part="body", foot=0.004, first=0.0, angle=0.0, about=(0.0, 0.0), waist=0.0078):
    """A Picatinny rail with its top at `y`, slots every 10 mm, turned `angle` degrees about the line `about`."""
    w, m = 0.0106, 0.00783
    outline = [(-waist, y - 0.0094 - foot), (waist, y - 0.0094 - foot), (waist, y - 0.0062), (w, y - 0.0034), (w, y - 0.0027), (m, y), (-m, y), (-w, y - 0.0027), (-w, y - 0.0034), (-waist, y - 0.0062)]
    ob = front(name, outline, f0, f1, material, part)
    bm = bmesh.new()
    f = f0 + 0.0047 + first
    while f + 0.0053 < f1 - 0.002:
        made_box = bmesh.ops.create_cube(bm, size=1.0)["verts"]
        bmesh.ops.scale(bm, vec=(0.03, 0.0053, 0.006), verts=made_box)
        bmesh.ops.translate(bm, vec=(0, f + 0.00265, y), verts=made_box)
        f += 0.01
    cut(ob, _object("slots", bm, material, part))
    soften(ob, 0.0003, 1)
    if angle:
        ob.data.transform(Matrix.Translation((about[0], 0, about[1])) @ Matrix.Rotation(math.radians(angle), 4, "Y") @ Matrix.Translation((-about[0], 0, -about[1])))
    return ob


# --- surfaces and baking -----------------------------------------------------


def _finish(name, spec):
    """A worn surface: `spec` colour, metal, rough, worn (what shows through at the edges), wear, grain."""
    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    t = mat.node_tree
    n, link = t.nodes, t.links.new
    n.clear()
    out = n.new("ShaderNodeOutputMaterial")
    geo = n.new("ShaderNodeNewGeometry")
    at = n.new("ShaderNodeTexCoord")

    def noise(scale, detail=6.0, stretch=None):
        t1 = n.new("ShaderNodeTexNoise")
        t1.inputs["Scale"].default_value = scale
        t1.inputs["Detail"].default_value = detail
        if stretch:
            m = n.new("ShaderNodeMapping")
            m.inputs["Scale"].default_value = stretch
            link(at.outputs["Object"], m.inputs["Vector"])
            link(m.outputs["Vector"], t1.inputs["Vector"])
        else:
            link(at.outputs["Object"], t1.inputs["Vector"])
        return t1.outputs["Fac"]

    def ramp(value, a, b, lo=0.0, hi=1.0):
        r = n.new("ShaderNodeMapRange")
        r.interpolation_type = "SMOOTHSTEP"
        r.inputs["From Min"].default_value = a
        r.inputs["From Max"].default_value = b
        r.inputs["To Min"].default_value = lo
        r.inputs["To Max"].default_value = hi
        link(value, r.inputs["Value"])
        return r.outputs["Result"]

    def op(kind, a, b):
        m = n.new("ShaderNodeMath")
        m.operation = kind
        for i, v in enumerate((a, b)):
            if isinstance(v, int | float):
                m.inputs[i].default_value = v
            else:
                link(v, m.inputs[i])
        return m.outputs[0]

    def mix(fac, a, b):
        m = n.new("ShaderNodeMix")
        m.data_type = "RGBA"
        link(fac, m.inputs["Factor"])
        for slot, v in ((6, a), (7, b)):
            if isinstance(v, tuple):
                m.inputs[slot].default_value = (*v, 1.0)
            else:
                link(v, m.inputs[slot])
        return m.outputs[2]

    # how sharp an edge is here: how far the rounded normal leans from the flat one
    bev = n.new("ShaderNodeBevel")
    bev.samples = 12
    bev.inputs["Radius"].default_value = 0.0007
    dot = n.new("ShaderNodeVectorMath")
    dot.operation = "DOT_PRODUCT"
    link(bev.outputs["Normal"], dot.inputs[0])
    link(geo.outputs["Normal"], dot.inputs[1])
    edge = op("SUBTRACT", 1.0, dot.outputs["Value"])
    ao = n.new("ShaderNodeAmbientOcclusion")
    ao.samples = 12
    ao.inputs["Distance"].default_value = 0.02
    near = n.new("ShaderNodeAmbientOcclusion")
    near.samples = 12
    near.inputs["Distance"].default_value = 0.004
    # (an inside corner leans too: it's shut in, an outside one is open)
    open_ = ramp(near.outputs["AO"], 0.72, 0.95)
    patch = ramp(noise(55.0), 0.38, 0.66)
    fine = noise(900.0, 3.0)
    worn = op("MULTIPLY", op("MULTIPLY", ramp(edge, 0.012, 0.09), open_), op("MULTIPLY", patch, spec["wear"]))
    scratch = op("MULTIPLY", ramp(noise(260.0, 2.0, (1.0, 0.07, 1.6)), 0.665, 0.70), op("MULTIPLY", spec["wear"] * 0.35, patch))
    worn = op("MINIMUM", op("MAXIMUM", worn, scratch), 1.0)
    dirt = op("MULTIPLY", ramp(near.outputs["AO"], 0.85, 0.35), ramp(noise(120.0), 0.3, 0.6, 0.35, 1.0))
    base = tuple(spec["colour"])
    tone = mix(ramp(noise(28.0), 0.3, 0.7), tuple(c * 0.82 for c in base), tuple(min(c * 1.16, 1.0) for c in base))
    if "lamina" in spec:
        # (birch ply on edge: thin glued layers running along it, the grain finer still, all under old varnish)
        split = n.new("ShaderNodeSeparateXYZ")
        link(at.outputs["Object"], split.inputs[0])
        bend = op("MULTIPLY", op("SUBTRACT", noise(9.0, 2.0, (1.0, 0.35, 1.0)), 0.5), 0.010)
        layer = op("FRACT", op("MULTIPLY", op("ADD", split.outputs["Z"], bend), 1.0 / spec["lamina"]), 0.0)
        dark = ramp(op("ABSOLUTE", op("SUBTRACT", layer, 0.5), 0.0), 0.12, 0.42)
        grain_ = ramp(noise(420.0, 4.0, (1.0, 0.035, 1.0)), 0.32, 0.68)
        tone = mix(op("MULTIPLY", dark, 0.55), tone, tuple(spec["glue"]))
        tone = mix(op("MULTIPLY", grain_, 0.45), tone, tuple(c * 0.42 for c in base))
    colour = mix(worn, tone, tuple(spec["worn"]))
    colour = mix(op("MULTIPLY", dirt, spec.get("dirt", 0.55)), colour, (0.05, 0.042, 0.032) if spec.get("dusty", True) else (0.01, 0.01, 0.01))
    metal = op("MULTIPLY", op("ADD", spec["metal"], op("MULTIPLY", worn, spec["bare"] - spec["metal"])), op("SUBTRACT", 1.0, op("MULTIPLY", dirt, 0.8)))
    rough = op("ADD", spec["rough"], op("MULTIPLY", op("SUBTRACT", noise(40.0), 0.5), 0.22))
    rough = op("ADD", rough, op("MULTIPLY", op("SUBTRACT", fine, 0.5), 0.12))
    rough = op("SUBTRACT", rough, op("MULTIPLY", worn, spec["rough"] - spec.get("worn_rough", 0.32)))
    rough = op("ADD", rough, op("MULTIPLY", dirt, 0.25))
    # the grain of the finish itself: bead-blasted metal, cast polymer
    bump = n.new("ShaderNodeBump")
    bump.inputs["Strength"].default_value = spec["grain"]
    bump.inputs["Distance"].default_value = 0.00012
    grain = n.new("ShaderNodeTexNoise")
    grain.inputs["Scale"].default_value = spec.get("grain_size", 1600.0)
    link(at.outputs["Object"], grain.inputs["Vector"])
    link(grain.outputs["Fac"], bump.inputs["Height"])
    under = bump  # (what the rounded corners go in under)
    if "checker" in spec:
        # (cut in diamonds, for a grip: two sets of grooves aslant across its side)
        split = n.new("ShaderNodeSeparateXYZ")
        link(at.outputs["Object"], split.inputs[0])
        height = None
        for lean in (0.62, -0.62):
            across = op("ADD", split.outputs["Z"], op("MULTIPLY", split.outputs["Y"], lean / 0.38))
            tooth = op("PINGPONG", op("MULTIPLY", across, 1.0 / spec["checker"]), 0.5)
            height = tooth if height is None else op("MINIMUM", height, tooth)
        cut_ = n.new("ShaderNodeBump")
        cut_.inputs["Strength"].default_value = 0.9
        cut_.inputs["Distance"].default_value = spec["checker"] * 0.55
        link(height, cut_.inputs["Height"])
        link(cut_.outputs["Normal"], bump.inputs["Normal"])
        rough = op("ADD", rough, op("MULTIPLY", op("SUBTRACT", 0.25, height), 0.5))
        under = cut_
    round_ = n.new("ShaderNodeBevel")
    round_.samples = 12
    round_.inputs["Radius"].default_value = spec.get("round", 0.00035)
    link(round_.outputs["Normal"], under.inputs["Normal"])
    bsdf = n.new("ShaderNodeBsdfDiffuse")
    link(bump.outputs["Normal"], bsdf.inputs["Normal"])
    glow = n.new("ShaderNodeEmission")
    surface = n.new("ShaderNodeCombineColor")
    shut = op("MULTIPLY", ao.outputs["AO"], ramp(near.outputs["AO"], 0.0, 0.9, 0.35, 1.0))
    for i, v in enumerate((shut, rough, metal)):
        link(v, surface.inputs[i])
    mat["wires"] = {"colour": "", "surface": ""}
    nodes = {"out": out, "bsdf": bsdf, "glow": glow}
    return mat, nodes, {"colour": colour, "surface": surface.outputs[0]}


def bake(objects, finishes, size, samples, margin, folder, name):
    """Unwraps the shapes together, joins them into the parts that move and bakes their colour,
    surface (AO, roughness, metal) and normals. Gives the parts."""
    built = {k: _finish(k, v) for k, v in finishes.items()}
    for ob in objects:
        ob.data.materials.clear()
        ob.data.materials.append(built[ob["made_of"]][0])
        ob.data.polygons.foreach_set("material_index", [0] * len(ob.data.polygons))
    unwrap(objects, size, margin)
    scene = bpy.context.scene
    scene.render.engine = "CYCLES"
    scene.cycles.device = "CPU"
    scene.cycles.samples = samples
    scene.cycles.use_denoising = False
    # (joined first: each part baked on its own goes over the whole picture again, for hours)
    objects = join_parts(objects)
    # (and stood apart: a magazine baked in its well comes out of it black)
    for i, ob in enumerate(objects):
        ob.location.x = i * 1.0
    for kind in ("colour", "surface", "normal"):
        img = bpy.data.images.new(kind, size, size, alpha=False, float_buffer=False)
        img.colorspace_settings.name = "sRGB" if kind == "colour" else "Non-Color"
        for mat, nodes, wires in built.values():
            t = mat.node_tree
            target = t.nodes.get("target") or t.nodes.new("ShaderNodeTexImage")
            target.name = "target"
            target.image = img
            t.nodes.active = target
            for l in list(nodes["out"].inputs["Surface"].links):
                t.links.remove(l)
            if kind == "normal":
                t.links.new(nodes["bsdf"].outputs[0], nodes["out"].inputs["Surface"])
            else:
                t.links.new(wires[kind], nodes["glow"].inputs["Color"])
                t.links.new(nodes["glow"].outputs[0], nodes["out"].inputs["Surface"])
        bpy.ops.object.select_all(action="DESELECT")
        for ob in objects:
            ob.select_set(True)
        bpy.context.view_layer.objects.active = objects[0]
        bpy.ops.object.bake(type="NORMAL" if kind == "normal" else "EMIT", margin=max(4, size // 256), use_clear=True)
        img.filepath_raw = os.path.join(folder, f"{name}_{kind}.png")
        img.file_format = "PNG"
        img.save()
        print("baked", kind, flush=True)
    fill(folder, name)
    for ob in objects:
        ob.location.x = 0.0
    return objects


def fill(folder, name):
    """Carries the edge of each shape on over the bare picture round it. Seen small, a picture's
    neighbouring dots run together, and lettering came out blotched with the black between its letters."""
    paths = [os.path.join(folder, f"{name}_{kind}.png") for kind in ("colour", "surface", "normal")]
    pictures = [np.asarray(Image.open(p).convert("RGB")) for p in paths]
    bare = ~np.any([p.any(axis=2) for p in pictures], axis=0)
    at = distance_transform_edt(bare, return_distances=False, return_indices=True)
    for path, picture in zip(paths, pictures, strict=True):
        Image.fromarray(picture[at[0], at[1]]).save(path)


def unwrap(objects, size, margin):
    bpy.ops.object.select_all(action="DESELECT")
    for ob in objects:
        ob.data.uv_layers.new(name="UVMap") if not ob.data.uv_layers else None
        ob.select_set(True)
        ob.data.shade_smooth()
    bpy.context.view_layer.objects.active = objects[0]
    bpy.ops.object.shade_smooth_by_angle(angle=math.radians(32))
    bpy.ops.object.mode_set(mode="EDIT")
    bpy.ops.mesh.select_all(action="SELECT")
    # (a face with no width at all would be drawn as long as the rest of the gun, and squeeze it into a corner)
    bpy.ops.mesh.dissolve_degenerate(threshold=0.000005)
    bpy.ops.uv.smart_project(angle_limit=math.radians(60), island_margin=0.0, area_weight=0.0, correct_aspect=True, scale_to_bounds=False)
    bpy.ops.uv.select_all(action="SELECT")
    bpy.ops.uv.average_islands_scale()
    bpy.ops.uv.pack_islands(rotate=True, margin_method="FRACTION", margin=margin / size)
    bpy.ops.object.mode_set(mode="OBJECT")


def join_parts(objects):
    """One object for each moving part, named for it."""
    parts = {}
    for ob in objects:
        parts.setdefault(ob["part"], []).append(ob)
    out = []
    for name, obs in parts.items():
        bpy.ops.object.select_all(action="DESELECT")
        for ob in obs:
            ob.select_set(True)
        bpy.context.view_layer.objects.active = obs[0]
        if len(obs) > 1:
            bpy.ops.object.join()
        obs[0].name = name
        tri = obs[0].modifiers.new("triangles", "TRIANGULATE")
        tri.keep_custom_normals = True
        bpy.ops.object.modifier_apply(modifier=tri.name)
        out.append(obs[0])
    return out


def write(objects, path):
    """The parts as a glTF file: their triangles and where each lies in the pictures, no materials."""
    for ob in objects:
        ob.data.materials.clear()
    bpy.ops.object.select_all(action="DESELECT")
    for ob in objects:
        ob.select_set(True)
    bpy.ops.export_scene.gltf(filepath=path, export_format="GLB", use_selection=True, export_materials="NONE", export_tangents=True, export_yup=True)


def run(name, builders, finishes):
    """The command line of a rifle's own script: builds it, bakes it and writes it out as `name`."""
    args = argparse.ArgumentParser()
    args.add_argument("out")
    args.add_argument("--size", type=int, default=4096)
    args.add_argument("--samples", type=int, default=8)
    args.add_argument("--no-bake", action="store_true", help="only the shapes, as a .blend to look at")
    a = args.parse_args()
    reset()
    for build in builders:
        build()
        print(build.__name__, sum(len(p.vertices) - 2 for ob in made for p in ob.data.polygons), flush=True)
    os.makedirs(a.out, exist_ok=True)
    if a.no_bake:
        bpy.ops.wm.save_as_mainfile(filepath=os.path.join(os.path.abspath(a.out), name + ".blend"))
        return
    parts = bake(made, finishes, a.size, a.samples, 5 if a.size > 2048 else 3, a.out, name)
    write(parts, os.path.join(a.out, name + ".glb"))
