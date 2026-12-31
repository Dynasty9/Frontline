"""Makes the sleeves the commander wears in the first-person view.

    python tools/weapons/sleeves.py --out build/gloves [--size 2048] [--fresh]

A tube of cloth longer than the arm it's on is pushed up the arm and left to
settle over it (Blender's cloth), which is where a sleeve's folds come from.
How far the cloth stands off the arm, all along and all round it, is then a
picture; the hems, the tab at the cuff, the seam and the weave are drawn on
top of it at full size, and the mesh is the same tube at a coarser grain.

The sleeve lies back from the wrist along +z, in the frame the game has a hand
in (tools/weapons/hold_rifle.py). The print on it is the game's own (Camo): the
picture of its colour holds only its folds' light, dirt and thread.

Needs Blender's Python module (`pip install bpy`), numpy and scipy.
"""
import argparse
import json
import math
import os
import sys

import numpy as np
from scipy import ndimage

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from gloves import bump, fbm, noise, step

LONG = 0.46  # from the cuff to an end behind the picture's edge
CUFF = 0.048  # the turned-up end of it
FROM = 0.036  # where it starts, back from the wrist
# the arm in it, and the sleeve as it was cut: (how far back, radius)
ARM = ((0.0, 0.0335), (0.05, 0.0365), (0.13, 0.0455), (0.20, 0.0480), (0.27, 0.0485), (0.46, 0.0540))
CLOTH = ((0.0, 0.0405), (0.05, 0.0450), (0.13, 0.0590), (0.27, 0.0670), (0.46, 0.0710))
SQUASH = 0.90  # (an arm is wider than it's thick)


def radius(table, z):
    return np.interp(z, [a for a, _ in table], [b for _, b in table])


def settle(around=80, along=190, extra=1.28, frames=50, seed=3):
    """The cloth pushed up the arm: how far out it stands, by how far along and round."""
    import bpy
    bpy.ops.wm.read_factory_settings(use_empty=True)
    scene = bpy.context.scene

    def tube(name, table, n, m, length, wave=0.0):
        z = np.linspace(0.0, 1.0, m)
        a = np.linspace(0.0, math.tau, n, endpoint=False)
        verts = []
        rng = np.random.default_rng(seed)
        lumps = ndimage.gaussian_filter(rng.normal(size=(m, n)), (5, 6), mode=("nearest", "wrap"))
        lumps /= np.abs(lumps).max()
        for i, t in enumerate(z):
            r = radius(table, t * LONG) + wave * lumps[i] * step(0.09, 0.16, t)
            verts += [(math.cos(b) * q, math.sin(b) * q * SQUASH, t * length) for b, q in zip(a, r)]
        faces = [(i * n + j, i * n + (j + 1) % n, (i + 1) * n + (j + 1) % n, (i + 1) * n + j) for i in range(m - 1) for j in range(n)]
        me = bpy.data.meshes.new(name)
        me.from_pydata(verts, [], faces)
        ob = bpy.data.objects.new(name, me)
        scene.collection.objects.link(ob)
        return ob

    arm = tube("arm", ARM, 40, 40, LONG)
    arm.modifiers.new("solid", "COLLISION")
    arm.collision.thickness_outer = 0.0015
    arm.collision.cloth_friction = 12.0
    cloth = tube("cloth", CLOTH, around, along, LONG * extra, 0.004)
    held = cloth.vertex_groups.new(name="held")
    cuff = int(along * CUFF / LONG / extra)
    held.add([i * around + j for i in range(cuff) for j in range(around)], 1.0, "REPLACE")
    held.add([i * around + j for i in range(along - 4, along) for j in range(around)], 1.0, "REPLACE")
    # both ends go to where they'll be: the far one slides up and turns a little
    cloth.shape_key_add(name="cut")
    worn = cloth.shape_key_add(name="worn")
    for i in range(along - 4, along):
        for j in range(around):
            v = worn.data[i * around + j].co
            c, s = math.cos(0.5), math.sin(0.5)
            worn.data[i * around + j].co = (v.x * c - v.y * s, v.x * s + v.y * c, v.z - LONG * (extra - 1.0))
    worn.value = 0.0
    worn.keyframe_insert("value", frame=1)
    worn.value = 1.0
    worn.keyframe_insert("value", frame=int(frames * 0.6))
    m = cloth.modifiers.new("cloth", "CLOTH")
    s = m.settings
    s.vertex_group_mass = "held"
    s.quality = 5
    s.mass = 0.25
    s.tension_stiffness = s.compression_stiffness = 40.0
    s.shear_stiffness = 8.0
    s.bending_stiffness = 5.0
    s.air_damping = 2.0
    s.effector_weights.gravity = 0.4
    m.collision_settings.distance_min = 0.0015
    m.collision_settings.use_self_collision = True
    m.collision_settings.self_distance_min = 0.0015
    m.point_cache.frame_end = frames
    scene.gravity = (0.0, -9.8, 0.0)
    scene.frame_end = frames
    for f in range(1, frames + 1):
        scene.frame_set(f)
        if f % 10 == 0:
            print("settling, %d of %d" % (f, frames), flush=True)
    out = cloth.evaluated_get(bpy.context.evaluated_depsgraph_get())
    at = np.array([v.co for v in out.data.vertices])
    print("settled", at.min(0).round(3), at.max(0).round(3), flush=True)
    return at.reshape(along, around, 3)


def unrolled(at, high, wide):
    """The cloth's distance from the arm's middle line, on an even grid: rows along, columns round."""
    p = at.reshape(-1, 3)
    z = p[:, 2]
    y = p[:, 1] / SQUASH
    a = np.arctan2(y, p[:, 0]) / math.tau % 1.0
    r = np.hypot(p[:, 0], y)
    from scipy.interpolate import griddata
    points = np.concatenate([np.stack([a + k, z / LONG * 1.6], 1) for k in (-1, 0, 1)])
    values = np.concatenate([r] * 3)
    keep = (points[:, 0] > -0.15) & (points[:, 0] < 1.15)
    gx, gy = np.meshgrid((np.arange(wide) + 0.5) / wide, (np.arange(high) + 0.5) / high * 1.6)
    out = griddata(points[keep], values[keep], (gx, gy), method="linear")
    out = np.where(np.isnan(out), radius(CLOTH, gy / 1.6 * LONG), out)
    return ndimage.gaussian_filter(out, (high / 230.0, wide / 200.0), mode=("nearest", "wrap"))


def drawn(size_u, size_v, folds):
    """What's sewn on it, and how it all looks: height added (m), the pictures' parts."""
    u, v = np.meshgrid((np.arange(size_u) + 0.5) / size_u, (np.arange(size_v) + 0.5) / size_v)
    z = v * LONG
    round_ = u * math.tau * 0.047  # (metres round it, near enough)
    girth = math.tau * 0.047
    h = np.zeros_like(u)
    thread = np.zeros_like(u)

    def row(away, along, pitch=0.0026, keep=1.0):
        nonlocal h, thread
        phase = (along / pitch) % 1.0 - 0.5
        t = np.sqrt(np.clip(1.0 - (phase / 0.36) ** 2, 0, 1)) * np.sqrt(np.clip(1.0 - (away / 0.00036) ** 2, 0, 1)) * keep
        h += t * 0.00025 - 0.00035 * bump(away, 0.0013) * keep
        thread = np.maximum(thread, t)

    # the cuff: a second thickness of cloth, stitched along both its edges
    h += 0.0012 * step(CUFF + 0.0004, CUFF - 0.0004, z) - 0.0006 * bump(z - CUFF - 0.0006, 0.0010)
    h -= 0.0016 * step(0.0014, 0.0, z)
    row(z - 0.0030, round_)
    row(z - CUFF + 0.0024, round_)
    row(z - CUFF + 0.0076, round_)
    # the tab that closes it, across the back of the wrist
    tx, tz = round_ - girth * 0.30, z - CUFF * 0.50
    qx, qz = np.abs(tx) - 0.030, np.abs(tz) - 0.0125
    tab = np.minimum(np.maximum(qx, qz), 0.0) + np.hypot(np.maximum(qx, 0.0), np.maximum(qz, 0.0)) - 0.002
    on = step(0.0004, -0.0004, tab)
    keep = 1.0 - on
    h = h * keep + on * 0.0030
    thread *= keep
    inner = -tab - 0.0024
    along = np.where(np.abs(qx) < np.abs(qz), tz, tx)
    row(inner, along, keep=on)
    h -= 0.0007 * bump(tab - 0.0008, 0.0012)
    # the long seam underneath, felled: a ridge between two rows
    seam = (u - 0.75) * girth + 0.0012 * noise(np.stack([np.zeros(u.size), v.ravel() * 14, u.ravel() * 0], 1)).reshape(u.shape)
    down = step(CUFF, CUFF + 0.002, z)
    h += down * 0.0007 * step(0.0055, 0.0045, np.abs(seam))
    for off in (-0.0036, 0.0036):
        row(seam - off, z, keep=down)
    # a patch over the elbow
    ex, ez = (u - 0.25) * girth, z - 0.262
    qx, qz = np.abs(ex) - 0.045, np.abs(ez) - 0.075
    patch = np.minimum(np.maximum(qx, qz), 0.0) + np.hypot(np.maximum(qx, 0.0), np.maximum(qz, 0.0)) - 0.012
    h += 0.0007 * step(0.0005, -0.0005, patch)
    along = np.where(np.abs(qx) < np.abs(qz), ez, ex)
    row(-patch - 0.0022, along, keep=(patch < 0) * 1.0)
    row(-patch - 0.0075, along, keep=(patch < 0) * 1.0)
    # crumples too small for the cloth that was let settle: soft, and drawn
    # out across the pull of the folds
    turn = u * math.tau
    p = np.stack([np.cos(turn) * 0.047, np.sin(turn) * 0.047, z], -1).reshape(-1, 3)
    loose = 1.0 - np.maximum(0.8 * on, 0.35 * step(CUFF, CUFF - 0.002, z))
    crumple = fbm(p * np.array((55.0, 55.0, 105.0)) + 3.0, 3).reshape(u.shape)
    crease = np.exp(-(noise(p * np.array((38.0, 38.0, 70.0)) + 9.0) / 0.05) ** 2).reshape(u.shape)
    mask = np.clip(0.2 + 2.0 * noise(p * 26.0 + 50.0), 0, 1).reshape(u.shape)
    h += loose * (0.0011 * crumple - 0.00045 * crease * mask)
    # ripstop: a fine weave, with a stouter thread every 5 mm
    pitch = 0.00062
    weave = 0.5 + 0.5 * np.sin(round_ / pitch * math.pi) * np.sin(z / pitch * math.pi)
    grid = np.maximum(bump((round_ / 0.0052) % 1.0 - 0.5, 0.085), bump((z / 0.0052) % 1.0 - 0.5, 0.085))
    fine = weave * 0.00005 + grid * 0.00009
    return h, fine, thread, grid, p, on


def main():
    ask = argparse.ArgumentParser()
    ask.add_argument("--out", default="build/gloves")
    ask.add_argument("--size", type=int, default=2048)
    ask.add_argument("--fresh", action="store_true", help="let the cloth settle again")
    ask.add_argument("--around", type=int, default=72)
    ask.add_argument("--along", type=int, default=120)
    a = ask.parse_args()
    os.makedirs(a.out, exist_ok=True)
    kept = os.path.join(a.out, "sleeve_cloth.npy")
    if a.fresh or not os.path.exists(kept):
        np.save(kept, settle())
    cloth = np.load(kept)
    wide, high = a.size, a.size
    folds = unrolled(cloth, 512, 512)
    # (most of the folds hang under the arm: turned to where he sees them, and
    # made a little deeper)
    folds = np.roll(folds, 200, axis=1)
    lie = ndimage.gaussian_filter(folds, (45, 60), mode=("nearest", "wrap"))
    folds = lie + (folds - lie) * 1.5
    # (the held cuff is flat: give it the slight lie of cloth that's been worn)
    big = np.clip(ndimage.zoom(folds, high / 512.0, order=1, mode="nearest"), 0.0, 0.2)[:high, :wide]
    # and drawn in a little at the wrist, dented where it's been handled
    around, back = np.meshgrid((np.arange(wide) + 0.5) / wide * math.tau, (np.arange(high) + 0.5) / high * LONG)
    end = step(CUFF + 0.012, CUFF - 0.006, back)
    dents = noise(np.stack([np.cos(around) * 1.7, np.sin(around) * 1.7, back * 22.0], -1).reshape(-1, 3) + 4.0).reshape(back.shape)
    big = big * (1.0 - 0.045 * end) + 0.0022 * dents * end
    h, fine, thread, grid, p, tab = drawn(wide, high, big)
    r = big + h + fine
    dz = LONG / high

    def coarse(field, step_):
        return ndimage.gaussian_filter(field, (step_[0], step_[1]), mode=("nearest", "wrap"))

    # ---- the mesh: the folds themselves, at a coarser grain
    n, m = a.around, a.along
    iv = np.linspace(0, 1, m)
    iu = np.linspace(0, 1, n + 1)
    soft = coarse(big + ndimage.gaussian_filter(h, 3), (high / m * 0.45, wide / n * 0.45))
    def look(field, uu, vv):
        padded = np.concatenate([field[:, -4:], field, field[:, :4]], 1)
        return ndimage.map_coordinates(padded, [np.clip(vv * high - 0.5, 0, high - 1), uu * wide - 0.5 + 4], order=1, mode="nearest")
    uu, vv = np.meshgrid(iu, iv)
    rr = look(soft, uu % 1.0, vv)
    rr[:, -1] = rr[:, 0]
    turn = uu * math.tau
    # (u runs from the thumb side over the back of the wrist)
    at = np.stack([np.cos(turn) * rr, np.sin(turn) * rr * SQUASH, FROM + vv * LONG], -1)
    du = np.gradient(at, axis=1)
    du[:, 0] = du[:, -1] = at[:, 1] - at[:, -2]
    dv = np.gradient(at, axis=0)
    normal = np.cross(du, dv)
    normal /= np.linalg.norm(normal, axis=-1, keepdims=True)
    if (normal[:, 0, 0]).mean() < 0:
        normal = -normal
    tangent = du / np.linalg.norm(du, axis=-1, keepdims=True)
    tangent -= normal * (tangent * normal).sum(-1, keepdims=True)
    tangent /= np.linalg.norm(tangent, axis=-1, keepdims=True)
    down = dv / np.linalg.norm(dv, axis=-1, keepdims=True)
    sign = np.sign((np.cross(normal, tangent) * -down).sum(-1))  # (green is up the picture)
    # the end of the cuff turned in, so no edge of it is paper thin
    idx = []
    for i in range(m - 1):
        for j in range(n):
            q = i * (n + 1) + j
            idx += [q, q + 1, q + n + 2, q, q + n + 2, q + n + 1]
    first = len(at.reshape(-1, 3))
    lip = at[0] * np.array((0.86, 0.86, 1.0)) + np.array((0.0, 0.0, 0.004))
    at_ = np.concatenate([at.reshape(-1, 3), at[0], lip])
    inward = np.tile(np.array((0.0, 0.0, -1.0)), (n + 1, 1))
    normal_ = np.concatenate([normal.reshape(-1, 3), inward, inward])
    tangent_ = np.concatenate([tangent.reshape(-1, 3), tangent[0], tangent[0]])
    sign_ = np.concatenate([sign.ravel(), sign[0], sign[0]])
    uv = np.stack([uu, vv], -1).reshape(-1, 2)
    edge = np.stack([iu, np.full(n + 1, 0.004)], 1)
    uv_ = np.concatenate([uv, edge, edge])
    for j in range(n):
        q = first + j
        idx += [q, q + n + 1, q + n + 2, q, q + n + 2, q + 1]
    idx = np.array(idx).reshape(-1, 3)
    # (wound so the front faces out as the game has it: clockwise)
    a0, b0, c0 = (at_[idx[:, k]] for k in range(3))
    out = (np.cross(b0 - a0, c0 - a0) * normal_[idx[:, 0]]).sum(-1) > 0
    idx[out] = idx[out][:, ::-1]
    json.dump({"at": at_.round(6).tolist(), "normal": normal_.round(4).tolist(), "tangent": np.concatenate([tangent_, sign_[:, None]], 1).round(4).tolist(),
        "uv": uv_.round(6).tolist(), "index": idx.reshape(-1).tolist()}, open(os.path.join(a.out, "sleeve.json"), "w"))
    print("%d triangles" % len(idx), flush=True)

    # ---- the pictures
    # (slopes the mesh already has are taken off: the picture holds the rest)
    base = look(soft, (np.arange(wide) + 0.5) / wide * np.ones((high, 1)), ((np.arange(high) + 0.5) / high)[:, None] * np.ones((1, wide)))
    rest = r - base
    sx = np.gradient(np.pad(rest, ((0, 0), (2, 2)), mode="wrap"), axis=1)[:, 2:-2] / (math.tau / wide * 0.047)
    sy = np.gradient(rest, dz, axis=0)
    nx, ny = -sx, sy
    k = 1.0 / np.sqrt(nx * nx + ny * ny + 1.0)
    normal_map = np.stack([nx * k, ny * k, k], -1) * 0.5 + 0.5
    # shut in: lower than what's round it
    shade = np.zeros_like(r)
    for far, much, deep in ((0.0012, 0.16, 0.0006), (0.005, 0.30, 0.0022), (0.014, 0.34, 0.0050)):
        s = (far / dz, far / (math.tau * 0.047 / wide))
        shade += much * np.clip((coarse(r, s) - r) / deep, -0.25, 1.0)
    ao = np.clip(1.0 - np.maximum(shade, 0.0) * 1.05, 0.0, 1.0)
    # what the print is worth here: dark in the folds, rubbed pale on top of
    # them, dusty in patches (0.5 is the print as it is)
    proud = np.clip(-shade * 4.0, 0.0, 1.0)
    dust = fbm(p * 24.0 + 11.0, 3).reshape(r.shape)
    wear = np.clip(0.5 + 1.4 * fbm(p * 70.0, 3).reshape(r.shape), 0, 1)
    value = 0.50 * (1.0 + 0.16 * dust + 0.025 * (grid - 0.2) + 0.30 * proud * wear) * (0.62 + 0.38 * ao)
    value = value * (1.0 + 0.10 * (fine / 0.00014 - 0.4))
    value = np.where(thread > 0.25, value * 1.35, value * (1.0 - 0.10 * tab))
    warm = step(0.05, 0.5, dust) * 0.35
    colour = np.stack([value * (1.0 + 0.10 * warm), value * (1.0 + 0.02 * warm), value * (1.0 - 0.14 * warm)], -1)
    rough = np.clip(0.90 - 0.06 * proud, 0, 1)
    surface = np.stack([ao, rough, (thread > 0.25) * 1.0], -1)
    from PIL import Image
    for name, picture in {"colour": colour, "normal": normal_map, "surface": surface}.items():
        Image.fromarray((np.clip(picture, 0, 1) * 255 + 0.5).astype(np.uint8)).save(os.path.join(a.out, "sleeve_%s.png" % name))


if __name__ == "__main__":
    main()
