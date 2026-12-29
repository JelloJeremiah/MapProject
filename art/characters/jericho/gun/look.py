"""Pictures of the gun from several sides. LOOKS says which."""
import bpy, math
from mathutils import Vector
S = bpy.context.scene; S.render.engine = 'BLENDER_EEVEE'; S.eevee.taa_render_samples = 24; S.view_settings.view_transform = 'AgX'; S.view_settings.look = 'AgX - Medium High Contrast'; S.render.image_settings.file_format = 'JPEG'; S.render.film_transparent = False
try: S.eevee.use_raytracing = True
except Exception: pass
w = S.world or bpy.data.worlds.new('World'); S.world = w; w.use_nodes = True; w.node_tree.nodes['Background'].inputs[0].default_value = (.045, .055, .075, 1); w.node_tree.nodes['Background'].inputs[1].default_value = 1
rig = bpy.data.collections.get('Studio') or bpy.data.collections.new('Studio')
if rig.name not in S.collection.children: S.collection.children.link(rig)
for o in list(rig.objects):
    if o.type == 'LIGHT': bpy.data.objects.remove(o)
def lamp(p, size, power, color, at=(0, .17, .05)):
    l = bpy.data.lights.new('l', 'AREA'); l.size = size; l.energy = power; l.color = color; o = bpy.data.objects.new('lamp', l); rig.objects.link(o); o.location = p; o.rotation_euler = (Vector(at) - o.location).to_track_quat('-Z', 'Y').to_euler()
for s in (1, -1): lamp((s * .9, .5, .9), .5, 16, (1, .93, .84)); lamp((s * .9, -.7, .2), .8, 6, (.6, .75, 1)); lamp((s * .5, .2, -.8), .7, 4, (.5, .7, .9))
lamp((0, 1.2, .5), .5, 9, (1, .85, .75))
cam = S.camera or bpy.data.objects['Camera']; S.camera = cam; cam.data.clip_start = .01
def shoot(name, frm, at, lens=70, ortho=0, size=(1600, 900), apart=0.):
    g = bpy.data.objects['JerichoGun']; g['apart'] = apart; g.update_tag(); S.frame_set(S.frame_current); cam.location = frm; cam.rotation_euler = (Vector(at) - Vector(frm)).to_track_quat('-Z', 'Y').to_euler(); cam.data.type = 'ORTHO' if ortho else 'PERSP'; cam.data.ortho_scale = ortho or 1; cam.data.lens = lens
    S.render.resolution_x, S.render.resolution_y = size; S.render.resolution_percentage = 100; S.render.filepath = OUT + name + '.jpg'; bpy.ops.render.render(write_still=True); g['apart'] = 0.; g.update_tag()
VIEWS = dict(side=((2, .185, .0), (0, .185, .0), 70, .98), front=((.72, 1.08, .32), (0, .23, .03), 55), back=((.55, -.45, .32), (0, .11, .05), 50), drum=((.55, .10, .16), (0, .06, .08), 75), rear=((.75, -.42, .26), (0, .03, .04), 58), muzzle=((.42, .85, .02), (0, .36, .07), 70), under=((-.6, .6, -.25), (0, .17, .04), 55), grip=((.5, .12, .0), (0, -.03, -.03), 50), face=((.24, 1.25, .12), (0, .52, .075), 85))
for v in LOOKS:
    if v == 'apart': shoot('apart', (1.25, .62, .35), (0, .17, .04), 50, apart=1.)
    else: shoot(v, *VIEWS[v])
