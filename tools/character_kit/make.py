"""Makes a game character from a four-sided drawing. Run with any Python 3 that has OpenCV and NumPy:

  python make.py check                       what is installed and what is missing
  python make.py start <name> <drawing>      a folder for the character, and the drawing cut into four
  python make.py sculpt <name> [seed]        the 3D shape (needs an NVIDIA card; 2 to 3 minutes)
  python make.py measure <name>              a first guess at joints and colors, in character.json
  python make.py look <name>                 the measuring pictures again, after editing character.json
  python make.py head <name>                 only the face, for checking (15 seconds)
  python make.py build <name>                everything, into characters/<name>/ (1 minute)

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
    if len(a) < 2: print(__doc__); return
    name = a[1]; HERE = f'{GAME}/art/characters/{name}'; W = HERE + '/work'; OUT = f'{GAME}/characters/{name}'
    if not name.replace('_', '').isalnum() or name != name.lower(): stop('names look like kara or old_tom')
    if step == 'start':
        if os.path.exists(HERE + '/character.json'): stop(f'{name} already exists')
        os.makedirs(W, exist_ok=True); open(W + '/.gitignore', 'w').write('*\n'); shutil.copy(a[2], HERE + '/drawing' + os.path.splitext(a[2])[1]); python('1_cut_sheet.py', a[2], W, *a[3:4]); print('Look at', W + '/check_cut.jpg'); return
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
        print('paint'); blender('light.py', HERE); python('sheet.py', W + '/check_paint.jpg', '3', *[f'{W}/p_{i}.png' for i in ('front', 'side', 'back')]); print('skeleton'); os.makedirs(OUT, exist_ok=True); blender('rig.py', HERE, PATHS['animations'], OUT + '/body.glb'); shutil.copy(W + '/paint.png', OUT)
        for k in ('skin', 'mouth', 'iris', 'white', 'brow', 'line'): shutil.copy(f'{W}/face_{k}.png', f'{OUT}/{k}.png')
        if not os.path.exists(f'{OUT}/{name}.tscn'): shutil.copy(KIT + '/character.tscn.txt', f'{OUT}/{name}.tscn')
        if PATHS['godot']:
            godot = lambda: subprocess.run([PATHS['godot'], '--headless', '--path', GAME, '--import'], capture_output=True); godot(); changed = False
            for f in glob.glob(OUT + '/*.png.import'):      # pictures for 3D: packed for the graphics card, with small copies for distance
                t = open(f).read(); n = t.replace('compress/mode=0', 'compress/mode=2').replace('mipmaps/generate=false', 'mipmaps/generate=true').replace('detect_3d/compress_to=1', 'detect_3d/compress_to=0')
                if n != t: open(f, 'w', newline='').write(n); changed = True
            if changed: godot()
        print(f'Done: {name.replace("_", " ").title()} is in the Tab menu, under Character'); return
    print(__doc__)
def python_has_cv2():
    sys.path.append(PATHS['opencv'])
    try: import cv2; return True
    except ImportError: return False
main()
