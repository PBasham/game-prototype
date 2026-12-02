#!/usr/bin/env python3
"""Timber placeholder art: beams (thick dark Valheim-style timbers, Phase 117c; at three
brace angles plus an X brace; Phase 118: plain and Reinforced, with iron bands and end
plates; braces face right, the game mirrors them) and the Timber Frame Wall (Phase 115e,
lighter wood). The Rough set and the Left braces' art (Phase 117c) is legacy: kept,
no longer drawn here.

  python3 tools/make_timber_art.py           # writes only missing files
  python3 tools/make_timber_art.py --force   # overwrites them

Writes, for each set (prefix "" or "reinforced_"):
  assets/objects/<prefix><piece>.png: strips at detail 2 (16 art px a tile), four frames:
      alone, first end, middle, last end (ObjectDef.joins); braces have a margin of M
      art px on every side (ObjectDef.overdraw_px = M / 2) so joined ends reach into
      what they meet.
      pieces: beam, cross_beam (1x1), diagonal_beam (1x1, 45 degrees), shallow_beam
      (2x1), steep_beam (1x2), x_brace (1x1, one frame)
  assets/items/icons/<prefix><piece>.png (32x32)
  assets/terrain/timber_frame_wall.png (128x128 seamless) and its icon and held sprite
"""
import math
import os
import sys

from PIL import Image

ROOT = os.path.join(os.path.dirname(__file__), "..")
FORCE = "--force" in sys.argv

NAIL = (46, 46, 52)
NAIL_HI = (128, 128, 136)
PLASTER = (200, 180, 146)
PLASTER2 = (190, 170, 136)
PLASTER_SHADE = (168, 146, 112)
M = 8  # brace margin, art px

# Dark Valheim wood (both sets).
P = {
    "darkest": (30, 19, 12), "edge": (42, 27, 17), "dark": (54, 35, 22), "grain": (62, 41, 26),
    "mid": (78, 52, 33), "mid2": (86, 58, 37), "light": (102, 70, 44), "high": (122, 86, 55),
}


def h(x: int, y: int, s: int = 0) -> int:
    """Small deterministic hash 0..255."""
    n = (x * 374761393 + y * 668265263 + s * 2246822519) & 0xFFFFFFFF
    n = (n ^ (n >> 13)) * 1274126177 & 0xFFFFFFFF
    return (n ^ (n >> 16)) & 255


def grain_clean(across: int, along: int, period: int, seed: int) -> tuple:
    """Long unbroken streaks along the board, a rare knot (the Beam set)."""
    streak = h(across, 0, seed) % 6
    if h(across, along % period, seed + 2) % 61 == 0:
        return P["dark"]
    if streak in (0, 3):
        return P["grain"]
    if streak == 1:
        return P["mid2"]
    return P["mid"]


def grain_rough(across: int, along: int, period: int, seed: int) -> tuple:
    """Broken, dashed streaks and dark cracks (the Rough Beam set)."""
    a = along % period
    if h(across, a // 4, seed + 9) % 41 == 0:
        return P["darkest"]  # a crack
    streak = h(across, 0, seed) % 5
    if streak == 0:
        return P["grain"]
    if streak == 1 and h(across, a // 3, seed + 1) % 3 == 0:
        return P["grain"]
    if h(across, a, seed + 2) % 23 == 0:
        return P["grain"]
    return P["mid2"] if streak == 2 else P["mid"]


IRON_DARK = (40, 42, 48)
IRON = (70, 74, 82)
IRON_HI = (120, 126, 136)
RIVET = (176, 180, 188)
## Phase 118: the sets drawn now: plain, and Reinforced (iron bands and end plates).
SETS = {"": False, "reinforced_": True}


def iron_row(k: int, rows: int) -> tuple:
    """An iron strap's color by row across it: lit edge, body, shadowed edge."""
    return IRON_HI if k == 0 else (IRON_DARK if k == rows - 1 else IRON)


def nail(px, x: int, y: int) -> None:
    """An iron nail head (2x2): dark with a lit corner."""
    px[x, y] = NAIL_HI + (255,)
    px[x + 1, y] = NAIL + (255,)
    px[x, y + 1] = NAIL + (255,)
    px[x + 1, y + 1] = P["darkest"] + (255,)


def shade(across: float, half: float) -> tuple | None:
    """The beam's bevel colors from its lit edge (negative) to its dark edge, or None in
    the middle (grain)."""
    k = across + half  # 0 at the lit edge
    if k < 1:
        return P["edge"]
    if k < 2:
        return P["high"]
    if k < 3:
        return P["light"]
    if k >= 2 * half - 1:
        return P["darkest"]
    if k >= 2 * half - 2:
        return P["edge"]
    if k >= 2 * half - 3:
        return P["dark"]
    return None


def post_frame(top_end: bool, bottom_end: bool, grain, iron: bool = False) -> Image.Image:
    """16x16 vertical timber filling its tile, lit from the left. A free end gets a bevel
    and nails; a joined end runs to the tile's edge."""
    img = Image.new("RGBA", (16, 16), (0, 0, 0, 0))
    px = img.load()
    for y in range(16):
        for x in range(16):
            c = shade(x + 0.5 - 8, 8) or grain(x, y, 16, 7)
            px[x, y] = c + (255,)
    if top_end:
        for x in range(2, 14):
            px[x, 0] = P["high"] + (255,)
        for x in (0, 1, 14, 15):
            px[x, 0] = (0, 0, 0, 0)
        px[0, 1] = (0, 0, 0, 0)
        px[15, 1] = (0, 0, 0, 0)
        nail(px, 4, 3)
        nail(px, 10, 3)
    if bottom_end:
        for x in range(2, 14):
            px[x, 15] = P["darkest"] + (255,)
        for x in (0, 1, 14, 15):
            px[x, 15] = (0, 0, 0, 0)
        px[0, 14] = (0, 0, 0, 0)
        px[15, 14] = (0, 0, 0, 0)
        nail(px, 4, 11)
        nail(px, 10, 11)
    if iron:
        _post_iron(px, top_end, bottom_end)
    return img


def _post_iron(px, top_end: bool, bottom_end: bool) -> None:
    """Reinforced: an iron plate over each free end, a band round the middle of the rest."""
    def band(y0: int, rows: int, inset: int) -> None:
        for k in range(rows):
            for x in range(inset, 16 - inset):
                px[x, y0 + k] = iron_row(k, rows) + (255,)
    if top_end:
        band(0, 4, 1)
        px[4, 2] = RIVET + (255,)
        px[11, 2] = RIVET + (255,)
    if bottom_end:
        band(12, 4, 1)
        px[4, 13] = RIVET + (255,)
        px[11, 13] = RIVET + (255,)
    if not top_end and not bottom_end:
        band(6, 3, 0)
        px[3, 7] = RIVET + (255,)
        px[12, 7] = RIVET + (255,)

def strip(frames: list) -> Image.Image:
    w, h_ = frames[0].size
    out = Image.new("RGBA", (w * len(frames), h_), (0, 0, 0, 0))
    for i, f in enumerate(frames):
        out.paste(f, (i * w, 0))
    return out


def four(make, plain=None) -> Image.Image:
    """alone, first end free only, middle, last end free only (and, given `plain`, a
    fifth frame: the middle without its band, ObjectDef.band_every)"""
    frames = [make(True, True), make(True, False), make(False, False), make(False, True)]
    if plain is not None:
        frames.append(plain(False, False))
    return strip(frames)


def brace_frame(wt: int, ht: int, first_free: bool, last_free: bool, grain, mirror: bool = False,
		iron: bool = False, half: float = 8.0) -> Image.Image:
    """A brace across a wt x ht tile footprint from its lower-left corner to its upper-right
    (mirror: lower-right to upper-left), 16 art px thick, with an M px margin. Free ends are
    cut square a little inside the footprint, with nails; joined ends run on into the margin."""
    W, H = 16 * wt, 16 * ht
    size_w, size_h = W + 2 * M, H + 2 * M
    img = Image.new("RGBA", (size_w, size_h), (0, 0, 0, 0))
    px = img.load()
    L = math.hypot(W, H)
    dx, dy = W / L, -H / L  # along, from the lower-left corner
    nx, ny = H / L, W / L  # across, toward the lower right
    for y in range(size_h):
        for x in range(size_w):
            ax, ay = x + 0.5 - M, y + 0.5 - M - H  # from the lower-left corner
            across = ax * nx + ay * ny
            along = ax * dx + ay * dy
            if abs(across) > half:
                continue
            lo = 4.0 if first_free else -3 * M
            hi = L - 4.0 if last_free else L + 3 * M
            if along < lo or along > hi:
                continue
            c = shade(across, half)
            if c is None:
                c = grain(int(across + 16), int(along / 2), 64, 13)
            if (first_free and along < lo + 1) or (last_free and along > hi - 1):
                c = P["darkest"] if across > 0 else P["dark"]  # end grain
            if iron:
                # Reinforced: a band round the middle and a plate over each free end.
                for c0, rows in ((L / 2 - 2.0, 4), (lo, 5) if first_free else (None, 0), (hi - 5, 5) if last_free else (None, 0)):
                    if c0 is not None and c0 <= along < c0 + rows and abs(across) < half - 0.5:
                        c = iron_row(int(along - c0), rows)
            px[x, y] = c + (255,)
    rivets = []
    for free, at in ((first_free, 8.0 if not iron else 6.5), (last_free, L - (8.0 if not iron else 6.5))):
        if free:
            rivets.append(at)
    if iron:
        rivets.append(L / 2)
    for at in rivets:
        for k in (-4.0, 4.0):
            cx = at * dx + k * nx + M
            cy = at * dy + k * ny + M + H
            if iron:
                px[int(cx), int(cy)] = RIVET + (255,)
            else:
                nail(px, int(cx) - 1, int(cy) - 1)
    if mirror:
        img = img.transpose(Image.Transpose.FLIP_LEFT_RIGHT)
    return img


def x_arm_frame(mask: int, grain, iron: bool = False) -> Image.Image:
    """The X Brace, one frame per `mask` (ObjectLayer x_frame): bit 1 the upper-right arm
    reaches on past the tile's corner (something continues it there), 2 upper left, 4
    lower right, 8 lower left. An arm that doesn't stops flush at its tile's edges, so X
    braces side by side make a clean lattice."""
    out = Image.new("RGBA", (16 + 2 * M, 16 + 2 * M), (0, 0, 0, 0))
    for mirror in (True, False):
        full = brace_frame(1, 1, False, False, grain, mirror, False, 3.5)  # slimmer: the X shows
        px = full.load()
        for y in range(full.size[1]):
            for x in range(full.size[0]):
                tx, ty = x - M, y - M
                inside = 0 <= tx < 16 and 0 <= ty < 16
                if inside:
                    continue
                # Which arm this pixel belongs to (by the quadrant around the middle).
                right = tx >= 8
                up = ty < 8
                bit = (1 if up else 4) if right else (2 if up else 8)
                if not mask & bit:
                    px[x, y] = (0, 0, 0, 0)
        out.alpha_composite(full)
    px = out.load()
    if iron:
        for y in range(6):
            for x in range(6):
                px[M + 5 + x, M + 5 + y] = iron_row(y, 6) + (255,)
        px[M + 7, M + 7] = RIVET + (255,)
        px[M + 8, M + 8] = RIVET + (255,)
    else:
        nail(px, M + 7, M + 7)
    return out


def x_brace(grain, iron: bool = False) -> Image.Image:
    """All 16 X Brace frames (mask 0 to 15)."""
    return strip([x_arm_frame(mask, grain, iron) for mask in range(16)])


def icon_from(frame: Image.Image, margin: int) -> Image.Image:
    """The piece's footprint (frame minus its margin) fitted in a 32x32 icon."""
    w, h_ = frame.size
    body = frame.crop((margin, margin, w - margin, h_ - margin))
    k = 32 / max(body.size)
    body = body.resize((max(1, round(body.size[0] * k)), max(1, round(body.size[1] * k))), Image.Resampling.NEAREST)
    icon = Image.new("RGBA", (32, 32), (0, 0, 0, 0))
    icon.alpha_composite(body, ((32 - body.size[0]) // 2, (32 - body.size[1]) // 2))
    return icon


# --- the wall (lighter wood) ---------------------------------------------------------------

C_DARKEST = (48, 29, 16)
C_EDGE = (64, 38, 21)
C_DARK = (78, 47, 26)
C_GRAIN = (92, 55, 30)
C_MID = (110, 66, 36)
C_MID2 = (118, 72, 40)
C_LIGHT = (140, 88, 48)
C_HIGH = (168, 112, 62)
C_PEG = (52, 34, 22)


def capped_grain(across: int, along: int, period: int, seed: int) -> tuple:
    """Wood grain: streaks along the board, constant over `period` so pieces tile."""
    a = along % period
    streak = h(across, 0, seed) % 5
    if streak == 0:
        return C_GRAIN
    if streak == 1 and h(across, a // 3, seed + 1) % 3 == 0:
        return C_GRAIN
    if h(across, a, seed + 2) % 23 == 0:
        return C_GRAIN
    return C_MID2 if streak == 2 else C_MID


def wall_texture() -> Image.Image:
    """(Lighter wood, like the capped beams.) 128x128 seamless timber-frame wall: posts every 64 px, a top rail, a middle rail,
    plain plaster panels above (no braces: Patrick), vertical boards below."""
    size = 128
    img = Image.new("RGBA", (size, size), (0, 0, 0, 255))
    px = img.load()
    # Plaster with a faint mottle.
    for y in range(size):
        for x in range(size):
            px[x, y] = (PLASTER2 if h(x // 2, y // 2, 3) % 7 == 0 else PLASTER) + (255,)
    # Lower boards (wainscot): y 82..127, boards 8 px with dark seams.
    for y in range(82, size):
        for x in range(size):
            bx = x % 8
            if bx == 0:
                c = C_DARKEST
            elif bx == 1:
                c = C_LIGHT
            elif bx == 7:
                c = C_DARK
            else:
                c = capped_grain(x, y, 46, 21)
            px[x, y] = c + (255,)
    # Rails (horizontal timbers): top y 0..7, middle y 74..81.
    for top in (0, 74):
        for y in range(top, top + 8):
            r = y - top
            for x in range(size):
                if r == 0:
                    c = C_HIGH
                elif r == 1:
                    c = C_LIGHT
                elif r == 6:
                    c = C_DARK
                elif r == 7:
                    c = C_DARKEST
                else:
                    c = capped_grain(r + top, x, size, 31)
                px[x, y] = c + (255,)
        # shadow under the rail on plaster
        if top == 0:
            for x in range(size):
                px[x, 8] = PLASTER_SHADE + (255,)
    # Posts: x 0..9 and 64..73, full height, drawn last (over rails and braces).
    for post_x in (0, 64):
        for y in range(size):
            for dx in range(10):
                x = (post_x + dx) % size
                if dx == 0:
                    c = C_EDGE
                elif dx == 1:
                    c = C_HIGH
                elif dx == 2:
                    c = C_LIGHT
                elif dx == 8:
                    c = C_DARK
                elif dx == 9:
                    c = C_DARKEST
                else:
                    c = capped_grain(dx, y, size, 51)
                px[x, y] = c + (255,)
            # shadow beside the post on plaster
            sx = (post_x + 10) % size
            if px[sx, y][:3] in (PLASTER, PLASTER2):
                px[sx, y] = PLASTER_SHADE + (255,)
        # pegs where the rails cross the posts
        for ry in (3, 77):
            for dy in (0, 1):
                px[post_x + 4, ry + dy] = C_PEG + (255,)
                px[post_x + 5, ry + dy] = C_PEG + (255,)
    return img


def save(img: Image.Image, rel: str) -> None:
    path = os.path.join(ROOT, rel)
    if os.path.exists(path) and not FORCE:
        print("kept", rel)
        return
    os.makedirs(os.path.dirname(path), exist_ok=True)
    img.save(path)
    print("wrote", rel)


def main() -> None:
    g = grain_clean
    for prefix, iron in SETS.items():
        def plain(make):
            return make if iron else None
        post = lambda a, b: post_frame(a, b, g)
        cross = lambda a, b: post_frame(a, b, g).transpose(Image.Transpose.TRANSPOSE)
        diag = lambda a, b: brace_frame(1, 1, a, b, g)
        shallow = lambda a, b: brace_frame(2, 1, a, b, g)
        steep = lambda a, b: brace_frame(1, 2, a, b, g)
        pieces = {
            "beam": (four(lambda a, b: post_frame(a, b, g, iron), plain(post)), 0),
            "cross_beam": (four(lambda a, b: post_frame(a, b, g, iron).transpose(Image.Transpose.TRANSPOSE), plain(cross)), 0),
            "diagonal_beam": (four(lambda a, b: brace_frame(1, 1, a, b, g, False, iron), plain(diag)), M),
            "shallow_beam": (four(lambda a, b: brace_frame(2, 1, a, b, g, False, iron), plain(shallow)), M),
            "steep_beam": (four(lambda a, b: brace_frame(1, 2, a, b, g, False, iron), plain(steep)), M),
            "x_brace": (x_brace(g, iron), M),
        }
        for name, (art, margin) in pieces.items():
            save(art, "assets/objects/%s%s.png" % (prefix, name))
            frame_w = art.size[0] // (16 if name == "x_brace" else (5 if iron else 4))
            icon_frame = 0 if name != "x_brace" else 0
            save(icon_from(art.crop((icon_frame * frame_w, 0, icon_frame * frame_w + frame_w, art.size[1])), margin),
                "assets/items/icons/%s%s.png" % (prefix, name))
    wall = wall_texture()
    save(wall, "assets/terrain/timber_frame_wall.png")
    save(wall.crop((0, 0, 64, 64)).resize((32, 32), Image.Resampling.BOX), "assets/items/icons/timber_frame_wall.png")
    save(wall.crop((0, 0, 64, 64)).resize((7, 7), Image.Resampling.BOX), "assets/items/held/timber_frame_wall.png")


if __name__ == "__main__":
    main()
