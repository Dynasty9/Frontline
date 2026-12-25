"""Pack photographed rooms into the window-room atlas, assets/rooms/rooms.jpg.

The rooms seen through house windows (WindowRooms, the glass shader's interior
mapping) were first painted by tools/rooms/bake_rooms.gd: plain rooms built in
the engine and photographed from as far out as they are deep, so the back wall
fills the middle half of the picture. Those renders are now only the layout
guide. Each was repainted as a photograph of a real room with the same camera,
walls and furniture (an image model given the render and a description of the
room), once by day and once at night with its lamps lit. This packs those
pictures into the atlas the shader reads: 4 rooms across and 4 down by day, the
same 16 again below by night, in the order bake_rooms.gd numbers them.

    python tools/launch.py look --res 448x324 --scene res://tools/rooms/bake_rooms.tscn   # the layout guide
    python tools/rooms/photo_atlas.py DIR    # DIR holds day/00.png..15.png and night/00.png..15.png

The pictures keep their own light, but they come out of the model brighter or
darker than the shader was tuned for (it was tuned on the baked rooms). So each
half of the atlas is brought to the baked atlas's mean brightness: by day by a
plain gain, at night by an exposure curve that lifts the dark room without
blowing out the lamps.
"""

import math
import sys
from pathlib import Path

import numpy as np
from PIL import Image

TILE = (896, 648)
COLS, ROWS = 4, 4
OUT = Path(__file__).resolve().parents[2] / "assets" / "rooms" / "rooms.jpg"
# mean linear luminance of each half of the baked atlas the shader was tuned on
DAY_MEAN = 0.119
NIGHT_MEAN = 0.07  # (the baked rooms' 0.133 is far brighter than a real room by lamplight; this keeps the dark corners)


def to_linear(a: np.ndarray) -> np.ndarray:
    return np.where(a <= 0.04045, a / 12.92, ((a + 0.055) / 1.055) ** 2.4)


def to_srgb(a: np.ndarray) -> np.ndarray:
    a = np.clip(a, 0.0, 1.0)
    return np.where(a <= 0.0031308, a * 12.92, 1.055 * a ** (1 / 2.4) - 0.055)


def luminance(a: np.ndarray) -> float:
    return float((a @ np.array([0.2126, 0.7152, 0.0722], dtype=np.float32)).mean())


def load(path: Path) -> np.ndarray:
    im = Image.open(path).convert("RGB").resize(TILE, Image.LANCZOS)
    return to_linear(np.asarray(im, dtype=np.float32) / 255.0)


def expose(tiles: list[np.ndarray], target: float) -> list[np.ndarray]:
    """1 - exp(-k x) / (1 - exp(-k)), k found by bisection: lifts the shadows, keeps 1 at 1."""

    def curve(x: np.ndarray, k: float) -> np.ndarray:
        return (1.0 - np.exp(-k * x)) / (1.0 - math.exp(-k))

    lo, hi = 0.01, 40.0
    for _ in range(40):
        k = 0.5 * (lo + hi)
        mean = np.mean([luminance(curve(t, k)) for t in tiles])
        lo, hi = (k, hi) if mean < target else (lo, k)
    return [curve(t, 0.5 * (lo + hi)) for t in tiles]


def main() -> None:
    src = Path(sys.argv[1])
    day = [load(src / "day" / f"{i:02d}.png") for i in range(COLS * ROWS)]
    night = [load(src / "night" / f"{i:02d}.png") for i in range(COLS * ROWS)]
    gain = DAY_MEAN / np.mean([luminance(t) for t in day])
    day = [t * gain for t in day]
    night = expose(night, NIGHT_MEAN)
    atlas = np.zeros((TILE[1] * ROWS * 2, TILE[0] * COLS, 3), dtype=np.uint8)
    for half, tiles in enumerate((day, night)):
        for i, t in enumerate(tiles):
            x, y = (i % COLS) * TILE[0], (i // COLS + half * ROWS) * TILE[1]
            atlas[y : y + TILE[1], x : x + TILE[0]] = np.round(
                to_srgb(t) * 255.0
            ).astype(np.uint8)
    Image.fromarray(atlas).save(OUT, quality=90)
    print(f"day gain {gain:.3f}; wrote {OUT}")


if __name__ == "__main__":
    main()
