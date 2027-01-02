"""Cut the broadleaf spray (assets/foliage/broadleaf.png) from Poly Haven's 4K sheet (Pillow + NumPy).

The sheet's mask keeps scraps of its own making round every leaf (straight bars and olive sheets), which
stood in the crowns as flat, hard-edged shapes. So each leaf and its stalk is traced here and only what lies
inside the trace is kept; the gaps the scraps filled hold more of the same leaves, behind the spray.
"""
import math
from pathlib import Path

import numpy as np
from PIL import Image, ImageChops, ImageDraw, ImageFilter

# The spray's place in the sheet (px), and the width the traces below are drawn at.
BOX = (2199, 140, 3501, 2580)
TRACED_WIDE = 868
SIZE = (546, 1024)
# Each leaf's outline, from its foot round (px of the trace).
LEAVES = [
    [(415, 366), (402, 310), (394, 250), (392, 190), (402, 140), (425, 98), (460, 62), (495, 36), (530, 29), (562, 40), (582, 72), (592, 115), (590, 165), (580, 215), (560, 258), (530, 298), (485, 335), (440, 355)],
    [(378, 506), (350, 468), (318, 425), (285, 385), (240, 350), (195, 333), (150, 328), (100, 335), (62, 350), (47, 385), (49, 425), (65, 460), (95, 492), (130, 512), (152, 520), (170, 540), (205, 554), (250, 561), (295, 555), (335, 535)],
    [(462, 682), (468, 640), (468, 590), (478, 545), (505, 505), (550, 470), (605, 435), (660, 395), (710, 374), (750, 369), (774, 385), (790, 430), (797, 490), (790, 550), (765, 600), (720, 645), (670, 675), (610, 694), (560, 697), (525, 692), (512, 679), (490, 682)],
    [(392, 860), (383, 820), (365, 780), (335, 740), (295, 710), (250, 694), (205, 698), (160, 714), (105, 708), (86, 725), (83, 765), (92, 810), (120, 850), (160, 882), (210, 905), (260, 913), (310, 908), (355, 890)],
    [(490, 1040), (494, 995), (515, 950), (550, 915), (600, 888), (660, 875), (720, 872), (780, 877), (825, 890), (848, 905), (857, 935), (845, 975), (815, 1020), (775, 1055), (720, 1080), (660, 1093), (600, 1092), (545, 1075)],
    [(408, 1190), (395, 1155), (365, 1118), (325, 1092), (280, 1083), (225, 1083), (170, 1100), (120, 1125), (85, 1150), (76, 1180), (85, 1215), (110, 1250), (150, 1280), (205, 1297), (265, 1298), (325, 1283), (370, 1250)],
    [(488, 1370), (495, 1325), (520, 1285), (560, 1255), (610, 1236), (660, 1230), (710, 1235), (760, 1250), (795, 1268), (806, 1295), (795, 1330), (770, 1365), (730, 1400), (680, 1422), (620, 1430), (565, 1415), (520, 1390)],
    [(402, 1474), (392, 1440), (365, 1405), (325, 1378), (275, 1365), (220, 1364), (165, 1378), (125, 1405), (107, 1435), (115, 1470), (140, 1505), (185, 1528), (240, 1536), (300, 1528), (355, 1505)],
]
# Along each stalk, and how wide a strip of the sheet to keep there.
STALKS = [
    ([(415, 362), (405, 376), (404, 440), (402, 510), (414, 600), (431, 688), (430, 770), (427, 860), (438, 950), (448, 1045), (441, 1190), (446, 1370), (441, 1480), (446, 1570), (455, 1626)], 20),
    ([(368, 508), (402, 512)], 20),
    ([(431, 690), (445, 680), (475, 680)], 22),
    ([(385, 856), (428, 862)], 20),
    ([(448, 1047), (470, 1044), (500, 1040)], 20),
    ([(400, 1194), (420, 1190), (441, 1192)], 18),
    ([(446, 1376), (465, 1371), (498, 1368)], 20),
    ([(392, 1472), (415, 1474), (441, 1486)], 20),
]
# The leaves behind: which one, its foot on the stalk, the way it points
# (degrees: 0 right, 90 up), its size, and whether it's mirrored.
BEHIND = [
    (5, (405, 440), 148, 0.95, False),
    (3, (404, 420), 28, 0.95, True),
    (7, (430, 760), 12, 0.9, True),
    (2, (436, 930), -172, 0.8, True),
    (1, (446, 1240), 40, 0.62, True),
    (4, (446, 1480), -14, 0.95, False),
    (0, (441, 1130), 20, 0.7, False),
]
BEHIND_TONE = 0.92
MASK_FLOOR = 100  # fainter than this in the sheet's mask is a scrap's soft edge


def outline(points, scale, steps=10):
    """A smooth closed curve through `points`, a hair inside them, in sheet pixels."""
    p = np.array(points, float)
    v = p - p.mean(0)
    p = p.mean(0) + v * (1 - 1.0 / np.linalg.norm(v, axis=1, keepdims=True))
    out = []
    for i in range(len(p)):
        a, b, c, d = p[i - 1], p[i], p[(i + 1) % len(p)], p[(i + 2) % len(p)]
        for t in np.arange(steps) / steps:
            q = 2 * b + (c - a) * t + (2 * a - 5 * b + 4 * c - d) * t**2 + (3 * b - a - 3 * c + d) * t**3
            out.append(tuple(scale * 0.5 * q))
    return out


def blurred(rgb, r):
    return np.asarray(Image.fromarray(np.clip(rgb, 0, 255).astype(np.uint8)).filter(ImageFilter.GaussianBlur(r))).astype(float)


def bleed(rgb, solid):
    """The leaves' colour carried out past their edges, so no rim takes the background's."""
    have = solid.copy()
    fill = np.where(have[..., None], rgb, 0.0)
    for r in (3, 6, 12, 24, 48, 96, 200):
        weight = blurred(have * 255.0, r) / 255
        colour = blurred(fill, r) / np.maximum(weight, 1e-3)[..., None]
        new = ~have & (weight > 0.05)
        fill[new] = colour[new]
        have |= new
    fill[~have] = rgb[solid].mean(0)
    return Image.fromarray(np.clip(fill, 0, 255).astype(np.uint8))


def leaf_behind(rgb, alpha, scale, which, foot, way, size, mirrored):
    """One of the spray's leaves by itself, moved to `foot`, turned to point `way`."""
    mask = Image.new("L", alpha.size)
    ImageDraw.Draw(mask).polygon(outline(LEAVES[which], scale), fill=255)
    leaf = rgb.point(lambda v: int(v * BEHIND_TONE)).convert("RGBA")
    leaf.putalpha(ImageChops.multiply(alpha, mask))
    p = np.array(LEAVES[which], float)
    tip = p[np.argmax(((p - p[0]) ** 2).sum(1))] - p[0]
    points = math.degrees(math.atan2(-tip[1], tip[0]))
    turn = math.radians(way - (180 - points if mirrored else points))
    co, si = math.cos(turn) / size, math.sin(turn) / size
    flip = -1 if mirrored else 1
    # (from the picture back to the sheet, as Image.transform wants it)
    a, b, d, e = flip * co, -flip * si, si, co
    fx, fy = foot[0] * scale, foot[1] * scale
    bx, by = p[0] * scale
    return leaf.transform(alpha.size, Image.Transform.AFFINE, (a, b, bx - a * fx - b * fy, d, e, by - d * fx - e * fy), Image.Resampling.BICUBIC)


def bake(sheet: Path, mask: Path, out: Path):
    alpha = Image.fromarray((np.asarray(Image.open(mask)) >> 8).astype(np.uint8)).crop(BOX)
    colour = Image.open(sheet).convert("RGB").crop(BOX)
    scale = alpha.width / TRACED_WIDE
    keep = Image.new("L", alpha.size)
    draw = ImageDraw.Draw(keep)
    for points in LEAVES:
        draw.polygon(outline(points, scale), fill=255)
    for points, wide in STALKS:
        draw.line([(x * scale, y * scale) for x, y in points], fill=255, width=round(wide * scale), joint="curve")
    alpha = ImageChops.multiply(alpha, keep).point(lambda v: 0 if v < MASK_FLOOR else v)
    solid = np.asarray(alpha.point(lambda v: 255 if v > 200 else 0).filter(ImageFilter.MinFilter(5))) > 0
    rgb = bleed(np.asarray(colour).astype(float), solid)
    card = Image.new("RGBA", alpha.size, (0, 0, 0, 0))
    for behind in BEHIND:
        card.alpha_composite(leaf_behind(rgb, alpha, scale, *behind))
    card.alpha_composite(Image.merge("RGBA", (*rgb.split(), alpha)))
    alpha = card.getchannel("A")
    rgb = bleed(np.asarray(card.convert("RGB")).astype(float), np.asarray(alpha) > 200)
    rgb = rgb.resize(SIZE, Image.Resampling.LANCZOS)
    rgb.putalpha(alpha.resize(SIZE, Image.Resampling.LANCZOS))
    rgb.save(out)
