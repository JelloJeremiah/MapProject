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
if not e:      # her torso from four sides
    dress.ready()
    for i, a in enumerate((0, -40, -85, 180)): dress.turn(a); dress.picture(S + f't{i}.png', (0, -2.4, 1.30), (0, 0, 1.20), 100, (700, 800), 32)
    dress.turn(0); rig = bpy.data.objects['YunaRig']; rig.data.pose_position = 'REST'; H = [o for o in bpy.data.collections['YunaBattle'].all_objects if o.type == 'MESH' and not o.hide_render and any(g.name.startswith(('upperarm', 'lowerarm', 'hand', 'clavicle')) for g in o.vertex_groups)] + [o for o in bpy.data.collections['YunaLight'].objects if o.type == 'MESH']
    for o in H: o.hide_render = True
    sides.sheet(S + 'u.jpg', [(a, .55, (0, .02, 1.20), 0) for a in (0, 40, 90, 180)], (600, 700))      # the bare torso, without arms
    for o in H: o.hide_render = False
    rig.data.pose_position = 'POSE'
if not e:      # her legs beside those of the base model, both at rest
    rig = bpy.data.objects['YunaRig']; rig.data.pose_position = 'REST'; B, K = bpy.data.collections['YunaBase'], bpy.data.collections['YunaBattle']; F = [o for o in bpy.data.collections['YunaLight'].objects if o.type == 'MESH']
    for o in F: o.hide_render = True
    sides.sheet(S + 'c1.jpg', [(a, 1.15, (0, .02, .52), 0) for a in (0, 45, 90, 180)], (520, 900)); B.hide_viewport = B.hide_render = False; K.hide_viewport = K.hide_render = True
    sides.sheet(S + 'c2.jpg', [(a, 1.15, (0, .02, .52), 0) for a in (0, 45, 90, 180)], (520, 900)); B.hide_viewport = B.hide_render = True; K.hide_viewport = K.hide_render = False
    for o in F: o.hide_render = False
    rig.data.pose_position = 'POSE'
