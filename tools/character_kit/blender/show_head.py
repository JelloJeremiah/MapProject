"""Pictures of a finished head, bare and with hair: front, three-quarter, side, and from as far as people see it in the game.
Alone:  blender -b --factory-startup -P show_head.py -- <characters/name> <folder for h_0.png to h_6.png>
In an open Blender (through its MCP plugin), which also leaves the head standing there to work on:
  exec(open(r'<this file>').read(), {'D': '<characters/name>/', 'OUT': '<folder>'})      It empties the open scene first, so save anything of yours."""
import sys
if '--' in sys.argv and 'D' not in globals(): D, OUT = sys.argv[sys.argv.index('--') + 1:][:2]; D = D.rstrip('/') + '/'
import bpy,math,os,json,numpy as np
from bpy_extras.object_utils import world_to_camera_view
from mathutils import Vector
for o in list(bpy.data.objects): bpy.data.objects.remove(o,do_unlink=True)
for m in list(bpy.data.materials): bpy.data.materials.remove(m)
for m in list(bpy.data.images): bpy.data.images.remove(m)
bpy.ops.import_scene.gltf(filepath=D+'body.glb')
obs=[o for o in bpy.data.objects if o.type=='MESH']; f=next(o for o in obs if o.data.shape_keys)
pic={'Face_skin':'skin','Face_mouth':'mouth','Face_iris':'iris','Face_white':'white','Face_brow':'brow','Face_line':'line','Paint':'paint','Hair':'hair'}
form=bpy.data.images.load(D+'face_form.png' if os.path.exists(D+'face_form.png') else D+'../../art/face_form.png'); form.colorspace_settings.name='Non-Color'
for m in bpy.data.materials:
    m.use_nodes=True; nt=m.node_tree; col=m.diffuse_color[:]; b0=nt.nodes.get('Principled BSDF'); base=b0.inputs['Base Color'].default_value[:] if b0 else col; nt.nodes.clear(); o=nt.nodes.new('ShaderNodeOutputMaterial'); d=nt.nodes.new('ShaderNodeBsdfDiffuse'); r=nt.nodes.new('ShaderNodeShaderToRGB'); ramp=nt.nodes.new('ShaderNodeValToRGB'); mul=nt.nodes.new('ShaderNodeMix'); mul.data_type='RGBA'; mul.blend_type='MULTIPLY'; mul.inputs[0].default_value=1; e=nt.nodes.new('ShaderNodeEmission')
    d.inputs[0].default_value=(1,1,1,1); nt.links.new(d.outputs[0],r.inputs[0]); nt.links.new(r.outputs[0],ramp.inputs[0]); ramp.color_ramp.elements[0].position=.28; ramp.color_ramp.elements[0].color=(.62,.42,.42,1); ramp.color_ramp.elements[1].position=.34; ramp.color_ramp.elements[1].color=(1,1,1,1)
    nt.links.new(ramp.outputs[0],mul.inputs[7]); nt.links.new(mul.outputs[2],e.inputs[0]); src=None
    if m.name in pic:
        t=nt.nodes.new('ShaderNodeTexImage'); t.image=bpy.data.images.load(D+pic[m.name]+'.png'); src=t.outputs[0]
        if m.name=='Face_skin':
            q=nt.nodes.new('ShaderNodeTexImage'); q.image=form; sep=nt.nodes.new('ShaderNodeSeparateColor'); nt.links.new(q.outputs[0],sep.inputs[0]); k=nt.nodes.new('ShaderNodeMix'); k.data_type='RGBA'; nt.links.new(sep.outputs[2],k.inputs[0]); nt.links.new(src,k.inputs[6]); k.inputs[7].default_value=(.12,.03,.03,1); src=k.outputs[2]
        if m.name in('Face_iris','Face_brow','Face_line'):
            tr=nt.nodes.new('ShaderNodeBsdfTransparent'); mx=nt.nodes.new('ShaderNodeMixShader'); nt.links.new(t.outputs[1],mx.inputs[0]); nt.links.new(tr.outputs[0],mx.inputs[1]); nt.links.new(e.outputs[0],mx.inputs[2]); nt.links.new(mx.outputs[0],o.inputs[0]); m.surface_render_method='DITHERED'
        if m.name=='Face_line':
            dk=nt.nodes.new('ShaderNodeMix'); dk.data_type='RGBA'; dk.blend_type='MULTIPLY'; dk.inputs[0].default_value=1; dk.inputs[7].default_value=(.3,.25,.25,1); nt.links.new(src,dk.inputs[6]); src=dk.outputs[2]
    if src: nt.links.new(src,mul.inputs[6])
    else: mul.inputs[6].default_value=base
    if not o.inputs[0].links: nt.links.new(e.outputs[0],o.inputs[0])
for p in f.data.polygons: p.use_smooth=True
if hasattr(f.data,'normals_split_custom_set'): 
    bpy.context.view_layer.objects.active=f; bpy.ops.mesh.customdata_custom_splitnormals_clear() if f.data.has_custom_normals else None
P=np.array([f.matrix_world@v.co for v in f.data.vertices]); iris=[i for i,m in enumerate(f.data.materials) if m.name=='Face_iris'][0]
iv=np.array([P[v] for p in f.data.polygons if p.material_index==iris for v in p.vertices]); eye=iv[:,2].mean(); mid=Vector((0,P[:,1].min()+.055,eye-.02))
sc=bpy.context.scene; sc.render.engine='BLENDER_EEVEE'; sc.view_settings.view_transform='Standard'; sc.render.resolution_x=sc.render.resolution_y=560; sc.world=bpy.data.worlds.get('w') or bpy.data.worlds.new('w'); sc.world.use_nodes=True; sc.world.node_tree.nodes['Background'].inputs[0].default_value=(.10,.12,.16,1); sc.eevee.taa_render_samples=16
sun=bpy.data.objects.new('s',bpy.data.lights.new('s','SUN')); sc.collection.objects.link(sun); sun.data.energy=2.6; sun.data.angle=0
cam=bpy.data.objects.new('c',bpy.data.cameras.new('c')); sc.collection.objects.link(cam); sc.camera=cam; cam.data.lens=95

mids=P[np.abs(P[:,0])<.006]; mids=mids[mids[:,1]<P[:,1].min()+.04]; tip=Vector(mids[mids[:,2].argmin()]); tip.x=0
side_eye=Vector(iv[iv[:,0]>0].mean(0)); between=Vector((0,side_eye.y,eye)); marks={}      # where eyes and chin are in each picture, for over_drawing.py
k=0
for bare,views in ((True,((0,0,.92),(38,0,.92),(90,0,.92))),(False,((0,0,.92),(38,0,.92),(90,0,.92),(0,.12,2.6)))):
    for o in obs: o.hide_render=bare and not (o is f or o.name.startswith(('Skull','Neck')))
    for a,h,far in views:
        r=math.radians(a); d=Vector((math.sin(r),-math.cos(r),h)).normalized(); cam.location=mid+d*far; cam.rotation_euler=(mid-cam.location).to_track_quat('-Z','Y').to_euler(); s=math.radians(a+35); sun.rotation_euler=Vector((math.sin(s),-math.cos(s),.75)).to_track_quat('Z','Y').to_euler(); sc.render.filepath=f'{OUT}/h_{k}.png'; bpy.ops.render.render(write_still=True)
        bpy.context.view_layer.update(); at=lambda p:(lambda q:[q.x*sc.render.resolution_x,(1-q.y)*sc.render.resolution_y])(world_to_camera_view(sc,cam,p)); marks[k]=dict(eyes=at(side_eye if a==90 else between),chin=at(tip),metres=(between-tip).length); k+=1
json.dump(marks,open(OUT+'/marks.json','w'))
