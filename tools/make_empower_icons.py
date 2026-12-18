"""Placeholder 16x16 icons for the Empower tree's nodes (assets/ui/empower/<node id>.png),
drawn in a pixel circle by the Spell Weaving Table. Run: python3 tools/make_empower_icons.py
(keeps existing files unless --force)."""
import os
import sys
from PIL import Image, ImageDraw

OUT = os.path.join(os.path.dirname(__file__), "..", "assets", "ui", "empower")
FORCE = "--force" in sys.argv
L = (236, 226, 200, 255)  # light
M = (176, 160, 128, 255)
D = (96, 80, 60, 255)
GOLD = (232, 190, 90, 255)
BLUE = (110, 170, 240, 255)
RED = (232, 96, 60, 255)
GREEN = (110, 200, 90, 255)


def new():
    im = Image.new("RGBA", (16, 16))
    return im, ImageDraw.Draw(im)


def power():  # a pick head
    im, d = new()
    d.line((2, 6, 8, 3), fill=L, width=2)
    d.line((8, 3, 14, 6), fill=L, width=2)
    d.line((8, 4, 8, 14), fill=M, width=2)
    return im


def sharp():  # an axe head
    im, d = new()
    d.line((5, 2, 5, 14), fill=M, width=2)
    d.polygon([(6, 3), (13, 2), (14, 8), (6, 8)], fill=L)
    return im


def area():  # arrows out to four corners
    im, d = new()
    d.rectangle((6, 6, 9, 9), fill=M)
    for (x, y, dx, dy) in ((1, 1, 1, 1), (14, 1, -1, 1), (1, 14, 1, -1), (14, 14, -1, -1)):
        d.line((x, y, x + 3 * dx, y + 3 * dy), fill=L)
        d.line((x, y, x + 3 * dx, y), fill=L)
        d.line((x, y, x, y + 3 * dy), fill=L)
    return im


def reach():  # a reaching hand
    im, d = new()
    d.rectangle((1, 8, 7, 11), fill=M)  # forearm
    d.rectangle((7, 6, 10, 12), fill=L)  # palm
    for i, y in enumerate((5, 7, 9, 11)):
        d.line((11, y, 14 - (i % 2), y), fill=L)  # fingers
    d.line((8, 5, 9, 3), fill=L)  # thumb
    return im


def drop():
    im, d = new()
    d.polygon([(8, 1), (13, 9), (3, 9)], fill=BLUE)
    d.ellipse((3, 6, 13, 15), fill=BLUE)
    d.point((6, 10), fill=L)
    return im


def flame():
    im, d = new()
    d.polygon([(8, 1), (13, 9), (11, 14), (5, 14), (3, 9)], fill=RED)
    d.polygon([(8, 6), (10, 11), (8, 14), (6, 11)], fill=GOLD)
    return im


def arc():  # zigzag
    im, d = new()
    d.line([(2, 3), (7, 7), (5, 9), (13, 14)], fill=GOLD, width=2)
    return im


def distance():  # a swoosh
    im, d = new()
    d.arc((1, 3, 15, 17), 200, 330, fill=L, width=2)
    d.polygon([(13, 6), (15, 9), (11, 9)], fill=L)
    return im


def lasting():  # an hourglass
    im, d = new()
    d.line((4, 2, 12, 2), fill=M, width=2)
    d.line((4, 14, 12, 14), fill=M, width=2)
    d.polygon([(5, 3), (11, 3), (8, 8)], fill=GOLD)
    d.polygon([(8, 8), (11, 13), (5, 13)], outline=L)
    d.polygon([(7, 11), (9, 11), (10, 13), (6, 13)], fill=GOLD)
    return im


def evolve():  # a slime with an up arrow
    im, d = new()
    d.pieslice((2, 6, 14, 20), 180, 360, fill=GREEN)
    d.point((6, 10), fill=D)
    d.point((10, 10), fill=D)
    d.polygon([(8, 0), (11, 4), (5, 4)], fill=GOLD)
    return im


def limit():  # two small orbs and a plus
    im, d = new()
    d.ellipse((1, 6, 6, 11), fill=BLUE)
    d.ellipse((10, 6, 15, 11), fill=BLUE)
    d.line((8, 5, 8, 12), fill=GOLD)
    d.line((5, 8, 11, 8), fill=GOLD)
    return im


def swift():  # Arrow Shot: an arrow with speed lines (Phase 96)
    im, d = new()
    d.line((4, 12, 12, 4), fill=L, width=1)
    d.polygon([(13, 3), (9, 4), (12, 7)], fill=GREEN)
    d.line((2, 9, 5, 6), fill=M)
    d.line((5, 13, 8, 10), fill=M)
    return im


def rapid():  # three arrows stacked: fires faster
    im, d = new()
    for k in (0, 4, 8):
        d.line((3, 5 + k, 11, 5 + k), fill=L)
        d.polygon([(13, 5 + k), (10, 3 + k), (10, 7 + k)], fill=GREEN)
    return im


def homing():  # Arrow Shot Homing (Phase 96b): an arrow curving round to a target dot
    im, d = new()
    d.arc((2, 3, 12, 15), 180, 300, fill=L)
    d.polygon([(11, 4), (8, 3), (10, 7)], fill=GREEN)
    d.ellipse((11, 9, 14, 12), fill=RED)
    return im


def xbow(d, c=None):  # Floating Crossbow ranks (Phase 101): a little crossbow, then a mark
    d.line((2, 9, 10, 9), fill=L)
    d.line((9, 4, 9, 14), fill=M)
    d.line((9, 4, 6, 9), fill=D)
    d.line((9, 14, 6, 9), fill=D)


def bow_reload():
    im, d = new()
    xbow(d)
    d.arc((9, 1, 15, 7), 0, 270, fill=GOLD)
    return im


def bow_speed():
    im, d = new()
    xbow(d)
    for y in (2, 4):
        d.line((10, y, 15, y), fill=BLUE)
    return im


def bow_power():
    im, d = new()
    xbow(d)
    d.line((13, 1, 13, 6), fill=RED)
    d.line((11, 3, 15, 3), fill=RED)
    return im


def bow_pierce():
    im, d = new()
    d.ellipse((5, 5, 10, 10), outline=GREEN)
    d.line((1, 8, 14, 8), fill=L)
    d.polygon([(15, 8), (12, 6), (12, 10)], fill=L)
    return im


def bow_multishot():
    im, d = new()
    for dy in (-4, 0, 4):
        d.line((2, 8, 13, 8 + dy), fill=L)
    return im


def bow_homing():
    im = homing()
    return im


def blade_up():  # Dancing Daggers damage: a dagger and a plus
    im, d = new()
    d.line((3, 13, 10, 6), fill=L, width=2)
    d.line((2, 11, 5, 14), fill=GOLD)
    d.line((12, 2, 12, 8), fill=RED)
    d.line((9, 5, 15, 5), fill=RED)
    return im


def tempo():  # attack rate: a dagger with a curved return arrow
    im, d = new()
    d.line((3, 12, 9, 6), fill=L, width=2)
    d.arc((5, 2, 15, 12), 270, 90, fill=BLUE)
    return im


def whirl():  # a spinning ring of blades
    im, d = new()
    d.ellipse((3, 3, 13, 13), outline=BLUE)
    for (x0, y0, x1, y1) in ((8, 1, 8, 5), (8, 11, 8, 15), (1, 8, 5, 8), (11, 8, 15, 8)):
        d.line((x0, y0, x1, y1), fill=L)
    return im


def afterimage():  # a dagger and its faded copy
    im, d = new()
    d.line((2, 13, 8, 7), fill=(150, 160, 220, 140), width=2)
    d.line((6, 13, 13, 6), fill=L, width=2)
    return im


def image_strength():  # a faded dagger with a plus
    im, d = new()
    d.line((3, 13, 10, 6), fill=(150, 160, 220, 200), width=2)
    d.line((12, 2, 12, 8), fill=GOLD)
    d.line((9, 5, 15, 5), fill=GOLD)
    return im


ICONS = {"mining_power": power, "chopping_power": sharp, "mining_area": area, "gather_reach": reach,
         "efficient": drop, "potency": flame, "arc": arc, "distance": distance, "lasting": lasting,
         "evolve": evolve, "limit": limit, "swift": swift, "rapid": rapid, "dance_damage": blade_up,
         "dance_rate": tempo, "dance_whirl": whirl, "dance_images": afterimage,
         "dance_image_share": image_strength, "homing": homing,
         "bow_reload": bow_reload, "bow_speed": bow_speed, "bow_power": bow_power, "bow_pierce": bow_pierce,
         "bow_multishot": bow_multishot, "bow_homing": bow_homing}
os.makedirs(OUT, exist_ok=True)
for name, fn in ICONS.items():
    path = os.path.join(OUT, name + ".png")
    if os.path.exists(path) and not FORCE:
        print("kept", name)
        continue
    fn().save(path)
    print("wrote", name)
