#!/usr/bin/env python3
"""Phase 117: placeholder backdrops for the depth layers (Terraria style): a rock wall
seen through the open spaces underground. Seamless 256x256, no dark outlines (soft
gaps between stones, shading inside them).

  python3 tools/make_depth_backdrops.py           # writes only missing files
  python3 tools/make_depth_backdrops.py --force   # overwrites them

Writes assets/backdrop/underground.png (dark earthy rock) and
assets/backdrop/caverns.png (darker, bluer stone).
"""
import os
import sys

import numpy as np
from PIL import Image

ROOT = os.path.join(os.path.dirname(__file__), "..")
FORCE = "--force" in sys.argv
SIZE = 256


def stones(seed: int, count: int, base: tuple, vary: float, gap: tuple, tint: tuple) -> Image.Image:
    rng = np.random.default_rng(seed)
    pts = rng.random((count, 2)) * SIZE
    shade = rng.random(count)
    ys, xs = np.mgrid[0:SIZE, 0:SIZE].astype(np.float32)
    d1 = np.full((SIZE, SIZE), 1e9, np.float32)
    d2 = np.full((SIZE, SIZE), 1e9, np.float32)
    idx = np.zeros((SIZE, SIZE), np.int32)
    dvec = np.zeros((SIZE, SIZE, 2), np.float32)
    for i, (px, py) in enumerate(pts):
        dx = xs - px
        dy = ys - py
        dx -= SIZE * np.round(dx / SIZE)  # wrap: seamless
        dy -= SIZE * np.round(dy / SIZE)
        d = np.sqrt(dx * dx + dy * dy * 1.6)
        closer = d < d1
        d2 = np.where(closer, d1, np.minimum(d2, d))
        d1 = np.where(closer, d, d1)
        idx = np.where(closer, i, idx)
        dvec[closer] = np.stack([dx, dy], -1)[closer]
    edge = d2 - d1  # distance to the border between stones
    base_c = np.array(base, np.float32)
    col = base_c * (1.0 + (shade[idx][..., None] - 0.5) * vary)
    # light from the upper left inside each stone, darker toward the lower right
    lit = np.clip((-dvec[..., 0] - dvec[..., 1]) / 7.0, -1.0, 1.0)
    col = col * (1.0 + lit[..., None] * 0.12)
    # a little grain
    noise = rng.random((SIZE, SIZE)).astype(np.float32)
    col = col * (0.95 + noise[..., None] * 0.08)
    # soft gaps (not outlines): blend toward the gap color near the borders
    g = np.clip(1.0 - edge / 2.0, 0.0, 1.0)[..., None]
    col = col * (1.0 - g * 0.7) + np.array(gap, np.float32) * g * 0.7
    col = col * np.array(tint, np.float32)
    img = np.clip(col, 0, 255).astype(np.uint8)
    alpha = np.full((SIZE, SIZE, 1), 255, np.uint8)
    return Image.fromarray(np.concatenate([img, alpha], -1), "RGBA")


def save(img: Image.Image, rel: str) -> None:
    path = os.path.join(ROOT, rel)
    if os.path.exists(path) and not FORCE:
        print("kept", rel)
        return
    img.save(path)
    print("wrote", rel)


def main() -> None:
    save(stones(7, 230, (66, 52, 42), 0.35, (40, 32, 27), (0.85, 0.85, 0.85)), "assets/backdrop/underground.png")
    save(stones(11, 200, (50, 54, 66), 0.3, (30, 32, 42), (0.8, 0.84, 0.95)), "assets/backdrop/caverns.png")


if __name__ == "__main__":
    main()
