"""Worn edges for Granvale's own models, found by themselves (../town/edges.py says how). The models stay exactly as they are:
each script here is run again in memory, and only the strips are saved, as maps/granvale/models/<name>_edges.glb.
    <blender> -b --factory-startup -P art/models/granvale/worn.py -- homes shops street bridge vehicles wreckage
Run it after building any of them again; several can run side by side. Every strip is measured against the model the game has:
a model that is not the same any more gets no strips, and is named."""
import sys, os, runpy, time, io, contextlib
HERE = os.path.dirname(os.path.abspath(__file__)); TOWN = os.path.join(HERE, "..", "town"); OUT = os.path.abspath(os.path.join(HERE, "..", "..", "..", "maps", "granvale", "models"))
sys.path.insert(0, HERE)
import bpy, importlib.util
from mathutils.bvhtree import BVHTree
spec = importlib.util.spec_from_file_location("town_edges", os.path.join(TOWN, "edges.py")); town = importlib.util.module_from_spec(spec); spec.loader.exec_module(town)
NEAR = .008 # A strip lies 5 mm in front of its wall.


def in_game(name):
    """The models of a file as the game has them, by name."""
    before = set(bpy.data.objects)
    with contextlib.redirect_stdout(io.StringIO()): bpy.ops.import_scene.gltf(filepath=os.path.join(OUT, name + ".glb"))
    found = {}
    for o in set(bpy.data.objects) - before:
        if o.type == "MESH": w = o.matrix_world; found[o.name.split(".")[0]] = BVHTree.FromPolygons([w @ v.co for v in o.data.vertices], [tuple(p.vertices) for p in o.data.polygons])
    for o in set(bpy.data.objects) - before: bpy.data.objects.remove(o)
    return found


def make(name):
    began = time.time(); bpy.ops.wm.read_factory_settings(use_empty=True)
    for old in ("kit", "walls", "check", "rooms"): sys.modules.pop(old, None)
    import kit
    def strips(_name, save=True):
        game = in_game(name); done = []
        for m in kit.models:
            o = m.finish(); o.name = m.name; e = town.lay(o, m, kit.LOOKS)
            if e is None: continue
            tree = game.get(m.name); off = [v for v in e.data.vertices if tree is None or tree.find_nearest(v.co, NEAR)[0] is None]
            if len(off) > len(e.data.vertices) * .002: print("NOT THE SAME", m.name, len(off), "of", len(e.data.vertices), "corners lie off the model in the game"); continue
            done.append(e)
        bpy.ops.object.select_all(action="DESELECT"); [e.select_set(True) for e in done]
        if done:
            with contextlib.redirect_stdout(io.StringIO()): bpy.ops.export_scene.gltf(filepath=os.path.join(OUT, name + "_edges.glb"), use_selection=True, export_format="GLB", export_materials="PLACEHOLDER", export_vertex_color="ACTIVE", export_all_vertex_colors=False, export_animations=False)
        print("SAVED", name + "_edges", len(done), "of", len(kit.models), "models, took", round(time.time() - began, 1), "s")
    kit.export = strips
    words, sys.argv = sys.argv, [name] # Some of the scripts read them too.
    runpy.run_path(os.path.join(HERE, name + ".py"), dict(ONLY=(), SAVE=False)); sys.argv = words


if __name__ == "__main__":
    for word in list(sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []): make(word)
