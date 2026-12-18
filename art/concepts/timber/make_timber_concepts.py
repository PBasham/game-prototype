#!/usr/bin/env python3
"""Concepts only (not game content): blocks and back walls to go with the thick dark
beams (Phase 117c). Writes art/concepts/timber/timber_concepts.png: swatches of each
material (tiled) and a mock cabin built from them with the real beam art.

  python3 art/concepts/timber/make_timber_concepts.py
"""
import math
import os

import numpy as np
from PIL import Image, ImageDraw, ImageFont

HERE = os.path.dirname(__file__)
ROOT = os.path.join(HERE, "..", "..", "..")
T = 16  # art px per tile (detail 2)


def h(x, y, s=0):
    n = (x * 374761393 + y * 668265263 + s * 2246822519) & 0xFFFFFFFF
    n = (n ^ (n >> 13)) * 1274126177 & 0xFFFFFFFF
    return (n ^ (n >> 16)) & 255


def mix(a, b, k):
    return tuple(int(a[i] + (b[i] - a[i]) * k) for i in range(3))


def tex(w, h_, fn):
    img = Image.new("RGB", (w, h_))
    px = img.load()
    for y in range(h_):
        for x in range(w):
            px[x, y] = fn(x, y)
    return img


# Dark wood, matching the beams.
W_DARK = (42, 27, 17)
W_MID = (78, 52, 33)
W_MID2 = (86, 58, 37)
W_GRAIN = (62, 41, 26)
W_LIGHT = (102, 70, 44)


def paneling(x, y, dark=1.0):
    """Patrick's paneling: vertical dark boards, 8 px wide, offset joints, nails."""
    bx = x // 8
    off = (h(bx, 0, 3) % 4) * 16
    jy = (y + off) % 64
    k = x % 8
    if k == 0:
        c = (30, 19, 12)
    elif k == 1:
        c = W_LIGHT
    elif k == 7:
        c = W_DARK
    elif jy == 0:
        c = (30, 19, 12)  # board end
    elif jy == 1:
        c = W_LIGHT
    else:
        s = h(x, 0, 5) % 5
        c = W_GRAIN if s == 0 else (W_MID2 if s == 1 else W_MID)
        if h(x, y // 3, 7) % 37 == 0:
            c = W_GRAIN
    if jy in (3, 60) and k == 4:
        c = (110, 110, 118)  # nail
    return tuple(int(v * dark) for v in c)


def wattle(x, y):
    """Wattle and daub: pale clay daub with woven sticks showing through in patches."""
    base = (150, 128, 96)
    n = h(x // 2, y // 2, 11) % 9
    c = mix(base, (132, 110, 80), n / 12)
    # woven sticks: horizontal wavy rods every 6 px, visible where the daub is thin
    thin = (h(x // 16, y // 16, 13) % 3 == 0)
    rod = (y + int(2 * math.sin((x + (y // 6) * 8) / 5))) % 6
    if thin and rod in (0, 1):
        c = (98, 72, 44) if rod == 0 else (84, 60, 36)
    return c


def fieldstone(x, y):
    """Rough fieldstone set in dark mortar: irregular rounded stones, no outlines (soft
    mortar gaps)."""
    return _stone_px[y % 64][x % 64]


def _stones(seed, n, base):
    rng = np.random.default_rng(seed)
    pts = rng.random((n, 2)) * 64
    tone = rng.random(n)
    ys, xs = np.mgrid[0:64, 0:64].astype(np.float32)
    d1 = np.full((64, 64), 1e9)
    d2 = np.full((64, 64), 1e9)
    idx = np.zeros((64, 64), int)
    for i, (px, py) in enumerate(pts):
        dx = xs - px
        dy = ys - py
        dx -= 64 * np.round(dx / 64)
        dy -= 64 * np.round(dy / 64)
        d = np.sqrt(dx * dx * 0.7 + dy * dy * 1.4)
        c = d < d1
        d2 = np.where(c, d1, np.minimum(d2, d))
        d1 = np.where(c, d, d1)
        idx = np.where(c, i, idx)
    edge = d2 - d1
    out = []
    for y in range(64):
        row = []
        for x in range(64):
            t = tone[idx[y, x]]
            c = mix(base, (base[0] + 30, base[1] + 28, base[2] + 24), t)
            g = max(0.0, 1.0 - edge[y, x] / 2.0)
            c = mix(c, (48, 44, 40), g * 0.8)
            if edge[y, x] > 2 and d1[y, x] < 3:
                c = mix(c, (255, 255, 255), 0.08)
            row.append(c)
        out.append(row)
    return out


_stone_px = _stones(3, 22, (92, 88, 80))


def shingles(x, y):
    """Dark wood shingles (roof block): overlapping rows 8 tall, staggered."""
    row = y // 8
    sx = (x + (row % 2) * 6) % 12
    ry = y % 8
    c = W_MID if h(x // 12 + row * 31, row, 17) % 2 else W_MID2
    if ry >= 6:
        c = (30, 19, 12) if ry == 7 else W_DARK  # the lip's shadow
    elif sx == 0:
        c = W_DARK
    elif ry == 0:
        c = W_LIGHT
    if h(x, y, 19) % 29 == 0 and ry < 6:
        c = W_GRAIN
    return c


def plank_floor(x, y):
    """Horizontal dark planks (a floor or a back wall), 6 tall, staggered joints."""
    row = y // 6
    off = (h(row, 1, 23) % 6) * 10
    jx = (x + off) % 48
    ry = y % 6
    if ry == 5:
        return (30, 19, 12)
    if ry == 0:
        return W_LIGHT
    if jx == 0:
        return (30, 19, 12)
    s = h(0, y, 29) % 4
    return W_GRAIN if s == 0 else W_MID


MATERIALS = [
    ("Dark Paneling", "block + wall (Patrick's)", lambda x, y: paneling(x, y)),
    ("Dark Paneling Wall", "back wall, darker", lambda x, y: paneling(x, y, 0.72)),
    ("Wattle and Daub", "back wall", wattle),
    ("Fieldstone", "block + wall (foundations)", fieldstone),
    ("Dark Shingles", "block (roofs)", shingles),
    ("Dark Planks", "block (floors) + wall", plank_floor),
]


def beam_frame(name, frame):
    s = Image.open(os.path.join(ROOT, "assets/objects/%s.png" % name)).convert("RGBA")
    fw = s.size[0] // (1 if name.endswith("x_brace") else 4)
    return s.crop((frame * fw, 0, frame * fw + fw, s.size[1]))


def cabin() -> Image.Image:
    """A mock cabin, 22 x 14 tiles: fieldstone footing, paneling and wattle back walls,
    dark plank floor, shingle roof, thick beams in front."""
    tw, th = 26, 16
    img = Image.new("RGBA", (tw * T, th * T), (92, 150, 200, 255))
    px = img.load()
    # sky gradient
    for y in range(th * T):
        for x in range(tw * T):
            px[x, y] = mix((80, 140, 205), (170, 215, 240), y / (th * T)) + (255,)
    def fill(x0, y0, x1, y1, fn, shade=1.0):
        for ty in range(y0, y1):
            for tx in range(x0, x1):
                for y in range(T):
                    for x in range(T):
                        c = fn(tx * T + x, ty * T + y)
                        px[tx * T + x, ty * T + y] = tuple(int(v * shade) for v in c) + (255,)
    L, R = 3, 23  # walls between these tile columns
    floor = 13
    fill(0, floor + 1, tw, th, fieldstone)  # ground
    fill(L, 6, 13, floor, lambda x, y: paneling(x, y, 0.72))  # back walls (darker)
    fill(13, 6, R, floor, wattle, 0.8)
    fill(L, floor, R, floor + 1, plank_floor)  # floor
    # roof: shingles stepping up to a ridge
    for i in range(6):
        fill(L - 2 + i * 2, 5 - i, L + i * 2, 6 - i, shingles)
        fill(R - i * 2, 5 - i, R + 2 - i * 2, 6 - i, shingles)
    fill(L + 10, 0, R - 10, 1, shingles)
    # beams on top
    def put(name, frame, tx, ty, wt=1, ht=1, m=0):
        f = beam_frame(name, frame)
        img.alpha_composite(f, (tx * T - m, (ty - ht + 1) * T - m))
    m = 8
    # braces first (behind)
    for i, ty in enumerate(range(11, 7, -1)):
        put("diagonal_beam", 1 if i == 0 else (3 if i == 3 else 2), L + 1 + i, ty, m=m)
        put("diagonal_beam_left", 1 if i == 0 else (3 if i == 3 else 2), R - 2 - i, ty, m=m)
    for i, (tx, ty) in enumerate([(14, 12), (16, 11)]):
        put("shallow_beam", 1 if i == 0 else 3, tx, ty, 2, 1, m)
    # posts and the cross beam
    for tx in (L, 13, R - 1):
        for ty in range(6, floor):
            put("beam", 2, tx, ty)
    for tx in range(L + 1, R - 1):
        if tx != 13:
            put("cross_beam", 2, tx, 7)
    for tx in range(L - 1, R + 1):
        put("cross_beam", 1 if tx == L - 1 else (3 if tx == R else 2), tx, 6)  # the top plate
    return img


def label(d, xy, text, size=14, fill=(235, 225, 205)):
    try:
        font = ImageFont.truetype("/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf", size)
    except OSError:
        font = ImageFont.load_default()
    d.text((xy[0] + 1, xy[1] + 1), text, font=font, fill=(0, 0, 0))
    d.text(xy, text, font=font, fill=fill)


def main():
    sw = 128  # swatch: 8 x 8 tiles of art, shown at 2x
    cab = cabin()
    cab2 = cab.resize((cab.size[0] * 2, cab.size[1] * 2), Image.Resampling.NEAREST)
    cols = 3
    sheet_w = max(cab2.size[0], cols * (sw * 2 + 24)) + 40
    rows = math.ceil(len(MATERIALS) / cols)
    sheet_h = 60 + rows * (sw * 2 + 60) + cab2.size[1] + 60
    sheet = Image.new("RGBA", (sheet_w, sheet_h), (24, 20, 18, 255))
    d = ImageDraw.Draw(sheet)
    label(d, (20, 16), "Concepts to go with the thick beams (not in the game yet)", 20)
    for i, (name, kind, fn) in enumerate(MATERIALS):
        x0 = 20 + (i % cols) * (sw * 2 + 24)
        y0 = 60 + (i // cols) * (sw * 2 + 60)
        t = tex(sw, sw, fn).resize((sw * 2, sw * 2), Image.Resampling.NEAREST)
        sheet.paste(t, (x0, y0 + 30))
        label(d, (x0, y0), "%d. %s" % (i + 1, name), 16)
        label(d, (x0, y0 + 16), kind, 11, (180, 170, 150))
    y = 60 + rows * (sw * 2 + 60)
    label(d, (20, y), "A cabin from them: fieldstone, dark planks, paneling and wattle walls, shingles, beams", 16)
    sheet.alpha_composite(cab2, (20, y + 30))
    out = os.path.join(HERE, "timber_concepts.png")
    sheet.save(out)
    print(out)


if __name__ == "__main__":
    main()
