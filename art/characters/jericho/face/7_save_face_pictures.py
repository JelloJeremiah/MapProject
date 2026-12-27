import bpy,sys
W=sys.argv[-1]; bpy.ops.wm.open_mainfile(filepath=W+'/v1.blend')
for m in bpy.data.objects['Face'].data.materials:
    im=[n.image for n in m.node_tree.nodes if n.type=='TEX_IMAGE' and n.image]; k=next(v for q,v in dict(EyeIris='iris',Eyeline='line',FaceBrow='brow',Face_00='skin',EyeWhite='white',Highlight='high',FaceMouth='mouth').items() if q in m.name); print(k,[(i.name,tuple(i.size)) for i in im])
    i=im[0]; i.filepath_raw=f'{W}/src_{k}.png'; i.file_format='PNG'; i.save()
i=[n.image for n in bpy.data.objects['Body'].data.materials[0].node_tree.nodes if n.type=='TEX_IMAGE' and n.image][0]; print('body',i.name)
