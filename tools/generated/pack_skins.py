"""Packs the painted birds' pictures into the strips the game loads (needs Pillow).

    python3 tools/generated/pack_skins.py SOURCES_DIR

SOURCES_DIR holds the generated GLB files. Each strip is one kind of bird: a
square picture for each species, side by side in the order PaintedBirds numbers
them, imported as a texture array. A species' file must be a repaint of the same
model that bake_parts.gd baked the kind's triangles from, or its picture won't fit.
"""

from __future__ import annotations

import io
import json
import struct
import sys
from pathlib import Path

from PIL import Image

OUT = Path(__file__).resolve().parents[2] / "assets/birds"
STRIPS = {
    "songbirds": ["sparrow", "starling", "pigeon", "sanderling"],
    "ducks": ["duck", "hen"],
    "eagle_perched": ["perch"],
}
SIDE = 512


def picture(path: Path) -> Image.Image:
    data = path.read_bytes()
    length = struct.unpack("<I", data[12:16])[0]
    doc = json.loads(data[20 : 20 + length])
    view = doc["bufferViews"][doc["images"][0]["bufferView"]]
    start = 28 + length + view.get("byteOffset", 0)
    return Image.open(io.BytesIO(data[start : start + view["byteLength"]])).convert("RGB")


def main() -> None:
    sources = Path(sys.argv[1])
    for name, species in STRIPS.items():
        strip = Image.new("RGB", (SIDE * len(species), SIDE))
        for i, one in enumerate(species):
            skin = picture(sources / f"{one}.glb").resize((SIDE, SIDE), Image.Resampling.LANCZOS)
            strip.paste(skin, (i * SIDE, 0))
        strip.save(OUT / f"{name}.jpg", quality=92)
        print(f"{name}.jpg: {', '.join(species)}")


if __name__ == "__main__":
    main()
