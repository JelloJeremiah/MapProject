"""Turns a picture into a 3D model with TRELLIS.2 in ComfyUI, running on port 8199. make.py does all this.
The picture goes in ComfyUI's input folder: the character on plain black, whole, with no straight cut edges.
Usage: 2_sculpt.py workflow.json <picture> <name> <detail 1024> <triangles> <texture size> <seed>"""
import json,sys,time,urllib.request as u
tpl,image,tag,res,tris,tex,seed=sys.argv[1:8]; H='http://127.0.0.1:8199'
d=json.load(open(tpl,encoding='utf8')); N={n['id']:n for n in d['nodes']}; L={l[0]:l for l in d['links']}
RE={(314,0):(299,0),(315,0):(299,1),(318,0):(40,0),(302,0):(122,0),(312,0):(122,0),(164,0):(147,0),(207,0):(147,1),(208,0):(147,2)}
SKIP={'occlusion','normal_map'}
out={}
def add(i):
    if str(i) in out: return
    n=N[i]; x={}; out[str(i)]={'class_type':n['type'],'inputs':x}
    vals=list(n.get('widgets_values') or []); info=json.load(u.urlopen(H+'/api/object_info/'+n['type'],timeout=30))[n['type']]
    def fill(spec,pre=''):
        for part in ('required','optional'):
            for name,v in (spec.get(part) or {}).items():
                kind=v[0]; opt=v[1] if len(v)>1 else {}
                if not(isinstance(kind,list) or kind in('INT','FLOAT','STRING','BOOLEAN','COMBO') or 'DYNAMICCOMBO' in kind) or opt.get('forceInput') or not vals: continue
                x[pre+name]=val=vals.pop(0)
                if opt.get('control_after_generate') and vals and vals[0] in('fixed','randomize','increment','decrement'): vals.pop(0)
                if 'DYNAMICCOMBO' in kind:
                    for o in opt['options']:
                        if o['key']==val: fill(o['inputs'],pre+name+'.')
    fill(info['input'])
    if vals: print('left over',n['type'],vals)
    for p in n.get('inputs',[]):
        if p.get('link') in L and p['name'] not in SKIP:
            s=(L[p['link']][1],L[p['link']][2])
            while s in RE: s=RE[s]
            x[p['name']]=[str(s[0]),s[1]]; add(s[0])
add(260); out['999']={'class_type':'SaveGLB','inputs':{'mesh':['260',0],'filename_prefix':'3d/'+tag}}
g=lambda i:out[str(i)]['inputs']
def put(i,old,new):
    k=[a for a,b in g(i).items() if b==old and not isinstance(b,list)]; assert k,(i,old,g(i)); g(i)[k[0]]=new
put(122,'viking_wolf_rune_axe.png',image); put(15,'dino_v3_L_naf_fp32.safetensors','dino_v3_vit_l.safetensors')
put(94,1536,int(res)); put(186,700000,int(tris)); put(288,4096,int(tex))
for k in (3,18,23,12):
    for a in g(k):
        if a in('seed','noise_seed'): g(k)[a]=int(seed)
def call(p,b=None): return json.load(u.urlopen(u.Request(H+p,json.dumps(b).encode() if b else None,{'Content-Type':'application/json'}),timeout=30))
try: open(__file__+'.json','w').write(json.dumps(out,indent=1)); r=call('/api/prompt',{'prompt':out})
except u.HTTPError as e: print('REJECTED',e.read().decode()[:3000]); sys.exit(1)
pid=r['prompt_id']; t=time.time()
while True:
    h=call('/api/history/'+pid)
    if pid in h: break
    time.sleep(3)
s=h[pid]['status']; print(s['status_str'],round(time.time()-t),'s')
for m in s['messages']:
    if m[0]=='execution_error': print(m[1]['node_type'],m[1]['exception_message'][:1500])
print(json.dumps(h[pid]['outputs'])[:800])
