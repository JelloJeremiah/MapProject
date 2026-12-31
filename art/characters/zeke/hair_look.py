"""Like show.py, but drawn like the game: his real face pictures, two tones, outlines, a skull. blender -b --python hair_look.py -- <out> <size> <style.glb ...>"""
import bpy, sys, os, math, numpy as np
from mathutils import Vector as V
a=sys.argv[sys.argv.index('--')+1:]; out,size,styles=a[0],int(a[1]),a[2:]; A=os.path.dirname(os.path.abspath(__file__)).replace('\\', '/') + '/'; G=A+'../../../characters/zeke/'
bpy.ops.wm.read_factory_settings(use_empty=True); bpy.ops.import_scene.gltf(filepath=A+'body_before_strands.glb'); s=bpy.context.scene
SUNS=[]; EYES=True
def toon(name,color=None,pic=None,shade=(.62,.50,.58),flat=False,edge=.80,still=False,file=None):
    m=bpy.data.materials.new(name); m.use_nodes=True; t=m.node_tree; t.nodes.clear(); N=t.nodes.new; L=t.links.new; o=N('ShaderNodeOutputMaterial'); e=N('ShaderNodeEmission')
    if file: c=N('ShaderNodeTexImage'); c.image=bpy.data.images.load(file,check_existing=True); col=c.outputs[0]
    elif pic: c=N('ShaderNodeTexImage'); c.image=bpy.data.images.load(G+pic+'.png',check_existing=True); col=c.outputs[0]
    else: c=N('ShaderNodeRGB'); c.outputs[0].default_value=(*color,1); col=c.outputs[0]
    d=N('ShaderNodeBsdfDiffuse'); r=N('ShaderNodeShaderToRGB'); k=N('ShaderNodeValToRGB'); k.color_ramp.interpolation='CONSTANT'; k.color_ramp.elements[0].color=(*shade,1); k.color_ramp.elements[1].position=edge; k.color_ramp.elements[1].color=(1,1,1,1); x=N('ShaderNodeMix'); x.data_type='RGBA'; x.blend_type='MULTIPLY'; x.inputs[0].default_value=0 if flat else 1
    if still: v=N('ShaderNodeCombineXYZ'); L(v.outputs[0],d.inputs['Normal']); SUNS.append(v)      # only thrown shadows, no shading by shape
    L(d.outputs[0],r.inputs[0]); L(r.outputs[0],k.inputs[0]); L(col,x.inputs[6]); L(k.outputs[0],x.inputs[7]); L(x.outputs[2],e.inputs[0])
    if pic in ('iris','brow','line'): tr=N('ShaderNodeBsdfTransparent'); mx=N('ShaderNodeMixShader'); L(c.outputs[1],mx.inputs[0]); L(tr.outputs[0],mx.inputs[1]); L(e.outputs[0],mx.inputs[2]); L(mx.outputs[0],o.inputs[0]); m.surface_render_method='BLENDED'
    else: L(e.outputs[0],o.inputs[0])
    return m
def times(m,make):      # multiplies a material's color by a shade where make() says 1
    q=m.node_tree; em=next(n for n in q.nodes if n.type=='EMISSION'); src=em.inputs[0].links[0].from_socket; x=q.nodes.new('ShaderNodeMix'); x.data_type='RGBA'; x.blend_type='MULTIPLY'; x.inputs[7].default_value=(.80,.53,.50,1); q.links.new(src,x.inputs[6]); q.links.new(make(q),x.inputs[0]); q.links.new(x.outputs[2],em.inputs[0])
def bake(face,hairs_):
    from mathutils.bvhtree import BVHTree
    vs,fs=[],[]
    for o in hairs_:
        b=len(vs); vs+=[v.co.copy() for v in o.data.vertices]; fs+=[tuple(b+i for i in p.vertices) for p in o.data.polygons]
    tree=BVHTree.FromPolygons(vs,fs); n=768; hit=np.zeros((n,n),np.float32); me=face.data; me.calc_loop_triangles(); uv=me.uv_layers[0].data; W=face.matrix_world; light=V((.10,-.62,.78)).normalized(); si=next(i for i,m in enumerate(me.materials) if m.name.split('.')[0]=='skin')
    for tr in me.loop_triangles:
        if tr.material_index!=si: continue
        p=[W@me.vertices[i].co for i in tr.vertices]
        if max(q.z for q in p)<1.66: continue
        c=np.array([uv[i].uv for i in tr.loops])*n; lo=np.floor(c.min(0)).astype(int)-1; hi=np.ceil(c.max(0)).astype(int)+1; T=np.array([c[1]-c[0],c[2]-c[0]]).T
        if abs(np.linalg.det(T))<1e-9: continue
        I=np.linalg.inv(T); nn=(p[1]-p[0]).cross(p[2]-p[0]).normalized()
        for y in range(max(lo[1],0),min(hi[1],n)):
            for x in range(max(lo[0],0),min(hi[0],n)):
                a_,b_=I@(np.array((x+.5,y+.5))-c[0])
                if min(a_,b_,1-a_-b_)<-.06: continue
                q=p[0]*(1-a_-b_)+p[1]*a_+p[2]*b_; hit[y,x]=1. if tree.ray_cast(q+light*.0004,light,.05)[0] is not None else 0.
    for _ in range(3): hit=(hit+np.roll(hit,1,0)+np.roll(hit,-1,0)+np.roll(hit,1,1)+np.roll(hit,-1,1))/5
    im=bpy.data.images.new('shadow',n,n,float_buffer=True); im.colorspace_settings.name='Non-Color'; px=np.ones((n,n,4),np.float32); px[...,:3]=np.clip((hit-.42)/.16,0,1)[...,None]; im.pixels.foreach_set(px.ravel()); im.update(); print('LOOK shadow share',round(float(hit.mean()),3)); return im
SCALP=toon('scalp',(.115,.050,.030),shade=(.42,.34,.46))
skin=toon('sk',(.86,.58,.42),shade=(.80,.55,.52),flat=True); ink=bpy.data.materials.new('ink'); ink.use_nodes=True; ink.node_tree.nodes.clear(); e=ink.node_tree.nodes.new('ShaderNodeEmission'); e.inputs[0].default_value=(.012,.006,.005,1); oo=ink.node_tree.nodes.new('ShaderNodeOutputMaterial'); ink.node_tree.links.new(e.outputs[0],oo.inputs[0]); ink.use_backface_culling=True
for o in list(s.objects):
    if o.type!='MESH': continue
    print('LOOK mesh',o.name,[m.name for m in o.data.materials if m])
    if not o.name.startswith(('Face','Skull','Neck')): o.hide_render=True; continue
    if o.data.shape_keys: o.shape_key_clear()
    W=o.matrix_world.copy()
    for v in o.data.vertices:
        p=W@v.co
        if o.name.startswith('Face') and p.y<-.02 and EYES:      # each eye a little narrower and taller, its middle nudged toward the nose
            sx_=1 if p.x>0 else -1; x_=abs(p.x); dz=p.z-1.7395; k_=math.exp(-max(((x_-.044)/.030)**2+(dz/.020)**2-.9,0)*1.6)*min(x_/.012,1); p.x=sx_*(x_+k_*((x_-.044)*-.13-.0015)); p.z+=k_*dz*.09; v.co=W.inverted()@p
        if p.z>1.765: p.z=1.765+(p.z-1.765)*.77; v.co=W.inverted()@p
    for i,m in enumerate(o.data.materials):
        n=m.name.split('.')[0].replace('Face_','') if m else ''; o.data.materials[i]=toon(n,pic=n,shade=(.80,.55,.52),flat=True,still=False) if n in ('skin','iris','brow','line','white','mouth') else SCALP if n=='Scalp' else skin
C=V((0,.014,1.775)); hairs=[toon('hair',file=A+'hair_paint.png',shade=(.50,.40,.50),edge=.74)]*3
fade=toon('fade',(.115,.050,.030),shade=(.5,.4,.5),still=True); fade.surface_render_method='BLENDED'; ft=fade.node_tree; fo=next(n for n in ft.nodes if n.type=='OUTPUT_MATERIAL'); fe=fo.inputs[0].links[0].from_socket; uvn=ft.nodes.new('ShaderNodeUVMap'); sx=ft.nodes.new('ShaderNodeSeparateXYZ'); pw=ft.nodes.new('ShaderNodeMath'); pw.operation='POWER'; pw.inputs[1].default_value=1.3; tr=ft.nodes.new('ShaderNodeBsdfTransparent'); mx=ft.nodes.new('ShaderNodeMixShader'); ft.links.new(uvn.outputs[0],sx.inputs[0]); ft.links.new(sx.outputs[1],pw.inputs[0]); ft.links.new(pw.outputs[0],mx.inputs[0]); ft.links.new(tr.outputs[0],mx.inputs[1]); ft.links.new(fe,mx.inputs[2]); ft.links.new(mx.outputs[0],fo.inputs[0])
sun=bpy.data.objects.new('sun',bpy.data.lights.new('sun','SUN')); sun.data.energy=3; sun.data.angle=0; s.collection.objects.link(sun)
w=bpy.data.worlds.new('w'); s.world=w; w.use_nodes=True; w.node_tree.nodes['Background'].inputs[0].default_value=(.42,.50,.58,1); w.node_tree.nodes['Background'].inputs[1].default_value=1
cam=bpy.data.objects.new('c',bpy.data.cameras.new('c')); s.collection.objects.link(cam); s.camera=cam; cam.data.type='ORTHO'; cam.data.ortho_scale=.43; s.view_settings.view_transform='Standard'; s.render.resolution_x=s.render.resolution_y=size
for eng in ('BLENDER_EEVEE','BLENDER_EEVEE_NEXT'):
    try: s.render.engine=eng; break
    except TypeError: pass
K=1.94
e_=s.eevee; print('LOOK shadows',getattr(e_,'use_shadows',None),sun.data.use_shadow,getattr(sun.data,'shadow_maximum_resolution',None))
if hasattr(e_,'use_shadows'): e_.use_shadows=True
sun.data.use_shadow=True; sun.data.shadow_maximum_resolution=.0003; sun.data.shadow_filter_radius=0
for n,g in enumerate(styles):
    was=set(s.objects); bpy.ops.import_scene.gltf(filepath=g); new=[o for o in s.objects if o not in was]
    for j,o in enumerate([o for o in new if o.type=='MESH']):
        M=o.matrix_world.copy(); o.parent=None; o.data.transform(M); o.matrix_world.identity(); me=o.data
        for v in me.vertices: v.co=V((v.co.x*K,v.co.y*K,(v.co.z+.5)*K))
        import bmesh; b=bmesh.new(); b.from_mesh(me); bmesh.ops.remove_doubles(b,verts=b.verts,dist=1e-5); bmesh.ops.recalc_face_normals(b,faces=b.faces); b.to_mesh(me); b.free()
        if me.has_custom_normals: bpy.context.view_layer.objects.active=o; bpy.ops.mesh.customdata_custom_splitnormals_clear()
        for p in me.polygons: p.use_smooth=True; p.material_index=0
        me.materials.clear()
        if 'fade' in o.name: me.materials.append(fade); o.visible_shadow=False; continue
        me.materials.append(hairs[j*7%3]); me.materials.append(ink); me.shade_smooth() if hasattr(me,"shade_smooth") else None; q=o.modifiers.new('line','SOLIDIFY'); q.thickness=.0011; q.offset=1; q.use_flip_normals=True; q.material_offset=1; q.use_rim=False
    face=next(o for o in s.objects if o.name.startswith('Face')); im_=bake(face,[o for o in new if o.type=='MESH' and 'fade' not in o.name]); sm=next(m for m in face.data.materials if m.name.split('.')[0]=='skin')
    def mk(q): c=q.nodes.new('ShaderNodeTexImage'); c.image=im_; return c.outputs[0]
    times(sm,mk)
    def ch(name,k_,lo,hi,flip=False):      # one channel of the game's own face pictures, as a mask from lo to hi
        def f(q):
            c=q.nodes.new('ShaderNodeTexImage'); c.image=bpy.data.images.load(G+name,check_existing=True); c.image.colorspace_settings.name='Non-Color'; c.image.alpha_mode='CHANNEL_PACKED'; z=q.nodes.new('ShaderNodeSeparateColor'); q.links.new(c.outputs[0],z.inputs[0]); r_=q.nodes.new('ShaderNodeMapRange'); q.links.new(z.outputs[k_],r_.inputs[0]); r_.inputs[1].default_value=lo; r_.inputs[2].default_value=hi; r_.inputs[3].default_value=1. if flip else 0.; r_.inputs[4].default_value=0. if flip else 1.; return r_.outputs[0]
        return f
    def tint(col,mask): times(sm,mask); x=[n for n in sm.node_tree.nodes if n.type=='MIX' and n.blend_type=='MULTIPLY'][-1]; x.inputs[7].default_value=(*col,1)
    tint((.30,.13,.12),ch('face_form.png',2,.10,.75))      # drawn lines: mouth, nose, lids
    tint((.80,.53,.50),ch('face_form.png',0,.08,.22))      # painted shade: under the nose and the lower lip
    def nk(q): g=q.nodes.new('ShaderNodeNewGeometry'); z=q.nodes.new('ShaderNodeSeparateXYZ'); u=q.nodes.new('ShaderNodeMath'); u.operation='GREATER_THAN'; u.inputs[1].default_value=1.0; q.links.new(g.outputs['Position'],z.inputs[0]); q.links.new(z.outputs[2],u.inputs[0]); return u.outputs[0]
    times(skin,nk)
    for i,az in enumerate((0,40,90,180)):
        r=math.radians(az); v=V((math.sin(r),-math.cos(r),.05)); cam.location=V((0,.02,1.75))+v*3; cam.rotation_euler=v.to_track_quat('Z','Y').to_euler(); L_=V((math.sin(r-.45),-math.cos(r-.45),1.0)).normalized(); sun.rotation_euler=L_.to_track_quat('Z','Y').to_euler(); [setattr(v_.inputs[k_],'default_value',L_[k_]) for v_ in SUNS for k_ in range(3)]; s.render.filepath=f'{out}/t{n}_{i}.png'; bpy.ops.render.render(write_still=True)
    [bpy.data.objects.remove(o,do_unlink=True) for o in new]
print('LOOK done')
