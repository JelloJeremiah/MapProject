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
if not e:      # the head beside the drawing it is traced from, at rest and seen flat from her right
    rig = bpy.data.objects['YunaRig']; rig.data.pose_position = 'REST'; F = [o for o in bpy.data.collections['YunaLight'].objects if o.type == 'MESH']
    for o in F: o.hide_render = True
    sides.sheet(S + 'd1.jpg', [(a, .34, (0, .015, 1.49), 0) for a in (-90, 0, -40, 180)], (736, 736))
    for o in F: o.hide_render = False
    rig.data.pose_position = 'POSE'; dress.ready(); dress.turn(48); dress.picture(S + 'h1.png', (0, -1.6, 1.50), (0, -.03, 1.45), 120, (1000, 1000), 32); dress.turn(-75); dress.picture(S + 'h2.png', (0, -1.6, 1.46), (0, -.03, 1.45), 120, (1000, 1000), 32); dress.turn(0)
if not e:      # her legs beside those of the base model, both at rest
    rig = bpy.data.objects['YunaRig']; rig.data.pose_position = 'REST'; B, K = bpy.data.collections['YunaBase'], bpy.data.collections['YunaBattle']; F = [o for o in bpy.data.collections['YunaLight'].objects if o.type == 'MESH']
    for o in F: o.hide_render = True
    sides.sheet(S + 'c1.jpg', [(a, 1.15, (0, .02, .52), 0) for a in (0, 45, 90, 180)], (520, 900)); B.hide_viewport = B.hide_render = False; K.hide_viewport = K.hide_render = True
    sides.sheet(S + 'c2.jpg', [(a, 1.15, (0, .02, .52), 0) for a in (0, 45, 90, 180)], (520, 900)); B.hide_viewport = B.hide_render = True; K.hide_viewport = K.hide_render = False
    for o in F: o.hide_render = False
    rig.data.pose_position = 'POSE'
