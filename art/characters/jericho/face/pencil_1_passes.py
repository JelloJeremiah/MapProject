# the pictures a pencil shader needs: colour, light, direction, distance.  -- file out angle [head|body]
import bpy,sys,math
from mathutils import Vector
f,out,az,what=sys.argv[-4:]; az=float(az); bpy.ops.wm.open_mainfile(filepath=f); s=bpy.context.scene
for l in[o for o in s.objects if o.type in('LIGHT','CAMERA')]: bpy.data.objects.remove(l)
s.world=bpy.data.worlds.new('w'); s.world.use_nodes=True; s.world.node_tree.nodes['Background'].inputs[1].default_value=0
s.render.engine='BLENDER_EEVEE'; s.eevee.taa_render_samples=16; s.render.film_transparent=True
P=[o.matrix_world@v.co for o in s.objects if o.type=='MESH' for v in o.data.vertices]; zs=[p.z for p in P]; top,bot=max(zs),min(zs)
cam=bpy.data.objects.new('c',bpy.data.cameras.new('c')); s.collection.objects.link(cam); s.camera=cam; cam.data.type='ORTHO'
t=Vector((0,-.045,.395)) if what=='head' else Vector((0,0,(top+bot)/2)); cam.data.ortho_scale=.185 if what=='head' else (top-bot)*1.04
a=math.radians(az); d=Vector((math.sin(a),-math.cos(a),.0)); cam.location=t+d*3; cam.rotation_euler=(-d).to_track_quat('-Z','Y').to_euler()
sun=bpy.data.objects.new('sun',bpy.data.lights.new('sun','SUN')); s.collection.objects.link(sun); sun.data.energy=math.pi; sun.data.angle=0

for q in('Face','HairLocks'):
    if q in bpy.data.objects: bpy.data.objects[q].visible_shadow=False
b=a+math.radians(40); L=Vector((math.sin(b)*.9,-math.cos(b)*.9,.45)); sun.rotation_euler=L.to_track_quat('Z','Y').to_euler()   # the light keeps to the viewer's right
sw=[]
for i,m in enumerate(bpy.data.materials):
    if not m.node_tree or 'Principled BSDF' not in m.node_tree.nodes: continue
    n=m.node_tree.nodes; k=m.node_tree.links; B=n['Principled BSDF']; mo=next(q for q in n if q.type=='OUTPUT_MATERIAL' and q.is_active_output)
    def new(q): return n.new('ShaderNode'+q)
    em=new('Emission'); tr=new('BsdfTransparent'); mx=new('MixShader'); k.new(tr.outputs[0],mx.inputs[1]); k.new(em.outputs[0],mx.inputs[2])
    src=B.inputs['Alpha'].links; mx.inputs[0].default_value=1
    if src: k.new(src[0].from_socket,mx.inputs[0])
    k.new(mx.outputs[0],mo.inputs['Surface'])
    ge=new('NewGeometry'); vt=new('VectorTransform'); vt.vector_type='NORMAL'; vt.convert_from='WORLD'; vt.convert_to='CAMERA'; k.new(ge.outputs['Normal'],vt.inputs[0]); ma=new('VectorMath'); ma.operation='MULTIPLY_ADD'; ma.inputs[1].default_value=(.5,.5,.5); ma.inputs[2].default_value=(.5,.5,.5); k.new(vt.outputs[0],ma.inputs[0])
    cd=new('CameraData'); dz=new('MapRange'); dz.inputs[1].default_value=2.4; dz.inputs[2].default_value=3.6; k.new(cd.outputs['View Z Depth'],dz.inputs[0])
    di=new('BsdfDiffuse'); di.inputs[0].default_value=(1,1,1,1); sr=new('ShaderToRGB'); k.new(di.outputs[0],sr.inputs[0])
    if m.name.startswith(('Face_','NeckSkin')):      # the face is lit as one simple rounded form
        su=new('VectorMath'); su.operation='SUBTRACT'; su.inputs[1].default_value=(0,-.030,.392) if m.name=='NeckSkin' else (0,-.012,.385); k.new(ge.outputs['Position'],su.inputs[0]); fl=new('VectorMath'); fl.operation='MULTIPLY'; fl.inputs[1].default_value=(1,1,1 if m.name=='NeckSkin' else .22); k.new(su.outputs[0],fl.inputs[0]); no=new('VectorMath'); no.operation='NORMALIZE'; k.new(fl.outputs[0],no.inputs[0])
        mi=new('Mix'); mi.data_type='VECTOR'; mi.inputs[0].default_value=.22; v=[q for q in mi.inputs if q.type=='VECTOR'][-2:]; k.new(no.outputs[0],v[0]); k.new(ge.outputs['Normal'],v[1]); n2=new('VectorMath'); n2.operation='NORMALIZE'; k.new([q for q in mi.outputs if q.type=='VECTOR'][0],n2.inputs[0]); k.new(n2.outputs[0],di.inputs['Normal'])
    bc=B.inputs['Base Color']; rgb=new('RGB'); rgb.outputs[0].default_value=bc.default_value; col=bc.links[0].from_socket if bc.links else rgb.outputs[0]
    sw.append((m,k,em,mx,tr,mo,dict(color=col,light=sr.outputs[0],normal=ma.outputs[0],depth=dz.outputs[0])))
s.render.resolution_x=s.render.resolution_y=1400
if what=='body': s.render.resolution_x=900; s.render.resolution_y=1400
if what=='sheet': s.render.resolution_x=s.render.resolution_y=2600; cam.data.ortho_scale=1.04; cam.location=Vector((0,0,0))+d*3; s.eevee.taa_render_samples=4
for ps in(('color',) if what=='sheet' else('color','light','normal','depth')):
    for m,k,em,mx,tr,mo,o in sw:
        k.new(o[ps],em.inputs[0])
        if ps!='color' and m.name in('Face_line','Face_brow','Face_high','Face_iris'): k.new(tr.outputs[0],mo.inputs['Surface'])
        else: k.new(mx.outputs[0],mo.inputs['Surface'])
    s.view_settings.view_transform='Standard' if ps=='color' else 'Raw'; s.render.image_settings.file_format='PNG'; s.render.image_settings.color_depth='16'; s.render.filepath=f'{out}_{ps}.png'; bpy.ops.render.render(write_still=True)
