"""The Sandveil: a masked desert warrior, built from separate garments on the skeleton everybody shares.
All of it, from the game folder (about 30 seconds):   blender -b --factory-startup --python-exit-code 1 -P art/models/sandveil/build.py
In an open Blender: exec(open(r'<this file>').read(), {'__file__': r'<this file>', 'LIVE': True})      works in a scene of its own and saves nothing; add 'SAVE': True to put it in the game as well
Metres; x is his left, y points backward, z up, soles at 0. Every garment is a grid of rows and columns, so its picture, its threads and its
weights all come straight from the grid and nothing has to be baked. The tables and numbers in each garment are the design: change those.
Then Godot's import. Moves are made by moves.py."""
import bpy, math, os, sys, json, struct, time
import numpy as np
from mathutils import Vector as V, Matrix as M
from mathutils.bvhtree import BVHTree
HERE = os.path.dirname(os.path.abspath(__file__)).replace('\\', '/'); GAME = os.path.dirname(os.path.dirname(os.path.dirname(HERE))); OUT = GAME + '/creatures/sandveil'
LIVE = globals().get('LIVE', False); SAVE = globals().get('SAVE', not LIVE); T0 = time.time(); SIZE = 4096 if SAVE else 2048
# ---- colours, read off the picture. Each cloth: light, base, shade, deep
CREAM = ('efdcb0', 'd9bf8c', '9a8456', '625738'); TAN = ('b98e62', '80603f', '4c4129', '242c1f'); SAND = ('e6cfa4', 'c3a477', '846d4a', '48432b'); VEIL = ('f2e2be', 'e0cda4', 'ab966b', '685c3e')
GREEN = ('2f8a66', '17694d', '0f4b3a', '0a2f28'); DARK = ('4d5a49', '2c3a30', '1c2a24', '101a17'); LEATHER = ('4a5344', '2a3329', '1c2822', '0f1815')
BONE = ('b08a5c', '6b4a2e', '3d2817', '1d130c'); GLOOM = ('0d0b0a', '090807', '060505', '030303'); OLIVE = ('8a8d5e', '5c6643', '3c4a35', '222e25'); WRAP = ('94703f', '624829', '3e311f', '202119'); SKIN = ('e0b389', 'c4926b', '99654a', '63402f'); SILVER = ('fbf4dc', 'd6ccae', '9b8f72', '5a5140')

lerp = lambda a, b, t: a + (b - a) * t
def step(a, b, x): q = np.clip((np.asarray(x, float) - a) / (b - a), 0, 1); return q * q * (3 - 2 * q)
unit = lambda a: np.asarray(a, float) / np.maximum(np.linalg.norm(a, axis=-1, keepdims=True), 1e-9)
hx = lambda h: np.array([int(h[i:i + 2], 16) / 255 for i in (0, 2, 4)], np.float32)
def table(T, z): T = np.array(sorted(T), float); return [np.interp(z, T[:, 0], T[:, k]) for k in range(1, T.shape[1])]
def curve(pts, n):      # a smooth line through a few points
    q = np.asarray(pts, float); q = np.vstack([2 * q[0] - q[1], q, 2 * q[-1] - q[-2]]); t = np.linspace(0, len(pts) - 1 - 1e-6, n); i = t.astype(int); f = (t - i)[:, None]; a, b, c, d = q[i], q[i + 1], q[i + 2], q[i + 3]
    return .5 * (2 * b + (c - a) * f + (2 * a - 5 * b + 4 * c - d) * f ** 2 + (3 * b - a - 3 * c + d) * f ** 3)
def soft(T, n=120):      # a table with its corners rounded
    T = np.array(sorted(T), float); z = np.linspace(T[0, 0], T[-1, 0], n); q = np.stack([np.interp(z, T[:, 0], T[:, k]) for k in range(1, T.shape[1])], 1); w = max(2, n // 24)
    for _ in range(3): e = np.pad(q, ((w, w), (0, 0)), mode='reflect', reflect_type='odd'); q = np.stack([np.convolve(e[:, k], np.ones(2 * w + 1) / (2 * w + 1), 'valid') for k in range(q.shape[1])], 1)
    return np.column_stack([z, q])
def oval(a, hw, yf, yb, e=.86):      # a slice of a body. a: 0 is front, 90 degrees his left
    s, c = np.sin(a), np.cos(a); m, h = (yf + yb) / 2, (yb - yf) / 2; return hw * np.sign(s) * np.abs(s) ** e, m - h * np.sign(c) * np.abs(c) ** e
def noise(p, size, seed):
    p = np.asarray(p, float); R = np.random.default_rng(seed).random((32, 32, 32)).astype(np.float32); q = p / size + 100.5; i = np.floor(q).astype(int); f = (q - i).astype(np.float32); f = f * f * (3 - 2 * f); i &= 31; j = (i + 1) & 31; out = 0
    for a in (0, 1):
        for b in (0, 1):
            for c in (0, 1): out = out + R[(j if a else i)[..., 0], (j if b else i)[..., 1], (j if c else i)[..., 2]] * (f[..., 0] if a else 1 - f[..., 0]) * (f[..., 1] if b else 1 - f[..., 1]) * (f[..., 2] if c else 1 - f[..., 2])
    return out
ridge = lambda s, k=.62: np.abs(np.sin(np.pi * s)) ** k      # rounded folds with a crisp valley between them

# ---- the grids
PARTS = []
def normals(G, closed):
    if closed: du = np.roll(G, -1, 1) - np.roll(G, 1, 1)
    else: du = np.gradient(G, axis=1)
    dv = np.gradient(G, axis=0); N = np.cross(du, dv); L = np.linalg.norm(N, axis=-1, keepdims=True); mean = N.mean(1, keepdims=True); return unit(np.where(L > 1e-10, N, mean))
def piece(name, G, tones, weights, closed=False, thick=0., inside=None, paint=None, weave=None, mat='Paint', centre=None, dense=1., out=None, rims=True):
    """rows go along the garment, columns around it. thick gives it an inside and edges; weave is r, g or b, see person.tscn"""
    G = np.asarray(G, float); N = normals(G, closed); mid = np.asarray(centre, float) if centre is not None else G.mean(1, keepdims=True); side = ((G - mid) * N).sum() if out is None else (N * np.asarray(out, float)).sum()
    if side < 0: G = G[:, ::-1].copy(); N = -N[:, ::-1]
    PARTS.append(dict(name=name, G=G, N=N, closed=closed, thick=thick, tones=tones, inside=inside, weights=weights, paint=paint, weave=weave, mat=mat, dense=dense, rims=rims)); return PARTS[-1]
def tree(*names):
    v, f = [], []
    for p in PARTS:
        if any(p['name'] == n or n.endswith('*') and p['name'].startswith(n[:-1]) for n in names):
            n, m = p['G'].shape[:2]; k = len(v); v += [tuple(q) for q in p['G'].reshape(-1, 3)]; c = m if p['closed'] else m - 1; f += [(k + i * m + j, k + i * m + (j + 1) % m, k + (i + 1) * m + (j + 1) % m, k + (i + 1) * m + j) for i in range(n - 1) for j in range(c)]
    return BVHTree.FromPolygons(v, f)
def lay_over(G, t, middle, gap, easy=8):      # pushes cloth out until it lies on what is under it, softly
    middle = np.asarray(middle, float); d = G - middle; far = np.linalg.norm(d, axis=-1); d = d / far[..., None]; need = np.zeros_like(far)
    for i in np.ndindex(far.shape):
        h = t.ray_cast(V(middle + d[i] * (far[i] + .16)), V(-d[i]), .30)
        if h[0]: need[i] = max(0, .16 - h[3] + gap)
    for _ in range(easy): e = np.pad(need, 1, 'edge'); need = np.maximum(need, (e[:-2, 1:-1] + e[2:, 1:-1] + e[1:-1, :-2] + e[1:-1, 2:]) / 4)
    return G + d * need[..., None]
def cross_folds(G, closed, high, wide, seed):      # small creases that no table describes
    N = normals(G, closed); q = noise(G, wide, seed) - .5; k = np.abs(noise(G, wide * 1.7, seed + 7) - .5) * 2; return G + N * (q * high - np.exp(-(k / .16) ** 2) * high * .55)[..., None]

# ---- the skeleton, eyes and skull come from Jericho; the bones that swing are new
if LIVE and bpy.data.scenes.get('Sandveil'):      # his own things, also from a run that failed halfway
    for o in bpy.data.scenes['Sandveil'].objects:
        for d in [o.data] + [q.material for q in o.material_slots]:
            if d: d['sandveil'] = 1
KINDS = (bpy.data.meshes, bpy.data.armatures, bpy.data.materials, bpy.data.images, bpy.data.cameras)
THEIRS = {d.session_uid for kind in KINDS for d in kind if not d.get('sandveil')}      # whatever else is in an open Blender is never touched
def clear():      # what is left of him from before, or new things get names such as Paint.001
    for kind in KINDS:
        for d in [d for d in kind if not d.users and d.session_uid not in THEIRS]: kind.remove(d)
if LIVE:
    scene = bpy.data.scenes.get('Sandveil') or bpy.data.scenes.new('Sandveil'); bpy.context.window.scene = scene
    for o in list(scene.objects): bpy.data.objects.remove(o, do_unlink=True)
    clear()
else: bpy.ops.wm.read_factory_settings(use_empty=True)
import subprocess, tempfile; WEARER = tempfile.mkdtemp() + '/jericho.glb'; open(WEARER, 'wb').write(subprocess.run(['git', '-C', GAME, 'show', '3105c17:characters/jericho/body.glb'], capture_output=True, check=True).stdout)      # Jericho's first body, out of Git: he has had another since 1 January 2027, and this skirt is cut to the first
before = set(bpy.data.objects); bpy.ops.import_scene.gltf(filepath=WEARER); mine = [o for o in bpy.data.objects if o not in before]
arm = next(o for o in mine if o.type == 'ARMATURE'); face, skull = (next(o for o in arm.children if o.name.startswith(n)) for n in ('Face', 'Skull'))
for o in mine:
    if o not in (arm, face, skull): bpy.data.objects.remove(o, do_unlink=True)
clear()
at = {b.name: np.array(b.head_local) for b in arm.data.bones}; BIND = {b.name: np.array(b.matrix_local) for b in arm.data.bones}

# ---- skirt: how far out it stands and where it ends, all round him
SKIRT = [(1.10, .143, -.118, .134), (1.02, .160, -.134, .150), (.93, .186, -.158, .180), (.80, .228, -.195, .228), (.65, .278, -.232, .290), (.50, .326, -.262, .350), (.34, .360, -.280, .400), (.20, .385, -.290, .430)]
HEM_FRONT = [(-82, .530), (-69, .455), (-50, .610), (-30, .668), (-12, .628), (4, .690), (20, .748), (38, .728), (56, .620), (72, .440), (76, .455)]
HEM_BACK = [(62, .540), (74, .470), (92, .395), (112, .300), (130, .335), (152, .270), (172, .225), (190, .260), (212, .235), (236, .330), (252, .300), (272, .400), (288, .470), (300, .545)]
SK = soft(SKIRT); CHAINS, LEVELS = [i * 36. for i in range(10)], (1.045, .835, .630, .430)
def skirt_at(a, z, more=0.):      # a in degrees
    r = np.radians(a); hw, yf, yb = (np.interp(z, SK[:, 0], SK[:, k]) for k in (1, 2, 3)); x, y = oval(r, hw + more, yf - more, yb + more, .94); low = np.clip((1.02 - z) / .55, 0, 1.3); return np.stack(np.broadcast_arrays(x * (1 + .10 * low) - .030 * low, y, z), -1)
TAILS = dict(upper=[(-.030, -.150, 1.075), (-.095, -.180, 1.010), (-.185, -.180, .955), (-.275, -.140, .900), (-.345, -.085, .825), (-.385, -.030, .735)],
    lower=[(.012, -.152, 1.070), (-.030, -.195, .960), (-.105, -.228, .880), (-.205, -.238, .800), (-.300, -.218, .705), (-.375, -.180, .590), (-.415, -.140, .460)])
FLAPS = dict(l=[(.098, .030, 1.735), (.150, .030, 1.590)], r=[(-.098, .030, 1.735), (-.150, .030, 1.590)], b=[(0, .125, 1.720), (0, .155, 1.540)])
BIB = [(0, -.120, 1.470), (0, -.165, 1.340)]
bpy.context.view_layer.objects.active = arm; arm.hide_set(False); arm.select_set(True); bpy.ops.object.mode_set(mode='EDIT'); eb = arm.data.edit_bones
for b in [b for b in eb if b.name.startswith(('coat', 'scarf'))]: eb.remove(b)
def chain(name, pts, parent):
    last = eb[parent]
    for i in range(len(pts) - 1): b = eb.new(f'{name}_{i + 1}'); b.head, b.tail, b.parent, last = V(pts[i]), V(pts[i + 1]), last, b
for i, a in enumerate(CHAINS): chain(f'coat{i}', [skirt_at(a, z) for z in LEVELS], 'pelvis')
ROPES = {}
for k, q in TAILS.items(): ROPES[k] = curve(q, 5); chain('hair_tail' + k, ROPES[k], 'coat9_1')      # the sash hangs on the skirt, so it moves out with it
for k, q in FLAPS.items(): chain('hair_flap' + k, q, 'Head')
chain('hair_bib', BIB, 'spine_03'); bpy.ops.object.mode_set(mode='OBJECT')

# ---- what follows which bone
S2, S3, NK = at['spine_02'][2], at['spine_03'][2], at['neck_01'][2]
def spine(p):
    z = p[..., 2]; a, b, c, n = step(.98, 1.07, z), step(S2 - .05, S2 + .04, z), step(S3 - .06, S3 + .04, z), step(NK - .02, NK + .05, z); return {'pelvis': 1 - a, 'spine_01': a * (1 - b), 'spine_02': a * b * (1 - c), 'spine_03': a * b * c * (1 - n), 'neck_01': a * b * c * n}
fixed = lambda **k: (lambda p: {n: np.full(p.shape[:-1], float(v)) for n, v in k.items()})
def arm_of(s):
    def of(p):
        a, b, c = (at[n + s] for n in ('upperarm', 'lowerarm', 'hand')); d1, d2 = unit(b - a), unit(c - b); t1, t2 = (p - a) @ d1, (p - b) @ unit(d1 + d2); L = np.linalg.norm(c - b); up = step(-.055, .045, t1); low = step(-.045, .045, t2); hand = step(L - .010, L + .018, (p - b) @ d2)
        return {'spine_03': (1 - up) * .45, 'clavicle' + s: (1 - up) * .55, 'upperarm' + s: up * (1 - low), 'lowerarm' + s: up * low * (1 - hand), 'hand' + s: up * low * hand}
    return of
def leg_of(s):
    def of(p):
        x, y, z = np.moveaxis(p, -1, 0); hip = step(.80, .92, z + .12 * np.maximum(0, y)); k = at['calf' + s][2]; calf = 1 - step(k - .05, k + .05, z); foot = 1 - step(.095, .150, z); f, b = at['foot' + s], at['ball' + s]; d = unit((b - f) * (1, 1, 0)); ball = step(-.018, .018, (p - b) @ d) * (z < .16); w = 1 - hip
        return {'pelvis': hip, 'thigh' + s: w * (1 - calf), 'calf' + s: w * calf * (1 - foot), 'foot' + s: w * calf * foot * (1 - ball), 'ball' + s: w * calf * foot * ball}
    return of
def w_skirt(p):
    z = p[..., 2]; a = np.degrees(np.arctan2(p[..., 0], -(p[..., 1] - .02))) % 360; hold = step(.985, 1.055, z); out = {'pelvis': hold}; l2, l3 = step(LEVELS[1] + .06, LEVELS[1] - .06, z), step(LEVELS[2] + .06, LEVELS[2] - .06, z); free = 1 - hold
    for i, c in enumerate(CHAINS): n = np.maximum(0, 1 - np.abs((a - c + 180) % 360 - 180) / 36.); n = n * n * (3 - 2 * n); out[f'coat{i}_1'], out[f'coat{i}_2'], out[f'coat{i}_3'] = free * n * (1 - l2), free * n * l2 * (1 - l3), free * n * l2 * l3
    return out
def w_rope(k):
    def of(p):
        q = ROPES[k]; seg = np.linalg.norm(np.diff(q, axis=0), axis=1); s0 = np.r_[0, np.cumsum(seg)]; best = np.full(p.shape[:-1], 9.); s = np.zeros(p.shape[:-1])
        for i in range(len(seg)): d = q[i + 1] - q[i]; t = np.clip(((p - q[i]) @ d) / (d @ d), 0, 1); f = np.linalg.norm(p - q[i] - t[..., None] * d, axis=-1); s = np.where(f < best, s0[i] + t * seg[i], s); best = np.minimum(best, f)
        out = {'pelvis': step(.03, 0, s)}; mid = (s0[1:] + s0[:-1]) / 2
        for i in range(len(seg)): n = np.maximum(0, np.where(s < mid[i], 1 - (mid[i] - s) / (mid[i] - mid[i - 1]) if i else 1, 1 - (s - mid[i]) / (mid[i + 1] - mid[i]) if i < len(seg) - 1 else 1)); out[f'hair_tail{k}_{i + 1}'] = n * (1 - out['pelvis'])
        return out
    return of
def w_flap(p):
    a = np.degrees(np.arctan2(p[..., 0], -(p[..., 1] - .02))) % 360; low = step(1.725, 1.60, p[..., 2]); back = step(105, 150, a) * step(255, 210, a); left = (a < 180) * (1 - back); return {'Head': 1 - low, 'hair_flapb_1': low * back, 'hair_flapl_1': low * left, 'hair_flapr_1': low * (1 - back - left)}
def w_cowl(p):
    x, y, z = np.moveaxis(p, -1, 0); n = step(1.485, 1.555, z) * .75; side = step(.10, .20, np.abs(x)) * .35; bib = step(1.44, 1.34, z) * step(.0, -.10, y) * step(.17, .08, np.abs(x)) * .85; r = 1 - n; return {'neck_01': n, 'clavicle_l': r * side * (x > 0), 'clavicle_r': r * side * (x < 0), 'hair_bib_1': r * (1 - side) * bib, 'spine_03': r * (1 - side) * (1 - bib)}

# ---- brushes. c is a picture of one garment: c.P places, c.N ways it faces, c.u and c.v 0 to 1 around and along, c.lit light and shade, c.C the colours
line = lambda d, w: 1 - step(w * .45, w, np.abs(d))
class Sheet: pass
def put(c, colour, how): how = np.clip(how, 0, 1).astype(np.float32)[..., None]; c.C = c.C * (1 - how) + hx(colour) * how
def times(c, colour, how): how = np.clip(how, 0, 1).astype(np.float32)[..., None]; c.C = c.C * (1 - how + hx(colour) * how)
def hem(c, tones, wide=.010, ends=(1,), sew=True):      # a turned edge with a row of stitches
    for e in ends: d = (c.v if e == 0 else 1 - c.v) * c.tall; put(c, tones[2], line(d - wide, .0016) * .8); put(c, tones[0], (d < wide * .35) * .35); put(c, tones[3], line(d - wide * .62, .0011) * (np.sin(c.u * c.wide * 900) > -.2) * .55 * sew)
def tatter(c, tones, wide=.03): d = (1 - c.v) * c.tall; put(c, tones[2], step(wide, .0, d + .02 * (noise(c.P, .012, 5) - .5)) * .55); put(c, tones[3], (noise(c.P * (1, 1, .12), .006, 6) > .62) * step(wide * .8, 0, d) * .6)
def strokes(c, tones, way, much=.5, size=.05):      # long flat brush marks along the cloth, as in the picture
    q = np.stack([c.u * c.wide, c.v * c.tall, c.u * 0], -1); r = math.radians(way); q = np.stack([(q[..., 0] * math.cos(r) + q[..., 1] * math.sin(r)) * .16, -q[..., 0] * math.sin(r) + q[..., 1] * math.cos(r), q[..., 2]], -1); n = noise(q, size * .24, 11) + .25 * c.lit
    put(c, tones[0], step(.70, .73, n) * much); put(c, tones[2], step(.24, .21, n) * much)

# ---- body and tunic
TORSO = soft([(.96, .146, -.104, .128), (1.02, .136, -.104, .122), (1.08, .134, -.104, .114), (1.16, .146, -.114, .118), (1.25, .162, -.124, .128), (1.33, .170, -.120, .134), (1.40, .158, -.098, .128), (1.45, .124, -.072, .114), (1.50, .082, -.044, .100), (1.53, .070, -.036, .094)])
A = np.arange(168) * 2 * math.pi / 168
def tube(T, zs, A, more=0., e=.86): return np.array([np.stack([*oval(A, *(np.interp(z, T[:, 0], T[:, k]) + q for k, q in ((1, more), (2, -more), (3, more))), e), np.full(len(A), z)], -1) for z in zs])
def tunic():
    G = tube(TORSO, np.linspace(1.02, 1.50, 120), A); z, a = G[..., 2], np.broadcast_to(A, G.shape[:2]); s = z / .088 + .60 * np.sin(a - .7) + .35 * np.sin(2 * a + 1.3) + .9 * (noise(G, .16, 3) - .5); h = .0145 * (.45 + .9 * noise(G, .13, 9)) * step(1.03, 1.09, z)
    G = G + normals(G, True) * (ridge(s) * h)[..., None]; G = cross_folds(G, True, .006, .045, 21)
    def look(c):
        strokes(c, TAN, 12, .28, .09); a = np.arctan2(c.P[..., 0], -c.P[..., 1]); put(c, '2c4236', step(1.14, 1.05, c.P[..., 2]) * step(.1, -.25, c.lit) * .7)
    piece('tunic', G, TAN, spine, True, paint=look, weave='r')
tunic()
def leg(s):
    n = '_l' if s > 0 else '_r'; T = soft([(.90, .080), (.80, .074), (.70, .068), (.60, .063), (.52, .059), (.46, .058), (.38, .062), (.30, .058), (.22, .050)]); zs = np.linspace(.92, .22, 90); m = 56; a = np.arange(m) * 2 * math.pi / m; H, K, F = at['thigh' + n], at['calf' + n], at['foot' + n]; G = []
    for z in zs: c = lerp(K, H, (z - K[2]) / (H[2] - K[2])) if z > K[2] else lerp(F, K, (z - F[2]) / (K[2] - F[2])); r = np.interp(z, T[:, 0], T[:, 1]); bulge = .008 * math.exp(-((z - .37) / .07) ** 2); x, y = oval(a, r * .95, -r * 1.04, r * 1.04 + bulge, .95); G.append(np.stack([np.maximum(c[0] * s + x, .004) * s, c[1] + .008 + y, np.full(m, z)], -1))
    G = np.array(G); z = G[..., 2]; f = ridge(z / .034 + .8 * np.sin(a[None] + 1.1 * s) + noise(G, .07, 31)) * .006 * (step(.62, .50, z) * step(.40, .47, z) + step(.34, .28, z) + .25); G = G + normals(G, True) * (f * (1 if normals(G, True)[10, 10] @ (G[10, 10] - G[10].mean(0)) > 0 else -1))[..., None]
    def look(c): strokes(c, LEATHER, 80, .4, .05); d = np.abs(c.u * c.wide % .11 - .055); put(c, LEATHER[3], line(d, .0014) * .8)
    piece('trousers' + n, G, LEATHER, leg_of(n), True, paint=look, weave='b')
leg(1); leg(-1)

# ---- feet
def boot(s):
    n = '_l' if s > 0 else '_r'; f, b = at['foot' + n], at['ball' + n]; d = unit((b - f) * (1, 1, 0)); side = np.cross((0, 0, 1), d); L = float((b - f) @ d); m = 40; a = np.linspace(0, 2 * math.pi, m, endpoint=False)
    F = soft([(-.066, .010, .030), (-.062, .026, .058), (-.045, .036, .098), (-.010, .040, .120), (.030, .042, .112), (.070, .045, .084), (L, .050, .064), (L + .030, .047, .052), (L + .058, .035, .042), (L + .074, .012, .030)], 60); G = []
    for q, w, h in F:
        e = .80; x, z = np.cos(a), np.sin(a); x, z = np.sign(x) * np.abs(x) ** e, np.sign(z) * np.abs(z) ** e; lo, hi = .010, h; c = f * (1, 1, 0) + d * q; G.append(c + side * (x * w)[:, None] + np.array((0, 0, 1)) * (np.maximum((lo + hi) / 2 + z * (hi - lo) / 2, lo))[:, None])
    def look(c): put(c, '15120f', step(.030, .027, c.P[..., 2])); put(c, LEATHER[0], line(c.P[..., 2] - .031, .0022) * .5); q = (c.P - f) @ d; put(c, LEATHER[3], line(q - L + .012 + .25 * (c.P[..., 2] - .06), .0018)); put(c, LEATHER[0], step(L + .03, L + .05, q) * step(.03, .045, c.P[..., 2]) * step(-.1, .1, c.lit) * .35)
    piece('boot' + n, G, LEATHER, leg_of(n), True, paint=look, centre=(f + b) / 2 * (1, 1, 0) + (0, 0, .04)); mid = lambda z: lerp(f, at['calf' + n], (z - f[2]) / (at['calf' + n][2] - f[2]))
    S = soft([(.075, .043, .052), (.11, .043, .050), (.16, .045, .049), (.22, .052, .057), (.28, .059, .065), (.335, .063, .069)]); zs = np.linspace(.075, .335, 44); G = []
    for z in zs: c = mid(z); hw, hd = np.interp(z, S[:, 0], S[:, 1]), np.interp(z, S[:, 0], S[:, 2]); x, y = oval(a, hw, -hd, hd, .95); G.append(np.stack([c[0] + x, c[1] + .008 + y, np.full(m, z)], -1))
    G = np.array(G); z = G[..., 2]; G = G + unit((G - G.mean(1, keepdims=True)) * (1, 1, 0)) * (ridge(z / .030 + .5 * np.sin(2 * a[None] + s)) * .0045 * step(.24, .15, z))[..., None]
    def shaft(c): d_ = (1 - c.v) * c.tall; top = np.minimum(c.v, 1 - c.v) * c.tall; put(c, LEATHER[0], line(top - .012, .003) * .45); put(c, LEATHER[3], line(top - .016, .0014))
    piece('shaft' + n, G, LEATHER, leg_of(n), True, thick=.005, inside=DARK, paint=shaft); BT = tree('boot' + n, 'shaft' + n); rows = np.linspace(.105, .305, 8); P = []
    for z in rows:
        r = []
        for g in (-1, 0, 1):
            c = mid(z) + np.array((0, .008, 0)); fr = unit(d * 1.0 + side * g * .34); h = BT.ray_cast(V(c + fr * .3), V(-fr), .4); r.append((np.array(h[0]) if h[0] else c + fr * .05) + fr * .0030)
        P.append(r)
    for i in range(len(P) - 1):
        for k, (g, q) in enumerate(((0, 2), (2, 0))): cord(f'lace{i}{k}{n}', curve([P[i][g], (P[i][1] + P[i + 1][1]) / 2 + d * (.002 + .0015 * k), P[i + 1][q]], 9), .0026, TAN, leg_of(n))
def cord(name, L, r, tones, w, m=7):
    L = np.asarray(L, float); t = unit(np.gradient(L, axis=0)); u = unit(np.cross(t, (.3, 1, .2))); v = np.cross(t, u); a = np.arange(m) * 2 * math.pi / m; R = np.full(len(L), r); R[[0, -1]] = r * .3
    return piece(name, L[:, None] + (np.cos(a)[None, :, None] * u[:, None] + np.sin(a)[None, :, None] * v[:, None]) * R[:, None, None], tones, w, True, dense=.7)
boot(1); boot(-1)
# pale rags round his right shin, laid in turns, with torn ends
def rags():
    n = '_r'; K, F, H = at['calf_r'], at['foot_r'], at['thigh_r']; LT = tree('trousers_r', 'shaft_r'); m = 56; a = np.arange(m) * 2 * math.pi / m; zs = np.linspace(.235, .600, 100); G = []
    for z in zs:
        c = (lerp(K, H, (z - K[2]) / (H[2] - K[2])) if z > K[2] else lerp(F, K, (z - F[2]) / (K[2] - F[2]))) + (0, .008, 0); row = []
        for k in a: d = np.array((math.sin(k), -math.cos(k), 0)); h = LT.ray_cast(V(c + d * .25), V(-d), .25); row.append(.25 - h[3] if h[0] else .06)
        row = np.array(row); [row.__setitem__(slice(None), np.maximum(row, (np.roll(row, 1) + np.roll(row, -1)) / 2)) for _ in range(6)]; G.append(c + np.stack([np.sin(a), -np.cos(a), a * 0], -1) * (row + .004)[:, None])
    G = np.array(G); s = G[..., 2] / .046 + a[None] / (2 * math.pi) + .22 * np.sin(2 * a[None] + 1) + .5 * noise(G, .09, 41); f = (s % 1); turn = f ** .8 * (1 - step(.90, 1., f)); G = G + unit((G - G.mean(1, keepdims=True)) * (1, 1, 0)) * (turn * .0090 + .002)[..., None]; G[0, :, 2] += .012 * np.sin(a * 5 + 1); G[-1, :, 2] += .016 * np.sin(a * 4)
    def look(c): s = (c.P[..., 2] / .046 + (np.arctan2(c.P[..., 0] - np.interp(c.P[..., 2], [F[2], K[2], H[2]], [F[0], K[0], H[0]]), -c.P[..., 1]) % (2 * math.pi)) / (2 * math.pi)); strokes(c, CREAM, 8, .55, .035); tatter(c, CREAM, .02)
    piece('rags', G, CREAM, leg_of(n), True, thick=.003, inside=CREAM, paint=look, weave='g'); RT = tree('rags')
    for i, (deg, z, long_, lean, w) in enumerate(((-32, .50, .150, .5, .034), (38, .455, .120, -.4, .030), (-75, .41, .120, .9, .028), (10, .37, .130, .25, .030), (150, .44, .13, -.4, .034), (75, .33, .10, .5, .026), (200, .36, .11, .3, .028), (-10, .56, .10, -.5, .028))):
        k = math.radians(deg); d = np.array((math.sin(k), -math.cos(k), 0)); e = np.array((math.cos(k), math.sin(k), 0)); c = lerp(F, K, (z - F[2]) / (K[2] - F[2])) + (0, .008, 0); h = RT.ray_cast(V(c + d * .3), V(-d), .3); p = np.array(h[0]) if h[0] else c + d * .07; t = np.linspace(0, 1, 14); q = np.linspace(-1, 1, 5)
        G = np.array([[p + d * (.003 + .026 * u ** 1.6 + .006 * math.sin(u * 9 + i)) + e * (lean * long_ * u + g * w * .8 * (1 - u) ** .55) - np.array((0, 0, 1)) * long_ * u * .9 for g in q] for u in t]); piece(f'rag{i}', G, CREAM, leg_of(n), thick=.0022, inside=CREAM, out=d, paint=lambda c: tatter(c, CREAM, .05), weave='g')
rags()

# ---- arms. t runs along the arm in metres from the shoulder
def arm_line(s):
    n = '_l' if s > 0 else '_r'; a, b, c = (at[k + n] for k in ('upperarm', 'lowerarm', 'hand')); l1, l2 = np.linalg.norm(b - a), np.linalg.norm(c - b); up = lambda t: np.stack([np.interp(t, [-.1, 0, l1, l1 + l2, l1 + l2 + .1], [q[i] for q in (a - unit(b - a) * .1, a, b, c, c + unit(c - b) * .1)]) for i in range(3)], -1); U = unit(c - a); X = unit(np.cross(U, (0, 1., 0))) * s; X = X if X[2] > 0 else -X; return up, X, np.cross(U, X), l1, l2
def limb(name, s, T, folds, tones, n=80, m=60, thick=0., inside=None, paint=None, weave=None, drop=None):
    mid, X, Y_, l1, l2 = arm_line(s); S = soft(T, 100); T = np.array(T); ts = np.linspace(T[0, 0], T[-1, 0], n); a = np.arange(m) * 2 * math.pi / m; r = np.interp(ts, S[:, 0], S[:, 1]); C = mid(ts); G = C[:, None] + (X * np.cos(a)[:, None] + Y_ * np.sin(a)[:, None])[None] * r[:, None, None]
    if drop is not None: G = G + np.array((0, 0, -1.)) * (drop(ts)[:, None] * step(.2, -1, np.cos(a))[None])[..., None]      # loose cloth hangs below the arm
    G = G + unit(G - C[:, None]) * folds(ts[:, None], a[None], G)[..., None]; return piece(name, G, tones, arm_of('_l' if s > 0 else '_r'), True, thick, inside, paint, weave)
def left_folds(t, a, G): return ridge(t / .052 + .9 * np.sin(a + .6) + .5 * np.sin(2 * a) + 1.1 * noise(G, .10, 51)) * .015 * step(-.05, .05, t) * (.55 + .7 * noise(G, .08, 52)) - .006
limb('sleeve_l', 1, [(-.070, .050), (-.03, .072), (.03, .080), (.09, .084), (.15, .090), (.20, .092), (.245, .084), (.272, .066), (.282, .058)], left_folds, CREAM, 96, 72, .004, TAN, lambda c: (strokes(c, CREAM, 74, .5, .06), hem(c, CREAM, .008, (0, 1))), 'g', drop=lambda t: .022 * np.exp(-((t - .20) / .06) ** 2))
def wrapped(pitch, high, seed, hold=1.):
    def f(t, a, G): s = t / pitch - a / (2 * math.pi) + .18 * np.sin(2 * a + seed) + .5 * noise(G, .07, seed); q = s % 1; return (q ** .7 * (1 - step(.88, 1., q))) * high * hold
    return f
limb('wrap_l', 1, [(.215, .064), (.27, .064), (.32, .059), (.38, .050), (.43, .042), (.475, .035), (.488, .034)], wrapped(.040, .0100, 61), WRAP, 120, 48, .003, DARK, lambda c: strokes(c, WRAP, 5, .5, .03), 'b')
limb('sleeve_r', -1, [(-.070, .050), (-.03, .066), (.03, .070), (.10, .066), (.17, .066), (.23, .068), (.27, .060), (.30, .052)], lambda t, a, G: ridge(t / .048 + .8 * np.sin(a) + noise(G, .09, 71)) * .011 * step(-.05, .04, t) - .003, ('9a7a5a', '6b5342', '41392e', '1f2a23'), 80, 60, .004, DARK, lambda c: (strokes(c, WRAP, 70, .4, .05), put(c, '24382e', step(.42, .60, noise(c.P, .11, 17) - .2 * c.lit) * .75)), 'r')
limb('wrap_r', -1, [(.255, .060), (.30, .056), (.36, .051), (.42, .043), (.475, .036), (.492, .035)], wrapped(.036, .0070, 81), DARK, 90, 48, .003, DARK, lambda c: strokes(c, DARK, 5, .5, .03), 'b')
def bindings():      # cords wound round the right arm
    AT = tree('sleeve_r', 'wrap_r'); mid, X, Y_, l1, l2 = arm_line(-1)
    for i, (t0, t1, turns, ph) in enumerate(((.045, .245, 2.4, .3), (.055, .235, -2.2, 1.8), (.27, .455, 3.2, .8), (.28, .45, -2.6, 2.4))):
        L = []
        for u in np.linspace(0, 1, 74):
            t = t0 + (t1 - t0) * u; a = ph + turns * 2 * math.pi * u; c = mid(np.array([t]))[0]; d = X * math.cos(a) + Y_ * math.sin(a); h = AT.ray_cast(V(c + d * .16), V(-d), .16); L.append((np.array(h[0]) if h[0] else c + d * .06) + d * .0016)
        L = np.array(L); L[1:-1] = (L[:-2] + L[1:-1] * 2 + L[2:]) / 4; cord(f'binding{i}', L, .0030, DARK, arm_of('_r'), 6)
bindings()

# ---- cowl: one great drape from the neck to the middle of his chest
def under_neck(): G = tube(soft([(1.46, .080, -.052, .104), (1.52, .077, -.058, .102), (1.57, .082, -.082, .104), (1.615, .084, -.094, .108), (1.66, .080, -.070, .110)]), np.linspace(1.46, 1.655, 46), A[::2]); a = A[::2][None]; G = G + normals(G, True) * (ridge(G[..., 2] / .036 + .4 * np.sin(a + .5)) * .005)[..., None]; k = G[..., 2] > 1.615; G = G[:40]; piece('neck_wrap', G, DARK, lambda p: (lambda h: {'Head': h, 'neck_01': (1 - h) * step(1.47, 1.52, p[..., 2]), 'spine_03': (1 - h) * step(1.52, 1.47, p[..., 2])})(step(1.545, 1.595, p[..., 2])), True, paint=lambda c: strokes(c, DARK, 5, .4, .04), weave='r')
under_neck()
def cowl():
    m, n = 168, 96; a = np.arange(m) * 2 * math.pi / m; c, s = np.cos(a), np.sin(a); fr = np.maximum(c, 0) ** 1.3; bk = np.maximum(-c, 0)
    x0, y0 = oval(a, .098, -.092, .116); P0 = np.stack([x0, y0, 1.556 - .030 * fr + .014 * bk], -1); x2, y2 = oval(a, .196, -.158, .172, .95); wob = .012 * np.sin(3 * a + .8) + .008 * np.sin(7 * a); P2 = np.stack([x2 + .012 * fr, y2, 1.462 - .148 * fr - .085 * bk + wob], -1); P1 = np.stack([x2 * .80, y2 * .84, 1.548 - .046 * fr + a * 0], -1)
    t = np.linspace(0, 1, n)[:, None, None]; G = P0 * (1 - t) ** 2 + P1 * 2 * t * (1 - t) + P2 * t ** 2; G = lay_over(G, tree('tunic', 'sleeve_l', 'sleeve_r'), (0, .02, 1.36), .010); t = t[..., 0]; w = 3.35; lop = .33 * np.sin(a - .55)[None] * step(0, .3, t) + .22 * np.sin(2 * a + .4)[None]; f = ridge(t * w + lop, .55); h = (.010 + .022 * step(0, .55, t)) * (.62 + .38 * fr[None] + .25 * bk[None]) * step(1.0, .93, t) * step(-.02, .06, t); G = G + normals(G, True) * ((f - .15) * h * (1 if (normals(G, True)[40, 0] @ (0, -1, 0)) > 0 else -1))[..., None]; G = cross_folds(G, True, .007, .055, 91)
    def look(c): strokes(c, SAND, 6, .6, .07); q = c.v; put(c, TAN[1], step(.62, .30, q + .3 * (noise(c.P, .09, 3) - .5)) * step(.3, .1, c.lit) * .7); put(c, CREAM[1], step(.55, .70, q + .3 * (noise(c.P, .10, 33) - .5)) * step(.0, .08, c.lit) * .7); put(c, '4a4436', step(-.22, -.34, c.lit) * .8); hem(c, SAND, .009)
    piece('cowl', G, SAND, w_cowl, True, .005, TAN, look, 'g', centre=(0, .02, 1.33)); CT = tree('cowl')
    # the loose end that lies across it, from his left shoulder to the middle
    L = curve([(.150, .020, 1.530), (.122, -.070, 1.510), (.075, -.125, 1.470), (.020, -.155, 1.420), (-.040, -.165, 1.375)], 40); G = np.zeros((40, 11, 3))
    for i, p in enumerate(L):
        d = unit(p - np.array((0, .03, 1.40))); up = unit(np.cross(unit(np.gradient(L, axis=0)[i]), d)); wd = .074 * (1 - (i / 39) ** 3 * .75) + .004
        for j, g in enumerate(np.linspace(-1, 1, 11)): q = p + up * g * wd * .5; e = unit(q - np.array((0, .03, 1.38))); h = CT.ray_cast(V(q + e * .12), V(-e), .30); G[i, j] = (np.array(h[0]) if h[0] else q) + e * (.006 + .006 * abs(math.sin(j * .95 + i * .05)))
    for _ in range(4): G[1:-1] = (G[:-2] + G[1:-1] * 2 + G[2:]) / 4
    piece('cowl_end', G, VEIL, w_cowl, thick=.004, inside=TAN, out=(.3, -1, .3), paint=lambda c: (strokes(c, VEIL, 84, .5, .05), tatter(c, VEIL, .02)), weave='g')
cowl()

# ---- head: veil, wrapped helmet, flaps and spike
def veil():
    a = np.radians(np.linspace(-112, 112, 65)); rows = np.linspace(0, 1, 34); G = np.zeros((34, 65, 3)); c = np.cos(a); side = np.abs(np.sin(a))
    for i, t in enumerate(rows): top = 1.6475 + .005 * np.exp(-(a / .34) ** 2) - .012 * side ** 2; z = lerp(top, 1.534 + .072 * side ** 2, t); r = np.interp(t, [0, .15, .35, .6, .78, .9, 1], [.975, 1.04, 1.085, 1.06, .97, .88, .74]); x, y = oval(a, (.090 * (.45 + .55 * r)), -.119 * r + .010 * (1 - r), .10, .90); G[i] = np.stack([x, y, z], -1)
    f = ridge(G[..., 0] / .058 + G[..., 2] / .060 + .30, .7) * .0038 + ridge(-G[..., 0] / .075 + G[..., 2] / .05, .8) * .0022; N = normals(G, False); N = N if N[15, 32] @ (0, -1, 0) > 0 else -N; G = G + N * (f * step(0, .12, rows)[:, None])[..., None]
    piece('veil', G, VEIL, fixed(Head=1), thick=.003, inside=TAN, out=(0, -1, 0), paint=lambda c: (strokes(c, VEIL, 60, .55, .05), put(c, VEIL[2], step(.62, .95, c.v) * .6), hem(c, VEIL, .006, (0,))), weave='g')
veil()
RIM = lambda a: 1.682 + .010 * np.cos(a) - .004 * np.cos(3 * a)      # the helmet's lower edge
def coif():      # what fills the helmet: a hood round face and neck, and a lining from its rim to his forehead
    T = np.array([(1.535, .083, -.066, .108), (1.565, .086, -.084, .108), (1.60, .089, -.096, .114), (1.64, .091, -.100, .124), (1.672, .094, -.108, .131), (1.70, .095, -.112, .131)]); a = np.radians(np.linspace(37, 323, 110)); zs = np.linspace(1.535, 1.70, 60)
    G = tube(T, zs, a); N = unit((G - (0, .01, 0)) * (1, 1, 0)); f = ridge(G[..., 2] / .030 + .9 * np.cos(a)[None] + noise(G, .06, 15), .7) * .0045 * step(1.70, 1.67, G[..., 2]); G = G + N * f[..., None]
    w = lambda p: (lambda h: {'Head': h, 'neck_01': 1 - h})(step(1.55, 1.60, p[..., 2]))
    piece('coif', G[:32], DARK, w, thick=.004, inside=DARK, centre=(0, .01, 1.62), paint=lambda c: (strokes(c, DARK, 6, .45, .04), put(c, GLOOM[1], step(1.59, 1.615, c.P[..., 2]))), weave='r'); piece('hood', G[29:], GLOOM, w, thick=.004, inside=GLOOM, centre=(0, .01, 1.62), mat='Gloom')      # nothing in the opening shows but his eyes
    a = np.arange(120) * 2 * math.pi / 120; G = [np.stack([*oval(a, lerp(.101, .050, t), lerp(-.122, -.070, t), lerp(.138, .080, t), .93), RIM(a) + .003 + .030 * t ** .6], -1) for t in np.linspace(0, 1, 14)]
    piece('lining', G, GLOOM, fixed(Head=1), True, out=(0, 0, -1), mat='Gloom')
def helmet():
    m = 120; a = np.arange(m) * 2 * math.pi / m; n = 54; ph = np.linspace(0, 1, n) ** .92 * math.pi / 2; G = np.zeros((n, m, 3)); z0 = RIM(a)
    for i, p in enumerate(ph): r = math.cos(p) ** .78; x, y = oval(a, .101 * r, -.121 * r + .008 * (1 - r), .138 * r + .008 * (1 - r), .93); G[i] = np.stack([x, y, z0 + (1.822 - z0) * math.sin(p) ** 1.02], -1)
    s = G[..., 2] / .040 + G[..., 1] / .115 + .16 * np.abs(np.sin(a))[None] * 2; keel = np.exp(-(G[..., 0] / .016) ** 2) * .005; f = ridge(s, .6) * .0085 * step(1.0, .82, np.linspace(0, 1, n))[:, None]; out = unit(G - np.array((0, .01, 1.70))); G = G + out * (f + keel)[..., None]; G[-1] = G[-1].mean(0)
    piece('helmet', G, SAND, fixed(Head=1), True, paint=lambda c: (strokes(c, SAND, 14, .55, .05), put(c, TAN[1], step(.45, .75, noise(c.P, .06, 12) - .3 * c.lit) * .65)), weave='g', centre=(0, .01, 1.70))
    # the brow: a thick folded band, higher and jutting over the eyes
    rows = np.linspace(0, 1, 16); G = np.zeros((16, m, 3)); fr = np.maximum(np.cos(a), 0) ** 2
    for i, t in enumerate(rows): w = math.sin(math.pi * t) ** .6; x, y = oval(a, .101 + .011 * w, -.121 - .013 * w - .010 * (1 - t) * (t < .99), .138 + .009 * w, .93); G[i] = np.stack([x, y - .006 * fr * (1 - t), RIM(a) - .006 + .046 * t + .010 * t * np.sin(a * 1.0 + .6)], -1)
    G = G + unit((G - G.mean(1, keepdims=True)) * (1, 1, 0)) * (ridge(rows[:, None] * 2.2 + .35 * np.sin(a)[None], .6) * .004)[..., None]; piece('brow', G, SAND, fixed(Head=1), True, .004, GLOOM, lambda c: (strokes(c, SAND, 4, .5, .04), put(c, CREAM[0], step(.52, .6, noise(c.P, .06, 14)) * step(0, -.05, c.P[..., 1]) * .8), hem(c, SAND, .006, (0, 1), False)), 'g')
    def flap(name, a0, a1, z0, hem_, r0, r1, seed, tones, weights=w_flap):
        deg = np.linspace(a0, a1, 110); r = np.radians(deg); H = np.interp(deg, [q[0] for q in hem_], [q[1] for q in hem_]); wide = np.interp(deg, [q[0] for q in hem_], [q[2] for q in hem_]); t = np.linspace(0, 1, 40)[:, None]; z = z0 + (H - z0) * t; g = lerp(1., wide, t ** 1.25); x, y = oval(r[None], r0 * g, -r0 * 1.16 * g + .008, r0 * 1.36 * g + .004, .95); G = np.stack([x, y, z], -1); p = ridge(deg[None] / 38 + .6 * np.sin(deg / 31 + seed)[None], .8) * .011 * t; G = G + unit((G - (0, .02, 0)) * (1, 1, 0)) * p[..., None]
        piece(name, G, tones, weights, thick=.0035, inside=TAN, centre=(0, .02, 1.65), paint=lambda c: (strokes(c, tones, 84, .5, .045), hem(c, tones, .006)), weave='g')
    flap('flap_long', 58, 302, 1.735, [(58, 1.630, 1.10), (76, 1.572, 1.74), (92, 1.625, 1.42), (112, 1.570, 1.40), (134, 1.572, 1.20), (152, 1.528, 1.26), (180, 1.556, 1.12), (208, 1.528, 1.26), (228, 1.575, 1.20), (250, 1.570, 1.42), (268, 1.632, 1.46), (285, 1.562, 1.90), (302, 1.630, 1.10)], .100, 0, 1, SAND)
    flap('flap_short', 46, 314, 1.755, [(46, 1.706, 1.08), (66, 1.668, 1.50), (86, 1.704, 1.20), (112, 1.664, 1.34), (142, 1.700, 1.10), (180, 1.668, 1.20), (218, 1.700, 1.10), (248, 1.664, 1.34), (274, 1.704, 1.20), (294, 1.664, 1.56), (314, 1.706, 1.08)], .100, 0, 2, SAND, fixed(Head=1))
    a = np.arange(14) * 2 * math.pi / 14; prof = [(1.814, .001), (1.816, .017), (1.825, .018), (1.831, .012), (1.835, .0075), (1.841, .0085), (1.846, .006), (1.880, .0035), (1.905, .0006)]; piece('spike', [np.stack([np.cos(a) * r, .010 + np.sin(a) * r, np.full(14, z)], -1) for z, r in prof], SILVER, fixed(Head=1), True, mat='Metal', centre=(0, .010, 1.85))
coif(); helmet()

# ---- pauldrons
def disc(n=34, m=96): r = np.linspace(0, 1, n) ** .9; a = np.arange(m) * 2 * math.pi / m; return r[:, None] * np.cos(a)[None], r[:, None] * np.sin(a)[None], np.broadcast_to(r[:, None], (n, m)), np.broadcast_to(a, (n, m))
def carved():      # his left: a mask cut from bone, with sunken eyes, a hole at the cheek and a lip that curls out
    p, q, r, a = disc(64, 160); C = np.array((.246, .008, 1.462)); L = unit(np.array((.90, -.12, -.34))); N_ = np.array((.20, -.80, .56)); N_ = unit(N_ - L * (N_ @ L)); W_ = np.cross(N_, L); W_ = W_ if W_[1] < 0 else -W_      # W_ points ahead
    far = np.where(p > 0, .128 + .012 * np.cos(3 * a), .104); l = p * far; w = q * (.100 - .020 * step(.3, 1, p)); h = .092 * np.sqrt(np.maximum(0, 1 - r ** 2.3)) - .055 * step(.55, 1, r) * r
    dent = lambda l0, w0, rl, rw, deep: -deep * step(1.12, .55, np.hypot((l - l0) / rl, (w - w0) / rw)) + deep * .42 * np.exp(-((np.hypot((l - l0) / rl, (w - w0) / rw) - 1.28) / .22) ** 2)
    h = h + dent(-.026, .042, .030, .024, .024) + dent(.042, .036, .023, .021, .021) + dent(-.026, -.042, .030, .024, .024) + dent(.042, -.036, .023, .021, .021) + dent(.062, .066, .013, .013, .014) + .010 * np.exp(-(w / .011) ** 2) * step(-.09, -.02, l) * step(.09, .05, l)      # sockets, cheek hole and the ridge of a nose
    lip = step(.090, .128, l); h = h + lip * .034 - .012 * np.exp(-((l - .090) / .008) ** 2); G = C + (L * (l + lip * .026)[..., None] + W_ * w[..., None] + N_ * h[..., None]) * 1.2
    def look(c):
        d = (c.P - C) / 1.2; l, w = d @ L, d @ W_; w2 = np.abs(w); socket = np.maximum(step(1.05, .85, np.hypot((l + .026) / .030, (w2 - .042) / .024)), step(1.05, .85, np.hypot((l - .042) / .023, (w2 - .036) / .021))); strokes(c, BONE, 30, .55, .05); put(c, BONE[0], step(.02, .12, c.lit) * step(.35, .6, noise(c.P, .04, 8)) * .6); put(c, BONE[2], socket * .95); put(c, BONE[3], socket * step(.52, .42, noise(c.P, .03, 9) + .3 * c.lit) * .9); put(c, '1d120b', step(1.0, .8, np.hypot((l - .062) / .012, (w - .066) / .012))); put(c, BONE[3], line(l - .090, .004) * .8)
        for k in range(5): put(c, BONE[3], line(w2 - .012 - k * .017 + .02 * (l - .1), .0014) * step(.094, .100, l) * .7)      # teeth of the lip
        put(c, BONE[3], step(.62, .66, noise(c.P * (1, 1, .4), .016, 13)) * step(.12, -.05, c.lit) * .35)
    piece('pauldron_l', G, BONE, fixed(upperarm_l=.38, clavicle_l=.62), True, .009, DARK, look, centre=C - N_ * .05)
def plate():      # his right: a stiff hide plate, dark olive, with a torn outer edge
    C = np.array((-.215, .008, 1.520)); L = unit(np.array((-.88, -.06, -.36))); N_ = np.array((-.36, -.22, .90)); N_ = unit(N_ - L * (N_ @ L)); W_ = np.cross(N_, L); W_ = W_ if W_[1] < 0 else -W_
    def one(name, l0, l1, wide, up, seed, tones):
        n, m = 54, 60; w = np.linspace(-1, 1, m); G = np.zeros((n, m, 3)); torn = l1 + .022 * np.sin(w * 4.6 + seed) + .010 * np.sin(w * 11 + seed * 2) - .012 * np.abs(w) ** 3
        for i, t in enumerate(np.linspace(0, 1, n)): l = l0 + (torn - l0) * t; half = wide * (.62 + .46 * t ** .8); G[i] = C + L * l[:, None] + W_ * (w * half * (1 - .16 * w ** 2))[:, None] + N_ * (up - .070 * np.abs(w) ** 2.4 - .040 * step(.5, 1, t) * t ** 2 + .010 * np.sin(math.pi * t) + .005 * np.sin(t * 9 + w * 4 + seed) * t)[:, None]
        def look(c): strokes(c, tones, 70, .55, .05); d = (1 - c.v) * c.tall; put(c, tones[0], (d < .006) * .5); put(c, tones[3], line(np.minimum(np.minimum(c.u, 1 - c.u) * c.wide, c.v * c.tall) - .012, .0016) * .8); put(c, tones[2], step(.05, .0, d + .03 * (noise(c.P, .02, 4) - .5)) * .6)
        piece(name, G, tones, fixed(upperarm_r=.38, clavicle_r=.62), thick=.007, inside=DARK, out=N_, paint=look)
    one('pauldron_r_low', -.050, .185, .122, .004, 2.2, ('6d7650', '465339', '2f3d2e', '1b2620')); one('pauldron_r', -.100, .150, .114, .024, .6, OLIVE)
carved(); plate()
def strap(name, pts, width, tones, w, thick=.0045, under=('tunic', 'sleeve_l', 'sleeve_r'), gap=.002, middle=(0, .02, None), n=60, weave=None, paint=None):      # leather pulled over what lies under it
    t = tree(*under); L = curve(pts, n); T_ = unit(np.gradient(L, axis=0)); G = np.zeros((n, 5, 3))
    for i, p in enumerate(L):
        c = np.array((middle[0], middle[1], p[2] if middle[2] is None else middle[2])); d = unit(p - c); s = unit(np.cross(T_[i], d))
        for j, g in enumerate(np.linspace(-1, 1, 5)): q = p + s * g * width; h = t.ray_cast(V(q + d * .10), V(-d), .22); G[i, j] = (np.array(h[0]) if h[0] else q) + d * (gap + thick)
    for _ in range(5): G[1:-1] = (G[:-2] + G[1:-1] + G[2:]) / 3; G = np.stack([G[:, 0], *((G[:, k - 1] + G[:, k] * 2 + G[:, k + 1]) / 4 for k in (1, 2, 3)), G[:, 4]], 1)
    mid = np.array((middle[0], middle[1], L[:, 2].mean())); return piece(name, G, tones, w, thick=thick, inside=tones, centre=mid, weave=weave, paint=paint or (lambda c: (put(c, tones[0], line(np.minimum(c.u, 1 - c.u) * c.wide - .003, .0011) * (np.sin(c.v * c.tall * 900) > -.2) * .6), put(c, tones[0], (np.minimum(c.u, 1 - c.u) * c.wide < .0012) * .5))))
for s, n in ((1, 'l'), (-1, 'r')): strap('harness_' + n, [(s * .118, -.115, 1.36), (s * .135, -.130, 1.27), (s * .150, -.085, 1.185), (s * .158, .02, 1.16), (s * .140, .110, 1.20), (s * .110, .135, 1.31), (s * .100, .125, 1.39)], .011, LEATHER, spine)

# ---- belt, buckle, skirt and the two long tails
def belt():
    z = np.linspace(1.028, 1.128, 34); G = tube(TORSO, z, A, .014); a = A[None]; G[..., 2] += .012 * np.sin(a - .3); G = G + normals(G, True) * ((1 if normals(G, True)[10, 0] @ (0, -1, 0) > 0 else -1) * ridge(np.linspace(0, 1, 34)[:, None] * 3 + .35 * np.sin(a + 1) + .2 * np.sin(3 * a), .6) * .007)[..., None]
    piece('belt', G, DARK, spine, True, .006, DARK, lambda c: strokes(c, DARK, 4, .5, .04), 'b'); L = [(math.sin(k) * .20, .008 - math.cos(k) * .18, 1.072 + .014 * math.sin(k - .3)) for k in np.radians(np.linspace(0, 360, 25))]; strap('belt_strap', L, .0165, LEATHER, spine, .005, ('belt',), n=140)
    p, q, r, a = disc(40, 96); C = np.array((0, -.1505, 1.068)); R = .030; turn = (a / (2 * math.pi) + r * 1.9) % 1; swirl = np.exp(-((turn - .5) / .17) ** 2) * step(.12, .22, r) * step(.80, .72, r); h = .0035 + .0045 * step(.80, .86, r) * step(1.0, .95, r) + .0036 * swirl + .004 * step(.13, .08, r) - .006 * step(.97, 1, r); G = C + np.stack([p * R, -h, q * R], -1)
    def look(c): d = (c.P - C) / R; r = np.hypot(d[..., 0], d[..., 2]); k = np.arctan2(d[..., 2], d[..., 0]); turn = (k / (2 * math.pi) + r * 1.9) % 1; put(c, SILVER[3], step(.20, .32, np.abs(turn - .5)) * step(.10, .16, r) * step(.84, .78, r) * .85); put(c, SILVER[2], line(r - .82, .05) * .8); put(c, SILVER[0], line(r - .90, .06) * .6)
    piece('buckle', G, SILVER, spine, True, mat='Metal', centre=C + (0, .03, 0), paint=look, dense=3.)
belt()
def pleats(a, z, seed): b = a + 7 * np.sin(np.radians(a * 3 + seed * 50)) + 4 * np.sin(np.radians(a * 7 + 20)); deep = np.clip((1.09 - z) / .55, 0, 1.15); return ridge(b / 27., .72) * (.006 + .036 * deep) - .014 * deep
def skirt(name, a0, a1, ends, more, m, n, seed, tones, lining, look):
    deg = np.linspace(a0, a1, m); H = np.interp(deg, [q[0] for q in ends], [q[1] for q in ends]); H = (np.convolve(np.pad(H, 2, 'edge'), [.1, .2, .4, .2, .1], 'valid')); t = np.linspace(0, 1, n)[:, None]; z = 1.098 + (H[None] - 1.098) * t; G = skirt_at(deg[None], z, more); out = unit((G - (0, .02, 0)) * (1, 1, 0)); G = G + out * pleats(deg[None], z, seed)[..., None]; G = G + out * (.006 * (noise(G, .13, 100 + seed) - .5) * t * 3)[..., None]; piece(name, G, tones, w_skirt, thick=.0045, inside=lining, centre=(0, .02, .7), paint=look, weave='g')
def cream_look(c): strokes(c, CREAM, 86, .55, .085); put(c, CREAM[2], step(-.02, -.10, c.lit) * .55); n_ = noise(np.stack([c.u * c.wide, c.v * .035, c.u * 0], -1), .024, 44) + .28 * np.exp(-((c.P[..., 0] - .10) / .09) ** 2) * (c.P[..., 1] < 0) - .32 * c.v; put(c, TAN[2], step(.60, .64, n_) * .85); put(c, TAN[3], step(.72, .76, n_) * .7); put(c, TAN[1], step(.24, .02, c.v + .12 * (noise(c.P * (1, 1, .3), .05, 6) - .5)) * .75); hem(c, CREAM, .011)
skirt('skirt_back', 58, 302, HEM_BACK, .000, 260, 84, 2, CREAM, GREEN, cream_look); skirt('skirt_front', -82, 76, HEM_FRONT, .010, 180, 66, 1, CREAM, GREEN, cream_look)
def tails():
    for k, w0 in (('upper', .054), ('lower', .062)):
        L = curve(TAILS[k], 84); T_ = unit(np.gradient(L, axis=0)); G = np.zeros((84, 9, 3)); s = np.linspace(0, 1, 84); up = np.array((0, 0, 1.))
        for i in range(84):
            out = unit(L[i] * (1, 1, 0) - (0, .02, 0)); side = unit(np.cross(T_[i], out)); tw = .5 * math.sin(s[i] * 5 + (k == 'lower')); side = unit(side * math.cos(tw) + np.cross(T_[i], side) * math.sin(tw)); w = w0 * (.62 + .5 * s[i]) * (1 if s[i] < .95 else 1 - (s[i] - .95) * 7); nn = np.cross(side, T_[i])
            for j, g in enumerate(np.linspace(-1, 1, 9)): G[i, j] = L[i] + side * g * w * .5 + nn * .0035 * math.cos(g * 5) + T_[i] * (.018 * g if s[i] > .97 else 0)
        piece('tail_' + k, G, DARK, w_rope(k), thick=.0032, inside=DARK, out=(0, -1, .2), paint=lambda c: (strokes(c, ('4c7a62', '2b4b3d', '1b332a', '0f1f1a'), 86, .55, .035), put(c, '6f8a76', step(.72, 1, c.v) * .55), hem(c, DARK, .006, (1,))), weave='b')
    G = []; a = np.arange(28) * 2 * math.pi / 28      # the knot both hang from
    for i, t in enumerate(np.linspace(0, math.pi, 18)): G.append(np.stack([-.040 + .024 * np.sin(t) * np.cos(a) * 1.0, -.146 - .014 * np.sin(t) * np.maximum(np.sin(a), -.4), 1.066 + .024 * math.cos(t) + a * 0], -1))
    piece('knot', G, DARK, spine, True, weave='b')
tails()

# ---- hands: the ones of the shared base figure, bent to his skeleton
def hands():
    j = json.load(open(GAME + '/assets/quaternius/Superhero_Male_FullBody.gltf'), parse_float=lambda x: int(float(x)) if float(x).is_integer() else float(x)); B = open(GAME + '/assets/quaternius/Superhero_Male_FullBody.bin', 'rb').read(); KIND = {5121: 'u1', 5123: '<u2', 5125: '<u4', 5126: '<f4'}; WIDE = dict(SCALAR=1, VEC2=2, VEC3=3, VEC4=4, MAT4=16)
    def get(i):
        a = j['accessors'][i]; k = WIDE[a['type']]; v = j['bufferViews'][a['bufferView']]; d = np.dtype(KIND[a['componentType']]); st = v.get('byteStride', 0) or d.itemsize * k; o = v.get('byteOffset', 0) + a.get('byteOffset', 0); return np.stack([np.frombuffer(B, d, k, o + st * n) for n in range(a['count'])])
    C = np.array([[1, 0, 0, 0], [0, 0, -1, 0], [0, 1, 0, 0], [0, 0, 0, 1.]]); node = max((n for n in j['nodes'] if 'mesh' in n and 'skin' in n), key=lambda n: j['accessors'][j['meshes'][n['mesh']]['primitives'][0]['attributes']['POSITION']]['count']); sk = j['skins'][node['skin']]; names = [j['nodes'][k]['name'] for k in sk['joints']]; inv = get(sk['inverseBindMatrices']).reshape(-1, 4, 4).transpose(0, 2, 1); p = j['meshes'][node['mesh']]['primitives'][0]; at_ = p['attributes']; P = get(at_['POSITION']).astype(float); J_, W_ = get(at_['JOINTS_0']).astype(int), get(at_['WEIGHTS_0']).astype(float); T = get(p['indices']).reshape(-1, 3).astype(int); W_ = W_ / W_.sum(1, keepdims=True)
    if W_.max() > 2: W_ /= W_.sum(1, keepdims=True)
    for s in ('_l', '_r'):
        ours = np.array([n.endswith(s) and n.split('_')[0] in ('hand', 'index', 'middle', 'ring', 'pinky', 'thumb', 'lowerarm') for n in names]); hand = np.array([n.endswith(s) and n.split('_')[0] in ('hand', 'index', 'middle', 'ring', 'pinky', 'thumb') for n in names]); share = (W_ * hand[J_]).sum(1); keep = share > .35; Pz = np.zeros_like(P); H = np.c_[P, np.ones(len(P))]
        for k in range(J_.shape[1]):
            for b in np.unique(J_[keep, k]):
                n = names[b]; n = n if n in BIND else 'hand' + s; rest = C.T @ BIND[n]; i = keep & (J_[:, k] == b); Pz[i] += W_[i, k][:, None] * (H[i] @ (rest @ inv[b]).T)[:, :3]
        Pb = Pz @ C[:3, :3].T; tri = T[keep[T].all(1)]; used, idx = np.unique(tri, return_inverse=True); q = Pb[used]; _, same, back = np.unique(np.round(q * 1e5).astype(int), axis=0, return_index=True, return_inverse=True); q = q[same]; idx = back.ravel()[idx.ravel()].reshape(-1, 3); w = {}
        for k in range(J_.shape[1]):
            for i, v in enumerate(used[same]):
                n = names[J_[v, k]]; n = n if n in BIND and n.endswith(s) and 'arm' not in n else 'hand' + s; w.setdefault(n, np.zeros(len(q)))[i] += W_[v, k]
        yield s, q, idx, w
HANDS = list(hands())

# ---- light and shade of every garment, then its picture
SOLID = [p for p in PARTS]; ALL = tree('*'); RNG = np.random.default_rng(4); DIRS = unit(RNG.normal(size=(14, 3)))
def shade(p):      # how closed in each point is, and whether it lies on a fold or under one
    G, N = p['G'], p['N']; n, m = G.shape[:2]; ao = np.zeros((n, m)); s_i, s_j = (3 if n > 60 else 2), (3 if m > 60 else 2); near = ALL.ray_cast
    ri, rj = np.unique(np.r_[np.arange(0, n, s_i), n - 1]), np.unique(np.r_[np.arange(0, m, s_j), m - 1])
    for i in ri:
        for j in rj:
            o = V(G[i, j] + N[i, j] * .006); hit = 0
            for d in DIRS: e = unit(d + N[i, j] * 1.15); h = near(o, V(e), .13); hit += (1 - h[3] / .13) if h[0] else 0
            ao[i, j] = 1 - hit / len(DIRS)
    ao = np.array([np.interp(np.arange(m), rj, q) for q in ao[ri][:, rj]]); ao = np.array([np.interp(np.arange(n), ri, q) for q in ao.T]).T; ao = np.pad(ao, 1, 'edge'); ao = (ao[1:-1, 1:-1] * 4 + ao[:-2, 1:-1] + ao[2:, 1:-1] + ao[1:-1, :-2] + ao[1:-1, 2:]) / 8
    b = G.copy(); wide = 7
    for _ in range(wide): q = np.pad(b, ((1, 1), (0, 0), (0, 0)), 'edge'); q = (q[:-2] + q[1:-1] * 2 + q[2:]) / 4; b = (np.roll(q, 1, 1) + q * 2 + np.roll(q, -1, 1)) / 4 if p['closed'] else (lambda k: (k[:, :-2] + k[:, 1:-1] * 2 + k[:, 2:]) / 4)(np.pad(q, ((0, 0), (1, 1), (0, 0)), 'edge'))
    high = ((G - b) * N).sum(-1); high[:3] = high[:3] * 0; high[-3:] = 0
    if not p['closed']: high[:, :3] = 0; high[:, -3:] = 0
    return ao, high
def spread(G, closed):      # how far along and around each row and column lies, in metres
    v = np.r_[0, np.cumsum(np.linalg.norm(np.diff(G, axis=0), axis=-1).mean(1))]; Q = np.concatenate([G, G[:, :1]], 1) if closed else G; d = np.linalg.norm(np.diff(Q, axis=1), axis=-1); u = np.r_[0, np.cumsum(d.mean(0))]; wide = np.percentile(d.sum(1), 85); return u / max(u[-1], 1e-9), v / max(v[-1], 1e-9), max(wide, .004), max(v[-1], .004)
def lay_out(parts, size):      # shelves of rectangles, as large as fits
    for density in np.geomspace(5200, 250, 60):
        x = y = tall = 0; spots = []; ok = True; order = sorted(range(len(parts)), key=lambda i: -parts[i]['h'] * parts[i]['dense'])
        for i in order:
            p = parts[i]; w, h = (max(8, int(q * density * p['dense'])) for q in (p['w'], p['h']))
            if w + 8 > size: ok = False; break
            if x + w + 8 > size: x = 0; y += tall; tall = 0
            spots.append((i, x + 4, y + 4, w, h)); x += w + 8; tall = max(tall, h + 8)
            if y + tall > size: ok = False; break
        if ok: return {i: q for i, *q in spots}, density
def sample(F, vi, uj):      # a grid read between its points
    i = np.clip(vi.astype(int), 0, F.shape[0] - 2); j = np.clip(uj.astype(int), 0, F.shape[1] - 2); f, g = (vi - i), (uj - j)
    if F.ndim == 3: f, g = f[:, None, None], g[None, :, None]
    else: f, g = f[:, None], g[None]
    a = F[i][:, j]; b = F[i][:, j + 1]; c = F[i + 1][:, j]; d = F[i + 1][:, j + 1]; return a * (1 - f) * (1 - g) + b * (1 - f) * g + c * f * (1 - g) + d * f * g
def tone(c, t):      # flat colours with clear edges, never a smooth ramp
    big = noise(c.P, .05, 1) - .5; L = c.lit + .22 * big; c.C[:] = hx(t[1]); put(c, t[2], step(-.10, -.16, L)); put(c, t[3], step(-.46, -.54, L)); put(c, t[0], step(.20, .26, L) * .85)
FAB = 1024 if SAVE else 512
def picture(parts, size, name):
    for p in parts:
        p['ao'], p['high'] = shade(p); p['us'], p['vs'], p['w0'], p['h'] = spread(p['G'], p['closed']); p['w'] = p['w0'] * (2 if p['inside'] else 1) + (.004 if p['inside'] else 0)
    spots, density = lay_out(parts, size); im = np.full((size, size, 3), .3, np.float32); fab = np.zeros((size, size, 3), np.float32); shine = np.full((size, size), .75, np.float32)
    for k, p in enumerate(parts):
        x, y, w, h = spots[k]; two = p['inside'] is not None; wo = (w - 6) // 2 if two else w; p['spot'] = [(x, y, wo, h)] + ([(x + wo + 6, y, wo, h)] if two else []); wrap = lambda F: np.concatenate([F, F[:, :1]], 1) if p['closed'] else F
        for side, (x0, y0, w0, h0) in enumerate(p['spot']):
            u, v = (np.arange(-3, w0 + 3) + .5) / w0, (np.arange(-3, h0 + 3) + .5) / h0; vi, uj = np.interp(v, p['vs'], np.arange(len(p['vs']))), np.interp(u, p['us'], np.arange(len(p['us']))); c = Sheet(); c.P = sample(wrap(p['G']), vi, uj).astype(np.float32); c.N = unit(sample(wrap(p['N']), vi, uj)).astype(np.float32); ao, high = sample(wrap(p['ao']), vi, uj), sample(wrap(p['high']), vi, uj)
            c.u, c.v = np.meshgrid(np.clip(u, 0, 1), np.clip(v, 0, 1)); c.wide, c.tall = p['w0'], p['h']; c.lit = (np.clip(high / .0042, -1.2, 1) * .34 + (ao - .74) * 1.1 + c.N[..., 2] * .14).astype(np.float32); c.C = np.zeros((*c.lit.shape, 3), np.float32)
            if side: c.lit = -.12 - np.clip(high / .0042, -1, 1) * .24 + .24 * (noise(np.stack([c.u * c.wide, c.v * c.tall * .10, c.u * 0], -1), .07, 77) - .5) - .26 * step(.35, .0, c.v); tone(c, p['inside']); put(c, p['inside'][3], step(.16, .0, c.v) * .8); hem(c, p['inside'], .011) if p['name'].startswith('skirt') else None; put(c, p['inside'][0], (noise(c.P * (1, 1, .22), .05, 78) > .66) * .35)
            else: tone(c, p['tones']); p['paint'](c) if p['paint'] else None
            im[y0 - 3:y0 + h0 + 3, x0 - 3:x0 + w0 + 3] = c.C
            if p['weave']: fab[y0 - 3:y0 + h0 + 3, x0 - 3:x0 + w0 + 3, 'rgb'.index(p['weave'])] = 1
    print('LOOK', name, len(parts), 'garments,', round(density), 'dots a metre'); return im, fab, shine
def save(path, a):
    a = np.dstack([a, np.ones(a.shape[:2])]) if a.shape[2] == 3 else a; i = bpy.data.images.new('out', a.shape[1], a.shape[0], alpha=True); i.pixels.foreach_set(np.clip(a, 0, 1).astype(np.float32).ravel()); i.filepath_raw = path; i.file_format = 'PNG'; i.save(); return i
def mesh_of(parts, size, name):
    VV, NN, U1, U2, FF, WW = [], [], [], [], [], []; k = 0
    for p in parts:
        closed = p['closed']; thin = lambda k, most: np.unique(np.r_[np.arange(0, k, 2 if k > most else 1), k - 1]); wrap = lambda F: np.concatenate([F, F[:, :1]], 1) if closed else F; g, nn = wrap(p['G']), wrap(p['N']); ri, ci = thin(g.shape[0], 30), thin(g.shape[1], 40); g, nn = g[ri][:, ci], nn[ri][:, ci]; us, vs = p['us'][ci], p['vs'][ri]; n, m = g.shape[:2]; w = p['weights'](g); w = {b: np.broadcast_to(np.asarray(q, float), (n, m)) for b, q in w.items()}; uv = lambda s: np.stack(np.meshgrid((p['spot'][s][0] + us * p['spot'][s][2]) / size, (p['spot'][s][1] + vs * p['spot'][s][3]) / size), -1); cloth = np.stack(np.meshgrid(us * p['w0'], vs * p['h']), -1)
        def add(pts, nor, uv1, uv2, ww, faces):
            global_k = len(VV) and sum(len(q) for q in VV); VV.append(pts.reshape(-1, 3)); NN.append(nor.reshape(-1, 3)); U1.append(uv1.reshape(-1, 2)); U2.append(uv2.reshape(-1, 2)); WW.append({b: q.reshape(-1) for b, q in ww.items()}); FF.append(np.asarray(faces) + global_k)
        q = lambda n, m: np.array([(i * m + j, i * m + j + 1, (i + 1) * m + j + 1, (i + 1) * m + j) for i in range(n - 1) for j in range(m - 1)]); F = q(n, m); add(g, nn, uv(0), cloth, w, F)
        if p['thick']:
            h = g - nn * p['thick']; add(h, -nn, uv(1) if p['inside'] is not None else uv(0), cloth, w, F[:, ::-1]); edges = [(np.s_[0], -1), (np.s_[-1], 1)]
            def rim(a, b, uv1, uv2, ww, out, flip): r = np.stack([a, b]); o = np.stack([out, out]); f = q(2, len(a)); add(r, o, np.stack([uv1, uv1]), np.stack([uv2, uv2]), {x: np.stack([y, y]) for x, y in ww.items()}, f[:, ::-1] if flip else f)
            for i, s in ((0, -1), (-1, 1)): o = unit(g[i] - g[1 if i == 0 else -2]); rim(g[i], h[i], uv(0)[i], cloth[i], {b: y[i] for b, y in w.items()}, o, i == 0)
            if not closed:
                for j in (0, -1): o = unit(g[:, j] - g[:, 1 if j == 0 else -2]); rim(g[:, j], h[:, j], uv(0)[:, j], cloth[:, j], {b: y[:, j] for b, y in w.items()}, o, j == -1)
    build(name, np.concatenate(VV), np.concatenate(NN), np.concatenate(FF), np.concatenate(U1), np.concatenate(U2), WW)
def build(name, P, N, F, u1, u2, WW, mat=None):
    c = P[F]; g = np.cross(c[:, 1] - c[:, 0], c[:, 2] - c[:, 0]) + np.cross(c[:, 2] - c[:, 0], c[:, -1] - c[:, 0]); bad = (g * N[F].mean(1)).sum(1) < 0; F = np.where(bad[:, None], F[:, ::-1], F); F = F[np.linalg.norm(g, axis=1) > 1e-12]; me = bpy.data.meshes.new(name); me.from_pydata(P.tolist(), [], F.tolist()); o = bpy.data.objects.new(name, me); bpy.context.scene.collection.objects.link(o); L = np.empty(len(me.loops), int); me.loops.foreach_get('vertex_index', L)
    for n, u in (('UVMap', u1), ('Cloth', u2)): me.uv_layers.new(name=n).data.foreach_set('uv', u[L].astype(np.float32).ravel())
    me.polygons.foreach_set('use_smooth', np.ones(len(me.polygons), bool)); me.normals_split_custom_set_from_vertices(N.tolist()); m = bpy.data.materials.new(mat or name); me.materials.append(m); names = sorted({b for w in WW for b in w}); S = np.zeros((len(P), len(names))); k = 0
    for w in WW:
        n = len(next(iter(w.values())))
        for b, q in w.items(): S[k:k + n, names.index(b)] = np.maximum(q, 0)
        k += n
    if len(names) > 4: S = np.where(S >= np.sort(S, 1)[:, -4][:, None], S, 0)
    S /= np.maximum(S.sum(1, keepdims=True), 1e-9)
    for j, b in enumerate(names):
        g = o.vertex_groups.new(name=b); ii = np.nonzero(S[:, j] > .004)[0]; vals = np.round(S[ii, j], 3)
        for v in np.unique(vals): g.add(ii[vals == v].tolist(), float(v), 'REPLACE')
    o.parent = arm; o.modifiers.new('Armature', 'ARMATURE').object = arm; print('LOOK', name, len(P), 'points', len(F), 'faces'); return o
os.makedirs(OUT, exist_ok=True); IM = {}
cloth, plates = [p for p in PARTS if p['mat'] == 'Paint'], [p for p in PARTS if p['mat'] == 'Metal']
im, fab, _ = picture(cloth, SIZE, 'paint'); f = SIZE // FAB; fab = fab.reshape(FAB, f, FAB, f, 3).mean((1, 3)); dest = OUT + '/' if SAVE else HERE + '/work/live_'
IM['Paint'] = save(dest + 'paint.png', im); save(dest + 'fabric.png', fab); mesh_of(cloth, SIZE, 'Paint'); print('LOOK', round(time.time() - T0, 1), 's cloth')
im, _, _ = picture(plates, 512, 'metal'); IM['Metal'] = save(dest + 'metal.png', np.dstack([im, np.full(im.shape[:2], .8)])); mesh_of(plates, 512, 'Metal')
dark = [p for p in PARTS if p['mat'] == 'Gloom']; im, _, _ = picture(dark, 1024, 'gloom'); mesh_of(dark, 1024, 'Gloom')
# hands: skin on the left, dark wraps on the right
HV, HN, HF, HU, HW = [], [], [], [], []; k = 0; hand_im = np.zeros((512, 512, 3), np.float32)
for s, q, tri, w in HANDS:
    nn = np.zeros_like(q); g = np.cross(q[tri[:, 1]] - q[tri[:, 0]], q[tri[:, 2]] - q[tri[:, 0]]); [np.add.at(nn, tri[:, i], g) for i in range(3)]; nn = unit(nn); h, mid = at['hand' + s], at['middle_01' + s]; d = unit(mid - h); up = unit(np.cross(d, at['index_01' + s] - at['pinky_01' + s])); sd = np.cross(up, d); r = q - h; keep = (r @ d) > -.012; u = (r @ sd + .10) / .20 * .46 + .02; v = (r @ d + .03) / .26 * .46 + .02; back = nn @ up > 0; u = np.clip(u, .02, .48) + .5 * (s == '_r'); v = np.clip(v, .02, .48) + .5 * back
    tri = tri[keep[tri].all(1)]; HV.append(q + nn * (.0012 if s == '_r' else 0)); HN.append(nn); HF.append(tri + k); HU.append(np.stack([u, v], 1)); HW.append(w); k += len(q)
yy, xx = np.mgrid[0:512, 0:512] / 512.; PP = np.stack([xx * .4, yy * .5, xx * 0], -1); left = xx < .5; n1 = noise(PP, .02, 5)
for i, t in enumerate((SKIN, DARK)): k_ = left if i == 0 else ~left; vv = (yy % .5) / .46; hand_im[k_] = hx(t[1]); hand_im[k_ & (yy < .5)] = lerp(hx(t[1]), hx(t[2]), .45); hand_im[k_ & (np.abs((vv * 26 + n1 * 2) % 1 - .5) > .43) & (vv < .55 if i else vv < 0)] = hx(t[3]); hand_im[k_ & (vv > .86) & (yy >= .5)] = hx(t[0]) if i == 0 else hx(SKIN[2])
IM['BodySkin'] = save(dest + 'body.png', hand_im); HAND = build('Hands', np.concatenate(HV), np.concatenate(HN), np.concatenate(HF), np.concatenate(HU), np.concatenate(HU) * .3, HW, 'BodySkin')

EYE = dict(apart=.0310, z=1.6655, wide=.0185, high=.0068, low=.0048, slant=.0030)      # the shape of his eyes, in metres; slant lifts the outer corners
# ---- eyes: Jericho's, with both sides whole, everything below the veil gone, and in the helmet's shadow
def eyes():      # two plain white almonds, alike on both sides, on a face of pure shadow that has lost everything below the veil
    import bmesh
    me = face.data; b = bmesh.new(); b.from_mesh(me); names = [m.name for m in me.materials]; bmesh.ops.delete(b, geom=[f for f in b.faces if not names[f.material_index].startswith('Face_skin') or max(v.co.z for v in f.verts) < 1.622], context='FACES'); on = BVHTree.FromBMesh(b); b.to_mesh(me); b.free()
    P, N, F, W = [], [], [], EYE; rows, cols = 9, 25
    for g in (1, -1):
        k = len(P)
        for i in range(rows):
            for j in range(cols):
                u, v = j / (cols - 1) * 2 - 1, i / (rows - 1) * 2 - 1; x = W['apart'] + u * W['wide']; z = W['z'] + W['slant'] * u + v * (W['high'] if v > 0 else W['low']) * max(0, 1 - abs(u) ** 2.2) ** .8; h = on.ray_cast(V((x, -.4, z)), V((0, 1, 0)))
                P.append((x * g, min((h[0].y if h[0] else -.07), -.070) - .003, z)); N.append((0, -1, 0))
        F += [(k + i * cols + j, k + i * cols + j + 1, k + (i + 1) * cols + j + 1, k + (i + 1) * cols + j) for i in range(rows - 1) for j in range(cols - 1)]
    n = len(P); IM['Glow'] = bpy.data.images.new('eye', 4, 4); IM['Glow'].pixels.foreach_set(np.ones(64, np.float32)); IM['Glow'].pack(); return build('Eyes', np.array(P), np.array(N, float), np.array(F), np.zeros((n, 2)), np.zeros((n, 2)), [{'Head': np.ones(n)}], 'Glow')
eyes(); face.name, skull.name = 'Face', 'Skull'
for v in skull.data.vertices: v.co = V((0, .012, 1.66)) + (v.co - V((0, .012, 1.66))) * .90
for o in (face, skull):
    for m in o.data.materials: m.name = m.name.split('.')[0]
gloom = next(m for m in bpy.data.objects['Gloom'].data.materials); gloom.use_nodes = True; next(n for n in gloom.node_tree.nodes if n.type == 'BSDF_PRINCIPLED').inputs[0].default_value = (.002, .002, .002, 1); IM['Gloom'] = bpy.data.images.new('gloom', 4, 4); IM['Gloom'].pixels.foreach_set(np.tile(np.float32((.02, .018, .016, 1)), 16)); IM['Gloom'].pack()
for i, m in enumerate(face.data.materials):
    if m.name.startswith('Face_skin'): face.data.materials[i] = gloom
for m in skull.data.materials: q = next((n for n in m.node_tree.nodes if n.type == 'BSDF_PRINCIPLED'), None); q.inputs[0].default_value = (.004, .003, .003, 1) if q else None
if True:
    for o in arm.children:
        for sl in o.material_slots:
            m = sl.material; m.use_nodes = True; key = m.name.split('.')[0]
            if key in IM: t = m.node_tree.nodes.new('ShaderNodeTexImage'); t.image = IM[key]; m.node_tree.nodes.active = t; q = next(n for n in m.node_tree.nodes if n.type == 'BSDF_PRINCIPLED'); m.node_tree.links.new(t.outputs[0], q.inputs[0])
if SAVE:
    bpy.ops.wm.save_as_mainfile(filepath=HERE + '/work/sandveil.blend', copy=LIVE); bpy.ops.object.select_all(action='DESELECT'); arm.select_set(True); [o.select_set(True) for o in arm.children]; bpy.context.view_layer.objects.active = arm
    bpy.ops.export_scene.gltf(filepath=OUT + '/body.glb', use_selection=True, use_active_scene=True, export_rest_position_armature=False, export_materials='EXPORT', export_animations=False, export_morph_normal=False, export_apply=False, export_image_format='NONE', export_all_influences=False)
    # light's own normals, kept where tangents go, as finish_head.py does for the others
    raw = open(OUT + '/body.glb', 'rb').read(); n = struct.unpack('<I', raw[12:16])[0]; j = json.loads(raw[20:20 + n]); B = bytearray(raw[28 + n:])
    for me in j['meshes']:
        for p in me['primitives']:
            a = j['accessors'][p['attributes']['NORMAL']]; v = j['bufferViews'][a['bufferView']]; q = np.frombuffer(bytes(B), '<f4', a['count'] * 3, v.get('byteOffset', 0) + a.get('byteOffset', 0)).reshape(-1, 3); t = np.c_[q, np.ones(len(q))].astype('<f4').tobytes(); B += b'\0' * (-len(B) % 4); j['bufferViews'].append(dict(buffer=0, byteOffset=len(B), byteLength=len(t))); B += t; j['accessors'].append(dict(bufferView=len(j['bufferViews']) - 1, componentType=5126, count=len(q), type='VEC4')); p['attributes']['TANGENT'] = len(j['accessors']) - 1
    B += b'\0' * (-len(B) % 4); j['buffers'][0]['byteLength'] = len(B); t = json.dumps(j, separators=(',', ':')).encode(); t += b' ' * (-len(t) % 4); open(OUT + '/body.glb', 'wb').write(struct.pack('<4sII', b'glTF', 2, 28 + len(t) + len(B)) + struct.pack('<I4s', len(t), b'JSON') + t + struct.pack('<I4s', len(B), b'BIN\0') + bytes(B))
for kind in KINDS:
    for d in kind:
        if d.session_uid not in THEIRS: d['sandveil'] = 1
print('LOOK done in', round(time.time() - T0, 1), 's')
