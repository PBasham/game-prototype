#!/usr/bin/env python3
"""Phase 96 placeholder art: spell icons (16x16 round badges like the other spells) for
Abyssal Water Bolt, Arrow Shot, Air Bubble, Animate Weapon and Dancing Daggers, and the
Tome of Abyssal Water Bolt (icon 16x16, held 11x11). Patrick replaces these later.
Overwrites only with --force.

Run: python3 tools/make_spell_art_96.py --force
"""
import os
import sys

from PIL import Image

ICONS = "assets/items/icons"
HELD = "assets/items/held"
FORCE = "--force" in sys.argv


def save(im, path):
    if os.path.exists(path) and not FORCE:
        print("kept", path)
        return
    im.save(path)
    print("wrote", path)


def badge(bg, rim):
    """The round spell badge: a filled disc with a darker rim."""
    im = Image.new("RGBA", (16, 16), (0, 0, 0, 0))
    px = im.load()
    for y in range(16):
        for x in range(16):
            d = ((x - 7.5) ** 2 + (y - 7.5) ** 2) ** 0.5
            if d <= 7.6:
                px[x, y] = rim if d > 6.4 else bg
    return im, px


def put(px, pts, c):
    for x, y in pts:
        if 0 <= x < 16 and 0 <= y < 16:
            px[x, y] = c


def abyssal_bolt():
    im, px = badge((14, 40, 52, 255), (8, 24, 32, 255))
    aqua = (80, 255, 215, 255)
    pale = (200, 255, 240, 255)
    # A liquid drop flying up-right with a wavy tail.
    put(px, [(9, 5), (10, 5), (8, 6), (9, 6), (10, 6), (11, 6), (8, 7), (9, 7), (10, 7), (11, 7), (9, 8), (10, 8)], aqua)
    put(px, [(9, 6), (10, 6)], pale)
    put(px, [(7, 8), (6, 9), (6, 10), (5, 11), (4, 11)], (40, 190, 160, 255))
    put(px, [(8, 9), (7, 10)], (40, 190, 160, 255))
    return im


def arrow():
    im, px = badge((26, 46, 24, 255), (14, 28, 14, 255))
    green = (140, 255, 120, 255)
    shaft = (90, 200, 80, 255)
    for i in range(8):
        put(px, [(3 + i, 12 - i)], shaft)
    put(px, [(11, 4), (12, 3), (10, 3), (11, 3), (12, 4), (12, 5)], green)  # head
    put(px, [(3, 11), (2, 12), (4, 13), (3, 13)], (200, 255, 190, 255))  # fletching
    return im


def bubble():
    im, px = badge((20, 40, 62, 255), (10, 24, 40, 255))
    ring = (170, 225, 255, 255)
    for y in range(16):
        for x in range(16):
            d = ((x - 7.5) ** 2 + (y - 7.5) ** 2) ** 0.5
            if 4.2 <= d <= 5.2:
                px[x, y] = ring
    put(px, [(5, 5), (6, 4), (5, 6)], (255, 255, 255, 255))  # shine
    put(px, [(7, 7), (8, 8), (8, 7), (7, 8)], (110, 170, 215, 255))  # a figure inside
    return im


def animate():
    im, px = badge((34, 36, 58, 255), (18, 20, 36, 255))
    blade = (205, 215, 240, 255)
    for i in range(6):
        put(px, [(5 + i, 10 - i), (6 + i, 10 - i)], blade)
    put(px, [(4, 10), (5, 11), (4, 12), (3, 11)], (200, 150, 90, 255))  # hilt
    put(px, [(11, 3), (12, 4), (12, 2), (13, 3)], (150, 200, 255, 255))  # spirit sparks
    put(px, [(3, 4), (4, 5)], (150, 200, 255, 255))
    return im


def daggers():
    im, px = badge((30, 32, 56, 255), (16, 18, 34, 255))
    for (ox, oy, c) in ((0, 0, (215, 222, 245, 255)), (3, 3, (130, 140, 200, 160))):
        for i in range(4):
            put(px, [(6 + i + ox, 8 - i + oy)], c)
        put(px, [(5 + ox, 9 + oy), (4 + ox, 10 + oy)], (200, 150, 90, 255) if ox == 0 else c)
    # A spin arc.
    put(px, [(3, 6), (3, 5), (4, 4), (5, 3), (6, 3)], (150, 200, 255, 255))
    return im


def tome_icon():
    im = Image.new("RGBA", (16, 16), (0, 0, 0, 0))
    px = im.load()
    cover = (18, 54, 64, 255)
    edge = (8, 26, 32, 255)
    for y in range(2, 14):
        for x in range(3, 13):
            px[x, y] = edge if x in (3, 12) or y in (2, 13) else cover
    for y in range(3, 13):
        px[4, y] = (40, 90, 100, 255)  # spine
    put(px, [(8, 5), (7, 6), (8, 6), (9, 6), (7, 7), (8, 7), (9, 7), (8, 8)], (80, 255, 215, 255))  # drop emblem
    put(px, [(8, 6)], (220, 255, 245, 255))
    put(px, [(6, 10), (7, 10), (8, 10), (9, 10), (10, 10)], (60, 200, 170, 255))
    put(px, [(11, 13), (11, 14)], (60, 200, 170, 255))  # a drip
    return im


def tome_held():
    im = Image.new("RGBA", (11, 11), (0, 0, 0, 0))
    px = im.load()
    for y in range(1, 10):
        for x in range(1, 10):
            px[x, y] = (8, 26, 32, 255) if x in (1, 9) or y in (1, 9) else (18, 54, 64, 255)
    for y in range(2, 9):
        px[2, y] = (40, 90, 100, 255)
    for x, y in ((5, 3), (4, 4), (5, 4), (6, 4), (5, 5)):
        px[x, y] = (80, 255, 215, 255)
    return im


if __name__ == "__main__":
    save(abyssal_bolt(), f"{ICONS}/abyssal_water_bolt.png")
    save(arrow(), f"{ICONS}/arrow_shot.png")
    save(bubble(), f"{ICONS}/air_bubble.png")
    save(animate(), f"{ICONS}/animate_weapon.png")
    save(daggers(), f"{ICONS}/dancing_daggers.png")
    save(tome_icon(), f"{ICONS}/tome_abyssal_water_bolt.png")
    save(tome_held(), f"{HELD}/tome_abyssal_water_bolt.png")
