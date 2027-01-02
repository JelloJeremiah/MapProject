"""Draws a meadow seen from above into art/field.png. The ground wears it where the real grass ends (painted_fields.gdshaderinc).

  red    how tall the grass stands: 0 is the ground, 1 the tip of the tallest blade
  green  a random number for each tuft, so each takes a tone of its own
  blue   the spine of each blade, 1 along its middle

Every tuft is a fan of clean, curved blades, never a photograph. The picture repeats without a seam.
Run from the project folder (a few seconds; needs only numpy, which Blender brings along), then import:
  blender -b --python-exit-code 1 --python tools/material_kit/make_field.py
"""
import os

import bpy
import numpy as np

SIZE = 1024
TUFTS = 48  # Across the picture. The same as FIELD_TUFTS in the shader.
BLADES = 11  # In each tuft.
LONG = (0.5, 1.05)  # How far blades reach outward, in tufts.
WIDE = 0.11  # Half a blade's width at its foot, in tufts.
WIND = 0.35  # How much blades lean the same way.


def draw():
    random = np.random.default_rng(11)
    tuft = SIZE / TUFTS
    height = np.zeros((SIZE, SIZE))
    tone = np.full((SIZE, SIZE), 0.5)
    spine = np.zeros((SIZE, SIZE))
    for _ in range(int(TUFTS * TUFTS * 1.3)):
        foot = random.uniform(0.0, SIZE, 2)  # Never in rows, not even loose ones: from afar they join into stripes like a ploughed field.
        own, tall = random.uniform(0.0, 1.0), random.uniform(0.6, 1.0)
        start = random.uniform(0.0, np.pi * 2)
        for blade in range(BLADES):
            angle = start + (blade + random.uniform(-0.3, 0.3)) * np.pi * 2 / BLADES
            way = np.array([np.cos(angle) + WIND, np.sin(angle) + WIND * 0.4])
            side = np.array([-way[1], way[0]]) * random.uniform(-0.35, 0.35)
            long = random.uniform(*LONG) * tuft * tall
            top = tall * random.uniform(0.75, 1.0)
            for share in np.linspace(0.0, 1.0, int(long * 1.5) + 2):
                middle = foot + (way * share + side * share * share) * long
                half = max(WIDE * tuft * (1.0 - share) ** 0.7, 0.6)
                # Rises steeply and droops at the tip.
                level = top * np.sin(min(0.15 + share * 1.75, 1.9)) * (0.25 + 0.75 * min(share * 1.6, 1.0))
                low = np.floor(middle - half - 1).astype(int)
                high = np.ceil(middle + half + 1).astype(int)
                x, y = np.meshgrid(np.arange(low[0], high[0] + 1), np.arange(low[1], high[1] + 1))
                off = np.hypot(x - middle[0], y - middle[1]) / half
                x, y = x % SIZE, y % SIZE
                there = level * (1.0 - 0.2 * off)
                wins = (off < 1.0) & (there > height[y, x])
                x, y = x[wins], y[wins]
                height[y, x], tone[y, x], spine[y, x] = there[wins], own, 1.0 - off[wins]
    return np.stack([height, tone, spine, np.ones_like(height)], axis=2)


def save(pixels, path):
    image = bpy.data.images.new("field", SIZE, SIZE, alpha=False)
    image.colorspace_settings.name = "Non-Color"
    image.pixels.foreach_set(pixels[::-1].astype(np.float32).ravel())
    image.filepath_raw = path
    image.file_format = "PNG"
    image.save()


made = draw()
print("field: height %.2f, tone %.2f, spine %.2f" % tuple(made[..., :3].mean(axis=(0, 1))))
save(made, os.path.abspath("art/field.png"))
