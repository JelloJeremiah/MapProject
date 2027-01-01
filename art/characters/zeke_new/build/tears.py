"""Where his jeans are torn, asked by shape.py (real holes, with the knee behind them) and paint.py (worn, frayed cloth around them)."""
import numpy as np
# x across his own leg, height, half width, half height; for his left leg and his right
TEARS = {1: [(.094, .622, .043, .024), (.088, .795, .027, .0075)], -1: [(.096, .604, .040, .027), (.086, .752, .024, .0065), (.118, .828, .016, .005)]}
def far(x, y, z, g):      # below 0 inside a tear, 1 half a tear away; ragged at the edge
    x = np.abs(x); out = np.full(len(x), 9.); rag = .10 * np.sin(x * 310 + z * 130) + .045 * np.sin(x * 690 - z * 210 + 1.3)
    for cx, cz, w, h in TEARS[g]: d = np.hypot((x - cx) / w, (z - cz + 1.6 * (x - cx) ** 2) / h) - 1 + rag; out = np.minimum(out, np.where(y < .03, d, 9))
    return out
