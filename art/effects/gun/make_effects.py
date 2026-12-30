"""Writes the effects of Jericho's gun for Effekseer and lets the Effekseer editor turn them into effects/gun/<name>.efkefc.
Run (3 seconds): python make_effects.py C:/path/to/Effekseer/Tool/bin/Effekseer.exe [names]
The editor is free: https://github.com/effekseer/Effekseer/releases, version 1.80.7 to match addons/effekseer.
Any .efkefc can also be opened and changed in that editor by hand, but running this again writes over it.

Each effect is a list of layers made by `n(...)`. Times are in frames (60 a second), lengths in metres, speeds in metres per frame.
(a, b) means anywhere between the two. Muzzles and flights look along -Z. Impacts stand on what was hit, which lies flat below them (+Y is away from it)."""
import os, subprocess, sys
from concurrent.futures import ThreadPoolExecutor
HERE = os.path.dirname(os.path.abspath(__file__)); OUT = os.path.normpath(os.path.join(HERE, '..', '..', '..', 'effects', 'gun'))
ADD, MIX = 2, 1                                   # Light added on top, or paint laid over
FACE, UP, FLAT, TURNS, ALONG = 0, 1, 2, 3, 4      # Faces the viewer; stands upright; lies as it is; faces the viewer and may roll; points where it flies
FREE, HELD = 1, 2                                 # Stays in the world once made, or keeps moving with the shot
OUTBURST, EVEN, GATHER = (30, -30), (0, 0), (-30, 30)

def tag(name, *inner): return '<%s>%s</%s>' % (name, ''.join(str(i) for i in inner), name)
def span(v):
    a, b = v if isinstance(v, (tuple, list)) else (v, v); a, b = min(a, b), max(a, b); return tag('Center', (a + b) / 2) + tag('Max', b) + tag('Min', a)
def whole(v): a, b = v if isinstance(v, tuple) else (v, v); return tag('Center', (a + b) // 2) + tag('Max', b) + tag('Min', a)
def xyz(v): return ''.join(tag(k, span(q)) for k, q in zip('XYZ', v))
def rgba(c): return ''.join(tag(k, whole(q if isinstance(q, tuple) else int(q))) for k, q in zip('RGBA', c))
def dye(hexa, a=255): return (int(hexa[:2], 16), int(hexa[2:4], 16), int(hexa[4:6], 16), a)

def n(name, pic=None, count=1, life=(20, 30), every=.01, when=0, spot=None, ball=None, circle=None, vel=None, acc=None, roll=None, spin=None, tilt=None, turn=None,
      size=1, grow=None, ease=OUTBURST, wide=1, tall=1, color='ffffff', to=None, alpha=255, fade=(0, 0), blend=ADD, bill=FACE, sheet=None, glow=1, hold=HELD, track=None, swirl=None, drag=0, order=0, kids=()):
    """One layer. `spot` is where bits start (x, y, z), `ball` (radius) or `circle` (radius, around Y) spread them. `grow` = (from, to) in size. `sheet`: 'life' plays a sheet of 16
    once, 'any' picks one of 16, (first, many) picks among some. `fade` = frames to come and go. `track` = (front, middle, back) widths of a ribbon through all bits. `swirl` = strength of eddies."""
    a, b = life if isinstance(life, tuple) else (life, life); common = tag('MaxGeneration', tag('Value', 1 if count is None else count), tag('Infinite', 'True') if count is None else '')
    common += tag('LocationEffectType', hold) + tag('RotationEffectType', hold) + tag('ScaleEffectType', hold) + tag('Life', whole((int(a), int(b)))) + tag('Generation', tag('GenerationTime', span(every)), tag('GenerationTimeOffset', span(when)))
    x = tag('CommonValues', common) + tag('LocationValues', tag('Type', 1), tag('PVA', tag('Location', xyz(spot or (0, 0, 0))), tag('Velocity', xyz(vel or (0, 0, 0))), tag('Acceleration', xyz(acc or (0, 0, 0)))))
    fields = []
    if swirl: fields.append(tag('Type', 1) + tag('Power', swirl) + tag('Turbulence', tag('FieldScale', 1.6)))
    if drag: fields.append(tag('Type', 7) + tag('Power', drag))
    if fields: x += tag('LocationAbsValues', *(tag('LocalForceField%d' % (i + 1), f) for i, f in enumerate(fields)))
    if ball is not None: x += tag('GenerationLocationValues', tag('EffectsRotation', 'True'), tag('Type', 1), tag('Sphere', tag('Radius', span(ball)), tag('RotationX', span((-180, 180))), tag('RotationY', span((-180, 180)))))
    if circle is not None: x += tag('GenerationLocationValues', tag('EffectsRotation', 'True'), tag('Type', 3), tag('Circle', tag('AxisDirection', 1), tag('Division', max(count or 24, 8)), tag('Radius', span(circle)), tag('AngleStart', span(0)), tag('AngleEnd', span(360)), tag('AngleNoize', span((-20, 20)))))
    x += tag('RotationValues', tag('Type', 1), tag('PVA', tag('Rotation', xyz((tilt or 0, turn or 0, roll or 0))), tag('Velocity', xyz(spin if isinstance(spin, tuple) and len(spin) == 3 else (0, 0, spin or 0)))))
    f, t = grow or (1, 1); lo, hi = size if isinstance(size, tuple) else (size, size); both = lambda k, m: (lo * k * m, hi * k * m)
    x += tag('ScalingValues', tag('Type', 2), tag('Easing', tag('Start', xyz((both(f, wide), both(f, tall), both(f, 1)))), tag('End', xyz((both(t, wide), both(t, tall), both(t, 1)))), tag('StartSpeed', ease[0]), tag('EndSpeed', ease[1])))
    c, d = (dye(q) if isinstance(q, str) else q for q in (color, to or color)); c, d = (*c[:3], alpha), (*d[:3], alpha)
    look = tag('Material', 0) + tag('EmissiveScaling', glow) + (tag('ColorTexture', 'pictures/%s.png' % pic) if pic else '') + tag('AlphaBlend', blend) + tag('Wrap', 1)
    if fade[0]: look += tag('FadeInType', 1) + tag('FadeIn', tag('Frame', fade[0]))
    if fade[1]: look += tag('FadeOutType', 1) + tag('FadeOut', tag('Frame', fade[1]))
    if sheet:
        first = whole((0, 0) if sheet == 'life' else (8, 8) if sheet == 'boil' else (0, 15) if sheet == 'any' else (sheet[0], sheet[0] + sheet[1] - 1)); cell = SIZES[pic] // 4
        look += tag('UV', 2) + tag('UVAnimation', tag('AnimationParams', tag('Size', tag('X', cell), tag('Y', cell)), tag('FrameLength', tag('Value', max(1, round((a + b) / 2 / 16)) if sheet == 'life' else 4 if sheet == 'boil' else 9999)), tag('FrameCountX', 4), tag('FrameCountY', 4), tag('LoopType', 0), tag('StartSheet', first)))
    x += tag('RendererCommonValues', look); paint = tag('Start', rgba(c)) + tag('End', rgba(d))
    if pic is None: x += tag('DrawingValues', tag('Type', 0))
    elif track:
        def sides(which, k): return tag('TrackColor' + which, tag('Type', 0), tag('Fixed', *(tag(q, int(v)) for q, v in zip('RGBA', (*c[:3], alpha * k)))))
        x += tag('DrawingValues', tag('Type', 6), tag('Track', *(tag('TrackSize%s_Fixed' % w, v) for w, v in zip(('For', 'Middle', 'Back'), track))), *(sides(w, k) for w, k in (('Left', 0), ('LeftMiddle', .6), ('Center', 1), ('CenterMiddle', 1), ('Right', 0), ('RightMiddle', .6))))
    else: x += tag('DrawingValues', tag('Type', 2), tag('ColorAll', tag('Type', 2), tag('Easing', paint)), tag('Sprite', tag('Billboard', bill)))
    x += tag('DepthValues', tag('DrawingPriority', order))
    return tag('Node', tag('IsRendered', 'True' if pic else 'False'), x, tag('Name', name), tag('Children', *kids))
SIZES = {**{k: 1024 for k in ('puff_fire', 'puff_smoke', 'puff_dust', 'puff_frost', 'puff_wind', 'puff_poison', 'puff_dark', 'flame_fire', 'flame_dark', 'arcs', 'slash')}, **{k: 512 for k in ('chips_rock', 'chips_ice', 'drops')}}
ANY = (-180, 180)

# --- Shared by all: what makes a shot heavy -----------------------------------------------------------------------
def muzzle(core, edge, vent, size=1.):
    """The flash at the barrel: a star for three frames, a tongue forward, two jets out of the ports at the sides, and the smoke that hangs afterward."""
    return [
        n('pop', 'glow', 2, 5, size=.95 * size, grow=(.7, 1.15), color=edge, alpha=170, fade=(0, 4), glow=1.6),
        n('star', 'star', 2, (3, 5), size=(.42 * size, .62 * size), grow=(.6, 1.1), roll=ANY, color=core, to=edge, fade=(0, 2), glow=2.6),
        n('tongue', 'streak', 7, (4, 7), vel=((-.012, .012), (-.012, .012), (-.10, -.05)), spot=(0, 0, -.12), size=(.30 * size, .55 * size), wide=.42, tall=1.5, grow=(.7, 1.2), bill=ALONG, color=core, to=edge, fade=(0, 4), glow=2.2),
        *(n('port', 'streak', 3, (4, 6), spot=(s * .03, .01, .05), vel=((s * .02, s * .05), (.0, .02), (-.01, .01)), size=(.14 * size, .24 * size), wide=.4, tall=1.3, bill=ALONG, color=core, to=edge, fade=(0, 3), glow=1.8) for s in (-1, 1)),
        n('smoke', vent, 5, (26, 44), when=(1, 3), spot=((-.02, .02), (-.02, .02), (-.25, 0)), vel=((-.004, .004), (.002, .008), (-.035, -.008)), acc=(0, .00006, .0005), size=(.20 * size, .36 * size), grow=(.5, 1.3), roll=ANY, spin=(-.6, .6), blend=MIX, sheet='life', alpha=215, fade=(0, 12), bill=TURNS)]
def sparks(count, colors, speed=(.05, .20), size=(.16, .34), life=(18, 40), fall=-.0055, when=0, glow=2.4, thin=.16):
    v = speed[1]; return n('sparks', 'streak', count, life, when=when, ball=.15, vel=((-v * .8, v * .8), speed, (-v * .8, v * .8)), acc=(0, fall, 0), size=size, wide=thin, tall=1.2, grow=(1, .35), ease=EVEN, bill=ALONG, color=colors[0], to=colors[1], fade=(0, 8), glow=glow)
def ground_ring(color, size, life=16, alpha=230, when=0, glow=1.5, blend=ADD, pic='ring', grow=(.12, 1)): return n('ring', pic, 1, life, when=when, spot=(0, .06, 0), tilt=90, turn=0, roll=ANY, size=size, grow=grow, color=color, alpha=alpha, fade=(0, int(life * .7)), bill=FLAT, blend=blend, glow=glow)
def flash(core, edge, size): return [n('flash', 'glow', 1, 7, spot=(0, .3, 0), size=size * 1.4, grow=(.8, 1.1), color=edge, alpha=170, fade=(0, 6), glow=1.4), n('spikes', 'star', 2, (3, 5), spot=(0, .3, 0), size=(size * .8, size * 1.15), grow=(.55, 1.05), roll=ANY, color=core, to=edge, fade=(0, 2), glow=3.0)]
def puffs(pic, count, life, ring, size, up=(.01, .04), out=(.03, .07), when=0, alpha=255, rise=0., slow=.022, blend=MIX, high=(.1, .5), order=0, grow=(.45, 1.35)):
    """Clouds thrown outward that brake and hang in the air."""
    o = out[1]; return n(pic, pic, count, life, when=when, circle=ring, spot=(0, high, 0), vel=((-o, o), up, (-o, o)), acc=(0, rise, 0), drag=slow, size=size, grow=grow, roll=ANY, spin=(-.5, .5), blend=blend, sheet='life', alpha=alpha, fade=(0, int(life[0] * .35)), bill=TURNS, order=order)

E = {}
# --- Fire: a comet that bursts and keeps burning --------------------------------------------------------------
E['fire_muzzle'] = muzzle('fff2c0', 'ff6a14', 'puff_smoke', 1.1) + [n('fire', 'puff_fire', 5, (12, 20), spot=((-.02, .02), (-.02, .02), (-.35, -.1)), vel=((-.01, .01), (0, .012), (-.05, -.02)), size=(.20, .40), grow=(.5, 1.25), roll=ANY, blend=MIX, sheet='life', bill=TURNS, glow=2.0),
    n('embers', 'mote', 14, (18, 46), spot=(0, 0, -.2), vel=((-.03, .03), (-.01, .035), (-.12, -.03)), acc=(0, -.0004, .0012), size=(.012, .03), color='ffd070', to='ff3a08', fade=(0, 10), glow=3, swirl=.05)]
E['fire_flight'] = [n('halo', 'glow', None, 3, size=.95, color='ff5a10', alpha=70), n('core', 'glow', None, 3, size=.34, color='fff0b8', glow=1.8),
    n('head', 'puff_fire', None, (7, 10), every=1, size=(.42, .60), grow=(1, .6), roll=ANY, blend=MIX, sheet=(1, 4), bill=TURNS, glow=2.2),
    n('tail', 'puff_fire', None, (12, 22), every=.34, hold=FREE, spot=((-.07, .07), (-.07, .07), (0, .75)), vel=((-.006, .006), (0, .012), (-.02, .0)), size=(.30, .58), grow=(1, .7), roll=ANY, blend=MIX, sheet='life', bill=TURNS, glow=1.8),
    n('soot', 'puff_smoke', None, (30, 48), every=1.1, when=4, hold=FREE, spot=((-.05, .05), (-.05, .05), (.6, 1.6)), vel=(0, (.003, .010), 0), size=(.28, .52), grow=(.6, 1.3), roll=ANY, blend=MIX, sheet='life', alpha=170, bill=TURNS, order=-2),
    n('embers', 'mote', None, (16, 38), every=.6, hold=FREE, spot=((-.1, .1), (-.1, .1), (0, .9)), vel=((-.02, .02), (-.01, .025), (-.03, .01)), acc=(0, -.0004, 0), size=(.02, .05), color='ffd070', to='ff3008', fade=(0, 8), glow=3)]
E['fire_impact'] = flash('fff6d0', 'ff7a1c', 2.6) + [ground_ring('ff8a30', 6.2, 15), puffs('puff_fire', 11, (30, 46), (.1, .55), (.9, 1.7), (.015, .055), (.02, .055), high=(.2, .7), order=1),
    n('column', 'puff_fire', 5, (34, 50), when=(1, 5), spot=((-.25, .25), (.3, .8), (-.25, .25)), vel=((-.01, .01), (.05, .10), (-.01, .01)), drag=.03, size=(.8, 1.4), grow=(.5, 1.2), roll=ANY, blend=MIX, sheet='life', bill=TURNS, glow=1.5, order=1),
    puffs('puff_smoke', 9, (80, 125), (.2, .8), (1.3, 2.3), (.02, .045), (.01, .025), when=(9, 20), alpha=225, high=(.6, 1.5), order=-2, slow=.012), sparks(30, ('fff0b0', 'ff4408'), (.06, .24)),
    n('embers', 'mote', 34, (70, 150), when=(2, 16), ball=(.2, .9), spot=(0, .4, 0), vel=((-.012, .012), (.008, .030), (-.012, .012)), size=(.025, .065), grow=(1, .3), ease=EVEN, color='ffc860', to='ff2a04', fade=(3, 30), glow=3, swirl=.10)]
E['fire_rest'] = [n('flames', 'flame_fire', 60, (26, 42), every=4.2, circle=(0, .85), spot=(0, .30, 0), vel=(0, (.002, .008), 0), size=(.45, .95), grow=(.8, 1), blend=MIX, sheet='life', bill=UP, glow=1.7), n('warmth', 'glow', 26, 24, every=9, spot=(0, .3, 0), size=(2.0, 2.6), color='ff5a10', alpha=42, fade=(10, 12)),
    n('smoke', 'puff_smoke', 20, (70, 110), every=12, spot=((-.4, .4), (.9, 1.3), (-.4, .4)), vel=((-.003, .003), (.012, .022), (-.003, .003)), size=(.5, 1.0), grow=(.5, 1.4), roll=ANY, blend=MIX, sheet='life', alpha=140, fade=(12, 20), bill=TURNS, order=-2),
    n('embers', 'mote', 40, (50, 90), every=6, circle=(0, .7), spot=(0, .2, 0), vel=((-.004, .004), (.010, .022), (-.004, .004)), size=(.018, .04), color='ffc050', to='ff2a04', fade=(3, 25), glow=3, swirl=.06)]
# --- Earth: a slug of rock that tears the ground open ------------------------------------------------------------
E['earth_muzzle'] = muzzle('ffe6b4', 'd88a3c', 'puff_dust', .95) + [n('dust', 'puff_dust', 8, (24, 40), spot=((-.03, .03), (-.03, .03), (-.3, 0)), vel=((-.018, .018), (-.008, .014), (-.07, -.02)), drag=.05, size=(.22, .42), grow=(.4, 1.3), roll=ANY, blend=MIX, sheet='life', bill=TURNS),
    n('grit', 'chips_rock', 12, (16, 32), spot=(0, 0, -.2), vel=((-.03, .03), (-.01, .04), (-.13, -.04)), acc=(0, -.0045, 0), size=(.02, .05), roll=ANY, spin=(-14, 14), blend=MIX, sheet='any', bill=TURNS)]
E['earth_flight'] = [n('dust', 'puff_dust', None, (22, 38), every=.45, hold=FREE, spot=((-.08, .08), (-.08, .08), (.1, .85)), vel=((-.006, .006), (-.004, .006), 0), size=(.32, .62), grow=(.6, 1.2), roll=ANY, blend=MIX, sheet='life', bill=TURNS, alpha=235),
    n('grit', 'chips_rock', None, (16, 34), every=.8, hold=FREE, spot=((-.12, .12), (-.12, .12), (0, .6)), vel=((-.02, .02), (-.01, .03), (-.05, 0)), acc=(0, -.0045, 0), size=(.03, .08), roll=ANY, spin=(-12, 12), blend=MIX, sheet='any', bill=TURNS), n('push', 'glow', None, 3, size=.5, color='ffb060', alpha=30)]
E['earth_impact'] = [n('flash', 'star', 1, 4, spot=(0, .3, 0), size=1.7, grow=(.6, 1.1), roll=ANY, color='fff0cc', to='e0a050', fade=(0, 2), glow=2), ground_ring('ecc890', 7.0, 20, 150, blend=MIX, glow=1), puffs('puff_dust', 30, (55, 95), (.2, 1.1), (1.0, 2.3), (.004, .022), (.05, .10), high=(.1, .5), order=-1, slow=.04),
    n('column', 'puff_dust', 16, (44, 74), when=(0, 4), spot=((-.35, .35), (.2, .9), (-.35, .35)), vel=((-.015, .015), (.07, .16), (-.015, .015)), acc=(0, -.0016, 0), drag=.02, size=(.8, 1.6), grow=(.4, 1.25), roll=ANY, blend=MIX, sheet='life', bill=TURNS, order=-1),
    n('stones', 'chips_rock', 34, (34, 66), ball=.2, spot=(0, .2, 0), vel=((-.11, .11), (.07, .25), (-.11, .11)), acc=(0, -.0062, 0), size=(.05, .19), roll=ANY, spin=(-16, 16), blend=MIX, sheet='any', bill=TURNS, order=2),
    n('late', 'puff_dust', 7, (90, 140), when=(14, 30), circle=(.4, 1.8), spot=(0, .4, 0), vel=((-.006, .006), (.003, .010), (-.006, .006)), size=(1.2, 2.2), grow=(.6, 1.2), roll=ANY, blend=MIX, sheet='life', alpha=120, fade=(12, 40), bill=TURNS, order=-3)]
# --- Ice: a lance of crystal, frost that creeps, and a wall of shards ------------------------------------------------
E['ice_muzzle'] = muzzle('ffffff', '7cc8ff', 'puff_frost', .95) + [n('shards', 'chips_ice', 14, (14, 30), spot=(0, 0, -.2), vel=((-.03, .03), (-.02, .03), (-.12, -.04)), acc=(0, -.003, 0), size=(.025, .06), roll=ANY, spin=(-10, 10), blend=MIX, sheet='any', bill=TURNS, glow=1.3), n('glitter', 'mote', 16, (24, 60), spot=((-.06, .06), (-.05, .05), (-.7, -.1)), vel=((-.004, .004), (-.004, .003), (-.02, 0)), size=(.012, .03), color='e4f6ff', to='58a8f0', fade=(4, 16), glow=2.4)]
E['ice_flight'] = [n('halo', 'glow', None, 3, size=.7, color='58b0ff', alpha=70), n('tip', 'flare', None, 3, size=.8, color='f0faff', roll=(-8, 8), alpha=190, glow=1.8),
    n('wake', 'trail', None, 15, every=1, hold=FREE, size=1, track=(.16, .11, .0), color='9cd6ff', alpha=150, glow=1.4),
    n('mist', 'puff_frost', None, (20, 36), every=.6, hold=FREE, spot=((-.05, .05), (-.05, .05), (.1, 1.1)), vel=((-.004, .004), (-.006, .001), 0), size=(.20, .42), grow=(.6, 1.3), roll=ANY, blend=MIX, sheet='life', alpha=170, bill=TURNS), n('glitter', 'mote', None, (24, 55), every=.4, hold=FREE, spot=((-.12, .12), (-.12, .12), (0, 1)), vel=((-.004, .004), (-.008, .0), 0), size=(.025, .06), color='ffffff', to='4ea2f0', fade=(3, 14), glow=2.4)]
E['ice_impact'] = flash('ffffff', '6cc0ff', 2.0) + [ground_ring('b8e6ff', 5.2, 22, 210), puffs('puff_frost', 13, (60, 105), (.3, .9), (.9, 1.7), (.002, .014), (.03, .065), high=(.1, .35), slow=.035, order=-1),
    n('burst', 'puff_frost', 6, (30, 50), spot=((-.2, .2), (.3, .9), (-.2, .2)), vel=((-.03, .03), (.02, .07), (-.03, .03)), drag=.04, size=(.7, 1.2), grow=(.4, 1.2), roll=ANY, blend=MIX, sheet='life', bill=TURNS),
    n('shards', 'chips_ice', 36, (28, 58), ball=.2, spot=(0, .3, 0), vel=((-.10, .10), (.05, .20), (-.10, .10)), acc=(0, -.0055, 0), size=(.05, .20), roll=ANY, spin=(-14, 14), blend=MIX, sheet='any', bill=TURNS, glow=1.25, order=2),
    n('glitter', 'mote', 46, (80, 170), when=(2, 25), ball=(.3, 1.6), spot=(0, .9, 0), vel=((-.004, .004), (-.008, .003), (-.004, .004)), size=(.02, .065), color='ffffff', to='62b4ff', fade=(6, 40), glow=2.6, swirl=.03)]
E['ice_break'] = [puffs('puff_frost', 6, (30, 55), (.2, .7), (.6, 1.1), (.004, .02), (.02, .045), high=(.1, .8)), n('shards', 'chips_ice', 34, (26, 54), circle=(.1, .7), spot=(0, (.1, 1.2), 0), vel=((-.05, .05), (.01, .09), (-.05, .05)), acc=(0, -.005, 0), size=(.05, .17), roll=ANY, spin=(-14, 14), blend=MIX, sheet='any', bill=TURNS, glow=1.25),
    n('glitter', 'mote', 26, (40, 100), ball=(.2, 1.0), spot=(0, .6, 0), vel=((-.006, .006), (-.004, .008), (-.006, .006)), size=(.02, .05), color='ffffff', to='62b4ff', fade=(3, 25), glow=2.6)]
# --- Air: nearly nothing to see but what it does ----------------------------------------------------------------
E['air_muzzle'] = [n('pop', 'glow', 1, 6, size=1.0, color='dff4ee', alpha=120, fade=(0, 5)), *(n('cuff', 'ring', 1, 11 + 3 * k, when=k * 1.6, spot=(0, 0, -.10 - .24 * k), vel=(0, 0, -.018), roll=ANY, size=.95 - .20 * k, grow=(.2, 1), color='f2fffa', alpha=210 - 35 * k, fade=(0, 9), bill=FLAT) for k in range(3)),
    n('rush', 'streak', 12, (6, 11), spot=((-.05, .05), (-.05, .05), -.1), vel=((-.02, .02), (-.02, .02), (-.16, -.07)), size=(.25, .55), wide=.10, tall=2, bill=ALONG, color='ffffff', to='b8e0d6', alpha=200, fade=(0, 6), glow=1.5),
    n('vapor', 'puff_wind', 8, (20, 34), spot=((-.03, .03), (-.03, .03), (-.35, 0)), vel=((-.02, .02), (-.012, .016), (-.06, -.015)), drag=.05, size=(.18, .36), grow=(.4, 1.4), roll=ANY, blend=MIX, sheet='life', alpha=190, bill=TURNS)]
E['air_flight'] = [n('front', 'ring', None, (6, 8), every=2, hold=FREE, size=.85, grow=(.35, 1.15), roll=ANY, color='f4fffb', alpha=150, fade=(0, 5), bill=FLAT), n('cuts', 'slash', None, (7, 11), every=.7, spot=(0, 0, (-.1, .5)), roll=ANY, spin=(16, 26), size=(.75, 1.25), color='ffffff', to='a8dccf', alpha=220, fade=(1, 5), bill=FLAT, sheet='any', glow=1.4),
    n('threads', 'streak', None, (8, 13), every=.6, hold=FREE, spot=((-.3, .3), (-.3, .3), (0, .8)), vel=(0, 0, -.10), size=(.5, .9), wide=.05, tall=1.6, bill=ALONG, color='ffffff', alpha=130, fade=(3, 6)), n('vapor', 'puff_wind', None, (18, 28), every=1.3, hold=FREE, spot=((-.1, .1), (-.1, .1), (.2, 1)), size=(.22, .44), grow=(.5, 1.4), roll=ANY, blend=MIX, sheet='life', alpha=130, bill=TURNS)]
E['air_impact'] = [n('flash', 'glow', 1, 7, spot=(0, .4, 0), size=3.4, color='e8fff8', alpha=130, fade=(0, 6)), ground_ring('f4fffb', 9.5, 20, 210, glow=1.2), ground_ring('d4f2ea', 6.0, 26, 150, when=5, glow=1), n('dome', 'ring', 2, (13, 18), spot=(0, .7, 0), size=(3.6, 5), grow=(.15, 1), roll=ANY, color='ffffff', alpha=120, fade=(0, 11)),
    *(n('whirl', 'slash', 7, (16, 30), every=1.5, when=2, spot=(0, .15 + .5 * k, 0), tilt=(82, 98), turn=(-12, 12), roll=ANY, spin=(0, 0, 13 + 3 * k), size=(1.8 + .6 * k, 2.8 + .7 * k), grow=(.45, 1.25), color='ffffff', to='a6d8cc', alpha=235, fade=(2, 13), bill=FLAT, sheet='any', glow=1.35) for k in range(4)),
    puffs('puff_wind', 11, (34, 58), (.3, 1), (.9, 1.7), (.004, .03), (.08, .14), slow=.05, alpha=205), n('dust', 'puff_dust', 10, (44, 80), circle=(.6, 1.6), spot=(0, .2, 0), vel=((-.09, .09), (.006, .03), (-.09, .09)), drag=.04, size=(.7, 1.4), grow=(.4, 1.3), roll=ANY, blend=MIX, sheet='life', alpha=120, bill=TURNS, order=-2),
    n('flung', 'chips_rock', 22, (40, 80), circle=(.2, .9), spot=(0, .1, 0), vel=((-.09, .09), (.08, .21), (-.09, .09)), acc=(0, -.0042, 0), size=(.025, .07), roll=ANY, spin=(-18, 18), blend=MIX, sheet='any', bill=TURNS, swirl=.1)]
# --- Lightning: there at once, and it does not want to leave -------------------------------------------------------
E['lightning_muzzle'] = muzzle('ffffff', '7a8cff', 'puff_smoke', 1.1) + [n('arcs', 'arcs', 9, (2, 5), every=1.6, ball=.04, roll=ANY, size=(.35, .80), color='ffffff', to='7f86ff', sheet='any', bill=TURNS, glow=3), sparks(14, ('ffffff', '6a78ff'), (.02, .08), (.05, .13), (10, 24), -.003)]
E['lightning_impact'] = flash('ffffff', '7c86ff', 3.4) + [ground_ring('a8b0ff', 5.5, 10), n('strikes', 'arcs', 16, (3, 6), every=1.4, spot=((-.2, .2), (.2, .7), (-.2, .2)), roll=ANY, size=(1.7, 3.3), color='ffffff', to='7a78ff', sheet='any', bill=TURNS, glow=2.0),
    n('crawl', 'arcs', 26, (3, 7), every=2.6, spot=((-.9, .9), .05, (-.9, .9)), tilt=90, roll=ANY, size=(1.2, 2.6), color='f4f4ff', to='6a66ff', sheet='any', bill=FLAT, glow=3), sparks(40, ('ffffff', '6474ff'), (.05, .22), (.10, .26), (20, 50), -.006),
    puffs('puff_smoke', 6, (60, 100), (.1, .5), (.8, 1.5), (.012, .03), (.008, .02), when=(4, 14), alpha=200, order=-2), n('left', 'arcs', 12, (2, 5), every=(5, 11), when=38, spot=((-1.1, 1.1), (.05, .3), (-1.1, 1.1)), roll=ANY, size=(.4, 1.1), color='ffffff', to='6a66ff', sheet='any', bill=TURNS, glow=2.8), n('charge', 'mote', 26, (30, 90), when=(4, 30), ball=(.4, 1.6), spot=(0, .6, 0), vel=((-.008, .008), (-.002, .012), (-.008, .008)), size=(.02, .05), color='ffffff', to='6070ff', fade=(2, 20), glow=3, swirl=.12)]
E['lightning_spread'] = [n('crawl', 'arcs', 54, (3, 7), every=1.3, spot=((-3.2, 3.2), .06, (-3.2, 3.2)), tilt=90, roll=ANY, size=(1.6, 3.4), color='f4f4ff', to='6a66ff', sheet='any', bill=FLAT, glow=3), n('hops', 'arcs', 24, (2, 5), every=2.8, spot=((-2.8, 2.8), .25, (-2.8, 2.8)), roll=(-50, 50), size=(.5, 1.3), color='ffffff', to='6a66ff', sheet='any', bill=TURNS, glow=2.8), ground_ring('8a90ff', 9, 22, 150)]
# --- Light: a clean line, then a pillar that rings out -------------------------------------------------------------
E['light_muzzle'] = [n('pop', 'glow', 2, 9, size=1.2, grow=(.6, 1.1), color='ffdf9a', alpha=170, fade=(0, 8), glow=1.6), n('cross', 'flare', 1, 12, size=1.5, grow=(.5, 1.1), color='ffffff', to='ffd98a', fade=(0, 9), glow=2.8), n('rays', 'rays', 2, (7, 11), size=(.7, 1.1), grow=(.4, 1.15), roll=ANY, color='fff6dc', to='ffc860', fade=(0, 7), glow=1.8), n('cuff', 'ring', 1, 12, spot=(0, 0, -.15), size=.7, grow=(.2, 1), color='ffe6b0', alpha=160, fade=(0, 9), bill=FLAT),
    n('motes', 'mote', 18, (30, 70), spot=((-.07, .07), (-.07, .07), (-.9, -.1)), vel=((-.003, .003), (-.001, .006), (-.012, 0)), size=(.012, .032), color='ffffff', to='ffc458', fade=(4, 24), glow=2.6)]
E['light_impact'] = [n('flash', 'glow', 2, 14, spot=(0, .4, 0), size=4.4, grow=(.6, 1.1), color='ffd890', alpha=170, fade=(0, 12), glow=1.6), n('cross', 'flare', 1, 26, spot=(0, .5, 0), size=5.5, grow=(.4, 1.1), color='ffffff', to='ffd37a', fade=(0, 20), glow=2.8), n('pillar', 'pillar', 1, 46, spot=(0, 2.9, 0), size=1, wide=3.0, tall=6, grow=(1, .55), ease=EVEN, color='fff4d4', to='ffc860', alpha=235, fade=(2, 34), bill=UP, glow=2.2),
    n('beams', 'pillar', 9, (20, 40), when=(2, 16), circle=(.3, 1.3), spot=(0, 1.2, 0), size=(.6, 1), wide=.45, tall=2.8, color='fff0c8', to='ffb840', alpha=170, fade=(4, 18), bill=UP, glow=1.7), n('rays', 'rays', 3, (12, 20), spot=(0, .5, 0), roll=ANY, size=(3, 4.6), grow=(.35, 1.1), color='fff8e4', to='ffc458', fade=(0, 13), glow=1.8),
    ground_ring('ffe4a4', 6.5, 34, 220), ground_ring('ffffff', 4, 42, 130, when=6), n('motes', 'mote', 60, (80, 170), when=(3, 40), circle=(.1, 1.9), spot=(0, (.05, .7), 0), vel=((-.003, .003), (.007, .024), (-.003, .003)), size=(.025, .075), grow=(1, .2), ease=EVEN, color='ffffff', to='ffb63c', fade=(6, 50), glow=2.8, swirl=.03)]
# --- Dark: it pulls everything in, holds its breath, and lets go ------------------------------------------------------
E['dark_muzzle'] = [n('pull', 'streak', 16, (6, 9), ball=.0, spot=((-.35, .35), (-.35, .35), (-.4, .1)), roll=ANY, size=(.08, .2), wide=.2, color='b070ff', to='30104a', fade=(2, 3), bill=TURNS, glow=1.6), n('pop', 'glow', 2, 9, size=1.0, color='7a28d8', alpha=170, fade=(0, 7), glow=1.5), n('hole', 'orb_dark', 1, 10, spot=(0, 0, -.12), size=.42, grow=(1.1, .1), ease=EVEN, blend=MIX, glow=1.6, order=2), n('smoke', 'puff_dark', 9, (26, 46), spot=((-.03, .03), (-.03, .03), (-.35, 0)), vel=((-.014, .014), (-.012, .008), (-.045, -.01)), drag=.05, size=(.18, .38), grow=(.4, 1.3), roll=ANY, blend=MIX, sheet='life', bill=TURNS, glow=1.3),
    n('licks', 'flame_dark', 7, (14, 24), ball=.06, roll=ANY, size=(.18, .36), blend=MIX, sheet='life', bill=TURNS, glow=1.4)]
E['dark_flight'] = [n('halo', 'glow', None, 3, size=1.2, color='4a10a0', alpha=16, order=-2), n('body', 'orb_dark', None, 4, every=1, size=(.62, .74), roll=ANY, blend=MIX, glow=1.1, order=3), n('licks', 'flame_dark', None, (14, 24), every=1.2, hold=FREE, ball=.18, spot=(0, 0, (0, .3)), roll=ANY, size=(.45, .85), blend=MIX, sheet='life', bill=TURNS, glow=1.4, order=1),
    n('smoke', 'puff_dark', None, (32, 54), every=1, hold=FREE, spot=((-.12, .12), (-.12, .12), (.1, .5)), vel=((-.004, .004), (-.006, .002), 0), size=(.40, .75), grow=(.8, 1), roll=ANY, blend=MIX, sheet='life', bill=TURNS, glow=1.3), n('drawn', 'mote', None, (12, 20), every=.8, ball=(.7, 1.1), size=(.02, .05), color='d8a8ff', to='5a18b0', fade=(8, 2), glow=2.4)]
E['dark_impact'] = [n('hold', None, 1, 26, size=1, grow=(1, .03), ease=GATHER, spot=(0, .7, 0), kids=[n('pulled', 'streak', 60, (14, 25), every=.25, ball=(1.4, 3.6), roll=0, tilt=ANY, turn=ANY, size=(.3, .8), wide=.10, color='c890ff', to='3c1270', fade=(5, 3), bill=TURNS, glow=2), n('drawn', 'puff_dark', 12, (22, 26), circle=(1.6, 2.8), size=(1.0, 1.7), roll=ANY, blend=MIX, sheet=(4, 5), alpha=190, fade=(9, 2), bill=TURNS)]),
    n('core', 'orb_dark', 1, 27, spot=(0, .7, 0), size=2.1, grow=(.25, 1), roll=ANY, spin=6, blend=MIX, glow=1.9, order=4), n('shine', 'glow', 1, 27, spot=(0, .7, 0), size=4, grow=(.3, 1), color='5a16b8', alpha=90, order=-3),
    n('flash', 'star', 2, (4, 6), when=26, spot=(0, .7, 0), size=(3, 4.2), grow=(.5, 1.05), roll=ANY, color='a45cff', to='4a10a0', fade=(0, 3), glow=1.5), n('ring', 'ring', 1, 22, when=26, spot=(0, .08, 0), tilt=90, size=8.5, grow=(.08, 1), color='8a3ae8', alpha=230, fade=(0, 16), bill=FLAT, glow=1.6), n('burst', 'puff_dark', 17, (50, 88), when=26, ball=.3, spot=(0, .6, 0), vel=((-.10, .10), (-.01, .10), (-.10, .10)), drag=.05, size=(1.1, 2.0), grow=(.35, 1.2), roll=ANY, blend=MIX, sheet='life', bill=TURNS, glow=1.35),
    n('licks', 'flame_dark', 22, (34, 60), when=(27, 44), circle=(.2, 1.7), spot=(0, .35, 0), vel=(0, (.002, .010), 0), size=(.7, 1.5), blend=MIX, sheet='life', bill=UP, glow=1.4), n('ash', 'mote', 34, (70, 140), when=(27, 40), ball=(.3, 1.4), spot=(0, .7, 0), vel=((-.012, .012), (-.004, .010), (-.012, .012)), size=(.02, .06), color='c080ff', to='2a0a50', fade=(2, 40), glow=2, swirl=.08)]
# --- Poison: a heavy gob that splashes, creeps and simmers ----------------------------------------------------------
E['poison_muzzle'] = [n('pop', 'glow', 1, 7, size=.9, color='a8c820', alpha=140, fade=(0, 5)), n('star', 'star', 1, 4, size=.42, grow=(.6, 1.1), roll=ANY, color='f0ffb0', to='90b010', fade=(0, 2), glow=1.8), n('spit', 'drops', 14, (12, 28), spot=(0, 0, -.15), vel=((-.025, .025), (-.01, .03), (-.13, -.04)), acc=(0, -.0045, 0), size=(.04, .11), blend=MIX, sheet=(0, 8), bill=ALONG, glow=1.1),
    n('fumes', 'puff_poison', 8, (30, 52), spot=((-.03, .03), (-.03, .03), (-.4, 0)), vel=((-.010, .010), (-.004, .008), (-.045, -.01)), drag=.05, size=(.18, .36), grow=(.5, 1.4), roll=ANY, blend=MIX, sheet='life', alpha=225, bill=TURNS)]
E['poison_flight'] = [n('halo', 'glow', None, 3, size=.8, color='90b414', alpha=35), n('gob', 'drops', None, 4, every=1, size=(.62, .74), blend=MIX, sheet=(0, 8), roll=ANY, bill=TURNS, glow=1.15, order=3), n('drips', 'drops', None, (16, 34), every=.9, hold=FREE, spot=((-.1, .1), (-.1, .05), (0, .5)), vel=((-.010, .010), (-.012, .012), (-.06, -.02)), acc=(0, -.0045, 0), size=(.05, .16), blend=MIX, sheet=(0, 8), bill=ALONG),
    n('fumes', 'puff_poison', None, (32, 56), every=.75, hold=FREE, spot=((-.06, .06), (-.06, .06), (.1, .6)), vel=((-.004, .004), (-.003, .005), 0), size=(.28, .55), grow=(.6, 1.35), roll=ANY, blend=MIX, sheet='life', alpha=200, bill=TURNS, order=-1)]
E['poison_impact'] = [n('flash', 'glow', 1, 8, spot=(0, .3, 0), size=3, color='b0d020', alpha=130, fade=(0, 6)), n('crown', 'drops', 38, (26, 50), circle=(.1, .5), spot=(0, .1, 0), vel=((-.085, .085), (.05, .17), (-.085, .085)), acc=(0, -.0058, 0), size=(.09, .32), blend=MIX, sheet=(0, 8), bill=ALONG, order=2, glow=1.1),
    puffs('puff_poison', 13, (90, 150), (.3, 1.1), (1.1, 2.0), (.002, .012), (.02, .045), high=(.15, .6), slow=.03, alpha=230), n('burst', 'puff_poison', 5, (30, 46), spot=((-.2, .2), (.3, .7), (-.2, .2)), vel=((-.03, .03), (.02, .06), (-.03, .03)), drag=.04, size=(.8, 1.3), grow=(.4, 1.2), roll=ANY, blend=MIX, sheet='life', bill=TURNS)]
E['poison_rest'] = [n('bubbles', 'drops', 44, (26, 40), every=5, circle=(0, 1.0), spot=(0, .10, 0), vel=(0, .0015, 0), size=(.14, .36), grow=(.3, 1), blend=MIX, sheet='boil', bill=FACE, glow=1.1), n('fumes', 'puff_poison', 22, (90, 140), every=10, circle=(0, .8), spot=(0, .35, 0), vel=((-.004, .004), (.004, .011), (-.004, .004)), size=(.6, 1.2), grow=(.5, 1.4), roll=ANY, blend=MIX, sheet='life', alpha=150, fade=(16, 40), bill=TURNS),
    n('spores', 'mote', 34, (60, 110), every=6, circle=(0, 1.1), spot=(0, .2, 0), vel=((-.003, .003), (.004, .014), (-.003, .003)), size=(.018, .04), color='f0ff90', to='6a8c08', fade=(6, 30), glow=2, swirl=.05)]
# --- What elements do to what they meet --------------------------------------------------------------------------
E['steam'] = [puffs('puff_wind', 16, (70, 130), (.2, 1.1), (.9, 1.8), (.02, .06), (.02, .05), when=(0, 24), alpha=225, high=(.1, .5), slow=.012), n('jets', 'streak', 14, (8, 16), when=(0, 14), circle=(.1, .6), vel=((-.02, .02), (.08, .20), (-.02, .02)), size=(.4, .8), wide=.2, tall=1.6, bill=ALONG, color='ffffff', alpha=130, fade=(2, 8))]
E['splash'] = [n('column', 'streak', 16, (22, 36), circle=(.05, .35), spot=(0, .2, 0), vel=((-.025, .025), (.09, .19), (-.025, .025)), acc=(0, -.0058, 0), size=(.35, .8), wide=.28, tall=1.6, bill=ALONG, color='f2fbff', to='a8ccd8', alpha=205, fade=(0, 12), blend=MIX), ground_ring('ffffff', 4.6, 40, 170, blend=MIX, glow=1), ground_ring('ffffff', 2.8, 50, 120, when=9, blend=MIX, glow=1), puffs('puff_wind', 6, (26, 44), (.1, .5), (.6, 1.1), (.02, .06), (.02, .05), alpha=170),
    n('drops', 'mote', 40, (26, 50), circle=(.1, .5), spot=(0, .2, 0), vel=((-.07, .07), (.06, .19), (-.07, .07)), acc=(0, -.0058, 0), size=(.03, .08), color='ffffff', to='b0d4e4', alpha=230, blend=MIX, fade=(0, 8))]

def write(name):
    layers = ''.join(E[name]); path = os.path.join(OUT, name + '.efkproj')
    with open(path, 'w', encoding='utf-8') as f: f.write('<?xml version="1.0" encoding="utf-8"?><EffekseerProject>' + tag('Root', tag('Name', 'Root'), tag('Children', layers)) + tag('ToolVersion', '1.80.7') + tag('Version', 3) + tag('StartFrame', 0) + tag('EndFrame', 160) + tag('IsLoop', 'False') + '</EffekseerProject>')
    out = path[:-7] + 'efkefc'
    for attempt in range(4):                          # Several editors at once now and then trip over their shared settings file.
        try: done = subprocess.run([sys.argv[1], '-cui', '-in', path, '-o', out], capture_output=True, text=True, timeout=12)
        except subprocess.TimeoutExpired: done = subprocess.CompletedProcess(path, 1, '', '')      # now and then one freezes
        said = (done.stdout + done.stderr).strip()[-300:]
        if done.returncode == 0 or said: break
    os.remove(path); return name, done.returncode, said
if __name__ == '__main__':
    with ThreadPoolExecutor(5) as pool:
        for name, code, said in pool.map(write, sys.argv[2:] or list(E)): print(name, 'made' if code == 0 and not said else 'FAILED %s %s' % (code, said))
