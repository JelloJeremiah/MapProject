"""How a body gets a longer trunk over shorter legs, and wider hips and legs. One sum for bare bases (make_base.py) and finished characters (reproportion.py), so both fit each other.
Points here are x: his left, y: up, z: forward, in metres, soles at 0."""
import numpy as np
LIMB = ('upperarm', 'lowerarm', 'hand', 'index', 'middle', 'ring', 'pinky', 'thumb', 'clavicle')      # these stay where they are
class Proportions:
    def __init__(s, at, hip, hips=1., thighs=1., knees=1., calves=1., feet=1., waist=1., trunk=0.):
        """at: where the joints are. hip: new height of the hip joints. The rest: how many times wider each part gets; nothing changes from the ribs up.
        trunk: how much shorter the trunk gets, in metres. Shoulders, arms, neck and head come down by that, as they are."""
        ft, kn, h0, sh = (at[n][1] for n in ('foot_l', 'calf_l', 'thigh_l', 'upperarm_l')); r = (hip - ft) / (h0 - ft); rise = sh - h0; s.ft = ft; s.trunk = trunk
        X = (-1., 0, ft, kn, h0, h0 + rise * .5, sh, 3.); Y = (-1., 0, ft, ft + (kn - ft) * r, hip, hip + (sh - trunk - hip) * .5, sh - trunk, 3. - trunk); s.fine = np.arange(-.2, 2.2, .005); s.soft = np.interp(s.fine, X, Y) - s.fine
        for _ in range(60): s.soft[1:-1] = (s.soft[:-2] + 2 * s.soft[1:-1] + s.soft[2:]) / 4
        s.slope = 1 + np.gradient(s.soft, s.fine)
        # everything spreads from the middle, so the legs grow thicker and stand apart by the same amount. Front to back grows a little more than half as much, feet not at all
        s.broad = np.interp(s.fine, (0, ft, ft + (kn - ft) * .62, kn, kn + (h0 - kn) * .68, h0, h0 + rise * .17, h0 + rise * .55), (feet, feet, calves, knees, thighs, hips, waist, 1))
        for _ in range(60): s.broad[1:-1] = (s.broad[:-2] + 2 * s.broad[1:-1] + s.broad[2:]) / 4
        s.line = sorted((at[n][1], at[n][2]) for n in ('foot_l', 'calf_l', 'thigh_l', 'spine_02', 'spine_03')); print('hips', round(float(h0), 3), '->', hip, 'knees', round(float(kn), 3), '->', round(float(kn + s.rises(kn)), 3))
    def rises(s, y): return np.interp(y, s.fine, s.soft)
    def tall(s, y): return np.interp(y, s.fine, s.slope)
    def wide(s, y): return np.interp(y, s.fine, s.broad)
    def deep(s, y): return 1 + (s.wide(y) - 1) * .6 * np.clip((y - s.ft) / .08, 0, 1)
    def go(s, p, at=None):      # where points end up; at: the place whose shift each takes, for things that keep their form
        c = p if at is None else at; y = c[:, 1]; m = np.interp(y, *zip(*s.line)); return p + np.stack([c[:, 0] * (s.wide(y) - 1), s.rises(y), (c[:, 2] - m) * (s.deep(y) - 1)], 1)
