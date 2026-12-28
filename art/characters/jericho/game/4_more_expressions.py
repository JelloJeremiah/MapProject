"""Adds focus, grit and brows_up to the finished body.glb, and changes nothing else in it. Run in Blender:
blender -b --factory-startup -P 4_more_expressions.py -- <game folder>
The full face, with every expression, is in jericho_mature.blend. Its points match those of the face in the game."""
import bpy, json, struct, sys, numpy as np
GAME = sys.argv[sys.argv.index('--') + 1]; FILE = GAME + '/characters/jericho/body.glb'
bpy.ops.wm.open_mainfile(filepath=GAME + '/art/characters/jericho/jericho_mature.blend')
keys = bpy.data.objects['Face'].data.shape_keys.key_blocks; get = lambda n: np.array([d.co for d in keys[n].data]); b0 = get(keys[0].name); dl = lambda n: get(n) - b0
look = {k.name: k.value for k in keys if k.value > 0 and k != keys[0]}; base = b0 + sum(v * dl(k) for k, v in look.items())
# the same recipes as in tools/character_kit/blender/rig.py
new = dict(focus=dl('Fcl_BRW_Angry') * .8 - dl('Fcl_BRW_Sorrow') * look.get('Fcl_BRW_Sorrow', 0) + dl('Fcl_EYE_Angry') * .55, grit=dl('Fcl_MTH_I') * .55 + dl('Fcl_MTH_Angry') * .3 - dl('Fcl_MTH_Close'), brows_up=dl('Fcl_BRW_Surprised') * .7 + dl('Fcl_EYE_Spread') * .3)
game = lambda c: np.stack([c[:, 0], c[:, 2], -c[:, 1]], 1)
raw = open(FILE, 'rb').read(); n = struct.unpack('<I', raw[12:16])[0]; J = json.loads(raw[20:20 + n]); B = bytearray(raw[28 + n:]); mesh = next(m for m in J['meshes'] if 'blink' in m.get('extras', {}).get('targetNames', []))
if 'focus' in mesh['extras']['targetNames']: sys.exit('It already has them')
def points(i): a = J['accessors'][i]; v = J['bufferViews'][a['bufferView']]; assert not v.get('byteStride'); return np.frombuffer(bytes(B), np.float32, a['count'] * 3, v.get('byteOffset', 0) + a.get('byteOffset', 0)).reshape(-1, 3)
P = [points(p['attributes']['POSITION']) for p in mesh['primitives']]; Q = np.concatenate(P); b = game(base); size = float(np.ptp(Q[:, 0]) / np.ptp(b[:, 0])); move = Q.max(0) - b.max(0) * size
for name, v in new.items():
    for p, q in zip(mesh['primitives'], P):
        d = np.linalg.norm(q[:, None] - (b * size + move)[None], axis=2); near = d.argmin(1); assert d.min(1).max() < 1e-4, 'the faces do not match'
        out = (game(v)[near] * size).astype(np.float32); B += b'\0' * (-len(B) % 4)
        J['bufferViews'].append(dict(buffer=0, byteOffset=len(B), byteLength=out.nbytes)); B += out.tobytes()
        J['accessors'].append(dict(bufferView=len(J['bufferViews']) - 1, componentType=5126, count=len(out), type='VEC3', min=out.min(0).tolist(), max=out.max(0).tolist())); p['targets'].append(dict(POSITION=len(J['accessors']) - 1))
    mesh['extras']['targetNames'].append(name)
    if 'weights' in mesh: mesh['weights'].append(0)
for node in J['nodes']:
    if 'weights' in node and J['meshes'][node['mesh']] is mesh: node['weights'] += [0] * len(new)
B += b'\0' * (-len(B) % 4); J['buffers'][0]['byteLength'] = len(B); T = json.dumps(J, separators=(',', ':')).encode(); T += b' ' * (-len(T) % 4)
open(FILE, 'wb').write(struct.pack('<III', 0x46546C67, 2, 28 + len(T) + len(B)) + struct.pack('<II', len(T), 0x4E4F534A) + T + struct.pack('<II', len(B), 0x004E4942) + bytes(B)); print('Added', list(new))
