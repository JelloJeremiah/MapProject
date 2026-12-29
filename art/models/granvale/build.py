"""Builds Granvale's models in the Blender that is already open, through MCP for Blender's execute_blender_code:
    import runpy; runpy.run_path(r"<this folder>\\build.py")["make"]("shops")
The names are the scripts here: props, vehicles, wreckage, shops, homes, bridge, street, city. Give only=("bar",) to try one
model without saving. Each run replaces that file's models in the scene and says whether any faces lie in the same place."""
import sys, os, runpy, time
HERE = os.path.dirname(os.path.abspath(__file__))
def make(name, only=(), save=True):
    if HERE not in sys.path: sys.path.insert(0, HERE)
    for old in ("kit", "walls", "check", "rooms"): sys.modules.pop(old, None)
    began = time.time(); runpy.run_path(os.path.join(HERE, name + ".py"), dict(ONLY=tuple(only), SAVE=save and not only)); print("took", round(time.time() - began, 1), "s")
