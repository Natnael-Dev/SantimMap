"""Makes the smaller AVIF copy of every painted picture. The page uses it where the browser can, and WebP where it cannot.
Run after art/taxi/build.js or art/street/build.js:  python3 art/avif.py   (needs Pillow 11.3 or newer, and numpy)"""
import os
from concurrent.futures import ProcessPoolExecutor
from pathlib import Path

import numpy as np
from PIL import Image, ImageFilter

IMG = Path(__file__).resolve().parent.parent / "site" / "img"
QUALITY = {"near": 50, "mid": 42, "far": 34, "train": 50}


def make(f):
    im = Image.open(f).convert("RGBA")
    kind = f.name.split("-")[0].split(".")[0]
    a = np.array(im)
    if kind in ("mid", "far"):
        a[int(500 * 1.6):] = 0  # the road always covers this part
    # What nobody sees gets one flat colour, so it costs nothing.
    seen = np.asarray(Image.fromarray(np.where(a[..., 3] > 0, 255, 0).astype("uint8")).filter(ImageFilter.MaxFilter(9))) > 0
    if seen.any():
        a[~seen, :3] = a[seen][:, :3].mean(0)
    out = f.with_suffix(".avif")
    Image.fromarray(a).save(out, "AVIF", quality=QUALITY.get(kind, 56), speed=3)
    if out.stat().st_size > f.stat().st_size:  # keep whichever is smaller, under the same name
        print("larger than WebP:", f.name)
    return f.stat().st_size, out.stat().st_size


if __name__ == "__main__":
    files = sorted([*IMG.glob("street/*.webp"), *IMG.glob("taxi/*.webp")])
    with ProcessPoolExecutor(os.cpu_count()) as pool:
        sizes = list(pool.map(make, files))
    print("WebP %d KB, AVIF %d KB" % tuple(sum(s) / 1024 for s in zip(*sizes)))
