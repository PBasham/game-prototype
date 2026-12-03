#!/usr/bin/env python3
"""Phase 119: placeholder textures for the building blocks that go with the beams (from
art/concepts/timber): seamless 128x128 (2 art pixels per world pixel, like the Timber
Frame Wall), used for the block and its back wall (the game shades walls darker).

  python3 tools/make_building_art.py           # writes only missing files
  python3 tools/make_building_art.py --force   # overwrites them

Writes assets/terrain/<id>.png (and <id>_wall.png where there's a wall), and
assets/items/icons/<item>.png (32x32), assets/items/held/<item>.png (7x7) for:
  wood_paneling, wood_paneling_horizontal, wood_shingles, fieldstone, wattle_and_daub
"""
import math
import os
import sys

import numpy as np
from PIL import Image

ROOT = os.path.join(os.path.dirname(__file__), "..")
FORCE = "--force" in sys.argv
S = 128

DARKEST = (30, 19, 12)
EDGE = (42, 27, 17)
GRAIN = (62, 41, 26)
MID = (78, 52, 33)
MID2 = (86, 58, 37)
LIGHT = (102, 70, 44)
NAIL = (110, 110, 118)


def h(x, y, s=0):
    n = (x * 374761393 + y * 668265263 + s * 2246822519) & 0xFFFFFFFF
    n = (n ^ (n >> 13)) * 1274126177 & 0xFFFFFFFF
    return (n ^ (n >> 16)) & 255


def mix(a, b, k):
    return tuple(int(a[i] + (b[i] - a[i]) * k) for i in range(3))


def paneling(x, y):
    """Vertical boards 8 art px wide, staggered board ends every 64, nails."""
    bx = x // 8
    off = (h(bx % 16, 0, 3) % 4) * 16
    jy = (y + off) % 64
    k = x % 8
    if k == 0:
        return DARKEST
    if k == 1:
        return LIGHT
    if k == 7:
        return EDGE
    if jy == 0:
        return DARKEST
    if jy == 1:
        return LIGHT
    if jy in (3, 60) and k == 4:
        return NAIL
    s = h(x % S, 0, 5) % 5
    c = GRAIN if s == 0 else (MID2 if s == 1 else MID)
    if h(x % S, (y % S) // 3, 7) % 37 == 0:
        c = GRAIN
    return c


def paneling_horizontal(x, y):
    """The same boards lying down."""
    return paneling(y, x)


def shingles(x, y):
    """Overlapping rows 8 tall, 16 wide, staggered by half."""
    row = y // 8
    sx = (x + (row % 2) * 8) % 16
    ry = y % 8
    c = MID if h(((x + (row % 2) * 8) // 16) % 8 + row * 31, row % 16, 17) % 2 else MID2
    if ry >= 6:
        return DARKEST if ry == 7 else EDGE  # the lip's shadow
    if sx == 0:
        return EDGE
    if ry == 0:
        return LIGHT
    if h(x % S, y % S, 19) % 29 == 0:
        return GRAIN
    return c


def wattle(x, y):
    """Wattle and daub: pale clay daub, woven sticks showing where it's thin."""
    base = (128, 108, 80)
    c = mix(base, (112, 92, 66), (h((x // 2) % 64, (y // 2) % 64, 11) % 9) / 12)
    thin = h((x // 16) % 8, (y // 16) % 8, 13) % 3 == 0
    rod = (y + int(2 * math.sin(2 * math.pi * (x + (y // 6) * 8) / 32))) % 6
    if thin and rod in (0, 1):
        c = (98, 72, 44) if rod == 0 else (84, 60, 36)
    return c


def _fieldstone():
    """Rounded fieldstones in soft dark mortar (no outlines), 64 px period."""
    rng = np.random.default_rng(3)
    n, P = 22, 64
    pts = rng.random((n, 2)) * P
    tone = rng.random(n)
    ys, xs = np.mgrid[0:P, 0:P].astype(np.float32)
    d1 = np.full((P, P), 1e9)
    d2 = np.full((P, P), 1e9)
    idx = np.zeros((P, P), int)
    for i, (px, py) in enumerate(pts):
        dx = xs - px
        dy = ys - py
        dx -= P * np.round(dx / P)
        dy -= P * np.round(dy / P)
        d = np.sqrt(dx * dx * 0.7 + dy * dy * 1.4)
        c = d < d1
        d2 = np.where(c, d1, np.minimum(d2, d))
        d1 = np.where(c, d, d1)
        idx = np.where(c, i, idx)
    edge = d2 - d1
    base = (92, 88, 80)
    grid = []
    for y in range(P):
        row = []
        for x in range(P):
            c = mix(base, (base[0] + 30, base[1] + 28, base[2] + 24), tone[idx[y, x]])
            g = max(0.0, 1.0 - edge[y, x] / 2.0)
            c = mix(c, (48, 44, 40), g * 0.8)
            row.append(c)
        grid.append(row)
    return grid


_FS = _fieldstone()


def fieldstone(x, y):
    return _FS[y % 64][x % 64]


def make(fn):
    img = Image.new("RGBA", (S, S))
    px = img.load()
    for y in range(S):
        for x in range(S):
            px[x, y] = fn(x, y) + (255,)
    return img


def save(img, rel):
    path = os.path.join(ROOT, rel)
    if os.path.exists(path) and not FORCE:
        print("kept", rel)
        return
    os.makedirs(os.path.dirname(path), exist_ok=True)
    img.save(path)
    print("wrote", rel)


# id: (texture, has a block, has a wall)
MATERIALS = {
    "wood_paneling": (paneling, True, True),
    "wood_paneling_horizontal": (paneling_horizontal, True, True),
    "wood_shingles": (shingles, True, False),
    "fieldstone": (fieldstone, True, True),
    "wattle_and_daub": (wattle, False, True),
}


def main():
    for mid, (fn, block, wall) in MATERIALS.items():
        img = make(fn)
        if block:
            save(img, "assets/terrain/%s.png" % mid)
        if wall:
            save(img, "assets/terrain/%s_wall.png" % mid)
        icon = img.crop((0, 0, 32, 32)) if block else img.crop((0, 0, 64, 64)).resize((32, 32), Image.Resampling.BOX)
        save(icon, "assets/items/icons/%s.png" % mid)
        save(img.crop((0, 0, 32, 32)).resize((7, 7), Image.Resampling.BOX), "assets/items/held/%s.png" % mid)


if __name__ == "__main__":
    main()
