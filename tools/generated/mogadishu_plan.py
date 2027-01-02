#!/usr/bin/env python3
"""Lay the streets and houses of MogadishuMap out as they really lie.

Reads an OpenStreetMap extract of the quarter round the Olympic Hotel (the
streets there are the ones of 1993; many of the houses have been rebuilt on
the same plots since) and writes scripts/game/missions/mogadishu_plan.gd.

    curl -o quarter.osm \\
      'https://api.openstreetmap.org/api/0.6/map?bbox=45.3188,2.0438,45.3332,2.0582'
    python3 tools/generated/mogadishu_plan.py quarter.osm

The plan is turned 19.2 degrees so that the street grid runs square with the
map, and drawn at four fifths of its size, which brings National Street, the
Olympic Hotel and the first crash site into one 512 m battlefield.

The output is derived from OpenStreetMap data, (c) OpenStreetMap contributors,
and is available under the Open Database License 1.0.
"""

import heapq
import math
import sys
import xml.etree.ElementTree as ET
from pathlib import Path

LAT, LON = 2.0520, 45.3256
TURN = math.radians(19.2)
SCALE = 0.8
MIDDLE = (-15.0, 160.0)  # what of the turned plan is the middle of the map
HALF = 256.0
OUTSIDE = 500.0  # how far the city is still seen past that
OUT = Path(__file__).resolve().parents[2] / "scripts/game/missions/mogadishu_plan.gd"
NAMES = {
    "Wadada Howlwadaag": "HAWLWADIG",
    "Wadada 21-ka Noofambar": "FREEDOM",
    "Wadada Wadnaha": "NATIONAL",
    "Wadada Mareexaan": "MAREHAN",
}
# The ways the battle goes, by the junctions they pass (metres on the turned
# plan, before it is brought to the middle of the map and made smaller).
WAYS = {
    "TO_CRASH": ("On foot from the target house to the wreck: three blocks east, two north.", [(-120, 42), (35, 42), (35, -31), (99, -31)]),
    "RELIEF": ("The relief column: along National Street, up Hawlwadig Road past the hotel, across, and up Marehan Road.", [(298, 442), (-145, 446), (-147, 6), (75, 7), (76, -31)]),
    "WAY_OUT": ("Out at first light: back across to Hawlwadig Road and down it to National Street.", [(99, -31), (-146, -29), (-145, 446)]),
}
LANE = 2.4  # the least half a street is: a cart could always get down one
TRAFFIC = 3.0  # and of one the armour comes down
# Kept clear of houses, because the battle puts something of its own there: [x, z, half wide, half deep].
KEPT = [
    (-91.1, -83.9, 6.4, 10.0),  # the target house and its yard
    (-116.7, -23.2, 7.0, 13.4),  # the Olympic Hotel
    (-137.8, 211.1, 6.6, 8.0),  # the mosque
    (228.0, 239.0, 24.0, 10.0),  # where the city ends and the road to the airfield begins
    (-216.0, 207.0, 24.0, 11.0),  # the arms market
    (-209.0, -51.5, 27.0, 11.0),  # a corner of the Bakara market
]


def turned(p):
    return ((p[0] - MIDDLE[0]) * SCALE, (p[1] - MIDDLE[1]) * SCALE)


def place(lat, lon):
    x = (lon - LON) * 111253 * math.cos(math.radians(LAT))
    y = -(lat - LAT) * 110575
    u = x * math.cos(TURN) - y * math.sin(TURN)
    v = x * math.sin(TURN) + y * math.cos(TURN)
    return turned((u, v))


def read(path):
    root = ET.parse(path).getroot()
    node = {n.get("id"): place(float(n.get("lat")), float(n.get("lon"))) for n in root.iter("node")}
    for way in root.iter("way"):
        tags = {t.get("k"): t.get("v") for t in way.iter("tag")}
        refs = [n.get("ref") for n in way.iter("nd") if n.get("ref") in node]
        yield tags, refs, [node[r] for r in refs]


# --- streets ---------------------------------------------------------------------------


def clip(points, h):
    """The runs of a line inside the square of half-side h, cut at its edge."""
    runs, run = [], []
    inside = lambda p: abs(p[0]) <= h and abs(p[1]) <= h
    for a, b in zip(points, points[1:]):
        n = max(1, int(math.dist(a, b) / 1.0))
        for i in range(n + 1):
            p = (a[0] + (b[0] - a[0]) * i / n, a[1] + (b[1] - a[1]) * i / n)
            if inside(p):
                run.append(p)
            elif run:
                runs.append(run)
                run = []
    if run:
        runs.append(run)
    return [simplify(r) for r in runs if len(r) > 6]


def simplify(points, tolerance=0.35):
    if len(points) < 3:
        return points
    a, b = points[0], points[-1]
    far, at = 0.0, 0
    for i, p in enumerate(points[1:-1], 1):
        d = off_segment(p, a, b)
        if d > far:
            far, at = d, i
    if far <= tolerance:
        return [a, b]
    return simplify(points[: at + 1])[:-1] + simplify(points[at:])


def off_segment(p, a, b):
    dx, dy = b[0] - a[0], b[1] - a[1]
    t = ((p[0] - a[0]) * dx + (p[1] - a[1]) * dy) / max(1e-9, dx * dx + dy * dy)
    t = min(1.0, max(0.0, t))
    return math.hypot(p[0] - a[0] - dx * t, p[1] - a[1] - dy * t)


def between(line, edges):
    """Half the width between the houses, and how far to the left of the line
    their middle is: many streets were drawn along one of their edges."""
    sides = {-1: [], 1: []}
    for a, b in zip(line, line[1:]):
        length = math.dist(a, b)
        n = max(1, int(length / 4.0))
        ux, uy = (b[0] - a[0]) / length, (b[1] - a[1]) / length
        for i in range(n):
            p = (a[0] + (b[0] - a[0]) * (i + 0.5) / n, a[1] + (b[1] - a[1]) * (i + 0.5) / n)
            for side in (-1, 1):
                near = 99.0
                for e in edges:
                    along = (e[0] - p[0]) * ux + (e[1] - p[1]) * uy
                    across = ((e[1] - p[1]) * ux - (e[0] - p[0]) * uy) * side
                    if abs(along) < 1.5 and -1.0 < across < near:
                        near = across
                if near < 13.0:
                    sides[side].append(near)
    left, right = (sorted(sides[k]) for k in (1, -1))
    a = left[len(left) // 4] if left else 3.0
    b = right[len(right) // 4] if right else a
    return (a + b) / 2, (a - b) / 2


def shifted(line, by):
    """A line moved sideways."""
    out = []
    for i, p in enumerate(line):
        a, b = line[max(0, i - 1)], line[min(len(line) - 1, i + 1)]
        length = math.dist(a, b)
        out.append((p[0] - (b[1] - a[1]) / length * by, p[1] + (b[0] - a[0]) / length * by))
    return out


# --- houses ----------------------------------------------------------------------------


def area(poly):
    return abs(sum(a[0] * b[1] - b[0] * a[1] for a, b in zip(poly, poly[1:] + poly[:1]))) / 2


def holds(poly, x, y):
    odd = False
    for a, b in zip(poly, poly[1:] + poly[:1]):
        if (a[1] > y) != (b[1] > y) and x < (b[0] - a[0]) * (y - a[1]) / (b[1] - a[1]) + a[0]:
            odd = not odd
    return odd


def rectangles(poly):
    """A footprint as a few rectangles, squared to its longest wall."""
    a, b = max(zip(poly, poly[1:] + poly[:1]), key=lambda e: math.dist(*e))
    yaw = math.atan2(b[1] - a[1], b[0] - a[0])
    yaw = (yaw + math.pi / 4) % (math.pi / 2) - math.pi / 4
    c, s = math.cos(-yaw), math.sin(-yaw)
    flat = [(p[0] * c - p[1] * s, p[0] * s + p[1] * c) for p in poly]
    x0, x1 = min(p[0] for p in flat), max(p[0] for p in flat)
    y0, y1 = min(p[1] for p in flat), max(p[1] for p in flat)
    found = []
    if area(poly) > 0.86 * (x1 - x0) * (y1 - y0):
        found.append((x0, y0, x1, y1))
    else:
        step = 0.5
        nx, ny = int((x1 - x0) / step), int((y1 - y0) / step)
        free = [[holds(flat, x0 + (i + 0.5) * step, y0 + (j + 0.5) * step) for i in range(nx)] for j in range(ny)]
        for _ in range(5):
            size, box = biggest(free)
            if size * step * step < 7.0:
                break
            i0, j0, i1, j1 = box
            for j in range(j0, j1):
                for i in range(i0, i1):
                    free[j][i] = False
            if min(i1 - i0, j1 - j0) * step >= 2.4:
                found.append((x0 + i0 * step, y0 + j0 * step, x0 + i1 * step, y0 + j1 * step))
    c, s = math.cos(yaw), math.sin(yaw)
    for r in found:
        mx, my = (r[0] + r[2]) / 2, (r[1] + r[3]) / 2
        yield (mx * c - my * s, mx * s + my * c, r[2] - r[0], r[3] - r[1], yaw)


def biggest(free):
    best, box = 0, (0, 0, 0, 0)
    if not free:
        return best, box
    tall = [0] * len(free[0])
    for j, row in enumerate(free):
        stack = []
        for i in range(len(row) + 1):
            h = 0
            if i < len(row):
                tall[i] = tall[i] + 1 if row[i] else 0
                h = tall[i]
            start = i
            while stack and stack[-1][1] >= h:
                start, top = stack.pop()
                if top * (i - start) > best:
                    best, box = top * (i - start), (start, j + 1 - top, i, j + 1)
            stack.append((start, h))
    return best, box


def plots(rect, most=13.0):
    """What is one big modern block now was several houses then."""
    x, y, w, d, yaw = rect
    nx, ny = max(1, round(w / most + 0.2)), max(1, round(d / most + 0.2))
    c, s = math.cos(yaw), math.sin(yaw)
    for i in range(nx):
        for j in range(ny):
            if nx > 2 and ny > 2 and 0 < i < nx - 1 and 0 < j < ny - 1:
                continue  # (the yard in the middle)
            u, v = (i + 0.5) * w / nx - w / 2, (j + 0.5) * d / ny - d / 2
            yield (x + u * c - v * s, y + u * s + v * c, w / nx, d / ny, yaw)


def corners(h, grow=0.0):
    x, y, w, d, yaw = h
    c, s = math.cos(yaw), math.sin(yaw)
    w, d = w / 2 + grow, d / 2 + grow
    return [(x + u * c - v * s, y + u * s + v * c) for u, v in ((-w, -d), (w, -d), (w, d), (-w, d))]


def overlap(p, q):
    """How deep two convex shapes run into each other (0: they don't)."""
    deep = 1e9
    for shape in (p, q):
        for a, b in zip(shape, shape[1:] + shape[:1]):
            length = math.dist(a, b)
            nx, ny = (b[1] - a[1]) / length, (a[0] - b[0]) / length
            i = [v[0] * nx + v[1] * ny for v in p]
            j = [v[0] * nx + v[1] * ny for v in q]
            deep = min(deep, max(i) - min(j), max(j) - min(i))
            if deep <= 0.0:
                return 0.0
    return deep


def strips(roads):
    for road in roads:
        for a, b in zip(road[2], road[2][1:]):
            length = math.dist(a, b)
            if length > 0.2:
                mid = ((a[0] + b[0]) / 2, (a[1] + b[1]) / 2)
                yield (mid[0], mid[1], length + 2 * road[1], road[1] * 2 + 0.8, math.atan2(b[1] - a[1], b[0] - a[0]))


def cut(h, blocks):
    """A house with whatever stood in the way taken off the side it stood on,
    or None if too little is left to live in. Many have been built out over
    the street since."""
    for _ in range(40):
        mine = corners(h)
        hit = max(((overlap(mine, b), b) for b in blocks), key=lambda e: e[0], default=(0.0, None))
        if hit[0] < 0.02:
            return h
        x, y, w, d, yaw = h
        c, s = math.cos(yaw), math.sin(yaw)
        by = 0.3
        tries = []
        for u, v in ((1, 0), (-1, 0), (0, 1), (0, -1)):
            ox, oy = -u * by / 2, -v * by / 2
            t = (x + ox * c - oy * s, y + ox * s + oy * c, w - abs(u) * by, d - abs(v) * by, yaw)
            if min(t[2], t[3]) >= 2.6:
                tries.append((sum(overlap(corners(t), b) for b in blocks), -min(t[2], t[3]), t))
        if not tries:
            return None
        h = min(tries)[2]
    return None


def settle(houses, roads):
    """The houses with the streets and each other kept clear, each turned so
    that its front is the side nearest a street."""
    ways = [(s, corners(s)) for s in strips(roads)]
    kept = [corners((x, z, w * 2, d * 2, 0.0)) for x, z, w, d in KEPT]
    out, shapes = [], []
    for h in sorted(houses, key=lambda e: -e[2] * e[3]):
        reach = math.hypot(h[2], h[3]) / 2
        near = [c for s, c in ways if off_segment(h[:2], *ends(s)) < reach + s[3] / 2 + 0.5]
        near += kept + [c for o, c in shapes if math.dist(o[:2], h[:2]) < reach + math.hypot(o[2], o[3]) / 2 + 0.5]
        h = cut(h, near)
        if h is None or h[2] * h[3] < 8.0:
            continue
        shapes.append((h, corners(h, 0.06)))
        out.append(faced(h, roads))
    return out


def ends(s):
    c, d = math.cos(s[4]) * s[2] / 2, math.sin(s[4]) * s[2] / 2
    return (s[0] - c, s[1] - d), (s[0] + c, s[1] + d)


def blind(houses):
    """Which walls of each house stand against another's, as bits: 1 the front,
    2 the back, 4 the -x end, 8 the +x end. (No windows there, nor paint.)"""
    for h in houses:
        x, y, w, d, yaw = h
        near = [corners((*o[:4], -o[4]), 0.1) for o in houses if o is not h and math.dist(o[:2], h[:2]) < 20.0]
        c, s = math.cos(-yaw), math.sin(-yaw)
        bits = 0
        for bit, (u, v, a, b) in enumerate(((0, -d / 2 - 0.8, w, 0), (0, d / 2 + 0.8, w, 0), (-w / 2 - 0.8, 0, 0, d), (w / 2 + 0.8, 0, 0, d))):
            spots = [(u + a * k, v + b * k) for k in (-0.38, -0.13, 0.13, 0.38)]
            if all(any(holds(o, x + p * c - q * s, y + p * s + q * c) for o in near) for p, q in spots):
                bits |= 1 << bit
        yield (*h, bits)


def faced(h, roads):
    x, y, w, d, yaw = h
    best = None
    for k in range(4):
        a = yaw + k * math.pi / 2
        out = d / 2 if k % 2 == 0 else w / 2
        p = (x + math.sin(a) * out, y - math.cos(a) * out)
        far = min(off_segment(p, *e) - r[1] for r in roads for e in zip(r[2], r[2][1:]))
        if best is None or far < best[0] - 0.3:
            best = (far, k, a)
    _, k, a = best
    # (the game turns the other way about: from +x towards -z)
    a = -math.atan2(math.sin(a), math.cos(a))
    return (x, y, w if k % 2 == 0 else d, d if k % 2 == 0 else w, a)


# --- ways through ----------------------------------------------------------------------


def route(graph, a, b):
    nearest = lambda p: min(graph, key=lambda q: math.dist(p, q))
    a, b = nearest(a), nearest(b)
    cost, back, heap = {a: 0.0}, {}, [(0.0, a)]
    while heap:
        d, p = heapq.heappop(heap)
        if p == b:
            break
        for q, l in graph[p]:
            if d + l < cost.get(q, 1e9):
                cost[q], back[q] = d + l, p
                heapq.heappush(heap, (d + l, q))
    way = [b]
    while way[-1] != a:
        way.append(back[way[-1]])
    return simplify(way[::-1], 1.2)


def middled(way, roads):
    """A way along the streets as drawn, moved to the middles of them."""
    moves = []
    for a, b in zip(way, way[1:]):
        mid = ((a[0] + b[0]) / 2, (a[1] + b[1]) / 2)
        road = min(roads, key=lambda r: min(off_segment(mid, p, q) for p, q in zip(r[3], r[3][1:])))
        p, q = min(zip(road[3], road[3][1:]), key=lambda e: off_segment(mid, *e))
        turn = 1.0 if (q[0] - p[0]) * (b[0] - a[0]) + (q[1] - p[1]) * (b[1] - a[1]) > 0 else -1.0
        length = math.dist(a, b)
        by = road[4] * turn
        moves.append((-(b[1] - a[1]) / length * by, (b[0] - a[0]) / length * by))
    out = []
    for i, p in enumerate(way):
        near = moves[max(0, i - 1) : i + 1]
        out.append((p[0] + sum(m[0] for m in near), p[1] + sum(m[1] for m in near)))
    return out


def beyond(source):
    """The houses past the edge of the map, only ever seen from a way off: one block a plot."""
    for tags, _, pts in source:
        if "building" not in tags or len(pts) < 4:
            continue
        poly = pts[:-1] if pts[0] == pts[-1] else pts
        far = max(abs(sum(p[k] for p in poly) / len(poly)) for k in (0, 1))
        if not HALF - 4.0 < far < OUTSIDE or area(poly) < (22.0 if far < 350.0 else 55.0):
            continue
        for r in rectangles(poly):
            yield from (h for h in plots(r, 22.0) if min(h[2], h[3]) > 3.4 and max(map(abs, h[:2])) > HALF + max(h[2], h[3]) * 0.5 + 0.5)


def main():
    source = list(read(sys.argv[1]))
    footprints = []
    for tags, _, pts in source:
        if "building" in tags and len(pts) > 3:
            poly = pts[:-1] if pts[0] == pts[-1] else pts
            if max(abs(sum(p[k] for p in poly) / len(poly)) for k in (0, 1)) < HALF - 7.0 and area(poly) > 6.0:
                footprints.append(poly)
    edges = []
    for poly in footprints:
        for a, b in zip(poly, poly[1:] + poly[:1]):
            n = max(1, int(math.dist(a, b) / 1.0))
            edges += [(a[0] + (b[0] - a[0]) * i / n, a[1] + (b[1] - a[1]) * i / n) for i in range(n)]
    roads, graph, uses = [], {}, {}
    for tags, refs, pts in source:
        if tags.get("highway") in ("residential", "tertiary", "secondary", "unclassified", "service"):
            for r in refs:
                uses[r] = uses.get(r, 0) + 1
            for a, b in zip(pts, pts[1:]):
                if max(map(abs, a + b)) < HALF - 4.0:
                    graph.setdefault(a, []).append((b, math.dist(a, b)))
                    graph.setdefault(b, []).append((a, math.dist(a, b)))
            for line in clip(pts, HALF - 2.0):
                local = [e for e in edges if min(off_segment(e, a, b) for a, b in zip(line, line[1:])) < 15.0]
                name = next((v for k, v in NAMES.items() if tags.get("name", "").startswith(k)), "")
                half, off = between(line, local)
                if name == "NATIONAL":
                    half, off = 5.2, 0.0  # (one of its two carriageways)
                roads.append((name, min(8.0, max(LANE, half - 0.4)), shifted(line, off), line, off))
    ways = {}
    for name, (_what, stops) in WAYS.items():
        way = [turned(p) for p in stops]
        path = []
        for a, b in zip(way, way[1:]):
            path += route(graph, a, b)[1 if path else 0 :]
        ways[name] = simplify(path, 1.2)
        for a, b in zip(ways[name], ways[name][1:]):
            n = max(2, int(math.dist(a, b) / 6.0))
            for i in range(1, n):
                p = (a[0] + (b[0] - a[0]) * i / n, a[1] + (b[1] - a[1]) * i / n)
                k = min(range(len(roads)), key=lambda j: min(off_segment(p, *e) for e in zip(roads[j][3], roads[j][3][1:])))
                r = roads[k]
                roads[k] = (r[0], max(TRAFFIC, r[1]), *r[2:])
    houses = []
    for poly in footprints:
        for r in rectangles(poly):
            houses += list(plots(r))
    houses = list(blind(settle(houses, roads)))
    lines = []
    for r in houses:
        lines.append("\t%.1f, %.1f, %.1f, %.1f, %.3f, %d," % r)
    text = [
        "class_name MogadishuPlan",
        "extends RefCounted",
        "## Where the streets and the houses round the Olympic Hotel in Mogadishu are.",
        "## Laid out by tools/generated/mogadishu_plan.py: change that, not this.",
        "##",
        "## Derived from OpenStreetMap, (c) OpenStreetMap contributors, and available under",
        "## the Open Database License 1.0 (https://opendatacommons.org/licenses/odbl/1-0/).",
        "",
        "## Every street: [its name if the battle knows it by one, half its width, x, z, x, z ...].",
        "const STREETS := [",
    ]
    for name, wide, line, _, _ in roads:
        text.append('\t["%s", %.1f, %s],' % (name, wide, ", ".join("%.1f, %.1f" % p for p in line)))
    text.append("]")
    for name, (what, _stops) in WAYS.items():
        path = middled(ways[name], roads)
        text += ["", "## " + what, "const %s: Array[Vector3] = [%s]" % (name, ", ".join("Vector3(%.1f, 0, %.1f)" % p for p in path))]
    text += ["", "## Every house, six numbers each: x, z, how wide, how deep, how far it's turned (its front is\n## -z), and which of its walls stand against a neighbour's (1 front, 2 back, 4 the -x end, 8 the +x).", "const HOUSES: Array[float] = ["]
    text += lines + ["]"]
    far = list(beyond(source))
    text += ["", "## The houses past the edge of the map, five numbers each: x, z, how wide, how deep, how far turned.", "const OUTSIDE: Array[float] = ["]
    text += ["\t%.0f, %.0f, %.1f, %.1f, %.2f," % h for h in far] + ["]", ""]
    OUT.write_text("\n".join(text))
    print(len(roads), "streets", len(houses), "houses", len(far), "outside")
    return roads, houses, graph


if __name__ == "__main__":
    main()
