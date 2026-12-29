"""Builds the gun, takes the pictures and saves it. Run in Blender like shape.py. LOOK picks which: 'rust' (gun.blend, the owner's choice so far) 'steel' (gun_steel.blend, which the owner found too bulky), 'sleek' (gun_sleek.blend) or 'copper' (gun_copper.blend, the sleek one with copper accents)."""
import bpy
from mathutils import Vector
G = 'C:/MapProject/art/characters/jericho/gun/'; ns = {}; LOOK = globals().get('LOOK', 'rust'); MARK = '' if LOOK == 'rust' else LOOK + '_'
for f in ('shape.py', *{'rust': ['finish.py'], 'copper': ['sleek.py', 'copper.py']}.get(LOOK, [LOOK + '.py']), 'energy.py'): exec(open(G + f, encoding='utf-8').read(), ns)
L = {'OUT': G + 'preview_' + MARK, 'LOOKS': []}; exec(open(G + 'look.py', encoding='utf-8').read(), L)
L['shoot']('front', (.74, 1.12, .33), (0, .245, 0 if LOOK in ('sleek', 'copper') else .035), 50 if LOOK in ('sleek', 'copper') else 52)
L['shoot']('side', (3, .185, -.01), (0, .185, -.01), 70, .98); L['shoot']('far', (1.4, 1.7, .5), (0, .2, 0), 55, 0, (1000, 560)) # judge it from far away too
L['shoot']('back', *L['VIEWS']['rear']); L['shoot']('gems', (.42, .13, .17), (0, .062, .078), 75); L['shoot']('apart', (1.75, .95, .45), (0, .27, .03), 42, apart=1.)
if LOOK in ('sleek', 'copper'): L['shoot']('end', (.30, .88, .14), (0, .575, .052), 62)
for _ in range(4): bpy.ops.outliner.orphans_purge(do_recursive=True)
S = bpy.context.scene; g = ns['ROOT']
for f, v in ((1, 0.), (170, 0.), (215, 1.), (245, 1.), (280, 0.), (300, 0.)): g['apart'] = v; g.keyframe_insert('["apart"]', frame=f) # first the energy alone, then it comes apart
S.frame_start, S.frame_end = 1, 300; S.frame_set(230); moved = (bpy.data.objects['muzzle'].matrix_world.translation - bpy.data.objects['muzzle'].location).length; S.frame_set(1)
for sc in bpy.data.screens:
    for a in sc.areas:
        if a.type == 'VIEW_3D':
            sp = a.spaces[0]; sp.shading.type = 'RENDERED'; sp.clip_start = .005; sp.overlay.show_overlays = False; r = sp.region_3d; r.view_perspective = 'PERSP'; r.view_location = (0, .24, .03); r.view_distance = 1.25; r.view_rotation = Vector((.62, .75, .3)).to_track_quat('Z', 'Y')
bpy.ops.wm.save_as_mainfile(filepath=G + ('gun.blend' if LOOK == 'rust' else f'gun_{LOOK}.blend'), compress=True)
xs = [(o.matrix_world @ Vector(c)).y for o in ns['PIECES'] if o.name != 'scarf_strip' for c in o.bound_box]
result = {**ns['result'], 'long': (max(xs) - min(xs)) * 100, 'moved': moved}
