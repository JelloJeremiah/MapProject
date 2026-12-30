"""Where Zeke's jeans are torn, asked by shape.py (the cloth lies deeper there) and paint.py (skin and threads)."""
import numpy as np
# x across his own leg, height, half width, half height; for his left leg and his right
TEARS = {1: [(.150, .528, .047, .019), (.150, .492, .030, .008), (.128, .700, .026, .0045), (.150, .672, .014, .003)], -1: [(.146, .515, .043, .023), (.120, .690, .022, .005), (.160, .735, .020, .0035), (.150, .470, .018, .004)]}
def far(x, y, z, g):      # below 0 inside a tear, 1 half a tear away; ragged at the edge
    x = np.abs(x); out = np.full(len(x), 9.); rag = .16 * np.sin(x * 410 + z * 130) + .11 * np.sin(x * 830 - z * 90 + 1.3) + .06 * np.sin(x * 1570)
    for cx, cz, w, h in TEARS[g]: d = np.hypot((x - cx) / w, (z - cz + 1.6 * (x - cx) ** 2) / h) - 1 + rag; out = np.minimum(out, np.where(y < .015, d, 9))
    return out
def hole(x, y, z, g): q = np.clip((.30 - far(x, y, z, g)) / .45, 0, 1); return q * q * (3 - 2 * q)
