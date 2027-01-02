"""Makes a game character from a four-sided drawing. Run with any Python 3 that has OpenCV and NumPy:

  python make.py check                       what is installed and what is missing
  python make.py start <name> <drawing>      a folder for the character, and the drawing cut into four
  python make.py sculpt <name> [seed]        the 3D shape (needs an NVIDIA card; 2 to 3 minutes)
  python make.py measure <name>              a first guess at joints and colors, in character.json
  python make.py look <name>                 the measuring pictures again, after editing character.json
  python make.py head <name>                 only the face, for checking (15 seconds)
  python make.py build <name>                everything, into characters/<name>/ (1 minute)
  python make.py face <name>                 only the finished face again, after changing "planes" (20 seconds). Works for every character in characters/
  python make.py clothes <name> [colors]     flat, clean cloth instead of the sculpt's smudges (15 seconds). `clothes <name> undo` brings the old picture back
  python make.py fabric <name>               which clothes are woven, and how their threads run, from fabric.json (10 seconds)
  python make.py heads <name> [pictures]     the plain head from four sides, beside pictures to compare with (10 seconds)
  python make.py overlay <name> <picture> front|turned|side <eyes x,y> <chin x,y>
                                             the finished head laid over a drawing, with how far the lines miss (10 seconds). See over_drawing.py
  python make.py skills [names]              other people's modeling skills for Claude Code: what there is, or install some. See get_skills.py
  python make.py live                        a Blender window of its own for Claude to model in, through the MCP add-on
  python make.py dress <name>                a build folder for clean garments, copied from Beatrice's, to change into this character's
  python make.py poses <name>                a rebuilt outfit (art/characters/<name>/build/) in four hard poses, before anything is baked
  python make.py outfit <name>               the rebuilt outfit all the way into the game. Only once shape and poses are right

Everything about a character stays in art/characters/<name>/ and characters/<name>/."""
import sys, os, json, glob, shutil, subprocess, time, urllib.request
KIT = os.path.dirname(os.path.abspath(__file__)).replace('\\', '/'); GAME = os.path.dirname(os.path.dirname(KIT))
PATHS = dict(blender='', comfyui='D:/ComfyUI-3D/ComfyUI_windows_portable', opencv='D:/ComfyUI-3D/opencv', godot='', animations=GAME + '/assets/quaternius/UAL1_Standard.glb')
if os.path.exists(KIT + '/paths.json'): PATHS.update(json.load(open(KIT + '/paths.json', encoding='utf-8')))
def find(key, *places):
    if PATHS[key] and os.path.exists(PATHS[key]): return
    PATHS[key] = next((f for p in places for f in sorted(glob.glob(p), reverse=True)), '') or shutil.which(key) or ''
find('blender', 'C:/Program Files (x86)/Steam/steamapps/common/Blender/blender.exe', 'C:/Program Files/Blender Foundation/Blender 5*/blender.exe', '/Applications/Blender.app/Contents/MacOS/Blender')
find('godot', GAME + '/Godot/*console.exe', GAME + '/Godot_v4*console.exe')
os.environ['OPENCV_FOLDER'] = PATHS['opencv']; os.environ['PYTHONIOENCODING'] = 'utf-8'
def stop(text): print('STOPPED:', text); sys.exit(1)
def python(script, *a):
    if subprocess.run([sys.executable, f'{KIT}/{script}', *a]).returncode: stop(script + ' failed')
def blender(script, *a):
    if not PATHS['blender']: stop('Blender was not found. Put its place in paths.json')
    r = subprocess.run([PATHS['blender'], '-b', '--factory-startup', '--python-exit-code', '1', '-P', f'{KIT}/blender/{script}', '--', *a], capture_output=True, text=True, encoding='utf-8', errors='replace'); lines = r.stdout.split('\n')
    for l in lines:
        if l.startswith(('LOOK', 'BASE')): print(' ', l[5:])
    if r.returncode: print('\n'.join((r.stdout + r.stderr).split('\n')[-25:])); stop(script + ' failed')
def plain_face():
    if os.path.exists(KIT + '/base/face.blend'): return
    f = next((q for q in glob.glob(KIT + '/base/*') if q.endswith(('.vrm', '.glb'))), None)
    if not f: stop('there is no plain face yet. SETUP.md says how to export one from VRoid Studio into tools/character_kit/base/')
    shutil.copy(f, KIT + '/base/face.glb') if not f.endswith('face.glb') else None; blender('base_face.py', KIT, KIT + '/base/face.glb', KIT + '/base')
def server(path, body=None): return json.load(urllib.request.urlopen(urllib.request.Request('http://127.0.0.1:8199' + path, body), timeout=5))
def finish(name, out):
    """Skull, planes, light and, for grown men, face pictures of their own."""
    print('skull, planes and light'); python('finish_head.py', out); here = f'{GAME}/art/characters/{name}'; planes = {}
    if os.path.exists(here + '/character.json'): planes = json.load(open(here + '/character.json', encoding='utf-8')).get('planes', {})
    elif os.path.exists(here + '/planes.json'): planes = json.load(open(here + '/planes.json', encoding='utf-8'))
    if planes.get('like') == 'man': python('face_maps.py', out + '/body.glb', 'man')
    if os.path.exists(here + '/fabric.json'): print('fabric'); python('fabric.py', name)
    if os.path.exists(here + '/hair.json'): print('hair detail'); python('hair_detail.py', out, here + '/hair.json', here + '/work')
    if os.path.exists(here + '/proportions.json'): print('proportions'); python('../../art/characters/bases/reproportion.py', name)      # last: it changes only body.glb and gear.glb, and everything above starts from the unfinished ones
    air = subprocess.run([PATHS['blender'], '-b', '--factory-startup', '-P', KIT + '/hair_air.py', '--', out + '/body.glb'], capture_output=True, text=True, errors='replace').stdout      # does the hair grow out of the head?
    print('\n'.join(l for l in air.splitlines() if l.startswith('AIR')) or 'AIR could not be measured')
def settle(out):
    """Godot's import, with the settings characters need."""
    if not PATHS['godot']: return
    godot = lambda: subprocess.run([PATHS['godot'], '--headless', '--path', GAME, '--import'], capture_output=True); godot(); changed = False
    for f in glob.glob(out + '/*.png.import'):      # pictures for 3D: packed for the graphics card, with small copies for distance
        t = open(f).read(); n = t.replace('mipmaps/generate=false', 'mipmaps/generate=true').replace('detect_3d/compress_to=1', 'detect_3d/compress_to=0')
        if os.path.basename(f).split('.')[0] not in ('face_light', 'face_form', 'shade'): n = n.replace('compress/mode=0', 'compress/mode=2')      # those three are measurements, which packing would spoil
        if n != t: open(f, 'w', newline='').write(n); changed = True
    f = out + '/body.glb.import'; t = open(f).read() if os.path.exists(f) else ''; n = t.replace('force_disable_compression=false', 'force_disable_compression=true')      # or light's own normals are lost
    if n != t: open(f, 'w', newline='').write(n); changed = True
    if changed: godot()
def heads(name, out, pictures):
    w = f'{GAME}/art/characters/{name}/work'; os.makedirs(w, exist_ok=True); open(w + '/.gitignore', 'w').write('*\n'); blender('show_head.py', out, w); python('sheet.py', w + '/check_heads.jpg', '4', *[f'{w}/h_{i}.png' for i in range(7)], *pictures); print('Look at', w + '/check_heads.jpg')
def outfit(name, here, out, only_poses):
    """A body and clothes rebuilt from shape.py, bake.py, paint.py and rig.py in the character's own build folder."""
    b, w = here + '/build', here + '/work'; t0 = [time.time()]
    if not os.path.exists(b + '/shape.py'): stop(f'there is no {b}/shape.py yet. Run: make.py dress {name}')
    os.makedirs(w, exist_ok=True); open(w + '/.gitignore', 'w').write('*\n')
    def say(what): print(f'  {time.time() - t0[0]:5.1f} s  {what}', flush=True); t0[0] = time.time()
    def together(*jobs):      # jobs that do not need each other, side by side
        run = [(j, subprocess.Popen(j, stdout=open(f'{w}/job_{i}.txt', 'w'), stderr=subprocess.STDOUT)) for i, j in enumerate(jobs)]; codes = [p.wait() for _, p in run]
        for i, c in enumerate(codes):
            if c: print(open(f'{w}/job_{i}.txt', errors='replace').read()[-1500:]); stop('a step failed')
    B = [PATHS['blender'], '-b', '--factory-startup', '--python-exit-code', '1']; O = B + [w + '/outfit.blend', '-P']
    together(B + ['-P', b + '/bake.py', '--', 'layout']); say('shape')
    if only_poses: together(O + [KIT + '/blender/pose_look.py', '--', w]); say('poses'); print('Look at', w + '/check_poses.png'); return
    M = O + [b + '/bake.py', '--', 'maps']; together(M + ['Body', 'at', 'facing'], M + ['Body', 'tint', 'tag', 'along'], M + ['Body', 'ao'], *[M + [k, 'at', 'facing', 'tint', 'tag', 'along', 'ao'] for k in ('Metal', 'Skin')]); say('maps')
    together(*[[sys.executable, b + '/paint.py', k] for k in ('cloth', 'skin', 'metal')], O + [b + '/rig.py']); say('paint and skeleton')
    finish(name, out); say('light'); settle(out); say('import into the game')
def awake():
    try: server('/system_stats'); return True
    except OSError: return False
def main():
    a = sys.argv[1:]
    if not a: print(__doc__); return
    step = a[0]
    if step == 'check':
        models = PATHS['comfyui'] + '/ComfyUI/models'
        for what, ok in (('Blender 5', PATHS['blender']), ('Godot', PATHS['godot']), ('OpenCV', python_has_cv2()), ('shared animations', os.path.exists(PATHS['animations'])), ('plain face', glob.glob(KIT + '/base/face.*')), ('sculptor (ComfyUI)', os.path.exists(models)), ('sculptor models', len(glob.glob(models + '/**/trellis_2_*', recursive=True)) >= 3)): print('ok     ' if ok else 'MISSING', what)
        return
    if step == 'skills': python('get_skills.py', *a[1:]); return
    if step == 'live': subprocess.run([PATHS['blender'], '--online-mode', '-P', KIT + '/blender/live.py']); return
    if len(a) < 2: print(__doc__); return
    name = a[1]; HERE = f'{GAME}/art/characters/{name}'; W = HERE + '/work'; OUT = f'{GAME}/characters/{name}'
    if not name.replace('_', '').isalnum() or name != name.lower(): stop('names look like kara or old_tom')
    if step == 'start':
        if os.path.exists(HERE + '/character.json'): stop(f'{name} already exists')
        os.makedirs(W, exist_ok=True); open(W + '/.gitignore', 'w').write('*\n'); shutil.copy(a[2], HERE + '/drawing' + os.path.splitext(a[2])[1]); python('1_cut_sheet.py', a[2], W, *a[3:4]); print('Look at', W + '/check_cut.jpg'); return
    if step in ('build', 'clothes') and os.path.exists(HERE + '/build'): stop(f'{name} has clean garments, and this would put the old sculpt back. Use: make.py outfit {name}')
    if step == 'clothes':
        now, first = OUT + '/paint.png', HERE + '/paint_unfinished.png'
        if not os.path.exists(now): stop(f'{name} has no paint.png')
        if a[2:] == ['undo']:
            if not os.path.exists(first): stop('nothing to undo')
            shutil.copy(first, now); os.remove(first)
        else:
            if not os.path.exists(first): shutil.copy(now, first)
            python('clean_clothes.py', first, now, *a[2:3], *([HERE + '/clothes.json', OUT + '/body.glb'] if os.path.exists(HERE + '/clothes.json') else []))
        settle(OUT); return
    if step == 'dress':
        if os.path.exists(HERE + '/build'): stop(f'{name} already has a build folder')
        if not os.path.exists(HERE + '/body_unfinished.glb'): stop(f'run "make.py build {name}" first: the garments go on its skeleton')
        shutil.copytree(GAME + '/art/characters/beatrice/first', HERE + '/build', ignore=shutil.ignore_patterns('__pycache__', '*.glb')); print(f'Now change the tables in {HERE}/build/shape.py, then: make.py poses {name}'); return
    if step == 'fabric':
        if not os.path.exists(HERE + '/fabric.json'): stop('write ' + HERE + '/fabric.json first. The top of fabric.py says how')
        python('fabric.py', name); settle(OUT); return
    if step in ('outfit', 'poses'): outfit(name, HERE, OUT, step == 'poses'); return
    if step in ('face', 'heads'):
        if not os.path.exists(OUT + '/body.glb'): stop(f'{name} is not in the game yet')
        if step == 'face': finish(name, OUT); settle(OUT)
        heads(name, OUT, a[2:]); return
    if step == 'overlay':
        if len(a) < 6: stop('say which picture, which view, and where eyes and chin are. The top of over_drawing.py explains it')
        if not os.path.exists(OUT + '/body.glb'): stop(f'{name} is not in the game yet')
        os.makedirs(W, exist_ok=True); open(W + '/.gitignore', 'w').write('*\n'); body = OUT + '/body.glb'
        if not os.path.exists(W + '/marks.json') or os.path.getmtime(W + '/marks.json') < os.path.getmtime(body): blender('show_head.py', OUT, W)
        python('over_drawing.py', W, *a[2:]); return
    if not os.path.exists(W): os.makedirs(W); open(W + '/.gitignore', 'w').write('*\n')
    if step == 'sculpt':
        C = PATHS['comfyui']; seed = a[2] if len(a) > 2 else '123'; mine = None
        if not os.path.exists(C): stop('the sculptor is not installed on this computer. SETUP.md says how, or someone who has it can make sculpt.glb')
        if not awake():
            print('starting the sculptor...'); mine = subprocess.Popen([C + '/python_embeded/python.exe', '-s', 'ComfyUI/main.py', '--windows-standalone-build', '--listen', '127.0.0.1', '--port', '8199', '--disable-auto-launch', '--disable-api-nodes'], cwd=C, stdout=open(W + '/sculptor.log', 'w'), stderr=subprocess.STDOUT); t = time.time()
            while not awake():
                if mine.poll() is not None or time.time() - t > 240: mine.kill(); stop('the sculptor did not start; see ' + W + '/sculptor.log')
                time.sleep(2)
        try:
            shutil.copy(W + '/front.png', f'{C}/ComfyUI/input/kit_{name}.png'); t = time.time(); python('2_sculpt.py', KIT + '/sculpt_workflow.json', f'kit_{name}.png', 'kit_' + name, '1024', '200000', '4096', seed)
            made = [f for f in glob.glob(f'{C}/ComfyUI/output/3d/kit_{name}_*.glb') if os.path.getmtime(f) > t - 5]
        finally:
            if mine: mine.terminate()
        if not made: stop('nothing was made; see ' + W + '/sculptor.log')
        shutil.copy(max(made, key=os.path.getmtime), HERE + '/sculpt.glb'); print('made', HERE + '/sculpt.glb'); return
    if not os.path.exists(HERE + '/sculpt.glb'): stop('no sculpt.glb yet')
    if step in ('measure', 'look'): blender('measure.py', HERE, 'open' if step == 'measure' else 'again', name.replace('_', ' ').title()); python('overlay.py', HERE); print('Look at', W + '/check_body.jpg and check_head.jpg'); return
    if step in ('head', 'build'):
        plain_face(); print('face'); python('face_pictures.py', HERE); blender('head.py', HERE); python('sheet.py', W + '/check_face.jpg', '3', *[f'{W}/n_{i}.png' for i in range(6)]); print('Look at', W + '/check_face.jpg')
        if step == 'head': return
        print('paint'); blender('light.py', HERE); python('sheet.py', W + '/check_paint.jpg', '3', *[f'{W}/p_{i}.png' for i in ('front', 'side', 'back')]); print('skeleton'); os.makedirs(OUT, exist_ok=True); blender('rig.py', HERE, PATHS['animations'], OUT + '/body.glb'); shutil.copy(W + '/paint.png', OUT); [os.remove(f) for f in glob.glob(HERE + '/paint_unfinished.png')]
        for k in ('skin', 'mouth', 'iris', 'white', 'brow', 'line'): shutil.copy(f'{W}/face_{k}.png', f'{OUT}/{k}.png')
        finish(name, OUT)
        if not os.path.exists(f'{OUT}/{name}.tscn'): shutil.copy(KIT + '/character.tscn.txt', f'{OUT}/{name}.tscn')
        settle(OUT); heads(name, OUT, [])
        print(f'Done: {name.replace("_", " ").title()} is in the Tab menu, under Character'); return
    print(__doc__)
def python_has_cv2():
    sys.path.append(PATHS['opencv'])
    try: import cv2; return True
    except ImportError: return False
main()
