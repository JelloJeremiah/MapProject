import bpy,sys
W=sys.argv[-1]; bpy.ops.wm.read_factory_settings(use_empty=True); bpy.ops.import_scene.gltf(filepath=W+'/base.glb')
for o in bpy.data.objects:
    if o.type=='MESH':
        P=[o.matrix_world@v.co for v in o.data.vertices]; print('OBJ',o.name,len(o.data.vertices),len(o.data.polygons),[round(min(p[i] for p in P),3) for i in range(3)],[round(max(p[i] for p in P),3) for i in range(3)]); 
        print('  MATS',[m.name for m in o.data.materials])
        if o.data.shape_keys: print('  KEYS',[k.name for k in o.data.shape_keys.key_blocks])
for n in('J_Bip_C_Head','J_Bip_C_Neck','J_Adj_L_FaceEye'):
    for a in bpy.data.objects:
        if a.type=='ARMATURE' and n in a.data.bones: print(n,[round(x,3) for x in a.matrix_world@a.data.bones[n].head_local])
for i in bpy.data.images: print('IMG',i.name,tuple(i.size))
bpy.ops.wm.save_as_mainfile(filepath=W+'/base.blend')
