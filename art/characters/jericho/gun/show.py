"""Builds all versions, takes the pictures and saves gun.blend. Run in Blender like shape.py."""
import bpy
from mathutils import Vector
G = 'C:/MapProject/art/characters/jericho/gun/'; ns = {}
for f in ('shape.py', 'versions.py'): exec(open(G + f, encoding='utf-8').read(), ns)
L = {'OUT': G + 'preview_', 'LOOKS': []}; exec(open(G + 'look.py', encoding='utf-8').read(), L)
S = bpy.context.scene; names = ('ivory', 'midnight', 'oxblood', 'heat', 'copper'); roots = ns['VERSIONS']; homes = [r.location.copy() for r in roots]
for i, r in enumerate(roots): # each alone, in the same place and light
    for q in roots:
        for o in q.children: o.hide_render = q != r
    r.location = (0, 0, 0); L['shoot'](names[i], *L['VIEWS']['front'])
    if names[i] == 'copper': L['shoot']('copper_far', (3, .2, 0), (0, .2, 0), 70, 1.2, (1000, 560))
    r.location = homes[i]
for o in roots[0].children: o.hide_render = False
for o in roots[-1].children: o.hide_render = True
L['shoot']('back', *L['VIEWS']['rear']); L['shoot']('gems', (.42, .13, .17), (0, .062, .078), 75); L['shoot']('apart', (1.75, .95, .45), (0, .27, .03), 42, apart=1.)
for r in roots:
    for o in r.children: o.hide_render = False
for o in list(L['rig'].objects):
    if o.type == 'LIGHT': bpy.data.objects.remove(o)
for way, power, color in (((.8, .3, .9), 2.6, (1, .94, .86)), ((.7, -1, .1), 1.2, (.6, .75, 1)), ((.5, .3, -.8), .7, (.5, .7, .9)), ((-.8, .3, .8), 1.8, (1, .94, .86)), ((1, .9, .15), .9, (1, .9, .8))): # the same light on all four
    l = bpy.data.lights.new('l', 'SUN'); l.energy = power; l.color = color; l.angle = .5; o = bpy.data.objects.new('lamp', l); L['rig'].objects.link(o); o.rotation_euler = Vector(way).to_track_quat('Z', 'Y').to_euler()
L['shoot']('versions', (3, .68, -.53), (0, .68, -.53), 70, 1.92, (2000, 1680))
for _ in range(4): bpy.ops.outliner.orphans_purge(do_recursive=True)
for g in roots:
    for f, v in ((1, 0.), (20, 0.), (65, 1.), (95, 1.), (130, 0.), (150, 0.)): g['apart'] = v; g.keyframe_insert('["apart"]', frame=f)
S.frame_start, S.frame_end = 1, 150; S.frame_set(80); moved = [min((o.matrix_world.translation - r.matrix_world @ o.location).length for o in r.children if o.name.startswith('muzzle')) for r in roots]; S.frame_set(1)
for sc in bpy.data.screens:
    for a in sc.areas:
        if a.type == 'VIEW_3D':
            sp = a.spaces[0]; sp.shading.type = 'RENDERED'; sp.clip_start = .005; sp.overlay.show_overlays = False; r = sp.region_3d; r.view_perspective = 'PERSP'; r.view_location = (0, .68, -.5); r.view_distance = 3.2; r.view_rotation = Vector((1, .12, .1)).to_track_quat('Z', 'Y')
bpy.ops.wm.save_as_mainfile(filepath=G + 'gun.blend', compress=True)
for n in ('front', 'side'):
    import os
    if os.path.exists(G + f'preview_{n}.jpg'): os.remove(G + f'preview_{n}.jpg')
xs = [(o.matrix_world @ Vector(c)).y for o in roots[0].children if o.name != 'scarf_strip' for c in o.bound_box]
result = {**ns['result'], 'long': (max(xs) - min(xs)) * 100, 'moved': moved}
