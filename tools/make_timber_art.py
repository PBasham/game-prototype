#!/usr/bin/env python3
"""Phase 115e: timber-frame placeholder art (Patrick's reference: dark posts with beveled
edges, wood grain, caps, braces, plaster panels).

  python3 tools/make_timber_art.py           # writes only missing files
  python3 tools/make_timber_art.py --force   # overwrites them

Writes:
  assets/objects/{beam,cross_beam,diagonal_beam,diagonal_beam_left}.png
      strips at detail 2: alone, first end, middle, last end (ObjectDef.joins);
      posts and cross beams 16x16 frames, diagonals 24x24 (they overlap their tile)
  assets/items/icons/<same>.png, assets/items/icons/timber_frame_wall.png (32x32)
  assets/items/held/timber_frame_wall.png (7x7)
  assets/terrain/timber_frame_wall.png (128x128, seamless)
"""
import os
import sys

from PIL import Image

ROOT = os.path.join(os.path.dirname(__file__), "..")
FORCE = "--force" in sys.argv

DARKEST = (30, 19, 12)
EDGE = (42, 27, 17)
DARK = (54, 35, 22)
GRAIN = (62, 41, 26)
MID = (78, 52, 33)
MID2 = (86, 58, 37)
LIGHT = (102, 70, 44)
HIGH = (122, 86, 55)
NAIL = (46, 46, 52)
NAIL_HI = (128, 128, 136)
PEG = (40, 26, 17)
PLASTER = (200, 180, 146)
PLASTER2 = (190, 170, 136)
PLASTER_SHADE = (168, 146, 112)


def h(x: int, y: int, s: int = 0) -> int:
    """Small deterministic hash 0..255."""
    n = (x * 374761393 + y * 668265263 + s * 2246822519) & 0xFFFFFFFF
    n = (n ^ (n >> 13)) * 1274126177 & 0xFFFFFFFF
    return (n ^ (n >> 16)) & 255


def grain(across: int, along: int, period: int, seed: int) -> tuple:
    """Wood grain: long unbroken streaks along the board (one tone per line across it),
    with a rare knot; constant over `period` so pieces tile."""
    streak = h(across, 0, seed) % 6
    a = along % period
    if h(across, a, seed + 2) % 61 == 0:
        return DARK  # a knot
    if streak in (0, 3):
        return GRAIN
    if streak == 1:
        return MID2
    return MID


def nail(px, x: int, y: int) -> None:
    """An iron nail head (2x2): dark with a lit corner."""
    px[x, y] = NAIL_HI + (255,)
    px[x + 1, y] = NAIL + (255,)
    px[x, y + 1] = NAIL + (255,)
    px[x + 1, y + 1] = DARKEST + (255,)


def post_frame(top_end: bool, bottom_end: bool) -> Image.Image:
    """16x16 vertical timber filling its tile (Valheim-thick), light from the left.
    A free end (top_end / bottom_end) gets beveled corners, end grain and nails; a joined
    end runs to the tile's edge so it meets what it touches."""
    img = Image.new("RGBA", (16, 16), (0, 0, 0, 0))
    px = img.load()
    for y in range(16):
        for x in range(16):
            if x == 0:
                c = EDGE
            elif x == 1:
                c = HIGH
            elif x == 2:
                c = LIGHT
            elif x == 13:
                c = DARK
            elif x == 14:
                c = EDGE
            elif x == 15:
                c = DARKEST
            else:
                c = grain(x, y, 16, 7)
            px[x, y] = c + (255,)
    if top_end:
        for x in range(16):
            px[x, 0] = (HIGH if 0 < x < 15 else (0, 0, 0)) + ((255,) if 0 < x < 15 else (0,))
            if 1 <= x <= 14:
                px[x, 1] = (LIGHT if x < 13 else DARK) + (255,)
        px[1, 0] = (0, 0, 0, 0)
        px[14, 0] = (0, 0, 0, 0)
        nail(px, 4, 3)
        nail(px, 10, 3)
    if bottom_end:
        for x in range(16):
            px[x, 15] = (DARKEST + (255,)) if 0 < x < 15 else (0, 0, 0, 0)
        px[1, 15] = (0, 0, 0, 0)
        px[14, 15] = (0, 0, 0, 0)
        nail(px, 4, 11)
        nail(px, 10, 11)
    return img


def strip(frames: list) -> Image.Image:
    w, h = frames[0].size
    out = Image.new("RGBA", (w * len(frames), h), (0, 0, 0, 0))
    for i, f in enumerate(frames):
        out.paste(f, (i * w, 0))
    return out


def capped_post_frames() -> list:
    return [capped_post_frame(True, True), capped_post_frame(True, False), capped_post_frame(False, False), capped_post_frame(False, True)]


def capped_post_strip() -> Image.Image:
    return strip(capped_post_frames())


def post_strip() -> Image.Image:
    # alone, first (top) end, middle, last (bottom) end
    # alone (both ends free), first end (top free), middle, last end (bottom free)
    return strip([post_frame(True, True), post_frame(True, False), post_frame(False, False), post_frame(False, True)])


def transpose(img: Image.Image) -> Image.Image:
    return img.transpose(Image.Transpose.TRANSPOSE)


def cross_strip() -> Image.Image:
    frames = [post_frame(True, True), post_frame(True, False), post_frame(False, False), post_frame(False, True)]
    return strip([transpose(f) for f in frames])


M = 8  # art pixels the brace reaches past its tile (ObjectDef.overdraw_px 4 at detail 2)


def brace_frame(first_end: bool, last_end: bool) -> Image.Image:
    """(16 + 2M) square brace rising to the right (lower left to upper right), as thick as
    a post. It reaches M past its tile: joined ends tuck under what they meet (posts and
    crosspieces draw over braces); free ends are cut square, with nails."""
    size = 16 + 2 * M
    img = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    px = img.load()
    half = 11  # across: -11 .. 11 (about 16 art pixels thick)
    for y in range(size):
        for x in range(size):
            tx, ty = x - M, y - M  # tile coordinates
            s = tx + ty - 15  # across the brace: upper-left edge negative
            t = tx - ty  # along it: -15 lower-left corner .. 15 upper-right corner
            if s < -half or s > half:
                continue
            if t < (-9 if first_end else -15 - 2 * M) or t > (9 if last_end else 15 + 2 * M):
                continue
            if s == -half:
                c = EDGE
            elif s == -half + 1:
                c = HIGH
            elif s == -half + 2:
                c = LIGHT
            elif s == half - 2:
                c = DARK
            elif s == half - 1:
                c = EDGE
            elif s == half:
                c = DARKEST
            else:
                c = grain(s + 16, (t + 64) // 2, 16, 13)
            if (first_end and t == -9) or (last_end and t == 9):
                c = DARKEST if s > 0 else DARK  # end grain
            px[x, y] = c + (255,)
    if first_end:
        nail(px, M + 2, M + 10)
        nail(px, M + 6, M + 12)
    if last_end:
        nail(px, M + 8, M + 2)
        nail(px, M + 12, M + 6)
    return img


def brace_strip(left: bool, capped: bool = False) -> Image.Image:
    make = capped_brace_frame if capped else brace_frame
    frames = [make(True, True), make(True, False), make(False, False), make(False, True)]
    if left:
        frames = [f.transpose(Image.Transpose.FLIP_LEFT_RIGHT) for f in frames]
    return strip(frames)


def icon_from(frame: Image.Image) -> Image.Image:
    return frame.resize((32, 32), Image.Resampling.NEAREST)



# --- Capped beams (Phase 117b: the lighter, thinner 115e look with end caps) ---------------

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


def capped_post_frame(top_cap: bool, bottom_cap: bool) -> Image.Image:
    """16x16 vertical post (x 2..13), light from the left, optional end caps."""
    img = Image.new("RGBA", (16, 16), (0, 0, 0, 0))
    px = img.load()
    for y in range(16):
        for x in range(2, 14):
            if x == 2:
                c = C_EDGE
            elif x == 3:
                c = C_HIGH
            elif x == 4:
                c = C_LIGHT
            elif x == 12:
                c = C_DARK
            elif x == 13:
                c = C_DARKEST
            else:
                c = capped_grain(x, y, 16, 7)
            px[x, y] = c + (255,)
    caps = []
    if top_cap:
        caps.append(range(0, 4))
    if bottom_cap:
        caps.append(range(12, 16))
    for rows in caps:
        first, last = rows[0], rows[-1]
        for y in rows:
            for x in range(1, 15):
                if y in (first, last) and x in (1, 14):
                    continue  # chamfered corners
                if y == first:
                    c = C_HIGH
                elif y == last:
                    c = C_EDGE
                elif x == 1:
                    c = C_LIGHT
                elif x == 14:
                    c = C_DARKEST
                else:
                    c = capped_grain(y, x, 16, 11)
                px[x, y] = c + (255,)
        mid = first + 1
        px[7, mid] = C_PEG + (255,)
        px[8, mid] = C_PEG + (255,)
    return img


CM = 4  # art pixels the brace reaches past its tile (ObjectDef.overdraw_px 2 at detail 2)


def capped_brace_frame(first_end: bool, last_end: bool) -> Image.Image:
    """(16 + 2M) square brace rising to the right (lower left to upper right). It reaches
    CM past its tile so pieces overlap at the corners instead of pinching there."""
    size = 16 + 2 * CM
    img = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    px = img.load()
    for y in range(size):
        for x in range(size):
            tx, ty = x - CM, y - CM  # tile coordinates
            s = tx + ty - 15  # across the brace: -8 upper-left edge .. 7 lower-right edge
            t = tx - ty  # along it: -15 lower-left corner .. 15 upper-right corner
            if s < -8 or s > 7:
                continue
            if t < (-9 if first_end else -15 - 2 * CM) or t > (9 if last_end else 15 + 2 * CM):
                continue
            if s == -8:
                c = C_EDGE
            elif s == -7:
                c = C_HIGH
            elif s == -6:
                c = C_LIGHT
            elif s == 6:
                c = C_DARK
            elif s == 7:
                c = C_DARKEST
            else:
                c = capped_grain(s + 8, (t + 64) // 2, 16, 13)
            px[x, y] = c + (255,)
    if first_end:
        px[CM + 4, CM + 10] = C_PEG + (255,)
        px[CM + 5, CM + 10] = C_PEG + (255,)
    if last_end:
        px[CM + 10, CM + 5] = C_PEG + (255,)
        px[CM + 11, CM + 5] = C_PEG + (255,)
    return img



# --- the wall ---------------------------------------------------------------------------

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
    strips = {
        "beam": post_strip(),
        "cross_beam": cross_strip(),
        "diagonal_beam": brace_strip(False),
        "diagonal_beam_left": brace_strip(True),
        "capped_beam": capped_post_strip(),
        "capped_cross_beam": strip([transpose(f) for f in capped_post_frames()]),
        "capped_diagonal_beam": brace_strip(False, True),
        "capped_diagonal_beam_left": brace_strip(True, True),
    }
    for name, s in strips.items():
        save(s, "assets/objects/%s.png" % name)
        size = s.size[1]
        save(icon_from(s.crop((0, 0, size, size))), "assets/items/icons/%s.png" % name)
    wall = wall_texture()
    save(wall, "assets/terrain/timber_frame_wall.png")
    save(wall.crop((0, 0, 64, 64)).resize((32, 32), Image.Resampling.BOX), "assets/items/icons/timber_frame_wall.png")
    save(wall.crop((0, 0, 64, 64)).resize((7, 7), Image.Resampling.BOX), "assets/items/held/timber_frame_wall.png")


if __name__ == "__main__":
    main()
