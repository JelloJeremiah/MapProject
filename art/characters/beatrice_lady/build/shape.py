"""Beatrice on Base Lady: the same as beatrice_woman, whose shape.py holds the numbers for both."""
import os
MINE_ = __file__; _s = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__)))).replace('\\', '/') + '/beatrice_woman/build/shape.py'
exec(compile(open(_s, encoding='utf-8').read(), _s, 'exec'))
