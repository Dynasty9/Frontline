"""Bake the building trim sheet: strips of worn cast concrete and painted
steel that the game's code lays along sills, lintels, slab edges, door frames
and plate edges (TrimSheet in scripts/game/structures/trim_sheet.gd, whose
STRIPS table matches the one here; tests/unit/trim_sheet.gd checks it).

python tools/bake_trim_sheet.py

A pixel is a millimetre: the sheet is 2 m long, repeating, and 1 m of strips
high. The concrete's grain is the town's own cast concrete (assets/town), so a
trim matches the wall beside it; the chips, bolts, welds and runs are drawn. Every strip is
brought to one light grey, so a part's own colour tints it. (Pillow, numpy)
"""

import sys
from pathlib import Path

import numpy as np
from PIL import Image

sys.path.insert(0, str(Path(__file__).resolve().parent))
from bake_town_assets import ASSETS

WIDTH, HEIGHT = 2048, 1024
GUTTER = 6  # each strip's border carried on past it, so mipmaps don't bleed
GREY = 0.62  # sRGB: what every strip averages (MaterialPresets.SCAN_PLAIN)
# name, height in millimetres, from the top of the sheet down
STRIPS = [
    ("edge", 160),
    ("lintel", 150),
    ("sill", 100),
    ("arris", 60),
    ("cap", 130),
    ("plate", 150),
    ("weld", 40),
    ("angle", 70),
    ("bar", 50),
]
rng = np.random.default_rng(1939)


def noise(h: int, across: float, down: float) -> np.ndarray:
    """Smooth noise repeating along x, its lumps `across` by `down` pixels:
    mean 0, deviation 1."""
    tall = h + int(4 * down) + 8
    field = rng.standard_normal((tall, WIDTH))
    fx = np.fft.fftfreq(WIDTH)
    fy = np.fft.fftfreq(tall)[:, None]
    kept = np.exp(-2 * np.pi**2 * ((fx * across) ** 2 + (fy * down) ** 2))
    field = np.fft.ifft2(np.fft.fft2(field) * kept).real[:h]
    return (field - field.mean()) / field.std()


def step(lo: float, hi: float, v: np.ndarray) -> np.ndarray:
    t = np.clip((v - lo) / (hi - lo), 0, 1)
    return t * t * (3 - 2 * t)


def grid(h: int) -> tuple[np.ndarray, np.ndarray]:
    y, x = np.mgrid[0:h, 0:WIDTH].astype(np.float64)
    return x + 0.5, y + 0.5


def every(x: np.ndarray, pitch: float, first: float) -> np.ndarray:
    """How far along x each pixel is from the nearest of a repeated row."""
    return (x - first + pitch / 2) % pitch - pitch / 2


def rounded(h: int, radius: float, top=True, bottom=True) -> np.ndarray:
    """A strip whose long edges turn over with `radius`: depth in mm."""
    _x, y = grid(h)
    out = np.zeros((h, WIDTH))
    for on, d in ((top, y), (bottom, h - y)):
        if on:
            t = np.clip(1 - d / radius, 0, 1)
            out -= radius * (1 - np.sqrt(np.clip(1 - (t * 0.92) ** 2, 0, 1)))
    return out


def chips(
    h: int, reach: float, share: float, top=True, bottom=True, size=1.0
) -> np.ndarray:
    """Where the arris has been knocked off, 0 to 1: bites up to `reach` in
    from the strip's edges, along about `share` of its length."""
    _x, y = grid(h)
    edge = np.full((h, WIDTH), 1e6)
    if top:
        edge = np.minimum(edge, y)
    if bottom:
        edge = np.minimum(edge, h - y)
    bite = noise(h, 26 * size, 30 * size) + 0.5 * noise(h, 8 * size, 8 * size)
    bite = bite + 0.3 * noise(h, 2.5, 2.5)
    cut = np.quantile(bite, 1 - share)
    deep = np.clip(bite - cut, 0, None) ** 0.8 * reach * 0.6
    return step(0.0, 2.5, np.minimum(deep, reach * 1.3) - edge)


class Concrete:
    scan = None

    def __init__(self, h: int, worn=1.0):
        if Concrete.scan is None:
            pic = Image.open(ASSETS / "cast_concrete_color.jpg").convert("L")
            Concrete.scan = np.asarray(pic, np.float64) / 255.0
        at = int(rng.integers(0, 1024))
        rows = (np.arange(h) + at) % 1024
        grain = np.tile(Concrete.scan, (1, 2))[rows]
        self.h = h
        self.tone = (grain / grain.mean())[..., None] * np.ones(3)
        fine = noise(h, 1.2, 1.2)
        self.height = 0.18 * fine + 0.5 * noise(h, 30, 20)
        self.rough = 0.9 + 0.02 * fine
        # the air holes a pour leaves on its face
        pits = step(2.75, 3.3, noise(h, 2.6, 2.6)) * worn
        self.height -= 2.2 * pits
        self.tone *= (1 - 0.42 * pits)[..., None]

    def broken(self, mask: np.ndarray, depth: float) -> None:
        """The arris gone: a rough paler face of stones and sand, set back."""
        stones = noise(self.h, 4.5, 4.5)
        self.height -= mask * (depth + 1.1 * stones + 0.7 * noise(self.h, 1.6, 1.6))
        fresh = np.array([1.17, 1.13, 1.05]) * (1 + 0.09 * stones)[..., None]
        self.tone += (fresh - self.tone) * (mask * 0.72)[..., None]
        self.rough = self.rough + mask * 0.06

    def runs(self, share: float, colour: tuple, strength: float, top=0.0) -> None:
        """What the rain carried down the face, in narrow streaks."""
        _x, y = grid(self.h)
        band = noise(self.h, 6, 200) + 0.8 * noise(self.h, 40, 240)
        cut = np.quantile(band, 1 - share)
        # (each runs its own length down and thins out as it goes)
        reach = self.h * (0.55 + 0.3 * noise(1, 9, 1))
        fade = 1 - step(0, 1, y / np.maximum(reach, self.h * 0.15))
        streak = step(cut, cut + 2.2, band) * fade * step(top - 1, top + 6, y)
        streak = streak * (0.7 + 0.3 * step(-1, 1, noise(self.h, 3, 9))) * strength
        self.tone *= 1 + (np.array(colour) - 1) * streak[..., None]


class Steel:
    """Painted plate: smooth, orange-peeled, chipped to dull metal and rust."""

    def __init__(self, h: int):
        self.h = h
        self.height = 0.05 * noise(h, 4, 4) + 0.25 * noise(h, 60, 40)
        mott = noise(h, 45, 30)
        self.tone = (1 + 0.035 * mott + 0.015 * noise(h, 3, 3))[..., None] * np.ones(3)
        self.rough = 0.62 + 0.03 * mott

    def worn(self, mask: np.ndarray) -> None:
        """Paint gone from `mask`: bright where it's rubbed, rust in the pits."""
        rust = step(-1.2, 0.9, noise(self.h, 7, 6) + 0.8 * noise(self.h, 1.8, 1.8))
        bare = np.array([1.12, 1.1, 1.07])
        brown = np.array([0.6, 0.44, 0.33])
        under = bare + (brown - bare) * rust[..., None]
        self.tone += (under - self.tone) * mask[..., None]
        self.rough = self.rough + mask * (rust * 0.38 - 0.08 - self.rough + 0.6)
        self.height -= 0.35 * mask

    def bolts(self, pitch: float, row: float, radius: float) -> None:
        """A row of hexagon heads on washers, each turned its own way, with
        the rust that has wept from it."""
        x, y = grid(self.h)
        dx = every(x, pitch, pitch / 2)
        dy = y - row
        which = np.floor(x / pitch).astype(int)
        turn = rng.uniform(0, np.pi / 3, which.max() + 1)[which]
        hexed = np.zeros_like(x)
        for i in range(3):
            a = turn + i * np.pi / 3
            hexed = np.maximum(hexed, np.abs(dx * np.cos(a) + dy * np.sin(a)))
        round_ = np.hypot(dx, dy)
        washer = 1 - step(radius * 1.5 - 1, radius * 1.5 + 1, round_)
        head = 1 - step(radius - 1.6, radius + 0.6, hexed)
        self.height += 1.6 * washer + 5.0 * head
        near = step(radius * 2.1, radius * 1.3, round_) * (1 - washer)
        self.tone *= (1 - 0.45 * near)[..., None]
        weep = np.exp(-((dx / (radius * 0.55)) ** 2)) * step(0, radius, dy)
        weep = (
            weep
            * np.exp(-np.clip(dy, 0, None) / 45)
            * (0.5 + 0.5 * rng.random(which.max() + 1)[which])
        )
        self.tone *= (
            1
            + (np.array([0.85, 0.6, 0.42]) - 1) * (weep * 0.8 * (1 - washer))[..., None]
        )
        self.worn(head * step(0.75, 1.3, noise(self.h, 6, 6)) * 0.9)

    def bead(self, row: float, width: float) -> None:
        """A weld: the ripples each stroke left, heat-dulled either side."""
        x, y = grid(self.h)
        wander = 1.2 * noise(self.h, 40, 400)
        d = (y - row - wander) / (width / 2)
        crown = np.sqrt(np.clip(1 - d * d, 0, 1))
        ripple = ((x + 5 * d * d + 1.5 * noise(self.h, 14, 200)) % (WIDTH / 256)) / (
            WIDTH / 256
        )
        self.height += crown * (3.2 + 1.1 * ripple)
        self.tone *= (1 - 0.3 * np.exp(-((np.abs(d) - 1.05) ** 2) / 0.05))[..., None]
        self.worn(step(0.1, 0.6, crown) * step(0.9, 1.6, noise(self.h, 10, 6)) * 0.8)


def edges_worn(s: Steel, reach: float, share: float) -> None:
    """Paint rubbed thin along a steel part's edges and knocked off in flakes."""
    _x, y = grid(s.h)
    rub = np.exp(-((np.minimum(y, s.h - y) / 3.0) ** 2))
    s.tone *= (1 + 0.16 * rub * step(-0.6, 0.8, noise(s.h, 30, 30)))[..., None]
    s.worn(chips(s.h, reach, share, size=0.4) * 0.9)


def draw(name: str, h: int):
    x, y = grid(h)
    if name == "edge":  # a slab's edge or a cast frame: both arrises chipped
        s = Concrete(h)
        s.height += rounded(h, 9)
        # the print of the shutter boards it was poured against
        lap = np.exp(-(((y - h * 0.52 - 0.8 * noise(h, 90, 400)) / 1.3) ** 2))
        s.height += 1.0 * lap
        # and of the ties through them, plugged with mortar
        hole = np.hypot(every(x, 512, 256), y - h * 0.3)
        plug = 1 - step(9, 11, hole)
        s.height -= 3.5 * plug
        s.tone *= (1 - 0.2 * plug - 0.3 * np.exp(-(((hole - 11) / 1.6) ** 2)))[
            ..., None
        ]
        s.runs(0.22, (0.62, 0.6, 0.56), 0.8)
        s.broken(chips(h, 38, 0.42), 6.0)
    elif name == "lintel":  # chipped below, where the wet gets to the steel
        s = Concrete(h)
        s.height += rounded(h, 5)
        s.runs(0.14, (0.68, 0.66, 0.62), 0.6)
        spall = chips(h, 44, 0.24, top=False)
        s.broken(chips(h, 16, 0.25), 3.5)
        s.broken(spall, 6.0)
        # a bar showing along the deepest of it, rusted
        bar = np.exp(-(((y - (h - 17)) / 3.6) ** 4)) * step(0.6, 0.95, spall)
        s.height += 5.0 * bar
        s.tone += (np.array([0.66, 0.4, 0.26]) - s.tone) * (bar * 0.9)[..., None]
        crack = np.abs(noise(h, 60, 45) + 0.12 * noise(h, 5, 5))
        crack = np.exp(-((crack / 0.018) ** 2)) * step(0.4, 1.0, noise(h, 160, 300))
        s.height -= 1.6 * crack
        s.tone *= (1 - 0.5 * crack)[..., None]
    elif name == "sill":  # the nose of a sill, rain over it for years
        s = Concrete(h)
        s.height += rounded(h, 14, bottom=False) + rounded(h, 6, top=False)
        s.runs(0.3, (0.6, 0.59, 0.54), 0.8)
        s.broken(chips(h, 26, 0.4), 5.0)
    elif name == "arris":  # a corner knocked about for its whole length
        s = Concrete(h)
        s.height += rounded(h, 12)
        s.broken(chips(h, 34, 0.5), 5.0)
    elif name == "cap":  # a top: pitted, the skin washed off the sand
        s = Concrete(h, 1.4)
        s.height += rounded(h, 5) + 0.35 * noise(h, 2.2, 2.2)
        damp = step(0.3, 1.5, noise(h, 70, 45))
        s.tone *= 1 + (np.array([0.72, 0.74, 0.62]) - 1) * (damp * 0.7)[..., None]
        s.broken(chips(h, 18, 0.2), 3.0)
    elif name == "plate":  # a plate bolted down along its edge
        s = Steel(h)
        s.height += rounded(h, 4)
        lap = step(h * 0.5 - 1.5, h * 0.5 + 1.5, y)
        s.height += 4.0 * (1 - lap)
        s.tone *= (1 - 0.4 * np.exp(-(((y - h * 0.5 - 3) / 3.5) ** 2)))[..., None]
        s.worn(
            np.exp(-(((y - h * 0.5 + 2.5) / 2.5) ** 2))
            * step(0.0, 0.9, noise(h, 22, 6))
        )
        s.bolts(128, h * 0.25, 11)
        edges_worn(s, 12, 0.32)
        s.worn(step(2.3, 2.6, noise(h, 4, 4) + 0.25 * noise(h, 1.5, 1.5)) * 0.9)
    elif name == "weld":
        s = Steel(h)
        s.bead(h / 2, 13)
    elif name == "angle":  # a steel angle's leg, screwed back at intervals
        s = Steel(h)
        s.height += rounded(h, 5)
        r = np.hypot(every(x, 256, 128), y - h * 0.5)
        sunk = 1 - step(7, 9, r)
        slot = sunk * np.exp(-(((every(x, 256, 128) + (y - h * 0.5) * 0.6) / 1.5) ** 2))
        s.height -= 1.2 * sunk + 1.6 * slot
        s.tone *= (1 - 0.35 * np.exp(-(((r - 9) / 1.8) ** 2)) - 0.4 * slot)[..., None]
        edges_worn(s, 15, 0.42)
        s.worn(step(2.3, 2.6, noise(h, 4, 4) + 0.25 * noise(h, 1.5, 1.5)) * 0.9)
    else:  # a flat bar or handrail, rubbed bright along its edges
        s = Steel(h)
        s.height += rounded(h, 7)
        edges_worn(s, 13, 0.55)
    return s


def blur(field: np.ndarray, radius: float) -> np.ndarray:
    pad = int(radius * 3)
    tall = np.pad(field, ((pad, pad), (0, 0)), mode="edge")
    fx = np.fft.fftfreq(tall.shape[1])
    fy = np.fft.fftfreq(tall.shape[0])[:, None]
    kept = np.exp(-2 * np.pi**2 * radius**2 * (fx**2 + fy**2))
    return np.fft.ifft2(np.fft.fft2(tall) * kept).real[pad:-pad]


def linear(v: np.ndarray) -> np.ndarray:
    return np.where(v <= 0.04045, v / 12.92, ((v + 0.055) / 1.055) ** 2.4)


def srgb(v: np.ndarray) -> np.ndarray:
    v = np.clip(v, 0, 1)
    return np.where(v <= 0.0031308, 12.92 * v, 1.055 * v ** (1 / 2.4) - 0.055)


def main() -> None:
    colour = np.full((HEIGHT, WIDTH, 3), GREY)
    surface = np.zeros((HEIGHT, WIDTH, 4))
    surface[:] = (0.5, 0.5, 1.0, 0.9)
    at = 0
    for name, h in STRIPS:
        s = draw(name, h)
        height = s.height
        # dirt lies in the hollows, and edges stand clear of it
        hollow = np.clip((blur(height, 7) - height) / 4.0, -1, 1)
        tone = (
            s.tone
            * (1 - 0.42 * np.clip(hollow, 0, 1) + 0.1 * np.clip(-hollow, 0, 1))[
                ..., None
            ]
        )
        lit = linear(np.clip(tone * GREY, 0, 1))
        lit *= linear(np.array(GREY)) / lit.mean(axis=(0, 1))
        dx = (np.roll(height, -1, 1) - np.roll(height, 1, 1)) / 2
        dy = np.gradient(height, axis=0)
        n = np.dstack([-dx, dy, np.ones_like(dx)])  # OpenGL: y up the picture
        n /= np.linalg.norm(n, axis=2, keepdims=True)
        packed = np.dstack([n * 0.5 + 0.5, np.clip(s.rough, 0.4, 1)])
        rows = np.clip(np.arange(-GUTTER, h + GUTTER), 0, h - 1)
        colour[at : at + len(rows)] = srgb(lit)[rows]
        surface[at : at + len(rows)] = packed[rows]
        print(f'"{name}": Vector2({at + GUTTER}, {h}),')
        at += len(rows)
    assert at <= HEIGHT, at
    colour = Image.fromarray((colour * 255 + 0.5).astype(np.uint8))
    colour.save(ASSETS / "trim_sheet_color.jpg", quality=93)
    surface = Image.fromarray((surface * 255 + 0.5).astype(np.uint8), "RGBA")
    surface.save(ASSETS / "trim_sheet_surface.png")


if __name__ == "__main__":
    main()
