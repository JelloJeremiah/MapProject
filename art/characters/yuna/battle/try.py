"""Builds everything and takes the working pictures: exec this in the open Blender with S set to a folder."""
import traceback, sys, time
e = None; t = time.time()
try:
    exec(open('C:/MapProject/art/characters/yuna/battle/live.py').read())
    import dress; dress.dress(); dress.light(); dress.ready()
    sys.modules.pop('sides', None); import sides
    for o in bpy.data.collections['YunaLight'].objects: o.hide_render = o.type == 'MESH'
    sides.sheet(S + 'a.jpg', [(a, 1.95, (0, .02, .86), 0) for a in (0, 40, 90, 180)], (520, 960))
    for o in bpy.data.collections['YunaLight'].objects: o.hide_render = False
    dress.picture(S + 'p1.png', (1.0, -1.9, 1.5), (.0, -.06, 1.36), 84, (1000, 1000), 32); dress.lunge(); dress.picture(S + 'p2.png', (2.6, -3.6, .80), (-.10, .02, .66), 70, (1400, 1100), 32)
except Exception: e = traceback.format_exc()[-1500:]
result = dict(err=e, t=time.time() - t)
if not e:
    dress.ready(); dress.turn(-52); dress.picture(S + 'h1.png', (0, -1.6, 1.50), (0, -.05, 1.46), 120, (1000, 1000), 32); dress.turn(-90); dress.picture(S + 'h2.png', (0, -1.6, 1.46), (0, -.05, 1.46), 120, (1000, 1000), 32); dress.turn(0)
