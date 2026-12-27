# head views: blender -b -P head.py -- glb outprefix az mode
import bpy,sys,math
from mathutils import Vector
glb,out,az,mode=sys.argv[-4:]; az=float(az)
bpy.ops.wm.read_factory_settings(use_empty=True)
if glb.endswith('.blend'): bpy.ops.wm.open_mainfile(filepath=glb)
else: bpy.ops.import_scene.gltf(filepath=glb)
s=bpy.context.scene; ms=[o for o in s.objects if o.type=='MESH']
P=[o.matrix_world@v.co for o in ms for v in o.data.vertices]; top=max(p.z for p in P); bot=min(p.z for p in P); H=top-bot
hd=[p for p in P if p.z>top-H*.13]; c=Vector([(min(p[i] for p in hd)+max(p[i] for p in hd))/2 for i in range(3)])
if az==0: print('HEAD',mode,'H',round(H,4),'top',round(top,4),'x',round(min(p.x for p in hd),4),round(max(p.x for p in hd),4),'y',round(min(p.y for p in hd),4),round(max(p.y for p in hd),4))
s.world=bpy.data.worlds.new('w'); s.world.use_nodes=True; b=s.world.node_tree.nodes['Background']; b.inputs[0].default_value=(1,1,1,1); b.inputs[1].default_value=.9
if mode=='clay':
    s.render.engine='BLENDER_WORKBENCH'; s.display.shading.light='STUDIO'; s.display.shading.color_type='SINGLE'; s.display.shading.single_color=(.7,.7,.7); s.display.shading.show_cavity=True
else:
    s.render.engine='BLENDER_EEVEE'; s.eevee.taa_render_samples=16; s.view_settings.view_transform='Standard'
    for m in bpy.data.materials:
        for n in (m.node_tree.nodes if m.node_tree else []):
            if n.type=='BSDF_PRINCIPLED':
                for k in('Metallic','Roughness'):
                    for l in list(n.inputs[k].links): m.node_tree.links.remove(l)
                n.inputs['Metallic'].default_value=0; n.inputs['Roughness'].default_value=1
s.render.film_transparent=True
cam=bpy.data.objects.new('c',bpy.data.cameras.new('c')); s.collection.objects.link(cam); s.camera=cam; cam.data.type='ORTHO'; cam.data.ortho_scale=H*.24
whole='whole' in out
if whole: c=Vector([(min(p[i] for p in P)+max(p[i] for p in P))/2 for i in range(3)]); cam.data.ortho_scale=1.08*max(max(p[i] for p in P)-min(p[i] for p in P) for i in range(3))
t=c.copy() if whole else Vector((c.x,c.y,top-H*.11)); a=math.radians(az); d=Vector((math.sin(a)*4,-math.cos(a)*4,0)); cam.location=t+d; cam.rotation_euler=(-d).to_track_quat('-Z','Y').to_euler()
s.render.resolution_x=s.render.resolution_y=700; s.render.filepath=f'{out}_{mode}_{int(az)}.png'; bpy.ops.render.render(write_still=True)
