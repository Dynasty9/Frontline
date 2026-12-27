"""Pack painted wall, sheet and cloth pictures into the same tiling colour and
normal/roughness pairs as the town's scans (bake_town_assets.py).

python tools/bake_painted_surfaces.py PICTURES [NAME ...]

PICTURES holds NAME.png, and NAME_height.png where the relief was drawn too;
elsewhere it's read from the picture's own light and dark. (Pillow, numpy)
"""

import sys
from pathlib import Path

import numpy as np
from PIL import Image

sys.path.insert(0, str(Path(__file__).resolve().parent))
from bake_town_assets import ASSETS, mean_colour

SIZE = 1024
# relief: how steep the normals are; rough: the roughness of the darkest and
# the lightest parts; soften: the share of each edge faded into the other;
# ridges: corrugations across the picture, drawn afresh and even
SURFACES = {
    "rubble_wall": {"relief": 9.0, "rough": (0.98, 0.86)},
    "field_stones": {"relief": 11.0, "rough": (0.98, 0.84)},
    "cast_concrete": {"relief": 2.5, "rough": (0.96, 0.86), "soften": 0.06},
    "painted_timber": {"relief": 4.0, "rough": (0.97, 0.84), "soften": 0.04},
    "tent_canvas": {"relief": 2.5, "rough": (0.98, 0.92), "soften": 0.06},
    "corrugated_sheet": {
        "relief": 2.0,
        "rough": (0.9, 0.72),
        "soften": 0.08,
        "ridges": 12,
    },
}


def blurred(field: np.ndarray, radius: float) -> np.ndarray:
    """A blur that runs on past the edges into the next tile."""
    across = np.fft.fftfreq(field.shape[1])
    down = np.fft.fftfreq(field.shape[0])[:, None]
    kept = np.exp(-2.0 * (np.pi * radius) ** 2 * (across**2 + down**2))
    return np.fft.ifft2(np.fft.fft2(field) * kept).real


def tiled(picture: np.ndarray, share: float) -> np.ndarray:
    """Fades the far edge into the near one, along both axes."""
    for _axis in range(2):
        band = int(len(picture) * share)
        if band:
            fade = np.linspace(0.0, 1.0, band)[:, None, None]
            kept = picture[:-band].copy()
            kept[:band] = picture[-band:] * (1.0 - fade) + picture[:band] * fade
            picture = kept
        picture = picture.swapaxes(0, 1)
    return picture


def bake(name: str, pictures: Path) -> list[float]:
    made = SURFACES[name]
    color = np.asarray(Image.open(pictures / f"{name}.png").convert("RGB"), np.float32)
    ridge = np.zeros(SIZE, np.float32)
    if "ridges" in made:
        # (the pictured ridges wander: their shading comes out, column by column)
        column = color.mean(axis=(0, 2))
        color = color * (column.mean() / column)[None, :, None]
        ridge = np.sin(np.arange(SIZE) / SIZE * made["ridges"] * 2 * np.pi)
    color = tiled(color, made.get("soften", 0.0))
    color = Image.fromarray(np.clip(color, 0, 255).astype(np.uint8))
    color = color.resize((SIZE, SIZE), Image.Resampling.LANCZOS)
    shade = np.asarray(color, np.float32) * (1.0 + 0.14 * ridge)[None, :, None]
    color = Image.fromarray(np.clip(shade, 0, 255).astype(np.uint8))
    color.save(ASSETS / f"{name}_color.jpg", quality=93)

    drawn = pictures / f"{name}_height.png"
    height = Image.open(drawn if drawn.exists() else ASSETS / f"{name}_color.jpg")
    height = height.convert("L").resize((SIZE, SIZE), Image.Resampling.LANCZOS)
    height = np.asarray(height, np.float32) / 255.0
    if not drawn.exists():  # (stains are flat: only the fine marks are relief)
        height = height - blurred(height, 12.0) + 0.5
    height = blurred(height, 1.0)
    # OpenGL normals: x to the right, y up the picture
    x = (np.roll(height, 1, 1) - np.roll(height, -1, 1)) * made["relief"]
    y = (np.roll(height, -1, 0) - np.roll(height, 1, 0)) * made["relief"]
    if "ridges" in made:
        x = x - 1.5 * np.roll(ridge, -SIZE // made["ridges"] // 4)[None, :]
    normal = np.dstack([x, y, np.ones_like(x)])
    normal /= np.linalg.norm(normal, axis=2, keepdims=True)
    low, high = np.percentile(height, [2, 98])
    level = np.clip((height - low) / (high - low), 0, 1)
    rough = made["rough"][0] + (made["rough"][1] - made["rough"][0]) * level
    surface = np.dstack([normal * 0.5 + 0.5, rough])
    surface = Image.fromarray((surface * 255 + 0.5).astype(np.uint8), "RGBA")
    surface.save(ASSETS / f"{name}_surface.png")
    return mean_colour(Image.open(ASSETS / f"{name}_color.jpg"))


def main(pictures: Path, names: list[str]) -> None:
    path = ASSETS / "material_means.tres"
    lines = path.read_text(encoding="utf-8").splitlines()
    for name in names or SURFACES:
        r, g, b = bake(name, pictures)
        line = f"metadata/{name} = Color({r:.7f}, {g:.7f}, {b:.7f}, 1)"
        old = next(
            (i for i, was in enumerate(lines) if was.startswith(f"metadata/{name} ")),
            None,
        )
        if old is None:
            lines.append(line)
        else:
            lines[old] = line
    path.write_text("\n".join(lines) + "\n", encoding="utf-8", newline="\n")


if __name__ == "__main__":
    main(Path(sys.argv[1]), sys.argv[2:])
