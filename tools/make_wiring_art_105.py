#!/usr/bin/env python3
"""Phase 105 placeholder art: Wrench, Wire, Actuator (icons and held sprites, 16x16),
Lever (off and on) and Button objects (8x8 tile art, and their item icons).
Patrick replaces these later. Overwrites only with --force.

Run: python3 tools/make_wiring_art_105.py
"""
import os
import sys

from PIL import Image

ICONS = "assets/items/icons"
HELD = "assets/items/held"
OBJ = "assets/objects"
FORCE = "--force" in sys.argv
COPPER = (220, 132, 72, 255)
COPPER_D = (150, 84, 44, 255)
COPPER_L = (246, 184, 120, 255)
IRON = (150, 156, 168, 255)
IRON_D = (96, 100, 112, 255)
STONE = (126, 122, 118, 255)
STONE_D = (84, 80, 78, 255)
WOOD = (150, 105, 60, 255)
RED = (210, 64, 52, 255)


def save(im, path):
    if os.path.exists(path) and not FORCE:
        print("kept", path)
        return
    im.save(path)
    print("wrote", path)


def put(px, pts, c, n):
    for x, y in pts:
        if 0 <= x < n and 0 <= y < n:
            px[x, y] = c


def wrench():
    im = Image.new("RGBA", (16, 16))
    px = im.load()
    for i in range(9):  # handle, bottom left to top right
        put(px, [(3 + i, 13 - i), (4 + i, 13 - i)], COPPER if i % 3 else COPPER_D, 16)
    put(px, [(11, 2), (12, 2), (13, 3), (13, 4), (12, 5), (14, 2), (14, 5), (10, 4)], IRON, 16)  # open jaw
    put(px, [(12, 3), (12, 4)], (0, 0, 0, 0), 16)
    return im


def wire():
    im = Image.new("RGBA", (16, 16))
    px = im.load()
    for y in range(4, 12):  # a coil
        for x in range(4, 12):
            d = ((x - 7.5) ** 2 + (y - 7.5) ** 2) ** 0.5
            if 2.0 < d < 4.2:
                px[x, y] = COPPER if (x + y) % 3 else COPPER_L
    put(px, [(12, 7), (13, 7), (14, 6)], COPPER_D, 16)
    return im


def actuator():
    im = Image.new("RGBA", (16, 16))
    px = im.load()
    for y in range(4, 12):
        for x in range(4, 12):
            px[x, y] = IRON_D if x in (4, 11) or y in (4, 11) else IRON
    put(px, [(6, 6), (7, 6), (8, 6), (9, 6), (6, 9), (7, 9), (8, 9), (9, 9), (6, 7), (6, 8), (9, 7), (9, 8)], COPPER, 16)
    put(px, [(7, 7), (8, 8)], COPPER_L, 16)
    return im


def lever(on):
    im = Image.new("RGBA", (8, 8))
    px = im.load()
    put(px, [(1, 6), (2, 6), (3, 6), (4, 6), (5, 6), (6, 6), (2, 7), (3, 7), (4, 7), (5, 7), (1, 7), (6, 7)], STONE, 8)
    put(px, [(1, 6), (6, 6)], STONE_D, 8)
    handle = [(5, 5), (5, 4), (6, 3), (6, 2)] if on else [(2, 5), (2, 4), (1, 3), (1, 2)]
    put(px, handle, WOOD, 8)
    knob = (6, 1) if on else (1, 1)
    put(px, [knob], COPPER if on else RED, 8)
    return im


def button():
    im = Image.new("RGBA", (8, 8))
    px = im.load()
    for y in range(4, 8):
        for x in range(1, 7):
            px[x, y] = STONE_D if y == 7 or x in (1, 6) else STONE
    put(px, [(3, 3), (4, 3), (3, 4), (4, 4)], RED, 8)
    return im


def lever_hd(on):
    """Phase 105b: 1 tile wide, 2 tall, at 2x detail (16 x 32): a stone base plate, a
    long copper handle with a red knob, thrown left (off) or right (on)."""
    im = Image.new("RGBA", (16, 32))
    px = im.load()
    for y in range(24, 32):
        for x in range(1, 15):
            edge = y in (24, 31) or x in (1, 14)
            px[x, y] = STONE_D if edge else STONE
    for x in range(4, 12):
        px[x, 26] = (160, 156, 150, 255)
    put(px, [(7, 27), (8, 27), (7, 28), (8, 28)], IRON_D, 32)  # pivot
    # The handle: from the pivot up and out, 2 pixels thick.
    for i in range(40):
        t = i / 39.0
        x = round(7.5 + (5.5 if on else -5.5) * t)
        y = round(27 - 20 * t)
        put(px, [(x - 1, y), (x, y), (x + 1, y)], COPPER_D, 32)
        put(px, [(x, y)], COPPER_L if i % 8 == 0 else COPPER, 32)
    kx = 13 if on else 2
    for dy in range(-2, 2):
        for dx in range(-2, 2):
            put(px, [(kx + dx, 6 + dy)], RED if (dx, dy) != (-1, -1) else (250, 140, 120, 255), 32)
    return im


def button_hd():
    """Phase 105b: 16 x 16 (2x detail): a stone plate with a big red button."""
    im = Image.new("RGBA", (16, 16))
    px = im.load()
    for y in range(9, 16):
        for x in range(1, 15):
            px[x, y] = STONE_D if y in (9, 15) or x in (1, 14) else STONE
    for y in range(4, 10):
        for x in range(4, 12):
            px[x, y] = (150, 36, 30, 255) if y == 9 or x in (4, 11) else RED
    put(px, [(5, 5), (6, 5), (5, 6)], (250, 140, 120, 255), 16)
    return im


def icon_of(tile8):
    im = Image.new("RGBA", (16, 16))
    im.paste(tile8.resize((16, 16), Image.NEAREST), (0, 0))
    return im


if __name__ == "__main__":
    for name, fn in (("wrench", wrench), ("wire", wire), ("actuator", actuator)):
        img = fn()
        save(img, f"{ICONS}/{name}.png")
        save(img, f"{HELD}/{name}.png")
    save(lever_hd(False), f"{OBJ}/lever.png")
    save(lever_hd(True), f"{OBJ}/lever_on.png")
    save(button_hd(), f"{OBJ}/button.png")
    lever_icon = Image.new("RGBA", (16, 16))
    lever_icon.paste(lever_hd(False).resize((8, 16), Image.NEAREST), (4, 0))
    for name, img in (("lever", lever_icon), ("button", button_hd())):
        save(img, f"{ICONS}/{name}.png")
        save(img, f"{HELD}/{name}.png")
