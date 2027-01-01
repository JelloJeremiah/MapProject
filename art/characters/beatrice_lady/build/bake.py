"""The steps of art/characters/beatrice/build/bake.py for this body. Paint is laid by where each point was on the old figure ('was'), so the picture stays the same."""
import os
_s = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__)))).replace('\\', '/') + '/beatrice/build/bake.py'; _t = open(_s, encoding='utf-8').read(); _a = "at=geo('Position')"; assert _a in _t
exec(compile(_t.replace(_a, "at=(lambda T: (lambda q: (setattr(q, 'attribute_name', 'was'), q.outputs['Vector'])[1])(T.nodes.new('ShaderNodeAttribute')))"), _s, 'exec'))
