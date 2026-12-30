"""Grows the far mountains: land rises where OUTLINES says, rain carves it, and the result is cut down to broad, clean faces.

Run (about a minute, no window; from the project folder):
  blender -b --python-exit-code 1 --python tools/mountain_kit/make_mountains.py
It writes art/mountains/mountains.json, which scripts/map_kit/map_mountains.gd puts around a map.

A mountain lies in x from -1.3 to 1.3 (left to right as people see it) and y from -1 (toward them) to 1. Its summit is 1 high.
"""
import json
import os
import sys

import bpy
import numpy as np

STEP = 1 / 48  # Size of one square of land.
ROUNDS = 70  # How long it rains. Longer gives deeper valleys that branch more.
ASPECT = 0.8  # How high a mountain is, compared to half its width, while its faces are chosen.
HARD_EDGE = 0.42  # Faces that meet at more than this angle (radians) keep a crisp edge.

# Where the land rises: x, y, how wide, how strongly. Lines run between points that share a number at the end.
OUTLINES = {
    # Landmarks, seen from the front.
    "horn": dict(seed=3, faces=620, rises=[(0.12, 0.0, 0.16, 1.0), (-0.35, 0.05, 0.22, 0.42), (-0.8, 0.0, 0.2, 0.2), (0.55, 0.1, 0.2, 0.22)]),
    "twins": dict(seed=11, faces=640, rises=[(-0.3, 0.0, 0.16, 1.0), (0.32, 0.12, 0.15, 0.8), (0.8, 0.0, 0.2, 0.25), (-0.8, 0.1, 0.2, 0.22)]),
    "broken_crest": dict(seed=23, faces=680, rises=[(-0.6, 0.0, 0.14, 0.62), (-0.18, 0.05, 0.13, 0.72), (0.3, 0.0, 0.15, 1.0), (0.75, 0.08, 0.17, 0.4)]),
    "throne": dict(seed=31, faces=680, rises=[(0.0, 0.25, 0.2, 1.0), (-0.55, 0.0, 0.17, 0.6), (0.55, -0.05, 0.17, 0.55), (0.0, -0.45, 0.2, 0.2)]),
    # Ordinary mountains for the ranges.
    "range_1": dict(seed=41, faces=330, rises=[(-0.1, 0.0, 0.22, 1.0), (0.5, 0.1, 0.22, 0.5), (-0.65, 0.0, 0.22, 0.4)]),
    "range_2": dict(seed=53, faces=330, rises=[(0.3, 0.0, 0.2, 1.0), (-0.25, 0.1, 0.2, 0.7), (-0.75, 0.0, 0.2, 0.35)]),
    "range_3": dict(seed=61, faces=330, rises=[(-0.4, 0.0, 0.2, 1.0), (0.1, -0.1, 0.2, 0.55), (0.6, 0.0, 0.22, 0.65)]),
    "range_4": dict(seed=71, faces=300, rises=[(0.0, 0.0, 0.26, 1.0), (0.6, 0.0, 0.2, 0.3), (-0.55, 0.15, 0.2, 0.3)]),
    "range_5": dict(seed=83, faces=330, rises=[(-0.65, 0.0, 0.2, 0.6), (0.0, 0.05, 0.2, 0.8), (0.55, 0.0, 0.2, 1.0)]),
}


def soft_noise(random, shape, cells):
    """Smooth random hills, about `cells` across the land."""
    grid = random.random((cells + 3, cells + 3))
    ys = np.linspace(0, cells, shape[0])
    xs = np.linspace(0, cells, shape[1])
    iy, ix = ys.astype(int), xs.astype(int)
    fy, fx = ys - iy, xs - ix
    fy, fx = (fy * fy * (3 - 2 * fy))[:, None], (fx * fx * (3 - 2 * fx))[None, :]
    a, b = grid[np.ix_(iy, ix)], grid[np.ix_(iy, ix + 1)]
    c, d = grid[np.ix_(iy + 1, ix)], grid[np.ix_(iy + 1, ix + 1)]
    return (a * (1 - fx) + b * fx) * (1 - fy) + (c * (1 - fx) + d * fx) * fy - 0.5


def erode(rises, seed):
    """Rivers cut faster where more water gathers, until they keep up with the rising land. That gives ridges that branch."""
    random = np.random.default_rng(seed)
    xs, ys = np.arange(-1.3, 1.3001, STEP), np.arange(-1.0, 1.0001, STEP)
    x, y = np.meshgrid(xs, ys)
    x = x + soft_noise(random, x.shape, 5) * 0.22
    y = y + soft_noise(random, x.shape, 5) * 0.22
    up = np.full(x.shape, 0.05)
    for cx, cy, wide, strong in rises:
        up += strong * np.exp(-((x - cx) ** 2 + (y - cy) ** 2) / (2 * wide * wide))
    edge = np.sqrt((x / 1.22) ** 2 + (y / 0.92) ** 2)
    up *= np.clip((1.0 - edge) * 4.0, 0.0, 1.0)
    up *= 1.0 + soft_noise(random, x.shape, 9) * 0.5
    outside = edge >= 1.0
    outside[0], outside[-1], outside[:, 0], outside[:, -1] = True, True, True, True
    height = up * 0.2 + random.random(x.shape) * 0.02
    height[outside] = 0.0
    rows, columns = x.shape
    ways = [(dy, dx) for dy in (-1, 0, 1) for dx in (-1, 0, 1) if dy or dx]
    index = np.arange(rows * columns).reshape(rows, columns)
    for _ in range(ROUNDS):
        steepest = np.zeros_like(height)
        into = index.copy()
        length = np.ones_like(height)
        for dy, dx in ways:
            far = STEP * (dy * dy + dx * dx) ** 0.5
            fall = (height - np.roll(height, (-dy, -dx), (0, 1))) / far
            better = (fall > steepest) & ~outside
            steepest[better] = fall[better]
            into[better] = np.roll(index, (-dy, -dx), (0, 1))[better]
            length[better] = far
        order = np.argsort(height.ravel()).tolist()
        to, water = into.ravel().tolist(), [STEP * STEP] * height.size
        for one in reversed(order):
            if to[one] != one:
                water[to[one]] += water[one]
        cut = (0.9 * np.sqrt(np.array(water)) / length.ravel()).tolist()
        level = (height + up * 0.06).ravel()
        level[outside.ravel()] = 0.0
        level = level.tolist()
        for one in order:
            if to[one] != one:
                level[one] = (level[one] + cut[one] * level[to[one]]) / (1.0 + cut[one])
        height = np.array(level).reshape(rows, columns)
        # Loose rock slides a little.
        around = sum(np.roll(height, way, (0, 1)) for way in ((1, 0), (-1, 0), (0, 1), (0, -1))) / 4
        height = np.where(outside, 0.0, height * 0.94 + around * 0.06)
    height /= height.max()
    return xs, ys, height, outside


def simplify(xs, ys, height, outside, faces):
    rows, columns = height.shape
    points = [(float(xs[c]), float(ys[r]), float(height[r, c]) * ASPECT) for r in range(rows) for c in range(columns)]
    squares = []
    for r in range(rows - 1):
        for c in range(columns - 1):
            if not (outside[r, c] and outside[r + 1, c] and outside[r, c + 1] and outside[r + 1, c + 1]):
                one = r * columns + c
                squares.append((one, one + 1, one + columns + 1, one + columns))
    mesh = bpy.data.meshes.new("mountain")
    mesh.from_pydata(points, [], squares)
    thing = bpy.data.objects.new("mountain", mesh)
    bpy.context.scene.collection.objects.link(thing)
    cutter = thing.modifiers.new("fewer", "DECIMATE")
    cutter.ratio = faces / (len(squares) * 2)
    done = bpy.data.meshes.new_from_object(thing.evaluated_get(bpy.context.evaluated_depsgraph_get()))
    done.shade_smooth()
    done.set_sharp_from_angle(angle=HARD_EDGE)
    done.calc_loop_triangles()
    corners, normals = [], []
    for triangle in done.loop_triangles:
        # Godot's up is Y, and people look from its +Z. Its front sides turn the other way.
        for loop in reversed(triangle.loops):
            normal = done.corner_normals[loop].vector
            corners.append(done.loops[loop].vertex_index)
            normals += [round(normal.x, 3), round(normal.z, 3), round(-normal.y, 3)]
    places = []
    for point in done.vertices:
        places += [round(point.co.x, 4), round(point.co.z / ASPECT, 4), round(-point.co.y, 4)]
    bpy.data.objects.remove(thing)
    return {"places": places, "corners": corners, "normals": normals}


here = os.path.dirname(os.path.abspath(__file__))
result = {"aspect": ASPECT, "shapes": {}}
for name, plan in OUTLINES.items():
    result["shapes"][name] = simplify(*erode(plan["rises"], plan["seed"]), plan["faces"])
    print("MOUNTAIN", name, len(result["shapes"][name]["corners"]) // 3, "faces")
with open(os.path.join(here, "..", "..", "art", "mountains", "mountains.json"), "w", newline="\n") as file:
    json.dump(result, file, separators=(",", ":"))
