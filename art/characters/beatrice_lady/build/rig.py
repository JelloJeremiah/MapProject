"""art/characters/beatrice/build/rig.py for this body."""
import os
_s = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__)))).replace('\\', '/') + '/beatrice/build/rig.py'; _t = open(_s, encoding='utf-8').read()
_t = _t.replace("G = H + '/gear_unfinished.glb'", 'raise SystemExit')      # shape.py has already put her things where they belong
exec(compile(_t, _s, 'exec'))
