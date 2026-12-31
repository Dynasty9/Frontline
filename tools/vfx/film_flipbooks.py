#!/usr/bin/env python3
"""Cut a filmed blast out of its coloured screen and pack it into a flipbook.

    python tools/vfx/film_flipbooks.py shell CLIP.mp4 [--preview build/shell.jpg]

What each clip needs (its first frame, the ground line, how much of the
picture to keep) is in films.json beside this. Three files come out, in
assets/blast_films/:

  NAME_color.webp  the blast's own colours and how thick it is, 8 x 8 frames
  NAME_shape.webp  which way each billow faces (red, green: right and up) and
                   how it moves to the next frame (blue, alpha)
  NAME_bounds.png  the box each frame's blast fills, so nothing empty is drawn

Every film plays its first frames one for one, when everything happens, and
strides through the rest. Needs numpy, opencv-python-headless and pillow.
"""
import argparse
import json
from pathlib import Path

import cv2
import numpy as np
from PIL import Image

ROOT = Path(__file__).resolve().parents[2]
OUT = ROOT / "assets/blast_films"
FRAMES = 64
# how many of the clip's frames are kept one for one (PLAIN in blast_film.gdshader)
PLAIN = 30
TILE = 384
SHAPE = 192
EARTH = 0.21  # how bright thrown earth is in the sheets (sRGB, the mean of its thick part)
MELT = 14  # how many frames a looping fire's end takes to melt into its start
FLOW_REACH = 0.125  # the furthest a texel moves between two frames, in tiles


def smooth(low, high, x):
    t = np.clip((x - low) / (high - low), 0.0, 1.0)
    return t * t * (3.0 - 2.0 * t)


def read_clip(path):
    clip = cv2.VideoCapture(str(path))
    frames = []
    while True:
        ok, frame = clip.read()
        if not ok:
            break
        frames.append(frame[..., ::-1])
    return frames


def cut_out(frame, plate, film):
    """The blast's colour (straight, 0 to 1) and opacity: how much of the
    screen's own colour is left at each pixel says how much of it shows."""
    image = frame.astype(np.float32) / 255.0
    screen_kind = film.get("screen", "blue")

    def excess_of(picture):
        red, green, blue = (picture[..., c] for c in range(3))
        if screen_kind == "blue":
            return blue - np.maximum(red, green)
        if screen_kind == "green":
            return green - np.maximum(red, blue)
        return np.minimum(green, blue) - red  # (cyan: a pale blue sky of a screen)

    # the screen darkens as the blast shades it: measured again in every
    # frame, from the parts of it that are still clear
    ratio = excess_of(image) / np.maximum(excess_of(plate), 0.05)
    clear = ratio > np.percentile(ratio, 97) * 0.93
    gain = float(np.median(ratio[clear]))
    screen = plate * (np.median(image[clear], axis=0) / np.maximum(np.median(plate[clear], axis=0), 0.02))
    alpha = 1.0 - ratio / max(gain, 0.05)
    # (the screen is never quite even, and thick smoke keeps a breath of its colour)
    alpha = np.clip((alpha - film.get("floor", 0.05)) / (film.get("ceiling", 0.93) - film.get("floor", 0.05)), 0.0, 1.0)
    colour = (image - (1.0 - alpha[..., None]) * screen) / np.maximum(alpha[..., None], 0.08)
    colour = np.clip(colour, 0.0, 1.0)
    # (its last trace of the screen: earth and smoke are never bluer than they are green)
    if screen_kind == "blue":
        # (nor greener than they are red: thin dust is dust, not a tinge of the screen)
        colour[..., 1] = np.minimum(colour[..., 1], colour[..., 0])
        colour[..., 2] = np.minimum(colour[..., 2], colour[..., 1])
    elif screen_kind == "green":
        colour[..., 1] = np.minimum(colour[..., 1], colour[..., [0, 2]].max(axis=2))
    else:
        colour[..., 1] = np.minimum(colour[..., 1], colour[..., 0])
        colour[..., 2] = np.minimum(colour[..., 2], colour[..., 1])
    return colour, alpha


def fire_of(colour, young):
    """How much of each pixel is flame, not earth: brown is orange too, but dim.
    While the charge burns (`young`) even its dim edge is flame."""
    orange, bright = ((0.1, 0.25), (0.3, 0.5)) if young else ((0.3, 0.5), (0.5, 0.75))
    burning = smooth(*orange, colour[..., 0] - colour[..., 2]) * smooth(*bright, colour[..., 0]) + smooth(0.55, 0.8, colour.min(axis=2))
    return np.clip(burning, 0.0, 1.0)


def level(colour, alpha, near, young):
    """Brings thrown earth to one brightness (EARTH) all through its film, so the
    ground's tint and the battle's light decide it, and keeps its torn edges
    from showing paler than the earth they are torn from. Fire is left be."""
    earth = 1.0 - fire_of(colour, young)
    weight = earth * (alpha > 0.85)
    if weight.sum() < 60.0:
        weight = earth * alpha + 1e-4
    mean = float((colour.mean(axis=2) * weight).sum() / weight.sum())
    gain = np.clip(EARTH / max(mean, 0.02), 0.6, 2.2)
    limit = near.mean(axis=2) * 1.15
    pale = np.minimum(1.0, limit / np.maximum(colour.mean(axis=2), 0.01))
    scale = 1.0 + (gain * (1.0 + (pale - 1.0) * (1.0 - smooth(0.6, 0.95, alpha))) - 1.0) * earth
    return np.clip(colour * scale[..., None], 0.0, 1.0)


def bleed(colour, alpha):
    """Carries the blast's colour out past its edges, so filtering and
    compression never pull the empty picture's black into its rim."""
    out = colour * alpha[..., None]
    weight = alpha.copy()
    total, amount = out.copy(), weight.copy()
    for size in (3, 9, 27, 81):
        soft = cv2.GaussianBlur(out, (0, 0), size)
        part = cv2.GaussianBlur(weight, (0, 0), size)
        need = np.clip(1.0 - amount * 8.0, 0.0, 1.0)
        filled = soft / np.maximum(part[..., None], 1e-5)
        take = need * (part > 1e-4)
        total += filled * take[..., None] * 0.125
        amount += take * 0.125
    return np.clip(total / np.maximum(amount[..., None], 1e-4), 0.0, 1.0)


def facing(colour, alpha):
    """Which way each billow faces: filmed under an even sky, a cloud is
    bright where it swells out and dark in its folds, and rounds off to
    nothing at its edges."""
    light = colour.max(axis=2) * alpha
    height = 1.6 * cv2.GaussianBlur(np.sqrt(alpha), (0, 0), SHAPE * 0.045)
    height += 0.9 * cv2.GaussianBlur(light, (0, 0), SHAPE * 0.018)
    height += 0.35 * cv2.GaussianBlur(light, (0, 0), SHAPE * 0.007)
    x = -cv2.Sobel(height, cv2.CV_32F, 1, 0, ksize=3) * 4.5
    y = cv2.Sobel(height, cv2.CV_32F, 0, 1, ksize=3) * 4.5
    length = np.sqrt(x * x + y * y + 1.0)
    return x / length, y / length


def torn(colour, alpha, share):
    """The first fire of some clips is a block with upright sides. This tears it
    into a fan, narrow where it leaves the ground and cooler towards its sides,
    by `share` (0 to 1)."""
    filled = np.argwhere(alpha > 0.3)
    if share <= 0.0 or not len(filled):
        return colour, alpha
    (top, left), (bottom, right) = filled.min(axis=0), filled.max(axis=0)
    yy, xx = np.mgrid[0:TILE, 0:TILE].astype(np.float32)
    middle, half = (left + right) / 2.0, max((right - left) / 2.0, 1.0)
    height = np.clip((bottom - yy) / max(bottom - top, 1), 0.0, 1.0)
    # (its tongues lean out from the foot, so the tears run along them)
    lean = (xx - middle) / (half * (0.5 + 0.6 * height))
    noise = cv2.GaussianBlur(np.random.default_rng(7).random((16, 48), np.float32), (0, 0), 0.7)
    noise = (noise - noise.min()) / (noise.max() - noise.min())
    ragged = cv2.remap(noise, np.float32(lean * 6.0 + 24.0), np.float32(height * 4.0 + 4.0), cv2.INTER_CUBIC, borderMode=cv2.BORDER_REFLECT)
    reach = 0.42 + 0.75 * np.sqrt(height) + (ragged - 0.5) * 0.6
    across = np.abs(xx - middle) / half
    cool = share * smooth(reach - 0.55, reach + 0.05, across)[..., None] * np.array([0.05, 0.55, 0.9])
    return np.float32(colour * (1.0 - cool)), np.float32(alpha * (1.0 - share * smooth(reach - 0.2, reach + 0.12, across)))


def carried(frame, flow, share):
    """The picture with each part of it moved `share` of the way along `flow`."""
    yy, xx = np.mgrid[0 : frame.shape[0], 0 : frame.shape[1]].astype(np.float32)
    return cv2.remap(frame, xx - flow[..., 0] * share, yy - flow[..., 1] * share, cv2.INTER_LINEAR, borderMode=cv2.BORDER_REPLICATE).astype(np.float32)


def looped(clip, first):
    """A steady fire's FRAMES frames, the last of them melting into the ones
    just before the first, so the film runs round without a jump. Each flame of
    the one is carried over to where the other has it as they melt: laid over
    each other where they stood, they showed as two fires, each a ghost."""
    out = []
    finder = cv2.DISOpticalFlow_create(cv2.DISOPTICAL_FLOW_PRESET_MEDIUM)
    for i in range(FRAMES):
        frame = clip[first + i]
        back = float(smooth(FRAMES - MELT, FRAMES, i))
        if back > 0.0:
            other = clip[first + i - FRAMES]
            grey = [cv2.GaussianBlur(v[..., 0], (0, 0), 5) for v in (frame, other)]
            there, here = (cv2.GaussianBlur(finder.calc(a, b, None), (0, 0), 9) for a, b in (grey, grey[::-1]))
            frame = np.uint8(carried(frame, there, back) * (1.0 - back) + carried(other, here, 1.0 - back) * back + 0.5)
        out.append(frame)
    return out


def pack(name, clip_path, preview):
    film = json.loads((Path(__file__).parent / "films.json").read_text())[name]
    global TILE
    # (a fire burns on in front of the eye, where a blast is gone in a moment: it is kept finer)
    TILE = film.get("tile", TILE)
    clip = read_clip(clip_path)
    plate = clip[0].astype(np.float32) / 255.0
    first = film["first"]
    # the piece of the picture kept: x, y of its top left and its side, as
    # shares of the picture's own side, its bottom edge on the ground
    side = len(plate)
    left, top, span = (round(v * side) for v in film["crop"][:3])
    # (a low, wide cloud's picture is less high than it is wide: a fourth share)
    tall = round(film["crop"][3] * side) if len(film["crop"]) > 3 else span
    ground = round(film.get("ground", 2.0) * side)
    last = min(film.get("last", len(clip) - 1), len(clip) - 1)
    rest = np.linspace(first + PLAIN, last, FRAMES - PLAIN).round().astype(int)
    picks = list(range(first, first + PLAIN)) + list(rest)
    if film.get("loop"):
        # (a fire that was burning from the start has no empty screen to go by: a patch over it is)
        plate[:] = np.median(plate[: side // 8].reshape(-1, 3), axis=0)
        clip, picks, first = looped(clip, first), list(range(FRAMES)), 0
    if ground < side:
        # (the strip of ground is no part of the screen)
        plate[ground:] = plate[ground - 12]
    colours, alphas, faces = [], [], []
    yy, xx = np.mgrid[0:TILE, 0:TILE].astype(np.float32) / (TILE - 1)
    # (soft: a cloud that leaves the picture thins away before its edge)
    soft = film.get("soft", 0.08)
    # (counted from where the clip's picture starts: a crop can reach above it)
    sky = max(-top / tall, 0.0)
    edge = smooth(0.0, soft, xx) * smooth(0.0, soft, 1.0 - xx) * smooth(sky, sky + film.get("roof", soft), yy)
    edge *= smooth(0.0, 0.012, 1.0 - yy) if ground < side else smooth(0.0, 0.03, 1.0 - yy)
    if ground >= side:
        # (from above the late cloud runs out of the picture: it ends in a round, not a square)
        edge *= 1.0 - smooth(0.38, 0.5, np.hypot(xx - 0.5, yy - 0.5))
    for pick in picks:
        young = pick - first < film.get("burns", 8)
        colour, alpha = cut_out(clip[pick], plate, film)
        alpha[ground:] = 0.0
        shift = np.float32([[1, 0, -left], [0, 1, -top]])
        colour, alpha = (cv2.warpAffine(v, shift, (span, tall), borderValue=0) for v in (colour, alpha))
        premultiplied = cv2.resize(colour * alpha[..., None], (TILE, TILE), interpolation=cv2.INTER_AREA)
        alpha = cv2.resize(alpha, (TILE, TILE), interpolation=cv2.INTER_AREA)
        colour = premultiplied / np.maximum(alpha[..., None], 0.004)
        # (a thin wisp's own colour is mostly guesswork: it takes that of the cloud it comes off)
        solid = alpha ** 3
        near = cv2.GaussianBlur(colour * solid[..., None], (0, 0), 9) / np.maximum(cv2.GaussianBlur(solid, (0, 0), 9)[..., None], 1e-4)
        colour = near + (colour - near) * smooth(0.12, 0.55, alpha)[..., None]
        if film.get("earth"):
            # (what the screen's colour hides in thin dust is that it is dust)
            light = colour.mean(axis=2, keepdims=True)
            colour = colour + (light * np.array([1.09, 1.0, 0.9], np.float32) - colour) * np.maximum(1.0 - smooth(0.35, 0.95, alpha), film.get("even", 0.0))[..., None] * (1.0 - fire_of(colour, young))[..., None]
            if film.get("level", True):
                colour = level(np.clip(colour, 0.0, 1.0), alpha, near, young)
        if film.get("loop"):
            # (flame is never bluer than half its green: what's left of the
            # screen in its thin foot made that plum)
            colour[..., 2] = np.minimum(colour[..., 2], colour[..., 1] * 0.55)
        if "torn" in film:
            colour, alpha = torn(colour, alpha, 1.0 - smooth(0.5, 1.0, (pick - first) / film["torn"]))
        if young and film.get("earth"):
            # (the fire's glow on the screen behind it is no part of it)
            alpha *= smooth(0.3, 0.8, alpha)
        if "glow" in film:
            # (nor is the haze of light round a flame too bright for the lens)
            alpha *= smooth(film["glow"] * 0.6, film["glow"], alpha)
        alpha *= edge
        alpha[alpha < 0.012] = 0.0
        colours.append(bleed(colour, alpha))
        alphas.append(alpha)
        small = cv2.resize(colour, (SHAPE, SHAPE), interpolation=cv2.INTER_AREA)
        faces.append(facing(small, cv2.resize(alpha, (SHAPE, SHAPE), interpolation=cv2.INTER_AREA)))
    colour_atlas = np.zeros((TILE * 8, TILE * 8, 4), np.uint8)
    shape_atlas = np.zeros((SHAPE * 8, SHAPE * 8, 4), np.uint8)
    bounds = np.zeros((1, FRAMES, 4), np.uint8)
    flow = cv2.DISOpticalFlow_create(cv2.DISOPTICAL_FLOW_PRESET_MEDIUM)
    marks = []
    for colour, alpha in zip(colours, alphas):
        mark = 0.35 * alpha + 0.65 * colour.max(axis=2) * alpha
        marks.append(np.uint8(np.clip(cv2.resize(mark, (SHAPE, SHAPE), interpolation=cv2.INTER_AREA), 0, 1) * 255))
    for i in range(FRAMES):
        row, column = divmod(i, 8)
        tile = np.dstack([colours[i], alphas[i]])
        colour_atlas[row * TILE:(row + 1) * TILE, column * TILE:(column + 1) * TILE] = np.uint8(np.clip(tile, 0, 1) * 255 + 0.5)
        motion = np.zeros((SHAPE, SHAPE, 2), np.float32)
        if i + 1 < FRAMES or film.get("loop"):
            motion = cv2.GaussianBlur(flow.calc(marks[i], marks[(i + 1) % FRAMES], None), (0, 0), 1.6) / (SHAPE * FLOW_REACH)
        x, y = faces[i]
        tile = np.dstack([x, y, motion[..., 0], motion[..., 1]]) * 0.5 + 0.5
        shape_atlas[row * SHAPE:(row + 1) * SHAPE, column * SHAPE:(column + 1) * SHAPE] = np.uint8(np.clip(tile, 0, 1) * 255 + 0.5)
        filled = np.argwhere(alphas[i] > 0.02)
        box = [128, 128, 128, 128]
        if len(filled):
            low, high = filled.min(axis=0) / TILE, (filled.max(axis=0) + 1) / TILE
            box = [np.floor(low[1] * 255), np.floor(low[0] * 255), np.ceil(high[1] * 255), np.ceil(high[0] * 255)]
        bounds[0, i] = box
    OUT.mkdir(parents=True, exist_ok=True)
    Image.fromarray(colour_atlas).save(OUT / f"{name}_color.webp", quality=95, alpha_quality=92, exact=True, method=4)
    Image.fromarray(shape_atlas).save(OUT / f"{name}_shape.webp", quality=90, alpha_quality=90, exact=True, method=4)
    Image.fromarray(bounds).save(OUT / f"{name}_bounds.png")
    if preview:
        # over a mid grey, as the game would lay it on the field
        a = colour_atlas[..., 3:] / 255.0
        Image.fromarray(np.uint8(colour_atlas[..., :3] * a + np.array([116, 128, 92]) * (1.0 - a))).resize((1536, 1536)).save(preview, quality=88)
    union = np.max(alphas, axis=0)
    filled = np.argwhere(union > 0.3)
    print(name, "fills", (filled.min(axis=0) / TILE).round(2), (filled.max(axis=0) / TILE).round(2),
          "seconds", (picks[-1] - first) / 24.0, "bytes", sum(f.stat().st_size for f in OUT.glob(f"{name}_*")))


parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
parser.add_argument("name")
parser.add_argument("clip", type=Path)
parser.add_argument("--preview", type=Path)
options = parser.parse_args()
pack(options.name, options.clip, options.preview)
