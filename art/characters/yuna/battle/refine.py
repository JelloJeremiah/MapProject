"""The last pass over Yuna's battle form: plain flat sides get panel lines, corner screws and small slots, so no part looks emptier than its neighbour.
Everything added here is fine detail that game.py turns into pictures."""
from knight import *
import head, random
PLAIN = ('belly_plate', 'belt_front', 'crotch_front', 'crotch_back', 'hip_wing_l', 'x_helm_frame_l', 'x_handplate_l', 'x_vambrace_l', 'x_vambrace_front_l', 'x_layer_vambrace_', 'x_layer_couter_', 'x_couter_l', 'x_rerebrace_', 'x_eave_l', 'x_pauldron_l', 'x_gorget_l', 'x_belt_plate_l', 'x_cuisse', 'x_hip_plate_l', 'x_greave', 'x_calf', 'x_instep_plate_l', 'x_heel_guard_l', 'heel_plate_l', 'toe_plate_l', 'instep_l', 'calf_plate_l', 'calf_low_l', 'thigh_back_l', 'sheath_body', 'sheath_tip', 'sheath_mouth', 'guard')
SKIP = ('_under',)
def flat(name, P3, n, bone, colour, weights, both, wide, lift=.0004):      # a thin strip along a line of points on one flat side
    P3 = np.array(P3); t = np.gradient(P3, axis=0); t = unit(t); x = np.cross(t, n) * wide / 2; return done(loft([[p - q - n * .001, p - q + n * lift, p + q + n * lift, p + q - n * .001] for p, q in zip(P3, x)]), tag('facet', both), bone, colour, 'dark', None, both=both, weights=weights, smooth=False)
def refine():
    DRAWN = np.concatenate([points(q) for q, _ in PARTS if q['of'].startswith('b_line') and not q.name.endswith('_r')])
    for o, w in list(PARTS):
        k = o['of']
        if not k.startswith(PLAIN) or any(q in k for q in SKIP) or k.endswith('_l') and points(o)[:, 0].mean() < 0: continue
        both = k.endswith('_l'); r = random.Random(k); me = o.data

        for f in sorted(me.polygons, key=lambda f: -f.area)[:7]:
            if f.area < 4.2e-4: continue
            n = np.array(f.normal); c = np.array(f.center); X = unit(np.cross(n, (0, 0, 1.) if abs(n[2]) < .9 else (0, 1., 0))); Z = np.cross(n, X); P = np.array([np.array(me.vertices[i].co) for i in f.vertices]); q = np.stack([(P - c) @ X, (P - c) @ Z], 1)
            busy = (np.linalg.norm(DRAWN - c, axis=1) < .012).any()      # it already has lines of its own
            keep = [0]      # corners only, without the little ones a bevel leaves
            for i in range(1, len(q)):
                if np.linalg.norm(q[i] - q[keep[-1]]) > .006: keep.append(i)
            q = q[keep]
            if len(q) < 3: continue
            size = np.ptp(q, 0); s = min(.0062, size.min() * .17); area = lambda a: .5 * np.sum(a[:, 0] * np.roll(a[:, 1], -1) - np.roll(a[:, 0], -1) * a[:, 1]); i_ = head.edge_out(q, -s)
            if size.min() < .016 or area(i_) * area(q) <= 0 or abs(area(i_)) < .3 * abs(area(q)) or abs(area(i_)) > abs(area(q)): continue
            put = lambda a: c + X * a[0] + Z * a[1]; m = len(i_); j = r.randrange(m)
            if not busy:
                L = [i_[j] + (i_[(j + 1) % m] - i_[j]) * .30] + [i_[(j + 1 + a) % m] for a in range(m - 1)] + [i_[j] + (i_[(j - 1) % m] - i_[j]) * .12]; D_ = [a + (b - a) * t for a, b in zip(L, L[1:]) for t in (0, .5)] + [L[-1]]; flat('facet', [put(a) for a in D_], n, o['bone'] or None, BLACK, w, both, .0011)
            for a in range(0, m, 2 if m > 3 else 1):
                z = put(i_[a] * (.93 if busy else .84)); done(turned([(0, .0019), (.7, .0019), (1, .0013)], z - n * .001, z + n * .0011, 8), tag('rivet', both), o['bone'] or None, STEEL, 'dark', None, both=both, weights=w)
            if not busy and size.min() > .026 and r.random() < .4:      # a few short slots off the middle
                d = X if size[0] > size[1] else Z; e = Z if size[0] > size[1] else X; g = c + d * size.max() * r.choice((-.16, .16)); 
                for b in range(3): z = g + d * b * .0062; flat('facet', [z - e * .0055 - d * .0012, z, z + e * .0055 + d * .0012], n, o['bone'] or None, BLACK, w, both, .0028)
