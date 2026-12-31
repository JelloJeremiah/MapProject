"""Draws the leaf sprays of the graphic trees into art/leaves.png: one picture with four kinds side by side in a square.

Every leaf is drawn as a clean shape, never photographed, so trees stay cel shaded. The shader reads:
  red    distance to the edge of the spray: 0.5 is the edge itself, more is inside (sharp at any size)
  green  a random number for each leaf, so each takes a tone of its own
  blue   what is drawn on it: 0.5 plain, lower the shaded half of a leaf, higher its middle vein

Run from the project folder (a few seconds; needs only numpy, which Blender brings along), then import:
  blender -b --python-exit-code 1 --python tools/material_kit/make_leaves.py
"""
import os

import numpy as np

CELL = 512  # Pixels along each kind. Order: oak and birch above, pine and spruce below.
EDGE = 14.0  # Pixels over which the distance runs out.


class Spray:
    def __init__(self, seed):
        at = (np.arange(CELL) + 0.5) / CELL * 2 - 1
        self.x, self.y = np.meshgrid(at, -at)  # y points up.
        self.inside = np.full((CELL, CELL), -1.0)
        self.tone = np.full((CELL, CELL), 0.5)
        self.drawn = np.full((CELL, CELL), 0.5)
        self.random = np.random.default_rng(seed)

    def lay(self, inside, tone, drawn):
        """Lays a shape on top. `inside` is roughly the distance to its edge, positive within."""
        top = inside > 0
        self.tone = np.where(top, tone, self.tone)
        self.drawn = np.where(top, drawn, self.drawn)
        near = (inside > self.inside) & (self.inside <= 0) & ~top  # Just outside, edges keep the nearest leaf's tone.
        self.tone = np.where(near, tone, self.tone)
        self.inside = np.maximum(self.inside, inside)

    def local(self, foot, way):
        dx, dy = self.x - foot[0], self.y - foot[1]
        return dx * way[0] + dy * way[1], -dx * way[1] + dy * way[0]

    def leaf(self, foot, angle, long, wide, lobes=0, point=0.8):
        way = (np.cos(angle), np.sin(angle))
        along, across = self.local(foot, way)
        share = np.clip(along / long, 0, 1)
        half = wide * np.sin(np.pi * share ** point) ** 0.8
        if lobes:
            half = half * (0.84 + 0.2 * np.cos(share * np.pi * 2 * lobes))
        inside = np.minimum(half - np.abs(across), np.minimum(along, long - along))
        drawn = np.where(across > 0, 0.5, 0.3)
        drawn = np.where((np.abs(across) < 0.011) & (share < 0.86), 0.85, drawn)
        self.lay(inside, self.random.uniform(0.05, 0.95), drawn)

    def twig(self, a, b, thick):
        a, b = np.array(a), np.array(b)
        long = np.hypot(*(b - a))
        along, across = self.local(a, (b - a) / long)
        inside = np.minimum(thick * (1 - 0.6 * np.clip(along / long, 0, 1)) - np.abs(across), np.minimum(along, long - along))
        self.lay(inside, 0.2, 0.2)

    def needle(self, foot, angle, long, wide, tone):
        along, across = self.local(foot, (np.cos(angle), np.sin(angle)))
        share = np.clip(along / long, 0, 1)
        inside = np.minimum(wide * (1 - share ** 2.2) - np.abs(across), np.minimum(along + 0.01, long - along))
        self.lay(inside, tone, np.where(across > 0, 0.55, 0.38))

    def done(self):
        red = np.clip(0.5 + self.inside * CELL / 2 / EDGE * 0.5, 0, 1)
        return np.stack([red, self.tone, self.drawn], -1)


def broad(seed, count, long, wide, lobes, point):
    """Leaves around a few short twigs. The spray is round, so it may be turned any way."""
    spray = Spray(seed)
    turn = spray.random.uniform(0, 6.28)
    for twig in range(5):
        angle = turn + twig * 2 * np.pi / 5
        spray.twig((0, 0), (np.cos(angle) * 0.55, np.sin(angle) * 0.55), 0.018)
    for ring, share, size in ((0.44, 0.52, 1.0), (0.2, 0.32, 0.95), (0.0, 0.16, 0.85)):
        many = max(int(round(count * share)), 3)
        for leaf in range(many):
            angle = turn + ring * 9 + (leaf + spray.random.uniform(-0.25, 0.25)) * 2 * np.pi / many
            foot = (np.cos(angle) * ring, np.sin(angle) * ring)
            spray.leaf(foot, angle + spray.random.uniform(-0.55, 0.55), long * size * spray.random.uniform(0.85, 1.1), wide * size, lobes, point)
    return spray.done()


def pine(seed):
    """Tufts of long needles."""
    spray = Spray(seed)
    for tuft in range(6):
        angle = tuft * 2 * np.pi / 6 + spray.random.uniform(-0.2, 0.2)
        out = 0.36 if tuft else 0.0
        foot = (np.cos(angle) * out, np.sin(angle) * out)
        spray.twig((0, 0), (foot[0] + 0.02, foot[1]), 0.02)
        tone = spray.random.uniform(0.1, 0.9)
        for needle in range(17):
            spread = (needle - 8) / 8 * (1.9 if tuft else 3.1)
            spray.needle(foot, angle + spread + spray.random.uniform(-0.06, 0.06), spray.random.uniform(0.42, 0.58) * (1 - 0.12 * abs(spread)), 0.026, np.clip(tone + spray.random.uniform(-0.2, 0.2), 0, 1))
    return spray.done()


def spruce(seed):
    """One bough from its foot, below, to its tip: side twigs thick with short needles."""
    spray = Spray(seed)
    for twig in range(11):
        share = twig / 10
        foot = -0.96 + share * 1.55
        long = (0.98 - 0.72 * share) * (0.75 + 0.25 * min(share * 6, 1))
        for side in (-1, 1):
            angle = np.pi / 2 - side * (1.12 - share * 0.35) + spray.random.uniform(-0.06, 0.06)
            tone = spray.random.uniform(0.1, 0.9)
            reach = long * spray.random.uniform(0.88, 1.0)
            for step in range(9):
                at = step / 8 * reach
                place = (np.cos(angle) * at, foot + np.sin(angle) * at)
                for needle in (-1, 1):
                    spray.needle(place, angle + needle * 0.62, 0.17 * (1 - 0.35 * step / 8), 0.026, tone)
            spray.needle((np.cos(angle) * reach * 0.8, foot + np.sin(angle) * reach * 0.8), angle, 0.2, 0.028, tone)
    for step in range(16):
        for side in (-1, 1):
            spray.needle((0, -0.9 + step * 0.1), np.pi / 2 - side * 0.5, 0.22, 0.03, 0.6)
    return spray.done()


def make():
    import bpy
    above = np.concatenate([broad(3, 21, 0.5, 0.15, 3, 0.8), broad(8, 25, 0.4, 0.15, 0, 0.62)], 1)
    below = np.concatenate([pine(5), spruce(9)], 1)
    picture = np.concatenate([above, below], 0)
    # An empty margin, so kinds never bleed into each other.
    at = np.abs(((np.arange(CELL * 2) % CELL) + 0.5) / CELL * 2 - 1)
    margin = np.minimum(1, (1 - np.maximum(at[:, None], at[None])) / 0.04)
    picture[..., 0] *= margin
    size = CELL * 2
    image = bpy.data.images.new("leaves", size, size, alpha=False)
    image.colorspace_settings.name = "Non-Color"
    image.pixels.foreach_set(np.dstack([picture, np.ones((size, size))])[::-1].astype(np.float32).ravel())
    image.filepath_raw = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "art", "leaves.png")
    image.file_format = "PNG"
    image.save()
    print("LEAVES done")


make()
