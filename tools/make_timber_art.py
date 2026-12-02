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

DARKEST = (48, 29, 16)
EDGE = (64, 38, 21)
DARK = (78, 47, 26)
GRAIN = (92, 55, 30)
MID = (110, 66, 36)
MID2 = (118, 72, 40)
LIGHT = (140, 88, 48)
HIGH = (168, 112, 62)
PEG = (52, 34, 22)
PLASTER = (200, 180, 146)
PLASTER2 = (190, 170, 136)
PLASTER_SHADE = (168, 146, 112)


def h(x: int, y: int, s: int = 0) -> int:
    """Small deterministic hash 0..255."""
    n = (x * 374761393 + y * 668265263 + s * 2246822519) & 0xFFFFFFFF
    n = (n ^ (n >> 13)) * 1274126177 & 0xFFFFFFFF
    return (n ^ (n >> 16)) & 255


def grain(across: int, along: int, period: int, seed: int) -> tuple:
    """Wood grain: streaks along the board, constant over `period` so pieces tile."""
    a = along % period
    streak = h(across, 0, seed) % 5
    if streak == 0:
        return GRAIN
    if streak == 1 and h(across, a // 3, seed + 1) % 3 == 0:
        return GRAIN
    if h(across, a, seed + 2) % 23 == 0:
        return GRAIN
    return MID2 if streak == 2 else MID


def post_frame(top_cap: bool, bottom_cap: bool) -> Image.Image:
    """16x16 vertical post (x 2..13), light from the left, optional end caps."""
    img = Image.new("RGBA", (16, 16), (0, 0, 0, 0))
    px = img.load()
    for y in range(16):
        for x in range(2, 14):
            if x == 2:
                c = EDGE
            elif x == 3:
                c = HIGH
            elif x == 4:
                c = LIGHT
            elif x == 12:
                c = DARK
            elif x == 13:
                c = DARKEST
            else:
                c = grain(x, y, 16, 7)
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
                    c = HIGH
                elif y == last:
                    c = EDGE
                elif x == 1:
                    c = LIGHT
                elif x == 14:
                    c = DARKEST
                else:
                    c = grain(y, x, 16, 11)
                px[x, y] = c + (255,)
        mid = first + 1
        px[7, mid] = PEG + (255,)
        px[8, mid] = PEG + (255,)
    return img


def strip(frames: list) -> Image.Image:
    w, h = frames[0].size
    out = Image.new("RGBA", (w * len(frames), h), (0, 0, 0, 0))
    for i, f in enumerate(frames):
        out.paste(f, (i * w, 0))
    return out


def post_strip() -> Image.Image:
    # alone, first (top) end, middle, last (bottom) end
    return strip([post_frame(True, True), post_frame(True, False), post_frame(False, False), post_frame(False, True)])


def transpose(img: Image.Image) -> Image.Image:
    return img.transpose(Image.Transpose.TRANSPOSE)


def cross_strip() -> Image.Image:
    frames = [post_frame(True, True), post_frame(True, False), post_frame(False, False), post_frame(False, True)]
    return strip([transpose(f) for f in frames])


M = 4  # art pixels the brace reaches past its tile (ObjectDef.overdraw_px 2 at detail 2)


def brace_frame(first_end: bool, last_end: bool) -> Image.Image:
    """(16 + 2M) square brace rising to the right (lower left to upper right). It reaches
    M past its tile so pieces overlap at the corners instead of pinching there."""
    size = 16 + 2 * M
    img = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    px = img.load()
    for y in range(size):
        for x in range(size):
            tx, ty = x - M, y - M  # tile coordinates
            s = tx + ty - 15  # across the brace: -8 upper-left edge .. 7 lower-right edge
            t = tx - ty  # along it: -15 lower-left corner .. 15 upper-right corner
            if s < -8 or s > 7:
                continue
            if t < (-9 if first_end else -15 - 2 * M) or t > (9 if last_end else 15 + 2 * M):
                continue
            if s == -8:
                c = EDGE
            elif s == -7:
                c = HIGH
            elif s == -6:
                c = LIGHT
            elif s == 6:
                c = DARK
            elif s == 7:
                c = DARKEST
            else:
                c = grain(s + 8, (t + 64) // 2, 16, 13)
            px[x, y] = c + (255,)
    if first_end:
        px[M + 4, M + 10] = PEG + (255,)
        px[M + 5, M + 10] = PEG + (255,)
    if last_end:
        px[M + 10, M + 5] = PEG + (255,)
        px[M + 11, M + 5] = PEG + (255,)
    return img


def brace_strip(left: bool) -> Image.Image:
    frames = [brace_frame(True, True), brace_frame(True, False), brace_frame(False, False), brace_frame(False, True)]
    if left:
        frames = [f.transpose(Image.Transpose.FLIP_LEFT_RIGHT) for f in frames]
    return strip(frames)


def icon_from(frame: Image.Image) -> Image.Image:
    return frame.resize((32, 32), Image.Resampling.NEAREST)


# --- the wall ---------------------------------------------------------------------------

def wall_texture() -> Image.Image:
    """128x128 seamless timber-frame wall: posts every 64 px, a top rail, a middle rail,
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
                c = DARKEST
            elif bx == 1:
                c = LIGHT
            elif bx == 7:
                c = DARK
            else:
                c = grain(x, y, 46, 21)
            px[x, y] = c + (255,)
    # Rails (horizontal timbers): top y 0..7, middle y 74..81.
    for top in (0, 74):
        for y in range(top, top + 8):
            r = y - top
            for x in range(size):
                if r == 0:
                    c = HIGH
                elif r == 1:
                    c = LIGHT
                elif r == 6:
                    c = DARK
                elif r == 7:
                    c = DARKEST
                else:
                    c = grain(r + top, x, size, 31)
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
                    c = EDGE
                elif dx == 1:
                    c = HIGH
                elif dx == 2:
                    c = LIGHT
                elif dx == 8:
                    c = DARK
                elif dx == 9:
                    c = DARKEST
                else:
                    c = grain(dx, y, size, 51)
                px[x, y] = c + (255,)
            # shadow beside the post on plaster
            sx = (post_x + 10) % size
            if px[sx, y][:3] in (PLASTER, PLASTER2):
                px[sx, y] = PLASTER_SHADE + (255,)
        # pegs where the rails cross the posts
        for ry in (3, 77):
            for dy in (0, 1):
                px[post_x + 4, ry + dy] = PEG + (255,)
                px[post_x + 5, ry + dy] = PEG + (255,)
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
