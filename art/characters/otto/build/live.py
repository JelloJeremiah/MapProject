"""Otto's hair live in the open Blender, through the Blender MCP. In execute_blender_code:
    ns = {'__file__': r'<project>/art/characters/otto/build/live.py'}; exec(open(ns['__file__'], encoding='utf-8').read(), ns); e = ns['start'](); ns['build'](e); ns['front'](); ns['sides']()
start() makes a scene of its own with his face, build() runs hair.py again (2 seconds; repeat it after every change there), front() saves work/f_now.png
in exactly the frame of the front picture (1200 x 1684, here half size), so the two can be laid over each other, and sides() saves work/s0.png to s3.png."""
import bpy, math, numpy as np, os, re
G=os.path.abspath(os.path.join(os.path.dirname(os.path.abspath(__file__)),'../../../..')).replace('\\','/'); S_=G+'/art/characters/otto/work'
def start():
    """An empty scene of its own with his face, and the tools of hair.py."""
    sc=bpy.data.scenes.get('Otto hair') or bpy.data.scenes.new('Otto hair'); bpy.context.window.scene=sc
    for o in list(sc.collection.all_objects): bpy.data.objects.remove(o)
    f=G+'/art/characters/otto/build/hair.py'; t=open(f,encoding='utf8').read(); e={'GAME':G,'W_':S_}; exec(compile(t[:t.index('def by_hand')],f,'exec'),e); e['SHELL']=(list(e['parts']),list(e['SHADES']))
    bpy.ops.import_scene.gltf(filepath=G+'/characters/base_man/body.glb')
    for o in list(sc.collection.all_objects):
        if o.type!='MESH' or o.name.startswith(('Hair','Metal')): o.hide_viewport=o.hide_render=True; continue
        for s in o.material_slots:
            m=s.material; k={'Face_skin':'skin','Face_iris':'iris','Face_white':'white','Face_brow':'brow','Face_line':'line','Face_mouth':'mouth'}.get(m.name.split('.')[0])
            if k: m.use_nodes=True; n=m.node_tree.nodes.new('ShaderNodeTexImage'); n.image=bpy.data.images.load(G+f'/characters/otto/{k}.png',check_existing=True); m.node_tree.nodes.active=n
            m.diffuse_color=(.80,.62,.52,1)
    c=bpy.data.objects.new('Eye',bpy.data.cameras.new('Eye')); sc.collection.objects.link(c); sc.camera=c; c.data.type='ORTHO'
    sc.render.engine='BLENDER_WORKBENCH'; d=sc.display.shading; d.light='STUDIO'; d.color_type='TEXTURE'; d.show_cavity=True; d.cavity_type='BOTH'; d.show_object_outline=True; d.background_type='VIEWPORT'; d.background_color=(.85,.87,.88); sc.view_settings.view_transform='Standard'; sc.render.film_transparent=False
    return e
def look(name,az=0,tilt=0,mid=(0,0,1.72),wide=.34,size=(600,760)):
    from mathutils import Vector as V
    sc=bpy.context.scene; c=sc.camera; a,t=math.radians(az),math.radians(tilt); v=V((math.sin(a)*math.cos(t),-math.cos(a)*math.cos(t),math.sin(t))); c.location=V(mid)+v*2; c.rotation_euler=v.to_track_quat('Z','Y').to_euler(); c.data.sensor_fit='HORIZONTAL'; c.data.ortho_scale=wide; sc.render.resolution_x,sc.render.resolution_y=size; sc.render.resolution_percentage=100; sc.render.filepath=f'{S_}/{name}.png'; bpy.ops.render.render(write_still=True)
def build(e,also=''):
    sc=bpy.context.scene; o=bpy.data.objects.get('Otto locks')
    if o: bpy.data.objects.remove(o)
    f=G+'/art/characters/otto/build/hair.py'; q=open(f,encoding='utf8').read(); exec(compile(q[:q.index("print('LOOK hair', len(parts)")],f,'exec'),e)
    P,F,U,M=[],[],[],[]; at=0
    for i,(v,f,u,dark,end) in enumerate(e['parts']):
        a,b,c=v[f[:,0]],v[f[:,1]],v[f[:,2]]; mid=np.repeat(v.reshape(-1,13,3).mean(1),24,0)[:len(f)] if dark==0 else e['C']
        if (((a+b+c)/3-mid)*np.cross(b-a,c-a)).sum()<0: f=f[:,::-1]
        P.append(v); F.append(f+at); at+=len(v); M+=[min(int(e['SHADES'][i][len(v)//2]*5),4)]*len(f)
    me=bpy.data.meshes.new('Otto locks'); me.from_pydata(np.concatenate(P).tolist(),[],np.concatenate(F).tolist()); me.polygons.foreach_set('material_index',M); me.shade_smooth()
    for k in range(5):
        m=bpy.data.materials.get(f'lock{k}') or bpy.data.materials.new(f'lock{k}'); q=1-.17*k; m.diffuse_color=(.36*q,.215*q,.145*q,1); m.roughness=.6; me.materials.append(m)
    o=bpy.data.objects.new('Otto locks',me); sc.collection.objects.link(o); return len(e['parts'])
def front(): k=3807; look('f_now',0,0,((600-598)/k,0,1.705-(842-755)/k),1200/k,(600,842))
def sides(views=((-36,-10),(90,0),(0,-28),(0,45))):
    for i,(a,t) in enumerate(views): look(f's{i}',a,t,(0,.03,1.73),.34,(450,450))
