"""Draws assets/foliage/twigs.png: one spray of bare twigs, as a locust or an
ash carries in November, a few long shoots wide enough to stay lines a little way
off (hairlines turn to specks), growing up from the middle of the card's foot. The
trees and scrub of a shelled windbreak wear it (BuildingFront.trunk, scrub).

    python3 tools/generated/twig_card.py
"""

import math
import random
from pathlib import Path

from PIL import Image, ImageDraw

SIZE = (768, 1024)
FINE = 3  # drawn this much larger, then brought down: soft edges on hairline twigs
OUT = Path(__file__).resolve().parents[2] / "assets/foliage/twigs.png"


def twig(marks, rng, x, y, heading, length, width, depth):
    """One twig, bending as it goes, with side shoots left and right by turns."""
    steps = max(4, int(length / 26))
    side = rng.choice((-1, 1))
    for i in range(steps):
        t = i / steps
        heading += rng.gauss(0, 0.075) - 0.02 * math.sin(heading)
        nx = x + math.sin(heading) * length / steps
        ny = y - math.cos(heading) * length / steps
        marks.append((depth, x, y, nx, ny, max(5.0, width * (1 - 0.7 * t))))
        x, y = nx, ny
        if depth < 2 and i > 1 and rng.random() < (0.38, 0.2)[depth]:
            shoot = heading + side * rng.uniform(0.3, 0.75)
            twig(marks, rng, x, y, shoot, length * rng.uniform(0.34, 0.62) * (1.1 - 0.5 * t), width * 0.58, depth + 1)
            side = -side


def main():
    rng = random.Random(41)
    marks = []
    twig(marks, rng, 384, 1020, -0.05, 840, 18, 0)
    twig(marks, rng, 380, 990, -0.26, 660, 13, 1)
    twig(marks, rng, 388, 980, 0.22, 600, 13, 1)
    alpha = Image.new("L", (SIZE[0] * FINE, SIZE[1] * FINE), 0)
    tone = Image.new("RGB", alpha.size, (88, 79, 68))
    ink, paint = ImageDraw.Draw(alpha), ImageDraw.Draw(tone)
    for depth, x0, y0, x1, y1, w in sorted(marks, key=lambda m: -m[0]):
        line = [x0 * FINE, y0 * FINE, x1 * FINE, y1 * FINE]
        wide = int(w * FINE)
        shade = rng.uniform(0.85, 1.12)
        base = [(92, 84, 73), (88, 79, 68), (88, 77, 65), (90, 77, 64)][depth]
        ink.line(line, fill=255, width=wide)
        paint.line(line, fill=tuple(int(c * shade) for c in base), width=wide + 6 * FINE)
        r = wide / 2
        ink.ellipse([line[2] - r, line[3] - r, line[2] + r, line[3] + r], fill=255)
    card = tone.resize(SIZE, Image.LANCZOS)
    card.putalpha(alpha.resize(SIZE, Image.LANCZOS))
    card.save(OUT)


if __name__ == "__main__":
    main()
