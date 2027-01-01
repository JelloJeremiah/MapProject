"""Jericho on Base Lad: the same as jericho_man, whose shape.py holds the numbers for both."""
import os
MINE_ = __file__; _s = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__)))).replace('\\', '/') + '/jericho_man/build/shape.py'
exec(compile(open(_s, encoding='utf-8').read(), _s, 'exec'))
