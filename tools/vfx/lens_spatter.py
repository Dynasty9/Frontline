"""Draws what lands on the lens when the player is hit or a round strikes
close to him on foot: assets/vfx/lens/spatter.png, read by under_fire.gdshader.

Red is blood: how thick it lies (0 none, 1 the middle of a drop). Green is
earth: up to a third, a film of dust, and over that the grit and lumps in it. Blue says how soon each drop or clod shows as more of it
lands: the low ones first, and for blood those nearest the edges, so a light
wound wets the corners and a bad one closes in.

    python3 tools/vfx/lens_spatter.py
"""
from pathlib import Path

import numpy as np
from PIL import Image

OUT = Path(__file__).resolve().parents[2] / "assets/vfx/lens/spatter.png"
W, H = 1024, 576
rng = np.random.default_rng(41)


def noise(cells: int, seed: int) -> np.ndarray:
    """Smooth noise, 0 to 1, `cells` bumps across."""
    r = np.random.default_rng(seed)
    grid = r.random((max(2, cells * H // W) + 2, cells + 2)).astype(np.float32)
    img = Image.fromarray(grid).resize((W, H), Image.Resampling.BICUBIC)
    return np.clip(np.asarray(img), 0.0, 1.0)


class Layer:
    """One kind of spatter: its thickness, and when each part of it shows."""

    def __init__(self) -> None:
        self.thick = np.zeros((H, W), np.float32)
        self.order = np.ones((H, W), np.float32)

    def drop(self, x: float, y: float, r: float, when: float, angle: float = 0.0, long: float = 1.0, rough: float = 0.25) -> None:
        """A drop `r` px across its short way, drawn out `long` times along `angle`, its edge uneven by `rough`."""
        reach = int(r * long * 1.8) + 4
        x0, x1 = max(0, int(x) - reach), min(W, int(x) + reach + 1)
        y0, y1 = max(0, int(y) - reach), min(H, int(y) + reach + 1)
        if x0 >= x1 or y0 >= y1:
            return
        yy, xx = np.mgrid[y0:y1, x0:x1].astype(np.float32)
        dx, dy = xx - x, yy - y
        u = dx * np.cos(angle) + dy * np.sin(angle)
        v = -dx * np.sin(angle) + dy * np.cos(angle)
        # (a flung drop is a tear: fat where it landed, thin behind)
        pinch = 1.0 + np.clip(-u / (r * long), 0.0, 1.0) * (long - 1.0) * 0.9
        d = np.hypot(u / long, v * pinch) / r
        turn = np.arctan2(v, u)
        a, b, c = rng.random(3) * 6.283
        edge = 1.0 + rough * (0.5 * np.sin(turn * 3 + a) + 0.3 * np.sin(turn * 5 + b) + 0.25 * np.sin(turn * 9 + c))
        dome = np.clip(1.0 - (d / edge) ** 2, 0.0, 1.0)
        here = dome > self.thick[y0:y1, x0:x1]
        near = d < 1.7  # (its place in the order reaches past its edge, so filtering never mixes two)
        o = self.order[y0:y1, x0:x1]
        o[here | (near & (self.thick[y0:y1, x0:x1] <= 0.0))] = when
        t = self.thick[y0:y1, x0:x1]
        np.maximum(t, dome, out=t)


def rim(x: float, y: float) -> float:
    """0 in the middle of the glass, 1 at its corners."""
    return float(np.hypot((x / W - 0.5) * 1.5, (y / H - 0.5) * 1.3))


blood = Layer()
for _ in range(70):  # splashes: a fat drop or two, and the fine spray flung out from them
    for _try in range(40):
        cx, cy = rng.random() * W, rng.random() * H
        if rim(cx, cy) > 0.52 + 0.25 * rng.random():
            break
    when = float(np.clip(1.08 - rim(cx, cy) + rng.normal(0, 0.14), 0.02, 0.95))
    way = np.arctan2(cy - H / 2, cx - W / 2) + rng.normal(0, 0.6)
    big = rng.random() ** 2
    for _ in range(rng.integers(1, 4)):
        blood.drop(cx + rng.normal(0, 4 + 9 * big), cy + rng.normal(0, 4 + 9 * big), 3 + 13 * big * rng.uniform(0.5, 1), when, way, rng.uniform(1.0, 1.5), 0.1)
    for _ in range(rng.integers(30, 90)):  # most of it no more than a mist
        far = rng.exponential(26 + 30 * big) + 6 + 12 * big
        a = way + rng.normal(0, 0.9)
        blood.drop(cx + np.cos(a) * far, cy + np.sin(a) * far, float(np.clip(rng.exponential(0.9) + 0.6, 0.6, 4.5)),
                   float(np.clip(when + rng.uniform(0, 0.2), 0, 0.98)), a, 1.0 + far / 50.0 * rng.random(), 0.06)

earth = Layer()
for _ in range(5200):  # grit, all over, nearly all of it fine
    earth.drop(rng.random() * W, rng.random() * H, float(np.clip(rng.exponential(0.75) + 0.5, 0.5, 4)), rng.random() ** 0.7, rng.random() * 6.3, rng.uniform(1, 1.4), 0.2)
for _ in range(120):  # a wet lump here and there, broken up as it hit
    cx, cy, when = rng.random() * W, rng.random() * H, rng.random()
    for _ in range(rng.integers(6, 16)):
        off = rng.exponential(6)
        a = rng.random() * 6.3
        earth.drop(cx + np.cos(a) * off, cy + np.sin(a) * off, 1 + rng.exponential(1.8), when, a, rng.uniform(1, 1.5), 0.25)
# under it a film of dust, in smears: the lowest third of green, which the shader shows all at once
film = np.clip((0.5 * noise(7, 1) + 0.3 * noise(19, 2) + 0.2 * noise(60, 3) - 0.4) * 1.5, 0.0, 0.34)
lumps = earth.thick * (0.6 + 0.4 * noise(300, 4))
earth.thick = np.where(lumps > 0.0, np.maximum(film, 0.34 + 0.66 * lumps), film)

# one order serves both: blood's where there's blood, the earth's elsewhere
order = np.where(blood.order < 1.0, blood.order, earth.order)
rgb = np.stack([blood.thick, earth.thick, order], axis=-1)
OUT.parent.mkdir(parents=True, exist_ok=True)
Image.fromarray((np.clip(rgb, 0, 1) * 255 + 0.5).astype(np.uint8), "RGB").save(OUT, optimize=True)
print(OUT, OUT.stat().st_size // 1024, "KB")
