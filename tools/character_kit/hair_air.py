"""Does the hair grow out of the head, or float over it? Looks for air between hair and scalp that somebody could see, also from below.
blender -b --factory-startup -P hair_air.py -- <characters/name/body.glb> ...        (5 seconds each)
From every spot of the scalp it goes straight out to the first hair. Where that is more than AIR away and the space between is open to the outside, the hair floats.
If the character's folder in art/characters has work/hairline.npz (lx, ly: degrees from the middle of the face, and how far down the hair grows there; C, S: middle and half size
of the head; see otto/build/hair.py), only what lies inside the hairline counts: curls may hang free over cheeks and ears. Without it, hanging hair counts too, so the share is too high.
Spots of scalp that hair never covers count as bare. Prints one line for each person, and FLOATS where it is too much."""
import bpy, sys, os, math, json, numpy as np
from mathutils import Vector as V
from mathutils.bvhtree import BVHTree
AIR, MOST = .006, .03      # metres of air that nobody notices, and the share of the scalp that may have more
def hairline(path):
    a = os.path.abspath(path).replace('\\', '/').split('/'); art = '/'.join(a[:-3] + ['art', 'characters', a[-2]]); f = art + '/work/hairline.npz'
    if not os.path.exists(f): return None
    trunk = json.load(open(art + '/proportions.json')).get('trunk', 0) if os.path.exists(art + '/proportions.json') else 0      # how far the whole head came down with the shoulders
    h = np.load(f); p = json.load(open(art + '/planes.json')) if os.path.exists(art + '/planes.json') else {}; joint = np.array(next(o for o in bpy.data.objects if o.type == 'ARMATURE').data.bones['Head'].matrix_local.translation) + (0, 0, trunk); r = math.radians(3); up, ahead = np.array((0, math.sin(r), math.cos(r))), np.array((0, -math.cos(r), math.sin(r)))
    def inside(c):      # finish_head.py made the head larger or smaller afterward: back to the size it was drawn in
        q = joint + (np.array(c) + (0, -p.get('head_back', 0), p.get('head_down', 0) + trunk) - joint) / p.get('head_size', 1); e = (q - h['C']) / h['S']; e /= np.linalg.norm(e)
        return math.degrees(math.acos(np.clip(e @ up, -1, 1))) < np.interp(abs(math.degrees(math.atan2(e[0], e @ ahead))), h['lx'], h['ly']) - 1
    return inside
def look(path):
    bpy.ops.wm.read_factory_settings(use_empty=True); bpy.ops.import_scene.gltf(filepath=path); hair, head, spots = ([], []), ([], []), []
    for o in bpy.data.objects:
        if o.type != 'MESH' or o.name.startswith('Ico'): continue
        v = [tuple(p.co) for p in o.data.vertices]; names = [m.name for m in o.data.materials]
        for p in o.data.polygons:
            n = names[p.material_index].split('.')[0] if names else ''
            to = hair if n == 'Hair' else head if n in ('Scalp', 'Face_skin', 'NeckSkin') else None
            if to is None: continue
            k = len(to[0]); to[0].extend(v[i] for i in p.vertices); to[1].append(tuple(range(k, k + len(p.vertices))))
            if n == 'Scalp': spots.append((p.center.copy(), p.normal.copy(), p.area))
    if not hair[0] or not spots: print('AIR', path, 'has no hair or no scalp of its own'); return
    H, S = BVHTree.FromPolygons(*hair), BVHTree.FromPolygons(*head); ways = [V((math.sin(a) * math.cos(b), -math.cos(a) * math.cos(b), math.sin(b))) for b in np.radians((-50, -25, 0, 25, 60)) for a in np.radians(np.arange(0, 360, 22.5))]
    grows = hairline(path); total = bare = loose = 0.; gaps, where = [], {}
    for c, n, area in spots:
        under = S.ray_cast(c + n * .0005, n, .03)      # the skull lies below the skin of the face: what counts is the outermost
        if under[0] is not None: c = under[0]
        if grows and not grows(c): continue
        total += area; hit = H.ray_cast(c + n * .0003, n, .08)
        if hit[0] is None: bare += area; continue
        gaps.append(hit[3] * 1000)
        if hit[3] < AIR: continue
        m = c + n * hit[3] * .5
        if any(H.ray_cast(m, w, .4)[0] is None and S.ray_cast(m, w, .4)[0] is None for w in ways): loose += area; side = ('front' if c.y < .02 else 'back' if c.y > .09 else 'side') + (' top' if c.z > 1.77 else ''); where[side] = where.get(side, 0) + area
    print('AIR %-12s seen over %4.1f%% of the scalp (%s), bare %4.1f%%, hair starts %.0f mm up in the middle, %.0f at most%s' % (path.replace('\\', '/').split('/')[-2], 100 * loose / total, ', '.join(f'{k} {100 * v / total:.0f}%' for k, v in where.items()) or 'nowhere', 100 * bare / total, np.median(gaps), np.percentile(gaps, 98), '  FLOATS' if loose / total > MOST else ''))
for f in sys.argv[sys.argv.index('--') + 1:]: look(f)
