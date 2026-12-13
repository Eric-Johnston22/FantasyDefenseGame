"""
flipbook_pack.py — pack a rendered PNG frame sequence into one sprite sheet (flipbook) for Godot.

Godot flipbooks (StandardMaterial3D "Particles Anim" / a custom shader) read frames left-to-right,
top-to-bottom. This script writes the sheet in that order.

Typical flow:
  1. Render the effect in Blender (EEVEE, Film > Transparent on, square resolution, e.g. 128x128
     per frame, PNG RGBA) to  //render/vfx_explosion/####.png
  2. blender -b --python flipbook_pack.py -- --frames art/render/vfx_explosion \
        --cols 4 --out game/art/textures/vfx_explosion_4x4.png [--every 2]
  3. In Godot: material Billboard Mode = Particle Billboard, Particles Anim H Frames = cols,
     V Frames = rows; a GPUParticles3D/CPUParticles3D with Animation > Speed drives the frame.

Options:
  --frames DIR     folder with the frames (sorted by file name; .png only)
  --cols N         columns in the sheet (rows computed); prefer power-of-two sheet sizes
  --every K        take every K-th frame (thin out long renders), default 1
  --out FILE       output PNG path

No extra Python packages needed (uses Blender's image API + numpy that ships with Blender).
Not yet run in this project — test once and eyeball the sheet.
"""

import argparse
import math
import os
import sys

import bpy
import numpy as np


def parse_args():
    argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    p = argparse.ArgumentParser()
    p.add_argument("--frames", required=True)
    p.add_argument("--cols", type=int, required=True)
    p.add_argument("--every", type=int, default=1)
    p.add_argument("--out", required=True)
    return p.parse_args(argv)


def load_rgba_top_down(path):
    img = bpy.data.images.load(path, check_existing=False)
    try:
        w, h = img.size
        px = np.empty(w * h * 4, dtype=np.float32)
        img.pixels.foreach_get(px)
        return px.reshape(h, w, 4)[::-1].copy()  # Blender rows are bottom-up
    finally:
        bpy.data.images.remove(img)


def main():
    args = parse_args()
    folder = bpy.path.abspath(args.frames)
    files = sorted(f for f in os.listdir(folder) if f.lower().endswith(".png"))[::args.every]
    if not files:
        sys.exit(f"ERROR: no .png frames in {folder}")

    first = load_rgba_top_down(os.path.join(folder, files[0]))
    fh, fw, _ = first.shape
    cols = args.cols
    rows = math.ceil(len(files) / cols)
    sheet = np.zeros((rows * fh, cols * fw, 4), dtype=np.float32)  # transparent padding

    for i, name in enumerate(files):
        frame = first if i == 0 else load_rgba_top_down(os.path.join(folder, name))
        if frame.shape != first.shape:
            sys.exit(f"ERROR: {name} is {frame.shape[1]}x{frame.shape[0]}, expected {fw}x{fh}")
        r, c = divmod(i, cols)
        sheet[r * fh:(r + 1) * fh, c * fw:(c + 1) * fw] = frame

    out_path = bpy.path.abspath(args.out)
    os.makedirs(os.path.dirname(out_path) or ".", exist_ok=True)
    h, w = sheet.shape[:2]
    img = bpy.data.images.new("flipbook_sheet", width=w, height=h, alpha=True)
    img.pixels.foreach_set(np.ascontiguousarray(sheet[::-1]).ravel())  # back to bottom-up
    img.filepath_raw = out_path
    img.file_format = "PNG"
    img.save()
    bpy.data.images.remove(img)

    pow2 = (w & (w - 1) == 0) and (h & (h - 1) == 0)
    print(f"Wrote {out_path}: {len(files)} frames, {cols}x{rows} grid, {w}x{h} px"
          + ("" if pow2 else "  (not power-of-two: fine for Godot, but wastes VRAM on some GPUs)"))


if __name__ == "__main__":
    main()
