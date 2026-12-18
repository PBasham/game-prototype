#!/usr/bin/env python3
"""Phase 101 placeholder art: the Wooden Crossbow (icon and held sprite, 16x16, pointing
right with the grip low on the stock), Wooden Bolt (icon and held) and the Floating
Crossbow spell badge. Patrick replaces these later. Overwrites only with --force.
Scroll and Spell Page icons come from tools/make_item_art.gd -- --scrolls.

Run: python3 tools/make_crossbow_art_101.py
"""
import os
import sys

from PIL import Image

ICONS = "assets/items/icons"
HELD = "assets/items/held"
FORCE = "--force" in sys.argv
WOOD = (150, 105, 60, 255)
WOOD_D = (98, 66, 36, 255)
WOOD_L = (196, 150, 96, 255)
STRING = (230, 222, 196, 255)
STONE = (140, 140, 150, 255)


def save(im, path):
    if os.path.exists(path) and not FORCE:
        print("kept", path)
        return
    im.save(path)
    print("wrote", path)


def put(px, pts, c, size=16):
    for x, y in pts:
        if 0 <= x < size and 0 <= y < size:
            px[x, y] = c


def crossbow():
    im = Image.new("RGBA", (16, 16), (0, 0, 0, 0))
    px = im.load()
    # Stock along the middle, pointing right; a grip hanging under its back half.
    put(px, [(x, 8) for x in range(1, 15)], WOOD)
    put(px, [(x, 7) for x in range(2, 14)], WOOD_L)
    put(px, [(x, 9) for x in range(1, 6)], WOOD_D)
    put(px, [(4, 10), (5, 10), (4, 11), (5, 11)], WOOD_D)
    # The bow: a bent limb across the front.
    limb = [(12, 2), (12, 3), (13, 4), (13, 5), (13, 6), (13, 10), (13, 11), (13, 12), (12, 13), (12, 14)]
    put(px, limb, WOOD_D)
    put(px, [(11, 2), (11, 14)], WOOD_L)
    # The string drawn back to the latch.
    put(px, [(10, 3), (9, 4), (8, 5), (7, 6), (7, 10), (8, 11), (9, 12), (10, 13)], STRING)
    # A loaded bolt tip.
    put(px, [(15, 7), (15, 8)], STONE)
    return im


def bolt(size=16):
    im = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    px = im.load()
    n = size
    for i in range(n - 6):
        put(px, [(2 + i, n - 3 - i)], WOOD, n)
    put(px, [(n - 4, 2), (n - 3, 2), (n - 3, 3), (n - 4, 3), (n - 2, 1)], STONE, n)  # head
    put(px, [(1, n - 3), (2, n - 2), (1, n - 2)], STRING, n)  # fletching
    return im


def badge(bg, rim):
    im = Image.new("RGBA", (16, 16), (0, 0, 0, 0))
    px = im.load()
    for y in range(16):
        for x in range(16):
            d = ((x - 7.5) ** 2 + (y - 7.5) ** 2) ** 0.5
            if d <= 7.6:
                px[x, y] = rim if d > 6.4 else bg
    return im, px


def spell():
    im, px = badge((40, 30, 56, 255), (24, 16, 34, 255))
    glow = (210, 170, 255, 255)
    put(px, [(x, 8) for x in range(3, 12)], WOOD_L)
    put(px, [(10, 4), (11, 5), (11, 6), (11, 10), (11, 11), (10, 12)], WOOD)
    put(px, [(9, 5), (8, 6), (8, 10), (9, 11)], STRING)
    put(px, [(12, 8), (13, 8)], glow)
    put(px, [(4, 11), (5, 12), (3, 4), (6, 3)], glow)  # sparkles: it floats
    return im


if __name__ == "__main__":
    save(crossbow(), f"{ICONS}/wooden_crossbow.png")
    save(crossbow(), f"{HELD}/wooden_crossbow.png")
    save(bolt(), f"{ICONS}/wooden_bolt.png")
    save(bolt(8), f"{HELD}/wooden_bolt.png")
    save(spell(), f"{ICONS}/floating_crossbow.png")
