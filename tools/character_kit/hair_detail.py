"""Adds detail to sculpted hair without changing its style: every spike stays where it is.
It works out how the hair flows from the crown to each tip, draws crisp lock lines and light strokes along that flow, and splits thin side locks off the spikes.
python hair_detail.py <characters/name> <hair.json> [work folder]       after finish_head.py; needs Blender for one step
hair.json: crown and tips, places in metres on the finished body; the other settings are below and can be written there too."""
import sys, os, json, struct, subprocess, numpy as np
sys.path += [os.environ.get('OPENCV_FOLDER', 'D:/ComfyUI-3D/opencv')]
import cv2
from scipy.sparse import coo_matrix, diags
from scipy.sparse.csgraph import connected_components, dijkstra
from scipy.sparse.linalg import spsolve
from scipy.spatial import cKDTree
WHERE, ASK = sys.argv[1], json.load(open(sys.argv[2])); WORK = sys.argv[3] if len(sys.argv) > 3 else os.path.dirname(sys.argv[2]) + '/work'; os.makedirs(WORK, exist_ok=True)
SET = dict(line_gap=.0145, line_width=.0013, line_dark=.60,      # lock lines: space between them, how wide, how dark (0 is black)
           shade_width=.0060, shade=.80,      # the shaded side of each line, as if one lock lies over the next: how wide, how dark
           light_width=.0022, light=1.16,      # light strokes between them
           old_paint=.55,      # how much of the sculpt's own shading stays
           locks=24, lock_long=.075, lock_wide=.0165, lock_thick=.0060, lock_lift=.007,      # side locks: how many, and their size in metres; lift: how far the tips stand off
           seed=5); SET.update(ASK); rng = np.random.default_rng(SET['seed'])
unit = lambda a: a / np.maximum(np.linalg.norm(a, axis=-1, keepdims=True), 1e-12)
# ---- the model
raw = open(WHERE + '/body.glb', 'rb').read(); q = struct.unpack('<I', raw[12:16])[0]; j = json.loads(raw[20:20 + q]); B = bytearray(raw[28 + q:]); KIND = {5121: 'u1', 5123: '<u2', 5125: '<u4', 5126: '<f4'}; SIZE = {'SCALAR': 1, 'VEC2': 2, 'VEC3': 3, 'VEC4': 4}
def get(i): a = j['accessors'][i]; v = j['bufferViews'][a['bufferView']]; c = SIZE[a['type']]; return np.frombuffer(bytes(B), KIND[a['componentType']], a['count'] * c, v.get('byteOffset', 0) + a.get('byteOffset', 0)).reshape(-1, c)
def put(a, kind, ctype):
    while len(B) % 4: B.append(0)
    a = np.ascontiguousarray(a, KIND[ctype]); j['bufferViews'].append(dict(buffer=0, byteOffset=len(B), byteLength=a.nbytes)); B.extend(a.tobytes()); d = dict(bufferView=len(j['bufferViews']) - 1, componentType=ctype, count=len(a), type=kind)
    if kind == 'VEC3': d.update(min=a.min(0).tolist(), max=a.max(0).tolist())
    j['accessors'].append(d); return len(j['accessors']) - 1
hairs = [p for m in j['meshes'] for p in m['primitives'] if j['materials'][p['material']]['name'] == 'Hair']; prim = hairs[0]; others = hairs[1:]      # the sculpt comes first, added locks after it
at = prim['attributes']; P, N, U, J, W, L = [get(at[k]).astype(float) for k in ('POSITION', 'NORMAL', 'TEXCOORD_0', 'JOINTS_0', 'WEIGHTS_0', 'TANGENT')]; T = get(prim['indices']).reshape(-1, 3).astype(int)
_, first, w = np.unique((P / 2e-5).round().astype(int), axis=0, return_index=True, return_inverse=True); w = w.ravel(); X = P[first]; t = w[T]; ok = (t[:, 0] != t[:, 1]) & (t[:, 1] != t[:, 2]) & (t[:, 0] != t[:, 2]); t, T = t[ok], T[ok]; n = len(X)
VN = np.zeros((n, 3)); f = np.cross(X[t[:, 1]] - X[t[:, 0]], X[t[:, 2]] - X[t[:, 0]]); [np.add.at(VN, t[:, k], f) for k in range(3)]; FA = np.linalg.norm(f, axis=1) / 2; FN = unit(f); VN = unit(VN)
if (np.sign((L[first][:, :3] * VN).sum(1))).mean() < 0: VN, FN = -VN, -FN
# ---- the flow: like water from the crown to the tips, held back by the creases between spikes
E = np.concatenate([t[:, [0, 1]], t[:, [1, 2]], t[:, [2, 0]]]); O = np.concatenate([t[:, 2], t[:, 0], t[:, 1]]); e1, e2 = X[E[:, 0]] - X[O], X[E[:, 1]] - X[O]; cot = np.clip((e1 * e2).sum(1) / np.maximum(np.linalg.norm(np.cross(e1, e2), axis=1), 1e-12), .05, 5) / 2
d = X[E[:, 1]] - X[E[:, 0]]; hollow = np.clip(((VN[E[:, 1]] - VN[E[:, 0]]) * unit(d)).sum(1), -1, 1); cot = cot * np.exp(-3.0 * np.maximum(-hollow, 0)); A = coo_matrix((cot, (E[:, 0], E[:, 1])), shape=(n, n)).tocsr(); A = A + A.T; far = coo_matrix((np.linalg.norm(d, axis=1), (E[:, 0], E[:, 1])), shape=(n, n)).tocsr(); far = far.maximum(far.T)
piece = connected_components(A)[1]; tree = cKDTree(X); crown = tree.query(ASK['crown'])[1]; tips = np.array([tree.query(p)[1] for p in ASK['tips']]); main = piece == piece[crown]
from_crown = dijkstra(far, indices=crown); from_tip = dijkstra(far, indices=tips); value = np.full(n, np.nan); edge_low = main & (X[:, 1] < X[main][:, 1].min() + .035) & (from_tip.min(0) > .07) & (X[:, 2] < .03)
value[edge_low] = .55; value[from_crown < .008] = 0; value[from_tip.min(0) < .004] = 1; value[~main] = 0; know = ~np.isnan(value); Lap = diags(np.asarray(A.sum(1)).ravel()) - A; h = value.copy(); h[~know] = spsolve(Lap[~know][:, ~know].tocsc(), -Lap[~know][:, know] @ value[know])
def slope(v):
    g = np.zeros((len(t), 3))
    for a, b, c in ((0, 1, 2), (1, 2, 0), (2, 0, 1)): g += v[t[:, a]][:, None] * np.cross(FN, X[t[:, c]] - X[t[:, b]]) / (2 * FA[:, None])
    return unit(g)
own = from_tip.argmin(0)[t[:, 0]]; to_tip = -np.stack([slope(np.where(np.isfinite(d_), d_, 9.)) for d_ in from_tip])[own, np.arange(len(t))]; close_ = np.clip((.085 - from_tip.min(0)[t].mean(1)) / .045, 0, 1)[:, None]; g = unit(slope(h) * (1 - close_) + to_tip * close_)      # near a tip, straight along its own spike
G = np.zeros((n, 3)); [np.add.at(G, t[:, k], unit(g) * FA[:, None]) for k in range(3)]; near = far.copy(); near.data = np.ones_like(near.data)
for _ in range(14): G = unit(G) + .8 * (near @ unit(G)) / np.maximum(np.asarray(near.sum(1)), 1); G -= VN * (G * VN).sum(1, keepdims=True)
G = unit(G)
# points all over the surface, to walk along
count = np.maximum((FA / 6e-7).astype(int), 1); fi = np.repeat(np.arange(len(t)), count); why = [0, 0, 0]; r1, r2 = np.sqrt(rng.random(len(fi))), rng.random(len(fi)); bary = np.stack([1 - r1, r1 * (1 - r2), r1 * r2], 1); mix = lambda a: (a[t[fi]] * bary[..., None]).sum(1)
SP, SN, SG = mix(X), unit(mix(VN)), unit(mix(G)); STIP = (from_tip.min(0)[t[fi]] * bary).sum(1); SMAIN = main[t[fi, 0]]; surf = cKDTree(SP); outer = SMAIN & ((SN * unit(SP - np.array([0, X[main][:, 1].mean(), X[main][:, 2].mean()]))).sum(1) > -.25)
def walk(i, long, back=True, step=.0016):      # from a point toward the crown (or the tip)
    p, nn = SP[i], SN[i]; line = [i]
    while len(line) * step < long:
        goal = p + SG[line[-1]] * step * (-1 if back else 1); dist, k = surf.query(goal, 12); fit = (SN[k] * nn).sum(1) > .35
        if not fit.any() or dist[fit][0] > step * 1.5: break
        i = k[fit][0]; p, nn = SP[i], SN[i]
        if from_crown[t[fi[i], 0]] < .012 or i in line[-8:]: break
        line.append(i)
    return line
def tidy(a, k=5): a = np.pad(a, ((k // 2, k // 2), (0, 0)), 'edge'); return np.stack([np.convolve(a[:, c], np.ones(k) / k, 'valid') for c in range(a.shape[1])], 1)
# ---- lock lines, evenly spaced along the flow; the first ones start at the tips
drawn = []; taken = np.zeros((0, 3)); order = np.concatenate([rng.permutation(np.nonzero(outer & (STIP > .010) & (STIP < .016))[0])[:600], rng.permutation(np.nonzero(outer & (STIP >= .016))[0])[:2600]]); done = cKDTree(np.zeros((1, 3)) + 9)
for i in order:
    gap = SET['line_gap'] * np.clip(.38 + STIP[i] / .05, .4, 1.0)
    if done.query(SP[i])[0] < gap: continue
    whole = walk(i, .045, False)[::-1][:-1] + walk(i, rng.uniform(.08, .15)); pts = SP[whole]; close = done.query(pts)[0]; free = close > SET['line_gap'] * .42 * np.clip(.35 + STIP[whole] / .05, .35, 1); k0 = whole.index(i) if i in whole else 0; a = k0
    while a > 0 and free[a - 1]: a -= 1
    b = k0
    while b < len(whole) - 1 and free[b + 1]: b += 1
    if (b - a) * .0016 < .040: why[0] += 1; continue
    whole = whole[a:b + 1]; turn = unit(np.gradient(tidy(tidy(SP[whole], 13), 13), axis=0)); bend_ = np.arccos(np.clip((turn[6:] * turn[:-6]).sum(1), -1, 1))
    if len(bend_) and (bend_.max() > .5 or bend_.sum() / 6 > 1.5): why[1] += 1; continue
    drawn.append((tidy(tidy(SP[whole], 13), 13), tidy(SN[whole], 13))); taken = np.vstack([taken, SP[whole]]); done = cKDTree(taken)
def ink(lines, wide, lean=.45):      # each line swells and runs out to nothing at both ends
    pp, nn, rr, dd = [], [], [], []
    for p, nrm in lines:
        s = np.linspace(0, 1, len(p)); fine = np.linspace(0, 1, len(p) * 5); r = wide / 2 * np.minimum(1, np.minimum(fine / lean, (1 - fine) / (1 - lean)) * 1.25) ** .8 * rng.uniform(.65, 1.15); pp.append(np.stack([np.interp(fine, s, p[:, c]) for c in range(3)], 1)); nn.append(np.stack([np.interp(fine, s, nrm[:, c]) for c in range(3)], 1)); rr.append(r); dd.append(unit(np.gradient(pp[-1], axis=0)))
    return np.concatenate(pp), unit(np.concatenate(nn)), np.concatenate(rr), np.concatenate(dd)
dark = ink(drawn, SET['line_width']); shine = []
for p, nrm in drawn:      # light strokes run beside some of the lines
    if len(p) < 16 or rng.random() > .55: continue
    a = int(len(p) * rng.uniform(.1, .35)); b = int(len(p) * rng.uniform(.6, .9)); side = unit(np.cross(nrm, np.gradient(p, axis=0))) * SET['line_gap'] * .30 * rng.choice([-1, 1]); shine.append(((p + side)[a:b], nrm[a:b]))
pale = ink(shine, SET['light_width'], .3)
# ---- side locks: solid, flat and pointed, each lying along the flow and leaving the spike near its end
VP, VNN, VL, VI, VU, VT = [], [], [], [], [], []; base = 0; ROWS, ROUND = 11, 8; used = np.zeros((0, 3)); made = 0; choice = rng.permutation(np.nonzero(outer & (STIP > .012) & (STIP < .060) & (SP[:, 1] > ASK.get('locks_above', 0)))[0])
for i in choice[:4000]:
    if made >= SET['locks']: break
    if len(used) and np.linalg.norm(used - SP[i], axis=1).min() < SET['lock_wide'] * 1.25: continue
    size = rng.uniform(.7, 1.15); path = walk(i, SET['lock_long'] * size)
    if len(path) * .0016 < SET['lock_long'] * size * .8: continue
    way = unit(np.gradient(tidy(tidy(SP[path], 13), 13), axis=0)); start_n, end_n = SN[path[-1]], SN[path[0]]
    if (way[3] * way[-4]).sum() < .80 or (start_n * end_n).sum() < .35 or from_crown[t[fi[path]][:, 0]].min() < .045: continue      # no lock may curl around a spike
    used = np.vstack([used, SP[path[:12]]]); path = path[::-1]; s = np.linspace(0, 1, len(path)); rows = np.linspace(0, 1, ROWS); take = lambda a: np.stack([np.interp(rows, s, tidy(a, 9)[:, c]) for c in range(3)], 1)
    c, nn = take(SP[path]), unit(take(SN[path])); along = unit(np.gradient(c, axis=0)); sway = rng.choice([-1, 1]) * rng.uniform(.3, 1); side = unit(np.cross(along, nn)); lift = SET['lock_lift'] * size
    c = c + nn * (-.0034 + .0016 * np.minimum(rows * 3, 1) + lift * rows ** 2.2)[:, None] + side * (sway * lift * .9 * rows ** 2.5)[:, None] + along * (.010 * size * rows ** 3)[:, None]; along = unit(np.gradient(c, axis=0)); side = unit(np.cross(along, nn)); up = unit(np.cross(side, along))
    wide = SET['lock_wide'] * size / 2 * np.sin(np.pi * np.clip(.03 + .97 * rows ** .85, 0, 1)) ** .85; thick = SET['lock_thick'] * size / 2 * (wide / wide.max()); wide[-1] = thick[-1] = 1e-5; ang = np.linspace(0, 2 * np.pi, ROUND, endpoint=False)
    ring = c[:, None] + side[:, None] * (np.cos(ang)[None, :, None] * wide[:, None, None]) + up[:, None] * (np.sin(ang)[None, :, None] * thick[:, None, None]); own = unit(side[:, None] * (np.cos(ang)[None, :, None] / wide[:, None, None]) + up[:, None] * (np.sin(ang)[None, :, None] / thick[:, None, None])); own[-1] = along[-1]
    ring, own = [np.concatenate([a, a[:, :1]], 1) for a in (ring, own)]; big = L[first][tree.query(ring.reshape(-1, 3))[1], :3]
    VP.append(ring.reshape(-1, 3)); VNN.append(own.reshape(-1, 3)); VL.append(unit(big * .78 + own.reshape(-1, 3) * .22)); VI.append(tree.query(ring.reshape(-1, 3))[1]); col, row = np.meshgrid(np.linspace(0, 1, ROUND + 1), rows); VU.append(np.stack([(made + .06 + col.ravel() * .88) / SET['locks'], row.ravel()], 1))
    for r in range(ROWS - 1):
        for k in range(ROUND): a, b = base + r * (ROUND + 1) + k, base + (r + 1) * (ROUND + 1) + k; VT += [[a, a + 1, b + 1], [a, b + 1, b]]
    base += ROWS * (ROUND + 1); made += 1
print('LOOK', len(drawn), 'lines', len(shine), 'light strokes', made, 'side locks; left out', why[0], 'short', why[1], 'crooked')
# ---- a flat layout of its own, in the free part of hair.png
np.savez(WORK + '/hair_in.npz', X=X * 10, t=t)
if not (os.path.exists(WORK + '/hair_uv.npz') and np.array_equal(np.load(WORK + '/hair_uv.npz')['v'], t)):
    subprocess.run([os.environ.get('BLENDER', 'C:/Program Files (x86)/Steam/steamapps/common/Blender/blender.exe'), '-b', '--factory-startup', '--python', os.path.dirname(os.path.abspath(__file__)) + '/blender/unwrap.py', '--', WORK + '/hair_in.npz', WORK + '/hair_uv.npz'], check=True, stdout=subprocess.DEVNULL)
uv = np.load(WORK + '/hair_uv.npz')['uv'].copy(); uv[..., 1] = 1 - uv[..., 1]; old = cv2.imread(WHERE + '/hair.png')[..., :3]; S_ = old.shape[0]; full = np.zeros((S_, S_), np.uint8)
for p in others: o = get(p['attributes']['TEXCOORD_0']) * S_; [cv2.fillConvexPoly(full, o[k].round().astype(np.int32), 1) for k in get(p['indices']).reshape(-1, 3).astype(int)]
full = cv2.dilate(full, np.ones((17, 17))); small = cv2.resize(full, (256, 256), interpolation=cv2.INTER_AREA) if False else full.reshape(256, S_ // 256, 256, S_ // 256).max((1, 3)); best = (0,); high = np.zeros(256, int)
for y in range(256):      # the largest free rectangle
    high = np.where(small[y] == 0, high + 1, 0)
    for x in range(256):
        m = high[x]
        for x1 in range(x, 256):
            m = min(m, high[x1])
            if m * (256 - x) <= best[0]: break
            if m * (x1 - x + 1) > best[0] and min(m, x1 - x + 1) > 60: best = (m * (x1 - x + 1), x, y - m + 1, x1 - x + 1, m)
_, bx, by, bw, bh = [v / 256 if k else v for k, v in enumerate(best)]; strip = bh * .16; uv = uv * [bw * .99, bh - strip - .004] + [bx + .002, by + .002]; print('LOOK room in the picture', round(bw, 2), round(bh, 2))
# ---- the paint
pic = old.astype(np.float32); base_color = np.median(old.reshape(-1, 3), 0).astype(np.float32); ids = np.full((S_, S_), -1, np.int32); px = uv * S_
for k in range(len(t)): cv2.fillConvexPoly(ids, np.ascontiguousarray(px[k].round().astype(np.int32)), k)
yy, xx = np.nonzero(ids >= 0); k = ids[yy, xx]; a, b, c = px[k, 0], px[k, 1], px[k, 2]; q_ = np.stack([xx, yy], 1).astype(float); den = (b[:, 0] - a[:, 0]) * (c[:, 1] - a[:, 1]) - (c[:, 0] - a[:, 0]) * (b[:, 1] - a[:, 1]); den = np.where(np.abs(den) < 1e-6, 1e-6, den); u = ((q_[:, 0] - a[:, 0]) * (c[:, 1] - a[:, 1]) - (c[:, 0] - a[:, 0]) * (q_[:, 1] - a[:, 1])) / den; v = ((b[:, 0] - a[:, 0]) * (q_[:, 1] - a[:, 1]) - (q_[:, 0] - a[:, 0]) * (b[:, 1] - a[:, 1])) / den; bc = np.clip(np.stack([1 - u - v, u, v], 1), 0, 1); bc /= bc.sum(1, keepdims=True)
where = (X[t[k]] * bc[..., None]).sum(1); face = unit((VN[t[k]] * bc[..., None]).sum(1)); was = (U[T[k]] * bc[..., None]).sum(1) * S_; under = cv2.remap(cv2.GaussianBlur(old, (0, 0), 2), was[:, 0].astype(np.float32).reshape(-1, 1)[:32000 * (len(was) // 32000 + 1)] if False else np.resize(was[:, 0].astype(np.float32), (-(-len(was) // 4096), 4096)), np.resize(was[:, 1].astype(np.float32), (-(-len(was) // 4096), 4096)), cv2.INTER_LINEAR).reshape(-1, 3)[:len(was)].astype(np.float32)
crease = np.zeros(n); np.add.at(crease, E[:, 0], -hollow); np.add.at(crease, E[:, 1], -hollow); crease /= np.maximum(np.bincount(E.ravel(), minlength=n), 1); crease = np.clip((near @ crease / np.maximum(np.asarray(near.sum(1)).ravel(), 1) + crease) * 1.6, 0, 1); deep = (crease[t[k]] * bc).sum(1)
def touch(marks, side=False):      # how much each dot is covered, measured along the surface; side: a wedge on the lower side only, crisp at the line and soft away from it
    pp, nn, rr, dd = marks; dist, m = cKDTree(pp).query(where, 6, distance_upper_bound=.009, workers=-1); hit = np.isfinite(dist); m = np.where(hit, m, 0); off = where[:, None] - pp[m]; up = (off * nn[m]).sum(-1); flat = off - nn[m] * up[..., None]; away = (flat * np.cross(nn[m], dd[m])).sum(-1); along = (flat * dd[m]).sum(-1); fit = hit & ((nn[m] * face[:, None]).sum(-1) > .3) & (np.abs(up) < .0035); soft = bw * .00006 + .00009
    if not side: return np.where(fit, np.clip((rr[m] - np.linalg.norm(flat, axis=-1)) / soft + .5, 0, 1), 0).max(1)
    lower = np.where(np.cross(nn[m], dd[m])[..., 1] > 0, -away, away); wide = rr[m] * SET['shade_width'] / SET['line_width'] * 2; return np.where(fit & (np.abs(along) < .0012), np.clip(lower / soft + .5, 0, 1) * np.clip((wide - lower) / (wide * .25 + 1e-5), 0, 1), 0).max(1)
col = base_color + (under - base_color) * SET['old_paint']; col *= (1 - .28 * deep)[:, None]; col = np.where(True, col + (np.clip(col * SET['light'] + 6, 0, 255) - col) * touch(pale)[:, None], col); line = touch(dark)[:, None]; col *= 1 - touch(dark, True)[:, None] * (1 - SET['shade'] * np.array([.93, .95, 1.0], np.float32)); col = col * (1 - line * (1 - SET['line_dark'] * np.array([.80, .86, 1.0], np.float32))); pic[yy, xx] = col
# paint for the side locks: one crease line down the middle, darker where they leave the spike
x0, x1, y0, y1 = [int(v * S_) for v in (bx + .002, bx + bw - .002, by + bh - strip + .002, by + bh - .004)]; gy, gx = np.mgrid[0:y1 - y0, 0:x1 - x0]; r = gy / (y1 - y0); cell = gx / (x1 - x0) * max(made, 1); cc = (cell % 1 - .06) / .88 * 2 % 1; which = np.minimum(cell.astype(int), max(made, 1) - 1); bend = rng.uniform(.3, .7, max(made, 1))[which]; start = rng.uniform(.1, .35, max(made, 1))[which]
thin = .055 * np.clip(np.minimum((r - start) / .25, (.93 - r) / .4), 0, 1); mark = np.clip((thin - np.abs(cc - bend)) / .018 + .5, 0, 1) * (thin > 0); thin2 = .05 * np.clip(np.minimum((r - .3) / .2, (.8 - r) / .3), 0, 1); mark2 = np.clip((thin2 - np.abs(cc - bend - .17)) / .018 + .5, 0, 1) * (thin2 > 0); sheet = np.repeat((base_color * 1.03)[None, None], y1 - y0, 0).repeat(x1 - x0, 1) * (1 - .12 * np.clip(1 - r / .35, 0, 1))[..., None]; sheet = sheet + (np.clip(sheet * SET['light'] + 6, 0, 255) - sheet) * mark2[..., None]; sheet = sheet * (1 - mark[..., None] * (1 - SET['line_dark'] * np.array([.80, .86, 1.0]))); pic[y0:y1, x0:x1] = sheet
# spread the paint past the edges of each part, so no seams show
have = np.zeros((S_, S_), np.uint8); have[yy, xx] = 1; have[y0:y1, x0:x1] = 1; ring = (cv2.dilate(have, np.ones((13, 13))) > 0) & (have == 0) & (full == 0); from scipy.ndimage import distance_transform_edt as edt; at_ = edt(have == 0, return_distances=False, return_indices=True); pic[ring] = pic[at_[0][ring], at_[1][ring]]; cv2.imwrite(WHERE + '/hair.png', np.clip(pic, 0, 255).round().astype('uint8'))
# ---- write the hair back
corner = np.concatenate([t.reshape(-1, 1), (uv.reshape(-1, 2) * 65536).round().astype(int)], 1); uniq, fu, idx = np.unique(corner, axis=0, return_index=True, return_inverse=True); who = uniq[:, 0]; src = first[who]; UV = uv.reshape(-1, 2)[fu]; idx = idx.ravel().reshape(-1, 3)
if made:
    vi = np.concatenate(VI); lu = np.concatenate(VU); lu = np.stack([(x0 + lu[:, 0] * (x1 - x0)) / S_, (y0 + lu[:, 1] * (y1 - y0 - 1)) / S_], 1); idx = np.concatenate([idx, np.array(VT) + len(who)]); PP = np.concatenate([X[who]] + VP); NN = np.concatenate([unit(N[src])] + VNN); TT = np.concatenate([L[src]] + [np.concatenate([a, np.ones((len(a), 1))], 1) for a in VL]); src = np.concatenate([src, first[vi]]); UV = np.concatenate([UV, lu])
else: PP, NN, TT = X[who], unit(N[src]), L[src]
jt = j['accessors'][at['JOINTS_0']]['componentType']; at.update(POSITION=put(PP, 'VEC3', 5126), NORMAL=put(NN, 'VEC3', 5126), TANGENT=put(TT, 'VEC4', 5126), TEXCOORD_0=put(UV, 'VEC2', 5126), JOINTS_0=put(J[src], 'VEC4', jt), WEIGHTS_0=put(W[src], 'VEC4', 5126)); prim['indices'] = put(idx.reshape(-1, 1), 'SCALAR', 5125)
while len(B) % 4: B.append(0)
j['buffers'][0]['byteLength'] = len(B); js = json.dumps(j, separators=(',', ':')).encode(); js += b' ' * (-len(js) % 4); open(WHERE + '/body.glb', 'wb').write(struct.pack('<4sII', b'glTF', 2, 28 + len(js) + len(B)) + struct.pack('<I4s', len(js), b'JSON') + js + struct.pack('<I4s', len(B), b'BIN\0') + bytes(B)); print('LOOK hair', len(PP), 'points', len(idx), 'triangles')
