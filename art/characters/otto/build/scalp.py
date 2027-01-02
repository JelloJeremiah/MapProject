"""Tints the skin under his hairline in characters/otto/skin.png, as art/characters/zeke/build/scalp.py does, starting from the base's plain skin. Run after "make.py outfit otto"."""
import os
_h = os.path.dirname(os.path.dirname(os.path.abspath(__file__))).replace('\\', '/'); _s = os.path.dirname(_h) + '/zeke/build/scalp.py'; _t = open(_s, encoding='utf-8').read()
for a, b in (("H + '/../../../characters/zeke/'", "H + '/../../../characters/otto/'"), ("H + '/skin_no_scalp.png'", "H + '/../../../characters/base_man/skin.png'"), ('TINT = (46, 31, 25)', 'TINT = (62, 40, 30)')): assert a in _t; _t = _t.replace(a, b)
exec(compile(_t, _s, 'exec'))
