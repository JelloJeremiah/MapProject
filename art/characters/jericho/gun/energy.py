"""The flowing energy in the barrel, shared by every look. Run after shape.py, in the same namespace."""
# ---------- the energy in the barrel: all six elements at once, streaming to the muzzle ----------
WAVE = 24. # cm of barrel that one full set of colors covers: less shows more colors at once
CYCLE = 50 # frames one set of colors takes to pass. The timeline must be a whole number of these, or the loop jumps
def stream(m, power=1.5):
    """Colors that flow outward. The swirls stand still and the colors run through them, so it repeats without a seam."""
    t = m.node_tree; t.nodes.clear(); L = t.links.new
    def N(kind, **k):
        n = t.nodes.new('ShaderNode' + kind)
        for a, b in k.items(): setattr(n, a, b)
        return n
    def do(op, a, b, c=None):
        n = N('Math', operation=op)
        for i, v in enumerate((a, b, c)):
            if v is None: continue
            if hasattr(v, 'links'): L(v, n.inputs[i])
            else: n.inputs[i].default_value = v
        return n.outputs[0]
    clock = N('Value'); d = clock.outputs[0].driver_add('default_value').driver; d.type = 'SCRIPTED'; d.expression = f'frame/{CYCLE}'; now = clock.outputs[0]
    place = N('Attribute', attribute_name='along').outputs['Fac']; at = N('TexCoord').outputs['Object']
    swirl = N('TexNoise'); swirl.inputs['Scale'].default_value = 55; swirl.inputs['Detail'].default_value = 3; swirl.inputs['Distortion'].default_value = 1.2; L(at, swirl.inputs['Vector'])
    run = do('SUBTRACT', do('MULTIPLY_ADD', swirl.outputs[0], .55, do('DIVIDE', place, WAVE)), now)
    ramp = N('ValToRGB'); ramp.color_ramp.interpolation = 'EASE'; e = ramp.color_ramp.elements
    colors = [(1, .07, .005), (1, .42, .01), (.03, .72, .10), (.0, .42, .95), (.20, .04, .95), (.85, .01, .32)] # fire, earth, wind, ice, storm, void, as the gems
    e[0].position, e[0].color, e[1].position, e[1].color = 0, (*colors[0], 1), 1, (*colors[0], 1)
    for i, c in enumerate(colors[1:], 1): e.new(i / 6).color = (*c, 1)
    L(do('FRACT', run, 0), ramp.inputs[0])
    pulse = do('SINE', do('MULTIPLY', do('SUBTRACT', do('MULTIPLY_ADD', swirl.outputs[0], 1.6, do('DIVIDE', place, WAVE / 3)), do('MULTIPLY', now, 4)), 2 * PI), 0) # brighter surges, faster than the colors
    glow_ = N('Emission'); L(ramp.outputs[0], glow_.inputs[0]); L(do('MULTIPLY_ADD', pulse, power * .38, power), glow_.inputs[1]); out = N('OutputMaterial'); L(glow_.outputs[0], out.inputs[0])
stream(PHASE); dye('muzzle', {SEAM: PHASE})
